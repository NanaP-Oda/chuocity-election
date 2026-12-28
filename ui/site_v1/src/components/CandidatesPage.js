import { esc, href, join, jaDate, n, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { MethodLink } from "./MethodLink.js";
import { policyNone, policyTime } from "./PolicyList.js";

/**
 * 2027年の選挙の立候補予定者（senkyo2027.html。12/15）。政党が公式に発表した公認・推薦・支持と、本人がはっきり公表した表明（12/28 B41。報道は材料にしない）。
 * 区長選挙 → 区議会議員選挙の順。人はよみの五十音（政党でまとめない）。政党ごとの発表の状況は、発表が無い・確認できていない政党も載せる。
 * 現職27人の状況（議席番号順）と、いま公開している政策（現職と、現職でない予定者を同じ形で。よみの五十音）を続けて載せる。経歴などは人ごとのページ（yotei/）。
 * 出さないもの：写真・報道。出典・年齢の時点・発表どうしの書き方の違いはバルーンに。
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
      `${c.page ? `<a href="${href(c.page)}"><b>${esc(c.name)}</b></a>` : `<b>${esc(c.name)}</b>`}<div class="cell-note">${esc(c.kana)}</div>`,
      c.incumbency ? `${esc(c.incumbency)}${c.term_count ? ` ${n(c.term_count)}期` : ""}` : `<span class="muted">—</span>`,
      join(c.endorsements, (e, i) => `${i ? "<br>" : ""}${esc(e.party)} ${esc(e.kind)}`),
      c.age != null ? `${n(c.age)}歳${Tip("時点", `<span class="tip__title">年齢の時点</span>${esc(c.age_basis ?? "")}`)}` : `<span class="muted">—</span>`,
      c.occupation ? esc(c.occupation) : `<span class="muted">—</span>`,
      (() => { const d = c.endorsements.map((e) => e.announced_on).filter(Boolean).sort()[0]; return d ? esc(ymd(d)) : `<span class="muted">—</span>`; })(),
      sourcesTip(c),
    ]),
  });

  // 現職の状況：政党の発表・本人の表明（探した所はバルーン）
  const notFound = `<span class="muted">見つかっていない</span>`;
  const tipOf = (title, ids, note = "") => Tip("出典", `<span class="tip__title">${esc(title)}</span>${note ? `<span class="tip__row">${esc(note)}</span>` : ""}${join(ids, srcRow)}`, { wide: true });
  const stated = (m) => (m.intents.length
    ? join(m.intents, (i) => `<div>${esc(i.intent)}旨を表明（${esc(i.on_text || ymd(i.on))}）${tipOf("出典（本人の表明）", i.source_ids, i.note ?? "")}</div>`)
    : m.check?.result === "党の公認を本人も報告" ? `党の公認を本人も報告${tipOf("出典（本人の投稿）", m.check.source_ids)}`
      : m.check?.result === "確認していない" ? `<span class="muted">確認していない</span>` : notFound);
  const status = DataTable({
    cls: "t-sm",
    columns: [{ label: "議席", cls: "r nw" }, { label: "氏名", cls: "nw" }, { label: "政党の発表" }, { label: "本人の表明" }, { label: "探した所", cls: "nw" }],
    rows: D.status27.map((m) => [
      esc(m.seat ?? "—"), `<a href="${href(`giin/${m.id}.html`)}"><b>${esc(m.name)}</b></a>`,
      m.announced.length ? join(m.announced, (a) => `<div>${esc(a.party)} ${esc(a.kind)}${a.announced_on ? `（${esc(ymd(a.announced_on))}）` : ""}${tipOf("出典（政党の発表）", a.source_ids)}</div>`) : notFound,
      stated(m),
      m.check ? Tip("探した所", `<span class="tip__title">本人の表明を探した所（${esc(ymd(m.check.checked_on))} 確認）</span><span class="tip__row">${esc(m.check.searched)}</span>`, { wide: true }) : "",
    ]),
  });

  // いま公開している政策：現職と、現職でない予定者を同じ形で
  const nPol = D.policies.filter((p) => p.policies.length).length;
  const policies = DataTable({
    cls: "t-sm",
    columns: [{ label: "氏名", cls: "nw" }, { label: "いま公開している政策", cls: "txt" }, { label: "出典", cls: "nw" }, { label: "前の選挙の公約", cls: "nw" }],
    rows: D.policies.map((p) => {
      const ids = [...new Set(p.policies.flatMap((x) => x.source_ids))];
      return [
        `<a href="${href(p.page)}"><b>${esc(p.name)}</b></a><div class="cell-note">${p.current ? "現職の議員" : "現職でない予定者"}</div>`,
        p.policies.length
          ? `<ul class="pol">${join(p.policies, (x) => `<li><b>${esc(x.heading)}</b>：${esc(x.text)}</li>`)}</ul><div class="cell-note">${policyTime(p)}</div>`
          : policyNone(p),
        ids.length ? tipOf("出典（本人・政党の公式のページ）", ids) : `<span class="muted">—</span>`,
        p.has_pledge ? `<a href="${href(`${p.page}#pledge`)}">原文へ</a>` : `<span class="muted">—</span>`,
      ];
    }),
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
  const lead = `政党が公式に発表した公認・推薦・支持と、本人がはっきり公表した表明を掲載しています。立候補を届け出た人の一覧ではありません${e?.notice_date ? `（届出は告示日の${esc(jaDate(e.notice_date))}）` : ""}。`;
  return `<main class="wrap h2sp">
${Breadcrumb("立候補予定者")}
<section class="section">
  <div class="section__h"><h1>2027年の選挙 立候補予定者</h1></div>
  <p class="section__lead">${lead}</p>

  <h2 id="kucho">中央区長選挙</h2>
  ${join(D.mayor, (i) => `<p>今の区長（${esc(i.name)}）は、${esc(jaDate(i.on))}の区議会で、次の選挙については熟慮を重ねており、今は申し上げる状況にない旨を答弁しました（質問した議員の記録による。会議録は未公開）。${tipOf("出典（質問した議員のブログ）", i.source_ids, i.note ?? "")}</p>`)}
  ${kucho.length ? table(kucho) : `<p>政党の公式の発表は見つかっていません（政党ごとの状況は<a href="#parties">下の表</a>）。</p>`}

  <h2 id="kugi">中央区議会議員選挙<span class="count">${n(kugi.length)}人</span></h2>
  <p class="cap">政党の発表のある人です。よみの五十音順です。氏名から、その人のページへ移れます。</p>
  ${kugi.length ? table(kugi) : `<p>政党の公式の発表は見つかっていません。</p>`}

  <h2 id="genshoku">現職の議員の状況<span class="count">${n(D.status27.length)}人</span></h2>
  <p class="cap">議席番号順です。「見つかっていない」は、立候補しないという意味ではありません。</p>
  ${status}

  <h2 id="policies">いま公開している政策<span class="count">${n(D.policies.length)}人のうち${n(nPol)}人</span></h2>
  <p class="cap">現職の議員と、現職でない立候補予定者です。よみの五十音順です。本人や政党の公式のページにある政策を、短く言い直しています。正確な中身は出典をご覧ください。量の違いは、公開されている量の違いです。${MethodLink("method-policy", "掲載の基準")}</p>
  ${policies}

  <h2 id="parties">政党ごとの発表の状況</h2>
  <p class="cap">「発表は見つかっていません」は、公式の発表を確認できなかったという意味で、公認・推薦が無いという意味ではありません。政党は正式名のよみの五十音順です。</p>
  ${parties}
</section>
</main>`;
}
