import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants.dart';
import '../../settings/settings_store.dart';
import '../engine/cpu_brain.dart';
import '../engine/match_engine.dart';
import '../model/match_state.dart';
import '../model/player.dart';

/// エンジンにタイマーを与えてCPU戦として成立させる層。
/// ルール判断はすべて [MatchEngine] 側にあり、ここには一切置かない。
class MatchController extends ChangeNotifier {
  MatchController({
    required this.engine,
    required this.settings,
    required this.cpus,
  });

  final MatchEngine engine;
  final SettingsStore settings;
  final List<CpuBrain> cpus;

  final Map<String, CpuPlan> _plans = {};
  final Set<String> _cpuBuzzScheduled = {};
  final Stopwatch _clock = Stopwatch();

  Timer? _revealTimer;
  Timer? _graceTimer;
  Timer? _answerTimer;
  Timer? _answerTicker;
  Timer? _cpuAnswerTimer;
  final List<Timer> _cpuBuzzTimers = [];

  DateTime? _answerDeadline;
  bool _disposed = false;

  /// 4択の残り時間（0〜1）。人間が押しているときだけ意味がある。
  double get answerProgress {
    final deadline = _answerDeadline;
    if (deadline == null) return 0;
    final remaining = deadline.difference(DateTime.now()).inMilliseconds;
    return (remaining / GameRules.answerTimeLimit.inMilliseconds).clamp(0.0, 1.0);
  }

  bool get isHumanAnswering =>
      engine.phase == MatchPhase.answering &&
      engine.currentBuzz?.playerId == Player.humanId;

  bool get canHumanBuzz =>
      engine.phase == MatchPhase.reading && !engine.isLockedOut(Player.humanId);

  void start() {
    if (engine.phase != MatchPhase.ready) return;
    _beginQuestion();
  }

  void nextQuestion() {
    if (engine.phase != MatchPhase.questionEnd) return;
    _beginQuestion();
  }

  void _beginQuestion() {
    engine.startQuestion();
    _plans
      ..clear()
      ..addEntries(
        cpus.map((c) => MapEntry(c.player.id, c.planFor(engine.currentQuestion))),
      );
    _cpuBuzzScheduled.clear();
    _clock
      ..reset()
      ..start();
    _startReading();
    _notify();
  }

  void _startReading() {
    _cancelReadingTimers();
    _revealTimer = Timer.periodic(
      Duration(milliseconds: settings.revealMsPerChar),
      (_) => _onRevealTick(),
    );
    _scheduleDueCpuBuzzes();
  }

  void _onRevealTick() {
    if (engine.revealNext()) {
      _scheduleDueCpuBuzzes();
      _notify();
      return;
    }
    // 出し切った。ここから猶予に入る。
    _revealTimer?.cancel();
    _revealTimer = null;
    _startGrace();
    _notify();
  }

  void _startGrace() {
    _graceTimer?.cancel();
    _graceTimer = Timer(GameRules.readingGrace, () {
      engine.expireReading();
      _startFlush();
      _notify();
    });
  }

  /// 押すと決めた文字数に達したCPUに、反応時間ぶんの遅れをつけて押させる。
  void _scheduleDueCpuBuzzes() {
    for (final cpu in cpus) {
      final id = cpu.player.id;
      if (_cpuBuzzScheduled.contains(id)) continue;
      if (engine.isLockedOut(id)) continue;
      final plan = _plans[id];
      if (plan == null || plan.buzzAtCharIndex > engine.revealedCount) continue;

      _cpuBuzzScheduled.add(id);
      _cpuBuzzTimers.add(Timer(cpu.reactionDelay, () => _cpuBuzz(cpu)));
    }
  }

  void _cpuBuzz(CpuBrain cpu) {
    if (_disposed) return;
    final result = engine.buzz(
      cpu.player.id,
      elapsedMs: _clock.elapsedMilliseconds,
      clientTimestampUtc: DateTime.now().toUtc(),
    );
    if (!result.accepted) return;

    _cancelReadingTimers();
    final plan = _plans[cpu.player.id]!;
    _cpuAnswerTimer = Timer(cpu.thinkTime(), () {
      if (_disposed) return;
      final choice = plan.willAnswerCorrectly
          ? engine.answerDisplayIndex
          : cpu.pickWrongChoice(
              engine.displayChoices.length,
              engine.answerDisplayIndex,
            );
      _applyAnswer(engine.submitAnswer(choice));
    });
    _notify();
  }

  void humanBuzz() {
    final result = engine.buzz(
      Player.humanId,
      elapsedMs: _clock.elapsedMilliseconds,
      clientTimestampUtc: DateTime.now().toUtc(),
    );
    if (!result.accepted) return;

    _cancelReadingTimers();
    _answerDeadline = DateTime.now().add(GameRules.answerTimeLimit);
    _answerTimer = Timer(GameRules.answerTimeLimit, () {
      if (_disposed) return;
      _applyAnswer(engine.submitAnswer(null));
    });
    _answerTicker = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _notify(),
    );
    _notify();
  }

  void chooseAnswer(int displayIndex) {
    if (!isHumanAnswering) return;
    _applyAnswer(engine.submitAnswer(displayIndex));
  }

  void _applyAnswer(AnswerResult result) {
    _cancelAnswerTimers();

    if (result.questionOver) {
      _startFlush();
    } else {
      // おてつき1回目。問題文の表示が再開する。押すつもりだったCPUは
      // タイマーごと中断されているので、おてつきしていない全員を組み直す。
      _cpuBuzzScheduled.removeWhere((id) => !engine.isLockedOut(id));
      _startReading();
      if (engine.isFullyRevealed) _startGrace();
    }
    _notify();
  }

  /// 決着後に残りを高速で流し切る。押せなかった人が全文を見られないと、
  /// そこが学習の取りこぼしになる。
  void _startFlush() {
    _cancelReadingTimers();
    _cancelAnswerTimers();
    _revealTimer = Timer.periodic(
      const Duration(milliseconds: GameRules.flushRevealMsPerChar),
      (timer) {
        if (engine.revealNext()) {
          _notify();
          return;
        }
        timer.cancel();
        _revealTimer = null;
        _clock.stop();
        engine.completeReveal();
        _notify();
      },
    );
  }

  void _cancelReadingTimers() {
    _revealTimer?.cancel();
    _revealTimer = null;
    _graceTimer?.cancel();
    _graceTimer = null;
    for (final t in _cpuBuzzTimers) {
      t.cancel();
    }
    _cpuBuzzTimers.clear();
  }

  void _cancelAnswerTimers() {
    _answerTimer?.cancel();
    _answerTimer = null;
    _answerTicker?.cancel();
    _answerTicker = null;
    _cpuAnswerTimer?.cancel();
    _cpuAnswerTimer = null;
    _answerDeadline = null;
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelReadingTimers();
    _cancelAnswerTimers();
    _clock.stop();
    super.dispose();
  }
}
