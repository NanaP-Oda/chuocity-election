import { esc, href, join, n, votes, yen, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { MethodLink } from "./MethodLink.js";
import { activityCoverage } from "./ActivityTable.js";
import { TermCount } from "./DerivedBadge.js";

/**
 * 要点の数字（6つ）。どの議員にも同じ6項目を同じ数え方で出す。
 * 並びはページの節の順：前回の選挙の得票（選挙歴）→ 選挙公約 → 一般質問・会派として反対した議案（議会での活動）→ 政務活動費 → 議会の外の活動。
 * 項目名をはっきり／補足は「見出し｜値」で1行ずつ／数字は大きく中央。
 * 各項目: title, period（対象）, value+unit, lines（[見出し, 値HTML]）, foot（出典）, how（詳しい所へのリンク）
 */
export function statsFor(data) {
  const S = (ids) => SourceLink(data.sources, ids);
  const last = data.elections.rows[0];
  const c = last.context || {};
  const q = data.questions;
  const v = data.votes;
  const ex = data.expenses.rows[data.expenses.rows.length - 1];
  const exTile = ex
    ? {
      title: "政務活動費", period: `${ex.label}・支出額${ex.person_inferred ? "（推定）" : ""}${data.expenses.by_faction ? `（${ex.faction}の報告。会派全体の額）` : ""}`,
      value: yen(ex.spent), unit: "円",
      lines: [["交付", `${yen(ex.granted)}円`], ["返還", `${yen(ex.returned)}円`],
        ...(data.expenses.categories[0] ? [[`うち${data.expenses.categories[0]}`, `${yen(ex.items[data.expenses.categories[0]])}円`]] : [])],
      foot: S(ex.source_ids), how: ["#expense", "年度ごとの表へ"],
    }
    : { title: "政務活動費", period: "収支報告書", value: "—", unit: "", lines: [["記録", "未確認"]], foot: "", how: ["#expense", "政務活動費へ"] };
  const a = data.activity;
  const top = (r) => [...r.counts].reduce((x, y) => x + y, 0);
  const kinds = [...a.rows].sort((x, y) => top(y) - top(x)).slice(0, 3);
  // 議会の外の活動の出典（公式サイト・ブログ・X など）を確認できた範囲。「このサイトについて」の表と同じ材料で決める（その他の活動の節と同じ規則：activityCoverage）。
  // すべて未確認なら、0件ではなく「未確認」。一部でも確認できていれば数を出し、確認できた媒体と算出方法へのリンクを添える。0件の時は「確認できた範囲では0件」
  const cv = activityCoverage(data);
  const coverLine = ["確認できた範囲",
    `${cv.unconfirmed ? "すべて未確認" : esc(cv.short)}${MethodLink("method-coverage")}`];
  const activityTile = !cv.unconfirmed
    ? {
      title: "議会の外の活動（暫定）",
      period: a.years.length ? `本人の発信に基づく件数・${a.years[0]}〜${a.years[a.years.length - 1]}年` : "本人の発信に基づく件数",
      value: n(a.total_counted), unit: "件",
      lines: [...(cv.zero ? [["数えた活動", "確認できた範囲（媒体と期間）では0件"]] : kinds.map((k) => [k.kind, `${top(k)}件`])),
        ["数え方", esc(a.rubric.label)], coverLine],
      foot: "", how: ["about.html#method-activity", "数え方へ"],
    }
    : {
      title: "議会の外の活動（暫定）", period: "本人の発信に基づく件数",
      value: "未確認", unit: "",
      lines: [coverLine],
      foot: "", how: ["about.html#method-coverage", "確認できた範囲へ"],
    };
  // 選挙公約：項目の数・議会で取り上げた記録の数は出さない（書き方と数は人によって違い、比べられないため。12/28 B42）
  const pe = data.pledges.elections[0];
  const docName = (id) => { const t = data.sources[id]?.title ?? ""; return ["選挙公報", "マニフェスト", "チラシ"].find((k) => t.includes(k)) ?? data.sources[id]?.short ?? id; };
  const pledgeTile = pe
    ? {
      title: "選挙公約", period: `公約の原文${pe.election === last.election ? "（前回の選挙）" : "（確認できた最新のもの）"}`,
      value: esc(pe.election.replace(/\D/g, "")), unit: "年",
      lines: [
        ["文書", esc([...new Set(pe.docs.map((d) => docName(d.source_id)))].sort((x, y) => (y === "選挙公報") - (x === "選挙公報")).join("、"))],
        ["議会で取り上げた記録", !data.pledges.followups_checked ? "まだ調べていません" : pe.count ? "公約ごとに掲載" : "公約の項目の一覧なし"],
      ],
      foot: S(pe.docs.map((d) => d.source_id).slice(0, 2)), how: ["#pledge", "公約の原文へ"],
    }
    : { title: "選挙公約", period: "選挙公報など", value: "—", unit: "", lines: [["記録", "未確認"]], foot: "", how: ["#pledge", "選挙公約へ"] };
  return [
    {
      title: "前回の選挙の得票", period: `${last.election.replace("E", "")}年 中央区議会議員選挙`,
      value: votes(last.votes), unit: "票",
      lines: [
        ["順位", `${esc(c.candidates)}人中 ${esc(last.rank)}位（${esc(last.result)}）`],
        ["得票率", last.vote_share_pct != null ? `${esc(last.vote_share_pct)}%` : "—"],
        c.lowest_winner_votes ? ["当選者の最低得票数", `${votes(c.lowest_winner_votes)}票`] : null,
      ],
      foot: S(last.source_ids), how: ["#election", "選挙歴へ"],
    },
    pledgeTile,
    {
      title: "一般質問", period: q.items.length ? `本会議・${ymd(q.items[0].date).slice(0, 4)}年から` : "本会議",
      value: q.count, unit: "回",
      lines: [["現在の任期", `${q.count_this_term}回`], ["前の任期", TermCount(q.count_prev_term, "回", q.prev_term)],
        ["委員会での質疑", `${n(data.committee_speeches.count)}件`]],
      foot: "", how: ["#questions", "質問の一覧へ"],
    },
    {
      // 「会派に反した」ではなく「会派として反対した」。何に反対したかを件名で見せる
      title: "会派として反対した議案", period: `本会議の議決 ${n(v.total)}件のうち（導出値）`,
      value: v.opposed.length, unit: "件",
      lines: v.opposed.slice(0, 3).map((o) => [ymd(o.date).slice(0, 4) + "年", esc(o.title)]),
      foot: "", how: ["#opposed", "理由と出典へ"],
    },
    exTile,
    activityTile,
  ];
}

export function StatTiles(data) {
  return `<section id="facts" class="stats" aria-label="要点">${join(statsFor(data), (t) => `
  <div class="stat">
    <div class="stat__title">${esc(t.title)}</div>
    <div class="stat__period">${esc(t.period)}</div>
    <div class="stat__value">${esc(t.value)}<small>${esc(t.unit)}</small></div>
    <dl class="stat__lines">${join(t.lines.filter(Boolean), ([k, val]) =>
      `<div><dt>${esc(k)}</dt><dd>${val}</dd></div>`)}</dl>
    <div class="stat__foot">${t.foot}<a class="stat__how" href="${t.how[0].startsWith("#") ? esc(t.how[0]) : href(t.how[0])}">${esc(t.how[1])}</a></div>
  </div>`)}
</section>`;
}
