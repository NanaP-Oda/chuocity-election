# 中央区長・区議会議員選挙Wiki のデータ（配布データ）

このデータは、中央区長・区議会議員選挙Wiki（https://chuocity-election.web.app ）に使っているデータのうち、配布できるものだけを書き出したものです。
サイトが主で、このデータは「配布できる範囲で配布する」ものです。

ライセンスは CC BY 4.0（帰属表示「中央区長・区議会議員選挙Wiki（NanaP Oda）」）です。ただし、下の「ライセンスの対象外」の部分には及びません。詳しくは `../LICENSE`。

## 入っているもの

| 場所 | 中身 |
|---|---|
| `pub/` | 事実とこちらの記録。表1つに CSV 1つ |
| `pub_views/` | 表から計算したもの（賛否・今の所属・活動の数など） |
| `site/` | サイトに出しているもののうち、本人（政党）が再配布を許諾した行だけ（許諾の依頼はしていないので、今は見出しだけ） |
| `withheld.csv` | 配らなかったものと、取れる場所の一覧 |

CSV は UTF-8（BOM つき）、改行は LF、空欄は「値が無い」。

## 配れないものは、取れる場所を入れました

配れないもの（公約の原文・会議録の原文・写真・X などの投稿の本文）は、このデータに入れていません。
代わりに、取れる場所（出典の URL・文書の中の番号・ページ）を入れました。原文が要る人は、そこから取ってください。

- 公約の原文：`pub/pledge_source.csv` の `source_id`（→ `pub/source.csv` の `url`）・`url`・`page`・`locator`
- 政党の公約の原文：`pub/party_pledge.csv` の `source_id`・`url`・`page`・`locator`
- 投稿の本文：`pub/activity_report.csv` の `source_id`（→ `pub/source.csv` の `url`。その投稿）
- 会議録の原文：`pub/speech.csv` の `minutes_url`（会議録のその箇所）と `pub/speech_remark.csv` の `remark_no`（発言番号）
- 写真：サイトのその人のページ
- 一覧：`withheld.csv`（1行に1つ。`url`・`locator`・`page` つき）

今回、配らなかったもの：

| 表 | 種類 | 件数 |
|---|---|---|
| `priv.report_body` | 文章 | 10718 |
| `site.person_photo` | 写真 | 27 |
| `site.pledge_text` | 文章 | 513 |

個人の情報（照会の相手の私的な連絡先・訂正を頼んだ人の名前と連絡先）は、サイトにもこのデータにも出しません。

出典や投稿の一覧をどう取ったかの記録（`pub/source.csv` の `via`・`pub/media_collection.csv` の `method`）は、列ごと入れていません（サイトの公開用のデータと同じ）。

## 質疑（会議録）

`pub/speech.csv` は質疑（質問と答弁のセット）の一覧、`pub/speech_remark.csv` はその中の発言の一覧です。
1行は1つの発言です。`speech_id`（会議の中の1つの質疑）と `seq`（その中の順）でつながります。
発言の原文（`speech_remark.text`）と、質疑の最初・最後の発言の原文（`speech.range_start`・`range_end`）は、配布データでは空欄です。
請願の紹介議員の、会議録からの引用（`pub/petition_introducer.csv` の `quote`）も空欄です（会議録のその箇所は `speech_id` → `pub/speech.csv` の `minutes_url`）。
原文は、`pub/speech.csv` の `minutes_url`（中央区議会ホームページの会議録のその箇所）で確認してください。

## 列ごとの配り方とライセンス

データのライセンスは CC BY 4.0 です。下の列は、データのライセンスの対象外です（区議会・区・都・国の公表物の記載をそのまま用いた部分、本人の文の引用など）。
`pub` の列でここに無いものは、データのライセンスがかかります。同じ表は `pub/column_license.csv` にもあります。

| 列 | 配り方 | 要る許諾 | 注記 | 取れる場所 |
|---|---|---|---|---|
| `site.party_pledge_text.text` | 許諾した人の分だけ配る | 公約の原文のOSS再配布 | 政党の著作物。サイトには原文のまま載せる。OSS データには政党が再配布を許諾した分だけ入れる。データのライセンスの対象外 | party_pledge の source_id（→ source.url）・url・page・locator |
| `site.person_photo.photo_url` | 許諾した人の分だけ配る | 写真のOSS再配布 | 写真。区議会の議員名簿の写真（全員同じ時期・同じ形）を、出典を書いてサイトに出す（本人が公開している写真・選挙公報の写真は予備として控える）。本人が断ったら出さない。OSS データには「写真のOSS再配布」の許諾がある人の分だけ入れる（ふつうは入れない） | サイトのその人のページ |
| `site.pledge_text.budget_basis` | 許諾した人の分だけ配る | 公約の原文のOSS再配布 | 本人の著作物（予算の内訳）。扱いは公約の原文と同じ | pledge_source の source_id（→ source.url）・url・page・locator |
| `site.pledge_text.text` | 許諾した人の分だけ配る | 公約の原文のOSS再配布 | 本人の著作物。サイトには原文のまま載せる（削除の申し出があれば出典へのリンクだけにする）。OSS データには本人が再配布を許諾した分だけ入れる。データのライセンスの対象外 | pledge_source の source_id（→ source.url）・url・page・locator |
| `pub.activity_participant.self_framing` | 配る（データのライセンスの対象外） |  | 本人の著作物からの引用（本人のサイト・ブログから。X の投稿の本文は引用しない）。データのライセンスの対象外 | activity_participant.source_id → source.url |
| `pub.activity_report.quote` | 配る（データのライセンスの対象外） |  | 本人の著作物からの引用（本人のサイト・ブログから。X の投稿の本文は引用しない）。データのライセンスの対象外 | activity_report.source_id → source.url（その投稿） |
| `pub.bill.summary` | 配る（データのライセンスの対象外） |  | 中央区議会「本会議の結果」の記載のまま（令和8年第四回定例会の分は、区議会だより 第278号の説明を短くまとめた文）。念のためデータのライセンスの対象外とする | bill.source_id → source.url |
| `pub.decision.vote_text` | 配る（データのライセンスの対象外） |  | 中央区議会「本会議の結果」の記載のまま（令和8年第四回定例会の分は、区議会だより 第278号の表を文に直した物）。念のためデータのライセンスの対象外とする | decision.source_id → source.url |
| `pub.media_collection.method` | 配らない（取り方） |  | 出典・投稿の一覧をどう取ったかの記録。配布データと公開用 SQLite には含めない（列ごと除く） | source.url（出典そのもの） |
| `pub.petition_introducer.quote` | 配らない（出典から取れる） |  | 会議録の原文（各発言者の著作物）。サイト・MCP では著作権法40条1項により表示するが、配布データには含めない（空欄） | petition_introducer.speech_id → speech.minutes_url（会議録のその箇所）・source_id → source.url |
| `pub.pledge_followup.self_assessment` | 配る（データのライセンスの対象外） |  | 中央区の行政評価の文書からの短い引用。データのライセンスの対象外 | pledge_followup.source_id → source.url |
| `pub.pledge_followup.what` | 配る（データのライセンスの対象外） |  | 本人・区の文の短い引用を含む。引用の部分はデータのライセンスの対象外 | pledge_followup.source_id → source.url |
| `pub.source.via` | 配らない（取り方） |  | 出典・投稿の一覧をどう取ったかの記録。配布データと公開用 SQLite には含めない（列ごと除く） | source.url（出典そのもの） |
| `pub.speech.range_end` | 配らない（出典から取れる） |  | 会議録の原文（各発言者の著作物）。サイト・MCP では著作権法40条1項により表示するが、配布データには含めない（空欄） | speech.minutes_url（会議録のその箇所）と speech_remark.remark_no（発言番号） |
| `pub.speech.range_start` | 配らない（出典から取れる） |  | 会議録の原文（各発言者の著作物）。サイト・MCP では著作権法40条1項により表示するが、配布データには含めない（空欄） | speech.minutes_url（会議録のその箇所）と speech_remark.remark_no（発言番号） |
| `pub.speech_remark.text` | 配らない（出典から取れる） |  | 会議録の原文（各発言者の著作物）。サイト・MCP では著作権法40条1項により表示するが、配布データには含めない（空欄） | speech.minutes_url（会議録のその箇所）と speech_remark.remark_no（発言番号） |
| `pub.speech_topic.topic` | 配る（データのライセンスの対象外） |  | 各発言者の著作物（質問の項目）。著作権法40条1項により利用。データのライセンスの対象外 | speech.summary_url（区議会の質問・答弁の要旨） |
| `priv.correction_requester.contact` | 配らない（個人の情報） |  | 訂正を頼んだ人の連絡先。出さない |  |
| `priv.correction_requester.name` | 配らない（個人の情報） |  | 訂正を頼んだ人の名前。出さない |  |
| `priv.inquiry_private.private_contact` | 配らない（個人の情報） |  | 私的に知った連絡先。出さない |  |
| `priv.inquiry_private.withheld_answer` | 配らない（個人の情報） |  | 公開を断られた答えの原文。出さない（断られたことは inquiry に出す） |  |
| `priv.report_body.body` | 配らない（出典から取れる） |  | X などの投稿の本文。ほかの人のアカウント名が入ることがあるので配らない | activity_report.source_id → source.url（その投稿の URL） |
| `priv.source_local.local_path` | 配らない（出典から取れる） |  | 内部の管理用の列。配っても意味がない | source.url・source.archive_url（同じものを取れる場所） |

## 訂正・削除の申し出

載せ方の誤り・テーマのタグの付け間違い・削除の申し出は、サイトの「このサイトについて」にある窓口へ。出典つきの Issue も受け付けます。
