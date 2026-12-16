import { esc, href, join, n, ymd } from "./util.js";
import { Breadcrumb } from "./SiteHeader.js";
import { SourceLink } from "./SourceLink.js";
import { DataTable } from "./DataTable.js";
import { MethodLink } from "./MethodLink.js";
import { Tip } from "./Tip.js";
import { EvidenceRow, petitionResult } from "./PetitionList.js";

/**
 * 請願の一覧（seigan/index.html。12/15）。区議会の「請願の件名と審査結果」の全件と、会議録で紹介議員として言及された議員。
 * 任期（区議会の一覧の区切り）ごとに、受理の新しい順。紹介議員はよみの五十音。現職は議員のページへのリンク。
 * 紹介議員の言及を確認できていない請願は「確認できていない」とし、事情はバルーンに。出典もバルーンに。
 * @param {{petitions: object}} p  dist/data/petitions.json
 */
export function PetitionsPage({ petitions: D }) {
  const S = (ids, o) => SourceLink(D.sources, ids, o);
  const listSrc = D.petitions[0]?.source_ids ?? [];

  const introCell = (p) => {
    if (p.status !== "確認できた") {
      return `確認できていない${Tip("事情", `<span class="tip__title">紹介議員を確認できていない事情</span>${esc(p.unconfirmed_reason ?? "")}` +
        (p.unconfirmed_source_ids.length ? `<span class="tip__row">${S(p.unconfirmed_source_ids, { label: "会議録" })}</span>` : ""), { wide: true })}`;
    }
    const names = join(p.introducers, (x, i) => `${i ? "、" : ""}${x.current ? `<a href="${href(`giin/${x.person_id}.html`)}">${esc(x.name)}</a>` : esc(x.name)}`);
    return `${names}${Tip("根拠", `<span class="tip__title">会議録での言及</span>${join(p.introducers, (x) => EvidenceRow(D.sources, x.evidence, x.name))}`, { wide: true })}`;
  };

  const groups = D.terms.map((t) => {
    const ps = D.petitions.filter((p) => p.term === t.key);
    if (!ps.length) return "";
    const spans = [...new Set(ps.map((p) => p.term_span))];
    const span = spans.length === 1 ? spans[0]
      : `${spans[spans.length - 1].split("〜")[0]}〜${spans[0].split("〜")[1]}`; // 新しい順に並んでいる
    const keys = new Set(ps.map((p) => p.key));
    const table = DataTable({
      cls: "t-sm t-petitions",
      columns: [{ label: "受理", cls: "nw" }, { label: "件名" }, { label: "付託委員会", cls: "nw" }, { label: "結果", cls: "nw" },
        { label: "議決の日", cls: "nw" }, { label: "紹介議員（会議録での言及）" }],
      rows: ps.map((p) => {
        const r = petitionResult(p);
        return [
          esc(ymd(p.received_on)),
          `${esc(p.title)}<div class="cell-note">${esc(p.no)}${p.note ? `・${esc(p.note)}` : ""}</div>`,
          esc(p.committee ?? "—"),
          `${esc(r.result ?? "—")}${p.decision_id ? `<div class="cell-note"><a href="${href(`gian/${p.decision_id}.html`)}">議決の記録</a></div>` : ""}`,
          r.date ? esc(ymd(r.date)) : `<span class="muted">—</span>`,
          introCell(p),
        ];
      }),
    });
    return `<h2 id="term-${esc(t.key)}">${esc(t.label)}（${esc(span)}）<span class="count">${n(keys.size)}件</span></h2>\n${table}`;
  }).join("\n");

  return `<main class="wrap">
${Breadcrumb("中央区議会情報", "請願")}
<section class="section">
  <div class="section__h"><h1>請願</h1></div>
  <p class="section__lead">中央区議会が受理した請願 ${n(D.count)}件（平成23年5月以降）の件名・審査の結果と、会議録で紹介議員として言及された議員です。紹介議員を確認できた請願は ${n(D.confirmed)}件、確認できていない請願は ${n(D.unconfirmed)}件です。${MethodLink("method-petition", "掲載の基準")}${Tip("出典", `<span class="tip__title">出典</span>請願の件名・受理日・付託・審査の結果：${S(listSrc)}`)}</p>
  ${groups}
</section>
</main>`;
}
