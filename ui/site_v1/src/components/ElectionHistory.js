import { esc, join, jaDate, votes, ymd, notesList } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { DerivedBadge } from "./DerivedBadge.js";
import { DataTable } from "./DataTable.js";

/** 選挙の記録（本人の結果＋その選挙全体の数字）。得票は右そろえ */
export function ElectionHistory(data) {
  const el = data.elections;
  const S = (ids) => SourceLink(data.sources, ids);
  const mine = DataTable({
    mode: "scroll",
    columns: [{ label: "選挙", cls: "nw" }, { label: "届出の党派" }, { label: "新・現", cls: "nw" }, { label: "年齢", cls: "r" }, { label: "得票", cls: "r" },
      { label: "得票率", cls: "r" }, { label: "順位", cls: "r" }, { label: "結果", cls: "nw" }, { label: "出典", cls: "nw" }],
    rows: el.rows.map((r) => [
      `${esc(ymd(r.vote_date))}<div class="cell-note">区議選</div>`,
      `${esc(r.filed_party ?? "—")}${join(r.endorsements, (e) => `<div class="cell-note">${esc(e.kind)}：${esc(e.by)}${S(e.source_ids)}</div>`)}`,
      esc(r.incumbency), esc(r.age), `<b>${votes(r.votes)}</b>`,
      `${esc(r.vote_share_pct)}%${r.vote_share_derived ? DerivedBadge("derived") : ""}`,
      `${esc(r.rank)}位`, esc(r.result), S(r.source_ids),
    ]),
  });
  const whole = `<h4>選挙全体の結果</h4>` + DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "選挙", cls: "l" }, { label: "定数" }, { label: "候補者" }, { label: "投票率" }, { label: "当選者の最低得票数" }, { label: "次点" }, { label: "出典", cls: "l" }],
    rows: el.rows.map((r) => [`${esc(r.election.replace("E", ""))}年`, esc(r.context.seats), `${esc(r.context.candidates)}人`, `${esc(r.context.turnout_pct)}%`,
      `${votes(r.context.lowest_winner_votes)}票`, `${votes(r.context.runner_up_votes)}票`, S(r.context.source_ids)]),
  });
  const notes = [
    ...(el.rows.some((r) => !Number.isInteger(r.votes)) ? ["得票の小数は按分票（同じ姓の候補者がいる場合等に、いずれの候補者への投票か特定できない票を按分したもの）です。"] : []),
    ...(el.rows.some((r) => r.vote_share_derived) ? ["「導出値」の得票率は、公式の記載が無いため、得票率＝本人の得票数 ÷ その選挙の全候補者の得票数の合計 × 100 で計算したものです（得票数は出典の選挙結果の値）。"] : []),
    ...(el.next ? [`次回の区議会議員選挙は、${jaDate(el.next.notice_date)}告示・${jaDate(el.next.vote_date)}投票です（${el.next.status}）。`] : []),
  ];
  return mine + whole + notesList(notes);
}
