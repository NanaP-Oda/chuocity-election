import { esc, href, join } from "./util.js";
import { KIHON_FIELDS } from "./KihonPage.js";

/**
 * 左のパネルのメニュー（ツリー）。PC は左に常に出す。スマホは引き出し（ハンバーガーで開く）。
 * 開閉は <details>（JS が無くても動く）。今いるページは太字・色（aria-current="page"）、その親は開いておく。
 *   トップ
 *   選挙の日程
 *   立候補予定者（政党の発表。senkyo2027.html。12/15）
 *   区長 ─ 2027年 中央区長選挙／今の区長の任期の記録／過去の中央区長選挙（kucho/。12/18 B15）
 *   中央区議会情報 ─ 議員情報 ─ 議員の一覧 ／ 会派 ─ 議員（議席の順）
 *                 ├ 議案の賛否 ─ すべて（絞り込み）／ 年ごと
 *                 ├ 請願（seigan/index.html。12/15）
 *                 └ 区議会だより（dayori/index.html。12/29）
 *   中央区の基本情報 ─ 分野（人口 …。KIHON_FIELDS。分野ごとに1ページ kihon/<分野>.html）
 *   AI からの接続（MCP のページ）
 *   このサイトについて
 * 字下げと字の太さで段を示す（最上位はすべて同じ太さ・同じ字下げ。CSS の .tree__l1〜）。
 * @param {{members:object[], years:number[], path:string, billYear?:number}} p  path は今のページ（サイトの一番上から）
 */
export function SideNav({ members, years, path, billYear = null }) {
  const cur = (p) => (p === path ? ` aria-current="page" class="is-current"` : "");
  const leaf = (p, label) => `<li><a href="${href(p)}"${cur(p)}>${label}</a></li>`;
  const group = (open, label, inner, n = "") =>
    `<li><details${open ? " open" : ""}><summary>${label}${n !== "" ? `<span class="tree__n">${n}</span>` : ""}</summary><ul>
      ${inner}
    </ul></details></li>`;

  // 会派ごと（人数の多い順、同じなら名前の順）→ 議員（議席の順）
  const byF = new Map();
  for (const m of members) {
    const f = m.faction ?? "（会派なし）";
    if (!byF.has(f)) byF.set(f, []);
    byF.get(f).push(m);
  }
  const factions = [...byF.entries()].sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0], "ja"));
  const inMembers = path.startsWith("giin/");
  const memberTree = join(factions, ([f, ms]) =>
    group(ms.some((m) => path === `giin/${m.id}.html`), esc(f), join(ms, (m) => leaf(`giin/${m.id}.html`, esc(m.name))), ms.length));

  const inBills = path.startsWith("gian/");
  const yearTree = join(years, (y) => {
    const p = `gian/y${y}.html`;
    const parent = billYear === y && path !== p ? ` class="is-parent"` : "";
    return `<li><a href="${href(p)}"${cur(p) || parent}>${y}年</a></li>`;
  });

  const membersOpen = inMembers || path === "index.html";
  const gikai = group(membersOpen || inBills || path.startsWith("seigan/") || path.startsWith("dayori/"), "中央区議会情報",
    group(membersOpen, "議員情報",
      `<li><a href="${href("index.html#members")}">議員の一覧（議席番号順）</a></li>\n      ${memberTree}`, members.length) +
    group(inBills, "議案の賛否", `${leaf("gian/index.html", "すべて（絞り込み）")}\n      ${yearTree}`) +
    leaf("seigan/index.html", "請願") + leaf("dayori/index.html", "区議会だより"));

  const kucho = group(path.startsWith("kucho/"), "区長",
    leaf("kucho/index.html", "2027年 中央区長選挙") + leaf("kucho/ninki.html", "今の区長の任期の記録") +
    leaf("kucho/kako.html", "過去の中央区長選挙"));

  const kihon = group(KIHON_FIELDS.some((f) => f.path === path), "中央区の基本情報",
    join(KIHON_FIELDS, (f) => leaf(f.path, esc(f.label))));

  return `<nav class="sidenav" id="sidenav" aria-label="メニュー">
  <div class="sidenav__head"><span>メニュー</span><a class="sidenav__close" href="#" aria-label="メニューを閉じる">閉じる</a></div>
  <ul class="tree">
    ${leaf("index.html", "トップ")}
    <li><a href="${href("index.html#election")}">選挙の日程</a></li>
    ${leaf("senkyo2027.html", "立候補予定者")}
    ${kucho}
    ${gikai}
    ${kihon}
    ${leaf("mcp.html", "AI からの接続")}
    ${leaf("about.html", "このサイトについて")}
  </ul>
</nav>
<a class="sidenav__backdrop" href="#" tabindex="-1" aria-hidden="true"></a>`;
}
