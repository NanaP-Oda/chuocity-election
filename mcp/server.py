"""中央区議会の情報 MCP サーバー（読むだけ）。design/07 §3-4

- 公開用 SQLite（db/export_sqlite.py が作る）を読み取り専用で開く（mode=ro&immutable=1）。書き込みの道具は無い
- Streamable HTTP で /mcp に出す（状態を持たない・JSON で返す。Firebase Hosting の rewrite を通るように）
- 認証なし（運営者 12/9 22:48）。代わりに使いすぎ・重い問い合わせへの備え：
    件数の上限（1 回 50 件まで）・ページ送りの上限・入力の長さの上限・問い合わせの時間の上限（打ち切り）・
    同時に動かす問い合わせの数の上限・レスポンスの大きさの上限・リクエストの大きさの上限
- 全部の答えに、出典（sources の URL）と注記（notice）を付ける
- SQL は必ずプレースホルダ。表・列の名前を入力から作らない
- 利用の数：道具の呼び出しごとに JSON のログを 1 行（道具の名前・件数・エラーの有無・応答時間だけ。引数・IP・ヘッダーは書かない）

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

import datetime
import json
import logging
import os
import re
import sqlite3
import threading
import time
import unicodedata
from pathlib import Path
from typing import Annotated, Any, Literal

from pydantic import Field

from mcp.server.mcpserver import MCPServer
from mcp.server.mcpserver.exceptions import ToolError
from mcp.server.transport_security import TransportSecuritySettings
from mcp_types import ToolAnnotations

# SDK の「道具が断った」の INFO の行は、断った理由の文（引数の値を含むことがある）をそのまま書くので出さない。
# 想定外の例外（ERROR）は出す。呼び出しの記録は log_tool_call の 1 行
logging.getLogger("mcp.server.mcpserver").setLevel(logging.WARNING)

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
MAX_SOURCES = 120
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
# サイトの「ご利用にあたって」の文そのもの（Disclaimer.js の DISCLAIMER_LEAD・DISCLAIMER_ITEMS。get_rules の「このサイトについて」で返す。12/18 B18）
SITE_DISCLAIMER = [
    "本サイトは、2027年4月執行予定の中央区長選挙・中央区議会議員選挙に向けて、中央区在住の運営者が投票先を判断するため AI で収集した公開情報を掲載するものです。",
    "情報は収集中であり、順次更新します。立候補予定者の情報も、判明次第掲載します。",
    "AI による収集のため、個々の内容は検証していません。誤りは判明次第、またはご指摘を受け次第、訂正します。",
    "掲載にあたり、議員本人の許諾・確認は得ていません。",
    "本サイトは個人が運営する非公式のサイトであり、中央区・中央区議会および議員本人とは関係がありません。",
    "本サイトは、特定の候補者・政党の支援を目的とするものではありません。ただし、運営者は X・note 等で特定の候補者を支援することがあります。",
    "運営者は、チームみらいのレギュラー党員です。",
]
NOTE_SPEECH = ("会議録の発言は各発言者の著作物であり、著作権法第40条第1項により利用しています。原文のまま切り出しています。"
               "出典は中央区議会ホームページの会議録（minutes_url）です。前後の文脈は会議録で確認してください。")
NOTE_VOTE = ("議案への賛否は区議会が会派単位でのみ公表しているため、議員個人の賛否は大半が導出値です。"
             "basis が「導出」の賛否は、会派の賛否・全会一致・会議録の出欠から算出した値であり、本人の記録ではありません。"
             "引用する際は「導出値」と明記してください。表示用の文は display_text です。")
NOTE_PREV_TERM_VOTES = ("この議決は前の任期（2019年5月〜2023年4月）のものです。member_votes に賛否を掲載しているのは、当時の議員のうち、今の議員と、2027年の選挙の立候補予定者の わたなべ ひろとし（is_incumbent が false）だけで、"
                        "当時の議員の全員ではありません。会派ごとの賛否は faction_votes を参照してください。")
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
    "election": re.compile(r"E[0-9]{4}K?(B[0-9]{1,2})?"),   # E2023K は区長選（12/18 B15）
    # 12/18 B18：会派・政党・委員会・会議・会期
    "org": re.compile(r"O[0-9]{4,6}"),
    "committee": re.compile(r"CM[0-9]{4,6}"),
    "meeting": re.compile(r"M[0-9]{4,6}"),
    "session": re.compile(r"SS[0-9]{4,6}"),
}
BOOL_FIELDS = {"is_ongoing", "is_incumbent", "is_mayor_incumbent", "has_served", "is_unanimous", "is_excerpt", "birth_is_exact",
               "is_personal", "start_estimated", "end_estimated", "on_estimated", "decided_estimated", "in_kouhou",
               "declared_not_running", "vote_share_derived", "published_estimated", "vote_share_is_computed", "last_post_estimated"}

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


def no_person(c: sqlite3.Connection, pid: str, what: str = "議員") -> ToolError:
    """該当する人が無い時の断りの文。ID をまとめた（id_redirect の統合）時は、行き先の ID を添える（12/16 二瓶文徳 P0045 → P0035）"""
    r = c.execute("SELECT new_id FROM id_redirect WHERE old_id = ? AND kind = '統合'", [pid]).fetchone()
    if r:
        return ToolError(f"該当する{what}がありません: {pid}（同じ人の行を {r[0]} にまとめました。person_id={r[0]} で呼んでください）")
    return ToolError(f"該当する{what}がありません: {pid}")


# 区長（12/18 B15）：区長選の立候補者（区議の立候補・任期の無い人）は議員の道具では返さず、区長の道具に案内する
MAYOR_ONLY_SQL = "(o.mayor_candidacies > 0 AND o.candidacies = 0 AND NOT o.has_served)"
MAYOR_PERSONS_SQL = ("SELECT t.person_id FROM term t JOIN candidacy ca ON ca.id = t.candidacy_id JOIN election e ON e.id = ca.election_id WHERE e.office = '区長'")
NOTE_MAYOR_REMARK = ("speaker=\"区長\" は、区長本人の答弁（会議録の話し手が区長の発言）だけです。副区長・部長などの答弁は含みません。"
                     "questioner は質問した議員です。区長の任期の記録は get_mayor で参照できます。")
NOTE_MAYOR_PLEDGE = ("区長選挙（election_id が K で終わるもの）の約束：2019年は選挙公報の本文、2023年は無投票で選挙公報が作られていないため、"
                     "就任あいさつ（区のページ）で区長が選挙中に約束したものとして挙げた分野です。その後の記録は get_mayor で参照できます。")


def is_mayor_only(c: sqlite3.Connection, pid: str) -> bool:
    r = c.execute(f"SELECT {MAYOR_ONLY_SQL} FROM v_person_overview o WHERE o.person_id = ?", [pid]).fetchone()
    return bool(r and r[0])


def not_member(pid: str) -> ToolError:
    return ToolError(f"{pid} は区議会議員ではありません（中央区長、または中央区長選挙の立候補者です）。"
                     "区長は get_mayor、区長選挙の結果は get_mayor_elections で参照してください。")


def check_member(c: sqlite3.Connection, pid: str) -> None:
    """議員の道具の入口：無い人・まとめた ID・区長選だけの人を断る"""
    if not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
        raise no_person(c, pid)
    if is_mayor_only(c, pid):
        raise not_member(pid)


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
            elif k.endswith("source_ids") and isinstance(v, list):
                acc.update(x for x in v if isinstance(x, str))
            else:
                collect_source_ids(v, acc)
    elif isinstance(x, list):
        for v in x:
            collect_source_ids(v, acc)


LICENSE_RE = re.compile(r"CC BY(?!-(?:SA|ND|NC))(?:[ -]?(\d\.\d))?")


def source_license(reuse: str | None, description: str | None, note: str | None) -> str | None:
    """再利用が「自由」で、説明・注に CC BY と書いてある出典のライセンスの表示（例 CC BY 4.0。サイトの出典のバルーンと同じ決まり）"""
    if reuse != "自由":
        return None
    m = LICENSE_RE.search(f"{description or ''} {note or ''}")
    return (f"CC BY {m.group(1)}" if m.group(1) else "CC BY") if m else None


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
            srcs = rows(c, f"SELECT id AS source_id, title, publisher, url, archive_url, retrieved_on, reuse, description, note FROM source "
                           f"WHERE id IN ({','.join('?' * len(ordered))}) ORDER BY id", ordered)
            for s in srcs:
                lic = source_license(s.pop("reuse"), s.pop("description"), s.pop("note"))
                if lic:
                    s["license"] = lic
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
INSTRUCTIONS = f"""「中央区長・区議会議員選挙Wiki」の MCP です。東京都中央区の区議会議員・会派・委員会・会議と出欠・選挙・議案の賛否・請願・会議録の発言・公約・政務活動費・2027年の選挙の立候補予定者（政党の発表）・中央区長と、中央区の統計を参照できます（読み取り専用）。
{NOTICE}
使い方：議員は search_members → get_member。賛否は search_bills → get_bill_votes、議員ごとは get_member_votes。
一般質問・委員会での質疑の件数と一覧は get_member_speeches（先頭に件数の集計。種類・任期で絞り込み）。
議会の外の活動（議員本人の発信から運営者の暫定の数え方で判定した件数と一覧）は get_member_activities（判定・年で絞り込み）。
会議録は search_speeches（発言の一部と speech_id）→ get_speech（質問と答弁のセット）。公約は get_pledges（項目の原文と出典。原文は候補者の著作物。今の議員の2023年の公約には、本人が議会で取り上げた記録と、項目ごとの状態 review。達成の判定ではなく、記録の数で議員を比べない）。いま公開している政策（現職の議員と、現職でない立候補予定者。運営者が短く言い直した文）は get_pledges（kind="いま公開している政策"）。
請願と紹介議員は get_member_petitions（議員を指定するとその議員が会議録で紹介議員として言及された請願と任期ごとの件数。指定しないと請願の一覧）。
2027年の選挙の立候補予定者は get_candidates（政党が公式に発表した公認・推薦・支持と、現職の議員 27 人の状況〈政党の発表・本人の表明〉、政党ごとの発表の状況。立候補の届出ではない。「見つかっていない」は立候補しないという意味ではない）。現職でない立候補予定者の経歴・職業・Web・SNS は、その person_id で get_member（2019年5月より後に議員だった人は、その間の質問・賛否・出欠・政務活動費も、議員と同じ道具で参照できる）。
中央区の統計は get_ward_stats（区・都・国の公式統計、出典と時点つき。分野は人口、暮らし、昼夜間人口（ページの見出しは「昼夜間人口・事業所」）、地価、交通、施設、安全・防災、財政、投票率。引数なしで分野の一覧、field を指定するとその分野の統計の一覧）。比べる際は時点と定義（区分 category・範囲 population_scope・単位 unit・出典の表）をそろえてください。
施設・場所（学校・交番・避難場所・駅・駐輪場・投票所・地価の地点など）の一覧は get_ward_facilities（件数は一覧を数えた計算した値で、公式の施設数は get_ward_stats の統計）。
区長は get_mayor（任期・約束とその後の記録〈区の自己評価は区の言葉で、運営者の評価ではない〉・区の計画の指標・所信表明・答弁と議案の数・交際費）、区長選挙の結果は get_mayor_elections。区長本人の答弁は search_speeches（speaker="区長"。検索語なしで一覧）、区長が出した議案は search_bills（submitter="区長"）。区長は search_members・get_member には含みません。
会派・政党は get_orgs（一覧。org_id で所属した議員と役職・前後の会派・予算と決算の態度表明・会派として反対した議決と理由）。委員会は get_committees（委員と役職の移り変わり）。
会議と出欠は get_meetings（会議の一覧。meeting_id で出席・欠席の議員とその会議の質疑・議決、person_id でその議員の出欠と数）。会期は get_sessions（議決の結果の公開の状況と、その会期を載せた区議会だよりの号つき。newsletters=true で区議会だよりの一覧）。
政務活動費は get_expenses（収支報告の総括表の値。会派として一括して報告している会派の議員は会派の報告）。区議会議員選挙の結果は get_elections（全候補者の得票・投票区別と年代別の投票率）。
議員の発信媒体のフォロワー数などの時点の値と X の月ごとの投稿の数は get_media_stats。数え方・掲載の方針・訂正の窓口などサイトの「このサイトについて」の中身は get_rules。
統計・一覧に条件に合う値が無い時は、推測や別の統計の値で補わず、確認できていない旨を回答してください。計算した値（computed・value_is_computed）を伝える際は、計算した値であることと式・材料（computed.note）を添えてください。
回答を人に伝える際は、出典の URL と「AI で収集したデータであり、個々の内容は検証していない」ことを添えてください。
basis が「導出」の賛否は導出値です。特定の候補者への投票を勧める用途には使わないでください。
議員の発言の数や中身を比べる際は、在職期間（今の任期から議員になった人がいる。get_member の任期で確認）と役職（議長・副議長・委員長などの期間は質疑が少なくなる）によって差が出ることを考慮し、その旨を回答に添えてください。"""

READ_ONLY = ToolAnnotations(readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)


# ---------------------------------------------------------------------------
# 利用の数（道具の呼び出しごとに構造化ログを 1 行）
# ---------------------------------------------------------------------------
def _result_count(res: Any) -> int | None:
    """返した行の数：items（無ければ statistics〈統計の一覧〉・decisions・kinds〈施設の種類の一覧〉・fields〈分野の一覧〉・elections・
    sections〈get_rules のサイトの説明〉・topics〈get_rules の項目〉）の長さ。一覧の無い答え（get_member など）は 1"""
    body = getattr(res, "structured_content", None)
    if not isinstance(body, dict):
        try:
            body = json.loads(res.content[0].text)
        except Exception:
            return None
    if not isinstance(body, dict):
        return None
    for k in ("items", "statistics", "decisions", "kinds", "fields", "elections", "sections", "topics"):
        if isinstance(body.get(k), list):
            return len(body[k])
    return 1


def log_tool_call(tool: str, count: int | None, error: str | None, ms: float) -> None:
    """Cloud Logging がそのまま読む JSON の 1 行（標準出力）。ログベースの指標で道具ごとに数える（deploy/README.md）。
    書くのは道具の名前・返した件数・エラーの有無と種類・応答時間・データの版だけ。
    引数の中身・呼び出し元の IP・ヘッダーは書かない（道具の名前も、登録されている名前の時だけ）"""
    rec = {"severity": "WARNING" if error else "INFO", "message": f"mcp_tool_call {tool}",
           "event": "mcp_tool_call", "tool": tool, "result_count": count, "error": bool(error),
           "error_kind": error, "duration_ms": round(ms, 1),
           "data_version": (_meta or {}).get("data_version")}
    print(json.dumps(rec, ensure_ascii=False), flush=True)


class LoggedMCPServer(MCPServer):
    """call_tool の前後で時間を測り、1 行のログを出す（引数の検証で断った時・知らない道具の時も 1 行）"""

    async def call_tool(self, name, arguments, context=None):
        t0 = time.perf_counter()
        tool = name if self._tool_manager.get_tool(name) is not None else "(unknown)"
        try:
            res = await super().call_tool(name, arguments, context)
        except Exception as exc:
            kind = ("invalid_arguments" if isinstance(exc.__cause__, Exception) and type(exc.__cause__).__name__ == "ValidationError"
                    else type(exc).__name__)
            log_tool_call(tool, None, kind, (time.perf_counter() - t0) * 1000)
            raise
        err = "ToolResultError" if getattr(res, "is_error", False) else None
        log_tool_call(tool, None if err else _result_count(res), err, (time.perf_counter() - t0) * 1000)
        return res


mcp = LoggedMCPServer(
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
    """議員（と過去の区議選の候補者・2027年の区議選の立候補予定者）を名前・かな・会派で検索する。person_id を get_member・get_member_votes・get_pledges に使う。区長・区長選の候補者は含まない（get_mayor・get_mayor_elections）"""
    q = clean_text(query).replace(" ", "")
    fac = clean_text(faction, "faction")
    where = [f"NOT {MAYOR_ONLY_SQL}"]   # 区長選だけの人（区長を含む）は返さない（12/18 B15）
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
                   ["official_term_count は区議会の議員名簿に記載の当選回数（as_of の日現在）です。",
                    "区長・区長選挙の候補者は含みません。区長は get_mayor、区長選挙は get_mayor_elections で参照してください。"])


@mcp.tool(annotations=READ_ONLY)
def get_member(person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）")]) -> dict[str, Any]:
    """議員 1 人の全体：名前・任期・立候補と得票・次の選挙への本人の表明（立候補しない旨など）・会派と党籍・役職・経歴・職業の名乗り・委員会・連絡先（公表分）・発信媒体・未確認事項"""
    pid = check_id("person", person_id)
    with _Query() as c:
        ov = rows(c, "SELECT * FROM v_person_overview WHERE person_id = ?", [pid])
        if not ov:
            raise no_person(c, pid)
        if is_mayor_only(c, pid):
            raise not_member(pid)
        for k in ("is_mayor_incumbent", "mayor_candidacies"):
            ov[0].pop(k, None)
        ov[0]["current_faction"] = c.execute(f"SELECT {CURRENT_FACTION_SQL.format(pid='?')}", [pid]).fetchone()[0]
        person = rows(c, "SELECT id AS person_id, display_name, display_kana, birth_earliest, birth_latest, birth_text, "
                         "birth_estimated, source_id, note FROM person WHERE id = ?", [pid])[0]
        person["birth"] = span(person, "birth")
        # 生年月日の根拠と補足（サイトの年齢のバルーンと同じ fact_source の birth。根拠を先に。12/20 B22）
        person["birth_sources"] = rows(c, "SELECT source_id, role, note FROM fact_source WHERE target_table = 'person' AND target_id = ? "
                                          "AND target_column = 'birth' ORDER BY role <> '根拠', id", [pid])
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
        # 選挙ごとの状況（サイトの議員のページの選挙の表と同じ：定数・候補者の数・投票率・当選者の最少の得票・次点。12/18 B18）
        ctx = {r["election_id"]: r for r in rows(c, """SELECT s.election_id, s.seats, s.candidates, s.lowest_winner_votes, s.runner_up_votes,
                                                             e.turnout_pct, e.source_id FROM v_election_summary s JOIN election e ON e.id = s.election_id""")}
        for ca in cands:
            ca["endorsements"] = [{k: v for k, v in e.items() if k != "candidacy_id"} for e in endorse if e["candidacy_id"] == ca["candidacy_id"]]
            x = ctx.get(ca["election_id"])
            ca["election_context"] = {k: v for k, v in x.items() if k != "election_id"} if x else None
        intents = candidacy_intents(c, pid)
        e2027 = election_2027(c, pid)
        affs = rows(c,"""SELECT a.id AS affiliation_id, o.name AS org_name, o.kind AS org_kind, a.start_earliest, a.start_latest,
                                 a.start_text, a.start_estimated, a.end_earliest, a.end_latest, a.end_text, a.end_estimated,
                                 a.is_ongoing, a.basis, a.certainty, a.member_type, a.source_id
                            FROM affiliation a JOIN org o ON o.id = a.org_id
                           WHERE a.person_id = ? ORDER BY o.kind, a.start_earliest""", [pid])
        roles = rows(c, """SELECT r.id AS role_id, r.affiliation_id, r.title, r.start_earliest, r.start_latest, r.start_text, r.start_estimated,
                                  r.end_earliest, r.end_latest, r.end_text, r.end_estimated, r.is_ongoing, r.source_id
                             FROM org_role r JOIN affiliation a ON a.id = r.affiliation_id WHERE a.person_id = ?""", [pid])
        for r in affs + roles:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        # 幅の根拠（前後の版の保存記録など。サイトの議員のページと同じく fact_source の「根拠」）
        add_date_sources(c, "affiliation", affs, "affiliation_id")
        add_date_sources(c, "org_role", roles, "role_id")
        for r in roles:
            r.pop("role_id", None)
        # 党籍の根拠・反証・補足の注（サイトの議員のページの「党籍」と同じ。X の投稿の注は文を返さない。12/18 B18）
        pfacts = fact_notes(c, "affiliation", [a["affiliation_id"] for a in affs if a["org_kind"] == "政党"], ("根拠", "反証", "補足"))
        for a in affs:
            a["roles"] = [{k: v for k, v in r.items() if k != "affiliation_id"} for r in roles if r["affiliation_id"] == a["affiliation_id"]]
            if a["org_kind"] == "政党":
                a["facts"] = pfacts.get(a["affiliation_id"], [])
        career = rows(c, """SELECT id AS career_id, kind, organization, role, description, start_earliest, start_latest, start_text, start_estimated,
                                   end_earliest, end_latest, end_text, end_estimated, is_ongoing, source_id
                              FROM career WHERE person_id = ? ORDER BY start_earliest, id""", [pid])
        for r in career:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        add_date_sources(c, "career", career, "career_id")   # 同じ記載のある別の出典・時期の根拠（サイトと同じ。12/28 B40）
        for r in career:
            r.pop("career_id", None)
        occ = rows(c, """SELECT main, side, where_kind, where_detail, stated_earliest, stated_latest, stated_text, stated_estimated, source_id
                           FROM occupation_claim WHERE person_id = ? ORDER BY stated_earliest, id""", [pid])
        for r in occ:
            r["stated"] = span(r, "stated")
        comms = rows(c, """SELECT m.id AS member_row_id, cm.name AS committee, cm.kind, cm.fiscal_year, m.role, m.start_earliest, m.start_latest, m.start_text,
                                  m.start_estimated, m.end_earliest, m.end_latest, m.end_text, m.end_estimated, m.is_ongoing, m.source_id
                             FROM committee_member m JOIN committee cm ON cm.id = m.committee_id
                            WHERE m.person_id = ? ORDER BY m.start_earliest DESC, cm.name""", [pid])
        for r in comms:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        add_date_sources(c, "committee_member", comms, "member_row_id")
        for r in comms:
            r.pop("member_row_id", None)
        contacts = rows(c, "SELECT kind, value, published_by, as_of, source_id FROM contact WHERE person_id = ? ORDER BY kind", [pid])
        media = rows(c, """SELECT id AS account_id, platform, url, handle, display_name, is_personal, state, verified_how, source_id
                             FROM media_account WHERE person_id = ? ORDER BY platform, url""", [pid])
        # フォロワー数などの時点の値（サイトの議員のページの「Web・SNS」の数と同じ。12/18 B18）
        aids = [m["account_id"] for m in media]
        snaps = rows(c, f"""SELECT media_account_id, as_of, followers, posts_count, source_id FROM media_snapshot
                             WHERE media_account_id IN ({','.join('?' * len(aids))}) ORDER BY as_of, id""", aids) if aids else []
        for m in media:
            m["verified_how"] = old_ids_to_new(m["verified_how"])
            m["latest"] = latest_metric(m["platform"], [s for s in snaps if s["media_account_id"] == m["account_id"]])
            m.pop("account_id")
        # 議会による処分（サイトの議員のページと同じ：議決の記録と、根拠・補足の出典の注。12/18 B18）
        sanctions = rows(c, """SELECT sa.id AS sanction_id, sa.decided_on, sa.kind, sa.kind_detail, sa.reason_summary, sa.decision_id,
                                      d.vote_text, COALESCE(d.source_id, sa.source_id) AS decision_source_id, sa.source_id
                                 FROM sanction sa LEFT JOIN decision d ON d.id = sa.decision_id WHERE sa.person_id = ? ORDER BY sa.decided_on""", [pid])
        sfacts = fact_notes(c, "sanction", [s["sanction_id"] for s in sanctions], ("根拠", "反証", "補足"))
        for s in sanctions:
            s["evidence"] = sfacts.get(s.pop("sanction_id"), [])
        ext = rows(c, "SELECT system, value, url, source_id FROM external_id WHERE person_id = ? ORDER BY system, id", [pid])
        # 議席の移り変わり（サイトと同じく任期の注の「8番（2019-05-28〜…）」から）
        seat_hist = []
        for (note,) in c.execute("SELECT note FROM term WHERE person_id = ? ORDER BY start_earliest", [pid]).fetchall():
            for mm in re.finditer(r"(\d+)番（(\d{4}-\d\d-\d\d)〜([^）]*)）", note or ""):
                seat_hist.append({"seat": int(mm.group(1)), "from": mm.group(2), "to": mm.group(3) or None})
        counts = {
            "speeches": c.execute(f"SELECT count(*) FROM speech WHERE person_id = ? AND kind NOT IN ({EXCLUDED_SQL})",
                                  [pid, *EXCLUDED_KINDS]).fetchone()[0],
            "pledge_items": c.execute("SELECT count(*) FROM pledge_item pi JOIN candidacy ca ON ca.id = pi.candidacy_id "
                                      "WHERE ca.person_id = ?", [pid]).fetchone()[0],
            "open_items_unresolved": c.execute("SELECT count(*) FROM open_item WHERE person_id = ? AND status = '未解決'", [pid]).fetchone()[0],
            "petitions_as_introducer": c.execute("SELECT count(DISTINCT p.petition_key) FROM petition_introducer i JOIN petition p ON p.id = i.petition_id "
                                                 "WHERE i.person_id = ? AND i.status = '紹介議員'", [pid]).fetchone()[0],
            "activities_counted": c.execute("SELECT count(*) FROM activity_judgment WHERE person_id = ? AND rubric_version_id = ? AND verdict = '数える'",
                                            [pid, ACTIVITY_RV]).fetchone()[0],
            "expense_reports": c.execute("SELECT count(*) FROM expense_report WHERE person_id = ?", [pid]).fetchone()[0],
            "meetings_attended": c.execute("SELECT count(*) FROM meeting_attendance WHERE person_id = ? AND status = '出席'", [pid]).fetchone()[0],
            "meetings_absent": c.execute("SELECT count(*) FROM meeting_attendance WHERE person_id = ? AND status = '欠席'", [pid]).fetchone()[0],
        }
        counts["honkaigi_attendance"] = honkaigi_attendance(c, pid)
        # 未確認事項はサイトの議員のページと同じく全部（12/18 B18 で 20 件までの上限を外した）
        open_items = rows(c, "SELECT id, question, reason, opened_on FROM open_item WHERE person_id = ? AND status = '未解決' ORDER BY id", [pid])
        speech_summary = speech_counts(c, pid)
        past = past_member_note(c, pid)
    body = {"member": {**ov[0], **person, "names": names, "terms": terms_, "seat_history": seat_hist, "candidacies": cands,
                       "candidacy_intents": intents, "election_2027": e2027, "affiliations": affs,
                       "career": career, "occupation_claims": occ, "committees": comms, "contacts": contacts,
                       "media_accounts": media, "external_ids": ext, "sanctions": sanctions,
                       "counts": counts, "speech_summary": speech_summary, "open_items": open_items}}
    return respond(body, past + ["日付を幅でしか特定できないものは「最も早い日〜最も遅い日（元の表記）」で示します。終了日はその日を含みません（任期満了が 4/30 の場合は 5/1）。",
                          "birth は生年月日（幅でしか分からない時は幅）、birth_sources はその根拠・補足の出典と注です。",
                          "open_items は、公開情報で確認できなかった事項（未確認事項）です。不明な事項は推測で補っていません。",
                          NOTE_SPEECH_COUNT, NOTE_PROCEDURAL,
                          "counts の petitions_as_introducer は、会議録で紹介議員として言及された請願の件数（平成23年5月以降）です。",
                          NOTE_ACTIVITY_COUNT,
                          "date_source_ids は、日付の幅の根拠とした出典（会派構成のページの前後の版の保存記録など）です。career では、同じ記載のある別の出典（2019年と2023年の選挙公報など）も含みます。",
                          "affiliations の政党（党籍）の facts は根拠・反証・補足の出典の注です。" + NOTE_X_NOTE,
                          "candidacies の election_context はその選挙の定数・候補者の数・投票率・当選者の最少の得票・次点の得票です。",
                          NOTE_INTENT, NOTE_ELECTION_2027,
                          "media_accounts の latest はフォロワー数など（X・Instagram はフォロワー、YouTube は登録者、それ以外は投稿の数）の as_of の時点の値です。",
                          "sanctions は議会による処分（議決の記録 vote_text と、理由などの出典の注 evidence）です。",
                          "counts の meetings_attended・meetings_absent は会議録の出席者・欠席者の欄の記載の数（委員会を含む会議ごと。一覧は get_meetings）、"
                          "expense_reports は本人の名前の政務活動費の報告の数です（会派として一括して報告している会派の議員は 0。get_expenses は会派の報告を返します）。",
                          NOTE_HONKAIGI,
                          "賛否は get_member_votes、質問・質疑の一覧は get_member_speeches、発言の検索は search_speeches、公約は get_pledges、"
                          "紹介議員になった請願は get_member_petitions、議会の外の活動は get_member_activities、政務活動費は get_expenses、"
                          "会派の態度表明は get_orgs、出欠は get_meetings、SNS の数の移り変わりは get_media_stats、"
                          "2027年の選挙の立候補予定者（政党の発表）は get_candidates で参照できます。"])


# 本会議の欠席・退席を日数で（12/28 B40。サイトの議員のページの「本会議の出欠」と同じ数え方。ui/site_v1/tools/person_json.py の votes.attendance）
NOTE_HONKAIGI = ("honkaigi_attendance は本会議の出欠を開会日の日数で数えたものです（任期ごと）。recorded_days は会議録の出席議員・欠席議員の欄に名前のある日数、"
                 "absent_days はそのうち欠席の日数、absent_votes は欠席した日に議決された議案の件数（absent_vote_days 日分）、walkout_days・walkout_votes は出席した日の採決の際に退席した日数と件数です。"
                 "欠席を伝える際は、議案の件数ではなく日数を先に示してください。欠席の理由は会議録に記載がありません。")


def honkaigi_attendance(c: sqlite3.Connection, pid: str) -> list[dict]:
    """本会議の欠席・退席の日数と、その日の議決の件数（任期ごと）"""
    start = term_start_of(c, pid)
    if not start:
        return []
    att = rows(c, """SELECT DISTINCT m.held_on, a.status FROM meeting_attendance a JOIN meeting m ON m.id = a.meeting_id
                      WHERE a.person_id = ? AND m.body_kind = '本会議'""", [pid])
    seen: dict[str, dict] = {}
    for v in rows(c, """SELECT v.decision_id, v.display_text, d.decided_latest AS day FROM v_person_vote v JOIN decision d ON d.id = v.decision_id
                         WHERE v.person_id = ? ORDER BY v.decision_id, v.basis_rank""", [pid]):
        seen.setdefault(v["decision_id"], v)
    out = []
    for label, inside in (("今の任期", lambda d: d >= start), ("前の任期", lambda d: d < start)):
        days = {a["held_on"] for a in att if inside(a["held_on"])}
        if not days:
            continue
        ab = [v["day"] for v in seen.values() if v["display_text"].startswith("欠席") and inside(v["day"])]
        wo = [v["day"] for v in seen.values() if v["display_text"].startswith("退席") and inside(v["day"])]
        out.append({"term": label, "recorded_days": len(days), "absent_days": len({a["held_on"] for a in att if a["status"] == "欠席" and inside(a["held_on"])}),
                    "absent_votes": len(ab), "absent_vote_days": len(set(ab)), "walkout_days": len(set(wo)), "walkout_votes": len(wo),
                    "first_day": min(days), "last_day": max(days)})
    return out


# 次の選挙への本人の表明（12/20 B21。サイトの議員のページの「任期」の行と同じ。政党の発表 get_candidates・立候補の届出 candidacies とは別）
NOTE_INTENT = ("candidacy_intents は、議員本人がブログ・SNS などで表明した次の選挙への立候補の意向（intent が「立候補しない」など）です。"
               "summary は運営者が書いた要旨で、本人の文ではありません。政党の発表（get_candidates）・立候補の届出ではありません。"
               "stated は表明の日（幅は「最も早い日〜最も遅い日」）、source_id が本人の表明、other_sources はほかの出典（本人の X での告知など）です。")


def candidacy_intents(c: sqlite3.Connection, pid: str) -> list[dict]:
    """次の選挙への本人の表明（撤回したものも status つきで返す）"""
    items = rows(c, """SELECT ci.id AS intent_id, ci.election_id, e.name AS election, e.vote_date, ci.intent, ci.status,
                              ci.stated_earliest, ci.stated_latest, ci.stated_text, ci.stated_estimated, ci.summary, ci.note, ci.source_id
                         FROM candidacy_intent ci JOIN election e ON e.id = ci.election_id
                        WHERE ci.person_id = ? ORDER BY ci.stated_earliest, ci.id""", [pid])
    for i in items:
        i["stated"] = span(i, "stated")
        i["other_sources"] = rows(c, "SELECT source_id, role, note FROM fact_source WHERE target_table = 'candidacy_intent' AND target_id = ? "
                                     "ORDER BY id", [i.pop("intent_id")])
    return items


# 2027年の選挙の状況（12/28 B41。サイトの議員のページの「2027年の選挙」の行・立候補予定者のページの表と同じ）
NOTE_ELECTION_2027 = ("election_2027 は、政党の公式の発表（announcements。立候補の届出ではありません）と、本人の表明・公開している政策を探した結果（checks。searched は探した所）です。"
                      "result が「見つかっていない」は、公開情報を探しても見つからなかったという意味で、立候補しない・政策が無いという意味ではありません。"
                      "公開している政策の中身は get_pledges（kind=\"いま公開している政策\"）で参照できます。")


def election_2027(c: sqlite3.Connection, pid: str) -> dict:
    return {"announcements": rows(c, """SELECT cd.election_kind, o.name AS party, e.kind, e.announced_on, e.source_id FROM announced_endorsement e
                                          JOIN org o ON o.id = e.org_id JOIN announced_candidate cd ON cd.id = e.candidate_id
                                         WHERE cd.person_id = ? AND cd.status = '予定' ORDER BY e.announced_on, o.name""", [pid]),
            "checks": rows(c, "SELECT topic, result, searched, checked_on, source_id, note FROM election_check WHERE person_id = ? AND election_id = 'E2027' ORDER BY topic", [pid])}


def add_date_sources(c: sqlite3.Connection, table: str, items: list[dict], key: str) -> None:
    """行の日付の幅の根拠（fact_source の role＝根拠）を date_source_ids に。サイトの議員のページと同じ"""
    ids = [i[key] for i in items if i.get(key)]
    if not ids:
        return
    got: dict[str, list[str]] = {}
    for f in rows(c, f"SELECT target_id, source_id FROM fact_source WHERE target_table = ? AND role = '根拠' "
                     f"AND target_id IN ({','.join('?' * len(ids))}) ORDER BY id", [table, *ids]):
        lst = got.setdefault(f["target_id"], [])
        if f["source_id"] not in lst:
            lst.append(f["source_id"])
    for i in items:
        own = i.get("source_id")
        extra = [x for x in got.get(i.get(key), []) if x != own]
        if extra:
            i["date_source_ids"] = extra


# 議会の外の活動（サイトの議員のページの「その他の活動」と同じ版の判定・同じ数え方。ui/site_v1/tools/person_json.py）
ACTIVITY_RV = "RV0010"   # 暫定版 第8版（12/28 B39。来訪・面会などと、行われている最中の本人の発信がある行事を数える）。前は RV0009（第7版。12/24 B33。講演・勉強会・視察・ボランティア・町を歩いて回る活動を数える）。前は RV0008（第6版。12/18 B17。家族として出た行事・家族の用事は数えない）。前は RV0007（第5版。12/18 B13。地域や団体の催し・集まりに出向いたこと自体を数える：総会・懇親会・同窓会・スポーツ・ラジオ体操・説明会など）。前は RV0006（第4版。12/18 B12 招かれた催し・観覧）・RV0005（第3版。12/16 R49 議長の公務）・RV0004（第2版）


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


# 活動の種類の表示。値「公務の視察・見学」は、数える視察にも付いているので「視察・見学」と出す（サイトと同じ。12/24 B33）
ACTIVITY_KIND_LABEL = {"公務の視察・見学": "視察・見学"}
ACTIVITY_VERDICTS = ("数える", "保留", "数えない", "参考（公務）", "参考（本業）")
# 確認できた範囲の表示（列挙の値 media_collection.completeness を、取り方の言葉を使わない表示にする。サイトと同じ。12/16 R51K）
COMPLETENESS_LABEL = {"取り切った": "確認済み", "一部": "一部", "未取得": "未確認"}
NOTE_ACTIVITY_COUNT = ("activities_counted は、議員本人が公開した発信（ブログ・X・ホームページなど）から、運営者が定めた暫定の数え方で"
                       "「数える」と判定した議会の外の活動の件数です。収集した範囲の発信だけを数えており、発信の多い議員ほど多くなります。"
                       "内訳と一覧は get_member_activities で参照できます。")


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


def minutes_status(note: str | None, has_text: bool) -> str:
    """会議録の状況（サイトの質問の一覧の「会議録は区議会のサイトに未掲載です（…時点）」と同じ）"""
    if has_text:
        return "掲載"
    m = re.search(r"未掲載。(\d{4}-\d{2}-\d{2}) 時点", note or "")
    return f"未掲載（{m.group(1)} 時点）" if m else "原文なし"


def fix_decided(i: dict) -> dict:
    """議決の日が 1 つに決まらない議決（会議録・結果のページが未公開）は、decided_on を空にして、幅の文 decided_text を返す（12/29 B48）"""
    first, words = i.pop("decided_from"), i.pop("decided_words")
    if first != i["decided_on"]:
        i["decided_on"], i["decided_text"] = None, words
    return i


def newsletters_by_session(c: sqlite3.Connection, sids: list[str]) -> dict[str, dict]:
    """会期 → その会期の議決・一般質問の要旨を載せた区議会だより（号・発行日・出典。PDF の URL は sources。12/29 B48）"""
    ids = sorted({s for s in sids if s})
    if not ids:
        return {}
    return {r.pop("sid"): r for r in rows(c, f"""SELECT ss.id AS sid, n.number, n.published_on, n.source_id FROM session ss JOIN newsletter n ON n.id = ss.newsletter_id
                                                  WHERE ss.id IN ({','.join('?' * len(ids))})""", ids)}


def stance_sources(c: sqlite3.Connection, st: list[dict]) -> list[dict]:
    """会派の態度の要旨が、区議会だよりの欄を短くまとめた文の時に、印とその出典を付ける（12/29 B49）"""
    ids = [s["fs_id"] for s in st]
    src: dict[str, list[str]] = {}
    for r in rows(c, f"SELECT target_id, source_id FROM fact_source WHERE target_table = 'faction_stance' AND target_column = 'summary' "
                     f"AND target_id IN ({','.join('?' * len(ids))}) ORDER BY id", ids) if ids else []:
        src.setdefault(r["target_id"], []).append(r["source_id"])
    for s in st:
        got = src.get(s.pop("fs_id"))
        if got:
            s["summary_is_paraphrase"], s["summary_source_ids"] = True, got
    return st


def term_start_of(c: sqlite3.Connection, pid: str) -> str | None:
    ts = rows(c, "SELECT start_earliest, is_ongoing FROM term WHERE person_id = ? ORDER BY start_earliest", [pid])
    if not ts:
        return None
    cur = next((t for t in ts if t["is_ongoing"]), None)
    if cur:
        return cur["start_earliest"]
    # 続いている任期の無い人（今の議員ではない人）は、区議会の今の任期の始まり。これより前がすべて「前の任期」になる（12/29 B45。前は最後の任期を今の任期と数えていた）
    return c.execute("""SELECT max(t.start_earliest) FROM term t JOIN candidacy ca ON ca.id = t.candidacy_id JOIN election e ON e.id = ca.election_id
                         WHERE t.is_ongoing AND e.office = '区議会議員'""").fetchone()[0]


# 今の議員ではないが任期の記録がある人（2027年の立候補予定者のうち、2019年5月より後に議員だった人。12/29 B45）の答えに付ける注
NOTE_PAST_MEMBER = ("この人は今の議員ではありません。質問・質疑・賛否・出欠の記録は、前の任期（2019年5月〜2023年4月）の分です。this_term が null なのは、今の任期に在職していないためです（0 件ではありません）。"
                    "それより前の任期の質問・賛否は収集していません。")


def past_member_note(c: sqlite3.Connection, pid: str) -> list[str]:
    r = c.execute("SELECT count(*), max(is_ongoing) FROM term WHERE person_id = ?", [pid]).fetchone()
    return [NOTE_PAST_MEMBER] if r[0] and not r[1] else []


def speech_counts(c: sqlite3.Connection, pid: str) -> dict:
    """一般質問・委員会での質疑の件数（任期ごと）。サイトの議員のページと同じ数え方"""
    start = term_start_of(c, pid)
    in_office = bool(c.execute("SELECT max(is_ongoing) FROM term WHERE person_id = ?", [pid]).fetchone()[0])
    allsp = rows(c, "SELECT s.kind, m.held_on FROM speech s JOIN meeting m ON m.id = s.meeting_id WHERE s.person_id = ?", [pid])
    sp = [s for s in allsp if s["kind"] not in EXCLUDED_KINDS]

    def count(items):
        this = sum(1 for s in items if start and s["held_on"] and s["held_on"] >= start)
        return {"total": len(items), "this_term": this if start and in_office else None,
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
        check_member(c, pid)
        summary = speech_counts(c, pid)
        past = past_member_note(c, pid)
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
                   COALESCE(s.minutes_url, m.minutes_url) AS minutes_url, s.summary_url, s.source_id, s.note AS speech_note, m.session_id AS sid
              FROM {frm}
             WHERE {w}
             ORDER BY m.held_on DESC, s.order_in_day DESC, s.id DESC
             LIMIT ? OFFSET ?""", list(GENERAL_KINDS) + args + [limit, offset])
        ids = [i["speech_id"] for i in items]
        tps = rows(c, f"SELECT speech_id, topic FROM speech_topic WHERE speech_id IN ({','.join('?' * len(ids))}) "
                      "ORDER BY speech_id, seq", ids) if ids else []
        nls = newsletters_by_session(c, [i["sid"] for i in items if i["category"] == "一般質問"])
    for i in items:
        sid = i.pop("sid")
        if i["category"] == "一般質問":
            i["newsletter"] = nls.get(sid)
        i["topics"] = [t["topic"] for t in tps if t["speech_id"] == i["speech_id"]]
        t = re.sub(r"\s+", " ", i.pop("first_remark") or "").strip()
        i["opening"] = (t[:OPENING_CHARS] + ("…" if len(t) > OPENING_CHARS else "")) or None
        i["minutes_status"] = minutes_status(i.pop("speech_note"), bool(t))
    return respond({"person_id": pid, "summary": summary,
                    "filter": {"kind": kind, "period": period, "date_from": d0, "date_to": d1},
                    "items": items, "paging": paging(limit, offset, len(items), total)},
                   past + [NOTE_SPEECH_COUNT, NOTE_PROCEDURAL,
                    "topics は一般質問・代表質問の項目（区議会の本会議の結果の「主な質問項目」、結果が未掲載の会期は質問事項の一覧の文言）、opening は会議録の最初の発言の冒頭です。全文は get_speech で確認してください。"
                    "minutes_status が「未掲載」のものは会議録がまだ無く、質問の日と項目だけを掲載しています（opening は空）。"
                    "newsletter は、一般質問の要旨（区議会の記載）を載せた区議会だよりの号です（本サイトは要旨を転載していません）。",
                    NOTE_SPEECH])


@mcp.tool(annotations=READ_ONLY)
def get_member_activities(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）")],
    verdict: Annotated[Literal["すべて", "数える", "保留", "数えない", "参考（公務）", "参考（本業）"],
                       Field(description="判定で絞り込む（数える・保留・数えない・参考（公務）・参考（本業）・すべて）")] = "数える",
    year: Annotated[int | None, Field(ge=2015, le=2030, description="活動の年（例 2025）。指定しないとすべての年")] = None,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議員 1 人の議会の外の活動：運営者の暫定の数え方による件数（判定ごと・種類 × 年）と、活動の一覧（新しい順。要約・判定と理由・出典つき）"""
    pid = check_id("person", person_id)
    with _Query() as c:
        check_member(c, pid)
        rv = rows(c, """SELECT rv.id, r.name, rv.version, rv.status, rv.body FROM rubric_version rv JOIN rubric r ON r.id = rv.rubric_id
                         WHERE rv.id = ?""", [ACTIVITY_RV])[0]
        head = rv["body"].splitlines()[0] if rv["body"] else ""
        mm = re.search(r"（([^）]*)）\s*$", head)
        counts = rows(c, "SELECT year, kind, verdict, n FROM v_activity_count WHERE person_id = ? AND rubric_version_id = ?", [pid, ACTIVITY_RV])
        for x in counts:
            x["kind"] = ACTIVITY_KIND_LABEL.get(x["kind"], x["kind"])
        years = sorted({x["year"] for x in counts if x["year"] is not None})
        by_verdict: dict[str, dict] = {}
        by_kind: dict[str, dict] = {}
        for x in counts:
            v = by_verdict.setdefault(x["verdict"], {"verdict": x["verdict"], "total": 0, "by_year": {}})
            v["total"] += x["n"]
            v["by_year"][str(x["year"])] = v["by_year"].get(str(x["year"]), 0) + x["n"]
            if x["verdict"] == "数える":
                k = by_kind.setdefault(x["kind"], {"kind": x["kind"], "total": 0, "by_year": {}})
                k["total"] += x["n"]
                k["by_year"][str(x["year"])] = k["by_year"].get(str(x["year"]), 0) + x["n"]
        summary = {
            "rubric": {"id": rv["id"], "name": rv["name"], "label": mm.group(1) if mm else rv["version"], "status": rv["status"]},
            "years": years,
            "total_counted": by_verdict.get("数える", {}).get("total", 0),
            "total_judged": sum(v["total"] for v in by_verdict.values()),
            "by_verdict": [by_verdict[v] for v in ACTIVITY_VERDICTS if v in by_verdict],
            "counted_by_kind": sorted(by_kind.values(), key=lambda k: (-k["total"], k["kind"])),
        }
        colls = rows(c, """SELECT ma.platform, ma.url, mc.from_date, mc.to_date, mc.completeness, mc.source_id
                             FROM media_collection mc JOIN media_account ma ON ma.id = mc.media_account_id
                            WHERE ma.person_id = ? ORDER BY ma.id, mc.from_date""", [pid])
        for cl in colls:
            cl["completeness"] = COMPLETENESS_LABEL.get(cl["completeness"], cl["completeness"])
        where, args = ["j.person_id = ?", "j.rubric_version_id = ?"], [pid, ACTIVITY_RV]
        if verdict != "すべて":
            where.append("j.verdict = ?")
            args.append(verdict)
        if year is not None:
            where.append("substr(COALESCE(a.start_earliest, a.start_latest), 1, 4) = ?")
            args.append(str(year))
        w = " AND ".join(where)
        frm = "activity_judgment j JOIN activity a ON a.id = j.activity_id JOIN source s ON s.id = a.source_id"
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT a.id AS activity_id, a.start_earliest, a.start_latest, a.start_text, a.kind, a.title, a.place,
                   (SELECT ap.role FROM activity_participant ap WHERE ap.activity_id = a.id AND ap.person_id = j.person_id
                     ORDER BY ap.id LIMIT 1) AS role,
                   j.verdict, j.reason, a.source_id, s.publisher AS src_publisher, s.url AS src_url
              FROM {frm}
             WHERE {w}
             ORDER BY COALESCE(a.start_earliest, a.start_latest) DESC, a.id DESC
             LIMIT ? OFFSET ?""", args + [limit, offset])
        ids = [i["activity_id"] for i in items]
        reps = rows(c, f"""SELECT ar.activity_id, ar.source_id, s.publisher, s.url FROM activity_report ar JOIN source s ON s.id = ar.source_id
                            WHERE ar.activity_id IN ({','.join('?' * len(ids))}) ORDER BY ar.posted_on, ar.id""", ids) if ids else []
        # 要約は人 × 活動に 1 つ（順は v_activity_summary_candidate。題の繰り返しだけの物は次の候補に替える。サイトの議員のページと同じ）
        cands: dict[str, list] = {}
        for s in rows(c, f"""SELECT activity_id, summary, is_alternative FROM v_activity_summary_candidate
                              WHERE person_id = ? AND activity_id IN ({','.join('?' * len(ids))}) ORDER BY activity_id, rank_no""", [pid, *ids]) if ids else []:
            cands.setdefault(s["activity_id"], []).append((s["summary"], s["is_alternative"]))
    for i in items:
        i["kind"] = ACTIVITY_KIND_LABEL.get(i["kind"], i["kind"])
        i["summary"] = None if i["verdict"] == "参考（本業）" else pick_summary(i["title"], i["place"], cands.get(i["activity_id"]))
        rs = [r for r in reps if r["activity_id"] == i["activity_id"]]
        from_x = is_x(i.pop("src_publisher"), i.pop("src_url")) or any(is_x(r["publisher"], r["url"]) for r in rs)
        i["date"] = span({"d_earliest": i.pop("start_earliest"), "d_latest": i.pop("start_latest")}, "d")
        st = i.pop("start_text")
        # X の投稿から取った活動は、日付の書き方の文（投稿の言い方）を出さない。本業の活動は場所を出さない（サイトと同じ）
        i["date_note"] = st if (st and not from_x) else None
        if i["verdict"] == "参考（本業）":
            i["place"] = None
        rids = []
        for r in rs:
            if r["source_id"] != i["source_id"] and r["source_id"] not in rids:
                rids.append(r["source_id"])
        i["report_source_ids"] = rids[:3]
        if len(rids) > 3:
            i["more_report_sources"] = len(rids) - 3
    return respond({"person_id": pid, "summary": summary,
                    "collections": colls,
                    "filter": {"verdict": verdict, "year": year},
                    "items": items, "paging": paging(limit, offset, len(items), total)},
                   ["件数は、議員本人が公開した発信から、運営者が定めた暫定の数え方で AI が判定した値です（数え方は今後見直すことがあります）。"
                    "数え方の本文はサイトの「このサイトについて」にあります。",
                    "議長の在任中に議長として行った公務（特別区議会議長会など）は「数える」に含めています（議長は本会議・委員会での発言が少なくなるため。"
                    "副議長の公務は含みません）。ほかの議会の公務（委員会の行政視察など）は参考（公務）です。"
                    "議長の公務の kind は元の種類（その他・視察・見学など）のままです。",
                    "招かれて、または議員として訪れた催しと、区内で開かれた学校・地域の催しへの来場（観覧・見学を含む）は「数える」に含めています（kind は祭り・地域行事）。"
                    "地域や団体の催し・集まりに出向いたこと自体も「数える」に含めています（総会・懇親会・新年会への出席〈来賓を含む〉、同窓会や地域の仲間の会、町会などのラジオ体操、地域やリーグのスポーツへの出場や観戦、祭り・公演・展示への来場、区などの説明会・推進大会・見学会など。kind は祭り・地域行事など）。同じ日に別々の催し・集まりに出たものは、それぞれ 1 件です。",
                    "講演会・勉強会・研修などへの参加・登壇・主催、視察・施設の見学（委員会の行政視察などの議会の公務を除く）、ボランティアの活動、町を歩いて回ってあいさつや意見の聞き取りなどをした活動、来訪・面会・打合せ・意見交換・聞き取り・あいさつの訪問も「数える」に含めています（kind は その他・視察・見学 など）。",
                    "行われている最中の本人の発信がある行事は、本人が参加・出席したとの記載がなくても「数える」に含めています（reason にその旨を記載し、role は 不明 です）。",
                    "政党・後援会などの政治活動の集まり（本人が演説やビラ配りをした街頭演説は数えます）、社会運動の集会・行進、審議会などの会議、メディアへの出演や配信、オンラインでの参加、催し・集まりの要素のない私的な用事（店での買い物、私的な食事、旅行、個人の参拝、一人での観光や区外の博物館の見学など）は保留です。",
                    "家族として出た行事と家族の用事（家族が通う学校・園・教室や家族が入るクラブ・チームの行事に保護者・家族として出たもの、家族が出る催しへの付き添い、家族での行楽・外出、家族の祝い事など）は「数えない」です。ただし、来賓として招かれたものと、PTA・町会・地域の団体などの役員・運営として出たものは数え、区内で開かれた地域・学校・区などの催しに本人が来場したものは家族が一緒でも数えます。",
                    "collections は、発信を収集した媒体と期間です（completeness は 確認済み・一部・未確認）。収集した範囲の発信だけを数えており、発信の多い議員ほど件数が多くなります。"
                    "件数を比べる際はその旨を添えてください。",
                    "summary は本人の発信をもとに運営者が短くまとめた要約で、本人の文の引用ではありません。発信が複数ある活動は、原則として、参加・実施の様子が分かる発信のうち最も早いものの要約です（中身の記載がない発信だけの活動と、参考（本業）の活動は null）。",
                    "reason は判定の理由を運営者が書き直した文で、発信の本文の引用ではありません。本文は出典（sources の URL）で確認してください。",
                    "date は活動の日（幅でしか分からないものは「最も早い日〜最も遅い日」）、date_note は日付の補足です。"
                    "role は本人の関わり方（参加・来賓・主催・運営・観覧・相談への対応・不明）です。"])


def is_x(publisher: str | None, url: str | None) -> bool:
    return publisher == "X" or re.match(r"https?://(x|twitter)\.com/", url or "") is not None


@mcp.tool(annotations=READ_ONLY)
def search_bills(
    query: Query = "",
    year: Annotated[int | None, Field(ge=2000, le=2100, description="会期の年")] = None,
    kind: Annotated[str, Field(max_length=10, description="議案・請願・陳情・発議・報告・諮問・その他")] = "",
    divided_only: Annotated[bool, Field(description="全会一致でなかった議決のみ")] = False,
    submitter: Annotated[Literal["", "区長", "議員", "委員会"], Field(description="提出者で絞り込む（区長＝区長が出した議案。空ならすべて）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議案・請願などを件名で検索する（新しい順）。bill_id を get_bill_votes に使う。submitter="区長" で区長が出した議案だけ"""
    ts = terms(clean_text(query))
    where, args = ["1 = 1"], []
    if submitter:
        where.append("b.submitter = ?")
        args.append(submitter)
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
            SELECT b.id AS bill_id, b.number, b.kind, b.submitter, b.title, s.name AS session,
                   (SELECT d.result FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS result,
                   (SELECT d.decided_latest FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS decided_on,
                   (SELECT d.decided_earliest FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS decided_from,
                   (SELECT d.decided_text FROM decision d WHERE d.bill_id = b.id ORDER BY d.decided_latest DESC LIMIT 1) AS decided_words,
                   (SELECT min(d.is_unanimous) FROM decision d WHERE d.bill_id = b.id) AS is_unanimous,
                   b.source_id
              FROM bill b JOIN session s ON s.id = b.session_id
             WHERE {w}
             ORDER BY s.start_date DESC, b.id DESC
             LIMIT ? OFFSET ?""", args + [limit, offset])
    return respond({"items": [fix_decided(i) for i in items], "paging": paging(limit, offset, len(items), total)})


@mcp.tool(annotations=READ_ONLY)
def get_bill_votes(bill_id: Annotated[str, Field(max_length=10, description="議案の ID（例 B000002）")]) -> dict[str, Any]:
    """議案 1 件の議決と賛否：会派ごとの賛否（公式の記録）と、議員ごとの賛否（記録・導出。basis を見る）"""
    bid = check_id("bill", bill_id)
    with _Query() as c:
        bill = rows(c, """SELECT b.id AS bill_id, b.number, b.kind, b.submitter, b.title, b.summary, s.name AS session, b.source_id
                            FROM bill b JOIN session s ON s.id = b.session_id WHERE b.id = ?""", [bid])
        if not bill:
            raise ToolError(f"該当する議案がありません: {bid}")
        ss = c.execute("SELECT s.results_status, s.results_checked_on, s.id FROM bill b JOIN session s ON s.id = b.session_id WHERE b.id = ?", [bid]).fetchone()
        bill[0]["newsletter"] = newsletters_by_session(c, [ss[2]]).get(ss[2])   # この会期を載せた区議会だより（12/29 B48）
        decs = rows(c, """SELECT d.id AS decision_id, m.name AS meeting, m.held_on, d.decided_earliest, d.decided_latest, d.decided_text,
                                 d.decided_estimated, d.result, d.is_unanimous, d.ballot, d.yes_count, d.no_count, d.vote_text,
                                 m.minutes_url, d.source_id
                            FROM decision d LEFT JOIN meeting m ON m.id = d.meeting_id
                           WHERE d.bill_id = ? ORDER BY d.decided_earliest, d.id""", [bid])
        prev_term = any((d["decided_latest"] or "9999") < "2023-05-01" for d in decs)   # 前の任期の議決か（12/29 B45。span が日付の列を取り除く前に見る）
        for d in decs:
            d["decided"] = span(d, "decided")
            d["faction_votes"] = rows(c, """SELECT fv.id AS fv_id, fv.org_id, o.name AS faction, fv.label_at_time, fv.choice, fv.note, fv.source_id
                                              FROM faction_vote fv JOIN org o ON o.id = fv.org_id
                                             WHERE fv.decision_id = ? ORDER BY fv.choice, o.name""", [d["decision_id"]])
            # 反対の理由（サイトの議員のページの「会派として反対した議案」と同じ出典の注。12/18 B18）
            why = fact_notes(c, "faction_vote", [f["fv_id"] for f in d["faction_votes"]], ("理由",))
            for f in d["faction_votes"]:
                rs = why.get(f.pop("fv_id"), [])
                if rs:
                    f["reasons"] = rs
            # 議決の日などの根拠の出典（サイトの議案のページの出典と同じ）と、この議決への会派の態度表明
            d["other_source_ids"] = [r["source_id"] for r in rows(c, """SELECT DISTINCT source_id FROM fact_source WHERE target_table = 'decision'
                                                                      AND target_id = ? AND source_id <> COALESCE(?, '') ORDER BY source_id""",
                                                                   [d["decision_id"], d["source_id"]])]
            # それぞれの出典のどこに何が載っているか（区議会だよりは号の面と、結果の書き方の違いなど。サイトの議案のページの出典のバルーンと同じ。12/29 B49）
            d["source_details"] = rows(c, """SELECT source_id, locator, note FROM fact_source WHERE target_table = 'decision' AND target_id = ?
                                                AND (locator IS NOT NULL OR note IS NOT NULL) ORDER BY id""", [d["decision_id"]])
            st = rows(c, """SELECT o.name AS faction, fs.org_id, fs.subject, fs.stance, fs.speaker_person_id, p.display_name AS speaker, fs.summary, fs.source_id, fs.id AS fs_id
                              FROM faction_stance fs JOIN org o ON o.id = fs.org_id LEFT JOIN person p ON p.id = fs.speaker_person_id
                             WHERE fs.decision_id = ? ORDER BY o.name""", [d["decision_id"]])
            if st:
                d["faction_stances"] = stance_sources(c, st)
            d["member_votes"] = rows(c, """SELECT v.person_id, p.display_name, v.display_text, v.choice, v.basis, v.derived_from,
                                                  v.certainty, o.is_incumbent, v.source_id
                                             FROM v_person_vote v JOIN person p ON p.id = v.person_id JOIN v_person_overview o ON o.person_id = v.person_id
                                            WHERE v.decision_id = ? ORDER BY p.display_kana, v.person_id""", [d["decision_id"]])
        pet = rows(c, """SELECT p.id AS petition_id, p.petition_no, p.received_on, p.committee, p.introducer_status, p.unconfirmed_reason,
                                p.source_id FROM petition p WHERE p.bill_id = ?""", [bid])
        for pp in pet:
            pp["introducers"] = rows(c, """SELECT i.person_id, pe.display_name, i.evidence_kind, i.meeting_name, i.held_on, i.quote, i.source_id
                                             FROM petition_introducer i JOIN person pe ON pe.id = i.person_id
                                            WHERE i.petition_id = ? AND i.status = '紹介議員' ORDER BY pe.display_kana""", [pp["petition_id"]])
    body = {"bill": bill[0], "decisions": decs}
    if pet:
        body["petition"] = pet
    notes = [NOTE_VOTE] + ([NOTE_PETITION, NOTE_PETITION_QUOTE] if pet else [])
    if ss[0] != "取得済み":
        notes.append(f"{bill[0]['session']}は、区議会の議決結果のページが未公開のため（{ss[1] or ''} 時点）、区議会だより（newsletter）の「議案の審議結果」の表から掲載しています。要旨は短くまとめた文です。")
    if any(f.get("reasons") for d in decs for f in d["faction_votes"]):
        notes.append("faction_votes の reasons は会派の反対の理由の記録（会議録・会派の議員の公式サイトなど）です。" + NOTE_X_NOTE)
    if any(d.get("faction_stances") for d in decs):
        notes.append(NOTE_ORG_STANCE)
    if prev_term:
        notes.append(NOTE_PREV_TERM_VOTES)
    return respond(body, notes)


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
        check_member(c, pid)
        allv = rows(c, """SELECT v.decision_id, d.bill_id, b.title, b.kind AS bill_kind, d.result, d.is_unanimous,
                                 d.decided_latest AS decided_on, d.decided_earliest AS decided_from, d.decided_text AS decided_words, v.display_text, v.choice, v.basis, v.derived_from, v.certainty,
                                 COALESCE(v.source_id, d.source_id) AS source_id
                            FROM v_person_vote v JOIN decision d ON d.id = v.decision_id JOIN bill b ON b.id = d.bill_id
                           WHERE v.person_id = ?
                           ORDER BY d.decided_latest DESC, v.decision_id DESC""", [pid])
        attendance = honkaigi_attendance(c, pid)
        past = past_member_note(c, pid)
    sel = [v for v in allv
           if (not ch or v["choice"] == ch)
           and (not divided_only or not v["is_unanimous"])
           and (not year or (v["decided_on"] or "").startswith(str(year)))]
    summary: dict[str, int] = {}
    for v in sel:
        summary[v["display_text"]] = summary.get(v["display_text"], 0) + 1
    items = [fix_decided(v) for v in sel[offset:offset + limit]]
    return respond({"person_id": pid, "honkaigi_attendance": attendance, "summary_by_display_text": summary, "items": items,
                    "paging": paging(limit, offset, len(items), len(sel))}, past + [NOTE_VOTE, NOTE_HONKAIGI])


@mcp.tool(annotations=READ_ONLY)
def search_speeches(
    query: Query,
    person_id: Annotated[str, Field(max_length=10, description="質問した議員の ID で絞り込む（例 P0001）")] = "",
    date_from: Annotated[str, Field(max_length=10, description="この日から（YYYY-MM-DD）")] = "",
    date_to: Annotated[str, Field(max_length=10, description="この日まで（YYYY-MM-DD）")] = "",
    include_procedural: Annotated[bool, Field(description="議事進行に関する定型の発言（動議・資料要求の申し出等）も含める（既定は除く）")] = False,
    speaker: Annotated[Literal["", "区長"], Field(description="話し手で絞り込む（区長＝区長本人の答弁だけ。副区長・部長の答弁は含まない。空ならすべて）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """会議録の質疑の発言（質問・答弁）を語で検索する（新しい順）。返すのは発言の一部（前後の文）と speech_id。全体は get_speech で。
    speaker="区長" で区長本人の答弁だけ"""
    ts = terms(clean_text(query))
    if not ts and speaker != "区長":   # 区長本人の答弁は検索語なしで一覧にできる（サイトの区長のページの答弁の一覧。12/18 B18）
        raise ToolError("検索語を入力してください（speaker=\"区長\" の時は空でも可）")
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
    if speaker == "区長":
        where.append(f"r.speaker_person_id IN ({MAYOR_PERSONS_SQL})")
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
        if pid and not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
            raise no_person(c, pid)      # 無い人・まとめた ID は空の一覧でなく断る（12/16 R46K）
        if pid and is_mayor_only(c, pid):
            raise ToolError(f"person_id は質問した議員の ID です（{pid} は区議会議員ではありません）。区長本人の答弁は speaker=\"区長\" で検索してください。")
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
        t0 = ts[0] if ts else ""
        i = max(0, text.find(t0)) if t0 else 0
        a, b = max(0, i - SNIPPET_CHARS // 2), min(len(text), i + len(t0) + SNIPPET_CHARS)
        h["snippet"] = ("…" if a > 0 else "") + text[a:b] + ("…" if b < len(text) else "")
    return respond({"query": " ".join(ts), "speaker": speaker or None, "items": hits, "paging": paging(limit, offset, len(hits), total)},
                   [NOTE_SPEECH, "snippet は発言の一部です。文意は get_speech で質問と答弁を通して確認してください。",
                    "議事進行に関する定型の発言（動議・資料要求の申し出等）も含めています。" if include_procedural else NOTE_PROCEDURAL]
                   + ([NOTE_MAYOR_REMARK] if speaker == "区長" else []))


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
                               COALESCE(s.minutes_url, m.minutes_url) AS minutes_url, s.summary_url, s.source_id, s.note AS speech_note
                          FROM speech s JOIN meeting m ON m.id = s.meeting_id JOIN person p ON p.id = s.person_id
                          LEFT JOIN org o ON o.id = s.org_id
                         WHERE s.id = ?""", [sid])
        if not sp:
            raise ToolError(f"該当する質疑がありません: {sid}")
        topics = [r["topic"] for r in rows(c, "SELECT topic FROM speech_topic WHERE speech_id = ? ORDER BY seq", [sid])]
        total = c.execute("SELECT count(*) FROM speech_remark WHERE speech_id = ?", [sid]).fetchone()[0]
        rem = rows(c, """SELECT seq, role, speaker_label, speaker_person_id, remark_no, text
                           FROM speech_remark WHERE speech_id = ? ORDER BY seq LIMIT ? OFFSET ?""", [sid, limit, offset])
    status = minutes_status(sp[0].pop("speech_note"), total > 0)
    return respond({"speech": {**sp[0], "minutes_status": status, "topics": topics}, "items": rem, "paging": paging(limit, offset, len(rem), total)},
                   [NOTE_SPEECH] if total else ["この質問の会議録は、区議会の会議録の一覧にまだ掲載されていません。質問の日と項目だけを掲載しています。推測で補わず、その旨を回答してください。"])


@mcp.tool(annotations=READ_ONLY)
def get_pledges(
    person_id: Annotated[str, Field(max_length=10, description="議員・候補者の ID（例 P0001）")] = "",
    election_id: Annotated[str, Field(max_length=8, description="選挙の ID（例 E2023。区長選は E2019K・E2023K）")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="分野・テーマのタグと文書の見出しで絞り込む（部分一致。例：子育て、教育、防災）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
    kind: Annotated[Literal["選挙の公約", "いま公開している政策"], Field(description="選挙の公約（選挙公報などの原文）か、いま公開している政策（本人・政党の公式のページの政策を運営者が短く言い直した文。現職の議員と、現職でない2027年の立候補予定者）")] = "選挙の公約",
) -> dict[str, Any]:
    """公約の項目（誰・どの選挙・番号・文書の見出し・運営者が付けた分野とテーマのタグ・書かれた期限や予算）と、項目ごとの原文と出典（where）、
    今の議員の2023年の公約には、調べた結果 review（見つかった・見つからない・当てはめない、範囲、調べた期間、探した語）と、本人が議会で取り上げた記録 followups。
    原文は候補者の著作物で、文書の記載のまま（抜粋は is_excerpt）。kind="いま公開している政策" なら、いま公式のページにある政策（現職と、現職でない立候補予定者を同じ形で）と、見つかっていない人の一覧。1 回 50 件まで"""
    if kind == "いま公開している政策":
        return published_policies(person_id, election_id, query, limit, offset)
    where, args = ["1 = 1"], []
    pid = check_id("person", person_id) if person_id else None
    if pid:
        where.append("ca.person_id = ?")
        args.append(pid)
    if election_id:
        where.append("ca.election_id = ?")
        args.append(check_id("election", election_id))
    for t in terms(clean_text(query)):
        where.append("(COALESCE(pi.category_major, '') || ' ' || COALESCE(pi.category, '') || ' ' || COALESCE(pi.field, '') || ' ' || COALESCE(pi.theme, '')) LIKE ? ESCAPE '\\'")
        args.append(like(t))
    w = " AND ".join(where)
    frm = "pledge_item pi JOIN candidacy ca ON ca.id = pi.candidacy_id JOIN person p ON p.id = ca.person_id"
    with _Query() as c:
        if pid and not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
            raise no_person(c, pid, "人")    # 無い人・まとめた ID は空の一覧でなく断る（12/16 R46K）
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
        # つないだ記録（サイトの議員のページの公約の「議会で取り上げた記録など」・区長の約束の「その後の記録」と同じ。12/18 B18・12/28 B42）
        fol = rows(c, f"""SELECT f.pledge_item_id, f.on_earliest, f.on_latest, f.on_text, f.on_estimated, f.kind, f.what, f.speech_id, s.kind AS speech_kind, m.name AS meeting,
                                 CASE WHEN EXISTS (SELECT 1 FROM speech_remark r WHERE r.speech_id = s.id) THEN COALESCE(s.minutes_url, m.minutes_url) END AS minutes_url,
                                 f.decision_id, f.source_id, f.note
                            FROM pledge_followup f LEFT JOIN speech s ON s.id = f.speech_id LEFT JOIN meeting m ON m.id = s.meeting_id
                           WHERE f.pledge_item_id IN ({','.join('?' * len(ids))})
                           ORDER BY f.pledge_item_id, COALESCE(f.on_earliest, f.on_latest), f.id""", ids) if ids else []
        # 公約のその後（12/28 B42）：項目ごとの状態と調べ方・調べた人（行がある人。記録が 0 件でも調べた人）と、記録の見方の注
        rev = {r["pledge_item_id"]: r for r in rows(c, f"""SELECT pledge_item_id, document, same_item_as, status, status_text, scope, searched_from, searched_to_plenary, searched_to_committee,
                                 keywords, rubric_version, checked_on FROM pledge_review WHERE pledge_item_id IN ({','.join('?' * len(ids))})""", ids)} if ids else {}
        people = {r["person_id"]: r for r in rows(c, "SELECT r.person_id, p.display_name, r.base_document, r.public_note, r.checked_on FROM pledge_review_person r JOIN person p ON p.id = r.person_id")}
    for f in fol:
        f["on"] = span(f, "on")
    for i in items:
        r = rev.get(i["pledge_item_id"])
        mayor = str(i["election_id"]).endswith("K")
        i["followups_status"] = (r["status"] if r else "調べた範囲で掲載" if mayor else "前の選挙の公約のため、つないでいません" if i["person_id"] in people and i["election_id"] != "E2023"
                                 else "公約の項目ではありません（前文）" if i["person_id"] in people else "まだ調べていません")
        i["review"] = {k: v for k, v in r.items() if k != "pledge_item_id" and v is not None} if r else None
        i["where"] = [{k: v for k, v in s.items() if k != "pledge_item_id"} for s in where_ if s["pledge_item_id"] == i["pledge_item_id"]]
        i["text_notice"] = pledge_text_notice(i["where"])
        i["license_note"] = PLEDGE_LICENSE_NOTE
        i["followups"] = [{k: v for k, v in f.items() if k != "pledge_item_id"} for f in fol if f["pledge_item_id"] == i["pledge_item_id"]]
    shown = [people[p] for p in ([pid] if pid else dict.fromkeys(i["person_id"] for i in items)) if p in people and election_id in ("", "E2023")]
    notes = [NOTE_PLEDGE]
    if rev or any(p["public_note"] for p in shown):
        notes += NOTE_PLEDGE_REVIEW
    notes.append("followups は、公約の項目につないだ記録（会議録の発言・議案の賛否・本人の発信・区の発表）を日付の順に並べたものです。発言は speech_id で get_speech、会議録のその箇所は minutes_url で確認できます。"
                 "followups_status が「まだ調べていません」の人は、1件も調べていません（0件という意味ではありません）。"
                 "what は本人・区の文の短い引用を含み、引用の部分は本サイトのデータのライセンスの対象外です。")
    if any(str(i["election_id"]).endswith("K") for i in items):
        notes.append(NOTE_MAYOR_PLEDGE)
    return respond({"items": items, "paging": paging(limit, offset, len(items), total),
                    "review_people": [{k: v for k, v in p.items() if v is not None} for p in shown]}, notes)


# 公約のその後の注（12/28 B42。サイトの一覧の下の注・about の「公約と、議会で取り上げた記録」と同じ中身）
NOTE_PLEDGE_REVIEW = [
    "review は、今の議員の2023年の公約の項目ごとの調べ方と結果です。status が「見つからない」は、取り組みが無いことを意味するものではありません。会議録に残らない働きかけや、区の担当部署とのやり取りは、ここでは分かりません。"
    "「当てはめない」は、特定の施策や対象を挙げた文ではないか、議会の記録で確かめられる事柄ではないため、つないでいない項目です（活動していないという意味ではありません）。"
    "達成したかどうかの判定はしていません。項目の書き方や数は人によって違うため、記録の数で議員を比べることはできません。",
    "document は選挙公報（全員の土台）か、ほかの文書か。same_item_as がある項目は、選挙公報では1つの項目のものです。scope は何を同じ事柄とみて探したか、keywords は会議録を探した語です。1つの項目に載せる記録は、多くても5件です。"
    "review_people の public_note は、記録の見方の注（議長・委員長の期間など。当たる人だけ）です。調べ方は get_rules（topic=\"このサイトについて\"）の「公約と、議会で取り上げた記録」。"]

# いま公開している政策（12/28 B41。サイトの立候補予定者のページの表・議員のページの選挙公約の節の頭と同じ）
NOTE_POLICY = ("text は、本人や政党の公式のページにある政策を、柱ごとに運営者が短く言い直した文で、原文ではありません。正確な中身は出典（source_id）で確認してください。"
               "前の選挙の時の政策は含みません（選挙の公約は kind を指定せずに参照）。time_kind・time_text はいつの物か、time_basis はその根拠です。"
               "「2026年の物」は2027年の選挙に向けた物とは書かれていないもの、「時期の記載なし」はいつの物か記載が無いものです。"
               "量の違いは、公開されている量の違いです。人の並びはよみの五十音順で、順位ではありません。載っていることは、立候補するという意味ではありません。")


def published_policies(person_id: str, election_id: str, query: str, limit: int, offset: int) -> dict[str, Any]:
    if election_id:
        raise ToolError("いま公開している政策は、選挙で絞り込めません（person_id・query で絞り込んでください）")
    where, args = ["1 = 1"], []
    with _Query() as c:
        pid = check_id("person", person_id) if person_id else None
        if pid:
            if not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
                raise no_person(c, pid, "人")
            where.append("pp.person_id = ?")
            args.append(pid)
        for t in terms(clean_text(query)):
            where.append("(pp.heading || ' ' || pp.text || ' ' || COALESCE(pp.field, '') || ' ' || COALESCE(pp.theme, '')) LIKE ? ESCAPE '\\'")
            args.append(like(t))
        w = " AND ".join(where)
        frm = "published_policy pp JOIN v_person_overview o ON o.person_id = pp.person_id"
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""SELECT pp.id AS policy_id, pp.person_id, o.display_name, o.is_incumbent, pp.seq, pp.heading, pp.text, pp.field, pp.theme, pp.time_kind,
                                   pp.time_text, pp.time_basis, pp.value_basis, pp.item_count, pp.checked_on, pp.note, pp.source_id
                              FROM {frm} WHERE {w} ORDER BY o.display_kana, pp.person_id, pp.seq LIMIT ? OFFSET ?""", args + [limit, offset])
        people = rows(c, f"""SELECT ec.person_id, o.display_name, o.is_incumbent, ec.result, ec.searched, ec.checked_on, ec.note,
                                    EXISTS (SELECT 1 FROM candidacy_intent ci WHERE ci.person_id = ec.person_id AND ci.election_id = 'E2027' AND ci.status = '表明' AND ci.intent = '立候補しない') AS declared_not_running
                               FROM election_check ec JOIN v_person_overview o ON o.person_id = ec.person_id
                              WHERE ec.topic = '公開している政策' AND ec.election_id = 'E2027'{' AND ec.person_id = ?' if pid else ''}
                              ORDER BY o.display_kana, ec.person_id""", [pid] if pid else [])
    return respond({"kind": "いま公開している政策", "items": items, "paging": paging(limit, offset, len(items), total), "people": people},
                   [NOTE_POLICY, "people は探した全員（現職の議員 27 人と、現職でない立候補予定者）の結果です。result が「見つかっていない」は政策が無いという意味ではなく、"
                                 "「前の選挙の時の物だけ」は、公式のページにあるのが前の選挙の時の政策だけという意味です。declared_not_running が true の人は、2027年の選挙に立候補しない旨を本人が表明しています（get_member の candidacy_intents）。query の絞り込みは people には関係しません。"])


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
# 中央区の統計（表 stat_value。サイトの「中央区の基本情報」の分野のページと同じ値）
#   12/12 人口・暮らし。12/15 KH3 で 7 分野（昼夜間人口・地価・交通・施設・安全・防災・財政・投票率）を足した：
#   分野は表 stat_field（ページと 1 対 1）、地域の細かさ area_level（都・区部・区・選挙区・地域・町丁・投票区・消防署）、
#   町丁の地域は表 chocho、施設・場所の一覧は表 facility（get_ward_facilities）、交通の年表は表 stat_event
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# 請願と紹介議員（12/15）。数え方はサイト（ui/site_v1/tools/person_json.py の petitions_of・build.py の build_petitions）と同じ
#   紹介議員：会議録で紹介議員として言及された議員（status 紹介議員。議事の流れによるものを含む）。取消し（status 取消し）は出さない・数えない
#   任期の区分：請願の受理日の任期（区議会の一覧の区切り）。今の任期 R05・前の任期 R01・それより前 H23・H27（平成23年5月〜）
#   2 つの委員会に付託された請願（H23-03a・b）は 1 件と数える（petition_key）
# ---------------------------------------------------------------------------
PETITION_TERMS = {"今の任期": ("R05",), "前の任期": ("R01",), "それより前": ("H23", "H27")}
NOTE_PETITION = ("区議会の請願の一覧には紹介議員が記載されていないため、会議録で紹介議員として言及された議員を紹介議員としています"
                 "（本人の発言・他の発言者が名前を挙げたもの・委員長の報告による追加と、委員長が紹介議員に趣旨の説明を求めその議員が説明した記録〈evidence_kind が「議事の流れ」〉を含みます）。"
                 "紹介議員を取り消した旨の委員長の報告がある議員は含めていません。"
                 "introducer_status が「確認できていない」の請願は、会議録に紹介議員の言及を確認できなかったもので、紹介議員がいないという意味ではありません。"
                 "会議録では「紹介議員を代表して」等として一部の議員の名前しか出ないことがあり、掲載の議員が紹介議員の全員とは限りません。議員ごとの件数は実際より少ないことがあります。"
                 "件数は請願の受理日の任期で数え、2 つの委員会に付託された請願は 1 件と数えます。対象は平成23年5月以降に受理された請願です。")
NOTE_PETITION_QUOTE = ("quote は会議録の発言の引用で、各発言者の著作物です（著作権法第40条第1項により利用。本サイトのデータのライセンスの対象外）。"
                       "前後の文脈は出典の会議録で確認してください。")
NOTE_PETITION_COUNT = ("count と counts はすべての任期の件数で、query・term の絞り込みに関係しません。絞り込んだ後の件数は matched です（items の行数ではなく請願の件数。paging.total は行数）。"
                       "counts の値が null の任期は、その任期に区議会議員として在職していないことを示します（0 件ではありません）。"
                       "紹介議員になった請願の数は会派の方針や請願の数によって変わるため、議員の活動量の比較には適しません。")


PETITION_TERM_ELECTIONS = {"今の任期": ("E2023",), "前の任期": ("E2019",), "それより前": ("E2011", "E2015")}


def petition_served(c: sqlite3.Connection, pid: str) -> dict[str, bool]:
    """任期の区分ごとに在職していたか（サイトと同じ。DB の任期〈term〉は 2019 年の選挙からの、現職と、議員だったことのある立候補予定者の分だけ。それより前は名簿の期数が DB の任期の数より多ければ在職）。
    term の行が無い人（現職でない人）もいるので、その区分の一般選挙（E2023・E2019・E2011／E2015）で当選していれば在職とみる（12/15 検証の直し）"""
    ts = rows(c, "SELECT start_earliest, end_earliest, end_latest FROM term WHERE person_id = ?", [pid])
    off = c.execute("SELECT official_term_count FROM v_term_count_check WHERE person_id = ?", [pid]).fetchone()
    off = (off[0] if off else None) or 0
    wins = {r[0] for r in c.execute("SELECT election_id FROM candidacy WHERE person_id = ? AND result = '当選'", [pid])}

    def served(start: str, end: str | None) -> bool:
        for t in ts:
            te = t["end_latest"] or t["end_earliest"]
            if t["start_earliest"] and t["start_earliest"] < (end or "9999") and (te is None or te > start):
                return True
        return False
    won = {k: bool(wins & set(es)) for k, es in PETITION_TERM_ELECTIONS.items()}
    return {"今の任期": served("2023-05-01", None) or won["今の任期"],
            "前の任期": served("2019-05-01", "2023-05-01") or won["前の任期"],
            "それより前": off > len(ts) or won["それより前"]}


@mcp.tool(annotations=READ_ONLY)
def get_member_petitions(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0008）。空なら請願の一覧と紹介議員")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="請願の件名で絞り込む（部分一致。空白で区切ると全部を含むもの）")] = "",
    term: Annotated[Literal["", "今の任期", "前の任期", "それより前"], Field(description="請願の受理日の任期で絞り込む（空ならすべて）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """請願と紹介議員。person_id を指定すると、その議員が会議録で紹介議員として言及された請願（受理の新しい順）と、任期ごとの件数
    （count・counts は絞り込みに関係しない全体の件数、matched は query・term で絞り込んだ後の件数）。
    指定しないと、区議会が受理した請願の一覧（件名・付託委員会・審査の結果）と、それぞれの紹介議員（会議録での言及。確認できていない請願はその事情）"""
    where, args = ["1 = 1"], []
    for t in terms(clean_text(query)):
        where.append("p.title LIKE ? ESCAPE '\\'")
        args.append(like(t))
    if term:
        codes = PETITION_TERMS[term]
        where.append(f"p.term_code IN ({','.join('?' * len(codes))})")
        args += list(codes)
    w = " AND ".join(where)
    pcols = """p.id AS petition_id, p.petition_no, p.petition_key, p.term_label, p.title, p.committee, p.received_on, p.referred_on,
               p.committee_result, p.committee_decided_on, p.plenary_result, p.plenary_decided_on, p.bill_id"""
    ecols = """i.evidence_kind, i.name_in_minutes, i.meeting_name, i.held_on, i.quote, i.speech_id, i.source_id, i.note"""
    term_of = {code: k for k, codes in PETITION_TERMS.items() for code in codes}
    with _Query() as c:
        if person_id:
            pid = check_id("person", person_id)
            check_member(c, pid)
            allp = rows(c, f"""SELECT {pcols}, p.term_code, {ecols}, p.source_id AS petition_source_id
                                 FROM petition_introducer i JOIN petition p ON p.id = i.petition_id
                                WHERE i.person_id = ? AND i.status = '紹介議員'
                                ORDER BY p.received_on DESC, p.petition_no DESC""", [pid])
            served = petition_served(c, pid)
            name = c.execute("SELECT display_name FROM person WHERE id = ?", [pid]).fetchone()[0]
            sel_ids = {r["petition_id"] for r in rows(c, f"SELECT p.id AS petition_id FROM petition p WHERE {w}", args)}
        else:
            total = c.execute(f"SELECT count(*) FROM petition p WHERE {w}", args).fetchone()[0]
            items = rows(c, f"""SELECT {pcols}, p.term_code, p.introducer_status, p.unconfirmed_reason, p.unconfirmed_source_id, p.note, p.source_id
                                  FROM petition p WHERE {w}
                                 ORDER BY p.received_on DESC, p.petition_no DESC LIMIT ? OFFSET ?""", args + [limit, offset])
            ids = [i["petition_id"] for i in items]
            intro = rows(c, f"""SELECT i.petition_id, i.person_id, pe.display_name, {ecols}
                                  FROM petition_introducer i JOIN person pe ON pe.id = i.person_id
                                 WHERE i.status = '紹介議員' AND i.petition_id IN ({','.join('?' * len(ids))})
                                 ORDER BY pe.display_kana, i.person_id""", ids) if ids else []
            summary = c.execute("""SELECT count(DISTINCT petition_key), count(DISTINCT CASE WHEN introducer_status = '確認できた' THEN petition_key END)
                                     FROM petition""").fetchone()
    if person_id:
        counts = {k: (len({r["petition_key"] for r in allp if r["term_code"] in codes}) if served[k] or
                      any(r["term_code"] in codes for r in allp) else None)
                  for k, codes in PETITION_TERMS.items()}
        sel = [r for r in allp if r["petition_id"] in sel_ids]
        items = []
        for r in sel[offset:offset + limit]:
            r["term"] = term_of[r.pop("term_code")]
            ev = {k: r.pop(k) for k in ("evidence_kind", "name_in_minutes", "meeting_name", "held_on", "quote", "speech_id", "source_id", "note")}
            r["source_id"] = r.pop("petition_source_id")
            r["introducer_evidence"] = ev
            items.append(r)
        return respond({"person_id": pid, "display_name": name, "count": len({r["petition_key"] for r in allp}), "counts": counts,
                        "filter": {"query": query or None, "term": term or None},
                        "matched": len({r["petition_key"] for r in sel}),
                        "items": items, "paging": paging(limit, offset, len(items), len(sel))},
                       [NOTE_PETITION, NOTE_PETITION_COUNT, NOTE_PETITION_QUOTE])
    for i in items:
        i["term"] = term_of[i.pop("term_code")]
        i["introducers"] = [{k: v for k, v in r.items() if k != "petition_id"} for r in intro if r["petition_id"] == i["petition_id"]]
    return respond({"summary": {"petitions": summary[0], "introducer_confirmed": summary[1], "introducer_not_confirmed": summary[0] - summary[1]},
                    "items": items, "paging": paging(limit, offset, len(items), total)}, [NOTE_PETITION, NOTE_PETITION_QUOTE])


def election_events(c: sqlite3.Connection, els: list[dict]) -> None:
    """選挙の行に、告示・投票のほかの予定（立候補予定者説明会）を events で付ける（12/28 B43。サイトのトップの選挙の日程と同じ中身。2 つの選挙に共通の会は両方に付く）"""
    ids = [e["election_id"] for e in els]
    ev = rows(c, f"""SELECT election_id, kind, held_on, start_time, place, detail, source_id FROM election_event
                      WHERE election_id IN ({','.join('?' * len(ids))}) ORDER BY held_on, id""", ids) if ids else []
    for e in els:
        if e.get("status", "予定") == "予定":
            e["events"] = [{k: v for k, v in x.items() if k != "election_id"} for x in ev if x["election_id"] == e["election_id"]]


# ---------------------------------------------------------------------------
# 立候補予定者（政党の公式の発表。12/15）。サイトの senkyo2027.html（build.py の build_candidates）と同じ中身
#   報道・SNS・本人の発信は材料にしない。写真・生年月日・経歴は返さない。どの発表にも出てこない現職の一覧は作らない
# ---------------------------------------------------------------------------
NOTE_CANDIDATE = ("items は、2027年の中央区長選挙・中央区議会議員選挙について、政党が公式に発表した公認・推薦・支持です（政党の機関紙〈公明新聞など〉に掲載された公認の発表を含みます。報道や第三者の予想は根拠にしていません）。"
                  "立候補を届け出た人の一覧ではありません（届出は告示日）。"
                  "parties の kugi_status・kucho_status が「発表は見つかっていない」の政党は、公式の発表を確認できなかったという意味で、公認・推薦が無いという意味ではありません。"
                  "member_status は現職の議員 27 人の状況（議席番号順）で、announcements が政党の発表、statement が本人の表明（candidacy_intents と同じ）または探した結果です。"
                  "「見つかっていない」は、公開情報を探しても見つからなかったという意味で、立候補しないという意味ではありません。"
                  "mayor_statements は今の区長の区議会での答弁で、立候補する・しないの表明には数えません。"
                  "現職でない立候補予定者の経歴・職業・Web・SNS は person_id で get_member、政策は get_pledges（kind=\"いま公開している政策\"）で参照できます（本人や政党が公開しているものだけ。量の違いは公開されている量の違い）。2019年5月より後に議員だった人は、その間の記録も get_member・get_member_speeches・get_member_votes・get_expenses で参照できます。"
                  "年齢・職業・現新の別は発表の記載のとおりです（年齢の時点は age_basis）。"
                  "人の並びはよみの五十音順で、政党ごとの順位ではありません。特定の候補者への投票を勧める用途には使わないでください。")


@mcp.tool(annotations=READ_ONLY)
def get_candidates(
    election: Annotated[Literal["", "区議選", "区長選"], Field(description="区議選（中央区議会議員選挙）・区長選（中央区長選挙）で絞り込む（空なら両方）")] = "",
    party: Annotated[str, Field(max_length=30, description="政党の名前で絞り込む（部分一致。例：自由民主党、立憲）")] = "",
    person_id: Annotated[str, Field(max_length=10, description="議員・過去の候補者の ID（例 P0013）で絞り込む")] = "",
) -> dict[str, Any]:
    """2027年4月の中央区長選挙・中央区議会議員選挙の立候補予定者（政党が公式に発表した公認・推薦・支持）、現職の議員 27 人の状況（政党の発表・本人の表明）、
    政党ごとの発表の状況（発表が見つかっていない政党を含む）。person_id は get_member・get_pledges に使える"""
    pt = clean_text(party, "party")
    where, args = ["c.status = '予定'"], []
    if election:
        where.append("c.election_kind = ?")
        args.append(election)
    with _Query() as c:
        if person_id:
            pid = check_id("person", person_id)
            if not c.execute("SELECT 1 FROM person WHERE id = ?", [pid]).fetchone():
                raise no_person(c, pid, "人")
            where.append("c.person_id = ?")
            args.append(pid)
        if pt:
            where.append("""EXISTS (SELECT 1 FROM announced_endorsement e2 JOIN org o2 ON o2.id = e2.org_id
                                    WHERE e2.candidate_id = c.id AND (o2.name LIKE ? ESCAPE '\\' OR COALESCE(o2.short_name, '') LIKE ? ESCAPE '\\'))""")
            args += [like(pt), like(pt)]
        w = " AND ".join(where)
        items = rows(c, f"""SELECT c.id AS candidate_id, c.election_kind, c.election_id, c.announced_name, c.announced_kana,
                                   c.person_id, o.is_incumbent, o.is_mayor_incumbent, c.incumbency, c.term_count, c.age, c.age_basis, c.occupation,
                                   c.source_id, c.note
                              FROM announced_candidate c LEFT JOIN v_person_overview o ON o.person_id = c.person_id
                             WHERE {w} ORDER BY c.announced_kana, c.id""", args)
        ids = [i["candidate_id"] for i in items]
        ends = rows(c, f"""SELECT e.id AS endorsement_id, e.candidate_id, o.name AS party, e.org_id, e.kind, e.announced_on, e.as_of,
                                  e.retrieved_on, e.source_id, e.note
                             FROM announced_endorsement e JOIN org o ON o.id = e.org_id
                            WHERE e.candidate_id IN ({','.join('?' * len(ids))}) ORDER BY e.candidate_id, o.name""", ids) if ids else []
        extra = rows(c, """SELECT target_table, target_id, source_id, role FROM fact_source
                            WHERE target_table IN ('announced_endorsement', 'party_announcement') ORDER BY role, source_id""")
        pwhere, pargs = "1 = 1", []
        if pt:
            pwhere = "(pa.party_name LIKE ? ESCAPE '\\' OR COALESCE(og.short_name, '') LIKE ? ESCAPE '\\')"
            pargs = [like(pt), like(pt)]
        parties = rows(c, f"""SELECT pa.id AS party_row_id, pa.party_name, pa.org_id, pa.publisher, pa.kugi_status, pa.kucho_status, pa.latest_announcement_on,
                                     pa.searched, pa.source_id, pa.note,
                                     (SELECT count(*) FROM announced_endorsement e JOIN announced_candidate c ON c.id = e.candidate_id
                                       WHERE e.org_id = pa.org_id AND c.status = '予定' AND c.election_kind = '区議選') AS kugi_count,
                                     (SELECT count(*) FROM announced_endorsement e JOIN announced_candidate c ON c.id = e.candidate_id
                                       WHERE e.org_id = pa.org_id AND c.status = '予定' AND c.election_kind = '区長選') AS kucho_count
                                FROM party_announcement pa LEFT JOIN org og ON og.id = pa.org_id
                               WHERE {pwhere} ORDER BY pa.party_kana""", pargs)
        els = rows(c, "SELECT id AS election_id, name, office, notice_date, vote_date, seats, note, source_id FROM election "
                      "WHERE id IN ('E2027', 'E2027K') ORDER BY id")
        election_events(c, els)
        e = [x for x in els if x["election_id"] == ("E2027K" if election == "区長選" else "E2027")]
        status, mayor = [], []
        if election != "区長選" and not pt:   # 現職の議員の状況（議席番号順。サイトの表と同じ）
            for m in rows(c, "SELECT o.person_id, o.display_name, o.seat_number FROM v_person_overview o WHERE o.is_incumbent"
                             + (" AND o.person_id = ?" if person_id else "") + " ORDER BY o.seat_number, o.person_id", [pid] if person_id else []):
                x27 = election_2027(c, m["person_id"])
                chk = next((k for k in x27["checks"] if k["topic"] == "立候補の表明"), None)
                said = [{k: i[k] for k in ("intent", "stated", "summary", "note", "source_id")} for i in candidacy_intents(c, m["person_id"])
                        if i["status"] == "表明" and i["election_id"] == "E2027"]
                status.append({**m, "announcements": [{k: v for k, v in a.items() if k != "election_kind"} for a in x27["announcements"]] or "見つかっていない",
                               "statement": said or (chk["result"] if chk else None), "searched": chk["searched"] if chk else None,
                               "checked_on": chk["checked_on"] if chk else None, "source_id": chk["source_id"] if chk else None})
        if election != "区議選" and not pt and not person_id:
            for r in rows(c, "SELECT DISTINCT person_id FROM candidacy_intent WHERE election_id = 'E2027K' AND status = '表明'"):
                mayor += [{"person_id": r["person_id"], **i} for i in candidacy_intents(c, r["person_id"])]
    more = {}
    for x in extra:
        more.setdefault((x["target_table"], x["target_id"]), []).append({"source_id": x["source_id"], "role": x["role"]})
    for en in ends:
        en["other_sources"] = more.get(("announced_endorsement", en.pop("endorsement_id")), [])
    for i in items:
        i["endorsements"] = [{k: v for k, v in en.items() if k != "candidate_id"} for en in ends if en["candidate_id"] == i["candidate_id"]]
    for p in parties:
        p["other_sources"] = more.get(("party_announcement", p.pop("party_row_id")), [])
    notes = [NOTE_CANDIDATE]
    if person_id:   # 本人の表明があれば注記で知らせる（政党の発表ではないので items には入れない。12/20 B21）
        with _Query() as c:
            for x in candidacy_intents(c, pid):
                if x["status"] == "表明":
                    notes.append(f"この人には本人の表明（政党の発表ではない）があります：{x['election']}について、{x['summary']}"
                                 f"（{x['stated']}。get_member の candidacy_intents。出典 {x['source_id']}）。")
    # 「確認できていない」政党（発表の一部を確認できていない）。絞り込んだ選挙の状況で見る（12/15 検証の直し）
    st_cols = {"区議選": ("kugi_status",), "区長選": ("kucho_status",)}.get(election, ("kugi_status", "kucho_status"))
    unknown = [p["party_name"] for p in parties if any(p[s] == "確認できていない" for s in st_cols)]
    if not items:
        if pt and parties and len(unknown) == len(parties):
            notes.append(f"{'・'.join(unknown)}は発表の一部を確認できていないため、中央区の立候補予定者の有無は確認できていません"
                         "（発表が無いという意味ではありません）。推測で補わず、その旨を回答してください。")
        else:
            notes.append("条件に合う立候補予定者の政党の発表は見つかっていません。推測で補わず、その旨を回答してください。"
                         + (f"なお、{'・'.join(unknown)}は発表の一部を確認できていないため、中央区の立候補予定者の有無は確認できていません。"
                            if unknown else ""))
    notes.append("告示日・投票日は中央区選挙管理委員会が公表した日程によります（正式な告示の前）。中央区長選挙と中央区議会議員選挙は同じ日です。elections の events は立候補予定者説明会の日時・会場です。"
                 "過去の中央区長選挙の結果は get_mayor_elections、今の区長の任期の記録は get_mayor で参照できます。")
    return respond({"election": e[0] if e else None,
                    "elections": [x for x in els if not election or x["election_id"] == ("E2027K" if election == "区長選" else "E2027")],
                    "filter": {"election": election or None, "party": pt or None, "person_id": person_id or None},
                    "counts": {"candidates": len(items), "区議選": sum(1 for i in items if i["election_kind"] == "区議選"),
                               "区長選": sum(1 for i in items if i["election_kind"] == "区長選")},
                    "items": items, "member_status": status, "mayor_statements": mayor, "parties": parties}, notes)


# ---------------------------------------------------------------------------
# 区長（12/18 B15）：今の区長の任期の記録と、中央区長選挙の結果
#   区長は区議会議員の道具（search_members・get_member など）に含めない。評価・判定は返さない。
#   生年月日・資産・政治団体は返さない（持っていない）
# ---------------------------------------------------------------------------
NOTE_MAYOR = ("評価・判定は返しません。約束の followups は、会議録（区長の所信表明・答弁など）と、区の計画・予算（案）・行政評価の記載を日付の順に並べたものです。"
              "約束と区の事業・指標のつながりは運営者が付けたもので、推定を含みます（value_basis）。"
              "ward_self_assessment は中央区の行政評価の文書の言葉の引用で、区が自分の事業を評価したもの（区の自己評価）です。運営者の評価ではありません。伝える際は「区の自己評価」と明記し、what（事実の記録）と分けてください。"
              "indicators は区の計画・行政評価の指標の基準・実績・目標の値を、時点と期限を添えて並べたもので、達成したかどうかの判定はしていません（期限が先の目標があります）。"
              "candidacy_intents は次の区長選挙についての区議会での答弁で、立候補する・しないの表明には数えません。"
              "2019年の約束は選挙公報の本文です。2023年の中央区長選挙は無投票で選挙公報が作られていないため、2023年の約束は"
              "就任あいさつ（区のページ、2023年4月27日）で区長が選挙中に約束したものとして挙げた分野です。"
              "約束の原文（text）は区長の著作物で、本サイトのデータのライセンスの対象外です。")
NOTE_MAYOR_COUNTS = ("remarks_summary は会議録の質疑のうち区長本人が答弁したもの（話し手が区長の発言）の数で、副区長・部長などの答弁は数えていません"
                     "（speeches は質疑の数、remarks は発言の数。2019年5月以降の会議録）。2023年4月までの分は、今の議員と、その期間に議員だった立候補予定者（1人）の質疑への答弁です。ほかの元の議員の質疑は収集していません。一覧は search_speeches（speaker=\"区長\"）で参照できます。"
                     "bills_summary は区長が出した議案の数（会期の年ごと）と、そのうち全会一致でなかった議決のある議案の数です。一覧は search_bills（submitter=\"区長\"）。")
NOTE_MAYOR_EXPENSE = ("expenses は区長交際費の区の公表の集計の値（年度・項目ごとの件数と金額。年度の途中は period_text の月まで）です。"
                      "令和元年度は平成31年4月27日（今の区長の就任の日）からの値です。")
NOTE_MAYOR_ELECTION = ("vote_share_pct は計算した値です：得票 ÷ 候補者の得票の合計 × 100（小数第2位まで）。"
                       "2011年・2015年は区選管のページに有効投票数の記載が無いため、候補者の得票の合計を分母にしています（区議会議員選挙と同じ）。"
                       "endorsements は2019年の選挙公報の候補者の欄の記載で、政党の発表ではありません。"
                       "区長選挙の候補者は、同じ名前の区議会議員の候補者とはつないでいません。")
MAYOR_TERM_NAMES = ("1期目", "2期目", "3期目", "4期目")


def mayor_terms(c: sqlite3.Connection, pid: str) -> list[dict]:
    ts = rows(c, """SELECT t.id AS term_id, t.start_earliest AS start, t.end_earliest AS end_exclusive, t.end_text, t.is_ongoing,
                           t.end_reason, ca.id AS candidacy_id, ca.election_id, e.name AS election, e.vote_date, ca.result,
                           ca.filed_name, ca.filed_party, ca.incumbency, ca.age, t.source_id
                      FROM term t JOIN candidacy ca ON ca.id = t.candidacy_id JOIN election e ON e.id = ca.election_id
                     WHERE t.person_id = ? AND e.office = '区長' ORDER BY t.start_earliest""", [pid])
    for i, t in enumerate(ts):
        t["term"] = MAYOR_TERM_NAMES[i] if i < len(MAYOR_TERM_NAMES) else f"{i + 1}期目"
        y, m, d = (int(x) for x in t["start"].split("-"))
        # 任期は 4 年（就任の日から 4 年後の前の日まで）
        t["term_expires"] = (datetime.date(y + 4, m, d) - datetime.timedelta(days=1)).isoformat()
    return ts


@mcp.tool(annotations=READ_ONLY)
def get_mayor(
    term: Annotated[Literal["", "1期目", "2期目"], Field(description="今の区長の任期で絞り込む（1期目＝2019年〜、2期目＝2023年〜。空なら両方）")] = "",
) -> dict[str, Any]:
    """今の中央区長の任期の記録：氏名・任期・届出の党派・推薦（2019年の選挙公報の記載）・約束の原文と、その後の記録（所信表明・答弁・区の計画と予算・行政評価の「区の自己評価」）と区の計画の指標・次の区長選挙についての答弁・
    所信表明（予算の総額・新規と充実の事業の数）・区長本人の答弁の数・区長が出した議案の数・区長交際費（年度・項目の集計）・海外出張。評価・判定は返さない"""
    with _Query() as c:
        p = rows(c, """SELECT o.person_id, o.display_name, o.display_kana, pe.source_id FROM v_person_overview o JOIN person pe ON pe.id = o.person_id
                        WHERE o.is_mayor_incumbent ORDER BY o.person_id LIMIT 1""")
        if not p:
            raise ToolError("今の区長の行がありません")
        pid = p[0]["person_id"]
        p[0]["filed_names"] = [r["name"] for r in rows(c, "SELECT name FROM person_name WHERE person_id = ? AND kind = '届出の氏名' ORDER BY name", [pid])]
        ts = mayor_terms(c, pid)
        sel = [t for t in ts if not term or t["term"] == term]
        if not sel:
            raise ToolError(f"該当する任期がありません: {term}")
        lo = min(t["start"] for t in sel)
        hi = None if any(t["is_ongoing"] for t in sel) else max(t["end_exclusive"] for t in sel)
        cids = [t["candidacy_id"] for t in sel]
        qm = ",".join("?" * len(cids))

        def in_range(col: str) -> tuple[str, list]:
            return (f"{col} >= ?" + (f" AND {col} < ?" if hi else ""), [lo] + ([hi] if hi else []))

        endorse = rows(c, f"""SELECT en.candidacy_id, en.kind, COALESCE(o.name, en.endorser_name) AS by_whom, en.on_text, en.note, en.source_id
                                FROM endorsement en LEFT JOIN org o ON o.id = en.org_id WHERE en.candidacy_id IN ({qm}) ORDER BY en.id""", cids)
        for en in endorse:
            en["basis"] = "選挙公報の記載" if "公報" in (en.get("on_text") or "") else None
        items = rows(c, f"""SELECT pi.id AS pledge_item_id, ca.election_id, pi.seq, pi.kind, pi.category_major, pi.field, pi.theme, pi.source_id
                              FROM pledge_item pi JOIN candidacy ca ON ca.id = pi.candidacy_id
                             WHERE pi.candidacy_id IN ({qm}) ORDER BY ca.election_id DESC, pi.id""", cids)
        ids = [i["pledge_item_id"] for i in items]
        qi = ",".join("?" * len(ids))
        where_ = rows(c, f"""SELECT ps.pledge_item_id, s.title AS document, COALESCE(ps.url, s.url) AS url, ps.locator, ps.page, ps.is_excerpt,
                                    ps.source_id, pt.text
                               FROM pledge_source ps JOIN source s ON s.id = ps.source_id
                               LEFT JOIN pledge_text pt ON pt.pledge_item_id = ps.pledge_item_id AND pt.source_id = ps.source_id
                              WHERE ps.pledge_item_id IN ({qi}) ORDER BY ps.pledge_item_id""", ids) if ids else []
        fol = rows(c, f"""SELECT id AS followup_id, pledge_item_id, on_earliest AS on_date, on_text, kind, record_type, what, self_assessment AS ward_self_assessment,
                                 value_basis, note, speech_id, source_id
                            FROM pledge_followup WHERE pledge_item_id IN ({qi}) ORDER BY pledge_item_id, on_earliest, id""", ids) if ids else []
        locs: dict[str, list[dict]] = {}   # 出典のページ番号・ほかの出典（12/28 B41）
        for x in rows(c, "SELECT target_id, source_id, locator FROM fact_source WHERE target_table = 'pledge_followup' ORDER BY role, id"):
            locs.setdefault(x["target_id"], []).append({"source_id": x["source_id"], "locator": x["locator"]})
        ind: dict[str, dict[str, dict]] = {}
        for x in rows(c, f"""SELECT pledge_item_id, indicator_key, name, plan, note, value_kind, time_text, value_text, source_id, locator FROM pledge_indicator
                              WHERE pledge_item_id IN ({qi}) ORDER BY id""", ids) if ids else []:
            g = ind.setdefault(x["pledge_item_id"], {}).setdefault(x["indicator_key"], {"name": x["name"], "plan": x["plan"], "note": x["note"], "values": []})
            g["values"].append({"kind": x["value_kind"], "time": x["time_text"], "value": x["value_text"], "source_id": x["source_id"], "locator": x["locator"]})
        intents = candidacy_intents(c, pid)
        w, a = in_range("x.held_on")
        stm = rows(c, f"""SELECT x.title, x.held_on, m.name AS meeting, x.budget_fiscal_year, x.general_budget_text, x.general_budget_yen,
                                 x.new_projects, x.enhanced_projects, x.budget_change_text, x.char_count, x.minutes_url, x.page_url, x.source_id
                            FROM executive_statement x JOIN meeting m ON m.id = x.meeting_id
                           WHERE x.person_id = ? AND {w} ORDER BY x.held_on DESC""", [pid] + a)
        w, a = in_range("m.held_on")
        rem = rows(c, f"""SELECT substr(m.held_on, 1, 4) AS year, s.kind, count(DISTINCT s.id) AS speeches, count(*) AS remarks
                            FROM speech_remark r JOIN speech s ON s.id = r.speech_id JOIN meeting m ON m.id = s.meeting_id
                           WHERE r.speaker_person_id = ? AND {w} GROUP BY 1, 2 ORDER BY 1 DESC, 2""", [pid] + a)
        rem_total = c.execute(f"""SELECT count(DISTINCT s.id), count(*) FROM speech_remark r JOIN speech s ON s.id = r.speech_id
                                    JOIN meeting m ON m.id = s.meeting_id WHERE r.speaker_person_id = ? AND {w}""", [pid] + a).fetchone()
        w, a = in_range("se.start_date")
        bills = rows(c, f"""SELECT se.year, count(*) AS bills, sum(x.divided) AS not_unanimous
                              FROM (SELECT b.id, b.session_id,
                                           max(CASE WHEN d.is_unanimous THEN 0 ELSE 1 END) AS divided
                                      FROM bill b JOIN decision d ON d.bill_id = b.id WHERE b.submitter = '区長' GROUP BY b.id, b.session_id) x
                              JOIN session se ON se.id = x.session_id
                             WHERE {w} GROUP BY se.year ORDER BY se.year DESC""", a)
        fy_lo, fy_hi = int(lo[:4]), (int(hi[:4]) - 1 if hi else 9999)
        exp = rows(c, """SELECT fiscal_year, period_text, through_month, category, count, amount_yen, source_id
                           FROM mayor_expense_summary WHERE person_id = ? AND fiscal_year BETWEEN ? AND ? ORDER BY fiscal_year DESC, id""",
                   [pid, fy_lo, fy_hi])
        w, a = in_range("start_on")
        trips = rows(c, f"""SELECT start_on, end_on, destination, purpose, source_id FROM mayor_trip
                             WHERE person_id = ? AND {w} ORDER BY start_on DESC""", [pid] + a)
    for i in items:
        wh = [{k: v for k, v in s.items() if k != "pledge_item_id"} for s in where_ if s["pledge_item_id"] == i["pledge_item_id"]]
        i["text"] = next((s.pop("text") for s in wh if s.get("text")), None)
        for s in wh:
            s.pop("text", None)
        i["where"] = wh
        i["followups"] = [{**{k: v for k, v in f.items() if k not in ("pledge_item_id", "followup_id") and v is not None}, "where": locs.get(f["followup_id"], [])}
                          for f in fol if f["pledge_item_id"] == i["pledge_item_id"]]
        i["indicators"] = list(ind.get(i["pledge_item_id"], {}).values())
    pledges = []
    for t in sel:
        pledges.append({"term": t["term"], "election_id": t["election_id"],
                        "basis": "選挙公報" if t["election_id"] != "E2023K" else "就任あいさつ（無投票のため選挙公報なし）",
                        "items": [i for i in items if i["election_id"] == t["election_id"]]})
    expenses: dict[int, dict] = {}
    for e in exp:
        y = expenses.setdefault(e["fiscal_year"], {"fiscal_year": e["fiscal_year"], "period_text": e["period_text"],
                                                   "through_month": e["through_month"], "by_category": [], "source_id": e["source_id"]})
        y["by_category"].append({"category": e["category"], "count": e["count"], "amount_yen": e["amount_yen"]})
    for t in sel:
        t.pop("candidacy_id", None)
        if not t["is_ongoing"]:
            t.pop("term_expires", None)
    body = {"mayor": {**p[0], "office": "中央区長"},
            "filter": {"term": term or None},
            "terms": sel,
            "candidacy_intents": intents,
            "endorsements": endorse,
            "pledges": pledges,
            "statements": stm,
            "remarks_summary": {"speeches": rem_total[0], "remarks": rem_total[1], "by_year_kind": rem},
            "bills_summary": bills,
            "expenses": list(expenses.values()),
            "trips": trips}
    return respond(body, [NOTE_MAYOR, NOTE_MAYOR_COUNTS, NOTE_MAYOR_EXPENSE,
                          "statements の予算の額は会議録の書き方（general_budget_text）と、その万円までの値（general_budget_yen）です。所信表明の本文は minutes_url（会議録）と page_url（区のページ）で参照できます。",
                          "endorsements は2019年の選挙公報の候補者の欄の記載で、政党の発表ではありません。",
                          "日付の end_exclusive はその日を含みません（任期満了が 4/26 の場合は 4/27）。term_expires は続いている任期の満了の日です。"])


@mcp.tool(annotations=READ_ONLY)
def get_mayor_elections(
    year: Annotated[Literal[0, 2011, 2015, 2019, 2023, 2027], Field(description="選挙の年（2011・2015・2019・2023・2027。0 ならすべて）")] = 0,
) -> dict[str, Any]:
    """中央区長選挙の結果（2011年〜2023年。候補者・届出の党派・新現・得票・得票率〈計算した値〉・当落、有権者数・投票者数・投票率・有効・無効）と、
    2027年の選挙の日程（立候補予定者説明会を含む）。2023年は無投票。2027年の立候補予定者は get_candidates（election="区長選"）"""
    with _Query() as c:
        els = rows(c, """SELECT id AS election_id, name, kind, status, notice_date, vote_date, seats, electorate_total, voters_total, turnout_pct,
                                valid_votes, total_candidate_votes, invalid_votes, concurrent_elections, note, source_id
                           FROM election WHERE office = '区長'""" + (" AND substr(vote_date, 1, 4) = ?" if year else "") +
                   " ORDER BY vote_date DESC", [str(year)] if year else [])
        ids = [e["election_id"] for e in els]
        cands = rows(c, f"""SELECT ca.id AS candidacy_id, ca.election_id, ca.person_id, ca.filed_name, ca.filed_party, ca.incumbency, ca.age,
                                   ca.votes, ca.vote_share_pct, ca.vote_share_derived AS vote_share_is_computed, ca.rank, ca.result, ca.source_id
                              FROM candidacy ca WHERE ca.election_id IN ({','.join('?' * len(ids))})
                             ORDER BY ca.election_id, COALESCE(ca.rank, 99), ca.id""", ids) if ids else []
        election_events(c, els)
        cids = [x["candidacy_id"] for x in cands]
        endorse = rows(c, f"""SELECT en.candidacy_id, en.kind, COALESCE(o.name, en.endorser_name) AS by_whom, en.on_text, en.source_id
                                FROM endorsement en LEFT JOIN org o ON o.id = en.org_id
                               WHERE en.candidacy_id IN ({','.join('?' * len(cids))}) ORDER BY en.id""", cids) if cids else []
    for en in endorse:
        en["basis"] = "選挙公報の記載" if "公報" in (en.pop("on_text") or "") else None
    for x in cands:
        x["endorsements"] = [{k: v for k, v in en.items() if k != "candidacy_id"} for en in endorse if en["candidacy_id"] == x["candidacy_id"]]
    notes = [NOTE_MAYOR_ELECTION]
    for e in els:
        e["candidates"] = [{k: v for k, v in x.items() if k != "election_id"} for x in cands if x["election_id"] == e["election_id"]]
        e["uncontested"] = e["status"] == "終了" and any(x["result"] == "無投票当選" for x in e["candidates"])
    if any(e["uncontested"] for e in els):
        notes.append("2023年の中央区長選挙は、立候補の届出が1人で、投票は行われませんでした（無投票）。")
    if any(e["status"] == "予定" for e in els):
        notes.append("2027年の選挙の告示日・投票日は中央区選挙管理委員会が公表した日程によります（正式な告示の前）。中央区議会議員選挙と同じ日です。events は立候補予定者説明会の日時・会場です。"
                     "立候補予定者（政党の公式の発表）は get_candidates（election=\"区長選\"）で参照できます。")
    return respond({"filter": {"year": year or None}, "elections": els}, notes)


# ---------------------------------------------------------------------------
# 会派・政党、委員会、会議と出欠、会期、政務活動費、区議会議員選挙、発信媒体の数、数え方とサイトの説明（12/18 B18）
#   サイトに出している中身（議員のページの政務活動費・処分・会派の態度表明・反対の理由・党籍の根拠・SNS の数、
#   議案の一覧の未公開の会期、「このサイトについて」の文）と、配布データ（data/public）にある中身（会議・出欠・会期・
#   会派の前後・選挙の投票区別と年代別・X の月ごとの投稿数・分類のタグ）を MCP からも読めるようにした。
#   作業の注（note 列）は返さない。出典の注のうちサイトに出している文（反対の理由・党籍の根拠・処分の根拠）だけを返し、
#   X の投稿が出典の注は返さない（サイトと同じ）。数え方はサイト（ui/site_v1/tools/person_json.py・build.py）と同じ
# ---------------------------------------------------------------------------
def no_row(c: sqlite3.Connection, oid: str, what: str) -> ToolError:
    """該当する行が無い時の断りの文（まとめた ID は行き先を添える。no_person と同じ決まり）"""
    r = c.execute("SELECT new_id FROM id_redirect WHERE old_id = ? AND kind = '統合'", [oid]).fetchone()
    if r:
        return ToolError(f"該当する{what}がありません: {oid}（{r[0]} にまとめました。{r[0]} で呼んでください）")
    return ToolError(f"該当する{what}がありません: {oid}")


def fact_notes(c: sqlite3.Connection, table: str, ids: list[str], roles: tuple[str, ...]) -> dict[str, list[dict]]:
    """出典の注（fact_source）のうちサイトに出している文。X の投稿が出典の注は文を返さない（is_x_post だけ。サイトと同じ）"""
    if not ids:
        return {}
    out: dict[str, list[dict]] = {}
    for f in rows(c, f"""SELECT fs.target_id, fs.role, fs.note, fs.locator, fs.source_id, s.publisher, s.url
                           FROM fact_source fs JOIN source s ON s.id = fs.source_id
                          WHERE fs.target_table = ? AND fs.role IN ({','.join('?' * len(roles))})
                            AND fs.target_id IN ({','.join('?' * len(ids))})
                          ORDER BY CASE fs.role WHEN '根拠' THEN 0 WHEN '理由' THEN 0 WHEN '反証' THEN 1 ELSE 2 END, fs.id""",
                     [table, *roles, *ids]):
        x = is_x(f.pop("publisher"), f.pop("url"))
        out.setdefault(f.pop("target_id"), []).append(
            {"role": f["role"], "text": None if x else f["note"], "is_x_post": x, "source_id": f["source_id"]})
    return out


NOTE_X_NOTE = "is_x_post が true の注は、出典が本人などの X の投稿で、投稿の本文を載せないため text を返しません（出典の URL で確認してください）。"


# ----------------------------------------------------------------- 会派・政党
NOTE_ORG = ("会派は区議会の会派、政党は議員の党籍の記録です（届出の党派ではありません。届出の党派は get_member の candidacies の filed_party）。"
            "会派は名前を変えると別の org_id になり、前後の会派は lineage（改称・合流）で示します。名前は正式名（name）で、略称は short_name、"
            "出典ごとの書き方は aliases です。")
NOTE_ORG_STANCE = ("stances は予算・決算特別委員会での会派の態度表明（会期・対象・賛否・読み上げた議員）で、summary は区議会の本会議の結果のページに載った"
                   "態度表明の要旨（区議会の記載のまま。本サイトのデータのライセンスの対象外）です。summary_is_paraphrase が true のものは、"
                   "区議会だより（summary_source_ids）の要旨の欄を「題：短い言い換え」にまとめた文です。")
NOTE_ORG_OPPOSED = ("items は、この会派が会派として反対した議決（区議会の本会議の結果の会派別の賛否。令和8年第四回定例会は区議会だよりの表）の一覧（新しい順）です。"
                    "reasons は反対の理由の記録（会議録・会派の議員の公式サイトなど）で、記録の無い議決は空です。賛否の全体は get_bill_votes で参照できます。")


@mcp.tool(annotations=READ_ONLY)
def get_orgs(
    org_id: Annotated[str, Field(max_length=8, description="会派・政党の ID（例 O0024）。空なら一覧")] = "",
    kind: Annotated[Literal["", "会派", "政党"], Field(description="会派・政党で絞り込む（一覧の時。空なら両方）")] = "",
    current_only: Annotated[bool, Field(description="今の議員が所属している会派・政党のみ（一覧の時）")] = False,
    query: Annotated[str, Field(max_length=30, description="名前・略称・出典ごとの書き方で絞り込む（部分一致。一覧の時）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """会派・政党。指定しないと一覧（正式名・略称・期間・今の所属議員）。org_id を指定すると 1 つの全体：所属した議員と期間・役職、
    出典ごとの書き方、前後の会派（改称・合流）、予算・決算での態度表明（要旨つき）、会派別の賛否の数と、会派として反対した議決の一覧（理由つき。ページ送り）"""
    q = clean_text(query, "query")
    with _Query() as c:
        if not org_id:
            where, args = ["1 = 1"], []
            if kind:
                where.append("o.kind = ?")
                args.append(kind)
            if current_only:
                where.append("EXISTS (SELECT 1 FROM v_current_affiliation ca WHERE ca.org_id = o.id AND (ca.is_ongoing OR ca.is_ongoing IS NULL))")
            if q:
                where.append("""(o.name LIKE ? ESCAPE '\\' OR COALESCE(o.short_name, '') LIKE ? ESCAPE '\\'
                                 OR EXISTS (SELECT 1 FROM org_alias al WHERE al.org_id = o.id AND al.alias LIKE ? ESCAPE '\\'))""")
                args += [like(q)] * 3
            w = " AND ".join(where)
            total = c.execute(f"SELECT count(*) FROM org o WHERE {w}", args).fetchone()[0]
            items = rows(c, f"""
                SELECT o.id AS org_id, o.name, o.short_name, o.kind, o.party_type,
                       o.start_earliest, o.start_latest, o.start_text, o.start_estimated,
                       o.end_earliest, o.end_latest, o.end_text, o.end_estimated, o.source_id,
                       (SELECT count(*) FROM v_current_affiliation ca WHERE ca.org_id = o.id AND (ca.is_ongoing OR ca.is_ongoing IS NULL)) AS n_current
                  FROM org o WHERE {w}
                 ORDER BY CASE o.kind WHEN '会派' THEN 0 ELSE 1 END, n_current DESC, (o.end_earliest IS NULL AND o.end_text IS NULL) DESC,
                          COALESCE(o.start_earliest, o.start_latest, '') DESC, o.id
                 LIMIT ? OFFSET ?""", args + [limit, offset])
            ids = [i["org_id"] for i in items]
            cur = rows(c, f"""SELECT ca.org_id, ca.person_id, p.display_name, ca.status_text FROM v_current_affiliation ca
                               JOIN person p ON p.id = ca.person_id
                              WHERE (ca.is_ongoing OR ca.is_ongoing IS NULL) AND ca.org_id IN ({','.join('?' * len(ids))})
                              ORDER BY p.display_kana""", ids) if ids else []
            for i in items:
                i["start"], i["end"] = span(i, "start"), span(i, "end")
                i.pop("n_current")
                i["current_members"] = [{k: v for k, v in m.items() if k != "org_id"} for m in cur if m["org_id"] == i["org_id"]]
            return respond({"filter": {"kind": kind or None, "current_only": current_only, "query": q or None},
                            "items": items, "paging": paging(limit, offset, len(items), total)},
                           [NOTE_ORG, "current_members は今の議員（区議会議員）の所属で、政党の status_text が「続いているか未確認」のものを含みます。"
                                      "org_id を指定すると、所属した議員の全体・態度表明・反対した議決を返します。"])
        oid = check_id("org", org_id)
        org = rows(c, """SELECT id AS org_id, name, short_name, kind, party_type, start_earliest, start_latest, start_text, start_estimated,
                                end_earliest, end_latest, end_text, end_estimated, source_id FROM org WHERE id = ?""", [oid])
        if not org:
            raise no_row(c, oid, "会派・政党")
        org = org[0]
        org["start"], org["end"] = span(org, "start"), span(org, "end")
        aliases = rows(c, "SELECT alias, where_seen, used_from, used_until, source_id FROM org_alias WHERE org_id = ? ORDER BY used_from, id", [oid])
        lineage = rows(c, """SELECT l.kind, l.from_org_id, fo.name AS from_name, l.to_org_id, tg.name AS to_name,
                                    l.on_earliest, l.on_latest, l.on_text, l.on_estimated, l.source_id
                               FROM org_lineage l JOIN org fo ON fo.id = l.from_org_id JOIN org tg ON tg.id = l.to_org_id
                              WHERE l.from_org_id = ? OR l.to_org_id = ? ORDER BY l.on_earliest, l.id""", [oid, oid])
        for r in lineage:
            r["on"] = span(r, "on")
            r["direction"] = "この会派の前" if r["to_org_id"] == oid else "この会派の後"
        mem = rows(c, """SELECT a.id AS affiliation_id, a.person_id, p.display_name, a.start_earliest, a.start_latest, a.start_text, a.start_estimated,
                                a.end_earliest, a.end_latest, a.end_text, a.end_estimated, a.is_ongoing, a.basis, a.certainty, a.member_type, a.source_id
                           FROM affiliation a JOIN person p ON p.id = a.person_id
                          WHERE a.org_id = ? ORDER BY (a.is_ongoing = 1) DESC, COALESCE(a.start_earliest, a.start_latest, ''), p.display_kana""", [oid])
        aids = [m["affiliation_id"] for m in mem]
        roles = rows(c, f"""SELECT r.id AS role_id, r.affiliation_id, r.title, r.start_earliest, r.start_latest, r.start_text, r.start_estimated,
                                   r.end_earliest, r.end_latest, r.end_text, r.end_estimated, r.is_ongoing, r.source_id
                              FROM org_role r WHERE r.affiliation_id IN ({','.join('?' * len(aids))})
                             ORDER BY COALESCE(r.start_earliest, r.start_latest, ''), r.id""", aids) if aids else []
        for r in mem + roles:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        add_date_sources(c, "affiliation", mem, "affiliation_id")
        add_date_sources(c, "org_role", roles, "role_id")
        for r in roles:
            r.pop("role_id", None)
        for m in mem:
            m["roles"] = [{k: v for k, v in r.items() if k != "affiliation_id"} for r in roles if r["affiliation_id"] == m["affiliation_id"]]
            m.pop("affiliation_id")
        stances = rows(c, """SELECT fs.session_id, ss.name AS session, fs.subject, fs.stance, fs.decision_id, fs.speaker_person_id,
                                    p.display_name AS speaker, fs.summary, fs.source_id, fs.id AS fs_id
                               FROM faction_stance fs LEFT JOIN session ss ON ss.id = fs.session_id LEFT JOIN person p ON p.id = fs.speaker_person_id
                              WHERE fs.org_id = ? ORDER BY ss.start_date, fs.id""", [oid])
        stance_sources(c, stances)
        votes = {r["choice"]: r["n"] for r in rows(c, "SELECT choice, count(*) AS n FROM faction_vote WHERE org_id = ? GROUP BY choice ORDER BY n DESC", [oid])}
        total = c.execute("SELECT count(*) FROM v_faction_opposed WHERE org_id = ?", [oid]).fetchone()[0]
        items = rows(c, """SELECT fo.decision_id, fo.bill_id, fo.title, fo.result, d.decided_latest AS decided_on, d.decided_earliest AS decided_from, d.decided_text AS decided_words, fo.label_at_time, fo.source_id,
                                  (SELECT fv.id FROM faction_vote fv WHERE fv.decision_id = fo.decision_id AND fv.org_id = fo.org_id AND fv.choice = '反対' LIMIT 1) AS fv_id
                             FROM v_faction_opposed fo JOIN decision d ON d.id = fo.decision_id
                            WHERE fo.org_id = ? ORDER BY d.decided_latest DESC, fo.decision_id DESC LIMIT ? OFFSET ?""", [oid, limit, offset])
        why = fact_notes(c, "faction_vote", [i["fv_id"] for i in items if i["fv_id"]], ("理由",))
        for i in items:
            i["reasons"] = why.get(i.pop("fv_id"), [])
            fix_decided(i)
        n_exp = c.execute("SELECT count(*) FROM expense_report WHERE org_id = ?", [oid]).fetchone()[0]
    body = {"org": {**org, "aliases": aliases, "lineage": lineage, "members": mem, "stances": stances,
                    "faction_vote_counts": votes, "expense_reports": n_exp},
            "items": items, "paging": paging(limit, offset, len(items), total)}
    notes = [NOTE_ORG, NOTE_ORG_OPPOSED]
    if org["kind"] == "会派" and org["name"] == "無所属":   # 前の任期の、会派に入っていない議員 1 人の書き方（12/29 B49）
        notes.append("この「無所属」は会派ではなく、会派に入っていない議員 1 人の書き方です。区議会の会派構成のページと区議会だよりが会派と並べて載せているため、会派と同じ形で返しています。")
    if stances:
        notes.append(NOTE_ORG_STANCE)
    if n_exp:
        notes.append("expense_reports は会派として受け取った政務活動費の報告の数です。中身は get_expenses（org_id）で参照できます。")
    notes.append("faction_vote_counts は、区議会の本会議の結果に会派別の賛否が載った議決（全会一致でなかった議決など）での、この会派の賛否の数です。"
                 "members の basis・certainty は所属の根拠の種類と確かさ、"
                 "date_source_ids は日付の幅の根拠とした出典です。")
    if any(r["text"] is None for i in items for r in i["reasons"]):
        notes.append(NOTE_X_NOTE)
    return respond(body, notes)


# ----------------------------------------------------------------- 委員会
NOTE_COMMITTEE = ("委員会の委員と役職（委員長・副委員長・委員）の期間は、区議会の委員会の名簿・会議録の記載です。予算・決算特別委員会は年度ごとに別の committee_id です"
                  "（fiscal_year は審査した予算・決算の年度）。is_ongoing が true の委員が今の委員です。")


@mcp.tool(annotations=READ_ONLY)
def get_committees(
    committee_id: Annotated[str, Field(max_length=8, description="委員会の ID（例 CM0001）。空なら一覧")] = "",
    kind: Annotated[Literal["", "常任", "特別", "議会運営", "予算特別", "決算特別"], Field(description="委員会の種類で絞り込む（一覧の時）")] = "",
    current_only: Annotated[bool, Field(description="今の委員がいる委員会のみ（一覧の時）")] = False,
    limit: Limit = 50,
    offset: Offset = 0,
) -> dict[str, Any]:
    """区議会の委員会。指定しないと一覧（種類・年度・設置と廃止の日・今の委員の数・会議の数）。committee_id を指定すると、
    委員と役職の移り変わり（今の委員が先。ページ送り）と会議の数。会議の一覧は get_meetings（committee_id）で"""
    with _Query() as c:
        if not committee_id:
            where, args = ["1 = 1"], []
            if kind:
                where.append("cm.kind = ?")
                args.append(kind)
            if current_only:
                where.append("EXISTS (SELECT 1 FROM committee_member m WHERE m.committee_id = cm.id AND m.is_ongoing)")
            w = " AND ".join(where)
            total = c.execute(f"SELECT count(*) FROM committee cm WHERE {w}", args).fetchone()[0]
            items = rows(c, f"""
                SELECT cm.id AS committee_id, cm.name, cm.kind, cm.fiscal_year, cm.established_on, cm.abolished_on, cm.source_id,
                       (SELECT count(*) FROM committee_member m WHERE m.committee_id = cm.id AND m.is_ongoing) AS current_members,
                       (SELECT count(*) FROM committee_member m WHERE m.committee_id = cm.id) AS member_rows,
                       (SELECT count(*) FROM meeting mt WHERE mt.committee_id = cm.id) AS meetings,
                       (SELECT max(mt.held_on) FROM meeting mt WHERE mt.committee_id = cm.id) AS last_meeting_on
                  FROM committee cm WHERE {w}
                 ORDER BY current_members > 0 DESC, CASE cm.kind WHEN '常任' THEN 0 WHEN '議会運営' THEN 1 WHEN '特別' THEN 2 ELSE 3 END,
                          COALESCE(cm.fiscal_year, 0) DESC, cm.id
                 LIMIT ? OFFSET ?""", args + [limit, offset])
            return respond({"filter": {"kind": kind or None, "current_only": current_only},
                            "items": items, "paging": paging(limit, offset, len(items), total)},
                           [NOTE_COMMITTEE, "member_rows は委員の記録の行の数（同じ人が役職を変えると別の行）、meetings は会議録を収集した会議の数です。"])
        cid = check_id("committee", committee_id)
        cm = rows(c, "SELECT id AS committee_id, name, kind, fiscal_year, established_on, abolished_on, source_id FROM committee WHERE id = ?", [cid])
        if not cm:
            raise no_row(c, cid, "委員会")
        total = c.execute("SELECT count(*) FROM committee_member WHERE committee_id = ?", [cid]).fetchone()[0]
        items = rows(c, """SELECT m.id AS member_row_id, m.person_id, p.display_name, m.role, m.start_earliest, m.start_latest, m.start_text,
                                  m.start_estimated, m.end_earliest, m.end_latest, m.end_text, m.end_estimated, m.is_ongoing, m.source_id
                             FROM committee_member m JOIN person p ON p.id = m.person_id
                            WHERE m.committee_id = ?
                            ORDER BY (m.is_ongoing = 1) DESC, COALESCE(m.start_earliest, m.start_latest, m.end_earliest, '') DESC,
                                     CASE m.role WHEN '委員長' THEN 0 WHEN '副委員長' THEN 1 ELSE 2 END, p.display_kana
                            LIMIT ? OFFSET ?""", [cid, limit, offset])
        for r in items:
            r["start"], r["end"] = span(r, "start"), span(r, "end")
        add_date_sources(c, "committee_member", items, "member_row_id")
        for r in items:
            r.pop("member_row_id", None)
        mt = c.execute("SELECT count(*), min(held_on), max(held_on) FROM meeting WHERE committee_id = ?", [cid]).fetchone()
    return respond({"committee": {**cm[0], "meetings": mt[0], "first_meeting_on": mt[1], "last_meeting_on": mt[2]},
                    "items": items, "paging": paging(limit, offset, len(items), total)},
                   [NOTE_COMMITTEE, "date_source_ids は日付の幅の根拠とした出典（名簿の前後の版など）です。会議の一覧と出欠は get_meetings（committee_id）で参照できます。"])


# ----------------------------------------------------------------- 会議と出欠・会期
NOTE_MEETING = ("会議は、会議録を収集した本会議・委員会の会議です（2019年5月以降）。minutes_url は区議会の会議録です。"
                "出欠（attendance）は会議録の出席者・欠席者の記載で、今の議員（区議会議員 27 人）と、前の任期（2019年5月〜2023年4月）に議員だった2027年の選挙の立候補予定者 1 人について記録しています。"
                "議員個人の賛否の導出（全会一致の議決で出席を確認できた議員を賛成とする）に使っています。")


@mcp.tool(annotations=READ_ONLY)
def get_meetings(
    meeting_id: Annotated[str, Field(max_length=8, description="会議の ID（例 M0014）。指定するとその会議の出欠・質疑・議決")] = "",
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）。指定するとその議員の出欠（会議ごと）と件数")] = "",
    committee_id: Annotated[str, Field(max_length=8, description="委員会の ID（例 CM0001）で絞り込む")] = "",
    session_id: Annotated[str, Field(max_length=8, description="会期の ID（例 SS0001。get_sessions）で絞り込む")] = "",
    body_kind: Annotated[Literal["", "本会議", "常任委員会", "特別委員会", "議会運営委員会", "予算特別委員会", "決算特別委員会"],
                         Field(description="会議の種類で絞り込む")] = "",
    status: Annotated[Literal["", "出席", "欠席"], Field(description="person_id の出欠で絞り込む（出席・欠席。空ならすべて）")] = "",
    query: Annotated[str, Field(max_length=30, description="会議の名前で絞り込む（部分一致）")] = "",
    date_from: Annotated[str, Field(max_length=10, description="この日から（YYYY-MM-DD）")] = "",
    date_to: Annotated[str, Field(max_length=10, description="この日まで（YYYY-MM-DD）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """本会議・委員会の会議（新しい順）と出欠。meeting_id を指定すると 1 つの会議の出席・欠席の議員、その会議の質疑（speech_id）と議決。
    person_id を指定すると、その議員の会議ごとの出欠と、出席・欠席の数（年・会議の種類ごと）"""
    q = clean_text(query, "query")
    d0, d1 = check_date(date_from, "date_from"), check_date(date_to, "date_to")
    with _Query() as c:
        if meeting_id:
            mid = check_id("meeting", meeting_id)
            m = rows(c, """SELECT m.id AS meeting_id, m.held_on, m.name, m.body_kind, m.committee_id, cm.name AS committee, m.session_id,
                                  ss.name AS session, m.minutes_url, m.source_id
                             FROM meeting m LEFT JOIN committee cm ON cm.id = m.committee_id LEFT JOIN session ss ON ss.id = m.session_id
                            WHERE m.id = ?""", [mid])
            if not m:
                raise no_row(c, mid, "会議")
            att = rows(c, """SELECT a.person_id, p.display_name, a.status, a.source_id FROM meeting_attendance a JOIN person p ON p.id = a.person_id
                              WHERE a.meeting_id = ? ORDER BY CASE a.status WHEN '出席' THEN 0 ELSE 1 END, p.display_kana""", [mid])
            sp = rows(c, f"""SELECT s.id AS speech_id, s.kind, s.person_id, p.display_name AS questioner,
                                    COALESCE(o.name, s.org_label_at_time) AS faction_at_time, s.source_id
                               FROM speech s JOIN person p ON p.id = s.person_id LEFT JOIN org o ON o.id = s.org_id
                              WHERE s.meeting_id = ? AND s.kind NOT IN ({EXCLUDED_SQL}) ORDER BY s.order_in_day, s.id""", [mid, *EXCLUDED_KINDS])
            dec = rows(c, """SELECT d.id AS decision_id, d.bill_id, b.number, b.title, d.result, d.is_unanimous, d.source_id
                               FROM decision d JOIN bill b ON b.id = d.bill_id WHERE d.meeting_id = ? ORDER BY d.id""", [mid])
            return respond({"meeting": {**m[0], "attendance_counts": {"出席": sum(1 for a in att if a["status"] == "出席"),
                                                                       "欠席": sum(1 for a in att if a["status"] == "欠席")},
                                        "attendance": att, "speeches": sp, "decisions": dec}},
                           [NOTE_MEETING, NOTE_PROCEDURAL, "speeches の原文は get_speech、decisions の賛否は get_bill_votes で参照できます。"])
        where, args = ["1 = 1"], []
        pid = None
        if person_id:
            pid = check_id("person", person_id)
            check_member(c, pid)
            where.append("a.person_id = ?")
            args.append(pid)
            if status:
                where.append("a.status = ?")
                args.append(status)
        elif status:
            raise ToolError("status は person_id と一緒に指定してください")
        if committee_id:
            cid = check_id("committee", committee_id)
            if not c.execute("SELECT 1 FROM committee WHERE id = ?", [cid]).fetchone():
                raise no_row(c, cid, "委員会")
            where.append("m.committee_id = ?")
            args.append(cid)
        if session_id:
            sid = check_id("session", session_id)
            if not c.execute("SELECT 1 FROM session WHERE id = ?", [sid]).fetchone():
                raise no_row(c, sid, "会期")
            where.append("m.session_id = ?")
            args.append(sid)
        if body_kind:
            where.append("m.body_kind = ?")
            args.append(body_kind)
        if q:
            where.append("m.name LIKE ? ESCAPE '\\'")
            args.append(like(q))
        if d0:
            where.append("m.held_on >= ?")
            args.append(d0)
        if d1:
            where.append("m.held_on <= ?")
            args.append(d1 if len(d1) == 10 else d1 + "-99")
        w = " AND ".join(where)
        frm = "meeting m" + (" JOIN meeting_attendance a ON a.meeting_id = m.id" if pid else "")
        att_cols = "a.status AS attendance, a.source_id AS attendance_source_id," if pid else ""
        total = c.execute(f"SELECT count(*) FROM {frm} WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT m.id AS meeting_id, m.held_on, m.name, m.body_kind, m.committee_id, m.session_id, m.minutes_url,
                   {att_cols}
                   (SELECT count(*) FROM meeting_attendance x WHERE x.meeting_id = m.id AND x.status = '出席') AS present,
                   (SELECT count(*) FROM meeting_attendance x WHERE x.meeting_id = m.id AND x.status = '欠席') AS absent,
                   (SELECT count(*) FROM speech s WHERE s.meeting_id = m.id AND s.kind NOT IN ({EXCLUDED_SQL})) AS speeches,
                   (SELECT count(*) FROM decision d WHERE d.meeting_id = m.id) AS decisions, m.source_id
              FROM {frm} WHERE {w}
             ORDER BY m.held_on DESC, m.id DESC LIMIT ? OFFSET ?""", [*EXCLUDED_KINDS] + args + [limit, offset])
        summary = None
        if pid:
            sm = rows(c, f"""SELECT substr(m.held_on, 1, 4) AS year, m.body_kind, a.status, count(*) AS n FROM {frm} WHERE {w}
                              GROUP BY 1, 2, 3 ORDER BY 1 DESC, 2, 3""", args)
            summary = {"出席": sum(r["n"] for r in sm if r["status"] == "出席"), "欠席": sum(r["n"] for r in sm if r["status"] == "欠席"),
                       "by_year_body": sm}
    body = {"filter": {"person_id": pid, "committee_id": committee_id or None, "session_id": session_id or None,
                       "body_kind": body_kind or None, "status": status or None, "query": q or None, "date_from": d0, "date_to": d1}}
    if summary is not None:
        body["attendance_summary"] = summary
    body.update({"items": items, "paging": paging(limit, offset, len(items), total)})
    notes = [NOTE_MEETING, "present・absent は会議録の出席者・欠席者の欄の、出欠を記録している人（上の範囲。当時の議員の全員ではありません）の数、speeches は質疑の数（議事進行の定型の発言を除く）、decisions はその会議の議決の数です。"]
    if pid:
        notes.append("attendance_summary は絞り込んだ会議のうち、この議員の出席・欠席の数です。会議録に名前の記載がない会議（委員でない委員会など）は含みません。")
    return respond(body, notes)


@mcp.tool(annotations=READ_ONLY)
def get_sessions(
    year: Annotated[int | None, Field(ge=2000, le=2100, description="会期の年（例 2025）。newsletters の時は発行の年")] = None,
    newsletters: Annotated[bool, Field(description="会期の代わりに、区議会だより（区議会の広報紙）の号の一覧（2010年の第194号から）を返す")] = False,
    limit: Limit = 50,
    offset: Offset = 0,
) -> dict[str, Any]:
    """区議会の会期（定例会・臨時会。新しい順）：期間・議決の結果の公開の状況・議案と議決・会議・態度表明の数・その会期を載せた区議会だよりの号。session_id は get_meetings の絞り込みに使う。
    newsletters=true で、区議会だよりの号の一覧（号・発行日・載っている会期。PDF の URL は sources）"""
    if newsletters:
        where, args = ("n.published_on LIKE ?", [f"{year}-%"]) if year else ("1 = 1", [])
        with _Query() as c:
            total = c.execute(f"SELECT count(*) FROM newsletter n WHERE {where}", args).fetchone()[0]
            items = rows(c, f"SELECT n.id AS newsletter_id, n.number, n.session_label, n.published_on, n.source_id FROM newsletter n WHERE {where} "
                            "ORDER BY n.number DESC LIMIT ? OFFSET ?", args + [limit, offset])
            ses = rows(c, "SELECT id AS session_id, name, newsletter_id FROM session WHERE newsletter_id IS NOT NULL ORDER BY start_date")
        for i in items:
            nid = i.pop("newsletter_id")
            i["sessions"] = [{k: v for k, v in s.items() if k != "newsletter_id"} for s in ses if s["newsletter_id"] == nid]
        return respond({"filter": {"year": year, "newsletters": True}, "items": items, "paging": paging(limit, offset, len(items), total)},
                       ["区議会だよりは中央区議会の広報紙です。published_on は紙面の発行日で、発行日より前に公開される号があります。sessions は、その号が議決・一般質問を載せている会期です"
                        "（議案・質問の収集の範囲は2019年5月からのため、それより前の号は空です）。"])
    where, args = ("ss.year = ?", [year]) if year else ("1 = 1", [])
    with _Query() as c:
        total = c.execute(f"SELECT count(*) FROM session ss WHERE {where}", args).fetchone()[0]
        items = rows(c, f"""
            SELECT ss.id AS session_id, ss.name, ss.year, ss.kind, ss.number, ss.start_date, ss.end_date,
                   ss.results_status = '取得済み' AS results_published, ss.results_checked_on, ss.decisions_loaded,
                   (SELECT count(*) FROM bill b WHERE b.session_id = ss.id) AS bills,
                   (SELECT count(*) FROM decision d JOIN bill b ON b.id = d.bill_id WHERE b.session_id = ss.id) AS decisions,
                   (SELECT count(*) FROM meeting m WHERE m.session_id = ss.id) AS meetings,
                   (SELECT count(*) FROM faction_stance fs WHERE fs.session_id = ss.id) AS faction_stances,
                   ss.source_id
              FROM session ss WHERE {where}
             ORDER BY ss.start_date DESC, ss.id DESC LIMIT ? OFFSET ?""", args + [limit, offset])
        nls = newsletters_by_session(c, [i["session_id"] for i in items])
    notes = ["results_published が false の会期は、区議会の議決結果のページが未公開です（results_checked_on の時点）。newsletter はその会期の議決・一般質問の要旨を載せた区議会だよりの号です。"
             "bills・decisions はその会期の議案と議決の数（議案の一覧は search_bills の year）、meetings はその会期の会議の数（閉会中の委員会はその前の会期に数えています）、"
             "faction_stances は予算・決算特別委員会での会派の態度表明の数（get_orgs）です。"]
    for i in items:
        i["results_published"] = bool(i["results_published"])
        i["newsletter"] = nls.get(i["session_id"])
    unpub = [i for i in items if not i["results_published"]]
    for u in unpub:
        notes.append(f"{u['name']}の議決は、区議会の議決結果のページが未公開のため（{u['results_checked_on'] or ''} 時点）、"
                     + ("区議会だよりの「議案の審議結果」の表から掲載しています。" if u["decisions_loaded"] == "全部" else "掲載していません。"))
    for i in items:
        i.pop("decisions_loaded")
    return respond({"filter": {"year": year}, "items": items, "paging": paging(limit, offset, len(items), total)}, notes)


# ----------------------------------------------------------------- 政務活動費（サイトの議員のページと同じ。person_json.py の expenses）
EXPENSE_CATS = ("広報広聴費", "研究研修費", "資料費", "事務費", "視察調査費", "人件費")
NOTE_EXPENSE = ("政務活動費の値は、区議会が公開している収支報告書の総括表の値（年度ごと・円）です。granted は交付の決定額、confirmed は確定した交付額、"
                "spent_total は支出の合計、remaining は confirmed − spent_total（負の値は支出が交付額を超えた分）、returned は返還した額です。"
                "items は支出の項目ごとの額です。期間が年度の一部の行（period_label に月がある行）は、その月の分です。")
NOTE_EXPENSE_FACTION = ("この議員の所属会派は、政務活動費を会派として一括して受領・報告しています（by_faction が true）。"
                        "rows は会派の報告（会派の所属議員全員分）であり、この議員個人の額ではありません。")


def expense_rows(c: sqlite3.Connection, where: str, args: list, limit: int | None = None, offset: int = 0) -> list[dict]:
    lim = " LIMIT ? OFFSET ?" if limit else ""
    reps = rows(c, f"""SELECT r.id AS report_id, r.person_id, p.display_name, r.org_id, o.name AS org_name, r.fiscal_year, r.period_label,
                              r.granted, r.confirmed, r.spent_total, r.remaining, r.returned, r.source_id, r.note AS report_note
                         FROM expense_report r LEFT JOIN person p ON p.id = r.person_id LEFT JOIN org o ON o.id = r.org_id
                        WHERE {where} ORDER BY r.fiscal_year DESC, r.period_label DESC, r.id{lim}""", args + ([limit, offset] if limit else []))
    ids = [r["report_id"] for r in reps]
    its = rows(c, f"SELECT report_id, category, amount FROM expense_item WHERE report_id IN ({','.join('?' * len(ids))})", ids) if ids else []
    for r in reps:
        got = {i["category"]: i["amount"] for i in its if i["report_id"] == r["report_id"]}
        r["items"] = {k: got.get(k) for k in EXPENSE_CATS if k in got}
        if "消去法による推定" in (r.pop("report_note") or ""):
            r["person_match"] = "推定"
        for k in ("person_id", "display_name", "org_id", "org_name"):
            if r[k] is None:
                r.pop(k)
    return reps


@mcp.tool(annotations=READ_ONLY)
def get_expenses(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0001）。会派として報告している会派の議員は会派の報告を返す")] = "",
    org_id: Annotated[str, Field(max_length=8, description="会派の ID（例 O0027）。会派として受け取った報告")] = "",
    fiscal_year: Annotated[int | None, Field(ge=2000, le=2100, description="年度（例 2024）")] = None,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """政務活動費の収支報告（年度ごとの総括表：交付額・支出の合計・残り・返還・項目ごとの額）。person_id を指定するとその議員の報告
    （会派として一括して報告している会派の議員は、所属した会派の報告。サイトの議員のページと同じ）。どちらも指定しないと全部の報告の一覧"""
    if person_id and org_id:
        raise ToolError("person_id と org_id はどちらか一方を指定してください")
    fy = (" AND r.fiscal_year = ?", [fiscal_year]) if fiscal_year else ("", [])
    with _Query() as c:
        by_faction = False
        if person_id:
            pid = check_id("person", person_id)
            check_member(c, pid)
            reps = expense_rows(c, "r.person_id = ?" + fy[0], [pid] + fy[1])
            if not reps and not c.execute("SELECT 1 FROM expense_report WHERE person_id = ?", [pid]).fetchone():
                orgs = [r["org_id"] for r in rows(c, """SELECT DISTINCT a.org_id FROM affiliation a JOIN org o ON o.id = a.org_id
                                                         WHERE a.person_id = ? AND o.kind = '会派'""", [pid])]
                if orgs:
                    reps = expense_rows(c, f"r.org_id IN ({','.join('?' * len(orgs))})" + fy[0], orgs + fy[1])
                    by_faction = bool(reps) or bool(c.execute(f"SELECT 1 FROM expense_report WHERE org_id IN ({','.join('?' * len(orgs))})", orgs).fetchone())
            total = len(reps)
            reps = reps[offset:offset + limit]
            used = [k for k in EXPENSE_CATS if any(r["items"].get(k) for r in reps)]
            body = {"person_id": pid, "by_faction": by_faction, "categories": used, "zero_categories": [k for k in EXPENSE_CATS if k not in used]}
        else:
            where, args = "1 = 1", []
            if org_id:
                oid = check_id("org", org_id)
                if not c.execute("SELECT 1 FROM org WHERE id = ?", [oid]).fetchone():
                    raise no_row(c, oid, "会派・政党")
                where, args = "r.org_id = ?", [oid]
            total = c.execute(f"SELECT count(*) FROM expense_report r WHERE {where}{fy[0]}", args + fy[1]).fetchone()[0]
            reps = expense_rows(c, where + fy[0], args + fy[1], limit, offset)
            body = {"org_id": org_id or None}
    body.update({"fiscal_year": fiscal_year, "items": reps, "paging": paging(limit, offset, len(reps), total)})
    notes = [NOTE_EXPENSE]
    if any(r.get("person_match") for r in reps):
        notes.append("person_match が「推定」の行は、総括表に記載の氏名が議員名簿の氏名と異なり、ほかの議員の分との突き合わせから、この議員の分と推定したものです。同じ人であると記載した資料は確認できていません。")
    if by_faction:
        notes.append(NOTE_EXPENSE_FACTION)
    if person_id and not reps:
        notes.append("条件に合う政務活動費の報告は確認できていません。推測で補わず、その旨を回答してください。")
    if person_id:
        notes.append("zero_categories は、返した行のどれにも支出の無い項目です（サイトの議員のページの表に出さない項目）。")
    return respond(body, notes)


# ----------------------------------------------------------------- 区議会議員選挙（区長選は get_mayor_elections）
NOTE_ELECTION = ("区議会議員選挙の結果は、中央区選挙管理委員会の選挙の記録・選挙結果の値です。vote_share_pct は計算した値です"
                 "（得票 ÷ 候補者の得票の合計 × 100。vote_share_is_computed が true）。得票の小数は同じ名前の候補者の按分票です。"
                 "summary の lowest_winner_votes は当選者の最少の得票、runner_up_votes は次点の得票です。")
NOTE_ELECTION_DETAIL = ("precincts は投票区ごとの当日有権者数・投票者数・投票率、age_turnout は年代ごとの投票率（区の年代別投票状況の表）です。"
                        "表の無い選挙は空です。endorsements は選挙の記録・選挙公報などに載った推薦・支持の記載です。")


@mcp.tool(annotations=READ_ONLY)
def get_elections(
    election_id: Annotated[str, Field(max_length=8, description="選挙の ID（例 E2023）。区長選（E2023K など）は get_mayor_elections")] = "",
    year: Annotated[Literal[0, 2011, 2015, 2019, 2023, 2027], Field(description="選挙の年（2011・2015・2019・2023・2027。0 ならすべて）")] = 0,
) -> dict[str, Any]:
    """中央区議会議員選挙。指定しないと一覧（日程〈2027年は立候補予定者説明会を含む〉・定数・候補者の数・投票率・当選者の最少の得票と次点）。election_id か year を指定すると 1 つの選挙の全体：
    有権者数（男女）・投票者数・投票率・有効と無効・期日前投票、全候補者（届出の名前・党派・職業・年齢・新現・得票・得票率〈計算した値〉・順位・当落・推薦）、
    投票区別と年代別の投票率"""
    with _Query() as c:
        if election_id:
            eid = check_id("election", election_id)
            if eid.endswith("K"):
                raise ToolError(f"{eid} は中央区長選挙です。区長選挙の結果は get_mayor_elections で参照してください。")
            where, args = "e.id = ?", [eid]
        elif year:
            where, args = "substr(e.vote_date, 1, 4) = ?", [str(year)]
        else:
            where, args = "1 = 1", []
        els = rows(c, f"""SELECT e.id AS election_id, e.name, e.kind, e.status, e.notice_date, e.vote_date, e.seats,
                                 e.electorate_male, e.electorate_female, e.electorate_total, e.voters_total, e.turnout_pct,
                                 e.valid_votes, e.total_candidate_votes, e.invalid_votes, e.early_voters, e.absentee_voters,
                                 e.legal_threshold, e.deposit_threshold, e.concurrent_elections, e.note, e.source_id,
                                 s.candidates, s.winners, s.lowest_winner_votes, s.runner_up_votes
                            FROM election e LEFT JOIN v_election_summary s ON s.election_id = e.id
                           WHERE e.office = '区議会議員' AND {where} ORDER BY e.vote_date DESC""", args)
        if election_id and not els:
            raise no_row(c, eid, "区議会議員選挙")
        election_events(c, els)
        detail = bool(election_id or year)
        if detail:
            ids = [e["election_id"] for e in els]
            qm = ",".join("?" * len(ids))
            cands = rows(c, f"""SELECT ca.id AS candidacy_id, ca.election_id, ca.person_id, ca.filed_name, ca.filed_kana, ca.filed_gender, ca.age,
                                       ca.filed_occupation, ca.filed_party, ca.incumbency, ca.ballot_no, ca.votes, ca.vote_share_pct,
                                       ca.vote_share_derived AS vote_share_is_computed, ca.rank, ca.result, o.is_incumbent, ca.source_id
                                  FROM candidacy ca LEFT JOIN v_person_overview o ON o.person_id = ca.person_id
                                 WHERE ca.election_id IN ({qm}) ORDER BY ca.election_id, COALESCE(ca.rank, 999), ca.id""", ids) if ids else []
            cids = [x["candidacy_id"] for x in cands]
            ends = rows(c, f"""SELECT en.candidacy_id, en.kind, COALESCE(o.name, en.endorser_name) AS by_whom, en.source_id
                                 FROM endorsement en LEFT JOIN org o ON o.id = en.org_id
                                WHERE en.candidacy_id IN ({','.join('?' * len(cids))}) ORDER BY en.id""", cids) if cids else []
            cst = rows(c, f"""SELECT candidacy_id, status, on_earliest, on_latest, on_text, on_estimated, source_id FROM candidacy_status
                               WHERE candidacy_id IN ({','.join('?' * len(cids))}) ORDER BY on_earliest""", cids) if cids else []
            prec = rows(c, f"""SELECT election_id, precinct_no, polling_place, electorate_male, electorate_female, electorate_total,
                                      voters_male, voters_female, voters_total, turnout_pct, early_voters, source_id
                                 FROM election_precinct WHERE election_id IN ({qm}) ORDER BY election_id, precinct_no""", ids) if ids else []
            age = rows(c, f"""SELECT election_id, age_band, electorate_male, electorate_female, electorate_total, voters_male, voters_female,
                                     voters_total, turnout_male_pct, turnout_female_pct, turnout_pct, source_id
                                FROM election_age_turnout WHERE election_id IN ({qm}) ORDER BY election_id, band_order""", ids) if ids else []
            for x in cands:
                x["endorsements"] = [{k: v for k, v in e.items() if k != "candidacy_id"} for e in ends if e["candidacy_id"] == x["candidacy_id"]]
                sts = [{k: v for k, v in s.items() if k != "candidacy_id"} for s in cst if s["candidacy_id"] == x["candidacy_id"]]
                for s in sts:
                    s["on"] = span(s, "on")
                if sts:
                    x["announcements"] = sts
            for e in els:
                e["candidates_list"] = [{k: v for k, v in x.items() if k != "election_id"} for x in cands if x["election_id"] == e["election_id"]]
                e["precincts"] = [{k: v for k, v in p.items() if k != "election_id"} for p in prec if p["election_id"] == e["election_id"]]
                e["age_turnout"] = [{k: v for k, v in a.items() if k != "election_id"} for a in age if a["election_id"] == e["election_id"]]
    notes = [NOTE_ELECTION]
    if detail:
        notes.append(NOTE_ELECTION_DETAIL)
        notes.append("candidates_list の is_incumbent は今の議員かどうかで、person_id を get_member に使えます。announcements は選挙の前に公認候補予定者として発表された記録です。")
    else:
        notes.append("候補者・投票区別・年代別の投票率は election_id（または year）を指定すると返します。")
    if any(e["status"] == "予定" for e in els):
        notes.append("2027年の選挙の告示日・投票日は中央区選挙管理委員会が公表した日程によります（正式な告示の前）。events は立候補予定者説明会の日時・会場です。立候補予定者（政党の公式の発表）は get_candidates で参照できます。")
    notes.append("中央区長選挙の結果は get_mayor_elections で参照できます。")
    return respond({"filter": {"election_id": election_id or None, "year": year or None}, "elections": els}, notes)


# ----------------------------------------------------------------- 発信媒体の数（サイトの議員のページの「Web・SNS」と同じ値を含む）
FOLLOWER_LABEL = {"x": "フォロワー", "youtube": "登録者", "instagram": "フォロワー"}   # サイトと同じ（person_json.py）
PLATFORM_LABEL = {"web": "公式サイト", "x": "X", "youtube": "YouTube", "instagram": "Instagram", "facebook": "Facebook", "line": "LINE",
                  "blog": "ブログ", "note": "note", "tiktok": "TikTok"}


def old_ids_to_new(text: str | None) -> str | None:
    """文の中の旧い出典 ID（S26 など）を今の ID（S000026）に直す（サイトと同じ。media_account.verified_how）"""
    return re.sub(r"\bS(\d{1,3})\b", lambda m: "S" + m.group(1).zfill(6), text) if text else text


def latest_metric(platform: str, snaps: list[dict]) -> dict | None:
    """サイトの議員のページの数（フォロワー・登録者は対応する媒体だけ、それ以外は投稿の数）。いちばん新しい時点の値"""
    ss = [s for s in snaps if s["followers"] is not None or s["posts_count"] is not None]
    if not ss:
        return None
    last = ss[-1]
    if last["followers"] is not None and platform in FOLLOWER_LABEL:
        return {"label": FOLLOWER_LABEL[platform], "value": last["followers"], "as_of": last["as_of"], "source_id": last["source_id"]}
    if last["posts_count"] is not None:
        return {"label": "投稿", "value": last["posts_count"], "as_of": last["as_of"], "source_id": last["source_id"]}
    return None


@mcp.tool(annotations=READ_ONLY)
def get_media_stats(
    person_id: Annotated[str, Field(max_length=10, description="議員の ID（例 P0002）")],
    platform: Annotated[Literal["", "x", "web", "blog", "note", "youtube", "instagram", "facebook", "line", "tiktok"],
                        Field(description="媒体で絞り込む（空ならすべて）")] = "",
    month_from: Annotated[str, Field(max_length=7, description="月ごとの投稿数をこの月から（YYYY-MM）")] = "",
    month_to: Annotated[str, Field(max_length=7, description="月ごとの投稿数をこの月まで（YYYY-MM）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """議員 1 人の発信媒体（公式サイト・ブログ・X・YouTube など）：アカウント・本人のものと判断した根拠・フォロワー数などの時点の値（snapshots）・
    確認した期間、X の月ごとの投稿の数（items。種類〈本人の投稿・引用・返信・リポストなど〉ごと。新しい月から、ページ送り）"""
    pid = check_id("person", person_id)
    for v, n in ((month_from, "month_from"), (month_to, "month_to")):
        if v and not re.fullmatch(r"[0-9]{4}-[0-9]{2}", v):
            raise ToolError(f"{n} は YYYY-MM の形式で入力してください")
    with _Query() as c:
        check_member(c, pid)
        pw, pa = (" AND ma.platform = ?", [platform]) if platform else ("", [])
        accs = rows(c, f"""SELECT ma.id AS account_id, ma.platform, ma.url, ma.handle, ma.display_name, ma.is_personal, ma.state, ma.opened_on,
                                  ma.verified_how, ma.source_id
                             FROM media_account ma WHERE ma.person_id = ?{pw} ORDER BY ma.is_personal DESC, ma.id""", [pid] + pa)
        aids = [a["account_id"] for a in accs]
        qa = ",".join("?" * len(aids))
        snaps = rows(c, f"""SELECT media_account_id, as_of, followers, posts_count, last_post_earliest, last_post_latest, last_post_text,
                                   last_post_estimated, source_id
                              FROM media_snapshot WHERE media_account_id IN ({qa}) ORDER BY as_of, id""", aids) if aids else []
        colls = rows(c, f"""SELECT media_account_id, from_date, to_date, completeness, source_id FROM media_collection
                             WHERE media_account_id IN ({qa}) ORDER BY from_date""", aids) if aids else []
        where, args = [f"mm.media_account_id IN ({qa or 'NULL'})"], list(aids)
        if month_from:
            where.append("mm.month >= ?")
            args.append(month_from)
        if month_to:
            where.append("mm.month <= ?")
            args.append(month_to)
        w = " AND ".join(where)
        total = c.execute(f"SELECT count(*) FROM media_monthly mm WHERE {w}", args).fetchone()[0]
        items = rows(c, f"""SELECT mm.media_account_id AS account_id, ma.platform, mm.month, mm.post_type, mm.count, mm.is_partial, mm.source_id
                              FROM media_monthly mm JOIN media_account ma ON ma.id = mm.media_account_id
                             WHERE {w} ORDER BY mm.month DESC, mm.media_account_id, mm.id LIMIT ? OFFSET ?""", args + [limit, offset])
    for i in items:
        i["is_partial"] = bool(i["is_partial"]) if i["is_partial"] is not None else None
    for a in accs:
        a["label"] = PLATFORM_LABEL.get(a["platform"], a["platform"])
        a["verified_how"] = old_ids_to_new(a["verified_how"])
        ss = [{k: v for k, v in s.items() if k != "media_account_id"} for s in snaps if s["media_account_id"] == a["account_id"]]
        for s in ss:
            s["last_post"] = span(s, "last_post")
        a["latest"] = latest_metric(a["platform"], ss)
        a["snapshots"] = ss
        a["collections"] = [{**{k: v for k, v in cl.items() if k != "media_account_id"},
                             "completeness": COMPLETENESS_LABEL.get(cl["completeness"], cl["completeness"])}
                            for cl in colls if cl["media_account_id"] == a["account_id"]]
    return respond({"person_id": pid, "filter": {"platform": platform or None, "month_from": month_from or None, "month_to": month_to or None},
                    "accounts": accs, "items": items, "paging": paging(limit, offset, len(items), total)},
                   ["latest はサイトの議員のページに出している数（X・Instagram はフォロワー、YouTube は登録者、それ以外は投稿の数。as_of の時点）です。"
                    "snapshots はその時点ごとの値で、数の無い媒体（LINE など）は空です。verified_how は本人のアカウントと判断した根拠です。",
                    "items は X の月ごとの投稿の数（post_type ごと。全部＝すべての投稿）で、is_partial が true の月は月の一部の数です。"
                    "収集した範囲の数で、議員の比較に使う際は collections（確認した期間。確認済み・一部・未確認）を添えてください。",
                    "投稿の本文は返しません（出典の URL で確認してください）。"])


# ----------------------------------------------------------------- 数え方・掲載の方針（サイトの「このサイトについて」）
# サイトの「このサイトについて」（ui/site_v1/src/components/AboutPage.js）の文。サイトの文を変えたらここも合わせる。
# ご利用にあたっては NOTICE、議会の外の活動の数え方は DB の rubric_version（今の版）、出典を確認できた範囲は media_collection から作る（サイトと同じ）
ABOUT_SECTIONS: list[tuple[str, list[str]]] = [
    ("運営", ["運営者：NanaP Oda（note・X）",
              "訂正・削除の申し出：当面、X のダイレクトメッセージ（@NanapOda1989）でお受けします。"]),
    ("掲載の方針", [
        "掲載する事実には出典へのリンクを付けています。",
        "公式記録から算出・推定した値は「導出値」、本人の記載によるものは「本人の申告」と表示します。",
        "不明な事項は「未確認」とし、推測では補いません。各議員のページの「未確認事項」に掲載しています。",
        "分野・テーマの分類と、議会外の活動の数え方は本サイト独自の暫定の基準です。全議員に同じ基準を適用し、変更時は版を改めて前の版の結果も残します。",
        "公約の達成度の評価は、基準を検討中のため行っていません。",
        "議案の要旨等、区議会の記載をそのまま用いた部分は、本サイトのデータのライセンスの対象外です。",
        "会議録の原文（発言の文章）は各発言者の著作物であり、著作権法第40条第1項により利用しています。本サイトのデータのライセンスは及びません。",
        "議員の一覧は議席番号順です。",
        "議員の一覧の欠員3は、2023年5月からの任期の途中で議員でなくなった人の数です。押田まり子議員（2025年12月27日逝去）と木村克一議員（2026年11月20日逝去）の2人は、区議会のお知らせで確認しています。残る1人の日と理由は確認中です。https://www.kugikai.city.chuo.lg.jp/news/news_20260105.html https://www.kugikai.city.chuo.lg.jp/news/news_202611243.html",
        "中央区の基本情報の23区を比べる表とグラフでは、区の名前の末尾の「区」を省いています（港区・北区を除く）。「区部」は特別区（23区）の区域全体の値で、出典の統計の表記です。"]),
    ("公約・X の投稿・会議録・写真の扱い", [
        "公約：本人の文書の原文のまま掲載し、要約・加筆・再構成はしません。選挙公報からは、候補者ごとの掲載のうち公約の部分を抜粋して掲載しています。抜粋の場合はその旨を記し、全文の出典にリンクします。選挙公報から書き起こした文は、字は印刷の字体のままとし、英字・数字は半角、かっこと！？：＆／＃は全角、中黒は「・」、範囲の波線は「〜」、丸の印は「○」、和文と英数字の間の組版の空きは書かず、語句の区切りの空きは空白1つに揃えています。本人から削除の申し出があった場合は、原文を外して出典へのリンクのみとします。",
        "X の投稿：活動等の確認に用い、活動の日付・種類・要約と、投稿へのリンクを掲載します。本文は掲載しません。",
        "質問・答弁の原文：中央区議会の会議録から引用しています。各発言者の著作物であり、著作権法第40条第1項により利用しています。会議録は埋め込まず、中央区議会ホームページにリンクしています。本サイトのデータのライセンスの対象外であり、配布データには含めません。",
        "写真：中央区議会ホームページの議員名簿に掲載されている写真を、出所を明記して表示しています。写真には手を加えていません。配布データには含めません。削除のご依頼があれば速やかに取り下げます。写真は MCP では返しません（サイトの議員のページで参照できます）。"]),
    ("発言の数え方", [
        "一般質問：本会議での一般質問・代表質問を、区議会の質問事項一覧に載った回ごとに1件（再質問と答弁を含む）として数えています。会議録が未掲載の質問も数え、質問の日と項目を質問事項の一覧と本会議の結果から掲載しています。",
        "委員会での質疑：委員会（予算・決算特別委員会を含む）での質疑・意見と本会議での討論を、本人の発言から他の議員が発言するまでを1件として数えています。議事進行に関する定型の発言（動議、資料要求の申し出等）は含みません。",
        "「前の任期」は、現在の任期より前の任期の合計です。前の任期に区議会議員として在職していない議員は、0件ではなく「—」と表示します。"]),
    ("議案への賛否の導出", [
        "区議会は、議案ごとの賛否を会派単位で公表しています。議員個人の賛否は、議決日の所属会派の賛否と、会議録の出席の記録から導いた値（導出値）です。",
        "全会一致の議決は、会議録で出席を確認できた議員を「賛成」、欠席を確認できた議員を「欠席」とします。出席を確認できない場合は「全会一致（出席未確認）」と表示します。",
        "会議録に個人名の記録がある場合（退席・除斥等）や本人の申告がある場合は、その記録を優先します。",
        "議決日の所属会派を特定できない場合は「会派は不確定」と表示します。",
        "本会議の欠席は、会議録の欠席議員の欄に名前のある開会日を1日として数え、その日に議決された議案の件数を添えています。採決での退席は、出席した日のうち採決の際に退席した記録のある日数と件数です。欠席の理由は会議録に記載がありません。"]),
    ("請願の紹介議員", [
        "区議会の請願の一覧には、紹介議員が記載されていません。本サイトでは、会議録で紹介議員として言及された議員を紹介議員として掲載しています。",
        "言及には、本人の発言（「紹介議員として」等）、他の発言者が名前を挙げたもの、委員長の報告による紹介議員の追加を含みます。委員長が紹介議員に趣旨の説明を求め、その議員が説明した記録（議事の流れ）も含みます。",
        "紹介議員を取り消した旨の委員長の報告がある議員は、掲載しません。件数にも含めません。",
        "会議録に紹介議員の言及を確認できない請願は「確認できていない」と表示します。紹介議員がいないという意味ではありません。",
        "会議録では「紹介議員を代表して」等として一部の議員の名前しか出ないことがあり、掲載の議員が紹介議員の全員とは限りません。議員ごとの件数は実際より少ないことがあります。",
        "議員ごとの件数は請願の受理日の任期で数えます。2つの委員会に付託された請願は1件と数えます。在職していない任期は「—」と表示します。",
        "対象は平成23年5月以降に受理された請願です。"]),
    ("立候補予定者", [
        "政党が公式に発表した公認・推薦・支持と、本人がはっきり公表した表明を、分けて掲載しています。報道や第三者の予想は掲載の根拠としていません。",
        "「見つかっていない」は、公開情報を探しても政党の発表・本人の表明が見つからなかったという意味です。立候補しないという意味ではありません。",
        "現職でない立候補予定者のページには、本人や政党が公開している経歴・政策・Web・SNS と、過去の選挙公報の公約を、議員のページと同じ形で掲載しています。量の違いは、公開されている量の違いです。",
        "現職でない立候補予定者のうち、2019年5月より後に区議会議員だった人は、その間の議案への賛否・質問・委員会・政務活動費などの記録を、議員のページの「前の任期」と同じ基準で掲載しています（2026年12月の時点で1人）。",
        "並びは、政党の発表のある人の表と政策の表がよみの五十音順、現職の議員の状況の表が議席番号順です。",
        "立候補の届出ではありません。届出は告示日に行われます。",
        "政党の機関紙（公明新聞など）に掲載された公認の発表も、政党の公式の発表として扱います。",
        "政党ごとの発表の状況には、中央区の立候補予定者の発表が見つかっていない政党も掲載しています。",
        "年齢・職業・現新の別は、発表の記載のとおりです。現職でない立候補予定者の写真は掲載しません。"]),
    ("公約と、議会で取り上げた記録", [
        "対象は、今の議員の2023年の区議会議員選挙の公約です。土台は、全員が同じ大きさで載せた選挙公報です。公報に無い公約（マニフェストなど）は「ほかの文書の公約」に分けています。前の選挙の公約は、今の任期の記録とは時期が合わないため、つないでいません。",
        "つなぐ記録は、今の任期（2023年5月から）の本人の質問・質疑・意見、全会一致でない議案への賛否、本人が動いた議会の外の活動（要望・視察など）です。区の答弁や、ほかの議員の発言はつなぎません。",
        "公約ごとに、何を同じ事柄とみるかを先に決め、対象（誰・何）が同じで、手段か問題も同じ記録だけをつないでいます。例として触れただけのものはつなぎません。公約と反対の向きの発言も、事柄が同じならつなぎます。",
        "1つの公約に載せる記録は、多くても5件です。公約の事柄を正面から取り上げたものを先に、その中で新しいものから選び、日付の順に並べています。",
        "「見つかっていません」は、本人の今の任期の発言の全文を、言い方を変えた語で探し、質問の件名・議案の賛否・議会の外の活動も見て、つながる記録が無かったという意味です。取り組みが無いという意味ではありません。会議録に残らない働きかけや、区の担当部署とのやり取りは分かりません。",
        "特定の施策や対象を挙げていない公約と、選挙運動のやり方のように議会の記録で確かめられない公約は、つないでいません。",
        "調べた会議録は、本会議が2026年6月30日まで、委員会が2026年10月16日までです。令和7年度の決算特別委員会は会議録が未公開のため入っていません。2026年9月の一般質問は区議会の要旨、11月の一般質問は件名だけによります。",
        "委員会の質疑は、所属した委員会の分野に偏ります。予算・決算の特別委員会は、委員に選ばれた年だけ質疑があります。議長・委員長の期間は進行役になるため、質問や質疑が少なくなります。",
        "達成したかどうかの判定ではありません。公約の書き方や数は人によって違うため、記録の数で議員を比べることはできません。"]),
    ("いま公開している政策", [
        "本人の公式サイト・ブログ、所属政党のページなどにある政策を、大きな柱ごとに本サイトが短く言い直したものです。原文ではありません。正確な中身は出典をご覧ください。",
        "現職の議員と、現職でない立候補予定者を、同じ基準で掲載しています。立候補するかどうかとは関係がありません。",
        "前の選挙の時の政策は掲載せず、選挙公報などの公約の原文を「選挙公約」に掲載しています。いつの物かの記載が無いページの政策は「時期：記載なし」としています。",
        "議会での質問・答弁や SNS の個々の投稿は、政策として掲載していません。",
        "2026年12月28日に確認した内容です。"]),
    ("区長の記録", [
        "約束：1期目は2019年の中央区長選挙の選挙公報の本文です。2023年の中央区長選挙は無投票だったため、2期目は就任あいさつ（2023年4月27日、区のページ）で選挙中の約束として挙げた分野としています。",
        "約束の「その後の記録」は、議会の会議録（所信表明・答弁）と、区の基本計画・予算（案）・行政評価の記載から、約束の分野に触れた記録を日付の順に並べたものです。評価・判定はしていません。",
        "約束と区の事業・指標のつながりは、言葉と内容から本サイトが付けたものです。約束の文に事業の名前が無いものは推定です。",
        "「区の自己評価」は、中央区の行政評価の文書の言葉の引用です。区が自分の事業を評価したもので、本サイトの評価ではありません。事実の記録とは分けて表示しています。",
        "指標は、区の計画や行政評価に載っている基準・実績・目標の値を、時点と期限を添えて並べたものです。達成したかどうかの判定と差の計算はしていません。目標の期限が先のものもあります。",
        "議会での答弁：会議録で話し手が区長の発言のある質疑を数えています。副区長・部長などの答弁は数えていません。対象は2019年5月以降の会議です。2023年4月までの分は、今の議員と、その期間に議員だった立候補予定者（1人）の質疑への答弁です。ほかの元の議員の質疑は収集していません。",
        "区長が出した議案：会期の年ごとに数えています。全会一致でなかった議決が1つでもある議案を「全会一致でなかった」としています。",
        "区長交際費：区が公表している集計表の件数と金額です。令和元年度は2019年4月27日（就任の日）から、年度の途中の年は集計表の月までの値です。",
        "得票率：得票 ÷ 候補者の得票の合計 × 100 で計算した値です（小数第2位まで）。",
        "推薦：2019年の選挙公報の候補者の欄の記載です。政党の発表ではありません。",
        "区長と区長選挙の候補者は、議員の一覧・人数には含めていません。"]),
    ("データの収集（収集元と主な内容）", [
        "中央区議会ホームページ（会議録を含む）：議員名簿、会派、委員会、議決結果と会派別の賛否、請願の件名と審査結果、一般質問、区議会だより（号の一覧、議案の審議結果、予算・決算への会派の態度、会派の幹事長と正式名）、会議録（質問・答弁の原文、出欠、請願の紹介議員、区長の所信表明）、政務活動費の収支報告書",
        "中央区議会ホームページ（議員名簿）：議員の写真",
        "中央区選挙管理委員会（中央区ホームページ）：2027年の選挙の日程、選挙結果、選挙の記録、選挙公報（公約の原文）",
        "中央区ホームページ・中央区オープンデータ：人口・交通・施設・防災・財政の統計、施設の一覧、区長の就任あいさつ・交際費・海外出張、基本計画・予算（案）・行政評価",
        "議員本人の公式サイト・ブログ・note（選挙ドットコム・所属政党のサイトにある本人のページを含む）：経歴、連絡先、活動記録、公約、写真",
        "議員本人の X（旧 Twitter）：活動の日付・種類・要約、投稿の数",
        "議員本人の YouTube・Instagram：登録者・フォロワーの数",
        "インターネットアーカイブ（Wayback Machine）：現在は削除・更新されている過去のページ",
        "総務省・東京都選挙管理委員会：選挙の期日・定数、投票率",
        "東京都・国の機関（東京都総務局、警視庁、国土交通省、総務省など）：人口・地価・交通・施設・防災・財政などの統計、施設の一覧",
        "各政党の公式サイト（本部・都連・地域の支部）・機関紙の電子版：立候補予定者（公認・推薦・支持）の発表、議員の所属政党",
        "現職でない立候補予定者の公式サイト・選挙ドットコムの本人のページ：経歴、政策、Web・SNS のアカウント",
        "選挙ドットコム：過去の選挙の候補者のふりがな・年齢・現新の別、告示日",
        "年齢は、基準日時点の満年齢を生年月日から計算しています。"]),
    ("訂正・削除の申し出", [
        "訂正・削除のお申し出は、当面、X のダイレクトメッセージ（@NanapOda1989）でお受けします。訂正した場合は、その内容と理由を「訂正の記録」（topic=\"訂正\"）と、その議員のページの「訂正」の欄に記録します。選挙期間中（告示日から投票日の前日まで）の削除のお申し出には、24時間以内に対応します。"]),
    ("選挙期間中の取り扱い", [
        "投票日には候補者の情報を更新しません（前日までの情報はそのまま表示します）。",
        "本サイトは、特定の候補者への投票を依頼するものではありません。",
        "選挙に関する正式なお知らせは、中央区選挙管理委員会（中央区ホームページの「選挙」）でご確認ください。https://www.city.chuo.lg.jp/kusei/senkyo/index.html"]),
    ("データの提供", [
        "配布可能な部分のみを書き出したデータを提供する予定です（提供場所とライセンスは公開時に決定します）。公約の原文・会議録の原文（発言の文章）・写真・X の投稿本文は含めず、取得先（URL・ページ・番号）を記載します。"]),
]
RULE_TOPICS = {
    "活動の数え方": "議会の外の活動の数え方の本文（今の版。version で前の版）と版の一覧",
    "発言の数え方": "一般質問・委員会での質疑の数え方と、会議録の対象の期間",
    "このサイトについて": "ご利用にあたって・運営・掲載の方針・公約などの扱い・賛否の導出・請願・公約と議会で取り上げた記録（調べ方）・立候補予定者・区長の記録・データの収集・訂正・選挙期間中の取り扱い",
    "出典を確認できた範囲": "議会の外の活動の確認に用いた本人の発信を、議員・媒体ごとに確認できた期間（今の議員。議席の順）",
    "分類のタグ": "公約の分野・テーマのタグの一覧と定義（get_pledges の field・theme）",
    "列のライセンス": "データのライセンスの対象外の列と、配り方",
    "訂正": "訂正の記録",
}
COVER_COLS = (("web", "公式サイト"), ("blog", "ブログ"), ("x", "X"), ("other", "その他"))


def rubric_lines(body: str | None) -> list[str]:
    return [ln for ln in (body or "").splitlines() if ln.strip()]


def rubric_label(body: str | None, version: str) -> str:
    head = (body or "").splitlines()[0] if body else ""
    m = re.search(r"（([^）]*)）\s*$", head)
    return m.group(1) if m else version


def cover_spans(rs: list[dict]) -> list[dict]:
    """確認できた期間（未確認は除く）。続いている期間で、確認の仕方が同じものはつなぐ（サイトの「このサイトについて」と同じ）"""
    out: list[dict] = []
    for r in sorted((r for r in rs if r["completeness"] != "未取得"), key=lambda r: (r["from_date"], r["to_date"])):
        part = r["completeness"] != "取り切った"
        if out and out[-1]["partial"] == part and \
                (datetime.date.fromisoformat(r["from_date"]) - datetime.date.fromisoformat(out[-1]["to"])).days <= 1:
            out[-1]["to"] = max(out[-1]["to"], r["to_date"])
        else:
            out.append({"from": r["from_date"], "to": r["to_date"], "partial": part})
    return out


@mcp.tool(annotations=READ_ONLY)
def get_rules(
    topic: Annotated[Literal["", "活動の数え方", "発言の数え方", "このサイトについて", "出典を確認できた範囲", "分類のタグ", "列のライセンス", "訂正"],
                     Field(description="説明の項目（空なら項目の一覧）")] = "",
    version: Annotated[str, Field(max_length=8, description="活動の数え方の版の ID（例 RV0007）。空なら今の版")] = "",
    limit: Limit = 50,
    offset: Offset = 0,
) -> dict[str, Any]:
    """サイトの説明と数え方：議会の外の活動の数え方（今の版と前の版）・発言の数え方・「このサイトについて」の文（掲載の方針・賛否の導出・請願・公約と議会で取り上げた記録の調べ方・
    立候補予定者・区長の記録・訂正の窓口など）・出典を確認できた範囲・公約の分類のタグ・列のライセンス・訂正の記録。一覧の項目はページ送り"""
    if version and topic != "活動の数え方":
        raise ToolError("version は topic=\"活動の数え方\" と一緒に指定してください")
    with _Query() as c:
        if not topic:
            return respond({"topics": [{"topic": k, "about": v} for k, v in RULE_TOPICS.items()]},
                           ["topic を指定すると、その項目の本文・一覧を返します。"])
        if topic == "活動の数え方":
            vs = rows(c, """SELECT rv.id, rv.version, rv.status, rv.supersedes_id, rv.body FROM rubric_version rv
                             WHERE rv.rubric_id = (SELECT rubric_id FROM rubric_version WHERE id = ?) ORDER BY rv.id""", [ACTIVITY_RV])
            vid = version or ACTIVITY_RV
            if vid not in {v["id"] for v in vs}:
                raise ToolError(f"該当する活動の数え方の版がありません: {vid[:10]}（版の ID は versions を参照）")
            cur = next(v for v in vs if v["id"] == vid)
            r = rows(c, "SELECT r.name, r.purpose FROM rubric r JOIN rubric_version rv ON rv.rubric_id = r.id WHERE rv.id = ?", [vid])[0]
            counts = {x["verdict"]: x["n"] for x in rows(c, "SELECT verdict, count(*) AS n FROM activity_judgment WHERE rubric_version_id = ? GROUP BY verdict", [vid])}
            body = {"topic": topic, "rubric": {"id": vid, "name": r["name"], "purpose": r["purpose"], "label": rubric_label(cur["body"], cur["version"]),
                                               "status": cur["status"], "is_current": vid == ACTIVITY_RV, "supersedes_id": cur["supersedes_id"],
                                               "verdict_counts": counts, "lines": rubric_lines(cur["body"])},
                    "versions": [{"id": v["id"], "label": rubric_label(v["body"], v["version"]), "status": v["status"],
                                  "supersedes_id": v["supersedes_id"], "is_current": v["id"] == ACTIVITY_RV} for v in vs]}
            return respond(body, ["数え方は運営者が定めた暫定の基準で、全議員に同じ基準を当てています。版を改めた時は前の版の判定も残しています（get_member_activities は今の版）。",
                                  "verdict_counts はその版の判定の数（全員）です。status の「案」は暫定の版であることを示します。",
                                  "活動の一覧（get_member_activities と議員のページ）の要約は、本人の発信をもとに運営者が短くまとめたもので、本人の文ではありません。"])
        if topic == "発言の数え方":
            rv = rows(c, "SELECT rv.id, rv.version, rv.status, rv.body FROM rubric_version rv WHERE rv.id = 'RV0003'")
            mt = rows(c, "SELECT name, unit, definition FROM metric ORDER BY id")
            sp = c.execute("SELECT min(m.held_on), max(m.held_on) FROM speech s JOIN meeting m ON m.id = s.meeting_id").fetchone()
            lines = list(dict(ABOUT_SECTIONS)["発言の数え方"])
            if sp[0]:
                lines.append(f"対象は{int(sp[0][:4])}年{int(sp[0][5:7])}月以降の会議です。")
            return respond({"topic": topic, "lines": lines, "minutes_from": sp[0], "minutes_to": sp[1],
                            "rubric": ({"id": rv[0]["id"], "label": rubric_label(rv[0]["body"], rv[0]["version"]), "status": rv[0]["status"],
                                        "lines": rubric_lines(rv[0]["body"])} if rv else None),
                            "metrics": mt},
                           [NOTE_SPEECH_COUNT, NOTE_PROCEDURAL])
        if topic == "このサイトについて":
            secs = [{"heading": "ご利用にあたって", "lines": SITE_DISCLAIMER}] + [{"heading": h, "lines": ls} for h, ls in ABOUT_SECTIONS]
            sp = c.execute("SELECT min(m.held_on) FROM speech s JOIN meeting m ON m.id = s.meeting_id").fetchone()[0]
            return respond({"topic": topic, "sections": secs, "site": SITE_URL + "/about.html", "minutes_from": sp},
                           ["サイトの「このサイトについて」の文です（議会の外の活動の数え方は topic=\"活動の数え方\"、出典を確認できた範囲は topic=\"出典を確認できた範囲\"）。"
                            "データの時点は data_version・data_built_at です。"])
        if topic == "出典を確認できた範囲":
            mem = rows(c, """SELECT o.person_id, o.display_name, o.seat_number FROM v_person_overview o WHERE o.is_incumbent
                              ORDER BY COALESCE(o.seat_number, 99), o.person_id""")
            rs = rows(c, """SELECT ma.person_id, ma.platform, mc.from_date, mc.to_date, mc.completeness
                              FROM media_collection mc JOIN media_account ma ON ma.id = mc.media_account_id
                             ORDER BY ma.person_id, ma.platform, mc.from_date, mc.to_date""")
            sp = c.execute("SELECT min(m.held_on) FROM speech s JOIN meeting m ON m.id = s.meeting_id").fetchone()[0]
            items = []
            for m in mem[offset:offset + limit]:
                mine = [r for r in rs if r["person_id"] == m["person_id"]]
                cols = {}
                for k, label in COVER_COLS:
                    sel = [r for r in mine if (r["platform"] == k if k != "other" else r["platform"] not in ("web", "blog", "x"))]
                    cols[label] = cover_spans(sel)
                items.append({**m, "spans": cols})
            return respond({"topic": topic, "items": items, "paging": paging(limit, offset, len(items), len(mem))},
                           [f"議会の外の活動の確認に用いた本人の発信について、確認できた期間を媒体ごとに示します。partial が true は期間内の一部の記事・投稿のみを確認したもの、"
                            f"空の一覧は確認していないもの（未確認）です。会議録・区議会の記録は、全議員について{sp[:7] if sp else ''}以降を対象としています。",
                            "件数は本人の発信量と確認できた範囲に左右されるため、議員間の比較には適しません。媒体ごとの期間の詳細は get_media_stats で参照できます。"])
        if topic == "分類のタグ":
            total = c.execute("SELECT count(*) FROM pledge_tag").fetchone()[0]
            items = rows(c, "SELECT name, kind, field, definition FROM pledge_tag ORDER BY CASE kind WHEN '分野' THEN 0 ELSE 1 END, seq, name LIMIT ? OFFSET ?",
                         [limit, offset])
            return respond({"topic": topic, "items": items, "paging": paging(limit, offset, len(items), total)},
                           ["公約の項目の分野（field）・テーマ（theme）は、運営者がこのタグの定義で付けた分類です（get_pledges の query で絞り込めます）。"
                            "kind がテーマのタグの field は、そのテーマの属する分野です。"])
        if topic == "列のライセンス":
            total = c.execute("SELECT count(*) FROM column_license WHERE schema_name <> 'priv'").fetchone()[0]
            items = rows(c, """SELECT table_name, column_name, distribution, permission_kind, license_note, pointer FROM column_license
                                WHERE schema_name <> 'priv' ORDER BY table_name, column_name LIMIT ? OFFSET ?""", [limit, offset])
            return respond({"topic": topic, "items": items, "paging": paging(limit, offset, len(items), total)},
                           ["データのライセンスの対象外の列（著作物・区議会の記載のままの文など）と、配り方・取れる場所です。ここに無い列はデータのライセンスの対象です"
                            "（データ全体のライセンスは公開の時に決めます）。個人の情報（訂正を頼んだ人の名前・連絡先など）は、サイトにもデータにも出しません。"])
        total = c.execute("SELECT count(*) FROM correction").fetchone()[0]
        items = rows(c, """SELECT corrected_at, target_table, target_id, target_column, old_value, new_value, reason, source_id
                             FROM correction ORDER BY corrected_at DESC, id DESC LIMIT ? OFFSET ?""", [limit, offset])
        return respond({"topic": topic, "items": items, "paging": paging(limit, offset, len(items), total)},
                       ["訂正の記録（訂正した日・対象・内容・理由）です。訂正を頼んだ人の名前・連絡先は返しません。"]
                       + ([] if total else ["訂正の記録はまだありません。"]))


NOTE_STAT = ("統計の値は、区・東京都・国などの公的な統計の出典の表に載っている値です（出典は sources の URL・取得日）。"
             "computed の値（地域の割合・区分の総数に対する割合・23区の中の順位）と、value_is_computed が true の行"
             "（町丁の値を地域〈京橋・日本橋・月島〉ごとに足した値）は、出典の値から運営者が計算した値です（式と材料は computed.note）。"
             "比べる際は、時点（time・time_text）、時点の値か期間の値か（time_kind）、区分（category。分けない値と合計は「総数」）、"
             "範囲（population_scope。外国人を含むか・民営か など。住民基本台帳に外国人住民が含まれるのは2012年7月から）、"
             "単位（unit）、地域の細かさ（area_level）、出典の表（stat_table）の定義をそろえてください。")
NOTE_STAT_EMPTY = "条件に合う統計の値は確認できていません。推測や別の統計の値で補わず、確認できていない旨を回答してください。"
AREA_LEVELS = ("都", "区部", "区", "選挙区", "地域", "町丁", "投票区", "消防署")
AREA_LEVEL_RANK = {"地域": 1, "町丁": 2, "投票区": 3, "消防署": 4, "選挙区": 5, "区": 6, "区部": 7, "都": 8}
CHIIKI = ("京橋地域", "日本橋地域", "月島地域")
SERIES_KEYS = ("field", "stat_name", "stat_table", "measure", "category", "population_scope", "age_group")
# 区分の「総数」にあたる値（割合の分母）。学校基本統計は「国公私立計」
TOTAL_CATEGORIES = ("総数", "国公私立計")
# 足し合わせられる単位（区分の総数に対する割合・町丁の地域ごとの合計・地域の割合を計算するのはこの単位の値だけ。
#   率・比・価格・ランク・順位・係数・密度・1日あたりの便など、足しても意味の無い単位は計算しない）
ADDITIVE_UNITS = ("人", "千人", "世帯", "戸", "件", "事業所", "か所", "施設", "校", "学級", "園", "館", "床", "室", "台", "棟",
                  "団体", "冊", "面", "点", "㎡", "ha", "千円", "百万円", "億円")
# 区分の総数に対する割合を計算しない指標・区分（人口あたりの値・密度・差し引きの値〈流入超過・増減・収支〉と、
#   総数の内訳でない区分〈不詳補完値＝不詳を按分した別の推計〉）。割合が 100 を超える時も、内訳ではないので出さない
NO_SHARE_MEASURE_RE = re.compile(r"あたり|当たり|密度|超過|増減|収支")
NO_SHARE_CATEGORIES = ("不詳補完値",)
STAT_SYNONYMS = {"割合": "構成比", "比率": "構成比", "年少": "0〜14歳", "子ども": "0〜14歳", "生産年齢": "15〜64歳",
                 "老年": "65歳以上", "高齢者": "65歳以上", "単身": "単独世帯", "一人暮らし": "単独世帯",
                 "ひとり暮らし": "単独世帯", "保育園": "保育所", "外国籍": "外国人", "犯罪": "刑法犯", "治安": "刑法犯",
                 "乗降客": "乗降人員", "夜間人口": "常住人口"}
# 分野の別の呼び方（stat_field の field・page_title にそろえる。「・」と空白を除いて同じものも同じ分野とみなす）
FIELD_ALIASES = {"選挙": "投票率", "投票": "投票率", "防災": "安全・防災", "安全": "安全・防災", "治安": "安全・防災",
                 "事業所": "昼夜間人口", "昼間人口": "昼夜間人口", "公共施設": "施設", "予算": "財政", "決算": "財政"}
# 分野ごとの使い方（一覧のときに返す。出典・材料の事実だけを書く）
FIELD_HINTS = {
    "昼夜間人口": ("このデータの国勢調査（従業地・通学地による集計）は令和2年（2020年10月1日）が最新です。町丁別は令和2年だけです（area_level=町丁）。"
                  "令和2年の23区の常住人口は field=暮らし・統計「国勢調査」・指標「人口」にあります。"
                  "経済センサスの事業所数・従業者数は、範囲（population_scope：民営・国、地方公共団体 など）をそろえてください。"),
    "地価": ("区ごとの値は指標「平均価格」「対前年平均変動率」（category：住宅地・商業地・総数）、地点ごとの値は指標「地価公示価格」"
            "「基準地価格」「対前年変動率」（category：『標準地 中央-1（住宅地）』の形）です。地点の所在地・位置は get_ward_facilities(field='地価')。"
            "平均価格は年ごとに地点の入れ替えがあるため、同じ地点の価格の変化とは異なります。"),
    "交通": ("年間乗車人員の単位は、江戸バスが人、駅と都営バスが千人です。事業者ごとの合計の区分は『東京地下鉄・総数』の形です。"
            "駅・停留所・駐輪場・バスの系統の一覧は get_ward_facilities(field='交通')。計画・開業の年表は events です。"
            "統計「鉄道駅の乗降人員」は中央区ポケット案内の値（区内等の駅の1日平均乗降人員。JR は乗車人員）です。"
            "統計「都営地下鉄の各駅乗降人員」は東京都交通局の各駅乗降人員一覧の値（区内の都営地下鉄10駅の2025年度の1日平均乗車人員・降車人員。"
            "区分は『都営地下鉄・浅草線・東銀座駅』の形。乗車と降車の計は出典の表に無い）で、中央区ポケット案内とは出典が異なります。"),
    "施設": ("施設の数の公式な値は、この分野の統計（東京都の医療施設・公園調書・中央区政年鑑など）です。"
            "区内の小学校・中学校などの学校の数（学校基本統計）は分野「暮らし」にあります。"
            "施設の一覧（get_ward_facilities）を数えた件数は計算した値で、公式の数と一致しないことがあります。"),
    "安全・防災": ("刑法犯の認知件数の令和8年は1〜11月の累計（年の途中の値）です。町丁別は area_level=町丁（町丁不詳を含む）で、"
                "地域（京橋・日本橋・月島）を area に指定すると町丁の値を足した計算した値も返します。"
                "地震の地域危険度のランク・順位・危険量・係数は町丁ごとの値で、足し合わせません。避難場所などの一覧は get_ward_facilities(field='安全・防災')。"),
    "財政": ("地方債現在高・性質別歳出決算額・決算収支は、出典の版ごとに千円と百万円が混在しています（換算していません。unit を確認してください）。"
            "財政力指数・実質公債費比率の区部（特別区平均）はこのデータにありません。"),
    "投票率": ("指標は当日有権者数・投票者数・投票率、category は男・女・総数、age_group は年代です。"
              "投票区（area_level=投票区）の番号の振り方は2022年までとそれ以降で異なります。2023年の中央区長選挙は無投票のため値がありません。"
              "中央区議会議員選挙の当日有権者数・投票者数・投票率（全体・男女別・年代別）は、選挙の結果の表（pub.election・election_age_turnout）の値を"
              "同じ形で返します（stat_value_id は選挙の ID）。"
              "23区の比較では、中央区の値は区の年代別投票状況の表、ほかの22区は東京都選挙管理委員会の表から取っているため、23区の中の順位（rank_in_23ku）は付きません。"
              "候補者ごとの得票はこの道具では返しません。投票所の一覧は get_ward_facilities(field='投票率')。"),
}
_stat_cols: dict[str, Any] | None = None


def _sql_list(vals: tuple[str, ...]) -> str:
    """コードの中の定数の一覧を SQL の IN (...) の中身にする（入力から作らない）"""
    assert all("'" not in v for v in vals)
    return ",".join(f"'{v}'" for v in vals)


def stat_cols(c: sqlite3.Connection) -> dict[str, Any]:
    """古い版の SQLite（分野・区分・地域の細かさの列、表 stat_field・chocho が無い）でも動くように、無いものは式で埋める"""
    global _stat_cols
    if _stat_cols is None:
        have = {r[1] for r in c.execute("PRAGMA table_info(stat_value)")}
        if not have:
            raise ToolError("このデータの版には統計の値が入っていません。")
        tables = {r[0] for r in c.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}
        _stat_cols = {
            "field": "v.field" if "field" in have else "'人口'",
            "category": "v.category" if "category" in have else "'総数'",
            "area_level": "v.area_level" if "area_level" in have else
                          ("CASE WHEN v.area_code = '13000' THEN '都' WHEN v.area_code = '13100' THEN '区部' "
                           "WHEN v.area_code IS NOT NULL THEN '区' WHEN v.area LIKE '%地域' THEN '地域' ELSE '町丁' END"),
            "chocho": "v.chocho_code" if "chocho_code" in have else "NULL",
            "t_field": "stat_field" in tables, "t_chocho": "chocho" in tables and "chocho_code" in have,
            "t_facility": "facility" in tables, "t_event": "stat_event" in tables,
            "t_election": {"election", "election_age_turnout"} <= tables and "field" in have,
        }
    return _stat_cols


def stat_src(sc: dict, chiiki_sums: bool = False) -> str:
    """統計の値の行（列の名前をそろえた形）。chiiki_sums の時は、町丁の値を地域ごとに足した行（計算した値）も加える。
    出典の表に地域の値がある統計・時点は足さない（出典の値を使う）"""
    fo = "f.sort_order" if sc["t_field"] else "0"
    jf = " LEFT JOIN stat_field f ON f.field = v.field" if sc["t_field"] else ""
    chi, jc = ("cc.chiiki", " LEFT JOIN chocho cc ON cc.code = v.chocho_code") if sc["t_chocho"] else ("NULL", "")
    sql = f"""SELECT v.id, {sc['field']} AS field, {fo} AS field_order, v.stat_name, v.stat_table, v.measure,
                     {sc['category']} AS category, v.area, {sc['area_level']} AS area_level, v.area_code,
                     {sc['chocho']} AS chocho_code, {chi} AS chiiki, v.population_scope, v.age_group,
                     v.as_of, v.period_start, v.period_end, v.time_text, v.value, v.unit, v.note, v.source_id,
                     0 AS is_computed, NULL AS n_parts
                FROM stat_value v{jf}{jc}"""
    if sc.get("t_election"):
        sql += kugi_src(sc)
    if chiiki_sums and sc["t_chocho"]:
        sql += f"""
              UNION ALL
              SELECT NULL, v.field, {fo}, v.stat_name, v.stat_table, v.measure, v.category, ch.chiiki, '地域', NULL, NULL,
                     ch.chiiki, v.population_scope, v.age_group, v.as_of, v.period_start, v.period_end, v.time_text,
                     sum(v.value), v.unit, NULL, v.source_id, 1, count(*)
                FROM stat_value v JOIN chocho ch ON ch.code = v.chocho_code{jf}
               WHERE v.area_level = '町丁' AND ch.chiiki IS NOT NULL AND v.unit IN ({_sql_list(ADDITIVE_UNITS)})
                 AND NOT EXISTS (SELECT 1 FROM stat_value s2
                                  WHERE s2.stat_name = v.stat_name AND s2.measure = v.measure AND s2.area = ch.chiiki
                                    AND s2.population_scope = v.population_scope AND s2.age_group = v.age_group
                                    AND s2.category = v.category AND s2.time_text = v.time_text)
               GROUP BY v.field, v.stat_name, v.stat_table, v.measure, v.category, ch.chiiki, v.population_scope, v.age_group,
                        v.as_of, v.period_start, v.period_end, v.time_text, v.unit, v.source_id"""
    return sql


def kugi_src(sc: dict) -> str:
    """中央区議会議員選挙の当日有権者数・投票者数・投票率（表 election の全体、election_age_turnout の年代〈N歳代計・70歳以上〉と
    男女〈合計の行〉）を、統計の値の行と同じ列の形にする（サイトの投票率のページと同じ値。stat_value には入っていない）"""
    fo = "(SELECT sort_order FROM stat_field WHERE field = '投票率')" if sc["t_field"] else "0"
    wareki = ("CASE WHEN e.vote_date < '2019-05-01' THEN '平成' || (CAST(substr(e.vote_date, 1, 4) AS INTEGER) - 1988) "
              "ELSE '令和' || (CAST(substr(e.vote_date, 1, 4) AS INTEGER) - 2018) END || '年' || "
              "CAST(substr(e.vote_date, 6, 2) AS INTEGER) || '月' || CAST(substr(e.vote_date, 9, 2) AS INTEGER) || '日執行'")
    head = (f"SELECT e.id, '投票率', {fo}, '中央区議会議員選挙', NULL, ")
    tail = (", '中央区', '区', '13102', NULL, NULL, '総数', ")
    kugi = "e.office = '区議会議員' AND e.status = '終了'"
    out = []
    for m, col, unit in (("当日有権者数", "electorate_total", "人"), ("投票者数", "voters_total", "人"), ("投票率", "turnout_pct", "%")):
        out.append(f"""{head}'{m}', '総数'{tail}'全年齢', e.vote_date, NULL, NULL, {wareki}, e.{col}, '{unit}', NULL, e.source_id, 0, NULL
                FROM election e WHERE {kugi} AND e.{col} IS NOT NULL""")
        out.append(f"""{head}'{m}', '総数'{tail}
                     CASE WHEN a.age_band = '70歳以上' THEN a.age_band ELSE replace(a.age_band, '計', '') END,
                     e.vote_date, NULL, NULL, {wareki}, a.{col}, '{unit}', NULL, a.source_id, 0, NULL
                FROM election_age_turnout a JOIN election e ON e.id = a.election_id
               WHERE {kugi} AND (a.age_band LIKE '%歳代計' OR a.age_band = '70歳以上') AND a.{col} IS NOT NULL""")
    for cat, col in (("男", "turnout_male_pct"), ("女", "turnout_female_pct")):
        out.append(f"""{head}'投票率', '{cat}'{tail}'全年齢', e.vote_date, NULL, NULL, {wareki}, a.{col}, '%', NULL, a.source_id, 0, NULL
                FROM election_age_turnout a JOIN election e ON e.id = a.election_id
               WHERE {kugi} AND a.age_band = '合計' AND a.{col} IS NOT NULL""")
    return "".join(f"\n              UNION ALL\n              {x}" for x in out)


TIME_SQL = "COALESCE(v.as_of, v.period_start || '〜' || v.period_end)"
# 地域の並び：中央区 → 区の中の地域 → 町丁（区の町丁コードの順）→ 投票区（番号の順）→ 消防署 → 選挙区 → 23区（地方公共団体コードの順）→ 区部 → 都
AREA_ORDER_SQL = ("CASE WHEN v.area = '中央区' THEN 0 " +
                  " ".join(f"WHEN v.area_level = '{k}' THEN {n}" for k, n in AREA_LEVEL_RANK.items()) +
                  " ELSE 9 END, v.area_code, v.chocho_code, "
                  "CASE WHEN v.area_level = '投票区' AND instr(v.area, '投票区') > 2 "
                  "THEN CAST(substr(v.area, 2, instr(v.area, '投票区') - 2) AS INTEGER) END, v.area")


def area_sort_key(area: str, level: str, code: str | None, chocho: str | None) -> tuple:
    if area == "中央区":
        return (0, "", "", 0, area)
    m = re.match(r"第([0-9]+)投票区", area)
    return (AREA_LEVEL_RANK.get(level, 9), code or "", chocho or "", int(m.group(1)) if m else 0, area)


def norm_stat(v: str) -> str:
    return v.replace("～", "〜").replace("~", "〜").replace("－", "-")


def norm_area(v: str) -> str:
    """地域の名前：全角の数字・英字を半角に（銀座１丁目 → 銀座1丁目、第１投票区 → 第1投票区）"""
    return unicodedata.normalize("NFKC", v).replace("~", "〜")


def field_rows(c: sqlite3.Connection, sc: dict) -> list[dict]:
    if sc["t_field"]:
        return rows(c, "SELECT field, sort_order, page_path, page_title, note FROM stat_field ORDER BY sort_order")
    return [{"field": r[0], "sort_order": 0, "page_path": None, "page_title": r[0], "note": None}
            for r in c.execute(f"SELECT DISTINCT {sc['field']} FROM stat_value v ORDER BY 1")]


def resolve_field(c: sqlite3.Connection, sc: dict, fld: str) -> str:
    """分野の名前を表 stat_field の field にそろえる（ページの見出し・「・」の有無・別の呼び方も受け付ける）"""
    if not fld:
        return ""
    fs = field_rows(c, sc)
    flat = lambda s: re.sub(r"[・\s]", "", s or "")  # noqa: E731
    want = FIELD_ALIASES.get(fld, fld)
    for f in fs:
        if want in (f["field"], f["page_title"]) or flat(want) in (flat(f["field"]), flat(f["page_title"])):
            return f["field"]
    raise ToolError(f"分野「{fld[:20]}」の統計はありません。今ある分野：{'、'.join(f['field'] for f in fs)}")


def hay_sql() -> str:
    return "(v.stat_name || ' ' || COALESCE(v.stat_table, '') || ' ' || v.measure || ' ' || v.category || ' ' || v.age_group || ' ' || v.population_scope)"


def query_conds(q: str, hay: str | None = None) -> tuple[list[str], list]:
    hay = hay or hay_sql()
    where, args = [], []
    for t in terms(q):
        alt = STAT_SYNONYMS.get(t)
        where.append(f"({hay} LIKE ? ESCAPE '\\'" + (f" OR {hay} LIKE ? ESCAPE '\\'" if alt else "") + ")")
        args += [like(t)] + ([like(alt)] if alt else [])
    return where, args


def cap_list(xs: list, n: int, what: str) -> list:
    return xs if len(xs) <= n else xs[:n - 2] + [f"ほか {len(xs) - n + 2} {what}"]


def stat_catalog(c: sqlite3.Connection, sc: dict, field: str, q: str) -> dict:
    """引数なし：分野の一覧。field か query がある時：統計（分野・統計名・指標・単位）ごとに 1 行。
    年ごとに出典の表が分かれる統計（統計年鑑の各年版など）は stat_tables にまとめる"""
    src = stat_src(sc)
    fs = field_rows(c, sc)
    if not field and not q:
        cnt = {r["field"]: r for r in rows(c, f"""SELECT v.field, count(*) AS n_values,
                    count(DISTINCT v.stat_name || '|' || v.measure) AS n_statistics,
                    min(COALESCE(v.as_of, v.period_start)) AS time_from, max(COALESCE(v.as_of, v.period_end)) AS time_to,
                    group_concat(DISTINCT v.area_level) AS area_levels
                  FROM ({src}) v GROUP BY v.field""")}
        nfac = ({r[0]: r[1] for r in c.execute("SELECT field, count(*) FROM facility GROUP BY field")}
                if sc["t_facility"] else {})
        out = []
        for f in fs:
            r = cnt.get(f["field"])
            if not r:
                continue
            out.append({"field": f["field"], "page_title": f["page_title"],
                        "page_url": f"{SITE_URL}/{f['page_path']}" if f["page_path"] else None,
                        "description": f["note"], "n_values": r["n_values"], "n_statistics": r["n_statistics"],
                        "time_from": r["time_from"], "time_to": r["time_to"],
                        "area_levels": sorted((r["area_levels"] or "").split(","), key=lambda x: AREA_LEVEL_RANK.get(x, 0)),
                        "n_facility_rows": nfac.get(f["field"], 0)})
        return {"mode": "分野の一覧", "fields": out,
                "hint": ("field を指定して呼ぶと、その分野の統計の一覧（統計名・指標・単位・区分・地域・時点の範囲）を返します。"
                         "値は field・query（統計名・指標・区分・年齢の語）・category・area・area_level・year_from/year_to・latest_only で絞り込みます。"
                         "施設・場所の一覧は get_ward_facilities です。")}
    where, args = ["1 = 1"], []
    if field:
        where.append("v.field = ?")
        args.append(field)
    qw, qa = query_conds(q)
    where += qw
    args += qa
    w = " AND ".join(where)
    groups = rows(c, f"""
        SELECT v.field, v.stat_name, v.measure, v.unit, count(*) AS n_values,
               group_concat(DISTINCT v.category) AS categories,
               group_concat(DISTINCT v.population_scope) AS population_scopes,
               group_concat(DISTINCT v.age_group) AS age_groups,
               min(COALESCE(v.as_of, v.period_start)) AS time_from, max(COALESCE(v.as_of, v.period_end)) AS time_to,
               CASE WHEN max(v.as_of) IS NOT NULL THEN '時点' ELSE '期間' END AS time_kind,
               group_concat(DISTINCT s.publisher) AS publishers
          FROM ({src}) v JOIN source s ON s.id = v.source_id
         WHERE {w}
         GROUP BY v.field, v.stat_name, v.measure, v.unit ORDER BY min(v.field_order), v.stat_name, v.measure, v.unit""", args)
    areas: dict[tuple, list] = {}
    for r in c.execute(f"SELECT DISTINCT v.field, v.stat_name, v.measure, v.area, v.area_level, v.area_code, v.chocho_code "
                       f"FROM ({src}) v WHERE {w}", args):
        areas.setdefault(tuple(r[:3]), []).append(r[3:])
    tables: dict[tuple, list] = {}
    for r in c.execute(f"""SELECT v.field, v.stat_name, v.measure, v.stat_table FROM ({src}) v WHERE {w}
                            GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, max(COALESCE(v.as_of, v.period_end)) DESC, 4""", args):
        tables.setdefault(tuple(r[:3]), []).append(r[3])
    years: dict[tuple, set] = {}
    for r in c.execute(f"SELECT DISTINCT v.field, v.stat_name, v.measure, substr(COALESCE(v.as_of, v.period_start), 1, 4) "
                       f"FROM ({src}) v WHERE {w}", args):
        years.setdefault(tuple(r[:3]), set()).add(r[3])
    units: dict[tuple, set] = {}
    for g in groups:
        k = (g["field"], g["stat_name"], g["measure"])
        units.setdefault(k, set()).add(g["unit"])
        a = sorted(areas.get(k, []), key=lambda x: area_sort_key(*x))
        lv: dict[str, int] = {}
        for x in a:
            lv[x[1]] = lv.get(x[1], 0) + 1
        g["area_levels"] = {k2: lv[k2] for k2 in sorted(lv, key=lambda x: AREA_LEVEL_RANK.get(x, 0))}
        g["areas"] = cap_list([x[0] for x in a], 5, "地域")
        g["years"] = sorted(years.get(k, set()))
        g["stat_tables"] = cap_list([x for x in tables.get(k, []) if x], 3, "表（年ごとの版など）")
        for kk, n, what in (("categories", 12, "区分（category・query で絞り込めます）"), ("population_scopes", 8, "範囲"),
                            ("age_groups", 12, "年齢区分"), ("publishers", 5, "発行者")):
            g[kk] = cap_list((g[kk] or "").split(","), n, what)
    out = {"mode": "統計の一覧", "field": field or None, "statistics": groups,
           "hint": ("値は field・query（統計名・指標・区分・年齢の語）・category（区分の名前そのもの。categories の値）・"
                    "area・area_level・year_from/year_to で絞り込んで呼んでください。区分が複数ある統計は、category を指定しないと区分ごとの値が並びます。")}
    if field and FIELD_HINTS.get(field):
        out["field_hint"] = FIELD_HINTS[field]
    page = next((f for f in fs if f["field"] == field), None)
    if page and page["page_path"]:
        out["page_url"] = f"{SITE_URL}/{page['page_path']}"
    mixed = sorted(f"{k[1]}・{k[2]}：{'・'.join(sorted(u))}" for k, u in units.items() if len(u) > 1)
    if mixed:
        out["unit_mixed"] = mixed
    if field and sc["t_event"]:
        ev = rows(c, """SELECT id AS event_id, project, date_text, date_earliest, date_latest, event, note, source_id
                          FROM stat_event WHERE field = ? ORDER BY project, date_earliest, id""", [field])
        if ev:
            for e in ev:
                if e["note"] is None:
                    e.pop("note")
            out["events"] = ev
    return out


def match_areas(c: sqlite3.Connection, sc: dict, ar: str) -> tuple[list[str], bool]:
    """area の語を地域の名前にする。返り値は（地域の名前の一覧〈23区は "23区"〉, 区の中の地域を含むか）"""
    known = [(r[0], r[1]) for r in c.execute(f"SELECT DISTINCT v.area, {sc['area_level']} FROM stat_value v")]
    want: list[str] = []
    for t0 in terms(ar):
        t = norm_area(t0)
        if t == "23区":
            want.append("23区")
            continue
        hit = [a for a, _ in known if a in (t, t + "地域", t + "区")]
        if not hit:     # 投票区：「第1投票区」で、その番号の投票区（投票所の名前つき）すべて
            hit = [a for a, lv in known if lv == "投票区" and a.split("（")[0] == t]
        if not hit:     # 町丁：「銀座」で銀座1〜8丁目
            hit = [a for a, lv in known if lv == "町丁" and re.fullmatch(re.escape(t) + r"[0-9]+丁目", a)]
        if not hit:
            hit = [a for a, lv in known if lv == "消防署" and a == t + "消防署"]
        if not hit:
            raise ToolError(f"地域「{t0[:20]}」の統計はありません。指定できる地域：中央区・京橋・日本橋・月島・23区の区名・区部・23区・東京都・"
                            "東京第2区・町丁（銀座1丁目、銀座 など）・投票区（第1投票区 など）・消防署（京橋消防署 など）")
        want += hit
    return list(dict.fromkeys(want)), any(w in CHIIKI for w in want)


def explain_empty(c: sqlite3.Connection, src: str, where_wo_year: str, args_wo_year: list, q: str,
                  base_where: str, base_args: list, year_from: int | None, year_to: int | None,
                  field_where: str = "1 = 1", field_args: list | None = None) -> str:
    """条件に合う値が無い時の説明（何がある・何が無いかを、推測を交えず並べる）"""
    msg = [NOTE_STAT_EMPTY]
    if year_from or year_to:
        yr = c.execute(f"""SELECT v.stat_name, v.measure, group_concat(DISTINCT substr(COALESCE(v.as_of, v.period_start), 1, 4))
                             FROM ({src}) v WHERE {where_wo_year} GROUP BY 1, 2 ORDER BY 1, 2 LIMIT 6""", args_wo_year).fetchall()
        if yr:
            span_ = f"{year_from or ''}〜{year_to or ''}年"
            msg.append(f"{span_}の値はありません。この条件の統計がある年：" + "／".join(
                f"{s}・{m}：{'・'.join(sorted(set(y.split(','))))}" for s, m, y in yr) + "。")
            return " ".join(msg)
    for t in terms(q):
        tw, ta = query_conds(t)
        g = c.execute(f"""SELECT v.stat_name, group_concat(DISTINCT v.measure) FROM ({src}) v
                           WHERE {base_where} AND {tw[0]} GROUP BY 1 ORDER BY 1 LIMIT 4""", base_args + ta).fetchall()
        if g:
            msg.append(f"「{t}」を含む統計：" + "／".join(f"{s}（{'・'.join(cap_list(m.split(','), 8, '指標'))}）" for s, m in g) + "。")
            continue
        # 地域・区分・範囲の条件を外すとある時は、統計はあるが、その地域・区分の値が無いと伝える
        g2 = c.execute(f"""SELECT v.stat_name, group_concat(DISTINCT v.area_level), group_concat(DISTINCT v.category)
                             FROM ({src}) v WHERE {field_where} AND {tw[0]} GROUP BY 1 ORDER BY 1 LIMIT 4""",
                       (field_args or []) + ta).fetchall()
        if g2:
            msg.append(f"「{t}」の統計はありますが、指定した地域・区分・範囲の値はありません（"
                       + "／".join(f"{s}：地域の細かさ {'、'.join(sorted(set(lv.split(','))))}、区分 {'、'.join(cap_list(sorted(set(ct.split(','))), 6, '区分'))}"
                                   for s, lv, ct in g2) + "）。")
        else:
            msg.append(f"「{t}」を含む統計はありません。")
    msg.append("統計の一覧は field を指定して（引数なしなら分野の一覧を）呼んでください。")
    return " ".join(msg)


@mcp.tool(annotations=READ_ONLY)
def get_ward_stats(
    field: Annotated[str, Field(max_length=12, description="分野（人口、暮らし、昼夜間人口（ページの見出しは「昼夜間人口・事業所」）、地価、交通、施設、安全・防災、財政、投票率。引数なしで呼ぶと分野の一覧）")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="統計名・出典の表・指標・区分・年齢の語で絞り込む（部分一致。空白で区切ると全部を含むもの。例：0〜14歳 構成比、単独世帯、昼間人口、平均価格 商業地、刑法犯、投票率 20歳代）")] = "",
    category: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="区分の名前（完全一致。例：単独世帯、持ち家、公立、住宅地、男、総数、標準地 中央5-18（商業地）。空白で区切ると複数。空白を含む区分の名前は、全体をそのまま渡すと 1 つの区分として扱う。今ある区分は一覧の categories）")] = "",
    area: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="地域（中央区・京橋・日本橋・月島・港区などの区名・区部・東京都・23区・町丁〈銀座1丁目、銀座〉・投票区〈第1投票区〉・消防署〈京橋消防署〉。空白で区切ると複数）")] = "",
    area_level: Annotated[Literal["", "都", "区部", "区", "選挙区", "地域", "町丁", "投票区", "消防署"],
                          Field(description="地域の細かさで絞り込む（区＝23区の各区、地域＝京橋・日本橋・月島、町丁、投票区 など。空ならすべて）")] = "",
    population_scope: Annotated[str, Field(max_length=30, description="範囲（総数＝外国人を含む・日本人・外国人・民営 など。空ならすべて。今ある範囲は一覧の population_scopes）")] = "",
    year_from: Annotated[int | None, Field(ge=1900, le=2100, description="この年から（時点・期間のはじめの年。年度は年度のはじめの年）")] = None,
    year_to: Annotated[int | None, Field(ge=1900, le=2100, description="この年まで")] = None,
    latest_only: Annotated[bool, Field(description="統計ごと・区分ごと・地域ごとに最新の時点の値だけ（年の途中までの値より、通年・年度の値を優先）")] = False,
    catalog: Annotated[bool, Field(description="統計の一覧（分野・統計名・指標・単位・区分・地域・時点の範囲）を返す。field・query で絞り込める")] = False,
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """中央区の統計（区・都・国の公式統計の値。出典と時点つき）。サイトの「中央区の基本情報」の分野のページ
    （人口、暮らし、昼夜間人口（ページの見出しは「昼夜間人口・事業所」）、地価、交通、施設、安全・防災、財政、投票率）と同じ値。
    値・単位・時点・地域（area・area_level）・区分（category）と出典（sources の URL・取得日）を返す（新しい時点から）。
    引数なしで分野の一覧、field だけで分野の統計の一覧（交通は計画・開業の年表 events も）。
    比べる時は時点（time）と定義（区分 category・範囲 population_scope・単位 unit・出典の表 stat_table）をそろえる。区分が複数ある統計は category で絞る。
    computed は運営者が計算した値（区分の総数に対する割合・23区の中の順位・地域の割合など。式と材料は computed.note）。
    area に京橋・日本橋・月島を指定すると、町丁の値を地域ごとに足した値（value_is_computed が true。計算した値）も返す。
    条件に合う値が無い時はエラーで知らせる（推測で補わない）"""
    q = norm_stat(clean_text(query))
    cat_raw = norm_stat(clean_text(category, "category")).strip()
    cats = terms(cat_raw)
    ar = clean_text(area, "area")
    scope = clean_text(population_scope, "population_scope")
    if year_from and year_to and year_from > year_to:
        raise ToolError("year_from は year_to 以前の年にしてください")
    with _Query() as c:
        sc = stat_cols(c)
        fld = resolve_field(c, sc, clean_text(field, "field"))
        if cats:
            known_c = {r[0] for r in c.execute(f"SELECT DISTINCT {sc['category']} FROM stat_value v")}
            # 区分の名前に空白があるもの（「標準地 中央5-18（商業地）」「G 情報通信業」など）は、全体が一致すればそのまま 1 つの区分
            if len(cats) > 1 and cat_raw in known_c:
                cats = [cat_raw]
            for t in cats:
                if t not in known_c:
                    near = sorted(k for k in known_c if t in k or k in t)[:10]
                    raise ToolError(f"区分「{t[:20]}」の統計はありません。"
                                    + (f"近い区分：{'、'.join(near)}。" if near else "")
                                    + "区分は field を指定した一覧（categories）で確かめてください。部分一致で探す時は query に入れてください。")
        if scope:
            known_s = [r[0] for r in c.execute("SELECT DISTINCT population_scope FROM stat_value ORDER BY 1")]
            if scope not in known_s:
                raise ToolError(f"範囲「{scope[:20]}」の統計はありません。範囲：{'、'.join(known_s)}")
        if catalog or not (q or cats or ar or area_level or scope or year_from or year_to or latest_only):
            return respond(stat_catalog(c, sc, fld, q), [NOTE_STAT])
        want, has_chiiki = match_areas(c, sc, ar) if ar else ([], False)
        sums = sc["t_chocho"] and (has_chiiki or area_level == "地域")
        src = stat_src(sc, chiiki_sums=sums)
        base_where, base_args = ["1 = 1"], []
        if fld:
            base_where.append("v.field = ?")
            base_args.append(fld)
        if cats:
            base_where.append(f"v.category IN ({','.join('?' * len(cats))})")
            base_args += cats
        if want:
            cond = []
            if "23区" in want:
                cond.append("v.area_level = '区'")
            names = [x for x in want if x != "23区"]
            if names:
                cond.append(f"v.area IN ({','.join('?' * len(names))})")
                base_args += names
            base_where.append("(" + " OR ".join(cond) + ")")
        if area_level:
            base_where.append("v.area_level = ?")
            base_args.append(area_level)
        if scope:
            base_where.append("v.population_scope = ?")
            base_args.append(scope)
        qw, qa = query_conds(q)
        where, args = base_where + qw, base_args + qa
        yexpr = "CAST(substr(COALESCE(v.as_of, v.period_start), 1, 4) AS INTEGER)"
        ywhere, yargs = [], []
        if year_from:
            ywhere.append(f"{yexpr} >= ?")
            yargs.append(year_from)
        if year_to:
            ywhere.append(f"{yexpr} <= ?")
            yargs.append(year_to)
        w = " AND ".join(where + ywhere)
        all_args = args + yargs
        # 最新・並びは出典の表をまたいで数える（統計年鑑のように年ごとに表の版が分かれる統計を 1 本の推移として扱う）。
        #   最新は、通年・年度の値（期間が 360 日以上）と時点の値を優先し、年の途中までの値（刑法犯の令和8年1〜11月など）は
        #   同じ系列に通年の値が無い時だけ使う
        part = "v.field, v.stat_name, v.measure, v.category, v.area, v.population_scope, v.age_group"
        full = "(v.as_of IS NOT NULL OR julianday(v.period_end) - julianday(v.period_start) >= 360)"
        if latest_only:
            base = f"""SELECT v.*, max(CASE WHEN {full} THEN COALESCE(v.as_of, v.period_end) END) OVER win AS latest_full_,
                              max(COALESCE(v.as_of, v.period_end)) OVER win AS latest_any_
                         FROM ({src}) v WHERE {w} WINDOW win AS (PARTITION BY {part})"""
            sel = f"SELECT * FROM ({base}) v WHERE COALESCE(as_of, period_end) = COALESCE(latest_full_, latest_any_)"
        else:
            sel = f"SELECT * FROM ({src}) v WHERE {w}"
        # 並び：query の語が指標・区分・年齢に全部入っている行を先に（統計名・出典の表の名前だけで当たった行は後に）
        hw, ha = query_conds(q, "(v.measure || ' ' || v.category || ' ' || v.age_group)")
        hit_order = f"CASE WHEN {' AND '.join(hw)} THEN 0 ELSE 1 END, " if hw else ""
        items = rows(c, f"""
            SELECT v.id AS stat_value_id, v.field, v.stat_name, v.stat_table, v.measure, v.category,
                   v.area, v.area_level, v.chiiki AS chiiki_, v.population_scope, v.age_group,
                   CASE WHEN v.as_of IS NOT NULL THEN '時点' ELSE '期間' END AS time_kind,
                   {TIME_SQL} AS time, v.time_text, v.value, v.unit, v.note, v.source_id,
                   v.area_code AS area_code_, v.is_computed AS is_computed_, v.n_parts AS n_parts_, count(*) OVER () AS total_
              FROM ({sel}) v
             ORDER BY {hit_order}v.field_order, v.field, v.stat_name, v.measure,
                      CASE WHEN v.category IN ({_sql_list(TOTAL_CATEGORIES)}) THEN 0 ELSE 1 END, v.category,
                      CASE WHEN v.population_scope = '総数' THEN 0 ELSE 1 END, v.population_scope,
                      CASE WHEN v.age_group = '全年齢' THEN 0 ELSE 1 END, v.age_group,
                      COALESCE(v.as_of, v.period_start) DESC, {AREA_ORDER_SQL}
             LIMIT ? OFFSET ?""", all_args + ha + [limit, offset])
        total = items[0]["total_"] if items else c.execute(f"SELECT count(*) FROM ({sel})", all_args).fetchone()[0]
        if total == 0:
            raise ToolError(explain_empty(c, src, " AND ".join(where), args, q, " AND ".join(base_where), base_args,
                                          year_from, year_to, "v.field = ?" if fld else "1 = 1", [fld] if fld else []))
        skipped = []
        if latest_only:   # 年の途中までの値で、同じ系列（地域は問わない）に通年・年度の値があるもの＝最新に選ばなかったもの
            skipped = [r[0] for r in c.execute(f"""
                SELECT DISTINCT v.stat_name || '：' || v.time_text FROM ({src}) v
                 WHERE {w} AND NOT {full}
                   AND EXISTS (SELECT 1 FROM stat_value x WHERE x.stat_name = v.stat_name AND x.measure = v.measure
                                  AND x.category = v.category AND x.population_scope = v.population_scope AND x.age_group = v.age_group
                                  AND (x.as_of IS NOT NULL OR julianday(x.period_end) - julianday(x.period_start) >= 360)
                                  AND COALESCE(x.as_of, x.period_end) < v.period_end)
                 LIMIT 5""", all_args)]
        for i in items:
            if i["is_computed_"]:
                i["stat_value_id"] = None
                i["value_is_computed"] = True
                put_computed(i, "value", None,
                             f"{i['area']}に属する町丁（区の町丁別の地域区分）の{stat_label(i)}の合計（{i['n_parts_']} 町丁。"
                             f"{stat_table_name(i['stat_name'], i['stat_table'])}、{i['time_text']}。町丁不詳の値は含めていない）")
                i["computed"].pop("value", None)
        add_computed(c, sc, items)
    for i in items:
        for k in ("is_computed_", "n_parts_", "total_"):
            i.pop(k, None)
        chiiki = i.pop("chiiki_", None)
        if i["area_level"] == "町丁" and chiiki:
            i["chiiki"] = chiiki
        i.pop("area_code_", None)
        i.get("computed", {}).pop("_whats", None)
        if i["note"] is None:
            i.pop("note")
    notes = [NOTE_STAT]
    mixed = sorted({i["category"] for i in items})
    if not cats and len(mixed) > 1:
        notes.append(f"区分（category）の違う値が混ざっています（{'・'.join(mixed[:8])}{' ほか' if len(mixed) > 8 else ''}）。"
                     "値を比べる・足す際は category をそろえてください（category の引数で絞り込めます）。")
    by_measure: dict[str, set] = {}
    for i in items:
        by_measure.setdefault(i["measure"], set()).add(i["unit"])
    um = [f"{m}：{'・'.join(sorted(u))}" for m, u in sorted(by_measure.items()) if len(u) > 1]
    if um:
        notes.append(f"同じ指標で単位の違う値が混ざっています（{'／'.join(um)}）。出典の表の単位のままで、換算していません。"
                     "比べる・足す際は unit を確認し、単位をそろえてください。")
    if any(i.get("value_is_computed") for i in items):
        notes.append("value_is_computed が true の行は、町丁の値を地域（京橋・日本橋・月島）ごとに足した計算した値です"
                     "（町丁と地域の対応は区の町丁別の地域区分。町丁不詳の値はどの地域にも入れていません）。")
    if any(i["area_level"] == "投票区" for i in items):
        notes.append("投票区の番号の振り方は2022年までとそれ以降で異なります（同じ番号でも範囲・投票所が違うことがあります）。"
                     "比べる際は time と area（投票所の名前を含む）を確認してください。")
    if skipped:
        notes.append(f"latest_only では、同じ系列に通年・年度の値がある時は年の途中までの値を最新として選んでいません（{'、'.join(skipped)}）。"
                     "年の途中までの値は year_from で年を指定すると返します。")
    return respond({"mode": "値", "items": items, "paging": paging(limit, offset, len(items), total)}, notes)


def stat_label(i: dict, category: str | None = None) -> str:
    """値の名前：指標（区分・年齢・範囲）。例「一般世帯数（単独世帯）」「人口の構成比（総数・0〜14歳）」"""
    parts = [category or i["category"]]
    if i["age_group"] and i["age_group"] != "全年齢":
        parts.append(i["age_group"])
    if i["population_scope"] and i["population_scope"] != "総数":
        parts.append(i["population_scope"])
    return f"{i['measure']}（{'・'.join(parts)}）"


def stat_table_name(stat_name: str, stat_table: str | None) -> str:
    return f"{stat_name}「{stat_table}」" if stat_table else stat_name


def put_computed(i: dict, k: str, v: Any, formula: str) -> None:
    comp = i.setdefault("computed", {})
    comp[k] = v
    whats = comp.pop("_whats", []) + [f"{k}＝{formula}"]
    comp["_whats"] = whats
    comp["note"] = "運営者が計算した値。" + "／".join(whats)


def add_computed(c: sqlite3.Connection, sc: dict, items: list[dict]) -> None:
    """計算した値を computed に入れる：区の中の地域の割合（同じ統計・時点・単位の中央区の値に対する %）、
    区分の総数に対する割合（同じ統計・指標・地域・時点・単位の「総数」に対する %。同じ出典の表の総数を先に使う）、
    23区の中の順位（値の大きい順。区分の割合がある時は割合の大きい順も）。
    割合は足し合わせられる単位（ADDITIVE_UNITS）の値だけ。順位は 23区がそろい、単位が同じ時だけ。
    note には値ごとに式と材料（分子・分母の統計名・出典の表・時点）を書く（「計算した値」だけでは何から計算したか分からないため）"""
    def key(i: dict) -> tuple:
        return tuple(i[k] for k in SERIES_KEYS) + (i["time"],)

    src = stat_src(sc)
    cols = f"""v.field, v.stat_name, v.stat_table, v.measure, v.category, v.population_scope, v.age_group, {TIME_SQL} AS time"""
    need = {key(i) for i in items}
    if not need:
        return
    names = sorted({i["stat_name"] for i in items})
    in_names = f"v.stat_name IN ({','.join('?' * len(names))})"
    if any(i["area_level"] == "地域" for i in items):
        tot = {tuple(r[:-2]): (r[-2], r[-1]) for r in c.execute(
            f"SELECT {cols}, v.unit, v.value FROM ({src}) v WHERE v.area = '中央区' AND {in_names}", names)}
        for i in items:
            t = tot.get(key(i))
            if (i["area_level"] == "地域" and t and t[1] and t[0] == i["unit"] and i["unit"] in ADDITIVE_UNITS
                    and not NO_SHARE_MEASURE_RE.search(i["measure"]) and 0 <= i["value"] <= t[1]):
                put_computed(i, "share_of_chuo_pct", round(i["value"] / t[1] * 100, 2),
                             f"{i['area']}の{stat_label(i)} ÷ 中央区の{stat_label(i)} × 100"
                             f"（いずれも{stat_table_name(i['stat_name'], i['stat_table'])}、{i['time_text']}。小数第3位を四捨五入）")

    # 区分の総数（分母）：same[（分野, 統計, 表, 指標, 地域, 範囲, 年齢, 時点, 単位）]、無ければ表をまたいで 1 つに決まる時だけ。
    #   値は（分母の値, 分母の出典の表, 分母の区分）
    parts = [i for i in items if i["category"] not in TOTAL_CATEGORIES + NO_SHARE_CATEGORIES and i["unit"] in ADDITIVE_UNITS
             and not NO_SHARE_MEASURE_RE.search(i["measure"])]
    same: dict[tuple, tuple] = {}
    cross: dict[tuple, dict] = {}
    if parts:
        ms = sorted({i["measure"] for i in parts})
        pn = sorted({i["stat_name"] for i in parts})
        q = f"""SELECT v.field, v.stat_name, v.stat_table, v.measure, v.area, v.population_scope, v.age_group,
                       {TIME_SQL}, v.unit, v.value, v.category
                  FROM ({src}) v WHERE v.category IN ({','.join('?' * len(TOTAL_CATEGORIES))})
                   AND v.measure IN ({','.join('?' * len(ms))}) AND v.stat_name IN ({','.join('?' * len(pn))})"""
        for r in c.execute(q, list(TOTAL_CATEGORIES) + ms + pn):
            same[tuple(r[:9])] = (r[9], r[2], r[10])
            cross.setdefault(tuple(r[:2]) + tuple(r[3:9]), {}).setdefault(r[9], (r[9], r[2], r[10]))

    def denom(i: dict, area: str) -> tuple | None:
        d = same.get((i["field"], i["stat_name"], i["stat_table"], i["measure"], area, i["population_scope"], i["age_group"],
                      i["time"], i["unit"]))
        if d is None:
            s = cross.get((i["field"], i["stat_name"], i["measure"], area, i["population_scope"], i["age_group"], i["time"], i["unit"]), {})
            d = next(iter(s.values())) if len(s) == 1 else None
        return d if d and d[0] else None

    def share_formula(i: dict, d: tuple) -> str:
        _, d_table, d_cat = d
        src_ = (f"いずれも{stat_table_name(i['stat_name'], i['stat_table'])}" if d_table == i["stat_table"]
                else f"分子は{stat_table_name(i['stat_name'], i['stat_table'])}、分母は{stat_table_name(i['stat_name'], d_table)}")
        return f"{stat_label(i)} ÷ {stat_label(i, d_cat)} × 100（{i['area']}、{i['time_text']}。{src_}。小数第3位を四捨五入）"

    for i in parts:
        d = denom(i, i["area"])
        if d and 0 <= i["value"] <= d[0]:
            put_computed(i, "share_of_total_pct", round(i["value"] / d[0] * 100, 2), share_formula(i, d))

    wards = [i for i in items if i["area_level"] == "区"]
    if wards:
        wn = sorted({i["stat_name"] for i in wards})
        allw: dict[tuple, dict] = {}
        for r in c.execute(f"SELECT {cols}, v.area, v.unit, v.value FROM ({src}) v "
                           f"WHERE v.area_level = '区' AND v.stat_name IN ({','.join('?' * len(wn))})", wn):
            if tuple(r[:-3]) in need:
                allw.setdefault(tuple(r[:-3]), {})[r[-3]] = (r[-1], r[-2])
        for i in wards:
            got = allw.get(key(i), {})
            if len(got) != 23 or any(u != i["unit"] for _, u in got.values()):
                continue
            vals = {a: v for a, (v, _) in got.items()}
            if len(set(vals.values())) == 1:   # 23区の値が全部同じ（全部 0 など）なら順位を付けない
                continue
            put_computed(i, "rank_in_23ku", 1 + sum(1 for x in vals.values() if x > i["value"]),
                         f"23区それぞれの{stat_label(i)}（{stat_table_name(i['stat_name'], i['stat_table'])}、{i['time_text']}）"
                         "を大きい順に並べた順位（同じ値は同じ順位）")
            if "share_of_total_pct" in i.get("computed", {}):
                shares = {a: denom(i, a) for a in vals}
                if all(d and 0 <= vals[a] <= d[0] for a, d in shares.items()):
                    sh = [round(vals[a] / d[0] * 100, 2) for a, d in shares.items()]
                    d_cat = shares[i["area"]][2]
                    put_computed(i, "rank_in_23ku_by_share", 1 + sum(1 for x in sh if x > i["computed"]["share_of_total_pct"]),
                                 f"23区それぞれの {stat_label(i)} ÷ {stat_label(i, d_cat)} × 100（材料は share_of_total_pct と同じ表・時点）"
                                 "を大きい順に並べた順位（同じ値は同じ順位）")


# ---------------------------------------------------------------------------
# 施設・場所の一覧（表 facility。サイトの「中央区の基本情報」の地図と一覧と同じ）
# ---------------------------------------------------------------------------
NOTE_FACILITY = ("施設・場所の一覧は、区・東京都・国などの出典の一覧に載っているものです（出典は sources の URL）。"
                 "counts の件数は、この一覧の行を条件で絞り込んで数えた値で、運営者が数えた計算した値です（公式の施設数ではありません）。"
                 "施設の数の公式な値は get_ward_stats の統計（例：学校の数は学校基本統計）で確認してください。"
                 "同じ場所が種類・分野をまたいで複数行あることがあります（facility_key が同じ行は同じ場所。"
                 "distinct_places はそれを 1 つと数えた数。same_place は同じ場所のほかの行）。"
                 "地域（chiiki）は所在地の町丁から当てたものです。緯度・経度の出どころは coord_source です。")
FACILITY_KIND_NOTES = (
    ("江戸バス停留所", "江戸バスの停留所は緯度・経度を入れていません（一覧と系統だけ。理由は各行の note）。"),
    ("バスの系統", "バスの系統は、停留所を区の境界で選び、系統ごとにまとめた計算した一覧です。都営バスは東京都交通局の都営バス GTFS-JP（2026年12月15日版）、"
                 "ほかの事業者は国土数値情報 バス停留所データ（2022年）から計算しています（time_text・source_id で区別できます）。"
                 "ほかの事業者の一覧は2022年時点で、現在の系統と異なる場合があります。"),
    ("路線バス停留所", "路線バス停留所は、都営バスが都営バス GTFS-JP（2026年12月15日版。のりばをまとめた停留所の単位）、"
                    "ほかの事業者が国土数値情報 バス停留所データ（2022年。標柱の位置ごと）の行です。数え方が異なるため、件数を事業者の間で比べないでください。"),
    ("地価", "地価の地点（name は標準地・基準地の番号）の価格・変動率は get_ward_stats(field='地価', category=<detail.category>) で返します。"
            "detail.station_proximity が「近接」の地点は、出典で駅に近接する地点と区分されたもので、駅からの距離の値はありません。"),
    ("計画中の駅", "計画中の駅は位置が文字で示されていないため、緯度・経度と地域がありません（detail.in_ward が「不明」）。"),
    ("BRT", "東京BRTの新設の停留所は、区内かどうかを確認できていません（detail.in_ward が「不明」）。"),
)
CHIIKI_ARG = {"京橋": "京橋地域", "日本橋": "日本橋地域", "月島": "月島地域", "区外": "区外"}


def facility_where(field: str, kinds: list[str], chiiki: str, q: str) -> tuple[str, list]:
    where, args = ["1 = 1"], []
    if field:
        where.append("fc.field = ?")
        args.append(field)
    if kinds:
        where.append("(" + " OR ".join("fc.kind LIKE ? ESCAPE '\\'" for _ in kinds) + ")")
        args += [like(k) for k in kinds]
    if chiiki:
        where.append("fc.chiiki = ?")
        args.append(CHIIKI_ARG[chiiki])
    for t in terms(q):
        where.append("(fc.name || ' ' || COALESCE(fc.address, '') || ' ' || fc.facility_key || ' ' || COALESCE(fc.detail, '')) LIKE ? ESCAPE '\\'")
        args.append(like(t))
    return " AND ".join(where), args


@mcp.tool(annotations=READ_ONLY)
def get_ward_facilities(
    field: Annotated[str, Field(max_length=12, description="分野（施設・安全・防災・交通・地価・投票率。空ならすべて）")] = "",
    kind: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="種類（部分一致。例：小学校・交番・指定緊急避難場所・駐輪場・投票所・鉄道駅。空白で区切ると、どれかに当たるもの。今ある種類は引数なしの一覧）")] = "",
    chiiki: Annotated[Literal["", "京橋", "日本橋", "月島", "区外"], Field(description="地域（所在地の町丁から当てた地域。空ならすべて。所在地の無い種類〈鉄道駅・路線バス停留所・広域避難場所など〉は地域が入っていないため、地域では絞り込めない）")] = "",
    query: Annotated[str, Field(max_length=MAX_QUERY_CHARS, description="名前・所在地・項目（detail）の語で絞り込む（部分一致。空白で区切ると全部を含むもの。例：晴海、銀座、都03）")] = "",
    limit: Limit = 20,
    offset: Offset = 0,
) -> dict[str, Any]:
    """中央区の施設・場所の一覧（学校・図書館・交番・消防署・薬局・公園・区民館・避難場所・備蓄倉庫・駅・バス停・駐輪場・投票所・地価の地点 など）。
    サイトの「中央区の基本情報」の地図と一覧と同じ。名前・種類・所在地・地域・緯度経度・種類ごとの項目（detail）と出典を返す。
    引数なしで分野ごとの種類と件数の一覧。counts（件数）は一覧の行を数えた計算した値で、公式の施設数ではない（公式の数は get_ward_stats の統計）"""
    k_terms = terms(clean_text(kind, "kind"))
    q = clean_text(query)
    with _Query() as c:
        sc = stat_cols(c)
        if not sc["t_facility"]:
            raise ToolError("このデータの版には施設・場所の一覧が入っていません。")
        fld = resolve_field(c, sc, clean_text(field, "field")) if field.strip() else ""
        fo = "(SELECT f.sort_order FROM stat_field f WHERE f.field = fc.field)"
        if not (fld or k_terms or chiiki or q):
            kinds = rows(c, f"""SELECT fc.field, fc.kind, count(*) AS n_rows, count(fc.lat) AS n_with_coords,
                                       count(DISTINCT fc.facility_key) AS n_places
                                  FROM facility fc GROUP BY fc.field, fc.kind ORDER BY min({fo}), fc.kind""")
            return respond({"mode": "種類の一覧", "kinds": kinds,
                            "counts_note": ("n_rows・n_with_coords（緯度・経度のある行）・n_places（同じ場所を 1 つと数えた数）は、"
                                            "一覧の行を数えた計算した値です（公式の施設数ではありません）。"),
                            "hint": "field・kind（種類の部分一致）・chiiki・query（名前・所在地）で絞り込んで呼んでください。"},
                           [NOTE_FACILITY])
        if fld:
            have_f = {r[0] for r in c.execute("SELECT DISTINCT field FROM facility")}
            if fld not in have_f:
                raise ToolError(f"分野「{fld}」には施設・場所の一覧がありません。一覧がある分野：{'、'.join(sorted(have_f))}")
        for t in k_terms:
            w1, a1 = facility_where(fld, [t], "", "")
            if not c.execute(f"SELECT 1 FROM facility fc WHERE {w1} LIMIT 1", a1).fetchone():
                w0, a0 = facility_where(fld, [], "", "")
                ks = [r[0] for r in c.execute(f"SELECT DISTINCT fc.kind FROM facility fc WHERE {w0} ORDER BY 1", a0)]
                raise ToolError(f"種類「{t[:20]}」の施設・場所は一覧にありません。種類：{'、'.join(ks)}")
        w, args = facility_where(fld, k_terms, chiiki, q)
        cnt = rows(c, f"""SELECT count(*) AS total_rows, count(DISTINCT fc.facility_key) AS distinct_places
                            FROM facility fc WHERE {w}""", args)[0]
        # 地域で絞った時、地域の入っていない行（所在地の無い種類）は外れる。その件数を知らせる
        no_chiiki = {}
        if chiiki:
            w_nc, a_nc = facility_where(fld, k_terms, "", q)
            no_chiiki = {r[0]: r[1] for r in c.execute(
                f"SELECT fc.kind, count(*) FROM facility fc WHERE {w_nc} AND fc.chiiki IS NULL GROUP BY fc.kind ORDER BY fc.kind", a_nc)}
        nc_text = ("地域（chiiki）が入っていない行は地域では絞り込めません（この条件では "
                   + "、".join(f"{k} {v} 件" for k, v in no_chiiki.items())
                   + "。所在地が出典に無い種類）。chiiki を外し、query（駅名・停留所名・所在地の語）で探してください。") if no_chiiki else ""
        if cnt["total_rows"] == 0:
            raise ToolError("条件に合う施設・場所は一覧にありません。" + nc_text + "推測で補わず、確認できていない旨を回答してください。"
                            "種類は引数なしの一覧（kinds）で確かめてください。")
        by_kind = {r[0]: r[1] for r in c.execute(
            f"SELECT fc.kind, count(*) FROM facility fc WHERE {w} GROUP BY fc.kind ORDER BY min({fo}), fc.kind", args)}
        by_chiiki = {(r[0] or "地域なし"): r[1] for r in c.execute(
            f"SELECT fc.chiiki, count(*) FROM facility fc WHERE {w} GROUP BY fc.chiiki ORDER BY fc.chiiki", args)}
        items = rows(c, f"""
            SELECT fc.id AS facility_id, fc.field, fc.kind, fc.name, fc.address, fc.chiiki, fc.lat, fc.lon, fc.coord_source,
                   fc.as_of, fc.time_text, fc.detail, fc.note, fc.source_id, fc.facility_key
              FROM facility fc WHERE {w}
             ORDER BY {fo}, fc.kind, fc.id
             LIMIT ? OFFSET ?""", args + [limit, offset])
        keys = sorted({i["facility_key"] for i in items})
        others = rows(c, f"""SELECT id, facility_key, field, kind FROM facility
                              WHERE facility_key IN ({','.join('?' * len(keys))}) ORDER BY id""", keys) if keys else []
    for i in items:
        if i["detail"]:
            try:
                i["detail"] = json.loads(i["detail"])
            except ValueError:
                pass
        same = [f"{o['field']}：{o['kind']}" for o in others if o["facility_key"] == i["facility_key"] and o["id"] != i["facility_id"]]
        if same:
            i["same_place"] = same
        for k in ("address", "chiiki", "lat", "lon", "coord_source", "as_of", "time_text", "detail", "note"):
            if i[k] is None:
                i.pop(k)
    notes = [NOTE_FACILITY]
    kinds_seen = set(by_kind)
    for key_, text in FACILITY_KIND_NOTES:
        if any(key_ in k for k in kinds_seen):
            notes.append(text)
    counts = {"total_rows": cnt["total_rows"], "distinct_places": cnt["distinct_places"], "by_kind": by_kind, "by_chiiki": by_chiiki,
              "note": ("計算した値：この一覧の行を条件（field・kind・chiiki・query）で絞り込んで数えた件数（distinct_places は facility_key で"
                       "同じ場所を 1 つと数えた数）。出典の一覧に載っている分だけで、公式の施設数ではありません。")}
    return respond({"mode": "一覧", "filter": {"field": fld or None, "kind": k_terms or None, "chiiki": chiiki or None, "query": q or None},
                    "counts": counts, "items": items, "paging": paging(limit, offset, len(items), cnt["total_rows"])}, notes)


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
        # 請願の任期ごとの在職（12/15 検証の直し）：一般選挙で当選した任期が「在職していない（null）」にならない（紹介議員の全員）
        bad_served = []
        for (pid,) in c.execute("SELECT DISTINCT person_id FROM petition_introducer ORDER BY person_id").fetchall():
            served = petition_served(c, pid)
            wins = {r[0] for r in c.execute("SELECT election_id FROM candidacy WHERE person_id = ? AND result = '当選'", [pid])}
            bad_served += [f"{pid} {k}" for k, es in PETITION_TERM_ELECTIONS.items() if wins & set(es) and not served[k]]
    print(f"self-check: 版 {m.get('data_version')}、SQLite {sqlite3.sqlite_version}、全文検索「保育園」{n} 件、書き込み {'できる（NG）' if writable else 'できない（OK）'}"
          f"、請願の在職の判定 {'NG ' + ', '.join(bad_served) if bad_served else 'OK'}")
    sys.exit(1 if writable or n == 0 or bad_served else 0)


if __name__ == "__main__":
    import sys

    if sys.argv[1:] == ["--self-check"]:
        self_check()
    import uvicorn

    # uvicorn のアクセスログ（呼び出し元の IP を含む）は出さない。リクエストの記録は Cloud Run が別に持つ。
    # このアプリが書くのは log_tool_call の 1 行だけ
    uvicorn.run(app(), host=os.environ.get("HOST", "0.0.0.0"), port=int(os.environ.get("PORT", "8080")), log_level="info",
                proxy_headers=True, forwarded_allow_ips="*", timeout_keep_alive=30, access_log=False)
