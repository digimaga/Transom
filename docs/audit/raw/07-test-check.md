# テスト指摘10論点の独立照合

2026-12-12。基準は main の `19141e54561887a4a2d8f3b90e9235889aed29cc`。README、HANDOFF、REVIEW、VALIDATION、ACCEPTANCEを先に参照した。照合対象は [01-tests.md](01-tests.md#回帰がすり抜ける条件と検証案) の10件。以下の仮変更は、現行の入力とアサーションが区別できるかの静的な反例である。親担当の `verify.sh` 実測はSwiftPM 61件／13 suite、隔離回帰はAX 108/108、Controller 82/82、Menu 6/6、Gesture 2/2、Shell 2/2。AXとControllerは実行されたアサーション、Menuは関数、GestureとShellは条件を数える。この照合ではテスト、実機操作、外部操作を実行していない。

## 1. 配置途中の待機（T-03）

- `AccessibilityTests.swift:257-301 placementCases` は拡大の `["position","size"]`、縮小の逆順、各段のID、拡大時のflush 2回、アプリ補正の返却値、異PIDなら1回のwriteで失敗を確認する。
- `AccessibilityFixture.swift:159-173,194-201` はAX読戻しとCG describeに同じ `frameValue` を返す。`AXAppWorker.swift:307-383 reserve/awaitPlacement` のCG取得を削ると回数で失敗する。所有PID確認を削ると異PID対照で失敗する。一方、取得とPIDガードを維持して枠の一致だけを常時許可にすると、現行の入力では待機を通らず同じ結果になる。
- 確定した欠落は、同PIDでCGだけが旧枠を返す時系列。第一段で旧枠を読んだ時点のwrite数1、CG反映後2、待機中の取消で1のまま失敗完了1回を区別する。各段の旧枠は許容差（第一段0.5pt、第二段2pt）を超える値にする。第二段のCG遅延中は成功完了ゼロも測る。競合の操作世代や部分適用の通知はB-01／B-07が扱う。

## 2. 対象窓への前面化と二種のボタン宛先（T-01）

- `AccessibilityTests.swift:23-50,67-75,165-182,220-226` は単一窓が最初からfocused、close/minimizeは同じ参照、押下ヘルパーはclose固定。正常focusのassertは成功と `action:777:AXRaise`。ボタンは応答別の成功／失敗、同permit拒否、最後のenabled読取りで取り消した時の0回を観測する。
- `AXAppWorker.swift:201-236 focus` が送るAXFrontmost／AXMain／AXFocusedWindowの一部を落としても、`AccessibilityFixture.swift:156-158` のsetは属性名を記録するだけで、元から合うfocused参照を変えない。raiseの全削除は現行assertが検出する。`284-304 pressWindowButton` で常にclose属性を読む仮変更はヘルパーでも入力がcloseしかないため識別不能。さらに属性を入れ替えても参照は同じで、`AccessibilityFixture.swift:84-86` はwindowIDのない別ノードをすべて `node` と記録する。
- 既存の `validateFocus` は異PID・異窓・同ID異参照・別世代を拒否済み（同テスト:123-162）。ボタン経路には背景窓への明示操作があるため、メニューと同じ前面条件を追加する根拠にはしない。兄弟窓からの状態遷移、AXMainのみ書込可の対照、両窓の異なるボタン4参照、各送信先の件数が補強対象。

## 3. 正常な走査への復帰（T-05）

- `ControllerTests.swift.in:490-519 scanAndTransitionCases` は旧workerの成功、現workerの異instance成功、現workerの失敗をこの順に配送する。有効なinstanceから成功を返さず、`AppController.swift:274-292 scan` の `snapshots/hidden` 代入や `failed = false` を削っても現在のassertには到達しない。ガード自体を外すと応答を無視する既存assertが落ちる。後続の `transition` は現workerの正常走査の代替にならない。
- `AccessibilityTests.swift:320-361 scanCases` は初回成功、属性取得失敗で保持・非表示、一覧失敗で保持、連続不在で削除、新参照で世代更新を見ている。`AXAppWorker.swift:74-151 scanNow` の試験で、Controllerへの適用は別の境界。正常復帰に新しい有効対象と非表示対象の両方を入れ、旧対象の失効、成功後の `failed/scanning` 解除、render 1回を確認する。

## 4. 多段メニュー・上限・最終再照合（T-02）

- `AccessibilityTests.swift:364-447 menuCases` はFile直下のSave一つ。準備中の文書変更、準備後に変えたfocused窓・文書・選択範囲・根・経路参照等で拒否／0回、成功・不明・失敗の消費で1回を確認する。これらの事前変更は `AXMenuStore.swift:104` の最初の再照合で止まり得るため、:123の最後の再照合を外す反例を分離できない。実行中の葉属性を読むタイミングで文書／選択を変える対照、同タイミングでpermitを取り消す独立対照が必要。
- `MenuTests.swift:219-250 testMenuSafetyAndNestedCommand` は作成済みMenuEntryを渡し、サブメニューの表示と選択したUUID、無効項目の非結線を確認する。`AXMenuStore.swift:144-241` のAXMenuコンテナや深い経路、総数・深さ上限はこの試験の入力にない。実AX木の同名別参照、索引・見出し違い、正常多段、深度8/9の入口、件数の境界で通知、コマンド紐付け、送信先を確認する。
- 件数は葉だけでなくコンテナ等も消費する。:185-186で500に達したAXMenuItemも:208で子を読もうとすると:179で打切り、:209でentries追加前に止まる。有限の平坦な葉499／500／501で現状を識別し、「500コマンド保証」を期待に置く前に契約を決める。索引／タイトル不一致時は `invalidateHeadings` が値を消すのではなく読取時刻を0にする（`AXAppWorker.swift:23-25,85-86`）。読取りから15秒以内の次回走査で再読取りを確認する。2026-10-15の既存修正は `docs/REVIEW.md:78` に記録済みで、ここでは現行隔離試験の観測を扱う。動的リーフの製品側の修正はB-02、走査期限競合はB-05に対応する。

## 5. 描画の入口とドラッグ送信の接続（T-04）

- `scripts/run-regression-tests.py:117-154 controller_source` は `follow/valid` 等を抽出するが `render/makePanel` は対象外。`ControllerTests.swift.in:103-107,174-180` はDragCoordinatorの代役とrenderカウンター。:357-364は自ら `onMoved` を呼び、CG枠がAX論理枠に優先することを確認する。実 `DragCoordinator.swift:42-90` の `begin/moved/ended/pump` は通らない。`GestureTests.swift:31-38` は実HeaderViewのbegin座標とbegin/move/endを確認するが、送信を記録しない。
- `AppController.swift:387-470,473-500 render/makePanel` の空間不足・シートでのhideを描画側から外す、または `pump:73` のinFlightを省く仮変更は、この経路の観測に現れない。描画は正常／空間不足／シートでの表示・非表示、パネル位置、AX位置・サイズ書込ゼロを比較する。ドラッグは前面化完了前0回、move遅延中に複数入力しても1回、解放後に最新1回を送り終了、旧セッション完了が新状態へ通知しないことを実コーディネーターで観測する。

## 6. 前面PIDの無回答と通信失敗（T-01）

- `AXAppWorker.swift:169-193 frontmostPID/validateFocus` はAXのnilだけWorkspaceを参照し、異PID・throwをその場で区別する。`AXUtilities.swift:117-123` は属性に要素がない時とPID取得失敗もnilを返すため、ここでいう通信失敗は属性取得から伝播するthrow。`AccessibilityFixture.swift:133-136` は通常PIDか任意値を返すがthrowを注入する入口もWorkspaceの制御もない。
- `focusCases` と `quickMoveFrontmostCases` はAX一致・不一致を検査する。異PIDの経路を削るとこれらで失敗する。nil代替を削る、またはthrowをnilとして代替する仮変更はこの入力で区別できない。Workspace＝対象PIDを固定し、AX nil／異PID／throwで順に許可／拒否／拒否を確認する。読取り専用の照合は全件writeゼロ、簡易moveの同じ3条件は1／0／0を観測する。

## 7. 不明な一覧をはさんだ不在履歴（T-05）

- `OperationPermit.swift:48-65 PresenceTracker.reconcile` のnilは既知窓を非表示にして不在履歴を維持する。`PresenceRefreshTests.swift:30-42` は不在→不明3回→明示復帰→不在。最初の不明で不在扱いする誤りはremovedのassertで捕まるが、nilで履歴をクリアする誤りは明示復帰で同じ結果になる。
- AX経路の `scanNow:77-80` は一覧失敗をthrowし、reconcileにnilを渡さない。そのため、Coreの「不在→nil→不在」とAXの「不在→一覧失敗→不在」を別の入口で確認する。履歴を維持するなら最後で初めて除去、明示復帰なら次の不在は初回として非表示のみ。既存の連続nil・連続不在・明示復帰・部分成功を維持する。見出し期限の配分はB-05の問題。

## 8. CG読取りからパネルを見せるまでの安全判定（T-04）

- `WindowServer.swift:69-106,114-125 read/describe/order` はCG ID一覧、layer/alpha、相対順序と再照合を使う。現行orderはAppKitの公開 `order(.below, relativeTo:)` を呼ぶ。SwiftPMの `TransomCoreTests.swift:302-335` は並びの許否、`TrackingTests.swift:7-42` は渡したServerWindowの順・索引と旧値の保持を検査する。Controllerの `follow` は所有PIDや現枠を観測するが、実CGの取得・並べ直し・描画を結ばない。
- `AppController.swift:439-466` の `reveal/probe` と `HeaderPanel.swift:43-50` を含め、実際の順序確定前にバーが現れる反例を識別できるようにする。失敗の観測は `probe` の透明／入力領域非表示まで含める。`isVisible == false` だけではorderOutとprobeを区別できない。実機は受入P0-03/05/11、P1-01/02/03でCG前後順・実クリック到達・他窓への影響を別途見る。B-03/B-04/B-06は製品側のシート判定・再取得再照合・空間境界の修正を所有する。

## 9. flushと対象読取りの時間順（T-04）

- `FrameTracker.swift:41-47 sample` は空IDで読まず、flush→describe→配信。`ControllerTests.swift.in:294-296` は `describeCalls.last` と `flushCount > 0` を別々にassertし、同ファイル:153-159にイベントを通しで記録する仕組みがない。flushを全削除すると既存assertが落ちるが、describeの直後へ移すと双方の値は同じ。対象ID付きのイベント列で各sampleの順序を確認し、timer・再開・旧handlerの既存観測を維持する。

## 10. TR設定の書込みから起動時の読み戻しまで（T-06）

- `AppController.swift:82-103,243-260,793-852,937-1006` が既定値・読み戻し・外観の適用・除外・ログイン登録の各入口。さらに:767-789はアクセント色、:882-886は有効化の永続化。`HeaderViewTests.swift:39-56,136-158` は `setAppearance` に値を直接渡し、実AppKitの領域・色を観測する。値の読取り／書込みの片側だけキーを変えても、この入力は影響を受けない。Controller抽出一覧（`run-regression-tests.py:121-128`）にも設定の入口はない。
- 初期化、同じ環境への保存と新Controllerでの読戻し、設定変更後のパネル・ドラッグ高さ、除外が指定アプリだけに効くこと、解除後の次のアプリ走査で復帰することを観測する。専用のUserDefaults領域とSMAppServiceの代役を使い、実システムの登録を変えず未承認／エラー時の表示を区別する。外観の描画自体と空間の境界条件B-06は既存ビュー試験／製品側が担当する。

## 低価値・重複候補の削除で失う観測（T-07）

| 候補 | 削除の影響と対応 |
|---|---|
| `TrackingTests.swift:47-71 FrameTrackerTests` | `ControllerTests.swift.in:287-325` は同じ本番FrameTrackerの先頭実行・二重start・stop・再開を、非空ID／実タイマー／別パネルで検査する。ただしSwiftPM単独の実モジュール検査と明示的な2回目stopはここのみ。整理時は同等のassertを移してから削る。 `ServerSnapshotTests:7-42` の重複ID・旧値の保持は別契約。 |
| `MaximizeHistoryTests.swift:25-32 pureFullAndVerticalRestorationFramesCompose` | `ControllerTests.swift.in:396-422` は縦→通常→通常復元→縦復元とトークン別の履歴を検査する。削除でLinux／SwiftPM単独の純粋な合成検査を失う。:7-22のアプリ補正枠の比較・横変更を保った縦復元は同じ入力を使わず、保持する。 |
| `TransomCoreTests.swift:17-23 testNoSpaceMeansNoOverlayAndNoMutation` の20行 | `let window` の型は値型、呼出しもinoutを使わない。値を取り直すassertだけを除去してもAXの送信有無の観測は失わない。2種類の余白不足でnilのassertは保持する。 |
| Coreのレイアウト／実HeaderView／MenuCoordinator／AX worker | フレーム計算・実ビューの結線・セッションとUUID・AX参照への送信を別々に検査する。同じ「メニュー」「ボタン」という語を理由に統合すると、途中の配線を壊す反例を失う。各境界を維持する。 |

## 実行数と欠落検出（T-08）

- `scripts/verify.sh:7-22` はmacOSでSwiftPMと全隔離回帰、LinuxでSwiftPM Coreと構文。SwiftPMの登録は `Package.swift:4-23`。ソースの `@Test` と `@Suite` を読み取り、Core 53件／10 suite、App 8件／3 suiteを数えた。隔離5群の数字は冒頭の親の実測を引用する。
- `run-regression-tests.py:45-52,176-188,225-231` はコマンド異常終了、結果の未出力、0件、passedとtotalの不一致を弾く。AX/Controllerは `check` が呼ばれた分をtotalとする（`AccessibilityTests.swift:15-21,457-466`、`ControllerTests.swift.in:236-240,655-662`）。@mainの登録呼出しを一つ消すと分子分母が一緒に下がる。Menuは6つの呼出しと6/6の表示が別（`MenuTests.swift:253-262`）で、一つ消しても表示は変わらない。
- Gestureはループの実績と固定total 2を比べる（`GestureTests.swift:12,37-43`）。Shellはplugin有無ごとの実コマンド列を比較するが、表示は固定でSwift群の集計ガードを経ない（`run-regression-tests.py:60-63,102-114,184-188`）。既に出力異常や一部欠落を検出できる部分は保持し、実行したケース名を期待一覧と一致させる。固定件数の対照に加えて、欠落・重複で総数を同じにする、Menuの呼出しだけ外して固定summaryを残す、という反例も使う。SwiftPMはmacOSとLinuxの意図した母集団を区別する。
