"""公開用 SQLite の確かめ（design/07 §3-2 の「書き出した SQLite に対する checks」）。書き出しのたびに回す

使い方
  python db/checks_sqlite.py build/public_r20261210.sqlite
  （db/export_sqlite.py は書き出しの後で自動で回す。NG が 1 つでもあれば、そのファイルでイメージを作らない）

確かめること
  1. site・priv の区画から来た表が無い（表は pub の表と、全文検索・説明の表だけ。例外は MCP 用の公約の原文 pledge_text だけ（12/11）
     pledge_text はサイトと同じビュー（site.v_pledge_text）・同じ判定（原文を出す行だけ・削除の申し出の人は入れない）で作られている
  2. withheld の値（公約の原文・写真・投稿の本文など、配らない文字）が 0 件。探し方は export.py の withheld_values と同じ
     公開の文に内部の言葉の目印が 0 件（目印の一覧は db/public_text.py。12/9 夜に足した）
     公開の説明の文（note・reason・question など）にくだけた言い方「分からない・分かっていない」が 0 件（public_text.STYLE_MARKERS。12/11 に足した）
     数え方の本文（rubric_version.body）と判定の理由（activity_judgment.reason）にメモ口調の目印が 0 件（public_text.MEMO_MARKERS。12/11 夕に足した）
  3. 「止める」表に載った行が 0 件
  4. 表ごとの件数が作業用 DB の公開分と一致（中身も全部の行で一致）
  5. 外部キーの整合（PRAGMA foreign_key_check）と、ファイルが壊れていない（PRAGMA integrity_check）
  6. ビューが全部 SELECT でき、中身が作業用 DB のビューと一致
  7. 全文検索（trigram）の索引がもとの表と合っていて、もとの表の LIKE と同じ件数を返す
  8. 読み取り専用（mode=ro&immutable=1）で開け、書き込めない
"""
from __future__ import annotations

import argparse
import re
import sqlite3
import sys
from collections import Counter
from pathlib import Path

import psycopg

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402
import export  # noqa: E402
import public_text  # noqa: E402

# 公開の文のデータの取り方の言葉（checks.sql 2-27 の how_words と同じ。12/16 R46・R46K）
HOW_WORDS = (r"(?<![A-Za-z])API(?![A-Za-z])|api\.[a-z]|/api/|wp-json|rest_route|fxtwitter|alt=json|/cdx/"
             r"|(?<![A-Za-z])RSS(?![A-Za-z])|フィード(?!バック)|sitemap|サイトマップ|lastmod|openSearch|totalResults|X-WP-"
             r"|\.xml(?![A-Za-z])|応答の見出し|同じ応答|ログインなし|(?<![A-Za-z])id [0-9]+|(?<![A-Za-z])S-[A-Z0-9]+-[0-9]"
             # 12/16 R51：置き場所と取り方の言葉（data/staging/R51/scripts/build_fixes_R51.py の R51_WORDS と同じ）
             r"|手元|ログイン|専用のブラウザ|読むだけ|Wayback|wayback|web\.archive\.org|保存記録の日|digest|DNS|WebFetch"
             r"|保存物|保存した|保存して|保存済|保存は無|に保存|を保存|取り直|区間をつない|区間を重ね|区間を区切|区間ごとに取得"
             r"|取得の時点|取得時の|取得の始まり|[朝昼夜]の取得|[0-9]の取得|[0-9] ?に取得|[0-9] 取得|取得 [0-9]|取得した範囲"
             r"|取得して|全部取得|つきで取得|本文ごと|サイトの収集|収集の決まり|間隔をあけ|間隔を大きく|検索で取った|検索の記録"
             # 12/16 R51K：§51 への検証の指摘で足した言葉（data/staging/R51K/scripts/build_fixes_R51K.py の R51K_WORDS と同じ。
             # 列挙の値〈completeness の 取り切った・未取得〉はセルの値そのものなので、前か後ろに文字がある形だけを見る）
             r"|取らない|別に読む|取っていない|写しただけ|取れた範囲|取得範囲|.未取得|未取得.|未収集|件は取得済|（取得済み）|の収集で|見て取る|を待って取る|ページを取る|取り込み直|取り込んだ|未取り込み|題名は取った|一覧を取った|一覧（[^）]*）を取った|本文を取った|別の通信|読み込み先|og:description|取れていない|.取り切|索引に出|期間を区切|〜取得日|が取れず|開いていない|開かない|転送後の URL|取った時|検索に出た分|ページの HTML|を読み込んで")
# 取り方の言葉を見ない列（理由つき。checks.sql 2-27 の how_words と同じ）：url で終わる列は出典そのものの場所（保存記録の URL は
# 出典が保存記録であることを示す）。会議録の原文（speech_remark.text・speech.range_start／range_end・petition_introducer.quote）は第三者の発言
HOW_SKIP = {("speech_remark", "text"), ("speech", "range_start"), ("speech", "range_end"), ("petition_introducer", "quote")}
HOW_SKIP_COLS = {"range_start", "range_end", "remark_text"}   # ビューに出る会議録の原文の列（名前で見る）
# 要約の 『』 を許す形（一覧の項目・見出しの名前を本人の記載のまま示す。12/16 R46K）
LIST_ITEM_RE = re.compile(r"[^『』「」]*『[^『』「」]+』の(?:項目|見出し)があります。")
from export_sqlite import (FTS, META_TABLES, MCP_SITE_TABLES, PUBLIC_OMIT_COLUMNS, SCHEMA, pledge_text_rows, public_columns,  # noqa: E402
                           stopped_rows, to_sqlite)

FTS_SHADOW = ("_data", "_idx", "_docsize", "_config")
FTS_PROBES = ["保育園", "防災訓練", "晴海地区", "子どもたち", "築地市場"]   # 全文検索と LIKE を比べる語（3 文字以上）


def open_ro(path: Path) -> sqlite3.Connection:
    return sqlite3.connect(f"{path.resolve().as_uri()}?mode=ro&immutable=1", uri=True)


def run_checks(pg, path: Path) -> bool:
    results = []

    def ok(name, cond, detail=""):
        results.append((name, bool(cond), detail))

    lite = open_ro(path)
    pub_tables = set(csvio.base_tables(pg, SCHEMA))
    hidden = set(csvio.base_tables(pg, "site")) | set(csvio.base_tables(pg, "priv"))
    stops = stopped_rows(pg)

    # 1. 表は pub と、全文検索・説明だけ
    objs = lite.execute("SELECT type, name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'").fetchall()
    tables = {n for ty, n, sql in objs if ty == "table" and not (sql or "").upper().startswith("CREATE VIRTUAL")}
    fts_shadow = {f + s for f in FTS for s in FTS_SHADOW}
    plain = tables - fts_shadow - set(FTS) - set(MCP_SITE_TABLES)
    ok(f"表は pub の表（{len(pub_tables)}）と説明の表だけ（MCP 用の公約の原文 pledge_text を除いて）", plain == pub_tables | set(META_TABLES),
       f"余分 {sorted(plain - pub_tables - set(META_TABLES))} 足りない {sorted(pub_tables - plain)}")
    ok("site・priv の区画の表が無い（MCP 用の公約の原文 pledge_text だけ例外）", not ((tables & hidden) - set(MCP_SITE_TABLES)),
       f"{sorted((tables & hidden) - set(MCP_SITE_TABLES))}")
    cols_all = {t: [r[1] for r in lite.execute(f"PRAGMA table_info({t})")] for t in plain}
    ok("写真の列が無い（photo_url）・pledge_text 以外に公約の原文の表が無い",
       not any("photo_url" in c for c in cols_all.values())
       and not any(t.endswith("pledge_text") and t not in MCP_SITE_TABLES for t in tables))
    # 公約の原文：サイトと同じビュー・同じ判定の行だけ（削除の申し出の人の行・止めた行は無い）
    want = [tuple(to_sqlite(v) for v in r) for r in pledge_text_rows(pg, stops)]
    got = lite.execute("SELECT pledge_item_id, source_id, text, budget_basis FROM pledge_text ORDER BY pledge_item_id, source_id").fetchall()
    removed = pg.execute("""SELECT count(*) FROM site.v_pledge_text v WHERE v.removal_requested""").fetchone()[0]
    leak = lite.execute("SELECT count(*) FROM pledge_text WHERE text IS NULL OR text = ''").fetchone()[0]
    site_shown = pg.execute("""SELECT count(*) FROM site.v_pledge_text WHERE display IN ('原文', '原文（抜粋）') AND text IS NOT NULL""").fetchone()[0]
    ok(f"公約の原文 pledge_text はサイトに原文を出す行と同じ（{len(got)} 行・サイト {site_shown} 行。削除の申し出の行 {removed} は入れない・空の原文なし）",
       got == want and leak == 0 and (len(got) == site_shown or stops), f"SQLite {len(got)} 期待 {len(want)} サイト {site_shown}")
    bad_cols = [t for t in pub_tables & plain if cols_all[t] != public_columns(pg, t)]
    ok("表の列が作業用 DB と同じ（名前と順。取り方の列 source.via・media_collection.method は入れない）", not bad_cols, f"{bad_cols}")
    omit_left = [f"{t}.{c}" for t, cs in PUBLIC_OMIT_COLUMNS.items() for c in cs if c in cols_all.get(t, [])]
    ok("取り方の列（source.via・media_collection.method）が公開の SQLite に無い（12/16 R46K）", not omit_left, f"{omit_left}")

    # 2. withheld の値（配らない文字）が 0 件
    secrets, in_minutes = export.withheld_values(pg)
    # 会議録の発言（speech_remark.text）は見なくてよい：会議録にもある文は withheld_values が除いてあり、残りは会議録に無い
    chunks = []
    for t in sorted(pub_tables & plain):
        tcols = [c for (c, ty) in lite.execute(f"SELECT name, type FROM pragma_table_info('{t}')") if ty == "TEXT"]
        if t == "speech_remark":
            tcols = [c for c in tcols if c != "text"]
        for c in tcols:
            chunks += [v for (v,) in lite.execute(f"SELECT {c} FROM {t} WHERE {c} IS NOT NULL")]
    blob = "\x00".join(chunks)
    hits = [x[:30] for x in secrets if x in blob]
    ok(f"withheld の値（{len(secrets)} 件。会議録にもある {len(in_minutes)} 件は除く）が 0 件", not hits, f"{hits[:5]}")
    paths = [x[:60] for x in chunks if re.search(r"[A-Za-z]:[\\/]Users|research[\\/]_raw", x)]
    ok("手元のファイルの場所が 0 件", not paths, f"{paths[:3]}")
    # 公開の文に内部の言葉（運営の中の呼び名・収集の記号・手元のファイル・設計書の節・内部の決定の書き方）が無い。
    # 目印の一覧は public_text.py（1か所）。表とビューの全部の文の列と、列の説明（_meta_comment）を見る。
    # 会議録の原文など第三者の文（public_text.SKIP_COLUMNS）と、書き出しの記録（_meta_build）は見ない
    leaks = []
    skip_any = {c for cs in public_text.SKIP_COLUMNS.values() for c in cs}
    view_names = sorted(n for ty, n, _ in objs if ty == "view")
    for t in sorted(plain) + view_names:
        if t == "_meta_build":
            continue
        skip = public_text.SKIP_COLUMNS.get(t, ()) if t in plain else skip_any
        for (c,) in lite.execute(f"SELECT name FROM pragma_table_info('{t}')"):
            if c in skip:
                continue
            for (v,) in lite.execute(f'SELECT DISTINCT "{c}" FROM {t} WHERE typeof("{c}") = \'text\''):
                leaks += [f"{t}.{c} [{name}] {s}" for name, s in public_text.find_named(v)]
    ok(f"公開の文に内部の言葉の目印が 0 件（目印 {len(public_text.MARKERS)} 種。表 {len(plain)}・ビュー {len(view_names)}）",
       not leaks, f"{len(leaks)} 件 {leaks[:5]}")

    # くだけた言い方（「分からない」など。運営者 12/11）：こちらが書いた説明の列（public_text.STYLE_COLUMNS）だけを見る。引用の列は見ない
    loose = []
    for t in sorted(plain) + view_names:
        if t in META_TABLES:
            continue
        for (c,) in lite.execute(f"SELECT name FROM pragma_table_info('{t}')"):
            if not public_text.is_style_column(c):
                continue
            for (v,) in lite.execute(f'SELECT DISTINCT "{c}" FROM {t} WHERE typeof("{c}") = \'text\''):
                loose += [f"{t}.{c} [{name}] {s}" for name, s in public_text.find_style(v)]
    ok("公開の説明の文にくだけた言い方（分からない・分かっていない）が 0 件", not loose, f"{len(loose)} 件 {loose[:5]}")

    # メモ口調（status=・版の記号・数え方の番号・迷い:・入れない。など。運営者 12/11 17:44）：数え方の本文と判定の理由だけを見る
    memo, seen_cols = [], 0
    for t, cols in public_text.MEMO_COLUMNS.items():
        for c in cols:
            if not lite.execute(f"SELECT 1 FROM pragma_table_info('{t}') WHERE name = ?", (c,)).fetchone():
                continue
            seen_cols += 1
            for (v,) in lite.execute(f'SELECT DISTINCT "{c}" FROM {t} WHERE typeof("{c}") = \'text\''):
                memo += [f"{t}.{c} [{name}] {s}" for name, s in public_text.find_memo(v)]
    ok(f"数え方の本文と判定の理由にメモ口調の目印が 0 件（目印 {len(public_text.MEMO_MARKERS)} 種・列 {seen_cols}）",
       not memo and seen_cols == sum(len(v) for v in public_text.MEMO_COLUMNS.values()), f"{len(memo)} 件 {memo[:5]}（列 {seen_cols}）")

    # 取り方の言葉（12/16 R46。§45-5。12/16 R46K で足した：RSS・フィード・サイトマップ・lastmod・openSearch・X-WP・.xml・
    # 応答の見出し・ログインなし・投稿の番号（id 25）・収集の仮の ID（S-F-41xxx））：公開の文にデータの取り方の言葉が無い。
    # 例外は会議録の原文だけ（取り方の列 source.via・media_collection.method は R46K から公開の SQLite に入れない）
    how_re = re.compile(HOW_WORDS)
    how = []
    for t in sorted(plain) + view_names:
        if t in META_TABLES:
            continue
        for (c,) in lite.execute(f"SELECT name FROM pragma_table_info('{t}')"):
            if (t, c) in HOW_SKIP or c in HOW_SKIP_COLS or c.endswith("url"):
                continue
            for (v,) in lite.execute(f'SELECT DISTINCT "{c}" FROM {t} WHERE typeof("{c}") = \'text\''):
                if how_re.search(v):
                    how.append(f"{t}.{c} {v[:40]}")
    ok("公開の文に取り方の言葉（API・RSS・フィード・サイトマップ・lastmod・手元・ログイン・Wayback・保存記録の日など）が 0 件（会議録の原文・url の列を除く）", not how, f"{len(how)} 件 {how[:5]}")
    # 報告の要約（activity_report.summary）：投稿の文を写さない（12/16 R46）。「」“” は 0、『』 は一覧の項目・見出しの名前を
    # 本人の記載のまま示す 1 か所だけ（「…に『名前』の項目があります。」「…に『名前』の見出しがあります。」。12/16 R46K）
    qs = lite.execute("SELECT count(*) FROM activity_report WHERE instr(summary, '「') + instr(summary, '」') + instr(summary, '“') + instr(summary, '”') > 0").fetchone()[0]
    qd = [r for (r, v) in lite.execute("SELECT id, summary FROM activity_report WHERE instr(summary, '『') + instr(summary, '』') > 0")
          if not LIST_ITEM_RE.fullmatch(v)]
    ok("報告の要約に「」“” が 0 件・『』 は一覧の項目・見出しの名前の 1 か所だけ（投稿の文を写さない）", qs == 0 and not qd, f"「」 {qs} 件・『』 {qd[:5]}")

    # 3. 「止める」表に載った行が 0 件
    left = 0
    for t, keys in stops.items():
        pk = csvio.primary_key(pg, SCHEMA, t)
        have = set(lite.execute(f"SELECT {', '.join(pk)} FROM {t}").fetchall())
        left += len(have & {tuple(to_sqlite(v) for v in k) for k in keys})
    ok(f"「止める」表に載った行が 0 件（止めた行 {sum(len(s) for s in stops.values())}）", left == 0, f"{left}")

    # 4. 件数と中身が作業用 DB の公開分と一致
    bad_n, bad_rows, total = [], [], 0
    for t in sorted(pub_tables & plain):
        cols = public_columns(pg, t)
        pk = csvio.primary_key(pg, SCHEMA, t)
        skip = stops.get(t, set())
        idx = [cols.index(c) for c in pk]
        want = [tuple(to_sqlite(v) for v in r) for r in pg.execute(f"SELECT {', '.join(cols)} FROM {SCHEMA}.{t}").fetchall()
                if tuple(r[i] for i in idx) not in skip]
        got = lite.execute(f"SELECT {', '.join(cols)} FROM {t}").fetchall()
        total += len(got)
        if len(want) != len(got):
            bad_n.append(f"{t} {len(got)}/{len(want)}")
        elif Counter(want) != Counter(got):
            bad_rows.append(t)
    ok(f"表ごとの件数が作業用 DB の公開分と一致（{len(pub_tables)} 表・{total:,} 行）", not bad_n, f"{bad_n[:5]}")
    ok("表ごとの中身（全部の行・全部の列）が一致", not bad_rows, f"{bad_rows[:5]}")

    # 5. 外部キー・壊れていない
    fk = lite.execute("PRAGMA foreign_key_check").fetchall()
    ok("外部キーの整合（PRAGMA foreign_key_check が 0 件）", not fk, f"{fk[:5]}")
    n_fk = sum(len(lite.execute(f"PRAGMA foreign_key_list({t})").fetchall()) for t in plain)
    n_fk_pg = pg.execute("""SELECT count(*) FROM pg_constraint co JOIN pg_namespace n ON n.oid = co.connamespace
                             WHERE co.contype = 'f' AND n.nspname = %s""", (SCHEMA,)).fetchone()[0]
    ok(f"外部キーの数が作業用 DB と同じ（{n_fk}）", n_fk == n_fk_pg, f"{n_fk}/{n_fk_pg}")
    ok("ファイルが壊れていない（PRAGMA integrity_check）", lite.execute("PRAGMA integrity_check").fetchone()[0] == "ok")

    # 6. ビュー
    views = {n for ty, n, _ in objs if ty == "view"}
    want_views = set(export.public_views(pg, SCHEMA))
    ok(f"ビューが作業用 DB の公開のビューと同じ（{len(want_views)}）", views == want_views,
       f"余分 {sorted(views - want_views)} 足りない {sorted(want_views - views)}")
    bad_v = []
    for v in sorted(views & want_views):
        cols = csvio.table_columns(pg, SCHEMA, v)
        try:
            cur = lite.execute(f"SELECT * FROM {v}")
            got_cols = [d[0] for d in cur.description]
            got = cur.fetchall()
        except sqlite3.Error as e:
            bad_v.append(f"{v}: {e}")
            continue
        want = [tuple(to_sqlite(x) for x in r) for r in pg.execute(f"SELECT {', '.join(cols)} FROM {SCHEMA}.{v}").fetchall()]
        if got_cols != cols:
            bad_v.append(f"{v}: 列 {got_cols}")
        elif stops:
            continue        # 止めた行があると、作業用 DB のビュー（止める前）と中身が違って当たり前。SELECT できるかだけ見る
        elif Counter(got) != Counter(want):
            diff = list((Counter(want) - Counter(got)).elements())[:1] + list((Counter(got) - Counter(want)).elements())[:1]
            bad_v.append(f"{v}: 行 {len(got)}/{len(want)} 例 {diff}")
    ok("ビューが全部 SELECT でき、中身が作業用 DB と一致" + ("（止めた行があるので、中身は比べていない）" if stops else ""),
       not bad_v, "; ".join(bad_v[:3]))

    # 6-2. 要約の選び（題の繰り返しの見分けと次の候補）は、サイトと MCP に同じ関数の写しがある（B35）
    root = Path(__file__).resolve().parents[1]
    blk = [re.search(r"# --- 要約の選び（.*?# --- 要約の選び ここまで", (root / f).read_text(encoding="utf-8"), re.S)
           for f in ("ui/site_v1/tools/person_json.py", "mcp/server.py")]
    ok("活動の要約の選び（pick_summary）がサイトと MCP で同じ", all(blk) and blk[0].group(0) == blk[1].group(0))

    # 7. 全文検索
    for fts, (src, col) in FTS.items():
        n_fts = lite.execute(f"SELECT count(*) FROM {fts}").fetchone()[0]
        n_src = lite.execute(f"SELECT count(*) FROM {src}").fetchone()[0]
        ok(f"全文検索 {fts} の行が {src} と同じ（{n_fts:,}）", n_fts == n_src)
        # integrity-check は INSERT の形をとるので、読み取り専用では回せない。書き込みの接続で回す（中身は変えない）
        rw = sqlite3.connect(path)
        try:
            rw.execute(f"INSERT INTO {fts}({fts}, rank) VALUES ('integrity-check', 1)")
            fts_err = ""
        except sqlite3.Error as e:
            fts_err = str(e)
        finally:
            rw.rollback()
            rw.close()
        ok("全文検索の索引がもとの表の中身と合っている（integrity-check）", not fts_err, fts_err)
        bad = []
        for w in FTS_PROBES:
            a_ = lite.execute(f"SELECT count(*) FROM {fts} WHERE {col} LIKE ?", (f"%{w}%",)).fetchone()[0]
            b_ = lite.execute(f"SELECT count(*) FROM {src} WHERE {col} LIKE ?", (f"%{w}%",)).fetchone()[0]
            if a_ != b_:
                bad.append(f"{w} {a_}/{b_}")
        ok(f"全文検索（trigram）と LIKE の件数が同じ（{', '.join(FTS_PROBES)}）", not bad, f"{bad}")

    # 7b. 区長（12/18 B15）：区長は現職の議員に入らない・区長の賛否の行は無い・区長選は office が区長
    mayor = [r[0] for r in lite.execute("SELECT person_id FROM v_person_overview WHERE is_mayor_incumbent")]
    inc = lite.execute("SELECT count(*) FROM v_person_overview WHERE is_incumbent").fetchone()[0]
    mv = lite.execute("SELECT count(*) FROM v_person_vote WHERE person_id IN (SELECT person_id FROM v_person_overview "
                      "WHERE mayor_candidacies > 0 AND candidacies = 0)").fetchone()[0]
    bad_office = lite.execute("SELECT count(*) FROM election WHERE (id GLOB 'E[0-9][0-9][0-9][0-9]K*') <> (office = '区長')").fetchone()[0]
    ok(f"区長（{','.join(mayor)}）は現職の議員に入らない（現職 {inc} 人）・区長と区長選だけの候補者の賛否の行 0・選挙の ID の K と office が合う",
       len(mayor) == 1 and mayor[0] not in {r[0] for r in lite.execute("SELECT person_id FROM v_person_overview WHERE is_incumbent")}
       and mv == 0 and bad_office == 0, f"現職 {inc}・賛否 {mv}・office {bad_office}")

    # 8. 読み取り専用
    try:
        lite.execute("CREATE TABLE _x (a)")
        ro = False
    except sqlite3.Error:
        ro = True
    ok("読み取り専用で開いて、書き込めない", ro)
    meta = dict(lite.execute("SELECT key, value FROM _meta_build").fetchall())
    lite.close()

    print(f"== 公開用 SQLite の確かめ（{path.name}、版 {meta.get('data_version')}、正本 {meta.get('source_commit')}）")
    for name, good, detail in results:
        print(f"  {'OK' if good else 'NG'}  {name}" + ("" if good or not detail else f"  {detail}"))
    n_ng = sum(1 for _, g, _ in results if not g)
    print(f"  NG の数: {n_ng} / {len(results)}")
    return n_ng == 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sqlite", help="確かめる SQLite のファイル")
    ap.add_argument("--dsn", default=export.DSN)
    a = ap.parse_args()
    with psycopg.connect(a.dsn) as pg:
        sys.exit(0 if run_checks(pg, Path(a.sqlite)) else 1)


if __name__ == "__main__":
    main()
