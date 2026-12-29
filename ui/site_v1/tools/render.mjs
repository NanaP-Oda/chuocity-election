// dist/data の JSON から、全ページの HTML を作る（build.py が呼ぶ）。
//   node ui/site_v1/tools/render.mjs <dist>
// 部品（src/components）は「データ → HTML 文字列」の純粋な関数。ブラウザでも Node でも同じものが動く。
// 作るページ：
//   index.html                トップ
//   about.html                このサイトについて
//   mcp.html                  AI からの接続（MCP）
//   kihon/jinko.html          中央区の基本情報 › 人口（人口・年齢3区分・転入転出と出生死亡。公的な統計の値）
//   kihon/kurashi.html        中央区の基本情報 › 暮らし（世帯・住まい・子育て・教育・高齢と介護・外国人住民）
//   kihon/chuyakan.html       中央区の基本情報 › 昼夜間人口・事業所（昼間人口・通勤通学・産業別就業者・事業所と従業者・町丁別）
//   kihon/chika.html          中央区の基本情報 › 地価（地価公示・都道府県地価調査。標準地・基準地の位置図）
//   kihon/kotsu.html          中央区の基本情報 › 交通（鉄道・バス・計画中の新線と東京BRT・自転車・交通事故・位置図）
//   kihon/shisetsu.html       中央区の基本情報 › 施設（教育・文化、医療・消防・警察、その他の公共施設・地図）
//   kihon/bosai.html          中央区の基本情報 › 安全・防災（刑法犯・火災・救急・救助・地域危険度・避難場所・区の備え）
//   kihon/zaisei.html         中央区の基本情報 › 財政（予算・決算・財政指標・基金と区債・個人住民税・区有財産）
//   kihon/senkyo.html         中央区の基本情報 › 投票率（選挙ごと・男女別・年代別・投票区別・23区・選挙人名簿登録者数）
//   kihon.html                前の URL からの移動の控え（Firebase では redirects が先に効く）
//   giin/<P…>.html            議員ごと（現職全員）
//   seigan/index.html         請願の一覧と、会議録で紹介議員として言及された議員（12/15）
//   senkyo2027.html           2027年の選挙の立候補予定者（政党の公式の発表と本人の表明・現職の状況・いま公開している政策。12/15・12/28 B41）
//   yotei/<P…>.html           現職でない立候補予定者（本人・政党が公開している経歴・政策・Web・SNS。12/28 B41）
//   kucho/index.html          2027年 中央区長選挙（日程・立候補予定者・前回・今の区長の任期。12/18 B15）
//   kucho/ninki.html          今の区長の任期の記録（約束とその後・所信表明・答弁・議案・交際費・海外出張）
//   kucho/kako.html           過去の中央区長選挙（結果）
//   dayori/index.html         区議会だよりの号の一覧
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
import { Layout, ga4Id } from "../src/components/Layout.js";
import { PersonPage } from "../src/components/PersonPage.js";
import { TopPage } from "../src/components/TopPage.js";
import { AboutPage } from "../src/components/AboutPage.js";
import { BillsPage, BillPage, billYear } from "../src/components/BillPages.js";
import { Breadcrumb } from "../src/components/SiteHeader.js";
import { McpPage } from "../src/components/McpPage.js";
import { KihonPage } from "../src/components/KihonPage.js";
import { KurashiPage } from "../src/components/KurashiPage.js";
import { ChuyakanPage } from "../src/components/ChuyakanPage.js";
import { ChikaPage } from "../src/components/ChikaPage.js";
import { KotsuPage } from "../src/components/KotsuPage.js";
import { ShisetsuPage } from "../src/components/ShisetsuPage.js";
import { BosaiPage } from "../src/components/BosaiPage.js";
import { ZaiseiPage } from "../src/components/ZaiseiPage.js";
import { SenkyoPage } from "../src/components/SenkyoPage.js";
import { PetitionsPage } from "../src/components/PetitionsPage.js";
import { DayoriPage } from "../src/components/DayoriPage.js";
import { CandidatesPage } from "../src/components/CandidatesPage.js";
import { YoteiPage } from "../src/components/YoteiPage.js";
import { KuchoIndexPage, KuchoNinkiPage, KuchoKakoPage } from "../src/components/KuchoPages.js";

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
const sitemap = []; // sitemap.xml に載せるページ（404 と移動の控えの kihon.html は載せない。12/28 B40）
function page(path, title, desc, bodyFn, rootOverride = null, billYearOf = null) {
  const depth = path.split("/").length - 1;
  setRoot(rootOverride ?? "../".repeat(depth)); // 相対パスの起点（12/9 運営者：サイトの中のリンクは相対で）
  const html = Layout({ site, nav, path, title, desc, body: bodyFn(), billYear: billYearOf, assets: ASSETS });
  const out = join(dist, path);
  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, html, "utf8");
  if (path !== "404.html") sitemap.push(path);
  pages++;
}

// アクセス解析（GA4）：site.config.json の ga4_measurement_id がある時だけ ga.js を置く（空なら置かない。HTML にも何も出ない）
const GA4 = ga4Id(site.config);
if (!GA4 && String(site.config.ga4_measurement_id ?? "").trim()) {
  console.warn(`※ ga4_measurement_id の形が違う（G- で始まる英大文字と数字）ので、アクセス解析は入れない: ${site.config.ga4_measurement_id}`);
}
// 部品の CSS・ブラウザの JS（[assets の下のパス, 元のファイル]）。site.js が使う部品（原文の表示）もブラウザ用に置く
const assetFiles = [
  ...readdirSync(join(SRC, "styles")).map((f) => [f, join(SRC, "styles", f)]),
  ...["site.js", "sidew.js", ...(GA4 ? ["ga.js"] : [])].map((f) => [f, join(SRC, "client", f)]),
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
// ほかの分野（dist/data/kihon/<分野>.json。build.py の KIHON_PARTS）。並びは KIHON_FIELDS（pub.stat_field の sort_order）と同じ
page("kihon/chuyakan.html", "昼夜間人口・事業所（中央区の基本情報）", "中央区の昼間人口と常住人口、通勤・通学による流入と流出、産業別の就業者、事業所数と従業者数、町丁別の昼間人口を、国・東京都・中央区の統計から出典を付けて掲載しています。",
  () => ChuyakanPage({ data: read("kihon/chuyakan.json") }));
page("kihon/chika.html", "地価（中央区の基本情報）", "中央区の地価（地価公示・都道府県地価調査の平均価格、標準地・基準地の価格と位置）を、国土交通省と東京都財務局の公表資料から出典を付けて掲載しています。",
  () => ChikaPage({ chika: read("kihon/chika.json") }));
page("kihon/kotsu.html", "交通（中央区の基本情報）", "中央区の鉄道・バス・計画中の新線と東京BRT・自転車・交通事故の統計と、駅・バス停留所・駐輪場の一覧と位置図を、国・東京都・警視庁・中央区の公表資料から出典を付けて掲載しています。",
  () => KotsuPage({ kotsu: read("kihon/kotsu.json") }));
page("kihon/shisetsu.html", "施設（中央区の基本情報）", "中央区の教育・文化、医療・消防・警察、公園・区民施設・高齢者施設などの公共施設の統計と一覧を、国・東京都・中央区の公表資料から出典を付けて掲載しています。",
  () => ShisetsuPage({ data: read("kihon/shisetsu.json") }));
page("kihon/bosai.html", "安全・防災（中央区の基本情報）", "中央区の刑法犯の認知件数、火災・救急・救助の件数、地震に関する地域危険度、避難場所と避難所、区の防災の備えを、警視庁・東京都・中央区の公表資料から出典を付けて掲載しています。",
  () => BosaiPage({ data: read("kihon/bosai.json") }));
page("kihon/zaisei.html", "財政（中央区の基本情報）", "中央区の予算・決算、財政指標、基金と区債、個人住民税の負担額、区有財産を、総務省・東京都・中央区の公表資料から出典を付けて掲載しています。",
  () => ZaiseiPage({ zaisei: read("kihon/zaisei.json") }));
page("kihon/senkyo.html", "投票率（中央区の基本情報）", "中央区で行われた選挙の投票率（区議会議員選挙・区長選挙・都知事選挙・都議会議員選挙・衆議院議員選挙・参議院議員選挙）、男女別・年代別・投票区別の投票率、23区の投票率、選挙人名簿登録者数を、選挙管理委員会等の公表資料から出典を付けて掲載しています。",
  () => SenkyoPage({ data: read("kihon/senkyo.json") }));
// 前の URL（kihon.html。12/11 に本番に出した）→ kihon/jinko.html。Firebase では firebase.json の redirects（301）が先に効く。
// これは redirects の効かない所（手元の http.server など）のための控え。CSP で中の JS は動かないので meta refresh
writeFileSync(join(dist, "kihon.html"), `<!DOCTYPE html>
<html lang="ja"><head><meta charset="utf-8"><meta name="robots" content="noindex">
<meta http-equiv="refresh" content="0; url=kihon/jinko.html"><link rel="canonical" href="${site.config.base_url.replace(/\/$/, "")}/kihon/jinko.html">
<title>中央区の基本情報</title></head>
<body><p>このページは移動しました。<a href="kihon/jinko.html">中央区の基本情報（人口）</a></p></body></html>
`, "utf8");
page("about.html", "このサイトについて", "", () => AboutPage({ site }));
page("mcp.html", "AI からの接続（MCP）", "本サイトのデータを AI 作業から MCP で検索・参照する方法です。", () => McpPage({ site }));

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

// 請願と紹介議員・立候補予定者（12/15）
page("seigan/index.html", "請願", "中央区議会が受理した請願の件名・審査の結果と、会議録で紹介議員として言及された議員の一覧です。",
  () => PetitionsPage({ petitions: read("petitions.json") }));
// 区議会だより（12/29 B48）
page("dayori/index.html", "区議会だより", "中央区議会の広報紙「区議会だより」の号・発行日・定例会の一覧です。", () => DayoriPage({ dayori: read("dayori.json") }));
const candidates = read("candidates.json");
page("senkyo2027.html", "2027年の選挙 立候補予定者", "2027年の中央区長選挙・中央区議会議員選挙について、政党が公式に発表した立候補予定者、現職の議員の状況、いま公開している政策を、出典を付けて掲載しています。",
  () => CandidatesPage({ candidates }));
for (const c of candidates.candidates.filter((x) => x.page?.startsWith("yotei/"))) {
  const data = read(`yotei/${c.person_id}.json`);
  data.contact = site.config.corrections_contact;
  page(c.page, `${data.person.name}（立候補予定者）`,
    `${data.person.name}（2027年の中央区議会議員選挙の立候補予定者。政党の発表）の、本人や政党が公開している経歴・政策等を、出典を付けて掲載しています。`,
    () => YoteiPage(data));
}

// 中央区長（12/18 B15）
const kucho = read("kucho.json");
if (kucho) {
  page("kucho/index.html", "2027年 中央区長選挙", "2027年の中央区長選挙の日程、政党が公式に発表した立候補予定者、前回の選挙と今の区長の任期を、出典を付けて掲載しています。",
    () => KuchoIndexPage({ kucho }));
  page("kucho/ninki.html", "今の区長の任期の記録", "中央区長の1期目（2019年〜）と2期目（2023年〜）の約束とその後の記録、所信表明、議会での答弁の数、区長が出した議案と議会の賛否、区長交際費、海外出張を、出典を付けて掲載しています。",
    () => KuchoNinkiPage({ kucho }));
  page("kucho/kako.html", "過去の中央区長選挙", "2011年から2023年までの中央区長選挙の候補者・党派・得票・当落と投票率を、中央区選挙管理委員会の公表資料から出典を付けて掲載しています。",
    () => KuchoKakoPage({ kucho }));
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

// 検索エンジン向けの一覧（12/28 B40）。URL は Layout の canonical と同じ（トップは / ）。基準日を最後に変わった日とする
{
  const base = site.config.base_url.replace(/\/$/, "");
  const urls = sitemap.map((p) => `  <url><loc>${base}/${p === "index.html" ? "" : p}</loc><lastmod>${site.as_of}</lastmod></url>`);
  writeFileSync(join(dist, "sitemap.xml"), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join("\n")}\n</urlset>\n`, "utf8");
  writeFileSync(join(dist, "robots.txt"), `User-agent: *\nAllow: /\n\nSitemap: ${base}/sitemap.xml\n`, "utf8");
}

console.log(`HTML: ${pages} ページ（議員 ${members.length}・議案 ${bills.bills.length}）${GA4 ? `、アクセス解析 GA4 ${GA4}` : "、アクセス解析なし"}`);
