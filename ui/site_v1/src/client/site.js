// ブラウザで動くのはここだけ。ページの中身は前もって HTML に書いてあるので、JS が無くても読める。
// JS がするのは：根拠のバルーン／質問と答弁の原文を開いた時に読む／検索（トップ）／議案の絞り込み（議案の一覧）
//              ／最初に開いた時のお断り（モーダル）／スマホのメニューの引き出し／ページ内の目次の「今見ている節」
//              ／PC の左のパネルの幅（区分線）／表がはみ出す時だけ「横にスクロールできます」と区切りの線を出す
// このファイルは外のサーバーには何も送らない（検索も data/search.json をこのサイトから読んで、ブラウザの中で引く）。Cookie は使わない。
// 覚えておくのは「お断りを今後表示しない」と「左のパネルの幅」だけで、この端末の localStorage に置く。
// アクセス解析（Google アナリティクス）を使う時は、別のファイル ga.js と Google の gtag.js が読み込まれる（このファイルとは別）。
import { RemarkText } from "./components/RemarkText.js";
import { esc } from "./components/util.js";

const ROOT = document.body.dataset.root || "";

// ---------------------------------------------------------------- 原文（details[data-remarks]）を開いたら読む
function wireRemarks() {
  document.addEventListener("toggle", async (ev) => {
    const el = ev.target;
    if (!(el instanceof HTMLDetailsElement) || !el.open || !el.dataset.remarks || el.dataset.loaded) return;
    const file = el.dataset.remarks;
    const body = el.querySelector(".remarks__body");
    if (!/^remarks\/P\d{4}\/SP\d{6}\.json$/.test(file)) {
      body.innerHTML = `<p class="small">原文は掲載していません。</p>`;
      return;
    }
    el.dataset.loaded = "1";
    try {
      const res = await fetch(`${ROOT}data/${file}`);
      if (!res.ok) throw new Error(`${res.status}`);
      body.innerHTML = RemarkText(await res.json());
    } catch (err) {
      delete el.dataset.loaded;
      body.innerHTML = `<p class="small">原文を読み込めませんでした（${esc(err.message)}）。</p>`;
    }
  }, true);
}

// ---------------------------------------------------------------- 発言の場所（#SP000001）へ：閉じている年・行を開いてから、そこへ動く
// 公約の「議会で取り上げた記録」から、同じページの一般質問・委員会での質疑の行へ飛ぶ時に使う（12/28 B42）
function openSpeech(id) {
  if (!/^SP\d{6}$/.test(id)) return false;
  const el = document.getElementById(id);
  if (!el) return false;
  for (let d = el.parentElement?.closest("details"); d; d = d.parentElement?.closest("details")) d.open = true;
  const own = el instanceof HTMLDetailsElement ? el : el.querySelector("details.remarks");
  if (own) own.open = true;
  el.scrollIntoView();
  return true;
}
function wireSpeechLinks() {
  document.addEventListener("click", (ev) => {
    const id = ev.target.closest?.('a[href^="#SP"]')?.getAttribute("href").slice(1);
    if (id && openSpeech(id)) { ev.preventDefault(); history.pushState(null, "", `#${id}`); }
  });
  const now = () => openSpeech(location.hash.slice(1));
  window.addEventListener("hashchange", now);
  window.addEventListener("popstate", now);
  now();
}

// ---------------------------------------------------------------- 根拠のバルーン（components/Tip.js）
// PC はホバー・フォーカス、スマホはタップで開閉。外をタップ・Esc・スクロールで閉じる。
// 表の横スクロールの箱に切られないよう、バルーンは画面に対して置く（position: fixed）
function wireTips() {
  const place = (tip) => {
    const btn = tip.querySelector(".tip__btn"), body = tip.querySelector(".tip__body");
    const r = btn.getBoundingClientRect(), vw = document.documentElement.clientWidth, vh = window.innerHeight;
    body.style.left = "0px"; body.style.top = "0px";
    const w = body.offsetWidth, h = body.offsetHeight;
    const left = Math.max(12, Math.min(r.left, vw - w - 12));
    const top = r.bottom + 6 + h <= vh - 8 ? r.bottom + 6 : Math.max(8, r.top - h - 6);
    body.style.left = `${left}px`; body.style.top = `${top}px`;
  };
  const open = (tip) => {
    closeAll(tip);
    tip.classList.add("is-open");
    tip.querySelector(".tip__btn")?.setAttribute("aria-expanded", "true");
    place(tip);
  };
  const close = (tip) => { tip.classList.remove("is-open"); tip.querySelector(".tip__btn")?.setAttribute("aria-expanded", "false"); };
  const closeAll = (except) => document.querySelectorAll(".tip.is-open").forEach((t) => { if (t !== except) close(t); });
  const hover = window.matchMedia("(hover: hover)").matches;
  document.addEventListener("click", (ev) => {
    const btn = ev.target.closest?.(".tip__btn");
    if (btn) {
      const tip = btn.parentElement;
      if (tip.classList.contains("is-open") && !hover) close(tip); else open(tip);
      return;
    }
    if (!ev.target.closest?.(".tip__body")) closeAll(null);
  });
  if (hover) {
    let timer = null; // 印からバルーンへマウスを動かす間に閉じないよう、閉じるのは少し待つ
    document.addEventListener("mouseover", (ev) => {
      const tip = ev.target.closest?.(".tip");
      if (!tip) return;
      clearTimeout(timer);
      if (!tip.classList.contains("is-open")) open(tip);
    });
    document.addEventListener("mouseout", (ev) => {
      const tip = ev.target.closest?.(".tip");
      if (tip && !tip.contains(ev.relatedTarget)) timer = setTimeout(() => close(tip), 250);
    });
  }
  document.addEventListener("focusin", (ev) => {
    const tip = ev.target.closest?.(".tip");
    if (tip && ev.target.matches?.(":focus-visible")) open(tip);
  });
  document.addEventListener("keydown", (ev) => { if (ev.key === "Escape") closeAll(null); });
  window.addEventListener("scroll", () => closeAll(null), { passive: true, capture: true });
  window.addEventListener("resize", () => closeAll(null));
}

// ---------------------------------------------------------------- 検索（トップ）
// 文字のゆれを減らす：全角英数→半角、カタカナ→ひらがな、空白を消す、小文字に
export const norm = (s) => String(s ?? "")
  .normalize("NFKC")
  .replace(/[ァ-ヶ]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0x60))
  .replace(/\s+/g, "")
  .toLowerCase();

function wireSearch() {
  const form = document.querySelector("form[data-search]");
  if (!form) return;
  const input = form.querySelector("input");
  const out = document.getElementById("search-out");
  let idx = null;
  const load = async () => {
    if (idx) return idx;
    const res = await fetch(`${ROOT}data/search.json`);
    const j = await res.json();
    j.members.forEach((m) => { m._k = norm([m.name, m.kana, m.faction, ...(m.past || [])].join(" ")); m._n = norm(m.name + m.kana); });
    j.factions.forEach((f) => { f._k = norm(f.name); });
    j.bills.forEach((b) => { b._k = norm([b.t, b.n, b.s].join(" ")); });
    idx = j;
    return idx;
  };
  const ymd = (s) => (s ? s.replace(/^(\d{4})-0?(\d+)-0?(\d+)$/, "$1.$2.$3") : "");
  const render = async () => {
    const q = norm(input.value);
    if (!q) { out.innerHTML = ""; return; }
    const j = await load();
    const terms = q.split(/[,、・]/).filter(Boolean);
    const hit = (k) => terms.every((t) => k.includes(t));
    const ms = j.members.filter((m) => hit(m._k));
    const fs = j.factions.filter((f) => hit(f._k));
    const bs = j.bills.filter((b) => hit(b._k));
    const name = Object.fromEntries(j.members.map((m) => [m.id, m.name]));
    const link = (p, t) => `<a href="${ROOT}${p}">${esc(t)}</a>`;
    const parts = [];
    if (ms.length) parts.push(`<h3>議員 <span class="count">${ms.length}人</span></h3><div class="tbl tbl--plain"><table class="t-sm"><thead><tr><th>氏名</th><th>会派</th></tr></thead><tbody>${ms.map((m) =>
      `<tr><td>${link(`giin/${m.id}.html`, m.name)} <span class="muted">${esc(m.kana)}</span></td><td>${esc(m.faction ?? "")}${m.past?.length ? `<div class="cell-note">前：${esc(m.past.join("・"))}</div>` : ""}</td></tr>`).join("")}</tbody></table></div>`);
    if (fs.length) parts.push(`<h3>会派 <span class="count">${fs.length}</span></h3><div class="tbl tbl--plain"><table class="t-sm"><thead><tr><th>会派</th><th>議員</th></tr></thead><tbody>${fs.map((f) =>
      `<tr><td>${esc(f.name)}</td><td>${f.members.map((id) => link(`giin/${id}.html`, name[id])).join("、")}</td></tr>`).join("")}</tbody></table></div>`);
    if (bs.length) {
      const shown = bs.slice().reverse().slice(0, 50);
      parts.push(`<h3>議案 <span class="count">${bs.length}件${bs.length > shown.length ? `（新しい順に ${shown.length}件を表示）` : ""}</span></h3><div class="tbl tbl--plain"><table class="t-sm"><thead><tr><th>議決の日</th><th>議案</th><th>結果</th></tr></thead><tbody>${shown.map((b) =>
        `<tr><td class="nw">${esc(ymd(b.d))}</td><td>${link(`gian/${b.id}.html`, b.t)}<div class="cell-note">${esc(b.s ?? "")}${b.n ? `・${esc(b.n)}` : ""}</div></td><td class="nw">${esc(b.r)}</td></tr>`).join("")}</tbody></table></div>`);
    }
    out.innerHTML = parts.length ? parts.join("") : `<p class="small">該当する結果はありませんでした。</p>`;
  };
  let t = null;
  input.addEventListener("input", () => { clearTimeout(t); t = setTimeout(render, 120); });
  form.addEventListener("submit", (ev) => { ev.preventDefault(); render(); });
  if (input.value) render();
}

// ---------------------------------------------------------------- 議案の絞り込み（議案の一覧）
function wireBillFilter() {
  const form = document.querySelector('form[data-filter="bills"]');
  if (!form) return;
  const idx = JSON.parse(document.getElementById("bills-index").textContent).map(norm);
  const rows = [...document.querySelectorAll("tr.bill-row")];
  const input = document.getElementById("bq"), split = document.getElementById("bsplit"), count = document.getElementById("bcount");
  const apply = () => {
    const terms = norm(input.value).split(/[,、・]/).filter(Boolean);
    let n = 0;
    rows.forEach((tr, i) => {
      const ok = terms.every((t) => idx[i].includes(t)) && (!split.checked || tr.classList.contains("is-split"));
      tr.hidden = !ok;
      if (ok) n++;
    });
    count.textContent = `${n.toLocaleString("ja-JP")}件`;
  };
  input.addEventListener("input", apply);
  split.addEventListener("change", apply);
  form.addEventListener("submit", (ev) => ev.preventDefault());
}

// ---------------------------------------------------------------- 最初に開いた時のお断り（<dialog id="notice">）
// 「今後表示しない」にチェックして閉じたら localStorage に覚えて、次から出さない。
// チェックしないで閉じた時は、同じタブの中では出さない（sessionStorage）。次に開いた時はまた出す。
function wireNotice() {
  const dlg = document.getElementById("notice");
  if (!dlg || typeof dlg.showModal !== "function") return;
  const KEY = "notice-hidden-v1", SKEY = "notice-seen-v1";
  const get = (st, k) => { try { return st.getItem(k); } catch { return null; } };
  const set = (st, k, v) => { try { st.setItem(k, v); } catch { /* 保存できない環境では毎回出す */ } };
  if (get(localStorage, KEY) === "1" || get(sessionStorage, SKEY) === "1") return;
  dlg.addEventListener("close", () => {
    if (document.getElementById("notice-hide")?.checked) set(localStorage, KEY, "1");
    set(sessionStorage, SKEY, "1");
  });
  dlg.showModal();
  dlg.querySelector(".modal__ok")?.focus();
}

// ---------------------------------------------------------------- スマホのメニュー（左のパネルを引き出しにする）
// JS が無い時は #sidenav への移動（:target）で開く。JS があれば、ボタンで開閉・Esc・外を押すと閉じる・フォーカスを中へ
function wireDrawer() {
  const btn = document.querySelector(".site-header__menu");
  const nav = document.getElementById("sidenav");
  if (!btn || !nav) return;
  const open = () => {
    nav.classList.add("is-open"); btn.setAttribute("aria-expanded", "true");
    (nav.querySelector('[aria-current="page"]') || nav.querySelector("a, summary"))?.focus();
  };
  const close = (back = true) => {
    if (!nav.classList.contains("is-open")) return;
    nav.classList.remove("is-open"); btn.setAttribute("aria-expanded", "false");
    if (back) btn.focus();
  };
  btn.addEventListener("click", (ev) => { ev.preventDefault(); nav.classList.contains("is-open") ? close() : open(); });
  nav.querySelector(".sidenav__close")?.addEventListener("click", (ev) => { ev.preventDefault(); close(); });
  document.querySelector(".sidenav__backdrop")?.addEventListener("click", (ev) => { ev.preventDefault(); close(); });
  document.addEventListener("keydown", (ev) => { if (ev.key === "Escape") close(); });
  // メニューの中のリンクで移動したら閉じる（同じページの中の #… へ動く時のため）
  nav.addEventListener("click", (ev) => { if (ev.target.closest("a[href]") && !ev.target.closest(".sidenav__close")) close(false); });
}

// ---------------------------------------------------------------- 左のパネルと本文の間の区分線（PC の幅だけ）
// ドラッグ（pointer events）・←→キー（Shift で大きく、Home／End で端まで）で幅を変える。ダブルクリック・Enter で既定の幅に戻す。
// 幅は CSS 変数 --side-w（<html> に置く）。覚えるのは localStorage の side-w-v1（どのページでも同じ幅。描く前に当てるのは sidew.js）。
// 幅の上限・下限は CSS の clamp() と同じ：180px 〜 min(560px, 画面の半分, 画面−520px)
function wireResizer() {
  const sep = document.querySelector(".shell__sep");
  const nav = document.getElementById("sidenav");
  if (!sep || !nav) return;
  const KEY = "side-w-v1", DEF = 252, MIN = 180;
  const root = document.documentElement;
  const maxW = () => Math.max(MIN, Math.min(560, window.innerWidth / 2, window.innerWidth - 520));
  const clamp = (w) => Math.round(Math.min(maxW(), Math.max(MIN, w)));
  const saved = () => { try { return parseInt(localStorage.getItem(KEY), 10) || null; } catch { return null; } };
  const save = (w) => { try { w == null ? localStorage.removeItem(KEY) : localStorage.setItem(KEY, String(w)); } catch { /* 保存できない環境では、このページの中だけ */ } };
  const sync = () => { // 読み上げ用の今の値・上限
    sep.setAttribute("aria-valuemax", String(Math.round(maxW())));
    sep.setAttribute("aria-valuenow", String(clamp(saved() ?? DEF)));
  };
  const apply = (w) => {
    if (w == null) root.style.removeProperty("--side-w"); else root.style.setProperty("--side-w", `${w}px`);
    sync();
  };
  const cur = () => Math.round(nav.getBoundingClientRect().width) || clamp(saved() ?? DEF);

  let drag = null; // { id, x, w, last }
  sep.addEventListener("pointerdown", (ev) => {
    if (ev.button !== 0) return;
    ev.preventDefault();
    sep.setPointerCapture(ev.pointerId);
    drag = { id: ev.pointerId, x: ev.clientX, w: cur(), last: null };
    root.classList.add("is-resizing"); sep.classList.add("is-drag");
  });
  sep.addEventListener("pointermove", (ev) => {
    if (!drag || ev.pointerId !== drag.id) return;
    const w = clamp(drag.w + ev.clientX - drag.x);
    if (w === drag.last) return;
    drag.last = w;
    root.style.setProperty("--side-w", `${w}px`);
    sep.setAttribute("aria-valuenow", String(w));
  });
  const end = (ev) => {
    if (!drag || ev.pointerId !== drag.id) return;
    if (drag.last != null) { save(drag.last); apply(drag.last); }
    drag = null;
    root.classList.remove("is-resizing"); sep.classList.remove("is-drag");
  };
  sep.addEventListener("pointerup", end);
  sep.addEventListener("pointercancel", end);
  sep.addEventListener("lostpointercapture", end);
  sep.addEventListener("dblclick", () => { save(null); apply(null); });
  sep.addEventListener("keydown", (ev) => {
    const step = ev.shiftKey ? 48 : 16;
    let w = null;
    if (ev.key === "ArrowLeft") w = cur() - step;
    else if (ev.key === "ArrowRight") w = cur() + step;
    else if (ev.key === "Home") w = MIN;
    else if (ev.key === "End") w = maxW();
    else if (ev.key === "Enter") { ev.preventDefault(); save(null); apply(null); return; }
    else return;
    ev.preventDefault();
    w = clamp(w);
    save(w); apply(w);
  });
  // ほかのタブで幅を変えた時は、こちらにも当てる
  window.addEventListener("storage", (ev) => { if (ev.key === KEY) apply(saved()); });
  window.addEventListener("resize", sync);
  sync();
  sep.classList.add("is-on");
}

// ---------------------------------------------------------------- ページ内の目次：今見ている節に色を付ける
function wireScrollSpy() {
  const nav = document.querySelector(".pagenav");
  const links = [...document.querySelectorAll(".pagenav a[href^='#']")];
  if (!nav || !links.length) return;
  const items = links.map((a) => [a, document.getElementById(a.getAttribute("href").slice(1))]).filter(([, s]) => s);
  let last = null, queued = false;
  // 目次の下の線より上に頭が来た節のうち、いちばん下のもの＝今見ている節
  const update = () => {
    queued = false;
    const line = nav.getBoundingClientRect().bottom + 24;
    let cur = items[0];
    for (const it of items) if (it[1].getBoundingClientRect().top <= line) cur = it;
    if (cur[0] === last) return;
    last?.classList.remove("is-active");
    cur[0].classList.add("is-active");
    last = cur[0];
    const box = nav.querySelector(".pagenav__in"); // 目次が横にあふれている時は、今の節が見えるように横だけ動かす
    const a = cur[0];
    if (box && (a.offsetLeft < box.scrollLeft || a.offsetLeft + a.offsetWidth > box.scrollLeft + box.clientWidth)) {
      box.scrollLeft = a.offsetLeft - 16;
    }
  };
  window.addEventListener("scroll", () => { if (!queued) { queued = true; requestAnimationFrame(update); } }, { passive: true });
  update();
}

// ---------------------------------------------------------------- コピーのボタン（MCP の接続先）
function wireCopy() {
  document.addEventListener("click", async (ev) => {
    const btn = ev.target.closest?.("[data-copy]");
    if (!btn) return;
    const el = document.getElementById(btn.dataset.copy);
    if (!el) return;
    try {
      await navigator.clipboard.writeText(el.textContent.trim());
      btn.textContent = "コピーしました";
    } catch {
      const r = document.createRange(); r.selectNodeContents(el);
      const s = getSelection(); s.removeAllRanges(); s.addRange(r);
      btn.textContent = "選択しました";
    }
    setTimeout(() => { btn.textContent = "コピー"; }, 2000);
  });
}

// ---------------------------------------------------------------- #… が開閉（details）を指す時は開く（「数え方へ」など）
function wireOpenTarget() {
  const openIt = () => {
    const id = decodeURIComponent(location.hash.slice(1));
    const el = id && document.getElementById(id);
    if (el instanceof HTMLDetailsElement) { el.open = true; el.scrollIntoView(); }
  };
  window.addEventListener("hashchange", openIt);
  openIt();
}

// ---------------------------------------------------------------- 表（DataTable）：はみ出している時だけ、横スクロールの案内と残す列の区切りの線を出す
// 「順位｜区」の表は、2 列目（区）を 1 列目（順位）の幅だけ右に残す（--stick-l）。開閉の中の表は、開いた時に測る（ResizeObserver）
function wireTables() {
  const boxes = [...document.querySelectorAll(".tbl")];
  if (!boxes.length) return;
  const sync = (box) => {
    if (!box || !box.clientWidth) return;
    const over = box.scrollWidth > box.clientWidth + 1;
    box.classList.toggle("is-over", over);
    const hint = box.previousElementSibling;
    if (hint && hint.classList.contains("tbl-hint")) hint.classList.toggle("is-fit", !over);
    const t = box.querySelector("table.t-stick2");
    const c = t && t.rows[0] && t.rows[0].cells[0];
    if (c) t.style.setProperty("--stick-l", `${c.getBoundingClientRect().width}px`);
  };
  if ("ResizeObserver" in window) {
    const ro = new ResizeObserver((es) => es.forEach((e) => sync(e.target.closest(".tbl"))));
    boxes.forEach((b) => { ro.observe(b); const t = b.querySelector("table"); if (t) ro.observe(t); });
  }
  const all = () => boxes.forEach(sync);
  window.addEventListener("resize", all);
  all();
}

wireNotice();
wireDrawer();
wireResizer();
wireOpenTarget();
wireCopy();
wireScrollSpy();
wireRemarks();
wireSpeechLinks();
wireTips();
wireSearch();
wireBillFilter();
wireTables();
