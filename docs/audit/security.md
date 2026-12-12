# 権限・セキュリティ改善台帳

[10月26日の10件との対応](raw/04-history.md) を保持し、成立を示せない権限越境や機密流出は確定件数に含めない。ここでは信頼境界と防御の点検をまとめる。各操作で実際に検出した不整合は [B-01〜09、14](bugs.md)、設定対象は [DB-01](database.md)、配列・処理量は [PF-01〜04](performance.md)、CI依存の固定は [DEP-01](dependencies.md) を参照する。

- 通常起動はmain.swift 7–28、AppController.start・tick・suspend・requestPermission 86–149、186–220、356–370、889–899。アクセシビリティ許可と正確なID取得能力が必要。停止条件の観測から各許可の取消、マウス監視・パネル・workerの廃棄へ進む。確認周期は約1秒で、既に送った処理は戻せない。
- TransomBridge.c 29–60はいずれも固定のOSフレームワーク。IDが取れない場合に推定しない。アプリ別キュー、正確な参照、世代、OperationPermit.commitOnceと応答不明時の再送禁止を維持する。AXAppWorker.swift 280–305、AXMenuStore.swift 99–131。画面録画やキーの記録を使わない。マウスのイベント種別はAppController.swift 222–235。
- AXMenuStore.swift 50–72の文脈値、HeaderView.swift 264–285のツールチップは画面とメモリで利用する。AppController.copyDiagnostics 1014–1032は明示選択で一般クリップボードへ固定キーの診断値を書き込む。自動アップロードはない。Labの本文保存は別製品。サービス認証・HTTPサーバー・顧客データベース・決済・API鍵を使う製品経路を確認せず、これらの暗号・セッション設計は対象外。過去の全Git履歴、端末の保存済みデータ、システム全体のログは未調査。

- 調査開始時の追跡テキスト60件について、秘密鍵の開始行、パスワード・APIキー・トークン等の文字列リテラル、代表的なクラウド・開発用トークン形式を値を出力せずに照合し、該当0件。独自形式や過去の履歴までの保証はない。開発用の [回帰実行器](../../scripts/run-regression-tests.py#L45) は引数列で子プロセスを起動する。任意の利用者入力をサーバーから受ける経路は確認できず、実行対象のチェックアウトと明示された出力先は信頼済みの作業領域を想定する。出力先の再利用はO-02で扱う。

<a id="sec-01"></a>
## SEC-01 AXの操作要素と実際の文書の所有関係を確かめる
高 / P1 / 要検証 / 中 / 既知・独立検証待ち

- 旧ID `axmenu.foreign-element-owner-unbound`。AXMenuStore.swift 50–73、99–130、AXAppWorker.swift 156–196、201–234、284–303、TransomLab/main.swift 65–89。対象窓の世代とフォーカス、文脈、経路・参照を再照合する。一方、末端の直接の所有PIDは照合しない。また別の懸念A-08として、LabはNSApp.mainWindowを保存先に使うが照合値はAXFocusedWindow。両者を独立した入力条件として検証する。[AppleのmainWindow定義](https://developer.apple.com/documentation/appkit/nsapplication/mainwindow) からAXの実際の応答は決められない。
- 他プロセスの操作可能な要素を受け取れるか、通常窓でフォーカスとメインが分かれたまま保存が通るかは未立証。異なる参照・文書・前面PIDへの変化を拒否する試験は合格。実際に別窓で保存された証拠はない。
- 1日程度の調査。P0-04/06〜10でLabの無害な2窓だけを使い、対象・メイン・フォーカスの一致可否を記録する。通常のシステム提供項目も別扱いにする。明示的不一致で誤動作が成立する場合に限って送信前の拒否条件を検討。非提供を一律拒否すると正規メニューが使えなくなる。T-01/02と接続、B-02の末端条件変更とは別差分。CI確認と並行可。

<a id="sec-02"></a>
## SEC-02 CIの実効権限を確認し必要範囲を明示する
中 / P2 / 要検証 / 小 / 既知・設定未確認

- 旧ID `ci.pr-code-implicit-token-scope`。[macos.yml](../../.github/workflows/macos.yml#L2) 2–20はpush、pull_request、手動で検証・ZIP出力する。permissionsの指定はない。pull_request_targetは使わない。実効権限は[GitHubの計算規則](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#how-permissions-are-calculated-for-a-workflow-job) とリポジトリ等の設定に依存する。外部PRに書込み権限があるとは判断していない。
- 将来の承認済みCI実行で権限名だけを確認し、[最小権限の指針](https://docs.github.com/en/actions/reference/security/secure-use) に沿ってcontentsの読取りを基本とする。後続のGit書込みを必要とする処理は見当たらず、checkoutの認証保持も不要か確認する。値や実ログ全文は転載しない。
- 半日。DEP-01と同じ担当で別差分、DB-01と並行可。通常push・PR・手動でcheckout、verify、artifact出力を照合する。制限し過ぎて必要な成果物を失う回帰に注意。今回のリモート実行・設定変更はなし。

<a id="sec-03"></a>
## SEC-03 公開ログに載せる状態文の範囲を固定する
低 / P3 / 確定 / 小 / 新規・予防策

- [AppController.status](../../Sources/TransomApp/App/AppController.swift#L865) 865–880がツールチップと同じ任意文字列を公開ログに出力する。MenuCoordinator.swift 88–99、DragCoordinator.swift 48–54、AppController.swift 505–518等がlocalizedDescriptionを渡す。現行のTransomError、AX由来の固定理由・数値を追跡した範囲では、文書名・URL・選択文字列・元メニューのラベルが流れる事例を確認していない。確定したのは将来の自由文を防ぐ境界がないこと。
- 表示文はUI内に留め、記録は固定された操作種別・結果コード・所要時間に限定する。診断コピーとの違いも明記。半日。T-06と合わせ、模擬エラーに架空の識別文字列を含めてもログ・診断JSONに残らず、応答不明の説明はUIに出ることを確認する。B-07の通知形式の後、CIとは並行可。原因識別に必要な数値を落とさない。

<a id="sec-04"></a>
## SEC-04 文書の識別に使う文字列が異なる表記を同一と扱う
高 / P2 / 要検証 / 中 / 新規・実文書の区別は未確認

- [AXMenuStore.swift](../../Sources/TransomApp/Accessibility/AXMenuStore.swift#L50) 50–72、99–130のwitness・validateWitness・executeと [OperationPermit.swift](../../Sources/TransomCore/OperationPermit.swift#L28) 28–41のContextStamp・FocusPolicy。期待はメニュー取得後に同じ窓の文書が替われば拒否すること。文書属性も通常のSwift文字列の等値で比較し、Unicodeで正規化すると同じになる表記は区別しない。
- [模擬試験](raw/10-local.md) で、属性の末尾を合成済みの文字から基底文字と結合文字へ変え、他の参照・タイトル・選択を維持した。バイト列の異なる組で模擬押下1回。通常の別文字列とパーセント符号化が異なる組は0回。OSや元アプリがこの表記差だけで異なる実文書を区別してAXへ渡すかは未確認。実害は確定できず、同じ文書の表示揺れだけなら正しい許可である。
- 1日程度の調査。SEC-01の所有者とは別に、使い捨ての文書で別文書の識別根拠とAX表現の変化有無だけを比較する。利用者の文書名やURLは出力しない。実際に区別される場合だけ識別値の比較を厳密にし、同一文書の表記揺れ、属性なし、参照交替も対照化する。全タイトルをバイト比較すると正常操作を過剰に拒む。
- T-02の模擬文脈変更に追加可。B-02とは別差分、CI調査と並行可。異なる文書への要求0、変化なし1、応答不明後の再送0を維持する。影響が成立すれば着手を繰り上げる。
