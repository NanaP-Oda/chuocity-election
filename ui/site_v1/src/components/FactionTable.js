import { esc, join, period } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";

/** 会派の変遷（議会の中のグループ）。役職は期間つきで同じ行に */
export function FactionTable(data) {
  const roles = (rs) => join(rs, (r) => `<div>${esc(r.title)} <span class="muted">${period(r.start, r.end, !r.end)}</span>${SourceLink(data.sources, r.source_ids)}</div>`);
  return DataTable({
    columns: [{ label: "期間" }, { label: "会派", cls: "w-name" }, { label: "役職" }, { label: "出典", cls: "nw" }],
    rows: data.factions.map((f) => [
      period(f.start, f.end, f.current),
      `${esc(f.name)}${f.note && f.note.length < 40 ? `<div class="cell-note">${esc(f.note)}</div>` : ""}`,
      f.roles.length ? roles(f.roles) : `<span class="muted">記録なし</span>`,
      SourceLink(data.sources, f.source_ids.slice(0, 3)),
    ]),
    rowClass: (i) => (data.factions[i].current ? "is-current" : ""),
  });
}

/**
 * 党籍（政党の党員かどうか）。資料が食い違う時は、根拠・反証・補足を並べて見せる。
 * X の投稿が出典の行は、こちらの言葉の説明も出さず「X の投稿」へのリンクだけ（投稿の本文を載せない）。
 */
export function PartyTable(data) {
  return join(data.parties, (p) => {
    const head = `<p><b>${esc(p.name)}</b>　${esc(p.start ?? "")}〜　<span class="muted">${p.end ? `終わり：${esc(p.end)}` : `現在：${esc(p.status ?? "未確認")}`}・確度：${esc(p.certainty)}</span></p>`;
    // 党の役職は表にする（期間が長い文の時に、文の中に入れると崩れるため）
    const roles = p.roles.length
      ? DataTable({
        cls: "t-sm",
        columns: [{ label: "党の役職", cls: "nw" }, { label: "期間" }, { label: "出典", cls: "nw" }],
        rows: p.roles.map((r) => [esc(r.title), period(r.start, r.end, !r.end), SourceLink(data.sources, r.source_ids)]),
      }) : "";
    const facts = DataTable({
      cls: "t-sm",
      columns: [{ label: "区分", cls: "nw" }, { label: "資料の記載" }, { label: "出典", cls: "nw" }],
      rows: p.facts.map((f) => [
        esc(f.role),
        f.x_post ? `<span class="muted">本人の X の投稿（本文は掲載していません）</span>` : esc(f.text),
        SourceLink(data.sources, f.source_ids),
      ]),
    });
    return head + roles + facts;
  });
}
