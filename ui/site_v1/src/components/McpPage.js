import { esc, href, join } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";

/**
 * AI エージェントから MCP でつなぐ方法（mcp.html）。接続先は site.config.json の base_url ＋ /mcp。
 * 道具の名前・上限の数は mcp/README.md・mcp/server.py に合わせる（変わったらここも直す）。
 */
const TOOLS = [
  ["search_members", "議員を名前・よみ・会派で検索します。"],
  ["get_member", "議員1人の情報（任期・選挙・会派・経歴・委員会・未確認事項など）を返します。"],
  ["get_member_speeches", "議員1人の一般質問・委員会での質疑の件数（任期ごと）と一覧を返します。"],
  ["search_bills", "議案・請願などを件名で検索します。"],
  ["get_bill_votes", "議案1件の議決結果と、会派ごと・議員ごとの賛否を返します。"],
  ["get_member_votes", "議員1人の議案への賛否の一覧と件数を返します。"],
  ["search_speeches", "会議録の発言を語句で検索します。"],
  ["get_speech", "質問と答弁の原文を返します。"],
  ["get_pledges", "選挙公約の項目の原文と出典、分野・テーマの分類を返します。"],
  ["get_ward_stats", "中央区の統計（人口など）の値を、出典と時点を付けて返します。引数なしで呼ぶと分野と統計の一覧を返します。"],
];

const EXAMPLES = [
  "高橋元気議員の一般質問の一覧を教えてください",
  "令和5年度補正予算に反対した会派はどこですか",
  "保育園の待機児童について質問した議員は誰ですか",
  "子育ての公約を挙げた議員と、関係する質疑を出典つきで一覧にしてください",
  "中央区の0〜14歳の人口の割合の推移を教えてください",
];

export function McpPage({ site }) {
  const url = `${site.config.base_url.replace(/\/$/, "")}/mcp`;
  const tools = DataTable({
    mode: "plain",
    columns: [{ label: "名前", cls: "nw" }, { label: "内容" }],
    rows: TOOLS.map(([n, d]) => [`<code>${esc(n)}</code>`, esc(d)]),
  });
  return `<main class="wrap mcp">
${Breadcrumb("AI からの接続（MCP）")}
<article class="section">
  <div class="section__h"><h1>AI からの接続（MCP）</h1></div>
  <p>本サイトのデータは、AI エージェントから MCP（Model Context Protocol）で検索・参照できます。</p>

  <h2>接続先</h2>
  <div class="copyline"><code id="mcp-url">${esc(url)}</code><button type="button" class="copyline__btn" data-copy="mcp-url">コピー</button></div>
  <p class="small">認証は不要です。読み取り専用です。</p>

  <h2>接続方法</h2>
  <p>お使いの AI エージェントの MCP（カスタムコネクタ）の設定に、上の URL を登録してください。</p>
  <ul>
    <li>Claude：設定 → コネクタ → カスタムコネクタを追加 → URL を入力</li>
    <li>Claude Code：<code>claude mcp add --transport http chuocity ${esc(url)}</code></li>
    <li>その他のエージェント：Streamable HTTP の MCP サーバーとして、上の URL を登録してください。</li>
  </ul>

  <h2>提供する機能</h2>
  ${tools}

  <h2>質問の例</h2>
  <ul>${join(EXAMPLES, (e) => `<li>${esc(e)}</li>`)}</ul>

  <h2>注意</h2>
  <ul>
    <li>回答には出典の URL が付きます。公約と質問・答弁の原文は各著作者の著作物であり、本サイトのデータのライセンスの対象外です。</li>
    <li>1回に返す件数は最大50件（既定20件、質問と答弁の原文は最大30発言）です。検索語は50文字・5語まで、1回の問い合わせは3秒で打ち切ります。</li>
    <li>ご利用にあたっては、<a href="${href("about.html")}">このサイトについて</a>をご覧ください。</li>
  </ul>
</article>
</main>`;
}
