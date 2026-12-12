# Transom 改善台帳の独立照合

対象は HEAD 19141e54561887a4a2d8f3b90e9235889aed29cc。追跡ファイルは変更せず、verify.sh・実GUI・実CIは実行していない。以下は静的照合に基づく判定であり、仮定した障害の発生を実証したものではない。規模は提案する対応の目安。外部CI実行・設定変更はこの調査の範囲外。

- B-12：承認。AppController.swift:970-994 は enabled 以外を未チェックで再登録するため、承認待ちと未登録を区別しない。toggleLoginItem と menuNeedsUpdate で実状態を分け、承認待ちは設定への案内にする。サービス代役で各状態・呼出回数・失敗を確認し、実登録の確認は別途。小、T-06・DB-01/02と同ファイル。
- B-13：改善案変更。AppController.swift:723-726,749-752 は px、HeaderView.swift:321-322 は非線形RGBの閾値で白黒を選ぶ。単位を pt に直し、保存キーの互換を保つ。色のコントラスト比較は別変更として実効背景と色空間・透明度を確認後に限定導入する。HeaderViewTests.swift と翻訳を更新し、中間色・既定色・倍率を確認。小、T-06・DB-02と競合。
- DB-01：承認。AppController.swift:243-250,371-373,945-954 は bundle ID を保存して1 PIDのみ退役し、一覧再取得は同:203 で約2秒間隔。exclude は worker(for:) で世代を確かめ、addExclusion は該当 bundle の全 worker を退役する。代役で同一bundleの2 PID、別bundle、古い世代、解除後の再走査を確認。小、T-06・B-12と競合。
- DB-02：要検証。AppController.swift:95-101,784-789,828-833 は色を先に更新し、アーカイブ失敗を無視する。実際の色で失敗する条件は未確認なので、変換を先に行い失敗なら以前の値を保つ案を隔離試験で検証する。旧形式の往復・失敗・既定へ戻す操作も確認。小、B-13・T-06と競合。
- DB-03：承認。TransomLab/main.swift:65-80 は本文の原子的保存後に別の events.log に追記し、どちらの失敗も同じ警告になる。saveFixture で本文保存と追記を分け、後者の失敗時は保存済みと明示する。個別一時ディレクトリで本文失敗、追記失敗、A/B成功を確認。小、O-03の手順と整合が必要。
- DEP-01：要検証。.github/workflows/macos.yml:5-17 は2つの可動 v4 タグを参照する。GitHub は完全SHA固定を推奨するが、候補版・ランナー互換・実際のCI失敗は未検証。ローカルでは公式リリースと action.yml のSHA・実行要件を調査し、workflow変更案と検査を用意するまで。push後の実CI、ZIPの署名・属性・取得は外部影響を伴う別途の検証。小、SEC-02と同じworkflow。参考: https://docs.github.com/en/actions/reference/security/secure-use
- DEP-02：承認。LICENSE:12-13 と scripts/build-app.sh:32-49、macos.yml:12-15 を照合すると、現行のbundle生成には LICENSE 同梱がない。build-app.sh で署名前に Resources へ正本をコピーするのが最小。debug/release/Labの展開内容と署名を確認し、CI ZIPの実物確認は別途。小、O-01と同スクリプト。
- DEP-03：要検証。TransomBridge.c:33-55 はシンボルの存在と個々の窓の取得を別に扱い、AppController.swift:192 は能力がなければ停止する。docs/ACCEPTANCE.md の記録欄にOS・CPU・版・個々の取得結果を分けて記す。対象OS実機でLabの2窓とID取得不能時の表示・操作ゼロを確認する必要があり、今回の静的調査では実施不能。中、O-03・D-01と記録が重なる。
- O-01：承認。scripts/build-app.sh:25-31,48-52 は固定stagingを共有し、署名確認後に既存appを削除して移動する。製品ごとにビルド開始前から排他し、同一ボリューム上の一意な準備先と旧版退避・復旧手順を使う。SIGKILLや途中失敗後も復旧できる設計とし、同製品並走・各切替失敗・別製品の共有 Swift build 出力を確認。中、DEP-02と競合。
- O-02：承認。scripts/run-regression-tests.py:157-172 は既存 output-dir を許可し、source-hashes.json を上書きするため古いログが残り得る。明示先の作成を排他的にし、既存先では書き込み前に失敗させる。新規・既存・並行作成と既存内容不変をrunner試験で確認。小、DEV-01/03・T-08と同ファイル。
- O-03：改善案変更。README.md:58-64、docs/ACCEPTANCE.md:11-24、docs/VALIDATION.mdの記録は版・受入条件ごとに分かれ、今回の実bundleの受入・復旧を証明しない。毎回の全項目実施を必須化する前に、候補SHA、署名、環境、実行結果と未実施を記す小さな記録欄を用意する。更新・復旧の実証は実GUI・AX許可を伴い今回未実施。中、DOC-02・DEP-03と文書競合。
- DEV-01：改善案変更。scripts/run-regression-tests.py:120-154 は宣言を抽出してテンプレートに組み立て、実装配置に依存する。全面移行は費用が高いので抽出対象と失敗メッセージを整理し、実コードを同じ宣言として参照できる部分だけ段階移行。宣言移動・不在・重複の失敗と既存fixtureの意味を確認。中、O-02・DEV-03・T-08と競合。
- DEV-02：改善案変更。scripts/check-source.py:27-29 は4ディレクトリ直下の3 APIだけを正規表現で確認し、38-50は翻訳キーの存在を照合する。まず再帰探索と既知の直接呼出し・書式の具体的な見落としだけ追加し、間接呼出しやキュー安全性の完全証明とは扱わない。小fixtureで検出と許可例を検証。中、DEV-03と競合。
- DEV-03：承認。check-source.py:29,39,50 と run-regression-tests.py:46,50,56,147,169-172 は既定文字コードで読み書きする。UTF-8のプロジェクト入力・生成物に encoding を明示し、外部ログは実際のエンコーディングを別途扱う。ASCII既定とUTF-8既定で内容・結果一致、不正UTF-8で明示失敗を確認。小、DEV-01/02・O-02と競合。
- T-06：改善案変更。AppController.swift:82-103,784-789,937-994 は標準UserDefaultsとSMAppServiceへ直接接続し、HeaderViewTests.swift:39-56 はビュー中心。全Controllerを模擬する大規模基盤より、設定保存とログイン状態判定の小さな注入境界から着手。専用suiteとサービス代役で既定・保存再読・失敗・承認待ちを確認し、除外の動作はDB-01試験で確認。中、B-12/13・DB-01/02と競合。
- T-07：却下。TransomCoreTests.swift:17-22 の値型 y の再確認は冗長だが削減は1 assertionで、Trackingや履歴の類似試験は入口が違う。削除のための変更・変異試験の費用が削減効果を上回るため現状維持。テスト整理を別途行う際のみ再検討。小、T-08と競合し得る。
- T-08：改善案変更。MenuTests.swift:253-261 は6件の完了数を固定出力し、run-regression-tests.py:225-228 は自己申告の件数一致しか検証しない。まずMenuと各隔離群に実完了IDを出し、独立した期待集合と重複・欠落を比較する。SwiftPM全ケースの固定一覧はOS差と保守費用を見て別途判断。呼出省略・重複と欠落の相殺・偽summaryを注入して確認。中、O-02・DEV-01/03・T-06/07と競合。
- SEC-02：要検証。.github/workflows/macos.yml:1-20 は permissions 未指定で、実効権限はリポジトリ等の設定次第。ローカルで contents: read と checkout の persist-credentials: false の変更案・構文確認を用意できるが、push/PR/手動実行の実効権限とartifact確認は承認された外部CIでのみ行う。秘密値は出さない。小、DEP-01と同じworkflow。参考: https://docs.github.com/en/actions/reference/security/secure-use
- SEC-03：改善案変更。AppController.swift:865-880 は任意の状態文字列を public ログへ出すが、現行入力から機密が漏れた実例は未確認。最小案は自由文の公開ログ出力を止め、原因特定に必要な固定コードのみ残す。架空の識別文字列を含むエラーでログと診断に残らずUIには必要な説明が出ることを確認。小、T-06・B-12と同ファイル。
- D-01：改善案変更。WindowServer.swift:57-64,108-123 は旧private順序の診断値を保持する一方、表示は公開 order と再照合を使う。AppController.swift:1018-1020 と main.swift:20 で旧値を公開するため、まずHANDOFFと診断に「検出のみ・現在未使用」を明記する小変更が費用対効果で優る。互換廃止やCコード撤去は利用状況・方針確認後。CLI/診断の表記と既存キーを検査。小、DOC-04・DEP-03と競合。
- DOC-01：仕様確認待ち。AGENTS.md:11 の移動・サイズ変更の列挙と README.ja.md:22-23,56 の最大化・復元には字面上の不一致がある。安全条件を緩める変更は禁止されているため、AGENTS.md の許可対象を追加せず、不一致を記録して方針判断を仰ぐ。既存の空間不足で非表示・正確な対象照合を変えない。文書照合で確認。小、DOC-04と競合。
- DOC-02：改善案変更。docs/ACCEPTANCE.md:5,11 は「すべて未実行」と過去合格・34件を併記し、HANDOFF.md:20 に初回Mac向け説明が残る。履歴を移動・書き換えず、冒頭に対象版と歴史記録の区別を追記し、現行の件数を固定の合格条件にしない。P1-13の矛盾は原記録を確認できるまで未解決と明記。文書の相互照合で確認。小、O-03・DOC-04と競合。
- DOC-03：承認。MANIFEST.sha256:1 と現行ツリーを shasum で照合し41件中16一致・25不一致を確認した。旧ZIPの生成対象と断定せず、README.md に履歴的照合表で現行成果物の検証用ではない旨と対象未確認を記す。数値を上書きせず、旧版との別照合は必要時に行う。小、DOC-02・DEP-02と競合。
- DOC-04：承認。docs/ACCEPTANCE.md:13,31 は30ptや文書タイトルのドラッグを記し、README.ja.md:7,22-23 はツールチップと空き領域を説明する。HANDOFF・ACCEPTANCE・ARCHITECTUREの現行説明を既定30pt、空き部分、右端ボタン、公開順序の実態に揃え、過去の試験結果は履歴として残す。文書相互照合し、実GUIは別途確認。小、DOC-01/02・D-01と競合。

ワーカー: なし（依頼で再委任が禁止されているため）、エスカレーション: なし
