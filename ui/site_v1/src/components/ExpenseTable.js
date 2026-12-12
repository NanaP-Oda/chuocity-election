import { esc, yen, notesList } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";

/** 政務活動費（議員ごとの収支報告書の総括表）。数字は右そろえ。横に比べるので scroll 表 */
export function ExpenseTable(data) {
  const e = data.expenses;
  if (!e.rows.length) return `<p class="small">記録はありません。</p>`;
  const neg = (v) => (v != null && v < 0 ? `<span class="neg">${yen(v)}</span>` : yen(v));
  const lead = e.by_faction
    ? `<p class="cap">この議員の所属会派は、政務活動費を会派として一括して受領・報告しています。下の表は会派の報告（会派の所属議員全員分）であり、この議員個人の額ではありません。</p>` : "";
  return lead + DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度", cls: "nw l" }, ...(e.by_faction ? [{ label: "会派", cls: "nw l" }] : []), { label: "交付額" }, { label: "支出計" }, { label: "残額" }, { label: "返還額" },
      ...e.categories.map((c) => ({ label: c })), { label: "出典", cls: "l" }],
    rows: e.rows.map((r) => [
      esc(r.label), ...(e.by_faction ? [esc(r.faction ?? "")] : []), yen(r.granted), `<b>${yen(r.spent)}</b>`, neg(r.remaining), yen(r.returned),
      ...e.categories.map((c) => yen(r.items[c])),
      SourceLink(data.sources, r.source_ids),
    ]),
  }) + notesList([
    "単位は円です。残額がマイナスの年度は、支出が交付額を上回っています（返還額は0円）。",
    ...(e.zero_categories.length ? [`${e.zero_categories.join("・")}は、いずれの年度も0円です。`] : []),
  ]);
}
