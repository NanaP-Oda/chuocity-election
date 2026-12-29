import { esc, join, n, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";

/**
 * 区議会だより（中央区議会の広報紙）の号の一覧（dayori/index.html。12/29 B48）。新しい順。号のリンクは区議会のサイトの PDF。
 * 2019年5月より後の号は、載っている会期の名前（1つの号に2つの会期が載ることがある）。それより前は号の名前。
 * @param {{dayori: {issues: {number, published_on, url, sessions: string[]}[]}}} p  dist/data/dayori.json
 */
export function DayoriPage({ dayori: D }) {
  const list = D.issues;
  return `<main class="wrap">
${Breadcrumb("中央区議会情報", "区議会だより")}
<section class="section">
  <div class="section__h"><h1>区議会だより</h1></div>
  <p class="section__lead">第${list[list.length - 1].number}号（${esc(ymd(list[list.length - 1].published_on))}）〜第${list[0].number}号（${esc(ymd(list[0].published_on))}）の ${n(list.length)}号です。</p>
  ${DataTable({
    mode: "plain",
    columns: [{ label: "号", cls: "nw" }, { label: "発行日", cls: "nw" }, { label: "定例会・臨時会" }],
    rows: list.map((i) => [`<a href="${esc(i.url)}" target="_blank" rel="noopener">第${i.number}号</a>`, esc(ymd(i.published_on)), join(i.sessions, (s) => `<div>${esc(s)}</div>`)]),
  })}
</section>
</main>`;
}
