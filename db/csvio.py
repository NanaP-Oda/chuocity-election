"""CSV と DB の往復の決まり（05 §7）。load.py・export.py・migrate_sample_v3.py が共通で使う。

決まり
- 1つの表 = 1つの CSV（<スキーマ>/<表>.csv）。1行目は列名。列の順は DB の表の列の順と同じ
- 文字コードは UTF-8（BOM つき。Excel で開いても文字化けしない）。改行は LF
- NULL（値が無い）は空欄。空の文字列は持たない（読み込みの時に空欄は NULL にする）
- 真偽は true / false。日付は YYYY-MM-DD。日時は 2026-12-08T17:59:00+09:00（日本時間）
- 数は書いたまま（1074 と 1699.439。小数の桁を足さない）
- 行の順は主キーの順（文字の順。DB の照合順序 C と同じ＝Unicode の番号の順）
"""
from __future__ import annotations

import csv
import io
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from pathlib import Path

JST = timezone(timedelta(hours=9))
ENCODING = "utf-8-sig"


def fmt(v) -> str:
    """Python の値を CSV の文字にする（export と migrate で同じ書き方にするため、ここだけで決める）"""
    if v is None:
        return ""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, datetime):
        if v.tzinfo is None:
            raise ValueError(f"日時に時差が無い: {v}")
        return v.astimezone(JST).isoformat(timespec="seconds")
    if isinstance(v, date):
        return v.isoformat()
    if isinstance(v, Decimal):
        return format(v, "f")
    if isinstance(v, (list, tuple)):
        raise ValueError("表の列に配列は持たない")
    s = str(v)
    if s == "":
        raise ValueError("空の文字列は持たない（NULL にする）")
    return s


def write_table(path: Path, columns: list[str], rows: list[dict], pk: list[str]) -> int:
    """rows を columns の順で書く。知らない列があれば止める（列名の書き間違いを見つける）"""
    for r in rows:
        extra = set(r) - set(columns)
        if extra:
            raise KeyError(f"{path.name}: 表に無い列 {sorted(extra)}")
    cooked = [[fmt(r.get(c)) for c in columns] for r in rows]
    idx = [columns.index(k) for k in pk]
    cooked.sort(key=lambda row: tuple(row[i] for i in idx))
    seen = set()
    for row in cooked:
        key = tuple(row[i] for i in idx)
        if key in seen:
            raise ValueError(f"{path.name}: 主キーが重なっている {key}")
        seen.add(key)
    path.parent.mkdir(parents=True, exist_ok=True)
    buf = io.StringIO(newline="")
    w = csv.writer(buf, lineterminator="\n", quoting=csv.QUOTE_MINIMAL)
    w.writerow(columns)
    w.writerows(cooked)
    path.write_text(buf.getvalue(), encoding=ENCODING, newline="")
    return len(cooked)


def read_table(path: Path) -> tuple[list[str], list[list[str | None]]]:
    """CSV を読む。空欄は None。"""
    with open(path, encoding=ENCODING, newline="") as f:
        rd = csv.reader(f)
        header = next(rd)
        rows = [[(x if x != "" else None) for x in row] for row in rd]
    for i, row in enumerate(rows, start=2):
        if len(row) != len(header):
            raise ValueError(f"{path.name} {i}行目: 列の数が {len(row)}（見出しは {len(header)}）")
    return header, rows


# DB の列と主キーを調べる（psycopg の接続を受け取る）
def table_columns(conn, schema: str, table: str) -> list[str]:
    q = """SELECT column_name FROM information_schema.columns
           WHERE table_schema = %s AND table_name = %s ORDER BY ordinal_position"""
    return [r[0] for r in conn.execute(q, (schema, table)).fetchall()]


def primary_key(conn, schema: str, table: str) -> list[str]:
    q = """SELECT a.attname
             FROM pg_index i
             JOIN pg_class c ON c.oid = i.indrelid
             JOIN pg_namespace n ON n.oid = c.relnamespace
             JOIN LATERAL unnest(i.indkey) WITH ORDINALITY k(attnum, ord) ON TRUE
             JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum = k.attnum
            WHERE i.indisprimary AND n.nspname = %s AND c.relname = %s
            ORDER BY k.ord"""
    return [r[0] for r in conn.execute(q, (schema, table)).fetchall()]


def base_tables(conn, schema: str) -> list[str]:
    q = """SELECT table_name FROM information_schema.tables
           WHERE table_schema = %s AND table_type = 'BASE TABLE' ORDER BY table_name"""
    return [r[0] for r in conn.execute(q, (schema,)).fetchall()]


def load_order(conn, schemas: list[str]) -> list[tuple[str, str]]:
    """外部キーの向きに合わせた読み込みの順（参照される表が先）"""
    tables = [(s, t) for s in schemas for t in base_tables(conn, s)]
    q = """SELECT cn.nspname, cl.relname, fn.nspname, fl.relname
             FROM pg_constraint co
             JOIN pg_class cl ON cl.oid = co.conrelid  JOIN pg_namespace cn ON cn.oid = cl.relnamespace
             JOIN pg_class fl ON fl.oid = co.confrelid JOIN pg_namespace fn ON fn.oid = fl.relnamespace
            WHERE co.contype = 'f'"""
    deps = {t: set() for t in tables}
    for cs, ct, fs, ft in conn.execute(q).fetchall():
        if (cs, ct) in deps and (fs, ft) != (cs, ct):
            deps[(cs, ct)].add((fs, ft))
    order, done = [], set()
    while len(order) < len(tables):
        ready = sorted(t for t in tables if t not in done and deps[t] <= done | {x for x in deps[t] if x not in deps})
        if not ready:
            raise RuntimeError(f"外部キーが輪になっている: {[t for t in tables if t not in done]}")
        for t in ready:
            order.append(t)
            done.add(t)
    return order
