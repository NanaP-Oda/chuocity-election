import { esc, join, n, wardShort, addrHtml } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Breadcrumb } from "./SiteHeader.js";
import { Tip } from "./Tip.js";
import { LineChart, BarChartH, SERIES, MUTED } from "./Chart.js";
import { pct, head, CalcHead, srcName as srcName0, SourcesTip, Head } from "./KihonPage.js";

/** 出典の表の名前（計算した値の材料に書く）。人口・暮らしのページの srcName に、PDF・HTML の印も落とす */
const srcName = (S, v) => srcName0(S, v).replace(/（(?:PDF|HTML|CSV|Excel)）$/, "");

/**
 * 中央区の基本情報 › 安全・防災（kihon/bosai.html。刑法犯・火災・救急・救助・地震に関する地域危険度・避難場所と避難所・区の防災の備え）。
 * 数はすべて公的な統計・資料（警視庁・東京都・中央区）の値（dist/data/kihon/bosai.json ＝ pub.stat_value の分野「安全・防災」と
 * pub.facility。書き出しは tools/kihon_bosai.py）。人口あたりの分母は分野「人口」の住民基本台帳の人口（同じ JSON に入れてある）。
 * 人口・暮らしのページ（KihonPage.js・KurashiPage.js）と同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、
 * 割合・順位・人口あたり・地域の合計・数えた数など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料（どの表の、いつの値か）を書く。
 * 解釈・評価の言葉は書かない（数と比較だけ）。長い一覧（町丁別・施設の一覧）は開閉の中に。
 * 位置図は素の SVG（外の地図・タイルは使わない）。下地は手元に保存した国土数値情報の区の境界、点は出典の緯度・経度。
 */
const CHUO = "13102", KUBU = "13100";
const JUUKI = "住民基本台帳による東京都の世帯と人口";
const CRIME = "区市町村の町丁別、罪種別及び手口別認知件数";
const FIRE = "地域別火災の発生件数";
const AMB = "地域別種類別救急件数";
const RESCUE = "消防署別救助活動状況";
const RISK = "地震に関する地域危険度測定調査";
const EVAC = "震災時火災における避難場所及び避難道路等の指定";
const NENKAN = "中央区政年鑑";
/** 区のオープンデータの時点（区のオープンデータ一覧のファイル公開日。出典に時点の記載はない） */
const ODTIME = "中央区のオープンデータ（2026年9月30日公開）";
const NKTIME = "中央区政年鑑（令和8年版）の掲載";
/** 警察署の管内は「管内」の前でだけ折り返す（「中央警察署／管内」。語の途中で折れないように、列の幅を詰める） */
const policeHtml = (p) => (p ? `<span class="keep">${esc(p).replace(/管内$/, "<wbr>管内")}</span>` : "—");
const CHIIKI = ["京橋地域", "日本橋地域", "月島地域"];
const RND1 = "小数第2位を四捨五入";
/** 人口あたりの値は小数第2位まで出す（小数第3位を四捨五入） */
const RND2 = "小数第3位を四捨五入";
const RANK = "同じ値は同じ順位";
/** 人口あたりの分母の断り（計算した値のバルーンに必ず書く） */
const POP_NOTE = "分母は住民基本台帳の人口（区内に住む人の数）で、区内に通勤・通学する人や来訪者は含みません。";

/** 刑法犯の罪種と手口（出典の表の並び） */
const CRIME_KINDS = [
  ["凶悪犯", ["強盗", "その他"]],
  ["粗暴犯", ["凶器準備集合", "暴行", "傷害", "脅迫", "恐喝"]],
  ["侵入窃盗", ["金庫破り", "学校荒し", "事務所荒し", "出店荒し", "空き巣", "忍込み", "居空き", "その他"]],
  ["非侵入窃盗", ["自動車盗", "オートバイ盗", "自転車盗", "車上ねらい", "自販機ねらい", "工事場ねらい", "ひったくり", "すり", "置引き", "万引き", "その他"]],
  ["その他", ["詐欺", "占有離脱物横領", "その他知能犯", "賭博", "その他刑法犯"]],
];
/** 救急の事故の種別（東京都統計年鑑の表の並び） */
const AMB_KINDS = ["火災事故", "自然災害事故", "水難事故", "交通事故", "労働災害事故", "運動競技事故", "一般負傷", "加害", "自損行為",
  "急病", "転院搬送", "医師搬送", "資器材等輸送", "その他"];
/** 指定緊急避難場所の災害の種類（区のオープンデータの列の並び） */
const HAZARDS = ["洪水", "崖崩れ、土石流及び地滑り", "高潮", "地震", "津波", "大規模な火事", "内水氾濫", "火山現象"];

const wardName = (r) => wardShort(r.code === KUBU ? "区部" : r.area);
const fx = (v, d = 1) => (v == null || !Number.isFinite(v) ? "—" : v.toFixed(d));

/** 23区を値の大きい順に並べ、順位（同じ値は同じ順位）と区部の行を付ける（暮らしのページと同じ作り） */
function rankWards(rows, key) {
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}

/**
 * 位置図（素の SVG）。下地は区の境界（rings：[[経度, 緯度], …] の輪）、点は緯度・経度。北が上、距離の縮尺は緯度の cos で合わせる。
 * 背景の地図（道路・川など）は無い。点の番号は同じ節の一覧の番号と同じ。点に重ねた <title> でホバーすると名前が出る。
 * 高さを決めて幅いっぱいの箱に置き、縦横の比は保つ（縦に長い区なので、PC では幅を使い切らない）
 */
function PointMap({ rings, points, styles, label, height = 640 }) {
  const all = [...(rings ?? []).flat(), ...points.map((p) => [p.lon, p.lat])];
  if (!all.length) return "";
  const lon0 = Math.min(...all.map((p) => p[0])), lon1 = Math.max(...all.map((p) => p[0]));
  const lat0 = Math.min(...all.map((p) => p[1])), lat1 = Math.max(...all.map((p) => p[1]));
  const kx = Math.cos((((lat0 + lat1) / 2) * Math.PI) / 180);
  const PAD = 16, H = 600;
  const s = (H - PAD * 2) / (lat1 - lat0);                 // 1 度あたりの px（縦）
  const W = Math.round((lon1 - lon0) * kx * s + PAD * 2);
  const X = (lon) => PAD + (lon - lon0) * kx * s;
  const Y = (lat) => PAD + (lat1 - lat) * s;
  const ringPath = join(rings ?? [], (r) => `M${r.map(([lo, la]) => `${X(lo).toFixed(1)},${Y(la).toFixed(1)}`).join("L")}Z`);
  const base = ringPath ? `<path d="${ringPath}" fill="#f3f5f7" stroke="${MUTED}" stroke-width="1" fill-rule="evenodd"/>` : "";
  const mark = (p) => {
    const st = styles[p.style];
    const x = X(p.lon), y = Y(p.lat);
    const shape = st.shape === "square"
      ? `<rect x="${(x - 5).toFixed(1)}" y="${(y - 5).toFixed(1)}" width="10" height="10" fill="${st.color}" stroke="#fff" stroke-width="1"/>`
      : `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="5" fill="${st.color}" stroke="#fff" stroke-width="1"/>`;
    return `<g><title>${esc(`${p.label}　${p.name}`)}</title>${shape}` +
      `<text x="${(x + 7).toFixed(1)}" y="${(y + 4).toFixed(1)}" class="chart__val">${esc(p.label)}</text>` +
      `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="9" class="chart__hit"/></g>`;
  };
  // 縮尺（500m）。1 度の緯度を 111.32km とした目安
  const m500 = (500 / 111320) * s;
  const scale = `<line x1="${PAD}" x2="${(PAD + m500).toFixed(1)}" y1="${H - 10}" y2="${H - 10}" stroke="#5b636b" stroke-width="2"/>` +
    `<text x="${PAD}" y="${H - 16}" class="chart__reftext">500m</text>`;
  const legend = `<ul class="chart__legend">${join(Object.values(styles).filter((st) => points.some((p) => styles[p.style] === st)), (st) =>
    `<li><svg width="18" height="10" aria-hidden="true">${st.shape === "square"
      ? `<rect x="5" y="1" width="8" height="8" fill="${st.color}"/>` : `<circle cx="9" cy="5" r="4" fill="${st.color}"/>`}</svg>${esc(st.name)}</li>`)}</ul>`;
  return `<figure class="chart">${legend}<svg width="100%" height="${height}" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMinYMin meet" role="img" aria-label="${esc(label)}">` +
    `${base}${scale}${join(points, mark)}</svg></figure>`;
}

export function BosaiPage({ data }) {
  const V = data.values;
  const S = { ...data.sources };
  const F = data.facilities;
  const note = (v) => (v?.ni != null ? data.notes[v.ni] : "");
  const pick = (f) => V.filter(f);
  const byStat = (stat) => V.filter((v) => v.stat === stat && v.field === "安全・防災");

  // ---------------- 人口あたりの分母（分野「人口」の住民基本台帳。各年1月1日現在）
  const popV = pick((v) => v.field === "人口" && v.stat === JUUKI);
  const popOf = (code, y) => popV.find((v) => v.code === code && v.as_of === `${y}-01-01`);
  const pop = (code, y) => popOf(code, y)?.v;
  const popName = srcName(S, popV[0]);

  // ======================================================== 1. 刑法犯の認知件数
  const cr = byStat(CRIME);
  const crFull = [...new Set(cr.filter((v) => v.pe?.endsWith("-12-31")).map((v) => v.year))].sort((a, b) => a - b);
  const crPart = cr.find((v) => !v.pe?.endsWith("-12-31"));
  const crPartY = crPart?.year;
  const crPartLabel = crPart ? `${crPartY}年1〜${Number(crPart.pe.slice(5, 7))}月` : "";
  const crLast = crFull[crFull.length - 1];
  const crW = (code, y, cat = "総数") => cr.find((v) => v.lvl === "区" && v.code === code && v.year === y && v.cat === cat)?.v;
  const crC = (y, cat) => crW(CHUO, y, cat);
  const crPer = (code, y) => (crW(code, y) == null || !pop(code, y + 1) ? null : (crW(code, y) / pop(code, y + 1)) * 1000);
  const crName = `各年の警視庁「${CRIME}」`;
  const crYears = [...(crPart ? [crPartY] : []), ...[...crFull].reverse()];   // 新しい年から（年の途中の値を一番上に）
  const yLabel = (y) => (y === crPartY && crPart ? crPartLabel : `${y}年`);
  const MAJ = CRIME_KINDS.map(([m]) => m);
  const crPerFormula = `人口千人あたり＝中央区の刑法犯の認知件数（総数）÷ 翌年1月1日現在の中央区の人口 × 1,000（認知件数は${crName}、`
    + `人口は${popName}。${RND2}）。${POP_NOTE}${crPart ? `${crPartLabel}は年の途中の値のため計算していません。` : ""}`;
  const crTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年", `各年1月1日から12月31日までの認知件数です。警視庁の公表時点の暫定値です。${crPart ? `${crPartLabel}は${crPartLabel.replace(/^\d+年/, "")}の累計で、年の途中の値です。` : ""}`),
      { label: "総数" }, ...MAJ.map((m) => (m === "その他"
        ? head("その他", "詐欺・占有離脱物横領・その他の知能犯・賭博・その他の刑法犯の計です。")
        : { label: m })),
      CalcHead("人口千人あたり", crPerFormula)],
    rows: crYears.map((y) => [yLabel(y), n(crC(y, "総数")), ...MAJ.map((m) => n(crC(y, `${m}計`))),
      y === crPartY ? "—" : fx(crPer(CHUO, y), 2)]),
  });
  const crChart = LineChart({
    label: `中央区の刑法犯の認知件数の推移（${crFull[0]}年〜${crLast}年、各年1〜12月）`,
    fmt: (v) => `${n(v)}件`,
    series: [
      { name: "総数", color: SERIES[0], pts: crFull.map((y) => ({ x: y, y: crC(y, "総数") })) },
      { name: "非侵入窃盗", color: SERIES[1], pts: crFull.map((y) => ({ x: y, y: crC(y, "非侵入窃盗計") })) },
      { name: "その他", color: SERIES[2], pts: crFull.map((y) => ({ x: y, y: crC(y, "その他計") })) },
    ],
  });

  // 罪種・手口別（中央区）
  const shareFormula = `下段の割合＝その罪種の認知件数 ÷ 認知件数の総数 × 100（いずれも${crLast}年の警視庁「${CRIME}」の中央区の値。${RND1}）`;
  const kindRows = [];
  for (const [maj, minors] of CRIME_KINDS) {
    kindRows.push({ label: `${maj}（計）`, cat: `${maj}計`, major: true });
    for (const mi of minors) kindRows.push({ label: `　${mi}`, cat: `${maj}${mi}` });
  }
  const kindTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "罪種・手口" }, ...[...crFull].reverse().map((y) => (y === crLast ? CalcHead(`${y}年`, shareFormula) : { label: `${y}年` })),
      ...(crPart ? [{ label: crPartLabel }] : [])],
    rows: [
      ...kindRows.map((r) => [esc(r.label), ...[...crFull].reverse().map((y) => (y === crLast && r.major
        ? `${n(crC(y, r.cat))}<div class="cell-note">${pct((crC(y, r.cat) / crC(y, "総数")) * 100, 1)}</div>` : n(crC(y, r.cat)))),
        ...(crPart ? [n(crC(crPartY, r.cat))] : [])]),
      ["総数", ...[...crFull].reverse().map((y) => n(crC(y, "総数"))), ...(crPart ? [n(crC(crPartY, "総数"))] : [])],
    ],
    rowClass: (i) => (i === kindRows.length ? "is-total" : kindRows[i]?.major ? "is-total" : ""),
  });

  // 地域別（町丁の値を京橋・日本橋・月島で足した計算した値）
  const crT = cr.filter((v) => v.lvl === "町丁" && v.cat === "総数");
  const chochoOf = new Map(data.chocho.map((c) => [c.cc, c]));
  const chochoSrc = srcName(S, { s: data.chocho.find((c) => c.s)?.s });
  /** 町丁と地域の対応の出典（区の町丁別集計。出典のバルーンに足す） */
  const chochoV = [...new Set(data.chocho.map((c) => c.s).filter(Boolean))].map((s) => ({ s, year: 2026 }));
  const allY = [...[...crFull], ...(crPart ? [crPartY] : [])];
  const areaSum = (chiiki, y) => crT.filter((v) => v.year === y && v.cc && chochoOf.get(v.cc)?.chiiki === chiiki).reduce((a, v) => a + v.v, 0);
  const fumei = (y) => crT.find((v) => v.year === y && !v.cc)?.v;
  const areaTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("地域", `地域の件数＝その地域に属する町丁の認知件数（総数）の合計（${crName}の町丁の行。町丁と地域の対応は${chochoSrc}。`
      + "出典の表に行の無い町丁は足していません）。町丁不詳と中央区（計）は出典の表の値です。"),
      ...allY.map((y) => ({ label: yLabel(y) }))],
    rows: [
      ...CHIIKI.map((c) => [esc(c), ...allY.map((y) => n(areaSum(c, y)))]),
      ["町丁不詳", ...allY.map((y) => n(fumei(y) ?? 0))],
      ["中央区（計）", ...allY.map((y) => n(crC(y, "総数")))],
    ],
    rowClass: (i) => (i === CHIIKI.length + 1 ? "is-total" : ""),
  });
  // 町丁別（出典の表の値。行の無い町丁は「—」）
  const ccList = [...new Set(crT.filter((v) => v.cc).map((v) => v.cc))]
    .sort((a, b) => CHIIKI.indexOf(chochoOf.get(a)?.chiiki) - CHIIKI.indexOf(chochoOf.get(b)?.chiiki) || a.localeCompare(b));
  const ccTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "地域", cls: "l" }, head("町丁", "出典の表に行の無い年は「—」としています（0件とは限りません）。"), ...allY.map((y) => ({ label: yLabel(y) }))],
    rows: ccList.map((cc) => [esc(chochoOf.get(cc)?.chiiki ?? ""), esc(chochoOf.get(cc)?.name ?? cc),
      ...allY.map((y) => n(crT.find((v) => v.cc === cc && v.year === y)?.v))]),
  });

  // 23区（最新の年）
  const crWards = cr.filter((v) => v.lvl === "区" && v.year === crLast && v.cat === "総数").map((v) => ({ code: v.code, area: v.area, v: v.v }));
  const crRank = rankWards(crWards, (r) => r.v);
  const crBar = BarChartH({
    label: `23区の刑法犯の認知件数（${crLast}年1〜12月）`, fmt: (v) => `${n(v)}件`,
    rows: crRank.list.map((r) => ({ name: wardName(r), v: r.v, mark: r.code === CHUO })),
  });
  const crWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の刑法犯の認知件数（${crLast}年、警視庁「${CRIME}」の値）を多い順に並べた順位（${RANK}）`),
      { label: "区", cls: "l" }, { label: "認知件数" },
      CalcHead("人口千人あたり", `人口千人あたり＝各区の刑法犯の認知件数（${crLast}年）÷ ${crLast + 1}年1月1日現在の各区の人口 × 1,000（認知件数は${crLast}年の警視庁「${CRIME}」、人口は${popName}。${RND2}）。${POP_NOTE}`)],
    rows: crRank.list.map((r) => [crRank.rank(r), esc(wardName(r)), n(r.v), fx(crPer(r.code, crLast), 2)]),
    rowClass: crRank.rowClass,
  });
  const crChuoSrc = cr.filter((v) => v.lvl === "区" && v.code === CHUO && v.cat === "総数");
  const s1 = Section({
    id: "hanzai", title: "刑法犯の認知件数",
    body: Head("中央区の刑法犯の認知件数の推移", `${crFull[0]}年〜${crLast}年（各年1〜12月）${crPart ? `と${crPartLabel}の累計` : ""}。警察が発生を認知した件数。グラフは${crFull[0]}年〜${crLast}年`,
      SourcesTip(S, crChuoSrc.concat(popOf(CHUO, crLast + 1) ?? []))) + crChart + crTable +
      Head("罪種・手口別の認知件数", `${crFull[0]}年〜${crLast}年（各年1〜12月）${crPart ? `と${crPartLabel}の累計` : ""}。中央区`, SourcesTip(S, crChuoSrc)) +
      Disclosure("罪種・手口別の表を開く", kindTable, { cls: "kihon-more" }) +
      Head("地域別の認知件数", `${crFull[0]}年〜${crLast}年（各年1〜12月）${crPart ? `と${crPartLabel}の累計` : ""}`, SourcesTip(S, crT.concat(crChuoSrc, chochoV).sort((a, b) => a.year - b.year))) + areaTable +
      Disclosure(`町丁別の表を開く（${ccList.length}町丁）`, ccTable, { cls: "kihon-more" }) +
      Head("23区の刑法犯の認知件数", `${crLast}年1〜12月。棒は認知件数`,
        SourcesTip(S, cr.filter((v) => v.lvl === "区" && v.year === crLast && v.cat === "総数").concat(popV.filter((v) => v.as_of === `${crLast + 1}-01-01`)))) +
      crBar + crWardTable,
  });

  // ======================================================== 2. 火災
  const fi = byStat(FIRE);
  const fiYears = [...new Set(fi.filter((v) => v.code === CHUO).map((v) => v.year))].sort((a, b) => a - b);
  const fiLast = fiYears[fiYears.length - 1];
  const fv = (m, cat, y, code = CHUO) => fi.find((v) => v.m === m && v.cat === cat && v.year === y && v.code === code)?.v;
  const fiName = (y) => srcName(S, fi.find((v) => v.code === CHUO && v.year === y));
  const fiPer = (code, y) => (fv("火災の発生件数", "総数", y, code) == null || !pop(code, y + 1) ? null
    : (fv("火災の発生件数", "総数", y, code) / pop(code, y + 1)) * 10000);
  const fiTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, { label: "発生件数" }, ...["建物", "車両", "船舶", "林野", "その他"].map((c) => ({ label: c })),
      CalcHead("人口1万人あたり", `人口1万人あたり＝中央区の火災の発生件数（総数）÷ 翌年1月1日現在の中央区の人口 × 10,000（発生件数は各年の東京都統計年鑑 20-17、`
        + `人口は${popName}。${RND2}）。${POP_NOTE}`)],
    rows: [...fiYears].reverse().map((y) => [`${y}年`, n(fv("火災の発生件数", "総数", y)),
      ...["建物", "車両", "船舶", "林野", "その他"].map((c) => n(fv("火災の発生件数", c, y))), fx(fiPer(CHUO, y), 2)]),
  });
  const fiDmgTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, head("死者", "死傷者には消防吏員・消防団員を含みます（出典の表の注）。"), { label: "傷者" },
      { label: "全損の被災世帯" }, { label: "半損の被災世帯" }, { label: "小損の被災世帯" },
      { label: "建物の被災延面積（㎡）" }, { label: "損害見積額（千円）" }],
    rows: [...fiYears].reverse().map((y) => [`${y}年`, n(fv("火災の死傷者数", "死者", y)), n(fv("火災の死傷者数", "傷者", y)),
      n(fv("火災の被災世帯数", "全損", y)), n(fv("火災の被災世帯数", "半損", y)), n(fv("火災の被災世帯数", "小損", y)),
      n(fv("火災の被災延面積", "建物", y)), n(fv("火災の損害見積額", "総数", y))]),
  });
  const fiChart = LineChart({
    label: `中央区の火災の発生件数の推移（${fiYears[0]}年〜${fiLast}年、各年1〜12月）`, fmt: (v) => `${n(v)}件`,
    series: [
      { name: "発生件数（総数）", color: SERIES[0], pts: fiYears.map((y) => ({ x: y, y: fv("火災の発生件数", "総数", y) })) },
      { name: "建物", color: SERIES[1], pts: fiYears.map((y) => ({ x: y, y: fv("火災の発生件数", "建物", y) })) },
    ],
  });
  const fiW = fi.filter((v) => v.year === fiLast && v.m === "火災の発生件数" && v.cat === "総数" && (v.lvl === "区" || v.lvl === "区部"))
    .map((v) => ({ code: v.code, area: v.area, v: v.v }));
  const fiRank = rankWards(fiW, (r) => r.v);
  const fiBar = BarChartH({
    label: `23区の火災の発生件数（${fiLast}年1〜12月）`, fmt: (v) => `${n(v)}件`,
    rows: fiRank.list.filter((r) => r.code !== KUBU).map((r) => ({ name: wardName(r), v: r.v, mark: r.code === CHUO })),
  });
  const fiWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の火災の発生件数（${fiLast}年、${fiName(fiLast)}の値）を多い順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "発生件数" }, CalcHead("人口1万人あたり", `人口1万人あたり＝各区の火災の発生件数（${fiLast}年）÷ ${fiLast + 1}年1月1日現在の各区の人口 × 10,000`
        + `（発生件数は${fiName(fiLast)}、人口は${popName}。${RND2}）。${POP_NOTE}`),
      { label: "死者" }, { label: "傷者" }],
    rows: fiRank.list.map((r) => [fiRank.rank(r), esc(wardName(r)), n(r.v), fx(fiPer(r.code, fiLast), 2),
      n(fv("火災の死傷者数", "死者", fiLast, r.code)), n(fv("火災の死傷者数", "傷者", fiLast, r.code))]),
    rowClass: fiRank.rowClass,
  });
  const fiChuo = fi.filter((v) => v.code === CHUO);
  const s2 = Section({
    id: "kasai", title: "火災",
    body: Head("中央区の火災の発生件数", `${fiYears[0]}年〜${fiLast}年（各年1〜12月）`, SourcesTip(S, fiChuo.concat(popV.filter((v) => v.code === CHUO && v.year > fiYears[0] && v.year <= fiLast + 1)))) +
      fiChart + fiTable +
      Head("中央区の火災による死傷者と損害", `${fiYears[0]}年〜${fiLast}年（各年1〜12月）`, SourcesTip(S, fiChuo)) + fiDmgTable +
      Head("23区の火災の発生件数", `${fiLast}年1〜12月。棒は発生件数`,
        SourcesTip(S, fi.filter((v) => v.year === fiLast && v.lvl !== "都").concat(popV.filter((v) => v.as_of === `${fiLast + 1}-01-01`)))) + fiBar + fiWardTable,
  });

  // ======================================================== 3. 救急
  const am = byStat(AMB);
  const amYears = [...new Set(am.filter((v) => v.code === CHUO).map((v) => v.year))].sort((a, b) => a - b);
  const amLast = amYears[amYears.length - 1];
  const av = (cat, y, code = CHUO) => am.find((v) => v.cat === cat && v.year === y && v.code === code)?.v;
  const amName = (y) => srcName(S, am.find((v) => v.code === CHUO && v.year === y));
  const amPer = (code, y) => (av("総数", y, code) == null || !pop(code, y + 1) ? null : (av("総数", y, code) / pop(code, y + 1)) * 1000);
  const amKinds = [...AMB_KINDS.filter((k) => am.some((v) => v.cat === k)), ...[...new Set(am.map((v) => v.cat))].filter((k) => k !== "総数" && !AMB_KINDS.includes(k))];
  const amRev = [...amYears].reverse();
  const amTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("事故の種別", "東京消防庁が扱った救急出場の件数です（出典の表の注）。"),
      ...amRev.map((y) => (y === amLast
        ? CalcHead(`${y}年`, `下段の割合＝その種別の救急出場件数 ÷ 救急出場件数の総数 × 100（いずれも${amName(y)}、${y}年の中央区の値。${RND1}）`)
        : { label: `${y}年` }))],
    rows: [
      ...amKinds.map((k) => [esc(k), ...amRev.map((y) => (y === amLast
        ? `${n(av(k, y))}<div class="cell-note">${pct((av(k, y) / av("総数", y)) * 100, 1)}</div>` : n(av(k, y))))]),
      ["総数", ...amRev.map((y) => n(av("総数", y)))],
      [CalcHead("人口千人あたり", `人口千人あたり＝中央区の救急出場件数（総数）÷ 翌年1月1日現在の中央区の人口 × 1,000（件数は各年の東京都統計年鑑 20-19、`
        + `人口は${popName}。${RND2}）。${POP_NOTE}`).labelHtml, ...amRev.map((y) => fx(amPer(CHUO, y), 2))],
    ],
    rowClass: (i) => (i === amKinds.length ? "is-total" : ""),
  });
  const amChart = LineChart({
    label: `中央区の救急出場件数の推移（${amYears[0]}年〜${amLast}年、各年1〜12月）`, fmt: (v) => `${n(v)}件`,
    series: [
      { name: "総数", color: SERIES[0], pts: amYears.map((y) => ({ x: y, y: av("総数", y) })) },
      { name: "急病", color: SERIES[1], pts: amYears.map((y) => ({ x: y, y: av("急病", y) })) },
      { name: "一般負傷", color: SERIES[2], pts: amYears.map((y) => ({ x: y, y: av("一般負傷", y) })) },
    ],
  });
  const amW = am.filter((v) => v.year === amLast && v.cat === "総数" && (v.lvl === "区" || v.lvl === "区部")).map((v) => ({ code: v.code, area: v.area, v: v.v }));
  const amRank = rankWards(amW, (r) => r.v);
  const amWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の救急出場件数（${amLast}年、${amName(amLast)}の値）を多い順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "救急出場件数" }, CalcHead("人口千人あたり", `人口千人あたり＝各区の救急出場件数（${amLast}年）÷ ${amLast + 1}年1月1日現在の各区の人口 × 1,000`
        + `（件数は${amName(amLast)}、人口は${popName}。${RND2}）。${POP_NOTE}`),
      { label: "急病" }, { label: "一般負傷" }, { label: "交通事故" }],
    rows: amRank.list.map((r) => [amRank.rank(r), esc(wardName(r)), n(r.v), fx(amPer(r.code, amLast), 2),
      n(av("急病", amLast, r.code)), n(av("一般負傷", amLast, r.code)), n(av("交通事故", amLast, r.code))]),
    rowClass: amRank.rowClass,
  });
  const s3 = Section({
    id: "kyukyu", title: "救急",
    body: Head("中央区の事故の種別ごとの救急出場件数", `${amYears[0]}年〜${amLast}年（各年1〜12月）`,
      SourcesTip(S, am.filter((v) => v.code === CHUO).concat(popV.filter((v) => v.code === CHUO && v.year > amYears[0] && v.year <= amLast + 1)))) +
      amChart + amTable +
      Head("23区の救急出場件数", `${amLast}年1〜12月`,
        SourcesTip(S, am.filter((v) => v.year === amLast && v.lvl !== "都").concat(popV.filter((v) => v.as_of === `${amLast + 1}-01-01`)))) + amWardTable,
  });

  // ======================================================== 4. 救助
  const rs = byStat(RESCUE);
  const stations = [...new Set(rs.map((v) => v.area))];
  const rsYears = [...new Set(rs.map((v) => v.year))].sort((a, b) => a - b);
  const rsLast = rsYears[rsYears.length - 1];
  const rv = (st, m, cat, y) => rs.find((v) => v.area === st && v.m === m && v.cat === cat && v.year === y)?.v;
  const rsSum = (m, cat, y) => stations.reduce((a, st) => a + (rv(st, m, cat, y) ?? 0), 0);
  const rsName = srcName(S, rs.find((v) => v.year === rsLast));
  const sumLabel = (yTxt) => CalcHead(`${stations.length}署の合計`, `${stations.length}署の合計＝${stations.join("・")}の値の和（${yTxt}）。`
    + "出典の表は消防署ごとの値で、区の値ではありません（消防署の管轄区域は東京消防庁の消防署の区域です）。").labelHtml;
  const RCATS = ["死亡", "重症", "中等症", "軽症", "無症"];
  const rsCols = (get) => [n(get("救助活動の出場件数", "総数")), n(get("救助活動の出場件数", "うち従事")), n(get("救助人員", "総数")),
    ...RCATS.map((c) => n(get("救助人員", c))), n(get("誘導人員", "総数"))];
  const rsTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("消防署", "中央区内にある3つの消防署です。出典の表は消防署ごとの値で、区の値ではありません。"),
      { label: "出場件数" }, { label: "うち従事" }, { label: "救助人員" }, ...RCATS.map((c) => ({ label: c })), { label: "誘導人員" }],
    rows: [...stations.map((st) => [esc(st), ...rsCols((m, c) => rv(st, m, c, rsLast))]),
      [sumLabel(`${rsLast}年、${rsName}`), ...rsCols((m, c) => rsSum(m, c, rsLast))]],
    rowClass: (i) => (i === stations.length ? "is-total" : ""),
  });
  const rsYearTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, ...stations.map((st) => ({ label: st })), { label: `${stations.length}署の合計`, labelHtml: sumLabel("各年の東京都統計年鑑 20-16") }],
    rows: [...rsYears].reverse().map((y) => [`${y}年`,
      ...stations.map((st) => `${n(rv(st, "救助活動の出場件数", "総数", y))}<div class="cell-note">救助人員 ${n(rv(st, "救助人員", "総数", y))}</div>`),
      `${n(rsSum("救助活動の出場件数", "総数", y))}<div class="cell-note">救助人員 ${n(rsSum("救助人員", "総数", y))}</div>`]),
  });
  const s4 = Section({
    id: "kyujo", title: "救助",
    body: Head("消防署別の救助活動", `${rsLast}年1〜12月。救助人員は傷病の程度別`, SourcesTip(S, rs.filter((v) => v.year === rsLast))) + rsTable +
      Head("消防署別の救助活動の出場件数の推移", `${rsYears[0]}年〜${rsLast}年（各年1〜12月）。上段は出場件数、下段は救助人員`, SourcesTip(S, rs)) + rsYearTable,
  });

  // ======================================================== 5. 地震に関する地域危険度
  const rk = byStat(RISK);
  const rkCC = [...new Set(rk.map((v) => v.cc))]
    .sort((a, b) => CHIIKI.indexOf(chochoOf.get(a)?.chiiki) - CHIIKI.indexOf(chochoOf.get(b)?.chiiki) || a.localeCompare(b));
  const rget = (cc, m) => rk.find((v) => v.cc === cc && v.m === m)?.v;
  const ground = (cc) => (note(rk.find((v) => v.cc === cc)).match(/地盤分類：([^。]+)/) ?? [])[1] ?? "";
  const rkTime = rk[0]?.time ?? "";
  /** 「地域危険度一覧表の見方」（順位・ランク・係数の説明の出典） */
  const MIKATA = Object.keys(S).find((id) => /mikata\.pdf/.test(S[id].url));
  const rkSrc = rk.slice(0, 1).concat(MIKATA ? [{ s: MIKATA, year: 2022 }] : []);
  const rkName = srcName(S, rk[0]);
  const TYPES = [["建物倒壊危険度", "建物倒壊危険量"], ["火災危険度", "火災危険量"], ["総合危険度", "総合危険量"]];
  const rankDef = "ランクは、都内の市街化区域の5,192町丁目を危険量の大きい順に並べた順位に基づく5段階の相対評価で、5が危険性の高い側です。"
    + "順位は数が小さいほど危険量が大きいことを示します（出典「地域危険度一覧表の見方」）。";
  const RANKS = [5, 4, 3, 2, 1];
  const cnt = (m, r, chiiki = null) => rkCC.filter((cc) => rget(cc, m) === r && (!chiiki || chochoOf.get(cc)?.chiiki === chiiki)).length;
  const rkCountTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("ランク", rankDef), ...TYPES.map(([t]) => CalcHead(t, `町丁目の数＝中央区の${rkCC.length}町丁目のうち、${t}のランクがその値の町丁目の数（${rkName}の値を数えた数）`))],
    rows: [...RANKS.map((r) => [`ランク${r}`, ...TYPES.map(([t]) => n(cnt(`${t}のランク`, r)))]),
      ["計", ...TYPES.map(([t]) => n(rkCC.filter((cc) => rget(cc, `${t}のランク`) != null).length))]],
    rowClass: (i) => (i === RANKS.length ? "is-total" : ""),
  });
  const rkAreaTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("総合危険度", rankDef), ...CHIIKI.map((c) => CalcHead(c, `町丁目の数＝${c}の町丁目のうち、総合危険度のランクがその値の町丁目の数（${rkName}の値を数えた数。町丁と地域の対応は${chochoSrc}）`)),
      { label: "中央区" }],
    rows: [...RANKS.map((r) => [`ランク${r}`, ...CHIIKI.map((c) => n(cnt("総合危険度のランク", r, c))), n(cnt("総合危険度のランク", r))]),
      ["計", ...CHIIKI.map((c) => n(rkCC.filter((cc) => chochoOf.get(cc)?.chiiki === c).length)), n(rkCC.length)]],
    rowClass: (i) => (i === RANKS.length ? "is-total" : ""),
  });
  const rkCell = (cc, t, q) => `${n(rget(cc, `${t}のランク`))}<div class="cell-note">${n(rget(cc, `${t}の順位`))}位・${n(rget(cc, q))}</div>`;
  const rkTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "地域", cls: "l" }, { label: "町丁目", cls: "l" }, head("地盤分類", "出典の表の地盤分類です。"),
      ...TYPES.map(([t]) => head(t, `上段はランク、下段は順位と危険量（棟/ha）です。${rankDef}`)),
      head("災害時活動困難係数", "道路等の整備状況による、災害時の活動の困難さを表す係数です。総合危険量は、建物倒壊危険量と火災危険量を合算し、この係数を掛けて測定しています（出典「地域危険度一覧表の見方」）。")],
    rows: rkCC.map((cc) => [esc(chochoOf.get(cc)?.chiiki ?? ""), esc(chochoOf.get(cc)?.name ?? cc), esc(ground(cc)),
      ...TYPES.map(([t, q]) => rkCell(cc, t, q)), n(rget(cc, "災害時活動困難係数"))]),
  });
  const s5 = Section({
    id: "kikendo", title: "地震に関する地域危険度",
    body: Head("危険度のランク別の町丁目の数", `${esc(rkTime)}。東京都が町丁目ごとに測定した値`, SourcesTip(S, rkSrc)) + rkCountTable +
      Head("地域別の総合危険度のランク", esc(rkTime), SourcesTip(S, rkSrc.concat(chochoV))) + rkAreaTable +
      Head("町丁目別の地域危険度", esc(rkTime), SourcesTip(S, rkSrc)) +
      Disclosure(`町丁目別の表を開く（${rkCC.length}町丁目）`, rkTable, { cls: "kihon-more" }),
  });

  // ======================================================== 6. 避難場所と避難所
  const nk = byStat(NENKAN);
  const nkGet = (m, cat = "総数") => nk.find((v) => v.m === m && v.cat === cat);
  const shelterCount = [["防災拠点（避難所）", nkGet("指定避難所の数", "防災拠点（避難所）")], ["副拠点", nkGet("指定避難所の数", "副拠点")],
    ["福祉避難所など", nkGet("指定避難所の数", "福祉避難所など")], ["広域避難場所", nkGet("広域避難場所の数")]].filter(([, v]) => v);
  const countTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "種類" }, { label: "数" }],
    rows: shelterCount.map(([label, v]) => [label === "福祉避難所など"
      ? head(label, "態勢が整い次第、順次開設する避難所です（出典の記載）。").labelHtml
      : label === "広域避難場所" ? head(label, "東京都が指定する避難場所です（出典の記載）。").labelHtml : esc(label), `${n(v.v)}か所`]),
  });

  // 指定緊急避難場所（区のオープンデータ）。番号は位置図と同じ
  const ev = F.filter((f) => f.kind === "指定緊急避難場所")
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || a.name.localeCompare(b.name, "ja"));
  const hz = (f) => (f.detail.hazards ?? "").split("・").filter(Boolean);
  const hzCols = HAZARDS.filter((h) => ev.some((f) => hz(f).includes(h)));
  const isWide = (f) => hz(f).length === 1 && hz(f)[0] === "大規模な火事";
  const styleOf = (f) => (f.detail.designated_shelter === "1" ? "dual" : isWide(f) ? "wide" : "other");
  const evStyles = {
    dual: { name: "指定避難所を兼ねる場所", color: SERIES[0], shape: "circle" },
    other: { name: "指定避難所を兼ねない場所", color: SERIES[2], shape: "circle" },
    wide: { name: "大規模な火事の避難場所", color: SERIES[1], shape: "square" },
  };
  const evSrc = ev.map((f) => ({ s: f.s, year: 2026 }));
  const evTime = ODTIME;
  const N03 = data.boundary?.source;
  if (N03) S.N03 = { ...N03, archive_url: null };
  const evMap = PointMap({
    rings: data.boundary?.rings, styles: evStyles, label: "中央区の指定緊急避難場所の位置図",
    points: ev.filter((f) => f.lat != null).map((f) => ({ lon: f.lon, lat: f.lat, label: String(ev.indexOf(f) + 1), name: f.name, style: styleOf(f) })),
  });
  const evTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("番号", "位置図の番号です。"), { label: "名称", cls: "l" }, { label: "地域", cls: "l" },
      ...hzCols.map((h) => ({ label: h })),
      head("指定避難所を兼ねる", "出典の「指定避難所との重複」の欄に印のある場所です。"),
      head("想定収容人数", "出典の値です。大規模な火事の避難場所を除き、出典では3.3㎡あたり4人として示されています。")],
    rows: ev.map((f, i) => [`${i + 1}`, `${esc(f.name)}<div class="cell-note">${esc(f.address ?? "")}</div>`, esc(f.chiiki ?? ""),
      ...hzCols.map((h) => (hz(f).includes(h) ? "○" : "")), f.detail.designated_shelter === "1" ? "○" : "",
      f.detail.capacity ? `${n(Number(f.detail.capacity))}人` : "—"]),
  });
  const hzCountTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "災害の種類" }, CalcHead("指定緊急避難場所の数", `数＝区のオープンデータの指定緊急避難場所${ev.length}か所のうち、その災害の種類に印のある場所の数（${srcName(S, ev[0])}を数えた数）`)],
    rows: hzCols.map((h) => [esc(h), `${n(ev.filter((f) => hz(f).includes(h)).length)}か所`]),
  });
  const dual = ev.filter((f) => f.detail.designated_shelter === "1");
  const wide = ev.filter(isWide);
  const capSum = (list) => list.reduce((a, f) => a + Number(f.detail.capacity ?? 0), 0);
  const capTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, { label: "か所数" }, CalcHead("想定収容人数の合計", `合計＝その行の指定緊急避難場所の想定収容人数の和（${srcName(S, ev[0])}の値）`)],
    rows: [["指定避難所を兼ねる場所", `${n(dual.length)}か所`, `${n(capSum(dual))}人`],
      ["大規模な火事の避難場所", `${n(wide.length)}か所`, `${n(capSum(wide))}人`]],
  });

  // 防災拠点（避難所）・副拠点・活動資器材庫（区政年鑑 表2）
  const kyoten = ["防災拠点（避難所）", "副拠点", "活動資器材庫"].flatMap((k) => F.filter((f) => f.kind === k)
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || a.name.localeCompare(b.name, "ja")));
  const kyotenTable = DataTable({
    mode: "scroll", cls: "",
    columns: [{ label: "種類" }, { label: "名称" }, { label: "所在地" }, { label: "地域" }],
    rows: kyoten.map((f) => [esc(f.kind), esc(f.name) + (f.note ? Tip("説明", esc(f.note.replace(/^年鑑の表2の表記。/, "").replace(/^年鑑の表2/, "区政年鑑の表")), { wide: true }) : ""),
      addrHtml((f.address ?? "").replace(/^東京都中央区/, ""), true) || "—", esc(f.chiiki ?? "—")]),
  });

  // 広域避難場所と地区内残留地区（東京都の指定）
  const evac = byStat(EVAC);
  const placeCats = [...new Set(evac.filter((v) => v.m === "避難場所の地区割当避難計画人口").map((v) => v.cat))]
    .sort((a, b) => Number(a.split(/\s/)[0]) - Number(b.split(/\s/)[0]));
  const zanryu = [...new Set(evac.filter((v) => v.m === "地区内残留地区の地区内退避人口").map((v) => v.cat))];
  const eg = (m, cat) => evac.find((v) => v.m === m && v.cat === cat && v.code === CHUO)?.v;
  const splitNo = (cat) => { const m = cat.match(/^(\d+)\s+(.+)$/); return m ? [m[1], m[2]] : ["", cat]; };
  const evacTime = evac[0]?.time ?? "";
  const evacName = srcName(S, evac[0]);
  const placeTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "番号" }, { label: "避難場所", cls: "l" }, { label: "区域面積（㎡）" },
      { label: "避難有効面積（㎡）" },
      { label: "地区割当避難計画人口", lines: ["地区割当", "避難計画人口"] }, { label: "1人当たり避難有効面積（㎡）", lines: ["1人当たり", "避難有効面積", "（㎡）"] },
      { label: "最遠距離（km）" }, { label: "割り当てられた町丁の数", lines: ["割り当てられた", "町丁の数"] }],
    rows: [...placeCats.map((c) => [esc(splitNo(c)[0]), esc(splitNo(c)[1]), n(eg("避難場所の区域面積", c)), n(eg("避難場所の避難有効面積", c)),
      n(eg("避難場所の地区割当避難計画人口", c)), fx(eg("避難場所の一人当たり避難有効面積", c), 2), n(eg("避難場所までの最遠距離", c)),
      n(eg("避難場所に割り当てられた町丁の数", c))]),
    ["", CalcHead("計", `計＝${placeCats.length}か所の地区割当避難計画人口の和（${evacName}の中央区の避難場所の値）`).labelHtml, "", "",
      n(placeCats.reduce((a, c) => a + (eg("避難場所の地区割当避難計画人口", c) ?? 0), 0)), "", "", ""]],
    rowClass: (i) => (i === placeCats.length ? "is-total" : ""),
  });
  const zanryuTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "番号" }, { label: "地区内残留地区" },
      { label: "面積（ha）" }, { label: "地区内退避人口" }],
    rows: [...zanryu.map((c) => [esc(splitNo(c)[0]), esc(splitNo(c)[1]), n(eg("地区内残留地区の面積", c)), n(eg("地区内残留地区の地区内退避人口", c))]),
      ["", CalcHead("計", `計＝${zanryu.length}地区の値の和（${evacName}の中央区の地区内残留地区の値）`).labelHtml,
        n(zanryu.reduce((a, c) => a + (eg("地区内残留地区の面積", c) ?? 0), 0)), n(zanryu.reduce((a, c) => a + (eg("地区内残留地区の地区内退避人口", c) ?? 0), 0))]],
    rowClass: (i) => (i === zanryu.length ? "is-total" : ""),
  });
  const evW = [...new Set(evac.filter((v) => v.lvl === "区" && v.cat === "総数").map((v) => v.code))].sort();
  const ew = (code, m) => evac.find((v) => v.code === code && v.m === m && v.cat === "総数");
  const evWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "区", cls: "l" }, head("区内にある避難場所", "複数の区にまたがる避難場所・地区内残留地区は、それぞれの区に数えています（出典の注）。"),
      head("避難場所の利用箇所数", "区民が避難する避難場所の数で、区の外にある避難場所を含みます（出典の注）。"),
      { label: "地区内残留地区" },
      head("合計（利用箇所数と地区内残留地区）", "出典の合計欄（避難場所の利用箇所数＋地区内残留地区）の値です。区内にある避難場所の数との和ではありません。大田区・江戸川区は、出典の合計欄の値が利用箇所数と地区内残留地区の数の和と一致しません。")],
    rows: evW.map((code) => [esc(wardShort(ew(code, "区内にある避難場所の数")?.area ?? code)), n(ew(code, "区内にある避難場所の数")?.v), n(ew(code, "避難場所の利用箇所数")?.v),
      n(ew(code, "地区内残留地区の数")?.v), n(ew(code, "避難場所と地区内残留地区の数の合計")?.v)]),
    rowClass: (i) => (evW[i] === CHUO ? "is-mark" : ""),
  });

  // 一時集合場所（区政年鑑 表3）
  const ichiji = F.filter((f) => f.kind === "一時集合場所")
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || a.name.localeCompare(b.name, "ja"));
  const ichijiTable = DataTable({
    mode: "scroll", cls: "",
    columns: [{ label: "名称" }, { label: "所在地" }, { label: "地域" }, { label: "警察署の管内", cls: "wr" }],
    rows: ichiji.map((f) => [esc(f.name) + (f.note ? Tip("説明", esc(/改築工事中/.test(f.note) ? "出典では改築工事中と記載されています。" : f.note.replace(/^年鑑の表3の注：/, "出典の注：")), { wide: true }) : ""),
      addrHtml((f.address ?? "").replace(/^東京都中央区/, ""), true) || "—", esc(f.chiiki ?? "—"), policeHtml(f.detail.police_area)]),
  });
  const nkTime = (v) => esc((v?.time ?? "").replace(/（図\d+）$/, ""));
  const s6 = Section({
    id: "hinan", title: "避難場所と避難所",
    body: Head("区の避難所と広域避難場所の数", nkTime(shelterCount[0]?.[1]), SourcesTip(S, shelterCount.map(([, v]) => v))) + countTable +
      Head("指定緊急避難場所の位置", `${evTime}。背景の地図はなく、線は区の境界です`, SourcesTip(S, evSrc.concat(N03 ? [{ s: "N03", year: 2026 }] : []))) + evMap +
      Head("指定緊急避難場所の一覧", `${evTime}。○は対象とする災害の種類`, SourcesTip(S, evSrc)) + evTable +
      Head("災害の種類ごとの指定緊急避難場所の数", evTime, SourcesTip(S, evSrc)) + hzCountTable +
      Head("指定緊急避難場所の想定収容人数", evTime, SourcesTip(S, evSrc)) + capTable +
      Head("防災拠点（避難所）・副拠点・活動資器材庫", `${NKTIME}。同じ年鑑の避難所等一覧は令和8年4月1日現在`,
        SourcesTip(S, kyoten.map((f) => ({ s: f.s, year: 2026 })))) +
      Disclosure(`防災拠点（避難所）・副拠点・活動資器材庫の表を開く（${kyoten.length}か所）`, kyotenTable, { cls: "kihon-more" }) +
      Head("広域避難場所（東京都の指定）", `${esc(evacTime)}。中央区の住民が避難する避難場所`, SourcesTip(S, evac.filter((v) => v.code === CHUO))) + placeTable +
      Head("地区内残留地区（東京都の指定）", esc(evacTime), SourcesTip(S, evac.filter((v) => v.code === CHUO))) + zanryuTable +
      Head("23区の避難場所と地区内残留地区の数", esc(evacTime), SourcesTip(S, evac.filter((v) => v.lvl === "区" && v.cat === "総数"))) +
      Disclosure("23区の表を開く", evWardTable, { cls: "kihon-more" }) +
      Head("一時集合場所", NKTIME, SourcesTip(S, ichiji.map((f) => ({ s: f.s, year: 2026 })))) +
      Disclosure(`一時集合場所の表を開く（${ichiji.length}か所）`, ichijiTable, { cls: "kihon-more" }),
  });

  // ======================================================== 7. 区の防災の備え
  const nkRows = [
    ["初期消火訓練への助成の実施回数", nkGet("初期消火訓練（助成）の実施回数"), "回"],
    ["初期消火訓練への助成の参加者数", nkGet("初期消火訓練（助成）の参加者数"), "人"],
    ["初期消火訓練への物資の助成（アルファ化米）", nkGet("初期消火訓練の物資助成", "アルファ化米"), "食"],
    ["初期消火訓練への物資の助成（缶詰他）", nkGet("初期消火訓練の物資助成", "缶詰他"), "個"],
    ["防災対策優良マンションの認定棟数", nkGet("防災対策優良マンションの認定棟数"), "棟"],
  ].filter(([, v]) => v);
  const nkTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "項目" }, { label: "数" }, { label: "時点", cls: "l" }],
    rows: nkRows.map(([label, v, u]) => [esc(label), `${n(v.v)}${esc(v.unit ?? u)}`, esc(v.time ?? "")]),
  });
  const bichiku = F.filter((f) => f.kind === "防災用備蓄倉庫")
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || a.name.localeCompare(b.name, "ja"));
  const bName = srcName(S, bichiku[0]);
  const bCountTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "地域" }, CalcHead("防災用備蓄倉庫の数", `数＝${bName}の「中央区防災用備蓄倉庫一覧」の行を地域ごとに数えた数（晴海フラッグの4街区は一覧で1行のため1か所と数えています）`)],
    rows: [...CHIIKI.map((c) => [esc(c), `${n(bichiku.filter((f) => f.chiiki === c).length)}か所`]), ["中央区（計）", `${n(bichiku.length)}か所`]],
    rowClass: (i) => (i === CHIIKI.length ? "is-total" : ""),
  });
  const bTable = DataTable({
    mode: "plain", cls: "",
    columns: [{ label: "名称" }, { label: "地域" }],
    rows: bichiku.map((f) => [esc(f.name), esc(f.chiiki ?? "—")]),
  });
  const toilet = F.filter((f) => f.kind === "地下タンク式仮設トイレ");
  const suiri = F.filter((f) => f.kind === "消防水利（防火水槽）")
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || (a.address ?? "").localeCompare(b.address ?? "", "ja"));
  const suiriTable = DataTable({
    mode: "plain", cls: "",
    columns: [head("所在地", "区のオープンデータの消防水利施設一覧に掲載されている防火水槽です。東京消防庁の消火栓などは含みません。"), { label: "地域" }],
    rows: suiri.map((f) => [addrHtml((f.address ?? "").replace(/^東京都中央区/, "")), esc(f.chiiki ?? "—")]),
  });
  const musen = F.filter((f) => f.kind === "防災行政無線");
  const musenA = musen.filter((f) => f.address)
    .sort((a, b) => CHIIKI.indexOf(a.chiiki) - CHIIKI.indexOf(b.chiiki) || a.name.localeCompare(b.name, "ja"));
  const musenTable = DataTable({
    mode: "scroll", cls: "",
    columns: [head("設置場所", `出典の一覧${musen.length}件のうち、所在地の記載がある${musenA.length}件です。`), { label: "所在地" }, { label: "地域" }],
    rows: musenA.map((f) => [esc(f.name.replace(/　/g, " ")), addrHtml(f.address.replace(/^東京都中央区/, "")), esc(f.chiiki ?? "—")]),
  });
  const nkSrc = nkRows.map(([, v]) => v);
  const ofdTime = ODTIME;
  const s7 = Section({
    id: "sonae", title: "区の防災の備え",
    body: Head("初期消火訓練への助成と防災対策優良マンション", `${NKTIME}。時点は行ごと`, SourcesTip(S, nkSrc)) + nkTable +
      Head("防災用備蓄倉庫", NKTIME, SourcesTip(S, bichiku.slice(0, 1).map((f) => ({ s: f.s, year: 2026 })))) +
      bCountTable + Disclosure(`防災用備蓄倉庫の表を開く（${bichiku.length}か所）`, bTable, { cls: "kihon-more" }) +
      Head("地下タンク式仮設トイレを設置した公園", NKTIME, SourcesTip(S, toilet.slice(0, 1).map((f) => ({ s: f.s, year: 2026 })))) +
      DataTable({ mode: "plain", cls: "", columns: [{ label: "公園" }], rows: toilet.map((f) => [esc(f.name)]) }) +
      Head("消防水利（防火水槽）", ofdTime, SourcesTip(S, suiri.slice(0, 1).map((f) => ({ s: f.s, year: 2026 })))) + suiriTable +
      Head("防災行政無線の設置場所", ofdTime, SourcesTip(S, musen.slice(0, 1).map((f) => ({ s: f.s, year: 2026 })))) +
      Disclosure(`防災行政無線の設置場所の表を開く（${musenA.length}か所）`,
        musenTable,
        { cls: "kihon-more" }),
  });

  const toc = [["hanzai", "刑法犯の認知件数"], ["kasai", "火災"], ["kyukyu", "救急"], ["kyujo", "救助"], ["kikendo", "地震に関する地域危険度"],
    ["hinan", "避難場所と避難所"], ["sonae", "区の防災の備え"]];
  const intro = `${Breadcrumb("中央区の基本情報", "安全・防災")}
<h1 class="page-title">安全・防災</h1>
<p class="page-lead">中央区の刑法犯の認知件数、火災・救急・救助の件数、地震に関する地域危険度、避難場所と避難所、区の防災の備えについて、警視庁・東京都・中央区が公表している統計と資料から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}${s6}${s7}</main>`;
}
