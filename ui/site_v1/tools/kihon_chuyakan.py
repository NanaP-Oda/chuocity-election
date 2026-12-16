# -*- coding: utf-8 -*-
"""中央区の基本情報 › 昼夜間人口・事業所（kihon/chuyakan.html）のデータ → dist/data/kihon/chuyakan.json

build.py から呼ぶ（build(db) が JSON にする dict を返す）。手元で試す時は単独でも動く：
  python -X utf8 ui/site_v1/tools/kihon_chuyakan.py [出力先のフォルダ]
  （出力先の既定は ui/site_v1/dist。その下の data/kihon/chuyakan.json に書く）

読むもの : pub.v_stat_value の分野「昼夜間人口」（国勢調査の従業地・通学地による集計・経済センサス・町丁別の昼間人口）と、
           令和2年の国勢調査の人口（23区・区部の総数。分野「暮らし」の値。昼夜間人口の分野には入れていない。統合 KH3 の決め）
           と、その出典（pub.source）
形を変えずに渡す。表とグラフの組み立て・割合や順位・地域ごとの合計の計算は部品（ChuyakanPage.js）がする（計算した値と示すため）
"""
import json
import sys
from pathlib import Path

FIELD = "昼夜間人口"
MATI_URL = "https://www.city.chuo.lg.jp/documents/984/mati202301.xlsx"

# 令和2年の常住人口（23区・区部）は分野「暮らし」の国勢調査の人口（SV002325〜SV002348。値は昼夜間人口の側と一致を確かめ済み）
SQL = """
select * from pub.v_stat_value
 where field = %s
    or (field = '暮らし' and stat_name = '国勢調査' and measure = '人口' and category = '総数'
        and as_of = date '2020-10-01' and area_level in ('区', '区部'))
 order by id
"""


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(r):
    v = r["value"]
    # 小数のある値（比率・密度）は小数のまま、ほかは整数
    return int(v) if v == int(v) and r["unit"] != "%" else float(v)


def build(db):
    """値は1行1つ。同じ文が何千回も並ぶ統計の表の名前（stat_table）と注（note）は tables・notes に1回だけ置き、
    値には番号（t・n）だけを持たせる（JSON を小さくするため。中身は同じ）。空の項目は書かない"""
    rows = db.q(SQL, (FIELD,))
    tables, notes = [], []

    def idx(lst, s):
        if s is None:
            return None
        if s not in lst:
            lst.append(s)
        return lst.index(s)

    values = []
    for r in rows:
        v = {
            "id": r["id"], "field": r["field"], "stat": r["stat_name"], "t": idx(tables, r["stat_table"]), "m": r["measure"],
            "area": r["area"], "level": r["area_level"], "code": r["area_code"],
            "chocho": r["chocho_code"], "chiiki": r["chocho_chiiki"],
            "scope": r["population_scope"], "age": r["age_group"], "cat": r["category"],
            "as_of": iso(r["as_of"]), "year": (r["as_of"] or r["period_start"]).year, "time": r["time_text"],
            "v": num(r), "unit": r["unit"], "s": r["source_id"], "n": idx(notes, r["note"]),
        }
        values.append({k: x for k, x in v.items() if x is not None})
    # 値の出典に加え、町丁と地域の対応に使う区の町丁別集計（地域別の値の計算の材料。値としては持たない）
    srcs = db.q("select * from pub.source where id = any(%s) or url = %s order by id",
                (sorted({r["source_id"] for r in rows}), MATI_URL))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    return {"schema": "kihon_chuyakan/v1", "field": FIELD, "values": values, "tables": tables, "notes": notes,
            "sources": sources}


def main():
    here = Path(__file__).resolve().parent
    sys.path.insert(0, str(here))
    import person_json as pj  # noqa: E402  pub と site だけを読む DB（priv は止める）

    dist = Path(sys.argv[1]) if len(sys.argv) > 1 else here.parent / "dist"
    data = build(pj.DB(pj.DSN))
    out = dist / "data" / "kihon" / "chuyakan.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{out}: 値 {len(data['values'])}・出典 {len(data['sources'])}")


if __name__ == "__main__":
    main()
