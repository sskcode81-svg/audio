// 作問ソース (assets/questions/src/*.json) を検証し、確定ポイントの `|` を
// 文字インデックスに変換して assets/questions/*.json に出力する。
//
//   dart run tools/build_questions.dart
//
// LLM は日本語の文字数を正確に数えられないため、作問側には `|` だけを置かせ、
// 数値インデックスはここで計算する。検証に落ちたらビルドを失敗させる。

import 'dart:convert';
import 'dart:io';

import 'package:characters/characters.dart';

const int minCharCount = 40;
const int maxCharCount = 75;
const int minCharsAfterConfirm = 25;
const int minConfirmIndex = 8;
const int choiceCount = 4;

void main(List<String> args) {
  final srcDir = Directory('assets/questions/src');
  final outDir = Directory('assets/questions');

  if (!srcDir.existsSync()) {
    stderr.writeln('作問ソースが見つかりません: ${srcDir.path}');
    exit(1);
  }

  final srcFiles = srcDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final errors = <String>[];
  final seenQuestionIds = <String, String>{};
  final seenUnitIds = <String>{};
  final units = <Map<String, Object?>>[];
  final confirmIndices = <int>[];
  final charCounts = <int>[];

  for (final file in srcFiles) {
    final name = file.uri.pathSegments.last;
    final Object? raw;
    try {
      raw = jsonDecode(file.readAsStringSync());
    } on FormatException catch (e) {
      errors.add('$name: JSONとして読めません ($e)');
      continue;
    }
    if (raw is! Map<String, Object?>) {
      errors.add('$name: トップレベルがオブジェクトではありません');
      continue;
    }

    final unitId = raw['unitId'];
    if (unitId is! String || unitId.isEmpty) {
      errors.add('$name: unitId がありません');
      continue;
    }
    if (!seenUnitIds.add(unitId)) {
      errors.add('$name: unitId が重複しています ($unitId)');
      continue;
    }
    for (final key in ['subject', 'grade', 'unitName']) {
      if (raw[key] is! String || (raw[key] as String).isEmpty) {
        errors.add('$name: $key がありません');
      }
    }
    if (raw['battleEligible'] is! bool) {
      errors.add('$name: battleEligible (bool) がありません');
    }

    final rawQuestions = raw['questions'];
    if (rawQuestions is! List || rawQuestions.isEmpty) {
      errors.add('$name: questions が空です');
      continue;
    }

    final built = <Map<String, Object?>>[];
    for (var i = 0; i < rawQuestions.length; i++) {
      final where = '$name[$i]';
      final q = rawQuestions[i];
      if (q is! Map<String, Object?>) {
        errors.add('$where: 問題がオブジェクトではありません');
        continue;
      }

      final id = q['id'];
      if (id is! String || id.isEmpty) {
        errors.add('$where: id がありません');
        continue;
      }
      final duplicateOf = seenQuestionIds[id];
      if (duplicateOf != null) {
        errors.add('$where: id が $duplicateOf と重複しています ($id)');
        continue;
      }
      seenQuestionIds[id] = where;

      final rawText = q['text'];
      if (rawText is! String) {
        errors.add('$where ($id): text がありません');
        continue;
      }

      final markerCount = rawText.characters.where((c) => c == '|').length;
      if (markerCount != 1) {
        errors.add('$where ($id): 確定ポイントの `|` はちょうど1つ必要です (現在 $markerCount 個)');
        continue;
      }

      final parts = rawText.split('|');
      final confirmIndex = parts[0].characters.length;
      final text = parts.join();
      final charCount = text.characters.length;
      final afterConfirm = charCount - confirmIndex;

      if (charCount < minCharCount || charCount > maxCharCount) {
        errors.add(
          '$where ($id): 全体 $charCount 文字。$minCharCount〜$maxCharCount 文字にしてください',
        );
      }
      if (afterConfirm < minCharsAfterConfirm) {
        errors.add(
          '$where ($id): 確定後 $afterConfirm 文字。$minCharsAfterConfirm 文字以上残してください'
          '（ここが短いとただの読み上げクイズになる）',
        );
      }
      if (confirmIndex < minConfirmIndex) {
        errors.add(
          '$where ($id): 確定ポイントが $confirmIndex 文字目。前フリが短すぎます'
          '（$minConfirmIndex 文字以上）',
        );
      }

      final answer = q['answer'];
      final distractors = q['distractors'];
      if (answer is! String || answer.isEmpty) {
        errors.add('$where ($id): answer がありません');
        continue;
      }
      if (distractors is! List || distractors.length != choiceCount - 1) {
        errors.add('$where ($id): distractors は ${choiceCount - 1} 個必要です');
        continue;
      }
      final choices = <String>[answer, ...distractors.cast<String>()];
      if (choices.toSet().length != choiceCount) {
        errors.add('$where ($id): 選択肢に重複があります');
        continue;
      }
      if (choices.any((c) => c.isEmpty)) {
        errors.add('$where ($id): 空の選択肢があります');
        continue;
      }
      if (text.contains(answer)) {
        errors.add('$where ($id): 問題文に答え「$answer」がそのまま含まれています');
      }

      // 出力段階で id 由来の決定的な順に並べ替える。作問ソースは常に answer が
      // 先頭なので、そのまま出すと正解の位置が固定されてしまう。
      final ordered = _deterministicShuffle(choices, id);

      confirmIndices.add(confirmIndex);
      charCounts.add(charCount);
      built.add({
        'id': id,
        'text': text,
        'confirmIndex': confirmIndex,
        'charCount': charCount,
        'choices': ordered,
        'answerIndex': ordered.indexOf(answer),
      });
    }

    units.add({
      'unitId': unitId,
      'subject': raw['subject'],
      'grade': raw['grade'],
      'unitName': raw['unitName'],
      'battleEligible': raw['battleEligible'],
      'questions': built,
    });
  }

  if (errors.isNotEmpty) {
    stderr.writeln('作問データの検証に失敗しました (${errors.length}件):\n');
    for (final e in errors) {
      stderr.writeln('  - $e');
    }
    exit(1);
  }

  for (final file in outDir.listSync().whereType<File>()) {
    if (file.path.endsWith('.json')) file.deleteSync();
  }

  const encoder = JsonEncoder.withIndent('  ');
  for (final unit in units) {
    File('${outDir.path}/${unit['unitId']}.json')
        .writeAsStringSync('${encoder.convert(unit)}\n');
  }
  File('${outDir.path}/manifest.json').writeAsStringSync('${encoder.convert({
        'units': [
          for (final u in units)
            {
              'unitId': u['unitId'],
              'subject': u['subject'],
              'grade': u['grade'],
              'unitName': u['unitName'],
              'battleEligible': u['battleEligible'],
              'questionCount': (u['questions'] as List).length,
            },
        ],
      })}\n');

  final total = charCounts.length;
  final battleCount = units
      .where((u) => u['battleEligible'] == true)
      .fold<int>(0, (n, u) => n + (u['questions'] as List).length);
  stdout.writeln('OK: ${units.length}単元 / $total問 (対戦プール $battleCount問)');
  stdout.writeln('  平均 ${_mean(charCounts).toStringAsFixed(1)}文字 '
      '/ 確定ポイント平均 ${_mean(confirmIndices).toStringAsFixed(1)}文字目 '
      '/ 確定後平均 ${(_mean(charCounts) - _mean(confirmIndices)).toStringAsFixed(1)}文字');
}

double _mean(List<int> xs) =>
    xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;

List<String> _deterministicShuffle(List<String> choices, String seed) {
  var h = 2166136261;
  for (final unit in seed.codeUnits) {
    h = ((h ^ unit) * 16777619) & 0xFFFFFFFF;
  }
  final out = [...choices];
  for (var i = out.length - 1; i > 0; i--) {
    h = (h * 1103515245 + 12345) & 0x7FFFFFFF;
    final j = h % (i + 1);
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}
