import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hayaoshi_gakuen/game/engine/match_engine.dart';
import 'package:hayaoshi_gakuen/game/model/match_state.dart';
import 'package:hayaoshi_gakuen/game/model/player.dart';
import 'package:hayaoshi_gakuen/game/model/question.dart';
import 'package:hayaoshi_gakuen/logging/event_log.dart';

const _players = [
  Player(id: Player.humanId, name: 'あなた', isCpu: false),
  Player(id: 'a', name: 'A', isCpu: true),
  Player(id: 'b', name: 'B', isCpu: true),
  Player(id: 'c', name: 'C', isCpu: true),
];

Question _question(int n) => Question(
      id: 'q$n',
      text: 'ぜんふりのぶぶんがここにあって|かくていしたあとのねんおしがここにつづきます',
      confirmIndex: 15,
      choices: const ['せいかい', 'ちがう1', 'ちがう2', 'ちがう3'],
      answerIndex: 0,
      unitId: 'u',
      subject: 's',
      grade: 'g',
      unitName: 'n',
    );

MatchEngine _engine({int questions = 12, GameEventSink? log}) => MatchEngine(
      players: _players,
      questions: [for (var i = 0; i < questions; i++) _question(i)],
      winTarget: 4,
      log: log,
      // 選択肢の並べ替えを固定して、正解の位置をテストから決め打ちできるようにする。
      random: Random(7),
    );

/// 正解の表示位置を選んで答える。
AnswerResult _answerCorrectly(MatchEngine e) =>
    e.submitAnswer(e.answerDisplayIndex);

AnswerResult _answerWrongly(MatchEngine e) =>
    e.submitAnswer((e.answerDisplayIndex + 1) % e.displayChoices.length);

void _revealTo(MatchEngine e, int chars) {
  while (e.revealedCount < chars && e.revealNext()) {}
}

/// 決着後の高速表示を最後まで回す。
void _flush(MatchEngine e) {
  while (e.revealNext()) {}
  e.completeReveal();
}

void main() {
  group('問題文の表示', () {
    test('1文字ずつ進み、全文を出し切ると止まる', () {
      final e = _engine()..startQuestion();
      expect(e.revealedCount, 0);

      e.revealNext();
      expect(e.revealedCount, 1);
      expect(e.revealedText, 'ぜ');

      _revealTo(e, e.currentQuestion.charCount);
      expect(e.isFullyRevealed, isTrue);
      expect(e.revealNext(), isFalse);
      expect(e.revealedText, e.currentQuestion.text);
    });
  });

  group('早押しと判定', () {
    test('正解すると1点入り、決着後の高速表示に移る', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 20);

      expect(e.buzz(Player.humanId, elapsedMs: 2000).accepted, isTrue);
      expect(e.phase, MatchPhase.answering);

      final result = _answerCorrectly(e);
      expect(result.correct, isTrue);
      expect(e.scoreOf(Player.humanId), 1);
      expect(e.phase, MatchPhase.revealing);
      expect(e.result!.reason, QuestionEndReason.correct);
    });

    test('押した位置は文字インデックスで記録される', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 9);

      final result = e.buzz(Player.humanId, elapsedMs: 900);
      final event = result.event!;
      expect(event.charIndex, 9);
      expect(event.confirmIndex, 15);
      expect(event.charsBeforeConfirm, 6);
    });

    test('読み上げ中でなければ押せない', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);
      e.buzz('a', elapsedMs: 1000);

      final second = e.buzz('b', elapsedMs: 1010);
      expect(second.accepted, isFalse);
      expect(second.rejection, BuzzRejection.wrongPhase);
    });
  });

  group('おてつき', () {
    test('減点はされず、その問題を休むだけになる', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);
      e.buzz(Player.humanId, elapsedMs: 1000);

      final result = _answerWrongly(e);
      expect(result.correct, isFalse);
      expect(result.questionOver, isFalse);
      expect(e.scoreOf(Player.humanId), 0, reason: '減点しない');
      expect(e.isLockedOut(Player.humanId), isTrue);
      expect(e.phase, MatchPhase.reading, reason: '問題文の表示が再開する');
    });

    test('休んでいる人は同じ問題でもう一度は押せない', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);
      e.buzz(Player.humanId, elapsedMs: 1000);
      _answerWrongly(e);

      final again = e.buzz(Player.humanId, elapsedMs: 1200);
      expect(again.accepted, isFalse);
      expect(again.rejection, BuzzRejection.lockedOut);
    });

    test('全体で2回に達するとその問題はスルーになる', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);

      e.buzz('a', elapsedMs: 1000);
      _answerWrongly(e);
      expect(e.phase, MatchPhase.reading);

      e.buzz('b', elapsedMs: 1200);
      final second = _answerWrongly(e);

      expect(second.questionOver, isTrue);
      expect(e.otetsukiCount, 2);
      expect(e.result!.reason, QuestionEndReason.otetsukiLimit);
      expect(e.result!.winnerId, isNull);
      expect(e.scores.values.every((s) => s == 0), isTrue);
    });

    test('時間切れはおてつき扱いだが減点はしない', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);
      e.buzz(Player.humanId, elapsedMs: 1000);

      e.submitAnswer(null);
      expect(e.otetsukiCount, 1);
      expect(e.scoreOf(Player.humanId), 0);
      expect(e.isLockedOut(Player.humanId), isTrue);
    });

    test('おてつきの記録は次の問題に持ち越さない', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 10);
      e.buzz(Player.humanId, elapsedMs: 1000);
      _answerWrongly(e);
      e.expireReading();
      _flush(e);

      e.startQuestion();
      expect(e.otetsukiCount, 0);
      expect(e.isLockedOut(Player.humanId), isFalse);
    });
  });

  group('決着後の全文表示', () {
    test('決着しても残りを最後まで出し切れる', () {
      final e = _engine()..startQuestion();
      _revealTo(e, 20);
      e.buzz('a', elapsedMs: 2000);
      _answerCorrectly(e);

      expect(e.phase, MatchPhase.revealing);
      expect(e.isFullyRevealed, isFalse);

      _flush(e);
      expect(e.revealedText, e.currentQuestion.text);
      expect(e.phase, MatchPhase.questionEnd);
    });

    test('誰も押さなければ時間切れでスルーになる', () {
      final e = _engine()..startQuestion();
      _revealTo(e, e.currentQuestion.charCount);
      e.expireReading();

      expect(e.result!.reason, QuestionEndReason.timeUp);
      expect(e.result!.winnerId, isNull);
      expect(e.phase, MatchPhase.revealing);
    });
  });

  group('先取', () {
    test('4人対戦は4問先取で終わる', () {
      final e = _engine();
      for (var i = 0; i < 4; i++) {
        e.startQuestion();
        _revealTo(e, 20);
        e.buzz('a', elapsedMs: 2000);
        _answerCorrectly(e);
        _flush(e);
      }
      expect(e.scoreOf('a'), 4);
      expect(e.phase, MatchPhase.matchEnd);
      expect(e.leaderId, 'a');
    });

    test('3点では終わらない', () {
      final e = _engine();
      for (var i = 0; i < 3; i++) {
        e.startQuestion();
        _revealTo(e, 20);
        e.buzz('a', elapsedMs: 2000);
        _answerCorrectly(e);
        _flush(e);
      }
      expect(e.phase, MatchPhase.questionEnd);
    });

    test('問題を使い切っても試合は終わる', () {
      final e = _engine(questions: 2);
      for (var i = 0; i < 2; i++) {
        e.startQuestion();
        _revealTo(e, e.currentQuestion.charCount);
        e.expireReading();
        _flush(e);
      }
      expect(e.phase, MatchPhase.matchEnd);
    });
  });

  group('ログ', () {
    test('出題・押下・正誤・決着がすべて残る', () {
      final log = InMemoryEventSink();
      final e = _engine(log: log)..startQuestion();
      _revealTo(e, 12);
      e.buzz(Player.humanId, elapsedMs: 1200);
      _answerCorrectly(e);
      _flush(e);

      expect(
        log.events.map((e) => e.type).toList(),
        ['question_presented', 'buzz_pressed', 'answer_submitted', 'question_resolved'],
      );

      final buzz = log.events[1].toJson();
      expect(buzz['charIndex'], 12);
      expect(buzz['charsBeforeConfirm'], 3);
      expect(buzz['clientTimestampUtc'], isA<String>());
    });
  });
}
