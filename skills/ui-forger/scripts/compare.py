#!/usr/bin/env python3
"""UI Forger check: put the mockup and a screenshot of the built UI side by side.

    python compare.py mockup.png screenshot.png --out compare.png

Writes compare.png (mockup | built | difference) and prints how much of the
screen differs and where. The number is only a hint: always look at the
picture. Big red areas in the difference panel are the places to fix first.
"""
import argparse
import sys

try:
    from PIL import Image, ImageChops, ImageDraw, ImageOps, ImageStat
except ImportError:
    sys.exit("Pillow is missing. Install it with: python -m pip install pillow")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mockup")
    ap.add_argument("built")
    ap.add_argument("--out", default="compare.png")
    ap.add_argument("--width", type=int, default=640, help="width of each panel")
    a = ap.parse_args()

    m = Image.open(a.mockup).convert("RGB")
    b = Image.open(a.built).convert("RGB")
    h = round(m.size[1] * a.width / m.size[0])
    m = m.resize((a.width, h), Image.LANCZOS)
    ma, ba = m.size[0] / m.size[1], b.size[0] / b.size[1]
    if abs(ba / ma - 1) <= 0.01:
        b = b.resize((a.width, h), Image.LANCZOS)  # same shape: scale only
    else:
        print(f"note: the screenshot's shape ({b.size[0]}x{b.size[1]}) differs from the mockup's; "
              "it was centre-cropped to match. Take it at the mockup's aspect ratio for a fair check.")
        b = ImageOps.fit(b, (a.width, h), Image.LANCZOS)  # same aspect, centre crop

    diff = ImageChops.difference(m, b).convert("L")
    mask = diff.point(lambda v: 255 if v > 48 else 0)
    differ = ImageStat.Stat(mask).mean[0] / 255 * 100
    box = mask.getbbox()
    heat = Image.merge("RGB", (diff.point(lambda v: min(255, v * 3)),
                               Image.new("L", diff.size, 0), Image.new("L", diff.size, 0)))
    heat = Image.blend(m.convert("L").convert("RGB"), heat, 0.7)

    sheet = Image.new("RGB", (a.width * 3 + 40, h + 30), (24, 24, 24))
    d = ImageDraw.Draw(sheet)
    for i, (img, label) in enumerate([(m, "MOCKUP"), (b, "BUILT"), (heat, "DIFFERENCE")]):
        x = 10 + i * (a.width + 10)
        sheet.paste(img, (x, 25))
        d.text((x, 6), label, fill=(230, 230, 230))
    sheet.save(a.out)
    print(f"Saved {a.out}. Area that clearly differs: {differ:.1f}% of the screen.")
    if box:
        k = Image.open(a.mockup).size[0] / a.width
        print(f"Differences sit inside x={int(box[0]*k)}..{int(box[2]*k)}, y={int(box[1]*k)}..{int(box[3]*k)} "
              f"(mockup pixels). Small pieces (an icon, a small button) can be under 2% even when "
              f"missing, so look at the DIFFERENCE panel before calling it close.")
    else:
        print("No clear differences found.")


if __name__ == "__main__":
    main()
