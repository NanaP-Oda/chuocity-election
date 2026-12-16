# -*- coding: utf-8 -*-
"""中央区の基本情報 › 交通（kihon/kotsu.html）のデータを書き出す。

  build.py から  kihon_kotsu.build(db) を呼び、dist/data/kihon/kotsu.json に置く（ページは src/components/KotsuPage.js）
  単独で試す時（プロジェクトのフォルダで）：
    python -X utf8 ui/site_v1/tools/kihon_kotsu.py [出力先]
    （出力先の既定は ui/site_v1/dist/data/kihon/kotsu.json）

読むもの
  - DB の pub.stat_value（field='交通'）と、人口あたりの分母（field='人口' の住民基本台帳 第2表。23区と区部の各年1月1日の総数）
  - pub.facility（field='交通'）・pub.stat_event（field='交通'）・その出典の pub.source
  - 区の境界（位置図の輪郭だけ）：research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip（国土数値情報 行政区域。手元の保存物）
    と、その出典の行（data/staging/KH3/parts/kotsu_rail/source.csv。pub.source には入っていない）。どちらも無ければ輪郭なしで出す
値は形を変えずに渡す（割合・合計・順位は部品が計算し、「計算した値」と示す）。priv は読まない。
"""
import csv
import json
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]   # プロジェクトのフォルダ
N03_ZIP = ROOT / "research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip"
N03_URL = "https://nlftp.mlit.go.jp/ksj/gml/data/N03/N03-2026/N03-20260101_13_GML.zip"
N03_SRC_CSV = ROOT / "data/staging/KH3/parts/kotsu_rail/source.csv"
N03_ID = "KSJ-N03-2026"   # pub.source に無い出典の、この JSON の中だけの鍵
FIELD = "交通"
JUUKI = "住民基本台帳による東京都の世帯と人口"


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(r):
    v = r["value"]
    return int(v) if v == int(v) and r["unit"] != "%" else float(v)


def _value(r):
    start = r["as_of"] or r["period_start"]
    return {"stat": r["stat_name"], "tbl": r["stat_table"], "m": r["measure"], "area": r["area"], "lvl": r["area_level"],
            "code": r["area_code"], "scope": r["population_scope"], "age": r["age_group"], "cat": r["category"],
            "field": r["field"], "as_of": iso(r["as_of"]), "ps": iso(r["period_start"]), "pe": iso(r["period_end"]),
            "year": start.year, "time": r["time_text"], "v": num(r), "unit": r["unit"], "s": r["source_id"], "note": r["note"]}


def _outline():
    """中央区の境界（国土数値情報 行政区域 2026-01-01）。[[lon, lat], …] の輪の並び。無ければ None"""
    if not N03_ZIP.exists():
        return None, None
    with zipfile.ZipFile(N03_ZIP) as z:
        g = json.loads(z.read("N03-20260101_13.geojson"))
    feats = [f for f in g["features"] if f["properties"].get("N03_007") == "13102"]
    if not feats:
        return None, None
    rings = []
    for f in feats:
        geo = f["geometry"]
        polys = geo["coordinates"] if geo["type"] == "MultiPolygon" else [geo["coordinates"]]
        for poly in polys:
            rings.append([[round(x, 5), round(y, 5)] for x, y in poly[0]])   # 外側の輪だけ（区の中の穴は無い）
    src = None
    if N03_SRC_CSV.exists():
        with N03_SRC_CSV.open(encoding="utf-8-sig", newline="") as f:
            for r in csv.DictReader(f):
                if r.get("url") == N03_URL:
                    src = {"url": r["url"], "title": r["title"], "publisher": r["publisher"],
                           "short": r.get("publisher_short") or r["publisher"], "kind": r.get("primary_kind"),
                           "retrieved_on": r.get("retrieved_on"), "archive_url": r.get("archive_url") or None}
                    break
    if src is None:
        return None, None   # 出典を示せない輪郭は出さない
    return rings, src


def build(db):
    rows = db.q("select * from pub.stat_value where field=%s order by id", (FIELD,))
    # 人口あたりの分母：住民基本台帳の各年1月1日の総数（23区と区部がそろう 2022〜2026 年）
    den = db.q("""select * from pub.stat_value where field='人口' and stat_name=%s and measure='人口'
                  and population_scope='総数' and age_group='全年齢' and area_level in ('区','区部')
                  and as_of >= '2022-01-01' order by id""", (JUUKI,))
    values = [_value(r) for r in rows + den]

    fac = db.q("select * from pub.facility where field=%s order by id", (FIELD,))
    # 緯度・経度を別の資料から取った施設（区立駐輪場：区のオープンデータの公営駐輪場一覧）は、その資料の出典の ID も持たせる（位置図の出典）
    cs_ids = {r["url"]: r["id"] for r in db.q("select id, url from pub.source where url = any(%s)",
                                                 (sorted({r["coord_source"] for r in fac if r["coord_source"]}),))}
    facilities = [{"id": r["id"], "key": r["facility_key"], "kind": r["kind"], "name": r["name"], "address": r["address"],
                   "chiiki": r["chiiki"], "lat": float(r["lat"]) if r["lat"] is not None else None,
                   "lon": float(r["lon"]) if r["lon"] is not None else None, "as_of": iso(r["as_of"]),
                   "year": (r["as_of"].year if r["as_of"] else None), "time": r["time_text"],
                   "detail": json.loads(r["detail"]) if r["detail"] else {}, "note": r["note"], "s": r["source_id"],
                   **({"cs": cs_ids[r["coord_source"]]} if r["coord_source"] in cs_ids and cs_ids[r["coord_source"]] != r["source_id"] else {})}
                  for r in fac]
    ev = db.q("select * from pub.stat_event where field=%s order by date_earliest, id", (FIELD,))
    events = [{"id": r["id"], "project": r["project"], "d0": iso(r["date_earliest"]), "d1": iso(r["date_latest"]),
               "date": r["date_text"], "event": r["event"], "s": r["source_id"], "note": r["note"],
               "year": r["date_earliest"].year if r["date_earliest"] else None} for r in ev]

    ids = sorted({x["s"] for x in values + facilities + events if x["s"]} | {f["cs"] for f in facilities if f.get("cs")})
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (ids,))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    rings, n03 = _outline()
    outline = None
    if rings:
        # 区の境界の出典が pub.source にあれば、その行を使う（12/15 つなぎ役。統合で登録した）。無ければ材料の行を JSON の中だけの鍵で
        hit = db.q("select * from pub.source where url = %s order by id limit 1", (N03_URL,))
        if hit:
            s = hit[0]
            sid = s["id"]
            sources[sid] = {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                            "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                            "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]}
        else:
            sid = N03_ID
            sources[sid] = n03
        outline = {"rings": rings, "s": sid}
    return {"field": FIELD, "values": values, "facilities": facilities, "events": events,
            "outline": outline, "sources": sources}


if __name__ == "__main__":
    sys.path.insert(0, str(HERE))
    import person_json as pj  # noqa: E402
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "dist" / "data" / "kihon" / "kotsu.json"
    d = build(pj.DB(pj.DSN))
    text = json.dumps(d, ensure_ascii=False, separators=(",", ":"))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(text, encoding="utf-8")
    print(f"交通：値 {len(d['values'])}・施設 {len(d['facilities'])}・年表 {len(d['events'])}・出典 {len(d['sources'])}"
          f"・輪郭 {'あり' if d['outline'] else 'なし'}・{len(text.encode()) / 1e3:.0f}KB")
