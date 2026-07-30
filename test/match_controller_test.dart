import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hayaoshi_gakuen/core/constants.dart';
import 'package:hayaoshi_gakuen/data/question_repository.dart';
import 'package:hayaoshi_gakuen/game/controller/match_controller.dart';
import 'package:hayaoshi_gakuen/game/engine/cpu_brain.dart';
import 'package:hayaoshi_gakuen/game/engine/match_engine.dart';
import 'package:hayaoshi_gakuen/game/model/match_state.dart';
import 'package:hayaoshi_gakuen/game/model/player.dart';
import 'package:hayaoshi_gakuen/game/model/question.dart';
import 'package:hayaoshi_gakuen/settings/settings_store.dart';
import 'package:hayaoshi_gakuen/ui/screens/match_screen.dart';

/// 全体34文字、確定ポイントは12文字目。
Question _question(int n) => Question(
      id: 'q$n',
      text: 'ぜんふりぶぶんはここまで|かくていしたあとのねんおしがここにつづきます',
      confirmIndex: 12,
      choices: const ['せいかい', 'ちがう1', 'ちがう2', 'ちがう3'],
      answerIndex: 0,
      unitId: 'u',
      subject: 'テスト',
      grade: '中1',
      unitName: 'テスト単元',
    );

const _human = Player(id: Player.humanId, name: 'あなた', isCpu: false);

/// ブレを消して、押す位置を決め打ちできるCPU。
CpuPersonality _fixedCpu(String id, double offset) => CpuPersonality(
      id: id,
      name: id,
      description: 'テスト用',
      buzzOffsetChars: offset,
      jitterChars: 0,
      reactionMs: 200,
      nerve: 100,
    );

({MatchEngine engine, MatchController controller}) _build({
  List<CpuPersonality> cpus = const [],
  int questions = 6,
}) {
  final players = [
    _human,
    for (final c in cpus) Player(id: c.id, name: c.name, isCpu: true),
  ];
  final engine = MatchEngine(
    players: players,
    questions: [for (var i = 0; i < questions; i++) _question(i)],
    winTarget: GameRules.winTargetFor(players.length),
    random: Random(3),
  );
  final controller = MatchController(
    engine: engine,
    settings: SettingsStore(),
    cpus: [
      for (final c in cpus)
        CpuBrain(
          player: players.firstWhere((p) => p.id == c.id),
          personality: c,
          random: Random(3),
        ),
    ],
  );
  return (engine: engine, controller: controller);
}

void main() {
  testWidgets('問題文は100ms/字で1文字ずつ進む', (tester) async {
    final m = _build();
    m.controller.start();

    expect(m.engine.revealedCount, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(m.engine.revealedCount, 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(m.engine.revealedCount, 10);
    m.controller.dispose();
  });

  testWidgets('表示速度は設定で変えられる', (tester) async {
    final m = _build();
    m.controller.settings.revealMsPerChar = 40;
    m.controller.start();

    await tester.pump(const Duration(milliseconds: 400));
    expect(m.engine.revealedCount, 10);
    m.controller.dispose();
  });

  testWidgets('全文が出たあとも猶予のあいだは押せる', (tester) async {
    final m = _build();
    m.controller.start();

    await tester.pump(Duration(milliseconds: 100 * m.engine.currentQuestion.charCount));
    expect(m.engine.isFullyRevealed, isTrue);
    expect(m.engine.phase, MatchPhase.reading, reason: '猶予のあいだはまだ押せる');

    await tester.pump(const Duration(seconds: 2));
    expect(m.controller.canHumanBuzz, isTrue);

    await tester.pump(GameRules.readingGrace);
    expect(m.engine.result!.reason, QuestionEndReason.timeUp);
    m.controller.dispose();
  });

  testWidgets('押すと問題文が止まり、正解すると残りが高速で流れて全文が出る', (tester) async {
    final m = _build();
    m.controller.start();

    await tester.pump(const Duration(milliseconds: 1400));
    final atBuzz = m.engine.revealedCount;
    expect(atBuzz, 14);

    m.controller.humanBuzz();
    await tester.pump(const Duration(milliseconds: 500));
    expect(m.engine.phase, MatchPhase.answering);
    expect(m.engine.revealedCount, atBuzz, reason: '回答中は問題文が止まる');

    m.controller.chooseAnswer(m.engine.answerDisplayIndex);
    await tester.pump(Duration.zero);
    expect(m.engine.phase, MatchPhase.revealing);

    // 残り26文字を25ms/字で流し切る。
    await tester.pump(const Duration(milliseconds: 25 * 30));
    expect(m.engine.revealedText, m.engine.currentQuestion.text);
    expect(m.engine.phase, MatchPhase.questionEnd);
    expect(m.engine.scoreOf(Player.humanId), 1);
    m.controller.dispose();
  });

  testWidgets('おてつき1回目は問題文の表示が再開する', (tester) async {
    final m = _build();
    m.controller.start();

    await tester.pump(const Duration(milliseconds: 1000));
    m.controller.humanBuzz();
    await tester.pump(Duration.zero);

    m.controller.chooseAnswer((m.engine.answerDisplayIndex + 1) % 4);
    await tester.pump(Duration.zero);
    expect(m.engine.phase, MatchPhase.reading);
    expect(m.engine.scoreOf(Player.humanId), 0, reason: '減点しない');

    await tester.pump(const Duration(milliseconds: 300));
    expect(m.engine.revealedCount, 13, reason: '止まった続きから再開する');
    m.controller.dispose();
  });

  testWidgets('4択が時間切れになるとおてつき扱いになる', (tester) async {
    final m = _build();
    m.controller.start();

    await tester.pump(const Duration(milliseconds: 1000));
    m.controller.humanBuzz();
    await tester.pump(GameRules.answerTimeLimit + const Duration(milliseconds: 100));

    expect(m.engine.otetsukiCount, 1);
    expect(m.engine.isLockedOut(Player.humanId), isTrue);
    expect(m.engine.scoreOf(Player.humanId), 0);
    m.controller.dispose();
  });

  testWidgets('CPUは決めた文字数に達してから反応時間ぶん遅れて押す', (tester) async {
    final m = _build(cpus: [_fixedCpu('cpu', 0)]);
    m.controller.start();

    // 確定ポイント(12文字目)まで進んでも、反応時間の200msぶんはまだ押されない。
    await tester.pump(const Duration(milliseconds: 1200));
    expect(m.engine.phase, MatchPhase.reading);

    await tester.pump(const Duration(milliseconds: 250));
    expect(m.engine.phase, MatchPhase.answering);
    expect(m.engine.currentBuzz!.playerId, 'cpu');
    expect(m.engine.currentBuzz!.charIndex, greaterThanOrEqualTo(12));
    m.controller.dispose();
  });

  testWidgets('前のめりなCPUのほうが先に押す', (tester) async {
    final m = _build(cpus: [_fixedCpu('osoi', 6), _fixedCpu('hayai', -6)]);
    m.controller.start();

    await tester.pump(const Duration(milliseconds: 800));
    expect(m.engine.currentBuzz!.playerId, 'hayai');
    m.controller.dispose();
  });

  testWidgets('MatchScreen が組み上がり、早押しから結果まで進む', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final bank = QuestionBank([
      QuestionUnit(
        unitId: 'u',
        subject: 'テスト',
        grade: '中1',
        unitName: 'テスト単元',
        battleEligible: true,
        questions: [for (var i = 0; i < 6; i++) _question(i)],
      ),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: MatchScreen(bank: bank, settings: SettingsStore()),
    ));

    expect(find.text('押す!'), findsOneWidget);
    expect(find.text('あなた'), findsOneWidget);
    expect(find.text('第1問'), findsOneWidget);
    expect(find.text('おてつき 0/2'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('押す!'));
    await tester.pump(Duration.zero);

    // 4択が出る。
    expect(find.text('せいかい'), findsOneWidget);
    await tester.tap(find.text('せいかい'));
    await tester.pump(Duration.zero);

    expect(find.text('正解!'), findsOneWidget);

    // 高速表示が終わると確定ポイントの説明と「つぎの問題」が出る。
    await tester.pump(const Duration(milliseconds: 25 * 45));
    expect(find.text('ここで答えが確定'), findsOneWidget);
    expect(find.text('つぎの問題'), findsOneWidget);

    await tester.tap(find.text('つぎの問題'));
    await tester.pump(Duration.zero);
    expect(find.text('第2問'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
