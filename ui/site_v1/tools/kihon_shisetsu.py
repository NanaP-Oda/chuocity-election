# -*- coding: utf-8 -*-
"""中央区の基本情報 › 施設（kihon/shisetsu.html）のデータを DB から作る。

  build.py から：  import kihon_shisetsu; dump(DIST / "data/kihon/shisetsu.json", kihon_shisetsu.build(db))
  単独で（試す時）：venv_db の python -X utf8 ui/site_v1/tools/kihon_shisetsu.py [--out <JSON のパス>]
                    （既定は ui/site_v1/dist/data/kihon/shisetsu.json。dist のほかの物には触らない）

読むもの
  - pub.v_stat_value の分野「施設」の値（出典の表の値だけ。割合・1人あたり・順位・合計は部品 ShisetsuPage.js が計算する）
  - 人口あたりの分母：分野「人口」の住民基本台帳（全年齢・総数。中央区は各年、23区・区部は 2022〜2026 年の各1月1日）と
    中央区の65歳以上の人口
  - pub.v_facility の分野「施設」の施設・場所（地図と一覧）
  - 地図の区の形：国土数値情報 行政区域データ（東京都・2026年1月1日）の中央区（research/_raw に保存した zip。外へは行かない）
出典
  値・施設の出典は pub.source。地図の区の形と学校の位置の出典（行政区域データ・区の教育機関一覧）は、今は pub.source に無いので、
  統合の材料（data/staging/KH3/parts/*/source.csv）の行から作る（id は "X1" の形）。pub.source に入ったら、そちらを使う。
書くもの
  JSON を1つ（kihon.json と同じ値の形 ＋ 表の名前 tbl・地域の細かさ lvl・期間の終わり pe）
"""
import argparse
import csv
import json
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SITE = HERE.parent
ROOT = SITE.parents[1]
sys.path.insert(0, str(HERE))
import person_json as pj  # noqa: E402

FIELD = "施設"
LIB_R6_URL = "https://www.library.metro.tokyo.lg.jp/lib_info_tokyo/uploads/R6_koutochou_ippan.pdf"
JUUKI = "住民基本台帳による東京都の世帯と人口"
N03_URL = "https://nlftp.mlit.go.jp/ksj/gml/data/N03/N03-2026/N03-20260101_13_GML.zip"
N03_ZIP = ROOT / "research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip"
N03_MEMBER = "N03-20260101_13.geojson"
CHUO = "13102"
STAGING_SOURCES = ROOT / "data/staging/KH3/parts"


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(v, unit):
    f = float(v)
    return int(f) if f == int(f) and unit != "%" else f


def value_row(r):
    start = r["as_of"] or r["period_start"]
    return {"stat": r["stat_name"], "tbl": r["stat_table"], "m": r["measure"], "area": r["area"], "code": r["area_code"],
            "lvl": r["area_level"], "scope": r["population_scope"], "age": r["age_group"], "cat": r["category"],
            "field": r["field"], "as_of": iso(r["as_of"]), "pe": iso(r["period_end"]), "year": start.year if start else None,
            "time": r["time_text"], "v": num(r["value"], r["unit"]), "unit": r["unit"], "s": r["source_id"], "note": r["note"]}


def staging_source(url):
    """統合の材料の出典の行（pub.source に無いもの）。最初に見つかった行を使う"""
    # 施設の分野の材料を先に（同じ URL の行が分野ごとにあり、題名が少し違う）
    for p in sorted(STAGING_SOURCES.glob("*/source.csv"), key=lambda p: (not p.parent.name.startswith("shisetsu"), p.parent.name)):
        with p.open(encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                if row["url"] == url:
                    return {"url": row["url"], "title": row["title"], "publisher": row["publisher"],
                            "short": row.get("publisher_short") or row["publisher"], "kind": row.get("primary_kind"),
                            "retrieved_on": row["retrieved_on"], "archive_url": row.get("archive_url") or None}
    return None


def ward_outline():
    """中央区の境界（経度・緯度の輪の並び）。小数6桁（約0.1m）に丸める"""
    with zipfile.ZipFile(N03_ZIP) as z:
        g = json.loads(z.read(N03_MEMBER))
    feats = [f for f in g["features"] if f["properties"].get("N03_007") == CHUO]
    if len(feats) != 1:
        raise SystemExit(f"行政区域データに中央区（{CHUO}）が {len(feats)} 件")
    geom = feats[0]["geometry"]
    polys = geom["coordinates"] if geom["type"] == "MultiPolygon" else [geom["coordinates"]]
    return [[[round(x, 6), round(y, 6)] for x, y in ring] for poly in polys for ring in poly]


def build(db):
    rows = db.q("select * from pub.v_stat_value where field = %s order by id", (FIELD,))
    # 人口あたりの分母（分野「人口」）：住民基本台帳の全年齢・総数（23区・区部・中央区）と中央区の65歳以上
    pop = db.q("""select * from pub.v_stat_value where field = '人口' and stat_name = %s and measure = '人口'
                    and population_scope = '総数' and category = '総数'
                    and (age_group = '全年齢' or (age_group = '65歳以上' and area_code = %s))
                  order by id""", (JUUKI, CHUO))
    values = [value_row(r) for r in rows + pop]

    fac = db.q("select * from pub.v_facility where field = %s order by id", (FIELD,))
    facilities = [{"id": f["id"], "key": f["facility_key"], "kind": f["kind"], "name": f["name"], "address": f["address"],
                   "chiiki": f["chiiki"], "lat": float(f["lat"]) if f["lat"] is not None else None,
                   "lon": float(f["lon"]) if f["lon"] is not None else None, "coord": f["coord_source"],
                   "as_of": iso(f["as_of"]), "time": f["time_text"],
                   "detail": json.loads(f["detail"]) if f["detail"] else {}, "s": f["source_id"]} for f in fac]

    ids = sorted({v["s"] for v in values} | {f["s"] for f in facilities})
    # 値・施設の出典に加え、区立図書館の資料費の年度の当て方の根拠（東京都公立図書館調査 令和6年度。年鑑の表の原典）
    srcs = db.q("select * from pub.source where id = any(%s) or url = %s order by id", (ids, LIB_R6_URL))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}

    # 地図の出典：区の形（行政区域データ）と、施設の位置の出典（座標を別の一覧から合わせた施設。URL で引く）
    extra = 0

    def source_for(url):
        nonlocal extra
        hit = db.q("select id from pub.source where url = %s order by id limit 1", (url,))
        if hit:
            sid = hit[0]["id"]
            if sid not in sources:
                s = db.q("select * from pub.source where id = %s", (sid,))[0]
                sources[sid] = {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                                "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                                "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]}
            return sid
        st = staging_source(url)
        if not st:
            raise SystemExit(f"出典が見つからない: {url}")
        extra += 1
        sid = f"X{extra}"
        sources[sid] = st
        print(f"  ※ 施設のページ：出典が pub.source に無いので統合の材料の行を使った（{sid}）: {st['title']}", flush=True)
        return sid

    coord_urls = sorted({f["coord"] for f in facilities if f["coord"] and f["coord"].startswith("http")})
    coord_src = {u: source_for(u) for u in coord_urls}
    for f in facilities:
        f["cs"] = coord_src.get(f["coord"], f["s"] if f["lat"] is not None else None)  # 位置の出典（無ければ施設の出典）
        del f["coord"]
    outline = {"rings": ward_outline(), "s": source_for(N03_URL)}
    return {"schema": "kihon_shisetsu/v1", "field": FIELD, "values": values, "facilities": facilities,
            "outline": outline, "sources": sources}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dsn", default=pj.DSN)
    ap.add_argument("--out", default=str(SITE / "dist/data/kihon/shisetsu.json"))
    a = ap.parse_args()
    d = build(pj.DB(a.dsn))
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"施設：値 {len(d['values'])}・施設 {len(d['facilities'])}・出典 {len(d['sources'])} → {out}（{out.stat().st_size / 1e6:.2f}MB）")


if __name__ == "__main__":
    main()
