# -*- coding: utf-8 -*-
"""中央区の基本情報 › 投票率（kihon/senkyo.html）だけのデータを DB から作る → dist/data/kihon/senkyo.json

  build.py から build(db) を呼ぶ（db は person_json.DB。pub だけを読む）。試す時は単独でも動く：
  python -X utf8 ui/site_v1/tools/kihon_senkyo.py <出力の JSON>

読むもの
  pub.v_stat_value  分野「投票率」の値（選挙ごとの当日有権者数・投票者数・投票率、選挙人名簿登録者数）。区分は総数だけ
                    （男・女は中央区の投票率だけ）。
                    年齢は「全年齢」と歳代の計（10歳代〜70歳以上）だけを渡す（細かい区切りと重ねて足さないため。KH3 computed CP-senkyo-003）
  pub.election      中央区議会議員選挙（終了したもの）の当日有権者数・投票者数・投票率だけ。候補者の得票は読まない
  pub.v_facility    分野「投票率」の投票所（当日）。投票区の番号と区域（detail）
  pub.source        上の出典

形は変えずに渡し、割合・差・順位・地域の計は部品（SenkyoPage.js）が計算して「計算した値」と示す。
"""
import json
import sys
from pathlib import Path

AGES = ["全年齢", "10歳代", "20歳代", "30歳代", "40歳代", "50歳代", "60歳代", "70歳以上"]

# 2023年4月23日の中央区長選挙は無投票（立候補者が1名のため投票を行っていない）。DB の値には無いので、
# 区選管「令和5年執行 選挙の記録」（S000026 の PDF。手元 research/_raw/elections/r05_senkyonokiroku.txt の 47 行目
# 「区長選においては、立候補者が１名であったため…投票は行わないこととなりました」）を出典にして、表に「無投票」と書く
KIROKU, KIROKU_T = "S000026", "S000026-T"
NENKAN_URL = "https://www.city.chuo.lg.jp/documents/69/r8-03.pdf"
MEIBO_K_URL = "https://www.city.chuo.lg.jp/a0053/kusei/senkyo/seido/meibotourokuzinin.html"
UNCONTESTED = [{"stat": "中央区長選挙", "as_of": "2023-04-23", "time": "令和5年4月23日執行", "s": "S000026"}]


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(v):
    if v is None:
        return None
    f = float(v)
    return int(f) if f == int(f) else f


def build(db):
    # 男女別は中央区の投票率だけを使う（ページの「男女別の投票率」）。ほかは総数だけ
    rows = db.q("""select * from pub.v_stat_value where field = '投票率' and age_group = any(%s)
                     and (category = '総数' or (area_level = '区' and area = '中央区' and measure = '投票率'))
                   order by as_of, stat_name, area_level, area, age_group, category, measure""", (AGES,))
    # 時点は as_of（執行日・基準日）だけを渡す（time_text は「令和8年2月8日執行」など同じ日の和暦。部品が西暦で書く）。
    # 単位は指標で決まる（投票率＝%、ほかは人）。出典の表の名前は sources の title にある
    values = [{"stat": r["stat_name"], "m": r["measure"], "area": r["area"], "lvl": r["area_level"],
               **({"code": r["area_code"]} if r["area_code"] else {}), "age": r["age_group"], "cat": r["category"],
               "as_of": iso(r["as_of"]), "v": num(r["value"]), "s": r["source_id"],
               # 投票区の行の note は「投票所：…」（投票区の名前の括弧と同じ）なので渡さない
               **({"note": r["note"]} if r["note"] and r["area_level"] != "投票区" else {})}
              for r in rows]

    kugi = [{"id": e["id"], "name": e["name"], "as_of": iso(e["vote_date"]),
             "electorate": num(e["electorate_total"]), "voters": num(e["voters_total"]), "turnout": num(e["turnout_pct"]),
             "s": e["source_id"]}
            for e in db.q("""select id, name, vote_date, electorate_total, voters_total, turnout_pct, source_id
                             from pub.election where status = '終了' and name like '中央区議会議員選挙%%' order by vote_date""")]

    # 中央区議会議員選挙の年代別・男女別（pub.election_age_turnout。区の年代別投票状況の表の「N歳代計」「70歳以上」「合計」の行）。
    # 年代別は10歳代の値のある選挙（2019年・2023年）だけ（ページの年代別の表は10歳代の値のある選挙）、男女別は全部。
    # 値の形は stat_value の行と同じにする（部品は区議選も同じ作りで表にする）
    band_age = {f"{d}0歳代計": f"{d}0歳代" for d in range(1, 7)} | {"70歳以上": "70歳以上", "合計": "全年齢"}
    ea = db.q("""select e.vote_date, a.* from pub.election_age_turnout a join pub.election e on e.id = a.election_id
                 where e.name like '中央区議会議員選挙%%' order by e.vote_date, a.band_order""")
    teen = {r["election_id"] for r in ea if r["age_band"] == "10歳代計"}
    for r in ea:
        age = band_age.get(r["age_band"])
        if age is None or (age != "全年齢" and r["election_id"] not in teen):
            continue
        base = {"stat": "中央区議会議員選挙", "area": "中央区", "lvl": "区", "code": "13102", "age": age,
                "as_of": iso(r["vote_date"]), "s": r["source_id"]}
        for m, col in (("当日有権者数", "electorate_total"), ("投票者数", "voters_total"), ("投票率", "turnout_pct")):
            if r[col] is not None:
                values.append({**base, "m": m, "cat": "総数", "v": num(r[col])})
        if age == "全年齢":
            for cat, col in (("男", "turnout_male_pct"), ("女", "turnout_female_pct")):
                if r[col] is not None:
                    values.append({**base, "m": "投票率", "cat": cat, "v": num(r[col])})

    places = []
    for f in db.q("select * from pub.v_facility where field = '投票率' and kind = '投票所（当日）' order by id"):
        d = json.loads(f["detail"] or "{}")
        places.append({"no": int(d["precinct_no"]), "name": f["name"], "precinct_area": d.get("precinct_area"),
                       "chiiki": f["chiiki"], "as_of": iso(f["as_of"]), "s": f["source_id"]})
    places.sort(key=lambda p: p["no"])

    ids = sorted({v["s"] for v in values} | {k["s"] for k in kugi} | {p["s"] for p in places} | {u["s"] for u in UNCONTESTED})
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]}
               for s in db.q("select * from pub.source where id = any(%s) order by id", (ids,))}
    # 区議選の行（2023年）の当日有権者数・投票者数・投票率は「選挙の記録」の「投票区別投票状況」の表の値。
    # 同じ PDF の候補者一覧（無投票の区長選挙の根拠）とは別の行として、表の名前を変えて出す（URL は同じ PDF）
    for k in kugi:
        if k["s"] == KIROKU and KIROKU in sources:
            sources[KIROKU_T] = {**sources[KIROKU], "title": "令和5年執行 選挙の記録（Ⅲ 3 投票（1）投票区別投票状況）"}
            k["s"] = KIROKU_T
    # 2015年の当日有権者数の食い違いの説明に挙げる中央区政年鑑（令和8年版）の第3編
    # と、地域別の投票率の地域の分け方の出典（投票区別選挙人名簿登録人員）
    for s_ in db.q("select * from pub.source where url = any(%s) order by id", ([NENKAN_URL, MEIBO_K_URL],)):
        sources[s_["id"]] = {"url": s_["url"], "title": s_["title"], "publisher": s_["publisher"],
                             "short": s_["publisher_short"] or s_["publisher"], "kind": s_["primary_kind"],
                             "retrieved_on": iso(s_["retrieved_on"]), "archive_url": s_["archive_url"]}
    missing = [i for i in ids if i not in sources]
    if missing:
        raise SystemExit(f"出典が pub.source に無い: {missing}")
    return {"schema": "kihon_senkyo/v1", "values": values, "kugi": kugi, "uncontested": UNCONTESTED,
            "places": places, "sources": sources}


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import person_json as pj  # noqa: E402
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "dist/data/kihon/senkyo.json"
    data = build(pj.DB(pj.DSN))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{out}: 値 {len(data['values'])}・区議選 {len(data['kugi'])}・投票所 {len(data['places'])}・出典 {len(data['sources'])}・"
          f"{out.stat().st_size / 1e3:.0f}KB")
