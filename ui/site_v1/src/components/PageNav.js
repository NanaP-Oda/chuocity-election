import { esc, join } from "./util.js";

export const PAGE_SECTIONS = [
  // PersonPage の節の並び・名前と同じ
  ["facts", "要点"], ["who", "基本情報"], ["election", "選挙歴"], ["pledge", "選挙公約"], ["council", "議会での活動"],
  ["expense", "政務活動費"], ["outside", "その他の活動"], ["unknown", "未確認事項"], ["sources", "出典"], ["corrections", "訂正"],
];

/**
 * ページ内の目次（上に貼りつく。スマホでは横にスクロール）。押せることが伝わるよう、枠つきのボタンの形にする。
 * 今見ている節は assets/site.js が is-active を付けて色を変える。
 * 左のメニュー（ページの間を動く）と役割を分け、節はここだけに出す（スマホでは左のメニューが引き出しにしまわれるため）。
 */
export function PageNav(sections = PAGE_SECTIONS) {
  return `<nav class="pagenav" aria-label="ページ内の目次"><div class="pagenav__in">${join(sections, ([id, label]) => `<a href="#${esc(id)}">${esc(label)}</a>`)}</div></nav>`;
}
