# 技術的負債台帳

<a id="d-01"></a>
## D-01 旧非公開順序APIと診断の契約を整理する
中 / P2 / 確定 / 中 / 新規・未対応

- 根拠と関連。 `Sources/TransomBridge/TransomBridge.c:7–84` と `include/TransomBridge.h:10–22`、`Sources/TransomApp/WindowServer/WindowServer.swift:55–65,113–124`、`main.swift:18–20`、`App/AppController.swift:1014–1031`。関連はAR-02、B-04。
- 期待と現状。診断値から実際の順序経路を判別できるようにする。描画は公開 `order(.below, relativeTo:)` とCG再照合を使う。旧 `WBOrderAboveWindow/WBLastOrderCGError` にリポジトリ内の呼出しは見つからず、現在の描画から旧失敗数・無効フラグを更新する箇所もない。ただしロードと能力検出は実行され、CLIとクリップボード診断に値が出る。
- 反例と影響。`private-relative-ordering=true` はシンボル解決であり、前面用経路が現行の背面表示で使われた証拠にはならない。JSONの0とfalseを運用中の測定値と解釈すると切り分けを誤る。公開Cヘッダー・文書化済みCLI・JSONから無条件に削ると外部利用への影響があり得る。
- 実施確認と限界。Sources、Tests、scripts、README／HANDOFF、公開ヘッダーとPackage.swiftの製品定義を静的照合した。Bridgeには独立配布の製品定義が見つからず、CLIと診断はユーザーから観測できる。外部スクリプトの利用は今回確認していない。過去にmacOS 26で旧APIの失敗を記録（`docs/VALIDATION.md` 2026-09-17）。
- 修正と効果。まず現行の順序方式を診断に明示し、旧能力と固定値に互換用の意味を定義する。旧キーを廃止する時期を決めてから、未呼出しのC関数、SkyLightのハンドル・シンボル、旧カウンタを一緒に撤去し、CLI／JSONとHANDOFFを更新する。正確なAX IDの能力検出と公開CG ID取得ラッパーを維持する。
- 工数・リスク・順序。互換方針を除く実装と確認で1〜2人日。CLI／JSON利用者とCシンボルの互換が主なリスク。AR-02との実装統合は順序コードを同時に触らず、R-02／R-03とは並行可。
- 回帰と完了条件。verifyと両バンドルのビルド、`--capabilities` の合意済みキー・数値、TR診断のJSON読戻し、P0-03／05の公開背面順序を確認。正確なIDを取得できない条件で表示・操作が停止し、診断に文書名等を含めないことを確認する。

<a id="d-02"></a>
## D-02 利用先が限られる状態と配置の前提を整理する
低 / P3 / 確定 / 中 / 新規・未対応

- 根拠と関連。`App/RuntimeModels.swift:12–32` の `WindowSnapshot.frame/bundleIdentifier` と `ApplicationScan.complete`、`Accessibility/AXAppWorker.swift:117–153,162–195,235`、`App/AppController.swift:274–292,945–947`、`TransomCore/Models.swift:80–88`。関連はB-02、B-03、B-05、AR-02、T-04。
- 期待と現状。実際に判断へ入る値と将来の保守・テスト用メタデータの用途を明示する。スナップショットのframeとbundleIdentifierは構築後の製品読出しが見当たらない。completeは本番のscan完了処理で消費せず、`Tests/Regression/AccessibilityTests.swift:325–337` が部分取得を検出する。Core公開 `PreparedMenu.target/truncated` の製品読出しは見当たらない。
- 反例と影響。AXのframeローカル値は対象サイズ判定に必要で、表示・明示配置はCG枠を使う。除外は `ApplicationDescriptor.bundleIdentifier` を使用する。completeを表示・retireに流用すると別窓の部分取得失敗を全体失敗へ広げる。 `lastFocusMismatch` は期限切れログで読まれる。menu側の `AXMenuSession.target` と省略通知の `entries` は現役。外部のCore利用範囲は今回の照合からは分からない。
- 実施確認と限界。生成箇所、`HeaderView.update`（264–289）、`MenuCoordinator.request`（35–91）、`AXMenuStore.prepareMenu/execute`（74–105）、App起動時の除外を静的に照合した。Coreの公開型とAppの内部型を識別した。追加の実測や外部利用調査は今回行っていない。
- 周辺の候補。`HeaderPanel.token`（5,17）は格納のみで、現在もControllerの辞書とコールバックが対象を保証する。`ServerSnapshot.windows` は `TrackingTests.swift:13,26` が順序・重複IDを検査する。 `DragCoordinator.swift:87` が渡すAX枠をAppControllerの唯一の製品コールバック（119行）は使わずCGを再読するが、`AXAppWorker.swift:272–277` のAX枠読取失敗はドラッグ停止に関わる。引数を整理する場合も、失敗の意味とCG優先を維持する。複数画面の座標原点（`RuntimeModels.swift:84–104`）とTimeIntervalの240Hz設定（`FrameTracker.swift:17–27`）は現在消費される前提。変更の判断にはT-04の複数画面・追従の実測が必要。
- 修正と効果。最初の整理はApp内部のスナップショットで読まれない2項目に限る。fixtureの初期化を同じ差分で更新し、AX適格性とCG配置の入力は維持する。completeは部分取得の有用な検証値として維持する。将来削る場合はhidden、incarnation、一覧の成功と失敗、2回不在での除去という観測可能な契約を先に試験で担保する。Core公開項目は用途を文書化し、公開契約の変更として判断する。
- 工数・リスク・順序。内部2項目の整理に0.5〜1人日。completeやCore公開面を含める場合は1〜2人日以上を別に見積もる。AR-02／B-03の入力モデル変更と同時に行わず、R-02／D-01とは並行可。
- 回帰と完了条件。verifyのAppテスト・AX／Controller／Menu群でタイトルと見出し、除外対象、AXとCGの枠の役割、部分取得と消失、同じIDの新世代、対象別のメニュー有効性を確認する。公開シグネチャ、ログとクリップボード診断のデータ範囲が維持されることを確認する。
