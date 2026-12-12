# Transomのテスト改善台帳

対象は現行テストで製品の退行を識別できるか。各項目の根拠は [独立照合メモ](raw/07-test-check.md) に記録する。通常の実行入口は `bash scripts/verify.sh`。親担当の実測はSwiftPM 61件／13 suite、AX 108/108、Controller 82/82、Menu 6/6、Gesture 2/2、Shell 2/2。調査担当はソースとアサーションを照合した。工数は将来の改修・検証の目安で、実機の日程を含まない。「確定」は現在のテストの観測範囲から確認できた欠落を含む。

<a id="t-01"></a>
## T-01 AXの対象照合とボタン別の宛先を観測する
高 / P1 / 確定 / 中 / 新規・未対応

- 根拠・関連　[AXAppWorker.swift](../../Sources/TransomApp/Accessibility/AXAppWorker.swift) 169–236行の `frontmostPID/validateFocus/focus`、284–304行の `pressWindowButton`。[AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift) 23–75、123–182、220–226、237–255行。[AccessibilityFixture.swift](../../Tests/Regression/AccessibilityFixture.swift) 84–86、133–136、156–158行。01の論点2・6。B-03のシート検出実装は製品側の項目に帰属する。
- 期待・現状・原因　兄弟窓から正しい窓に切り替わり、実行したボタンと窓の組だけへ押下が届く。正常focusは既に対象を指し、setは状態を変えない。close/minimizeは同一参照で、closeしか呼ばず総押下数を数える。前面PIDでAXの値なしとthrowを区別する入力もない。
- 反例・影響　AXMainの省略やclose属性への固定を検出できず、フォーカス移行の失敗や違うボタンの押下がすり抜け得る。AXの異PID拒否、異なるAX参照・世代の拒否、取消と一回性は既に観測している。静的照合済み。実AXの前面化、未保存確認は受入P0-04、P1-16の対象。
- 改修・完了条件　2窓4ボタンに別参照を割り当て、属性・値・対象・順序を記録する。AXMainだけ書込可の場合も成功し、切替失敗時は拒否する。close／minimizeの対象各1回、非選択3参照は各0回。Workspace一致のもとAX nil／異PID／throwで許可／拒否／拒否、簡易moveではwrite 1／0／0をassertする。既存の取消時0件と不明応答の再送禁止を維持し、各ガードの除去で対応assertが失敗する。
- 工数・依存　半日〜1日。偽の状態遷移が本番の照合を先回りするリスクがある。試験の共通AX fixtureを変更するためT-02・T-03の同時編集は避ける。T-06とは並行可。

<a id="t-02"></a>
## T-02 AX多段メニューと押下直前の再照合を検査する
高 / P1 / 確定 / 中 / 新規・未対応

- 根拠・関連　[AXMenuStore.swift](../../Sources/TransomApp/Accessibility/AXMenuStore.swift) 74–129、144–241行の `prepareMenu/execute/readChildren`。[AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift) 364–447行の `menuCases`。[MenuTests.swift](../../Tests/Regression/MenuTests.swift) 219–250行の `testMenuSafetyAndNestedCommand`。01の論点4。B-02は動的リーフの製品判定、B-05は見出し取得と走査の期限配分を所有する。
- 期待・現状・原因　AX階層から作ったコマンドが同じ位置・参照・属性へ結び付く。AX側はFile直下のSaveだけ、表示側は与えたMenuEntryから選ぶ。既存のフォーカス・文書等の事前変更は最初の文脈チェックで止まる。根や経路、役割、名称、有効性の変化はその後の別の検査が拒否する。深い経路、打切り境界、見出し不一致からの再取得、最後の文脈チェックを独立して観測しない。
- 反例・影響　最後の文脈チェックを省いても既存の文脈の事前変更は最初で検出される。深さや件数ガードが壊れても単純木には影響がない。異なる葉の実行や、長いメニューでの打切り表示の欠落を検出できない。静的照合済み。実アプリの再生成と標準NSMenuの操作は受入P0-09/10、P1-10/11が必要。
- 改修・完了条件　多段コンテナと同名別参照、深度8/9の入口、499/500/501件の有限木で境界と通知、コマンドUUID、宛先を観測する。総ノード数と登録葉数を別に数え、500番目の葉の扱いは契約確定後に固定する。見出しの索引／タイトル不一致はセッションなし・次の走査で再取得。最終葉読取り中の文書／選択変更、permit取消を独立させ、陽性対照1回・拒否0回・応答不明時の再送0回を確認する。
- 工数・依存　1〜2日。件数境界と時間予算を混ぜると結果が負荷に依存する。T-01・T-03とAX fixtureを順次編集する。B-02で決めた動的リーフの条件は同じ試験へ足し、同じ製品修正を重ねて見積もらない。

<a id="t-03"></a>
## T-03 二段配置の途中で画面上の枠が反映されるまで待つ
高 / P1 / 確定 / 中 / 新規・未対応

- 根拠・関連　[AXAppWorker.swift](../../Sources/TransomApp/Accessibility/AXAppWorker.swift) 307–383行の `reserve/awaitPlacement`。[AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift) 257–301行。[AccessibilityFixture.swift](../../Tests/Regression/AccessibilityFixture.swift) 159–173、194–201行。01の論点1。B-01の操作競合とB-07の部分適用の通知は別の製品修正。
- 期待・現状・原因　第一段のAX読戻しにCG枠が追いつくまでは、第二段を送らない。既存の入力は両枠を単一変数から即時に読み、拡大／縮小の順、正確なID、異PID拒否、補正後の枠だけを区別する。
- 反例・影響　CG照会と所有PID確認を残し、枠一致だけを常時許可すると正常fixtureは通る。実画面で中間位置のまま第二段を送った場合、サイズが制約で切り詰められ得る。静的照合済み。実AXとCGの反映遅れは受入P1-04、P1-16で観測する。
- 改修・完了条件　AX枠とCG枠を独立させ、第一段の旧CG枠ではwrite 1、反映後に2、途中取消は1のまま失敗完了1回。第二段のCG遅延中は成功完了0回、反映後1回。各段の宛先、拡大と縮小の順、再送なしを保つ。枠ガードを抜く仮変更で順序のassertが落ちる。
- 工数・依存　半日〜1日。壁時計の固定sleepを合否に使うと不安定になるため、読取りイベントで切り替える。T-01・T-02とはfixture編集を順次実施。B-01・B-07の製品仕様が変わる場合は同じ再現条件を共有できる。

<a id="t-04"></a>
## T-04 描画・CGの読取り順とドラッグの送信を接続して検査する
高 / P1 / 確定 / 大 / 新規・未対応

- 根拠・関連　[AppController.swift](../../Sources/TransomApp/App/AppController.swift) 387–500行の `render/makePanel`。[WindowServer.swift](../../Sources/TransomApp/WindowServer/WindowServer.swift) 69–125行の `read/describe/order`。[FrameTracker.swift](../../Sources/TransomApp/WindowServer/FrameTracker.swift) 41–47行の `sample`。[DragCoordinator.swift](../../Sources/TransomApp/Header/DragCoordinator.swift) 42–90行の `begin/moved/ended/pump`。[ControllerTests.swift.in](../../Tests/Regression/ControllerTests.swift.in) 103–107、153–176、287–364行。01の論点5・8・9。B-03シート、B-04CG再照合、B-06空間確保は製品修正。
- 期待・現状・原因　安全な背面順と有効な対象・余白を確認して初めてバーを表示し、窓の枠は画面上の情報へ追従する。flushは対象読取り前、ドラッグは一度に1件。現行のControllerはrenderとドラッグを代役へ差し替え、flush回数とdescribeを別に記録する。Coreの並び順判定は合成データ、ビュー試験はコールバックまでを観測する。
- 反例・影響　renderから空間・シートの拒否を外す、flushをdescribe後へ移す、処理中に複数moveを送る変更はいずれも現行の各観測で識別できない。固定値だけで古い画面枠や入力妨害の退行を見逃し得る。静的照合済み。実CG一覧、相対順序、クリック到達と実ポインタは実機受入に残る。
- 改修・完了条件　通常／余白不足／シート／再照合失敗でパネル位置・透明度・入力領域の表示とAX書込ゼロを観測する。CG取得には単一イベント列を設け、各対象IDのdescribeより前のflushをassertする。遅延したmove中に複数座標を渡しても同時に1件、完了後に最新座標だけ1件、end後に終了、旧完了に対する新セッションの状態変化ゼロを実コーディネーターで検査する。実受入P0-03/05/11、P1-01/02/03では前後順と正しいクリック到達を記録する。
- 工数・依存　2〜4日と実機枠の別途確保。代役で描画の安全判定そのものを上書きするリスクがあるため、本番コードを通す境界をレビューする。B-03/B-04/B-06の受入期待を共有し、実装単体の試験を重複計上しない。Controller共通fixtureを編集する場合はT-05と順次作業。T-03のAX枠待ちとは並行可。

<a id="t-05"></a>
## T-05 走査失敗からの復帰と不在履歴を検査する
中 / P2 / 確定 / 中 / 新規・未対応

- 根拠・関連　[AppController.swift](../../Sources/TransomApp/App/AppController.swift) 274–292、378–385行の `scan/valid`。[ControllerTests.swift.in](../../Tests/Regression/ControllerTests.swift.in) 490–519行。[AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift) 320–361行。[OperationPermit.swift](../../Sources/TransomCore/OperationPermit.swift) 48–65行の `PresenceTracker.reconcile`、[PresenceRefreshTests.swift](../../Tests/TransomCoreTests/PresenceRefreshTests.swift) 30–42行。01の論点3・7。B-05は走査を遅らせる製品側の期限配分。
- 期待・現状・原因　失敗では表示候補を保持して隠し、現workerの正常結果で交換して復帰する。不明な一覧は不在回数を増減しない。Controller試験の成功値は旧workerか別instanceだけで、履歴試験の不明は明示復帰で上書きされる。
- 反例・影響　正常時のsnapshot／hidden代入やfailed解除を外しても現行試験は成功し得る。nil時に回数を0へ戻す仮変更も見逃す。表示されるべき窓が復帰しない、消えた窓の追跡が長引く場合に影響する。静的照合済み。実アプリの通信回復・パネル復帰はP0-12、P1-05/13の観測範囲。
- 改修・完了条件　同じworkerで失敗→新しいsnapshotとhiddenを含む成功を送り、両値の交換、failed/scanning解除、render 1回、旧対象と非表示対象の拒否、新しい有効対象の許可を確認する。Coreの不在→nil→不在、workerの不在→一覧失敗→不在で最後だけ除去し、明示復帰を挟む対照では除去しない。既存の旧worker・異instance・連続不在・復帰試験を維持する。
- 工数・依存　半日。古いmetadataやテスト開始時の保持値による偽失敗に注意し、許可対照の観測時刻を揃える。T-04と同じController fixtureを編集する場合は順次実施。Coreの追補は独立して作業できる。

<a id="t-06"></a>
## T-06 TR設定の保存と再起動後の反映を検査する
中 / P2 / 確定 / 中 / 新規・未対応

- 根拠・関連　[AppController.swift](../../Sources/TransomApp/App/AppController.swift) 82–103行の `start/excluded`、243–260行の `refreshApplications`、767–852行の外観操作、882–886行の有効化、937–1006行の除外とログイン項目。[HeaderViewTests.swift](../../Tests/TransomAppTests/HeaderViewTests.swift) 39–56、136–158行。01の論点10。B-06の空間境界は製品側。
- 期待・現状・原因　TRで変更した外観・高さ・除外は現在のバーへ反映し、再起動後も読める。ログイン項目はOS側の登録状態を表示する。ビュー試験は外観値を直接渡し、Controller隔離回帰は設定入口を抽出しない。
- 反例・影響　高さの保存キーだけを変える、除外解除で走査を促す状態更新を消す、登録の承認待ちをチェック済み扱いにする変更は隔離試験で区別できない。以前の値に戻る、解除してもバーが戻らない、登録状態を誤解する場合に影響する。静的照合済み。実ユーザー領域とOS登録および再ログインは未操作。
- 改修・完了条件　専用設定領域で既定値、範囲外の高さ／線幅、既存保存形式の色、メニュー操作後のキー・表示・ドラッグ高さ、新しいControllerでの値をassertする。除外中・解除後の次の走査で対象だけ非表示／復帰し別アプリは不変。ログイン項目の未登録・有効・許可待ち・失敗時のチェックと通知を代役で観測し、実設定への変更はゼロ。保存または読み戻しの配線を切る反例で対応assertを落とす。
- 工数・依存　1〜2日。標準UserDefaultsや実SMAppServiceに触れると環境に副作用を残すため、保存領域とサービス境界を明示する。設定領域の試験はT-01・T-03と並行可。既存のビュー結線はT-04と共有し、T-06は設定入出力を対象とする。

<a id="t-07"></a>
## T-07 重複候補を整理して固有の観測を残す
低 / P3 / 確定 / 小 / 新規・未対応

- 根拠・関連　[TrackingTests.swift](../../Tests/TransomAppTests/TrackingTests.swift) 47–71行と[ControllerTests.swift.in](../../Tests/Regression/ControllerTests.swift.in) 287–325行の `trackerCases`。[MaximizeHistoryTests.swift](../../Tests/TransomCoreTests/MaximizeHistoryTests.swift) 25–32行とController 396–422行の `placementCases`。[TransomCoreTests.swift](../../Tests/TransomCoreTests/TransomCoreTests.swift) 17–23行の `testNoSpaceMeansNoOverlayAndNoMutation`。01の「重複で整理できる範囲」。
- 期待・現状・原因　手入れを省ける同一観測だけを減らし、どの入口で検出するかを維持する。実FrameTrackerの先頭・二重start・再開と、最大化履歴の合成は複数層に類似のassertがある。値型の入力y再確認には別の副作用観測がない。
- 反例・影響　Trackingの2件を削るとSwiftPM単独の信号と二重stopの明示比較、合成履歴を削るとLinux／SwiftPM単独の合成検査を失う。Core layoutと実HeaderView、MenuCoordinator、AX階層の観測も入力と故障箇所が異なる。静的に入力とassertを比較した。整理後に意図した退行が失敗することは未実施。
- 改修・完了条件　値型yの再確認のみ削除候補とし、2種類の空間不足でnilは維持する。Trackingを集約する場合は二重stopを移管し、通常verifyで即時・二重start・再開・停止がそれぞれ壊れると失敗することを示す。SwiftPM単独の信号を要する間は保持する。Linux／SwiftPMの合成対照、補正済み枠、横変更を保つ縦復元、ビューとAXの独立観測は維持する。
- 工数・依存　1〜3時間。わずかな重複削減で単独入口の検出力が落ちるリスクがある。Trackingの整理はT-04の時系列試験が先。ケースの移管・改名時はT-08の母集団を同じ変更で更新する。同じ観測の追加は各担当に一度だけ計上する。

<a id="t-08"></a>
## T-08 実行したケースの固定一覧を照合して欠落を検出する
中 / P2 / 確定 / 中 / 新規・未対応

- 根拠・関連　[verify.sh](../../scripts/verify.sh) 7–22行と[Package.swift](../../Package.swift) 4–23行。[run-regression-tests.py](../../scripts/run-regression-tests.py) 45–52、60–114、176–188、225–231行。[AccessibilityTests.swift](../../Tests/Regression/AccessibilityTests.swift) 15–21、451–466行、[ControllerTests.swift.in](../../Tests/Regression/ControllerTests.swift.in) 236–240、650–662行、[MenuTests.swift](../../Tests/Regression/MenuTests.swift) 253–262行、[GestureTests.swift](../../Tests/Regression/GestureTests.swift) 12–43行。親の実測値は冒頭。
- 期待・現状・原因　意図した試験が各1回完了したことを、実行側とは独立した期待と比較する。runnerは失敗のexit・結果未出力・ゼロ・passed不一致を検出する。AX/Controllerの件数はcheck実行で加算。Menuは固定の6/6を印字。Shellは各条件のコマンドを比較する一方、固定の2/2を印字しSwift群の件数ガードを経ない。Gestureは実績2を固定totalと比較する。
- 反例・影響　AX/Controllerのmainからグループ呼出しを消すとpassedとtotalが同時に減る。Menuの本体呼出しを消しても6/6が出る。検査が落ちたままverify成功扱いになり得る。静的照合済み。欠落を注入した実行は未実施。
- 改修・完了条件　各隔離群で完了したケース識別子を出し、独立した固定一覧・一意性・件数と照合する。AX/Controllerの測定済みassert数は基準として据え、条件付きassertを含む集計とケース一覧を混同しない。SwiftPMもmacOS／Linux別の名前と件数を照合。呼出し省略、重複と欠落の相殺、偽の固定summary、0件の各対照でverifyが失敗し、意図した増減だけを一覧の差分で追える。
- 工数・依存　半日〜1日。件数しか固定しないと同数の入替を見逃す。追加・削除のたびに意図と一覧を同時に更新する。設計はT-01〜T-07と並行可。共通runnerと一覧の最終反映は、それらの試験変更を取り込む順に行う。
