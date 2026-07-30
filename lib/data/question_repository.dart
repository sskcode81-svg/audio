import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../game/model/question.dart';

/// 問題データは全問アプリに同梱する。対戦サーバーは問題IDだけを配る想定なので、
/// ここが唯一の本文の出どころになる。オフラインでも一人プレイが成立する。
class QuestionRepository {
  static Future<QuestionBank> load() async {
    final manifest = jsonDecode(
      await rootBundle.loadString('assets/questions/manifest.json'),
    ) as Map<String, dynamic>;

    final units = <QuestionUnit>[];
    for (final entry in manifest['units'] as List) {
      final unitId = (entry as Map<String, dynamic>)['unitId'] as String;
      final raw = jsonDecode(
        await rootBundle.loadString('assets/questions/$unitId.json'),
      ) as Map<String, dynamic>;
      units.add(QuestionUnit.fromJson(raw));
    }
    return QuestionBank(units);
  }
}

class QuestionBank {
  QuestionBank(this.units);

  final List<QuestionUnit> units;

  /// 対戦に出せる問題。早押し適性の低い単元は除いてある。
  /// 教科パックを買っているかどうかでは絞らない（分けるとマッチングが割れ、
  /// 有料コンテンツに出会う機会も消える）。
  List<Question> get battlePool => [
        for (final u in units)
          if (u.battleEligible) ...u.questions,
      ];

  List<Question> get all => [for (final u in units) ...u.questions];

  List<Question> drawForMatch({int count = 12, Random? random}) {
    final pool = battlePool..shuffle(random ?? Random());
    return pool.take(count).toList();
  }
}
