import { esc, join, n, wardShort, addrHtml } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES, MUTED } from "./Chart.js";
import { head, CalcHead, SourcesTip, Head } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 地価（kihon/chika.html。区の平均価格・23区の平均価格・標準地と基準地の価格と位置・共通地点）。
 * 数はすべて公的な統計（国土交通省・東京都財務局）の値（dist/data/kihon/chika.json ＝ pub.stat_value の分野「地価」と
 * pub.v_facility の標準地・基準地。書き出しは tools/kihon_chika.py）。
 * 人口・暮らしのページ（KihonPage.js・KurashiPage.js）と同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、
 * 順位・地点の数・半年の変動率など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料（どの表の、いつの値か）を書く。
 * 解釈・評価の言葉は書かない。
 * 地図は素の SVG（外の地図タイルは使わない。CSP の img-src 'self' のまま）。下地は区の境界（国土数値情報 行政区域データ）だけ。
 */
const CHUO = "13102", KUBU = "13100";
const KOJI = "地価公示", CHOSA = "都道府県地価調査";
const USES = [["住宅地", "住宅地"], ["商業地", "商業地"], ["総数", "全用途"]];
const YEN = "円/㎡";

/** 変動率（%）。正の数に「+」。無い値は「—」 */
const rate = (v, d = 1) => (v == null ? "—" : `${v > 0 ? "+" : ""}${Number(v).toFixed(d)}%`);
/** 目盛りの変動率（整数は小数なし） */
const rateTick = (v) => (Number.isInteger(v) ? `${v > 0 ? "+" : ""}${v}%` : rate(v));
/** 四捨五入（小数第2位を四捨五入して小数第1位まで）。(b − a) ÷ a × 100 を整数の計算で（2進数の小数の誤差で .x5 が切り下がらないように） */
function changePct(a, b) {
  if (a == null || b == null || !a) return null;
  const num = (b - a) * 1000, den = a;             // 1000 倍 ÷ a ＝ 変動率の 10 倍
  const q = Math.floor((2 * Math.abs(num) + den) / (2 * den));
  return (Math.sign(num) * q) / 10;
}
/** 地点の番号（「中央5-1」）の並べ方：用途の番号（中央-N は 0、中央5-N は 5）→ 連番 */
const ptKey = (name) => {
  const m = String(name).match(/中央(\d*)-(\d+)/);
  return m ? [Number(m[1] || 0), Number(m[2])] : [99, 0];
};
const byPt = (a, b) => { const x = ptKey(a.name), y = ptKey(b.name); return x[0] - y[0] || x[1] - y[1]; };
/** 地点の行の id（地図の点から飛ぶ先）。地価公示 k・地価調査 c ＋ 番号（中央-1 → 0-1、中央5-1 → 5-1） */
const ptId = (survey, name) => `pt-${survey === KOJI ? "k" : "c"}-${String(name).replace(/^中央/, "").replace(/^-/, "0-")}`;
const ptLabel = (survey) => (survey === KOJI ? "標準地" : "基準地");
/** 所在の書き方：区の名前（すべて中央区）を省き、全角の数字・ハイフンを半角に（出典の文字のまま、字の幅だけ変える） */
const addr = (s) => (s ? String(s).replace(/^中央区/, "").replace(/[０-９]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0xfee0)).replace(/[－‐−]/g, "-") : "—");
/** 用途地域の略称（国土数値情報の表記）→ 正式な名前 */
const ZONING = {
  "1低専": "第一種低層住居専用地域", "2低専": "第二種低層住居専用地域", "1中専": "第一種中高層住居専用地域",
  "2中専": "第二種中高層住居専用地域", "1住居": "第一種住居地域", "2住居": "第二種住居地域", "準住居": "準住居地域",
  "田園住": "田園住居地域", "近商": "近隣商業地域", "商業": "商業地域", "準工": "準工業地域", "工業": "工業地域", "工専": "工業専用地域",
};

export function ChikaPage({ chika }) {
  const V = chika.values;
  // 東京都財務局の資料は、サイトポリシーにより引用元を「東京都財務局出典」と書く
  const S = Object.fromEntries(Object.entries(chika.sources).map(([k, s]) => [k, s.publisher === "東京都財務局" ? { ...s, publisher: "東京都財務局出典" } : s]));
  const F = chika.facilities;
  const yearsOf = (vals) => [...new Set(vals.map((v) => v.year))].sort((a, b) => a - b);
  const dateOf = (stat) => (stat === KOJI ? "1月1日" : "7月1日");
  const surveyName = (stat) => (stat === KOJI ? "地価公示" : "都道府県地価調査");

  // ======================================================== 1. 中央区の平均価格
  const avg = (stat) => V.filter((v) => v.stat === stat && (v.m === "平均価格" || v.m === "対前年平均変動率"));
  const getA = (vals, m, cat, code, y) => vals.find((v) => v.m === m && v.cat === cat && v.code === code && v.year === y);
  /** 年の欄の説明（出典の表の書き方の違い）。値の note から、その年の注を改まった文にして出す */
  const yearNote = (vals, y) => {
    const notes = new Set(vals.filter((v) => v.year === y && v.m === "平均価格" && v.note).map((v) => v.note));
    const out = [];
    for (const t of notes) {
      if (/1円単位/.test(t)) out.push("この年の平均価格は、出典の表に1円単位で記載されている値をそのまま掲載しています（ほかの年は100円未満を四捨五入した値です）。");
      else if (/R4年調査/.test(t)) out.push("この年の平均価格は、出典の表（シート「R4年調査」）の値です。同シートの対象年の欄には2021年と記載されていますが、値は東京都財務局の令和4年地価調査の概要の平均価格と一致するため、2022年の値として掲載しています。");
    }
    return out.length ? Tip("説明", out.map(esc).join("<br>"), { wide: true }) : "";
  };
  const avgNote = "平均価格は、区内の同じ用途の地点の価格を平均した値です（出典の表の値）。調査の対象の地点は年ごとに入れ替わることがあります。";
  const rateNote = "対前年平均変動率は、前年の同じ時点からの変動率で、出典の表の値です。平均価格の前年からの増減の割合とは一致しない場合があります。";
  const twoRows = `上段は平均価格（${YEN}）、下段は対前年平均変動率です。${avgNote}${rateNote}`;

  function cityBlock(stat) {
    const vals = avg(stat);
    const ys = yearsOf(vals);
    const at = dateOf(stat);
    const cols = [{ label: "年" }];
    for (const [cat, label] of USES) {
      cols.push(head(`${label}（中央区）`, twoRows));
      cols.push({ label: `${label}（区部）` });
    }
    const cell = (cat, code, y) => {
      const p = getA(vals, "平均価格", cat, code, y)?.v, r = getA(vals, "対前年平均変動率", cat, code, y)?.v;
      return `${n(p)}<div class="cell-note">${rate(r)}</div>`;
    };
    const table = DataTable({
      mode: "scroll", cls: "t-num", columns: cols,
      rows: [...ys].reverse().map((y) => [`<span class="nw">${y}年</span>${yearNote(vals, y)}`, ...USES.flatMap(([cat]) => [cell(cat, CHUO, y), cell(cat, KUBU, y)])]),
    });
    const line = (cat, code) => ys.map((y) => ({ x: y, y: getA(vals, "対前年平均変動率", cat, code, y)?.v })).filter((p) => p.y != null);
    const chart = LineChart({
      label: `中央区と区部の対前年平均変動率の推移（${surveyName(stat)}、${ys[0]}年〜${ys[ys.length - 1]}年、各年${at}現在）`,
      fmt: rateTick, tipFmt: (v) => rate(v), zero: true,
      series: [
        { name: "住宅地（中央区）", color: SERIES[0], pts: line("住宅地", CHUO) },
        { name: "商業地（中央区）", color: SERIES[1], pts: line("商業地", CHUO) },
        { name: "住宅地（区部）", color: SERIES[0], dash: true, pts: line("住宅地", KUBU) },
        { name: "商業地（区部）", color: SERIES[1], dash: true, pts: line("商業地", KUBU) },
      ],
    });
    // 地価調査の2022年の値は、令和4年東京都基準地価格の概要の平均価格と一致する（年の欄の説明）。その資料も出典に挙げる
    const R4 = stat === CHOSA ? Object.keys(S).find((id) => /01-01_r4gaiyou/.test(S[id].url)) : null;
    const src = vals.filter((v) => v.code === CHUO || v.code === KUBU).concat(R4 ? [{ s: R4, year: 2022 }] : []);
    return Head(`中央区の用途別の平均価格と対前年平均変動率（${surveyName(stat)}）`,
      `${ys[0]}年〜${ys[ys.length - 1]}年の各${at}現在。価格は1平方メートル当たり（${esc(YEN)}）。区部は23区の値。グラフは対前年平均変動率（実線は中央区、点線は区部）`,
      SourcesTip(S, src)) + chart + table;
  }
  const s1 = Section({
    id: "heikin", title: "中央区の平均価格",
    body: cityBlock(KOJI) + cityBlock(CHOSA),
  });

  // ======================================================== 2. 23区の平均価格
  function wardBlock(stat, { withChart }) {
    const vals = avg(stat);
    const y = Math.max(...vals.map((v) => v.year));
    const vy = vals.filter((v) => v.year === y && (v.lvl === "区" || v.code === KUBU));
    const codes = [...new Set(vy.map((v) => v.code))];
    const rows = codes.map((code) => {
      const g = (m, cat) => vy.find((v) => v.code === code && v.m === m && v.cat === cat)?.v;
      return { code, area: wardShort(code === KUBU ? "区部" : vy.find((v) => v.code === code).area), g, key: g("平均価格", "住宅地") };
    });
    const wards = rows.filter((r) => r.code !== KUBU && r.key != null).sort((a, b) => b.key - a.key || a.code.localeCompare(b.code));
    const kubu = rows.find((r) => r.code === KUBU);
    const list = [...wards, ...(kubu ? [kubu] : [])];
    const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => x.key > r.key).length}`);
    const tbl = vy.find((v) => v.m === "平均価格")?.table ?? "";
    const time = `${y}年${dateOf(stat)}現在`;
    const cols = [CalcHead("住宅地の順位", `順位＝23区の住宅地の平均価格（${tbl}、${time}の値）を高い順に並べた順位（同じ値は同じ順位）`), { label: "区", cls: "l" }];
    for (const [, label] of USES) {
      cols.push(head(label, twoRows));
    }
    const table = DataTable({
      mode: "scroll", cls: "t-num", columns: cols,
      rows: list.map((r) => [rank(r), esc(r.area), ...USES.map(([cat]) => `${n(r.g("平均価格", cat))}<div class="cell-note">${rate(r.g("対前年平均変動率", cat))}</div>`)]),
      rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : ""),
    });
    const chart = withChart ? BarChartH({
      label: `23区の住宅地の平均価格（${surveyName(stat)}、${time}）`,
      fmt: (v) => `${n(v)}円/㎡`,
      rows: list.map((r) => ({ name: r.area, v: r.key, mark: r.code === CHUO, ref: r.code === KUBU })),
    }) : "";
    return { y, time, src: vy, chart, table };
  }
  const wk = wardBlock(KOJI, { withChart: true });
  const wc = wardBlock(CHOSA, { withChart: true });
  const s2 = Section({
    id: "ku23", title: "23区の平均価格",
    body: Head(`23区の用途別の平均価格（地価公示）`, `${wk.time}。価格は1平方メートル当たり（${esc(YEN)}）。棒は住宅地の平均価格`, SourcesTip(S, wk.src)) + wk.chart + wk.table +
      Head(`23区の用途別の平均価格（都道府県地価調査）`, `${wc.time}。価格は1平方メートル当たり（${esc(YEN)}）。棒は住宅地の平均価格`, SourcesTip(S, wc.src)) + wc.chart + wc.table,
  });

  // ======================================================== 3. 標準地・基準地の価格
  const kindOf = (stat) => (stat === KOJI ? "地価公示の標準地" : "都道府県地価調査の基準地");
  const priceM = (stat) => (stat === KOJI ? "地価公示価格" : "基準地価格");
  const pts = (stat) => F.filter((f) => f.kind === kindOf(stat)).sort(byPt);
  const pv = (stat, f, m, y) => V.find((v) => v.stat === stat && v.m === m && v.cat === f.detail.category && (y == null || v.year === y));
  const ptVals = (stat) => V.filter((v) => v.stat === stat && (v.m === priceM(stat) || v.m === "対前年変動率"));
  const lastYear = (stat) => Math.max(...ptVals(stat).map((v) => v.year));

  // 地点の数（計算した値）
  const cnt = (stat, use) => pts(stat).filter((f) => !use || f.detail.use === use).length;
  const ksjK = S[pts(KOJI)[0]?.s]?.title ?? "", ksjC = S[pts(CHOSA)[0]?.s]?.title ?? "";
  const countTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [CalcHead("地点の数", `地点の数＝出典のデータに載っている中央区の地点を、用途ごとに数えた数（地価公示は${ksjK}、${lastYear(KOJI)}年1月1日現在。`
      + `地価調査は${ksjC}、${lastYear(CHOSA)}年7月1日現在）`), { label: "住宅地" }, { label: "商業地" }, { label: "計" }],
    rows: [KOJI, CHOSA].map((stat) => [`${surveyName(stat)}の${ptLabel(stat)}`, n(cnt(stat, "住宅地")), n(cnt(stat, "商業地")), n(cnt(stat))]),
  });

  // 地図
  const map = PointMap({
    boundary: chika.boundary?.rings ?? [],
    points: [KOJI, CHOSA].flatMap((stat) => pts(stat).map((f) => {
      const y = lastYear(stat);
      const p = pv(stat, f, priceM(stat), y)?.v, r = pv(stat, f, "対前年変動率", y)?.v;
      return {
        lat: f.lat, lon: f.lon, survey: stat, use: f.detail.use, href: `#${ptId(stat, f.name)}`,
        title: `${surveyName(stat)} ${ptLabel(stat)} ${f.name}（${f.detail.use}）　${addr(f.address)}　${y}年${dateOf(stat)} ${p == null ? "—" : `${n(p)}円/㎡`}`
          + (r == null ? "" : `　対前年変動率 ${rate(r)}`),
      };
    })),
    label: "中央区の地価公示の標準地と都道府県地価調査の基準地の位置",
  });
  const mapSrc = (() => {
    const rows = [...new Set(F.map((f) => f.s))].filter((id) => S[id]).map((id) => {
      const s = S[id];
      return `<span class="tip__row"><a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${s.title}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(s.title)}</a>`
        + `<span class="cell-note">${esc(s.publisher)}・取得 ${esc(s.retrieved_on)}。地点の位置（加工して作成）</span></span>`;
    });
    const b = chika.boundary?.source;
    if (b) {
      rows.push(`<span class="tip__row"><a class="src" href="${esc(b.url)}" title="${esc(`${b.title}／取得 ${b.retrieved_on}`)}" target="_blank" rel="noopener">${esc(b.title)}</a>`
        + `<span class="cell-note">${esc(b.publisher)}・取得 ${esc(b.retrieved_on)}。区の境界（加工して作成）</span></span>`);
    }
    return Tip("出典", `<span class="tip__title">出典</span>${rows.join("")}`, { wide: true });
  })();

  /** 地点の価格の表（番号の順）。年ごとの価格と、最新の年の対前年変動率 */
  function pointTable(stat) {
    const list = pts(stat);
    const ys = yearsOf(V.filter((v) => v.stat === stat && v.m === priceM(stat)));
    const y = ys[ys.length - 1];
    const status = (f) => {
      const st = f.detail.selection_status;
      if (!st || st === "継続") return "";
      const t = st === "新設・選定替え"
        ? `選定の状況：新設・選定替え（出典の記載）。${y}年に新設または選定替えされた地点で、${y - 1}年以前の価格は出典のデータにありません。`
        : /休止/.test(st)
          ? `選定の状況：${st}（出典の記載）。調査の対象でない年の価格は出典のデータにありません。`
          : `選定の状況：${st}（出典の記載）。`;
      return Tip("説明", esc(t));
    };
    return DataTable({
      mode: "scroll", cls: "t-num",
      columns: [{ label: "番号", cls: "l" }, { ...head("所在", "住居表示です（地番は下の「詳細」の表に掲載しています）。下段は地域です。"), cls: "l" },
        ...ys.map((yy) => ({ label: `${yy}年` })),
        head("対前年変動率", `${y}年${dateOf(stat)}の価格の、前年の同じ地点の価格からの変動率で、出典の値です（小数第2位を四捨五入）。前年に価格の無い地点は「—」です。`)],
      rows: list.map((f) => [`<span id="${esc(ptId(stat, f.name))}" class="nw">${esc(f.name)}</span>${status(f)}<div class="cell-note">${esc(f.detail.use)}</div>`,
        `${addrHtml(addr(f.address))}<div class="cell-note">${esc(f.chiiki ?? "—")}</div>`,
        ...ys.map((yy) => n(pv(stat, f, priceM(stat), yy)?.v)), rate(pv(stat, f, "対前年変動率", y)?.v)]),
    });
  }
  /** 地点の詳細（地番・地積・利用の現況・最寄り駅・用途地域・建蔽率・容積率）。出典のデータの記載のまま */
  function detailTable(stat) {
    const d = (f, k) => f.detail[k] ?? "";
    return DataTable({
      mode: "scroll", cls: "t-num",
      columns: [{ label: "番号", cls: "l" }, { label: "所在及び地番", cls: "l" }, { label: "地積（㎡）" }, { label: "利用の現況", cls: "l" },
        { label: "最寄り駅", cls: "l" }, head("駅からの距離（m）", "出典の道路距離です。「近接」は、出典で駅に近接する地点と区分されているもので、距離の値はありません。"), { label: "用途地域", cls: "l" }, { label: "建蔽率（%）" }, { label: "容積率（%）" }],
      rows: pts(stat).map((f) => [`<span class="nw">${esc(f.name)}</span>`, addrHtml(addr(d(f, "address_lot"))), n(d(f, "land_area_m2") === "" ? null : Number(d(f, "land_area_m2"))), esc(d(f, "current_use")),
        esc(d(f, "nearest_station")), d(f, "station_proximity") ? esc(d(f, "station_proximity")) : n(d(f, "station_distance_m") === "" ? null : Number(d(f, "station_distance_m"))),
        esc(ZONING[d(f, "zoning")] ?? d(f, "zoning")), esc(d(f, "building_coverage_pct")), esc(d(f, "floor_area_ratio_pct"))]),
    });
  }
  const ptBlock = (stat) => {
    const ys = yearsOf(V.filter((v) => v.stat === stat && v.m === priceM(stat)));
    return Head(`${surveyName(stat)}の${ptLabel(stat)}の価格`,
      `${ys[0]}年〜${ys[ys.length - 1]}年の各${dateOf(stat)}現在。価格は1平方メートル当たり（${esc(YEN)}）。番号の順`,
      Tip("説明", "「—」は、出典のデータにその年の価格が無いことを示します。", { wide: true }) + SourcesTip(S, ptVals(stat))) +
      pointTable(stat) +
      Disclosure(`${ptLabel(stat)}の詳細（地番・地積・利用の現況・用途地域など）を開く`, detailTable(stat), { cls: "kihon-more" });
  };
  const s3 = Section({
    id: "chiten", title: "標準地・基準地の価格",
    body: Head("地点の数", `地価公示は${lastYear(KOJI)}年1月1日現在、都道府県地価調査は${lastYear(CHOSA)}年7月1日現在`, SourcesTip(S, F.map((f) => ({ s: f.s, year: lastYear(KOJI) })))) + countTable +
      Head("標準地と基準地の位置", `丸は地価公示の標準地、四角は都道府県地価調査の基準地。点を選ぶと下の表のその地点に移動します`, mapSrc) + map +
      ptBlock(KOJI) + ptBlock(CHOSA),
  });

  // ======================================================== 4. 地価公示と地価調査の共通地点
  const pairs = pts(KOJI).filter((f) => f.detail.common_pair_number).map((k) => {
    const cname = String(k.detail.common_pair_number).replace(/^基準地\s*/, "");
    const c = pts(CHOSA).find((f) => f.name === cname);
    return { k, c };
  }).filter((p) => p.c);
  const yK = lastYear(KOJI), yC = lastYear(CHOSA);
  const half1 = (p) => pv(KOJI, p.k, "対前回地価調査変動率", yK);
  const cPrev = (p) => pv(CHOSA, p.c, "基準地価格", yC - 1)?.v;
  const kNow = (p) => pv(KOJI, p.k, "地価公示価格", yK)?.v;
  const cNow = (p) => pv(CHOSA, p.c, "基準地価格", yC)?.v;
  const h1src = pairs.map(half1).find(Boolean);
  const pairTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("地点", "上段は地価公示の標準地の番号、中段は同じ地点の都道府県地価調査の基準地の番号、下段は所在（住居表示）です。"),
      { label: `${yC - 1}年7月1日` },
      head("変動率（前半）", `${yC - 1}年7月1日の基準地の価格から${yK}年1月1日の標準地の価格への変動率で、出典の値です（${esc(h1src ? (S[h1src.s]?.title ?? "") : "")}の「対前回地価調査変動率」）。`),
      { label: `${yK}年1月1日` },
      CalcHead("変動率（後半）", `変動率＝（${yC}年7月1日の基準地の価格 − ${yK}年1月1日の標準地の価格）÷ ${yK}年1月1日の標準地の価格 × 100`
        + `（基準地の価格は${ksjC}、標準地の価格は${ksjK}の値。小数第2位を四捨五入）`),
      { label: `${yC}年7月1日` }],
    rows: pairs.map((p) => [`<span class="nw">標準地 ${esc(p.k.name)}</span><div class="cell-note nw">基準地 ${esc(p.c.name)}</div><div class="cell-note">${esc(addr(p.k.address))}</div>`,
      n(cPrev(p)), rate(half1(p)?.v), n(kNow(p)), rate(changePct(kNow(p), cNow(p))), n(cNow(p))]),
  });
  const s4 = Section({
    id: "kyotsu", title: "地価公示と都道府県地価調査の共通地点",
    body: Head("共通地点の半年ごとの価格の変動",
      `${yC - 1}年7月1日（地価調査）・${yK}年1月1日（地価公示）・${yC}年7月1日（地価調査）の価格（${esc(YEN)}）`,
      Tip("説明", esc(`共通地点は、地価公示の標準地と都道府県地価調査の基準地が同じ地点のものです（${n(pairs.length)}組）。`), { wide: true }) + SourcesTip(S, pairs.flatMap((p) => [half1(p), pv(KOJI, p.k, "地価公示価格", yK), pv(CHOSA, p.c, "基準地価格", yC)]).filter(Boolean))) + pairTable,
  });

  const toc = [["heikin", "中央区の平均価格"], ["ku23", "23区の平均価格"], ["chiten", "標準地・基準地の価格"], ["kyotsu", "共通地点"]];
  const intro = `${Breadcrumb("中央区の基本情報", "地価")}
<h1 class="page-title">地価</h1>
<p class="page-lead">中央区の地価について、国の地価公示（各年1月1日時点の標準地の価格）と東京都の都道府県地価調査（各年7月1日時点の基準地の価格）の値を、国土交通省と東京都財務局が公表している資料から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}</main>`;
}

/**
 * 地点の地図（素の SVG）。下地は区の境界だけ。経度は緯度の余弦で縮めて、距離の比を合わせる（区の範囲では十分）。
 * 縦長の区なので、高さを決めて（PC もスマホも同じ 1 枚）、幅は画面に合わせて縮む（width 100%・height は属性。CSS の .chart__svg は使わない）。
 * 色は用途（住宅地・商業地）、形は調査（丸＝地価公示、四角＝地価調査）。点の <title> で値が出て、点を選ぶと表の行へ移る。
 * @param {{boundary:number[][][], points:{lat:number,lon:number,survey:string,use:string,href:string,title:string}[], label:string}} p
 */
function PointMap({ boundary, points, label }) {
  const all = [...boundary.flat(), ...points.map((p) => [p.lon, p.lat])];
  if (!all.length) return "";
  const lons = all.map((p) => p[0]), lats = all.map((p) => p[1]);
  const lon0 = Math.min(...lons), lon1 = Math.max(...lons), lat0 = Math.min(...lats), lat1 = Math.max(...lats);
  const kx = Math.cos((((lat0 + lat1) / 2) * Math.PI) / 180);
  const H = 640, PAD = 14, BOTTOM = 34;
  const k = (H - PAD - BOTTOM) / (lat1 - lat0);
  const W = Math.round((lon1 - lon0) * kx * k + PAD * 2);
  const X = (lon) => PAD + (lon - lon0) * kx * k;
  const Y = (lat) => PAD + (lat1 - lat) * k;
  const land = boundary.length
    ? `<path d="${boundary.map((r) => r.map(([lo, la], i) => `${i ? "L" : "M"}${X(lo).toFixed(1)},${Y(la).toFixed(1)}`).join("") + "Z").join("")}" fill="#f3f4f5" stroke="${MUTED}" stroke-width="1.2" fill-rule="evenodd"/>`
    : "";
  const color = (use) => (use === "住宅地" ? SERIES[0] : SERIES[1]);
  const mark = (p) => {
    const x = X(p.lon), y = Y(p.lat);
    const shape = p.survey === "地価公示"
      ? `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="5" fill="${color(p.use)}" stroke="#ffffff" stroke-width="1"/>`
      : `<rect x="${(x - 4.5).toFixed(1)}" y="${(y - 4.5).toFixed(1)}" width="9" height="9" fill="${color(p.use)}" stroke="#ffffff" stroke-width="1"/>`;
    return `<a href="${esc(p.href)}" aria-label="${esc(p.title)}"><title>${esc(p.title)}</title>${shape}</a>`;
  };
  // 地価調査（四角）を下に、地価公示（丸）を上に描く（共通地点は同じ場所に重なる）
  const marks = join([...points].sort((a, b) => (a.survey === b.survey ? 0 : a.survey === "地価公示" ? 1 : -1)), mark);
  // 縮尺（500m）。緯度 1 度 ≒ 111.32km（区の範囲では十分）
  const m500 = (0.5 / 111.32) * k;
  const sy = H - 14;
  const scale = `<line x1="${PAD}" x2="${(PAD + m500).toFixed(1)}" y1="${sy}" y2="${sy}" stroke="#5b6168" stroke-width="2"/>` +
    `<line x1="${PAD}" x2="${PAD}" y1="${sy - 4}" y2="${sy + 4}" stroke="#5b6168" stroke-width="1.5"/>` +
    `<line x1="${(PAD + m500).toFixed(1)}" x2="${(PAD + m500).toFixed(1)}" y1="${sy - 4}" y2="${sy + 4}" stroke="#5b6168" stroke-width="1.5"/>` +
    `<text x="${(PAD + m500 + 8).toFixed(1)}" y="${sy + 4}" class="chart__reftext">500m</text>`;
  const legend = `<ul class="chart__legend">${join([
    ["地価公示の標準地（住宅地）", "c", SERIES[0]], ["地価公示の標準地（商業地）", "c", SERIES[1]],
    ["都道府県地価調査の基準地（住宅地）", "r", SERIES[0]], ["都道府県地価調査の基準地（商業地）", "r", SERIES[1]],
  ], ([t, s, c]) => `<li><svg width="18" height="10" aria-hidden="true">${s === "c"
    ? `<circle cx="9" cy="5" r="4.5" fill="${c}"/>` : `<rect x="4.5" y="0.5" width="9" height="9" fill="${c}"/>`}</svg>${esc(t)}</li>`)}</ul>`;
  return `<figure class="chart">${legend}<svg width="100%" height="${H}" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(label)}">${land}${marks}${scale}</svg></figure>`;
}
