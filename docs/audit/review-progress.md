# 独立レビューと実装の進捗（Claude Opus 統括）

この文書は、先行監査（docs/audit/ の54件）を独立に精査し、Codex 系ワーカーで実装するまでの作業状態を記録する。途中で止まった場合は「再開方法」から続ける。

## 前提

- 開始: 2026-12-12 12:40 JST。対象は main `19141e54561887a4a2d8f3b90e9235889aed29cc`。先行監査と同じ版で、作業ツリーの差分は未追跡の docs/audit/ だけ。行番号は台帳の記載をそのまま使える。
- 実装・調査ワーカーは Codex 系（T3 Code の delegate_task、provider `codex`）だけを使う。指示書の要求に従う。
- 利用枠: 開始時の quota-gate で codex=boost 残28%、週の余り -46、当日21時台に枯渇見込み。並列数と推論強度を抑え、Terra（gpt-6.1-terra, high）を主力、単純確認を Luna にする。
- Git: ユーザーの常設指示（~/.claude/CLAUDE.md）に従い、検証済みの変更は機能単位で commit し origin/main へ通常 push する。

## 工程

|工程|状態|
|---|---|
|第一工程 台帳の独立レビュー|完了（13:20、全54件に判定。review.md）|
|第二工程 台帳更新・実装方針確定|完了（作業単位10、統合順を確定）|
|第三工程 並列実装|開始（下のワーカー表）|
|第四工程 統合・全体検証|未着手|
|第五工程 最終更新・報告|未着手|

## ワーカー

|名前|モデル|担当|状態|成果物|
|---|---|---|---|---|
|V1|gpt-6.1-terra high|B-02/03/05/15, SEC-01/04, PF-01/03, T-01/02/03/05, R-03, D-02 の検証（読み取り）|完了|.worker-memo/verify-V1-report.md|
|V2|gpt-6.1-terra high|B-01/04/06〜11/14, R-01/02, AR-01/02, T-04, PF-02/04 の検証（読み取り）|完了|.worker-memo/verify-V2-report.md|
|V3|gpt-6.1-terra high|設定・CI・ビルド・検証スクリプト・文書の24件の検証（読み取り）|完了|.worker-memo/verify-V3-report.md|
|BASE|gpt-6-luna medium|修正前の verify とビルドの基準記録|完了（verify 終了0、61件・13 suite、5群合格）|.worker-memo/baseline.md|

.worker-memo/ は .git/info/exclude で Git 管理外にした作業メモ置き場。

## 再開方法

1. `git log --oneline -5` と `git status --short` で、この文書の最終更新以降の commit と未 commit 変更を確認する。
2. 第一工程が未完なら、.worker-memo/verify-V*-report.md を読み、無い担当だけ再検証する。
3. 判定は [review.md](review.md)（独立レビュー台帳）を正とする。
