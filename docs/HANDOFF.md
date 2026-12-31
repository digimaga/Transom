# Mac実機への引き継ぎ

Transom 0.2.1（ビルド3）の配布先は [Apple Silicon用DMG](https://github.com/digimaga/Transom/releases/download/v0.2.1/Transom-0.2.1-arm64.dmg)。最新のビルド・自動テスト・実機確認の結果と条件は [検証記録](VALIDATION.md) を参照する。2026-12-12の監査54件の判定は [独立レビュー台帳](audit/review.md)、同日の個別実機確認は検証記録にある。

この手順は現在のソースを対象とする。日付付きの結果と初回引き継ぎの記述は当時の履歴であり、現在の版の合格を示さない。新しい候補ごとに `VALIDATION.md` と `ACCEPTANCE.md` へ結果を記録する。

## 0. 現在地点

2026-10-15追記：以下のLinux作成環境に関する説明は初回引き継ぎ時の記録。現在のMacビルド・テスト結果と実機で確認できた範囲は `docs/VALIDATION.md` の日付付き記録を参照する。新しいOS・端末では過去の実機合格を流用せず、下記手順で確認する。

アプリ本体のソース、ビルド、テスト、検証用アプリは用意済み。ただしLinuxで作成したため、MacのSDKでの型チェック・リンク・GUI操作は未実施。まずビルド結果を確認し、必要なSDK差分を直す。これは既に完成・実証済みのAppKitアプリを運用へ載せる工程ではなく、実装済みの開発版を実機で検証して完成させる工程。

0.2.1で大きなメニューの段階読み込み、ドラッグの追従改善、表示更新の軽量化を行った。試験的なMac標準ドラッグは既定オフで、有効化には画面収録とシステムオーディオ録音の追加許可が必要。以前にオンにした場合、起動時に画面収録の許可を照会して初回の準備を前倒しし、メニューと操作時にも再確認する。画面画像や音声の取得・保存はしない。対象窓の照合と明示的な入力を前提に、短いドラッグ後に元の枠で安定した場合だけ、解放座標へ一度補正する。Macが途中まで動かした場合は補正せず、補正が遅れて見える場合もある。詳細な検証条件は `ACCEPTANCE.md` を参照。

## 1. Macで最初に実行する

ZIPを展開してTransomフォルダへ移動する。

```bash
xcrun swift --version
bash scripts/verify.sh
bash scripts/build-app.sh
open dist/Transom.app
```

Swift 6未満なら対応するXcode／Command Line Toolsを用意する。XcodeのGUIで編集する場合は `open Package.swift`。`verify.sh` はMacではTransomとTransomLabをコンパイルする。Linuxで実施済みなのはCoreの34件だけなので、Macで最初の型エラーが出た場合はそのログから修正する。

`build-app.sh` の既定の出力先は `dist/Transom.app` で、`TRANSOM_OUTPUT_DIR` で変更できる。/Applicationsへのコピー、ログイン登録、SIP設定の変更は行わない。開発中は固定のパスから起動する。再ビルドする前に古いTransomを終了する。

## 2. 許可と能力確認

「プライバシーとセキュリティ → アクセシビリティ」で、起動しているTransom.appを許可する。再署名・パス変更で許可対象が古い場合は、その古いエントリーを除去して現在のアプリを再登録する。TCCデータベースを直接編集しない。

```bash
./dist/Transom.app/Contents/MacOS/Transom --capabilities
```

期待する表示は `exact-window-id=true`。`private-relative-ordering=true` は旧の非公開順序APIに必要な関数の存在を検出したことを意味し、動作確認の合格ではない。旧APIは現在の描画には使わず、値に関係なくAppKitの公開相対orderで対象の背面に並べ、メタデータで順序を確認できるまではバーを表示しない。IDがfalseなら幾何学的に推定して操作せず、ブリッジを調査する。

TRメニュー「診断情報をコピー」で、権限、能力、窓数、表示数、並び順未確認の窓数を取得できる。文書名・メニュー内容・文書URLは含まれない。

## 3. 最小の実機検証

まずCotEditor・Finder・Chromeのいずれかで、上端に40ポイント以上の余白がある通常窓を1枚使う。表示できたら、同アプリの複数窓、別アプリとの重なりに広げる。バーが出ない場合は上端の空間不足なのか、WindowServer順序が未確認なのかを診断値で切り分ける。

画面上端に寄せた窓は、そのままではバーを出さない。TR →「最前面の1枚にバー用の空間を確保」を選ぶと明示的にその窓だけを移動・必要なら縮小する。バーの右クリックでも対象の窓に空間を確保できる。既定のバーの高さは30ptで、空き部分をドラッグして窓を移動し、右端のボタンで最小化・最大化／復元・閉じるを操作する。高さを上げて空間不足で非表示になった場合は高さを戻して十分な空間ができるとバーが再表示され、右クリックの空間確保操作が再び使える。TRの空間確保操作も利用できる。元の操作部に重ねる「修正」はしない。

## 4. 同名2窓の検証用アプリ

```bash
bash scripts/build-app.sh --lab
open dist/TransomLab.app
```

タイトルが両方とも「同名.txt」の窓AとBが開く。本文内のA/B表示で見分けられる。

Aの文を選択し、その外付けバーから「編集 → コピー」。別の場所に貼り付けてAの内容であることを確認する。Bでも繰り返す。その後、Aの外付けメニューから「ファイル → 検証保存」、次にBで実施する。

```bash
cat "$HOME/Library/Application Support/TransomLab/events.log"
```

ログに `SAVE window=A`、`SAVE window=B` と対象窓番号が記録される。保存データは同フォルダのA.txt/B.txtだけ。通常の個人文書を試験に使わない。

「検証用シートを開く」で、その親窓のバーが消えて操作できなくなるか確認する。メニューを開いたまま別窓へ切り替えた場合、閉じた場合、名前が変わった場合、操作が拒否されることも確認する。

## 5. 最優先で調査する場所

|症状|最初に見るコード|
|---|---|
|ビルドできない|最初のSDK/Swiftエラー。MainActor境界、AXのCFブリッジ、NSPanel/NSMenuのimport差を確認|
|ID取得がfalse|TransomBridge.c。_AXUIElementGetWindowの解決元と対象OSでの存在|
|追跡数は増えるが表示が0|画面上端・サイズの対象外条件、透明バーのCG一覧への掲載、WindowServer.orderとOrderingPolicy|
|バーが他窓の前に浮く|SkyLight ABI、sublevel、AppKitの管理状態、相対order。入力を有効にして誤魔化さない|
|メニューを選んでも動かない|NSMenu前後のfrontmost PID/AXFocusedWindow/AXFocusedUIElementの変化。参照の厳密比較がどこで不一致か|
|メニューが空／無効|AX公開範囲・遅延生成・元アプリの有効化タイミング。予算超過と本当の非対応を区別|
|Spaces/Mission Controlで残る|AppController.transitionと表示投影方式。現行コードは完全なアニメーション追従ではない|
|CPU・ラグが大きい|メタデータ照合周期、AXメッセージ数、1プロセスに多数窓がある場合の取得順|

詳細な調査ログを追加する場合でも、文書名・URL・選択文字列をデフォルトで出さない。LabのA/B識別子で再現する。

## 6. 作業を終える条件

`ACCEPTANCE.md` のP0項目をすべて実施し、OS・CPU・Xcode・Swift版と結果を記録する。コンパイルだけ成功した場合は「ビルド確認済み」、GUI操作まで行った場合だけその項目を「実機確認済み」とする。CIファイルは同梱しているが、この環境から実行した事実はない。

引き継ぎ用プロンプト例：

> このリポジトリのAGENTS.mdとdocs/HANDOFF.md、REVIEW.md、VALIDATION.mdを読んでください。まずMac上でscripts/verify.shを実行してSDK/型エラーを修正し、次にTransomLabで同名2窓のメニュー操作を検証してください。Mac本来の操作部への重ね描き、IDの推定、AXPressの自動再試行は禁止です。未検証を確認済みと扱わず、実行した結果だけを記録してください。
