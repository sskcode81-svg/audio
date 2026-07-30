import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/question_repository.dart';
import '../../game/controller/match_controller.dart';
import '../../game/engine/cpu_brain.dart';
import '../../game/engine/match_engine.dart';
import '../../game/model/match_state.dart';
import '../../game/model/player.dart';
import '../../logging/event_log.dart';
import '../../settings/settings_store.dart';
import '../theme.dart';
import '../widgets/player_strip.dart';
import '../widgets/question_text_view.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, required this.bank, required this.settings});

  final QuestionBank bank;
  final SettingsStore settings;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  late final MatchController _controller;
  late final MatchEngine _engine;
  late final List<Player> _players;
  late final Map<String, Color> _colors;
  final InMemoryEventSink _log = InMemoryEventSink();

  @override
  void initState() {
    super.initState();

    const human = Player(id: Player.humanId, name: 'あなた', isCpu: false);
    final cpuPlayers = [
      for (final p in cpuRoster)
        Player(id: p.id, name: p.name, isCpu: true),
    ];
    _players = [human, ...cpuPlayers];
    _colors = {
      human.id: AppColors.human,
      for (var i = 0; i < cpuPlayers.length; i++)
        cpuPlayers[i].id: AppColors.cpu[i % AppColors.cpu.length],
    };

    _engine = MatchEngine(
      players: _players,
      questions: widget.bank.drawForMatch(count: 12),
      winTarget: GameRules.winTargetFor(_players.length),
      log: _log,
    );
    _controller = MatchController(
      engine: _engine,
      settings: widget.settings,
      cpus: [
        for (final p in cpuRoster)
          CpuBrain(
            player: _players.firstWhere((x) => x.id == p.id),
            personality: p,
          ),
      ],
    );
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                const SizedBox(height: 10),
                PlayerStrip(
                  players: _players,
                  colors: _colors,
                  scores: _engine.scores,
                  winTarget: _engine.winTarget,
                  lockedOut: _engine.lockedOutPlayerIds,
                  answeringId: _engine.currentBuzz?.playerId,
                ),
                const SizedBox(height: 14),
                Expanded(child: _questionCard()),
                const SizedBox(height: 14),
                _actionArea(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final showAnswer = _engine.phase == MatchPhase.revealing ||
        _engine.phase == MatchPhase.questionEnd ||
        _engine.phase == MatchPhase.matchEnd;
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close, size: 20),
          color: AppColors.textMuted,
          visualDensity: VisualDensity.compact,
        ),
        Text(
          '第${_engine.questionNumber}問',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
          ),
        ),
        const Spacer(),
        if (showAnswer)
          Text(
            _engine.currentQuestion.unitName,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          )
        else
          Text(
            'おてつき ${_engine.otetsukiCount}/${GameRules.otetsukiLimitPerQuestion}',
            style: TextStyle(
              fontSize: 12,
              color: _engine.otetsukiCount > 0
                  ? AppColors.otetsuki
                  : AppColors.textMuted,
            ),
          ),
      ],
    );
  }

  Widget _questionCard() {
    final decided = _engine.phase == MatchPhase.revealing ||
        _engine.phase == MatchPhase.questionEnd ||
        _engine.phase == MatchPhase.matchEnd;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: QuestionTextView(
                question: _engine.currentQuestion,
                revealedCount: _engine.revealedCount,
                showMarkers: decided,
                markers: [
                  TextMarker(
                    index: _engine.currentQuestion.confirmIndex,
                    color: AppColors.confirmPoint,
                  ),
                  for (final b in _engine.buzzHistory)
                    TextMarker(index: b.charIndex, color: _colors[b.playerId]!),
                ],
              ),
            ),
          ),
          if (decided) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.outline),
            const SizedBox(height: 10),
            _legend(),
          ],
        ],
      ),
    );
  }

  Widget _legend() {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        _legendItem(AppColors.confirmPoint, 'ここで答えが確定'),
        for (final b in _engine.buzzHistory)
          _legendItem(
            _colors[b.playerId]!,
            '${_engine.playerById(b.playerId).name}が押した',
          ),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 3, height: 13, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _actionArea() {
    return SizedBox(
      height: 210,
      child: switch (_engine.phase) {
        MatchPhase.reading => _buzzButton(),
        MatchPhase.answering => _choiceGrid(),
        MatchPhase.revealing || MatchPhase.questionEnd => _resultPanel(),
        MatchPhase.matchEnd => _matchEndPanel(),
        MatchPhase.ready => const SizedBox.shrink(),
      },
    );
  }

  Widget _buzzButton() {
    final locked = _engine.isLockedOut(Player.humanId);
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onTapDown: locked ? null : (_) => _controller.humanBuzz(),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: locked ? AppColors.surface : AppColors.human,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: locked ? AppColors.outline : AppColors.human,
                ),
              ),
              child: Center(
                child: Text(
                  locked ? 'この問題はお休み' : '押す!',
                  style: TextStyle(
                    fontSize: locked ? 18 : 40,
                    fontWeight: FontWeight.w800,
                    color: locked ? AppColors.textMuted : const Color(0xFF08111C),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'まちがえても減点はありません',
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _choiceGrid() {
    final mine = _controller.isHumanAnswering;
    final buzzer = _engine.currentBuzz;
    return Column(
      children: [
        SizedBox(
          height: 22,
          child: mine
              ? LinearProgressIndicator(
                  value: _controller.answerProgress,
                  minHeight: 4,
                  backgroundColor: AppColors.outline,
                  valueColor: const AlwaysStoppedAnimation(AppColors.human),
                )
              : Center(
                  child: Text(
                    buzzer == null
                        ? ''
                        : '${_engine.playerById(buzzer.playerId).name} が回答中...',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        // 縦に余った分を割る。固定の縦横比だと画面が横に広いとき行がはみ出す。
        Expanded(
          child: Column(
            children: [
              for (var row = 0; row < _engine.displayChoices.length; row += 2) ...[
                if (row > 0) const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    children: [
                      for (var col = 0; col < 2; col++) ...[
                        if (col > 0) const SizedBox(width: 8),
                        Expanded(child: _choiceButton(row + col, enabled: mine)),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _choiceButton(int index, {required bool enabled}) {
    return Material(
      color: enabled ? AppColors.surfaceHigh : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => _controller.chooseAnswer(index) : null,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outline),
          ),
          child: Text(
            _engine.displayChoices[index],
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: enabled ? AppColors.text : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultPanel() {
    final result = _engine.result;
    final q = _engine.currentQuestion;
    final ready = _engine.phase == MatchPhase.questionEnd;

    final (String headline, Color color) = switch (result?.reason) {
      QuestionEndReason.correct => result!.winnerId == Player.humanId
          ? ('正解!', AppColors.correct)
          : ('${_engine.playerById(result.winnerId!).name} が正解',
              _colors[result.winnerId]!),
      QuestionEndReason.otetsukiLimit => ('おてつき2回でスルー', AppColors.otetsuki),
      QuestionEndReason.timeUp => ('だれも押さずに時間切れ', AppColors.textMuted),
      null => ('', AppColors.textMuted),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          headline,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.correct.withValues(alpha: 0.5)),
          ),
          child: Column(
            children: [
              const Text(
                'こたえ',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              const SizedBox(height: 3),
              Text(
                q.answer,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.correct,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        FilledButton(
          onPressed: ready ? _controller.nextQuestion : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: AppColors.human,
            foregroundColor: const Color(0xFF08111C),
          ),
          child: Text(ready ? 'つぎの問題' : '問題文を最後まで表示中...'),
        ),
      ],
    );
  }

  Widget _matchEndPanel() {
    final winnerId = _engine.leaderId;
    final won = winnerId == Player.humanId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          winnerId == null
              ? '引き分け'
              : won
                  ? 'あなたの勝ち!'
                  : '${_engine.playerById(winnerId).name} の勝ち',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: won ? AppColors.correct : AppColors.text,
          ),
        ),
        const Spacer(),
        FilledButton(
          onPressed: () => Navigator.of(context).maybePop(),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: AppColors.human,
            foregroundColor: const Color(0xFF08111C),
          ),
          child: const Text('ホームにもどる'),
        ),
      ],
    );
  }
}
