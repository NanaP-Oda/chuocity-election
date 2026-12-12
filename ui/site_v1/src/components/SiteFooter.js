import { esc, href, join } from "./util.js";

/**
 * サイト共通の足。「このサイトについて」へのリンクと運営者だけ（お断りは「このサイトについて」の1か所に集める）。
 * 運営者は site.config.json の operator（名前と、note・X のリンク）。
 * 基準日（データの時点）は足に出さない（トップと「このサイトについて」の2か所だけ。運営者 12/11 21:46）。
 */
export function SiteFooter(operator = null) {
  const op = operator
    ? `<p class="site-footer__op">運営：${esc(operator.name)}（${join(operator.links, (l, i) => `${i ? "・" : ""}<a href="${esc(l.url)}" target="_blank" rel="noopener">${esc(l.label)}</a>`)}）</p>`
    : "";
  return `<footer class="site-footer"><div class="wrap">
  <p class="site-footer__links"><a href="${href("about.html")}">このサイトについて</a></p>
  ${op}
</div></footer>`;
}
