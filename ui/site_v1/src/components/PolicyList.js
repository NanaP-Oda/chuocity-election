import { esc, join, ymd } from "./util.js";
import { DataTable } from "./DataTable.js";
import { SourceLink } from "./SourceLink.js";
import { Tip } from "./Tip.js";

/**
 * いま公開している政策（pub.published_policy。12/28 B41）。現職の議員のページ・立候補予定者のページ・立候補予定者の一覧で同じ形にする。
 * 本人・政党の公式のページにある政策を、柱ごとに本サイトが短く言い直した文（原文は出典）。前の選挙の時の政策は選挙公約に掲載し、ここには出さない。
 * 立候補しない旨を表明した人は、「見つかっていません」でなくその旨を書く（12/28 B42。表明の出典は、名前のカードと現職の議員の状況の表）。
 * p = { declined, policies: [{heading, text, field, time_kind, time_text, time_basis, item_count, note, source_ids}], check: {result, searched, checked_on, note} }
 */
export const POLICY_NONE = "公開されている政策は見つかっていません";
export const POLICY_DECLINED = "2027年の選挙に立候補しない旨を、本人が表明しています";
export const POLICY_OLD = "新しい政策は見つかっていません。公式のページにあるのは、前の選挙の時の政策です";

const NOT2027 = "2027年の選挙に向けた物とは書かれていません";
/** 時期の1行。根拠はバルーン */
export function policyTime(p) {
  const x = p.policies[0];
  if (!x) return "";
  const t = x.time_kind === "2027年の選挙に触れている" ? `2027年の選挙に触れたページ${x.time_text ? `（${x.time_text}）` : ""}`
    : x.time_kind === "2026年の物" ? `${x.time_text}（${NOT2027}）`
      : `記載なし${x.time_text ? `（${x.time_text}）` : ""}`;
  const basis = [...new Set(p.policies.map((y) => y.time_basis).filter(Boolean))];
  return `時期：${esc(t)}${Tip("根拠", `<span class="tip__title">時期の根拠</span>${join(basis, (b) => `<span class="tip__row">${esc(b)}</span>`)}`, { wide: true })}`;
}
/** 見つからない時の1行。探した所はバルーン */
export function policyNone(p) {
  const c = p.check;
  const text = p.declined ? POLICY_DECLINED : c?.result === "前の選挙の時の物だけ" ? POLICY_OLD : POLICY_NONE;
  return `${text}。${c ? Tip("探した所", `<span class="tip__title">探した所（${esc(ymd(c.checked_on))} 確認）</span><span class="tip__row">${esc(c.searched)}</span>${c.note ? `<span class="tip__row">${esc(c.note)}</span>` : ""}`, { wide: true }) : ""}`;
}

export function PolicyList(data) {
  const p = data.election2027;
  if (!p.policies.length) return `<p>${policyNone(p)}</p>`;
  return `<p class="cap">${policyTime(p)}</p>` + DataTable({
    cls: "t-sm",
    columns: [{ label: "政策", cls: "txt" }, { label: "内容（本サイトによる言い直し）", cls: "txt" }, { label: "出典", cls: "nw" }],
    rows: p.policies.map((x) => [
      esc(x.heading),
      `${esc(x.text)}${x.field ? `<div class="cell-note">分野：${esc(x.field.split(";").join("、"))}</div>` : ""}${x.note ? `<div class="cell-note">${esc(x.note)}</div>` : ""}`,
      SourceLink(data.sources, x.source_ids),
    ]),
  });
}
