import { esc, period, needsEst } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DerivedBadge, Unknown } from "./DerivedBadge.js";
import { DataTable } from "./DataTable.js";

/**
 * 経歴（pub.career）。時期は DB の画面用の文字のまま。時期の書かれていないものは「時期の記載なし」。
 * 終わりの記載が無くても「現在」とは書かない（修了・退任の日が書かれていないだけのことがある）。
 */
export function CareerTable(data) {
  return DataTable({
    columns: [{ label: "時期" }, { label: "種類", cls: "nw" }, { label: "内容" }, { label: "出典", cls: "nw" }],
    rows: data.career.map((c) => [
      (c.start || c.end ? `${period(c.start, c.end)}${needsEst(c.estimated, c.start, c.end) ? DerivedBadge("est") : ""}` : Unknown("時期の記載なし")),
      esc(c.kind),
      `${esc(c.title)}${c.role ? `　${esc(c.role)}` : ""}${c.note ? `<div class="cell-note">${esc(c.note)}</div>` : ""}`,
      SourceLink(data.sources, c.source_ids),
    ]),
  });
}
