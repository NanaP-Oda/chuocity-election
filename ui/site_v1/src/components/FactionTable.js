import { esc, join, period, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";

/** 期間（短い書き方。person_json.py の term_text）。日付の幅のかっこは、途中で折り返さない */
const term = (x, current) => (x.term
  ? x.term.split(/(?=（)/).map((t) => `<span class="nw-pc">${esc(t)}</span>`).join("<wbr>")
  : period(x.start, x.end, current));

/** 出典のバルーン：期間の始まりと終わりの日・その根拠の文・出典（12/29 B49。表には短い期間だけを出す） */
const termTip = (sources, title, x, current) => Tip("出典", `<span class="tip__title">${esc(title)}</span>` +
  `<span class="tip__row">開始：${esc(ymd(x.start) || "—")}<br>終了：${current ? "現在" : esc(ymd(x.end) || "—")}</span>` +
  (x.memo ? `<span class="tip__row">${esc(x.memo)}</span>` : "") +
  join(x.source_ids.filter((id) => sources[id]), (id) => {
    const s = sources[id];
    return `<span class="tip__row"><a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${id}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(s.title)}</a><span class="cell-note">${esc(s.publisher)}${s.archive_url ? "（保存記録）" : ""}</span></span>`;
  }), { wide: true });

/** 会派の変遷（議会の中のグループ）。役職は期間つきで同じ行に。表には短い期間、日付の幅と根拠の文は出典のバルーンに */
export function FactionTable(data) {
  const roles = (rs) => join(rs, (r) => `<div class="role">${esc(r.title)} <span class="muted">${term(r, !r.end)}</span>${termTip(data.sources, `${r.title}の期間`, { ...r, memo: r.note }, !r.end)}</div>`);
  return DataTable({
    columns: [{ label: "期間" }, { label: "会派", cls: "w-name" }, { label: "役職" }, { label: "出典", cls: "nw" }],
    rows: data.factions.map((f) => [
      term(f, f.current),
      `${esc(f.name)}${f.note && f.note.length < 40 ? `<div class="cell-note">${esc(f.note)}</div>` : ""}`,
      f.roles.length ? roles(f.roles) : `<span class="muted">記録なし</span>`,
      termTip(data.sources, `${f.name}の所属の期間`, f, f.current),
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
