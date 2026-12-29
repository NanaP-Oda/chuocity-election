-- 配る表（pub）。v3 2026-12-09（12/9 運営者の決めで、公約の原文を site へ・pledge_notice と pledge_source を足した）
-- 決まり（05 §1・§2）
--  * ID   = 表ごとの記号＋0で埋めた連番のテキスト。選挙 E2023 / 立候補 C2023-0001 だけ年を入れる
--  * 出典 = 事実の行には原則の出典 source_id（必須）。列ごとの例外と追加は fact_source
--  * 〔幅〕 = x_earliest / x_latest / x_text / x_estimated。期間は [始まり, 終わり)（終わりの日を含まない）
--  * is_ongoing = 続いているか（TRUE / FALSE / NULL＝分からない）。TRUE なら終わりの列は空
--  * 列挙は CHECK で縛る（値の一覧は 04 §1-5 と 05 §4）
--  * 日付だけ分かるものは DATE（_on）、時刻まで分かるものは TIMESTAMPTZ（_at）

-- =====================================================================
-- H. 出典（ほかの表が参照するので先に作る）
-- =====================================================================
CREATE TABLE pub.source (
  id                  TEXT PRIMARY KEY CHECK (id ~ '^S[0-9]{6,}$'),
  url                 TEXT NOT NULL,
  title               TEXT NOT NULL,                 -- こちらで付けた短い題（投稿の本文を入れない）
  publisher           TEXT NOT NULL,                 -- 載っている所（中央区議会、選挙ドットコム、X…）
  publisher_short     TEXT,                          -- 画面の短い名前（区議会、本人HP…）
  author_type         TEXT NOT NULL CHECK (author_type IN ('公的機関','本人','政党','報道','第三者')),
  primary_kind        TEXT NOT NULL CHECK (primary_kind IN ('一次','二次')),
  via                 TEXT NOT NULL CHECK (via IN ('直接','保存記録','API','検索結果')),
  retrieved_on        DATE NOT NULL,                 -- 取った日（日本時間）
  retrieved_at        TIMESTAMPTZ,                   -- 時刻まで分かれば
  archive_url         TEXT,                          -- Wayback などの保存記録
  published_earliest  DATE,
  published_latest    DATE,
  published_text      TEXT,
  published_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  description         TEXT,                          -- 画面に出す説明
  reuse               TEXT NOT NULL DEFAULT '不明' CHECK (reuse IN ('自由','引用の範囲','リンクのみ','不明')),
  note                TEXT,
  CHECK (published_earliest IS NULL OR published_latest IS NULL OR published_earliest <= published_latest),
  CHECK (retrieved_at IS NULL OR (retrieved_at AT TIME ZONE 'Asia/Tokyo')::date = retrieved_on)
);
COMMENT ON TABLE pub.source IS '出典';

-- =====================================================================
-- A. 人
-- =====================================================================
CREATE TABLE pub.person (
  id                         TEXT PRIMARY KEY CHECK (id ~ '^P[0-9]{4,}$'),
  display_name               TEXT NOT NULL,
  display_kana               TEXT,
  birth_earliest             DATE,
  birth_latest               DATE,
  birth_text                 TEXT,
  birth_estimated            BOOLEAN NOT NULL DEFAULT FALSE,
  official_term_count        INT CHECK (official_term_count >= 0),  -- 区議会の議員名簿の「当選回数」（事実として持つ）
  official_term_count_as_of  DATE,                                  -- 名簿の「○月○日現在」
  source_id                  TEXT NOT NULL REFERENCES pub.source(id),
  note                       TEXT,
  CHECK (birth_earliest IS NULL OR birth_latest IS NULL OR birth_earliest <= birth_latest),
  CHECK ((official_term_count IS NULL) = (official_term_count_as_of IS NULL))
);
COMMENT ON TABLE pub.person IS '人（写真の URL は site.person_photo。OSS データには入れない）';
COMMENT ON COLUMN pub.person.official_term_count IS '議員名簿の当選回数。出典は行の原則（名簿）か fact_source の official_term_count';

CREATE TABLE pub.person_name (
  id          TEXT PRIMARY KEY CHECK (id ~ '^PN[0-9]{4,}$'),
  person_id   TEXT NOT NULL REFERENCES pub.person(id),
  name        TEXT NOT NULL,
  kind        TEXT NOT NULL CHECK (kind IN ('表示名','届出の氏名','通称','公的記録の表記','かな','旧字・異体字','別の表記')),
  where_seen  TEXT,
  source_id   TEXT NOT NULL REFERENCES pub.source(id),
  note        TEXT,
  UNIQUE (person_id, name, kind)
);
COMMENT ON TABLE pub.person_name IS '名前の表記';

CREATE TABLE pub.external_id (
  id         TEXT PRIMARY KEY CHECK (id ~ '^PX[0-9]{4,}$'),
  person_id  TEXT NOT NULL REFERENCES pub.person(id),
  system     TEXT NOT NULL CHECK (system IN ('区議会の議員名簿','区議会の発言者番号','選挙ドットコム','政治山','Wikidata','その他')),
  value      TEXT NOT NULL,
  url        TEXT,
  source_id  TEXT NOT NULL REFERENCES pub.source(id),
  note       TEXT,
  UNIQUE (system, value)
);
COMMENT ON TABLE pub.external_id IS '外部のID';

CREATE TABLE pub.contact (                            -- 本人・議会・政党が公表している連絡先だけ
  id            TEXT PRIMARY KEY CHECK (id ~ '^CT[0-9]{4,}$'),
  person_id     TEXT NOT NULL REFERENCES pub.person(id),
  kind          TEXT NOT NULL CHECK (kind IN ('事務所の電話','FAX','公式メール','問い合わせフォーム','事務所の所在地（町名まで）','その他')),
  value         TEXT NOT NULL,
  published_by  TEXT NOT NULL CHECK (published_by IN ('本人','議会','政党')),
  as_of         DATE NOT NULL,
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  UNIQUE (person_id, kind, value),
  -- 所在地は町名まで（数字・丁目・番地・号を入れない）
  CHECK (kind <> '事務所の所在地（町名まで）'
         OR (value !~ '[0-9０-９]' AND value !~ '丁目|番地|号' AND value !~ '[一二三四五六七八九十〇]番'))
);
COMMENT ON TABLE pub.contact IS '連絡先（公表されているものだけ。所在地は町名まで）';

-- =====================================================================
-- C. 所属団体（立候補が参照するので B より先）
-- =====================================================================
CREATE TABLE pub.org (
  id              TEXT PRIMARY KEY CHECK (id ~ '^O[0-9]{4,}$'),
  name            TEXT NOT NULL,
  short_name      TEXT,
  kind            TEXT NOT NULL CHECK (kind IN ('会派','政党')),
  party_type      TEXT CHECK (party_type IN ('国政政党','地域政党','その他の政治団体')),
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (party_type IS NULL OR kind = '政党'),
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL))
);
COMMENT ON TABLE pub.org IS '所属団体（会派・政党）。改称したら新しい行';

CREATE TABLE pub.org_alias (
  id          TEXT PRIMARY KEY CHECK (id ~ '^OA[0-9]{4,}$'),
  org_id      TEXT NOT NULL REFERENCES pub.org(id),
  alias       TEXT NOT NULL,                        -- 同じ書き方が2つの団体を指すことがある
  where_seen  TEXT,
  used_from   DATE,
  used_until  DATE,
  source_id   TEXT NOT NULL REFERENCES pub.source(id),
  note        TEXT,
  UNIQUE (org_id, alias),
  CHECK (used_from IS NULL OR used_until IS NULL OR used_from <= used_until)
);
COMMENT ON TABLE pub.org_alias IS '所属団体の別名';

CREATE TABLE pub.org_lineage (
  id           TEXT PRIMARY KEY CHECK (id ~ '^OL[0-9]{4,}$'),
  from_org_id  TEXT NOT NULL REFERENCES pub.org(id),
  to_org_id    TEXT NOT NULL REFERENCES pub.org(id),
  kind         TEXT NOT NULL CHECK (kind IN ('改称','合流','分裂','吸収')),
  on_earliest  DATE, on_latest DATE, on_text TEXT, on_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  source_id    TEXT NOT NULL REFERENCES pub.source(id),
  note         TEXT,
  CHECK (from_org_id <> to_org_id),
  CHECK (on_earliest IS NULL OR on_latest IS NULL OR on_earliest <= on_latest)
);
COMMENT ON TABLE pub.org_lineage IS '所属団体の変遷';

-- =====================================================================
-- B. 選挙
-- =====================================================================
CREATE TABLE pub.election (
  id                     TEXT PRIMARY KEY CHECK (id ~ '^E[0-9]{4}K?(B[0-9]+)?$'),   -- E2023, E2025B1, E2023K（区長選）
  name                   TEXT NOT NULL,
  office                 TEXT NOT NULL DEFAULT '区議会議員' CHECK (office IN ('区議会議員','区長')),   -- 2026-12-18 MAYOR（B15）
  kind                   TEXT NOT NULL CHECK (kind IN ('一般','補欠','再選挙','任期満了')),   -- 区長選は「任期満了」
  status                 TEXT NOT NULL CHECK (status IN ('予定','終了')),
  notice_date            DATE,
  vote_date              DATE NOT NULL,
  seats                  INT CHECK (seats > 0),
  electorate_male        INT CHECK (electorate_male >= 0),
  electorate_female      INT CHECK (electorate_female >= 0),
  electorate_total       INT CHECK (electorate_total >= 0),
  voters_total           INT CHECK (voters_total >= 0),
  turnout_pct            pub.d_pct,
  valid_votes            pub.d_votes,
  total_candidate_votes  pub.d_votes,
  invalid_votes          INT CHECK (invalid_votes >= 0),
  early_voters           INT CHECK (early_voters >= 0),
  absentee_voters        INT CHECK (absentee_voters >= 0),
  legal_threshold        pub.d_votes,               -- 法定得票数
  deposit_threshold      pub.d_votes,               -- 供託物没収点
  concurrent_elections   TEXT,
  source_id              TEXT NOT NULL REFERENCES pub.source(id),
  note                   TEXT,
  UNIQUE (vote_date, kind, office),
  CHECK (substr(id, 2, 4) = to_char(vote_date, 'YYYY')),
  CHECK ((id ~ '^E[0-9]{4}K') = (office = '区長')),
  CHECK (notice_date IS NULL OR notice_date < vote_date)
);
COMMENT ON TABLE pub.election IS '選挙（中央区議会議員選挙・中央区長選挙。office で分ける）';

-- 選挙の日程のうち、告示・投票のほかの公開の予定（区の選挙管理委員会のお知らせ。2026-12-28 B43）。2 つの選挙に共通の会は、選挙ごとに 1 行
CREATE TABLE pub.election_event (
  id           TEXT PRIMARY KEY CHECK (id ~ '^ED[0-9]{4,}$'),
  election_id  TEXT NOT NULL REFERENCES pub.election(id),
  kind         TEXT NOT NULL CHECK (kind IN ('立候補予定者説明会')),
  held_on      DATE NOT NULL,
  start_time   TEXT CHECK (start_time ~ '^[0-2][0-9]:[0-5][0-9]$'),   -- 始まりの時刻（日本時間）
  place        TEXT,
  detail       TEXT,                                -- 中身・出席の人数・事前の手続き（公開の文）
  source_id    TEXT NOT NULL REFERENCES pub.source(id),
  UNIQUE (election_id, kind, held_on)
);
COMMENT ON TABLE pub.election_event IS '選挙の日程（告示・投票のほかの公開の予定。立候補予定者説明会）';

CREATE TABLE pub.election_precinct (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^EP[0-9]{4,}$'),
  election_id        TEXT NOT NULL REFERENCES pub.election(id),
  precinct_no        INT NOT NULL CHECK (precinct_no > 0),
  polling_place      TEXT,
  electorate_male    INT, electorate_female INT, electorate_total INT,
  voters_male        INT, voters_female     INT, voters_total     INT,
  turnout_pct        pub.d_pct,
  early_voters       INT,
  source_id          TEXT NOT NULL REFERENCES pub.source(id),
  note               TEXT,
  UNIQUE (election_id, precinct_no)
);
COMMENT ON TABLE pub.election_precinct IS '選挙の投票区別集計';

CREATE TABLE pub.election_age_turnout (
  id                  TEXT PRIMARY KEY CHECK (id ~ '^EA[0-9]{4,}$'),
  election_id         TEXT NOT NULL REFERENCES pub.election(id),
  age_band            TEXT NOT NULL,                -- 選管の区切りのまま（20歳、21-24…）
  band_order          INT  NOT NULL,                -- 選管の表の順（並べるため。年代の文字では並ばない）
  electorate_male     INT, electorate_female INT, electorate_total INT,
  voters_male         INT, voters_female     INT, voters_total     INT,
  turnout_male_pct    pub.d_pct,
  turnout_female_pct  pub.d_pct,
  turnout_pct         pub.d_pct,
  source_id           TEXT NOT NULL REFERENCES pub.source(id),
  note                TEXT,
  UNIQUE (election_id, age_band),
  UNIQUE (election_id, band_order)
);
COMMENT ON TABLE pub.election_age_turnout IS '選挙の年代別投票率';

CREATE TABLE pub.candidacy (
  id                   TEXT PRIMARY KEY CHECK (id ~ '^C[0-9]{4}K?(B[0-9]+)?-[0-9]{4,}$'),  -- C2023-0001（DB に登録した順）・C2019K-0001（区長選）
  election_id          TEXT NOT NULL REFERENCES pub.election(id),
  person_id            TEXT NOT NULL REFERENCES pub.person(id),
  filed_name           TEXT,                        -- 届け出たときの姿（今の値で上書きしない）
  filed_kana           TEXT,
  filed_gender         TEXT CHECK (filed_gender IN ('男','女','その他・記載なし')),
  age                  INT CHECK (age BETWEEN 25 AND 120),   -- 被選挙権は25歳から
  filed_occupation     TEXT,
  filed_town           pub.d_town,                  -- 届出の住所。町名まで
  filed_party          TEXT,                        -- 届出党派（原文）。党籍ではない
  filed_party_org_id   TEXT REFERENCES pub.org(id),
  incumbency           TEXT CHECK (incumbency IN ('新','現','元')),
  ballot_no            INT,
  in_kouhou            BOOLEAN,
  votes                pub.d_votes,                 -- 按分票の小数あり
  vote_share_pct       pub.d_pct,
  vote_share_derived   BOOLEAN NOT NULL DEFAULT FALSE,
  rank                 INT CHECK (rank > 0),
  result               TEXT CHECK (result IN ('当選','落選','繰上当選','無投票当選')),
  source_id            TEXT NOT NULL REFERENCES pub.source(id),
  note                 TEXT,
  UNIQUE (election_id, person_id),
  CHECK (split_part(substr(id, 2), '-', 1) = substr(election_id, 2))   -- ID の年＝選挙の ID の年
);
CREATE UNIQUE INDEX candidacy_rank ON pub.candidacy(election_id, rank) WHERE rank IS NOT NULL;
COMMENT ON TABLE pub.candidacy IS '立候補';

CREATE TABLE pub.candidacy_status (
  id            TEXT PRIMARY KEY CHECK (id ~ '^CS[0-9]{4,}$'),
  candidacy_id  TEXT NOT NULL REFERENCES pub.candidacy(id),
  status        TEXT NOT NULL CHECK (status IN ('表明','予定（報道など）','届出','取下げ','不出馬の表明')),
  on_earliest   DATE, on_latest DATE, on_text TEXT, on_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  CHECK (on_earliest IS NULL OR on_latest IS NULL OR on_earliest <= on_latest)
);
COMMENT ON TABLE pub.candidacy_status IS '立候補の状態';

CREATE TABLE pub.endorsement (
  id             TEXT PRIMARY KEY CHECK (id ~ '^EN[0-9]{4,}$'),
  candidacy_id   TEXT NOT NULL REFERENCES pub.candidacy(id),
  kind           TEXT NOT NULL CHECK (kind IN ('公認','推薦','支持','支援')),
  org_id         TEXT REFERENCES pub.org(id),
  endorser_name  TEXT,
  on_earliest    DATE, on_latest DATE, on_text TEXT, on_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  source_id      TEXT NOT NULL REFERENCES pub.source(id),
  note           TEXT,
  CHECK (org_id IS NOT NULL OR endorser_name IS NOT NULL),
  CHECK (on_earliest IS NULL OR on_latest IS NULL OR on_earliest <= on_latest)
);
COMMENT ON TABLE pub.endorsement IS '推薦・支持（公認を含む）';

CREATE TABLE pub.term (
  id              TEXT PRIMARY KEY CHECK (id ~ '^T[0-9]{4,}$'),
  person_id       TEXT NOT NULL REFERENCES pub.person(id),
  candidacy_id    TEXT NOT NULL UNIQUE REFERENCES pub.candidacy(id),
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  end_reason      TEXT CHECK (end_reason IN ('任期満了','辞職','失職','死去','除名','議会の解散')),
  seat_number     INT,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL AND end_reason IS NULL))
);
COMMENT ON TABLE pub.term IS '任期（中央区議会議員・中央区長だった期間。どちらかは candidacy→election.office）。終わりの日は含まない（議員は任期満了 4/30 なら end は 5/1、区長は 4/26 満了なら end は 4/27）';

-- =====================================================================
-- C. 所属と経歴
-- =====================================================================
CREATE TABLE pub.affiliation (
  id              TEXT PRIMARY KEY CHECK (id ~ '^AF[0-9]{4,}$'),
  person_id       TEXT NOT NULL REFERENCES pub.person(id),
  org_id          TEXT NOT NULL REFERENCES pub.org(id),
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  basis           TEXT NOT NULL CHECK (basis IN ('議会の公式記録','本人の申告','政党の発表','届出党派','報道','その他')),
  certainty       TEXT NOT NULL CHECK (certainty IN ('確認済み','推定','未確認','食い違いあり')),
  member_type     TEXT CHECK (member_type IN ('一般党員','議員の党員','党の役職者','不明')),
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL))
);
COMMENT ON TABLE pub.affiliation IS '所属（会派か党籍かは org.kind で決まる）';

CREATE TABLE pub.org_role (
  id              TEXT PRIMARY KEY CHECK (id ~ '^R[0-9]{4,}$'),
  affiliation_id  TEXT NOT NULL REFERENCES pub.affiliation(id),
  title           TEXT NOT NULL,                    -- 代表・幹事長・副幹事長…（列挙にしない）
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL))
);
COMMENT ON TABLE pub.org_role IS '役職（所属の中の）';

CREATE TABLE pub.career (
  id              TEXT PRIMARY KEY CHECK (id ~ '^CR[0-9]{4,}$'),
  person_id       TEXT NOT NULL REFERENCES pub.person(id),
  kind            TEXT NOT NULL CHECK (kind IN ('学歴','職歴','資格','政治歴','公職','地域の団体','その他')),
  organization    TEXT NOT NULL,
  role            TEXT,
  description     TEXT,
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL))
);
COMMENT ON TABLE pub.career IS '経歴（中央区議会の議員歴は任期に持つ）';

CREATE TABLE pub.occupation_claim (
  id               TEXT PRIMARY KEY CHECK (id ~ '^OC[0-9]{4,}$'),
  person_id        TEXT NOT NULL REFERENCES pub.person(id),
  stated_earliest  DATE, stated_latest DATE, stated_text TEXT, stated_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  where_kind       TEXT NOT NULL CHECK (where_kind IN ('選挙公報','本人のサイト','SNSの表示名','SNSの自己紹介','事業のサイト','第三者のサイト','その他')),
  where_detail     TEXT,
  main             TEXT,
  side             TEXT,
  main_short       TEXT,
  side_short       TEXT,
  use_for_card     BOOLEAN NOT NULL DEFAULT FALSE,
  source_id        TEXT NOT NULL REFERENCES pub.source(id),
  note             TEXT,
  CHECK (stated_earliest IS NULL OR stated_latest IS NULL OR stated_earliest <= stated_latest)
);
CREATE UNIQUE INDEX occupation_claim_one_card ON pub.occupation_claim(person_id) WHERE use_for_card;
COMMENT ON TABLE pub.occupation_claim IS '職業の名乗り（届出の職業欄は candidacy.filed_occupation）';

-- =====================================================================
-- D. 議会での活動
-- =====================================================================
CREATE TABLE pub.newsletter (
  id             TEXT PRIMARY KEY CHECK (id ~ '^KD[0-9]{4,}$'),
  number         INT  NOT NULL UNIQUE CHECK (number > 0),          -- 第○号
  session_label  TEXT NOT NULL,                                    -- 区議会の一覧の号の名前（令和8年第四回定例会号）
  published_on   DATE NOT NULL,                                    -- 紙面の発行日。発行日より前に公開される号がある
  source_id      TEXT NOT NULL UNIQUE REFERENCES pub.source(id)    -- その号の PDF
);
COMMENT ON TABLE pub.newsletter IS '区議会だより（中央区議会の広報紙）の号の一覧';

CREATE TABLE pub.session (
  id                  TEXT PRIMARY KEY CHECK (id ~ '^SS[0-9]{4,}$'),
  year                INT  NOT NULL,
  kind                TEXT NOT NULL CHECK (kind IN ('定例会','臨時会')),
  number              INT  NOT NULL CHECK (number > 0),
  name                TEXT NOT NULL,
  start_date          DATE,
  end_date            DATE,
  results_status      TEXT NOT NULL CHECK (results_status IN ('取得済み','一部取得','未公開','未取得')),  -- 結果ページを取れたか
  decisions_loaded    TEXT NOT NULL CHECK (decisions_loaded IN ('全部','一部','なし')),              -- DB に議決を入れた範囲
  results_checked_on  DATE,
  source_id           TEXT NOT NULL REFERENCES pub.source(id),
  note                TEXT,
  newsletter_id       TEXT REFERENCES pub.newsletter(id),          -- この会の議決・質問を載せた区議会だより（12月の臨時会は次の号など。1つの号が2つの会を載せることがある）
  UNIQUE (year, kind, number),
  CHECK (start_date IS NULL OR end_date IS NULL OR start_date <= end_date)
);
COMMENT ON TABLE pub.session IS '会期';

CREATE TABLE pub.committee (
  id              TEXT PRIMARY KEY CHECK (id ~ '^CM[0-9]{4,}$'),
  name            TEXT NOT NULL,
  kind            TEXT NOT NULL CHECK (kind IN ('常任','特別','議会運営','予算特別','決算特別')),
  fiscal_year     INT,                              -- 予算・決算特別委員会は年度ごとに1行
  established_on  DATE,
  abolished_on    DATE,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK ((fiscal_year IS NOT NULL) = (kind IN ('予算特別','決算特別')))
);
CREATE UNIQUE INDEX committee_name_year ON pub.committee(name, COALESCE(fiscal_year, 0));
COMMENT ON TABLE pub.committee IS '委員会';

CREATE TABLE pub.meeting (
  id            TEXT PRIMARY KEY CHECK (id ~ '^M[0-9]{4,}$'),
  session_id    TEXT NOT NULL REFERENCES pub.session(id),
  held_on       DATE NOT NULL,
  body_kind     TEXT NOT NULL CHECK (body_kind IN ('本会議','常任委員会','特別委員会','議会運営委員会','予算特別委員会','決算特別委員会','全員協議会','その他')),
  committee_id  TEXT REFERENCES pub.committee(id),
  name          TEXT NOT NULL,
  minutes_url   TEXT,
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  CHECK ((body_kind = '本会議') = (committee_id IS NULL) OR body_kind IN ('全員協議会','その他'))
);
COMMENT ON TABLE pub.meeting IS '会議';

-- 会議の出席（会議録の出席議員の欄から）。全会一致の議決で、個人の「賛成」を出すのに使う（05 §5-2）
CREATE TABLE pub.meeting_attendance (
  id          TEXT PRIMARY KEY CHECK (id ~ '^AT[0-9]{6,}$'),
  meeting_id  TEXT NOT NULL REFERENCES pub.meeting(id),
  person_id   TEXT NOT NULL REFERENCES pub.person(id),
  status      TEXT NOT NULL CHECK (status IN ('出席','欠席','遅刻','早退')),
  source_id   TEXT NOT NULL REFERENCES pub.source(id),
  note        TEXT,
  UNIQUE (meeting_id, person_id)
);
COMMENT ON TABLE pub.meeting_attendance IS '会議の出席（会議録の出席・欠席議員の欄）';

CREATE TABLE pub.committee_member (
  id              TEXT PRIMARY KEY CHECK (id ~ '^CMM[0-9]{4,}$'),
  person_id       TEXT NOT NULL REFERENCES pub.person(id),
  committee_id    TEXT NOT NULL REFERENCES pub.committee(id),
  role            TEXT NOT NULL CHECK (role IN ('委員長','副委員長','委員')),
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest),
  CHECK (is_ongoing IS NOT TRUE OR (end_earliest IS NULL AND end_latest IS NULL))
);
COMMENT ON TABLE pub.committee_member IS '委員会の所属';

-- 質疑（v3 で形を変えた）。1行＝会議録の1つの範囲（会議・日・発言の始めと終わり）。
-- 議員の質問と答弁をセットで原文のまま speech_remark に持つ。会議録の全文は持たない。
CREATE TABLE pub.speech (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^SP[0-9]{6,}$'),
  meeting_id         TEXT NOT NULL REFERENCES pub.meeting(id),
  person_id          TEXT NOT NULL REFERENCES pub.person(id),   -- 質問した議員
  kind               TEXT NOT NULL CHECK (kind IN ('代表質問','一般質問','質疑','討論','意見','その他','議事進行')),
                                                  -- 議事進行＝進行の動議・資料要求の申し出・撮影許可や人数の届け・「異議なし」など、
                                                  --   質問・意見の中身が無い手続だけの発言（12/11。件数の「委員会での質疑」からは除く）
  order_in_day       INT,
  org_label_at_time  TEXT,                          -- そのときの会派の書き方（原文）
  org_id             TEXT REFERENCES pub.org(id),
  minutes_url        TEXT,                          -- 会議録のその箇所へのリンク
  range_start        TEXT,                          -- 範囲の始め（会議録の発言番号・見出し）
  range_end          TEXT,                          -- 範囲の終わり
  summary            TEXT,                          -- こちらで書いた要約
  summary_url        TEXT,                          -- 区議会の「質問・答弁の要旨」のページ
  char_count         INT CHECK (char_count >= 0),   -- 範囲の文字数（会議録から）
  source_id          TEXT NOT NULL REFERENCES pub.source(id),
  note               TEXT,
  CHECK ((range_start IS NULL) = (range_end IS NULL))
);
COMMENT ON TABLE pub.speech IS '質疑（会議録の範囲1つ。質問＋答弁）';

CREATE TABLE pub.speech_topic (                       -- 出典は質疑の行を引き継ぐ
  id         TEXT PRIMARY KEY CHECK (id ~ '^SPT[0-9]{6,}$'),
  speech_id  TEXT NOT NULL REFERENCES pub.speech(id),
  seq        INT  NOT NULL CHECK (seq > 0),
  topic      TEXT NOT NULL,                         -- 質問の項目（区議会の一覧の原文）
  theme      TEXT,                                  -- こちらで付けたテーマ（分類）
  UNIQUE (speech_id, seq)
);
COMMENT ON TABLE pub.speech_topic IS '質疑の項目';

CREATE TABLE pub.speech_remark (                      -- 出典は質疑の行を引き継ぐ。text はデータのライセンスの対象外（column_license）
  id                 TEXT PRIMARY KEY CHECK (id ~ '^SPR[0-9]{6,}$'),
  speech_id          TEXT NOT NULL REFERENCES pub.speech(id),
  seq                INT  NOT NULL CHECK (seq > 0),
  role               TEXT NOT NULL CHECK (role IN ('質問','答弁','再質問','再答弁','その他')),
  speaker_label      TEXT NOT NULL,                 -- 会議録の書き方（「○区長（○○君）」など）
  speaker_person_id  TEXT REFERENCES pub.person(id),-- 議員か区長なら（副区長・職員は空）
  remark_no          TEXT,                          -- 会議録の発言番号
  text               TEXT NOT NULL,                 -- 原文のまま。切り出しで意味を変えない
  UNIQUE (speech_id, seq)
);
COMMENT ON TABLE pub.speech_remark IS '質疑の発言（原文）。各発言者の著作物。著作権法40条1項により利用';

CREATE TABLE pub.bill (
  id          TEXT PRIMARY KEY CHECK (id ~ '^B[0-9]{6,}$'),
  session_id  TEXT NOT NULL REFERENCES pub.session(id),
  number      TEXT,
  kind        TEXT NOT NULL CHECK (kind IN ('議案','請願','陳情','発議','報告','諮問','その他')),
  submitter   TEXT CHECK (submitter IN ('区長','議員','委員会','その他')),
  title       TEXT NOT NULL,
  summary     TEXT,
  source_id   TEXT NOT NULL REFERENCES pub.source(id),
  note        TEXT
);
COMMENT ON TABLE pub.bill IS '議案';

CREATE TABLE pub.decision (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^D[0-9]{6,}$'),
  bill_id            TEXT NOT NULL REFERENCES pub.bill(id),
  meeting_id         TEXT REFERENCES pub.meeting(id),
  decided_earliest   DATE, decided_latest DATE, decided_text TEXT, decided_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  result             TEXT NOT NULL CHECK (result IN ('原案可決','修正可決','否決','原案同意','不同意','原案承認','不承認','原案認定','不認定','採択','不採択','継続審査','その他')),
  is_unanimous       BOOLEAN NOT NULL,
  ballot             TEXT NOT NULL DEFAULT '通常' CHECK (ballot IN ('通常','記名投票','無記名投票')),
  yes_count          INT CHECK (yes_count >= 0),
  no_count           INT CHECK (no_count >= 0),
  vote_text          TEXT,                          -- 賛否の原文
  source_id          TEXT NOT NULL REFERENCES pub.source(id),
  note               TEXT,
  CHECK (decided_earliest IS NULL OR decided_latest IS NULL OR decided_earliest <= decided_latest),
  CHECK (NOT (is_unanimous AND ballot = '無記名投票'))
);
COMMENT ON TABLE pub.decision IS '議決（議会全体の分を全部。全員賛成も）';

CREATE TABLE pub.faction_vote (
  id             TEXT PRIMARY KEY CHECK (id ~ '^FV[0-9]{6,}$'),
  decision_id    TEXT NOT NULL REFERENCES pub.decision(id),
  org_id         TEXT NOT NULL REFERENCES pub.org(id),
  label_at_time  TEXT NOT NULL,
  choice         pub.d_vote_choice NOT NULL,
  source_id      TEXT NOT NULL REFERENCES pub.source(id),
  note           TEXT,
  UNIQUE (decision_id, org_id)
);
COMMENT ON TABLE pub.faction_vote IS '会派の賛否（公式の記録）';

CREATE TABLE pub.person_vote (                        -- 導出の分は入れない（v_person_vote で作る）
  id           TEXT PRIMARY KEY CHECK (id ~ '^PV[0-9]{6,}$'),
  decision_id  TEXT NOT NULL REFERENCES pub.decision(id),
  person_id    TEXT NOT NULL REFERENCES pub.person(id),
  choice       pub.d_vote_choice NOT NULL,
  basis        TEXT NOT NULL CHECK (basis IN ('記名投票の記録','公式記録（個人名）','本人の申告')),
  source_id    TEXT NOT NULL REFERENCES pub.source(id),
  note         TEXT,
  UNIQUE (decision_id, person_id, basis)
);
COMMENT ON TABLE pub.person_vote IS '個人の賛否（記録・申告の分）';

CREATE TABLE pub.faction_stance (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^FS[0-9]{4,}$'),
  session_id         TEXT NOT NULL REFERENCES pub.session(id),
  org_id             TEXT NOT NULL REFERENCES pub.org(id),
  decision_id        TEXT REFERENCES pub.decision(id),
  subject            TEXT NOT NULL,
  stance             TEXT NOT NULL CHECK (stance IN ('賛成','反対','その他')),
  speaker_person_id  TEXT REFERENCES pub.person(id),
  summary            TEXT,
  source_id          TEXT NOT NULL REFERENCES pub.source(id),
  note               TEXT
);
COMMENT ON TABLE pub.faction_stance IS '会派の態度表明（予算・決算）';

CREATE TABLE pub.expense_report (
  id            TEXT PRIMARY KEY CHECK (id ~ '^EX[0-9]{4,}$'),
  person_id     TEXT REFERENCES pub.person(id),
  org_id        TEXT REFERENCES pub.org(id),
  fiscal_year   INT  NOT NULL,
  period_label  TEXT NOT NULL,                      -- 令和5年度（4月分）など
  granted       INT,                                -- 交付済額
  confirmed     INT,                                -- 交付確定額
  spent_total   INT,                                -- 支出計
  remaining     INT,                                -- 残額（マイナスあり）
  returned      INT,                                -- 返還額
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  CHECK ((person_id IS NULL) <> (org_id IS NULL))
);
CREATE UNIQUE INDEX expense_report_unique ON pub.expense_report(COALESCE(person_id,''), COALESCE(org_id,''), fiscal_year, period_label);
COMMENT ON TABLE pub.expense_report IS '政務活動費の報告（総括表1枚）';

CREATE TABLE pub.expense_item (                       -- 出典は報告の行を引き継ぐ
  id         TEXT PRIMARY KEY CHECK (id ~ '^EXI[0-9]{6,}$'),
  report_id  TEXT NOT NULL REFERENCES pub.expense_report(id),
  category   TEXT NOT NULL CHECK (category IN ('研究研修費','視察調査費','資料費','広報広聴費','人件費','事務費','その他')),
  amount     INT  NOT NULL CHECK (amount >= 0),
  UNIQUE (report_id, category)
);
COMMENT ON TABLE pub.expense_item IS '政務活動費の費目';

CREATE TABLE pub.sanction (
  id              TEXT PRIMARY KEY CHECK (id ~ '^SA[0-9]{4,}$'),
  person_id       TEXT NOT NULL REFERENCES pub.person(id),
  decision_id     TEXT REFERENCES pub.decision(id),
  decided_on      DATE NOT NULL,
  kind            TEXT NOT NULL CHECK (kind IN ('戒告','陳謝','出席停止','除名','その他')),
  kind_detail     TEXT,
  reason_summary  TEXT,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT
);
COMMENT ON TABLE pub.sanction IS '処分';

-- =====================================================================
-- E. その他の活動
-- =====================================================================
CREATE TABLE pub.media_account (                      -- source_id ＝ 本人のものと確かめた根拠
  id            TEXT PRIMARY KEY CHECK (id ~ '^MA[0-9]{4,}$'),
  person_id     TEXT NOT NULL REFERENCES pub.person(id),
  platform      TEXT NOT NULL CHECK (platform IN ('web','x','youtube','instagram','facebook','line','blog','tiktok','note','その他')),
  url           TEXT NOT NULL,
  handle        TEXT,
  display_name  TEXT,                               -- アカウントの表示名・チャンネル名（取った時点）
  is_personal   BOOLEAN NOT NULL DEFAULT TRUE,
  opened_on     DATE,
  state         TEXT NOT NULL DEFAULT '不明' CHECK (state IN ('使用中','休止','削除','不明')),
  verified_how  TEXT,
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  UNIQUE (person_id, platform, url)               -- 会派などの共有のアカウントは、人ごとに1行（is_personal = false）。12/9 夜 区議団の X で (platform, url) から直した
);
COMMENT ON TABLE pub.media_account IS '発信媒体';

CREATE TABLE pub.media_snapshot (                     -- source_id ＝ 数値の出典（本人確認の出典とは別）
  id                  TEXT PRIMARY KEY CHECK (id ~ '^MS[0-9]{6,}$'),
  media_account_id    TEXT NOT NULL REFERENCES pub.media_account(id),
  as_of               DATE NOT NULL,                -- 数を見た日（日本時間）
  followers           INT CHECK (followers >= 0),
  posts_count         INT CHECK (posts_count >= 0),
  last_post_earliest  DATE, last_post_latest DATE, last_post_text TEXT, last_post_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  source_id           TEXT NOT NULL REFERENCES pub.source(id),
  note                TEXT,
  CHECK (last_post_earliest IS NULL OR last_post_latest IS NULL OR last_post_earliest <= last_post_latest)
);
COMMENT ON TABLE pub.media_snapshot IS '媒体の数値の記録';

CREATE TABLE pub.media_monthly (
  id                TEXT PRIMARY KEY CHECK (id ~ '^MM[0-9]{6,}$'),
  media_account_id  TEXT NOT NULL REFERENCES pub.media_account(id),
  month             TEXT NOT NULL CHECK (month ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),   -- 日本時間の月
  post_type         TEXT NOT NULL CHECK (post_type IN ('全部','本人の投稿','引用','自分への返信','他人への返信','AI要約','リポスト')),
  count             INT  NOT NULL CHECK (count >= 0),
  is_partial        BOOLEAN NOT NULL DEFAULT FALSE,
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT,
  UNIQUE (media_account_id, month, post_type)
);
COMMENT ON TABLE pub.media_monthly IS '媒体の月ごとの投稿数';

CREATE TABLE pub.media_collection (
  id                TEXT PRIMARY KEY CHECK (id ~ '^MC[0-9]{4,}$'),
  media_account_id  TEXT NOT NULL REFERENCES pub.media_account(id),
  from_date         DATE NOT NULL,
  to_date           DATE NOT NULL,
  completeness      TEXT NOT NULL CHECK (completeness IN ('取り切った','一部','未取得')),
  method            TEXT CHECK (method IN ('API','検索','画面を読む','手作業')),
  collected_on      DATE,
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT,
  CHECK (from_date <= to_date)
);
COMMENT ON TABLE pub.media_collection IS '媒体の確認範囲';

CREATE TABLE pub.activity (
  id              TEXT PRIMARY KEY CHECK (id ~ '^AC[0-9]{6,}$'),
  kind            TEXT NOT NULL CHECK (kind IN ('祭り・地域行事','地域の会議','区政報告会・タウンミーティング','区政報告レポート発行','街頭活動','消防団','区民相談への対応報告','地域清掃','要望活動','他選挙の応援','公務の視察・見学','本業','その他')),
  title           TEXT NOT NULL,
  place           TEXT,
  start_earliest  DATE, start_latest DATE, start_text TEXT, start_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  end_earliest    DATE, end_latest   DATE, end_text   TEXT, end_estimated   BOOLEAN NOT NULL DEFAULT FALSE,
  is_ongoing      BOOLEAN,
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  CHECK (start_earliest IS NULL OR start_latest IS NULL OR start_earliest <= start_latest),
  CHECK (end_earliest IS NULL OR end_latest IS NULL OR end_earliest <= end_latest)
);
COMMENT ON TABLE pub.activity IS '活動（行事・案件1つ。同じ祭りに何日出ても1つ）';

CREATE TABLE pub.activity_participant (
  id            TEXT PRIMARY KEY CHECK (id ~ '^AP[0-9]{6,}$'),
  activity_id   TEXT NOT NULL REFERENCES pub.activity(id),
  person_id     TEXT NOT NULL REFERENCES pub.person(id),
  role          TEXT NOT NULL CHECK (role IN ('参加','主催','運営','来賓','観覧','相談への対応','不明')),
  self_framing  TEXT,                               -- 本人の言い方（短い引用）
  source_id     TEXT NOT NULL REFERENCES pub.source(id),
  note          TEXT,
  UNIQUE (activity_id, person_id)
);
COMMENT ON TABLE pub.activity_participant IS '活動への参加';

CREATE TABLE pub.activity_report (                    -- source_id ＝ その投稿そのもの（URL は出典に）
  id                TEXT PRIMARY KEY CHECK (id ~ '^AR[0-9]{6,}$'),
  activity_id       TEXT NOT NULL REFERENCES pub.activity(id),
  person_id         TEXT NOT NULL REFERENCES pub.person(id),
  media_account_id  TEXT REFERENCES pub.media_account(id),
  posted_on         DATE,                           -- 投稿の日（日本時間）
  posted_at         TIMESTAMPTZ,                    -- 時刻まで分かれば（X は投稿の ID から分かる）
  event_on          DATE,                           -- 報告が指す行事の日（本日・昨日などから）
  report_type       TEXT NOT NULL CHECK (report_type IN ('実施報告','告知','受付のみ','続報')),
  post_kind         TEXT CHECK (post_kind IN ('本人の投稿','引用','自分への返信','他人への返信','ブログ記事','固定ページ','動画')),
  date_wording      TEXT CHECK (date_wording IN ('本日','昨日','昨夜','一昨日','先日','先月末','日付の記載あり','埋め込み投稿の日付','告知の開催日','記載なし')),
  summary           TEXT NOT NULL,                  -- こちらで書いた要約
  quote             TEXT,                           -- 短い引用（私人の名前・アカウントは入れない）
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT,
  CHECK (posted_at IS NULL OR posted_on IS NULL OR (posted_at AT TIME ZONE 'Asia/Tokyo')::date = posted_on)
);
COMMENT ON TABLE pub.activity_report IS '活動の報告（投稿1本ずつ）。本文は priv.report_body';

-- =====================================================================
-- F. 選挙公約と評価
-- =====================================================================
-- 許諾（法務の確認 12/9。運営者 12/9 で中身を変えた）。人ごと（政党の公約は政党ごと）に持つ
--   写真の掲載            サイトに写真を出してよいか
--   写真のOSS再配布       OSS データに写真を入れてよいか（ふつうは無い）
--   公約の原文のOSS再配布 OSS データに公約の原文を入れてよいか（サイトに出すのは、許諾ではなく「お知らせ」。pledge_notice）
--   訂正の窓口            本人の訂正の連絡先を登録してよいか
CREATE TABLE pub.permission (
  id          TEXT PRIMARY KEY CHECK (id ~ '^PM[0-9]{4,}$'),
  person_id   TEXT REFERENCES pub.person(id),
  org_id      TEXT REFERENCES pub.org(id),          -- 政党の公約の許諾の時
  kind        TEXT NOT NULL CHECK (kind IN ('写真の掲載','写真のOSS再配布','公約の原文のOSS再配布','訂正の窓口')),
  status      TEXT NOT NULL CHECK (status IN ('未依頼','依頼中','許諾あり','許諾なし','回答なし')),
  status_on   DATE NOT NULL,                        -- その状態になった日
  scope_note  TEXT,                                 -- 許諾の範囲（どの写真・どの文書か、条件）
  inquiry_id  TEXT,                                 -- 依頼の照会（外部キーは 40_indexes.sql で足す。inquiry が後ろにあるため）
  source_id   TEXT REFERENCES pub.source(id),       -- 答えの出典（許諾あり・なしの時は必須）
  note        TEXT,
  UNIQUE (person_id, kind),
  UNIQUE (org_id, kind),
  CHECK (num_nonnulls(person_id, org_id) = 1),
  CHECK (status NOT IN ('許諾あり','許諾なし') OR source_id IS NOT NULL),
  CHECK (status = '未依頼' OR inquiry_id IS NOT NULL)
);
COMMENT ON TABLE pub.permission IS '本人（政党）の許諾（写真の掲載・写真のOSS再配布・公約の原文のOSS再配布・訂正の窓口）';

-- 公約の原文の「掲載のお知らせ」（運営者 12/9・法務の確認 12/9）。許諾ではなく、お知らせ
--   お知らせの文は「こう載せます。訂正・削除の申し出はここへ」。「異議がなければ同意とみなす」とは書かない
--   削除の申し出があった人（政党）は、サイトに出典へのリンクだけを出す（site.v_pledge_text が切り替える）
CREATE TABLE pub.pledge_notice (
  id                    TEXT PRIMARY KEY CHECK (id ~ '^NT[0-9]{4,}$'),
  person_id             TEXT REFERENCES pub.person(id),
  org_id                TEXT REFERENCES pub.org(id),    -- 政党の公約の時
  status                TEXT NOT NULL CHECK (status IN ('未送付','送付済み')),
  sent_on               DATE,                           -- 送った日
  inquiry_id            TEXT,                           -- 送った照会（外部キーは 40_indexes.sql）
  removal               TEXT NOT NULL DEFAULT 'なし' CHECK (removal IN ('なし','削除申出')),
  removal_requested_on  DATE,                           -- 申し出の日
  removal_requested_at  TIMESTAMPTZ,                    -- 申し出の時刻（分かれば。選挙期間中は24時間以内に切り替える）
  removal_switched_at   TIMESTAMPTZ,                    -- サイトを出典リンクだけに切り替えた時刻
  note                  TEXT,
  UNIQUE (person_id),
  UNIQUE (org_id),
  CHECK (num_nonnulls(person_id, org_id) = 1),
  CHECK ((status = '送付済み') = (sent_on IS NOT NULL)),
  CHECK (status = '未送付' OR inquiry_id IS NOT NULL),
  CHECK ((removal = '削除申出') = (removal_requested_on IS NOT NULL)),
  CHECK (removal = '削除申出' OR (removal_requested_at IS NULL AND removal_switched_at IS NULL)),
  CHECK (removal_requested_at IS NULL OR (removal_requested_at AT TIME ZONE 'Asia/Tokyo')::date = removal_requested_on),
  CHECK (removal_switched_at IS NULL OR removal_requested_at IS NULL OR removal_switched_at >= removal_requested_at)
);
COMMENT ON TABLE pub.pledge_notice IS '公約の原文の掲載のお知らせと、削除の申し出（人・政党ごとに1行）';

-- 公約の項目に付ける分野・テーマのタグの一覧（2026-12-11）。pledge_item.field・theme に入れてよい語と、その定義
-- テーマは1つの分野に属する（field）。定義は全員に同じ物差しを当てるための公開の説明。本文は design/08
CREATE TABLE pub.pledge_tag (
  name        TEXT PRIMARY KEY,
  kind        TEXT NOT NULL CHECK (kind IN ('分野','テーマ')),
  field       TEXT,                                 -- テーマの属する分野（分野の行は空）
  seq         INTEGER NOT NULL,                     -- 並べる順
  definition  TEXT NOT NULL,
  CHECK ((kind = '分野') = (field IS NULL))
);
COMMENT ON TABLE pub.pledge_tag IS '公約の分野・テーマのタグの一覧と定義（運営者が付与する分類の物差し）';

-- 公約の項目（運営者 12/9）。こちらの言葉の要約は持たない。原文は site.pledge_text（サイトに出す）
-- ここには、項目の番号・分類・テーマのタグ・原文から読み取った期限や予算だけを持つ
CREATE TABLE pub.pledge_item (
  id               TEXT PRIMARY KEY CHECK (id ~ '^PI[0-9]{6,}$'),
  candidacy_id     TEXT NOT NULL REFERENCES pub.candidacy(id),
  seq              TEXT NOT NULL,                   -- 元の文書の番号
  kind             TEXT NOT NULL DEFAULT '公約' CHECK (kind IN ('公約','前文・約束の仕方')),
  category_major   TEXT,                            -- 元の文書の見出し（大）。原文のまま。こちらの分類ではない
  category         TEXT,                            -- 元の文書の見出し（中）。原文のまま。こちらの分類ではない
  field            TEXT,                            -- こちらで付けた分野のタグ（; で区切る。一覧は design/08）。2026-12-11 追加
  theme            TEXT,                            -- こちらで付けたテーマのタグ（; で区切る。一覧は design/08）。付け間違いは訂正の窓口で受ける
  deadline_stated  TEXT,
  budget_stated    TEXT,
  priority_stated  TEXT,
  source_id        TEXT NOT NULL REFERENCES pub.source(id),
  note             TEXT,
  UNIQUE (candidacy_id, seq)
);
COMMENT ON TABLE pub.pledge_item IS '公約の項目（立候補ごと）。原文は site.pledge_text、原文のある場所は pledge_source';

-- 公約の原文のある場所（文書ごと）。OSS データに必ず入る。原文を配れない人でも、ここから取れる
CREATE TABLE pub.pledge_source (
  pledge_item_id  TEXT NOT NULL REFERENCES pub.pledge_item(id),
  source_id       TEXT NOT NULL REFERENCES pub.source(id),   -- 文書（URL は source.url）
  locator         TEXT NOT NULL,                    -- 文書の中の番号（公報の「02-1」、マニフェストの「1」など）
  page            TEXT,                             -- ページ（分かれば）
  url             TEXT,                             -- その箇所への直接のリンク（あれば。無ければ source.url）
  is_excerpt      BOOLEAN NOT NULL,                 -- 抜粋か（原文の一部だけ）。TRUE なら画面に「抜粋」と書き、全文の出典リンクをつける
  note            TEXT,
  PRIMARY KEY (pledge_item_id, source_id)
);
COMMENT ON TABLE pub.pledge_source IS '公約の原文のある場所（文書・番号・ページ・リンク・抜粋か）';

CREATE TABLE pub.party_pledge (
  id             TEXT PRIMARY KEY CHECK (id ~ '^PP[0-9]{4,}$'),
  org_id         TEXT NOT NULL REFERENCES pub.org(id),
  election_id    TEXT NOT NULL REFERENCES pub.election(id),
  seq            TEXT,
  category       TEXT,
  theme          TEXT,                              -- こちらで付けたテーマのタグ
  source_id      TEXT NOT NULL REFERENCES pub.source(id),
  locator        TEXT,                              -- 文書の中の番号・見出し（原文のある場所）
  page           TEXT,
  url            TEXT,                              -- その箇所への直接のリンク（無ければ source.url）
  is_excerpt     BOOLEAN NOT NULL DEFAULT FALSE,
  note           TEXT
);
COMMENT ON TABLE pub.party_pledge IS '党の公約（別枠で見せ、本人の評価に入れない）。原文は site.party_pledge_text';

CREATE TABLE pub.pledge_followup (
  id              TEXT PRIMARY KEY CHECK (id ~ '^PF[0-9]{4,}$'),
  pledge_item_id  TEXT NOT NULL REFERENCES pub.pledge_item(id),
  on_earliest     DATE, on_latest DATE, on_text TEXT, on_estimated BOOLEAN NOT NULL DEFAULT FALSE,
  kind            TEXT NOT NULL CHECK (kind IN ('本人の発信','議会の記録','区の発表','報道','その他')),
  what            TEXT NOT NULL,
  speech_id       TEXT REFERENCES pub.speech(id),
  decision_id     TEXT REFERENCES pub.decision(id),
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  note            TEXT,
  record_type     TEXT CHECK (record_type IN ('計画','始めた・広げた','経過','予算','指標・実績','縮小・中止・遅れ','課題')),   -- 記録の種類（区長の約束。2026-12-28 B41）
  self_assessment TEXT,                             -- 区の行政評価の言葉の引用（区の自己評価）。what（事実）とは分ける
  value_basis     TEXT CHECK (value_basis IN ('資料から分かる','論理的に確定','推定')),
  CHECK (on_earliest IS NULL OR on_latest IS NULL OR on_earliest <= on_latest)
);
COMMENT ON TABLE pub.pledge_followup IS '公約の追跡記録（判定の材料）';
COMMENT ON COLUMN pub.pledge_followup.self_assessment IS '区の自己評価（中央区の行政評価の文書からの引用）。運営者の評価ではない';

-- 議員の公約のその後の調べ方と結果（2026-12-28 B42）。1 行＝2023年の区議選の公約の 1 項目。つないだ記録は pledge_followup。達成したかどうかの判定ではない
CREATE TABLE pub.pledge_review (
  pledge_item_id        TEXT PRIMARY KEY REFERENCES pub.pledge_item(id),
  document              TEXT NOT NULL CHECK (document IN ('選挙公報','ほかの文書')),
  same_item_as          TEXT REFERENCES pub.pledge_item(id),   -- 選挙公報では 1 項目のもの（公報の 1 項目がほかの文書で分かれている時、まとめる先の項目）
  status                TEXT NOT NULL CHECK (status IN ('見つかった','見つからない','当てはめない')),
  status_text           TEXT,                                  -- 公開の文（見つかった の時は空）
  scope                 TEXT,                                  -- 範囲の文：何を同じ事柄とみて探したか（当てはめない は空）
  searched_from         DATE, searched_to_plenary DATE, searched_to_committee DATE,   -- 調べた会議録の期間（本会議・委員会）
  keywords              TEXT,                                  -- 会議録を探した語（「、」区切り。「A…B」は近くに並ぶ語、「A…（B・C）」は B・C のどれか）
  rubric_version        TEXT NOT NULL,
  checked_on            DATE NOT NULL,
  CHECK ((status = '見つかった') = (status_text IS NULL)),
  CHECK ((status = '当てはめない') = (scope IS NULL AND searched_from IS NULL AND keywords IS NULL))
);
COMMENT ON TABLE pub.pledge_review IS '議員の公約のその後：項目ごとの調べ方と結果（見つかった・見つからない・当てはめない）。達成したかどうかの判定ではない';

-- 公約のその後を調べた議員（行がある人は調べた人。公約の項目が無い人も載せる）
CREATE TABLE pub.pledge_review_person (
  person_id     TEXT PRIMARY KEY REFERENCES pub.person(id),
  base_document TEXT NOT NULL,                                 -- 土台にした文書
  public_note   TEXT,                                          -- 記録の見方の注（議長・委員長の期間など。当たる人だけ）
  checked_on    DATE NOT NULL
);
COMMENT ON TABLE pub.pledge_review_person IS '公約のその後を調べた議員と、記録の見方の注';

-- 区長の約束に関わる、区の計画・行政評価の指標の値（2026-12-28 B41）。1 行＝1 つの指標の 1 つの時点の値（基準・実績・目標）
-- 数・時点・期限を並べるだけ。達成・未達成の判定と差の計算は持たない。約束と指標のつながりは運営者が付けたもの
CREATE TABLE pub.pledge_indicator (
  id              TEXT PRIMARY KEY CHECK (id ~ '^IV[0-9]{4,}$'),
  indicator_key   TEXT NOT NULL CHECK (indicator_key ~ '^IN[0-9]{3,}$'),   -- 同じ指標の行をまとめる
  pledge_item_id  TEXT NOT NULL REFERENCES pub.pledge_item(id),
  name            TEXT NOT NULL,
  unit            TEXT NOT NULL,
  plan            TEXT,                             -- 目標を決めた計画（目標の無い指標は空）
  value_kind      TEXT NOT NULL CHECK (value_kind IN ('基準','実績','目標')),
  fiscal_year     INT NOT NULL,
  time_text       TEXT NOT NULL,                    -- 時点・期限（資料の書き方）
  value           NUMERIC,                          -- 資料に値が無い年は空
  value_text      TEXT NOT NULL,                    -- 画面に出す値（資料の書き方）
  source_id       TEXT NOT NULL REFERENCES pub.source(id),
  locator         TEXT,
  value_basis     TEXT NOT NULL CHECK (value_basis IN ('資料から分かる','論理的に確定','推定')),
  note            TEXT
);
COMMENT ON TABLE pub.pledge_indicator IS '区長の約束に関わる区の計画・行政評価の指標の値（基準・実績・目標）。達成の判定ではない';

-- 区長（2026-12-18 MAYOR・B15）：所信表明・交際費・海外出張。議員の質疑 speech とは分ける（数を狂わせない）
-- 所信表明の本文は持たない（会議録の範囲と区のページへのリンクだけ）
CREATE TABLE pub.executive_statement (
  id                  TEXT PRIMARY KEY CHECK (id ~ '^ES[0-9]{4,}$'),
  meeting_id          TEXT NOT NULL REFERENCES pub.meeting(id),
  person_id           TEXT NOT NULL REFERENCES pub.person(id),
  kind                TEXT NOT NULL CHECK (kind IN ('所信表明','招集あいさつ','その他')),
  title               TEXT NOT NULL,
  held_on             DATE NOT NULL,
  minutes_url         TEXT NOT NULL,
  range_start         TEXT NOT NULL,
  range_end           TEXT NOT NULL,
  char_count          INT CHECK (char_count >= 0),
  page_url            TEXT,
  budget_fiscal_year  INT,
  general_budget_text TEXT,
  general_budget_yen  BIGINT CHECK (general_budget_yen >= 0),
  new_projects        INT CHECK (new_projects >= 0),
  enhanced_projects   INT CHECK (enhanced_projects >= 0),
  budget_change_text  TEXT,
  source_id           TEXT NOT NULL REFERENCES pub.source(id),
  note                TEXT,
  CHECK ((general_budget_text IS NULL) = (general_budget_yen IS NULL))
);
COMMENT ON TABLE pub.executive_statement IS '区長の所信表明など（会議録の範囲・予算の書き方と数。本文は持たない）';

CREATE TABLE pub.mayor_expense_summary (
  id             TEXT PRIMARY KEY CHECK (id ~ '^KS[0-9]{4,}$'),
  person_id      TEXT NOT NULL REFERENCES pub.person(id),
  fiscal_year    INT NOT NULL,
  through_month  TEXT NOT NULL CHECK (through_month ~ '^[0-9]{4}-[0-9]{2}$'),
  period_text    TEXT NOT NULL,
  category       TEXT NOT NULL CHECK (category IN ('儀礼','賛助','接遇','弔慰','慶祝','見舞い・餞別','その他','計')),
  count          INT NOT NULL CHECK (count >= 0),
  amount_yen     INT NOT NULL CHECK (amount_yen >= 0),
  source_id      TEXT NOT NULL REFERENCES pub.source(id),
  note           TEXT,
  UNIQUE (person_id, fiscal_year, category)
);
COMMENT ON TABLE pub.mayor_expense_summary IS '区長交際費：年度・項目ごとの件数と金額（区の集計表の値だけ。明細は持たない）';

CREATE TABLE pub.mayor_trip (
  id           TEXT PRIMARY KEY CHECK (id ~ '^KT[0-9]{4,}$'),
  person_id    TEXT NOT NULL REFERENCES pub.person(id),
  destination  TEXT NOT NULL,
  purpose      TEXT NOT NULL,
  start_on     DATE NOT NULL,
  end_on       DATE NOT NULL,
  source_id    TEXT NOT NULL REFERENCES pub.source(id),
  note         TEXT,
  CHECK (start_on <= end_on)
);
COMMENT ON TABLE pub.mayor_trip IS '区長の海外出張（区のページ。目的はこちらの短い言い換え）';

CREATE TABLE pub.rubric (
  id       TEXT PRIMARY KEY CHECK (id ~ '^RB[0-9]{4,}$'),
  name     TEXT NOT NULL UNIQUE,
  subject  TEXT NOT NULL CHECK (subject IN ('活動の数え方','発言の数え方','公約の判定','その他')),
  purpose  TEXT
);
COMMENT ON TABLE pub.rubric IS '基準';

CREATE TABLE pub.rubric_version (
  id             TEXT PRIMARY KEY CHECK (id ~ '^RV[0-9]{4,}$'),
  rubric_id      TEXT NOT NULL REFERENCES pub.rubric(id),
  version        TEXT NOT NULL,
  status         TEXT NOT NULL CHECK (status IN ('案','公開','廃止')),
  body           TEXT NOT NULL,                     -- 公開する文章そのまま（Markdown）
  published_on   DATE,
  supersedes_id  TEXT REFERENCES pub.rubric_version(id),
  UNIQUE (rubric_id, version),
  CHECK (supersedes_id IS NULL OR supersedes_id <> id)
);
COMMENT ON TABLE pub.rubric_version IS '基準の版';

CREATE TABLE pub.metric (
  id          TEXT PRIMARY KEY CHECK (id ~ '^MT[0-9]{4,}$'),
  rubric_id   TEXT NOT NULL REFERENCES pub.rubric(id),
  name        TEXT NOT NULL,
  unit        TEXT,
  definition  TEXT NOT NULL,
  UNIQUE (rubric_id, name)
);
COMMENT ON TABLE pub.metric IS '指標';

CREATE TABLE pub.score (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^SC[0-9]{6,}$'),
  metric_id          TEXT NOT NULL REFERENCES pub.metric(id),
  rubric_version_id  TEXT NOT NULL REFERENCES pub.rubric_version(id),
  person_id          TEXT NOT NULL REFERENCES pub.person(id),
  period_from        DATE NOT NULL,
  period_to          DATE NOT NULL,
  value              NUMERIC NOT NULL,
  scope_note         TEXT,                          -- 数えた範囲（媒体・会期）
  computed_at        TIMESTAMPTZ NOT NULL,
  UNIQUE (metric_id, rubric_version_id, person_id, period_from, period_to),
  CHECK (period_from <= period_to)
);
COMMENT ON TABLE pub.score IS 'スコア';

CREATE TABLE pub.activity_judgment (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^AJ[0-9]{6,}$'),
  rubric_version_id  TEXT NOT NULL REFERENCES pub.rubric_version(id),
  activity_id        TEXT NOT NULL REFERENCES pub.activity(id),
  person_id          TEXT NOT NULL REFERENCES pub.person(id),
  verdict            TEXT NOT NULL CHECK (verdict IN ('数える','参考（公務）','参考（本業）','数えない','保留')),
  reason             TEXT,
  UNIQUE (rubric_version_id, activity_id, person_id)
);
COMMENT ON TABLE pub.activity_judgment IS '活動の判定（基準の版ごとに数えたか）';

CREATE TABLE pub.pledge_assessment (                  -- 根拠の出典は fact_source で付ける
  id                 TEXT PRIMARY KEY CHECK (id ~ '^PA[0-9]{6,}$'),
  pledge_item_id     TEXT NOT NULL REFERENCES pub.pledge_item(id),
  rubric_version_id  TEXT NOT NULL REFERENCES pub.rubric_version(id),
  term_id            TEXT REFERENCES pub.term(id),   -- 評価する任期（その立候補で当選した任期）
  status             TEXT NOT NULL CHECK (status IN ('達成','一部達成','着手','未着手','後退','判定不能')),
  evidence           TEXT NOT NULL,
  assessed_on        DATE NOT NULL,
  UNIQUE (pledge_item_id, rubric_version_id)
);
COMMENT ON TABLE pub.pledge_assessment IS '公約の評価（公約の項目 × 基準の版）';

-- =====================================================================
-- H. 確からしさ（残り）
-- =====================================================================
CREATE TABLE pub.inquiry (
  id                 TEXT PRIMARY KEY CHECK (id ~ '^IQ[0-9]{4,}$'),
  to_kind            TEXT NOT NULL CHECK (to_kind IN ('本人','政党','議会局','選管','その他')),
  to_name            TEXT NOT NULL,
  to_person_id       TEXT REFERENCES pub.person(id),
  to_org_id          TEXT REFERENCES pub.org(id),
  about_person_id    TEXT REFERENCES pub.person(id),
  subject            TEXT NOT NULL CHECK (subject IN ('党籍','写真の使用','許諾','掲載のお知らせ','職業','日付','経歴','その他')),
  question_summary   TEXT NOT NULL,
  question_text      TEXT,                          -- 送った文面（こちらが書いたもの）
  channel            TEXT CHECK (channel IN ('メール','問い合わせフォーム','X','LINE','電話','郵便','窓口')),
  sent_on            DATE,
  no_reply_after     DATE,
  status             TEXT NOT NULL CHECK (status IN ('準備中','送付済み','回答あり','回答なし','回答を断られた','取り下げ')),
  answered_on        DATE,
  answer_disclosure  TEXT CHECK (answer_disclosure IN ('公開','公開を断られた')),
  answer_summary     TEXT,
  answer_text        TEXT,                          -- 断られない限り全文を公開
  answer_source_id   TEXT REFERENCES pub.source(id),
  note               TEXT,
  CHECK (answer_disclosure IS DISTINCT FROM '公開を断られた' OR answer_text IS NULL),
  CHECK (status <> '準備中' OR sent_on IS NULL)
);
COMMENT ON TABLE pub.inquiry IS '照会';

CREATE TABLE pub.open_item (
  id              TEXT PRIMARY KEY CHECK (id ~ '^OI[0-9]{4,}$'),
  person_id       TEXT REFERENCES pub.person(id),
  target_table    TEXT,
  target_id       TEXT,
  target_column   TEXT,
  question        TEXT NOT NULL,
  reason          TEXT NOT NULL CHECK (reason IN ('未調査','調査したが該当なし','未公開','資料間で記載が相違','請求が必要','日付を幅でしか特定できない','未入力','許諾が必要')),
  how_to_resolve  TEXT,
  inquiry_id      TEXT REFERENCES pub.inquiry(id),
  status          TEXT NOT NULL DEFAULT '未解決' CHECK (status IN ('未解決','解決','あきらめた')),
  opened_on       DATE NOT NULL,
  resolved_on     DATE,
  CHECK ((status = '未解決') = (resolved_on IS NULL)),
  CHECK (target_id IS NULL OR target_table IS NOT NULL)
);
COMMENT ON TABLE pub.open_item IS '未確認事項';

CREATE TABLE pub.fact_source (                        -- 例外（列ごと）と追加（target_column が空）
  id             TEXT PRIMARY KEY CHECK (id ~ '^SL[0-9]{6,}$'),
  target_table   TEXT NOT NULL,
  target_id      TEXT NOT NULL,                     -- いろいろな表を指すので外部キーにできない。load.py の検査で確かめる
  target_column  TEXT,                              -- 〔幅〕は頭の名前（start, birth…）で書く
  source_id      TEXT NOT NULL REFERENCES pub.source(id),
  role           TEXT NOT NULL CHECK (role IN ('根拠','補足','反証','理由')),
  locator        TEXT,
  note           TEXT                               -- その出典が言っていること（要点）
);
CREATE UNIQUE INDEX fact_source_unique ON pub.fact_source(target_table, target_id, COALESCE(target_column,''), source_id, role);
COMMENT ON TABLE pub.fact_source IS '出典の紐付け（原則は各行の source_id）';

CREATE TABLE pub.correction (
  id              TEXT PRIMARY KEY CHECK (id ~ '^CO[0-9]{4,}$'),
  target_table    TEXT NOT NULL,
  target_id       TEXT NOT NULL,
  target_column   TEXT,
  old_value       TEXT,
  new_value       TEXT,
  reason          TEXT NOT NULL,
  requested_by    TEXT NOT NULL CHECK (requested_by IN ('本人','読者','運営','政党','議会局','その他')),
  requester_name  TEXT,                             -- 本人・政党・議会局の時だけ。私人は priv.correction_requester
  requested_on    DATE,
  corrected_at    TIMESTAMPTZ NOT NULL,
  source_id       TEXT REFERENCES pub.source(id),
  CHECK (requested_by NOT IN ('読者','その他') OR requester_name IS NULL)
);
COMMENT ON TABLE pub.correction IS '訂正';

CREATE TABLE pub.id_redirect (
  old_id  TEXT PRIMARY KEY,
  new_id  TEXT,                                     -- 削除なら空
  kind    TEXT NOT NULL CHECK (kind IN ('統合','削除','誤登録')),
  reason  TEXT NOT NULL,
  on_date DATE NOT NULL,
  CHECK (new_id IS NULL OR new_id <> old_id),
  CHECK ((kind = '統合') = (new_id IS NOT NULL))
);
COMMENT ON TABLE pub.id_redirect IS 'ID の付け替え記録（欠番の行き先）';

-- 列ごとの「配り方」とライセンス（法務の確認 12/9・運営者 12/9）。OSS データの書き出し（db/export.py --publish）はこの表を見る
--   配る（データのライセンスの対象外）  OSS データに入れる。ただしデータのライセンス（CC BY など）はかからない
--   許諾した人の分だけ配る               サイトには出す。OSS データには permission_kind の許諾がある人の行だけ
--   配らない（出典から取れる）           OSS データに入れない。pointer の場所から自分で取れる
--   配らない（個人の情報）               OSS データにもサイトにも出さない。取れる場所も書かない
-- pub の列でここに無いものは、全部「配る」（データのライセンスがかかる）
CREATE TABLE pub.column_license (
  schema_name      TEXT NOT NULL CHECK (schema_name IN ('pub','site','priv')),
  table_name       TEXT NOT NULL,
  column_name      TEXT NOT NULL,
  distribution     TEXT NOT NULL CHECK (distribution IN ('配る（データのライセンスの対象外）','許諾した人の分だけ配る','配らない（出典から取れる）','配らない（個人の情報）')),
  permission_kind  TEXT CHECK (permission_kind IN ('写真の掲載','写真のOSS再配布','公約の原文のOSS再配布','訂正の窓口')),
  license_note     TEXT NOT NULL,                   -- 画面と README に出す文
  basis            TEXT NOT NULL,                   -- 何を根拠に使っているか
  pointer          TEXT,                            -- 配らない時に、どこから取れるか（OSS データの中のどの列を見ればよいか）
  PRIMARY KEY (schema_name, table_name, column_name),
  CHECK ((distribution = '許諾した人の分だけ配る') = (permission_kind IS NOT NULL)),
  CHECK (distribution IN ('配る（データのライセンスの対象外）','配らない（個人の情報）') OR pointer IS NOT NULL),
  CHECK (schema_name <> 'pub' OR distribution = '配る（データのライセンスの対象外）'),
  CHECK (schema_name <> 'priv' OR distribution LIKE '配らない%'),
  CHECK (schema_name <> 'site' OR distribution IN ('許諾した人の分だけ配る','配らない（出典から取れる）'))
);
COMMENT ON TABLE pub.column_license IS '列ごとの配り方とライセンスの注記（pub のここに無い列は、全部配る）';

-- =====================================================================
-- K. 区の基本情報（2026-12-11）
-- =====================================================================
-- 公的な統計（区・都・国の公表資料）の値を、1 行に 1 つの値で持つ（縦長）。サイトの「中央区の基本情報」のページが読む
-- 持つのは出典の表に載っている値だけ。割合・合計・順位など、こちらで計算した値は持たない（サイトで計算し、計算した値と示す）
-- 時点の値（○年○月○日現在）は as_of、期間の値（○年中）は period_start・period_end。time_text は出典の書き方のまま
-- 2026-12-12 暮らし（世帯・住まい・子育て・教育・高齢・外国人住民）：分野 field と区分 category を足し、指標・単位・範囲（外国人）を広げた
-- 2026-12-15 KH3（昼夜間人口・地価・交通・施設・安全・防災・財政・投票率）：分野は表 stat_field に移した（ページと 1 対 1）。
--   指標・単位・範囲・年齢区分の許可リストは外した（分野が増えて数百になるため。決まりは checks.sql 2-21 で確かめる）。
--   地域の細かさ area_level（都・区部・区・選挙区・地域・町丁・投票区・消防署）と町丁のコード chocho_code（表 chocho）を足した。
--   割合の 0〜100・0 以上・期間の指標の決まりは、人口・暮らしの分野だけに掛ける（変動率・比率・収支は負や 100 超がある）

-- 分野（サイトの「中央区の基本情報」のページと 1 対 1。並びはメニューの順）
CREATE TABLE pub.stat_field (
  field             TEXT PRIMARY KEY,              -- 分野の名前（stat_value・facility の field）
  sort_order        INT NOT NULL UNIQUE,           -- メニューの順
  page_path         TEXT NOT NULL UNIQUE CHECK (page_path ~ '^kihon/[a-z_]+\.html$'),  -- サイトのページ
  page_title        TEXT NOT NULL,                 -- ページの見出し
  note              TEXT
);
COMMENT ON TABLE pub.stat_field IS '区の基本情報の分野（サイトの「中央区の基本情報」の分野のページと 1 対 1）';

-- 中央区の町丁（区の「町丁別の地域区分」。地域〈京橋・日本橋・月島〉の当て方の元）
CREATE TABLE pub.chocho (
  code              TEXT PRIMARY KEY CHECK (code ~ '^13102[0-9]{5}$'),  -- 区の町丁コード（10 桁）
  name              TEXT NOT NULL UNIQUE,          -- 町丁の名前（数字は半角。例：銀座1丁目・明石町）
  kuni_code         TEXT CHECK (kuni_code ~ '^13102[0-9]{4,6}$'),     -- 国勢調査の小地域コード
  chiiki            TEXT CHECK (chiiki IN ('京橋地域','日本橋地域','月島地域')),  -- 地域（決まらない所は空）
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT
);
COMMENT ON TABLE pub.chocho IS '中央区の町丁と地域（京橋・日本橋・月島）の対応。町丁の値を地域ごとに足す時の元';

CREATE TABLE pub.stat_value (
  id                TEXT PRIMARY KEY CHECK (id ~ '^SV[0-9]{6,}$'),
  field             TEXT NOT NULL REFERENCES pub.stat_field(field),  -- 分野（サイトの「中央区の基本情報」のページ）
  stat_name         TEXT NOT NULL,                 -- 統計の名前（出典の名前のまま。例：住民基本台帳による東京都の世帯と人口）
  stat_table        TEXT,                          -- 出典の表の名前（例：第9-1表 区市町村年齢3区分別人口）
  measure           TEXT NOT NULL,                 -- 指標（人口・地価公示価格・刑法犯の認知件数 など。何の数かが分かる名前）
  area              TEXT NOT NULL,                 -- 地域（中央区・京橋地域・千代田区・区部・銀座1丁目・第1投票区（京橋プラザ）など）
  area_level        TEXT NOT NULL CHECK (area_level IN ('都','区部','区','選挙区','地域','町丁','投票区','消防署')),  -- 地域の細かさ
  area_code         TEXT CHECK (area_code ~ '^13[0-9]{3}$'),  -- 全国地方公共団体コード（都・区部・区だけ。区の中は空）
  chocho_code       TEXT REFERENCES pub.chocho(code),         -- 町丁のコード（area_level が町丁の時。町丁不詳などは空）
  population_scope  TEXT NOT NULL,                 -- 範囲（総数＝外国人を含む・日本人・外国人、事業所の民営 など）
  age_group         TEXT NOT NULL DEFAULT '全年齢', -- 年齢区分（0〜14歳・20歳代・1年〈学年〉など）
  category          TEXT NOT NULL DEFAULT '総数',  -- 区分（世帯人員1人・持ち家・公立・中国 など。分けない値と合計は「総数」）
  as_of             DATE,                          -- 時点（○年○月○日現在）
  period_start      DATE,                          -- 期間（○年中・○年度）のはじめ
  period_end        DATE,                          -- 期間のおわり
  time_text         TEXT NOT NULL,                 -- 出典の書き方（令和8年1月1日現在・令和7年中 など）
  value             NUMERIC NOT NULL,
  unit              TEXT NOT NULL CHECK (unit <> '' AND unit !~ '[（）()]'),  -- 単位だけ（税込などの注は note に）
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT,
  CHECK ((as_of IS NULL) <> (period_start IS NULL)),
  CHECK ((period_start IS NULL) = (period_end IS NULL)),
  CHECK (period_start IS NULL OR period_start <= period_end),
  CHECK ((area_code IS NOT NULL) = (area_level IN ('都','区部','区'))),
  CHECK (chocho_code IS NULL OR area_level = '町丁'),
  CHECK (field NOT IN ('人口','暮らし') OR (unit = '%') = (measure IN ('人口の構成比','保育サービス利用率'))),
  CHECK (field NOT IN ('人口','暮らし') OR unit <> '%' OR (value >= 0 AND value <= 100)),
  CHECK (measure <> '人口の構成比' OR age_group <> '全年齢'),
  CHECK (field NOT IN ('人口','暮らし') OR (period_start IS NOT NULL) = (measure IN ('他県からの転入数','他県への転出数','他県との移動増減','都内間の転入数',
                                                  '都内間の転出数','都内間の移動増減','出生数','死亡数','自然増減'))),
  CHECK ((population_scope = '外国人') = (measure = '外国人人口')),
  CHECK (field NOT IN ('人口','暮らし') OR measure NOT LIKE '%増減' OR unit = '人'),
  CHECK (field NOT IN ('人口','暮らし') OR measure LIKE '%増減' OR value >= 0),
  UNIQUE (stat_name, measure, area, population_scope, age_group, category, time_text)
);
COMMENT ON TABLE pub.stat_value IS '区の基本情報：公的な統計の値（1 行に 1 つの値。出典の表に載っている値だけ）';
COMMENT ON COLUMN pub.stat_value.population_scope IS '範囲。人口は総数（外国人を含む）か日本人か（住民基本台帳に外国人住民が含まれるのは 2012 年 7 月から）。事業所は民営・国、地方公共団体など';
COMMENT ON COLUMN pub.stat_value.time_text IS '出典の書き方の時点・期間（令和8年1月1日現在・令和7年中 など）';
COMMENT ON COLUMN pub.stat_value.field IS '分野（表 stat_field。サイトの「中央区の基本情報」の分野のページと同じ）';
COMMENT ON COLUMN pub.stat_value.category IS '区分（世帯人員・家族類型・住宅の所有の関係・建て方・公立と私立・国籍など）。分けない値と、区分の合計は「総数」（学校の国公私立の合計は「国公私立計」）';
COMMENT ON COLUMN pub.stat_value.area_level IS '地域の細かさ：都（東京都）・区部・区（23区の各区）・選挙区（衆議院の小選挙区）・地域（京橋・日本橋・月島）・町丁・投票区（在外選挙人を含む）・消防署（管轄区域）';

-- 施設・場所の一覧（区の基本情報の地図と一覧。同じ場所が分野をまたいで出る時は facility_key が同じ）
-- 一覧を数えた件数は持たない（サイト・MCP で数えて「計算した値」と示す）
CREATE TABLE pub.facility (
  id                TEXT PRIMARY KEY CHECK (id ~ '^FC[0-9]{6,}$'),
  field             TEXT NOT NULL REFERENCES pub.stat_field(field),  -- どの分野のページの一覧か
  facility_key      TEXT NOT NULL,                 -- 同じ場所をまとめる鍵（名前をそろえた形。名前が同じでも 250m より離れていれば別の鍵）
  kind              TEXT NOT NULL,                 -- 種類（小学校・交番・指定緊急避難場所・区立駐輪場・地価公示の標準地 など）
  name              TEXT NOT NULL,                 -- 出典の名前
  address           TEXT,                          -- 所在地（出典の書き方）
  chiiki            TEXT CHECK (chiiki IN ('京橋地域','日本橋地域','月島地域','区外')),  -- 地域（所在地の町丁から当てた）
  lat               NUMERIC CHECK (lat BETWEEN 20 AND 46),
  lon               NUMERIC CHECK (lon BETWEEN 122 AND 154),
  coord_source      TEXT,                          -- 緯度・経度の出どころ（出典の緯度・経度・国土数値情報から計算した位置 など）
  as_of             DATE,                          -- 時点（分かる時だけ）
  time_text         TEXT,                          -- 時点の出典の書き方（時点の明記なし・2022年 など）
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  detail            TEXT,                          -- 種類ごとの項目（JSON。定員・災害の種類・設置者・用途地域 など）
  note              TEXT,
  CHECK ((lat IS NULL) = (lon IS NULL)),
  CHECK (lat IS NULL OR coord_source IS NOT NULL),
  CHECK (detail IS NULL OR detail LIKE '{%}')
);
COMMENT ON TABLE pub.facility IS '区の基本情報：施設・場所の一覧（学校・交番・避難場所・駐輪場・投票所・駅・地価の地点・バスの系統 など）';

-- 区の基本情報の出来事（交通の新線・BRT の計画などの年表）
CREATE TABLE pub.stat_event (
  id                TEXT PRIMARY KEY CHECK (id ~ '^EV[0-9]{4,}$'),
  field             TEXT NOT NULL REFERENCES pub.stat_field(field),
  project           TEXT NOT NULL,                 -- 何の出来事か（都心部・臨海地域地下鉄・東京BRT など）
  date_earliest     DATE NOT NULL,                 -- 日付（月までしか分からない時は月のはじめ〜おわり）
  date_latest       DATE NOT NULL,
  date_text         TEXT NOT NULL,                 -- 出典の書き方（令和4年11月 など）
  event             TEXT NOT NULL,
  source_id         TEXT NOT NULL REFERENCES pub.source(id),
  note              TEXT,
  CHECK (date_earliest <= date_latest)
);
COMMENT ON TABLE pub.stat_event IS '区の基本情報：出来事の年表（計画の決定・開業の予定 など。出典の書き方のまま）';

-- =====================================================================
-- L. 請願と紹介議員（2026-12-15）
-- =====================================================================
-- 区議会の「請願の件名と審査結果」の一覧の請願（平成23年5月〜）。1 つの請願が 2 つの委員会に付託された時は a・b の 2 行
-- 紹介議員は一覧に載っていないため、会議録で紹介議員として言及された議員を petition_introducer に持つ（運営者 12/15）。
--   status「紹介議員」は、名前を挙げた言及（本人の発言・他の発言者・委員長の報告〈追加〉）と、議事の流れ
--   （委員長が紹介議員の趣旨説明を求めた後に説明した）の両方（運営者 12/15：議事の流れも紹介議員に数える）。
--   status「取消し」（紹介議員を取り消した記録が最後のもの）は持つが、サイト・MCP に出さず、数えない（運営者 12/15）
CREATE TABLE pub.petition (
  id                     TEXT PRIMARY KEY CHECK (id ~ '^PT[0-9]{4,}$'),
  petition_no            TEXT NOT NULL UNIQUE CHECK (petition_no ~ '^(H23|H27|R01|R05)-[0-9]{2}[a-z]?$'),  -- 一覧の任期と番号（R05-01。2 つの委員会は H23-03a・b）
  petition_key           TEXT NOT NULL CHECK (petition_key ~ '^(H23|H27|R01|R05)-[0-9]{2}$'),            -- 請願の単位（H23-03a・b は H23-03）
  term_code              TEXT NOT NULL CHECK (term_code IN ('H23','H27','R01','R05')),
  term_label             TEXT NOT NULL,                 -- 一覧の任期の区切り（令和5年5月〜現在 など）
  number                 INT NOT NULL CHECK (number > 0),
  title                  TEXT NOT NULL,                 -- 一覧の件名のまま
  received_on            DATE NOT NULL,                 -- 受理
  referred_on            DATE,                          -- 付託
  committee              TEXT,                          -- 付託された委員会（「委員会」を除いた名前。付託の前に取り下げた時は空）
  committee_decided_on   DATE,
  committee_result       TEXT CHECK (committee_result IN ('採択','趣旨採択','不採択','取下げ','審議未了','審査中')),
  plenary_decided_on     DATE,
  plenary_result         TEXT CHECK (plenary_result IN ('採択','趣旨採択','不採択','取下げ','審議未了','審査中')),
  bill_id                TEXT REFERENCES pub.bill(id),  -- 議決の記録（pub.bill の請願）と件名が一致したものだけ
  introducer_status      TEXT NOT NULL CHECK (introducer_status IN ('確認できた','確認できていない')),  -- 会議録で紹介議員の言及を確認できたか
  unconfirmed_reason     TEXT,                          -- 確認できていない時の事情
  unconfirmed_source_id  TEXT REFERENCES pub.source(id),
  source_id              TEXT NOT NULL REFERENCES pub.source(id),   -- 請願の件名と審査結果の一覧
  note                   TEXT,
  CHECK (substr(petition_no, 1, 6) = petition_key),
  CHECK (substr(petition_key, 1, 3) = term_code),
  CHECK ((introducer_status = '確認できていない') = (unconfirmed_reason IS NOT NULL)),
  CHECK (unconfirmed_source_id IS NULL OR introducer_status = '確認できていない')
);
COMMENT ON TABLE pub.petition IS '請願（区議会の「請願の件名と審査結果」の一覧。2 つの委員会に付託された請願は委員会ごとに 1 行）';
COMMENT ON COLUMN pub.petition.introducer_status IS '会議録で紹介議員の言及を確認できたか（議事の流れによるものを含む）。確認できていない請願にも紹介議員はいる（会議録に名前が出ていない）';

CREATE TABLE pub.petition_introducer (
  id               TEXT PRIMARY KEY CHECK (id ~ '^PTI[0-9]{4,}$'),
  petition_id      TEXT NOT NULL REFERENCES pub.petition(id),
  person_id        TEXT NOT NULL REFERENCES pub.person(id),
  status           TEXT NOT NULL CHECK (status IN ('紹介議員','取消し')),   -- 取消し：最後の記録が紹介議員の取消し（サイト・MCP に出さない・数えない）
  evidence_kind    TEXT NOT NULL CHECK (evidence_kind IN ('本人の発言','他の発言者が名前を挙げる','委員長の報告（追加）','議事の流れ','委員長の報告（取消し）')),
  name_in_minutes  TEXT,                                   -- 会議録の表記（姓だけのことがある）
  meeting_name     TEXT NOT NULL,
  held_on          DATE NOT NULL,
  quote            TEXT NOT NULL,                          -- 会議録の該当の発言（原文のまま。前後を「…」で省いたもの）
  speech_id        TEXT REFERENCES pub.speech(id),         -- 本人の発言が pub.speech にある時（2019年6月以降）
  source_id        TEXT NOT NULL REFERENCES pub.source(id), -- 会議録
  note             TEXT,
  UNIQUE (petition_id, person_id),
  CHECK ((status = '取消し') = (evidence_kind = '委員長の報告（取消し）'))
);
COMMENT ON TABLE pub.petition_introducer IS '請願の紹介議員（会議録で紹介議員として言及された議員。請願×議員で 1 行。根拠は最も確かな言及 1 つ）';
COMMENT ON COLUMN pub.petition_introducer.evidence_kind IS '本人の発言／他の発言者が名前を挙げる／委員長の報告（追加）＝名前を挙げた言及。議事の流れ＝委員長が紹介議員の趣旨説明を求めた後に説明した（名前を挙げた文は無い）';

-- =====================================================================
-- M. 立候補予定者（政党の公式の発表。2026-12-15）
-- =====================================================================
-- 次の選挙（2027年4月）の立候補予定者のうち、政党が公式に発表した公認・推薦・支持だけ。報道・SNS は材料にしない。
-- 立候補の届出ではないので pub.candidacy（届出・結果）とは分ける。発表が取り消されたら行を消さず status を「取消」に
CREATE TABLE pub.announced_candidate (
  id               TEXT PRIMARY KEY CHECK (id ~ '^CP[0-9]{4,}$'),
  election_kind    TEXT NOT NULL CHECK (election_kind IN ('区議選','区長選')),
  election_id      TEXT REFERENCES pub.election(id),       -- 区議選は E2027、区長選は E2027K（office は checks.sql で突き合わせる）
  person_id        TEXT REFERENCES pub.person(id),         -- DB に既にいる人だけ（新人は空）
  announced_name   TEXT NOT NULL,                          -- 発表の表記
  announced_kana   TEXT NOT NULL,                          -- 発表のよみ（並びに使う）
  incumbency       TEXT CHECK (incumbency IN ('現','新','元')),  -- 発表の表記（記載なしは空）
  term_count       INT CHECK (term_count > 0),             -- 発表の期別
  age              INT CHECK (age BETWEEN 25 AND 120),     -- 発表の年齢
  age_basis        TEXT,                                   -- その年齢がいつの時点か
  occupation       TEXT,                                   -- 発表の職業・肩書
  status           TEXT NOT NULL DEFAULT '予定' CHECK (status IN ('予定','取消')),
  source_id        TEXT NOT NULL REFERENCES pub.source(id),
  note             TEXT,
  CHECK (election_kind <> '区議選' OR election_id IS NOT NULL),
  CHECK ((age IS NULL) = (age_basis IS NULL))
);
COMMENT ON TABLE pub.announced_candidate IS '立候補予定者（政党が公式に発表した公認・推薦・支持。立候補の届出ではない）';

CREATE TABLE pub.announced_endorsement (
  id               TEXT PRIMARY KEY CHECK (id ~ '^CPE[0-9]{4,}$'),
  candidate_id     TEXT NOT NULL REFERENCES pub.announced_candidate(id),
  org_id           TEXT NOT NULL REFERENCES pub.org(id),   -- 発表した政党（kind＝政党）
  kind             TEXT NOT NULL CHECK (kind IN ('公認','推薦','支持')),
  announced_on     DATE,                                   -- 最初の発表の日（記載が無ければ空）
  as_of            DATE,                                   -- 発表に書かれた「○○現在」の日
  retrieved_on     DATE,                                   -- 「○○現在」が無い発表を取得した日
  source_id        TEXT NOT NULL REFERENCES pub.source(id),
  note             TEXT,
  UNIQUE (candidate_id, org_id, kind),
  CHECK (announced_on IS NOT NULL OR as_of IS NOT NULL OR retrieved_on IS NOT NULL)
);
COMMENT ON TABLE pub.announced_endorsement IS '立候補予定者の公認・推薦・支持（政党の発表ごと）。ほかの出典は fact_source';

CREATE TABLE pub.party_announcement (
  id                      TEXT PRIMARY KEY CHECK (id ~ '^CPP[0-9]{2,}$'),
  party_name              TEXT NOT NULL UNIQUE,            -- 政党の正式名（「その他の政党・政治団体」は 1 行にまとめる）
  party_kana              TEXT NOT NULL,                   -- 並び（五十音。「その他」は最後）
  org_id                  TEXT REFERENCES pub.org(id),
  publisher               TEXT NOT NULL,                   -- 探した発表の出し手（党本部・都連など）
  kugi_status             TEXT NOT NULL CHECK (kugi_status IN ('発表あり','発表は見つかっていない','確認できていない')),
  kucho_status            TEXT NOT NULL CHECK (kucho_status IN ('発表あり','発表は見つかっていない','確認できていない')),
  latest_announcement_on  DATE,                            -- 確かめた発表（中央区に限らない）のうち最新の日
  searched                TEXT NOT NULL,                   -- 探した所
  source_id               TEXT REFERENCES pub.source(id),  -- 探した発表（ほかは fact_source）。探した所に保存物が無い政党は空
  note                    TEXT
);
COMMENT ON TABLE pub.party_announcement IS '政党ごとの立候補予定者の発表の状況（中央区の区議選・区長選。「発表は見つかっていない」は公認が無いという意味ではない）';

-- =====================================================================
-- N. 次の選挙への本人の表明（2026-12-20 B21）
-- =====================================================================
-- 議員・候補者本人が、自分のブログ・SNS・会見などで表明した「次の選挙に立候補する・しない」。
-- 政党の発表（announced_candidate）とも、立候補の届出・結果（candidacy・candidacy_status）とも分ける。
-- summary はこちらで書いた要旨（本人の文を長く写さない）。表明を取り消したら行を消さず status を「撤回」に
CREATE TABLE pub.candidacy_intent (
  id                TEXT PRIMARY KEY CHECK (id ~ '^CI[0-9]{4,}$'),
  person_id         TEXT NOT NULL REFERENCES pub.person(id),
  election_id       TEXT NOT NULL REFERENCES pub.election(id),   -- 表明が指す選挙（区議選 E2027 など。office は checks.sql で突き合わせる）
  intent            TEXT NOT NULL CHECK (intent IN ('立候補しない','立候補する','まだ決めていないと答弁')),   -- 3 つ目は区議会での答弁（立候補する・しないに数えない。2026-12-28 B41）
  stated_earliest   DATE, stated_latest DATE, stated_text TEXT, stated_estimated BOOLEAN NOT NULL DEFAULT FALSE,   -- 表明した日（〔幅〕）
  summary           TEXT NOT NULL,                              -- 表明の要旨（こちらで書いた中立の文）
  status            TEXT NOT NULL DEFAULT '表明' CHECK (status IN ('表明','撤回')),
  source_id         TEXT NOT NULL REFERENCES pub.source(id),    -- 本人の表明そのもの（会議録が未公開の答弁は、質問した議員の記録。ほかの出典は fact_source）
  note              TEXT,
  UNIQUE (person_id, election_id, intent, source_id),
  CHECK (stated_earliest IS NULL OR stated_latest IS NULL OR stated_earliest <= stated_latest)
);
COMMENT ON TABLE pub.candidacy_intent IS '次の選挙への本人の表明（立候補する・しない。本人のブログ・SNS など。政党の発表・立候補の届出ではない）';

-- =====================================================================
-- O. いま公開している政策・2027年の選挙に向けた確認の状況（2026-12-28 B41）
-- =====================================================================
-- 現職の議員と、現職でない立候補予定者の、本人・政党の公式のページにある政策。柱 1 つを 1 行に、運営者が短く言い直した文（原文ではない）。
-- 選挙公報などの公約の原文（pledge_item）とは分ける。前の選挙の時の政策は入れない（選挙公約に掲載）
CREATE TABLE pub.published_policy (
  id           TEXT PRIMARY KEY CHECK (id ~ '^PO[0-9]{4,}$'),
  person_id    TEXT NOT NULL REFERENCES pub.person(id),
  seq          INT NOT NULL,                        -- ページに並ぶ順
  heading      TEXT NOT NULL,                       -- 柱の名前
  text         TEXT NOT NULL,                       -- 運営者が短く言い直した文
  field        TEXT,                                -- 分野のタグ（; で区切る。pledge_tag）
  theme        TEXT,                                -- テーマのタグ（; で区切る。pledge_tag）
  time_kind    TEXT NOT NULL CHECK (time_kind IN ('2027年の選挙に触れている','2026年の物','時期の記載なし')),
  time_text    TEXT,                                -- いつの物か
  time_basis   TEXT NOT NULL,                       -- 時期の根拠
  value_basis  TEXT NOT NULL CHECK (value_basis IN ('資料から分かる','論理的に確定','推定')),
  item_count   INT CHECK (item_count > 0),          -- 柱の下にある細かい項目の数（数えた物だけ）
  source_id    TEXT NOT NULL REFERENCES pub.source(id),
  checked_on   DATE NOT NULL,
  note         TEXT,
  UNIQUE (person_id, seq)
);
COMMENT ON TABLE pub.published_policy IS 'いま公開している政策（本人・政党の公式のページにある政策を、柱ごとに運営者が短く言い直した文。原文は出典）';

-- 探した結果。「見つかっていない」は、立候補しない・政策が無いという意味ではない
CREATE TABLE pub.election_check (
  id           TEXT PRIMARY KEY CHECK (id ~ '^EK[0-9]{4,}$'),
  person_id    TEXT NOT NULL REFERENCES pub.person(id),
  election_id  TEXT NOT NULL REFERENCES pub.election(id),
  topic        TEXT NOT NULL CHECK (topic IN ('立候補の表明','公開している政策')),
  result       TEXT NOT NULL CHECK (result IN ('表明あり','党の公認を本人も報告','見つかっていない','確認していない','公開あり','前の選挙の時の物だけ')),
  searched     TEXT NOT NULL,                       -- 探した所
  checked_on   DATE NOT NULL,
  source_id    TEXT REFERENCES pub.source(id),      -- 「党の公認を本人も報告」の投稿など
  note         TEXT,
  UNIQUE (person_id, election_id, topic),
  CHECK ((topic = '立候補の表明') = (result IN ('表明あり','党の公認を本人も報告','確認していない')) OR result = '見つかっていない')
);
COMMENT ON TABLE pub.election_check IS '2027年の選挙に向けた本人の表明・公開している政策を探した結果（「見つかっていない」は、立候補しない・政策が無いという意味ではない）';
