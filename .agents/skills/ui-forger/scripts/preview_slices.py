#!/usr/bin/env python3
"""UI Forger 9-slice preview: see how each piece stretches before you open an engine.

    python preview_slices.py ui_out/ui_kit.json --out ui_out/_stretch_preview.png

Reads ui_kit.json from slice_ui.py export and draws every 9-sliced piece at
its own size and stretched wide, tall and big, on a checker background.
Corners and borders must look the same in every copy. If a corner is cut,
smeared or doubled, fix that piece's margins ("slice": [l, t, r, b] in the
spec) and export again.

It copies the engines' plain 9-slice: corners fixed, edges and middle
stretched (no tiling). Pieces without 9-slice are skipped.
"""
import argparse
import json
import os
import sys

try:
    from PIL import Image, ImageDraw
except ImportError:
    sys.exit("Pillow is missing. Install it with: python -m pip install pillow")


def nine_slice(img, margins, size):
    """Draw `img` at `size` with fixed corners, like an engine's 9-slice."""
    l, t, r, b = margins
    w, h = img.size
    W, H = max(size[0], l + r + 1), max(size[1], t + b + 1)
    out = Image.new("RGBA", (W, H))
    cols = [(0, l, 0, l), (l, w - r, l, W - r), (w - r, w, W - r, W)]
    rows = [(0, t, 0, t), (t, h - b, t, H - b), (h - b, h, H - b, H)]
    for sx0, sx1, dx0, dx1 in cols:
        for sy0, sy1, dy0, dy1 in rows:
            if sx1 > sx0 and sy1 > sy0 and dx1 > dx0 and dy1 > dy0:
                part = img.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.BILINEAR)
                out.paste(part, (dx0, dy0))
    return out


def checker(size, step=12):
    bg = Image.new("RGBA", size, (52, 52, 58, 255))
    d = ImageDraw.Draw(bg)
    for y in range(0, size[1], step):
        for x in range(0, size[0], step):
            if (x // step + y // step) % 2:
                d.rectangle([x, y, x + step - 1, y + step - 1], fill=(70, 70, 78, 255))
    return bg


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("kit", help="ui_kit.json written by slice_ui.py export")
    ap.add_argument("--out", default=None, help="default: _stretch_preview.png next to ui_kit.json")
    a = ap.parse_args()
    folder = os.path.dirname(os.path.abspath(a.kit))
    with open(a.kit) as f:
        kit = json.load(f)
    rows = []
    for p in kit["pieces"]:
        m = p.get("nine_slice_LTRB")
        if not m:
            continue
        img = Image.open(os.path.join(folder, p["file"])).convert("RGBA")
        w, h = img.size
        base = max(w, h, m[0] + m[2] + 40, m[1] + m[3] + 40)
        sizes = [(w, h), (base * 3, m[1] + m[3] + 24), (m[0] + m[2] + 24, base * 2), (base * 2, base * 2)]
        rows.append((p["name"], [nine_slice(img, m, s) for s in sizes]))
    if not rows:
        sys.exit("No 9-sliced pieces in this ui_kit.json (set \"slice\": true in the spec and export again).")
    gap, label_h = 16, 18
    width = max(sum(t.size[0] for t in tiles) + gap * (len(tiles) + 1) for _, tiles in rows)
    height = sum(max(t.size[1] for t in tiles) + label_h + gap for _, tiles in rows) + gap
    sheet = checker((width, height))
    d = ImageDraw.Draw(sheet)
    y = gap
    for name, tiles in rows:
        d.text((gap, y), f"{name}  (own size | wide | tall | big)", fill=(235, 235, 235, 255))
        y += label_h
        x = gap
        for t in tiles:
            sheet.alpha_composite(t, (x, y))
            x += t.size[0] + gap
        y += max(t.size[1] for t in tiles) + gap
    out = a.out or os.path.join(folder, "_stretch_preview.png")
    sheet.convert("RGB").save(out)
    print(f"Saved {out} ({len(rows)} pieces). Corners and borders must look the same in every copy.")


if __name__ == "__main__":
    main()
