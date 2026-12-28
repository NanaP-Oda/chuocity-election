import { esc, href, join, jaDate, n } from "./util.js";
import { Section, SubHead } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Unknown } from "./DerivedBadge.js";
import { SITE_NAME } from "./SiteHeader.js";
import { KIHON_FIELDS } from "./KihonPage.js";
import { ElectionEvents } from "./ElectionEvents.js";

/**
 * トップ。選挙の日程と区長選の1行（立候補予定者のページへ）・検索・議員の一覧の表・会派の構成・議案の賛否と請願へ・中央区の基本情報へ。お断りは出さない。
 * 議員の並びは議席の番号の順（五十音や数の多い順にしない。並べ方で優劣を付けないため）。
 * 告示の前なので「候補者」とは書かない。今の議員は「現職」。
 * 基準日（site.as_of。site.config.json の as_of）はヘッダー（全ページ・固定）に出すので、ここには書かない。
 */
export function TopPage({ site, members }) {
  const cfg = site.config;
  const ne = site.next_election;
  const ups = site.elections_upcoming?.length ? site.elections_upcoming : ne ? [ne] : []; // 区長選 → 区議選（12/18 B15）

  // お断りはトップに出さない（「このサイトについて」と、最初に開いた時のモーダルに集める）
  const about = `<h1 class="page-title">${esc(SITE_NAME)}</h1>
<p class="page-lead">中央区議会議員の経歴、議会での活動、選挙公約等を、出典を付けて掲載しています。</p>`;

  const sched = ups.length ? `<section class="section" id="election">
  <div class="section__h"><h2>選挙の日程</h2></div>
  ${DataTable({
    columns: [{ label: "選挙" }, { label: "告示", cls: "nw" }, { label: "投票", cls: "nw" }, { label: "定数", cls: "r nw" }, { label: "出典", cls: "nw" }],
    rows: ups.map((e) => [
      `${e.office === "区長" ? `<a href="${href("kucho/index.html")}">${esc(e.name.replace(/（.*）$/, ""))}</a>` : esc(e.name.replace(/（.*）$/, ""))}<div class="cell-note">${esc(e.status)}</div>`,
      esc(jaDate(e.notice_date)), esc(jaDate(e.vote_date)), e.seats != null ? `${n(e.seats)}人` : "—",
      `<a class="src" href="${esc(e.source.url)}" target="_blank" rel="noopener" title="${esc(e.source.title)}">${esc(e.source.publisher)}</a>`,
    ]),
  })}
  ${ElectionEvents(site.election_events, (e) => `<a class="src" href="${esc(e.source.url)}" target="_blank" rel="noopener" title="${esc(e.source.title)}">${esc(e.source.publisher)}</a>`)}
  <p>中央区長選挙は<a href="${href("kucho/index.html")}">2027年 中央区長選挙</a>と<a href="${href("kucho/ninki.html")}">今の区長の任期の記録</a>、政党が公式に発表した立候補予定者（区長選挙・区議会議員選挙）、現職の議員の状況、いま公開している政策は<a href="${href("senkyo2027.html")}">立候補予定者</a>のページに掲載しています。</p>
  <p class="small">選挙に関する正式なお知らせは、<a href="${esc(cfg.election_commission.url)}" target="_blank" rel="noopener">${esc(cfg.election_commission.label)}</a>でご確認ください。</p>
</section>` : "";

  const search = `<section class="section" id="search">
  <div class="section__h"><h2>検索</h2></div>
  <form class="search" role="search" data-search>
    <label class="search__label" for="q">議員名（ひらがな可）・会派・議案名</label>
    <input id="q" class="search__input" type="search" name="q" autocomplete="off" placeholder="例：たかはし／公明党／保育／補正予算">
  </form>
  <div class="search__out" id="search-out" aria-live="polite"></div>
  <noscript><p class="small">検索には JavaScript が必要です。下の議員の一覧と<a href="${href("gian/index.html")}">議案の賛否の一覧</a>からご覧いただけます。</p></noscript>
</section>`;

  const vac = site.vacancies ? `・<a href="${href("about.html#vacancies")}">欠員 ${n(site.vacancies)}</a>` : "";
  // スマホでも表のまま（カードに積まない）。会派の列はスマホでは名前の下に移す（語の途中で折れないように、「中央区議会」の前後でだけ折り返す）。
  // 当選回数・一般質問の見出しはスマホでは 2 行（数の列を詰めて、氏名の列に幅を回す）
  const facSp = (f) => esc(f ?? "").replace(/中央区議会/, (x, i, s) => `${i ? "<wbr>" : ""}${x}${i + x.length < s.length ? "<wbr>" : ""}`);
  const list = DataTable({
    mode: "plain", cls: "t-members",
    columns: [{ label: "議席", cls: "r nw" }, { label: "氏名" }, { label: "会派", cls: "col-faction" },
      { label: "当選回数", labelHtml: `当選<br class="br-sp">回数`, cls: "r nw" },
      { label: "年齢", cls: "r nw" }, { label: "一般質問", labelHtml: `一般<br class="br-sp">質問`, cls: "r nw" }],
    rows: members.map((m) => [
      m.seat != null ? `${esc(m.seat)}` : "—",
      `<a href="${href(`giin/${m.id}.html`)}"><b>${esc(m.name)}</b></a><div class="cell-note">${esc(m.kana)}</div><div class="cell-note sp-only keep">${facSp(m.faction)}</div>`,
      `${esc(m.faction ?? "")}${m.faction_role ? `<div class="cell-note">${esc(m.faction_role)}</div>` : ""}`,
      `${n(m.term_count)}回`,
      m.age != null ? `${n(m.age)}歳`
        : m.age_range ? (m.age_range.min === m.age_range.max ? `${n(m.age_range.min)}歳` : `${n(m.age_range.min)}〜${n(m.age_range.max)}歳`) : Unknown(),
      `${n(m.questions)}回`,
    ]),
  });

  const byFaction = {};
  for (const m of members) (byFaction[m.faction ?? "（会派なし）"] ||= []).push(m);
  const factions = DataTable({
    columns: [{ label: "会派", cls: "nw" }, { label: "人数", cls: "r nw" }, { label: "議員" }],
    rows: Object.entries(byFaction).sort((a, b) => b[1].length - a[1].length).map(([f, ms]) => [
      esc(f), `${ms.length}人`, join(ms, (m, i) => `${i ? "、" : ""}<a class="nw" href="${href(`giin/${m.id}.html`)}">${esc(m.name)}</a>`),
    ]),
  });

  const membersSec = Section({
    id: "members", title: "議員の一覧",
    leadHtml: `現職の中央区議会議員 ${members.length}人（定数 ${site.seats}${vac}）を議席番号順に掲載しています。`,
    body: list +
      `<p class="small muted">年齢は、基準日時点の満年齢を生年月日から計算したものです。生年または生年月のみ判明している場合は幅で示し、不明な場合は「未確認」としています。一般質問は本会議での回数です（2019年5月以降）。</p>` +
      SubHead("会派の構成", "会派は議会内の議員のグループであり、政党の党籍とは異なります。") + factions,
  });

  const bills = `<section class="section">
  <div class="section__h"><h2>議案への賛否</h2></div>
  <p>本会議で議決した議案ごとに、会派の賛否と、現職議員ごとの賛否を掲載しています。</p>
  <p><a href="${href("gian/index.html")}">議案の賛否の一覧へ</a></p>
  <p>区議会が受理した請願と、会議録で紹介議員として言及された議員を掲載しています。<a href="${href("seigan/index.html")}">請願の一覧へ</a></p>
</section>`;

  const kihon = `<section class="section" id="kihon">
  <div class="section__h"><h2>中央区の基本情報</h2></div>
  <p>中央区の人口、暮らし、昼夜間人口と事業所、地価、交通、施設、安全・防災、財政、投票率の統計と、施設・場所の一覧を、国・東京都・中央区等の公表資料から掲載しています。</p>
  <p>${KIHON_FIELDS.map((f) => `<a href="${href(f.path)}">${esc(f.label)}へ</a>`).join("　")}</p>
</section>`;

  return `<main class="wrap top">${about}${sched}${search}${membersSec}${bills}${kihon}</main>`;
}
