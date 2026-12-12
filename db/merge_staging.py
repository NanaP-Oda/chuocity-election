"""収集作業の出力（data/staging/<記号>/）を、正本（data/v3）に足す。2026-12-09（統合）

使い方（プロジェクトのフォルダで。Python は tools の venv のもの）
  python db/merge_staging.py A B C            A・B・C をこの順に足す
  python db/merge_staging.py A2               あとから A2 だけ足す（A の仮 ID は id_map.csv から引く）
  python db/merge_staging.py --dry-run A2     書かずに、足す行の数と引けない仮 ID だけ出す
  python db/merge_staging.py --alias "B:media_collection:MC-B-0002=MC0003" B
                                              仮 ID を新しく振らずに、正本の既にある行に当てる（同じものが正本にある時）。
                                              当てた行は足さない（中身の直しは fixes の CSV で当てる）
  python db/merge_staging.py --skip "D:person_vote:PV-D-000029..PV-D-000057" D
                                              staging の行のうち、要らないと決めたもの（まだ本番の ID を振っていない行）を
                                              足さない。ID も振らないので欠番にならない。範囲は両端を含む（12/9 D で足した）。
                                              ほかの行がその仮 ID を指していれば「引けない仮 ID」で止まる

何をするか
- data/staging/<記号>/<スキーマ>/<表>.csv を読む（見出しは正本と同じであること。違えば止める）
  表でないファイル（例：C/site/person_photo_candidates.csv）は読まない（名前を出して飛ばす）
- 仮 ID（<表の記号>-<収集の記号>-<連番>。例 S-A-0001）に本番の ID を振る
  - 表ごとに、正本（data/v3）と id_map.csv の両方でいちばん大きい番号の続き。桁は正本の ID の桁（空の表は DDL の CHECK の桁）
  - 振る順は、収集の記号の順（引数の順）→ 表 → 仮 ID の番号の順
- どの列の中でも（note・question などの文の中も）、仮 ID を本番の ID に書き換える。
  ほかの収集の仮 ID（A2 の行の中の SP-A-000001 など）も id_map.csv から引く。引けない仮 ID があれば止める
- 正本に足す。もう正本にある行（本番の ID が同じ・主キーが同じ）は足さない → 何度流しても行は重ならない
  （正本を migrate_sample_v3.py で作り直した後に流すと、同じ本番の ID で足し直す）
- 対応を data/staging/id_map.csv（collector, table, temp_id, final_id）に書く。一度振った ID は変えない
- 書き方は csvio.py（05 §7）。行の順は主キーの順

ID の形は DDL（db/schema/10_pub_tables.sql・20_priv_site.sql）の `id ~ '^XX[0-9]{n,}$'` から読む。
選挙（E2023）・立候補（C2023-0001）のように形の違う ID の表は、仮 ID を受け付けない（止める）
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
STAGING = ROOT / "data" / "staging"
MASTER = ROOT / "data" / "v3"
IDMAP = STAGING / "id_map.csv"
SCHEMA_FILES = [ROOT / "db" / "schema" / "10_pub_tables.sql", ROOT / "db" / "schema" / "20_priv_site.sql"]
SCHEMAS = ["pub", "priv", "site"]
IDMAP_COLS = ["collector", "table", "temp_id", "final_id"]


# ---------------------------------------------------------------------------
# DDL から表の形を読む（ID の記号と桁、主キー）
# ---------------------------------------------------------------------------
def read_ddl() -> dict[tuple[str, str], dict]:
    tables = {}
    for f in SCHEMA_FILES:
        text = f.read_text(encoding="utf-8")
        for m in re.finditer(r"CREATE TABLE (\w+)\.(\w+) \((.*?)\n\);", text, re.S):
            schema, table, body = m.group(1), m.group(2), m.group(3)
            info = {"prefix": None, "width": None, "pk": None}
            idm = re.search(r"\bid\s+TEXT PRIMARY KEY CHECK \(id ~ '\^([A-Z]+)\[0-9\]\{(\d+),\}\$'\)", body)
            if idm:
                info.update(prefix=idm.group(1), width=int(idm.group(2)), pk=["id"])
            else:
                pkm = re.search(r"PRIMARY KEY \(([^)]*)\)", body)
                if pkm:
                    info["pk"] = [c.strip() for c in pkm.group(1).split(",")]
                else:
                    inline = re.search(r"^\s*(\w+)\s+TEXT\s+PRIMARY KEY", body, re.M)
                    if inline:
                        info["pk"] = [inline.group(1)]
            if info["pk"] is None:
                raise SystemExit(f"{schema}.{table}: 主キーが DDL から読めない")
            tables[(schema, table)] = info
    return tables


def read_rows(path: Path) -> tuple[list[str], list[list[str | None]]]:
    return csvio.read_table(path)


def write_rows(path: Path, header: list[str], rows: list[list[str | None]], pk: list[str]) -> int:
    return csvio.write_table(path, header, [dict(zip(header, r)) for r in rows], pk)


def load_idmap() -> list[dict]:
    if not IDMAP.exists():
        return []
    h, rows = read_rows(IDMAP)
    if h != IDMAP_COLS:
        raise SystemExit(f"id_map.csv の見出しが違う: {h}")
    return [dict(zip(h, r)) for r in rows]


def num_of(final_id: str, prefix: str) -> int | None:
    m = re.fullmatch(re.escape(prefix) + r"(\d+)", final_id or "")
    return int(m.group(1)) if m else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("collectors", nargs="+", help="足す収集の記号（例 A B C、A2）")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--alias", action="append", default=[],
                    help="収集:表:仮ID=正本のID。仮 ID を正本の既にある行に当てる（その行は足さない）")
    ap.add_argument("--skip", action="append", default=[],
                    help="収集:表:仮ID または 収集:表:仮ID..仮ID。staging の行を足さない（ID も振らない）")
    a = ap.parse_args()

    skips = []   # (collector, table, lo, hi)
    for spec in a.skip:
        m = re.fullmatch(r"([A-Za-z0-9]+):(\w+):([^.]+)(?:\.\.(.+))?", spec)
        if not m:
            raise SystemExit(f"--skip の書き方が違う: {spec}")
        skips.append((m.group(1), m.group(2), m.group(3), m.group(4) or m.group(3)))

    def skipped_row(c: str, t: str, rid: str | None) -> bool:
        return any(c == sc and t == st and rid is not None and len(rid) == len(lo) and lo <= rid <= hi
                   for sc, st, lo, hi in skips)

    ddl = read_ddl()
    prefix_table = {}
    for (s, t), info in ddl.items():
        if info["prefix"]:
            prefix_table[info["prefix"]] = (s, t)
    known_collectors = sorted((p.name for p in STAGING.iterdir() if p.is_dir()), key=len, reverse=True)
    for c in a.collectors:
        if not (STAGING / c).is_dir():
            raise SystemExit(f"data/staging/{c} が無い")
    temp_re = re.compile(r"\b(" + "|".join(sorted(prefix_table, key=len, reverse=True)) + r")-("
                         + "|".join(map(re.escape, known_collectors)) + r")-(\d+)\b")

    # 正本を読む
    master: dict[tuple[str, str], tuple[list[str], list[list[str | None]]]] = {}
    for (s, t) in ddl:
        p = MASTER / s / f"{t}.csv"
        if not p.exists():
            raise SystemExit(f"正本に {s}/{t}.csv が無い")
        master[(s, t)] = read_rows(p)

    idmap = load_idmap()
    by_temp = {r["temp_id"]: r for r in idmap}

    # --alias を id_map に入れる
    for spec in a.alias:
        m = re.fullmatch(r"([A-Za-z0-9]+):(\w+):([^=]+)=(.+)", spec)
        if not m:
            raise SystemExit(f"--alias の書き方が違う: {spec}")
        col, table, temp, final = m.groups()
        if temp in by_temp:
            if by_temp[temp]["final_id"] != final:
                raise SystemExit(f"{temp} はもう {by_temp[temp]['final_id']} に振ってある（{final} には変えない）")
            continue
        key = next(((s, t) for (s, t) in ddl if t == table), None)
        h, rows = master[key]
        if not any(r[0] == final for r in rows):
            raise SystemExit(f"--alias {spec}: 正本の {table} に {final} が無い")
        row = {"collector": col, "table": table, "temp_id": temp, "final_id": final}
        idmap.append(row)
        by_temp[temp] = row

    # staging を読む
    staged = []   # (collector, schema, table, header, rows)
    for c in a.collectors:
        for s in SCHEMAS:
            d = STAGING / c / s
            if not d.is_dir():
                continue
            for p in sorted(d.glob("*.csv")):
                t = p.stem
                if (s, t) not in ddl:
                    print(f"  飛ばした（表ではない）: staging/{c}/{s}/{p.name}")
                    continue
                h, rows = read_rows(p)
                if h != master[(s, t)][0]:
                    raise SystemExit(f"staging/{c}/{s}/{p.name}: 見出しが正本と違う\n  staging: {h}\n  正本   : {master[(s, t)][0]}")
                if skips:
                    kept = [r for r in rows if not skipped_row(c, t, r[0])]
                    if len(kept) != len(rows):
                        n_skip = len(rows) - len(kept)
                        already = [r[0] for r in rows if skipped_row(c, t, r[0]) and r[0] in by_temp]
                        if already:
                            raise SystemExit(f"--skip: もう本番の ID を振った行は飛ばせない（fixes の delete を使う）: {already[:5]}")
                        print(f"  足さない（--skip）: staging/{c}/{s}/{p.name} の {n_skip} 行")
                        rows = kept
                staged.append((c, s, t, h, rows))

    # 1. 本番の ID を振る（全部の収集を先に振ってから書き換える。同じ回の収集の間の参照も引けるように）
    next_num: dict[tuple[str, str], int] = {}
    width: dict[tuple[str, str], int] = {}
    for (s, t), info in ddl.items():
        if not info["prefix"]:
            continue
        h, rows = master[(s, t)]
        nums = [n for n in (num_of(r[0], info["prefix"]) for r in rows) if n is not None]
        nums += [n for n in (num_of(r["final_id"], info["prefix"]) for r in idmap if r["table"] == t) if n is not None]
        next_num[(s, t)] = max(nums, default=0) + 1
        lens = [len(r[0]) - len(info["prefix"]) for r in rows if num_of(r[0], info["prefix"]) is not None]
        width[(s, t)] = max(lens) if lens else info["width"]

    new_map = 0
    for c, s, t, h, rows in staged:
        info = ddl[(s, t)]
        if "id" not in h:
            continue
        if not info["prefix"]:
            raise SystemExit(f"staging/{c}/{s}/{t}.csv: この表（{t}）の ID は仮 ID で受け付けない")
        temps = []
        for r in rows:
            m = temp_re.fullmatch(r[0] or "")
            if not m or m.group(2) != c or m.group(1) != info["prefix"]:
                raise SystemExit(f"staging/{c}/{s}/{t}.csv: ID が仮 ID の形でない（{r[0]}）。"
                                 f"正本の行の直しは fixes.md に書く決まり")
            temps.append((int(m.group(3)), r[0]))
        for _, temp in sorted(temps):
            if temp in by_temp:
                if by_temp[temp]["table"] != t or by_temp[temp]["collector"] != c:
                    raise SystemExit(f"id_map.csv の {temp} の表・収集が違う")
                continue
            final = f"{info['prefix']}{next_num[(s, t)]:0{width[(s, t)]}d}"
            next_num[(s, t)] += 1
            row = {"collector": c, "table": t, "temp_id": temp, "final_id": final}
            idmap.append(row)
            by_temp[temp] = row
            new_map += 1

    # 2. 仮 ID を書き換えて、正本に足す
    missing = {}

    def rewrite(v: str | None, where: str) -> str | None:
        if v is None:
            return None

        def sub(m):
            r = by_temp.get(m.group(0))
            if r is None:
                missing.setdefault(m.group(0), where)
                return m.group(0)
            return r["final_id"]
        return temp_re.sub(sub, v)

    added: dict[tuple[str, str], int] = {}
    skipped: dict[tuple[str, str], int] = {}
    touched = set()
    for c, s, t, h, rows in staged:
        info = ddl[(s, t)]
        mh, mrows = master[(s, t)]
        pk_idx = [h.index(k) for k in info["pk"]]
        have = {tuple(r[i] for i in pk_idx) for r in mrows}
        for r in rows:
            nr = [rewrite(v, f"{c}/{s}/{t}.csv {r[0]}") for v in r]
            key = tuple(nr[i] for i in pk_idx)
            if key in have:
                skipped[(s, t)] = skipped.get((s, t), 0) + 1
                continue
            mrows.append(nr)
            have.add(key)
            added[(s, t)] = added.get((s, t), 0) + 1
            touched.add((s, t))

    if missing:
        for k, w in sorted(missing.items()):
            print(f"  引けない仮 ID: {k}（{w}）")
        raise SystemExit("引けない仮 ID がある（先にその収集を足す）。何も書いていない")

    print(f"== 統合: {' '.join(a.collectors)}{'（書かない）' if a.dry_run else ''}")
    for key in sorted(set(added) | set(skipped)):
        print(f"  {key[0]}.{key[1]}: 足した {added.get(key, 0)}、もうあった {skipped.get(key, 0)}")
    print(f"  新しく振った ID: {new_map}（id_map.csv は全部で {len(idmap)} 行）")
    if a.dry_run:
        return
    for (s, t) in sorted(touched):
        h, rows = master[(s, t)]
        write_rows(MASTER / s / f"{t}.csv", h, rows, ddl[(s, t)]["pk"])
    csvio.write_table(IDMAP, IDMAP_COLS, idmap, ["collector", "table", "temp_id"])
    print(f"  書いた: {len(touched)} 表、id_map.csv")


if __name__ == "__main__":
    main()
