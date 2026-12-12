# 依存ライブラリ・互換性改善台帳

2026-12-12に現行構成と公開資料を照合。製品の [Package.swift](../../Package.swift) 4–33に外部Swiftパッケージはなく、固定すべき第三者Swift依存のロック漏れは見当たらない。Swift 6ツールチェーン、言語モード5、macOS最小14。CoreはFoundation、AppはCoreとCのBridge、AppKit、ApplicationServices、CoreGraphics、QuartzCore、ServiceManagement、OSLog等。Labは別の実行物。開発時はPython 3.9以降の標準ライブラリ・Bash・Xcode/CLT・OSの署名/ZIPツールを使う。アプリ内の通信API、外部LLM、従量課金APIへの処理経路は確認しなかった。CIアクションは配布用の開発依存。既存の調査参照先を組込みライブラリとは数えない。

<a id="dep-01"></a>
## DEP-01 CIが移動可能なv4タグと旧ランタイム指定に依存する
中 / P2 / 確定 / 小 / 新規・未対応

- [.github/workflows/macos.yml](../../.github/workflows/macos.yml#L7) 5–20。macos-15上の [checkout v4](https://github.com/actions/checkout/blob/v4/action.yml) と [upload-artifact v4](https://github.com/actions/upload-artifact/blob/v4/action.yml) は両方ともnode20指定。[GitHubの移行告知](https://github.blog/changelog/2025-09-19-deprecation-of-node-20-on-github-actions-runners/) は実行環境のNode24への既定変更と旧ランタイム撤去日を示す。同じタグで解決されるコードやrunnerの挙動をこのリポジトリだけで固定できない。現在のジョブ失敗を意味しない。
- [checkoutの公開勧告](https://github.com/actions/checkout/security/advisories) と [upload-artifactの公開勧告](https://github.com/actions/upload-artifact/security/advisories) では公開された勧告は表示されなかった。実行時の正確なSHA、組込みの推移依存、OSの全脆弱性情報との照合は未実施。脆弱性ゼロとは判断しない。
- [checkout v6](https://github.com/actions/checkout/blob/v6/action.yml) と [upload-artifact v6](https://github.com/actions/upload-artifact/blob/v6/action.yml) はNode24指定の比較候補。新しさだけで採用せず、runner対応、資格情報の保持、ZIP名とダウンロード後の実行権限を確認した版を [GitHubの推奨](https://docs.github.com/en/actions/reference/security/secure-use) に従い完全なコミットSHAで固定する。公式配布元と更新日を記録する。従来のタグを残す場合も使用SHAを記録する。
- 半日〜1日。SEC-02と同じ担当・別差分。O-01と並行可。対象ランナーで通常verify、debug ZIPの署名・展開後の実行属性を比較する。アンピンや検証省略で失敗を隠さず、問題時は既知の動作版に戻す。リモート実行は今回行っていない。

<a id="dep-02"></a>
## DEP-02 開発用アプリのZIPにライセンス文が含まれない
中 / P2 / 確定 / 小 / 新規・配布前確認

- [LICENSE](../../LICENSE#L12) 12–13と[MITの原文](https://opensource.org/license/mit) を照合。[build-app.sh](../../scripts/build-app.sh#L32) 32–50は実行物、plist、翻訳、PkgInfoと署名を作る。macos.yml 12–20はそのappのみを圧縮する。ソース一式にはLICENSEがあるが、バイナリ単体の受取人へ届く構成ではない。
- [通常版releaseを同形式で圧縮](raw/10-local.md)して5ファイルを確認、LICENSEなし。CIが作ったdebug ZIPの実物や配布事実、法的評価は未確認。既存のソース利用者向け許諾を変更しない。
- 半日未満。署名前にResourcesへ正本を同梱するか、配布単位に同じ文面を含める。O-01の最終置換と直列、T-01と並行可。debugとreleaseで展開後の文面・実行属性・厳密署名、Labを同梱しないことを検査。署名後のbundle変更は避ける。

<a id="dep-03"></a>
## DEP-03 正確な窓IDが利用できないOSの受入を分ける
中 / P2 / 要検証 / 中 / 既知・互換性確認

- [TransomBridge.c](../../Sources/TransomBridge/TransomBridge.c#L33) 29–61、AXUtilities.windowID 54–61、AppController.tick 186–198、main.swift 18–21。非公開関数の有無と窓ごとの取得成功は異なる。今回の --capabilities は両方true。実窓のID取得、OS差やIntel動作は未検証。非公開の順序操作は表示に使わず、旧診断はD-01へ集約。
- 新OSで関数がなくなれば停止するのが仕様。存在してもIDが取れなければその窓を除外する。P0-02〜05で利用可能／取得不能を別々に記録する。IDが不明なときの推測や権限追加は行わない。
- 調査は環境ごとに半日程度。O-03と共同、D-01の撤去とは直列、CI依存調査と並行可。OS、CPU、署名、シンボルの有無、Labの2窓と順序を版ごとに記録し、取得不能時はバー・操作とも0を確認する。能力検出だけの合格や旧OSの結果の流用を避ける。
