import { esc, href, jaDate, join, n, votes, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { DataTable } from "./DataTable.js";
import { SourceLink } from "./SourceLink.js";
import { Tip } from "./Tip.js";
import { MethodLink } from "./MethodLink.js";
import { Unknown } from "./DerivedBadge.js";
import { CareerTable } from "./CareerTable.js";
import { MediaLinks } from "./MediaLinks.js";
import { PledgeList } from "./PledgeList.js";
import { PolicyList } from "./PolicyList.js";

/**
 * 現職でない立候補予定者のページ（yotei/<P…>.html。12/28 B41）。議員のページと同じ部品（経歴・Web・SNS・政策・公約）で、
 * 本人・政党が公開している物だけを載せる。議会での活動は無い。写真は載せない。data は tools/person_json.py の profile()。
 */
export function YoteiPage(data) {
  const p = data.person;
  const S = (ids) => SourceLink(data.sources, ids);
  const src = (ids) => (ids?.length ? Tip("出典", `<span class="tip__title">出典</span>${S(ids)}`) : "");
  const same = (a, b) => a.replace(/\s/g, "") === b.replace(/\s/g, "");
  const facts = DataTable({
    mode: "plain", cls: "t-kv",
    columns: [{ label: "項目", cls: "nw" }, { label: "内容" }],
    rows: [
      ["政党の発表", join(data.election2027.announced, (a, i) => `${i ? "<br>" : ""}${esc(a.party)} ${esc(a.kind)}（${a.announced_on ? `${esc(jaDate(a.announced_on))}発表` : "発表日の記載なし"}）${src(a.source_ids)}`)],
      ...(same(p.announced_name, p.name) ? [] : [["発表の表記", esc(p.announced_name)]]),
      ["生年月日", p.birth_text ? `${esc(p.birth_text)}${p.age_text ? `<span class="muted">（${esc(p.age_text)}）</span>` : ""}${src(p.birth_source_ids)}` : Unknown()],
      ["職業", data.occupations.length ? join(data.occupations, (o, i) => `${i ? "<br>" : ""}${esc(o.main)}<span class="muted">（${esc(o.where ?? "")}の記載）</span>${src(o.source_ids)}`) : Unknown()],
    ],
  });
  const elections = data.elections.length ? `<h2 id="election">これまでの選挙</h2>\n  ` + DataTable({
    cls: "t-sm",
    columns: [{ label: "選挙" }, { label: "届出の党派", cls: "nw" }, { label: "新・現", cls: "nw" }, { label: "得票", cls: "r nw" }, { label: "順位", cls: "r nw" }, { label: "結果", cls: "nw" }, { label: "出典", cls: "nw" }],
    rows: data.elections.map((e) => [`${esc(ymd(e.vote_date).slice(0, 4))}年 ${esc(e.name.replace(/（.*）$/, ""))}`, esc(e.party ?? "—"), esc(e.incumbency ?? "—"), votes(e.votes), e.rank ? `${n(e.rank)}位` : "—", esc(e.result ?? "—"), S(e.source_ids)]),
  }) : "";
  return `<main class="wrap h2sp">
${Breadcrumb(["立候補予定者", "senkyo2027.html"], p.name)}
<section class="section">
  <div class="section__h"><h1>${esc(p.name)}</h1></div>
  <p class="section__lead">${esc(p.kana)}　2027年の中央区議会議員選挙の立候補予定者です（政党の発表。立候補の届出ではありません）。${MethodLink("method-candidates", "掲載の基準")}</p>
  ${facts}
  <h2 id="policy">いま公開している政策</h2>
  ${PolicyList(data)}
  <h2 id="career">経歴</h2>
  ${data.career.length ? CareerTable(data) : `<p>公開されている経歴は見つかっていません。</p>`}
  ${elections}
  <h2 id="media">本人の Web・SNS</h2>
  ${data.media.length ? MediaLinks(data) : `<p>本人の Web・SNS は見つかっていません。</p>`}
  ${data.pledges.elections.length ? `<h2 id="pledge">選挙公約</h2>\n  ${PledgeList(data)}` : ""}
  <p><a href="${href("senkyo2027.html")}">立候補予定者の一覧へ</a></p>
</section>
</main>`;
}
