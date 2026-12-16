import { esc, join, n, jaDate, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, srcName, SourcesTip, Head } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 投票率（kihon/senkyo.html。選挙ごとの投票率・男女別と年代別・投票区別・23区・選挙人名簿登録者数・投票区と投票所）。
 * データは dist/data/kihon/senkyo.json（tools/kihon_senkyo.py。pub.v_stat_value の分野「投票率」、区議会議員選挙は pub.election、
 * 投票所は pub.v_facility）。候補者の得票は扱わない（データにも入れていない）。
 * 人口・暮らしのページと同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、長い表は直近の分＋開閉、
 * 差・割合・順位・地域の計など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料を書く（CalcHead）。
 * 解釈・評価の言葉は書かない（数と比較だけ）。
 */
const CHUO = "13102", KUBU = "13100";
const ALL = "全年齢";
const AGES = ["10歳代", "20歳代", "30歳代", "40歳代", "50歳代", "60歳代", "70歳以上"];
const KUGI = "中央区議会議員選挙";
const KUCHO = "中央区長選挙";
const TOCHIJI = "東京都知事選挙", TOGI = "東京都議会議員選挙";
const SHU = "衆議院議員選挙（小選挙区）", SHU_P = "衆議院議員選挙（比例代表）", SHINSA = "最高裁判所裁判官国民審査";
const SAN = "参議院議員選挙（東京都選挙区）", SAN_P = "参議院議員選挙（比例代表）";
const UNI_GI = "区市町村議会議員選挙（統一地方選挙の分）", UNI_CHO = "区市町村長選挙（統一地方選挙の分）";
const MEIBO = "選挙人名簿登録者数";

const rate = (v) => (v == null ? "—" : pct(v, 2));
const r2 = (v) => Math.round(v * 100) / 100;
const point = (v) => (v == null ? "—" : `${v > 0 ? "+" : v < 0 ? "−" : ""}${Math.abs(v).toFixed(2)}ポイント`);
const signedN = (v) => (v == null ? "—" : v > 0 ? `+${n(v)}` : v < 0 ? `−${n(-v)}` : "0");
const chartPct = (v) => (Number.isInteger(v) ? `${v}%` : pct(v, 2));
const RANK = "同じ値は同じ順位";
/** 列の見出し：選挙の名前（正式の名前のまま）／（区分）／執行日 の 3 行。区分と執行日は小さい字。列の幅を選挙の名前の幅に収める */
const elecHead = (stat, asOf) => {
  const m = stat.match(/^(.+?)(（[^（）]+）)$/);
  return { label: `${stat} ${jaDate(asOf)}`,
    labelHtml: `${esc(m ? m[1] : stat)}${m ? `<div class="cell-note">${esc(m[2])}</div>` : ""}<div class="cell-note">${esc(jaDate(asOf))}</div>` };
};
/** 投票区の名前「第12投票区（日本橋中学校・浜町校舎）」→ 番号と投票所。在外選挙人は番号 99 */
const precinct = (area) => {
  const m = area.match(/^第(\d+)投票区（(.*)）$/);
  // 「日本橋中学校・浜町校舎」は出典（投票結果）の書き方「日本橋中学校（浜町校舎）」にそろえる
  return m ? { no: +m[1], place: m[2].replace(/・(浜町校舎)$/, "（$1）") } : { no: 99, place: "" };
};

export function SenkyoPage({ data }) {
  const S = data.sources;
  const V = data.values.map((v) => ({ ...v, year: +v.as_of.slice(0, 4) }));
  const KG = data.kugi.map((e) => ({ ...e, year: +e.as_of.slice(0, 4) }));
  const find = (stat, asOf, m, { lvl = "区", area = "中央区", cat = "総数", age = ALL } = {}) =>
    V.find((v) => v.stat === stat && v.as_of === asOf && v.m === m && v.lvl === lvl && v.area === area && v.cat === cat && v.age === age);
  const val = (...a) => find(...a)?.v;
  /** 材料の表の名前（計算した値の式に書く）。出典の題名から、ファイルの形式・長い括弧書きを外したもの */
  const tname = (v) => srcName(S, v).replace(/（(?:PDF|XLSX|CSV)）$/, "").replace(/（オープンデータ[^）]*）/, "").replace(/\s*＜確定＞/, "").replace(/（[^）]*p\.\d+）$/, "").replace(/[　\s]+/g, " ").trim();
  const names = (vs) => [...new Set(vs.filter(Boolean).map(tname))].join("、");
  const dates = (stat, lvl = "区", area = "中央区") =>
    [...new Set(V.filter((v) => v.stat === stat && v.lvl === lvl && v.area === area && v.m === "投票率").map((v) => v.as_of))].sort();

  /** 長い表（9 行以上）：新しい方から、執行日（同じ日の行はまとめて）ごとに 5 行以上になるまでを見せ、全部は開閉の中に */
  const cutTable = (cfg, keys) => {
    const order = [...new Set(keys)];
    const shown = new Set();
    let count = 0;
    for (const k of order) {
      if (count >= 5) break;
      shown.add(k);
      count += keys.filter((x) => x === k).length;
    }
    if (cfg.rows.length <= 8 || shown.size === order.length) return DataTable(cfg);
    return DataTable({ ...cfg, rows: cfg.rows.filter((_, i) => shown.has(keys[i])) }) +
      Disclosure(`全${cfg.rows.length}件の表を開く`, DataTable(cfg), { cls: "kihon-more" });
  };

  // ======================================================== 1. 選挙ごとの投票率
  /** 選挙ごとの行：中央区の当日有権者数・投票者数・投票率と、東京都の投票率 */
  const elecRow = (stat, asOf, tokyoStat = stat) => {
    const c = (m) => find(stat, asOf, m);
    const t = find(tokyoStat, asOf, "投票率", { lvl: "都", area: "東京都" });
    return { stat, asOf, el: c("当日有権者数"), vo: c("投票者数"), rate: c("投票率"), tokyo: t };
  };
  const kugiRow = (e) => ({
    stat: KUGI, asOf: e.as_of, el: { v: e.electorate, s: e.s, year: e.year }, vo: { v: e.voters, s: e.s, year: e.year },
    rate: { v: e.turnout, s: e.s, year: e.year }, tokyo: find(UNI_GI, e.as_of, "投票率", { lvl: "都", area: "東京都" }),
  });
  const unc = (stat, asOf) => data.uncontested.find((u) => u.stat === stat && u.as_of === asOf);
  /** 当日有権者数の値に、出典どうしの食い違いの説明（2015年の区長選挙）があればバルーンを付ける */
  const elCell = (x) => {
    const note = x?.note ?? "";
    const tot = [...note.matchAll(/計 ([\d,]+) 人/g)].map((m) => m[1]);
    const nenkan = note.match(/中央区政年鑑（[^）]+）/)?.[0];
    return n(x?.v) + (tot.length === 2 && nenkan
      ? Tip("説明", `この値は、年代別投票状況の表の合計です。中央区選挙管理委員会の投票結果（区議会議員選挙の行の出典）と${esc(nenkan)}の「各選挙投票状況」では${esc(tot[1])}人です。`, { wide: true }) : "");
  };
  const diffOf = (r) => (r.rate?.v != null && r.tokyo?.v != null ? r2(r.rate.v - r.tokyo.v) : null);
  const elecTable = (rows, tokyoHead) => {
    const chuoNames = names(rows.map((r) => r.rate)), tokyoNames = names(rows.map((r) => r.tokyo));
    return cutTable({
      mode: "scroll", cls: "t-num",
      columns: [{ label: "執行日" }, { label: "選挙", cls: "l" }, { label: "当日有権者数" }, { label: "投票者数" }, { label: "投票率" },
        tokyoHead,
        CalcHead("東京都との差", `東京都との差＝中央区の投票率 − 東京都の投票率（同じ選挙の値。中央区は${chuoNames}、東京都は${tokyoNames}の値。単位はポイント）`)],
      rows: rows.map((r) => {
        const u = unc(r.stat, r.asOf);
        return [esc(jaDate(r.asOf)), esc(r.stat),
          u ? "—" : elCell(r.el), u ? "—" : n(r.vo?.v),
          u ? `無投票${Tip("説明", "立候補者が1名であったため、投票は行われていません。", { wide: true })}` : rate(r.rate?.v),
          rate(r.tokyo?.v), point(u ? null : diffOf(r))];
      }),
    }, rows.map((r) => r.asOf));
  };
  const byNew = (a, b) => (a.asOf < b.asOf ? 1 : a.asOf > b.asOf ? -1 : 0);

  // 1-1. 中央区議会議員選挙と中央区長選挙
  const kuchoDates = [...new Set([...dates(KUCHO), ...data.uncontested.filter((u) => u.stat === KUCHO).map((u) => u.as_of)])];
  const localRows = [...KG.map(kugiRow), ...kuchoDates.map((d) => ({ ...elecRow(KUCHO, d, UNI_CHO), stat: KUCHO }))]
    .sort((a, b) => byNew(a, b) || (a.stat === KUGI ? -1 : 1));
  const uniGi = V.filter((v) => v.stat === UNI_GI), uniCho = V.filter((v) => v.stat === UNI_CHO);
  const localChart = LineChart({
    label: `中央区議会議員選挙・中央区長選挙の投票率の推移（${KG[0].year}年〜${KG[KG.length - 1].year}年）`, fmt: chartPct,
    series: [
      { name: "中央区議会議員選挙", color: SERIES[0], pts: KG.map((e) => ({ x: e.year, y: e.turnout })) },
      { name: "中央区長選挙", color: SERIES[1], pts: dates(KUCHO).map((d) => ({ x: +d.slice(0, 4), y: val(KUCHO, d, "投票率") })) },
      { name: "都内の区市町村議会議員選挙（統一地方選挙の分）", color: SERIES[2], dash: true,
        pts: uniGi.map((v) => ({ x: v.year, y: v.v })).sort((a, b) => a.x - b.x) },
    ],
  });
  const uniTip = "統一地方選挙の区市町村議会議員選挙・区市町村長選挙の行は、東京都選挙管理委員会の表「区市町村議会議員選挙投票率（統一分）」「区市町村長選挙投票率（統一分）」の値です。"
    + "表の名前から、統一地方選挙の日に選挙が行われた都内の区市町村の値と考えられますが、出典に説明はなく、都内すべての区市町村の計であるかは確認できていません。";
  const localTable = elecTable(localRows, head("東京都の投票率", uniTip));
  const NENKAN = Object.keys(S).find((id) => /r8-03\.pdf$/.test(S[id].url));
  const localSrc = [...localRows.flatMap((r) => [r.el, r.rate, r.tokyo]), ...data.uncontested.map((u) => ({ s: u.s, year: +u.as_of.slice(0, 4) })),
    ...(NENKAN && localRows.some((r) => /中央区政年鑑/.test(r.el?.note ?? "")) ? [{ s: NENKAN, year: 2026 }] : [])].filter(Boolean);

  // 1-2. 東京都知事選挙と東京都議会議員選挙
  const metroRows = [TOCHIJI, TOGI].flatMap((st) => dates(st).map((d) => elecRow(st, d))).sort(byNew);
  const metroChart = LineChart({
    label: `中央区の東京都知事選挙・東京都議会議員選挙の投票率の推移`, fmt: chartPct,
    series: [TOCHIJI, TOGI].map((st, i) => ({ name: st, color: SERIES[i], pts: dates(st).map((d) => ({ x: +d.slice(0, 4), y: val(st, d, "投票率") })) })),
  });
  const metroTable = elecTable(metroRows, { label: "東京都の投票率" });

  // 1-3. 衆議院議員選挙と参議院議員選挙（比例代表・国民審査は同じ日の別の行）
  const ORDER = [SHU, SHU_P, SHINSA, SAN, SAN_P];
  const natRows = ORDER.flatMap((st) => dates(st).map((d) => elecRow(st, d)))
    .sort((a, b) => byNew(a, b) || ORDER.indexOf(a.stat) - ORDER.indexOf(b.stat));
  const natChart = LineChart({
    label: `中央区の衆議院議員選挙（小選挙区）・参議院議員選挙（東京都選挙区）の投票率の推移`, fmt: chartPct,
    series: [SHU, SAN].map((st, i) => ({ name: st, color: SERIES[i], pts: dates(st).map((d) => ({ x: +d.slice(0, 4), y: val(st, d, "投票率") })) })),
  });
  const natTable = elecTable(natRows, head("東京都の投票率", "東京都の投票率は、衆議院議員選挙は小選挙区、参議院議員選挙は東京都選挙区の値です。比例代表と最高裁判所裁判官国民審査の東京都の値は掲載していません。"));
  const span = (rows) => `${jaDate(rows[rows.length - 1].asOf)}〜${jaDate(rows[0].asOf)}執行`;

  const s1 = Section({
    id: "kekka", title: "選挙ごとの投票率",
    body: Head("中央区議会議員選挙と中央区長選挙", `${span(localRows)}。いずれも統一地方選挙`, SourcesTip(S, localSrc)) + localChart + localTable +
      Head("東京都知事選挙と東京都議会議員選挙", `${span(metroRows)}`, SourcesTip(S, metroRows.flatMap((r) => [r.rate, r.el, r.tokyo]).filter(Boolean))) +
      metroChart + metroTable +
      Head("衆議院議員選挙と参議院議員選挙", `${span(natRows)}。比例代表と最高裁判所裁判官国民審査は同じ日の別の行`, SourcesTip(S, natRows.flatMap((r) => [r.rate, r.el, r.tokyo]).filter(Boolean))) +
      natChart + natTable,
  });

  // ======================================================== 2. 男女別・年代別の投票率
  const ageV = V.filter((v) => v.lvl === "区" && v.area === "中央区" && v.cat === "総数" && v.age !== ALL);
  const ageElecs = [...new Map(ageV.filter((v) => v.m === "投票率").map((v) => [`${v.as_of}|${v.stat}`, { stat: v.stat, asOf: v.as_of }])).values()]
    .sort((a, b) => byNew(a, b) || ORDER.indexOf(a.stat) - ORDER.indexOf(b.stat));
  const ageTable = cutTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "執行日" }, { label: "選挙", cls: "l" }, ...AGES.map((a) => ({ label: a })), { label: "全年齢" }],
    rows: ageElecs.map((e) => [esc(jaDate(e.asOf)), esc(e.stat), ...AGES.map((a) => rate(val(e.stat, e.asOf, "投票率", { age: a }))),
      rate(val(e.stat, e.asOf, "投票率"))]),
  }, ageElecs.map((e) => e.asOf));
  const ageSrc = ageV.concat(ageElecs.map((e) => find(e.stat, e.asOf, "投票率")));

  const L = ageElecs[0];
  const lv = (m, age = ALL) => val(L.stat, L.asOf, m, { age });
  const ageChart = BarChartH({
    label: `中央区の年代別の投票率（${jaDate(L.asOf)}執行 ${L.stat}）`, fmt: (v) => pct(v, 2),
    rows: [...AGES.map((a) => ({ name: a, v: lv("投票率", a), mark: true })), { name: "全年齢", v: lv("投票率"), ref: true }],
  });
  const lName = tname(find(L.stat, L.asOf, "投票者数"));
  const share = (a, b) => (a == null || !b ? "—" : pct((a / b) * 100, 1));
  const ageDetail = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "年代" },
      CalcHead("当日有権者数", `下段の割合＝その年代の当日有権者数 ÷ 全年齢の当日有権者数 × 100（いずれも${lName}、${jaDate(L.asOf)}執行 ${L.stat}。小数第2位を四捨五入）`),
      CalcHead("投票者数", `下段の割合＝その年代の投票者数 ÷ 全年齢の投票者数 × 100（いずれも${lName}、${jaDate(L.asOf)}執行 ${L.stat}。小数第2位を四捨五入）`),
      { label: "投票率" }],
    rows: [...AGES, ALL].map((a) => [a,
      `${n(lv("当日有権者数", a))}${a === ALL ? "" : `<div class="cell-note">${share(lv("当日有権者数", a), lv("当日有権者数"))}</div>`}`,
      `${n(lv("投票者数", a))}${a === ALL ? "" : `<div class="cell-note">${share(lv("投票者数", a), lv("投票者数"))}</div>`}`,
      rate(lv("投票率", a))]),
    rowClass: (i) => (i === AGES.length ? "is-total" : ""),
  });

  const sexV = V.filter((v) => v.lvl === "区" && v.area === "中央区" && v.age === ALL && v.m === "投票率" && (v.cat === "男" || v.cat === "女"));
  const sexElecs = [...new Map(sexV.map((v) => [`${v.as_of}|${v.stat}`, { stat: v.stat, asOf: v.as_of }])).values()]
    .sort((a, b) => byNew(a, b) || ORDER.indexOf(a.stat) - ORDER.indexOf(b.stat));
  const sx = (e, cat) => val(e.stat, e.asOf, "投票率", { cat });
  const sexTable = cutTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "執行日" }, { label: "選挙", cls: "l" }, { label: "男" }, { label: "女" }, { label: "総数" },
      CalcHead("女と男の差", `女と男の差＝女の投票率 − 男の投票率（同じ選挙の値。${names(sexV)}の値。単位はポイント）`)],
    rows: sexElecs.map((e) => [esc(jaDate(e.asOf)), esc(e.stat), rate(sx(e, "男")), rate(sx(e, "女")), rate(sx(e, "総数")),
      point(sx(e, "男") != null && sx(e, "女") != null ? r2(sx(e, "女") - sx(e, "男")) : null)]),
  }, sexElecs.map((e) => e.asOf));

  const s2 = Section({
    id: "nendai", title: "男女別・年代別の投票率",
    body: Head("年代別の投票率", `${span(ageElecs)}（10歳代の値のある選挙）`, SourcesTip(S, ageSrc)) + ageTable +
      Head(`年代別の当日有権者数と投票者数（${jaDate(L.asOf)}執行 ${L.stat}）`, "直近の選挙。棒は年代別の投票率",
        SourcesTip(S, ageV.filter((v) => v.stat === L.stat && v.as_of === L.asOf))) + ageChart + ageDetail +
      Head("男女別の投票率", `${span(sexElecs)}`, SourcesTip(S, sexV)) + sexTable,
  });

  // ======================================================== 3. 投票区別の投票率（2024年以降の投票区）
  const FROM = "2024-07-01";   // 投票区の番号と区域が改められた後の最初の選挙（2024年7月7日の東京都知事選挙）から
  const pv = V.filter((v) => v.lvl === "投票区" && v.stat !== MEIBO && v.as_of >= FROM);
  const pElecs = [...new Map(pv.map((v) => [v.as_of, { stat: v.stat, asOf: v.as_of }])).values()].sort(byNew);
  const pAll = V.filter((v) => v.lvl === "投票区" && v.stat !== MEIBO);
  const pFirst = [...new Set(pAll.map((v) => v.as_of))].sort()[0];
  const nos = [...new Set(pv.map((v) => precinct(v.area).no))].sort((a, b) => a - b);
  const pGet = (e, no, m) => pv.find((v) => v.as_of === e.asOf && v.m === m && precinct(v.area).no === no);
  const placeName = (no) => {
    const seen = pElecs.map((e) => ({ e, p: pGet(e, no, "投票率") })).filter((x) => x.p);
    if (!seen.length) return "—";
    // 新しい選挙から、投票所が同じ間をひとまとまりにする（先頭のまとまりが直近の投票所）
    const runs = [];
    for (const x of seen) {
      const place = precinct(x.p.area).place;
      if (runs.length && runs[runs.length - 1].place === place) runs[runs.length - 1].from = x.e.asOf;
      else runs.push({ place, from: x.e.asOf, to: x.e.asOf });
    }
    const other = runs.slice(1).map((r) => `${r.from === r.to ? jaDate(r.from) : `${jaDate(r.from)}〜${jaDate(r.to)}`}執行の選挙は${r.place}`);
    return esc(runs[0].place) + (other.length ? `<div class="cell-note">${esc(other.join("、"))}</div>` : "");
  };
  const pLabel = (no) => (no === 99 ? "在外選挙人" : `第${no}投票区`);
  const chuoRate = (e) => find(e.stat, e.asOf, "投票率");
  const pTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "投票区" }, { ...head("投票所", "投票所は直近の選挙のものです。投票所が変わった投票区は、下段にそれまでの投票所を記載しています。"), cls: "l" },
      ...pElecs.map((e) => elecHead(e.stat, e.asOf))],
    rows: [
      ...nos.map((no) => [pLabel(no), no === 99 ? "—" : placeName(no), ...pElecs.map((e) => rate(pGet(e, no, "投票率")?.v))]),
      [head("中央区", "投票区の計（在外選挙人を含む）です。値は中央区選挙管理委員会の年代別投票状況の全年齢の値です。").labelHtml, "", ...pElecs.map((e) => rate(chuoRate(e)?.v))],
    ],
    rowClass: (i) => (i === nos.length ? "is-total" : ""),
  });

  // 地域（京橋・日本橋・月島）の投票率：投票区を地域ごとに足して計算する（投票所の一覧の地域で分ける。在外選挙人は入れない）
  const CHIIKI = ["京橋地域", "日本橋地域", "月島地域"];
  /** 地域の分け方の出典（投票区別選挙人名簿登録人員。S010470） */
  const MEIBO_K = S.S010470 ? "S010470" : null;
  const chiikiOf = new Map(data.places.map((p) => [p.no, p.chiiki]));
  const rangeText = CHIIKI.map((c) => {
    const ns = data.places.filter((p) => p.chiiki === c).map((p) => p.no);
    return `${c}は第${Math.min(...ns)}〜${Math.max(...ns)}投票区`;
  }).join("、");
  const chiikiRate = (e, c) => {
    const ns = nos.filter((no) => chiikiOf.get(no) === c);
    const el = ns.reduce((a, no) => a + (pGet(e, no, "当日有権者数")?.v ?? NaN), 0);
    const vo = ns.reduce((a, no) => a + (pGet(e, no, "投票者数")?.v ?? NaN), 0);
    return Number.isFinite(el) && Number.isFinite(vo) && el ? r2((vo / el) * 100) : null;
  };
  const chiikiTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("地域", `地域の投票率＝地域の投票区の投票者数の計 ÷ 地域の投票区の当日有権者数の計 × 100（${rangeText}。地域の分け方は中央区選挙管理委員会の投票区別選挙人名簿登録人員の表の区分による。`
      + `在外選挙人はどの地域にも含めない。いずれも中央区選挙管理委員会の各選挙の投票結果〈${names(pElecs.map((e) => pGet(e, 1, "投票者数")))}〉の値。小数第3位を四捨五入）`),
      ...pElecs.map((e) => elecHead(e.stat, e.asOf))],
    rows: [...CHIIKI.map((c) => [esc(c), ...pElecs.map((e) => rate(chiikiRate(e, c)))]),
      ["中央区", ...pElecs.map((e) => rate(chuoRate(e)?.v))]],
    rowClass: (i) => (i === CHIIKI.length ? "is-total" : ""),
  });

  const P = pElecs[0];
  const pDetail = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "投票区" }, { label: "投票所", cls: "l" }, { label: "当日有権者数" }, { label: "投票者数" }, { label: "投票率" },
      CalcHead("中央区との差", `中央区との差＝投票区の投票率 − 中央区の投票率（${jaDate(P.asOf)}執行 ${P.stat}。投票区は${tname(pGet(P, 1, "投票率"))}、`
        + `中央区は${tname(chuoRate(P))}の値〈在外選挙人を含む区全体〉。単位はポイント）`)],
    rows: [
      ...nos.map((no) => {
        const r = pGet(P, no, "投票率")?.v;
        return [pLabel(no), no === 99 ? "—" : esc(precinct(pGet(P, no, "投票率")?.area ?? "").place),
          n(pGet(P, no, "当日有権者数")?.v), n(pGet(P, no, "投票者数")?.v), rate(r), point(r == null ? null : r2(r - chuoRate(P).v))];
      }),
      ["中央区", "", n(find(P.stat, P.asOf, "当日有権者数")?.v), n(find(P.stat, P.asOf, "投票者数")?.v), rate(chuoRate(P)?.v), ""],
    ],
    rowClass: (i) => (i === nos.length ? "is-total" : ""),
  });

  const s3 = Section({
    id: "tohyoku", title: "投票区別の投票率",
    body: Head("投票区別の投票率", `${jaDate(pElecs[pElecs.length - 1].asOf)}〜${jaDate(P.asOf)}執行`,
      Tip("説明", esc(`投票区の番号と区域が改められた2024年7月以降の選挙を掲載しています。${pFirst.slice(0, 4)}年〜2022年の選挙の投票区とは番号と区域が異なるため、掲載していません。`), { wide: true })
      + SourcesTip(S, pv.concat(pElecs.map(chuoRate)))) + pTable +
      Head("地域別の投票率", `${jaDate(pElecs[pElecs.length - 1].asOf)}〜${jaDate(P.asOf)}執行`, SourcesTip(S, pv.concat(pElecs.map(chuoRate), MEIBO_K ? [{ s: MEIBO_K, year: 2026 }] : []))) + chiikiTable +
      Head(`投票区別の当日有権者数と投票者数（${jaDate(P.asOf)}執行 ${P.stat}）`, "直近の選挙",
        SourcesTip(S, pv.filter((v) => v.as_of === P.asOf).concat([chuoRate(P)]))) + pDetail,
  });

  // ======================================================== 4. 23区の投票率
  const wElecs = [...new Map(V.filter((v) => v.lvl === "区" && v.code && v.code !== CHUO && v.m === "投票率")
    .map((v) => [`${v.as_of}|${v.stat}`, { stat: v.stat, asOf: v.as_of }])).values()].sort(byNew);
  const wardRate = (e, code) => (code === CHUO ? find(e.stat, e.asOf, "投票率")
    : code === KUBU ? find(e.stat, e.asOf, "投票率", { lvl: "区部", area: "区部" })
      : V.find((v) => v.stat === e.stat && v.as_of === e.asOf && v.m === "投票率" && v.lvl === "区" && v.code === code && v.cat === "総数" && v.age === ALL));
  const W = wElecs[0];
  const wards = [...new Map(V.filter((v) => v.lvl === "区" && v.code && v.stat === W.stat && v.as_of === W.asOf).map((v) => [v.code, v.area])).entries()]
    .concat([[CHUO, "中央区"]]).filter((x, i, a) => a.findIndex((y) => y[0] === x[0]) === i)
    .map(([code, area]) => ({ code, area }));
  const wKey = (w) => wardRate(W, w.code)?.v;
  const ranked = wards.filter((w) => wKey(w) != null).sort((a, b) => wKey(b) - wKey(a) || a.code.localeCompare(b.code));
  const wList = [...ranked, { code: KUBU, area: "区部" }];
  const wRank = (w) => (w.code === KUBU ? "—" : `${1 + ranked.filter((x) => wKey(x) > wKey(w)).length}`);
  const wChart = BarChartH({
    label: `23区の投票率（${jaDate(W.asOf)}執行 ${W.stat}）`, fmt: (v) => pct(v, 2),
    rows: wList.map((w) => ({ name: wardShort(w.area), v: wardRate(W, w.code)?.v, mark: w.code === CHUO, ref: w.code === KUBU })),
  });
  const wOther = wardRate(W, wards.find((w) => w.code !== CHUO).code);
  const wTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の${jaDate(W.asOf)}執行 ${W.stat}の投票率を高い順に並べた順位（${RANK}。中央区以外の区は${tname(wOther)}、`
      + `中央区は${tname(wardRate(W, CHUO))}の値。中央区の値は、東京都選挙管理委員会の表の中央区の値と同じです）`), { label: "区", cls: "l" },
      ...wElecs.map((e) => elecHead(e.stat, e.asOf))],
    rows: wList.map((w) => [wRank(w), esc(wardShort(w.area)), ...wElecs.map((e) => rate(wardRate(e, w.code)?.v))]),
    rowClass: (i) => (wList[i].code === CHUO ? "is-mark" : wList[i].code === KUBU ? "is-ref" : ""),
  });
  const wSrc = wElecs.flatMap((e) => wList.map((w) => wardRate(e, w.code))).filter(Boolean);
  const s4 = Section({
    id: "wards", title: "23区の投票率",
    body: Head("23区の投票率", `${jaDate(wElecs[wElecs.length - 1].asOf)}〜${jaDate(W.asOf)}執行。棒と順位は${jaDate(W.asOf)}執行 ${W.stat}`,
      Tip("説明", "東京都選挙管理委員会の区市町村別の投票率の表から、23区すべての区の値を掲載している選挙を載せています。令和8年2月の衆議院議員選挙は掲載していません。", { wide: true }) + SourcesTip(S, wSrc)) + wChart + wTable,
  });

  // ======================================================== 5. 選挙人名簿登録者数
  const mv = V.filter((v) => v.stat === MEIBO && v.m === MEIBO && v.cat === "総数");
  const mGet = (asOf, lvl, area) => mv.find((v) => v.as_of === asOf && v.lvl === lvl && v.area === area);
  const mDates = [...new Set(mv.filter((v) => v.lvl === "都" || v.area === "中央区" || v.lvl === "区部").map((v) => v.as_of))].sort().reverse();
  const prevYear = (d) => `${+d.slice(0, 4) - 1}${d.slice(4)}`;
  const mChuo = (d) => mGet(d, "区", "中央区");
  const mDiff = (d) => (mChuo(d) && mChuo(prevYear(d)) ? mChuo(d).v - mChuo(prevYear(d)).v : null);
  const diffDates = mDates.filter((d) => mDiff(d) != null);
  const mTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "基準日" }, { label: "中央区" },
      CalcHead("前年との増減", `前年との増減＝その年の登録者数 − 前年の同じ基準日の登録者数（中央区。${diffDates.map((d) => `${d.slice(0, 4)}年は${tname(mChuo(d))}と${tname(mChuo(prevYear(d)))}`).join("、")}の値。`
        + "前年の同じ基準日の値が無い年は計算していません）"),
      { label: "区部" }, { label: "東京都" }],
    rows: mDates.map((d) => [esc(jaDate(d)), n(mChuo(d)?.v), signedN(mDiff(d)), n(mGet(d, "区部", "区部")?.v), n(mGet(d, "都", "東京都")?.v)]),
  });
  const mLast = mDates.find((d) => mv.filter((v) => v.as_of === d && v.lvl === "区").length >= 20);
  const mPrev = mDates.find((d) => d < mLast && mv.filter((v) => v.as_of === d && v.lvl === "区").length >= 20);
  const mWards = [...new Map(mv.filter((v) => v.as_of === mLast && v.lvl === "区").map((v) => [v.code, v.area])).entries()].map(([code, area]) => ({ code, area }));
  const mk = (w) => mGet(mLast, "区", w.area)?.v;
  const mRanked = mWards.sort((a, b) => mk(b) - mk(a) || a.code.localeCompare(b.code));
  const mList = [...mRanked, { code: KUBU, area: "区部" }];
  const mVal = (d, w) => (w.code === KUBU ? mGet(d, "区部", "区部") : mGet(d, "区", w.area))?.v;
  const mWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の${jaDate(mLast)}現在の選挙人名簿登録者数を多い順に並べた順位（${RANK}。${names(mWards.map((w) => mGet(mLast, "区", w.area)))}の値）`),
      { label: "区", cls: "l" }, { label: `${jaDate(mLast)}` }, ...(mPrev ? [{ label: `${jaDate(mPrev)}` }] : [])],
    rows: mList.map((w) => [w.code === KUBU ? "—" : `${1 + mRanked.filter((x) => mk(x) > mk(w)).length}`, esc(wardShort(w.area)),
      n(mVal(mLast, w)), ...(mPrev ? [n(mVal(mPrev, w))] : [])]),
    rowClass: (i) => (mList[i].code === CHUO ? "is-mark" : mList[i].code === KUBU ? "is-ref" : ""),
  });
  const s5 = Section({
    id: "meibo", title: "選挙人名簿登録者数",
    body: Head("選挙人名簿登録者数の推移", "各年9月1日現在（2026年は9月1日と12月1日現在）。区市町村別の値のない年は、東京都の値のみ掲載しています",
      SourcesTip(S, mv.filter((v) => v.lvl === "都" || v.lvl === "区部" || v.area === "中央区"))) + mTable +
      Head("23区の選挙人名簿登録者数", `${jaDate(mLast)}${mPrev ? `・${jaDate(mPrev)}` : ""}現在`,
        SourcesTip(S, mv.filter((v) => (v.as_of === mLast || v.as_of === mPrev) && (v.lvl === "区" || v.lvl === "区部")))) + mWardTable,
  });

  // ======================================================== 6. 投票区と投票所
  const mp = mv.filter((v) => v.lvl === "投票区" || v.lvl === "地域");
  const mpDate = [...new Set(mp.map((v) => v.as_of))].sort().reverse()[0];
  const mpGet = (pred) => mp.find((v) => v.as_of === mpDate && pred(v));
  const mpNo = (no) => mpGet((v) => v.lvl === "投票区" && precinct(v.area).no === no);
  const mpTotal = mChuo(mpDate);
  const plRows = [], plCls = [];
  for (const c of CHIIKI) {
    for (const p of data.places.filter((x) => x.chiiki === c)) {
      plRows.push([`第${p.no}投票区`, esc(p.name), `<span class="cell-note">${esc(p.precinct_area ?? "")}</span>`,
        `${n(mpNo(p.no)?.v)}<div class="cell-note">${mpNo(p.no) && mpTotal ? pct((mpNo(p.no).v / mpTotal.v) * 100, 1) : "—"}</div>`]);
      plCls.push("");
    }
    const sub = mpGet((v) => v.lvl === "地域" && v.area === c);
    plRows.push([esc(c), "", "", `${n(sub?.v)}<div class="cell-note">${sub && mpTotal ? pct((sub.v / mpTotal.v) * 100, 1) : "—"}</div>`]);
    plCls.push("is-ref");
  }
  const zaigai = mpGet((v) => v.lvl === "投票区" && precinct(v.area).no === 99);
  plRows.push(["中央区", "", "", n(mpTotal?.v)]);
  plCls.push("is-total");
  if (zaigai) { plRows.push([head("在外選挙人", "在外選挙人名簿の登録者数です。中央区の計には含みません。").labelHtml, "", "", n(zaigai.v)]); plCls.push(""); }
  // 区域の文が長い表なので、スマホでは 1 行を 1 枚のカードに積む（stack。横にスクロールすると区域が細い列に押し込まれて行が縦に伸びる）
  const plTable = DataTable({
    mode: "stack", cls: "t-num",
    columns: [{ label: "投票区" }, { label: "投票所（当日）", cls: "l" }, { label: "投票区の区域", cls: "l" },
      { ...CalcHead("選挙人名簿登録者数", `下段の割合＝その投票区（地域）の登録者数 ÷ 中央区の登録者数（在外選挙人を含まない）× 100（いずれも${tname(mpTotal)}、${jaDate(mpDate)}現在。小数第2位を四捨五入）`),
        lines: ["選挙人名簿", "登録者数"] }],
    rows: plRows, rowClass: (i) => plCls[i],
  });
  const plDate = data.places[0]?.as_of;
  const s6 = Section({
    id: "tohyojo", title: "投票区と投票所",
    body: Head("投票区と投票所（当日）", `投票所と区域は${jaDate(plDate)}現在、選挙人名簿登録者数は${jaDate(mpDate)}現在`,
      SourcesTip(S, [...data.places.map((p) => ({ s: p.s, year: +p.as_of.slice(0, 4) })), ...mp.filter((v) => v.as_of === mpDate), mpTotal].filter(Boolean))) + plTable,
  });

  const toc = [["kekka", "選挙ごとの投票率"], ["nendai", "男女別・年代別の投票率"], ["tohyoku", "投票区別の投票率"], ["wards", "23区の投票率"],
    ["meibo", "選挙人名簿登録者数"], ["tohyojo", "投票区と投票所"]];
  const intro = `${Breadcrumb("中央区の基本情報", "投票率")}
<h1 class="page-title">投票率</h1>
<p class="page-lead">中央区で行われた選挙（中央区議会議員選挙・中央区長選挙・東京都知事選挙・東京都議会議員選挙・衆議院議員選挙・参議院議員選挙）の投票率と、男女別・年代別・投票区別の投票率、23区の投票率、選挙人名簿登録者数を、中央区選挙管理委員会・東京都選挙管理委員会・東京都が公表している資料から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}${s6}</main>`;
}
