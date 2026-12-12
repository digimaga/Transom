# 2026-12-12 親による再現記録

調査元は main 19141e54561887a4a2d8f3b90e9235889aed29cc。macOS 27.0.1 (26A434) arm64、Xcode 27.2 (27B52)、Apple Swift 6.4.2 (swiftlang-6.4.2.1.9)、言語モード5、/bin/bash 3.2.57、Python 3.9.6。以下は今回の観測。実アプリに操作を送っていない。

## 標準入口

git archive HEAD を空の一時ディレクトリへ展開した。既存 .build と dist は使わず、すべてのビルド・試験を check-run 経由で実行した。2026-10-26の一時shimや別ビルドエンジンは使用していない。

|コマンド|結果|実行記録の識別子|
|---|---|---|
|/bin/bash scripts/verify.sh|終了0、115.1秒。構文・設定検査、TransomとLabビルド、Swift TestingはCore 53件10群とApp 8件3群で合格。別枠でaccessibility 108/108・controller 82/82（検査数）、menu 6/6（関数）、gesture 2/2・shell 2/2（条件）。XCTest側の0件表示と区別した。|110352-26220|
|CODESIGN_IDENTITY=- /bin/bash scripts/build-app.sh --debug|終了0、5.7秒。通常版の署名検証成功。|110547-50209|
|同 --lab|終了0、4.6秒。Lab debugの署名検証成功。|110553-51123|
|同 --release|終了0、25.1秒。通常版の署名検証成功。|110557-52069|
|dist/Transom.app/Contents/MacOS/Transom --capabilities|終了0、exact-window-id=true と private-relative-ordering=true。main.swift:18–21 で通常起動を通らず関数の有無だけを確認。|110622-26163|

署名はad hoc限定。最終配置の両バンドルも codesign --verify --strict で valid on disk と satisfies its Designated Requirement。通常版のファイルは実行物、Info.plist、PkgInfo、英語strings、署名CodeResources。生成したAX隔離ソースのコンパイルには `result of call to 'forbiddenObserverCall' is unused` が3か所に出た。試験専用の監視禁止関数の戻り値に対する警告であり、監視APIの実行結果ではない。記録識別子はローカルの check-run の 20261212- に続く値。再現に過去のログは不要。

## 追加の有限入力試験

実行の前提は上記 verify が生成した .build/regression-*/ のライブラリと模擬実装。別の一時フォルダで、生成済み Controller.swift または Menu.swift の @main より前の宣言を利用する。AX系は生成済み AXAppWorker.swift、AXMenuStore.swift、RuntimeModels.swift と Tests/Regression/AccessibilityFixture.swift、同 AccessibilityTests.swift の @main より前のヘルパーを使用。Swift 5 モードの swiftc -parse-as-library で同じ TransomCore をリンクし、下記の順に入力する一時実行物を作った。既存テスト・製品ファイルは変更していない。ここでの「押下」「変更」は模擬呼び出し。「実機で起きた」「他窓で保存された」「実際に描画された」という証拠にはならない。

|ID・記録|入力と観測|
|---|---|
|B-01／110928-3566|ControllerRegression.setup() の worker.deferFocus=true → toggleFull → 同一tokenのactivateFixtureまたはpressFixtureButton(AXCloseButton) → 保留focusの成功を配送。両方で旧許可 true、旧reserveRequests 1。後続を別のtoggleFull、transitionFixture、suspendFixtureにした3対照では旧許可 false、旧要求0。実workerの最終フォーカス・枠確認はこの試験には含まない。|
|B-02／110931-3931|AXRegression.context → menuTree → prepared。項目を維持、AXHasPopupだけtrue、同じ項目に子1件を追加、enabledだけfalseの4条件でexecutedを1回ずつ呼んだ。模擬AXPressは順に1、1、1、0。|
|B-03／111042-16848|AXUtilities.swift:48–53のhasSheet本体を抽出。配列取得・役割読取を整数の模擬子20件に差し替え、AXSheetsは空。シートなし／1／16／17／20番目の結果は false／true／true／false／false。走査時の例外握りつぶしは別途静的確認。|
|B-04／111045-17227|WindowServer.orderの関数本体を抽出し、panel.orderを無操作、readを合成順序に置換。旧窓はID 7、PID 1、y=100。再取得で対象直後にバーID 99。元の枠、y=25、PID 2の3条件すべてで非nil。対象なしはnil。確認したのは戻り値と実装上の利用元。|
|B-04／111044-17091|実followを使うController fixtureでxを100→300に変更。layer 0・alpha 1、layer 1・alpha 1、layer 0・alpha 0はいずれもhide 0・move 1。異PIDではhide 1・move 0。|
|B-05／110931-3931|AXRegression.contextとmenuTreeを使い readHook で value:AXMenuBar に0.89秒の遅れを2回注入。各回 hidden 1、complete false。遅延を外した3回目は hidden 0、complete true。1回の実IPCの所要時間を測ったものではなく、見出し取得全体で予算を使った状態を作った。|
|B-06／110928-3566|使用可能枠(0,25,1440,850)、バー30、窓x=100、幅400、高さ300。窓y=54では表示不可だが移動先55との差は許容され同一扱い。54.5は表示可、53.5は移動対象。同じ画面でy=25、高さ140は適格だが移動先なし。高さ160は55へ移動可能。|
|B-07／110931-3931|reservedで拡大を要求。最初の書込み後のframe読取で模擬AXFocusedWindowを外した。書込み記録は ["position"] だけ、error.localizedDescription は「対象ウィンドウのフォーカスを確認できないため、操作しませんでした。」。|
|B-08／110928-3566・110934-4430|deferReserve=true → toggleFull → suspendFixture → 保留reserveに成功を返すと旧tokenの履歴あり、status 1回。fixtureのretireは簡略版であり、停止前に成功履歴は一度も作っていない。別試験でMenuHarnessに次要求を入れてから旧execute成功を返すと、後続対象は維持、onStatus 1回。|
|B-09／110931-3931|同一の前面PID・窓参照・押せるボタン。全画面／最小化／modal／sheetで閉じる要求は1／1／0／0。各状態で簡易moveは成功、完全確認moveは失敗。ボタンのenabled非提供でも閉じる要求1。実OSのボタン公開範囲・シート時のフォーカスは別途確認する。|

各追加試験は終了0。成功条件を変えた既存テストではなく、現在の戻り値と副作用の数を記録した観察である。既存テスト数に加算しない。

## 記録の突合

MANIFEST.sha256 の各行を SHA-256 で比較したところ、現HEADでは16/41一致、25不一致。git log -1 -- MANIFEST.sha256 の cd11c86 について、同版の一覧と git show cd11c86:<path> の内容を比較すると **41/41一致**。現在の配布物の異常とは判断しない。未掲載は照合表自身を除く19ファイル。

## 配布・証拠の追加確認

- O-02。空の一時出力先へ scripts/run-regression-tests.py の --suite menu、次に同じ --output-dir へ --suite gesture を実行。ともに終了0、6/6・2/2。両方の結果ログが残り、source-hashes.json のApp部分は MenuCoordinator.swift から HeaderView.swift と RuntimeModels.swift だけに変わった（111414-56862、111417-57575）。同じ版で確認した。別版が混ざる危険はこの結果からの推論。
- DEP-02。ローカルの通常版releaseにCIと同じ ditto -c -k --sequesterRsrc --keepParent を使用。unzip -Z1 で上記5ファイルとディレクトリのみを確認。LICENSEは入っていない。実GitHub Actionsのdebug ZIPは未取得。
- 英語 Localizable.strings は plutil -lint で OK（111420-58201）。ビルド前のXcode版取得を直接指定した最初の呼出しは PreToolUse で拒否されたため、check-run で再実行し成功した。集計時の awk: syntax error と zsh: command not found: rg はそれぞれ条件式に括弧を付け、zshの特殊変数 path と異なる変数名に変えて再取得した。製品ビルドと試験の失敗には含めない。

## 追加の文字列境界の検証

[13の候補](13-boundaries.md) を受け、同じ一時コピーと生成済みの隔離試験を使った。以下の件数は前述の標準試験に含めない。

- DEV-03。サブプロセスだけに `LC_ALL=C PYTHONUTF8=0 PYTHONCOERCECLOCALE=0` を与え、Python 3.9.6で実効US-ASCIIを確認（112735-53007）。その条件の `python3 -B scripts/check-source.py` は29行目のpath.read_text()で `UnicodeDecodeError: 'ascii' codec can't decode byte 0xe3 in position 989: ordinal not in range(128)`、終了1（112801-55350）。PYTHONUTF8だけ1に変えると終了0（112740-53710）。通常入口の実行結果とは区別する。
- SEC-04。AXRegressionの同じcontext・menuTreeを基に、準備前とexecute直前で模擬文書属性の末尾だけを変えた。無変更、U+00E9からU+0065とU+0301への変更、通常の別文字、異なるパーセント符号化の順で、UTF-8のバイト列一致は真・偽・偽・偽、Swiftの等値は真・真・偽・偽、模擬押下は1・1・0・0。いずれも架空の値。実ファイルを開かず、同じ表記の組を別の文書として受け取れるかは未判定（112756-54971、112800-55303）。
- B-15。模擬のAXメニューバー直下に順序付きの要素を置きreadHeadingsを直接呼び出した。アプリ→通常、既知のシステム→アプリ→通常、未知のシステム→アプリ→通常、既知のシステム→空→通常、の4列で返る添字は [0,1]、[1,2]、[0,1,2]、[2]。先頭がアプリに対応するのは前半2列。HeaderView側の取扱いは静的に確認した。OSの応答・画面表示は未測定（112825-57534、112827-57736）。
