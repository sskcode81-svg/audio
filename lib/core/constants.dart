/// ゲームルールの数値はすべてここに集約する。
///
/// 各値の根拠は CLAUDE.md の「検証済みの事実」と「確定した設計判断」にある。
/// 変更するときは、その根拠を上書きする理由があるか先に確認すること。
class GameRules {
  const GameRules._();

  /// 問題文の1文字ずつ表示。プロトタイプ検証で最適だった値。
  static const int defaultRevealMsPerChar = 100;
  static const int minRevealMsPerChar = 40;
  static const int maxRevealMsPerChar = 250;

  /// 決着後に残りを流し切る速度。押せなかった人に全文を見せるため必須。
  static const int flushRevealMsPerChar = 25;

  /// おてつきは1問につき全体で2回まで。2回目でその問題はスルー。減点はしない。
  static const int otetsukiLimitPerQuestion = 2;

  /// 押したあと4択を選ぶまでの制限時間。時間切れはおてつき扱い。
  static const Duration answerTimeLimit = Duration(seconds: 5);

  /// 問題文を出し切ったあとも押せる猶予。ここが無いと最後まで聞いた人が押せない。
  static const Duration readingGrace = Duration(seconds: 4);

  /// 4人対戦 = 4問先取 / 2人対戦 = 3問先取。
  static int winTargetFor(int playerCount) => playerCount >= 4 ? 4 : 3;
}
