import { esc, join, n } from "./util.js";
import { Section } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Breadcrumb } from "./SiteHeader.js";
import { LineChart, BarChartH, SERIES } from "./Chart.js";
import { pct, head, CalcHead, srcName, SourcesTip, Head, YearTable } from "./KihonPage.js";

/**
 * 中央区の基本情報 › 暮らし（kihon/kurashi.html。世帯・住まい・子育て・教育・高齢と介護・外国人住民）。
 * 数はすべて公的な統計（国・都・区）の値（dist/data/kihon.json の分野「暮らし」＝ pub.stat_value の field）。
 * 人口のページ（KihonPage.js）と同じ作法：出典は小見出しの横のバルーン、時点は小見出しの下に1行、年ごとの長い表は直近5年＋開閉、
 * 割合・順位・不詳の数など、ここで計算した値は見出しのバルーンで「計算した値」と示し、式と材料（どの表の、いつの値か）を書く（CalcHead）。
 * 解釈・評価の言葉は書かない。
 */
const CHUO = "13102", KUBU = "13100";
const share = (a, b, d = 1) => (a == null || !b ? "—" : pct((a / b) * 100, d));
const cell = (v, total, d = 1) => `${n(v)}<div class="cell-note">${share(v, total, d)}</div>`;

/** 23区を値の大きい順に並べ、順位（同じ値は同じ順位）と区部の行を付ける */
function rankWards(rows, rawKey) {
  const key = (r) => (rawKey(r) == null ? null : Math.round(rawKey(r) * 10) / 10);   // 表示の桁で比べる（同じ表示は同じ順位）
  const wards = rows.filter((r) => r.code !== KUBU && key(r) != null).sort((a, b) => key(b) - key(a) || a.code.localeCompare(b.code));
  const kubu = rows.find((r) => r.code === KUBU);
  const rank = (r) => (r.code === KUBU ? "—" : `${1 + wards.filter((x) => key(x) > key(r)).length}`);
  const list = [...wards, ...(kubu ? [kubu] : [])];
  return { list, rank, rowClass: (i) => (list[i].code === CHUO ? "is-mark" : list[i].code === KUBU ? "is-ref" : "") };
}
const wardName = (r) => (r.code === KUBU ? "区部（23区計）" : r.area);

export function KurashiPage({ kihon }) {
  const V = kihon.values.filter((v) => v.field === "暮らし");
  const S = kihon.sources;
  const pick = (f) => V.filter(f);
  const getV = (m, cat, area, asOf) => V.find((v) => v.m === m && v.cat === cat && v.area === area && v.as_of === asOf);
  const get = (m, cat, area, asOf) => getV(m, cat, area, asOf)?.v;
  /** その値の出典の表の名前（出典のバルーンと同じ名前。計算した値の材料を書く時に使う） */
  const tbl = (m, cat, area, asOf) => srcName(S, getV(m, cat, area, asOf));
  const RND = "小数第2位を四捨五入";
  const RANK = "表示の値が同じなら同じ順位";
  /** 地域ごとに { code, area, get(cat) } を作る */
  const byArea = (vals) => {
    const codes = [...new Set(vals.map((v) => v.code))];
    return codes.map((code) => {
      const vs = vals.filter((v) => v.code === code);
      return { code, area: vs[0].area, get: (m, cat = "総数") => vs.find((v) => v.m === m && v.cat === cat)?.v };
    });
  };

  // ======================================================== 1. 世帯
  const HH = "一般世帯数";
  const census = (y) => `${y}-10-01`;
  const hhSrc = pick((v) => (v.m === HH || v.m === "一般世帯の1世帯当たり人員") && v.area === "中央区" && /2-10/.test(S[v.s]?.title ?? ""));
  const sizes = [["世帯人員1人", "1人"], ["世帯人員2人", "2人"], ["世帯人員3人", "3人"], ["世帯人員4人", "4人"], ["世帯人員5人以上", "5人以上"]];
  const YRS = [2015, 2020];
  const tot = (y, area = "中央区") => get(HH, "総数", area, census(y));
  const sizeTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "世帯人員" }, ...YRS.map((y) => CalcHead(`${y}年`,
      `下段の割合＝その世帯人員の一般世帯数 ÷ 一般世帯の総数 × 100（いずれも${tbl(HH, "総数", "中央区", census(y))}、${y}年10月1日現在。${RND}）`))],
    rows: [
      ...sizes.map(([cat, label]) => [label, ...YRS.map((y) => cell(get(HH, cat, "中央区", census(y)), tot(y)))]),
      ["一般世帯の総数", ...YRS.map((y) => n(tot(y)))],
      ["1世帯当たり人員", ...YRS.map((y) => `${get("一般世帯の1世帯当たり人員", "総数", "中央区", census(y))?.toFixed(2) ?? "—"}人`)],
    ],
    rowClass: (i) => (i === 5 ? "is-total" : ""),
  });
  const types = [["夫婦のみの世帯", "夫婦のみ"], ["夫婦と子供から成る世帯", "夫婦と子供"], ["男親と子供から成る世帯", "男親と子供"],
    ["女親と子供から成る世帯", "女親と子供"], ["その他の親族世帯", "その他の親族世帯"], ["非親族を含む世帯", "非親族を含む世帯"], ["単独世帯", "単独世帯"]];
  const typeTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "家族類型" }, ...YRS.map((y) => CalcHead(`${y}年`,
      `下段の割合＝その家族類型の一般世帯数 ÷ 一般世帯の総数（家族類型の「不詳」を含む）× 100（いずれも${tbl(HH, "総数", "中央区", census(y))}、${y}年10月1日現在）`))],
    rows: [
      ...types.map(([cat, label]) => [label, ...YRS.map((y) => cell(get(HH, cat, "中央区", census(y)), tot(y)))]),
      ["一般世帯の総数", ...YRS.map((y) => n(tot(y)))],
    ],
    rowClass: (i) => (i === types.length ? "is-total" : ""),
  });

  const kd = pick((v) => v.m === HH && v.as_of === census(2020) && /町丁別報告/.test(v.stat_table ?? S[v.s]?.title ?? ""));
  const kdSrc = pick((v) => v.as_of === census(2020) && v.m === HH && /町丁別報告/.test(S[v.s]?.title ?? "") && (v.code === CHUO || v.code === KUBU));
  const members = [["6歳未満の世帯員のいる世帯", "6歳未満の世帯員のいる世帯"], ["18歳未満の世帯員のいる世帯", "18歳未満の世帯員のいる世帯"],
    ["母子世帯", "母子世帯"], ["父子世帯", "父子世帯"],
    ["65歳以上の世帯員のいる世帯", "65歳以上の世帯員のいる世帯"], ["75歳以上の世帯員のいる世帯", "75歳以上の世帯員のいる世帯"],
    ["65歳以上の単独世帯", "65歳以上の単独世帯"], ["夫65歳以上・妻60歳以上の夫婦のみの世帯", "夫65歳以上・妻60歳以上の夫婦のみの世帯"]];
  const memTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "世帯" }, CalcHead("中央区", `下段の割合＝その世帯の数 ÷ 一般世帯の総数 × 100（区部も同じ。2020年10月1日現在。`
      + `世帯の数は${tbl(HH, "母子世帯", "中央区", census(2020))}・第4表、総数は${tbl(HH, "総数", "中央区", census(2020))}）`), { label: "区部（23区計）" }],
    rows: [
      ...members.map(([cat, label]) => [label, cell(get(HH, cat, "中央区", census(2020)), tot(2020)), cell(get(HH, cat, "区部", census(2020)), tot(2020, "区部"))]),
      ["一般世帯の総数", n(tot(2020)), n(tot(2020, "区部"))],
    ],
    rowClass: (i) => (i === members.length ? "is-total" : ""),
  });

  const w20 = byArea(pick((v) => v.m === HH && v.as_of === census(2020)));
  const wShare = (r, cat) => (r.get(HH, cat) == null ? null : (r.get(HH, cat) / r.get(HH, "総数")) * 100);
  const hhRank = rankWards(w20, (r) => wShare(r, "単独世帯"));
  const hhChart = BarChartH({
    label: "23区の一般世帯に占める単独世帯の割合（2020年10月1日現在）", fmt: (v) => pct(v, 1),
    rows: hhRank.list.map((r) => ({ name: wardName(r), v: wShare(r, "単独世帯"), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const hhWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の単独世帯の割合（単独世帯の列）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      ...[["単独世帯", "単独世帯"], ["18歳未満の世帯員のいる世帯", "18歳未満の世帯員のいる世帯"], ["65歳以上の単独世帯", "65歳以上の単独世帯"]].map(([cat, label]) =>
        CalcHead(label, `割合＝${label}の数 ÷ 一般世帯の総数 × 100（2020年10月1日現在。`
          + (tbl(HH, cat, "中央区", census(2020)) === tbl(HH, "総数", "中央区", census(2020))
            ? `いずれも${tbl(HH, "総数", "中央区", census(2020))}。${RND}）`
            : `${label}の数は${tbl(HH, cat, "中央区", census(2020))}、総数は${tbl(HH, "総数", "中央区", census(2020))}。${RND}）`)))],
    rows: hhRank.list.map((r) => [hhRank.rank(r), esc(wardName(r)), pct(wShare(r, "単独世帯"), 1),
      pct(wShare(r, "18歳未満の世帯員のいる世帯"), 1), pct(wShare(r, "65歳以上の単独世帯"), 1)]),
    rowClass: hhRank.rowClass,
  });
  const s1 = Section({
    id: "setai", title: "世帯",
    body: Head("世帯人員別の一般世帯数", "2015年・2020年の各10月1日現在（国勢調査）", SourcesTip(S, hhSrc)) + sizeTable +
      Head("家族類型別の一般世帯数", "2015年・2020年の各10月1日現在（国勢調査）", SourcesTip(S, hhSrc)) + typeTable +
      Head("子どものいる世帯と高齢者のいる世帯", "2020年10月1日現在（国勢調査）", SourcesTip(S, kdSrc)) + memTable +
      Head("23区の世帯の割合", "2020年10月1日現在（国勢調査）。いずれも一般世帯の総数に占める割合。棒は単独世帯の割合", SourcesTip(S, kd.concat(hhSrc.filter((v) => v.as_of === census(2020)))))
      + hhChart + hhWardTable,
  });

  // ======================================================== 2. 住まい
  const HS = "住宅数";
  const hs = pick((v) => v.m === HS);
  const HY = [2018, 2023];
  const hsGet = (cat, y, area = "中央区") => get(HS, cat, area, `${y}-10-01`);
  const hsTot = (y, area) => hsGet("総数", y, area);
  const hsName = (y) => tbl(HS, "総数", "中央区", `${y}-10-01`);
  const tenure = [["持ち家", "持ち家"], ["借家", "借家"], ["公営の借家", "　公営の借家"], ["都市再生機構・公社の借家", "　都市再生機構・公社の借家"],
    ["民営借家", "　民営借家"], ["給与住宅", "　給与住宅"]];
  const tenureTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "所有の関係" }, ...HY.map((y) => CalcHead(`${y}年`,
      `下段の割合＝その住宅の数 ÷ 住宅の総数 × 100（いずれも${hsName(y)}、${y}年10月1日現在。${RND}）`))],
    rows: [
      ...tenure.map(([cat, label]) => [label, ...HY.map((y) => cell(hsGet(cat, y), hsTot(y)))]),
      [CalcHead("不詳", `不詳＝住宅の総数 − 持ち家の数 − 借家の数（いずれも同じ年の値。${HY.map((y) => `${y}年は${hsName(y)}`).join("、")}）`).labelHtml,
        ...HY.map((y) => cell(hsTot(y) - hsGet("持ち家", y) - hsGet("借家", y), hsTot(y)))],
      ["住宅の総数", ...HY.map((y) => n(hsTot(y)))],
    ],
    rowClass: (i) => (i === tenure.length + 1 ? "is-total" : ""),
  });
  const build = [["一戸建", "一戸建"], ["長屋建", "長屋建"], ["共同住宅", "共同住宅"], ["共同住宅（1〜2階建）", "　1〜2階建"],
    ["共同住宅（3〜5階建）", "　3〜5階建"], ["共同住宅（6〜10階建）", "　6〜10階建"], ["共同住宅（11階建以上）", "　11階建以上"], ["建て方：その他", "その他"]];
  const buildTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "建て方" }, ...HY.map((y) => CalcHead(`${y}年`,
      `下段の割合＝その建て方の住宅の数 ÷ 住宅の総数 × 100（いずれも${hsName(y)}、${y}年10月1日現在。${RND}）`))],
    rows: [
      ...build.map(([cat, label]) => [label, ...HY.map((y) => cell(hsGet(cat, y), hsTot(y)))]),
      ["住宅の総数", ...HY.map((y) => n(hsTot(y)))],
    ],
    rowClass: (i) => (i === build.length ? "is-total" : ""),
  });
  const w23 = byArea(hs.filter((v) => v.as_of === "2023-10-01"));
  const hsShare = (r, cat) => (r.get(HS, cat) / r.get(HS, "総数")) * 100;
  const hsRank = rankWards(w23, (r) => hsShare(r, "共同住宅（11階建以上）"));
  const hsChart = BarChartH({
    label: "23区の住宅に占める11階建以上の共同住宅の割合（2023年10月1日現在）", fmt: (v) => pct(v, 1),
    rows: hsRank.list.map((r) => ({ name: wardName(r), v: hsShare(r, "共同住宅（11階建以上）"), mark: r.code === CHUO, ref: r.code === KUBU })),
  });
  const hsWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の11階建以上の共同住宅の割合（11階建以上の共同住宅の列）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      ...["11階建以上の共同住宅", "持ち家", "民営借家"].map((label) =>
        CalcHead(label, `割合＝${label}の数 ÷ 住宅の総数 × 100（いずれも${hsName(2023)}、2023年10月1日現在。${RND}）`))],
    rows: hsRank.list.map((r) => [hsRank.rank(r), esc(wardName(r)), pct(hsShare(r, "共同住宅（11階建以上）"), 1),
      pct(hsShare(r, "持ち家"), 1), pct(hsShare(r, "民営借家"), 1)]),
    rowClass: hsRank.rowClass,
  });
  const hsChuo = hs.filter((v) => v.area === "中央区");

  const mv = pick((v) => v.m === "人口" && v.as_of === census(2020));
  const mvGet = (cat, area) => mv.find((v) => v.cat === cat && v.area === area)?.v;
  const mvRows = (area) => {
    const total = mvGet("総数", area);
    const toshi = ["5年前の常住地：都内の市部", "5年前の常住地：都内の郡部", "5年前の常住地：都内の島部"].reduce((a, c) => a + (mvGet(c, area) ?? 0), 0);
    const parts = [
      ["5年前の常住地：現住所", mvGet("5年前の常住地：現住所", area)],
      ["5年前の常住地：区内の他の場所", mvGet("5年前の常住地：区内の他の場所", area)],
      ["5年前の常住地：都内の他の区", mvGet("5年前の常住地：都内の他の区", area)],
      ["市町村", toshi],
      ["5年前の常住地：他の道府県", mvGet("5年前の常住地：他の道府県", area)],
      ["5年前の常住地：外国", mvGet("5年前の常住地：外国", area)],
      ["5年前の常住地：不詳", mvGet("5年前の常住地：不詳", area)],
    ];
    const known = parts.reduce((a, [, v]) => a + (v ?? 0), 0);
    return { total, parts: [...parts, ["移動状況の不詳", total - known]] };
  };
  const mvC = mvRows("中央区"), mvK = mvRows("区部");
  const mvName = srcName(S, mv.find((v) => v.cat === "総数" && v.area === "中央区"));
  const mvLabels = ["現住所（5年前と同じ場所）", "区内の他の場所", "都内の他の区",
    CalcHead("都内の市町村", `都内の市町村＝5年前の常住地が都内の市部の人 ＋ 郡部の人 ＋ 島部の人（いずれも${mvName}、2020年10月1日現在）`).labelHtml,
    "他の道府県", "外国", "常住地の区市町村が不詳",
    CalcHead("移動状況の不詳", `移動状況の不詳＝人口 − 上の7行の合計（5年前の常住地が分かる人と区市町村が不詳の人。いずれも${mvName}、2020年10月1日現在）`).labelHtml];
  const mvTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "5年前の常住地" }, CalcHead("中央区", `下段の割合＝その行の人数 ÷ 人口 × 100（区部も同じ。いずれも${mvName}、2020年10月1日現在。${RND}）`), { label: "区部（23区計）" }],
    rows: [
      ...mvLabels.map((label, i) => [label, cell(mvC.parts[i][1], mvC.total), cell(mvK.parts[i][1], mvK.total)]),
      ["人口", n(mvC.total), n(mvK.total)],
    ],
    rowClass: (i) => (i === mvLabels.length ? "is-total" : ""),
  });
  const s2 = Section({
    id: "sumai", title: "住まい",
    body: Head("住宅の所有の関係", "2018年・2023年の各10月1日現在（住宅・土地統計調査。居住世帯のある住宅、標本調査による推定値）", SourcesTip(S, hsChuo)) + tenureTable +
      Head("住宅の建て方", "2018年・2023年の各10月1日現在（住宅・土地統計調査）。共同住宅は建物の階数別", SourcesTip(S, hsChuo)) + buildTable +
      Head("23区の住宅の建て方と所有の関係", "2023年10月1日現在（住宅・土地統計調査）。いずれも住宅の総数に占める割合。棒は11階建以上の共同住宅の割合", SourcesTip(S, hs.filter((v) => v.as_of === "2023-10-01"))) +
      hsChart + hsWardTable +
      Head("5年前に住んでいた場所", "2020年10月1日現在（国勢調査）", SourcesTip(S, mv.filter((v) => v.code === CHUO || v.code === KUBU))) + mvTable,
  });

  // ======================================================== 3. 子育て
  const hoV = pick((v) => /^保育所/.test(v.m) && v.area === "中央区");
  const hoYears = [...new Set(hoV.map((v) => v.year))].sort((a, b) => a - b);
  const ho = (m, cat, y) => hoV.find((v) => v.m === m && v.cat === cat && v.year === y)?.v;
  const hoChart = LineChart({
    label: `中央区の保育所の定員と入所児童数（${hoYears[0]}年〜${hoYears[hoYears.length - 1]}年、各年4月1日現在）`,
    fmt: (v) => `${n(v)}人`,
    series: [
      { name: "定員", color: SERIES[0], pts: hoYears.map((y) => ({ x: y, y: ho("保育所の定員", "総数", y) })) },
      { name: "入所児童数", color: SERIES[1], pts: hoYears.map((y) => ({ x: y, y: ho("保育所の入所児童数", "総数", y) })) },
    ],
  });
  const hoTable = YearTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "年" }, head("保育所数", "保育所型認定こども園を含み、休止中の施設を除きます。下段は公立・私立の内訳です。"),
      { label: "定員" }, head("入所児童数", "1号認定の子どもは定員・入所児童数に含みません。")],
    rows: [...hoYears].reverse().map((y) => [`${y}年`,
      `${n(ho("保育所数", "総数", y))}<div class="cell-note">公立 ${n(ho("保育所数", "公立", y))}・私立 ${n(ho("保育所数", "私立", y))}</div>`,
      n(ho("保育所の定員", "総数", y)), n(ho("保育所の入所児童数", "総数", y))]),
  });

  const sv = pick((v) => v.stat === "都内の保育サービスの状況");
  const svYears = [...new Set(sv.map((v) => v.year))].sort((a, b) => a - b);
  const svc = (m, y, area = "中央区") => sv.find((v) => v.m === m && v.year === y && v.area === area)?.v;
  const svTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年" }, head("就学前児童人口", "各年1月1日現在の住民基本台帳による人口で、外国人を含みません。"),
      head("保育サービス利用児童数", "認可保育所・認証保育所・認定こども園・小規模保育・家庭的保育・事業所内保育・居宅訪問型保育・定期利用保育・区市町村単独の保育施策などの合計です。"),
      head("保育サービス利用率", "出典の表の値です（保育サービス利用児童数÷就学前児童人口）。"), { label: "待機児童数" }],
    rows: [...svYears].reverse().map((y) => [`${y}年`, n(svc("就学前児童人口", y)), n(svc("保育サービス利用児童数", y)),
      pct(svc("保育サービス利用率", y), 1), n(svc("待機児童数", y))]),
  });
  const svLast = svYears[svYears.length - 1];
  const svW = byArea(sv.filter((v) => v.year === svLast));
  const svRank = rankWards(svW, (r) => r.get("保育サービス利用率"));
  const svChart = BarChartH({
    label: `23区の保育サービス利用率（${svLast}年4月1日現在）`, fmt: (v) => pct(v, 1),
    rows: svRank.list.map((r) => ({ name: wardName(r), v: r.get("保育サービス利用率"), mark: r.code === CHUO })),
  });
  const svWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の保育サービス利用率（${srcName(S, sv.find((v) => v.year === svLast && v.m === "保育サービス利用率"))}の値）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      { label: "保育サービス利用率" }, { label: "待機児童数" }, { label: "就学前児童人口" }],
    rows: svRank.list.map((r) => [svRank.rank(r), esc(wardName(r)), pct(r.get("保育サービス利用率"), 1), n(r.get("待機児童数")), n(r.get("就学前児童人口"))]),
    rowClass: svRank.rowClass,
  });

  const gk = pick((v) => /学童クラブ|児童館/.test(v.m));
  const gkG = (m, area) => gk.find((v) => v.m === m && v.area === area)?.v;
  const gkTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "" }, { label: "中央区" }, { label: "区部（23区計）" }],
    rows: [["児童館", "児童館数"], ["学童クラブ", "学童クラブ数"], ["学童クラブの定員", "学童クラブの定員"], ["学童クラブの登録児童数", "学童クラブの登録児童数"]]
      .map(([label, m]) => [label, `${n(gkG(m, "中央区"))}${m.endsWith("数") && !m.endsWith("児童数") ? "か所" : "人"}`,
        `${n(gkG(m, "区部"))}${m.endsWith("数") && !m.endsWith("児童数") ? "か所" : "人"}`]),
  });
  const s3 = Section({
    id: "kosodate", title: "子育て",
    body: Head("保育所の数と定員", `${hoYears[0]}年〜${hoYears[hoYears.length - 1]}年の各4月1日現在`, SourcesTip(S, hoV)) + hoChart + hoTable +
      Head("保育サービスの利用と待機児童", `${svYears[0]}年〜${svLast}年の各4月1日現在`, SourcesTip(S, sv.filter((v) => v.area === "中央区"))) + svTable +
      Head("23区の保育サービス利用率と待機児童数", `${svLast}年4月1日現在。棒は保育サービス利用率`, SourcesTip(S, sv.filter((v) => v.year === svLast))) + svChart + svWardTable +
      Head("児童館と学童クラブ", `${esc(gk[0]?.time ?? "")}`, SourcesTip(S, gk)) + gkTable,
  });

  // ======================================================== 4. 教育
  const sc = pick((v) => v.stat === "学校基本統計");
  const scYears = [...new Set(sc.map((v) => v.year))].sort((a, b) => a - b);
  const sg = (m, cat, y) => sc.find((v) => v.m === m && v.cat === cat && v.year === y)?.v;
  const scChart = LineChart({
    label: `中央区の小学校の児童数と中学校の生徒数（${scYears[0]}年度〜${scYears[scYears.length - 1]}年度、各年5月1日現在）`,
    fmt: (v) => `${n(v)}人`,
    series: [
      { name: "小学校の児童数", color: SERIES[0], pts: scYears.map((y) => ({ x: y, y: sg("小学校の児童数", "国公私立計", y) })) },
      { name: "中学校の生徒数（公立）", color: SERIES[1], pts: scYears.map((y) => ({ x: y, y: sg("中学校の生徒数", "公立", y) })) },
      { name: "中学校の生徒数（私立）", color: SERIES[2], pts: scYears.map((y) => ({ x: y, y: sg("中学校の生徒数", "私立", y) })) },
    ],
  });
  const both = (m, y) => `${n(sg(m, "国公私立計", y))}<div class="cell-note">公立${n(sg(m, "公立", y))}・私立${n(sg(m, "私立", y))}</div>`;
  const scTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "年度" }, head("小学校", "区内の小学校はいずれも公立です（国立・私立はありません）。"), { label: "学級数" }, { label: "児童数" },
      head("中学校", "上段は公立・私立の計、下段は内訳です（区内に国立の中学校はありません）。"), { label: "学級数" }, { label: "生徒数" }],
    rows: [...scYears].reverse().map((y) => [`${y}年度`,
      n(sg("小学校数", "国公私立計", y)), n(sg("小学校の学級数", "国公私立計", y)), n(sg("小学校の児童数", "国公私立計", y)),
      both("中学校数", y), both("中学校の学級数", y), both("中学校の生徒数", y)]),
  });
  const s4 = Section({
    id: "kyoiku", title: "教育",
    body: Head("小学校と中学校", `${scYears[0]}年度〜${scYears[scYears.length - 1]}年度（各年5月1日現在。学校基本統計）。学校数・学級数・児童生徒数は区内にある学校の数`, SourcesTip(S, sc)) +
      scChart + scTable,
  });

  // ======================================================== 5. 高齢と介護
  const kg = pick((v) => v.m === "第1号被保険者数" || v.m === "要介護（要支援）認定者数");
  const kgC = kg.filter((v) => v.area === "中央区");
  const kgYears = [...new Set(kgC.map((v) => v.year))].sort((a, b) => a - b);
  const kv = (m, cat, y, area = "中央区") => kg.find((v) => v.m === m && v.cat === cat && v.year === y && v.area === area)?.v;
  const rate = (y, area) => {
    const a = kv("要介護（要支援）認定者数", "第1号被保険者", y, area), b = kv("第1号被保険者数", "総数", y, area);
    return a == null || !b ? null : (a / b) * 100;
  };
  const fy = (y) => `${y - 1}年度`;   // as_of は翌年1月末
  const kgTable = YearTable({
    mode: "scroll", cls: "t-num",
    columns: [head("年度", "各年度の1月末現在の数です（例：2024年度は2025年1月末現在）。"), head("第1号被保険者", "65歳以上の被保険者です。"),
      { label: "要介護（要支援）認定者（第1号）" }, head("認定者（第2号）", "40〜64歳の被保険者のうち認定を受けた人です。"),
      CalcHead("認定者の割合（第1号）", `認定者の割合＝要介護（要支援）認定者数（第1号）÷ 第1号被保険者数 × 100（いずれも同じ年度の東京都統計年鑑「介護保険被保険者・認定者・受給者の状況」の値。${RND}）`)],
    rows: [...kgYears].reverse().map((y) => [fy(y), n(kv("第1号被保険者数", "総数", y)), n(kv("要介護（要支援）認定者数", "第1号被保険者", y)),
      n(kv("要介護（要支援）認定者数", "第2号被保険者", y)), pct(rate(y, "中央区"), 1)]),
  });
  const kgLast = kgYears[kgYears.length - 1];
  const kgName = srcName(S, kg.find((v) => v.year === kgLast && v.m === "第1号被保険者数"));
  const kgW = byArea(kg.filter((v) => v.year === kgLast)).map((r) => ({ ...r, rate: rate(kgLast, r.area) }));
  const kgRank = rankWards(kgW, (r) => r.rate);
  const kgWardTable = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [CalcHead("順位", `順位＝23区の認定者の割合（第1号）を大きい順に並べた順位（${RANK}）`), { label: "区", cls: "l" },
      CalcHead("認定者の割合（第1号）", `認定者の割合＝要介護（要支援）認定者数（第1号）÷ 第1号被保険者数 × 100（いずれも${kgName}、${kgLast}年1月末現在。${RND}）`),
      { label: "第1号被保険者" }, { label: "認定者（第1号）" }],
    rows: kgRank.list.map((r) => [kgRank.rank(r), esc(wardName(r)), pct(r.rate, 1), n(r.get("第1号被保険者数")),
      n(r.get("要介護（要支援）認定者数", "第1号被保険者"))]),
    rowClass: kgRank.rowClass,
  });
  const s5 = Section({
    id: "korei", title: "高齢と介護",
    body: Head("介護保険の被保険者と要介護（要支援）認定者", `${fy(kgYears[0])}〜${fy(kgLast)}（各年度1月末現在）`, SourcesTip(S, kgC)) + kgTable +
      Head("23区の要介護（要支援）認定者の割合", `${fy(kgLast)}（${kgLast}年1月末現在）`, SourcesTip(S, kg.filter((v) => v.year === kgLast))) + kgWardTable,
  });

  // ======================================================== 6. 外国人住民
  const START = 1995;
  const fr = pick((v) => v.m === "外国人人口");
  const frT = fr.filter((v) => v.cat === "総数" && v.year >= START);
  const frYears = frT.map((v) => v.year).sort((a, b) => a - b);
  const fv = (y, cat = "総数") => fr.find((v) => v.year === y && v.cat === cat)?.v;
  const popV = kihon.values.filter((v) => v.field === "人口" && v.stat === "住民基本台帳による東京都の世帯と人口" && v.area === "中央区"
    && v.m === "人口" && v.age === "全年齢" && v.scope === "総数");
  const pop = (y) => popV.find((v) => v.year === y)?.v;
  const frChart = LineChart({
    label: `中央区の外国人人口の推移（${START}年〜${frYears[frYears.length - 1]}年、各年1月1日現在）`, fmt: (v) => `${n(v)}人`,
    refs: [{ x: 2013, text: "2013年から住民基本台帳" }],
    series: [{ name: "外国人人口", color: SERIES[0], pts: frYears.map((y) => ({ x: y, y: fv(y) })) }],
  });
  const frTable = YearTable({
    mode: "plain", cls: "t-num",
    columns: [{ label: "年" }, head("外国人人口", "2012年までは外国人登録者数、2013年からは住民基本台帳による外国人の数です。"),
      CalcHead("人口に占める割合", `割合＝外国人人口 ÷ 人口（外国人を含む）× 100（いずれも各年1月1日現在。外国人人口は${srcName(S, frT[0])}、人口は${srcName(S, popV[0])}。`
        + `住民基本台帳に外国人が含まれる2013年から。小数第3位を四捨五入）`)],
    rows: [...frYears].reverse().map((y) => [`${y}年`, n(fv(y)), y >= 2013 && pop(y) ? pct((fv(y) / pop(y)) * 100, 2) : "—"]),
  });
  const last = frYears[frYears.length - 1], prev = last - 5;
  const nats = [...new Set(fr.filter((v) => v.year === last && v.cat !== "総数" && v.cat !== "その他").map((v) => v.cat))]
    .sort((a, b) => fv(last, b) - fv(last, a) || a.localeCompare(b, "ja"));
  const natNote = "国籍・地域は出典の表に掲げられたもの（2017年以降の区分）で、中国は台湾を含みません。その他は掲げられた国籍・地域以外の合計です。";
  const natTable = DataTable({
    mode: "plain", cls: "t-num",
    columns: [head("国籍・地域", natNote), CalcHead(`${last}年`,
      `下段の割合＝その国籍・地域の外国人人口 ÷ 外国人人口 × 100（${prev}年も同じ。いずれも${srcName(S, frT[0])}、各年1月1日現在。${RND}）`), { label: `${prev}年` }],
    rows: [...nats, "その他"].map((c) => [esc(c), cell(fv(last, c), fv(last)), cell(fv(prev, c), fv(prev))])
      .concat([["外国人人口", n(fv(last)), n(fv(prev))]]),
    rowClass: (i) => (i === nats.length + 1 ? "is-total" : ""),
  });
  const s6 = Section({
    id: "gaikoku", title: "外国人住民",
    body: Head("外国人人口の推移", "各年1月1日現在", SourcesTip(S, frT.concat(popV.filter((v) => v.year >= 2013)))) + frChart + frTable +
      Head("国籍・地域別の外国人人口", `${last}年・${prev}年の各1月1日現在`, SourcesTip(S, fr.filter((v) => v.year === last || v.year === prev))) +
      natTable,
  });

  const toc = [["setai", "世帯"], ["sumai", "住まい"], ["kosodate", "子育て"], ["kyoiku", "教育"], ["korei", "高齢と介護"], ["gaikoku", "外国人住民"]];
  const intro = `${Breadcrumb("中央区の基本情報", "暮らし")}
<h1 class="page-title">暮らし</h1>
<p class="page-lead">中央区の世帯・住まい・子育て・教育・高齢と介護・外国人住民について、国・東京都・中央区が公表している統計から掲載しています。各表の時点は表ごとに記載しています。出生数は「人口」のページに掲載しています。</p>
<ul class="page-toc">${join(toc, ([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`)}</ul>`;
  return `<main class="wrap kihon">${intro}${s1}${s2}${s3}${s4}${s5}${s6}</main>`;
}
