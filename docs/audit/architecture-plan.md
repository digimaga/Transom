# Transomの設計移行案

担当範囲は設計調査と改善台帳。移行の判断基準はREADMEとACCEPTANCEの既存動作、実際の操作コールバック、`bash scripts/verify.sh`。正確なIDと世代、AXのシリアルキュー、操作許可と一回実行、余白不足・順序未確認時の非表示を全段階で維持する。

## 現状と推奨ツリー

関連するソースと検証入口を記載する。左が現状、右が移行後の配置案。既存のSwiftPMターゲットとソース階層を使う。

| 現状 | 推奨 |
| --- | --- |
| `Sources/TransomApp/main.swift` → `App/AppController.swift` | 同じ入口。Controllerに実行状態・世代の管理とコールバックの接続を残す |
| `App/AppController.swift` 内にTRメニュー、色選択、ログイン項目、設定反映 | `App/StatusMenu.swift` にTRメニューのUIを出す（AR-01）。設定値と適用順はControllerに残す |
| `App/AppController.swift` 内に表示判定とパネル操作 | `Header/HeaderProjection.swift` に値から表示候補を算出する関数を出す（AR-02）。描画の実行順はControllerに残す |
| `App/RuntimeModels.swift` | 同位置。AXワーカーと画面が共有する値、エラー、common modes配送、画面座標変換を維持。D-02の内部項目は単独差分で扱う |
| `Header/{HeaderPanel,HeaderView,DragCoordinator}.swift` | 同位置。二つのジェスチャー配送はHeaderView.swift内で共有（R-02） |
| `App/AppController.swift` 内に四つの配置入口と履歴 | 同位置。対象条件と完了処理だけを小さく共有（R-01） |
| `Accessibility/{AXAppWorker,AXMenuStore,AXObserverHub,AXUtilities}.swift` | 同位置。窓通知の一覧をAXAppWorker内で共有（R-03） |
| `Menu/MenuCoordinator.swift` | 同位置。元アプリのNSMenu要求、対象・文脈の再検証を扱う |
| `WindowServer/{WindowServer,FrameTracker}.swift` | 同位置。MainActorでのCG取得と描画順確認・高速追従を維持し、D-01の旧診断は別に扱う |
| `Sources/TransomCore/{Geometry,HeaderLayout,Models,OperationPermit,MaximizeHistory,TitleBarGesture}.swift` | 同位置。既存型・関数を共有し、新しいAppKit依存や公開APIを増やさない |
| `Sources/TransomBridge/{TransomBridge.c,include/TransomBridge.h}`、`Sources/TransomLab/main.swift` | 同位置。Bridgeは正確なAX窓IDと公開CG ID取得を維持。旧前面順序の撤去はD-01。Labは独立 |
| `.github/workflows/macos.yml` → `scripts/verify.sh` → `check-source.py`、Swift Testing、隔離回帰5群 | 同じ入口。移した実ソースを回帰試験が読むことを確認する |

## 移動する責務と依存方向

- TRメニュー（AR-01）。`AppController.swift:684–766,768–834,843–863,970–1012` から項目構築、selector、表示上のチェックと色見本、カラーパネル、ログイン状態を `App/StatusMenu.swift` に移す。ログイン登録・解除は現行のメニュー操作からだけ呼ぶ。項目の押下はControllerの操作コールバックへ渡す。Controllerからは状態文字列、色・高さ・有効状態と除外一覧など表示に必要な値を渡す。永続化と高さ反映（保存→ドラッグ→ビュー更新→CG再読、803–811）、設定許可、除外と退役、対象を選ぶ空間確保、診断集計はController側に置く。UI所有者は下位のworker・CG・Core公開型を操作しない。
- 表示候補（AR-02）。`AppController.render/follow`（317–346,387–472）から「CG枠のサイズ→該当画面→余白→外付け枠／背面帯の枠」の計算を `Header/HeaderProjection.swift` に移す。入力は枠・画面枠・高さなどの値。通常描画の全画面相当判定と高速追従の制約は入口に残す。続いてテスト可能な単位で、通常描画の鮮度・世代・所有PID・AX状態・CG枠の選択を値として渡す。AppKit座標への変換、パネル更新、メニュー取消、順序修復と再照合はControllerと既存WindowServerに残す。CoreのGeometry／OrderingPolicyを再利用する。
- 配置操作（R-01）。`makePanel` とTRからの4入口、`reposition`、`AXAppWorker.reserve` の依存方向を維持する。Controllerが1枚を選び、共通の枠計算と現在要求の後処理を使う。起動前面化の有無、早期return時の取消、通常／縦の履歴と更新後の再確認間隔を入口に明示する。WorkerはAX検証と二段階書込みを行い、既存の `awaitPlacement` がMainActorのCG読戻しへ渡す。描画側へ書込み権限を持たせない。
- ジェスチャーと通知（R-02、R-03）。両ビューのoverrideから共有配送ロジックを呼び出し、押下座標と状態はビューごとに保持。Controllerのドラッグ／最大化コールバックは維持する。AX通知はMainActorのHubがrun loop sourceを、ワーカーがAX参照と通知登録を扱う。通知はdirtyを立て、走査結果は値としてControllerへ戻る。AppKitのコールバックに同期AX処理を移さない。
- モジュール依存（Package.swift:4–23,25–32）。`TransomApp → TransomCore / TransomBridge`。見通しを良くするためのファイル移動はApp内で行う。Bridgeは非公開AX IDへの限定された入口、CoreはOSに依存しない値と規則、Labは独立したAppKitアプリ。App内では `main → Controller → 各処理の所有者` を基本とし、処理結果の通知をコールバックで返す。WindowServerとHeaderPanelの既存の相対順序の接点は同じターゲット内に維持し、別モジュールへの分割は不要。

## テスト抽出器とソース検査への影響

| 入口 | 現在の依存と移行条件 |
| --- | --- |
| Controller隔離群 | `scripts/run-regression-tests.py:117–154` はAppControllerのパス、private関数の完全なマーカー、private varの1行定義、3か所のコールバック結線、WorkerState、RuntimeModelsのScreenGeometry前、2種のServerモデルを読む。補助関数追加時は実装本体の宣言または実ソースパスを抽出対象に追加し、`ControllerTests.swift.in` へ接続する。架空の同名関数をfixtureに置かない。StatusMenuをfixture用に丸ごと組み込む必要はない。対象選択や設定反映のコールバックはApp側の入口も検証する |
| 表示の検証 | 現在は `follow` を抽出するが `render` は抽出しない。候補計算とCG修復・再読の接続を変える差分に限り、既存Controller群に実 `render`／補助関数を追加するか、実Appの接点を呼ぶAppテストで埋める。テスト入力でAX/CG差、順序修復の成功失敗と、修復後の2枚目の判定を変える。新ファイルは `read(relative)` に通し、ハッシュの記録を残す |
| Gesture隔離群 | 同スクリプト205–213行は `HeaderView.swift` の `NSEvent.mouseLocation` を固定値に置換し、2箇所を要求する。共有配送で読取が1箇所にまとまる場合は置換確認を合わせて変更し、両ビューの実overrideにイベントを入力する2ケースを維持する。置換件数だけを動作確認にしない |
| AX・Menu隔離群 | 同スクリプト32–42,190–219行はAXAppWorker、AXMenuStore、RuntimeModels、MenuCoordinatorを固定パスで読み、AX直接呼出しは代替・禁止にしている。通知の追加解除を検査する段階では専用fakeで呼出し名・参照・順を記録し実IPCを禁止する。既存の本番ソース読込み、menuの対象と終了順、実RunLoop配送の試験を維持する |
| CoreとShell群 | 同スクリプト60行以降・178–183行はverifyをxcrun shimで通し、Coreは直下 `glob("*.swift")` をコンパイルする。Coreは階層化しない提案。将来階層変更するならSwiftPMと手動swiftcの両方で同じソース一覧になることを確認する |
| `scripts/check-source.py` | 27–30行のAX検査はApp／Header／Menu／WindowServerの直下だけ。今回の追加先はAppとHeaderの直下なので検査範囲内。将来サブディレクトリや新しい機能フォルダを作る差分では、対象を再帰で拾いAccessibility境界を明示しないと同期AX呼出しを見落とす。38–54行の翻訳検査は既に再帰的。既存のキーと英語登録、LSUIElementと実行ファイル名の検査を維持する |
| CIとバンドル | `macos.yml:3–20`、`scripts/verify.sh:5–22`。macOSの本体／Lab、61件のSwiftテストと隔離5群を通常入口から実行する。Linux分岐はCoreとApp/Labの構文確認。CIはデバッグ本体のバンドルを作る。実機・Labバンドルの作成結果は別に記録する |

## 段階、検証、撤回

各段階は独立した差分とし、直前の合格状態を基点にする。既存の不具合を修正する差分にはB系IDと失敗するfixtureを添える。設計だけを移す差分は移行前後で既存の結果を比較する。撤回は該当段階のソースとそれに対応するテスト・抽出器変更を一組で戻す。

| 段階 | 実施と検証 | 撤回条件と戻す範囲 |
| --- | --- | --- |
| 0。比較点を確定 | 現行のverifyログ・抽出元ハッシュ・操作入口を保存し、配置B-01／06／07、表示B-03／04、メニューB-02／05、T-03／04／06の期待と未確認範囲を確定する。採用済みの挙動修正がある場合は、それを適用した比較点を取り直す | 比較点が再現できない場合は移動を開始せず、既知の基点との差だけを調べる |
| 1。局所の共通化 | R-02は2つのヒット面のコールバック、R-03の通知一覧共有は追加・解除の対と一覧再取得、R-01は4入口の対象・取消順・履歴・遅延結果を検査する。作業差分を独立させ、各差分のverifyと対応するACCEPTANCEを記録する。退役時の個別解除は必要性確認後の別差分 | ジェスチャーの喪失、通知の不一致、追加のフォーカス・書込みや復元ずれが出た差分だけをsourceとfixtureの対で戻す |
| 2。表示判断（AR-02） | 先に既存renderの接続試験を加え、候補計算を抽出する。CG修復、再照合、メニュー取消、描画の順序は同じ。verifyとP0-03／05／11、P1-01／02／03／07〜09で順序確認、余白なし、所有者違い、Stage Manager、Space切替を確認する | 候補が旧実装と異なる、パネルが入力を奪う、更新が遅れる場合は候補関数と呼出しを戻す。移行前の契約を表す接続試験は残せる |
| 3。TRメニュー（AR-01） | メニューUIを一所有者へ移し、Controllerが設定を反映する。verify、通常・Labバンドル、P1-05／13、T-06でTRの操作、再開、既存設定の読込みと保存、複数パネルの高さ、ログイン項目の状態を確認する | selector/delegateが発火しない、既存設定や再開が変わる場合はUI所有者移動を戻す。UserDefaultsのキーと形式を維持しているため設定データの逆変換は不要 |
| 4。未使用候補と診断（D-01／02） | 内部フィールドを一単位で整理しverifyを通す。D-01はCLIと診断JSONの互換を確定後にC側の撤去へ進む。診断出力、正確なIDがない場合の停止、公開順序のP0-03／05を確認する | 出力契約またはテストの観測項目が減った場合は該当の診断・型・fixture差分を戻す。旧順序を表示経路へ戻す必要はない |

今回の実施は静的照合と設計文書の作成。親の確認結果はSwift 61件と隔離5群の合格。上表の移行、バンドル生成、実機受入はこの設計調査で実施していない。
