"""作業用 DB（PostgreSQL）→ 公開用 SQLite（MCP のイメージに入れる 1 ファイル）。design/07 §3-2

使い方
  python db/export_sqlite.py                      build/public_rYYYYMMDD.sqlite を作って、checks_sqlite.py の確かめを回す
  python db/export_sqlite.py --version r20261210  版の名前を決めて作る（ファイル名とイメージのタグに使う）
  python db/export_sqlite.py --out PATH           置き場所を決めて作る

入れるもの（公開の選り分けは export.py と同じ規則。規則を二重に持たない）
  pub の表                  全部（export_tables と同じ。ただし「止める」表に載った行と、その行を指す行は入れない）
  pub のビュー              export.public_views() が返すもの（下ごしらえの v_*_bounds は除く）。
                            SQLite 向けに書き直したもの（db/sqlite_views.sql）を入れ、中身が作業用 DB と同じかを checks で比べる
  全文検索                  speech_remark_fts（会議録の質疑の発言。FTS5 の trigram、detail=none）
                            引き方は `WHERE speech_remark_fts.text LIKE '%語%'`（3 文字以上の語は索引で速く引ける。
                            detail=none は MATCH の句（4 文字以上）を引けないが、LIKE なら引ける。索引が detail=full の
                            約 1/3（12/9 に測った：全文検索の索引 69 MB → 25 MB、ファイル全体 156 MB → 約 100 MB））
  説明                      _meta_build（版・作った時刻・正本の git）、_meta_comment（表と列の説明）
MCP だけのために入れるもの（12/11 運営者 22:53「問題ないよ」。MCP の get_pledges が公約の原文を返す）
  pledge_text               site.v_pledge_text のうち、サイトに原文を出す行（display が 原文／原文（抜粋））の原文と予算の内訳。
                            削除の申し出があった人の行・止めた公約の行は入れない。サイトと同じ扱い。
                            配布用の OSS データ（export.py --publish）・withheld には関係しない（この SQLite は MCP のイメージの中だけ）
入れないもの
  取り方の列（12/16 R46K）    source.via（直接・保存記録・検索結果など、出典にどう行き着いたか）と media_collection.method（取り方）。
                            データの取り方を公開の物に書かない決まり。作業用 DB・前の staging の作り方は変えず、公開の SQLite の列だけ外す
                            （PUBLIC_OMIT_COLUMNS。checks_sqlite.py も同じ public_columns() で比べる。サイト・MCP は前から使っていない）
  site・priv の区画は表ごと入れない（写真・投稿の本文・個人の連絡先・手元のファイルの場所）。公約の原文は上の pledge_text だけ
  OSS データ（export.py --publish）は site の許諾した人の行（v_dist_*）を入れるが、公開用 SQLite には入れない（07 §3-2）

「止める」表（07 §3-2。削除の申し出・選挙期間中の止め）
  作業用 DB に priv.publish_stop があれば当てる。まだ無い（作る時はこの列で）:
    target_table TEXT  pub の表の名前（空なら、person_id の人の行を全部の表で）
    target_id    TEXT  行の id（空なら、target_table の中の person_id の人の行を全部）
    person_id    TEXT  人
  当てた行を指している行（外部キーでつながる子の行）も、一緒に入れない
  人の行（person）そのものは person_id で止めても残す（ほかの表から指されるため。消すなら target_table=person で行を指す）
  止めた行があると、ビューの中身は作業用 DB のビュー（止める前）と違うので、checks は SELECT できるかだけ見る
  サイトの書き出しも stopped_rows() を使う（条件を 1 か所に書いて両方から使う。07 §3-3）

書き出しは一時ファイルに作り、checks が全部 OK の時だけ本当の名前にする（NG なら *.ng.sqlite を残して終わりの番号 1）
"""
from __future__ import annotations

import argparse
import os
import re
import sqlite3
import subprocess
import sys
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path

import psycopg

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402
import export  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
BUILD_DIR = ROOT / "build"
VIEWS_SQL = Path(__file__).resolve().parent / "sqlite_views.sql"
STOP_TABLE = ("priv", "publish_stop")
SCHEMA = "pub"
FTS = {"speech_remark_fts": ("speech_remark", "text")}   # 全文検索の表 → (もとの表, 列)
META_TABLES = ("_meta_build", "_meta_comment")
PUBLIC_OMIT_COLUMNS = {"source": ("via",), "media_collection": ("method",)}   # 公開の SQLite に入れない列（上の説明。12/16 R46K）
MCP_SITE_TABLES = ("pledge_text",)                    # site 区画から MCP のためだけに入れる表（上の説明）
PLEDGE_TEXT_DDL = """CREATE TABLE pledge_text (
  pledge_item_id TEXT NOT NULL,
  source_id TEXT NOT NULL,
  text TEXT NOT NULL,
  budget_basis TEXT,
  PRIMARY KEY (pledge_item_id, source_id),
  FOREIGN KEY (pledge_item_id, source_id) REFERENCES pledge_source (pledge_item_id, source_id)
)"""
PLEDGE_TEXT_COMMENT = "公約の原文（各候補者の著作物。文書の記載を原文のまま。MCP の get_pledges が返す。サイトと同じ扱いで、削除の申し出があった人の分は入れない。配布データには含めない）"


def pledge_text_rows(pg, stops: dict) -> list[tuple]:
    """MCP に入れる公約の原文の行（サイトに原文を出す行だけ）。止めた公約・原文の場所の行は入れない"""
    rows = pg.execute("""SELECT pledge_item_id, source_id, text, budget_basis FROM site.v_pledge_text
                          WHERE display IN ('原文', '原文（抜粋）') AND text IS NOT NULL AND NOT removal_requested
                          ORDER BY pledge_item_id COLLATE "C", source_id COLLATE "C" """).fetchall()
    gone_items = {k[0] for k in stops.get("pledge_item", set())}
    gone_src = set(stops.get("pledge_source", set()))
    return [r for r in rows if r[0] not in gone_items and (r[0], r[1]) not in gone_src]

TYPE_MAP = {
    "text": "TEXT", "integer": "INTEGER", "bigint": "INTEGER", "smallint": "INTEGER",
    "boolean": "INTEGER",                       # 0 / 1
    "date": "TEXT",                             # YYYY-MM-DD
    "timestamp with time zone": "TEXT",         # 2026-12-08T17:59:00+09:00（日本時間。csvio と同じ書き方）
    "numeric": "NUMERIC",                       # 得票（按分票の小数）・率
}


# ---------------------------------------------------------------------------
# 値と型
# ---------------------------------------------------------------------------
def to_sqlite(v):
    """作業用 DB の値を SQLite の値にする。checks_sqlite.py も同じ関数で比べる"""
    if v is None:
        return None
    if isinstance(v, bool):
        return 1 if v else 0
    if isinstance(v, datetime):
        return csvio.fmt(v)
    if isinstance(v, date):
        return v.isoformat()
    if isinstance(v, Decimal):
        return int(v) if v == v.to_integral_value() else float(v)
    if isinstance(v, (list, tuple)):
        return ";".join(map(str, v))            # 配列は OSS データの CSV と同じく ; でつなぐ
    return v


def q_ident(name: str) -> str:
    if not re.fullmatch(r"[a-z_][a-z0-9_]*", name):
        raise ValueError(f"名前に使えない文字: {name!r}")
    return name


# ---------------------------------------------------------------------------
# 「止める」表
# ---------------------------------------------------------------------------
def fk_edges(pg, schema: str = SCHEMA) -> list[tuple[str, list[str], str, list[str]]]:
    """(子の表, 子の列, 親の表, 親の列)。schema の中だけ"""
    q = """SELECT cl.relname,
                  ARRAY(SELECT a.attname FROM unnest(co.conkey) WITH ORDINALITY k(n, o)
                          JOIN pg_attribute a ON a.attrelid = co.conrelid AND a.attnum = k.n ORDER BY k.o),
                  fl.relname, fn.nspname,
                  ARRAY(SELECT a.attname FROM unnest(co.confkey) WITH ORDINALITY k(n, o)
                          JOIN pg_attribute a ON a.attrelid = co.confrelid AND a.attnum = k.n ORDER BY k.o)
             FROM pg_constraint co
             JOIN pg_class cl ON cl.oid = co.conrelid JOIN pg_namespace cn ON cn.oid = cl.relnamespace
             JOIN pg_class fl ON fl.oid = co.confrelid JOIN pg_namespace fn ON fn.oid = fl.relnamespace
            WHERE co.contype = 'f' AND cn.nspname = %s
            ORDER BY cl.relname, co.conname"""
    out = []
    for child, ccols, parent, pschema, pcols in pg.execute(q, (schema,)).fetchall():
        if pschema != schema:
            raise SystemExit(f"{schema}.{child} が {pschema}.{parent} を指している（公開用 SQLite に入らない表）")
        out.append((child, list(ccols), parent, list(pcols)))
    return out


def stopped_rows(pg) -> dict[str, set[tuple]]:
    """入れない行（表 → 主キーの値の組）。「止める」表が無ければ空。
    止めた行を指す子の行も足す（外部キーをたどる）"""
    if pg.execute("SELECT to_regclass(%s)", (".".join(STOP_TABLE),)).fetchone()[0] is None:
        return {}
    tables = csvio.base_tables(pg, SCHEMA)
    pks = {t: csvio.primary_key(pg, SCHEMA, t) for t in tables}
    stopped: dict[str, set[tuple]] = {}

    def add(t, keys):
        s = stopped.setdefault(t, set())
        new = set(keys) - s
        s |= new
        return new

    stops = pg.execute(f"SELECT target_table, target_id, person_id FROM {'.'.join(STOP_TABLE)}").fetchall()
    for tt, tid, pid in stops:
        if tt is not None and tt not in tables:
            raise SystemExit(f"止める表の target_table が pub の表でない: {tt}")
        if tid is not None:
            if tt is None or pks[tt] != ["id"]:
                raise SystemExit(f"止める行の指し方が分からない: {tt} {tid}")
            add(tt, pg.execute(f"SELECT id FROM {SCHEMA}.{q_ident(tt)} WHERE id = %s", (tid,)).fetchall())
        elif pid is not None:
            for t in ([tt] if tt else tables):
                if t == "person" or "person_id" not in csvio.table_columns(pg, SCHEMA, t):
                    continue
                pk = ", ".join(map(q_ident, pks[t]))
                add(t, pg.execute(f"SELECT {pk} FROM {SCHEMA}.{q_ident(t)} WHERE person_id = %s", (pid,)).fetchall())
        else:
            raise SystemExit("止める表の行に target_id も person_id も無い")
    # 子の行をたどる（親が止まったら子も止める）
    edges = fk_edges(pg)
    changed = True
    while changed:
        changed = False
        for child, ccols, parent, pcols in edges:
            if not stopped.get(parent):
                continue
            ppk = pks[parent]
            idx = [ppk.index(c) for c in pcols] if set(pcols) <= set(ppk) else None
            if idx is None:
                continue
            parent_vals = {tuple(k[i] for i in idx) for k in stopped[parent]}
            cpk = ", ".join(map(q_ident, pks[child]))
            rows = pg.execute(f"SELECT {cpk}, {', '.join(map(q_ident, ccols))} FROM {SCHEMA}.{q_ident(child)}").fetchall()
            n = len(pks[child])
            hit = {r[:n] for r in rows if tuple(r[n:]) in parent_vals}
            if add(child, hit):
                changed = True
    return {t: s for t, s in stopped.items() if s}


# ---------------------------------------------------------------------------
# 表の形（作業用 DB の目録から作る）
# ---------------------------------------------------------------------------
def public_columns(pg, t: str) -> list[str]:
    """公開の SQLite に入れる列（作業用 DB の列から PUBLIC_OMIT_COLUMNS を除く。名前と順は作業用 DB のまま）"""
    omit = PUBLIC_OMIT_COLUMNS.get(t, ())
    return [c for c in csvio.table_columns(pg, SCHEMA, t) if c not in omit]


def table_ddl(pg, t: str) -> str:
    cols = pg.execute("""
        SELECT a.attname, a.attnotnull,
               format_type(CASE WHEN ty.typtype = 'd' THEN ty.typbasetype ELSE a.atttypid END, NULL)
          FROM pg_attribute a JOIN pg_type ty ON ty.oid = a.atttypid
         WHERE a.attrelid = %s::regclass AND a.attnum > 0 AND NOT a.attisdropped
         ORDER BY a.attnum""", (f"{SCHEMA}.{t}",)).fetchall()
    lines = []
    for name, notnull, typ in cols:
        if name in PUBLIC_OMIT_COLUMNS.get(t, ()):
            continue
        if typ not in TYPE_MAP:
            raise SystemExit(f"{t}.{name}: SQLite の型が決まっていない {typ}")
        lines.append(f"  {q_ident(name)} {TYPE_MAP[typ]}{' NOT NULL' if notnull else ''}")
    cons = pg.execute("""
        SELECT co.contype,
               ARRAY(SELECT a.attname FROM unnest(co.conkey) WITH ORDINALITY k(n, o)
                       JOIN pg_attribute a ON a.attrelid = co.conrelid AND a.attnum = k.n ORDER BY k.o),
               fl.relname,
               ARRAY(SELECT a.attname FROM unnest(co.confkey) WITH ORDINALITY k(n, o)
                       JOIN pg_attribute a ON a.attrelid = co.confrelid AND a.attnum = k.n ORDER BY k.o)
          FROM pg_constraint co LEFT JOIN pg_class fl ON fl.oid = co.confrelid
         WHERE co.conrelid = %s::regclass AND co.contype IN ('p','u','f')
         ORDER BY co.contype DESC, co.conname""", (f"{SCHEMA}.{t}",)).fetchall()
    for kind, ccols, parent, pcols in cons:
        cc = ", ".join(map(q_ident, ccols))
        if kind == "p":
            lines.append(f"  PRIMARY KEY ({cc})")
        elif kind == "u":
            lines.append(f"  UNIQUE ({cc})")
        else:
            lines.append(f"  FOREIGN KEY ({cc}) REFERENCES {q_ident(parent)} ({', '.join(map(q_ident, pcols))})")
    return f"CREATE TABLE {q_ident(t)} (\n" + ",\n".join(lines) + "\n)"


def index_ddls(pg, t: str) -> list[str]:
    """制約から自動でできた索引以外（式・条件つきの一意を含む）を SQLite の書き方に直す"""
    rows = pg.execute("""
        SELECT pg_get_indexdef(ix.indexrelid)
          FROM pg_index ix
         WHERE ix.indrelid = %s::regclass
           AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid = ix.indexrelid)
         ORDER BY 1""", (f"{SCHEMA}.{t}",)).fetchall()
    out = []
    for (d,) in rows:
        s = d.replace(f" ON {SCHEMA}.", " ON ").replace(" USING btree", "").replace("''::text", "''").replace("::text", "")
        if "::" in s or f"{SCHEMA}." in s:
            raise SystemExit(f"索引を SQLite の書き方に直せない: {d}")
        out.append(s)
    return out


def comments(pg) -> list[tuple[str, str | None, str]]:
    rows = pg.execute("""
        SELECT c.relname, NULL, obj_description(c.oid, 'pg_class')
          FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
         WHERE n.nspname = %s AND c.relkind IN ('r','v') AND obj_description(c.oid, 'pg_class') IS NOT NULL
        UNION ALL
        SELECT c.relname, a.attname, col_description(c.oid, a.attnum)
          FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0
         WHERE n.nspname = %s AND c.relkind IN ('r','v') AND col_description(c.oid, a.attnum) IS NOT NULL
         ORDER BY 1, 2 NULLS FIRST""", (SCHEMA, SCHEMA)).fetchall()
    keep = set(csvio.base_tables(pg, SCHEMA)) | set(export.public_views(pg, SCHEMA))
    return [r for r in rows if r[0] in keep and r[1] not in PUBLIC_OMIT_COLUMNS.get(r[0], ())]


def git_head() -> str:
    try:
        h = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--short", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
        dirty = subprocess.run(["git", "-C", str(ROOT), "status", "--porcelain", "--", "data/v3", "db"],
                               capture_output=True, text=True, check=True).stdout.strip()
        return h + ("（data/v3・db に未コミットの変更あり）" if dirty else "")
    except (OSError, subprocess.CalledProcessError):
        return "不明"


# ---------------------------------------------------------------------------
# 書き出し
# ---------------------------------------------------------------------------
def build(pg, path: Path, version: str) -> dict:
    """SQLite を path に作る。返り値は表ごとの行数"""
    if path.exists():
        path.unlink()
    stops = stopped_rows(pg)
    tables = [t for s, t in csvio.load_order(pg, [SCHEMA])]
    lite = sqlite3.connect(path)
    try:
        lite.execute("PRAGMA journal_mode = OFF")
        lite.execute("PRAGMA synchronous = OFF")
        lite.execute("PRAGMA foreign_keys = OFF")     # 入れる順は親から。確かめは最後に foreign_key_check で
        lite.execute("PRAGMA page_size = 4096")
        counts = {}
        for t in tables:
            lite.execute(table_ddl(pg, t))
        for t in tables:
            cols = public_columns(pg, t)
            pk = csvio.primary_key(pg, SCHEMA, t)
            order = ", ".join(f'{q_ident(c)} COLLATE "C"' for c in pk)
            rows = pg.execute(f"SELECT {', '.join(map(q_ident, cols))} FROM {SCHEMA}.{q_ident(t)} ORDER BY {order}").fetchall()
            skip = stops.get(t, set())
            if skip:
                idx = [cols.index(c) for c in pk]
                rows = [r for r in rows if tuple(r[i] for i in idx) not in skip]
            lite.executemany(f"INSERT INTO {t} ({', '.join(cols)}) VALUES ({', '.join('?' * len(cols))})",
                             [tuple(to_sqlite(v) for v in r) for r in rows])
            counts[t] = len(rows)
        lite.execute(PLEDGE_TEXT_DDL)
        pt = pledge_text_rows(pg, stops)
        lite.executemany("INSERT INTO pledge_text VALUES (?, ?, ?, ?)", pt)
        counts["pledge_text"] = len(pt)
        for t in tables:
            for ddl in index_ddls(pg, t):
                lite.execute(ddl)
        lite.executescript(VIEWS_SQL.read_text(encoding="utf-8"))
        for fts, (src, col) in FTS.items():
            lite.execute(f"CREATE VIRTUAL TABLE {fts} USING fts5({col}, content='{src}', content_rowid='rowid', tokenize='trigram', detail=none)")
            lite.execute(f"INSERT INTO {fts}({fts}) VALUES ('rebuild')")
            lite.execute(f"INSERT INTO {fts}({fts}) VALUES ('optimize')")
        lite.execute("CREATE TABLE _meta_comment (table_name TEXT NOT NULL, column_name TEXT, comment TEXT NOT NULL)")
        lite.executemany("INSERT INTO _meta_comment VALUES (?, ?, ?)", comments(pg) + [("pledge_text", None, PLEDGE_TEXT_COMMENT)])
        lite.execute("CREATE TABLE _meta_build (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
        meta = {
            "data_version": version,
            "built_at": csvio.fmt(datetime.now(csvio.JST).replace(microsecond=0)),
            "source_commit": git_head(),
            "stopped_rows": str(sum(len(s) for s in stops.values())),
            "sqlite_version": sqlite3.sqlite_version,
        }
        lite.executemany("INSERT INTO _meta_build VALUES (?, ?)", sorted(meta.items()))
        lite.commit()
        lite.execute("ANALYZE")
        lite.commit()
        # 全文検索の索引を作った時の空きを詰める。VACUUM は主キーが整数でない表の rowid を変えうると説明書にあるので、
        # 全文検索（rowid でもとの表を指す）と食い違っていないかを checks_sqlite.py が integrity-check で確かめる
        lite.execute("VACUUM")
        lite.execute("PRAGMA journal_mode = DELETE")
    finally:
        lite.close()
    return counts


def main():
    ap = argparse.ArgumentParser(description="作業用 DB から公開用 SQLite を書き出して確かめる（design/07 §3-2）")
    ap.add_argument("--version", default=None, help="版の名前（例 r20261210。既定は今日の日付）")
    ap.add_argument("--out", default=None, help="書き出す場所（既定 build/public_<版>.sqlite）")
    ap.add_argument("--dsn", default=export.DSN)
    a = ap.parse_args()
    version = a.version or "r" + datetime.now(csvio.JST).strftime("%Y%m%d")
    if not re.fullmatch(r"r[0-9]{8}[a-z0-9]*", version):
        raise SystemExit(f"版の名前は r と日付（例 r20261210、同じ日の 2 回目は r20261210b）: {version}")
    out = Path(a.out) if a.out else BUILD_DIR / f"public_{version}.sqlite"
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.stem + ".tmp.sqlite")
    import checks_sqlite  # noqa: E402（循環を避けるためここで）
    with psycopg.connect(a.dsn) as pg:
        counts = build(pg, tmp, version)
        print(f"書き出した: {len(counts)} 表、{sum(counts.values()):,} 行 → {tmp.name}")
        good = checks_sqlite.run_checks(pg, tmp)
    if not good:
        ng = out.with_name(out.stem + ".ng.sqlite")
        os.replace(tmp, ng)
        print(f"NG があるので、本当の名前にしない: {ng}")
        sys.exit(1)
    os.replace(tmp, out)
    print(f"できた: {out}（{out.stat().st_size / 1024 / 1024:.1f} MB）")


if __name__ == "__main__":
    main()
