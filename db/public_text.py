"""公開の文に出してはいけない「内部の言葉」の目印（1か所にまとめる）。

公開用 SQLite・配布データ・サイトには pub の表の全部の列が出る（note も）。そこに、運営の中の呼び名・収集の記号・
手元のファイルの場所・設計書の節・内部の決定の書き方が混ざらないようにする。

使うところ
  db/checks_sqlite.py        書き出した SQLite の全部の文の列（会議録の原文などの SKIP_COLUMNS を除く）と _meta_comment を見る
                             （くだけた言い方 STYLE_MARKERS、数え方の本文・判定の理由のメモ口調 MEMO_MARKERS も）
  python db/public_text.py PATH ...       ファイル（サイトのビルドの出力 dist など）を見る。見つかれば終わりの番号 1
                                          （HTML の <meta name="robots"> は除いて見る）

目印を足す時は MARKERS に足す（名前, 正規表現）。運営者の名前「NanaP Oda」は目印にしない（公開の名義）。
表の ID（OI0034・S000026 など、pub の表にある行の ID）は公開のデータの中の参照なので目印にしない。

運営の中の呼び名など、このリポジトリに書きたくない目印は、手元のファイルに置く：
  環境変数 PUBLIC_TEXT_MARKERS_FILE に、1 行に「名前<TAB>正規表現」のファイル（UTF-8。# で始まる行は読まない）を指定すると、
  MARKERS の後ろに足して使う。ファイルは git に入れない。
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

KANA_KANJI = r"぀-ヿ㐀-鿿"
_B = r"(?:^|(?<=[\s（(「『、。・，,:：/]))"     # 前が文の切れ目

MARKERS: list[tuple[str, str]] = [
    ("収集の記号", r"収集\s?[A-Z][0-9]?(?![A-Za-z])"),
    ("収集の記号（A の・B が・C #12 など）", _B + rf"[A-HM][0-9]? ?(?:の|が|で|は|と|：)(?=[\s{KANA_KANJI}0-9])|[A-HMG][0-9]? #[0-9]+[a-z]?\b"),
    ("手元のファイルの場所", r"[A-Za-z]:\\|[A-Za-z]:/Users|staging|research/|(?<![\w./-])data/|(?<![\w./-])design/|(?<![\w./-])db/"),
    # 収集の材料の置き場所 parts/…（parts/chuyakan/chocho_area.csv など。12/15 KH3 の検証で漏れが見つかった）と収集の道具の名前 kh3lib も見る。
    # サイトのデータの参照（remarks/P0001/SP000169.json など）は公開の物なので、階層の深いパス全体は目印にしない
    ("手元のファイル名", r"(?<![\w./%-])[\w\-]+\.(?:md|py|tsv|csv|json|sh)\b|(?<![\w./:-])[\w\-]+/[\w\-]+\.(?:md|py|tsv|csv|json|sh)\b"
                       r"|RULES\.md|fixes\.md|X_DAILY|(?<![\w./:-])parts/|kh3lib"),
    ("設計書の節", r"(?<![0-9])0[0-9] ?§|§ ?[0-9]"),
    ("内部の決定の書き方", r"[0-9]{1,2}/[0-9]{1,2}(?: [0-9]{1,2}:[0-9]{2})? ?の決め|の決め(?![手方たてらるれごつ事])"),
    ("仮 ID", r"\b[A-Z]{1,3}-[A-Z][0-9]?-[0-9]{3,6}\b"),
    # 内部の版の名前（v0.1-draft・v0.2・文の中の RV0002 など）。版は「暫定版の数え方」と書く。
    # 基準の版の ID が値そのもの（rubric_version_id の RV0002・JSON の "RV0002"）なのは参照なので当てない：かっこの中・後ろに助詞の時だけ見る
    ("内部の版の名前", r"v0\.[0-9]|v0-draft|(?<=[（(])R[VB][0-9]{4}|R[VB][0-9]{4}(?=[）)]| ?[でのはをと（(])"),
]


def _local_markers() -> list[tuple[str, str]]:
    """手元のファイルの目印（PUBLIC_TEXT_MARKERS_FILE）。無ければ空"""
    path = os.environ.get("PUBLIC_TEXT_MARKERS_FILE")
    if not path:
        return []
    out = []
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        name, _, rx = line.partition("\t")
        out.append((name.strip(), rx.strip()))
    return out


MARKERS += _local_markers()
# site・priv の区画と表の名前（site.pledge_text など）は目印にしない。データの説明（column_license・列の説明）で公開している
_RX = re.compile("|".join(f"(?P<m{i}>{p})" for i, (_, p) in enumerate(MARKERS)), re.M)

# 目印を見ない列（第三者の原文。会議録の発言・議案の件名と要旨・公約の原文など。内部の言葉が入る列ではない）
SKIP_COLUMNS: dict[str, tuple[str, ...]] = {
    "speech_remark": ("text",),
    "speech_remark_fts": ("text",),
    "speech": ("range_start", "range_end"),
    "petition_introducer": ("quote",),  # 会議録の発言の引用（12/15 請願の紹介議員）
}


# --- くだけた言い方（2026-12-11）---
# 内部の言葉の目印（MARKERS）とは別に持つ。こちらが書いた説明の列（STYLE_COLUMNS の名前の列）だけを見る。
# 会議録の発言・投稿の引用（quote）・題名（title）・要約（summary。本人や区民の言葉の言い換えを含む）など、引用の入る列は見ない。
# サイトのビルドの出力（scan_files）には当てない（画面の固定の文と引用が混ざるため）
STYLE_MARKERS: list[tuple[str, str]] = [
    ("くだけた言い方（分からない・分かっていない）", r"分からな|分かっていな|わからな|わかっていな"),
]
STYLE_COLUMNS = ("note", "reason", "question", "how_to_resolve", "description", "basis", "verified_how", "scope_note",
                 "evidence", "definition", "body", "license_note", "reason_summary",
                 "start_text", "end_text", "on_text", "stated_text", "birth_text", "decided_text", "published_text", "last_post_text")
_STYLE_RX = re.compile("|".join(f"(?P<m{i}>{p})" for i, (_, p) in enumerate(STYLE_MARKERS)), re.M)


# --- メモ口調（2026-12-11。集計方法の説明はフォーマルな書き方で明示する）---
# 数え方の本文（rubric_version.body）と活動の判定の理由（activity_judgment.reason）だけを見る。
# 作業メモの書き方（列名・内部の値の書き方・版の記号・手引きの番号・「迷い:」・「入れない。」など）が残っていないこと
MEMO_MARKERS: list[tuple[str, str]] = [
    ("列名・内部の値の書き方", r"(?:status|verdict|kind|report_type) ?=|self_framing|event_key|date_precision|date_wording"),
    ("版の記号", r"v0(?:\.[0-9])?-draft|(?<![A-Za-z])R[VB][0-9]{4}(?![0-9])"),
    ("手引きの番号・手引き", r"数え方 ?[0-9０-９]|手引き"),
    ("判定のメモの書き方", r"迷い ?[:：]|読み替えた|参考の別集計|決まりが(?:無い|ない)|決められない|未確定|試作|サンプル"),
    ("件数に入れる・入れない（メモ口調）", r"(?:入れない|入れる|入れず|入れた)(?=[。）)、]|$)|件数に入れ"),
]
MEMO_COLUMNS: dict[str, tuple[str, ...]] = {
    "rubric_version": ("body",),
    "activity_judgment": ("reason",),
}
_MEMO_RX = re.compile("|".join(f"(?P<m{i}>{p})" for i, (_, p) in enumerate(MEMO_MARKERS)), re.M)


def find_memo(text: str) -> list[tuple[str, str]]:
    """(目印の名前, 見つかった文字)。メモ口調。MEMO_COLUMNS の列の文にだけ使う"""
    out = []
    for m in _MEMO_RX.finditer(text or ""):
        name = MEMO_MARKERS[int(m.lastgroup[1:])][0]
        if (name, m.group(0)) not in out:
            out.append((name, m.group(0)))
    return out


def is_style_column(column: str) -> bool:
    return column in STYLE_COLUMNS


def find_style(text: str) -> list[tuple[str, str]]:
    """(目印の名前, 見つかった文字)。くだけた言い方。STYLE_COLUMNS の列の文にだけ使う"""
    out = []
    for m in _STYLE_RX.finditer(text or ""):
        name = STYLE_MARKERS[int(m.lastgroup[1:])][0]
        if (name, m.group(0)) not in out:
            out.append((name, m.group(0)))
    return out


def find(text: str) -> list[str]:
    """見つかった目印（重ねない・出た順）。無ければ空"""
    out = []
    for m in _RX.finditer(text or ""):
        s = m.group(0)
        if s not in out:
            out.append(s)
    return out


def find_named(text: str) -> list[tuple[str, str]]:
    """(目印の名前, 見つかった文字)"""
    out = []
    for m in _RX.finditer(text or ""):
        name = MARKERS[int(m.lastgroup[1:])][0]
        if (name, m.group(0)) not in out:
            out.append((name, m.group(0)))
    return out


_META_ROBOTS = re.compile(r"""<meta\b[^>]*\bname=["']?robots["']?[^>]*>""", re.I)


def scan_files(paths: list[Path], exts=(".html", ".json", ".js", ".css", ".txt", ".xml", ".md", ".csv")) -> list[tuple[Path, str, str]]:
    hits = []
    for root in paths:
        files = [root] if root.is_file() else sorted(p for p in root.rglob("*") if p.is_file() and p.suffix in exts)
        for f in files:
            text = f.read_text(encoding="utf-8", errors="replace")
            text = _META_ROBOTS.sub("", text)        # HTML の <meta name="robots"> は検索エンジンへの指示。目印にしない
            for m in _RX.finditer(text):
                hits.append((f, MARKERS[int(m.lastgroup[1:])][0], text[max(0, m.start() - 30):m.end() + 30].replace("\n", " ")))
    return hits


def main():
    if len(sys.argv) < 2:
        raise SystemExit("使い方: python db/public_text.py PATH ...（フォルダなら中のファイルを全部見る）")
    hits = scan_files([Path(a) for a in sys.argv[1:]])
    for f, name, ctx in hits[:200]:
        print(f"  {f}  [{name}]  …{ctx}…")
    print(f"内部の言葉の目印: {len(hits)} 件")
    sys.exit(1 if hits else 0)


if __name__ == "__main__":
    main()
