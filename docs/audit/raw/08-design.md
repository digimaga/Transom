# 08 設計調査の作業記録

## 仕様と調査範囲

- 最初に README.md、docs/HANDOFF.md、docs/REVIEW.md、docs/VALIDATION.md、docs/ACCEPTANCE.md を確認した。初期のLinux記録と日付付きMac検証は別の結果として扱う。現在の検証基準は親の報告によるSwift 61件と隔離回帰5群。この調査ではソースの静的照合を行い、実機を操作していない。
- README.md:23–29,75–83 の要件は元のMac操作部を残す外付けバー、正確な対象への操作、収まらない場合の非表示。過去のREVIEW.mdには公開相対順序への切替前の説明もある。現行の背面帯と公開順序はVALIDATION.mdの2026-09-17の追記に記録されている。
- Package.swift:4–23,30–32 の依存は `TransomApp → TransomCore / TransomBridge`、両Swiftテストは対応するターゲットに依存。LabはAppKitを使う独立製品。CoreはmacOS以外でもビルドする。Swift 6ツールチェーンと言語モード5を維持する。
- 現在の `App/AppController.swift` は起動停止・通知（86–241）、AXワーカー同期（243–292）、CGメタデータと高速追従（294–346）、取消・有効性（348–385）、描画とバー操作接続（387–503）、操作と履歴（505–682）、TRメニューと設定（684以降）を所有する。新しいターゲットを増やす必要は見つかっていない。
- `.github/workflows/macos.yml:3–20` はmacos-15で `verify.sh` とデバッグ版のバンドルを実行する。`scripts/run-regression-tests.py:117–154,178–212` は本番ソースのパス・宣言・固定文字列を読む。単純なファイル移動もコンパイル・回帰抽出の両方に影響する。

## 操作と表示の呼び出し経路

- `main.swift:5–15` → `AppController.start/stop`。起動時にメニュー・ドラッグ・追跡のコールバックを結ぶ（104–127）。AX完了は `AXAppWorker.submit`（35–42）から `MainRunLoop.perform`（RuntimeModels.swift:74–81）のcommon modesへ届く。ドラッグ終了のCG更新もRunLoopへ予約し、render中のパネル除去から同期再入しない（AppController.swift:120–124）。
- `requestMetadata`（294–299）はCGの全体順序を読み `render` へ渡す。`scan`（274–292）の成功・失敗もrenderの入口。通常描画はAX適格性・鮮度とCGの所有者・layer・alphaを照合し、全画面相当や余白不足を隠す（378–417）。`FrameTracker.sample`（41–47）→ `follow`（317–346）は可視パネルのみ。CG欠損サンプルは据置き、PID不一致は非表示とメニュー取消。CG枠をAX枠で上書きしない。
- `render`（439–470）は並び順修復成功時のスナップショットを後続順序判定とcontrollerのmetadataに渡す。`WindowServer.order`（113–124）は公開 .below → CG再読 → Core順序確認。未確認は `HeaderPanel.probe`（43–50）で透明かつ内容を隠す。全描画に同じスナップショットを固定したり、followで配置を新規表示したりすると現行の役割境界を崩す。
- `makePanel`（478–500）とTR項目（697–700）が実際の入口。最大化・縦最大化・バー右クリックの空間確保はCG枠計算後に `reposition`（630–650）で対象を前面化してAXフォーカス確認。一方 `reserveFocused`（900–935）は前面かつ有効なスナップショットから対象を選び、直接 `worker.reserve`。空間が既にある場合の取消順も異なる。位置・サイズ書込みは共通で `AXAppWorker.reserve`（307–367）、CG反映待ちは `awaitPlacement`（368以降）。履歴は通常／縦をWindowToken単位で別保持し、実受理枠を保存する。
- `HeaderView.swift:58–102,216–220,236–262` に同仕様のAppKitマウス配送が二組。Core `TitleBarGesture` が2クリック目と3pt閾値を判定し、AppKit側はdown座標・上端5ptとコールバックを扱う。`ActionButton` の最初のクリック／NSButton処理は別経路。

## AX監視と未消費の候補

- `AXObserverHub.add/remove`（11–32）はMainActorでsourceをcommon modesへ追加・解除。通知はPIDを取得してdirtyを立てる。`AXAppWorker.installObserver/observeWindow/unobserveWindow`（44–69）はワーカーのキューでAX登録を担当。窓の6通知の列挙が追加／解除で重複。旧参照と異なる窓への差替え時／2回不在で除去時に解除（107–115,142–150）。退役時はlifetime取消＋source除去で、個別通知の全件明示解除は見当たらない。現状の配送保証や登録の残存は静的確認から断定できない。
- `TransomBridge.h:13–19` に旧前面順序のAPI宣言。定義を除く `WBOrderAboveWindow/WBLastOrderCGError` の呼出しは製品・テスト・スクリプト内で見つからない。`WBHasRelativeOrdering` は `WindowServer.swift:57` と `main.swift:20` で消費。`WindowServer.swift:60–64` の定数同然の状態も `AppController.copyDiagnostics`（1014–1031）に出るため、観測可能な契約として判断する。
- `WindowSnapshot.frame/bundleIdentifier`（RuntimeModels.swift:12–25）は生成側とテストの初期化を確認し、プロパティ読出しは見当たらない。AX枠を使ったeligible計算、`ApplicationDescriptor.bundleIdentifier` を使う除外、最新CG枠を使う配置は現役。`ApplicationScan.complete` はAppControllerで消費せず、実AXソースを読む試験（AccessibilityTests.swift:325–337）が部分更新の区別を検査する。
- `PreparedMenu.target/truncated`（Core Models.swift:80–88）は製品側に読出しが見当たらない。Core公開型で、内部の `AXMenuSession` の対象、末尾の省略通知、`sessionID/entries` は動作へ接続している。公開フィールドの削除を内部整理に含めない。
- `HeaderPanel.token`（HeaderPanel.swift:5,17）は初期化で保存されるが製品の参照は見当たらない。所有者はControllerの `panels[WindowToken]` と生成時のコールバックで追跡している。`ServerSnapshot.windows` は実装では初期値から索引・順序を作り、格納プロパティ自体を読む箇所は `TrackingTests.swift:13,26` にある。
- `AXAppWorker.move`（260–278）の書込み後AX枠は `DragCoordinator.pump`（81–90）から渡される範囲で生きているが、唯一の製品コールバックである `AppController.start`（119）はその値を使わずCG再読を指示する。AX枠読取に失敗すると現在はドラッグが終了するため、読取自体の削除は仕様同等と判断できない。Controller回帰（ControllerTests.swift.in:355–366）は論理枠を意図的に異なる値にし、CG枠を配置に使うことを確認する。
- `ScreenGeometry.current`（RuntimeModels.swift:84–104）は `NSScreen.screens.first` を全体座標の基準として使用する。Coreのflipと負座標のfixtureがあるが、代替の画面選びや実複数画面での挙動まで証明していない。`FrameTracker.period`（17,22）は240HzのTimer設定値で、実配送頻度や負荷は別の測定になる。
- `render` の `byID`・鮮度・follow比較は冒頭のスナップショットを参照し、`valid` はControllerの現在のmetadataを参照する。順序修復の成功時に更新するのはControllerのmetadataとループのordering（AppController.swift:394–405,459–462）。B-04ではこの入力時点の違いを個別に再現し、移行差分が無意識に鮮度の規則を変えないようにする。
