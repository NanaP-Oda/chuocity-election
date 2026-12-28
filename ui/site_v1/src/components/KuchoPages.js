import { esc, href, join, jaDate, n, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";
import { Disclosure } from "./Section.js";
import { Tip } from "./Tip.js";
import { MethodLink } from "./MethodLink.js";
import { ElectionEvents } from "./ElectionEvents.js";

/**
 * 中央区長の 3 ページ（12/18 B15）。データは dist/data/kucho.json（tools/build.py の build_kucho）。
 *   kucho/index.html  2027年 中央区長選挙（日程・立候補予定者・前回・今の区長の任期）
 *   kucho/ninki.html  今の区長の任期の記録（2期目を先に。期の切り替えは CSS だけ：.kucho-ninki:has(#kt-2:checked) など）
 *   kucho/kako.html   過去の中央区長選挙（結果。得票率は計算した値で、式は about）
 * 決まり：素の文字・揃えた表。出典はバルーン。評価・判定の言葉は付けない（「その後」は記録を並べるだけ）。
 * 生年月日・資産・政治団体は持っていない（出さない）。時点・注は about とトップの 1 か所だけ。
 */
const KINDS = ["代表質問", "一般質問", "質疑", "討論"];
const CATS = ["儀礼", "賛助", "接遇", "弔慰", "慶祝", "見舞い・餞別", "その他", "計"];
const tcls = (term) => (term ? `is-t${String(term).replace(/期目$/, "")}` : "");

function srcRow(D, id, loc = "") {
  const s = D.sources[id];
  if (!s) return "";
  const when = s.published_text || (s.published ? ymd(s.published) : "");
  return `<span class="tip__row"><a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${id}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(s.title)}</a>` +
    `<span class="cell-note">${esc(s.publisher)}${when ? `・${esc(when)}` : ""}${loc ? `・${esc(loc)}` : ""}</span></span>`;
}
/** 出典のバルーン（ids は出典 ID の並び。extra はバルーンの中の説明の HTML） */
const SrcTip = (D, ids, extra = "", label = "出典", locs = {}) =>
  Tip(label, `<span class="tip__title">出典</span>${extra}${join([...new Set(ids || [])], (id) => srcRow(D, id, locs[id]))}`, { wide: true });
const noteRow = (t) => (t ? `<span class="tip__row">${esc(t)}</span>` : "");
/** その後の記録の時期。「2023年2月（基本計画2023の策定）」の説明は記録の文にあるので外す */
const folWhen = (f) => String(f.date_text || ymd(f.date) || "").replace(/^(\d{4}年[^（]*)（.*）$/, "$1");
/** 記録の種類。種類の無い行は、所信表明か、記録の出どころ（議会の記録・区の発表） */
const folType = (f) => (f.type ? `${esc(f.type)}<div class="cell-note">${esc(f.kind)}</div>` : esc(/区長所信表明「/.test(f.what) ? "所信表明" : f.kind));
const IND = ["基準", "実績", "目標"];
/** 区の答弁の1行（次の区長選挙。12/28 B41。立候補する・しないの表明には数えない） */
const Intent = (D) => join(D.intents, (i) => `<p>今の区長（${esc(D.mayor.name)}）は、${esc(jaDate(i.on))}の区議会で、次の選挙については熟慮を重ねており、今は申し上げる状況にない旨を答弁しました（質問した議員の記録による。会議録は未公開）。${SrcTip(D, i.source_ids, noteRow(i.note))}</p>`);

const muted = `<span class="muted">—</span>`;
const yearOf = (d) => (d ? Number(String(d).slice(0, 4)) : null);
/** 円 → 「1,986億4,900万円」 */
const okuMan = (yen) => {
  const oku = Math.floor(yen / 1e8), man = Math.round((yen - oku * 1e8) / 1e4);
  return `${oku ? `${n(oku)}億` : ""}${man ? `${n(man)}万` : ""}円`;
};
const recommended = (ends) => (ends || []).filter((e) => e.kind === "推薦");

// ------------------------------------------------------------------ kucho/index.html
export function KuchoIndexPage({ kucho: D }) {
  const sched = DataTable({
    cls: "t-sm",
    columns: [{ label: "選挙" }, { label: "告示", cls: "nw" }, { label: "投票", cls: "nw" }, { label: "出典", cls: "nw" }],
    rows: D.schedule.map((e) => [
      `${esc(e.name.replace(/（.*）$/, ""))}<div class="cell-note">予定</div>`,
      e.notice_date ? esc(jaDate(e.notice_date)) : muted, e.vote_date ? esc(jaDate(e.vote_date)) : muted,
      SrcTip(D, e.source_ids),
    ]),
  });
  const cands = D.announced.length
    ? `<p>${join(D.announced, (c, i) => `${i ? "、" : ""}${esc(c.name)}`)}（詳しくは<a href="${href("senkyo2027.html#kucho")}">立候補予定者</a>のページ）</p>`
    : `<p>政党の公式の発表は見つかっていません。政党ごとの状況は<a href="${href("senkyo2027.html#parties")}">立候補予定者</a>のページに掲載しています。</p>`;
  const e23 = D.elections.find((e) => e.id === "E2023K");
  const prev = e23 ? `<p>2023年の中央区長選挙は、立候補の届出が1人で、投票は行われませんでした（無投票）。${SrcTip(D, [...e23.source_ids, ...e23.candidates.flatMap((c) => c.source_ids)])}</p>` : "";
  const terms = DataTable({
    cls: "t-sm",
    columns: [{ label: "期", cls: "nw" }, { label: "任期" }, { label: "選挙" }, { label: "出典", cls: "nw" }],
    rows: [...D.terms].reverse().map((t) => [
      esc(t.label),
      `${esc(jaDate(t.start))}〜${t.ongoing ? `<div class="cell-note">任期満了 ${esc(jaDate(t.expires))}</div>` : esc(jaDate(t.end))}`,
      `${esc(t.election_year)}年の中央区長選挙で${esc(t.result)}`,
      SrcTip(D, t.source_ids),
    ]),
  });
  return `<main class="wrap h2sp">
${Breadcrumb("区長", "2027年 中央区長選挙")}
<section class="section">
  <div class="section__h"><h1>2027年 中央区長選挙</h1></div>
  <h2 id="schedule">選挙の日程</h2>
  ${sched}
  ${ElectionEvents(D.events, (e) => SrcTip(D, [e.source_id]))}
  <h2 id="candidates">立候補予定者</h2>
  ${Intent(D)}
  ${cands}
  <h2 id="prev">前回の選挙</h2>
  ${prev}
  <h2 id="terms">今の区長の任期</h2>
  <p>${esc(D.mayor.name)}（${esc(D.mayor.kana)}）</p>
  ${terms}
  <p><a href="${href("kucho/ninki.html")}">今の区長の任期の記録へ</a>　<a href="${href("kucho/kako.html")}">過去の中央区長選挙へ</a></p>
</section>
</main>`;
}

// ------------------------------------------------------------------ kucho/ninki.html
export function KuchoNinkiPage({ kucho: D }) {
  const M = D.mayor;
  const T = [...D.terms].reverse(); // 2期目 → 1期目
  const rec = recommended(D.endorsements_2019);

  const basic = DataTable({
    mode: "plain", cls: "t-sm",
    columns: [{ label: "項目", cls: "nw" }, { label: "内容" }],
    rows: [
      ["氏名", `${esc(M.name)}<div class="cell-note">${esc(M.kana)}</div>`],
      ["就任", join(T, (t, i) => `${i ? "<br>" : ""}${esc(jaDate(t.start))}（${esc(t.label)}）`)],
      ["届出の党派", esc([...new Set(T.map((t) => t.filed_party).filter(Boolean))].join("・")) || muted],
      ...(rec.length ? [["推薦", `${esc(rec.map((e) => e.by).join("・"))}<div class="cell-note">2019年の選挙公報の記載</div>${SrcTip(D, rec.flatMap((e) => e.source_ids))}`]] : []),
      ["区のプロフィール", join(M.source_ids, (id) => (D.sources[id] ? `<a class="src" href="${esc(D.sources[id].url)}" target="_blank" rel="noopener">${esc(D.sources[id].title)}</a>` : ""))],
    ],
  });

  const switcher = `<div class="term-switch" role="radiogroup" aria-label="表示する期">
  <label><input type="radio" name="kterm" id="kt-2" checked>2期目（2023年〜）</label>
  <label><input type="radio" name="kterm" id="kt-1">1期目（2019年〜2023年）</label>
  <label><input type="radio" name="kterm" id="kt-all">全部</label>
</div>`;

  // 約束とその後（判定の列は作らない。記録を日付の順に並べるだけ）
  const termOfElection = Object.fromEntries(D.terms.map((t) => [t.election_id, t]));
  const pledges = join(D.pledges, (g) => {
    const t = termOfElection[g.election_id];
    const cap = g.election_id === "E2023K"
      ? "就任あいさつ（2023年4月27日、区のページ）で、選挙中の約束として挙げた分野です。"
      : "2019年の選挙公報の本文です。";
    const pre = g.preamble?.text
      ? `<p class="pledge-pre">前文：${esc(g.preamble.text)}${SrcTip(D, g.preamble.source_ids)}</p>` : "";
    // 約束ごとに、記録の表（日付の順）と、区の計画などの指標（基準・実績・目標を並べるだけ。判定・差は出さない。12/28 B41）
    const table = join(g.items, (it) => {
      const rec = it.followups.length ? DataTable({
        cls: "t-sm t-fol",
        columns: [{ label: "時期", cls: "wr" }, { label: "種類", cls: "nw" }, { label: "その後の記録", cls: "txt" }, { label: "出典", cls: "nw" }],
        rows: it.followups.map((f) => [
          folWhen(f).length <= 8 ? `<span class="nw">${esc(folWhen(f))}</span>` : esc(folWhen(f)), folType(f),
          `${esc(f.what)}${f.basis === "推定" ? `<div class="cell-note">約束とのつながりは推定です</div>` : ""}${f.self_assessment ? `<div class="cell-note">区の自己評価：「${esc(f.self_assessment)}」</div>` : ""}`,
          SrcTip(D, f.source_ids, noteRow(f.note), "出典", f.locators),
        ]),
      }) : `<p>${muted}</p>`;
      const ind = it.indicators?.length ? Disclosure(`区の計画などの指標（${n(it.indicators.length)}件）`, DataTable({
        cls: "t-sm t-ind",
        columns: [{ label: "指標", cls: "txt" }, ...IND.map((k) => ({ label: k, cls: "wr" })), { label: "出典", cls: "nw" }],
        rows: it.indicators.map((x) => [
          `${esc(x.name)}${x.plan ? `<div class="cell-note">${esc(x.plan)}</div>` : ""}`,
          ...IND.map((k) => join(x.values.filter((v) => v.kind === k), (v) => `<div><span class="muted">${esc(v.time)}</span> <span${v.value.length <= 12 ? ` class="nw"` : ""}>${esc(v.value)}</span></div>`) || muted),
          SrcTip(D, x.source_ids, noteRow(x.note), "出典", x.locators),
        ]),
      })) : "";
      return `<h4>約束：${it.text ? `「${esc(it.text)}」${SrcTip(D, it.source_ids)}` : SrcTip(D, it.source_ids, "", "原文は出典で")}</h4>${rec}${ind}`;
    });
    return `<div class="${tcls(t?.label)}"><h3>${esc(t?.label ?? "")}（${esc(t?.election_year ?? "")}年の約束）</h3>
  <p class="cap">${esc(cap)}</p>${pre}${table}</div>`;
  });

  const stm = DataTable({
    cls: "t-sm",
    columns: [{ label: "日付", cls: "nw" }, { label: "定例会" }, { label: "一般会計の当初予算" }, { label: "新規事業", cls: "r nw" },
      { label: "充実事業", cls: "r nw" }, { label: "前年度比" }, { label: "本文", cls: "nw" }],
    rows: D.statements.map((s) => [
      esc(ymd(s.held_on)), esc(s.title.replace(/\s*区長所信表明$/, "")),
      s.budget_text ? `${esc(s.budget_text)}${s.budget_yen ? `<div class="cell-note">${okuMan(s.budget_yen)}</div>` : ""}` : muted,
      s.new != null ? `${n(s.new)}` : muted, s.enhanced != null ? `${n(s.enhanced)}` : muted,
      s.change_text ? esc(s.change_text) : muted,
      [s.minutes_url && `<a class="src" href="${esc(s.minutes_url)}" target="_blank" rel="noopener">会議録</a>`,
        s.page_url && `<a class="src" href="${esc(s.page_url)}" target="_blank" rel="noopener">区のページ</a>`].filter(Boolean).join(" "),
    ]),
    rowClass: (i) => tcls(D.statements[i].term),
  });

  // 議会での答弁（区長本人の発言のある質疑の数。年 × 種類）
  const cnt = new Map();
  for (const s of D.speeches) {
    const k = `${yearOf(s.date)}|${s.term}`;
    if (!cnt.has(k)) cnt.set(k, { year: yearOf(s.date), term: s.term, by: {} });
    const c = cnt.get(k);
    c.by[s.kind] = (c.by[s.kind] || 0) + 1;
  }
  const cntRows = [...cnt.values()].sort((a, b) => b.year - a.year || (a.term < b.term ? 1 : -1));
  const kinds = KINDS.filter((k) => D.speeches.some((s) => s.kind === k));
  const remarkCount = DataTable({
    mode: "plain", cls: "t-sm t-num",
    columns: [{ label: "年", cls: "nw" }, ...kinds.map((k) => ({ label: k, cls: "r nw" })), { label: "計", cls: "r nw" }],
    rows: cntRows.map((c) => [`${c.year}年<div class="cell-note">${esc(c.term)}</div>`, ...kinds.map((k) => n(c.by[k] || 0)),
      n(Object.values(c.by).reduce((a, b) => a + b, 0))]),
    rowClass: (i) => tcls(cntRows[i].term),
  });
  const remarkList = DataTable({
    cls: "t-sm",
    columns: [{ label: "日付", cls: "nw" }, { label: "会議" }, { label: "種類", cls: "nw" }, { label: "質問した議員" },
      { label: "区長の発言", cls: "r nw" }, { label: "会議録", cls: "nw" }],
    rows: D.speeches.map((s) => [
      esc(ymd(s.date)), esc(s.meeting), esc(s.kind),
      s.asker ? (s.asker_page ? `<a href="${href(`giin/${s.asker_id}.html`)}">${esc(s.asker)}</a>` : esc(s.asker)) : muted,
      `${n(s.remarks)}回`,
      s.url ? `<a class="src" href="${esc(s.url)}" target="_blank" rel="noopener">会議録</a>` : muted,
    ]),
    rowClass: (i) => tcls(D.speeches[i].term),
  });

  // 区長が出した議案
  const billYears = DataTable({
    mode: "plain", cls: "t-sm t-num",
    columns: [{ label: "年", cls: "nw" }, { label: "出した議案", cls: "r nw" }, { label: "全会一致", cls: "r nw" }, { label: "全会一致でなかった", cls: "r nw" }],
    rows: D.bill_years.map((y) => [`${y.year}年<div class="cell-note">${esc(y.term)}</div>`, n(y.bills), n(y.unanimous), n(y.divided)]),
    rowClass: (i) => tcls(D.bill_years[i].term),
  });
  const divided = DataTable({
    cls: "t-sm",
    columns: [{ label: "議決の日", cls: "nw" }, { label: "議案" }, { label: "結果", cls: "nw" }, { label: "反対した会派" }],
    rows: D.divided.map((d) => [
      esc(d.date ?? ""), `<a href="${href(`gian/${d.id}.html`)}">${esc(d.title)}</a>${d.number ? `<div class="cell-note">${esc(d.number)}</div>` : ""}`,
      esc(d.result ?? ""), d.opposed_by.length ? esc(d.opposed_by.join("、")) : muted,
    ]),
    rowClass: (i) => tcls(D.divided[i].term),
  });

  // 交際費（区の集計表の値）
  const expense = DataTable({
    mode: "scroll", cls: "t-sm t-num",
    columns: [{ label: "年度", cls: "nw" }, ...CATS.map((c) => ({ label: c, cls: "r nw" })), { label: "出典", cls: "nw" }],
    rows: D.expenses.map((y) => [
      `${y.fy}年度`,
      ...CATS.map((c) => (y.cats[c] ? `${n(y.cats[c].count)}件<div class="cell-note">${n(y.cats[c].yen)}円</div>` : muted)),
      SrcTip(D, y.source_ids, `<span class="tip__row">${esc(y.period_text)}</span>`),
    ]),
    rowClass: (i) => tcls(D.expenses[i].term),
  });

  const trips = D.trips.length ? DataTable({
    cls: "t-sm",
    columns: [{ label: "日程", cls: "nw" }, { label: "行き先" }, { label: "目的" }, { label: "出典", cls: "nw" }],
    rows: D.trips.map((t) => [`${esc(ymd(t.start))}〜${esc(ymd(t.end))}`, esc(t.destination), esc(t.purpose), SrcTip(D, t.source_ids)]),
    rowClass: (i) => tcls(D.trips[i].term),
  }) : "";

  const remarksTotal = D.speeches.length;
  return `<main class="wrap h2sp kucho-ninki">
${Breadcrumb(["区長", "kucho/index.html"], "今の区長の任期の記録")}
<section class="section">
  <div class="section__h"><h1>今の区長の任期の記録</h1></div>
  <h2 id="basic">基本</h2>
  ${basic}
  ${switcher}

  <h2 id="pledges">約束とその後</h2>
  <p class="cap">その後の記録は、議会の会議録と、区の計画・予算・行政評価の記載を日付の順に並べたものです。約束と区の事業のつながりは本サイトが付けたもので、推定を含みます。「区の自己評価」は区の行政評価の文書の言葉で、本サイトの評価ではありません。${MethodLink("method-kucho", "約束の範囲と記録の選び方")}</p>
  ${pledges}

  <h2 id="statements">所信表明</h2>
  ${stm}
  <p class="small">予算の推移は<a href="${href("kihon/zaisei.html")}">財政</a>のページにも掲載しています。</p>

  <h2 id="remarks">議会での答弁<span class="count">${n(remarksTotal)}件</span></h2>
  <p class="cap">区長本人が答弁した質疑の数です。${MethodLink("method-kucho", "数え方")}</p>
  ${remarkCount}
  ${Disclosure(`質疑の一覧（${n(remarksTotal)}件）`, remarkList)}

  <h2 id="bills">区長が出した議案と議会の賛否<span class="count">${n(D.bills_total)}件</span></h2>
  ${billYears}
  ${Disclosure(`全会一致でなかった議決の一覧（${n(D.divided.length)}件）`, divided)}

  <h2 id="expenses">区長交際費</h2>
  <p class="cap">区の集計表の件数と金額です。</p>
  ${expense}
  ${trips ? `<h2 id="trips">海外出張</h2>\n  ${trips}` : ""}
</section>
</main>`;
}

// ------------------------------------------------------------------ kucho/kako.html
export function KuchoKakoPage({ kucho: D }) {
  const done = D.elections.filter((e) => e.status === "終了");
  const body = join(done, (e) => {
    const y = yearOf(e.vote_date);
    const hasAge = e.candidates.some((c) => c.age != null);
    const hasVotes = e.candidates.some((c) => c.votes != null);
    const table = DataTable({
      cls: "t-sm",
      columns: [{ label: "候補者" }, { label: "党派", cls: "nw" }, { label: "新現", cls: "nw" },
        ...(hasAge ? [{ label: "年齢", cls: "r nw" }] : []),
        ...(hasVotes ? [{ label: "得票", cls: "r nw" }, { label: "得票率", cls: "r nw" }] : []),
        { label: "当落", cls: "nw" }, { label: "出典", cls: "nw" }],
      rows: e.candidates.map((c) => {
        const rec = recommended(c.endorsements);
        return [
          `${c.is_mayor ? `<a href="${href("kucho/ninki.html")}"><b>${esc(c.name)}</b></a>` : `<b>${esc(c.name)}</b>`}` +
            (rec.length ? `<div class="cell-note">${esc(rec.map((x) => x.by).join("・"))} 推薦（公報の記載）</div>` : ""),
          esc(c.party ?? ""), esc(c.incumbency ?? ""),
          ...(hasAge ? [c.age != null ? `${n(c.age)}歳` : muted] : []),
          ...(hasVotes ? [c.votes != null ? n(c.votes) : muted, c.share != null ? `${c.share.toFixed(2)}%` : muted] : []),
          esc(c.result ?? ""),
          SrcTip(D, [...c.source_ids, ...rec.flatMap((x) => x.source_ids)]),
        ];
      }),
    });
    const stats = [
      e.electorate != null && `有権者数 ${n(e.electorate)}人`, e.voters != null && `投票者数 ${n(e.voters)}人`,
      e.turnout != null && `投票率 ${e.turnout.toFixed(2)}%`, e.valid != null && `有効投票 ${n(e.valid)}票`,
      e.invalid != null && `無効投票 ${n(e.invalid)}票`,
    ].filter(Boolean);
    return `<h2 id="e${y}">${y}年 中央区長選挙<span class="count">${esc(jaDate(e.vote_date))}</span></h2>
  ${e.uncontested ? `<p>立候補の届出が1人で、投票は行われませんでした（無投票）。</p>` : ""}
  ${table}
  ${stats.length ? `<p class="small">${esc(stats.join("・"))}${SrcTip(D, e.source_ids)}</p>` : ""}`;
  });
  return `<main class="wrap h2sp">
${Breadcrumb(["区長", "kucho/index.html"], "過去の中央区長選挙")}
<section class="section">
  <div class="section__h"><h1>過去の中央区長選挙</h1></div>
  <p class="cap">新しい順です。得票率は計算した値です。${MethodLink("method-kucho", "式")}</p>
  ${body}
</section>
</main>`;
}
