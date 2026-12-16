import { esc, join, n, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";

/**
 * 中央区の基本情報 › 人口（kihon/jinko.html。人口と世帯数・年齢3区分別の人口・転入転出と出生死亡）。
 * 数はすべて公的な統計（区・都）の値（dist/data/kihon.json ＝ pub.stat_value）。出典は表ごとのバルーンに。
 * 解釈・評価の言葉は書かない（数と比較だけ）。表ごとの時点（○年○月○日現在・○年中）を表の上に1つ。サイトの基準日とは別の日付。
 * 割合・順位など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料（どの表の、いつの値か）を書く（CalcHead。出典の表に載っている値はそのまま）。
 */
/** 中央区の基本情報の分野（1分野1ページ。左のメニュー・パンくず・トップのリンクもここから）。並びは pub.stat_field の sort_order。
 * 分野を足す時はここに足し、render.mjs でページを作る */
export const KIHON_FIELDS = [
  { id: "jinko", path: "kihon/jinko.html", label: "人口" },
  { id: "kurashi", path: "kihon/kurashi.html", label: "暮らし" },
  { id: "chuyakan", path: "kihon/chuyakan.html", label: "昼夜間人口・事業所" },
  { id: "chika", path: "kihon/chika.html", label: "地価" },
  { id: "kotsu", path: "kihon/kotsu.html", label: "交通" },
  { id: "shisetsu", path: "kihon/shisetsu.html", label: "施設" },
  { id: "bosai", path: "kihon/bosai.html", label: "安全・防災" },
  { id: "zaisei", path: "kihon/zaisei.html", label: "財政" },
  { id: "senkyo", path: "kihon/senkyo.html", label: "投票率" },
];

const START = 1995;          // 人口・年齢の推移を出し始める年（区の人口が増加に転じる前から）
const AGES = ["0〜14歳", "15〜64歳", "65歳以上"];
const JUUKI = "住民基本台帳による東京都の世帯と人口";

export const pct = (v, d = 2) => (v == null ? "—" : `${Number(v).toFixed(d)}%`);
const signed = (v) => (v == null ? "—" : v > 0 ? `+${n(v)}` : n(v));
export const head = (label, tip) => ({ label, labelHtml: `${esc(label)}${Tip("説明", tip, { wide: true })}` });
/** 計算した値の見出し。バルーンに「計算した値」と、式と材料（○○＝△△ ÷ □□ × 100（どの表の、いつの値か））を書く */
export const calcTip = (formula) => `<span class="tip__title">計算した値</span>${esc(formula)}`;
export const CalcHead = (label, formula) => head(label, calcTip(formula));
/** 出典の表の名前（出典のバルーンと同じ名前の、表の番号まで。例「東京都統計年鑑（令和6年） 2-10」） */
export const srcName = (sources, v) => {
  const t = (sources[v?.s]?.title ?? "").replace(FORMAT, "").replace(/（[^）]*現在）$/, "");
  return t.match(/^.*?(?:第[\d-]+表|表\d+|\s\d+-\d+)/)?.[0] ?? t;
};

/** 出典の題の末尾のファイルの形式（リンクの文字からは外す。題の全体はリンクの title に残す） */
export const FORMAT = /（(?:CSV|Excel|PDF|HTML)）$/;

/** 出典のバルーン。同じ表の年ごとのファイルは1行にまとめ、年のリンクを並べる */
export function SourcesTip(sources, values) {
  const ids = [...new Set(values.map((v) => v.s))].filter((id) => sources[id]);
  const year = {};
  for (const v of values) year[v.s] = Math.min(year[v.s] ?? 9999, v.year);
  const groups = new Map();
  for (const id of ids) {
    const s = sources[id];
    const key = s.title.replace(/（[^）]*年中）/, "").replace(FORMAT, "");
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(id);
  }
  const a = (id, text) => {
    const s = sources[id];
    return `<a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${s.title}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(text)}</a>`;
  };
  const rows = join([...groups.entries()], ([key, gids]) => {
    const s = sources[gids[0]];
    const body = gids.length === 1
      ? a(gids[0], s.title.replace(FORMAT, ""))
      : `${esc(key)}：<span class="src-years">${gids.sort((x, y) => year[x] - year[y]).map((id) => a(id, `${year[id]}年`)).join(" ")}</span>`;
    return `<span class="tip__row">${body}<span class="cell-note">${esc(s.publisher)}${s.license ? `・${esc(s.license)}` : ""}・取得 ${esc(s.retrieved_on)}</span></span>`;
  });
  return Tip("出典", `<span class="tip__title">出典</span>${rows}`, { wide: true });
}

/** 小見出し。出典は見出しの横の「出典」のバルーンに、時点は見出しの下に1行（本文に出典を並べない） */
export const Head = (title, time, srcTip) => `<h3>${esc(title)}${srcTip}</h3><p class="cap">${time}</p>`;

/** 年ごとの表：直近の 5 年だけを見せ、全部は開閉（Disclosure）の中に。rows は新しい年から */
export function YearTable(cfg) {
  const SHOW = 5;
  const rows = cfg.rows;
  if (rows.length <= SHOW) return DataTable({ ...cfg, rows });
  return DataTable({ ...cfg, rows: rows.slice(0, SHOW) }) +
    Disclosure(`全${rows.length}年の表を開く`, DataTable({ ...cfg, rows }), { cls: "kihon-more" });
}

export function KihonPage({ kihon }) {
  const V = kihon.values;
  const S = kihon.sources;

  // ---------------- 1. 人口と世帯数
  const now = V.filter((v) => v.stat === "中央区の人口・世帯数");
  const nowGet = (area, m) => now.find((v) => v.area === area && v.m === m)?.v;
  const total = nowGet("中央区", "人口");
  const areaRows = ["京橋地域", "日本橋地域", "月島地域", "中央区"].map((a) => [
    a === "中央区" ? "中央区（計）" : esc(a),
    n(nowGet(a, "人口")),
    pct((nowGet(a, "人口") / total) * 100, 1),
    n(nowGet(a, "世帯数")),
  ]);
  const areaTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "地域" }, { label: "人口" },
      CalcHead("人口の割合", `人口の割合＝各地域の人口 ÷ 中央区の人口 × 100（いずれも${now[0].time}、${srcName(S, now[0])}。小数第2位を四捨五入）`), { label: "世帯数" }],
    rows: areaRows, rowClass: (i) => (i === 3 ? "is-total" : ""),
  });

  const jz = V.filter((v) => v.stat === JUUKI && v.area === "中央区" && v.age === "全年齢" && v.year >= START);
  const years = [...new Set(jz.map((v) => v.year))].sort((a, b) => a - b);
  const pop = (y, scope) => jz.find((v) => v.m === "人口" && v.scope === scope && v.year === y)?.v;
  const hh = (y) => (jz.find((v) => v.m === "世帯数" && v.scope === "総数" && v.year === y)
    ?? jz.find((v) => v.m === "世帯数" && v.scope === "日本人" && v.year === y))?.v;
  const popChart = LineChart({
    label: `中央区の人口の推移（${START}年〜${years[years.length - 1]}年、各年1月1日現在）`,
    fmt: (v) => `${n(v)}人`,
    series: [
      { name: "人口（外国人を含む）", color: SERIES[0], pts: years.filter((y) => pop(y, "総数") != null).map((y) => ({ x: y, y: pop(y, "総数") })) },
      { name: "人口（日本人）", color: SERIES[1], pts: years.map((y) => ({ x: y, y: pop(y, "日本人") })) },
    ],
  });
  const popTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" },
      head("人口（外国人を含む）", "住民基本台帳に外国人住民が含まれるのは2012年7月からのため、2012年以前の値はありません。"),
      { label: "人口（日本人）" },
      head("世帯数", "2013年以降は外国人のみの世帯等を含む総世帯数、2012年以前は日本人の世帯の数です。")],
    rows: [...years].reverse().map((y) => [`${y}年`, n(pop(y, "総数")), n(pop(y, "日本人")), n(hh(y))]),
  });
  const s1 = Section({
    id: "population", title: "人口と世帯数",
    body: Head("地域別の人口と世帯数", esc(now[0].time), SourcesTip(S, now)) + areaTable +
      Head("人口と世帯数の推移", "各年1月1日現在", SourcesTip(S, jz)) + popChart + popTable,
  });

  // ---------------- 2. 年齢3区分別の人口
  const az = V.filter((v) => v.stat === JUUKI && v.area === "中央区" && v.age !== "全年齢" && v.year >= START);
  const scopeOf = (y) => (az.some((v) => v.year === y && v.scope === "総数") ? "総数" : "日本人");
  const ageV = (y, age, m) => az.find((v) => v.year === y && v.age === age && v.m === m && v.scope === scopeOf(y))?.v;
  const ageChart = LineChart({
    label: `中央区の年齢3区分別の人口の割合の推移（${START}年〜${years[years.length - 1]}年、各年1月1日現在）`,
    fmt: (v) => pct(v, Number.isInteger(v) ? 0 : 2),
    refs: [{ x: 2013, text: "2013年から外国人を含む" }],
    series: AGES.map((age, i) => ({ name: age, color: SERIES[i], pts: years.map((y) => ({ x: y, y: ageV(y, age, "人口の構成比") })) })),
  });
  const ageTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年", "2013年以降は外国人を含む人口、2012年以前は日本人の人口です（住民基本台帳に外国人住民が含まれるのは2012年7月から）。"),
      ...AGES.map((age) => ({ label: age })),
      { label: "人口" }],
    rows: [...years].reverse().map((y) => [
      `${y}年`,
      ...AGES.map((age) => `${n(ageV(y, age, "人口"))}<div class="cell-note">${pct(ageV(y, age, "人口の構成比"))}</div>`),
      n(pop(y, scopeOf(y))),
    ]),
  });

  const share = V.filter((v) => v.stat === JUUKI && v.m === "人口の構成比" && v.scope === "総数");
  const latest = Math.max(...share.filter((v) => v.code !== "13102").map((v) => v.year));
  const wz = share.filter((v) => v.year === latest);
  const wYear = wz[0]?.time ?? "";
  const wards = [...new Set(wz.map((v) => v.code))].map((code) => {
    const g = (age) => wz.find((v) => v.code === code && v.age === age)?.v;
    const name = wz.find((v) => v.code === code).area;
    return { code, name: wardShort(code === "13100" ? "区部" : name), kubu: code === "13100", v: AGES.map(g) };
  });
  const ranked = wards.filter((w) => !w.kubu).sort((a, b) => b.v[0] - a.v[0] || a.code.localeCompare(b.code));
  const kubu = wards.find((w) => w.kubu);
  const wardRows = [...ranked, kubu].filter(Boolean);
  const wardChart = BarChartH({
    label: `23区の0〜14歳の人口の割合（${wYear}）`,
    fmt: (v) => pct(v),
    rows: wardRows.map((w) => ({ name: w.name, v: w.v[0], mark: w.code === "13102", ref: w.kubu })),
  });
  const wardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の0〜14歳の人口の割合（${wYear}、${srcName(S, wz.find((v) => v.age === AGES[0]))}の値）を大きい順に並べた順位（同じ値は同じ順位）`), { label: "区", cls: "l" },
      ...AGES.map((age) => ({ label: age }))],
    rows: wardRows.map((w) => [w.kubu ? "—" : `${1 + ranked.filter((x) => x.v[0] > w.v[0]).length}`, esc(w.name), ...w.v.map((x) => pct(x))]),
    rowClass: (i) => (wardRows[i].code === "13102" ? "is-mark" : wardRows[i].kubu ? "is-ref" : ""),
  });
  const s2 = Section({
    id: "age", title: "年齢3区分別の人口",
    body: Head("中央区の年齢3区分別の人口の推移", "各年1月1日現在。表の上段は人数、下段は人口に占める割合です", SourcesTip(S, az)) +
      ageChart + ageTable +
      Head("23区の年齢3区分別の人口の割合", `${esc(wYear)}（外国人を含む）`, SourcesTip(S, wz)) + wardChart + wardTable,
  });

  // ---------------- 3. 転入・転出と出生・死亡
  const uz = V.filter((v) => v.stat === "人口の動き");
  const uy = [...new Set(uz.map((v) => v.year))].sort((a, b) => a - b);
  const u = (y, m) => uz.find((v) => v.year === y && v.m === m)?.v;
  const moveChart = LineChart({
    label: `中央区の人口の増減の推移（${uy[0]}年〜${uy[uy.length - 1]}年、各年中）`,
    fmt: (v) => `${signed(v)}人`, zero: true,
    series: [
      { name: "他県との移動増減", color: SERIES[0], pts: uy.map((y) => ({ x: y, y: u(y, "他県との移動増減") })) },
      { name: "都内間の移動増減", color: SERIES[1], pts: uy.map((y) => ({ x: y, y: u(y, "都内間の移動増減") })) },
      { name: "自然増減", color: SERIES[2], pts: uy.map((y) => ({ x: y, y: u(y, "自然増減") })) },
    ],
  });
  const moveTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年", "各年1月1日から12月31日までの数です。外国人住民が住民基本台帳の対象となったのは2012年7月からで、それより前の外国人の増減はこの表の値に含まれていません（出典の表では「その他の増減」に計上）。"),
      { label: "他県からの転入" }, { label: "他県への転出" },
      head("他県との移動増減", "東京都と道府県との間の転入数から転出数を引いた数です（出典の表の「社会増減」）。"),
      head("都内間の移動増減", "都内の他の区市町村との間の転入数から転出数を引いた数です。"),
      { label: "出生" }, { label: "死亡" },
      head("自然増減", "出生数から死亡数を引いた数です。")],
    rows: [...uy].reverse().map((y) => [`${y}年`, n(u(y, "他県からの転入数")), n(u(y, "他県への転出数")), signed(u(y, "他県との移動増減")),
      signed(u(y, "都内間の移動増減")), n(u(y, "出生数")), n(u(y, "死亡数")), signed(u(y, "自然増減"))]),
  });
  const s3 = Section({
    id: "movement", title: "転入・転出と出生・死亡",
    body: Head("人口の増減の要因別の推移", `${uy[0]}年中〜${uy[uy.length - 1]}年中（各年1月1日から12月31日まで）`, SourcesTip(S, uz)) +
      moveChart + moveTable,
  });

  const intro = `${Breadcrumb("中央区の基本情報", "人口")}
<h1 class="page-title">人口</h1>
<p class="page-lead">中央区の人口・世帯数、年齢3区分別の人口、転入・転出と出生・死亡の数を、中央区と東京都が公表している統計から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join([["population", "人口と世帯数"], ["age", "年齢3区分別の人口"], ["movement", "転入・転出と出生・死亡"]],
    ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}</main>`;
}
