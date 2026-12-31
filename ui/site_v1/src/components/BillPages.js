import { billNote, esc, href, join, n, ymd, notesList } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { SourceLink, UrlLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";
import { MethodLink } from "./MethodLink.js";
import { Tip } from "./Tip.js";

const BASIS_NOTE = () => `議員個人の賛否は、大半が会派の賛否等から導いた導出値です。${MethodLink("method-votes")}`;

/** 議決の年（議決の日の年。会期の名前「令和8年第…回」の年と同じ） */
export const billYear = (b) => Number(String(b.date_sort ?? "").slice(0, 4)) || null;

/**
 * 議案の賛否の一覧。year が無ければ全部（gian/index.html）、あればその年だけ（gian/y<年>.html）。
 * 絞り込みはブラウザの中で（assets/site.js）
 */
export function BillsPage({ bills: B, year = null }) {
  const list = [...B.bills].filter((b) => !year || billYear(b) === year).reverse(); // 新しい順
  const split = list.filter((b) => !b.unanimous).length;
  const sessions = [...new Map(list.map((b) => [b.session, b])).values()];   // 会期ごとに 1 つ（新しい順）
  const fromNl = sessions.filter((b) => b.from_newsletter).map((b) => ({ session: b.session, number: b.newsletter.number }));
  // 区議会だより（12/29 B48）：年のページは会期ごとの号、全部のページは号の一覧へ
  const dayori = year
    ? `区議会だより：${join(sessions.filter((b) => b.newsletter), (b, i) => `${i ? "、" : ""}<a href="${esc(b.newsletter.url)}" target="_blank" rel="noopener">${esc(b.session)}（第${b.newsletter.number}号）</a>`)}`
    : `<a href="${href("dayori/index.html")}">区議会だよりの一覧</a>`;
  const rows = list.map((b) => [
    esc(b.date_uncertain ? "会期中（日は未確認）" : ymd(b.date_sort)),
    `<a href="${href(`gian/${b.id}.html`)}">${esc(b.title)}</a><div class="cell-note">${esc(b.session ?? "")}${b.number ? `・${esc(b.number)}` : ""}</div>`,
    esc(b.result),
    b.unanimous ? `<span class="muted">全会一致</span>` : esc(b.opposed_by.join("、") || "—"),
  ]);
  const table = DataTable({
    cls: "t-bills",
    columns: [{ label: "議決の日", cls: "nw" }, { label: "議案" }, { label: "結果", cls: "nw" }, { label: "反対した会派" }],
    rows,
    rowClass: (i) => `bill-row${list[i].unanimous ? "" : " is-split"}`,
  });
  // 行ごとの絞り込みの文字（JS が読む）。DataTable は行に data 属性を付けないので、行の順の配列で渡す
  const index = list.map((b) => [b.title, b.number, b.session, b.result, ...b.opposed_by, ...(b.opposed_alias ?? [])].filter(Boolean).join(" "));
  return `<main class="wrap">
${year ? Breadcrumb("中央区議会情報", ["議案の賛否", "gian/index.html"], `${year}年`) : Breadcrumb("中央区議会情報", "議案の賛否")}
<section class="section">
  <div class="section__h"><h1>議案の賛否${year ? `（${year}年）` : ""}</h1></div>
  <p class="section__lead">本会議で議決した ${n(list.length)}件（${esc(ymd(list[list.length - 1]?.date_sort))}〜${esc(ymd(list[0]?.date_sort))}）。全会一致でなかったのは ${n(split)}件です。議案名を選択すると、会派ごとの賛否と、現職議員ごとの賛否を表示します。</p>
  <p class="cap">${BASIS_NOTE()}</p>
  <p class="cap">${dayori}</p>
  <form class="search search--inline" role="search" data-filter="bills">
    <label class="search__label" for="bq">議案名・番号・会期・会派で絞り込む</label>
    <input id="bq" class="search__input" type="search" autocomplete="off" placeholder="例：補正予算／請願／参政党">
    <label class="search__check"><input type="checkbox" id="bsplit"> 全会一致以外のみ表示</label>
    <span class="search__count" id="bcount">${n(list.length)}件</span>
  </form>
  <script type="application/json" id="bills-index">${JSON.stringify(index).replace(/</g, "\\u003c")}</script>
  ${table}
  ${notesList([
    ...B.unpublished_sessions.map((u) => `${u.name}の議決は、区議会の議決結果のページが未公開のため、掲載していません（${u.checked_on ?? ""} 時点）。`),
    billNote(fromNl),
  ])}
</section>
</main>`;
}

/** 議決の記録の出典のバルーン（どの資料のどこに何が載っているか。区議会だよりは号と面。12/29 B49） */
const recordTip = (B, b) => Tip("出典", `<span class="tip__title">議決の記録の出典</span>` + join(b.source_ids.filter((id) => B.sources[id]), (id) => {
  const s = B.sources[id], c = b.cites?.[id] ?? {};
  const note = [c.locator, c.note].filter(Boolean).join("：");
  const title = s.title.replace(/^(本会議の結果) r\d+_\w+-\d+$/, `$1（${b.session}）`);   // ページのファイル名の代わりに会期の名前
  return `<span class="tip__row"><a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${id}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(title)}</a>${note ? `<span class="cell-note">${esc(note)}</span>` : ""}</span>`;
}), { wide: true });

/** 賛否の文字。後ろの「（…）」（会派は不確定 など）は、スマホでだけ折り返す（components.css の .vnote。12/31 B52） */
const voteText = (t) => { const i = t.indexOf("（"); return i > 0 ? `<span class="nw">${esc(t.slice(0, i))}</span><span class="vnote">${esc(t.slice(i))}</span>` : esc(t); };

/** 議案1件のページ（gian/<D…>.html） */
export function BillPage({ bill: b, bills: B, members }) {
  const S = (ids, o) => SourceLink(B.sources, ids, o);
  const mem = Object.fromEntries(members.map((m) => [m.id, m]));
  const info = DataTable({
    mode: "plain", cls: "t-kv",
    columns: [{ label: "項目", cls: "nw" }, { label: "内容" }],
    rows: [
      ["議案", `${esc(b.title)}${b.number ? `<div class="cell-note">${esc(b.number)}・${esc(b.kind)}${b.submitter ? `・提出：${esc(b.submitter)}` : ""}</div>` : ""}`],
      ["会期", `${esc(b.session ?? "—")}${b.newsletter ? UrlLink(b.newsletter.url, `区議会だより 第${b.newsletter.number}号`) : ""}`],
      ["議決の日", `${esc(ymd(b.date))}${b.date_estimated ? `<span class="tag">（推定）</span>` : ""}${b.meeting ? `<div class="cell-note">${esc(b.meeting)}</div>` : ""}`],
      ["結果", `<b>${esc(b.result)}</b>${b.unanimous ? "（全会一致）" : ""}${b.ballot && b.ballot !== "通常" ? `<div class="cell-note">${esc(b.ballot)}</div>` : ""}${b.yes_count != null ? `<div class="cell-note">賛成 ${n(b.yes_count)}・反対 ${n(b.no_count)}</div>` : ""}`],
      ...(b.summary ? [["要旨", esc(b.summary)]] : []),
      ["議決の記録", `${esc(b.vote_text ?? "—")}${recordTip(B, b)}${UrlLink(b.minutes_url, "会議録")}`],
    ],
  });

  const factions = b.factions.length ? DataTable({
    mode: "plain",
    columns: [{ label: "会派（当時の名称）" }, { label: "賛否", cls: "nw" }, { label: "出典", cls: "nw" }],
    // 会派の賛否の注記（出典の書き方と当てた会派が違う時の判断など）はバルーンに
    rows: b.factions.map((f) => [`${esc(f.name)}${f.note ? Tip("注記", `<span class="tip__title">注記</span>${esc(f.note)}`, { wide: true }) : ""}`, f.choice === "反対" ? `<b>${esc(f.choice)}</b>` : esc(f.choice), S(f.source_ids)]),
    rowClass: (i) => (b.factions[i].choice === "反対" ? "is-mark" : ""),
  }) : `<p class="small">${b.unanimous ? "全会一致のため、会派ごとの賛否は掲載していません。" : "会派ごとの賛否の記録はありません。"}</p>`;

  const persons = b.persons.length ? DataTable({
    mode: "plain", cls: "t-sm",
    columns: [{ label: "議席", cls: "r nw" }, { label: "議員" }, { label: "賛否", cls: "nw" }, { label: "根拠" }],
    rows: b.persons.map((p) => [
      esc(mem[p.id]?.seat ?? "—"),
      `<a href="${href(`giin/${p.id}.html`)}">${esc(mem[p.id]?.name ?? p.id)}</a>`,
      p.display_text.startsWith("反対") ? `<b>${voteText(p.display_text)}</b>` : voteText(p.display_text),
      p.basis === "導出" ? `導出値<span class="muted">（${esc(p.derived_from ?? "")}から）</span>` : esc(p.basis),
    ]),
    rowClass: (i) => (b.persons[i].display_text.startsWith("反対") ? "is-mark" : ""),
  }) : `<p class="small">この議決の際に在職していた現職議員はいません。</p>`;

  return `<main class="wrap">
${Breadcrumb("中央区議会情報", ["議案の賛否", "gian/index.html"], b.title)}
<section class="section">
  <div class="section__h"><h1>${esc(b.title)}</h1></div>
  ${info}
  <h3>会派ごとの賛否</h3>
  ${factions}
  <h3>現職議員ごとの賛否</h3>
  <p class="cap">現職議員のうち、この議決の際に在職していなかった議員は掲載していません。${BASIS_NOTE()}</p>
  ${persons}
  ${notesList([b.from_newsletter ? `議決の記録と会派ごとの賛否は「区議会だより」第${b.newsletter.number}号の表によります。${b.summary ? "要旨は短くまとめています。" : ""}` : billNote()])}
</section>
</main>`;
}
