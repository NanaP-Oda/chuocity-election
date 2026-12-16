# -*- coding: utf-8 -*-
"""中央区の基本情報 › 地価（kihon/chika.html）のデータの書き出し。2026-12-15

  # プロジェクトのフォルダ（20261208_中央区議会DB）で。単独で動かす時（build.py からは build() を呼ぶ）
  python -X utf8 ui/site_v1/tools/kihon_chika.py [出力先]
  # 出力先の既定は ui/site_v1/dist/data/kihon/chika.json

読むもの
  - DB の pub.stat_value（field='地価'）と pub.v_facility（field='地価'。標準地・基準地の位置と属性）、その出典 pub.source
    （読み取り専用。priv は読まない＝person_json.DB が止める）
  - 区の境界（地図の下地）：手元に保存した 国土数値情報 行政区域データ（research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip）。
    外へは取りに行かない。DB の出典の表には無いので、出典の情報（URL・取得日）はここに書き、バルーンに出す
書くもの
  - 1 つの JSON：{"values", "facilities", "sources", "boundary"}。値の形は build.py の build_kihon と同じ鍵（stat・m・area・code・
    cat・as_of・year・time・v・unit・s・note）に、地域の細かさ lvl を足したもの。割合・順位・半年の変動率などの計算は
    部品（ChikaPage.js）がして「計算した値」と示す
"""
import json
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SITE = HERE.parent
ROOT = SITE.parents[1]
sys.path.insert(0, str(HERE))
import person_json as pj  # noqa: E402

FIELD = "地価"
N03_ZIP = ROOT / "research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip"
N03_SOURCE = {  # 地図の下地（区の境界）の出典。research/_raw/KH3/_fetch_log.csv の取得の記録（2026-12-15T17:15:09+09:00）と同じ
    "url": "https://nlftp.mlit.go.jp/ksj/gml/data/N03/N03-2026/N03-20260101_13_GML.zip",
    "title": "国土数値情報 行政区域データ（東京都・2026年1月1日）",
    "publisher": "国土交通省",
    "retrieved_on": "2026-12-15",
}
CHUO = "13102"


R4_URL = "https://www.zaimu.metro.tokyo.lg.jp/documents/d/zaimu/01-01_r4gaiyou"

def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def n03_from_db(db):
    """区の境界の出典が pub.source にあれば、その行を使う（12/15 つなぎ役。統合で S010533 として登録した。無ければ上の控え）"""
    hit = db.q("select * from pub.source where url = %s order by id limit 1", (N03_SOURCE["url"],))
    if not hit:
        return N03_SOURCE
    s = hit[0]
    return {"url": s["url"], "title": s["title"], "publisher": s["publisher"], "retrieved_on": iso(s["retrieved_on"])}


def num(r):
    v = r["value"]
    return int(v) if v == int(v) and r["unit"] != "%" else float(v)


def boundary():
    """中央区の境界（行政区域データの N03_007=13102）。経度・緯度を小数 5 桁（約 1m）に丸め、外周と穴を [[lon, lat], …] の輪で返す"""
    if not N03_ZIP.exists():
        print(f"  ※ 区の境界の材料が無い（地図は境界なしで作る）: {N03_ZIP}", flush=True)
        return None
    with zipfile.ZipFile(N03_ZIP) as z:
        g = json.loads(z.read("N03-20260101_13.geojson"))
    rings = []
    for f in g["features"]:
        if f["properties"].get("N03_007") != CHUO:
            continue
        geom = f["geometry"]
        polys = geom["coordinates"] if geom["type"] == "MultiPolygon" else [geom["coordinates"]]
        for poly in polys:
            for ring in poly:
                pts = []
                for lon, lat in ring:
                    p = [round(lon, 5), round(lat, 5)]
                    if not pts or pts[-1] != p:
                        pts.append(p)
                rings.append(pts)
    return {"rings": rings, "source": N03_SOURCE}


def _with_source(b, db):
    if b:
        b["source"] = n03_from_db(db)
    return b


def build(db):
    rows = db.q("select * from pub.v_stat_value where field=%s order by id", (FIELD,))
    values = [{"stat": r["stat_name"], "table": r["stat_table"], "m": r["measure"], "area": r["area"], "code": r["area_code"],
               "lvl": r["area_level"], "cat": r["category"], "as_of": iso(r["as_of"]),
               "year": (r["as_of"] or r["period_start"]).year, "time": r["time_text"],
               "v": num(r), "unit": r["unit"], "s": r["source_id"], "note": r["note"]} for r in rows]
    fac = db.q("select * from pub.v_facility where field=%s order by id", (FIELD,))
    facilities = [{"id": f["id"], "kind": f["kind"], "name": f["name"], "address": f["address"], "chiiki": f["chiiki"],
                   "lat": float(f["lat"]) if f["lat"] is not None else None,
                   "lon": float(f["lon"]) if f["lon"] is not None else None,
                   "as_of": iso(f["as_of"]), "detail": json.loads(f["detail"]) if f["detail"] else {},
                   "note": f["note"], "s": f["source_id"]} for f in fac]
    ids = sorted({v["s"] for v in values} | {f["s"] for f in facilities})
    # 値・地点の出典に加え、地価調査の2022年の平均価格の確かめに使う「令和4年東京都基準地価格の概要」
    srcs = db.q("select * from pub.source where id = any(%s) or url = %s order by id", (ids, R4_URL))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    missing = set(ids) - set(sources)
    if missing:
        raise SystemExit(f"出典の無い値がある: {sorted(missing)}")
    return {"values": values, "facilities": facilities, "sources": sources, "boundary": _with_source(boundary(), db)}


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else SITE / "dist" / "data" / "kihon" / "chika.json"
    data = build(pj.DB(pj.DSN))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"地価：値 {len(data['values'])}・地点 {len(data['facilities'])}・出典 {len(data['sources'])} → {out}")


if __name__ == "__main__":
    main()
