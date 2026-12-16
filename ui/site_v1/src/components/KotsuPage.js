import { esc, join, n, jaDate, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, calcTip, SourcesTip, Head, YearTable } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 交通（kihon/kotsu.html。鉄道・バス・計画中の新線と東京BRT・自転車・交通事故・駅とバス停留所と駐輪場の位置）。
 * データは dist/data/kihon/kotsu.json（tools/kihon_kotsu.py ＝ pub.stat_value の field「交通」と人口の分母・pub.facility・pub.stat_event）。
 * 人口・暮らしのページと同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、年ごとの長い表は直近5年＋開閉、
 * ここで計算した値（比・割合・合計・順位・人口あたり・駅の位置）は見出しのバルーンで「計算した値」と示し、式と材料を書く（CalcHead）。
 * 解釈・評価の言葉は書かない。位置図は外の地図タイルを使わない素の SVG（区の境界は国土数値情報 行政区域）。
 */
const CHUO = "13102", KUBU = "13100";
const RND = "小数第2位を四捨五入";
const RANK = "表示の値が同じなら同じ順位";
const dt = (v) => v?.as_of ?? v?.ps ?? "";
const fy = (y) => `${y}年度`;
const nw = (h) => `<span class="nw">${h}</span>`;
const km1 = (v) => (v == null ? "—" : `${Number(v).toFixed(1)}`);
const wardName = (r) => wardShort(r.code === KUBU ? "区部" : r.area);
const wardCell = (r) => `<span class="nw">${esc(wardName(r))}</span>`;
/** 値の年度（期間の始まりの年。年度末の時点〈3月31日〉だけの値は前の年度） */
const fyOf = (v) => (v.ps ? Number(v.ps.slice(0, 4)) : Number(v.as_of.slice(5, 7)) <= 3 ? v.year - 1 : v.year);
/** 年表の日付（その日／その月／出典の書き方） */
const evDate = (e) => {
  if (e.d0 && e.d0 === e.d1) return jaDate(e.d0);
  if (e.d0 && e.d1 && e.d0.slice(0, 7) === e.d1.slice(0, 7) && e.d0.endsWith("-01")) return `${Number(e.d0.slice(0, 4))}年${Number(e.d0.slice(5, 7))}月`;
  return e.date;
};
/** 施設の一覧の時点（公開日・掲載日は西暦の日付で） */
const facTime = (f) => (!f ? "" : f.as_of && /公開/.test(f.time ?? "") ? `${jaDate(f.as_of)}公開`
  : f.as_of && /掲載/.test(f.time ?? "") ? `${jaDate(f.as_of)}掲載` : esc(f.time ?? ""));
const lineName = (s) => String(s ?? "").replace(/^\d+号線/, "");

/** 23区を値の大きい順に並べ、順位（同じ表示の値は同じ順位）と区部の行を付ける */
function rankWards(rows, rawKey, digits = 1) {
  const p = 10 ** digits;
  const key = (r) => (rawKey(r) == null ? null : Math.round(rawKey(r) * p) / p);
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}

/** 年表（stat_event）の表 */
function EventTable(events) {
  return DataTable({
    mode: "plain",
    columns: [{ label: "年月日" }, { label: "内容" }],
    rows: events.map((e) => [`<span class="nw">${esc(evDate(e))}</span>`, esc(e.event)]),
  });
}

// ====================================================================== 位置図
const MAP_COLORS = { station: SERIES[0], bus: "#7d868f", kuritsu: SERIES[1], minsetsu: SERIES[2] };
const marker = (kind, x, y, title) => {
  const t = `<title>${esc(title)}</title>`;
  const X = x.toFixed(1), Y = y.toFixed(1);
  if (kind === "station") return `<g>${t}<circle cx="${X}" cy="${Y}" r="5" fill="${MAP_COLORS.station}" stroke="#fff" stroke-width="1.5"/><circle cx="${X}" cy="${Y}" r="9" class="chart__hit"/></g>`;
  if (kind === "bus") return `<g>${t}<circle cx="${X}" cy="${Y}" r="2.6" fill="${MAP_COLORS.bus}"/><circle cx="${X}" cy="${Y}" r="6" class="chart__hit"/></g>`;
  if (kind === "kuritsu") return `<g>${t}<rect x="${(x - 4).toFixed(1)}" y="${(y - 4).toFixed(1)}" width="8" height="8" fill="${MAP_COLORS.kuritsu}" stroke="#fff" stroke-width="1"/><circle cx="${X}" cy="${Y}" r="8" class="chart__hit"/></g>`;
  return `<g>${t}<path d="M${X},${(y - 5.5).toFixed(1)} L${(x + 5.5).toFixed(1)},${Y} L${X},${(y + 5.5).toFixed(1)} L${(x - 5.5).toFixed(1)},${Y} Z" fill="${MAP_COLORS.minsetsu}" stroke="#fff" stroke-width="1"/><circle cx="${X}" cy="${Y}" r="8" class="chart__hit"/></g>`;
};
const legendIcon = (kind) => {
  const body = kind === "station" ? `<circle cx="9" cy="5" r="4" fill="${MAP_COLORS.station}"/>`
    : kind === "bus" ? `<circle cx="9" cy="5" r="2.6" fill="${MAP_COLORS.bus}"/>`
      : kind === "kuritsu" ? `<rect x="5" y="1" width="8" height="8" fill="${MAP_COLORS.kuritsu}"/>`
        : `<path d="M9,0 L14,5 L9,10 L4,5 Z" fill="${MAP_COLORS.minsetsu}"/>`;
  return `<svg width="18" height="10" aria-hidden="true">${body}</svg>`;
};

/**
 * 区の境界と点（駅・バス停留所・駐輪場）だけの素の SVG。外の地図タイルは使わない。PC 用とスマホ用の 2 枚（Chart.js と同じ）。
 * 緯度・経度は正距円筒（経度に cos(緯度) を掛ける）で平面に置く。点にホバーすると名前が出る
 */
function KotsuMap({ rings, points, label }) {
  const all = [...(rings ?? []).flat(), ...points.map((p) => [p.lon, p.lat])];
  const lon0 = Math.min(...all.map((c) => c[0])), lon1 = Math.max(...all.map((c) => c[0]));
  const lat0 = Math.min(...all.map((c) => c[1])), lat1 = Math.max(...all.map((c) => c[1]));
  const kx = Math.cos(((lat0 + lat1) / 2) * Math.PI / 180);
  const spanX = (lon1 - lon0) * kx, spanY = lat1 - lat0;
  const order = ["bus", "kuritsu", "minsetsu", "station"];   // 駅をいちばん上に
  const pts = [...points].sort((a, b) => order.indexOf(a.kind) - order.indexOf(b.kind));
  const draw = (W, H, pad, cls, hidden) => {
    const s = Math.min((W - pad * 2) / spanX, (H - pad * 2) / spanY);
    const ox = (W - spanX * s) / 2, oy = (H - spanY * s) / 2;
    const P = (lon, lat) => [ox + (lon - lon0) * kx * s, oy + (lat1 - lat) * s];
    const outline = join(rings ?? [], (r) => `<path d="${r.map((c, i) => { const [x, y] = P(c[0], c[1]); return `${i ? "L" : "M"}${x.toFixed(1)},${y.toFixed(1)}`; }).join("")}Z" fill="#eef3f4" stroke="#9aa4ad" stroke-width="1.2" stroke-linejoin="round"/>`);
    const marks = join(pts, (p) => { const [x, y] = P(p.lon, p.lat); return marker(p.kind, x, y, p.title); });
    // 縮尺（500m）と北の向き
    const m500 = (500 / 111320) * s;
    const bx = 14, by = H - 16;
    const scale = `<g><line x1="${bx}" y1="${by}" x2="${(bx + m500).toFixed(1)}" y2="${by}" stroke="#55606a" stroke-width="2"/>` +
      `<line x1="${bx}" y1="${by - 4}" x2="${bx}" y2="${by + 2}" stroke="#55606a" stroke-width="1.5"/>` +
      `<line x1="${(bx + m500).toFixed(1)}" y1="${by - 4}" x2="${(bx + m500).toFixed(1)}" y2="${by + 2}" stroke="#55606a" stroke-width="1.5"/>` +
      `<text x="${(bx + m500 / 2).toFixed(1)}" y="${by - 7}" class="chart__xtick">500m</text></g>`;
    const north = `<g><path d="M${W - 22},${14} L${W - 16},${30} L${W - 22},${26} L${W - 28},${30} Z" fill="#55606a"/>` +
      `<text x="${W - 22}" y="${44}" class="chart__xtick">北</text></g>`;
    return `<svg class="chart__svg ${cls}" viewBox="0 0 ${W} ${H}" ${hidden ? `aria-hidden="true"` : `role="img" aria-label="${esc(label)}"`}>` +
      `${outline}${marks}${scale}${north}</svg>`;
  };
  const kinds = [["station", "鉄道駅"], ["bus", "路線バス停留所"], ["kuritsu", "区立駐輪場"], ["minsetsu", "民設民営駐輪場"]];
  const legend = `<ul class="chart__legend">${join(kinds.filter(([k]) => points.some((p) => p.kind === k)), ([k, t]) => `<li>${legendIcon(k)}${esc(t)}</li>`)}</ul>`;
  return `<figure class="chart">${legend}${draw(720, 760, 24, "chart__svg--w", false)}${draw(360, 600, 10, "chart__svg--n", true)}</figure>`;
}

// ====================================================================== ページ
export function KotsuPage({ kotsu }) {
  const V = kotsu.values.filter((v) => v.field === "交通");
  const S = kotsu.sources;
  const F = kotsu.facilities;
  const E = kotsu.events;
  const pick = (f) => V.filter(f);
  const facOf = (kind) => F.filter((f) => f.kind === kind);

  // ==================================================================== 1. 鉄道
  const count = pick((v) => v.stat === "鉄道駅数");
  const cnt = (cat) => count.find((v) => v.cat === cat)?.v;
  const countTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区分" }, { label: "駅の数" }],
    rows: [["地下鉄（東京メトロ・都営地下鉄）", `${n(cnt("地下鉄（東京メトロ・都営地下鉄）"))}駅`], ["総数", `${n(cnt("総数"))}駅`]],
    rowClass: (i) => (i === 1 ? "is-total" : ""),
  });
  const countNote = "中央区の数え方による区内等の駅の数です。総数は、地下鉄の駅に JR東日本の4駅（区内の八丁堀・新日本橋・馬喰町と、千代田区の東京駅）を加えた数です。"
    + "同じ名前の駅でも、東京メトロと都営地下鉄の駅はそれぞれ数えています。";

  const RAIL = "鉄道駅の乗降人員";
  const rail = pick((v) => v.stat === RAIL);
  const OPS = [
    { op: "東京地下鉄", label: "東京メトロ", m: "1日平均乗降人員", what: "乗降人員", tip: "乗った人と降りた人を合わせた数の1日平均です。" },
    { op: "都営地下鉄", label: "都営地下鉄", m: "1日平均乗降人員", what: "乗降人員", tip: "乗った人と降りた人を合わせた数の1日平均です。" },
    { op: "JR東日本", label: "JR東日本", m: "1日平均乗車人員", what: "乗車人員",
      tip: "JR東日本の値は乗車人員（乗った人の数）の1日平均で、降りた人の数を含みません。総数は、区外の東京駅を含む4駅の合計です（出典の表の合計）。" },
  ];
  const stName = (cat) => cat.replace(/^[^・]+・/, "").replace(/（千代田区。.*）$/, "（千代田区）");
  const opParts = OPS.map((o) => {
    const vs = rail.filter((v) => v.m === o.m && v.cat.startsWith(`${o.op}・`));
    const ys = vs.map((v) => fyOf(v));
    const y0 = Math.min(...ys), y1 = Math.max(...ys);
    const years = Array.from({ length: y1 - y0 + 1 }, (_, i) => y0 + i);
    const g = (cat, y) => vs.find((v) => v.cat === cat && fyOf(v) === y)?.v;
    const total = `${o.op}・総数`;
    const cats = [...new Set(vs.map((v) => v.cat))].filter((c) => c !== total)
      .sort((a, b) => (g(b, y1) ?? 0) - (g(a, y1) ?? 0) || a.localeCompare(b, "ja"));
    const ratio = (cat) => { const a = g(cat, y1), b = g(cat, 2019); return a == null || !b ? null : (a / b) * 100; };
    const missing = years.filter((y) => !vs.some((v) => fyOf(v) === y));
    const table = DataTable({
      mode: "scroll", cls: "t-num",
      columns: [head("駅", o.tip),
        ...years.map((y) => (missing.includes(y)
          ? head(fy(y), `${fy(y)}の値は、確認できた中央区ポケット案内の版のどれにも掲載がなく、確認できていません。`)
          : { label: fy(y) })),
        CalcHead(`${y1}年度の2019年度比`, `2019年度比＝${fy(y1)}の1日平均${o.what} ÷ 2019年度の1日平均${o.what} × 100（いずれも中央区ポケット案内の各年版の値。${RND}）`)],
      rows: [...cats, total].map((c) => [c === total ? "総数" : nw(esc(stName(c))), ...years.map((y) => n(g(c, y))), pct(ratio(c), 1)]),
      rowClass: (i) => (i === cats.length ? "is-total" : ""),
    });
    return { ...o, vs, years, y0, y1, g, total, table, missing };
  });
  const railChart = LineChart({
    label: "区内等の駅の1日平均乗降人員（乗車人員）の総数の推移（事業者別）",
    fmt: (v) => `${n(v)}人`, xunit: "年度",
    series: opParts.map((p, i) => ({
      name: `${p.label}（${p.what}）`, color: SERIES[i],
      pts: p.years.map((y) => ({ x: y, y: p.g(p.total, y) ?? null })),
    })),
  });
  const railTotalsTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" }, ...opParts.map((p) => ({ label: `${p.label}（${p.what}）` }))],
    rows: Array.from({ length: Math.max(...opParts.map((p) => p.y1)) - 2019 + 1 }, (_, i) => 2019 + i).reverse()
      .map((y) => [nw(fy(y)), ...opParts.map((p) => n(p.g(p.total, y)))]),
  });

  const yb = pick((v) => v.stat === "鉄道駅の乗降人員（年間）");
  const ybLast = Math.max(...yb.map((v) => fyOf(v)));
  const ybL = yb.filter((v) => fyOf(v) === ybLast);
  const ybg = (cat, m) => ybL.find((v) => v.cat === cat && v.m === m)?.v;
  const OPORDER = ["東京地下鉄", "都営地下鉄", "JR東日本"];
  const ybCats = [...new Set(ybL.map((v) => v.cat))].sort((a, b) =>
    OPORDER.indexOf(a.split("・")[0]) - OPORDER.indexOf(b.split("・")[0]) || a.localeCompare(b, "ja"));
  const ybSplit = (cat) => {
    const p = cat.split("・");
    return p.length >= 3 ? [p[0] === "東京地下鉄" ? "東京メトロ" : p[0], p[1], p.slice(2).join("・")] : [p[0], "—", stName(cat)];
  };
  const ybTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "事業者", cls: "l" }, { label: "路線", cls: "l" }, { label: "駅", cls: "l" },
      { label: "年間乗車人員" }, { label: "定期" }, { label: "定期外" },
      head("年間降車人員", "JR東日本の駅別の表には降車人員がありません。"),
      CalcHead("乗車に占める定期の割合", `割合＝定期の年間乗車人員 ÷ 年間乗車人員 × 100（いずれも東京都統計年鑑の${fy(ybLast)}の値。${RND}）`)],
    rows: ybCats.map((c) => {
      const all = ybg(c, "年間乗車人員"), tk = ybg(c, "年間乗車人員（定期）");
      return [...ybSplit(c).map(esc), n(all), n(tk), n(ybg(c, "年間乗車人員（定期外）")), n(ybg(c, "年間降車人員")),
        all && tk != null ? pct((tk / all) * 100, 1) : "—"];
    }),
  });
  // 都営地下鉄の各駅乗降人員（東京都交通局の一覧。12/15 夜）。乗車・降車は出典の値、計はここで足した値
  const TK = "都営地下鉄の各駅乗降人員";
  const tk = pick((v) => v.stat === TK);
  const tkg = (cat, m) => tk.find((v) => v.cat === cat && v.m === m)?.v;
  const ON = "1日平均乗車人員", OFF = "1日平均降車人員";
  const tkSum = (cat) => (tkg(cat, ON) ?? 0) + (tkg(cat, OFF) ?? 0);
  const tkCats = [...new Set(tk.map((v) => v.cat))].sort((a, b) => tkSum(b) - tkSum(a) || a.localeCompare(b, "ja"));
  const tkTot = (m) => tkCats.reduce((a, c) => a + (tkg(c, m) ?? 0), 0);
  const tkFy = tk.length ? fyOf(tk[0]) : null;
  const tkPart = !tk.length ? "" : Head("都営地下鉄の駅別の1日平均乗車人員・降車人員（東京都交通局）", fy(tkFy),
    SourcesTip(S, tk) + Tip("説明", esc(`東京都交通局の各駅乗降人員一覧の、区内の${tkCats.length}駅の値です。すぐ上の表（中央区ポケット案内の値）とは出典が異なります。`), { wide: true })) +
    DataTable({
      mode: "scroll", cls: "t-num",
      columns: [{ label: "路線", cls: "l" }, { label: "駅", cls: "l" }, { label: ON }, { label: OFF },
        CalcHead("乗車と降車の計", `計＝1日平均乗車人員＋1日平均降車人員（いずれも東京都交通局の各駅乗降人員一覧の${fy(tkFy)}の値）`)],
      rows: [...tkCats.map((c) => [...c.split("・").slice(1).map((x) => nw(esc(x))), n(tkg(c, ON)), n(tkg(c, OFF)), n(tkSum(c))]),
        [CalcHead(`区内の${tkCats.length}駅の計`, `計＝表の${tkCats.length}駅の値の合計`).labelHtml, "", n(tkTot(ON)), n(tkTot(OFF)), n(tkTot(ON) + tkTot(OFF))]],
      rowClass: (i) => (i === tkCats.length ? "is-total" : ""),
    });

  const ybNote = "東京都統計年鑑の駅別の表の値で、単位は千人です。地下鉄は、同じ会社の中での乗り継ぎを含みません（都営地下鉄の中の乗り継ぎは含みます）。"
    + "中央区ポケット案内の1日平均とは数え方が異なります。";

  const s1 = Section({
    id: "tetsudo", title: "鉄道",
    body: Head("区内等の鉄道駅の数", count[0] ? `${jaDate(dt(count[0]))}掲載` : "", SourcesTip(S, count) + Tip("説明", countNote, { wide: true })) + countTable +
      Head("区内等の駅の1日平均乗降人員の推移", `${fy(2019)}〜${fy(Math.max(...opParts.map((p) => p.y1)))}。事業者ごとの区内等の駅の総数`, SourcesTip(S, opParts.flatMap((p) => p.vs.filter((v) => v.cat === p.total)))) +
      railChart + railTotalsTable +
      join(opParts, (p) => Head(`${p.label}の駅別の1日平均${p.what}`, `${fy(p.y0)}〜${fy(p.y1)}`, SourcesTip(S, p.vs)) + p.table +
        (p.op === "都営地下鉄" ? tkPart : "")) +
      Head("駅・路線別の年間乗車人員", `${fy(ybLast)}。単位は千人`, SourcesTip(S, ybL) + Tip("説明", esc(ybNote), { wide: true })) +
      Disclosure(`${ybCats.length}の駅・路線の表を開く`, ybTable, { cls: "kihon-more" }),
  });

  // ==================================================================== 2. バス
  const EDO = "コミュニティバス（江戸バス）";
  const edo = pick((v) => v.stat === EDO);
  const edoRide = edo.filter((v) => v.m === "年間乗車人員" || v.m === "1日平均乗車人員");
  const edoYears = [...new Set(edoRide.map(fyOf))].sort((a, b) => a - b);
  const eg = (m, y) => edoRide.find((v) => v.m === m && fyOf(v) === y)?.v;
  const edoChart = LineChart({
    label: `江戸バスの年間乗車人員の推移（${fy(edoYears[0])}〜${fy(edoYears[edoYears.length - 1])}）`,
    fmt: (v) => `${n(v)}人`, xunit: "年度",
    series: [{ name: "年間乗車人員", color: SERIES[0], pts: edoYears.map((y) => ({ x: y, y: eg("年間乗車人員", y) })) }],
  });
  const edo23 = edoRide.find((v) => v.m === "1日平均乗車人員" && fyOf(v) === 2023);
  const edoTable = YearTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "年度" }, { label: "年間乗車人員" },
      head("1日平均乗車人員", edo23 ? `出典の表の値です。2023年度の1日平均（${n(edo23.v)}人）は、年間乗車人員を日数で割った値（${n(eg("年間乗車人員", 2023))}人 ÷ 366日＝${n(Math.round(eg("年間乗車人員", 2023) / 366))}人）と大きく異なります。ほかの年度も、日数で割った値と数人の差がある場合があります。出典の値のまま掲載しています。` : "出典の表の値です。")],
    rows: [...edoYears].reverse().map((y) => [nw(fy(y)), n(eg("年間乗車人員", y)), n(eg("1日平均乗車人員", y))]),
  });

  const edoOp = edo.filter((v) => !edoRide.includes(v));
  const og = (m, re) => edoOp.find((v) => v.m === m && re.test(v.cat));
  const fare = og("運賃", /./);
  const runs = (re) => og("1日あたりの運行本数（1ルートあたり）", re);
  const opRows = [
    ["バス停の数（平日）", (r) => `${n(og("バス停の数", new RegExp(`${r}・平日`))?.v)}か所`],
    [head("バス停の数（土曜日・日曜日・祝日）", "区の運行概要の記載です。区のオープンデータの停留所の一覧とは数え方が異なる場合があります。").labelHtml, (r) => `${n(og("バス停の数", new RegExp(`${r}・土曜日`))?.v)}か所`],
    ["1周の所要時間（平日、約）", (r) => `${n(og("1周の所要時間（約）", new RegExp(`${r}・平日`))?.v)}分`],
    ["1周の所要時間（土曜日・日曜日・祝日、約）", (r) => `${n(og("1周の所要時間（約）", new RegExp(`${r}・土曜日`))?.v)}分`],
    ["1日あたりの運行本数（平日）", () => `${n(runs(/平日/)?.v)}便`],
    ["1日あたりの運行本数（土曜日・日曜日、祝日・休日）", () => `${n(runs(/土・日/)?.v)}便`],
  ];
  const edoOpTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "項目" }, { label: "北循環" }, { label: "南循環" }],
    rows: [...opRows.map(([label, f]) => [label, f("北循環"), f("南循環")]),
      [head("運賃（大人・子ども）", esc(fare?.note ?? "")).labelHtml, `${n(fare?.v)}円`, `${n(fare?.v)}円`]],
  });
  const edoOpTime = `バス停の数と所要時間は${esc(og("バス停の数", /./)?.time ?? "")}、運行本数と運賃は${jaDate(dt(runs(/平日/)))}現在`;
  const runNote = [runs(/平日/), runs(/土・日/)].filter(Boolean).map((v) => `${/平日/.test(v.cat) ? "平日" : "土曜日・日曜日、祝日・休日"}：${v.note}`).join("。");

  const edoStops = facOf("江戸バス停留所").map((f) => {
    const m = String(f.detail.line_or_route ?? "").match(/(北循環|南循環)（停留所番号\s*([0-9０-９]+)([A-ZＡ-Ｚ]?)）/);
    const z2h = (t) => t.replace(/[０-９Ａ-Ｚ]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0xfee0));
    return { ...f, route: m?.[1] ?? "—", no: m ? Number(z2h(m[2])) : 999, label: m ? z2h(m[2] + m[3]) : "—", suf: m ? z2h(m[3]) : "" };
  }).sort((a, b) => a.route.localeCompare(b.route, "ja") || a.no - b.no || a.suf.localeCompare(b.suf));
  const edoStopTable = DataTable({
    mode: "scroll",
    columns: [{ label: "ルート" }, { label: "番号", cls: "r" }, { label: "停留所" }, { label: "所在地" }, { label: "地域" }],
    rows: edoStops.map((f) => [esc(f.route), esc(f.label), esc(f.name),
      esc(f.address ?? "—") + (/^荒川/.test(f.address ?? "") ? Tip("説明", "出典の記載のままです（中央区に荒川という町名はありません）。") : ""), esc(f.chiiki ?? "—")]),
  });

  const routes = facOf("バスの系統（区内に停留所があるもの）");
  const ROUTE_OP = ["都営バス（東京都交通局）"];
  const natural = (a, b) => a.localeCompare(b, "ja", { numeric: true });
  const routesSorted = [...routes].sort((a, b) => (ROUTE_OP.includes(b.detail.operator) - ROUTE_OP.includes(a.detail.operator))
    || natural(a.detail.operator ?? "", b.detail.operator ?? "") || natural(a.name, b.name));
  // 都営バスは東京都交通局の都営バス GTFS-JP（2026年12月15日版）、ほかの事業者は国土数値情報 バス停留所データ（2022年）から計算した一覧（12/15 夜）
  const TOEI_BUS = "都営バス（東京都交通局）";
  const isGtfs = (f) => f.detail.operator === TOEI_BUS;
  const WARD = "国土数値情報 行政区域データ（2026年1月1日）の中央区の区域の中にあるもの";
  const EXCL = "（コミュニティバス〈江戸バス。国土数値情報の事業者が中央区のもの〉を除く）";
  const GTFS_NAME = "都営バス GTFS-JP（東京都交通局。2026年12月15日版）";
  const routeFormula = `区内の停留所の数＝都営バスは、${GTFS_NAME}の停留所（のりばをまとめた単位）のうち、${WARD}を系統ごとに数えた数。`
    + `ほかの事業者は、国土数値情報 バス停留所データ（2022年）の停留所のうち、${WARD}${EXCL}を系統ごとに数えた数`;
  const routeTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "事業者", cls: "l" }, { label: "系統", cls: "l" }, { label: "データの時点", cls: "l" }, CalcHead("区内の停留所の数", routeFormula)],
    rows: routesSorted.map((f) => [esc(f.detail.operator ?? "—"), esc(f.name), nw(isGtfs(f) ? esc(jaDate(f.as_of)) : "2022年"), n(Number(f.detail.stops_in_ward))]),
  });
  const busStops = facOf("路線バス停留所");
  const toeiStops = busStops.filter(isGtfs), otherStops = busStops.filter((f) => !isGtfs(f));
  const stopNames = [...new Set(busStops.map((f) => f.name))];
  const stopCountTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "数え方" }, { label: "数" }],
    rows: [
      [CalcHead("都営バスの停留所の数", `数＝${GTFS_NAME}の停留所（のりばをまとめた単位）のうち、${WARD}の数`).labelHtml, `${n(toeiStops.length)}`],
      [CalcHead("ほかの事業者の停留所の標柱の位置の数（2022年）", `数＝国土数値情報 バス停留所データ（2022年）の都営バス以外の停留所の点のうち、${WARD}${EXCL}の数（上り・下りなどで位置が分かれる停留所は、それぞれ数えます）`).labelHtml, `${n(otherStops.length)}`],
      [CalcHead("停留所の名前の数", "数＝上の停留所を、停留所の名前でまとめた数（事業者が違っても同じ名前は1つと数えます）").labelHtml, `${n(stopNames.length)}`],
    ],
  });
  const stopList = stopNames.sort((a, b) => a.localeCompare(b, "ja")).map((name) => {
    const fs = busStops.filter((f) => f.name === name);
    const ops = [...new Set(fs.map((f) => f.detail.operator))].join("、");
    const lines = [...new Set(fs.flatMap((f) => String(f.detail.line_or_route ?? "").split(",")).filter(Boolean))].sort(natural).join("、");
    return [esc(name), esc(ops), esc(lines)];
  });
  const stopTable = DataTable({ mode: "stack", columns: [{ label: "停留所" }, { label: "事業者" }, { label: "系統" }], rows: stopList });
  const routeNote = `都営バスは、${GTFS_NAME}に載っている系統と停留所です。ほかの事業者は、国土数値情報 バス停留所データ（2022年）に載っている系統だけを数えています。ほかの事業者の一覧は現在の系統と異なる場合があり、すべての系統を網羅しているかは確認できていません。江戸バスは除いています（上の江戸バスの停留所の表に掲載しています）。`;
  const busSrc = [...new Map([...routes, ...busStops].map((f) => [f.s, f])).values()];

  const toei = pick((v) => v.stat === "都営バス（都バス）の営業設備" || v.stat === "都営バス（都バス）の運輸成績");
  const toeiYears = [...new Set(toei.map(fyOf))].sort((a, b) => a - b);
  const tg = (m, y) => toei.find((v) => v.m === m && fyOf(v) === y)?.v;
  const toeiTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" }, head("運転系統数", "各年度末の数です（停留所数・営業キロ・在籍車両数も同じ）。"), { label: "停留所数" }, { label: "営業キロ（km）" },
      { label: "在籍車両数（両）" }, head("年間乗車人員（千人）", "下段は定期・定期外の内訳です。"), { label: "1日1車平均乗車人員（人）" }],
    rows: [...toeiYears].reverse().map((y) => [nw(fy(y)), n(tg("運転系統数", y)), n(tg("停留所数", y)),
      tg("営業キロ", y)?.toFixed(1) ?? "—", n(tg("在籍車両数", y)),
      `${n(tg("年間乗車人員", y))}<div class="cell-note">定期 ${n(tg("年間乗車人員（定期）", y))}・定期外 ${n(tg("年間乗車人員（定期外）", y))}</div>`,
      n(tg("1日1車平均乗車人員", y))]),
  });

  const s2 = Section({
    id: "bus", title: "バス",
    body: Head("江戸バス（中央区のコミュニティバス）の乗車人員", `${fy(edoYears[0])}〜${fy(edoYears[edoYears.length - 1])}`, SourcesTip(S, edoRide)) +
      edoChart + edoTable +
      Head("江戸バスの運行", edoOpTime, SourcesTip(S, edoOp) + (runNote ? Tip("説明", esc(`運行本数は1ルートあたりの数です。${runNote}。`), { wide: true }) : "")) + edoOpTable +
      Head("江戸バスの経過", "", SourcesTip(S, E.filter((e) => e.project === "江戸バス"))) + EventTable(E.filter((e) => e.project === "江戸バス")) +
      Head("江戸バスの停留所", facTime(edoStops[0]), SourcesTip(S, edoStops) +
        Tip("説明", "区のオープンデータの停留所の一覧です。オープンデータの緯度・経度は、同じ名前の停留所の別の資料の位置と離れているため、この一覧だけを掲載し、位置図には載せていません。", { wide: true })) +
      Disclosure(`${edoStops.length}か所の表を開く`, edoStopTable, { cls: "kihon-more" }) +
      Head("区内に停留所がある路線バスの系統", `都営バスは${esc(jaDate(toeiStops[0]?.as_of ?? ""))}版のデータ、ほかの事業者は2022年時点`, SourcesTip(S, busSrc) + Tip("説明", esc(routeNote), { wide: true })) +
      stopCountTable + routeTable +
      Disclosure(`区内の路線バス停留所（${stopNames.length}か所）の表を開く`, stopTable, { cls: "kihon-more" }) +
      Head("都営バス全体の運行", `${fy(toeiYears[0])}〜${fy(toeiYears[toeiYears.length - 1])}`, SourcesTip(S, toei) + Tip("説明", "都営バス全体の値です。区ごとの値は公表されていません。", { wide: true })) + toeiTable,
  });

  // ==================================================================== 3. 計画中の新線と東京BRT
  const SUB = "都心部・臨海地域地下鉄（計画）";
  const sub = pick((v) => v.stat === SUB);
  const subSt = facOf("計画中の駅").map((f) => ({ ...f, ord: Number(String(f.note ?? "").match(/東京側から(\d+)番目/)?.[1] ?? 99) }))
    .sort((a, b) => a.ord - b.ord);
  const dist = sub.filter((v) => v.m === "駅間の距離（約）");
  const distFrom = (name) => dist.find((v) => v.cat.startsWith(`${name}〜`));
  const lenSum = dist.reduce((a, v) => a + v.v, 0);
  const distSorted = subSt.map((f) => distFrom(f.name)).filter(Boolean);
  const lenFormula = `路線の長さ＝${dist.length}つの駅間の距離（約）の和（${distSorted.map((v) => `${v.cat} ${km1(v.v)}km`).join("、")}。事業計画案〈2022年11月〉の値。出典には路線の長さそのものの記載はありません）`;
  const subStTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "順" }, { ...head("駅（仮称）", "東京側からの順です。現時点での検討結果であり、今後変更の可能性があります（出典の注）。"), cls: "l" }, { label: "次の駅までの距離（約）" }],
    rows: subSt.map((f) => [`${f.ord}`, esc(f.name), distFrom(f.name) ? `${km1(distFrom(f.name).v)}km` : "—"])
      .concat([["", CalcHead("路線の長さ（約）", lenFormula).labelHtml, `${km1(lenSum)}km`]]),
    rowClass: (i) => (i === subSt.length ? "is-total" : ""),
  });
  const cost0 = sub.find((v) => v.m === "概算事業費（下限）"), cost1 = sub.find((v) => v.m === "概算事業費（上限）");
  const subTable = DataTable({
    mode: "plain",
    columns: [{ label: "項目" }, { label: "内容" }],
    rows: [
      ["区間", esc(cost0?.cat ?? "—")],
      ["駅の数", `${subSt.length}駅`],
      [head("概算事業費", "事業主体の保有設備等により増減します（出典の記載）。").labelHtml, `約${n(cost0?.v)}〜${n(cost1?.v)}億円（税込）`],
    ],
  });
  const subEv = E.filter((e) => e.project === "都心部・臨海地域地下鉄");

  const BRT = "東京BRT";
  const brt = pick((v) => v.stat === BRT);
  const BRT_RE = /^東京BRT・(.+)・(平日|土休日)・(上り|下り)$/;
  const brtRoutes = [...new Set(brt.filter((v) => v.m === "1日あたりの運行回数").map((v) => v.cat.match(BRT_RE)?.[1]).filter(Boolean))];
  const ROUTE_ORDER = ["幹線ルート（勝どきルート含む）", "晴海・豊洲ルート", "選手村ルート"];
  brtRoutes.sort((a, b) => (ROUTE_ORDER.indexOf(a) + 1 || 99) - (ROUTE_ORDER.indexOf(b) + 1 || 99));
  const COLS = [["平日", "上り"], ["平日", "下り"], ["土休日", "上り"], ["土休日", "下り"]];
  const bg = (m, r, d, w) => brt.find((v) => v.m === m && v.cat === `東京BRT・${r}・${d}・${w}`)?.v;
  const brtTable = (m, unit, tip) => {
    const sum = (d, w) => brtRoutes.reduce((a, r) => a + (bg(m, r, d, w) ?? 0), 0);
    return DataTable({
      mode: "scroll", cls: "t-num",
      columns: [tip ? head("ルート", tip) : { label: "ルート" }, ...COLS.map(([d, w]) => ({ label: `${d === "土休日" ? "土曜日・休日" : d}・${w}` }))],
      rows: brtRoutes.map((r) => [esc(r), ...COLS.map(([d, w]) => `${n(bg(m, r, d, w))}${unit}`)])
        .concat([[CalcHead("3ルートの計", `計＝${brtRoutes.join("・")}の${m}の和（同じ曜日・同じ向き。いずれも2025年9月16日改正ダイヤの値）`).labelHtml,
          ...COLS.map(([d, w]) => `${n(sum(d, w))}${unit}`)]]),
      rowClass: (i) => (i === brtRoutes.length ? "is-total" : ""),
    });
  };
  const brtRun = brt.filter((v) => v.m === "1日あたりの運行回数" || v.m === "1日あたりの輸送力");
  const capNote = brt.find((v) => v.m === "1日あたりの輸送力")?.note ?? "";
  const capTip = /単車車両の定員76人/.test(capNote) ? "輸送力は、単車車両の定員76人に便数を掛けた数です（出典の注）。一部は連節車両のため、実際の輸送力はこれより多くなります。" : "";
  const perf = brt.filter((v) => ["所要時間（約）", "定時性（2分以内に到着した便の割合）", "表定速度（新橋〜勝どきBRT）"].includes(v.m));
  const perfRows = [
    ...perf.filter((v) => v.m === "所要時間（約）").map((v) => [`所要時間（${esc(v.cat.replace(/^東京BRT・/, ""))}、約）`, `${n(v.v)}分`]),
    ...perf.filter((v) => v.m.startsWith("定時性")).map((v) => [`定時性（${esc(v.cat.replace(/^東京BRT・/, ""))}）`, `${Number(v.v).toFixed(1)}%`]),
    ...perf.filter((v) => v.m.startsWith("表定速度")).map((v) => [`表定速度（${esc(v.cat.replace(/^東京BRT・/, ""))}）`, `${Number(v.v).toFixed(2)}km/h`]),
  ];
  const perfTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "項目" }, head("値", "定時性は、2分以内に到着した便の割合です。定時性と表定速度の調査の時期は、資料に記載がありません。")],
    rows: perfRows,
  });
  const plan = brt.find((v) => v.m === "1日あたりの予定便数");
  const brtStops = [...facOf("東京BRT停留所（新設）"), ...facOf("東京BRT停留所（新設の決定）")];
  const brtStatus = (s) => String(s ?? "—");
  const planTable = plan ? DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "項目" }, { label: "値" }],
    rows: [["東京駅・選手村ルートの予定便数（1日あたり）", `${n(plan.v)}便`]],
  }) : "";
  const brtStopTable = DataTable({
    mode: "stack",
    columns: [{ label: "停留所" }, { label: "ルート" }, { label: "状況" }],
    rows: brtStops.map((f) => [esc(f.name), esc(f.detail.line_or_route ?? "—"), esc(brtStatus(f.detail.status))]),
  });
  const brtEv = E.filter((e) => e.project === "東京BRT");

  const s3 = Section({
    id: "shinsen", title: "計画中の新線と東京BRT",
    body: Head("都心部・臨海地域地下鉄の事業計画案", cost0 ? `${Number(dt(cost0).slice(0, 4))}年${Number(dt(cost0).slice(5, 7))}月の事業計画案` : "", SourcesTip(S, sub) + Tip("説明", "駅名はいずれも仮称です。", { wide: true })) + subTable + subStTable +
      Head("都心部・臨海地域地下鉄の経過", "", SourcesTip(S, subEv)) + EventTable(subEv) +
      Head("東京BRTの1日あたりの運行回数", "2025年9月16日改正ダイヤ", SourcesTip(S, brtRun) + Tip("説明", "東京BRT全体のルートごとの値です。", { wide: true })) + brtTable("1日あたりの運行回数", "便") +
      Head("東京BRTの1日あたりの輸送力", "2025年9月16日改正ダイヤ。単位は人", SourcesTip(S, brtRun)) + brtTable("1日あたりの輸送力", "", capTip) +
      Head("東京BRTの所要時間・定時性・表定速度", perf[0] ? `${jaDate(dt(perf[0]))}の協議会資料` : "", SourcesTip(S, perf)) + perfTable +
      Head("東京BRTの新しいルートと停留所", plan ? esc(plan.time.match(/\d{4}年\d+月\d+日の発表/)?.[0] ?? plan.time) : "",
        SourcesTip(S, [...brtStops, ...(plan ? [plan] : [])]) + Tip("説明", "東京駅・選手村ルートの運行の開始は確認できていません。", { wide: true })) + planTable + brtStopTable +
      Head("東京BRTの経過", "", SourcesTip(S, brtEv)) + EventTable(brtEv),
  });

  // ==================================================================== 4. 自転車
  const CC = "コミュニティサイクル（中央区）";
  const cc = pick((v) => v.stat === CC);
  const ccYears = [...new Set(cc.map(fyOf))].sort((a, b) => a - b);
  const cg = (m, cat, y) => cc.find((v) => v.m === m && v.cat === cat && fyOf(v) === y)?.v;
  const ccChart = LineChart({
    label: `中央区のコミュニティサイクルの年間利用回数の推移（${fy(ccYears[0])}〜${fy(ccYears[ccYears.length - 1])}）`,
    fmt: (v) => `${n(v)}回`, xunit: "年度",
    series: [{ name: "年間利用回数", color: SERIES[0], pts: ccYears.map((y) => ({ x: y, y: cg("年間利用回数", "総数", y) })) }],
  });
  const ccLast = ccYears[ccYears.length - 1];
  const ccTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年度", `${fy(ccLast)}の値は、出典の図（画像）に書かれた数値を読み取った値です。`), { label: "年間利用回数" },
      head("サイクルポート", "区内のサイクルポートの数です。年度のどの時点の数かは、出典に記載がありません。"),
      { label: "一回会員" }, { label: "月額会員" }, { label: "法人会員" }, { label: "一日パス" }],
    rows: [...ccYears].reverse().map((y) => [nw(fy(y)), n(cg("年間利用回数", "総数", y)), `${n(cg("サイクルポート設置箇所数", "総数", y))}か所`,
      n(cg("会員登録数", "一回会員", y)), n(cg("会員登録数", "月額会員", y)), n(cg("会員登録数", "法人会員", y)), n(cg("会員登録数", "一日パス", y))]),
  });

  const HO = "駅前放置自転車等の現況と対策";
  const ho = pick((v) => v.stat === HO);
  const hoC = ho.filter((v) => v.code === CHUO && v.cat === "総数");
  const hoYears = [...new Set(hoC.filter((v) => v.ps && /調査/.test(v.time ?? "")).map(fyOf))].sort((a, b) => a - b);
  const hg = (m, y, code = CHUO, cat = "総数") => ho.find((v) => v.m === m && v.code === code && v.cat === cat && fyOf(v) === y && v.ps && /調査/.test(v.time ?? ""))?.v;
  const hoEval = pick((v) => v.stat === HO && v.m === "放置台数（自転車）" && !/調査/.test(v.time ?? "") && v.code === CHUO);
  const hoAllYears = [...new Set([...hoEval.map(fyOf), ...hoYears])].sort((a, b) => a - b);
  const hoSet = (y) => hg("放置台数（自転車）", y) ?? hoEval.find((v) => fyOf(v) === y)?.v;
  const hoChart = LineChart({
    label: `中央区の駅周辺の放置自転車の台数の推移（${fy(hoAllYears[0])}〜${fy(hoAllYears[hoAllYears.length - 1])}）`,
    fmt: (v) => `${n(v)}台`, xunit: "年度",
    series: [{ name: "放置台数（自転車）", color: SERIES[0], pts: hoAllYears.map((y) => ({ x: y, y: hoSet(y) ?? null })) }],
  });
  const useRate = (y, code = CHUO) => { const a = hg("実収容台数（自転車等駐車場）", y, code), b = hg("収容能力（自転車等駐車場）", y, code); return a == null || !b ? null : (a / b) * 100; };
  const hoTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年度", `各年度の調査日（${fy(hoYears[hoYears.length - 1])}は10月の晴天の平日の一日、おおむね午前11時ごろ）の台数です。${hoEval.length ? `${hoEval.map((v) => fy(fyOf(v))).join("・")}の放置台数は、中央区の行政評価の図の値です（ほかの欄の値は確認できていません）。` : ""}`),
      { label: "放置台数（自転車）" },
      head("乗入台数", "放置されている台数（自転車・原動機付自転車・自動二輪車）と、駐車場に止めている台数（自転車・原動機付自転車）の合計です（出典の表の乗入台数）。"),
      head("駐車場の収容能力", "駅周辺の自転車等駐車場の収容能力です（自転車・原動機付自転車の計）。"),
      head("駐車場の実収容台数", "調査日に駅周辺の自転車等駐車場に止められていた台数です。"),
      CalcHead("駐車場の利用率", `利用率＝実収容台数 ÷ 収容能力 × 100（いずれも同じ年度の駅前放置自転車等の現況と対策の中央区の計。${RND}。収容能力は8月末現在、実収容台数は調査日の値で、時点が異なります）`)],
    rows: [...hoAllYears].reverse().map((y) => [nw(fy(y)), n(hoSet(y)), n(hg("乗入台数（自転車・原付・自二の計）", y)), n(hg("収容能力（自転車等駐車場）", y)),
      n(hg("実収容台数（自転車等駐車場）", y)), pct(useRate(y), 1)]),
  });

  const hoLast = hoYears[hoYears.length - 1];
  const stV = ho.filter((v) => v.code === CHUO && v.cat !== "総数" && fyOf(v) === hoLast && v.m === "放置台数（自転車）");
  const stG = (m, cat) => ho.find((v) => v.m === m && v.code === CHUO && v.cat === cat && fyOf(v) === hoLast && /調査/.test(v.time ?? ""));
  const stRows = [...stV].sort((a, b) => b.v - a.v || a.cat.localeCompare(b.cat, "ja"));
  const stTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("駅", "東京駅は、千代田区と中央区のそれぞれに計上されています（出典の調査の方法）。駅の名前は年度によって異なることがあります。"),
      { label: "放置台数（自転車）" }, { label: "乗入台数" }, { label: "駐車場の収容能力" },
      head("放置禁止区域", "駅周辺が放置禁止区域に指定されている駅です（出典の表の＊印）。")],
    rows: stRows.map((v) => [nw(esc(v.cat)), n(v.v), n(stG("乗入台数（自転車・原付・自二の計）", v.cat)?.v), n(stG("収容能力（自転車等駐車場）", v.cat)?.v),
      /放置禁止区域/.test(v.note ?? "") ? "指定" : "—"])
      .concat([["総数", n(hg("放置台数（自転車）", hoLast)), n(hg("乗入台数（自転車・原付・自二の計）", hoLast)), n(hg("収容能力（自転車等駐車場）", hoLast)), ""]]),
    rowClass: (i) => (i === stRows.length ? "is-total" : ""),
  });

  const rate = ho.filter((v) => v.m === "自転車の放置率");
  const rw = [...new Set(rate.map((v) => v.code))].map((code) => {
    const r = rate.find((v) => v.code === code);
    return { code, area: r.area, rate: r.v, n: hg("放置台数（自転車）", hoLast, code), in: hg("乗入台数（自転車・原付・自二の計）", hoLast, code) };
  });
  const rr = rankWards(rw, (r) => r.rate);
  const rateChart = BarChartH({
    label: `23区の自転車の放置率（${fy(hoLast)}調査）`, fmt: (v) => pct(v, 1),
    rows: rr.list.map((r) => ({ name: wardName(r), v: r.rate, mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const rateTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の自転車の放置率（出典の表の値）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      head("自転車の放置率", "乗入台数に占める自転車の放置台数の割合です（出典の表の値。出典の注による）。"),
      { label: "放置台数（自転車）" }, { label: "乗入台数" }],
    rows: rr.list.map((r) => [rr.rank(r), wardCell(r), pct(r.rate, 1), n(r.n), n(r.in)]),
    rowClass: rr.rowClass,
  });

  const rm = ho.filter((v) => /^放置自転車等の/.test(v.m) && fyOf(v) === Math.max(...ho.filter((x) => /撤去/.test(x.m)).map(fyOf)));
  const rmg = (m, code, cat = "総数") => rm.find((v) => v.m === m && v.code === code && v.cat === cat)?.v;
  const rmNote = rm.find((v) => /返還台数/.test(v.m))?.note ?? "";
  const rmTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区分" }, { label: "中央区" }, { label: "区部" }],
    rows: [
      ["撤去台数", ...[CHUO, KUBU].map((c) => n(rmg("放置自転車等の撤去台数", c)))],
      ["　自転車", ...[CHUO, KUBU].map((c) => n(rmg("放置自転車等の撤去台数", c, "自転車")))],
      ["　原動機付自転車", ...[CHUO, KUBU].map((c) => n(rmg("放置自転車等の撤去台数", c, "原付")))],
      [head("返還台数", rmNote ? "返還台数と処分台数には、前の年度に撤去したものが含まれる場合があり、撤去台数とは一致しません（出典の注）。" : "").labelHtml,
        ...[CHUO, KUBU].map((c) => n(rmg("放置自転車等の返還台数", c)))],
      ["処分台数", ...[CHUO, KUBU].map((c) => n(rmg("放置自転車等の処分台数", c)))],
      [head("返還率", "出典の表の（参考）返還率です。").labelHtml, ...[CHUO, KUBU].map((c) => pct(rmg("放置自転車等の返還率", c), 1))],
    ],
  });
  const park = ho.filter((v) => v.m === "自転車等駐車場の設置数" && (v.code === CHUO || v.code === KUBU));
  const pg = (code, cat) => park.find((v) => v.code === code && v.cat === cat)?.v;
  const parkTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("区分", esc(park[0]?.note ?? "")), { label: "中央区" }, { label: "区部" }],
    rows: [["公設", ...[CHUO, KUBU].map((c) => `${n(pg(c, "公設"))}か所`)], ["民設", ...[CHUO, KUBU].map((c) => `${n(pg(c, "民設"))}か所`)],
      ["総数", ...[CHUO, KUBU].map((c) => `${n(pg(c, "総数"))}か所`)]],
    rowClass: (i) => (i === 2 ? "is-total" : ""),
  });

  const ku = facOf("区立駐輪場");
  const kn = (f, k) => (f.detail[k] == null ? null : Number(f.detail[k]));
  const kuSorted = [...ku].sort((a, b) => (a.chiiki ?? "").localeCompare(b.chiiki ?? "", "ja") || a.name.localeCompare(b.name, "ja"));
  const kuSum = (k) => ku.reduce((a, f) => a + (kn(f, k) ?? 0), 0);
  const kuTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "駐輪場", cls: "l" }, { ...head("指定利用駅", "出典（区のページ）の「指定利用駅」です。定期利用の資格に関わる駅です。"), cls: "l" }, { label: "定期利用" }, { label: "一時利用" }, { label: "構造", cls: "l" }, { label: "地域", cls: "l" }],
    rows: kuSorted.map((f) => [esc(f.name), esc(f.detail.stations ?? "—"), kn(f, "capacity_teiki") == null ? "—" : `${n(kn(f, "capacity_teiki"))}台`,
      kn(f, "capacity_ichiji") == null ? "—" : `${n(kn(f, "capacity_ichiji"))}台`, esc(f.detail.structure ?? "—"), esc(f.chiiki ?? "—")])
      .concat([[CalcHead(`計（${ku.length}か所）`, `計＝区立駐輪場の一覧（${facTime(ku[0])}の区のページ）の各駐輪場の台数の和（定期利用・一時利用それぞれ）`).labelHtml, "",
        `${n(kuSum("capacity_teiki"))}台`, `${n(kuSum("capacity_ichiji"))}台`, "", ""]]),
    rowClass: (i) => (i === ku.length ? "is-total" : ""),
  });
  const parkCap = pick((v) => v.stat === "駐輪場（中央区）");
  const pcYears = [...new Set(parkCap.map(fyOf))].sort((a, b) => a - b);
  const parkCapTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "" }, ...pcYears.map((y) => ({ label: fy(y) }))],
    rows: [[head("収容台数", "出典の図の「収容台数」です。内訳の説明は出典にありません。").labelHtml, ...pcYears.map((y) => n(parkCap.find((v) => fyOf(v) === y)?.v))]],
  });
  const mi = facOf("民設民営駐輪場");
  const noteItem = (note, key) => String(note ?? "").match(new RegExp(`${key}：([^。]+(?:。(?![^。]*：)[^。]*)*)`))?.[1]?.replace(/。$/, "") ?? "—";
  const miTable = DataTable({
    mode: "stack",
    columns: [{ label: "駐輪場" }, { label: "所在地" }, { label: "目印" }, { label: "利用料" }, { label: "地域" }],
    rows: [...mi].sort((a, b) => a.name.localeCompare(b.name, "ja")).map((f) => [esc(f.name), esc(f.address ?? "—"), esc(noteItem(f.note, "目印")), esc(noteItem(f.note, "利用料")), esc(f.chiiki ?? "—")]),
  });
  const ni = facOf("区営二輪車駐車場");
  const niTable = DataTable({
    mode: "stack",
    columns: [{ label: "駐車場" }, { label: "所在地" }, { label: "駐車できる二輪車" }, { label: "定期駐車" }, { label: "地域" }],
    rows: [...ni].sort((a, b) => a.name.localeCompare(b.name, "ja")).map((f) => [esc(f.name), esc(f.address ?? "—"), esc(noteItem(f.note, "駐車できる二輪車")),
      esc(noteItem(f.note, "定期駐車")), esc(f.chiiki ?? "—")]),
  });

  const s4 = Section({
    id: "jitensha", title: "自転車",
    body: Head("コミュニティサイクル（中央区）", `${fy(ccYears[0])}〜${fy(ccLast)}`, SourcesTip(S, cc)) + ccChart + ccTable +
      Head("駅周辺の放置自転車と自転車等駐車場", `${fy(hoAllYears[0])}〜${fy(hoAllYears[hoAllYears.length - 1])}`, SourcesTip(S, [...hoC.filter((v) => /調査/.test(v.time ?? "")), ...hoEval])) +
      hoChart + hoTable +
      Head("駅別の放置自転車", `${fy(hoLast)}調査`, SourcesTip(S, stV)) + stTable +
      Head("23区の自転車の放置率", `${fy(hoLast)}調査。棒は自転車の放置率`, SourcesTip(S, rate)) + rateChart + rateTable +
      Head("放置自転車等の撤去・返還・処分", `${fy(rm[0] ? fyOf(rm[0]) : hoLast)}中`, SourcesTip(S, rm)) + rmTable +
      Head("駅周辺の自転車等駐車場の数", park[0] ? `${jaDate(dt(park[0]))}現在` : "", SourcesTip(S, park)) + parkTable +
      Head("区立駐輪場", facTime(ku[0]), SourcesTip(S, ku)) + kuTable +
      Head("駐輪場の収容台数の推移（中央区の行政評価）", `${fy(pcYears[0])}〜${fy(pcYears[pcYears.length - 1])}`, SourcesTip(S, parkCap)
        + Tip("説明", "中央区の行政評価の図の値です。内訳の説明は出典にありません。2025年度の値は、区のオープンデータの区立駐輪場（八重洲一丁目地下を除く22か所）と民設民営駐輪場（12か所）の収容台数の和と一致します。上の区立駐輪場の一覧の計とは範囲が異なります。", { wide: true })) + parkCapTable +
      Head("民設民営駐輪場", facTime(mi[0]), SourcesTip(S, mi)) + miTable +
      Head("区営二輪車駐車場", facTime(ni[0]), SourcesTip(S, ni)) + niTable,
  });

  // ==================================================================== 5. 交通事故
  const AC = "交通人身事故発生状況", BI = "自転車関与事故";
  const ac = pick((v) => v.stat === AC), bi = pick((v) => v.stat === BI);
  const ag = (m, y, code = CHUO) => ac.find((v) => v.m === m && v.code === code && v.year === y)?.v;
  const big = (y, code = CHUO) => bi.find((v) => v.m === "自転車関与事故件数" && v.code === code && v.year === y)?.v;
  const toRate = (y) => bi.find((v) => v.m === "自転車関与率" && v.year === y)?.v;
  const acYears = [...new Set([...ac, ...bi].filter((v) => v.code === CHUO || v.lvl === "都").map((v) => v.year))].sort((a, b) => a - b);
  const biRate = (y, code = CHUO) => { const a = big(y, code), b = ag("交通人身事故の発生件数", y, code); return a == null || !b ? null : (a / b) * 100; };
  const acChart = LineChart({
    label: `中央区の交通人身事故の発生件数と自転車関与事故件数の推移（${acYears[0]}年〜${acYears[acYears.length - 1]}年）`,
    fmt: (v) => `${n(v)}件`, zero: true,
    series: [
      { name: "交通人身事故の発生件数", color: SERIES[0], pts: acYears.map((y) => ({ x: y, y: ag("交通人身事故の発生件数", y) })).filter((p) => p.y != null) },
      { name: "自転車関与事故件数", color: SERIES[1], pts: acYears.map((y) => ({ x: y, y: big(y) })).filter((p) => p.y != null) },
    ],
  });
  const biFormula = `自転車関与率＝自転車関与事故件数 ÷ 交通人身事故の発生件数 × 100（いずれも同じ年の中央区の値。自転車関与事故件数は警視庁の区市町村別自転車関与事故、発生件数は警視庁の区市町村別交通人身事故発生状況。${RND}）`;
  const acTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年", "各年1月1日から12月31日までの数です。区の値は高速道路上の事故を含みません。"), { label: "発生件数" }, { label: "死者数" },
      { label: "負傷者数" }, head("自転車関与事故件数", "自転車に乗っていた人が第1当事者または第2当事者となった事故の件数です（自転車どうしの事故は1件）。"),
      CalcHead("自転車関与率", biFormula),
      head("自転車関与率（都内全体）", "警視庁の表の率です。都内全体（高速道路上の事故を含む）の値です。")],
    rows: [...acYears].reverse().map((y) => [nw(`${y}年`), n(ag("交通人身事故の発生件数", y)), n(ag("交通人身事故の死者数", y)), n(ag("交通人身事故の負傷者数", y)),
      n(big(y)), pct(biRate(y), 1), pct(toRate(y), 1)]),
  });

  const acLast = Math.max(...ac.filter((v) => v.m === "交通人身事故の発生件数").map((v) => v.year));
  const popV = kotsu.values.filter((v) => v.field === "人口" && v.as_of === `${acLast + 1}-01-01`);
  const popOf = (code) => popV.find((v) => v.code === code)?.v;
  const acW = [...new Set(ac.filter((v) => v.year === acLast).map((v) => v.code))].map((code) => {
    const r = ac.find((v) => v.code === code && v.year === acLast);
    const cnt = ag("交通人身事故の発生件数", acLast, code), pop = popOf(code);
    return { code, area: r.area, cnt, per: cnt != null && pop ? (cnt / pop) * 10000 : null };
  });
  const ar = rankWards(acW, (r) => r.cnt, 0);
  const acWChart = BarChartH({
    label: `23区の交通人身事故の発生件数（${acLast}年中）`, fmt: (v) => `${n(v)}件`,
    rows: ar.list.filter((r) => r.code !== KUBU).map((r) => ({ name: wardName(r), v: r.cnt, mark: r.code === CHUO })),
  });
  const perFormula = `人口1万人あたり＝交通人身事故の発生件数（${acLast}年中）÷ 人口（住民基本台帳による東京都の世帯と人口 第2表、${acLast + 1}年1月1日現在、外国人を含む総数）× 10,000（小数第2位を四捨五入）。`
    + "分母は区に住む人の数で、区内で働く人・学ぶ人や区内を通る人は含みません。";
  const acWTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の交通人身事故の発生件数（${acLast}年中）を多い順に並べた順位（同じ件数は同じ順位）`), { label: "区", cls: "l" },
      { label: "発生件数" }, CalcHead("人口1万人あたり", perFormula),
      head("死者数", "出典の表の欄が空欄の区は「—」としています。"), { label: "負傷者数" }, { label: "自転車関与事故件数" },
      CalcHead("自転車関与率", biFormula.replace("同じ年の中央区の値", `${acLast}年中の各区の値`))],
    rows: ar.list.map((r) => [ar.rank(r), wardCell(r), n(r.cnt), r.per == null ? "—" : r.per.toFixed(1),
      n(ag("交通人身事故の死者数", acLast, r.code)), n(ag("交通人身事故の負傷者数", acLast, r.code)), n(big(acLast, r.code)), pct(biRate(acLast, r.code), 1)]),
    rowClass: ar.rowClass,
  });

  const s5 = Section({
    id: "jiko", title: "交通事故",
    body: Head("中央区の交通人身事故", `${acYears[0]}年中〜${acYears[acYears.length - 1]}年中（各年1月1日から12月31日まで）`, SourcesTip(S, [...ac, ...bi].filter((v) => v.code === CHUO || v.lvl === "都"))) +
      acChart + acTable +
      Head("23区の交通人身事故", `${acLast}年中。棒は発生件数`, SourcesTip(S, [...ac.filter((v) => v.year === acLast), ...bi.filter((v) => v.year === acLast && v.lvl !== "都"), ...popV])) +
      acWChart + acWTable,
  });

  // ==================================================================== 6. 位置図
  const stByName = new Map();
  for (const f of facOf("鉄道駅（路線ごと）").filter((f) => f.lat != null)) {
    if (!stByName.has(f.name)) stByName.set(f.name, []);
    stByName.get(f.name).push(f);
  }
  const opLabel = (o) => (o === "東京地下鉄" ? "東京メトロ" : o);
  const points = [
    ...[...stByName.entries()].map(([name, fs]) => {
      const byOp = new Map();
      for (const f of fs) { const o = opLabel(f.detail.operator); byOp.set(o, [...(byOp.get(o) ?? []), lineName(f.detail.line_or_route)]); }
      return { kind: "station", lat: fs.reduce((a, f) => a + f.lat, 0) / fs.length, lon: fs.reduce((a, f) => a + f.lon, 0) / fs.length,
        title: `${name}（${[...byOp.entries()].map(([o, ls]) => `${o} ${ls.join("・")}`).join("／")}）` };
    }),
    ...facOf("路線バス停留所").filter((f) => f.lat != null).map((f) => ({ kind: "bus", lat: f.lat, lon: f.lon,
      title: `${f.name}（${f.detail.operator ?? ""} ${String(f.detail.line_or_route ?? "").split(",").join("・")}）` })),
    ...ku.filter((f) => f.lat != null).map((f) => ({ kind: "kuritsu", lat: f.lat, lon: f.lon, title: `${f.name}（区立駐輪場）` })),
    ...mi.filter((f) => f.lat != null).map((f) => ({ kind: "minsetsu", lat: f.lat, lon: f.lon, title: `${f.name}（民設民営駐輪場）` })),
  ];
  const noPos = [...ku, ...mi].filter((f) => f.lat == null);
  const map = KotsuMap({ rings: kotsu.outline?.rings, points, label: "中央区の鉄道駅・路線バス停留所・駐輪場の位置図" });
  const mapSrc = [...(kotsu.outline ? [{ s: kotsu.outline.s, year: 2026 }] : []), ...facOf("鉄道駅（路線ごと）").slice(0, 1), ...[...new Map(facOf("路線バス停留所").map((f) => [f.s, f])).values()], ...ku.slice(0, 1), ...ku.filter((f) => f.cs).slice(0, 1).map((f) => ({ s: f.cs, year: 2026 })), ...mi.slice(0, 1)];
  const mapNote = calcTip("駅の位置＝国土数値情報 駅別乗降客数データ（2024年度）の駅の線（ホームのおおよその位置）の頂点の平均。路線ごとの位置を、同じ名前の駅でさらに平均しています（駅の建物や出入口の位置ではありません）。")
    + `<span class="tip__row">区の境界は国土数値情報 行政区域データ（2026年1月1日）、路線バス停留所は都営バスが都営バス GTFS-JP（2026年12月15日版。のりばをまとめた停留所の位置。その位置が区の外の停留所は区内ののりばの位置）、ほかの事業者が国土数値情報 バス停留所データ（2022年。標柱の位置ごと）、区立駐輪場は区のオープンデータ（公営駐輪場一覧）、民設民営駐輪場は区のオープンデータ（民設民営駐輪場一覧）の緯度・経度です。`
    + `${noPos.length ? `緯度・経度が資料に無い駐輪場（${noPos.map((f) => f.name).join("・")}）と区営二輪車駐車場、江戸バスの停留所は載せていません。` : ""}点にポインターを合わせると名前が出ます。</span>`;
  const s6 = Section({
    id: "ichi", title: "駅・バス停留所・駐輪場の位置",
    body: Head("位置図", "", SourcesTip(S, mapSrc) + Tip("説明", mapNote, { wide: true })) + map,
  });

  const toc = [["tetsudo", "鉄道"], ["bus", "バス"], ["shinsen", "計画中の新線と東京BRT"], ["jitensha", "自転車"], ["jiko", "交通事故"], ["ichi", "駅・バス停留所・駐輪場の位置"]];
  const intro = `${Breadcrumb("中央区の基本情報", "交通")}
<h1 class="page-title">交通</h1>
<p class="page-lead">中央区の鉄道・バス・計画中の新線と東京BRT・自転車・交通事故について、国・東京都・警視庁・中央区が公表している資料から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}${s6}</main>`;
}
