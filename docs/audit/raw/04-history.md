# Transom 包括監査・文書と検証履歴

2026-12-12 の作業ツリーを対象に、記録と現行入口を読み合わせた。過去の試験結果は記録当時の条件にひも付けた。ビルド、テスト、GUI操作、GitHubの設定・実行結果の確認は親担当。今回この文書で実行した確認は既存ファイルの読み取りとハッシュ照合に限る。

## 先に統合したい指摘

|優先度・状態|根拠と影響|対策と確認|
|---|---|---|
|P2・確定／要件の記述が分岐|[AGENTS.md](../../../AGENTS.md#L11) は位置・サイズ変更を空間確保とドラッグのみに限定する。一方、同文書4行と [README.md](../../../README.md#L21)、[ARCHITECTURE.md](../../ARCHITECTURE.md#L32)、[ACCEPTANCE.md](../../ACCEPTANCE.md#L45) は明示的な通常／縦最大化と復元を認め、現行コードも実装する。条文の字面で判断すると正規機能を消し得る。|規則1に通常・縦最大化と復元を明記し、起動・走査時の自動移動禁止を独立して書く。P1-03/04/16/17の目的と照合する。|
|P2・確定／SHA-256一覧の対象が不明|[MANIFEST.sha256](../../../MANIFEST.sha256#L1) の41件中25件で現行ファイルと不一致。読み取り専用の `shasum -a 256 -c MANIFEST.sha256` で確認した。旧ログ2件とBUILD_STATUSは一致し、日本語README・追加テスト・画像は一覧に無い。verify／CI／両READMEにこの一覧を使用する入口は見つからない。|旧ZIP用なら対象タグ・日付・検証場所を明記して履歴へ。今後の配布で使用するなら同じ確定入力から生成し、ZIPと組にして配布物を照合する。SHAの不一致から改変の原因・悪意は判定できない。|
|P2・確定／現行入口に歴史と現役の指示が混在|[ACCEPTANCE.md](../../ACCEPTANCE.md#L5) の「すべて未実行」は同じ表の合格記録と衝突する。P0-01の34件、AGENTS冒頭のMac未コンパイル、[HANDOFF.md](../../HANDOFF.md#L20) の初回型エラー対応は初回引き継ぎ時の記述。README両言語96–100行が10/23を「最新」と呼ぶが [VALIDATION.md](../../VALIDATION-2026.md#L197) に10/26の隔離実行がある。|現行の実行手順と日付付き履歴を段落・列で明示する。READMEの「通常環境10/23」「隔離環境10/26」を区別し、61件・追加assertion・未受入の範囲を同期する。|
|P2・確定／能力フラグと描画経路の混同|[HANDOFF.md](../../HANDOFF.md#L32) は `private-relative-ordering=false` の場合に公開相対orderへ進むと説明する。[ARCHITECTURE.md](../../ARCHITECTURE.md#L40) と [WindowServer.swift](../../../Sources/TransomApp/WindowServer/WindowServer.swift#L114) の `order` は公開相対orderを使用する。同63行にprivate経路は診断用と明記。正確な窓ID用の非公開APIは引き続き必須。|能力の「検出」と実行経路を明記し、P0-03/05で現行の背面帯を含むCG順序と実入力を確かめる。|
|P3・確定／UI説明の残存|[ARCHITECTURE.md](../../ARCHITECTURE.md#L30) の固定30pt・WB、[ACCEPTANCE.md](../../ACCEPTANCE.md#L31) の「外付け文書タイトルをドラッグ」、BUILD_STATUSの稼働未試験はそれぞれ現行UIや現在地に使うと誤解を招く。|高さは既定30ptと明示し、TRと「空き領域（文書名はツールチップ）」へ更新する。旧ログ・旧機能名は日付付き結果欄に残す。|
|P2候補・配布ZIPへのライセンス同梱|[LICENSE](../../../LICENSE#L12) はコピーに著作権表示と許諾文を含めると記載する。[build-app.sh](../../../scripts/build-app.sh#L32) が格納するのは実行物・plist・ローカライズ素材・PkgInfo。[CI](../../../.github/workflows/macos.yml#L14) のZIPはそのappだけを追加する。ソースZIPにはリポジトリのLICENSEがあるが、CI開発ZIPのファイル構成には入らない。|バイナリを配布する際はLICENSEをその同じZIPまたはbundleに含め、生成物のファイル一覧と署名を確認する。今回の確認はスクリプトの読み取りまで。|

## 2026-10-26の10項目

IDは [REVIEW.md](../../REVIEW-2026.md#L7) 掲載の文字列を保持した。[VALIDATION.md](../../VALIDATION-2026.md#L197) の比較はmacOS 27.0.1／arm64／Xcode 27.1／Swift 6.4。外側の隔離を維持しつつ、ファイルサイズ制限で既定エンジンが停止したため一時shimでnative engineを使用した。記録上、61件／13 suite、AX 108・Controller 82 assertion、Menu 6ケース、Gesture/Shell各2条件、両bundleのad-hoc署名検証を確認。実GUIは未実施。

|ID・扱い|現在の実装と既存証拠|次の確認または判定条件|
|---|---|---|
|`AppController.activate.pendingFocusContextRevocation`・対応済み| [AppController.swift](../../../Sources/TransomApp/App/AppController.swift#L668) と専用の前面化permitが完了時の同一性を照合。取消は別アプリ前面化170行、対象アプリ退役265行、Space切替350行、対象パネル破棄657行、通常／縦最大化・空間確保の入口でも行う。[pendingFocusContextCases](../../../Tests/Regression/ControllerTests.swift.in#L536) の履歴は69/72→76/76、早期return追補は79/82→82/82。背景の明示的な閉じる・最小化は対照として保持した。|P0-09とSpace切替をLabで確認。送信済み操作の取消までは保証しない。10/22の一括取消不採用と両立する。|
|`drag.quick-focus-omits-frontmost`・対応済み| `AXAppWorker.move`（260行）から簡易focus確認を通り、前面PIDと対象focused windowを照合して位置を書き込む。過去の同一fixtureで104/108→108/108。正常前面の書込み1回、別アプリ前面と読み取り中の取消後は0回。|P1-02/13で実マウス・focus変更を検証する。模擬AXの成功をOSでの競合解消に広げない。|
|`AXAppWorker.scanNow.unboundedAXWindowsPostBudget`・条件付き| `AXAppWorker.scanNow` 144行の既存記録×取得AX参照の照合を確認。過去の疑似参照256×4096で1,048,576比較と29.957ms、CFSet対照0.252ms。索引化は未採用。|P1-14で実入力の件数・遅延・走査欠落を測る。同値参照と世代・削除判定が維持される条件で比較する。|
|`AXHeaderUnboundedText`・条件付き| `HeaderView.update` 264行はタイトル／見出しを保持し、`layout` 325行は文字幅を測る。未表示ビューの16384 UTF-16単位0.983msは単発値。|長い文字列・複雑なUnicodeを含む表示、実入力遅延、AXで受け取れる長さを確認。|
|`AXMenuStore.children.beforeCardinalityLimit`・条件付き| `AXMenuReader.readChildren` 178行以下はAXから配列を受け取った後で走査量を制御する。取得予算と返却配列サイズは別。|P1-11で実IPC時間、配列サイズ、上限時の無効表示を確認。|
|`AXMenuUnboundedEntryText`・条件付き| `MenuCoordinator.makeMenu` 101行で項目を構築する。過去の500項目×16384文字の18.298msは構築のみ。|実popup・tracking・描画を別々に測る。|
|`axmenu.foreign-element-owner-unbound`・前提未確認| `AXMenuStore.execute` 99行以下はroot・path・AX参照・role・title・enabled・AXPress対応と文脈を検証する。末端参照を対象PIDへ明示的に照合する実装は確認できない。過去のfixtureは実OSでの参照受け渡しを検証していない。|親がOSの参照所有者を確認できる範囲を評価する。過去のSDK調査には仮説を成立させる契約が見つからなかった。|
|`ci.pr-code-implicit-token-scope`・条件付きの設定改善| `.github/workflows/macos.yml` 2行のイベントは通常のpull_requestを含み、permissions指定はない。10/26の文書はfork PRの書込みが標準で渡るという主張を採用していない。|リポジトリ・組織設定と実行記録の実効権限を確認する。必要権限が読取りのみなら明示する。|
|`frametracker.visible-window-mainactor-cadence`・条件付き| `FrameTracker.start/sample` の240Hzはタイマー設定。監視停止と対象別サンプル・PID照合にはfixtureがある。|操作中だけの実効頻度、メインスレッド占有、測定対象数をP1-14で確認。|
|`windowserver.full-list-mainactor-cardinality`・既知の負荷候補| `WindowServer.read` の窓一覧と順序は、背面配置・干渉の確認に使う。ARCHITECTURE 64行に背景キューでの待ち合いをMainActorへ移した旧記録がある。|現行環境の取得時間をP1-05/14で測る。件数を省く変更は順序照合と入力保全を同時に検証する。|

## レビュー履歴と現行経路

|記録|扱いと現行入口|反証・未確認|
|---|---|---|
|9/10 Linux初期検証、9/16 Mac引き継ぎ|対応済み。Linux XCTest 34件・構文。次にMacでSwift Testingへ移行し34件・両製品コンパイル・署名。現行は `Package.swift:9,27,32` と `verify.sh:7–22`。|旧ログ末尾の「0 tests」はXCTest 34件とは別のSwift Testingの結果。非公開APIの検出フラグは実描画の証拠に使わない。 [VALIDATION.md](../../VALIDATION-2026.md#L447)|
|9/10の安全契約|維持。IDと世代はCore `WindowToken` と `AXAppWorker.exactRecord`（156行）、不在・属性失敗は `scanNow`、文書や選択は `AXMenuStore.validateWitness`（59行）、副作用は `commitOnce`、描画は `WindowServer.order` とCore Ordering。|実AX・実NSMenuなしの証拠は仕組みとfixtureの対象条件まで。検証から送信までと複数書込みは原子的でない。 [REVIEW.md](../../REVIEW-2026.md#L101)|
|9/17 前面化、順序・角の隙間、Stage Manager、追従|限定的に実機確認。公開相対orderとCG順序確認、48pt背面帯、CG実寸でも最小サイズ照合、MainActorでのCG取得、FrameTrackerの短周期追従。現行は `WindowServer.swift:69,114`、`AppController.render` 387行、`HeaderPanel.hide/reveal/probe` 43行以下。|Stage Managerはストリップの縮小窓を除外した記録。Mission Controlのタイルクリック・アニメーション、別OS・複数画面とApple Silicon以外は別試験。非公開経路の失敗後3回停止は当時の挙動。 [REVIEW.md](../../REVIEW-2026.md#L127) [VALIDATION.md](../../VALIDATION-2026.md#L497)|
|9/17 NSMenu取消・sheet・Electronのnil前面とA/B実行|対応済み（記録の範囲）。`MainRunLoop.perform` をcommon modeで配送、`AXUtilities.hasSheet` 48行を走査・操作の両方で使用、`AXAppWorker.frontmostPID` 169行はAXがnilのときだけNSWorkspaceを参照。A/Bのコピー・保存に記録あり。|P0-10のタイトル変更、P1-15の第三者アプリでのAXPressは未実施。ChromeとSafariの展開は [ACCEPTANCE.md](../../ACCEPTANCE.md#L44) に後追い証拠がある。 [REVIEW.md](../../REVIEW-2026.md#L139)|
|9/18–20 ローカライズ、署名、外観、右クリック・除外、ログイン、ドラッグ|対応済みの履歴。英訳は `Localizable.strings` とS06/07、署名は `build-app.sh:41`、外観とログインは `AppController.applyAppearance` 835行／`toggleLoginItem` 970行、ドラッグとダブルクリックは `TitleBarGesture` と `HeaderView` 78/238行。|新端末のTCC・ログイン登録とOSのイベント配送はS06/07やCoreの合格だけでは確認できない。 [VALIDATION.md](../../VALIDATION-2026.md#L513)|
|10/02 クリック時のちらつき・複数窓focus・メニュー欠け|初回は順序変更抑制まで。追加修正で同じ描画処理内の再計測、対象窓の `AXMain`（`AXAppWorker.focus` 201行以下）、画面座標の独立NSMenu（`MenuCoordinator.request` 32行以下）。次の記録でLabの物理クリック・保存・sheet・閉じるを確認。|初回の未解消記述は同日の後続記録で部分的に上書き。Finder・Codexは展開後Esc。第三者アプリへの実行成功には数えない。 [VALIDATION.md](../../VALIDATION-2026.md#L404) [VALIDATION.md](../../VALIDATION-2026.md#L426)|
|10/02 縦最大化|対応済み。上端5pt、`toggleVerticalMaximize` 559行、`AXAppWorker.reserve` 307行で位置・サイズ各1回とCGでの実際の受理枠を扱う。実機でLab Bの復元・A不変・通常履歴との合成を確認。|実マウスで操作後に横位置や幅を変更した状態の縦復元は未確認。H02は純粋計算対照。 [VALIDATION.md](../../VALIDATION-2026.md#L386)|
|10/15：受理枠、一覧不完全、古い空間確保完了、NSMenu再入|対応済み。実AXの二段階 `reserve` と `AppController.reposition/statusPlacement` 630/652行、`scanNow` と `Presence`、現在permit一致、`MenuCoordinator.request` の世代照合。AX placement/scan・Controller placement/completion・Menuの回帰へ接続。|受理枠は実アプリのサイズ制約で要再確認。状態表示は古いメニュー実行完了の例外あり（TEST_AUDIT 51行）。 [REVIEW.md](../../REVIEW-2026.md#L79)|
|10/15：3クリック、見出し差替え、描画再入、物理画面判定|対応済み。Core `TitleBarGesture` とR01、`HeadingMismatch` のcache無効化（AXMenuStore 74–91行）、`DragCoordinator.cancel` 36行とControllerのdrag完了通知、R02–04の画面座標。|シート往復削減、別々の明示クリックの一律抑止、静的検査対象API拡大は当時不採用。古い再現は実マウスや動的メニューで再実行していない。 [REVIEW.md](../../REVIEW-2026.md#L83)|
|10/18 取消後の書込みと配色|対応済み。 `AXAppWorker.focus/move/reserve` 201/260/307行、実 `HeaderView.refreshTextTint` 307行。取消12ケースと正常3ケース、配色7ケースの履歴。現行AX cancellationCasesとA09へ接続。|最終確認後のAX IPC競合、実画素と実イベントは残る。 [REVIEW.md](../../REVIEW-2026.md#L54) [VALIDATION.md](../../VALIDATION-2026.md#L351)|
|10/18 別プロセス一体移動、追跡3改善|一体移動は不採用（X07）。戻り値0でも他プロセスのバー枠は動かなかった。追跡は即時sample、`ServerSnapshot` 索引、ドラッグ後の座標源統一を採用（X04–06）。現行 `observeMouseInteraction` 222行、`FrameTracker.start/sample` 19/41行、`WindowServer.swift:39`。|物理ドラッグの対象枠が動かなかった試験は未成立。数値はfixtureの初動・構築・座標源の比較。Safari/Chromeの日常負荷は未確認。 [VALIDATION.md](../../VALIDATION-2026.md#L296) [VALIDATION.md](../../VALIDATION-2026.md#L322)|
|10/22 所有PID・bash3.2|対応済み。 `AppController.follow` 317行、`verify.sh` 13行。X01/X02はController trackerCasesとShellへ移された。X03の全extraPermits取消は不採用。10/26は専用前面化だけを取消。|PID一致だけでは同一プロセス内の窓世代を判別できない。hidden後のmouseUpは直接配送のfixtureまで。 [REVIEW.md](../../REVIEW-2026.md#L37) [VALIDATION.md](../../VALIDATION-2026.md#L278)|
|10/23 初回監査・補強|57件→61件、LV-01〜05とGAP-01〜09を恒久化。Regression 5群とM01〜09の検出。アプリの製品動作はこの補強の変更対象外。|見逃しを見つけた初回M01〜M03と補強後の検出を同じ結果として扱わない。 [TEST_AUDIT.md](../../TEST_AUDIT.md#L3) [VALIDATION.md](../../VALIDATION-2026.md#L227)|

## 過去のテストIDと現行の確認点

元の関数名・期待値・評価は [TEST_AUDIT.md](../../TEST_AUDIT.md#L110) の個別台帳が正本。古い行番号を現行ファイルの行番号として引用しない。Coreの主要実装に対する試験名は `Tests/TransomCoreTests/`、アプリは `Tests/TransomAppTests/`、外部応答を置換する試験は `Tests/Regression/` にある。

|ID（初回台帳・追補）|現行の追跡先・評価|
|---|---|
|G01–G13| `TransomCoreTests.swift` のGeometry。G01/02/03/05/06/08/11/12はバーの外付け・余白・画面境界・帯の幾何を検証。G04は予約枠の計算へ改名し別窓不変はControllerで確認。G07は幅・高さを分離。G09/10は片道値を追加（LV-01/02・M01）、G13は正常対照を置き複数の不正値を分離（LV-03）。|
|L01–L06|同ファイルのLayout。整列、空集合、可視数、3ボタン、非交差。可変高さ・実文字幅・実ボタンの検査はA05–07が補う。|
|F01–F07|同ファイルのIdentityAndFocus。世代、同名異窓、同窓異文書、非前面、modal/minimized、正常対照。F06はPolicyの入力を検査し、本番のAX属性検証は `AccessibilityTests.focusCases` 123行へ追う。|
|P01–P04|同ファイルのPermit。一回・取消・期限・並行commit。成功／不明／失敗の実worker経路は `actionCases/cancellationCases/menuCases` 165/185/379行を参照。異なるpermitを発行する独立したクリックの抑止は仕様外。|
|J01–J04、R01–R04| `TransomCoreTests.swift` のTitleBarGestureと `GestureRegressionTests.swift`。2.9pt/3ptの境界、3クリック、物理画面/visibleFrameの使い分け・負座標、画面外の非推定。A08・GestureがAppKit側の直接配送と初期座標を補う。|
|N01–N05| `TransomCoreTests.swift` のPresenceと `PresenceRefreshTests.swift`。一時失敗、不在2回、再出現、部分更新。実workerからのlisted/refreshed作成と参照差によるincarnationは `scanCases` 320行。|
|O01–O07| `TransomCoreTests.swift` のOrdering。背面順序、交差、同所有者、ID欠損。枠と順序を入力するCore試験であり、実WindowServer配置・入力透過はP0-03/05。|
|H01–H03| `MaximizeHistoryTests.swift` の受理枠・横変更保持・純粋な復元枠合成。H03は `pureFullAndVerticalRestorationFramesCompose` に改名（LV-04）。履歴2辞書と2窓は `ControllerTests.placementCases` 396行・M09で補う。|
|A01–A04| `TrackingTests.swift`。A02をA01の `duplicateIDsKeepFirstDescriptionAndNewSnapshotDoesNotMutateOld` に統合（LV-05、7行）。A03/04は即時起動・停止再開（47/59行）。非空IDで実followとPID照合は `ControllerTests.trackerCases` 287行、M02/03。|
|A05–A09| `HeaderViewTests.swift` の高さ/ヒット（39行）、overflow（60行）、3ボタン（82行）、hidden時の直接イベント（94行）、配色（136行）。非表示の所有NSWindowと直接配送を使う。|
|LV-01–LV-05|上記のG09、G10、G13、H03、A02を改良・統合済み。初回の「低価値」を現在の関数へそのまま転記しない。|
|GAP-01–GAP-09|01 非空ID→follow、02 実workerの属性拒否、03 実workerの副作用回数、04 恒久入口と監視解除、05 別窓・二段階・受理枠、06 可変高さとoverflow、07 ジェスチャと初期座標、08 文脈・要求世代・run loop、09 走査と世代。すべて自動経路を補強済み。実GUIや実OS配送は未解決。 [TEST_AUDIT.md](../../TEST_AUDIT.md#L18)|
|S01–S08| `check-source.py` 10/16/18/22/27/34/48行のplist、アクセサリ、英語、必須ファイル、AX境界、日本語、英語キーと、`verify.sh:5` のbash構文。S05–07は正規表現、S08は構文。非再帰や間接呼出し、翻訳の意味・書式、Bash 3.2実行時挙動を単独では保証しない。|
|X01–X07|X01 所有PID（Controllerへ）、X02 Bash 3.2（Shellへ）、X03 transition一括取消（不採用、契約の差に注意）、X04 初動と解除（Controllerへ）、X05 座標源（合成データ）、X06 索引（単体性能比較）、X07 別プロセス結合（技術比較で不採用）。根拠ディレクトリは [TEST_AUDIT.md](../../TEST_AUDIT.md#L270)。`dist` の該当ディレクトリの存在を確認した。保存済みハーネスは未実行。|
|M00–M09|M00は無変更基準。M01 座標、M02 ID指定、M03 PID、M04 permit、M05 modal、M06 pointer、M07 RunLoop、M08 popup後文脈、M09 履歴。初回M01–03は未検出、M04は検出。補強後にM01–09を意図したassertionで検出した記録がある。 [VALIDATION.md](../../VALIDATION-2026.md#L238)|

## 受入29項目と残る条件

|受入ID|過去の確認・今回の扱い|
|---|---|
|P0-01/02|ビルド、起動、AX許可。P0-01の34件は当時の記録。現行は通常スクリプトを実行して結果・環境別に記録する。P0-02はビルドやCLI能力フラグとは別。|
|P0-03/04/05|元の操作部を覆わない配置、A/Bの独立、別アプリとの前後順。幾何・CG順序、角埋め後の位置問い合わせの旧証拠。P0-03は最初の表で目視未実施。現行の入力保全は再確認が必要。|
|P0-06/07/08|Aのコピー、A/Bの保存。Labの `saveFixture`（`Sources/TransomLab/main.swift:65`）が実対象とログを追える。fixtureだけで実クリップボード・保存先の読戻しは済まない。|
|P0-09/10/11/12|メニュー中の別窓／別アプリ、対象閉鎖／タイトル、sheet、AX無応答。9/17にアプリ切替・閉鎖・sheet・Lab停止から復帰を確認した記録。P0-09の表中の実測は別アプリ切替、P0-10のタイトル変更は未実施。無応答時の実動作と一回実行は別々に確かめる。|
|P1-01/02/03/04/05/06| native/外付けドラッグ、上端非表示、単一窓の空間確保、ライフサイクル、全画面。9/17の合格と、10/18の操作ツールで移動が成立しない試行は条件が違う。後者を現行の合格へ転用しない。|
|P1-07/08/09|実複数画面は未実施。Spaces切替と窓の移動は過去に合格。Mission ControlとStage Managerは縮小配置から復帰の一部を観測し、MCタイルへの入力やアニメーション統合は未確認。|
|P1-10/11/12|キーボード、動的メニュー、連続操作の旧結果あり。Chromeの遅延生成ブックマークは既知制限。P1-12の見出し2回クリックで実行増なしは、実行要求を送った後の応答不明と同じ条件ではない。|
|P1-13/14/15|lock/表示消灯/TCCと復帰は旧結果あり。完全なシステムスリープは未実施。多数窓の旧CPU・RSSはその時点の構成限定。第三者アプリのメニュー展開の観測（Chrome/Safari等）をAXPress成功へ広げず、CotEditorは未導入。|
|P1-16/17|一枚の最小化・通常最大化・復元・閉じる、上端5ptの縦最大化。未保存のダイアログ、第三者のサイズ制限、後から横を変えた縦復元、複数画面が残る。|

手動テストの結果は [ACCEPTANCE.md](../../ACCEPTANCE.md#L7) と日付付きの [VALIDATION.md](../../VALIDATION.md) を対応させる。macOS 14が最小ビルド対象、CIのマシン指定はmacos-15、過去の実ハード記録は主に26/27.0.1のApple Silicon。3つは異なる情報として維持する。

## 構成・配布・証拠の運用

|対象と確認箇所|判断と対策・検証|
|---|---|
|[README.md](../../../README.md#L28) と [README.ja.md](../../../README.ja.md#L28)|機能、配置の明示操作、固定パス・TCC、Developer Preview、公開条件は日英で概ね一致。通常verifyはPythonを使い、現在の最小Python 3.9は [Tests/Regression/README.md](../../../Tests/Regression/README.md#L3) に記載。通常のアプリ作成に必要なのはSwift 6、検証にはPython 3.9以降も必要と、開発節で分けて記載する。CLIの `--capabilities` を実利用可能性へ拡大しない。|
|[CONTRIBUTING.md](../../../CONTRIBUTING.md#L19) と [AGENTS.md](../../../AGENTS.md#L24)|実機はLabを使用し、OS・CPU・ツールチェーン・結果を記録する方針は一致。履歴のmacOS 26.6で得た合格と現在実行した結果を別に表示する。不具合報告の診断・画像は投稿前の目視確認を維持。|
|[Package.swift](../../../Package.swift#L9)、[Info.plist](../../../Resources/Info.plist#L6)、[LabInfo.plist](../../../Resources/LabInfo.plist#L5)、[英語UI](../../../Resources/en.lproj/Localizable.strings)、[LICENSE](../../../LICENSE)|SwiftPMのCoreは共通、App・Lab・C bridgeはmacOS。macOS 14とSwift言語モード5。アプリとLabは別ID、bundle版は0.1.0（build 1）、日英READMEの0.1.0-devはプレビュー表記。配布物を追う際は版だけでなくcommit SHA・署名・構築日も記録。MITと参照先の出典を維持。 |
|[macos.yml](../../../.github/workflows/macos.yml#L1)|push／pull_request／手動、macos-15、checkout v4、通常verify、debugの通常版だけを `ditto` でアーカイブし、`Transom-local-dev` としてアップロード。Labはコンパイルするが同workflowではLab bundleを作らない。アーティファクトを実機受入・公証・公開リリースと扱わない。実際のCI成功、runner toolchain、token、組織設定は未確認。ファイル末尾の「作成環境から未実行」は現在の稼働判断に使用しない。|
|[verify.sh](../../../scripts/verify.sh#L5) と [check-source.py](../../../scripts/check-source.py#L10)|シェル構文・設定の後でOS分岐。macOSは2製品コンパイル、Swift Testing、5群。LinuxはCoreとApp/LabのSwift構文のみ。CIが通常verifyを経由する一方、S04は必要ファイルの存在と一部設定を検査し、READMEリンク・MANIFEST・検証日付の整合は対象外。静的チェック項目を追加する場合は検出した具体的な退行と結び付ける。|
|[run-regression-tests.py](../../../scripts/run-regression-tests.py#L157) と [Regression README](../../../Tests/Regression/README.md#L15)|通常は一意な `.build/regression-*`。AXは実ソース＋属性・CG・action fixture、Controllerは実宣言の抽出＋偽worker/panel/OS、Menuは偽標準メニュー、Gestureはpointerだけ固定、Shellはplugin有無の呼出し引数・順序。runnerは正の件数と一致結果を判定し、非zero exitを伝える。旧文書のAX 102／Controller 59は10/23当時。10/26で増えた `quickMoveFrontmostCases`（237行）、`pendingFocusContextCases`（536行）の契約を表に追記できる。|
|回帰結果の保存 [run-regression-tests.py](../../../scripts/run-regression-tests.py#L165)|P3・静的に確認。READMEの `--output-dir <新しいディレクトリ>` に対し、runnerは `mkdir(..., exist_ok=True)` で既存ディレクトリを受理する。前回allと同じ場所に `--suite` だけを実行すると、未選択suiteの古いログ／バイナリが残り、新しい `source-hashes.json` と混在する。既定の一意ディレクトリでは発生しない。新規出力先の要件を強制するかrun単位の下位ディレクトリを生成し、allと部分実行の証拠が混ざらないことを親が確認する。|
|[build-app.sh](../../../scripts/build-app.sh#L10) と配布の範囲|既定debug、`--release`・`--lab`・任意ARCH。固定distへビルドし、plist lintの後、見つかれば鍵束のTransom、指定値、またはad-hocで署名する。署名検証後に固定出力を置換し、アプリ起動・インストール・公証の機能はない。末尾56行の表示は署名方式を問わずad-hocと述べるため、実際の署名種別は過去の検証と同様に別途観測する。運用改善は署名identityに応じた表示への変更。|
|buildの中断・同時実行 [build-app.sh](../../../scripts/build-app.sh#L27)|P2候補・静的確認。製品ごとの固定stagingを先に消し、同一製品の2実行は同じstagingを共有する。最終位置の既存bundleを削除した後に `mv` が異常終了すると元の出力が残らない。署名エラーが49行以前なら従来版は維持される。依頼元が単一ビルドの限り通常CIは該当しにくい。並行運用が必要なら製品単位の排他と一意な作業ディレクトリ、失敗時に旧版を保持できる置換を検討し、使い捨てコピーで確認する。|
|[.gitignore](../../../.gitignore#L1) と日付付き証拠| `.build/` と `dist/` は非追跡。10/15・18・22・23の記録にある `dist` の主要ディレクトリはローカルで存在を確認した。各 `/tmp` の寿命・非追跡資料の配布先での再現性、記録されたハッシュ全件の一致までは未確認。監査に使う結果はcommit・コマンド・OS・件数・失敗条件を持つ小さな再現記録にする。個人の画面／ログ、署名用情報は同梱しない。|
|[SOURCES.md](../../SOURCES.md#L3) と過去のログ|Apple公開AX/AppKitはAPI参照、JankyBorders／Hammerspoon／Menuwhereは技術検討。参照先の現行挙動、ライセンス改定、実機結果をこの文書から推定しない。[verification-log.txt](../../verification-log.txt#L94) と [test-results-core.txt](../../test-results-core.txt#L115) はLinuxの旧34 XCTest成功を保存。現在のMac build用ログには転用しない。|
|[Safariの参照画像](../../images/transom-safari-reference.png)|2120×1226 RGBA。日英READMEの15行から参照し、同17行で2026-10-04の外観資料と明記。ローカル画像を確認すると、Safariのメニュー見出しがネイティブ3色ボタンとツールバーの上に並ぶ。右端は切れていてWindows風3ボタンの配置、メニューの操作、入力保全、現行のGitHub状態を証明する画像ではない。通常bundleは `Resources/*.lproj` をコピーし、この画像はREADME用。|
|今回並行作成中の監査ファイル| `docs/audit/coverage.md` と `progress.md` は親の進捗・網羅表。`raw/01-inventory.md` は追跡対象一覧、`01-tests.md` はテスト別確認、`02-actions.md` は操作、`03-projection.md` は表示・追跡。本書は過去の判断、テストID、現行文書の矛盾と運用を担当する。|
