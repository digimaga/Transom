# 調査対象と確認状況

2026-12-12、[対象版の一覧](raw/01-inventory.md) と git ls-files で母集団を固定。追跡61件のうちテキスト60件は役割・利用元・期待との一致を調べ、参考画像1件は内容と用途を確認した。ソース22、Resources 3、Tests 12、scripts 4、ルート9、CI 1、既存docs 10。以下の16区分は変更や検証を割り当てる単位であり、SwiftPMのターゲット数ではない。全件に主担当の区分を一つずつ割り当てた。

## 状態の読み方

ファイル単位で未調査0、調査中0、調査済み61。調査済みでも実行範囲や残る課題は異なる。下表は最も具体的な確認方法を一つ記載し、問題発見済みの内容と追加検証が必要な条件は関連IDからたどれる。参照先に挙げたファイル自体の変更が必須とは限らない。

- 静的（12件）は利用元・記録・仕様を照合。
- 指摘（9件）は静的に問題発見済み。
- 追跡（4件）は静的照合済みで、主な懸念に追加検証が必要。
- 自動（26件）は、下記ビルド・自動試験・能力確認で扱った範囲に限り動作検証済み。
- 対照（10件）は個別の検証で入力や版を変えて結果を比較。

個別のソースレビューの調査対象外は生成済みの `.build/` と `dist/`（旧検証物を含む）、OSの `.DS_Store`、Git内部、画像バイナリの実装、第三者のSDK・ツール自体、今回作成した監査文書。現在の入力は追跡ファイルから再現し、生成物は新規の一時出力で確認した。権限・環境の制約で調査不能な実動作は末尾に列挙した。

## ファイルごとの確認

台帳で省略したパスは、App/、Header/、Accessibility/、WindowServer/、Menu/が Sources/TransomApp/ 配下。main.swift は本体とLabを区別する。下のファイル名から実体を開ける。

|区分|ファイル|確認|重点的に照合した点|関連ID|
|---|---|---|---|---|
|01 開発規約と導入|[.gitignore](../../.gitignore)|静的|生成物と追跡対象の境界|—|
|01 開発規約と導入|[AGENTS.md](../../AGENTS.md)|指摘|配置を許す操作・非公開API・検証指示と現行仕様の差|[DOC-01](documentation.md#doc-01) [DOC-02](documentation.md#doc-02)|
|01 開発規約と導入|[CONTRIBUTING.md](../../CONTRIBUTING.md)|静的|検証入口・報告時の機微情報・受入手順|[O-03](operations.md#o-03)|
|01 開発規約と導入|[README.ja.md](../../README.ja.md)|指摘|日本語機能説明・画像・検証日と実装を突合|[DOC-02](documentation.md#doc-02) [DOC-04](documentation.md#doc-04)|
|01 開発規約と導入|[README.md](../../README.md)|指摘|英語版と日本語版・配布入口と機能差を突合|[DOC-02](documentation.md#doc-02) [DOC-04](documentation.md#doc-04)|
|02 配布基準と過去の記録|[BUILD_STATUS.json](../../BUILD_STATUS.json)|指摘|旧環境の結果と現在の実行条件の区別|[DOC-02](documentation.md#doc-02)|
|02 配布基準と過去の記録|[LICENSE](../../LICENSE)|指摘|配布物の同梱範囲と利用条件|[DEP-02](dependencies.md#dep-02)|
|02 配布基準と過去の記録|[MANIFEST.sha256](../../MANIFEST.sha256)|対照|41件を現行と過去版で再計算|[DOC-03](documentation.md#doc-03)|
|02 配布基準と過去の記録|[docs/test-results-core.txt](../../docs/test-results-core.txt)|静的|旧Core試験の対象・件数と現行群を区別|[DOC-02](documentation.md#doc-02)|
|02 配布基準と過去の記録|[docs/verification-log.txt](../../docs/verification-log.txt)|静的|当時のビルドと検証入口・現行との差|[DOC-02](documentation.md#doc-02)|
|03 パッケージ・ビルド・CI|[.github/workflows/macos.yml](../../.github/workflows/macos.yml)|追跡|イベント・トークン・実行環境・ZIP出力。リモート未実行|[SEC-02](security.md#sec-02) [DEP-01](dependencies.md#dep-01) [DEP-02](dependencies.md#dep-02)|
|03 パッケージ・ビルド・CI|[Package.swift](../../Package.swift)|自動|ターゲット依存・言語・プラットフォーム条件・外部依存有無|[DEP-03](dependencies.md#dep-03)|
|03 パッケージ・ビルド・CI|[scripts/build-app.sh](../../scripts/build-app.sh)|自動|署名・ファイル構成・置換・同時実行時の作業先|[O-01](operations.md#o-01) [DEP-02](dependencies.md#dep-02)|
|03 パッケージ・ビルド・CI|[scripts/check-source.py](../../scripts/check-source.py)|対照|AXと翻訳・バンドル検査の探索対象と見逃す形式・ASCII環境での失敗|[DEV-02](development.md#dev-02) [DEV-03](development.md#dev-03)|
|03 パッケージ・ビルド・CI|[scripts/verify.sh](../../scripts/verify.sh)|自動|macOS入口の実行順・失敗伝播・Linux分岐の静的照合|[T-08](tests.md#t-08) [DEV-02](development.md#dev-02)|
|04 本体設定と翻訳|[Resources/Info.plist](../../Resources/Info.plist)|自動|通常版の実行ファイル名・常駐属性・bundle構成|[O-03](operations.md#o-03)|
|04 本体設定と翻訳|[Resources/en.lproj/Localizable.strings](../../Resources/en.lproj/Localizable.strings)|自動|キー対応・構文と実際の表示単位。画面未確認|[B-13](bugs.md#b-13)|
|05 起動・状態・操作の管理|[Sources/TransomApp/App/AppController.swift](../../Sources/TransomApp/App/AppController.swift)|対照|起動・停止・切替・配置・表示・設定・診断の所有者|[B-01](bugs.md#b-01) [B-04](bugs.md#b-04) [B-06](bugs.md#b-06) [B-08](bugs.md#b-08) [B-11](bugs.md#b-11) [B-12](bugs.md#b-12) [DB-01](database.md#db-01) [AR-01](architecture.md#ar-01) [AR-02](architecture.md#ar-02)|
|05 起動・状態・操作の管理|[Sources/TransomApp/App/RuntimeModels.swift](../../Sources/TransomApp/App/RuntimeModels.swift)|指摘|観測値とエラー・座標変換・完了配送の利用先|[B-07](bugs.md#b-07) [D-02](technical-debt.md#d-02)|
|05 起動・状態・操作の管理|[Sources/TransomApp/main.swift](../../Sources/TransomApp/main.swift)|自動|CLIと通常起動・終了の分岐。能力照会のみ実行|[D-01](technical-debt.md#d-01) [DEP-03](dependencies.md#dep-03)|
|06 窓の取得・通知・適格性|[Sources/TransomApp/Accessibility/AXAppWorker.swift](../../Sources/TransomApp/Accessibility/AXAppWorker.swift)|対照|走査予算・世代・フォーカス・通知解除・二段配置・ボタン|[B-03](bugs.md#b-03) [B-05](bugs.md#b-05) [B-07](bugs.md#b-07) [B-09](bugs.md#b-09) [PF-01](performance.md#pf-01) [R-03](refactoring.md#r-03)|
|06 窓の取得・通知・適格性|[Sources/TransomApp/Accessibility/AXObserverHub.swift](../../Sources/TransomApp/Accessibility/AXObserverHub.swift)|静的|通知源の登録・実行ループ・解放と非同期再走査|[R-03](refactoring.md#r-03)|
|06 窓の取得・通知・適格性|[Sources/TransomApp/Accessibility/AXUtilities.swift](../../Sources/TransomApp/Accessibility/AXUtilities.swift)|対照|属性・型・取得失敗・シート探索上限|[B-03](bugs.md#b-03) [T-01](tests.md#t-01)|
|07 アプリメニュー|[Sources/TransomApp/Accessibility/AXMenuStore.swift](../../Sources/TransomApp/Accessibility/AXMenuStore.swift)|対照|文脈・木の経路・末端の変化・期限と一度だけの押下|[B-02](bugs.md#b-02) [SEC-01](security.md#sec-01) [PF-03](performance.md#pf-03) [SEC-04](security.md#sec-04) [B-15](bugs.md#b-15)|
|07 アプリメニュー|[Sources/TransomApp/Menu/MenuCoordinator.swift](../../Sources/TransomApp/Menu/MenuCoordinator.swift)|対照|表示後の取消・選択・完了順・次要求への影響|[B-02](bugs.md#b-02) [T-02](tests.md#t-02) [SEC-03](security.md#sec-03)|
|08 ウィンドウの表示情報と追従|[Sources/TransomApp/WindowServer/FrameTracker.swift](../../Sources/TransomApp/WindowServer/FrameTracker.swift)|自動|対象別の採取・停止とタイマー条件。実効負荷は未測定|[B-10](bugs.md#b-10) [PF-02](performance.md#pf-02)|
|08 ウィンドウの表示情報と追従|[Sources/TransomApp/WindowServer/WindowServer.swift](../../Sources/TransomApp/WindowServer/WindowServer.swift)|対照|取得順・遮蔽・所有者・順序修復の前後・背面配置|[B-04](bugs.md#b-04) [PF-02](performance.md#pf-02) [D-01](technical-debt.md#d-01)|
|09 OSとのC境界|[Sources/TransomBridge/TransomBridge.c](../../Sources/TransomBridge/TransomBridge.c)|自動|シンボル解決と失敗時の扱い。実AXのID取得は未実施|[D-01](technical-debt.md#d-01) [DEP-03](dependencies.md#dep-03)|
|09 OSとのC境界|[Sources/TransomBridge/include/TransomBridge.h](../../Sources/TransomBridge/include/TransomBridge.h)|静的|C公開面と呼出し先・未使用候補|[D-01](technical-debt.md#d-01)|
|10 バーの表示と入力|[Sources/TransomApp/Header/DragCoordinator.swift](../../Sources/TransomApp/Header/DragCoordinator.swift)|追跡|前面化待ち・移動集約・失効時の終了・追従の解除|[B-09](bugs.md#b-09) [B-10](bugs.md#b-10) [T-04](tests.md#t-04)|
|10 バーの表示と入力|[Sources/TransomApp/Header/HeaderPanel.swift](../../Sources/TransomApp/Header/HeaderPanel.swift)|追跡|非アクティブ化・入力許可・非表示時のコールバック|[B-14](bugs.md#b-14) [D-02](technical-debt.md#d-02)|
|10 バーの表示と入力|[Sources/TransomApp/Header/HeaderView.swift](../../Sources/TransomApp/Header/HeaderView.swift)|自動|表示幅・省略・二つの入力面・配色・ボタンの接続|[B-13](bugs.md#b-13) [B-14](bugs.md#b-14) [PF-03](performance.md#pf-03) [R-02](refactoring.md#r-02) [B-15](bugs.md#b-15)|
|11 共通の幾何・識別・レイアウト|[Sources/TransomCore/Geometry.swift](../../Sources/TransomCore/Geometry.swift)|対照|非交差・最小高・座標・許容差・順序判定|[B-04](bugs.md#b-04) [B-06](bugs.md#b-06) [AR-02](architecture.md#ar-02)|
|11 共通の幾何・識別・レイアウト|[Sources/TransomCore/HeaderLayout.swift](../../Sources/TransomCore/HeaderLayout.swift)|自動|幅の配分・右端操作部・省略・狭い窓|[T-07](tests.md#t-07)|
|11 共通の幾何・識別・レイアウト|[Sources/TransomCore/Models.swift](../../Sources/TransomCore/Models.swift)|自動|IDと世代・参照・メニュー・不在管理の利用箇所|[D-02](technical-debt.md#d-02) [T-05](tests.md#t-05)|
|12 操作許可・履歴・ジェスチャー|[Sources/TransomCore/MaximizeHistory.swift](../../Sources/TransomCore/MaximizeHistory.swift)|自動|通常と縦の保存・復元・遅延完了による再登録|[B-08](bugs.md#b-08) [B-11](bugs.md#b-11) [R-01](refactoring.md#r-01)|
|12 操作許可・履歴・ジェスチャー|[Sources/TransomCore/OperationPermit.swift](../../Sources/TransomCore/OperationPermit.swift)|自動|取消と一回限りの許可・要求交替時の所有者|[B-01](bugs.md#b-01) [B-02](bugs.md#b-02) [SEC-04](security.md#sec-04)|
|12 操作許可・履歴・ジェスチャー|[Sources/TransomCore/TitleBarGesture.swift](../../Sources/TransomCore/TitleBarGesture.swift)|自動|入力状態の遷移・ダブルクリックとドラッグ|[R-02](refactoring.md#r-02) [B-14](bugs.md#b-14)|
|13 手動検証用Lab|[Resources/LabInfo.plist](../../Resources/LabInfo.plist)|自動|Labと本体の識別・バンドル内容|[O-03](operations.md#o-03)|
|13 手動検証用Lab|[Sources/TransomLab/main.swift](../../Sources/TransomLab/main.swift)|追跡|同名窓・mainWindow・シート・保存とログの順序。ビルドのみ|[SEC-01](security.md#sec-01) [DB-03](database.md#db-03)|
|14 SwiftPMテスト|[Tests/TransomAppTests/HeaderViewTests.swift](../../Tests/TransomAppTests/HeaderViewTests.swift)|自動|表示・入力・操作部・AppKitの検査と実配送の差|[T-04](tests.md#t-04) [T-07](tests.md#t-07)|
|14 SwiftPMテスト|[Tests/TransomAppTests/TrackingTests.swift](../../Tests/TransomAppTests/TrackingTests.swift)|自動|窓一覧の順序・重複・追従と実際のCG取得の差|[T-04](tests.md#t-04) [PF-02](performance.md#pf-02)|
|14 SwiftPMテスト|[Tests/TransomCoreTests/GestureRegressionTests.swift](../../Tests/TransomCoreTests/GestureRegressionTests.swift)|自動|状態の独立性・同じイベント列の重複候補|[T-07](tests.md#t-07) [R-02](refactoring.md#r-02)|
|14 SwiftPMテスト|[Tests/TransomCoreTests/MaximizeHistoryTests.swift](../../Tests/TransomCoreTests/MaximizeHistoryTests.swift)|自動|復元履歴の切替・実配置完了との境界|[T-03](tests.md#t-03) [B-08](bugs.md#b-08)|
|14 SwiftPMテスト|[Tests/TransomCoreTests/PresenceRefreshTests.swift](../../Tests/TransomCoreTests/PresenceRefreshTests.swift)|自動|取得成否・不在と更新の区別|[T-05](tests.md#t-05)|
|14 SwiftPMテスト|[Tests/TransomCoreTests/TransomCoreTests.swift](../../Tests/TransomCoreTests/TransomCoreTests.swift)|自動|幾何・識別・順序・許可・レイアウトの値と本体への接続|[T-04](tests.md#t-04) [T-07](tests.md#t-07)|
|15 隔離回帰と実行器|[Tests/Regression/AccessibilityFixture.swift](../../Tests/Regression/AccessibilityFixture.swift)|自動|模擬属性・強制応答・未観測の照合・OS呼出しの遮断|[T-01](tests.md#t-01) [T-02](tests.md#t-02) [T-03](tests.md#t-03)|
|15 隔離回帰と実行器|[Tests/Regression/AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift)|自動|走査・対象・メニュー選択・位置書込みと失敗時の観測|[T-01](tests.md#t-01) [T-02](tests.md#t-02) [T-03](tests.md#t-03) [T-05](tests.md#t-05)|
|15 隔離回帰と実行器|[Tests/Regression/ControllerTests.swift.in](../../Tests/Regression/ControllerTests.swift.in)|自動|抽出する本体と代役の境界・取消・復帰・追従|[T-03](tests.md#t-03) [T-04](tests.md#t-04) [T-05](tests.md#t-05) [DEV-01](development.md#dev-01)|
|15 隔離回帰と実行器|[Tests/Regression/GestureTests.swift](../../Tests/Regression/GestureTests.swift)|自動|両ビューのイベントと配送・置換に依存する箇所|[T-04](tests.md#t-04) [R-02](refactoring.md#r-02)|
|15 隔離回帰と実行器|[Tests/Regression/MenuTests.swift](../../Tests/Regression/MenuTests.swift)|自動|表示寿命・取消・終了順・文脈と実AXの差|[T-02](tests.md#t-02)|
|15 隔離回帰と実行器|[Tests/Regression/README.md](../../Tests/Regression/README.md)|静的|実行方法・保存証拠と生成コードの境界|[O-02](operations.md#o-02) [DEV-01](development.md#dev-01)|
|15 隔離回帰と実行器|[scripts/run-regression-tests.py](../../scripts/run-regression-tests.py)|対照|原文抽出・置換・保存先の再利用と欠落検出|[O-02](operations.md#o-02) [DEV-01](development.md#dev-01) [T-08](tests.md#t-08) [DEV-03](development.md#dev-03)|
|16 設計・検証文書と参考資料|[docs/ACCEPTANCE.md](../../docs/ACCEPTANCE.md)|指摘|全29項目を過去の記録と照合。今回実行はP0-01の範囲|[DOC-02](documentation.md#doc-02) [O-03](operations.md#o-03)|
|16 設計・検証文書と参考資料|[docs/ARCHITECTURE.md](../../docs/ARCHITECTURE.md)|指摘|依存方向・描画順序の変遷・現役の経路との対応|[AR-02](architecture.md#ar-02) [DOC-04](documentation.md#doc-04)|
|16 設計・検証文書と参考資料|[docs/HANDOFF.md](../../docs/HANDOFF.md)|指摘|過去の手順・実機の前提・診断方法の現状|[DOC-02](documentation.md#doc-02) [DOC-04](documentation.md#doc-04)|
|16 設計・検証文書と参考資料|[docs/REVIEW.md](../../docs/REVIEW.md)|静的|旧ID・解消根拠・残る条件を個別に確認|[SEC-01](security.md#sec-01) [SEC-02](security.md#sec-02) [PF-01](performance.md#pf-01) [PF-02](performance.md#pf-02) [PF-03](performance.md#pf-03)|
|16 設計・検証文書と参考資料|[docs/SOURCES.md](../../docs/SOURCES.md)|静的|参考資料と組み込まれる依存物の区別|[DEP-03](dependencies.md#dep-03)|
|16 設計・検証文書と参考資料|[docs/TEST_AUDIT.md](../../docs/TEST_AUDIT.md)|静的|既知の不足・重複と現在の対照例を突合|[T-01](tests.md#t-01) [T-07](tests.md#t-07) [T-08](tests.md#t-08)|
|16 設計・検証文書と参考資料|[docs/VALIDATION.md](../../docs/VALIDATION.md)|静的|OS・CPU・ツール・実行経路別に過去の成功範囲を限定|[DOC-02](documentation.md#doc-02) [O-03](operations.md#o-03)|
|16 設計・検証文書と参考資料|[docs/images/transom-safari-reference.png](../../docs/images/transom-safari-reference.png)|静的|READMEの参照先・見える範囲と撮影時点。内部形式の監査は対象外|[DOC-04](documentation.md#doc-04)|

## 機能をまたぐ実行経路

各行の右端は確認できた範囲。実際のユーザーセッションには接続していない。通常起動から表示・操作に至る記述は呼出しの追跡結果である。

|起点|入力から出力・停止まで|確認結果と次の観測|
|---|---|---|
|通常起動とTR|main → AppController.start → 設定復元 → tick → 許可とID能力 → アプリ別worker。停止・終了・権限喪失はsuspend、退役、監視解除へ|静的、能力照会、停止の模擬応答。実際の許可変更・画面復帰は未実施。B-08、O-03|
|一覧・通知|AXObserverHub → dirty → scanNow → PID・起動世代・正確なID・窓の世代 → 値で配送 → 失敗時は隠し、消滅が確かなら退役|模擬シートと読取遅延。未取得と不在、同じIDの再利用、後方の窓をT-05で追加確認。B-03/05、PF-01|
|表示・遮蔽|WindowServer.read → render → 対象・可視性・画面・余白 → HeaderPanel → order → 再取得。移動中はFrameTracker → follow|順序と移動を別に模擬。元の操作部の入力、複数画面・Space移行・縮小表示は未実施。B-04、AR-02|
|クリック・ドラッグ|HeaderViewの二面 → TitleBarGesture → makePanel → DragCoordinator → focus/move → 追従終了|入力列と簡易・完全照合で差を確認。非表示直後のmouseUp、期限切れ後の監視は要実測。B-09/10/14|
|メニュー|見出し → MenuCoordinator → prepareMenu → NSMenu終了 → 文脈・経路・参照の再照合 → commitOnce → AXPress → 状態通知|模擬の子追加と有効性を比較。実NSMenuと元アプリの動的生成・保存先は未実施。B-02、SEC-01|
|閉じる・最小化|右端のボタン → pressWindowButton → 同じ窓の操作部を再取得 → 許可を一度使用 → 完了通知|模擬の閉じると失効。最小化と閉じるの参照を別々に記録する試験が不足。T-01、B-09|
|空間確保・最大化・復元|TR・バー・ダブルクリック → 幾何判定と通常／縦の履歴 → reposition（TRは直接reserveへ）→ reserve → 位置・サイズの順序制御と読戻し → 履歴・通知|旧要求、位置だけの適用、境界値、遅い成功を比較。サイズ制約のある実アプリは未実施。B-01/06/07/08/11、R-01|
|設定・データ|TR・除外操作 → UserDefaultsと表示更新、ログイン登録はOSへ、診断は明示コピー。Labの検証保存は本文とイベントログへ|設定キー、色の復元、保存単位、ログ内容の静的照合。利用者の設定や文書は読み書きしていない。B-12/13、DB-01〜03、SEC-03|
|検証・配布|CI定義 → verify → 検査・ビルド・Swift Testing・隔離回帰 → build-app → 署名検証 → ZIP|ローカルで3構成、証拠の上書きとZIP内容を確認。リモートの実効権限・配布物・更新後の起動は未確認。O-01〜03、DEP-01〜03|

## 確認範囲と除外理由

- [今回の実測](raw/10-local.md) はmacOS 27.0.1・arm64の一環境。Swift TestingはCore 53、App 8の計61件が合格。隔離回帰はAXとControllerが108・82の検査、Menuは6関数、GestureとShellは各2条件が合格。実OSへの送信や画面描画を置換している箇所は [テスト別一覧](raw/01-tests.md) と [反証](raw/07-test-check.md) を参照。行カバレッジや全実行経路の網羅率は計測していない。
- [受入表](../ACCEPTANCE.md) 29件の記述・過去結果は [全件照合済み](raw/04-history.md)。今回、P0-01は現行verifyで確認。P0-02はバンドル作成までで、起動・許可は未実施。P0-03〜12およびP1-01〜17は今回の実機判定なし。利用中のアプリ、窓、画面構成、クリップボード、権限、ログイン、ユーザー保存領域へ影響しない隔離環境に限定したため。過去の合格日を今回の成功日として扱わない。
- 他OS・Intel・異なる倍率の複数画面・他社アプリの動的メニュー・ロックやスリープ・長時間稼働・大量窓の実測は専用環境で追加検証が必要。画面をまたぐ窓の最大交差面積による選択とバー全体の収まりは、期待仕様を確認してからP1-07で比較する。OS依存の非公開関数はシンボルの存在まで。CIの実効権限と成果物の実物は外部ジョブを起動せず未確認。
- アプリ内の外部サービス認証、課金、SQLやクラウド保存の経路は確認できず、該当する試験は対象外。実際の保存先は [データ管理](database.md)、外部依存と公開情報の確認限界は [依存関係](dependencies.md)、ログと権限は [セキュリティ](security.md) に記載した。
- [稼働時間・文字表現・保持と解放](raw/13-boundaries.md) も横断照合した。時計の種類と期限、入力と出力の文字コード、通知の解除とキューの待ち方向を追跡した。文字列表現に関する3候補は [補足の対照試験](raw/10-local.md) を実施した。
