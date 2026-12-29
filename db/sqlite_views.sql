-- 公開用 SQLite のビュー（db/export_sqlite.py が流す）。2026-12-09（構築作業 A）
-- もとは db/schema/30_views.sql の pub のビュー。中身（行）は作業用 DB と同じになるように書き直した。
-- 同じになっているかは checks_sqlite.py が毎回、全部の行を比べて確かめる（30_views.sql を直したら、ここも直す）
--
-- PostgreSQL からの書き直し
--   スキーマ（pub.）           付けない（公開用 SQLite には pub しか無い）
--   真偽                       0 / 1
--   日付                       'YYYY-MM-DD' の文字。±infinity は '0000-01-01' / '9999-12-31'
--   bool_or                    max
--   FILTER (WHERE …)           CASE を集計の中に
--   array_agg / string_agg     group_concat（並べた下の問い合わせから。区切りは OSS データの CSV と同じ ;）
--   DISTINCT ON                ROW_NUMBER() OVER (PARTITION BY …)
--   x = ANY(配列)              x IN (SELECT …)
--   v_*_bounds（下ごしらえ）   ビューにしない（OSS データでも出さない）。使うビューの中に WITH で持つ

DROP VIEW IF EXISTS v_person_source;
DROP VIEW IF EXISTS v_activity_summary;
DROP VIEW IF EXISTS v_activity_summary_candidate;
DROP VIEW IF EXISTS v_activity_count;
DROP VIEW IF EXISTS v_faction_opposed;
DROP VIEW IF EXISTS v_election_summary;
DROP VIEW IF EXISTS v_term_count_check;
DROP VIEW IF EXISTS v_person_overview;
DROP VIEW IF EXISTS v_current_affiliation;
DROP VIEW IF EXISTS v_vote_uncertain;
DROP VIEW IF EXISTS v_person_vote;

-- 個人の賛否（1人・1つの議決に1行。記録＞申告＞導出の強い方）。basis=導出 は画面で必ず「導出値」と書く
CREATE VIEW v_person_vote AS
WITH d AS (
  SELECT id AS decision_id, is_unanimous, ballot, meeting_id,
         COALESCE(decided_earliest, '0000-01-01') AS d0,
         COALESCE(decided_latest,   '9999-12-31') AS d1
  FROM decision
),
affiliation_bounds AS (
  SELECT a.id AS affiliation_id, a.person_id, a.org_id, o.kind AS org_kind,
         COALESCE(a.start_earliest, '0000-01-01') AS s_poss,
         COALESCE(a.start_latest,   '9999-12-31') AS s_sure,
         CASE WHEN a.is_ongoing THEN '9999-12-31' ELSE COALESCE(a.end_latest,   '9999-12-31') END AS e_poss,
         CASE WHEN a.is_ongoing THEN '9999-12-31' ELSE COALESCE(a.end_earliest, '0000-01-01') END AS e_sure
  FROM affiliation a JOIN org o ON o.id = a.org_id
),
term_bounds AS (
  SELECT t.id AS term_id, t.person_id,
         COALESCE(t.start_earliest, '0000-01-01') AS s_poss,
         COALESCE(t.start_latest,   '9999-12-31') AS s_sure,
         CASE WHEN t.is_ongoing THEN '9999-12-31' ELSE COALESCE(t.end_latest,   '9999-12-31') END AS e_poss,
         CASE WHEN t.is_ongoing THEN '9999-12-31' ELSE COALESCE(t.end_earliest, '0000-01-01') END AS e_sure
  FROM term t
  JOIN candidacy c ON c.id = t.candidacy_id
  JOIN election e ON e.id = c.election_id
  WHERE e.office = '区議会議員'
),
recusal AS (
  SELECT DISTINCT decision_id, person_id FROM sanction WHERE decision_id IS NOT NULL
),
absent AS (
  SELECT d.decision_id, a.person_id
  FROM d JOIN meeting_attendance a ON a.meeting_id = d.meeting_id AND a.status = '欠席'
  WHERE NOT d.is_unanimous
    AND NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = d.decision_id AND r.person_id = a.person_id)
),
cand AS (
  SELECT d.decision_id, b.person_id, b.org_id,
         max(b.s_sure <= d.d0 AND b.e_sure > d.d1) AS org_sure
  FROM d
  JOIN affiliation_bounds b
    ON b.org_kind = '会派' AND b.s_poss <= d.d1 AND b.e_poss > d.d0
  WHERE NOT d.is_unanimous AND d.ballot = '通常'
    AND EXISTS (SELECT 1 FROM faction_vote fv WHERE fv.decision_id = d.decision_id)
    AND EXISTS (SELECT 1 FROM term_bounds tb WHERE tb.person_id = b.person_id)
  GROUP BY d.decision_id, b.person_id, b.org_id
),
per AS (
  SELECT decision_id, person_id, count(*) AS n_orgs, max(org_sure) AS any_sure,
         group_concat(org_id, ';') AS candidate_org_ids
  FROM (SELECT * FROM cand ORDER BY decision_id, person_id, org_id)
  GROUP BY decision_id, person_id
),
derived_faction AS (
  SELECT p.decision_id, p.person_id,
         CASE WHEN p.n_orgs = 1 AND p.any_sure THEN '確定' ELSE '不確定' END AS certainty,
         p.candidate_org_ids,
         (SELECT CASE WHEN count(DISTINCT fv.choice) = 1 AND count(*) = p.n_orgs THEN min(fv.choice) END
            FROM faction_vote fv
           WHERE fv.decision_id = p.decision_id
             AND fv.org_id IN (SELECT c.org_id FROM cand c WHERE c.decision_id = p.decision_id AND c.person_id = p.person_id)) AS choice
  FROM per p
  WHERE NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = p.decision_id AND r.person_id = p.person_id)
    AND NOT EXISTS (SELECT 1 FROM absent ab WHERE ab.decision_id = p.decision_id AND ab.person_id = p.person_id)
),
derived_unanimous AS (
  SELECT d.decision_id, tb.person_id,
         max(tb.s_sure <= d.d0 AND tb.e_sure > d.d1) AS in_term_sure,
         max(a.status) AS attendance
  FROM d
  JOIN term_bounds tb ON tb.s_poss <= d.d1 AND tb.e_poss > d.d0
  LEFT JOIN meeting_attendance a ON a.meeting_id = d.meeting_id AND a.person_id = tb.person_id
  WHERE d.is_unanimous AND d.ballot = '通常'
    AND NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = d.decision_id AND r.person_id = tb.person_id)
  GROUP BY d.decision_id, tb.person_id
),
allv AS (
SELECT pv.decision_id, pv.person_id, pv.choice AS choice, pv.basis,
       NULL AS derived_from, '確定' AS certainty, NULL AS candidate_org_ids,
       pv.choice AS display_text,
       CASE WHEN pv.basis = '本人の申告' THEN 2 ELSE 1 END AS basis_rank,
       pv.source_id
FROM person_vote pv
UNION ALL
SELECT df.decision_id, df.person_id, df.choice, '導出', '会派の賛否', df.certainty, df.candidate_org_ids,
       CASE WHEN df.choice IS NOT NULL AND df.certainty = '確定' THEN df.choice
            WHEN df.choice IS NOT NULL THEN df.choice || '（会派は不確定）'
            WHEN df.certainty = '不確定' THEN '不明（候補の会派で賛否が分かれる、または記録が無い）'
            ELSE '不明（会派の賛否の記録が無い）' END,
       3, NULL
FROM derived_faction df
UNION ALL
SELECT du.decision_id, du.person_id,
       CASE WHEN du.in_term_sure AND du.attendance = '出席' THEN '賛成'
            WHEN du.in_term_sure AND du.attendance = '欠席' THEN '欠席' END,
       '導出',
       CASE du.attendance WHEN '出席' THEN '全会一致（出席確認）'
                          WHEN '欠席' THEN '全会一致（欠席）'
                          ELSE '全会一致（出席未確認）' END,
       CASE WHEN du.in_term_sure THEN '確定' ELSE '不確定' END,
       NULL,
       CASE WHEN du.in_term_sure AND du.attendance = '出席' THEN '賛成'
            WHEN du.in_term_sure AND du.attendance = '欠席' THEN '欠席'
            ELSE '全会一致（出席未確認）' END,
       3, NULL
FROM derived_unanimous du
UNION ALL
SELECT ab.decision_id, ab.person_id, '欠席', '導出', '会議録の出欠（欠席）', '確定', p.candidate_org_ids,
       '欠席', 3, NULL
FROM absent ab LEFT JOIN per p ON p.decision_id = ab.decision_id AND p.person_id = ab.person_id
UNION ALL
SELECT r.decision_id, r.person_id, NULL, '導出', '除斥（本人の懲罰の議決）', '確定', NULL,
       '除斥（本人の懲罰の議決のため加わらない）', 3, NULL
FROM recusal r
),
ranked AS (
  SELECT a.*, ROW_NUMBER() OVER (
           PARTITION BY a.decision_id, a.person_id
           ORDER BY a.basis_rank, (a.certainty = '確定') DESC, (a.choice IS NOT NULL) DESC, a.basis) AS rn
  FROM allv a
)
SELECT decision_id, person_id, choice, basis, derived_from, certainty, candidate_org_ids,
       display_text, basis_rank, source_id
FROM ranked WHERE rn = 1;

-- 不確定になった導出の一覧
CREATE VIEW v_vote_uncertain AS
SELECT decision_id, person_id, derived_from, candidate_org_ids, choice, display_text
FROM v_person_vote
WHERE basis = '導出' AND certainty = '不確定';

-- 今の所属（会派・党籍）。続いているか分からない（NULL）ものも「未確認」として出す
CREATE VIEW v_current_affiliation AS
SELECT a.person_id, a.org_id, o.kind AS org_kind, o.name AS org_name, o.short_name AS org_short_name,
       a.is_ongoing, a.certainty,
       CASE WHEN a.is_ongoing THEN '続いている' ELSE '続いているか未確認' END AS status_text,
       a.id AS affiliation_id, a.source_id
FROM affiliation a JOIN org o ON o.id = a.org_id
WHERE a.is_ongoing IS NULL OR a.is_ongoing <> 0;

-- 人の要約。当選回数の表示は名簿の値（official_term_count）を使う
CREATE VIEW v_person_overview AS
SELECT p.id AS person_id, p.display_name, p.display_kana,
       p.birth_earliest AS birth_date_if_exact,
       (p.birth_earliest IS NOT NULL AND p.birth_earliest = p.birth_latest)                          AS birth_is_exact,
       p.official_term_count, p.official_term_count_as_of,
       (SELECT count(*) FROM candidacy c JOIN election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区議会議員'
           AND c.result IN ('当選','繰上当選','無投票当選'))                                         AS times_elected_counted,
       (SELECT count(*) FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
         WHERE t.person_id = p.id AND e.office = '区議会議員')                                       AS terms_counted,
       (SELECT count(*) FROM candidacy c JOIN election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区議会議員')                                       AS candidacies,
       EXISTS (SELECT 1 FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区議会議員' AND t.is_ongoing)              AS is_incumbent,
       EXISTS (SELECT 1 FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区議会議員')                               AS has_served,
       (SELECT t.seat_number FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
         WHERE t.person_id = p.id AND e.office = '区議会議員' AND t.is_ongoing LIMIT 1)             AS seat_number,
       (SELECT group_concat(nm, '・') FROM (
          SELECT COALESCE(ca.org_short_name, ca.org_name) AS nm
            FROM v_current_affiliation ca
           WHERE ca.person_id = p.id AND ca.org_kind = '会派' AND ca.is_ongoing
           ORDER BY ca.org_id))                                                                     AS current_faction,
       EXISTS (SELECT 1 FROM term t JOIN candidacy c ON c.id = t.candidacy_id JOIN election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区長' AND t.is_ongoing)                    AS is_mayor_incumbent,
       (SELECT count(*) FROM candidacy c JOIN election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区長')                                             AS mayor_candidacies
FROM person p;

-- 名簿の当選回数 と DB の当選回数の突き合わせ
CREATE VIEW v_term_count_check AS
SELECT o.person_id, o.display_name, o.official_term_count, o.official_term_count_as_of,
       o.times_elected_counted, o.terms_counted,
       CASE WHEN o.official_term_count = o.times_elected_counted THEN '一致'
            WHEN o.official_term_count > o.times_elected_counted
              THEN '名簿の方が多い（DB に無い古い選挙・補欠選挙の当選の可能性）'
            ELSE '食い違い（DB の方が多い）' END AS check_result
FROM v_person_overview o
WHERE o.official_term_count IS NOT NULL;

-- 選挙の要約（立候補から数える）
CREATE VIEW v_election_summary AS
SELECT e.id AS election_id, e.vote_date, e.seats,
       count(CASE WHEN c.result IS NOT NULL THEN c.id END)                                AS candidates,
       count(CASE WHEN c.result IN ('当選','繰上当選','無投票当選') THEN c.id END)        AS winners,
       min(CASE WHEN c.result IN ('当選','繰上当選','無投票当選') THEN c.votes END)       AS lowest_winner_votes,
       max(CASE WHEN c.result = '落選' THEN c.votes END)                                  AS runner_up_votes
FROM election e LEFT JOIN candidacy c ON c.election_id = e.id
GROUP BY e.id, e.vote_date, e.seats;

-- 会派として反対した議決
CREATE VIEW v_faction_opposed AS
SELECT fv.org_id, fv.decision_id, d.bill_id, b.title, d.result, fv.label_at_time, d.source_id
FROM faction_vote fv
JOIN decision d ON d.id = fv.decision_id
JOIN bill b     ON b.id = d.bill_id
WHERE fv.choice = '反対'
  AND d.result IN ('原案可決','修正可決','原案同意','原案承認','原案認定','採択');

-- 活動の件数（基準の版ごと）。年は活動の始まりの日（幅なら早い方）
CREATE VIEW v_activity_count AS
SELECT j.person_id, j.rubric_version_id, rv.version,
       CAST(substr(COALESCE(a.start_earliest, a.start_latest), 1, 4) AS INTEGER) AS year,
       a.kind, j.verdict, count(*) AS n
FROM activity_judgment j
JOIN activity a ON a.id = j.activity_id
JOIN rubric_version rv ON rv.id = j.rubric_version_id
GROUP BY j.person_id, j.rubric_version_id, rv.version,
         CAST(substr(COALESCE(a.start_earliest, a.start_latest), 1, 4) AS INTEGER), a.kind, j.verdict;

-- 活動の要約（人 × 活動に 1 つ）。報告がいくつもある時は、次の順で 1 つ（同じ順の中では早い報告）
--   0 参加・実施の様子が分かる実施報告 → 1 参加・実施の様子が分かる続報（実施報告がある活動だけ） → 2 ほかの実施報告 → 3 続報 → 4 受付のみ → 5 告知。0 と 1 は、活動の始まりの日より後の報告だけ
--   「様子が分からない」（weak）は、始まる前・着く前の報告（向かう・始まる・準備中など）と、終わりが 紹介・案内・予定・呼びかけ などで、参加・実施の語が無い物（B34）
-- 一覧に載っているというだけの要約（活動報告の一覧の項目など）と、中身の無い投稿の要約は使わない（B33）
-- 候補の一覧（B35）：rank_no はこの順。is_alternative = 1 は、前の候補が題と場所の繰り返しだけの時に、代わりに使ってよい物
--   （活動の始まりの日より後の実施報告と、様子が分かる続報。告知・受付のみと、参加・実施の中身を言っていない書き方の物は使わない）
--   始まりの日が後の端だけ分かる活動は、報告の活動の日（event_on）が投稿日より後でない実施報告も使ってよい（done_on_day。B36）
CREATE VIEW v_activity_summary_candidate AS
SELECT activity_id, person_id, rank_no, is_alternative, activity_report_id, report_type, posted_on, summary
FROM (
  SELECT w.activity_id, w.person_id, w.activity_report_id, w.report_type, w.posted_on, w.summary,
         row_number() OVER (
           PARTITION BY w.activity_id, w.person_id
           ORDER BY CASE w.report_type
                      WHEN '実施報告' THEN CASE WHEN w.before_start = 0 AND w.weak = 0 THEN 0 ELSE 2 END
                      WHEN '続報' THEN CASE WHEN w.before_start = 0 AND w.weak = 0 AND w.has_done = 1
                                              AND (w.summary LIKE '%参加し%' OR w.summary LIKE '%に参加%' OR w.summary LIKE '%出席%' OR w.summary LIKE '%見学%' OR w.summary LIKE '%見た%' OR w.summary LIKE '%終え%'
                                                   OR w.summary LIKE '%担い%' OR w.summary LIKE '%担いだ%' OR w.summary LIKE '%担当%' OR w.summary LIKE '%手伝%' OR w.summary LIKE '%跳んだ%' OR w.summary LIKE '%写真を撮%') THEN 1 ELSE 3 END
                      WHEN '受付のみ' THEN 4 ELSE 5 END,
                    w.before_start, w.posted_on NULLS LAST, w.posted_at NULLS LAST, w.activity_report_id) AS rank_no,
         CASE WHEN ((w.before_start = 0 AND (w.report_type = '実施報告' OR (w.report_type = '続報' AND w.weak = 0))) OR w.done_on_day = 1)
                   AND NOT (w.summary LIKE '%と案内しています。' OR w.summary LIKE '%を改めて投稿' OR w.summary LIKE '%ブログを更新' OR w.summary LIKE '%礼を述べる返信'
                            OR w.summary LIKE '%参加していたことが分かる' OR w.summary LIKE '%書き方は無い）' OR w.summary LIKE '%本人の役割は書かれていない') THEN 1 ELSE 0 END AS is_alternative
  FROM (
    SELECT r.activity_id, r.person_id, r.id AS activity_report_id, r.report_type, r.posted_on, r.posted_at, r.summary,
           CASE WHEN r.posted_on >= COALESCE(a.start_earliest, a.start_latest) THEN 0 ELSE 1 END AS before_start,
           CASE WHEN r.report_type = '実施報告' AND a.start_earliest IS NULL AND r.event_on <= r.posted_on THEN 1 ELSE 0 END AS done_on_day,
           max(CASE WHEN r.report_type = '実施報告' THEN 1 ELSE 0 END) OVER (PARTITION BY r.activity_id, r.person_id) AS has_done,
           CASE WHEN r.summary LIKE '%向かうと%' OR r.summary LIKE '%向かったと%' OR r.summary LIKE '%向かっている%' OR r.summary LIKE '%移動中%' OR r.summary LIKE '%始まると%'
                     OR r.summary LIKE '%加わると報告%' OR r.summary LIKE '%受けると報告%' OR r.summary LIKE '%待っていると%' OR r.summary LIKE '%準備をしていると%' OR r.summary LIKE '%準備を進めていると%'
                     OR r.summary LIKE '%準備が進んでいると%' OR r.summary LIKE '%準備にあたっていると%' OR r.summary LIKE '%準備の様子%' OR r.summary LIKE '%搬入を進め%' OR r.summary LIKE '%音合わせが始ま%'
                     OR r.summary LIKE '%点検があると伝え%' OR r.summary LIKE '%配る予定と報告%' OR r.summary LIKE '%広場にいると報告%' THEN 1
                WHEN (rtrim(r.summary, '。') LIKE '%向かった' OR rtrim(r.summary, '。') LIKE '%紹介' OR rtrim(r.summary, '。') LIKE '%紹介しています' OR rtrim(r.summary, '。') LIKE '%紹介する投稿'
                      OR rtrim(r.summary, '。') LIKE '%案内' OR rtrim(r.summary, '。') LIKE '%予定' OR rtrim(r.summary, '。') LIKE '%予告' OR rtrim(r.summary, '。') LIKE '%告知'
                      OR rtrim(r.summary, '。') LIKE '%呼びかけ' OR rtrim(r.summary, '。') LIKE '%呼びかけている' OR rtrim(r.summary, '。') LIKE '%写真を投稿')
                     AND NOT (r.summary LIKE '%参加%' OR r.summary LIKE '%完成%' OR r.summary LIKE '%出席%' OR r.summary LIKE '%訪れ%' OR r.summary LIKE '%訪ね%' OR r.summary LIKE '%行き%'
                              OR r.summary LIKE '%行った%' OR r.summary LIKE '%足を運%' OR r.summary LIKE '%見学%' OR r.summary LIKE '%見た%' OR r.summary LIKE '%見て%' OR r.summary LIKE '%聞い%'
                              OR r.summary LIKE '%聞き%' OR r.summary LIKE '%聴%' OR r.summary LIKE '%説明を受け%' OR r.summary LIKE '%加わ%' OR r.summary LIKE '%手伝%' OR r.summary LIKE '%担当%'
                              OR r.summary LIKE '%受け持%' OR r.summary LIKE '%始めた%' OR r.summary LIKE '%終え%' OR r.summary LIKE '%来て%' OR r.summary LIKE '%掃除%' OR r.summary LIKE '%演説%'
                              OR r.summary LIKE '%街頭%' OR r.summary LIKE '%宣伝%' OR r.summary LIKE '%担い%' OR r.summary LIKE '%担ぎ%' OR r.summary LIKE '%配%' OR r.summary LIKE '%あいさつ%'
                              OR r.summary LIKE '%招か%' OR r.summary LIKE '%来賓%' OR r.summary LIKE '%確認%' OR r.summary LIKE '%確かめ%' OR r.summary LIKE '%会場から%' OR r.summary LIKE '%伺%'
                              OR r.summary LIKE '%視察%' OR r.summary LIKE '%学んだ%' OR r.summary LIKE '%に出%' OR r.summary LIKE '%応援%' OR r.summary LIKE '%跳んだ%' OR r.summary LIKE '%写真を撮%') THEN 1
                ELSE 0 END AS weak
    FROM activity_report r
    JOIN activity a ON a.id = r.activity_id
    WHERE r.summary IS NOT NULL AND r.summary <> ''
      AND r.summary NOT LIKE '%の活動報告の一覧に%項目があります。'
      AND r.summary NOT LIKE '%の活動報告に%見出しがあります。'
      AND r.summary NOT LIKE '本人HP の区政報告のバックナンバーに%'
      AND r.summary NOT LIKE '本人のページのニュースの一覧に%'
      AND r.summary NOT LIKE '%の一覧に、%があります。'
      AND r.summary NOT LIKE '%のページに、%PDF があります。'
      AND r.summary NOT LIKE '同じ内容の投稿%'
      AND r.summary NOT LIKE '前の投稿と同じ内容%'
      AND r.summary NOT LIKE '画像だけの投稿%'
      AND r.summary NOT LIKE '%（本文なし）'
  ) w
) x;

-- 活動の要約（人 × 活動に 1 つ）＝候補の 1 番目。題と場所の繰り返しだけの物は、サイトと MCP が次の候補に替える（B35）
CREATE VIEW v_activity_summary AS
SELECT activity_id, person_id, activity_report_id, report_type, posted_on, summary
FROM v_activity_summary_candidate
WHERE rank_no = 1;

-- 人ごとの出典の一覧（行の原則の出典と fact_source）
CREATE VIEW v_person_source AS
WITH r0 AS (
  SELECT 'person' AS t, id, id AS person_id, source_id FROM person
  UNION ALL SELECT 'person_name', id, person_id, source_id FROM person_name
  UNION ALL SELECT 'external_id', id, person_id, source_id FROM external_id
  UNION ALL SELECT 'contact', id, person_id, source_id FROM contact
  UNION ALL SELECT 'candidacy', id, person_id, source_id FROM candidacy
  UNION ALL SELECT 'term', id, person_id, source_id FROM term
  UNION ALL SELECT 'affiliation', id, person_id, source_id FROM affiliation
  UNION ALL SELECT 'org_role', r.id, a.person_id, r.source_id FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id
  UNION ALL SELECT 'career', id, person_id, source_id FROM career
  UNION ALL SELECT 'occupation_claim', id, person_id, source_id FROM occupation_claim
  UNION ALL SELECT 'committee_member', id, person_id, source_id FROM committee_member
  UNION ALL SELECT 'speech', id, person_id, source_id FROM speech
  UNION ALL SELECT 'person_vote', id, person_id, source_id FROM person_vote
  UNION ALL SELECT 'sanction', id, person_id, source_id FROM sanction
  UNION ALL SELECT 'expense_report', id, person_id, source_id FROM expense_report WHERE person_id IS NOT NULL
  UNION ALL SELECT 'media_account', id, person_id, source_id FROM media_account
  UNION ALL SELECT 'media_snapshot', s.id, m.person_id, s.source_id FROM media_snapshot s JOIN media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'media_monthly', s.id, m.person_id, s.source_id FROM media_monthly s JOIN media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'media_collection', s.id, m.person_id, s.source_id FROM media_collection s JOIN media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'activity_report', id, person_id, source_id FROM activity_report
  UNION ALL SELECT 'activity_participant', id, person_id, source_id FROM activity_participant
  UNION ALL SELECT 'pledge_item', pi.id, c.person_id, pi.source_id FROM pledge_item pi JOIN candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'pledge_followup', f.id, c.person_id, f.source_id FROM pledge_followup f JOIN pledge_item pi ON pi.id = f.pledge_item_id JOIN candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'pledge_indicator', i.id, c.person_id, i.source_id FROM pledge_indicator i JOIN pledge_item pi ON pi.id = i.pledge_item_id JOIN candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'published_policy', id, person_id, source_id FROM published_policy
  UNION ALL SELECT 'candidacy_intent', id, person_id, source_id FROM candidacy_intent
  UNION ALL SELECT 'election_check', id, person_id, source_id FROM election_check WHERE source_id IS NOT NULL
  UNION ALL SELECT 'permission', id, person_id, source_id FROM permission WHERE source_id IS NOT NULL
  UNION ALL SELECT 'executive_statement', id, person_id, source_id FROM executive_statement
  UNION ALL SELECT 'mayor_expense_summary', id, person_id, source_id FROM mayor_expense_summary
  UNION ALL SELECT 'mayor_trip', id, person_id, source_id FROM mayor_trip
),
withfs AS (
  SELECT r.person_id, r.t, r.id, r.source_id FROM r0 r
  UNION ALL
  SELECT r.person_id, r.t, r.id, fs.source_id
  FROM r0 r JOIN fact_source fs ON fs.target_table = r.t AND fs.target_id = r.id
),
by_t AS (
  SELECT person_id, source_id, t, count(*) AS n
  FROM withfs GROUP BY person_id, source_id, t
  ORDER BY person_id, source_id, t
),
agg AS (
  SELECT person_id, source_id, sum(n) AS n_uses, group_concat(t, ';') AS used_in_tables
  FROM by_t GROUP BY person_id, source_id
)
SELECT g.person_id, g.source_id, s.title, s.publisher, s.primary_kind, s.author_type, s.url, s.archive_url, s.retrieved_on,
       g.n_uses, g.used_in_tables
FROM agg g JOIN source s ON s.id = g.source_id;


-- 区の基本情報（12/15 KH3）：30_views.sql の pub.v_stat_value・pub.v_facility の書き直し（中身は同じ）
DROP VIEW IF EXISTS v_stat_value;
DROP VIEW IF EXISTS v_facility;

CREATE VIEW v_stat_value AS
SELECT v.id, v.field, f.sort_order AS field_order, f.page_path, v.stat_name, v.stat_table, v.measure,
       v.area, v.area_level, v.area_code, v.chocho_code, c.chiiki AS chocho_chiiki,
       v.population_scope, v.age_group, v.category, v.as_of, v.period_start, v.period_end, v.time_text,
       v.value, v.unit, v.note, v.source_id, s.url AS source_url, s.title AS source_title,
       COALESCE(s.publisher_short, s.publisher) AS source_publisher, s.retrieved_on AS source_retrieved_on
FROM stat_value v
JOIN stat_field f ON f.field = v.field
JOIN source s ON s.id = v.source_id
LEFT JOIN chocho c ON c.code = v.chocho_code;

CREATE VIEW v_facility AS
SELECT fc.id, fc.field, f.page_path, fc.facility_key, fc.kind, fc.name, fc.address, fc.chiiki, fc.lat, fc.lon, fc.coord_source,
       fc.as_of, fc.time_text, fc.detail, fc.note, fc.source_id, s.url AS source_url, s.title AS source_title,
       COALESCE(s.publisher_short, s.publisher) AS source_publisher,
       (SELECT count(DISTINCT x.field) FROM facility x WHERE x.facility_key = fc.facility_key) AS n_fields_same_place
FROM facility fc
JOIN stat_field f ON f.field = fc.field
JOIN source s ON s.id = fc.source_id;
