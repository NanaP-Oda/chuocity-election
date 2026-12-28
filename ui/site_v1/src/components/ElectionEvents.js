import { esc, jaDate } from "./util.js";
import { DataTable } from "./DataTable.js";

/**
 * 選挙の日程のうち、告示・投票のほかの予定（立候補予定者説明会。12/28 B43）。トップと、2027年 中央区長選挙のページで同じ形。
 * 2 つの選挙に共通の会は 1 行にまとめてある（tools/build.py の election_events）。src(e) は出典のセルの HTML
 */
export function ElectionEvents(events, src) {
  if (!events?.length) return "";
  return DataTable({
    columns: [{ label: "予定", cls: "nw" }, { label: "日時", cls: "nw" }, { label: "会場", cls: "nw" }, { label: "内容", cls: "txt" }, { label: "出典", cls: "nw" }],
    rows: events.map((e) => [esc(e.kind), `${esc(jaDate(e.date))}${e.start_time ? ` ${esc(e.start_time)}から` : ""}`, esc(e.place ?? "—"), esc(e.detail ?? ""), src(e)]),
  });
}
