import { esc, join, n, jaDate, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, srcName, SourcesTip, Head, YearTable } from "./KihonPage.js";
import { FacilityMap, DotLegend } from "./ShisetsuMap.js";

/**
 * 中央区の基本情報 › 施設（kihon/shisetsu.html。教育・文化／医療・消防・警察／その他の公共施設／施設の地図）。
 * データは dist/data/kihon/shisetsu.json（tools/kihon_shisetsu.py が DB の pub.v_stat_value の分野「施設」・pub.v_facility から作る）。
 * 人口・暮らしのページ（KihonPage.js・KurashiPage.js）と同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、
 * 1人あたり・割合・順位・合計・施設の数え上げなど、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料を書く（CalcHead）。
 * 解釈・評価の言葉は書かない。施設の一覧は開閉（Disclosure）の中に。
 */
const CHUO = "13102", KUBU = "13100";
const JUUKI = "住民基本台帳による東京都の世帯と人口";
const RND = "小数第2位を四捨五入";
const RANK = "表示の値が同じなら同じ順位";
const CHIIKI = ["京橋地域", "日本橋地域", "月島地域"];
const f1 = (v) => (v == null || !Number.isFinite(v) ? "—" : v.toLocaleString("ja-JP", { minimumFractionDigits: 1, maximumFractionDigits: 1 }));
const f2 = (v) => (v == null || !Number.isFinite(v) ? "—" : v.toLocaleString("ja-JP", { minimumFractionDigits: 2, maximumFractionDigits: 2 }));
const uniq = (a) => [...new Set(a)];
const note = (text) => Tip("説明", esc(text), { wide: true });
const wardName = (r) => wardShort(r.code === KUBU ? "区部" : r.area);

/** 施設の分類（ページの節と同じ 3 つ）。種類（facility.kind）の並びは表・一覧の並び。ここに無い種類は「その他の公共施設」の末尾 */
export const FACILITY_GROUPS = [
  { id: "kyoiku", label: "教育・文化", kinds: ["幼稚園", "幼保連携型認定こども園", "認定こども園", "小学校", "中学校", "高等学校", "大学", "専修学校",
    "各種学校", "児童館", "図書館", "社会教育会館", "教育センター", "郷土資料館"] },
  { id: "iryo", label: "医療・消防・警察", kinds: ["休日応急診療所", "救急告示医療機関", "東京都指定二次救急医療機関", "東京都災害拠点病院",
    "東京都地域医療医師奨学金制度の指定医療機関", "薬局", "消防署", "消防署の出張所", "警察署", "交番", "駐在所", "地域安全センター"] },
  { id: "kokyo", label: "その他の公共施設", kinds: ["区役所・特別出張所", "区民館・集会施設", "区立公園", "区立児童遊園", "スポーツ施設", "高齢者施設",
    "障害者（児）施設", "福祉の相談窓口", "区立住宅・職員住宅など", "まちづくり支援用施設（仮店舗など）", "産業・観光・環境の施設", "清掃・リサイクル施設",
    "公衆浴場", "複合施設（建物）", "その他（倉庫・詰所）", "区民保養施設（区外）"] },
];
const groupIndex = (kind) => {
  const i = FACILITY_GROUPS.findIndex((g) => g.kinds.includes(kind));
  return i < 0 ? 2 : i;
};
const kindOrder = (kind) => {
  const g = FACILITY_GROUPS[groupIndex(kind)];
  const i = g.kinds.indexOf(kind);
  return groupIndex(kind) * 100 + (i < 0 ? 99 : i);
};

/** 23区を値の大きい順に並べ、順位（同じ表示の値は同じ順位）と区部の行を付ける（暮らしのページと同じ決め） */
function rankWards(rows, rawKey, digits = 1) {
  const p = 10 ** digits;
  const key = (r) => (rawKey(r) == null || !Number.isFinite(rawKey(r)) ? null : Math.round(rawKey(r) * p) / p);
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}

/** 施設の出典のバルーン（SourcesTip は値の形 {s, year} を受けるので、施設の行をその形にする） */
const facSrc = (S, list, key = "s") => SourcesTip(S, list.filter((f) => f[key]).map((f) => ({ s: f[key], year: Number((f.as_of ?? "0").slice(0, 4)) })));

export function ShisetsuPage({ data }) {
  const S = data.sources;
  const V = data.values.filter((v) => v.field === "施設");
  const F = data.facilities;

  // 人口あたりの分母：分野「人口」の住民基本台帳（各1月1日現在、外国人を含む総数）
  const POP = data.values.filter((v) => v.field === "人口" && v.stat === JUUKI && v.m === "人口" && v.scope === "総数");
  const popV = (code, asOf, age = "全年齢") => POP.find((v) => v.code === code && v.as_of === asOf && v.age === age);
  const pop = (code, asOf, age) => popV(code, asOf, age)?.v;
  const popName = srcName(S, POP.find((v) => v.age === "全年齢"));

  /** 地域ごとに { code, area, get(m, cat) } を作る */
  const byArea = (vals) => uniq(vals.map((v) => v.code)).map((code) => {
    const vs = vals.filter((v) => v.code === code);
    return { code, area: vs[0].area, get: (m, cat = "総数") => vs.find((v) => v.m === m && v.cat === cat)?.v };
  });

  // 施設の一覧の表（種類の順、同じ種類の中は出典の並び）
  const facRows = (list) => [...list].sort((a, b) => kindOrder(a.kind) - kindOrder(b.kind) || a.id.localeCompare(b.id));
  const KIND_TIP = "中央区オープンデータの公共施設一覧には種類の欄がないため、その一覧による施設の種類は、施設の名称から当てはめたものです。";
  const CHIIKI_TIP = "地域（京橋・日本橋・月島）は、所在地の町名から当てはめたものです（八重洲1丁目は日本橋地域、八重洲2丁目は京橋地域）。";
  const facTable = (list, { setchi = false } = {}) => DataTable({
    mode: "stack",
    columns: [{ label: "名称" }, head("種類", KIND_TIP), ...(setchi ? [{ label: "設置" }] : []), { label: "所在地" }, head("地域", CHIIKI_TIP)],
    rows: facRows(list).map((f) => [esc(f.name), esc(f.kind), ...(setchi ? [esc(f.detail?.setchi ?? "—")] : []), esc(f.address ?? "—"), esc(f.chiiki ?? "—")]),
  });
  const facList = (list, opts) => Disclosure(`施設の一覧を開く（${n(list.length)}件）`, facTable(list, opts), { cls: "kihon-more" });
  const inGroup = (gid) => F.filter((f) => FACILITY_GROUPS[groupIndex(f.kind)].id === gid);

  // ======================================================== 1. 教育・文化
  const sc = V.filter((v) => v.stat === "学校基本統計");
  const scYears = uniq(sc.map((v) => v.year)).sort((a, b) => a - b);
  const sv = (m, cat, y) => sc.find((v) => v.m === m && v.cat === cat && v.year === y)?.v;
  const ppCell = (m, y) => {
    const t = sv(m, "国公私立計", y), a = sv(m, "公立", y), b = sv(m, "私立", y);
    return t == null ? "—" : `${n(t)}${a != null && b != null ? `<div class="cell-note">公立${n(a)}・私立${n(b)}</div>` : ""}`;
  };
  const SC_KINDS = [
    ["幼稚園", "幼稚園数", "幼稚園の在園者数", "在園者数"],
    ["幼保連携型認定こども園", "幼保連携型認定こども園数", "幼保連携型認定こども園の在園者数", "在園者数"],
    ["高等学校", "高等学校数", "高等学校の生徒数", "生徒数"],
    ["特別支援学校", "特別支援学校数", "特別支援学校の在学者数", "在学者数"],
    ["専修学校", "専修学校数", "専修学校の生徒数", "生徒数"],
    ["各種学校", "各種学校数", "各種学校の生徒数", "生徒数"],
  ];
  const scTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "学校の種類" }, ...scYears.map((y) => ({ label: `${y}年度` }))],
    rows: SC_KINDS.flatMap(([k, mN, mP, pl]) => [
      [k === "各種学校" ? head(`${k}の数`, "区内の各種学校はいずれも私立です。").labelHtml : `${esc(k)}の数`, ...scYears.map((y) => ppCell(mN, y))],
      [`　${esc(pl)}`, ...scYears.map((y) => ppCell(mP, y))],
    ]),
  });

  // 区立学校の学校別
  const KR = V.filter((v) => v.stat === "中央区立学校の在籍児童・生徒・園児数および学級数");
  function schoolBlock(kind, person, all) {
    const mP = `区立${kind}の${person}数`, mC = `区立${kind}の学級数`, mT = `${mP}（通級指導学級・内数）`;
    const vs = KR.filter((v) => v.m === mP || v.m === mC || v.m === mT);
    const g = (m, cat, age = all) => vs.find((v) => v.m === m && v.cat === cat && v.age === age)?.v;
    const cats = uniq(vs.filter((v) => v.age === all).map((v) => v.cat)).filter((c) => c !== "総数");
    const bases = cats.filter((c) => !c.includes(" "));
    const order = [...bases.flatMap((b) => [b, ...cats.filter((c) => c.startsWith(`${b} `))]),
      ...cats.filter((c) => c.includes(" ") && !bases.includes(c.slice(0, c.indexOf(" "))))];
    const t0 = vs.find((v) => v.cat === "総数" && v.m === mP && v.age === all);
    const when = `${jaDate(t0.as_of)}現在`;
    const rows = order.map((c) => {
      const sub = c.includes(" ");
      const tsu = g(mT, c) != null;
      const p = tsu ? g(mT, c) : g(mP, c), k = g(mC, c);
      return [sub ? `　${esc(c.slice(c.indexOf(" ") + 1))}` : esc(c),
        p == null ? "—" : `${n(p)}${tsu ? `<div class="cell-note">内数</div>` : ""}`, n(k), sub || !k ? "—" : f1(p / k)];
    });
    rows.push([`区立${esc(kind)}の計`, n(g(mP, "総数")), n(g(mC, "総数")), "—"]);
    const table = DataTable({
      mode: "plain", cls: "t-num",
      columns: [head(kind === "幼稚園" ? "園" : "学校", kind === "幼稚園"
        ? "計の行は出典の表の合計の行です。"
        : "学校の行は通常の学級の数です。特別支援学級・通級指導学級などは、学校の下の行に出典の表のとおり掲載しています。"
          + "通級指導学級の児童数は、出典の表で内数として示されている値です。計の行は出典の表の合計の行で、学級数には特別支援学級・通級指導学級などの学級数を含みます。"),
      { label: `${person}数` }, { label: "学級数" },
      CalcHead(`1学級あたりの${person}数`, `1学級あたりの${person}数＝その${kind === "幼稚園" ? "園" : "学校"}の${person}数 ÷ 学級数（いずれも${srcName(S, t0)}、${when}。`
        + `${kind === "幼稚園" ? "" : "通常の学級の行だけ。"}${RND}）`)],
      rows, rowClass: (i) => (i === rows.length - 1 ? "is-total" : ""),
    });
    // 学年別（計の行）
    const ages = uniq(vs.filter((v) => v.cat === "総数" && v.age !== all).map((v) => v.age));
    const grade = DataTable({
      mode: "plain", cls: "t-num",
      columns: [{ label: kind === "幼稚園" ? "年齢" : "学年" }, { label: `${person}数` }, { label: "学級数" }],
      rows: [...ages.map((a) => [esc(a), n(g(mP, "総数", a)), n(g(mC, "総数", a))]), ["計", n(g(mP, "総数")), n(g(mC, "総数"))]],
      rowClass: (i) => (i === ages.length ? "is-total" : ""),
    });
    return { table, grade, when, vs };
  }
  const ES = schoolBlock("小学校", "児童", "全学年");
  const JHS = schoolBlock("中学校", "生徒", "全学年");
  const KG = schoolBlock("幼稚園", "園児", "全年齢");
  const schoolHtml = (title, b, gradeLabel, tip = "") => Head(title, b.when, SourcesTip(S, b.vs) + tip) + b.table +
    Disclosure(`${gradeLabel}の計を開く`, b.grade, { cls: "kihon-more" });

  // 区立図書館
  const lib = V.filter((v) => /^区立図書館の/.test(v.m));
  const libRows = uniq(lib.map((v) => v.s)).map((s) => {
    const g = (m) => lib.find((v) => v.s === s && v.m === m);
    return { s, y: g("区立図書館の館数").year, kan: g("区立図書館の館数")?.v, zo: g("区立図書館の蔵書数")?.v,
      kas: g("区立図書館の館外貸出図書点数")?.v, hi: g("区立図書館の資料費（予算）")?.v };
  }).sort((a, b) => b.y - a.y);
  // 年ごとに版の違う表（令和2年〜令和6年の東京都統計年鑑 17-9(1)）。表の番号までの名前から版を除いて「各年の版」と書く
  const libName = `${srcName(S, lib[0]).replace(/（[^）]*年）/, "")}（各年の版）`;
  const libTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年", "東京都公立図書館調査（東京都統計年鑑に掲載）の各年の値です。館数はその年の4月1日現在、蔵書数はその前日の3月31日現在、"
      + "館外貸出図書点数は前年度の1年間、資料費はその年度の当初予算です。資料費は、東京都統計年鑑の表の見出しでは前年度の予算と記載されていますが、"
      + "原典の東京都公立図書館調査（令和6年度）の凡例（その年度の当初予算）に合わせて掲載しています。"),
    { label: "館数" }, { label: "蔵書数（冊）" }, { label: "館外貸出図書点数（点）" }, { label: "資料費の予算（千円）" },
    CalcHead("区民1人あたりの蔵書数", `区民1人あたりの蔵書数＝区立図書館の蔵書数 ÷ 中央区の人口（蔵書数は${libName}の各年3月31日現在の値、`
      + `人口は${popName}の同じ年の1月1日現在の値（外国人を含む）。${RND}）`),
    CalcHead("区民1人あたりの貸出点数", `区民1人あたりの貸出点数＝区立図書館の館外貸出図書点数 ÷ 中央区の人口（貸出点数は${libName}の前年度の1年間の値、`
      + `人口は${popName}のその年の1月1日現在の値（外国人を含む）。${RND}。図書館の利用者は区民に限りません）`)],
    rows: libRows.map((r) => [`${r.y}年`, n(r.kan), n(r.zo), n(r.kas), n(r.hi),
      f1(r.zo / pop(CHUO, `${r.y}-01-01`)), f1(r.kas / pop(CHUO, `${r.y}-01-01`))]),
  });
  const LIBR6 = Object.keys(S).find((id) => /R6_koutochou_ippan\.pdf$/.test(S[id].url));
  const libPop = libRows.map((r) => popV(CHUO, `${r.y}-01-01`)).filter(Boolean);

  // 社会教育施設（23区）
  const se = V.filter((v) => v.m === "社会教育施設数");
  const seYears = uniq(se.map((v) => v.year)).sort((a, b) => a - b);
  const seLast = seYears[seYears.length - 1];
  const seW = byArea(se).map((r) => ({ ...r, y: (yy) => se.find((v) => v.code === r.code && v.year === yy)?.v }));
  const seRank = rankWards(seW, (r) => r.y(seLast), 0);
  const seChart = BarChartH({
    label: `23区の社会教育施設数（${seLast}年5月1日現在）`, fmt: (v) => `${n(v)}施設`,
    rows: seRank.list.filter((r) => r.code !== KUBU).map((r) => ({ name: wardName(r), v: r.y(seLast), mark: r.code === CHUO })),
  });
  const seTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の${seLast}年の社会教育施設数（${srcName(S, se.find((v) => v.year === seLast))}の値）を多い順に並べた順位（${RANK}）`),
      { label: "区", cls: "l" }, ...[...seYears].reverse().map((y) => ({ label: `${y}年` }))],
    rows: seRank.list.map((r) => [seRank.rank(r), esc(wardName(r)), ...[...seYears].reverse().map((y) => n(r.y(y)))]),
    rowClass: seRank.rowClass,
  });

  const eduF = inGroup("kyoiku");
  const s1 = Section({
    id: "kyoiku", title: "教育・文化",
    body: Head("区内の幼稚園・高等学校などの数と在学者", `${scYears[0]}年度〜${scYears[scYears.length - 1]}年度（各年5月1日現在。学校基本統計）。数は区内にある学校の数で、在学者は区民に限りません`, SourcesTip(S, sc)) +
      scTable +
      schoolHtml("区立小学校の児童数と学級数", ES, "学年別") +
      schoolHtml("区立中学校の生徒数と学級数", JHS, "学年別") +
      schoolHtml("区立幼稚園の園児数と学級数", KG, "年齢別",
        Tip("説明", "常盤幼稚園は、出典の表に園名がありますが、園児数と学級数の記載がないため、この表には載せていません。", { wide: true })) +
      Head("区立図書館", `${libRows[libRows.length - 1].y}年〜${libRows[0].y}年`, SourcesTip(S, lib.concat(libPop, LIBR6 ? [{ s: LIBR6, year: 2024 }] : []))) + libTable +
      Head("23区の社会教育施設数", `${seYears[0]}年〜${seLast}年の各5月1日現在。棒は${seLast}年の施設数`, SourcesTip(S, se)) + seChart + seTable +
      Head("教育・文化の施設の一覧", "学校は2025年5月1日現在。そのほかの施設は2026年9月30日に公開された一覧の掲載です", facSrc(S, eduF)) +
      facList(eduF, { setchi: true }),
  });

  // ======================================================== 2. 医療・消防・警察
  const MED_M = ["病院数", "病院の病床数", "一般診療所数", "歯科診療所数"];
  const medC = V.filter((v) => MED_M.includes(v.m) && v.code === CHUO && /-10-01$/.test(v.as_of ?? ""));
  const medYears = uniq(medC.map((v) => v.year)).sort((a, b) => a - b);
  const mc = (m, cat, y) => medC.find((v) => v.m === m && v.cat === cat && v.year === y)?.v;
  const medChart = LineChart({
    label: `中央区の一般診療所数と歯科診療所数（${medYears[0]}年〜${medYears[medYears.length - 1]}年、各年10月1日現在）`, fmt: (v) => `${n(v)}施設`,
    series: [
      { name: "一般診療所", color: SERIES[0], pts: medYears.map((y) => ({ x: y, y: mc("一般診療所数", "総数", y) })) },
      { name: "歯科診療所", color: SERIES[1], pts: medYears.map((y) => ({ x: y, y: mc("歯科診療所数", "総数", y) })) },
    ],
  });
  // 病床がすべて一般病床の時だけ、そのことを説明に書く
  const bedsAllGeneral = medYears.every((y) => mc("病院の病床数", "総数", y) === mc("病院の病床数", "一般病床", y));
  const medTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, { label: "病院" },
      bedsAllGeneral ? head("病院の病床数", "中央区の病院の病床は、いずれの年も一般病床です。") : { label: "病院の病床数" },
      { label: "一般診療所" }, { label: "歯科診療所" }],
    rows: [...medYears].reverse().map((y) => {
      const yu = mc("一般診療所数", "有床診療所", y), mu = mc("一般診療所数", "無床診療所", y);
      return [`${y}年`, n(mc("病院数", "総数", y)), n(mc("病院の病床数", "総数", y)),
        `${n(mc("一般診療所数", "総数", y))}${yu != null && mu != null ? `<div class="cell-note">有床${n(yu)}・無床${n(mu)}</div>` : ""}`,
        n(mc("歯科診療所数", "総数", y))];
    }),
  });

  const m24 = V.filter((v) => v.stat === "東京都の医療施設");
  const m24Date = m24[0]?.as_of;
  const m24Pop = `${Number(m24Date.slice(0, 4)) + 1}-01-01`;
  const m24W = byArea(m24).map((r) => ({ ...r, pop: pop(r.code, m24Pop) }));
  const per = (r, m) => (r.get(m) == null || !r.pop ? null : (r.get(m) / r.pop) * 1e5);
  const m24Name = (m) => srcName(S, m24.find((v) => v.m === m && v.cat === "総数"));
  const perFormula = (label, m) => `人口10万人あたりの${label}＝${label} ÷ 人口 × 100,000（${label}は${m24Name(m)}、${jaDate(m24Date)}現在。`
    + `人口は${popName}、${jaDate(m24Pop)}現在（外国人を含む）。時点が3か月異なります。${RND}）`;
  const m24Rank = rankWards(m24W, (r) => per(r, "一般診療所数"));
  const m24Chart = BarChartH({
    label: `23区の人口10万人あたりの一般診療所数（${jaDate(m24Date)}現在の施設数と${jaDate(m24Pop)}現在の人口から計算）`, fmt: (v) => f1(v),
    rows: m24Rank.list.map((r) => ({ name: wardName(r), v: per(r, "一般診療所数"), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const m24Table = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の人口10万人あたりの一般診療所数を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "一般診療所" }, CalcHead("人口10万人あたり", perFormula("一般診療所数", "一般診療所数")),
      { label: "歯科診療所" }, CalcHead("人口10万人あたり ", perFormula("歯科診療所数", "歯科診療所数")),
      { label: "病院" }, { label: "病院の病床数" }],
    rows: m24Rank.list.map((r) => [m24Rank.rank(r), esc(wardName(r)), n(r.get("一般診療所数")), f1(per(r, "一般診療所数")),
      n(r.get("歯科診療所数")), f1(per(r, "歯科診療所数")), n(r.get("病院数")), n(r.get("病院の病床数"))]),
    rowClass: m24Rank.rowClass,
  });

  // 医師・歯科医師・薬剤師
  const DR = V.filter((v) => (v.stat === "東京都統計年鑑" && /19-2/.test(v.tbl ?? "")) || v.stat === "医師・歯科医師・薬剤師統計");
  const drC = DR.filter((v) => v.code === CHUO);
  const drYears = uniq(drC.map((v) => v.year)).sort((a, b) => a - b);
  const dv = (m, cat, y) => drC.find((v) => v.m === m && v.cat === cat && v.year === y)?.v;
  const drTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, head("医師", "下段は医療施設の従事者の数です（内数）。"), head("人口10万人あたりの医師数", "出典の表の値です。"),
      { label: "歯科医師" }, { label: "薬剤師" }, head("看護師", "2022年までの東京都統計年鑑の値です。"), head("准看護師", "2022年までの東京都統計年鑑の値です。")],
    rows: [...drYears].reverse().map((y) => [`${y}年`,
      `${n(dv("医師数", "総数", y))}<div class="cell-note">うち医療施設 ${n(dv("医師数", "医療施設の従事者", y))}</div>`,
      f1(dv("人口10万人あたりの医師数", "総数", y)), n(dv("歯科医師数", "総数", y)), n(dv("薬剤師数", "総数", y)),
      n(dv("看護師数", "総数", y)), n(dv("准看護師数", "総数", y))]),
  });
  const d24 = V.filter((v) => v.stat === "医師・歯科医師・薬剤師統計");
  const d24Date = d24[0]?.as_of;
  const d24W = byArea(d24);
  const d24Rank = rankWards(d24W, (r) => r.get("人口10万人あたりの医師数"));
  const d24Chart = BarChartH({
    label: `23区の人口10万人あたりの医師数（${jaDate(d24Date)}現在）`, fmt: (v) => f1(v),
    rows: d24Rank.list.map((r) => ({ name: wardName(r), v: r.get("人口10万人あたりの医師数"), mark: r.code === CHUO })),
  });
  const JUGYO = "医療施設などに従事する場所（従業地）の区で数えた数です。人口10万人あたりの値は出典の表の値です。";
  const d24Table = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の人口10万人あたりの医師数（${srcName(S, d24.find((v) => v.m === "人口10万人あたりの医師数"))}の値）を大きい順に並べた順位（${RANK}）`),
      { label: "区", cls: "l" }, head("医師", JUGYO), { label: "人口10万人あたり" }, head("歯科医師", JUGYO), { label: "人口10万人あたり " },
      head("薬剤師", JUGYO), { label: "人口10万人あたり  " }],
    rows: d24Rank.list.map((r) => [d24Rank.rank(r), esc(wardName(r)), n(r.get("医師数")), f1(r.get("人口10万人あたりの医師数")),
      n(r.get("歯科医師数")), f1(r.get("人口10万人あたりの歯科医師数")), n(r.get("薬剤師数")), f1(r.get("人口10万人あたりの薬剤師数"))]),
    rowClass: d24Rank.rowClass,
  });

  // 薬局（都の年報）と区の薬局の一覧
  const ph = V.filter((v) => v.stat === "福祉・衛生行政統計 年報");
  const phDates = uniq(ph.map((v) => v.as_of)).sort();
  const pg = (m, cat, area, d) => ph.find((v) => v.m === m && v.cat === cat && v.code === area && v.as_of === d)?.v;
  const phCols = [CHUO, KUBU].flatMap((code) => phDates.map((d) => ({ code, d })));
  const phTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "" }, ...phCols.map((c) => ({ label: `${c.code === CHUO ? "中央区" : "区部"} ${jaDate(c.d)}` }))],
    rows: [["薬局", "薬局数", "総数"], ["　地域連携薬局（再掲）", "薬局数", "地域連携薬局（再掲）"], ["　専門医療機関連携薬局（再掲）", "薬局数", "専門医療機関連携薬局（再掲）"],
      ["医薬品の店舗販売業", "医薬品の店舗販売業の数", "総数"]]
      .map(([label, m, cat]) => [esc(label), ...phCols.map((c) => n(pg(m, cat, c.code, c.d)))]),
  });
  const yk = F.filter((f) => f.kind === "薬局");
  const countBy = (list) => {
    const keys = (fl) => new Set(fl.map((f) => f.key)).size;
    return [...CHIIKI.map((c) => keys(list.filter((f) => f.chiiki === c))), keys(list)];
  };
  const ykCount = countBy(yk);
  const ykSrcName = S[yk[0]?.s]?.title?.replace(/（Excel）$/, "") ?? "";
  const ykTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, ...CHIIKI.map((c) => ({ label: c })),
      CalcHead("中央区", `薬局の数＝${ykSrcName}の薬局を、地域ごとに数えた数（地域は所在地の町名から当てはめたもの）`)],
    rows: [["薬局", ...ykCount.map(n)]],
  });
  const ykList = Disclosure(`薬局の一覧を開く（${n(yk.length)}件）`, DataTable({
    mode: "stack", columns: [{ label: "名称" }, { label: "所在地" }, head("地域", CHIIKI_TIP)],
    rows: [...yk].sort((a, b) => a.id.localeCompare(b.id)).map((f) => [esc(f.name), esc(`${f.address ?? ""}${f.detail?.detail ? `　${f.detail.detail}` : ""}`), esc(f.chiiki ?? "—")]),
  }), { cls: "kihon-more" });

  // 救急医療・休日の診療
  const EMG = ["休日応急診療所", "救急告示医療機関", "東京都指定二次救急医療機関", "東京都災害拠点病院", "東京都地域医療医師奨学金制度の指定医療機関"];
  const emg = facRows(F.filter((f) => EMG.includes(f.kind)));
  const fWhen = (f) => (/現在$/.test(f.time ?? "") ? f.time : /^区のオープンデータ/.test(f.time ?? "") && f.as_of ? `${jaDate(f.as_of)}に公開された一覧の掲載`
    : f.as_of ? `${jaDate(f.as_of)}の掲載` : "—");
  const emgTable = DataTable({
    mode: "stack",
    columns: [{ label: "名称" }, { label: "区分" }, { label: "内容" }, { label: "時点" }, { label: "所在地" }],
    rows: emg.map((f) => [esc(f.name), esc(f.kind),
      esc([f.detail?.beds ? `病床数${f.detail.beds}床` : "", f.detail?.detail ?? ""].filter(Boolean).join("・") || "—"),
      esc(fWhen(f)), esc(f.address ?? "—")]),
  });

  // 消防署・警察署
  const fire = F.filter((f) => f.kind === "消防署" || f.kind === "消防署の出張所")
    .sort((a, b) => (a.detail?.organization ?? "").localeCompare(b.detail?.organization ?? "") || kindOrder(a.kind) - kindOrder(b.kind) || a.id.localeCompare(b.id));
  const fireTable = DataTable({
    mode: "stack", columns: [{ label: "名称" }, { label: "種類" }, { label: "所在地" }, head("地域", CHIIKI_TIP)],
    rows: fire.map((f) => [esc(f.name), esc(f.kind), esc(f.address ?? "—"), esc(f.chiiki ?? "—")]),
  });
  const POL = ["警察署", "交番", "駐在所", "地域安全センター"];
  const pol = F.filter((f) => POL.includes(f.kind));
  const orgs = uniq(pol.filter((f) => f.kind === "警察署").sort((a, b) => a.id.localeCompare(b.id)).map((f) => f.detail?.organization));
  const pc = (org, kind) => pol.filter((f) => f.detail?.organization === org && f.kind === kind).length;
  const polRows = orgs.map((o) => [esc(o.replace(/^警視庁\s*/, "")), ...POL.slice(1).map((k) => n(pc(o, k)))]);
  polRows.push(["計", ...POL.slice(1).map((k) => n(pol.filter((f) => f.kind === k).length))]);
  const polTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [CalcHead("警察署", "この表の数＝下の一覧（警視庁の各警察署の「警察署の案内」「交番案内」のページ）の交番・駐在所・地域安全センターを、警察署・種類ごとに数えた数"),
      { label: "交番" }, { label: "駐在所" }, { label: "地域安全センター" }],
    rows: polRows, rowClass: (i) => (i === polRows.length - 1 ? "is-total" : ""),
  });
  const polList = Disclosure(`警察署・交番などの一覧を開く（${n(pol.length)}件）`, DataTable({
    mode: "stack", columns: [{ label: "名称" }, { label: "種類" }, { label: "所在地" }, head("地域", CHIIKI_TIP)],
    rows: facRows(pol).sort((a, b) => (a.detail?.organization ?? "").localeCompare(b.detail?.organization ?? "") || kindOrder(a.kind) - kindOrder(b.kind))
      .map((f) => [esc(f.name), esc(f.kind), esc(f.address ?? "—"), esc(f.chiiki ?? "—")]),
  }), { cls: "kihon-more" });
  const polWhen = uniq(pol.map((f) => f.as_of)).sort();

  const s2 = Section({
    id: "iryo", title: "医療・消防・警察",
    body: Head("医療施設の数の推移", `${medYears[0]}年〜${medYears[medYears.length - 1]}年の各10月1日現在`, SourcesTip(S, medC)) + medChart +
      medTable +
      Head("23区の医療施設の数", `${jaDate(m24Date)}現在。棒は人口10万人あたりの一般診療所数`,
        SourcesTip(S, m24.filter((v) => v.cat === "総数" && MED_M.includes(v.m)).concat(m24W.map((r) => popV(r.code, m24Pop)).filter(Boolean)))) + m24Chart + m24Table +
      Head("医師・歯科医師・薬剤師などの数", `${drYears.join("年・")}年の各12月31日現在`, SourcesTip(S, drC)) + drTable +
      Head("23区の医師・歯科医師・薬剤師の数", `${jaDate(d24Date)}現在。棒は人口10万人あたりの医師数`, SourcesTip(S, d24)) + d24Chart + d24Table +
      Head("薬局と医薬品の店舗販売業の数", `${phDates.map((d) => jaDate(d)).join("・")}現在`, SourcesTip(S, ph.filter((v) => v.code === CHUO || v.code === KUBU))) + phTable +
      Head("区内の薬局（区の一覧）", `${yk[0] ? jaDate(yk[0].as_of) : ""}現在`, facSrc(S, yk)) + ykTable + ykList +
      Head("救急医療機関の指定と休日の診療所", "時点は一覧ごとに記載しています", facSrc(S, emg)) + emgTable +
      Head("消防署と出張所", "東京消防庁の各消防署のページの掲載", facSrc(S, fire)) + fireTable +
      Head("警察署・交番・駐在所・地域安全センター", `各警察署のページの掲載（ページの更新日 ${polWhen.map((d) => jaDate(d)).join("・")}）`, facSrc(S, pol)) + polTable + polList,
  });

  // ======================================================== 3. その他の公共施設
  const NK = V.filter((v) => v.stat === "中央区政年鑑");
  const nk = (m, area, cat = "総数") => NK.find((v) => v.m === m && v.area === area && v.cat === cat);
  const nkv = (m, area, cat) => nk(m, area, cat)?.v;
  const AREAS = [...CHIIKI, "中央区"];
  const AREA_ROWS = [["区立公園の数（か所）", "区立公園数", false], ["区立公園の面積（㎡）", "区立公園面積", true],
    ["区立児童遊園の数（か所）", "区立児童遊園数", false], ["区立児童遊園の面積（㎡）", "区立児童遊園面積", true],
    ["緑地帯の数（か所）", "緑地帯の設置数", false], ["緑地帯の面積（㎡）", "緑地帯の面積", true], ["区民館の数（館）", "区民館数", false]];
  const parkV = NK.filter((v) => AREA_ROWS.some(([, m]) => m === v.m));
  const parkName = srcName(S, nk("区立公園面積", "中央区"));
  const areaTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("区分", `面積の下段の割合＝その地域の面積 ÷ 中央区の面積 × 100（いずれも${parkName}、2026年4月1日現在。${RND}）`),
      ...AREAS.map((a) => ({ label: a === "中央区" ? "中央区（計）" : a }))],
    rows: AREA_ROWS.map(([label, m, share]) => [
      m === "緑地帯の設置数" ? head(label, "浜町川緑道・月島川みどりの散歩道・箱崎河岸緑道・隅田川月島緑道・浜町河岸緑道を含みます。").labelHtml : esc(label),
      ...AREAS.map((a) => {
        const v = nkv(m, a), t = nkv(m, "中央区");
        return share && a !== "中央区" && v != null && t ? `${n(v)}<div class="cell-note">${pct((v / t) * 100, 1)}</div>` : n(v);
      })]),
  });
  const pt = (m, area = "中央区") => nk(m, area);
  const parkSumRows = [
    [esc("公園・児童遊園の数（区立・都立の計）"), pt("公園・児童遊園の数（区立・都立の計）")],
    [esc("公園・児童遊園の面積（区立・都立の計）"), pt("公園・児童遊園の面積（区立・都立の計）")],
    [head("区内の都立公園の数", "浜離宮恩賜庭園と海上公園（晴海ふ頭公園・晴海緑道公園）です。").labelHtml, pt("区内の都立公園数")],
    [esc("区内の都立公園の面積"), pt("区内の都立公園面積")],
    [esc("区民1人当たり公園面積（中央区）"), pt("区民1人当たり公園面積")],
    [head("区民1人当たり公園面積（23区）", "中央区政年鑑に掲載されている東京23区の値です。").labelHtml, pt("区民1人当たり公園面積", "区部")],
  ];
  const parkSumTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, { label: "値" }],
    rows: parkSumRows.map(([label, v]) => [label,
      v ? `${n(v.v)}${esc(v.unit)}${v.as_of && v.as_of !== "2026-04-01" ? `<div class="cell-note">${jaDate(v.as_of)}現在</div>` : ""}` : "—"]),
  });

  // 23区の公園（公園調書）
  const pk = V.filter((v) => v.stat === "公園調書");
  const pkYears = uniq(pk.map((v) => v.year)).sort((a, b) => a - b);
  const pkLast = pkYears[pkYears.length - 1];
  const pkDate = pk.find((v) => v.year === pkLast).as_of;
  const pkPopDate = `${pkLast}-01-01`;
  const pkW = byArea(pk.filter((v) => v.year === pkLast)).map((r) => ({ ...r, pop: pop(r.code, pkPopDate) }));
  const wardSum = pkW.filter((r) => r.code !== KUBU).reduce((a, r) => a + (r.get("公園面積") ?? 0), 0);
  const pkPer = (r) => (!r.pop ? null : (r.code === KUBU ? wardSum : r.get("公園面積")) / r.pop);
  const pkName = srcName(S, pk.find((v) => v.year === pkLast));
  const pkRank = rankWards(pkW, pkPer, 2);
  const pkChart = BarChartH({
    label: `23区の区民1人あたりの公園面積（${jaDate(pkDate)}現在の公園面積と${jaDate(pkPopDate)}現在の人口から計算）`, fmt: (v) => `${f2(v)}㎡`,
    rows: pkRank.list.map((r) => ({ name: wardName(r), v: pkPer(r), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const pkTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の区民1人あたりの公園面積を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "公園数" }, { label: "公園面積（㎡）" },
      CalcHead("区民1人あたりの公園面積（㎡）", `区民1人あたりの公園面積＝公園面積 ÷ 人口（公園面積は${pkName}、${jaDate(pkDate)}現在。人口は${popName}、`
        + `${jaDate(pkPopDate)}現在（外国人を含む）。区部は、23区の公園面積の和（${n(wardSum)}㎡）を区部の人口で割っています（出典の区部の公園面積には区部の外にある部分が含まれるため。表の区部の公園面積は出典の区部の値です）。小数第3位を四捨五入）`)],
    rows: pkRank.list.map((r) => [pkRank.rank(r), esc(wardName(r)), n(r.get("公園数")), n(r.get("公園面積")), f2(pkPer(r))]),
    rowClass: pkRank.rowClass,
  });
  const pkc = (m, cat, y) => pk.find((v) => v.code === CHUO && v.m === m && v.cat === cat && v.year === y)?.v;
  const pkTrend = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, { label: "公園数" }, { label: "公園面積（㎡）" }, { label: "うち区立の都市公園（㎡）" }, { label: "うち都立の都市公園（㎡）" }],
    rows: [...pkYears].reverse().map((y) => [`${y}年`, n(pkc("公園数", "総数", y)), n(pkc("公園面積", "総数", y)),
      n(pkc("公園面積", "区市町村立公園（都市公園）", y)), n(pkc("公園面積", "都立公園（都市公園）", y))]),
  });

  // 区民館の利用・区民施設の利用・スポーツ施設の利用・高齢者と障害者の施設
  const kmUse = NK.filter((v) => v.m === "区民館の利用件数");
  const kmRows = kmUse.filter((v) => v.cat !== "総数");
  const KM_NOTE = { 八丁堀区民館: "改築工事のため、2024年6月23日から2027年3月31日（予定）まで休館しています。" };
  const kmTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区民館" }, { label: "利用件数" }],
    rows: [...kmRows.map((v) => [`${esc(v.cat)}${KM_NOTE[v.cat] ? note(KM_NOTE[v.cat]) : ""}`, n(v.v)]),
      ["計", n(kmUse.find((v) => v.cat === "総数")?.v)]],
    rowClass: (i) => (i === kmRows.length ? "is-total" : ""),
  });

  // 「施設・項目・値」の表。区分（昼間・夜間など）のある指標は総数の行に内訳を添える
  const USE_NOTE = {
    "日本橋公会堂（日本橋劇場）|ホールの利用件数": "ホールは大規模改修のため、2024年6月から2025年10月まで休館していました。",
    "中央会館「銀座ブロッサム」|結婚式場の利用件数": "2026年3月31日に婚礼機能を廃止しています。",
    "総合スポーツセンター|一般公開日の個人利用者数": "改修工事のため、小体育室（2025年9月〜2026年4月）と第1・2会議室（2025年10月〜2026年4月）の利用を休止していました。",
    "学校体育館施設|開放の利用団体数": "日本橋中学校は、2025年7月から改築工事のため当面の間、開放を中止しています。",
    "学校校庭施設（テニスコートなど）|開放の利用団体数": "日本橋中学校は、2025年7月から改築工事のため当面の間、開放を中止しています。",
    "スポーツひろば（個人開放）|開放日数（各種目の延べ）": "施設・種目ごとの開放日数の和です（同じ学校の複数の種目は重ねて数えています）。",
    "地域コミュニティルーム|施設数": "町会・自治会などが自由に利用できる自主管理型の施設です。",
  };
  const useRows = (vals) => {
    const out = [];
    const seen = new Set();
    for (const v of vals) {
      const split = v.cat === "総数" || ["昼間", "夜間", "サッカー場", "野球場"].includes(v.cat);
      const [fac, item] = split ? [v.m.slice(0, v.m.indexOf("の")), v.m.slice(v.m.indexOf("の") + 1)] : [v.cat, v.m];
      const facName = v.m === "地域コミュニティルーム数" ? "地域コミュニティルーム" : fac;
      const itemName = v.m === "地域コミュニティルーム数" ? "施設数" : item;
      const key = `${facName}|${itemName}`;
      if (seen.has(key)) continue;
      seen.add(key);
      const parts = split ? vals.filter((x) => x.m === v.m && x.cat !== "総数") : [];
      const tot = split && v.cat !== "総数" ? vals.find((x) => x.m === v.m && x.cat === "総数") : v;
      const time = tot.as_of ? `${jaDate(tot.as_of)}現在` : "";
      out.push([esc(facName), `${esc(itemName)}${USE_NOTE[key] ? note(USE_NOTE[key]) : ""}`,
        `${n(tot.v)}${esc(tot.unit)}${parts.length ? `<div class="cell-note">${parts.map((x) => `${esc(x.cat)}${n(x.v)}`).join("・")}</div>` : ""}`
        + (time ? `<div class="cell-note">${time}</div>` : "")]);
    }
    // 同じ施設の行をまとめて並べる（施設が最初に出た順）
    const first = new Map();
    out.forEach((r, i) => { if (!first.has(r[0])) first.set(r[0], i); });
    return out.map((r, i) => [first.get(r[0]), i, r]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map((x) => x[2]);
  };
  const useTable = (vals) => DataTable({ mode: "stack", cls: "t-num", columns: [{ label: "施設", cls: "l" }, { label: "項目", cls: "l" }, { label: "値" }], rows: useRows(vals) });
  const civic = NK.filter((v) => /区民・地域振興/.test(v.tbl ?? "") && !/区民館/.test(v.m));
  const sports = NK.filter((v) => /スポーツ/.test(v.tbl ?? ""));

  const toku = NK.filter((v) => /^特別養護老人ホームの定員/.test(v.m));
  const tokuCats = uniq(toku.map((v) => v.cat));
  const tg = (m, cat) => toku.find((v) => v.m === m && v.cat === cat)?.v;
  const T1 = "特別養護老人ホームの定員（介護老人福祉施設）", T2 = "特別養護老人ホームの定員（短期入所生活介護）";
  const sum = (m) => tokuCats.reduce((a, c) => a + (tg(m, c) ?? 0), 0);
  const tokuName = "中央区政年鑑（令和8年版）第8編 特別養護老人ホーム・地域密着型特別養護老人ホームの表";
  const tokuDate = toku[0]?.as_of;
  const p65 = popV(CHUO, "2026-01-01", "65歳以上");
  const tokuTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "施設" }, { label: "定員（介護老人福祉施設）" }, { label: "定員（短期入所生活介護）" }],
    rows: [...tokuCats.map((c) => [`${esc(c)}${/地域密着型/.test(toku.find((v) => v.cat === c)?.tbl ?? "") ? `<div class="cell-note">地域密着型</div>` : ""}`,
      `${n(tg(T1, c))}人`, `${n(tg(T2, c))}人`]),
    [CalcHead("計", `計＝上の${tokuCats.length}施設の定員の和（${tokuName}、${jaDate(tokuDate)}現在）`).labelHtml, `${n(sum(T1))}人`, `${n(sum(T2))}人`],
    [CalcHead("65歳以上人口1,000人あたり", `65歳以上人口1,000人あたりの定員＝上の計 ÷ 中央区の65歳以上人口 × 1,000（定員は${tokuName}、${jaDate(tokuDate)}現在。`
      + `65歳以上人口は${srcName(S, p65)}、${jaDate(p65?.as_of)}現在（外国人を含む）。${RND}）`).labelHtml,
    `${f1((sum(T1) / p65?.v) * 1000)}人`, `${f1((sum(T2) / p65?.v) * 1000)}人`]],
    rowClass: (i) => (i === tokuCats.length ? "is-total" : ""),
  });
  const careV = NK.filter((v) => /^介護老人保健施設の定員|^障害者施設の定員/.test(v.m));
  const careTable = DataTable({
    mode: "stack", cls: "t-num",
    columns: [{ label: "施設", cls: "l" }, { label: "区分", cls: "l" }, { label: "定員" }],
    rows: careV.map((v) => [esc(v.cat), esc(v.m.replace(/^.*の定員（(.*)）$/, "$1")), `${n(v.v)}${esc(v.unit)}`]),
  });
  const elderUse = NK.filter((v) => /いきいき館|シニアセンター/.test(v.m));
  const elderTable = DataTable({
    mode: "stack", cls: "t-num",
    columns: [{ label: "施設", cls: "l" }, { label: "項目", cls: "l" }, { label: "値" }],
    rows: elderUse.map((v) => [esc(v.cat), esc(v.m.replace(/^いきいき館（敬老館）の|^シニアセンターの/, "")), `${n(v.v)}${esc(v.unit)}`]),
  });
  const fyTime = (vals) => uniq(vals.filter((v) => !v.as_of && v.year).map((v) => `${v.year}年度`)).join("・");

  const kokyoF = inGroup("kokyo");
  const s3 = Section({
    id: "kokyo", title: "その他の公共施設",
    body: Head("地域別の公園・児童遊園・緑地帯と区民館", "2026年4月1日現在（中央区政年鑑）", SourcesTip(S, parkV)) + areaTable +
      Head("公園の数・面積と区民1人当たり公園面積", "2026年4月1日現在（23区の区民1人当たり公園面積は2025年4月1日現在）",
        SourcesTip(S, parkSumRows.map(([, v]) => v).filter(Boolean))) + parkSumTable +
      Head("23区の公園の数と面積", `${jaDate(pkDate)}現在（公園調書）。棒は区民1人あたりの公園面積`,
        SourcesTip(S, pk.filter((v) => v.year === pkLast).concat(pkW.map((r) => popV(r.code, pkPopDate)).filter(Boolean)))) + pkChart + pkTable +
      Head("中央区の公園の数と面積の推移", `${pkYears[0]}年〜${pkLast}年の各4月1日現在（公園調書）`, SourcesTip(S, pk.filter((v) => v.code === CHUO))) + pkTrend +
      Head("区民館の利用件数", fyTime(kmUse), SourcesTip(S, kmUse)) + kmTable +
      Head("区民施設の利用", `${fyTime(civic)}（施設の数は2026年4月1日現在）`, SourcesTip(S, civic)) + useTable(civic) +
      Head("スポーツ施設の利用", fyTime(sports), SourcesTip(S, sports)) + useTable(sports) +
      Head("特別養護老人ホームの定員", `${jaDate(tokuDate)}現在（中央区政年鑑に掲載されている施設）`, SourcesTip(S, toku.concat(p65 ? [p65] : []))) + tokuTable +
      Head("介護老人保健施設と障害者施設の定員", `${jaDate(careV[0]?.as_of)}現在`, SourcesTip(S, careV)) + careTable +
      Head("高齢者施設の利用", fyTime(elderUse), SourcesTip(S, elderUse)) + elderTable +
      Head("その他の公共施設の一覧", "2026年9月30日に公開された一覧の掲載です（公園・児童遊園の名称と位置も同じ）", facSrc(S, kokyoF)) + facList(kokyoF),
  });

  // ======================================================== 4. 施設の地図
  const COLORS = SERIES;
  const onMap = F.filter((f) => f.lat != null && f.lon != null && f.chiiki !== "区外");
  const points = onMap.map((f) => ({ lon: f.lon, lat: f.lat, g: groupIndex(f.kind), title: `${f.name}（${f.kind}）` }));
  const labels = CHIIKI.map((c) => {
    const ps = onMap.filter((f) => f.chiiki === c);
    return ps.length ? { lon: ps.reduce((a, f) => a + f.lon, 0) / ps.length, lat: ps.reduce((a, f) => a + f.lat, 0) / ps.length, text: c } : null;
  }).filter(Boolean);
  const map = DotLegend(FACILITY_GROUPS.map((g, i) => ({ name: g.label, color: COLORS[i] }))) +
    FacilityMap({ rings: data.outline.rings, points, colors: COLORS, labels, label: "中央区の公共施設の地図（教育・文化、医療・消防・警察、その他の公共施設の位置）" });
  const mapSrc = SourcesTip(S, [{ s: data.outline.s, year: 2026 }, ...onMap.filter((f) => f.cs).map((f) => ({ s: f.cs, year: 0 }))]);

  // 種類別・地域別の施設の数
  const COLS = [...CHIIKI, "区外", ...(F.some((f) => !f.chiiki) ? [null] : [])];
  const cnt = (list) => {
    const k = (fl) => new Set(fl.map((f) => f.key)).size;
    return [...COLS.map((c) => k(list.filter((f) => f.chiiki === c))), k(list), k(list.filter((f) => f.lat != null && f.chiiki !== "区外"))];
  };
  const cntRows = [];
  const cntCls = [];
  for (const [gi, g] of FACILITY_GROUPS.entries()) {
    const gl = F.filter((f) => groupIndex(f.kind) === gi);
    const kinds = uniq(facRows(gl).map((f) => f.kind));
    for (const kd of kinds) { cntRows.push([`　${esc(kd)}`, ...cnt(gl.filter((f) => f.kind === kd)).map(n)]); cntCls.push(""); }
    cntRows.push([`${esc(g.label)}の計`, ...cnt(gl).map(n)]);
    cntCls.push("is-total");
  }
  const cntTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("種類", `${KIND_TIP}${CHIIKI_TIP}`),
      ...COLS.map((c) => (c ? { label: c } : head("地域不詳", "所在地に町名の記載がない施設です。"))),
      CalcHead("計", "この表の数＝各節の施設の一覧の行を、種類・地域ごとに数えた数（同じ施設が指定・一覧の種類ごとに複数の行にある場合〈聖路加国際病院など〉は、分類の計では1つと数えます）"),
      head("うち地図に示した数", "緯度・経度が出典にある区内の施設の数です。")],
    rows: cntRows, rowClass: (i) => cntCls[i],
  });
  const s4 = Section({
    id: "chizu", title: "施設の地図",
    body: Head("施設の位置", "上が北です。点にポインターを合わせると施設の名称を表示します",
      note("緯度・経度が出典にない施設（薬局・消防署・高等学校・大学・専修学校など）と区外の施設は、地図に示していません。") + mapSrc) +
      map + Head("種類別・地域別の施設の数", "上の各節の施設の一覧を数えたものです", facSrc(S, F)) + cntTable,
  });

  const toc = [["kyoiku", "教育・文化"], ["iryo", "医療・消防・警察"], ["kokyo", "その他の公共施設"], ["chizu", "施設の地図"]];
  const intro = `${Breadcrumb("中央区の基本情報", "施設")}
<h1 class="page-title">施設</h1>
<p class="page-lead">中央区の教育・文化、医療・消防・警察、公園・区民施設・高齢者施設などの公共施設について、国・東京都・中央区が公表している統計と施設の一覧から掲載しています。各表の時点は表ごとに記載しています。小学校・中学校の児童・生徒数の推移と保育所は「暮らし」のページに掲載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}</main>`;
}
