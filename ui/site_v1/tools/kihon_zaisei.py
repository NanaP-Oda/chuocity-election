# -*- coding: utf-8 -*-
"""中央区の基本情報 › 財政（kihon/zaisei.html）だけのデータを書き出す → dist/data/kihon/zaisei.json

  build.py から build(db) を呼ぶ（分野ごとに JSON を分ける。kihon.json に全分野の値を入れない）。
  単独で試す時（プロジェクトのフォルダで。先に PostgreSQL を起こしておく）：
    python -X utf8 ui/site_v1/tools/kihon_zaisei.py [出力先の JSON]

読むもの : pub.v_stat_value（分野「財政」の全部と、1人当たりの分母に使う分野「人口」の住民基本台帳の人口）と pub.source。
           priv は読まない（person_json.DB が止める）
渡す形   : 値は形を変えずに渡す。表とグラフの組み立て・割合・1人当たり・単位のそろえは部品（ZaiseiPage.js）がする
           （計算した値と示し、式と材料をバルーンに書くため）
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import person_json as pj  # noqa: E402

FIELD = "財政"
# 1人当たりの分母：分野「人口」の住民基本台帳（23区＋区部がそろうのは 2022〜2026 年の各 1月1日。中央区はもっと前から）
POP_STAT = "住民基本台帳による東京都の世帯と人口"


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(v, unit):
    """小数のある値（割合・指数）は小数のまま、ほかは整数（build_kihon と同じ決まり）"""
    return int(v) if v == int(v) and unit != "%" else float(v)


def fiscal_year(r):
    """年度（西暦の年度の始まりの年）。期間の値は period_start の年、年度末現在の値は as_of の年 − 1（3月31日）"""
    if r["period_start"] is not None:
        d = r["period_start"]
        return d.year if d.month >= 4 else d.year - 1
    d = r["as_of"]
    return d.year if d.month >= 4 else d.year - 1


def build(db):
    rows = db.q("select * from pub.v_stat_value where field = %s order by id", (FIELD,))
    values = [{
        "stat": r["stat_name"], "m": r["measure"], "area": r["area"], "level": r["area_level"],
        "code": r["area_code"], "cat": r["category"], "fy": fiscal_year(r), "as_of": iso(r["as_of"]),
        "time": r["time_text"], "v": num(r["value"], r["unit"]), "unit": r["unit"], "s": r["source_id"], "note": r["note"],
    } for r in rows]
    pop_rows = db.q(
        "select * from pub.v_stat_value where field = '人口' and stat_name = %s and measure = '人口'"
        " and population_scope = '総数' and age_group = '全年齢' and area_level in ('区', '区部') and as_of >= '2020-01-01'"
        " order by as_of, area_code", (POP_STAT,))
    pop = [{"area": r["area"], "code": r["area_code"], "as_of": iso(r["as_of"]), "time": r["time_text"],
            "v": num(r["value"], r["unit"]), "s": r["source_id"]} for r in pop_rows]
    ids = sorted({v["s"] for v in values} | {p["s"] for p in pop})
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (ids,))
    # 出典の中のどの表・グラフの値か（統計の表の名前から、出典の題を除いた残り。例「グラフ-17 実質収支比率の推移（特別区平均）」）。
    # 出典のバルーンで、出典の行に添える
    title = {s["id"]: re.sub(r"（(?:CSV|Excel|PDF|HTML)）$", "", s["title"]) for s in srcs}
    for v, r in zip(values, rows):
        t, base = r["stat_table"] or "", title.get(r["source_id"], "")
        if t.startswith(base) and t[len(base):].strip():
            v["tp"] = t[len(base):].strip()
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    return {"schema": "kihon_zaisei/v1", "values": values, "pop": pop, "sources": sources}


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "dist" / "data" / "kihon" / "zaisei.json"
    d = build(pj.DB(pj.DSN))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{out}: 値 {len(d['values']):,}・人口 {len(d['pop'])}・出典 {len(d['sources'])}・{out.stat().st_size / 1e6:.2f}MB")


if __name__ == "__main__":
    main()
