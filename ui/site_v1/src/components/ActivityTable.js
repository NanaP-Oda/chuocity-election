import { esc, join, n, ymd } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";
import { MethodLink } from "./MethodLink.js";

const jaYm = (d) => (d ? `${Number(d.slice(0, 4))}年${Number(d.slice(5, 7))}月` : "");

/** 数え方の本文（マークダウンの # 見出し・## 小見出し・- 箇条書き・段落だけ）を HTML に。文字は必ずエスケープ */
export function rubricHtml(lines, { skip = [] } = {}) {
  const out = [];
  let list = null;
  let skipping = false;
  const flush = () => { if (list) { out.push(`<ul>${list.join("")}</ul>`); list = null; } };
  for (const l of lines) {
    if (/^#\s/.test(l)) { flush(); continue; } // 題は開閉の見出しに出すので本文では省く
    if (/^##\s/.test(l)) {
      flush();
      const h = l.replace(/^##\s+/, "");
      skipping = skip.includes(h);
      if (!skipping) out.push(`<h5>${esc(h)}</h5>`);
      continue;
    }
    if (skipping) continue;
    if (/^-\s/.test(l)) { (list ||= []).push(`<li>${esc(l.replace(/^-\s+/, ""))}</li>`); continue; }
    flush(); out.push(`<p>${esc(l)}</p>`);
  }
  flush();
  return `<div class="rubric-body">${out.join("")}</div>`;
}

/**
 * 議会の外の活動の出典を確認できた範囲（「このサイトについて」の表と同じ材料。render が data.coverage に入れる）。
 * 要点のカード（StatTiles）とその他の活動の節（ActivityTable）は、これで同じ規則にする：
 *   unconfirmed：出典がすべて未確認 → どちらも「未確認」
 *   zero：一部でも確認できていて、数えた活動が0件 → どちらも「確認できた範囲では0件」（範囲と算出方法へのリンクを添える）
 * short は媒体だけ（カード用）、long は媒体と期間（節の文用）。
 */
export function activityCoverage(data) {
  const cov = data.coverage || { cols: [], spans: {} };
  const media = cov.cols.filter(([k]) => (cov.spans[k] || []).length).map(([k, label]) => ({ label, spans: cov.spans[k] }));
  return {
    unconfirmed: !media.length,
    zero: media.length > 0 && !data.activity.total_counted,
    short: media.map((m) => `${m.label}${m.spans.some((x) => x.partial) ? "（一部）" : ""}`).join("・"),
    long: media.map((m) => `${m.label}（${m.spans.map((x) => `${jaYm(x.from)}〜${jaYm(x.to)}${x.partial ? "・一部" : ""}`).join("、")}）`).join("・"),
  };
}

/**
 * 議会の外の活動の件数（種別 × 年）。今の判定は「暫定」。数え方の本文と出典を確認できた範囲は「このサイトについて」に置き、ここにはリンクだけ。
 * X が出典の活動は、こちらの事実（日付・種類・名前）・要約・判定の理由と、投稿へのリンクだけ。投稿の本文は出さない。
 * 要約（it.summary）は題の下に素の文字で出す（題の繰り返しだけの物・無い物は person_json.py で落としてある）。
 */
export function ActivityTable(data) {
  const a = data.activity;
  const cv = activityCoverage(data);
  if (cv.unconfirmed) {
    return `<p class="small">議会の外の活動は未確認です（出典とする本人の発信を、現在のところ確認していません）。${MethodLink("method-coverage", "出典を確認できた範囲")}</p>`;
  }
  const notice = `<p class="cap">暫定の件数です（数え方：${esc(a.rubric.label)}）。${MethodLink("method-activity")}</p>`;
  const zeroLine = cv.zero
    ? `<p>確認できた範囲（${esc(cv.long)}）では、数えた活動は0件です。${MethodLink("method-coverage", "出典を確認できた範囲")}</p>`
    : "";
  if (!a.total_judged) return `${notice}${zeroLine}`;
  const S = (ids) => SourceLink(data.sources, ids);
  const cell = (x) => (x ? n(x) : `<span class="z">0</span>`);
  const sum = (arr) => arr.reduce((x, y) => x + y, 0);
  const totals = a.years.map((_, i) => sum(a.rows.map((r) => r.counts[i])));


  const table = DataTable({
    mode: "scroll", cls: "t-num",
    columns: [{ label: "種類", cls: "l" }, ...a.years.map((y) => ({ label: `${y}年` })), { label: "計" }],
    rows: [
      ...a.rows.map((r) => [esc(r.kind), ...r.counts.map(cell), `<b>${n(sum(r.counts))}</b>`]),
      ["計（数えたもの）", ...totals.map(n), n(sum(totals))],
    ],
    rowClass: (i) => (i === a.rows.length ? "is-total" : ""),
  });

  const verdicts = DataTable({
    mode: "scroll", cls: "t-num t-sm",
    columns: [{ label: "判定", cls: "l" }, ...a.years.map((y) => ({ label: `${y}年` })), { label: "計" }],
    rows: a.verdict_rows.map((r) => [esc(r.verdict), ...r.counts.map(cell), n(sum(r.counts))]),
  });



  const itemRow = (it, withVerdict) => [
    esc(ymd(it.date)), esc(it.kind),
    `${esc(it.title)}${!withVerdict && it.reason ? Tip("理由", `<span class="tip__title">判定の理由</span>${esc(it.reason)}`) : ""}${it.place ? `<div class="cell-note">${esc(it.place)}</div>` : ""}${it.summary ? `<div class="act-sum">${esc(it.summary)}</div>` : ""}`,
    ...(withVerdict ? [`${esc(it.verdict)}${it.reason ? Tip("理由", `<span class="tip__title">判定の理由</span>${esc(it.reason)}`) : ""}`] : []),
    `${S(it.source_ids)}${it.more_sources ? `<span class="muted small"> ほか${it.more_sources}件</span>` : ""}`,
  ];
  const counted = Disclosure(`数えた活動の一覧（${n(a.items_counted.length)}件）`, DataTable({
    cls: "t-sm",
    columns: [{ label: "日付", cls: "nw" }, { label: "種類" }, { label: "活動" }, { label: "出典" }],
    rows: a.items_counted.map((it) => itemRow(it, false)),
  }));
  const other = Disclosure(`数えなかった・判定を保留した活動の一覧（${n(a.items_other.length)}件）`, DataTable({
    cls: "t-sm",
    columns: [{ label: "日付", cls: "nw" }, { label: "種類" }, { label: "活動" }, { label: "判定", cls: "nw" }, { label: "出典" }],
    rows: a.items_other.map((it) => itemRow(it, true)),
  }));

  return `${notice}${zeroLine}
<h3>数えた活動の件数 <span class="count">${n(a.total_counted)}件（暫定）</span></h3>${table}
<h4>判定ごとの件数</h4>${verdicts}
${counted}${other}`;
}
