import { esc, href, join, jaDate, n, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";

/**
 * 2027年の選挙の立候補予定者（senkyo2027.html。12/15）。政党が公式に発表した公認・推薦・支持だけ（報道・SNS は材料にしない）。
 * 区長選挙 → 区議会議員選挙の順。人はよみの五十音（政党でまとめない）。政党ごとの発表の状況は、発表が無い・確認できていない政党も載せる。
 * 出さないもの：写真・生年月日・経歴・報道、どの発表にも出てこない現職の一覧。出典・年齢の時点・発表どうしの書き方の違いはバルーンに。
 * 基準日（時点）はヘッダーの 1 か所だけ（ページに日付を繰り返さない）。
 * @param {{candidates: object}} p  dist/data/candidates.json
 */
const STATUS_TEXT = { "発表は見つかっていない": "発表は見つかっていません", "確認できていない": "確認できていません" };

export function CandidatesPage({ candidates: D }) {
  const src = (id) => D.sources[id];
  const srcRow = (id) => {
    const s = src(id);
    if (!s) return "";
    const when = s.published_text || (s.published ? ymd(s.published) : "");
    return `<span class="tip__row"><a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${id}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(s.title)}</a>` +
      `<span class="cell-note">${esc(s.publisher)}${when ? `・${esc(when)}` : ""}${s.note ? `・${esc(s.note)}` : ""}</span></span>`;
  };
  const sourcesTip = (c) => {
    const ids = [...new Set(c.endorsements.flatMap((e) => e.source_ids))];
    const dates = c.endorsements.map((e) => [
      e.as_of ? `「○○現在」の記載：${ymd(e.as_of)}` : "",
      !e.as_of && e.retrieved_on ? `「○○現在」の記載なし（取得 ${ymd(e.retrieved_on)}）` : "",
    ].filter(Boolean).join("・")).filter(Boolean);
    return Tip("出典", `<span class="tip__title">出典（政党の発表）</span>` +
      (dates.length ? `<span class="tip__row">${esc(dates.join("　"))}</span>` : "") +
      (c.note ? `<span class="tip__row">${esc(c.note)}</span>` : "") + join(ids, srcRow), { wide: true });
  };

  const kugi = D.candidates.filter((c) => c.election === "区議選");
  const kucho = D.candidates.filter((c) => c.election === "区長選");
  const table = (cs) => DataTable({
    cls: "t-sm t-cand",
    columns: [{ label: "氏名" }, { label: "現新", cls: "nw" }, { label: "政党・区分", cls: "nw" }, { label: "年齢", cls: "r nw" },
      { label: "職業" }, { label: "発表日", cls: "nw" }, { label: "出典", cls: "nw" }],
    rows: cs.map((c) => [
      `${c.member_page ? `<a href="${href(`giin/${c.person_id}.html`)}"><b>${esc(c.name)}</b></a>` : `<b>${esc(c.name)}</b>`}<div class="cell-note">${esc(c.kana)}</div>`,
      c.incumbency ? `${esc(c.incumbency)}${c.term_count ? ` ${n(c.term_count)}期` : ""}` : `<span class="muted">—</span>`,
      join(c.endorsements, (e, i) => `${i ? "<br>" : ""}${esc(e.party)} ${esc(e.kind)}`),
      c.age != null ? `${n(c.age)}歳${Tip("時点", `<span class="tip__title">年齢の時点</span>${esc(c.age_basis ?? "")}`)}` : `<span class="muted">—</span>`,
      c.occupation ? esc(c.occupation) : `<span class="muted">—</span>`,
      (() => { const d = c.endorsements.map((e) => e.announced_on).filter(Boolean).sort()[0]; return d ? esc(ymd(d)) : `<span class="muted">—</span>`; })(),
      sourcesTip(c),
    ]),
  });

  const st = (x) => (x.status === "発表あり" ? `${n(x.count)}人` : esc(STATUS_TEXT[x.status] ?? x.status));
  const parties = DataTable({
    cls: "t-sm",
    columns: [{ label: "政党" }, { label: "区議会議員選挙", cls: "nw" }, { label: "区長選挙", cls: "nw" },
      { label: "確認した最新の発表", cls: "nw" }, { label: "探した所", cls: "nw" }],
    rows: D.parties.map((p) => [
      `${esc(p.name)}${p.note ? `<div class="cell-note">${esc(p.note)}</div>` : ""}`,
      st(p.kugi), st(p.kucho),
      p.latest ? esc(ymd(p.latest)) : `<span class="muted">—</span>`,
      Tip("探した所", `<span class="tip__title">探した所（${esc(p.publisher)}）</span><span class="tip__row">${esc(p.searched)}</span>` + join(p.source_ids, srcRow), { wide: true }),
    ]),
  });

  const e = D.election;
  const lead = `政党が公式に発表した公認・推薦・支持を掲載しています。立候補を届け出た人の一覧ではありません${e?.notice_date ? `（届出は告示日の${esc(jaDate(e.notice_date))}）` : ""}。`;
  return `<main class="wrap">
${Breadcrumb("立候補予定者")}
<section class="section">
  <div class="section__h"><h1>2027年の選挙 立候補予定者</h1></div>
  <p class="section__lead">${lead}</p>

  <h2 id="kucho">中央区長選挙</h2>
  ${kucho.length ? table(kucho) : `<p>政党の公式の発表は見つかっていません（政党ごとの状況は<a href="#parties">下の表</a>）。</p>`}

  <h2 id="kugi">中央区議会議員選挙<span class="count">${n(kugi.length)}人</span></h2>
  <p class="cap">よみの五十音順です。現職の議員は、氏名から議員のページへ移れます。</p>
  ${kugi.length ? table(kugi) : `<p>政党の公式の発表は見つかっていません。</p>`}

  <h2 id="parties">政党ごとの発表の状況</h2>
  <p class="cap">「発表は見つかっていません」は、公式の発表を確認できなかったという意味で、公認・推薦が無いという意味ではありません。政党は正式名のよみの五十音順です。</p>
  ${parties}
</section>
</main>`;
}
