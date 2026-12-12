# Transom 修正前の基準状態

- HEAD: `19141e54561887a4a2d8f3b90e9235889aed29cc`（main）
- 作業ツリー: `main...origin/main`、既存の未追跡 `docs/audit/` あり。作業中も保持。
- OS: macOS 27.0.1（Build 26A434）
- CPU: arm64
- Swift: Apple Swift 6.4.2（swift-driver 1.168.6、arm64-apple-macosx27.0.0）
- Xcode: 27.2（Build 27B52）
- `bash scripts/verify.sh`: 終了コード0（`check-run` 経由）。
- Swift Testing: 合計61件/13 suites 成功（53件/10 suites と8件/3 suites）。
- 隔離回帰: AX 108/108、Controller 82/82、Menu 6/6、Gesture 2/2、Shell 2/2 passed。
- 検証ログ: [baseline-verify.log](/Users/kidd/dev/Transom/.worker-memo/baseline-verify.log)
- 検証中の `warning:`、`error:`、失敗表示: なし。
- GUI/AX/WindowServer の実機受け入れ確認はこの検証に含まれない。
- debug ビルド（`CODESIGN_IDENTITY=-`）: 実施せず。`build-app.sh` に出力先変更手段がなく、既存 `dist/Transom.app` と固定 staging app を削除・置換するため。
- 追跡ファイルとソースは変更していない。記録先 `.worker-memo/` は Git 除外対象。
