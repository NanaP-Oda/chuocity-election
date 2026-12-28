import { esc } from "./util.js";

/**
 * ページの大きな区切り。見出しは正式な項目名（「経歴」「議会活動」…）。
 * @param {{id:string, q?:string, title:string, lead?:string, body:string}} p  body と leadHtml（リンクの入る説明）は HTML 文字列（部品の出力）
 */
export function Section({ id, q = "", title, lead = "", leadHtml = "", body }) {
  return `<section id="${esc(id)}" class="section">
  <div class="section__h">${q ? `<span class="section__q">${esc(q)}</span>` : ""}<h2>${esc(title)}</h2></div>
  ${lead || leadHtml ? `<p class="section__lead">${leadHtml || esc(lead)}</p>` : ""}
  ${body}
</section>`;
}

/** 小見出し＋説明 */
export const SubHead = (title, cap = "", { id = "", count = "" } = {}) =>
  `<h3${id ? ` id="${esc(id)}"` : ""}>${esc(title)}${count ? `<span class="count">${esc(count)}</span>` : ""}</h3>` +
  (cap ? `<p class="cap">${cap}</p>` : "");

/** 開閉できる詳細 */
export const Disclosure = (summary, body, { id = "", cls = "" } = {}) =>
  `<details class="more ${esc(cls)}"${id ? ` id="${esc(id)}"` : ""}><summary>${summary}</summary>${body}</details>`;
