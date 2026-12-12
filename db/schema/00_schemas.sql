-- 中央区議会 情報サイト スキーマ v3（PostgreSQL 17）2026-12-09
-- 物理設計 `design/05_物理設計_v3.md`。土台は論理設計 v2（design/04・schema_v2.sql。v2 は残してある）
--
-- ファイルは番号の順に流す（db/load.py が流す）
--   00_schemas.sql      置き場所（スキーマ）と、くり返し使う型（ドメイン）
--   10_pub_tables.sql   配る表（OSS データに全部入る）
--   20_priv_site.sql    サイトに出す表（site）と、手元だけの表（priv）
--   30_views.sql        ビュー（導いた値）。表を消さずに何度でも作り直せる
--   40_indexes.sql      索引（個人ページ・議会全体の検索を速くする）
--
-- 置き場所（12/9 運営者「順番が逆。配布できる範囲で配布する」で意味を言い直した）
--   サイトが主。DB にはサイトに要るものを全部持つ。OSS データは、その中から配れるものだけを書き出す
--   pub  = サイトに出す・OSS データにも全部入る（事実・こちらの記録・40条で使う質疑の原文）
--   site = サイトに出す・OSS データには許諾した人の行だけ入る（公約の原文・写真）。入らない行も、取れる場所は pub にある
--   priv = 手元だけ。サイトにも OSS データにも出さない（X の投稿の本文・個人の連絡先・手元のファイルの場所）
--   列ごとの配り方は pub.column_license に書く。db/export.py --publish はそれを見て選ぶ

CREATE SCHEMA IF NOT EXISTS pub;
CREATE SCHEMA IF NOT EXISTS priv;
CREATE SCHEMA IF NOT EXISTS site;

-- 得票（按分票で小数3桁まで）。scale を固定しないので、CSV の書き方（1074 と 1699.439）がそのまま往復する
CREATE DOMAIN pub.d_votes AS NUMERIC CHECK (VALUE >= 0 AND scale(VALUE) <= 3);
-- 率（%）。小数2桁まで
CREATE DOMAIN pub.d_pct AS NUMERIC CHECK (VALUE >= 0 AND VALUE <= 100 AND scale(VALUE) <= 2);
-- 町名まで（番地より下を持たない）。数字・丁目・番地・号が入っていたら止める
CREATE DOMAIN pub.d_town AS TEXT CHECK (
  VALUE !~ '[0-9０-９]' AND VALUE !~ '丁目|番地|号' AND VALUE !~ '[一二三四五六七八九十〇]番'
);
-- 賛否
CREATE DOMAIN pub.d_vote_choice AS TEXT CHECK (VALUE IN ('賛成','反対','退席','欠席','棄権'));
