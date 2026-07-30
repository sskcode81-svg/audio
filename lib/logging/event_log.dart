/// 出題・押下タイミング・正誤のログ。
///
/// これは後付けできない。実測正答率も、確定ポイントの良し悪しも、
/// 早すぎる/遅すぎる作問の発見も、すべてこのログが無いと始まらない。
/// M1 では出力先がメモリとコンソールだが、スキーマと [GameEventSink] の
/// 境界はこの時点で確定させておく。
library;

sealed class GameEvent {
  GameEvent({DateTime? at}) : at = at ?? DateTime.now().toUtc();

  final DateTime at;

  String get type;
  Map<String, Object?> get payload;

  Map<String, Object?> toJson() => {
        'type': type,
        'at': at.toIso8601String(),
        ...payload,
      };
}

class QuestionPresentedEvent extends GameEvent {
  QuestionPresentedEvent({
    required this.matchId,
    required this.questionId,
    required this.unitId,
    required this.questionIndex,
    required this.charCount,
    required this.confirmIndex,
    super.at,
  });

  final String matchId;
  final String questionId;
  final String unitId;
  final int questionIndex;
  final int charCount;
  final int confirmIndex;

  @override
  String get type => 'question_presented';

  @override
  Map<String, Object?> get payload => {
        'matchId': matchId,
        'questionId': questionId,
        'unitId': unitId,
        'questionIndex': questionIndex,
        'charCount': charCount,
        'confirmIndex': confirmIndex,
      };
}

class BuzzPressedEvent extends GameEvent {
  BuzzPressedEvent({
    required this.matchId,
    required this.questionId,
    required this.playerId,
    required this.isCpu,
    required this.charIndex,
    required this.confirmIndex,
    required this.elapsedMs,
    required this.clientTimestampUtc,
  }) : super(at: clientTimestampUtc);

  final String matchId;
  final String questionId;
  final String playerId;
  final bool isCpu;
  final int charIndex;
  final int confirmIndex;
  final int elapsedMs;
  final DateTime clientTimestampUtc;

  @override
  String get type => 'buzz_pressed';

  @override
  Map<String, Object?> get payload => {
        'matchId': matchId,
        'questionId': questionId,
        'playerId': playerId,
        'isCpu': isCpu,
        'charIndex': charIndex,
        'confirmIndex': confirmIndex,
        'charsBeforeConfirm': confirmIndex - charIndex,
        'elapsedMs': elapsedMs,
        'clientTimestampUtc': clientTimestampUtc.toIso8601String(),
      };
}

class AnswerSubmittedEvent extends GameEvent {
  AnswerSubmittedEvent({
    required this.matchId,
    required this.questionId,
    required this.playerId,
    required this.isCpu,
    required this.choiceIndex,
    required this.correct,
    required this.timedOut,
    required this.charIndexAtBuzz,
    super.at,
  });

  final String matchId;
  final String questionId;
  final String playerId;
  final bool isCpu;

  /// 時間切れのときは null。
  final int? choiceIndex;
  final bool correct;
  final bool timedOut;
  final int charIndexAtBuzz;

  @override
  String get type => 'answer_submitted';

  @override
  Map<String, Object?> get payload => {
        'matchId': matchId,
        'questionId': questionId,
        'playerId': playerId,
        'isCpu': isCpu,
        'choiceIndex': choiceIndex,
        'correct': correct,
        'timedOut': timedOut,
        'charIndexAtBuzz': charIndexAtBuzz,
      };
}

class QuestionResolvedEvent extends GameEvent {
  QuestionResolvedEvent({
    required this.matchId,
    required this.questionId,
    required this.winnerId,
    required this.reason,
    required this.otetsukiCount,
    super.at,
  });

  final String matchId;
  final String questionId;
  final String? winnerId;
  final String reason;
  final int otetsukiCount;

  @override
  String get type => 'question_resolved';

  @override
  Map<String, Object?> get payload => {
        'matchId': matchId,
        'questionId': questionId,
        'winnerId': winnerId,
        'reason': reason,
        'otetsukiCount': otetsukiCount,
      };
}

class MatchResolvedEvent extends GameEvent {
  MatchResolvedEvent({
    required this.matchId,
    required this.winnerId,
    required this.scores,
    required this.questionsPlayed,
    super.at,
  });

  final String matchId;
  final String? winnerId;
  final Map<String, int> scores;
  final int questionsPlayed;

  @override
  String get type => 'match_resolved';

  @override
  Map<String, Object?> get payload => {
        'matchId': matchId,
        'winnerId': winnerId,
        'scores': scores,
        'questionsPlayed': questionsPlayed,
      };
}

abstract interface class GameEventSink {
  void add(GameEvent event);
}

class NullEventSink implements GameEventSink {
  const NullEventSink();

  @override
  void add(GameEvent event) {}
}

class InMemoryEventSink implements GameEventSink {
  final List<GameEvent> events = [];

  @override
  void add(GameEvent event) => events.add(event);

  List<Map<String, Object?>> toJson() => [for (final e in events) e.toJson()];
}
