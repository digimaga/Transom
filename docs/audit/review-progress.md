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
|第三工程 並列実装|実行中（13:00 に9単位を起動。各単位は T3 の worktree で分離し、統括が順に cherry-pick する）|
|第四工程 統合・全体検証|未着手|
|第五工程 最終更新・報告|未着手|

## ワーカー

|名前|モデル|担当|状態|成果物|
|---|---|---|---|---|
|V1|gpt-6.1-terra high|B-02/03/05/15, SEC-01/04, PF-01/03, T-01/02/03/05, R-03, D-02 の検証（読み取り）|完了|.worker-memo/verify-V1-report.md|
|V2|gpt-6.1-terra high|B-01/04/06〜11/14, R-01/02, AR-01/02, T-04, PF-02/04 の検証（読み取り）|完了|.worker-memo/verify-V2-report.md|
|V3|gpt-6.1-terra high|設定・CI・ビルド・検証スクリプト・文書の24件の検証（読み取り）|完了|.worker-memo/verify-V3-report.md|
|BASE|gpt-6-luna medium|修正前の verify とビルドの基準記録|完了（verify 終了0、61件・13 suite、5群合格）|.worker-memo/baseline.md|
|WU-V|gpt-6.1-terra medium|O-02 DEV-01 DEV-02 DEV-03 T-08|完了 d1c3a94（t3/regression-script-hardening）|.worker-memo/impl-WU-V-report.md|
|WU-B|gpt-6.1-terra medium|O-01 DEP-02 DEP-01 SEC-02 DB-03|完了 f2ef8a5（t3/build-lock-atomic-swap）。一時出力先でのビルド・署名・排他・復元を確認|.worker-memo/impl-WU-B-report.md|
|WU-M|gpt-6.1-terra high|B-02 T-02|完了 23b9733（t3/guard-menu-execution）。統括レビューで取得時の IPC 増加と階層全体の失敗化を指摘|.worker-memo/impl-WU-M-report.md|
|WU-M2|gpt-6.1-terra medium|WU-M の追補（一括取得へ戻し、判定は純関数で共有）|完了 864dab6+89ab77d（t3/menu-read-ipc-regression。WU-M を含む）。統合はこのブランチを使う|.worker-memo/impl-WU-M2-report.md|
|WU-P|gpt-6.1-terra high|B-07 T-03 T-01|完了 bea71e1（t3/placement-partial-failure-tests）|.worker-memo/impl-WU-P-report.md|
|WU-A|gpt-6.1-terra high|B-01 B-08 B-06|完了 6cc5adf（t3/cancel-stale-placement-permits）。observeWorkspace の取消漏れが残る（ワーカー自身も報告）|.worker-memo/impl-WU-A-report.md|
|WU-AP2|gpt-6.1-terra medium|WU-A と WU-P の追補（observeWorkspace、取消の通知抑止、書込み後の失敗の分類）|実行中|.worker-memo/impl-WU-AP2-report.md|
|WU-S|gpt-6.1-terra high|B-03 B-05 R-03 T-05|1回目は未着手で停止（製品の hasSheet が回帰でコンパイルされない）。抽出の編集を許可して再起動、実行中|.worker-memo/impl-WU-S-report.md|
|WU-R|gpt-6.1-terra high|B-04 T-04（描画）|完了 e7936ec（t3/render-snapshot-revalidation）|.worker-memo/impl-WU-R-report.md|
|WU-D|gpt-6.1-terra high|B-10|完了 eeb2918（t3/drag-session-expiry-cleanup）。統括レビューで、準備前に離した移動を捨てる挙動の変化と、getter の副作用を指摘|.worker-memo/impl-WU-D-report.md|
|WU-D2|gpt-6.1-terra medium|WU-D の追補（準備前の移動を保つ、失効の解放を明示メソッドへ）|実行中|.worker-memo/impl-WU-D2-report.md|
|WU-C|gpt-6.1-terra high|B-12 B-13 DB-01 DB-02 SEC-03 T-06 R-02|完了 13a4dd2（t3/login-item-color-contrast-fixes）。高さ・線幅の保存試験と DB-01 の Controller 回帰は見送り|.worker-memo/impl-WU-C-report.md|

.worker-memo/ は .git/info/exclude で Git 管理外にした作業メモ置き場。

## 再開方法

1. `git log --oneline -5` と `git status --short` で、この文書の最終更新以降の commit と未 commit 変更を確認する。
2. 第一工程が未完なら、.worker-memo/verify-V*-report.md を読み、無い担当だけ再検証する。
3. 判定は [review.md](review.md)（独立レビュー台帳）を正とする。
