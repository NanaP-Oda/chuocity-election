import { esc, yen, notesList } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";

/** 年度の「（4月分）」などは下の行に小さく（列の幅を年度の幅に） */
const yearLabel = (t) => {
  const m = String(t ?? "").match(/^(.+?)(（[^（）]+）)$/);
  return m ? `${esc(m[1])}<div class="cell-note">${esc(m[2])}</div>` : esc(t);
};

/** 政務活動費（議員ごとの収支報告書の総括表）。数字は右そろえ。横に比べるので scroll 表 */
export function ExpenseTable(data) {
  const e = data.expenses;
  if (!e.rows.length) return `<p class="small">記録はありません。</p>`;
  const neg = (v) => (v != null && v < 0 ? `<span class="neg">${yen(v)}</span>` : yen(v));
  // 会派ごとの報告で、どの行も同じ会派なら（今は全員そう）、会派の列は出さずに上の文に会派の名前を書く（列を 1 つ減らして PC で横にはみ出さないように）
  const facs = e.by_faction ? [...new Set(e.rows.map((r) => r.faction ?? ""))] : [];
  const facCol = facs.length > 1;
  const facName = facs.length === 1 && facs[0] ? `（${esc(facs[0])}）` : "";
  const lead = e.by_faction
    ? `<p class="cap">この議員の所属会派${facName}は、政務活動費を会派として一括して受領・報告しています。下の表は会派の報告（会派の所属議員全員分）であり、この議員個人の額ではありません。</p>` : "";
  const inferred = e.rows.some((r) => r.person_inferred)
    ? `<p class="cap">「（推定）」の年度は、総括表に記載の氏名が議員名簿の氏名と異なり、ほかの議員の分との突き合わせから、この議員の分と推定したものです。同じ人であると記載した資料は確認できていません。</p>` : "";
  return lead + inferred + DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度", cls: "nw l" }, ...(facCol ? [{ label: "会派", cls: "nw l" }] : []), { label: "交付額" }, { label: "支出計" }, { label: "残額" }, { label: "返還額" },
      ...e.categories.map((c) => ({ label: c })), { label: "出典", cls: "l" }],
    rows: e.rows.map((r) => [
      `${yearLabel(r.label)}${r.person_inferred ? `<span class="tag">（推定）</span>` : ""}`, ...(facCol ? [esc(r.faction ?? "")] : []), yen(r.granted), `<b>${yen(r.spent)}</b>`, neg(r.remaining), yen(r.returned),
      ...e.categories.map((c) => yen(r.items[c])),
      SourceLink(data.sources, r.source_ids),
    ]),
  }) + notesList([
    "単位は円です。残額がマイナスの年度は、支出が交付額を上回っています（返還額は0円）。",
    ...(e.zero_categories.length ? [`${e.zero_categories.join("・")}は、いずれの年度も0円です。`] : []),
  ]);
}
