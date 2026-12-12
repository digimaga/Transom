調査対象: Transom main 19141e5。判定はソースの静的照合に基づく。実機操作・テスト実行・先行記録の再現は行っていない。全箇所の参照パスは /Users/kidd/dev/Transom からの相対パス。

B-01 判定: 承認。App/AppController.swift:478-490 makePanel、505-509 pressWindowButton、598-615 reserveOnBar、630-649 reposition、668-675 activate。旧配置のfocus完了前にメニュー、ドラッグ、単独前面化、閉じる等が入ると、pendingActivationのみ取消されreservePermitは有効で、旧focus成功からreserveが開始され得る。新しい空間確保の早期returnも同様。修正: Controllerに配置の所有参照をpermitとtargetごと外す小関数を設け、交替する操作の入口で呼ぶ。背景窓の閉じる・最小化のextraPermitsは取り消さない。送信済みの結果と部分適用の扱いはB-07/08と合わせて決め、旧結果を単に捨てて不明結果を隠さない。Tests/Regression/ControllerTests.swift.in の遅延focus/配置群に同一窓・別窓・別PID、各早期return、交替前後、旧送信0と新操作成功を追加。新しいprivate関数はscripts/run-regression-tests.py:121-128の抽出リストに追加。規模: 中。競合 B-08、B-07、R-01、B-04（Controller）。

B-04 判定: 承認、修正案の条件を明確化。WindowServer/WindowServer.swift:114-124 orderはIDと順序だけ、App/AppController.swift:394-406,459-463 renderは旧byIDと新metadata/orderを混在し、新枠・PID等を確認せずreveal。follow:317-345はPID以外のlayer/alphaを検査せず、同一枠なら早期continue。修正: renderで可変の一貫したServerSnapshotを持ち、order後の同一snapshotで対象のPID、layer、alpha、サイズ、全画面、画面、余白とパネル枠・順序を再検証し、枠等が変化したら隠して次の描画で再計算。後続窓は更新済みsnapshotを使う。followでも枠比較より前にPID/layer/alphaを拒否する。drag.onReady:111付近のorder失敗も安全な非表示に接続。既存の修復前に常時隠す変更は避ける。ControllerTests.swift.inに二時点の枠・PID・layer・alpha・欠落・同一・後続窓を追加し、renderは現在代役なので実コード抽出とserver/panel fixture、抽出器の更新が必要。Header実機でクリック到達も確認。規模: 中〜大。競合 T-04、PF-04、AR-02、B-14。

B-06 判定: 改善案変更。Core/Geometry.swift:48-53 externalHeaderは0.5pt、70-78 reserveSpaceとCore/Models.swift:49-51 approximatelyEqualsの既定は1pt。Controller.swift:609,915の近似比較により、表示できない上端不足1ptを無変更とする。修正: 無変更判定にexternalHeaderを必須とし、左右の収まり等reserveSpaceの契約も維持するためdesiredとの差も確認する。余白不足がある場合は差が1pt以内でも配置する。Geometry.reserveSpaceの160pt下限は縮小が必要な場合に維持し、移動だけで済む140pt等は既存の幅・画面条件を守って許す案を別途確認する。縮小時の安全下限を広く緩めない。Tests/TransomCoreTests/TransomCoreTests.swiftのreserve/header群に高さ119/120/140/159/160、余白差0.5/1/1.5、縮小、繰返しを追加。ControllerTests.swift.inの両入口で書込み・通知を確認。新helperなら抽出器にも追加。規模: 小〜中。競合 R-01、B-01。

B-07 判定: 承認。Accessibility/AXAppWorker.swift:307-362 reserveは拡大時位置、縮小時サイズを先に設定し、その後awaitPlacementやvalidateFocus、読戻しが失敗しても元のerrorを返す。RuntimeModels.swift:56-60のfocusMismatchは「操作しませんでした」と表示するため、既に変更済みの場合に誤解を招く。修正: reserve内で書込み開始前・書込み後・書込み応答不明を区別し、後二者を専用の結果/エラーにして実際の枠確認を日英で案内。AX書込み呼出し自体の失敗も適用済みと断言せず不明として扱う。自動復元・再送はしない。AXWorkerの既存テスト基盤とControllerTests.swift.inの配置群に拡大/縮小、第1書込み前後、最終確認失敗、応答不明、書込み回数と通知を追加。新Controller helperのみ抽出器更新。規模: 中。競合 B-01、B-08、RuntimeModelsと翻訳。

B-08 判定: 承認、通知の分類が必要。AppController.swift:263-272 retire、348-369 transition/suspendはreservePermitをcancelするだけで参照を残し、630-649 repositionの完了は参照一致のみを判定する。遅延成功が541-545の履歴を停止・削除後に再登録し得る。修正: 取消時に所有参照を解除し、成功履歴はrunning・現workerのprocessInstance・対象の現存/同一incarnationと操作所有権を確認してから保存。送信済みの失敗や応答不明はB-07の分類を使い、現在の操作の通知を上書きしない別経路で利用者に伝える設計を要する。ControllerTests.swift.inの遅延完了群に停止、retire、removePanel、再開、交替の成功/失敗と有効復元を追加。removePanel/retireまたは新helperを実装のまま使うなら抽出器・fixture追加。規模: 中。競合 B-01/B-07。

B-09 判定: 要検証。Accessibility/AXAppWorker.swift:174-231 validateFocus/focus、242-273 validateDragTarget/move、284-304 pressWindowButton。ドラッグ簡易検査とボタン操作は状態の確認範囲が異なるが、実際に同一対象で遷移し送信可能かは未確認。まず対象アプリでシート・最小化・全画面の待機中変化を記録し、禁止すべき遷移を決める。必要なら該当worker検査を共有し背景窓の明示操作は保つ。AX workerテストに各遷移の対照、実機P0-11/P1-05/06/16。Controller関数を増やさなければ抽出器変更なし。規模: 調査中、修正なら中。競合 B-04/T-04。

B-10 判定: 承認（コード上の残存）、実頻度は要検証。Header/DragCoordinator.swift:13,34-57,71-90 beginは失効focus応答で戻るだけでsessionを残し、準備前mouseUpもpumpがready待ちで終了しない。Controller.swift:186-217は操作中に追従を維持する。修正: 同一sessionで期限切れを確認した時だけcancelし、定期tickでも期限切れを掃除する。未送信と送信済みを区別し、旧完了は新sessionに触れない。Tests/TransomAppTestsにDragCoordinator実体と制御可能時計/遅延workerを使うケースを追加し、期限前後・mouseUp・後続開始・送信0・tracker停止を確認。Controllerに新helperなら抽出器要確認。規模: 中。競合 T-04、PF-02。

B-11 判定: 改善案変更。Controller.swift:522-585,803-810、Core/Geometry.swift:48-53。最大化後に高さを増やすと空間不足でバーと復元入口が消えるが、これは重ねない安全条件の結果。修正は新たな移動・復元機能ではなく、設定UIまたはREADMEに元の高さへ戻す案内を追加する最小変更を推奨。通常/縦の高さ24→38→24、履歴保持、窓への自動書込み0をControllerまたは実機で確認。設定関数を実Controller回帰に入れる場合のみ抽出器追加。規模: 小。競合 B-06、設定UI。

B-14 判定: 要検証。Header/HeaderView.swift:78-101,238-260 mouseUpは可視世代を見ずダブルクリック通知、HeaderPanel.swift:43-50とController.swift:348-354,378-385の非表示は入力世代を検査しない。ただし実OSが非表示後に配送するか不明。LabでmouseDown後の非表示/Space切替とmouseUp・右クリックを観察し、再現する場合のみバー操作の開始時世代と可視性を確認。進行中ドラッグの終了は必ず配送し、TR操作を塞がない。Tests/TransomAppTests/HeaderViewTests.swiftに実配送に近いケース、Controller回帰に隠れた後の新規操作拒否と終了配送。新Controller helperなら抽出器更新。規模: 中。競合 B-04/B-10/T-04。

R-01 判定: 改善案変更。Controller.swift:522-649,904-934では画面取得や履歴処理が似る一方、バー操作はfocus後reserve、TRは直接reserveで取消順も異なる。現時点の全面共通化はB-01/B-06/B-07の確定前に状態を混同するリスクがある。まず不具合修正で本当に重複する対象/画面取得だけ必要なら小helperにし、入口順序と履歴は独立維持。ControllerTests.swift.inの通常/縦復元、補正枠、異窓、早期returnとTR直接送信を維持。helper追加時は抽出器変更。規模: 小〜中。競合 B-01/06/07/08。

R-02 判定: 改善案変更。Header/HeaderView.swift:58-101,238-261は距離・mouseDown座標・配送を重複するが、Core/TitleBarGesture.swiftの状態機械は既に共有。現時点で全面共通化の価値は低く、先に上端5ptの定数だけ同一ファイルで共有し、重複が将来問題になった時に配送を抽出する。各ビューの状態とmouseDown時の画面座標を独立保持。HeaderViewTests.swiftとCoreのGestureRegressionTests.swiftに両領域の上端/通常、遅延開始、begin→move→end、ダブルクリックを確認。Controller抽出器変更なし。規模: 小。競合 B-14。

AR-01 判定: 却下（現時点の大規模分離）。App/AppController.swift:86-148,684-1033の起動・TRメニュー・設定と実行管理の同居は事実だが、それ自体は動作不具合の根拠ではなく、設定変更は描画やドラッグと結び付く。今はB群を優先し、機能変更時に必要なメニュー生成部分だけ局所整理する。実施時は起動・selector・設定反映・再起動復元をAppKitテストと実機で確認し、Controller抽出関数を追加する場合は抽出器更新。規模: 台帳案は大、局所整理は小。競合 全Controller変更。

AR-02 判定: 改善案変更。Controller.swift:317-345,378-469はfollow/renderに幾何判定があり、renderにパネル副作用と順序修復も混在する。B-04を安全に直すための小さな値判定helperは有用だが、統一入力モデル・広範な構造改修は不要。最新CGの同一観測とfollow側の新しい枠の優先関係を明示したまま、必要な検証だけ共有。B-04/T-04の二時点・実パネル検査を使い、helperをController回帰に通す場合は抽出器更新。規模: 小〜中。競合 B-04/PF-04/T-04。

T-04 判定: 承認、段階化。Tests/Regression/ControllerTests.swift.in:103-107,163-176はドラッグとrenderを代役にしており、実際の描画判定や送信直列化を検証しない。FrameTracker.swift:41-47はflush後describe、DragCoordinator.swift:71-90は1件ずつ最新座標を送る。まずB-04のrender実経路と2時点CG、flush/describeイベント順、実DragCoordinatorの遅延moveと旧完了をそれぞれ独立した小fixtureで検証。透明度/入力領域・実クリックはAppKit実機受入に残す。Controller実関数追加抽出ならscripts/run-regression-tests.pyを変更。規模: 大。競合 B-04/B-10/B-14/PF-04。

PF-02 判定: 要検証。FrameTracker.swift:17-47は240Hz設定でMainActorの対象ID取得、Controller.swift:186-217およびWindowServer.swift:67-124は通常/操作中の全体取得と順序修復を行う。設定周期は実負荷や発火数ではない。修正前に現行実機の窓数別・ドラッグ別の各入口時間、入力遅延を計測し、B-10で失効sessionを先に解消。背景CG移動は既知の停止リスクがあり採用しない。テストはFrameTrackerのflush順と最終位置合わせ、実機計測。Controller helper追加時だけ抽出器更新。規模: 調査中、変更なら中。競合 B-04/B-10/T-04。

PF-04 判定: 改善案変更。Controller.swift:375-406,433-437ではvalidが同じsnapshotを再検索し、observedAt変化でHeaderView.updateを呼ぶ。AXAppWorker.swift:126-134は走査時刻を更新するため重複作業はあるが、実drawやCPUの影響は未測定。まずB-04後にrender内の既知snapshotをvalidの共通条件へ渡す小変更を検討。表示更新の差分判定はアイコン・高さ・外観・新規表示の無効化条件が増えるため計測後に限定。Controller回帰で時刻のみ更新、表示値/フォーカス/アイコン/設定変更、候補探索数を確認し、実AppKit描画は別途計測。validのhelperを増やすなら抽出器更新。規模: 小〜中。競合 B-04/AR-02。

共通注意: 表示枠の判定は元のMac操作部や本文にバーを重ねないことを優先する。AX同期処理をMainActorに加えず、AXPressや配置書込みを自動再試行しない。上記のテスト名は追加先の提案であり、実行済みではない。
ワーカー: なし（依頼で他のAIワーカーの利用が禁止されているため）、エスカレーション: なし
