"""CSV（正本）→ DB に読み込む。05 §7

使い方（プロジェクトのフォルダで。Python は tools の venv のもの）
  python db/load.py --reset        DB を作り直し、db/schema/*.sql を番号順に流してから、data/v3 を読み込む
  python db/load.py                表はそのまま、中身だけ入れ直す（全部消してから入れる）
  python db/load.py --views-only   ビュー（30_views.sql）だけ作り直す

読み込みの決まり
- data/v3/<スキーマ>/<表>.csv を、外部キーの順に読む。全部の表に CSV が要る（中身が空でも見出しは要る）
- 見出しの列の並びが DB と違えば止める
- 1つのトランザクションで入れる。どこかで止まったら、何も入らない
- 入れたあと、DB の決まりでは縛れないもの（fact_source などが指す行があるか）を確かめる
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import psycopg

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
SCHEMA_DIR = ROOT / "db" / "schema"
SCHEMAS = ["pub", "priv", "site"]
DB_NAME = "chuo_kugikai"
BASE_DSN = "host=localhost port=54329 user=postgres"


def run_sql_file(conn, path: Path):
    conn.execute(path.read_text(encoding="utf-8"))


def reset(dsn_admin: str, dsn: str):
    with psycopg.connect(dsn_admin, autocommit=True) as c:
        c.execute(f"DROP DATABASE IF EXISTS {DB_NAME}")
        c.execute(f"CREATE DATABASE {DB_NAME} TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER builtin BUILTIN_LOCALE 'C.UTF-8' LOCALE 'C'")
        c.execute(f"ALTER DATABASE {DB_NAME} SET search_path = pub")
        c.execute(f"ALTER DATABASE {DB_NAME} SET timezone = 'Asia/Tokyo'")
    with psycopg.connect(dsn, autocommit=True) as c:
        for f in sorted(SCHEMA_DIR.glob("*.sql")):
            run_sql_file(c, f)
            print(f"  流した: {f.name}")


def check_refs(conn) -> list[str]:
    """fact_source・open_item・correction が指す行があるか。列名がその表にあるか"""
    errs = []
    cols_cache = {}

    def cols(t):
        if t not in cols_cache:
            cols_cache[t] = csvio.table_columns(conn, "pub", t)
        return cols_cache[t]

    for tbl, idcol in (("fact_source", "id"), ("open_item", "id"), ("correction", "id")):
        rows = conn.execute(f"SELECT {idcol}, target_table, target_id, target_column FROM pub.{tbl} WHERE target_table IS NOT NULL").fetchall()
        for rid, tt, tid, tc in rows:
            if not cols(tt):
                errs.append(f"{tbl} {rid}: 表 {tt} が無い")
                continue
            if tid is not None:
                if "id" not in cols(tt):
                    errs.append(f"{tbl} {rid}: 表 {tt} に id 列が無い")
                elif not conn.execute(f"SELECT 1 FROM pub.{tt} WHERE id = %s", (tid,)).fetchone():
                    errs.append(f"{tbl} {rid}: {tt} に {tid} が無い")
            if tc is not None and tc not in cols(tt) and f"{tc}_earliest" not in cols(tt):
                errs.append(f"{tbl} {rid}: {tt} に列 {tc} が無い")
    return errs


def load(dsn: str, data_dir: Path):
    with psycopg.connect(dsn) as conn:
        order = csvio.load_order(conn, SCHEMAS)
        missing = [f"{s}/{t}.csv" for s, t in order if not (data_dir / s / f"{t}.csv").exists()]
        if missing:
            raise SystemExit(f"CSV が無い: {missing}")
        with conn.transaction():
            names = ", ".join(f"{s}.{t}" for s, t in order)
            conn.execute(f"TRUNCATE {names} CASCADE")
            total = 0
            for s, t in order:
                path = data_dir / s / f"{t}.csv"
                header, rows = csvio.read_table(path)
                cols = csvio.table_columns(conn, s, t)
                if header != cols:
                    raise SystemExit(f"{s}/{t}.csv: 見出しが DB と違う\n  CSV: {header}\n  DB : {cols}")
                if rows:
                    with conn.cursor().copy(f"COPY {s}.{t} ({', '.join(cols)}) FROM STDIN") as cp:
                        for r in rows:
                            cp.write_row(r)
                total += len(rows)
                print(f"  {s}.{t}: {len(rows)}")
            errs = check_refs(conn)
            if errs:
                for e in errs:
                    print("  検査:", e)
                raise SystemExit("参照の検査で止めた（何も入れていない）")
        print(f"読み込み完了: {len(order)} 表、{total} 行")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reset", action="store_true", help="DB を作り直してスキーマを流す")
    ap.add_argument("--views-only", action="store_true")
    ap.add_argument("--schema-only", action="store_true", help="--reset のあと読み込まない")
    ap.add_argument("--data", default=str(ROOT / "data" / "v3"))
    ap.add_argument("--dsn", default=f"{BASE_DSN} dbname={DB_NAME}")
    ap.add_argument("--dsn-admin", default=f"{BASE_DSN} dbname=postgres")
    a = ap.parse_args()
    if a.views_only:
        with psycopg.connect(a.dsn, autocommit=True) as c:
            run_sql_file(c, SCHEMA_DIR / "30_views.sql")
        print("ビューを作り直した")
        return
    if a.reset:
        reset(a.dsn_admin, a.dsn)
        if a.schema_only:
            return
    load(a.dsn, Path(a.data))


if __name__ == "__main__":
    main()
