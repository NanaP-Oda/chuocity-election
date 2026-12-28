import { esc, n, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";
import { Tip, linkSourceIds } from "./Tip.js";

/**
 * 本人名義の Web・SNS を表で並べる（カードにせず、揃えた表）。
 * 列: 媒体 / アカウント / 指標 / 数（右そろえ）/ 時点
 * 本人のアカウントと判断した根拠は、アカウントの横の「根拠」のバルーンにしまう
 * 本人個人のものでないアカウント（本人の事業・会派・後援会など）は、下に並べて「本人個人のアカウントではありません」と書く（現職全員に広げた時に、事業だけでないため）。
 */
export function MediaLinks(data) {
  const row = (m) => {
    const name = m.handle || m.display_name || m.url.replace(/^https?:\/\//, "").replace(/\/$/, "");
    const why = m.verified_how ? Tip("根拠", `<span class="tip__title">本人のアカウントと判断した根拠</span>${linkSourceIds(data.sources, m.verified_how)}`) : "";
    const account = `<a href="${esc(m.url)}" target="_blank" rel="noopener">${esc(name)}</a>${why}`;
    const metric = m.metric ? esc(m.metric.label) : "";
    const num = m.metric ? n(m.metric.value) : (m.metric_note ? `<span class="muted">${esc(m.metric_note)}</span>` : "");
    const at = m.metric ? `${esc(ymd(m.metric.as_of))}${SourceLink(data.sources, m.metric.source_ids, { label: "出典" })}` : "";
    return [`${esc(m.label)}${m.personal ? "" : `<div class="cell-note">本人個人のアカウントではありません</div>`}`, account, metric, num, at];
  };
  const num = data.media.some((m) => m.metric || m.metric_note); // 数を1つも持っていない人は、媒体とアカウントだけの表に（12/28 B41）
  const cut = (r) => (num ? r : r.slice(0, 2));
  return DataTable({
    columns: cut([
      { label: "媒体", cls: "nw" }, { label: "アカウント" }, { label: "指標", cls: "nw" }, { label: "数", cls: "r nw" },
      { label: "時点", cls: "nw" },
    ]),
    rows: data.media.map((m) => cut(row(m))),
    cls: "media-table",
  });
}
