import { esc, join, n, wardShort } from "./util.js";
import { Section, Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Breadcrumb } from "./SiteHeader.js";
import { Tip } from "./Tip.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, SourcesTip, Head, YearTable } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 昼夜間人口・事業所（kihon/chuyakan.html）。
 * 昼間人口と常住人口・通勤通学による流入と流出・産業別の就業者・事業所と従業者・町丁別の昼間人口。
 * 数はすべて公的な統計（国・都・区）の値（dist/data/kihon/chuyakan.json ＝ pub.v_stat_value の分野「昼夜間人口」と、
 * 令和2年の23区の常住人口〈分野「暮らし」の国勢調査の人口〉。tools/kihon_chuyakan.py が書き出す）。
 * 人口・暮らしのページ（KihonPage.js・KurashiPage.js）と同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、
 * 年ごとの長い表は直近5年＋開閉。割合・順位・地域ごとの合計・1事業所当たりなど、ここで計算した値は見出しのバルーンで
 * 「計算した値」と示し、式と材料（どの表の、いつの値か）を書く（CalcHead）。計算の定めは data/staging/KH3/parts/chuyakan/computed.csv。
 * 調べた範囲の違う値（経済センサスの調査ごと）は同じ線でつながない。解釈・評価の言葉は書かない。
 */
const CHUO = "13102", KUBU = "13100";
const CENSUS = "国勢調査（従業地・通学地による集計）";
const RND = "小数第2位を四捨五入";
const RANK = "表示の値が同じなら同じ順位";

/** 出典の表の名前（表の番号まで。「第7表の1」「第10表の1」も番号まで残す。例「東京都統計年鑑（令和6年） 2-11」） */
const tname = (S, v) => {
  const t = (S[v?.s]?.title ?? "").replace(/（(?:CSV|Excel|PDF|HTML)）$/, "");
  return t.match(/^.*?(?:第[\d-]+表(?:の\d+)?|\s\d+-\d+)/)?.[0] ?? t;
};
const share = (a, b, d = 1) => (a == null || !b ? "—" : pct((a / b) * 100, d));
const cell = (v, total, d = 1) => `${n(v)}<div class="cell-note">${share(v, total, d)}</div>`;
/** 小数1桁（桁区切りあり）。昼夜間人口比率は 1,000% を超える区・町丁がある */
const d1 = (v) => Number(v).toLocaleString("ja-JP", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
const ratio = (v) => (v == null ? "—" : `${d1(v)}%`);
const dens = (v) => (v == null ? "—" : `${d1(v)}人`);
const wardName = (r) => wardShort(r.code === KUBU ? "区部" : r.area);
const signed = (v) => (v == null ? "—" : v > 0 ? `+${n(v)}` : n(v));
const jy = (asOf) => { const [y, m, d] = asOf.split("-").map(Number); return `${y}年${m}月${d}日`; };

/** 23区を値の大きい順に並べ、順位（同じ表示は同じ順位）と区部の行を付ける（KurashiPage と同じ決め。digits は比べる桁） */
function rankWards(rows, rawKey, digits = 1) {
  const f = 10 ** digits;
  const key = (r) => (rawKey(r) == null ? null : Math.round(rawKey(r) * f) / f);
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}

export function ChuyakanPage({ data }) {
  const S = data.sources;
  const V = data.values;
  const find = (f) => V.find(f);
  const pick = (f) => V.filter(f);
  const c20 = "2020-10-01", c15 = "2015-10-01";
  /** 国勢調査（従業地・通学地による集計）の値 */
  const cv = (m, cat, asOf, code = CHUO) =>
    find((v) => v.stat === CENSUS && v.m === m && v.cat === cat && v.as_of === asOf && v.code === code && v.level !== "町丁");
  const cg = (...a) => cv(...a)?.v;
  /** 令和2年の常住人口（総数）＝国勢調査の人口（分野「暮らし」。23区・区部） */
  const pop20V = (code) => find((v) => v.field === "暮らし" && v.code === code);
  const pop20 = (code) => pop20V(code)?.v;
  /** 出典のバルーンに出す常住人口の出典：東京都の昼間人口の第1表（同じ値が載っている。値は分野「暮らし」の国勢調査の人口） */
  const T1 = Object.keys(S).find((id) => /第1表/.test(S[id].title) && /昼間人口/.test(S[id].title));
  const pop20Src = (code) => (pop20V(code) ? { s: T1 ?? pop20V(code).s, year: 2020 } : null);
  /** 23区と区部の一覧（area_level が区・区部の値から） */
  const WARDS = [...new Map(pick((v) => v.stat === CENSUS && v.m === "昼夜間人口比率" && v.as_of === c20 && v.cat === "総数" && (v.level === "区" || v.level === "区部"))
    .map((v) => [v.code, { code: v.code, area: v.area }])).values()];

  // ======================================================== 1. 昼間人口と常住人口
  const rows1 = [
    ["昼間人口", "昼間人口", "人"],
    ["常住人口", null, "人"],
    ["昼夜間人口比率", "昼夜間人口比率", "%"],
    ["昼夜間人口比率（男）", "昼夜間人口比率", "%", "男"],
    ["昼夜間人口比率（女）", "昼夜間人口比率", "%", "女"],
    ["昼間人口密度（1km²当たり）", "昼間人口密度", "人"],
    ["常住人口密度（1km²当たり）", "常住人口密度", "人"],
  ];
  const v1 = (r, code) => (r[1] ? cg(r[1], r[3] ?? "総数", c20, code) : pop20(code));
  const fmt1 = (r, x) => (r[2] === "%" ? ratio(x) : r[1]?.endsWith("密度") ? dens(x) : n(x));
  const hoshi = cv("昼間人口", "不詳補完値", c20);
  const nowTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, { label: "中央区" }, { label: "区部" }],
    rows: [
      ...rows1.map((r) => [
        r[0] === "昼間人口" ? head("昼間人口", "常住人口に、他の区市町村から通勤・通学してくる人を加え、他の区市町村へ通勤・通学する人を除いた人口です。").labelHtml
          : r[0] === "常住人口" ? head("常住人口", "国勢調査の人口（総数）です。昼夜間人口の集計の常住人口と同じ値です。").labelHtml
            : r[0] === "昼夜間人口比率" ? head("昼夜間人口比率", "昼間人口 ÷ 常住人口 × 100 です（出典の表の値）。").labelHtml
              : esc(r[0]),
        fmt1(r, v1(r, CHUO)), fmt1(r, v1(r, KUBU))]),
      [head("昼間人口（不詳補完値）", "年齢・労働力状態などの不詳を按分して補った値による昼間人口です（総務省が掲載した値。中央区の表に掲載）。上の昼間人口とは別の値です。").labelHtml,
        n(hoshi?.v), "—"],
    ],
  });
  const sec1Now = pick((v) => v.stat === CENSUS && v.as_of === c20 && (v.code === CHUO || v.code === KUBU) && v.level !== "町丁"
    && ["昼間人口", "昼夜間人口比率", "昼間人口密度", "常住人口密度"].includes(v.m) && ["総数", "男", "女", "不詳補完値"].includes(v.cat))
    .concat([pop20Src(CHUO), pop20Src(KUBU)].filter(Boolean));

  // 推移：1985年以前は中央区の表（昼間人口・人口）、1990年〜2015年は東京都統計年鑑 2-11、2020年は第1表と国勢調査の人口
  const old = pick((v) => v.code === CHUO && v.cat === "総数" && v.year <= 1985 && (v.m === "昼間人口" || (v.stat === "国勢調査" && v.m === "人口")));
  const t211 = pick((v) => v.code === CHUO && v.cat === "総数" && v.year >= 1990 && v.year <= 2015 && (v.m === "昼間人口" || v.m === "常住人口")
    && /2-11/.test(S[v.s]?.title ?? ""));
  const day = (y) => (y <= 1985 ? old.find((v) => v.year === y && v.m === "昼間人口") : y <= 2015 ? t211.find((v) => v.year === y && v.m === "昼間人口") : cv("昼間人口", "総数", c20))?.v;
  const night = (y) => (y <= 1985 ? old.find((v) => v.year === y && v.m === "人口") : y <= 2015 ? t211.find((v) => v.year === y && v.m === "常住人口") : pop20V(CHUO))?.v;
  const years = [...new Set([...old, ...t211].map((v) => v.year).concat([2020]))].sort((a, b) => a - b);
  const srcRatio = { 2015: cg("昼夜間人口比率", "総数", c15), 2020: cg("昼夜間人口比率", "総数", c20) };
  const calcRatio = (y) => (day(y) == null || !night(y) ? null : Math.round((day(y) / night(y)) * 1000) / 10);
  const rat = (y) => srcRatio[y] ?? calcRatio(y);
  const trendChart = LineChart({
    label: `中央区の昼間人口と常住人口の推移（${years[0]}年〜${years[years.length - 1]}年、各年10月1日現在）`,
    fmt: (v) => `${n(v)}人`,
    series: [
      { name: "昼間人口", color: SERIES[0], pts: years.map((y) => ({ x: y, y: day(y) ?? null })) },
      { name: "常住人口", color: SERIES[1], pts: years.filter((y) => night(y) != null).map((y) => ({ x: y, y: night(y) })) },
    ],
  });
  const n211 = tname(S, t211[0]), nOld = tname(S, old[0]);
  const trendTable = YearTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "年" },
      head("昼間人口", `1985年以前は中央区の表、1990年以降は東京都の表の値です。1990年〜2005年の値は年齢不詳を含みません（東京都の表の注）。1950年の昼間人口は出典の表に値がありません。`),
      head("常住人口", `1985年以前は中央区の表の「人口」（年齢不詳を含む）、1990年〜2015年は東京都の表の常住人口（2005年以前は年齢不詳を含まない）、2020年は国勢調査の人口（総数）です。`),
      CalcHead("昼夜間人口比率", `2015年・2020年は出典の表の値。それ以外の年は、昼夜間人口比率＝昼間人口 ÷ 常住人口 × 100（いずれも同じ年の値。1990年〜2010年は${n211}、1985年以前は${nOld}の昼間人口と人口。${RND}）`)],
    rows: [...years].reverse().map((y) => [`${y}年`, n(day(y)), n(night(y)), ratio(rat(y))]),
  });
  const trendSrc = old.concat(t211, [cv("昼間人口", "総数", c20), pop20Src(CHUO), cv("昼夜間人口比率", "総数", c15), cv("昼夜間人口比率", "総数", c20)].filter(Boolean));

  // 23区の昼夜間人口比率
  const wr = WARDS.map((w) => ({ ...w, r20: cg("昼夜間人口比率", "総数", c20, w.code), r15: cg("昼夜間人口比率", "総数", c15, w.code),
    day: cg("昼間人口", "総数", c20, w.code), night: pop20(w.code) }));
  const wRank = rankWards(wr, (r) => r.r20);
  const wChart = BarChartH({
    label: "23区の昼夜間人口比率（2020年10月1日現在）", fmt: (v) => pct(v, 1),
    rows: wRank.list.map((r) => ({ name: wardName(r), v: r.r20, mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const wTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の2020年の昼夜間人口比率（${tname(S, cv("昼夜間人口比率", "総数", c20))}の値）を大きい順に並べた順位（${RANK}）`),
      { label: "区", cls: "l" }, { label: "昼夜間人口比率（2020年）" }, { label: "昼夜間人口比率（2015年）" },
      { label: "昼間人口（2020年）" }, head("常住人口（2020年）", "国勢調査の人口（総数）です。")],
    rows: wRank.list.map((r) => [wRank.rank(r), esc(wardName(r)), ratio(r.r20), ratio(r.r15), n(r.day), n(r.night)]),
    rowClass: wRank.rowClass,
  });
  const wSrc = pick((v) => v.stat === CENSUS && v.cat === "総数" && v.level !== "町丁" && (v.as_of === c20 || v.as_of === c15)
    && ((v.m === "昼夜間人口比率") || (v.as_of === c20 && v.m === "昼間人口")))
    .concat(pick((v) => v.field === "暮らし").slice(0, 1).map((v) => pop20Src(v.code)));

  const s1 = Section({
    id: "chuyakan", title: "昼間人口と常住人口",
    body: Head("中央区と区部の昼間人口と常住人口", "2020年10月1日現在（国勢調査）", SourcesTip(S, sec1Now.concat(hoshi ? [hoshi] : []))) +
      nowTable +
      Head("昼間人口と常住人口の推移", `${years[0]}年〜${years[years.length - 1]}年（各年10月1日現在。国勢調査）`, SourcesTip(S, trendSrc)) +
      trendChart + trendTable +
      Head("23区の昼夜間人口比率", "2020年・2015年の各10月1日現在（国勢調査）。棒は2020年の昼夜間人口比率", SourcesTip(S, wSrc)) + wChart + wTable,
  });

  // ======================================================== 2. 通勤・通学による流入と流出
  const fl = (m, cat, asOf, code = CHUO) => cg(m, cat, asOf, code);
  const flowRows = [
    ["流入人口", "流入人口", "総数"], ["　通勤者（15歳以上）", "流入人口", "通勤者（15歳以上）"], ["　通学者", "流入人口", "通学者"],
    ["流出人口", "流出人口", "総数"], ["　通勤者（15歳以上）", "流出人口", "通勤者（15歳以上）"], ["　通学者", "流出人口", "通学者"],
    ["流入超過人口", "流入超過人口", "総数"], ["　通勤者（15歳以上）", "流入超過人口", "通勤者（15歳以上）"], ["　通学者", "流入超過人口", "通学者"],
  ];
  const flowLabel = (label) => (label === "流入人口" ? head(label, "他の区市町村に住み、中央区に通勤・通学している人の数です。区部の値は、区部の外から区部に通勤・通学している人の数です。").labelHtml
    : label === "流出人口" ? head(label, "中央区に住み、他の区市町村に通勤・通学している人の数です。区部の値は、区部から区部の外に通勤・通学している人の数です。").labelHtml
      : label === "流入超過人口" ? head(label, "流入人口から流出人口を引いた数です（出典の表の値）。マイナスは流出が流入を上回っていることを示します。").labelHtml
        : esc(label));
  const flowTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, { label: "中央区（2020年）" }, { label: "中央区（2015年）" }, { label: "区部（2020年）" }],
    rows: flowRows.map(([label, m, cat]) => {
      const f = m === "流入超過人口" ? signed : n;
      return [flowLabel(label), f(fl(m, cat, c20)), f(fl(m, cat, c15)), f(fl(m, cat, c20, KUBU))];
    }),
    rowClass: (i) => (i % 3 === 0 ? "is-total" : ""),
  });
  const flowSrc = pick((v) => v.stat === CENSUS && ["流入人口", "流出人口", "流入超過人口"].includes(v.m) && (v.code === CHUO || v.code === KUBU)
    && ["総数", "通勤者（15歳以上）", "通学者"].includes(v.cat));

  const fromRows = [["総数", "総数"], ["都内の他の区市町村", "都内の他の区市町村"], ["他の道府県", "他の道府県"]];
  const fromTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "流入元・流出先" }, { label: "流入人口" }, { label: "流出人口" }, { label: "流入超過人口" }],
    rows: fromRows.map(([label, cat]) => [label, n(fl("流入人口", cat, c20)), n(fl("流出人口", cat, c20)), signed(fl("流入超過人口", cat, c20))]),
    rowClass: (i) => (i === 0 ? "is-total" : ""),
  });
  const fromSrc = pick((v) => v.stat === CENSUS && v.as_of === c20 && v.code === CHUO && ["流入人口", "流出人口", "流入超過人口"].includes(v.m)
    && ["総数", "都内の他の区市町村", "他の道府県"].includes(v.cat));

  // 常住地と従業地・通学地（第7表の1）
  const IN = "通勤・通学者数（従業地・通学地が中央区）", OUT = "通勤・通学者数（常住地が中央区）";
  const io = (m, place) => find((v) => v.m === m && v.cat === `${m === IN ? "常住地" : "従業地・通学地"}：${place}`)?.v;
  const inT = io(IN, "全国"), outT = io(OUT, "全国");
  const odRows = [
    ["東京都", "東京都"], ["　区部", "区部"], ["　　うち中央区", "中央区"], ["　市部", "都内の市部"], ["　郡部", "都内の郡部"], ["　島部", "都内の島部"],
    ["他の道府県", "他の道府県"], ["　埼玉県", "埼玉県"], ["　千葉県", "千葉県"], ["　神奈川県", "神奈川県"], ["　茨城県", "茨城県"], ["　栃木県", "栃木県"],
    ["　群馬県", "群馬県"], ["　関東地方以外の道府県", "関東地方以外の道府県"],
  ];
  const od7 = pick((v) => v.m === IN || v.m === OUT);
  const n7 = tname(S, od7[0]);
  const rest = (m) => io(m, "全国") - io(m, "東京都") - io(m, "他の道府県");
  const odTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "地域" },
      CalcHead("中央区で従業・通学する人の常住地", `下段の割合＝その地域に住む人の数 ÷ 全国の計 × 100（いずれも${n7}、2020年10月1日現在。${RND}）`),
      CalcHead("中央区に住む人の従業地・通学地", `下段の割合＝その地域で従業・通学する人の数 ÷ 全国の計 × 100（いずれも${n7}、2020年10月1日現在。${RND}）`)],
    rows: [
      ...odRows.map(([label, place]) => [label, cell(io(IN, place), inT), cell(io(OUT, place), outT)]),
      [CalcHead("不詳・外国", `不詳・外国＝全国の計 − 東京都 − 他の道府県（いずれも${n7}、2020年10月1日現在。従業地・通学地が不詳の人と外国で従業・通学する人）`).labelHtml,
        cell(rest(IN), inT), cell(rest(OUT), outT)],
      ["全国の計", n(inT), n(outT)],
    ],
    rowClass: (i) => (i === odRows.length + 1 ? "is-total" : ""),
  });
  const wardRows = WARDS.filter((w) => w.code !== KUBU).map((w) => ({ ...w, a: io(IN, w.area), b: io(OUT, w.area) }))
    .sort((x, y) => y.a - x.a || x.code.localeCompare(y.code));
  const odWardTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "区", cls: "l" },
      CalcHead("中央区で従業・通学する人の常住地", `下段の割合＝その区に住む人の数 ÷ 全国の計 × 100（いずれも${n7}、2020年10月1日現在。${RND}）。大きい順`),
      CalcHead("中央区に住む人の従業地・通学地", `下段の割合＝その区で従業・通学する人の数 ÷ 全国の計 × 100（いずれも${n7}、2020年10月1日現在。${RND}）`)],
    rows: wardRows.map((w) => [esc(wardShort(w.area)), cell(w.a, inT), cell(w.b, outT)]),
    rowClass: (i) => (wardRows[i].code === CHUO ? "is-mark" : ""),
  });

  // 通勤・通学の交通手段（第10表の1）
  const TM = "自宅外通勤者・通学者数（15歳以上・常住地による）";
  const tm = (cat, code) => find((v) => v.m === TM && v.cat === cat && v.code === code)?.v;
  const tmRows = [
    ["徒歩だけ", "徒歩だけ"], ["利用交通手段が1種類", "利用交通手段が1種類"],
    ["　うち鉄道・電車だけ", "1種類のうち鉄道・電車だけ"], ["　うち乗合バスだけ", "1種類のうち乗合バスだけ"],
    ["　うち自家用車だけ", "1種類のうち自家用車だけ"], ["　うちオートバイ又は自転車だけ", "1種類のうちオートバイ又は自転車だけ"],
    ["利用交通手段が2種類", "利用交通手段が2種類"], ["　うち鉄道・電車と乗合バス", "2種類のうち鉄道・電車と乗合バス"],
    ["　うち鉄道・電車とオートバイ又は自転車", "2種類のうち鉄道・電車とオートバイ又は自転車"], ["利用交通手段が3種類以上", "利用交通手段が3種類以上"],
  ];
  const tmV = pick((v) => v.m === TM && (v.code === CHUO || v.code === KUBU));
  const n10 = tname(S, tmV[0]);
  const tmTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "利用交通手段" },
      CalcHead("中央区", `下段の割合＝その交通手段の人数 ÷ 総数 × 100（区部も同じ。いずれも${n10}、2020年10月1日現在。総数は利用交通手段の不詳を含むため、割合の合計は100%になりません。${RND}）`),
      { label: "区部" }],
    rows: [
      ...tmRows.map(([label, cat]) => [label, cell(tm(cat, CHUO), tm("総数", CHUO)), cell(tm(cat, KUBU), tm("総数", KUBU))]),
      [head("総数", "利用交通手段の不詳を含みます。").labelHtml, n(tm("総数", CHUO)), n(tm("総数", KUBU))],
    ],
    rowClass: (i) => (i === tmRows.length ? "is-total" : ""),
  });

  const s2 = Section({
    id: "ryunyu", title: "通勤・通学による流入と流出",
    body: Head("流入人口と流出人口", "2020年・2015年の各10月1日現在（国勢調査）。通学者は15歳未満を含む", SourcesTip(S, flowSrc)) + flowTable +
      Head("流入元と流出先", "2020年10月1日現在（国勢調査）。中央区の値", SourcesTip(S, fromSrc)) + fromTable +
      Head("中央区で従業・通学する人の常住地と、中央区に住む人の従業地・通学地", "2020年10月1日現在（国勢調査）。15歳以上の通勤者と通学者（15歳未満を含む）。自宅で従業する人を含まない", SourcesTip(S, od7)) +
      odTable + Disclosure("区部の区ごとの表を開く", odWardTable, { cls: "kihon-more" }) +
      Head("中央区に住む人の通勤・通学の利用交通手段", "2020年10月1日現在（国勢調査）。15歳以上の自宅外通勤者・通学者", SourcesTip(S, tmV)) + tmTable,
  });

  // ======================================================== 3. 産業別の昼間就業者と常住就業者（第8表）
  const IND = [...new Set(pick((v) => v.m === "昼間就業者数" && v.code === CHUO && /^[A-T] /.test(v.cat)).map((v) => v.cat))]
    .sort((a, b) => a.localeCompare(b));
  const ind = (m, cat, code = CHUO) => find((v) => v.m === m && v.cat === cat && v.code === code)?.v;
  const dayEmp = cg("昼間人口", "就業者（15歳以上）", c20), nightEmp = cg("常住人口", "就業者（15歳以上）", c20);
  const indV = pick((v) => v.code === CHUO && ["昼間就業者数", "常住就業者数", "流入通勤者数", "流出通勤者数", "流入超過通勤者数"].includes(v.m));
  const n8 = tname(S, indV[0]), n2 = tname(S, cv("昼間人口", "就業者（15歳以上）", c20));
  const indTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "産業（大分類）", cls: "l" },
      CalcHead("昼間就業者", `下段の割合＝その産業の昼間就業者数 ÷ 昼間就業者の総数 × 100（産業ごとの数は${n8}、総数は${n2}の昼間人口のうち就業者。2020年10月1日現在。${RND}）`),
      CalcHead("常住就業者", `下段の割合＝その産業の常住就業者数 ÷ 常住就業者の総数 × 100（産業ごとの数は${n8}、総数は${n2}の常住人口のうち就業者。2020年10月1日現在。${RND}）`),
      head("流入通勤者", "他の区市町村に住み、中央区で従業する15歳以上の人の数です。"),
      head("流出通勤者", "中央区に住み、他の区市町村で従業する15歳以上の人の数です。"),
      head("流入超過通勤者", "流入通勤者から流出通勤者を引いた数です（出典の表の値）。")],
    rows: [
      ...IND.map((cat) => [esc(cat), cell(ind("昼間就業者数", cat), dayEmp), cell(ind("常住就業者数", cat), nightEmp),
        n(ind("流入通勤者数", cat)), n(ind("流出通勤者数", cat)), signed(ind("流入超過通勤者数", cat))]),
      [head("総数", `昼間就業者・常住就業者は${n2}の就業者（15歳以上）、流入・流出・流入超過は${tname(S, cv("流入人口", "通勤者（15歳以上）", c20))}の通勤者（15歳以上）の値です。`).labelHtml,
        n(dayEmp), n(nightEmp), n(fl("流入人口", "通勤者（15歳以上）", c20)), n(fl("流出人口", "通勤者（15歳以上）", c20)),
        signed(fl("流入超過人口", "通勤者（15歳以上）", c20))],
    ],
    rowClass: (i) => (i === IND.length ? "is-total" : ""),
  });
  const indSrc = indV.concat([cv("昼間人口", "就業者（15歳以上）", c20), cv("常住人口", "就業者（15歳以上）", c20),
    cv("流入人口", "通勤者（15歳以上）", c20)].filter(Boolean));
  const s3 = Section({
    id: "sangyo", title: "産業別の昼間就業者と常住就業者",
    body: Head("産業別の昼間就業者と常住就業者", "2020年10月1日現在（国勢調査）。15歳以上の就業者。昼間就業者は中央区で従業する人、常住就業者は中央区に住む人", SourcesTip(S, indSrc)) +
      indTable,
  });

  // ======================================================== 4. 事業所と従業者（経済センサス）
  const ec = (stat, m, scope, cat, asOf, code = CHUO) =>
    find((v) => v.stat === stat && v.m === m && v.scope === scope && v.cat === cat && v.as_of === asOf && v.code === code);
  const KIS = "経済センサス‐基礎調査", KAT = "経済センサス‐活動調査";
  const P24 = "民営（雇用者のいない個人経営の事業所を除く）";
  const surveys = [
    ["2024年", KIS, "2024-06-01", P24, "民営（雇用者のいない個人経営の事業所を除く）"],
    ["2021年", KAT, "2021-06-01", "総数", "民営と国・地方公共団体の計"],
    ["2021年", KAT, "2021-06-01", "民営", "民営"],
    ["2021年", KAT, "2021-06-01", "国、地方公共団体", "国・地方公共団体"],
    ["2016年", KAT, "2016-06-01", "民営", "民営"],
    ["2014年", KIS, "2014-07-01", "総数", "民営と国・地方公共団体の計"],
  ];
  const svV = surveys.flatMap(([, stat, asOf, scope]) => [ec(stat, "事業所数", scope, "総数", asOf), ec(stat, "従業者数", scope, "総数", asOf)]).filter(Boolean);
  const inc24 = ec(KIS, "事業所数（事業内容等不詳を含む）", P24, "総数", "2024-06-01");
  const perEst = (a, b) => (a == null || !b ? "—" : `${(Math.round((a / b) * 10) / 10).toFixed(1)}人`);
  const svTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "時点" }, { label: "調査", cls: "l" },
      { cls: "l", ...head("対象", "調査ごとに対象の範囲が違います。2016年の活動調査は民営事業所だけを調べています。2024年の基礎調査（甲調査）は雇用者のいない個人経営の事業所を除きます。") },
      head("事業所数", `2024年は事業内容等が不詳の事業所を除いた数です（不詳を含めると${n(inc24?.v)}事業所）。`), { label: "従業者数" },
      CalcHead("1事業所当たり従業者数", `1事業所当たり従業者数＝従業者数 ÷ 事業所数（いずれも同じ行の値。小数第2位を四捨五入）`)],
    rows: surveys.map(([, stat, asOf, scope, label]) => {
      const e = ec(stat, "事業所数", scope, "総数", asOf)?.v, p = ec(stat, "従業者数", scope, "総数", asOf)?.v;
      return [jy(asOf), esc(stat), esc(label), n(e), n(p), perEst(p, e)];
    }),
  });

  // 産業別（民営）：2016年・2021年は東京都統計年鑑 8-1、2024年は基礎調査の第7-2表・第1-1表
  const EIND = [...new Set(pick((v) => v.stat === KAT && v.scope === "民営" && v.code === CHUO && v.m === "事業所数" && v.cat !== "総数").map((v) => v.cat))]
    .sort((a, b) => a.localeCompare(b));
  const IY = [["2016-06-01", KAT, "民営"], ["2021-06-01", KAT, "民営"], ["2024-06-01", KIS, P24]];
  const iv = (m, cat, [asOf, stat, scope]) => ec(stat, m, scope, cat, asOf)?.v;
  const indEcV = pick((v) => v.code === CHUO && ((v.stat === KAT && v.scope === "民営") || (v.stat === KIS && v.scope === P24))
    && (v.m === "事業所数" || v.m === "従業者数") && v.cat !== "男" && v.cat !== "女");
  const n81 = tname(S, ec(KAT, "事業所数", "民営", "総数", "2021-06-01")), n81o = tname(S, ec(KAT, "事業所数", "民営", "総数", "2016-06-01"));
  const n72 = tname(S, ec(KIS, "事業所数", P24, "D 建設業", "2024-06-01")), n11 = tname(S, ec(KIS, "事業所数", P24, "総数", "2024-06-01"));
  const indEcTable = (m, unit) => DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "産業（大分類）", cls: "l" },
      CalcHead("2016年", `下段の割合＝その産業の${m} ÷ 民営の総数 × 100（いずれも${n81o}。${RND}）`),
      CalcHead("2021年", `下段の割合＝その産業の${m} ÷ 民営の総数 × 100（いずれも${n81}。${RND}）`),
      CalcHead("増減（2016年→2021年）", `増減＝2021年の${m} − 2016年の${m}（いずれも民営。2021年は${n81}、2016年は${n81o}）`),
      CalcHead("2024年", `雇用者のいない個人経営の事業所を除いた値で、2016年・2021年とは対象の範囲が違います。下段の割合＝その産業の${m} ÷ 総数 × 100（産業ごとの数は${n72}、総数は${n11}${m === "事業所数" ? "の事業所数（事業内容等不詳を除く）" : ""}。${RND}）`)],
    rows: [
      ...EIND.map((cat) => [esc(cat), ...IY.slice(0, 2).map((y) => cell(iv(m, cat, y), iv(m, "総数", y))),
        signed(iv(m, cat, IY[1]) == null || iv(m, cat, IY[0]) == null ? null : iv(m, cat, IY[1]) - iv(m, cat, IY[0])),
        cell(iv(m, cat, IY[2]), iv(m, "総数", IY[2]))]),
      ["総数", n(iv(m, "総数", IY[0])), n(iv(m, "総数", IY[1])), signed(iv(m, "総数", IY[1]) - iv(m, "総数", IY[0])), n(iv(m, "総数", IY[2]))],
    ],
    rowClass: (i) => (i === EIND.length ? "is-total" : ""),
  });

  // 従業者規模別（令和3年・中央区の表）
  const SIZES = ["1～4人", "5～9人", "10～19人", "20～29人", "30～49人", "50～99人", "100～199人", "200～299人", "300～499人", "500人以上", "派遣従業者のみ"];
  const szV = pick((v) => v.code === CHUO && /^従業者規模：/.test(v.cat ?? ""));
  const sz = (m, s) => szV.find((v) => v.m === m && v.cat === `従業者規模：${s}`)?.v;
  const szSum = (m) => SIZES.reduce((a, s) => a + (sz(m, s) ?? 0), 0);
  const nsz = tname(S, szV[0]);
  const szTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "従業者規模" },
      CalcHead("事業所数", `下段の割合＝その規模の事業所数 ÷ 計 × 100（いずれも${nsz}、2021年6月1日現在。${RND}）`),
      CalcHead("従業者数", `下段の割合＝その規模の従業者数 ÷ 計 × 100（いずれも${nsz}、2021年6月1日現在。${RND}）`)],
    rows: [
      ...SIZES.map((s) => [s === "派遣従業者のみ" ? head("派遣従業者のみ", "派遣従業者だけの事業所です。出典の表の従業者数の欄は「-」です（この表では0としています）。").labelHtml : esc(s),
        cell(sz("事業所数", s), szSum("事業所数")), cell(sz("従業者数", s), szSum("従業者数"))]),
      [CalcHead("計", `計＝上の11行の合計（${nsz}）。この表は全産業（S 公務を除く）の値で、事業所数の計（${n(szSum("事業所数"))}）は東京都統計年鑑の民営の総数（${n(iv("事業所数", "総数", IY[1]))}）と一致しません`).labelHtml,
        n(szSum("事業所数")), n(szSum("従業者数"))],
    ],
    rowClass: (i) => (i === SIZES.length ? "is-total" : ""),
  });

  // 23区の事業所数と従業者数（令和3年・総数）
  const ew = WARDS.map((w) => ({ ...w, e: ec(KAT, "事業所数", "総数", "総数", "2021-06-01", w.code)?.v, p: ec(KAT, "従業者数", "総数", "総数", "2021-06-01", w.code)?.v }));
  const ekubu = ew.find((w) => w.code === KUBU);
  const eRank = rankWards(ew, (r) => r.p, 0);
  const eChart = BarChartH({
    label: "23区の従業者数（2021年6月1日現在、民営と国・地方公共団体の計）", fmt: (v) => `${n(v)}人`,
    rows: eRank.list.filter((r) => r.code !== KUBU).map((r) => ({ name: wardName(r), v: r.p, mark: r.code === CHUO })),
  });
  const ewV = pick((v) => v.stat === KAT && v.scope === "総数" && v.cat === "総数" && v.as_of === "2021-06-01");
  // 統計年鑑 8-1 の「区部」は境界未定地域を含む（23区の合計と一致しない）。差は計算した値として示す
  const ew23 = ew.filter((r) => r.code !== KUBU);
  const sumE = ew23.reduce((a, r) => a + (r.e ?? 0), 0), sumP = ew23.reduce((a, r) => a + (r.p ?? 0), 0);
  const kubuCell = `区部${Tip("説明", `出典の表の「区部」の値です。境界未定地域を含むため、23区の合計（${n(sumE)}事業所・${n(sumP)}人）と一致しません。` +
    `<span class="tip__title">計算した値</span>${esc(`境界未定地域の分＝区部 − 23区の合計（${n(ekubu?.e - sumE)}事業所・${n(ekubu?.p - sumP)}人。いずれも${n81}）。区部に占める割合は区部の値で割っているため、23区の割合を足しても100%になりません`)}`, { wide: true })}`;
  const ewTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の従業者数（${n81}、2021年6月1日現在）を大きい順に並べた順位`), { label: "区", cls: "l" },
      { label: "従業者数" }, CalcHead("区部に占める割合（従業者数）", `割合＝その区の従業者数 ÷ 区部の従業者数 × 100（いずれも${n81}。${RND}）`),
      { label: "事業所数" }, CalcHead("区部に占める割合（事業所数）", `割合＝その区の事業所数 ÷ 区部の事業所数 × 100（いずれも${n81}。${RND}）`)],
    rows: eRank.list.map((r) => [eRank.rank(r), r.code === KUBU ? kubuCell : esc(wardName(r)), n(r.p), r.code === KUBU ? "—" : share(r.p, ekubu?.p), n(r.e), r.code === KUBU ? "—" : share(r.e, ekubu?.e)]),
    rowClass: eRank.rowClass,
  });

  // 従業者数と昼間就業者数（並べるだけ。差や比は出さない）
  const cmpTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, head("人数", "調査・時点・数え方（派遣・自宅での就業・掛け持ちの扱いなど）が違うため、差や比は出していません。"), { label: "時点" }],
    rows: [
      [head("従業者数（経済センサス‐活動調査）", "区内の事業所に従事している人の数を、事業所の側から数えた値です（民営と国・地方公共団体の計）。").labelHtml,
        n(ec(KAT, "従業者数", "総数", "総数", "2021-06-01")?.v), "2021年6月1日"],
      [head("昼間就業者数（国勢調査）", "中央区で従業する15歳以上の就業者の数を、住んでいる人の側から数えた値です。").labelHtml, n(dayEmp), "2020年10月1日"],
    ],
  });

  const s4 = Section({
    id: "jigyosho", title: "事業所と従業者",
    body: Head("事業所数と従業者数", "2014年〜2024年（経済センサス）", SourcesTip(S, svV.concat(inc24 ? [inc24] : []))) + svTable +
      Head("産業別の事業所数（民営）", "2016年・2021年・2024年の各6月1日現在（経済センサス）", SourcesTip(S, indEcV.filter((v) => v.m === "事業所数"))) +
      indEcTable("事業所数") +
      Head("産業別の従業者数（民営）", "2016年・2021年・2024年の各6月1日現在（経済センサス）", SourcesTip(S, indEcV.filter((v) => v.m === "従業者数"))) +
      indEcTable("従業者数") +
      Head("従業者規模別の事業所数と従業者数", "2021年6月1日現在（経済センサス‐活動調査。中央区の集計）", SourcesTip(S, szV)) + szTable +
      Head("23区の事業所数と従業者数", "2021年6月1日現在（経済センサス‐活動調査）。民営と国・地方公共団体の計。棒は従業者数", SourcesTip(S, ewV)) + eChart + ewTable +
      Head("従業者数と昼間就業者数", "2021年6月1日現在（経済センサス‐活動調査）・2020年10月1日現在（国勢調査）",
        SourcesTip(S, [ec(KAT, "従業者数", "総数", "総数", "2021-06-01"), cv("昼間人口", "就業者（15歳以上）", c20)].filter(Boolean))) + cmpTable,
  });

  // ======================================================== 5. 町丁別の昼間人口（第11表）
  const chV = pick((v) => v.level === "町丁");
  const chocho = [...new Map(chV.map((v) => [v.chocho ?? v.area, { code: v.chocho ?? "", area: v.area, chiiki: v.chiiki ?? "" }])).values()]
    .sort((a, b) => a.code.localeCompare(b.code));
  const nCho = chocho.filter((c) => c.area !== "水面").length;
  const chg = (c, m) => chV.find((v) => (v.chocho ?? v.area) === (c.code || c.area) && v.m === m)?.v;
  const CHIIKI = ["京橋地域", "日本橋地域", "月島地域"];
  const MATI = Object.keys(S).find((id) => /mati202301\.xlsx$/.test(S[id].url));
  const matiSrc = MATI ? [{ s: MATI, year: 2026 }] : [];
  const sumBy = (m, f) => chocho.filter(f).reduce((a, c) => a + (chg(c, m) ?? 0), 0);
  const n11c = tname(S, chV[0]);
  const chiikiRows = [...CHIIKI.map((k) => [k, sumBy("昼間人口", (c) => c.chiiki === k), sumBy("常住人口", (c) => c.chiiki === k)]),
    ["計（町丁の合計）", sumBy("昼間人口", () => true), sumBy("常住人口", () => true)]];
  const chiikiTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("地域", "町丁と地域の対応は、中央区の町丁別集計（中央区オープンデータ）の地域の区分によります。"),
      CalcHead("昼間人口（推計）", `地域の昼間人口＝その地域に入る町丁の昼間人口（推計）の合計（${n11c}、2020年10月1日現在）。町丁の値は按分による推計値で、端数の処理のため、合計（${n(chiikiRows[3][1])}人）は中央区の昼間人口（${n(cg("昼間人口", "総数", c20))}人）と一致しません`),
      CalcHead("常住人口", `地域の常住人口＝その地域に入る町丁の常住人口の合計（${n11c}、2020年10月1日現在）`),
      CalcHead("昼夜間人口比率", `昼夜間人口比率＝地域の昼間人口（推計）÷ 地域の常住人口 × 100（いずれも左の列の値。${RND}）`)],
    rows: chiikiRows.map(([k, d, nn]) => [esc(k), n(d), n(nn), ratio(nn ? Math.round((d / nn) * 1000) / 10 : null)]),
    rowClass: (i) => (i === 3 ? "is-total" : ""),
  });
  const chTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "地域", cls: "l" }, { label: "町丁", cls: "l" }, { label: "昼間人口（推計）" }, { label: "常住人口" },
      head("昼夜間人口比率", "出典の表の値です。常住人口が0の町丁には値がありません。")],
    rows: chocho.map((c) => [esc(c.chiiki.replace(/地域$/, "") || "—"), esc(c.area), n(chg(c, "昼間人口")), n(chg(c, "常住人口")), ratio(chg(c, "昼夜間人口比率"))]),
  });
  const s5 = Section({
    id: "chocho", title: "町丁別の昼間人口",
    body: Head("地域別の昼間人口と常住人口", "2020年10月1日現在（国勢調査）。町丁の昼間人口は按分による推計値", SourcesTip(S, chV.filter((v) => v.m !== "昼夜間人口比率").concat([cv("昼間人口", "総数", c20)].filter(Boolean), matiSrc))) +
      chiikiTable +
      Head("町丁別の昼間人口と常住人口", `2020年10月1日現在（国勢調査）。${nCho}町丁と水面`, SourcesTip(S, chV)) +
      Disclosure(`全${nCho}町丁と水面の表を開く`, chTable, { cls: "kihon-more" }),
  });

  const toc = [["chuyakan", "昼間人口と常住人口"], ["ryunyu", "通勤・通学による流入と流出"], ["sangyo", "産業別の昼間就業者と常住就業者"],
    ["jigyosho", "事業所と従業者"], ["chocho", "町丁別の昼間人口"]];
  const intro = `${Breadcrumb("中央区の基本情報", "昼夜間人口・事業所")}
<h1 class="page-title">昼夜間人口・事業所</h1>
<p class="page-lead">中央区の昼間人口と常住人口、通勤・通学による流入と流出、産業別の就業者、事業所数と従業者数、町丁別の昼間人口を、国・東京都・中央区が公表している統計から掲載しています。各表の時点は表ごとに記載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}</main>`;
}
