# -*- coding: utf-8 -*-
"""中央区の基本情報 › 安全・防災（kihon/bosai.html）のデータの書き出し。2026-12-15

  # プロジェクトのフォルダ（20261208_中央区議会DB）で。単独で動かす時（build.py からは build() を呼ぶ）
  python -X utf8 ui/site_v1/tools/kihon_bosai.py [出力先]
  # 出力先の既定は ui/site_v1/dist/data/kihon/bosai.json

読むもの
  - DB の pub.v_stat_value（field='安全・防災'）と pub.v_facility（field='安全・防災'）、その出典 pub.source、町丁と地域 pub.chocho
  - 人口あたりの分母：分野「人口」の住民基本台帳（stat_name='住民基本台帳による東京都の世帯と人口'、measure='人口'、
    population_scope='総数'、age_group='全年齢'、区・区部。2019年1月1日以降）
    （どれも読み取り専用。priv は読まない＝person_json.DB が止める）
  - 区の境界（位置図の下地）：手元に保存した 国土数値情報 行政区域データ（research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip）。
    外へは取りに行かない。DB の出典の表には無いので、出典の情報（URL・取得日）はここに書き、バルーンに出す（地価のページと同じ扱い）
書くもの
  - 1 つの JSON：{"values", "facilities", "chocho", "sources", "notes", "boundary"}。
    値の形は build.py の build_kihon と同じ鍵（stat・m・area・code・scope・age・cat・field・as_of・year・time・v・unit・s）に、
    地域の細かさ lvl・町丁コード cc・町丁の地域 chiiki・期間 ps / pe を足したもの（値の無い鍵は書かない）。注記 note は同じ文が多い（地域危険度の 980 行など）ので
    notes の一覧に 1 回だけ置き、値には番号 ni を持たせる。割合・順位・人口あたり・地域の合計などの計算は部品（BosaiPage.js）がして
    「計算した値」と示す
"""
import json
import re
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SITE = HERE.parent
ROOT = SITE.parents[1]
sys.path.insert(0, str(HERE))
import person_json as pj  # noqa: E402

FIELD = "安全・防災"
JUUKI = "住民基本台帳による東京都の世帯と人口"
N03_ZIP = ROOT / "research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip"
N03_SOURCE = {  # 位置図の下地（区の境界）の出典。data/staging/KH3/parts/kotsu_rail/source.csv の取得の記録（2026-12-15T17:15:09+09:00）と同じ
    "url": "https://nlftp.mlit.go.jp/ksj/gml/data/N03/N03-2026/N03-20260101_13_GML.zip",
    "title": "国土数値情報 行政区域データ（東京都・2026年1月1日）",
    "publisher": "国土交通省",
    "retrieved_on": "2026-12-15",
}
CHUO = "13102"


MIKATA_URL = "https://www.funenka.metro.tokyo.lg.jp/assets/pdf/area-hazard-level/mikata.pdf?2209="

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
        print(f"  ※ 区の境界の材料が無い（位置図は境界なしで作る）: {N03_ZIP}", flush=True)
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
    # 人口あたりの分母（分野「人口」の住民基本台帳。23区と区部がそろうのは 2022年1月1日から、中央区はその前も）
    rows += db.q("""select * from pub.v_stat_value where field='人口' and stat_name=%s and measure='人口'
                    and population_scope='総数' and age_group='全年齢' and area_level in ('区','区部') and as_of >= '2019-01-01'
                    order by id""", (JUUKI,))
    notes, note_ix = [], {}

    def ni(text):
        if not text:
            return None
        if text not in note_ix:
            note_ix[text] = len(notes)
            notes.append(text)
        return note_ix[text]

    values = []
    for r in rows:
        v = {"stat": r["stat_name"], "m": r["measure"], "area": r["area"], "lvl": r["area_level"],
             "code": r["area_code"], "cc": r["chocho_code"], "chiiki": r["chocho_chiiki"],
             "scope": r["population_scope"], "age": r["age_group"], "cat": r["category"], "field": r["field"],
             "as_of": iso(r["as_of"]), "ps": iso(r["period_start"]), "pe": iso(r["period_end"]),
             "year": (r["as_of"] or r["period_start"]).year, "time": r["time_text"],
             "v": num(r), "unit": r["unit"], "s": r["source_id"]}
        v = {k: x for k, x in v.items() if x is not None}   # 無い鍵は書かない（町丁コード・期間など。部品は undefined を null と同じに扱う）
        n = ni(r["note"])
        if n is not None:
            v["ni"] = n
        values.append(v)

    fac = db.q("select * from pub.v_facility where field=%s order by id", (FIELD,))
    facilities = [{"id": f["id"], "key": f["facility_key"], "kind": f["kind"], "name": f["name"], "address": f["address"],
                   "chiiki": f["chiiki"],
                   "lat": float(f["lat"]) if f["lat"] is not None else None,
                   "lon": float(f["lon"]) if f["lon"] is not None else None,
                   "as_of": iso(f["as_of"]), "time": f["time_text"],
                   "detail": json.loads(f["detail"]) if f["detail"] else {},
                   # 区政年鑑の掲載箇所（頁・表の番号）は MCP・公開データ向け。ページは出典のバルーンに年鑑を挙げるので、説明のバルーンには出さない
                   "note": re.sub(r"。?掲載箇所：[^。]*$", "", f["note"] or "") or None, "s": f["source_id"]} for f in fac]
    chocho = [{"cc": c["code"], "name": c["name"], "chiiki": c["chiiki"], "s": c["source_id"]}
              for c in db.q("select code, name, chiiki, source_id from pub.chocho order by code")]

    ids = sorted({v["s"] for v in values} | {f["s"] for f in facilities} | {c["s"] for c in chocho if c["s"]})
    # 値・施設・町丁の出典に加え、地域危険度の順位・ランク・係数の説明に使う「地域危険度一覧表の見方」
    srcs = db.q("select * from pub.source where id = any(%s) or url = %s order by id", (ids, MIKATA_URL))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    missing = set(ids) - set(sources)
    if missing:
        raise SystemExit(f"出典の無い値がある: {sorted(missing)}")
    return {"values": values, "facilities": facilities, "chocho": chocho, "sources": sources, "notes": notes,
            "boundary": _with_source(boundary(), db)}


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else SITE / "dist" / "data" / "kihon" / "bosai.json"
    data = build(pj.DB(pj.DSN))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"安全・防災：値 {len(data['values'])}・施設 {len(data['facilities'])}・出典 {len(data['sources'])}・注記 {len(data['notes'])}"
          f"・境界 {'あり' if data['boundary'] else 'なし'} → {out}")


if __name__ == "__main__":
    main()
