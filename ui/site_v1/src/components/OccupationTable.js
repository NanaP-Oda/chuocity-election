import { esc } from "./util.js";
import { SourceLink } from "./SourceLink.js";
import { Tip } from "./Tip.js";

/**
 * 職業・肩書の書かれ方（pub.occupation_claim）を、頭の「職業」の行の「詳しく」のバルーンに入れる。
 * 時点・書かれた場所・本業として・兼業として・出典を、書かれた順にそのまま並べる。
 */
export function OccupationTip(data) {
  if (!data.occupations.length) return "";
  const rows = data.occupations.map((o) => `<div class="tip__row">
  <div><b>${esc(o.when ?? "時点の記載なし")}</b>　${esc(o.where ?? "")}${o.where_kind ? `<span class="muted">（${esc(o.where_kind)}）</span>` : ""}</div>
  <div>本業：${esc(o.main ?? "—")}　兼業：${esc(o.side ?? "—")}${SourceLink(data.sources, o.source_ids)}</div>
</div>`).join("");
  return Tip("詳しく", `<span class="tip__title">職業・肩書の記載（時点・記載場所ごと）</span>${rows}`, { wide: true });
}
