#!/usr/bin/env python3
"""Put the exported pieces together into one screen, like an engine would.

This stands in for the engine in the example only, so the compare step can
run without Roblox, Unity, Godot or Unreal. In a real project you build the
screen in your engine and take a screenshot instead.

    python build_screen.py ui_out built_screen.png
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                                "skills", "ui-forger", "scripts"))
from preview_slices import nine_slice  # noqa: E402

# where each piece sits on the 640x360 mockup: name -> (x, y, width, height)
LAYOUT = {
    "panel_main": (120, 40, 401, 261),
    "btn_buy": (240, 226, 161, 57),
    "icon_coin": (560, 10, 45, 45),
}


def main(folder, out):
    with open(os.path.join(folder, "ui_kit.json")) as f:
        kit = {p["name"]: p for p in json.load(f)["pieces"]}
    screen = Image.new("RGBA", (640, 360), (24, 28, 40, 255))
    for name, (x, y, w, h) in LAYOUT.items():
        p = kit[name]
        img = Image.open(os.path.join(folder, p["file"])).convert("RGBA")
        if "nine_slice_LTRB" in p:
            img = nine_slice(img, p["nine_slice_LTRB"], (w, h))
        else:
            img = img.resize((w, h), Image.LANCZOS)
        screen.alpha_composite(img, (x, y))
    screen.convert("RGB").save(out)
    print(f"Saved {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "ui_out", sys.argv[2] if len(sys.argv) > 2 else "built_screen.png")
