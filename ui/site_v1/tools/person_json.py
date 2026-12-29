# -*- coding: utf-8 -*-
"""議員1人分のページ用 JSON を、DB（chuo_kugikai）の pub と site から作る（build.py から呼ぶ）。

ui/person_v0/tools/build_person_json.py を写して、現職全員に通るように直したもの（person_v0 はそのまま残す）。

読むもの : DB の pub の表・ビューと、site のビュー（v_pledge_text・v_person_photo）。priv は読まない
書くもの : build() の戻り値（person_page/v1 の dict）と、
           <remarks_dir>/<id>/<speech_id>.json（質疑の原文。ページで開いた時だけ読む）

方針
- JSON の中身は素の文字列・数値だけ。HTML は入れない（部品の側で必ずエスケープする）
- 事実には source_ids（S＋6桁）。計算・推定した値は derived: true。無い値は null（推測で埋めない）
- 賛否は v_person_vote の display_text をそのまま。1つの議決に行が2つある時は basis_rank の小さい方
- X の投稿の本文は出さない。X が出典の行は、こちらの事実と投稿へのリンクだけ（fact_source の note・活動の判定の理由も出さない）
- 公約はサイト用のビュー（site.v_pledge_text）の原文のまま。こちらの言葉の要約は作らない
"""
import argparse
import json
import re
import shutil
import unicodedata
from collections import Counter, defaultdict
from datetime import date, timedelta
from pathlib import Path

import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[3]  # プロジェクトのフォルダ
DSN = "host=localhost port=54329 dbname=chuo_kugikai user=postgres"
ALLOWED_SCHEMAS = ("pub.", "site.")


class DB:
    """pub と site だけを読む。SQL に priv が出てきたら止める"""

    def __init__(self, dsn):
        self.conn = psycopg.connect(dsn, row_factory=dict_row)
        self.conn.read_only = True

    def q(self, sql, params=()):
        if re.search(r"\bpriv\s*\.", sql, re.I):
            raise RuntimeError("priv は読まない")
        with self.conn.cursor() as cur:
            cur.execute(sql, params)
            return cur.fetchall()


# ------------------------------------------------------------------ 小道具
def iso(v):
    return v.isoformat() if v is not None and hasattr(v, "isoformat") else v


def num(v):
    if v is None:
        return None
    f = float(v)
    return int(f) if f == int(f) else f


def when_text(earliest, latest, text):
    """〔幅〕の日付を画面の文字にする。_text があればそれを使う"""
    if text:
        return text
    e, l = iso(earliest), iso(latest)
    if e and l:
        return e if e == l else f"{e}〜{l} の間"
    if l:
        return f"{l} 以前"
    if e:
        return f"{e} 以降"
    return None


def term_text(r):
    """会派の所属・役職の期間の短い書き方（月まで。12/29 B49）。資料で確かめられる期間を先に、日付の幅はかっこに：
    「2023年5月〜2024年5月（長ければ2024年12月まで）」「2026年11月〜現在（早ければ2026年2月から）」。幅の終わりが推定の時は「推定で」。日と根拠は出典のバルーンに"""
    s0, s1, e0, e1, on = r["start_earliest"], r["start_latest"], r["end_earliest"], r["end_latest"], r["is_ongoing"]
    if not (s0 and s1 and (on or (e0 and e1))):
        return None

    def ym(d, near=None):
        return f"{d.month}月" if near and near.year == d.year else f"{d.year}年{d.month}月"

    def until(d):   # 期間は終わりの日を含まない。月の初めの日で終わる時は前の月まで
        return d - timedelta(days=1) if d.day == 1 else d
    head = ym(s1)
    if on:
        head += "〜現在"
    else:
        a = max(s1, until(e1) if e0 == e1 else e0)
        if ym(a) != ym(s1):
            head += "〜" + ym(a, s1)
    early = None if ym(s0) == ym(s1) else ym(s0) + "から"
    late = None if on or ym(until(e1)) == ym(a) else ym(until(e1)) + "まで"
    we, wl = "推定で" if r["start_estimated"] else "早ければ", "推定で" if r["end_estimated"] else "長ければ"
    if early and late:
        ext = we + early + (late if we == wl else "、" + wl + late)
    else:
        ext = we + early if early else wl + late if late else ""
    return head + (f"（{ext}）" if ext else "")


def is_x_source(s):
    return s["publisher"] == "X" or re.match(r"https?://(x|twitter)\.com/", s["url"] or "") is not None


def old_ids_to_new(text):
    """文の中の旧い出典 ID（S26 など）を新しい ID（S000026）に直して出す。旧 S01 → S000001（05 §8-1）。
    media_account.verified_how に旧 ID が残っているため（DB は直さない。報告済み）"""
    return re.sub(r"\bS(\d{1,3})\b", lambda m: "S" + m.group(1).zfill(6), text) if text else text


PLATFORM = {
    "web": "公式サイト", "x": "X", "youtube": "YouTube", "instagram": "Instagram",
    "facebook": "Facebook", "line": "LINE", "blog": "ブログ",
}
# 確認できた範囲の表示（列挙の値 media_collection.completeness を、取り方の言葉を使わない表示にする。MCP と同じ。12/16 R51K）
COMPLETENESS_LABEL = {"取り切った": "確認済み", "一部": "一部", "未取得": "未確認"}
# 活動の種類の表示。値「公務の視察・見学」は、数える視察（会派・本人などの視察）にも付いているので「視察・見学」と出す（公務かどうかは判定の欄で分かる。MCP も同じ。12/24 B33）
KIND_LABEL = {"公務の視察・見学": "視察・見学"}


def kind_label(k):
    return KIND_LABEL.get(k, k)


# --- 要約の選び（サイトの person_json.py と MCP の server.py に同じ物を置く。違えば db/checks_sqlite.py が止める）ここから
# 要約が題（と場所）の繰り返しだけかを見る時に、中身と数えない語
SUMMARY_FILLER = sorted(["参加", "出席", "来場", "観覧", "見学", "訪問", "訪れ", "報告", "投稿", "開催", "開か", "行った", "行い", "立った", "立ち", "出た", "実施", "紹介",
                         "活動", "区民", "中央区", "区内", "区の", "当日", "今日", "本日", "午前", "午後", "朝", "夕方", "夜", "毎年", "会場", "様子", "写真", "伝え", "述べ",
                         "地区", "令和", "年度", "年", "月", "日", "第", "回", "頃", "時", "分", "会", "大会", "式典", "本人", "今年", "視察", "街頭", "駅前", "前で", "書い",
                         "知らせ", "天気", "記載", "記事", "題名", "載せ", "本文", "サイト"], key=len, reverse=True)
_SUM_DROP = re.compile(r"[0-9\-_/〜~、。・（）()「」『』:：,.＿]")


def activity_summary(title, place, summary):
    """活動の一覧で題の下に出す要約。題と場所の繰り返しだけの物は None（中身の字〈漢字・カタカナ・英字〉が 1 字以下。招かれた・来賓として などの出方の記載は中身とみる）"""
    if not summary:
        return None
    norm = lambda s: re.sub(r"\s+", "", unicodedata.normalize("NFKC", s or ""))
    s = summary.strip()
    s = s[:-1] if s.endswith("。") else s
    base = _SUM_DROP.sub("", norm(title)) + "|" + _SUM_DROP.sub("", norm(place))
    x, out, i = _SUM_DROP.sub("", norm(s)), "", 0
    while i < len(x):
        n = next((k for k in range(min(len(x) - i, 30), 1, -1) if x[i:i + k] in base), 0)
        out, i = (out + " ", i + n) if n else (out + x[i], i + 1)
    for w in SUMMARY_FILLER:
        out = out.replace(w, " ")
    out = re.sub(r"[^一-龥ァ-ヴーA-Za-z]", "", out)
    return s if len(out) > 1 or "招" in out or "賓" in out else None


def pick_summary(title, place, candidates):
    """v_activity_summary_candidate の候補（順の並び。(要約, is_alternative) の組）から、出す要約を選ぶ。1 番目が題と場所の繰り返しだけなら、繰り返しでない次の候補（is_alternative だけ）。
    無ければ 1 番目のまま（サイトは activity_summary で出さない）"""
    if not candidates:
        return None
    first = candidates[0][0]
    if activity_summary(title, place, first):
        return first
    return next((s for s, alt in candidates[1:] if alt and activity_summary(title, place, s)), first)
# --- 要約の選び ここまで


BLOG_HOSTS = {"go2senkyo.com": "選挙ドットコム内", "ameblo.jp": "アメーバブログ", "blog.goo.ne.jp": "goo blog", "note.com": "note"}


def media_label(m):
    """媒体の名前。ブログは置き場所を添える（P0001 は選挙ドットコム内だったが、ほかの人はアメブロなど）"""
    if m["platform"] == "blog":
        host = re.sub(r"^https?://(www\.)?([^/]+).*$", r"\2", m["url"] or "")
        where = next((v for k, v in BLOG_HOSTS.items() if host.endswith(k)), None)
        return f"ブログ（{where}）" if where else "ブログ"
    return PLATFORM.get(m["platform"], m["platform"])


FOLLOWER_LABEL = {"x": "フォロワー", "youtube": "登録者", "instagram": "フォロワー"}


PETITION_TERMS = [  # (鍵, 画面の名前, 請願の一覧の区切り, 期間の始め, 期間の終わり〈含まない〉)
    ("this", "今の任期", ("R05",), date(2023, 5, 1), None),
    ("prev", "前の任期", ("R01",), date(2019, 5, 1), date(2023, 5, 1)),
    ("earlier", "それより前", ("H23", "H27"), date(2011, 5, 1), date(2019, 5, 1)),
]


def petitions_of(db: DB, pid: str, terms: list, S) -> dict:
    """議員 1 人の請願（紹介議員）。build.py の請願の一覧・MCP の get_member_petitions と同じ数え方
    （status 紹介議員だけ。2 つの委員会に付託された請願〈H23-03a・b〉は 1 件と数える）"""
    rows = db.q("""select i.*, p.petition_no, p.petition_key, p.term_code, p.title, p.committee, p.received_on,
                          p.committee_result, p.committee_decided_on, p.plenary_result, p.plenary_decided_on, p.bill_id,
                          p.source_id p_source_id
                   from pub.petition_introducer i join pub.petition p on p.id = i.petition_id
                   where i.person_id = %s and i.status = '紹介議員'
                   order by p.received_on desc, p.petition_no desc""", (pid,))
    key_of = {code: k for k, _, codes, _, _ in PETITION_TERMS for code in codes}

    # DB の任期は 2019 年の選挙から。それより前は、区議会の名簿の期数が DB の任期の数より多ければ在職していたとみる
    # （平成23年より前だけの在職の人は無い前提。いれば 0 件が「—」でなく「0件」になる）
    official = db.q("select official_term_count from pub.v_term_count_check where person_id = %s", (pid,))
    official = (official[0]["official_term_count"] if official else None) or 0
    # その区分の一般選挙で当選していれば在職とみる（term の行が無い人のため。MCP の petition_served と同じ。12/15 検証の直し）
    wins = {r["election_id"] for r in db.q("select election_id from pub.candidacy where person_id = %s and result = '当選'", (pid,))}
    won_in = {date(2023, 5, 1): {"E2023"}, date(2019, 5, 1): {"E2019"}, date(2011, 5, 1): {"E2011", "E2015"}}

    def served(start, end):
        """その期間に在職していたか（在職していなければ件数は「—」）"""
        if wins & won_in.get(start, set()):
            return True
        if end is not None and end <= date(2019, 5, 1):
            return official > len(terms)
        for t in terms:
            ts, te = t["start_earliest"], (t["end_latest"] or t["end_earliest"])
            if ts and ts < (end or date.max) and (te is None or te > start):
                return True
        return False

    counts = {}
    for k, label, codes, start, end in PETITION_TERMS:
        n = len({r["petition_key"] for r in rows if r["term_code"] in codes})
        counts[k] = {"label": label, "count": n if (n or served(start, end)) else None}
    unconfirmed = db.q("select count(distinct petition_key) n from pub.petition where introducer_status = '確認できていない'")[0]["n"]
    return {
        "items": [{
            "no": r["petition_no"], "key": r["petition_key"], "term": key_of[r["term_code"]], "title": r["title"],
            "committee": r["committee"], "received_on": iso(r["received_on"]),
            "result": r["plenary_result"] or r["committee_result"],
            "decided_on": iso(r["plenary_decided_on"] or r["committee_decided_on"]),
            "bill_id": r["bill_id"],
            "evidence": {"kind": r["evidence_kind"], "meeting": r["meeting_name"], "held_on": iso(r["held_on"]),
                         "name_in_minutes": r["name_in_minutes"], "quote": r["quote"], "note": r["note"],
                         "source_ids": S(r["source_id"])},
            "source_ids": S(r["p_source_id"]),
        } for r in rows],
        "count": len({r["petition_key"] for r in rows}),
        "counts": counts,
        "unconfirmed_petitions": unconfirmed,
    }


def media_of(db, pid, S):
    """本人の Web・SNS"""
    snaps = defaultdict(list)
    for s in db.q("select * from pub.media_snapshot order by as_of, id"):
        snaps[s["media_account_id"]].append(s)
    media = []
    for m in db.q("select * from pub.media_account where person_id=%s order by is_personal desc, id", (pid,)):
        ss = [s for s in snaps[m["id"]] if s["followers"] is not None or s["posts_count"] is not None]
        last = ss[-1] if ss else None
        metric = None
        if last:
            if last["followers"] is not None and m["platform"] in FOLLOWER_LABEL:
                metric = {"label": FOLLOWER_LABEL[m["platform"]], "value": last["followers"]}
            elif last["posts_count"] is not None:
                metric = {"label": "投稿", "value": last["posts_count"]}
            if metric:
                metric.update({"as_of": iso(last["as_of"]), "source_ids": S(last["source_id"])})
        media.append({
            "platform": m["platform"], "label": media_label(m),
            "url": m["url"], "handle": m["handle"], "display_name": m["display_name"],
            "personal": m["is_personal"], "metric": metric,
            "metric_note": None if metric else ("非公開" if m["platform"] == "line" else None),   # 数を見ていないアカウントには何も出さない（12/28 B40。前は「未確認」）
            "verified_how": old_ids_to_new(m["verified_how"]), "verified_source_ids": S(m["source_id"]),
        })
    return media


def career_of(db, pid, S):
    """経歴"""
    fs_career = defaultdict(list)   # 同じ記載のある別の出典・時期の根拠（12/28 B40：2019年と2023年の選挙公報の同じ行を1行にまとめた）
    for f in db.q("""select fs.target_id, fs.source_id from pub.fact_source fs join pub.career c on c.id = fs.target_id
                     where fs.target_table='career' and fs.role='根拠' and c.person_id = %s order by fs.id""", (pid,)):
        fs_career[f["target_id"]].append(f["source_id"])
    return [{
        "kind": c["kind"], "title": c["organization"], "role": c["role"], "note": c["description"],
        "start": when_text(c["start_earliest"], c["start_latest"], c["start_text"]),
        "end": when_text(c["end_earliest"], c["end_latest"], c["end_text"]),
        "estimated": bool(c["start_estimated"] or c["end_estimated"]),
        "source_ids": S(c["source_id"], *fs_career[c["id"]]),
    } for c in db.q("select * from pub.career where person_id=%s order by coalesce(start_earliest, start_latest) nulls last, id", (pid,))]


def occupations_of(occ, S):
    """職業の書かれ方"""
    return [{
        "when": when_text(o["stated_earliest"], o["stated_latest"], o["stated_text"]),
        "where_kind": o["where_kind"], "where": o["where_detail"], "main": o["main"], "side": o["side"],
        "source_ids": S(o["source_id"]),
    } for o in occ]


def pledges_of(db, pid, elections, lic, S):
    """選挙公約（site.v_pledge_text の原文のまま）"""
    def no_outreach(note):
        # 12/9 運営者：候補者には連絡しない（お知らせも送らない）。column_license の「（掲載のお知らせ。…）」は今の運用と合わないので画面には出さない
        return re.sub(r"（[^）]*お知らせ[^）]*）", "", note or "") or None

    pitems = db.q("""select pi.*, c.election_id from pub.pledge_item pi join pub.candidacy c on c.id=pi.candidacy_id
                     where c.person_id=%s order by c.election_id desc, pi.id""", (pid,))
    ptexts = defaultdict(list)
    for t in db.q("select * from site.v_pledge_text where person_id=%s order by pledge_item_id, source_id", (pid,)):
        ptexts[t["pledge_item_id"]].append(t)
    # 公約のその後（12/28 B42）：2023年の区議選の公約の項目ごとの状態と、つないだ記録。基準は全員同じ（about の method-pledge）
    reviewed = db.q("select * from pub.pledge_review_person where person_id=%s", (pid,))   # 行がある人が、調べた人
    reviews = {r["pledge_item_id"]: r for r in db.q("select * from pub.pledge_review where pledge_item_id = any(%s)", ([p["id"] for p in pitems],))}
    fus = defaultdict(list)
    for f in db.q("""select f.*, s.kind s_kind, s.minutes_url s_minutes, s.summary_url s_summary, m.name m_name, m.minutes_url m_minutes,
                            exists (select 1 from pub.speech_remark r where r.speech_id = s.id) has_remarks
                       from pub.pledge_followup f left join pub.speech s on s.id = f.speech_id left join pub.meeting m on m.id = s.meeting_id where f.pledge_item_id = any(%s)
                      order by coalesce(f.on_earliest, f.on_latest), f.id""", ([p["id"] for p in pitems],)):
        fus[f["pledge_item_id"]].append(f)
    assessed = db.q("select count(*) n from pub.pledge_assessment")[0]["n"]
    notice = db.q("select * from pub.pledge_notice where person_id=%s", (pid,))
    pdocs = {s["id"]: s for s in db.q("select * from pub.source where id in (select distinct source_id from site.v_pledge_text where person_id=%s)", (pid,))}

    def text_row(t):
        shown = t["display"] in ("原文", "原文（抜粋）")
        return {
            "source_id": S(t["source_id"])[0], "locator": t["locator"], "page": t["page"], "url": t["url"],
            "display": t["display"], "excerpt": bool(t["is_excerpt"]),
            "text": t["text"] if shown else None, "budget_basis": t["budget_basis"] if shown else None,
        }

    def followup_row(f):
        """つないだ記録 1 件。speech_id は同じページの質問・質疑の一覧の場所（発言の原文）、minutes_url は会議録のその箇所"""
        if f["speech_id"]:
            kind = f["s_kind"] if f["s_kind"] in ("一般質問", "代表質問") else re.sub(r"[(（].*$", "", f["m_name"])
        else:
            kind = "議案の賛否" if f["decision_id"] else "議会の外の活動" if f["kind"] == "本人の発信" else f["kind"]
        minutes = (f["s_minutes"] or f["m_minutes"]) if f["has_remarks"] else None
        return {"when": when_text(f["on_earliest"], f["on_latest"], f["on_text"]), "kind": kind, "what": f["what"],
                "speech_id": f["speech_id"] if f["has_remarks"] else None, "minutes_url": minutes, "decision_id": f["decision_id"],
                "source_label": None if not f["speech_id"] or minutes else "質問事項一覧" if "質問事項" in (pub_title(f["source_id"]) or "") else "質問と答弁の要旨",
                "source_ids": S(f["source_id"])}

    def pub_title(sid):
        return (db.q("select title from pub.source where id=%s", (sid,)) or [{"title": None}])[0]["title"]

    def review_row(r):
        return r and {"document": r["document"], "same_item_as": r["same_item_as"], "status": r["status"], "status_text": r["status_text"], "scope": r["scope"],
                      "keywords": r["keywords"], "searched": {"from": iso(r["searched_from"]), "plenary_to": iso(r["searched_to_plenary"]), "committee_to": iso(r["searched_to_committee"])},
                      "checked_on": iso(r["checked_on"])}

    pledge_elections = []
    for eid in sorted({p["election_id"] for p in pitems}, reverse=True):
        its = [p for p in pitems if p["election_id"] == eid]
        preface = [text_row(t) for p in its if p["kind"] != "公約" for t in ptexts[p["id"]]]
        main_items = [p for p in its if p["kind"] == "公約"]
        doc_count = Counter(t["source_id"] for p in main_items for t in ptexts[p["id"]])
        if not main_items:  # 公約の項目が無く前文だけの選挙（12/19 B20：P0019 の 2023 年）は、前文の文書を 0 項目で載せる
            doc_count = Counter({t["source_id"]: 0 for p in its for t in ptexts[p["id"]]})
        docs = [{"source_id": S(sid)[0], "title": pdocs[sid]["title"], "publisher": pdocs[sid]["publisher_short"] or pdocs[sid]["publisher"],
                 "items": n} for sid, n in sorted(doc_count.items(), key=lambda x: -x[1])]
        groups = {}  # 文書の見出しごと（初めて出た順）。分野・テーマのタグは項目の field・theme
        for p in main_items:
            key = (p["category_major"] or "（見出しなし）", p["category"])
            if key not in groups:
                groups[key] = {"major": key[0], "minor": key[1], "items": []}
            groups[key]["items"].append({
                "id": p["id"], "seq": p["seq"], "field": p["field"], "theme": p["theme"],
                "deadline": p["deadline_stated"], "budget": p["budget_stated"], "priority": p["priority_stated"],
                "texts": [text_row(t) for t in ptexts[p["id"]]],
                "review": review_row(reviews.get(p["id"])),
                "followups": [followup_row(f) for f in fus.get(p["id"], [])],
            })
        groups = list(groups.values())
        pledge_elections.append({
            "election": eid, "vote_date": iso(elections[eid]["vote_date"]),
            "preface": preface, "docs": docs, "groups": groups, "count": len(main_items),
            # 公約のその後を調べた選挙か（項目が無く前文だけの選挙は、調べた人なら True）
            "reviewed": bool(reviewed) and (any(p["id"] in reviews for p in main_items) or (not main_items and eid == "E2023")),
            "themes_set": sum(1 for p in main_items if p["field"] or p["theme"]),
            "fields": sorted({f for p in main_items for f in (p["field"] or "").split(";") if f}),
        })
    return {
        # 公約のその後を調べた人か（12/28 B42。記録が 0 件の人・公約の項目が無い人も、調べた人）と、記録の見方の注（議長・委員長の期間など。当たる人だけ）
        "followups_checked": bool(reviewed),
        "review_note": reviewed[0]["public_note"] if reviewed else None,
        "elections": pledge_elections,
        "license_note": no_outreach(lic.get(("site", "pledge_text", "text"))),
        "followup_license_note": lic.get(("pub", "pledge_followup", "what")),
        "assessed": assessed,
        "removal_requested": bool(notice and notice[0]["removal"] != "なし"),
    }


def election2027_of(db, pid, S):
    """2027年の選挙：政党の発表（公認・推薦・支持）、本人の表明を探した結果、いま公開している政策と探した結果（12/28 B41）。
    議員のページ・立候補予定者のページ・立候補予定者の一覧で同じ物を使う"""
    office = {"区議選": "中央区議会議員選挙", "区長選": "中央区長選挙"}
    checks = {c["topic"]: {"result": c["result"], "searched": c["searched"], "checked_on": iso(c["checked_on"]), "note": c["note"], "source_ids": S(c["source_id"])}
              for c in db.q("select * from pub.election_check where person_id=%s and election_id='E2027'", (pid,))}
    extra = defaultdict(list)
    for f in db.q("""select fs.target_id, fs.source_id from pub.fact_source fs join pub.published_policy p on p.id = fs.target_id
                     where fs.target_table='published_policy' and p.person_id=%s order by fs.id""", (pid,)):
        extra[f["target_id"]].append(f["source_id"])
    return {
        "announced": [{"party": e["org_name"], "kind": e["kind"], "announced_on": iso(e["announced_on"]), "office": office[e["election_kind"]], "source_ids": S(e["source_id"])}
                      for e in db.q("""select e.*, o.name org_name, c.election_kind from pub.announced_endorsement e join pub.org o on o.id = e.org_id
                                       join pub.announced_candidate c on c.id = e.candidate_id where c.person_id=%s and c.status='予定'
                                       order by e.announced_on, o.name""", (pid,))],
        "statement_check": checks.get("立候補の表明"),
        "check": checks.get("公開している政策"),
        # 立候補しない旨の本人の表明（あれば、政策が見つからない時の文に使う。12/28 B42）
        "declined": bool(db.q("select 1 from pub.candidacy_intent where person_id=%s and election_id='E2027' and status='表明' and intent='立候補しない'", (pid,))),
        "policies": [{"heading": p["heading"], "text": p["text"], "field": p["field"], "theme": p["theme"], "time_kind": p["time_kind"], "time_text": p["time_text"],
                      "time_basis": p["time_basis"], "item_count": p["item_count"], "note": p["note"], "source_ids": S(p["source_id"], *extra[p["id"]])}
                     for p in db.q("select * from pub.published_policy where person_id=%s order by seq", (pid,))],
    }


def source_rows(db, used):
    """そのページで使った出典だけ"""
    srcs = db.q("select * from pub.source where id = any(%s) order by id", (sorted(used),))
    out = {s["id"]: {
        "url": s["url"], "title": s["title"], "publisher": s["publisher"], "short": s["publisher_short"] or s["publisher"],
        "kind": s["primary_kind"], "retrieved_on": iso(s["retrieved_on"]), "archive_url": s["archive_url"],
        "x_post": is_x_source(s),
    } for s in srcs}
    missing = used - set(out)
    if missing:
        raise RuntimeError(f"出典が source に無い: {sorted(missing)}")
    return out


def newsletter_of(r):
    """会期を載せた区議会だより（12/29 B48）：号と PDF の URL。無ければ None"""
    return {"number": r["nl_number"], "url": r["nl_url"]} if r["nl_number"] else None


def affiliations_of(db, pid):
    """会派・党籍の所属と役職、その幅の根拠"""
    affs = db.q("""select a.*, o.name org_name, o.short_name, o.kind org_kind from pub.affiliation a
                   join pub.org o on o.id=a.org_id where a.person_id=%s
                   order by coalesce(a.start_earliest, a.start_latest)""", (pid,))
    roles = db.q("""select r.* from pub.org_role r join pub.affiliation a on a.id=r.affiliation_id
                    where a.person_id=%s order by coalesce(r.start_earliest, r.start_latest), r.title = '会計', r.id""", (pid,))
    roles_by_aff = defaultdict(list)
    for r in roles:
        roles_by_aff[r["affiliation_id"]].append(r)
    fs_aff = db.q("""select fs.*, s.publisher, s.url from pub.fact_source fs join pub.source s on s.id=fs.source_id
                     where fs.target_table='affiliation' and fs.target_id = any(%s) order by fs.id""",
                  ([a["id"] for a in affs],))
    # 役職の幅の根拠（前後の版など。12/16：役職の行の出典だけでは終わりの幅の根拠が見えなかった）
    fs_role = defaultdict(list)
    for f in db.q("""select fs.target_id, fs.source_id from pub.fact_source fs
                     where fs.target_table='org_role' and fs.role='根拠' and fs.target_id = any(%s) order by fs.id""",
                  ([r["id"] for r in roles],)):
        fs_role[f["target_id"]].append(f["source_id"])
    return affs, roles_by_aff, fs_aff, fs_role


def factions_of(affs, roles_by_aff, fs_aff, fs_role, S):
    """会派の変遷"""
    def fs_for(aid):
        return [f for f in fs_aff if f["target_id"] == aid]

    factions = []
    for a in affs:
        if a["org_kind"] != "会派":
            continue
        factions.append({
            "name": a["org_name"], "term": term_text(a),
            "start": when_text(a["start_earliest"], a["start_latest"], a["start_text"]),
            "end": None if a["is_ongoing"] else when_text(a["end_earliest"], a["end_latest"], a["end_text"]),
            "current": bool(a["is_ongoing"]), "certainty": a["certainty"], "note": a["note"],
            "roles": [{"title": r["title"], "term": term_text(r), "note": r["note"],
                       "start": when_text(r["start_earliest"], r["start_latest"], r["start_text"]),
                       "end": None if r["is_ongoing"] else when_text(r["end_earliest"], r["end_latest"], r["end_text"]),
                       "source_ids": S(r["source_id"], *fs_role[r["id"]])} for r in roles_by_aff[a["id"]]],
            "source_ids": S(a["source_id"], *[f["source_id"] for f in fs_for(a["id"]) if f["role"] == "根拠"]),
        })
    return factions


def council_records(db, pid, terms, cur_term, term_start, affs, remarks_dir, S):
    """委員会・一般質問・質疑（原文のファイルも書く）・賛否・政務活動費。議員のページと、議員だったことのある立候補予定者のページ（12/29 B45）で使う。
    cur_term は続いている任期（無ければ None）、term_start は区議会の今の任期の始まり（これより前が「前の任期」）"""
    out = {}
    # ---------------------------------------------------------------- 委員会
    cms = db.q("""select cm.*, c.name, c.kind ckind, c.fiscal_year from pub.committee_member cm
                  join pub.committee c on c.id=cm.committee_id where cm.person_id=%s""", (pid,))
    fs_cm = defaultdict(list)   # 幅の根拠（前後の版など）
    for f in db.q("""select fs.target_id, fs.source_id from pub.fact_source fs
                     where fs.target_table='committee_member' and fs.role='根拠' and fs.target_id = any(%s) order by fs.id""",
                  ([c["id"] for c in cms],)):
        fs_cm[f["target_id"]].append(f["source_id"])
    # 前の任期（今の任期の前の4年。今は 2019-05-01〜2023-04-30）に区議会議員として在職したか。DB の任期（pub.term）から。
    # 在職していない人（2023年初当選など）は、前の任期の数を 0 ではなく None（画面は「—」）にする（運営者 12/11 21:52）
    prev_from = term_start.replace(year=term_start.year - 4)
    served_prev = any(t is not cur_term and (t["start_earliest"] or date.min) < term_start
                      and (t["end_earliest"] or t["end_latest"] or date.max) > prev_from for t in terms)
    prev_term = {"from": prev_from.isoformat(), "to": (term_start - timedelta(days=1)).isoformat(), "served": served_prev}

    def cm_sort(c):
        d = c["start_earliest"] or c["start_latest"] or c["end_earliest"]
        return (d or date.min, c["id"])

    out["committees"] = [{
        "name": c["name"], "kind": c["ckind"], "fiscal_year": c["fiscal_year"], "role": c["role"],
        "start": when_text(c["start_earliest"], c["start_latest"], c["start_text"]),
        "end": None if c["is_ongoing"] else when_text(c["end_earliest"], c["end_latest"], c["end_text"]),
        "current": bool(c["is_ongoing"]),
        "estimated": bool(c["start_estimated"] or c["end_estimated"]),
        "this_term": bool((c["end_earliest"] or date.max) > term_start and (c["start_earliest"] or c["end_earliest"] or date.min) >= term_start),
        "source_ids": S(c["source_id"], *fs_cm[c["id"]]),
    } for c in sorted(cms, key=cm_sort)]

    # ---------------------------------------------------------------- 質問・質疑
    speeches = db.q("""select s.*, m.held_on, m.name meeting_name, m.body_kind, m.minutes_url meeting_minutes_url,
                              o.name org_name, nl.number nl_number, ns.url nl_url,
                              (select count(*) from pub.speech_remark r where r.speech_id=s.id) n_remarks,
                              (select coalesce(sum(length(r.text)),0) from pub.speech_remark r where r.speech_id=s.id) n_chars
                       from pub.speech s join pub.meeting m on m.id=s.meeting_id left join pub.org o on o.id=s.org_id
                            left join pub.session ss on ss.id=m.session_id left join pub.newsletter nl on nl.id=ss.newsletter_id left join pub.source ns on ns.id=nl.source_id
                       where s.person_id=%s order by m.held_on, s.order_in_day nulls last, s.id""", (pid,))
    topics = defaultdict(list)
    for t in db.q("select t.* from pub.speech_topic t join pub.speech s on s.id=t.speech_id where s.person_id=%s order by t.speech_id, t.seq", (pid,)):
        topics[t["speech_id"]].append(t["topic"])
    fs_speech = defaultdict(list)
    for f in db.q("select * from pub.fact_source where target_table='speech' and target_id = any(%s) order by id", ([s["id"] for s in speeches],)):
        fs_speech[f["target_id"]].append(f)

    def speech_row(s):
        return {
            "id": s["id"], "date": iso(s["held_on"]), "meeting": s["meeting_name"], "body_kind": s["body_kind"],
            "kind": s["kind"], "order": s["order_in_day"], "org_label": s["org_name"] or s["org_label_at_time"],   # 会派は正式名（org.name）。出典の書き方は org_alias・speech に残る
            "topics": topics.get(s["id"], []),
            "minutes_url": s["minutes_url"], "summary_url": s["summary_url"],
            "n_remarks": s["n_remarks"], "n_chars": s["n_chars"],
            "remarks_file": f"remarks/{pid}/{s['id']}.json" if s["n_remarks"] else None,
            "this_term": s["held_on"] >= term_start,
            # 会議録がまだ無い質問（件名と日は質問事項の一覧・結果ページから）の、会議録の一覧を確かめた日（12/28 B40）
            "minutes_checked_on": (re.search(r"未掲載。(\d{4}-\d{2}-\d{2}) 時点", s["note"] or "") or [None, None])[1] if not s["n_remarks"] else None,
            "source_ids": S(s["source_id"], *[f["source_id"] for f in fs_speech[s["id"]]]),
        }

    rubric_q = db.q("select * from pub.rubric_version where id='RV0003'")
    gq = [{**speech_row(s), "newsletter": newsletter_of(s)} for s in speeches if s["kind"] in ("一般質問", "代表質問")]   # 要旨の載った区議会だより（12/29 B48）
    out["questions"] = {
        "items": gq,
        "count": len(gq),
        "count_this_term": sum(1 for q in gq if q["this_term"]),
        "count_prev_term": sum(1 for q in gq if not q["this_term"]) if served_prev else None,
        "prev_term": prev_term,
        "rubric": ({"id": rubric_q[0]["id"], "version": rubric_q[0]["version"], "status": rubric_q[0]["status"],
                    "lines": [l for l in rubric_q[0]["body"].splitlines() if l.strip()]} if rubric_q else None),
    }
    # 議事進行に関する定型の発言（動議・資料要求の申し出など。speech.kind＝議事進行）は数えない・出さない
    cs = [speech_row(s) for s in speeches if s["kind"] not in ("一般質問", "代表質問", "議事進行")]
    if not served_prev and any(not x["this_term"] for x in gq + cs):
        print(f"  ※ {pid}: 前の任期に在職の記録が無いのに、今の任期より前の発言がある（pub.term を確かめる）", flush=True)
    out["committee_speeches"] = {"items": cs, "count": len(cs), "by_kind": dict(Counter(s["kind"] for s in cs)),
                                 "excluded_procedural": sum(1 for s in speeches if s["kind"] == "議事進行")}

    # 質疑の原文：1つの質疑ごとに別のファイル（開いた時だけ読む）
    rdir = remarks_dir / pid
    if rdir.exists():
        shutil.rmtree(rdir)
    rdir.mkdir(parents=True)
    rem = defaultdict(list)
    for r in db.q("""select r.* from pub.speech_remark r join pub.speech s on s.id=r.speech_id
                     where s.person_id=%s order by r.speech_id, r.seq""", (pid,)):
        rem[r["speech_id"]].append({"seq": r["seq"], "role": r["role"], "speaker": r["speaker_label"],
                                    "remark_no": r["remark_no"], "text": r["text"]})
    for s in speeches:
        if rem.get(s["id"]) and s["kind"] != "議事進行":
            (rdir / f"{s['id']}.json").write_text(json.dumps({
                "speech_id": s["id"], "date": iso(s["held_on"]), "meeting": s["meeting_name"],
                "minutes_url": s["minutes_url"], "remarks": rem[s["id"]],
            }, ensure_ascii=False), encoding="utf-8")

    # ---------------------------------------------------------------- 賛否
    pv = db.q("""select v.*, d.decided_earliest, d.decided_latest, d.decided_text, d.result, d.vote_text, d.ballot,
                        d.source_id d_source_id, d.is_unanimous, b.title, b.summary, b.number, b.kind bill_kind, ss.name session_name, nl.number nl_number, nl.source_id nl_source_id
                 from pub.v_person_vote v join pub.decision d on d.id=v.decision_id join pub.bill b on b.id=d.bill_id
                 left join pub.session ss on ss.id=b.session_id left join pub.newsletter nl on nl.id=ss.newsletter_id
                 where v.person_id=%s order by v.decision_id, v.basis_rank""", (pid,))
    chosen = {}
    for r in pv:  # 1つの議決に行が2つ以上ある時は basis_rank の小さい方（記録が導出より先）
        if r["decision_id"] not in chosen:
            chosen[r["decision_id"]] = r
    rows = sorted(chosen.values(), key=lambda r: (r["decided_earliest"] or date.min, r["decision_id"]))

    def basis_label(r):
        if r["basis"] == "導出":
            return f"導出値：{r['derived_from']}"
        return r["basis"]

    def category(r):
        t = r["display_text"]
        for k in ("賛成", "反対", "欠席", "退席", "棄権", "除斥", "不明"):
            if t.startswith(k):
                return k
        if t.startswith("全会一致（出席未確認）"):
            return "全会一致（出席未確認）"
        return t

    breakdown = defaultdict(Counter)
    for r in rows:
        breakdown[category(r)][(r["display_text"], basis_label(r))] += 1
    order = ["賛成", "反対", "欠席", "退席", "棄権", "全会一致（出席未確認）", "除斥", "不明"]
    bd_rows = []
    for k in order + [k for k in breakdown if k not in order]:
        if k not in breakdown and k not in ("賛成", "反対", "欠席", "全会一致（出席未確認）", "除斥", "不明"):
            continue
        subs = breakdown.get(k, Counter())
        bd_rows.append({"label": k, "count": sum(subs.values()),
                        "subs": [{"display_text": dt, "basis": b, "count": n} for (dt, b), n in subs.most_common()]})

    # 会派として反対した議案：反対の理由は fact_source（role＝理由）。faction_vote を通して引く
    # 並びは faction_vote の id の順（＝区議会「本会議の結果」の議決の記録の記載順。議案の一覧 bills.json の opposed_by と同じ）
    fvs = db.q("""select fv.*, o.name org_name from pub.faction_vote fv join pub.org o on o.id=fv.org_id
                  where fv.decision_id = any(%s) order by fv.decision_id, fv.id""",
               ([r["decision_id"] for r in rows if category(r) == "反対"],))
    fs_fv = db.q("""select fs.*, s.publisher, s.url from pub.fact_source fs join pub.source s on s.id=fs.source_id
                    where fs.target_table='faction_vote' and fs.target_id = any(%s) order by fs.id""", ([f["id"] for f in fvs],))
    fs_dec = db.q("""select fs.* from pub.fact_source fs where fs.target_table='decision' and fs.target_id = any(%s) order by id""",
                  ([r["decision_id"] for r in rows],))
    fs_dec_by = defaultdict(list)
    for f in fs_dec:
        fs_dec_by[f["target_id"]].append(f)

    def vote_item(r):
        return {
            "decision_id": r["decision_id"],
            "date": when_text(r["decided_earliest"], r["decided_latest"], None),
            "session": r["session_name"], "title": r["title"], "number": r["number"], "summary": r["summary"],
            "result": r["result"], "vote_text": r["vote_text"], "ballot": r["ballot"],
            "display_text": r["display_text"], "basis": r["basis"], "derived": r["basis"] == "導出",
            "basis_label": basis_label(r), "derived_from": r["derived_from"], "certainty": r["certainty"],
            "source_ids": S(r["d_source_id"], r["source_id"], *[f["source_id"] for f in fs_dec_by[r["decision_id"]]]),
        }

    opposed = []
    for r in rows:
        if category(r) != "反対":
            continue
        it = vote_item(r)
        # この議決に反対した会派すべて（本人の会派だけでなく）。会派は正式名（org.name）で出す
        # （12/15 運営者「反対した会派全部表示して」。前は先頭の1つだけで、本人の会派でない会派が出ることもあった）
        against = [f for f in fvs if f["decision_id"] == r["decision_id"] and f["choice"] == "反対"]
        it["opposed_by"] = list(dict.fromkeys(f["org_name"] for f in against))
        org_of = {f["id"]: f["org_name"] for f in against}
        reasons = [f for a in against for f in fs_fv if f["target_id"] == a["id"] and f["role"] == "理由"]
        it["reasons"] = [{"text": None if is_x_source(f) else f["note"], "x_post": is_x_source(f),
                          "faction": org_of[f["target_id"]],   # どの会派の理由か（反対が2会派以上の時に部品が添える）
                          "source_ids": S(f["source_id"])} for f in reasons]
        opposed.append(it)

    special = [vote_item(r) for r in rows if r["basis"] != "導出" or category(r) in ("欠席", "除斥", "不明", "退席", "棄権")]

    # 本会議の欠席・退席を日数で（12/28 B40）。会議録の出席議員・欠席議員の欄に名前のある開会日を1日とする（同じ日は1日。委員会は入れない）。
    # MCP の honkaigi_attendance（mcp/server.py）と同じ数え方
    att = db.q("""select distinct m.held_on, a.status from pub.meeting_attendance a join pub.meeting m on m.id = a.meeting_id
                  where a.person_id = %s and m.body_kind = '本会議'""", (pid,))
    att_rows = []
    for key, label, inside in (("this", "今の任期", lambda d: d >= term_start), ("prev", "前の任期", lambda d: d < term_start)):
        days = {a["held_on"] for a in att if inside(a["held_on"])}
        if not days:
            continue
        ab = [r for r in rows if category(r) == "欠席" and inside(r["decided_latest"])]
        wo = [r for r in rows if category(r) == "退席" and inside(r["decided_latest"])]
        att_rows.append({"term": key, "label": label, "recorded_days": len(days),
                         "absent_days": len({a["held_on"] for a in att if a["status"] == "欠席" and inside(a["held_on"])}),
                         "absent_votes": len(ab), "absent_vote_days": len({r["decided_latest"] for r in ab}),
                         "walkout_days": len({r["decided_latest"] for r in wo}), "walkout_votes": len(wo),
                         "first_day": iso(min(days)), "last_day": iso(max(days))})

    stances = db.q("""select fs.*, o.name org_name, ss.name session_name, p.display_name speaker
                      from pub.faction_stance fs join pub.org o on o.id=fs.org_id left join pub.session ss on ss.id=fs.session_id
                      left join pub.person p on p.id=fs.speaker_person_id
                      where fs.org_id in (select org_id from pub.affiliation where person_id=%s)
                      order by ss.start_date""", (pid,))
    unpublished = db.q("select name, results_checked_on, source_id from pub.session where decisions_loaded = 'なし' order by start_date nulls last")

    out["votes"] = {
        "total": len(rows),
        "first_date": iso(rows[0]["decided_earliest"]) if rows else None,
        "last_date": iso(rows[-1]["decided_earliest"]) if rows else None,
        "breakdown": bd_rows,
        "attendance": att_rows,
        "opposed": opposed,
        "special": special,
        "stances": [{
            "session": s["session_name"], "subject": s["subject"], "faction": s["org_name"], "stance": s["stance"],
            "speaker": s["speaker"], "is_self": s["speaker_person_id"] == pid, "source_ids": S(s["source_id"]),
        } for s in stances],
        "unpublished_sessions": [{"name": u["name"], "checked_on": iso(u["results_checked_on"]), "source_ids": S(u["source_id"])} for u in unpublished],
        # 議案と賛否の出典が区議会だよりの会期（結果のページが未公開。12/29 B48）
        "from_newsletter": [{"session": s, "number": n} for s, n in dict.fromkeys((r["session_name"], r["nl_number"]) for r in rows if r["d_source_id"] == r["nl_source_id"])],
        "list": [{k: v for k, v in vote_item(r).items() if k in ("decision_id", "date", "session", "title", "result", "display_text", "basis_label", "derived", "source_ids")}
                 for r in rows],
    }

    # ---------------------------------------------------------------- 政務活動費
    reps = db.q("select * from pub.expense_report where person_id=%s order by fiscal_year, period_label", (pid,))
    by_faction = False
    if not reps:
        # 会派でまとめて報告している会派（共産党・公明党など）は、議員ごとの報告が無い。所属した会派の報告を出す
        reps = db.q("""select r.*, o.name org_name from pub.expense_report r join pub.org o on o.id=r.org_id
                       where r.org_id = any(%s) order by r.fiscal_year, r.period_label""",
                    ([a["org_id"] for a in affs if a["org_kind"] == "会派"],))
        by_faction = bool(reps)
    items = defaultdict(dict)
    for i in db.q("select * from pub.expense_item where report_id = any(%s)", ([r["id"] for r in reps],)):
        items[i["report_id"]][i["category"]] = i["amount"]
    cats = ["広報広聴費", "研究研修費", "資料費", "事務費", "視察調査費", "人件費"]
    used_cats = [c for c in cats if any(items[r["id"]].get(c) for r in reps)]
    out["expenses"] = {
        "categories": used_cats,
        "zero_categories": [c for c in cats if c not in used_cats],
        "by_faction": by_faction,
        "rows": [{
            "label": r["period_label"], "fiscal_year": r["fiscal_year"], "granted": r["granted"], "spent": r["spent_total"],
            "faction": r.get("org_name"),
            "remaining": r["remaining"], "returned": r["returned"],
            "items": {c: items[r["id"]].get(c) for c in used_cats}, "source_ids": S(r["source_id"]),
            # 総括表の氏名が議員名簿と違い、この議員の分であることが推定の行（注に「消去法による推定」。12/28 B40）
            "person_inferred": "消去法による推定" in (r["note"] or ""),
        } for r in reps],
    }
    return out


COUNCIL_TERM_START = date(2023, 5, 1)   # 区議会の今の任期の始まり（PETITION_TERMS の「今の任期」と同じ）


def council_of(db, pid, remarks_dir, S):
    """2019年5月より後に区議会議員だった立候補予定者の、議員だった時の記録（12/29 B45）。議員のページの「前の任期」と同じ材料・同じ数え方。
    任期の行（pub.term。2019年の選挙から）の無い人は None。続いている任期は無いので、今の任期の数はどれも出さない"""
    terms = db.q("""select t.* from pub.term t join pub.candidacy c on c.id = t.candidacy_id join pub.election e on e.id = c.election_id
                    where t.person_id=%s and e.office = '区議会議員' order by t.start_earliest""", (pid,))
    if not terms:
        return None
    if any(t["is_ongoing"] for t in terms):
        raise RuntimeError(f"{pid} は今の議員（予定者のページの対象ではない）")
    affs, roles_by_aff, fs_aff, fs_role = affiliations_of(db, pid)
    first, last = terms[0]["start_earliest"], terms[-1]["end_latest"] - timedelta(days=1)
    out = {"from": f"{first.year}年{first.month}月", "to": f"{last.year}年{last.month}月", "factions": factions_of(affs, roles_by_aff, fs_aff, fs_role, S)}
    out.update(council_records(db, pid, terms, None, COUNCIL_TERM_START, affs, remarks_dir, S))
    out["votes"]["unpublished_sessions"] = []   # 議決が未公開の会期は、今の任期の物だけ
    if any(x["this_term"] for x in out["questions"]["items"] + out["committee_speeches"]["items"] + out["committees"]) or [a["term"] for a in out["votes"]["attendance"]] != ["prev"]:
        raise RuntimeError(f"{pid}: 今の議員でない人に今の任期の記録がある")
    out["petitions"] = petitions_of(db, pid, terms, S)
    return out


def profile(db, pid, as_of, remarks_dir):
    """現職でない立候補予定者のページ（yotei/<P…>.html。12/28 B41）。議員のページと同じ部品に渡す形"""
    used = set()

    def S(*ids):
        out = [i for i in dict.fromkeys(ids) if i]
        used.update(out)
        return out

    def at(b):
        return as_of.year - b.year - ((as_of.month, as_of.day) < (b.month, b.day))

    p = db.q("select * from pub.person where id=%s", (pid,))[0]
    c = db.q("select * from pub.announced_candidate where person_id=%s and status='予定' order by id", (pid,))[0]
    be, bl = p["birth_earliest"], p["birth_latest"]
    birth = f"{be.year}年{be.month}月{be.day}日" if be and be == bl else re.sub(r"（.*）$", "", p["birth_text"] or "") or None
    if birth and p["birth_estimated"]:
        birth += "（推定）"
    age = None if not (be and bl) else f"{at(be)}歳" if at(be) == at(bl) else f"{at(bl)}〜{at(be)}歳"
    fs = [f["source_id"] for f in db.q("""select source_id from pub.fact_source where target_table='person' and target_id=%s
                                          and target_column='birth' order by id""", (pid,))]
    elections = {e["id"]: e for e in db.q("select * from pub.election")}
    lic = {(l["schema_name"], l["table_name"], l["column_name"]): l["license_note"] for l in db.q("select * from pub.column_license")}
    occ = db.q("select * from pub.occupation_claim where person_id=%s order by coalesce(stated_earliest, stated_latest), id", (pid,))
    out = {
        "meta": {"schema": "yotei_page/v1", "id": pid, "as_of": as_of.isoformat()},
        "person": {"id": pid, "name": p["display_name"], "kana": p["display_kana"], "announced_name": c["announced_name"], "birth_text": birth, "age_text": age,
                   "birth_source_ids": (S(*fs) or S(p["source_id"])) if birth else []},
        "election2027": election2027_of(db, pid, S), "occupations": occupations_of(occ, S), "career": career_of(db, pid, S), "media": media_of(db, pid, S),
        "elections": [{"id": x["election_id"], "name": elections[x["election_id"]]["name"], "vote_date": iso(elections[x["election_id"]]["vote_date"]),
                       "party": x["filed_party"], "incumbency": x["incumbency"], "votes": num(x["votes"]), "rank": x["rank"], "result": x["result"], "source_ids": S(x["source_id"])}
                      for x in db.q("select * from pub.candidacy where person_id=%s order by election_id desc", (pid,))],
        "pledges": pledges_of(db, pid, elections, lic, S),
    }
    council = council_of(db, pid, remarks_dir, S)
    if council:   # 議員だったことの無い人には何も足さない
        out["council"] = council
    out["sources"] = source_rows(db, used)
    return out


def build(db: DB, pid: str, as_of: date | None, remarks_dir: Path):
    used = set()  # このページで使った出典

    def S(*ids):
        out = []
        for i in ids:
            if i and i not in out:
                out.append(i)
                used.add(i)
        return out

    # ---------------------------------------------------------------- 人
    ov = db.q("select * from pub.v_person_overview where person_id=%s", (pid,))[0]
    person = db.q("select * from pub.person where id=%s", (pid,))[0]
    chk = db.q("select * from pub.v_term_count_check where person_id=%s", (pid,))[0]
    fs_person = db.q("select * from pub.fact_source where target_table='person' and target_id=%s order by id", (pid,))
    if as_of is None:  # 基準日は build.py が site.config.json の as_of から渡す（人ごとに別の日を使わない）
        raise ValueError("as_of（基準日）が無い")
    bd = person["birth_earliest"] if person["birth_earliest"] == person["birth_latest"] else None
    def age_at(b):
        return as_of.year - b.year - ((as_of.month, as_of.day) < (b.month, b.day))
    age = age_at(bd) if bd else None
    # 生年月日が「1981年」「1985年12月」のように幅でしか分からない時は、年齢も幅で出す（推測で1つに決めない）
    age_range = None
    if bd is None and person["birth_earliest"] and person["birth_latest"]:
        lo, hi = age_at(person["birth_latest"]), age_at(person["birth_earliest"])
        age_range = {"min": lo, "max": hi, "birth_text": person["birth_text"]}

    # 生年月日の表示：日まで分かる → 「1982年5月22日」、幅 → birth_text（無ければ日付の幅から）、無い → None（画面で「未確認」）
    def ja(d):
        return f"{d.year}年{d.month}月{d.day}日"
    be, bl = person["birth_earliest"], person["birth_latest"]
    if bd:
        birth_text = ja(bd)
    elif person["birth_text"]:
        birth_text = person["birth_text"]
    elif be and bl:
        birth_text = f"{ja(be)}〜{ja(bl)}"
    elif be or bl:
        birth_text = f"{ja(be)} 以降" if be else f"{ja(bl)} 以前"
    else:
        birth_text = None
    if birth_text and person["birth_estimated"] and "推定" not in birth_text:
        birth_text += "（推定）"
    # 生年月日を、本人が書いた日付と年齢などから論理的に確定した時（12/20 B22。fact_source の birth・根拠 で注に「論理的に確定」）：
    # その根拠を出典の先頭に、確定の事情（person.birth_text の括弧の中）を年齢のバルーンに出す。ほかの人の出典の並びは変えない
    birth_fs = [f for f in fs_person if f["target_column"] == "birth"]
    confirmed = [f["source_id"] for f in birth_fs if f["role"] == "根拠" and "論理的に確定" in (f["note"] or "")] if bd else []
    birth_ids = ([*confirmed, person["source_id"], *[f["source_id"] for f in birth_fs]] if confirmed
                 else [person["source_id"], *[f["source_id"] for f in birth_fs]])
    m_basis = re.search(r"（([^（）]*確定[^（）]*)）$", person["birth_text"] or "") if confirmed else None
    birth_basis = m_basis.group(1) if m_basis else None

    terms = db.q("select * from pub.term where person_id=%s order by start_earliest", (pid,))
    cur_term = next((t for t in terms if t["is_ongoing"]), terms[-1])
    fs_term = db.q("select * from pub.fact_source where target_table='term' and target_id = any(%s) order by id",
                   ([t["id"] for t in terms],))

    # 議席の移り変わり：§14 #15（seat の表）が入るまでは、term の note の「8番（2019-05-28〜…）」を読む
    seat_hist = []
    for t in terms:
        for m in re.finditer(r"(\d+)番（(\d{4}-\d\d-\d\d)〜([^）]*)）", t["note"] or ""):
            seat_hist.append({"seat": int(m.group(1)), "from": m.group(2), "to": m.group(3) or None})
    seat_src = S(*[f["source_id"] for f in fs_term if f["target_column"] == "seat_number"])

    elections = {e["id"]: e for e in db.q("select * from pub.election")}
    nxt = [e for e in elections.values() if e["status"] == "予定" and e["office"] == "区議会議員"]   # 同じ日の区長選（E2027K）は議員の次の選挙にしない（12/18 B15）
    nxt = sorted(nxt, key=lambda e: e["vote_date"])[0] if nxt else None

    cur_aff = db.q("select * from pub.v_current_affiliation where person_id=%s", (pid,))
    cur_faction = next((a for a in cur_aff if a["org_kind"] == "会派"), None)

    affs, roles_by_aff, fs_aff, fs_role = affiliations_of(db, pid)

    rs = []
    if cur_faction:
        rs = [r for r in roles_by_aff[cur_faction["affiliation_id"]] if r["is_ongoing"]]

    occ = db.q("""select * from pub.occupation_claim where person_id=%s
                  order by coalesce(stated_earliest, stated_latest), id""", (pid,))
    card_occ = next((o for o in occ if o["use_for_card"]), None)
    cands = db.q("select * from pub.candidacy where person_id=%s order by election_id", (pid,))
    last_c = cands[-1]

    photo = db.q("select * from site.v_person_photo where person_id=%s", (pid,))

    # 次の選挙への本人の表明（12/20 B21。pub.candidacy_intent。政党の発表・立候補の届出とは別）。撤回したものは出さない
    intents = db.q("""select ci.*, e.office, e.vote_date from pub.candidacy_intent ci join pub.election e on e.id = ci.election_id
                      where ci.person_id=%s and ci.status='表明' order by ci.stated_earliest, ci.id""", (pid,))
    fs_intent = defaultdict(list)
    for f in db.q("""select target_id, source_id, role, note from pub.fact_source
                     where target_table='candidacy_intent' and target_id = any(%s) order by id""", ([i["id"] for i in intents],)):
        fs_intent[f["target_id"]].append(f)

    out = {
        "meta": {
            "schema": "person_page/v1",
            "id": pid,
            "as_of": as_of.isoformat(),
            "generated_from": "DB chuo_kugikai（pub の表・ビュー、site.v_pledge_text・site.v_person_photo）",
        },
        "person": {
            "id": pid,
            "name": ov["display_name"],
            "name_kana": ov["display_kana"],
            "birth_date": iso(bd),
            "birth_source_ids": S(*birth_ids),
            "birth_basis": birth_basis,
            "age": age,
            "age_range": age_range,
            "birth_text": birth_text,
            "status": "現職" if ov["is_incumbent"] else ("元職" if ov["has_served"] else None),
            "body": "中央区議会議員",
            "term_count": {
                "official": ov["official_term_count"], "as_of": iso(ov["official_term_count_as_of"]),
                "counted": chk["times_elected_counted"], "check": chk["check_result"],
                "source_ids": S(*[f["source_id"] for f in fs_person if f["target_column"] == "official_term_count"]) or S(person["source_id"]),
            },
            "seat": {"current": ov["seat_number"], "history": seat_hist, "source_ids": seat_src},
            "term": {
                "start": when_text(cur_term["start_earliest"], cur_term["start_latest"], cur_term["start_text"]),
                "start_date": iso(cur_term["start_earliest"]),
                "end_text": when_text(cur_term["end_earliest"], cur_term["end_latest"], cur_term["end_text"]),
                "ongoing": cur_term["is_ongoing"],
                "source_ids": S(cur_term["source_id"]),
            },
            "next_election": ({"id": nxt["id"], "notice_date": iso(nxt["notice_date"]), "vote_date": iso(nxt["vote_date"]),
                               "status": nxt["status"], "source_ids": S(nxt["source_id"])} if nxt else None),
            "intents": [{
                "election": i["election_id"], "office": i["office"], "vote_date": iso(i["vote_date"]), "intent": i["intent"],
                "stated_earliest": iso(i["stated_earliest"]), "stated_latest": iso(i["stated_latest"]), "stated_text": i["stated_text"],
                "summary": i["summary"], "note": i["note"],
                "source_ids": S(i["source_id"], *[f["source_id"] for f in fs_intent[i["id"]]]),
            } for i in intents],
            "faction": ({"name": cur_faction["org_name"], "short_name": cur_faction["org_short_name"],
                         "role": "・".join(r["title"] for r in rs) or None,
                         "source_ids": S(cur_faction["source_id"], *[r["source_id"] for r in rs])}
                        if cur_faction else None),
            "registered_party": {"label": last_c["filed_party"], "election": last_c["election_id"], "source_ids": S(last_c["source_id"])},
            "card_occupation": ({"main": card_occ["main_short"], "side": card_occ["side_short"],
                                 "where": card_occ["where_detail"], "source_ids": S(card_occ["source_id"])} if card_occ else None),
            "photo": ({"url": photo[0]["photo_url"], "credit": photo[0]["credit"]} if photo else None),
        },
    }

    # ---------------------------------------------------------------- 連絡先
    out["contacts"] = [{
        "kind": c["kind"], "value": c["value"], "published_by": c["published_by"], "as_of": iso(c["as_of"]),
        "source_ids": S(c["source_id"]),
    } for c in db.q("select * from pub.contact where person_id=%s order by id", (pid,))]

    # ---------------------------------------------------------------- Web・SNS
    out["media"] = media_of(db, pid, S)

    # ---------------------------------------------------------------- 経歴
    out["career"] = career_of(db, pid, S)

    # ---------------------------------------------------------------- 会派・党籍
    def fs_for(aid):
        return [f for f in fs_aff if f["target_id"] == aid]

    out["factions"] = factions_of(affs, roles_by_aff, fs_aff, fs_role, S)

    parties = []
    for a in affs:
        if a["org_kind"] != "政党":
            continue
        facts = []
        for f in fs_for(a["id"]):
            x = is_x_source(f)
            facts.append({"role": f["role"], "text": None if x else f["note"], "x_post": x, "source_ids": S(f["source_id"])})
        order = {"根拠": 0, "反証": 1, "補足": 2}
        facts.sort(key=lambda f: order.get(f["role"], 9))
        parties.append({
            "name": a["org_name"], "basis": a["basis"], "certainty": a["certainty"],
            "start": when_text(a["start_earliest"], a["start_latest"], a["start_text"]),
            "status": next((c["status_text"] for c in cur_aff if c["affiliation_id"] == a["id"]), None),
            # 終わった党籍は終わりの時期を出す（前は「現在：未確認」と出ていた。12/28 B40）
            "end": when_text(a["end_earliest"], a["end_latest"], a["end_text"]) if a["is_ongoing"] is False else None,
            "roles": [{"title": r["title"],
                       "start": when_text(r["start_earliest"], r["start_latest"], r["start_text"]),
                       "end": None if r["is_ongoing"] else when_text(r["end_earliest"], r["end_latest"], r["end_text"]),
                       "source_ids": S(r["source_id"], *fs_role[r["id"]])} for r in roles_by_aff[a["id"]]],
            "facts": facts, "source_ids": S(a["source_id"]),
        })
    out["parties"] = parties

    out["occupations"] = occupations_of(occ, S)

    # ---------------------------------------------------------------- 委員会・質問・質疑・賛否・政務活動費（予定者のページと同じ組み立て）
    term_start = cur_term["start_earliest"]
    out.update(council_records(db, pid, terms, cur_term, term_start, affs, remarks_dir, S))

    # ---------------------------------------------------------------- 処分
    sanc = []
    for s in db.q("""select sa.*, d.vote_text, d.source_id d_source_id from pub.sanction sa left join pub.decision d on d.id=sa.decision_id
                     where sa.person_id=%s order by decided_on""", (pid,)):
        fss = db.q("""select fs.*, s.publisher, s.url, s.primary_kind from pub.fact_source fs join pub.source s on s.id=fs.source_id
                      where fs.target_table='sanction' and fs.target_id=%s order by fs.role, fs.id""", (s["id"],))
        sanc.append({
            "date": iso(s["decided_on"]), "kind": s["kind"], "kind_detail": s["kind_detail"], "reason": s["reason_summary"],
            "vote_text": s["vote_text"], "decision_source_ids": S(s["d_source_id"] or s["source_id"]),
            "sources": [{"role": f["role"], "note": None if is_x_source(f) else f["note"], "source_ids": S(f["source_id"])} for f in fss],
        })
    out["sanctions"] = sanc

    # ---------------------------------------------------------------- 活動（今の版の判定 RV0010〈暫定版 第8版。12/28 B39 来訪・面会などと、行われている最中の本人の発信がある行事を数える〉。前は RV0009〈第7版。12/24 B33 講演・勉強会・視察・ボランティア・町を歩いて回る活動を数える〉。前は RV0008〈第6版。12/18 B17 家族として出た行事・家族の用事は数えない〉。前は RV0007〈第5版。12/18 B13 催し・集まりに出向いたこと自体を数える〉。前は RV0006〈第4版。12/18 B12 招かれた催し・観覧としての来場〉。前は RV0005〈第3版。12/16 R49 議長の公務〉・RV0004〈第2版〉・RV0002）
    RV = "RV0010"
    rv = db.q("select rv.*, r.name rubric_name from pub.rubric_version rv join pub.rubric r on r.id=rv.rubric_id where rv.id=%s", (RV,))[0]
    counts = db.q("select * from pub.v_activity_count where person_id=%s and rubric_version_id=%s", (pid, RV))
    years = sorted({c["year"] for c in counts})
    tab = defaultdict(Counter)
    for c in counts:
        tab[(c["verdict"], c["kind"])][c["year"]] += c["n"]
    # 計の多い順。計が同じ種類は種類の名前の順（12/15 MERGE_REPORT §36-4：同点の並びが作るたびに変わっていた）
    kinds_counted = sorted({k for (v, k) in tab if v == "数える"},
                           key=lambda k: (-sum(tab[("数える", k)].values()), k))
    verdict_order = ["数える", "保留", "数えない", "参考（公務）", "参考（本業）"]
    by_verdict = defaultdict(Counter)
    for c in counts:
        by_verdict[c["verdict"]][c["year"]] += c["n"]

    acts = db.q("""select a.*, j.verdict, j.reason, s.publisher src_publisher, s.url src_url
                   from pub.activity_judgment j join pub.activity a on a.id=j.activity_id join pub.source s on s.id=a.source_id
                   where j.person_id=%s and j.rubric_version_id=%s
                   order by coalesce(a.start_earliest, a.start_latest), a.id""", (pid, RV))
    # 活動の要約：人 × 活動に 1 つ（順は pub.v_activity_summary_candidate。参加・実施の様子が分かる報告を優先し、その中で早いもの）。題の繰り返しだけの物は次の候補に替え、無ければ出さない
    sum_by_act = defaultdict(list)
    for r in db.q("select activity_id, summary, is_alternative from pub.v_activity_summary_candidate where person_id=%s order by activity_id, rank_no", (pid,)):
        sum_by_act[r["activity_id"]].append((r["summary"], r["is_alternative"]))
    reps_by_act = defaultdict(list)
    for r in db.q("""select ar.activity_id, ar.source_id, ar.media_account_id, s.publisher, s.url from pub.activity_report ar
                     join pub.source s on s.id=ar.source_id where ar.person_id=%s order by ar.posted_on, ar.id""", (pid,)):
        reps_by_act[r["activity_id"]].append(r)

    def act_item(a):
        reps_ = reps_by_act.get(a["id"], [])
        srcs = S(a["source_id"], *[r["source_id"] for r in reps_])
        from_x = is_x_source({"publisher": a["src_publisher"], "url": a["src_url"]}) or any(is_x_source(r) for r in reps_)
        return {
            "id": a["id"], "date": when_text(a["start_earliest"], a["start_latest"], None),
            "date_note": a["start_text"] if (a["start_text"] and not from_x) else None,
            "kind": kind_label(a["kind"]), "title": a["title"],
            # 本業（出張寿司）の場所は、お客さんの家などが入るので出さない
            "place": None if a["verdict"] == "参考（本業）" else a["place"],
            # 要約も同じ理由で、本業のものは出さない。文は本サイトの言い換えで、投稿の本文ではない
            "summary": None if a["verdict"] == "参考（本業）" else activity_summary(a["title"], a["place"], pick_summary(a["title"], a["place"], sum_by_act.get(a["id"]))),
            "verdict": a["verdict"],
            # 判定の理由は公開用の文に書き直してある（投稿の文は引かない）。X が出典の活動にも出す
            "reason": a["reason"],
            "from_x": from_x, "source_ids": srcs[:4], "more_sources": max(0, len(srcs) - 4),
        }

    colls = db.q("""select mc.*, ma.platform, ma.url acc_url from pub.media_collection mc join pub.media_account ma on ma.id=mc.media_account_id
                    where ma.person_id=%s order by ma.id, mc.from_date""", (pid,))
    out["activity"] = {
        "rubric": {"id": rv["id"], "name": rv["rubric_name"], "version": rv["version"], "status": rv["status"],
                   "lines": [l for l in rv["body"].splitlines() if l.strip()],
                   # 画面に出す版の名前（列の値 v0.1-draft は出さない）。本文の最初の見出しの（…）から取る
                   "label": (re.search(r"（([^）]*)）\s*$", rv["body"].splitlines()[0]) or [None, rv["version"]])[1]},
        "provisional": True,
        "years": years,
        "rows": [{"kind": kind_label(k), "counts": [tab[("数える", k)].get(y, 0) for y in years]} for k in kinds_counted],
        "verdict_rows": [{"verdict": v, "counts": [by_verdict[v].get(y, 0) for y in years]} for v in verdict_order if v in by_verdict],
        "total_counted": sum(by_verdict["数える"].values()),
        "total_judged": len(acts),
        "collections": [{
            "media": PLATFORM.get(c["platform"], c["platform"]), "url": c["acc_url"],
            "from": iso(c["from_date"]), "to": iso(c["to_date"]), "completeness": COMPLETENESS_LABEL.get(c["completeness"], c["completeness"]),
            "source_ids": S(c["source_id"]),
        } for c in colls],
        "items_counted": [act_item(a) for a in acts if a["verdict"] == "数える"],
        "items_other": [act_item(a) for a in acts if a["verdict"] != "数える"],
    }

    # ---------------------------------------------------------------- 公約（site.v_pledge_text の原文のまま）
    lic = {(l["schema_name"], l["table_name"], l["column_name"]): l["license_note"] for l in db.q("select * from pub.column_license")}

    out["pledges"] = pledges_of(db, pid, elections, lic, S)
    # 2027年の選挙：政党の発表・本人の表明を探した結果・いま公開している政策（12/28 B41）
    out["election2027"] = election2027_of(db, pid, S)

    # ---------------------------------------------------------------- 選挙
    summ = {e["election_id"]: e for e in db.q("select * from pub.v_election_summary")}
    ends = db.q("select e.*, o.name org_name from pub.endorsement e left join pub.org o on o.id=e.org_id where candidacy_id = any(%s) order by e.id",
                ([c["id"] for c in cands],))
    out["elections"] = {
        "rows": [{
            "election": c["election_id"], "name": elections[c["election_id"]]["name"],
            "vote_date": iso(elections[c["election_id"]]["vote_date"]),
            "filed_party": c["filed_party"], "filed_occupation": c["filed_occupation"], "incumbency": c["incumbency"],
            "age": c["age"], "votes": num(c["votes"]), "vote_share_pct": num(c["vote_share_pct"]),
            "vote_share_derived": c["vote_share_derived"], "rank": c["rank"], "result": c["result"],
            "endorsements": [{"kind": e["kind"], "by": e["org_name"] or e["endorser_name"], "source_ids": S(e["source_id"])}
                             for e in ends if e["candidacy_id"] == c["id"]],
            "source_ids": S(c["source_id"]),
            "context": {
                "seats": summ[c["election_id"]]["seats"], "candidates": summ[c["election_id"]]["candidates"],
                "turnout_pct": num(elections[c["election_id"]]["turnout_pct"]),
                "lowest_winner_votes": num(summ[c["election_id"]]["lowest_winner_votes"]),
                "runner_up_votes": num(summ[c["election_id"]]["runner_up_votes"]),
                "source_ids": S(elections[c["election_id"]]["source_id"]),
            },
        } for c in reversed(cands)],
        "next": out["person"]["next_election"],
    }

    # ---------------------------------------------------------------- 請願（紹介議員。12/15）
    # 会議録で紹介議員として言及された請願（議事の流れによるものを含む）。紹介議員を取り消した記録（status 取消し）は出さない・数えない。
    # 任期の区分は請願の受理日の任期（区議会の一覧の区切り）：今の任期 R05・前の任期 R01・それより前 H23・H27
    out["petitions"] = petitions_of(db, pid, terms, S)

    # ---------------------------------------------------------------- まだ分かっていないこと・訂正
    out["open_items"] = [{"id": o["id"], "question": o["question"], "reason": o["reason"], "opened_on": iso(o["opened_on"])}
                         for o in db.q("select * from pub.open_item where person_id=%s and status='未解決' order by id", (pid,))]
    out["corrections"] = [{"date": iso(c["corrected_at"]), "table": c["target_table"], "reason": c["reason"]}
                          for c in db.q("select * from pub.correction where target_table='person' and target_id=%s order by corrected_at, id", (pid,))]   # その議員だけの訂正。全体の一覧は about（12/28 B41）
    out["licenses"] = {
        "speech_remark": lic.get(("pub", "speech_remark", "text")),
        "speech_topic": lic.get(("pub", "speech_topic", "topic")),
        "decision_vote_text": lic.get(("pub", "decision", "vote_text")),
        "bill_summary": lic.get(("pub", "bill", "summary")),
    }

    # ---------------------------------------------------------------- 出典（このページで使ったものだけ）
    out["sources"] = source_rows(db, used)
    return out
