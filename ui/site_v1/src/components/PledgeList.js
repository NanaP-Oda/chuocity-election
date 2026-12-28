import { esc, href, join, jaDate, ymd, contactHtml } from "./util.js";
import { SourceLink, UrlLink } from "./SourceLink.js";
import { MethodLink } from "./MethodLink.js";
import { Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";
import { Tip } from "./Tip.js";

/**
 * 選挙公約。site.v_pledge_text の原文をそのまま出す。こちらの言葉の要約は作らない・出さない。
 * 語句を足さない・つなぎ直さない。公報の画像・レイアウトは使わない（文章だけ）。
 * 「原文（抜粋）」は「抜粋」と書いて全文の出典へリンク。「出典リンクだけ（削除の申し出）」は原文もタグも出さない。
 * 達成度の判定（pledge_assessment）は、基準を公開するまで出さない。
 *
 * 公約のその後（pub.pledge_review・pledge_followup。12/28 B42）：今の任期の前の選挙（2023年）の公約の項目ごとに、本人が議会で取り上げた記録と状態を添える。
 *  - 土台は全員が選挙公報。公報に無い公約（マニフェストなど）は「ほかの文書の公約」として折りたたむ
 *  - 項目の数・見つかった数・割合は、見出しにも一覧にも出さない。並べ替え・順位も作らない（書き方と数は人によって違い、比べられないため）
 *  - 注は一覧の下に 1 回だけ。長い説明は about の method-pledge
 */
export function PledgeList(data) {
  const p = data.pledges;
  const S = (ids, o) => SourceLink(data.sources, ids, o);
  const docLabel = (sid) => {
    const t = data.sources[sid]?.title ?? "";
    if (t.includes("選挙公報")) return "選挙公報";
    if (t.includes("チラシ")) return "チラシ";
    if (t.includes("マニフェスト")) return "マニフェスト";
    return data.sources[sid]?.short ?? sid;
  };

  const isGazette = (sid) => docLabel(sid) === "選挙公報";

  const textHtml = (t, showLabel) => {
    const label = showLabel ? `<span class="ptext__src">${esc(docLabel(t.source_id))} ${esc(t.locator ?? "")}</span>` : "";
    if (t.text == null) {
      return `<div class="ptext">${label}<span class="muted">削除のお申し出があったため、出典へのリンクのみを掲載しています。</span>${UrlLink(t.url, "出典")}</div>`;
    }
    const ex = t.excerpt ? `<span class="muted">（抜粋）</span>${UrlLink(t.url, "全文の出典")}` : "";
    return `<div class="ptext">${label}${esc(t.text)}${ex}${t.budget_basis ? `<div class="cell-note">予算の内訳（本人の記載）：${esc(t.budget_basis)}</div>` : ""}</div>`;
  };

  // 分野・テーマは本サイトが付けた分類（文書の見出しとは別）。複数は「;」区切りで持ち、画面は「・」でなく「、」で並べる
  const tagList = (s) => (s ? s.split(";").filter(Boolean).join("、") : "");
  const tagsHtml = (i) => {
    const parts = [i.field ? `分野：${esc(tagList(i.field))}` : "", i.theme ? `テーマ：${esc(tagList(i.theme))}` : ""].filter(Boolean);
    return parts.length ? `<div class="cell-note">${parts.join("　")}</div>` : "";
  };

  // つないだ記録 1 件：日付・会議・中身と、同じページの発言の原文（site.js が開く）・会議録のその箇所
  const record = (f) => {
    const src = f.source_label ? S(f.source_ids, { label: f.source_label }) : f.minutes_url ? UrlLink(f.minutes_url, "会議録")
      : (f.decision_id ? `<a class="prec__a" href="${href(`gian/${f.decision_id}.html`)}">議案</a>` : "") + S(f.source_ids);
    return `<li><span class="prec__h">${esc(ymd(f.when))}　${esc(f.kind)}</span>${esc(f.what)}<span class="prec__s">${f.speech_id ? `<a class="prec__a" href="#${esc(f.speech_id)}">発言の原文</a>` : ""}${src}</span></li>`;
  };
  // 見つからない項目：公開の文と、探した範囲・語（バルーン）
  const searched = (r) => (r.keywords ? Tip("探した語", `<span class="tip__title">探した事柄と語</span><span class="tip__row">${esc(r.scope)}</span><span class="tip__row">${esc(r.keywords)}</span>`, { wide: true }) : "");
  const outcome = (i) => (i.followups.length ? `<ul class="prec">${join(i.followups, record)}</ul>` : `<p class="prec__none">${esc(i.review.status_text)}${searched(i.review)}</p>`);

  // 調べた選挙の一覧。1 行＝公約の 1 項目（公報の 1 項目がマニフェストで分かれている時は、公報の 1 項目）
  const reviewedTable = (its, { heading, gazette }) => DataTable({
    cls: "t-pledge2",
    columns: [{ label: "公約（原文）", cls: "txt" }, { label: "議会で取り上げた記録など", cls: "txt" }],
    rows: its.map((i) => {
      const parts = i.parts ?? [i];
      const first = i.texts.filter((t) => !gazette || isGazette(t.source_id));
      const rest = gazette ? parts.flatMap((x) => x.texts).filter((t) => !isGazette(t.source_id)) : [];
      const meta = [heading && i.heading ? `見出し：${esc(i.heading)}` : "", i.deadline ? `期限：${esc(i.deadline)}` : "", i.budget ? `必要予算（本人の記載）：${esc(i.budget)}` : "", i.priority ? `優先度：${esc(i.priority)}` : ""].filter(Boolean).map((x) => `<span>${x}</span>`).join("");
      return [
        join(first, (t) => textHtml(t, false)) +
          join(rest, (t) => `<div class="cell-note">${esc(docLabel(t.source_id))}の記載：${t.text != null ? esc(t.text) : UrlLink(t.url, "出典")}</div>`) +
          (meta ? `<div class="cell-note">${meta}</div>` : "") + tagsHtml(i),
        i.parts ? outcome({ review: { ...i.review, scope: parts.map((x) => x.review.scope).filter(Boolean).join("、") }, followups: parts.flatMap((x) => x.followups) }) : outcome(i),
      ];
    }),
  });

  const docLine = (e) => `<p class="cap">文書：${join([...e.docs].sort((a, b) => isGazette(b.source_id) - isGazette(a.source_id)), (d, k) => `${k ? "、" : ""}${esc(docLabel(d.source_id))}${S([d.source_id], { label: "出典" })}`)}</p>`;
  const prefaceHtml = (e) => join(e.preface, (t) => `<blockquote class="quote">${t.text != null ? `「${esc(t.text)}」` : ""}<cite>${esc(data.sources[t.source_id]?.title ?? "")}${t.excerpt ? "（抜粋）" : ""}${UrlLink(t.url, t.excerpt ? "全文の出典" : "出典")}</cite></blockquote>`);
  const council = (text) => esc(text).replace("「議会での活動」", `「<a href="#council">議会での活動</a>」`);

  // 公約のその後を調べた選挙（2023年）
  const reviewed = (e) => {
    const note = p.review_note;
    // 公約の項目の一覧が無い人（12/19 B20）：記録が無いのではなく、つなぐ項目が無い
    if (!e.count) return `${prefaceHtml(e)}<p>${council(note ?? "公約の項目の一覧はありません。")}</p>`;
    const all = e.groups.flatMap((g) => g.items.map((i) => ({ ...i, heading: [g.major, g.minor].filter((x) => x && x !== "（見出しなし）").join("／") })));
    const main = all.filter((i) => i.review.document === "選挙公報" && !i.review.same_item_as).map((i) => {
      const more = all.filter((x) => x.review.same_item_as === i.id);
      return more.length ? { ...i, parts: [i, ...more] } : i;
    });
    const multi = e.docs.length > 1;
    const others = e.groups.map((g) => ({ g, its: g.items.filter((i) => i.review.document !== "選挙公報") })).filter((x) => x.its.length);
    const otherDocs = [...new Set(e.docs.map((d) => docLabel(d.source_id)).filter((x) => x !== "選挙公報"))].join("・");
    return `${prefaceHtml(e)}${docLine(e)}
<p class="cap">今の任期の会議録などから、本人が議会で取り上げた記録を、公約ごとに選んで載せています。質問や質疑の全部は「<a href="#council">議会での活動</a>」にあります。</p>
${multi ? "<h4>選挙公報の公約</h4>" : ""}${reviewedTable(main, { heading: !multi, gazette: true })}
${others.length ? Disclosure(`ほかの文書の公約<span class="muted">（本人の${esc(otherDocs)}だけにあるもの）</span>`,
    join(others, ({ g, its }) => Disclosure(`${esc(g.major)}${g.minor ? `／${esc(g.minor)}` : ""}`, reviewedTable(its, { heading: false, gazette: false }), { cls: "more--tight" }))) : ""}
<p class="cap pledge-foot">「見つかっていません」は、取り組みが無いという意味ではありません。達成したかどうかの判定ではなく、記録の数で議員を比べることもできません。${MethodLink("method-pledge", "調べ方")}</p>
${note && !others.length ? `<p class="cap">${esc(note)}</p>` : ""}`;
  };

  // 調べていない選挙（前の選挙・現職でない人）：原文だけ
  const election = (e) => {
    if (!e.count) return `${prefaceHtml(e)}<ul class="notes"><li>公約の項目の一覧はありません。</li></ul>`;
    const multiDoc = e.docs.length > 1;
    const hasDeadline = e.groups.some((g) => g.items.some((i) => i.deadline || i.budget || i.priority));
    const groups = join(e.groups, (g) => {
      const cols = [{ label: "番号", cls: "nw" }, { label: "原文" }];
      if (hasDeadline) cols.push({ label: "期限", cls: "nw" }, { label: "必要予算（本人の記載）", cls: "r nw" }, { label: "優先度", cls: "nw" });
      return Disclosure(`${esc(g.major)}${g.minor ? `／${esc(g.minor)}` : ""}`, DataTable({
        cls: "t-pledge",
        columns: cols,
        rows: g.items.map((i) => [
          esc(i.seq),
          join(i.texts, (t) => textHtml(t, multiDoc)) + tagsHtml(i),
          ...(hasDeadline ? [esc(i.deadline ?? "—"), esc(i.budget ?? "—"), esc(i.priority ?? "—")] : []),
        ]),
      }), { cls: "more--tight" });
    });
    return `${prefaceHtml(e)}${docLine(e)}<p class="cap">${p.followups_checked ? "今の任期の記録とは時期が合わないため、議会の記録とはつないでいません。" : "議会で取り上げた記録は、まだ調べていません。"}</p>${groups}`;
  };

  const [latest, ...older] = p.elections;
  // 出典の種類に合わせて書く：選挙公報は候補者ごとの掲載のうち公約の部分を抜粋、本人の文書（マニフェスト・チラシ等）は公約の項目
  const docIds = [...new Set(p.elections.flatMap((e) => e.docs.map((d) => d.source_id)))];
  const own = [...new Set(docIds.filter((sid) => !isGazette(sid)).map(docLabel))];
  const ownText = own.length ? `本人の${own.join("・")}は公約の項目を` : "";
  const capText = docIds.some(isGazette)
    ? (own.length ? `選挙公報は公約の部分を抜粋し、${ownText}、いずれも原文のまま掲載しています。` : "選挙公報の公約の部分を抜粋し、原文のまま掲載しています。")
    : (own.length ? `${ownText}原文のまま掲載しています。` : "原文のまま掲載しています。");
  const yearOf = (e) => esc(e.election.replace(/\D/g, ""));
  const h = (e) => `<h3>${yearOf(e)}年の選挙の公約 <span class="count">${esc(jaDate(e.vote_date))}投票</span></h3>`;
  const tagged = p.elections.some((e) => e.themes_set);
  return `${join([latest, ...older].filter(Boolean), (e) => h(e) + (e.reviewed ? reviewed(e) : election(e)))}
<ul class="notes">
  <li>${esc(capText)}${tagged ? "分野・テーマは、本サイトが付けた分類です。" : ""}</li>
  <li>掲載方法・分野とテーマの誤り・削除のお申し出は、${contactHtml(data.contact)}。</li>
</ul>`;
}
