# 検証結果 — 作成環境

## 候補ごとの更新・復旧の記録欄

|候補のタグまたはSHA|署名|環境（OS・CPU等）|更新・復旧の実施／未実施と結果|
|---|---|---|---|
|`v0.2.0`（ビルド2）|アドホック、Apple未公証|macOS 27.0.1／arm64|2026-12-29にDMGから取り出したアプリの起動・終了を確認。既存アプリの更新・復旧は未実施。|
|`7485312`（0.1.0-dev、ビルド1）|アドホック、Apple未公証|macOS 27.0.1／arm64|2026-12-29にDMGの内容と一時フォルダでの起動・終了を確認。既存アプリの更新・復旧は未実施。|

## 2026-12-29　外付けバーからのMac標準ドラッグ（試験的）

macOS 27.0.1（26A434）、Apple M1 Max（arm64）、Xcode 27.3（27C47）、Apple Swift 6.4.4（言語モード5）で確認した。`02bc678` に追加した未リリースの機能で、公開済みのv0.2.0 DMGには含まれない。

フォーカス切替と移動開始時の窓順の修正を含むソースで `bash scripts/verify.sh` が成功。Swiftテストは17スイート95件、隔離回帰試験はアクセシビリティ350件、コントローラー161件、メニュー12件、ジェスチャー2件、シェル2件が成功した。本体のデバッグ版・リリース版とLabをビルドし、ローカル署名を検証した。

### 許可とTRメニュー

このMacでは、画面収録が未許可のときも非公開関数を呼び出せたが、成功の戻り値だけでは別アプリの窓は動かなかった。本人がシステム設定でTransomに許可した後、同じ署名のTransomで許可を確認し、別プロセスのTransomLabの窓が動いた。試験中は画面の画像や音声を取得していない。

通常の起動では「Mac標準の方法でドラッグ（試験的）」にチェックがなく、起動引数で有効にしたときだけチェックが付いた。さらに、設定の保存先だけを試験専用にし、未許可時の説明をキャンセル扱いにした署名版で、実際のTR項目を選択した。再起動後はオン、もう一度選んで再起動後はオフだった。通常の保存先にこの設定が書き込まれていないことも確認した。

### 同じ画面での追従比較

フォーカス切替と移動開始時の窓順を修正した同一の署名版のTransomと通常のTransomLabを使った。外部画面1枚（1920 × 1080、倍率2、60 Hz）で、左または右へ5 ptずつ計48回、約0.41秒間のマウスイベントをMacのセッションに送った。試行ごとに開始位置、同名の2窓と各バーのID、対象の前後関係を確認し、約4 msごとに窓とバーの座標を取得した。以下は左右各3回、計6回ずつの中央値。位置の変化を数えた値なので、モニターが描いたフレーム数や残像の目視評価とは異なる。

|つかんだ場所と設定|窓の位置が変わった回数|バーの位置が変わった回数|押下から窓の初動まで|窓の更新間隔|
|---|---:|---:|---:|---:|
|Macのタイトルバー|47|45|20.6 ms|8.0 ms|
|Transomのバー、オフ|17|16|74.3 ms|19.2 ms|
|Transomのバー、オン|44.5|39|42.5 ms|8.0 ms|

Transomのバーをつかんだ全12回で窓とバーは240 pt先にそろった。Macのタイトルバーでは最初の5 pt分が反映されず、全6回で235 pt先にそろった。もう一方の窓とバーは全観測点で動かなかった。アクセシビリティの応答を遅くしたLabでは、窓の位置が変わった回数はオフで13回、オンで44回だった（各4回の中央値）。計30回のうち、入力直前の安全確認が間に合わなかった3回と、新しい窓を検知した1回は中止し、同条件でやり直した。

押下後65〜385 msの窓とバーの移動量の差は、Macのタイトルバーが4.8 pt、Transomのオフが10.9 pt、オンが6.2 ptだった（各試行で絶対値を平均した後の中央値）。マウスを離してから差が2 pt以内に収まり、そのまま観測終了まで80 ms以上続いた最初の時点は、順に3.7 ms、51.7 ms、4.3 msだった。オンでは移動中の更新間隔と解放後の追従がMacのタイトルバーに近づいたが、動き始めは約22 ms遅かった。

窓順の修正前にも同じ条件で各6回測った。窓の更新回数は順に47回、16.5回、45回、解放後にそろうまでの時間は3.9 ms、38.4 ms、13.5 msだった。試行によるばらつきがあり、二つの版の集計は分けた。

### ドラッグの終点

入力を約60 Hzにして約0.82秒かけて240 pt動かしたとき、窓の更新はMacのタイトルバーが47回、Transomのオフが31回、オンが47回、バーの更新は順に47回、31回、44回だった（各1回）。

オンでの斜め移動（右192 pt、上48 pt）、途中で反転する移動（右160 pt、左80 pt）、同名の2窓のうち背面の窓を240 pt動かす操作では、操作した窓とそのバーだけが指定位置に止まった。斜め移動は新しい窓を検知して1回中止し、再測定した。クリックだけでは、2窓と各バーの位置は変わらなかった。約0.27秒かけて右15 pt、左30 ptを別々に動かした場合も、指定位置に止まった。

画面上端の試験では、最初の配置で押下先を確認できず、入力前に中止した。試験用の窓の位置とバー上の押下点を調整し、窓を標準の高さ30 ptで上に410 pt、高さ38 ptで上に403 pt動かした。画面の使用可能領域の上端から窓までの空きはそれぞれ28 ptと35 ptになった。終点に到達した試行では、押下中の終盤も解放後の終盤も対象のバーが非表示になり、他方の窓とバーは動かなかった。画面端そのものへのドラッグや自動整列は試していない。

同じ距離でも、ごく短時間で離すと手前で止まることがある。約34 msで15 pt、約60 msで30 pt、約110 msで60 ptの入力に対し、窓順の対策前はMacのタイトルバーが順に10 pt、25 pt、55 pt、Transomのオンが5 pt、17 pt、56 pt動いた。対策後のオンは順に0 pt、22 pt、56 ptだった（各1回）。最短の操作では一度動いて元の位置に戻った。最後の移動イベントを125 pt、解放だけを130 pt地点に送ると、Macのタイトルバーは120 pt、Transomのオンは対策前後とも125 ptで止まった。対策後の4回とも試験器の指定終点には届かなかった（終了4）。

Macが移動を引き受ける前に離した場合は、元の解放イベントの座標を使う。引き渡した後は二重操作を避けるため、Transomからの追加の位置書き込みは行わない。引き渡しを38 ms遅らせた試作では約60 msで30 ptの入力が10 ptで止まり、先にアクセシビリティで動かす試作では行き過ぎがあったので、どちらも採用しなかった。

### 移動開始時にバーが手前へ出る現象

フォーカス切替の修正後、標準の高さで上端に向けて動かした8回のうち4回で、動き始めにバーが窓より手前になり、両方の枠が重なった。試験器はこれを検出すると入力を止めて解放する。別途、横移動で前後関係を約4 ms間隔で記録したところ、最も長い例では押下後48〜132 msの22標本で、バーが窓の手前にあった。バーの枠には本来は窓の背後に隠れる48 ptの部分が含まれる。画面に実際に描かれた時間は測定していない。

対策として、macOSが移動を引き受け、同じ押下が続いていたら、対象のバーを直ちに窓の背面に置き直し、最新の窓枠と前後関係を確認する。確認できないときは、再度安全を確認できるまでバーを透明にする。

横移動中の窓順を記録する別の試験で、通常のLabでは対策前の完走4回中2回、対策後の完走6回中3回に逆転が残った。対策後の3回は順に1・1・4標本で、応答を遅くしたLabでも完走2回中1回に2標本で逆転した。通常のLabで最も長かった例の最初と最後の標本の中点間は、対策前が約84 ms、対策後が約9 ms。標本間も同じ状態が連続したと仮定し、前後の照会時間まで考慮した長さはそれぞれ約83〜94 ms、約5〜21 msだった。発生頻度の低下や完全な解消は確認できていない。対策後の通常のLabで安全確認が送信時刻に間に合わなかった3回は、完走分に含めていない。

対策後のリリース用ビルドでも標準の高さで上方向へ3回操作した。1回は初動で逆転を検出して中止、1回は安全確認が間に合わず中止、1回は上の空き28 ptまで移動してバーが隠れた。高さ38 ptで空き35 ptの確認は窓順の対策前に行った。

比較のため、窓の照合を待つ間、対象のバーだけを先に透明にする試作も測った。他の窓が入力位置に重ならない配置での横移動4回で、表示中の逆転は検出されなかったが、毎回、最初の透明な標本から表示復帰まで約24〜32 msかかった。アプリの応答によってさらに長くなり得るため採用しなかった。照合後に別の処理を挟んでから移動する案も、照合から移動までにフォーカスが変わり得るため採用しなかった。

### 押下中に同じアプリの別の窓へ切り替えた場合

離れた位置に同名の窓AとBを持つ試験用Labで、手前のAのバーを押し、そのままLabがBを前面に出した。Bへの切替を窓IDで確認してから、Aのバー上で右にドラッグした。修正前のオンではAが再び手前に出て10 pt動いた。修正後はオンとオフの両方でBにフォーカスが残り、両窓と各バーは全観測点で位置・サイズが変わらなかった。

試験器は各バーが窓順で本体の直後にあることも要求し、修正後の両試行を「判定不能」（終了2）とした。解放後の順序を別途記録すると、手前からB、A、Aのバー、Bのバーだった。AとそのバーはBのバーの表示領域と交差しなかった。観測した4枚の枠と並びを製品の `OrderingPolicy.isDirectlyBehind` で再検証し、両試行とも2窓の配置が条件を満たすことを確認した。

実機への入力は試験用イベント。物理マウスやトラックパッドの体感、残像の有無、複数画面やSpace間の移動、すべてのアプリやOSでの動作は未確認。

## 2026-12-29　Firefoxのブックマークと大きなアプリメニュー

macOS 27.0.1（26A434）、Apple M1 Max（arm64）、Xcode 27.3（27C47）、Apple Swift 6.4.4（言語モード5）で、`ea7daf6` とローカル修正版を比較した。配布済みの0.2.0はこの変更を含まない。

### Firefoxでの表示と選択

Mozillaの署名と配布元のSHA-256を確認した日本語版Firefox 162.0.2を、一時フォルダの専用プロファイルで起動した。試験用に、先頭のフォルダに520件、後続の20フォルダに各3件、入れ子のフォルダに同名2件、最後に1件の計583件を用意した。元のメニューが無効だった初回画面の状態は選択試験に含めていない。

- 同じFirefoxのブックマークメニューを新旧の取得処理で読んだ。旧版は最上位が警告込みの12行で止まった。修正版は最上位33行すべてを取得し、後続のフォルダ、入れ子の同名2件、最終行まで取得できた。
- 520件入りのフォルダについて、FirefoxがMacのメニューで公開したのは先頭500件とFirefoxの追加項目・区切りの計503行だった。修正版は最初の499行と「続きを表示」の先の4行を取得した。Firefox自身が公開しない残り20件はTransomからも取得できない。[Mozillaの変更記録](https://github.com/mozilla-firefox/firefox/commit/9cb4c9cf80d9)には、Macのブックマークメニューで1フォルダに表示する件数の既定値が500とある。
- OSにマウスイベントを送り、Transomのバーから16行目と31行目の各フォルダの先頭を別々に選んだ。どちらも目的の試験ページがFirefoxで開き、終了後の試験用セッションにもそのページが各1回記録された。終了後にブックマーク583件の並び、階層、内容を照合した。

### Mac標準メニューの試験用アプリ

実際のバーをクリックすると、旧版では警告込みの5行、修正版では22行が表示された。520件入りのサブメニューは開いたまま「読み込み中…」から500行に切り替わった。取得処理では最初の499件と「続きを表示」の先の21件を確認した。続く小さなフォルダをマウスで開いて選ぶと、その項目の処理が1回だけ動いた。

キーボード試験では計測用ビルドのアプリ内に矢印キーとReturnのイベントを送った。右矢印で開いたサブメニューが2行に更新され、下・上で選択を移してReturnを押すと、元の試験アプリの正しい項目が1回だけ実行された。

### 一覧を開いたままにした場合と自動試験

旧版は一覧を開いて48秒後、操作許可の期限を過ぎても一覧を表示していた。修正版では約45秒で一覧が閉じ、バーが残り、試験用アプリの項目は一つも実行されなかった。診断用ビルドでも、許可を発行して45.031秒後に期限切れで取り消したことを確認した。

一部の試行ではそれより早くバーと一覧が同時に消えた。Firefoxで再現した2回は約14.8秒後と約25.1秒後に画面や作業スペースの切り替えを扱う既存の処理が操作を取り消していた。後者では別プロセスでも同じ時刻に画面設定の変更通知を受け、画面の識別子・位置・利用可能範囲・倍率の少なくとも一つが変わった。直前の窓の取得は成功しており、この2回はメニューの取得件数や操作期限による取消ではない。対象を取り違えないため、この安全処理は維持した。他の早期終了の回は取消理由を記録していない。

両修正を含む版で `bash scripts/verify.sh` は終了0。Swiftテスト78件（15スイート）と隔離回帰試験5群（accessibility 350/350、controller 154/154、menu 12/12、gesture 2/2、shell 2/2）が成功した。`bash scripts/build-app.sh`、`--release`、`--lab` と署名検証も成功した。

## 2026-12-29　外付けバーからのドラッグ

比較対象は `ea7daf6` と、その後のドラッグ修正版。macOS 27.0.1（26A434）、Apple M1 Max（arm64）、Xcode 27.3（27C47）、Apple Swift 6.4.4（言語モード5）、内蔵画面1枚（最大120Hz）で確認した。公開済みの0.2.0のDMGは変更していない。

- `bash scripts/verify.sh` は修正前後とも終了0。修正後はSwiftテスト78件（15スイート）、隔離回帰試験5群（accessibility 301/301、controller 154/154、menu 6/6、gesture 2/2、shell 2/2）が成功した。移動先を確定する前後の入力、解放時の座標、取消、書き込み失敗時の停止、AXの枠の読み戻しがないことを確認した。
- `bash scripts/build-app.sh`、`--release`、`--lab` と署名検証が成功した。ローカル署名の通常版で、TransomLabの同名2窓の各背面に幅680pt、表示高30ptのバーが1本ずつ並んだ。手前の窓の元のタイトルバーと外付けバーについて、AXの位置問い合わせがそれぞれLabとTransomを返した。

### 入力した位置に対象窓が届くまで

新旧それぞれの実装をリリース構成でビルドし、試験用の入口から実際の `DragCoordinator`、`AXAppWorker`、別プロセスのLab窓を通した。フォーカス確認後に横240ptを約400msで移動する座標を120Hz目標で渡し、WindowServerで実窓を240Hz目標で観測した。比較用の遅延版Labでは、フォーカス窓と枠を返すメソッドの各呼び出しで3msの待機を指定した。実際の待機時間や1回の問い合わせに対する呼び出し回数は一定ではない。

|検証窓|途中の指定位置への到達|位置の更新間隔|移動中の位置差|解放後に終点に収まるまで|
|---|---:|---:|---:|---:|
|通常のLab|11.9 → 11.7 ms|8.5 → 8.5 ms|5 → 5 pt|13.0 → 12.1 ms|
|応答を遅くしたLab|29.1 → 18.0 ms|21.0 → 10.3 ms|15 → 10 pt|33.0 → 20.0 ms|

表は修正前 → 修正後。各条件で移動方向を左右8回ずつにそろえ、実行順を入れ替えた2組の計16試行の中央値。各組の開始位置合わせ2回を集計から除いた。到達時間は行程の10%刻みの9地点、更新間隔と位置差は各試行の観測値の中央値を使った。終点から2pt以内に収まって以後そこに留まるまでを測り、全64試行の最終位置は指定位置と一致した。通常のLabでの到達時間の差は観測間隔より小さく、改善したとは判断できない。

この比較はマウスイベントの配送、初回の前面化、バー描画、画面の残像を測っていない。遅延版は応答待ちの影響を切り分ける条件で、特定のアプリの実測値には使えない。

### バーをつかんだ位置と画面上の移動

押下イベントを受け取るまでにポインタが15pt先へ進んだ状態を、バーのタイトル領域と空白領域で再現した。押下から解放までの横移動30ptに対し、押下処理時点のポインタを起点にすると両方とも15ptと計算された。押下・解放時点の座標を使うと、両方とも30ptになった。

検証中の版では、イベントの窓内座標を処理時点のバーの位置で画面座標に変換していた。イベント発生後にバーが動くと、その移動分まで加算される。非表示の窓を押下・解放イベントの生成後にそれぞれ20ptずつ右へ動かしたところ、先に押下位置の検査で失敗した。最終版では両方の領域でイベント自体に記録された画面座標を使い、押下位置と解放位置が元の値に一致した。画面座標が取れないときだけ、押下時は従来の座標変換を使い、解放時は最後の移動先を維持する。

別の試験では、実際のアプリを起動し、対象の窓IDと入力先を確かめ、macOSのセッションに横240pt分のマウスイベントを48回に分けて送った。座標取得の最終調整前に、修正版の外付けバーから通常のLabと遅延版Labを各3回ドラッグし、全6回で窓とバーの移動量が最終的に240ptでそろい、もう一方の窓は動かなかった。移動中は窓とバーの位置差が残る標本もあった。

座標取得の最終調整後には、最後のドラッグイベントまで125pt動かし、止めずにさらに5pt先でボタンを離した。通常のLabと遅延版Labで左右2回ずつ、計8回とも、窓とバーが押下位置から左右それぞれ130pt離れた指定終点に一致した。もう一方の窓は全観測点で動かなかった。

Mac標準のタイトルバーでは新旧とも最初の5pt分が移動に反映されず、窓とバーが235ptでそろった。終点一致の成功数や速度比較には含めていない。プロセスを指定してイベントを直接送る試行では窓が動かず、別の試行ではバーの所在や入力間隔の条件を満たさず中止・除外した。物理マウスでの体感、残像の目視、複数画面やSpace間の移動はこの試験では未確認。

## 2026-12-29　0.2.0 の配布用ビルド

対象は `v0.2.0`（ビルド2）。macOS 27.0.1（26A434）／Apple Silicon（arm64）／Xcode 27.3（27C47）／Apple Swift 6.4.4、言語モード5。作業用フォルダで以下を確認した。

- `bash scripts/verify.sh` は終了0。Swiftテスト75件（15スイート）と回帰試験5群（accessibility 291/291、controller 154/154、menu 6/6、gesture 2/2、shell 2/2）がすべて成功した。
- `CODESIGN_IDENTITY=-` で `bash scripts/build-app.sh` の `--debug`、`--lab`、`--release` を個別に実行した。TransomとTransomLabはいずれも0.2.0、ビルド2だった。
- `hdiutil verify` の後、DMGを読み取り専用でマウントし、Applicationsへのリンク、リリース版との内容の一致、arm64、バージョンとビルド番号、`codesign --verify --strict` の成功を確認した。
- DMGから取り出したアプリを一時フォルダで `-enabled NO` を付けて起動し、起動完了と終了を確認した。ブラウザからダウンロードした際の初回起動、権限の付与、ウィンドウ操作を含む受入試験全体は未確認。
- 別の検証用ビルドで、TRメニューの項目に設定された文字列と、専用の一時ペーストボードに出力した診断情報の `version` がともに0.2.0を示すことを確認した。配布版での目視確認や、通常のクリップボードへのコピーは行っていない。

`Transom-0.2.0-arm64.dmg` のSHA-256は `ceaf93d6a43af65d91615eb3553dda4d7cd958e29c1980c84f77cc981f60d208`。

## 2026-12-29　0.1.0-dev の配布用ビルド

macOS 27.0.1（26A434）／Apple Silicon（arm64）／Xcode 27.3（27C47）／Apple Swift 6.4.4、言語モード5。`git archive` で取り出した `7485312` で次を確認した。

- `bash scripts/verify.sh` が終了0。TransomとTransomLabをコンパイルし、Swiftテスト75件（15スイート）と回帰試験5群（accessibility 291/291、controller 154/154、menu 6/6、gesture 2/2、shell 2/2）がすべて成功した。
- `CODESIGN_IDENTITY=-` で `bash scripts/build-app.sh` に `--debug`、`--lab`、`--release` をそれぞれ指定してビルドした。配布用DMGにはリリース版のTransom.appとApplicationsへのリンクを入れた。
- `hdiutil verify` の後、DMGを読み取り専用でマウントした。アプリはビルド出力と一致し、`codesign --verify --strict` に合格した。実行ファイルはarm64、最小OSはmacOS 14.0。
- 配布用アプリのコピーを一時フォルダから `-enabled NO` で起動し、メニューバーアプリとして起動が完了し、終了できることを確認した。ブラウザ経由で取得した場合の初回起動、権限の付与、実際のウィンドウやメニューの操作、受入試験全体の再実施は今回の確認に含まない。

`Transom-0.1.0-dev-arm64.dmg` のSHA-256は `a7ed602260f4430796e3462764385ed55b5d627de9ad12b9681417cb7e8ec17d`。

## 2026-12-12：保留項目（B-09・B-14・B-15・SEC-01・SEC-04）の実機確認

macOS 27.0.1（26A434）／arm64。対象は main の `0e11459` から作った Transom・TransomLab（作業用フォルダへ出力し、`dist/` は置換していない）。観測は、アクセシビリティ許可を付けた専用の確認用アプリ（bundle ID `dev.local.TransomProbe`、`Transom` 証明書で署名、リポジトリ外）から、AX の読み取り・設定、CGEvent の実マウス入力、CGWindowList の枠で行った。タイトル・メニューのラベルは記録していない。製品コードは変更していない。

- **B-15**：起動中の約25アプリ（Finder、システム設定、Chrome、1Password、TransomLab ほか、日本語環境）で、先頭のシステムメニュー（添字0）を除いた次の見出しは全アプリで添字1（アプリメニュー）だった。未知のシステム見出しが先頭に来る列や空のアプリ見出しは無かった。他言語は未確認。
- **SEC-01**：TransomLab・Finder・システム設定・1Password・Chrome のメニューバーを深さ5まで全件（計1312要素）読み、対象と異なる PID の要素は0件。Lab の通常窓2枚で AXMain を他方へ設定すると AXFocusedWindow も同じ窓へ移り、メインとフォーカスは分かれなかった。
- **SEC-04**：é を含む同じ名前を NFC と NFD で作ると、起動ディスクの APFS、大文字小文字を区別する APFS、HFS+（ディスクイメージ）のいずれでも O_EXCL の作成が EEXIST となり、同じ inode を指した。SMB 等のネットワークボリュームは未確認。
- **B-09**：Lab のシート表示中は、閉じるボタンが enabled=false、最小化・拡大ボタンは enabled=true で、対象窓の外付けバーは出なかった（P0-11 の再確認）。シート中の AX の位置変更は成功するが、シートを閉じると AppKit が元の位置へ戻した（Transom を止めても同じ）。最小化中は3つのボタンが enabled=true のまま押下可能で、AX の位置変更は復元後の位置になった。
- **B-14**：ダブルクリックの2回目の mouseDown 後に対象窓を空間不足の位置へ動かしてバーを隠し（約0.015秒で非表示）、mouseUp を送っても最大化は起きなかった。隠さない対照では最大化し、2回目のダブルクリックで元の枠に戻った。右クリックメニューを開いたままバーを隠すと、メニューの窓（layer 101）は移動の約0.3秒後に消えた。バーが見えたまま動かした対照ではメニューは3秒間残った。バーを隠すときにメニューを取り消す修正（`d547e75`、未統合）でも消える時刻は同じだったため取り込んでいない。閉じたメニューの項目へ AX で押下すると処理が実行されるが、利用者のクリックでは届かない経路である。
- **起動時の自動移動**：Transom を起動し直した後に Lab の窓の枠を2回読み、位置・大きさが変わっていないことを確かめた。
- **PF-01〜03**：負荷の計測は未実施（保留のまま）。

## 2026-12-12：統合後の自動検証

対象は独立レビュー4回分の指摘の修正まで取り込んだ統合コミット `99ae41d`（件数を書き換えた文書の commit の直前）。macOS 27.0.1（26A434）／arm64／Xcode 27.2（27B52）／Apple Swift 6.4.2、言語モード5。`bash scripts/verify.sh` は終了0で、Transom・TransomLabのコンパイル、Swiftテスト75件（15 suite）、回帰検証5群（accessibility 291/291、controller 154/154、menu 6/6、gesture 2/2、shell 2/2）が成功した。`LC_ALL=C LANG=C python3 scripts/check-source.py` も終了0。実GUI・実AX・WindowServerの受入、配布用ビルドと更新・復旧は未実施。

## 2026-10-26：監査の要検証項目と操作競合2件の修正

環境：macOS 27.0.1（26A434）／arm64／Xcode 27.1（27A9275）／Swift 6.4（swiftlang-6.4.0.34.1）・言語モード5。比較基点は `5a8ae15c10d62ad349c9197e437154d8797be3e2`。修正分類は根本修正。10件の判断は `REVIEW.md` の同日記録を参照。

ユーザーの許可を得て、監査スキルの完全隔離要件に例外を設け、一時コピーでテスト・buildを実施した。OSのsandboxで外部通信とコピー外への書込み、ホストのホームディレクトリ参照、AX serverへの接続を禁止。環境変数は空からallowlistで設定し、HOME・TMPDIR・cacheをscratch内に置いた。CPU時間180秒／process、wall-clock 600秒／command、file-size 2 GiB、open files 256、core dumpなし、build並列数2。メモリ・総ディスク量のOS強制上限はない。実アプリ・ユーザーのウィンドウ・TCC設定は操作していない。

ビルド環境上の制約：既定の `swiftbuild` エンジンは256 MiBおよび2 GiBのfile-size制限下で `Filesize limit exceeded: 25` により失敗した。原因となるファイルは特定しておらず、ソース不具合とは判定していない。以降は一時的なxcrun shimでbuild/testへ `--disable-sandbox --build-system native -j 2` を付加した。外側のOS sandboxは有効なまま。リポジトリの検証・ビルドスクリプトにこの設定は追加していない。`native` は現ツールチェーンで非推奨であり、今回の成功を既定エンジンの成功には読み替えない。

確認結果：

- `/bin/bash scripts/verify.sh` が上記shim下で成功。Transom／TransomLabのコンパイル、Swift Testing 61件／13 suite、Regression 5群（AX 108/108、Controller 82/82、Menu 6/6、Gesture 2/2、Shell 2/2）がすべて成功。異なる粒度のassertion数を61件へ合算していない。
- 簡易ドラッグの同一108 assertionを基点と修正版へ適用し、104/108 → 108/108。別アプリが前面で位置を書き込むこと、および前面PID読み取り中の取消後に書き込むことを、実AX workerと模擬AXの組合せで検出した。正常前面の位置変更1回は両版で成功。
- 前面化要求の初回fixtureは修正前69/72で、新要求・別アプリ通知・Space切替の3取消条件が失敗。修正後は古い完了通知・後続操作の対照も加えて76/76。独立レビューで見つかった配置入口の早期returnについて、同一82 assertionを追加修正の前後で比較し79/82 → 82/82。既に空間がある／通常最大化済みで履歴なし／縦最大化済みで履歴なしの3経路が改善した。背景の閉じる・最小化permitと通常配置の対照は維持。
- `/bin/bash scripts/build-app.sh` と `--lab` が同じ隔離コピー・native engineで成功。`CODESIGN_IDENTITY=-` により両bundleをad-hoc署名し、スクリプト内の `codesign --verify --strict` が成功。署名鍵・証明書は使用せず、bundleの起動・通常配置のアプリ差替えはしていない。
- Codex Astraによる独立差分レビューを2回実施。初回の早期return指摘を修正し、再レビューで追加の確定問題なし。

負荷候補の有限probe（単発計測であり、実機全体の性能保証ではない）：

|対象|入力と観測|検証できないこと|
|---|---|---|
|scanの一覧照合|実ソースの照合ブロックを抽出し、CFEqualだけを計数。疑似AX参照R=256／E=4096で1,048,576比較、29.957ms。比較用CFSetは0.252ms、全13ケースで結果一致。同値な別参照と異なる参照も区別|疑似参照は存在しないPIDのapplication参照。実window参照のhash分布、実AXサーバーの受理件数、他アプリのUI遅延。CFSetへの本体変更はしていない|
|Header文字列|実HeaderViewを未表示・window未接続のまま更新してlayout。2番目の見出しをASCII `W` 256／1024／4096／16384 UTF-16単位とし、warmup後の合計0.362／1.867／2.233／0.983ms|画面描画、実入力応答、複雑なUnicode、OSのAX文字量上限|
|Menu文字列|実 `makeMenu` 本文を抽出し実NSMenuItemで構築。1件×16384文字は0.033ms、500件×256／4096／16384文字は1.265／5.628／18.298ms。単一long shortcutも構築可能。popupはしていない|メニュー表示・tracking・画面応答、実AX経由での受信可能量|

probeのソース同一性をSHA-256で確認した。HeaderView `db200bcd343b9f9dfd7b062f389bfd851b3ded1d7574488f175c421326f7f57d`、RuntimeModels `c46c299af0a88d4c6407d73b24d8a82e978cb95679244b5c0f7f2d009bdf11df`、makeMenu本文 `09f53957f3d3b218b1d724bb24aa5f6a0150107f4683688424a15a3b0e6c6ce4`。初期化・warmupは文字列計測に含めない。

隔離によりホスト側xcrun cacheへの書込み拒否が出力された。文字列probeでは内部helperの `sandbox_apply: Operation not permitted` も出力されたが、コンパイルと全測定はexit 0で完了した。これらの制約を外した環境と同じ性能とは主張しない。子ワーカーからのprobe起動は `preexec_fn` 例外で一度失敗し、親が同じ隔離runnerで実行して観測を得た。

未検証：実AX IPC、他PIDのAX参照受け渡し、実WindowServerへの負荷、実マウス・実GUI・Spaces・複数画面・第三者アプリを含む `ACCEPTANCE.md`、Intel／他OS、既定swiftbuild engineの制限なし実行、GitHub Actionsの実効token権限。実行物と生成物は使い捨てscratchで扱い、確認した結果だけをこの記録へ残す。

## 2026-10-23：監査台帳に従ったテスト修正・補強

環境：macOS 27.0.1（26A434）／arm64／Xcode 27.1（27A9275）／Swift 6.4（swiftlang-6.4.0.34.1）・言語モード5／標準bash 3.2.57。

監査commit `6c01e0c` から、LV-01〜05を修正・統合し、GAP-01〜09の自動検証経路を補強した。分類はテスト品質の根本修正。本番の `Sources/`・権限・安全条件・動作は変更していない。[対応台帳](TEST_AUDIT.md) と [回帰試験の設計・境界](../Tests/Regression/README.md) に本番接続と各assertion群の意味を記録した。

- `/bin/bash scripts/verify.sh` が成功。Core 53件／10 suite、App 8件／3 suite、合計61件／13 suite。両製品コンパイル、既存ソース／plist／shell構文チェックも成功。
- 同じ通常入口で、現行ソースを毎回読み込むRegression 5群が成功：AX 102 assertion、Controller 59 assertion、Menu 6ケース、Gesture 2条件、Shell 2条件。粒度が異なるため61件へ加算しない。
- AXは実workerのキュー・permit・scan・witness・二段階reserveとCG受理枠、MainRunLoopのeventTracking common mode配送までを検査。AX属性・書込み・actionとCG応答はfixture。observer APIは意図せず呼ばれると失敗させ、実IPCしない。
- Controllerは実FrameTrackerから非空ID→follow、所有PID、CG座標優先、2窓の履歴・単一窓reserve、古い完了／instance、監視登録解除を検査。monitor登録先・worker応答・panelはfakeで、起動全体やOS配送は含まない。
- 実HeaderViewの5高さ・hit test・overflow・各ボタン・配色を非表示の所有NSWindowで検査。別の現行ソース読込試験でポインタ入力だけを固定し、HeaderView/DragSurface両方のdown時初期位置を検査。ユーザーのポインタ移動でassertionが揺れない方式へ変更した。
- 全ファイルを隔離コピーし、下表の変異を1つずつ適用。変更なしはSwift 61件とRegression 5群が成功。9変異ともコンパイル後の意図したassertionで失敗した。compile失敗・0件実行・timeoutを検出成功としていない。

|変異|隔離コピーで壊した契約|補強後の検出|
|---|---|---|
|M01|Rect/Point flipを恒等変換へ|G09/G10で3 assertion失敗。監査時は57件すべて通過していた|
|M02|FrameTrackerへ空の読取IDを渡す|Controller 9 assertion失敗（50/59）。監査時は見逃し|
|M03|followの所有PID一致を常時許可へ|Controller 3 assertion失敗（56/59）。監査時は見逃し|
|M04|permitのcommit済み記録を削除|既存P01/P04で3 assertion失敗。高価値の安全条件を維持|
|M05|workerのmodal判定を無効化|AXのvalidateFocus拒否が失敗（101/102）|
|M06|DragSurfaceの初期pointerをzeroへ|gestureのdown時座標assertionで失敗|
|M07|MainRunLoopをdefault modeのみに限定|eventTracking内配送のassertionで失敗（101/102）|
|M08|popup後の対象妥当性guardを除去|選択した後に対象を無効化するMenuケースで失敗|
|M09|縦復元で通常最大化の履歴を読む|Controller 5 assertion失敗（54/59）|

全変異のexitは1。M01/M04はSwift test、残りは指定Regression suiteを実行した結果であり、全suiteを9回実行したとはしていない。選択的な退行検出の証拠であり、全branch coverageや網羅的mutation scoreではない。

変異後は隔離コピーの全ファイルがコピー時点へ戻ったことをSHA-256で確認し、そこで `/bin/bash scripts/build-app.sh` と `--lab` を実行。両bundle生成・`codesign --verify --strict` が成功した。通常版 `dist/Transom.app`／`dist/TransomLab.app` は差し替えず、起動・終了・設定変更もしない。

独立レビューで、AX呼出しの置換漏れリスク、fixture受理枠の不足、menu取消の別条件による偽成功、実pointerへの依存を指摘し、それぞれ隔離検査・二段階配置試験・選択後の文脈変更・固定pointer試験で対応した。旧execute結果のonStatus通知は既存方針のままであり、要求target/permitの保護と表示通知の抑止を同一視しない。

未検証：実AX IPC／native NSMenuのkeyboard操作／実マウス／hidden viewへのOSイベント配送／第三者アプリ／複数画面・Spaces・Mission Control／他OS・Intel。P0-01以外の手動受入28項目は再実施していない。停止時monitor解除のfake試験を、TCC・実global monitor受入とは数えない。

証拠（Git非追跡）：`dist/test-reinforcement-20261023/verify.log`、`reinforcement_mutations.py`、`mutation-results.json`（全入力hash・差分・exit・assertion要約）、`M00`〜`M09`の各ログ、`app-bundle.log`／`lab-bundle.log`、`snapshot/`。通常Regressionの生成物・source-hashes・個別ログは `.build/regression-0p7ref_1/`、snapshot内の各fixture出力先は各Mログに記録。

## 2026-10-23：全テストの価値・本番接続を監査

環境：macOS 27.0.1（26A434）／arm64／Xcode 27.1（27A9275）／Swift 6.4（swiftlang-6.4.0.34.1）・言語モード5。

基準コミット`a94548ef42891b53a5c825376c581b0a6a5297bf`の全57テスト、静的チェック、Labと受入29項目、現存するローカル補助試験7ファミリーを監査した。[テスト監査台帳](TEST_AUDIT.md)に各テストの仕様・本番接続・重複・限界と改善候補を記録。製品／テストコードの修正・削除は行っていない。

- `/bin/bash scripts/verify.sh`が成功。Core 53件／10 suite、App 4件／2 suite、計57件／12 suite。両製品コンパイル、ソース配置・plist・shell構文を確認した。
- 追跡ファイルの隔離コピーで、無変更baselineは57/57成功。Rect/Pointの座標変換を恒等関数へ変更、FrameTrackerの読取IDを空配列へ変更、followの所有PID検証を常時許可へ変更した3つの独立試験も各57/57成功し、既存suiteがこれらの誤実装を検出しないことを確認した。
- 対照としてpermitのcommit済み記録を除去した試験では、P01/P04の2テストが計3 assertion失敗（全57件中55成功、exit 1）。コンパイル失敗ではなく、意図した一回実行契約の破壊を検出した。
- 隔離コピーを元のソースへ戻したことを全追跡ファイルのハッシュ比較で確認し、そのコピーで`/bin/bash scripts/build-app.sh`と`--lab`を実行。両アプリのbundle生成と`codesign --verify --strict`が成功した。
- 台帳とソースのテスト名を機械照合し、57件に収録漏れ・重複なし。独立レビュー2件と親レビューを実施した。

未検証：実GUI・実AX・第三者アプリ・実マウス・複数画面・他OS/Intel、P0-01以外の受入28項目の再実施。過去の補助ハーネスはソースと保存結果の監査のみで再実行していない。通常版`dist/Transom.app`と稼働プロセスは差し替え・再起動していない。

証拠（Git非追跡）：`dist/test-audit-20261023/`に`verify.log`、`audit_mutations.py`、`mutation-results.json`、`M00`〜`M04`の各ログ、`app-bundle.log`／`lab-bundle.log`、隔離コピーと両bundleを保存。mutationの成功件数はテスト品質の監査証拠であり、変更した誤実装が正しいという意味ではない。

## 2026-10-22：高速追跡の所有者照合とbash 3.2互換性

環境：macOS 27.0.1（26A434）／Apple M1 Max・arm64／Xcode 27.1（27A9275）／Swift 6.4（swiftlang-6.4.0.34.1）・言語モード5／macOS標準bash 3.2.57。

Fable 5.1への読み取り専用相談と親レビューを経て、追跡時の所有PID欠落と検証スクリプトの空配列展開を根本修正した。採否の理由は `REVIEW.md` の同日記録を参照。

確認した結果：

- 修正前の `bash scripts/verify.sh`、修正後の `/bin/bash scripts/verify.sh` が成功。Core 53件／10 suiteとApp 4件／2 suite、合計57件／12 suite。両アプリのコンパイル、ソース配置・plist・シェル構文も成功した。
- 実FrameTracker・実AppController.follow・実ServerWindow・Core座標処理に模擬メタデータを与え、同じ8ケースを比較した。旧版4/8、修正版8/8成功。異PID・同IDの枠は位置が変わらない場合も非表示となり、targetFrame・followedAt・配置を変更せず当該メニューだけ取り消す。同PIDの移動・同枠、2窓独立、異PIDと正常窓の混在、無関係メニュー・欠損サンプルの扱いも確認した。WindowServer・パネル・画面構成はインメモリーのfixtureであり、実OSでのID再利用やGUIを観測した試験ではない。
- 実verify.shを `/bin/bash` 3.2で動かす隔離試験で、pluginディレクトリなしの場合の旧版 `TEST_ARGS[@]: unbound variable`（exit 1、test呼出0回）を再現。修正版はpluginあり・なし両条件でexit 0、意図した引数のtest呼出が各1回。xcrunは引数記録用shimなので、この試験自体はSwift build/testの成功証拠ではなく、実ビルド・テストは前項で別に確認した。
- 担当ソースの隔離コピーで `/bin/bash scripts/build-app.sh` と `/bin/bash scripts/build-app.sh --lab` が成功。生成した両アプリを `dist/review-20261022/` に保存し、コピー後も `codesign --verify --strict` が成功。通常版は `Authority=Transom`。`--capabilities` はexact-window-idとprivate-relative-orderingがtrue（APIの存在確認であり、実GUIの互換性確認ではない）。
- `git diff --check`、英語Localizable.stringsの `plutil -lint` が成功。独立した最終差分レビューで追加の確定P0〜P2指摘なし。

未検証：修正版を起動した実GUI受入、実マウス、実AX、実OSでのwindow ID再利用、複数ディスプレイ・Spacesを含む `ACCEPTANCE.md` 全項目の再実施。通常版 `dist/Transom.app` と稼働中プロセスは差し替え・再起動していない。同PID内の世代は従来どおりAXの照合に依存し、今回のPID修正で完全な誤操作排除を証明したとはしない。

証拠（Git非追跡）：`dist/review-20261022/` にアプリ2本、通常検証・ビルドログ、Fable応答、`tracking/`（旧版・修正版の比較ソースと8ケース結果）、`verify/`（bash互換性の旧版・修正版結果）、`transition/`（不採用候補の模擬AX試験）を保存。回帰用ハーネスは通常のSwiftテスト数に含めていない。

## 2026-10-18：追跡の初動・索引構築・座標源の3点を改善

環境：macOS 27.0.1（26A434）／Apple M1 Max・arm64／Xcode 27.1／Swift 6.4・言語モード5。修正分類は根本修正（下記3経路の待機・重複処理・座標源の競合の除去）。別プロセス間の一体移動は採用せず、既存の位置追跡方式を改善した。ブラウザの追従不良の全原因を確定・解消したという意味ではない。

採用した変更と検証：

|候補|変更|確認結果|
|---|---|---|
|動かし始めの待機|local/globalのマウス通知で追跡を開始し、最初の計測を即時実行。以後は既存240Hzタイマーと終了後0.3秒の追跡を維持|所有するNSApplicationのイベント配送テストで、通知から計測まで約0.022ms、sendEventが戻る前に1回。連続通知の追加即時計測0回、停止後callback・計測0回、再開後各1回。イベントは同一オブジェクトのまま対象窓へ届いた|
|MainActor上の重複計算|不変のServerSnapshotでbyID・orderingを一度だけ構築し、valid/render等の参照で再利用|実structを旧版と比較。240窓・16回参照・400 snapshotsの構築込み中央値が21.017→1.407ms。16窓は2.220→0.230ms、80窓は7.118→0.542ms。重複IDのfirst wins、順序、全メタデータの意味を維持|
|AXの移動先と表示座標の食い違い|AX移動完了後もFrameTrackerでWindowServerの枠を取得し、タイマーと同じ座標源でバーを配置|実callback・FrameTracker・CG取得コードを使い、論理的な移動完了が実際の窓移動より先行する条件を60段階で注入。完了直後の相対位置誤差は旧版最大8pt→新版0pt、最終誤差は両方0pt|

計測の範囲：初動テストは実ソースから監視登録・解除部分を抽出し、FrameTrackerをそのまま使用した。WindowServerはstubで、実際のグローバルマウス入力は送っていない。補助比較の実50ms Timerでは、イベント位相約5/25/45msで初回計測まで44.74/24.32/4.71ms待った。これは旧AppController全体の実行や実マウスの遅延測定ではない。索引比較はSwift -Oのマイクロベンチマークで、CG/AX/AppKitを含まず、アプリ全体が15倍速くなったという結果ではない。参照1回はほぼ同等、参照0回では事前構築分の費用が増える。座標テストは所有するNSWindow/NSPanelの実枠を同時に読み、AX相当の完了通知と表示更新の間に8ms設定の遅延を注入した（TimerやWindowServerでさらに遅れることはある）。AX IPC自体、ブラウザ固有の遅延、AppController全体の描画・順序制御はこのテストに含まない。

回帰確認と反映：

- `bash scripts/verify.sh` 成功。既存Core 53件／10 suiteに加え、新しいmacOS Appテスト4件／2 suiteが成功。snapshotの重複ID・不変性、追跡の即時計測・重複start・停止再開を確認した。
- `bash scripts/build-app.sh --release` と `bash scripts/build-app.sh --lab` 成功。両アプリの署名検証成功、通常版は `Authority=Transom`。`--capabilities` のexact-window-idとprivate-relative-orderingはtrue（後者を追従方式に採用したという意味ではない）。
- 旧通常版（PID 82021）のパス・UID・実行ファイルSHAを確認して退避・終了し、新通常版を固定パス `dist/Transom.app` から起動（PID 54510）。SHA-256は `1971ed87df7bd81e81f3b0c1f39cab20a648f1bc40f18914607c0f413e212edb`。設定や権限は追加・変更していない。
- 新通常版とLabで、CG window ID 43157/43155に対しバー43158/43163がそれぞれ上30pt、幅680ptで一致し、直後の背面に並ぶことをメタデータで確認。78ptのパネルのうち48ptは従来の背面帯で、対象窓に隠れる構成を維持した。
- 独立した差分レビューで確定P0〜P2の指摘なし。AXのpermit・focus・exact ID・generation確認とアプリごとのシリアルキュー、空間不足時の非表示、順序確認は変更していない。

未検証：Labのネイティブタイトルバーに操作ツールでドラッグを1回送ったが、対象枠は移動せず、ドラッグ試験として未成立。実マウスでのSafari/Chrome、グローバル通知の実入力遅延、連続リサイズ、Spaces、複数画面は未確認。3点の内部経路の改善を、実ブラウザが完全に密着して動く証明とはしない。

証拠：Git非追跡の `dist/tracking-improvements-20261018/` に旧通常版、実ソース抽出ハーネス、比較結果JSON、ビルド・テストログ、稼働時のID・枠の記録を保存。ハーネスの入力・仮定は各READMEに記載。元の作業先は `/tmp/transom-tracking-20261018/`。論理座標の旧callbackと索引の旧structはcommit `c361b01a12512a7c6ff7d6e30602b813ed9cfc79` を基準とした。

## 2026-10-18：別プロセスのウィンドウとの一体移動を検証

目的：現在の位置追跡を置き換え、WindowServerに対象窓と外付けバーを一緒に移動させられるかを独立した検証アプリで調べた。本体の実装変更ではない。

環境：macOS 27.0.1（26A434）／Apple M1 Max・arm64／Xcode 27.1／Swift 6.4・言語モード5。SIP有効。注入・権限追加・他プロセスのconnection IDの使用は行わず、各プロセスは自身のconnectionだけを使用した。通常版Transomは同じPIDで継続し、実行ファイルのSHA-256も検証前後で一致した。

方法：通常のNSWindowと独立NSPanelを作り、対象窓だけを60段階で右240pt・上120ptへ動かした。対象幅を260ptにして通常版Transomのバー表示対象から外した。別プロセス条件では、起動した子プロセスが自身の窓を作成・移動し、バー側がその正確なwindow IDとPIDを照合した。バーの位置を追いかける処理は入れていない。MainActorでCATransaction.flush後、両窓のCG枠を1回の問い合わせで取得して相対位置の変化を測定した。タイマー設定は240Hzだが、実際のサンプル数は条件ごとに異なる。新規窓の表示アニメーションは検証アプリ内で無効にした。

|条件|対象窓の移動方法|バーの最終移動量（CG座標）|相対位置のずれ|サンプル数|
|---|---|---|---|---|
|同一プロセス・公開addChildWindow|NSWindow.setFrameOrigin|(+240, -120)pt|全サンプル0pt|106|
|同一プロセス・非公開movement group|CGSMoveWindowWithGroup|(+240, -120)pt|全サンプル0pt|144|
|別プロセス・非公開movement group|所有プロセスからCGSMoveWindowWithGroup|(0, 0)pt|最終X=240pt、Y=120pt|134|
|別プロセス・movement＋ordering group|所有プロセスからCGSMoveWindowWithGroup|(0, 0)pt|最終X=240pt、Y=120pt|155|

表の全条件で対象窓自体は(+240, -120)pt移動した。非公開APIの登録・解除とグループ移動60回はすべて戻り値0だったが、別プロセス条件ではバーの観測座標は全サンプルで不変だった。APIの戻り値0だけを連動成功とは扱わない。公開addChildWindowは戻り値による成否判定ではなく、実枠の計測を成功の根拠とした。

追加比較：NSWindow.setFrameOriginによる単体移動では、movement groupだけの同一プロセス条件でもバーは動かなかった。別プロセスのmovementのみ・orderingのみ・両方の各条件もバーは不動。移動方法で結果が変わるため、これらをグループ移動の比較と混同しない。自動移動の有効な計測は計8条件。独立レビューで親子IDの順・ABI参照・PID照合・CG同時取得・結果の解釈を確認した。

通常のタイトルバードラッグも操作ツールで2回試みたが、対象窓自体の座標が変わらず、移動試験として未成立だった。静止した2窓のずれ0ptを追従成功には数えていない。初期の計測コードで発生したCFArrayへのIDの渡し方・CGFloatの型変換の不備は修正してから上記を測定した。

結論：このOS・検証アプリで、バー所有プロセスの通常connectionから登録する経路では、別プロセス間の一体移動を実証できなかった。この方式を本体へ採用する根拠は得られていない。グループ構成自体のreadbackはなく、権限制約・connection単位の登録・そのほかの原因のどれかは未特定。「macOSでは不可能」「SIPが原因」とは断定しない。

未検証：実マウスによるネイティブドラッグ、Safari／Chromeそのもの、リサイズ、Spaces、複数画面、別OS。検証用ウィンドウ・プロセスは終了済み。通常版のバイナリ・設定・起動状態と普段のブラウザは変更していない。

証拠：Git非追跡の `dist/attachment-probe-20261018/` に独立ハーネス、ビルド手順、環境記録、全座標、`verified-summary.json` を保存。表は `run3-public` と `run4-{group-local,group-cross,both-cross}`。ドラッグ試行は `run5-manual-both-cross`・`run6-manual-both-cross` で、静止条件として別扱い。

API宣言・引数順の確認先： [Apple addChildWindow](https://developer.apple.com/documentation/appkit/nswindow/addchildwindow%28_%3Aordered%3A%29)、[旧yabaiの宣言と使用例](https://github.com/koekeishiya/yabai/blob/v3.3.10/src/osax/payload.m#L41)。後者はDock内で動くscripting additionの例であり、通常プロセスから使える証拠としては流用していない。コードは検証用に独立して記述した。

## 2026-10-18：取消後のAX送信とカスタム背景色のレビュー修正

環境：macOS 27.0.1（26A434）／Apple M1 Max・arm64／Xcode 27.1（27A9275）／Swift 6.4（swiftlang-6.4.0.34.1）、Swift言語モード5。

確認した結果：

- 修正前後の `bash scripts/verify.sh` 成功。53件／10 suite、Transom・TransomLabのコンパイル、ソース配置・plist・シェル構文を確認した。追加で英語Localizable.stringsの `plutil -lint` と `git diff --check` も成功した。
- 旧commit `ec9ecd3d2e92b3634fe06eb108d7593bda0250d4` と修正版のAXAppWorker実ソースを同じ検証ハーネスでコンパイルした。CoreとRuntimeModelsも実ソースを使用し、AXとWindowServerはテスト用応答へ置換、直接のAXUIElementPerformActionだけ呼出先をFakeへ変更した。focus・move・reserveの制御フローは変更していない。読み取りの戻り直前にpermitまたはworker lifetimeを取り消す12ケースで、旧版は取消後に1〜4回の副作用を送信し、修正版はすべて0回。有効操作3ケースも成功し、修正版は15/15成功した。実AX IPCや実アプリへの操作は行っていない。
- 旧版と修正版のHeaderView実ソースをAppKitでコンパイルし、3ボタンのcontentTintColorとホバーイベントを比較した。黒・白背景、フォーカス切替、閉じるホバーと解除、システム標準色の7ケースで旧版は4件失敗、修正版は7/7成功した。実マウスや画面上の描画の確認ではない。
- 担当差分を含む一時コピーで `bash scripts/build-app.sh` と `bash scripts/build-app.sh --lab` が成功。両アプリは `Authority=Transom`、`codesign --verify --strict` 成功。成果物は `dist/review-20261018/` に保存し、コピー後も署名を確認した。
- 通常版 `dist/Transom.app` と稼働中プロセスは差し替え・再起動していない。検証用ソース、バイナリ、ログはGitに含めない。

未検証：修正版を起動した実アプリでのAX応答遅延中の取消、操作ボタンの画面描画と実マウス、複数ディスプレイ・Spacesを含む `docs/ACCEPTANCE.md` の全受入項目。送信済みIPCの取消や最後の許可確認と送信の間の原子性は保証しない。

証拠：`/tmp/transom-review-20261018-baseline.log`、`/tmp/transom-review-20261018-final-verify.log`、`/tmp/transom-review-20261018-regression/{old,new}.log`（再実行は同ディレクトリの `run.sh`）、`/tmp/transom-review-20261018-header/{baseline,fixed}.log`、`/tmp/transom-review-20261018-app-build.log`、`/tmp/transom-review-20261018-lab-build.log`。

## 2026-10-15：Fable相談を踏まえた状態管理・ウィンドウ操作のレビュー修正

環境：macOS 27.0.1（26A434）／Apple M1 Max・arm64／Xcode 27.0（27A266a）／Swift 6.4（swiftlang-6.4.0.34.1）、Swift言語モード5。

Fable 5.1（実行結果の `canonicalModel=claude-fable-5-1` を確認）へ読み取り専用で相談し、親レビューで採用した8件を根本修正した。対象と不採用案の理由は `docs/REVIEW.md` の同日記録を参照。独立した最終差分レビューでは追加の確定P0〜P2指摘はなかった。

確認した結果：

- 修正前の `bash scripts/verify.sh` は44件／7 suite成功。修正後は53件／10 suite成功し、Transom・TransomLabのコンパイル、ソース配置・plist・シェル構文の確認も成功した。
- 旧HEADのジェスチャ処理と修正後の処理へ同じ1→2→3クリック列を入力した。旧コードはダブルクリック判定2回で期待値1回に失敗し、修正後は1回で成功した。実マウスのGUI操作とは区別した共通ロジックの再現確認である。
- 新規9テストで、一覧に存在するが属性更新に失敗した窓の保持と実際に消えた窓の除去、トリプルクリック、画面上部・複数画面でのドラッグ座標、アプリに補正された最大化枠からの復元と縦・通常最大化の履歴分離を確認した。
- `bash scripts/build-app.sh --lab` 成功。稼働中の本体を保護するため、本体はHEADの一時コピーへ担当ソース・テスト差分を重ねて `bash scripts/build-app.sh` を実行し、成功した。両アプリの `codesign --verify --strict` が成功した。
- 修正版本体を `dist/review-20261015/Transom.app` に保存し、コピー先でも署名検証に成功した。既存の `dist/Transom.app` と稼働中プロセスは差し替え・再起動していない。ビルド成果物と一時ログはGitに含めない。
- 既存本体のバー表示、検証用Labの起動・終了を確認した。操作ツールで対応する外付けバーを安定して選択できず、メニュー展開の成功は確認できなかった。修正版本体は未起動であり、この操作を修正版のGUI受入合格とはしていない。

未検証：サイズ制約のある実アプリにおけるAX取得値とWindowServer反映後の枠の一致・最大化からの復元、実マウスでのトリプルクリックとドラッグ、動的メニュー変更・メニュー要求の再入、実アプリでの部分的AX取得失敗、複数ディスプレイ・Spacesを含む `docs/ACCEPTANCE.md` 全項目の再実施。共通ロジックの成功をこれらの実機成功へ読み替えない。

証拠：`/tmp/transom-review-20261015-baseline.log`、`/tmp/transom-review-20261015-final-verify.log`、`/tmp/transom-review-20261015-gesture-repro.log`、`/tmp/transom-review-20261015-final-app-build.log`、`/tmp/transom-review-20261015-lab-build.log`、`/tmp/transom-review-20261015-fable-report.txt`。

## 2026-10-02：上端ダブルクリックによる縦方向最大化

環境：macOS 27.0.1（26A434）／M1 MacBook Pro・arm64／Xcode 27.0（27A266a）／Swift 6.4（swiftlang-6.4.0.34.1）、Swift言語モード5。実機確認時の使用可能領域は(0,33,1728x994)、外付けバー30pt。

上端5ptの空き部分をダブルクリックすると横位置・幅を保持して上下へ拡張し、再度で縦位置・高さだけを復元する。通常最大化とは復元履歴を分離した。DragSurfaceの座標系を親と同じ上端原点にし、上端と下端の取り違えを修正した。

実機で見つかった配置不良も根本修正した。AXPosition設定直後のAX取得値は移動先だったが、WindowServerでは元の位置が残り、LabのNSWindowDidMoveイベントがその後に連続して届いた。移動アニメーション中にAXSizeを設定すると、その途中の位置を基準に高さが切り詰められた。診断用の150ms待機でも改善しなかった。位置／サイズを各1回だけ設定する既存の順序を維持し、1段目がWindowServerの実際の枠へ反映された後に2段目を送るよう変更した。完了時も実際の枠と厳密なAX対象・フォーカスを照合する。追加の固定タイムアウトや書込みの再試行、ロールバックはなく、既存の5秒OperationPermitで取消可能。AXはアプリ別キュー、CGメタデータ取得はMainActorに閉じ込めた。最終枠の許容差は従来の2ptを維持する。

確認：

- 診断ビルドをLabのフォーカス中の1枚だけに限定して物理ダブルクリックを実施。B（2231）は(240,439,680x448)→(240,63,680x963)。横位置と幅は不変、画面底との差は1ptで既存許容差内。再度の上端操作で元の枠へ完全復帰。A（2229）の枠は全過程で不変。
- 下端のダブルクリックは通常最大化(0,63,1728x963)、中央のダブルクリックで元の枠へ完全復帰。
- 縦最大化→通常最大化→通常復元で縦最大化状態へ戻り、続く縦復元で元の(240,439,680x448)へ完全復帰。履歴が混ざらないことをWindowServerのIDと枠で照合。
- 横方向ドラッグを外付け／ネイティブの両方で操作したが、今回の操作ツールでは位置変化を確認できなかった。横位置・幅を手動変更した後の縦復元は未確認として残す。これを成功扱いしていない。
- 診断コードを除いた作業ツリーで`bash scripts/verify.sh`成功（44件／7 suite、両アプリのコンパイル）。`build-app.sh`と`--lab`で固定の`dist`へ構築し、両方の`Authority=Transom`と`codesign --verify --strict`成功。通常版を起動し、Finderを含む通常アプリのバー表示を確認。通常版では操作ツールが同名パネルのうちFinderを選択するため、Labの縦操作の追加再実行はしていない。診断ビルドで確認した配置・ジェスチャ処理と通常版の実装は同一。検証用Labを終了し、通常版Transomを稼働させている。

証拠：`/tmp/transom-vertical-final-verify-20261002.log`、`/tmp/transom-vertical-production-build-20261002.log`、`/tmp/transom-vertical-production-lab-build-20261002.log`、`/tmp/transom-vertical-production-started.json`、`/tmp/transom-vertical-runtime-20261002.log`、`/tmp/transom-vertical-final-before.json`、`/tmp/transom-vertical-final-expanded.json`、`/tmp/transom-vertical-final-restored.json`、`/tmp/transom-vertical-full-expanded.json`、`/tmp/transom-vertical-full-restored.json`、`/tmp/transom-vertical-history-vertical.json`、`/tmp/transom-vertical-history-restored.json`。診断用の表示制限・AX計測・Labイベント計測はGitと通常版に含めない。追加権限・SIP変更なし。第三者アプリ・複数画面・Spaces切替の全体再検証は未実施。

## 2026-10-02：クリック・複数窓フォーカス・メニュー下段の復旧

環境は同日の下記記録と同じ。修正分類は根本修正。下記の初回対応で残っていた問題を追加調査した。

- 一時非表示の直後にマウスイベントが届き、ヒット対象が消えてボタンが発火しない経路を確認。前後順が乱れたら公開APIで直し、同じMainActorの処理内でWindowServerを再読して`OrderingPolicy`を確認する。成功した配置情報を次の判定へ引き継ぎ、確認済みのバーを古い情報で再び隠さない。新たに順序が乱れた場合は即時修復し、未解決の配置失敗だけ従来の間隔で抑制する。確認できなければバーは非表示のまま。
- 同名2窓でB（ID 1631）の`AXRaise`成功後もA（1628）がフォーカス先に残り、0.6秒後に`focused-window`で拒否される事実を記録。アプリの`AXFocusedWindow`は変更不可、対象窓の`AXMain`は変更可能だった。対象の`AXMain`を設定する修正後、Aが前面の状態からBの外付けメニューを1回クリックし、実際のフォーカスIDが1631になって厳密な照合を通った。照合条件は削除していない。
- 利用者が「1回で開くがメニュー下半分が欠ける」と報告。バーのviewに結びつけていたNSMenuを、画面座標を使う独立表示に変更した（[Appleの公開API](https://developer.apple.com/documentation/appkit/nsmenu/popup(positioning:at:in:))）。変更後、利用者が上下の項目を完全に見えると確認。WindowServerでも高さ58ptのメニューがlayer 101で対象窓より前面にあることを確認。

実機確認：

- 修正の診断ビルドで物理クリックの経路を確認。Aの保存は`2026-10-02T07:44:14Z SAVE window=A id=1628`、Bの保存は`2026-10-02T07:50:42Z SAVE window=B id=1631`に記録。保存先のA.txt／B.txtの本文もそれぞれ対応する窓。各操作は1要求で、AXPressの再試行なし。
- 独立表示の新メニューを外付け「ファイル」の1回クリックで開き、Down・ReturnでBへ保存。記録は`2026-10-02T07:58:06Z SAVE window=B id=1631`の1件。Down・Down・Returnで下段の「検証用シートを開く」が動作。シート中はBのバーが非表示となり、シートを閉じると復帰。
- 外付けの閉じるを1回クリックし、B（1631）だけが終了、A（1628）が残ることをAXの本文表示とWindowServerのIDで照合。表示更新ツールはバー消失で`noWindowsAvailable`になったが、閉じるの再実行はしていない。
- 診断コードとTransomLabだけの表示制限を除いた完成版で、通常アプリ（ChatGPT表示のCodex窓）の外付け「ファイル」を物理クリック1回で開き、高さ152ptの独立メニュー（layer 101）が表示されたことを確認。Escapeで取消、コマンド実行なし。
- 完成版のFinderの外付け「ファイル」もAX経路で展開。WindowServer上で高さ538ptのメニューがlayer 101で前面にあり、対象Finderがfrontmostであることを確認。Escapeで取消、実コマンド実行なし。
- 作業ツリーと担当差分だけの一時コピーで`bash scripts/verify.sh`成功。44件／7 suite、両アプリのコンパイル成功。一時コピーで`build-app.sh`と`--lab`成功、`Authority=Transom`と`codesign --verify --strict`成功。固定の`dist/Transom.app`／`dist/TransomLab.app`に反映。既存の未commitの縦方向最大化は配布物に含めていない。
- 一時的に非表示にしたFinderは非表示解除を確認（`isHidden=false`）。追加権限、SIP変更、疑似ショートカットへの置換はなし。検証用Labを終了し、通常版Transomを起動している。

範囲と制約：今回の不具合経路を実機で確認した。すべての第三者アプリ、Spaces切替、複数画面、ドラッグ／ダブルクリック等の受入項目全体をmacOS 27で再実施したという意味ではない。初回記録の複数窓フォーカス拒否とメニュー欠けは、上記修正・再確認で解消した。

証拠：`/tmp/transom-recovery-diagnostic.log`、`/tmp/transom-recovery-final-runtime.log`、`/tmp/transom-recovery-final-verify.log`、`/tmp/transom-recovery-owned-verify.log`、`/tmp/transom-recovery-owned-build.log`、`/tmp/transom-recovery-owned-lab-build.log`、`~/Library/Application Support/TransomLab/events.log`。ログと診断コードはGit・配布物に含めていない。文書名・メニューラベルを追加ログに出していない。

## 2026-10-02：外付けバーのクリック時の前後順変更を抑制

環境：macOS 27.0.1（26A434）／M1 MacBook Pro・arm64／Xcode 27.0（27A266a）／Swift 6.4（swiftlang-6.4.0.34.1）、Swift言語モード5。

診断ビルドでは、前後順の照合が失敗してバーを透明化した直後に、そのバーへmouse-down／mouse-upが届き、ボタンの実行処理が呼ばれない状態を記録した。これは報告されたちらつきと整合するが、macOS更新で変更された内部処理までは特定していない。

`ActionButton`・`DragSurface`・`HeaderView`の各ヒット対象で、AppKitの`shouldDelayWindowOrdering(for:)`と`preventWindowOrdering()`を使用し、クリックによるバー自身の自動前面化を抑える。ボタンは最初のクリックを明示的に受け付け、通常のNSButtonの処理へ渡す。対象窓の正確なID・フォーカス・文脈の照合、アプリ別AXキュー、OperationPermitによるAXPressの一回実行は変更していない。

確認した結果：

- 作業ツリーで`bash scripts/verify.sh`成功。Transom・TransomLabのビルドと44件（7 suite）のテストが成功。
- 今回のクリック処理の差分だけを含む一時コピーでも`verify.sh`成功。同じコピーで`bash scripts/build-app.sh`と`--lab`成功。既存の未commitの縦方向最大化の変更は配布物に含めていない。
- 固定パスの`dist/Transom.app`・`dist/TransomLab.app`を更新。`Authority=Transom`と`codesign --verify --strict`成功を確認。新しい権限の付与や設定変更は実施していない。
- CUAによるAX操作で、TransomLabの外付けアプリメニューと「ファイル」メニューの展開、Escによるアプリメニューの取消を確認。
- 外付けの「検証保存」を1回選択し、`~/Library/Application Support/TransomLab/events.log`に`2026-10-02T06:53:19Z SAVE window=A id=1428`の1件だけが記録されたことを確認。
- 外付けの閉じるボタンを1回操作し、B（window ID 1430）が閉じ、A（1428）が残ることをAXの本文表示とWindowServerのIDで確認。閉じる操作の再試行はしていない。

未確認・制限：自動操作でも操作前後にバーの再配置・一時非表示が発生したため、通常のマウスで「1回で毎回開く」「ちらつきが解消した」ことの合格にはしていない。2窓が開いている間、Aのメニュー操作は`focused-window`の不一致で拒否された。Bを閉じた後のAではメニュー展開と保存が成功した。このフォーカス拒否の原因、実マウスでの連続クリック、ドラッグ、ダブルクリック、他アプリでの再現解消、Spacesの回帰確認は未完了。既存の合格記録は当時のOSと手順に限定され、macOS 27での合格を意味しない。

今回のログ：`/tmp/transom-final-verify-20261002.log`、`/tmp/transom-final-snapshot-verify-20261002.log`、`/tmp/transom-final-build-20261002.log`、`/tmp/transom-final-lab-build-20261002.log`、`/tmp/transom-interaction-20261002.log`、`/tmp/transom-fixed-interaction-20261002.log`。これらは一時ファイルであり、Gitには含めていない。診断用の追加ログコードは配布物に含めていない。

## 作成時（2026-09-10）の記録

日付：2026-09-10

|項目|結果|
|---|---|
|作成環境|Linux x86_64|
|Swift|6.2.1、Swift言語モード5|
|TransomCoreのコンパイル|実行済み・成功|
|XCTest共通ロジック|34件を実行、失敗0|
|AppKitソースとLabのSwift構文パース|実行済み・成功。SDKの型チェックではない|
|シェルスクリプトのbash構文|実行済み・成功|
|Info.plist / LabInfo.plistの構造|実行済み・成功|
|必須ファイル・AX境界の構成チェック|実行済み・成功|
|Mac版のSwift型チェック|未実行|
|CブリッジのMac SDKコンパイル|未実行|
|Macアプリのリンク・署名・起動|未実行|
|AX権限・メニュー・フォーカスの実機確認|未実行|
|Z-order・Spaces・複数画面の実機確認|未実行|
|GitHub Actions|設定ファイルのみ作成。実行していない|
|公開配布向け公証|未実行|

実行ログは `test-results-core.txt` と `verification-log.txt`。上記はLinux作成時点のXCTestによる結果である。

2026-09-16のMac実機引き継ぎで、テストはXCTestからSwift Testing(`import Testing`、`@Suite`/`@Test`/`#expect`)へ移行した。理由は、Xcode未インストールのCommand Line Tools環境にXCTestが含まれず `xcrun swift test` が失敗するため。テスト名・件数(34件)・検証内容は変えていない。Command Line Toolsのみの環境では既定ビルドシステムがTestingマクロのプラグインパスをフロントエンドへ渡さないため、`scripts/verify.sh` が `-Xswiftc -plugin-path` で明示指定する。

## 34件の内訳（2026-09-17の追加・書き換えを経て、現在は40件）

Geometry 10件（現在11件）、HeaderLayout 4件、Identity/Focus 7件、OperationPermit 4件、Presence 3件、Ordering 6件。

同名窓や同一窓の別文書の拒否、タイムアウト後を想定した実行の一回性、取消、期限切れ、100並列要求に対する1回だけのcommit、AXエラーと窓終了の区別、誤った重なり順、複数ディスプレイの負座標、元の操作部に重ならない配置を共通ロジックで確認した。

これらは実際のAppKit・AX・WindowServerをモックしてその互換性を証明するテストではない。実機側で `HANDOFF.md` に従い、コンパイルおよび `ACCEPTANCE.md` を実施する必要がある。

## 引き継ぎ後の追記欄

OS/CPU/Xcode/Swift：macOS 26（Darwin 25.6.0）／Apple Silicon（arm64）／Xcode未インストール（Command Line Toolsのみ、SDK MacOSX27.0）／Swift 6.4（swiftlang-6.4.0.34.1）。日付 2026-09-16。

追記（2026-09-17）：Xcodeをインストールし `sudo xcodebuild -license accept` 後、Xcodeツールチェーン（同じくSwift 6.4）で `bash scripts/verify.sh` を再実行し、ビルドと34件のテストが成功した。以降の `dist/Transom.app` は自己署名証明書 `windowsbar`（`CODESIGN_IDENTITY`）で署名している。アドホック署名では再ビルドごとにアクセシビリティ許可が失効し、AppControllerが走査を行わずアイドルになることを `sample` で確認したため。

実行したコマンド：`bash scripts/verify.sh`（Transom・TransomLabのビルドと34件のテストが成功）、`.build/out/Products/Debug/Transom --capabilities`（`exact-window-id=true`、`private-relative-ordering=true`）、`bash scripts/build-app.sh`、`bash scripts/build-app.sh --lab`（`dist/Transom.app`、`dist/TransomLab.app` を生成、アドホック署名の検証成功）。

型・リンクエラーの修正：Mac SDKでの型エラー・リンクエラーは発生しなかった。修正したのは (1) XCTest不在によるテストのSwift Testing移行、(2) macOS 14で非推奨かつ無効な `activateIgnoringOtherApps` の除去とAX `kAXFrontmostAttribute` によるフォーカス経路の追加（`docs/REVIEW.md`）、(3) `SLSGetWindowLevel` の第3引数型を `int64_t *` から `int *` へ訂正（yabai extern.h準拠）。

実機で合格したテスト番号（2026-09-17）：P0-01（ビルド＋34件）、P0-02（許可後にAX走査とバー表示を確認）、P0-03（元の操作部を覆わず上に30ptのバー、幾何学的に確認）、P0-04（同名2窓に独立バー）、P0-06（Aのバーのコピーでクリップボード＝Aの行）、P0-07（Aのバーの検証保存で `window=A`）、P0-08（Bのバーの検証保存で `window=B`）、P0-09（メニュー中の別アプリ切替で0.25秒以内に取消）、P0-10（メニュー中の対象クローズで0.25秒以内に取消、修正後）、P0-11（シート表示中はバー非表示、修正後）、P0-12（AX応答停止プロセスに巻き込まれず、他窓の追従継続）。P0-05は前面窓が前のとき背面窓のバーが浮かないことを確認（多数窓の網羅は未実施）。P0-10とP0-11で見つかった2件の不具合（NSMenu追跡中の完了通知停止、NSAlertシートの未検知）は修正済み（`docs/REVIEW.md`）。

P1の実機結果（2026-09-17、`docs/ACCEPTANCE.md` に詳細）：合格 P1-01（移動追従）、P1-02（外付けタイトルのドラッグ）、P1-03（上端でバー非表示）、P1-04（空間確保）、P1-05（非表示・最小化・終了）、P1-06（フルスクリーン）、P1-10（キーボード操作）、P1-11（多階層・動的メニュー）、P1-12（連続クリックで要求1回）。追加で合格 P1-08（Space切替と窓の別Space移動で残存なし）、P1-14（33・62・100窓でも全バー一致・浮きなし。CPUは100窓で平均約17%）、P0-05（100窓の重なりで前後順違反0件）。合格 P1-09（Mission Control中はバーが対象窓と共に縮小表示、残存なし。Stage Managerではサムネイルへの誤表示を修正し、中央窓だけにバーが付き切替に追従）。一部合格 P1-13は合格（無効化/再有効化、終了/再起動、画面ロック、ディスプレイ消灯、許可の取り消し/再許可で、保留メニューの取消と保存の不実行、バーの復帰を確認。システムスリープは本機で無効のため未実施）。一部合格 P1-15（バー表示は7アプリ、メニュー展開はテキストエディット・Finder・Claude・Chrome・Safari、実行はTransomLab）。未実施 P1-07（単一ディスプレイのため。Sidecar/AirPlay等で第2ディスプレイを用意すれば検証可能）、P1-13の画面ロック・スリープ・許可取消。検証はアクセシビリティ許可を付与したClaudeアプリ配下のヘルパーから、TransomのAXツリー読み取りと実マウス・キーイベント生成で行った。

未合格・未実行：上記の未実施項目。アプリのアクティブ化経路（activate／activate(from:)／AX frontmost）の単体プローブは実行許可が下りず未計測だが、実アプリでのメニュー実行は成功しているためAX frontmost＋raiseの経路は機能している。

観測した重要事項：非公開のZ-order経路（SkyLightのSLSTransactionSetWindowLevel）はmacOS 26でコード -5（setLevel失敗）を返し使用できなかった。バー表示は公開相対order＋メタデータ照合で正しく機能する。3回失敗で非公開経路を自動停止するよう修正済み（ログ氾濫の解消）。`--capabilities` の `private-relative-ordering=true` は関数の存在を示すのみで、動作可否とは別であることが実機で裏付けられた。

追記（2026-09-17、バー下端の角の隙間埋め）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。`screencapture -l` で撮った窓画像の透明画素を行ごとに数え、テキストエディットとClaude（Electron）の窓の上角が同一の形状で、CALayerの `cornerCurve = .continuous`・半径16ptの描画と行ごとの誤差1px以内（2x）で一致することを確認した。円弧（半径17pt）では端付近で最大6pxずれる。修正後、バー直下の角領域（窓端から20pt四方）に壁紙の画素が0件（修正前は1600画素中255件）。`bash scripts/verify.sh` はビルドと35件のテストが成功。クリックの透過は、システム全体AXの `AXUIElementCopyElementAtPosition` でバー本体はTransomのボタン、帯の透明部分（窓上端から2〜24pt）はテキストエディットの窓、角の塗り部分（窓端から2pt）はTransomの窓と返ることで確認し、窓の移動後も同じ結果だった。検証用の非不透明パネルで `ignoresMouseEvents` をfalseに設定すると透明部分の透過が失われ、`invalidateShadow`・再描画・`isOpaque`/背景色の再設定・枠の再設定・orderOut/orderFrontのいずれでも回復しなかったため、HeaderPanelは `ignoresMouseEvents` を使わず内容ビューの非表示で非表示中の入力を防ぐ方式に変更した。alphaValueの0/1切り替えだけでは透過は失われない。未確認：複数ディスプレイ、Retina以外の1xディスプレイでの角の見え方、将来のOSで角丸半径が変わった場合の追従（`Geometry.windowCornerRadius` の定数）。

追記（2026-09-17、ウィンドウ追従の遅延解消と画面外はみ出し時の表示）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4／表示 1920x1080（2x）60Hz。`bash scripts/verify.sh` はビルドと36件（Geometryにはみ出し配置の1件を追加）のテストが成功。計測は、アクセシビリティ許可のあるClaudeアプリ配下のSwiftヘルパーで、TransomLabの窓（680x448）を対象に、CGEventの実マウスイベントで元のタイトルバーまたは外付けバーの文書タイトル領域を240×160pt／40段階／8ms間隔（約750pt/秒）でドラッグし、その間に `CGWindowListCreateDescriptionFromArray` で対象窓とバーの枠を1ms間隔で採取して「バー下端と窓上端」「x」のずれを求めた。結果はP1-01・P1-02の欄に記載。CPUは、ドラッグ中（1.6秒）に約12〜24%、アイドル時約2.7%（`top` 1秒間隔、対象5窓）。

原因として確認した事実：(1) 修正前はバー位置がCGメタデータの50ms周期の取得でしか更新されず、ドラッグ終了後は0.5秒周期に落ちるため最後の位置合わせが遅れた。(2) 外付けバーのドラッグでは1回の移動ごとに約14回のAX往復（完全なフォーカス検証）を行い、さらに移動要求と同じシリアルキューでAX走査（タイトル等）が走って移動を待たせていた。(3) 背景キューの `CGWindowListCopyWindowInfo` が `SLSConnectionSynchronizeSLSCATransaction` で自プロセスの直前のCAトランザクション完了を接続ロックを握ったまま待ち、メインスレッドの次のコミットがそのロックを待つため、0.5秒のタイムアウトまで両方が停止していた（`sample` でメイン側 `SLSConnectionSetLastSLSCATransaction → _os_unfair_lock_lock_slow`、背景側 `_SLSTransactionWaitSource` を確認）。`CGWindowListCreate` と `CGWindowListCreateDescriptionFromArray` も同じ同期を行うため、呼び出しをメインスレッドへ移し `CATransaction.flush()` 後に読む形で解消（以後、20ms超の読み取り0件、500ms停止0件）。なお `CGWindowListCreate` はSwiftから直接呼べないため、公開APIの薄いCラッパー `WBCopyOnScreenWindowIDs` をTransomBridgeに追加した（非公開APIではない）。

画面外はみ出し：対象窓をAXで x=-650（画面内に30pt）、x=1890（画面内に30pt）、y=962（下端）へ置いたとき、バーが窓と同じx・幅で窓直上（y=窓上端-30）に表示されることをCG枠で確認。y=30（メニューバー直下）では従来どおりバーなし。AppKitによる枠の画面内クランプは起きなかった。

未確認：複数ディスプレイ境界をまたぐ窓のバー表示、120Hz表示での追従、Electron等の応答が遅いアプリでのバー側ドラッグの体感、100窓環境でのドラッグ中CPU。窓を前面化した直後にバーが約0.1秒消えて再表示される挙動（アプリのアクティブ化で全窓がバーより前に出て並べ直すため）は、以前の最大0.5秒から短縮したが残っている。

追記（2026-09-17、Windows風ウィンドウボタン）：macOS 26.6／Apple Silicon／Xcodeツールチェーン Swift 6.4。`bash scripts/verify.sh` はビルドと39件のテスト（ウィンドウボタンの配置と最大化枠の2件を追加）が成功。実機では、バーのAX子要素からラベル「最小化」「最大化／元のサイズに戻す」「閉じる」のボタン座標を取り、CGEventの実クリックで操作した。結果は `docs/ACCEPTANCE.md` P1-16。文書名ラベルの削除後、バーの窓画像で最後のメニューより右に文字相当の画素が0件であることも確認済み。

追記（2026-09-17、角の隙間埋めを背面方式へ変更）：半径16ptのマスクで塗る前回の方式では、角丸が大きいSafari（連続曲線で半径約30pt、上端行の不透明開始が63px＝31.5pt）に三日月状の隙間が残った（角領域1600画素中371画素が壁紙）。ユーザーの提案どおり角丸の形に合わせるのをやめ、バーのパネルを対象窓の直後（背面）に `order(.below, relativeTo:)` で並べて、窓の上端より48pt下まで不透明に描く方式へ変更した。窓に隠れて角丸から透ける部分だけが埋まるため半径に依存しない。実機（macOS 26.6）でSafari・Claude・テキストエディットの角領域の壁紙画素が0件、CGWindowListの前後順は対象→バーの順、AXの位置問い合わせでバー本体はTransomのボタン、帯の上のSafariツールバーはSafari、角の塗り部分はSafariの窓（窓の透明画素越しに前面の窓が返る）と返った。SafariとClaudeのアクティブ化で前後順を入れ替えた後もバーが対象の直後に戻ることを確認した。Safariのツールバー（ガラス表現）に帯の色が透ける等の見た目の変化は目視で認められなかった。`bash scripts/verify.sh` はビルドと40件のテストが成功（Ordering 6件を背面前提へ書き換え、自窓が間に挟まる場合の1件を追加）。非公開のSkyLight経路（WBOrderAboveWindow）は前面へ並べるものなので `WindowServer.order` から外した（`--capabilities` の表示は残る）。未確認：Mission Control・Stage Manager・複数ディスプレイでの背面配置の見え方、対象窓の影が帯に落ちる量の詳細。

追記（2026-09-18、英語ローカライズの取りこぼし修正）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。`AXUtilities.swift` の `TransomError.unavailable("正確なウィンドウIDを取得できません。")` がNSLocalizedString未通過でen.lprojにも未登録だったため、英語環境でも日本語が出る状態だった。NSLocalizedString化し `"Can't get the exact window ID."` を追加。`scripts/check-source.py` に、Sources/TransomAppのNSLocalizedStringキーがen.lprojに全て存在すること、および日本語リテラルがNSLocalizedString・ログ呼出・明示許可リスト以外に残っていないことを確認するチェックを追加した。`bash scripts/verify.sh` はビルドと40件のテストが成功。`CODESIGN_IDENTITY=windowsbar bash scripts/build-app.sh` で再構築し、`Contents/Resources/en.lproj/Localizable.strings` が同梱されることを確認。ビルド済みバンドルを `Bundle(path:)` で読み、`localizedString(forKey:)` が全キー（新規キー含む）を英語へ解決することを確認した。実アプリのメニュー項目をSystem Events経由で取得する確認は、このシェルからosascriptが応答せず（自動化の許可を得られないため）未実施。ja環境での表示はキー＝日本語文言のフォールバックであり、解決経路は前回実機確認済みのものを変更していない。

追記（2026-09-18、署名IDを `windowsbar` から `Transom` へ変更）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。旧名のままだった署名用の自己署名証明書を、opensslで生成した新しい `Transom` 証明書（RSA 2048、KU=digitalSignature、EKU=codeSigning、SKID付き、有効期間10年）に置き換え、`security import` でログインキーチェーンへ登録した（`windowsbar` 証明書は削除せず残置）。`scripts/build-app.sh` は `CODESIGN_IDENTITY` 未指定かつキーチェーンに `Transom` 証明書があればそれで署名し、なければ従来どおりアドホック署名にフォールバックするよう変更（`CODESIGN_IDENTITY` 指定は引き続き優先）。`security find-identity -v -p codesigning` は新証明書を列挙しないが、`codesign --sign Transom` でテストバイナリへの署名が成功し `Authority=Transom` を確認した（初回署名時にキー使用の許可ダイアログが1回出て、許可後は通った）。`bash scripts/build-app.sh` と `--lab` を環境変数なしで実行し、`dist/Transom.app`・`dist/TransomLab.app` がともに `Authority=Transom`・タイムスタンプ付きで署名され、`codesign --verify --strict` を通ることを確認。未確認：署名ID変更に伴うアクセシビリティ許可の再登録（`windowsbar` に紐付いた許可は引き継げないため、次回起動時にTCCの再許可が必要）、起動中の旧ビルドとの差し替え時の挙動。

追記（2026-09-18、アクティブ時バーの色カスタマイズ）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。TRメニューに「アクティブ時のバー」サブメニューを追加し、アクティブ色（システムアクセントまたはNSColorPanelで選んだ任意色）と表示方式（上端2pxライン／バー全体塗り）をUserDefaults `activeBarColor`（NSKeyedArchiver）・`activeBarFill` に保存する機能を実装した。バー全体塗りでは、HeaderViewが背景色の輝度から文字色（黒/白）を選んでタイトルとシンボルボタンへ適用する。`bash scripts/verify.sh` はビルドと40件のテストが成功。`bash scripts/build-app.sh` で `dist/Transom.app` を再構築し `Authority=Transom`・`codesign --verify --strict` 通過を確認、旧プロセスを終了して新ビルドを起動した（PID 74451、プロセス稼働を `pgrep` で確認）。未確認：実機での見た目全般（カラーパネルの起動、色の即時反映、文字色の可読性、ライン／全体の切替、再起動後の設定復元）、NSColorPanelがアクセサリアプリでキーになる挙動、ダークモードでの配色。

追記（2026-09-18、アクティブラインの太さ選択）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。「アクティブ時のバー」サブメニューに「ラインの太さ」を追加し、上端ラインの太さを0（なし）〜5pxの6段階で選べるようにした。値はUserDefaults `activeBarLineWidth`（既定2、読み込み時0〜5にクランプ）に保存し、`HeaderView.setAccent` の引数として全パネルへ即時反映する。バー全体塗りモードでは太さは無効（描画分岐上ラインを描かない）。`bash scripts/verify.sh` はビルドと40件のテストが成功。`bash scripts/build-app.sh` で `dist/Transom.app` を再構築し、旧プロセスを終了して新ビルドを起動した（PID 76498、プロセス稼働を `pgrep` で確認）。未確認：実機での各太さの見た目、太さ0での非表示、モード切替との組み合わせ、再起動後の設定復元。

追記（2026-09-18、バーの地色カスタマイズ）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。TRメニューに「バーの色」サブメニューを追加し、全バーの地の色をシステム標準（windowBackgroundColor）またはNSColorPanelで選んだ任意色にできるようにした。値はUserDefaults `barBaseColor`（NSKeyedArchiver）に保存し、起動時に復元する。カスタム地色ではHeaderViewが輝度から文字色（黒/白）を常時選択し、アクティブ全体塗りと併用した場合はアクティブ側の色判定が優先される。`HeaderView.setAccent` は `setAppearance(accent:base:fill:lineWidth:)` へ改名した。`bash scripts/verify.sh` はビルドと40件のテストが成功。`bash scripts/build-app.sh` で `dist/Transom.app` を再構築し、旧プロセスを終了して新ビルドを起動した（PID 80394、プロセス稼働を `pgrep` で確認）。未確認：実機での見た目（地色の発色、文字の可読性、全体塗りとの併用、再起動後の設定復元）、ダークモードでの配色。

追記（2026-09-18、ログイン起動・ダブルクリック最大化・右クリックメニュー・除外一覧・ホバー強調・バー高さ）：macOS 26.6（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。6件の機能を追加した。(1) TRメニューに「ログイン時に起動」を追加し、`SMAppService.mainApp` の登録・解除を切り替える。登録後にstatusが `.enabled` でない場合はシステム設定での許可を促すメッセージを出す。メニューを開くたびに `menuNeedsUpdate` で最新のstatusへチェックを同期する。(2) バーの空き部分（DragSurfaceとHeaderView本体）で `clickCount >= 2` のmouseDownをドラッグ開始ではなく最大化トグルへ振り分け。(3) バー全域（HeaderView・DragSurface・全ボタン）の `.menu` にコンテキストメニューを設定し、最小化・最大化／復元・閉じる・このウィンドウにバー用の空間を確保・このアプリを除外を右クリックで実行できるようにした。空間確保は最前面限定だった従来処理を `reposition`（activate→AXフォーカス検証→位置・サイズ設定、自動再試行なし）へ共通化し、右クリックしたバーの窓へ非フォーカス状態からでも適用できるようにした（最大化側も同じ経路へ変更。旧コードでフォーカス失敗時に `reserveTarget` が残る問題もクリアするよう修正）。(4) 「除外中のアプリ」サブメニューを追加し、除外bundle IDごとに実行中ならアプリ名で項目を作り、選択で個別解除する。(5) ActionButtonにNSTrackingAreaを追加し、ホバーでグレー（閉じるのみWindows風の赤＋白グリフ）を描く。文字色の上書きは `normalTint`/`hoverTextTint` 分離で既存の塗り分けと競合しないようにした。(6) 「バーの高さ」サブメニューで24・28・30（標準）・34・38pxを選択し、UserDefaults `barHeight` に保存（起動時24〜40にクランプ）。高さは `Geometry.externalHeader`・`maximizedFrame`・`reserveSpace`・ドラッグ中の画面上端クランプへ引数で渡し、HeaderViewの文字・グリフ・アイコンサイズも連動させた。`bash scripts/verify.sh` はビルドと40件のテストが成功。`bash scripts/build-app.sh` で `dist/Transom.app` を再構築し `Authority=Transom`・`codesign --verify --strict` 通過を確認、旧プロセスを終了して新ビルドを起動した（PID 95703、プロセス稼働を `pgrep` で確認）。未確認：ホバー色・コンテキストメニュー・ダブルクリック・高さ切替の実機での見た目と動作、SMAppService登録が実際のログインで起動すること、解除後に起動しないこと、「除外中のアプリ」サブメニューの表示、ダブルクリックの1回目クリックが先行するドラッグbeginと最大化処理の実機での競合、en環境での新規文言の表示。

追記（2026-09-20、連続クリック中のドラッグ開始）：macOS 26.6.2（Darwin 25.6.0）／Apple Silicon／Xcodeツールチェーン Swift 6.4。システム設定の外付けバーで移動できる回とできない回が混在する問題について、失敗時はAX移動ステップが1件も開始されず、成功時だけ移動ログが残ることを実機で確認した。原因は、macOSが連続クリックと判定した2回目の `mouseDown` を即時に最大化へ振り分け、そのままポインタを動かしてもドラッグセッションを開始しなかったことだった。ダブルクリックは `mouseUp` まで保留し、移動量が3ptに達した場合はドラッグを優先する状態機械に変更。遅延開始時に初動の移動量を失わないよう、`mouseDown` 時点のグローバル座標を `DragCoordinator` へ渡す。indexから切り出した対象差分のみの一時ディレクトリで `bash scripts/verify.sh` を実行し、Transom・TransomLabのビルドと44件（7 suite）のテストが成功。同じスナップショットから `bash scripts/build-app.sh` で `Transom.app` を生成し、`Authority=Transom`の署名と `codesign --verify --strict` 通過を確認して固定パスから起動した。未確認：修正後のシステム設定で、1回クリック後すぐのドラッグが毎回開始すること、移動しないダブルクリックが引き続き最大化／復元を1回だけ実行することの実マウス確認。
