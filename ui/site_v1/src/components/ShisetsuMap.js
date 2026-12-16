import { esc, join } from "./util.js";

/**
 * 施設の地図（中央区の基本情報 › 施設。kihon/shisetsu.html）。素の SVG で、外の地図の画像（タイル）は使わない。
 * 区の形（国土数値情報 行政区域データ）の上に、施設の位置（各出典の緯度・経度）を点で置く。上が北。
 * 経度は緯度の余弦で縮める（区の中ほどの緯度で。区の広さなら距離のずれは無視できる）。
 * Chart.js と同じく PC 用（幅 720）とスマホ用（幅 360）の 2 枚を作り、CSS（chart__svg--w / --n）で片方だけ見せる。
 * CSP（style-src 'self'）のため style 属性は使わない（色は fill・stroke の属性）。点の <title> でホバーすると名前が出る。
 * 同じ位置・同じ分類の施設は 1 つの点にまとめ、<title> に名前を並べる。
 * @param {{rings:number[][][], points:{lon:number,lat:number,g:number,title:string}[], colors:string[],
 *          labels?:{lon:number,lat:number,text:string}[], label:string}} p
 *   rings は区の境界（[経度, 緯度] の輪）。g は分類の番号（colors の添字）。labels は地図の上の文字（地域の名前など）
 */
export function FacilityMap({ rings, points, colors, labels = [], label }) {
  const all = rings.flat();
  const lon0 = Math.min(...all.map((p) => p[0])), lon1 = Math.max(...all.map((p) => p[0]));
  const lat0 = Math.min(...all.map((p) => p[1])), lat1 = Math.max(...all.map((p) => p[1]));
  const k = Math.cos((((lat0 + lat1) / 2) * Math.PI) / 180);   // 経度 1 度の長さ ÷ 緯度 1 度の長さ
  const spanX = (lon1 - lon0) * k, spanY = lat1 - lat0;
  const KM_PER_DEG = 111.32;                                    // 緯度 1 度の長さ（km）

  // 同じ位置（小数 5 桁、約 1m）・同じ分類の点をまとめる
  const merged = new Map();
  for (const p of points) {
    const key = `${p.g}:${p.lon.toFixed(5)}:${p.lat.toFixed(5)}`;
    if (!merged.has(key)) merged.set(key, { ...p, titles: [] });
    merged.get(key).titles.push(p.title);
  }
  const pts = [...merged.values()].sort((a, b) => a.g - b.g);   // 分類の順に重ねる

  const draw = (W, H, pad, r, cls, hidden) => {
    const s = Math.min((W - 2 * pad) / spanX, (H - 2 * pad) / spanY);
    const ox = (W - spanX * s) / 2, oy = (H - spanY * s) / 2;
    const X = (lon) => ox + (lon - lon0) * k * s;
    const Y = (lat) => oy + (lat1 - lat) * s;
    const d = join(rings, (ring) => `M${ring.map(([x, y]) => `${X(x).toFixed(1)},${Y(y).toFixed(1)}`).join("L")}Z`);
    const shape = `<path d="${d}" fill="#f3f5f6" stroke="#8a949c" stroke-width="1" stroke-linejoin="round" fill-rule="evenodd"/>`;
    const dots = join(pts, (p) =>
      `<circle cx="${X(p.lon).toFixed(1)}" cy="${Y(p.lat).toFixed(1)}" r="${r}" fill="${esc(colors[p.g])}" stroke="#ffffff" stroke-width="1">` +
      `<title>${esc(p.titles.join("／"))}</title></circle>`);
    const texts = join(labels, (t) =>
      `<text x="${X(t.lon).toFixed(1)}" y="${Y(t.lat).toFixed(1)}" text-anchor="middle" class="chart__val" stroke="#ffffff" stroke-width="3" paint-order="stroke">${esc(t.text)}</text>`);
    // 縮尺（1km）と方位（上が北）。左下と右上の空いた所に
    const km = (s / KM_PER_DEG);
    const bx = pad, by = H - pad / 2;
    const scale = `<line x1="${bx}" x2="${(bx + km).toFixed(1)}" y1="${by}" y2="${by}" stroke="#5b6670" stroke-width="2"/>` +
      `<line x1="${bx}" x2="${bx}" y1="${by - 4}" y2="${by + 1}" stroke="#5b6670" stroke-width="1"/>` +
      `<line x1="${(bx + km).toFixed(1)}" x2="${(bx + km).toFixed(1)}" y1="${by - 4}" y2="${by + 1}" stroke="#5b6670" stroke-width="1"/>` +
      `<text x="${(bx + km / 2).toFixed(1)}" y="${by - 6}" class="chart__xtick">1km</text>`;
    const nx = W - pad, ny = pad;
    const north = `<path d="M${nx},${ny} l-5,12 l5,-3 l5,3 Z" fill="#5b6670"/>` +
      `<text x="${nx}" y="${ny + 26}" class="chart__xtick">北</text>`;
    return `<svg class="chart__svg ${cls}" viewBox="0 0 ${W} ${H}" ${hidden ? `aria-hidden="true"` : `role="img" aria-label="${esc(label)}"`}>` +
      `${shape}${dots}${texts}${scale}${north}</svg>`;
  };
  return `<figure class="chart">${draw(720, 640, 28, 4.5, "chart__svg--w", false)}${draw(360, 600, 20, 3.5, "chart__svg--n", true)}</figure>`;
}

/** 地図の凡例（素の文字の前に点の見本。Chart.js の凡例と同じ並び） */
export function DotLegend(items) {
  return `<ul class="chart__legend">${join(items, (it) =>
    `<li><svg width="18" height="10" aria-hidden="true"><circle cx="9" cy="5" r="4" fill="${esc(it.color)}"/></svg>${esc(it.name)}</li>`)}</ul>`;
}
