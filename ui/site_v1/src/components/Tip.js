import { esc } from "./util.js";
import { SourceLink } from "./SourceLink.js";

/**
 * 根拠・出典のバルーン（出典の情報が本文に出張らないように）。
 * 本文には小さな印だけを置き、中身（根拠の文・出典のリンク）はバルーンにしまう。
 * PC：ホバー・キーボードのフォーカスで開く。スマホ：タップで開閉、外をタップ・Esc で閉じる（assets/site.js の wireTips）。
 * @param {string} label   印の文字（例「根拠」）
 * @param {string} bodyHtml バルーンの中身（エスケープ済みの HTML）
 * @param {{wide?: boolean}} [opts]  wide：中身が長い時に幅を広げる
 */
export function Tip(label, bodyHtml, { wide = false } = {}) {
  return `<span class="tip${wide ? " tip--wide" : ""}"><button type="button" class="tip__btn" aria-expanded="false">${esc(label)}</button>` +
    `<span class="tip__body" role="tooltip">${bodyHtml}</span></span>`;
}

/** 文の中の出典 ID（S＋6桁）を、出典のリンクに置き換える。ほかの文字はエスケープする */
export function linkSourceIds(sources, text) {
  return String(text ?? "").split(/(S\d{6})/).map((part) =>
    (/^S\d{6}$/.test(part) && sources[part] ? SourceLink(sources, [part]) : esc(part))).join("");
}
