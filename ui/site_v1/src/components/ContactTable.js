import { esc, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";

/**
 * 公表されている連絡先（pub.contact）。所在地は町名まで（DB の決まり）。
 * 問い合わせフォームはリンクにする。電話・メールは文字のまま。
 */
export function ContactTable(data) {
  if (!data.contacts.length) return `<p class="small">公表されている連絡先は確認できていません。</p>`;
  const val = (c) => (/^https?:\/\//.test(c.value)
    ? `<a href="${esc(c.value)}" target="_blank" rel="noopener">${esc(c.value.replace(/^https?:\/\//, ""))}</a>`
    : esc(c.value));
  return DataTable({
    columns: [{ label: "種類" }, { label: "連絡先" }, { label: "公表元", cls: "nw" }, { label: "時点", cls: "nw" }, { label: "出典" }],
    rows: data.contacts.map((c) => [esc(c.kind), val(c), esc(c.published_by), esc(ymd(c.as_of)), SourceLink(data.sources, c.source_ids)]),
  });
}
