import 'package:characters/characters.dart';

/// 1問。`confirmIndex` は確定ポイントの文字インデックスで、
/// 作問ソースの `|` から tools/build_questions.dart が計算したもの。
class Question {
  Question({
    required this.id,
    required this.text,
    required this.confirmIndex,
    required this.choices,
    required this.answerIndex,
    required this.unitId,
    required this.subject,
    required this.grade,
    required this.unitName,
  }) : glyphs = List.unmodifiable(text.characters);

  final String id;
  final String text;
  final int confirmIndex;
  final List<String> choices;
  final int answerIndex;
  final String unitId;
  final String subject;
  final String grade;
  final String unitName;

  /// 書記素クラスタ単位。UTF-16 コード単位で数えると絵文字や結合文字で崩れる。
  final List<String> glyphs;

  int get charCount => glyphs.length;

  /// 確定してから問題文が終わるまでの距離。早押しの勝負所はここ。
  int get charsAfterConfirm => charCount - confirmIndex;

  String get answer => choices[answerIndex];

  String prefix(int count) => glyphs.take(count.clamp(0, charCount)).join();

  factory Question.fromJson(
    Map<String, dynamic> json, {
    required String unitId,
    required String subject,
    required String grade,
    required String unitName,
  }) {
    return Question(
      id: json['id'] as String,
      text: json['text'] as String,
      confirmIndex: json['confirmIndex'] as int,
      choices: List<String>.from(json['choices'] as List),
      answerIndex: json['answerIndex'] as int,
      unitId: unitId,
      subject: subject,
      grade: grade,
      unitName: unitName,
    );
  }
}

class QuestionUnit {
  const QuestionUnit({
    required this.unitId,
    required this.subject,
    required this.grade,
    required this.unitName,
    required this.battleEligible,
    required this.questions,
  });

  final String unitId;
  final String subject;
  final String grade;
  final String unitName;

  /// false の単元は対戦プールに入れない。用語が数個しかなく早押し適性が低いため、
  /// 混ぜると「押せない試合」が生まれる。検定モード専用。
  final bool battleEligible;

  final List<Question> questions;

  factory QuestionUnit.fromJson(Map<String, dynamic> json) {
    final unitId = json['unitId'] as String;
    final subject = json['subject'] as String;
    final grade = json['grade'] as String;
    final unitName = json['unitName'] as String;
    return QuestionUnit(
      unitId: unitId,
      subject: subject,
      grade: grade,
      unitName: unitName,
      battleEligible: json['battleEligible'] as bool,
      questions: [
        for (final q in json['questions'] as List)
          Question.fromJson(
            q as Map<String, dynamic>,
            unitId: unitId,
            subject: subject,
            grade: grade,
            unitName: unitName,
          ),
      ],
    );
  }
}
