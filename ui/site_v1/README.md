# サイト（静的）site_v1

https://chuocity-election.web.app の全ページを作るコードです。データベースから JSON を作り、その JSON から全ページの HTML を前もって書き出します（サーバー側の処理なし。検索はブラウザの中）。

## 作る

```
# リポジトリの根で。先に作業用の PostgreSQL（port 54329）を起こしておく
python -X utf8 ui/site_v1/tools/build.py
python -X utf8 ui/site_v1/tools/build.py --only P0001     # 議員のページを1人だけ（試す時）
```

- `dist/` の中身を消して作り直します（`dist/` は git に入れない）
- 要るもの：Python（psycopg）・Node（v24。依存パッケージなし）。写真を縮めるのに Pillow を使います（無ければ元の画像をそのまま写す）
- 作業用の DB と写真の画像は、このリポジトリには入れていません。公開データ（`data/public/`）からは、このままでは作れません

## 見る

```
cd ui/site_v1/dist
python -m http.server 8765 --bind 127.0.0.1
# → http://127.0.0.1:8765/
```

## 設定（site.config.json）

- `as_of`：サイト全体の基準日（データの時点）。年齢の計算・トップ・「このサイトについて」・site.json がすべてこの値になります
- `base_url`：canonical・OGP の絶対 URL
- `operator`：運営者の名義（NanaP Oda）とリンク（note・X）
- `corrections_contact`：訂正・削除の申し出の窓口の文
- `noindex`・`mockbar`：検索エンジンへの指示・試作版の帯
- 設定のファイルの中身は `dist/data/site.json` に出ます。`_` で始まる鍵は build が落とします

## 読むもの・出すもの

- DB の `pub` の表・ビューと、`site` のビュー（`v_pledge_text`・`v_person_photo`）だけ。`priv` は読みません（SQL に `priv.` が出たら止まる）。接続は読み取り専用
- 公約の原文：`site.v_pledge_text` の `display` が原文／原文（抜粋）の時だけ。削除の申し出があった人は出典へのリンクだけ
- 写真：`site.v_person_photo` に出る人だけ。外の画像は読みません。手元に保存した画像を縮めて `dist/photo/` に置きます
- X の投稿の本文・本業の活動の場所は出しません
- 外の CDN・解析・Cookie なし。CSP で自分のサイト以外から読まないようにしています

## 画面の組み立て

- PC は左のパネルにメニュー（SideNav.js のツリー）、右が本文。左のパネルと本文の間の区分線は動かせます。スマホは「メニュー」ボタンで開く引き出し（JS が無くても `#sidenav` の `:target` で開く）
- メニュー：トップ／選挙の日程／中央区議会情報（議員情報・議案の賛否）／中央区の基本情報（分野ごとのページ）／AI からの接続／このサイトについて
- 議員ページの節は、ページ上の目次に置きます
- ヘッダーは画面の上に固定。高さは `tokens.css` の `--header-h` の 1 か所
- お断りは「このサイトについて」と、最初に開いた時のモーダル（`Disclaimer.js` の同じ文）だけ。「今後このメッセージを表示しない」は localStorage。Cookie・外への送信なし

## ファイル

```
site.config.json        サイトの設定
package.json            "type": "module" だけ（Node で部品を動かすため）
tools/build.py          DB → dist/data/*.json → render.mjs を呼ぶ
tools/person_json.py    議員1人分の JSON
tools/render.mjs        JSON → 全ページの HTML（src/components の部品をそのまま Node で動かす）
tools/ogp/              OGP 画像（src/static/ogp.png）を作る道具
src/components/*.js     部品（データ → HTML 文字列の純粋な関数）
src/client/*.js         ブラウザで動く JS（バルーン・原文の読み込み・検索・議案の絞り込み・区分線）
src/styles/*.css        tokens.css・components.css
src/static/ogp.png      OGP 画像
dist/                   できあがり（git に入れない）
  index.html  about.html  404.html  giin/P….html  gian/…  kihon/…  mcp.html
  assets/v/<ハッシュ>/  CSS・JS（中身のハッシュの版の印。長くキャッシュしてよい）
  photo/      写真（縮めたもの）
  data/       site.json・members.json・bills.json・search.json・person/P….json・remarks/…
```
