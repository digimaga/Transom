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
|第三工程 並列実装|完了（9単位＋追補4本。各単位は T3 の worktree で分離し、統括が順に cherry-pick した）|
|第四工程 統合・全体検証|完了（16:25。統合ブランチ t3/integrate-fix-doc-counts で独立レビュー5回と修正6本を経て、指摘0件で収束。main を 4cf14cb→c7849b8 に早送りし push）|
|第五工程 最終更新・報告|完了（review.md の各項目の状態・NEW-01〜11・実装後の集計を記録）|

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
|WU-AP2|gpt-6.1-terra medium|WU-A と WU-P の追補（observeWorkspace、取消の通知抑止、書込み後の失敗の分類）|完了（統合後 c322ed2）|.worker-memo/impl-WU-AP2-report.md|
|WU-S|gpt-6.1-terra high|B-03 B-05 R-03 T-05|1回目は未着手で停止（製品の hasSheet が回帰でコンパイルされない）。抽出の編集を許可して再起動し完了（統合後 469f7d1）|.worker-memo/impl-WU-S-report.md|
|WU-R|gpt-6.1-terra high|B-04 T-04（描画）|完了 e7936ec（t3/render-snapshot-revalidation）|.worker-memo/impl-WU-R-report.md|
|WU-D|gpt-6.1-terra high|B-10|完了 eeb2918（t3/drag-session-expiry-cleanup）。統括レビューで、準備前に離した移動を捨てる挙動の変化と、getter の副作用を指摘|.worker-memo/impl-WU-D-report.md|
|WU-D2|gpt-6.1-terra medium|WU-D の追補（準備前の移動を保つ、失効の解放を明示メソッドへ）|完了（統合後 b4a889e）|.worker-memo/impl-WU-D2-report.md|
|WU-C|gpt-6.1-terra high|B-12 B-13 DB-01 DB-02 SEC-03 T-06 R-02|完了 13a4dd2（t3/login-item-color-contrast-fixes）。高さ・線幅の保存試験と DB-01 の Controller 回帰は見送り|.worker-memo/impl-WU-C-report.md|
|WU-S2|gpt-6.1-terra medium|WU-S の追補（役割 nil の子を飛ばす、見出しの保持と同じ走査への反映）|完了（統合後 1a643ac）|.worker-memo/impl-WU-S2-report.md|
|INT1|gpt-6.1-terra medium|WU-V〜WU-C の統合（t3/integrate-parallel-fixes）|完了。removePanel の重複代役の削除は統括が 284051e で commit、28deb03 も統括|.worker-memo/impl-INT1-report.md|
|レビュー1|gpt-6.3-astra|4cf14cb..28deb03 の独立レビュー|完了。重大1・中4・軽微2（NEW-01〜07）|.worker-memo/review-INT1.md|
|FIX-A|gpt-6.1-terra medium|レビュー1 #1 #3 #7|完了（統合後 474c907 f1fc758 4f34c27）|.worker-memo/impl-FIX-A-report.md|
|FIX-B|gpt-6.1-terra medium|レビュー1 #2 #4 #5|完了（統合後 66252c0 1979c0f fcf497f）|.worker-memo/impl-FIX-B-report.md|
|INT2|gpt-6.1-terra medium|WU-S の統合と文書（WU-DOC）|完了（469f7d1 1a643ac 8c349b1）|.worker-memo/impl-INT2-report.md|
|INT3|gpt-6.1-terra medium|FIX-A・FIX-B の統合と件数の文書|完了（be23254）。対象 SHA の誤記は統括が 777880a で訂正|.worker-memo/impl-INT3-report.md|
|レビュー2|gpt-6.3-astra|28deb03..777880a|1回目の起動は規則の確認だけで終わり結果なし。再実行で中3・軽微2（NEW-04後半・08〜11）|.worker-memo/review-INT3.md|
|FIX-C|gpt-6.1-terra medium|レビュー2 #1 #2 #5|完了（統合後 2b4b043）|.worker-memo/impl-FIX-C-report.md|
|FIX-D|gpt-6.1-terra medium|レビュー2 #3 #4|修正と検証は完了。commit 前の独立レビュー要件を理由にワーカーが commit を保留したため、統括が差分を確認して 262120e で commit（統合後 60fee7e）|.worker-memo/impl-FIX-D-report.md|
|レビュー3|gpt-6.3-astra|777880a..f565670|中1・軽微1（FIX-C で入った時間配分の退行など）|.worker-memo/review-INT4.md|
|FIX-E|gpt-6.1-terra medium|レビュー3 #1 #2|完了（統合後 bacd64b）|.worker-memo/impl-FIX-E-report.md|
|レビュー4|gpt-6.3-astra|f565670..0b6d555|中1（走査中に見出しの判定が変わる）|.worker-memo/review-INT5.md|
|FIX-F|gpt-6.1-terra medium|レビュー4 #1|完了（統合後 99ae41d）|.worker-memo/impl-FIX-F-report.md|
|レビュー5|gpt-6.3-astra|0b6d555..c7849b8|指摘なし|.worker-memo/review-INT6.md|

## 統合と反映（第四工程）

- 統合ブランチ t3/integrate-fix-doc-counts の上で、統括が各ワーカーの commit を順に cherry-pick した。衝突は INT1 の removePanel の重複だけ。
- 最終の自動検証（統括が c7849b8 の直前の 99ae41d で実行）: `bash scripts/verify.sh` 終了0、Swift Testing 75件（55件/10 suite と 20件/5 suite）、回帰5群 accessibility 291/291・controller 154/154・menu 6/6・gesture 2/2・shell 2/2。`LC_ALL=C LANG=C python3 scripts/check-source.py` 終了0、`git diff --check` 成功。
- main を 4cf14cb から c7849b8 へ早送りで取り込み、origin/main へ通常 push。`git ls-remote` で refs/heads/main が c7849b8b54e7aefdb503f73698875e6866dcb72c と一致することを確認した。
- 差分の規模（4cf14cb..c7849b8）: 31ファイル、1726行追加・230行削除。
- GitHub Actions（run 48946859621、head c7849b8）: macos ジョブが success。SHA 固定した actions/checkout・upload-artifact と `permissions: contents: read` の下で、ビルド・試験・成果物 Transom-local-dev（487,502 バイト）のアップロードまで通った（SEC-02・DEP-01 の CI 確認）。注記として、Node.js 20 の actions が Node.js 24 で強制実行される旨の警告が出ている（DEP-01 で次回対応とした件）。
- 未実施: 実GUI・実AX・WindowServer の受入（docs/ACCEPTANCE.md）、build-app.sh による配布用ビルドと更新・復旧。DOC-01 は 2026-12-12 にユーザーが承認し、AGENTS.md の安全条件1へ反映した。

.worker-memo/ は .git/info/exclude で Git 管理外にした作業メモ置き場。

## 再開方法

1. `git log --oneline -5` と `git status --short` で、この文書の最終更新以降の commit と未 commit 変更を確認する。
2. 第一工程が未完なら、.worker-memo/verify-V*-report.md を読み、無い担当だけ再検証する。
3. 判定は [review.md](review.md)（独立レビュー台帳）を正とする。
