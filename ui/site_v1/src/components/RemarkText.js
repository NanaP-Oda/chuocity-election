import { esc, join } from "./util.js";
import { UrlLink } from "./SourceLink.js";

/**
 * 質問と答弁の原文（pub.speech_remark）。会議録の文をそのまま、質問と答弁を続けて出す。
 * rem: data/remarks/<人>/<質疑>.json の中身。license: column_license の注記。
 * 会議録はサイトに埋め込まず、区議会の会議録のページへリンクする。
 */
export function RemarkText(rem) {
  const body = join(rem.remarks, (r) => `<div class="remark remark--${r.role === "答弁" || r.role === "再答弁" ? "a" : "q"}">
  <div class="remark__h"><b>${esc(r.speaker)}</b> <span class="muted">${esc(r.role)}${r.remark_no ? `・発言番号 ${esc(r.remark_no)}` : ""}</span></div>
  <div class="remark__t">${esc(r.text)}</div>
</div>`);
  return `${body}
<p class="remark__foot">${UrlLink(rem.minutes_url, "中央区議会の会議録（この箇所）")}</p>`;
}

/**
 * 原文の開閉。中身は開いた時に assets/site.js が読み込んで RemarkText で入れる（ページを軽くするため）。
 * file が無い（会議録がまだ公開されていない）時は、開閉を出さずに一言だけ。
 */
export function RemarkDisclosure(item, summary) {
  if (!item.remarks_file) return `<p class="small muted">会議録が未公開のため、質問と答弁の原文は掲載していません。</p>`;
  return `<details class="more more--tight remarks" data-remarks="${esc(item.remarks_file)}"><summary>${summary}</summary>
<div class="remarks__body"><p class="small muted">読み込み中…</p></div></details>`;
}
