import { esc, jaDate, join, n, ymd } from "./util.js";
import { SourceLink, UrlLink } from "./SourceLink.js";
import { RemarkDisclosure } from "./RemarkText.js";
import { TermCount } from "./DerivedBadge.js";

/**
 * 本会議の一般質問・代表質問。質問項目は区議会の「本会議の結果」の「主な質問項目」（結果が未掲載の会期は「質問事項一覧」）の文言のまま。
 * 数え方の注は議会での活動の中の1か所（PersonPage の SpeechCountNote）。質問と答弁の原文は、開くと読み込む（長いので）。著作権の扱いは「このサイトについて」に書き、画面の各所には出さない。
 * data.past は、今の議員でない人（立候補予定者のページ。12/29 B45）：今の任期の数を出さない。
 */
export function QuestionList(data) {
  const q = data.questions;
  // 出典の名前は資料の題で出し分ける。会議録・要旨のリンク（その箇所）と重なる物は出さない
  const LABELS = [["質問事項", "質問事項一覧"], ["本会議の結果", "本会議の結果"], ["議会運営委員会", "議会運営委員会の会議録"], ["会議録", "会議録"]];
  const labelOf = (id) => {
    const t = data.sources[id]?.title ?? "";
    return LABELS.find(([k]) => t.includes(k))?.[1] ?? data.sources[id]?.short ?? id;
  };
  const srcs = (it) => join(it.source_ids.filter((id) => !(it.minutes_url && labelOf(id) === "会議録") && !(it.summary_url && data.sources[id]?.url === it.summary_url) && data.sources[id]?.url !== it.newsletter?.url), (id) => SourceLink(data.sources, [id], { label: labelOf(id) }));
  const item = (it) => `
  <li class="qlist__item" id="${esc(it.id)}">
    <div class="qlist__h"><span class="qlist__date">${esc(ymd(it.date))}</span>
      <span>${esc(it.meeting)}${it.kind === "代表質問" ? "　代表質問" : ""}</span>
      <span class="muted small">${it.order != null ? `${esc(it.order)}番目` : ""}${it.org_label ? `${it.order != null ? "・" : ""}当時の会派「${esc(it.org_label)}」` : ""}</span></div>
    ${it.topics.length ? `<ol class="qlist__topics">${join(it.topics, (t) => `<li>${esc(t)}</li>`)}</ol>` : `<p class="small muted">質問項目は記録していません。</p>`}
    <div class="qlist__src">${UrlLink(it.minutes_url, "会議録")}${UrlLink(it.summary_url, "質問と答弁の要旨（区議会）")}${it.newsletter ? UrlLink(it.newsletter.url, `区議会だより 第${it.newsletter.number}号`) : ""}${srcs(it)}</div>
    ${it.minutes_checked_on ? `<p class="small muted">会議録は区議会のサイトに未掲載です（${esc(jaDate(it.minutes_checked_on))}時点）。</p>` : RemarkDisclosure(it, `質問と答弁の原文を開く <span class="muted">（${n(it.n_remarks)}発言・${n(it.n_chars)}字）</span>`)}
  </li>`;
  const items = [...q.items].reverse(); // 新しい順
  return `<p class="cap">本会議での一般質問・代表質問です。${q.count}回（${data.past ? "前の任期" : `現在の任期 ${q.count_this_term}回・前の任期 ${TermCount(q.count_prev_term, "回", q.prev_term)}`}）。</p>
<ul class="qlist">${join(items, item)}</ul>`;
}
