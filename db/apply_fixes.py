"""正本（data/v3）の行を、決めた直しの一覧（CSV）どおりに直す。2026-12-09（統合）

使い方
  python db/apply_fixes.py data/staging/fixes_20261209.csv            直す
  python db/apply_fixes.py --dry-run data/staging/fixes_20261209.csv  直さずに、何が変わるかだけ出す

一覧の CSV の列
  no          通し番号
  collector   どの収集の提案か（A・B・C、統合作業は M）
  ref         提案の場所（例「A fixes §1」「C fixes #10」）
  table       表（pub は省略可。priv.source_local のように書く）
  row_id      行の ID。仮 ID（AF-A-0001 など）も書ける（id_map.csv で本番の ID に引く）。
              主キーが2列以上の表は「|」でつなぐ。「S000301..S000348」は範囲（両端を含む）
  column      列
  op          set＝new_value にする／append＝new_value を後ろに足す／replace＝old_value の文字を new_value に置き換える
              ／re_replace＝old_value の正規表現に合う所を new_value に置き換える（行ごとに違う文字。範囲と一緒に使う。12/9 A2 で足した）
              ／delete＝行を消す（id_redirect に行き先を残す）
              ／空＝当てない（却下・記録だけ）
  old_value   set の時の今の値。書けば確かめる（違えば止める。範囲の時は、違う行を飛ばす）。
              空＝確かめない、「(空)」＝今は NULL のはず
  new_value   新しい値（「(空)」＝NULL にする）。仮 ID は本番の ID に書き換える
  decision    適用／変更して適用／却下／記録のみ
  reason      なぜそうしたか（根拠・食い違いの決め方）

何度流しても同じ（もう new_value なら何もしない。append は、もう後ろに付いていれば何もしない）
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402
import merge_staging as ms  # noqa: E402

NULL = "(空)"
APPLY = {"適用", "変更して適用"}
COLS = ["no", "collector", "ref", "table", "row_id", "column", "op", "old_value", "new_value", "decision", "reason"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("fixes")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    ddl = ms.read_ddl()
    by_temp = {r["temp_id"]: r["final_id"] for r in ms.load_idmap()}
    temp_re = re.compile(r"\b[A-Z]+-(?:" + "|".join(sorted((p.name for p in ms.STAGING.iterdir() if p.is_dir()), key=len, reverse=True))
                         + r")-\d+\b")

    def resolve(v):
        if v is None:
            return None

        def sub(m):
            if m.group(0) not in by_temp:
                raise SystemExit(f"id_map.csv に無い仮 ID: {m.group(0)}")
            return by_temp[m.group(0)]
        return temp_re.sub(sub, v)

    h, rows = csvio.read_table(Path(a.fixes))
    if h != COLS:
        raise SystemExit(f"見出しが違う: {h}")
    fixes = [dict(zip(h, r)) for r in rows]

    cache = {}

    def table(name):
        s, t = name.split(".") if "." in name else ("pub", name)
        if (s, t) not in ddl:
            raise SystemExit(f"表が無い: {name}")
        if (s, t) not in cache:
            cache[(s, t)] = list(csvio.read_table(ms.MASTER / s / f"{t}.csv")) + [False]
        return s, t

    n_set = n_same = n_skip = 0
    for f in fixes:
        if f["decision"] not in APPLY or not f["op"]:
            continue
        s, t = table(f["table"])
        header, mrows, _ = cache[(s, t)]
        col = f["column"]
        if col not in header:
            raise SystemExit(f"no {f['no']}: {s}.{t} に列 {col} が無い")
        ci = header.index(col)
        pk_idx = [header.index(k) for k in ddl[(s, t)]["pk"]]
        rid = resolve(f["row_id"])
        if ".." in rid:
            lo, hi = rid.split("..")
            targets = [r for r in mrows if lo <= "|".join(r[i] for i in pk_idx) <= hi]
            is_range = True
        else:
            targets = [r for r in mrows if "|".join(r[i] for i in pk_idx) == rid]
            is_range = False
            if not targets and f["op"] == "delete":
                n_same += 1          # もう消してある
                continue
            if len(targets) != 1:
                raise SystemExit(f"no {f['no']}: {s}.{t} に {rid} が無い")
        new = resolve(f["new_value"])
        new = None if new == NULL else new
        old = f["old_value"]
        for r in targets:
            cur = r[ci]
            if f["op"] == "set":
                if cur == new:
                    n_same += 1
                    continue
                if old is not None and cur != (None if old == NULL else resolve(old)):
                    if is_range:
                        n_skip += 1
                        continue
                    raise SystemExit(f"no {f['no']}: {s}.{t} {rid}.{col} の今の値が一覧と違う\n  今  : {cur}\n  一覧: {old}")
                r[ci] = new
            elif f["op"] == "append":
                if cur is not None and cur.endswith(new):
                    n_same += 1
                    continue
                r[ci] = (cur or "") + new
            elif f["op"] == "replace":
                # 文の一部を置き換える（old_value の文字を new_value に）。もう無ければ何もしない
                if cur is None or old is None or old not in cur:
                    n_same += 1
                    continue
                r[ci] = cur.replace(old, new or "")
                if r[ci] == "":
                    r[ci] = None
            elif f["op"] == "re_replace":
                # 正規表現で置き換える（行ごとに違う文字。例：出典の note の中の手元の保存場所）。もう合わなければ何もしない
                if cur is None or old is None or not re.search(old, cur):
                    n_same += 1
                    continue
                r[ci] = re.sub(old, new or "", cur) or None
            elif f["op"] == "delete":
                # 行を消す（ID は欠番にし、id_redirect に行き先を残すこと。column は確かめに使う列、old_value はその値）
                if old is not None and cur != resolve(old):
                    raise SystemExit(f"no {f['no']}: 消す行 {rid} の {col} が一覧と違う（{cur}）")
                mrows.remove(r)
                cache[(s, t)][2] = True
                n_set += 1
                if a.dry_run:
                    print(f"  {s}.{t} {rid}: 消す")
                continue
            else:
                raise SystemExit(f"no {f['no']}: op が違う（{f['op']}）")
            cache[(s, t)][2] = True
            n_set += 1
            if a.dry_run:
                print(f"  {s}.{t} {r[pk_idx[0]]}.{col}: {cur!r} → {r[ci]!r}")

    dec = {}
    for f in fixes:
        dec[f["decision"]] = dec.get(f["decision"], 0) + 1
    print(f"== 直し（{a.fixes}）: 一覧 {len(fixes)} 行 " + "・".join(f"{k} {v}" for k, v in sorted(dec.items())))
    print(f"  変えた値 {n_set}、もうその値 {n_same}、範囲で当てはまらず飛ばした {n_skip}")
    if a.dry_run:
        return
    for (s, t), (header, mrows, changed) in cache.items():
        if changed:
            ms.write_rows(ms.MASTER / s / f"{t}.csv", header, mrows, ddl[(s, t)]["pk"])
            print(f"  書いた: {s}/{t}.csv")


if __name__ == "__main__":
    main()
