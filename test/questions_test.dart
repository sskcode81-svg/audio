import 'dart:convert';
import 'dart:io';

import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hayaoshi_gakuen/game/model/question.dart';

/// ビルド済みの同梱データが早押しとして成立する形になっているかを検証する。
/// tools/build_questions.dart と同じ条件を、アプリが実際に読む側から確認する。
void main() {
  final manifest = jsonDecode(
    File('assets/questions/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  final units = [
    for (final entry in manifest['units'] as List)
      QuestionUnit.fromJson(
        jsonDecode(
          File('assets/questions/${(entry as Map)['unitId']}.json')
              .readAsStringSync(),
        ) as Map<String, dynamic>,
      ),
  ];
  final all = [for (final u in units) ...u.questions];

  test('数十問が同梱されている', () {
    expect(all.length, greaterThanOrEqualTo(30));
  });

  test('問題IDは重複しない', () {
    expect(all.map((q) => q.id).toSet().length, all.length);
  });

  test('確定ポイントが本文の範囲に収まっている', () {
    for (final q in all) {
      expect(q.confirmIndex, greaterThan(0), reason: q.id);
      expect(q.confirmIndex, lessThan(q.charCount), reason: q.id);
      expect(q.charCount, q.text.characters.length, reason: q.id);
    }
  });

  test('確定してから問題文が終わるまで25文字以上ある', () {
    for (final q in all) {
      expect(q.charsAfterConfirm, greaterThanOrEqualTo(25), reason: q.id);
    }
  });

  test('全体40〜75文字に収まっている', () {
    for (final q in all) {
      expect(q.charCount, inInclusiveRange(40, 75), reason: q.id);
    }
  });

  test('選択肢は4つで重複がなく、正解が含まれる', () {
    for (final q in all) {
      expect(q.choices.length, 4, reason: q.id);
      expect(q.choices.toSet().length, 4, reason: q.id);
      expect(q.answerIndex, inInclusiveRange(0, 3), reason: q.id);
    }
  });

  test('正解の位置は先頭に偏っていない', () {
    final atZero = all.where((q) => q.answerIndex == 0).length;
    expect(atZero, lessThan(all.length * 0.6));
  });

  test('問題文に答えがそのまま出てこない', () {
    for (final q in all) {
      expect(q.text.contains(q.answer), isFalse, reason: q.id);
    }
  });

  test('早押し適性の低い単元は対戦プールに入っていない', () {
    final excluded = units.where((u) => !u.battleEligible);
    expect(excluded, isNotEmpty, reason: '検定モード専用の単元が1つは要る');
    for (final u in excluded) {
      expect(u.questions, isNotEmpty);
    }
  });

  test('1ファイル1単元になっている', () {
    expect(units.map((u) => u.unitId).toSet().length, units.length);
    for (final u in units) {
      expect(u.questions.every((q) => q.unitId == u.unitId), isTrue);
    }
  });
}
