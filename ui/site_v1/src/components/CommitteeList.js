import { esc, join, period, needsEst } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DerivedBadge } from "./DerivedBadge.js";
import { DataTable } from "./DataTable.js";

/** 委員会と役職（pub.committee_member）。今任期と前任期に分ける（今の議員でない人〈data.past〉は前任期だけ）。委員長・副委員長は太字 */
export function CommitteeList(data) {
  const table = (items) => DataTable({
    columns: [{ label: "委員会" }, { label: "役職", cls: "nw" }, { label: "期間" }, { label: "出典", cls: "nw" }],
    rows: items.map((m) => [
      `${esc(m.name)}<div class="cell-note">${esc(m.kind)}${m.fiscal_year ? `・${esc(m.fiscal_year)}年度` : ""}</div>`,
      m.role === "委員" ? "委員" : `<b>${esc(m.role)}</b>`,
      `${period(m.start, m.end, m.current)}${needsEst(m.estimated, m.start, m.end) ? DerivedBadge("est") : ""}`,
      SourceLink(data.sources, m.source_ids),
    ]),
    rowClass: (i) => (items[i].current ? "is-current" : ""),
  });
  const now = data.committees.filter((m) => m.this_term);
  const prev = data.committees.filter((m) => !m.this_term);
  return `${data.past ? "" : table(now)}
<p class="cap">期間の終わりは、次の委員に交代した日です。「推定」は、日付の一部を委員の選任日や会期から推定したものです。</p>
${prev.length ? `<h4>前の任期（2019〜2023）</h4>${table(prev)}` : ""}`;
}

/** 議席の番号と移り変わり（会議録の出席議員の欄から） */
export function SeatHistory(data) {
  const s = data.person.seat;
  if (s.current == null && !s.history.length) return `<p class="small">議席の記録はありません。</p>`;
  const hist = s.history.length
    ? `<p>${join(s.history, (h, i) => `${i ? " → " : ""}<span class="nw">${esc(h.seat)}番</span><span class="muted small">（${esc(h.from)}〜${esc(h.to ?? "")}）</span>`)}</p>` : "";
  return `<p>現在の議席は <b>${esc(s.current)}番</b>${SourceLink(data.sources, s.source_ids.slice(0, 1))}</p>${hist}
<p class="small">議席の変遷は、区議会の会議録の出席議員の欄と議席変更の記録によります：${SourceLink(data.sources, s.source_ids.slice(1))}</p>`;
}
