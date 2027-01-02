-- 確かめのクエリ（05 §9）。2026-12-09（同日、運営者「順番が逆」の直しで、配り方の確かめを足した）
--
-- 流し方（どこからでも）:
--   psql -h localhost -p 54329 -U postgres -d chuo_kugikai -X -q -f db/checks.sql
--
-- 何をするか
--   1. 人のページ（P0001 高橋元気）に出すものを、ビューから読む（目で見る用）
--   2. 決まりごとを1つずつ確かめる。1行に「名前・期待・実際・OK/NG」。最後に NG の数
--   3. 実データに無い場合（会派が不確定・全会一致の出席・許諾・削除の申し出）は、試しの行を入れて確かめる
--      全部 1つのトランザクションの中でやり、最後に ROLLBACK する（DB は何も変わらない）
--
-- 期待の値は、2026-12-09 に data/v3 を読み込んだ時のもの。データを足すと変わる行がある（「データで変わる」と書いた行）
-- 12/9 夕：収集 A・B・C を統合（db/merge_staging.py・db/apply_fixes.py）した後の値に直し、統合の確かめ（2-2）を足した
-- 12/9 夜：収集 A2（会議録）を統合した後の値に直し、A2 の確かめ（2-3）を足した
-- 12/9 深夜：UI で見つかった直し（05 §14 #17〜#22）の後の値に直し、その確かめ（2-4）と試し（3-1 の記録が勝つ）を足した
-- 12/9 夜（D）：収集D（現職全員の会議録）を統合した後の値に直し、D の確かめ（2-5）と試し（3-2b 欠席の日の会派の賛否）を足した。
--   X の引用の目安 (b) は、会議録の質疑の原文にもある文を外すようにした（データは直していない）
-- 12/9 夜（F）：収集F（現職26人の本人のサイト・ブログ）を統合した後の値に直し、F の確かめ（2-6）を足した。
--   写真の試し（3-3）は P0001 の行だけを数えるようにした（ほかの人の写真の行が入ったため。確かめることは同じ）
-- 12/16 RB：WEB2 の取得（選挙ドットコム内ブログの本文・note と YouTube の一覧・Wayback の前任期の委員会と会派）を統合した後の値に直し、2-25 を足した
-- 12/16 R49：議長の公務を数える（運営者 12/16）を活動の数え方の第3版（RV0005）として足した。第2版（RV0004）の判定はそのまま（2-29）
-- 12/16 R50：WEB3 の取得（note 3 人と選挙ドットコム内ブログ P0025 の本文・goo blog の前任期の一覧の一部・P0001 の古い投稿の有無・P0012 の本人HP）を統合した後の値に直し、2-30 を足した。
--   新しい活動 22 は第3版（RV0005）の判定だけ。今の版の判定がどの活動にもあるかは RV0005 で見る（2-2 の活動の行）
-- 12/16 R50K：§50 への検証の指摘の直し（AC006462 を AC004869 にまとめた・日付が以前だけの区民相談 2 件を数える・AC003477 の日・AC001479 を保留・公開の文の取り方の言葉と日付の注）の後の値に直し、2-31 を足した
-- 12/16 B8：X の 12/15 夕〜12/16 の取得（P0025・P0026・P0027・P0029・P0030）を統合した後の値に直し、2-34 を足した（判定は第3版 RV0005 だけ。1 人 1 日 1 件）
-- 12/16 R51K：§51 への検証の指摘（取らない・別に読む・取っていない・取れた範囲・検索に出た分を取り切った など）を直した後の値に直し、
--   how_words に言葉を足し、2-33 を足した。2-31 の取り方の言葉の確かめは、公開リポジトリの写しの目印（取得の事情）に当たらない書き方（クロー[ラ]）に
-- 12/16 B8K：§52 への検証の指摘の直し（1 人 1 日 1 件を外して 41 を判定の時の判定に・2 日分と 2 つの祭りを分けた 3・判定の直し 7）の後の値に直し、
--   2-34 の 1 人 1 日 1 件の確かめを公開の本文の決まりの確かめに書き直し、2-35 を足した
-- 12/17 B9：X の 12/17 朝の取得（P0030 2026-02-02〜2026-07-29）を統合した後の値に直し、2-36 を足した（判定は第3版 RV0005 だけ。1 人 1 日 1 件は当てない）
-- 12/17 B10：X の 12/17 昼の取得（P0030 2025-01-13〜2026-02-02・P0027 2025-03-05〜2025-05-04）を統合した後の値に直し、2-37 を足した（判定は第3版だけ）
-- 12/17 B11：X の 12/17 午後の取得（P0030 2024-07-10〜2025-01-13・P0027 2025-02-14〜2025-03-05）を統合した後の値に直し、2-38 を足した（判定は第3版だけ）
-- 12/18 B12：招かれた催し・観覧としての来場を数える（運営者 12/18）を活動の数え方の第4版（RV0006）として足し、AC007326 を AC007428 にまとめた後の値に直し、2-39 を足した。
--   第3版（RV0005）の判定・本文はそのまま（本文の頭に置き換えの一文だけ。まとめた AC007326 の判定 1 行は活動と一緒に消えた）。前の回の確かめの「第3版のほかの判定が無い」は第4版の写しを除いて見る
-- 12/18 B13：催し・集まりに出向いたこと自体を数える（運営者 12/18 08:49）を活動の数え方の第5版（RV0007）として足した後の値に直し、2-40 を足した。
--   第4版（RV0006）の判定・本文はそのまま（本文の頭に置き換えの一文だけ）。2-39（B12）の観覧の例外 34 の確かめは第4版を見るのでそのまま。第5版の例外は 2-40 で見る。
--   前の回の確かめの「第3版のほかの判定が無い」は第5版も除いて見る
-- 12/18 B14：X の 12/18 の取得（P0030 2023-05-01〜2024-07-10・P0027 2023-10-26〜2025-02-14）を統合した後の値に直し、2-41 を足した（判定は第5版 RV0007 だけ。
--   新しい活動は第3版・第4版の判定が無いので、前の回の「第5版の判定は第4版と同じ活動」などの確かめは B13 までの活動で見るか、期待の値に 327 を入れた）。
--   活動の行の今の版の判定の確かめ（2-2）は RV0005 から RV0007 を見るように直した
-- 12/16 R51：§50-9 の残り（公開の文の置き場所と取り方の言葉：手元・ログイン済み…専用のブラウザ・Wayback・保存記録の日など）を直した後の値に直し、
--   how_words に言葉を足し（2-27 の確かめが受け持つ）、2-32 を足した
-- 12/16 R46：§45-5 の残り（出典と公開の文の API の言葉・報告の要約の言い換え・二瓶文徳の 2 行）の後の値に直し、2-27 と公開の文の取り方の言葉（how_words）を足した
-- 12/16 R46K：§46 への検証の指摘の直しの後の値に直し、how_words に RSS・フィード・サイトマップ・lastmod などを足し、2-28（要約の写し：NFKC・固有の名前）を足した
-- 12/15 KH3：区の基本情報の 7 分野を足した。2-17・2-18 は人口・暮らしの分野に絞り（ほかの分野は 2-21）、重なりの鍵に統計の名前を入れ
--   （同じ日の別の選挙を分ける）、区議会の出典はホストで見る（区のサイトの /kugikaikuchou/ を数えない）、年齢3区分の和は年齢の行がある組だけ

\set ON_ERROR_STOP on
\pset footer off
BEGIN;
SET LOCAL search_path = pub;
CREATE TEMP TABLE chk (n serial, name text, expected text, actual text) ON COMMIT DROP;
-- 12/18 B15（MAYOR）：区長（区長選の立候補・区長の任期）を入れた。議員の数を見る確かめは、区議会議員の選挙の立候補・任期だけを見る
-- 12/18 B16：X の 12/18 午後の取得（P0027 2023-05-01〜2023-10-26・元の議員 P0007 2024-10-14〜2025-06-13）を統合した後の値に直し、2-43 を足した（判定は第5版 RV0007 だけ。
--   P0027 は今の任期の X を読み終えて OI0185 を解決に。P0007 は元の議員で、取得範囲の未取得の行に OI0225 を足した。収集F の X の報告の確かめに MA0137 を足した）
-- 12/18 B17：家族として出た行事・家族の用事は数えない（運営者 12/18 17:32）を活動の数え方の第6版（RV0008）として足した後の値に直し、2-44 を足した。
--   第5版（RV0007）の判定・本文はそのまま（本文の頭に置き換えの一文だけ）。前の回の確かめの「ほかの版の判定が無い」は第6版も除いて見る。
--   活動の行の今の版の判定の確かめ（2-2）は RV0008 を見るように直した
-- 12/21 B23：X の 12/21 の取得（24 人の新しいポスト。プロフィールの投稿と返信の一覧）を統合した後の値に直し、2-49 を足した（判定は第6版 RV0008 だけ。
--   新しい活動 45 は第5版より前の判定が無い。B3・B4 の X の報告の確かめは B23 の報告〈出典は一覧〉を除いて見る。MA0119 の読んだ範囲の注は 2026-12-21 までになったので 2-41・2-43 の注の確かめは 0）
-- 12/21 B24：X の 12/21 12:17 の取得（24 人の新しいポスト、定期の回。本人の新しい投稿 2・リポスト 14 はすべて 09:58 の回と同じで落とした）を統合した後の値に直し、2-50 を足した
--   （判定は第6版 RV0008 だけ。2-49 のアカウントの注の確かめは、注の先頭に B24 の範囲の出典が入ったので、それを許す形に）
-- 12/21 B25：X の 12/21 15:17 の取得（24 人の新しいポスト、定期の回。本人の新しい投稿は P0012 の 2 だけで、どちらも活動の報告ではない。リポスト 0）を統合した後の値に直し、2-51 を足した
--   （新しい活動・報告は無い。2-49・2-50 のアカウントの注と月ごとの注の確かめは、注の先頭に B25 の範囲の出典・確認した範囲が 15:17 までになったので、それを許す形に）
-- 12/22 B26：X の 12/22 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 27・リポスト 2）を統合した後の値に直し、2-52 を足した（告知だけで 数えない だった AC008096 は、開催の報告が付いたので 数える に）。
--   2-49・2-50・2-51 の月ごとの注・アカウントの注・その回の後の数の確かめは、時刻と出典の決め打ちをやめて、取得範囲の行（xrun）から出した値と比べる形に（回が進んでも通る。中身は前より厳しい）。
--   2-49〜2-52 の出典の題と注は、書いてはいけない語を探すのをやめて、決まった形だけかを見る形に
--   2-50・2-51 の 新しい行 の確かめは、その回の行だけを見る形に（後の回の行が入っても通る）
-- 12/22 B27：X の 12/22 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 8・リポスト 0）を統合した後の値に直し（全体の数・取得範囲の並び・月ごとの数だけ）、2-53 を足した。
-- 12/22 B28：運営者 12/22 17:45 の 2 つの決め（AC008143 を外す・P0030 のシーティングの財団の会 3 を 参考（本業）に）の後の値に直し、2-54 を足した。
-- 12/23 B30：X の 12/23 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 41・地域情報の自動の要約 1・リポスト 1）を統合した後の値に直し（全体の数・取得範囲の並び・月ごとの数・判定の数だけ）、2-55 を足した。
--   xrun の n に、範囲の出典の注の「地域情報の自動の要約は N 件」を足した（月ごとの「全部」に入るため。この回から注に書く）
-- 12/23 B31：X の 12/23 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 2・リポスト 1）と、P0005 の本人のブログの記事 1 を統合した後の値に直し（全体の数・取得範囲の並び・月ごとの数・会議録にもある言い方の一覧だけ）、2-56 を足した。数えた数は変わらない。
-- 1/2 B58：X の 2027-01-02 15:17 の取得（23 人の範囲を進めた。本人の投稿 4・リポスト 3・活動の記載は無い）と、P0009 の 2026 年の元日の参拝を会ごとに分けた直し（新しい活動 1〈数える〉）を入れた後の値に直し、2-83 を足した。
-- 1/2 B57：X の 2027-01-02 12:17 の取得（23 人の範囲を進めた。本人の投稿 28・リポスト 4・新しい活動 4〈数える 3・保留 1〉・前からある活動への報告 3）を入れた後の値に直し、2-82 を足した。
-- 1/1 B56：X の 2027-01-01 15:17 の取得（23 人の範囲を進めた。本人の投稿 10・リポスト 2・新しい活動 7〈数える 6・保留 1〉）と、年越し・元日の漏れの 4〈数える 2・保留 2〉を入れた後の値に直し、2-81 を足した。
-- 1/1 B55：X の 2027-01-01 12:17 の取得（21 人が届いた。本人の投稿 42・リポスト 1・新しい活動 7〈数える 6・保留 1〉）を入れた後の値に直し、2-80 を足した。2026-12 が終わり、一部だけの月が無いアカウントができたので、月ごとの数の 3 つを NULL にならない形に直した。
-- 12/31 B54：X の活動の記録漏れ（活動 429〈数える 301・保留 128〉）・繰り返しの活動 25 を日ごとに（201 件。新しい活動 176）・付け直し 10・訂正の記録 2 を入れた後の値に直し、2-79 を足した。X の新しい取得は無い。
-- 12/31 B53：X の 12/31 15:17 の取得（18 人が届いた。本人の投稿 6・新しい活動 0）と、前に集めた投稿・記事から足した同窓会などの活動 16〈数える 15・保留 1〉・付け直し 1 を入れた後の値に直し、2-78 を足した。
-- 12/31 B52：X の 12/31 12:17 の取得（24 人の新しいポスト、定期の回。23 人が届いた。本人の投稿 21・自動の要約 1・リポスト 7。新しい活動 6〈数える 5・保留 1〉・付け直し 1）を入れた後の値に直し、2-77 を足した。
-- 12/30 B51：X の 12/30 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 5・リポスト 0。新しい活動 0・報告 1）を入れた後の値に直し（取得範囲の数と並び・X の月ごとの数・X の行の文の数・報告と出典の最後の番号だけ）、2-76 を足した。
-- 12/30 B50：X の 12/30 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 30・自動の要約 1・リポスト 8。新しい活動 5〈数える 3・保留 1・数えない 1〉）と、前任期の会派の所属の幅（会派が不確定の賛否 411→323。賛否の値は同じ）を入れた後の値に直し、2-75 を足した。
-- 12/29 B49：区議会だよりの第2段（議決の出典 798・前任期の無所属・会派の態度・正式名・改称の日・役職の幅の決まり）を入れた後の値に直し、2-74 を足した。
-- 12/29 B48：区議会だより（194〜278号の一覧・令和8年第四回定例会の議案 12 と会派の賛否・会派の役職 54）を入れた後の値に直し（議決・賛否・出典の数だけ）、2-73 を足した。
-- 12/29 B47：X の 12/29 15:17 の取得（24 人の新しいポスト、定期の回。23 人が届いた。本人の投稿 3・リポスト 0。新しい活動 0）を入れた後の値に直し（取得範囲の数と並び・X の月ごとの数・X の行の文の数・出典の最後の番号だけ）、2-72 を足した。
-- 12/29 B46：X の 12/29 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 38・自動の要約 1・リポスト 17。新しい活動 3〈数える 2・保留 1〉）を入れた後の値に直し（取得範囲の数と並び・X の月ごとの数・活動 3 の分の数だけ）、2-71 を足した。
-- 12/29 B45：しらす 夏の前任期の活動 81（数える 64・保留 15・参考（公務） 2）と、立候補予定者 渡部 博年の前任期の議会の記録・政務活動費を入れた後の値に直し（増えた分の数だけ）、2-70 を足した。
-- 12/28 B44：X の 12/28 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 13・リポスト 6。新しい活動 0）と、2027年の選挙の告示日・投票日の出典（選挙管理委員会の日程のページ）を入れた後の値に直し（取得範囲の数と並び・X の月ごとの数・X の行の文の数だけ）、2-69 を足した。
-- 12/28 B43：X の 12/28 12:17 の取得（24 人の新しいポスト、定期の回。23 人が届いた。本人の投稿 26・地域情報の自動の要約 1・リポスト 1）と、立候補予定者説明会（election_event）を入れた後の値に直し（全体の数・取得範囲の数と並び・X の月ごとの数・判定の数だけ）、2-68 を足した。
-- 12/28 B40：一般質問を 27 人分（+27・二重 1 をまとめた）・委員会の会議録 18 本・点検の直し（経歴の二重 23・未確認事項・委員の始まり 2・年齢の幅 4）・活動の判定 15 を入れた後の値に直し、2-65 を足した。
-- 12/28 B39：活動の数え方の第8版（RV0010。来訪・面会などと、行われている最中の本人の発信がある行事を数える）を入れた後の値に直し（今の版・X の行の文の数・前の回の「ほかの版の判定は無い」に第8版）、2-64 を足した。
-- 12/27 B38：X の 12/27 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 5・リポスト 0。新しい活動 0）を入れた後の値に直し（取得範囲の数と並び・X の月ごとの数・X の行の文の数だけ）、2-63 を足した。
-- 12/27 B37：X の 12/27 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 17・リポスト 6）と、運営者 12/27 の決め 2 件（AC008149・AC008157 を数える）を入れた後の値に直し（全体の数・取得範囲の並び・月ごとの数・判定の数と、2 件の判定の確かめだけ）、2-62 を足した。
-- 12/27 B36：X の 12/26 12:17 と 15:17 の取得 2 回分（24 人の新しいポスト、定期の回。本人の投稿 32・リポスト 2）と、活動の要約の次の候補の直し（始まりの日が後の端だけ分かる活動）を入れた後の値に直し（全体の数・取得範囲の並び・月ごとの数・判定の数と、2-60 の候補の条件だけ）、2-61 を足した。
-- 12/25 B35：X の 12/25 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 9・リポスト 2。活動の報告は無い）と、活動の要約の次の候補（ビュー v_activity_summary_candidate）を入れた後の値に直し（全体の数・取得範囲の並び・月ごとの数だけ）、2-60 を足した。
-- 12/25 B34：X の 12/25 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 24・地域情報の自動の要約 1・リポスト 3）と、活動の要約の選び方（ビュー v_activity_summary）を直した後の値に直し（全体の数・取得範囲の並び・月ごとの数・判定の数・要約の選び方の例外の数だけ）、2-59 を足した。
-- 12/24 B33：活動の数え方の第7版（RV0009。講演・勉強会・視察・ボランティア・町を歩いて回る活動を数える）と、X の 12/24 15:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 1）、活動の要約の書き方の直し 105、ビュー v_activity_summary を入れた後の値に直し（全体の数・取得範囲の並び・月ごとの数・今の版・前の回の「ほかの版の判定は無い」に第7版）、2-58 を足した。
-- 12/24 B32：X の 12/24 12:17 の取得（24 人の新しいポスト、定期の回。本人の投稿 23・地域情報の自動の要約 1・リポスト 4）を統合し、P0005 の今のブログ（MA0139）を発信媒体の表に足した後の値に直し（全体の数・取得範囲の並び・月ごとの数・判定の数・媒体の数だけ）、2-57 を足した。
--   2-54 の 使われていない X の出典 の確かめに fact_source（媒体の根拠の投稿 S013365）を、2-56 の AR011946 の媒体に MA0139 を入れた
CREATE TEMP VIEW council_candidacy AS SELECT c.* FROM candidacy c JOIN election e ON e.id = c.election_id WHERE e.office = '区議会議員';
CREATE TEMP VIEW council_term AS SELECT t.* FROM term t JOIN council_candidacy c ON c.id = t.candidacy_id;

-- =====================================================================
-- 1. 人のページ（目で見る用）
-- =====================================================================
\echo '== 1-1 概要（v_person_overview）'
-- 期待: 高橋 元気 / たかはし げんき / 1982-05-22（確定）/ 名簿の当選回数 2（2026-11-24 現在）/ 数えた当選 2・任期 2・立候補 2
--       現職 / 議席 7 / 今の会派 中央みらい
\x on
SELECT * FROM v_person_overview WHERE person_id = 'P0001';
\x off

\echo '== 1-2 任期（term）'
-- 期待: T0001 2019-05-01〜2023-05-01（推定・任期満了）、T0002 2023-05-01〜（続いている・議席7）
SELECT id, start_earliest, end_earliest, end_text, is_ongoing, end_reason, seat_number, start_estimated
FROM term WHERE person_id = 'P0001' ORDER BY start_earliest;

\echo '== 1-3 所属（今）'
-- 期待: あたらしい党（食い違いあり・続いているか未確認）、中央みらいテーブル（確認済み・続いている）
SELECT org_name, org_kind, certainty, status_text FROM v_current_affiliation WHERE person_id = 'P0001' ORDER BY org_kind DESC;

\echo '== 1-4 賛否のまとめ（v_person_vote）'
-- 期待（UI の直しの後。1つの議決に1行）: 賛成（全会一致・出席確認）612、賛成（会派の賛否）143、全会一致（出席未確認）6、
--   賛成（会派は不確定）21、賛成（公式記録（個人名）・会派が割れた 3件）3、反対 3、本人の申告 1、欠席 1、除斥 1
SELECT display_text, basis, certainty, count(*) FROM v_person_vote WHERE person_id = 'P0001'
GROUP BY 1, 2, 3 ORDER BY 4 DESC;

\echo '== 1-5 会派が反対した議決'
-- 期待（統合後）: 全会派の分。P0001 の会派（O0012・O0013・O0002・O0003・O0004・O0005）の分は 2-2 で数える
SELECT org_id, decision_id, title, label_at_time FROM v_faction_opposed ORDER BY decision_id;

\echo '== 1-6 活動の数（v_activity_count、数えた分）'
-- 期待（統合後）: v0-draft 22、v0.1-draft 198（30＋AJ000064 を数える に直した 1＋B 60＋C 107）
SELECT version, sum(n) FILTER (WHERE verdict = '数える') AS counted, sum(n) AS all_judged
FROM v_activity_count WHERE person_id = 'P0001' GROUP BY 1 ORDER BY 1;

\echo '== 1-7 出典（v_person_source、多く使ったもの10件）'
-- 期待: 上位 10件（データで変わる）
SELECT source_id, publisher, primary_kind, n_uses, used_in_tables FROM v_person_source
WHERE person_id = 'P0001' ORDER BY n_uses DESC, source_id LIMIT 10;

\echo '== 1-8 未確認事項（P0001 の分）'
SELECT id, status, reason, left(question, 50) AS question FROM open_item WHERE person_id = 'P0001' ORDER BY id;

-- =====================================================================
-- 2. 決まりごとの確かめ（実データ）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '人の数（2011〜2023の立候補者を名寄せ）※データで変わる。12/16 R46：二瓶文徳の 2 行を P0035 にまとめた（P0045 は id_redirect）。12/18 B15：区長選の立候補者 12 人は別に数える（区議とはつないでいない）', '94|12',
  (SELECT count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM candidacy c JOIN election e ON e.id = c.election_id WHERE c.person_id = p.id AND e.office = '区長')) || '|' ||
          count(*) FILTER (WHERE EXISTS (SELECT 1 FROM candidacy c JOIN election e ON e.id = c.election_id WHERE c.person_id = p.id AND e.office = '区長')) FROM person p)
UNION ALL SELECT '立候補の数（区議選｜区長選〈12/18 B15〉）', '172|16', (SELECT count(*) FROM council_candidacy) || '|' || (SELECT count(*) FROM candidacy) - (SELECT count(*) FROM council_candidacy)
UNION ALL SELECT '2011年の立候補者・当選者', '39/30',
  (SELECT candidates || '/' || winners FROM v_election_summary WHERE election_id = 'E2011')
UNION ALL SELECT '2023年の立候補者・当選者', '41/30',
  (SELECT candidates || '/' || winners FROM v_election_summary WHERE election_id = 'E2023')
UNION ALL SELECT '高橋元気の立候補', 'C2019-0029,C2023-0009',
  (SELECT string_agg(id, ',' ORDER BY id) FROM candidacy WHERE person_id = 'P0001')
UNION ALL SELECT '名簿の当選回数と数えた回数', '一致',
  (SELECT check_result FROM v_term_count_check WHERE person_id = 'P0001')
UNION ALL SELECT '今の会派', '中央みらい', (SELECT current_faction FROM v_person_overview WHERE person_id = 'P0001')
UNION ALL SELECT '議席', '7', (SELECT seat_number::text FROM v_person_overview WHERE person_id = 'P0001')
UNION ALL SELECT '賛否の行（議決 810 件のうち賛否の記録が無い請願 7件を除く 803 件。1つの議決に1行：05 §14 #17）', '803|803', (SELECT count(*) || '|' || count(DISTINCT decision_id) FROM v_person_vote WHERE person_id = 'P0001')
UNION ALL SELECT '会派が割れた 3件は記録（会議録）が導出（不明）に勝って1行（05 §14 #17）', 'D000227:公式記録（個人名）:賛成,D000265:公式記録（個人名）:賛成,D000276:公式記録（個人名）:賛成',
  (SELECT string_agg(decision_id || ':' || basis || ':' || display_text, ',' ORDER BY decision_id) FROM v_person_vote
    WHERE person_id = 'P0001' AND decision_id IN ('D000227', 'D000265', 'D000276'))
UNION ALL SELECT '無記名投票の議決は本人の申告だけ', '本人の申告:賛成',
  (SELECT string_agg(v.basis || ':' || v.choice, ',') FROM v_person_vote v JOIN decision d ON d.id = v.decision_id
    WHERE d.ballot = '無記名投票' AND v.person_id = 'P0001')
UNION ALL SELECT '本人の懲罰の議決は除斥', '除斥（本人の懲罰の議決）',
  (SELECT derived_from FROM v_person_vote WHERE decision_id = 'D000083' AND person_id = 'P0001')
UNION ALL SELECT '不確定の導出 P0001｜全員（P0001：前任期の始め 6・終わり 15。OI0051・OI0052。全員は収集D の統合で 21→516：始まりの幅 OI0137・終わりの幅 OI0145 ほか。12/11 J で 516→515：川畑善智の改称の日 2026-06-22 の幅にあった D000081 が会議録で 06-30 に決まった。12/16 RBK で 515→396・P0001 21→15：会派構成のページの保存記録の版の日で前任期の所属の幅を狭めた〈MERGE_REPORT §44〉。データで変わる）', '15|323',
  (SELECT count(*) FILTER (WHERE person_id = 'P0001') || '|' || count(*) FROM v_vote_uncertain)
UNION ALL SELECT '活動 v0-draft の数えた数', '22',
  (SELECT sum(n)::text FROM v_activity_count WHERE rubric_version_id = 'RV0001' AND verdict = '数える')
UNION ALL SELECT '活動 v0.1-draft の数えた数（統合後。P0001 198＋収集F 812＋F2 81〈新しい活動 79・保留から数えるへ 4・数えるから保留へ 2〉＋B2〈X の 12/9 夜の分〉71＋B3〈X の 12/10 朝の分：P0001 32・P0002 23〉55＋B4〈X の 12/11 の分：P0002 59＋保留から数えるへ 1・P0003 711・P0004 17〉788＋B5〈X の 12/12〜14 の分：新しい活動 1,069＋保留から数えるへ 1〉1,070）', '3075',
  (SELECT sum(n)::text FROM v_activity_count WHERE rubric_version_id = 'RV0002' AND verdict = '数える')
UNION ALL SELECT '一般質問の回数（score。今任期 2023-05-01〜）', '5', (SELECT value::text FROM score WHERE person_id = 'P0001')
UNION ALL SELECT '公約の項目（P0001：2023 の 76＋前文、2019 の 29）', '106', (SELECT count(*)::text FROM pledge_item i JOIN candidacy c ON c.id = i.candidacy_id WHERE c.person_id = 'P0001')
UNION ALL SELECT '公約の項目（全員：P0001 の 106＋収集 E の 349＋P0019 の 2023 年の前文 1〈12/19 B20〉｜区長の約束 13〈12/18 B15〉）', '480|13',
  (SELECT count(*) FILTER (WHERE i.candidacy_id IN (SELECT id FROM council_candidacy)) || '|' || count(*) FILTER (WHERE i.candidacy_id NOT IN (SELECT id FROM council_candidacy)) FROM pledge_item i)
UNION ALL SELECT 'pledge_item にこちらの言葉の列が無い（text_ours・quote_short）', '0',
  (SELECT count(*)::text FROM information_schema.columns WHERE table_schema = 'pub' AND column_name IN ('text_ours', 'quote_short'))
UNION ALL SELECT '公約の原文のある場所（項目×文書。P0001 126＋収集 E 349＋B20 1｜区長の約束 13〈12/18 B15〉）', '500|13',
  (SELECT count(*) FILTER (WHERE i.candidacy_id IN (SELECT id FROM council_candidacy)) || '|' || count(*) FILTER (WHERE i.candidacy_id NOT IN (SELECT id FROM council_candidacy))
     FROM pledge_source s JOIN pledge_item i ON i.id = s.pledge_item_id)
UNION ALL SELECT 'サイトに出す公約の原文（お知らせ方式。前文だけ抜粋）', '原文:125,原文（抜粋）:1',
  (SELECT string_agg(display || ':' || n, ',' ORDER BY display) FROM
     (SELECT display, count(*) AS n FROM site.v_pledge_text WHERE person_id = 'P0001' GROUP BY 1) x)
UNION ALL SELECT '公約の原文を OSS データに入れる行（再配布の許諾が無いので 0）', '0', (SELECT count(*)::text FROM site.v_dist_pledge_text)
UNION ALL SELECT '写真を出すビュー（12/10 から全員 区議会の議員名簿の写真。前の本人のサイト 16・選挙公報 11 は予備。運営者 12/9「基本出す」・12/10）', '27', (SELECT count(*)::text FROM site.v_person_photo)
UNION ALL SELECT '写真を OSS データに入れる行', '0', (SELECT count(*)::text FROM site.v_dist_person_photo)
UNION ALL SELECT '掲載のお知らせ（P0001）', '未送付|なし', (SELECT status || '|' || removal FROM pledge_notice WHERE person_id = 'P0001')
UNION ALL SELECT '配らないもの（v_withheld。データで変わる。12/10 B2 の X の本文 335、B3 の 302、12/11 B4 の 2006、12/15 B5 の 3967、12/15 RV4 のパブリックコメントの提出の報告 15、12/15 B7 の 620、12/16 RB〈選挙ドットコム内ブログの本文〉の 55、12/16 R50〈note と選挙ドットコム内ブログの本文〉の 91、12/16 B8〈X の 12/15 夕〜12/16 の取得〉の 1010、12/16 B8K〈分けた活動の報告〉の 3、12/17 B9〈X の 12/17 朝の取得〉の 56、12/17 B10〈X の 12/17 昼の取得〉の 135、12/17 B11〈X の 12/17 午後の取得〉の 95、12/18 B14〈X の 12/18 の取得〉の 531 を足した。12/18 B15 で区長の約束の原文 13。12/18 B16〈X の 12/18 午後の取得〉の 530 を足した。12/19 B20 で公約の原文 1）', 'priv.report_body:10738,site.person_photo:27,site.pledge_text:513',
  (SELECT string_agg(withheld_table || ':' || n, ',' ORDER BY withheld_table) FROM
     (SELECT withheld_table, count(*) AS n FROM site.v_withheld GROUP BY 1) x)
UNION ALL SELECT '配らない文章で、取れる場所（url と番号かページ）が無いもの', '0',
  (SELECT count(*)::text FROM site.v_withheld WHERE kind = '文章'
     AND (url IS NULL OR (pointer_table IN ('pledge_source', 'party_pledge') AND locator IS NULL AND page IS NULL)))
UNION ALL SELECT 'pub のビューは site・priv を読まない', '0',
  (SELECT count(*)::text FROM information_schema.view_table_usage WHERE view_schema = 'pub' AND table_schema IN ('site', 'priv'))
UNION ALL SELECT 'pub の表は site・priv を指さない（外部キー）', '0',
  (SELECT count(*)::text FROM pg_constraint co
     JOIN pg_class cl ON cl.oid = co.conrelid  JOIN pg_namespace cn ON cn.oid = cl.relnamespace
     JOIN pg_class fl ON fl.oid = co.confrelid JOIN pg_namespace fn ON fn.oid = fl.relnamespace
    WHERE co.contype = 'f' AND cn.nspname = 'pub' AND fn.nspname IN ('site', 'priv'))
UNION ALL SELECT 'site・priv の表は、どれも column_license に配り方がある', '0',
  (SELECT count(*)::text FROM information_schema.tables t WHERE t.table_schema IN ('site', 'priv') AND t.table_type = 'BASE TABLE'
     AND NOT EXISTS (SELECT 1 FROM column_license l WHERE l.schema_name = t.table_schema AND l.table_name = t.table_name))
UNION ALL SELECT '「許諾した人の分だけ配る」表と site.v_dist_ ビューが一致', 'party_pledge_text,person_photo,pledge_text|party_pledge_text,person_photo,pledge_text',
  (SELECT (SELECT string_agg(DISTINCT table_name, ',' ORDER BY table_name) FROM column_license
            WHERE schema_name = 'site' AND distribution = '許諾した人の分だけ配る')
          || '|' ||
          (SELECT string_agg(substr(table_name, 8), ',' ORDER BY table_name) FROM information_schema.views
            WHERE table_schema = 'site' AND table_name LIKE 'v\_dist\_%'))
UNION ALL SELECT '配らない列（個人の情報を除く）に取れる場所の書き方がある', '0',
  (SELECT count(*)::text FROM column_license WHERE distribution IN ('許諾した人の分だけ配る', '配らない（出典から取れる）') AND pointer IS NULL)
UNION ALL SELECT 'pub のビューで質疑の原文を使うもの（人ごとにまとめて配らない）', '0',
  (SELECT count(*)::text FROM information_schema.view_column_usage
    WHERE view_schema = 'pub' AND table_name = 'speech_remark' AND column_name = 'text')
UNION ALL SELECT '許諾の記録（4種とも未依頼）', '4:未依頼',
  (SELECT count(*) || ':' || string_agg(DISTINCT status, ',') FROM permission WHERE person_id = 'P0001')
UNION ALL SELECT 'X の出典の題に投稿の本文を入れていない', '0',
  (SELECT count(*)::text FROM source WHERE url LIKE 'https://x.com/%/status/%' AND title NOT LIKE 'X の投稿（%')
UNION ALL SELECT '連絡先の所在地に番地が無い（所在地の行）', '0',
  (SELECT count(*)::text FROM contact WHERE kind = '事務所の所在地（町名まで）' AND value ~ '[0-9０-９]')
UNION ALL SELECT '発言の原文の列にライセンスの注記がある', '各発言者の著作物。著作権法40条1項により利用。データのライセンスの対象外',
  (SELECT license_note FROM column_license WHERE table_name = 'speech_remark' AND column_name = 'text')
UNION ALL SELECT '投票区別の投票率（2011・2015・2019・2023）', '84', (SELECT count(*)::text FROM election_precinct)
UNION ALL SELECT '年代別の投票率', '78', (SELECT count(*)::text FROM election_age_turnout)
UNION ALL SELECT '按分票の得票（小数3桁のまま）が残っている', 'true',
  (SELECT bool_or(votes::text ~ '\.[0-9]{3}$')::text FROM candidacy);

-- =====================================================================
-- 2-2. 統合（12/9 夕：収集 A・B・C と統合作業 M）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '議決（2019-05〜2026-12 の本会議。A2 の後は会議録にだけあった不採択の請願 3件を含む）・うち全会一致', '810|626',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE is_unanimous) FROM decision)
UNION ALL SELECT '会期 44 の議決が全部入り（SS0023 は結果のページが未公開のため区議会だより 第278号から。12/29 B48）', '44|全部',
  (SELECT count(*) FILTER (WHERE decisions_loaded = '全部') || '|' || max(decisions_loaded) FILTER (WHERE id = 'SS0023') FROM session)
UNION ALL SELECT '前任期の会派の移り（AF0002 の終わり＝AF0007 の始まり＝改称の日の幅。12/16 RBK：令和3年5月7日更新の会派構成のページで 5/14 → 5/7 に狭め、12/29 B49：区議会だより 第250号で 5/7 と決まった）', '2021-05-07〜2021-05-07|2021-05-07〜2021-05-07|2021-05-07〜2021-05-07',
  (SELECT string_agg(x, '|' ORDER BY k) FROM (
     SELECT 1 AS k, end_earliest || '〜' || end_latest AS x FROM affiliation WHERE id = 'AF0002'
     UNION ALL SELECT 2, start_earliest || '〜' || start_latest FROM affiliation WHERE id = 'AF0007'
     UNION ALL SELECT 3, on_earliest || '〜' || on_latest FROM org_lineage WHERE from_org_id = 'O0012' AND to_org_id = 'O0013') y)
UNION ALL SELECT '前任期と今任期の「あたらしい中央」「かがやき中央」は別の行', 'O0012:あたらしい中央,O0013:かがやき中央',
  (SELECT string_agg(org_id || ':' || o.name, ',' ORDER BY org_id) FROM affiliation a JOIN org o ON o.id = a.org_id
    WHERE a.person_id = 'P0001' AND a.start_earliest < '2023-05-01' AND o.kind = '会派')
UNION ALL SELECT '懲罰の議決の会派の賛否は1行（FV000082 は欠番・id_redirect）', '1|FV000316',
  (SELECT count(*) FILTER (WHERE org_id IN ('O0003','O0012')) || '|' ||
          (SELECT new_id FROM id_redirect WHERE old_id = 'FV000082') FROM faction_vote WHERE decision_id = 'D000083')
UNION ALL SELECT 'id_redirect の行き先はある・欠番は使われていない（会派の賛否と、12/15 R2T の施設・場所、12/16 R46 の人、12/16 R50K の活動、12/28 B40 の質問・経歴・未確認事項・発言）', '0',
  (SELECT count(*)::text FROM id_redirect r
    WHERE (r.new_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM faction_vote f WHERE f.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM facility f WHERE f.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM person p WHERE p.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM activity a WHERE a.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM speech a WHERE a.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM career a WHERE a.id = r.new_id)
                                AND NOT EXISTS (SELECT 1 FROM open_item a WHERE a.id = r.new_id))
       OR EXISTS (SELECT 1 FROM speech a WHERE a.id = r.old_id)
       OR EXISTS (SELECT 1 FROM career a WHERE a.id = r.old_id)
       OR EXISTS (SELECT 1 FROM open_item a WHERE a.id = r.old_id)
       OR EXISTS (SELECT 1 FROM speech_remark a WHERE a.id = r.old_id)
       OR EXISTS (SELECT 1 FROM faction_vote f WHERE f.id = r.old_id)
       OR EXISTS (SELECT 1 FROM activity a WHERE a.id = r.old_id)
       OR EXISTS (SELECT 1 FROM facility f WHERE f.id = r.old_id)
       OR EXISTS (SELECT 1 FROM person p WHERE p.id = r.old_id)
       OR (r.old_id !~ '^(FV|FC|P|AC|SP|CR|OI|SPR)[0-9]+$'))
UNION ALL SELECT 'P0001 の一般質問（前任期 8・今任期 5）', '13',
  (SELECT count(*)::text FROM speech WHERE person_id = 'P0001' AND kind = '一般質問')
UNION ALL SELECT 'P0001 の賛否で会派が反対したもの（2021-11 副区長・2022-09 補正・2023-05 補正）', '3',
  (SELECT count(*)::text FROM v_person_vote WHERE person_id = 'P0001' AND choice = '反対')
UNION ALL SELECT '「会派の賛否の記録が無い」は画面に出ない（会派が割れた 3件は記録が勝つ。05 §14 #17。前は 3）', '0',
  (SELECT count(*)::text FROM v_person_vote WHERE person_id = 'P0001' AND display_text = '不明（会派の賛否の記録が無い）')
UNION ALL SELECT '活動（全部）・判定は活動1つに RV0002 で1行（P0001 395＋収集F 1,406＋F2 94＋B2 174＋B3 143＋B4 1,370＋B5 2,414。12/15 RV4 でパブリックコメントの提出 14、12/15 B7〈X の 12/15 の取得〉で 424、12/16 RB〈選挙ドットコム内ブログの本文〉で 26 を足した。この 14＋424＋26 は第2版〈RV0004〉の判定だけ。12/16 R50〈note などの本文〉で 22 を足した。この 22 は第3版〈RV0005〉の判定だけ。12/16 R50K で AC006462 を AC004869 にまとめて 21。12/16 B8〈X の 12/15 夕〜12/16 の取得〉で 808 を足した。この 808 も第3版の判定だけ。12/16 B8K で 3 を分けて足した〈第3版の判定だけ〉。12/17 B9〈X の 12/17 朝の取得〉で 32 を足した〈第3版の判定だけ〉。12/17 B10〈X の 12/17 昼の取得〉で 95 を足した〈第3版の判定だけ〉。12/17 B11〈X の 12/17 午後の取得〉で 45 を足した〈第3版の判定だけ〉。12/18 B12 で AC007326 を AC007428 にまとめて 7,463。12/18 B14〈X の 12/18 の取得〉で 327 を足した〈第5版の判定だけ〉。12/18 B16〈X の 12/18 午後の取得〉で 300 を足した〈第5版の判定だけ〉）', '8904|5996|0',
  (SELECT (SELECT count(*) FROM activity) || '|' || (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0002')
          || '|' || (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id)))
UNION ALL SELECT 'RV0002 の期間（2023-05-01〜）より前の活動にも RV0002 の判定がある（運営者が決める。OI0050。P0001 129＋収集F 410＋F2 5）', '544|未解決',
  (SELECT count(*) || '|' || (SELECT status FROM open_item WHERE id = 'OI0050') FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0002' AND COALESCE(a.start_earliest, a.start_latest) < '2023-05-01')
UNION ALL SELECT 'date_wording に足した値（一昨日・先月末。一昨日は収集F の AR000824 と B2 の X の 1、B4 の X の 2、B5 の X の 4、B7 の X の 2、B8 の X の 1 も）', '一昨日:14,先月末:1',
  (SELECT string_agg(date_wording || ':' || n, ',' ORDER BY date_wording) FROM
     (SELECT date_wording, count(*) AS n FROM activity_report WHERE date_wording IN ('一昨日','先月末') GROUP BY 1) x)
UNION ALL SELECT 'X の 2026-08 は月全体（本人の投稿 29・全部 105・一部ではない）', '105|29|0',
  (SELECT max(count) FILTER (WHERE post_type = '全部') || '|' || max(count) FILTER (WHERE post_type = '本人の投稿') || '|' || count(*) FILTER (WHERE is_partial)
     FROM media_monthly WHERE media_account_id = 'MA0002' AND month = '2026-08')
UNION ALL SELECT 'X の投稿の出典は「検索結果」から取った（直接のものは党籍の追補の 2件と、12/16 B8 の P0026 のプロフィールのポストの一覧から読んだ投稿 52 だけ）', '59',
  (SELECT count(*)::text FROM source WHERE url ~ '^https://x\.com/[^/]+/status/' AND via = '直接')
UNION ALL SELECT '写真：site.person_photo に P0001 の1行（運営者 12/9 15:34）・許諾は未依頼のまま・サイトに出す 1・OSS データは 0', '1|未依頼|1|0',
  (SELECT (SELECT count(*) FROM site.person_photo WHERE person_id = 'P0001') || '|' ||
          (SELECT status FROM permission WHERE person_id = 'P0001' AND kind = '写真の掲載') || '|' ||
          (SELECT count(*) FROM site.v_person_photo WHERE person_id = 'P0001') || '|' || (SELECT count(*) FROM site.v_dist_person_photo))
UNION ALL SELECT '公開の列（出典の note・未確認事項・外部 ID・アカウント・取得範囲の note）に手元のファイルの場所が無い', '0',
  (SELECT count(*)::text FROM (SELECT note AS t FROM source UNION ALL SELECT description FROM source
                               UNION ALL SELECT question FROM open_item UNION ALL SELECT how_to_resolve FROM open_item
                               UNION ALL SELECT note FROM fact_source UNION ALL SELECT note FROM external_id
                               UNION ALL SELECT note FROM media_account UNION ALL SELECT verified_how FROM media_account
                               UNION ALL SELECT note FROM media_collection) x WHERE t ~ 'research[\\/]_raw|[A-Za-z]:[\\/]Users')
UNION ALL SELECT '出典の無い行が無い（統合で足した表の source_id）', '0',
  (SELECT count(*)::text FROM (SELECT source_id FROM activity UNION ALL SELECT source_id FROM activity_report UNION ALL SELECT source_id FROM bill
                               UNION ALL SELECT source_id FROM decision UNION ALL SELECT source_id FROM faction_vote UNION ALL SELECT source_id FROM org
                               UNION ALL SELECT source_id FROM contact UNION ALL SELECT source_id FROM career) x WHERE source_id IS NULL)
UNION ALL SELECT '連絡先（P0001）', '5', (SELECT count(*)::text FROM contact WHERE person_id = 'P0001');

-- =====================================================================
-- 2-3. 収集 A2（会議録 2019-05〜2026-07）の統合の確かめ（12/9 夜）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '議決の meeting_id（会議録で日が決まった 742＋会議録から足した請願 3＋12/11 J の令和8年第二回定例会 42）・うち全会一致', '787|613',
  (SELECT count(meeting_id) || '|' || count(meeting_id) FILTER (WHERE is_unanimous) FROM decision)
UNION ALL SELECT '議決の meeting_id は会議の行があり、本会議で、日が decided_* とそろう', '0',
  (SELECT count(*)::text FROM decision d LEFT JOIN meeting m ON m.id = d.meeting_id
    WHERE d.meeting_id IS NOT NULL
      AND (m.id IS NULL OR m.body_kind <> '本会議' OR d.decided_earliest IS DISTINCT FROM m.held_on OR d.decided_latest IS DISTINCT FROM m.held_on))
UNION ALL SELECT '同じ日・同じ会議体の会議が2行ない（A2 の会議と正本の会議が重ならない。例外は 2026-05-29 の議会運営委員会：会議録が2本で顔ぶれが違う。D fixes §5）', 'M0899,M0900',
  (SELECT COALESCE(string_agg(ids, ';'), '(なし)') FROM (SELECT string_agg(id, ',' ORDER BY id) AS ids FROM meeting GROUP BY held_on, body_kind, COALESCE(committee_id, '') HAVING count(*) > 1) x)
UNION ALL SELECT 'P0001 の本会議の出席の記録（出席・欠席）。欠席は 2026-05-26 の1日（12/11 J で令和8年第二回定例会の 4 日を足した）', '166|1|2026-05-26',
  (SELECT count(*) FILTER (WHERE a.status = '出席') || '|' || count(*) FILTER (WHERE a.status = '欠席') || '|' ||
          max(m.held_on) FILTER (WHERE a.status = '欠席')
     FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE a.person_id = 'P0001' AND m.body_kind = '本会議')
UNION ALL SELECT 'P0001 の全会一致の議決：出席確認で賛成・欠席・出席未確認（会議録が未公開の令和8年第三回定例会。12/11 J で 46→6）', '612|1|13',
  (SELECT count(*) FILTER (WHERE derived_from = '全会一致（出席確認）' AND choice = '賛成') || '|' ||
          count(*) FILTER (WHERE derived_from = '全会一致（欠席）' AND choice = '欠席') || '|' ||
          count(*) FILTER (WHERE derived_from = '全会一致（出席未確認）' AND choice IS NULL)
     FROM v_person_vote WHERE person_id = 'P0001')
UNION ALL SELECT '欠席の日の議決に「賛成」が無い（全会一致からも会派からも）', '0',
  (SELECT count(*)::text FROM v_person_vote v JOIN decision d ON d.id = v.decision_id
     JOIN meeting_attendance a ON a.meeting_id = d.meeting_id AND a.person_id = v.person_id
    WHERE a.status <> '出席' AND v.choice = '賛成')
UNION ALL SELECT '全会一致からの「賛成」は、その日の出席の記録があるものだけ', '0',
  (SELECT count(*)::text FROM v_person_vote v JOIN decision d ON d.id = v.decision_id
    WHERE v.derived_from LIKE '全会一致%' AND v.choice = '賛成'
      AND NOT EXISTS (SELECT 1 FROM meeting_attendance a WHERE a.meeting_id = d.meeting_id AND a.person_id = v.person_id AND a.status = '出席'))
UNION ALL SELECT '会派が割れた 3件は会議録の記録で賛成（OI0033 解決）', 'D000227:賛成,D000265:賛成,D000276:賛成|解決',
  (SELECT string_agg(decision_id || ':' || choice, ',' ORDER BY decision_id) || '|' || (SELECT status FROM open_item WHERE id = 'OI0033')
     FROM person_vote WHERE person_id = 'P0001' AND basis = '公式記録（個人名）')
UNION ALL SELECT '前任期の一般質問の日（M0009・M0010・M0012・M0013 を会議録で直した）', '2021-03-02,2021-09-27,2022-11-21,2023-02-22',
  (SELECT string_agg(held_on::text, ',' ORDER BY id) FROM meeting WHERE id IN ('M0009', 'M0010', 'M0012', 'M0013'))
UNION ALL SELECT '一般質問 13 のうち会議録の範囲・文字数がある（SP000004・05 は会議録が未公開）', '11|SP000004,SP000005',
  (SELECT count(*) FILTER (WHERE range_start IS NOT NULL AND char_count IS NOT NULL) || '|' ||
          string_agg(id, ',' ORDER BY id) FILTER (WHERE range_start IS NULL)
     FROM speech WHERE person_id = 'P0001' AND kind = '一般質問')
UNION ALL SELECT '質疑の原文（speech_remark。A2 2,219＋D 27,749）', '31148', (SELECT count(*)::text FROM speech_remark)
UNION ALL SELECT '態度表明を読んだ人が空（会議録が未公開：FS0007・令和7年度決算 FS0090〜96。前任期 6・FS0046 は 12/10 I で会議録の態度表明から埋めた）',
  'FS0007,FS0090,FS0091,FS0092,FS0093,FS0094,FS0095,FS0096',
  (SELECT string_agg(id, ',' ORDER BY id) FROM faction_stance WHERE speaker_person_id IS NULL)
UNION ALL SELECT '議会運営委員会を外れた日（CMM0002。OI0012 解決）', '2024-12-04|2024-12-04|false',
  (SELECT end_earliest || '|' || end_latest || '|' || end_estimated FROM committee_member WHERE id = 'CMM0002')
UNION ALL SELECT 'A2 で解決した未確認事項 10', '10',
  (SELECT count(*)::text FROM open_item WHERE status = '解決'
      AND id IN ('OI0012','OI0013','OI0014','OI0026','OI0027','OI0030','OI0032','OI0033','OI0035','OI0036'))
UNION ALL SELECT 'A2・D の会議録の出典は全部、手元の保存場所が priv にある（公開の note には書かない。A2 397＋D 522）', '919|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM priv.source_local l WHERE l.source_id = s.id))
     FROM source s WHERE s.retrieved_on = '2026-12-09'
                     AND (s.note = 'published_* は会議の日（公開日ではない）' OR s.note LIKE '質疑の行では使っていない日の会議録。%'));
     -- 12/16 R51：note の書き出し（日付に取得・保存した会議録から読んだ）を外したので、外した後の note と取得日で探す
     -- 12/9 夜：公開の文から収集の記号を除いた（fixes_PUBTEXT_20261209.csv）ので、もとの「収集A2…」の書き出しを、直した後の書き出しで探す

-- =====================================================================
-- 2-4. UI で見つかった直し（12/9 深夜。05 §14 #17〜#22）の確かめ
--   X の引用の確かめは目安（heuristic）。次の2つで見る
--   (a) X の投稿が出典の行（活動の報告・本人の言い方・X の出典・X の出典をつないだ fact_source、X の報告がある活動とその判定）の
--       公開の文の列に、かぎかっこ（「」『』“”）が無い。X の投稿は引用せず、言い換えて書く決まりなので、かっこが出たら疑う
--   (b) pub・site の全部の文の列で、かぎかっこの中の文（7文字以上・ひらがなを含む＝名前でなく文）が priv.report_body（X の投稿の本文）にそのまま無い
--       （report_body に入っている投稿しか見られない。報告の行が無い投稿の引用は (a) で見る）。
--       会議録の範囲の列（speech.range_start・range_end）と数え方の本文（rubric_version.body）は見ない（会議録の発言・基準の例の文）。
--       本人のサイトとブログは X と同じ文を載せることがあるので、短い決まり文句（「本日は朝から」など）は 7文字の下限で外す
--       会議録の質疑の原文（pub.speech_remark.text）にも同じ文がある時は外す（12/9 収集D の統合で足した。会議録の中の事業名
--       「築地地区まちづくり事業」が X の投稿にも出て 4件当たったため。会議録の文は X の引用ではない。データは直していない）
--   本人のサイト・ブログ・会議録・公約の引用はかまわない（(a) は X が出典の行だけ。(b) は X の本文と同じ文だけ）
-- =====================================================================
CREATE TEMP TABLE xq (tbl text, row_id text, col text, txt text) ON COMMIT DROP;
INSERT INTO xq
SELECT 'activity_report', r.id, c.col, c.val FROM activity_report r JOIN source s ON s.id = r.source_id AND s.publisher = 'X',
       LATERAL (VALUES ('summary', r.summary), ('quote', r.quote), ('note', r.note)) c(col, val)
UNION ALL
SELECT 'activity_participant', p.id, 'self_framing', p.self_framing FROM activity_participant p JOIN source s ON s.id = p.source_id AND s.publisher = 'X'
UNION ALL
SELECT 'source', s.id, c.col, c.val FROM source s, LATERAL (VALUES ('title', s.title), ('description', s.description), ('note', s.note)) c(col, val)
 WHERE s.publisher = 'X'
UNION ALL
SELECT 'fact_source', f.id, c.col, c.val FROM fact_source f JOIN source s ON s.id = f.source_id AND s.publisher = 'X',
       LATERAL (VALUES ('note', f.note), ('locator', f.locator)) c(col, val)
UNION ALL
SELECT 'activity', a.id, c.col, c.val FROM activity a, LATERAL (VALUES ('title', a.title), ('place', a.place), ('note', a.note)) c(col, val)
 WHERE EXISTS (SELECT 1 FROM activity_report r JOIN source s ON s.id = r.source_id AND s.publisher = 'X' WHERE r.activity_id = a.id)
UNION ALL
SELECT 'activity_judgment', j.id, 'reason', j.reason FROM activity_judgment j
 WHERE EXISTS (SELECT 1 FROM activity_report r JOIN source s ON s.id = r.source_id AND s.publisher = 'X' WHERE r.activity_id = j.activity_id);

CREATE TEMP TABLE xq_body (tbl text, row_id text, col text, frag text, in_minutes boolean) ON COMMIT DROP;
-- 12/10 B3：本人のサイト・ブログから引いた名前・文が、あとで読んだ X の投稿にも同じ形で出たもの（X の引用ではない。行の出典は本人HP・本人ブログ）。
--   AP000001（本人HP S000201）・AR000749／AR000768（本人ブログの視察先の事業名）・AR001589／AR001607／AR001620（本人HP の見出し）・SL000834（本人HP）
CREATE TEMP TABLE xq_allow (frag text) ON COMMIT DROP;
INSERT INTO xq_allow VALUES ('お祭りなどはあくまでプライベートで参加'), ('高齢者みんな健康プロジェクト'), ('子育てネウボラ'), ('中央区エコまつり'), ('私が所属する地域政党あたらしい党');
-- 12/11 B4：同じく、本人HP・本人ブログ・選挙公報から引いた行事・団体の名前と HP の見出しが、12/11 に読んだ X の投稿（P0003 など）にも同じ形で出たもの。
--   CT0081（P0021 本人HP の mailto の文）・AR001579／S001980／S002126／AC001250（本人ブログの行事名）・CR0223（P0015 の選挙公報の地区委員会の名前）
INSERT INTO xq_allow VALUES ('ご意見をお聞かせください'), ('もの繋ぎフェス'), ('中央区健康福祉まつり2023'), ('日本橋五の部地区委員会'), ('社会を明るくする運動'), ('第23回なないろ祭');
-- 12/15 B5：同じく、本人ブログ（P0005 の goo blog の題・休診の案内）・会派のサイト（P0011 のレポートの名前）・本人HP・選挙公報・経歴の note・
--   出典の題（行事・施設・講演の名前）から引いた文が、12/12〜14 に読んだ X の投稿（P0005・P0011・P0013・P0017 など）にも同じ形で出たもの
INSERT INTO xq_allow VALUES ('2023.10.22可搬消防ポンプ等整備資格者講習、大変勉強になりました'), ('2025年1月1日発行した自身の区政報告'),
  ('5/11、未整理の地域資料40箱の監理の現状を、本の森ちゅうおうで視察'), ('6（日）と7（月）は、わんぱくKIDS医療支援・神輿消防団警戒出動等のため休診'),
  ('あるべき会計と現行の会計'), ('こばとおもちゃのとしょかん'), ('たけうちゆきみ'), ('シニアの方と、介護の課題について意見交換しました'),
  ('中央区を、子育て日本一の区へ'), ('勝どき商栄会役員'), ('区民参加型のオペラ'), ('区議選の結果報告'), ('奥村あきこレポート'),
  ('屋島山上交流拠点施設（やしまーる）'), ('岡山市北長瀬未来ふれあい総合公園を視察'), ('月島豆まき大会'), ('気象と地震から　考える防災'),
  ('江東区立豊洲西小学校の視察を経て'), ('消防団員として、水防訓練に参加するため、６月８日の診療が、短くなります'), ('社会を明るくする運動 in中央区'),
  ('築地食のまちづくり協議会理事'), ('若い世代の生きにくさをどう支えるか'), ('行政視察に伴い10/24-28休診'), ('金権腐敗政治を一掃するための請願署名'),
  ('９月３日（日）は、中央区総合防災訓練参加に伴い休診');
INSERT INTO xq_allow VALUES ('歯と口の健康週間'), ('中央区議会まちづくり・都市基盤対策特別委員会');   -- 12/31 B54：催しと委員会の名前（前からある活動の題と経歴の注）が、足した X の投稿の本文にも出た（X の引用ではない）
INSERT INTO xq_allow VALUES ('新たな政策提言');   -- 12/28 B41：選挙公報の公約の原文（X の引用ではない）
-- 12/16 R50：あとで読んだ note の本文にも同じ形で出たもの（X の引用ではない）。本人の note の記事の題（出典の題 S010697・S010734）、
--   P0002 の離党の報告の note の引用（出典 S002812 の説明・SL003163・SL003164・R0020。もとから本人の note の引用）、会議録の委員の呼び方（SL001710・SL001719・FS0099・OI0014）
INSERT INTO xq_allow VALUES ('静かで丁寧な選挙'), ('ノーマライゼーションの父'), ('高橋（ま）委員'),
  ('東京維新の中で広報局長・都心ブロック長として'), ('東京維新の中で広報局長・都心ブロック長として、執行部の元、仕事をさせていただきました'),
  ('令和7年8月末をもちまして、所属しておりました日本維新の会を離れ、無所属として活動する決意'),
  ('私は令和7年8月末をもちまして、所属しておりました日本維新の会を離れ、無所属として活動する決意を固めました');
-- 12/18 B14：本人HP の川風たより（区政報告）の活動報告の一覧の項目の名前（AR001722・AR001847 の要約。出典は本人の公式サイト）が、
--   あとで読んだ P0030 の X の投稿（2023-08・2023-12）にも同じ形で出たもの（X の引用ではない）
INSERT INTO xq_allow VALUES ('第5回にほんばし座談会'), ('れいわ新選組渋谷デモ');
DO $$
DECLARE c record;
BEGIN
  FOR c IN SELECT table_schema, table_name, column_name FROM information_schema.columns
            WHERE table_schema IN ('pub', 'site') AND data_type = 'text'
              AND table_name IN (SELECT table_name FROM information_schema.tables t WHERE t.table_schema = columns.table_schema AND t.table_type = 'BASE TABLE')
              AND (table_name, column_name) NOT IN (('speech', 'range_start'), ('speech', 'range_end'), ('rubric_version', 'body'))
  LOOP
    EXECUTE format($f$
      INSERT INTO xq_body
      SELECT DISTINCT %L, x.ctid::text, %L, m[1], EXISTS (SELECT 1 FROM pub.speech_remark sr WHERE strpos(sr.text, m[1]) > 0)
        FROM %I.%I x, LATERAL regexp_matches(x.%I, '[「『“]([^「」『』“”]{4,})[」』”]', 'g') m
       WHERE length(m[1]) >= 7 AND m[1] ~ '[ぁ-ゖ]' AND EXISTS (SELECT 1 FROM priv.report_body b WHERE strpos(b.body, m[1]) > 0)$f$,
      c.table_schema || '.' || c.table_name, c.column_name, c.table_schema, c.table_name, c.column_name);
  END LOOP;
END $$;

CREATE TEMP TABLE how_words (tbl text, col text, val text) ON COMMIT DROP;
DO $$
DECLARE c record;
BEGIN
  -- 12/16 R46：公開の文の取り方の言葉（API・API の URL）。列挙の値の列（source.via・media_collection.method）は除く
  --   （この 2 列は 12/16 R46K から公開の SQLite に入れない。export_sqlite.PUBLIC_OMIT_COLUMNS）
  -- 12/16 R46K：RSS・フィード・サイトマップ・lastmod・openSearch・X-WP-・.xml・応答の見出し・ログインなし・投稿の番号（id 25）・収集の仮の ID を足した
  --   （checks_sqlite.HOW_WORDS と同じ言葉）
  -- 12/16 R51：置き場所と取り方の言葉を足した（手元・ログイン・専用のブラウザ・読むだけ・Wayback・web.archive.org・保存記録の日・digest・DNS・
  --   WebFetch・保存物・保存した／保存して・取り直・検索の区間・取得の時点・日付 取得・収集の決まり・間隔をあけ など。
  --   data/staging/R51/scripts/build_fixes_R51.py の R51_WORDS・checks_sqlite.HOW_WORDS・deploy/public_sync.py の HOW_WORDS と同じ）。
  --   許す列（理由）：url で終わる列（出典そのものの場所。保存記録の URL は出典が保存記録であることを示す）、
  --   speech.range_start・range_end・petition_introducer.quote（会議録の原文＝第三者の発言）、
  --   site.person_photo.note（サイト・公開の SQLite・MCP・配布データのどれにも出ない列。写真の取り方は運営者 12/11 の決めで about に書いている）
  -- 12/16 R51K：§51 への検証の指摘で言葉を足した（取らない・別に読む・取っていない・写しただけ・取れた範囲・未取得（文の中）・の収集で・見て取る・
  --   取り込み直・別の通信・読み込み先・og:description・取れていない・取り切（文の中）・索引に出・期間を区切・転送後の URL・検索に出た分 など。
  --   data/staging/R51K/scripts/build_fixes_R51K.py の R51K_WORDS と同じ）。列挙の値（media_collection.completeness の 取り切った・未取得、
  --   session.results_status の 未取得）はセルの値そのものなので、前か後ろに文字がある形（.取り切・.未取得・未取得.）だけを見る
  FOR c IN SELECT table_schema, table_name, column_name FROM information_schema.columns
            WHERE table_schema IN ('pub', 'site') AND data_type = 'text'
              AND table_name IN (SELECT table_name FROM information_schema.tables t WHERE t.table_schema = columns.table_schema AND t.table_type = 'BASE TABLE')
              AND NOT (table_name = 'source' AND column_name = 'via') AND NOT (table_name = 'media_collection' AND column_name = 'method')
              AND NOT (table_name = 'speech_remark' AND column_name = 'text')     -- 会議録の原文（第三者の文）
              AND column_name NOT LIKE '%url'
              AND (table_name, column_name) NOT IN (('speech', 'range_start'), ('speech', 'range_end'), ('petition_introducer', 'quote'))
              AND NOT (table_schema = 'site' AND table_name = 'person_photo' AND column_name = 'note')
  LOOP
    EXECUTE format($f$INSERT INTO how_words SELECT %L, %L, left(%I, 60) FROM %I.%I
                        WHERE %I ~ '(^|[^A-Za-z])API([^A-Za-z]|$)|api\.[a-z]|/api/|wp-json|rest_route|fxtwitter|alt=json|/cdx/|(^|[^A-Za-z])RSS([^A-Za-z]|$)|フィード(?!バック)|sitemap|サイトマップ|lastmod|openSearch|totalResults|X-WP-|\.xml([^A-Za-z]|$)|応答の見出し|同じ応答|ログインなし|(^|[^A-Za-z])id [0-9]+|(^|[^A-Za-z])S-[A-Z0-9]+-[0-9]'
                           OR %I ~ '手元|ログイン|専用のブラウザ|読むだけ|Wayback|wayback|web\.archive\.org|保存記録の日|digest|DNS|WebFetch|保存物|保存した|保存して|保存済|保存は無|に保存|を保存|取り直|区間をつない|区間を重ね|区間を区切|区間ごとに取得|取得の時点|取得時の|取得の始まり|[朝昼夜]の取得|[0-9]の取得|[0-9] ?に取得|[0-9] 取得|取得 [0-9]|取得した範囲|取得して|全部取得|つきで取得|本文ごと|サイトの収集|収集の決まり|間隔をあけ|間隔を大きく|検索で取った|検索の記録'
                           OR %I ~ '取らない|別に読む|取っていない|写しただけ|取れた範囲|取得範囲|.未取得|未取得.|未収集|件は取得済|（取得済み）|の収集で|見て取る|を待って取る|ページを取る|取り込み直|取り込んだ|未取り込み|題名は取った|一覧を取った|一覧（[^）]*）を取った|本文を取った|別の通信|読み込み先|og:description|取れていない|.取り切|索引に出|期間を区切|〜取得日|が取れず|開いていない|開かない|転送後の URL|取った時|検索に出た分|ページの HTML|を読み込んで'$f$,
                   c.table_schema || '.' || c.table_name, c.column_name, c.column_name, c.table_schema, c.table_name, c.column_name, c.column_name, c.column_name);
  END LOOP;
END $$;

CREATE TEMP TABLE old_ids (tbl text, col text, n int) ON COMMIT DROP;
DO $$
DECLARE c record; k int;
BEGIN
  FOR c IN SELECT table_schema, table_name, column_name FROM information_schema.columns
            WHERE table_schema IN ('pub', 'site') AND data_type = 'text' AND column_name NOT LIKE '%url'
              AND table_name IN (SELECT table_name FROM information_schema.tables t WHERE t.table_schema = columns.table_schema AND t.table_type = 'BASE TABLE')
  LOOP
    EXECUTE format($f$SELECT count(*) FROM %I.%I WHERE %I ~ '(^|[^A-Za-z0-9_])S[0-9]{1,5}([^0-9年]|$)'$f$,
                   c.table_schema, c.table_name, c.column_name) INTO k;
    IF k > 0 THEN INSERT INTO old_ids VALUES (c.table_schema || '.' || c.table_name, c.column_name, k); END IF;
  END LOOP;
END $$;

INSERT INTO chk (name, expected, actual)
SELECT 'v_person_vote は 1人・1つの議決に1行（全員。05 §14 #17）', '0',
  (SELECT count(*)::text FROM (SELECT decision_id, person_id FROM v_person_vote GROUP BY 1, 2 HAVING count(*) > 1) x)
UNION ALL SELECT '(a) X の投稿が出典の行の公開の文にかぎかっこが無い（X の本文を引用しない。05 §14 #21）', '0',
  (SELECT count(*)::text FROM xq WHERE txt ~ '[「」『』“”]')
UNION ALL SELECT '(a) 確かめた X の行の文の数（X が出典の行が見えているかの確かめ。データで変わる。12/10 海老原の X の出典 S003040 の 2 つで 1624、B2〈X の 12/9 夜の分〉で 2875、B3〈X の 12/10 朝の分〉で 3990、B4〈X の 12/11 の分〉で 11796、B5〈X の 12/12〜14 の分〉で 26793、12/15 RV4〈第2版の判定 6,010 のうち X が出典の活動の理由と、パブリックコメントの提出の報告〉で 28912、B7〈X の 12/15 の分〉で 31313、12/16 RB〈X の報告がある活動 AC001505 の note〉で 31314、12/16 R49〈第3版の判定の理由〉で 33564、12/16 R50〈X の報告がある活動 AC001380 の場所〉で 33565、12/16 R51〈X の投稿の出典 S000416 の note「手元の調べ…から」を空に〉で 33564、12/16 B8〈X の 12/15 夕〜12/16 の分〉で 37647、12/16 B8K〈同じ日の理由 41 を空に・分けた活動 3 と報告 3・判定の理由 7〉で 37627、12/17 B9〈X の 12/17 朝の分〉で 37843、12/17 B10〈X の 12/17 昼の分〉で 38413、12/17 B11〈X の 12/17 午後の分〉で 38794、12/18 B12〈第4版の判定の理由〉で 41569、12/18 B13〈第5版の判定の理由〉で 44347、12/18 B14〈X の 12/18 の分〉で 46818、12/18 B16〈X の 12/18 午後の分〉で 48782、12/18 B17〈第6版の判定の理由〉で 51971、12/20 B21〈本人の表明の X の告知の出典の題・説明〉で 51973）', '62919',
  (SELECT count(*)::text FROM xq WHERE txt IS NOT NULL)
UNION ALL SELECT '(b) pub・site の文のかぎかっこの中に、X の投稿の本文（priv.report_body）と同じ文が無い（会議録の質疑の原文にもある文は除く）', '0',
  (SELECT count(*)::text FROM xq_body WHERE NOT in_minutes AND frag NOT IN (SELECT frag FROM xq_allow))
UNION ALL SELECT '(b) で本人のサイト・ブログの引用なので外した文（12/10 B3・12/11 B4・12/15 B5。行の出典はどれも本人HP・本人ブログ・会派のサイト・選挙公報・経歴。12/16 RBK：選挙ドットコム内ブログの出典の題を決まった題にしたので「社会を明るくする運動 in中央区」が無くなった。12/16 R46：報告の要約のかぎ括弧を外したので 13 が無くなった。12/16 R46K：一覧の項目の名前を 『』 で示したので「中央区エコまつり」が足された。12/16 R50：note の本文を足したので、本人の note の題・離党の報告の引用・会議録の委員の呼び方が足され、goo blog の一覧の出典 2 の題で 2 が足された。12/16 B8：公約の結果の請願の名前が P0030 の X の本文にも出た。12/18 B14：P0030 の本人HP の川風たよりの一覧の項目の名前 2 が P0030 の X の本文にも出た）', '6（日）と7（月）は、わんぱくKIDS医療支援・神輿消防団警戒出動等のため休診,あるべき会計と現行の会計,お祭りなどはあくまでプライベートで参加,こばとおもちゃのとしょかん,ご意見をお聞かせください,たけうちゆきみ,れいわ新選組渋谷デモ,ノーマライゼーションの父,中央区を、子育て日本一の区へ,中央区エコまつり,中央区健康福祉まつり2023,中央区議会まちづくり・都市基盤対策特別委員会,令和7年8月末をもちまして、所属しておりました日本維新の会を離れ、無所属として活動する決意,勝どき商栄会役員,区民参加型のオペラ,区議選の結果報告,奥村あきこレポート,屋島山上交流拠点施設（やしまーる）,新たな政策提言,日本橋五の部地区委員会,月島豆まき大会,東京維新の中で広報局長・都心ブロック長として,東京維新の中で広報局長・都心ブロック長として、執行部の元、仕事をさせていただきました,歯と口の健康週間,気象と地震から　考える防災,社会を明るくする運動,私が所属する地域政党あたらしい党,私は令和7年8月末をもちまして、所属しておりました日本維新の会を離れ、無所属として活動する決意を固めました,第23回なないろ祭,第5回にほんばし座談会,築地食のまちづくり協議会理事,若い世代の生きにくさをどう支えるか,金権腐敗政治を一掃するための請願署名,静かで丁寧な選挙,高橋（ま）委員|48',
  (SELECT string_agg(DISTINCT frag, ',') || '|' || count(*) FROM xq_body WHERE NOT in_minutes AND frag IN (SELECT frag FROM xq_allow))
UNION ALL SELECT '(b) で会議録にもあるので外した文（12/9 D：会議録の事業名。F：行事の名前「水の消防ページェント」AR001606・AR001944。12/10 B2：施設の名前「本の森ちゅうおう」が X の本文にも出た。12/10 B3：会議録にもある言い方 2 つ。12/11 B4：行事・会派・施設の名前など 10 が X の本文にも出た。12/15 B5：行事・施設・事業の名前など 8 が X の本文にも出た。12/15 B7：政党の名前「都民ファーストの会」など 4 が X の本文にも出た。12/16 RBK：選挙ドットコム内ブログの出典の題を決まった題にしたので「北長瀬未来ふれあい総合公園」が無くなった。データで変わる。12/16 R46：報告の要約のかぎ括弧を外したので 5 が無くなった。12/16 R46K：一覧の項目の名前を 『』 で示したので「健康福祉まつり」「水の消防ページェント」「築地まちづくり協議会」が足された。12/16 R50：note の本文を足したので、会議録にもある事業・催しの名前など 4 と、その名前のほかの行が足された。12/16 B8：X の本文を足したので「公共施設のあり方」などが足された。12/17 B10：X の本文を足したので、会派の名前「中央区議会れいわ新選組」が足された。12/18 B14：会議録にもある言い方・展示の名前 2 が P0027 の X の本文にも出た。12/18 B15：区長の所信表明の会議録の範囲の結び「ありがとうございました。」と、約束のその後の記録〈会議録〉の構想の名前「水辺環境の活用構想」が X の本文にも出た。12/18 B16：子ども政策の標語「こどもまんなか」が P0007 の X の本文にも出た。12/23 B31：P0005 のブログの記事の本文を足したので、会議録にもある言い方「参加していない」が足された）', 'ありがとうございました。,いずれもいない,かがやき中央から,こどもまんなか,こども家庭センター,こども誰でも通園制度,これがお江戸の盆ダンス,さわやかワーク中央,つくばエクスプレスと都心部・臨海地域地下鉄の接続事業化促進期成同盟会,とてもよかった,ぴったり保育園,ふくしの総合相談窓口,ふるさと中央区応援寄附,べらぼう～蔦重栄華乃夢噺～,ほっとプラザはるみ,まるごとミュージアム,スマートごみ箱,中央区にナウマンゾウがいたころ,中央区の公園と日本近代,中央区まるごとミュージアム,中央区健康福祉まつり,中央区文化・歴史ずかん,中央区議会れいわ新選組,中央区議会自由民主党議員団・政策の会,健康福祉まつり,働き方改革推進プラン,公共施設のあり方,区のホームページ,区民スポーツの日,参加していない,子どもの遊び場,新たなステージ,本の森ちゅうおう,水の消防ページェント,水辺環境の活用構想,第１回中央区晴海まつり,築地まちづくり協議会,築地地区まちづくり事業,築地地区まちづくり事業基本計画,育ちのサポートカルテ,認知症世界を歩いてみたら。展,都民ファーストの会,銀座・築地周辺みどりのプロムナード構想|97',
  (SELECT string_agg(DISTINCT frag, ',') || '|' || count(*) FROM xq_body WHERE in_minutes)
UNION ALL SELECT '党籍の追補の X の投稿（S000416・S000777）：外した引用は priv.source_local.note にある', '2',
  (SELECT count(*)::text FROM priv.source_local WHERE source_id IN ('S000416', 'S000777') AND note LIKE '公開の列から外した本文の引用%')
UNION ALL SELECT '引用の列の注記に「X の投稿の本文は引用しない」（self_framing・quote）', '2',
  (SELECT count(*)::text FROM column_license WHERE column_name IN ('self_framing', 'quote') AND license_note LIKE '%X の投稿の本文は引用しない%')
UNION ALL SELECT '活動の公開の文に個人宅・自宅が無い（「（個人宅のため記録しない）」だけ。05 §14 #22）', '0|2',
  (SELECT count(*) FILTER (WHERE t ~ '個人宅|自宅|知人宅|お宅' AND t <> '（個人宅のため記録しない）') || '|' ||
          count(*) FILTER (WHERE t = '（個人宅のため記録しない）')
     FROM (SELECT title AS t FROM activity UNION ALL SELECT place FROM activity UNION ALL SELECT note FROM activity
           UNION ALL SELECT summary FROM activity_report UNION ALL SELECT quote FROM activity_report UNION ALL SELECT note FROM activity_report
           UNION ALL SELECT self_framing FROM activity_participant UNION ALL SELECT note FROM activity_participant
           UNION ALL SELECT reason FROM activity_judgment UNION ALL SELECT value FROM contact) x)
UNION ALL SELECT '列の注記に、送らない連絡（掲載のお知らせ・許諾を得て・許諾の範囲で出す）が無い（05 §14 #18）', '0',
  (SELECT count(*)::text FROM column_license WHERE license_note ~ 'お知らせ|許諾を得て|許諾の範囲で' OR basis ~ 'お知らせ')
UNION ALL SELECT 'pub・site の文の列に旧い出典 ID（S26 など。6桁でないもの）が無い（url の列を除く。05 §14 #19）', '0',
  (SELECT COALESCE(sum(n), 0)::text FROM old_ids)
UNION ALL SELECT '会派が反対した 3件の議決は、どれも理由の出典（fact_source role＝理由）がある（05 §14 #20）', 'D000002:FV000002:2,D000338:FV000498:1,D000396:FV000583:1',
  (SELECT string_agg(fv.decision_id || ':' || fv.id || ':' || (SELECT count(*) FROM fact_source f WHERE f.target_table = 'faction_vote' AND f.target_id = fv.id AND f.role = '理由'),
                     ',' ORDER BY fv.decision_id)
     FROM faction_vote fv JOIN v_person_vote v ON v.decision_id = fv.decision_id AND v.person_id = 'P0001' AND v.choice = '反対'
    WHERE fv.choice = '反対' AND fv.org_id IN ('O0002', 'O0003', 'O0004', 'O0005', 'O0012', 'O0013'))
UNION ALL SELECT '反対の理由の会議録は、質疑・本会議の保存した会議録（取り直していない）', 'S001040,S001091,S001128,S013563',
  (SELECT string_agg(DISTINCT f.source_id, ',' ORDER BY f.source_id) FROM fact_source f JOIN priv.source_local l ON l.source_id = f.source_id
    WHERE f.role = '理由' AND f.target_table = 'faction_vote' AND l.local_path LIKE 'research/_raw/kaigiroku/%');

-- =====================================================================
-- 2-5. 収集D（現職全員の会議録）の統合（12/9 夜）の確かめ
--   現職＝2026-11-24 の議員名簿の 27 人（P0001〜P0030 のうち P0007・P0022・P0023 を除く）
-- =====================================================================
CREATE TEMP TABLE cur27 (person_id text PRIMARY KEY) ON COMMIT DROP;
INSERT INTO cur27 SELECT 'P' || lpad(n::text, 4, '0') FROM generate_series(1, 30) n WHERE n NOT IN (7, 22, 23);

INSERT INTO chk (name, expected, actual)
SELECT '現職27人に続いている任期がある｜続いている任期の人で名簿に無い人', '27|(なし)',
  (SELECT count(DISTINCT t.person_id) FROM council_term t JOIN cur27 c USING (person_id) WHERE t.is_ongoing)
  || '|' || (SELECT COALESCE(string_agg(DISTINCT t.person_id, ','), '(なし)') FROM council_term t WHERE t.is_ongoing AND t.person_id NOT IN (SELECT person_id FROM cur27))
UNION ALL SELECT '現職27人に今の会派がある（無い人は未確認事項が要る）｜会派も未確認事項も無い人', '27|(なし)',
  (SELECT count(DISTINCT a.person_id) FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '会派' JOIN cur27 c USING (person_id) WHERE a.is_ongoing)
  || '|' || (SELECT COALESCE(string_agg(c.person_id, ','), '(なし)') FROM cur27 c
              WHERE NOT EXISTS (SELECT 1 FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '会派' WHERE a.person_id = c.person_id AND a.is_ongoing)
                AND NOT EXISTS (SELECT 1 FROM open_item i WHERE i.person_id = c.person_id AND i.target_table = 'affiliation' AND i.status = '未解決'))
UNION ALL SELECT '任期の行（現職27＋前任期21〈P0001 を含む〉。議員の任期だけ。区長の任期 2 は 2-42）', '49|27|22',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE is_ongoing) || '|' || count(*) FILTER (WHERE start_earliest < '2023-01-01') FROM council_term)
UNION ALL SELECT '出欠の行の会議がある・出欠の行の人はその日に任期の中（任期の幅の外の出欠が無い）', '0|0',
  (SELECT count(*) FROM meeting_attendance a WHERE NOT EXISTS (SELECT 1 FROM meeting m WHERE m.id = a.meeting_id))
  || '|' || (SELECT count(*) FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id
              WHERE NOT EXISTS (SELECT 1 FROM v_term_bounds tb WHERE tb.person_id = a.person_id AND tb.s_poss <= m.held_on AND tb.e_poss > m.held_on))
UNION ALL SELECT '出欠の行（出席・欠席・遅刻と早退。統合の前 389・1＋D 9,516・149＋J 108・0。遅刻・早退は無い：あれば v_person_vote の扱いを決める）', '10380|155|0',
  (SELECT count(*) FILTER (WHERE status = '出席') || '|' || count(*) FILTER (WHERE status = '欠席') || '|' || count(*) FILTER (WHERE status IN ('遅刻', '早退')) FROM meeting_attendance)
UNION ALL SELECT '欠席の日の議決に、会派の賛否・全会一致から作った賛否（賛成・反対・退席など）が無い（D fixes §4）', '0',
  (SELECT count(*)::text FROM v_person_vote v JOIN decision d ON d.id = v.decision_id
     JOIN meeting_attendance a ON a.meeting_id = d.meeting_id AND a.person_id = v.person_id AND a.status = '欠席'
    WHERE v.basis = '導出' AND v.choice IS DISTINCT FROM '欠席')
UNION ALL SELECT '会議録の出欠（欠席）の行（会派の賛否がある議決 29・記録の無い請願 2）', '31|29|2',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE candidate_org_ids IS NOT NULL) || '|' || count(*) FILTER (WHERE candidate_org_ids IS NULL)
     FROM v_person_vote WHERE derived_from = '会議録の出欠（欠席）' AND choice = '欠席' AND certainty = '確定')
UNION ALL SELECT 'person_vote に「欠席」の行が無い（出欠から出す。D の 29 行は足していない）｜D の退席 28 はビューでも退席（記録が勝つ）', '0|28',
  (SELECT count(*) FROM person_vote WHERE choice = '欠席')
  || '|' || (SELECT count(*) FROM v_person_vote v JOIN person_vote pv ON pv.decision_id = v.decision_id AND pv.person_id = v.person_id
              WHERE pv.choice = '退席' AND v.choice = '退席' AND v.basis = '公式記録（個人名）')
UNION ALL SELECT '不確定は事実として出さない：v_vote_uncertain の表示は全部「不確定」「不明」「未確認」を含む', '0',
  (SELECT count(*)::text FROM v_vote_uncertain WHERE display_text !~ '不確定|不明|未確認')
UNION ALL SELECT 'P0001 の賛否の内訳（収集D の統合の前と同じ。12/16 RBK：会派構成のページの令和元年5月27日更新の版で、2019-05〜06 の会派の賛否 6 件の会派が決まった）',
  '会派の賛否/反対:3,会派の賛否/賛成:154,会派の賛否（不確定）/賛成:15,全会一致（出席未確認）:13,全会一致（出席確認）/賛成:612,全会一致（欠席）/欠席:1,申告/賛成:1,記録/賛成:3,除斥:1',
  (SELECT string_agg(k || CASE WHEN c IS NULL THEN '' ELSE '/' || c END || ':' || n, ',' ORDER BY k, c) FROM (
     SELECT CASE WHEN basis = '公式記録（個人名）' THEN '記録' WHEN basis = '本人の申告' THEN '申告'
                 WHEN derived_from = '会派の賛否' AND certainty = '不確定' THEN '会派の賛否（不確定）'
                 WHEN derived_from LIKE '除斥%' THEN '除斥' ELSE derived_from END AS k, choice AS c, count(*) AS n
       FROM v_person_vote WHERE person_id = 'P0001' GROUP BY 1, 2) x)
UNION ALL SELECT '全員の賛否の行（賛成・反対・欠席・退席・空。データで変わる。12/11 J：全会一致の出席未確認 1,080 と D000081 の川畑善智の不明 1 が賛成に。12/16 RBK：P0005 の会派の移りの幅を狭め、不明 2 が D000395 反対・D000396 賛成に）', '18745|355|184|34|354',
  (SELECT count(*) FILTER (WHERE choice = '賛成') || '|' || count(*) FILTER (WHERE choice = '反対') || '|' || count(*) FILTER (WHERE choice = '欠席')
          || '|' || count(*) FILTER (WHERE choice = '退席') || '|' || count(*) FILTER (WHERE choice IS NULL) FROM v_person_vote)
UNION ALL SELECT '前任期の会派（O0006〜O0021）は始め・終わりの幅がある（D fixes §3。会派の賛否の欄で確かめた幅）', '0',
  (SELECT count(*)::text FROM org WHERE id BETWEEN 'O0006' AND 'O0021' AND (start_latest IS NULL OR end_earliest IS NULL OR is_ongoing IS DISTINCT FROM FALSE))
UNION ALL SELECT '子ども子育て・高齢者対策特別委員会（CM0004）の消滅は 2026-05-29（D fixes §2）・出典あり', '2026-05-29|1',
  (SELECT abolished_on || '|' || (SELECT count(*) FROM fact_source WHERE target_table = 'committee' AND target_id = 'CM0004' AND target_column = 'abolished_on') FROM committee WHERE id = 'CM0004')
UNION ALL SELECT '政策の会（O0038、1人会派 2026-02-10〜12）と合流（OL0009 → O0023）（D fixes §6）', '政策の会|2026-02-10|2026-02-12|O0023|合流',
  (SELECT o.name || '|' || o.start_latest || '|' || o.end_earliest || '|' || l.to_org_id || '|' || l.kind FROM org o JOIN org_lineage l ON l.from_org_id = o.id WHERE o.id = 'O0038');

-- =====================================================================
-- 2-6. 収集F（現職26人の本人のサイト・ブログ）の統合（12/9 夜）の確かめ
--   写真（運営者 12/9：P0001 と同じ物差しで1人1枚まで・本人のサイト・ブログの写真だけ）、連絡先（町名まで）、活動（出典・判定）、
--   読めた範囲（media_collection・未確認事項）、選挙ドットコムの題名だけの行、党籍の食い違い、届出党派と政党の行
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '写真は1人1枚まで・どれも本人のサイト・ブログのページ（または令和5年の選挙公報 S001317・区議会の議員名簿 S000001。12/10 運営者）を出典（fact_source locator＝写真）に持ち、政党・第三者・報道の画像でない', '0',
  (SELECT count(*)::text FROM site.person_photo ph
    WHERE (ph.photo_url ~ 'go2senkyo|chuou-jimin|komei\.or\.jp/members|jcpchuo-kugidan|city\.chuo\.lg\.jp|web\.archive\.org|x\.com|twitter\.com|facebook|instagram'
           AND ph.photo_url !~ '^https://www\.city\.chuo\.lg\.jp/documents/1147/r5_kugi_senkyokuhou\.pdf#page=[1-4]&photo=r[1-4]c[1-3]$'
           AND ph.photo_url !~ '^https://www\.kugikai\.city\.chuo\.lg\.jp/kugikai/meibo\.html#photo=[0-9a-z_]+$')
       OR (SELECT count(*) FROM fact_source f JOIN source s ON s.id = f.source_id
            WHERE f.target_table = 'person' AND f.target_id = ph.person_id AND f.locator = '写真'
              AND (s.author_type = '本人' OR s.url LIKE 'https://www.komei.or.jp/km/%'
                   OR (s.id = 'S001317' AND ph.photo_url LIKE s.url || '#%')
                   OR (s.id = 'S000001' AND ph.photo_url LIKE s.url || '#photo=%'))) <> 1
       OR (SELECT count(*) FROM fact_source f WHERE f.target_table = 'person' AND f.target_id = ph.person_id AND f.locator = '写真') <> 1)
UNION ALL SELECT '表示する写真が全員 区議会の議員名簿（12/10 運営者）：表示の行｜出典の文が決まった形でない｜名簿のページの URL でない（画像への直リンク）｜写真の出典が名簿 S000001 でない', '27|0|0|0',
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE v.credit !~ '^中央区議会ホームページ 議員名簿より転載。写真は[0-9]{4}年([0-9]{1,2}月)?時点$') || '|' ||
          count(*) FILTER (WHERE v.photo_url !~ '^https://www\.kugikai\.city\.chuo\.lg\.jp/kugikai/meibo\.html#photo=[0-9a-z_]+$') || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'person' AND f.target_id = v.person_id
                                               AND f.locator = '写真' AND f.source_id = 'S000001'))
     FROM site.v_person_photo v)
UNION ALL SELECT '前の写真は予備として出典を控えている（locator 写真（予備））：全部｜うち選挙公報 S001317（12/10 の条件：「選管提供」と書かない）｜「選管提供」と書いた', '27|11|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE f.source_id = 'S001317') || '|' || count(*) FILTER (WHERE f.note LIKE '%選管提供%')
     FROM fact_source f WHERE f.target_table = 'person' AND f.locator = '写真（予備）')
UNION ALL SELECT '写真：現職27人のうち写真あり｜なし｜写真が無いのに未確認事項（写真を出していない）が無い人', '27|0|(なし)',
  (SELECT count(*) FILTER (WHERE EXISTS (SELECT 1 FROM site.person_photo ph WHERE ph.person_id = c.person_id)) || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM site.person_photo ph WHERE ph.person_id = c.person_id)) || '|' ||
          COALESCE(string_agg(c.person_id, ',') FILTER (WHERE NOT EXISTS (SELECT 1 FROM site.person_photo ph WHERE ph.person_id = c.person_id)
                     AND NOT EXISTS (SELECT 1 FROM open_item i WHERE i.person_id = c.person_id AND i.target_table = 'person'
                                       AND i.status = '未解決' AND i.question LIKE '写真を出していない%')), '(なし)')
     FROM cur27 c)
UNION ALL SELECT '写真の行は、どれも同じ人の「写真の掲載」の許諾の行を指し、許諾は未依頼（依頼しない方針）', '27|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE m.person_id IS DISTINCT FROM ph.person_id OR m.kind <> '写真の掲載' OR m.status <> '未依頼')
     FROM site.person_photo ph LEFT JOIN permission m ON m.id = ph.permission_id)
UNION ALL SELECT '連絡先に町名より細かい住所が無い（所在地は「中央区＋町名」だけ、ほかの種類の値にも番地が無い）', '0|0',
  (SELECT count(*) FILTER (WHERE kind = '事務所の所在地（町名まで）' AND (value !~ '^中央区[^0-9０-９]+$' OR value ~ '丁目|番地|番|号|階|ビル|[一二三四五六七八九十]丁'))
          || '|' || count(*) FILTER (WHERE kind <> '事務所の所在地（町名まで）' AND value ~ '中央区\S*[0-9０-９]+[-－ー丁番]')
     FROM contact)
UNION ALL SELECT '活動：どの活動にも出典・今の版（暫定版 第8版 RV0010。12/15 RV4 で RV0002 から第2版 RV0004 に、12/16 R50 で第3版に、12/18 B12 で第4版に、12/18 B13 で第5版に、12/18 B17 で第6版に、12/24 B33 で第7版に、12/28 B39 で第8版に替えた。12/18 B14 で今の版を見るように直した）の判定・参加の行がある（無い数）', '0|0|0',
  (SELECT count(*) FILTER (WHERE source_id IS NULL) || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0010')) || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id))
     FROM activity a)
UNION ALL SELECT '読めた範囲：報告の行があるアカウントは、どれも取得範囲（media_collection）がある', '0',
  (SELECT count(DISTINCT r.media_account_id)::text FROM activity_report r
    WHERE r.media_account_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM media_collection mc WHERE mc.media_account_id = r.media_account_id))
UNION ALL SELECT '読めた範囲：取得範囲が「一部」「未取得」の人には、どれも読めていない所の未確認事項（未解決）がある', '(なし)',
  (SELECT COALESCE(string_agg(DISTINCT ma.person_id, ','), '(なし)') FROM media_collection mc JOIN media_account ma ON ma.id = mc.media_account_id
    WHERE mc.completeness IN ('一部', '未取得')
      AND NOT EXISTS (SELECT 1 FROM open_item i WHERE i.person_id = ma.person_id AND i.status = '未解決'
                        AND i.target_table IN ('media_collection', 'media_account', 'activity')))
UNION ALL SELECT '現職26人（P0001 を除く）の取得範囲の行（収集F 42＋B3 の P0002 の X 2＋B4 の P0003・P0004 の X 3＋B5 の X 15〈P0009・P0019 は 2 行。P0004 は直した〉＋B7 の X 8〈P0025・P0026・P0027 は取った範囲と未取得の 2 行〉＋12/16 RB の note 3〈P0002 の 2024-07-31〜2025-05-07・P0003・P0012〉＋12/16 R50 の P0005 の goo blog 3〈前任期の一覧の読んだ所と読んでいない所〉＋12/16 B8 の X 4〈P0027 の取った範囲・P0029・P0030 の取った範囲と未取得〉＋12/17 B9 の X 1〈P0030 の 2026-02-02〜2026-07-29〉＋12/17 B10 の X 2〈P0030 の 2025-01-13〜2026-02-02・P0027 の 2025-03-05〜2025-05-04〉＋12/17 B11 の X 2〈P0030 の 2024-07-10〜2025-01-13・P0027 の 2025-02-14〜2025-03-05〉＋12/18 B14 の X 1〈P0027 の 2023-10-26〜2025-02-14。P0030 は未取得の行を取り切ったに〉＋12/18 B16 の X 2〈元の議員 P0007 の取った範囲と未取得〉）・取得範囲のあるアカウント', '672|64',
  (SELECT count(*) || '|' || count(DISTINCT mc.media_account_id) FROM media_collection mc JOIN media_account ma ON ma.id = mc.media_account_id
    WHERE ma.person_id <> 'P0001')
UNION ALL SELECT '選挙ドットコムの一覧（題名）だけから作った報告は、どれも note に「題名」と書いてある（183 のうち 147 は 12/10 に本文を読んで直した〈2-7〉。残り 36。12/16 RB で P0002 の 6 件は本文を読んで言い換えた〈note に題名は無い〉。12/16 R50 で P0025 の 22 件は本文を読んだ〈note は本文を読んだ〉）', '36|28',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE COALESCE(r.note, '') !~ '題名')
     FROM activity_report r JOIN priv.source_local l ON l.source_id = r.source_id WHERE l.local_path LIKE '%go2senkyo_api/%')
UNION ALL SELECT '収集F の活動の報告に X の投稿が無い（X は読んでいない。X の報告は P0001 の MA0002 と、12/10 B3 の P0002 の MA0091、12/11 B4 の P0003 の MA0055・P0004 の MA0027、12/15 B5 の 13 人〈P0005〜P0019〉、12/15 B7 の 5 人〈P0021・P0024〜P0027〉、12/16 B8 の 2 人〈P0029・P0030〉、12/18 B16 の元の議員 P0007 の MA0137 の X だけ）', '0',
  (SELECT count(*)::text FROM activity_report r JOIN media_account ma ON ma.id = r.media_account_id WHERE ma.platform = 'x' AND r.media_account_id NOT IN ('MA0002', 'MA0091', 'MA0055', 'MA0027',
     'MA0083', 'MA0015', 'MA0020', 'MA0073', 'MA0064', 'MA0043', 'MA0129', 'MA0031', 'MA0134', 'MA0049', 'MA0038', 'MA0087', 'MA0052',
     'MA0110', 'MA0067', 'MA0106', 'MA0136', 'MA0119', 'MA0121', 'MA0099', 'MA0137'))
UNION ALL SELECT '公開の文に私生活の言葉が無い（取得範囲・職業・連絡先の note）', '0',
  (SELECT count(*)::text FROM (SELECT note AS t FROM media_collection UNION ALL SELECT note FROM occupation_claim
                               UNION ALL SELECT note FROM contact UNION ALL SELECT note FROM media_account) x
    WHERE t ~ '不妊|出産|産休|妊娠|口座番号|振込先')
UNION ALL SELECT '党籍の食い違い（政党の所属で「食い違いあり」の人。推測で決めない）', 'P0001,P0014,P0018,P0020',
  (SELECT string_agg(DISTINCT a.person_id, ',' ORDER BY a.person_id) FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '政党'
    WHERE a.certainty = '食い違いあり')
UNION ALL SELECT '政党の行（あたらしい党＋収集F の 9）・届出党派が政党の行の名前と同じ立候補はどれもつながっている（つないだ数＝もとの P0001 の 2＋F の統合で 99｜つながっていない数）', '11|101|0',
  (SELECT (SELECT count(*) FROM org WHERE kind = '政党') || '|' ||
          count(*) FILTER (WHERE c.filed_party_org_id IS NOT NULL) || '|' ||
          count(*) FILTER (WHERE c.filed_party_org_id IS NULL AND c.filed_party IN (SELECT name FROM org WHERE kind = '政党'))
     FROM candidacy c)
UNION ALL SELECT '届出党派の行と、つないだ政党の名前が同じ', '0',
  (SELECT count(*)::text FROM candidacy c JOIN org o ON o.id = c.filed_party_org_id WHERE o.name <> c.filed_party)
UNION ALL SELECT '生年月日が日まで分かる人は、どの届出の年齢とも合う（P0001・収集E の分・収集F の 4人・H の 2人・12/10 I の P0020〈政党のページ〉で 14人。12/20 B22 の P0006〈本人のブログの日付と年齢から確定〉で 15人）', '16|0',
  (SELECT count(DISTINCT p.id) || '|' || count(*) FILTER (WHERE date_part('year', age(e.vote_date, p.birth_earliest)) <> c.age)
     FROM person p JOIN candidacy c ON c.person_id = p.id JOIN election e ON e.id = c.election_id
    WHERE p.birth_earliest = p.birth_latest AND c.age IS NOT NULL)
UNION ALL SELECT '党の役職（org_role）は、どれも政党か会派の所属の行を指す・収集F の分（政党の所属の役職）', '0|18',
  (SELECT count(*) FILTER (WHERE o.kind NOT IN ('政党', '会派')) || '|' || count(*) FILTER (WHERE o.kind = '政党' AND a.person_id <> 'P0001')
     FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id JOIN org o ON o.id = a.org_id);

-- =====================================================================
-- 2-7. F2（選挙ドットコムの投稿ページ 142件の本文）の統合（12/10）の確かめ
--   F が題名だけから作った行を本文で直した（data/staging/fixes_F2_20261210.csv）・新しい活動 94（staging/F2）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'F2：本文を読んだ投稿の出典 142 は、どれも via＝直接・保存場所が投稿のページ・note に「本文を読んだ」（12/16 R50K で「投稿のページで」を外した）・題に「題名だけ」が無い', '142|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.via <> '直接' OR s.note NOT LIKE '%本文を読んだ%' OR s.title LIKE '%題名だけ%'
                                                  OR s.retrieved_at IS NULL OR s.reuse <> 'リンクのみ')
     FROM source s JOIN priv.source_local l ON l.source_id = s.id WHERE l.local_path LIKE 'research/_raw/F2/go2/%')
UNION ALL SELECT 'F2：その出典を指す報告（F の直した 147＋新しい 94）は、どれも note が「本文を読んだ」で始まる・題名だけの注記が無い', '243|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE r.note NOT LIKE '本文を読んだ%' OR r.note ~ '題名|未取得')
     FROM activity_report r JOIN priv.source_local l ON l.source_id = r.source_id WHERE l.local_path LIKE 'research/_raw/F2/go2/%')
UNION ALL SELECT 'F2：その出典の活動に「本文を読めていない」理由の判定が残っていない', '0',
  (SELECT count(*)::text FROM activity_judgment j JOIN activity a ON a.id = j.activity_id JOIN priv.source_local l ON l.source_id = a.source_id
    WHERE l.local_path LIKE 'research/_raw/F2/go2/%' AND j.reason ~ '本文を読めていない')
UNION ALL SELECT 'F2：新しい活動（AC001802〜AC001895）の人ごとの数・どれも出典が本文を読んだ投稿', 'P0003:83,P0015:10,P0020:1|0',
  (SELECT string_agg(p.person_id || ':' || p.n, ',' ORDER BY p.person_id) || '|' || sum(p.bad) FROM (
     SELECT ap.person_id, count(*) AS n, count(*) FILTER (WHERE l.local_path NOT LIKE 'research/_raw/F2/go2/%') AS bad
       FROM activity a JOIN activity_participant ap ON ap.activity_id = a.id JOIN priv.source_local l ON l.source_id = a.source_id
      WHERE a.id BETWEEN 'AC001802' AND 'AC001895' GROUP BY ap.person_id) p);

-- =====================================================================
-- 2-8. B2（X P0001 の 12/9 夜の取得：2023-05 と 2024-01-09〜2025-03-20）の統合（12/10）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'X（MA0002）の取得範囲が切れ目なく並ぶ（未取得は 2019-04-21〜2023-05-01 だけ。2023-06-01〜2024-01-09 は 12/10 B3 で取り切った）', '2019-04-21〜2023-05-01:未取得 / 2023-05-01〜2023-06-01:取り切った / 2023-06-01〜2024-01-09:取り切った / 2024-01-09〜2025-03-20:取り切った / 2025-03-20〜2026-08-04:取り切った / 2026-08-04〜2026-08-04:取り切った / 2026-08-05〜2026-12-08:取り切った / 2026-12-08〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-22:取り切った / 2026-12-22〜2026-12-22:取り切った / 2026-12-22〜2026-12-23:取り切った / 2026-12-23〜2026-12-23:取り切った / 2026-12-23〜2026-12-24:取り切った / 2026-12-24〜2026-12-24:取り切った / 2026-12-24〜2026-12-25:取り切った / 2026-12-25〜2026-12-25:取り切った / 2026-12-25〜2026-12-26:取り切った / 2026-12-26〜2026-12-27:取り切った / 2026-12-27〜2026-12-27:取り切った / 2026-12-27〜2026-12-28:取り切った / 2026-12-28〜2026-12-28:取り切った / 2026-12-28〜2026-12-29:取り切った / 2026-12-29〜2026-12-29:取り切った / 2026-12-29〜2026-12-30:取り切った / 2026-12-30〜2026-12-30:取り切った / 2026-12-30〜2026-12-31:取り切った / 2026-12-31〜2026-12-31:取り切った / 2026-12-31〜2027-01-01:取り切った / 2027-01-01〜2027-01-01:取り切った / 2027-01-01〜2027-01-02:取り切った / 2027-01-02〜2027-01-02:取り切った',
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness, ' / ' ORDER BY from_date, to_date) FROM media_collection WHERE media_account_id = 'MA0002')
UNION ALL SELECT 'X（MA0002）の月ごとの数：月の数・はじめ・おわり・「全部」の合計・一部だけの月（取れた範囲の端）・2025-03 の全部（12/10 B3 で 2023-06〜2024-01 を足して 44 か月・一部だけは 2026-12）', '45|2023-05|2027-01|8365|2027-01|153',
  (SELECT count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
          COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
          max(count) FILTER (WHERE month = '2025-03' AND post_type = '全部')
     FROM media_monthly WHERE media_account_id = 'MA0002')
UNION ALL SELECT 'B2：X の投稿の報告 335 は、どれも出典が検索結果・本文（priv.report_body）あり', '343|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.via <> '検索結果' OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))
     FROM activity_report r JOIN source s ON s.id = r.source_id JOIN priv.source_local l ON l.source_id = s.id
    WHERE r.media_account_id = 'MA0002' AND (l.local_path LIKE 'research/_raw/C_takahashi/x/test_20261209_%'
          OR l.local_path ~ 'x_(20250119-20250320|20241120-20250119|20240921-20241120|20240724-20240922|20240526-20240725|20240327-20240526|20240127-20240327|20231128-20240127|20231116-20240115)_'))
UNION ALL SELECT 'OI0038（X の未取得）は残りの範囲（12/10 B3 の後は前の任期だけ。12/16 R51K で「未確認」に）を書き、止まった時の画面の文言を書いていない', '1|0',
  (SELECT count(*) FILTER (WHERE question LIKE '%2019-04-21〜2023-04-30（前の任期）の投稿が未確認%') || '|' ||
          count(*) FILTER (WHERE how_to_resolve ~ 'Something went wrong|制限')
     FROM open_item WHERE id = 'OI0038');

-- =====================================================================
-- 2-9. 生年（12/10 生年月日作業 H。data/staging/fixes_H_20261210.csv・staging/H）の確かめ
--   月日まで出すのは本人か公的な資料が月日まで公開している人だけ。ほかは年・月までの幅（年齢から数えた幅は推定）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '現職の生年：日まで・幅・空の人数（空は 0 人以下。12/10 I で P0020 が幅から日まで。12/20 B22 で P0006 が幅から日まで）', '15|12|0',
  (SELECT count(*) FILTER (WHERE p.birth_earliest = p.birth_latest) || '|' ||
          count(*) FILTER (WHERE p.birth_earliest < p.birth_latest) || '|' ||
          count(*) FILTER (WHERE p.birth_earliest IS NULL OR p.birth_latest IS NULL)
     FROM person p WHERE EXISTS (SELECT 1 FROM council_term t WHERE t.person_id = p.id AND t.is_ongoing))
UNION ALL SELECT '現職の生年の幅は、どれも月の1日から月の末日まで・birth_text あり・どの届出の年齢とも食い違わない（12/20 B22 で P0006 が日まで）', '12|0',
  (SELECT count(DISTINCT p.id) || '|' || count(*) FILTER (WHERE
            date_part('day', p.birth_earliest) <> 1 OR (p.birth_latest <> (date_trunc('month', p.birth_latest) + interval '1 month - 1 day')::date AND NOT (p.id IN ('P0003', 'P0026', 'P0027', 'P0029') AND to_char(p.birth_latest, 'MM-DD') = '12-15'))   -- 12/28 B40：政党の名簿の年齢から 12 月 15 日まで
            OR p.birth_text IS NULL
            OR c.age NOT BETWEEN date_part('year', age(e.vote_date, p.birth_latest)) AND date_part('year', age(e.vote_date, p.birth_earliest)))
     FROM person p JOIN candidacy c ON c.person_id = p.id JOIN election e ON e.id = c.election_id
    WHERE p.birth_earliest < p.birth_latest AND c.age IS NOT NULL
      AND EXISTS (SELECT 1 FROM council_term t WHERE t.person_id = p.id AND t.is_ongoing))
UNION ALL SELECT '推定の生年（年齢から数えた幅）：人数・選挙の記録の年齢の根拠が無い・note に「推定」が無い・日まで（12/20 B22 で P0006 が確定。12/28 B40 で P0029〈月まで公表・日の幅は政党の一覧の年齢から〉が入った）', '11|1|0|0',
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'person' AND f.target_id = p.id
                                              AND f.target_column = 'birth' AND f.source_id = 'S000026' AND f.role = '根拠')) || '|' ||
          count(*) FILTER (WHERE p.note NOT LIKE '%生まれの幅は推定%') || '|' ||
          count(*) FILTER (WHERE p.birth_earliest = p.birth_latest)
     FROM person p WHERE p.birth_estimated)
UNION ALL SELECT '日まで出す人の出典：本人か公的機関の出典（根拠・補足）が月日を書いている（無い人の ID。P0016・P0020 と、12/28 B41 の予定者 P0103・P0104・P0106 は政党のページ。選挙の候補者一覧の年齢の文の日付は数えない。12/20 B22 で P0006〈本人のブログ〉）', '21|P0016,P0020,P0103,P0104,P0106',
  (SELECT count(*) || '|' || coalesce(string_agg(p.id, ',' ORDER BY p.id) FILTER (WHERE NOT EXISTS (
            SELECT 1 FROM fact_source f JOIN source s ON s.id = f.source_id
             WHERE f.target_table = 'person' AND f.target_id = p.id AND f.target_column = 'birth' AND f.role IN ('根拠', '補足')
               AND s.author_type IN ('本人', '公的機関') AND (f.note ~ '[0-9０-９]+月 ?[0-9０-９]+日' OR f.note LIKE '%生年月日%') AND f.note NOT LIKE '%候補者一覧の年齢%')), '')
     FROM person p WHERE p.birth_earliest = p.birth_latest);

-- =====================================================================
-- 2-10. B3（X の 12/10 朝の取得：P0001 2023-06〜2024-01・P0002 2026-04〜12。data/staging/B3・fixes_B3_20261210.csv）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'X（MA0091 上田かずき）の取得範囲が切れ目なく並ぶ（今の任期の始めから 2026-04-16 は 12/11 B4 で取り切った）', '2023-05-01〜2026-04-16:取り切った / 2026-04-16〜2026-12-10:取り切った / 2026-12-10〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-22:取り切った / 2026-12-22〜2026-12-22:取り切った / 2026-12-22〜2026-12-23:取り切った / 2026-12-23〜2026-12-23:取り切った / 2026-12-23〜2026-12-24:取り切った / 2026-12-24〜2026-12-24:取り切った / 2026-12-24〜2026-12-25:取り切った / 2026-12-25〜2026-12-25:取り切った / 2026-12-25〜2026-12-26:取り切った / 2026-12-26〜2026-12-27:取り切った / 2026-12-27〜2026-12-27:取り切った / 2026-12-27〜2026-12-28:取り切った / 2026-12-28〜2026-12-28:取り切った / 2026-12-28〜2026-12-29:取り切った / 2026-12-29〜2026-12-29:取り切った / 2026-12-29〜2026-12-30:取り切った / 2026-12-30〜2026-12-30:取り切った / 2026-12-30〜2026-12-31:取り切った / 2026-12-31〜2026-12-31:取り切った / 2026-12-31〜2027-01-01:取り切った / 2027-01-01〜2027-01-01:取り切った / 2027-01-01〜2027-01-02:取り切った / 2027-01-02〜2027-01-02:取り切った',
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness, ' / ' ORDER BY from_date, to_date) FROM media_collection WHERE media_account_id = 'MA0091')
UNION ALL SELECT 'X（MA0091）の月ごとの数：月の数・はじめ・おわり・「全部」の合計・一部だけの月・どの月も 7 種類（12/11 B4 で 2023-05〜2026-04 を足した。2026-04 は月全体に）', '44|2023-05|2026-12|1578||0',
  (SELECT count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
          COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
          (SELECT count(*) FROM (SELECT month FROM media_monthly WHERE media_account_id = 'MA0091' GROUP BY month HAVING count(*) <> 7) x)
     FROM media_monthly WHERE media_account_id = 'MA0091')
UNION ALL SELECT 'B3：X の投稿の報告（P0001 206・P0002 96。P0002 は 12/11 B4 の 403 を含めて数える）は、どれも出典が検索結果・本文（priv.report_body）あり', 'P0001:208,P0002:499|0',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.via <> '検索結果' OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id JOIN priv.source_local l ON l.source_id = s.id
      WHERE (r.media_account_id = 'MA0002' AND l.local_path ~ 'x_(20231110-20240109|20230911-20231110|20230818-20231017|20230619-20230818|20230501-20230620|20230601-20230615)_')
         OR (r.media_account_id = 'MA0091' AND r.id < 'AR011870')   -- 12/21 B23 の新しいポストの報告（出典は一覧）は 2-49 で見る
      GROUP BY r.person_id) x)
UNION ALL SELECT 'B3：X の未取得の未確認事項（P0002 の OI0214 は 12/11 B4 で解決。未解決は 0。MA0091 は使用中）', '0|使用中',
  (SELECT count(*) || '|' || (SELECT state FROM media_account WHERE id = 'MA0091') FROM open_item
    WHERE person_id = 'P0002' AND status = '未解決' AND target_table = 'media_collection' AND question LIKE 'X（@ueda_politics）%');

-- =====================================================================
-- 2-11. 「未確認」を出典つきで埋めた（12/10 統合 I。data/staging/I0〜I4・fixes_I_20261210.csv）の確かめ
--   埋めてよいのは本人・選挙公報・選管・区議会の公開資料・所属政党の公式の議員紹介だけ（第三者は確かめだけ）。推測で埋めない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '現職の経歴で時期が何も分からない行（前 218 → 後。「時期の記載なし」の文だけの行も数える）', '148',
  (SELECT count(*)::text FROM career c WHERE person_id IN (SELECT person_id FROM v_person_overview WHERE is_incumbent)
     AND coalesce(c.start_earliest::text, c.start_latest::text, nullif(c.start_text, '時期の記載なし'), c.end_earliest::text, c.end_latest::text, c.end_text) IS NULL)
UNION ALL SELECT '委員会の在籍の始め・終わりが「未確認」のまま（前 156・156 → 後。残りは行そのものが疑わしい 3 行）', '3|3|CMM0212,CMM0213,CMM0289',
  (SELECT count(*) FILTER (WHERE start_text LIKE '%未確認%') || '|' || count(*) FILTER (WHERE end_text LIKE '%未確認%') || '|' ||
          string_agg(id, ',' ORDER BY id) FILTER (WHERE concat(start_text, end_text) LIKE '%未確認%') FROM committee_member)
UNION ALL SELECT 'I で足した出典のつなぎ（SL003319〜SL003697）：数・出典が第三者か報道・根拠なのに出典が選挙ドットコム', '375|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.author_type IN ('第三者', '報道')) || '|' ||
          count(*) FILTER (WHERE f.role = '根拠' AND s.url LIKE '%go2senkyo%')
     FROM fact_source f JOIN source s ON s.id = f.source_id WHERE f.id BETWEEN 'SL003319' AND 'SL003697')
UNION ALL SELECT '経歴の時期の文にほかの資料の名を書いた行は fact_source がある（無いのは、行の出典＝本人の公式サイトのプロフィールと同じページの 3 行）', 'CR0012,CR0015,CR0017',
  (SELECT coalesce(string_agg(c.id, ',' ORDER BY c.id), '') FROM career c
    WHERE concat(c.start_text, c.end_text) ~ '（[^）]*(本人の公式|本人のブログ|本人のページ|会議録|選挙公報|クリニック|政党|自民党|公明党)'
      AND NOT EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'career' AND f.target_id = c.id))
UNION ALL SELECT '公報の「元」「退社」から終わりの上限だけ書いた経歴（埋めたとは数えない）', '10',
  (SELECT count(*)::text FROM career WHERE person_id IN (SELECT person_id FROM v_person_overview WHERE is_incumbent) AND end_text ~ '選挙公報の時点で(元職|退社)')
UNION ALL SELECT 'CR0172（推測が入るので当てなかった）は時期が空のまま・根拠のつなぎも無い', '0|0',
  (SELECT count(*) FILTER (WHERE coalesce(start_text, end_text, start_earliest::text) IS NOT NULL) || '|' ||
          (SELECT count(*) FROM fact_source WHERE target_table = 'career' AND target_id = 'CR0172' AND role = '根拠')
     FROM career WHERE id = 'CR0172')
UNION ALL SELECT 'わたなべ恵子（P0020）の国民民主党（AF0130）は今も所属・根拠は党の議員のページ', 'true|1',
  (SELECT a.is_ongoing || '|' || (SELECT count(*) FROM fact_source f JOIN source s ON s.id = f.source_id
                                   WHERE f.target_table = 'affiliation' AND f.target_id = 'AF0130' AND f.role = '根拠' AND s.author_type = '政党')
     FROM affiliation a WHERE a.id = 'AF0130')
UNION ALL SELECT 'v_activity_count の year に NULL が無い（活動はどれも始めの日の下限か上限がある。12/10 開催日の無い告知 AC002143・AC002148 で年が空になりサイトのビルドが落ちた）', '0|0',
  (SELECT (SELECT count(*) FROM v_activity_count WHERE year IS NULL) || '|' ||
          (SELECT count(*) FROM activity WHERE start_earliest IS NULL AND start_latest IS NULL));

-- =====================================================================
-- 2-12. 令和8年第二回定例会の本会議の会議録（12/11 統合 J。data/staging/J・fixes_J_20261211.csv）の確かめ
--   2026-12-11 に区議会の会議録の一覧に載った 4 日分（2026-06-18・19・22・30）を取った。収集 D・A2 と同じやり方で出欠と議決の日を作った
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '「全会一致（出席未確認）」の行（前 1,242 ＝ 46 件×27人 → 後。残りは会議録が未公開の令和8年第三回・第四回定例会 SS0022・SS0023 の 13 件×27人）', '351|13|SS0022,SS0023',
  (SELECT count(*) || '|' || count(DISTINCT v.decision_id) || '|' || string_agg(DISTINCT b.session_id, ',')
     FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id
    WHERE v.derived_from = '全会一致（出席未確認）')
UNION ALL SELECT '埋めた 40 件×27人：全会一致＋出席確認で賛成（令和8年第二回定例会の全会一致の議決）', '1080|40',
  (SELECT count(*) || '|' || count(DISTINCT v.decision_id)
     FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id
    WHERE b.session_id = 'SS0021' AND d.is_unanimous AND v.choice = '賛成' AND v.derived_from LIKE '全会一致%')
UNION ALL SELECT '令和8年第二回定例会：本会議 4 日・出欠 108 行（27人×4日、欠席 0）・議決 42 件すべてに会議と日（会期の中・会議の日と同じ）', '4|108|0|42|0',
  (SELECT (SELECT count(*) FROM meeting WHERE session_id = 'SS0021' AND body_kind = '本会議') || '|' ||
          (SELECT count(*) FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE m.session_id = 'SS0021' AND m.body_kind = '本会議') || '|' ||
          (SELECT count(*) FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE m.session_id = 'SS0021' AND m.body_kind = '本会議' AND a.status <> '出席') || '|' ||
          (SELECT count(*) FROM decision d JOIN bill b ON b.id = d.bill_id JOIN meeting m ON m.id = d.meeting_id
            WHERE b.session_id = 'SS0021' AND m.session_id = 'SS0021' AND d.decided_earliest = m.held_on AND d.decided_latest = m.held_on) || '|' ||
          (SELECT count(*) FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0021' AND d.meeting_id IS NULL))
UNION ALL SELECT 'J の議決の日の根拠（fact_source。議長の採決の言葉）と、請願 D000785 の採決の記述（起立少数）', '42|1|false',
  (SELECT (SELECT count(*) FROM fact_source f JOIN decision d ON d.id = f.target_id JOIN bill b ON b.id = d.bill_id
            WHERE f.target_table = 'decision' AND f.target_column = 'meeting_id' AND b.session_id = 'SS0021' AND f.note LIKE '議長の採決の言葉「%') || '|' ||
          (SELECT count(*) FROM fact_source WHERE target_table = 'decision' AND target_id = 'D000785' AND target_column = 'is_unanimous') || '|' ||
          (SELECT is_unanimous::text FROM decision WHERE id = 'D000785'))
UNION ALL SELECT '未確認事項：OI0055（請願の全会一致）は解決、OI0134（本会議の出欠）は未解決のまま', '解決|未解決',
  (SELECT (SELECT status FROM open_item WHERE id = 'OI0055') || '|' || (SELECT status FROM open_item WHERE id = 'OI0134'))
-- 12/11 J2：本人の Web・SNS の数（YouTube の登録者数・動画の数、本人のサイト・ブログの投稿数だけ。X・Instagram・Facebook は取らない）
UNION ALL SELECT '現職の Web・SNS で数が未確認（LINE を除く。前 122 → 後。12/16 RB で note 3〈MA0059・MA0090・MA0138〉と選挙ドットコム MA0040 の数を入れた。MA0138 は新しい行）・うち YouTube', '90|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE m.platform = 'youtube') FROM media_account m
    WHERE m.person_id IN (SELECT person_id FROM v_person_overview WHERE is_incumbent) AND m.platform <> 'line'
      AND NOT EXISTS (SELECT 1 FROM media_snapshot s WHERE s.media_account_id = m.id AND (s.followers IS NOT NULL OR s.posts_count IS NOT NULL)))
UNION ALL SELECT 'J2 の数の記録 30（YouTube 10・本人のサイト 6・ブログ 14）：X・Instagram・Facebook は 0・出典が本人か政党の一次・数を見た日',
  '30|10|6|14|0|0|2026-12-09,2026-12-11',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE m.platform = 'youtube') || '|' || count(*) FILTER (WHERE m.platform = 'web') || '|' ||
          count(*) FILTER (WHERE m.platform = 'blog') || '|' || count(*) FILTER (WHERE m.platform IN ('x', 'instagram', 'facebook')) || '|' ||
          count(*) FILTER (WHERE src.author_type NOT IN ('本人', '政党') OR src.primary_kind <> '一次') || '|' ||
          string_agg(DISTINCT s.as_of::text, ',')
     FROM media_snapshot s JOIN media_account m ON m.id = s.media_account_id JOIN source src ON src.id = s.source_id
    WHERE s.id BETWEEN 'MS000008' AND 'MS000037');

-- =====================================================================
-- 2-13. 議事進行に関する機械的な発言を speech.kind「議事進行」に分けた（12/11 データ作業 L。
--   data/staging/M9/make_giji_fixes.py・fixes_GIJI_20261211.csv。基準は MERGE_REPORT §24）
--   件数の「委員会での質疑」は、一般質問・代表質問・議事進行を除いたもの
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '質疑の種類ごとの件数（議事進行 488 を分けた後。データで変わる）', 'その他 1|一般質問 241|代表質問 11|意見 86|討論 8|議事進行 498|質疑 2928',
  (SELECT string_agg(kind || ' ' || n, '|' ORDER BY kind) FROM (SELECT kind, count(*) n FROM speech GROUP BY kind) x)
UNION ALL SELECT '議事進行の件数（全体・現職・本会議の分・注記が「委員会での議事進行の発言（」で始まらない）', '498|498|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.person_id IN (SELECT person_id FROM v_person_overview WHERE is_incumbent)) || '|' ||
          count(*) FILTER (WHERE m.body_kind = '本会議') || '|' || count(*) FILTER (WHERE s.note IS NULL OR s.note NOT LIKE '委員会での議事進行の発言（%')
     FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.kind = '議事進行')
UNION ALL SELECT '現職の委員会での質疑の件数（一般質問・代表質問以外 3,384 → 議事進行を除いて。データで変わる）', '3447|2949',
  (SELECT count(*) FILTER (WHERE kind NOT IN ('一般質問', '代表質問')) || '|' || count(*) FILTER (WHERE kind NOT IN ('一般質問', '代表質問', '議事進行'))
     FROM speech WHERE person_id IN (SELECT person_id FROM v_person_overview WHERE is_incumbent))
UNION ALL SELECT '人ごと：P0001 高橋元気（190 → 質疑 182・意見 4・その他 1）・P0013 いその忠・P0026 海老原たかさと・P0027 塚田ひでのぶ（委員会での質疑｜議事進行）',
  'P0001 189|3,P0013 14|160,P0026 42|217,P0027 51|47',
  (SELECT string_agg(person_id || ' ' || nq || '|' || ng, ',' ORDER BY person_id)
     FROM (SELECT person_id, count(*) FILTER (WHERE kind NOT IN ('一般質問', '代表質問', '議事進行')) nq, count(*) FILTER (WHERE kind = '議事進行') ng
             FROM speech WHERE person_id IN ('P0001', 'P0013', 'P0026', 'P0027') GROUP BY person_id) x)
UNION ALL SELECT '前に議事進行と注記していた修正案の提出者への質問（SP002829）は質疑・残りの「その他」は懲罰特別委員会の弁明（SP000058）だけ', '質疑|SP000058',
  (SELECT (SELECT kind FROM speech WHERE id = 'SP002829') || '|' || (SELECT string_agg(id, ',') FROM speech WHERE kind = 'その他'));

-- =====================================================================
-- 2-15. B4（X の 12/11 の取得：P0002 2023-05〜2026-04-16・P0003 今の任期・P0004 2026-02-20〜。data/staging/B4・fixes_B4_20261211.csv。
--   MERGE_REPORT §26）の確かめ。判定の理由が決まった文であることは 2-14 が全部の行で見る
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B4：X（MA0055 かみや俊宏）の取得範囲', '2023-05-01〜2026-12-11:取り切った / 2026-12-11〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-22:取り切った / 2026-12-22〜2026-12-22:取り切った / 2026-12-22〜2026-12-23:取り切った / 2026-12-23〜2026-12-23:取り切った / 2026-12-23〜2026-12-24:取り切った / 2026-12-24〜2026-12-24:取り切った / 2026-12-24〜2026-12-25:取り切った / 2026-12-25〜2026-12-25:取り切った / 2026-12-25〜2026-12-26:取り切った / 2026-12-26〜2026-12-27:取り切った / 2026-12-27〜2026-12-27:取り切った / 2026-12-27〜2026-12-28:取り切った / 2026-12-28〜2026-12-28:取り切った / 2026-12-28〜2026-12-29:取り切った / 2026-12-29〜2026-12-29:取り切った / 2026-12-29〜2026-12-30:取り切った / 2026-12-30〜2026-12-30:取り切った / 2026-12-30〜2026-12-31:取り切った / 2026-12-31〜2026-12-31:取り切った / 2026-12-31〜2027-01-01:取り切った / 2027-01-01〜2027-01-02:取り切った / 2027-01-02〜2027-01-02:取り切った',
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness, ' / ' ORDER BY from_date, to_date) FROM media_collection WHERE media_account_id = 'MA0055')
UNION ALL SELECT 'B4：X（MA0027 山本りえ）の取得範囲（2026-02-20 より前は B4 では検索で表示されなかった。12/15 B5 で取り切った）', '2023-05-01〜2026-02-20:取り切った / 2026-02-20〜2026-12-11:取り切った / 2026-12-11〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-21:取り切った / 2026-12-21〜2026-12-22:取り切った / 2026-12-22〜2026-12-22:取り切った / 2026-12-22〜2026-12-23:取り切った / 2026-12-23〜2026-12-23:取り切った / 2026-12-23〜2026-12-24:取り切った / 2026-12-24〜2026-12-24:取り切った / 2026-12-24〜2026-12-25:取り切った / 2026-12-25〜2026-12-25:取り切った / 2026-12-25〜2026-12-26:取り切った / 2026-12-26〜2026-12-27:取り切った / 2026-12-27〜2026-12-27:取り切った / 2026-12-27〜2026-12-28:取り切った / 2026-12-28〜2026-12-28:取り切った / 2026-12-28〜2026-12-29:取り切った / 2026-12-29〜2026-12-29:取り切った / 2026-12-29〜2026-12-30:取り切った / 2026-12-30〜2026-12-30:取り切った / 2026-12-30〜2026-12-31:取り切った / 2026-12-31〜2026-12-31:取り切った / 2026-12-31〜2027-01-01:取り切った / 2027-01-01〜2027-01-01:取り切った / 2027-01-01〜2027-01-02:取り切った / 2027-01-02〜2027-01-02:取り切った',
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness, ' / ' ORDER BY from_date, to_date) FROM media_collection WHERE media_account_id = 'MA0027')
UNION ALL SELECT 'B4：X の月ごとの数（MA0055・MA0027）：月の数・はじめ・おわり・「全部」の合計・一部だけの月・どの月も 7 種類（MA0027 は 12/15 B5 で 2023-05〜2026-02 を足した。2026-02 は月全体に）',
  'MA0027:45|2023-05|2027-01|892|2027-01|0 / MA0055:45|2023-05|2027-01|2845|2027-01|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
            COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
            (SELECT count(*) FROM (SELECT month FROM media_monthly m2 WHERE m2.media_account_id = m.media_account_id GROUP BY month HAVING count(*) <> 7) y) AS v
       FROM media_monthly m WHERE media_account_id IN ('MA0055', 'MA0027') GROUP BY media_account_id) x)
UNION ALL SELECT 'B4：X の投稿の報告（P0002 403・P0003 1,540・P0004 63。P0004 は 12/15 B5 の 125 を含む）は、どれも出典が検索結果・本文（priv.report_body）あり', 'P0002:415,P0003:1540,P0004:188|0',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.via <> '検索結果' OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE (r.media_account_id IN ('MA0055', 'MA0027') AND r.id < 'AR011870') OR (r.media_account_id = 'MA0091' AND r.posted_on < '2026-04-16')   -- 12/21 B23 の報告は 2-49
      GROUP BY r.person_id) x)
UNION ALL SELECT 'B4：新しい活動 1,370（AC002213〜AC003582）の判定（人ごと・判定ごと）',
  'P0002:保留 112,参考（公務） 4,参考（本業） 7,数えない 38,数える 59 / P0003:保留 380,参考（公務） 4,数えない 16,数える 711 / P0004:保留 22,数える 17',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0002' AND activity_id BETWEEN 'AC002213' AND 'AC003582' GROUP BY 1, 2) j
     GROUP BY j.person_id) x)
UNION ALL SELECT 'B4：未確認事項（OI0214 は解決・P0004 の X の 2026-02-20 より前〈OI0215。調査したが該当なし〉は 12/15 B5 で解決・OI0167 から X を外した）', '解決|2026-12-11 / 解決|2026-12-12|調査したが該当なし / 0',
  (SELECT (SELECT status || '|' || resolved_on FROM open_item WHERE id = 'OI0214') || ' / ' ||
          (SELECT status || '|' || resolved_on || '|' || reason FROM open_item WHERE id = 'OI0215' AND question LIKE 'X（@yamarie0324）%') || ' / ' ||
          (SELECT count(*) FROM open_item WHERE id = 'OI0167' AND question ~ '(^|・)X')::text)
UNION ALL SELECT 'B4：X のアカウント（MA0055・MA0027）は使用中・読んだ範囲を note に', 'MA0027:使用中:1,MA0055:使用中:1',
  (SELECT string_agg(id || ':' || state || ':' || (note LIKE '%の投稿を読んだ%')::int, ',' ORDER BY id) FROM media_account WHERE id IN ('MA0055', 'MA0027'))
UNION ALL SELECT 'B4：既にある活動の直し（AC002158 の開いた日・AC001502 を数えるに）', '2026-03-07|2026-03-07|数える',
  (SELECT a.start_earliest || '|' || a.end_latest || '|' || (SELECT verdict FROM activity_judgment WHERE rubric_version_id = 'RV0002' AND activity_id = 'AC001502' AND person_id = 'P0002')
     FROM activity a WHERE a.id = 'AC002158');

-- =====================================================================
-- 2-16. B5（X の 12/12〜14 の取得：P0004 2023-05〜2026-02-20・P0005／P0006／P0008〜P0017 の今の任期・P0019 2025-11-12〜の一部。
--   data/staging/B5・fixes_B5_20261215.csv。MERGE_REPORT §31）の確かめ。判定の理由が決まった文であることは 2-14 が全部の行で見る
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B5：X の取得範囲（13 人。P0009 は 2024-05-04 より前を画面で確かめた。P0019 は 2025-11-12 より前が未取得・それより後は一部だったが、12/15 B6 でプロフィールを遡って 2023-05-01〜を取り切った）',
  'MA0015:2023-05-01〜2026-12-12:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0020:2023-05-01〜2026-12-12:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0031:2023-05-01〜2026-12-14:取り切った:検索,2026-12-13〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0038:2023-05-01〜2026-12-14:取り切った:検索,2026-12-14〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0043:2023-05-01〜2026-12-13:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0049:2023-05-01〜2026-12-14:取り切った:検索,2026-12-14〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0052:2023-05-01〜2025-11-12:取り切った:画面を読む,2025-11-12〜2026-12-15:取り切った:検索,2026-12-14〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0064:2023-05-01〜2026-12-12:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0073:2023-05-01〜2024-05-04:取り切った:画面を読む,2024-05-04〜2026-12-13:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0083:2023-05-01〜2026-12-12:取り切った:検索,2026-12-12〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0087:2023-05-01〜2026-12-14:取り切った:検索,2026-12-14〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0129:2023-05-01〜2026-12-14:取り切った:検索,2026-12-13〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API / MA0134:2023-05-01〜2026-12-14:取り切った:検索,2026-12-14〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || string_agg(from_date || '〜' || to_date || ':' || completeness || ':' || method, ',' ORDER BY from_date, to_date) AS v
       FROM media_collection WHERE media_account_id IN ('MA0083', 'MA0015', 'MA0020', 'MA0073', 'MA0064', 'MA0043', 'MA0129', 'MA0031', 'MA0134', 'MA0049', 'MA0038', 'MA0087', 'MA0052') GROUP BY media_account_id) x)
UNION ALL SELECT 'B5：X の月ごとの数（14 アカウント）：月の数・はじめ・おわり・「全部」の合計・一部だけの月・どの月も 7 種類（12/15 B6：P0019〈MA0052〉に 2023-05・2023-06・2024-01 を足し、2026-09 を 1→3）',
  'MA0015:45|2023-05|2027-01|1927|2027-01|0 / MA0020:44|2023-05|2026-12|2234||0 / MA0031:44|2023-05|2026-12|1159||0 / MA0038:40|2023-05|2027-01|157|2027-01|0 / MA0043:42|2023-05|2027-01|431|2027-01|0 / MA0049:33|2023-05|2026-12|96||0 / MA0052:6|2023-05|2026-09|15||0 / MA0064:42|2023-05|2026-12|283||0 / MA0073:33|2024-05|2027-01|1406|2027-01|0 / MA0083:45|2023-05|2027-01|3927|2027-01|0 / MA0087:34|2023-05|2026-12|221||0 / MA0129:45|2023-05|2027-01|7006|2027-01|0 / MA0134:40|2023-05|2027-01|286|2027-01|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
            COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
            (SELECT count(*) FROM (SELECT month FROM media_monthly m2 WHERE m2.media_account_id = m.media_account_id GROUP BY month HAVING count(*) <> 7) y) AS v
       FROM media_monthly m WHERE media_account_id IN ('MA0083', 'MA0015', 'MA0020', 'MA0073', 'MA0064', 'MA0043', 'MA0129', 'MA0031', 'MA0134', 'MA0049', 'MA0038', 'MA0087', 'MA0052') GROUP BY media_account_id) x)
UNION ALL SELECT 'B5：X の投稿の報告 3,967（AR004786〜AR008752）は、どれも出典が検索結果・本文（priv.report_body）あり（人ごと）',
  'P0004:125,P0005:918,P0006:446,P0008:430,P0009:103,P0010:111,P0011:124,P0012:608,P0013:691,P0014:98,P0015:16,P0016:134,P0017:156,P0019:7|0',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.via <> '検索結果' OR s.publisher <> 'X' OR r.media_account_id NOT IN ('MA0027', 'MA0083', 'MA0015', 'MA0020', 'MA0073', 'MA0064', 'MA0043', 'MA0129', 'MA0031', 'MA0134', 'MA0049', 'MA0038', 'MA0087', 'MA0052')
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR004786' AND 'AR008752'
      GROUP BY r.person_id) x)
UNION ALL SELECT 'B5：新しい活動 2,414（AC003583〜AC005996）の判定（人ごと・判定ごと）',
  'P0004:保留 53,参考（公務） 1,数えない 4,数える 30 / P0005:保留 146,参考（公務） 2,参考（本業） 32,数えない 58,数える 175 / P0006:保留 111,参考（公務） 5,数えない 8,数える 145 / P0008:保留 86,参考（公務） 5,数えない 34,数える 141 / P0009:保留 24,数えない 3,数える 37 / P0010:保留 26,数えない 4,数える 50 / P0011:保留 19,数えない 4,数える 74 / P0012:保留 175,数えない 34,数える 103 / P0013:保留 328,参考（公務） 4,数えない 5,数える 238 / P0014:保留 65,参考（公務） 1,数えない 2,数える 20 / P0015:保留 5,数えない 5 / P0016:保留 13,数えない 4,数える 6 / P0017:保留 69,参考（本業） 1,数えない 8,数える 50 / P0019:保留 1',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0002' AND activity_id BETWEEN 'AC003583' AND 'AC005996' GROUP BY 1, 2) j
     GROUP BY j.person_id) x)
UNION ALL SELECT 'B5：未確認事項（OI0215・OI0162・OI0148・OI0197 は解決。OI0216〈P0019 の X の読めていない範囲〉は 12/15 B6 で解決。OI0161・OI0172 の問いから X を外した）',
  'OI0148:解決:2026-12-13,OI0162:解決:2026-12-14,OI0197:解決:2026-12-14,OI0215:解決:2026-12-12,OI0216:解決:2026-12-15 / 0',
  (SELECT string_agg(id || ':' || status || ':' || CASE WHEN status = '解決' THEN resolved_on::text ELSE person_id || ':' || target_table END, ',' ORDER BY id)
     FROM open_item WHERE id IN ('OI0148', 'OI0162', 'OI0197', 'OI0215', 'OI0216')) || ' / ' ||
  (SELECT count(*) FROM open_item WHERE id IN ('OI0161', 'OI0172') AND question ~ '(^|・)X')::text
UNION ALL SELECT 'B5：X のアカウント（14）は使用中・読んだ範囲を note に。T_ISONO（MA0032）は休止',
  '使用中:14:14 / 休止',
  (SELECT string_agg(DISTINCT state, ',') || ':' || count(*) || ':' || count(*) FILTER (WHERE note LIKE '%の投稿を読んだ%') FROM media_account WHERE id IN ('MA0027', 'MA0083', 'MA0015', 'MA0020', 'MA0073', 'MA0064', 'MA0043', 'MA0129', 'MA0031', 'MA0134', 'MA0049', 'MA0038', 'MA0087', 'MA0052')) || ' / ' ||
  (SELECT state FROM media_account WHERE id = 'MA0032')
UNION ALL SELECT 'B5：P0007 高橋まきこの X は登録だけ（state は不明・取得範囲と報告は無い。12/18 B16 で X を読み、state を使用中に・取得範囲 2・報告 393）', 'MA0137:x:makikotchuo:使用中:2:402',
  (SELECT id || ':' || platform || ':' || handle || ':' || state || ':' ||
          (SELECT count(*) FROM media_collection WHERE media_account_id = ma.id) || ':' || (SELECT count(*) FROM activity_report WHERE media_account_id = ma.id)
     FROM media_account ma WHERE person_id = 'P0007' AND platform = 'x')
UNION ALL SELECT 'B5：既にある活動の直し（AC001483 都議選 2025 の応援を数えるに・終わりの日 2025-06-21）', '数える||2025-06-21|2025-06-21',
  (SELECT j.verdict || '|' || COALESCE(j.reason, '') || '|' || a.end_earliest || '|' || a.end_latest
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.person_id = 'P0005' AND j.rubric_version_id = 'RV0002' WHERE a.id = 'AC001483');

-- =====================================================================
-- 2-14. 数え方の本文と判定の理由をフォーマルな文に（12/11 データの文の直し作業 M。運営者 12/11 17:44。
--   data/staging/M10/make_rubric_fixes.py・fixes_RUBRIC_20261211.csv。MERGE_REPORT §25）
--   メモ口調の目印は db/public_text.py の MEMO_MARKERS と同じ（SQLite の側は checks_sqlite.py が見る）
-- =====================================================================
CREATE TEMP TABLE memo_rx (rx text) ON COMMIT DROP;
INSERT INTO memo_rx VALUES ('(status|verdict|kind|report_type) ?=|self_framing|event_key|date_precision|date_wording'
  || '|v0(\.[0-9])?-draft|(^|[^A-Za-z])R[VB][0-9]{4}([^0-9]|$)|数え方 ?[0-9０-９]|手引き'
  || '|迷い ?[:：]|読み替えた|参考の別集計|決まりが(無い|ない)|決められない|未確定|試作|サンプル'
  || '|(入れない|入れる|入れず|入れた)([。）)、]|$)|件数に入れ');
INSERT INTO chk (name, expected, actual)
SELECT '数え方の本文（rubric_version.body）と判定の理由（activity_judgment.reason）にメモ口調の目印（status=・版の記号・数え方の番号・迷い:・入れない。など）が無い', '0|0',
  (SELECT (SELECT count(*) FROM rubric_version WHERE body ~ (SELECT rx FROM memo_rx)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE reason ~ (SELECT rx FROM memo_rx)))
UNION ALL SELECT '判定の理由は、どれも判定に合った決まった文を含み「。」で終わる・かぎかっこが無い・数える以外は理由が空でない', '0|0|0',
  (SELECT count(*) FILTER (WHERE reason IS NOT NULL AND (reason !~ '。$' OR NOT CASE verdict
              WHEN '数える' THEN reason ~ '件数に含めています。'
              WHEN '参考（公務）' THEN reason ~ '^議会の公務のため、件数に含めず、参考として別に集計しています。'
              WHEN '参考（本業）' THEN reason ~ '^本業の活動のため、件数に含めず、参考として別に集計しています。'
              WHEN '数えない' THEN reason ~ '件数に含めていません。'
              WHEN '保留' THEN reason ~ '保留としています。' END)) || '|' ||
          count(*) FILTER (WHERE reason ~ '[「」『』]') || '|' ||
          count(*) FILTER (WHERE verdict <> '数える' AND reason IS NULL)
     FROM activity_judgment)
UNION ALL SELECT '内部の版の名前（v0.1-draft・v0.2・文の中の RV0002）が版の名前の列・未確認事項・数え方の本文・判定の理由に無い（12/11 夕）', '0|0|0',
  (SELECT (SELECT count(*) FROM rubric_version WHERE version ~ 'v0|draft|R[VB][0-9]{4}' OR body ~ 'v0\.[0-9]|v0-draft|R[VB][0-9]{4}') || '|' ||
          (SELECT count(*) FROM open_item WHERE concat_ws(' ', question, reason, how_to_resolve) ~ 'v0\.[0-9]|v0-draft|R[VB][0-9]{4}') || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE reason ~ 'v0\.[0-9]|v0-draft|R[VB][0-9]{4}'))
UNION ALL SELECT '任期前の扱い（RV0002 の判定）：2023-05-01 より前の活動のうち、その日に在任していない人の行は、どれも保留で理由が「議員としての任期が始まる前」（P0029・P0030 の 10。前の任期の在任中の行はふつうに判定）', '10|10',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j.verdict = '保留' AND j.reason LIKE '議員としての任期が始まる前の活動で%')
     FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0002' AND COALESCE(a.start_latest, a.start_earliest) < '2023-05-01'
      AND NOT EXISTS (SELECT 1 FROM v_term_bounds b WHERE b.person_id = j.person_id
                        AND COALESCE(a.start_latest, a.start_earliest) >= b.s_poss AND COALESCE(a.start_earliest, a.start_latest) < b.e_poss))
UNION ALL SELECT '数え方の本文：10 とも見出しで始まる（12/15 RV4 で第2版、12/16 R49 で第3版、12/18 B12 で第4版、12/18 B13 で第5版、12/18 B17 で第6版、12/24 B33 で第7版、12/28 B39 で第8版を足した）・今の版（暫定版 第8版 RV0010）に保留の説明と比較の注意がある', '10|1',
  (SELECT count(*) FILTER (WHERE body LIKE '# %') || '|' ||
          count(*) FILTER (WHERE id = 'RV0010' AND body LIKE '%## 保留とするもの%' AND body LIKE '%議員どうしの比較には適しません%')
     FROM rubric_version);

-- =====================================================================
-- 2-16. 公約の分野・テーマのタグ（12/11。一覧 pub.pledge_tag・design/08、data/staging/TAG・fixes_TAG_20261211.csv。MERGE_REPORT §28）
--   field・theme は運営者が付けた分類。category_major・category は文書の見出し（原文）のまま
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'タグの一覧（分野 17・テーマ 97。テーマはどれも分野の行に属する・定義が空でない）', '分野:17,テーマ:97|0',
  (SELECT string_agg(kind || ':' || n, ',' ORDER BY kind DESC) FROM (SELECT kind, count(*) AS n FROM pledge_tag GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM pledge_tag t WHERE (t.kind = 'テーマ' AND NOT EXISTS (SELECT 1 FROM pledge_tag f WHERE f.name = t.field AND f.kind = '分野'))
                                         OR t.definition !~ '\S')
UNION ALL SELECT '公約の項目の field・theme の語は、どれも一覧の分野・テーマ（区切りは ;、重なりなし）', '0|0|0',
  (SELECT (SELECT count(*) FROM pledge_item i, regexp_split_to_table(i.field, ';') w
            WHERE NOT EXISTS (SELECT 1 FROM pledge_tag t WHERE t.name = w AND t.kind = '分野')) || '|' ||
          (SELECT count(*) FROM pledge_item i, regexp_split_to_table(i.theme, ';') w
            WHERE NOT EXISTS (SELECT 1 FROM pledge_tag t WHERE t.name = w AND t.kind = 'テーマ')) || '|' ||
          (SELECT count(*) FROM pledge_item i WHERE i.field ~ '(^|;)([^;]+);(.*;)?\2(;|$)' OR i.theme ~ '(^|;)([^;]+);(.*;)?\2(;|$)'))
UNION ALL SELECT '付けたテーマの属する分野は、どれもその項目の field にある', '0',
  (SELECT count(*)::text FROM pledge_item i, regexp_split_to_table(i.theme, ';') w JOIN pledge_tag t ON t.name = w
    WHERE NOT (t.field = ANY (string_to_array(i.field, ';'))))
UNION ALL SELECT '公約の項目（前文を除く 454）のうち分野のあるもの・付けなかったもの（文だけでは分野が決まらない 4）・前文の行にタグが無い', '474|4|0',
  (SELECT count(*) FILTER (WHERE kind = '公約' AND field IS NOT NULL) || '|' || count(*) FILTER (WHERE kind = '公約' AND field IS NULL) || '|' ||
          count(*) FILTER (WHERE kind <> '公約' AND (field IS NOT NULL OR theme IS NOT NULL)) FROM pledge_item WHERE candidacy_id IN (SELECT id FROM council_candidacy))
UNION ALL SELECT '分野「子育て」の公約の項目がある議員の数（P0001 以外も当たる）・P0005 小坂和輝の 2019・2023 の 24 項目すべてに分野', '27|24',
  (SELECT (SELECT count(DISTINCT c.person_id) FROM pledge_item i JOIN council_candidacy c ON c.id = i.candidacy_id WHERE '子育て' = ANY (string_to_array(i.field, ';'))) || '|' ||
          (SELECT count(*) FROM pledge_item i JOIN candidacy c ON c.id = i.candidacy_id WHERE c.person_id = 'P0005' AND i.field IS NOT NULL))
UNION ALL SELECT 'P0001 の 2023 のマニフェストの見出し（category_major・category）は原文のまま（福祉保健費／子育て 8・教育費／教育 10）', '8|10',
  (SELECT count(*) FILTER (WHERE category_major = '福祉保健費' AND category = '子育て') || '|' || count(*) FILTER (WHERE category_major = '教育費' AND category = '教育')
     FROM pledge_item WHERE candidacy_id = 'C2023-0009')
UNION ALL SELECT '公約にテーマのタグを付ける未確認事項（OI0021）は解決', '解決|2026-12-11',
  (SELECT status || '|' || resolved_on FROM open_item WHERE id = 'OI0021');

-- =====================================================================
-- 2-17. 区の基本情報の統計の値（12/11。pub.stat_value、data/staging/KU。MERGE_REPORT §29）
--   出典の表に載っている値だけ（割合・合計・順位はサイトで計算する）。1 つの値に出典 1 つ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '統計の値の数（人口・暮らしの分野の統計ごと。データで変わる。12/12 暮らしを足した。12/15 KH3 で住民基本台帳の 22区・区部 2022〜2026 年の人口 115 を足した 503→618。ほかの分野は 2-21）', '中央区の人口・世帯数:8,人口の動き:247,住宅・土地統計調査:390,住民基本台帳による東京都の世帯と人口:618,国勢調査:1200,外国人人口:238,学校基本統計:90,福祉・衛生統計年報:194,都内の保育サービスの状況:276',
  (SELECT string_agg(stat_name || ':' || n, ',' ORDER BY stat_name) FROM (SELECT stat_name, count(*) AS n FROM stat_value WHERE field IN ('人口', '暮らし') GROUP BY 1) x)
UNION ALL SELECT '出典はどれも公的機関の一次資料・区議会のサイト（kugikai.city.chuo.lg.jp）の出典が無い・同じ値（統計・指標・区分・地域・範囲・年齢・時点）が 2 行無い（12/15：区のサイトの選挙結果のページ〈/kugikaikuchou/〉を区議会のサイトと数えないようホストで見る。同じ日の別の選挙〈小選挙区と比例など〉を分けるため統計を鍵に入れた）', '0|0|0',
  (SELECT (SELECT count(*) FROM stat_value v JOIN source s ON s.id = v.source_id WHERE s.author_type <> '公的機関' OR s.primary_kind <> '一次') || '|' ||
          (SELECT count(*) FROM stat_value v JOIN source s ON s.id = v.source_id WHERE s.url ~ '^https?://kugikai\.') || '|' ||
          (SELECT count(*) FROM (SELECT 1 FROM stat_value GROUP BY stat_name, measure, category, area, population_scope, age_group, coalesce(as_of, period_start), period_end
                                  HAVING count(*) > 1) x))
UNION ALL SELECT '住民基本台帳：年齢3区分の人数の和が人口と一致しない組（年齢の行がある組だけ。12/15 に足した 22区・区部の人口には年齢の行が無い）・構成比の和が 100±0.02 を外れる組・2012 年以前の「総数」の行', '0|0|0',
  (SELECT (SELECT count(*) FROM (SELECT area, population_scope, as_of FROM stat_value WHERE stat_name = '住民基本台帳による東京都の世帯と人口' AND measure = '人口'
                                  GROUP BY 1, 2, 3 HAVING count(*) FILTER (WHERE age_group <> '全年齢') > 0 AND sum(value) FILTER (WHERE age_group <> '全年齢') IS DISTINCT FROM max(value) FILTER (WHERE age_group = '全年齢')) x) || '|' ||
          (SELECT count(*) FROM (SELECT 1 FROM stat_value WHERE measure = '人口の構成比' GROUP BY area, population_scope, as_of HAVING abs(sum(value) - 100) > 0.02) x) || '|' ||
          (SELECT count(*) FROM stat_value WHERE stat_name = '住民基本台帳による東京都の世帯と人口' AND population_scope = '総数' AND as_of < '2013-01-01'))
UNION ALL SELECT '人口の動き：増減＝転入−転出（他県・都内間）・自然増減＝出生−死亡 にならない年', '0|0|0',
  (SELECT (SELECT count(*) FROM (SELECT period_start FROM stat_value WHERE stat_name = '人口の動き' GROUP BY 1
            HAVING max(value) FILTER (WHERE measure = '他県との移動増減') <> max(value) FILTER (WHERE measure = '他県からの転入数') - max(value) FILTER (WHERE measure = '他県への転出数')) x) || '|' ||
          (SELECT count(*) FROM (SELECT period_start FROM stat_value WHERE stat_name = '人口の動き' GROUP BY 1
            HAVING max(value) FILTER (WHERE measure = '都内間の移動増減') <> max(value) FILTER (WHERE measure = '都内間の転入数') - max(value) FILTER (WHERE measure = '都内間の転出数')) x) || '|' ||
          (SELECT count(*) FROM (SELECT period_start FROM stat_value WHERE stat_name = '人口の動き' GROUP BY 1
            HAVING max(value) FILTER (WHERE measure = '自然増減') <> max(value) FILTER (WHERE measure = '出生数') - max(value) FILTER (WHERE measure = '死亡数')) x))
UNION ALL SELECT '人口の動きの年（1997〜2025 の 29 年、どの年も 7 項目。都内間の転入・転出は 1997〜2006・2014〜2025 の 22 年）', '29|0|22',
  (SELECT count(DISTINCT period_start) || '|' ||
          (SELECT count(*) FROM (SELECT period_start FROM stat_value WHERE stat_name = '人口の動き' AND measure NOT IN ('都内間の転入数', '都内間の転出数')
                                  GROUP BY 1 HAVING count(*) <> 7) x) || '|' ||
          count(DISTINCT period_start) FILTER (WHERE measure = '都内間の転入数')
     FROM stat_value WHERE stat_name = '人口の動き' AND period_start BETWEEN '1997-01-01' AND '2025-01-01')
UNION ALL SELECT '中央区の人口・世帯数（令和8年12月1日現在）：京橋・日本橋・月島の和が総数と一致しない指標', '0',
  (SELECT count(*)::text FROM (SELECT measure FROM stat_value WHERE stat_name = '中央区の人口・世帯数' GROUP BY 1
     HAVING sum(value) FILTER (WHERE area <> '中央区') <> max(value) FILTER (WHERE area = '中央区')) x)
UNION ALL SELECT '値の例：中央区の人口（令和8年1月1日・総数）・日本人の人口の最少の年（1997 年 1 月 1 日）・23 区と区部の構成比（令和8年）・令和7年中の他県との移動増減',
  '191015|1997-01-01:72090|24|1382',
  (SELECT (SELECT value::text FROM stat_value WHERE stat_name = '住民基本台帳による東京都の世帯と人口' AND measure = '人口' AND area = '中央区'
            AND population_scope = '総数' AND age_group = '全年齢' AND as_of = '2026-01-01') || '|' ||
          (SELECT as_of || ':' || value FROM stat_value WHERE stat_name = '住民基本台帳による東京都の世帯と人口' AND measure = '人口' AND area = '中央区'
            AND population_scope = '日本人' AND age_group = '全年齢' ORDER BY value LIMIT 1) || '|' ||
          (SELECT count(DISTINCT area) FROM stat_value WHERE measure = '人口の構成比' AND as_of = '2026-01-01' AND population_scope = '総数') || '|' ||
          (SELECT value::text FROM stat_value WHERE measure = '他県との移動増減' AND period_start = '2025-01-01'));

-- =====================================================================
-- 2-18. 中央区の基本情報 › 暮らし（12/12。pub.stat_value の区分 category、data/staging/KU2。MERGE_REPORT §30）
--   世帯（国勢調査）・住まい（住宅・土地統計調査）・子育て（保育所・保育サービス・学童クラブ）・教育（学校基本統計）・
--   高齢（介護保険）・外国人住民。出典の表に載っている値だけ（割合・順位・不詳の数はサイトで計算する）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '暮らし：統計ごとの地域の数（23区と区部で並べる表は 24、中央区だけの表は 1〜2）', '国勢調査:24|住宅・土地統計調査:24|都内の保育サービスの状況:23|学校基本統計:1|外国人人口:1|福祉・衛生統計年報:24',
  (SELECT string_agg(stat_name || ':' || n, '|' ORDER BY ord) FROM (
     SELECT stat_name, count(DISTINCT area) AS n, array_position(ARRAY['国勢調査','住宅・土地統計調査','都内の保育サービスの状況','学校基本統計','外国人人口','福祉・衛生統計年報'], stat_name) AS ord
       FROM stat_value WHERE field = '暮らし' AND stat_name IN ('国勢調査','住宅・土地統計調査','都内の保育サービスの状況','学校基本統計','外国人人口','福祉・衛生統計年報') GROUP BY stat_name) x)
UNION ALL SELECT '国勢調査（一般世帯）：世帯人員別の和≠総数・核家族＝4類型の和／親族のみ＝核家族＋その他の親族 にならない・親族のみ＋非親族を含む＋単独＞総数 の組', '0|0',
  (SELECT (SELECT count(*) FROM (SELECT area, as_of FROM stat_value WHERE measure = '一般世帯数' AND stat_table LIKE '%2-10%' GROUP BY 1, 2
            HAVING sum(value) FILTER (WHERE category LIKE '世帯人員%') <> max(value) FILTER (WHERE category = '総数')) x) || '|' ||
          (SELECT count(*) FROM (SELECT area, as_of FROM stat_value WHERE measure = '一般世帯数' AND stat_table LIKE '%2-10%' GROUP BY 1, 2
            HAVING sum(value) FILTER (WHERE category IN ('夫婦のみの世帯', '夫婦と子供から成る世帯', '男親と子供から成る世帯', '女親と子供から成る世帯')) <> max(value) FILTER (WHERE category = '核家族世帯')
                OR max(value) FILTER (WHERE category = '核家族世帯') + max(value) FILTER (WHERE category = 'その他の親族世帯') <> max(value) FILTER (WHERE category = '親族のみの世帯')
                OR max(value) FILTER (WHERE category = '親族のみの世帯') + max(value) FILTER (WHERE category = '非親族を含む世帯') + max(value) FILTER (WHERE category = '単独世帯')
                   > max(value) FILTER (WHERE category = '総数')) x))
UNION ALL SELECT '国勢調査：5年前の常住地の内訳の和が人口を超える区・65歳以上の単独世帯が単独世帯を超える区・18歳未満の世帯員のいる世帯が 6歳未満の世帯員のいる世帯より少ない区', '0|0|0',
  (SELECT (SELECT count(*) FROM (SELECT area FROM stat_value WHERE field = '暮らし' AND stat_name = '国勢調査' AND measure = '人口' GROUP BY 1
            HAVING sum(value) FILTER (WHERE category LIKE '5年前の常住地：%') > max(value) FILTER (WHERE category = '総数')) x) || '|' ||
          (SELECT count(*) FROM (SELECT area FROM stat_value WHERE measure = '一般世帯数' AND as_of = '2020-10-01' GROUP BY 1
            HAVING max(value) FILTER (WHERE category = '65歳以上の単独世帯') > max(value) FILTER (WHERE category = '単独世帯')) x) || '|' ||
          (SELECT count(*) FROM (SELECT area FROM stat_value WHERE measure = '一般世帯数' AND as_of = '2020-10-01' GROUP BY 1
            HAVING max(value) FILTER (WHERE category = '18歳未満の世帯員のいる世帯') < max(value) FILTER (WHERE category = '6歳未満の世帯員のいる世帯')) x))
UNION ALL SELECT '住宅・土地統計調査（推定値は 10 の位で丸め）：借家＝4 種の和・共同住宅＝階数別の和・総数≧持ち家＋借家 が、区で 20 戸・区部で 100 戸より大きくずれる組', '0|0|0',
  (SELECT (SELECT count(*) FROM (SELECT area FROM stat_value WHERE measure = '住宅数' GROUP BY area, as_of
            HAVING abs(max(value) FILTER (WHERE category = '借家') - sum(value) FILTER (WHERE category IN ('公営の借家', '都市再生機構・公社の借家', '民営借家', '給与住宅')))
                   > CASE WHEN area = '区部' THEN 100 ELSE 20 END) x) || '|' ||
          (SELECT count(*) FROM (SELECT area FROM stat_value WHERE measure = '住宅数' GROUP BY area, as_of
            HAVING abs(max(value) FILTER (WHERE category = '共同住宅') - sum(value) FILTER (WHERE category LIKE '共同住宅（%')) > CASE WHEN area = '区部' THEN 100 ELSE 20 END) x) || '|' ||
          (SELECT count(*) FROM (SELECT area FROM stat_value WHERE measure = '住宅数' GROUP BY area, as_of
            HAVING max(value) FILTER (WHERE category = '総数') < max(value) FILTER (WHERE category = '持ち家') + max(value) FILTER (WHERE category = '借家')) x))
UNION ALL SELECT '保育所（施設・定員・入所児童）・学校（学校数・学級数・児童生徒数）：総数（国公私立計）＝公立＋私立 にならない組', '0|0',
  (SELECT (SELECT count(*) FROM (SELECT 1 FROM stat_value WHERE measure LIKE '保育所%' GROUP BY measure, area, as_of
            HAVING max(value) FILTER (WHERE category = '総数') <> sum(value) FILTER (WHERE category IN ('公立', '私立'))) x) || '|' ||
          (SELECT count(*) FROM (SELECT 1 FROM stat_value WHERE field = '暮らし' AND stat_name = '学校基本統計' GROUP BY measure, as_of
            HAVING max(value) FILTER (WHERE category = '国公私立計') <> sum(value) FILTER (WHERE category IN ('公立', '私立'))) x))
UNION ALL SELECT '保育サービス：出典の利用率と 利用児童数÷就学前児童人口 が 0.1 ポイントより大きくずれる組・待機児童数がある区と年（データで変わる）', '0|文京区:2024,文京区:2025,…',
  (SELECT (SELECT count(*) FROM (SELECT area, as_of FROM stat_value WHERE stat_name = '都内の保育サービスの状況' GROUP BY 1, 2
            HAVING abs(max(value) FILTER (WHERE measure = '保育サービス利用率')
                       - round(100.0 * max(value) FILTER (WHERE measure = '保育サービス利用児童数') / max(value) FILTER (WHERE measure = '就学前児童人口'), 1)) > 0.1) x) || '|' ||
          (SELECT string_agg(area || ':' || extract(year FROM as_of), ',' ORDER BY area_code, as_of) FROM stat_value WHERE measure = '待機児童数' AND value > 0 AND area = '文京区') || ',…')
UNION ALL SELECT '外国人人口（中央区）：2017年以降の国籍・地域別の和＝総数にならない年・年の数（1979〜2026）・国籍・地域の区分の数（2017年以降）', '0|48|19',
  (SELECT (SELECT count(*) FROM (SELECT as_of FROM stat_value WHERE measure = '外国人人口' AND as_of >= '2017-01-01' GROUP BY 1
            HAVING max(value) FILTER (WHERE category = '総数') <> sum(value) FILTER (WHERE category <> '総数')) x) || '|' ||
          (SELECT count(DISTINCT as_of) FROM stat_value WHERE measure = '外国人人口') || '|' ||
          (SELECT count(DISTINCT category) FROM stat_value WHERE measure = '外国人人口' AND category <> '総数'))
UNION ALL SELECT '人口・暮らしの分野の値の数と、分野と統計の対応（人口のページの 3 つの統計は「人口」、暮らしはそれ以外）。データで変わる。12/15 KH3 で人口 +115（住民基本台帳の 22区・区部）。ほかの分野は 2-21', '暮らし:2388|人口:873|0',
  (SELECT (SELECT string_agg(field || ':' || c, '|' ORDER BY field DESC) FROM (SELECT field, count(*) c FROM stat_value WHERE field IN ('人口', '暮らし') GROUP BY 1) x) || '|' ||
          (SELECT count(*) FROM stat_value WHERE field IN ('人口', '暮らし') AND (field = '人口') <> (stat_name IN ('住民基本台帳による東京都の世帯と人口', '人口の動き', '中央区の人口・世帯数'))))
UNION ALL SELECT '暮らしの区分：population_scope「外国人」は外国人人口だけ・区分のある値は暮らしの統計だけ（人口のページの値はどれも「総数」）', '0|0',
  (SELECT (SELECT count(*) FROM stat_value WHERE (population_scope = '外国人') <> (measure = '外国人人口')) || '|' ||
          (SELECT count(*) FROM stat_value WHERE field IN ('人口', '暮らし') AND category <> '総数' AND stat_name IN ('住民基本台帳による東京都の世帯と人口', '人口の動き', '中央区の人口・世帯数')))
UNION ALL SELECT '値の例：中央区の一般世帯（令和2年）の総数・単独世帯／住宅（令和5年）の総数・共同住宅（11階建以上）／待機児童数（令和7年4月1日）／小学校の児童数（令和7年度）／外国人人口（令和8年1月1日）',
  '92487:48646|93090:64280|0|9618|13594',
  (SELECT (SELECT string_agg(value::text, ':' ORDER BY category DESC) FROM stat_value WHERE measure = '一般世帯数' AND area = '中央区' AND as_of = '2020-10-01' AND category IN ('総数', '単独世帯') AND stat_table LIKE '%2-10%') || '|' ||
          (SELECT string_agg(value::text, ':' ORDER BY category DESC) FROM stat_value WHERE measure = '住宅数' AND area = '中央区' AND as_of = '2023-10-01' AND category IN ('総数', '共同住宅（11階建以上）')) || '|' ||
          (SELECT value::text FROM stat_value WHERE measure = '待機児童数' AND area = '中央区' AND as_of = '2025-04-01') || '|' ||
          (SELECT value::text FROM stat_value WHERE measure = '小学校の児童数' AND category = '国公私立計' AND as_of = '2025-05-01') || '|' ||
          (SELECT value::text FROM stat_value WHERE measure = '外国人人口' AND category = '総数' AND as_of = '2026-01-01'));

-- =====================================================================
-- 2-19. 活動の数え方 第2版（12/15 RV4。運営者 12/15 13:44：案のおすすめを全部 OK。繰り返しの活動の単位は
--   運営者 12/15 14:03 で日ごと〈同じ人・同じ日・同じ活動は場所を変えても1件〉。単位は data/staging/RV4/unit.json の 1 か所で替えられる。
--   data/staging/RV4・fixes_RV4_20261215.csv。MERGE_REPORT §32）と、B6（P0019 の X をプロフィールを遡って取り切った）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'RV4：第2版の行（案・暫定版を置き換え）と、暫定版の本文の頭の置き換えの一文', 'RV0004|暫定版 第2版（2026年12月）|案|RV0002|# 議会の外の活動の数え方（暫定版 第2版・2026年12月）|1',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0002' AND body LIKE E'%\n\nこの版は、暫定版 第2版（2026年12月）に置き換えられています。\n%')
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0004')
UNION ALL SELECT 'RV4：第2版の判定は活動1つに1行・暫定版の判定は残す（第2版 6,010｜暫定版 5,996｜暫定版の判定が無いのはパブリックコメントの提出の 14 だけ。12/15 B7 の新しい活動 424、12/16 RB の 26 も第2版の判定だけ。12/16 R50 の 22〈R50K で 21〉と 12/16 B8 の 808・B8K の 3・12/17 B9 の 32・12/17 B10 の 95・12/17 B11 の 45 は第3版の判定だけ。12/18 B12 で AC007326 をまとめて 1,467。12/18 B14 の 327 は第5版の判定だけで 1,794。12/18 B16 の 300 も第5版の判定だけで 2,094）', '6460|6460|5996|2908|14',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0004') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0004') || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0002') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0002')) || '|' ||
          (SELECT count(*) FROM activity a WHERE a.kind = '要望活動' AND a.title LIKE 'パブリックコメント提出%'
             AND NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0002')))
UNION ALL SELECT 'RV4：第2版の判定ごとの数（繰り返しの活動は日ごとに1件。12/15 B7 で 424、12/16 RB で 26〈数える 7・保留 18・参考（公務）1〉を足した。AC001794 は保留のまま）', '保留:2110,参考（公務）:79,参考（本業）:200,数えない:355,数える:3716',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0004' GROUP BY 1) x)
UNION ALL SELECT 'RV4：第2版で数えた数（人ごと。暫定版 3,075 → 3,473。内訳は MERGE_REPORT §32。12/15 B7 で P0021 10→130・P0024 1→15・P0025 0→58・P0026 0→4・P0027 6→46、計 3,709。12/16 RB〈選挙ドットコム内ブログの本文〉で P0016 206→208・P0020 3→4・P0027 46→50、計 3,716）',
  'P0001:299,P0002:94,P0003:943,P0004:101,P0005:196,P0006:189,P0008:249,P0009:39,P0010:59,P0011:110,P0012:133,P0013:357,P0014:52,P0015:34,P0016:208,P0017:111,P0018:28,P0019:166,P0020:4,P0021:130,P0024:15,P0025:58,P0026:4,P0027:50,P0028:6,P0030:81|3716',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0004' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'RV4：他の選挙の応援は選挙ごとに1件（同じ選挙の 2 件目は数えない 6）・どれも数えない理由が決まった文', '6|6',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j.verdict = '数えない' AND a.kind = '他選挙の応援') FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0004' AND j.reason = '同じ選挙の応援を1件として数えているため、この件は件数に含めていません。')
UNION ALL SELECT 'RV4：繰り返しの活動は1日に1件（同じ日の2件目としてまとめた行の数｜数える街頭活動・消防団で同じ人・同じ日が2行ある組の数。今のデータは集める時に既に1日1行）', '0|0',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0004' AND reason LIKE '繰り返し行う活動で、同じ%') || '|' ||
          (SELECT count(*) FROM (SELECT j.person_id, a.kind, a.start_earliest FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
             WHERE j.rubric_version_id = 'RV0004' AND j.verdict = '数える' AND a.kind IN ('街頭活動', '消防団') AND a.start_earliest = a.start_latest
             GROUP BY 1, 2, 3 HAVING count(*) > 1) x))
UNION ALL SELECT 'RV4：来賓としての出席の保留は、地域の団体の総会だけ（来賓の式典・行事は報告があれば数える。決め 3・4。12/15 B7 で 7 を足した）', '34|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE a.title !~ '総会') FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0004' AND j.reason LIKE '来賓として招かれた地域の団体の総会への出席で%')
UNION ALL SELECT 'RV4：第2版の理由に「暫定版の基準に」が無い（第2版の文は「この基準に」）', '0',
  (SELECT count(*)::text FROM activity_judgment WHERE rubric_version_id = 'RV0004' AND reason LIKE '%暫定版の基準に%')
UNION ALL SELECT 'RV4：区の仕事始め式は、本人が出たと書いたものを数える（告知だけ・日付の無いものは除く）', 'AC000654:数える,AC000979:数える,AC001224:数える,AC001346:数える,AC001382:数える,AC001432:数える,AC001446:数える,AC001501:数える,AC001647:数える,AC002157:数えない,AC002265:保留,AC002351:数える,AC002847:数える,AC003629:数える,AC003670:数えない,AC004661:数える,AC004900:数える,AC004996:数える,AC005094:数える,AC005443:数える,AC005578:数える,AC005765:数える,AC005788:数える,AC006119:数える,AC006184:数える',
  (SELECT string_agg(a.id || ':' || j.verdict, ',' ORDER BY a.id) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0004'
    WHERE a.title ~ '仕事始|仕事初')
UNION ALL SELECT 'RV4：パブリックコメントの提出（小坂和輝 7・ほづみゆうき 7）：要望活動・第2版で数える・報告 15（続報 1）・出典は X の検索結果・本文あり',
  'P0005:7:7:8:1|P0012:7:7:7:0|0',
  (SELECT string_agg(x.v, '|' ORDER BY x.v) FROM (
     SELECT a2.person_id || ':' || count(DISTINCT a2.id) || ':' || count(DISTINCT a2.id) FILTER (WHERE j.verdict = '数える') || ':' ||
            (SELECT count(*) FROM activity_report r WHERE r.activity_id IN (SELECT ap.activity_id FROM activity_participant ap JOIN activity aa ON aa.id = ap.activity_id
               WHERE ap.person_id = a2.person_id AND aa.title LIKE 'パブリックコメント提出%' AND aa.id > 'AC005996')) || ':' ||
            (SELECT count(*) FROM activity_report r WHERE r.report_type = '続報' AND r.activity_id IN (SELECT ap.activity_id FROM activity_participant ap JOIN activity aa ON aa.id = ap.activity_id
               WHERE ap.person_id = a2.person_id AND aa.title LIKE 'パブリックコメント提出%' AND aa.id > 'AC005996')) AS v
       FROM (SELECT a.id, p.person_id FROM activity a JOIN activity_participant p ON p.activity_id = a.id WHERE a.title LIKE 'パブリックコメント提出%' AND a.id > 'AC005996' AND a.kind = '要望活動') a2
       JOIN activity_judgment j ON j.activity_id = a2.id AND j.rubric_version_id = 'RV0004' GROUP BY a2.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report r JOIN activity a ON a.id = r.activity_id JOIN source s ON s.id = r.source_id
    WHERE a.id > 'AC005996' AND a.id < 'AC006435' AND (s.via <> '検索結果' OR s.publisher <> 'X' OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)))::text
UNION ALL SELECT 'RV4：未確認事項 OI0050・OI0212 に第2版で決めたことを記録（未解決のまま）', 'OI0050:未解決:1,OI0212:未解決:1',
  (SELECT string_agg(id || ':' || status || ':' || (how_to_resolve LIKE '%2026-12-15：運営者の判断で次の版（暫定版 第2版）を作り%')::int, ',' ORDER BY id) FROM open_item WHERE id IN ('OI0050', 'OI0212'))
UNION ALL SELECT 'B6：P0019 すみや浩一の X（MA0052）は今の任期を取り切った（プロフィールを遡って 15 件。新しい活動は無し）・出典 S009599',
  'MC0072:2025-11-12〜2026-12-15:取り切った|MC0073:2023-05-01〜2025-11-12:取り切った:画面を読む:S009599|1',
  (SELECT string_agg(id || ':' || from_date || '〜' || to_date || ':' || completeness || CASE WHEN id = 'MC0073' THEN ':' || method || ':' || source_id ELSE '' END, '|' ORDER BY id)
     FROM media_collection WHERE id IN ('MC0072', 'MC0073')) || '|' ||
  (SELECT count(*) FROM source s JOIN priv.source_local l ON l.source_id = s.id WHERE s.id = 'S009599')::text;

-- =====================================================================
-- 2-20. B7（X の 12/15 の取得：P0021・P0024 の今の任期、P0025 2025-02-24〜・P0026 2026-08-22〜・P0027 2026-08-18〜。
--   data/staging/B7・fixes_B7_20261215.csv。MERGE_REPORT §33）の確かめ。判定は第2版（RV0004）だけ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B7：X の取得範囲（P0021・P0024 は今の任期を取り切った。P0025・P0026・P0027 は取った範囲を取り切った、それより前は未取得〈P0026 は 2025-06 の登録から〉。12/16 B8 で P0025 の 2023-05-01〜2025-02-24 を取り切った、P0026 の 2025-06〜2026-08-22 はプロフィールのポストの一覧で取り切った、P0027 は 2025-05-04〜2026-08-18 を取り切って未取得を 2025-05-04 までに。12/17 B10 で P0027 の 2025-03-05〜2025-05-04 を取り切って未取得を 2025-03-05 までに。12/17 B11 で 2025-02-14〜2025-03-05 を取り切って未取得を 2025-02-14 までに。12/18 B14 で 2023-10-26〜2025-02-14 を取り切って未取得を 2023-10-26 までに。12/18 B16 で 2023-05-01〜2023-10-26 を取り切って、P0027 は今の任期を取り切った）',
  'MA0067:2023-05-01〜2026-12-15:取り切った:検索,2026-12-15〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0106:2023-05-01〜2025-02-24:取り切った:検索,2025-02-24〜2026-12-15:取り切った:検索,2026-12-15〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0110:2023-05-01〜2026-12-15:取り切った:検索,2026-12-15〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0119:2023-05-01〜2023-10-26:取り切った:検索,2023-10-26〜2025-02-14:取り切った:検索,2025-02-14〜2025-03-05:取り切った:検索,2025-03-05〜2025-05-04:取り切った:検索,2025-05-04〜2026-08-18:取り切った:検索,2026-08-18〜2026-12-15:取り切った:検索,2026-12-15〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0136:2025-06-01〜2026-08-22:取り切った:画面を読む,2026-08-22〜2026-12-15:取り切った:検索,2026-12-15〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || string_agg(from_date || '〜' || to_date || ':' || completeness || ':' || method, ',' ORDER BY from_date, to_date) AS v
       FROM media_collection WHERE media_account_id IN ('MA0110', 'MA0067', 'MA0106', 'MA0136', 'MA0119') GROUP BY media_account_id) x)
UNION ALL SELECT 'B7：X の月ごとの数（5 アカウント）：月の数・はじめ・おわり・「全部」の合計・一部だけの月・どの月も 7 種類（12/16 B8 で MA0106・MA0119・MA0136 の前の月を足し、B7 の下端の月を月全体に。12/17 B10 で MA0119 に 2025-03〜2025-04 を足し、2025-05 を月全体に。12/17 B11 で MA0119 に 2025-02 を足し、2025-03 を月全体に。12/18 B14 で MA0119 に 2023-10〜2025-01 を足し、2025-02 を月全体に。12/18 B16 で MA0119 に 2023-05〜2023-09 を足し、2023-10 を月全体に）',
  'MA0067:38|2023-05|2027-01|369|2027-01|0 / MA0106:45|2023-05|2027-01|4055|2027-01|0 / MA0110:45|2023-05|2027-01|3155|2027-01|0 / MA0119:45|2023-05|2027-01|4744|2027-01|0 / MA0136:11|2025-06|2026-11|85||0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
            COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
            (SELECT count(*) FROM (SELECT month FROM media_monthly m2 WHERE m2.media_account_id = m.media_account_id GROUP BY month HAVING count(*) <> 7) y) AS v
       FROM media_monthly m WHERE media_account_id IN ('MA0110', 'MA0067', 'MA0106', 'MA0136', 'MA0119') GROUP BY media_account_id) x)
UNION ALL SELECT 'B7：X の投稿の報告 620（AR008768〜AR009387。うち既にある活動 16 件への 30）は、どれも出典が検索結果・本文（priv.report_body）あり（人ごと）',
  'P0021:389,P0024:17,P0025:129,P0026:4,P0027:81|0|30:16',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.via <> '検索結果' OR s.publisher <> 'X' OR r.media_account_id NOT IN ('MA0110', 'MA0067', 'MA0106', 'MA0136', 'MA0119')
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR008768' AND 'AR009387'
      GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR008768' AND 'AR009387' AND activity_id < 'AC006011')
UNION ALL SELECT 'B7：新しい活動 424（AC006011〜AC006434）の第2版の判定（人ごと・判定ごと）・暫定版の判定は無い',
  'P0021:保留 111,参考（公務） 1,数えない 7,数える 120 / P0024:保留 2,数える 14 / P0025:保留 41,参考（公務） 1,数えない 1,数える 58 / P0026:数える 4 / P0027:保留 20,参考（公務） 4,数える 40|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0004' AND activity_id BETWEEN 'AC006011' AND 'AC006434' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0002' AND activity_id BETWEEN 'AC006011' AND 'AC006434')
UNION ALL SELECT 'B7：未確認事項（OI0213〈P0026 の X が本人のものか〉は解決・OI0217〈P0026 の X の 2026-08-22 より前〉を足した・OI0170 の問いから X を外した。12/16 B8 で OI0217 は解決）',
  'OI0213:解決:2026-12-10,OI0217:解決:2026-12-16 / 0',
  (SELECT string_agg(id || ':' || status || ':' || CASE WHEN status = '解決' THEN resolved_on::text ELSE person_id || ':' || target_table END, ',' ORDER BY id)
     FROM open_item WHERE id IN ('OI0213', 'OI0217')) || ' / ' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0170' AND question ~ '(^|・)X')::text
UNION ALL SELECT 'B7：X のアカウント（5）は使用中・読んだ範囲を note に', '使用中:5:5',
  (SELECT string_agg(DISTINCT state, ',') || ':' || count(*) || ':' || count(*) FILTER (WHERE note LIKE '%の投稿を読んだ%') FROM media_account WHERE id IN ('MA0110', 'MA0067', 'MA0106', 'MA0136', 'MA0119'));

-- =====================================================================
-- 2-21. 区の基本情報 3 回目（12/15 KH3：昼夜間人口・地価・交通・施設・安全・防災・財政・投票率。data/staging/KH3/build_kh3.py。
--   MERGE_REPORT §34）。分野は表 stat_field（ページと 1 対 1）。指標・単位の許可リストを外した代わりに、そろえた決まりをここで確かめる
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'KH3：分野ごとの統計の値の数（メニューの順。データで変わる）', '人口:873,暮らし:2388,昼夜間人口:5612,地価:2054,交通:2770,施設:4460,安全・防災:9425,財政:10444,投票率:5952',
  (SELECT string_agg(field || ':' || c, ',' ORDER BY o) FROM (SELECT v.field, f.sort_order o, count(*) c FROM stat_value v JOIN stat_field f USING (field) GROUP BY 1, 2) x)
UNION ALL SELECT 'KH3：分野とページ（9 つ。施設の 3 つの材料は「施設」1 つ）', '人口=kihon/jinko.html,暮らし=kihon/kurashi.html,昼夜間人口=kihon/chuyakan.html,地価=kihon/chika.html,交通=kihon/kotsu.html,施設=kihon/shisetsu.html,安全・防災=kihon/bosai.html,財政=kihon/zaisei.html,投票率=kihon/senkyo.html',
  (SELECT string_agg(field || '=' || page_path, ',' ORDER BY sort_order) FROM stat_field)
UNION ALL SELECT 'KH3：町丁の行で町丁のコードが無いもの（町丁不詳を除く）・町丁不詳の行・町丁の地域（区の対応表。水面は地域なし）', '0|6|京橋地域:35,日本橋地域:44,月島地域:19,(空):1',
  (SELECT count(*) FILTER (WHERE chocho_code IS NULL AND area <> '中央区（町丁不詳）') || '|' || count(*) FILTER (WHERE chocho_code IS NULL) FROM stat_value WHERE area_level = '町丁') || '|' ||
  (SELECT string_agg(coalesce(chiiki, '(空)') || ':' || n, ',' ORDER BY chiiki) FROM (SELECT chiiki, count(*) n FROM chocho GROUP BY 1) x)
UNION ALL SELECT 'KH3：合計の区分名は「総数」（計・合計・総額・全用途・…の合計が残っていない。小計の「侵入窃盗計」などと学校の「国公私立計」は別）', '0',
  (SELECT count(*)::text FROM stat_value WHERE field NOT IN ('人口', '暮らし')
     AND (category IN ('計', '合計', '総額', '全用途') OR category LIKE '%の合計' OR category LIKE '%区内等の駅の合計' OR category = '地下鉄とJR東日本の計'))
UNION ALL SELECT 'KH3：1 つの指標に単位が 2 つあるもの（区分で単位が違う物資と、出典の版で千円と百万円が違う財政の 3 つ。区有財産は面積と価格に分けた）',
  '安全・防災/中央区政年鑑/初期消火訓練の物資助成:個・食 ; 財政/普通会計決算（地方財政状況調査）/地方債現在高:千円・百万円 ; 財政/普通会計決算（地方財政状況調査）/性質別歳出決算額:千円・百万円 ; 財政/普通会計決算（地方財政状況調査）/決算収支:千円・百万円',
  (SELECT string_agg(field || '/' || stat_name || '/' || measure || ':' || u, ' ; ' ORDER BY field, stat_name, measure) FROM (
     SELECT field, stat_name, measure, string_agg(DISTINCT unit, '・' ORDER BY unit) u FROM stat_value GROUP BY 1, 2, 3 HAVING count(DISTINCT unit) > 1) x)
UNION ALL SELECT 'KH3：住民基本台帳の人口（総数）が 23区・区部そろう年（2022〜2026 の 1月1日。人口あたりの分母）・国勢調査の令和2年の常住人口（23区・区部）を昼夜間人口に重ねて持たない（暮らしの 24 値を使う）', '120:24:5|0|24',
  (SELECT count(*) || ':' || count(DISTINCT area) || ':' || count(DISTINCT as_of) FROM stat_value WHERE stat_name = '住民基本台帳による東京都の世帯と人口' AND measure = '人口'
     AND population_scope = '総数' AND age_group = '全年齢' AND as_of BETWEEN '2022-01-01' AND '2026-01-01' AND area_level IN ('区', '区部')) || '|' ||
  (SELECT count(*) FROM stat_value WHERE field = '昼夜間人口' AND measure = '常住人口' AND as_of = '2020-10-01' AND area_level IN ('区', '区部') AND category = '総数' AND stat_table LIKE '%第1表%') || '|' ||
  (SELECT count(*) FROM stat_value WHERE field = '暮らし' AND stat_name = '国勢調査' AND measure = '人口' AND category = '総数' AND as_of = '2020-10-01' AND area_level IN ('区', '区部'))
UNION ALL SELECT 'KH3：安全・防災の区政年鑑は時点のある 9 行だけ（時点の明記の無い 15 行は入れない）・刑法犯の認知件数で町丁（町丁不詳を含む）の和が区の総数と違う年', '9|0',
  (SELECT count(*) FROM stat_value WHERE field = '安全・防災' AND stat_name = '中央区政年鑑') || '|' ||
  (SELECT count(*) FROM (SELECT period_start FROM stat_value WHERE measure = '刑法犯の認知件数' AND category = '総数' GROUP BY 1
     HAVING max(value) FILTER (WHERE area = '中央区') <> sum(value) FILTER (WHERE area_level = '町丁')) x)
UNION ALL SELECT 'KH3：施設・場所の数（分野ごと。データで変わる）・江戸バスの停留所は緯度・経度を持たない（区のオープンデータの座標が約 465m ずれている）・同じ場所が 2 つ以上の分野に出る鍵',
  '地価:94,交通:272,施設:512,安全・防災:284,投票率:21|73:73|76',
  (SELECT string_agg(field || ':' || c, ',' ORDER BY o) FROM (SELECT v.field, f.sort_order o, count(*) c FROM facility v JOIN stat_field f USING (field) GROUP BY 1, 2) x) || '|' ||
  (SELECT count(*) || ':' || count(*) FILTER (WHERE lat IS NULL) FROM facility WHERE kind = '江戸バス停留所') || '|' ||
  (SELECT count(*) FROM (SELECT facility_key FROM facility GROUP BY 1 HAVING count(DISTINCT field) > 1) x)
UNION ALL SELECT 'KH3：出来事（交通の年表）・KH3 の出典はどれも公的機関の一次資料・統計の値と施設の注記に手元のファイルの場所が無い', '16:交通|301:301|0|0',
  (SELECT count(*) || ':' || string_agg(DISTINCT field, ',') FROM stat_event) || '|' ||
  (SELECT count(*) || ':' || count(*) FILTER (WHERE author_type = '公的機関' AND primary_kind = '一次') FROM source WHERE id BETWEEN 'S010232' AND 'S010532') || '|' ||
  (SELECT count(*) FROM stat_value WHERE note ~ 'research[\\/]_raw|[A-Za-z]:[\\/]Users') || '|' ||
  (SELECT count(*) FROM facility WHERE (coalesce(note, '') || coalesce(detail, '')) ~ 'research[\\/]_raw|[A-Za-z]:[\\/]Users')
UNION ALL SELECT 'KH3：値の例：中央区の昼夜間人口比率（令和2年）・地価公示の住宅地の平均価格（令和8年）・刑法犯の認知件数（令和7年）・経常収支比率（令和7年度決算）・区長選挙の投票率（平成31年）',
  '374.4|1930000|2147|70.9|44.04',
  (SELECT value::text FROM stat_value WHERE measure = '昼夜間人口比率' AND area = '中央区' AND as_of = '2020-10-01' AND category = '総数' AND population_scope = '総数') || '|' ||
  (SELECT value::text FROM stat_value WHERE stat_name = '地価公示' AND measure = '平均価格' AND area = '中央区' AND category = '住宅地' AND as_of = '2026-01-01') || '|' ||
  (SELECT value::text FROM stat_value WHERE measure = '刑法犯の認知件数' AND area = '中央区' AND category = '総数' AND period_start = '2025-01-01' AND period_end = '2025-12-31') || '|' ||
  (SELECT value::text FROM stat_value WHERE measure = '経常収支比率' AND area = '中央区' AND time_text = '令和7年度決算') || '|' ||
  (SELECT value::text FROM stat_value WHERE stat_name = '中央区長選挙' AND measure = '投票率' AND area = '中央区' AND category = '総数' AND age_group = '全年齢' AND as_of = '2019-04-21');

-- =====================================================================
-- 2-22. 請願と紹介議員・立候補予定者（12/15 SEIGAN・CAND。data/staging/SEIGAN/build_pub.py・data/staging/CAND/build_pub.py。MERGE_REPORT §37）
--   紹介議員は会議録で紹介議員として言及された議員（議事の流れを含む。運営者 12/15）。取消しは持つが数えない
--   立候補予定者は政党の公式の発表だけ。発表に出てこない現職は入れない（運営者 12/15）。公明党は 12/15 夜に第4次公認の 3 人を足した（2-23）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '請願：行（2 つの委員会に付託した H23-03 は 2 行）|件', '32|31', (SELECT count(*) || '|' || count(DISTINCT petition_key) FROM petition)
UNION ALL SELECT '請願：紹介議員を確認できた・できていない（件。議事の流れを含めて数える）', '確認できた:27,確認できていない:4',
  (SELECT string_agg(s || ':' || n, ',' ORDER BY s) FROM (SELECT introducer_status s, count(DISTINCT petition_key) n FROM petition GROUP BY 1) x)
UNION ALL SELECT '請願：確認できていない請願', 'R01-04,R01-07,R01-08,R05-02',
  (SELECT string_agg(petition_key, ',' ORDER BY petition_key) FROM (SELECT DISTINCT petition_key FROM petition WHERE introducer_status = '確認できていない') x)
UNION ALL SELECT '請願：紹介議員の行（状態/根拠の種類。取消し 9 は数えない）', '取消し/委員長の報告（取消し）:9,紹介議員/他の発言者が名前を挙げる:7,紹介議員/委員長の報告（追加）:2,紹介議員/本人の発言:31,紹介議員/議事の流れ:9',
  (SELECT string_agg(s || '/' || k || ':' || n, ',' ORDER BY s, k) FROM (SELECT status s, evidence_kind k, count(*) n FROM petition_introducer GROUP BY 1, 2) x)
UNION ALL SELECT '請願：議員ごとの紹介した請願の件数（今の任期 R05/前の任期 R01/それより前。取消しは数えない。データで変わる。12/16 R46：P0045 は P0035 にまとめた）',
  'P0005:2/2/4,P0008:6/3/5,P0009:0/0/3,P0011:5/1/4,P0012:2/0/0,P0029:2/0/0,P0030:3/0/0,P0033:0/0/1,P0035:0/1/0,P0047:0/0/1,P0050:0/0/3',
  (SELECT string_agg(person_id || ':' || a || '/' || b || '/' || c, ',' ORDER BY person_id) FROM (
     SELECT i.person_id, count(DISTINCT p.petition_key) FILTER (WHERE p.term_code = 'R05') a,
            count(DISTINCT p.petition_key) FILTER (WHERE p.term_code = 'R01') b,
            count(DISTINCT p.petition_key) FILTER (WHERE p.term_code IN ('H23', 'H27')) c
       FROM petition_introducer i JOIN petition p ON p.id = i.petition_id WHERE i.status = '紹介議員' GROUP BY 1) x)
UNION ALL SELECT '請願：「確認できた」と紹介議員の行が合う（確認できたのに紹介議員が無い|確認できていないのに紹介議員がある）', '0|0',
  (SELECT count(*) FROM petition p WHERE introducer_status = '確認できた' AND NOT EXISTS (
     SELECT 1 FROM petition_introducer i JOIN petition p2 ON p2.id = i.petition_id WHERE p2.petition_key = p.petition_key AND i.status = '紹介議員')) || '|' ||
  (SELECT count(*) FROM petition p WHERE introducer_status = '確認できていない' AND EXISTS (
     SELECT 1 FROM petition_introducer i JOIN petition p2 ON p2.id = i.petition_id WHERE p2.petition_key = p.petition_key AND i.status = '紹介議員'))
UNION ALL SELECT '請願：根拠は区議会の会議録|speech_id は本人の発言|bill_id は請願の議決', '0|0|0',
  (SELECT count(*) FROM petition_introducer i JOIN source s ON s.id = i.source_id WHERE s.url NOT LIKE 'https://www.kugikai.city.chuo.lg.jp/kaigiroku.cgi/%') || '|' ||
  (SELECT count(*) FROM petition_introducer i JOIN speech sp ON sp.id = i.speech_id WHERE sp.person_id <> i.person_id) || '|' ||
  (SELECT count(*) FROM petition p JOIN bill b ON b.id = p.bill_id WHERE b.kind <> '請願')
UNION ALL SELECT '請願：会議録の引用の列は配る（データのライセンスの対象外）', '配る（データのライセンスの対象外）',
  (SELECT distribution FROM column_license WHERE table_name = 'petition_introducer' AND column_name = 'quote')
UNION ALL SELECT '立候補予定者：人数|区議選|DB の人につないだ（12/15 夜に公明党の 3 人を足した）', '24|24|24',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE election_kind = '区議選') || '|' || count(person_id) FROM announced_candidate)
UNION ALL SELECT '立候補予定者：政党ごとの人数（データで変わる）', '公明党:3,参政党:2,国民民主党:2,日本保守党:1,日本維新の会:1,立憲民主党:2,自由民主党:10,都民ファーストの会:3',
  (SELECT string_agg(org || ':' || n, ',' ORDER BY org) FROM (SELECT o.name org, count(*) n FROM announced_endorsement e JOIN org o ON o.id = e.org_id GROUP BY 1) x)
UNION ALL SELECT '立候補予定者：現職（現と書かれていない現職 0）|現職でない人（P0033 元・P0034 小島は新）', '15:0|P0033:元,P0034:新,P0101:新,P0102:新,P0103:新,P0104:新,P0105:-,P0106:新,P0107:-',
  (SELECT count(*) || ':' || count(*) FILTER (WHERE c.incumbency IS DISTINCT FROM '現') FROM announced_candidate c JOIN v_person_overview o ON o.person_id = c.person_id WHERE o.is_incumbent) || '|' ||
  (SELECT string_agg(c.person_id || ':' || coalesce(c.incumbency, '-'), ',' ORDER BY c.person_id) FROM announced_candidate c JOIN v_person_overview o ON o.person_id = c.person_id WHERE NOT o.is_incumbent)
UNION ALL SELECT '立候補予定者：政党ごとの発表の状況（区長選はどの政党も発表なし。公明党は 12/15 夜に「確認できていない」から区議選の発表ありに）',
  'いのちの党（旧 れいわ新選組）:発表は見つかっていない/発表は見つかっていない,公明党:発表あり/発表は見つかっていない,国民民主党:発表あり/発表は見つかっていない,参政党:発表あり/発表は見つかっていない,自由民主党:発表あり/発表は見つかっていない,チームみらい:発表は見つかっていない/発表は見つかっていない,都民ファーストの会:発表あり/発表は見つかっていない,日本維新の会:発表あり/発表は見つかっていない,日本共産党:発表は見つかっていない/発表は見つかっていない,日本保守党:発表あり/発表は見つかっていない,立憲民主党:発表あり/発表は見つかっていない,その他の政党・政治団体:発表は見つかっていない/発表は見つかっていない',
  (SELECT string_agg(party_name || ':' || kugi_status || '/' || kucho_status, ',' ORDER BY party_kana) FROM party_announcement)
UNION ALL SELECT '立候補予定者：発表の状況と人数が合う|公認の org は政党|出典は政党の発表', '0|0|0',
  (SELECT count(*) FROM party_announcement pa WHERE pa.org_id IS NOT NULL AND pa.kugi_status <> '確認できていない' AND (pa.kugi_status = '発表あり') <> EXISTS (
     SELECT 1 FROM announced_endorsement e JOIN announced_candidate c ON c.id = e.candidate_id WHERE e.org_id = pa.org_id AND c.election_kind = '区議選')) || '|' ||
  (SELECT count(*) FROM announced_endorsement e JOIN org o ON o.id = e.org_id WHERE o.kind <> '政党') || '|' ||
  (SELECT count(*) FROM source WHERE id IN (SELECT source_id FROM announced_endorsement UNION SELECT source_id FROM party_announcement) AND author_type <> '政党')
UNION ALL SELECT '処分 SA0001 の理由の要約は議員の名前で書く（「本人HP」でない）', 'false|true',
  (SELECT (reason_summary LIKE '%本人HP%')::text || '|' || (reason_summary LIKE '%高橋元気議員のHP%')::text FROM sanction WHERE id = 'SA0001')
-- 12/15 検証の直し（SCK。fixes_SCK_20261215.csv・MERGE_REPORT §38）
UNION ALL SELECT 'D000002 のかがやき中央の反対の理由（SL000848）と出典 S000037 は議員の名前で書く（「本人HP」でない）', 'かがやき中央が反対した理由（高橋元気議員のHP 2023-06-05）|高橋元気議員HP',
  (SELECT note FROM fact_source WHERE id = 'SL000848') || '|' || (SELECT publisher_short FROM source WHERE id = 'S000037')
UNION ALL SELECT '議決・会派の賛否の出典に、本人HP・本人ブログ・本人X の出典（別の議員のページに出る）が無い', '0',
  (SELECT count(*) FROM fact_source fs JOIN source s ON s.id = fs.source_id
    WHERE fs.target_table IN ('faction_vote', 'decision', 'bill') AND s.publisher_short LIKE '本人%')::text
UNION ALL SELECT '紹介議員の根拠の note の日付はサイトの書き方（y.m.d。ISO の yyyy-mm-dd でない）', '0',
  (SELECT count(*) FROM petition_introducer WHERE note ~ '\d{4}-\d{2}-\d{2}')::text
UNION ALL SELECT '自由民主党の立候補予定者の年齢は全公認・推薦決定者一覧（12/15 現在）の時点', '10|0',
  (SELECT count(*) FROM announced_candidate c JOIN announced_endorsement e ON e.candidate_id = c.id JOIN org o ON o.id = e.org_id
    WHERE o.name = '自由民主党' AND c.age_basis = '名簿の「現在」の日付（2026-12-15）の時点') || '|' ||
  (SELECT count(*) FROM announced_candidate c JOIN announced_endorsement e ON e.candidate_id = c.id JOIN org o ON o.id = e.org_id
    WHERE o.name = '自由民主党' AND c.age_basis <> '名簿の「現在」の日付（2026-12-15）の時点')
UNION ALL SELECT '立候補予定者・政党の発表の出典の題に内部の注記（最新・取消なし・掲載情報なし）が無い', '0',
  (SELECT count(*) FROM source WHERE author_type = '政党' AND title ~ '最新|取消なし|掲載情報なし')::text;

-- =====================================================================
-- 2-23. 公明党の第4次公認・都営地下鉄の各駅乗降人員・都営バス GTFS-JP（12/15 夜 WEB2 の統合。CAND・R2T。MERGE_REPORT §39）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '公明党の立候補予定者（公明新聞 2026-07-09 付 第4次公認。現・年齢は掲載日現在）', 'P0015:堀田 弥生:現:59,P0016:田中 広一:現:54,P0019:墨谷 浩一:現:63|2026-07-09|S010608',
  (SELECT string_agg(c.person_id || ':' || c.announced_name || ':' || c.incumbency || ':' || c.age, ',' ORDER BY c.person_id)
     FROM announced_candidate c JOIN announced_endorsement e ON e.candidate_id = c.id WHERE e.org_id = 'O0040') || '|' ||
  (SELECT string_agg(DISTINCT e.announced_on::text, ',') FROM announced_endorsement e WHERE e.org_id = 'O0040') || '|' ||
  (SELECT string_agg(DISTINCT e.source_id, ',') FROM announced_endorsement e WHERE e.org_id = 'O0040')
UNION ALL SELECT '政党ごとの発表の状況に「確認できていない」が無い|公明党の最新の発表・注記', '0|2026-12-10|(空)',
  (SELECT count(*) FROM party_announcement WHERE '確認できていない' IN (kugi_status, kucho_status)) || '|' ||
  (SELECT latest_announcement_on || '|' || coalesce(note, '(空)') FROM party_announcement WHERE org_id = 'O0040')
UNION ALL SELECT '都営地下鉄の各駅乗降人員（交通局。2025年度）：値|駅|東銀座駅の乗車/降車|出典', '20|10|44314/45538|S010611',
  (SELECT count(*) || '|' || count(DISTINCT category) FROM stat_value WHERE stat_name = '都営地下鉄の各駅乗降人員') || '|' ||
  (SELECT string_agg(value::text, '/' ORDER BY measure) FROM stat_value WHERE stat_name = '都営地下鉄の各駅乗降人員' AND category = '都営地下鉄・浅草線・東銀座駅') || '|' ||
  (SELECT string_agg(DISTINCT source_id, ',') FROM stat_value WHERE stat_name = '都営地下鉄の各駅乗降人員')
UNION ALL SELECT '都営バス：系統（GTFS-JP）|停留所（GTFS-JP）|国土数値情報 2022年の都営バスの行|2022年の一覧にあった深夜13・直行02|ほかの事業者の 2022年の系統・停留所', '18|70|0|0|7:16',
  (SELECT count(*) FROM facility WHERE kind = 'バスの系統（区内に停留所があるもの）' AND source_id = 'S010612') || '|' ||
  (SELECT count(*) FROM facility WHERE kind = '路線バス停留所' AND source_id = 'S010612') || '|' ||
  (SELECT count(*) FROM facility WHERE source_id = 'S010475' AND detail LIKE '%都営バス%') || '|' ||
  (SELECT count(*) FROM facility WHERE kind = 'バスの系統（区内に停留所があるもの）' AND name IN ('深夜13', '直行02')) || '|' ||
  (SELECT count(*) FILTER (WHERE kind = 'バスの系統（区内に停留所があるもの）') || ':' || count(*) FILTER (WHERE kind = '路線バス停留所')
     FROM facility WHERE source_id = 'S010475')
UNION ALL SELECT '都営バスの置き換えの行き先（統合|削除）|GTFS-JP の行の系統名・停留所名に全角の英数字が無い', '86|4|0',
  (SELECT count(*) FILTER (WHERE kind = '統合') || '|' || count(*) FILTER (WHERE kind = '削除') FROM id_redirect WHERE old_id LIKE 'FC%') || '|' ||
  (SELECT count(*) FROM facility WHERE source_id = 'S010612' AND (name ~ '[０-９Ａ-Ｚａ-ｚ－]' OR detail ~ '[０-９Ａ-Ｚａ-ｚ－]'))::text;

-- =====================================================================
-- 2-24. §39 への検証の直し（12/15 夜 RTV。fixes_RTV_20261215.csv。MERGE_REPORT §40）
--   消した 2022年の停留所の「削除」に、50m 以内で同じ系統の GTFS の停留所が無いことは build_r2t.py が確かめる（消した行の位置は正本に無いため）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT '公明党の行の主な出典は中央区の 3 人が載っている第4次公認の一覧|第1次公認の記事は追加の出典（根拠）', 'S010608|根拠',
  (SELECT source_id FROM party_announcement WHERE id = 'CPP02') || '|' ||
  (SELECT string_agg(role, ',') FROM fact_source WHERE target_table = 'party_announcement' AND target_id = 'CPP02' AND source_id = 'S010559')
UNION ALL SELECT '発表ありの政党の主な出典は、その政党の公認の行の出典のどれか（無い政党の数）', '0',
  (SELECT count(*) FROM party_announcement p WHERE p.kugi_status = '発表あり'
     AND p.source_id NOT IN (SELECT e.source_id FROM announced_endorsement e WHERE e.org_id = p.org_id
                             UNION SELECT fs.source_id FROM fact_source fs JOIN announced_endorsement e ON fs.target_table = 'announced_endorsement' AND fs.target_id = e.id
                              WHERE e.org_id = p.org_id))::text
UNION ALL SELECT '公明党の公認の基準の時点（年齢は掲載日現在）|取得日は空', '2026-07-09|0',
  (SELECT string_agg(DISTINCT as_of::text, ',') FROM announced_endorsement WHERE org_id = 'O0040') || '|' ||
  (SELECT count(*) FROM announced_endorsement WHERE org_id = 'O0040' AND retrieved_on IS NOT NULL)
UNION ALL SELECT '名前が違う同じ停留所の行き先（ほっとプラザはるみ前→はるみらい前・豊海区民館入口→山九本社前）', 'FC000246:FC001204:はるみらい前,FC000322:FC001222:山九本社前',
  (SELECT string_agg(r.old_id || ':' || r.new_id || ':' || f.name, ',' ORDER BY r.old_id)
     FROM id_redirect r JOIN facility f ON f.id = r.new_id WHERE r.old_id IN ('FC000246', 'FC000322') AND r.kind = '統合')
UNION ALL SELECT '数寄屋橋（都営バス）の位置は区内ののりば 0778-04', '35.672744|139.762572',
  (SELECT lat || '|' || lon FROM facility WHERE id = 'FC001223')
UNION ALL SELECT '都営バス GTFS-JP の出典の説明に CC BY 4.0', '1',
  (SELECT count(*) FROM source WHERE id = 'S010612' AND description LIKE '%CC BY 4.0（東京都交通局）%')::text;

-- =====================================================================
-- 2-25. RB（WEB2 の 12/15〜16 夜の取得：選挙ドットコム内ブログの本文・note の一覧・YouTube の一覧・Wayback の前任期の
--   委員会構成と会派構成。data/staging/RB・fixes_RB_20261216.csv。MERGE_REPORT §43）の確かめ。判定は第2版（RV0004）だけ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'RB：新しい活動 26（AC006435〜AC006460）の人と判定ごとの数（第2版だけ・暫定版の判定は無い）',
  'P0002:保留:2,P0016:保留:1,P0016:数える:2,P0020:保留:3,P0020:参考（公務）:1,P0020:数える:1,P0027:保留:9,P0027:数える:4,P0029:保留:3|0',
  (SELECT string_agg(v, ',' ORDER BY v) FROM (SELECT j.person_id || ':' || j.verdict || ':' || count(*) AS v FROM activity_judgment j
     WHERE j.activity_id BETWEEN 'AC006435' AND 'AC006460' AND j.rubric_version_id = 'RV0004' GROUP BY j.person_id, j.verdict) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC006435' AND 'AC006460' AND rubric_version_id NOT IN ('RV0004', 'RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010'))
UNION ALL SELECT 'RB：報告 57（選挙ドットコム 55 はどれも本文〈priv.report_body〉あり・ブログ記事。YouTube 2 は動画・本文なし）',
  'MA0003:動画:2:0|MA0040:ブログ記事:18:18|MA0097:ブログ記事:12:12|MA0120:ブログ記事:17:17|MA0122:ブログ記事:3:3|MA0125:ブログ記事:5:5',
  (SELECT string_agg(v, '|' ORDER BY v) FROM (SELECT r.media_account_id || ':' || r.post_kind || ':' || count(*) || ':' ||
            count(*) FILTER (WHERE EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS v
     FROM activity_report r WHERE r.id BETWEEN 'AR009388' AND 'AR009444' GROUP BY r.media_account_id, r.post_kind) x)
UNION ALL SELECT 'RB：報告の要約は言い換え（15 文字以上の要約に、本文と同じ 15 文字の並びが無い。15 文字未満は記念式典に出席などの短い言い方 4）・活動と報告の公開の文にかぎかっこ・@ が無い', '0|3|0',
  (SELECT count(*) FROM activity_report r JOIN priv.report_body b ON b.activity_report_id = r.id
    WHERE r.id BETWEEN 'AR009388' AND 'AR009444' AND char_length(r.summary) >= 15
      AND EXISTS (SELECT 1 FROM generate_series(1, char_length(r.summary) - 14) i WHERE strpos(b.body, substr(r.summary, i, 15)) > 0)) || '|' ||
  (SELECT count(*) FROM activity_report WHERE id BETWEEN 'AR009388' AND 'AR009444' AND char_length(summary) < 15) || '|' ||
  (SELECT count(*) FROM (SELECT title || COALESCE(place, '') || COALESCE(note, '') || COALESCE(start_text, '') AS t FROM activity WHERE id BETWEEN 'AC006435' AND 'AC006460'
                         UNION ALL SELECT summary || COALESCE(note, '') FROM activity_report WHERE id BETWEEN 'AR009388' AND 'AR009444') x WHERE t ~ '[「」『』@＠]')
UNION ALL SELECT 'RB：選挙ドットコム内ブログの取得の範囲は取り切った（P0027・P0020・P0002・P0016・P0029）', 'MC0016,MC0037,MC0042,MC0043,MC0044,MC0045,MC0046,MC0047|0',
  (SELECT string_agg(id, ',' ORDER BY id) FROM media_collection WHERE media_account_id IN ('MA0120', 'MA0125', 'MA0097', 'MA0040', 'MA0122')) || '|' ||
  (SELECT count(*) FROM media_collection WHERE media_account_id IN ('MA0120', 'MA0125', 'MA0097', 'MA0040', 'MA0122') AND completeness <> '取り切った')
UNION ALL SELECT 'RB：直した既にある活動（AC001794 交通安全対策協議会は 2023-03-28・保留のまま〈12/16 RBK：ほかの議員の同じ協議会と同じ〉／AC000793 京橋消防署の式典は 2026-11-18・数える／AC001505 は保留のまま理由を同じ件かの判断に〈理由に活動の ID は書かない〉）',
  'AC000793:2026-11-18:2026-11-18:数える|AC001505::2026-08-28:保留|AC001794:2023-03-28:2023-03-28:保留|1',
  (SELECT string_agg(a.id || ':' || COALESCE(a.start_earliest::text, '') || ':' || a.start_latest || ':' || j.verdict, '|' ORDER BY a.id)
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0004' WHERE a.id IN ('AC001794', 'AC000793', 'AC001505')) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC001505' AND rubric_version_id = 'RV0004' AND reason LIKE '既に記録した活動と同じものか%2026-03-07 に開いたフォーラム%' AND reason !~ 'AC[0-9]')
UNION ALL SELECT 'RB：未確認事項（解決 9・未解決のまま 2・新しい 3。12/16 R50 で OI0195・OI0218 を解決）',
  'OI0028:解決,OI0029:解決,OI0042:未解決,OI0155:解決,OI0166:解決,OI0175:解決,OI0184:解決,OI0195:解決,OI0198:解決,OI0199:解決,OI0200:解決,OI0218:解決,OI0219:解決,OI0220:未解決',
  (SELECT string_agg(id || ':' || status, ',' ORDER BY id) FROM open_item
    WHERE id IN ('OI0028', 'OI0029', 'OI0042', 'OI0155', 'OI0166', 'OI0175', 'OI0184', 'OI0195', 'OI0198', 'OI0199', 'OI0200', 'OI0218', 'OI0219', 'OI0220'))
UNION ALL SELECT 'RB：note の一覧（P0002 60・P0003 20・P0012 117〈新しいアカウント MA0138〉）と YouTube P0001 の一覧（126 本）：取得の範囲と数（12/16 R50 で note は本文を全部読み、取り切った）',
  'MA0003:一部:画面を読む|MA0059:取り切った:API|MA0090:取り切った:API|MA0090:取り切った:API|MA0138:取り切った:API|MA0040:21|MA0059:20|MA0090:60|MA0138:117|MA0138:P0012:note',
  (SELECT string_agg(media_account_id || ':' || completeness || ':' || method, '|' ORDER BY media_account_id, completeness) FROM media_collection
    WHERE id IN ('MC0036', 'MC0082', 'MC0083', 'MC0084', 'MC0085')) || '|' ||
  (SELECT string_agg(media_account_id || ':' || posts_count, '|' ORDER BY media_account_id) FROM media_snapshot WHERE id BETWEEN 'MS000038' AND 'MS000041') || '|' ||
  (SELECT id || ':' || person_id || ':' || platform FROM media_account WHERE id = 'MA0138')
UNION ALL SELECT 'RB：前任期の会派の役職 47（R0025〜R0071）：出典は会派構成のページの保存記録・幅は所属の幅の中・始めと終わりの幅の順', '47|0|0|0',
  (SELECT count(*) FROM org_role r JOIN source s ON s.id = r.source_id WHERE r.id BETWEEN 'R0025' AND 'R0071' AND s.via = '保存記録' AND s.url LIKE '%kaihakousei.html') || '|' ||
  (SELECT count(*) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id WHERE r.id BETWEEN 'R0025' AND 'R0071'
     AND (r.start_earliest < COALESCE(f.start_earliest, '2019-05-01') OR r.end_latest > COALESCE(f.end_latest, '2023-05-01'))) || '|' ||
  (SELECT count(*) FROM org_role WHERE id BETWEEN 'R0025' AND 'R0071' AND (start_latest > end_earliest OR start_earliest IS NULL OR end_latest IS NULL)) || '|' ||
  (SELECT count(*) FROM org_role WHERE id BETWEEN 'R0025' AND 'R0071' AND end_latest > '2023-05-01')
UNION ALL SELECT 'RB：OI0029 高橋元気の前任期の会派の役職（あたらしい中央 副幹事長・政調会長、かがやき中央 副幹事長。12/16 RBK：幅は版のページの最終更新日で）',
  'O0012:副幹事長:2019-05-27:2020-06-01|O0012:政調会長:2019-05-27:2019-05-27|O0013:副幹事長:2021-05-07:2023-01-23',
  (SELECT string_agg(f.org_id || ':' || r.title || ':' || r.start_latest || ':' || r.end_earliest, '|' ORDER BY f.org_id, r.title)
     FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id WHERE f.person_id = 'P0001' AND r.id BETWEEN 'R0025' AND 'R0071')
UNION ALL SELECT 'RB：前任期の議会運営委員会 14 行（CMM0538〜CMM0551。出典は委員会構成のページの保存記録）・高橋元気は無い（OI0028）', '15|14|0|0',
  (SELECT count(*) FROM committee_member WHERE committee_id = 'CM0003' AND start_latest < '2023-05-01') || '|' ||
  (SELECT count(*) FROM committee_member m JOIN source s ON s.id = m.source_id WHERE m.id BETWEEN 'CMM0538' AND 'CMM0551' AND s.via = '保存記録' AND s.url LIKE '%iinkaikousei.html') || '|' ||
  (SELECT count(*) FROM committee_member WHERE committee_id = 'CM0003' AND person_id = 'P0001' AND start_latest < '2023-05-01') || '|' ||
  (SELECT count(*) FROM committee_member WHERE id BETWEEN 'CMM0538' AND 'CMM0551' AND (start_latest > end_earliest OR end_latest > '2023-05-01'))
UNION ALL SELECT 'RB：Wayback の出典 14（委員会構成 6・会派構成 8）はどれも保存記録・保存の URL・手元のファイルあり', '6|8|14',
  (SELECT count(*) FROM source WHERE id BETWEEN 'S010613' AND 'S010686' AND url LIKE '%iinkaikousei.html') || '|' ||
  (SELECT count(*) FROM source WHERE id BETWEEN 'S010613' AND 'S010686' AND url LIKE '%kaihakousei.html') || '|' ||
  (SELECT count(*) FROM source s JOIN priv.source_local l ON l.source_id = s.id WHERE s.id BETWEEN 'S010613' AND 'S010686' AND s.via = '保存記録'
     AND s.archive_url LIKE 'https://web.archive.org/web/%' AND l.local_path LIKE 'research/_raw/WEB2/web.archive.org/%');

-- =====================================================================
-- 2-26. RBK（§43 RB への検証の指摘 25 件の直し。fixes_RB_20261216.csv を作り直し・RB の staging に行を足した。MERGE_REPORT §44）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'RBK：第2版の判定の理由はどれも です・ます（す。・ん。で終わる）・活動などの ID（英字 2 つ＋数字 6 桁）を書かない', '0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0004' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason ~ '[A-Z]{2}[0-9]{6}')
UNION ALL SELECT 'RBK：交通安全対策協議会・都市整備公社の会議（講演会を除く）は、どの議員も保留（区などが開く会議への出席）', '18|18',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j.verdict = '保留' AND j.reason LIKE '区などが開く審議会%')
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0004'
    WHERE a.title ~ '交通安全対策協議会|都市整備公社' AND a.title !~ '講演会')
UNION ALL SELECT 'RBK：区の担当への確認（AC006451・AC006452・AC006457）は種類の定めが無い保留・防犯カメラの映像の提供（AC006447）は立場が書かれていない保留',
  'AC006447:保留:私的な用事か、地域行|AC006451:保留:この基準に、この種類|AC006452:保留:この基準に、この種類|AC006457:保留:この基準に、この種類',
  (SELECT string_agg(activity_id || ':' || verdict || ':' || left(reason, 10), '|' ORDER BY activity_id) FROM activity_judgment
    WHERE rubric_version_id = 'RV0004' AND activity_id IN ('AC006447', 'AC006451', 'AC006452', 'AC006457'))
UNION ALL SELECT 'RBK：選挙ドットコム内ブログの投稿の出典 284（12/16 R50 で P0025 の 7 を足して 291）はどれも決まった題（本文の書き出しを写さない）・題と本文に同じ 15 文字の並びが無い', '293|293|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title ~ '^選挙ドットコム内ブログの投稿（[^（）]+）$') FROM source
    WHERE url ~ '^https://go2senkyo\.com/seijika/[0-9]+/posts/[0-9]+') || '|' ||
  (SELECT count(*) FROM source s JOIN activity_report r ON r.source_id = s.id JOIN priv.report_body b ON b.activity_report_id = r.id
    WHERE s.url ~ '^https://go2senkyo\.com/seijika/[0-9]+/posts/[0-9]+' AND char_length(s.title) >= 15
      AND EXISTS (SELECT 1 FROM generate_series(1, char_length(s.title) - 14) i WHERE strpos(b.body, substr(s.title, i, 15)) > 0))
UNION ALL SELECT 'RBK：日付の言い方は選挙ドットコムの本文から（AR009428 本日・AR009441 日付の記載あり）・視察の日の幅（AC006450 は代表質問の日まで）・題の日付（AC000793・AC006454）',
  'AR009428:本日|AR009441:日付の記載あり|AC000793:2026-11-18|AC006450:2022-03-01|AC006454:2026-11-03',
  (SELECT string_agg(id || ':' || date_wording, '|' ORDER BY id) FROM activity_report WHERE id IN ('AR009428', 'AR009441')) || '|' ||
  (SELECT string_agg(id || ':' || start_latest, '|' ORDER BY id) FROM activity WHERE id IN ('AC000793', 'AC006450', 'AC006454')
     AND (id = 'AC006450' OR title LIKE '%' || start_latest))
UNION ALL SELECT 'RBK：勝どき橋南詰のバス停（AC006454）にアメブロの記事の報告（AR009445・出典 S010687）', 'AC006454:MA0036:S010687:ameblo.jp',
  (SELECT r.activity_id || ':' || r.media_account_id || ':' || r.source_id || ':' || substring(s.url FROM '//([^/]+)/') FROM activity_report r JOIN source s ON s.id = r.source_id WHERE r.id = 'AR009445')
UNION ALL SELECT 'RBK：前任期の役職・議会運営委員会・所属・改称の幅の根拠の版（fact_source、どれも根拠・会派構成か委員会構成のページの保存記録）',
  'affiliation:34:26|committee_member:29:14|org_lineage:1:1|org_role:91:47|0',
  (SELECT string_agg(target_table || ':' || n || ':' || t, '|' ORDER BY target_table) FROM (SELECT f.target_table, count(*) AS n, count(DISTINCT f.target_id) AS t
     FROM fact_source f JOIN source s ON s.id = f.source_id WHERE f.id >= 'SL003836' AND f.id < 'SL003991' AND s.via = '保存記録' AND s.url ~ '(kaiha|iinkai)kousei\.html$' AND f.role = '根拠'
    GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM fact_source f JOIN source s ON s.id = f.source_id WHERE f.id >= 'SL003836' AND f.id < 'SL003991' AND NOT (s.via = '保存記録' AND s.url ~ '(kaiha|iinkai)kousei\.html$' AND f.role = '根拠'))
UNION ALL SELECT 'RBK：役職が載っている日は会派に属している（役職の始めの最も遅い日 ≧ 所属の始めの最も遅い日・役職の終わりの最も早い日 ≦ 所属の終わりの最も早い日）', '0',
  (SELECT count(*) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id WHERE r.id BETWEEN 'R0025' AND 'R0071'
     AND (r.end_earliest > f.end_earliest OR r.start_latest < f.start_latest))::text
UNION ALL SELECT 'RBK：所属の幅を狭めた（P0020 の新風会の終わり・国民民主党の始まり・P0001 の改称・P0003 の自民の終わり）', 'AF0002:2021-05-07|AF0007:2021-05-07|AF0010:2023-01-23|AF0036:2023-01-23|AF0037:2023-01-23',
  (SELECT string_agg(id || ':' || CASE id WHEN 'AF0002' THEN end_latest WHEN 'AF0007' THEN start_latest WHEN 'AF0010' THEN end_earliest
                                            WHEN 'AF0036' THEN end_earliest ELSE start_earliest END, '|' ORDER BY id)
     FROM affiliation WHERE id IN ('AF0002', 'AF0007', 'AF0010', 'AF0036', 'AF0037'))
UNION ALL SELECT 'RBK：所属の幅を狭めて決まった賛否（P0005 の子どもを守る会への移りが 2022-05-06 までに）', 'D000395:反対:確定|D000396:賛成:確定',
  (SELECT string_agg(decision_id || ':' || choice || ':' || certainty, '|' ORDER BY decision_id) FROM v_person_vote WHERE person_id = 'P0005' AND decision_id IN ('D000395', 'D000396'))
UNION ALL SELECT 'RBK：一覧の出典の URL は人が見るページ（API の URL・題の API は 0）・未確認事項に句点の重なりが無い・OI0195 は本人HP を読んだ後の文', '0|0|未調査:0',
  (SELECT count(*) FROM source WHERE id >= 'S010613' AND (url ~ '/api/' OR title ~ 'API')) || '|' ||
  (SELECT count(*) FROM open_item WHERE how_to_resolve LIKE '%。。%' OR question LIKE '%。。%') || '|' ||
  (SELECT reason || ':' || (strpos(question || how_to_resolve, 'AI では取らない') + strpos(question, '（yukihoz.tokyo）は読んでいない')) FROM open_item WHERE id = 'OI0195')
UNION ALL SELECT 'RBK：YouTube の数の書き方（動画のタブの 126 本のうち公開の日が分かるのは 7 本・フィードの 8 本はライブ配信など）', '3',
  (SELECT (count(*) FILTER (WHERE id = 'MC0085' AND note LIKE '%うち 7本が動画のタブの 126本にあり、8本はライブ配信など%'))
        + (SELECT count(*) FROM open_item WHERE id = 'OI0042' AND question LIKE '%そのうち公開の日が分かるのは 7本だけ%')
        + (SELECT count(*) FROM source WHERE id = 'S010670' AND note LIKE '%うち 7本が動画のタブの 126本にあり%') FROM media_collection)::text
UNION ALL SELECT 'RBK：残り：報告の要約のかぎ括弧 519・X の本文と同じ 15 文字の並びがある要約 320 は、12/16 R46 で言い換えた（2-27。12/16 R46K：「」 は 0、『』 は一覧の項目・見出しの名前だけ、本文と同じ並びは NFKC でそろえて 2-28 で見る）', '0',
  (SELECT count(*)::text FROM activity_report WHERE summary ~ '「');
-- =====================================================================
-- 2-27. R46（§45-5 の残り：出典と公開の文の API の言葉・報告の要約の言い換え・二瓶文徳の 2 行。
--   fixes_R46_20261216.csv・data/staging/R46。MERGE_REPORT §46）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'R46：報告の要約に「」“” が無い・言い換えた行はどれも です・ます（12/16 R46K：本文と同じ 15 文字の並びは 2-28 で NFKC にそろえて見る。です・ます は R46 の 839 と R46K で言い換えた前の書き方の 20。12/16 R50K で AR001973 を本文の地名を写さない言い換えにして 858）', '0|857',
  (SELECT count(*) FROM activity_report WHERE summary ~ '[「」“”]') || '|' ||
  (SELECT count(*) FROM activity_report WHERE summary ~ '(です|ます)(（[^）]*）)?。$')
UNION ALL SELECT 'R46：公開の文（pub・site の文の列）に取り方の言葉（API・API の URL・wp-json など）が無い（列挙の値 source.via・media_collection.method を除く）', '0',
  (SELECT count(*)::text FROM how_words)
UNION ALL SELECT 'R46：列挙の値の API は作業用 DB にだけ残す（source.via 630・media_collection.method 27。12/16 R46K から、この 2 列は公開の SQLite に入れない。checks_sqlite で 0 を確かめる）', '1368|636',
  (SELECT count(*) FROM source WHERE via = 'API') || '|' || (SELECT count(*) FROM media_collection WHERE method = 'API')
UNION ALL SELECT 'R46：選挙ドットコム内ブログの一覧の出典 13（12/9 からの 12 と §44 #23 の S010665）は人が見る一覧のページ（go2senkyo.com/seijika/<番号>/posts）・決まった題', '13|13',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE url ~ '^https://go2senkyo\.com/seijika/[0-9]+/posts$' AND title ~ '^選挙ドットコム内ブログ \S+ 投稿の一覧（[^（）]+）$')
     FROM source WHERE id IN ('S000049', 'S001887', 'S002291', 'S002304', 'S002813', 'S002822', 'S002995', 'S002996', 'S002998',
                              'S002999', 'S003000', 'S003001', 'S010665'))
UNION ALL SELECT 'R46：URL を人が見るページにした出典 24（12/16 R46K でサイトマップの 3 を足して 27）の、取った時の URL は非公開の source_local の注だけ（公開の URL と同じ文は無い）', '0|27',
  (SELECT count(*) FROM source s JOIN priv.source_local l ON l.source_id = s.id WHERE l.note LIKE '%取得した URL ' || s.url || '（%') || '|' ||
  (SELECT count(*) FROM priv.source_local WHERE note LIKE '%（公開の出典は人が見るページ）%')
UNION ALL SELECT 'R46：二瓶文徳は P0035 の 1 行（P0045 は id_redirect の統合）・立候補 2（2019 当選・2023 落選）・態度表明 4（12/29 B49 で平成30年度決算の中央未来会議）・請願の紹介 1・OI0002 は解決',
  '0|P0035:統合|E2019:当選,E2023:落選|4|1|0|解決',
  (SELECT count(*) FROM person WHERE id = 'P0045') || '|' ||
  (SELECT new_id || ':' || kind FROM id_redirect WHERE old_id = 'P0045') || '|' ||
  (SELECT string_agg(election_id || ':' || result, ',' ORDER BY election_id) FROM candidacy WHERE person_id = 'P0035') || '|' ||
  (SELECT count(*) FROM faction_stance WHERE speaker_person_id = 'P0035') || '|' ||
  (SELECT count(*) FROM petition_introducer WHERE person_id = 'P0035') || '|' ||
  ((SELECT count(*) FROM candidacy WHERE person_id = 'P0045') + (SELECT count(*) FROM faction_stance WHERE speaker_person_id = 'P0045')
   + (SELECT count(*) FROM petition_introducer WHERE person_id = 'P0045') + (SELECT count(*) FROM fact_source WHERE target_id = 'P0045')) || '|' ||
  (SELECT status FROM open_item WHERE id = 'OI0002');

-- =====================================================================
-- 2-28. R46K（§46 への検証の指摘の直し：要約の写しを NFKC で見る・固有の名前・取り方の言葉・二瓶文徳・出典の題。
--   fixes_R46K_20261216.csv・data/staging/R46K。MERGE_REPORT §47）
--   要約の写し：要約と本文（priv.report_body）を NFKC でそろえ空白を除き、要約の 15 文字の並びが本文にあるかを見る。
--   ただし固有の名前（活動の題・出典の題・一覧の 『』 の名前に 6 文字以上で出てくる部分と、下の proper_names）に重なる文字は並びに数えない。
--   本文の無い行（ブログ・サイトの記事）は、保存物と比べる data/staging/R46K/scripts/check_summary_copy.py で見る（名前の一覧はここを読む）
-- =====================================================================
CREATE TEMP TABLE proper_names (name text PRIMARY KEY) ON COMMIT DROP;
-- proper_names:begin（行事・施設・団体の正式な名前。空白は書かない＝比べる時に空白を除くため）
INSERT INTO proper_names VALUES
  ('ミツバチプロジェクト'),
  ('子ども子育て・高齢者対策特別委員会'),
  ('中央区ラジオ体操連盟'),
  ('中央区交通安全対策協議会'),
  ('中央区区民文教委員会'),
  ('中央区環境衛生協会'),
  ('中央区立総合スポーツセンター'),
  ('中央区観光情報センター'),
  ('中央区身体障害者福祉団体連合会'),
  ('中央区都市整備公社'),
  ('中央区都市計画審議会'),
  ('中央区防災会議'),
  ('中央区食品衛生協会'),
  ('久松小学校校友会'),
  ('令和7年度臨港消防団ポンプ操法大会'),
  ('原水爆禁止世界大会'),
  ('可搬ポンプ操法大会'),
  ('合同新年賀詞交歓会'),
  ('少年少女スポーツフェスティバル'),
  ('日本橋中学校吹奏楽部'),
  ('明治大学雄弁部'),
  ('晴海五丁目ターミナル'),
  ('晴海西小中学校防災拠点運営委員会'),
  ('東京青年会議所中央区委員会'),
  ('浜町二丁目西部町会'),
  ('消防ポンプ操法大会'),
  ('湊三丁目町会'),
  ('わんぱく相撲中央区大会'),
  ('笠間稲荷神社東京別社'),
  ('第80回中央区柔道大会'),
  ('築地7丁目サマーフェスティバル'),
  ('築地川アメニティ整備構想'),
  ('身体障害者福祉団体連合会'),
  ('身体障がい者福祉団体連合会'),
  ('自民党東京都連青年部局'),
  ('親子防災フェスティバル'),
  ('足立区梅田地域学習センター'),
  ('連続学習講演会'),
  ('日本橋五の部地区委員会'),
  ('防災拠点運営委員会'),
  ('ハルミ・ハロウィンフェスタ2025'),
  ('都心・臨海地下鉄新線推進大会'),
  ('都心・臨海地下鉄新線整備促進議員連盟'),
  ('地下鉄新線整備促進議員連盟'),
  ('デジタルアトラクションコーナー'),
  ('高齢者みんな健康プロジェクト'),
  ('子育てネウボラ'),
  ('晴海TOBUストア'),
  ('ムーンアイランドタワー'),
  ('勝どきTOKYOタワーズ'),
  ('勝どき6丁目アパート'),
  ('晴海まちづくり協議会'),
  ('エスコンフィールドHOKKAIDO'),
  ('都立江東特別支援学校'),
  ('都立墨東特別支援学校'),
  ('ビーコンタワーレジデンス'),
  ('中央区大江戸まつり盆踊り大会'),
  ('中央区大江戸まつり盆おどり大会'),
  ('選挙制度改革プロジェクトチーム'),
  ('関東若手議員の会'),
  ('子ども・教育環境整備対策特別委員会'),
  ('東京オリンピック・パラリンピック対策特別委員会'),
  ('地域活性化対策特別委員会'),
  ('防災等安全対策特別委員会'),
  ('アクセプト・インターナショナル'),
  ('マーケティングアドバイザー'),
  ('AIAInursery日本橋浜町'),
  ('ボールルームダンス全日本選手権'),
  ('箱崎チャリティフリーマーケット'),
  ('箱崎町チャリティフリーマーケット'),
  ('日本橋地域ルネッサンス100年計画委員会'),
  ('StartupJAPAN2024'),
  ('HAMACHOSportsFestival'),
  ('RoofParkFes&Walk'),
  ('東京都歯科医師連盟日本橋支部'),
  ('HAMACHOHOTEL'),
  ('中央区保護司会日本橋分区'),
  ('東京シティエアターミナル'),
  ('中央区交通安全のつどい'),
  ('総合震災消防訓練'),
  ('知的障害者生活支援施設レインボーハウス明石'),
  ('知的障がい者生活支援施設レインボーハウス明石'),
  ('一般財団法人GovTech東京'),
  ('東京電力廃炉資料館'),
  ('東日本大震災・原子力災害伝承館'),
  ('国立水俣病総合研究センター'),
  ('新年こども羽根つき大会'),
  ('日本外来小児科学会'),
  ('日本公衆衛生学会総会'),
  ('札幌コンベンションセンター'),
  ('晴海西小学校第二校舎建設準備協議会'),
  ('日本橋人形町三丁目西町会'),
  ('政策サイクル推進地方議会フォーラム'),
  ('わかもののまちサミット'),
  ('TOKYOモニュメント'),
  ('GINZASKYWALK2024'),
  ('東京都オープンデータコミュニティ'),
  ('晴海地区まちづくり協議会'),
  ('CodeforJapanSummit2026'),
  ('東銀座まちづくり推進協議会'),
  ('せんだい311メモリアル交流館'),
  ('板橋区子ども家庭総合支援センター'),
  ('中央区子どもフェスティバル'),
  ('臨港消防署月島出張所'),
  ('全国市議会議員共済会'),
  ('臨港消防懇話会'),
  ('東京臨港防火防災協会'),
  ('合同新年祝賀懇親会'),
  ('岡山市北長瀬未来ふれあい総合公園'),
  ('PARKVILLAGE'),
  ('第130回代議員会'),
  ('足立区新田学園'),
  ('全国政策研究集会'),
  ('社会を明るくする運動in中央区'),
  ('まん延防止等重点措置'),
  ('政策研究大学院大学');
-- proper_names:end
CREATE FUNCTION pg_temp.copy_run(s text, body text, allow text[]) RETURNS text LANGUAGE plpgsql AS $f$
DECLARE n int := char_length(s); m boolean[]; i int; j int; L int; w text; hit boolean := false;
BEGIN
  IF n < 15 OR body IS NULL THEN RETURN NULL; END IF;
  FOR i IN 1..n - 14 LOOP                              -- 名前を除く前に並びがあるか（無ければすぐ終わる）
    IF strpos(body, substr(s, i, 15)) > 0 THEN hit := true; EXIT; END IF;
  END LOOP;
  IF NOT hit THEN RETURN NULL; END IF;
  m := array_fill(false, ARRAY[n]);
  FOR i IN 1..n - 5 LOOP                               -- 名前に重なる文字（6 文字以上の一部）に印
    FOR L IN REVERSE n - i + 1..6 LOOP
      w := substr(s, i, L);
      IF EXISTS (SELECT 1 FROM unnest(allow) a WHERE strpos(a, w) > 0) THEN
        FOR j IN i..i + L - 1 LOOP m[j] := true; END LOOP;
        EXIT;
      END IF;
    END LOOP;
  END LOOP;
  FOR i IN 1..n - 14 LOOP
    IF strpos(body, substr(s, i, 15)) > 0 AND NOT (true = ANY (m[i:i + 14])) THEN RETURN substr(s, i, 15); END IF;
  END LOOP;
  RETURN NULL;
END $f$;
CREATE TEMP TABLE summary_copy ON COMMIT DROP AS
SELECT r.id, pg_temp.copy_run(regexp_replace(normalize(r.summary, NFKC), '\s', '', 'g'), regexp_replace(normalize(b.body, NFKC), '\s', '', 'g'),
         ARRAY[regexp_replace(normalize(a.title, NFKC), '\s', '', 'g'), regexp_replace(normalize(s.title, NFKC), '\s', '', 'g'),
               COALESCE(regexp_replace(normalize(substring(r.summary from '『([^『』]+)』の(?:項目|見出し)があります。$'), NFKC), '\s', '', 'g'), '')]
         || (SELECT array_agg(regexp_replace(normalize(name, NFKC), '\s', '', 'g')) FROM proper_names)) AS run
  FROM activity_report r JOIN priv.report_body b ON b.activity_report_id = r.id
  JOIN activity a ON a.id = r.activity_id JOIN source s ON s.id = r.source_id;

INSERT INTO chk (name, expected, actual)
SELECT 'R46K：報告の要約に本文（priv.report_body）と同じ 15 文字の並びが無い（NFKC でそろえ空白を除く。固有の名前に重なる文字は数えない）', '0',
  (SELECT count(*)::text FROM summary_copy WHERE run IS NOT NULL)
UNION ALL SELECT 'R46K：要約の 『』 は一覧の項目・見出しの名前（本人の記載）の 1 か所だけ（「…に『名前』の項目があります。」）・その数', '0|258',
  (SELECT count(*) FROM activity_report WHERE summary ~ '[『』]' AND summary !~ '^[^『』「」]*『[^『』「」]+』の(項目|見出し)があります。$') || '|' ||
  (SELECT count(*) FROM activity_report WHERE summary ~ '『')
UNION ALL SELECT 'R46K：R46 で言い換えた固有の名前を戻した（中央区身体障害者福祉団体連合会・エスコンフィールドHOKKAIDO・東京シティエアターミナル・GINZA SKY WALK 2024）・足した事実（日本ハム・T-CAT・東京高速道路の上を歩く銀座の催し）が無い',
  '5|0',
  (SELECT count(*) FROM activity_report WHERE id IN ('AR008387', 'AR008417', 'AR002302', 'AR004398', 'AR007169')
      AND summary ~ '中央区身体障害者福祉団体連合会|エスコンフィールドHOKKAIDO|東京シティエアターミナル|GINZA SKY WALK 2024') || '|' ||
  (SELECT count(*) FROM activity_report WHERE id IN ('AR002302', 'AR004398', 'AR007169') AND summary ~ '日本ハム|T-CAT|上を歩く')
UNION ALL SELECT 'R46K：出典にサイトマップの URL が無い・サイトのトップを指す出典の題に「投稿の一覧」が無い', '0|0',
  (SELECT count(*) FROM source WHERE url ~* 'sitemap|\.xml$') || '|' ||
  (SELECT count(*) FROM source WHERE title ~ '投稿の一覧' AND url ~ '^https?://[^/]+/?$')
UNION ALL SELECT 'R46K：二瓶文徳（P0035）の会議録の表記が person_name にある・態度表明の注に「確かめ待ち」が無い・OI0005 に前任期の数の見なし', '二瓶 文徳:公的記録の表記|0|1',
  (SELECT string_agg(name || ':' || kind, ',') FROM person_name WHERE person_id = 'P0035') || '|' ||
  (SELECT count(*) FROM faction_stance WHERE speaker_person_id = 'P0035' AND note LIKE '%確かめ待ち%') || '|' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0005' AND how_to_resolve LIKE '%2019 年の当選で在職と見なしている%');

-- =====================================================================
-- 2-29. R49（運営者 12/16 09:36 の判断：AC006447 は保留のまま・議長の公務を数える。data/staging/R49・fixes_R49_20261216.csv。MERGE_REPORT §49）
--   活動の数え方の第3版（RV0005）を足した。第2版（RV0004）の判定・本文はそのまま残す（本文の頭に置き換えの一文だけ）。
--   議長の在任期間は本会議の議長選挙の会議録（M0016・M0112・M0217・M0335・M0388）から。式典などで既に数えているものはそのまま。副議長は含めない
-- =====================================================================
CREATE TEMP TABLE chair_term (person_id text, s date, e date) ON COMMIT DROP;
INSERT INTO chair_term VALUES ('P0022', '2019-05-28', '2021-05-31'), ('P0023', '2021-05-31', '2023-04-30'), ('P0025', '2023-05-26', '2025-05-30'),
                              ('P0028', '2025-05-30', '2026-05-29'), ('P0027', '2026-05-29', '9999-12-31');
INSERT INTO chk (name, expected, actual)
SELECT 'R49：第3版の行（案・第2版を置き換え）と、第2版の本文の頭の置き換えの一文・第2版の本文に議長の公務の決まりが無い',
  'RV0005|暫定版 第3版（2026年12月）|案|RV0004|# 議会の外の活動の数え方（暫定版 第3版・2026年12月）|1|0',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0004' AND body LIKE E'%\n\nこの版は、暫定版 第3版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0004' AND body LIKE '%議長として行った公務%')
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0005')
UNION ALL SELECT 'R49：第3版の判定は活動1つに1行（第2版と同じ活動・同じ人）・第2版の判定の数は変わらない（12/16 R50 の新しい活動 22〈R50K で 21〉と 12/16 B8 の 808・B8K の 3・12/17 B9 の 32・12/17 B10 の 95・12/17 B11 の 45 は第3版の判定だけ。12/18 B12 で AC007326 をまとめて 7,463。12/18 B14 の 327 は第5版の判定だけで、第3版の判定の無い活動は 327。12/18 B16 の 300 も第5版の判定だけで 627）', '7463|8904|1441|1003|6460',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0005') || '|' ||
          (SELECT count(*) FROM activity) || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0005')) || '|' ||
          (SELECT count(*) FROM activity_judgment j5 WHERE j5.rubric_version_id = 'RV0005' AND NOT EXISTS (SELECT 1 FROM activity_judgment j4
             WHERE j4.rubric_version_id = 'RV0004' AND j4.activity_id = j5.activity_id AND j4.person_id = j5.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0004'))
UNION ALL SELECT 'R49：第2版と第3版で判定か理由が違う行は 5 つだけ（議長の公務 4 は参考（公務）→数える、AC006447 は保留のまま理由に運営者の判断）。活動の種類は元のまま。12/16 R50 で本文を読んで第3版だけ直した 2（AC001752 は開いた日が分かり数える、AC003321 は出席が分かり種類の定めが無い保留）を足した。12/16 R50K で AC001479 は出典が題名と日付だけなので第3版を保留に。12/16 B8 で AC001526 は X に開いたとの報告があるので第3版を数えるに',
  'AC001479:数える>保留:要望活動,AC001526:数えない>数える:区政報告会・タウンミーティング,AC001752:保留>数える:区政報告会・タウンミーティング,AC003321:保留>保留:その他,AC006391:参考（公務）>数える:その他,AC006394:参考（公務）>数える:その他,AC006406:参考（公務）>数える:公務の視察・見学,AC006422:参考（公務）>数える:その他,AC006447:保留>保留:その他',
  (SELECT string_agg(j5.activity_id || ':' || j4.verdict || '>' || j5.verdict || ':' || a.kind, ',' ORDER BY j5.activity_id)
     FROM activity_judgment j5 JOIN activity_judgment j4 ON j4.activity_id = j5.activity_id AND j4.person_id = j5.person_id AND j4.rubric_version_id = 'RV0004'
     JOIN activity a ON a.id = j5.activity_id
    WHERE j5.rubric_version_id = 'RV0005' AND (j4.verdict IS DISTINCT FROM j5.verdict OR j4.reason IS DISTINCT FROM j5.reason))
UNION ALL SELECT 'R49：第3版の判定ごとの数（第2版から参考（公務）4 を数えるに。12/16 R50 で新しい活動 22〈数える 2・保留 15・数えない 5〉と AC001752 の保留→数える。12/16 R50K で AC006462〈数える〉をまとめ、AC006464・AC006465 を保留→数える、AC001479 を数える→保留。12/16 B8 で新しい活動 808〈数える 378・保留 353・数えない 59・参考（公務）13・参考（本業）5〉と AC001526 の数えない→数える。12/16 B8K で同じ日の数えない 41→数える、分けた 3 を数える、保留→数える 1・数える→保留 7。12/17 B9 で新しい活動 32〈数える 5・保留 19・参考（公務）1・参考（本業）7〉。12/17 B10 で新しい活動 95〈数える 35・保留 52・数えない 4・参考（公務）1・参考（本業）3〉。12/17 B11 で新しい活動 45〈数える 13・保留 24・数えない 2・参考（公務）1・参考（本業）5〉。12/18 B12 で保留の AC007326 をまとめた）', '保留:2575,参考（公務）:91,参考（本業）:220,数えない:383,数える:4194',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' GROUP BY 1) x)
UNION ALL SELECT 'R49：第3版で数えた数（人ごと。第2版から P0027 50→54、計 3,716→3,720。12/16 R50 で P0012 133→135・P0025 58→59、計 3,723。12/16 R50K で P0012 135→136・P0005 196→195、計 3,723。12/16 B8 で P0025 59→180・P0026 4→27・P0027 54→178・P0029 0→101・P0030 81→91、計 4,102。12/16 B8K で P0025 199・P0026 29・P0027 194・P0029 104・P0030 90、計 4,141。12/17 B9 で P0030 90→95、計 4,146。12/17 B10 で P0027 194→214・P0030 95→110、計 4,181。12/17 B11 で P0027 214→219・P0030 110→118、計 4,194）',
  'P0001:299,P0002:94,P0003:943,P0004:101,P0005:195,P0006:189,P0008:249,P0009:39,P0010:59,P0011:110,P0012:136,P0013:357,P0014:52,P0015:34,P0016:208,P0017:111,P0018:28,P0019:166,P0020:4,P0021:130,P0024:15,P0025:199,P0026:29,P0027:219,P0028:6,P0029:104,P0030:118|4194',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'R49：議長の公務 4 件の理由（決まった文＋補足。改めた日は書かない・補足に「議長として」を重ねない）',
  'AC006391:議長の在任中に議長として行った公務のため、件数に含めています。特別区議会議長会への出席です。|'
  'AC006394:議長の在任中に議長として行った公務のため、件数に含めています。23区の議長で構成する清掃の組合議会の委員会です。|'
  'AC006406:議長の在任中に議長として行った公務のため、件数に含めています。特別区議会議長会の視察です。|'
  'AC006422:議長の在任中に議長として行った公務のため、件数に含めています。23区の議長の会への出席です。',
  (SELECT string_agg(activity_id || ':' || reason, '|' ORDER BY activity_id) FROM activity_judgment
    WHERE rubric_version_id = 'RV0005' AND activity_id IN ('AC006391', 'AC006394', 'AC006406', 'AC006422'))
UNION ALL SELECT 'R49：理由に日付の注は AC006447 の運営者の判断の 1 つだけ（「改めています」は 0）・「議長として」が 1 つの理由に 2 回は 0', '1|0|0',
  (SELECT count(*) FILTER (WHERE reason LIKE '%2026年12月%') || '|' || count(*) FILTER (WHERE reason LIKE '%改めています%') || '|' ||
          count(*) FILTER (WHERE reason LIKE '%議長として%議長として%')
     FROM activity_judgment WHERE rubric_version_id IN ('RV0004', 'RV0005'))
UNION ALL SELECT 'R49：第3版の理由はどれも です・ます（す。・ん。で終わる）', '0',
  (SELECT count(*)::text FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND reason IS NOT NULL AND reason !~ '(す|ん)。$')
UNION ALL SELECT 'R49：第3版で議長の在任中の行に参考（公務）が無い（5 人。議長の公務は数える）・議長でない人の行に「議長として行った公務」の理由が無い（12/16 B8 の 7〈P0025 の柏学園の視察・後期高齢者医療広域連合議会 2、P0027 の委員会の視察 3・他の市議会の視察の受け入れ・議会運営委員会の視察〉は、委員会・組合議会の公務で、議長として行ったと本人の発信に無いので参考（公務）のまま。2-34 で ID を見る）', '7|0',
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id JOIN chair_term c ON c.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0005' AND j.verdict = '参考（公務）'
      AND COALESCE(a.start_latest, a.start_earliest) >= c.s AND COALESCE(a.start_earliest, a.start_latest) <= c.e) || '|' ||
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.reason LIKE '%議長として行った公務%' AND NOT EXISTS (SELECT 1 FROM chair_term c WHERE c.person_id = j.person_id
      AND COALESCE(a.start_latest, a.start_earliest) >= c.s AND COALESCE(a.start_earliest, a.start_latest) <= c.e))
UNION ALL SELECT 'R49：第3版の本文に議長の公務を数える決まり（前書き・判定の区分・数える活動の種類の後の段落・数えないもの）・副議長は含まない・種類は元のまま。「数える活動の種類」の項目にはしない',
  '1|1|1|1|1|1|0',
  (SELECT (body LIKE '%第3版（2026年12月16日）で、議長が議長として行った公務を数えるように改めました%')::int || '|' ||
          (body LIKE '%- 参考（公務）：議会の公務です。件数に含めず、参考として別に集計しています。ただし、議長が議長として行った公務は数えます%')::int || '|' ||
          (body LIKE E'%\n\n議長が議長の在任中に議長として行った公務%は、活動の種類にかかわらず数えます。%')::int || '|' ||
          (body LIKE '%委員会の行政視察など（行政視察などは、参考（公務）として別に集計しています）。ただし、議長が議長として行った公務は数えます%')::int || '|' ||
          (body LIKE '%副議長の公務は含みません。%')::int || '|' ||
          (body LIKE '%元の種類（その他、公務の視察・見学など）のまま掲載しています。%')::int || '|' ||
          (body LIKE E'%\n- 議長の公務%')::int
     FROM rubric_version WHERE id = 'RV0005')
UNION ALL SELECT 'R49：AC006447（2022-04-01 の防犯カメラの映像の提供）は第3版でも保留・理由に運営者の判断（第2版の理由はそのまま）', 'AC006447:保留:1|0',
  (SELECT activity_id || ':' || verdict || ':' || (reason LIKE '%2026年12月16日に、運営者の判断で保留のままとしています。')::int
     FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id = 'AC006447') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0004' AND activity_id = 'AC006447' AND reason LIKE '%運営者の判断%');

-- =====================================================================
-- 2-30. R50（WEB3 の 12/16 朝の取得：note 3 人〈P0012 117・P0002 60・P0003 20〉と選挙ドットコム内ブログ P0025 47 の本文、
--   P0005 の goo blog の前任期の記事一覧の一部〈46〜70・100 ページ〉、P0001 の選挙ドットコム内ブログの古い投稿の有無、P0012 の本人HP。
--   data/staging/R50・fixes_R50_20261216.csv。MERGE_REPORT §50）の確かめ。判定は第3版（RV0005）だけ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'R50：新しい活動 22（AC006461〜AC006482。12/16 R50K で AC006462 を AC004869 にまとめて 21、AC006464・AC006465 を数えるに）の人・第3版の判定ごとの数・第3版のほかの判定が無い・出典と参加と本文のある報告が無い活動',
  'P0002:保留:3,P0002:数えない:5,P0003:保留:1,P0012:保留:9,P0012:数える:3|0|0',
  (SELECT string_agg(person_id || ':' || verdict || ':' || n, ',' ORDER BY person_id, verdict) FROM (
     SELECT j.person_id, j.verdict, count(*) AS n FROM activity_judgment j
      WHERE j.activity_id BETWEEN 'AC006461' AND 'AC006482' AND j.rubric_version_id = 'RV0005' GROUP BY 1, 2) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC006461' AND 'AC006482' AND rubric_version_id NOT IN ('RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010')) || '|' ||
  (SELECT count(*) FROM activity a WHERE a.id BETWEEN 'AC006461' AND 'AC006482'
      AND (a.source_id IS NULL OR NOT EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id)
           OR NOT EXISTS (SELECT 1 FROM activity_report r JOIN priv.report_body b ON b.activity_report_id = r.id WHERE r.activity_id = a.id)))
UNION ALL SELECT 'R50：第3版で数えた数（本文を読んだ 4 人。P0012 133→135〈まちづくり協議会 2024-04-30・要望書の提出 2023-08-29〉・P0025 58→59〈区政報告会 2023-03-17〉・P0002 94・P0003 943 は変わらない。12/16 R50K で P0012 135→136〈要望書の提出は調査と同じ件 −1、日付が以前だけの区民相談 2 を数える +2〉。12/16 B8 で P0025 59→180〈X の 2023-05-01〜2025-02-24〉。12/16 B8K で P0025 199）',
  'P0002:94,P0003:943,P0012:136,P0025:199',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える'
        AND person_id IN ('P0002', 'P0003', 'P0012', 'P0025') GROUP BY 1) x)
UNION ALL SELECT 'R50：新しく数えた日の決まった 2（AC006461・AC001752。12/16 R50K で AC006462 はまとめた。幅のある行は 2-31）は、同じ人の同じ日に数える活動がほかに無い（数える活動は 1 人 1 日 1 件）', '0',
  (SELECT count(*)::text FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id IN ('AC006461', 'AC001752')
      AND EXISTS (SELECT 1 FROM activity a2 JOIN activity_judgment j2 ON j2.activity_id = a2.id AND j2.rubric_version_id = 'RV0005' AND j2.verdict = '数える'
                   WHERE j2.person_id = j.person_id AND a2.id <> a.id AND a2.start_earliest = a2.start_latest AND a2.start_earliest = a.start_earliest))
UNION ALL SELECT 'R50：本文を読んだ 4 つのアカウント（MA0138・MA0090・MA0059・MA0108）の報告：数・本文が無い報告・note に本文を読んだが無い報告（P0003 10・P0002 22〈前から 5〉・P0025 29〈前から 22〉・P0012 30）',
  'MA0059:10:0:0|MA0090:22:0:0|MA0108:29:0:0|MA0138:30:0:0',
  (SELECT string_agg(v, '|' ORDER BY v) FROM (
     SELECT r.media_account_id || ':' || count(*) || ':' || count(*) FILTER (WHERE b.activity_report_id IS NULL) || ':' ||
            count(*) FILTER (WHERE COALESCE(r.note, '') NOT LIKE '%本文%読んだ%') AS v
       FROM activity_report r LEFT JOIN priv.report_body b ON b.activity_report_id = r.id
      WHERE r.media_account_id IN ('MA0138', 'MA0090', 'MA0059', 'MA0108') GROUP BY r.media_account_id) x)
UNION ALL SELECT 'R50：新しい報告 64（AR009446〜AR009509）の要約：本文と同じ 15 文字の並び（2-28 の見方）・かぎ括弧・です・ます が無い',
  '64|0|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM summary_copy c WHERE c.id = r.id AND c.run IS NOT NULL)) || '|' ||
          count(*) FILTER (WHERE r.summary ~ '[「」『』“”]') || '|' || count(*) FILTER (WHERE r.summary ~ '(です|ます)(（[^）]*）)?。$')
     FROM activity_report r WHERE r.id BETWEEN 'AR009446' AND 'AR009509')
UNION ALL SELECT 'R50：本文を足した前からの報告 27（P0002 5・P0025 22）の要約に本文と同じ 15 文字の並びが無い（2-28 の見方）', '27|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM summary_copy c WHERE c.id = r.id AND c.run IS NOT NULL))
     FROM activity_report r WHERE r.id < 'AR009446' AND r.media_account_id IN ('MA0090', 'MA0108') AND r.note = '本文を読んだ'
      AND EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))
UNION ALL SELECT 'R50：足した行と直した行の公開の文に、取り方の言葉（2-27 の言葉と Wayback・保存記録の仕組み・応答の番号・投稿の番号）が無い', '0',
  (SELECT count(*)::text FROM (
     SELECT title || ' ' || COALESCE(note, '') || ' ' || COALESCE(description, '') || ' ' || COALESCE(published_text, '') AS t FROM source WHERE id BETWEEN 'S010688' AND 'S010747'
     UNION ALL SELECT title || ' ' || COALESCE(place, '') || ' ' || COALESCE(note, '') || ' ' || COALESCE(start_text, '') || ' ' || COALESCE(end_text, '') FROM activity
      WHERE id BETWEEN 'AC006461' AND 'AC006482' OR id IN ('AC001752', 'AC001380', 'AC003010', 'AC003011', 'AC003145', 'AC004869')
     UNION ALL SELECT summary || ' ' || COALESCE(note, '') FROM activity_report WHERE id BETWEEN 'AR009446' AND 'AR009509' OR id = 'AR001964'
     UNION ALL SELECT COALESCE(reason, '') FROM activity_judgment WHERE id BETWEEN 'AJ018962' AND 'AJ018983' OR (rubric_version_id = 'RV0005' AND activity_id IN ('AC001752', 'AC003321'))
     UNION ALL SELECT COALESCE(note, '') FROM media_collection WHERE id IN ('MC0005', 'MC0008', 'MC0031', 'MC0035', 'MC0040', 'MC0050', 'MC0082', 'MC0083', 'MC0084', 'MC0086', 'MC0087', 'MC0088')
     UNION ALL SELECT COALESCE(note, '') FROM media_account WHERE id IN ('MA0008', 'MA0059', 'MA0090', 'MA0108', 'MA0127', 'MA0138')
     UNION ALL SELECT question || ' ' || COALESCE(how_to_resolve, '') FROM open_item WHERE id IN ('OI0040', 'OI0174', 'OI0176', 'OI0180', 'OI0195', 'OI0218')) x
    WHERE t ~* '(^|[^A-Za-z])API([^A-Za-z]|$)|/api/|wp-json|(^|[^A-Za-z])RSS([^A-Za-z]|$)|フィード(?!バック)|sitemap|サイトマップ|lastmod|robots|クロー[ラ]|wayback|web\.archive|arcv|(^|[^0-9])(403|404|429)([^0-9]|$)|ログインなし|投稿 ?ID|(^|[^A-Za-z])id [0-9]+|posts/[0-9]+|S-[A-Z0-9]+-[0-9]')
UNION ALL SELECT 'R50：取得の範囲（note 3・選挙ドットコム内ブログ P0025・本人HP P0012・P0001 の古い投稿は取り切った。P0005 の goo blog の前任期は読んだ所と読んでいない所に分けた）',
  'MC0008:取り切った:画面を読む|MC0035:取り切った|MC0040:取り切った|MC0050:取り切った:画面を読む|MC0082:取り切った|MC0083:取り切った|MC0084:取り切った|'
  'MA0079:2019-04-21〜2020-10-15:未取得,2020-10-16〜2020-10-24:一部,2020-10-25〜2022-03-03:未取得,2022-03-04〜2023-04-30:一部,2023-05-01〜2025-08-12:一部|0',
  (SELECT string_agg(id || ':' || completeness || CASE WHEN id IN ('MC0008', 'MC0050') THEN ':' || method ELSE '' END, '|' ORDER BY id)
     FROM media_collection WHERE id IN ('MC0008', 'MC0035', 'MC0040', 'MC0050', 'MC0082', 'MC0083', 'MC0084')) || '|MA0079:' ||
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY from_date) FROM media_collection WHERE media_account_id = 'MA0079') || '|' ||
  (SELECT count(*) FROM media_collection m1 JOIN media_collection m2 ON m2.media_account_id = m1.media_account_id AND m2.id <> m1.id
    WHERE m1.media_account_id = 'MA0079' AND (m2.from_date BETWEEN m1.from_date AND m1.to_date
       OR NOT EXISTS (SELECT 1 FROM media_collection m3 WHERE m3.media_account_id = 'MA0079' AND (m3.from_date = m1.to_date + 1 OR m1.to_date = (SELECT max(to_date) FROM media_collection WHERE media_account_id = 'MA0079')))))
UNION ALL SELECT 'R50：未確認事項（OI0040・OI0195・OI0218 は解決、OI0174・OI0176・OI0180 は未解決のまま記録を足した）・OI0176 の問いに本文を読んでいないが無い（12/16 B8 で OI0176 は X の今の任期を読んだので解決）',
  'OI0040:解決,OI0174:未解決,OI0176:解決,OI0180:未解決,OI0195:解決,OI0218:解決|0',
  (SELECT string_agg(id || ':' || status, ',' ORDER BY id) FROM open_item WHERE id IN ('OI0040', 'OI0174', 'OI0176', 'OI0180', 'OI0195', 'OI0218')) || '|' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0176' AND question LIKE '%本文%読んでいない%')
UNION ALL SELECT 'R50：P0025 の区政報告会（AC001752）は本文の日 2023-03-17 で第3版は数える・第2版は保留のまま・報告 AR001964 の開いた日',
  '2023-03-17:2023-03-17:数える:保留|2023-03-17:日付の記載あり',
  (SELECT a.start_earliest || ':' || a.end_latest || ':' || j5.verdict || ':' || j4.verdict FROM activity a
     JOIN activity_judgment j5 ON j5.activity_id = a.id AND j5.rubric_version_id = 'RV0005' JOIN activity_judgment j4 ON j4.activity_id = a.id AND j4.rubric_version_id = 'RV0004'
    WHERE a.id = 'AC001752') || '|' ||
  (SELECT event_on || ':' || date_wording FROM activity_report WHERE id = 'AR001964')
UNION ALL SELECT 'R50：当選前（P0012 は 2023-05-01 から）の新しい活動は保留（任期の前）・選挙運動の期間の行は保留（選挙運動）', '4:4|1:1',
  (SELECT count(*) || ':' || count(*) FILTER (WHERE j.reason LIKE '議員としての任期が始まる前の活動で%') FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
    WHERE a.id BETWEEN 'AC006461' AND 'AC006482' AND j.person_id = 'P0012' AND a.end_latest < '2023-04-16') || '|' ||
  (SELECT count(*) || ':' || count(*) FILTER (WHERE j.reason LIKE '本人の選挙の選挙運動期間中の活動で%') FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
    WHERE a.id BETWEEN 'AC006461' AND 'AC006482' AND j.person_id = 'P0012' AND a.start_earliest BETWEEN '2023-04-16' AND '2023-04-22');

-- =====================================================================
-- 2-31. R50K（§50 への検証の指摘の直し。data/staging/R50K・fixes_R50K_20261216.csv。MERGE_REPORT §50-7）
--   AC006462 を AC004869 にまとめた・日付が以前だけの区民相談 2 を数える・AC003477 の日・AC001479 を保留・公開の文の取り方の言葉と日付の注
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'R50K：要望書の提出 AC006462 は調査 AC004869 と同じ件なのでまとめた（活動・判定・参加の行が無い・id_redirect の統合・報告 AR009447 は AC004869 の続報）',
  '0|0|0|AC004869:統合|AC004869:続報',
  (SELECT count(*) FROM activity WHERE id = 'AC006462') || '|' || (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC006462') || '|' ||
  (SELECT count(*) FROM activity_participant WHERE activity_id = 'AC006462') || '|' ||
  (SELECT new_id || ':' || kind FROM id_redirect WHERE old_id = 'AC006462') || '|' ||
  (SELECT activity_id || ':' || report_type FROM activity_report WHERE id = 'AR009447')
UNION ALL SELECT 'R50K：P0012 の区民相談への対応 AC006464・AC006465 は第3版で数える（理由なし）。日は投稿日以前（AC006464 は先日なので投稿日の前の日まで）',
  'AC006464::2023-11-30:2023-11-30:数える:0|AC006465::2025-04-10:2025-04-10:数える:0',
  (SELECT string_agg(a.id || ':' || COALESCE(a.start_earliest::text, '') || ':' || a.start_latest || ':' || a.end_latest || ':' || j.verdict || ':' || (j.reason IS NOT NULL)::int, '|' ORDER BY a.id)
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' WHERE a.id IN ('AC006464', 'AC006465'))
UNION ALL SELECT 'R50K：日付が以前だけの区民相談への対応に、日付が特定できないことを理由にした保留が無い（ほかの議員と同じく、内容で判定する）', '0',
  (SELECT count(*)::text FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
    WHERE a.kind = '区民相談への対応報告' AND a.start_earliest IS NULL AND j.verdict = '保留' AND j.reason LIKE '活動の日付・場所・内容が特定できない%')
UNION ALL SELECT 'R50K：§50 で数えた・日を直した活動（AC006461・AC006464・AC006465・AC001752・AC003477）は、日の幅の中に同じ人がほかに数えた日の決まった活動の無い日がある（数える活動は 1 人 1 日 1 件。最も早い日が無い時は 30 日前から見る）', '0',
  (SELECT count(*)::text FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id IN ('AC006461', 'AC006464', 'AC006465', 'AC001752', 'AC003477')
      AND NOT EXISTS (SELECT 1 FROM generate_series(COALESCE(a.start_earliest, a.start_latest - 30), a.start_latest, interval '1 day') d
                       WHERE NOT EXISTS (SELECT 1 FROM activity a2 JOIN activity_judgment j2 ON j2.activity_id = a2.id AND j2.rubric_version_id = 'RV0005' AND j2.verdict = '数える'
                                          WHERE j2.person_id = j.person_id AND a2.id <> a.id AND a2.start_earliest = a2.start_latest AND a2.start_earliest = d::date)))
UNION ALL SELECT 'R50K：AC003477（P0003 学校・警察・保護司の連携会議）は note の先日で 2026-07-17〜2026-10-30・第3版は数えるのまま・X の報告 AR004645 に投稿日の event_on が無い',
  '2026-07-17:2026-10-30:2026-07-17:2026-10-30:数える|0',
  (SELECT a.start_earliest || ':' || a.start_latest || ':' || a.end_earliest || ':' || a.end_latest || ':' || j.verdict FROM activity a
     JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' WHERE a.id = 'AC003477') || '|' ||
  (SELECT count(*) FROM activity_report WHERE id = 'AR004645' AND event_on IS NOT NULL)
UNION ALL SELECT 'R50K：AC005107 の note は傍聴を書いている（第3版は保留のまま）', '1:保留',
  (SELECT (a.note LIKE '%傍聴%' AND a.note NOT LIKE '%書いていない%')::int || ':' || j.verdict FROM activity a
     JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' WHERE a.id = 'AC005107')
UNION ALL SELECT 'R50K：第3版で数える活動に、出典がどれも題名と日付だけ（説明に本文は読んでいない）のものが無い・AC001479 は保留（題名と日付だけ）・第2版は数えるのまま',
  '0|保留:発信の本文が確認できておらず、題名と日付だけでは判断できないため、保留としています。|数える',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE NOT EXISTS (SELECT 1 FROM activity_report r JOIN source s ON s.id = r.source_id WHERE r.activity_id = a.id AND COALESCE(s.description, '') NOT LIKE '%本文は読んでいない%')) || '|' ||
  (SELECT verdict || ':' || reason FROM activity_judgment WHERE activity_id = 'AC001479' AND rubric_version_id = 'RV0005') || '|' ||
  (SELECT verdict FROM activity_judgment WHERE activity_id = 'AC001479' AND rubric_version_id = 'RV0004')
UNION ALL SELECT 'R50K：本文を読んだ出典の説明に本文は読んでいないが無い（DB 全体）・出典の note に手元だけ・投稿のページで読んだ・作業の日付つきの読んだが無い（DB 全体）・published_text に保存記録の日付だけを書いた行が無い（前からの P0005 以外の保存記録の日の書き方は残る）',
  '0|0|0|0',
  (SELECT count(*) FROM source WHERE note LIKE '%読んだ%' AND description LIKE '%読んでいない%') || '|' ||
  (SELECT count(*) FROM source WHERE note ~ '手元だけ|投稿のページで読んだ') || '|' ||
  (SELECT count(*) FROM source WHERE note ~ '読んだ（20[0-9]{2}-') || '|' ||
  (SELECT count(*) FROM source WHERE published_text LIKE '%保存記録の日付%')
UNION ALL SELECT 'R50K：§50 で足した・直した公開の文に、手元・投稿のページで読んだ・作業の日付つきの読んだ・保存記録の日付・別に読む・保存記録の URL の数と一覧の件数が無い', '0',
  (SELECT count(*)::text FROM (
     SELECT title || ' ' || COALESCE(note, '') || ' ' || COALESCE(description, '') || ' ' || COALESCE(published_text, '') AS t FROM source
      WHERE id BETWEEN 'S010688' AND 'S010747' OR id IN (SELECT source_id FROM activity_report WHERE media_account_id IN ('MA0138', 'MA0090', 'MA0059', 'MA0108'))
     UNION ALL SELECT title || ' ' || COALESCE(note, '') || ' ' || COALESCE(start_text, '') FROM activity
      WHERE id BETWEEN 'AC006461' AND 'AC006482' OR id IN ('AC001752', 'AC001380', 'AC003010', 'AC003011', 'AC003145', 'AC003477', 'AC004869', 'AC005107')
     UNION ALL SELECT summary || ' ' || COALESCE(note, '') FROM activity_report WHERE id BETWEEN 'AR009446' AND 'AR009509' OR id IN ('AR001964', 'AR004645')
     UNION ALL SELECT COALESCE(note, '') FROM media_collection WHERE id IN ('MC0005', 'MC0008', 'MC0031', 'MC0035', 'MC0040', 'MC0050', 'MC0082', 'MC0083', 'MC0084', 'MC0086', 'MC0087', 'MC0088')
     UNION ALL SELECT COALESCE(note, '') FROM media_account WHERE id IN ('MA0008', 'MA0059', 'MA0079', 'MA0090', 'MA0108', 'MA0127', 'MA0138')
     UNION ALL SELECT question || ' ' || COALESCE(how_to_resolve, '') FROM open_item WHERE id IN ('OI0040', 'OI0174', 'OI0176', 'OI0180', 'OI0195', 'OI0218')) x
    WHERE t ~ '手元|投稿のページで読んだ|読んだ（20[0-9]{2}-|保存記録の日付|別に読む|[0-9,]+ ?URL|1ページ20件')
UNION ALL SELECT 'R50K：P0001 の選挙ドットコム内ブログは、2024-11-12 より前に公開されている投稿が無いと書く（MC0005・MC0008・MA0008・OI0040。投稿が無かったとは書かない）', '4|0',
  (SELECT (SELECT count(*) FROM media_collection WHERE id IN ('MC0005', 'MC0008') AND note LIKE '%公開されている投稿は無い%') +
          (SELECT count(*) FROM media_account WHERE id = 'MA0008' AND note LIKE '%公開されている投稿は無い%') +
          (SELECT count(*) FROM open_item WHERE id = 'OI0040' AND how_to_resolve LIKE '%公開されている投稿は無かった%')) || '|' ||
  (SELECT count(*) FROM media_collection WHERE id IN ('MC0005', 'MC0008') AND note ~ '(この期間の|より前の)投稿は無い')
UNION ALL SELECT 'R50K：報告の要約 AR001973 は地名の並びを写さない・本文に本日がある選挙ドットコム内ブログと note の報告の日付の言い方（11 は本日、2 は日付の記載あり）',
  '勝どきの集合住宅の前など3か所で街頭演説をしていると知らせた|AR001966:本日,AR001973:本日,AR001974:本日,AR001976:本日,AR001980:本日,AR001981:本日,AR001984:本日,AR001988:本日,AR001991:日付の記載あり,AR001992:本日,AR009490:日付の記載あり,AR009503:本日',
  (SELECT summary FROM activity_report WHERE id = 'AR001973') || '|' ||
  (SELECT string_agg(id || ':' || date_wording, ',' ORDER BY id) FROM activity_report
    WHERE id IN ('AR001966', 'AR001973', 'AR001974', 'AR001976', 'AR001980', 'AR001981', 'AR001984', 'AR001988', 'AR001991', 'AR001992', 'AR009490', 'AR009503'));

-- =====================================================================
-- 2-32. R51（§50-9 の残り：公開の文の置き場所と取り方の言葉。data/staging/R51・fixes_R51_20261216.csv。MERGE_REPORT §51）
--   言葉の一覧そのものの確かめは 2-27 の how_words（R51 で言葉を足した）。ここは直した行の形と、許す列に残る数を見る
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'R51：出典の note に手元・ログイン・専用のブラウザ・Wayback が無い・X の検索結果の出典の note は検索語から書く（26。12/16 B8 で 30、12/17 B9 で 31、12/17 B10 で 33、12/17 B11 で 35、12/18 B14 で 37）・プロフィールを確かめた出典（4。12/16 B8 で 5、12/18 B16 で 39）',
  '0|0|0|0|39|5',
  (SELECT count(*) FROM source WHERE note LIKE '%手元%') || '|' || (SELECT count(*) FROM source WHERE note LIKE '%ログイン%') || '|' ||
  (SELECT count(*) FROM source WHERE note LIKE '%専用のブラウザ%') || '|' ||
  (SELECT count(*) FROM source WHERE note || ' ' || COALESCE(title, '') || ' ' || COALESCE(description, '') || ' ' || COALESCE(publisher_short, '') ~* 'wayback') || '|' ||
  (SELECT count(*) FROM source WHERE note LIKE '検索語 from:%') || '|' ||
  (SELECT count(*) FROM source WHERE note LIKE 'プロフィールの%を確認した（20%' OR note LIKE 'プロフィールのポストの一覧%')
UNION ALL SELECT 'R51：未確認事項の解き方・問いに手元が無い・PDF の画像を拡大して読み直す 29（12/18 B19 で 29 とも解決し、解き方を書き換えたので 0）・会派／委員会構成のページの保存記録で確かめる 3',
  '0|0|3',
  (SELECT count(*) FROM open_item WHERE how_to_resolve LIKE '%手元%' OR question LIKE '%手元%') || '|' ||
  (SELECT count(*) FROM open_item WHERE how_to_resolve = 'PDF の画像を拡大して読み直す') || '|' ||
  (SELECT count(*) FROM open_item WHERE how_to_resolve ~ '(会派|委員会)構成のページの保存記録(（[^）]*）)?(か|で)')
UNION ALL SELECT 'R51：出典の公開日の文に保存記録の日が無い（S002990〜S002994・S003004 の 6）・題の Wayback Machine の保存記録は「保存記録」に（10）・保存記録の一覧の出典 S002787 の発行は Internet Archive',
  '0|2019年7月14日以前（同じ内容が 2022-03-12 まで確認できる）|2023年4月17日以前|10|goo blog kodomogenki の保存記録の一覧:Internet Archive',
  (SELECT count(*) FROM source WHERE published_text ~ '保存記録の日|前の保存記録|最初の保存記録') || '|' ||
  (SELECT published_text FROM source WHERE id = 'S002990') || '|' || (SELECT published_text FROM source WHERE id = 'S002992') || '|' ||
  (SELECT count(*) FROM source WHERE title ~ '（[^（）]*保存記録( [0-9-]+)?[。）]' AND archive_url LIKE 'https://web.archive.org/%' AND id IN
     ('S000757', 'S001318', 'S002990', 'S002991', 'S003002', 'S003003', 'S003004', 'S002992', 'S002993', 'S002994')) || '|' ||
  (SELECT title || ':' || publisher_short FROM source WHERE id = 'S002787')
UNION ALL SELECT 'R51：会議録の出典の note は公開日の注だけ（2026-12-09 919・2026-12-11 4）・決まった書き出しの日付・保存・取り直しが無い',
  '941|0',
  (SELECT count(*) FROM source WHERE note = 'published_* は会議の日（公開日ではない）' OR note LIKE '質疑の行では使っていない日の会議録。%') || '|' ||
  (SELECT count(*) FROM source WHERE note ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2} に(取得|取って|保存)|取り直')
UNION ALL SELECT 'R51：取得範囲の月ごとの数の note は「確認した範囲」と出典だけ（取得の回の日付・朝夜が無い。12/16 R51K で「取れた範囲」12 を足して 126。12/16 B8 で 132。12/18 B14 で P0030 の 2024-07・P0027 の 2025-02 を月全体に・P0027 の 2023-10 が一部で 126。12/18 B16 で P0027 の 2023-10 を月全体に・P0007 の 2024-10・2025-06 が一部で 132）', '102|0',
  (SELECT count(*) FROM media_monthly WHERE note LIKE '確認した範囲: %') || '|' ||
  (SELECT count(*) FROM media_monthly WHERE note ~ '取得')
UNION ALL SELECT 'R51：許す列に残る言葉（会議録の原文の範囲・請願の紹介議員の引用・site.person_photo.note〈どこにも出ない〉・url の列の web.archive.org。12/18 B15：2019 年の区長選の選挙公報の保存記録 1）',
  'person_photo 27|archive_url 66',
  'person_photo ' || (SELECT count(*) FROM site.person_photo WHERE note LIKE '%保存したもの%') || '|' ||
  'archive_url ' || (SELECT count(*) FROM source WHERE archive_url LIKE '%web.archive.org%');

-- =====================================================================
-- 2-33. R51K（§51 への検証の指摘：R51 の言葉の外に残った取り方の言い回し。data/staging/R51K・fixes_R51K_20261216.csv。MERGE_REPORT §51-5）
--   言葉の一覧そのものの確かめは 2-27 の how_words（R51K で言葉を足した）。ここは直した行の形と、列挙の値が変わっていないことを見る
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'R51K：X の範囲の注は「…の投稿を確認した（X の検索に表示されない投稿は含まない）」の形（出典 27・取得範囲 26。12/16 B8 で 31・30、12/17 B9 で 32・31、12/17 B10 で 34・33、12/17 B11 で 36・35）・月ごとの数は「確認した範囲」126（12/16 B8 で 132。12/17 B9 は 2026-07 を月全体に・2026-02 が一部で 132 のまま。12/17 B10 は 2026-02・2025-05 を月全体に・2025-01・2025-03 が一部で 132 のまま。12/17 B11 は 2025-01・2025-03 を月全体に・2024-07・2025-02 が一部で 132 のまま。12/18 B14 で 38・37、2024-07・2025-02 を月全体に・2023-10 が一部で 126。12/18 B16 で 40・38、2023-10 を月全体に・P0007 の 2024-10・2025-06 が一部で 132）',
  '40|38|102',
  (SELECT count(*) FROM source WHERE note LIKE '%の投稿を確認した（X の検索に表示されない投稿は含まない）%') || '|' ||
  (SELECT count(*) FROM media_collection WHERE note LIKE '%。X の検索に表示されない投稿は含まない') || '|' ||
  (SELECT count(*) FROM media_monthly WHERE note LIKE '確認した範囲: %')
UNION ALL SELECT 'R51K：確認の対象外（未確認事項 16・アカウント 22）・ページの内容は確認していない 43・題名だけ読んだ（本文は読んでいない）92',
  '16|22|43|92',
  (SELECT count(*) FROM open_item WHERE how_to_resolve LIKE '%確認の対象外%' OR question LIKE '%確認の対象外%') || '|' ||
  (SELECT count(*) FROM media_account WHERE note LIKE '%確認の対象外%') || '|' ||
  (SELECT count(*) FROM media_account WHERE note LIKE '%ページの内容は確認していない%') || '|' ||
  (SELECT count(*) FROM activity_report WHERE note = '題名だけ読んだ（本文は読んでいない）')
UNION ALL SELECT 'R51K：選挙のデータの出典の note は空（S000401〜S000414）・OI0141 は議会運営委員会の行を保存記録 6版から作ったと書く・Instagram の出典の題・S002787 の説明に保存記録の URL の数が無い',
  '14|1|Instagram プロフィール（紹介文）,Instagram SUSHI WIZ（紹介文）|0',
  (SELECT count(*) FROM source WHERE id BETWEEN 'S000401' AND 'S000414' AND note IS NULL) || '|' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0141' AND question LIKE '%議会運営委員会の所属は%保存記録 6版%') || '|' ||
  (SELECT string_agg(title, ',' ORDER BY id) FROM source WHERE id IN ('S000044', 'S000045')) || '|' ||
  (SELECT count(*) FROM source WHERE id = 'S002787' AND description ~ '[0-9,]+ URL|/e/')
UNION ALL SELECT 'R51K：列挙の値は変えていない（completeness。サイトと MCP は 確認済み・一部・未確認 で出す）・表の注は「媒体の確認範囲」（12/16 B8 で 取り切った 72・未取得 6、12/17 B9 で 取り切った 73、12/17 B10 で 取り切った 75、12/17 B11 で 取り切った 77、12/18 B14 で 取り切った 79・未取得 5〈P0030 の未取得の行を取り切ったに〉、12/18 B16 で 取り切った 81〈P0027 の未取得の行を取り切ったに・P0007 の取った範囲〉・未取得 5〈P0007 の未取得を足した〉）',
  '一部 15,取り切った 690,未取得 5|媒体の確認範囲',
  (SELECT string_agg(completeness || ' ' || n, ',' ORDER BY completeness) FROM (SELECT completeness, count(*) n FROM media_collection GROUP BY 1) x) || '|' ||
  obj_description('pub.media_collection'::regclass);

-- =====================================================================
-- 2-34. B8（X の 12/15 夕〜12/16 の取得：P0025 2023-05-01〜2025-02-24・P0026 2025-06〜2026-08-22〈プロフィールのポストの一覧〉・
--   P0027 2025-05-04〜2026-08-18・P0029 今の任期・P0030 2026-07-29〜。data/staging/B8・fixes_B8_20261216.csv。MERGE_REPORT §52）の確かめ。
--   判定は第3版（RV0005）だけ。議長の公務（C_GICHO）は数える。
--   12/16 B8K：B8 で当てた 1 人 1 日 1 件（公開の本文に無い決まり）を外した後の値に直した（2-35）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B8：新しい活動 808（AC006483〜AC007290）の第3版の判定（人ごと・判定ごと。12/16 B8K の直しの後）・第2版・暫定版の判定は無い',
  'P0025:保留 123,参考（公務） 3,数えない 8,数える 140 / P0026:保留 15,数えない 1,数える 24 / P0027:保留 109,参考（公務） 5,数えない 4,数える 140 / P0029:保留 80,参考（公務） 4,数えない 3,数える 102 / P0030:保留 31,参考（公務） 1,参考（本業） 5,数えない 2,数える 8|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id BETWEEN 'AC006483' AND 'AC007290' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC006483' AND 'AC007290')
UNION ALL SELECT 'B8：第3版で数えた数（5 人。B8 で P0025 59→180・P0026 4→27・P0027 54→178・P0029 0→101・P0030 81→91〈AC001526 を含む〉。12/16 B8K で P0025 199・P0026 29・P0027 194・P0029 104・P0030 90。12/17 B9 で P0030 95。12/17 B10 で P0027 214・P0030 110、12/17 B11 で P0027 219・P0030 118）',
  'P0025:199,P0026:29,P0027:219,P0029:104,P0030:118',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える'
        AND person_id IN ('P0025', 'P0026', 'P0027', 'P0029', 'P0030') GROUP BY 1) x)
UNION ALL SELECT 'B8：X の投稿の報告 1010（AR009510〜AR010519。うち既にある活動 4 件への 12）は、出典が X の投稿（P0026 はプロフィールのポストの一覧の直接・ほかは検索結果）・本文（priv.report_body）あり（人ごと）',
  'P0025:317,P0026:52,P0027:338,P0029:214,P0030:89|0|12:4',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> CASE WHEN r.person_id = 'P0026' THEN '直接' ELSE '検索結果' END
                               OR r.media_account_id NOT IN ('MA0106', 'MA0136', 'MA0119', 'MA0121', 'MA0099')
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR009510' AND 'AR010519'
      GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR009510' AND 'AR010519' AND activity_id < 'AC006483')
UNION ALL SELECT 'B8：同じ人の日の決まった数える活動が 2 つ以上ある日（B8・B8K の活動か AC001526 がある日｜全部。データで変わる。どれも別の行事・案件で、公開の本文の決まりには当たらない。12/16 B8K で 1 人 1 日 1 件を外した。12/17 B10 で全部が 389〈P0030 の 2025-01-19、P0027 の 2025-03-18・2025-04-12。どれも別の行事・案件〉）', '36|390',
  (SELECT count(*) FROM (SELECT j.person_id, a.start_earliest FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
                          WHERE a.start_earliest = a.start_latest GROUP BY 1, 2
                         HAVING count(*) > 1 AND bool_or(a.id BETWEEN 'AC006483' AND 'AC007293' OR a.id = 'AC001526')) x) || '|' ||
  (SELECT count(*) FROM (SELECT j.person_id, a.start_earliest FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
                          WHERE a.start_earliest = a.start_latest GROUP BY 1, 2 HAVING count(*) > 1) x)
UNION ALL SELECT 'B8K：同じ日に別の活動を数えたことを理由に数えないとした判定は無い（公開の本文に無い決まり。B8 の 41 は 12/16 B8K で判定の時の判定に戻した）', '0',
  (SELECT count(*)::text FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%')
UNION ALL SELECT 'B8：議長の公務（C_GICHO）で数えた 10 はどれも P0025 の議長の在任中（2023-05-26〜2025-05-30）・決まった文＋補足（補足に「議長として」を重ねない）。12/16 B8K で AC006534・AC006704 を数えないから戻し、AC006492〈特別区競馬組合の説明〉を保留から数えるに',
  'P0025:10|0|0|AC006492:数える,AC006534:数える,AC006704:数える',
  (SELECT string_agg(person_id || ':' || n, ',') FROM (SELECT j.person_id, count(*) n FROM activity_judgment j
     WHERE j.rubric_version_id = 'RV0005' AND j.activity_id BETWEEN 'AC006483' AND 'AC007290' AND j.reason LIKE '議長の在任中に議長として行った公務のため、件数に含めています。_%' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0005' AND j.activity_id BETWEEN 'AC006483' AND 'AC007290' AND j.reason LIKE '%議長として行った公務%'
      AND (j.verdict <> '数える' OR j.person_id <> 'P0025' OR COALESCE(a.start_earliest, a.start_latest) < '2023-05-26' OR COALESCE(a.start_latest, a.start_earliest) > '2025-05-30')) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC006483' AND 'AC007290' AND reason LIKE '%議長として%議長として%') || '|' ||
  (SELECT string_agg(activity_id || ':' || verdict, ',' ORDER BY activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id IN ('AC006492', 'AC006534', 'AC006704'))
UNION ALL SELECT 'B8：議長の在任中の参考（公務）7 は、委員会・組合議会の公務（議長として行ったと本人の発信に無い）',
  'AC006526:P0025,AC006527:P0025,AC006595:P0025,AC007051:P0027,AC007052:P0027,AC007053:P0027,AC007054:P0027',
  (SELECT string_agg(j.activity_id || ':' || j.person_id, ',' ORDER BY j.activity_id) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0005' AND j.verdict = '参考（公務）' AND j.activity_id BETWEEN 'AC006483' AND 'AC007290'
      AND ((j.person_id = 'P0025' AND COALESCE(a.start_latest, a.start_earliest) BETWEEN '2023-05-26' AND '2025-05-30')
        OR (j.person_id = 'P0027' AND COALESCE(a.start_latest, a.start_earliest) >= '2026-05-29')))
UNION ALL SELECT 'B8：X の取得範囲（P0029 は今の任期を取り切った・P0030 は 2026-07-29 より前が未取得。12/17 B9 で P0030 の 2026-02-02〜2026-07-29、12/17 B10 で 2025-01-13〜2026-02-02、12/17 B11 で 2024-07-10〜2025-01-13 を取り切った。12/18 B14 で 2023-05-01〜2024-07-10 を取り切って、今の任期を取り切った）',
  'MA0099:2023-05-01〜2024-07-10:取り切った:検索,2024-07-10〜2025-01-13:取り切った:検索,2025-01-13〜2026-02-02:取り切った:検索,2026-02-02〜2026-07-29:取り切った:検索,2026-07-29〜2026-12-16:取り切った:検索,2026-12-16〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API / MA0121:2023-05-01〜2026-12-16:取り切った:検索,2026-12-16〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-21:取り切った:API,2026-12-21〜2026-12-22:取り切った:API,2026-12-22〜2026-12-22:取り切った:API,2026-12-22〜2026-12-23:取り切った:API,2026-12-23〜2026-12-23:取り切った:API,2026-12-23〜2026-12-24:取り切った:API,2026-12-24〜2026-12-24:取り切った:API,2026-12-24〜2026-12-25:取り切った:API,2026-12-25〜2026-12-25:取り切った:API,2026-12-25〜2026-12-26:取り切った:API,2026-12-26〜2026-12-27:取り切った:API,2026-12-27〜2026-12-27:取り切った:API,2026-12-27〜2026-12-28:取り切った:API,2026-12-28〜2026-12-28:取り切った:API,2026-12-28〜2026-12-29:取り切った:API,2026-12-29〜2026-12-29:取り切った:API,2026-12-29〜2026-12-30:取り切った:API,2026-12-30〜2026-12-30:取り切った:API,2026-12-30〜2026-12-31:取り切った:API,2026-12-31〜2027-01-01:取り切った:API,2027-01-01〜2027-01-01:取り切った:API,2027-01-01〜2027-01-02:取り切った:API,2027-01-02〜2027-01-02:取り切った:API',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || string_agg(from_date || '〜' || to_date || ':' || completeness || ':' || method, ',' ORDER BY from_date, to_date) AS v
       FROM media_collection WHERE media_account_id IN ('MA0121', 'MA0099') GROUP BY media_account_id) x)
UNION ALL SELECT 'B8：X の月ごとの数（MA0121・MA0099）：月の数・はじめ・おわり・「全部」の合計・一部だけの月・どの月も 7 種類（12/17 B9 で MA0099 に 2026-02〜2026-07 を足し、2026-07 を月全体に。12/17 B10 で 2025-01〜2026-01 を足し、2026-02 を月全体に。12/17 B11 で 2024-07〜2024-12 を足し、2025-01 を月全体に。12/18 B14 で 2023-05〜2024-06 を足し、2024-07 を月全体に）',
  'MA0099:45|2023-05|2027-01|5315|2027-01|0 / MA0121:44|2023-05|2026-12|875||0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT media_account_id || ':' || count(DISTINCT month) || '|' || min(month) || '|' || max(month) || '|' || sum(count) FILTER (WHERE post_type = '全部') || '|' ||
            COALESCE(string_agg(month, ',' ORDER BY month) FILTER (WHERE post_type = '全部' AND is_partial), '') || '|' ||
            (SELECT count(*) FROM (SELECT month FROM media_monthly m2 WHERE m2.media_account_id = m.media_account_id GROUP BY month HAVING count(*) <> 7) y) AS v
       FROM media_monthly m WHERE media_account_id IN ('MA0121', 'MA0099') GROUP BY media_account_id) x)
UNION ALL SELECT 'B8：未確認事項（OI0217〈P0026 の X〉・OI0176〈P0025 の発信の場所〉・OI0188〈P0029 の当選後の活動〉は解決。OI0183〈P0030〉・OI0185〈P0027〉・OI0193〈P0026 の前の任期〉は読んだ範囲を足して未解決のまま。12/17 B10 で OI0183 は本人HPの更新が無い期間の X を読んだので解決。12/18 B16 で OI0185 は今の任期の X を読んだので解決）',
  'OI0176:解決:2026-12-16,OI0183:解決:2026-12-17,OI0185:解決:2026-12-18,OI0188:解決:2026-12-16,OI0193:未解決,OI0217:解決:2026-12-16',
  (SELECT string_agg(id || ':' || status || CASE WHEN status = '解決' THEN ':' || resolved_on ELSE '' END, ',' ORDER BY id)
     FROM open_item WHERE id IN ('OI0176', 'OI0183', 'OI0185', 'OI0188', 'OI0193', 'OI0217'))
UNION ALL SELECT 'B8：X のアカウント（MA0121・MA0099）は使用中・読んだ範囲を note に', '使用中:2:2',
  (SELECT string_agg(DISTINCT state, ',') || ':' || count(*) || ':' || count(*) FILTER (WHERE note LIKE '%の投稿を読んだ%') FROM media_account WHERE id IN ('MA0121', 'MA0099'))
UNION ALL SELECT 'B8：AC001526（P0030 区政報告会 2026-10-17）は X に開いたとの報告があるので第3版を数える（第2版は数えないのまま）・AC006779（P0026 江戸バスの停留所の区民相談、日付は以前だけ）は第3版で数える',
  'AC001526:数える::数えない|AC006779:数える',
  (SELECT a.id || ':' || j5.verdict || ':' || COALESCE(j5.reason, '') || ':' || j4.verdict FROM activity a
     JOIN activity_judgment j5 ON j5.activity_id = a.id AND j5.rubric_version_id = 'RV0005' JOIN activity_judgment j4 ON j4.activity_id = a.id AND j4.rubric_version_id = 'RV0004'
    WHERE a.id = 'AC001526') || '|' ||
  (SELECT activity_id || ':' || verdict FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id = 'AC006779')
UNION ALL SELECT 'B8・B8K：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC006483' AND 'AC007293'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR009510' AND 'AR010522'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP006483' AND 'AP007293'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ018984' AND 'AJ019794') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B8：新しい要約 1010 の写し（2-28 と同じ見方：NFKC・空白を除き 15 文字の並びが本文にあるもの。固有の名前は数えない）は 2-28 が全部の行で見る。B8 の要約の最も長い要約の文字数が 120 以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR009510' AND 'AR010519' AND length(summary) > 120);

-- =====================================================================
-- 2-35. B8K（§52 への検証の指摘の直し。data/staging/B8K・fixes_B8K_20261216.csv。MERGE_REPORT §52-8）の確かめ。
--   B8 で当てた 1 人 1 日 1 件（公開の本文に無い決まり）を外し、同じ日の理由で数えないにした 41 を判定の時の判定に戻した。
--   1 つの投稿に書かれた 2 日分の街頭演説（AC007069・AC007070）と 2 つの祭り（AC006772）を分けた（AC007291〜AC007293）。判定の直し 8
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B8K：同じ日の理由から戻した 41 は第3版で数える（人ごと）・理由は空か議長の公務の決まった文だけ',
  'P0025:20,P0026:3,P0027:16,P0029:2|0',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND verdict = '数える'
        AND activity_id IN ('AC006501', 'AC006502', 'AC006503', 'AC006534', 'AC006553', 'AC006556', 'AC006561', 'AC006575', 'AC006576', 'AC006604', 'AC006631', 'AC006634', 'AC006662', 'AC006666', 'AC006670', 'AC006695', 'AC006696', 'AC006704', 'AC006707', 'AC006750', 'AC006764', 'AC006768', 'AC006769', 'AC006799', 'AC006821', 'AC006838', 'AC006863', 'AC006872', 'AC006878', 'AC006901', 'AC006905', 'AC006954', 'AC006960', 'AC006975', 'AC006981', 'AC006988', 'AC007000', 'AC007003', 'AC007027', 'AC007194', 'AC007206') GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id IN ('AC006501', 'AC006502', 'AC006503', 'AC006534', 'AC006553', 'AC006556', 'AC006561', 'AC006575', 'AC006576', 'AC006604', 'AC006631', 'AC006634', 'AC006662', 'AC006666', 'AC006670', 'AC006695', 'AC006696', 'AC006704', 'AC006707', 'AC006750', 'AC006764', 'AC006768', 'AC006769', 'AC006799', 'AC006821', 'AC006838', 'AC006863', 'AC006872', 'AC006878', 'AC006901', 'AC006905', 'AC006954', 'AC006960', 'AC006975', 'AC006981', 'AC006988', 'AC007000', 'AC007003', 'AC007027', 'AC007194', 'AC007206')
      AND reason IS NOT NULL AND reason NOT LIKE '議長の在任中に議長として行った公務のため、件数に含めています。_%')
UNION ALL SELECT 'B8K：分けた活動（日・場所・判定・報告の event_on）。2 日分の街頭演説は日ごとに 1 件、2 つの祭りは行事ごとに 1 件。分けた先の報告は元の投稿と同じ出典',
  'AC006772:2025-08-23〜2025-08-24:-:数える:- / AC007069:2023-07-21〜2023-07-21:水天宮前:数える:2023-07-21 / AC007070:2023-07-28〜2023-07-28:浜町:数える:2023-07-28 / '
  'AC007291:2023-07-22〜2023-07-22:東日本橋:数える:2023-07-22 / AC007292:2023-07-29〜2023-07-29:新富町:数える:2023-07-29 / AC007293:2025-08-23〜2025-08-24:-:数える:-|0',
  (SELECT string_agg(a.id || ':' || a.start_earliest || '〜' || a.end_latest || ':' || COALESCE(a.place, '-') || ':' || j.verdict || ':' ||
                     (SELECT COALESCE(string_agg(COALESCE(r.event_on::text, '-'), ',' ORDER BY r.id), '') FROM activity_report r WHERE r.activity_id = a.id), ' / ' ORDER BY a.id)
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
    WHERE a.id IN ('AC006772', 'AC007069', 'AC007070', 'AC007291', 'AC007292', 'AC007293')) || '|' ||
  (SELECT count(*) FROM (VALUES ('AC007069', 'AC007291'), ('AC007070', 'AC007292'), ('AC006772', 'AC007293')) v(a0, a1)
    WHERE (SELECT source_id FROM activity_report WHERE activity_id = a0) IS DISTINCT FROM (SELECT source_id FROM activity_report WHERE activity_id = a1))
UNION ALL SELECT 'B8K：判定を直した 8（AC006492 は議長の公務で数える。観覧・観戦 3 と東をどりは保留。出席の記載の無い町会長会議 2 は保留。日の幅だけの街頭活動は保留）',
  'AC006492:数える,AC006592:保留,AC006643:保留,AC006658:保留,AC006762:保留,AC006783:保留,AC007236:保留,AC007267:保留',
  (SELECT string_agg(activity_id || ':' || verdict, ',' ORDER BY activity_id) FROM activity_judgment
    WHERE rubric_version_id = 'RV0005' AND activity_id IN ('AC006492', 'AC006592', 'AC006643', 'AC006658', 'AC006762', 'AC006783', 'AC007236', 'AC007267'))
UNION ALL SELECT 'B8K：B8・B8K の街頭活動で日に幅のあるものは数えない（行った日を特定できないので保留）・同じ人の同じ日に数える街頭活動が 2 つ以上は 0（全部の行）', '0|0',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC006483' AND 'AC007293' AND a.kind = '街頭活動' AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM (SELECT j.person_id, a.start_earliest FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
                          WHERE a.kind = '街頭活動' AND a.start_earliest = a.start_latest GROUP BY 1, 2 HAVING count(*) > 1) x)
UNION ALL SELECT 'B8K：他の選挙の応援は選挙ごとに 1 件（AC007194 葛飾区議選2025 は同じ日にほかの活動があっても数える）', 'AC007194:数える',
  (SELECT activity_id || ':' || verdict FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id = 'AC007194');

-- =====================================================================
-- 2-36. B9（X の 12/17 朝の取得：P0030 2026-02-02〜2026-07-29。data/staging/B9・fixes_B9_20261217.csv。MERGE_REPORT §53）の確かめ。
--   判定は第3版（RV0005）だけ。1 人 1 日 1 件は当てない（§52-8）。B8K の当てはめ（日に幅のある街頭活動・出席の記載の無い会議・観覧は保留）も同じ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B9：新しい活動 32（AC007294〜AC007325）はどれも P0030・第3版の判定（判定ごと）・第2版・暫定版の判定は無い',
  'P0030:保留 19,参考（公務） 1,参考（本業） 7,数える 5|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id BETWEEN 'AC007294' AND 'AC007325' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC007294' AND 'AC007325')
UNION ALL SELECT 'B9：第3版で数えた新しい活動 5（衆院選2026 の応援・下野市議選2026 の応援・水の消防ページェント・区政報告会・ラジオ体操会）・P0030 の数えた数 90→95（12/17 B10 で 110、12/17 B11 で 118）',
  'AC007294,AC007304,AC007311,AC007319,AC007322|118',
  (SELECT string_agg(activity_id, ',' ORDER BY activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND activity_id BETWEEN 'AC007294' AND 'AC007325') || '|' ||
  (SELECT sum(n) FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND person_id = 'P0030')
UNION ALL SELECT 'B9：X の投稿の報告 56（AR010523〜AR010578）は、出典が X の投稿（検索結果）・MA0099・本文（priv.report_body）あり。うち既にある活動 3 件〈AC001548・AC007244・AC007264〉への 4',
  'P0030:56|0|4:3',
  (SELECT string_agg(x.person_id || ':' || x.n, ',') || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果' OR r.media_account_id <> 'MA0099'
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR010523' AND 'AR010578' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR010523' AND 'AR010578' AND activity_id < 'AC007294')
UNION ALL SELECT 'B9：他の選挙の応援は選挙ごとに 1 件（新しい 6：応援の活動の報告がある 2 は数える、支持の表明だけの 4 は保留）・同じ日の理由で数えないとした判定は無い',
  '保留 4,数える 2|0',
  (SELECT string_agg(verdict || ' ' || n, ',' ORDER BY verdict) FROM (SELECT j.verdict, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
     WHERE a.id BETWEEN 'AC007294' AND 'AC007325' AND a.kind = '他選挙の応援' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%')
UNION ALL SELECT 'B9：新しい活動で日に幅のある街頭活動を数えていない・観覧として訪れたもの（role 観覧）は数えていない', '0|0',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007294' AND 'AC007325' AND a.kind = '街頭活動' AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM activity_participant p JOIN activity_judgment j ON j.activity_id = p.activity_id AND j.person_id = p.person_id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE p.activity_id BETWEEN 'AC007294' AND 'AC007325' AND p.role = '観覧')
UNION ALL SELECT 'B9：X の取得範囲 MC0093（P0030 2026-02-02〜2026-07-29 取り切った）・MC0092 は 2026-02-02 までの未取得（12/17 B10 で 2025-01-13 までに、12/17 B11 で 2024-07-10 までに。12/18 B14 で 取り切ったに）・2026-07 は月全体（一部でない）',
  'MC0092:2023-05-01〜2024-07-10:取り切った,MC0093:2026-02-02〜2026-07-29:取り切った|0',
  (SELECT string_agg(id || ':' || from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY id) FROM media_collection WHERE id IN ('MC0092', 'MC0093')) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE media_account_id = 'MA0099' AND month = '2026-07' AND is_partial)
UNION ALL SELECT 'B9：未確認事項 OI0183（P0030 の本人HPの更新が無い間の活動）は読んだ範囲を 2026-02-02 からに広げて未解決のまま（12/17 B10 で 2025-01-13 からに広げ、解決）', '解決|1',
  (SELECT status || '|' || (how_to_resolve LIKE '%2025-01-13〜2026-12-16 の投稿を読んだ%')::int FROM open_item WHERE id = 'OI0183')
UNION ALL SELECT 'B9：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC007294' AND 'AC007325'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR010523' AND 'AR010578'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP007294' AND 'AP007325'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ019795' AND 'AJ019826') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B9：新しい要約 56 の写しは 2-28 が全部の行で見る。B9 の要約の最も長いものが 120 文字以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR010523' AND 'AR010578' AND length(summary) > 120);

-- =====================================================================
-- 2-37. B10（X の 12/17 昼の取得：P0030 2025-01-13〜2026-02-02・P0027 2025-03-05〜2025-05-04。data/staging/B10・fixes_B10_20261217.csv。
--   MERGE_REPORT §54）の確かめ。判定は第3版（RV0005）だけ。1 人 1 日 1 件は当てない（§52-8）。B8K の当てはめも同じ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B10：新しい活動 95（AC007326〜AC007420。P0027 は AC007326〜AC007369、P0030 は AC007370〜AC007420）の第3版の判定（人ごと・判定ごと。12/18 B12 で保留の AC007326 を AC007428 にまとめて P0027 は 43）・第2版・暫定版の判定は無い',
  'P0027:保留 21,数えない 2,数える 20 / P0030:保留 30,参考（公務） 1,参考（本業） 3,数えない 2,数える 15|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id BETWEEN 'AC007326' AND 'AC007420' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC007326' AND 'AC007420')
UNION ALL SELECT 'B10：人ごとの範囲（P0027 は AC007326〜AC007369・P0030 は AC007370〜AC007420。12/18 B12 で AC007326 を AC007428 にまとめた）',
  'P0027:AC007327:AC007369:43,P0030:AC007370:AC007420:51',
  (SELECT string_agg(person_id || ':' || a || ':' || b || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, min(activity_id) a, max(activity_id) b, count(*) n FROM activity_participant WHERE activity_id BETWEEN 'AC007326' AND 'AC007420' GROUP BY 1) x)
UNION ALL SELECT 'B10：第3版で数えた新しい活動 35（P0027 20・P0030 15）・数えた数 P0027 194→214・P0030 95→110（12/17 B11 で P0027 219・P0030 118）',
  'P0027:20,P0030:15|P0027:219,P0030:118',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM activity_judgment
     WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND activity_id BETWEEN 'AC007326' AND 'AC007420' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND person_id IN ('P0027', 'P0030') GROUP BY 1) x)
UNION ALL SELECT 'B10：X の投稿の報告 135（AR010579〜AR010713）は、出典が X の投稿（検索結果）・人のアカウント（P0027 MA0119・P0030 MA0099）・本文（priv.report_body）あり。うち既にある活動 5 件〈AC001524・AC001525・AC001546・AC007294・AC007296〉への 20',
  'P0027:44,P0030:91|0|20:5',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果'
                               OR r.media_account_id <> CASE r.person_id WHEN 'P0027' THEN 'MA0119' ELSE 'MA0099' END
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR010579' AND 'AR010713' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR010579' AND 'AR010713' AND activity_id < 'AC007326')
UNION ALL SELECT 'B10：他の選挙の応援は選挙ごとに 1 件（新しい 7：応援の活動の報告がある参院選2025 の 1 は数える、支持の表明・祝意だけの 6 は保留。衆院選2026・都議選2025 の報告は既にある AC007294・AC001525 に足した）・同じ日の理由で数えないとした判定は無い',
  '保留 6,数える 1|0',
  (SELECT string_agg(verdict || ' ' || n, ',' ORDER BY verdict) FROM (SELECT j.verdict, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
     WHERE a.id BETWEEN 'AC007326' AND 'AC007420' AND a.kind = '他選挙の応援' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%')
UNION ALL SELECT 'B10：新しい活動で日に幅のある街頭活動・清掃を数えていない・観覧として訪れたもの（role 観覧）は数えていない・P0027 の議長の公務は無い（この期間は議長でも副議長でもない）', '0|0|0',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007326' AND 'AC007420' AND a.kind IN ('街頭活動', '地域清掃') AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM activity_participant p JOIN activity_judgment j ON j.activity_id = p.activity_id AND j.person_id = p.person_id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE p.activity_id BETWEEN 'AC007326' AND 'AC007420' AND p.role = '観覧') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC007326' AND 'AC007420' AND reason LIKE '%議長%')
UNION ALL SELECT 'B10：X の取得範囲（P0030：MC0095 2025-01-13〜2026-02-02 取り切った・MC0092 は 2025-01-13 までの未取得。P0027：MC0094 2025-03-05〜2025-05-04 取り切った・MC0081 は 2025-03-05 までの未取得。12/17 B11 で MC0092 は 2024-07-10 まで・MC0081 は 2025-02-14 までに。12/18 B14 で MC0092 は取り切ったに・MC0081 は 2023-10-26 までに）・前の下端の月（P0030 2026-02・P0027 2025-05）は月全体（12/18 B16 で MC0081 は取り切ったに）',
  'MC0081:2023-05-01〜2023-10-26:取り切った,MC0092:2023-05-01〜2024-07-10:取り切った,MC0094:2025-03-05〜2025-05-04:取り切った,MC0095:2025-01-13〜2026-02-02:取り切った|0',
  (SELECT string_agg(id || ':' || from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY id) FROM media_collection WHERE id IN ('MC0081', 'MC0092', 'MC0094', 'MC0095')) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE (media_account_id = 'MA0099' AND month = '2026-02' OR media_account_id = 'MA0119' AND month = '2025-05') AND is_partial)
UNION ALL SELECT 'B10：未確認事項 OI0183（P0030 の本人HPの更新が無い間〈2025-03〜2025-12〉の活動）は X を読んだので解決・OI0185（P0027 の今の活動）は読んだ範囲を 2025-03-05 からに広げて未解決のまま（12/17 B11 で 2025-02-14 から、12/18 B14 で 2023-10-26 から。読んだ範囲の文が変わったので末尾は 0。12/18 B16 で OI0185 は今の任期の X を読んだので解決）',
  'OI0183:解決:2026-12-17:1,OI0185:解決:2026-12-18:0',
  (SELECT string_agg(id || ':' || status || ':' || COALESCE(resolved_on::text, '') || ':' ||
          (how_to_resolve LIKE CASE id WHEN 'OI0183' THEN '%2025-01-13〜2026-12-16 の投稿を読んだ%' ELSE '%2025-02-14〜2026-12-15 の投稿を読んだ%' END)::int, ',' ORDER BY id)
     FROM open_item WHERE id IN ('OI0183', 'OI0185'))
UNION ALL SELECT 'B10：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC007326' AND 'AC007420'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR010579' AND 'AR010713'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP007326' AND 'AP007420'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ019827' AND 'AJ019921') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B10：新しい要約 135 の写しは 2-28 が全部の行で見る。B10 の要約の最も長いものが 120 文字以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR010579' AND 'AR010713' AND length(summary) > 120);

-- =====================================================================
-- 2-38. B11（X の 12/17 午後の取得：P0030 2024-07-10〜2025-01-13・P0027 2025-02-14〜2025-03-05。data/staging/B11・fixes_B11_20261217.csv。
--   MERGE_REPORT §55）の確かめ。判定は第3版（RV0005）だけ。1 人 1 日 1 件は当てない（§52-8）。B8K の当てはめも同じ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B11：新しい活動 45（AC007421〜AC007465。P0027 は AC007421〜AC007429、P0030 は AC007430〜AC007465）の第3版の判定（人ごと・判定ごと）・第2版・暫定版の判定は無い',
  'P0027:保留 4,数える 5 / P0030:保留 20,参考（公務） 1,参考（本業） 5,数えない 2,数える 8|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0005' AND activity_id BETWEEN 'AC007421' AND 'AC007465' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0005', 'RV0006', 'RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC007421' AND 'AC007465')
UNION ALL SELECT 'B11：人ごとの範囲（P0027 は AC007421〜AC007429・P0030 は AC007430〜AC007465）',
  'P0027:AC007421:AC007429:9,P0030:AC007430:AC007465:36',
  (SELECT string_agg(person_id || ':' || a || ':' || b || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, min(activity_id) a, max(activity_id) b, count(*) n FROM activity_participant WHERE activity_id BETWEEN 'AC007421' AND 'AC007465' GROUP BY 1) x)
UNION ALL SELECT 'B11：第3版で数えた新しい活動 13（P0027 5・P0030 8）・数えた数 P0027 214→219・P0030 110→118',
  'P0027:5,P0030:8|P0027:219,P0030:118',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM activity_judgment
     WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND activity_id BETWEEN 'AC007421' AND 'AC007465' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0005' AND verdict = '数える' AND person_id IN ('P0027', 'P0030') GROUP BY 1) x)
UNION ALL SELECT 'B11：X の投稿の報告 95（AR010714〜AR010808）は、出典が X の投稿（検索結果）・人のアカウント（P0027 MA0119・P0030 MA0099）・本文（priv.report_body）あり。うち既にある活動 6 件〈AC001518〜AC001523。本人HP・ブログの行〉への 20',
  'P0027:9,P0030:86|0|20:6',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果'
                               OR r.media_account_id <> CASE r.person_id WHEN 'P0027' THEN 'MA0119' ELSE 'MA0099' END
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR010714' AND 'AR010808' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR010714' AND 'AR010808' AND activity_id < 'AC007421')
UNION ALL SELECT 'B11：他の選挙の応援は選挙ごとに 1 件（新しい 2：衆院選2024 の応援〈8/9 の東京14区の支援の街頭演説から投票日の前日まで、報告 15〉は数える、支持の表明だけの 1 は保留）・同じ日の理由で数えないとした判定は無い',
  '保留 1,数える 1|15|0',
  (SELECT string_agg(verdict || ' ' || n, ',' ORDER BY verdict) FROM (SELECT j.verdict, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005'
     WHERE a.id BETWEEN 'AC007421' AND 'AC007465' AND a.kind = '他選挙の応援' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_report r JOIN activity a ON a.id = r.activity_id JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
     WHERE a.id BETWEEN 'AC007421' AND 'AC007465' AND a.kind = '他選挙の応援') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%')
UNION ALL SELECT 'B11：新しい活動で日に幅のある街頭活動・清掃を数えていない・観覧として訪れたもの（role 観覧）は数えていない・議長の公務は無い（この期間の P0027 は議長でも副議長でもない）', '0|0|0',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007421' AND 'AC007465' AND a.kind IN ('街頭活動', '地域清掃') AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM activity_participant p JOIN activity_judgment j ON j.activity_id = p.activity_id AND j.person_id = p.person_id AND j.rubric_version_id = 'RV0005' AND j.verdict = '数える'
    WHERE p.activity_id BETWEEN 'AC007421' AND 'AC007465' AND p.role = '観覧') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC007421' AND 'AC007465' AND reason LIKE '%議長%')
UNION ALL SELECT 'B11：X の取得範囲（P0030：MC0097 2024-07-10〜2025-01-13 取り切った・MC0092 は 2024-07-10 までの未取得。P0027：MC0096 2025-02-14〜2025-03-05 取り切った・MC0081 は 2025-02-14 までの未取得。15:17 の回の No results の窓は取り切ったにしていない。12/18 B14 で MC0092 は取り切ったに・MC0081 は 2023-10-26 までに）・前の下端の月（P0030 2025-01・P0027 2025-03）は月全体（12/18 B16 で MC0081 は取り切ったに）',
  'MC0081:2023-05-01〜2023-10-26:取り切った,MC0092:2023-05-01〜2024-07-10:取り切った,MC0096:2025-02-14〜2025-03-05:取り切った,MC0097:2024-07-10〜2025-01-13:取り切った|0',
  (SELECT string_agg(id || ':' || from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY id) FROM media_collection WHERE id IN ('MC0081', 'MC0092', 'MC0096', 'MC0097')) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE (media_account_id = 'MA0099' AND month = '2025-01' OR media_account_id = 'MA0119' AND month = '2025-03') AND is_partial)
UNION ALL SELECT 'B11：未確認事項 OI0183（P0030）は B10 の解決のまま・OI0185（P0027 の今の活動）は読んだ範囲を 2025-02-14 からに広げて未解決のまま（12/18 B14 で 2023-10-26 からに広げたので末尾は 0。12/18 B16 で OI0185 は今の任期の X を読んだので解決）',
  'OI0183:解決:2026-12-17,OI0185:解決:2026-12-18:0',
  (SELECT string_agg(id || ':' || status || ':' || COALESCE(resolved_on::text, '') ||
          CASE id WHEN 'OI0185' THEN ':' || (how_to_resolve LIKE '%X の 2025-02-14〜2026-12-15 の投稿を読んだ%それより前（2023-06-08〜2025-02-14）は続けて読む%')::int ELSE '' END, ',' ORDER BY id)
     FROM open_item WHERE id IN ('OI0183', 'OI0185'))
UNION ALL SELECT 'B11：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC007421' AND 'AC007465'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR010714' AND 'AR010808'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP007421' AND 'AP007465'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ019922' AND 'AJ019966') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B11：新しい要約 95 の写しは 2-28 が全部の行で見る。B11 の要約の最も長いものが 120 文字以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR010714' AND 'AR010808' AND length(summary) > 120);

-- =====================================================================
-- 2-39. B12（運営者 12/18 08:10：招かれた催し・観覧としての来場も活動として数える。data/staging/B12・fixes_B12_20261218.csv。MERGE_REPORT §56）の確かめ。
--   活動の数え方の第4版（RV0006）を足し、第3版（RV0005）の判定を全部写して、第3版で H_SHITEKI（私的な用事か地域行事か）の保留 193 を読み直した 38 を数えるに。
--   第3版の本文と判定はそのまま（本文の頭に置き換えの一文）。AC007326 を AC007428 にまとめた（R50K の AC006462 と同じ作り方）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B12：第4版の行（案・第3版を置き換え）と、第3版の本文の頭の置き換えの一文・第3版の本文に第4版の決まりが無い',
  'RV0006|暫定版 第4版（2026年12月）|案|RV0005|# 議会の外の活動の数え方（暫定版 第4版・2026年12月）|1|0',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0005' AND body LIKE E'%\n\nこの版は、暫定版 第4版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0005' AND (body LIKE '%第4版（2026年12月18日）%' OR body LIKE '%観覧・見学として訪れたものも含みます%'))
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0006')
UNION ALL SELECT 'B12：第4版の判定は活動1つに1行（第3版と同じ活動・同じ人）・第3版の判定の数（AC007326 をまとめた後。12/18 B14 の新しい活動 327 は第5版の判定だけなので、第4版の判定の無い活動は 327。12/18 B16 の 300 も第5版の判定だけで 627）', '7463|7463|1441|0|7463',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0006') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0006') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0006')) || '|' ||
          (SELECT count(*) FROM activity_judgment j6 WHERE j6.rubric_version_id = 'RV0006' AND NOT EXISTS (SELECT 1 FROM activity_judgment j5
             WHERE j5.rubric_version_id = 'RV0005' AND j5.activity_id = j6.activity_id AND j5.person_id = j6.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0005'))
UNION ALL SELECT 'B12：第3版と第4版で判定か理由が違う行は 38 だけで、どれも 第3版 H_SHITEKI の保留 → 第4版 数える（招かれた催し 5・区内の学校・地域の催し 33）。人ごとの数',
  '38|38|5|33|P0003:8,P0004:4,P0005:1,P0012:8,P0013:1,P0014:3,P0025:7,P0027:5,P0030:1',
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE j5.verdict = '保留' AND j5.reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%' AND j6.verdict = '数える') || '|' ||
          count(*) FILTER (WHERE j6.reason LIKE '招かれて訪れた催しのため、件数に含めています。_%') || '|' ||
          count(*) FILTER (WHERE j6.reason LIKE '区内で開かれた学校・地域の催しへの来場のため、件数に含めています。_%') || '|' ||
          (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
             SELECT k6.person_id, count(*) n FROM activity_judgment k6 JOIN activity_judgment k5 ON k5.activity_id = k6.activity_id AND k5.rubric_version_id = 'RV0005'
              WHERE k6.rubric_version_id = 'RV0006' AND (k5.verdict IS DISTINCT FROM k6.verdict OR k5.reason IS DISTINCT FROM k6.reason) GROUP BY 1) x)
     FROM activity_judgment j6 JOIN activity_judgment j5 ON j5.activity_id = j6.activity_id AND j5.person_id = j6.person_id AND j5.rubric_version_id = 'RV0005'
    WHERE j6.rubric_version_id = 'RV0006' AND (j5.verdict IS DISTINCT FROM j6.verdict OR j5.reason IS DISTINCT FROM j6.reason))
UNION ALL SELECT 'B12：第4版の判定ごとの数（第3版から 保留 38 を数えるに）', '保留:2537,参考（公務）:91,参考（本業）:220,数えない:383,数える:4232',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0006' GROUP BY 1) x)
UNION ALL SELECT 'B12：第4版で数えた数（人ごと。第3版から P0003 943→951・P0004 101→105・P0005 195→196・P0012 136→144・P0013 357→358・P0014 52→55・P0025 199→206・P0027 219→224・P0030 118→119、計 4,194→4,232）',
  'P0001:299,P0002:94,P0003:951,P0004:105,P0005:196,P0006:189,P0008:249,P0009:39,P0010:59,P0011:110,P0012:144,P0013:358,P0014:55,P0015:34,P0016:208,P0017:111,P0018:28,P0019:166,P0020:4,P0021:130,P0024:15,P0025:206,P0026:29,P0027:224,P0028:6,P0029:104,P0030:119|4232',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0006' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'B12：第4版で H_SHITEKI（私的な用事か地域行事か）の保留のうち、観覧・観戦・観劇・見物・見学・鑑賞・上映・招待の書き方（理由・題・参加の役 観覧）があるものは、報告に挙げた例外 34 だけ（例外の外は 0）。H_SHITEKI の保留は 193→155',
  '0|34|155',
  (SELECT count(*) FILTER (WHERE a.id NOT IN ('AC000351', 'AC001912', 'AC001939', 'AC002021', 'AC002022', 'AC002128', 'AC002623', 'AC002634', 'AC002639', 'AC003002', 'AC003013', 'AC003087', 'AC003539', 'AC003541', 'AC003549', 'AC004215', 'AC004968', 'AC005057', 'AC005114', 'AC005117', 'AC005122', 'AC005165', 'AC005400', 'AC005770', 'AC006316', 'AC006346', 'AC006363', 'AC006528', 'AC006580', 'AC006717', 'AC007290', 'AC007307', 'AC007324', 'AC007449')) || '|' || count(*) FILTER (WHERE a.id IN ('AC000351', 'AC001912', 'AC001939', 'AC002021', 'AC002022', 'AC002128', 'AC002623', 'AC002634', 'AC002639', 'AC003002', 'AC003013', 'AC003087', 'AC003539', 'AC003541', 'AC003549', 'AC004215', 'AC004968', 'AC005057', 'AC005114', 'AC005117', 'AC005122', 'AC005165', 'AC005400', 'AC005770', 'AC006316', 'AC006346', 'AC006363', 'AC006528', 'AC006580', 'AC006717', 'AC007290', 'AC007307', 'AC007324', 'AC007449')) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0006' AND verdict = '保留' AND reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%')
     FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0006' AND j.verdict = '保留' AND j.reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%'
      AND (j.reason ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待' OR a.title ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待'
           OR EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id AND p.role = '観覧')))
UNION ALL SELECT 'B12：数えるにした 38 の活動の種類はどれも 祭り・地域行事（その他 9・公務の視察・見学 1 を直した）・数えるにした行の参加の役 観覧 の数', '38|20',
  (SELECT count(*) FILTER (WHERE a.kind = '祭り・地域行事') || '|' ||
          (SELECT count(*) FROM activity_participant p JOIN activity_judgment k ON k.activity_id = p.activity_id AND k.rubric_version_id = 'RV0006'
            WHERE p.role = '観覧' AND (k.reason LIKE '招かれて訪れた催しのため、件数に含めています。%' OR k.reason LIKE '区内で開かれた学校・地域の催しへの来場のため、件数に含めています。%'))
     FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0006' AND (j.reason LIKE '招かれて訪れた催しのため、件数に含めています。%' OR j.reason LIKE '区内で開かれた学校・地域の催しへの来場のため、件数に含めています。%'))
UNION ALL SELECT 'B12：第4版の理由はどれも です・ます（す。・ん。で終わる）・新しい理由 38 にかぎかっこ・日付の注・取り方の言葉が無い', '0|0|0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0006' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) FILTER (WHERE reason ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE reason ~ '時点|現在|改めて|改めま|追記|確認した日|2026年') || '|' ||
          count(*) FILTER (WHERE reason ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)')
     FROM activity_judgment WHERE rubric_version_id = 'RV0006' AND (reason LIKE '招かれて訪れた催しのため、件数に含めています。%' OR reason LIKE '区内で開かれた学校・地域の催しへの来場のため、件数に含めています。%'))
UNION ALL SELECT 'B12：第4版の本文の決まり（前書きの改めた一文・祭り・地域行事の観覧と招待の一文・保留の私的な余暇の一文）・議長の公務の決まりは第3版のまま残る・保留とするものの節がある',
  '1|1|1|1|1',
  (SELECT (body LIKE '%第4版（2026年12月18日）で、招かれて訪れた催しと、区内で開かれた学校・地域の催しへの来場を、観覧・見学として訪れたものも含めて数えるように改めました%')::int || '|' ||
          (body LIKE '%- 祭り・地域行事：%招かれて、または議員として訪れた催し（場所を問いません）と、区内で開かれた学校・区・地域の団体などの催し%観覧・見学として訪れたものも含みます。%')::int || '|' ||
          (body LIKE '%私的な用事か活動かを判断できないものには、招かれたことや議員としての出席の記載がなく、私的な余暇とみられるもの%')::int || '|' ||
          (body LIKE '%議長が議長の在任中に議長として行った公務%活動の種類にかかわらず数えます。%')::int || '|' ||
          (body LIKE '%## 保留とするもの%')::int
     FROM rubric_version WHERE id = 'RV0006')
UNION ALL SELECT 'B12：AC007326 を AC007428 にまとめた（活動・判定・参加の行は無い・id_redirect は統合・報告 AR010579 は AC007428 の続報・AC007428 は第3版・第4版・第5版〈12/18 B13〉・第6版〈12/18 B17〉・第7版〈12/24 B33〉・第8版〈12/28 B39〉とも数える）',
  '0|0|0|AC007428:統合|AC007428:続報|数える:数える:数える:数える:数える:数える',
  (SELECT (SELECT count(*) FROM activity WHERE id = 'AC007326') || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC007326') || '|' ||
          (SELECT count(*) FROM activity_participant WHERE activity_id = 'AC007326') || '|' ||
          (SELECT new_id || ':' || kind FROM id_redirect WHERE old_id = 'AC007326') || '|' ||
          (SELECT activity_id || ':' || report_type FROM activity_report WHERE id = 'AR010579') || '|' ||
          (SELECT string_agg(verdict, ':' ORDER BY rubric_version_id) FROM activity_judgment WHERE activity_id = 'AC007428'));

-- =====================================================================
-- 2-40. B13（運営者 12/18 08:49：催し・集まりに出向いたこと自体を活動として数える。総会の来賓・懇親会・AC007267 も。
--   data/staging/B13・fixes_B13_20261218.csv。MERGE_REPORT §57）の確かめ。
--   活動の数え方の第5版（RV0007）を足し、第4版（RV0006）の判定を全部写して、催し・集まりへの出席・来場にあたる保留 567 を数えるに
--   （集まり 355・催し 212）。政党・後援会や議会・区の内部の集まり 12 は理由を改めて保留、参加の記載の無い告知など 23 は「参加を確認できない」の保留に。
--   第4版の本文と判定はそのまま（本文の頭に置き換えの一文）。2-39 の観覧の例外 34 は第4版のもの。第5版で残る例外 13 をここで見る
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B13：第5版の行（案・第4版を置き換え）と、第4版の本文の頭の置き換えの一文・第4版の本文に第5版の決まりが無い',
  'RV0007|暫定版 第5版（2026年12月）|案|RV0006|# 議会の外の活動の数え方（暫定版 第5版・2026年12月）|1|0',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0006' AND body LIKE E'%\n\nこの版は、暫定版 第5版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0006' AND (body LIKE '%第5版（2026年12月18日）%' OR body LIKE '%出向いたこと自体%'))
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0007')
UNION ALL SELECT 'B13：第5版の判定は活動1つに1行（第4版と同じ活動・同じ人）・第4版の判定の数（12/18 B14 で第5版だけの判定 327 を足して 7,790。12/18 B16 で 300 を足して 8,090）', '8090|8090|814|627|7463',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0007') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0007')) || '|' ||
          (SELECT count(*) FROM activity_judgment j7 WHERE j7.rubric_version_id = 'RV0007' AND NOT EXISTS (SELECT 1 FROM activity_judgment j6
             WHERE j6.rubric_version_id = 'RV0006' AND j6.activity_id = j7.activity_id AND j6.person_id = j7.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0006'))
UNION ALL SELECT 'B13：第4版と第5版で判定か理由が違う行は 602 で、どれも第4版の保留。数えるに 567（集まり 355・催し 212）・政治活動などの保留 12・参加を確認できない保留 23。数えるにした人ごとの数',
  '602|602|567|355|212|12|23|P0001:18,P0002:13,P0003:135,P0004:1,P0005:8,P0006:5,P0008:1,P0009:12,P0010:7,P0012:20,P0013:125,P0014:8,P0015:4,P0016:16,P0018:7,P0019:12,P0021:15,P0025:93,P0026:4,P0027:34,P0029:6,P0030:23',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j6.verdict = '保留') || '|' ||
          count(*) FILTER (WHERE j7.verdict = '数える') || '|' ||
          count(*) FILTER (WHERE j7.verdict = '数える' AND j7.reason LIKE '地域や団体の総会・懇親会などの集まりへの出席のため、件数に含めています。%') || '|' ||
          count(*) FILTER (WHERE j7.verdict = '数える' AND j7.reason LIKE '地域や団体の催し・集まりへの参加・来場のため、件数に含めています。%') || '|' ||
          count(*) FILTER (WHERE j7.verdict = '保留' AND j7.reason = '政党・政治団体・後援会などの政治活動の集まりや、議会・区の内部の集まりで、この基準に数え方の定めがないため、保留としています。') || '|' ||
          count(*) FILTER (WHERE j7.verdict = '保留' AND j7.reason = '本人が参加・出席したかを確認できないため、保留としています。') || '|' ||
          (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
             SELECT k7.person_id, count(*) n FROM activity_judgment k7 JOIN activity_judgment k6 ON k6.activity_id = k7.activity_id AND k6.rubric_version_id = 'RV0006'
              WHERE k7.rubric_version_id = 'RV0007' AND k6.verdict = '保留' AND k7.verdict = '数える' GROUP BY 1) x)
     FROM activity_judgment j7 JOIN activity_judgment j6 ON j6.activity_id = j7.activity_id AND j6.person_id = j7.person_id AND j6.rubric_version_id = 'RV0006'
    WHERE j7.rubric_version_id = 'RV0007' AND (j6.verdict IS DISTINCT FROM j7.verdict OR j6.reason IS DISTINCT FROM j7.reason))
UNION ALL SELECT 'B13：第5版の判定ごとの数（第4版から 保留 567 を数えるに。12/18 B14 で 327 を足した。12/18 B16 で 300 を足した）', '保留:2140,参考（公務）:97,参考（本業）:222,数えない:411,数える:5220',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0007' GROUP BY 1) x)
UNION ALL SELECT 'B13：第5版で数えた数（人ごと。第4版の 4,232 から 4,799。12/18 B14 で P0027 258→493・P0030 142→151、計 5,043。12/18 B16 で P0027 493→570・元の議員 P0007 0→100、計 5,220）',
  'P0001:317,P0002:107,P0003:1086,P0004:106,P0005:204,P0006:194,P0007:100,P0008:250,P0009:51,P0010:66,P0011:110,P0012:164,P0013:483,P0014:63,P0015:38,P0016:224,P0017:111,P0018:35,P0019:178,P0020:4,P0021:145,P0024:15,P0025:299,P0026:33,P0027:570,P0028:6,P0029:110,P0030:151|5220',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0007' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'B13：第5版で、総会の来賓・懇親会などの理由の保留は 0。私的か地域行事かの保留は 26 で、観覧・見学・招待などの書き方があるものは例外 13 だけ（区外の博物館・展示の一人での見学、区外の商業施設、交通規制の解除、区外の法要の見学）。12/18 B14 からは B13 までの活動〈AC007465 まで〉で見る（B14 の新しい活動は 2-41）',
  '0|0|13|26',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id <= 'AC007465' AND (reason LIKE '来賓として招かれた地域の団体の総会への出席で%' OR reason LIKE '懇親会・新年会・賀詞交換会などへの出席で%')) || '|' ||
          count(*) FILTER (WHERE a.id NOT IN ('AC001912', 'AC002623', 'AC002634', 'AC003013', 'AC003549', 'AC004215', 'AC005114', 'AC006316', 'AC006363', 'AC006580', 'AC006717', 'AC007290', 'AC007307')) || '|' || count(*) FILTER (WHERE a.id IN ('AC001912', 'AC002623', 'AC002634', 'AC003013', 'AC003549', 'AC004215', 'AC005114', 'AC006316', 'AC006363', 'AC006580', 'AC006717', 'AC007290', 'AC007307')) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id <= 'AC007465' AND verdict = '保留' AND reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%')
     FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0007' AND a.id <= 'AC007465' AND j.verdict = '保留' AND j.reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%'
      AND (j.reason ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待' OR a.title ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待'
           OR EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id AND p.role = '観覧')))
UNION ALL SELECT 'B13：数えるにした 567 の活動の種類（祭り・地域行事 537〈その他・本業・公務の視察・見学などを直した〉・地域の会議 29・消防団 1）・AC007267 は第4版 保留・第5版 数える',
  '地域の会議:29,消防団:1,祭り・地域行事:537|保留:数える',
  (SELECT string_agg(kind || ':' || n, ',' ORDER BY kind) FROM (
     SELECT a.kind, count(*) n FROM activity_judgment j7 JOIN activity_judgment j6 ON j6.activity_id = j7.activity_id AND j6.rubric_version_id = 'RV0006'
       JOIN activity a ON a.id = j7.activity_id WHERE j7.rubric_version_id = 'RV0007' AND j6.verdict = '保留' AND j7.verdict = '数える' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(verdict, ':' ORDER BY rubric_version_id) FROM activity_judgment WHERE activity_id = 'AC007267' AND rubric_version_id IN ('RV0006', 'RV0007'))
UNION ALL SELECT 'B13：第5版の理由はどれも です・ます。理由を改めた 602 にかぎかっこ・日付の注・取り方の言葉が無い', '0|0|0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) FILTER (WHERE j7.reason ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE j7.reason ~ '時点|現在|改めて|改めま|追記|確認した日|2026年') || '|' ||
          count(*) FILTER (WHERE j7.reason ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)')
     FROM activity_judgment j7 JOIN activity_judgment j6 ON j6.activity_id = j7.activity_id AND j6.rubric_version_id = 'RV0006'
    WHERE j7.rubric_version_id = 'RV0007' AND j6.reason IS DISTINCT FROM j7.reason)
UNION ALL SELECT 'B13：第5版の本文の決まり（前書きの改めた一文・祭り・地域行事の集まりの一文・繰り返しにラジオ体操・同じ日の別々の催し・保留の政治活動の一文・保留の私的な用事の一文）・議長の公務と観覧の決まりは第4版のまま残る・保留とするものの節がある',
  '1|1|1|1|1|1|1|1|1',
  (SELECT (body LIKE '%第5版（2026年12月18日）で、地域や団体の催し・集まりに出向いたこと自体を活動として数えるように改め%')::int || '|' ||
          (body LIKE '%- 祭り・地域行事：%出向いたこと自体を活動として数え、地域の団体・学校・業界団体などの総会・懇親会・新年会・賀詞交換会への出席%区外の博物館・展示・試合は、催しや団体の一員として訪れたものに限ります%')::int || '|' ||
          (body LIKE '%（街頭活動、登校の見守り・防犯パトロール、ラジオ体操、消防団の訓練・点検、同じ団体の会議）は、1日に1件と数えます。%')::int || '|' ||
          (body LIKE '%同じ日に別々の催し・集まりに出たものは、それぞれ1件と数えます。%')::int || '|' ||
          (body LIKE '%- この基準に数え方の定めがない種類の活動：政党・政治団体・後援会の活動と集まり（社会運動の集会・行進などを含みます）、議会・区の内部の集まり、講演・研修・展示会%')::int || '|' ||
          (body LIKE '%催し・集まりの要素がなく、私的な用事とみられるもの（店での買い物、私的な食事、家族や個人の旅行、個人の参拝、テレビや配信の視聴、一人での観光や、区外の博物館・展示の見学など）%')::int || '|' ||
          (body LIKE '%議長が議長の在任中に議長として行った公務%活動の種類にかかわらず数えます。%')::int || '|' ||
          (body LIKE '%観覧・見学として訪れたものも含みます。%' AND body NOT LIKE '%懇親会・新年会・賀詞交換会、地域の団体の総会への来賓としての出席%')::int || '|' ||
          (body LIKE '%## 保留とするもの%')::int
     FROM rubric_version WHERE id = 'RV0007');
-- =====================================================================
-- 2-41. B14（X の 12/18 の取得：P0030 2023-05-01〜2024-07-10・P0027 2023-10-26〜2025-02-14。data/staging/B14・fixes_B14_20261218.csv。
--   MERGE_REPORT §58）の確かめ。判定は第5版（RV0007）だけ。同じ活動の繰り返し（街頭活動・見守り・消防団の訓練・同じ団体の会議・ラジオ体操）は 1 日 1 件、
--   他の選挙の応援は選挙ごとに 1 件。催し・集まりへの参加・来場（来賓・懇親会・観覧も）は数える
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B14：新しい活動 327（AC007466〜AC007792）の第5版の判定（人ごと・判定ごと）・第4版より前の判定は無い',
  'P0027:保留 58,参考（公務） 3,数えない 8,数える 235 / P0030:保留 11,参考（本業） 2,数えない 1,数える 9|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id BETWEEN 'AC007466' AND 'AC007792' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC007466' AND 'AC007792')
UNION ALL SELECT 'B14：人ごとの範囲（P0027 は AC007466〜AC007769・P0030 は AC007770〜AC007792）',
  'P0027:AC007466:AC007769:304,P0030:AC007770:AC007792:23',
  (SELECT string_agg(person_id || ':' || a || ':' || b || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, min(activity_id) a, max(activity_id) b, count(*) n FROM activity_participant WHERE activity_id BETWEEN 'AC007466' AND 'AC007792' GROUP BY 1) x)
UNION ALL SELECT 'B14：第5版で数えた新しい活動 244（P0027 235・P0030 9）・数えた数 P0027 258→493・P0030 142→151（12/18 B16 で P0027 493→570）',
  'P0027:235,P0030:9|P0027:570,P0030:151',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM activity_judgment
     WHERE rubric_version_id = 'RV0007' AND verdict = '数える' AND activity_id BETWEEN 'AC007466' AND 'AC007792' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0007' AND verdict = '数える' AND person_id IN ('P0027', 'P0030') GROUP BY 1) x)
UNION ALL SELECT 'B14：X の投稿の報告 531（AR010809〜AR011339）は、出典が X の投稿（検索結果）・人のアカウント（P0027 MA0119・P0030 MA0099）・本文（priv.report_body）あり。うち既にある活動 75 件〈本人HP・ブログの行など〉への 111',
  'P0027:385,P0030:146|0|111:75',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果'
                               OR r.media_account_id <> CASE r.person_id WHEN 'P0027' THEN 'MA0119' ELSE 'MA0099' END
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR010809' AND 'AR011339' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR010809' AND 'AR011339' AND activity_id < 'AC007466')
UNION ALL SELECT 'B14：第5版の理由の分け方（新しい活動）：総会・懇親会などの集まり 12・催し・集まりへの参加・来場 77 は数える、政治活動の集まり 6・私的か地域行事か 6 は保留。来賓・懇親会の理由の保留は全部の活動で 0',
  'H_POL:保留 6,SHITEKI:保留 6,SHUKAI:数える 12,MOYOOSHI:数える 77|0',
  (SELECT string_agg(c || ':' || verdict || ' ' || n, ',' ORDER BY o) FROM (
     SELECT c, verdict, min(o) AS o, count(*) AS n FROM (
       SELECT verdict, CASE WHEN reason LIKE '政党・政治団体・後援会など%' THEN 'H_POL' WHEN reason LIKE '私的な用事か、地域行事%' THEN 'SHITEKI'
                            WHEN reason LIKE '地域や団体の総会・懇親会など%' THEN 'SHUKAI' WHEN reason LIKE '地域や団体の催し・集まりへの参加・来場%' THEN 'MOYOOSHI' END AS c,
              CASE WHEN reason LIKE '政党・政治団体・後援会など%' THEN 1 WHEN reason LIKE '私的な用事か、地域行事%' THEN 2 WHEN reason LIKE '地域や団体の総会・懇親会など%' THEN 3 ELSE 4 END AS o
         FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id BETWEEN 'AC007466' AND 'AC007792') y
      WHERE c IS NOT NULL GROUP BY 1, 2) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND (reason LIKE '来賓として招かれた地域の団体の総会への出席で%' OR reason LIKE '懇親会・新年会・賀詞交換会などへの出席で%'))
UNION ALL SELECT 'B14：集まり・催しの理由で数えた新しい活動の種類は 祭り・地域行事・地域の会議・消防団 だけ。私的か地域行事かの保留 6 のうち観覧・見学などの書き方があるものは 3（企業の常設展示の見学・県の物産のフェアと店の開業日の来訪）',
  '0|3',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007466' AND 'AC007792' AND (j.reason LIKE '地域や団体の総会・懇親会など%' OR j.reason LIKE '地域や団体の催し・集まりへの参加・来場%')
      AND a.kind NOT IN ('祭り・地域行事', '地域の会議', '消防団')) || '|' ||
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0007' AND a.id BETWEEN 'AC007466' AND 'AC007792' AND j.verdict = '保留' AND j.reason LIKE '私的な用事か、地域行事などへの参加かを判断できないため、保留としています。%'
      AND (j.reason ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待' OR a.title ~ '観覧|観戦|観劇|見物|見学|鑑賞|上映|招か|招待'
           OR EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id AND p.role = '観覧')))
UNION ALL SELECT 'B14：他の選挙の応援は選挙ごとに 1 件（新しい 3：衆院選2024 の 1 は数える、2 は保留）・同じ日の理由で数えないとした判定は無い・日に幅のある街頭活動・清掃を数えていない・同じ人の同じ日の街頭活動を 2 件数えていない・議長の公務は無い',
  '保留 2,数える 1|0|0|0|0',
  (SELECT string_agg(verdict || ' ' || n, ',' ORDER BY verdict) FROM (SELECT j.verdict, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007'
     WHERE a.id BETWEEN 'AC007466' AND 'AC007792' AND a.kind = '他選挙の応援' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%') || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007466' AND 'AC007792' AND a.kind IN ('街頭活動', '地域清掃') AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM (SELECT p.person_id, a.start_earliest FROM activity a JOIN activity_participant p ON p.activity_id = a.id
     JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.kind = '街頭活動' AND p.person_id IN ('P0027', 'P0030')
      AND EXISTS (SELECT 1 FROM activity_participant q WHERE q.activity_id = a.id AND q.activity_id BETWEEN 'AC007466' AND 'AC007792')
    GROUP BY 1, 2 HAVING count(*) > 1) d) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC007466' AND 'AC007792' AND reason LIKE '%議長%')
UNION ALL SELECT 'B14：X の取得範囲（P0030：MC0092 2023-05-01〜2024-07-10 を取り切ったにして今の任期を取り切った。P0027：MC0098 2023-10-26〜2025-02-14 取り切った・MC0081 は 2023-10-26 までの未取得）・前の下端の月（P0030 2024-07・P0027 2025-02）は月全体・P0027 の 2023-10 は一部（12/18 B16 で MC0081 は取り切ったに・P0027 の 2023-10 は月全体に）',
  'MC0081:MA0119:2023-05-01〜2023-10-26:取り切った,MC0092:MA0099:2023-05-01〜2024-07-10:取り切った,MC0098:MA0119:2023-10-26〜2025-02-14:取り切った|0|0',
  (SELECT string_agg(id || ':' || media_account_id || ':' || from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY id) FROM media_collection WHERE id IN ('MC0081', 'MC0092', 'MC0098')) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE (media_account_id = 'MA0099' AND month IN ('2023-05', '2024-07') OR media_account_id = 'MA0119' AND month = '2025-02') AND is_partial) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE media_account_id = 'MA0119' AND month = '2023-10' AND is_partial)
UNION ALL SELECT 'B14：未確認事項 OI0185（P0027 の今の活動）は読んだ範囲を 2023-10-26 からに広げて未解決のまま・アカウントの注（MA0099 は今の任期を全部読んだ・MA0119 は 2023-10-26 より前はまだ）（12/18 B16 で OI0185 は今の任期の X を読んだので解決。読んだ範囲の文が変わったので 0、MA0119 は今の任期を全部読んだので 0）',
  'OI0185:解決:0|0|0',
  (SELECT id || ':' || status || ':' || (how_to_resolve LIKE '%X の 2023-10-26〜2026-12-15 の投稿を読んだ%それより前（2023-06-08〜2023-10-26）は続けて読む%')::int FROM open_item WHERE id = 'OI0185') || '|' ||
  (SELECT (note LIKE '%2023-05-01〜2026-12-16 の投稿を読んだ%今の任期の投稿を全部読んだ')::int FROM media_account WHERE id = 'MA0099') || '|' ||
  (SELECT (note LIKE '2023-10-26〜2026-12-15 の投稿を読んだ%2023-10-26 より前はまだ読んでいない')::int FROM media_account WHERE id = 'MA0119')
UNION ALL SELECT 'B14：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC007466' AND 'AC007792'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR010809' AND 'AR011339'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP007466' AND 'AP007792'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ034893' AND 'AJ035219') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B14：新しい要約 531 の写しは 2-28 が全部の行で見る。B14 の要約の最も長いものが 120 文字以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR010809' AND 'AR011339' AND length(summary) > 120);

-- =====================================================================
-- 2-42. B15（MAYOR：中央区長選挙と今の区長の任期の記録。data/staging/MAYOR・fixes_MAYOR_speaker.csv。MERGE_REPORT §59）の確かめ。
--   区長は議員の数（現職 27・任期・賛否の導出）に入らない。区長選は office＝区長・ID に K。生年月日・資産・政治団体は持たない（運営者 12/18）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B15：区長選の選挙の行（office＝区長）・ID の K と office の食い違い・kind は任期満了・2027 は予定', 'E2011K,E2015K,E2019K,E2023K,E2027K|0|5|E2027K',
  (SELECT string_agg(id, ',' ORDER BY id) FROM election WHERE office = '区長') || '|' ||
  (SELECT count(*) FROM election WHERE (id ~ '^E[0-9]{4}K') <> (office = '区長')) || '|' ||
  (SELECT count(*) FROM election WHERE office = '区長' AND kind = '任期満了') || '|' ||
  (SELECT string_agg(id, ',') FROM election WHERE office = '区長' AND status = '予定')
UNION ALL SELECT 'B15：区長選の立候補（選挙ごと）・2023 の無投票当選・区長選の当選者', 'E2011K:5,E2015K:5,E2019K:5,E2023K:1|1|E2011K:P0090,E2015K:P0090,E2019K:P0089,E2023K:P0089',
  (SELECT string_agg(election_id || ':' || n, ',' ORDER BY election_id) FROM (SELECT election_id, count(*) n FROM candidacy WHERE election_id ~ 'K$' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM candidacy WHERE election_id = 'E2023K' AND result = '無投票当選') || '|' ||
  (SELECT string_agg(election_id || ':' || person_id, ',' ORDER BY election_id) FROM candidacy WHERE election_id ~ 'K$' AND result IN ('当選', '無投票当選'))
UNION ALL SELECT 'B15：区長選の得票の合計＝候補者の得票の合計の列（42,907・48,268・52,241）', 'E2011K:42907,E2015K:48268,E2019K:52241|0',
  (SELECT string_agg(e.id || ':' || e.total_candidate_votes::bigint, ',' ORDER BY e.id) FROM election e WHERE e.office = '区長' AND e.total_candidate_votes IS NOT NULL) || '|' ||
  (SELECT count(*) FROM election e WHERE e.office = '区長' AND e.total_candidate_votes IS DISTINCT FROM (SELECT sum(c.votes) FROM candidacy c WHERE c.election_id = e.id))
UNION ALL SELECT 'B15：区長選の投票率（election）と統計（stat_value の中央区長選挙・総数・全年齢）が同じ', '45.59=45.59|45.64=45.64|44.04=44.04',
  (SELECT string_agg(e.turnout_pct || '=' || v.value, '|' ORDER BY e.id) FROM election e
     JOIN stat_value v ON v.stat_name = '中央区長選挙' AND v.measure = '投票率' AND v.category = '総数' AND v.age_group = '全年齢' AND v.area = '中央区' AND v.as_of = e.vote_date
    WHERE e.office = '区長')
UNION ALL SELECT 'B15：区長の任期（2 本。1期目は 2023-04-27 で終わり・2期目は続いている・議席番号なし）', 'T0049:2019-04-27:2023-04-27:f:C2019K-0001|T0050:2023-04-27::t:C2023K-0001|0',
  (SELECT string_agg(t.id || ':' || t.start_earliest || ':' || COALESCE(t.end_earliest::text, '') || ':' || CASE WHEN t.is_ongoing THEN 't' ELSE 'f' END || ':' || t.candidacy_id, '|' ORDER BY t.id)
     FROM term t WHERE t.person_id = 'P0089') || '|' ||
  (SELECT count(*) FROM term t WHERE t.candidacy_id ~ 'K-' AND t.seat_number IS NOT NULL)
UNION ALL SELECT 'B15：任期の人＝立候補の人・区長の任期は区長選の立候補・議員の任期は区議選の立候補（食い違い 0）', '0|0',
  (SELECT count(*) FROM term t JOIN candidacy c ON c.id = t.candidacy_id WHERE c.person_id <> t.person_id) || '|' ||
  (SELECT count(*) FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
    WHERE (t.person_id = 'P0089') <> (e.office = '区長'))
UNION ALL SELECT 'B15：現職の議員（v_person_overview.is_incumbent）は 27 人で区長は入らない・今の区長（is_mayor_incumbent）・区長選の立候補者は議員の数に入らない', '27|0|P0089|12|0',
  (SELECT count(*) FROM v_person_overview WHERE is_incumbent) || '|' ||
  (SELECT count(*) FROM v_person_overview WHERE is_incumbent AND person_id NOT IN (SELECT person_id FROM cur27)) || '|' ||
  (SELECT string_agg(person_id, ',') FROM v_person_overview WHERE is_mayor_incumbent) || '|' ||
  (SELECT count(*) FROM v_person_overview WHERE mayor_candidacies > 0) || '|' ||
  (SELECT count(*) FROM v_person_overview WHERE mayor_candidacies > 0 AND (candidacies > 0 OR has_served OR times_elected_counted > 0 OR terms_counted > 0))
UNION ALL SELECT 'B15：区長に賛否の行が無い（v_person_vote・導出の全会一致も）・区長選の立候補者 12 人にも無い', '0|0',
  (SELECT count(*) FROM v_person_vote WHERE person_id = 'P0089') || '|' ||
  (SELECT count(*) FROM v_person_vote WHERE person_id IN (SELECT person_id FROM v_person_overview WHERE mayor_candidacies > 0))
UNION ALL SELECT 'B15：区長の答弁の話し手（272 発言：区長（山本泰人君）220・山本区長 52。答弁 225・再答弁 47。12/28 B40）・会議の日はどれも 2019-04-27 以降・質問した議員に区長は入らない',
  '281|227|54|232|49|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE speaker_label = '区長（山本泰人君）') || '|' || count(*) FILTER (WHERE speaker_label = '山本区長') || '|' ||
          count(*) FILTER (WHERE role = '答弁') || '|' || count(*) FILTER (WHERE role = '再答弁') FROM speech_remark WHERE speaker_person_id = 'P0089') || '|' ||
  (SELECT count(*) FROM speech_remark r JOIN speech s ON s.id = r.speech_id JOIN meeting m ON m.id = s.meeting_id WHERE r.speaker_person_id = 'P0089' AND m.held_on < '2019-04-27') || '|' ||
  (SELECT count(*) FROM speech WHERE person_id = 'P0089')
UNION ALL SELECT 'B15：答弁の話し手は空か区長か議員（区長と副区長・職員を取り違えていない：話し手が区長の行の書き方に「副区長」が無い）', '0',
  (SELECT count(*) FROM speech_remark WHERE speaker_person_id = 'P0089' AND speaker_label LIKE '%副区長%')::text
UNION ALL SELECT 'B15：区長が出した議案（submitter＝区長）・全会一致でない議決のある議案（data/staging/MAYOR/ref/mayor_bills.csv と同じ）', '768|171',
  (SELECT count(DISTINCT b.id) || '|' || count(DISTINCT b.id) FILTER (WHERE NOT d.is_unanimous) FROM bill b JOIN decision d ON d.bill_id = b.id WHERE b.submitter = '区長')
UNION ALL SELECT 'B15：所信表明（8 行：2019 は第二回、2020〜2026 は第一回）・予算の書き方と数がそろう行・会議の日と会議の行の日が同じ', '8|2019,2020,2021,2022,2023,2024,2025,2026|7|0',
  (SELECT count(*) FROM executive_statement WHERE person_id = 'P0089' AND kind = '所信表明') || '|' ||
  (SELECT string_agg(DISTINCT extract(year FROM held_on)::text, ',') FROM executive_statement) || '|' ||
  (SELECT count(*) FROM executive_statement WHERE general_budget_text IS NOT NULL AND general_budget_yen IS NOT NULL) || '|' ||
  (SELECT count(*) FROM executive_statement x JOIN meeting m ON m.id = x.meeting_id WHERE m.held_on <> x.held_on)
UNION ALL SELECT 'B15：交際費（8 年度 × 8 項目）・年度ごとの「計」＝7 項目の合計（件数・金額）の食い違い', '64|8|0',
  (SELECT count(*) FROM mayor_expense_summary) || '|' || (SELECT count(DISTINCT fiscal_year) FROM mayor_expense_summary) || '|' ||
  (SELECT count(*) FROM (SELECT fiscal_year,
            sum(count) FILTER (WHERE category <> '計') AS c7, sum(amount_yen) FILTER (WHERE category <> '計') AS a7,
            max(count) FILTER (WHERE category = '計') AS ct, max(amount_yen) FILTER (WHERE category = '計') AS at
       FROM mayor_expense_summary GROUP BY 1) x WHERE c7 <> ct OR a7 <> at)
UNION ALL SELECT 'B15：海外出張 1・交際費の明細の表は無い（集計だけ）', '1|0',
  (SELECT count(*) FROM mayor_trip) || '|' ||
  (SELECT count(*) FROM information_schema.tables WHERE table_schema IN ('pub', 'site') AND table_name LIKE 'mayor_expense_item%')
UNION ALL SELECT 'B15：区長の約束（2019：3＋前文、2023：8＋前文）・分野とテーマは pledge_tag にある語・その後の記録 49（議会の記録 46・区の発表 3）＋12/28 B41 の 83', 'C2019K-0001:4,C2023K-0001:9|0|132|区の発表:70,議会の記録:62',
  (SELECT string_agg(candidacy_id || ':' || n, ',' ORDER BY candidacy_id) FROM (SELECT candidacy_id, count(*) n FROM pledge_item WHERE candidacy_id ~ 'K-' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM pledge_item i, regexp_split_to_table(COALESCE(i.field, '') || ';' || COALESCE(i.theme, ''), ';') w
    WHERE i.candidacy_id ~ 'K-' AND w <> '' AND NOT EXISTS (SELECT 1 FROM pledge_tag t WHERE t.name = w)) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id ~ 'K-') || '|' ||
  (SELECT string_agg(kind || ':' || n, ',' ORDER BY kind) FROM (SELECT f.kind, count(*) n FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id ~ 'K-' GROUP BY 1) x)
UNION ALL SELECT 'B15：その後の記録のこちらの文（かぎかっこの引用の外）に判定の語が無い・区の発表（就任あいさつ）の 3 行は引用せず言い換え', '0|0',
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id
    WHERE i.candidacy_id ~ 'K-' AND regexp_replace(regexp_replace(f.what, '「.*」', '', 'g') || ' ' || COALESCE(f.note, ''), '行政評価|区の評価の言葉', '', 'g') ~ '達成|未達成|実現した|実現していない|守った|守られ|果たした|公約違反|評価') || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id ~ 'K-' AND f.kind = '区の発表' AND f.record_type IS NULL AND f.what ~ '[「」]')
UNION ALL SELECT 'B15：持たないもの：区長の生年月日・資産の語・政治団体の表', '0|0|0',
  (SELECT count(*) FROM person WHERE id = 'P0089' AND (birth_earliest IS NOT NULL OR birth_latest IS NOT NULL OR birth_text IS NOT NULL)) || '|' ||
  (SELECT count(*) FROM (SELECT note AS t FROM executive_statement UNION ALL SELECT note FROM mayor_expense_summary UNION ALL SELECT purpose || COALESCE(note, '') FROM mayor_trip
                         UNION ALL SELECT note FROM person WHERE id BETWEEN 'P0089' AND 'P0100' UNION ALL SELECT what || COALESCE(note, '') FROM pledge_followup WHERE id >= 'PF0026') x WHERE t ~ '資産') || '|' ||
  (SELECT count(*) FROM information_schema.tables WHERE table_schema IN ('pub', 'site') AND table_name ~ 'political|seiji')
UNION ALL SELECT 'B15：立候補予定者の election_kind と election.office が合う（区議選↔区議会議員・区長選↔区長）', '0',
  (SELECT count(*) FROM announced_candidate a JOIN election e ON e.id = a.election_id
    WHERE (a.election_kind = '区議選') <> (e.office = '区議会議員'))::text
UNION ALL SELECT 'B15：区長選の推薦（2019 年の選挙公報の記載 8 行。政党の発表ではない）', '8|8',
  (SELECT count(*) FROM endorsement WHERE candidacy_id ~ 'K-') || '|' ||
  (SELECT count(*) FROM endorsement WHERE candidacy_id ~ 'K-' AND note LIKE '%公報%');

-- =====================================================================
-- 2-43. B16（X の 12/18 午後の取得：P0027 2023-05-01〜2023-10-26・元の議員 P0007 2024-10-14〜2025-06-13。data/staging/B16・fixes_B16_20261218.csv。
--   MERGE_REPORT §60）の確かめ。判定は第5版（RV0007）だけ。P0007 は区議会議員の在任（2025-06-13 まで）の活動だけ。
--   元の議員なので任期の行・議員のページは無い（OI0005。活動は MCP の get_member_activities に出る）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B16：新しい活動 300（AC007793〜AC008092）の第5版の判定（人ごと・判定ごと）・第4版より前の判定は無い',
  'P0007:保留 80,参考（公務） 1,数えない 16,数える 100 / P0027:保留 21,参考（公務） 2,数えない 3,数える 77|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id BETWEEN 'AC007793' AND 'AC008092' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0007', 'RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC007793' AND 'AC008092')
UNION ALL SELECT 'B16：人ごとの範囲（P0027 は AC007793〜AC007895・P0007 は AC007896〜AC008092）',
  'P0007:AC007896:AC008092:197,P0027:AC007793:AC007895:103',
  (SELECT string_agg(person_id || ':' || a || ':' || b || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, min(activity_id) a, max(activity_id) b, count(*) n FROM activity_participant WHERE activity_id BETWEEN 'AC007793' AND 'AC008092' GROUP BY 1) x)
UNION ALL SELECT 'B16：第5版で数えた新しい活動 177（P0027 77・P0007 100）・数えた数 P0027 493→570・P0007 0→100',
  'P0007:100,P0027:77|P0007:100,P0027:570',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM activity_judgment
     WHERE rubric_version_id = 'RV0007' AND verdict = '数える' AND activity_id BETWEEN 'AC007793' AND 'AC008092' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0007' AND verdict = '数える' AND person_id IN ('P0007', 'P0027') GROUP BY 1) x)
UNION ALL SELECT 'B16：X の投稿の報告 530（AR011340〜AR011869）は、出典が X の投稿（検索結果）・人のアカウント（P0027 MA0119・P0007 MA0137）・本文（priv.report_body）あり。うち既にある活動 4 件〈P0027 のブログの行・B14 のしばふフェス〉への 7',
  'P0007:393,P0027:137|0|7:4',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果'
                               OR r.media_account_id <> CASE r.person_id WHEN 'P0027' THEN 'MA0119' ELSE 'MA0137' END
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011340' AND 'AR011869' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR011340' AND 'AR011869' AND activity_id < 'AC007793')
UNION ALL SELECT 'B16：第5版の理由の分け方（新しい活動）：集まり・催しへの参加・来場は数える、政治活動の集まり・私的か地域行事か・本人の選挙の選挙運動期間は保留。来賓・懇親会の理由の保留は全部の活動で 0',
  'H_POL:保留 13,SHITEKI:保留 6,SENKYO:保留 1,SHUKAI:数える 17,MOYOOSHI:数える 56|0',
  (SELECT string_agg(c || ':' || verdict || ' ' || n, ',' ORDER BY o) FROM (
     SELECT c, verdict, min(o) AS o, count(*) AS n FROM (
       SELECT verdict, CASE WHEN reason LIKE '政党・政治団体・後援会など%' THEN 'H_POL' WHEN reason LIKE '私的な用事か、地域行事%' THEN 'SHITEKI'
                            WHEN reason LIKE '本人の選挙%' THEN 'SENKYO'
                            WHEN reason LIKE '地域や団体の総会・懇親会など%' THEN 'SHUKAI' WHEN reason LIKE '地域や団体の催し・集まりへの参加・来場%' THEN 'MOYOOSHI' END AS c,
              CASE WHEN reason LIKE '政党・政治団体・後援会など%' THEN 1 WHEN reason LIKE '私的な用事か、地域行事%' THEN 2 WHEN reason LIKE '本人の選挙%' THEN 3
                   WHEN reason LIKE '地域や団体の総会・懇親会など%' THEN 4 ELSE 5 END AS o
         FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND activity_id BETWEEN 'AC007793' AND 'AC008092') y
      WHERE c IS NOT NULL GROUP BY 1, 2) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007' AND (reason LIKE '来賓として招かれた地域の団体の総会への出席で%' OR reason LIKE '懇親会・新年会・賀詞交換会などへの出席で%'))
UNION ALL SELECT 'B16：集まり・催しの理由で数えた新しい活動の種類は 祭り・地域行事・地域の会議・消防団 だけ・他の選挙の応援は選挙ごとに 1 件・同じ日の理由で数えないとした判定は無い・日に幅のある街頭活動・清掃を数えていない・同じ人の同じ日の街頭活動を 2 件数えていない・議長の公務は無い',
  '0|保留 2,数える 1|0|0|0|0',
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007793' AND 'AC008092' AND (j.reason LIKE '地域や団体の総会・懇親会など%' OR j.reason LIKE '地域や団体の催し・集まりへの参加・来場%')
      AND a.kind NOT IN ('祭り・地域行事', '地域の会議', '消防団')) || '|' ||
  (SELECT string_agg(verdict || ' ' || n, ',' ORDER BY verdict) FROM (SELECT j.verdict, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007'
     WHERE a.id BETWEEN 'AC007793' AND 'AC008092' AND a.kind = '他選挙の応援' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE reason LIKE '同じ日に本人が行った別の活動を%') || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.id BETWEEN 'AC007793' AND 'AC008092' AND a.kind IN ('街頭活動', '地域清掃') AND a.start_earliest IS DISTINCT FROM a.start_latest) || '|' ||
  (SELECT count(*) FROM (SELECT p.person_id, a.start_earliest FROM activity a JOIN activity_participant p ON p.activity_id = a.id
     JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0007' AND j.verdict = '数える'
    WHERE a.kind = '街頭活動' AND p.person_id IN ('P0007', 'P0027')
    GROUP BY 1, 2 HAVING count(*) > 1) d) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id BETWEEN 'AC007793' AND 'AC008092' AND reason LIKE '%議長%')
UNION ALL SELECT 'B16：P0007 は区議会議員の在任（2025-06-13 まで）の活動・報告だけ（日・投稿日が 2025-06-14 以後は 0）・2025-06-13 の選挙運動は保留・元の議員なので任期の行は無い・現職は 27 人のまま',
  '0|0|0|27',
  (SELECT count(*) FROM activity a JOIN activity_participant p ON p.activity_id = a.id AND p.person_id = 'P0007'
    WHERE GREATEST(a.start_earliest, a.start_latest, a.end_earliest, a.end_latest) > DATE '2025-06-13') || '|' ||
  (SELECT count(*) FROM activity_report WHERE person_id = 'P0007' AND (posted_on > DATE '2025-06-13' OR event_on > DATE '2025-06-13')) || '|' ||
  (SELECT count(*) FROM term t JOIN candidacy c ON c.id = t.candidacy_id WHERE c.person_id = 'P0007') || '|' ||
  (SELECT count(*) FROM v_person_overview WHERE is_incumbent)
UNION ALL SELECT 'B16：X の取得範囲（P0027：MC0081 2023-05-01〜2023-10-26 を取り切ったにして今の任期を取り切った。P0007：MC0099 2024-10-14〜2025-06-13 取り切った・MC0100 2023-05-01〜2024-10-14 未取得）・P0027 の月は一部が無い・P0007 の月は 2024-10〜2025-06 の 9 か月で一部は 2024-10・2025-06',
  'MC0081:MA0119:2023-05-01〜2023-10-26:取り切った,MC0099:MA0137:2024-10-14〜2025-06-13:取り切った,MC0100:MA0137:2023-05-01〜2024-10-14:未取得|7|9:63:2024-10,2025-06',
  (SELECT string_agg(id || ':' || media_account_id || ':' || from_date || '〜' || to_date || ':' || completeness, ',' ORDER BY id) FROM media_collection WHERE id IN ('MC0081', 'MC0099', 'MC0100')) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE media_account_id = 'MA0119' AND is_partial) || '|' ||
  (SELECT count(DISTINCT month) || ':' || count(*) || ':' || string_agg(DISTINCT month, ',') FILTER (WHERE is_partial) FROM media_monthly WHERE media_account_id = 'MA0137')
UNION ALL SELECT 'B16：未確認事項 OI0185（P0027 の今の活動）は X の今の任期を全部読んだので解決・P0007 の X の 2023-05-01〜2024-10-14 は OI0225（未解決）・アカウントの注（MA0119 は今の任期を全部読んだ・MA0137 は使用中で在任中の 2024-10-14 から読んだ）',
  'OI0185:解決:2026-12-18|OI0225:P0007:MC0100:未解決|0|使用中:1',
  (SELECT id || ':' || status || ':' || resolved_on FROM open_item WHERE id = 'OI0185') || '|' ||
  (SELECT id || ':' || person_id || ':' || target_id || ':' || status FROM open_item WHERE id = 'OI0225') || '|' ||
  (SELECT (note LIKE '2023-05-01〜2026-12-15 の投稿を読んだ%今の任期の投稿を全部読んだ')::int FROM media_account WHERE id = 'MA0119') || '|' ||
  (SELECT state || ':' || (note LIKE '区議会議員の在任中（2023-05-01〜2025-06-13）のうち、2024-10-14〜2025-06-13 の投稿を読んだ%')::int FROM media_account WHERE id = 'MA0137')
UNION ALL SELECT 'B16：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC007793' AND 'AC008092'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011340' AND 'AR011869'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP007793' AND 'AP008092'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ035220' AND 'AJ035519') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B16：新しい要約 530 の写しは 2-28 が全部の行で見る（題で除かない確かめは staging の check_copy16.py）。B16 の要約の最も長いものが 120 文字以下', '0',
  (SELECT count(*)::text FROM activity_report WHERE id BETWEEN 'AR011340' AND 'AR011869' AND length(summary) > 120);

-- =====================================================================
-- 2-44. B17（運営者 12/18 17:32：家族として出た行事・家族の用事は数えない。data/staging/B17・fixes_B17_20261218.csv。MERGE_REPORT §61）の確かめ。
--   活動の数え方の第6版（RV0008）を足し、第5版（RV0007）の判定 8,090 を全部写して、家族として出た行事・家族の用事にあたる 数える 12 を 数えない に。
--   第5版で数える 5,220 を家族の語で拾って読んだ。来賓・PTA や町会などの役員・運営として出たものと、区内の地域・区などの催しに家族と一緒に来場したものは数えるのまま。
--   第5版の本文と判定はそのまま（本文の頭に置き換えの一文）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B17：第6版の行（案・第5版を置き換え）と、第5版の本文の頭の置き換えの一文・第5版の本文に第6版の決まりが無い・置き換えられていない版は今の版（12/24 B33 から第7版、12/28 B39 から第8版）だけ',
  'RV0008|暫定版 第6版（2026年12月）|案|RV0007|# 議会の外の活動の数え方（暫定版 第6版・2026年12月）|1|0|RV0003,RV0010',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0007' AND body LIKE E'%\n\nこの版は、暫定版 第6版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0007' AND (body LIKE '%第6版（2026年12月18日）%' OR body LIKE '%家族として出た行事%')) || '|' ||
          (SELECT string_agg(r.id, ',' ORDER BY r.id) FROM rubric_version r WHERE NOT EXISTS (SELECT 1 FROM rubric_version s WHERE s.supersedes_id = r.id))
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0008')
UNION ALL SELECT 'B17：第6版の判定は活動1つに1行（第5版と同じ活動・同じ人）・第5版の判定の数', '8151|8151|753|61|8090',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0008') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0008') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0008')) || '|' ||
          (SELECT count(*) FROM activity_judgment j8 WHERE j8.rubric_version_id = 'RV0008' AND NOT EXISTS (SELECT 1 FROM activity_judgment j7
             WHERE j7.rubric_version_id = 'RV0007' AND j7.activity_id = j8.activity_id AND j7.person_id = j8.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0007'))
UNION ALL SELECT 'B17：第5版と第6版で判定か理由が違う行は 12 で、どれも第5版の 数える → 第6版の 数えない（理由は家族として出た行事・家族の用事）。人ごと・活動（12/22 B28 で P0030 の AC007264・AC007318 を第6版だけ 保留→参考（本業）にしたので、違う行は 14）',
  '14|12|12|P0002:1,P0003:1,P0007:5,P0012:4,P0030:3|AC002423, AC002639, AC004932, AC004983, AC005041, AC005106, AC007264, AC007318, AC007770, AC007898, AC007921, AC007972, AC008041, AC008057',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j7.verdict = '数える' AND j8.verdict = '数えない') || '|' ||
          count(*) FILTER (WHERE j8.reason LIKE '家族として出た行事・家族の用事のため、件数に含めていません。%') || '|' ||
          (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (
             SELECT k8.person_id, count(*) n FROM activity_judgment k8 JOIN activity_judgment k7 ON k7.activity_id = k8.activity_id AND k7.rubric_version_id = 'RV0007'
              WHERE k8.rubric_version_id = 'RV0008' AND k7.verdict IS DISTINCT FROM k8.verdict GROUP BY 1) x) || '|' ||
          string_agg(j8.activity_id, ', ' ORDER BY j8.activity_id)
     FROM activity_judgment j8 JOIN activity_judgment j7 ON j7.activity_id = j8.activity_id AND j7.person_id = j8.person_id AND j7.rubric_version_id = 'RV0007'
    WHERE j8.rubric_version_id = 'RV0008' AND (j7.verdict IS DISTINCT FROM j8.verdict OR j7.reason IS DISTINCT FROM j8.reason))
UNION ALL SELECT 'B17：第6版の判定ごとの数（第5版から 数える 12 を数えないに）', '保留:2162,参考（公務）:97,参考（本業）:226,数えない:423,数える:5243',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0008' GROUP BY 1) x)
UNION ALL SELECT 'B17：第6版で数えた数（人ごと。第5版の 5,220 から 5,208：P0002 107→106・P0003 1086→1085・元の議員 P0007 100→95・P0012 164→160・P0030 151→150）',
  'P0001:318,P0002:107,P0003:1104,P0004:107,P0005:205,P0006:194,P0007:95,P0008:250,P0009:51,P0010:68,P0011:111,P0012:160,P0013:484,P0014:63,P0015:38,P0016:226,P0017:111,P0018:35,P0019:178,P0020:4,P0021:145,P0024:15,P0025:303,P0026:33,P0027:572,P0028:6,P0029:110,P0030:150|5243',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0008' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'B17：数えないにした 12 の参加はどれも 参加・観覧（来賓・運営・主催は無い）。第6版で数えるのうち、参加・理由・題に保護者として・付き添い・家族で などの書き方があるのは例外 1 だけ（AC006257 区内の地域の催しに家族と参加）',
  '参加:4,観覧:8|0|AC006257',
  (SELECT string_agg(role || ':' || n, ',' ORDER BY role) FROM (SELECT p.role, count(*) n FROM activity_participant p
      WHERE p.activity_id IN ('AC002423', 'AC002639', 'AC004932', 'AC004983', 'AC005041', 'AC005106', 'AC007770', 'AC007898', 'AC007921', 'AC007972', 'AC008041', 'AC008057') GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_participant p WHERE p.activity_id IN ('AC002423', 'AC002639', 'AC004932', 'AC004983', 'AC005041', 'AC005106', 'AC007770', 'AC007898', 'AC007921', 'AC007972', 'AC008041', 'AC008057') AND p.role IN ('来賓', '運営', '主催')) || '|' ||
  (SELECT string_agg(j.activity_id, ',' ORDER BY j.activity_id) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
     LEFT JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0008' AND j.verdict = '数える'
      AND (COALESCE(p.self_framing, '') || COALESCE(p.note, '') || COALESCE(j.reason, '') || COALESCE(a.note, '') || a.title) ~ '保護者として|付き添い|家族で|家族と|子と|子連れ|帰省')
UNION ALL SELECT 'B17：第6版の理由はどれも です・ます。理由を改めた 12 にかぎかっこ・日付の注・取り方の言葉が無い', '0|0|0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) FILTER (WHERE j8.reason ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE j8.reason ~ '時点|現在|改めて|改めま|追記|確認した日|2026年') || '|' ||
          count(*) FILTER (WHERE j8.reason ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)')
     FROM activity_judgment j8 JOIN activity_judgment j7 ON j7.activity_id = j8.activity_id AND j7.rubric_version_id = 'RV0007'
    WHERE j8.rubric_version_id = 'RV0008' AND j7.reason IS DISTINCT FROM j8.reason)
UNION ALL SELECT 'B17：第6版の本文の決まり（前書きの改めた一文・祭り・地域行事の家族の一文・数えないものの家族の項目と来賓・役員・運営の例外と区内の催しの例外）・第5版の決まりは残る・運営の中の呼び名が無い',
  '1|1|1|1|1|1|1|0',
  (SELECT (body LIKE '%第6版（2026年12月18日）で、家族として出た行事と家族の用事は数えないことを定めました%')::int || '|' ||
          (body LIKE '%- 祭り・地域行事：%区外の博物館・展示・試合は、催しや団体の一員として訪れたものに限ります）。家族として出た行事と家族の用事は含みません（下の「数えないもの」）。%')::int || '|' ||
          (body LIKE '%## 数えないもの%- 家族として出た行事と家族の用事：家族が通う学校・園・教室や、家族が入るクラブ・チームの行事%保護者・家族として出たもの、家族が出る催しへの付き添い、家族での行楽・外出%## 保留とするもの%')::int || '|' ||
          (body LIKE '%来賓として招かれたものと、PTA・町会・地域の団体などの役員・運営として出たものは、家族が通う学校・園の行事でも数えます。%')::int || '|' ||
          (body LIKE '%区内で開かれた地域・学校・区などの催しに本人が来場したものは、家族が一緒でも数えます。%')::int || '|' ||
          (body LIKE '%出向いたこと自体を活動として数え%' AND body LIKE '%同じ日に別々の催し・集まりに出たものは、それぞれ1件と数えます。%')::int || '|' ||
          (body LIKE '%議長が議長の在任中に議長として行った公務%')::int || '|' ||
          (body ~ ('運営者|B17|RV0|' || 'Nana' || 'P|AI|取得|収集'))::int
     FROM rubric_version WHERE id = 'RV0008');
-- =====================================================================
-- 2-45. B19（運営者 12/18 20:41：選挙公報を読んでよく分からなかった、を無くす。data/staging/B19・fixes_B19_20261218.csv。MERGE_REPORT §63）の確かめ。
--   選挙公報の書き起こしの未確認事項 29（OI0104〜OI0133、OI0114 は公約の分け方の問いなので残す）を、印刷の字と表記の決まりに当てて 解決 に。
--   表記の決まり（data/staging/B19/scripts/kouhou_norm.py）を公報の書き起こしのセル全部に当てた（172 値）。字は変えていない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B19：公報の書き起こしの未確認事項 29 は 解決（2026-12-18）・OI0114 は 未解決のまま（12/19 B20 で解決したので 0。2-46）・問いと解き方に読めなかった事情の言葉が無い（どの状態でも）',
  '29|0|0',
  (SELECT count(*) FROM open_item WHERE id IN ('OI0104','OI0105','OI0106','OI0107','OI0108','OI0109','OI0110','OI0111','OI0112','OI0113','OI0115','OI0116','OI0117','OI0118','OI0119','OI0120','OI0121','OI0122','OI0123','OI0124','OI0125','OI0126','OI0127','OI0128','OI0129','OI0130','OI0131','OI0132','OI0133') AND status = '解決' AND resolved_on = DATE '2026-12-18') || '|' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0114' AND status = '未解決') || '|' ||
  (SELECT count(*) FROM open_item WHERE (question || ' ' || COALESCE(how_to_resolve, '')) ~ '読めな|自信のな|自信なし|自信が|判読|OCR|書き起こしで|画像を拡大|拡大して|解像度|つぶれ|潰れ|にじ(ん|み)')
UNION ALL SELECT 'B19：公報の書き起こしの文（公約の文・柱と中見出し・経歴の組織・役・期間・肩書・推薦の名前）に、全角の英数字・半角の中黒・～ ~・〇・全角の空白・半角のかっこ・2つの空白が無い／英数字にはさまれていない半角の記号が無い／和文と英数字の間の空白が無い（肩書の区切りの EN0009 を除く）',
  '0|0|0',
  (SELECT count(*) FROM (
     SELECT text AS v FROM site.pledge_text WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT category_major FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT category FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT organization FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT role FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT start_text FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT end_text FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT main FROM occupation_claim WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT endorser_name FROM endorsement WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') AND id <> 'EN0077') x WHERE v ~ '[０-９Ａ-Ｚａ-ｚ･～~〇◯　()\[\]．，％]|  ') || '|' ||
  (SELECT count(*) FROM (
     SELECT text AS v FROM site.pledge_text WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT category_major FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT category FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT organization FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT role FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT main FROM occupation_claim WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')) x WHERE v ~ '(^|[^0-9A-Za-z])[!?:;&/#！？：；＆／＃]?[!?:;&/#]|[!?:;&/#]([^0-9A-Za-z]|$)') || '|' ||
  (SELECT count(*) FROM (
     SELECT text AS v FROM site.pledge_text WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT category_major FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT category FROM pledge_item WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT organization FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') UNION ALL SELECT start_text FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')
     UNION ALL SELECT endorser_name FROM endorsement WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') AND id NOT IN ('EN0009', 'EN0077')) x WHERE v ~ '[ぁ-んァ-ヶ一-龥々〜（）［］「」『』、。・！？：；＆／＃] [0-9A-Za-z]|[0-9A-Za-z.] [ぁ-んァ-ヶ一-龥々〜（）［］「」『』、。・！？：；＆／＃]')
UNION ALL SELECT 'B19：公報の出典 5 行の説明に表記の決まりの一文・about と同じ一文の頭',
  '5',
  (SELECT count(*)::text FROM source WHERE id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') AND description LIKE '%書き起こしの表記：字は印刷の字体のまま。英字・数字は半角、かっこと！？：＆／＃は全角%語句の区切りの空きは幅にかかわらず空白1つ。')
UNION ALL SELECT 'B19：確かめた字（髙原静子・国士舘・麹町学園・1965 年の生年の引用・羅針盤・共同建て替え）と、揃えた値の例（小型船舶免許1級・（株）ゴールドウイン・産後うつ対策 障がい児（者）・AI時代）',
  '髙原静子|国士舘大学政経学部経済学科|1|1|1|1|小型船舶免許1級|（株）ゴールドウイン|1|1',
  (SELECT endorser_name FROM endorsement WHERE id = 'EN0037') || '|' || (SELECT organization FROM career WHERE id = 'CR0151') || '|' ||
  (SELECT count(*) FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570') AND organization LIKE '麹町学園%') || '|' ||
  (SELECT count(*) FROM fact_source WHERE id = 'SL001891' AND note = '「1965年 中央区月島生まれ」') || '|' ||
  (SELECT count(*) FROM site.pledge_text WHERE source_id = 'S001318' AND text = '羅針盤になります。') || '|' ||
  (SELECT count(*) FROM site.pledge_text WHERE source_id = 'S001318' AND text LIKE '%狭い敷地での共同建て替えに対する補助制度創設や%中低層のまちづくりを%') || '|' ||
  (SELECT organization FROM career WHERE id = 'CR0206') || '|' || (SELECT organization FROM career WHERE id = 'CR0269') || '|' ||
  (SELECT count(*) FROM site.pledge_text WHERE pledge_item_id = 'PI000322' AND text LIKE '%産後うつ対策 障がい児（者）と家族の支援%') || '|' ||
  (SELECT count(*) FROM site.pledge_text WHERE pledge_item_id = 'PI000278' AND text LIKE 'AI時代に社会人となる子どもたちへ 公教育の充実をはかります%')
UNION ALL SELECT 'B19：経歴の注の本人のサイトなどの引用はそのまま（公報の引用だけを揃えた）・公報の行の数は変わらない（公約の文 381・経歴 257・推薦 80。公約の文は 12/19 B20 で 1 足して 382。経歴は 12/28 B40 で二重の 23 をまとめて 234）',
  '1|406|244|80',
  (SELECT count(*) FROM career WHERE id = 'CR0073' AND note LIKE '%食い違いあり：本人のページのプロフィールは「鉄鋼会社でＯＬを12年」') || '|' ||
  (SELECT count(*) FROM site.pledge_text WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')) || '|' || (SELECT count(*) FROM career WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570')) || '|' ||
  (SELECT count(*) FROM endorsement WHERE source_id IN ('S000029', 'S000757', 'S001317', 'S001318', 'S012570'));
-- =====================================================================
-- 2-46. B20（12/19：未確認事項 OI0114。P0019 の 2023 年の選挙公報に公約の項目の一覧が無い。data/staging/B20・fixes_B20_20261219.csv。MERGE_REPORT §64）の確かめ。
--   公報のほかの欄と同じ決まり（実績・スローガンは公約に入れない）で、吹き出しの本文のこれからの約束の一文を 前文・約束の仕方 の 1 行に
--   （区長選 2019 の公報 PI000459・P0001 のマニフェスト PI000077 と同じ扱い）。公約の項目は 0
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B20：OI0114 は 解決（2026-12-19）・未解決の公報の公約の分け方の問いが無い',
  '解決|2026-12-19|0',
  (SELECT status || '|' || resolved_on FROM open_item WHERE id = 'OI0114') || '|' ||
  (SELECT count(*) FROM open_item WHERE status = '未解決' AND question LIKE '%選挙公報%公約の項目の一覧が無い%')
UNION ALL SELECT 'B20：C2023-0019 の行は 前文・約束の仕方 の 1 行だけ（seq 前文・分野とテーマなし・公報 S001317 の p.1・抜粋）、原文は公報の一文のまま（md5）',
  '1|0|前文|前文・約束の仕方|S001317|本文|1|true|1',
  (SELECT count(*) FROM pledge_item WHERE candidacy_id = 'C2023-0019') || '|' ||
  (SELECT count(*) FROM pledge_item WHERE candidacy_id = 'C2023-0019' AND kind = '公約') || '|' ||
  (SELECT i.seq || '|' || i.kind || '|' || s.source_id || '|' || s.locator || '|' || s.page || '|' || s.is_excerpt
     FROM pledge_item i JOIN pledge_source s ON s.pledge_item_id = i.id
    WHERE i.candidacy_id = 'C2023-0019' AND i.field IS NULL AND i.theme IS NULL AND i.category_major IS NULL) || '|' ||
  (SELECT count(*) FROM site.v_pledge_text WHERE candidacy_id = 'C2023-0019' AND display = '原文（抜粋）'
      AND md5(text) = 'e7b41e0c9b7c5397164190c6eb9aa0dc')   -- 公報の吹き出しの本文の最後の一文（原文は配らないので md5 で比べる）
UNION ALL SELECT 'B20：前文・約束の仕方 の行（P0001・P0019・区長 2）・配る文（pledge_item.note・pledge_source.note・open_item）に足した原文の一文が無い',
  'C2019K-0001,C2023-0009,C2023-0019,C2023K-0001|0',
  (SELECT string_agg(candidacy_id, ',' ORDER BY candidacy_id) FROM pledge_item WHERE kind = '前文・約束の仕方') || '|' ||
  (SELECT count(*) FROM (SELECT note AS v FROM pledge_item UNION ALL SELECT note FROM pledge_source
                         UNION ALL SELECT question || ' ' || COALESCE(how_to_resolve, '') FROM open_item) x
    WHERE v LIKE '%お役に立てるよう%' OR v LIKE '%働いて参ります%');
-- =====================================================================
-- 2-47. B21（12/20：青木かの P0006 の、今期限りで引退し次の区議選に立候補しない旨の本人の表明。data/staging/B21・MERGE_REPORT §65）の確かめ。
--   新しい表 candidacy_intent（次の選挙への本人の表明）。政党の発表（announced_candidate）・立候補の届出（candidacy）には入れない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B21：本人の表明（12/28 B41 で奥村 あきこと区長の答弁を足して 3 行。CI0001 P0006・E2027 区議会議員 予定・立候補しない・表明・2026-12-19〜2026-12-20）、本人は現職',
  '3|CI0001|P0006|E2027|区議会議員|予定|立候補しない|表明|2026-12-19|2026-12-20|true',
  (SELECT count(*) FROM candidacy_intent) || '|' ||
  (SELECT ci.id || '|' || ci.person_id || '|' || ci.election_id || '|' || e.office || '|' || e.status || '|' || ci.intent || '|' || ci.status
          || '|' || ci.stated_earliest || '|' || ci.stated_latest || '|' || o.is_incumbent
     FROM candidacy_intent ci JOIN election e ON e.id = ci.election_id JOIN v_person_overview o ON o.person_id = ci.person_id
    WHERE ci.id = 'CI0001')
UNION ALL SELECT 'B21：表明の出典は本人のブログ（本人・一次・記事の URL）、X の告知は補足の 1 行（本人・一次・本人の X のアカウントの投稿）',
  'S013112|本人|一次|https://ameblo.jp/kano-aoki/entry-12987926880.html|S013113|補足|本人|一次|1',
  (SELECT s.id || '|' || s.author_type || '|' || s.primary_kind || '|' || s.url FROM candidacy_intent ci JOIN source s ON s.id = ci.source_id WHERE ci.id = 'CI0001') || '|' ||
  (SELECT string_agg(f.source_id || '|' || f.role || '|' || s.author_type || '|' || s.primary_kind, ',') FROM fact_source f JOIN source s ON s.id = f.source_id
    WHERE f.target_table = 'candidacy_intent' AND f.target_id = 'CI0001') || '|' ||
  (SELECT count(*) FROM source s JOIN media_account m ON m.person_id = 'P0006' AND m.platform = 'x'
    WHERE s.id = 'S013113' AND s.url LIKE m.url || '/status/%')
UNION ALL SELECT 'B21：政党の発表・立候補の届出に混ぜていない（P0006 の announced_candidate 0・E2027 の candidacy 0）、表明の選挙は区議会議員の予定の選挙だけ',
  '0|0|0',
  (SELECT count(*) FROM announced_candidate WHERE person_id = 'P0006') || '|' ||
  (SELECT count(*) FROM candidacy WHERE election_id = 'E2027') || '|' ||
  (SELECT count(*) FROM candidacy_intent ci JOIN election e ON e.id = ci.election_id
    WHERE e.status <> '予定' OR (e.office = '区長') <> (ci.election_id LIKE 'E____K%'))
UNION ALL SELECT 'B21：要旨は短い中立の文（80 字以内・「」なし）、本人のブログの本文の長い写しが無い',
  'true|0',
  (SELECT bool_and(length(summary) <= 80 AND summary NOT LIKE '%「%') FROM candidacy_intent)::text || '|' ||
  (SELECT count(*) FROM candidacy_intent WHERE summary || COALESCE(note, '') LIKE '%民間も65歳で退職%' OR summary || COALESCE(note, '') LIKE '%後継の若い方々%');
-- =====================================================================
-- 2-48. B22（12/20：運営者「青木さんの年齢は決めていいよ」。P0006 の生年月日を本人のブログ S013112 の「今日12月20日65歳になりました」から確定。MERGE_REPORT §66）の確かめ。
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B22：P0006 の生年月日は 1961-12-20（推定ではない・確定の注）、根拠は本人のブログ S013112（論理的に確定）、前の推定の幅の根拠 S000026 は補足に',
  '1961-12-20|1961-12-20|false|true|S013112:根拠,S000026:補足',
  (SELECT birth_earliest || '|' || birth_latest || '|' || birth_estimated || '|' || (birth_text LIKE '%確定%') FROM person WHERE id = 'P0006') || '|' ||
  (SELECT string_agg(source_id || ':' || role, ',' ORDER BY role <> '根拠', id) FROM fact_source
    WHERE target_table = 'person' AND target_id = 'P0006' AND target_column = 'birth')
UNION ALL SELECT 'B22：確定した日は前の推定の幅（1961-04-01〜1962-04-30）の中・2026-12-20 に満 65 歳・立候補の年齢（投票日の満年齢）4 回とも合う',
  'true|65|4|4',
  ('1961-12-20'::date BETWEEN '1961-04-01' AND '1962-04-30')::text || '|' ||
  extract(year FROM age('2026-12-20'::date, '1961-12-20'::date))::int || '|' ||
  (SELECT count(*) FROM candidacy WHERE person_id = 'P0006') || '|' ||
  (SELECT count(*) FROM candidacy c JOIN election e ON e.id = c.election_id JOIN person p ON p.id = c.person_id
    WHERE c.person_id = 'P0006' AND c.age = extract(year FROM age(e.vote_date, p.birth_earliest))::int);
-- =====================================================================
-- 12/21 からの X の回（プロフィールの投稿と返信の一覧。取得範囲 MC0101〜）を見るビュー。2-49 より後の、月ごとの注・アカウントの注・数の確かめに使う（12/22 B26）。
--   決め打ちの時刻・出典を書かず、取得範囲の行（回ごと・アカウントごとに 1 行）から、今あるべき値を出して比べる。回が進んでも、直しが正しく当たっていれば通る。
--   xrun       ：回の行。lo・hi は取得範囲の注の日時、n はその回の本人の投稿とリポストと地域情報の自動の要約の数（範囲の出典の注）
--   xrun_note  ：アカウントの注の「〜<日> の投稿を読んだ（<出典>・…）」の <日> がそのアカウントの最後の回の日で、出典の先頭が「後の回（新しい順）→ その回」と 1 つずつ同じか
--   xrun_month ：その回の月の「全部」の行（後の回で初めてできた行は除く）。ok は、その月が続いている間は 一部 で「確認した範囲」の終わりがそのアカウントの最後の回の日時と同じ、
--                次の月まで読んだ回があれば 一部 でない。total_ok は 全部 が 6 種類の合計と同じか。at_run は、今の数から後の回の分を引いた、その回の後の数
--                （月をまたぐ回は、またいだ回の分までの幅を許す）
CREATE TEMP VIEW xrun AS
  SELECT c.id, c.media_account_id, c.source_id, c.from_date, c.to_date,
         (regexp_match(c.note, '^([0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2})〜'))[1] AS lo,
         (regexp_match(c.note, '〜([0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}) の投稿を、プロフィールの投稿と返信の一覧で確認した'))[1] AS hi,
         (regexp_match(s.note, 'この期間の本人の投稿は ([0-9]+) 件'))[1]::int + coalesce((regexp_match(s.note, '、リポストは ([0-9]+) 件'))[1]::int, 0)
           + coalesce((regexp_match(s.note, '、地域情報の自動の要約は ([0-9]+) 件'))[1]::int, 0) AS n
    FROM media_collection c JOIN source s ON s.id = c.source_id
   WHERE c.id >= 'MC0101' AND s.title LIKE 'X のプロフィールの投稿と返信の一覧（%';
CREATE TEMP VIEW xrun_note AS
  SELECT r.id AS run_id, r.media_account_id,
         coalesce(x.p[1] = (SELECT max(o.to_date)::text FROM xrun o WHERE o.media_account_id = r.media_account_id)
                  AND (string_to_array(x.p[2], '・'))[1:cardinality(q.src)] = q.src, FALSE) AS ok
    FROM xrun r JOIN media_account m ON m.id = r.media_account_id,
         LATERAL (SELECT regexp_match(m.note, '〜([0-9]{4}-[0-9]{2}-[0-9]{2}) の投稿を読んだ（([^）]*)）') AS p) x,
         LATERAL (SELECT array_agg(o.source_id ORDER BY o.id DESC) AS src FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id >= r.id) q;
CREATE TEMP VIEW xrun_month AS
  SELECT r.id AS run_id, r.media_account_id, mm.month,
         CASE WHEN l.over THEN NOT mm.is_partial
              ELSE mm.is_partial AND coalesce(mm.note = '確認した範囲: ' || substr(mm.month, 6) || '-01〜' || substr(l.hi, 6), FALSE) END AS ok,
         mm.count = (SELECT sum(t.count) FROM media_monthly t WHERE t.media_account_id = mm.media_account_id AND t.month = mm.month AND t.post_type <> '全部') AS total_ok,
         mm.count - l.n_in AS at_run_max, mm.count - l.n_in - l.n_over AS at_run_min
    FROM xrun r JOIN media_monthly mm ON mm.media_account_id = r.media_account_id AND mm.month = to_char(r.to_date, 'YYYY-MM') AND mm.post_type = '全部',
         LATERAL (SELECT max(o.hi) AS hi, bool_or(to_char(o.to_date, 'YYYY-MM') > mm.month) AS over,
                         coalesce(sum(o.n) FILTER (WHERE o.id > r.id AND to_char(o.to_date, 'YYYY-MM') = mm.month), 0) AS n_in,
                         coalesce(sum(o.n) FILTER (WHERE o.id > r.id AND to_char(o.from_date, 'YYYY-MM') = mm.month AND to_char(o.to_date, 'YYYY-MM') > mm.month), 0) AS n_over
                    FROM xrun o WHERE o.media_account_id = r.media_account_id) l
   WHERE NOT EXISTS (SELECT 1 FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id > r.id AND o.source_id = mm.source_id);
-- 2-49. B23（X の 12/21 の取得：24 人の新しいポスト。プロフィールの投稿と返信の一覧。data/staging/B23・fixes_B23_20261221.csv。MERGE_REPORT §67）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008093〜AC008137・報告 AR011870〜AR011928・出典 S013114〜S013195・取得範囲 MC0101〜MC0124
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B23：新しい活動 45（AC008093〜AC008137）の第6版の判定（人ごと・判定ごと）・ほかの版の判定は無い（12/22 B26 で P0002 の AC008096 を 数えない→数える）',
  'P0001:参考（本業） 1,数える 1 / P0002:保留 1,数える 1 / P0003:保留 2,数える 16 / P0004:数える 1 / P0005:保留 4,数える 1 / P0008:保留 3 / P0010:数える 1 / P0012:保留 1 / P0013:保留 1 / P0016:数える 2 / P0021:保留 1 / P0025:保留 2,数える 2 / P0027:保留 1,数える 2 / P0030:保留 1|0',
  (SELECT string_agg(x.v, ' / ' ORDER BY x.v) FROM (
     SELECT j.person_id || ':' || string_agg(j.verdict || ' ' || j.n, ',' ORDER BY j.verdict) AS v FROM (
       SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND activity_id BETWEEN 'AC008093' AND 'AC008137' GROUP BY 1, 2) j
     GROUP BY j.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC008093' AND 'AC008137')
UNION ALL SELECT 'B23：第6版で数えた新しい活動 27（P0003 16 など。12/22 B26 で P0002 の AC008096 を足した）・議長の公務は P0027 の 1・集まり 3・催し 2・他の選挙の応援は無い',
  'P0001:1,P0002:1,P0003:16,P0004:1,P0005:1,P0010:1,P0016:2,P0025:2,P0027:2|GICHO 1,MOYOOSHI 2,SHUKAI 3,other 18|0',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM activity_judgment
     WHERE rubric_version_id = 'RV0008' AND verdict = '数える' AND activity_id BETWEEN 'AC008093' AND 'AC008137' GROUP BY 1) x) || '|' ||
  (SELECT string_agg(c || ' ' || n, ',' ORDER BY c) FROM (SELECT CASE WHEN reason LIKE '議長の在任中%' THEN 'GICHO' WHEN reason LIKE '地域や団体の総会%' THEN 'SHUKAI'
       WHEN reason LIKE '地域や団体の催し%' THEN 'MOYOOSHI' WHEN reason LIKE '家族として%' THEN 'KAZOKU' ELSE 'other' END c, count(*) n
     FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND activity_id BETWEEN 'AC008093' AND 'AC008137' AND reason IS NOT NULL GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity WHERE id BETWEEN 'AC008093' AND 'AC008137' AND kind = '他選挙の応援')
UNION ALL SELECT 'B23：X の投稿の報告 59（AR011870〜AR011928）は、出典が X の投稿（一覧から・2026-12-21）・人の使用中の X のアカウント・本文（priv.report_body）あり。うち既にある活動 4 件への 7',
  'P0001:4,P0002:7,P0003:19,P0004:1,P0005:9,P0008:3,P0010:1,P0012:3,P0013:1,P0016:2,P0021:1,P0025:4,P0027:3,P0030:1|0|7:4',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-21'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011870' AND 'AR011928' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR011870' AND 'AR011928' AND activity_id < 'AC008093')
UNION ALL SELECT 'B23：取得範囲 MC0101〜MC0124 は 24 アカウントに 1 行ずつ（取り切った・2026-12-21 まで）・前の範囲と隙間が無い・出典 82 のうち範囲の出典 24（プロフィールの投稿と返信の一覧）・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|0|24|82|24|82|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND to_date = DATE '2026-12-21' AND collected_on = DATE '2026-12-21') || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM media_collection o WHERE o.media_account_id = c.media_account_id AND o.id < 'MC0101' AND o.to_date >= c.from_date)) || '|' ||
          count(DISTINCT media_account_id)
     FROM media_collection c WHERE id BETWEEN 'MC0101' AND 'MC0124') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013114' AND 'S013195') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B23：2026-12 の月ごとの数（21 アカウント。行の無い P0015・P0019・P0026 は新しい投稿が無い）の確認した範囲・合計が、取得範囲の行から出した値と同じ・新しい月の行は P0014 の 7・アカウントの読んだ範囲の注の日と出典の並びが取得範囲の行と同じ（P0001 の注は読んだ範囲の形でないので変えていない。12/22 B26 で決め打ちをやめた）',
  '21|21|21|7|23|24',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month
    WHERE run_id IN (SELECT max(id) FROM xrun WHERE id BETWEEN 'MC0101' AND 'MC0124' GROUP BY media_account_id)) || '|' ||
  (SELECT count(*) FROM media_monthly WHERE id BETWEEN 'MM006560' AND 'MM006566' AND media_account_id = 'MA0134') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0101' AND 'MC0124')
UNION ALL SELECT 'B23：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008093' AND 'AC008137'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011870' AND 'AR011928'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008093' AND 'AP008137'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ043610' AND 'AJ043654') t WHERE x IS NOT NULL);
-- 2-50. B24（X の 12/21 12:17 の取得：24 人の新しいポスト、定期の回。data/staging/B24・fixes_B24_20261221.csv。MERGE_REPORT §68）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008138・報告 AR011929・出典 S013196〜S013220・取得範囲 MC0125〜MC0148
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B24：新しい活動 1（AC008138。P0003 の 12-21 の朝の街頭）は第6版で数える・ほかの版の判定は無い・同じ人の同じ日の数える街頭は 1 件',
  'P0003|街頭活動|2026-12-21|数える|0|1',
  (SELECT string_agg(p.person_id || '|' || a.kind || '|' || a.start_earliest || '|' || j.verdict, ',') FROM activity a
     JOIN activity_participant p ON p.activity_id = a.id JOIN activity_judgment j ON j.activity_id = a.id AND j.person_id = p.person_id AND j.rubric_version_id = 'RV0008'
    WHERE a.id = 'AC008138') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC008138' AND rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010')) || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008' AND j.verdict = '数える'
    WHERE j.person_id = 'P0003' AND a.kind = '街頭活動' AND a.start_earliest = DATE '2026-12-21')
UNION ALL SELECT 'B24：X の投稿の報告 1（AR011929）は、出典が X の投稿（2026-12-21）・P0003 の使用中の X（MA0055）・本文（priv.report_body）あり・活動は AC008138',
  '1|0|AC008138',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-21' OR r.media_account_id <> 'MA0055'
                                              OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) || '|' || max(r.activity_id)
     FROM activity_report r JOIN source s ON s.id = r.source_id WHERE r.source_id BETWEEN 'S013196' AND 'S013220')
UNION ALL SELECT 'B24：取得範囲 MC0125〜MC0148 は 24 アカウントに 1 行ずつ（取り切った・2026-12-21）・前の範囲と隙間が無い・出典 25 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|0|24|25|24|25|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-21' AND to_date = DATE '2026-12-21' AND collected_on = DATE '2026-12-21') || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM media_collection o WHERE o.media_account_id = c.media_account_id AND o.id < 'MC0125' AND o.to_date >= c.from_date)) || '|' ||
          count(DISTINCT media_account_id)
     FROM media_collection c WHERE id BETWEEN 'MC0125' AND 'MC0148') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013196' AND 'S013220') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B24：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ（P0001 の注は読んだ範囲の形でないので変えていない。12/22 B26 で決め打ちをやめた）',
  '21|21|21|23|24',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0125' AND 'MC0148') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0125' AND 'MC0148')
UNION ALL SELECT 'B24：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id = 'AC008138'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id = 'AR011929'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id = 'AP008138'
           UNION ALL SELECT reason FROM activity_judgment WHERE id = 'AJ043655') t WHERE x IS NOT NULL);
-- 2-51. B25（X の 12/21 15:17 の取得：24 人の新しいポスト、定期の回。data/staging/B25・fixes_B25_20261221.csv。MERGE_REPORT §69）の確かめ。
--   本人の新しい投稿は P0012 の 2（引用 2。どちらも活動の報告ではない）だけ。新しい活動・報告は無い。出典 S013221〜S013244（範囲の出典 24）・取得範囲 MC0149〜MC0172
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B25：この回の出典（S013221〜S013244）を使う活動・参加・報告は無い・この回の間（12-21 12:18〜15:17）の X の投稿の報告は無い・範囲の出典は 24 とも取得範囲の行で使っている（12/22 B26 で、後の回の行が入っても見られる形に）',
  '0|0|0|0|24',
  (SELECT count(*) FROM activity WHERE source_id BETWEEN 'S013221' AND 'S013244') || '|' || (SELECT count(*) FROM activity_participant WHERE source_id BETWEEN 'S013221' AND 'S013244') || '|' ||
  (SELECT count(*) FROM activity_report WHERE source_id BETWEEN 'S013221' AND 'S013244') || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0149' AND 'MC0172')
      AND posted_at >= TIMESTAMPTZ '2026-12-21 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-21 15:18+09') || '|' ||
  (SELECT count(DISTINCT source_id) FROM media_collection WHERE source_id BETWEEN 'S013221' AND 'S013244' AND id BETWEEN 'MC0149' AND 'MC0172')
UNION ALL SELECT 'B25：取得範囲 MC0149〜MC0172 は 24 アカウントに 1 行ずつ（取り切った・2026-12-21）・前の範囲と隙間が無い・出典 24 はすべて範囲の出典（プロフィールの投稿と返信の一覧）・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|0|24|24|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-21' AND to_date = DATE '2026-12-21' AND collected_on = DATE '2026-12-21') || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM media_collection o WHERE o.media_account_id = c.media_account_id AND o.id < 'MC0149' AND o.to_date >= c.from_date)) || '|' ||
          count(DISTINCT media_account_id)
     FROM media_collection c WHERE id BETWEEN 'MC0149' AND 'MC0172') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013221' AND 'S013244') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B25：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・P0012（MA0129）の 2026-12 の全部は、後の回の分を引くと 106・引用は 41 以上（P0001 の注は読んだ範囲の形でないので変えていない。12/22 B26 で決め打ちをやめた）',
  '21|21|21|106|41|23|24',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0149' AND 'MC0172') || '|' ||
  (SELECT CASE WHEN 106 BETWEEN at_run_min AND at_run_max THEN 106 ELSE at_run_max END FROM xrun_month WHERE run_id BETWEEN 'MC0149' AND 'MC0172' AND media_account_id = 'MA0129') || '|' ||
  (SELECT least(count, 41) FROM media_monthly WHERE media_account_id = 'MA0129' AND month = '2026-12' AND post_type = '引用') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0149' AND 'MC0172');
-- 2-52. B26（X の 12/22 12:17 の取得：24 人の新しいポスト、定期の回。data/staging/B26・fixes_B26_20261222.csv。MERGE_REPORT §70）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008139〜AC008143・報告 AR011930〜AR011939・出典 S013245〜S013277・取得範囲 MC0173〜MC0196。AC008096（P0002 の 12-21 の催し）を 数えない→数える
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B26：新しい活動 5（AC008139〜AC008143）の第6版の判定・ほかの版の判定は無い・P0011 の 12-22 の数える街頭は 1 件（12/22 B28 で AC008143 を外して 4）',
  'AC008139:P0008:保留,AC008140:P0011:数える,AC008141:P0013:保留,AC008142:P0025:保留|0|1',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0008' AND j.activity_id BETWEEN 'AC008139' AND 'AC008143') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC008139' AND 'AC008143') || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008' AND j.verdict = '数える'
    WHERE j.person_id = 'P0011' AND a.kind = '街頭活動' AND a.start_earliest = DATE '2026-12-22')
UNION ALL SELECT 'B26：AC008096（P0002 が開いた 12-21 の八重洲の催し）は、告知 2 と開催の報告 1 があり、祭り・地域行事として数える',
  '祭り・地域行事|数える|地域や団体の催し・集まりへの参加・来場のため、件数に含めています。本人が開いた催しです。|告知 2,実施報告 1',
  (SELECT a.kind || '|' || j.verdict || '|' || j.reason FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008' WHERE a.id = 'AC008096') || '|' ||
  (SELECT string_agg(t || ' ' || n, ',' ORDER BY t) FROM (SELECT report_type AS t, count(*) AS n FROM activity_report WHERE activity_id = 'AC008096' AND id <= 'AR011939' GROUP BY 1) x)
UNION ALL SELECT 'B26：X の投稿の報告 10（AR011930〜AR011939）は、出典が X の投稿（2026-12-22 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。うち既にある活動 1 件への 1（12/22 B28 で P0025 の 5 を外して 5）',
  'P0002:1,P0008:1,P0011:1,P0013:1,P0025:1|0|1:1',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-22' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-21 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-22 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011930' AND 'AR011939' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || ':' || count(DISTINCT activity_id) FROM activity_report WHERE id BETWEEN 'AR011930' AND 'AR011939' AND activity_id < 'AC008139')
UNION ALL SELECT 'B26：取得範囲 MC0173〜MC0196 は 24 アカウントに 1 行ずつ（取り切った・2026-12-21〜2026-12-22）・前の回の終わりの日時から始まる・出典 33 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない（12/22 B28 で投稿の出典 4 を外して 29）',
  '24|24|24|24|29|24|29|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-21' AND to_date = DATE '2026-12-22' AND collected_on = DATE '2026-12-22') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0173' AND 'MC0196') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0173' AND 'MC0196') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013245' AND 'S013277') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B26：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿とリポストは 29・新しい投稿があった 12 アカウントの 2026-12 の全部（後の回の分を引いた数）',
  '21|21|21|23|24|29|MA0002:75,MA0015:16,MA0020:23,MA0031:19,MA0043:18,MA0091:25,MA0099:167,MA0106:114,MA0110:26,MA0119:46,MA0121:11,MA0129:112',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0173' AND 'MC0196') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0173' AND 'MC0196') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0173' AND 'MC0196') || '|' ||
  (SELECT string_agg(v.a || ':' || CASE WHEN v.n BETWEEN x.at_run_min AND x.at_run_max THEN v.n ELSE x.at_run_max END, ',' ORDER BY v.a)
     FROM (VALUES ('MA0002', 75), ('MA0015', 16), ('MA0020', 23), ('MA0031', 19), ('MA0043', 18), ('MA0091', 25), ('MA0099', 167), ('MA0106', 114), ('MA0110', 26), ('MA0119', 46), ('MA0121', 11), ('MA0129', 112)) v(a, n)
     JOIN xrun_month x ON x.media_account_id = v.a AND x.run_id BETWEEN 'MC0173' AND 'MC0196')
UNION ALL SELECT 'B26：新しい行と直した行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008139' AND 'AC008143' OR id = 'AC008096'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011930' AND 'AR011939'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008139' AND 'AP008143'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ043656' AND 'AJ043660' OR id = 'AJ043613') t WHERE x IS NOT NULL);
-- 2-53. B27（X の 12/22 15:17 の取得：24 人の新しいポスト、定期の回。data/staging/B27・fixes_B27_20261222.csv。MERGE_REPORT §71）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008144（保留）・報告 AR011940・出典 S013278〜S013302・取得範囲 MC0197〜MC0220。数えた数は変わらない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B27：新しい活動 1（AC008144。P0030 の財団の理事会）の第6版の判定は 参考（本業）（12/22 B28 で 保留 から）・ほかの版の判定は無い・この回に数える活動は無い',
  'AC008144:P0030:本業:参考（本業）:本業の活動のため、件数に含めず、参考として別に集計しています。車椅子の製造・シーティングの業務です。|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.kind || ':' || j.verdict || ':' || j.reason, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0008' AND j.activity_id = 'AC008144') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010') AND activity_id = 'AC008144') || '|' ||
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id WHERE j.verdict = '数える' AND a.source_id BETWEEN 'S013278' AND 'S013302')
UNION ALL SELECT 'B27：X の投稿の報告 1（AR011940）は、出典が X の投稿（2026-12-22 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-22 12:18〜15:17）の X の投稿の報告はほかに無い',
  'P0030:1|0|1',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-22' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-22 12:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-22 15:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id = 'AR011940' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0197' AND 'MC0220')
      AND posted_at >= TIMESTAMPTZ '2026-12-22 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-22 15:18+09')
UNION ALL SELECT 'B27：取得範囲 MC0197〜MC0220 は 24 アカウントに 1 行ずつ（取り切った・2026-12-22）・前の回の終わりの日時から始まる・出典 25 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|25|24|25|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-22' AND to_date = DATE '2026-12-22' AND collected_on = DATE '2026-12-22') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0197' AND 'MC0220') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0197' AND 'MC0220') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013278' AND 'S013302') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B27：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿は 8・新しい投稿があった 4 アカウントの 2026-12 の全部（後の回の分を引いた数）',
  '21|21|21|23|24|8|MA0099:171,MA0106:115,MA0119:47,MA0129:114',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0197' AND 'MC0220') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0197' AND 'MC0220') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0197' AND 'MC0220') || '|' ||
  (SELECT string_agg(v.a || ':' || CASE WHEN v.n BETWEEN x.at_run_min AND x.at_run_max THEN v.n ELSE x.at_run_max END, ',' ORDER BY v.a)
     FROM (VALUES ('MA0099', 171), ('MA0106', 115), ('MA0119', 47), ('MA0129', 114)) v(a, n)
     JOIN xrun_month x ON x.media_account_id = v.a AND x.run_id BETWEEN 'MC0197' AND 'MC0220')
UNION ALL SELECT 'B27：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id = 'AC008144'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id = 'AR011940'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id = 'AP008144'
           UNION ALL SELECT reason FROM activity_judgment WHERE id = 'AJ043661') t WHERE x IS NOT NULL);
-- 2-54. B28（運営者 12/22 17:45 の 2 つの決め。data/staging/B28・fixes_B28_20261222.csv。MERGE_REPORT §72）の確かめ。
--   AC008143（個人の用事。P0025）を外した。P0030 のシーティングの財団の会 3（AC007264・AC007318・AC008144）を 参考（本業）に。数えた数は変わらない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B28：AC008143 を外した（活動・参加・判定・報告・本文の行が無い・id_redirect は 削除で行き先が無い・まとめた先を作っていない）・外した投稿（12-21 21:42〜12-22 05:23）の報告は無い',
  '0|0|0|0|0|削除:(空)|0',
  (SELECT count(*) FROM activity WHERE id = 'AC008143') || '|' || (SELECT count(*) FROM activity_participant WHERE activity_id = 'AC008143' OR id = 'AP008143') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC008143' OR id = 'AJ043660') || '|' || (SELECT count(*) FROM activity_report WHERE activity_id = 'AC008143' OR id BETWEEN 'AR011935' AND 'AR011939') || '|' ||
  (SELECT count(*) FROM priv.report_body WHERE activity_report_id BETWEEN 'AR011935' AND 'AR011939') || '|' ||
  (SELECT kind || ':' || coalesce(new_id, '(空)') FROM id_redirect WHERE old_id = 'AC008143') || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id = 'MA0106' AND posted_at BETWEEN TIMESTAMPTZ '2026-12-21 21:42+09' AND TIMESTAMPTZ '2026-12-22 05:24+09')
UNION ALL SELECT 'B28：外した活動だけが使っていた投稿の出典 4（S013270〜S013273）は無い・AC008142 も使う S013269 は残る（報告 1。要約は決めた文と同じ）・X の投稿の出典で、活動・報告・出典の追加（fact_source。12/24 B32 の媒体の根拠）のどれにも使われていないものは無い（12/21 の回から後）',
  '0|0|1|AC008142:1|0',
  (SELECT count(*) FROM source WHERE id BETWEEN 'S013270' AND 'S013273') || '|' || (SELECT count(*) FROM priv.source_local WHERE source_id BETWEEN 'S013270' AND 'S013273') || '|' ||
  (SELECT count(*) FROM source WHERE id = 'S013269') || '|' || (SELECT string_agg(activity_id || ':' || (summary = '忘年会や納会の合間であることと、これから忘年会の準備をすることを報告')::int, ',') FROM activity_report WHERE source_id = 'S013269') || '|' ||
  (SELECT count(*) FROM source s WHERE s.id >= 'S013114' AND s.url LIKE 'https://x.com/%/status/%'
      AND NOT EXISTS (SELECT 1 FROM activity_report r WHERE r.source_id = s.id) AND NOT EXISTS (SELECT 1 FROM activity a WHERE a.source_id = s.id)
      AND NOT EXISTS (SELECT 1 FROM fact_source f WHERE f.source_id = s.id) AND NOT EXISTS (SELECT 1 FROM career k WHERE k.source_id = s.id)
      AND NOT EXISTS (SELECT 1 FROM election_check e WHERE e.source_id = s.id))
UNION ALL SELECT 'B28：P0030 のシーティングの財団の会 3 の種類・第6版の判定・理由は、財団の理事会（AC001632・AC001744）と同じ（5 つとも 1 とおり）',
  '本業|参考（本業）|本業の活動のため、件数に含めず、参考として別に集計しています。車椅子の製造・シーティングの業務です。|5',
  (SELECT string_agg(DISTINCT a.kind || '|' || j.verdict || '|' || j.reason, ' / ') || '|' || count(*) FROM activity a
     JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008' AND j.person_id = 'P0030'
    WHERE a.id IN ('AC007264', 'AC007318', 'AC008144', 'AC001632', 'AC001744'))
UNION ALL SELECT 'B28：前の版（第3版〜第5版）の AC007264・AC007318 の判定は記録として 保留 のまま・決めの範囲の外のシーティングの活動（AC007266・AC007282・AC007299・AC007313・AC007411・AC007413）は変えていない',
  '6|保留|AC007266:その他:保留,AC007282:本業:参考（本業）,AC007299:その他:保留,AC007313:本業:参考（本業）,AC007411:その他:保留,AC007413:その他:保留',
  (SELECT count(*) || '|' || string_agg(DISTINCT verdict, ',') FROM activity_judgment WHERE rubric_version_id IN ('RV0005', 'RV0006', 'RV0007') AND activity_id IN ('AC007264', 'AC007318')) || '|' ||
  (SELECT string_agg(a.id || ':' || a.kind || ':' || j.verdict, ',' ORDER BY a.id) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008'
    WHERE a.id IN ('AC007266', 'AC007282', 'AC007299', 'AC007313', 'AC007411', 'AC007413'));
-- 2-55. B30（X の 12/23 12:17 の取得：24 人の新しいポスト、定期の回。data/staging/B30・fixes_B30_20261223.csv。MERGE_REPORT §74）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008145〜AC008149（数える 3・保留 2）・報告 AR011941〜AR011945・出典 S013303〜S013331・取得範囲 MC0221〜MC0244
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B30：新しい活動 5（AC008145〜AC008149）の人・日・種類・第6版の判定・ほかの版の判定は無い・足した日に同じ人の同じ種類の活動はほかに無い（区民相談は案件ごと）',
  'AC008145:P0003:2026-12-22:街頭活動:数える,AC008146:P0005:2026-12-22:その他:保留,AC008147:P0025:2026-12-22:区民相談への対応報告:数える,AC008148:P0025:2026-12-22:区民相談への対応報告:数える,AC008149:P0027:2026-12-22:祭り・地域行事:保留|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0008' AND j.activity_id BETWEEN 'AC008145' AND 'AC008149') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC008145' AND 'AC008149') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id BETWEEN 'AC008145' AND 'AC008149' AND o.id < 'AC008145')
UNION ALL SELECT 'B30：X の投稿の報告 5（AR011941〜AR011945）は、出典が X の投稿（2026-12-23 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-22 15:18〜12-23 12:17）の X の投稿の報告はほかに無い',
  'P0003:1,P0005:1,P0025:2,P0027:1|0|5',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-23' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-22 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-23 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011941' AND 'AR011945' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0221' AND 'MC0244')
      AND posted_at >= TIMESTAMPTZ '2026-12-22 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-23 12:18+09')
UNION ALL SELECT 'B30：取得範囲 MC0221〜MC0244 は 24 アカウントに 1 行ずつ（取り切った・2026-12-22〜2026-12-23）・前の回の終わりの日時から始まる・出典 29 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|29|24|29|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-22' AND to_date = DATE '2026-12-23' AND collected_on = DATE '2026-12-23') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0221' AND 'MC0244') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0221' AND 'MC0244') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013303' AND 'S013331') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B30：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿とリポストと地域情報の自動の要約は 43・新しい投稿があった 11 アカウントの 2026-12 の全部（後の回の分を引いた数）',
  '21|21|21|23|24|43|MA0002:85,MA0020:25,MA0043:19,MA0055:59,MA0083:67,MA0091:26,MA0099:173,MA0106:130,MA0119:49,MA0121:12,MA0129:119',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0221' AND 'MC0244') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0221' AND 'MC0244') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0221' AND 'MC0244') || '|' ||
  (SELECT string_agg(v.a || ':' || CASE WHEN v.n BETWEEN x.at_run_min AND x.at_run_max THEN v.n ELSE x.at_run_max END, ',' ORDER BY v.a)
     FROM (VALUES ('MA0002', 85), ('MA0020', 25), ('MA0043', 19), ('MA0055', 59), ('MA0083', 67), ('MA0091', 26), ('MA0099', 173), ('MA0106', 130), ('MA0119', 49), ('MA0121', 12), ('MA0129', 119)) v(a, n)
     JOIN xrun_month x ON x.media_account_id = v.a AND x.run_id BETWEEN 'MC0221' AND 'MC0244')
UNION ALL SELECT 'B30：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008145' AND 'AC008149'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011941' AND 'AR011945'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008145' AND 'AP008149'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ043662' AND 'AJ043666') t WHERE x IS NOT NULL);
-- 2-56. B31（X の 12/23 15:17 の取得：24 人の新しいポスト、定期の回と、P0005 の本人のブログの記事 1。data/staging/B31・fixes_B31_20261223.csv。MERGE_REPORT §75）の確かめ。
--   新しい活動は無い。AC008146 に報告 2（AR011946 ブログ・AR011947 X）と、題・保留の理由の直し。出典 S013332〜S013357・取得範囲 MC0245〜MC0268。数えた数は変わらない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B31：AC008146（P0005 の部活動の地域展開のシンポジウム）は 保留 のまま、理由は種類がその他（シンポジウムの聴講）・報告は 3（X 2・ブログ 1）・この回の出典だけの新しい活動は無い・AC008149 は 保留 のまま',
  '部活動の地域展開についてのシンポジウムの聴講2026-12:その他:2026-12-22:保留:種類がその他（政党の活動・講演・研修など）の活動で、この基準に数え方の定めがないため、保留としています。シンポジウムの聴講です。開催日・場所・主催は書かれていません。|AR011942:本人X:本人の投稿:実施報告,AR011946:本人ブログ:ブログ記事:実施報告,AR011947:本人X:本人の投稿:続報|0|保留',
  (SELECT a.title || ':' || a.kind || ':' || a.start_earliest || ':' || j.verdict || ':' || j.reason FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0008' WHERE a.id = 'AC008146') || '|' ||
  (SELECT string_agg(r.id || ':' || s.publisher_short || ':' || r.post_kind || ':' || r.report_type, ',' ORDER BY r.id) FROM activity_report r JOIN source s ON s.id = r.source_id WHERE r.activity_id = 'AC008146') || '|' ||
  (SELECT count(*) FROM activity WHERE source_id BETWEEN 'S013332' AND 'S013357') || '|' ||
  (SELECT verdict FROM activity_judgment WHERE activity_id = 'AC008149' AND rubric_version_id = 'RV0008')
UNION ALL SELECT 'B31：X の投稿の報告 1（AR011947）は、出典が X の投稿・P0005 の使用中の X のアカウント・投稿の日時が回の間・本文あり。この回の間（12-23 12:18〜15:17）の X の投稿の報告はほかに無い。ブログの報告（AR011946）は、出典が本人のブログの記事 1 本（一次・直接）・媒体は 12/24 B32 で発信媒体の表に足した MA0139（B31 では空だった）・本文あり',
  '1|1|1',
  (SELECT count(*) FROM activity_report r JOIN source s ON s.id = r.source_id
    WHERE r.id = 'AR011947' AND r.person_id = 'P0005' AND r.media_account_id = 'MA0083' AND s.publisher = 'X' AND s.via = 'API' AND s.retrieved_on = DATE '2026-12-23'
      AND s.url LIKE 'https://x.com/kosakakazuki/status/%' AND r.posted_at BETWEEN TIMESTAMPTZ '2026-12-23 12:17+09' AND TIMESTAMPTZ '2026-12-23 15:17+09'
      AND EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0245' AND 'MC0268')
      AND posted_at >= TIMESTAMPTZ '2026-12-23 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-23 15:18+09') || '|' ||
  (SELECT count(*) FROM activity_report r JOIN source s ON s.id = r.source_id
    WHERE r.id = 'AR011946' AND r.person_id = 'P0005' AND r.media_account_id = 'MA0139' AND s.id = 'S013337' AND s.author_type = '本人' AND s.primary_kind = '一次' AND s.via = '直接'
      AND s.url = 'https://kodomogenki.hatenablog.com/entry/2026/12/23/130532' AND r.posted_on = DATE '2026-12-23'
      AND EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id AND NOT b.is_truncated))
UNION ALL SELECT 'B31：取得範囲 MC0245〜MC0268 は 24 アカウントに 1 行ずつ（取り切った・2026-12-23）・前の回の終わりの日時から始まる・出典 26 のうち範囲の出典 24・X 25〈ほかの 1 はブログ〉・X の題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|26|24|25|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-23' AND to_date = DATE '2026-12-23' AND collected_on = DATE '2026-12-23') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0245' AND 'MC0268') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0245' AND 'MC0268') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE publisher = 'X' AND (title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$'))
     FROM source WHERE id BETWEEN 'S013332' AND 'S013357') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B31：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿とリポストは 3・新しい投稿があった 3 アカウントの 2026-12 の全部（後の回の分を引いた数）',
  '21|21|21|23|24|3|MA0067:6,MA0083:68,MA0106:131',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0245' AND 'MC0268') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0245' AND 'MC0268') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0245' AND 'MC0268') || '|' ||
  (SELECT string_agg(v.a || ':' || CASE WHEN v.n BETWEEN x.at_run_min AND x.at_run_max THEN v.n ELSE x.at_run_max END, ',' ORDER BY v.a)
     FROM (VALUES ('MA0067', 6), ('MA0083', 68), ('MA0106', 131)) v(a, n)
     JOIN xrun_month x ON x.media_account_id = v.a AND x.run_id BETWEEN 'MC0245' AND 'MC0268')
UNION ALL SELECT 'B31：新しい行と直した行の公開の文（活動・報告・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id = 'AC008146'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011946' AND 'AR011947'
           UNION ALL SELECT reason FROM activity_judgment WHERE id = 'AJ043663') t WHERE x IS NOT NULL);
-- 2-57. B32（X の 12/24 12:17 の取得：24 人の新しいポスト、定期の回と、P0005 の今のブログの媒体の行。data/staging/B32・fixes_B32_20261224.csv。MERGE_REPORT §76）の確かめ。
--   判定は第6版（RV0008）だけ。新しい活動 AC008150〜AC008154（数える 3・保留 2）・報告 AR011948〜AR011953（AR011948 は既にある AC002193 へ）・出典 S013358〜S013388・取得範囲 MC0269〜MC0293（MC0274 はブログ）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B32：新しい活動 5（AC008150〜AC008154）の人・日・種類・第6版の判定・ほかの版の判定は無い・足した日に同じ人の同じ種類の活動はほかに無い（区民相談は案件ごと）',
  'AC008150:P0003:2026-12-24:街頭活動:数える,AC008151:P0010:2026-12-20:祭り・地域行事:数える,AC008152:P0013:2026-12-23:祭り・地域行事:数える,AC008153:P0013:2026-12-24:その他:保留,AC008154:P0027:2026-12-23:その他:保留|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0008' AND j.activity_id BETWEEN 'AC008150' AND 'AC008154') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0008', 'RV0009', 'RV0010') AND activity_id BETWEEN 'AC008150' AND 'AC008154') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id BETWEEN 'AC008150' AND 'AC008154' AND o.id < 'AC008150')
UNION ALL SELECT 'B32：X の投稿の報告 6（AR011948〜AR011953）は、出典が X の投稿（2026-12-24 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-23 15:18〜12-24 12:17）の X の投稿の報告はほかに無い',
  'P0002:1,P0003:1,P0010:1,P0013:2,P0027:1|0|6',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-24' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-23 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-24 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011948' AND 'AR011953' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0269' AND 'MC0293')
      AND posted_at >= TIMESTAMPTZ '2026-12-23 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-24 12:18+09')
UNION ALL SELECT 'B32：取得範囲 MC0269〜MC0293（ブログの MC0274 を除く）は 24 アカウントに 1 行ずつ（取り切った・2026-12-23〜2026-12-24）・前の回の終わりの日時から始まる・出典 31 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|31|24|31|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-23' AND to_date = DATE '2026-12-24' AND collected_on = DATE '2026-12-24') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0269' AND 'MC0293' AND id <> 'MC0274') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0269' AND 'MC0293') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013358' AND 'S013388') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B32：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿とリポストと地域情報の自動の要約は 28・新しい投稿があった 16 アカウントの 2026-12 の全部（後の回の分を引いた数）',
  '21|21|21|23|24|28|MA0002:89,MA0015:17,MA0027:17,MA0031:21,MA0043:22,MA0055:61,MA0064:3,MA0067:7,MA0083:70,MA0091:27,MA0099:175,MA0106:132,MA0110:27,MA0119:52,MA0121:13,MA0129:121',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0269' AND 'MC0293') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0269' AND 'MC0293') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0269' AND 'MC0293') || '|' ||
  (SELECT string_agg(v.a || ':' || CASE WHEN v.n BETWEEN x.at_run_min AND x.at_run_max THEN v.n ELSE x.at_run_max END, ',' ORDER BY v.a)
     FROM (VALUES ('MA0002', 89), ('MA0015', 17), ('MA0027', 17), ('MA0031', 21), ('MA0043', 22), ('MA0055', 61), ('MA0064', 3), ('MA0067', 7), ('MA0083', 70), ('MA0091', 27), ('MA0099', 175), ('MA0106', 132), ('MA0110', 27), ('MA0119', 52), ('MA0121', 13), ('MA0129', 121)) v(a, n)
     JOIN xrun_month x ON x.media_account_id = v.a AND x.run_id BETWEEN 'MC0269' AND 'MC0293')
UNION ALL SELECT 'B32：新しい行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008150' AND 'AC008154'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011948' AND 'AR011953'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008150' AND 'AP008154'
           UNION ALL SELECT reason FROM activity_judgment WHERE id BETWEEN 'AJ043667' AND 'AJ043671') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B32：既にある活動 AC002193（P0002 の対談）に足した報告は AR011948 の 1・判定は 保留 のまま・餅つきは 1 件（前の年の AC004739 と同じく 3 つの町会・自治会を 1 件に）で、AC008131（P0025 の佃二丁目町会の餅つき）とは別の人の行・AC008149 は 保留 のまま',
  'AC002193:保留:1|AC004739:数える,AC008131:数える,AC008151:数える|保留',
  (SELECT j.activity_id || ':' || j.verdict || ':' || (SELECT count(*) FROM activity_report r WHERE r.activity_id = j.activity_id AND r.id >= 'AR011948') FROM activity_judgment j WHERE j.activity_id = 'AC002193' AND j.rubric_version_id = 'RV0008') || '|' ||
  (SELECT string_agg(activity_id || ':' || verdict, ',' ORDER BY activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND activity_id IN ('AC004739', 'AC008131', 'AC008151')) || '|' ||
  (SELECT verdict FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND activity_id = 'AC008149')
UNION ALL SELECT 'B32：P0005 の今のブログ（MA0139。根拠は本人の X の投稿 S013338、補足 S013365）・読んだ範囲は 一部（記事 1 本。S013337）・未確認事項 1（未解決）・AR011946 の媒体・この媒体の報告はほかに無い',
  'P0005:blog:https://kodomogenki.hatenablog.com/:使用中:S013338|S013365:補足|2026-12-23〜2026-12-23:一部:S013337|未解決|AR011946',
  (SELECT person_id || ':' || platform || ':' || url || ':' || state || ':' || source_id FROM media_account WHERE id = 'MA0139') || '|' ||
  (SELECT string_agg(source_id || ':' || role, ',') FROM fact_source WHERE target_table = 'media_account' AND target_id = 'MA0139') || '|' ||
  (SELECT string_agg(from_date || '〜' || to_date || ':' || completeness || ':' || source_id, ',') FROM media_collection WHERE media_account_id = 'MA0139') || '|' ||
  (SELECT string_agg(status, ',') FROM open_item WHERE target_table = 'media_account' AND target_id = 'MA0139') || '|' ||
  (SELECT string_agg(id, ',') FROM activity_report WHERE media_account_id = 'MA0139')
UNION ALL SELECT 'B32：12-23 の区議会の全員協議会は、これまでの全員協議会と同じく議会の公務なので活動の行にしていない（投稿に触れた 5 人とも。この日の活動は P0013・P0027 の 2 だけ）', '0|AC008152,AC008154',
  (SELECT count(*) FROM activity WHERE title LIKE '%全員協議会%') || '|' ||
  (SELECT string_agg(id, ',' ORDER BY id) FROM activity WHERE start_earliest = DATE '2026-12-23' AND start_latest = DATE '2026-12-23');
-- =====================================================================
-- 2-58. B33（①活動の数え方の第7版 RV0009、②活動の要約の表示、③X の 12/24 15:17 の取得。data/staging/B33・fixes_B33_20261224.csv。MERGE_REPORT §77）の確かめ。
--   第6版（RV0008）の判定 8,151 を全部写して、講演会・勉強会など、視察・施設の見学、ボランティア、町を歩いて回る活動を数えるに。第6版の本文と判定はそのまま（本文の頭に置き換えの一文）。
--   要約は人 × 活動に 1 つをビュー v_activity_summary が選ぶ（サイトと get_member_activities が同じ物を出す）。取得範囲 MC0294〜MC0317・出典 S013389〜S013412。X の回に活動は無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B33：第7版の行（案・第6版を置き換え）と、第6版の本文の頭の置き換えの一文・第6版の本文に第7版の決まりが無い',
  'RV0009|暫定版 第7版（2026年12月）|案|RV0008|# 議会の外の活動の数え方（暫定版 第7版・2026年12月）|1|0',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0008' AND body LIKE E'%\n\nこの版は、暫定版 第7版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0008' AND (body LIKE '%第7版（2026年12月24日）%' OR body LIKE '%- 視察・施設の見学：%'))
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0009')
UNION ALL SELECT 'B33：第7版の判定は活動1つに1行（第6版と同じ活動・同じ人）・第6版の判定の数', '8164|8164|740|13|8151',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0009') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0009')) || '|' ||
          (SELECT count(*) FROM activity_judgment j9 WHERE j9.rubric_version_id = 'RV0009' AND NOT EXISTS (SELECT 1 FROM activity_judgment j8
             WHERE j8.rubric_version_id = 'RV0008' AND j8.activity_id = j9.activity_id AND j8.person_id = j9.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0008'))
UNION ALL SELECT 'B33：第6版と第7版で判定の違う 721 は、どれも第6版の 保留 から（数える 681・参考（公務）38・数えない 2）。判定が同じで理由だけ違う 419 も、どれも 保留（12/27 B37 の運営者の決め 1〈AC008149〉を足して、違う 722・数える 682）', '保留→参考（公務）:38,保留→数えない:2,保留→数える:682|保留:419',
  (SELECT string_agg(k || ':' || n, ',' ORDER BY k) FROM (SELECT j8.verdict || '→' || j9.verdict AS k, count(*) AS n FROM activity_judgment j9
      JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.person_id = j9.person_id AND j8.rubric_version_id = 'RV0008'
     WHERE j9.rubric_version_id = 'RV0009' AND j8.verdict <> j9.verdict GROUP BY 1) x) || '|' ||
  (SELECT string_agg(k || ':' || n, ',' ORDER BY k) FROM (SELECT j9.verdict AS k, count(*) AS n FROM activity_judgment j9
      JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.person_id = j9.person_id AND j8.rubric_version_id = 'RV0008'
     WHERE j9.rubric_version_id = 'RV0009' AND j8.verdict = j9.verdict AND j8.reason IS DISTINCT FROM j9.reason GROUP BY 1) x)
UNION ALL SELECT 'B33：第7版の判定ごとの数', '保留:1440,参考（公務）:135,参考（本業）:226,数えない:427,数える:5936',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0009' GROUP BY 1) x)
UNION ALL SELECT 'B33：第7版で数えた数（人ごと。第6版の 5,243 から）',
  'P0001:345,P0002:152,P0003:1162,P0004:113,P0005:275,P0006:243,P0007:129,P0008:268,P0009:55,P0010:69,P0011:114,P0012:212,P0013:507,P0014:70,P0015:50,P0016:255,P0017:113,P0018:47,P0019:246,P0020:4,P0021:186,P0024:15,P0025:312,P0026:33,P0027:620,P0028:13,P0029:131,P0030:197|5936',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0009' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'B33：新しく数えた 681 の理由の種類（講演会・勉強会など 282・視察など 331・ボランティア 26・町を歩いて回る 13・催し 9・地域の会議 5・街頭 13・レポート 2。12/27 B37 の運営者の決め 1〈AC008149〉を足した）',
  '視察:331,講演:282,VOL:26,MEGURI:13,街頭:13,催し:9,会議:5,レポート:2,運営者:1|0',
  (SELECT string_agg(k || ':' || n, ',' ORDER BY n DESC, k) || '|' || max(oth) FROM (SELECT k, count(*) AS n, sum((k = '?')::int) AS oth FROM (
      SELECT CASE WHEN j9.reason LIKE '講演会・勉強会・研修など%' THEN '講演' WHEN j9.reason LIKE '視察・施設の見学などのため%' THEN '視察' WHEN j9.reason LIKE 'ボランティアの活動のため%' THEN 'VOL'
                  WHEN j9.reason LIKE '町を歩いて回り%' THEN 'MEGURI' WHEN j9.reason LIKE '街頭での演説やビラ配りのため%' THEN '街頭' WHEN j9.reason LIKE '地域や団体の催し・集まり%' THEN '催し'
                  WHEN j9.reason LIKE '地域の団体の会議%' THEN '会議' WHEN j9.reason LIKE '区政報告レポートの発行のため%' THEN 'レポート'
                  WHEN j9.reason LIKE '%運営者の判断で件数に含めています。%' THEN '運営者' ELSE '?' END AS k
        FROM activity_judgment j9 JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.rubric_version_id = 'RV0008'
       WHERE j9.rubric_version_id = 'RV0009' AND j9.verdict = '数える' AND j8.verdict <> '数える') y GROUP BY k) x)
UNION ALL SELECT 'B33：オンラインの 12 は 保留・選挙運動期間中 30 と任期前は第6版のまま・数えるの理由に 保留 の言い方が無い・新しく数えた物にはどれも実施の報告がある・P0029 の党の街頭演説で数えたのは 13・同じ人の同じ日の数える街頭は 1 件',
  '12|30|0|0|0|13|0',
  (SELECT count(*) FILTER (WHERE verdict = '保留' AND (reason LIKE 'オンラインでの参加や配信の視聴%' OR reason LIKE '会場での参加か、配信の視聴か%')) || '|' ||
          count(*) FILTER (WHERE verdict = '保留' AND reason LIKE '本人の選挙の選挙運動期間中%') || '|' ||
          count(*) FILTER (WHERE verdict = '数える' AND reason ~ '保留|判断できない|確認できない') FROM activity_judgment WHERE rubric_version_id = 'RV0009') || '|' ||
  (SELECT count(*) FROM activity_judgment j9 JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.rubric_version_id = 'RV0008'
    WHERE j9.rubric_version_id = 'RV0009' AND (j8.reason LIKE '本人の選挙の選挙運動期間中%' OR j8.reason LIKE '議員としての任期が始まる前%') AND (j9.verdict <> j8.verdict OR j9.reason <> j8.reason)) || '|' ||
  (SELECT count(*) FROM activity_judgment j9 JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.rubric_version_id = 'RV0008'
    WHERE j9.rubric_version_id = 'RV0009' AND j9.verdict = '数える' AND j8.verdict = '保留'
      AND NOT EXISTS (SELECT 1 FROM activity_report r WHERE r.activity_id = j9.activity_id AND r.person_id = j9.person_id AND r.report_type = '実施報告')) || '|' ||
  (SELECT count(*) FROM activity_judgment j9 JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.rubric_version_id = 'RV0008' JOIN activity a ON a.id = j9.activity_id
    WHERE j9.rubric_version_id = 'RV0009' AND j9.person_id = 'P0029' AND a.kind = '街頭活動' AND j9.verdict = '数える' AND j8.verdict = '保留') || '|' ||
  (SELECT count(*) FROM (SELECT j.person_id, a.start_earliest FROM activity_judgment j JOIN activity a ON a.id = j.activity_id
    WHERE j.rubric_version_id = 'RV0009' AND j.verdict = '数える' AND a.kind = '街頭活動' AND a.start_earliest = a.start_latest AND j.person_id = 'P0029' GROUP BY 1, 2 HAVING count(*) > 1) d)
UNION ALL SELECT 'B33：第7版の理由はどれも です・ます。理由を改めた 1,140（12/27 B37 から 1,141）にかぎかっこ・日付の注・取り方の言葉が無い', '0|1141|0|0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j9.reason ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE j9.reason ~ '時点|現在|改めて|改めま|追記|確認した日|2026年') || '|' ||
          count(*) FILTER (WHERE j9.reason ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)')
     FROM activity_judgment j9 JOIN activity_judgment j8 ON j8.activity_id = j9.activity_id AND j8.person_id = j9.person_id AND j8.rubric_version_id = 'RV0008'
    WHERE j9.rubric_version_id = 'RV0009' AND (j8.verdict <> j9.verdict OR j9.reason IS DISTINCT FROM j8.reason))
UNION ALL SELECT 'B33：第7版の本文の決まり（前書き・街頭活動と会派のレポートの一文・足した 4 つの種類・1 日 1 件・会ごとに 1 件・保留とするもの）・第6版の決まりは残る・種類の名前の言い方・運営の中の呼び名が無い',
  '1|1|1|1|1|1|1|1|0|0',
  (SELECT (body LIKE '%第7版（2026年12月24日）で、講演会・勉強会・研修などへの参加、視察・施設の見学、ボランティアの活動と、町を歩いて回って%政党の街頭演説のうち、本人が演説やビラ配りをしたものは、街頭活動として数えます%')::int || '|' ||
          (body LIKE '%- 街頭活動：駅頭・街頭での演説、ビラ配りなど。政党の街頭演説は、本人が演説やビラ配りをしたものに限ります。%' AND body LIKE '%- 区政報告レポートの発行。所属する会派のレポートを含みます。%')::int || '|' ||
          (body LIKE '%- 講演会・勉強会など：%- 視察・施設の見学：%- ボランティアの活動：%- 町を歩いて回る活動：%## 数え方%')::int || '|' ||
          (body LIKE '%同じ団体の会議、ボランティアの活動、町を歩いて回る活動）は、1日に1件と数えます。%')::int || '|' ||
          (body LIKE '%- 講演会・勉強会などは、会ごとに1件とします。%')::int || '|' ||
          (body LIKE '%## 保留とするもの%本人が演説やビラ配りをしていない街頭演説への参加・聴講・手伝いなど）%オンラインでの参加（オンラインの勉強会、配信の視聴など）など。%')::int || '|' ||
          (body LIKE '%家族として出た行事と家族の用事は数えないことを定めました%' AND body LIKE '%出向いたこと自体を活動として数え%' AND body LIKE '%議長が議長の在任中に議長として行った公務%')::int || '|' ||
          (body LIKE '%元の種類（その他、視察・見学など）のまま掲載しています。%')::int || '|' ||
          (body LIKE '%公務の視察・見学%')::int || '|' ||
          (body ~ ('運営者|B33|RV0|' || 'Nana' || 'P|AI|取得|収集'))::int
     FROM rubric_version WHERE id = 'RV0009')
UNION ALL SELECT 'B33：60 件の見直しで直した 6 と、同じ物のほかの人の行の判定が同じ（会派のレポート AC002488・AC002865 と AC005968・AC006933・AC005664、区内の公開の展示 AC007529・AC007827・AC007888、豊洲千客万来 AC004215 と AC005300）', '数える|10',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009'
      AND activity_id IN ('AC002488', 'AC002865', 'AC005968', 'AC006933', 'AC005664', 'AC007529', 'AC007827', 'AC007888', 'AC004215', 'AC005300'))
UNION ALL SELECT 'B33：活動の要約（v_activity_summary）は人 × 活動に 1 つ・その活動のその人の報告・要約の無い活動の数・実施報告がある活動で続報を選んだ物の数（12/25 B34 から、始まる前の報告や紹介だけの実施報告より、参加の様子が分かる続報を先に選ぶ。一覧は 2-59）・一覧に載っているだけの要約が無い', '8613|8613|0|291|8|0',
  (SELECT count(*) || '|' || count(DISTINCT (activity_id, person_id)) || '|' || count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM activity_report r
             WHERE r.id = v.activity_report_id AND r.activity_id = v.activity_id AND r.person_id = v.person_id AND r.summary = v.summary)) FROM v_activity_summary v) || '|' ||
  (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM v_activity_summary v WHERE v.activity_id = a.id)) || '|' ||
  (SELECT count(*) FROM v_activity_summary v WHERE v.report_type <> '実施報告' AND EXISTS (SELECT 1 FROM activity_report r WHERE r.activity_id = v.activity_id AND r.person_id = v.person_id
             AND r.report_type = '実施報告' AND r.summary !~ '項目があります。$|見出しがあります。$|一覧に|バックナンバーに|^同じ内容の投稿|^前の投稿と同じ内容|^画像だけの投稿|（本文なし）$|PDF があります。$')) || '|' ||
  (SELECT count(*) FROM v_activity_summary WHERE summary ~ '活動報告の一覧に.*項目があります。$|^同じ内容の投稿|^画像だけの投稿')
UNION ALL SELECT 'B33：要約（activity_report.summary）に連絡先・URL・番地、作業の書き方（この行・次の行・引用元・（題名）・記録しない）が無い', '0|0',
  (SELECT count(*) FILTER (WHERE summary ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)|丁目[0-9０-９]+-|[0-9]+号室') || '|' ||
          count(*) FILTER (WHERE summary ~ 'この行は|次の行の|前の行の|引用元|（題名）|題名から）|記録しない|正本|staging|クロール|スクレイ|AC[0-9]{6}|AR[0-9]{6}|S[0-9]{6}') FROM activity_report)
UNION ALL SELECT 'B33：X の取得範囲 MC0294〜MC0317 は 24 アカウントに 1 行ずつ（取り切った・2026-12-24〜2026-12-24）・前の回の終わりの日時から始まる・出典 S013389〜S013412 は範囲の出典 24 だけ（題と注は決まった形だけ）・この回の間（12-24 12:18〜15:17）の X の投稿の報告は無い',
  '24|24|24|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-24' AND to_date = DATE '2026-12-24' AND collected_on = DATE '2026-12-24') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0294' AND 'MC0317') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0294' AND 'MC0317') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件$')
     FROM source WHERE id BETWEEN 'S013389' AND 'S013412') || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0294' AND 'MC0317')
      AND posted_at >= TIMESTAMPTZ '2026-12-24 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-24 15:17+09')
UNION ALL SELECT 'B33：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の投稿は 1（P0012。活動でない）', '21|21|21|23|24|1|122',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0294' AND 'MC0317') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0294' AND 'MC0317') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0294' AND 'MC0317') || '|' ||
  (SELECT CASE WHEN 122 BETWEEN at_run_min AND at_run_max THEN 122 ELSE at_run_max END FROM xrun_month WHERE run_id BETWEEN 'MC0294' AND 'MC0317' AND media_account_id = 'MA0129');
-- =====================================================================
-- 2-59. B34（①X の 12/25 12:17 の取得：24 人の新しいポスト、定期の回、②活動の要約の選び方。data/staging/B34・fixes_B34_20261225.csv。MERGE_REPORT §78）の確かめ。
--   判定は第7版（RV0009）だけ。新しい活動 AC008155〜AC008159（数える 3・保留 1・数えない 1）・報告 AR011954〜AR011960（AR011958 は既にある AC008150 へ）・出典 S013413〜S013443・取得範囲 MC0318〜MC0341
--   要約は、参加・実施の様子が分かる報告を先に選ぶ（ビュー v_activity_summary。B33 の形から 52 の活動で選ぶ報告が変わった）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B34：新しい活動 5（AC008155〜AC008159）の人・日・種類・第7版の判定・ほかの版の判定は無い・足した日に同じ人の同じ種類の活動はほかに無い',
  'AC008155:P0001:2026-12-24:区民相談への対応報告:数えない,AC008156:P0003:2026-12-24:祭り・地域行事:数える,AC008157:P0003:2026-12-24:その他:数える,AC008158:P0011:2026-12-24:街頭活動:数える,AC008159:P0027:2026-12-24:消防団:数える|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0009' AND j.activity_id BETWEEN 'AC008155' AND 'AC008159') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0009', 'RV0010') AND activity_id BETWEEN 'AC008155' AND 'AC008159') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id BETWEEN 'AC008155' AND 'AC008159' AND o.id < 'AC008155')
UNION ALL SELECT 'B34：X の投稿の報告 7（AR011954〜AR011960）は、出典が X の投稿（2026-12-25 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-24 15:18〜12-25 12:17）の X の投稿の報告はほかに無い',
  'P0001:2,P0003:3,P0011:1,P0027:1|0|7',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-25' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-24 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-25 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011954' AND 'AR011960' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0318' AND 'MC0341')
      AND posted_at >= TIMESTAMPTZ '2026-12-24 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-25 12:18+09')
UNION ALL SELECT 'B34：取得範囲 MC0318〜MC0341 は 24 アカウントに 1 行ずつ（取り切った・2026-12-24〜2026-12-25）・前の回の終わりの日時から始まる・出典 31 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|31|24|31|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-24' AND to_date = DATE '2026-12-25' AND collected_on = DATE '2026-12-25') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0318' AND 'MC0341') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0318' AND 'MC0341') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013413' AND 'S013443') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B34：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 24 とリポスト 3 と地域情報の自動の要約 1 は 28',
  '21|21|21|23|24|28',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0318' AND 'MC0341') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0318' AND 'MC0341') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0318' AND 'MC0341')
UNION ALL SELECT 'B34：新しい行と直した行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認|書き方は無い')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008155' AND 'AC008159' OR id = 'AC008150'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011954' AND 'AR011960' OR id IN ('AR001087', 'AR001104', 'AR004972')
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008155' AND 'AP008159'
           UNION ALL SELECT reason FROM activity_judgment WHERE activity_id BETWEEN 'AC008155' AND 'AC008159') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B34：同じ日の夕方の街頭は AC008150（P0003 12-24）に足して 1 件のまま（報告 2・場所 2）・AC008149 は 保留（12/27 B37 の運営者の決めで 数える）・全員協議会の活動の行は無い',
  '数える:日本橋箱崎町・日本橋浜町:2|数える|0',
  (SELECT j.verdict || ':' || a.place || ':' || (SELECT count(*) FROM activity_report r WHERE r.activity_id = a.id) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0009' WHERE a.id = 'AC008150') || '|' ||
  (SELECT verdict FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND activity_id = 'AC008149') || '|' ||
  (SELECT count(*) FROM activity WHERE title LIKE '%全員協議会%')
UNION ALL SELECT 'B34：要約の選び方（参加・実施の様子が分かる報告を先に）：見直した例で選ぶ報告・実施報告があるのに続報を選ぶ活動の一覧',
  'AC000918:AR001087,AC000935:AR001104,AC001378:AR001564,AC001880:AR002127,AC003321:AR009498,AC003700:AR004972,AC005142:AR007587,AC007434:AR010737,AC008120:AR011909|AC002545,AC002759,AC003922,AC004914,AC004969,AC005114,AC007691,AC007736',
  (SELECT string_agg(activity_id || ':' || activity_report_id, ',' ORDER BY activity_id) FROM v_activity_summary
    WHERE activity_id IN ('AC000918', 'AC000935', 'AC001378', 'AC001880', 'AC003321', 'AC003700', 'AC005142', 'AC007434', 'AC008120')) || '|' ||
  (SELECT string_agg(v.activity_id, ',' ORDER BY v.activity_id) FROM v_activity_summary v WHERE v.report_type <> '実施報告' AND EXISTS (SELECT 1 FROM activity_report r
     WHERE r.activity_id = v.activity_id AND r.person_id = v.person_id AND r.report_type = '実施報告'
       AND r.summary !~ '項目があります。$|見出しがあります。$|一覧に|バックナンバーに|^同じ内容の投稿|^前の投稿と同じ内容|^画像だけの投稿|（本文なし）$|PDF があります。$'));
-- =====================================================================
-- 2-60. B35（①X の 12/25 15:17 の取得：24 人の新しいポスト、定期の回、②活動の要約の次の候補。data/staging/B35・fixes_B35_20261225.csv。MERGE_REPORT §79）の確かめ。
--   本人の投稿 9・リポスト 2 に活動の報告は無いので、新しい活動・報告・判定は無い。出典 S013444〜S013467・取得範囲 MC0342〜MC0365
--   要約の 1 番目が題と場所の繰り返しだけの時は、サイトと MCP が次の候補（ビュー v_activity_summary_candidate の is_alternative = 1）に替える。繰り返しの見分けは関数 pick_summary（写しが同じことは checks_sqlite.py）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B35：X の取得範囲 MC0342〜MC0365 は 24 アカウントに 1 行ずつ（取り切った・2026-12-25〜2026-12-25）・前の回の終わりの日時から始まる・出典 S013444〜S013467 は範囲の出典 24 だけ（題と注は決まった形だけ）・この回の間（12-25 12:18〜15:17）の X の投稿の報告は無い',
  '24|24|24|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-25' AND to_date = DATE '2026-12-25' AND collected_on = DATE '2026-12-25') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0342' AND 'MC0365') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0342' AND 'MC0365') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013444' AND 'S013467') || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0342' AND 'MC0365')
      AND posted_at >= TIMESTAMPTZ '2026-12-25 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-25 15:17+09')
UNION ALL SELECT 'B35：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 9 とリポスト 2 は 11',
  '21|21|21|23|24|11',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0342' AND 'MC0365') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0342' AND 'MC0365') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0342' AND 'MC0365')
UNION ALL SELECT 'B35：運営者の返事待ちだった AC008149・AC008157（12/27 B37 の運営者の決めで 数える）', '数える|2',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND activity_id IN ('AC008149', 'AC008157'))
UNION ALL SELECT 'B35：要約の候補（v_activity_summary_candidate）は人 × 活動ごとに番号が 1 から続く・1 番目は v_activity_summary と同じ・代わりに使ってよい物は、始まりの日より後の実施報告と続報（始まりの日が後の端だけ分かる活動は、活動の日が投稿日より後でない実施報告も。B36）だけ', '0|0|0',
  (SELECT count(*) FROM (SELECT 1 FROM v_activity_summary_candidate GROUP BY activity_id, person_id HAVING min(rank_no) <> 1 OR max(rank_no) <> count(*) OR count(DISTINCT rank_no) <> count(*)) x) || '|' ||
  (SELECT count(*) FROM v_activity_summary v FULL JOIN (SELECT * FROM v_activity_summary_candidate WHERE rank_no = 1) c
      ON c.activity_id = v.activity_id AND c.person_id = v.person_id AND c.activity_report_id = v.activity_report_id WHERE v.activity_id IS NULL OR c.activity_id IS NULL) || '|' ||
  (SELECT count(*) FROM v_activity_summary_candidate c JOIN activity a ON a.id = c.activity_id
    WHERE c.is_alternative = 1 AND (c.report_type NOT IN ('実施報告', '続報') OR c.posted_on IS NULL OR c.posted_on < COALESCE(a.start_earliest, a.start_latest))
      AND NOT (a.start_earliest IS NULL AND c.report_type = '実施報告' AND EXISTS (SELECT 1 FROM activity_report r WHERE r.id = c.activity_report_id AND r.event_on <= r.posted_on)))
UNION ALL SELECT 'B35：見直した例の候補（1 番目は題の繰り返し。2 番目より後で代わりに使ってよい物）・使わない書き方の物は代わりに使わない・直した文（AR010655）', 'AC001525:AR001737:AR010655,AC003699:AR004966:AR004969+AR004967+AR004968,AC006406:AR009350:AR009351|0|1',
  (SELECT string_agg(f.activity_id || ':' || f.activity_report_id || ':' || (SELECT string_agg(c.activity_report_id, '+' ORDER BY c.rank_no) FROM v_activity_summary_candidate c
        WHERE c.activity_id = f.activity_id AND c.person_id = f.person_id AND c.rank_no > 1 AND c.is_alternative = 1), ',' ORDER BY f.activity_id)
     FROM v_activity_summary f WHERE f.activity_id IN ('AC001525', 'AC003699', 'AC006406')) || '|' ||
  (SELECT count(*) FROM v_activity_summary_candidate WHERE is_alternative = 1 AND activity_report_id IN ('AR000841', 'AR001730', 'AR005066', 'AR006019', 'AR006142', 'AR007742', 'AR007749')) || '|' ||
  (SELECT count(*) FROM activity_report WHERE id = 'AR010655' AND summary LIKE '%同氏の投稿を案内' AND summary !~ '[「」『』@＠]|本人の陣営');
-- =====================================================================
-- 2-61. B36（①X の 12/26 12:17 と 15:17 の取得 2 回分：24 人の新しいポスト、定期の回、②活動の要約の次の候補に、始まりの日が後の端だけ分かる活動の実施報告を足した。data/staging/B36・fixes_B36_20261226.csv。MERGE_REPORT §80）の確かめ。
--   判定は第7版（RV0009）だけ。新しい活動 AC008160〜AC008166（数える 6・数えない 1）・報告 AR011961〜AR011967・出典 S013468〜S013498・取得範囲 MC0366〜MC0389（2 回分を 1 アカウント 1 行に）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B36：新しい活動 7（AC008160〜AC008166）の人・日・種類・第7版の判定・ほかの版の判定は無い・足した日に同じ人の同じ種類の活動はほかに無い',
  'AC008160:P0003:2026-12-25:消防団:数える,AC008161:P0003:2026-12-26:祭り・地域行事:数える,AC008162:P0012:2026-12-26:その他:数えない,AC008163:P0027:2026-12-25:その他:数える,AC008164:P0027:2026-12-25:消防団:数える,AC008165:P0027:2026-12-26:地域清掃:数える,AC008166:P0029:2026-12-25:消防団:数える|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0009' AND j.activity_id BETWEEN 'AC008160' AND 'AC008166') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0009', 'RV0010') AND activity_id BETWEEN 'AC008160' AND 'AC008166') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id BETWEEN 'AC008160' AND 'AC008166' AND o.id < 'AC008160')
UNION ALL SELECT 'B36：X の投稿の報告 7（AR011961〜AR011967）は、出典が X の投稿（2026-12-26 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この 2 回の間（12-25 15:18〜12-26 15:17）の X の投稿の報告はほかに無い',
  'P0003:2,P0012:1,P0027:3,P0029:1|0|7',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-26' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-25 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-26 15:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR011961' AND 'AR011967' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0366' AND 'MC0389')
      AND posted_at >= TIMESTAMPTZ '2026-12-25 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-26 15:18+09')
UNION ALL SELECT 'B36：取得範囲 MC0366〜MC0389 は 24 アカウントに 1 行ずつ（取り切った・2026-12-25〜2026-12-26）・前の回の終わりの日時から始まる・出典 31 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|31|24|31|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-25' AND to_date = DATE '2026-12-26' AND collected_on = DATE '2026-12-26') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0366' AND 'MC0389') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0366' AND 'MC0389') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013468' AND 'S013498') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B36：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この 2 回の本人の投稿 32（26＋6）とリポスト 2 は 34',
  '21|21|21|23|24|34',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0366' AND 'MC0389') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0366' AND 'MC0389') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0366' AND 'MC0389')
UNION ALL SELECT 'B36：新しい行と直した行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認|書き方は無い')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id BETWEEN 'AC008160' AND 'AC008166'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id BETWEEN 'AR011961' AND 'AR011967'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id BETWEEN 'AP008160' AND 'AP008166'
           UNION ALL SELECT reason FROM activity_judgment WHERE activity_id BETWEEN 'AC008160' AND 'AC008166') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B36：運営者の返事待ちだった AC008149・AC008157（12/27 B37 の運営者の決めで 数える）・P0027 の議長会（AC008163）は議長の公務として数え、議長の在任中', '数える|2|1',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND activity_id IN ('AC008149', 'AC008157')) || '|' ||
  (SELECT count(*) FROM activity_judgment j JOIN activity a ON a.id = j.activity_id WHERE j.rubric_version_id = 'RV0009' AND j.activity_id = 'AC008163' AND j.reason LIKE '議長の在任中に議長として行った公務のため、件数に含めています。%' AND a.start_earliest >= DATE '2026-05-29')
UNION ALL SELECT 'B36：始まりの日が後の端だけ分かる活動で、代わりに使ってよくなった候補は 21（どれも実施報告・活動の日が投稿日より後でない）・見直した 4 の活動の 1 番目と代わりの候補（1 番目の選び方は変えていない）',
  '21|AC001292:AR001465:AR003385+AR003386,AC001293:AR001466:AR003459,AC001865:AR002112:AR003728,AC001867:AR002114:AR003730',
  (SELECT count(*) FROM v_activity_summary_candidate c JOIN activity a ON a.id = c.activity_id JOIN activity_report r ON r.id = c.activity_report_id
    WHERE c.is_alternative = 1 AND a.start_earliest IS NULL AND c.posted_on < a.start_latest AND c.report_type = '実施報告' AND r.event_on <= r.posted_on) || '|' ||
  (SELECT string_agg(f.activity_id || ':' || f.activity_report_id || ':' || (SELECT string_agg(c.activity_report_id, '+' ORDER BY c.rank_no) FROM v_activity_summary_candidate c
        WHERE c.activity_id = f.activity_id AND c.person_id = f.person_id AND c.rank_no > 1 AND c.is_alternative = 1), ',' ORDER BY f.activity_id)
     FROM v_activity_summary f WHERE f.activity_id IN ('AC001292', 'AC001293', 'AC001865', 'AC001867'));
-- =====================================================================
-- 2-62. B37（①X の 12/27 12:17 の取得：24 人の新しいポスト、定期の回、②運営者 12/27 の決め 2 件〈AC008157・AC008149 を数える〉。data/staging/B37・fixes_B37_20261227.csv。MERGE_REPORT §81）の確かめ。
--   判定は第7版（RV0009）だけ。新しい活動 AC008167（数える）・報告 AR011968・出典 S013499〜S013523・取得範囲 MC0390〜MC0413
--   2 件は基準に定めの無い個別の決め。第7版の判定と理由だけを直し、数え方の本文・種類・役割・前の版の判定は変えていない。同じ理由の保留（AC008134 など）も変えていない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B37：新しい活動 1（AC008167。消防団の歳末特別警戒の 2 日目）の人・日・種類・第7版の判定・ほかの版の判定は無い・足した日に同じ人の同じ種類の活動はほかに無い',
  'AC008167:P0003:2026-12-26:消防団:数える|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0009' AND j.activity_id = 'AC008167') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id NOT IN ('RV0009', 'RV0010') AND activity_id = 'AC008167') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id = 'AC008167' AND o.id < 'AC008167')
UNION ALL SELECT 'B37：X の投稿の報告 1（AR011968）は、出典が X の投稿（2026-12-27 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-26 15:18〜12-27 12:17）の X の投稿の報告はほかに無い',
  'P0003:1|0|1',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-27' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-26 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-27 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id = 'AR011968' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0390' AND 'MC0413')
      AND posted_at >= TIMESTAMPTZ '2026-12-26 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-27 12:18+09')
UNION ALL SELECT 'B37：取得範囲 MC0390〜MC0413 は 24 アカウントに 1 行ずつ（取り切った・2026-12-26〜2026-12-27）・前の回の終わりの日時から始まる・出典 25 のうち範囲の出典 24・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|25|24|25|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-26' AND to_date = DATE '2026-12-27' AND collected_on = DATE '2026-12-27') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0390' AND 'MC0413') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0390' AND 'MC0413') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X') || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013499' AND 'S013523') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B37：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 17 とリポスト 6 は 23',
  '21|21|21|23|24|23',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0390' AND 'MC0413') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0390' AND 'MC0413') || '|' ||
  (SELECT sum(n) FROM xrun WHERE id BETWEEN 'MC0390' AND 'MC0413')
UNION ALL SELECT 'B37：新しい行と直した行の公開の文（活動・報告・参加・判定）にかぎかっこ・@・取り方の言葉・連絡先・URL・行ごとの日付の注が無い', '0|0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)') || '|' ||
          count(*) FILTER (WHERE x ~ '時点|現在|改めて|改めま|追記|確認した日|[0-9]+/[0-9]+ ?に確認|書き方は無い')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id = 'AC008167'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id = 'AR011968'
           UNION ALL SELECT self_framing FROM activity_participant WHERE id = 'AP008167'
           UNION ALL SELECT reason FROM activity_judgment WHERE activity_id IN ('AC008167', 'AC008149', 'AC008157')) t WHERE x IS NOT NULL)
UNION ALL SELECT 'B37：運営者の決めの 2 件は第7版で 数える・理由に運営者の判断と書く・AC008149 は出席の記載が無いので役割は 不明 のまま、理由に出席の記載が無いと書く・第6版の AC008149 は 保留 のまま・運営者の判断で数えた活動はほかに無い・AC008134 は 保留 のまま',
  'AC008149:P0027:数える:不明,AC008157:P0003:数える:参加|1|保留|2|保留',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || j.verdict || ':' || p.role, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id WHERE j.rubric_version_id = 'RV0009' AND j.activity_id IN ('AC008149', 'AC008157')) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND activity_id = 'AC008149' AND reason LIKE '%本人が出席したとの記載はありません。') || '|' ||
  (SELECT string_agg(verdict, ',') FROM activity_judgment WHERE rubric_version_id = 'RV0008' AND activity_id = 'AC008149') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND verdict = '数える' AND reason LIKE '%運営者の判断%') || '|' ||
  (SELECT verdict FROM activity_judgment WHERE rubric_version_id = 'RV0009' AND activity_id = 'AC008134');
-- =====================================================================
-- 2-63. B38（X の 12/27 15:17 の取得：24 人の新しいポスト、定期の回。data/staging/B38・fixes_B38_20261227.csv。MERGE_REPORT §82）の確かめ。
--   新しい活動は無い（意見・案内・紹介・身の回りの話だけ）。出典 S013524〜S013547（範囲の出典だけ）・取得範囲 MC0414〜MC0437。数えた数は B37 と同じ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B38：この回の間（12-27 12:18〜15:17）の X の投稿の報告は無い', '0',
  (SELECT count(*)::text FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0414' AND 'MC0437')
      AND posted_at >= TIMESTAMPTZ '2026-12-27 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-27 15:18+09')
UNION ALL SELECT 'B38：取得範囲 MC0414〜MC0437 は 24 アカウントに 1 行ずつ（取り切った・2026-12-27〜2026-12-27）・前の回の終わりの日時から始まる・出典 24 はどれも範囲の出典・題と注は決まった形だけ（取り方の事情を書かない）・X の投稿の URL の出典は重ならない',
  '24|24|24|24|24|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-27' AND to_date = DATE '2026-12-27' AND collected_on = DATE '2026-12-27') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0414' AND 'MC0437') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0414' AND 'MC0437') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE title LIKE 'X のプロフィールの投稿と返信の一覧（%') || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X' AND retrieved_on = DATE '2026-12-27') || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013524' AND 'S013547') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B38：2026-12 の月ごとの数（21 アカウント）の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿は 5（P0005 1・P0012 3・P0027 1）でリポスト 0',
  '21|21|21|23|24|MA0083:1,MA0119:1,MA0129:3',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0414' AND 'MC0437') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0414' AND 'MC0437') || '|' ||
  (SELECT string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FROM xrun WHERE id BETWEEN 'MC0414' AND 'MC0437' AND n > 0)
UNION ALL SELECT 'B38：活動・報告・判定の最後の番号（この回は 1 行も足していない。活動と報告は 12/28 B43 で 1 つずつ・12/29 B45 で 81・B46 で 3・12/30 B50 で 5 ずつ・B51 で報告 1・12/31 B52 で活動と判定 6・報告 8、B53 で活動と判定 16・報告 17、B54 で活動と判定 605・報告 463、1/1 B55 で活動と判定・報告 7 ずつ、B56 で活動と判定 11・報告 12、1/2 B57 で活動と判定 4・報告 7、B58 で活動と判定・報告 1 ずつを足した）', 'AC008907|AR012574|AJ051835',
  (SELECT max(id) FROM activity) || '|' || (SELECT max(id) FROM activity_report) || '|' || (SELECT max(id) FROM activity_judgment WHERE rubric_version_id <> 'RV0010');
-- =====================================================================
-- 2-64. B39（活動の数え方の第8版 RV0010。data/staging/B39・fixes_B39_20261228.csv。MERGE_REPORT §83）の確かめ。
--   第7版（RV0009）の判定 8,164 を全部写して、来訪・面会など（①）と、行われている最中の本人の発信がある行事（②）を数えるに。第7版の本文と判定はそのまま（本文の頭に置き換えの一文）。
--   ②は参加・出席の記載が無いことを理由に書き、役割は 不明。活動・報告・出典・取得範囲は変えていない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B39：第8版の行（案・第7版を置き換え）と、第7版の本文の頭の置き換えの一文・第7版の本文に第8版の決まりが無い',
  'RV0010|暫定版 第8版（2026年12月）|案|RV0009|# 議会の外の活動の数え方（暫定版 第8版・2026年12月）|1|0',
  (SELECT id || '|' || version || '|' || status || '|' || supersedes_id || '|' || split_part(body, E'\n', 1) || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0009' AND body LIKE E'%\n\nこの版は、暫定版 第8版（2026年12月）に置き換えられています。\n%') || '|' ||
          (SELECT count(*) FROM rubric_version WHERE id = 'RV0009' AND (body LIKE '%第8版（2026年12月28日）%' OR body LIKE '%- 来訪・面会など：%'))
     FROM rubric_version WHERE rubric_id = 'RB0001' AND id = 'RV0010')
UNION ALL SELECT 'B39：第8版の判定は活動1つに1行（第7版と同じ活動・同じ人）・第7版の判定の数', '8904|8904|0|740|8164',
  (SELECT (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010') || '|' ||
          (SELECT count(DISTINCT activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0010') || '|' ||
          (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = a.id AND j.rubric_version_id = 'RV0010')) || '|' ||
          (SELECT count(*) FROM activity_judgment j0 WHERE j0.rubric_version_id = 'RV0010' AND NOT EXISTS (SELECT 1 FROM activity_judgment j9
             WHERE j9.rubric_version_id = 'RV0009' AND j9.activity_id = j0.activity_id AND j9.person_id = j0.person_id)) || '|' ||
          (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0009'))
UNION ALL SELECT 'B39：第7版と第8版で判定の違う 155 は 保留→数える 145・数えない→数える 10 だけ（12/28 B40 で 15 足した）。判定が同じで理由だけ違う 8（保留 6・個別の決めだった 数える 2）', '保留→数える:151,数えない→保留:1,数えない→数える:13|保留:6,数える:3',
  (SELECT string_agg(k || ':' || n, ',' ORDER BY k) FROM (SELECT j9.verdict || '→' || j0.verdict AS k, count(*) AS n FROM activity_judgment j0 JOIN activity_judgment j9 ON j9.activity_id = j0.activity_id AND j9.person_id = j0.person_id AND j9.rubric_version_id = 'RV0009' WHERE j0.rubric_version_id = 'RV0010' AND j9.verdict <> j0.verdict GROUP BY 1) x) || '|' ||
  (SELECT string_agg(k || ':' || n, ',' ORDER BY k) FROM (SELECT j0.verdict AS k, count(*) AS n FROM activity_judgment j0 JOIN activity_judgment j9 ON j9.activity_id = j0.activity_id AND j9.person_id = j0.person_id AND j9.rubric_version_id = 'RV0009' WHERE j0.rubric_version_id = 'RV0010' AND j9.verdict = j0.verdict AND j9.reason IS DISTINCT FROM j0.reason GROUP BY 1) x)
UNION ALL SELECT 'B39：判定が変わったのは、狙った活動だけ（一覧の 140 と、12/28 B40 の 15〈2-65〉。一覧に無い物 15・一覧で変わっていない物 0）', '165|25',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j0.activity_id NOT IN ('AC000245', 'AC000350', 'AC000533', 'AC000534', 'AC001559', 'AC001560', 'AC001578', 'AC001787', 'AC002012', 'AC002128', 'AC002276', 'AC002312', 'AC002337', 'AC002340', 'AC002442', 'AC002492', 'AC002862', 'AC002979', 'AC003151', 'AC003533', 'AC003573', 'AC003606', 'AC003607', 'AC003691', 'AC003701', 'AC003873', 'AC003885', 'AC003944', 'AC004015', 'AC004033', 'AC004123', 'AC004145', 'AC004169', 'AC004243', 'AC004325', 'AC004416', 'AC004434', 'AC004640', 'AC004706', 'AC004866', 'AC004868', 'AC004971', 'AC005046', 'AC005124', 'AC005174', 'AC005175', 'AC005207', 'AC005208', 'AC005213', 'AC005252', 'AC005255', 'AC005262', 'AC005277', 'AC005282', 'AC005284', 'AC005309', 'AC005362', 'AC005406', 'AC005766', 'AC005837', 'AC005935', 'AC005961', 'AC005995', 'AC006012', 'AC006014', 'AC006019', 'AC006078', 'AC006097', 'AC006138', 'AC006141', 'AC006151', 'AC006152', 'AC006153', 'AC006154', 'AC006155', 'AC006163', 'AC006236', 'AC006313', 'AC006393', 'AC006400', 'AC006409', 'AC006427', 'AC006451', 'AC006452', 'AC006457', 'AC006463', 'AC006697', 'AC006709', 'AC006760', 'AC006761', 'AC006798', 'AC006809', 'AC006844', 'AC006848', 'AC006851', 'AC006859', 'AC006866', 'AC006873', 'AC006883', 'AC006888', 'AC006889', 'AC006892', 'AC006894', 'AC006902', 'AC006904', 'AC006910', 'AC006922', 'AC006945', 'AC006951', 'AC006976', 'AC006983', 'AC007028', 'AC007029', 'AC007030', 'AC007032', 'AC007085', 'AC007184', 'AC007197', 'AC007228', 'AC007237', 'AC007251', 'AC007252', 'AC007320', 'AC007345', 'AC007349', 'AC007350', 'AC007486', 'AC007523', 'AC007720', 'AC007806', 'AC007894', 'AC007932', 'AC007936', 'AC007942', 'AC007950', 'AC007961', 'AC008001', 'AC008007', 'AC008043', 'AC008074')) FROM activity_judgment j0 JOIN activity_judgment j9 ON j9.activity_id = j0.activity_id AND j9.person_id = j0.person_id AND j9.rubric_version_id = 'RV0009' WHERE j0.rubric_version_id = 'RV0010' AND j9.verdict <> j0.verdict)
UNION ALL SELECT 'B39：第8版の判定ごとの数', '保留:1441,参考（公務）:137,参考（本業）:226,数えない:413,数える:6687',
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0010' GROUP BY 1) x)
UNION ALL SELECT 'B39：第8版で数えた数（人ごと。第7版の 5,936 から）', 'P0001:365,P0002:167,P0003:1252,P0004:124,P0005:500,P0006:251,P0007:141,P0008:294,P0009:72,P0010:77,P0011:115,P0012:237,P0013:549,P0014:75,P0015:54,P0016:256,P0017:118,P0018:111,P0019:247,P0020:6,P0021:229,P0024:16,P0025:328,P0026:35,P0027:710,P0028:15,P0029:137,P0030:206|6687',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) || '|' || sum(n) FROM (
     SELECT person_id, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0010' AND verdict = '数える' GROUP BY 1) x)
UNION ALL SELECT 'B39：①の 51 と②の 91 の判定と理由の形・②の役割はどれも 不明・②の理由に参加・出席の記載が無いことを書く・運営者の判断と書いた理由は無い', '数える|51|数える|91|不明|0',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND reason LIKE '来訪・面会・打合せ・意見交換・聞き取りなどのため、件数に含めています。%'
      AND activity_id IN ('AC000350', 'AC000533', 'AC000534', 'AC001559', 'AC001560', 'AC001578', 'AC001787', 'AC002276', 'AC002312', 'AC002337', 'AC002340', 'AC002492', 'AC002862', 'AC003151', 'AC003691', 'AC003885', 'AC004015', 'AC004033', 'AC004123', 'AC004145', 'AC004169', 'AC004325', 'AC004434', 'AC004640', 'AC004866', 'AC004868', 'AC004971', 'AC005046', 'AC005207', 'AC005208', 'AC005252', 'AC005406', 'AC005766', 'AC006012', 'AC006014', 'AC006019', 'AC006097', 'AC006313', 'AC006451', 'AC006452', 'AC006457', 'AC006463', 'AC006922', 'AC007251', 'AC007252', 'AC007523', 'AC007894', 'AC007936', 'AC007961', 'AC008007', 'AC008157')) || '|' ||
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010'
      AND reason LIKE '行われている最中の本人の発信があるため、件数に含めています。発信に、本人が参加・出席したとの記載はありません。%' AND activity_id IN ('AC000245', 'AC002012', 'AC002128', 'AC002442', 'AC002979', 'AC003533', 'AC003573', 'AC003606', 'AC003607', 'AC003701', 'AC003873', 'AC003944', 'AC004243', 'AC004416', 'AC004706', 'AC005124', 'AC005174', 'AC005175', 'AC005213', 'AC005255', 'AC005262', 'AC005277', 'AC005282', 'AC005284', 'AC005309', 'AC005362', 'AC005837', 'AC005935', 'AC005961', 'AC005995', 'AC006078', 'AC006138', 'AC006141', 'AC006151', 'AC006152', 'AC006153', 'AC006154', 'AC006155', 'AC006163', 'AC006236', 'AC006393', 'AC006400', 'AC006409', 'AC006427', 'AC006697', 'AC006709', 'AC006760', 'AC006761', 'AC006798', 'AC006809', 'AC006844', 'AC006848', 'AC006851', 'AC006859', 'AC006866', 'AC006873', 'AC006883', 'AC006888', 'AC006889', 'AC006892', 'AC006894', 'AC006902', 'AC006904', 'AC006910', 'AC006945', 'AC006951', 'AC006976', 'AC006983', 'AC007028', 'AC007029', 'AC007030', 'AC007032', 'AC007085', 'AC007184', 'AC007197', 'AC007228', 'AC007237', 'AC007320', 'AC007345', 'AC007349', 'AC007350', 'AC007486', 'AC007720', 'AC007806', 'AC007932', 'AC007942', 'AC007950', 'AC008001', 'AC008043', 'AC008074', 'AC008149')) || '|' ||
  (SELECT string_agg(DISTINCT p.role, ',') FROM activity_participant p JOIN activity_judgment j ON j.activity_id = p.activity_id AND j.person_id = p.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.reason LIKE '行われている最中の本人の発信がある%') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND verdict = '数える' AND reason LIKE '%運営者%')
UNION ALL SELECT 'B39：定めを優先して 保留 のままの 6・振り返りの紹介の AC008134・本人の参加が取りやめの AC007402 は 保留', '保留|8',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND activity_id IN ('AC001577', 'AC001593', 'AC004572', 'AC007402', 'AC007407', 'AC007505', 'AC007508', 'AC008134'))
UNION ALL SELECT 'B39：②には、活動の期間の中の日（日が幅でしか分からない物は投稿日）の本人の発信がある（引用で分かる AC007320 と、午前0時台の発信を除く）・来訪・面会などの 保留 の理由は残っていない・数えるの理由に 保留 の言い方が無い', '0|0|0',
  (SELECT count(*) FROM activity a WHERE a.id IN ('AC000245', 'AC002012', 'AC002128', 'AC002442', 'AC002979', 'AC003533', 'AC003573', 'AC003606', 'AC003607', 'AC003701', 'AC003873', 'AC003944', 'AC004243', 'AC004416', 'AC004706', 'AC005124', 'AC005174', 'AC005175', 'AC005213', 'AC005255', 'AC005262', 'AC005277', 'AC005282', 'AC005284', 'AC005309', 'AC005362', 'AC005837', 'AC005935', 'AC005961', 'AC005995', 'AC006078', 'AC006138', 'AC006141', 'AC006151', 'AC006152', 'AC006153', 'AC006154', 'AC006155', 'AC006163', 'AC006236', 'AC006393', 'AC006400', 'AC006409', 'AC006427', 'AC006697', 'AC006709', 'AC006760', 'AC006761', 'AC006798', 'AC006809', 'AC006844', 'AC006848', 'AC006851', 'AC006859', 'AC006866', 'AC006873', 'AC006883', 'AC006888', 'AC006889', 'AC006892', 'AC006894', 'AC006902', 'AC006904', 'AC006910', 'AC006945', 'AC006951', 'AC006976', 'AC006983', 'AC007028', 'AC007029', 'AC007030', 'AC007032', 'AC007085', 'AC007184', 'AC007197', 'AC007228', 'AC007237', 'AC007345', 'AC007349', 'AC007350', 'AC007486', 'AC007720', 'AC007806', 'AC007932', 'AC007942', 'AC007950', 'AC008001', 'AC008043', 'AC008074', 'AC008149') AND NOT EXISTS (SELECT 1 FROM activity_report r WHERE r.activity_id = a.id
      AND r.posted_on BETWEEN COALESCE(a.start_earliest, a.start_latest) AND COALESCE(a.end_latest, a.start_latest, a.start_earliest))) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND reason LIKE '来訪・面会・打合せ・意見交換・聞き取りで、%') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND verdict = '数える' AND reason ~ '保留|判断できない|確認できない')
UNION ALL SELECT 'B39：第8版の理由はどれも です・ます。改めた 148 にかぎかっこ・日付の注・取り方の言葉が無い', '0|174|0|0|0',
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND reason IS NOT NULL AND reason !~ '(す|ん)。$') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE j0.reason ~ '[「」『』@＠]') || '|' ||
          count(*) FILTER (WHERE j0.reason ~ '時点|現在|改めて|改めま|追記|確認した日|2026年') || '|' ||
          count(*) FILTER (WHERE j0.reason ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)')
     FROM activity_judgment j0 JOIN activity_judgment j9 ON j9.activity_id = j0.activity_id AND j9.person_id = j0.person_id AND j9.rubric_version_id = 'RV0009' WHERE j0.rubric_version_id = 'RV0010' AND (j9.verdict <> j0.verdict OR j0.reason IS DISTINCT FROM j9.reason))
UNION ALL SELECT 'B39：第8版の本文の決まり（前書き・来訪・面会など・行われている最中の発信・相手または用件ごとに 1 件・数えないもの 2・保留とするもの）・前の版の決まりは残る・運営の中の呼び名が無い', '1|1|1|1|1|0|1|0',
  (SELECT (body LIKE '%第8版（2026年12月28日）で、来訪・面会・打合せ・意見交換・聞き取り・あいさつの訪問と、行われている最中の本人の発信がある行事を数えるように改めました%')::int || '|' ||
          (body LIKE '%- 町を歩いて回る活動：%- 来訪・面会など：%## 数え方%')::int || '|' ||
          (body LIKE '%行われている最中の本人の発信があるものは、本人が参加・出席したとの記載がなくても数えます。%## 数え方%')::int || '|' ||
          (body LIKE '%- 来訪・面会などは、相手または用件ごとに1件とします。%')::int || '|' ||
          (body LIKE '%## 数えないもの%行われている最中の本人の発信があるものは、上の決まりで数えます。%- 本人が参加・実施したとの記載がないもの（行われている最中の本人の発信があるものを除きます）。%## 保留とするもの%本人が参加したかを確認できないもの（行われている最中の本人の発信があるものを除きます）%')::int || '|' ||
          (split_part(body, '## 保留とするもの', 2) LIKE '%来訪・面会%')::int || '|' ||
          (body LIKE '%- 講演会・勉強会など：%- 視察・施設の見学：%- ボランティアの活動：%' AND body LIKE '%家族として出た行事と家族の用事は数えないことを定めました%' AND body LIKE '%議長が議長の在任中に議長として行った公務%')::int || '|' ||
          (body ~ ('運営者|B39|RV0|' || 'Nana' || 'P|AI|取得|収集'))::int
     FROM rubric_version WHERE id = 'RV0010');
-- =====================================================================
-- 2-65. B40（一般質問を 27 人分・委員会の会議録 18 本・点検の直し。data/staging/B40・SEIBI_20261228・fixes_B40a/b/c。MERGE_REPORT §84）の確かめ。
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B40：27 人の一般質問・代表質問の件数（全部：今の任期。SHITSUMON/check/counts_27.csv と同じ）', 'P0001:13:5,P0002:4:4,P0003:8:4,P0004:14:8,P0005:15:9,P0006:13:6,P0008:14:6,P0009:6:3,P0010:8:4,P0011:19:11,P0012:9:9,P0013:3:1,P0014:7:7,P0015:11:7,P0016:8:4,P0017:7:3,P0018:8:4,P0019:12:6,P0020:16:9,P0021:4:4,P0024:16:9,P0025:4:2,P0026:9:6,P0027:5:2,P0028:4:3,P0029:4:4,P0030:3:3',
  (SELECT string_agg(person_id || ':' || n || ':' || t, ',' ORDER BY person_id) FROM (
     SELECT s.person_id, count(*) AS n, count(*) FILTER (WHERE m.held_on >= DATE '2023-05-01') AS t
       FROM speech s JOIN meeting m ON m.id = s.meeting_id JOIN cur27 c ON c.person_id = s.person_id WHERE s.kind IN ('一般質問', '代表質問') GROUP BY 1) x)
UNION ALL SELECT 'B40：一般質問・代表質問（全部・件名の無い物・原文の無い物・原文の無い物の日・同じ人の同じ日の 2 件）', '252|0|18|2026-09-16:5,2026-09-17:4,2026-11-20:4,2026-11-24:5|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM speech_topic t WHERE t.speech_id = s.id)) || '|' ||
          count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM speech_remark r WHERE r.speech_id = s.id)) FROM speech s WHERE s.kind IN ('一般質問', '代表質問')) || '|' ||
  (SELECT string_agg(d || ':' || n, ',' ORDER BY d) FROM (SELECT m.held_on::text AS d, count(*) AS n FROM speech s JOIN meeting m ON m.id = s.meeting_id
     WHERE s.kind IN ('一般質問', '代表質問') AND NOT EXISTS (SELECT 1 FROM speech_remark r WHERE r.speech_id = s.id) GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM (SELECT person_id, m.held_on FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.kind IN ('一般質問', '代表質問') GROUP BY 1, 2 HAVING count(*) > 1) x)
UNION ALL SELECT 'B40：質問の件名の行・原文の無い質問の注に確かめた日がある・その日の順は 1 からの続き番号（同じ日に同じ順が無い）', '1032|18|0',
  (SELECT count(*)::text FROM speech_topic) || '|' ||
  (SELECT count(*) FROM speech s WHERE s.kind IN ('一般質問', '代表質問') AND NOT EXISTS (SELECT 1 FROM speech_remark r WHERE r.speech_id = s.id) AND s.note LIKE '%未掲載。2026-12-28 時点%') || '|' ||
  (SELECT count(*) FROM (SELECT s.meeting_id, s.order_in_day FROM speech s WHERE s.kind IN ('一般質問', '代表質問') GROUP BY 1, 2 HAVING count(*) > 1) x)
UNION ALL SELECT 'B40：原文の番号は 1 からの続き・char_count は原文の字の数（一般質問・代表質問・討論と、2026-08 からの委員会）', '0|0',
  (SELECT count(*) FROM (SELECT speech_id FROM speech_remark GROUP BY 1 HAVING min(seq) <> 1 OR max(seq) <> count(*)) x) || '|' ||
  (SELECT count(*) FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.char_count IS NOT NULL AND (s.kind IN ('一般質問', '代表質問', '討論') OR m.held_on >= DATE '2026-08-01')
      AND s.char_count <> (SELECT sum(length(r.text)) FROM speech_remark r WHERE r.speech_id = s.id))
UNION ALL SELECT 'B40：2026-08〜10 の委員会の会議録（会議・出席・欠席・質疑・議事進行・原文）', '18|149|5|53|10|539',
  (SELECT count(*)::text FROM meeting WHERE held_on BETWEEN DATE '2026-08-01' AND DATE '2026-10-31' AND body_kind <> '本会議') || '|' ||
  (SELECT count(*) FILTER (WHERE a.status = '出席') || '|' || count(*) FILTER (WHERE a.status = '欠席') FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE m.held_on > DATE '2026-07-31') || '|' ||
  (SELECT count(*) FILTER (WHERE s.kind <> '議事進行') || '|' || count(*) FILTER (WHERE s.kind = '議事進行') FROM speech s JOIN meeting m ON m.id = s.meeting_id
    WHERE m.held_on > DATE '2026-07-31' AND m.body_kind <> '本会議') || '|' ||
  (SELECT count(*) FROM speech_remark r JOIN speech s ON s.id = r.speech_id JOIN meeting m ON m.id = s.meeting_id WHERE m.held_on > DATE '2026-07-31')
UNION ALL SELECT 'B40：同じ URL の出典の行が 2 つ無い（会議録）・議会運営委員会の 3 本は 1 つずつ', '0|3',
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE '%kaigiroku.cgi/%' GROUP BY 1 HAVING count(*) > 1) x) || '|' ||
  (SELECT count(*) FROM source WHERE url LIKE '%/r08/gikaiunei20260915.html' OR url LIKE '%/r08/gikaiunei20260925.html' OR url LIKE '%/r08/gikaiunei20261016.html')
UNION ALL SELECT 'B40：令和8年第三回定例会の議決 11 件の日は 1 つに決まる（9/25 が 4・10/16 が 7）', '2026-09-25:4,2026-10-16:7|0',
  (SELECT string_agg(d || ':' || n, ',' ORDER BY d) FROM (SELECT d.decided_earliest::text AS d, count(*) AS n FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0022' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0022' AND (d.decided_earliest <> d.decided_latest OR d.decided_text IS NOT NULL))
UNION ALL SELECT 'B40：経歴の二重 23 組は 1 行ずつ（消した行 0・残した行 23・出典が 2 つある行 23・行き先 23）', '0|23|23|23',
  (SELECT count(*)::text FROM career WHERE id IN (SELECT old_id FROM id_redirect WHERE old_id LIKE 'CR%')) || '|' ||
  (SELECT count(*) FROM career WHERE id IN (SELECT new_id FROM id_redirect WHERE old_id LIKE 'CR%')) || '|' ||
  (SELECT count(*) FROM career c WHERE id IN (SELECT new_id FROM id_redirect WHERE old_id LIKE 'CR%')
      AND EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'career' AND f.target_id = c.id AND f.role = '根拠' AND f.source_id <> c.source_id AND f.source_id IN ('S001317', 'S001318'))) || '|' ||
  (SELECT count(*) FROM id_redirect WHERE old_id LIKE 'CR%')
UNION ALL SELECT 'B40：委員の始まりの幅（海老原・原田）と、その前の会議に委員として出ていないこと', 'CMM0178:2026-09-11〜2026-11-24:true,CMM0195:2026-09-04〜2026-11-24:true|0',
  (SELECT string_agg(id || ':' || start_earliest || '〜' || start_latest || ':' || is_ongoing, ',' ORDER BY id) FROM committee_member WHERE id IN ('CMM0178', 'CMM0195')) || '|' ||
  (SELECT count(*) FROM committee_member c JOIN meeting m ON m.committee_id = c.committee_id JOIN meeting_attendance a ON a.meeting_id = m.id AND a.person_id = c.person_id
    WHERE c.id IN ('CMM0178', 'CMM0195') AND m.held_on BETWEEN DATE '2026-05-29' AND c.start_earliest AND a.note NOT LIKE '%議長%')
UNION ALL SELECT 'B40：今も続く委員の、会議録の回数の注は、出欠の行の数と同じ（議長・副議長・代理としての出席を除く）', '0',
  (SELECT count(*)::text FROM committee_member c, LATERAL (SELECT regexp_match(c.note, '出席 (\d+) 回・欠席者の欄 (\d+) 回（([\d-]+)〜([\d-]+)）') AS r) x
    WHERE c.is_ongoing AND x.r IS NOT NULL AND EXISTS (SELECT 1 FROM meeting m WHERE m.committee_id = c.committee_id AND m.held_on > DATE '2026-07-31')
      AND x.r[1] || '|' || x.r[2] || '|' || x.r[4] <> (SELECT count(*) FILTER (WHERE a.status = '出席') || '|' || count(*) FILTER (WHERE a.status = '欠席') || '|' || max(m.held_on)
             FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE a.person_id = c.person_id AND m.committee_id = c.committee_id AND m.held_on >= x.r[3]::date
              AND a.note !~ '「(議長|副議長|代理)'))
UNION ALL SELECT 'B40：未確認事項（未解決・政務活動費の同じ文は議会全体の 2 行だけ・行き先 46）', '84|2:0|46',
  (SELECT count(*) FROM open_item WHERE status = '未解決') || '|' || (SELECT count(*) || ':' || count(person_id) FROM open_item WHERE status = '未解決' AND question LIKE '全議員・全会派の政務活動費の%') || '|' ||
  (SELECT count(*) FROM id_redirect WHERE old_id LIKE 'OI%')
UNION ALL SELECT 'B40：所属・政務活動費・会派・未確認事項（未解決の問い）の文に、内部の表の名前と所属・委員の番号が無い', '0',
  (SELECT count(*)::text FROM (SELECT concat_ws(' ', start_text, end_text, note) AS t FROM affiliation UNION ALL SELECT note FROM expense_report UNION ALL SELECT note FROM org
     UNION ALL SELECT question FROM open_item WHERE status = '未解決') x WHERE t ~ 'fact_source|open_item|(^|[^A-Za-z])(AF|CMM)[0-9]{4}|DB (に|の)')
UNION ALL SELECT 'B40：ながい かよの党籍は 1 つだけ続いている・年齢の幅は基準日 2026-12-28 で 4 人とも 1 つに決まる', '1|P0003:45,P0026:49,P0027:61,P0029:41',
  (SELECT count(*)::text FROM affiliation a JOIN org o ON o.id = a.org_id WHERE a.person_id = 'P0014' AND o.kind = '政党' AND a.is_ongoing IS DISTINCT FROM false) || '|' ||
  (SELECT string_agg(id || ':' || CASE WHEN x = y THEN x::text ELSE x || '〜' || y END, ',' ORDER BY id) FROM (
     SELECT id, date_part('year', age(DATE '2026-12-28', birth_latest)) AS x, date_part('year', age(DATE '2026-12-28', birth_earliest)) AS y FROM person WHERE id IN ('P0003', 'P0026', 'P0027', 'P0029')) p)
UNION ALL SELECT 'B40：原文で本人の参加・実施を確かめた活動 15 は 数える（第9版ではなく第8版の判定を直した。前の 6,076 に 15 を足して 6,091）', '数える|15|6687',
  (SELECT string_agg(DISTINCT verdict, ',') || '|' || count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND activity_id IN ('AC000003', 'AC001476', 'AC001478', 'AC001488', 'AC002089', 'AC003591',
      'AC003664', 'AC003905', 'AC003922', 'AC003959', 'AC005117', 'AC005118', 'AC005923', 'AC006432', 'AC007287')) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND verdict = '数える');
-- =====================================================================
-- 2-66. B41（12/28：区長の約束のその後〈行政評価・計画・予算・指標〉・立候補予定者と新人・現職の状況・いま公開している政策・訂正の記録。
--   data/staging/SEIBI_20261228/{KUCHO,KOHOSHA,GENSHOKU_SEISAKU}・data/staging/B41・fixes_B41_20261228.csv・MERGE_REPORT §85）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B41：区長のその後に足した記録（種類ごと）・所信表明の一文 2・種類のある行はどれも値の区分がある', '区の自己評価つき 25|予算:9,始めた・広げた:14,指標・実績:27,経過:9,縮小・中止・遅れ:6,計画:11,課題:5|2|0',
  (SELECT '区の自己評価つき ' || count(*) FILTER (WHERE self_assessment IS NOT NULL) FROM pledge_followup) || '|' ||
  (SELECT string_agg(record_type || ':' || n, ',' ORDER BY record_type) FROM (SELECT record_type, count(*) n FROM pledge_followup WHERE record_type IS NOT NULL GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM pledge_followup WHERE id IN ('PF0155', 'PF0156')) || '|' || (SELECT count(*) FROM pledge_followup WHERE (record_type IS NULL) <> (value_basis IS NULL))
UNION ALL SELECT 'B41：区の自己評価は、区の行政評価の出典のある「区の発表」か、学童クラブの行（会議録と行政評価の両方が出典）だけ・議員の行には無い', '0|0',
  (SELECT count(*) FROM pledge_followup f WHERE self_assessment IS NOT NULL AND NOT EXISTS (SELECT 1 FROM fact_source x JOIN source s ON s.id = x.source_id
     WHERE x.target_table = 'pledge_followup' AND x.target_id = f.id AND s.title LIKE '%行政評価%')) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id !~ 'K-' AND (f.record_type IS NOT NULL OR f.self_assessment IS NOT NULL))
UNION ALL SELECT 'B41：基幹相談支援センターの相談件数（3,702→3,686→3,281→1,576。減った要因の区の説明が p.97 にある。区の自己評価は引用）', '1|p.97、p.87',
  (SELECT count(*) FROM pledge_followup WHERE pledge_item_id = 'PI000463' AND what LIKE '%3,702件、5年度3,686件、6年度3,281件、7年度1,576件%') || '|' ||
  (SELECT string_agg(x.locator, ',') FROM fact_source x JOIN pledge_followup f ON f.id = x.target_id WHERE x.target_table = 'pledge_followup' AND f.what LIKE '%基幹相談支援センター%')
UNION ALL SELECT 'B41：指標の値（行|指標|約束）・種類・公衆便所の洋式化は無い・値の文に判定の語が無い・注に差の計算が無い', '183|36|8|基準:19,実績:109,目標:55|0|0|0',
  (SELECT count(*) || '|' || count(DISTINCT indicator_key) || '|' || count(DISTINCT pledge_item_id) FROM pledge_indicator) || '|' ||
  (SELECT string_agg(value_kind || ':' || n, ',' ORDER BY value_kind) FROM (SELECT value_kind, count(*) n FROM pledge_indicator GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM pledge_indicator WHERE name LIKE '%洋式%') || '|' || (SELECT count(*) FROM pledge_indicator WHERE value_text ~ '達成|上回|下回') || '|' ||
  (SELECT count(*) FROM pledge_indicator WHERE note ~ '達成|上回|下回|差は|ポイント')
UNION ALL SELECT 'B41：区長の答弁（次の選挙）は 1 行・立候補する／しないに数えない・出典は質問した議員のブログ（第三者・二次）2・会議録は未公開と注にある', '1|まだ決めていないと答弁|2026-11-20|第三者:二次|2|true',
  (SELECT count(*) || '|' || max(ci.intent) || '|' || max(ci.stated_earliest) || '|' || max(s.author_type || ':' || s.primary_kind) FROM candidacy_intent ci JOIN source s ON s.id = ci.source_id WHERE ci.election_id = 'E2027K') || '|' ||
  (SELECT 1 + count(*) FROM fact_source f JOIN candidacy_intent ci ON ci.id = f.target_id WHERE f.target_table = 'candidacy_intent' AND ci.election_id = 'E2027K') || '|' ||
  (SELECT bool_and(note LIKE '%会議録は未公開%')::text FROM candidacy_intent WHERE election_id = 'E2027K')
UNION ALL SELECT 'B41：区議選の表明 2（青木 かの 立候補しない・奥村 あきこ 立候補する）・おぐり 智恵子は表明の行が無く「見つかっていない」', 'P0006:立候補しない,P0011:立候補する|見つかっていない',
  (SELECT string_agg(person_id || ':' || intent, ',' ORDER BY person_id) FROM candidacy_intent WHERE election_id = 'E2027') || '|' ||
  (SELECT result FROM election_check WHERE person_id = 'P0008' AND topic = '立候補の表明')
UNION ALL SELECT 'B41：現職 27 人の全員に、表明と政策を探した結果がある・現職でない予定者 9 人の政策を探した結果がある', '27|27|9|党の公認を本人も報告:1,確認していない:1,表明あり:2,見つかっていない:23',
  (SELECT count(*) FILTER (WHERE c.topic = '立候補の表明' AND o.is_incumbent) || '|' || count(*) FILTER (WHERE c.topic = '公開している政策' AND o.is_incumbent) || '|' ||
          count(*) FILTER (WHERE c.topic = '公開している政策' AND NOT o.is_incumbent) FROM election_check c JOIN v_person_overview o ON o.person_id = c.person_id) || '|' ||
  (SELECT string_agg(result || ':' || n, ',' ORDER BY result) FROM (SELECT result, count(*) n FROM election_check WHERE topic = '立候補の表明' GROUP BY 1) x)
UNION ALL SELECT 'B41：探した結果と行が合う（表明あり↔表明の行・公開あり↔政策の行）', '0|0',
  (SELECT count(*) FROM election_check c WHERE c.topic = '立候補の表明' AND (c.result = '表明あり') <> EXISTS (SELECT 1 FROM candidacy_intent i WHERE i.person_id = c.person_id AND i.election_id = c.election_id)) || '|' ||
  (SELECT count(*) FROM election_check c WHERE c.topic = '公開している政策' AND (c.result = '公開あり') <> EXISTS (SELECT 1 FROM published_policy p WHERE p.person_id = c.person_id))
UNION ALL SELECT 'B41：いま公開している政策（現職の人・行|現職でない予定者の人・行）・人ごとの行', '7|26|4|12|P0001:5,P0002:3,P0003:3,P0005:4,P0008:2,P0011:2,P0016:7,P0034:3,P0101:3,P0104:3,P0107:3',
  (SELECT count(DISTINCT p.person_id) FILTER (WHERE o.is_incumbent) || '|' || count(*) FILTER (WHERE o.is_incumbent) || '|' || count(DISTINCT p.person_id) FILTER (WHERE NOT o.is_incumbent) || '|' ||
          count(*) FILTER (WHERE NOT o.is_incumbent) FROM published_policy p JOIN v_person_overview o ON o.person_id = p.person_id) || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) n FROM published_policy GROUP BY 1) x)
UNION ALL SELECT 'B41：政策の文は言い直しで短い（80 字以内・かぎかっこなし）・分野とテーマは pledge_tag にある語・人ごとに時期の区分は 1 とおり・元の行の番号が残っていない', '0|0|0|0',
  (SELECT count(*) FROM published_policy WHERE char_length(text) > 80 OR text ~ '[「」]') || '|' ||
  (SELECT count(*) FROM published_policy p, regexp_split_to_table(COALESCE(p.field, '') || ';' || COALESCE(p.theme, ''), ';') w WHERE w <> '' AND NOT EXISTS (SELECT 1 FROM pledge_tag t WHERE t.name = w)) || '|' ||
  (SELECT count(*) FROM (SELECT person_id FROM published_policy GROUP BY 1 HAVING count(DISTINCT time_kind) > 1) x) || '|' || (SELECT count(*) FROM published_policy WHERE note LIKE '%元の行%')
UNION ALL SELECT 'B41：現職でない予定者 9 人：全員が発表と人の行につながる・経歴 54（白井・堀内は 0）・Web・SNS 21・公報の公約 24（小島 7・渡部 17）', '9|54|P0103,P0106|21|P0033:17,P0034:7',
  (SELECT count(*) FROM announced_candidate c JOIN v_person_overview o ON o.person_id = c.person_id WHERE NOT o.is_incumbent) || '|' ||
  (SELECT count(*) FROM career WHERE person_id IN ('P0033', 'P0034') OR person_id >= 'P0101') || '|' ||
  (SELECT string_agg(c.person_id, ',' ORDER BY c.person_id) FROM announced_candidate c JOIN v_person_overview o ON o.person_id = c.person_id WHERE NOT o.is_incumbent AND NOT EXISTS (SELECT 1 FROM career k WHERE k.person_id = c.person_id)) || '|' ||
  (SELECT count(*) FROM media_account WHERE person_id IN ('P0033', 'P0034') OR person_id >= 'P0101') || '|' ||
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT ca.person_id, count(*) n FROM pledge_item i JOIN candidacy ca ON ca.id = i.candidacy_id WHERE ca.person_id IN ('P0033', 'P0034') GROUP BY 1) x)
UNION ALL SELECT 'B41：発表の年齢と生年月日が合う（発表の時点が分かる人。年齢の幅に入らない人の数）', '0',
  (SELECT count(*) FROM announced_candidate c JOIN person p ON p.id = c.person_id WHERE c.age IS NOT NULL AND p.birth_earliest IS NOT NULL
     AND c.age NOT BETWEEN extract(year FROM age(DATE '2026-06-08', p.birth_latest)) AND extract(year FROM age(DATE '2026-12-28', p.birth_earliest)))::text
UNION ALL SELECT 'B41：載せない人（藤枝・佐藤）と、おぐり 智恵子の後継の推薦が、人・出典・表明・探した結果に無い', '0|0',
  (SELECT count(*) FROM person WHERE display_name ~ '藤枝|佐藤 ひろき') || '|' ||
  (SELECT count(*) FROM (SELECT title || COALESCE(note, '') || url AS t FROM source UNION ALL SELECT searched || COALESCE(note, '') FROM election_check UNION ALL SELECT summary || COALESCE(note, '') FROM candidacy_intent) x
    WHERE t ~ '藤枝|fujieda|後継者として')
UNION ALL SELECT 'B41：訂正の記録 9（人を指す 3・全体 6。どれも運営・12/28 と 12/29 B49 の 1・12/30 B50 の 1）', '11|person:4|運営|2026-12-28,2026-12-29,2026-12-30,2026-12-31',
  (SELECT count(*) || '|person:' || count(*) FILTER (WHERE target_table = 'person') || '|' || string_agg(DISTINCT requested_by, ',') || '|' || string_agg(DISTINCT ((corrected_at AT TIME ZONE 'Asia/Tokyo')::date)::text, ',') FROM correction)
UNION ALL SELECT 'B41：足した公開の文に、作業の言葉（仮の番号・保存物・読んだ資料・案（未適用））が無い', '0',
  (SELECT count(*) FROM (SELECT note AS t FROM source UNION ALL SELECT note FROM fact_source UNION ALL SELECT note FROM career UNION ALL SELECT note FROM person UNION ALL SELECT note FROM pledge_indicator
     UNION ALL SELECT note FROM pledge_followup UNION ALL SELECT searched || COALESCE(note, '') FROM election_check UNION ALL SELECT time_basis || COALESCE(note, '') FROM published_policy
     UNION ALL SELECT note FROM media_account UNION ALL SELECT searched FROM party_announcement) x WHERE t ~ 'TMP|保存物|読んだ資料|未適用')::text;

-- =====================================================================
-- 2-67. B42（12/28：今の議員 27 人の公約のその後〈pledge_review・pledge_review_person・pledge_followup〉。
--   data/staging/SEIBI_20261228/KOYAKU・data/staging/B42・fixes_B42_20261228.csv・MERGE_REPORT §86）の確かめ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B42：つないだ記録の数（議員 425＝議会の記録 414・本人の発信 11。発言を指す 409・議決を指す 5・議会の外の活動 11）・前からの PF0001〜PF0025 は無い', '425|414|11|409|5|11|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE f.kind = '議会の記録') || '|' || count(*) FILTER (WHERE f.kind = '本人の発信') || '|' || count(f.speech_id) || '|' || count(f.decision_id) || '|' ||
          count(*) FILTER (WHERE f.note ~ '^議会の外の活動 AC[0-9]{6}') FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id !~ 'K-') || '|' ||
  (SELECT count(*) FROM pledge_followup WHERE id <= 'PF0025')
UNION ALL SELECT 'B42：項目の状態の行＝今の議員 27 人の 2023年の区議選の公約の項目の全部（過不足 0）・状態ごとの数・選挙公報の行と項目（公報では 1 項目の 3 行を 1 と数える）', '261|0|0|見つかった:192,見つからない:63,当てはめない:6|199|197',
  (SELECT count(*) FROM pledge_review) || '|' ||
  (SELECT count(*) FROM pledge_item i JOIN candidacy c ON c.id = i.candidacy_id JOIN v_person_overview o ON o.person_id = c.person_id WHERE o.is_incumbent AND c.election_id = 'E2023' AND i.kind = '公約'
     AND NOT EXISTS (SELECT 1 FROM pledge_review r WHERE r.pledge_item_id = i.id)) || '|' ||
  (SELECT count(*) FROM pledge_review r JOIN pledge_item i ON i.id = r.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id JOIN v_person_overview o ON o.person_id = c.person_id
     WHERE NOT o.is_incumbent OR c.election_id <> 'E2023' OR i.kind <> '公約') || '|' ||
  (SELECT string_agg(status || ':' || n, ',' ORDER BY n DESC) FROM (SELECT status, count(*) n FROM pledge_review GROUP BY 1) x) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE same_item_as IS NULL) FROM pledge_review WHERE document = '選挙公報')
UNION ALL SELECT 'B42：状態と記録が合う（見つかった なのに 0 件・ほかの状態なのに 1 件以上・状態の行の無い項目〈2019年の公約・前文〉につないだ記録）', '0|0|0',
  (SELECT count(*) FROM pledge_review r WHERE status = '見つかった' AND NOT EXISTS (SELECT 1 FROM pledge_followup f WHERE f.pledge_item_id = r.pledge_item_id)) || '|' ||
  (SELECT count(*) FROM pledge_review r WHERE status <> '見つかった' AND EXISTS (SELECT 1 FROM pledge_followup f WHERE f.pledge_item_id = r.pledge_item_id)) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id !~ 'K-' AND NOT EXISTS (SELECT 1 FROM pledge_review r WHERE r.pledge_item_id = f.pledge_item_id))
UNION ALL SELECT 'B42：つないだ発言・議決・活動が、公約の本人のもの（発言の人と日・議決の日と賛否・今の版で数える活動と日の前後）で、今の任期より前のものが無い', '0|0|0|0',
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id JOIN speech s ON s.id = f.speech_id JOIN meeting m ON m.id = s.meeting_id
     WHERE i.candidacy_id !~ 'K-' AND (s.person_id <> c.person_id OR m.held_on <> f.on_earliest OR s.kind = '議事進行')) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id JOIN decision d ON d.id = f.decision_id
     JOIN v_person_vote v ON v.decision_id = d.id AND v.person_id = c.person_id WHERE i.candidacy_id !~ 'K-' AND (d.decided_earliest <> f.on_earliest OR position(v.choice IN f.what) = 0 OR d.is_unanimous)) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id WHERE i.candidacy_id !~ 'K-' AND f.note ~ 'AC[0-9]{6}'
     AND NOT EXISTS (SELECT 1 FROM activity_judgment j WHERE j.activity_id = substring(f.note FROM 'AC[0-9]{6}') AND j.person_id = c.person_id AND j.rubric_version_id = 'RV0010' AND j.verdict = '数える')) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_item i ON i.id = f.pledge_item_id WHERE i.candidacy_id !~ 'K-' AND (f.on_earliest IS NULL OR f.on_earliest < DATE '2023-05-01'))
UNION ALL SELECT 'B42：1 項目に 5 件まで（一般質問・代表質問 2、委員会 2、賛否・活動 1）', '5|0',
  (SELECT max(n) FROM (SELECT count(*) n FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id GROUP BY f.pledge_item_id) x) || '|' ||
  (SELECT count(*) FROM (SELECT count(*) FILTER (WHERE s.kind IN ('一般質問', '代表質問')) a, count(*) FILTER (WHERE s.kind NOT IN ('一般質問', '代表質問')) b, count(*) FILTER (WHERE s.id IS NULL) c
     FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id LEFT JOIN speech s ON s.id = f.speech_id GROUP BY f.pledge_item_id) x WHERE a > 2 OR b > 2 OR c > 1)
UNION ALL SELECT 'B42：公開の文に使わない語が無い（「」の中は除く）・100 字まで・会議録の無い 16 行には何によるかの注がある・賛否の 5 行には値の性質の注がある', '0|0|16|5',
  (SELECT count(*) FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id
     WHERE regexp_replace(f.what, '「[^」]*」', '', 'g') ~ '達成|実現した|守った|果たした|公約どおり|評価|積極的に|熱心に|だけ|しか') || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id WHERE char_length(f.what) > 100) || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id
     WHERE f.speech_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM speech_remark k WHERE k.speech_id = f.speech_id) AND f.note ~ '^会議録(・要旨)?は未公開') || '|' ||
  (SELECT count(*) FROM pledge_followup f JOIN pledge_review r ON r.pledge_item_id = f.pledge_item_id WHERE f.decision_id IS NOT NULL AND f.note ~ '^賛否は(会派の賛否からの導出値|本人の申告)')
UNION ALL SELECT 'B42：調べた人の行＝今の議員 27 人・項目の無い人は P0019 だけ・委員長か議長の注のある人・注に項目や記録の数が無い', '27|0|P0019|12|0',
  (SELECT count(*) FROM pledge_review_person) || '|' ||
  (SELECT count(*) FROM pledge_review_person r JOIN v_person_overview o ON o.person_id = r.person_id WHERE NOT o.is_incumbent) || '|' ||
  (SELECT string_agg(p.person_id, ',') FROM pledge_review_person p WHERE NOT EXISTS (SELECT 1 FROM pledge_review r JOIN pledge_item i ON i.id = r.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id WHERE c.person_id = p.person_id)) || '|' ||
  (SELECT count(*) FROM pledge_review_person WHERE public_note ~ '進行役') || '|' || (SELECT count(*) FROM pledge_review_person WHERE public_note ~ '[0-9]+(項目|件)')
UNION ALL SELECT 'B42：探した語に記号の書き方（正規表現）が残っていない・見つからない項目は、範囲と期間と 3 つ以上の語がある（語の数は同じ事柄の言い方）・公開の文は 3 とおり', '0|0|3',
  (SELECT count(*) FROM pledge_review WHERE keywords ~ '[|.{}()\[\]\\?*+^$]') || '|' ||
  (SELECT count(*) FROM pledge_review WHERE status = '見つからない' AND (scope IS NULL OR searched_from <> DATE '2023-05-01' OR searched_to_plenary IS NULL OR searched_to_committee IS NULL OR
     cardinality(regexp_split_to_array(keywords, '[、・]')) < 3)) || '|' || (SELECT count(DISTINCT status_text) FROM pledge_review)
UNION ALL SELECT 'B42：高橋 元気（P0001）：選挙公報の行 14・公報の 1 項目にまとめる 2・ほかの文書 62', '14|PI000062>PI000061,PI000063>PI000061|62',
  (SELECT count(*) FILTER (WHERE r.document = '選挙公報') || '|' || string_agg(r.pledge_item_id || '>' || r.same_item_as, ',' ORDER BY r.pledge_item_id) || '|' || count(*) FILTER (WHERE r.document = 'ほかの文書')
     FROM pledge_review r JOIN pledge_item i ON i.id = r.pledge_item_id JOIN candidacy c ON c.id = i.candidacy_id WHERE c.person_id = 'P0001')
UNION ALL SELECT 'B42：選挙公報 の項目には選挙公報の出典がある・ほかの文書 の項目には無い', '0|0',
  (SELECT count(*) FROM pledge_review r WHERE document = '選挙公報' AND NOT EXISTS (SELECT 1 FROM pledge_source p JOIN source s ON s.id = p.source_id WHERE p.pledge_item_id = r.pledge_item_id AND s.title LIKE '%選挙公報%')) || '|' ||
  (SELECT count(*) FROM pledge_review r WHERE document = 'ほかの文書' AND EXISTS (SELECT 1 FROM pledge_source p JOIN source s ON s.id = p.source_id WHERE p.pledge_item_id = r.pledge_item_id AND s.title LIKE '%選挙公報%'));

-- =====================================================================
-- 2-68. B43（①X の 12/28 12:17 の取得：24 人の新しいポスト、定期の回〈P0026 は届かなかったので行が無い〉、②選挙の日程：立候補予定者説明会〈election_event〉と投票日の出典。
--   data/staging/B43・fixes_B43_20261228.csv・MERGE_REPORT §87）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008168（数える）・報告 AR011969・出典 S013627〜S013651（範囲 23・投稿 1・区選管のお知らせ 1）・取得範囲 MC0438〜MC0460
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B43：新しい活動 1（AC008168。5 か所ほどの街頭の区政報告）の人・日・種類・第8版の判定・ほかの版の判定は無い・同じ日に同じ人の同じ種類の活動はほかに無い',
  'AC008168:P0003:2026-12-27:街頭活動:数える|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id = 'AC008168') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id = 'AC008168') || '|' ||
  (SELECT count(*) FROM activity n JOIN activity_participant np ON np.activity_id = n.id JOIN activity_participant op ON op.person_id = np.person_id
     JOIN activity o ON o.id = op.activity_id AND o.kind = n.kind AND o.start_earliest = n.start_earliest
    WHERE n.id = 'AC008168' AND o.id < 'AC008168')
UNION ALL SELECT 'B43：X の投稿の報告 1（AR011969）は、出典が X の投稿（2026-12-28 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-27 15:18〜12-28 12:54）の X の投稿の報告はほかに無い',
  'P0003:1|0|1',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-28' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-27 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-28 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id = 'AR011969' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0438' AND 'MC0460')
      AND posted_at >= TIMESTAMPTZ '2026-12-27 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-28 12:55+09')
UNION ALL SELECT 'B43：取得範囲 MC0438〜MC0460 は 23 アカウントに 1 行ずつ（取り切った・2026-12-27〜2026-12-28）・どれも 12-27 15:17（前の回の終わり）から始まる・終わりは 12:17 が 18 と取り直しの 12:54 が 5・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|23|18|5|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-27' AND to_date = DATE '2026-12-28' AND collected_on = DATE '2026-12-28') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-27 15:17〜%') || '|' || count(*) FILTER (WHERE note LIKE '%〜2026-12-28 12:17 の投稿%') || '|' || count(*) FILTER (WHERE note LIKE '%〜2026-12-28 12:54 の投稿%')
     FROM media_collection WHERE id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X の(プロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）|投稿（[0-9-]{10} [0-9:]{5}）)$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013627' AND 'S013650') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B43：この回に届かなかった P0026（MA0136）には、この回の取得範囲の行が無い（12-27 15:17 までと書いたまま）', '0|2026-12-27',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0136' AND id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT max(to_date) FROM media_collection WHERE media_account_id = 'MA0136' AND id <= 'MC0460')
UNION ALL SELECT 'B43：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 26・地域情報の自動の要約 1・リポスト 1 は 28',
  '21|21|21|22|23|28|MA0002:8,MA0031:1,MA0055:1,MA0067:1,MA0083:3,MA0106:8,MA0119:1,MA0129:5',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0438' AND 'MC0460') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0438' AND 'MC0460')
UNION ALL SELECT 'B43：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z.]+|https?://|www\.|(^|[^0-9])0[0-9]{1,4}[-‐－(（][0-9]{1,4}[-‐－)）][0-9]{3,4}([^0-9]|$)')
     FROM (SELECT x FROM activity a, LATERAL (VALUES (title), (place), (note), (start_text), (end_text)) v(x) WHERE id = 'AC008168'
           UNION ALL SELECT x FROM activity_report, LATERAL (VALUES (summary), (note)) v(x) WHERE id = 'AR011969') t WHERE x IS NOT NULL)
UNION ALL SELECT 'B43：立候補予定者説明会は、2027年の区議選・区長選に 1 行ずつ・日時と会場・告示の前・出典は区の公式サイトの選挙管理委員会のお知らせ（議員の投稿ではない）・連絡先と URL は書かない',
  'E2027:2027-02-01:13:30:中央区役所8階大会議室,E2027K:2027-02-01:13:30:中央区役所8階大会議室|2|2|0',
  (SELECT string_agg(election_id || ':' || held_on || ':' || start_time || ':' || place, ',' ORDER BY election_id) FROM election_event WHERE kind = '立候補予定者説明会') || '|' ||
  (SELECT count(*) FILTER (WHERE v.held_on < e.notice_date) || '|' || count(*) FILTER (WHERE s.url LIKE 'https://www.city.chuo.lg.jp/a0053/kusei/senkyo/%' AND s.author_type = '公的機関' AND s.publisher = '中央区選挙管理委員会') || '|' ||
          count(*) FILTER (WHERE v.detail ~ 'https?://|@|0[0-9]{1,4}[-‐－(（]') FROM election_event v JOIN election e ON e.id = v.election_id JOIN source s ON s.id = v.source_id)
UNION ALL SELECT 'B43：2027年の 2 つの選挙の告示日・投票日は前と同じで、投票日には区選管のお知らせの出典も付く・同じ日の選挙が 推定 と書いた注は残っていない', '2027-04-18:2027-04-25,2027-04-18:2027-04-25|2|0',
  (SELECT string_agg(notice_date || ':' || vote_date, ',' ORDER BY id) FROM election WHERE id IN ('E2027', 'E2027K')) || '|' ||
  (SELECT count(*) FROM fact_source f JOIN source s ON s.id = f.source_id WHERE f.target_table = 'election' AND f.target_id IN ('E2027', 'E2027K') AND f.target_column = 'vote_date' AND s.publisher = '中央区選挙管理委員会') || '|' ||
  (SELECT count(*) FROM election WHERE id IN ('E2027', 'E2027K') AND (concurrent_elections LIKE '%推定%' OR note LIKE '%投票日は統一地方選挙の期日による%'));
-- =====================================================================
-- 2-69. B44（①X の 12/28 15:17 の取得：24 人の新しいポスト、定期の回〈前の回に届かなかった人も届いた〉、②2027年の 2 つの選挙の告示日・投票日の出典を、選挙管理委員会の日程のページに。
--   data/staging/B44・fixes_B44_20261228.csv・MERGE_REPORT §88）の確かめ
--   新しい活動は無い（意見・案内・紹介・あいさつ・身の回りの話だけ）。出典 S013652〜S013676（範囲 24・日程のページ 1）・取得範囲 MC0461〜MC0484・fact_source SL004477〜SL004479。数えた数は B43 と同じ
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B44：この回の間（12-28 12:18〜15:53）の X の投稿の報告は無い', '0',
  (SELECT count(*)::text FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0461' AND 'MC0484')
      AND posted_at >= TIMESTAMPTZ '2026-12-28 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-28 15:54+09')
UNION ALL SELECT 'B44：取得範囲 MC0461〜MC0484 は 24 アカウントに 1 行ずつ（取り切った）・前の回の終わりの日時から始まる（12:17 が 18・取り直しだった 12:54 が 5・前の回に届かなかった MA0136 は 12-27 15:17）・終わりは 15:17 が 22 と 15:53 が 2・出典 24 はどれも範囲の出典・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '24|24|24|24|18|5|MA0136|22|2|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND to_date = DATE '2026-12-28' AND collected_on = DATE '2026-12-28') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0461' AND 'MC0484') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0461' AND 'MC0484') || '|' ||
  (SELECT count(*) FILTER (WHERE from_date = DATE '2026-12-28' AND note LIKE '2026-12-28 12:17〜%') || '|' || count(*) FILTER (WHERE from_date = DATE '2026-12-28' AND note LIKE '2026-12-28 12:54〜%') || '|' ||
          string_agg(media_account_id, ',') FILTER (WHERE from_date = DATE '2026-12-27' AND note LIKE '2026-12-27 15:17〜%') || '|' ||
          count(*) FILTER (WHERE note LIKE '%〜2026-12-28 15:17 の投稿%') || '|' || count(*) FILTER (WHERE note LIKE '%〜2026-12-28 15:53 の投稿%')
     FROM media_collection WHERE id BETWEEN 'MC0461' AND 'MC0484') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X' AND retrieved_on = DATE '2026-12-28') || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id BETWEEN 'S013652' AND 'S013675') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B44：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 13・リポスト 6 は 19（3 つのファイルに重なった MA0106 は 3＋3 だけ）',
  '21|21|21|23|24|19|MA0027:1,MA0043:3,MA0099:4,MA0106:6,MA0129:5',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0461' AND 'MC0484') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0461' AND 'MC0484') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0461' AND 'MC0484')
UNION ALL SELECT 'B44：活動・報告・判定の最後の番号（B44 は 1 行も足していない。12/29 B45 で 81・B46 で 3・12/30 B50 で 5 ずつ・B51 で報告 1・12/31 B52 で活動と判定 6・報告 8、B53 で活動と判定 16・報告 17、B54 で活動と判定 605・報告 463、1/1 B55 で活動と判定・報告 7 ずつ、B56 で活動と判定 11・報告 12、1/2 B57 で活動と判定 4・報告 7、B58 で活動と判定・報告 1 ずつを足した）', 'AC008907|AR012574|AJ060739',
  (SELECT max(id) FROM activity) || '|' || (SELECT max(id) FROM activity_report) || '|' || (SELECT max(id) FROM activity_judgment)
UNION ALL SELECT 'B44：2027年の 2 つの選挙の告示日 4/18・投票日 4/25 の出典は、選挙管理委員会の日程のページ（選挙の行と、告示日の根拠の両方）・総務省の通知は補足に残す・見込み と書いた注は無い',
  'E2027:2027-04-18:2027-04-25:S013676,E2027K:2027-04-18:2027-04-25:S013676|https://www.city.chuo.lg.jp/a0053/kusei/senkyo/202704_kugikutyou/nittei.html:中央区選挙管理委員会:公的機関|2|2|0|0',
  (SELECT string_agg(id || ':' || notice_date || ':' || vote_date || ':' || source_id, ',' ORDER BY id) FROM election WHERE status = '予定') || '|' ||
  (SELECT url || ':' || publisher || ':' || author_type FROM source WHERE id = 'S013676') || '|' ||
  (SELECT count(*) FROM fact_source WHERE target_table = 'election' AND target_id IN ('E2027', 'E2027K') AND target_column = 'notice_date' AND source_id = 'S013676' AND role = '根拠') || '|' ||
  (SELECT count(*) FROM fact_source WHERE target_table = 'election' AND target_id IN ('E2027', 'E2027K') AND target_column IS NULL AND source_id = 'S000413' AND role = '補足') || '|' ||
  (SELECT count(*) FROM fact_source WHERE target_table = 'election' AND target_id IN ('E2027', 'E2027K') AND target_column = 'notice_date' AND source_id <> 'S013676') || '|' ||
  (SELECT count(*) FROM election WHERE status = '予定' AND note ~ '見込み|推定');
-- =====================================================================
-- 2-70. B45（①しらす 夏〈P0018〉の前任期の活動 81、②立候補予定者で前任期に議員だった 渡部 博年〈P0033〉の議会の記録、③同じ人の政務活動費 3 年度分。
--   data/staging/SEIBI_20261229・B45・fixes_B45_20261229.csv・MERGE_REPORT §89）の確かめ
--   活動 AC008169〜AC008249・出典 S013677〜S013718・発言 SP003693〜SP003774・政務活動費 EX0127〜EX0129
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B45：今の議員でないのに区議会議員の任期の行がある人は P0033 だけ・2019年5月より後に当選して議員だった現職でない立候補予定者も P0033 だけ（ほかにいれば同じ形にする）', 'P0033|P0033',
  (SELECT string_agg(DISTINCT t.person_id, ',') FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id JOIN v_person_overview o ON o.person_id = t.person_id
    WHERE e.office = '区議会議員' AND NOT o.is_incumbent) || '|' ||
  (SELECT string_agg(DISTINCT a.person_id, ',') FROM announced_candidate a JOIN v_person_overview o ON o.person_id = a.person_id JOIN candidacy c ON c.person_id = a.person_id
    WHERE a.status = '予定' AND a.election_kind = '区議選' AND NOT o.is_incumbent AND c.election_id IN ('E2019', 'E2023') AND c.result = '当選')
UNION ALL SELECT 'B45：P0033 の記録（任期・会派・役職・委員会・出席の日と回・欠席・一般質問・質疑・意見・件名・原文・賛否〈賛成・会派は不確定〉・政務活動費）', '1|2|2|12|89|129|0|8|70|4|33|605|379|15|3',
  (SELECT (SELECT count(*) FROM term WHERE person_id = 'P0033') || '|' || (SELECT count(*) FROM affiliation a JOIN org o ON o.id = a.org_id WHERE a.person_id = 'P0033' AND o.kind = '会派') || '|' ||
          (SELECT count(*) FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id WHERE a.person_id = 'P0033') || '|' || (SELECT count(*) FROM committee_member WHERE person_id = 'P0033')) || '|' ||
  (SELECT count(DISTINCT m.held_on) FILTER (WHERE m.body_kind = '本会議') || '|' || count(*) FILTER (WHERE m.body_kind <> '本会議') || '|' || count(*) FILTER (WHERE a.status <> '出席')
     FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE a.person_id = 'P0033') || '|' ||
  (SELECT count(*) FILTER (WHERE kind = '一般質問') || '|' || count(*) FILTER (WHERE kind = '質疑') || '|' || count(*) FILTER (WHERE kind = '意見') FROM speech WHERE person_id = 'P0033') || '|' ||
  (SELECT count(*) FROM speech_topic t JOIN speech s ON s.id = t.speech_id WHERE s.person_id = 'P0033') || '|' || (SELECT count(*) FROM speech_remark r JOIN speech s ON s.id = r.speech_id WHERE s.person_id = 'P0033') || '|' ||
  (SELECT count(*) FILTER (WHERE display_text = '賛成') || '|' || count(*) FILTER (WHERE display_text = '賛成（会派は不確定）') FROM v_person_vote WHERE person_id = 'P0033') || '|' ||
  (SELECT count(*) FROM expense_report WHERE person_id = 'P0033')
UNION ALL SELECT 'B45：P0033 の記録に、続いている物・今の任期（2023-05-01 から）の物は無い（任期・所属・役職・委員会・出欠・発言・賛否）', '0|0|0|0|0|0|0',
  (SELECT count(*) FROM term WHERE person_id = 'P0033' AND (is_ongoing OR end_latest > DATE '2023-05-01')) || '|' ||
  (SELECT count(*) FROM affiliation WHERE person_id = 'P0033' AND (is_ongoing IS NOT FALSE OR end_latest > DATE '2023-05-01') AND org_id IN (SELECT id FROM org WHERE kind = '会派')) || '|' ||
  (SELECT count(*) FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id WHERE a.person_id = 'P0033' AND (r.is_ongoing OR r.end_latest > DATE '2023-05-01')) || '|' ||
  (SELECT count(*) FROM committee_member WHERE person_id = 'P0033' AND (is_ongoing OR end_latest > DATE '2023-05-01')) || '|' ||
  (SELECT count(*) FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id WHERE a.person_id = 'P0033' AND m.held_on >= DATE '2023-05-01') || '|' ||
  (SELECT count(*) FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.person_id = 'P0033' AND m.held_on >= DATE '2023-05-01') || '|' ||
  (SELECT count(*) FROM v_person_vote v JOIN decision d ON d.id = v.decision_id WHERE v.person_id = 'P0033' AND d.decided_latest >= DATE '2023-05-01')
UNION ALL SELECT 'B45：今の議員 27 人の賛否・出席・欠席・質問と質疑・委員会・政務活動費の行は前の版と同じ（渡部 博年の分だけ増えた）', '18351|10162|155|3691|126',
  (SELECT count(*) FROM v_person_vote v JOIN v_person_overview o ON o.person_id = v.person_id WHERE o.is_incumbent AND v.display_text LIKE '賛成%') || '|' ||
  (SELECT count(*) FILTER (WHERE a.status = '出席') || '|' || count(*) FILTER (WHERE a.status = '欠席') FROM meeting_attendance a JOIN v_person_overview o ON o.person_id = a.person_id WHERE o.is_incumbent) || '|' ||
  (SELECT count(*) FROM speech s JOIN v_person_overview o ON o.person_id = s.person_id WHERE o.is_incumbent) || '|' ||
  (SELECT count(*) FROM expense_report WHERE person_id IS DISTINCT FROM 'P0033')
UNION ALL SELECT 'B45：P0033 の政務活動費（総括表の値。年度:支出:残額:返還額）・費目の和は支出と同じ・交付額−支出＝残額・総括表の名前の注', '2021:1769246:-209246:0,2022:1813061:-253061:0,2023:115216:14784:14784|3|3|3',
  (SELECT string_agg(r.fiscal_year || ':' || r.spent_total || ':' || r.remaining || ':' || r.returned, ',' ORDER BY r.fiscal_year) || '|' ||
          count(*) FILTER (WHERE r.spent_total = (SELECT sum(i.amount) FROM expense_item i WHERE i.report_id = r.id)) || '|' || count(*) FILTER (WHERE r.granted - r.spent_total = r.remaining) || '|' ||
          count(*) FILTER (WHERE r.note = '総括表の名前は「渡部博年」') FROM expense_report r WHERE r.person_id = 'P0033')
UNION ALL SELECT 'B45：P0018 の活動（判定ごと。前任期 2019-05〜2023-04 の数える〈新しい 64 と、前からの区政報告の発行 5〉・保留・参考（公務）｜今の任期）・活動の行は 81（どれも P0018・本人のサイトの記事 42 が出典）', '69|15|2|42|1|10|81|81|42',
  (SELECT count(*) FILTER (WHERE p AND verdict = '数える') || '|' || count(*) FILTER (WHERE p AND verdict = '保留') || '|' || count(*) FILTER (WHERE p AND verdict = '参考（公務）') || '|' ||
          count(*) FILTER (WHERE NOT p AND verdict = '数える') || '|' || count(*) FILTER (WHERE NOT p AND verdict = '保留') || '|' || count(*) FILTER (WHERE NOT p AND verdict = '参考（公務）')
     FROM (SELECT j.verdict, a.end_latest < DATE '2023-05-01' AS p FROM activity_judgment j JOIN activity a ON a.id = j.activity_id WHERE j.person_id = 'P0018' AND j.rubric_version_id = 'RV0010') x) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM activity_participant p WHERE p.activity_id = a.id AND p.person_id = 'P0018') AND s.url LIKE 'https://shirasu-natsu.net/reports/%') || '|' || count(DISTINCT a.source_id)
     FROM activity a JOIN source s ON s.id = a.source_id WHERE a.id BETWEEN 'AC008169' AND 'AC008249')
UNION ALL SELECT 'B45：P0018 の数えた活動の年ごとの数（1 月の行事が前の年に入らない）・足した活動に年をまたぐ幅は無い', '2019:14,2020:14,2021:10,2022:21,2023:21,2024:13,2025:12,2026:6|0',
  (SELECT string_agg(year || ':' || n, ',' ORDER BY year) FROM (SELECT year, sum(n) n FROM v_activity_count WHERE person_id = 'P0018' AND rubric_version_id = 'RV0010' AND verdict = '数える' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity WHERE id BETWEEN 'AC008169' AND 'AC008249' AND extract(year FROM start_earliest) <> extract(year FROM end_latest))
UNION ALL SELECT 'B45：統合作業の決め：社会運動の集会・行進 3 は保留・新区長の初登庁のあいさつ会は数える・石巻市の視察は参考（公務）で推定と分かる理由', '保留:3|数える|参考（公務）:true',
  (SELECT string_agg(DISTINCT j.verdict, ',') || ':' || count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id WHERE a.id BETWEEN 'AC008169' AND 'AC008249' AND a.title ~ '^(日の丸フェスティバルのパレード|憲法改正を考える集い)') || '|' ||
  (SELECT j.verdict FROM activity a JOIN activity_judgment j ON j.activity_id = a.id WHERE a.title = '新区長の初登庁のあいさつ会 2019') || '|' ||
  (SELECT j.verdict || ':' || (j.reason LIKE '%推定しています%')::text FROM activity a JOIN activity_judgment j ON j.activity_id = a.id WHERE a.id BETWEEN 'AC008169' AND 'AC008249' AND a.title LIKE '%石巻市%')
UNION ALL SELECT 'B45：足した行の公開の欄に、仮の ID・内部の言葉・手元のパスは無い（活動・報告・判定・任期・所属・委員会・発言・出欠・態度・根拠・出典）', '0',
  (SELECT count(*)::text FROM (SELECT note AS t FROM activity WHERE id >= 'AC008169' UNION ALL SELECT start_text FROM activity WHERE id >= 'AC008169' UNION ALL SELECT summary || coalesce(note, '') FROM activity_report WHERE id > 'AR011969'
      UNION ALL SELECT reason FROM activity_judgment WHERE id > 'AJ060000' UNION ALL SELECT note FROM term WHERE person_id = 'P0033' UNION ALL SELECT note FROM affiliation WHERE person_id = 'P0033'
      UNION ALL SELECT note FROM committee_member WHERE person_id = 'P0033' UNION ALL SELECT note FROM speech WHERE person_id = 'P0033' UNION ALL SELECT note FROM meeting_attendance WHERE person_id = 'P0033'
      UNION ALL SELECT note FROM faction_stance UNION ALL SELECT note FROM fact_source WHERE id > 'SL004479' UNION ALL SELECT question || how_to_resolve FROM open_item WHERE id IN ('OI0005', 'OI0143', 'OI0173')) x
    WHERE t ~ 'TMP|SEIBI|B45|収集D|staging|C:|research/|05 §')
UNION ALL SELECT 'B45：未確認事項 OI0173（P0018 の前任期の活動報告）は解決・OI0005 と OI0143 は渡部 博年の分を直した', '解決:2026-12-29|1|0',
  (SELECT status || ':' || resolved_on FROM open_item WHERE id = 'OI0173') || '|' || (SELECT count(*) FROM open_item WHERE id = 'OI0005' AND status = '未解決' AND question LIKE '%渡部 博年%だけを作った%') || '|' ||
  (SELECT count(*) FROM open_item WHERE id = 'OI0143' AND question LIKE '%渡部%')
UNION ALL SELECT 'B45：活動・報告・判定・出典・発言の最後の番号（B46 で活動・報告・判定 3 ずつ・出典 27、B47 で出典 23、B48 で出典 86、B50 で活動・報告・判定 5 ずつ・出典 28、B51 で報告 1・出典 25、B52 で活動・判定 6 ずつ・報告 8・出典 29、B53 で活動・判定 16 ずつ・報告 17・出典 33 を足した）', 'AC008907|AR012574|AJ060739|S014515|SP003774',
  (SELECT max(id) FROM activity) || '|' || (SELECT max(id) FROM activity_report) || '|' || (SELECT max(id) FROM activity_judgment) || '|' || (SELECT max(id) FROM source) || '|' || (SELECT max(id) FROM speech);

-- =====================================================================
-- 2-71. B46（X の 12/29 12:17 の取得：24 人の新しいポスト、定期の回。data/staging/B46・fixes_B46_20261229.csv・MERGE_REPORT §90）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008250〜AC008252（数える 2・保留 1）・報告 AR012051〜AR012053・出典 S013719〜S013745（範囲 24・投稿 3）・取得範囲 MC0485〜MC0508
--   P0002・P0009・P0027 は一覧の途中で切れたが、読めた一覧が前の回の一覧の先頭につながり、間に抜けが無いことを確かめた（取り切った にした）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B46：新しい活動 3 の人・日・種類・第8版の判定・ほかの版の判定は無い',
  'AC008250:P0027:2026-12-28:公務の視察・見学:数える,AC008251:P0027:2026-12-28:その他:数える,AC008252:P0030:2025-01-01:その他:保留|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008250' AND 'AC008252') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008250' AND 'AC008252')
UNION ALL SELECT 'B46：X の投稿の報告 3 は、出典が X の投稿（2026-12-29 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間（12-28 15:18〜12-29 13:15）の X の投稿の報告はほかに無い',
  'P0027:2,P0030:1|0|3',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-29' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-28 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-29 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012051' AND 'AR012053' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0485' AND 'MC0508')
      AND posted_at >= TIMESTAMPTZ '2026-12-28 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-29 13:16+09')
UNION ALL SELECT 'B46：取得範囲 MC0485〜MC0508 は 24 アカウントに 1 行ずつ（取り切った・2026-12-28〜2026-12-29）・前の回の終わりの日時から始まる（15:17 が 22・取り直しだった 15:53 が MA0031 と MA0106）・終わりは 12:17 が 20 と取り直しの 13:15 が 4・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '24|24|24|24|22|MA0031,MA0106|20|MA0064,MA0073,MA0091,MA0136|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-28' AND to_date = DATE '2026-12-29' AND collected_on = DATE '2026-12-29') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0485' AND 'MC0508') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0485' AND 'MC0508') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-28 15:17〜%') || '|' || string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE note LIKE '2026-12-28 15:53〜%') || '|' ||
          count(*) FILTER (WHERE note LIKE '%〜2026-12-29 12:17 の投稿%') || '|' || string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE note LIKE '%〜2026-12-29 13:15 の投稿%')
     FROM media_collection WHERE id BETWEEN 'MC0485' AND 'MC0508') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0485' AND 'MC0508')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B46：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 38・地域情報の自動の要約 1・リポスト 17 は 56（ファイルが 2 つ重なった MA0067・MA0106 は 2 と 16 だけ）',
  '21|21|21|23|24|56|MA0002:8,MA0020:2,MA0027:2,MA0055:2,MA0067:2,MA0083:1,MA0091:1,MA0099:14,MA0106:16,MA0119:4,MA0121:1,MA0129:3',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0485' AND 'MC0508') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0485' AND 'MC0508') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0485' AND 'MC0508')
UNION ALL SELECT 'B46：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008250' AND 'AC008252'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008250' AND 'AC008252'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012051' AND 'AR012053') t(x));
-- =====================================================================
-- 2-72. B47（X の 12/29 15:17 の取得：24 人の新しいポスト、定期の回。23 人が届いた。data/staging/B47・fixes_B47_20261229.csv・MERGE_REPORT §91）の確かめ
--   新しい活動は無い（返信・意見・一言だけ）。出典 S013746〜S013768（範囲 23）・取得範囲 MC0509〜MC0531。数えた数は B46 と同じ
--   P0017 は一覧の途中で切れたが、読めた一覧が前の回の一覧の先頭と同じ並びで、間に抜けが無いことを確かめた（取り切った にした）。P0019 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B47：この回の間（12-29 12:18〜15:17）の X の投稿の報告は無い・活動・報告・判定の最後の番号（この回は 1 行も足していない。12/30 B50 で 5 ずつ・B51 で報告 1・12/31 B52 で活動と判定 6・報告 8、B53 で活動と判定 16・報告 17、B54 で活動と判定 605・報告 463、1/1 B55 で活動と判定・報告 7 ずつ、B56 で活動と判定 11・報告 12、1/2 B57 で活動と判定 4・報告 7、B58 で活動と判定・報告 1 ずつを足した）', '0|AC008907|AR012574|AJ060739',
  (SELECT count(*)::text FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0509' AND 'MC0531')
      AND posted_at >= TIMESTAMPTZ '2026-12-29 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-29 15:18+09') || '|' ||
  (SELECT max(id) FROM activity) || '|' || (SELECT max(id) FROM activity_report) || '|' || (SELECT max(id) FROM activity_judgment)
UNION ALL SELECT 'B47：取得範囲 MC0509〜MC0531 は 23 アカウントに 1 行ずつ（取り切った・2026-12-29）・前の回の終わりの日時から始まる（12:17 が 19・取り直しだった 13:15 が 4）・終わりはどれも 15:17・出典 23 はどれも範囲の出典・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|19|MA0064,MA0073,MA0091,MA0136|23|23|23|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-29' AND to_date = DATE '2026-12-29' AND collected_on = DATE '2026-12-29') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-29 12:17〜%') || '|' || string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE note LIKE '2026-12-29 13:15〜%') || '|' ||
          count(*) FILTER (WHERE note LIKE '%〜2026-12-29 15:17 の投稿%')
     FROM media_collection WHERE id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE via = 'API' AND publisher = 'X' AND retrieved_on = DATE '2026-12-29' AND id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0509' AND 'MC0531')) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件$')
     FROM source WHERE id BETWEEN 'S013746' AND 'S013768') || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B47：この回に届かなかった P0019（MA0052）には、この回の取得範囲の行が無い（最後の行は 12-29 12:17 まで）', '0|1',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0052' AND id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT count(*) FROM media_collection WHERE id = (SELECT max(id) FROM media_collection WHERE media_account_id = 'MA0052' AND id <= 'MC0531') AND note LIKE '%〜2026-12-29 12:17 の投稿%')
UNION ALL SELECT 'B47：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿は 3・リポストは 0（読み直しで重なった MA0091・MA0119 の投稿は足していない）',
  '21|21|21|22|23|3|MA0002:2,MA0106:1',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0509' AND 'MC0531') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0509' AND 'MC0531');
-- =====================================================================
-- 2-73. B48（区議会だより 194〜278号。data/staging/B48・fixes_B48_20261229.csv・MERGE_REPORT §92）の確かめ
--   号の一覧 newsletter KD0001〜KD0085（出典 S013769〜S013853）・議決結果（令和8年）S013854・令和8年第四回定例会の議案 B000799〜B000810・
--   会派の役職 R0074〜R0127・所属 AF0133（P0043 の前任期の公明党）・AF0134（P0007 の今任期のかがやき中央）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B48：区議会だよりは 194〜278号の 85 が 1 つずつ・出典はどれも区議会の PDF（URL の番号・題の号と名前・発行日が表と同じ）', '85|194|278|85|85',
  (SELECT count(*) || '|' || min(number) || '|' || max(number) FROM newsletter) || '|' ||
  (SELECT count(*) FROM newsletter n JOIN source s ON s.id = n.source_id
    WHERE s.url ~ ('^https://www\.kugikai\.city\.chuo\.lg\.jp/dayori/files/' || n.number || '_?kugikai\.pdf$') AND s.title = '区議会だより 第' || n.number || '号（' || n.session_label || '）'
      AND s.published_earliest = n.published_on AND s.published_latest = n.published_on) || '|' ||
  (SELECT count(*) FROM source WHERE url LIKE '%/dayori/files/%')
UNION ALL SELECT 'B48：会期 44 はどれも、載っている号がある（2 つの会期を載せた号は 250・254・264・268・273）・号の名前が会期の名前と同じ 38・違うのは合併号と、次の号などに載った臨時会の 6・発行日は会期の終わりより後・2019年5月より前の 46 号は会期につながない',
  '44|250,254,264,268,273|38|令和3年第一回臨時会:250,令和3年第二回臨時会:250,令和3年第三回臨時会:254,令和5年第二回臨時会:264,令和6年第二回臨時会:268,令和7年第二回臨時会:273|44|194-239',
  (SELECT count(newsletter_id)::text FROM session) || '|' ||
  (SELECT string_agg(number::text, ',' ORDER BY number) FROM newsletter n WHERE (SELECT count(*) FROM session s WHERE s.newsletter_id = n.id) = 2) || '|' ||
  (SELECT count(*) FROM session s JOIN newsletter n ON n.id = s.newsletter_id WHERE n.session_label = s.name || '号') || '|' ||
  (SELECT string_agg(s.name || ':' || n.number, ',' ORDER BY s.start_date) FROM session s JOIN newsletter n ON n.id = s.newsletter_id WHERE n.session_label <> s.name || '号') || '|' ||
  (SELECT count(*) FROM session s JOIN newsletter n ON n.id = s.newsletter_id WHERE n.published_on > s.end_date) || '|' ||
  (SELECT min(number) || '-' || max(number) FROM newsletter n WHERE NOT EXISTS (SELECT 1 FROM session s WHERE s.newsletter_id = n.id))
UNION ALL SELECT 'B48：発行日が取得日より後の出典は 第278号（2027-01-01）だけ', '第278号',
  (SELECT string_agg(substring(title FROM '第[0-9]+号'), ',') FROM source WHERE published_earliest > retrieved_on AND url LIKE '%/dayori/%')
UNION ALL SELECT 'B48：令和8年第四回定例会（2026-11-19〜12-02）：議決 12（区長 11・議員 1）・全会一致 7・会派の賛否 5 件×10会派・結果のページは未公開のまま・出典はどれも第278号・議決結果（令和8年）の番号の補足 12・議決の日は 12-02 が 4・11-27〜12-02 が 7・会期中が 1',
  '2026-11-19|2026-12-02|未公開|全部|12|11|7|50|12|12|2026-11-19:1,2026-11-27:7,2026-12-02:4',
  (SELECT start_date || '|' || end_date || '|' || results_status || '|' || decisions_loaded FROM session WHERE id = 'SS0023') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE b.submitter = '区長') || '|' || count(*) FILTER (WHERE d.is_unanimous) || '|' ||
          (SELECT count(*) FROM faction_vote v JOIN decision d2 ON d2.id = v.decision_id JOIN bill b2 ON b2.id = d2.bill_id WHERE b2.session_id = 'SS0023') || '|' ||
          count(*) FILTER (WHERE d.source_id = 'S013853' AND b.source_id = 'S013853') || '|' ||
          count(*) FILTER (WHERE EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'decision' AND f.target_id = d.id AND f.source_id = 'S013854'))
     FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023') || '|' ||
  (SELECT string_agg(e || ':' || n, ',' ORDER BY e) FROM (SELECT d.decided_earliest AS e, count(*) AS n FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023' GROUP BY 1) x)
UNION ALL SELECT 'B48：令和8年第四回定例会で会派の賛否が割れた 5 件と、反対した会派・議決の記録の文も同じ',
  '令和8年度中央区一般会計補正予算:日本共産党|中央区廃棄物の処理及び再利用に関する条例の一部を改正する条例:日本共産党|指定管理者の指定について（区立日本橋公会堂）:日本共産党|指定管理者の指定について（区立敬老館）:日本共産党・改革の会|指定管理者の指定について（区立図書館）:日本共産党|5',
  (SELECT string_agg(t || ':' || o, '|' ORDER BY id) || '|' || count(*) FILTER (WHERE vt LIKE '%　反対　' || o || '）') FROM (
     SELECT d.id, b.title AS t, d.vote_text AS vt, string_agg(v.label_at_time, '・' ORDER BY v.id) AS o
       FROM decision d JOIN bill b ON b.id = d.bill_id JOIN faction_vote v ON v.decision_id = d.id AND v.choice = '反対' WHERE b.session_id = 'SS0023' GROUP BY 1, 2, 3) x)
UNION ALL SELECT 'B48：第四回定例会の会派は、今の会派 10 の全部（どの議員も 1 つの会派から導出できて、不確定・不明が無い）', '10|0|5',
  (SELECT count(DISTINCT v.org_id)::text FROM faction_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023') || '|' ||
  (SELECT count(*) FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023' AND NOT d.is_unanimous AND v.certainty <> '確定') || '|' ||
  (SELECT count(*) FROM (SELECT v.decision_id FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023' AND NOT d.is_unanimous GROUP BY 1 HAVING count(*) = 27) x)
UNION ALL SELECT 'B48：第四回定例会の一般質問 9 人・題 38 に、第278号（一般質問の要旨）の補足が 1 つずつ（人・題は足していない）', '9|38|9',
  (SELECT count(DISTINCT s.id) || '|' || (SELECT count(*) FROM speech_topic t WHERE t.speech_id IN (SELECT s2.id FROM speech s2 JOIN meeting m2 ON m2.id = s2.meeting_id WHERE m2.session_id = 'SS0023')) || '|' ||
          count(f.id) FROM speech s JOIN meeting m ON m.id = s.meeting_id LEFT JOIN fact_source f ON f.target_table = 'speech' AND f.target_id = s.id AND f.source_id = 'S013853' WHERE m.session_id = 'SS0023')
UNION ALL SELECT 'B48：会派の役職 54（R0074〜R0127）：所属の幅の中・始めと終わりの順・出典は会派構成のページ・区議会だより・要望書（前任期の 1 は会派構成のページの保存記録）', '54|0|0|0',
  (SELECT count(*) FROM org_role WHERE id BETWEEN 'R0074' AND 'R0127') || '|' ||
  (SELECT count(*) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id WHERE r.id BETWEEN 'R0074' AND 'R0127'
     AND (r.start_latest < f.start_earliest OR r.end_latest > f.end_latest OR (r.is_ongoing AND NOT f.is_ongoing))) || '|' ||
  (SELECT count(*) FROM org_role WHERE id BETWEEN 'R0074' AND 'R0127' AND (start_earliest IS NULL OR start_latest IS NULL OR start_text IS NULL OR start_latest > end_earliest OR (NOT is_ongoing AND end_latest IS NULL))) || '|' ||
  (SELECT count(*) FROM org_role r JOIN source s ON s.id = r.source_id WHERE r.id BETWEEN 'R0074' AND 'R0127' AND NOT (s.url LIKE '%/kaihakousei.html' OR s.url LIKE '%/dayori/files/%' OR s.id = 'S000039'))
UNION ALL SELECT 'B48：区議会だよりの幹事長 59（2020〜2027年の 1月号と、2025・2026年の 5月号）は、どれも役職の行の幅の中・その日に確かに在任（始めの遅い日 ≦ その日 ≦ 終わりの早い日）', '59|59',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id
      WHERE f.org_id = k.org AND f.person_id = k.pid AND r.title = '幹事長' AND r.start_latest <= k.d AND (r.is_ongoing OR r.end_earliest >= k.d))) FROM (VALUES
       (DATE '2020-01-01', 'O0006', 'P0013'), (DATE '2020-01-01', 'O0008', 'P0043'), (DATE '2020-01-01', 'O0009', 'P0020'), (DATE '2020-01-01', 'O0012', 'P0006'),
       (DATE '2020-01-01', 'O0019', 'P0008'), (DATE '2021-01-01', 'O0009', 'P0020'), (DATE '2021-01-01', 'O0020', 'P0033'), (DATE '2021-01-01', 'O0008', 'P0019'),
       (DATE '2021-01-01', 'O0012', 'P0006'), (DATE '2021-01-01', 'O0006', 'P0013'), (DATE '2021-01-01', 'O0019', 'P0008'), (DATE '2022-01-01', 'O0009', 'P0020'),
       (DATE '2022-01-01', 'O0020', 'P0033'), (DATE '2022-01-01', 'O0008', 'P0019'), (DATE '2022-01-01', 'O0013', 'P0006'), (DATE '2022-01-01', 'O0007', 'P0013'),
       (DATE '2022-01-01', 'O0019', 'P0008'), (DATE '2023-01-01', 'O0009', 'P0020'), (DATE '2023-01-01', 'O0020', 'P0033'), (DATE '2023-01-01', 'O0008', 'P0015'),
       (DATE '2023-01-01', 'O0013', 'P0006'), (DATE '2023-01-01', 'O0006', 'P0027'), (DATE '2023-01-01', 'O0019', 'P0011'), (DATE '2024-01-01', 'O0027', 'P0011'),
       (DATE '2024-01-01', 'O0026', 'P0020'), (DATE '2024-01-01', 'O0002', 'P0001'), (DATE '2024-01-01', 'O0025', 'P0015'), (DATE '2024-01-01', 'O0022', 'P0026'),
       (DATE '2024-01-01', 'O0028', 'P0024'), (DATE '2025-01-01', 'O0027', 'P0011'), (DATE '2025-01-01', 'O0026', 'P0004'), (DATE '2025-01-01', 'O0002', 'P0007'),
       (DATE '2025-01-01', 'O0025', 'P0015'), (DATE '2025-01-01', 'O0022', 'P0026'), (DATE '2025-01-01', 'O0028', 'P0024'), (DATE '2025-02-26', 'O0022', 'P0026'),
       (DATE '2025-02-26', 'O0004', 'P0024'), (DATE '2025-02-26', 'O0002', 'P0007'), (DATE '2025-02-26', 'O0026', 'P0004'), (DATE '2025-02-26', 'O0027', 'P0011'),
       (DATE '2025-02-26', 'O0025', 'P0015'), (DATE '2026-01-01', 'O0026', 'P0020'), (DATE '2026-01-01', 'O0025', 'P0015'), (DATE '2026-01-01', 'O0002', 'P0006'),
       (DATE '2026-01-01', 'O0004', 'P0024'), (DATE '2026-01-01', 'O0022', 'P0026'), (DATE '2026-01-01', 'O0027', 'P0011'), (DATE '2026-02-25', 'O0023', 'P0026'),
       (DATE '2026-02-25', 'O0002', 'P0006'), (DATE '2026-02-25', 'O0025', 'P0015'), (DATE '2026-02-25', 'O0005', 'P0024'), (DATE '2026-02-25', 'O0026', 'P0020'),
       (DATE '2026-02-25', 'O0027', 'P0011'), (DATE '2027-01-01', 'O0027', 'P0008'), (DATE '2027-01-01', 'O0026', 'P0004'), (DATE '2027-01-01', 'O0002', 'P0012'),
       (DATE '2027-01-01', 'O0025', 'P0015'), (DATE '2027-01-01', 'O0024', 'P0026'), (DATE '2027-01-01', 'O0005', 'P0024')
     ) k(d, org, pid))
UNION ALL SELECT 'B48：同じ会派に、同じ日に確かに在任の幹事長が 2 人いない・今の会派 10 に続いている幹事長が 1 人ずつ', '0|10|10',
  (SELECT count(*) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id JOIN org_role r2 ON r2.title = '幹事長' AND r2.id > r.id JOIN affiliation f2 ON f2.id = r2.affiliation_id AND f2.org_id = f.org_id
    JOIN org o ON o.id = f.org_id AND o.kind = '会派' WHERE r.title = '幹事長' AND r.start_latest < COALESCE(r2.end_earliest, 'infinity') AND r2.start_latest < COALESCE(r.end_earliest, 'infinity')) || '|' ||
  (SELECT count(*) || '|' || count(DISTINCT f.org_id) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id JOIN org o ON o.id = f.org_id AND o.kind = '会派' WHERE r.title = '幹事長' AND r.is_ongoing)
UNION ALL SELECT 'B48：かがやき中央の幹事長の並び（高橋 元気 → 高橋 まきこ → 青木 かの → ほづみ ゆうき）', 'P0001:2023-05-25:2024-05-31|P0007:2024-12-06:2025-02-26|P0006:2026-01-01:2026-02-25|P0012:2026-11-24:続いている',
  (SELECT string_agg(f.person_id || ':' || r.start_latest || ':' || COALESCE(r.end_earliest::text, '続いている'), '|' ORDER BY r.start_latest) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id WHERE f.org_id = 'O0002' AND r.title = '幹事長')
UNION ALL SELECT 'B48：前任期の役職で幅を狭めた 6 行（R0036・R0039・R0041・R0045・R0056・R0068。前の幅の中）', 'R0036:2019-05-01:2021-01-01|R0039:2019-05-01:2022-01-01|R0041:2022-01-01:2023-01-23|R0045:2022-01-01:2023-01-23|R0056:2020-01-01:2022-01-01|R0068:2022-01-01:2022-05-06',
  (SELECT string_agg(id || ':' || start_earliest || ':' || end_earliest, '|' ORDER BY id) FROM org_role WHERE id IN ('R0036', 'R0039', 'R0041', 'R0045', 'R0056', 'R0068'))
UNION ALL SELECT 'B48：任期の記録の無い元議員（役職のための所属だけがある P0007・P0043）には、賛否を導出しない', '2|0',
  (SELECT count(*) FROM affiliation a WHERE a.person_id IN ('P0007', 'P0043')) || '|' || (SELECT count(*) FROM v_person_vote WHERE person_id IN ('P0007', 'P0043'))
UNION ALL SELECT 'B48：この回の公開の文に、電話番号・メール・住所・手元のパス・取り方の言葉が無い・要旨は短い（60 字まで）', '0|0',
  (SELECT count(*) FROM (SELECT concat_ws(' ', title, published_text, description, note) AS t FROM source WHERE id BETWEEN 'S013769' AND 'S013854'
      UNION ALL SELECT concat_ws(' ', title, summary, note) FROM bill WHERE session_id = 'SS0023' UNION ALL SELECT concat_ws(' ', d.decided_text, d.vote_text, d.note) FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = 'SS0023'
      UNION ALL SELECT concat_ws(' ', start_text, end_text, note) FROM org_role WHERE id BETWEEN 'R0074' AND 'R0127' UNION ALL SELECT concat_ws(' ', locator, note) FROM fact_source WHERE id BETWEEN 'SL004522' AND 'SL004659'
      UNION ALL SELECT concat_ws(' ', question, how_to_resolve) FROM open_item WHERE id IN ('OI0011', 'OI0054', 'OI0229') UNION ALL SELECT note FROM session WHERE id = 'SS0023') x
    WHERE t ~ '0[0-9]{1,3}[-－‐][0-9]{3,4}[-－‐][0-9]{4}|@|丁目|[A-Z]:/|research/|_raw') || '|' ||
  (SELECT count(*) FROM bill WHERE session_id = 'SS0023' AND char_length(summary) > 70);
-- =====================================================================
-- 2-74. B49（区議会だよりの第2段。data/staging/B49・fixes_B49_20261229.csv・MERGE_REPORT §93）の確かめ
--   議決 798 に区議会だよりの号と面（fact_source の補足）・前任期の「無所属」（O0049）と賛成 18・D000794 の改革の会・会派の態度 113→117 と要旨 36・
--   会派の正式名 3・改称の日（2021-05-07）・区民の風の結成（2020年5月）・会派の役職の幅の決まり・要旨の切れ端 3
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B49：議決 810 は、区議会だよりの出典が 1 つずつ（補足 798・それが出典の第四回定例会 12）・号はどれもその会期を載せた号・面が書いてある', '810|798|12|0|0',
  (SELECT count(*) FROM decision) || '|' ||
  (SELECT count(*) || '|' || (SELECT count(*) FROM decision d JOIN newsletter n ON n.source_id = d.source_id) || '|' || (count(*) - count(DISTINCT f.target_id)) || '|' ||
          count(*) FILTER (WHERE f.locator !~ '^[0-9]+面$' OR f.role <> '補足' OR n.id <> (SELECT s.newsletter_id FROM decision d JOIN bill b ON b.id = d.bill_id JOIN session s ON s.id = b.session_id WHERE d.id = f.target_id))
     FROM fact_source f JOIN newsletter n ON n.source_id = f.source_id WHERE f.target_table = 'decision')
UNION ALL SELECT 'B49：全員賛成の議案に会派ごとの行は足していない（どの会派も○と載っている 612・全員賛成の文 5・結果だけ 2 と、第四回定例会の 7）', '626|0|612|5|2',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM faction_vote v WHERE v.decision_id = d.id)) || '|' ||
          count(*) FILTER (WHERE EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'decision' AND f.target_id = d.id AND f.note LIKE 'どの会派も賛成（○）%')) || '|' ||
          count(*) FILTER (WHERE EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'decision' AND f.target_id = d.id AND f.note LIKE '「全員賛成」と載っている%')) || '|' ||
          count(*) FILTER (WHERE EXISTS (SELECT 1 FROM fact_source f WHERE f.target_table = 'decision' AND f.target_id = d.id AND f.note LIKE '結果だけが載っている%'))
     FROM decision d WHERE d.is_unanimous)
UNION ALL SELECT 'B49：結果の書き方が違う 5 件は、結果のページの書き方（原案可決）のまま・区議会だよりの書き方は出典の注に', 'D000529:原案可決:原案認定,D000552:原案可決:原案同意,D000625:原案可決:原案認定,D000794:原案可決:原案同意,D000795:原案可決:原案同意',
  (SELECT string_agg(d.id || ':' || d.result || ':' || substring(f.note FROM '結果は「(.+?)」と書かれている'), ',' ORDER BY d.id) FROM decision d JOIN fact_source f ON f.target_table = 'decision' AND f.target_id = d.id AND f.note LIKE '%と書かれている（本会議の結果のページでは%')
UNION ALL SELECT 'B49：前任期の「無所属」は山本 理恵の 1 人・賛否は 18 件とも賛成・議決の記録の文に「無所属」がある議決は全部（今任期の会派名「立憲民主党･無所属」を除く）・本人の賛否はどれも確定・終わりの日と区民の風の始まりが同じ', 'P0004|18|18|18|18|true',
  (SELECT string_agg(person_id, ',') FROM affiliation WHERE org_id = 'O0049') || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE choice = '賛成') FROM faction_vote WHERE org_id = 'O0049') || '|' ||
  (SELECT count(*) FROM decision WHERE vote_text ~ '無所属' AND decided_latest < '2023-05-01') || '|' ||
  (SELECT count(*) FROM v_person_vote v JOIN faction_vote f ON f.decision_id = v.decision_id AND f.org_id = 'O0049' WHERE v.person_id = 'P0004' AND v.choice = '賛成' AND v.certainty = '確定') || '|' ||
  (SELECT a.end_earliest = b.start_earliest AND a.end_latest = b.start_latest FROM affiliation a, affiliation b WHERE a.person_id = 'P0004' AND a.org_id = 'O0049' AND b.person_id = 'P0004' AND b.org_id = 'O0020')
UNION ALL SELECT 'B49：D000794（教育委員会委員の任命同意）の改革の会は賛成・出典は第277号・会議録（議会運営委員会）の補足・川畑 善智も賛成・今任期の割れた議決で会派の賛否が不明の議員はいない', '賛成|S013852|1|賛成|0',
  (SELECT choice || '|' || source_id FROM faction_vote WHERE decision_id = 'D000794' AND org_id = 'O0037') || '|' ||
  (SELECT count(*) FROM fact_source WHERE target_table = 'decision' AND target_id = 'D000794' AND source_id = 'S013549' AND role = '補足') || '|' ||
  (SELECT choice FROM v_person_vote WHERE decision_id = 'D000794' AND person_id = 'P0030') || '|' ||
  (SELECT count(*) FROM v_person_vote v JOIN decision d ON d.id = v.decision_id WHERE d.decided_earliest >= '2023-05-01' AND v.display_text LIKE '不明（会派の賛否%')
UNION ALL SELECT 'B49：会派の態度 117：要旨は全部にある・区議会だよりから短くまとめた物 36 はどれも「題：言い換え」で同じ長さ（60〜80 字）・その会期の号', '117|0|36|36|36',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE COALESCE(summary, '') = '') FROM faction_stance) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE st.summary ~ '^[^：]{9,19}：[^：]{38,64}。$') || '|' || count(*) FILTER (WHERE n.id = ss.newsletter_id)
     FROM fact_source f JOIN faction_stance st ON st.id = f.target_id JOIN session ss ON ss.id = st.session_id JOIN newsletter n ON n.source_id = f.source_id WHERE f.target_table = 'faction_stance' AND f.target_column = 'summary' AND f.role = '根拠')
UNION ALL SELECT 'B49：足した会派の態度 4（子どもを守る会・中央未来会議・無所属・維新の会。どれも賛成）', 'O0014:P0005:賛成:242,O0017:P0018:賛成:257,O0018:P0035:賛成:242,O0049:P0004:賛成:244',
  (SELECT string_agg(st.org_id || ':' || st.speaker_person_id || ':' || st.stance || ':' || n.number, ',' ORDER BY st.org_id) FROM faction_stance st JOIN newsletter n ON n.source_id = st.source_id)
UNION ALL SELECT 'B49：会派の正式名 3 と、議決の結果のページの略称（別名）', '中央区議会国民民主党:国民民主党|中央区議会立憲民主党:立憲民主党|中央区議会都民ファーストの会:都民ファーストの会|0',
  (SELECT string_agg(o.name || ':' || a.alias, '|' ORDER BY o.name) FROM org o JOIN org_alias a ON a.org_id = o.id WHERE o.id IN ('O0010', 'O0011', 'O0021')) || '|' || (SELECT count(*) FROM org WHERE note LIKE '%正式名は未確認%')
UNION ALL SELECT 'B49：「あたらしい中央」から「かがやき中央」への改称は 2021-05-07（会派 2・所属 6・前後の会派のつながりが同じ日）・区民の風の結成は 2020-05-01〜05-29（会派・所属 3）', '2|6|2021-05-07:2021-05-07|1|3',
  (SELECT count(*) FROM org WHERE (id = 'O0012' AND end_earliest = '2021-05-07' AND end_latest = '2021-05-07') OR (id = 'O0013' AND start_earliest = '2021-05-07' AND start_latest = '2021-05-07')) || '|' ||
  (SELECT count(*) FROM affiliation WHERE (org_id = 'O0012' AND end_earliest = '2021-05-07' AND end_latest = '2021-05-07') OR (org_id = 'O0013' AND start_earliest = '2021-05-07' AND start_latest = '2021-05-07')) || '|' ||
  (SELECT on_earliest || ':' || on_latest FROM org_lineage WHERE id = 'OL0008') || '|' ||
  (SELECT count(*) FROM org WHERE id = 'O0020' AND start_earliest = '2020-05-01' AND start_latest = '2020-05-29') || '|' ||
  (SELECT count(*) FROM affiliation WHERE org_id = 'O0020' AND start_earliest = '2020-05-01' AND start_latest = '2020-05-29')
UNION ALL SELECT 'B49：会派の役職 109 は、どの議員も同じ決まり：推定の印の行が無い・会派の所属の幅からはみ出さない・始めの遅い日 ≦ 終わりの早い日（資料で確かめられる期間がある）', '109|0|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE r.start_estimated OR r.end_estimated) || '|' ||
          count(*) FILTER (WHERE r.end_latest > f.end_latest OR r.start_latest < f.start_earliest OR (r.is_ongoing AND NOT f.is_ongoing) OR (r.start_earliest < f.start_earliest AND NOT (r.start_earliest = '2023-05-01' AND f.start_earliest = '2023-05-25'))) || '|' ||
          count(*) FILTER (WHERE r.start_latest IS NULL OR (NOT r.is_ongoing AND (r.end_earliest IS NULL OR r.start_latest > r.end_earliest)))
     FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id JOIN org o ON o.id = f.org_id AND o.kind = '会派')
UNION ALL SELECT 'B49：高橋 元気のかがやき中央の幹事長は 2023-05-01〜05-25 から 2024-05-31〜12-06 まで・次の高橋 まきこの始まりの幅が、前の終わりの幅と同じ・今任期の始まりの書き方が 1 通り', '2023-05-01:2023-05-25:2024-05-31:2024-12-06|2024-05-31:2024-12-06|0',
  (SELECT start_earliest || ':' || start_latest || ':' || end_earliest || ':' || end_latest FROM org_role WHERE id = 'R0001') || '|' ||
  (SELECT start_earliest || ':' || start_latest FROM org_role WHERE id = 'R0082') || '|' ||
  (SELECT count(*) FROM org_role r JOIN affiliation f ON f.id = r.affiliation_id JOIN org o ON o.id = f.org_id AND o.kind = '会派' WHERE r.start_latest = '2023-05-25' AND r.start_earliest <> '2023-05-01')
UNION ALL SELECT 'B49：議案の要旨・題・議決の記録に、ページ内のリンクの切れ端が無い', '0',
  (SELECT count(*)::text FROM (SELECT summary AS t FROM bill UNION ALL SELECT title FROM bill UNION ALL SELECT vote_text FROM decision UNION ALL SELECT summary FROM faction_stance UNION ALL SELECT topic FROM speech_topic) x WHERE t ~ '#[a-z]+[0-9]*\]?|^[\]）」、。]|&[a-z]+;|<[a-z/]')
UNION ALL SELECT 'B49：未確認事項 OI0031・OI0136・OI0143 は解決・足した公開の文に、電話番号・メール・住所・手元のパス・取り方の言葉が無い', '3|0',
  (SELECT count(*) FROM open_item WHERE id IN ('OI0031', 'OI0136', 'OI0143') AND status = '解決' AND resolved_on = '2026-12-29') || '|' ||
  (SELECT count(*) FROM (SELECT concat_ws(' ', locator, note) AS t FROM fact_source WHERE id > 'SL004659' UNION ALL SELECT concat_ws(' ', summary, note) FROM faction_stance UNION ALL SELECT concat_ws(' ', start_text, end_text, note) FROM org_role
      UNION ALL SELECT concat_ws(' ', start_text, end_text, note) FROM org WHERE kind = '会派' UNION ALL SELECT concat_ws(' ', question, how_to_resolve) FROM open_item WHERE id IN ('OI0031', 'OI0136', 'OI0138', 'OI0143', 'OI0230')) x
    WHERE t ~ '0[0-9]{1,3}[-－‐(（][0-9]{3,4}[-－‐)）][0-9]{4}|@|丁目[0-9]|[A-Z]:/|research/|_raw');

-- =====================================================================
-- 2-75. B50（X の 12/30 12:17 の取得：24 人の新しいポスト、定期の回と、前任期の会派の所属の幅。data/staging/B50・fixes_B50_20261230.csv・MERGE_REPORT §94）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008253〜AC008257（数える 3・保留 1・数えない 1）・報告 AR012054〜AR012058・出典 S013855〜S013882（範囲 24・投稿 4）・取得範囲 MC0532〜MC0555
--   会派の所属：区議会だよりの議員の一覧（第240・243・248・253・258号）と会派構成のページで幅を狭め、賛成（会派は不確定）の 88 を確定に。賛否の値は 1 つも変わっていない
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B50：新しい活動 5 の人・日・種類・第8版の判定・ほかの版の判定は無い（12/31 B52 で P0025 の AC008257 を 数えない→数える）',
  'AC008253:P0003:2026-12-28:祭り・地域行事:数える,AC008254:P0003:2026-12-29:祭り・地域行事:数える,AC008255:P0005:2026-12-30:区民相談への対応報告:数える,AC008256:P0008:2026-12-29:街頭活動:保留,AC008257:P0025:2026-12-29:消防団:数える|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008253' AND 'AC008257') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008253' AND 'AC008257')
UNION ALL SELECT 'B50：X の投稿の報告 5（P0003 の 2 は同じ投稿）は、出典が X の投稿（2026-12-30 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間の X の投稿の報告はほかに無い',
  'P0003:2,P0005:1,P0008:1,P0025:1|0|5|4',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-30' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-29 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-30 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012054' AND 'AR012058' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0532' AND 'MC0555')
      AND posted_at >= TIMESTAMPTZ '2026-12-29 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-30 12:18+09') || '|' ||
  (SELECT count(DISTINCT source_id) FROM activity_report WHERE id BETWEEN 'AR012054' AND 'AR012058')
UNION ALL SELECT 'B50：取得範囲 MC0532〜MC0555 は 24 アカウントに 1 行ずつ（取り切った・2026-12-29〜2026-12-30）・前の回の終わりの日時から始まる（15:17 が 23・前の回に届かなかった MA0052 だけ 12:17）・終わりはどれも 12:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '24|24|24|24|23|MA0052|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-29' AND to_date = DATE '2026-12-30' AND collected_on = DATE '2026-12-30') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0532' AND 'MC0555') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0532' AND 'MC0555') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-29 15:17〜%') || '|' || string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE note LIKE '2026-12-29 12:17〜%') || '|' ||
          count(*) FILTER (WHERE note LIKE '%〜2026-12-30 12:17 の投稿%')
     FROM media_collection WHERE id BETWEEN 'MC0532' AND 'MC0555') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0532' AND 'MC0555')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B50：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 30・地域情報の自動の要約 1・リポスト 8 は 39',
  '21|21|21|23|24|39|MA0002:9,MA0020:2,MA0027:1,MA0031:3,MA0055:2,MA0067:1,MA0083:2,MA0099:10,MA0106:2,MA0119:1,MA0121:1,MA0129:5',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0532' AND 'MC0555') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0532' AND 'MC0555') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0532' AND 'MC0555')
UNION ALL SELECT 'B50：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008253' AND 'AC008257'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008253' AND 'AC008257'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012054' AND 'AR012058') t(x))
UNION ALL SELECT 'B50：会派が不確定の賛否は、2023-03-16 の議決 15（21 人の 315）と、小坂 和輝の 2020-03-30 の 8 だけ・個人の賛否の行の数と、賛成・反対・退席・欠席・空の数は B49 と同じ',
  '2020-03-30:8:P0005:P0005,2023-03-16:315:P0001:P0033|19672|18745|355|184|34|354',
  (SELECT string_agg(x.d || ':' || x.n || ':' || x.a || ':' || x.b, ',' ORDER BY x.d) FROM (SELECT d.decided_earliest AS d, count(*) AS n, min(v.person_id) AS a, max(v.person_id) AS b FROM v_person_vote v JOIN decision d ON d.id = v.decision_id WHERE v.certainty = '不確定' GROUP BY 1) x) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE choice = '賛成') || '|' || count(*) FILTER (WHERE choice = '反対') || '|' || count(*) FILTER (WHERE choice = '欠席') || '|' || count(*) FILTER (WHERE choice = '退席') || '|' || count(*) FILTER (WHERE choice IS NULL) FROM v_person_vote)
UNION ALL SELECT 'B50：前任期の会派の始まりは、どの議員も 2019-05-27 までに確かになっている（会派構成のページの令和元年5月27日更新の版）', '23|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE a.start_latest > DATE '2019-05-27') FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '会派' WHERE a.start_earliest = DATE '2019-05-01')
UNION ALL SELECT 'B50：前任期の会派の所属は、第240・243・248・253・258号の一覧の日に、どの議員も 1 つだけ（切れ目も重なりも無い）', '0',
  (SELECT count(*)::text FROM (SELECT DISTINCT a.person_id FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '会派' WHERE a.start_earliest = DATE '2019-05-01') p
     CROSS JOIN unnest(ARRAY['2019-05-31', '2020-01-01', '2021-01-01', '2022-01-01', '2023-01-01']::date[]) x(d)
    WHERE (SELECT count(*) FROM affiliation a JOIN org o ON o.id = a.org_id AND o.kind = '会派' WHERE a.person_id = p.person_id AND a.start_latest <= x.d AND a.end_earliest >= x.d) <> 1)
UNION ALL SELECT 'B50：原田 けんいちの前任期の会派（新青会→区民の風→自民党・新青会→自由民主党。2021-10-16〜11-11 に移った。前後の行の幅が同じ）・訂正の記録・いその 忠の最後の所属は確認済み',
  'O0016:2020-03-31:2020-05-29,O0020:2021-10-16:2021-11-11,O0007:2022-07-01:2022-09-28,O0006:2023-02-28:2023-05-01|true|true|affiliation:AF0049|確認済み',
  (SELECT string_agg(a.org_id || ':' || a.end_earliest || ':' || a.end_latest, ',' ORDER BY a.start_latest) FROM affiliation a WHERE a.id IN ('AF0048', 'AF0049', 'AF0136', 'AF0050') AND a.person_id = 'P0028') || '|' ||
  (SELECT a.end_earliest = b.start_earliest AND a.end_latest = b.start_latest FROM affiliation a, affiliation b WHERE a.id = 'AF0049' AND b.id = 'AF0136') || '|' ||
  (SELECT a.end_earliest = b.start_earliest AND a.end_latest = b.start_latest FROM affiliation a, affiliation b WHERE a.id = 'AF0136' AND b.id = 'AF0050') || '|' ||
  (SELECT target_table || ':' || target_id FROM correction WHERE id = 'CO0009') || '|' || (SELECT certainty FROM affiliation WHERE id = 'AF0028')
UNION ALL SELECT 'B50：足した会派の所属の出典 43 は、所属の行だけ・号の面が 1面か 2面・未確認事項 OI0137・OI0139・OI0219 は解決・足した文に電話番号・メール・番地・手元のパスが無い', '43|43|0|3|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE target_table = 'affiliation') || '|' || count(*) FILTER (WHERE source_id IN (SELECT source_id FROM newsletter) AND locator NOT IN ('1面', '2面')) FROM fact_source WHERE id BETWEEN 'SL005548' AND 'SL005590') || '|' ||
  (SELECT count(*) FROM open_item WHERE id IN ('OI0137', 'OI0139', 'OI0219') AND status = '解決' AND resolved_on = DATE '2026-12-30') || '|' ||
  (SELECT count(*) FROM (SELECT concat_ws(' ', locator, note) AS t FROM fact_source WHERE id BETWEEN 'SL005548' AND 'SL005590' UNION ALL SELECT concat_ws(' ', start_text, end_text, note) FROM affiliation UNION ALL SELECT concat_ws(' ', old_value, new_value, reason) FROM correction
      UNION ALL SELECT concat_ws(' ', question, how_to_resolve) FROM open_item WHERE id IN ('OI0137', 'OI0138', 'OI0139', 'OI0140', 'OI0145', 'OI0219')) x
    WHERE t ~ '0[0-9]{1,3}[-－‐(（][0-9]{3,4}[-－‐)）][0-9]{4}|@|丁目[0-9]|[A-Z]:/|research/|_raw');

-- =====================================================================
-- 2-76. B51（X の 12/30 15:17 の取得：24 人の新しいポスト、定期の回。data/staging/B51・fixes_B51_20261230.csv・MERGE_REPORT §95）の確かめ
--   新しい活動は無い。報告 AR012059（P0005 の意見募集 AC008255 の案内の投稿し直し）・出典 S013883〜S013907（範囲 24・投稿 1）・取得範囲 MC0556〜MC0579。数えた数は B50 と同じ
--   P0012・P0015 は一覧の途中で切れたが、読めた一覧が前の回の一覧の先頭と同じ並びで、間に抜けが無いことを確かめた（取り切った にした）
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B51：この回の間（12-30 12:18〜15:17）の X の投稿の報告は AR012059 の 1 つだけ（P0005 の AC008255・続報・X の投稿の出典・本文あり）。活動・報告・判定の最後の番号（この回は報告 1 だけ。12/31 B52 で活動と判定 6・報告 8、B53 で活動と判定 16・報告 17、B54 で活動と判定 605・報告 463、1/1 B55 で活動と判定・報告 7 ずつ、B56 で活動と判定 11・報告 12、1/2 B57 で活動と判定 4・報告 7、B58 で活動と判定・報告 1 ずつを足した）',
  'AR012059:AC008255:P0005:MA0083:続報:https://x.com/kosakakazuki/status/2138116816946032992:t|AC008907|AR012574|AJ060739',
  (SELECT string_agg(r.id || ':' || r.activity_id || ':' || r.person_id || ':' || r.media_account_id || ':' || r.report_type || ':' || s.url || ':' ||
                     (EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))::text::char(1), ',' ORDER BY r.id)
     FROM activity_report r JOIN source s ON s.id = r.source_id
    WHERE r.media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0556' AND 'MC0579')
      AND r.posted_at >= TIMESTAMPTZ '2026-12-30 12:18+09' AND r.posted_at < TIMESTAMPTZ '2026-12-30 15:18+09') || '|' ||
  (SELECT max(id) FROM activity) || '|' || (SELECT max(id) FROM activity_report) || '|' || (SELECT max(id) FROM activity_judgment)
UNION ALL SELECT 'B51：P0005 の区の 3 つの計画への意見募集（AC008255）は 1 件のまま（数える・報告 2）', '数える|2',
  (SELECT verdict FROM activity_judgment WHERE activity_id = 'AC008255' AND person_id = 'P0005' AND rubric_version_id = 'RV0010') || '|' ||
  (SELECT count(*) FROM activity_report WHERE activity_id = 'AC008255')
UNION ALL SELECT 'B51：取得範囲 MC0556〜MC0579 は 24 アカウントに 1 行ずつ（取り切った・2026-12-30）・前の回の終わりの日時（どれも 12:17）から始まる・終わりはどれも 15:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '24|24|24|24|24|24|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-30' AND to_date = DATE '2026-12-30' AND collected_on = DATE '2026-12-30') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0556' AND 'MC0579') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0556' AND 'MC0579') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-30 12:17〜2026-12-30 15:17 の投稿%') FROM media_collection WHERE id BETWEEN 'MC0556' AND 'MC0579') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0556' AND 'MC0579')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B51：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿は 5・リポストは 0（2 つのファイルに重なった P0005 の 3 は 1 回だけ）',
  '21|21|21|23|24|5|MA0083:3,MA0106:1,MA0129:1',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0556' AND 'MC0579') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0556' AND 'MC0579') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0556' AND 'MC0579');
-- =====================================================================
-- 2-77. B52（X の 12/31 12:17 の取得：24 人の新しいポスト、定期の回。23 人が届いた。data/staging/B52・fixes_B52_20261231.csv・MERGE_REPORT §96）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008258〜AC008263（数える 5・保留 1）・AC008257 を 数えない→数える・報告 AR012060〜AR012067・出典 S013908〜S013936（範囲 23・投稿 6）・取得範囲 MC0580〜MC0602
--   P0001・P0026 は一覧の途中で切れたが、読めた一覧が前の回の一覧の先頭と同じ並びで、間に抜けが無いことを確かめた（取り切った にした）。P0008 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B52：新しい活動 6 の人・日・種類・第8版の判定・ほかの版の判定は無い（12/31 B53 で P0025 の AC008261 を 保留→数える）',
  'AC008258:P0003:2026-12-30:街頭活動:数える,AC008259:P0003:2026-12-31:地域清掃:数える,AC008260:P0025:2026-12-30:消防団:数える,AC008261:P0025:2026-12-30:祭り・地域行事:数える,AC008262:P0027:2026-12-30:祭り・地域行事:数える,AC008263:P0027:2026-12-31:地域清掃:数える|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008258' AND 'AC008263') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008258' AND 'AC008263')
UNION ALL SELECT 'B52：P0025 の 12-29 の消防団の警戒（AC008257）は、参加の報告が付いて 数える に（報告は 告知 と 実施報告 の 2・理由の文は無い）・12-29 と 12-30 で 1 件ずつ', '数える|t|告知:2026-12-29,実施報告:2026-12-29|2',
  (SELECT verdict || '|' || (reason IS NULL)::text::char(1) FROM activity_judgment WHERE activity_id = 'AC008257' AND person_id = 'P0025' AND rubric_version_id = 'RV0010') || '|' ||
  (SELECT string_agg(report_type || ':' || event_on, ',' ORDER BY id) FROM activity_report WHERE activity_id = 'AC008257') || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' WHERE j.person_id = 'P0025' AND a.kind = '消防団' AND j.verdict = '数える' AND a.start_earliest BETWEEN DATE '2026-12-29' AND DATE '2026-12-31')
UNION ALL SELECT 'B52：X の投稿の報告 8（P0025 の 4 は 2 つの投稿）は、出典が X の投稿（2026-12-31 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日時が回の間。この回の間の X の投稿の報告はほかに無い',
  'P0003:2,P0025:4,P0027:2|0|8|6',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2026-12-31' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-30 15:17+09' OR r.posted_at > TIMESTAMPTZ '2026-12-31 12:17+09'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012060' AND 'AR012067' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0580' AND 'MC0602')
      AND posted_at >= TIMESTAMPTZ '2026-12-30 15:18+09' AND posted_at < TIMESTAMPTZ '2026-12-31 12:18+09') || '|' ||
  (SELECT count(DISTINCT source_id) FROM activity_report WHERE id BETWEEN 'AR012060' AND 'AR012067')
UNION ALL SELECT 'B52：取得範囲 MC0580〜MC0602 は 23 アカウントに 1 行ずつ（取り切った・2026-12-30〜2026-12-31）・前の回の終わりの日時（どれも 15:17）から始まる・終わりはどれも 12:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|23|23|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-30' AND to_date = DATE '2026-12-31' AND collected_on = DATE '2026-12-31') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE '2026-12-30 15:17〜2026-12-31 12:17 の投稿%') FROM media_collection WHERE id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、地域情報の自動の要約は [0-9]+ 件)?(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0580' AND 'MC0602')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B52：この回に届かなかった P0008（MA0020）には、この回の取得範囲の行が無い（その前の最後の行は 12-30 15:17 まで）', '0|1',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0020' AND id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT count(*) FROM media_collection WHERE id = (SELECT max(id) FROM media_collection WHERE media_account_id = 'MA0020' AND id <= 'MC0602') AND note LIKE '%〜2026-12-30 15:17 の投稿%')
UNION ALL SELECT 'B52：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿 21・地域情報の自動の要約 1・リポスト 7 は 29（読み直しで重なった P0012 の 1 は足していない）',
  '21|21|21|22|23|29|MA0002:1,MA0049:1,MA0055:2,MA0083:2,MA0099:5,MA0106:9,MA0119:4,MA0129:5',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0580' AND 'MC0602') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0580' AND 'MC0602')
UNION ALL SELECT 'B52：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008258' AND 'AC008263'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008258' AND 'AC008263'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012060' AND 'AR012067') t(x));

-- =====================================================================
-- 2-78. B53（X の 12/31 15:17 の取得：24 人の新しいポスト、定期の回。18 人が届いた。と、同級生の同窓会を数える決めで足した活動。data/staging/B53・fixes_B53_20261231.csv・MERGE_REPORT §97）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008264〜AC008279（数える 15・保留 1。どれも前に集めた投稿・記事から）・AC008261 を 保留→数える・報告 AR012068〜AR012084・出典 S013937〜S013969（範囲 18・投稿 13・記事 2）・取得範囲 MC0603〜MC0620
--   P0019・P0026・P0027 は一覧の途中で切れたが、読めた一覧が前の回の一覧の先頭と同じ並びで、間に抜けが無いことを確かめた（取り切った にした）。P0016・P0017・P0021・P0024・P0029・P0030 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B53：新しい活動 16 の人・始めと終わりの日・第8版の判定。種類はどれも 祭り・地域行事・ほかの版の判定は無い',
  'AC008264:P0001:2023-12-16〜2023-12-16:数える,AC008265:P0001:2025-12-30〜2025-12-30:数える,AC008266:P0001:2026-03-14〜2026-03-14:数える,AC008267:P0002:2023-08-26〜2023-08-27:保留,AC008268:P0003:2023-12-02〜2023-12-02:数える,AC008269:P0003:2024-11-21〜2024-11-21:数える,AC008270:P0003:2024-12-09〜2024-12-13:数える,AC008271:P0003:2026-04-26〜2026-04-26:数える,AC008272:P0003:2026-09-09〜2026-09-09:数える,AC008273:P0003:2026-10-18〜2026-10-18:数える,AC008274:P0008:2025-10-18〜2025-10-18:数える,AC008275:P0009:2026-01-03〜2026-01-03:数える,AC008276:P0012:2025-11-28〜2025-11-28:数える,AC008277:P0015:2023-06-18〜2023-06-18:数える,AC008278:P0015:2024-07-01〜2024-07-31:数える,AC008279:P0015:〜2026-06-10:数える|0|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || coalesce(a.start_earliest::text, '') || '〜' || a.end_latest || ':' || j.verdict, ',' ORDER BY j.activity_id) || '|' || count(*) FILTER (WHERE a.kind <> '祭り・地域行事') FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008264' AND 'AC008279') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008264' AND 'AC008279')
UNION ALL SELECT 'B53：同級生の同窓会を数える決め。P0025 の AC008261（二次会から加わった小学校の同窓会）は 数える・知人との忘年会 AC008133 は 保留 のまま・理由は集まりへの出席の文', '数える|t|保留',
  (SELECT verdict || '|' || (reason LIKE '地域や団体の総会・懇親会などの集まりへの出席のため、件数に含めています。%同窓会%')::text::char(1) FROM activity_judgment WHERE activity_id = 'AC008261' AND person_id = 'P0025' AND rubric_version_id = 'RV0010') || '|' ||
  (SELECT verdict FROM activity_judgment WHERE activity_id = 'AC008133' AND person_id = 'P0025' AND rubric_version_id = 'RV0010')
UNION ALL SELECT 'B53：稲門政経会の総会（P0003）は 2023〜2026 年の 4 つとも 数える', 'AC002508:2023:数える,AC002767:2024:数える,AC003146:2025:数える,AC008272:2026:数える',
  (SELECT string_agg(a.id || ':' || extract(year FROM a.start_latest) || ':' || j.verdict, ',' ORDER BY a.start_latest) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' AND j.person_id = 'P0003' WHERE a.title LIKE '稲門政経会の総会%')
UNION ALL SELECT 'B53：新しい活動の X の投稿の報告 13 は、出典が X の投稿・この回より前に集めた物（検索結果。2026-12-13 まで）・人の使用中の X のアカウント・本文（priv.report_body）あり。ブログの報告 4 は本人のブログのアカウント・本文あり・注が本文を読んだで始まる',
  'P0001:3,P0002:1,P0003:6,P0008:1,P0009:1,P0012:1|0|4|0',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> '検索結果' OR s.retrieved_on > DATE '2026-12-13' OR s.url NOT LIKE 'https://x.com/%/status/%' OR s.published_latest <> r.posted_on
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012068' AND 'AR012084' AND r.post_kind <> 'ブログ記事' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE m.person_id <> r.person_id OR m.platform NOT IN ('blog', 'web') OR r.posted_at IS NOT NULL OR r.note NOT LIKE '本文を読んだ%'
                                                OR s.published_latest <> r.posted_on OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))
     FROM activity_report r JOIN source s ON s.id = r.source_id JOIN media_account m ON m.id = r.media_account_id
    WHERE r.id BETWEEN 'AR012068' AND 'AR012084' AND r.post_kind = 'ブログ記事')
UNION ALL SELECT 'B53：取得範囲 MC0603〜MC0620 は 18 アカウントに 1 行ずつ（取り切った・2026-12-31 まで。始まりは P0008〈MA0020〉だけ 2026-12-30）・前の回の終わりの日時から始まる・終わりはどれも 15:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '18|18|18|MA0020|18|18|18|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date IN (DATE '2026-12-30', DATE '2026-12-31') AND to_date = DATE '2026-12-31' AND collected_on = DATE '2026-12-31') || '|' ||
          count(DISTINCT media_account_id) || '|' || string_agg(media_account_id, ',') FILTER (WHERE from_date = DATE '2026-12-30') FROM media_collection WHERE id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) FROM xrun r WHERE r.id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) FILTER (WHERE note LIKE CASE media_account_id WHEN 'MA0020' THEN '2026-12-30 15:17' ELSE '2026-12-31 12:17' END || '〜2026-12-31 15:17 の投稿%') FROM media_collection WHERE id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0603' AND 'MC0620')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B53：この回に届かなかった 6 人（P0016・P0017・P0021・P0024・P0029・P0030）には、この回の取得範囲の行が無い（その前の最後の行は 12-31 12:17 まで）', '0|6',
  (SELECT count(*) FROM media_collection WHERE media_account_id IN ('MA0038', 'MA0087', 'MA0110', 'MA0067', 'MA0121', 'MA0099') AND id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) FROM (SELECT DISTINCT ON (media_account_id) note FROM media_collection WHERE media_account_id IN ('MA0038', 'MA0087', 'MA0110', 'MA0067', 'MA0121', 'MA0099') AND id <= 'MC0620' ORDER BY media_account_id, id DESC) z WHERE note LIKE '%〜2026-12-31 12:17 の投稿%')
UNION ALL SELECT 'B53：2026-12 の月ごとの数の確認した範囲・合計と、アカウントの読んだ範囲の注の日と出典の並びが、取得範囲の行から出した値と同じ・この回の本人の投稿は 6（読み直しで重なった P0001 の 1 は足していない）・この回の間の X の投稿の報告は無い',
  '16|16|16|17|18|6|MA0002:2,MA0119:1,MA0129:3|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0603' AND 'MC0620') || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0603' AND 'MC0620')
      AND posted_at >= TIMESTAMPTZ '2026-12-31 12:18+09' AND posted_at < TIMESTAMPTZ '2026-12-31 15:18+09')
UNION ALL SELECT 'B53：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008264' AND 'AC008279'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008264' AND 'AC008279' OR (j.activity_id = 'AC008261' AND j.rubric_version_id = 'RV0010')
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012068' AND 'AR012084') t(x));

-- =====================================================================
-- 2-79. B54（X の活動の記録漏れを足す・繰り返しの活動を日ごとに 1 件に。新しい取得は無い。data/staging/B54・fixes_B54_20261231.csv・MERGE_REPORT §98）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008280〜AC008708（記録漏れ 429：数える 301・保留 128）・AC008709〜AC008884（日ごとに分けた 176）・報告 AR012085〜AR012547・出典 S013970〜S014403（投稿 434）・訂正 CO0010・CO0011
-- =====================================================================
CREATE TEMP TABLE b54split (ac text, person_id text, days int) ON COMMIT DROP;
INSERT INTO b54split VALUES ('AC003705', 'P0005', 30), ('AC003706', 'P0005', 26), ('AC003807', 'P0005', 73), ('AC001385', 'P0003', 5), ('AC001853', 'P0003', 3), ('AC002994', 'P0003', 5), ('AC003434', 'P0003', 2), ('AC002832', 'P0003', 3), ('AC001847', 'P0003', 2), ('AC001861', 'P0003', 2), ('AC001872', 'P0003', 2), ('AC001363', 'P0003', 2), ('AC003479', 'P0003', 2), ('AC003248', 'P0003', 2), ('AC004462', 'P0008', 3), ('AC004684', 'P0010', 4), ('AC004689', 'P0010', 2), ('AC005276', 'P0013', 2), ('AC005436', 'P0013', 2), ('AC005402', 'P0013', 2), ('AC006195', 'P0021', 11), ('AC006199', 'P0021', 3), ('AC006729', 'P0025', 2), ('AC006839', 'P0027', 3), ('AC007025', 'P0027', 8);
INSERT INTO chk (name, expected, actual)
SELECT 'B54：記録漏れで足した活動 429 の判定（人ごと。数える／保留）・ほかの版の判定は無い・報告の無い活動は無い',
  'P0001:11/8,P0002:10/1,P0003:40/22,P0004:6/3,P0005:84/7,P0006:3/5,P0007:3/6,P0008:21/8,P0009:11/3,P0010:2/4,P0011:1/0,P0012:16/7,P0013:25/7,P0014:3/0,P0016:0/2,P0017:1/3,P0019:1/1,P0021:17/8,P0024:1/0,P0025:8/1,P0026:0/1,P0027:35/25,P0029:0/2,P0030:2/4|0|0',
  (SELECT string_agg(person_id || ':' || c || '/' || h, ',' ORDER BY person_id) FROM (SELECT person_id, count(*) FILTER (WHERE verdict = '数える') c, count(*) FILTER (WHERE verdict = '保留') h FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND activity_id BETWEEN 'AC008280' AND 'AC008708' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id >= 'AC008280') || '|' ||
  (SELECT count(*) FROM activity a WHERE NOT EXISTS (SELECT 1 FROM activity_report r WHERE r.activity_id = a.id))
UNION ALL SELECT 'B54：日ごとに分けた 25 の活動は 201 日になった（前の活動は 1 日分として残し、新しい活動 176。前からある報告 175 を付け替え、1 つの投稿が 2 日分を書いている物の報告 2 を足した）', '25|201|176|175|2',
  (SELECT count(*) || '|' || sum(days) FROM b54split) || '|' || (SELECT count(*) FROM activity WHERE id BETWEEN 'AC008709' AND 'AC008884') || '|' ||
  (SELECT count(*) FROM activity_report WHERE id <= 'AR012084' AND activity_id >= 'AC008709' AND activity_id <= 'AC008884') || '|' || (SELECT count(*) FROM activity_report WHERE id > 'AR012084' AND activity_id BETWEEN 'AC008709' AND 'AC008884')
UNION ALL SELECT 'B54：日ごとに分けた活動は、どれも 1 日だけ・数える・その日の実施の報告があり・日の違う報告は 3 つ（前の案内 2 と祭りの準備の始まり 1）だけ', '201|201|201|201|AR004351,AR004647,AR005016',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE a.start_earliest = a.start_latest AND a.end_earliest = a.start_earliest AND a.end_latest = a.start_earliest AND a.start_text IS NULL AND a.end_text IS NULL) || '|' ||
          count(*) FILTER (WHERE j.verdict = '数える') || '|' || count(*) FILTER (WHERE EXISTS (SELECT 1 FROM activity_report r WHERE r.activity_id = a.id AND r.report_type = '実施報告' AND (r.event_on = a.start_earliest OR r.event_on IS NULL)))
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' WHERE a.id IN (SELECT ac FROM b54split) OR a.id BETWEEN 'AC008709' AND 'AC008884') || '|' ||
  (SELECT string_agg(r.id, ',' ORDER BY r.id) FROM activity_report r JOIN activity a ON a.id = r.activity_id WHERE (a.id IN (SELECT ac FROM b54split) OR a.id BETWEEN 'AC008709' AND 'AC008884') AND r.event_on <> a.start_earliest)
UNION ALL SELECT 'B54：同じ人のラジオ体操で数えた活動は、日の決まった物が 1 日に 1 件だけ（講習会・総会・新年会・祝賀会を除く）・P0005 は 214 日', '0|214|214',
  (SELECT count(*) FROM (SELECT j.person_id, a.start_earliest FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' AND j.verdict = '数える'
     WHERE a.title LIKE '%ラジオ体操%' AND a.title !~ '講習会|総会|新年会|祝賀|指導者' AND a.start_earliest = a.start_latest GROUP BY 1, 2 HAVING count(*) > 1) x) || '|' ||
  (SELECT count(*) || '|' || count(DISTINCT a.start_earliest) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' AND j.verdict = '数える' AND j.person_id = 'P0005' WHERE a.title LIKE '%ラジオ体操%')
UNION ALL SELECT 'B54：街頭活動・消防団・清掃・見守り・夜警・ラジオ体操・花壇の活動（数える・保留）に、日の違う実施の報告が 2 日分以上付いた物は、分けないと決めた物だけ（理由は MERGE_REPORT §98-3）', 'AC001463,AC008388',
  (SELECT coalesce(string_agg(id, ',' ORDER BY id), '') FROM (SELECT a.id FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' AND j.verdict IN ('数える', '保留') JOIN activity_report r ON r.activity_id = a.id AND r.report_type = '実施報告' AND r.event_on IS NOT NULL
     WHERE a.kind IN ('街頭活動', '消防団', '地域清掃') OR a.title ~ 'ラジオ体操|夜警|パトロール|見守り|花壇|花守' GROUP BY a.id HAVING count(DISTINCT r.event_on) > 1) x)
UNION ALL SELECT 'B54：前からある活動の付け直し（地域で会って意見や相談を聞いた物 5・会場の記載が無いラジオ体操 2・まとめた記録だったラジオ体操 2 を 数える に。地域を回った日の無い物 1 を 保留 に）',
  'AC002443:数える,AC002749:数える,AC002784:数える,AC002946:数える,AC003140:数える,AC003141:数える,AC003142:数える,AC003807:数える,AC004684:数える,AC005858:保留',
  (SELECT string_agg(activity_id || ':' || verdict, ',' ORDER BY activity_id) FROM activity_judgment WHERE rubric_version_id = 'RV0010' AND activity_id IN ('AC002443', 'AC002749', 'AC002784', 'AC002946', 'AC003140', 'AC003141', 'AC003142', 'AC003807', 'AC004684', 'AC005858'))
UNION ALL SELECT 'B54：マンションの管理組合の総会・理事会・住民の会議 10 は 地域の会議 で 数える（P0009 3・P0013 7）・住まいの場所は書いていない・地域や団体の集まりの文の保留と数えないは無い', 'P0009:3,P0013:7|10|0|0',
  (SELECT string_agg(person_id || ':' || n, ',' ORDER BY person_id) FROM (SELECT j.person_id, count(*) n FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' WHERE a.title ~ 'マンションの(管理組合|大規模修繕)' GROUP BY 1) x) || '|' ||
  (SELECT count(*) FILTER (WHERE a.kind = '地域の会議' AND j.verdict = '数える') || '|' || count(*) FILTER (WHERE a.title LIKE '住まい%' AND a.place IS NOT NULL) || '|' || count(*) FILTER (WHERE j.verdict IN ('保留', '数えない'))
     FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' WHERE a.title ~ 'マンションの(管理組合|大規模修繕)')
UNION ALL SELECT 'B54：P0003 の 地域の人からの意見・相談の聞き取り 13（候補の 12 と 2024-03-27）は 来訪・面会など で 数える', '13|13',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE a.kind = 'その他' AND j.verdict = '数える' AND j.reason LIKE '来訪・面会・打合せ・意見交換・聞き取りなどのため、件数に含めています。%') FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010'
    WHERE a.id BETWEEN 'AC008280' AND 'AC008708' AND j.person_id = 'P0003' AND a.title ~ '^(地域の人からの意見の聞き取り|地域での相談の聞き取り|意見の聞き取り)')
UNION ALL SELECT 'B54：足した報告 463 は、出典が X の投稿・人の X のアカウント・投稿の日が同じ・本文（priv.report_body）あり・この回より前に集めた物（12-31 15:17 の回まで）', '463|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE s.publisher <> 'X' OR s.url NOT LIKE 'https://x.com/%/status/%' OR s.published_latest <> r.posted_on OR s.retrieved_on > DATE '2026-12-31'
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))
     FROM activity_report r JOIN source s ON s.id = r.source_id WHERE r.id BETWEEN 'AR012085' AND 'AR012547')
UNION ALL SELECT 'B54：X の投稿の URL の出典は重ならない・X の範囲は増やしていない（取得範囲の最後の番号）・数え方の版は第8版のまま', '0|MC0620|RV0010',
  (SELECT count(*) FROM (SELECT url FROM source WHERE url ~ '^https://x\.com/[^/]+/status/' GROUP BY url HAVING count(*) > 1) x) || '|' || (SELECT max(id) FROM media_collection WHERE collected_on <= DATE '2026-12-31') || '|' ||
  (SELECT string_agg(id, ',') FROM rubric_version v WHERE rubric_id = 'RB0001' AND NOT EXISTS (SELECT 1 FROM rubric_version w WHERE w.supersedes_id = v.id))
UNION ALL SELECT 'B54：訂正の記録 2（P0005 のラジオ体操 3件→129件・ほかの 7 人の 22件→72件）', 'CO0010:person:P0005:3件（うち1件は保留）:129件,CO0011:activity:AC001385:22件（うち1件は保留）:72件',
  (SELECT string_agg(id || ':' || target_table || ':' || target_id || ':' || old_value || ':' || new_value, ',' ORDER BY id) FROM correction WHERE id >= 'CO0010');

-- =====================================================================
-- 2-80. B55（X の 2027-01-01 12:17 の取得：24 人の新しいポスト、定期の回。21 人が届いた。**年をまたぐ初めての回**。data/staging/B55・fixes_B55_20270101.csv・MERGE_REPORT §99）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008885〜AC008891（数える 6・保留 1。2027 年は 4）・報告 AR012548〜AR012554・出典 S014404〜S014431（範囲 21・投稿 7）・取得範囲 MC0621〜MC0641・2027-01 の月ごとの数（9 アカウント）
--   P0001・P0012 は一覧の途中で切れたが、前に読み切った回の一覧の先頭から、読めた所まで抜けが無いことを確かめた（取り切った にした）。P0003・P0011・P0013 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B55：新しい活動 7 の人・始めの日・終わりの日・種類・第8版の判定・ほかの版の判定は無い',
  'AC008885:P0009:2027-01-01〜2027-01-01:消防団:数える,AC008886:P0012:2027-01-01〜2027-01-01:祭り・地域行事:保留,AC008887:P0014:2026-11-01〜2026-11-30:祭り・地域行事:数える,AC008888:P0025:2027-01-01〜2027-01-01:消防団:数える,AC008889:P0027:2026-12-31〜2026-12-31:祭り・地域行事:数える,AC008890:P0027:2027-01-01〜2027-01-01:祭り・地域行事:数える,AC008891:P0029:2026-12-31〜2026-12-31:消防団:数える|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || '〜' || a.end_latest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008885' AND 'AC008891') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008885' AND 'AC008891')
UNION ALL SELECT 'B55：年をまたぐ夜（2026-12-31〜2027-01-01）の消防団の警戒は、同じ人に 2 件ない（P0009・P0025 は 2027-01-01、P0029 は 2026-12-31）', 'P0009:2027-01-01,P0025:2027-01-01,P0029:2026-12-31',
  (SELECT string_agg(j.person_id || ':' || a.start_earliest, ',' ORDER BY j.person_id, a.start_earliest) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010'
    WHERE a.kind = '消防団' AND a.start_earliest BETWEEN DATE '2026-12-31' AND DATE '2027-01-01')
UNION ALL SELECT 'B55：2027 年が年ごとの集計（v_activity_count）に出る。取得した日より後の日の、数える活動は無い・人ごとの年ごとの数の和が判定の数と同じ（違う人の数）', '2027|0|0',
  (SELECT max(year) FROM v_activity_count WHERE rubric_version_id = 'RV0010') || '|' ||
  (SELECT count(*) FROM activity a JOIN activity_judgment j ON j.activity_id = a.id AND j.rubric_version_id = 'RV0010' AND j.verdict = '数える'
    WHERE coalesce(a.start_earliest, a.start_latest) > (SELECT max(retrieved_on) FROM source)) || '|' ||
  (SELECT count(*) FROM (SELECT person_id, verdict, sum(n) AS n FROM v_activity_count WHERE rubric_version_id = 'RV0010' GROUP BY 1, 2) y
     FULL JOIN (SELECT person_id, verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = 'RV0010' GROUP BY 1, 2) t USING (person_id, verdict) WHERE y.n IS DISTINCT FROM t.n)
UNION ALL SELECT 'B55：X の投稿の報告 7 は、出典が X の投稿（2027-01-01 に確認）・人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日（日本時間）と出典の日が同じ・投稿の日時が回の間。この回の間の X の投稿の報告はほかに無い',
  'P0009:1,P0012:1,P0014:1,P0025:1,P0027:2,P0029:1|0|7',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) FROM (
     SELECT r.person_id, count(*) AS n,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.via <> 'API' OR s.retrieved_on <> DATE '2027-01-01' OR s.url NOT LIKE 'https://x.com/%/status/%'
                               OR r.posted_at < TIMESTAMPTZ '2026-12-31 12:17+09' OR r.posted_at > TIMESTAMPTZ '2027-01-01 12:17+09'
                               OR r.posted_on <> (r.posted_at AT TIME ZONE 'Asia/Tokyo')::date OR s.published_latest <> r.posted_on
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012548' AND 'AR012554' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report WHERE media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0621' AND 'MC0641')
      AND posted_at >= TIMESTAMPTZ '2026-12-31 15:18+09' AND posted_at < TIMESTAMPTZ '2027-01-01 12:18+09')
UNION ALL SELECT 'B55：取得範囲 MC0621〜MC0641 は 21 アカウントに 1 行ずつ（取り切った・2026-12-31〜2027-01-01）・前の回の終わりの日時から始まる（12:17 からは前の回に届かなかった 6 人だけ）・終わりはどれも 12:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '21|21|21|21|21|MA0038,MA0067,MA0087,MA0099,MA0110,MA0121|21|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = DATE '2026-12-31' AND to_date = DATE '2027-01-01' AND collected_on = DATE '2027-01-01') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0621' AND 'MC0641') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) || '|' ||
          count(*) FILTER (WHERE r.lo IN ('2026-12-31 12:17', '2026-12-31 15:17') AND r.hi = '2027-01-01 12:17') || '|' ||
          string_agg(r.media_account_id, ',' ORDER BY r.media_account_id) FILTER (WHERE r.lo = '2026-12-31 12:17') FROM xrun r WHERE r.id BETWEEN 'MC0621' AND 'MC0641') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0621' AND 'MC0641')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B55：この回に届かなかった 3 人（P0003・P0011・P0013）には、この回の取得範囲の行が無い（その前の最後の行は 12-31 15:17 まで）', '0|3',
  (SELECT count(*) FROM media_collection WHERE media_account_id IN ('MA0055', 'MA0043', 'MA0031') AND id BETWEEN 'MC0621' AND 'MC0641') || '|' ||
  (SELECT count(*) FROM (SELECT DISTINCT ON (media_account_id) note FROM media_collection WHERE media_account_id IN ('MA0055', 'MA0043', 'MA0031') AND id <= 'MC0641' ORDER BY media_account_id, id DESC) z WHERE note LIKE '%〜2026-12-31 15:17 の投稿%')
UNION ALL SELECT 'B55：月をまたいだ回の後の月ごとの数。2026-12 の 一部 は、2027 年まで読んだ回の無いアカウントだけ・2027-01 の行は投稿のある 9 アカウントに 7 種類ずつ、確認した範囲・合計と、アカウントの読んだ範囲の注が、取得範囲の行から出した値と同じ・この回の本人の投稿 42・リポスト 1 は 43（読み直しで重なった P0027 の 1 は足していない）',
  '0|9|9|9|20|21|43|MA0002:8,MA0067:2,MA0073:1,MA0099:7,MA0106:10,MA0110:1,MA0119:6,MA0121:1,MA0129:5,MA0134:2',
  (SELECT count(*) FROM media_monthly mm WHERE mm.month = '2026-12'
      AND mm.is_partial <> NOT EXISTS (SELECT 1 FROM xrun o WHERE o.media_account_id = mm.media_account_id AND o.to_date >= DATE '2027-01-01')) || '|' ||
  (SELECT count(*) || '|' || count(*) FILTER (WHERE ok) || '|' || count(*) FILTER (WHERE total_ok) FROM xrun_month WHERE run_id BETWEEN 'MC0621' AND 'MC0641') || '|' ||
  (SELECT count(*) FILTER (WHERE ok) || '|' || count(*) FROM xrun_note WHERE run_id BETWEEN 'MC0621' AND 'MC0641') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0621' AND 'MC0641')
UNION ALL SELECT 'B55：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008885' AND 'AC008891'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008885' AND 'AC008891'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012548' AND 'AR012554') t(x));

-- =====================================================================
-- 2-81. B56（X の 2027-01-01 15:17 の取得：24 人の新しいポスト、定期の回。23 人の範囲を進めた。年越し・元日の漏れの 4 件も。data/staging/B56・fixes_B56_20270101.csv・MERGE_REPORT §100）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008892〜AC008902（数える 8・保留 3。定期の分 7・年越しと元日の漏れ 4）・報告 AR012555〜AR012566（前からある AC008259 に 1）・出典 S014432〜S014463（範囲 23・投稿 9）・取得範囲 MC0642〜MC0664・2027-01 の月ごとの数（2 アカウントを足し、9 アカウントを直した）
--   P0012・P0026 は一覧の途中で切れたが、前に読み切った回の一覧の先頭から、読めた所まで抜けが無いことを確かめた（取り切った にした）。P0013 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B56：新しい活動 11 の人・始めの日・終わりの日・種類・第8版の判定・ほかの版の判定は無い',
  'AC008892:P0003:2026-12-31〜2026-12-31:その他:保留,AC008893:P0003:2026-12-31〜2026-12-31:街頭活動:数える,AC008894:P0003:2027-01-01〜2027-01-01:その他:数える,AC008895:P0003:2027-01-01〜2027-01-01:祭り・地域行事:数える,AC008896:P0003:2027-01-01〜2027-01-01:祭り・地域行事:数える,AC008897:P0003:2024-01-01〜2024-01-01:祭り・地域行事:数える,AC008898:P0009:2027-01-01〜2027-01-01:祭り・地域行事:数える,AC008899:P0012:2025-01-01〜2025-01-01:祭り・地域行事:保留,AC008900:P0016:2027-01-01〜2027-01-01:街頭活動:数える,AC008901:P0027:2025-01-01〜2025-01-01:祭り・地域行事:保留,AC008902:P0027:2026-01-01〜2026-01-01:祭り・地域行事:数える|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || a.start_earliest || '〜' || a.end_latest || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008892' AND 'AC008902') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008892' AND 'AC008902')
UNION ALL SELECT 'B56：元日の同じ形の活動は、年が違っても同じ判定（P0003 の崇敬会の特別参拝 4 年・町会の賀詞交歓会 4 年は 数える、P0012 の鉄砲洲稲荷神社の初詣 4 年は 保留、P0027 の十思公園の除夜の鐘は、来場と読める 2 年が 数える・読めない 1 年が 保留）',
  '崇敬会 2024:数える 2025:数える 2026:数える 2027:数える|賀詞 2024:数える 2025:数える 2026:数える 2027:数える|初詣 2024:保留 2025:保留 2026:保留 2027:保留|鐘 2025:保留 2026:数える 2027:数える',
  (SELECT string_agg(g || ' ' || v, '|' ORDER BY o) FROM (
     SELECT w.o, w.g, string_agg(extract(year FROM a.start_earliest) || ':' || j.verdict, ' ' ORDER BY a.start_earliest) AS v
       FROM (VALUES (1, '崇敬会', 'P0003', '神田明神崇敬会の特別参拝%'), (2, '賀詞', 'P0003', '浜町二丁目西部町会%賀詞交歓会%'), (3, '初詣', 'P0012', '初詣（鉄砲洲稲荷神社）%'), (4, '鐘', 'P0027', '除夜の鐘%十思公園')) w(o, g, pid, pat)
       JOIN activity_judgment j ON j.person_id = w.pid AND j.rubric_version_id = 'RV0010' JOIN activity a ON a.id = j.activity_id AND a.title LIKE w.pat
      WHERE a.start_earliest BETWEEN DATE '2023-12-31' AND DATE '2027-01-01' GROUP BY 1, 2) t)
UNION ALL SELECT 'B56：前からある活動に足した報告は AC008259（元徳神社の清掃2026-12-31）の 1 つ。報告は 2 つ、判定は 数える のまま。12-31 の同じ投稿は 2 つの活動の報告になっている（1 本に 2 つの活動）', 'AR012555|2|数える|AC008259,AC008892',
  (SELECT string_agg(r.id, ',' ORDER BY r.id) FROM activity_report r WHERE r.id BETWEEN 'AR012555' AND 'AR012566' AND r.activity_id < 'AC008892') || '|' ||
  (SELECT count(*) FROM activity_report WHERE activity_id = 'AC008259') || '|' || (SELECT verdict FROM activity_judgment WHERE activity_id = 'AC008259' AND rubric_version_id = 'RV0010') || '|' ||
  (SELECT string_agg(r.activity_id, ',' ORDER BY r.activity_id) FROM activity_report r JOIN source s ON s.id = r.source_id WHERE s.url = 'https://x.com/kamiya_chuo/status/2138565748826251501')
UNION ALL SELECT 'B56：X の投稿の報告 12 は、人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日（日本時間）と出典の日が同じ。この回の投稿 8 は 2027-01-01 に確認・投稿の日時が回の間、前に集めた投稿 4 は回の前。この回の間の X の投稿の報告はほかに無い',
  'P0003:7,P0009:1,P0012:1,P0016:1,P0027:2|0|8|4|8',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) || '|' || sum(x.cur) || '|' || sum(x.old) FROM (
     SELECT r.person_id, count(*) AS n, count(*) FILTER (WHERE r.posted_at >= TIMESTAMPTZ '2026-12-31 15:17+09' AND s.retrieved_on = DATE '2027-01-01') AS cur, count(*) FILTER (WHERE r.posted_at < TIMESTAMPTZ '2026-01-02 00:00+09' AND s.retrieved_on < DATE '2026-12-31') AS old,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.url NOT LIKE 'https://x.com/%/status/%' OR r.posted_at > TIMESTAMPTZ '2027-01-01 15:17+09'
                               OR r.posted_on <> (r.posted_at AT TIME ZONE 'Asia/Tokyo')::date OR s.published_latest <> r.posted_on
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012555' AND 'AR012566' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report r WHERE r.posted_at < TIMESTAMPTZ '2027-01-01 15:18+09' AND ((r.media_account_id IN ('MA0055', 'MA0043') AND r.posted_at >= TIMESTAMPTZ '2026-12-31 15:18+09')
      OR (r.media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0642' AND 'MC0664') AND r.posted_at >= TIMESTAMPTZ '2027-01-01 12:18+09')))
UNION ALL SELECT 'B56：取得範囲 MC0642〜MC0664 は 23 アカウントに 1 行ずつ（取り切った・2027-01-01 まで）・前の回の終わりの日時から始まる（12-31 15:17 からは前の回に届かなかった P0003・P0011 だけ）・終わりはどれも 1-01 15:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|23|MA0043,MA0055|23|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = CASE WHEN media_account_id IN ('MA0043', 'MA0055') THEN DATE '2026-12-31' ELSE DATE '2027-01-01' END AND to_date = DATE '2027-01-01' AND collected_on = DATE '2027-01-01') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0642' AND 'MC0664') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) || '|' ||
          count(*) FILTER (WHERE r.lo IN ('2026-12-31 15:17', '2027-01-01 12:17') AND r.hi = '2027-01-01 15:17') || '|' ||
          string_agg(r.media_account_id, ',' ORDER BY r.media_account_id) FILTER (WHERE r.lo = '2026-12-31 15:17') FROM xrun r WHERE r.id BETWEEN 'MC0642' AND 'MC0664') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0642' AND 'MC0664')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B56：この回に届かなかった P0013 には、この回の取得範囲の行が無い（その前の最後の行は 12-31 15:17 まで）', '0|1',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0031' AND id BETWEEN 'MC0642' AND 'MC0664') || '|' ||
  (SELECT count(*) FROM (SELECT DISTINCT ON (media_account_id) note FROM media_collection WHERE media_account_id = 'MA0031' AND id <= 'MC0664' ORDER BY media_account_id, id DESC) z WHERE note LIKE '%〜2026-12-31 15:17 の投稿%')
UNION ALL SELECT 'B56：月ごとの数。2026-12 が 一部 のままなのは、2027 年まで読んだ回の無いアカウントだけ・2027-01 の行と、アカウントの読んだ範囲の注が、取得範囲の行から出した値と同じ（範囲を注に書いていないのは前から MA0002 だけ）・この回の本人の投稿 10・リポスト 2 は 12（読み直しで重なった P0001 の 8・P0012 の 5 は足していない。前に集めた投稿の 4 も足していない）',
  '0|t|t|MA0002|12|MA0038:1,MA0055:5,MA0073:1,MA0099:2,MA0129:3',
  (SELECT count(*) FROM media_monthly mm WHERE mm.month = '2026-12'
      AND mm.is_partial <> NOT EXISTS (SELECT 1 FROM xrun o WHERE o.media_account_id = mm.media_account_id AND o.to_date >= DATE '2027-01-01')) || '|' ||
  (SELECT CASE WHEN bool_and(ok) THEN 't' ELSE 'f' END || '|' || CASE WHEN bool_and(total_ok) THEN 't' ELSE 'f' END FROM xrun_month WHERE run_id BETWEEN 'MC0642' AND 'MC0664') || '|' ||
  (SELECT string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE NOT ok) FROM xrun_note WHERE run_id BETWEEN 'MC0642' AND 'MC0664') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0642' AND 'MC0664')
UNION ALL SELECT 'B56：新しい活動の公開の文にかぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008892' AND 'AC008902'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008892' AND 'AC008902'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012555' AND 'AR012566') t(x));

-- =====================================================================
-- 2-82. B57（X の 2027-01-02 12:17 の取得：24 人の新しいポスト、定期の回。23 人の範囲を進めた。data/staging/B57・fixes_B57_20270102.csv・MERGE_REPORT §101）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008903〜AC008906（数える 3・保留 1）・報告 AR012567〜AR012573（前からある AC008896・AC008118・AC008888 に 1 つずつ）・出典 S014464〜S014492（範囲 23・投稿 6）・取得範囲 MC0665〜MC0687・2027-01 の月ごとの数（3 アカウントを足し、11 アカウントを直した）・MA0031 の 2026-12 を締めた
--   P0003・P0012 は一覧の途中で切れたが、前に読み切った回の一覧の先頭から、読めた所まで抜けが無いことを確かめた（取り切った にした）。P0014 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B57：新しい活動 4 の人・始めの日・終わりの日・種類・第8版の判定・ほかの版の判定は無い',
  'AC008903:P0003:2027-01-01〜2027-01-01:街頭活動:数える,AC008904:P0003:2027-01-02〜2027-01-02:祭り・地域行事:数える,AC008905:P0005:(なし)〜(なし):街頭活動:保留,AC008906:P0009:2027-01-01〜2027-01-01:祭り・地域行事:数える|0',
  (SELECT string_agg(j.activity_id || ':' || j.person_id || ':' || coalesce(a.start_earliest::text, '(なし)') || '〜' || coalesce(a.end_latest::text, '(なし)') || ':' || a.kind || ':' || j.verdict, ',' ORDER BY j.activity_id) FROM activity_judgment j
     JOIN activity a ON a.id = j.activity_id JOIN activity_participant p ON p.activity_id = j.activity_id AND p.person_id = j.person_id
    WHERE j.rubric_version_id = 'RV0010' AND j.activity_id BETWEEN 'AC008903' AND 'AC008906') || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE rubric_version_id <> 'RV0010' AND activity_id BETWEEN 'AC008903' AND 'AC008906')
UNION ALL SELECT 'B57：同じ形の活動は、年が違っても同じ判定（P0003 の元日の街頭 4 年・P0009 の元日の参拝と祈祷〈神田明神と浅草寺で 1 件ずつ。2026 年は B58 で分けた〉は 数える、P0005 の日の無い朝の見守り 4 は 保留）',
  '街頭 2024:数える 2025:数える 2026:数える 2027:数える|祈祷 2026:数える 2026:数える 2027:数える 2027:数える|見守り 2025:保留 2026:保留 2026:保留 2027:保留',
  (SELECT string_agg(g || ' ' || v, '|' ORDER BY o) FROM (
     SELECT w.o, w.g, string_agg(extract(year FROM coalesce(a.start_earliest, a.start_latest)) || ':' || j.verdict, ' ' ORDER BY coalesce(a.start_earliest, a.start_latest), a.id) AS v
       FROM (VALUES (1, '街頭', 'P0003', ARRAY['AC002585', 'AC002844', 'AC003166', 'AC008903']), (2, '祈祷', 'P0009', ARRAY['AC004659', 'AC008907', 'AC008898', 'AC008906']), (3, '見守り', 'P0005', ARRAY['AC003954', 'AC004018', 'AC004044', 'AC008905'])) w(o, g, pid, ids)
       JOIN activity a ON a.id = ANY (w.ids) JOIN activity_judgment j ON j.activity_id = a.id AND j.person_id = w.pid AND j.rubric_version_id = 'RV0010' GROUP BY 1, 2) t)
UNION ALL SELECT 'B57：前からある活動に足した報告は 3 つ（神田明神崇敬会の特別参拝・リトルトーキョーの勉強会・年始特別警戒）。どれも 続報 で、報告は 2 つずつ・判定は 数える のまま。P0005 の同じ投稿は 2 つの活動の報告になっている', 'AC008118:続報:2:数える,AC008888:続報:2:数える,AC008896:続報:2:数える|AC008118,AC008905',
  (SELECT string_agg(r.activity_id || ':' || r.report_type || ':' || (SELECT count(*) FROM activity_report x WHERE x.activity_id = r.activity_id) || ':' || (SELECT verdict FROM activity_judgment j WHERE j.activity_id = r.activity_id AND j.rubric_version_id = 'RV0010'), ',' ORDER BY r.activity_id)
     FROM activity_report r WHERE r.id BETWEEN 'AR012567' AND 'AR012573' AND r.activity_id < 'AC008903') || '|' ||
  (SELECT string_agg(r.activity_id, ',' ORDER BY r.activity_id) FROM activity_report r JOIN source s ON s.id = r.source_id WHERE s.url = 'https://x.com/kosakakazuki/status/2138937195742593449')
UNION ALL SELECT 'B57：X の投稿の報告 7 は、人の使用中の X のアカウント・本文（priv.report_body）あり・投稿の日（日本時間）と出典の日が同じ・2027-01-02 に確認・投稿の日時が回の間。この回の間の X の投稿の報告はほかに無い',
  'P0003:3,P0005:2,P0009:1,P0025:1|0|7|7',
  (SELECT string_agg(x.person_id || ':' || x.n, ',' ORDER BY x.person_id) || '|' || sum(x.bad) || '|' || sum(x.cur) FROM (
     SELECT r.person_id, count(*) AS n, count(*) FILTER (WHERE r.posted_at >= TIMESTAMPTZ '2027-01-01 15:17+09' AND s.retrieved_on = DATE '2027-01-02') AS cur,
            count(*) FILTER (WHERE s.publisher <> 'X' OR s.url NOT LIKE 'https://x.com/%/status/%' OR r.posted_at > TIMESTAMPTZ '2027-01-02 12:17+09'
                               OR r.posted_on <> (r.posted_at AT TIME ZONE 'Asia/Tokyo')::date OR s.published_latest <> r.posted_on
                               OR r.media_account_id IS DISTINCT FROM (SELECT m.id FROM media_account m WHERE m.person_id = r.person_id AND m.platform = 'x'
                                                                       AND m.state = '使用中' AND lower(m.handle) = lower(split_part(s.url, '/', 4)))
                               OR NOT EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id)) AS bad
       FROM activity_report r JOIN source s ON s.id = r.source_id
      WHERE r.id BETWEEN 'AR012567' AND 'AR012573' GROUP BY r.person_id) x) || '|' ||
  (SELECT count(*) FROM activity_report r WHERE r.posted_at < TIMESTAMPTZ '2027-01-02 12:18+09' AND ((r.media_account_id = 'MA0031' AND r.posted_at >= TIMESTAMPTZ '2026-12-31 15:18+09')
      OR (r.media_account_id IN (SELECT media_account_id FROM xrun WHERE id BETWEEN 'MC0665' AND 'MC0687') AND r.posted_at >= TIMESTAMPTZ '2027-01-01 15:18+09')))
UNION ALL SELECT 'B57：取得範囲 MC0665〜MC0687 は 23 アカウントに 1 行ずつ（取り切った・2027-01-02 まで）・前の回の終わりの日時から始まる（12-31 15:17 からは前の 2 回に届かなかった P0013 だけ）・終わりはどれも 1-02 12:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|23|MA0031|23|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = CASE WHEN media_account_id = 'MA0031' THEN DATE '2026-12-31' ELSE DATE '2027-01-01' END AND to_date = DATE '2027-01-02' AND collected_on = DATE '2027-01-02') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0665' AND 'MC0687') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) || '|' ||
          count(*) FILTER (WHERE r.lo IN ('2026-12-31 15:17', '2027-01-01 15:17') AND r.hi = '2027-01-02 12:17') || '|' ||
          string_agg(r.media_account_id, ',' ORDER BY r.media_account_id) FILTER (WHERE r.lo = '2026-12-31 15:17') FROM xrun r WHERE r.id BETWEEN 'MC0665' AND 'MC0687') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0665' AND 'MC0687')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B57：この回に届かなかった P0014 には、この回の取得範囲の行が無い（その前の最後の行は 1-01 15:17 まで）', '0|1',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0134' AND id BETWEEN 'MC0665' AND 'MC0687') || '|' ||
  (SELECT count(*) FROM (SELECT DISTINCT ON (media_account_id) note FROM media_collection WHERE media_account_id = 'MA0134' AND id <= 'MC0687' ORDER BY media_account_id, id DESC) z WHERE note LIKE '%〜2027-01-01 15:17 の投稿%')
UNION ALL SELECT 'B57：月ごとの数。2026-12 が 一部 のままのアカウントは無い・2027-01 の行と、アカウントの読んだ範囲の注が、取得範囲の行から出した値と同じ（範囲を注に書いていないのは前から MA0002 だけ）・この回の本人の投稿 28・リポスト 4 は 32（読み直しで重なった P0012 の 8 は足していない）',
  '0|t|t|MA0002|32|MA0002:9,MA0015:2,MA0027:1,MA0031:1,MA0055:4,MA0073:1,MA0083:1,MA0099:4,MA0106:5,MA0119:3,MA0129:1',
  (SELECT count(*) FROM media_monthly WHERE month = '2026-12' AND is_partial) || '|' ||
  (SELECT CASE WHEN bool_and(ok) THEN 't' ELSE 'f' END || '|' || CASE WHEN bool_and(total_ok) THEN 't' ELSE 'f' END FROM xrun_month WHERE run_id BETWEEN 'MC0665' AND 'MC0687') || '|' ||
  (SELECT string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE NOT ok) FROM xrun_note WHERE run_id BETWEEN 'MC0665' AND 'MC0687') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0665' AND 'MC0687')
UNION ALL SELECT 'B57：新しい活動と足した報告の公開の文に、かぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id BETWEEN 'AC008903' AND 'AC008906'
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id BETWEEN 'AC008903' AND 'AC008906'
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.id BETWEEN 'AR012567' AND 'AR012573') t(x));

-- =====================================================================
-- 2-83. B58（X の 2027-01-02 15:17 の取得：24 人の新しいポスト、定期の回。23 人の範囲を進めた。と、P0009 の 2026 年の元日の参拝を会ごとに分けた直し。data/staging/B58・fixes_B58_20270102.csv・MERGE_REPORT §102）の確かめ。判定は第8版（RV0010）だけ
--   新しい活動 AC008907（数える 1。AC004659 から分けた浅草寺の参拝）・報告 AR012574・出典 S014493〜S014515（範囲 23。投稿の出典は前からある行）・取得範囲 MC0688〜MC0710・2027-01 の月ごとの数（1 アカウントを足し、13 アカウントを直した）
--   この回の新しい本人の投稿 4 に、活動の記載は無い。P0001・P0004 は一覧の途中で切れたが、前の回の一覧の先頭から、読めた所まで抜けが無いことを確かめた（取り切った にした）。P0012 は読めなかったので行が無い
-- =====================================================================
INSERT INTO chk (name, expected, actual)
SELECT 'B58：P0009 の元日の参拝・祈祷は、2026 年も 2027 年も会ごとに 1 件（神田明神・浅草寺）。どれも第8版で 数える・参加',
  'AC004659:2026-01-01:神田明神:数える:参加,AC008907:2026-01-01:浅草寺:数える:参加,AC008898:2027-01-01:神田明神:数える:参加,AC008906:2027-01-01:浅草寺:数える:参加',
  (SELECT string_agg(a.id || ':' || a.start_earliest || ':' || a.place || ':' || j.verdict || ':' || p.role, ',' ORDER BY a.start_earliest, a.place DESC) FROM activity a
     JOIN activity_judgment j ON j.activity_id = a.id AND j.person_id = 'P0009' AND j.rubric_version_id = 'RV0010' JOIN activity_participant p ON p.activity_id = a.id AND p.person_id = 'P0009'
    WHERE a.start_earliest IN (DATE '2026-01-01', DATE '2027-01-01') AND a.kind = '祭り・地域行事')
UNION ALL SELECT 'B58：分けた 2 件は同じ投稿の報告を 1 つずつ持つ（出典は前からある 1 行・本文あり・投稿の日は 2026-01-01）。活動の文は自分の参拝先だけを書く・新しい活動にほかの版の判定は無い・AC004659 の前の版の判定は変えていない',
  'AC004659:AR006774:S007679:2026-01-01:t,AC008907:AR012574:S007679:2026-01-01:t|t|0|保留:4,数える:4',
  (SELECT string_agg(r.activity_id || ':' || r.id || ':' || r.source_id || ':' || r.posted_on || ':' || (EXISTS (SELECT 1 FROM priv.report_body b WHERE b.activity_report_id = r.id))::text::char(1), ',' ORDER BY r.id)
     FROM activity_report r WHERE r.activity_id IN ('AC004659', 'AC008907')) || '|' ||
  (SELECT bool_and(CASE a.id WHEN 'AC004659' THEN x LIKE '%神田明神%' AND x NOT LIKE '%浅草寺%' ELSE x LIKE '%浅草寺%' AND x NOT LIKE '%神田明神%' END)::text::char(1)
     FROM (SELECT a.id, concat_ws(' ', a.title, a.place, r.summary) AS x FROM activity a JOIN activity_report r ON r.activity_id = a.id WHERE a.id IN ('AC004659', 'AC008907')) a) || '|' ||
  (SELECT count(*) FROM activity_judgment WHERE activity_id = 'AC008907' AND rubric_version_id <> 'RV0010') || '|' ||
  (SELECT string_agg(verdict || ':' || n, ',' ORDER BY verdict) FROM (SELECT verdict, count(*) AS n FROM activity_judgment WHERE activity_id = 'AC004659' GROUP BY 1) v)
UNION ALL SELECT 'B58：この回の間（1-02 12:18〜15:17。P0014 は 1-01 15:18 から）の X の投稿の報告は無い（新しい投稿 4 に活動の記載が無い）', '0',
  (SELECT count(*)::text FROM activity_report r JOIN xrun x ON x.media_account_id = r.media_account_id AND x.id BETWEEN 'MC0688' AND 'MC0710'
    WHERE r.posted_at > (x.lo || '+09')::timestamptz + interval '1 minute' AND r.posted_at < TIMESTAMPTZ '2027-01-02 15:18+09')
UNION ALL SELECT 'B58：取得範囲 MC0688〜MC0710 は 23 アカウントに 1 行ずつ（取り切った・2027-01-02 まで）・前の回の終わりの日時から始まる（1-01 15:17 からは前の回に届かなかった P0014 だけ）・終わりはどれも 1-02 15:17・題と注は決まった形だけ・X の投稿の URL の出典は重ならない',
  '23|23|23|23|23|MA0134|23|0|0',
  (SELECT count(*) || '|' || count(*) FILTER (WHERE completeness = '取り切った' AND method = 'API' AND from_date = CASE WHEN media_account_id = 'MA0134' THEN DATE '2027-01-01' ELSE DATE '2027-01-02' END AND to_date = DATE '2027-01-02' AND collected_on = DATE '2027-01-02') || '|' ||
          count(DISTINCT media_account_id) FROM media_collection WHERE id BETWEEN 'MC0688' AND 'MC0710') || '|' ||
  (SELECT count(*) FILTER (WHERE r.lo = (SELECT o.hi FROM xrun o WHERE o.media_account_id = r.media_account_id AND o.id < r.id ORDER BY o.id DESC LIMIT 1)) || '|' ||
          count(*) FILTER (WHERE r.lo IN ('2027-01-01 15:17', '2027-01-02 12:17') AND r.hi = '2027-01-02 15:17') || '|' ||
          string_agg(r.media_account_id, ',' ORDER BY r.media_account_id) FILTER (WHERE r.lo = '2027-01-01 15:17') FROM xrun r WHERE r.id BETWEEN 'MC0688' AND 'MC0710') || '|' ||
  (SELECT count(*) || '|' ||
          count(*) FILTER (WHERE title !~ '^X のプロフィールの投稿と返信の一覧（[A-Za-z0-9_]+、[0-9-]{10}〜[0-9-]{10}）$'
                             OR note !~ '^[0-9-]{10} [0-9:]{5} から [0-9-]{10} [0-9:]{5} までの本人の投稿・返信・リポストを、新しい方から確認した。この期間の本人の投稿は [0-9]+ 件(、リポストは [0-9]+ 件（リポストの日時は一覧の並びから定めた）)?$')
     FROM source WHERE id IN (SELECT source_id FROM media_collection WHERE id BETWEEN 'MC0688' AND 'MC0710')) || '|' ||
  (SELECT count(*) FROM (SELECT url FROM source WHERE url LIKE 'https://x.com/%/status/%' GROUP BY url HAVING count(*) > 1) d)
UNION ALL SELECT 'B58：この回に届かなかった P0012 には、この回の取得範囲の行が無い（その前の最後の行は 1-02 12:17 まで）', '0|1',
  (SELECT count(*) FROM media_collection WHERE media_account_id = 'MA0129' AND id BETWEEN 'MC0688' AND 'MC0710') || '|' ||
  (SELECT count(*) FROM (SELECT DISTINCT ON (media_account_id) note FROM media_collection WHERE media_account_id = 'MA0129' AND id <= 'MC0710' ORDER BY media_account_id, id DESC) z WHERE note LIKE '%〜2027-01-02 12:17 の投稿%')
UNION ALL SELECT 'B58：月ごとの数。2027-01 の行と、アカウントの読んだ範囲の注が、取得範囲の行から出した値と同じ（範囲を注に書いていないのは前から MA0002 だけ）・この回の本人の投稿 4・リポスト 3 は 7（読み直しで重なった P0003 の 4 と、2 つの回に同じ物がある P0011 の 1 は足していない）',
  't|t|MA0002|7|MA0015:1,MA0043:4,MA0055:1,MA0106:1',
  (SELECT CASE WHEN bool_and(ok) THEN 't' ELSE 'f' END || '|' || CASE WHEN bool_and(total_ok) THEN 't' ELSE 'f' END FROM xrun_month WHERE run_id BETWEEN 'MC0688' AND 'MC0710') || '|' ||
  (SELECT string_agg(media_account_id, ',' ORDER BY media_account_id) FILTER (WHERE NOT ok) FROM xrun_note WHERE run_id BETWEEN 'MC0688' AND 'MC0710') || '|' ||
  (SELECT sum(n) || '|' || string_agg(media_account_id || ':' || n, ',' ORDER BY media_account_id) FILTER (WHERE n > 0) FROM xrun WHERE id BETWEEN 'MC0688' AND 'MC0710')
UNION ALL SELECT 'B58：分けた 2 件の公開の文に、かぎかっこ・@・取り方の言葉・連絡先・URL が無い', '0|0|0',
  (SELECT count(*) FILTER (WHERE x ~ '[「」『』@＠]') || '|' || count(*) FILTER (WHERE x ~ '取得|手元|検索|ログイン|ブラウザ|区間|画面|さかのぼ|読み取|保存(?!会)') || '|' ||
          count(*) FILTER (WHERE x ~* 'https?://|www\.|[0-9]{2,4}-[0-9]{2,4}-[0-9]{4}([^0-9]|$)')
     FROM (SELECT concat_ws(' ', a.title, a.place, a.start_text, a.end_text, a.note) FROM activity a WHERE a.id IN ('AC004659', 'AC008907')
           UNION ALL SELECT j.reason FROM activity_judgment j WHERE j.activity_id IN ('AC004659', 'AC008907')
           UNION ALL SELECT concat_ws(' ', p.self_framing, p.note) FROM activity_participant p WHERE p.activity_id IN ('AC004659', 'AC008907')
           UNION ALL SELECT concat_ws(' ', r.summary, r.note) FROM activity_report r WHERE r.activity_id IN ('AC004659', 'AC008907')) t(x));

-- =====================================================================
-- 3. 試しの行で確かめる（最後に ROLLBACK）
-- =====================================================================
-- 3-1 会派の境目に議決がある（2024-12-05。かがやき中央を離れたのは 12/4 か 12/6）
--     候補の会派 O0002・O0003 がそろって賛成 → 「賛成（会派は不確定）」
--     割れる → 「不明（候補の会派で賛否が分かれる…）」
INSERT INTO bill (id, session_id, kind, title, source_id) VALUES
  ('B900001', 'SS0011', 'その他', '試し：境目の議決（そろう）', 'S000020'),
  ('B900002', 'SS0011', 'その他', '試し：境目の議決（割れる）', 'S000020');
INSERT INTO decision (id, bill_id, decided_earliest, decided_latest, result, is_unanimous, source_id) VALUES
  ('D900001', 'B900001', '2024-12-05', '2024-12-05', '原案可決', FALSE, 'S000020'),
  ('D900002', 'B900002', '2024-12-05', '2024-12-05', '原案可決', FALSE, 'S000020');
INSERT INTO faction_vote (id, decision_id, org_id, label_at_time, choice, source_id) VALUES
  ('FV900001', 'D900001', 'O0002', 'かがやき中央', '賛成', 'S000020'),
  ('FV900002', 'D900001', 'O0003', 'あたらしい中央', '賛成', 'S000020'),
  ('FV900003', 'D900002', 'O0002', 'かがやき中央', '賛成', 'S000020'),
  ('FV900004', 'D900002', 'O0003', 'あたらしい中央', '反対', 'S000020');

-- 3-2 全会一致の議決（2024-12-03 の本会議）。出席の記録が無い → 「全会一致（出席未確認）」
--     出席の記録を入れる → 「賛成」
INSERT INTO meeting (id, session_id, held_on, body_kind, name, source_id) VALUES
  ('M9001', 'SS0011', '2024-12-03', '本会議', '試し：本会議', 'S000020');
INSERT INTO bill (id, session_id, kind, title, source_id) VALUES
  ('B900003', 'SS0011', 'その他', '試し：全会一致', 'S000020');
INSERT INTO decision (id, bill_id, meeting_id, decided_earliest, decided_latest, result, is_unanimous, source_id) VALUES
  ('D900003', 'B900003', 'M9001', '2024-12-03', '2024-12-03', '原案可決', TRUE, 'S000020');

INSERT INTO chk (name, expected, actual)
SELECT '試し 境目・そろう', '不確定|賛成|賛成（会派は不確定）|{O0002,O0003}',
  (SELECT certainty || '|' || choice || '|' || display_text || '|' || candidate_org_ids::text
     FROM v_person_vote WHERE decision_id = 'D900001' AND person_id = 'P0001')
UNION ALL SELECT '試し 境目・割れる', '不確定|(空)|不明（候補の会派で賛否が分かれる、または記録が無い）',
  (SELECT certainty || '|' || COALESCE(choice, '(空)') || '|' || display_text
     FROM v_person_vote WHERE decision_id = 'D900002' AND person_id = 'P0001')
UNION ALL SELECT '試し 境目は未確認の一覧に出る', '2',
  (SELECT count(*)::text FROM v_vote_uncertain WHERE decision_id IN ('D900001', 'D900002'))
UNION ALL SELECT '試し 全会一致・出席未確認', '(空)|全会一致（出席未確認）',
  (SELECT COALESCE(choice, '(空)') || '|' || display_text FROM v_person_vote WHERE decision_id = 'D900003' AND person_id = 'P0001');

-- 記録が導出に勝つ（05 §14 #17）：割れた議決に会議録の記録を入れる → 1行だけ・記録の賛否。未確認の一覧からも消える
INSERT INTO person_vote (id, decision_id, person_id, choice, basis, source_id) VALUES
  ('PV900001', 'D900002', 'P0001', '反対', '公式記録（個人名）', 'S000020');
INSERT INTO chk (name, expected, actual)
SELECT '試し 記録が導出に勝つ（1行・記録の賛否・未確認の一覧に出ない）', '1|反対|公式記録（個人名）|0',
  (SELECT count(*) || '|' || max(display_text) || '|' || max(basis) FROM v_person_vote WHERE decision_id = 'D900002' AND person_id = 'P0001')
  || '|' || (SELECT count(*) FROM v_vote_uncertain WHERE decision_id = 'D900002');

INSERT INTO meeting_attendance (id, meeting_id, person_id, status, source_id) VALUES
  ('AT900001', 'M9001', 'P0001', '出席', 'S000020');
INSERT INTO chk (name, expected, actual)
SELECT '試し 全会一致・出席あり', '賛成|全会一致（出席確認）',
  (SELECT choice || '|' || derived_from FROM v_person_vote WHERE decision_id = 'D900003' AND person_id = 'P0001');

UPDATE meeting_attendance SET status = '欠席' WHERE id = 'AT900001';
INSERT INTO chk (name, expected, actual)
SELECT '試し 全会一致・欠席', '欠席|全会一致（欠席）',
  (SELECT choice || '|' || derived_from FROM v_person_vote WHERE decision_id = 'D900003' AND person_id = 'P0001');

-- 3-2b 会派の賛否がある議決の日に欠席（12/9 収集D の統合。D fixes §4）
--     青木かの（P0006、かがやき中央 O0002 に 2023-05-25 から続けて所属）。出欠の行が無い → 会派の賛否「賛成」（今までどおり）
--     欠席の行を入れる → 「欠席」（会議録の出欠）。退席の記録を入れる → 記録が勝つ
INSERT INTO meeting (id, session_id, held_on, body_kind, name, source_id) VALUES
  ('M9002', 'SS0011', '2024-12-10', '本会議', '試し：本会議（会派の賛否）', 'S000020');
INSERT INTO bill (id, session_id, kind, title, source_id) VALUES
  ('B900004', 'SS0011', 'その他', '試し：会派の賛否がある議決', 'S000020');
INSERT INTO decision (id, bill_id, meeting_id, decided_earliest, decided_latest, result, is_unanimous, source_id) VALUES
  ('D900004', 'B900004', 'M9002', '2024-12-10', '2024-12-10', '原案可決', FALSE, 'S000020');
INSERT INTO faction_vote (id, decision_id, org_id, label_at_time, choice, source_id) VALUES
  ('FV900005', 'D900004', 'O0002', 'かがやき中央', '賛成', 'S000020');
INSERT INTO chk (name, expected, actual)
SELECT '試し 会派の賛否・出欠の行なし → 会派から（今までどおり）', '賛成|会派の賛否|確定',
  (SELECT choice || '|' || derived_from || '|' || certainty FROM v_person_vote WHERE decision_id = 'D900004' AND person_id = 'P0006');
INSERT INTO meeting_attendance (id, meeting_id, person_id, status, source_id) VALUES
  ('AT900002', 'M9002', 'P0006', '欠席', 'S000020');
INSERT INTO chk (name, expected, actual)
SELECT '試し 会派の賛否・欠席 → 欠席（会派の賛成を出さない。1行）', '1|欠席|会議録の出欠（欠席）|確定|{O0002}',
  (SELECT count(*) || '|' || max(choice) || '|' || max(derived_from) || '|' || max(certainty) || '|' || max(candidate_org_ids::text)
     FROM v_person_vote WHERE decision_id = 'D900004' AND person_id = 'P0006');
INSERT INTO person_vote (id, decision_id, person_id, choice, basis, source_id) VALUES
  ('PV900002', 'D900004', 'P0006', '退席', '公式記録（個人名）', 'S000020');
INSERT INTO chk (name, expected, actual)
SELECT '試し 会派の賛否・欠席でも記録（退席）が勝つ', '1|退席|公式記録（個人名）',
  (SELECT count(*) || '|' || max(choice) || '|' || max(basis) FROM v_person_vote WHERE decision_id = 'D900004' AND person_id = 'P0006');

-- 3-3 公約の原文・写真の配り方（お知らせ・削除の申し出・許諾）
INSERT INTO inquiry (id, to_kind, to_name, to_person_id, subject, question_summary, status, sent_on) VALUES
  ('IQ9001', '本人', '試し', 'P0001', '掲載のお知らせ', '試し：掲載のお知らせと許諾の依頼', '回答あり', '2026-12-09');
UPDATE permission SET status = '許諾あり', status_on = '2026-12-10', inquiry_id = 'IQ9001', source_id = 'S000033'
 WHERE person_id = 'P0001' AND kind = '公約の原文のOSS再配布';
INSERT INTO chk (name, expected, actual)
SELECT '試し 再配布の許諾あり（P0001 だけ） → P0001 の原文を OSS データに入れる・ほかの人の 349＋B20 の 1＋区長 13 は配らないまま', '126|387',
  (SELECT count(*) FROM site.v_dist_pledge_text) || '|' ||
  (SELECT count(*) FROM site.v_withheld WHERE withheld_table = 'site.pledge_text');

UPDATE pledge_notice SET status = '送付済み', sent_on = '2026-12-09', inquiry_id = 'IQ9001',
       removal = '削除申出', removal_requested_on = '2027-04-20',
       removal_requested_at = '2027-04-20 10:00+09', removal_switched_at = '2027-04-20 15:00+09'
 WHERE person_id = 'P0001';
INSERT INTO chk (name, expected, actual)
SELECT '試し 削除の申し出 → サイトは出典リンクだけ・OSS データにも入れない', '126|126|0|513',
  (SELECT count(*) FROM site.v_pledge_text WHERE person_id = 'P0001' AND display = '出典リンクだけ（削除の申し出）') || '|' ||
  (SELECT count(*) FROM site.v_pledge_text WHERE person_id = 'P0001' AND text IS NULL AND budget_basis IS NULL AND url IS NOT NULL) || '|' ||
  (SELECT count(*) FROM site.v_dist_pledge_text) || '|' ||
  (SELECT count(*) FROM site.v_withheld WHERE withheld_table = 'site.pledge_text')
UNION ALL SELECT '試し 削除の申し出 → MCP の公約の原文（export_sqlite.pledge_text_rows と同じ条件。サイトと同じビュー・同じ判定）にも入らない（P0001 0・ほかの人 349＋B20 の 1＋区長 13）', '0|387',
  (SELECT count(*) FILTER (WHERE person_id = 'P0001') || '|' || count(*) FILTER (WHERE person_id <> 'P0001')
     FROM site.v_pledge_text WHERE display IN ('原文', '原文（抜粋）') AND text IS NOT NULL AND NOT removal_requested);

UPDATE permission SET status = '許諾なし', status_on = '2026-12-10', inquiry_id = 'IQ9001', source_id = 'S000033'
 WHERE person_id = 'P0001' AND kind = '写真の掲載';
INSERT INTO chk (name, expected, actual)
SELECT '試し 本人が写真を断った（許諾なし） → サイトに出さない', '0', (SELECT count(*)::text FROM site.v_person_photo WHERE person_id = 'P0001');
UPDATE permission SET status = '許諾あり', status_on = '2026-12-10', inquiry_id = 'IQ9001', source_id = 'S000033'
 WHERE person_id = 'P0001' AND kind = '写真の掲載';
INSERT INTO site.person_photo (person_id, permission_id, photo_url, credit, provided_on)
SELECT 'P0001', id, 'https://example.invalid/photo/P0001.jpg', '試し', '2026-12-10' FROM permission
 WHERE person_id = 'P0001' AND kind = '写真の掲載'
ON CONFLICT (person_id) DO NOTHING;   -- P0001 は 12/9 15:34 から本物の行がある（運営者の決め）。その行で確かめる
INSERT INTO chk (name, expected, actual)
SELECT '試し 写真の掲載だけ許諾 → サイトに出す・OSS データに入れない', '1|0|1',
  (SELECT count(*) FROM site.v_person_photo WHERE person_id = 'P0001') || '|' || (SELECT count(*) FROM site.v_dist_person_photo) || '|' ||
  (SELECT count(*) FROM site.v_withheld WHERE withheld_table = 'site.person_photo' AND row_key = 'P0001');
UPDATE permission SET status = '許諾あり', status_on = '2026-12-10', inquiry_id = 'IQ9001', source_id = 'S000033'
 WHERE person_id = 'P0001' AND kind = '写真のOSS再配布';
INSERT INTO chk (name, expected, actual)
SELECT '試し 写真の再配布も許諾 → OSS データに入れる', '1|0',
  (SELECT count(*) FROM site.v_dist_person_photo) || '|' ||
  (SELECT count(*) FROM site.v_withheld WHERE withheld_table = 'site.person_photo' AND row_key = 'P0001');

INSERT INTO party_pledge (id, org_id, election_id, seq, source_id, locator, page) VALUES
  ('PP9001', 'O0001', 'E2023', '1', 'S000020', '試しの番号', '3');
INSERT INTO site.party_pledge_text (party_pledge_id, text) VALUES ('PP9001', '試し：政党の公約の原文');
INSERT INTO chk (name, expected, actual)
SELECT '試し 政党の公約 → サイトは原文・OSS データは場所だけ', '原文|0|1',
  (SELECT display FROM site.v_party_pledge_text WHERE party_pledge_id = 'PP9001') || '|' ||
  (SELECT count(*) FROM site.v_dist_party_pledge_text) || '|' ||
  (SELECT count(*) FROM site.v_withheld WHERE withheld_table = 'site.party_pledge_text' AND url IS NOT NULL AND locator IS NOT NULL);

-- 町名までの所在地は入る（はじく試しが、別の理由ではじかれていないことの確かめ）
INSERT INTO contact (id, person_id, kind, value, published_by, as_of, source_id) VALUES
  ('CT9002', 'P0001', '事務所の所在地（町名まで）', '中央区銀座', '議会', '2026-12-09', 'S000001');
INSERT INTO chk (name, expected, actual)
SELECT '試し 町名までの所在地は入る', '中央区銀座', (SELECT value FROM contact WHERE id = 'CT9002');

-- 3-4 決まりが効くか（入れようとして、はじかれる）
CREATE TEMP TABLE rej (name text, rejected boolean) ON COMMIT DROP;
DO $$
DECLARE
  tests text[][] := ARRAY[
    ['所在地に番地は入らない', $q$INSERT INTO pub.contact (id, person_id, kind, value, published_by, as_of, source_id) VALUES ('CT9001','P0001','事務所の所在地（町名まで）','中央区銀座1-2-3','議会','2026-12-09','S000001')$q$, '23514'],
    ['続いている所属に終わりの日は入らない', $q$UPDATE pub.affiliation SET end_earliest = '2027-01-01', end_latest = '2027-01-01' WHERE id = 'AF0006'$q$, '23514'],
    ['無記名投票は全会一致にできない', $q$UPDATE pub.decision SET is_unanimous = TRUE WHERE ballot = '無記名投票'$q$, '23514'],
    ['選挙の ID の年と投票日の年がずれない', $q$UPDATE pub.election SET vote_date = '2024-04-23' WHERE id = 'E2023'$q$, '23514'],
    ['許諾は人と種類で1行', $q$INSERT INTO pub.permission (id, person_id, kind, status, status_on) VALUES ('PM9001','P0001','写真の掲載','未依頼','2026-12-09')$q$, '23505'],
    ['許諾は人か政党のどちらか1つ', $q$INSERT INTO pub.permission (id, person_id, org_id, kind, status, status_on) VALUES ('PM9002','P0002','O0001','訂正の窓口','未依頼','2026-12-09')$q$, '23514'],
    ['お知らせを送ったら送った日が要る', $q$UPDATE pub.pledge_notice SET status = '送付済み', sent_on = NULL, inquiry_id = 'IQ9001' WHERE person_id = 'P0001'$q$, '23514'],
    ['削除の申し出には申し出の日が要る', $q$UPDATE pub.pledge_notice SET removal = '削除申出', removal_requested_on = NULL, removal_requested_at = NULL, removal_switched_at = NULL WHERE person_id = 'P0001'$q$, '23514'],
    ['公約の原文は、場所（pledge_source）が無いと入らない', $q$INSERT INTO site.pledge_text (pledge_item_id, source_id, text) VALUES ('PI000001','S000001','試し')$q$, '23503'],
    ['配らない列には取れる場所の書き方が要る', $q$INSERT INTO pub.column_license VALUES ('site','pledge_text','試し','配らない（出典から取れる）',NULL,'試し','試し',NULL)$q$, '23514'],
    ['得票は小数3桁まで', $q$UPDATE pub.candidacy SET votes = 1.2345 WHERE id = 'C2023-0009'$q$, '23514'],
    ['本人の表明は 立候補する・しない だけ（B21）', $q$UPDATE pub.candidacy_intent SET intent = '未定' WHERE id = 'CI0001'$q$, '23514']
  ];
  i int;
  ok boolean;
BEGIN
  FOR i IN 1 .. array_length(tests, 1) LOOP
    BEGIN
      EXECUTE tests[i][2];
      ok := FALSE;
      RAISE EXCEPTION USING ERRCODE = 'P0099';   -- 通ってしまった変更は取り消す
    EXCEPTION
      WHEN SQLSTATE 'P0099' THEN NULL;
      WHEN OTHERS THEN ok := (SQLSTATE = tests[i][3]);   -- 決めたとおりの理由ではじかれたか
    END;
    INSERT INTO rej VALUES (tests[i][1], ok);
  END LOOP;
END $$;
INSERT INTO chk (name, expected, actual)
SELECT 'はじく: ' || name, 'はじかれた', CASE WHEN rejected THEN 'はじかれた' ELSE '通ってしまった' END FROM rej;

-- =====================================================================
\echo '== 2・3 確かめの結果'
SELECT n AS "番号", name AS "確かめること", expected AS "期待", actual AS "実際",
       CASE WHEN actual IS NOT DISTINCT FROM expected THEN 'OK' ELSE 'NG' END AS "結果"
FROM chk ORDER BY n;
SELECT count(*) FILTER (WHERE actual IS DISTINCT FROM expected) AS "NG の数", count(*) AS "確かめた数" FROM chk;
ROLLBACK;
