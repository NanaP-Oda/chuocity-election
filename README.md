# 中央区長・区議会議員選挙Wiki

[中央区長・区議会議員選挙Wiki](https://chuocity-election.web.app) のコードと公開データです。

- サイト：https://chuocity-election.web.app
- MCP（AI からの接続。読み取り専用・認証なし）：https://chuocity-election.web.app/mcp

## ご利用にあたって

本サイトは、2027年4月執行予定の中央区長選挙・中央区議会議員選挙に向けて、中央区在住の運営者が投票先を判断するため AI で収集した公開情報を掲載するものです。

- 情報は収集中であり、順次更新します。立候補予定者の情報も、判明次第掲載します。
- AI による収集のため、個々の内容は検証していません。誤りは判明次第、またはご指摘を受け次第、訂正します。
- 掲載にあたり、議員本人の許諾・確認は得ていません。
- 本サイトは個人が運営する非公式のサイトであり、中央区・中央区議会および議員本人とは関係がありません。
- 本サイトは、特定の候補者・政党の支援を目的とするものではありません。ただし、運営者は X・note 等で特定の候補者を支援することがあります。
- 運営者は、チームみらいのレギュラー党員です。

詳しくはサイトの「[このサイトについて](https://chuocity-election.web.app/about.html)」をご覧ください。

## 構成

| 場所 | 中身 |
|---|---|
| `data/public/` | 公開データ（CSV）。配布できる行・列だけを書き出したもの。説明は `data/public/README.md` |
| `db/` | データベース（PostgreSQL 17）のスキーマ、書き出し（CSV・公開用 SQLite）、確かめのクエリ |
| `ui/site_v1/` | サイト（静的）。DB → JSON → 全ページの HTML |
| `mcp/` | MCP サーバー（Python。公開用 SQLite を読むだけ） |
| `deploy/` | Google Cloud（Firebase Hosting・Cloud Run）への置き方 |
| `design/` | 設計書（概念設計・論理設計・物理設計・本番の構成・公約の分野とテーマのタグ） |

データの流れ：

```
作業用 DB（PostgreSQL。非公開の正本から読み込む）
  ├─ db/export.py --publish   → data/public/（このリポジトリの公開データ）
  ├─ db/export_sqlite.py      → 公開用 SQLite → MCP のイメージ（Cloud Run）
  └─ ui/site_v1/tools/build.py → 静的サイト（Firebase Hosting）
```

作業用の DB の正本には公開しない列（投稿の本文・手元のファイルの場所など）が入るため、このリポジトリには入れていません。

## データの更新

運営者が作業用の DB を更新し、確かめ（`db/checks.sql`・`db/checks_sqlite.py`）を通した後で、`db/export.py --publish` で `data/public/` を書き出し直して、このリポジトリに反映します。サイト・MCP の更新とは時期がずれることがあります。各行の出典は `source_id`（→ `data/public/pub/source.csv`）にあります。

## 訂正の申し出

当面、X のダイレクトメッセージ（[@NanapOda1989](https://x.com/NanapOda1989)）でお受けします。
出典（公開されている URL など）を添えた Issue も受け付けます。

## ライセンス

- コード：MIT（`LICENSE`）
- データ（`data/` 以下）：CC BY 4.0。帰属表示は「中央区長・区議会議員選挙Wiki（NanaP Oda）」（`data/LICENSE`）
- 区議会・区・都・国の公表物の記載をそのまま用いた部分と、本人・第三者の文の引用には、データのライセンスは及びません。会議録の原文・公約の原文・写真・X の投稿本文は、公開データに含めていません（取得先だけを記載しています）。詳しくは `data/LICENSE`
