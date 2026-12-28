-- 索引と、後から足す外部キー。v3 2026-12-09（05 §6）
-- 主キー・一意の決まりには自動で索引ができる。ここでは「人で引く」「議決で引く」「日付で引く」列に足す。
-- データは数万行の見込みなので、足しすぎない（CSV の読み込みを遅くしない）

-- 表の並びの都合で後回しにした外部キー
ALTER TABLE pub.permission ADD CONSTRAINT permission_inquiry_fk FOREIGN KEY (inquiry_id) REFERENCES pub.inquiry(id);
ALTER TABLE pub.pledge_notice ADD CONSTRAINT pledge_notice_inquiry_fk FOREIGN KEY (inquiry_id) REFERENCES pub.inquiry(id);

-- 個人ページ（人の ID で引く）
CREATE INDEX ON pub.person_name (person_id);
CREATE INDEX ON pub.external_id (person_id);
CREATE INDEX ON pub.contact (person_id);
CREATE INDEX ON pub.candidacy (person_id);
CREATE INDEX ON pub.term (person_id);
CREATE INDEX ON pub.affiliation (person_id);
CREATE INDEX ON pub.affiliation (org_id);
CREATE INDEX ON pub.org_role (affiliation_id);
CREATE INDEX ON pub.career (person_id);
CREATE INDEX ON pub.occupation_claim (person_id);
CREATE INDEX ON pub.committee_member (person_id);
CREATE INDEX ON pub.committee_member (committee_id);
CREATE INDEX ON pub.speech (person_id);
CREATE INDEX ON pub.speech (meeting_id);
CREATE INDEX ON pub.speech_remark (speaker_person_id);
CREATE INDEX ON pub.person_vote (person_id);
CREATE INDEX ON pub.sanction (person_id);
CREATE INDEX ON pub.expense_report (person_id);
CREATE INDEX ON pub.media_account (person_id);
CREATE INDEX ON pub.media_snapshot (media_account_id, as_of);
CREATE INDEX ON pub.media_collection (media_account_id);
CREATE INDEX ON pub.activity_participant (person_id);
CREATE INDEX ON pub.activity_report (person_id);
CREATE INDEX ON pub.activity_report (activity_id);
CREATE INDEX ON pub.activity_judgment (person_id, rubric_version_id);
CREATE INDEX ON pub.pledge_item (candidacy_id);
CREATE INDEX ON pub.pledge_followup (pledge_item_id);
CREATE INDEX ON pub.score (person_id);
CREATE INDEX ON pub.open_item (person_id);
CREATE INDEX ON pub.permission (person_id);
CREATE INDEX ON pub.permission (org_id);
CREATE INDEX ON pub.meeting_attendance (person_id);

-- 議会全体（議決・会派・会期・日付で引く）
CREATE INDEX ON pub.bill (session_id);
CREATE INDEX ON pub.decision (bill_id);
CREATE INDEX ON pub.decision (meeting_id);
CREATE INDEX ON pub.decision (decided_earliest, decided_latest);
CREATE INDEX ON pub.faction_vote (org_id);
CREATE INDEX ON pub.faction_stance (org_id);
CREATE INDEX ON pub.faction_stance (session_id);
CREATE INDEX ON pub.meeting (session_id);
CREATE INDEX ON pub.meeting (held_on);
CREATE INDEX ON pub.org_alias (alias);
CREATE INDEX ON pub.candidacy_status (candidacy_id);
CREATE INDEX ON pub.endorsement (candidacy_id);
CREATE INDEX ON pub.election_precinct (election_id);

-- 出典の紐付け（どの行に付いた出典かで引く）
CREATE INDEX ON pub.fact_source (source_id);
CREATE INDEX ON pub.correction (target_table, target_id);

-- 区の基本情報（12/15 KH3）：分野ごとのページ・MCP が分野と統計で引く
CREATE INDEX ON pub.stat_value (field, stat_name, measure);
CREATE INDEX ON pub.stat_value (chocho_code);
CREATE INDEX ON pub.facility (field, kind);
CREATE INDEX ON pub.facility (facility_key);

-- 請願と紹介議員・立候補予定者（12/15）
CREATE INDEX ON pub.petition_introducer (person_id);
CREATE INDEX ON pub.announced_endorsement (candidate_id);
CREATE INDEX ON pub.announced_candidate (person_id);
CREATE INDEX ON pub.pledge_indicator (pledge_item_id);
CREATE INDEX ON pub.published_policy (person_id);
