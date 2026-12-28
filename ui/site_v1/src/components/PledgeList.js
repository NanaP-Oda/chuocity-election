import { esc, join, n, ymd, contactHtml } from "./util.js";
import { SourceLink, UrlLink } from "./SourceLink.js";
import { Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";

/**
 * 選挙公約。site.v_pledge_text の原文をそのまま出す。こちらの言葉の要約は作らない・出さない。
 * 語句を足さない・つなぎ直さない。公報の画像・レイアウトは使わない（文章だけ）。
 * 「原文（抜粋）」は「抜粋」と書いて全文の出典へリンク。「出典リンクだけ（削除の申し出）」は原文もタグも出さない。
 * 達成度の判定（pledge_assessment）は、基準を公開するまで出さない。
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

  const followups = (fs) => (fs.length
    ? `<div class="pfu"><div class="pfu__h">関連する公開情報（判定ではありません）</div>${join(fs, (f) => `<div>${esc(ymd(f.when))}　${esc(f.kind)}　${esc(f.what)}${S(f.source_ids)}</div>`)}</div>` : "");

  const election = (e) => {
    const multiDoc = e.docs.length > 1;
    const hasDeadline = e.groups.some((g) => g.items.some((i) => i.deadline || i.budget || i.priority));
    const preface = join(e.preface, (t) => `<blockquote class="quote">${t.text != null ? `「${esc(t.text)}」` : ""}<cite>${esc(data.sources[t.source_id]?.title ?? "")}${t.excerpt ? "（抜粋）" : ""}${UrlLink(t.url, t.excerpt ? "全文の出典" : "出典")}</cite></blockquote>`);
    const docs = DataTable({
      columns: [{ label: "文書" }, { label: "項目数", cls: "r" }, { label: "出典", cls: "nw" }],
      rows: e.docs.map((d) => [esc(d.title), `${n(d.items)}項目`, S([d.source_id])]),
    });
    const groups = join(e.groups, (g) => {
      const nfu = g.items.filter((i) => i.followups.length).length;
      const title = `${esc(g.major)}${g.minor ? `／${esc(g.minor)}` : ""}<span class="muted">　${g.items.length}項目${nfu ? `・関連する公開情報 ${nfu}項目` : ""}</span>`;
      const cols = [{ label: "番号", cls: "nw" }, { label: "原文" }];
      if (hasDeadline) cols.push({ label: "期限", cls: "nw" }, { label: "必要予算（本人の記載）", cls: "r nw" }, { label: "優先度", cls: "nw" });
      return Disclosure(title, DataTable({
        cls: "t-pledge",
        columns: cols,
        rows: g.items.map((i) => [
          esc(i.seq),
          join(i.texts, (t) => textHtml(t, multiDoc)) + tagsHtml(i) + followups(i.followups),
          ...(hasDeadline ? [esc(i.deadline ?? "—"), esc(i.budget ?? "—"), esc(i.priority ?? "—")] : []),
        ]),
      }), { cls: "more--tight" });
    });
    // 公約の項目が無く前文だけの選挙（12/19 B20）は、文書と項目の表を出さない
    if (!e.count) return `${preface}<ul class="notes"><li>公約の項目の一覧はありません。</li></ul>`;
    const notes = [
      `${e.count}項目。${e.with_followups ? `関連する公開情報があるのは${e.with_followups}項目です。関連する公開情報が無い項目は、未調査であるか、該当する情報を確認できなかったものであり、取り組みが無いことを意味するものではありません。` : p.followups_checked === false ? "関連する公開情報（議会での発言・区の発表など）は、まだ調べていません。" : ""}`,
      e.themes_set ? "項目のまとまりは文書の見出しのとおりです。分野・テーマは、本サイトが項目の原文をもとに付与した分類です。" : "分野・テーマの分類は現在のところ付与していません。",
    ].filter(Boolean);
    return `${preface}<h4>文書</h4>${docs}<h4>項目（文書の見出しごと）</h4>${groups}<ul class="notes">${join(notes, (x) => `<li>${esc(x)}</li>`)}</ul>`;
  };

  const [latest, ...older] = p.elections;
  // 出典の種類に合わせて書く：選挙公報は候補者ごとの掲載のうち公約の部分を抜粋、本人の文書（マニフェスト・チラシ等）は公約の項目
  const docIds = [...new Set(p.elections.flatMap((e) => e.docs.map((d) => d.source_id)))];
  const isGazette = (sid) => docLabel(sid) === "選挙公報";
  const own = [...new Set(docIds.filter((sid) => !isGazette(sid)).map(docLabel))];
  const ownText = own.length ? `本人の${own.join("・")}は公約の項目を` : "";
  const capText = docIds.some(isGazette)
    ? (own.length ? `選挙公報は公約の部分を抜粋し、${ownText}、いずれも原文のまま掲載しています。` : "選挙公報の公約の部分を抜粋し、原文のまま掲載しています。")
    : (own.length ? `${ownText}原文のまま掲載しています。` : "原文のまま掲載しています。");
  const head = `<p class="cap">${esc(capText)}</p>`;
  const foot = `<ul class="notes">
  <li>掲載方法・分野とテーマの誤り・削除のお申し出は、${contactHtml(data.contact)}。</li>
</ul>`;
  return `${head}
${latest ? `<h3>${esc(latest.election.replace("E", ""))}年の選挙の公約 <span class="count">${esc(ymd(latest.vote_date))} 投票</span></h3>${election(latest)}` : ""}
${join(older, (e) => `<h3>${esc(e.election.replace("E", ""))}年の選挙の公約 <span class="count">${esc(ymd(e.vote_date))} 投票</span></h3>${election(e)}`)}
${foot}`;
}
