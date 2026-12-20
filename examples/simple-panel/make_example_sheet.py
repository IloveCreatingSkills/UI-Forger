#!/usr/bin/env python3
"""Draw the two example images used in examples/simple-panel.

They stand in for what you would get from an image generator:
- example_mockup.png: the whole screen as the player should see it (the target)
- example_sheet.png: the same pieces alone on plain white, ready to cut
  (a panel, a button in normal and pressed state, a coin icon)
Both are drawn with Pillow at 4x and scaled down, so edges are soft like real art.

    python make_example_sheet.py
"""
import sys

from PIL import Image, ImageDraw

S = 4  # draw big, then scale down for soft edges


def box(d, xy, radius, fill, outline, width):
    d.rounded_rectangle([v * S for v in xy], radius=radius * S, fill=fill, outline=outline, width=width * S)


def mockup(path):
    big = Image.new("RGB", (640 * S, 360 * S), (24, 28, 40))
    d = ImageDraw.Draw(big)
    box(d, (120, 40, 520, 300), 26, (31, 45, 99), (12, 12, 20), 6)
    box(d, (132, 52, 508, 288), 18, None, (226, 182, 64), 3)
    box(d, (240, 226, 400, 282), 22, (70, 180, 90), (12, 12, 20), 5)
    d.rectangle([256 * S, 238 * S, 384 * S, 248 * S], fill=(120, 215, 135))
    d.ellipse([560 * S, 10 * S, 604 * S, 54 * S], fill=(244, 200, 46), outline=(12, 12, 20), width=3 * S)
    d.ellipse([573 * S, 23 * S, 591 * S, 41 * S], outline=(170, 125, 15), width=2 * S)
    big.resize((640, 360), Image.LANCZOS).save(path)
    print(f"Saved {path}")


def sheet(path):
    big = Image.new("RGB", (640 * S, 360 * S), (255, 255, 255))
    d = ImageDraw.Draw(big)
    # panel: dark navy fill, black outer line, gold inner trim
    box(d, (30, 30, 330, 250), 26, (31, 45, 99), (12, 12, 20), 6)
    box(d, (42, 42, 318, 238), 18, None, (226, 182, 64), 3)
    # button, normal and pressed (pressed is darker)
    box(d, (380, 30, 600, 100), 22, (70, 180, 90), (12, 12, 20), 5)
    d.rectangle([396 * S, 42 * S, 584 * S, 52 * S], fill=(120, 215, 135))  # glossy highlight strip
    box(d, (380, 130, 600, 200), 22, (45, 135, 62), (12, 12, 20), 5)
    # coin icon (not stretchable)
    d.ellipse([440 * S, 240 * S, 530 * S, 330 * S], fill=(244, 200, 46), outline=(12, 12, 20), width=5 * S)
    d.ellipse([466 * S, 266 * S, 504 * S, 304 * S], outline=(170, 125, 15), width=4 * S)
    big.resize((640, 360), Image.LANCZOS).save(path)
    print(f"Saved {path}")


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else "."
    mockup(f"{folder}/example_mockup.png")
    sheet(f"{folder}/example_sheet.png")
