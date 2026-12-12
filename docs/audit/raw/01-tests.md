# Transom の個別テスト監査

この記録は現行のアサーションと照合先を読んだ結果。テスト実行は親担当。過去の実行証跡は [VALIDATION.md](../../VALIDATION.md) と [TEST_AUDIT.md](../../TEST_AUDIT.md) を参照。SwiftPM の件数と隔離テストの関数・実行ケース・アサーションは別に集計する。

`Package.swift:4-23` は Core を全環境、AppKit テストを macOS に登録。`scripts/verify.sh:5-22` はソース・シェルを検査し、macOS で本体・Lab のビルド、SwiftPM テスト、隔離回帰へ進む。Linux は Core と構文検査。以下の「価値」は削除によってどの故障が見えなくなるかを基準にした。

## SwiftPM Core

### Tests/TransomCoreTests/TransomCoreTests.swift（44件）

|行・テスト名|アサーションと削除で失う点|実入口・限界|
|---|---|---|
|10 `testExternalHeaderDoesNotOverlapNativeWindow`|別バーの下端＝窓上端、高さ30、非交差。標準配置の基準。|AppController.render/follow → externalHeader。実パネルの上下関係は別。|
|17 `testNoSpaceMeansNoOverlayAndNoMutation`|上端と15pt余白でnil。非表示になる閾値を守る。`window.y` は値型入力を再確認するだけ。|同入口。AX への送信がゼロかはこのケースから分からない。|
|24 `testHeaderFollowsWindowOverflowingScreenEdges`|左・右・下・左下でx/幅を維持して窓に接し、全体が横外ならnil。クランプ回帰を検出。|同入口。スクリーン収集・選択は別。|
|38 `testReserveSpaceCalculatesRequestedFrame`|y55・高さ820でバー空間。副作用なしの値を検査。|AppController.reserveSpaceの計算。別窓不変はController試験の役割。|
|46 `testReserveIsIdempotent`|確保済み枠に2回目の計算をしても同値。繰り返し移動の回帰を検出。|同入口。既に送ったIPCや書込み回数は検査外。|
|51 `testMaximizedFrameLeavesHeaderSpaceOnly`|全幅・下端を維持しバー分だけ上を空け、低い画面ではnil。|AppController の通常・縦最大化。設定高さの昇降や画面切替は実結線で別。|
|58 `testReserveRejectsImpossibleScreen`|正常対照に対して広過ぎる窓と低過ぎる画面を個別拒否。|reserveSpace。最小高の境界値は未検査。|
|67 `testNegativeCoordinateSecondaryDisplay`|負座標窓のバーy=-230。原点決め打ちを検出。|render/follow の幾何。NSScreen・実スケールは未検査。|
|72 `testCoordinateConversionRoundTrip`|Rectで15往復と片道278/678。恒等実装や高さ項脱落を検出。|RuntimeModels.ScreenGeometry。実NSScreen選択は別。|
|84 `testPointerConversionRoundTrip`|Pointで片道(-300,-600)と往復。Rectと異なる式を検査。|ScreenGeometry のポインタ経路。実ポインタ受信は別。|
|89 `testBestScreenUsesLargestIntersection`|二画面の大きい交差先を返す。配列先頭採用の回帰を検出。|render/follow/最大化/確保。完全画面外・同率は未検査。|
|95 `testPanelBackfillStaysInsideTargetFrame`|補助帯が窓幅内・窓下端以内、バーは非交差、帯0/NaNでは追加なし。|render/followのpanelFrame。OrderingPolicy と実配置は別。|
|108 `testInvalidRectRejected`|正常成功に対しNaN、±∞、幅0、高さ負を個別拒否する。|externalHeader。各属性と外部入力全パターンまでは網羅しない。|
|122 `testWideHeaderShowsAllMenus`|通常幅で4項目・overflowなし・タイトル幅>100。L04と同じfixtureで件数と余地を明示。|HeaderView.layout。実文字幅の計測はAppKit側。|
|128 `testNarrowHeaderProvidesOverflow`|320ptで全項目がoverflowに回り可視メニューなし。L04の狭幅と補完。|HeaderView.layout。実メニューの順番はAppKit試験にある。|
|134 `testNoOverlappingOrOutOfBoundsControls`|280〜1800pt刻みで横の領域が非負・幅内・非重複。|HeaderView.layout。列が消えても幾何制約だけでは検出できず、L05と組み合わせる。|
|146 `testMenusAreLeftAlignedAfterAppButton`|先頭+4、隣接、タイトルの左右端、狭幅のoverflowとの分離。L01/L02と併合可だが左右の定数契約を維持する。|HeaderView.layout。実文字幅・クリックは別。|
|157 `testWindowControlsSitFlushAtRightEdge`|5高さで右端・3個・幅40・隙間なし・他領域の高さと境界。|HeaderView.layout。AppKit試験は実ビューなので同じ層の重複ではない。|
|171 `testNoMenusStillShowsTitle`|空入力はoverflowなし、タイトル幅>300。空メニューの分岐を守る。|HeaderView.layout。実Appからの未公開との区別は検査外。|
|184 `testReusedWindowIDIsNotSameIdentity`|同じPID・IDでもincarnationが違えば異なる。等価性の契約。|AXAppWorker/Controllerのトークン。OSによる実再利用は未検査。|
|185 `testRestartedProcessIsNotSameIdentity`|同PID・ID・incarnationでもprocessInstanceが違えば異なる。前行の独立軸。|同経路。ハッシュ衝突の不在を要求する試験ではない。|
|188 `testSameTitleDifferentWindowsRejected`|同タイトルでIDだけ違う文脈を拒否。文字列マッチへの回帰を検出。|AXMenuStore.execute → FocusPolicy。本番ではwindow参照も検査。|
|193 `testSameWindowDifferentTabDocumentRejected`|同窓/同タイトルで文書URLだけ違うと拒否。|同経路。URL欠落への遷移やAX属性読み取りは隔離側と実機で補う。|
|198 `testInactiveAppRejected`|他PIDと前面PID不明を拒否。二つの負対照。|FocusPolicy。実NSWorkspaceへの代替判断はAXAppWorker。|
|203 `testModalAndMinimizedRejected`|真をそれぞれ単独付与して拒否。Core API契約。|AXMenuStoreは両方false固定（:62-63）。実AX判定はAXAppWorkerと隔離focusCases。|
|208 `testExactContextAllowed`|完全一致・正しいPIDを許可。常時拒否のミューテーションを検出。|FocusPolicyのみ。|
|215 `testAtMostOnceAfterSuccessOrUnknownOutcome`|commit可→同permit不可・無効。操作結果は入力せず、単一permitの消費を検査。|AXMenuStore.execute・AXAppWorker.pressWindowButton等。実際のAX応答は隔離側。|
|221 `testCancelledOperationCannotCommit`|取消後のcommit不可。失効とは独立。|同経路。取消と送信の同時実行は未検査。|
|226 `testExpiredOperationCannotCommit`|有効期限を過ぎたcommit不可。|同経路。期限ちょうどは未検査。|
|230 `testConcurrentDoubleClickHasOnlyOneCommit`|共有permitを100並列で取得して1成功。P01の直列と補完。|同経路。実ダブルクリックが何枚のpermitを生成するかは検査外。|
|242 `testSingleClickDragBeginsImmediately`|1クリックでbegin/move/endを順に返す。|HeaderView/DragSurface。AppKitの実配送は別。|
|249 `testStationaryDoubleClickRunsOnlyOnMouseUp`|2回目downと2.9ptは空、upで1回doubleClick。|同経路。距離閾値の直下。|
|256 `testDragOnSecondClickWinsOverDoubleClick`|3ptでbegin+move、以後move、upでend。|同経路。前行とともに境界と排他を守る。|
|264 `testNewMouseDownResetsIncompleteGesture`|途中の2回目downを次の1回目が上書き、up後のmoveは空。|同経路。実画面の中断・新規イベントは別。|
|275 `testTransientFailureDoesNotMeanClosed`|nil一覧10回でも隠すだけで削除しない。|AXAppWorker.scanNow → PresenceTracker。IPCは別。|
|283 `testTwoConfirmedAbsencesRemoveWindow`|ゼロ件の成功一覧が連続2回で削除。|同経路。閾値回帰の対照。|
|288 `testReappearanceResetsCounter`|不在→復帰→不在で削除なし。|同経路。追加の不明一覧は別ファイル。|
|302 `testHeaderDirectlyBehindTargetAllowed`|対象の直後の自分の窓は許可。全拒否を検出。|AppController.render/WindowServer の別経路。実CG順序は別。|
|306 `testHeaderInFrontOfTargetRejected`|前後逆を拒否。帯が操作部の前に出る方向の回帰を検出。|同入口。実panelの再表示タイミングは別。|
|311 `testInterveningForeignWindowRejected`|外国窓がバーまたは背面補助帯と交差して間に入ると拒否。|同入口。上枠だけで判定する回帰を追加で検出。|
|318 `testForeignWindowInFrontOfBothIsCorrect`|対象・バーより前の外国窓は許可。|同入口。走査範囲の開始位置の回帰を検出。|
|322 `testNonIntersectingIntermediateWindowAllowed`|間の外国窓が非交差なら許可。|同入口。厳し過ぎる前後判定を検出。|
|326 `testOwnWindowBetweenAllowed`|同PIDの別バーは間にあっても許可。|同入口。前行とは所有者軸が異なる。|
|331 `testMissingIDsRejected`|ターゲットのみ・バーのみの両入力を拒否。|同入口。ID重複やスナップショット生成は別。|

### その他の Core（9件）

|ファイルの行・テスト名|アサーションと削除で失う点|実入口・限界|
|---|---|---|
|GestureRegressionTests.swift:5 `testThirdClickIsARegularDragAfterOneDoubleClick`|1→2→3回の連続で、3回目は通常ドラッグ。最初2回は既存ジェスチャーの重複を含むが3回目の回帰を検出。|HeaderView/DragSurface の状態機械。OSのclickCount付与は別。|
|GestureRegressionTests.swift:19 `testMenuBarPointerUsesItsPhysicalScreensVisibleTop`|物理画面内のメニューバー位置を可視上端と30ptからy55へ補正し、x保持。|DragCoordinator.move → Geometry.dragPoint。実座標変換は別。|
|GestureRegressionTests.swift:27 `testNegativeCoordinateScreenUsesCorrespondingVisibleFrame`|左上の別画面を選びy=-245、xを維持。主画面固定を検出。|同入口。番号と画面リストの一致はmacOSとの差が残る。|
|GestureRegressionTests.swift:38 `testPointerOutsideAllScreensDoesNotFallbackOrClamp`|どの画面外でも要求座標のまま。既定画面への誤移動を検出。|同入口。マウス・画面読取りは別。|
|MaximizeHistoryTests.swift:7 `constrainedMaximizeStillRestoresOriginalFrame`|実受理枠で一致・元枠へ復元、水平移動後は通常復元不可。|AppController.toggleMaximize系。受理枠の取得は隔離AX/Controller側。|
|MaximizeHistoryTests.swift:15 `verticalRestorePreservesLaterHorizontalChanges`|x・幅を後から変更しても一致し保持、yが変化すれば不一致。|縦最大化経路。横変更ありの実機受入は別。|
|MaximizeHistoryTests.swift:25 `pureFullAndVerticalRestorationFramesCompose`|2つの復元関数を連結。上の2件と重複する基礎式だが相互の合成を確認する。|2辞書を通らない。Controller placementCasesが本番の履歴分離を担うため統合候補。|
|PresenceRefreshTests.swift:12 `partialRefreshRemovesOnlyConfirmedAbsentWindow`|両方を一旦隠し、2回目に一覧にない方だけ削除。更新復帰で可視に戻る。|AXAppWorker.scanNow。listed/refreshedの組立は隔離AX側。|
|PresenceRefreshTests.swift:30 `unknownListDoesNotCountAsAbsence`|初回不在後にnil3回でも非削除、復帰後はカウントがリセット。|nilが連続不在の間に来ても前回の1回を保持するかは読めない。後述。|

## SwiftPM AppKit（8件）

|ファイルの行・テスト名|アサーションと削除で失う点|実入口・限界|
|---|---|---|
|HeaderViewTests.swift:39 `configuredHeightsProduceRealButtonAndDragHitAreas`|5高さ、右端3ボタン40pt、タイトルと閉じるの実hitTest。Coreの幾何テストにないビューの結線。|実HeaderView／未表示NSWindow。順序でsubviewを参照、実表示・物理クリックは別。|
|HeaderViewTests.swift:60 `overflowDeliversEveryHiddenHeadingOnceAndVisibleHeadingSeparately`|420ptで可視3、overflowと単独ボタンの順序・集合・件数が一致。項目の欠落/重複を検出。|実HeaderViewのperformClick→onMenuまで。3という件数は実フォント依存。App見出し、実popup、AXは別。|
|HeaderViewTests.swift:82 `threeControlsInvokeOnlyTheirOwnCallbacks`|3つの画像ボタンのperformClickが順に1回ずつ固有callbackへ。|HeaderViewのイベント結線。Controller・AXの最小化／最大化／閉じるは別。|
|HeaderViewTests.swift:94 `directTitleSurfaceEventsIncludingHiddenMouseUpStaySeparated`|中央/上端5ptで通常・縦最大化。通常dragと3ptで始まる2回目dragはbegin/move/end。hidden後の直接upでも処理。|実NSViewへの直接配送。開始座標は件数のみで、隔離Gestureが値を検査。OS配送は別。|
|HeaderViewTests.swift:136 `focusedFillAndBaseColorsReachRealButtonTints`|focus・背景変更・背景解除と閉じるhoverのtint。アプリ名文字色の白も検査。|実HeaderViewのプロパティ。各状態のコントラスト・描画像素・物理hoverは別。|
|TrackingTests.swift:7 `duplicateIDsKeepFirstDescriptionAndNewSnapshotDoesNotMutateOld`|ID重複時の辞書は先頭、並びは双方保持。新旧の所有者・枠・時刻を検査。|実ServerSnapshot、CG読取りは別。値型の保持と重複の選択は一緒に検査している。|
|TrackingTests.swift:47 `firstSampleDoesNotWaitForTimerAndRepeatedStartDoesNotResample`|初回は即時にwindowIDs呼出し、重複startは追加呼出しなし。|実FrameTrackerを直接開始。空IDなのでCG読取り・onFramesは実行されず、隔離Controller trackerCasesが同じ時系列を非空IDで通す。|
|TrackingTests.swift:59 `stoppedTrackerCanRestartWithAFreshTargetSelection`|停止→再開で選択クロージャの総呼出2回、重複stopも停止状態。|空IDなので新しい対象選択結果は観測せず。隔離テストの代替条件は後述。|

## 隔離回帰

macOS の通常検証から実行する5群。以下の AX／Controller はアサーションを数え、Menu は6関数、Gesture／Shell は各2条件を数える。ヘルパーをテスト関数に足していない。過去の最大件数は `docs/VALIDATION.md:13` に AX 108、Controller 82 と記録されている。

### Tests/Regression/AccessibilityTests.swift（8グループ）

`scripts/run-regression-tests.py:32-42,190-197` が現行 AXAppWorker・AXMenuStore・RuntimeModels を使い、直接の AX action と observer 登録を置換する。Core は本番モジュール。テストは worker のGCDキューと実際の完了配送を使う。

|行・エントリー|アサーション・価値|境界・不足|
|---|---|---|
|123 `focusCases`|同じ窓の正常対照、別PID・別IDのfocus・最小化・全画面・modal・sheet・role/subroleの各拒否と副作用ゼロ。同IDでAX参照だけ違う場合、processInstance／incarnation違いも拒否。|実validateFocus／exactRecord。本番フロント判定のAX無回答対例・真のAXエラー、実AX参照再利用は検査しない。|
|165 `actionCases`|閉じる応答が success／cannotComplete／failure の各場合で、同permitの2回目を拒否し、送信は1回。enabled読取中に取消すと0回。|実pressWindowButton。イベントが別permitを発行する時系列、最小化属性の独立した参照と各属性異常は未検査。|
|185 `cancellationCases`|focus／move／reserveそれぞれでpermit取消とworker停止を最後の属性読取り中に注入、失敗かつwriteゼロ。正常対照はraiseまたは位置1回。|実focus／move／reserve。focus正常はraiseの存在だけをassertし、それとAXMain等の送信順・正確な書込み先は未検査。reserveの第1段階後の取消は別。|
|237 `quickMoveFrontmostCases`|focused windowが同じでも前面PIDが違えば簡易moveを拒否し0件、同PIDなら位置1回。PID読取中の許可取り消しも0件。|実move(thorough:false)／validateDragTarget。1回の簡易判定で、実DragCoordinatorが切替える周期や文脈交替は別。|
|257 `placementCases`|拡大position→size、縮小size→position、どちらも2回対象CG IDを照合。補正枠を返して再送しない。異PIDは1段階後に止める。|実reserve／awaitPlacement。偽AX/CGの枠は同じ変数なので、正しいPIDだがCG枠が遅れて変化する履歴は検査しない。|
|304 `mainRunLoopCase`|eventTrackingモードで直接対照と実MainRunLoop.performの完了を受け、受信モード値一致。|実CFRunLoop。ネイティブNSMenuを表示して同時にAX結果を受ける検証は別。|
|320 `scanCases`|新規→属性失敗→一覧失敗→不在2回→同ID再出現を通し、保持・非表示・削除と新incarnation。|実scanNow。一覧中に複数窓が混在するケースはCoreでのみ検査。確定不在を挟んだAX一覧失敗、既存の同IDの参照差替え、observer登録は未検査。|
|379 `menuCases`|生成中の文書変更でsessionを保存せず送信0回。実行前の窓／文書／入力要素／選択範囲／root／path参照／role／title／enabledの各変化で0回。3応答ともsessionの再送なし。|実prepareMenu／execute、単純なFile→Saveツリー。二度目のwitness直前の変化、最終読取り中取消、action消失、予算上限、階層の境界と見出し更新は未検査。|

`AccessibilityFixture.swift:6-12,30-97,99-202` はAXBudget、AXUtilities、WindowServerを代替する。AXUIElementCreateApplicationは参照だけを作り、すべての読み書きはメモリー内。`set` は属性名だけ、位置・サイズの書込みは種類のみを記録し単一の枠を更新する。close/minimizeはfixture上で同じボタン参照（`AccessibilityTests.swift:42-43`）。IPCの実エラー分類、個別対象への送信、権限、実AXSheets探索、古いOSのABI、CGとの非同期反映の証拠にはならない。

### Tests/Regression/ControllerTests.swift.in（6グループ）

`scripts/run-regression-tests.py:117-154,198-203` が実Controllerから対象関数・storage・結線を抽出し、実FrameTracker、WorkerState、ServerSnapshotと組み合わせる。NSEvent・NSWorkspace・アプリ生成・panel・worker・描画・メタデータ収集を置換する。テンプレートの `FixtureController.retire` はworkers削除だけ、`render` は回数の記録だけ（`ControllerTests.swift.in:176,230`）。

|行・エントリー|アサーション・価値|境界・不足|
|---|---|---|
|287 `trackerCases`|非空IDの即時読取→follow→移動、メニュー取消、同枠抑止、重複start、common mode timer発火・停止・別対象で再開。異PIDで同枠／異枠、混在、空結果、無関係menuを検査。実drag結線は論理AX枠よりCG枠を使う。|実FrameTracker＋抽出follow。flushとdescribeの順序は回数だけでは決まらない。実CG／描画／指入力配送は別。SwiftPMの2件をほぼ包含。|
|367 `monitorCases`|マウスボタン9種類だけをlocal/globalに登録、localは元イベントを返し即時計測、globalが重複開始しない。suspend後登録解除・旧handlerで停止維持・新handlerで再開。|実observeMouseInteraction／suspendとfake登録。再開後に旧handlerを再配送する毎世代の保証やOS通知は検査しない。|
|396 `placementCases`|縦→通常→通常復元→縦復元、2窓の枠／履歴分離。補正枠から復元し、reserveOnBar／reserveFocusedの1枚だけを変更。|実Controllerの履歴・対象選択。workerは枠を同期上書き。失敗・期限切れ後の履歴と実AppKitの窓サイズは別。|
|454 `completionCases`|旧focus完了は新permitと対象を残して配置要求なし、後続は対象1件。旧reserve完了でcallbackなし、新要求のみ1回完了。|実repositionの世代照合。異常応答を同時投入せず、fixtureが副作用を即適用するため旧write抑止は保証しない。|
|490 `scanAndTransitionCases`|旧worker／異processInstanceの結果は破棄。現workerの失敗はsnapshot保持とfailed設定およびrender。transitionはバーを隠しmenu/dragを取消し無関係permitを維持。|実scan／transitionと疑似render。現在のworker・正しいinstanceの成功を渡さず、値の差替えと失敗状態からの回復は未検査。|
|536 `pendingFocusContextCases`|別activateと遅延失敗、reposition、空間確保／通常・縦最大化のno-op、close、同PID/異PID前面通知、Space切替におけるpermitの取消／維持。旧完了で新statusを上書きしない。意図したclose/minimizeは独立。|実activate・通知・各操作の呼出しまで。実removePanel／retire、起動時の全callback結線、実通知配送は対象外。|

### Tests/Regression/MenuTests.swift（6関数）

`scripts/run-regression-tests.py:214-220` は現行 `MenuCoordinator` 全文をコンパイルし、AppKitのNSMenu/NSMenuItemとアプリ・ワークスペース名をテスト専用型へ置換する。fakeのpopupは同期クロージャで、選択時は本番と同じtarget/actionを呼ぶ。AXAppWorker／パネル／座標変換はfake（テスト側:8-118）。本番のNSMenu配置、矢印・Return・Esc、パネルがアプリをアクティブにしないこと、AXの送信と保存結果は実機側。

|行・テスト名|アサーションと削除で失う点|本番入口との距離・不足|
|---|---|---|
|124 `testSelectionExecutesAfterPopupDismissal`|focus→prepare各1回、popup中は選択後も0件、閉じた後に正確なsession/commandで1回、成功完了でtarget解放。|実MenuCoordinator.request。native追跡ループの実動作はfixture。|
|145 `testDismissalAndContextChangesDiscard`|未選択取消、popup前の対象無効・前面不明・パネル移動、popup後の対象無効・前面不明で送信ゼロ、sessionを一つ破棄。前段条件を一時的に変えて誤ったpopupが通れば選択まで進む。|実リクエストの前後ガード。異PIDの具体値と座標許容差の境界、popup中の移動の扱いは未検査。|
|172 `testOldFocusAndPreparationCannotCorruptSuccessor`|旧focusでprepareなし、旧prepare成功は自身のsessionだけ破棄し新targetを残す。|実リクエスト世代。古い失敗結果や解放済みpanelは未検査。|
|188 `testPopupStartsNewRequestWithoutClearingIt`|popup中に別対象を要求しても旧sessionのみ破棄、新focus／permitが残りprepareへ。|同入口。実追跡ループの再入はfixtureが起こす。|
|203 `testOldExecuteCompletionDoesNotCancelSuccessor`|実行済み旧要求の完了が新targetとprepareを妨げない。|同入口。statusは本番でもrequestID照合より前に通知（MenuCoordinator.swift:88-92）。既存方針は VALIDATION.md:62。表示上の優先順位は未規定。|
|219 `testMenuSafetyAndNestedCommand`|自動有効化無効、無効項目と案内はactionなし、親・子・区切り・mixed/on状態・表示用shortcut、選択は子command1回だけ。|実makeMenu・target/action、入力済みMenuEntryから。AXツリーがそのentryを組み立てる処理は未検査。|

### Gesture と Shell（各2条件）

|ファイルの行・入口／条件|アサーションと削除で失う点|本番入口との距離・不足|
|---|---|---|
|GestureTests.swift:9 `GestureTests.main`／HeaderView本体|2回目クリックのdown位置(-300,1500)が、移動時の(-280,1470)へすり替わらない。begin→move→endのみ、hiddenの直接upも配送される。|実HeaderViewをコンパイルしマウスのグローバル座標をfixtureへ置換。|
|GestureTests.swift:9 `GestureTests.main`／DragSurface|同じ検査を別のサブビューで実施。片方だけ実装を戻すと検出できる。|pointer入力2か所の置換数をrunner:207-209が確認。OSのイベント送信と実DragCoordinatorは対象外。|
|scripts/run-regression-tests.py:60 `shell_regression`／pluginなし|空白入りパスと標準 `/bin/bash` でbuild×2→Swift検索→test→回帰runnerが完全一致。空配列とset -uの過去回帰を検出。|実verify.sh・check-source.py。unameをDarwinに固定し、xcrunはargv記録、回帰runnerはrecursionを遮断。|
|scripts/run-regression-tests.py:60 `shell_regression`／pluginあり|同順序に加え、空白入りディレクトリを `-Xswiftc -plugin-path -Xswiftc <単一パス>` で渡す。|対照なしでは引数分割や分岐消失を見逃す。xcrun失敗時遮断・Linux分岐・実Swiftの発見は未検査。|

### テスト専用実装と見落としやすい入口

- `Package.swift:18-21` のAppKitテストは実製品モジュールをimportする。`Tests/Regression/ControllerTests.swift.in` はテンプレートで、SwiftPMのテスト数に現れない。同様にメニュー、ジェスチャー、AXの `@main` とrunner内のshell検査にも `@Test` はない。通常のmacOS入口とCIはいずれも verify.sh を経由する（`.github/workflows/macos.yml:3-15`）。
- Controller抽出器（runner:17-29,117-154）はSwiftの構文木を解釈せず、文字列マーカーと中括弧の個数で切り出す。宣言の欠落／複数出現は拒否するが、同名の結線が実起動時に無条件で成立するかは検査しない。並行実行でソースが変わればハッシュは読み取り時点に依存する。テスト専用側や `check-source.py` の内容自体は同じsource-hashes台帳の対象外。
- runner:221-228 はバイナリ終了0と非ゼロ・一致のRESULTを要求。AccessibilityとControllerの `check` は加算するが比較対象の固定期待件数は持たない。Menu／Gestureは個別または各条件を実行するがサマリー上限の件数は固定値。実行呼出しの漏れを定数だけで検出することはできない。
- Lab（`Sources/TransomLab/main.swift:12,41,65,83`）は同名窓、保存イベント、シートの手動受入用プログラム。SwiftPM登録は製品でありテストではない。 `scripts/check-source.py`、`bash -n`、app bundle/署名検証も手続きの検査で、下記受入やSwiftのassert数へ加算しない。

## 回帰がすり抜ける条件と検証案

以下の反例はソースから導いた検出漏れ。テスト実行や実機再現はこの調査の担当外。

1. **配置の段階間待機が消えても即時応答で隠れる。** `AXAppWorker.swift:329-352,371-383` の `reserve/awaitPlacement` は、AXの読戻しとCGの実枠が異なる間だけ後続writeを待つ。`AccessibilityFixture.swift:159-173,194-202` は両方が同じ `frameValue` を読む。`AccessibilityTests.swift:257-301` の異PIDの場合は拒否するが、PIDが正しく実枠だけ古い事例はない。仮に固定のdescribeを1回行った後、座標一致条件を常時真にしても現行の正常テストの読取り・書込み回数は変わらない。AXとCG枠のfixtureを別にし、同PIDの旧枠を1回以上返してから実枠へ切替える。古い間はwrite1、反映後はwrite2、待機中取消ではwrite1かつ失敗完了1を記録する。
2. **対象へフォーカスが移ることと最小化・閉じるの送信先を試験が区別しない。** `AXAppWorker.swift:201-234,284-304` の `focus/pressWindowButton` に対し、`AccessibilityTests.swift:42-50,165-182,220-226` は最初から対象がfocused、ボタン2種を同一参照に設定する。あるAXMain setterを削除してもraise存在の対照は通り、間違ったボタン参照でもactionの総数が同じなら見落とす。`AccessibilityFixture.swift:84-86,156-169` で対象参照・属性・順序を構造化して記録し、フォーカスが別窓から移るfixture、close/minimizeが別参照の2窓のfixtureを使う。先にセットされた属性／参照、対象のaction1回、他窓と他ボタン0回を検査する。保存ダイアログ・実際のIPCはLabで検証する。
3. **Controllerの正しい走査結果を反映する回帰が漏れる。** `AppController.swift:274-291` の `scan(pid:)` と `ControllerTests.swift.in:490-519` を照合。試験は旧worker、異instance、現在の失敗だけを渡す。正しいinstanceで `state.snapshots/hidden` の代入や `failed = false` を消してもこの関数の現行アサーションは検出しない。失敗の後に同じworkerへ別snapshot・hiddenを含む正常完了を送り、新値、failed解除、render1回、`valid`による古い対象の拒否を確認する。
4. **メニュー表示組立と元のAX階層・再照合の深い分岐に間隔がある。** `AXMenuStore.swift:74-91,99-129,144-217` の `prepareMenu/execute/readChildren` に対し、AX試験はFile直下1項目、UI試験は準備済みMenuEntryを渡す。AX階層の件数上限や階層上限の判定を一つ外す、見出し誤差でキャッシュを無効化しない、または再照合直前に状態が変わるといった回帰は、既存の単純入力を通る。有限fixtureで正しい多段と階層／500件境界のそれぞれ前後、同名の別参照、初回witness後・最後のwitness前の文書／選択変更、最後の属性読取り中のpermit取消を独立検査する。打切り通知、コマンドへの紐付け・押下数・古い見出しの破棄を観測する。元のAppのメニュー再生成はLabまたは許可した実機アプリで別途確認する。
5. **本番の描画とドラッグ送信コーディネーターが未結合。** `AppController.swift:387,473-504` の `render/makePanel` はController fixtureのrender回数に置き換わり、`DragCoordinator.swift:42-90` の `begin/moved/ended/pump` はfakeになる。親バーが現れる入口で空間不足やsheetを無視する、またはpumpが処理中に複数moveを発行する変更は、Coreの幾何・HeaderView callback・worker単体だけでは捕まらない。実render相当の経路で表示／非表示、パネル位置変化、AX writeなしを観測する。実DragCoordinatorへ遅延完了を送り、最新座標1件だけを送ること、旧完了の無効化とend後の処理を観測する。物理操作は P0-03/11・P1-01/02/03 をLabで確認する。
6. **正確な前面PIDの入手経路に無回答と通信失敗の対照がない。** `AXAppWorker.swift:169-183` の `frontmostPID/validateFocus` は `AX.focusedPID()` がnilのときだけNSWorkspaceへフォールバック。`AccessibilityFixture.swift:133-136` はエラーを投げず、既存のfocusCasesは正常と異PIDのみ。AXエラーをnilへ変換する変更や、nil代替を削除する変更は現行fixtureで検出しない。通常の照合ロジックを使い、AX値なし＋Workspace一致、AX異PID＋Workspace一致、AX読取失敗＋Workspace一致を並べ、許可／拒否とAX write数を確認する。
7. **不明な一覧を挟む不在カウントが確認されない。** `OperationPermit.swift:48-65` の `PresenceTracker.reconcile` は不明一覧でカウンターを維持する。`PresenceRefreshTests.swift:30-42` は不明一覧の後に明示復帰するため、仮にnilでカウンターを誤クリアしても通る。仕様をカウント維持とする場合は、不在→不明→不在で2回目だけ除去される対照を加える。毎回nilの既存ケースと、復帰でリセットする別ケースは意味が異なる。
8. **Layer・順序・再表示経路の安全判定を合成データだけで保証できない。** `WindowServer.swift:69-95,114-125` の `read/order` はCG一覧や公開・非公開の順序結果を使う。`TransomCoreTests.swift:302-335` は並びを入力し、`TrackingTests.swift:7-42` は生成済みの値を入力する。実マシンで一覧にバーが見えない、別窓が帯の前に割り込む、といった変化はこの組合せでは識別できない。P0-03/P0-05をLabと別アプリで行い、表示時のCG順序と対象の操作部へのクリック到達、異常時にパネルが隠れることを確認する。
9. **マウス監視の実行順をテスト名ほど強く検査しない。** `FrameTracker.swift:41-47` の `sample` について、`ControllerTests.swift.in:294-296` は `flushCount > 0` とIDを別々にassertする。flushをdescribeの直後へ移動した変更でも回数が一致する。fixtureにflush/describeの単一時系列を記録して、最初の対象ID読取りの前にflushがあることを断言する。タイマと旧handlerの検査は現状を維持する。
10. **TRメニューの設定保存と起動時の復元を自動検証していない。** `AppController.swift:86-106,243-260,793-843,938-1006` は既定値、バーの外観、除外、ログイン登録を結ぶ。`HeaderViewTests.swift:39,136` は直接ビューへappearanceを渡すため、設定の保存キー変更や除外から戻した後にバーが再作成されない回帰を区別できない。隔離した設定領域でTRの変更から読み戻しまでを行い、再起動後の高さ・外観、対象アプリだけの非表示と除外解除後の復帰を確認する。ログイン項目はユーザー設定へ書かない差し替えで表示状態を検査できる。

### 重複で整理できる範囲

- TrackingTests.swift:47,59 は実モジュールのFrameTrackerを低コストで読み込むが、同じライフサイクルを Controller trackerCases が非空IDと実Timerで通す。削除すると SwiftPM単独での即時・再開の信号および重複 `stop()` の明示検査を失う。整理するなら後者に重複stopを移し、通常verify入口の接続を維持する。
- MaximizeHistoryTests.swift:25 は純粋関数の合成、Controller placementCases は実2辞書での復元。最小の検出経路を残す構成では合成試験の移管候補。SwiftPM/Linuxだけで複合復元を見る手段は残したい場合は維持する。rect計算の2件はそれぞれ補正枠／横変更を守る。
- Core Layout群、実AppKitビュー、メニューコーディネーター、実AX read/writeは独立した境界を通る。幅・順序などの意味が似ていても、途中の結線が壊れる反例を個別で拾う。Geometryの値型入力不変assertionのみの削除では、AX副作用を検査する範囲は変わらない。

## 手動受入との対応（ACCEPTANCE.md の29項目）

過去の個別判定は [ACCEPTANCE.md](../../ACCEPTANCE.md) と日付別の [VALIDATION.md](../../VALIDATION.md) に保存されている。以下は照合先と取得する観察値。今回の結果として判定は更新していない。

|行・項目|通常入口と必要な観測|自動試験との関係・残る点|
|---|---|---|
|11 P0-01|Macのverify.shで両製品、SwiftPM、全隔離回帰を確認。|元の34件表記は初回の値。後続の日付付き記録は61件・5群。|
|12 P0-02|束を起動しTRとAX許可取得後の走査、実バー出現を確認。|ビルド・実装分岐の試験だけではTCCとプロセス起動を確認できない。|
|13 P0-03|余白のある窓でバー下端の一致・元操作部へのクリック・CG上の背面順。|Geometry／OrderingPolicyは合成データ。実描画・パネルの帯まで確認する価値がある。|
|14 P0-04|同名Lab A/Bで各窓IDの独立した2バーと個別操作。|Token/FocusPolicyの拒否に加えてOS上のID取得と結線を通る。|
|15 P0-05|別アプリを重ねたCG順序と前面窓への実クリック。|Coreの中間窓拒否は合成データ。AppKitによる前後順と入力を別途確かめる。|
|16 P0-06|Aの「コピー」後にクリップボードとAの選択状態を比較。|AX witness／executeは疑似応答。実クリップボードと選択復元が独自の観測。|
|17 P0-07|Bで編集後、Aのバーから保存。events.logのwindow=A、A.txtを照合。|同名窓の誤配送を実ファイルとログで検出。|
|18 P0-08|逆方向でwindow=B、B.txtを照合。|P0-07と安全性は共通だが最初の窓への固定という反例を拾う。|
|19 P0-09|表示中に別窓／別アプリへ切替え、取消・実送信ゼロを観測。|MenuのfakeとAX側を別々に検査。実フォーカス通知・NSMenu配送が残る。|
|20 P0-10|表示中に閉じる／タイトルを変え、残存・誤送信を観測。|過去に閉じるを実施しタイトル変更は未実施。RunLoopの独立試験は補助。|
|21 P0-11|LabのNSAlertシート中の親バー非表示、拒否、閉じた後の復帰。|fakeのhasSheetはbool。実属性と子要素の探索、表示結線は受入固有。|
|22 P0-12|LabのAX応答を止め、他窓の応答維持、復帰、結果不明時の再送なし。|過去の記録は他窓の継続／復帰。実通信停止中の押下結果・送信回数は記載範囲を確認する。|
|30 P1-01|本来のタイトルバーの高速移動とリサイズでずれ・残骸を観測。|trackerCasesは入力枠差替えとTimer。実追従遅延の測定はこの項目固有。|
|31 P1-02|外付けバーの本文相当領域をドラッグし移動とメニュー非発火を確認。|HeaderViewとmoveの試験の間に実DragCoordinatorと物理マウスが入る。|
|32 P1-03|上端に置きバーなし、元のタイトルバー・ボタン利用可。|Coreのnilに加えて、hideと重複パネルなしを実観測する。|
|33 P1-04|TRの空間確保から選択1枚だけ移動、必要なら縮小、他窓不変。|Controller fixtureは両入口で宛先を検査。過去の実機記録は縮小不要のケース。|
|34 P1-05|最小化、復元、非表示、終了・再起動で各バーの消失／再表示。|partial scanとold worker検査は一部。実通知とパネル寿命が残る。|
|35 P1-06|ネイティブ全画面でバーなし、解除で復帰。|AX validateFocusの全画面拒否だけでは表示は判定できない。|
|36 P1-07|左右・上下・負座標・異倍率のディスプレイで座標と見た目を確認。|Coreの負座標／flip／dragPointは実ディスプレイと別。項目自体は未実行と記録。|
|37 P1-08|別Spaceへ移動・切替え、バー残存ゼロと復帰を確認。|transition fixtureは通知／OS投影を置換。アニメーション中の一体化は元の受入記録でも未保証。|
|38 P1-09|Mission ControlとStage Managerの誤表示・クリック妨害を観測。|小さいCG枠のフィルタと実縮小表示を結ぶ。Mission Control中のバークリックは過去の記録で未確認。|
|39 P1-10|Escで取消、矢印+Returnで元アプリの保存1件。|FixtureMenu.selectは実キーボードとNSMenu追跡ループを通らない。|
|40 P1-11|階層の展開、無効項目、動的生成、制限時の警告と送信先を確認。|Menuは合成entry、AXは単純ツリー。既存の実機記録でChromeの動的ブックマークに制約。|
|41 P1-12|速い二重クリック／連続実行時の実イベントと要求数。|記録の見出し連続クリックは保存0件。同一permitの100並列や疑似応答不明とは別の観測。|
|42 P1-13|停止、終了、TCC取消、ロック、復帰まで表示と保留操作を追う。|Controller suspendと旧完了テストは一部。実権限・セッション遷移を通す価値がある。|
|43 P1-14|窓数別のCPU、RSS、追従遅延、取りこぼし・正しい対象を測る。|自動回帰は負荷測定を含まない。過去の測定環境に結果の範囲が限られる。|
|44 P1-15|アプリ別の表示、フォーカス、メニュー展開、実コマンドの差を記録。|過去はCotEditor未導入、TransomLab以外でAXPress未実施の記録。テスト用アプリ／OSで差を確認する。|
|45 P1-16|最小化／通常最大化と復元／閉じるを対象1枚で操作し他窓を照合。|ビュー、AX worker、Controllerの個別検査を結合。未保存文書の確認ダイアログとサイズ制約は受入の未確認欄。|
|46 P1-17|上端5ptとその他を打ち分け、横軸と縦／通常履歴が独立することを確認。|AppKit直送・純粋history・Controller fixtureを連結する。過去の実機で横変更後の縦復元、第三者アプリ、複数画面は未確認。|

## 記録上のずれ

- `README.md:98` は「latest recorded local verification」を2026-10-23としているが、`docs/VALIDATION.md:3-16` に2026-10-26の隔離再検証がある。環境・隔離の違いを日付付きで併記すれば、61件が同じでもAX／Controllerの検査が追加されたことを確認できる。今回、既存のREADMEと台帳は作業範囲に含めていない。
- `docs/ACCEPTANCE.md:5,11` はZIP作成時の未実行表示と初回の34件を残しており、同じページに後日の個別結果もある。初回表示に日付を添えるか、現在の運用手順と履歴を分け、29項目は従来どおり個別の試験日を維持する。

## 照合結果

SwiftPMのCore 53件とAppKit 8件を、宣言名・ファイル名・行番号で照合し、61件の記載漏れと重複がないことを確認した。隔離回帰は `@main` の呼出しからAX 8グループ、Controller 6グループ、Menu 6関数、Gesture 2条件を照合した。runnerのShell 2条件と受入番号29項目も確認した。コードおよび各種テストの実行は親担当。
