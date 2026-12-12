-- サイトに出す表（site）と、手元だけの表（priv）。v3 2026-12-09
-- site はサイトに出す。OSS データには、許諾した人の行だけ入る（site.v_dist_<表> が選ぶ。export.py --publish が使う）
-- priv はサイトにも OSS データにも出さない
-- v2 からの変更: priv.speech_body を外した（会議録の全文は持たない。12/9 運営者）
-- 12/9 運営者「順番が逆」: 公約の原文を priv から site へ移した（site.pledge_text・site.party_pledge_text）。
--                       原文のある場所（文書・番号・ページ・リンク）は pub.pledge_source・pub.party_pledge に置き、OSS データに必ず入れる

-- =====================================================================
-- priv（手元だけ）
-- =====================================================================
CREATE TABLE priv.source_local (                      -- 集めた生のページの置き場所
  source_id   TEXT PRIMARY KEY REFERENCES pub.source(id),
  local_path  TEXT NOT NULL,                        -- research/_raw/… の保存物
  note        TEXT
);

CREATE TABLE priv.report_body (                       -- 投稿の本文（取れた範囲）
  activity_report_id  TEXT PRIMARY KEY REFERENCES pub.activity_report(id),
  body                TEXT NOT NULL,
  is_truncated        BOOLEAN                       -- 途中で切れているか（「Show more」など）。NULL＝分からない
);

CREATE TABLE priv.inquiry_private (
  inquiry_id       TEXT PRIMARY KEY REFERENCES pub.inquiry(id),
  private_contact  TEXT,                            -- 私的に知った連絡先
  withheld_answer  TEXT                             -- 公開を断られた答えの原文
);

CREATE TABLE priv.correction_requester (
  correction_id  TEXT PRIMARY KEY REFERENCES pub.correction(id),
  name           TEXT,
  contact        TEXT
);

-- =====================================================================
-- site（サイトに出す。OSS データには許諾した人の行だけ）
-- =====================================================================
-- 公約の原文（運営者 12/9）。サイトには原文のまま出す（掲載のお知らせ。削除の申し出があれば出典リンクだけ）
-- 1つの項目に、文書ごと（マニフェスト・選挙公報…）の原文を持てる。原文のある場所は pub.pledge_source
-- 原文は文章だけ。語句を足さない・つなぎ直さない。公報のレイアウト・図は持たない（法務の確認 12/9）
CREATE TABLE site.pledge_text (
  pledge_item_id  TEXT NOT NULL,
  source_id       TEXT NOT NULL,
  text            TEXT NOT NULL,                    -- 原文のまま
  budget_basis    TEXT,                             -- 予算の内訳（原文）
  PRIMARY KEY (pledge_item_id, source_id),
  FOREIGN KEY (pledge_item_id, source_id) REFERENCES pub.pledge_source(pledge_item_id, source_id)
);
COMMENT ON TABLE site.pledge_text IS '公約の原文（サイトに出す。OSS データには再配布の許諾がある人の分だけ）';

CREATE TABLE site.party_pledge_text (
  party_pledge_id  TEXT PRIMARY KEY REFERENCES pub.party_pledge(id),
  text             TEXT NOT NULL                    -- 原文のまま
);
COMMENT ON TABLE site.party_pledge_text IS '政党の公約の原文（サイトに出す。OSS データには再配布の許諾がある政党の分だけ）';

CREATE TABLE site.person_photo (
  person_id      TEXT PRIMARY KEY REFERENCES pub.person(id),
  permission_id  TEXT NOT NULL REFERENCES pub.permission(id),  -- 「写真の掲載」の許諾の行
  photo_url      TEXT NOT NULL,                     -- サイトに置いた画像の場所
  credit         TEXT,                              -- 撮影者・提供者の表示
  provided_on    DATE,
  note           TEXT
);
COMMENT ON TABLE site.person_photo IS '写真（許諾の範囲でサイトに出す。OSS データには「写真のOSS再配布」の許諾がある人の分だけ）';
