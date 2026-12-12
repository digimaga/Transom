# 03 ウィンドウ検出・配置・表示・入力の静的監査

## 対象と確認範囲

- `git ls-files` で追跡構成を確認。導入・要件・履歴は `README.md`、`docs/HANDOFF.md`、`docs/REVIEW.md`、`docs/VALIDATION.md`、`docs/ACCEPTANCE.md` を参照した。
- この記録の再現条件はソース上の経路と既存テストの照合から得たもの。実行、ビルド、GUI・AX・WindowServer・Spacesの操作は親の担当。過去の実機観測を現行版で再現した扱いにはしない。

## ソースで確認した経路

1. `Sources/TransomApp/main.swift:7` → `App/AppController.swift:86` → `tick`（186）→ `refreshApplications`（243）。通常のアプリをPID／launchDateで管理し、観測したプロセスの生存期間ごとにUUIDを持つ。終了・除外時はworkerを停止し、パネル、メニュー、ドラッグを破棄する。
2. `Accessibility/AXObserverHub.swift:11` はメインRunLoopのcommon modesへ観測元を登録。callbackはPIDを得てdirtyにする。実AX属性取得と通知登録は `Accessibility/AXAppWorker.swift:35,44,74` のアプリ別キュー。 `Accessibility/AXUtilities.swift:54` → `TransomBridge/TransomBridge.c:33,51` の正確なID取得に失敗すると窓を更新しない。幾何やタイトルで代替しない。IDとCFEqualの参照が同じ場合のみ従来の世代を使う。
3. 一覧の存在と属性更新は `AXAppWorker.swift:142` → `TransomCore/OperationPermit.swift:45` で分離。属性未更新は非表示、確認済みの一覧から2回不在なら除去。一覧取得エラーは `AppController.swift:274` でworkerを一時的にfailedにし、既知レコードを保持する。MainRunLoopのcommon modesで結果を配送し、workerとinstanceの一致を検証する。
4. `AppController.swift:294,378,387` → `WindowServer/WindowServer.swift:69` → `TransomBridge.c:85`。順序はオンスクリーンID一覧、枠・PID・layer・alphaは対象IDの記述を照合。描画適格性はAXの役割・状態・4秒の鮮度、CGのPID・layer 0・alpha・実寸・全画面相当の形状、使用可能領域に対する上端の空間で決まる。 `RuntimeModels.swift:89` は主画面上原点へ反転し、 `TransomCore/Geometry.swift:29,48,58,97` で使用可能領域・外付け枠・48ptの背面帯・順序を判定する。
5. `AppController.swift:439` → `WindowServer.swift:114`。現行の並べ替えは公開AppKit APIで通常レベルの背面へ置いた後にCGで再確認する。SkyLightの旧経路はシンボル存在を診断するのみで呼ばない。 `Header/HeaderPanel.swift:16,43` は非アクティブ・非key、確認前は透明で内容を隠す。Space・画面構成変更では `AppController.swift:348` が全パネルを隠し、0.45秒の猶予を置く。パネルは全Spaceに参加し、現在見える対象へ投影する。
6. `AppController.swift:222,306,317` → `WindowServer/FrameTracker.swift:19,41`。マウス通知から初回を即時取得し、追跡中は表示済みの前面アプリ窓／現在ドラッグ対象の記述を指定IDで取得。対象枠をCGから更新する。手動ドラッグの移動完了も同じ座標源を使う。
7. `AppController.swift:473` → `Header/HeaderView.swift:173,264,325,344` → `TransomCore/HeaderLayout.swift:16`。アプリ名と見出し、オーバーフロー、空き領域と右端各40ptのボタンを描画する。クリックでは非アクティブパネルの自動前面化を抑止し、メニューは `Menu/MenuCoordinator.swift:32` → `Accessibility/AXMenuStore.swift:74,99` に渡す。最小化・閉じるは `AppController.swift:505` → `AXAppWorker.swift:284` の正確な窓ボタンに1回のAXPress。移動／最大化／復元／空間確保は `DragCoordinator.swift:42,72` と `AppController.swift:522,559,598,630,904` → `AXAppWorker.swift:260,307`。座標反転、ドラッグ判定、復元は `TitleBarGesture.swift`、`Geometry.swift`、`MaximizeHistory.swift` を共有する。

## 指摘

### 03-01 並び順の修復に使う新しいCG取得結果で表示対象を再照合しない（P2、静的確度高）

- 根拠・関数：`Sources/TransomApp/App/AppController.swift:394,405-413,439-463` `render`、`Sources/TransomApp/WindowServer/WindowServer.swift:114-124` `order`、`Sources/TransomCore/Geometry.swift:97-103` `isDirectlyBehind`。
- 再現条件：初回CG取得で適格と判定できた窓を置く。修復の再取得で同IDの枠を動かし、例えば上端にバーの高さが入らない枠に変える。その新しい一覧ではIDの前後関係が通るようにする。パネルは古い枠で `setFrame` 済みで、新しい結果を受けた分岐は枠・layer・alpha・PIDを再照合せず即 `reveal()` する。同じrender内の後続窓も、置換済みの `self.metadata` が `valid` に使われる一方、枠には最初のローカル `byID` が使われる。
- 実害：成功した修復が無効な旧座標のバーを表示でき、対象移動・縮小・不可視化の途中に浮きや入力領域のずれが出る。異PIDの同IDが2取得の間に現れた場合も修復直後の誤表示を条件として許す。実OSでID再利用を再現した記録はない。AX操作はworkerの正確なIDと世代の検証を別途通るため、この経路だけで他窓へAX操作が送られることは導けない。
- 反証・既存テスト：初回の `valid` はPID・layer・alphaを検査し、順序関数は対象欠損を拒否する。通常の下位窓との重なりは背面配置で防げる。 `Tests/Regression/ControllerTests.swift.in:176-181` は `render` とCGの通常読込みをスタブにするため二つの取得結果をまたぐ表示は未検査。 `Tests/TransomCoreTests/TransomCoreTests.swift:296-336` は単一の順序配列だけを与える。
- 修正・回帰：修復確認のCG断面で所有者・表示状態・枠・配置・順序を同じ断面から判定し、変化時はその場で旧枠を表示しない。実render入口に最初と修復後で異なるCG結果を供給し、上端移動、layer変更、透明、異PID、後続窓の枠更新と正常修復を比較する。高速追跡の優先枠の契約は保持する。

### 03-02 高速追跡が新しいlayer／alphaを無視する（P2、静的確度高。実際のCG応答条件は未検証）

- 根拠・関数：`Sources/TransomApp/WindowServer/FrameTracker.swift:41-47` `sample`、`Sources/TransomApp/App/AppController.swift:317-346,378-384,409-413` `follow`／`valid`／`render`。`ServerWindow` にlayerとalphaがあるが、高速経路は同PIDと枠だけを見る。枠が同一ならlayer等が変わっても早期continueする。通常経路が拒否する全画面相当枠の除外も高速経路にはない。
- 再現条件：表示済みパネルに、同PID・同IDでlayerが0以外、またはalphaが0のサンプルを与える。同枠では旧パネルが残り、可視領域内の別枠なら移動まで行う。正式な前後順検査前に、新しいパネル枠へ移すので、位置の変化で新たに重なる中間窓も通常描画を待つ。
- 実害：次の通常CG照合まで、対象が通常窓として描画できない状態でもバーが表示・入力可能。高速照合は原則50ms周期の通常照合で補うが、主RunLoopの都合で実時間の上限にはならない。全画面相当枠は多くの場合、上端の空間判定で別途拒否される。
- 反証・既存テスト：異PIDは同枠でも即時に非表示、明白な小型枠／空間不足は既存の幾何判定で非表示。欠損サンプルは `Tests/Regression/ControllerTests.swift.in:353-355` が意図的に旧パネル維持を検査しており、read全体の一時失敗と対象消失を区別できるまでは同列に扱わない。既存fixtureの `window`（242-244）はlayer 0、alpha 1固定。
- 修正・回帰：すでに取得済みの表示属性と幾何の共通判定を枠同一判定より前に適用して、条件外の対象だけを隠す。重なりについては既存の前後順に対して新しいパネル枠を安全側に判定し、必要時に通常の確認経路へ戻す。異PIDのケースを維持し、同PIDの同枠／移動枠でalpha・layer・全画面相当の変化を追加する。240Hzで全一覧を追加取得する必要性は示していない。

### 03-03 シートの照合失敗を「なし」と扱って表示する（P2、静的確度高）

- 根拠・関数：`Sources/TransomApp/Accessibility/AXAppWorker.swift:91-94,104-139` `scanNow`、`Sources/TransomApp/Accessibility/AXUtilities.swift:18-26,48-52,124-132` `value`／`hasSheet`／`batch`、`Sources/TransomApp/App/AppController.swift:378-384` `valid`。
- 再現条件：標準窓でサイズ・位置の取得に成功し、バッチのAXSheetsが空のまま、子要素からシートを照合する `AX.hasSheet` だけが期限切れまたはAXエラーになる。 `try?` が失敗をfalseに変え、`seen` に記録して新しい `observedAt` を付ける。AXModal・AXMinimized・AXFullScreenも個別の応答がBoolへ変換できないとfalseになる。子先頭16要素にAXSheetがない場合の未検知も別に残る。
- 実害：シート付き親窓のバーが消えない条件がある。失敗時は当該窓だけを隠す設計の他の属性照合と扱いが異なる。AX操作側がシートを取得できた場合は拒否できるため、コマンド実行の実害はここから断定できない。
- 反証・既存テスト：バッチのAXSheetsが非空なら即検知し、通常のシートは `docs/ACCEPTANCE.md:21` に実機観測がある。`Tests/Regression/AccessibilityTests.swift:123-146,320-362` は既知のシートによるfocus拒否とバッチ全体の失敗・窓の不在を検査する。シート照合だけの失敗と、実 `AXUtilities.hasSheet` の子要素上限は検査していない。
- 修正・回帰：シート照合の未知を対象レコードの未更新として扱い、一覧で確認済みの存在と既存窓の世代は保つ。OSが属性をサポートせず正常に値を返さないケースとAXの応答失敗を区別する。シート有無、未知→回復、他窓が継続表示、明示的状態の失敗を検査する。子要素16件の見直しは実アプリの子順・処理予算を確認して決める。

### 03-04 見出しの取得期限と窓走査期限を共用し、窓の更新へ進めないことがある（P2、静的確度高。実アプリ再現は未実施）

- 根拠・関数：`Sources/TransomApp/Accessibility/AXAppWorker.swift:74-103,133-147` `scanNow`、`Sources/TransomApp/Accessibility/AXMenuStore.swift:39-48` `readHeadings`、`Sources/TransomApp/App/AppController.swift:209-215,281-291` `tick`／`scan`。
- 再現条件：アプリの窓一覧は速く読めるが、起動直後、15秒での更新、または失効後の最大40見出し取得が毎回0.85秒の共用予算を使い切る。見出しの読取失敗で `headingsReadAt` は更新されず、次回も窓の先に同じ取得を試す。窓ループは最初の期限確認で中断し、既存窓は一覧に存在しても未更新扱いになる。見出しが空で正常なら `headings.isEmpty` により15秒以内も毎回読みに行く。
- 実害：メニュー見出しだけが遅いアプリで、新しいタイトルバーが一度も表示されず、既存のバーも消え続ける条件がある。シリアルキューはアプリ別なので、同じ条件で他アプリまで止まるわけではない。見出しが速くても、多数窓の属性更新を常に同じ順で開始するため、安定した一覧で後半の窓が継続して未更新になる条件が別途ある。
- 反証・既存テスト：有効な見出しを期限内に一度取れれば、通常15秒間は窓へ予算を回す。前面窓優先は窓のループに達した後は有効。`Tests/Regression/AccessibilityTests.swift:320-362` は窓属性単体の失敗を扱うが、読取時間、空見出しのキャッシュ、複数走査間の公平性は扱わない。 `docs/REVIEW.md:147` は多数窓の取得順を既知懸念としている。
- 修正・回帰：窓の存在・適格性更新を先に進め、任意の見出し更新へ独立した上限と失敗時の取得間隔を持たせる。空の取得成功もキャッシュする。窓順の改善はフォーカス窓を優先しつつ後続を繰り越す場合に限り検討する。期限の進行を制御するfixtureで遅い／空／正常見出し、起動時・失効後の窓更新、後半窓の到達、既存AX操作の世代確認を検査する。

### 03-05 空間確保と表示の境界値が一致しない（P2、静的確度高）

- 根拠・関数：`Sources/TransomCore/Geometry.swift:6-9,48-53,70-78` `isEligibleSize`／`externalHeader`／`reserveSpace`、`Sources/TransomApp/App/AppController.swift:598-615,904-923` `reserveOnBar`／`reserveFocused`。
- 再現条件：使用可能枠を `(0,25,1440,850)`、バー30pt、前面の標準窓を `(100,25,400,140)` にする。AXとCGの両方で適格。バーがないためTRの「最前面の1枚にバー用の空間を確保」を選ぶ。 `y=55` へ移せば高さ140ptのまま収まり、外付け枠は `(100,25,400,30)` になるが、`reserveSpace` は `140 < 160` を理由にnilを返す。また高さ300ptで `y=54` の場合、表示は上端不足で拒否するが、空間確保では `y=55` との差1ptを既定の `approximatelyEquals`（`Sources/TransomCore/Models.swift:49-52`）が同じと扱う。結果は「既に空間があります」で、バーは出ない。
- 実害：対応下限以上の小さめの通常窓で、READMEが案内する明示操作が失敗する。手動で窓を下げた場合は表示できる。高さ160ptが縮小時の安全下限という意図であれば、移動のみの経路に適用する根拠は見つからなかった。
- 反証・既存テスト：元から160pt以上の窓を縮小して160pt未満にするケースの拒否は別の契約になり得る。`Tests/TransomCoreTests/TransomCoreTests.swift:38-66` は高さ300pt以上の入力と高さ不足画面、`Tests/Regression/ControllerTests.swift.in:435-451` は指定1枚で高さ300ptの例を検証する。
- 修正・回帰：収まる場合は窓の既存の高さを保つ。既存の縮小下限が必要なら縮小時に適用する。既に空間があるかの判定は表示条件と整合させる。高さ119／120／140／159／160pt、上端余白が0.5pt／1pt不足、空間確保済み、画面下限で縮小が必要な場合、他の窓が不変なことを確認する。

### 03-06 非表示へ変化したバーから届く入力の許可と、表示の許可が別々（P2候補、静的経路は確定。AppKitのイベント配送は未検証）

- 根拠・関数：`Sources/TransomApp/App/AppController.swift:348-354,378-392,439-467,478-500` `transition`／`valid`／`render`／`makePanel`、`Sources/TransomApp/Header/HeaderPanel.swift:43-50` `hide`／`probe`、`Sources/TransomApp/Header/HeaderView.swift:78-99,150-170,236-260`、`Sources/TransomApp/Menu/MenuCoordinator.swift:32-60`。
- 再現条件：バーの空き領域でダブルクリックの2回目を押す。途中で順序未確定などにより `probe` し、対象AXとCGの `valid` 条件だけは維持する。その後mouseUpが元のビューに届けば、`TitleBarGesture` は最大化を発行し、実入口はpanelの可視・順序を確認せず配置要求へ進む。 `transition` 中も最新のCGを読み直すため `valid` が通り得る。コンテキストメニューは `MenuCoordinator.activeMenu` と別の `NSMenu` であり、`transition` に明示的なその追跡の取消経路がない。
- 実害：表示が隠れたタイミングに依存して、見えていないバーから配置操作、メニュー要求等が成立し得る。既存のジェスチャー終了は引き続き必要で、単に全mouseUpを無視すると、ドラッグ解除が消える。初回クリックが有効な時点で始まった操作なので、すべてを無効にするかは現行の入力契約とも照合する。
- 反証・既存テスト：`Tests/TransomAppTests/HeaderViewTests.swift:129-133` はhide時のmouseUpを直接配送し、実ビューで最大化callbackが呼ばれることを確認する構成。AppKitが実際にhidden viewへmouseUpを配送する証拠はない。`Tests/Regression/GestureTests.swift:31-37` はドラッグ中に隠れても手動配送でendが届くことを検査し、 `docs/REVIEW.md:42` に実配送の限界が明記されている。AXは操作時のフォーカス・世代を別途確認する。
- 修正・回帰：完了通知と新しい副作用の入口を分け、非表示・猶予中のバー操作はショートサーキットさせる設計を検討する。新しい操作の起点と整合するように描画上の可視状態または選択時の有効性を照合し、明示的なTRの空間確保、正常な背面窓の操作、開始済みドラッグの解放を保つ。判定のfixtureと、実マウス・コンテキストメニューの観測を分ける。

### 03-07 複数画面をまたぐ窓で、バーの収まり方を判定する画面が1枚に固定される（P3候補、幾何の結果は確定。実機と望ましい仕様は未確認）

- 根拠・関数：`Sources/TransomCore/Geometry.swift:29-32,48-53` `bestScreen`／`externalHeader`、`Sources/TransomApp/App/AppController.swift:336-338,410-413` `follow`／`render`。
- 再現条件：下方向にずれた右画面の使用可能枠を `(0,125,1000,800)`、左を `(-1000,25,1000,800)` とし、窓 `(-200,140,700,400)` を置く。窓との交差は右の方が大きい。バーのy=110〜140は右画面の使用可能上端y=125に入らないためnilになるが、左画面には200pt幅のバーが全高入る。
- 実害：現行判定では、左に十分な余白がある場合にもバー全体が消える。左だけへの投影を採用する場合は、同じ全幅のパネルを出すと右画面の使用不能領域にも掛かるため、単に任意画面1枚で通す変更にはできない。右単画面から横へはみ出したときにボタンが画面外になることはREADMEの明記したクリップ仕様で、今回の独立した不具合には数えない。
- 反証・既存テスト：`Tests/TransomCoreTests/TransomCoreTests.swift:24-36,67-94` は単画面のはみ出し、負座標、交差面積の選択を検査。`docs/ACCEPTANCE.md:36` は物理的な複数画面を未実施と記載。現行判定は対象の主な画面で空間がないとき安全側に隠している。
- 修正・回帰：二画面をまたぐ窓で片側だけ見せるか、両側の領域を満たす場合だけ出すかを決めたうえで、負座標と上下段差、片側にだけ余白、異なる倍率を検証する。新しい投影でネイティブ操作部やメニューバーの前にバーを置かない。

### 03-08 色の境界値で文字・グリフの白黒選択が逆転する（P3、静的確度高）

- 根拠・関数：`Sources/TransomApp/Header/HeaderView.swift:307-322,344-358` `refreshTextTint`／`readableTextColor`／`draw`。
- 再現条件：バーの地色かフォーカス時の全面塗りにsRGBの `#888888` を選択する。コードの係数和は1で、約0.533が閾値0.55以下のため白を選ぶ。線形化した同じ色を用いた白とのコントラスト比は約3.54、黒との比は約5.92になる。
- 実害：小さなアプリ名・メニュー・ボタンが、中間色で選択可能なもう一方の色より読みにくい。実際の画面の見え方は未計測。
- 反証・既存テスト：`Tests/TransomAppTests/HeaderViewTests.swift:136-158` は黒、白、システム色と閉じるボタンのホバー遷移で値を確認するため、この中間色を検出しない。標準背景は `labelColor` を使用する。
- 修正・回帰：カスタム色の白黒はsRGBの相対輝度から二つのコントラスト比を比較して選ぶ。中間灰色・飽和色・明暗両端の地色／フォーカス塗り、ホバーとシステム色を確認する。

## 条件付きの観点と反証

- 一覧の解釈：`AXAppWorker.scanNow`（74-81,142-149）はCFArray型までは検査するが、`AXUtilities.swift:39-41` の `elements` が非AXの項目を捨てる。仮にOSから部分的な型不正配列が2回返れば、既知窓を不在扱いにして履歴を破棄できる。SDK契約・再現経路を本監査では確かめていないため確定指摘としない。妥当な配列に含まれるAX参照は、その属性やIDの読取に失敗しても存在照合に残る。WindowServer側も `WindowServer.swift:73-87,101-106` で記述不明のIDを落とす。閉じた窓がリストと記述の間に消える正常な競合と、取れない行が重なり検査に必要なケースの識別が必要。
- プロセス・ID寿命：`AppController.swift:243-291` はlaunchDate相違とPID消失でinstanceを交換し、遅延通知のworker同一性を照合する。launchDateがnilのまま、終了・起動を挟む二つのプロセスが同一PIDとして観測される条件には追加の手掛かりがない。OSでの発生は未確認。同PIDの再利用をCG枠から推定しない。AXの記録交換・操作時正確なIDの再照合は `AXAppWorker.swift:107-116,156-160`、模擬試験は `Tests/Regression/AccessibilityTests.swift:148-162,353-361` にある。
- ドラッグの解放：`DragCoordinator.swift:71-90` はmouseUpでreleaseを扱い、最後の要求が済めば終了する。`AppController.swift:207,339,656-660` はパネルを幾何不適格で一時的に隠すときはドラッグを維持し、除去時は取り消す。OSがhide後のmouseUpを送らない条件では、同じアプリが前面のまま `drag.target != nil` が追跡を延長し得る。現在のfixtureはhide後の手動配送を試す構成なので、実機での残存と `pressedMouseButtons` による終端検知の必要性を先に確認する。期限はAX書込みを止めるが、mouseUp欠落からセッションを掃除するタイマーはない。
- 背面帯の入力：`HeaderPanel.swift:21-35,43-50` と `HeaderView.swift:148-170,236-262,325-358` では操作部は上の帯に収まるが、親ビュー自身は48ptの背面帯まで描画し、背景のmouseDown／contextMenuに座標境界の確認がない。通常は対象窓が帯の前にありネイティブ操作を受ける。透明なカスタムタイトルバーや角におけるWindowServerのヒット領域は未確認で、純粋な `hitTest` 変更だけで他アプリへイベントが転送される根拠はない。
- 配置の途中失敗：`AXAppWorker.swift:307-384` は順番を守って書き込み、各段階でCGの受理枠を確認する。第1段階の成功後に、フォーカス交替・CG欠落・第2段階の拒否があると部分変更が残る。これは `docs/REVIEW.md:82,151` の既知制約。自動再試行・ロールバックを足す根拠にはならない。移動／サイズwriteは各1回、現在の画面・サイズとの照合を行う。通常復元と縦復元の履歴は独立しており、縦復元は現在のx／幅を保つ。
- 非公開API：`TransomBridge.c:33-60` の能力値は解決可否。個別の正確なID取得失敗は `AXUtilities.swift:54-61` から明示的に不採用となる。 `WindowServer.swift:57-65,108-124` の非公開並べ替え診断カウンターは現行の公開経路では更新されず初期値のまま。 `docs/HANDOFF.md:32` の「任意の私有経路」や `docs/REVIEW.md:127` の3回失敗後の旧実装を現行の経路と誤認しない。現在の値は成功観測を意味しない。

## 性能の根拠と残る計測

- `Sources/TransomApp/App/AppController.swift:186-241,294-345` と `Sources/TransomApp/WindowServer/FrameTracker.swift:17-47`：通常の全CG確認は0.5秒、マウス操作と後続0.3秒の間は約0.05秒を目標にする。一部の窓だけを読むタイマーは240Hz設定。空IDではCGを読まないが、窓の抽出は全パネルを走査し、サンプルが来た後の `follow` でも全パネルを走査する。一度に多数の前面窓があるとID指定読込数も増える。時刻の上限や実サンプル回数はランループに依存する。
- `WindowServer.swift:69-106,114-124` と `AppController.swift:387-468`：全取得ごとに順序・記述と2種の索引を組み立てる。単一スナップショットでの参照重複は解消済み。通常描画でもパネルごとに `OrderingPolicy.isDirectlyBehind` が2 IDと中間範囲を線形探索する。既存パネルが全て安定していれば追加の全CG取得は不要。初期表示や重なり変化時は `order` の成功確認ごとに独立した全読込みが発生し、一度にK枚の修復へ進む描画は初回分に加えて最大K回を同期実行する。新規枚数と外部窓数ごとのCG読み取り時間／描画・入力遅延を観測してから集約の優先度を決める。確認済み実インタラクションの応答性を崩す背景移動や間引きを前提にしない。
- `AXAppWorker.swift:74-153`：0.85秒は呼出し間の期限。0.16秒のAXメッセージ設定と別であり、進行中の呼出し、ソート、一覧照合を停止しない。 `listed` は既知記録Rと取得要素Eについて、最悪R×E回の比較を属性予算後にも行う。 `docs/VALIDATION.md:23` の疑似参照256×4096は1,048,576比較で29.957ms、比較用CFSetは0.252ms。疑似参照の数値から実AXの応答性やハッシュ特性を推定しない。
- `HeaderView.swift:264-290,307-342`：見出しが等しければボタンは作り直さない。新しいAX観測時は同じ見た目でもアイコンのコピー、属性付き文字列の更新、文字幅測定が再度走る。条件を揃えた計測で重ければ、表示内容が変動した要素だけ更新する余地がある。 `docs/VALIDATION.md:24,111` の長文probeは未表示ビューでの有限入力、索引の21.017→1.407msは240窓を16回参照した400スナップショットのマイクロベンチマーク。どちらも画面全体の遅延とは区別する。
- `docs/ACCEPTANCE.md:30-31,43` の2026-09-17記録では、60Hz・対象を約750pt/秒で動かしたときのネイティブドラッグで修正後のずれ最大18〜24pt、平均7〜9pt。100窓の旧計測はアイドルCPU平均約17%、RSS144MB。現在の240Hzの実負荷、多数パネルを一度に並べ替える状況、Space切替、同じSpace内のMission Control／Stage Manager、複数ディスプレイは未再測定。 `WindowServer.swift:49-54` の背景CG読み込み時の相互待ちに関する旧実測も、最新OSでの再現とは分ける。

## 確認済みファイル

- 導入・検証資料：`README.md`、`docs/HANDOFF.md`、`docs/REVIEW.md`、`docs/VALIDATION.md`、`docs/ACCEPTANCE.md`。補足参照は `docs/ARCHITECTURE.md`、`docs/SOURCES.md` と `docs/TEST_AUDIT.md` の対象経路。起動・言語・表示設定として `Package.swift`、`Resources/Info.plist`、`Resources/en.lproj/Localizable.strings` の関連キーを確認。
- 起動・状態：`Sources/TransomApp/main.swift`、`Sources/TransomApp/App/AppController.swift`、`Sources/TransomApp/App/RuntimeModels.swift`。
- AX・ID・監視：`Sources/TransomApp/Accessibility/AXAppWorker.swift`、`Sources/TransomApp/Accessibility/AXUtilities.swift`、`Sources/TransomApp/Accessibility/AXObserverHub.swift`、`Sources/TransomApp/Accessibility/AXMenuStore.swift`、`Sources/TransomBridge/TransomBridge.c`、`Sources/TransomBridge/include/TransomBridge.h`。
- 画面追跡・描画・入力：`Sources/TransomApp/WindowServer/WindowServer.swift`、`Sources/TransomApp/WindowServer/FrameTracker.swift`、`Sources/TransomApp/Header/HeaderPanel.swift`、`Sources/TransomApp/Header/HeaderView.swift`、`Sources/TransomApp/Header/DragCoordinator.swift`、`Sources/TransomApp/Menu/MenuCoordinator.swift`。
- 共通ロジック：`Sources/TransomCore/Models.swift`、`Sources/TransomCore/Geometry.swift`、`Sources/TransomCore/HeaderLayout.swift`、`Sources/TransomCore/OperationPermit.swift`、`Sources/TransomCore/MaximizeHistory.swift`、`Sources/TransomCore/TitleBarGesture.swift`。
- 試験入口・検証アプリ：`scripts/verify.sh`、`scripts/run-regression-tests.py` の本番ソース組み立てと試験選択、`Tests/Regression/README.md`、`Sources/TransomLab/main.swift`。
- 検出・配置・表示の試験：`Tests/Regression/AccessibilityFixture.swift`、`Tests/Regression/AccessibilityTests.swift`、`Tests/Regression/ControllerTests.swift.in`、`Tests/Regression/GestureTests.swift`、`Tests/Regression/MenuTests.swift`、`Tests/TransomAppTests/HeaderViewTests.swift`、`Tests/TransomAppTests/TrackingTests.swift`、`Tests/TransomCoreTests/TransomCoreTests.swift`、`Tests/TransomCoreTests/GestureRegressionTests.swift`、`Tests/TransomCoreTests/MaximizeHistoryTests.swift`、`Tests/TransomCoreTests/PresenceRefreshTests.swift`。全CG取得・並び順修復・最終revealを実 `render` から通す自動試験は現行の組み立てに含まれない。
