import { esc, href, n, ymd, contactHtml } from "./util.js";
import { Disclosure } from "./Section.js";
import { DataTable } from "./DataTable.js";

// 理由（open_item.reason の決まった値）の画面での言い方。値そのものは DB のまま
const REASON_LABEL = {
  "未調査": "未調査", "探したが見つからない": "資料が見当たらない", "公開されていない": "非公開",
  "資料が食い違う": "資料間で記載が異なる", "請求が要る": "開示請求が必要", "日付が幅でしか分からない": "日付が特定できない",
  "許諾が要る": "許諾が必要", "未入力": "—",
};

/** 未確認事項（pub.open_item の未解決） */
export function OpenItems(data) {
  if (!data.open_items.length) return `<p class="small">現在のところありません。</p>`;
  return `<p class="cap">調査の結果確認できなかった事項、資料間で記載が異なる事項、及び未調査の事項を掲載しています。</p>` + DataTable({
    cls: "t-sm",
    columns: [{ label: "事項" }, { label: "理由", cls: "nw" }, { label: "記録日", cls: "nw" }],
    rows: data.open_items.map((o) => [esc(o.question), esc(REASON_LABEL[o.reason] ?? o.reason), esc(ymd(o.opened_on))]),
  });
}

/** このページの出典の一覧 */
export function SourceList(data) {
  const list = Object.entries(data.sources).sort((a, b) => a[0].localeCompare(b[0]));
  const n1 = list.filter(([, s]) => s.kind === "一次").length;
  const nx = list.filter(([, s]) => s.x_post).length;
  const intro = `<p>このページは、${n(list.length)}件の資料に基づいて作成しています（一次資料 ${n(n1)}件・二次資料 ${n(list.length - n1)}件。うち X の投稿 ${n(nx)}件）。区議会のページの更新により過去の内容が削除されたものは、インターネットアーカイブの保存記録にリンクしています。</p>`;
  const table = Disclosure(`出典の一覧（${n(list.length)}件）を開く`, DataTable({
    cls: "t-sm",
    columns: [{ label: "番号", cls: "nw" }, { label: "資料" }, { label: "発行", cls: "nw" }, { label: "種類", cls: "nw" }, { label: "取得日", cls: "nw" }],
    rows: list.map(([id, s]) => [
      esc(id),
      `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.title)}</a>${s.archive_url ? ` <a class="arc" href="${esc(s.archive_url)}" target="_blank" rel="noopener">保存記録</a>` : ""}`,
      esc(s.short), esc(s.kind), esc(s.retrieved_on),
    ]),
  }));
  return intro + table;
}

/** 訂正の履歴（何をなぜ直したか）と、申し出の窓口 */
export function CorrectionList(data) {
  return (data.corrections.length
    ? DataTable({ cls: "t-sm", columns: [{ label: "日付", cls: "nw" }, { label: "訂正の内容と理由", cls: "txt" }],
      rows: data.corrections.map((c) => [esc(ymd(c.date.slice(0, 10))), esc(c.reason)]) })
    : `<p class="small">この議員だけに関わる訂正の記録はありません。</p>`) +
    `<p class="small">複数の議員や議案にまたがる訂正は、<a href="${href("about.html#corrections")}">このサイトについて</a>の「訂正の記録」に掲載しています。</p>` +
    `<p class="small">訂正・削除のお申し出は、${contactHtml(data.contact)}。訂正した場合は、その内容と理由をこの欄に記録します。</p>`;
}
