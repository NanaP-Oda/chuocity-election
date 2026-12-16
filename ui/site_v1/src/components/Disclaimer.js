import { esc, href, join } from "./util.js";

/**
 * お断り（運営者の文）。「このサイトについて」と、最初に開いた時のモーダルの両方がここから出す（文言を1か所に）。
 * 文を変える時はここだけを変える。
 */
export const DISCLAIMER_TITLE = "ご利用にあたって";

export const DISCLAIMER_LEAD = [
  "本サイトは、2027年4月執行予定の中央区長選挙・中央区議会議員選挙に向けて、中央区在住の運営者が投票先を判断するため AI で収集した公開情報を掲載するものです。",
];

export const DISCLAIMER_ITEMS = [
  "情報は収集中であり、順次更新します。立候補予定者の情報も、判明次第掲載します。",
  "AI による収集のため、個々の内容は検証していません。誤りは判明次第、またはご指摘を受け次第、訂正します。",
  "掲載にあたり、議員本人の許諾・確認は得ていません。",
  "本サイトは個人が運営する非公式のサイトであり、中央区・中央区議会および議員本人とは関係がありません。",
  "本サイトは、特定の候補者・政党の支援を目的とするものではありません。ただし、運営者は X・note 等で特定の候補者を支援することがあります。",
  "運営者は、チームみらいのレギュラー党員です。",
];

/** 本文（段落＋素の箇条書き） */
export const DisclaimerBody = () =>
  join(DISCLAIMER_LEAD, (t) => `<p>${esc(t)}</p>`) + `<ul>${join(DISCLAIMER_ITEMS, (t) => `<li>${esc(t)}</li>`)}</ul>`;

/**
 * 最初に開いた時のモーダル（<dialog>）。JS が無い時は出ない（本文はふつうに読める）。
 * 開く・閉じる・「今後表示しない」の保存は assets/site.js（localStorage だけ。このモーダルは Cookie を使わず、外へも送らない。
 * サイト全体のアクセス解析〈GA4。測定 ID がある時だけ〉は Layout.js・ga.js で、about の「アクセス解析」に書く）。
 * <dialog> の showModal() で、フォーカスはモーダルの中に入り、Esc で閉じられる。
 */
export function DisclaimerModal() {
  return `<dialog class="modal" id="notice" aria-labelledby="notice-h">
  <h2 id="notice-h" class="modal__h">${esc(DISCLAIMER_TITLE)}</h2>
  <div class="modal__body">${DisclaimerBody()}</div>
  <p class="modal__more"><a href="${href("about.html")}">このサイトについて</a></p>
  <form method="dialog" class="modal__foot">
    <label class="modal__check"><input type="checkbox" id="notice-hide"> 今後このメッセージを表示しない</label>
    <button type="submit" class="modal__ok" value="ok" autofocus>OK</button>
  </form>
</dialog>`;
}
