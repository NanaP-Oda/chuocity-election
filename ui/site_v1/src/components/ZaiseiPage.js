import { esc, join, n, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, srcName, Head } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 財政（kihon/zaisei.html。予算・決算・普通会計の決算・財政指標・23区の歳入と歳出・基金と区債・個人住民税・区有財産）。
 * 数はすべて公表資料（総務省の市町村決算カード・東京都統計年鑑・東京都の特別区普通会計決算の概要・中央区の予算書・決算書・財政白書・予算（案）の概要）の値
 * （dist/data/kihon/zaisei.json ＝ pub.v_stat_value の分野「財政」。1人当たりの分母は分野「人口」の住民基本台帳の人口。tools/kihon_zaisei.py が書き出す）。
 * 人口・暮らしのページ（KihonPage.js・KurashiPage.js）と同じ作法：出典は小見出しの横のバルーン、時点と単位は小見出しの下に1行、
 * 割合・増減・1人当たり・順位・単位のそろえ（千円 → 百万円）など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料を書く（CalcHead）。
 * 解釈・評価の言葉は書かない（「健全」「良い」などを付けない。数と比較だけ）。
 * 財政力指数・実質公債費比率は区部の値が出典に無いので、推移は中央区だけ（23区の比較は決算カードの各区の値で）。
 */
const CHUO = "13102", KUBU = "13100";
const ACC = ["一般会計", "国民健康保険事業会計", "介護保険事業会計", "後期高齢者医療会計"];
/** 会計の名前の分け方（見出しは 2 行に。表の行の名前は「事業会計」「医療会計」などの前でだけ折り返す〈語の途中で折れないように〉） */
const ACC_LINES = { "国民健康保険事業会計": ["国民健康保険", "事業会計"], "介護保険事業会計": ["介護保険", "事業会計"], "後期高齢者医療会計": ["後期高齢者", "医療会計"] };
const accCell = (a) => ACC_LINES[a] ? `<span class="keep">${ACC_LINES[a].map(esc).join("<wbr>")}</span>` : esc(a);
const RND = "小数第2位を四捨五入";
const RANK = "表示の値が同じなら同じ順位";

const uniq = (a) => [...new Set(a)];
const asc = (a) => uniq(a).sort((x, y) => x - y);
const FY = (y) => `${y}年度`;
const wa = (y) => `令和${y - 2018}`;
/** 「2020年度〜2024年度（令和2〜6年度）」 */
const fyRange = (a, b) => (a === b ? `${a}年度（${wa(a)}年度）` : `${a}年度〜${b}年度（${wa(a)}〜${b - 2018}年度）`);
/** 0 から遠い方へ丸める（−0 を出さない） */
const round = (v, d = 0) => {
  if (v == null || Number.isNaN(v)) return null;
  const p = 10 ** d;
  const r = (Math.sign(v) * Math.round(Math.abs(v) * p)) / p;
  return r === 0 ? 0 : r;
};
const share = (a, b, d = 1) => (a == null || !b ? "—" : pct(round((a / b) * 100, d), d));
const cell = (v, total, d = 1) => `${n(v)}<div class="cell-note">${share(v, total, d)}</div>`;
const signedN = (v) => (v == null ? "—" : v > 0 ? `+${n(v)}` : n(v));
const signedPct = (v, d = 1) => {
  if (v == null || !Number.isFinite(v)) return "—";
  const r = round(v, d);
  return r > 0 ? `+${r.toFixed(d)}%` : `${r.toFixed(d)}%`;
};
/** 「2024年度末（令和6年度末）現在」 */
const fyEnd = (y) => `${y}年度末（${wa(y)}年度末）現在`;
/** 折り返さない文字（表の見出しの列が折り返さず幅を取るので、区名・年度が 1 字ずつ折れないように） */
const nw = (t) => `<span class="nw">${esc(t)}</span>`;
const fix = (v, d) => (v == null ? "—" : Number(v).toFixed(d));

/** 出典のバルーン。年度ごとの版のある資料（決算カード・統計年鑑・区の予算のページ）は1行にまとめ、版のリンクを並べる */
function ZSourcesTip(S, values) {
  const ids = uniq(values.map((v) => v.s)).filter((id) => S[id]);
  const label = (id) => S[id].title.match(/令和\d+年度?/)?.[0] ?? "";
  const num = (id) => Number(label(id).match(/\d+/)?.[0] ?? 0);
  const groups = new Map();
  for (const id of ids) {
    const key = S[id].title.replace(/^令和\d+年度\s*/, "").replace(/（令和\d+年）/, "").replace(/（(?:CSV|Excel|PDF)）$/, "");
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(id);
  }
  const a = (id, text) => {
    const s = S[id];
    return `<a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(`${s.title}／取得 ${s.retrieved_on}`)}" target="_blank" rel="noopener">${esc(text)}</a>`;
  };
  const parts = (gids) => uniq(values.filter((v) => gids.includes(v.s) && v.tp).map((v) => v.tp));
  const rows = join([...groups.entries()], ([key, gids]) => {
    const s = S[gids[0]];
    const body = gids.length === 1
      ? a(gids[0], s.title.replace(/（(?:CSV|Excel|PDF|HTML)）$/, ""))
      : `${esc(key)}：<span class="src-years">${gids.sort((x, y) => num(x) - num(y)).map((id) => a(id, label(id))).join(" ")}</span>`;
    const tp = parts(gids);
    return `<span class="tip__row">${body}${tp.length ? `<span class="cell-note">${esc(tp.join("、"))}</span>` : ""}`
      + `<span class="cell-note">${esc(s.publisher)}・取得 ${esc(s.retrieved_on)}</span></span>`;
  });
  return Tip("出典", `<span class="tip__title">出典</span>${rows}`, { wide: true });
}

/** 23区を値の大きい順に並べ、順位（表示の桁で比べ、同じ値は同じ順位）と区部の行を付ける */
function rankWards(rows, rawKey, d) {
  const key = (r) => round(rawKey(r), d);
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}
const wardClass = (list) => (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "");

export function ZaiseiPage({ zaisei }) {
  const V = zaisei.values;
  const S = zaisei.sources;
  const P = zaisei.pop;
  const pick = (f) => V.filter(f);
  const idx = new Map(V.map((v) => [`${v.m}|${v.cat}|${v.code}|${v.fy}`, v]));
  /** 値の行（指標・区分・地域コード・年度） */
  const gv = (m, cat, fy, code = CHUO) => idx.get(`${m}|${cat}|${code}|${fy}`);
  const g = (m, cat, fy, code = CHUO) => gv(m, cat, fy, code)?.v;
  /** 計算の材料を書く時の表の名前（出典のバルーンと同じ名前。ファイルの種類の括弧は除く） */
  const sn = (v) => srcName(S, v).replace(/（(?:PDF|Excel)）$/, "");
  /** 百万円にそろえた値（千円は ÷1,000、円は ÷1,000,000。百万円未満を四捨五入）。表示のための換算 */
  const mil = (v) => (v == null ? null : v.unit === "百万円" ? v.v : v.unit === "千円" ? round(v.v / 1e3) : v.unit === "円" ? round(v.v / 1e6) : null);
  /** 年度 y の1人当たりの分母（翌年1月1日現在の住民基本台帳の人口） */
  const popOf = (code, y) => P.find((p) => p.code === code && p.as_of === `${y + 1}-01-01`);
  const popName = P.length ? srcName(S, P[0]) : "";
  const wardName = (r, kubu = "区部") => wardShort(r.code === KUBU ? kubu : r.area);
  /** 年度 fy の 23区（と区部）の { code, area } */
  const wardsOf = (m, cat, fy) => uniq(pick((v) => v.m === m && v.cat === cat && v.fy === fy && (v.level === "区" || v.level === "区部")).map((v) => v.code))
    .map((code) => ({ code, area: gv(m, cat, fy, code).area }));

  // ======================================================== 1. 予算
  const ACM = "当初予算額（会計別）";
  const accV = pick((v) => v.m === ACM);
  const accYears = asc(accV.map((v) => v.fy));
  const kisaiV = pick((v) => v.m === "起債依存度（当初予算）");
  const accLast = accYears[accYears.length - 1];
  const genGrowth = (y) => {
    const a = g(ACM, "一般会計", y), b = g(ACM, "一般会計", y - 1);
    return a == null || !b ? null : ((a - b) / b) * 100;
  };
  const accTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" }, ...ACC.map((a) => ({ label: a, ...(ACC_LINES[a] ? { lines: ACC_LINES[a] } : {}) })), { label: "合計" },
      CalcHead("一般会計の前年度比", `前年度比＝（その年度の一般会計の当初予算額 − 前年度の一般会計の当初予算額）÷ 前年度の一般会計の当初予算額 × 100`
        + `（いずれも区のページ「中央区各会計予算」の各年度の表。${RND}）`),
      head("起債依存度", `中央区予算（案）の概要に掲載されている各年度の当初予算の値です。${accLast}年度は予算案の段階の値です。`)],
    rows: [...accYears].reverse().map((y) => [nw(FY(y)), ...ACC.map((a) => n(g(ACM, a, y))), n(g(ACM, "総数", y)),
      signedPct(genGrowth(y)), g("起債依存度（当初予算）", "総数", y) == null ? "—" : pct(g("起債依存度（当初予算）", "総数", y), 1)]),
  });

  /** 款別の当初予算（2 年度。新しい年度の額の大きい順） */
  const kanTable = (acct, kind) => {
    const m = `${acct} ${kind}当初予算額（款別）`;
    const vs = pick((v) => v.m === m);
    const ys = asc(vs.map((v) => v.fy));
    const y1 = ys[ys.length - 1], y0 = ys[ys.length - 2];
    const tot = (y) => g(m, "総数", y);
    const cats = uniq(vs.filter((v) => v.cat !== "総数").map((v) => v.cat))
      .sort((a, b) => (g(m, b, y1) ?? 0) - (g(m, a, y1) ?? 0) || a.localeCompare(b, "ja"));
    const name = sn(gv(m, "総数", y1));
    const rate = (c) => {
      const a = g(m, c, y1), b = g(m, c, y0);
      return a == null || !b ? null : ((a - b) / b) * 100;
    };
    return {
      vals: vs,
      y1, y0,
      table: DataTable({
        mode: "scroll", cls: "t-num",
        columns: [{ label: `${kind}の款`, cls: "w-name" },
          CalcHead(FY(y1), `下段の割合＝その款の当初予算額 ÷ ${kind}の合計 × 100（いずれも${name}、${y1}年度の当初予算。${RND}。区の資料の構成比は端数を調整しているため、0.1ポイント異なる場合があります）`),
          CalcHead(FY(y0), `下段の割合＝その款の当初予算額 ÷ ${kind}の合計 × 100（いずれも${name}に掲載されている前年度（${y0}年度）の当初予算額。${RND}。区の資料の構成比は端数を調整しているため、0.1ポイント異なる場合があります）`),
          CalcHead("増減額", `増減額＝${y1}年度の当初予算額 − ${y0}年度の当初予算額（いずれも${name}）`),
          CalcHead("増減率", `増減率＝増減額 ÷ ${y0}年度の当初予算額 × 100（いずれも${name}。${RND}。${y0}年度が0の款は「—」）`)],
        rows: [
          ...cats.map((c) => [esc(c), cell(g(m, c, y1), tot(y1)), cell(g(m, c, y0), tot(y0)),
            signedN(g(m, c, y1) == null || g(m, c, y0) == null ? null : g(m, c, y1) - g(m, c, y0)), signedPct(rate(c))]),
          ["合計", n(tot(y1)), n(tot(y0)), signedN(tot(y1) - tot(y0)), signedPct(rate("総数"))],
        ],
        rowClass: (i) => (i === cats.length ? "is-total" : ""),
      }),
    };
  };
  const genIn = kanTable("一般会計", "歳入"), genOut = kanTable("一般会計", "歳出");
  const kanCap = (t, kind) => `${t.y1}年度・${t.y0}年度（${wa(t.y1)}年度・${wa(t.y0)}年度）の当初予算。単位は千円。上段は金額、下段は${kind}の合計に占める割合`;
  const special = join(ACC.slice(1), (acct) => {
    const i = kanTable(acct, "歳入"), o = kanTable(acct, "歳出");
    return Disclosure(`${esc(acct)}の款別の当初予算を開く`,
      i.table + o.table, { cls: "kihon-more" });
  });
  const specialVals = ACC.slice(1).flatMap((acct) => pick((v) => v.m.startsWith(`${acct} `) && v.stat === "当初予算"));

  // 主な新規・充実等事業
  const JG = "主な新規・充実等事業の予算額";
  const jgV = pick((v) => v.stat === "予算（案）の主な新規・充実等事業");
  const jgY = jgV[0]?.fy;
  const KUBUN = [["新規", "新規"], ["充実", "充実"], ["継続", "継続"], ["総数", "合計"]];
  const jgCount = (k) => g("主な新規・充実等事業の事業数（区分別）", k, jgY);
  const jgSum = (k) => g("主な新規・充実等事業の予算額（区分別）", k, jgY);
  const jgName = sn(jgV.find((v) => v.m === JG));
  const jgSumTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区分" }, { label: "事業数" },
      CalcHead("予算額", `下段の割合＝その区分の予算額 ÷ 合計の予算額 × 100（いずれも${jgName}。${RND}）`)],
    rows: KUBUN.map(([k, label]) => [label, n(jgCount(k)), k === "総数" ? n(jgSum(k)) : cell(jgSum(k), jgSum("総数"))]),
    rowClass: (i) => (i === KUBUN.length - 1 ? "is-total" : ""),
  });
  const parts = (v) => String(v.note ?? "").split("｜");
  const pillarNo = (v) => Number(parts(v)[1]?.match(/^\((\d+)\)/)?.[1] ?? 99);
  const pageNo = (v) => Number(parts(v)[2]?.match(/(\d+)/)?.[1] ?? 0);
  const jgList = jgV.filter((v) => v.m === JG).sort((a, b) => pillarNo(a) - pillarNo(b) || pageNo(a) - pageNo(b) || a.cat.localeCompare(b.cat, "ja"));
  const missing = (jgCount("総数") ?? jgList.length) - jgList.length;
  const jgListTable = DataTable({
    mode: "stack",
    columns: [{ label: "事業" }, { label: "区分" }, { label: "基本計画の柱" },
      { ...head("予算額（千円）", missing > 0
        ? `出典に掲載されている${n(jgCount("総数"))}事業のうち、予算額が「－」と記載されている${missing}事業は、この一覧に含めていません。`
        : "出典に掲載されている予算額です。"), cls: "r" }],
    rows: jgList.map((v) => [esc(v.cat), esc(parts(v)[0] ?? ""), esc((parts(v)[1] ?? "").replace(/^\(\d+\)\s*/, "")), n(v.v)]),
  });

  const s1 = Section({
    id: "yosan", title: "予算",
    body: Head("会計別の当初予算額", `${fyRange(accYears[0], accLast)}の当初予算。単位は千円`, ZSourcesTip(S, accV.concat(kisaiV))) + accTable +
      Head("一般会計の歳入（款別）", esc(kanCap(genIn, "歳入")), ZSourcesTip(S, genIn.vals)) + genIn.table +
      Head("一般会計の歳出（款別）", esc(kanCap(genOut, "歳出")), ZSourcesTip(S, genOut.vals)) + genOut.table +
      Head("特別会計の歳入・歳出（款別）", esc(kanCap(genIn, "歳入または歳出")), ZSourcesTip(S, specialVals)) + special +
      Head("主な新規・充実等事業", `${jgY}年度（${wa(jgY)}年度）予算（案）。単位は千円`, ZSourcesTip(S, jgV)) + jgSumTable +
      Disclosure(`${n(jgList.length)}事業の一覧を開く`, jgListTable, { cls: "kihon-more" }),
  });

  // ======================================================== 2. 決算（各会計）
  const kV = pick((v) => v.stat === "各会計決算");
  const KY = kV[0]?.fy;
  const kName = sn(kV[0]);
  const kk = (m, a) => g(m, a, KY);
  const accK = [...ACC, "総数"];
  const kAccTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "会計", cls: "w-name" },
      head("歳入の予算現額", "当初予算に補正予算・繰越等を加えた最終の予算額です。"), head("収入済額", "歳入の決算額です。"),
      CalcHead("収入率", `収入率＝収入済額 ÷ 歳入の予算現額 × 100（いずれも${kName}。${RND}）`),
      { label: "歳出の予算現額" }, head("支出済額", "歳出の決算額です。"),
      CalcHead("執行率", `執行率＝支出済額 ÷ 歳出の予算現額 × 100（いずれも${kName}。${RND}）`)],
    rows: accK.map((a) => [a === "総数" ? "合計" : accCell(a),
      n(kk("歳入予算現額（会計別）", a)), n(kk("歳入決算額（会計別）", a)), share(kk("歳入決算額（会計別）", a), kk("歳入予算現額（会計別）", a)),
      n(kk("歳出予算現額（会計別）", a)), n(kk("歳出決算額（会計別）", a)), share(kk("歳出決算額（会計別）", a), kk("歳出予算現額（会計別）", a))]),
    rowClass: (i) => (i === accK.length - 1 ? "is-total" : ""),
  });
  const kanKessan = (kind) => {
    const m = `一般会計 ${kind}決算額（款別）`;
    const total = kk(`${kind}決算額（会計別）`, "一般会計");
    const cats = uniq(pick((v) => v.m === m).map((v) => v.cat)).sort((a, b) => kk(m, b) - kk(m, a) || a.localeCompare(b, "ja"));
    return DataTable({
      mode: "plain", cls: "t-num",
      columns: [{ label: `${kind}の款`, cls: "w-name" }, { label: kind === "歳入" ? "収入済額" : "支出済額" },
        CalcHead("割合", `割合＝その款の${kind === "歳入" ? "収入済額" : "支出済額"} ÷ 一般会計の${kind === "歳入" ? "収入済額" : "支出済額"}の合計 × 100（いずれも${kName}。${RND}）`)],
      rows: [...cats.map((c) => [esc(c), n(kk(m, c)), share(kk(m, c), total)]), ["合計", n(total), ""]],
      rowClass: (i) => (i === cats.length ? "is-total" : ""),
    });
  };
  const s2 = Section({
    id: "kessan", title: "決算",
    body: Head("会計別の決算", `${fyRange(KY, KY)}の決算。単位は円`, ZSourcesTip(S, kV.filter((v) => /会計別/.test(v.m)))) + kAccTable +
      Head("一般会計の歳入（款別）の決算", `${fyRange(KY, KY)}の決算。単位は円`, ZSourcesTip(S, kV.filter((v) => /歳入決算額（款別）/.test(v.m)))) + kanKessan("歳入") +
      Head("一般会計の歳出（款別）の決算", `${fyRange(KY, KY)}の決算。単位は円`, ZSourcesTip(S, kV.filter((v) => /歳出決算額（款別）/.test(v.m)))) + kanKessan("歳出"),
  });

  // ======================================================== 3. 普通会計の決算
  // 歳入総額・歳出総額：統計年鑑 21-5 の総数（百万円）。統計年鑑に無い年度は 決算収支 の 歳入総額・歳出総額（百万円の版）
  const totRec = (kind, y, code = CHUO) => gv(kind === "歳入" ? "歳入決算額" : "目的別歳出決算額", "総数", y, code)
    ?? [gv("決算収支", `${kind}総額`, y, code)].find((v) => v?.unit === "百万円");
  const totYears = asc(pick((v) => (v.m === "歳入決算額" || (v.m === "決算収支" && v.unit === "百万円")) && v.code === CHUO).map((v) => v.fy));
  const tyLast = totYears[totYears.length - 1];
  const nenkanLast = Math.max(...pick((v) => v.m === "歳入決算額").map((v) => v.fy));
  const perCap = (y, code) => {
    const t = totRec("歳出", y, code), p = popOf(code, y);
    return t == null || !p ? null : round((t.v * 1e6) / p.v);
  };
  const totChart = LineChart({
    label: `中央区の普通会計の歳入総額と歳出総額の推移（${fyRange(totYears[0], tyLast)}）`,
    fmt: (v) => n(v), xunit: "年度",
    series: [
      { name: "歳入総額（百万円）", color: SERIES[0], pts: totYears.map((y) => ({ x: y, y: totRec("歳入", y)?.v })).filter((p) => p.y != null) },
      { name: "歳出総額（百万円）", color: SERIES[1], pts: totYears.map((y) => ({ x: y, y: totRec("歳出", y)?.v })).filter((p) => p.y != null) },
    ],
  });
  const perCapTip = (who) => `区民1人当たりの歳出額＝歳出総額（百万円）× 1,000,000 ÷ ${who}の人口（翌年1月1日現在、外国人を含む）。`
    + `歳出総額は東京都統計年鑑 21-5（${tyLast}年度は${sn(totRec("歳出", tyLast, who === "区部" ? KUBU : CHUO))}）、人口は${popName}。円未満を四捨五入`;
  const totTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年度", `${nenkanLast + 1}年度の値は、東京都統計年鑑に未掲載のため、中央区は財政白書、区部は東京都「特別区普通会計決算の概要」の決算規模の値です。区部は23区の合計です。`),
      { label: "中央区 歳入総額" }, { label: "中央区 歳出総額" }, CalcHead("中央区 1人当たり歳出額（円）", perCapTip("中央区")),
      { label: "区部 歳入総額" }, { label: "区部 歳出総額" }, CalcHead("区部 1人当たり歳出額（円）", perCapTip("区部"))],
    rows: [...totYears].reverse().map((y) => [nw(FY(y)), n(totRec("歳入", y)?.v), n(totRec("歳出", y)?.v), n(perCap(y, CHUO)),
      n(totRec("歳入", y, KUBU)?.v), n(totRec("歳出", y, KUBU)?.v), n(perCap(y, KUBU))]),
  });
  const totVals = totYears.flatMap((y) => [totRec("歳入", y), totRec("歳出", y), totRec("歳入", y, KUBU), totRec("歳出", y, KUBU)]).filter(Boolean)
    .concat(P.filter((p) => (p.code === CHUO || p.code === KUBU) && totYears.some((y) => p.as_of === `${y + 1}-01-01`)));

  // 決算収支（中央区）：決算カード（千円）と財政白書（百万円）→ 百万円にそろえる
  const KS = "決算収支";
  const ksV = pick((v) => v.m === KS && v.code === CHUO);
  const ksYears = asc(ksV.map((v) => v.fy));
  const KSROWS = [["歳入総額", "歳入総額"], ["歳出総額", "歳出総額"], ["歳入歳出差引", "歳入歳出差引"], ["翌年度に繰越すべき財源", "翌年度に繰り越すべき財源"],
    ["実質収支", "実質収支"], ["単年度収支", "単年度収支"], ["積立金", "財政調整基金への積立金"], ["繰上償還金", "繰上償還金"],
    ["積立金取崩し額", "財政調整基金の取崩し額"], ["実質単年度収支", "実質単年度収支"]];
  const KSTIP = {
    "実質収支": "歳入歳出差引から翌年度に繰り越すべき財源を差し引いた額です。",
    "単年度収支": "その年度の実質収支から前年度の実質収支を差し引いた額です。",
    "積立金": "実質単年度収支の算定に用いる、財政調整基金への積立額です（性質別歳出の「積立金」とは範囲が異なります）。",
    "積立金取崩し額": "実質単年度収支の算定に用いる、財政調整基金の取崩し額です。",
    "実質単年度収支": "単年度収支に、財政調整基金への積立金と繰上償還金を加え、財政調整基金の取崩し額を差し引いた額です。",
  };
  const convHead = (y, rec) => (rec?.unit === "千円"
    ? CalcHead(FY(y), `百万円の値＝${sn(rec)}の千円の値 ÷ 1,000（百万円未満を四捨五入）`)
    : head(FY(y), `${rec ? sn(rec) : ""}の値（百万円）です。`));
  const ksTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "区分", cls: "w-name" }, ...ksYears.map((y) => convHead(y, gv(KS, "歳入総額", y)))],
    rows: KSROWS.map(([c, label]) => [KSTIP[c] ? head(label, KSTIP[c]).labelHtml : esc(label), ...ksYears.map((y) => n(mil(gv(KS, c, y))))]),
  });

  /** 款別・目的別の内訳（中央区、統計年鑑の年度）。上段は百万円、下段は総数に占める割合 */
  const breakdown = (m, what, tips = {}) => {
    const vs = pick((v) => v.m === m && v.code === CHUO);
    const ys = asc(vs.map((v) => v.fy));
    const last = ys[ys.length - 1];
    const cats = uniq(vs.filter((v) => v.cat !== "総数").map((v) => v.cat))
      .sort((a, b) => (g(m, b, last) ?? 0) - (g(m, a, last) ?? 0) || a.localeCompare(b, "ja"));
    return {
      vals: vs, ys,
      table: DataTable({
        mode: "scroll", cls: "t-num",
        columns: [{ label: "区分", cls: "w-name" }, ...ys.map((y) => CalcHead(FY(y),
          `下段の割合＝その区分の${what} ÷ ${what}の総数 × 100（いずれも${sn(gv(m, "総数", y))}、${y}年度。${RND}）`))],
        rows: [
          ...cats.map((c) => [tips[c] ? head(c, tips[c]).labelHtml : esc(c), ...ys.map((y) => cell(g(m, c, y), g(m, "総数", y)))]),
          ["総数", ...ys.map((y) => n(g(m, "総数", y)))],
        ],
        rowClass: (i) => (i === cats.length ? "is-total" : ""),
      }),
    };
  };
  const inB = breakdown("歳入決算額", "歳入決算額", {
    "地方特例交付金等": "出典の見出しは2023年度まで「地方特例交付金」、2024年度は「地方特例交付金等」です。2024年度の値は定額減税減収補塡特例交付金を含み、2023年度以前と範囲が異なります。",
    "配当割交付金等": "株式等譲渡所得割交付金を含みます。",
  });
  const outB = breakdown("目的別歳出決算額", "歳出決算額");

  // 性質別歳出（中央区）：決算カード（千円）と財政白書（百万円）→ 百万円にそろえる
  const SE = "性質別歳出決算額";
  const seV = pick((v) => v.m === SE && v.code === CHUO);
  const seYears = asc(seV.map((v) => v.fy));
  const SEROWS = [["人件費", "人件費"], ["うち職員給", "　うち職員給"], ["扶助費", "扶助費"], ["公債費", "公債費"], ["義務的経費計", "義務的経費の計"],
    ["物件費", "物件費"], ["維持補修費", "維持補修費"], ["補助費等", "補助費等"], ["うち一部事務組合負担金", "　うち一部事務組合負担金"], ["繰出金", "繰出金"],
    ["積立金", "積立金"], ["投資・出資金・貸付金", "投資・出資金・貸付金"], ["前年度繰上充用金", "前年度繰上充用金"],
    ["投資的経費", "投資的経費"], ["普通建設事業費", "　普通建設事業費"], ["うち補助", "　　うち補助事業"], ["うち単独", "　　うち単独事業"],
    ["災害復旧事業費", "　災害復旧事業費"], ["失業対策事業費", "　失業対策事業費"], ["その他の経費計", "その他の経費の計"]];
  const SETIP = {
    "義務的経費計": "人件費・扶助費・公債費の計です。",
    "その他の経費計": "義務的経費・投資的経費以外の経費（物件費・維持補修費・補助費等・積立金・繰出金・貸付金等）の計です。財政白書による値で、決算カードにはこの区分がありません。",
  };
  const seTot = (y) => gv(SE, "総数", y);
  const seHead = (y) => {
    const t = seTot(y);
    return t?.unit === "千円"
      ? CalcHead(FY(y), `上段の百万円の値＝${sn(t)}の千円の値 ÷ 1,000（百万円未満を四捨五入）。下段の割合＝その区分の歳出決算額 ÷ 歳出合計 × 100（千円の値で計算。${RND}）`)
      : CalcHead(FY(y), `下段の割合＝その区分の歳出決算額 ÷ 歳出合計 × 100（いずれも${t ? sn(t) : ""}の百万円の値。${RND}）`);
  };
  const seCell = (c, y) => {
    const v = gv(SE, c, y);
    return v == null ? "—" : `${n(mil(v))}<div class="cell-note">${share(v.v, seTot(y)?.v)}</div>`;
  };
  const seRows = SEROWS.filter(([c]) => seYears.some((y) => gv(SE, c, y)));
  const seTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "区分", cls: "w-name" }, ...seYears.map(seHead)],
    rows: [...seRows.map(([c, label]) => [SETIP[c] ? head(label.trim(), SETIP[c]).labelHtml : esc(label), ...seYears.map((y) => seCell(c, y))]),
      ["歳出合計", ...seYears.map((y) => n(mil(seTot(y))))]],
    rowClass: (i) => (i === seRows.length ? "is-total" : ""),
  });
  const seChart = LineChart({
    label: `中央区の普通会計の義務的経費と投資的経費の推移（${fyRange(seYears[0], seYears[seYears.length - 1])}、百万円）`,
    fmt: (v) => n(v), xunit: "年度",
    series: [
      { name: "義務的経費（百万円）", color: SERIES[0], pts: seYears.map((y) => ({ x: y, y: mil(gv(SE, "義務的経費計", y)) })).filter((p) => p.y != null) },
      { name: "投資的経費（百万円）", color: SERIES[1], pts: seYears.map((y) => ({ x: y, y: mil(gv(SE, "投資的経費", y)) })).filter((p) => p.y != null) },
    ],
  });

  // 財源別（最新の年度だけ）
  const fsV = pick((v) => v.m === "歳入決算額（財源別）" && v.code === CHUO);
  const fsY = fsV[0]?.fy;
  const fsTot = totRec("歳入", fsY);
  const fsTable = fsV.length ? DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区分" }, { label: "金額（百万円）" },
      CalcHead("割合", `割合＝その財源の額 ÷ 歳入総額 × 100（いずれも${sn(fsV[0])}、${fsY}年度。${RND}）`)],
    rows: [
      [head("一般財源", "使い道が特定されていない財源です（特別区税・特別区財政調整交付金等）。").labelHtml, n(g("歳入決算額（財源別）", "一般財源", fsY)), share(g("歳入決算額（財源別）", "一般財源", fsY), fsTot?.v)],
      [head("特定財源", "使い道が特定されている財源です（国庫支出金・都支出金・特別区債等）。").labelHtml, n(g("歳入決算額（財源別）", "特定財源", fsY)), share(g("歳入決算額（財源別）", "特定財源", fsY), fsTot?.v)],
      ["歳入総額", n(fsTot?.v), ""],
    ],
    rowClass: (i) => (i === 2 ? "is-total" : ""),
  }) : "";

  const s3 = Section({
    id: "futsu", title: "普通会計の決算",
    body: Head("歳入総額と歳出総額の推移", `${fyRange(totYears[0], tyLast)}の決算。単位は百万円（1人当たりは円）`,
      Tip("説明", "普通会計は、地方公共団体ごとに会計の範囲が異なることから、全国で統一的に比較できるよう総務省の基準で整理した統計上の会計です。区の一般会計の決算額とは一致しません。", { wide: true })
      + ZSourcesTip(S, totVals)) + totChart + totTable +
      Head("決算収支の推移（中央区）", `${fyRange(ksYears[0], ksYears[ksYears.length - 1])}の決算。単位は百万円`, ZSourcesTip(S, ksV)) + ksTable +
      Head("歳入の内訳（中央区）", `${fyRange(inB.ys[0], inB.ys[inB.ys.length - 1])}の決算。単位は百万円。上段は金額、下段は総数に占める割合`, ZSourcesTip(S, inB.vals)) + inB.table +
      (fsTable ? Head("財源別の歳入（中央区）", `${fyRange(fsY, fsY)}の決算。単位は百万円`, ZSourcesTip(S, fsV.concat(fsTot ? [fsTot] : []))) + fsTable : "") +
      Head("目的別の歳出（中央区）", `${fyRange(outB.ys[0], outB.ys[outB.ys.length - 1])}の決算。単位は百万円。上段は金額、下段は総数に占める割合`, ZSourcesTip(S, outB.vals)) + outB.table +
      Head("性質別の歳出（中央区）", `${fyRange(seYears[0], seYears[seYears.length - 1])}の決算。単位は百万円。上段は金額、下段は歳出合計に占める割合`, ZSourcesTip(S, seV)) + seChart + seTable,
  });

  // ======================================================== 4. 財政指標
  const IND = [
    ["財政力指数", "財政力指数", 2, "基準財政収入額を基準財政需要額で除して得た数値の過去3か年度の平均値です。"],
    ["経常収支比率", "経常収支比率", 1, "人件費・扶助費・公債費等の経常的な経費に充当された一般財源の額が、経常的に収入される一般財源等の額に占める割合です。"],
    ["実質収支比率", "実質収支比率", 1, "実質収支額の標準財政規模に対する割合です。"],
    ["実質公債費比率", "実質公債費比率", 1, "一般会計等が負担する元利償還金及び準元利償還金の、標準財政規模を基本とした額に対する比率の過去3か年度の平均値です。"],
    ["公債費負担比率", "公債費負担比率", 1, "公債費に充当された一般財源の額の、一般財源総額に対する割合です。"],
  ];
  const indV = pick((v) => IND.some(([m]) => m === v.m) || v.m === "起債依存度");
  const indYears = asc(indV.filter((v) => v.code === CHUO).map((v) => v.fy));
  const indLast = indYears[indYears.length - 1];
  const kubuIdx = (m) => pick((v) => v.m === m && v.code === KUBU);
  const kubuNote = "下段は区部の値です（2021〜2023年度は財政白書に掲載の特別区平均、2024年度以降は東京都「特別区普通会計決算の概要」の特別区の加重平均）。";
  const indFmt = (m, d) => (v) => (v == null ? "—" : m === "財政力指数" ? fix(v, d) : pct(v, d));
  const indCell = (m, d, y) => {
    const c = indFmt(m, d)(g(m, "総数", y));
    const k = g(m, "総数", y, KUBU);
    return kubuIdx(m).length ? `${c}<div class="cell-note">${k == null ? "—" : `区部 ${indFmt(m, d)(k)}`}</div>` : c;
  };
  const kisaiK = g("起債依存度", "総数", indLast);
  const indTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" },
      ...IND.map(([m, label, , tip]) => head(label, kubuIdx(m).length ? `${tip}${kubuNote}` : tip)),
      ...(kisaiK != null ? [head("起債依存度", `特別区債の発行額を歳入総額で除した割合です（財政白書の定義）。${indLast}年度の値のみ掲載しています。`)] : [])],
    rows: [...indYears].reverse().map((y) => [nw(FY(y)), ...IND.map(([m, , d]) => indCell(m, d, y)),
      ...(kisaiK != null ? [y === indLast ? pct(kisaiK, 1) : "—"] : [])]),
  });
  const series1 = (m, name, color, code = CHUO) => ({ name, color, pts: indYears.map((y) => ({ x: y, y: g(m, "総数", y, code) })).filter((p) => p.y != null) });
  const fiChart = LineChart({
    label: `中央区の財政力指数の推移（${fyRange(indYears[0], indLast)}）`, fmt: (v) => fix(v, 2), xunit: "年度",
    series: [series1("財政力指数", "財政力指数（中央区）", SERIES[0])],
  });
  const kjChart = LineChart({
    label: `経常収支比率の推移（中央区・区部、${fyRange(indYears[0], indLast)}）`, fmt: (v) => pct(v, 1), xunit: "年度",
    series: [series1("経常収支比率", "中央区", SERIES[0]), series1("経常収支比率", "区部", SERIES[1], KUBU)],
  });
  const kcChart = LineChart({
    label: `中央区の実質公債費比率と公債費負担比率の推移（${fyRange(indYears[0], indLast)}）`, fmt: (v) => pct(v, 1), zero: true, xunit: "年度",
    series: [series1("実質公債費比率", "実質公債費比率（中央区）", SERIES[0]), series1("公債費負担比率", "公債費負担比率（中央区）", SERIES[1])],
  });

  // 算定の基礎となる額（中央区。千円）
  const BASE = [["標準財政規模", "地方公共団体の標準的な状態で通常収入されるであろう経常的一般財源の規模を示す額です。"],
    ["基準財政需要額", ""], ["基準財政収入額", ""], ["標準税収入額等", ""]];
  const baseV = pick((v) => BASE.some(([m]) => m === v.m) && v.code === CHUO);
  const baseYears = asc(baseV.map((v) => v.fy));
  const baseTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" }, ...BASE.map(([m, tip]) => (tip ? head(m, tip) : { label: m }))],
    rows: [...baseYears].reverse().map((y) => [nw(FY(y)), ...BASE.map(([m]) => n(g(m, "総数", y)))]),
  });

  // 健全化判断比率（最新の年度）
  const HZ = [["実質赤字比率", "実質赤字比率（算定上の負の値）"], ["連結実質赤字比率", "連結実質赤字比率（算定上の負の値）"],
    ["実質公債費比率", "実質公債費比率"], ["将来負担比率", "将来負担比率（算定上の負の値）"]];
  const hzV = HZ.map(([, m]) => gv(m, "総数", indLast)).filter(Boolean);
  const hzTable = hzV.length ? DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "指標" }, { label: "比率" },
      head("算定上の値", "実質赤字額・連結実質赤字額・将来負担額がないため、公表上の比率は「－」です。財政白書が括弧書きで示している算定上の値を掲載しています。")],
    rows: HZ.map(([label, m]) => {
      const v = g(m, "総数", indLast);
      const neg = m.endsWith("（算定上の負の値）");
      return [esc(label), neg ? (v == null ? "—" : "－") : pct(v, 1), neg && v != null ? `${v}%` : "—"];
    }),
  }) : "";

  // 23区の財政指標（決算カードの最新の年度）
  const wY = Math.max(...pick((v) => v.m === "財政力指数" && v.level === "区" && v.code !== CHUO).map((v) => v.fy));
  const wRows = wardsOf("財政力指数", "総数", wY).concat(kubuIdx("経常収支比率").some((v) => v.fy === wY) ? [{ code: KUBU, area: "区部" }] : []);
  const wRank = rankWards(wRows, (r) => g("財政力指数", "総数", wY, r.code), 2);
  const cardName = sn(gv("財政力指数", "総数", wY, CHUO));
  const wChart = BarChartH({
    label: `23区の財政力指数（${fyRange(wY, wY)}）`, fmt: (v) => fix(v, 2),
    rows: wRank.list.filter((r) => r.code !== KUBU).map((r) => ({ name: wardShort(r.area), v: g("財政力指数", "総数", wY, r.code), mark: r.code === CHUO })),
  });
  const wTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の財政力指数（${cardName}の値）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      ...IND.map(([m, label, , tip]) => head(label, m === "経常収支比率" || m === "実質収支比率"
        ? `${tip}区部の行は東京都「特別区普通会計決算の概要」の特別区の加重平均です。` : tip))],
    rows: wRank.list.map((r) => [wRank.rank(r), nw(wardName(r, "区部")), ...IND.map(([m, , d]) => indFmt(m, d)(g(m, "総数", wY, r.code)))]),
    rowClass: wRank.rowClass,
  });
  // 23区の推移（開閉の中）
  const histYears = asc(pick((v) => v.m === "財政力指数" && v.code !== CHUO).map((v) => v.fy));
  const histWards = wardsOf("財政力指数", "総数", wY).sort((a, b) => a.code.localeCompare(b.code));
  // 出典：最新の年度の表と、開閉の中の推移（各年度の決算カード）の両方の値
  const wVals = pick((v) => IND.some(([m]) => m === v.m) && (v.fy === wY
    || (histYears.includes(v.fy) && IND.slice(0, 4).some(([m]) => m === v.m) && histWards.some((w) => w.code === v.code))));
  const hist = join(IND.slice(0, 4), ([m, label, d]) => Disclosure(`23区の${esc(label)}の推移（${esc(fyRange(histYears[0], histYears[histYears.length - 1]))}）を開く`,
    DataTable({
      mode: "scroll", cls: "t-num",
      columns: [{ label: "区", cls: "l" }, ...histYears.map((y) => ({ label: FY(y) }))],
      rows: histWards.map((r) => [nw(wardShort(r.area)), ...histYears.map((y) => indFmt(m, d)(g(m, "総数", y, r.code)))]),
      rowClass: wardClass(histWards),
    }), { cls: "kihon-more" }));

  const s4 = Section({
    id: "shihyo", title: "財政指標",
    body: Head("財政指標の推移（中央区）", `${fyRange(indYears[0], indLast)}の決算`,
      Tip("説明", "財政力指数・実質公債費比率は、区部の値を確認できていないため、中央区の値のみを掲載しています。公債費負担比率の特別区平均は、中央区財政白書のグラフ－14に記載がありますが、この表には掲載していません。", { wide: true })
      + ZSourcesTip(S, indV.filter((v) => v.code === CHUO || v.code === KUBU))) +
      indTable + `<h4>財政力指数（中央区）</h4>${fiChart}<h4>経常収支比率（中央区・区部）</h4>${kjChart}`
      + `<h4>実質公債費比率と公債費負担比率（中央区）</h4>${kcChart}` +
      Head("財政指標の算定の基礎となる額（中央区）", `${fyRange(baseYears[0], baseYears[baseYears.length - 1])}の決算。単位は千円`, ZSourcesTip(S, baseV)) + baseTable +
      (hzTable ? Head("健全化判断比率（中央区）", `${fyRange(indLast, indLast)}の決算`, ZSourcesTip(S, hzV)) + hzTable : "") +
      Head("23区の財政指標", `${fyRange(wY, wY)}の決算。棒は財政力指数`, ZSourcesTip(S, wVals)) + wChart + wTable + hist,
  });

  // ======================================================== 5. 23区の歳入と歳出
  const cY = Math.max(...pick((v) => v.m === "目的別歳出決算額" && v.level === "区" && v.code !== CHUO).map((v) => v.fy));
  const cRows = wardsOf("目的別歳出決算額", "総数", cY);
  const outTot = (r) => g("目的別歳出決算額", "総数", cY, r.code);
  const inTot = (r) => g("歳入決算額", "総数", cY, r.code);
  const tax = (r) => g("歳入決算額", "特別区税", cY, r.code);
  const kofu = (r) => g("歳入決算額", "特別区財政調整交付金", cY, r.code);
  const pop = (r) => popOf(r.code, cY)?.v;
  const perOut = (r) => (outTot(r) == null || !pop(r) ? null : (outTot(r) * 1e6) / pop(r));
  const perTax = (r) => (tax(r) == null || !pop(r) ? null : (tax(r) * 1e6) / pop(r));
  const cRank = rankWards(cRows, perOut, 0);
  const nkName = sn(gv("目的別歳出決算額", "総数", cY));
  const niName = sn(gv("歳入決算額", "総数", cY));
  const popTime = popOf(CHUO, cY)?.time ?? `${cY + 1}年1月1日現在`;
  const cChart = BarChartH({
    label: `23区の区民1人当たりの歳出額（${fyRange(cY, cY)}）`, fmt: (v) => `${n(round(v))}円`,
    rows: cRank.list.map((r) => ({ name: wardName(r), v: perOut(r), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const cTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の区民1人当たりの歳出額を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "歳出総額（百万円）" },
      CalcHead("1人当たり歳出額（円）", `区民1人当たりの歳出額＝歳出総額（百万円）× 1,000,000 ÷ 人口（歳出総額は${nkName}、${cY}年度。人口は${popName}、${popTime}、外国人を含む。円未満を四捨五入）`),
      { label: "歳入総額（百万円）" }, { label: "特別区税（百万円）" },
      CalcHead("1人当たり特別区税（円）", `区民1人当たりの特別区税＝特別区税（百万円）× 1,000,000 ÷ 人口（特別区税は${niName}、${cY}年度。人口は${popName}、${popTime}。円未満を四捨五入）`),
      CalcHead("特別区財政調整交付金の割合", `割合＝特別区財政調整交付金 ÷ 歳入総額 × 100（いずれも${niName}、${cY}年度。${RND}）`)],
    rows: cRank.list.map((r) => [cRank.rank(r), nw(wardName(r)), n(outTot(r)), n(round(perOut(r))), n(inTot(r)), n(tax(r)), n(round(perTax(r))), share(kofu(r), inTot(r))]),
    rowClass: cRank.rowClass,
  });
  const cVals = pick((v) => v.fy === cY && ((v.m === "目的別歳出決算額" && v.cat === "総数") || (v.m === "歳入決算額" && ["総数", "特別区税", "特別区財政調整交付金"].includes(v.cat))))
    .concat(P.filter((p) => p.as_of === `${cY + 1}-01-01`));
  const s5 = Section({
    id: "hikaku", title: "23区の歳入と歳出",
    body: Head("23区の普通会計の歳入と歳出", `${fyRange(cY, cY)}の決算。棒は区民1人当たりの歳出額`, ZSourcesTip(S, cVals)) + cChart + cTable,
  });

  // ======================================================== 6. 基金と区債
  const KB = "基金残高";
  const kbV = pick((v) => v.m === KB);
  const kbYears = asc(kbV.map((v) => v.fy));
  const MAIN4 = ["財政調整基金", "減債基金", "施設整備基金", "教育施設整備基金"];
  const OTHERS = ["まちづくり支援基金", "首都高速道路地下化等都市基盤整備基金", "交通環境改善基金", "密集街区環境改善まちづくり基金",
    "森とみどりの基金", "文化振興基金", "平和基金", "ふるさと応援基金"];
  const EXCL = ["介護保険給付準備基金", "公共料金支払基金"];
  const SUB = "主要四基金の小計", ALL = "基金の合計（介護保険給付準備基金・公共料金支払基金を除く）";
  const sum = (cats, y) => (cats.every((c) => g(KB, c, y) != null) ? cats.reduce((a, c) => a + g(KB, c, y), 0) : null);
  const kbVal = (c, y) => {
    if (c === SUB) return g(KB, SUB, y) ?? sum(MAIN4, y);
    if (c === ALL) return g(KB, ALL, y) ?? sum([...MAIN4, ...OTHERS], y);
    return g(KB, c, y);
  };
  const calcYears = kbYears.filter((y) => g(KB, ALL, y) == null || g(KB, SUB, y) == null);
  const kbHead = (y) => (calcYears.includes(y)
    ? CalcHead(`${y}年度末`, `主要四基金の小計＝${MAIN4.join("＋")}。基金の合計＝主要四基金の小計＋${OTHERS.join("＋")}（いずれも${sn(gv(KB, MAIN4[0], y))}、${y}年度末現在の値。出典に合計の掲載がないため計算）`)
    : { label: `${y}年度末` });
  const KBTIP = {
    "減債基金": "区の減債基金の残高です。普通会計の決算カードの「積立金現在高」の減債基金とは範囲が異なります。",
    [SUB]: "財政調整基金・減債基金・施設整備基金・教育施設整備基金の計です。",
  };
  const kbRowsDef = [...MAIN4, SUB, ...OTHERS, ALL, ...EXCL];
  const kbTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "基金", cls: "w-name" }, ...kbYears.map(kbHead)],
    rows: kbRowsDef.map((c) => [KBTIP[c] ? head(c, KBTIP[c]).labelHtml : c === ALL ? "基金の合計" + Tip("説明", "介護保険給付準備基金・公共料金支払基金を除く基金の合計です（出典の合計と同じ範囲）。", { wide: true }) : esc(c),
      ...kbYears.map((y) => n(kbVal(c, y)))]),
    rowClass: (i) => (kbRowsDef[i] === ALL ? "is-total" : ""),
  });

  // 普通会計の積立金と地方債の現在高（中央区。百万円にそろえる）
  const TK = "積立金現在高", CHI = "地方債現在高";
  const TKC = ["財政調整基金", "減債基金", "その他特定目的基金"];
  const tkV = pick((v) => (v.m === TK || v.m === CHI) && v.code === CHUO);
  const tkYears = asc(tkV.map((v) => v.fy));
  const tkConv = (label, m) => CalcHead(label, `百万円の値＝${m === CHI ? "決算カードの地方債現在高" : `決算カードの積立金現在高（${label}）`}の千円の値 ÷ 1,000（百万円未満を四捨五入）`
    + (m === CHI ? `。${tkYears[tkYears.length - 1]}年度末は財政白書の特別区債残高（普通会計。百万円）の値` : ""));
  const tkTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度末" }, ...TKC.map((c) => tkConv(c, TK)), tkConv("地方債現在高", CHI)],
    rows: [...tkYears].reverse().map((y) => [nw(`${y}年度末`), ...TKC.map((c) => n(mil(gv(TK, c, y)))), n(mil(gv(CHI, "総数", y)))]),
  });
  const tkChart = LineChart({
    label: `中央区の普通会計の地方債現在高と財政調整基金の現在高の推移（${fyRange(tkYears[0], tkYears[tkYears.length - 1])}の各年度末、百万円）`,
    fmt: (v) => n(v), xunit: "年度末",
    series: [
      { name: "地方債現在高（百万円）", color: SERIES[0], pts: tkYears.map((y) => ({ x: y, y: mil(gv(CHI, "総数", y)) })).filter((p) => p.y != null) },
      { name: "財政調整基金の積立金現在高（百万円）", color: SERIES[1], pts: tkYears.map((y) => ({ x: y, y: mil(gv(TK, "財政調整基金", y)) })).filter((p) => p.y != null) },
    ],
  });

  // 一般会計の特別区債現在高
  const TB = "特別区債現在高（一般会計）";
  const tbV = pick((v) => v.m === TB);
  const tbY = tbV[0]?.fy;
  const tbCats = tbV.filter((v) => v.cat !== "総数").sort((a, b) => b.v - a.v);
  const tbTable = tbV.length ? DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("区分", "一般会計の特別区債の元金の現在高です。満期一括償還分を含み、普通会計の地方債現在高とは範囲が異なります。"), { label: "現在高（千円）" }],
    rows: [...tbCats.map((v) => [esc(v.cat), n(v.v)]), ["合計", n(g(TB, "総数", tbY))]],
    rowClass: (i) => (i === tbCats.length ? "is-total" : ""),
  }) : "";

  // 23区の積立金と地方債（決算カードの最新の年度末。千円のまま）
  const tY = Math.max(...pick((v) => v.m === CHI && v.level === "区" && v.code !== CHUO).map((v) => v.fy));
  const tWards = wardsOf(CHI, "総数", tY).sort((a, b) => a.code.localeCompare(b.code));
  const tWTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "区", cls: "l" }, ...TKC.map((c) => ({ label: c })), { label: "地方債現在高" }],
    rows: tWards.map((r) => [nw(wardShort(r.area)), ...TKC.map((c) => n(g(TK, c, tY, r.code))), n(g(CHI, "総数", tY, r.code))]),
    rowClass: wardClass(tWards),
  });
  const tWVals = pick((v) => (v.m === TK || v.m === CHI) && v.fy === tY);

  const s6 = Section({
    id: "kikin", title: "基金と区債",
    body: Head("基金の年度末現在高", `${fyRange(kbYears[0], kbYears[kbYears.length - 1])}の各年度末現在。単位は千円`, ZSourcesTip(S, kbV)) + kbTable +
      Head("普通会計の積立金と地方債の現在高（中央区）", `${fyRange(tkYears[0], tkYears[tkYears.length - 1])}の各年度末現在。単位は百万円`, ZSourcesTip(S, tkV)) + tkChart + tkTable +
      (tbTable ? Head("一般会計の特別区債の現在高", `${fyEnd(tbY)}。単位は千円`, ZSourcesTip(S, tbV)) + tbTable : "") +
      Head("23区の積立金と地方債の現在高", `${fyEnd(tY)}（普通会計）。単位は千円`, ZSourcesTip(S, tWVals)) + tWTable,
  });

  // ======================================================== 7. 個人住民税
  const ZM = ["個人住民税の1人当たり負担額", "個人住民税の1世帯当たり負担額", "個人住民税負担額"];
  const zV = pick((v) => ZM.includes(v.m));
  const zY = zV[0]?.fy;
  const zRows = wardsOf(ZM[0], "総数", zY);
  const zRank = rankWards(zRows, (r) => g(ZM[0], "総数", zY, r.code), 0);
  const zName = sn(zV[0]);
  const zChart = BarChartH({
    label: `23区の個人住民税の1人当たり負担額（${fyRange(zY, zY)}）`, fmt: (v) => `${n(v)}円`,
    rows: zRank.list.map((r) => ({ name: wardName(r, "区部"), v: g(ZM[0], "総数", zY, r.code), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const zCell = (m, r) => `${n(g(m, "総数", zY, r.code))}<div class="cell-note">特別区民税 ${n(g(m, "市町村民税分（特別区民税）", zY, r.code))}・都民税 ${n(g(m, "道府県民税分（都民税）", zY, r.code))}</div>`;
  const zTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の個人住民税の1人当たり負担額（${zName}の値）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      head("1人当たり負担額（円）", "上段は個人住民税（特別区民税と都民税）の計、下段は内訳です。"), { label: "1世帯当たり負担額（円）" }, { label: "負担額（百万円）" }],
    rows: zRank.list.map((r) => [zRank.rank(r), nw(wardName(r, "区部")), zCell(ZM[0], r), zCell(ZM[1], r), zCell(ZM[2], r)]),
    rowClass: zRank.rowClass,
  });
  const s7 = Section({
    id: "juminzei", title: "個人住民税の負担額",
    body: Head("23区の個人住民税の負担額", `${fyRange(zY, zY)}。棒は1人当たり負担額`, ZSourcesTip(S, zV)) + zChart + zTable,
  });

  // ======================================================== 8. 区有財産
  const ZA = "区有財産の価格", ZMEN = "区有財産の面積";
  const zaV = pick((v) => (v.m === ZA || v.m === ZMEN) && (v.code === CHUO || v.code === KUBU));
  const zaY = zaV[0]?.fy;
  const zaRows = [
    ["行政財産", null, "行政財産"], ["行政財産・土地", "行政財産・土地", "　土地"], ["行政財産・建物", "行政財産・建物（延面積）", "　建物"],
    ["行政財産・工作物", null, "　工作物"], ["行政財産・有価証券、出資金等", null, "　有価証券、出資金等"],
    ["普通財産", null, "普通財産"], ["普通財産・土地", "普通財産・土地", "　土地"], ["普通財産・建物", "普通財産・建物（延面積）", "　建物"],
    ["普通財産・工作物", null, "　工作物"], ["普通財産・有価証券、出資金等", null, "　有価証券、出資金等"], ["総数", null, "合計"]];
  const zaTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "区分", cls: "w-name" }, head("中央区の面積（㎡）", "建物は延面積です。"), head("中央区の価格（百万円）", "中央区の行政財産の有価証券、出資金等は動産及び地上権を、普通財産の有価証券、出資金等は特許権を含みます。行政財産・普通財産の工作物は立木竹を含みます（出典の注）。"),
      { label: "区部の面積（㎡）" }, head("区部の価格（百万円）", "千代田区は工作物の価格を記載していないため、区部の工作物・行政財産・普通財産・合計の価格には千代田区の工作物の価格を含みません（出典の注）。")],
    rows: zaRows.map(([pc, ac, label]) => [esc(label),
      ac ? n(g(ZMEN, ac, zaY)) : "", n(g(ZA, pc, zaY)), ac ? n(g(ZMEN, ac, zaY, KUBU)) : "", n(g(ZA, pc, zaY, KUBU))]),
    rowClass: (i) => (zaRows[i][0] === "総数" ? "is-total" : ""),
  });
  const s8 = Section({
    id: "zaisan", title: "区有財産",
    body: Head("区有財産の面積と価格", `${fyEnd(zaY)}`, ZSourcesTip(S, zaV)) + zaTable,
  });

  const toc = [["yosan", "予算"], ["kessan", "決算"], ["futsu", "普通会計の決算"], ["shihyo", "財政指標"], ["hikaku", "23区の歳入と歳出"],
    ["kikin", "基金と区債"], ["juminzei", "個人住民税の負担額"], ["zaisan", "区有財産"]];
  const intro = `${Breadcrumb("中央区の基本情報", "財政")}
<h1 class="page-title">財政</h1>
<p class="page-lead">中央区の予算・決算、財政指標、基金と区債、個人住民税の負担額、区有財産について、総務省・東京都・中央区が公表している資料から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}${s6}${s7}${s8}</main>`;
}
