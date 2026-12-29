-- ビュー（導いた値）。v3 2026-12-09。04 §4、05 §5
-- 表を消さずに作り直せるよう、全部 DROP してから作る（load.py --views-only でこのファイルだけ流せる）

DROP VIEW IF EXISTS site.v_withheld, site.v_dist_person_photo, site.v_person_photo,
                    site.v_dist_party_pledge_text, site.v_party_pledge_text,
                    site.v_dist_pledge_text, site.v_pledge_text, site.v_pledge_verbatim CASCADE;
DROP VIEW IF EXISTS pub.v_person_source, pub.v_pledge_verbatim, pub.v_activity_summary, pub.v_activity_summary_candidate, pub.v_activity_count,
                    pub.v_faction_opposed, pub.v_election_summary, pub.v_term_count_check,
                    pub.v_person_overview, pub.v_current_affiliation, pub.v_vote_uncertain,
                    pub.v_person_vote, pub.v_term_bounds, pub.v_affiliation_bounds CASCADE;

-- ---------------------------------------------------------------------
-- 下ごしらえ：期間を「いたかもしれない／確かにいた」の境目に直す。期間は [始まり, 終わり)
--   s_poss: 入ったかもしれない一番早い日 / s_sure: 確かに入っていた日
--   e_poss: いたかもしれない一番遅い境目  / e_sure: 確かにいた境目
--   続いている（is_ongoing TRUE）なら終わりは無限。分からない（NULL）で終わりの日も無いなら、
--   「いたかもしれない」は無限、「確かにいた」は -無限（確かな日が無い）
-- ---------------------------------------------------------------------
CREATE VIEW pub.v_affiliation_bounds AS
SELECT a.id AS affiliation_id, a.person_id, a.org_id, o.kind AS org_kind,
       COALESCE(a.start_earliest, '-infinity'::date)                         AS s_poss,
       COALESCE(a.start_latest,   'infinity'::date)                          AS s_sure,
       CASE WHEN a.is_ongoing THEN 'infinity'::date
            ELSE COALESCE(a.end_latest, 'infinity'::date) END                AS e_poss,
       CASE WHEN a.is_ongoing THEN 'infinity'::date
            ELSE COALESCE(a.end_earliest, '-infinity'::date) END             AS e_sure
FROM pub.affiliation a JOIN pub.org o ON o.id = a.org_id;
COMMENT ON VIEW pub.v_affiliation_bounds IS '下ごしらえ：所属の期間の境目';

CREATE VIEW pub.v_term_bounds AS
SELECT t.id AS term_id, t.person_id,
       COALESCE(t.start_earliest, '-infinity'::date)                         AS s_poss,
       COALESCE(t.start_latest,   'infinity'::date)                          AS s_sure,
       CASE WHEN t.is_ongoing THEN 'infinity'::date
            ELSE COALESCE(t.end_latest, 'infinity'::date) END                AS e_poss,
       CASE WHEN t.is_ongoing THEN 'infinity'::date
            ELSE COALESCE(t.end_earliest, '-infinity'::date) END             AS e_sure
FROM pub.term t
JOIN pub.candidacy c ON c.id = t.candidacy_id
JOIN pub.election e ON e.id = c.election_id
WHERE e.office = '区議会議員';                                               -- 区長の任期は入れない（2026-12-18 B15。区長に全会一致の導出を付けない）
COMMENT ON VIEW pub.v_term_bounds IS '下ごしらえ：議員の任期の境目（区長の任期は入れない）';

-- ---------------------------------------------------------------------
-- 個人の賛否（全部）：記録・申告 ＋ 導出
--  導出1 会派の賛否から：議決の日の所属会派の賛否を当てる。議決の幅と所属の境目の幅が重なれば「不確定」
--        不確定でも、候補の会派がそろって同じ賛否なら、その賛否を出す（運営者 12/9）。割れていれば空
--  導出2 全会一致から：会議録で出席が確かめられた人だけ「賛成」。確かめられない人は「全会一致（出席未確認）」（運営者 12/9）
--  導出しない：無記名投票／本人の懲罰の議決（地方自治法117条の除斥）
--  欠席（12/9 収集D の統合で足した。D fixes §4）：議決の会議（decision.meeting_id）の出欠が「欠席」の人は、
--        全会一致でない議決（会派の賛否・無記名投票・記録の無い請願）でも「欠席」（derived_from＝会議録の出欠（欠席））。
--        会派の賛否から「賛成」などを出さない。全会一致の議決は導出2 が出欠を見る。除斥が先。記録・申告（退席など）が勝つ
--        出欠の行が無い（会議録が未公開）・出席・遅刻・早退は今までどおり（会派の賛否から。遅刻・早退は今のデータに無い：checks.sql）
--  basis_rank：1 記録 ＞ 2 本人の申告 ＞ 3 導出（04 §4-1 の7）
--  1人・1つの議決に1行（12/9 UI の直し、05 §14 #17）：いちばん強い根拠（basis_rank の小さい方）の行だけ出す。
--    例：会派が割れた 3件は、会議録の記録「賛成」が出て、導出の「不明」は出ない。前は両方出していた
--    同じ順位の行が2つある時（記録が2種類など）は、確定・賛否のある方、根拠の名前の順
-- ---------------------------------------------------------------------
CREATE VIEW pub.v_person_vote AS
WITH d AS (
  SELECT id AS decision_id, is_unanimous, ballot, meeting_id,
         COALESCE(decided_earliest, '-infinity'::date) AS d0,
         COALESCE(decided_latest,   'infinity'::date)  AS d1
  FROM pub.decision
),
recusal AS (   -- 本人の懲罰の議決は導出しない
  SELECT DISTINCT decision_id, person_id FROM pub.sanction WHERE decision_id IS NOT NULL
),
absent AS (    -- 全会一致でない議決の会議に、会議録で欠席の人（全会一致は derived_unanimous が出欠を見る）
  SELECT d.decision_id, a.person_id
  FROM d JOIN pub.meeting_attendance a ON a.meeting_id = d.meeting_id AND a.status = '欠席'
  WHERE NOT d.is_unanimous
    AND NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = d.decision_id AND r.person_id = a.person_id)
),
cand AS (      -- 会派の賛否がある議決 × その日にいたかもしれない会派
  SELECT d.decision_id, b.person_id, b.org_id,
         bool_or(b.s_sure <= d.d0 AND b.e_sure > d.d1) AS org_sure
  FROM d
  JOIN pub.v_affiliation_bounds b
    ON b.org_kind = '会派' AND b.s_poss <= d.d1 AND b.e_poss > d.d0
  WHERE NOT d.is_unanimous AND d.ballot = '通常'
    AND EXISTS (SELECT 1 FROM pub.faction_vote fv WHERE fv.decision_id = d.decision_id)
    AND EXISTS (SELECT 1 FROM pub.v_term_bounds tb WHERE tb.person_id = b.person_id)   -- 任期の記録の無い元議員（会派の役職のためだけに所属の行がある人）には導出しない（2026-12-29 B48）
  GROUP BY d.decision_id, b.person_id, b.org_id          -- 同じ会派の行が2つあっても1つに数える
),
per AS (
  SELECT c.decision_id, c.person_id,
         count(*)                              AS n_orgs,
         bool_or(c.org_sure)                   AS any_sure,
         array_agg(c.org_id ORDER BY c.org_id) AS candidate_org_ids
  FROM cand c GROUP BY c.decision_id, c.person_id
),
derived_faction AS (
  SELECT p.decision_id, p.person_id,
         CASE WHEN p.n_orgs = 1 AND p.any_sure THEN '確定' ELSE '不確定' END AS certainty,
         p.candidate_org_ids,
         (SELECT CASE WHEN count(DISTINCT fv.choice) = 1 AND count(*) = p.n_orgs
                      THEN min(fv.choice) END
            FROM pub.faction_vote fv
           WHERE fv.decision_id = p.decision_id AND fv.org_id = ANY (p.candidate_org_ids)) AS choice
  FROM per p
  WHERE NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = p.decision_id AND r.person_id = p.person_id)
    AND NOT EXISTS (SELECT 1 FROM absent ab WHERE ab.decision_id = p.decision_id AND ab.person_id = p.person_id)
),
derived_unanimous AS (   -- 全会一致：その日に任期の中にいたかもしれない人
  SELECT d.decision_id, tb.person_id,
         bool_or(tb.s_sure <= d.d0 AND tb.e_sure > d.d1) AS in_term_sure,
         max(a.status) AS attendance               -- (meeting_id, person_id) は一意なので1つ
  FROM d
  JOIN pub.v_term_bounds tb ON tb.s_poss <= d.d1 AND tb.e_poss > d.d0
  LEFT JOIN pub.meeting_attendance a ON a.meeting_id = d.meeting_id AND a.person_id = tb.person_id
  WHERE d.is_unanimous AND d.ballot = '通常'
    AND NOT EXISTS (SELECT 1 FROM recusal r WHERE r.decision_id = d.decision_id AND r.person_id = tb.person_id)
  GROUP BY d.decision_id, tb.person_id
),
allv AS (      -- 記録・申告・導出を全部並べる（ここでは1つの議決に行が2つ以上あり得る）
SELECT pv.decision_id, pv.person_id, pv.choice::text AS choice, pv.basis,
       NULL::text AS derived_from, '確定'::text AS certainty, NULL::text[] AS candidate_org_ids,
       pv.choice::text AS display_text,
       CASE WHEN pv.basis = '本人の申告' THEN 2 ELSE 1 END AS basis_rank,
       pv.source_id
FROM pub.person_vote pv
UNION ALL
SELECT df.decision_id, df.person_id, df.choice::text, '導出', '会派の賛否', df.certainty, df.candidate_org_ids,
       CASE WHEN df.choice IS NOT NULL AND df.certainty = '確定' THEN df.choice::text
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
)
SELECT DISTINCT ON (a.decision_id, a.person_id)
       a.decision_id, a.person_id, a.choice, a.basis, a.derived_from, a.certainty, a.candidate_org_ids,
       a.display_text, a.basis_rank, a.source_id
FROM allv a
ORDER BY a.decision_id, a.person_id, a.basis_rank, (a.certainty = '確定') DESC, (a.choice IS NOT NULL) DESC, a.basis;
COMMENT ON VIEW pub.v_person_vote IS '個人の賛否（1人・1つの議決に1行。記録＞申告＞導出の強い方）。basis=導出 は画面で必ず「導出値」と書く。display_text が画面の文字';

-- 不確定になった導出（未確認事項・照会を作るため）
CREATE VIEW pub.v_vote_uncertain AS
SELECT decision_id, person_id, derived_from, candidate_org_ids, choice, display_text
FROM pub.v_person_vote
WHERE basis = '導出' AND certainty = '不確定';
COMMENT ON VIEW pub.v_vote_uncertain IS '不確定になった導出の一覧';

-- 今の所属（会派・党籍）。続いているか分からない（NULL）ものも「未確認」として出す
CREATE VIEW pub.v_current_affiliation AS
SELECT a.person_id, a.org_id, o.kind AS org_kind, o.name AS org_name, o.short_name AS org_short_name,
       a.is_ongoing, a.certainty,
       CASE WHEN a.is_ongoing THEN '続いている' ELSE '続いているか未確認' END AS status_text,
       a.id AS affiliation_id, a.source_id
FROM pub.affiliation a JOIN pub.org o ON o.id = a.org_id
WHERE a.is_ongoing IS NOT FALSE;
COMMENT ON VIEW pub.v_current_affiliation IS '今の所属（会派・党籍）';

-- 人の要約：名簿の当選回数・DB で数えた当選回数と任期・現職か
CREATE VIEW pub.v_person_overview AS
SELECT p.id AS person_id, p.display_name, p.display_kana,
       p.birth_earliest AS birth_date_if_exact,       -- 幅のときは下の birth_is_exact が FALSE
       (p.birth_earliest IS NOT NULL AND p.birth_earliest = p.birth_latest)                          AS birth_is_exact,
       p.official_term_count, p.official_term_count_as_of,
       (SELECT count(*) FROM pub.candidacy c JOIN pub.election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区議会議員'
           AND c.result IN ('当選','繰上当選','無投票当選'))                                         AS times_elected_counted,
       (SELECT count(*) FROM pub.term t JOIN pub.candidacy c ON c.id = t.candidacy_id JOIN pub.election e ON e.id = c.election_id
         WHERE t.person_id = p.id AND e.office = '区議会議員')                                       AS terms_counted,
       (SELECT count(*) FROM pub.candidacy c JOIN pub.election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区議会議員')                                       AS candidacies,
       EXISTS (SELECT 1 FROM pub.term t JOIN pub.candidacy c ON c.id = t.candidacy_id JOIN pub.election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区議会議員' AND t.is_ongoing)              AS is_incumbent,
       EXISTS (SELECT 1 FROM pub.term t JOIN pub.candidacy c ON c.id = t.candidacy_id JOIN pub.election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区議会議員')                               AS has_served,
       (SELECT t.seat_number FROM pub.term t JOIN pub.candidacy c ON c.id = t.candidacy_id JOIN pub.election e ON e.id = c.election_id
         WHERE t.person_id = p.id AND e.office = '区議会議員' AND t.is_ongoing LIMIT 1)             AS seat_number,
       (SELECT string_agg(COALESCE(ca.org_short_name, ca.org_name), '・' ORDER BY ca.org_id)
          FROM pub.v_current_affiliation ca
         WHERE ca.person_id = p.id AND ca.org_kind = '会派' AND ca.is_ongoing)                      AS current_faction,
       EXISTS (SELECT 1 FROM pub.term t JOIN pub.candidacy c ON c.id = t.candidacy_id JOIN pub.election e ON e.id = c.election_id
                WHERE t.person_id = p.id AND e.office = '区長' AND t.is_ongoing)                    AS is_mayor_incumbent,
       (SELECT count(*) FROM pub.candidacy c JOIN pub.election e ON e.id = c.election_id
         WHERE c.person_id = p.id AND e.office = '区長')                                             AS mayor_candidacies
FROM pub.person p;
COMMENT ON VIEW pub.v_person_overview IS '人の要約。当選回数の表示は名簿の値（official_term_count）を使う。当選・任期・立候補・現職（is_incumbent）は区議会議員の分だけ。区長は is_mayor_incumbent・mayor_candidacies（2026-12-18 B15）';

-- 名簿の当選回数と、DB で数えた当選回数の突き合わせ（04 §4-2）
CREATE VIEW pub.v_term_count_check AS
SELECT o.person_id, o.display_name, o.official_term_count, o.official_term_count_as_of,
       o.times_elected_counted, o.terms_counted,
       CASE WHEN o.official_term_count = o.times_elected_counted THEN '一致'
            WHEN o.official_term_count > o.times_elected_counted
              THEN '名簿の方が多い（DB に無い古い選挙・補欠選挙の当選の可能性）'
            ELSE '食い違い（DB の方が多い）' END AS check_result
FROM pub.v_person_overview o
WHERE o.official_term_count IS NOT NULL;
COMMENT ON VIEW pub.v_term_count_check IS '名簿の当選回数 と DB の当選回数の突き合わせ。一致以外は未確認事項にする';

-- 選挙の要約：候補者数・当選者数・当選者の最低得票数・次点の得票
CREATE VIEW pub.v_election_summary AS
SELECT e.id AS election_id, e.vote_date, e.seats,
       count(c.id) FILTER (WHERE c.result IS NOT NULL)                                       AS candidates,
       count(c.id) FILTER (WHERE c.result IN ('当選','繰上当選','無投票当選'))                 AS winners,
       min(c.votes) FILTER (WHERE c.result IN ('当選','繰上当選','無投票当選'))                AS lowest_winner_votes,
       max(c.votes) FILTER (WHERE c.result = '落選')                                         AS runner_up_votes
FROM pub.election e LEFT JOIN pub.candidacy c ON c.election_id = e.id
GROUP BY e.id, e.vote_date, e.seats;
COMMENT ON VIEW pub.v_election_summary IS '選挙の要約（立候補から数える）';

-- 会派として反対した議決（可決・同意などの側に回らなかった）
CREATE VIEW pub.v_faction_opposed AS
SELECT fv.org_id, fv.decision_id, d.bill_id, b.title, d.result, fv.label_at_time, d.source_id
FROM pub.faction_vote fv
JOIN pub.decision d ON d.id = fv.decision_id
JOIN pub.bill b     ON b.id = d.bill_id
WHERE fv.choice = '反対'
  AND d.result IN ('原案可決','修正可決','原案同意','原案承認','原案認定','採択');
COMMENT ON VIEW pub.v_faction_opposed IS '会派として反対した議決';

-- 活動の件数：人 × 基準の版 × 年 × 種類 × 判定（年は活動の始まりの日。幅なら早い方）
CREATE VIEW pub.v_activity_count AS
SELECT j.person_id, j.rubric_version_id, rv.version,
       extract(year FROM COALESCE(a.start_earliest, a.start_latest))::int AS year,
       a.kind, j.verdict, count(*) AS n
FROM pub.activity_judgment j
JOIN pub.activity a ON a.id = j.activity_id
JOIN pub.rubric_version rv ON rv.id = j.rubric_version_id
GROUP BY j.person_id, j.rubric_version_id, rv.version, 4, a.kind, j.verdict;
COMMENT ON VIEW pub.v_activity_count IS '活動の件数（基準の版ごと）';

-- 活動の要約（人 × 活動に 1 つ）。報告がいくつもある時は、次の順で 1 つ（同じ順の中では早い報告）
--   0 参加・実施の様子が分かる実施報告 → 1 参加・実施の様子が分かる続報（実施報告がある活動だけ） → 2 ほかの実施報告 → 3 続報 → 4 受付のみ → 5 告知。0 と 1 は、活動の始まりの日より後の報告だけ
--   「様子が分からない」（weak）は、始まる前・着く前の報告（向かう・始まる・準備中など）と、終わりが 紹介・案内・予定・呼びかけ などで、参加・実施の語が無い物（B34）
-- 一覧に載っているというだけの要約（活動報告の一覧の項目など）と、中身の無い投稿の要約は使わない（B33）
-- 候補の一覧（B35）：rank_no はこの順。is_alternative = 1 は、前の候補が題と場所の繰り返しだけの時に、代わりに使ってよい物
--   （活動の始まりの日より後の実施報告と、様子が分かる続報。告知・受付のみと、参加・実施の中身を言っていない書き方の物は使わない）
--   始まりの日が後の端だけ分かる活動は、報告の活動の日（event_on）が投稿日より後でない実施報告も使ってよい（done_on_day。B36）
CREATE VIEW pub.v_activity_summary_candidate AS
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
    FROM pub.activity_report r
    JOIN pub.activity a ON a.id = r.activity_id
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
COMMENT ON VIEW pub.v_activity_summary_candidate IS '活動の要約の候補（人 × 活動ごとに、使う順の番号 rank_no つき）。1 番目が題と場所の繰り返しだけの時は、is_alternative が 1 の次の候補を使う';

-- 活動の要約（人 × 活動に 1 つ）＝候補の 1 番目。題と場所の繰り返しだけの物は、サイトと MCP が次の候補に替える（B35）
CREATE VIEW pub.v_activity_summary AS
SELECT activity_id, person_id, activity_report_id, report_type, posted_on, summary
FROM pub.v_activity_summary_candidate
WHERE rank_no = 1;
COMMENT ON VIEW pub.v_activity_summary IS '活動の要約（人 × 活動に 1 つ。参加・実施の様子が分かる報告を優先し、その中で早いもの）。題の繰り返しだけの時の次の候補は v_activity_summary_candidate';

-- ---------------------------------------------------------------------
-- site のビュー（12/9 運営者「順番が逆」）
--   v_<表>       サイトに出すもの（画面用）
--   v_dist_<表>  OSS データに入れてよい行だけ。列は表と同じ。export.py --publish はこれを site/<表>.csv に書く
--                v_dist_ が無い site の表は、OSS データに1行も入れない
--   v_withheld   OSS データに入れなかったものと、取れる場所の一覧（export.py が withheld.csv に書く）
-- pub のビューは site・priv を読まない（checks.sql で確かめる）
-- ---------------------------------------------------------------------

-- 公約の原文（サイト用）。お知らせ方式：原文のまま出す。削除の申し出があれば、出典リンクだけ
CREATE VIEW site.v_pledge_text AS
SELECT ps.pledge_item_id, ps.source_id, c.person_id, pi.candidacy_id, pi.seq, pi.kind AS item_kind,
       ps.locator, ps.page, COALESCE(ps.url, s.url) AS url, s.title AS source_title, s.publisher_short,
       ps.is_excerpt,
       COALESCE(n.status, '未送付') AS notice_status,
       (n.removal = '削除申出') IS TRUE AS removal_requested,
       CASE WHEN n.removal = '削除申出' THEN '出典リンクだけ（削除の申し出）'
            WHEN t.text IS NULL         THEN '出典リンクだけ（原文が未入力）'
            WHEN ps.is_excerpt          THEN '原文（抜粋）'
            ELSE '原文' END AS display,
       CASE WHEN n.removal = '削除申出' THEN NULL ELSE t.text END AS text,
       CASE WHEN n.removal = '削除申出' THEN NULL ELSE t.budget_basis END AS budget_basis
FROM pub.pledge_source ps
JOIN pub.pledge_item pi ON pi.id = ps.pledge_item_id
JOIN pub.candidacy c    ON c.id = pi.candidacy_id
JOIN pub.source s       ON s.id = ps.source_id
LEFT JOIN site.pledge_text t  ON t.pledge_item_id = ps.pledge_item_id AND t.source_id = ps.source_id
LEFT JOIN pub.pledge_notice n ON n.person_id = c.person_id;
COMMENT ON VIEW site.v_pledge_text IS '公約の原文（サイト用）。display が画面の出し方。削除の申し出があれば text は空で出典リンクだけ';

-- 公約の原文（OSS データ用）：「公約の原文のOSS再配布」の許諾があり、削除の申し出が無い人の分だけ
CREATE VIEW site.v_dist_pledge_text AS
SELECT t.pledge_item_id, t.source_id, t.text, t.budget_basis
FROM site.pledge_text t
JOIN pub.pledge_item pi ON pi.id = t.pledge_item_id
JOIN pub.candidacy c    ON c.id = pi.candidacy_id
WHERE EXISTS (SELECT 1 FROM pub.permission m WHERE m.person_id = c.person_id AND m.kind = '公約の原文のOSS再配布' AND m.status = '許諾あり')
  AND NOT EXISTS (SELECT 1 FROM pub.pledge_notice n WHERE n.person_id = c.person_id AND n.removal = '削除申出');
COMMENT ON VIEW site.v_dist_pledge_text IS '公約の原文のうち OSS データに入れてよい行';

-- 政党の公約の原文（サイト用・OSS データ用）。考え方は本人の公約と同じ
CREATE VIEW site.v_party_pledge_text AS
SELECT pp.id AS party_pledge_id, pp.org_id, pp.election_id, pp.seq, pp.locator, pp.page,
       COALESCE(pp.url, s.url) AS url, s.title AS source_title, pp.is_excerpt,
       COALESCE(n.status, '未送付') AS notice_status,
       (n.removal = '削除申出') IS TRUE AS removal_requested,
       CASE WHEN n.removal = '削除申出' THEN '出典リンクだけ（削除の申し出）'
            WHEN t.text IS NULL         THEN '出典リンクだけ（原文が未入力）'
            WHEN pp.is_excerpt          THEN '原文（抜粋）'
            ELSE '原文' END AS display,
       CASE WHEN n.removal = '削除申出' THEN NULL ELSE t.text END AS text
FROM pub.party_pledge pp
JOIN pub.source s ON s.id = pp.source_id
LEFT JOIN site.party_pledge_text t ON t.party_pledge_id = pp.id
LEFT JOIN pub.pledge_notice n ON n.org_id = pp.org_id;
COMMENT ON VIEW site.v_party_pledge_text IS '政党の公約の原文（サイト用）';

CREATE VIEW site.v_dist_party_pledge_text AS
SELECT t.party_pledge_id, t.text
FROM site.party_pledge_text t
JOIN pub.party_pledge pp ON pp.id = t.party_pledge_id
WHERE EXISTS (SELECT 1 FROM pub.permission m WHERE m.org_id = pp.org_id AND m.kind = '公約の原文のOSS再配布' AND m.status = '許諾あり')
  AND NOT EXISTS (SELECT 1 FROM pub.pledge_notice n WHERE n.org_id = pp.org_id AND n.removal = '削除申出');
COMMENT ON VIEW site.v_dist_party_pledge_text IS '政党の公約の原文のうち OSS データに入れてよい行';

-- 写真（サイト用）：「写真の掲載」の許諾があるものだけ
-- 写真（サイト用）：本人が公開している写真（公式サイトのプロフィールなど）は許諾を求めずに出す（運営者 12/9「基本出す」）
--   出さないのは、本人が断った時（写真の掲載が「許諾なし」）だけ。削除の申し出はこの状態にして 24 時間以内に消える
CREATE VIEW site.v_person_photo AS
SELECT ph.person_id, ph.photo_url, ph.credit, m.scope_note
FROM site.person_photo ph
JOIN pub.permission m ON m.id = ph.permission_id
WHERE m.person_id = ph.person_id AND m.kind = '写真の掲載' AND m.status <> '許諾なし';
COMMENT ON VIEW site.v_person_photo IS '写真（本人が断ったもの以外）';

-- 写真（OSS データ用）：「写真の掲載」と「写真のOSS再配布」の両方の許諾がある人だけ（ふつうは 0 行）
CREATE VIEW site.v_dist_person_photo AS
SELECT ph.person_id, ph.permission_id, ph.photo_url, ph.credit, ph.provided_on, ph.note
FROM site.person_photo ph
JOIN pub.permission m ON m.id = ph.permission_id
WHERE m.person_id = ph.person_id AND m.kind = '写真の掲載' AND m.status = '許諾あり'
  AND EXISTS (SELECT 1 FROM pub.permission r WHERE r.person_id = ph.person_id AND r.kind = '写真のOSS再配布' AND r.status = '許諾あり');
COMMENT ON VIEW site.v_dist_person_photo IS '写真のうち OSS データに入れてよい行';

-- OSS データに入れなかったものと、取れる場所（運営者 12/9「ここから自分で取ってね」）
--   文章は url（直接のリンク）と、locator・page（文書の中の場所）を必ず持つ（checks.sql で確かめる）
--   個人の情報（priv.inquiry_private・priv.correction_requester）と、手元のファイルの場所（priv.source_local）は載せない
CREATE VIEW site.v_withheld AS
SELECT 'site.pledge_text'::text AS withheld_table, t.pledge_item_id || '|' || t.source_id AS row_key,
       '文章'::text AS kind, 'text;budget_basis'::text AS withheld_columns,
       '公約の原文（本人の OSS 再配布の許諾が無い）'::text AS why,
       c.person_id, NULL::text AS org_id, 'pledge_source'::text AS pointer_table,
       t.source_id, COALESCE(ps.url, s.url) AS url, ps.locator, ps.page
FROM site.pledge_text t
JOIN pub.pledge_source ps ON ps.pledge_item_id = t.pledge_item_id AND ps.source_id = t.source_id
JOIN pub.source s         ON s.id = t.source_id
JOIN pub.pledge_item pi   ON pi.id = t.pledge_item_id
JOIN pub.candidacy c      ON c.id = pi.candidacy_id
WHERE NOT EXISTS (SELECT 1 FROM site.v_dist_pledge_text d WHERE d.pledge_item_id = t.pledge_item_id AND d.source_id = t.source_id)
UNION ALL
SELECT 'site.party_pledge_text', t.party_pledge_id, '文章', 'text', '政党の公約の原文（政党の OSS 再配布の許諾が無い）',
       NULL, pp.org_id, 'party_pledge', pp.source_id, COALESCE(pp.url, s.url), pp.locator, pp.page
FROM site.party_pledge_text t
JOIN pub.party_pledge pp ON pp.id = t.party_pledge_id
JOIN pub.source s        ON s.id = pp.source_id
WHERE NOT EXISTS (SELECT 1 FROM site.v_dist_party_pledge_text d WHERE d.party_pledge_id = t.party_pledge_id)
UNION ALL
SELECT 'site.person_photo', ph.person_id, '写真', 'photo_url;credit', '写真（OSS 再配布の許諾が無い。サイトの人のページで見られる）',
       ph.person_id, NULL, 'person', NULL, NULL, NULL, NULL
FROM site.person_photo ph
WHERE NOT EXISTS (SELECT 1 FROM site.v_dist_person_photo d WHERE d.person_id = ph.person_id)
UNION ALL
SELECT 'priv.report_body', b.activity_report_id, '文章', 'body', 'X などの投稿の本文（ほかの人のアカウント名が入ることがある）',
       ar.person_id, NULL, 'activity_report', ar.source_id, s.url, NULL, NULL
FROM priv.report_body b
JOIN pub.activity_report ar ON ar.id = b.activity_report_id
JOIN pub.source s           ON s.id = ar.source_id;
COMMENT ON VIEW site.v_withheld IS 'OSS データに入れなかったものと、取れる場所（url・locator・page）';

-- 人ごとの出典の一覧（「出典・訂正履歴」の欄）：その人の行の原則の出典 ＋ fact_source
CREATE VIEW pub.v_person_source AS
WITH rows AS (
  SELECT 'person' AS t, id, id AS person_id, source_id FROM pub.person
  UNION ALL SELECT 'person_name', id, person_id, source_id FROM pub.person_name
  UNION ALL SELECT 'external_id', id, person_id, source_id FROM pub.external_id
  UNION ALL SELECT 'contact', id, person_id, source_id FROM pub.contact
  UNION ALL SELECT 'candidacy', id, person_id, source_id FROM pub.candidacy
  UNION ALL SELECT 'term', id, person_id, source_id FROM pub.term
  UNION ALL SELECT 'affiliation', id, person_id, source_id FROM pub.affiliation
  UNION ALL SELECT 'org_role', r.id, a.person_id, r.source_id FROM pub.org_role r JOIN pub.affiliation a ON a.id = r.affiliation_id
  UNION ALL SELECT 'career', id, person_id, source_id FROM pub.career
  UNION ALL SELECT 'occupation_claim', id, person_id, source_id FROM pub.occupation_claim
  UNION ALL SELECT 'committee_member', id, person_id, source_id FROM pub.committee_member
  UNION ALL SELECT 'speech', id, person_id, source_id FROM pub.speech
  UNION ALL SELECT 'person_vote', id, person_id, source_id FROM pub.person_vote
  UNION ALL SELECT 'sanction', id, person_id, source_id FROM pub.sanction
  UNION ALL SELECT 'expense_report', id, person_id, source_id FROM pub.expense_report WHERE person_id IS NOT NULL
  UNION ALL SELECT 'media_account', id, person_id, source_id FROM pub.media_account
  UNION ALL SELECT 'media_snapshot', s.id, m.person_id, s.source_id FROM pub.media_snapshot s JOIN pub.media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'media_monthly', s.id, m.person_id, s.source_id FROM pub.media_monthly s JOIN pub.media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'media_collection', s.id, m.person_id, s.source_id FROM pub.media_collection s JOIN pub.media_account m ON m.id = s.media_account_id
  UNION ALL SELECT 'activity_report', id, person_id, source_id FROM pub.activity_report
  UNION ALL SELECT 'activity_participant', id, person_id, source_id FROM pub.activity_participant
  UNION ALL SELECT 'pledge_item', pi.id, c.person_id, pi.source_id FROM pub.pledge_item pi JOIN pub.candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'pledge_followup', f.id, c.person_id, f.source_id FROM pub.pledge_followup f JOIN pub.pledge_item pi ON pi.id = f.pledge_item_id JOIN pub.candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'pledge_indicator', i.id, c.person_id, i.source_id FROM pub.pledge_indicator i JOIN pub.pledge_item pi ON pi.id = i.pledge_item_id JOIN pub.candidacy c ON c.id = pi.candidacy_id
  UNION ALL SELECT 'published_policy', id, person_id, source_id FROM pub.published_policy
  UNION ALL SELECT 'candidacy_intent', id, person_id, source_id FROM pub.candidacy_intent
  UNION ALL SELECT 'election_check', id, person_id, source_id FROM pub.election_check WHERE source_id IS NOT NULL
  UNION ALL SELECT 'permission', id, person_id, source_id FROM pub.permission WHERE source_id IS NOT NULL
  UNION ALL SELECT 'executive_statement', id, person_id, source_id FROM pub.executive_statement
  UNION ALL SELECT 'mayor_expense_summary', id, person_id, source_id FROM pub.mayor_expense_summary
  UNION ALL SELECT 'mayor_trip', id, person_id, source_id FROM pub.mayor_trip
),
withfs AS (
  SELECT r.person_id, r.t, r.id, r.source_id, '原則'::text AS how, NULL::text AS target_column FROM rows r
  UNION ALL
  SELECT r.person_id, r.t, r.id, fs.source_id, fs.role, fs.target_column
  FROM rows r JOIN pub.fact_source fs ON fs.target_table = r.t AND fs.target_id = r.id
)
SELECT w.person_id, w.source_id, s.title, s.publisher, s.primary_kind, s.author_type, s.url, s.archive_url, s.retrieved_on,
       count(*) AS n_uses,
       array_agg(DISTINCT w.t ORDER BY w.t) AS used_in_tables
FROM withfs w JOIN pub.source s ON s.id = w.source_id
GROUP BY w.person_id, w.source_id, s.title, s.publisher, s.primary_kind, s.author_type, s.url, s.archive_url, s.retrieved_on;
COMMENT ON VIEW pub.v_person_source IS '人ごとの出典の一覧（行の原則の出典と fact_source）';

-- =====================================================================
-- 区の基本情報（12/15 KH3）：分野のページ・MCP が読む形
-- =====================================================================
-- 統計の値に、分野のページ・町丁の地域・出典を付けたもの（値は stat_value のまま。計算した値は入れない）
CREATE VIEW pub.v_stat_value AS
SELECT v.id, v.field, f.sort_order AS field_order, f.page_path, v.stat_name, v.stat_table, v.measure,
       v.area, v.area_level, v.area_code, v.chocho_code, c.chiiki AS chocho_chiiki,
       v.population_scope, v.age_group, v.category, v.as_of, v.period_start, v.period_end, v.time_text,
       v.value, v.unit, v.note, v.source_id, s.url AS source_url, s.title AS source_title,
       COALESCE(s.publisher_short, s.publisher) AS source_publisher, s.retrieved_on AS source_retrieved_on
FROM pub.stat_value v
JOIN pub.stat_field f ON f.field = v.field
JOIN pub.source s ON s.id = v.source_id
LEFT JOIN pub.chocho c ON c.code = v.chocho_code;
COMMENT ON VIEW pub.v_stat_value IS '区の基本情報の統計の値（分野のページ・町丁の地域・出典つき）';

-- 施設・場所の一覧に出典を付け、同じ場所（facility_key）が出る分野の数を添えたもの
CREATE VIEW pub.v_facility AS
SELECT fc.id, fc.field, f.page_path, fc.facility_key, fc.kind, fc.name, fc.address, fc.chiiki, fc.lat, fc.lon, fc.coord_source,
       fc.as_of, fc.time_text, fc.detail, fc.note, fc.source_id, s.url AS source_url, s.title AS source_title,
       COALESCE(s.publisher_short, s.publisher) AS source_publisher,
       (SELECT count(DISTINCT x.field) FROM pub.facility x WHERE x.facility_key = fc.facility_key) AS n_fields_same_place
FROM pub.facility fc
JOIN pub.stat_field f ON f.field = fc.field
JOIN pub.source s ON s.id = fc.source_id;
COMMENT ON VIEW pub.v_facility IS '区の基本情報の施設・場所の一覧（出典つき。n_fields_same_place は同じ場所が出る分野の数＝数えた値）';
