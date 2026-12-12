// dist/data の JSON から、全ページの HTML を作る（build.py が呼ぶ）。
//   node ui/site_v1/tools/render.mjs <dist>
// 部品（src/components）は「データ → HTML 文字列」の純粋な関数。ブラウザでも Node でも同じものが動く。
// 作るページ：
//   index.html                トップ
//   about.html                このサイトについて
//   mcp.html                  AI からの接続（MCP）
//   kihon/jinko.html          中央区の基本情報 › 人口（人口・年齢3区分・転入転出と出生死亡。公的な統計の値）
//   kihon/kurashi.html        中央区の基本情報 › 暮らし（世帯・住まい・子育て・教育・高齢と介護・外国人住民）
//   kihon.html                前の URL からの移動の控え（Firebase では redirects が先に効く）
//   giin/<P…>.html            議員ごと（現職全員）
//   gian/index.html           議案の賛否の一覧（全部・しぼりこみ）
//   gian/y<年>.html           議案の賛否の一覧（その年）
//   gian/<D…>.html            議案ごと
//   404.html                  見つからない時（Firebase Hosting が使う）
// あわせて src/styles と src/client を dist/assets に写す。
// 版の印：HTML が読む CSS・JS は assets/v/<中身のハッシュ>/ に置く（12/11 キャッシュの直し）。中身が1つでも変われば
// フォルダの名前が変わるので、古い HTML と新しい JS・CSS（またはその逆）が混ざらない。site.js の import は相対パスなので
// 同じフォルダの中の同じ版を読む（import を書き換えなくてよい）。この下は長く覚えてよい（deploy/firebase*.json の headers）
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, readdirSync } from "node:fs";
import { createHash } from "node:crypto";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { setRoot } from "../src/components/util.js";
import { Layout } from "../src/components/Layout.js";
import { PersonPage } from "../src/components/PersonPage.js";
import { TopPage } from "../src/components/TopPage.js";
import { AboutPage } from "../src/components/AboutPage.js";
import { BillsPage, BillPage, billYear } from "../src/components/BillPages.js";
import { Breadcrumb } from "../src/components/SiteHeader.js";
import { McpPage } from "../src/components/McpPage.js";
import { KihonPage } from "../src/components/KihonPage.js";
import { KurashiPage } from "../src/components/KurashiPage.js";

const HERE = dirname(fileURLToPath(import.meta.url));
const SRC = resolve(HERE, "../src");
const dist = resolve(process.argv[2] || resolve(HERE, "../dist"));
const read = (p) => JSON.parse(readFileSync(join(dist, "data", p), "utf8"));

const site = read("site.json");
const members = read("members.json");
const bills = read("bills.json");
const kihon = read("kihon.json");

// 左のメニュー（ツリー）に要るもの：議員（会派・議席）と、議決のあった年（新しい順）
const years = [...new Set(bills.bills.map(billYear).filter(Boolean))].sort((a, b) => b - a);
const nav = { members, years };

let pages = 0;
function page(path, title, desc, bodyFn, rootOverride = null, billYearOf = null) {
  const depth = path.split("/").length - 1;
  setRoot(rootOverride ?? "../".repeat(depth)); // 相対パスの起点（12/9 運営者：サイトの中のリンクは相対で）
  const html = Layout({ site, nav, path, title, desc, body: bodyFn(), billYear: billYearOf, assets: ASSETS });
  const out = join(dist, path);
  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, html, "utf8");
  pages++;
}

// 部品の CSS・ブラウザの JS（[assets の下のパス, 元のファイル]）。site.js が使う部品（原文の表示）もブラウザ用に置く
const assetFiles = [
  ...readdirSync(join(SRC, "styles")).map((f) => [f, join(SRC, "styles", f)]),
  ...["site.js", "sidew.js"].map((f) => [f, join(SRC, "client", f)]),
  ...["RemarkText.js", "SourceLink.js", "util.js"].map((f) => [`components/${f}`, join(SRC, "components", f)]),
].sort((a, b) => (a[0] < b[0] ? -1 : 1));
const h = createHash("sha256");
for (const [rel, src] of assetFiles) h.update(rel).update("\0").update(readFileSync(src)).update("\0");
const ASSETS = `assets/v/${h.digest("hex").slice(0, 10)}`; // 全部の中身から1つの版の印
// 置くのは版の印の付いた場所だけ（印の無い assets/site.js などは作らない）
for (const [rel, src] of assetFiles) {
  const out = join(dist, ASSETS, rel);
  mkdirSync(dirname(out), { recursive: true });
  copyFileSync(src, out);
}
// OGP の画像（src/static/ogp.png。作り方は tools/ogp/make_ogp.py）。名前に中身のハッシュを付ける（変えた時に新しい画像が読まれる。
// CSS・JS の版の印とは別なので、CSS を直しても画像の URL は変わらない）。Layout が site.og_image から og:image を作る
{
  const png = readFileSync(join(SRC, "static", "ogp.png"));
  site.og_image = `assets/ogp-${createHash("sha256").update(png).digest("hex").slice(0, 10)}.png`;
  mkdirSync(join(dist, "assets"), { recursive: true });
  writeFileSync(join(dist, site.og_image), png);
}

page("index.html", "トップ", "", () => TopPage({ site, members }));
page("kihon/jinko.html", "人口（中央区の基本情報）", "中央区の人口・世帯数、年齢3区分別の人口、転入・転出と出生・死亡の数を、中央区と東京都の統計から出典を付けて掲載しています。",
  () => KihonPage({ kihon }));
page("kihon/kurashi.html", "暮らし（中央区の基本情報）", "中央区の世帯・住まい・子育て・教育・高齢と介護・外国人住民の統計を、国・東京都・中央区の公表資料から出典を付けて掲載しています。",
  () => KurashiPage({ kihon }));
// 前の URL（kihon.html。12/11 に本番に出した）→ kihon/jinko.html。Firebase では firebase.json の redirects（301）が先に効く。
// これは redirects の効かない所（手元の http.server など）のための控え。CSP で中の JS は動かないので meta refresh
writeFileSync(join(dist, "kihon.html"), `<!DOCTYPE html>
<html lang="ja"><head><meta charset="utf-8"><meta name="robots" content="noindex">
<meta http-equiv="refresh" content="0; url=kihon/jinko.html"><link rel="canonical" href="${site.config.base_url.replace(/\/$/, "")}/kihon/jinko.html">
<title>中央区の基本情報</title></head>
<body><p>このページは移動しました。<a href="kihon/jinko.html">中央区の基本情報（人口）</a></p></body></html>
`, "utf8");
page("about.html", "このサイトについて", "", () => AboutPage({ site }));
page("mcp.html", "AI からの接続（MCP）", "本サイトのデータを AI エージェントから MCP で検索・参照する方法です。", () => McpPage({ site }));

for (const m of members) {
  const data = read(`person/${m.id}.json`);
  // 議会の外の活動の出典を確認できた範囲（「このサイトについて」の表と同じもの）。要点のカードで「未確認」かどうかを決める
  data.coverage = {
    cols: site.methods.coverage_cols,
    spans: site.methods.coverage.find((c) => c.id === m.id)?.cols ?? {},
  };
  data.contact = site.config.corrections_contact; // 訂正・削除の申し出の窓口（公約・訂正の節）
  page(`giin/${m.id}.html`, `${data.person.name}（${data.person.body}）`,
    `${data.person.name}（中央区議会議員・${data.person.faction?.name ?? ""}）の経歴・議会での質問・議案への賛否・選挙公約等を、出典を付けて掲載しています。`,
    () => PersonPage(data));
}

page("gian/index.html", "議案の賛否", "中央区議会の本会議で議決した議案ごとの、会派ごと・議員ごとの賛否の一覧です。", () => BillsPage({ bills }));
for (const y of years) {
  page(`gian/y${y}.html`, `議案の賛否（${y}年）`, `中央区議会の本会議で ${y}年に議決した議案ごとの、会派ごと・議員ごとの賛否の一覧です。`,
    () => BillsPage({ bills, year: y }), null, y);
}
for (const b of bills.bills) {
  page(`gian/${b.id}.html`, `${b.title}（議案の賛否）`, "", () => BillPage({ bill: b, bills, members }), null, billYear(b));
}

page("404.html", "ページが見つかりません", "", () => `<main class="wrap">${Breadcrumb("ページが見つかりません")}
<section class="section"><div class="section__h"><h1>ページが見つかりません</h1></div>
<p>お探しのページは存在しないか、移動した可能性があります。<a href="/index.html">トップページ</a>からお探しください。</p></section></main>`,
  "/"); // 404 はどの深さの URL でも出るので、ここだけサイトの一番上からのパス

console.log(`HTML: ${pages} ページ（議員 ${members.length}・議案 ${bills.bills.length}）`);
