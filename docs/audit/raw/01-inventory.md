# Transom の追跡ファイル一覧

この一覧は調査着手時の `git ls-files -z` に基づく。対象のHEADは `19141e5`。列挙した61件を `git ls-files -z` と照合し、欠落・重複がないことを確認した。

## 要件と通常の実行経路

- [README.md](../../../README.md) は通常の macOS ウィンドウの外側に操作バーを出し、元のメニュー・ツールバー・ウィンドウボタンを残す方針を説明する。メニューバーの TR から有効化と権限設定を行う。
- `Sources/TransomApp/main.swift:7-15` から `AppController.start` が起動し、`scan(pid:)` がAccessibilityのアプリ別ワーカーで候補窓を照合する。`AppController.render` はWindowServerの表示情報を合わせ、対象に空間があるときにHeaderPanelを表示する。パネルのクリック・ドラッグ・メニューは `makePanel` が結び、各操作が要求する正確な識別・フォーカス照合・OperationPermitの許可を使う。
- `Package.swift:4-23` が本体・Core・Lab・SwiftPMテストを定義する。`scripts/verify.sh:5-22` がmacOSの製品ビルド・SwiftPM・隔離回帰をつなぎ、`.github/workflows/macos.yml:10-17` がCIで同入口を実行して開発用バンドルを作る。Labの同名窓・保存・シートは手動受入の入口を提供する。
- [HANDOFF.md](../../HANDOFF.md) の冒頭は Linux 作成時の情報に日付付き記録への案内を添える。検証手順は `scripts/verify.sh` と `scripts/build-app.sh`、同名2窓の実機検証には `--lab` を使う。
- [REVIEW.md](../../REVIEW.md) は過去の変更と残る制約、[VALIDATION.md](../../VALIDATION.md) は日付・環境ごとの確認、[ACCEPTANCE.md](../../ACCEPTANCE.md) は実機シナリオを記録する。コンパイル、疑似入力による回帰、実ウィンドウでの動作は別々に確認されている。

## 追跡ファイル（61件）

### ルートと CI（10件）

- `.github/workflows/macos.yml`
- `.gitignore`
- `AGENTS.md`
- `BUILD_STATUS.json`
- `CONTRIBUTING.md`
- `LICENSE`
- `MANIFEST.sha256`
- `Package.swift`
- `README.ja.md`
- `README.md`

### アプリのバンドル設定・ローカライズ素材（3件）

- `Resources/Info.plist`
- `Resources/LabInfo.plist`
- `Resources/en.lproj/Localizable.strings`

### 本番アプリ起動・制御／単一の状態管理（3件）

- `Sources/TransomApp/App/AppController.swift`
- `Sources/TransomApp/App/RuntimeModels.swift`
- `Sources/TransomApp/main.swift`

### Accessibility 読み書き・アプリ別キュー・監視（4件）

- `Sources/TransomApp/Accessibility/AXAppWorker.swift`
- `Sources/TransomApp/Accessibility/AXMenuStore.swift`
- `Sources/TransomApp/Accessibility/AXObserverHub.swift`
- `Sources/TransomApp/Accessibility/AXUtilities.swift`

### 外付けバー表示・ドラッグ・メニュー（4件）

- `Sources/TransomApp/Header/DragCoordinator.swift`
- `Sources/TransomApp/Header/HeaderPanel.swift`
- `Sources/TransomApp/Header/HeaderView.swift`
- `Sources/TransomApp/Menu/MenuCoordinator.swift`

### WindowServer の座標・順序・高速追跡（2件）

- `Sources/TransomApp/WindowServer/FrameTracker.swift`
- `Sources/TransomApp/WindowServer/WindowServer.swift`

### C ブリッジと非公開APIの境界（2件）

- `Sources/TransomBridge/TransomBridge.c`
- `Sources/TransomBridge/include/TransomBridge.h`

### 共通ロジック（ウィンドウ識別・操作許可・幾何・履歴）（6件）

- `Sources/TransomCore/Geometry.swift`
- `Sources/TransomCore/HeaderLayout.swift`
- `Sources/TransomCore/MaximizeHistory.swift`
- `Sources/TransomCore/Models.swift`
- `Sources/TransomCore/OperationPermit.swift`
- `Sources/TransomCore/TitleBarGesture.swift`

### 手動受入用アプリ（1件）

- `Sources/TransomLab/main.swift`

### SwiftPM テスト（Core と macOS AppKit）（6件）

- `Tests/TransomAppTests/HeaderViewTests.swift`
- `Tests/TransomAppTests/TrackingTests.swift`
- `Tests/TransomCoreTests/GestureRegressionTests.swift`
- `Tests/TransomCoreTests/MaximizeHistoryTests.swift`
- `Tests/TransomCoreTests/PresenceRefreshTests.swift`
- `Tests/TransomCoreTests/TransomCoreTests.swift`

### 隔離回帰テストとテスト専用置換（6件）

- `Tests/Regression/AccessibilityFixture.swift`
- `Tests/Regression/AccessibilityTests.swift`
- `Tests/Regression/ControllerTests.swift.in`
- `Tests/Regression/GestureTests.swift`
- `Tests/Regression/MenuTests.swift`
- `Tests/Regression/README.md`

### 設計・監査・受入・過去の実行証跡・画像（10件）

- `docs/ACCEPTANCE.md`
- `docs/ARCHITECTURE.md`
- `docs/HANDOFF.md`
- `docs/REVIEW.md`
- `docs/SOURCES.md`
- `docs/TEST_AUDIT.md`
- `docs/VALIDATION.md`
- `docs/images/transom-safari-reference.png`
- `docs/test-results-core.txt`
- `docs/verification-log.txt`

### 検証・隔離回帰・アプリ束作成（4件）

- `scripts/build-app.sh`
- `scripts/check-source.py`
- `scripts/run-regression-tests.py`
- `scripts/verify.sh`
