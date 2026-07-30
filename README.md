# 早押学園

小学校高学年〜中学生向けの、学習範囲に限定した早押しクイズアプリ（Flutter / iOS・Android・Web）。

設計の背景と、確定済みの設計判断は **[CLAUDE.md](CLAUDE.md)** にまとめてある。仕様の判断はそちらが正。

## いま動くもの（M1: 早押しコアループ）

- 一人プレイ + CPU3体。CPUは常に答えを知っていて、**確定ポイントの何文字前後で押すか**だけで性格差がつく
- 問題文の1文字ずつ表示（既定100ms/字、設定画面で変更可）
- 早押し → 4択 → 判定 → 決着後に残りを25ms/字で流し切り、**確定ポイントと各自が押した位置**を全文の上に重ねて表示
- 4問先取 / おてつきは全体2回でその問題はスルー、減点なし
- 41問・6単元を同梱（うち対戦プール35問）

アカウント、課金、マッチング、検定、キャラ育成はまだ無い。

## 動かす

```bash
flutter pub get
flutter run
```

## 開発

```bash
flutter analyze
flutter test
dart run tools/build_questions.dart   # 作問データの検証とビルド
```

### 作問を足すとき

1. `assets/questions/src/<unitId>.json` を **1単元1ファイル**で追加する
2. 問題文の確定ポイントに半角の縦棒 `|` を1つ入れる（文字インデックスは書かない）
3. `dart run tools/build_questions.dart` を実行する

ビルドツールが全体40〜75文字・確定後25文字以上・選択肢4つ・答えが問題文に出ていないことを検証し、
落ちたらビルドを失敗させる。`assets/questions/*.json` は生成物なので直接編集しない。

## 構成

```
lib/
  core/constants.dart            ゲームルールの数値（1箇所に集約）
  game/model/                    Question / MatchState / Player / BuzzEvent
  game/engine/match_engine.dart  早押しのルール本体（純粋Dart・Flutter非依存）
  game/engine/cpu_brain.dart     CPUの押下判断（純粋Dart）
  game/controller/               タイマーを与えてCPU戦にする層
  data/                          同梱JSONのロード
  logging/event_log.dart         出題・押下・正誤のイベントスキーマ
  ui/                            画面
tools/build_questions.dart       作問ビルド + 検証
```

`game/engine/` は Flutter に依存しない。次のマイルストーンで同じエンジンをオンライン対戦に載せるとき、
エンジンを書き換えずに「ローカルのCPU入力」を「ネットワーク越しの入力」に差し替えられるようにするため。
