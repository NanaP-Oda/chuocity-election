import { esc, href, join, n, ymd, notesList } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { MethodLink } from "./MethodLink.js";

/**
 * 議案への賛否（pub.v_person_vote の display_text をそのまま）。
 * 区議会が公表しているのは会派ごとの賛否なので、ほとんどは「導出値」。根拠を必ず並べて出す。
 */
export function VoteSummary(data) {
  const v = data.votes;
  const S = (ids, o) => SourceLink(data.sources, ids, o);
  // 議案の名前から、その議案の賛否のページへ
  const bill = (r) => `<a href="${href(`gian/${r.decision_id}.html`)}">${esc(r.title)}</a>`;
  // 「導出値：全会一致（出席確認）」→ 導出値 と、何から導いたか
  const derived = (label) => (label.startsWith("導出値")
    ? `導出値<span class="muted">（${esc(label.replace(/^導出値：/, ""))}から）</span>` : esc(label));

  // 内訳（区分 → 根拠ごと）。数は右そろえ
  const rows = [];
  const cls = [];
  for (const b of v.breakdown) {
    const one = b.subs.length === 1 ? b.subs[0] : null;
    rows.push([`<b>${esc(b.label)}</b>`, `<b>${n(b.count)}</b>`, one ? derived(one.basis) : (b.subs.length ? "" : `<span class="muted">—</span>`)]);
    cls.push("is-group");
    if (!one) for (const s of b.subs) {
      rows.push([`<span class="ind">${esc(s.display_text)}</span>`, n(s.count), derived(s.basis)]);
      cls.push("is-sub");
    }
  }
  rows.push(["計", n(v.total), ""]);
  cls.push("is-total");
  const table = DataTable({
    mode: "plain", cls: "t-vote",
    columns: [{ label: "本人の賛否" }, { label: "件数", cls: "r" }, { label: "根拠" }],
    rows, rowClass: (i) => cls[i],
  });

  // 反対した会派は、その議決に反対した会派すべて（議決の記録の記載順・正式名）。1会派1行（会派名は折り返さない）。
  // 反対が2会派以上の時は、反対の理由の頭にどの会派の理由かを添える（理由の文に会派名がもう書いてある時は添えない）
  const against = (o) => o.opposed_by ?? (o.faction ? [o.faction] : []); // 前の形の JSON（faction 1つ）でも描ける
  const whose = (o, r) => (against(o).length > 1 && r.faction && !(r.text ?? "").includes(r.faction) ? `${esc(r.faction)}：` : "");
  const opposed = v.opposed.length ? DataTable({
    columns: [{ label: "議決の日", cls: "nw" }, { label: "議案" }, { label: "結果", cls: "nw" }, { label: "反対した会派", cls: "nw" }, { label: "反対の理由" }],
    rows: v.opposed.map((o) => [
      esc(ymd(o.date)),
      `${bill(o)}<div class="cell-note">${esc(o.session ?? "")}${o.summary ? `・${esc(o.summary)}` : ""}</div><div class="cell-note">議決の記録：${esc(o.vote_text)}${S(o.source_ids.slice(0, 2), {})}</div>`,
      esc(o.result),
      join(against(o), (f) => `<div>${esc(f)}</div>`),
      o.reasons.length
        ? join(o.reasons, (r) => `<div>${whose(o, r)}${r.x_post ? `<span class="muted">本人の X の投稿</span>` : esc(r.text)}${S(r.source_ids)}</div>`)
        : `<span class="muted">理由の記録は現在のところありません</span>`,
    ]),
  }) : `<p class="small">該当する議案はありません。</p>`;

  const special = v.special.length ? DataTable({
    columns: [{ label: "議決の日", cls: "nw" }, { label: "議案" }, { label: "本人の賛否" }, { label: "根拠" }, { label: "出典", cls: "nw" }],
    rows: v.special.map((s) => [esc(ymd(s.date)), `${bill(s)}${s.ballot !== "通常" ? `<div class="cell-note">${esc(s.ballot)}</div>` : ""}`,
      esc(s.display_text), derived(s.basis_label), S(s.source_ids.slice(0, 2))]),
  }) : "";

  const stances = DataTable({
    columns: [{ label: "会期" }, { label: "対象" }, { label: "会派" }, { label: "態度", cls: "nw" }, { label: "会派を代表した議員" }, { label: "出典", cls: "nw" }],
    rows: v.stances.map((s) => [esc(s.session), esc(s.subject), esc(s.faction), esc(s.stance), s.speaker ? `${esc(s.speaker)}${s.is_self ? "（本人）" : ""}` : "—", S(s.source_ids)]),
  });

  const list = Disclosure(`全${n(v.total)}件の一覧を開く`, DataTable({
    cls: "t-sm",
    columns: [{ label: "議決の日", cls: "nw" }, { label: "議案" }, { label: "結果", cls: "nw" }, { label: "本人の賛否" }, { label: "根拠" }],
    rows: v.list.map((r) => [esc(ymd(r.date)), `${bill(r)}<div class="cell-note">${esc(r.session ?? "")}</div>`, esc(r.result), esc(r.display_text),
      `${r.derived ? "導出値" : esc(r.basis_label)}${S(r.source_ids.slice(0, 1), { label: "出典" })}`]),
    rowClass: (i) => (v.list[i].display_text.startsWith("反対") ? "is-mark" : ""),
  }));

  const notes = [
    ...v.unpublished_sessions.map((u) => `${u.name}の議決は、区議会の議決結果のページが未公開のため、掲載していません（${u.checked_on} 時点）。`),
    "同一の議決について、記録（会議録の個人名・本人の申告）と導出値の両方がある場合は、記録を優先して表示しています。",
    "議案の要旨・議決の記録は、中央区議会「本会議の結果」の記載のとおりです。",
  ];

  return `<p class="cap">対象は ${esc(ymd(v.first_date))}〜${esc(ymd(v.last_date))} の本会議の議決 ${n(v.total)}件です。議員個人の賛否は、大半が会派の賛否等から導いた導出値です。${MethodLink("method-votes")}</p>
${table}
<h4 id="opposed">会派として反対した議案（${v.opposed.length}件）</h4>${opposed}
${special ? `<h4>記録・本人の申告による賛否と、欠席・除斥</h4>${special}` : ""}
<h4>予算・決算への会派の態度</h4>${stances}
${list}${notesList(notes)}`;
}
