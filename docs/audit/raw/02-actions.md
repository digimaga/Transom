# Transom の操作経路監査

2026-12-12。静的調査。実ウィンドウ操作とテスト実行は本メモの担当範囲外。テストはコードと照合し、過去の実機記録は日付・対象アプリ付きの根拠として扱う。

## 入口資料

- `README.md`、`docs/HANDOFF.md`、`docs/REVIEW.md`、`docs/VALIDATION.md`、`docs/ACCEPTANCE.md`、`git ls-files`。保護対象は正確な窓識別、アプリ別AXキュー、メニューの文脈再検証、書込みの一回性、取消後送信の抑止、明示された1枚だけの操作。
- `docs/REVIEW.md:7-10,54-59,73-82,139-151` の既知修正と受容済みの限界を現行ソースと突合する。実機での記録は主に TransomLab の過去の試行であり、現在の試行結果ではない。

## 操作経路の照合

- 表示・入力。`Sources/TransomApp/Header/HeaderPanel.swift:16-50` は非アクティブ・非キーのパネル。裏側の塗り帯は対象の直後に並べ、透明化・ビュー非表示で入力を止める。`Sources/TransomApp/App/AppController.swift:317-386,387-501` はCG側のPID・表示状態、AXスナップショットの世代・通常窓・鮮度から候補を作り、配置と順序を確認して表示する。ボタンのクロージャーは各パネルの固定 `WindowToken` を保持する。`Sources/TransomApp/Header/HeaderView.swift:14-32,58-102,135-220,236-287,324-342` が見出し・右クリック・ボタン・ダブルクリック・ドラッグを振り分ける。
- 対象とキュー。`Sources/TransomCore/Models.swift:3-16` のトークンはPID、processInstance、windowID、incarnation。`AppController.refreshApplications/retire/scan` (`Sources/TransomApp/App/AppController.swift:243-292`) はPIDごとの起動日時とワーカー世代、古い走査結果を照合する。`Sources/TransomApp/Accessibility/AXAppWorker.swift:28-61,74-160` はアプリ別シリアルキュー内で正確なIDと `CFEqual` により窓の世代を維持し、全体AXエラーでは一覧を消さない。確認成功した一覧から既知参照の存在を別途集計。`Sources/TransomCore/OperationPermit.swift:44-67` は未更新・1回不在を隠して2回不在で除去。`Sources/TransomApp/Accessibility/AXObserverHub.swift:11-30` はMainActorのrun loopで通知からPIDだけを取り出し、属性探索はワーカーへ。`Sources/TransomApp/App/RuntimeModels.swift:74-82` はメニュー追跡中もUI完了通知を配送する。
- 前面化。`Sources/TransomApp/Menu/MenuCoordinator.swift:32-51`、`Sources/TransomApp/Header/DragCoordinator.swift:42-58`、`Sources/TransomApp/App/AppController.swift:630-681` の `NSRunningApplication.activate` は成否を判断せず、`Sources/TransomApp/Accessibility/AXAppWorker.swift:156-237` が世代と正確なID→可能なら `AXFrontmost`→`AXRaise`→設定可能なら `AXMain`、`AXFocusedWindow` →正確なフォーカスと通常窓・最小化・全画面・シートを検証する。再ループはフォーカスの読取りのみ。前面PIDはAXを優先し、AX側で取得できない値の場合だけNSWorkspaceへ。AXが別PIDを明示した場合、NSWorkspaceで上書きしない。AX属性読み取り・タイムアウト・型判定は `Sources/TransomApp/Accessibility/AXUtilities.swift:6-62,77-133`。
- メニュー。`Sources/TransomApp/Accessibility/AXMenuStore.swift:39-94,144-243` がキャッシュ見出しの位置と名前を再確認し、ルート・子の各位置・参照・役割・名前を命令UUIDに保存する。取得前後で窓、前面PID、文書URL・タイトル、入力要素・選択範囲のうち公開される値を照合。`Sources/TransomApp/Menu/MenuCoordinator.swift:52-121` は表示・選択後に同じ要求か、対象が有効か、NSWorkspaceの前面PIDかを確認し、標準NSMenu項目からUUIDだけを受け取る。ショートカットは表示文字列。同 `AXMenuStore.swift:99-132` が文脈→元メニューバーと全経路→有効・AXPress→再度文脈→worker lifetime・`commitOnce`→AXPress。対象要素を名前で再検索しない。
- 最小化と閉じる。`Sources/TransomApp/App/AppController.swift:505-518` と `Sources/TransomApp/Accessibility/AXAppWorker.swift:280-305`。3秒の操作許可、正確な窓、通常窓・シート確認、その窓から取得したボタンのAXPress対応・有効性、`commitOnce`。背景窓も仕様上の対象。メニューと両ボタンは `.cannotComplete` を実行不明として区別し、再送しない。`Sources/TransomCore/OperationPermit.swift:5-25` はロックで期限・取消・一回消費を共有。送信済みIPCは取り消せない。
- 最大化・復元・空間確保。`Sources/TransomApp/App/AppController.swift:522-654,698,900-936`。通常／縦最大化は別の `Sources/TransomCore/MaximizeHistory.swift:3-23` を使い、AXとCGで確認した適用枠だけを成功時に保存する。縦復元だけなら現行の横位置・幅を保持。空間確保は右クリックの窓、またはTRを選んだ時点の前面アプリのフォーカス候補1枚。TRは前面化を書き込まず、ワーカーで一致を確認。`Sources/TransomCore/Geometry.swift:19-33,43-79` の配置を使う。`Sources/TransomApp/Accessibility/AXAppWorker.swift:307-383` は現状枠・設定可否・許可→拡大は位置／縮小はサイズを先に一回→AX・CGで受理枠を確認→再フォーカス、枠、許可→残りの一書込み→AX・CG再確認。中間失敗は巻き戻さない。
- ドラッグ。`Sources/TransomCore/TitleBarGesture.swift:22-54` は2クリック目だけ保留し、3pt以上の移動で元の座標からドラッグを開始。`Sources/TransomApp/Header/DragCoordinator.swift:7-20,36-91` は最新位置1件と実行中1件に制限。`Sources/TransomApp/Accessibility/AXAppWorker.swift:239-278` は毎回、世代・正確なID・フォーカス参照・前面PID。最初と定期の完全検証では通常窓・状態・設定可否も確認。副作用前に許可を再確認し、AXの受理枠を取得。バーの追従はAXの予告位置に依存せず `Sources/TransomApp/WindowServer/FrameTracker.swift:36-48` からCGを取得して `AppController.follow` に渡す。スクリーン所属と上端は `Sources/TransomApp/App/RuntimeModels.swift:84-104` と `Sources/TransomCore/Geometry.swift:19-33`。
- 取消。`Sources/TransomApp/App/AppController.swift:150-220,263-272,348-370,414-425,470,656-681` は前面PID変更、Space・ディスプレイ変更、スリープ、ログインセッション、無効化、権限の1秒周期確認、窓やワーカーの破棄で取り消す。取消対象は操作種別ごとに異なる。別途確認した各条件は以下に記載する。

## 指摘

### A-01 P1候補、現行コードで経路確定 — 遅い配置要求が次の同一アプリ操作に割り込む

- `Sources/TransomApp/App/AppController.swift:478-501,505-518,630-650,668-682`。アプリメニュー、タイトルのドラッグ、最小化・閉じる、前面化は古い `pendingActivation` を取り消すが、`reservePermit` を取り消さない。配置の前面化待ちが完了したとき、`reposition` は許可の参照と期限が有効なら `worker.reserve` を投入する。配置が1回目の書込み後にCG確認を待っている場合も、許可は維持される。
- 発生条件。窓Aで最大化を開始→Aの前面化が完了する前、または1段目のCG反映待ち中に、同じアプリのAのメニューかドラッグを始める。両操作でAが前面・フォーカスのまま、旧配置の期待枠にも一致すると、古い位置・サイズの書込みが進む。メニューへは `follow`／`render` の位置変化取消（同ファイル `335,424-425`）があり、表示できないか表示後に消える。ドラッグには `AXAppWorker.move` で期待枠検証がなく、旧枠を基点に位置だけ戻してサイズ変更を残す順序もある。別アプリの前面化なら `AppController.swift:162-170`、別同一アプリ窓が既にフォーカス済みなら `AXAppWorker.swift:174-196,312-319,334-340` の検証が後続書込みを拒否する。必要な時系列を現在のキューが排除していない。メニュー編集や保存の別窓転送を観測したという意味ではない。
- 修正案。今回より前の保留配置を取り消す入口を一箇所にし、少なくとも新規ドラッグとアプリメニューおよび前面化との交替で呼ぶ。別個の背景閉じる／最小化許可を一括で取り消さない。配置の古い完了コールバックは結果の通知・履歴更新から除外する。取消できるのは未送信分までで、適用済みの枠を巻き戻さない。回帰案は `Tests/Regression/ControllerTests.swift.in:454-488,536-645` の遅延可能なworkerを使い、同一PID・同一窓の新操作後に旧配置の許可が無効で新操作の許可は生きていること、`Tests/Regression/AccessibilityTests.swift:257-302` でCG確認中の取消後に2回目の書込みがないこと。実機での起きやすさは未確認。

### A-02 P1候補、欠けている判定を確認 — 操作可能なメニュー項目がサブメニューに変わっても実行側が押す

- `Sources/TransomApp/Accessibility/AXMenuStore.swift:178-230` の `AXMenuReader.readChildren` は `AXChildren`・`AXHasPopup` と展開結果を見て、子を持つ項目をAXPress可能な命令として登録しない。同ファイル `99-129` の `AXAppWorker.execute` は親から末端までの参照・位置・役割・タイトル、末端の有効性・AXPressを再確認する一方、その末端の子の有無・ポップアップ属性を再確認しない。
- 発生条件。NSMenu取得時にリーフだったAX項目が、選択までに同じ参照・`AXMenuItem` 役割・タイトル・有効性・AXPress対応のまま子を持つようになる。フォーカス・文書が同じなら実装は旧リーフの選択としてAXPressを送る。タイトル・役割・参照の差し替えや無効化なら既存検証で止まる。実アプリがこの変化中にAXPressを維持するか、何が起きるかは未確認。使用者が選んだコマンドの実行と、元アプリで親項目を押すことの意味が異なるため拒否が妥当。
- 修正案。作成と実行でリーフ条件を共有し、末端の子が検出された場合はstaleで停止する。明示的な属性未対応とAXエラーを区別する。`Tests/Regression/AccessibilityTests.swift:364-429` で既存リーフの参照と他属性を保って子を追加する場合と、`AXHasPopup` だけtrueにする遅延生成の場合を追加し、AXPressが0件で、静的リーフは1件であることを確認する。

### A-03 P2、現行コードで経路確定 — 古いメニューの実行完了が後続操作の状態表示を上書きする

- `Sources/TransomApp/Menu/MenuCoordinator.swift:88-93` の `request` 内実行完了コールバック。`requestID` が一致する場合だけ `cancel` するが、成功／失敗の `onStatus` は一致判定より前。`Sources/TransomApp/App/AppController.swift:106,865-880` のステータスとツールチップが更新され、遅かった古い操作が新しい操作の結果を上書きできる。
- 発生条件。旧メニュー実行を発行してから新しいメニューを要求し、旧完了のUI配送が遅れる。別アプリのワーカーなら完了順は逆転可能。旧実行の `commitOnce` と要求IDにより、旧応答が新メニューのAXPressを発行したり取り消したりはしない。
- 修正・回帰案。完了時に要求IDの一致を検証してから状態表示と状態破棄を行う。`Tests/Regression/MenuTests.swift:203-217` の旧完了再現は現行でも後続対象が保持されるだけを検査する。そこに状態表示を記録し、後続を表示後に旧成功／失敗を返して状態が変わらないことを検査する。送信済みの応答不明を利用者に知らせる必要がある場合は、新要求の状態を上書きしない通知の扱いを明確にする。

### A-04 P2、現行コードで経路確定 — 配置を一部変更した後も「操作しませんでした」と表示する

- `Sources/TransomApp/Accessibility/AXAppWorker.swift:307-366` の `reserve` は最初のサイズまたは位置を設定してからCG確認、再フォーカス検証、残りの設定、最終照合を行う。各段階で最初の書込みが済んだかを返さず、エラーをそのまま返す。`Sources/TransomApp/App/AppController.swift:541-550,581-590,615-622,923-934` も通常の失敗メッセージだけを表示する。`Sources/TransomApp/App/RuntimeModels.swift:48-61` で `.focusMismatch` は「対象ウィンドウのフォーカスを確認できないため、操作しませんでした。」となる。
- 発生条件。例えば拡大の位置更新または縮小のサイズ更新だけ成功し、その直後に対象アプリ内で別窓がフォーカスされ、第2段の `validateFocus` が失敗する。先行書込みが残った状態で、状態表示は変更がなかったように読める。どの段階であっても他窓を書き換えるわけではなく、部分結果を自動で反転することもない。第1書込みの `.cannotComplete` でも今回の実行状態を確定できず、再試行はない。非原子性自体は `docs/REVIEW.md:82,151` に既記載。
- 修正・回帰案。未送信、一部適用済み、送信結果不明を `reserve` の返り値または固定のエラー理由に反映し、使用者に実際の枠を確認してもらう。自動再試行とロールバックは追加しない。`Tests/Regression/AccessibilityTests.swift:294-300` は異PIDのCG照合でpositionだけ残ることを既に検査する。そこに故障した段階の返り値の検査を加え、同一アプリ内フォーカス変更で2回目を送らず、部分適用と表示する経路を検査する。

### A-05 P2候補、簡易経路の検証差を確認 — ドラッグ中に対象外になっても移動が続く場合がある

- `Sources/TransomApp/Header/DragCoordinator.swift:77-81` は完全確認の間に約0.25秒間の簡易移動を使う。`Sources/TransomApp/Accessibility/AXAppWorker.swift:242-254,263-273` の簡易確認はアプリと窓のフォーカス・参照・IDを毎回調べるが、モーダル・シート・最小化・全画面の確認を行わない。`Sources/TransomApp/App/AppController.swift:406-416,470,656-661` は一覧上は存在するが `valid` がfalseになった窓を隠す際にメニューを取り消す一方、パネルを除去する場合にしかその窓のドラッグを取り消さない。
- 発生条件。完全確認後、同一窓がAXFocusedWindowとして残る形でシートなどが現れ、簡易移動と対象外判定の両方が起きる。更新済みのスナップショットでバーが消えた後も、許可が残りフォーカスが同じなら簡易 `AXPosition` は送られる。対象アプリまたは窓のフォーカスが変わるケースは毎回の照合で止まり、次の完全検証が新しい状態を認識すれば止まる。キュー投入時刻を使うため0.25秒は書込み時点の厳密な期限ではない。シート表示中のAX応答と `AXPosition` の受理は実機未確認。
- 修正・回帰案。AXスナップショットに確認済みの操作禁止状態が出たときはそのトークンのドラッグ許可を取り消す。バーの見た目の一時的な非表示や座標変化だけを取消理由にしない。ワーカー側も安全確認頻度を現在の負荷条件と比較して決める。`Tests/Regression/AccessibilityTests.swift:237-255` の簡易移動fixtureはPID切替と取消しか見ない。完全確認後にモーダル化して同じ参照とPIDを返す対照と、次の完全確認での拒否を追加する。`Tests/Regression/ControllerTests.swift.in` の抽出対象に `render` の対象外処理を含めて許可取消を検査する。

### A-06 P2候補、対象照合の不足を確認 — 右クリックの除外だけが古いパネルのPIDから現在のアプリを選ぶ

- `Sources/TransomApp/Header/HeaderView.swift:148-170` は標準右クリックメニューで除外を提供し、`Sources/TransomApp/App/AppController.swift:500,945-954` の `exclude` はパネルのトークンを受け取るが `workers[token.pid]` の現在のbundle IDを使う。`worker(for:)` のprocessInstance照合（同ファイル `371-374`）を使わない。
- 発生条件。標準の右クリックメニューのコールバックが古いパネルに配送され、同じPIDに新しい別アプリのワーカーが入っている。右クリックメニューは `MenuCoordinator` 管理外で、`HeaderPanel.hide/close` が旧NSMenuも停止するかは実機未確認。古いビューがその時点で破棄されるか同じPIDが未登録なら起きない。実害は対応する新しいアプリの除外設定と追跡停止で、後から設定を戻せる。
- 修正・回帰案。`exclude` のbundle IDを `worker(for: token)` で取得する。正常トークンだけ運用設定を書き換え、同PID別processInstanceのトークンは設定にも `retire` にも進まないことをコントローラのfixtureで検査する。

### A-07 P2候補、ライブ判定の不足を確認 — 閉じる・最小化は待機中の全画面化・最小化を再検証しない

- `Sources/TransomApp/App/AppController.swift:378-386,505-511` で入口は `fullscreen/minimized` を含めて保存された対象情報を検証する。`Sources/TransomApp/Accessibility/AXAppWorker.swift:284-305` のAX書込み側は正確な窓・役割・サブロール・モーダルとシートを更新して調べるが、`AXFullScreen` と `AXMinimized` を読まない。同一PID・世代で窓の状態が変わると、CGで非表示になっても閉じる／最小化は継続する。
- 発生条件。通常窓でボタンをクリック後、別の経路でウィンドウが全画面化または最小化し、AXPress直前にもその標準ボタンが公開され、無効扱いにならない。WindowIDや参照の変化、AX側のボタン拒否、対象ワーカー退役では止まる。背景窓への明示的な操作とSpace移動をまたぐ許可維持は `docs/REVIEW.md:7,42,87` にある既存仕様。この指摘は背景やSpaceの変化ではなく、当該窓自体が対象外の状態へ変わる場合に限る。元OSのボタンの公開状態と実際の受理は未確認。
- 修正・回帰案。前面化を要求せずに確認できる窓状態の判定を `validateFocus` とボタン経路で共有し、全画面化・最小化時の押下抑止の仕様を明文化する。`Tests/Regression/AccessibilityTests.swift:165-183` に初回の対象チェック以降の状態変更を加え、同一IDの通常の背景窓は1件、対象外になった窓は0件を検査する。

### A-08 P2候補、対象を同定する値の差を確認 — NSApp.mainWindowを使うメニューの実行前にAXMainWindowを照合しない

- `Sources/TransomLab/main.swift:65-79,83-89` で検証保存・シートは `NSApp.mainWindow` を操作先とする。`Sources/TransomApp/Accessibility/AXAppWorker.swift:201-237` は設定可なら対象の `AXMain` を要求する。`validateFocus`（同 `174-196`）とメニューの作成・実行時の文脈（`Sources/TransomApp/Accessibility/AXMenuStore.swift:50-72,99-129`）は `AXFocusedWindow` を読むが、`AXMainWindow` や `AXMain` の値を再読しない。
- 発生条件。元アプリが、AX上で対象Aをフォーカス窓・別の窓Bをメイン窓として返し、メニューがBを対象とする。Aを選択した時点から直前までその報告が続く場合、現行の厳密なAXFocusedWindow照合を通り得る。既存のLabは正常系でメインとフォーカスの両方を同じ窓へ揃えて履歴の対象を確認している（`docs/VALIDATION.md:215-222`）。両者が分かれる通常窓の状態や実害は未確認。この前提の立証前に誤保存確定とはしない。
- 修正・回帰案。実アプリで区別が成立することを安全なテスト文書で確認し、読み取れるメイン窓が明示的に別窓なら文脈依存メニューの拒否を検討する。アプリごとの互換性と未公開の場合の動作も確認する。`Tests/Regression/AccessibilityTests.swift:379-429` に同じフォーカス・異なるメインの値を渡し、送信抑止または仕様で許容する条件を確認する。

## 追加確認と留保

- A-03に関して `docs/VALIDATION.md:62` は、古い実行完了の表示通知を従来方針として維持した旨を明記する。表示上書きの経路はコードで確定するが、今回の新規不具合一覧に含める場合は、過去の承知済み判断を再評価する設計課題として扱う。
- `AXAppWorker.focus` は最初に正確な窓を解決するが、最新の通常窓・モーダル・シート判定は `AXFrontmost`／`AXRaise`／`AXMain`／`AXFocusedWindow` の後に行う（`Sources/TransomApp/Accessibility/AXAppWorker.swift:203-231`）。適格性が変わった場合にも前面化だけ先行し得る。最終操作へのゲートはその後にあり、閉じる／保存を勝手に実行する経路にはならない。前面化自体に必要な副作用と最新の適格性を判定する処理の順序を検討する価値がある。
- シートは `AXSheets` に現れない場合に `AXChildren` の先頭16件だけを見る（`Sources/TransomApp/Accessibility/AXUtilities.swift:46-52`）。17件目以降にしか存在しない場合に誤って正常扱いすることは関数から分かるが、実アプリでの並び順と該当条件は未確認。`Tests/Regression/AccessibilityFixture.swift:147-151` は `hasSheet` を真偽値で置換し、この先頭制約とAX値不在／エラー差を検証しない。
- `Sources/TransomApp/WindowServer/WindowServer.swift:108-124` の順序修復は所属PIDを `read` で取得するが、成功の再照合は対象IDと周囲の順序のみ。`Sources/TransomApp/App/AppController.swift:406-416,459-464` は前のスナップショットでPID・レイヤー等を確認し、順序修復の戻り値ではその時点のPID等を再確認せずに表示する。順序修復中のID再利用や枠変更を含む再現は未確認。後続の操作入口には `valid` とワーカーの正確な対象照合がある。表示・追従側を担当する監査との重複候補。
- `mouseUp` が非表示になったビューに届かない場合を `docs/REVIEW.md:42` が未検証候補として記録している。実 `DragCoordinator` は `ended` を受け取らない場合、操作が来ないままの許可切れを監視してセッションを破棄する処理がない（`Sources/TransomApp/Header/DragCoordinator.swift:36-41,60-91`、`Sources/TransomApp/App/AppController.swift:204-220`）。この条件で `drag.target != nil` が続き、高周期追跡が継続する可能性。`Tests/Regression/GestureTests.swift:31-39`、`Tests/TransomAppTests/HeaderViewTests.swift:124-133` はmouseUpを直接呼び、実OS配送の可否は確認していない。
- `docs/REVIEW.md:18-20,149,151` の大量配列・文字列・他PID参照・AXの非原子性は既知の制限。実AXが他PIDの操作可能要素を返すことや、実ウィンドウIDの再利用でCFEqualが同値になる条件は確認していない。

## 既存テストの対応範囲

|確認したパス|確認した観点と限界|
|---|---|
|`Tests/Regression/AccessibilityTests.swift`、`Tests/Regression/AccessibilityFixture.swift`|正確な窓・世代・状態・前面PID、読取中取消、AXPressの成功・失敗・不明後の一回性、二段階配置とCG確認、存在更新、メニュー文脈、共通run loopモード。AX属性・書込み・CGはfixture。`actionCases` が直接使うのは閉じるだけで、同じfixture参照を両ボタン属性に設定するため、最小化の選択先の誤りを単独検出しない (`42-47,67-71,165-182`)。|
|`Tests/Regression/ControllerTests.swift.in`|追跡・所有PID・ドラッグ完了のCG枠、通常／縦最大化の履歴、指定窓以外への不作用、旧完了、前面化要求の取消と明示的な背景ボタンの許可維持。本番 `makePanel`・`render`・`DragCoordinator` 実体はこのfixtureを通らない。`completionCases:454-488` は旧コールバックの影響を検査し、同一PID・同一窓で保留配置と別操作が競合した際のAX書込み順は検査しない。|
|`Tests/Regression/MenuTests.swift`|選択後の実行順、Esc相当、前面・枠・対象の変化、popup再入、旧応答、無効・子項目表示。標準NSMenuと元アプリへの実行はfixture。指摘A-02のAXツリー更新はここではなくAX側。|
|`Tests/Regression/GestureTests.swift`、`Tests/TransomAppTests/HeaderViewTests.swift`|実HeaderView上の3ボタンのコールバック、見出しの省略領域、上端の縦最大化と通常の分岐、mouseDown時の座標、非表示後のmouseUpを直接配送。実OSの入力配送・DragCoordinator実体には到達しない。|
|`Tests/TransomCoreTests/TransomCoreTests.swift`、`Tests/TransomCoreTests/GestureRegressionTests.swift`、`Tests/TransomCoreTests/MaximizeHistoryTests.swift`、`Tests/TransomCoreTests/PresenceRefreshTests.swift`|座標の上端制約・画面選択・負座標、一回実行と期限・取消、同名と別世代、ドラッグと3クリック、通常／縦履歴、存在／鮮度の純粋ロジック。|
|`Tests/Regression/README.md`、`docs/TEST_AUDIT.md`、`scripts/run-regression-tests.py:17-42,117-154,190-231`|本番ソース抽出、差し替え境界、保護される仕様。テスト実行は親の担当であり、ここではコードを読んだ。使用者のウィンドウと実AX IPCには触れていない。|

補足で読んだパスは `docs/ARCHITECTURE.md`、`Sources/TransomApp/main.swift`（起動・終了とアクセサリアプリ）、`Sources/TransomBridge/TransomBridge.c` と `Sources/TransomBridge/include/TransomBridge.h`（正確なIDを返すC境界と公開CGの一覧）、`Sources/TransomLab/main.swift`（同名窓、コピー／保存／シートの実動先）、`Resources/en.lproj/Localizable.strings`（部分失敗のフォーカス文言）。現在のHEADは `19141e54561887a4a2d8f3b90e9235889aed29cc`。書き込みは本メモのみ。
