import { esc, href, n, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";

/**
 * 請願の紹介議員（12/15）。議員のページの「議会での活動」の小見出し「請願」と、請願の一覧のページ（PetitionsPage）が使う。
 * 紹介議員は区議会の請願の一覧に載っていないため、会議録で紹介議員として言及されたものを出す（掲載の基準は about の method-petition）。
 * 会議録の言及（引用）と出典はバルーンに。紹介議員を取り消した記録は JSON に入らない（出さない）。
 */

/** 会議録での言及（バルーンの中の 1 行）。ev = {kind, meeting, held_on, name_in_minutes, quote, note, source_ids} */
export function EvidenceRow(sources, ev, who = "") {
  return `<span class="tip__row">${who ? `<b>${esc(who)}</b>　` : ""}${esc(ymd(ev.held_on))} ${esc(ev.meeting)}（${esc(ev.kind)}）` +
    `<span class="cell-note">${esc(ev.quote)}</span>` +
    (ev.note ? `<span class="cell-note">${esc(ev.note)}</span>` : "") +
    `<span class="cell-note">${SourceLink(sources, ev.source_ids, { label: "会議録" })}</span></span>`;
}

/** 審査の結果と議決の日（本会議があれば本会議、無ければ委員会） */
export const petitionResult = (p) => ({
  result: p.result ?? p.plenary_result ?? p.committee_result ?? null,
  date: p.decided_on ?? p.plenary_decided_on ?? p.committee_decided_on ?? null,
});

/** 議員のページの「請願」 */
export function PetitionList(data) {
  const P = data.petitions;
  if (!P) return "";
  const counts = (data.past ? ["prev", "earlier"] : ["this", "prev", "earlier"]).map((k) => {
    const c = P.counts[k];
    return `${esc(c.label)} ${c.count == null ? "—" : `${n(c.count)}件`}`;
  }).join("・");
  const list = `<a href="${href("seigan/index.html")}">請願の一覧</a>`;
  if (!P.items.length) {
    return `<p class="small">会議録で紹介議員として言及された請願はありません（${list}）。</p>`;
  }
  const table = DataTable({
    cls: "t-sm",
    columns: [{ label: "受理", cls: "nw" }, { label: "件名" }, { label: "付託委員会", cls: "nw" }, { label: "結果", cls: "nw" },
      { label: "議決の日", cls: "nw" }, { label: "根拠", cls: "nw" }],
    rows: P.items.map((p) => {
      const r = petitionResult(p);
      return [
        esc(ymd(p.received_on)),
        `${esc(p.title)}<div class="cell-note">${esc(p.no)}</div>`,
        esc(p.committee ?? "—"),
        esc(r.result ?? "—"),
        r.date ? esc(ymd(r.date)) : `<span class="muted">—</span>`,
        Tip("根拠", `<span class="tip__title">会議録での言及</span>${EvidenceRow(data.sources, p.evidence)}` +
          `<span class="tip__row">請願の件名・結果：${SourceLink(data.sources, p.source_ids)}</span>`, { wide: true }),
      ];
    }),
  });
  return `<p class="small">${counts}（${list}）${data.past ? "。請願は、平成23年5月以降に受理された分を掲載しています。" : ""}</p>${table}`;
}
