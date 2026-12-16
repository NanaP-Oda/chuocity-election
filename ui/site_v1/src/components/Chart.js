import { esc, join } from "./util.js";

/**
 * 素の SVG のグラフ（中央区の基本情報で使う。外の部品は使わない）。控えめに：細い線・薄い目盛り・凡例は上に素の文字。
 * 数値は必ず同じ節の表にもある（グラフだけで読ませない）。点に重ねた透明の円の <title> で、ホバーすると値が出る。
 * CSP（style-src 'self'）のため、style 属性は使わない（色は fill・stroke の属性、文字の色は CSS）。
 * 色は dataviz の既定の並び（青・橙・紫）を validate_palette.js で確かめたもの（橙は面との対比が 3:1 未満なので、表と凡例を必ず付ける）
 */
export const SERIES = ["#257de0", "#f47230", "#6a4ce2"];
export const MUTED = "#b6bcc2";

/** 目盛りの間隔（1・2・5 の 10 のべき乗倍で、だいたい n 本） */
function niceStep(span, n = 5) {
  const raw = span / n;
  const p = 10 ** Math.floor(Math.log10(raw));
  const f = raw / p;
  return (f <= 1 ? 1 : f <= 2 ? 2 : f <= 5 ? 5 : 10) * p;
}

/** 凡例（素の文字の前に線の見本。SVG の属性で色を付ける） */
export function Legend(series) {
  if (series.length < 2) return "";
  return `<ul class="chart__legend">${join(series, (s) =>
    `<li><svg width="18" height="10" aria-hidden="true"><line x1="1" y1="5" x2="17" y2="5" stroke="${esc(s.color)}" stroke-width="2"${s.dash ? ` stroke-dasharray="4 3"` : ""}/></svg>${esc(s.name)}</li>`)}</ul>`;
}

/**
 * 折れ線（横は年）。PC 用（幅 720）とスマホ用（幅 360・目盛り 10 年おき）の 2 枚を作り、CSS で片方だけ見せる
 * （SVG は縮むと文字も縮むので、狭い画面用に描き分ける。横にはみ出さない）。
 * @param {{series:{name:string,color:string,dash?:boolean,pts:{x:number,y:number|null}[]}[], fmt:(v:number)=>string,
 *          tipFmt?:(v:number)=>string, xunit?:string, label:string, refs?:{x:number,text:string}[], zero?:boolean}} p
 *   fmt は目盛りの数の書き方、tipFmt はホバーの数の書き方（無ければ fmt）。xunit はホバーの横の値の後ろ（既定「年」。年度の値は「年度」）。
 *   y が null の点は値の無い年：線をそこで切る（前後どちらともつながらない点は、小さな丸で示す）。
 *   refs は縦の点線（定義の変わり目など）。label は読み上げ用の説明
 */
export function LineChart({ series, fmt, tipFmt, xunit = "年", label, refs = [], zero = false }) {
  const tf = tipFmt ?? fmt;
  const pts = series.flatMap((s) => s.pts.filter((p) => p.y != null));
  const xs = pts.map((p) => p.x), ys = pts.map((p) => p.y);
  const x0 = Math.min(...xs), x1 = Math.max(...xs);
  let y0 = Math.min(...ys), y1 = Math.max(...ys);
  if (zero || y0 > 0) y0 = Math.min(0, y0);
  const step = niceStep(y1 - y0 || 1);
  y0 = Math.floor(y0 / step) * step;
  y1 = Math.ceil(y1 / step) * step;

  const draw = (W, H, L, xstep, cls, hidden) => {
    const R = 16, T = 14, B = 30;
    const X = (x) => L + ((x - x0) / (x1 - x0 || 1)) * (W - L - R);
    const Y = (y) => T + (1 - (y - y0) / (y1 - y0 || 1)) * (H - T - B);
    const grid = [];
    for (let v = y0; v <= y1 + step / 2; v += step) {
      const y = Y(v).toFixed(1);
      grid.push(`<line x1="${L}" x2="${W - R}" y1="${y}" y2="${y}" class="chart__grid${Math.abs(v) < step / 1e6 ? " chart__zero" : ""}"/>` +
        `<text x="${L - 6}" y="${y}" class="chart__ytick" dy="4">${esc(fmt(Math.round(v * 1e6) / 1e6))}</text>`);
    }
    const xt = [];
    for (let x = Math.ceil(x0 / xstep) * xstep; x <= x1; x += xstep) xt.push(x);
    if (!xt.includes(x0) && xt[0] - x0 >= xstep * 0.8) xt.unshift(x0);
    if (!xt.includes(x1) && x1 - xt[xt.length - 1] >= xstep * 0.8) xt.push(x1);
    // 横の目盛りが年度の時は、目盛りの行の左端（縦の目盛りの下）に「年度」と書く
    const xticks = join(xt, (x) => `<text x="${X(x).toFixed(1)}" y="${H - 8}" class="chart__xtick">${x}</text>`) +
      (xunit !== "年" ? `<text x="${L - 6}" y="${H - 8}" class="chart__ytick">${esc(xunit)}</text>` : "");
    const refl = join(refs, (r) => {
      const x = X(r.x);
      const right = x + 4 + r.text.length * 11 > W - R;   // 右にはみ出す時は線の左に書く
      return `<line x1="${x.toFixed(1)}" x2="${x.toFixed(1)}" y1="${T}" y2="${H - B}" class="chart__ref"/>` +
        `<text x="${(right ? x - 4 : x + 4).toFixed(1)}" y="${T + 10}" class="chart__reftext"${right ? ` text-anchor="end"` : ""}>${esc(r.text)}</text>`;
    });
    const lines = join(series, (s) => {
      // 値の無い年（y が null）で線を切る
      const runs = [[]];
      for (const p of s.pts) {
        if (p.y == null) { if (runs[runs.length - 1].length) runs.push([]); }
        else runs[runs.length - 1].push(p);
      }
      const d = runs.filter((r) => r.length > 1)
        .map((r) => r.map((p, i) => `${i ? "L" : "M"}${X(p.x).toFixed(1)},${Y(p.y).toFixed(1)}`).join("")).join("");
      const dots = join(runs.filter((r) => r.length === 1), (r) =>
        `<circle cx="${X(r[0].x).toFixed(1)}" cy="${Y(r[0].y).toFixed(1)}" r="2.5" fill="${esc(s.color)}"/>`);
      const hits = join(s.pts.filter((p) => p.y != null), (p) => `<circle cx="${X(p.x).toFixed(1)}" cy="${Y(p.y).toFixed(1)}" r="7" class="chart__hit"><title>${esc(`${p.x}${xunit}　${s.name}　${tf(p.y)}`)}</title></circle>`);
      return (d ? `<path d="${d}" fill="none" stroke="${esc(s.color)}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"${s.dash ? ` stroke-dasharray="5 4"` : ""}/>` : "") + `${dots}${hits}`;
    });
    return `<svg class="chart__svg ${cls}" viewBox="0 0 ${W} ${H}" ${hidden ? `aria-hidden="true"` : `role="img" aria-label="${esc(label)}"`}>` +
      `${grid.join("")}${xticks}${refl}${lines}</svg>`;
  };
  const span = x1 - x0;   // 短い期間（10 年以下）は目盛りを 1 年（スマホは 2 年）おきに
  return `<figure class="chart">${Legend(series)}${draw(720, 280, 84, span <= 10 ? 1 : 5, "chart__svg--w", false)}` +
    `${draw(360, 240, 76, span <= 6 ? 1 : span <= 10 ? 2 : 10, "chart__svg--n", true)}</figure>`;
}

/**
 * 横の棒（区ごとの比較）。並べる順は呼ぶ側で決める。mark の行だけ色、ほかは灰色。値の文字は mark と ref の行だけ（ほかはホバー）
 * PC 用とスマホ用の 2 枚（LineChart と同じ）
 * @param {{rows:{name:string,v:number,mark?:boolean,ref?:boolean}[], fmt:(v:number)=>string, label:string}} p
 */
export function BarChartH({ rows, fmt, label }) {
  const max = Math.max(...rows.map((r) => r.v));
  const draw = (W, L, R, cls, hidden) => {
    const rowH = 20, T = 6;
    const H = T + rows.length * rowH + 6;
    const Xw = (v) => (v / max) * (W - L - R);
    const bars = join(rows, (r, i) => {
      const y = T + i * rowH;
      const w = Math.max(Xw(r.v), 1).toFixed(1);
      const fill = r.mark ? SERIES[0] : MUTED;
      const val = r.mark || r.ref ? `<text x="${(L + Xw(r.v) + 6).toFixed(1)}" y="${y + 14}" class="chart__val">${esc(fmt(r.v))}</text>` : "";
      return `<g><title>${esc(`${r.name}　${fmt(r.v)}`)}</title>` +
        `<text x="${L - 6}" y="${y + 14}" class="chart__cat${r.mark ? " is-mark" : ""}">${esc(r.name)}</text>` +
        `<rect x="${L}" y="${y + 3}" width="${w}" height="${rowH - 6}" rx="2" fill="${fill}"/>` +
        `<rect x="0" y="${y}" width="${W}" height="${rowH}" class="chart__hit"/>${val}</g>`;
    });
    return `<svg class="chart__svg ${cls}" viewBox="0 0 ${W} ${H}" ${hidden ? `aria-hidden="true"` : `role="img" aria-label="${esc(label)}"`}>${bars}</svg>`;
  };
  // 名前の欄の幅は、いちばん長い名前に合わせる（字の大きさ 12・全角 1 字 12、半角 0.6 字。太字の分と棒との間 6 を足す）。棒はその分長くなる
  const nameW = Math.max(...rows.map((r) => [...String(r.name)].reduce((a, ch) => a + (ch.codePointAt(0) < 0x1100 ? 0.6 : 1), 0)));
  const gut = (W) => Math.round(Math.min(Math.max(nameW * 12 * 1.08 + 12, 40), W * 0.45));
  return `<figure class="chart">${draw(720, gut(720), 70, "chart__svg--w", false)}${draw(360, gut(360), 56, "chart__svg--n", true)}</figure>`;
}
