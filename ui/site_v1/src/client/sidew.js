// 左のパネルの幅（区分線で動かした幅）を、ページを描く前に当てる。head で読む小さな JS（module ではない）。
// 覚えた幅が無い・読めない時は何もしない（CSS の既定の 252px のまま）。幅の上限・下限は CSS の clamp() でも押さえている。
(function () {
  try {
    var w = parseInt(localStorage.getItem("side-w-v1"), 10);
    if (w >= 180 && w <= 4000) document.documentElement.style.setProperty("--side-w", w + "px");
  } catch (e) { /* 保存できない環境では既定の幅 */ }
})();
