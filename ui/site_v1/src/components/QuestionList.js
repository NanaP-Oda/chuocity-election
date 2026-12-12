import { esc, join, n, ymd } from "./util.js";
import { SourceLink, UrlLink } from "./SourceLink.js";
import { RemarkDisclosure } from "./RemarkText.js";
import { TermCount } from "./DerivedBadge.js";

/**
 * 本会議の一般質問。質問項目は区議会の「質問事項一覧」の文言のまま。
 * 数え方の注は議会での活動の中の1か所（PersonPage の SpeechCountNote）。質問と答弁の原文は、開くと読み込む（長いので）。著作権の扱いは「このサイトについて」に書き、画面の各所には出さない。
 */
export function QuestionList(data) {
  const q = data.questions;
  const item = (it) => `
  <li class="qlist__item">
    <div class="qlist__h"><span class="qlist__date">${esc(ymd(it.date))}</span>
      <span>${esc(it.meeting)}</span>
      <span class="muted small">${it.order != null ? `${esc(it.order)}番目` : ""}${it.org_label ? `${it.order != null ? "・" : ""}当時の会派「${esc(it.org_label)}」` : ""}</span></div>
    ${it.topics.length ? `<ol class="qlist__topics">${join(it.topics, (t) => `<li>${esc(t)}</li>`)}</ol>` : `<p class="small muted">質問項目は記録していません。</p>`}
    <div class="qlist__src">${UrlLink(it.minutes_url, "会議録")}${UrlLink(it.summary_url, "質問と答弁の要旨（区議会）")}${SourceLink(data.sources, it.source_ids.slice(0, 1), { label: "質問事項一覧" })}</div>
    ${RemarkDisclosure(it, `質問と答弁の原文を開く <span class="muted">（${n(it.n_remarks)}発言・${n(it.n_chars)}字）</span>`)}
  </li>`;
  const items = [...q.items].reverse(); // 新しい順
  return `<p class="cap">本会議での一般質問です。${q.count}回（現在の任期 ${q.count_this_term}回・前の任期 ${TermCount(q.count_prev_term, "回", q.prev_term)}）。</p>
<ul class="qlist">${join(items, item)}</ul>`;
}
