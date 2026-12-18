# -*- coding: utf-8 -*-
"""本番用の静的サイト（全ページと JSON）を、作業用 DB から作る。

  # プロジェクトのフォルダ（20261208_中央区議会DB）で。先に PostgreSQL を起こしておく
  python -X utf8 ui/site_v1/tools/build.py
  ... build.py --only P0001          # 議員のページを1人だけ（試すとき）

流れ
  1. DB（pub の表・ビューと site のビュー）から JSON を作る → dist/data/
       person/<id>.json        議員1人分（person_page/v1。ui/person_v0 と同じ形）
       remarks/<id>/<SP>.json  質問と答弁の原文（開いた時だけ読む）
       members.json            議員の一覧（トップ）
       bills.json              議案ごとの賛否（会派の賛否・現職議員ごとの賛否）
       search.json             ブラウザの中の検索に使う索引（議員名・会派・議案名）
       kihon.json              中央区の基本情報 › 人口・暮らし（pub.stat_value の分野「人口」「暮らし」の値と出典。割合・順位は部品が計算する）
       petitions.json          請願の一覧と、会議録で紹介議員として言及された議員（取消しは出さない。12/15）
       candidates.json         立候補予定者（政党の公式の発表だけ）と政党ごとの発表の状況（12/15）
       kihon/<分野>.json       中央区の基本情報のほかの分野（分野ごとの書き出しの道具 tools/kihon_<分野>.py。1分野1ページ）
                                 chuyakan 昼夜間人口・事業所／chika 地価／kotsu 交通／shisetsu 施設／bosai 安全・防災／
                                 zaisei 財政／senkyo 投票率。値は pub.v_stat_value、施設・場所は pub.v_facility、年表は pub.stat_event
       site.json               サイト全体（基準日・次の選挙・設定）
  2. 写真：site.v_person_photo に出る人だけ。手元に保存した同じ画像（収集の写真の候補の一覧で URL が一致するもの）を
     dist/photo/ に置く（外の画像は読まない）。手元に無い人は写真を出さず、本人のページへのリンクだけ
  3. node tools/render.mjs が、src/ の部品で全ページの HTML を作る（サーバー無しで読める。JS は開閉・バルーン・検索だけ）

読むもの : DB の pub と site のビュー（v_pledge_text・v_person_photo）。priv は読まない（person_json.DB が止める）
           写真の手元の場所：data/staging/{C,F}/site/person_photo_candidates.csv（読むだけ）
           区の境界（地価・交通・施設・安全・防災の位置図の下地）：research/_raw/KH3/kotsu_rail/mlit/N03-20260101_13_GML.zip
           （国土数値情報 行政区域データ。手元の保存物を読むだけ）
書くもの : ui/site_v1/dist/（毎回消して作り直す。git に入れない）
"""
import argparse
import csv
import json
import re
import shutil
import subprocess
import sys
from collections import defaultdict
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
SITE = HERE.parent                      # ui/site_v1
ROOT = SITE.parents[1]                  # プロジェクトのフォルダ
DIST = SITE / "dist"
sys.path.insert(0, str(HERE))
import person_json as pj  # noqa: E402
import kihon_bosai  # noqa: E402
import kihon_chika  # noqa: E402
import kihon_chuyakan  # noqa: E402
import kihon_kotsu  # noqa: E402
import kihon_senkyo  # noqa: E402
import kihon_shisetsu  # noqa: E402
import kihon_zaisei  # noqa: E402

# 中央区の基本情報の分野ごとの書き出し（dist/data/kihon/<鍵>.json）。並びは pub.stat_field の sort_order。
# 人口・暮らしは kihon.json（build_kihon）。ほかの分野のページは kihon.json を読まない
KIHON_PARTS = [("chuyakan", kihon_chuyakan), ("chika", kihon_chika), ("kotsu", kihon_kotsu), ("shisetsu", kihon_shisetsu),
               ("bosai", kihon_bosai), ("zaisei", kihon_zaisei), ("senkyo", kihon_senkyo)]

PHOTO_LISTS = [  # (候補の一覧, 手元のファイルの基準のフォルダ, 人の ID が列に無い時の ID)
    (ROOT / "data/staging/C/site/person_photo_candidates.csv", ROOT / "research/_raw/C_takahashi", "P0001"),
    (ROOT / "data/staging/F/site/person_photo_candidates.csv", ROOT / "research/_raw/F", None),
    (ROOT / "data/staging/G2/site/person_photo_candidates.csv", ROOT / "research/_raw/kugikai_meibo_photos", None),  # 区議会の議員名簿の写真（表示する写真）
    (ROOT / "data/staging/G/site/person_photo_candidates.csv", ROOT / "research/_raw/G_photo", None),  # 選挙公報（令和5年）の写真。法務の確認 12/10 の条件つき
]
PHOTO_MAX = (240, 300)  # 表示は 120×150（スマホ 84×105）。2倍の密度まで


def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def dump(path: Path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


# ------------------------------------------------------------------ 写真
def photo_index():
    """画像の URL → (人, 手元のファイル, 載っていたページ)"""
    idx = {}
    for csv_path, base, fixed_pid in PHOTO_LISTS:
        if not csv_path.exists():
            continue
        with csv_path.open(encoding="utf-8-sig", newline="") as f:
            for r in csv.DictReader(f):
                if not r.get("local_file") or not str(r.get("downloaded", "")).startswith("true"):
                    continue
                local = base / r["local_file"]
                if local.exists():
                    idx[r["image_url"]] = (r.get("person_id") or fixed_pid, local, r.get("page_url") or None)
    return idx


def resize_photo(src: Path, dst: Path):
    """縦横を PHOTO_MAX に収めて JPEG にする。Pillow が無ければ、PC の Python（Pillow 入り）に頼む。どちらも無ければそのまま写す"""
    code = (
        "import sys\nfrom PIL import Image\n"
        "im=Image.open(sys.argv[1]); im=im.convert('RGBA') if im.mode in ('P','LA') else im\n"
        "if im.mode=='RGBA':\n bg=Image.new('RGB',im.size,(248,249,250)); bg.paste(im,mask=im.split()[3]); im=bg\n"
        "im=im.convert('RGB'); im.thumbnail((int(sys.argv[3]),int(sys.argv[4])))\n"
        "im.save(sys.argv[2],'JPEG',quality=85,optimize=True)\n"
    )
    dst.parent.mkdir(parents=True, exist_ok=True)
    for exe in (sys.executable, "python"):
        try:
            subprocess.run([exe, "-c", code, str(src), str(dst), *map(str, PHOTO_MAX)], check=True,
                           capture_output=True, timeout=60)
            return dst
        except Exception:
            continue
    dst = dst.with_suffix(src.suffix.lower())
    shutil.copy(src, dst)
    return dst


def place_photo(person: dict, idx: dict, log: list):
    ph = person.get("photo")
    if not ph:
        return
    hit = idx.get(ph["url"])
    if hit and hit[0] == person["id"]:
        out = resize_photo(hit[1], DIST / "photo" / f"{person['id']}.jpg")
        person["photo"] = {"file": f"photo/{out.name}", "credit": ph["credit"], "page_url": hit[2]}
    else:
        # 手元に同じ画像が無い：画像は出さず、載っているページ（分からなければ画像の URL）へのリンクだけ
        log.append(f"{person['id']} 写真の手元のファイルが見つからない（リンクだけにした）: {ph['url']}")
        person["photo"] = {"file": None, "credit": ph["credit"], "page_url": ph["url"]}


# ------------------------------------------------------------------ 議案
def build_bills(db, members):
    cur = {m["id"]: m for m in members}
    rows = db.q("""select d.*, b.id b_id, b.number, b.kind bill_kind, b.submitter, b.title, b.summary, b.source_id b_source_id,
                          ss.name session_name, ss.start_date ss_start, m.name meeting_name, m.minutes_url
                   from pub.decision d join pub.bill b on b.id=d.bill_id
                   left join pub.session ss on ss.id=b.session_id left join pub.meeting m on m.id=d.meeting_id
                   order by coalesce(d.decided_earliest, d.decided_latest, ss.start_date), d.id""")
    fv = defaultdict(list)
    for r in db.q("""select fv.*, o.name org_name, o.short_name from pub.faction_vote fv join pub.org o on o.id=fv.org_id
                     order by fv.decision_id, fv.id"""):
        fv[r["decision_id"]].append(r)
    pv = defaultdict(list)
    for r in db.q("select * from pub.v_person_vote where person_id = any(%s) order by decision_id, basis_rank",
                  (list(cur),)):
        pv[r["decision_id"]].append(r)
    fs_dec = defaultdict(list)
    for f in db.q("select * from pub.fact_source where target_table='decision' order by id"):
        fs_dec[f["target_id"]].append(f["source_id"])
    used = set()

    def S(*ids):
        out = [i for i in dict.fromkeys(ids) if i]
        used.update(out)
        return out

    bills = []
    for d in rows:
        seen = set()
        persons = []
        for r in pv[d["id"]]:
            if r["person_id"] in seen:  # 1人1行（ビューで1行のはず。念のため basis_rank の小さい方）
                continue
            seen.add(r["person_id"])
            persons.append({"id": r["person_id"], "display_text": r["display_text"], "basis": r["basis"],
                            "derived_from": r["derived_from"], "source_ids": S(r["source_id"])})
        persons.sort(key=lambda p: (cur[p["id"]]["seat"] or 99, p["id"]))
        bills.append({
            "id": d["id"], "bill_id": d["b_id"], "number": d["number"], "kind": d["bill_kind"], "submitter": d["submitter"],
            "title": d["title"], "summary": d["summary"], "session": d["session_name"],
            "date": pj.when_text(d["decided_earliest"], d["decided_latest"], d["decided_text"]),
            "date_sort": iso(d["decided_earliest"] or d["decided_latest"] or d["ss_start"]),
            "date_estimated": bool(d["decided_estimated"]),
            "result": d["result"], "unanimous": d["is_unanimous"], "ballot": d["ballot"],
            "yes_count": d["yes_count"], "no_count": d["no_count"], "vote_text": d["vote_text"],
            "meeting": d["meeting_name"], "minutes_url": d["minutes_url"],
            "source_ids": S(d["source_id"], d["b_source_id"], *fs_dec[d["id"]]),
            # 会派は正式名（org.name）で出す。略称・出典の書き方（short_name・label_at_time）は絞り込みの文字にだけ使う
            "factions": [{"name": f["org_name"], "org": f["org_name"],
                          "choice": f["choice"], "note": f["note"], "source_ids": S(f["source_id"])} for f in fv[d["id"]]],
            "opposed_by": list(dict.fromkeys(f["org_name"] for f in fv[d["id"]] if f["choice"] == "反対")),
            "opposed_alias": list(dict.fromkeys(a for f in fv[d["id"]] if f["choice"] == "反対"
                                                for a in (f["short_name"], f["label_at_time"]) if a and a != f["org_name"])),
            "persons": persons,
        })
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (sorted(used),))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"],
                         "x_post": pj.is_x_source(s)} for s in srcs}
    lic = {(l["schema_name"], l["table_name"], l["column_name"]): l["license_note"] for l in db.q("select * from pub.column_license")}
    unpublished = db.q("select name, results_checked_on from pub.session where results_status <> '取得済み' order by start_date nulls last")
    return {
        "bills": bills, "sources": sources,
        "licenses": {"bill_summary": lic.get(("pub", "bill", "summary")), "decision_vote_text": lic.get(("pub", "decision", "vote_text"))},
        "unpublished_sessions": [{"name": u["name"], "checked_on": iso(u["results_checked_on"])} for u in unpublished],
    }


# ------------------------------------------------------------------ 算出方法（「このサイトについて」の節）
COVER_COLS = [("web", "公式サイト"), ("blog", "ブログ"), ("x", "X"), ("other", "その他")]


def build_methods(db, members):
    """議会の外の活動の数え方（今の版 RV0007〈暫定版 第5版。12/18 B13〉の本文。前は RV0006・RV0005・RV0004・RV0002）と、議員ごと・媒体ごとの出典を確認できた範囲（pub.media_collection）"""
    rv = db.q("select rv.id, rv.version, rv.body from pub.rubric_version rv where rv.id='RV0007'")
    rubric = None
    if rv:
        lines = [l for l in rv[0]["body"].splitlines() if l.strip()]
        m = re.search(r"（([^）]*)）\s*$", lines[0]) if lines else None
        rubric = {"label": m.group(1) if m else rv[0]["version"], "lines": lines}
    rows = db.q("""select ma.person_id, ma.platform, mc.from_date, mc.to_date, mc.completeness
                   from pub.media_collection mc join pub.media_account ma on ma.id=mc.media_account_id
                   order by ma.person_id, ma.platform, mc.from_date, mc.to_date""")
    by = defaultdict(lambda: defaultdict(list))
    for r in rows:
        col = r["platform"] if r["platform"] in ("web", "blog", "x") else "other"
        by[r["person_id"]][col].append(r)

    def spans(rs):
        """確認できた期間（未取得は除く）。続いている期間で、取れ方が同じものはつなぐ"""
        out = []
        for r in sorted((r for r in rs if r["completeness"] != "未取得"), key=lambda r: (r["from_date"], r["to_date"])):
            part = r["completeness"] != "取り切った"
            if out and out[-1]["part"] == part and (r["from_date"] - out[-1]["to"]).days <= 1:
                out[-1]["to"] = max(out[-1]["to"], r["to_date"])
            else:
                out.append({"from": r["from_date"], "to": r["to_date"], "part": part})
        return [{"from": iso(x["from"]), "to": iso(x["to"]), "partial": x["part"]} for x in out]

    coverage = [{"id": m["id"], "name": m["name"], "seat": m["seat"],
                 "cols": {k: spans(by[m["id"]][k]) for k, _ in COVER_COLS}} for m in members]
    sp = db.q("select min(m.held_on) a, max(m.held_on) b from pub.speech s join pub.meeting m on m.id=s.meeting_id")[0]
    return {"activity_rubric": rubric, "coverage_cols": COVER_COLS, "coverage": coverage,
            "minutes_from": iso(sp["a"]), "minutes_to": iso(sp["b"])}


# ------------------------------------------------------------------ 中央区の基本情報
def build_kihon(db):
    """pub.stat_value（公的な統計の値。出典の表に載っている値だけ）のうち分野「人口」「暮らし」と、その出典。
    形を変えずに渡し、表とグラフの組み立て・割合や順位の計算は部品（KihonPage.js・KurashiPage.js）がする（計算した値と示すため）。
    ほかの分野は分野ごとの JSON（KIHON_PARTS）に分ける（12/15 KH3 で値が約 4.4 万に増えたため）"""
    rows = db.q("select * from pub.stat_value where field in ('人口', '暮らし') order by id")
    values = [{"stat": r["stat_name"], "m": r["measure"], "area": r["area"], "code": r["area_code"], "scope": r["population_scope"],
               "age": r["age_group"], "cat": r["category"], "field": r["field"], "as_of": iso(r["as_of"]),
               "year": (r["as_of"] or r["period_start"]).year, "time": r["time_text"],
               # 小数のある値（割合・1世帯当たり人員）は小数のまま、ほかは整数
               "v": int(r["value"]) if r["value"] == int(r["value"]) and r["unit"] != "%" else float(r["value"]),
               "unit": r["unit"], "s": r["source_id"], "note": r["note"]}
              for r in rows]
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (sorted({r["source_id"] for r in rows}),))
    sources = {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                         "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                         "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"]} for s in srcs}
    return {"values": values, "sources": sources}


# ------------------------------------------------------------------ 出典のライセンスの表示（12/15 検証の直し RTV）
LICENSE_RE = re.compile(r"CC BY(?!-(?:SA|ND|NC))(?:[ -]?(\d\.\d))?")


def source_license(s) -> str | None:
    """再利用が「自由」で、説明・注に CC BY と書いてある出典のライセンスの表示（例 CC BY 4.0）。それ以外は None"""
    if s["reuse"] != "自由":
        return None
    m = LICENSE_RE.search(f"{s['description'] or ''} {s['note'] or ''}")
    return (f"CC BY {m.group(1)}" if m.group(1) else "CC BY") if m else None


def add_licenses(db, d):
    """基本情報の JSON の sources に license を足す（出典のバルーンに出す。CC BY の表示）"""
    ids = sorted(d["sources"])
    for s in db.q("select * from pub.source where id = any(%s)", (ids,)):
        lic = source_license(s)
        if lic:
            d["sources"][s["id"]]["license"] = lic
    return d


# ------------------------------------------------------------------ 出典の共通の形
def source_dict(db, used):
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (sorted(used),))
    return {s["id"]: {"url": s["url"], "title": s["title"], "publisher": s["publisher"],
                      "short": s["publisher_short"] or s["publisher"], "kind": s["primary_kind"],
                      "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"],
                      "published": iso(s["published_earliest"]), "published_text": s["published_text"], "note": s["note"],
                      "x_post": pj.is_x_source(s)} for s in srcs}


# ------------------------------------------------------------------ 請願（12/15）
def build_petitions(db, members):
    """請願の一覧（区議会の「請願の件名と審査結果」の全件）と、会議録で紹介議員として言及された議員（status 紹介議員だけ。
    紹介議員を取り消した記録は出さない）。議員の並びはよみの五十音。数え方は person_json.petitions_of・MCP と同じ"""
    cur = {m["id"] for m in members}
    used = set()

    def S(*ids):
        out = [i for i in dict.fromkeys(ids) if i]
        used.update(out)
        return out

    term_of = {code: (k, label) for k, label, codes, _, _ in pj.PETITION_TERMS for code in codes}
    dec = {r["bill_id"]: r["id"] for r in db.q("select bill_id, min(id) id from pub.decision group by bill_id")}
    intro = defaultdict(list)
    for r in db.q("""select i.*, pe.display_name, pe.display_kana from pub.petition_introducer i join pub.person pe on pe.id = i.person_id
                     where i.status = '紹介議員' order by i.petition_id, pe.display_kana, i.person_id"""):
        intro[r["petition_id"]].append({
            "person_id": r["person_id"], "name": r["display_name"], "kana": r["display_kana"], "current": r["person_id"] in cur,
            "evidence": {"kind": r["evidence_kind"], "meeting": r["meeting_name"], "held_on": iso(r["held_on"]),
                         "name_in_minutes": r["name_in_minutes"], "quote": r["quote"], "note": r["note"],
                         "source_ids": S(r["source_id"])},
        })
    pets = []
    for p in db.q("select * from pub.petition order by received_on desc, petition_no desc"):
        k, label = term_of[p["term_code"]]
        pets.append({
            "no": p["petition_no"], "key": p["petition_key"], "term": k, "term_label": label, "term_span": p["term_label"],
            "number": p["number"], "title": p["title"], "committee": p["committee"], "received_on": iso(p["received_on"]),
            "referred_on": iso(p["referred_on"]),
            "committee_result": p["committee_result"], "committee_decided_on": iso(p["committee_decided_on"]),
            "plenary_result": p["plenary_result"], "plenary_decided_on": iso(p["plenary_decided_on"]),
            "decision_id": dec.get(p["bill_id"]) if p["bill_id"] else None,
            "status": p["introducer_status"], "unconfirmed_reason": p["unconfirmed_reason"],
            "unconfirmed_source_ids": S(p["unconfirmed_source_id"]), "note": p["note"],
            "source_ids": S(p["source_id"]), "introducers": intro[p["id"]],
        })
    keys = {p["key"] for p in pets}
    ok = {p["key"] for p in pets if p["status"] == "確認できた"}
    return {"petitions": pets, "count": len(keys), "confirmed": len(ok), "unconfirmed": len(keys - ok),
            "terms": [{"key": k, "label": label} for k, label, _, _, _ in pj.PETITION_TERMS],
            "sources": source_dict(db, used)}


# ------------------------------------------------------------------ 立候補予定者（政党の発表。12/15）
def build_candidates(db, members):
    """次の選挙（2027年）の立候補予定者：政党が公式に発表した公認・推薦・支持だけ（pub.announced_*）。
    並びはよみの五十音（政党でまとめない）。政党ごとの発表の状況は正式名のよみの五十音（「その他」は最後）。
    写真・生年月日・経歴・報道は出さない。どの発表にも出てこない現職の一覧は作らない（運営者 12/15）"""
    cur = {m["id"] for m in members}
    used = set()

    def S(*ids):
        out = [i for i in dict.fromkeys(ids) if i]
        used.update(out)
        return out

    extra = defaultdict(list)
    for f in db.q("""select * from pub.fact_source where target_table in ('announced_endorsement', 'party_announcement')
                     order by role, source_id"""):
        extra[(f["target_table"], f["target_id"])].append(f["source_id"])
    ends = defaultdict(list)
    for e in db.q("""select e.*, o.name org_name from pub.announced_endorsement e join pub.org o on o.id = e.org_id
                     order by e.candidate_id, o.name, e.kind"""):
        ends[e["candidate_id"]].append({
            "party": e["org_name"], "org_id": e["org_id"], "kind": e["kind"], "announced_on": iso(e["announced_on"]),
            "as_of": iso(e["as_of"]), "retrieved_on": iso(e["retrieved_on"]), "note": e["note"],
            "source_ids": S(e["source_id"], *extra[("announced_endorsement", e["id"])]),
        })
    cands = [{
        "id": c["id"], "election": c["election_kind"], "name": c["announced_name"], "kana": c["announced_kana"],
        "person_id": c["person_id"], "member_page": c["person_id"] in cur, "incumbency": c["incumbency"],
        "term_count": c["term_count"], "age": c["age"], "age_basis": c["age_basis"], "occupation": c["occupation"],
        "note": c["note"], "endorsements": ends[c["id"]],
    } for c in db.q("select * from pub.announced_candidate where status = '予定' order by announced_kana, id")]
    count = defaultdict(lambda: {"区議選": 0, "区長選": 0})
    for c in cands:
        for e in c["endorsements"]:
            count[e["org_id"]][c["election"]] += 1
    parties = [{
        "name": p["party_name"], "org_id": p["org_id"], "publisher": p["publisher"],
        "kugi": {"status": p["kugi_status"], "count": count[p["org_id"]]["区議選"] if p["org_id"] else 0},
        "kucho": {"status": p["kucho_status"], "count": count[p["org_id"]]["区長選"] if p["org_id"] else 0},
        "latest": iso(p["latest_announcement_on"]), "searched": p["searched"], "note": p["note"],
        "source_ids": S(p["source_id"], *extra[("party_announcement", p["id"])]),
    } for p in db.q("select * from pub.party_announcement order by party_kana")]
    e = db.q("select * from pub.election where id = 'E2027'")
    election = None
    if e:
        e = e[0]
        election = {"id": e["id"], "name": e["name"], "notice_date": iso(e["notice_date"]), "vote_date": iso(e["vote_date"]),
                    "seats": e["seats"], "concurrent": e["concurrent_elections"], "source_ids": S(e["source_id"])}
    return {"election": election, "candidates": cands, "parties": parties, "sources": source_dict(db, used)}


# ------------------------------------------------------------------ main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dsn", default=pj.DSN)
    ap.add_argument("--only", default=None, help="議員のページを1人だけ作る（P＋4桁）")
    ap.add_argument("--no-render", action="store_true", help="JSON だけ作る")
    a = ap.parse_args()
    cfg = json.loads((SITE / "site.config.json").read_text(encoding="utf-8"))

    db = pj.DB(a.dsn)
    # dist の中身を消して作り直す（dist そのものは残す。ローカルの http サーバーが dist を開いていても消せるように）
    DIST.mkdir(exist_ok=True)
    for p in DIST.iterdir():
        shutil.rmtree(p) if p.is_dir() else p.unlink()
    (DIST / "data").mkdir(parents=True)

    # 基準日（データの時点）：site.config.json の as_of の1か所だけ。全ページで同じ日を使う（年齢もこの日で数える）。
    # 表示はトップと「このサイトについて」の2か所だけ。変える時は site.config.json の as_of だけを直す
    as_of = date.fromisoformat(cfg["as_of"])
    newest = db.q("select max(retrieved_on) d from pub.source")[0]["d"]
    if newest and newest > as_of:
        print(f"  ※ 出典の取得日の最新（{newest}）が基準日（{as_of}）より後。site.config.json の as_of を確かめる", flush=True)
    ids = [r["person_id"] for r in db.q("select person_id from pub.v_person_overview where is_incumbent order by person_id")]
    if a.only:
        if a.only not in ids:
            raise SystemExit(f"{a.only} は現職の一覧にいない")
        ids = [a.only]

    idx = photo_index()
    log = []
    members = []
    for pid in ids:
        d = pj.build(db, pid, as_of, DIST / "data" / "remarks")
        place_photo(d["person"], idx, log)
        dump(DIST / "data" / "person" / f"{pid}.json", d)
        p = d["person"]
        members.append({
            "id": pid, "name": p["name"], "kana": p["name_kana"], "seat": p["seat"]["current"],
            "faction": p["faction"]["name"] if p["faction"] else None,
            "faction_role": p["faction"]["role"] if p["faction"] else None,
            "factions_past": list(dict.fromkeys(f["name"] for f in d["factions"]
                                                if not f["current"] and f["name"] != (p["faction"] or {}).get("name"))),
            "term_count": p["term_count"]["official"], "age": p["age"], "age_range": p.get("age_range"),
            "term_start": p["term"]["start"],
            "questions": d["questions"]["count"], "questions_this_term": d["questions"]["count_this_term"],
            "photo": bool(p["photo"] and p["photo"].get("file")),
        })
        print(f"  {pid} {p['name']}", flush=True)
    members.sort(key=lambda m: (m["seat"] if m["seat"] is not None else 99, m["id"]))

    nxt = db.q("select * from pub.election where status='予定' order by vote_date limit 1")
    nxt = nxt[0] if nxt else None
    nsrc = db.q("select * from pub.source where id=%s", (nxt["source_id"],))[0] if nxt else None
    last = db.q("select * from pub.election where status='終了' order by vote_date desc limit 1")[0]
    seats_now = db.q("select seats from pub.election where id=%s", (last["id"],))[0]["seats"]

    site = {
        # 設定の "_" で始まる鍵（メモ）は公開する JSON に入れない
        "schema": "site/v1", "as_of": iso(as_of), "built_on": date.today().isoformat(),
        "config": {k: v for k, v in cfg.items() if not k.startswith("_") and k != "as_of"},  # 基準日は上の as_of の1つだけ
        "members_count": len(members), "seats": seats_now, "vacancies": seats_now - len(members) if not a.only else None,
        "next_election": ({
            "id": nxt["id"], "name": nxt["name"], "notice_date": iso(nxt["notice_date"]), "vote_date": iso(nxt["vote_date"]),
            "status": nxt["status"], "seats": nxt["seats"], "concurrent": nxt["concurrent_elections"],
            "source": {"id": nsrc["id"], "title": nsrc["title"], "url": nsrc["url"], "publisher": nsrc["publisher"]},
        } if nxt else None),
    }
    site["methods"] = build_methods(db, members)
    dump(DIST / "data" / "site.json", site)
    dump(DIST / "data" / "members.json", members)

    bills = build_bills(db, members)
    dump(DIST / "data" / "bills.json", bills)
    kihon = add_licenses(db, build_kihon(db))
    dump(DIST / "data" / "kihon.json", kihon)
    for key, mod in KIHON_PARTS:
        dump(DIST / "data" / "kihon" / f"{key}.json", add_licenses(db, mod.build(db)))
    petitions = build_petitions(db, members)
    dump(DIST / "data" / "petitions.json", petitions)
    candidates = build_candidates(db, members)
    dump(DIST / "data" / "candidates.json", candidates)

    # 検索の索引（ブラウザの中だけで引く）。会議録の発言の全文は重い（約1,800万字）ので入れない
    factions = defaultdict(list)
    for m in members:
        if m["faction"]:
            factions[m["faction"]].append(m["id"])
    search = {
        "members": [{"id": m["id"], "name": m["name"], "kana": m["kana"], "faction": m["faction"],
                     "past": m["factions_past"], "seat": m["seat"]} for m in members],
        "factions": [{"name": k, "members": v} for k, v in sorted(factions.items(), key=lambda x: -len(x[1]))],
        "bills": [{"id": b["id"], "t": b["title"], "n": b["number"], "d": b["date_sort"], "r": b["result"],
                   "s": b["session"]} for b in bills["bills"]],
    }
    dump(DIST / "data" / "search.json", search)

    for line in log:
        print("  注意:", line)
    print(f"JSON: 議員 {len(members)}人・議案 {len(bills['bills'])}件・統計の値 {len(kihon['values'])}件・"
          f"請願 {petitions['count']}件・立候補予定者 {len(candidates['candidates'])}人")

    if not a.no_render:
        subprocess.run(["node", str(HERE / "render.mjs"), str(DIST)], check=True)
    files = [p for p in DIST.rglob("*") if p.is_file()]
    size = sum(p.stat().st_size for p in files)
    print(f"dist: {len(files):,} ファイル・{size / 1e6:.1f}MB")


if __name__ == "__main__":
    main()
