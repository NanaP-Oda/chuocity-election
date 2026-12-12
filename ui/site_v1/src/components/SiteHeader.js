import { esc, href, jaDate } from "./util.js";

export const SITE_NAME = "中央区長・区議会議員選挙Wiki";

/**
 * サイト共通の頭（サイト名と、スマホでメニューを開くボタン）。メニューは左のパネル（SideNav）。
 * サイト名の横に「個人運営・非公式」を常に出す（全ページ・スマホでも。区の公式のサイトと取り違えられないように）。
 * メニューのボタンは #sidenav へのリンク：JS が無くても :target で開く。JS があれば引き出しとして開閉する（assets/site.js）
 * 画面の上に固定（sticky）。右に基準日（asOf＝site.config.json の as_of）「○年○月○日時点の情報です」。狭い画面では「の情報です」を外す。
 */
export function SiteHeader(asOf = "") {
  return `<header class="site-header"><div class="site-header__in">
  <a class="site-header__menu" href="#sidenav" aria-controls="sidenav" aria-expanded="false"><span class="site-header__bars" aria-hidden="true"></span><span class="site-header__menu-t">メニュー</span></a>
  <a class="site-header__logo" href="${href("index.html")}">${esc(SITE_NAME)}</a>
  <span class="site-header__meta"><span class="site-header__unofficial">個人運営・非公式</span>${asOf ? `<span class="site-header__asof">${esc(jaDate(asOf))}時点<span class="site-header__asof-t">の情報です</span></span>` : ""}</span>
</div></header>`;
}

/** 試作版の帯。メインの欄の一番上に出す（基準日は書かない。トップと「このサイトについて」の2か所だけ） */
export const MockBar = () => `<div class="mockbar">試作版</div>`;

/** パンくず。items は [ラベル, リンク先（無ければ文字だけ）] の並び */
export function Breadcrumb(...items) {
  const parts = [`<a href="${href("index.html")}">トップ</a>`, ...items.map((it) => {
    const [label, link] = Array.isArray(it) ? it : [it, null];
    return link ? `<a href="${href(link)}">${esc(label)}</a>` : esc(label);
  })];
  return `<nav class="crumb" aria-label="パンくず">${parts.join("<span>›</span>")}</nav>`;
}
