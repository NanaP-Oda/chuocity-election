import { esc, join, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";

/** 議会による処分（懲罰など）。議決の記録をそのまま出し、理由は出典ごとに分けて並べる */
export function SanctionList(data) {
  if (!data.sanctions.length) return `<p class="small">記録はありません。</p>`;
  return join(data.sanctions, (s) => `<p><b>${esc(ymd(s.date))}　${esc(s.kind)}</b>${s.kind_detail ? `（${esc(s.kind_detail)}）` : ""}</p>
<p class="small">議決の記録：${esc(s.vote_text ?? "")}${SourceLink(data.sources, s.decision_source_ids)}</p>
<p class="small">理由（本サイトによる要約）：${esc(s.reason)}</p>
${DataTable({
  cls: "t-sm",
  columns: [{ label: "区分", cls: "nw" }, { label: "資料の記載" }, { label: "出典", cls: "nw" }],
  rows: s.sources.map((f) => [esc(f.role), f.note ? esc(f.note) : `<span class="muted">—</span>`, SourceLink(data.sources, f.source_ids)]),
})}`);
}
