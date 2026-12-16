import { esc, join } from "./util.js";

/**
 * 表の共通部品。
 * @param {{columns: {label:string, labelHtml?:string, cls?:string}[], rows: string[][], rowClass?: (i:number)=>string,
 *          mode?: "stack"|"scroll"|"plain", cls?: string}} p
 *   rows はセルの HTML（呼ぶ側で esc 済み・SourceLink 済み）。labelHtml は見出しの HTML（バルーンを付ける時。data-label は label のまま）
 *   mode "stack"  … スマホでは1行を1枚のカードに積む（各セルに列名を出す）。文字の表向け
 *   mode "scroll" … スマホでは横にスクロール（列の多い数字の表向け）。1列目（「順位｜区」の表は2列目まで）は横にスクロールしても残す
 *   mode "plain"  … そのまま（列の少ない数字の表向け）
 * 表は中身の幅（本文の幅まで。components.css の .tbl）。列ごとに自動で cls を足す（autoCls）：
 *   - 短い列（どの行も全角 8 字分以下）と日付・年・年度だけの列 → nw（折り返さない。1字ずつ縦に折れないように）
 *   - 数の列（1 行目が数。下段の「定期 …・定期外 …」などの内訳は問わない）で、どの行も全角 24 字分以下 → nw（内訳が語や数の途中で折れないように）
 *   - それより長い文の列 → txt（最小の幅 8em）
 *   呼ぶ側の cls に nw・txt があれば、そちらを使う。wr なら何も足さない（<wbr> の所で折り返す短い列）
 * 見出し：長い見出しは「（…）」の前（PC・スマホ）と、真ん中に近い「の」「・」の後（スマホ。折り返さない列で 10 字以上の見出しは PC でも）で改行する
 *   （breakLabel。data-label は 1 行のまま）。区切りの無い見出しは、列の lines（例 ["地区割当", "避難計画人口"]）で分け方を決められる
 * 「…順位」で始まる数の表は、順位の列を右寄せ（rank）
 */
export function DataTable({ columns, rows, rowClass = () => "", mode = "stack", cls = "" }) {
  const auto = autoCls(columns, rows);
  const isNum = /\bt-num\b/.test(cls);
  const rank = isNum && /順位$/.test(columns[0]?.label ?? "") ? "rank" : "";
  const scroll = mode === "scroll";
  const two = scroll && columns[1]?.label === "区" && columns[0]?.label !== "区";
  const stick = (j) => (!scroll ? "" : j === 0 ? (two ? "stick" : "stick stick-end") : j === 1 && two ? "stick2 stick-end" : "");
  const thCls = (c, j) => [c.cls, j === 0 && rank, stick(j)].filter(Boolean).join(" ");
  const tdCls = (c, j) => [c.cls, auto[j], j === 0 && rank, stick(j)].filter(Boolean).join(" ");
  const nwCol = (c, j) => auto[j] === "nw" || /(?:^|\s)nw(?:\s|$)/.test(c.cls || "");
  const head = join(columns, (c, j) => `<th class="${esc(thCls(c, j))}">${headHtml(c, nwCol(c, j))}</th>`);
  const tds = columns.map((c, j) => tdCls(c, j));
  const body = rows
    .map((r, i) => `<tr class="${esc(rowClass(i))}">${r.map((cell, j) =>
      `<td class="${esc(tds[j] ?? "")}" data-label="${esc(columns[j].label)}">${cell}</td>`).join("")}</tr>`)
    .join("\n");
  const hint = scroll ? `<div class="tbl-hint">表は横にスクロールできます</div>` : "";
  const tcls = [cls, two && "t-stick2"].filter(Boolean).join(" ");
  return `${hint}<div class="tbl tbl--${mode}"><table class="${esc(tcls)}"><thead><tr>${head}</tr></thead><tbody>
${body}
</tbody></table></div>`;
}

/** 見出しの HTML。長い見出しは行に分けて、列の幅を詰める（breakLabel）：
 *   6 字以上で末尾が「（…）」なら、「（…）」の前で改行する（例「歳出総額」／「（百万円）」）。PC でもスマホでも
 *   残りが 6 字以上なら、真ん中に近い「の」「・」の後でも改行する（例「当選者の」／「最低得票数」）。スマホだけ（br.br-sp）。
 *   ただし折り返さない列（nw）で 10 字以上の見出しは PC でも（値が短いのに見出しの幅で列が広がらないように）
 *   「その」「この」などの「の」の後では分けない。分ける所の前は 3 字以上
 * 列に lines（文字の配列。つなぐと label）があれば、その分け方を使う（区切りの無い長い見出し。PC でもスマホでも）
 * バルーン付きの見出しは、先頭の見出しの文字だけを分ける */
const PAREN = /^(.{2,}?)(（[^（）]+）)$/;
function splitMid(t) {
  const cs = [...t];
  if (cs.length < 6) return [t];
  let best = -1;
  const d = (i) => Math.abs(i + 1 - cs.length / 2);
  cs.forEach((ch, i) => {
    if ((ch === "の" || ch === "・") && i >= 2 && cs.length - i - 1 >= 2 && !(ch === "の" && /[そこあど]/.test(cs[i - 1]))
      && (best < 0 || d(i) < d(best))) best = i;
  });
  return best < 0 ? [t] : [cs.slice(0, best + 1).join(""), cs.slice(best + 1).join("")];
}
/** 見出しの分け方：[[文字, 改行の種類（"" は最後・"all"・"sp"）], …] */
export function breakLabel(label) {
  const t = String(label ?? "");
  const m = [...t].length >= 6 ? t.match(PAREN) : null;
  const head = m ? m[1] : t;
  const mid = splitMid(head);
  const out = mid.map((x, i) => [x, i < mid.length - 1 ? "sp" : m ? "all" : ""]);
  if (m) out.push([m[2], ""]);
  return out;
}
function headHtml(c, nw = false) {
  const base = c.labelHtml ?? esc(c.label);
  const e = esc(c.label);
  const lines = Array.isArray(c.lines) && c.lines.join("") === c.label ? c.lines : null;
  const parts = lines ? lines.map((x, i) => [x, i < lines.length - 1 ? "all" : ""]) : breakLabel(c.label);
  if (parts.length < 2 || !base.startsWith(e)) return base;
  const pc = nw && [...c.label].length >= 10;
  return parts.map(([x, br]) => esc(x) + (br === "all" || (br === "sp" && pc) ? "<br>" : br === "sp" ? `<br class="br-sp">` : "")).join("") + base.slice(e.length);
}

/** セルの HTML から、見えている文字の行（バルーン〈.tip〉の中身・タグは除く） */
function cellLines(h) {
  let s = String(h ?? ""), out = "", i = 0;
  for (;;) {
    const a = s.indexOf('<span class="tip', i);
    if (a < 0) { out += s.slice(i); break; }
    out += s.slice(i, a);
    const re = /<span\b|<\/span>/g;
    re.lastIndex = a;
    let depth = 0, m;
    while ((m = re.exec(s))) { depth += m[0] === "</span>" ? -1 : 1; if (depth === 0) break; }
    if (!m) break;
    i = re.lastIndex;
  }
  return out.replace(/<br\s*\/?>|<\/?(?:div|p|li|ul|ol)\b[^>]*>/gi, "\n").replace(/<[^>]*>/g, "")
    .replace(/&(?:amp|lt|gt|quot|#39);/g, "x").split("\n").map((x) => x.trim()).filter(Boolean);
}
/** 文字の幅（全角を 1、半角を 0.55） */
const textW = (t) => [...t].reduce((a, ch) => a + (ch.codePointAt(0) < 0x1100 ? 0.55 : 1), 0);
const DATEISH = /^(?:\d{4}年(?:\d{1,2}月(?:\d{1,2}日)?)?(?:度(?:末)?)?|\d{4}\.\d{1,2}(?:\.\d{1,2})?|[—-])$/;
const NUMLIKE = /^[\s\d,.%＋+−\-—△▲±（）()約円人件か所倍％位]*$/;
const SHORT = 8;
const NUM_NW = 24;
function autoCls(columns, rows) {
  return columns.map((c, j) => {
    if (/(?:^|\s)(?:nw|txt|wr)(?:\s|$)/.test(c.cls || "")) return "";
    const ls = rows.map((r) => cellLines(r[j])).filter((l) => l.length);
    if (!ls.length) return "";
    const maxW = Math.max(...ls.flat().map(textW));
    if (maxW <= SHORT || ls.every((l) => DATEISH.test(l[0]))) return "nw";
    const num = ls.filter((l) => NUMLIKE.test(l[0])).length;
    if (num >= ls.length / 2) return maxW <= NUM_NW ? "nw" : "";
    return "txt";
  });
}
