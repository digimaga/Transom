# Transom 追加監査 — 起動・設定・配布

基点は `19141e54561887a4a2d8f3b90e9235889aed29cc`。README.md、HANDOFF、REVIEW、VALIDATION、ACCEPTANCEの契約・過去の検証範囲から確認を開始した。今回の根拠は現在のソースの静的照合。実機操作、外部通信、製品・設定・テストの変更は行わない。

## 実害をコードから確定できた箇所

### L1. 高さを増やすと最大化済みの窓から復元の入口が消える（P2）

- 呼出しは `AppController.createStatusMenu` → `setBarHeight`（Sources/TransomApp/App/AppController.swift:746–755, 803–810）→ `applyAppearance` → `requestMetadata` → `render`。高さ設定は対象窓を動かさない。通常・縦最大化は操作時点の高さで上端を決め（同:522–545, 559–585）、描画は現在の高さで不足を判定して隠す（同:405–416、Sources/TransomCore/Geometry.swift:48–53, 65–67）。外付けバーの最大化ボタン・右クリック・ダブルクリックが同時に消える。
- 条件は低いバーで画面上端ぴったりまで最大化してから高い設定を選ぶこと。使用可能領域の上端33pt、旧24ptなら適用窓の上端57pt。新38ptのバー上端は19ptになり、許容下限32.5ptを満たさない。値はローカルで再計算した。上端に追加の空間がある窓や高さを下げる場合、同じ問題は起きない。履歴はこの分岐の `hide()` では消えず、元の高さに戻せば操作が再び可能。TRの明示的な空間確保で再表示できる場合もあり、履歴自体の消失や元の操作部との重なりではない。
- 修正案はTRメニューから追跡中の最前面窓に既存の復元操作を明示的に行える入口を持たせること。配置の自動変更や重ね表示を使わず、現在の窓ID・フォーカス・受理枠・履歴を検証する。回帰は24→38の通常／縦最大化、元の高さに戻す対照、38→24、余白が十分な窓、履歴なしと古い履歴の拒否を含める。高さごとの配置テスト（Tests/TransomAppTests/HeaderViewTests.swift:39）はこの設定変更後の操作導線を通らない。

### L2. 停止・操作交替後の古い完了が新しい状態表示に混ざる（P3）

- `AXAppWorker.submit` の完了はメインRunLoopに配送される（Sources/TransomApp/Accessibility/AXAppWorker.swift:35–42）。`AppController.suspend`（AppController.swift:356–370）は配置permitを取り消すが参照と対象を残す。`reserveFocused` と `reposition` の最終コールバック（同:644–648, 920–935）は参照一致だけを見ており、取消済みでも後続の状態通知を更新する。最終読み戻し成功後に停止を挟むと通常・縦最大化の完了側（同:541–553, 581–593）が旧トークンの履歴を停止後に書き戻す。別系統では `pressWindowButton`（同:505–518）と `MenuCoordinator.request` のexecute完了（Sources/TransomApp/Menu/MenuCoordinator.swift:88–93）がそれぞれ世代・要求の照合前に状態を更新する。
- 条件は該当操作の完了がUIに届くまでの間に停止／交替を入れること。`status`（AppController.swift:865–880）の `lastMessage` はTRのツールチップに残る。別の配置操作が先にpermitを置き換えた場合は一致チェックで拒否される。scanは同じworker stateとrunningを照合し（同:274–292）、activationの完了もpending permitを比較する（同:668–682）。旧窓の再表示やAXPressの再送を示す経路はない。送信済み操作の結果を利用者に知らせる必要もあるため、現行状態と操作履歴の表示を切り分ける。
- 修正案は停止・対象退役で保留配置の所有参照を破棄し、タイムアウト済み・取消済みの成功で履歴を書かないよう、完了側で対象世代と所有者を照合すること。既に送信したAXPressの成功・応答不明を伝える場合は現在操作の表示へ上書きせず扱う。回帰は結果配送を保留して停止→再開し、旧エラーが新表示を変えない、旧最大化成功が孤立した履歴を作らない、稼働中の現行成功と応答不明の通知が保たれることを確認する。

### L3. 期限切れのドラッグが高速監視を継続できる（P2、発生条件付き）

- `DragCoordinator.begin` のfocus完了は期限切れでreturnし、`session` を取り除かない（Sources/TransomApp/Header/DragCoordinator.swift:13, 34–57）。`ended` → `pump` も `ready == false` なら何も解除しない（同:71–76）。`AppController.tick`（AppController.swift:203–219）は `drag.target != nil` だけで追跡を延長し続ける。FrameTracker.swift:17–47の240Hz設定およびCG一覧を読む50ms周期が、ポインタを離した後も継続し得る。
- 条件はfocusの応答配送時点で180秒のpermitが既に失効しており（`OperationPermit.swift:11–17`）、先にmouseUpを受けた場合も含む。別経路として、既にreadyのドラッグでmouseUpが届かないと、次のmove・取消がなければ期限が過ぎても対象が残る。AppKitが実際にmouseUpを落とすか、システムスリープ中の時計の進み方、この条件の実頻度・実CPUは未計測。通常のrelease、worker move失敗、別アプリの前面化、Space・権限によるsuspendは取消する。期限後にAX位置を書き込めるという所見ではない。
- 修正案は既存の `tick` に期限切れドラッグを取消す入口を設け、遅延focusの古いコールバックでは後続のセッションを触らない。回帰は時刻を制御してfocus前とready後の両方で失効、releaseなし／あり、別セッション開始後に旧完了が来るケースを与え、対象が解け監視が通常周期へ戻りAX位置書込みがないことを確認する。

### L4. アプリ除外の即時適用がクリックしたPIDだけに限られる（P3）

- `createStatusMenu` → `excludeFocusedApplication`、または `HeaderView.contextExclude` → `makePanel.onExclude` → `AppController.exclude` は `addExclusion` へbundle IDとPIDを渡す（AppController.swift:499–501, 697–706, 937–955、Sources/TransomApp/Header/HeaderView.swift:150–170）。`excludedBundleIDs` はアプリ識別子単位だが、`addExclusion` はクリック対象PIDしか `retire` しない。`valid` も除外設定を読み直さない（AppController.swift:378–385）。同じbundle IDの別プロセスが追跡されていれば、その窓は次の約2秒周期の `refreshApplications`（同:203, 243–260）まで表示・操作可能。
- 単一プロセスでは即時に消える。除外設定は保存されるため後続のrefreshと再起動では同一bundleの新規プロセスも除外される。現在のcontext入口はPIDだけでworkerを引くため、古いコンテキストメニューのアクションが残りPIDが再利用された場合、別世代のbundleを除外し得る。AppKit上のメニュー残留・PID再利用の同時発生は未観測。
- 修正案はcontext入口を `worker(for:)` の世代照合に通し、bundle IDが一致する追跡workerを設定保存後に一括退役すること。回帰は同一bundleの2PIDと無関係な1PID、古いtokenと現worker、除外解除後の再走査、bundle IDなしの窓を確認する。

### L5. 古いSHA-256一覧で現在の配布ソースを照合すると失敗する（P3）

- `MANIFEST.sha256:1–41` を現在の作業ツリーとGitのHEADの両方で照合し、41件中25件が不一致、16件が一致した。現在の英語リソース `Resources/en.lproj/Localizable.strings`、日本語README、追加テストや検証スクリプトなども一覧外。コマンドは `shasum -a 256 -c MANIFEST.sha256` と、Gitオブジェクトの内容をPythonのSHA-256へ渡す読み取り専用比較。現在のソースZIPについてこの一覧で全ファイルの整合性を検証できない。
- `scripts/build-app.sh` とCIは一覧を参照せず、ビルド、署名検証、ZIP生成は独立している。README.md:100が歴史的記録と明記するのは `BUILD_STATUS.json`。ファイル破損・署名不良・現在行われた公証の有無をこの比較から推定しない。
- 修正案は現在版の検証手段として扱うならソースZIP生成時点でその対象を列挙して作り直し、歴史資料として残す場合は対象の版を明記すること。回帰は新規ZIPの全対象が一致し、1バイト変更した対象を検出し、成果物・秘密・監査作業中ファイルを意図せず混ぜないこと。

## 改善候補・実機で切り分ける事項

|観点|実際の経路と条件・反証|修正案と回帰|
|---|---|---|
|ディスプレイのみ消灯|AppController.swift:150–184, 186–197 の停止はシステムスリープ、セッション非アクティブ、権限・有効状態に依存する。画面構成変更は隔離であり、ディスプレイ消灯専用通知の購読はない。docs/ACCEPTANCE.md:42（P1-13）には過去の消灯中パネル0件の観測があるが、その観測から本体のcancel経路までは特定できない。OSが他の購読通知を出すかは今回未観測。|Labのみで単独消灯、ロックを伴う消灯、モニター着脱、システムスリープを区別し、監視停止・permit取消・復帰を確認。欠落が確認できた場合だけ通知を追加し、単なる構成変更では停止し続けないことを試す。|
|権限喪失・通知寿命|AppController.swift:125–149, 186–203, 222–241, 243–292, 356–370。許可を約1秒ごとに確認し、喪失を観測したtickが `suspend`。local/globalマウス監視とFrameTrackerを停止、AX workerとCFRunLoop sourceを除去、保留操作を取消。起動許可UIは明示要求／起動時と再有効化時だけ。通知からtickへ戻るまでの即時性や送信済みIPCの撤回は実証していない。|権限の問い合わせをUI操作のたびに追加する根拠はない。既存 `ControllerTests.swift.in:367–393` の模擬監視解除に、L2の遅延応答と許可切替の回帰を足す。AXObserverHub.swift:11–31 はsourceを外し、AXAppWorker.swift:33–60 はシリアルキュー上の保留処理が戻るまでobserverを保持し得る。再開後に古い通知が配送された場合でもcallbackはPIDのdirty化のみ。|
|対象アプリ、Transom、メニューの長時間停止|AXUtilities.swift:6–27 の160msは個々のAX要求の設定値、AXAppWorker.swift:74–153 の850msはread budgetであり、全ジョブのハードタイムアウトではない。AppController.swift:274–292, 378–416 は失敗時に隠し、scanが未完了でも4秒より古い窓を通常の描画で弾く。他のアプリは独立したキューを使う。過去のP0-12（docs/ACCEPTANCE.md:22）はLab停止中も他アプリの追従が続いたと記録している。Transomのメインループ自体が止まれば隠す処理も走らない。`MenuCoordinator.request` の45秒は実行許可期限で、期限到達だけで開いた標準メニューを閉じるタイマーはない（MenuCoordinator.swift:38, 73–86）。|L3と分け、LabのAX無応答、メインループ配送遅延、45秒経過後の選択を個別に確認する。閉じる仕様にするなら現行要求の期限で `cancelTrackingWithoutAnimation` を呼び、要求交替を照合。別アプリを待たせず、遅着後にコマンドを送らないことを確認する。|
|起動・終了の責務|main.swift:7–15, 18–28 の通常経路はaccessory設定→同一bundle IDの複数起動検出→`start`、終了通知→`stop`。`--capabilities` は能力の出力だけ。同時起動判定は列挙の瞬間値で排他取得ではなく、LaunchServicesの通常の単一起動経路外で双方が終了するかは未観測。AppController.swift:142–149 のstopは終端用で、TR項目の破棄やstartの多重呼出し防止は行わない。|通常の呼出元は1回の起動と終了である。明示終了、再起動、別パスからの起動、同時直起動を同一bundle IDで比べ、問題が成立した場合にだけ単一起動の判定を変える。|
|ログイン時の起動|AppController.swift:758, 970–994。メニュー表示のたびに `SMAppService.mainApp.status` を読み、.enabledではunregister、それ以外はregister。登録直後に未承認ならシステム設定を案内するが、その後メニューを開き直すとチェックが外れ、未承認と未登録を見分けられず、選択はまたregisterに進む。実際の再registerの結果と実ログインは未確認。独自UserDefaultsで登録状態を偽ってはいない。|未承認をメニューで状態として表示し、現在登録の解除とシステム設定での承認に対応する入口を明示する。実機か隔離したService Management代替で未登録→承認待ち→許可・解除、再起動、固定パス・署名変更を確認する。|
|色・線・高さの読み出しと見た目|AppController.swift:88–102, 768–852 で値を登録・復元し、0–5と24–40に収める。パネル新規作成にも反映（同:473–477）。`HeaderView.setAppearance/applyMetrics/layout/draw`（HeaderView.swift:226–238, 295–357）はポイント単位で、設定メニューの「px」と一致しない（AppController.swift:723–727, 749–753）。テキスト色は非線形RGB成分の加重和と0.55の閾値（HeaderView.swift:319–322）。中間灰色 #808080 には白を選び、sRGB相対輝度で白3.95対1、黒5.32対1となる。描画・可読性の実測ではなく、入力に対する決定値。|表示単位をptに合わせ、背景と黒白それぞれのコントラスト比から高い方を選ぶ。ベース／アクセント、明暗、2倍スケール、各高さ、ホバー消失後を比較。既存の黒・白テスト（HeaderViewTests.swift:142–152）に中間色を追加する。アーカイブが失敗したときは色がその場だけ変わり前値が残るため、保存成功時のみ反映するか保存失敗を知らせる。|
|公開診断の意味|AppController.swift:1014–1031 は固定キーのJSONを明示クリックで一般クリップボードに入れる。WindowServer.swift:57–64, 114–124 では非公開並べ替えを呼ばないため、`privateOrderingAvailable=true` でも `privateOrderingDisabled=false`、last code 0、失敗0は通常値のまま。機能が利用可能かと実際に使っているかを区別できない。HANDOFF.md:32の説明は公開経路へのfallback時代の記述。|機能名と実行経路を分け、現在使う公開背面配置を表示。旧フィールドを参照する消費先も確認する。能力true/falseの両場合で公開順序を使い、診断がそれを表すことを検証する。|
|Labのテスト記録|Sources/TransomLab/main.swift:46–50, 65–81 の `saveFixture` はmainWindowのA/Bを基にテキストを原子的に上書きした後、別操作でevents.logへ追記する。ファイル書込成功後にログ追記が失敗すればA.txt/B.txtは変更済みでエラーシートが出る。起動時にユーザーディレクトリを読むことはなく、テスト文言のみを置く。テキストビューに貼り付けた内容も保存され得る。|ログ欠落だけで未保存を判定しない。テスト用ディレクトリでデータ書込後のログ失敗を注入し、保存済みであることをメッセージで分かるようにする。通常のA/B識別・ログ追記・シートを維持する。|
|ビルド成果物の競合・失敗|scripts/build-app.sh:25–52。compile→configに応じたバイナリー・plist・翻訳を固定ステージングへコピー→署名／検証→旧出力を削除→移動。同一製品の並列buildは同じステージングを削除・上書きでき、旧出力削除後に移動が失敗すると旧成果物も失う。署名失敗自体は削除前。TransomとLabは異なるステージング。証明書の存在確認は秘密鍵付き署名IDの確認とは異なる。|同じ製品の公開工程を直列化し、固有ステージングから検証済み成果物だけを切り替え、切替失敗時に旧出力を保持する。ローカルfixtureで並行同製品、別製品、署名失敗、移動失敗を再現する。`CODESIGN_IDENTITY=-` を指定したad-hoc経路と明示指定を維持する。|

## 照合した格納先と対象外

- 本体が永続化する内容は `UserDefaults.standard` の有効状態、外観・高さ・除外bundle ID（AppController.swift:82–102, 768–832, 882–887, 950–968）と、Service Management管理のログイン登録（同:970–987）。AXの窓名はWindowSnapshotを経てツールチップ（AXAppWorker.swift:117–133、RuntimeModels.swift:12–25、HeaderView.swift:264–278）、文書URL・メニュー名・選択範囲はメニューの対象を再確認するメモリー内情報（AXMenuStore.swift:50–71, 74–129）。選択文字列そのものの取得経路は見つからない。通常／縦最大化の履歴は窓トークン付きのメモリーで、通常のパネル除去時に消える。L2の遅着だけが例外候補。
- ログ出力を `Logger`、`status`／`onStatus`、`print`、Labのファイル出力から照合した。AXAppWorker.swift:164–236、AXMenuStore.swift:59–70, 145–160 は理由コード（前面PIDなどの数値を含む）、WindowServer.swift:89–92 と DragCoordinator.swift:81–90 は時間、AppController.swift:443–456 は数値IDと順序、同:865–880 は定型文またはTransomErrorの定型文と数値コード（RuntimeModels.swift:34–64）。生の窓名・文書URL・メニュー名・選択範囲を診断・ログへ渡す本体経路は見つからない。アプリごとの除外名はローカルのメニューに表示され、コピー診断は件数のみ。一般クリップボードを空にしてJSONで置換する動作はメニューを選んだ時点の一般的なコピー範囲。
- `Package.swift:9–32` とplistはmacOS 14・Swift 6ツールチェーン／言語モード5、通常版とLabを別製品に構成。通常版の開発言語はja、キーは日本語、en.lprojを通常版だけにコピー（Resources/Info.plist:9–20、scripts/build-app.sh:33–38）。`check-source.py:31–54` はキーの有無を確認する。英訳80宣言の重複・単純なformat指定子を静的に照合し不一致なし。固定の英字 `Application` 代替名（AppController.swift:255–256）、診断のprivacy値（同:1025）、英語環境でも日本語固定のLabは別扱い。OS言語の実切替、旧パッケージの実バンドル解決は未実施。
- `scripts/verify.sh:5–22` はMacで両実行ファイルのbuild、Swift Testing、Regressionを、LinuxではCoreと構文解析を行う。`.github/workflows/macos.yml:10–22` は通常版のdebug bundleとZIPをアップロードし、Labはverify内でコンパイルする。ZIPは通常版の実行用で、Lab同梱・公証済み・インストール済み・対応OSごとの実AX成功を意味しない。非公開APIの到達は `TransomBridge.c` のwindow IDと能力確認。非公開順序関数の実行経路からは切り離されている。
- MacネイティブSwift/CアプリのためJavaScript、ブラウザーUI、SQL/DB、認証サーバー、外部送信、シリアライズされたウィンドウ内容を確認する層はない。Pythonは開発用のソースチェックとfixture起動、Bashはビルド、CIのネットワーク操作は配布成果物に限定される。CoreGraphicsから読むのは配置・順序のメタデータ。local/globalのNSEvent監視はマウスのみでイベントを加工せず、キー記録・画面画像を取得する本体経路は見つからない。ビルドは署名IDがad-hocでない場合 `--timestamp` を渡すため、ビルド時の通信可能性と本体の実行時通信は同一視しない。

## 今回の検証と制約

`python3 -B scripts/check-source.py` はexit 0。ソース配置、plist、翻訳キー存在の検査であり、AppKitの型チェックではない。別途、英訳80宣言の照合、SHA-256一覧の作業ツリーとHEADでの比較、座標・色の計算を行った。直接の `bash -n` は実行前フックが `check-run` 経由を要求して拒否された。指定ファイル以外へ実行ログを残す構文チェックは今回未実施。現在のアプリの起動・終了、TCC、Service Management、実GUI、ビルド、テストは今回実施しておらず、上で挙げた回帰は修正時の検証案。
