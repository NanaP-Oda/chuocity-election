// 共通の小道具。HTML に入れる文字は必ず esc() を通す（JSON の中身はすべて素の文字列）
export const esc = (v) =>
  String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

// 数（カンマ区切り）。無い値は「—」
export const n = (v) => (v == null ? "—" : Number(v).toLocaleString("ja-JP"));
export const yen = n;

// 按分票（小数）はそのまま 3 桁まで、整数はカンマ区切り
export const votes = (v) =>
  v == null ? "—" : Number.isInteger(v) ? v.toLocaleString("ja-JP") : v.toLocaleString("ja-JP", { minimumFractionDigits: 3, maximumFractionDigits: 3 });

// "2023-09-20" → "2023.9.20"、"2023-10" → "2023.10"、それ以外（「前期」「2014年」など）はそのまま
export const ymd = (s) => {
  if (!s) return "";
  const m = String(s).match(/^(\d{4})(?:-(\d{1,2}))?(?:-(\d{1,2}))?$/);
  if (!m) return s;
  return [m[1], m[2] && String(+m[2]), m[3] && String(+m[3])].filter(Boolean).join(".");
};

export const jaDate = (s) => {
  if (!s) return "";
  const [y, m, d] = String(s).split("-").map(Number);
  return `${y}年${m}月${d}日`;
};

export const join = (arr, fn) => (arr || []).map(fn).join("");

/** 議案の要旨・議決の記録の出どころの注（結果のページが未公開の会期は区議会だよりの表から。12/29 B48）。from は [{session, number}] */
export const billNote = (from = []) => `議案の要旨・議決の記録は、中央区議会「本会議の結果」の記載のとおりです。${(from ?? []).map((x) => `${x.session}は「区議会だより」第${x.number}号の表により、要旨は短くまとめています。`).join("")}`;

export const notesList = (notes) =>
  notes && notes.length ? `<ul class="notes">${join(notes, (x) => `<li>${esc(x)}</li>`)}</ul>` : "";

// 期間の文字（「2023.5.26 〜 2025.5.30」「2025.5.30 〜 現在」）。start / end は DB の画面用の文字か日付
// 「時期の記載なし」のように日付でない文字だけの時は、〜 をつけずにそのまま
// どちらかが長い文（DB の画面用の説明つきの文）の時は「始め：」「終わり：」の2行に分ける
export const period = (start, end, current) => {
  const s = start ? ymd(start) : "";
  const e = current ? "現在" : end ? ymd(end) : "";
  if (!s && !e) return "";
  if (s && s === e) return esc(s);
  if (s && !e && /記載なし|不明/.test(s)) return esc(s);
  if (s.length > 18 || e.length > 18) {
    return `<div class="per"><span class="per__k">開始</span>${esc(s || "?")}</div><div class="per"><span class="per__k">終了</span>${esc(e || "—")}</div>`;
  }
  return `${esc(s || "?")} 〜 ${esc(e)}`;
};

// 推定の印は、DB の文にもう「推定」と書いてある時は重ねない
export const needsEst = (estimated, ...texts) => estimated && !texts.some((t) => /推定/.test(t || ""));

// サイトの中のリンクは相対パス。ページごとに、サイトの一番上への道（"" や "../"）を render が決める
let ROOT = "";
export const setRoot = (r) => { ROOT = r; };
export const root = () => ROOT;
export const href = (p = "") => esc(ROOT + p);

// 訂正・削除の申し出の窓口（site.config.json の corrections_contact）。文の {account} を X のアカウントへのリンクにする。文末の「。」は呼ぶ側で
export const contactHtml = (c) =>
  c ? esc(c.text).replace("{account}", `<a href="${esc(c.url)}" target="_blank" rel="noopener">${esc(c.account)}</a>`) : "";

/**
 * 23区の比較の表・棒グラフの区の名前（表示だけ。データ・MCP は正式の名前のまま）：末尾の「区」を外す（文京区 → 文京、中央区 → 中央）。
 * 外すと 1 字になる港区・北区はそのまま。区部（「区部（23区計）」も）は「区部」。23区の名前でないもの（東京都・地域・町丁など）はそのまま。
 * 区部が23区の計であることは、このサイトについて（掲載の方針）に1か所だけ書く
 */
const WARDS23 = new Set(["千代田区", "中央区", "港区", "新宿区", "文京区", "台東区", "墨田区", "江東区", "品川区", "目黒区", "大田区", "世田谷区",
  "渋谷区", "中野区", "杉並区", "豊島区", "北区", "荒川区", "板橋区", "練馬区", "足立区", "葛飾区", "江戸川区"]);
export const wardShort = (area) => {
  const s = String(area ?? "");
  if (s.startsWith("区部")) return "区部";
  return WARDS23.has(s) && s.length > 2 ? s.slice(0, -1) : s;
};

/**
 * 所在地の HTML（esc 済み）。文字は変えず、折り返す所だけを決める：町名（最初の数字の前まで）は語の途中で折り返さない（.keep）、
 * 番地（「3-4-18」「2丁目1番」など、数から空白・読点の前まで）は折り返さない（.nw）。折り返すのは町名と番地の間（<wbr>）と、番地の後の空白。
 * loose なら「日本橋○○町」の「日本橋」の後でも折り返す（列の幅を詰めたい、スマホで横にはみ出しそうな短い表）
 */
export const addrHtml = (s, loose = false) => {
  const t = String(s ?? "");
  const m = t.match(/^([^0-9０-９]+?)([0-9０-９].*)$/);
  if (!m) return esc(t);
  const rest = esc(m[2]).replace(/^[^\s、，,（）()]+/, (x) => `<span class="nw">${x}</span>`);
  const town = loose ? esc(m[1]).replace(/^(日本橋)(?=.{2,})/, "$1<wbr>") : esc(m[1]);
  return `<span class="keep">${town}</span><wbr>${rest}`;
};
