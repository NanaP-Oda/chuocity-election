"""OGP 画像（1200×630 の PNG）を作る。ogp.html を headless Chrome（一時のプロファイル）で 2 倍の大きさに撮り、半分に縮める。

  python -X utf8 ui/site_v1/tools/ogp/make_ogp.py                       既定の案（d）を src/static/ogp.png に
  python -X utf8 ui/site_v1/tools/ogp/make_ogp.py --variants a b c d --out-dir <場所>   案を並べて撮る（src は書かない）。
                                          あわせて真ん中の正方形で切った見え方 crop_sq_<案>.png も書く

- Python は playwright の入ったもの。Chrome は channel="chrome"
- 字が安全な範囲からはみ出したら止める。案 d（既定）は真ん中の正方形（左右 285px を除く 630px 幅）の内側からさらに 20px・上下 40px、
  a〜c は左右 80px・上下 40px の内側（真ん中の正方形で切られると左右が切れる）
- 画像は render.mjs が中身のハッシュの名前（assets/ogp-<ハッシュ>.png）で dist に置く。変えたら build.py で作り直す
"""
from __future__ import annotations

import argparse
import io
import sys
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
SRC_PNG = HERE.parent.parent / "src" / "static" / "ogp.png"
W, H = 1200, 630
SQ = (W - H) // 2  # 真ん中の正方形の左の端（285）
# 字を置いてよい範囲（左, 上, 右, 下）
SAFE = {"d": (SQ + 20, 40, W - SQ - 20, H - 40)}
SAFE_WIDE = (80, 40, W - 80, H - 40)


def shoot(page, v: str) -> Image.Image:
    page.goto((HERE / "ogp.html").as_uri() + f"?v={v}")
    page.evaluate("document.fonts.ready")
    # 字の範囲は Range で測る（中央揃えの段落は箱が広くても字は真ん中にあるので、箱ではなく字そのものの範囲）
    out = page.evaluate("""([x0, y0, x1, y1]) => [...document.querySelectorAll('.name, .unofficial, .lead, .elec, .url')]
      .map(e => { const g = document.createRange(); g.selectNodeContents(e);
                  const r = e.classList.contains('unofficial') ? e.getBoundingClientRect() : g.getBoundingClientRect();
                  return [e.className, r, e.scrollWidth > e.clientWidth]; })
      .filter(([c, r, ov]) => ov || r.left < x0 || r.right > x1 || r.top < y0 || r.bottom > y1)
      .map(([c, r]) => `${c} ${Math.round(r.left)},${Math.round(r.top)}-${Math.round(r.right)},${Math.round(r.bottom)}`)""",
                        list(SAFE.get(v, SAFE_WIDE)))
    if out:
        raise SystemExit(f"案 {v}: 安全な範囲からはみ出した: {out}")
    png = page.screenshot(clip={"x": 0, "y": 0, "width": W, "height": H}, type="png")
    img = Image.open(io.BytesIO(png)).convert("RGB")
    return img.resize((W, H), Image.LANCZOS)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--variants", nargs="*", default=["d"])
    ap.add_argument("--out-dir", default=None, help="案を書く場所（指定した時は src/static/ogp.png を書かない）")
    a = ap.parse_args()
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome", headless=True)  # 一時のプロファイル（launch は毎回新しい）
        ctx = b.new_context(viewport={"width": W, "height": H}, device_scale_factor=2)
        page = ctx.new_page()
        for v in a.variants:
            img = shoot(page, v)
            if a.out_dir:
                dst = Path(a.out_dir) / f"ogp_{v}.png"
                dst.parent.mkdir(parents=True, exist_ok=True)
                img.crop((SQ, 0, W - SQ, H)).save(Path(a.out_dir) / f"crop_sq_{v}.png", "PNG", optimize=True)
            else:
                dst = SRC_PNG
                dst.parent.mkdir(parents=True, exist_ok=True)
            img.save(dst, "PNG", optimize=True)
            print(f"{v} → {dst}（{dst.stat().st_size / 1024:.0f}KB）")
        b.close()


if __name__ == "__main__":
    sys.exit(main())
