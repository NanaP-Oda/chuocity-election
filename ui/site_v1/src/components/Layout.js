import { esc, href } from "./util.js";
import { SiteHeader, MockBar, SITE_NAME } from "./SiteHeader.js";
import { SideNav } from "./SideNav.js";
import { DisclaimerModal } from "./Disclaimer.js";
import { SiteFooter } from "./SiteFooter.js";

/**
 * アクセス解析（GA4）の測定 ID。site.config.json の ga4_measurement_id の1か所。空・形の違う値なら ""（何も出さない）
 * @param {object} cfg site.config.json の中身
 */
export function ga4Id(cfg) {
  const v = String(cfg?.ga4_measurement_id ?? "").trim();
  return /^G-[A-Z0-9]+$/.test(v) ? v : "";
}

/**
 * CSP。GA4 を使う時だけ、Google の案内のとおり gtag.js の読み込みと送信先を足す（それ以外はこのサイトの中だけ）
 * @param {string} ga GA4 の測定 ID（空なら足さない）
 */
function csp(ga) {
  const gaScript = ga ? " https://*.googletagmanager.com" : "";
  const gaImg = ga ? " https://*.google-analytics.com https://*.googletagmanager.com" : "";
  const gaConnect = ga ? " https://*.google-analytics.com https://*.analytics.google.com https://*.googletagmanager.com" : "";
  return `default-src 'self'; img-src 'self'${gaImg}; style-src 'self'; script-src 'self'${gaScript}; connect-src 'self'${gaConnect}; object-src 'none'; base-uri 'none'; form-action 'none'`;
}

/**
 * ページ全体（<!DOCTYPE> から </html> まで）。本文（main）は各ページの部品が作る。
 * - 外の CDN・Cookie は使わない。CSP で、このサイトの外から読み込めないようにしておく
 * - 例外はアクセス解析（GA4）：site.config.json の ga4_measurement_id がある時だけ、gtag.js と初期化（assets の ga.js）を head に入れ、
 *   CSP に Google の読み込み・送信先を足す。空なら何も出さない（CSP も前のまま）
 * - 絶対 URL（canonical・OGP）は site.config.json の base_url から作る（あとで差し替えられるように1か所に）
 * - OGP の画像は全ページ同じ1枚（site.og_image。render.mjs が src/static/ogp.png を中身のハッシュの名前で置く）
 * 左のパネルにメニュー（SideNav）、右がメイン。間の区分線（SideResizer）で左のパネルの幅を変えられる（PC だけ）。
 * 最初に開いた時のお断りのモーダル（about 以外）。
 * @param {{site:object, nav:object, path:string, title:string, desc?:string, body:string, billYear?:number, assets?:string}} p  path はサイトの一番上からのパス（例 "giin/P0001.html"）。
 *   assets は CSS・JS の置き場所（render.mjs が版の印の付いた "assets/v/<ハッシュ>" を渡す）
 */
export function Layout({ site, nav, path, title, desc = "", body, billYear = null, assets = "assets" }) {
  const cfg = site.config;
  const full = path === "index.html" ? SITE_NAME : `${title}｜${SITE_NAME}`;
  const base = cfg.base_url.replace(/\/$/, "");
  const url = `${base}/${path === "index.html" ? "" : path}`;
  const d = desc || "中央区議会の議員の経歴・議会での質問・議案への賛否・選挙公約等を、出典を付けて掲載しています。";
  const ga = ga4Id(cfg);
  return `<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="${csp(ga)}">
<meta name="referrer" content="strict-origin-when-cross-origin">
${cfg.noindex ? `<meta name="robots" content="noindex">\n` : ""}<title>${esc(full)}</title>
<meta name="description" content="${esc(d)}">
<link rel="canonical" href="${esc(url)}">
<meta property="og:type" content="website">
<meta property="og:title" content="${esc(full)}">
<meta property="og:description" content="${esc(d)}">
<meta property="og:url" content="${esc(url)}">
<meta property="og:site_name" content="${esc(SITE_NAME)}">
${site.og_image ? `<meta property="og:image" content="${esc(`${base}/${site.og_image}`)}">
<meta property="og:image:type" content="image/png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="${esc(`${SITE_NAME}（個人運営・非公式）`)}">
` : ""}<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${esc(full)}">
<meta name="twitter:description" content="${esc(d)}">
<link rel="stylesheet" href="${href(`${assets}/tokens.css`)}">
<link rel="stylesheet" href="${href(`${assets}/components.css`)}">
<script src="${href(`${assets}/sidew.js`)}"></script>
<script type="module" src="${href(`${assets}/site.js`)}"></script>
${ga ? `<script async src="https://www.googletagmanager.com/gtag/js?id=${esc(ga)}"></script>
<script src="${href(`${assets}/ga.js`)}" data-ga4="${esc(ga)}"></script>
` : ""}</head>
<body data-root="${href("")}">
${SiteHeader(site.as_of)}
<div class="shell">
${SideNav({ ...nav, path, billYear })}
${SideResizer()}
<div class="shell__main">
${cfg.mockbar ? MockBar() : ""}
${body}
${SiteFooter(cfg.operator)}
</div>
</div>
${path === "about.html" ? "" : DisclaimerModal()}
</body>
</html>
`;
}

/**
 * 左のパネルと本文の間の区分線（PC の幅だけ。スマホでは出さない）。ドラッグ・←→キーで左のパネルの幅を変える。
 * ダブルクリック（キーでは Enter）で既定の 252px に戻す。動かすのは site.js（wireResizer）。JS が無い時は出さない（幅は 252px のまま）。
 * 幅は CSS 変数 --side-w。覚えた幅は head の sidew.js が描く前に当てる。下の数は JS が無い時の値（JS が今の幅に直す）
 */
export function SideResizer() {
  return `<div class="shell__sep" role="separator" aria-orientation="vertical" aria-controls="sidenav" aria-label="メニューの幅（←→キーで調整、Enter キーで元の幅に戻ります）" aria-valuenow="252" aria-valuemin="180" aria-valuemax="560" tabindex="0"></div>`;
}
