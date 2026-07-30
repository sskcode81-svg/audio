import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hayaoshi_gakuen/game/engine/cpu_brain.dart';
import 'package:hayaoshi_gakuen/game/model/player.dart';
import 'package:hayaoshi_gakuen/game/model/question.dart';

final _question = Question(
  id: 'q',
  text: 'ぜんふりのぶぶんがここにあって|かくていしたあとのねんおしがここにつづきます',
  confirmIndex: 15,
  choices: const ['せいかい', 'ちがう1', 'ちがう2', 'ちがう3'],
  answerIndex: 0,
  unitId: 'u',
  subject: 's',
  grade: 'g',
  unitName: 'n',
);

CpuBrain _brain(CpuPersonality p, int seed) => CpuBrain(
      player: Player(id: p.id, name: p.name, isCpu: true),
      personality: p,
      random: Random(seed),
    );

({double buzzIndex, double accuracy}) _sample(CpuPersonality p, {int n = 4000}) {
  final brain = _brain(p, 1);
  var indexSum = 0.0;
  var correct = 0;
  for (var i = 0; i < n; i++) {
    final plan = brain.planFor(_question);
    indexSum += plan.buzzAtCharIndex;
    if (plan.willAnswerCorrectly) correct++;
  }
  return (buzzIndex: indexSum / n, accuracy: correct / n);
}

void main() {
  test('ロスターは押すタイミングだけで性格差をつけている', () {
    final gui = cpuRoster.firstWhere((p) => p.id == 'gui');
    final massugu = cpuRoster.firstWhere((p) => p.id == 'massugu');
    final jikkuri = cpuRoster.firstWhere((p) => p.id == 'jikkuri');

    final g = _sample(gui);
    final m = _sample(massugu);
    final j = _sample(jikkuri);

    expect(g.buzzIndex, lessThan(m.buzzIndex));
    expect(m.buzzIndex, lessThan(j.buzzIndex));
  });

  test('確定より前に押すほど正答率が下がる', () {
    final gui = _sample(cpuRoster.firstWhere((p) => p.id == 'gui'));
    final jikkuri = _sample(cpuRoster.firstWhere((p) => p.id == 'jikkuri'));

    expect(gui.accuracy, lessThan(jikkuri.accuracy));
    // 遅いCPUは確定を見届けてから押すので、ほぼ落とさない。
    expect(jikkuri.accuracy, greaterThan(0.85));
    // 突っこむCPUは前フリからの推測になるので、そこそこ落とす。
    expect(gui.accuracy, lessThan(0.8));
  });

  test('確定ポイントを過ぎてから押せば知識では落とさない', () {
    const sure = CpuPersonality(
      id: 'sure',
      name: '確定後',
      description: 'テスト用',
      buzzOffsetChars: 12,
      jitterChars: 0,
      reactionMs: 200,
      nerve: 3,
    );
    final result = _sample(sure);
    expect(result.buzzIndex, closeTo(_question.confirmIndex + 12, 0.01));
    expect(result.accuracy, greaterThan(0.9));
  });

  test('押す位置は問題文の範囲に収まる', () {
    final brain = _brain(cpuRoster.first, 3);
    for (var i = 0; i < 2000; i++) {
      final plan = brain.planFor(_question);
      expect(plan.buzzAtCharIndex, inInclusiveRange(1, _question.charCount));
    }
  });

  test('不正解を選ぶときは正解以外から選ぶ', () {
    final brain = _brain(cpuRoster.first, 5);
    for (var i = 0; i < 200; i++) {
      expect(brain.pickWrongChoice(4, 2), isNot(2));
    }
  });
}
