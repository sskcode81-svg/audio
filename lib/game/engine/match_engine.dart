import 'dart:math';

import '../../core/constants.dart';
import '../../logging/event_log.dart';
import '../model/match_state.dart';
import '../model/player.dart';
import '../model/question.dart';

/// 早押しのルール本体。Flutter に依存しない純粋 Dart。
///
/// タイマーは持たない。「1文字進める」「押した」「答えた」「時間切れ」を
/// 外から呼ばれて状態を進めるだけにしてある。CPU戦ではローカルの
/// [MatchController] が、オンライン戦ではネットワーク層が同じ口を叩く。
class MatchEngine {
  MatchEngine({
    required this.players,
    required List<Question> questions,
    required this.winTarget,
    String? matchId,
    GameEventSink? log,
    Random? random,
  })  : assert(questions.isNotEmpty, '問題が空です'),
        _questions = List.unmodifiable(questions),
        matchId = matchId ?? 'm${DateTime.now().microsecondsSinceEpoch}',
        _log = log ?? const NullEventSink(),
        _random = random ?? Random() {
    for (final p in players) {
      _scores[p.id] = 0;
    }
  }

  final List<Player> players;
  final List<Question> _questions;
  final int winTarget;
  final String matchId;
  final GameEventSink _log;
  final Random _random;

  final Map<String, int> _scores = {};
  final Set<String> _lockedOut = {};

  /// この問題で誰がどこで押したか。決着後に確定ポイントと並べて見せるために持つ。
  final List<BuzzEvent> _buzzHistory = [];

  int _questionIndex = -1;
  MatchPhase _phase = MatchPhase.ready;
  int _revealed = 0;
  int _otetsuki = 0;
  BuzzEvent? _buzz;
  List<String> _displayChoices = const [];
  int _answerDisplayIndex = 0;
  QuestionResult? _result;

  MatchPhase get phase => _phase;
  int get revealedCount => _revealed;
  int get otetsukiCount => _otetsuki;
  int get questionNumber => _questionIndex + 1;
  int get totalQuestions => _questions.length;
  Map<String, int> get scores => Map.unmodifiable(_scores);
  Set<String> get lockedOutPlayerIds => Set.unmodifiable(_lockedOut);
  BuzzEvent? get currentBuzz => _buzz;
  List<BuzzEvent> get buzzHistory => List.unmodifiable(_buzzHistory);
  List<String> get displayChoices => _displayChoices;
  int get answerDisplayIndex => _answerDisplayIndex;
  QuestionResult? get result => _result;

  Question get currentQuestion => _questions[_questionIndex];
  bool get hasCurrentQuestion => _questionIndex >= 0;
  bool get isFullyRevealed => _revealed >= currentQuestion.charCount;
  String get revealedText => currentQuestion.prefix(_revealed);

  bool isLockedOut(String playerId) => _lockedOut.contains(playerId);
  int scoreOf(String playerId) => _scores[playerId] ?? 0;

  Player playerById(String id) => players.firstWhere((p) => p.id == id);

  /// 同点なら null。
  String? get leaderId {
    final ranked = _scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.isEmpty) return null;
    if (ranked.length > 1 && ranked[0].value == ranked[1].value) return null;
    return ranked[0].key;
  }

  void startQuestion() {
    if (_phase != MatchPhase.ready && _phase != MatchPhase.questionEnd) {
      throw StateError('startQuestion は $_phase からは呼べません');
    }
    _questionIndex++;
    _revealed = 0;
    _otetsuki = 0;
    _lockedOut.clear();
    _buzz = null;
    _buzzHistory.clear();
    _result = null;
    _shuffleChoices();
    _phase = MatchPhase.reading;

    final q = currentQuestion;
    _log.add(QuestionPresentedEvent(
      matchId: matchId,
      questionId: q.id,
      unitId: q.unitId,
      questionIndex: _questionIndex,
      charCount: q.charCount,
      confirmIndex: q.confirmIndex,
    ));
  }

  /// 問題文を1文字進める。進めるものが無ければ false。
  bool revealNext() {
    if (_phase != MatchPhase.reading && _phase != MatchPhase.revealing) {
      return false;
    }
    if (_revealed >= currentQuestion.charCount) return false;
    _revealed++;
    return true;
  }

  BuzzResult buzz(
    String playerId, {
    required int elapsedMs,
    DateTime? clientTimestampUtc,
  }) {
    if (_phase != MatchPhase.reading) {
      return const BuzzResult.rejected(BuzzRejection.wrongPhase);
    }
    if (_lockedOut.contains(playerId)) {
      return const BuzzResult.rejected(BuzzRejection.lockedOut);
    }

    final q = currentQuestion;
    final event = BuzzEvent(
      playerId: playerId,
      questionId: q.id,
      charIndex: _revealed,
      confirmIndex: q.confirmIndex,
      elapsedMs: elapsedMs,
      clientTimestampUtc: clientTimestampUtc ?? DateTime.now().toUtc(),
    );
    _buzz = event;
    _buzzHistory.add(event);
    _phase = MatchPhase.answering;

    _log.add(BuzzPressedEvent(
      matchId: matchId,
      questionId: q.id,
      playerId: playerId,
      isCpu: playerById(playerId).isCpu,
      charIndex: event.charIndex,
      confirmIndex: event.confirmIndex,
      elapsedMs: elapsedMs,
      clientTimestampUtc: event.clientTimestampUtc,
    ));
    return BuzzResult.accepted(event);
  }

  /// [displayIndex] が null なら時間切れ。おてつき扱いだが減点はしない。
  AnswerResult submitAnswer(int? displayIndex) {
    if (_phase != MatchPhase.answering) {
      throw StateError('submitAnswer は $_phase からは呼べません');
    }
    final buzz = _buzz!;
    final playerId = buzz.playerId;
    final correct = displayIndex == _answerDisplayIndex;

    _log.add(AnswerSubmittedEvent(
      matchId: matchId,
      questionId: currentQuestion.id,
      playerId: playerId,
      isCpu: playerById(playerId).isCpu,
      choiceIndex: displayIndex,
      correct: correct,
      timedOut: displayIndex == null,
      charIndexAtBuzz: buzz.charIndex,
    ));
    _buzz = null;

    if (correct) {
      _scores[playerId] = _scores[playerId]! + 1;
      _finishQuestion(winnerId: playerId, reason: QuestionEndReason.correct);
      return AnswerResult(
        playerId: playerId,
        correct: true,
        questionOver: true,
      );
    }

    // おてつきに減点はしない。その問題を休むだけ。
    _otetsuki++;
    _lockedOut.add(playerId);

    if (_otetsuki >= GameRules.otetsukiLimitPerQuestion) {
      _finishQuestion(
        winnerId: null,
        reason: QuestionEndReason.otetsukiLimit,
      );
      return AnswerResult(
        playerId: playerId,
        correct: false,
        questionOver: true,
      );
    }

    _phase = MatchPhase.reading;
    return AnswerResult(
      playerId: playerId,
      correct: false,
      questionOver: false,
    );
  }

  /// 全文を出し切ったあとの猶予も過ぎ、誰も押さなかった場合。
  void expireReading() {
    if (_phase != MatchPhase.reading) return;
    _finishQuestion(winnerId: null, reason: QuestionEndReason.timeUp);
  }

  void _finishQuestion({
    required String? winnerId,
    required QuestionEndReason reason,
  }) {
    _result = QuestionResult(
      questionId: currentQuestion.id,
      winnerId: winnerId,
      reason: reason,
    );
    _phase = MatchPhase.revealing;
    _log.add(QuestionResolvedEvent(
      matchId: matchId,
      questionId: currentQuestion.id,
      winnerId: winnerId,
      reason: reason.name,
      otetsukiCount: _otetsuki,
    ));
  }

  /// 決着後の高速表示が終わったところで呼ぶ。試合が続くなら questionEnd に入る。
  void completeReveal() {
    if (_phase != MatchPhase.revealing) return;

    final reachedTarget = _scores.values.any((s) => s >= winTarget);
    final outOfQuestions = _questionIndex >= _questions.length - 1;

    if (reachedTarget || outOfQuestions) {
      _phase = MatchPhase.matchEnd;
      _log.add(MatchResolvedEvent(
        matchId: matchId,
        winnerId: leaderId,
        scores: scores,
        questionsPlayed: _questionIndex + 1,
      ));
    } else {
      _phase = MatchPhase.questionEnd;
    }
  }

  void _shuffleChoices() {
    final q = currentQuestion;
    final order = List.generate(q.choices.length, (i) => i);
    for (var i = order.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final tmp = order[i];
      order[i] = order[j];
      order[j] = tmp;
    }
    _displayChoices = [for (final i in order) q.choices[i]];
    _answerDisplayIndex = order.indexOf(q.answerIndex);
  }
}
