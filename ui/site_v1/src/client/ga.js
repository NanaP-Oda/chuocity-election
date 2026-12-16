// アクセス解析（Google アナリティクス 4）の初期化。測定 ID が設定されている時だけ、各ページの head が
// gtag.js（www.googletagmanager.com）とこのファイルを読む。ID は script の data-ga4 から受け取る
// （CSP でページの中に書いた JS を許していないため、初期化をこのファイルに置く）。
// 広告の機能（Google シグナル・広告のパーソナライズ）は使わない。IP アドレスの匿名化は GA4 では既定。
// 外へのリンクのクリックは GA4 の拡張計測で取れるので、独自のイベントは足さない。
(function () {
  var s = document.currentScript;
  var id = s && s.getAttribute("data-ga4");
  if (!id || !/^G-[A-Z0-9]+$/.test(id)) return;
  window.dataLayer = window.dataLayer || [];
  function gtag() { window.dataLayer.push(arguments); }
  window.gtag = gtag;
  gtag("js", new Date());
  gtag("config", id, { allow_google_signals: false, allow_ad_personalization_signals: false });
})();
