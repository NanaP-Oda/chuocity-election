import { esc, join, n, ymd } from "./util.js";
import { Disclosure } from "./Section.js";

/**
 * 委員会での質疑（本会議の一般質問のほか）。年ごとに閉じておき、1行を開くと質問と答弁の原文を読み込む。
 * 1行 = 日付・会議・種類・文字数。原文は会議録のまま。
 */
export function CommitteeSpeechList(data) {
  const c = data.committee_speeches;
  if (!c.items.length) return `<p class="small">記録はありません。</p>`;
  const byYear = {};
  for (const it of c.items) (byYear[it.date.slice(0, 4)] ||= []).push(it);
  const row = (it) => `<details class="srow remarks" id="${esc(it.id)}" data-remarks="${esc(it.remarks_file ?? "")}">
  <summary><span class="srow__d">${esc(ymd(it.date))}</span><span class="srow__m">${esc(it.meeting.replace(/\(.*\)$/, ""))}</span><span class="srow__k">${esc(it.kind)}</span><span class="srow__n">${n(it.n_chars)}字</span></summary>
  <div class="remarks__body"><p class="small muted">読み込み中…</p></div>
</details>`;
  const kinds = Object.entries(c.by_kind).map(([k, v]) => `${esc(k)} ${v}件`).join("・");
  return `<p class="cap">委員会（予算・決算特別委員会を含む）での発言です。${c.count}件（${kinds}）。各行を開くと、質問と答弁の原文を表示します。</p>
${join(Object.keys(byYear).sort().reverse(), (y) => Disclosure(`${esc(y)}年 <span class="muted">${byYear[y].length}件</span>`,
    `<div class="srows">${join(byYear[y], row)}</div>`, { cls: "more--tight" }))}`;
}

