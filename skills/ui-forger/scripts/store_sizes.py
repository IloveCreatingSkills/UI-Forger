#!/usr/bin/env python3
"""UI Forger store art: make thumbnails and icons at common store sizes.

    python store_sizes.py art.png --preset roblox --out store
    python store_sizes.py art.png --size 920x430 --size 462x174 --out store

Each output is centre-cropped to the target shape (no stretching), then
resized. Keep important things (title, character) near the centre of the art.
Sizes change sometimes: check the store's own guidelines before uploading.

App Store icons may not be transparent, so `app_store_icon` is flattened onto
--bg (white unless you pick a colour). Use --bg to flatten every output.
"""
import argparse
import os
import sys

try:
    from PIL import Image, ImageOps
except ImportError:
    sys.exit("Pillow is missing. Install it with: python -m pip install pillow")

PRESETS = {
    "roblox": {"thumbnail": (1920, 1080), "icon": (512, 512), "badge": (512, 512),
               "gamepass": (512, 512)},
    "steam": {"header_capsule": (920, 430), "small_capsule": (462, 174),
              "main_capsule": (1232, 706), "vertical_capsule": (748, 896),
              "library_capsule": (600, 900), "library_hero": (3840, 1240)},
    "itch": {"cover": (630, 500)},
    "google_play": {"icon": (512, 512), "feature_graphic": (1024, 500)},
    "app_store": {"icon": (1024, 1024)},
    "youtube": {"thumbnail": (1280, 720)},
}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("image")
    ap.add_argument("--preset", action="append", default=[], choices=sorted(PRESETS))
    ap.add_argument("--size", action="append", default=[], help="WIDTHxHEIGHT")
    ap.add_argument("--out", default="store")
    ap.add_argument("--bg", default=None, help="#RRGGBB: flatten transparent art onto this colour")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    src = Image.open(a.image).convert("RGBA")
    jobs = []
    for p in a.preset:
        jobs += [(f"{p}_{k}", v) for k, v in PRESETS[p].items()]
    for s in a.size:
        w, h = (int(v) for v in s.lower().split("x"))
        jobs.append((f"custom_{w}x{h}", (w, h)))
    if not jobs:
        sys.exit("Give at least one --preset or --size")
    for name, size in jobs:
        # the crop keeps the target shape, so the source is scaled by the larger ratio
        grow = max(size[0] / src.size[0], size[1] / src.size[1])
        if grow > 1.01:
            print(f"  note: {name} {size[0]}x{size[1]} needs the art scaled up {grow:.1f}x (blurrier); "
                  f"make the source bigger if you can")
        out = ImageOps.fit(src, size, Image.LANCZOS)
        bg = a.bg or ("#FFFFFF" if name == "app_store_icon" else None)
        if bg:
            flat = Image.new("RGBA", size, parse_color(bg) + (255,))
            flat.alpha_composite(out)
            out = flat.convert("RGB")
        path = os.path.join(a.out, f"{name}.png")
        out.save(path, optimize=True)
        kb = os.path.getsize(path) / 1024
        print(f"{path}  {size[0]}x{size[1]}  {kb:.0f} KB")
        if name.startswith("youtube") and kb > 2048:
            print("  note: YouTube thumbnails must be under 2 MB; save it as JPG in an image editor")


def parse_color(text):
    text = text.lstrip("#")
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


if __name__ == "__main__":
    main()
