"""DB → CSV に書き出す。05 §7

使い方
  python db/export.py --out data/v3                 pub・priv・site の表を全部書き出す（手元の正本。全部入り）
  python db/export.py --publish [--out data/public] OSS データ（公開のリポジトリに置くもの）を書き出して、確かめる
  python db/export.py --verify-public [--out data/public]
                                                    書き出した OSS データを確かめ直すだけ
  python db/export.py --check                       往復の確かめ: 一時フォルダに書き出して data/v3 と1バイトずつ比べる

OSS データの選び方（05 §3。12/9 運営者「配布できる範囲で配布する」）
  pub   の表とビュー           全部（下ごしらえの v_*_bounds は除く）
  site  の表                   site.v_dist_<表> が返す行だけ（許諾した人の分）。v_dist_ が無い表は出さない
                                どの site の表を「許諾した人の分だけ配る」かは pub.column_license が決める（食い違えば止める）
  priv                          出さない
  withheld.csv                  配らなかったものと、取れる場所（site.v_withheld）
  会議録の原文                  pub.speech_remark.text・pub.speech.range_start/range_end・pub.petition_introducer.quote は
                                空欄で書き出す（DIST_BLANK）。
                                サイト・MCP では著作権法40条1項により表示するが、配布データには含めない
  取り方の列                    pub.source.via・pub.media_collection.method は列ごと書き出さない（DIST_OMIT。公開用 SQLite と同じ）。
                                出典の注記の取り方の言い回しも除く（DIST_REWRITE）
  README.md                     データの説明（column_license から作る）
書き出した後で必ず確かめる（verify_public）。どれか1つでも NG なら終わりの番号 1

書き方の決まりは csvio.py（読み込みと同じ）
"""
from __future__ import annotations

import argparse
import csv
import filecmp
import re
import shutil
import sys
import tempfile
from pathlib import Path

import psycopg

sys.path.insert(0, str(Path(__file__).resolve().parent))
import csvio  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
DSN = "host=localhost port=54329 user=postgres dbname=chuo_kugikai options='-c timezone=Asia/Tokyo'"
PUBLIC_DIR = ROOT / "data" / "public"
PUBLIC_ENTRIES = {"pub", "pub_views", "site", "withheld.csv", "README.md"}   # OSS データに置いてよいもの
D_PERM = "許諾した人の分だけ配る"
# 配布データでは空欄にする列（会議録の原文。列は残して値だけ空ける）。column_license.csv の行もここに合わせて書き換える
DIST_BLANK: dict[tuple[str, str], tuple[str, ...]] = {
    ("pub", "speech_remark"): ("text",),
    ("pub", "speech"): ("range_start", "range_end"),
    ("pub", "petition_introducer"): ("quote",),
}
DIST_BLANK_LICENSE = {
    "distribution": "配らない（出典から取れる）",
    "license_note": "会議録の原文（各発言者の著作物）。サイト・MCP では著作権法40条1項により表示するが、配布データには含めない（空欄）",
    "basis": "著作権法40条1項（議会での公開の発言）",
    "pointer": "speech.minutes_url（会議録のその箇所）と speech_remark.remark_no（発言番号）",
}
DIST_BLANK_POINTER = {   # 表ごとの取れる場所（無ければ DIST_BLANK_LICENSE の pointer）
    ("pub", "petition_introducer"): "petition_introducer.speech_id → speech.minutes_url（会議録のその箇所）・source_id → source.url",
}
# 配布データに列ごと入れない列（データの取り方。公開用 SQLite の export_sqlite.PUBLIC_OMIT_COLUMNS と同じ）
DIST_OMIT: dict[tuple[str, str], tuple[str, ...]] = {
    ("pub", "source"): ("via",),
    ("pub", "media_collection"): ("method",),
}
DIST_OMIT_LICENSE = {
    "distribution": "配らない（取り方）",
    "license_note": "出典・投稿の一覧をどう取ったかの記録。配布データと公開用 SQLite には含めない（列ごと除く）",
    "basis": "データの取り方は公開の物に書かない",
    "pointer": "source.url（出典そのもの）",
}
# 配布データで書き換える文（取り方の言い回しを除く）：(スキーマ, 表, 列) → [(正規表現, 置き換え)]
DIST_REWRITE: dict[tuple[str, str, str], list[tuple[str, str]]] = {
    ("pub", "source", "note"): [(r"ログイン済みの専用のブラウザで、読むだけで、?", "")],
}
# 配布データのどの文にも出てはいけない、取り方の言葉（checks_sqlite.HOW_WORDS に「ログイン済み」「専用のブラウザ」を足したもの）
DIST_HOW_WORDS = (r"(?<![A-Za-z])API(?![A-Za-z])|api\.[a-z]|/api/|wp-json|rest_route|fxtwitter|alt=json|/cdx/"
                  r"|(?<![A-Za-z])RSS(?![A-Za-z])|フィード(?!バック)|sitemap|サイトマップ|lastmod|openSearch|totalResults|X-WP-"
                  r"|\.xml(?![A-Za-z])|応答の見出し|同じ応答|ログインなし|ログイン済み|専用のブラウザ|手元|ログイン|専用のブラウザ|読むだけ|Wayback|wayback|web\.archive\.org|保存記録の日|digest|DNS|WebFetch|保存物|保存した|保存して|保存済|保存は無|に保存|を保存|取り直|区間をつない|区間を重ね|区間を区切|区間ごとに取得|取得の時点|取得時の|取得の始まり|[朝昼夜]の取得|[0-9]の取得|[0-9] ?に取得|[0-9] 取得|取得 [0-9]|取得した範囲|取得して|全部取得|つきで取得|本文ごと|サイトの収集|収集の決まり|間隔をあけ|間隔を大きく|検索で取った|検索の記録|取らない|別に読む|取っていない|写しただけ|取れた範囲|取得範囲|.未取得|未取得.|未収集|件は取得済|（取得済み）|の収集で|見て取る|を待って取る|ページを取る|取り込み直|取り込んだ|未取り込み|題名は取った|一覧を取った|一覧（[^）]*）を取った|本文を取った|別の通信|読み込み先|og:description|取れていない|.取り切|索引に出|期間を区切|〜取得日|が取れず|開いていない|開かない|転送後の URL|取った時|検索に出た分|ページの HTML|を読み込んで")
LICENSE_NAME = "CC BY 4.0"
ATTRIBUTION = "中央区長・区議会議員選挙Wiki（NanaP Oda）"


def export_tables(conn, out: Path, schemas: list[str], blank: dict | None = None) -> list[Path]:
    """表を CSV に。blank（DIST_BLANK の形）に載った列は値を空欄にする（配布データ用）。
    blank を渡した時（配布データ）は、DIST_OMIT の列を除き、DIST_REWRITE の書き換えも当てる"""
    written = []
    for s in schemas:
        for t in csvio.base_tables(conn, s):
            cols = csvio.table_columns(conn, s, t)
            pk = csvio.primary_key(conn, s, t)
            order = ", ".join(f'{c} COLLATE "C"' for c in pk)
            rows = conn.execute(f"SELECT {', '.join(cols)} FROM {s}.{t} ORDER BY {order}").fetchall()
            dicts = [dict(zip(cols, r)) for r in rows]
            for c in (blank or {}).get((s, t), ()):
                for d in dicts:
                    d[c] = None
            if blank:
                for (s_, t_, c), subs in DIST_REWRITE.items():
                    if (s_, t_) != (s, t):
                        continue
                    for d in dicts:
                        if isinstance(d.get(c), str):
                            for rx, rep in subs:
                                d[c] = re.sub(rx, rep, d[c])
                omit = DIST_OMIT.get((s, t), ())
                if omit:
                    cols = [c for c in cols if c not in omit]
                    dicts = [{k: v for k, v in d.items() if k not in omit} for d in dicts]
            if blank and (s, t) == ("pub", "column_license"):
                dicts = blank_license_rows(dicts, blank)
            p = out / s / f"{t}.csv"
            csvio.write_table(p, cols, dicts, pk)
            written.append(p)
    return written


def blank_license_rows(dicts: list[dict], blank: dict) -> list[dict]:
    """column_license の行を、空欄にした列（blank）と除いた列（DIST_OMIT）に合わせて書き換える（無い行は足す）"""
    by_key = {(d["schema_name"], d["table_name"], d["column_name"]): d for d in dicts}
    todo = [(s, t, c, DIST_BLANK_LICENSE, DIST_BLANK_POINTER.get((s, t), DIST_BLANK_LICENSE["pointer"]))
            for (s, t), cols in blank.items() for c in cols]
    todo += [(s, t, c, DIST_OMIT_LICENSE, DIST_OMIT_LICENSE["pointer"]) for (s, t), cols in DIST_OMIT.items() for c in cols]
    for s, t, c, lic, pointer in todo:
        d = by_key.get((s, t, c))
        if d is None:
            d = {k: None for k in dicts[0]} | {"schema_name": s, "table_name": t, "column_name": c}
            dicts.append(d)
            by_key[(s, t, c)] = d
        d.update({k: v for k, v in lic.items() if k in d})
        d["pointer"] = pointer
        d["permission_kind"] = None
    return dicts


def public_views(conn, schema: str = "pub") -> list[str]:
    """公開するビュー。下ごしらえの v_*_bounds（境目に ±infinity を使う）は出さない。
    OSS データ（export_views）と公開用 SQLite（export_sqlite.py）が同じ規則を使う"""
    q = "SELECT table_name FROM information_schema.views WHERE table_schema = %s ORDER BY 1"
    return [v for (v,) in conn.execute(q, (schema,)).fetchall() if not v.endswith("_bounds")]


def withheld_values(conn) -> tuple[set[str], set[str]]:
    """配らない文字（site・priv の配らない列の値）。公開するものに混ざっていないか探すのに使う。
    返り値は（探す値, 会議録にもあるので探さない値）。OSS データ（verify_public）と公開用 SQLite（export_sqlite.py）が同じ規則を使う"""
    dist = site_dist_tables(conn)
    secrets = set()
    lic = conn.execute("SELECT schema_name, table_name, column_name FROM pub.column_license WHERE schema_name IN ('site','priv')").fetchall()
    for sc, t, c in lic:
        if sc == "site":
            pk = csvio.primary_key(conn, "site", t)
            q = (f"SELECT x.{c} FROM site.{t} x WHERE x.{c} IS NOT NULL AND ({', '.join('x.' + k for k in pk)}) NOT IN "
                 f"(SELECT {', '.join(pk)} FROM site.v_dist_{t})") if t in dist else f"SELECT {c} FROM site.{t} WHERE {c} IS NOT NULL"
        else:
            q = f"SELECT {c} FROM priv.{t} WHERE {c} IS NOT NULL"
        # 10 字未満は見ない（「地域経済の活性化」のような短い公約は、会議録など公開の文にも普通に出てくるため。12/9 収集 E の統合で）
        secrets |= {str(v) for (v,) in conn.execute(q).fetchall() if len(str(v)) >= 10}
    # 会議録の質疑の原文（pub.speech_remark.text、40条1項で配る）にも同じ文がある時は見ない（12/9 収集D の統合で。
    # 公約の短い項目「一時預かり保育のオンライン予約」などが、議員の質疑の中にそのまま出るため。会議録の文は公約の写しではない。12/18 B15：会派の態度表明の要旨〈区議会の記録・配る文〉にある値は、どちらでも探さない）
    minutes, stance = ("\x00".join(t for (t,) in conn.execute(q).fetchall()) for q in ("SELECT text FROM pub.speech_remark", "SELECT summary FROM pub.faction_stance WHERE summary IS NOT NULL"))
    in_minutes = {x for x in secrets if x in minutes and x not in stance}
    return {x for x in secrets if x not in stance} - in_minutes, in_minutes


def export_views(conn, out: Path, schema: str = "pub") -> list[Path]:
    """ビュー（導いた値）。配列は ; でつなぐ。行は全部の列の順"""
    written = []
    for v in public_views(conn, schema):
        cols = csvio.table_columns(conn, schema, v)
        rows = conn.execute(f"SELECT {', '.join(cols)} FROM {schema}.{v}").fetchall()
        dicts = [{c: (";".join(map(str, x)) if isinstance(x, list) else x) for c, x in zip(cols, r)} for r in rows]
        p = out / f"{schema}_views" / f"{v}.csv"
        csvio.write_table(p, cols, dicts, cols)
        written.append(p)
    return written


def site_dist_tables(conn) -> list[str]:
    """OSS データに行を出す site の表。column_license と v_dist_ ビューが食い違えば止める"""
    lic = {t for (t,) in conn.execute(
        "SELECT DISTINCT table_name FROM pub.column_license WHERE schema_name = 'site' AND distribution = %s", (D_PERM,)).fetchall()}
    views = {v[len("v_dist_"):] for (v,) in conn.execute(
        "SELECT table_name FROM information_schema.views WHERE table_schema = 'site' AND table_name LIKE 'v\\_dist\\_%'").fetchall()}
    tables = set(csvio.base_tables(conn, "site"))
    if lic != views or not lic <= tables:
        raise SystemExit(f"column_license（{sorted(lic)}）と site.v_dist_ ビュー（{sorted(views)}）が食い違う")
    return sorted(lic)


def export_public(conn, out: Path) -> list[Path]:
    """OSS データを書き出す。前に書いたもの（PUBLIC_ENTRIES）は消してから書く"""
    out.mkdir(parents=True, exist_ok=True)
    for name in PUBLIC_ENTRIES:
        p = out / name
        if p.is_dir():
            shutil.rmtree(p)
        elif p.exists():
            p.unlink()
    files = export_tables(conn, out, ["pub"], blank=DIST_BLANK) + export_views(conn, out, "pub")
    for t in site_dist_tables(conn):
        cols = csvio.table_columns(conn, "site", t)
        pk = csvio.primary_key(conn, "site", t)
        rows = conn.execute(f"SELECT {', '.join(cols)} FROM site.v_dist_{t}").fetchall()
        p = out / "site" / f"{t}.csv"
        csvio.write_table(p, cols, [dict(zip(cols, r)) for r in rows], pk)
        files.append(p)
    cols = csvio.table_columns(conn, "site", "v_withheld")
    rows = conn.execute(f"SELECT {', '.join(cols)} FROM site.v_withheld").fetchall()
    p = out / "withheld.csv"
    csvio.write_table(p, cols, [dict(zip(cols, r)) for r in rows], ["withheld_table", "row_key"])
    files.append(p)
    p = out / "README.md"
    p.write_text(public_readme(conn), encoding="utf-8", newline="")
    files.append(p)
    return files


def public_readme(conn) -> str:
    lic = conn.execute("""SELECT schema_name, table_name, column_name, distribution, COALESCE(permission_kind, ''),
                                 license_note, COALESCE(pointer, '')
                            FROM pub.column_license ORDER BY schema_name DESC, table_name, column_name""").fetchall()
    # 配布データで空欄にした列（DIST_BLANK）は、column_license.csv と同じ書き換えを README の表にも当てる
    keys = ("schema_name", "table_name", "column_name", "distribution", "permission_kind", "license_note", "pointer")
    rows = blank_license_rows([dict(zip(keys, r)) for r in lic], DIST_BLANK)
    rows.sort(key=lambda d: (d["table_name"], d["column_name"]))
    rows.sort(key=lambda d: d["schema_name"], reverse=True)
    lic = [tuple(d.get(k) or "" for k in keys) for d in rows]
    wh = conn.execute("SELECT withheld_table, kind, count(*) FROM site.v_withheld GROUP BY 1, 2 ORDER BY 1").fetchall()
    L = [
        "# 中央区長・区議会議員選挙Wiki のデータ（配布データ）",
        "",
        "このデータは、中央区長・区議会議員選挙Wiki（https://chuocity-election.web.app ）に使っているデータのうち、配布できるものだけを書き出したものです。",
        "サイトが主で、このデータは「配布できる範囲で配布する」ものです。",
        "",
        f"ライセンスは {LICENSE_NAME}（帰属表示「{ATTRIBUTION}」）です。ただし、下の「ライセンスの対象外」の部分には及びません。詳しくは `../LICENSE`。",
        "",
        "## 入っているもの",
        "",
        "| 場所 | 中身 |",
        "|---|---|",
        "| `pub/` | 事実とこちらの記録。表1つに CSV 1つ |",
        "| `pub_views/` | 表から計算したもの（賛否・今の所属・活動の数など） |",
        "| `site/` | サイトに出しているもののうち、本人（政党）が再配布を許諾した行だけ（許諾の依頼はしていないので、今は見出しだけ） |",
        "| `withheld.csv` | 配らなかったものと、取れる場所の一覧 |",
        "",
        "CSV は UTF-8（BOM つき）、改行は LF、空欄は「値が無い」。",
        "",
        "## 配れないものは、取れる場所を入れました",
        "",
        "配れないもの（公約の原文・会議録の原文・写真・X などの投稿の本文）は、このデータに入れていません。",
        "代わりに、取れる場所（出典の URL・文書の中の番号・ページ）を入れました。原文が要る人は、そこから取ってください。",
        "",
        "- 公約の原文：`pub/pledge_source.csv` の `source_id`（→ `pub/source.csv` の `url`）・`url`・`page`・`locator`",
        "- 政党の公約の原文：`pub/party_pledge.csv` の `source_id`・`url`・`page`・`locator`",
        "- 投稿の本文：`pub/activity_report.csv` の `source_id`（→ `pub/source.csv` の `url`。その投稿）",
        "- 会議録の原文：`pub/speech.csv` の `minutes_url`（会議録のその箇所）と `pub/speech_remark.csv` の `remark_no`（発言番号）",
        "- 写真：サイトのその人のページ",
        "- 一覧：`withheld.csv`（1行に1つ。`url`・`locator`・`page` つき）",
        "",
        "今回、配らなかったもの：",
        "",
        "| 表 | 種類 | 件数 |",
        "|---|---|---|",
    ]
    L += [f"| `{t}` | {k} | {n} |" for t, k, n in wh] or ["| （なし） | | 0 |"]
    L += [
        "",
        "個人の情報（照会の相手の私的な連絡先・訂正を頼んだ人の名前と連絡先）は、サイトにもこのデータにも出しません。",
        "",
        "出典や投稿の一覧をどう取ったかの記録（`pub/source.csv` の `via`・`pub/media_collection.csv` の `method`）は、列ごと入れていません（サイトの公開用のデータと同じ）。",
        "",
        "## 質疑（会議録）",
        "",
        "`pub/speech.csv` は質疑（質問と答弁のセット）の一覧、`pub/speech_remark.csv` はその中の発言の一覧です。",
        "1行は1つの発言です。`speech_id`（会議の中の1つの質疑）と `seq`（その中の順）でつながります。",
        "発言の原文（`speech_remark.text`）と、質疑の最初・最後の発言の原文（`speech.range_start`・`range_end`）は、配布データでは空欄です。",
        "請願の紹介議員の、会議録からの引用（`pub/petition_introducer.csv` の `quote`）も空欄です（会議録のその箇所は `speech_id` → `pub/speech.csv` の `minutes_url`）。",
        "原文は、`pub/speech.csv` の `minutes_url`（中央区議会ホームページの会議録のその箇所）で確認してください。",
        "",
        "## 列ごとの配り方とライセンス",
        "",
        f"データのライセンスは {LICENSE_NAME} です。下の列は、データのライセンスの対象外です（区議会・区・都・国の公表物の記載をそのまま用いた部分、本人の文の引用など）。",
        "`pub` の列でここに無いものは、データのライセンスがかかります。同じ表は `pub/column_license.csv` にもあります。",
        "",
        "| 列 | 配り方 | 要る許諾 | 注記 | 取れる場所 |",
        "|---|---|---|---|---|",
    ]
    L += [f"| `{s_}.{t}.{c}` | {d} | {pk} | {n} | {ptr} |" for s_, t, c, d, pk, n, ptr in lic]
    L += [
        "",
        "## 訂正・削除の申し出",
        "",
        "載せ方の誤り・テーマのタグの付け間違い・削除の申し出は、サイトの「このサイトについて」にある窓口へ。出典つきの Issue も受け付けます。",
        "",
    ]
    return "\n".join(L)


def verify_public(conn, out: Path) -> bool:
    """書き出した OSS データを確かめる。結果を数えて出す"""
    results = []

    def ok(name, cond, detail=""):
        results.append((name, bool(cond), detail))

    # 1. 置いてよいものだけ（priv が無い）
    entries = {p.name for p in out.iterdir()} if out.exists() else set()
    ok("置いてよいものだけ（priv が無い）", entries == PUBLIC_ENTRIES, f"{sorted(entries ^ PUBLIC_ENTRIES)}")
    ok("priv の表の CSV が無い", not any(p.stem in set(csvio.base_tables(conn, "priv")) for p in out.rglob("*.csv")))

    # 2. site の行は v_dist_ が返す行だけ（許諾した人の分だけ）
    dist = site_dist_tables(conn)
    site_files = sorted(p.stem for p in (out / "site").glob("*.csv"))
    ok("site のファイルは配ってよい表だけ", site_files == dist, f"{site_files}")
    n_site_rows = 0
    for t in dist:
        pk = csvio.primary_key(conn, "site", t)
        header, rows = csvio.read_table(out / "site" / f"{t}.csv")
        keys = {tuple(r[header.index(k)] for k in pk) for r in rows}
        allowed = {tuple(map(str, r)) for r in conn.execute(f"SELECT {', '.join(pk)} FROM site.v_dist_{t}").fetchall()}
        ok(f"site/{t}.csv は許諾した人の行だけ（{len(rows)} 行）", keys <= allowed and len(keys) == len(rows))
        n_site_rows += len(rows)

    # 3. 配らない文字が混ざっていない（全部のファイルの中身を探す）
    secrets, in_minutes = withheld_values(conn)
    secrets = secrets | in_minutes          # 会議録の原文も配らないので、会議録にもある値も探す
    # 挨拶だけの投稿の本文など、誰の文にも出る決まり文句は、公開の文（本人のブログの題など）に同じ並びがあっても漏れではないので探さない（12/16）
    secrets -= {"ありがとうございました。"}
    blob = {p: p.read_text(encoding="utf-8-sig") for p in out.rglob("*") if p.is_file()}
    hits = [(p.relative_to(out).as_posix(), x[:30]) for p, txt in blob.items() for x in secrets if x in txt]
    ok(f"配らない文字（{len(secrets)} 件）がどのファイルにも無い", not hits, f"{hits[:5]}")
    # 会議録の原文の列は空欄
    filled = []
    for (s_, t), cols in DIST_BLANK.items():
        h, rs = csvio.read_table(out / s_ / f"{t}.csv")
        filled += [f"{t}.{c}" for c in cols if any(r[h.index(c)] for r in rs)]
    ok("会議録の原文の列（DIST_BLANK）が空欄", not filled, f"{filled}")
    # 取り方の列（DIST_OMIT）が無い・取り方の言葉（DIST_HOW_WORDS）がどの値にも無い
    present = [f"{t}.{c}" for (s_, t), cols in DIST_OMIT.items() for c in cols
               if c in csvio.read_table(out / s_ / f"{t}.csv")[0]]
    ok("取り方の列（DIST_OMIT）が無い", not present, f"{present}")
    how_rx = re.compile(DIST_HOW_WORDS)
    how = []
    for p in sorted(out.rglob("*.csv")):
        h, rs = csvio.read_table(p)
        how += [f"{p.relative_to(out).as_posix()}:{c}「{m.group(0)}」" for r in rs for c, v in zip(h, r)
                if v and not c.endswith("url") and (m := how_rx.search(v))]
    ok("取り方の言葉（DIST_HOW_WORDS）がどの値にも無い", not how, f"{len(how)} 件 {how[:5]}")
    paths = [p.relative_to(out).as_posix() for p, txt in blob.items() if re.search(r"[A-Za-z]:[\\/]Users|research[\\/]_raw", txt)]
    ok("手元のファイルの場所が無い", not paths, f"{paths}")

    # 4. 配らなかった文章には、取れる場所がある（url と、locator か page。投稿は url だけで足りる）
    header, rows = csvio.read_table(out / "withheld.csv")
    W = [dict(zip(header, r)) for r in rows]
    n_db = conn.execute("SELECT count(*) FROM site.v_withheld").fetchone()[0]
    ok(f"withheld.csv の行数が DB と同じ（{len(W)} 行）", len(W) == n_db)
    sh, srows = csvio.read_table(out / "pub" / "source.csv")
    src_url = {r[sh.index("id")]: r[sh.index("url")] for r in srows}
    no_ptr = [w["row_key"] for w in W if w["kind"] == "文章" and (
        not w["url"] or (w["source_id"] and not src_url.get(w["source_id"]))
        or (w["pointer_table"] in ("pledge_source", "party_pledge") and not (w["locator"] or w["page"])))]
    ok("配らなかった文章に、取れる場所（url・番号かページ）がある", not no_ptr, f"{no_ptr[:5]}")
    ph, prows = csvio.read_table(out / "pub" / "pledge_source.csv")
    ps_keys = {(r[ph.index("pledge_item_id")], r[ph.index("source_id")]) for r in prows}
    missing = [w["row_key"] for w in W if w["withheld_table"] == "site.pledge_text" and tuple(w["row_key"].split("|")) not in ps_keys]
    ok("配らなかった公約の原文は、どれも pub/pledge_source.csv に場所がある", not missing, f"{missing[:5]}")
    # site の表の、配らない列には取れる場所の書き方（column_license.pointer）がある
    no_lic_ptr = conn.execute("""SELECT count(*) FROM pub.column_license
                                  WHERE distribution <> '配る（データのライセンスの対象外）'
                                    AND distribution <> '配らない（個人の情報）' AND pointer IS NULL""").fetchone()[0]
    ok("配らない列には、取れる場所の書き方がある（column_license.pointer）", no_lic_ptr == 0)

    # 5. 写真は許諾した人だけ（site/person_photo.csv の人は全員「写真のOSS再配布」が許諾あり）
    hh, hrows = csvio.read_table(out / "site" / "person_photo.csv")
    ph_people = {r[hh.index("person_id")] for r in hrows}
    perm = {p for (p,) in conn.execute("SELECT person_id FROM pub.permission WHERE kind = '写真のOSS再配布' AND status = '許諾あり'").fetchall()}
    ok(f"写真は再配布の許諾がある人だけ（{len(ph_people)} 人）", ph_people <= perm)

    # 6. 公約の原文は、再配布の許諾がある人だけ（site/pledge_text.csv）
    th, trows = csvio.read_table(out / "site" / "pledge_text.csv")
    owners = {r[0] for r in conn.execute(
        "SELECT c.person_id FROM pub.pledge_item pi JOIN pub.candidacy c ON c.id = pi.candidacy_id WHERE pi.id = ANY(%s)",
        ([r[th.index("pledge_item_id")] for r in trows],)).fetchall()}
    perm = {p for (p,) in conn.execute("SELECT person_id FROM pub.permission WHERE kind = '公約の原文のOSS再配布' AND status = '許諾あり' AND person_id IS NOT NULL").fetchall()}
    ok(f"公約の原文は再配布の許諾がある人だけ（{len(owners)} 人・{len(trows)} 行）", owners <= perm)

    # 7. 質疑の原文は会議・質疑の単位（人ごとにまとめたビューを配らない）
    rh, _ = csvio.read_table(out / "pub" / "speech_remark.csv")
    ok("質疑の発言は speech_id（会議・質疑）でつながる", "speech_id" in rh)
    bad_views = [p.stem for p in (out / "pub_views").glob("*.csv")
                 if "text" in csvio.read_table(p)[0] and "person_id" in csvio.read_table(p)[0]]
    ok("人ごとに原文を並べたビューを配っていない", not bad_views, f"{bad_views}")

    print(f"== OSS データの確かめ（{out}）")
    for name, good, detail in results:
        print(f"  {'OK' if good else 'NG'}  {name}" + ("" if good or not detail else f"  {detail}"))
    n_files = sum(1 for p in out.rglob("*") if p.is_file())
    print(f"  ファイル {n_files}、site の行 {n_site_rows}、配らなかったもの {len(W)}（取れる場所つき）")
    n_ng = sum(1 for _, g, _ in results if not g)
    print(f"  NG の数: {n_ng} / {len(results)}")
    return n_ng == 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=None, help="書き出す場所（正本は data/v3、OSS データは data/public）")
    ap.add_argument("--publish", action="store_true", help="OSS データを書き出して確かめる")
    ap.add_argument("--verify-public", action="store_true", help="書き出した OSS データを確かめるだけ")
    ap.add_argument("--check", action="store_true", help="data/v3 と1バイトずつ比べる")
    ap.add_argument("--dsn", default=DSN)
    a = ap.parse_args()
    with psycopg.connect(a.dsn) as conn:
        if a.check:
            master = Path(a.out) if a.out else ROOT / "data" / "v3"
            with tempfile.TemporaryDirectory() as tmp:
                files = export_tables(conn, Path(tmp), ["pub", "priv", "site"])
                bad = []
                for f in files:
                    rel = f.relative_to(tmp)
                    orig = master / rel
                    if not orig.exists() or not filecmp.cmp(f, orig, shallow=False):
                        bad.append(str(rel))
                print(f"比べた表: {len(files)}、違った表: {len(bad)}")
                for b in bad:
                    print("  違う:", b)
                sys.exit(1 if bad else 0)
        if a.publish or a.verify_public:
            out = Path(a.out) if a.out else PUBLIC_DIR
            if out.resolve() == (ROOT / "data" / "v3").resolve():
                raise SystemExit("OSS データを正本（data/v3）に書かない")
            if a.publish:
                files = export_public(conn, out)
                print(f"書き出した: {len(files)} ファイル → {out}")
            sys.exit(0 if verify_public(conn, out) else 1)
        out = Path(a.out) if a.out else ROOT / "data" / "v3"
        files = export_tables(conn, out, ["pub", "priv", "site"])
        print(f"書き出した: {len(files)} ファイル → {out}")


if __name__ == "__main__":
    main()
