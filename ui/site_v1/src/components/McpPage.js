import { esc, href, join } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";

/**
 * AI 作業から MCP でつなぐ方法（mcp.html）。接続先は site.config.json の base_url ＋ /mcp。
 * 道具の名前・上限の数は mcp/README.md・mcp/server.py に合わせる（変わったらここも直す）。
 */
const TOOLS = [
  ["search_members", "議員を名前・よみ・会派で検索します。"],
  ["get_member", "議員1人の情報（任期・選挙・会派と党籍の根拠・経歴・委員会・処分・発信媒体・未確認事項など）を返します。"],
  ["get_member_speeches", "議員1人の一般質問・委員会での質疑の件数（任期ごと）と一覧を返します。"],
  ["get_member_activities", "議員1人の議会の外の活動（議員本人の発信から暫定の数え方で判定した件数と一覧、判定と理由）を返します。"],
  ["search_bills", "議案・請願などを件名で検索します。区長が出した議案だけに絞り込めます。"],
  ["get_bill_votes", "議案1件の議決結果と、会派ごと・議員ごとの賛否（会派の反対の理由の記録つき）を返します。"],
  ["get_member_votes", "議員1人の議案への賛否の一覧と件数を返します。"],
  ["search_speeches", "会議録の発言を語句で検索します。区長本人の答弁だけに絞り込めます（その時は語句なしで一覧）。"],
  ["get_speech", "質問と答弁の原文を返します。"],
  ["get_pledges", "選挙公約の項目の原文と出典、分野・テーマの分類、関連する公開情報を返します。"],
  ["get_member_petitions", "議員が紹介議員として会議録で言及された請願（件数は任期ごと）を返します。議員を指定しない場合は請願の一覧と紹介議員を返します。"],
  ["get_candidates", "2027年の中央区長選挙・中央区議会議員選挙の立候補予定者のうち、政党が公式に発表した公認・推薦・支持と、政党ごとの発表の状況を返します。"],
  ["get_mayor", "今の中央区長の任期の記録（任期・約束とその後の記録・所信表明・答弁と議案の数・区長交際費・海外出張）を返します。"],
  ["get_mayor_elections", "中央区長選挙の結果（2011年〜2023年）と、2027年の選挙の日程を返します。"],
  ["get_orgs", "会派・政党の一覧と、1つの会派・政党の所属議員・役職・前後の会派・予算と決算の態度表明・会派として反対した議決と理由を返します。"],
  ["get_committees", "委員会の一覧と、1つの委員会の委員と役職の移り変わりを返します。"],
  ["get_meetings", "会議録のある会議の一覧と、会議ごとの出席・欠席の議員・質疑・議決、議員ごとの出欠を返します。"],
  ["get_sessions", "会期（定例会・臨時会）の一覧と、議案・議決・会議の数、議決結果の公開の状況を返します。"],
  ["get_expenses", "政務活動費の収支報告（総括表の交付額・支出の内訳・返還額）を議員・会派・年度ごとに返します。"],
  ["get_elections", "中央区議会議員選挙の結果（全候補者の得票・推薦・投票区別と年代別の投票率）を返します。"],
  ["get_media_stats", "議員の発信媒体のフォロワー数などの値と、X の月ごとの投稿の数を返します。"],
  ["get_rules", "このサイトについての説明・議会の外の活動と発言の数え方・出典を確認できた範囲・分類のタグ・列のライセンス・訂正の記録を返します。"],
  ["get_ward_stats", "中央区の統計（人口、暮らし、昼夜間人口、地価、交通、施設、安全・防災、財政、投票率）の値を、出典と時点を付けて返します。引数なしで呼ぶと分野の一覧を返します。"],
  ["get_ward_facilities", "中央区の施設・場所（学校・交番・避難場所・駅・駐輪場・投票所など）の一覧と出典を返します。件数は一覧を数えた値です。"],
];

const EXAMPLES = [
  "高橋元気議員の一般質問の一覧を教えてください",
  "令和5年度補正予算に反対した会派はどこですか",
  "保育園の待機児童について質問した議員は誰ですか",
  "子育ての公約を挙げた議員と、関係する質疑を出典つきで一覧にしてください",
  "中央区の0〜14歳の人口の割合の推移を教えてください",
  "中央区の昼夜間人口比率を23区と比べてください",
  "月島地域の避難場所の一覧を教えてください",
  "保育に関する請願と、その紹介議員を教えてください",
  "2027年の区議会議員選挙で、政党が公認を発表した立候補予定者を教えてください",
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
  <p>本サイトのデータは、AI 作業から MCP（Model Context Protocol）で検索・参照できます。</p>

  <h2>接続先</h2>
  <div class="copyline"><code id="mcp-url">${esc(url)}</code><button type="button" class="copyline__btn" data-copy="mcp-url">コピー</button></div>
  <p class="small">認証は不要です。読み取り専用です。</p>

  <h2>接続方法</h2>
  <p>お使いの AI 作業の MCP（カスタムコネクタ）の設定に、上の URL を登録してください。</p>
  <ul>
    <li>Claude：設定 → コネクタ → カスタムコネクタを追加 → URL を入力</li>
    <li>Claude Code：<code>claude mcp add --transport http chuocity ${esc(url)}</code></li>
    <li>その他の作業：Streamable HTTP の MCP サーバーとして、上の URL を登録してください。</li>
  </ul>

  <h2>提供する機能</h2>
  ${tools}

  <h2>質問の例</h2>
  <ul>${join(EXAMPLES, (e) => `<li>${esc(e)}</li>`)}</ul>

  <h2>注意</h2>
  <ul>
    <li>回答には出典の URL が付きます。公約と質問・答弁の原文は各著作者の著作物であり、本サイトのデータのライセンスの対象外です。</li>
    <li>1回に返す件数は最大50件（既定20件、質問と答弁の原文は最大30発言）です。検索語は50文字・5語まで、1回の問い合わせは3秒で打ち切ります。</li>
    <li>利用状況を把握するため、呼び出された機能ごとの件数を集計しています。検索語などの問い合わせの内容は記録しません。</li>
    <li>ご利用にあたっては、<a href="${href("about.html")}">このサイトについて</a>をご覧ください。</li>
  </ul>
</article>
</main>`;
}
