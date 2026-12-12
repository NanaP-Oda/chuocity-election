import { esc, join } from "./util.js";

/**
 * 表の共通部品。
 * @param {{columns: {label:string, labelHtml?:string, cls?:string}[], rows: string[][], rowClass?: (i:number)=>string,
 *          mode?: "stack"|"scroll"|"plain", cls?: string}} p
 *   rows はセルの HTML（呼ぶ側で esc 済み・SourceLink 済み）。labelHtml は見出しの HTML（バルーンを付ける時。data-label は label のまま）
 *   mode "stack"  … スマホでは1行を1枚のカードに積む（各セルに列名を出す）。文字の表向け
 *   mode "scroll" … スマホでは横にスクロール（列の多い数字の表向け）
 *   mode "plain"  … そのまま（列の少ない数字の表向け）
 */
export function DataTable({ columns, rows, rowClass = () => "", mode = "stack", cls = "" }) {
  const head = join(columns, (c) => `<th class="${esc(c.cls || "")}">${c.labelHtml ?? esc(c.label)}</th>`);
  const body = rows
    .map((r, i) => `<tr class="${esc(rowClass(i))}">${r.map((cell, j) =>
      `<td class="${esc(columns[j].cls || "")}" data-label="${esc(columns[j].label)}">${cell}</td>`).join("")}</tr>`)
    .join("\n");
  const hint = mode === "scroll" ? `<div class="tbl-hint">表は横にスクロールできます</div>` : "";
  return `${hint}<div class="tbl tbl--${mode}"><table class="${esc(cls)}"><thead><tr>${head}</tr></thead><tbody>
${body}
</tbody></table></div>`;
}
