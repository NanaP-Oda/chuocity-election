import { esc, jaDate } from "./util.js";
import { Tip } from "./Tip.js";

const KINDS = {
  derived: ["導出値", "公式記録そのものではなく、公式記録から算出・推定した値です。"],
  self: ["本人の申告", "本人が記載した内容です。公式記録ではありません。"],
  est: ["推定", "日付等の一部を推定しています。"],
  prov: ["暫定", "本サイト独自の暫定の基準による値です。"],
  pending: ["基準を作成中", "評価の基準を作成・公開した後に判定します。"],
};

/**
 * 値の性質を示す一言。札（枠つき）にせず、かっこ書きの素の文字で出す。
 * kind: derived | self | est | prov | pending
 */
export function DerivedBadge(kind = "derived") {
  const [label, title] = KINDS[kind] || [kind, ""];
  return `<span class="tag" title="${esc(title)}">（${esc(label)}）</span>`;
}

/**
 * 任期ごとの数。その任期に在職していない時は 0 ではなく「—」と、意味のバルーン（運営者 12/11 21:52）。
 * count が null ＝ 在職していない（person_json.py の prev_term.served）。term は {from, to}
 */
export function TermCount(count, unit, term) {
  if (count != null) return `${esc(count)}${esc(unit)}`;
  const span = term ? `（${esc(jaDate(term.from))}〜${esc(jaDate(term.to))}）` : "";
  return `—${Tip("在職なし", `<span class="tip__title">「—」の意味</span>この任期${span}には区議会議員として在職していないため、件数を「—」と表示しています（0件とは区別しています）。`)}`;
}

/** 無い値の表示。推測で埋めない */
export const Unknown = (text = "未確認") => `<span class="unk">${esc(text)}</span>`;
