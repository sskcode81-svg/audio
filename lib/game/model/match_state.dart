enum MatchPhase {
  /// 開始前。
  ready,

  /// 問題文を出している最中。全文が出たあとの猶予もここに含む。
  reading,

  /// 誰かが押して4択の回答待ち。
  answering,

  /// 決着後、残りの問題文を高速で流し切っている最中。
  revealing,

  /// この問題が終わり、次を待っている。
  questionEnd,

  /// 試合終了。
  matchEnd,
}

enum QuestionEndReason {
  /// 誰かが正解した。
  correct,

  /// おてつきが上限に達したのでこの問題はスルー。
  otetsukiLimit,

  /// 誰も押さずに時間切れ。
  timeUp,
}

enum BuzzRejection {
  /// 問題文を読んでいる最中ではない。
  wrongPhase,

  /// この問題ではすでにおてつきしている。
  lockedOut,
}

class QuestionResult {
  const QuestionResult({
    required this.questionId,
    required this.winnerId,
    required this.reason,
  });

  final String questionId;
  final String? winnerId;
  final QuestionEndReason reason;
}

/// 押下イベント。判定はサーバー到着時刻ではなくこの情報で行う。
/// 勝敗に使うのは [charIndex]（表示位置）であって時刻ではない。
class BuzzEvent {
  const BuzzEvent({
    required this.playerId,
    required this.questionId,
    required this.charIndex,
    required this.confirmIndex,
    required this.elapsedMs,
    required this.clientTimestampUtc,
  });

  final String playerId;
  final String questionId;

  /// 押した時点で表示されていた文字数。
  final int charIndex;
  final int confirmIndex;

  /// 問題文の表示開始からの経過ミリ秒（クライアント計測）。
  final int elapsedMs;
  final DateTime clientTimestampUtc;

  /// 確定ポイントより何文字手前で押したか。正なら前のめり、負なら確定後。
  int get charsBeforeConfirm => confirmIndex - charIndex;
}

class BuzzResult {
  const BuzzResult.accepted(this.event) : rejection = null;
  const BuzzResult.rejected(this.rejection) : event = null;

  final BuzzEvent? event;
  final BuzzRejection? rejection;

  bool get accepted => event != null;
}

class AnswerResult {
  const AnswerResult({
    required this.playerId,
    required this.correct,
    required this.questionOver,
  });

  final String playerId;
  final bool correct;

  /// false なら、おてつき1回目なので問題文の表示が再開する。
  final bool questionOver;
}
