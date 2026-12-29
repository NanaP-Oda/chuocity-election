# 中央区長・区議会議員選挙Wiki の MCP サーバー（読み取り専用）

公開用 SQLite（`db/export_sqlite.py` で作る）をイメージに入れ、Cloud Run で動かす MCP サーバーです。
接続先：https://chuocity-election.web.app/mcp （認証なし）

- 読むだけ。書き込みの道具はありません。SQLite は `file:…?mode=ro&immutable=1` と `PRAGMA query_only` で開き、SQL はすべてプレースホルダ
- Streamable HTTP で `/mcp`。状態を持たない（stateless）・答えは JSON（SSE を使わない）。Firebase Hosting の rewrite を通すため
- すべての答えに `notice`（注記）・`notes`（種類ごとの注記）・`sources`（出典の URL）・`data_version`（データの版）を付けます
- 運営者の名義は「NanaP Oda」（サーバーの説明と注記に入れています）

## 道具

| 道具 | すること | 主な入力 |
|---|---|---|
| `search_members` | 議員（と過去の候補者）を名前・かな・会派で探す | query, current_only, faction, limit, offset |
| `get_member` | 議員 1 人の全体（生年月日と根拠・補足の出典 birth_sources・任期・立候補と得票〈その選挙の定数・候補者数・最下位当選と次点の票・投票率 election_context〉・次の選挙への本人の表明〈立候補しない旨など。政党の発表ではない candidacy_intents〉・会派と党籍〈党籍の根拠・反証・補足 facts〉・役職・経歴・委員会・連絡先（公表分）・発信媒体〈確かめ方・最新の値〉・処分〈議決と根拠〉・外部の ID・議席の番号の移り変わり・未確認事項）。counts に政務活動費の報告の数・会議の出席と欠席の数 | person_id |
| `get_member_speeches` | 議員 1 人の一般質問・委員会での質疑の一覧。先頭に件数の集計（種類 × 任期。サイトの議員のページと同じ数え方。今の議員でない人の this_term は null）。一般質問・代表質問は件名（topics）つき。会議録がまだ無い質問は minutes_status が「未掲載（…時点）」 | person_id, kind, period, date_from, date_to, limit, offset |
| `get_member_activities` | 議員 1 人の議会の外の活動：運営者の暫定の数え方による件数（判定ごと・種類 × 年）と、活動の一覧（判定と理由・出典つき） | person_id, verdict, year, limit, offset |
| `search_bills` | 議案・請願などを件名で探す（submitter="区長" で区長が出した議案だけ。12/18 B15） | query, year, kind, divided_only, submitter, limit, offset |
| `get_bill_votes` | 議案 1 件の議決・会派ごとの賛否（反対の理由の記録 reasons）・議員ごとの賛否（記録と導出。今の議員かどうか is_incumbent）・予算と決算の会派の態度表明（faction_stances）・それぞれの出典のどこに何が載っているか（source_details）。会期の議決結果のページが未公開の時は notes で知らせる | bill_id |
| `get_member_votes` | 議員 1 人の賛否の一覧と件数。本会議の欠席・退席の日数（honkaigi_attendance。任期ごと。get_member の counts にも） | person_id, choice, divided_only, year, limit, offset |
| `search_speeches` | 会議録の発言を語で探す（発言の一部と speech_id を返す。speaker="区長" で区長本人の答弁だけ。その時は query が空でも一覧） | query, person_id, speaker, date_from, date_to, limit, offset |
| `get_mayor` | 今の中央区長の任期の記録：任期（1期目・2期目）・届出の党派・推薦（2019年の選挙公報の記載）・約束の原文とその後の記録（所信表明・答弁・区の計画と予算・行政評価。記録の種類 record_type、区の自己評価 ward_self_assessment〈区の言葉の引用〉、出典のページ where。判定なし）・区の計画の指標 indicators（基準・実績・目標）・次の区長選挙についての答弁 candidacy_intents・所信表明・区長本人の答弁の数・区長が出した議案の数・区長交際費（区の集計）・海外出張。区長は search_members・get_member には出ない（議員の道具は区長・区長選だけの候補者を断って get_mayor に案内する）。12/18 B15 | term（1期目・2期目） |
| `get_mayor_elections` | 中央区長選挙の結果（2011〜2023年。候補者・党派・得票・得票率〈計算した値〉・当落・投票率。2023年は無投票）と2027年の日程（events に立候補予定者説明会） | year |
| `get_speech` | 質疑 1 つ（質問と答弁のセット）を原文のまま | speech_id, limit, offset |
| `get_pledges` | 公約の項目・分野とテーマのタグ・原文と出典（1 回 50 件まで）・つないだ記録（followups。日付・種類・中身・speech_id・会議・会議録のその箇所 minutes_url・出典。評価ではない）。今の議員の2023年の公約には、項目ごとの調べた結果 review（文書・状態〈見つかった・見つからない・当てはめない〉・公開の文・範囲・調べた期間・探した語）と、記録の見方の注 review_people。followups_status は状態と同じで、調べていない人は「まだ調べていません」。kind="いま公開している政策" で、本人・政党の公式のページにある政策を短く言い直した文と、探した全員の結果 people | person_id, election_id, query, limit, offset, kind |
| `get_member_petitions` | 請願と紹介議員。議員を指定すると、その議員が会議録で紹介議員として言及された請願と任期ごとの件数。指定しないと請願の一覧（件名・付託委員会・審査の結果・紹介議員） | person_id, query, term, limit, offset |
| `get_candidates` | 2027年4月の中央区長選挙・中央区議会議員選挙の立候補予定者（政党が公式に発表した公認・推薦・支持。立候補の届出ではない）、現職の議員 27 人の状況 member_status（政党の発表・本人の表明・探した所。議席番号順）、今の区長の区議会での答弁 mayor_statements、政党ごとの発表の状況。現職でない立候補予定者の経歴は person_id で get_member | election, party, person_id |
| `get_orgs` | 会派・政党の一覧（今の所属議員つき）。org_id で 1 つ：出典ごとの書き方（aliases）・前後の会派（lineage）・所属した議員と役職・予算と決算の態度表明・会派別の賛否の数・政務活動費の報告の数と、会派として反対した議決と理由（items） | org_id, kind, current_only, query, limit, offset |
| `get_committees` | 委員会の一覧（今の委員の数・会議の数）。committee_id で 1 つ：委員と役職の移り変わり | committee_id, kind, current_only, limit, offset |
| `get_meetings` | 会議録のある会議の一覧（出席・欠席・質疑・議決の数）。meeting_id で 1 つ：出席・欠席の議員・質疑・議決。person_id でその議員の出欠と集計 | meeting_id, person_id, committee_id, session_id, body_kind, status, query, date_from, date_to, limit, offset |
| `get_sessions` | 会期（定例会・臨時会）の一覧：期間・議案と議決と会議の数・態度表明の数・議決結果の公開の状況（results_published）・載っている区議会だよりの号。newsletters=true で区議会だよりの号の一覧（表 `newsletter`） | year, newsletters, limit, offset |
| `get_expenses` | 政務活動費の収支報告（総括表）：交付・確定・支出・残額・返還と、科目ごとの支出。person_id で議員（会派として一括して報告している会派の議員は会派の報告）、org_id で会派、fiscal_year で年度。総括表の氏名との突き合わせが推定の行は person_match が「推定」 | person_id, org_id, fiscal_year, limit, offset |
| `get_elections` | 中央区議会議員選挙（2011〜2023年の結果と2027年の日程〈events に立候補予定者説明会〉）：定数・有権者・投票率・全候補者（届出の名前・党派・職業・年齢・得票・得票率・当落・推薦）・投票区別と年代別の投票率。区長選挙は get_mayor_elections | election_id, year |
| `get_media_stats` | 議員 1 人の発信媒体（確かめ方・フォロワー数などの時点の値・確認できた期間）と X の月ごとの投稿の数 | person_id, platform, month_from, month_to, limit, offset |
| `get_rules` | 数え方とサイトの説明：議会の外の活動の数え方（本文・版の一覧・判定の数）・発言の数え方・「このサイトについて」の各節・出典を確認できた範囲・分類のタグ・列のライセンス・訂正の記録。引数なしで項目の一覧 | topic, version, limit, offset |
| `get_ward_stats` | 中央区の統計（区・都・国の公式統計の値）：値・単位・時点・地域・区分と出典。分野は人口・暮らし・昼夜間人口・地価・交通・施設・安全・防災・財政・投票率。引数なしで分野の一覧。計算した値は `computed` に分けて返す | field, query, category, area, area_level, population_scope, year_from, year_to, latest_only, catalog, limit, offset |
| `get_ward_facilities` | 中央区の施設・場所の一覧（学校・交番・避難場所・駅・駐輪場・投票所・地価の地点など）：名前・種類・所在地・地域・緯度経度と出典。件数は一覧を数えた計算した値（公式の施設数は `get_ward_stats`） | field, kind, chiiki, query, limit, offset |

- 会議録の検索：3 文字以上の語は全文検索（FTS5 trigram、`detail=none`）の索引を `LIKE` で引きます。2 文字以下はもとの表をそのまま `LIKE`
- 写真・投稿の本文は SQLite に入っていません。公約の原文は、サイトと同じ扱い（削除の申し出があった人の分は入れない）で表 `pledge_text` に入れています
- 会議録の原文・公約の原文は各発言者・各候補者の著作物で、このリポジトリのライセンスは及びません（`data/LICENSE`）

## 使いすぎ・重い問い合わせへの備え

| 上限 | 値 | 変え方 |
|---|---|---|
| 1 回の件数 | 50 件（get_speech は 30 発言）。既定 20 | コード（`MAX_LIMIT`） |
| ページ送り | offset 5,000 まで | コード（`MAX_OFFSET`） |
| 入力の長さ | 検索語 50 文字・5 語まで。ID は形を正規表現で確かめる | コード |
| 問い合わせの時間 | 3 秒で打ち切る | 環境変数 `QUERY_TIMEOUT_S` |
| 答えの大きさ | 200,000 バイトまで。超えたら一覧の後ろから削り、`truncated` に理由を書く | 環境変数 `MAX_RESPONSE_BYTES` |
| 同時に動かす問い合わせ | 1 台 4 つまで | 環境変数 `MAX_CONCURRENT_QUERIES` |
| リクエストの大きさ | 64 KiB まで | コード（`MAX_REQUEST_BODY_BYTES`） |

Cloud Run は最大 2 台・同時 20・1 vCPU / 1 GiB・タイムアウト 30 秒・最小 0 台で動かしています（`deploy/README.md`）。

## 手元で動かす

```
# 1. 公開用 SQLite を作る（作業用の PostgreSQL が要る。確かめが全部 OK の時だけ build/public_<版>.sqlite ができる）
python -X utf8 db/export_sqlite.py

# 2. サーバーを起こす（Python 3.13。pip install -r mcp/requirements.txt）
DB_PATH=build/public_r20261209.sqlite HOST=127.0.0.1 PORT=18080 python -X utf8 mcp/server.py

# 3. 全部の道具を呼んで確かめる（公式 SDK のクライアント）
python -X utf8 mcp/test_client.py http://127.0.0.1:18080/mcp
```

- `python mcp/server.py --self-check`：データが読み取り専用で開け、全文検索が引けるかだけ確かめて終わる（イメージを作る時にも回す）
- 公開用 SQLite は、このリポジトリには入れていません（作業用の DB から作るため）。中身は `data/public/` の CSV とほぼ同じで、加えて会議録の発言の原文と公約の原文が入ります

## イメージを作る

リポジトリの根から：

```
docker build -f mcp/Dockerfile --build-arg DB_FILE=build/public_r20261210.sqlite -t chuocity-mcp:r20261210 .
```

- 根の `.dockerignore` が、`mcp/server.py`・`mcp/requirements.txt`・`build/public_*.sqlite` 以外を全部はじきます
- イメージの中で `server.py --self-check` を回します。通らなければイメージはできません
- Cloud Build で作る手順は `deploy/README.md`
