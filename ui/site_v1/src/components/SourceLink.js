import { esc } from "./util.js";

/**
 * 出典のリンク（素の文字。札にしない）。事実を出す所では必ずこれを使う。
 * @param {Object} sources  data.sources（id → {url,title,publisher,short,kind,retrieved_on,archive_url,x_post}）
 * @param {string[]|string} ids  出典 id（例 ["S000026"]）
 * @param {{label?: string}} [opts]  リンクの文字を上書きする（例「会議録」）
 * 同じ名前の出典が並ぶ時は「区議会 1 2 3」のように番号でまとめる。
 * 区議会ページが更新されて内容が消えたものは保存記録（archive_url）へリンクする。
 * X の投稿はリンクだけ。投稿の本文は出さない（リンク先で読む）。
 */
export function SourceLink(sources, ids, opts = {}) {
  const list = (Array.isArray(ids) ? ids : [ids]).filter((id) => sources[id]);
  const groups = new Map();
  for (const id of list) {
    const s = sources[id];
    let label = opts.label || s.short;
    if (s.archive_url) label += "（保存記録）";
    if (s.kind === "二次") label += "・二次";
    if (!groups.has(label)) groups.set(label, []);
    groups.get(label).push(id);
  }
  const a = (id, text) => {
    const s = sources[id];
    const title = `${id}／${s.title}／${s.publisher}／${s.kind}資料／取得 ${s.retrieved_on}`;
    return `<a class="src" href="${esc(s.archive_url || s.url)}" title="${esc(title)}" target="_blank" rel="noopener">${esc(text)}</a>`;
  };
  return [...groups.entries()]
    .map(([label, gids]) => (gids.length === 1
      ? a(gids[0], label)
      : `<span class="src-multi">${esc(label)}${gids.map((id, i) => a(id, String(i + 1))).join("")}</span>`))
    .join("");
}

/** URL を直接持つ物（会議録のその箇所・要旨など）のリンク */
export function UrlLink(url, label) {
  return url ? `<a class="src" href="${esc(url)}" target="_blank" rel="noopener">${esc(label)}</a>` : "";
}
