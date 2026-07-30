import 'dart:math';

import '../model/player.dart';
import '../model/question.dart';

/// CPUの性格。
///
/// CPUは常に答えを知っている前提にする。知識量で差をつけないのは、このゲームの
/// 中核となる仮説そのもの。差がつくのは「確定ポイントの何文字前後で押すか」だけ。
///
/// そのうえで、確定ポイントより前に押した場合は、確定ポイントからの距離に応じて
/// 正答確率が下がる。まだ聞いていないのだから当てずっぽうになる、という当たり前を
/// 入れることで、「早く押すほど危ない」という前フリ勝負の構造がCPU側にも出る。
class CpuPersonality {
  const CpuPersonality({
    required this.id,
    required this.name,
    required this.description,
    required this.buzzOffsetChars,
    required this.jitterChars,
    required this.reactionMs,
    required this.nerve,
  });

  final String id;
  final String name;
  final String description;

  /// 確定ポイントからの相対位置（文字）。負なら確定前に突っこむ。
  final double buzzOffsetChars;

  /// 押すタイミングのブレ幅（文字）。
  final double jitterChars;

  /// 押すと決めてから実際に押すまでの反応時間。人間に勝ち目を残すため。
  final int reactionMs;

  /// 確定前に押しても正解を拾える度合い。大きいほど前フリからの推測が強い。
  final double nerve;

  /// 4択の1つを選ぶまでの思考時間。
  Duration thinkTime(Random random) =>
      Duration(milliseconds: 500 + random.nextInt(600));
}

/// 初期ロスター。オフセットだけで性格差を作っている。
const List<CpuPersonality> cpuRoster = [
  CpuPersonality(
    id: 'gui',
    name: 'グイグイ',
    description: '確定より前に突っこむ。速いがミスも多い',
    buzzOffsetChars: -6,
    jitterChars: 3,
    reactionMs: 170,
    nerve: 5.5,
  ),
  CpuPersonality(
    id: 'massugu',
    name: 'マッスグ',
    description: '確定した直後に押す。素直で安定',
    buzzOffsetChars: 1,
    jitterChars: 2,
    reactionMs: 220,
    nerve: 4,
  ),
  CpuPersonality(
    id: 'jikkuri',
    name: 'ジックリ',
    description: '確定を見届けてから押す。遅いが確実',
    buzzOffsetChars: 6,
    jitterChars: 3,
    reactionMs: 270,
    nerve: 3,
  ),
];

class CpuPlan {
  const CpuPlan({required this.buzzAtCharIndex, required this.willAnswerCorrectly});

  /// 何文字目まで出たら押すか。
  final int buzzAtCharIndex;

  /// この問題で正解を選べるか。押すタイミングだけから決まる。
  final bool willAnswerCorrectly;
}

class CpuBrain {
  CpuBrain({
    required this.player,
    required this.personality,
    Random? random,
  }) : _random = random ?? Random();

  final Player player;
  final CpuPersonality personality;
  final Random _random;

  Duration get reactionDelay => Duration(milliseconds: personality.reactionMs);

  Duration thinkTime() => personality.thinkTime(_random);

  CpuPlan planFor(Question question) {
    final target = (question.confirmIndex +
            personality.buzzOffsetChars +
            _gaussian() * personality.jitterChars)
        .round()
        .clamp(1, question.charCount);

    final charsEarly = question.confirmIndex - target;
    final accuracy = charsEarly <= 0
        ? 0.96
        : 0.96 * exp(-charsEarly / personality.nerve);

    return CpuPlan(
      buzzAtCharIndex: target,
      willAnswerCorrectly: _random.nextDouble() < accuracy,
    );
  }

  /// 不正解を選ぶときに、正解以外からランダムに1つ。
  int pickWrongChoice(int choiceCount, int answerDisplayIndex) {
    final candidates = [
      for (var i = 0; i < choiceCount; i++)
        if (i != answerDisplayIndex) i,
    ];
    return candidates[_random.nextInt(candidates.length)];
  }

  double _gaussian() {
    final u1 = 1.0 - _random.nextDouble();
    final u2 = 1.0 - _random.nextDouble();
    return sqrt(-2.0 * log(u1)) * cos(2.0 * pi * u2);
  }
}
