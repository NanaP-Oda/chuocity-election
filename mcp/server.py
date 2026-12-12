"""中央区議会の情報 MCP サーバー（読むだけ）。design/07 §3-4

- 公開用 SQLite（db/export_sqlite.py が作る）を読み取り専用で開く（mode=ro&immutable=1）。書き込みの道具は無い
- Streamable HTTP で /mcp に出す（状態を持たない・JSON で返す。Firebase Hosting の rewrite を通るように）
- 認証なし（運営者 12/9 22:48）。代わりに使いすぎ・重い問い合わせへの備え：
    件数の上限（1 回 50 件まで）・ページ送りの上限・入力の長さの上限・問い合わせの時間の上限（打ち切り）・
    同時に動かす問い合わせの数の上限・レスポンスの大きさの上限・リクエストの大きさの上限
- 全部の答えに、出典（sources の URL）と注記（notice）を付ける
- SQL は必ずプレースホルダ。表・列の名前を入力から作らない

環境変数
  DB_PATH                公開用 SQLite（既定 /app/data/public.sqlite）
  PORT                   待ち受けの番号（Cloud Run が渡す。既定 8080）
  HOST                   待ち受けるアドレス（既定 0.0.0.0。手元で試す時は 127.0.0.1）
  SITE_URL               サイトのアドレス（注記の訂正窓口に出す。既定 https://chuocity-election.web.app）
  QUERY_TIMEOUT_S        1 回の問い合わせの時間の上限（秒。既定 3）
  MAX_RESPONSE_BYTES     1 回の答えの大きさの上限（バイト。既定 200000）
  MAX_CONCURRENT_QUERIES 同時に動かす問い合わせの数（1 台あたり。既定 4）
"""
from __future__ import annotations

import json
import os
import re
import sqlite3
import threading
import time
from pathlib import Path
from typing import Annotated, Any, Literal

from pydantic import Field

from mcp.server.mcpserver import MCPServer
from mcp.server.mcpserver.exceptions import ToolError
from mcp.server.transport_security import TransportSecuritySettings
from mcp_types import ToolAnnotations

DB_PATH = Path(os.environ.get("DB_PATH", "/app/data/public.sqlite"))
SITE_URL = os.environ.get("SITE_URL", "https://chuocity-election.web.app").rstrip("/")
OPERATOR = "NanaP Oda"
QUERY_TIMEOUT_S = float(os.environ.get("QUERY_TIMEOUT_S", "3"))
MAX_RESPONSE_BYTES = int(os.environ.get("MAX_RESPONSE_BYTES", "200000"))
MAX_CONCURRENT_QUERIES = int(os.environ.get("MAX_CONCURRENT_QUERIES", "4"))
MAX_REQUEST_BODY_BYTES = 64 * 1024
MAX_LIMIT = 50
MAX_OFFSET = 5000
MAX_QUERY_CHARS = 50
MAX_TERMS = 5
MAX_SOURCES = 60
SNIPPET_CHARS = 120

# サイトの「ご利用にあたって」（ui/site_v1/src/components/Disclaimer.js）と同じ中身にする。サイトの文を変えたらここも合わせる
NOTICE = (
    "本データは、2027年4月執行予定の中央区長選挙・中央区議会議員選挙に向けて、"
    f"中央区在住の運営者（{OPERATOR}）が投票先を判断するため AI で収集した公開情報です。"
    "情報は収集中であり、順次更新します。"
    "AI による収集のため、個々の内容は検証していません。利用の際は出典（sources の URL）で確認してください。"
    "誤りは判明次第、またはご指摘を受け次第、訂正します。"
    "掲載にあたり、議員本人の許諾・確認は得ていません。"
    "本データは、特定の候補者・政党の支援を目的とするものではありません。"
    "ただし、運営者は X・note 等で特定の候補者を支援することがあります。"
    "運営者は、チームみらいのレギュラー党員です。"
    "分野・テーマの分類と「導出」の値は、運営者が付与・算出したものです。"
    f"詳しくは {SITE_URL} の「このサイトについて」をご覧ください。"
)
NOTE_SPEECH = ("会議録の発言は各発言者の著作物であり、著作権法第40条第1項により利用しています。原文のまま切り出しています。"
               "出典は中央区議会ホームページの会議録（minutes_url）です。前後の文脈は会議録で確認してください。")
NOTE_VOTE = ("議案への賛否は区議会が会派単位でのみ公表しているため、議員個人の賛否は大半が導出値です。"
             "basis が「導出」の賛否は、会派の賛否・全会一致・会議録の出欠から算出した値であり、本人の記録ではありません。"
             "引用する際は「導出値」と明記してください。表示用の文は display_text です。")
NOTE_PLEDGE = ("公約の原文（where の text）は、各候補者の著作物です。選挙公報等の記載を原文のまま掲載しています（要約・改変はしていません。"
               "抜粋の場合は is_excerpt が true です）。本サイトのデータのライセンスは及びません。原文の確認は where の出典（URL・文書内の番号・ページ）で行ってください。"
               "本人から削除の申し出があった項目は、原文を返さず出典のみを返します。"
               "category_major・category は公約の文書の見出し（原文のまま）です。"
               "field（分野）・theme（テーマ）は運営者が付与した分類で、複数あるときは「;」で区切っています。"
               "分類の材料は項目の原文だけで、全議員に同じ基準を適用しています。公約の達成度の評価は行っていません。")

ID_RE = {
    "person": re.compile(r"P[0-9]{4,6}"),
    "bill": re.compile(r"B[0-9]{6,8}"),
    "speech": re.compile(r"SP[0-9]{6,8}"),
    "election": re.compile(r"E[0-9]{4}(B[0-9]{1,2})?"),
}
BOOL_FIELDS = {"is_ongoing", "is_incumbent", "has_served", "is_unanimous", "is_excerpt", "birth_is_exact",
               "is_personal", "start_estimated", "end_estimated", "on_estimated", "decided_estimated", "in_kouhou",
               "vote_share_derived", "published_estimated"}

_local = threading.local()
_gate = threading.BoundedSemaphore(MAX_CONCURRENT_QUERIES)
_meta: dict[str, str] | None = None


# ---------------------------------------------------------------------------
# DB
# ---------------------------------------------------------------------------
def _conn() -> sqlite3.Connection:
    c = getattr(_local, "conn", None)
    if c is None:
        if not DB_PATH.is_file():
            raise ToolError("データのファイルが見つかりません（サーバーの設定の誤りです）")
        c = sqlite3.connect(f"{DB_PATH.resolve().as_uri()}?mode=ro&immutable=1", uri=True, check_same_thread=False)
        c.row_factory = sqlite3.Row
        c.execute("PRAGMA query_only = ON")
        _local.conn = c
    return c


class _Query:
    """問い合わせ 1 回分：同時実行の数と時間の上限を守る"""

    def __enter__(self) -> sqlite3.Connection:
        if not _gate.acquire(timeout=QUERY_TIMEOUT_S):
            raise ToolError("混み合っています。しばらく待ってから再度お試しください。")
        c = _conn()
        deadline = time.monotonic() + QUERY_TIMEOUT_S
        c.set_progress_handler(lambda: 1 if time.monotonic() > deadline else 0, 2000)
        self.c = c
        return c

    def __exit__(self, et, ev, tb):
        self.c.set_progress_handler(None, 0)
        _gate.release()
        if isinstance(ev, sqlite3.OperationalError) and "interrupt" in str(ev):
            raise ToolError(f"処理が {QUERY_TIMEOUT_S:g} 秒を超えたため中止しました。条件を絞り込んでください。") from ev
        if isinstance(ev, sqlite3.Error):
            raise ToolError("データの読み出しに失敗しました。") from ev
        return False


def rows(c: sqlite3.Connection, sql: str, args: tuple | list = ()) -> list[dict]:
    out = []
    for r in c.execute(sql, tuple(args)).fetchall():
        d = dict(r)
        for k in BOOL_FIELDS & d.keys():
            if d[k] is not None:
                d[k] = bool(d[k])
        out.append(d)
    return out


def meta() -> dict[str, str]:
    global _meta
    if _meta is None:
        with _Query() as c:
            _meta = {r["key"]: r["value"] for r in c.execute("SELECT key, value FROM _meta_build")}
    return _meta


# ---------------------------------------------------------------------------
# 入力
# ---------------------------------------------------------------------------
def check_id(kind: str, v: str) -> str:
    v = (v or "").strip()
    if not ID_RE[kind].fullmatch(v):
        raise ToolError(f"{kind} の ID の形式が正しくありません: {v[:20]!r}")
    return v


def clean_text(v: str | None, name: str = "query") -> str:
    v = re.sub(r"\s+", " ", (v or "")).strip()
    if len(v) > MAX_QUERY_CHARS:
        raise ToolError(f"{name} は {MAX_QUERY_CHARS} 文字以内で入力してください")
    return v


def terms(q: str) -> list[str]:
    ts = [t for t in q.split(" ") if t]
    if len(ts) > MAX_TERMS:
        raise ToolError(f"検索語は {MAX_TERMS} 個以内で入力してください")
    return ts


def like(t: str) -> str:
    """LIKE の % _ \\ を文字として扱う（ESCAPE '\\' と組で使う）"""
    return "%" + t.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"


def check_date(v: str | None, name: str) -> str | None:
    if not v:
        return None
    if not re.fullmatch(r"[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?", v):
        raise ToolError(f"{name} は YYYY-MM-DD（または YYYY、YYYY-MM）の形式で入力してください")
    return v


Limit = Annotated[int, Field(ge=1, le=MAX_LIMIT, description=f"1 回に返す件数（1〜{MAX_LIMIT}）")]
Offset = Annotated[int, Field(ge=0, le=MAX_OFFSET, description="読み飛ばす件数（ページ送り。前の応答の paging.next_offset）")]
Query = Annotated[str, Field(max_length=MAX_QUERY_CHARS, description=f"検索語（{MAX_QUERY_CHARS} 文字まで。空白で区切ると全部を含むもの）")]


# ---------------------------------------------------------------------------
# 答えの形
# ---------------------------------------------------------------------------
def span(r: dict, p: str) -> str | None:
    """〔幅〕の日付を 1 つの文にする（start_earliest / start_latest / start_text → 「2019-05-01」「2021-05-01〜2021-05-14」）"""
    e, l, t = r.pop(f"{p}_earliest", None), r.pop(f"{p}_latest", None), r.pop(f"{p}_text", None)
    r.pop(f"{p}_estimated", None)
    core = e if (e and e == l) else (f"{e}〜{l}" if e and l else (f"{e} 以降" if e else (f"{l} 以前" if l else None)))
    if t and core:
        return f"{core}（{t}）"
    return core or t


def paging(limit: int, offset: int, returned: int, total: int | None) -> dict:
    more = (offset + returned < total) if total is not None else returned == limit
    return {"limit": limit, "offset": offset, "returned": returned, "total": total,
            "next_offset": (offset + returned) if more and offset + returned <= MAX_OFFSET else None}


def collect_source_ids(x: Any, acc: set[str]) -> None:
    if isinstance(x, dict):
        for k, v in x.items():
            if k == "source_id" and isinstance(v, str):
                acc.add(v)
            else:
                collect_source_ids(v, acc)
    elif isinstance(x, list):
        for v in x:
            collect_source_ids(v, acc)


def size(x: Any) -> int:
    return len(json.dumps(x, ensure_ascii=False, default=str).encode("utf-8"))


def respond(body: dict, notes: list[str] | None = None) -> dict:
    """注記・出典・版を付け、大きさの上限に収める（長い一覧の後ろから削る）"""
    ids: set[str] = set()
    collect_source_ids(body, ids)
    srcs: list[dict] = []
    if ids:
        with _Query() as c:
            ordered = sorted(ids)[:MAX_SOURCES]
            srcs = rows(c, f"SELECT id AS source_id, title, publisher, url, archive_url, retrieved_on FROM source "
                           f"WHERE id IN ({','.join('?' * len(ordered))}) ORDER BY id", ordered)
    m = meta()
    out = {"notice": NOTICE, "notes": notes or [], "operator": OPERATOR, "site": SITE_URL,
           "data_version": m.get("data_version"), "data_built_at": m.get("built_at"), **body,
           "sources": srcs}
    if len(ids) > MAX_SOURCES:
        out["notes"].append(f"出典が多いため、最初の {MAX_SOURCES} 件のみ掲載しています。各行の source_id で参照できます。")
    trimmed = []
    while size(out) > MAX_RESPONSE_BYTES:
        # ページ送りのある一覧（items）を先に、無ければいちばん長い一覧（上の段か、1 段下）の最後を削る
        best = ("items", out["items"]) if out.get("paging") and out.get("items") else None
        for k, v in ([] if best else out.items()):
            if isinstance(v, list) and k not in ("notes",) and (best is None or len(v) > len(best[1])):
                best = (k, v)
            if isinstance(v, dict):
                for k2, v2 in v.items():
                    if isinstance(v2, list) and (best is None or len(v2) > len(best[1])):
                        best = (f"{k}.{k2}", v2)
        if not best or not best[1]:
            break
        best[1].pop()
        trimmed.append(best[0])
    if trimmed:
        out["truncated"] = {"reason": f"応答が大きいため、{MAX_RESPONSE_BYTES:,} バイトに収まるよう一覧の末尾を省略しました",
                            "trimmed_lists": sorted(set(trimmed)),
                            "hint": "limit を小さくするか、条件を絞り込んでください"}
        if isinstance(out.get("paging"), dict) and "items" in trimmed:
            p = out["paging"]
            p["returned"] = len(out.get("items", []))
            p["next_offset"] = p["offset"] + p["returned"] if p["returned"] else None
    return out


# ---------------------------------------------------------------------------
# サーバー
# ---------------------------------------------------------------------------
INSTRUCTIONS = f"""「中央区長・区議会議員選挙Wiki」の MCP です。東京都中央区の区議会議員・選挙・議案の賛否・会議録の発言・公約と、中央区の統計を参照できます（読み取り専用）。
{NOTICE}
使い方：議員は search_members → get_member。賛否は search_bills → get_bill_votes、議員ごとは get_member_votes。
一般質問・委員会での質疑の件数と一覧は get_member_speeches（先頭に件数の集計。種類・任期で絞り込み）。
会議録は search_speeches（発言の一部と speech_id）→ get_speech（質問と答弁のセット）。公約は get_pledges（項目の原文と出典。原文は候補者の著作物）。
中央区の統計は get_ward_stats（区・都・国の公式統計、出典と時点つき。引数なしで分野と統計の一覧）。比べる際は時点と定義（区分 category・外国人を含むか・出典の表）をそろえてください。
回答を人に伝える際は、出典の URL と「AI で収集したデータであり、個々の内容は検証していない」ことを添えてください。
basis が「導出」の賛否は導出値です。特定の候補者への投票を勧める用途には使わないでください。
議員の発言の数や中身を比べる際は、在職期間（今の任期から議員になった人がいる。get_member の任期で確認）と役職（議長・副議長・委員長などの期間は質疑が少なくなる）によって差が出ることを考慮し、その旨を回答に添えてください。"""

READ_ONLY = ToolAnnotations(readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)

mcp = MCPServer(
    name="chuo-kugikai",
    title="中央区長・区議会議員選挙Wiki",
    description=f"中央区長・区議会議員選挙Wiki：東京都中央区の区議会の公開情報と区の統計を AI で収集したデータを参照する MCP（読み取り専用）。運営：{OPERATOR}",
    instructions=INSTRUCTIONS,
    website_url=SITE_URL,
    version="0.1.0",
)


# 会派は正式名（org.name）で出す。出典ごとの書き方（略称・会議録の表記）は org_alias・label_at_time に残っている。
#   v_person_overview.current_faction は略称で、別の会派（政党）と紛れる（「日本共産党」「中央みらい」など）ので使わない。
#   複数の会派に属す時は「、」でつなぐ（正式名に「・」を含むものがあるため）
CURRENT_FACTION_SQL = """(SELECT group_concat(nm, '、') FROM (
        SELECT ca.org_name AS nm FROM v_current_affiliation ca
         WHERE ca.person_id = {pid} AND ca.org_kind = '会派' AND ca.is_ongoing ORDER BY ca.org_id))"""
# 会派の名前での絞り込み：正式名・略称・別名（出典の書き方）のどれかに部分一致
FACTION_MATCH_SQL = """EXISTS (SELECT 1 FROM v_current_affiliation ca JOIN org o2 ON o2.id = ca.org_id
        WHERE ca.person_id = {pid} AND ca.org_kind = '会派' AND ca.is_ongoing
          AND (o2.name LIKE ? ESCAPE '\\' OR COALESCE(o2.short_name, '') LIKE ? ESCAPE '\\'
               OR EXISTS (SELECT 1 FROM org_alias al WHERE al.org_id = o2.id AND al.alias LIKE ? ESCAPE '\\')))"""


@mcp.tool(annotations=READ_ONLY)
def search_members(
    query: Query = "",
    current_only: Annotated[bool, Field(description="現職の議員（任期中）のみ")] = False,
    faction: Annotated[str, Field(max_length=30, description="現在の会派の名前（部分一致）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議員（と過去の候補者）を名前・かな・会派で検索する。person_id を get_member・get_member_votes・get_pledges に使う"""
    q = clean_text(query).replace(" ", "")
    fac = clean_text(faction, "faction")
    where = ["1 = 1"]
    args: list = []
    if q:
        where.append("""(replace(replace(o.display_name, ' ', ''), '　', '') LIKE ? ESCAPE '\\'
                     OR replace(replace(COALESCE(o.display_kana, ''), ' ', ''), '　', '') LIKE ? ESCAPE '\\'
                     OR EXISTS (SELECT 1 FROM person_name n WHERE n.person_id = o.person_id
                                AND replace(replace(n.name, ' ', ''), '　', '') LIKE ? ESCAPE '\\'))""")
        args += [like(q)] * 3
    if current_only:
        where.append("o.is_incumbent")
    if fac:
        where.append(FACTION_MATCH_SQL.format(pid="o.person_id"))
        args += [like(fac)] * 3
    w = " AND ".join(where)
    with _Query() as c:
        total = c.execute(f"SELECT count(*) FROM v_person_overview o WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT o.person_id, o.display_name, o.display_kana, o.is_incumbent,
                   {CURRENT_FACTION_SQL.format(pid="o.person_id")} AS current_faction, o.seat_number,
                   o.official_term_count, o.official_term_count_as_of, o.candidacies, p.source_id
              FROM v_person_overview o JOIN person p ON p.id = o.person_id
             WHERE {w}
             ORDER BY o.is_incumbent DESC, o.display_kana, o.person_id
             LIMIT ? OFFSET ?""", args + [limit, offset])
    return respond({"items": items, "paging": paging(limit, offset, len(items), total)},
                   ["official_term_count は区議会の議員名簿に記載の当選回数（as_of の日現在）です。"])


@mcp.tool(annotations=READ_ONLY)
def get_member(person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）")]) -> dict[str, Any]:
    """議員 1 人の全体：名前・任期・立候補と得票・会派と党籍・役職・経歴・職業の名乗り・委員会・連絡先（公表分）・発信媒体・未確認事項"""
    pid = check_id("person", person_id)
    with _Query() as c:
        ov = rows(c, "SELECT * FROM v_person_overview WHERE person_id = ?", [pid])
        if not ov:
            raise ToolError(f"該当する議員がありません: {pid}")
        ov[0]["current_faction"] = c.execute(f"SELECT {CURRENT_FACTION_SQL.format(pid='?')}", [pid]).fetchone()[0]
        person = rows(c, "SELECT id AS person_id, display_name, display_kana, birth_earliest, birth_latest, birth_text, "
                         "birth_estimated, source_id, note FROM person WHERE id = ?", [pid])[0]
        person["birth"] = span(person, "birth")
        names = rows(c, "SELECT name, kind, where_seen, source_id FROM person_name WHERE person_id = ? ORDER BY kind, name", [pid])
        terms_ = rows(c, """SELECT t.id AS term_id, e.name AS election, t.start_earliest, t.start_latest, t.start_text,
                                   t.start_estimated, t.end_earliest, t.end_latest, t.end_text, t.end_estimated,
                                   t.is_ongoing, t.end_reason, t.seat_number, t.source_id
                              FROM term t JOIN candidacy ca ON ca.id = t.candidacy_id JOIN election e ON e.id = ca.election_id
                             WHERE t.person_id = ? ORDER BY t.start_earliest""", [pid])
        for r in terms_:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        cands = rows(c, """SELECT ca.id AS candidacy_id, ca.election_id, e.name AS election, e.vote_date, e.status AS election_status,
                                  ca.filed_name, ca.age, ca.filed_gender, ca.filed_occupation, ca.filed_party, ca.incumbency,
                                  ca.votes, ca.vote_share_pct, ca.rank, ca.result, ca.source_id
                             FROM candidacy ca JOIN election e ON e.id = ca.election_id
                            WHERE ca.person_id = ? ORDER BY e.vote_date""", [pid])
        endorse = rows(c, """SELECT en.candidacy_id, en.kind, COALESCE(o.name, en.endorser_name) AS by_whom, en.source_id
                               FROM endorsement en JOIN candidacy ca ON ca.id = en.candidacy_id LEFT JOIN org o ON o.id = en.org_id
                              WHERE ca.person_id = ? ORDER BY en.candidacy_id, en.id""", [pid])
        for ca in cands:
            ca["endorsements"] = [{k: v for k, v in e.items() if k != "candidacy_id"} for e in endorse if e["candidacy_id"] == ca["candidacy_id"]]
        affs = rows(c, """SELECT a.id AS affiliation_id, o.name AS org_name, o.kind AS org_kind, a.start_earliest, a.start_latest,
                                 a.start_text, a.start_estimated, a.end_earliest, a.end_latest, a.end_text, a.end_estimated,
                                 a.is_ongoing, a.basis, a.certainty, a.member_type, a.source_id
                            FROM affiliation a JOIN org o ON o.id = a.org_id
                           WHERE a.person_id = ? ORDER BY o.kind, a.start_earliest""", [pid])
        roles = rows(c, """SELECT r.affiliation_id, r.title, r.start_earliest, r.start_latest, r.start_text, r.start_estimated,
                                  r.end_earliest, r.end_latest, r.end_text, r.end_estimated, r.is_ongoing, r.source_id
                             FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id WHERE a.person_id = ?""", [pid])
        for r in affs + roles:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        for a in affs:
            a["roles"] = [{k: v for k, v in r.items() if k != "affiliation_id"} for r in roles if r["affiliation_id"] == a["affiliation_id"]]
        career = rows(c, """SELECT kind, organization, role, description, start_earliest, start_latest, start_text, start_estimated,
                                   end_earliest, end_latest, end_text, end_estimated, is_ongoing, source_id
                              FROM career WHERE person_id = ? ORDER BY start_earliest, id""", [pid])
        for r in career:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        occ = rows(c, """SELECT main, side, where_kind, where_detail, stated_earliest, stated_latest, stated_text, stated_estimated, source_id
                           FROM occupation_claim WHERE person_id = ? ORDER BY stated_earliest, id""", [pid])
        for r in occ:
            r["stated"] = span(r, "stated")
        comms = rows(c, """SELECT cm.name AS committee, cm.kind, cm.fiscal_year, m.role, m.start_earliest, m.start_latest, m.start_text,
                                  m.start_estimated, m.end_earliest, m.end_latest, m.end_text, m.end_estimated, m.is_ongoing, m.source_id
                             FROM committee_member m JOIN committee cm ON cm.id = m.committee_id
                            WHERE m.person_id = ? ORDER BY m.start_earliest DESC, cm.name""", [pid])
        for r in comms:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        contacts = rows(c, "SELECT kind, value, published_by, as_of, source_id FROM contact WHERE person_id = ? ORDER BY kind", [pid])
        media = rows(c, """SELECT platform, url, handle, display_name, is_personal, state, source_id
                             FROM media_account WHERE person_id = ? ORDER BY platform, url""", [pid])
        counts = {
            "speeches": c.execute(f"SELECT count(*) FROM speech WHERE person_id = ? AND kind NOT IN ({EXCLUDED_SQL})",
                                  [pid, *EXCLUDED_KINDS]).fetchone()[0],
            "pledge_items": c.execute("SELECT count(*) FROM pledge_item pi JOIN candidacy ca ON ca.id = pi.candidacy_id "
                                      "WHERE ca.person_id = ?", [pid]).fetchone()[0],
            "open_items_unresolved": c.execute("SELECT count(*) FROM open_item WHERE person_id = ? AND status = '未解決'", [pid]).fetchone()[0],
        }
        open_items = rows(c, "SELECT id, question, reason FROM open_item WHERE person_id = ? AND status = '未解決' ORDER BY id LIMIT 20", [pid])
        speech_summary = speech_counts(c, pid)
    body = {"member": {**ov[0], **person, "names": names, "terms": terms_, "candidacies": cands, "affiliations": affs,
                       "career": career, "occupation_claims": occ, "committees": comms, "contacts": contacts,
                       "media_accounts": media, "counts": counts, "speech_summary": speech_summary, "open_items": open_items}}
    return respond(body, ["日付を幅でしか特定できないものは「最も早い日〜最も遅い日（元の表記）」で示します。終了日はその日を含みません（任期満了が 4/30 の場合は 5/1）。",
                          "open_items は、公開情報で確認できなかった事項（未確認事項）です。不明な事項は推測で補っていません。",
                          NOTE_SPEECH_COUNT, NOTE_PROCEDURAL,
                          "賛否は get_member_votes、質問・質疑の一覧は get_member_speeches、発言の検索は search_speeches、公約は get_pledges で参照できます。"])


# 一般質問・委員会での質疑の数え方は、サイトの議員のページ（ui/site_v1/tools/person_json.py）と同じにする
#   一般質問：speech.kind が 一般質問・代表質問（本会議）。委員会での質疑：それ以外のすべて（質疑・意見・討論・その他）
#   今の任期：会議の日が今の任期（任期中の任期。無ければ最後の任期）の始まりの日以降。前の任期：それより前のすべて
#   議事進行（動議・資料要求の申し出などの定型の発言。speech.kind＝議事進行。運営者 12/11 14:48）は数えない・一覧に出さない
GENERAL_KINDS = ("一般質問", "代表質問")
EXCLUDED_KINDS = ("議事進行",)
EXCLUDED_SQL = ",".join("?" * len(EXCLUDED_KINDS))
NOTE_PROCEDURAL = "議事進行に関する定型の発言（動議・資料要求の申し出等）は除いています。"
NOTE_SPEECH_COUNT = ("speech_summary の general_questions は本会議の一般質問（代表質問を含む）、committee_speeches は委員会での質疑"
                     "（質疑・意見・討論など）の件数です。this_term は今の任期、before_this_term は今の任期より前のすべて"
                     "（サイトの「前の任期」と同じ数え方）です。会議録から収集済みの分のみを数えています。")
OPENING_CHARS = 100


def term_start_of(c: sqlite3.Connection, pid: str) -> str | None:
    ts = rows(c, "SELECT start_earliest, is_ongoing FROM term WHERE person_id = ? ORDER BY start_earliest", [pid])
    if not ts:
        return None
    cur = next((t for t in ts if t["is_ongoing"]), ts[-1])
    return cur["start_earliest"]


def speech_counts(c: sqlite3.Connection, pid: str) -> dict:
    """一般質問・委員会での質疑の件数（任期ごと）。サイトの議員のページと同じ数え方"""
    start = term_start_of(c, pid)
    allsp = rows(c, "SELECT s.kind, m.held_on FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.person_id = ?", [pid])
    sp = [s for s in allsp if s["kind"] not in EXCLUDED_KINDS]

    def count(items):
        this = sum(1 for s in items if start and s["held_on"] and s["held_on"] >= start)
        return {"total": len(items), "this_term": this if start else None,
                "before_this_term": (len(items) - this) if start else None}

    gq = [s for s in sp if s["kind"] in GENERAL_KINDS]
    cs = [s for s in sp if s["kind"] not in GENERAL_KINDS]
    by_kind: dict[str, int] = {}
    for s in cs:
        by_kind[s["kind"]] = by_kind.get(s["kind"], 0) + 1
    return {"current_term_start": start,
            "general_questions": count(gq),
            "committee_speeches": {**count(cs), "by_kind": by_kind},
            "excluded_procedural": len(allsp) - len(sp)}


@mcp.tool(annotations=READ_ONLY)
def get_member_speeches(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）")],
    kind: Annotated[Literal["すべて", "一般質問", "委員会の質疑"],
                    Field(description="一般質問（本会議。代表質問を含む）・委員会の質疑（質疑・意見・討論など。議事進行の定型の発言は除く）・すべて")] = "すべて",
    period: Annotated[Literal["すべて", "今の任期", "前の任期"],
                      Field(description="今の任期・前の任期（今の任期より前のすべて）・すべて")] = "すべて",
    date_from: Annotated[str, Field(max_length=10, description="この日から（YYYY-MM-DD）")] = "",
    date_to: Annotated[str, Field(max_length=10, description="この日まで（YYYY-MM-DD）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議員 1 人の一般質問・委員会での質疑の一覧（新しい順）。先頭に件数の集計（種類 × 任期）。原文は get_speech で"""
    pid = check_id("person", person_id)
    d0, d1 = check_date(date_from, "date_from"), check_date(date_to, "date_to")
    with _Query() as c:
        if not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
            raise ToolError(f"該当する議員がありません: {pid}")
        summary = speech_counts(c, pid)
        start = summary["current_term_start"]
        where, args = ["s.person_id = ?", f"s.kind NOT IN ({EXCLUDED_SQL})"], [pid, *EXCLUDED_KINDS]
        gk = ",".join("?" * len(GENERAL_KINDS))
        if kind == "一般質問":
            where.append(f"s.kind IN ({gk})")
            args += list(GENERAL_KINDS)
        elif kind == "委員会の質疑":
            where.append(f"s.kind NOT IN ({gk})")
            args += list(GENERAL_KINDS)
        if period != "すべて":
            if not start:
                raise ToolError("この人には任期の記録がないため、period は「すべて」を指定してください")
            where.append("m.held_on >= ?" if period == "今の任期" else "m.held_on < ?")
            args.append(start)
        if d0:
            where.append("m.held_on >= ?")
            args.append(d0)
        if d1:
            where.append("m.held_on <= ?")
            args.append(d1 if len(d1) == 10 else d1 + "-99")
        w = " AND ".join(where)
        frm = "speech s JOIN meeting m ON m.id = s.meeting_id LEFT JOIN org o ON o.id = s.org_id"
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT s.id AS speech_id, m.held_on, m.name AS meeting, s.kind,
                   CASE WHEN s.kind IN ({gk}) THEN '一般質問' ELSE '委員会の質疑' END AS category,
                   COALESCE(o.name, s.org_label_at_time) AS faction_at_time,
                   (SELECT r.text FROM speech_remark r WHERE r.speech_id = s.id ORDER BY r.seq LIMIT 1) AS first_remark,
                   COALESCE(s.minutes_url, m.minutes_url) AS minutes_url, s.summary_url, s.source_id
              FROM {frm}
             WHERE {w}
             ORDER BY m.held_on DESC, s.order_in_day DESC, s.id DESC
             LIMIT ? OFFSET ?""", list(GENERAL_KINDS) + args + [limit, offset])
        ids = [i["speech_id"] for i in items]
        tps = rows(c, f"SELECT speech_id, topic FROM speech_topic WHERE speech_id IN ({','.join('?' * len(ids))}) "
                      "ORDER BY speech_id, seq", ids) if ids else []
    for i in items:
        i["topics"] = [t["topic"] for t in tps if t["speech_id"] == i["speech_id"]]
        t = re.sub(r"\s+", " ", i.pop("first_remark") or "").strip()
        i["opening"] = (t[:OPENING_CHARS] + ("…" if len(t) > OPENING_CHARS else "")) or None
    return respond({"person_id": pid, "summary": summary,
                    "filter": {"kind": kind, "period": period, "date_from": d0, "date_to": d1},
                    "items": items, "paging": paging(limit, offset, len(items), total)},
                   [NOTE_SPEECH_COUNT, NOTE_PROCEDURAL,
                    "topics は質問の題目（一般質問の一部のみ収集済み）、opening は会議録の最初の発言の冒頭です。全文は get_speech で確認してください。",
                    NOTE_SPEECH])


@mcp.tool(annotations=READ_ONLY)
def search_bills(
    query: Query = "",
    year: Annotated[int | None, Field(ge=2000, le=2100, description="会期の年")] = None,
    kind: Annotated[str, Field(max_length=10, description="議案・請願・陳情・発議・報告・諮問・その他")] = "",
    divided_only: Annotated[bool, Field(description="全会一致でなかった議決のみ")] = False,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議案・請願などを件名で検索する（新しい順）。bill_id を get_bill_votes に使う"""
    ts = terms(clean_text(query))
    where, args = ["1 = 1"], []
    for t in ts:
        where.append("(b.title LIKE ? ESCAPE '\\' OR COALESCE(b.number, '') LIKE ? ESCAPE '\\')")
        args += [like(t), like(t)]
    if year:
        where.append("s.year = ?")
        args.append(year)
    if kind:
        where.append("b.kind = ?")
        args.append(clean_text(kind, "kind"))
    if divided_only:
        where.append("EXISTS (SELECT 1 FROM decision d2 WHERE d2.bill_id = b.id AND NOT d2.is_unanimous)")
    w = " AND ".join(where)
    with _Query() as c:
        total = c.execute(f"SELECT count(*) FROM bill b JOIN session s ON s.id = b.session_id WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT b.id AS bill_id, b.number, b.kind, b.title, s.name AS session,
                   (SELECT d.result FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS result,
                   (SELECT d.decided_latest FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS decided_on,
                   (SELECT min(d.is_unanimous) FROM decision d WHERE d.bill_id = b.id) AS is_unanimous,
                   b.source_id
              FROM bill b JOIN session s ON s.id = b.session_id
             WHERE {w}
             ORDER BY s.start_date DESC, b.id DESC
             LIMIT ? OFFSET ?""", args + [limit, offset])
    return respond({"items": items, "paging": paging(limit, offset, len(items), total)})


@mcp.tool(annotations=READ_ONLY)
def get_bill_votes(bill_id: Annotated[str, Field(max_length=10, description="議案の ID（例 B000002）")]) -> dict[str, Any]:
    """議案 1 件の議決と賛否：会派ごとの賛否（公式の記録）と、議員ごとの賛否（記録・導出。basis を見る）"""
    bid = check_id("bill", bill_id)
    with _Query() as c:
        bill = rows(c, """SELECT b.id AS bill_id, b.number, b.kind, b.submitter, b.title, b.summary, s.name AS session, b.source_id
                            FROM bill b JOIN session s ON s.id = b.session_id WHERE b.id = ?""", [bid])
        if not bill:
            raise ToolError(f"該当する議案がありません: {bid}")
        decs = rows(c, """SELECT d.id AS decision_id, m.name AS meeting, m.held_on, d.decided_earliest, d.decided_latest, d.decided_text,
                                 d.decided_estimated, d.result, d.is_unanimous, d.ballot, d.yes_count, d.no_count, d.vote_text,
                                 m.minutes_url, d.source_id
                            FROM decision d LEFT JOIN meeting m ON m.id = d.meeting_id
                           WHERE d.bill_id = ? ORDER BY d.decided_earliest, d.id""", [bid])
        for d in decs:
            d["decided"] = span(d, "decided")
            d["faction_votes"] = rows(c, """SELECT o.name AS faction, fv.label_at_time, fv.choice, fv.note, fv.source_id
                                              FROM faction_vote fv JOIN org o ON o.id = fv.org_id
                                             WHERE fv.decision_id = ? ORDER BY fv.choice, o.name""", [d["decision_id"]])
            d["member_votes"] = rows(c, """SELECT v.person_id, p.display_name, v.display_text, v.choice, v.basis, v.derived_from,
                                                  v.certainty, v.source_id
                                             FROM v_person_vote v JOIN person p ON p.id = v.person_id
                                            WHERE v.decision_id = ? ORDER BY p.display_kana, v.person_id""", [d["decision_id"]])
    return respond({"bill": bill[0], "decisions": decs}, [NOTE_VOTE])


@mcp.tool(annotations=READ_ONLY)
def get_member_votes(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）")],
    choice: Annotated[str, Field(max_length=10, description="賛成・反対・欠席・退席・棄権 で絞り込む（空ならすべて）")] = "",
    divided_only: Annotated[bool, Field(description="全会一致でなかった議決のみ")] = False,
    year: Annotated[int | None, Field(ge=2000, le=2100, description="議決の年")] = None,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議員 1 人の賛否の一覧（新しい順）と、表示の文ごとの件数。basis が「導出」のものは導出値"""
    pid = check_id("person", person_id)
    ch = clean_text(choice, "choice")
    with _Query() as c:
        if not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
            raise ToolError(f"該当する議員がありません: {pid}")
        allv = rows(c, """SELECT v.decision_id, d.bill_id, b.title, b.kind AS bill_kind, d.result, d.is_unanimous,
                                 d.decided_latest AS decided_on, v.display_text, v.choice, v.basis, v.derived_from, v.certainty,
                                 COALESCE(v.source_id, d.source_id) AS source_id
                            FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id
                           WHERE v.person_id = ?
                           ORDER BY d.decided_latest DESC, v.decision_id DESC""", [pid])
    sel = [v for v in allv
           if (not ch or v["choice"] == ch)
           and (not divided_only or not v["is_unanimous"])
           and (not year or (v["decided_on"] or "").startswith(str(year)))]
    summary: dict[str, int] = {}
    for v in sel:
        summary[v["display_text"]] = summary.get(v["display_text"], 0) + 1
    items = sel[offset:offset + limit]
    return respond({"person_id": pid, "summary_by_display_text": summary, "items": items,
                    "paging": paging(limit, offset, len(items), len(sel))}, [NOTE_VOTE])


@mcp.tool(annotations=READ_ONLY)
def search_speeches(
    query: Query,
    person_id: Annotated[str, Field(max_length=10, description="質問した議員の ID で絞り込む（例 P0001）")] = "",
    date_from: Annotated[str, Field(max_length=10, description="この日から（YYYY-MM-DD）")] = "",
    date_to: Annotated[str, Field(max_length=10, description="この日まで（YYYY-MM-DD）")] = "",
    include_procedural: Annotated[bool, Field(description="議事進行に関する定型の発言（動議・資料要求の申し出等）も含める（既定は除く）")] = False,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """会議録の質疑の発言（質問・答弁）を語で検索する（新しい順）。返すのは発言の一部（前後の文）と speech_id。全体は get_speech で"""
    ts = terms(clean_text(query))
    if not ts:
        raise ToolError("検索語を入力してください")
    pid = check_id("person", person_id) if person_id else None
    d0, d1 = check_date(date_from, "date_from"), check_date(date_to, "date_to")
    where, args = [], []
    long_ = [t for t in ts if len(t) >= 3]
    if long_:   # 3 文字以上は全文検索（trigram）の索引で
        where.append("r.rowid IN (SELECT rowid FROM speech_remark_fts WHERE " +
                     " AND ".join("text LIKE ? ESCAPE '\\'" for _ in long_) + ")")
        args += [like(t) for t in long_]
    for t in ts:
        if len(t) < 3:   # 2 文字以下は索引が使えないので、そのまま LIKE で
            where.append("r.text LIKE ? ESCAPE '\\'")
            args.append(like(t))
    if pid:
        where.append("s.person_id = ?")
        args.append(pid)
    if not include_procedural:
        where.append(f"s.kind NOT IN ({EXCLUDED_SQL})")
        args += list(EXCLUDED_KINDS)
    if d0:
        where.append("m.held_on >= ?")
        args.append(d0)
    if d1:
        where.append("m.held_on <= ?")
        args.append(d1 if len(d1) == 10 else d1 + "-99")
    w = " AND ".join(where)
    frm = "speech_remark r JOIN speech s ON s.id = r.speech_id JOIN meeting m ON m.id = s.meeting_id"
    with _Query() as c:
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        hits = rows(c, f"""
            SELECT r.speech_id, r.seq, r.role, r.speaker_label, r.speaker_person_id, r.text,
                   s.person_id AS questioner_person_id, p.display_name AS questioner, s.kind AS speech_kind,
                   m.held_on, m.name AS meeting, COALESCE(s.minutes_url, m.minutes_url) AS minutes_url, s.source_id
              FROM {frm} JOIN person p ON p.id = s.person_id
             WHERE {w}
             ORDER BY m.held_on DESC, r.speech_id DESC, r.seq
             LIMIT ? OFFSET ?""", args + [limit, offset])
    for h in hits:
        text = h.pop("text")
        h["text_chars"] = len(text)
        i = max(0, text.find(ts[0]))
        a, b = max(0, i - SNIPPET_CHARS // 2), min(len(text), i + len(ts[0]) + SNIPPET_CHARS)
        h["snippet"] = ("…" if a > 0 else "") + text[a:b] + ("…" if b < len(text) else "")
    return respond({"query": " ".join(ts), "items": hits, "paging": paging(limit, offset, len(hits), total)},
                   [NOTE_SPEECH, "snippet は発言の一部です。文意は get_speech で質問と答弁を通して確認してください。",
                    "議事進行に関する定型の発言（動議・資料要求の申し出等）も含めています。" if include_procedural else NOTE_PROCEDURAL])


@mcp.tool(annotations=READ_ONLY)
def get_speech(
    speech_id: Annotated[str, Field(max_length=10, description="質疑の ID（例 SP000001）")],
    limit: Annotated[int, Field(ge=1, le=30, description="1 回に返す発言の数（1〜30）")] = 10,
    offset: Annotated[int, Field(ge=0, le=500, description="読み飛ばす発言の数（ページ送り）")] = 0,
) -> dict[str, Any]:
    """会議録の質疑 1 つ（質問と答弁のセット）を原文のまま。長いものは発言の単位でページ送り"""
    sid = check_id("speech", speech_id)
    with _Query() as c:
        sp = rows(c, """SELECT s.id AS speech_id, s.kind, p.display_name AS questioner, s.person_id AS questioner_person_id,
                               COALESCE(o.name, s.org_label_at_time) AS faction_at_time,
                               s.org_label_at_time AS faction_label_in_minutes, m.held_on, m.name AS meeting, s.char_count,
                               COALESCE(s.minutes_url, m.minutes_url) AS minutes_url, s.summary_url, s.source_id
                          FROM speech s JOIN meeting m ON m.id = s.meeting_id JOIN person p ON p.id = s.person_id
                          LEFT JOIN org o ON o.id = s.org_id
                         WHERE s.id = ?""", [sid])
        if not sp:
            raise ToolError(f"該当する質疑がありません: {sid}")
        topics = [r["topic"] for r in rows(c, "SELECT topic FROM speech_topic WHERE speech_id = ? ORDER BY seq", [sid])]
        total = c.execute("SELECT count(*) FROM speech_remark WHERE speech_id = ?", [sid]).fetchone()[0]
        rem = rows(c, """SELECT seq, role, speaker_label, speaker_person_id, remark_no, text
                           FROM speech_remark WHERE speech_id = ? ORDER BY seq LIMIT ? OFFSET ?""", [sid, limit, offset])
    return respond({"speech": {**sp[0], "topics": topics}, "items": rem, "paging": paging(limit, offset, len(rem), total)},
                   [NOTE_SPEECH])


@mcp.tool(annotations=READ_ONLY)
def get_pledges(
    person_id: Annotated[str, Field(max_length=10, description="議員・候補者の ID（例 P0001）")] = "",
    election_id: Annotated[str, Field(max_length=8, description="選挙の ID（例 E2023）")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="分野・テーマのタグと文書の見出しで絞り込む（部分一致。例：子育て、教育、防災）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """公約の項目（誰・どの選挙・番号・文書の見出し・運営者が付けた分野とテーマのタグ・書かれた期限や予算）と、項目ごとの原文と出典（where）。
    原文は候補者の著作物で、文書の記載のまま（抜粋は is_excerpt）。1 回 50 件まで"""
    where, args = ["1 = 1"], []
    if person_id:
        where.append("ca.person_id = ?")
        args.append(check_id("person", person_id))
    if election_id:
        where.append("ca.election_id = ?")
        args.append(check_id("election", election_id))
    for t in terms(clean_text(query)):
        where.append("(COALESCE(pi.category_major, '') || ' ' || COALESCE(pi.category, '') || ' ' || COALESCE(pi.field, '') || ' ' || COALESCE(pi.theme, '')) LIKE ? ESCAPE '\\'")
        args.append(like(t))
    w = " AND ".join(where)
    frm = "pledge_item pi JOIN candidacy ca ON ca.id = pi.candidacy_id JOIN person p ON p.id = ca.person_id"
    with _Query() as c:
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT pi.id AS pledge_item_id, ca.person_id, p.display_name, ca.election_id, pi.seq, pi.kind,
                   pi.category_major, pi.category, pi.field, pi.theme, pi.deadline_stated, pi.budget_stated, pi.priority_stated, pi.source_id
              FROM {frm} WHERE {w}
             ORDER BY ca.election_id DESC, ca.person_id, pi.id
             LIMIT ? OFFSET ?""", args + [limit, offset])
        ids = [i["pledge_item_id"] for i in items]
        where_ = rows(c, f"""SELECT ps.pledge_item_id, s.title AS document, COALESCE(ps.url, s.url) AS url, ps.locator, ps.page,
                                    ps.is_excerpt, ps.source_id, pt.text, pt.budget_basis
                               FROM pledge_source ps JOIN source s ON s.id = ps.source_id
                               LEFT JOIN pledge_text pt ON pt.pledge_item_id = ps.pledge_item_id AND pt.source_id = ps.source_id
                              WHERE ps.pledge_item_id IN ({','.join('?' * len(ids))})
                              ORDER BY ps.pledge_item_id, ps.source_id""", ids) if ids else []
    for i in items:
        i["where"] = [{k: v for k, v in s.items() if k != "pledge_item_id"} for s in where_ if s["pledge_item_id"] == i["pledge_item_id"]]
        i["text_notice"] = pledge_text_notice(i["where"])
        i["license_note"] = PLEDGE_LICENSE_NOTE
    return respond({"items": items, "paging": paging(limit, offset, len(items), total)}, [NOTE_PLEDGE])


PLEDGE_LICENSE_NOTE = "原文は候補者の著作物であり、本サイトのデータのライセンスの対象外です。"


def pledge_text_notice(where: list[dict]) -> str:
    """項目ごとの表示（法務の条件：1 件ごとに出典・抜粋かどうか・著作物であることを付ける）"""
    urls = "、".join(dict.fromkeys(w["url"] for w in where if w.get("url"))) or "出典の URL なし（document と locator を参照）"
    shown = [w for w in where if w.get("text")]
    if not shown:
        return f"原文は掲載していません（本人の申し出など）。出典で確認してください。出典：{urls}"
    excerpt = any(w.get("is_excerpt") for w in shown)
    return ("文書の記載を原文のまま掲載しています（要約・改変なし）。"
            + ("抜粋です。全文は出典で確認してください。" if excerpt else "")
            + f"出典：{urls}")


# ---------------------------------------------------------------------------
# 中央区の統計（pub.stat_value。サイトの「中央区の基本情報」と同じ値）
# ---------------------------------------------------------------------------
NOTE_STAT = ("統計の値は、区・東京都などの公的な統計の出典の表に載っている値です（出典は sources の URL・取得日）。"
             "computed の値（地域の割合・区分の総数に対する割合・23区の中の順位）は、出典の値から運営者が計算した値です（式と材料は computed.note）。"
             "比べる際は、時点（time・time_text）、時点の値か期間の値か（time_kind）、区分（category。世帯人員1人・持ち家・公立など。"
             "分けない値は「総数」）、外国人を含むか（population_scope。"
             "住民基本台帳に外国人住民が含まれるのは2012年7月から）、出典の表（stat_table）の定義をそろえてください。")
# 地域の並び：中央区 → 区の中の地域 → 23区（地方公共団体コードの順）→ 区部
AREA_ORDER_SQL = """CASE WHEN v.area = '中央区' THEN 0 WHEN v.area LIKE '%地域' THEN 1
                         WHEN v.area_code IS NOT NULL AND v.area_code <> '13100' THEN 2 ELSE 3 END, v.area_code, v.area"""
SERIES_KEYS = ("field", "stat_name", "stat_table", "measure", "category", "population_scope", "age_group")
# 区分の「総数」にあたる値（割合の分母）。学校基本統計は「国公私立計」
TOTAL_CATEGORIES = ("総数", "国公私立計")
STAT_SYNONYMS = {"割合": "構成比", "比率": "構成比", "年少": "0〜14歳", "子ども": "0〜14歳", "生産年齢": "15〜64歳",
                 "老年": "65歳以上", "高齢者": "65歳以上", "単身": "単独世帯", "一人暮らし": "単独世帯",
                 "ひとり暮らし": "単独世帯", "保育園": "保育所", "外国籍": "外国人"}
_stat_cols: dict[str, str] | None = None


def stat_cols(c: sqlite3.Connection) -> dict[str, str]:
    """分野（field）・区分（category）の列が無い版の SQLite でも動くように、無ければ定数で埋める"""
    global _stat_cols
    if _stat_cols is None:
        have = {r[1] for r in c.execute("PRAGMA table_info(stat_value)")}
        if not have:
            raise ToolError("このデータの版には統計の値が入っていません。")
        _stat_cols = {"field": "v.field" if "field" in have else "'人口'",
                      "category": "v.category" if "category" in have else "'総数'"}
    return _stat_cols


def norm_stat(v: str) -> str:
    return v.replace("～", "〜").replace("~", "〜").replace("－", "-")


def stat_catalog(c: sqlite3.Connection, fexpr: str, field: str) -> dict:
    """統計（分野・統計名・指標）ごとに 1 行。年ごとに出典の表が分かれる統計（統計年鑑の各年版など）は stat_tables にまとめる"""
    sc = stat_cols(c)
    where, args = ("WHERE " + fexpr + " = ?", [field]) if field else ("", [])
    groups = rows(c, f"""
        SELECT {sc['field']} AS field, v.stat_name, v.measure, v.unit,
               count(*) AS n_values,
               group_concat(DISTINCT {sc['category']}) AS categories,
               group_concat(DISTINCT v.population_scope) AS population_scopes,
               group_concat(DISTINCT v.age_group) AS age_groups,
               count(DISTINCT v.area) AS n_areas,
               min(COALESCE(v.as_of, v.period_start)) AS time_from, max(COALESCE(v.as_of, v.period_end)) AS time_to,
               CASE WHEN max(v.as_of) IS NOT NULL THEN '時点' ELSE '期間' END AS time_kind,
               count(DISTINCT v.stat_table) AS n_tables,
               group_concat(DISTINCT s.publisher) AS publishers
          FROM stat_value v JOIN source s ON s.id = v.source_id {where}
         GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3""", args)
    areas: dict[tuple, list] = {}
    for r in c.execute(f"""SELECT {fexpr}, v.stat_name, v.measure, v.area FROM stat_value v {where}
                            GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, {AREA_ORDER_SQL.replace('v.area_code', 'min(v.area_code)')}""", args):
        areas.setdefault(tuple(r[:3]), []).append(r[3])
    tables: dict[tuple, list] = {}
    for r in c.execute(f"""SELECT {fexpr}, v.stat_name, v.measure, v.stat_table FROM stat_value v {where}
                            GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, max(COALESCE(v.as_of, v.period_end)) DESC, 4""", args):
        tables.setdefault(tuple(r[:3]), []).append(r[3])
    for g in groups:
        k = (g["field"], g["stat_name"], g["measure"])
        a = areas.get(k, [])
        g["areas"] = a if len(a) <= 5 else a[:2] + [f"ほか {len(a) - 2} 地域"]
        t = [x for x in tables.get(k, []) if x]
        g["stat_tables"] = t if len(t) <= 2 else t[:2] + [f"ほか {len(t) - 2} 表（年ごとの版など）"]
        for kk in ("categories", "population_scopes", "age_groups", "publishers"):
            g[kk] = (g[kk] or "").split(",")
    fields = rows(c, f"SELECT {fexpr} AS field, count(*) AS n_values FROM stat_value v GROUP BY 1 ORDER BY 1")
    all_areas = [r[0] for r in c.execute(f"SELECT v.area FROM stat_value v GROUP BY v.area ORDER BY {AREA_ORDER_SQL.replace('v.area_code', 'min(v.area_code)')}")]
    return {"mode": "一覧", "fields": fields, "areas": all_areas, "statistics": groups,
            "hint": ("値は field・query（統計名・指標・区分・年齢の語）・category（区分の名前そのもの。categories の値）・"
                     "area・year_from/year_to で絞り込んで呼んでください。区分が複数ある統計は、category を指定しないと区分ごとの値が並びます。")}


@mcp.tool(annotations=READ_ONLY)
def get_ward_stats(
    field: Annotated[str, Field(max_length=10, description="分野（人口・暮らし など。今ある分野は引数なしで呼ぶと一覧で返す）")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="統計名・出典の表・指標・区分・年齢の語で絞り込む（部分一致。空白で区切ると全部を含むもの。例：0〜14歳 構成比、単独世帯、待機児童、出生）")] = "",
    category: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="区分の名前（完全一致。例：単独世帯・持ち家・公立・中国・総数。空白で区切ると複数。今ある区分は一覧の categories）")] = "",
    area: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="地域（中央区・京橋・日本橋・月島・港区などの区名・区部。空白で区切ると複数。「23区」で23区すべて）")] = "",
    population_scope: Annotated[Literal["", "総数", "日本人", "外国人"], Field(description="人口の範囲（総数＝外国人を含む・日本人・外国人〈外国人人口の統計〉。空ならすべて）")] = "",
    year_from: Annotated[int | None, Field(ge=1900, le=2100, description="この年から（時点・期間のはじめの年）")] = None,
    year_to: Annotated[int | None, Field(ge=1900, le=2100, description="この年まで")] = None,
    latest_only: Annotated[bool, Field(description="統計ごと・区分ごと・地域ごとに最新の時点の値だけ")] = False,
    catalog: Annotated[bool, Field(description="統計の一覧（分野・統計名・指標・区分・地域・時点の範囲）を返す。引数がすべて空の時も一覧")] = False,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """中央区の統計（区・都・国の公式統計の値。出典と時点つき）。サイトの「中央区の基本情報」（人口・暮らし）と同じ値。
    値・単位・時点・地域・区分（category）と出典（sources の URL・取得日）を返す（新しい時点から）。引数なしで分野と統計の一覧。
    比べる時は時点（time）と定義（区分 category・外国人を含むか population_scope・出典の表 stat_table）をそろえる。区分が複数ある統計は category で絞る。
    computed は運営者が計算した値（区分の総数に対する割合・23区の中の順位など。式と材料〈分子・分母の統計・出典の表・時点〉は computed.note）"""
    fld = clean_text(field, "field")
    q = norm_stat(clean_text(query))
    cats = terms(norm_stat(clean_text(category, "category")))
    ar = clean_text(area, "area")
    if year_from and year_to and year_from > year_to:
        raise ToolError("year_from は year_to 以前の年にしてください")
    with _Query() as c:
        sc = stat_cols(c)
        fexpr, cexpr = sc["field"], sc["category"]
        if fld:
            have = [r[0] for r in c.execute(f"SELECT DISTINCT {fexpr} FROM stat_value v ORDER BY 1")]
            if fld not in have:
                raise ToolError(f"分野「{fld}」の統計はありません。今ある分野：{'・'.join(have)}")
        if cats:
            known_c = {r[0] for r in c.execute(f"SELECT DISTINCT {cexpr} FROM stat_value v")}
            for t in cats:
                if t not in known_c:
                    near = sorted(k for k in known_c if t in k or k in t)[:10]
                    raise ToolError(f"区分「{t[:20]}」の統計はありません。"
                                    + (f"近い区分：{'・'.join(near)}。" if near else "")
                                    + "区分は引数なしの一覧（categories）で確かめてください。部分一致で探す時は query に入れてください。")
        if catalog or not (q or cats or ar or population_scope or year_from or year_to or latest_only):
            return respond(stat_catalog(c, fexpr, fld), [NOTE_STAT])
        where, args = ["1 = 1"], []
        if fld:
            where.append(f"{fexpr} = ?")
            args.append(fld)
        if cats:
            where.append(f"{cexpr} IN ({','.join('?' * len(cats))})")
            args += cats
        hay = f"(v.stat_name || ' ' || COALESCE(v.stat_table, '') || ' ' || v.measure || ' ' || {cexpr} || ' ' || v.age_group || ' ' || v.population_scope)"
        for t in terms(q):
            alt = STAT_SYNONYMS.get(t)
            where.append(f"({hay} LIKE ? ESCAPE '\\'" + (f" OR {hay} LIKE ? ESCAPE '\\'" if alt else "") + ")")
            args += [like(t)] + ([like(alt)] if alt else [])
        if ar:
            known = [r[0] for r in c.execute(f"SELECT v.area FROM stat_value v GROUP BY v.area ORDER BY {AREA_ORDER_SQL.replace('v.area_code', 'min(v.area_code)')}")]
            want: list[str] = []
            for t in terms(ar):
                if t == "23区":
                    want.append("23区")
                    continue
                hit = [k for k in known if k in (t, t + "地域", t + "区")]
                if not hit:
                    raise ToolError(f"地域「{t[:20]}」の統計はありません。地域：{'・'.join(known)}・23区")
                want += hit
            cond = []
            if "23区" in want:
                cond.append("(v.area_code IS NOT NULL AND v.area_code <> '13100')")
            names = [w for w in want if w != "23区"]
            if names:
                cond.append(f"v.area IN ({','.join('?' * len(names))})")
                args += names
            where.append("(" + " OR ".join(cond) + ")")
        if population_scope:
            where.append("v.population_scope = ?")
            args.append(population_scope)
        yexpr = "CAST(substr(COALESCE(v.as_of, v.period_start), 1, 4) AS INTEGER)"
        if year_from:
            where.append(f"{yexpr} >= ?")
            args.append(year_from)
        if year_to:
            where.append(f"{yexpr} <= ?")
            args.append(year_to)
        w = " AND ".join(where)
        # 最新・並びは出典の表をまたいで数える（統計年鑑のように年ごとに表の版が分かれる統計を 1 本の推移として扱う。
        #   同じ統計・指標・区分・地域・時点の値が 2 つの表にある行は無い〈§30 で 1 つにした〉）
        part = f"{fexpr}, v.stat_name, v.measure, {cexpr}, v.area, v.population_scope, v.age_group"
        base = f"""SELECT v.*, {fexpr} AS field_, {cexpr} AS category_,
                          max(COALESCE(v.as_of, v.period_end)) OVER (PARTITION BY {part}) AS latest_
                     FROM stat_value v WHERE {w}"""
        latest = " WHERE COALESCE(as_of, period_end) = latest_" if latest_only else ""
        sel = f"SELECT * FROM ({base}) v{latest}"
        total = c.execute(f"SELECT count(*) FROM ({sel})", args).fetchone()[0]
        items = rows(c, f"""
            SELECT v.id AS stat_value_id, v.field_ AS field, v.stat_name, v.stat_table, v.measure, v.category_ AS category,
                   v.area, v.population_scope, v.age_group,
                   CASE WHEN v.as_of IS NOT NULL THEN '時点' ELSE '期間' END AS time_kind,
                   COALESCE(v.as_of, v.period_start || '〜' || v.period_end) AS time, v.time_text,
                   v.value, v.unit, v.note, v.source_id, v.area_code AS area_code_
              FROM ({sel}) v
             ORDER BY v.field_, v.stat_name, v.measure, v.category_, v.population_scope, v.age_group,
                      COALESCE(v.as_of, v.period_start) DESC, {AREA_ORDER_SQL}
             LIMIT ? OFFSET ?""", args + [limit, offset])
        add_computed(c, items, sc)
    for i in items:
        i.pop("area_code_", None)
        i.get("computed", {}).pop("_whats", None)
        if i["note"] is None:
            i.pop("note")
    notes = [NOTE_STAT]
    mixed = sorted({i["category"] for i in items})
    if not cats and len(mixed) > 1:
        notes.append(f"区分（category）の違う値が混ざっています（{'・'.join(mixed[:8])}{' ほか' if len(mixed) > 8 else ''}）。"
                     "値を比べる・足す際は category をそろえてください（category の引数で絞り込めます）。")
    return respond({"mode": "値", "items": items, "paging": paging(limit, offset, len(items), total)}, notes)


def add_computed(c: sqlite3.Connection, items: list[dict], sc: dict[str, str]) -> None:
    """計算した値を computed に入れる：区の中の地域の割合（同じ統計・時点の中央区の値に対する %）、
    区分の総数に対する割合（同じ統計・指標・地域・時点の「総数」に対する %。同じ出典の表の総数を先に使う）、
    23区の中の順位（値の大きい順。区分の割合がある時は割合の大きい順も）。
    note には値ごとに式と材料（分子・分母の統計名・出典の表・時点）を書く（「計算した値」だけでは何から計算したか分からないため）"""
    def key(i: dict) -> tuple:
        return tuple(i[k] for k in SERIES_KEYS) + (i["time"],)

    def label(i: dict, category: str | None = None) -> str:
        """値の名前：指標（区分・年齢・人口の範囲）。例「一般世帯数（単独世帯）」「人口の構成比（総数・0〜14歳）」"""
        parts = [category or i["category"]]
        if i["age_group"] and i["age_group"] != "全年齢":
            parts.append(i["age_group"])
        if i["population_scope"] in ("日本人", "外国人"):
            parts.append(i["population_scope"])
        return f"{i['measure']}（{'・'.join(parts)}）"

    def table(stat_name: str, stat_table: str | None) -> str:
        return f"{stat_name}「{stat_table}」" if stat_table else stat_name

    def put(i: dict, k: str, v: Any, formula: str) -> None:
        comp = i.setdefault("computed", {})
        comp[k] = v
        whats = comp.pop("_whats", []) + [f"{k}＝{formula}"]
        comp["_whats"] = whats
        comp["note"] = "運営者が計算した値。" + "／".join(whats)

    cols = f"""{sc['field']} AS field, v.stat_name, v.stat_table, v.measure, {sc['category']} AS category, v.population_scope, v.age_group,
               COALESCE(v.as_of, v.period_start || '〜' || v.period_end) AS time"""
    need = {key(i) for i in items}
    if not need:
        return
    if any(i["area"].endswith("地域") for i in items):
        tot = {tuple(r[:-1]): r[-1] for r in c.execute(f"SELECT {cols}, v.value FROM stat_value v WHERE v.area = '中央区'")}
        for i in items:
            t = tot.get(key(i))
            if i["area"].endswith("地域") and t and i["unit"] != "%":
                put(i, "share_of_chuo_pct", round(i["value"] / t * 100, 2),
                    f"{i['area']}の{label(i)} ÷ 中央区の{label(i)} × 100"
                    f"（いずれも{table(i['stat_name'], i['stat_table'])}、{i['time_text']}。小数第3位を四捨五入）")

    # 区分の総数（分母）：same[（分野, 統計, 表, 指標, 地域, 範囲, 年齢, 時点）]、無ければ表をまたいで 1 つに決まる時だけ。
    #   値は（分母の値, 分母の出典の表, 分母の区分）
    parts = [i for i in items if i["category"] not in TOTAL_CATEGORIES and i["unit"] != "%"]
    same: dict[tuple, tuple] = {}
    cross: dict[tuple, dict] = {}
    if parts:
        q = f"""SELECT {sc['field']}, v.stat_name, v.stat_table, v.measure, v.area, v.population_scope, v.age_group,
                       COALESCE(v.as_of, v.period_start || '〜' || v.period_end), v.value, {sc['category']}
                  FROM stat_value v WHERE {sc['category']} IN ({','.join('?' * len(TOTAL_CATEGORIES))}) AND v.measure IN ({','.join('?' * len({i['measure'] for i in parts}))})"""
        for r in c.execute(q, list(TOTAL_CATEGORIES) + sorted({i["measure"] for i in parts})):
            same[tuple(r[:8])] = (r[8], r[2], r[9])
            cross.setdefault(tuple(r[:2]) + tuple(r[3:8]), {}).setdefault(r[8], (r[8], r[2], r[9]))

    def denom(i: dict, area: str) -> tuple | None:
        d = same.get((i["field"], i["stat_name"], i["stat_table"], i["measure"], area, i["population_scope"], i["age_group"], i["time"]))
        if d is None:
            s = cross.get((i["field"], i["stat_name"], i["measure"], area, i["population_scope"], i["age_group"], i["time"]), {})
            d = next(iter(s.values())) if len(s) == 1 else None
        return d if d and d[0] else None

    def share_formula(i: dict, d: tuple) -> str:
        _, d_table, d_cat = d
        src = (f"いずれも{table(i['stat_name'], i['stat_table'])}" if d_table == i["stat_table"]
               else f"分子は{table(i['stat_name'], i['stat_table'])}、分母は{table(i['stat_name'], d_table)}")
        return f"{label(i)} ÷ {label(i, d_cat)} × 100（{i['area']}、{i['time_text']}。{src}。小数第3位を四捨五入）"

    for i in parts:
        d = denom(i, i["area"])
        if d:
            put(i, "share_of_total_pct", round(i["value"] / d[0] * 100, 2), share_formula(i, d))

    wards = [i for i in items if i["area_code_"] and i["area_code_"] != "13100"]
    if wards:
        allw: dict[tuple, dict] = {}
        for r in c.execute(f"SELECT {cols}, v.area, v.value FROM stat_value v WHERE v.area_code IS NOT NULL AND v.area_code <> '13100'"):
            if tuple(r[:-2]) in need:
                allw.setdefault(tuple(r[:-2]), {})[r[-2]] = r[-1]
        for i in wards:
            vals = allw.get(key(i), {})
            if len(vals) != 23:
                continue
            put(i, "rank_in_23ku", 1 + sum(1 for x in vals.values() if x > i["value"]),
                f"23区それぞれの{label(i)}（{table(i['stat_name'], i['stat_table'])}、{i['time_text']}）を大きい順に並べた順位（同じ値は同じ順位）")
            if "share_of_total_pct" in i.get("computed", {}):
                shares = {a: denom(i, a) for a in vals}
                if all(shares.values()):
                    sh = [round(vals[a] / d[0] * 100, 2) for a, d in shares.items()]
                    d_cat = shares[i["area"]][2]
                    put(i, "rank_in_23ku_by_share", 1 + sum(1 for x in sh if x > i["computed"]["share_of_total_pct"]),
                        f"23区それぞれの {label(i)} ÷ {label(i, d_cat)} × 100（材料は share_of_total_pct と同じ表・時点）"
                        "を大きい順に並べた順位（同じ値は同じ順位）")


def app():
    """Cloud Run 用の ASGI アプリ（状態を持たない・JSON で返す）"""
    return mcp.streamable_http_app(
        streamable_http_path="/mcp",
        stateless_http=True,
        json_response=True,
        host="0.0.0.0",
        max_request_body_size=MAX_REQUEST_BODY_BYTES,
        # 誰でも繋げる公開のサーバー（認証なし・読むだけ）。Host の確かめは Cloud Run と Firebase Hosting の前段に任せる
        transport_security=TransportSecuritySettings(enable_dns_rebinding_protection=False),
    )


def self_check() -> None:
    """イメージを作る時の確かめ：データが読み取り専用で開け、版が読め、全文検索（trigram）が引ける"""
    import sys
    m = meta()
    with _Query() as c:
        n = c.execute("SELECT count(*) FROM speech_remark_fts WHERE text LIKE ?", ["%保育園%"]).fetchone()[0]
        try:
            c.execute("CREATE TABLE _x (a)")
            writable = True
        except sqlite3.Error:
            writable = False
    print(f"self-check: 版 {m.get('data_version')}、SQLite {sqlite3.sqlite_version}、全文検索「保育園」{n} 件、書き込み {'できる（NG）' if writable else 'できない（OK）'}")
    sys.exit(1 if writable or n == 0 else 0)


if __name__ == "__main__":
    import sys

    if sys.argv[1:] == ["--self-check"]:
        self_check()
    import uvicorn

    uvicorn.run(app(), host=os.environ.get("HOST", "0.0.0.0"), port=int(os.environ.get("PORT", "8080")), log_level="info",
                proxy_headers=True, forwarded_allow_ips="*", timeout_keep_alive=30)
