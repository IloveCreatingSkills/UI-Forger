#!/usr/bin/env python3
"""UI Forger slicer: cut a UI mockup image into clean, reusable PNG pieces.

Needs only Pillow (pip install pillow).

Two steps:
  1) Detect pieces and get a numbered preview:
       python slice_ui.py detect mockup.png --out ui_out
     -> ui_out/_preview.png (numbered boxes) and ui_out/_detected.json
  2) Name the pieces (edit the JSON or write your own spec) and export:
       python slice_ui.py export mockup.png --spec ui_out/_detected.json --out ui_out
     -> one transparent PNG per piece + ui_kit.json with 9-slice margins
        and ready-to-paste values for Roblox, Unity, Godot, Unreal and CSS.

Spec format (JSON): {"pieces": [{"name": "btn_buy", "box": [x, y, w, h],
                                 "slice": true}, ...]}
  "slice": true    -> find 9-slice margins automatically
  "slice": [l, t, r, b] -> use these margins (pixels, in the exported size)
  "slice": false   -> no 9-slice (icons, logos)
"""
import argparse
import json
import os
import sys
from collections import deque

try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
except ImportError:
    sys.exit("Pillow is missing. Install it with: python -m pip install pillow")

SENTINEL = (255, 0, 254)


# ---------- background removal ----------

def parse_color(text):
    text = text.lstrip("#")
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def remove_background(img, mode="auto", tolerance=24, soft_edges=True):
    """Make the background transparent.

    auto  : if the image already has a transparent corner, keep its alpha as it
            is. Otherwise flood-fill from every image border pixel that matches
            the corner colour (so the same colour inside a panel is kept).
    none  : keep the image as it is (already transparent).
    #RRGGBB: like auto, but with this background colour.

    soft_edges: un-mix the background colour from the 2 px band around each
    piece, so anti-aliased edges fade out instead of keeping a light halo.
    """
    img = img.convert("RGBA")
    if mode == "none":
        return img
    if mode == "auto" and img.getchannel("A").getpixel((0, 0)) < 16:
        print("Image already has a transparent background; using its alpha as it is.")
        return img
    rgb = img.convert("RGB")
    w, h = rgb.size
    bg = rgb.getpixel((0, 0)) if mode == "auto" else parse_color(mode)

    def close(c):
        return all(abs(a - b) <= tolerance for a, b in zip(c, bg))

    filled = rgb.copy()
    seeds = [(x, 0) for x in range(0, w, 4)] + [(x, h - 1) for x in range(0, w, 4)]
    seeds += [(0, y) for y in range(0, h, 4)] + [(w - 1, y) for y in range(0, h, 4)]
    for s in seeds:
        px = filled.getpixel(s)
        if px != SENTINEL and close(px):
            ImageDraw.floodfill(filled, s, SENTINEL, thresh=tolerance)
    changed = ImageChops.difference(filled, rgb).convert("L").point(lambda v: 255 if v else 0)
    alpha = ImageChops.multiply(img.getchannel("A"), ImageChops.invert(changed))
    img.putalpha(alpha)
    if soft_edges:
        _unmix_edges(img, changed, bg)
    return img


def _unmix_edges(img, bg_mask, bg):
    """Turn background-tinted edge pixels into partly transparent pixels.

    Only pixels within 2 px of the removed background are touched. For each
    one, the nearby inside colour (F) that best explains it as "F blended
    over the background" is found, and alpha = how far along the line from
    `bg` to F it sits. Pixels that are already almost F stay exactly as they
    are, so solid borders and noisy AI art keep their real edges and only the
    soft, background-tinted fringe fades.
    """
    band = ImageChops.subtract(bg_mask.filter(ImageFilter.MaxFilter(5)), bg_mask)
    bb = band.getbbox()
    if not bb:
        return
    w, h = img.size
    src = img.copy().load()
    px = img.load()
    bpx = band.load()
    mpx = bg_mask.load()
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            if not bpx[x, y]:
                continue
            r, g, b, a = src[x, y]
            if not a:
                continue
            # pick the inside colour F that best explains this pixel as
            # "F blended with the background" (smallest leftover error)
            best_k, best_err = None, None
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    nx, ny = x + dx, y + dy
                    if not (0 <= nx < w and 0 <= ny < h) or bpx[nx, ny] or mpx[nx, ny]:
                        continue
                    f = src[nx, ny]
                    if not f[3]:
                        continue
                    fb = [f[i] - bg[i] for i in range(3)]
                    dd = fb[0] * fb[0] + fb[1] * fb[1] + fb[2] * fb[2]
                    if not dd:
                        continue
                    cb = (r - bg[0], g - bg[1], b - bg[2])
                    k = max(0.0, min(1.0, (cb[0] * fb[0] + cb[1] * fb[1] + cb[2] * fb[2]) / dd))
                    err = sum((cb[i] - k * fb[i]) ** 2 for i in range(3))
                    if best_err is None or err < best_err:
                        best_k, best_err = k, err
            if best_k is None:
                continue  # thin piece with no solid inside: leave it
            k = best_k
            if k >= 0.9:
                continue
            if k <= 0.04:
                px[x, y] = (r, g, b, 0)
                continue
            un = [min(255, max(0, round((c - (1 - k) * n) / k))) for c, n in zip((r, g, b), bg)]
            px[x, y] = (un[0], un[1], un[2], round(a * k))


# ---------- piece detection ----------

def detect_boxes(img, min_size=12, gap=3):
    """Find separate shapes on the transparent image. Returns [x, y, w, h]."""
    alpha = img.getchannel("A")
    w, h = img.size
    scale = min(1.0, 512.0 / max(w, h))
    sw, sh = max(1, int(w * scale)), max(1, int(h * scale))
    small = alpha.resize((sw, sh), Image.BILINEAR)
    data = small.load()
    seen = [[False] * sw for _ in range(sh)]
    boxes = []
    r = max(1, int(gap * scale))
    for y0 in range(sh):
        for x0 in range(sw):
            if seen[y0][x0] or data[x0, y0] < 16:
                continue
            q = deque([(x0, y0)])
            seen[y0][x0] = True
            minx = maxx = x0
            miny = maxy = y0
            while q:
                x, y = q.popleft()
                minx, maxx = min(minx, x), max(maxx, x)
                miny, maxy = min(miny, y), max(maxy, y)
                for dx in range(-r, r + 1):
                    for dy in range(-r, r + 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < sw and 0 <= ny < sh and not seen[ny][nx] and data[nx, ny] >= 16:
                            seen[ny][nx] = True
                            q.append((nx, ny))
            bx, by = int(minx / scale), int(miny / scale)
            bw, bh = int((maxx + 1) / scale) - bx, int((maxy + 1) / scale) - by
            if bw >= min_size and bh >= min_size:
                boxes.append([bx, by, bw, bh])
    # refine each box to the exact alpha bounds
    refined = []
    pad = int(1 / scale) + 2  # the downscaled search can be off by one small pixel
    for bx, by, bw, bh in boxes:
        x1, y1 = max(0, bx - pad), max(0, by - pad)
        x2, y2 = min(w, bx + bw + pad), min(h, by + bh + pad)
        bb = alpha.crop((x1, y1, x2, y2)).point(lambda v: 255 if v >= 16 else 0).getbbox()
        if bb:
            refined.append([x1 + bb[0], y1 + bb[1], bb[2] - bb[0], bb[3] - bb[1]])
    refined.sort(key=lambda b: (b[1] // 20, b[0]))
    return refined


def save_preview(img, boxes, path):
    prev = Image.new("RGBA", img.size, (40, 40, 40, 255))
    # checker so transparency is visible
    d = ImageDraw.Draw(prev)
    for y in range(0, img.size[1], 16):
        for x in range(0, img.size[0], 16):
            if (x // 16 + y // 16) % 2:
                d.rectangle([x, y, x + 15, y + 15], fill=(60, 60, 60, 255))
    prev.alpha_composite(img)
    d = ImageDraw.Draw(prev)
    for i, (x, y, w, h) in enumerate(boxes, 1):
        d.rectangle([x, y, x + w - 1, y + h - 1], outline=(255, 60, 60, 255), width=2)
        d.rectangle([x, y, x + 22, y + 14], fill=(255, 60, 60, 255))
        d.text((x + 3, y + 2), str(i), fill=(255, 255, 255, 255))
    prev.convert("RGB").save(path)


# ---------- 9-slice ----------

def _same(a, b, tol):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


def _longest_uniform_run(lines, tol):
    """Index range [start, end) of the longest run of near-identical lines."""
    best = (0, 0)
    start = 0
    for i in range(1, len(lines) + 1):
        if i == len(lines) or not all(_same(p, q, tol) for p, q in zip(lines[i], lines[start])):
            if i - start > best[1] - best[0]:
                best = (start, i)
            start = i
    return best


def find_nine_slice(piece, tol=10):
    """Return (left, top, right, bottom) margins, or None if not stretchable."""
    w, h = piece.size
    px = piece.load()
    cols = [[px[x, y] for y in range(h)] for x in range(w)]
    rows = [[px[x, y] for x in range(w)] for y in range(h)]
    cs, ce = _longest_uniform_run(cols, tol)
    rs, re_ = _longest_uniform_run(rows, tol)
    if ce - cs < 3 and re_ - rs < 3:
        return None
    left, right = (cs, w - ce) if ce - cs >= 3 else (w // 2, w - w // 2 - 1)
    top, bottom = (rs, h - re_) if re_ - rs >= 3 else (h // 2, h - h // 2 - 1)
    return [max(1, left), max(1, top), max(1, right), max(1, bottom)]


def compact(piece, m, keep=4):
    """Shrink the stretchable middle to `keep` px so the PNG stays small."""
    l, t, r, b = m
    w, h = piece.size
    if w - l - r > keep:
        mid = piece.crop((l, 0, l + keep, h))
        out = Image.new("RGBA", (l + keep + r, h))
        out.paste(piece.crop((0, 0, l, h)), (0, 0))
        out.paste(mid, (l, 0))
        out.paste(piece.crop((w - r, 0, w, h)), (l + keep, 0))
        piece, w = out, out.size[0]
    if h - t - b > keep:
        out = Image.new("RGBA", (w, t + keep + b))
        out.paste(piece.crop((0, 0, w, t)), (0, 0))
        out.paste(piece.crop((0, t, w, t + keep)), (0, t))
        out.paste(piece.crop((0, h - b, w, h)), (0, t + keep))
        piece = out
    return piece


def engine_values(size, m):
    w, h = size
    l, t, r, b = m
    return {
        "roblox_SliceCenter": f"Rect.new({l}, {t}, {w - r}, {h - b})",
        "unity_border_LBRT": [l, b, r, t],
        "godot_patch_margin_LTRB": [l, t, r, b],
        "unreal_margin_LTRB": [round(l / w, 4), round(t / h, 4), round(r / w, 4), round(b / h, 4)],
        "css_border_image": f"border-image: url(FILE) {t} {r} {b} {l} fill / {t}px {r}px {b}px {l}px stretch;",
        "gamemaker_nine_slice_LTRB": [l, t, r, b],
    }


# ---------- commands ----------

def load(args):
    img = Image.open(args.image)
    return remove_background(img, args.bg, args.tolerance, not args.hard_edges)


def cmd_detect(args):
    os.makedirs(args.out, exist_ok=True)
    img = load(args)
    boxes = detect_boxes(img, args.min_size, args.gap)
    save_preview(img, boxes, os.path.join(args.out, "_preview.png"))
    spec = {"source": os.path.basename(args.image),
            "pieces": [{"name": f"piece_{i:02d}", "box": b, "slice": False}
                       for i, b in enumerate(boxes, 1)]}
    with open(os.path.join(args.out, "_detected.json"), "w") as f:
        json.dump(spec, f, indent=2)
    print(f"Found {len(boxes)} pieces. Look at {args.out}/_preview.png, then rename them and set "
          f"\"slice\": true for panels/buttons/bars in {args.out}/_detected.json")


def cmd_export(args):
    os.makedirs(args.out, exist_ok=True)
    img = load(args)
    with open(args.spec) as f:
        spec = json.load(f)
    kit = {"source": os.path.basename(args.image), "scale": args.scale, "pieces": []}
    for p in spec["pieces"]:
        if p.get("skip"):
            continue
        x, y, w, h = p["box"]
        piece = img.crop((x, y, x + w, y + h))
        bb = piece.getchannel("A").point(lambda v: 255 if v >= 8 else 0).getbbox()
        if bb:
            piece = piece.crop(bb)
        if args.scale != 1:
            nw = max(1, round(piece.size[0] * args.scale))
            nh = max(1, round(piece.size[1] * args.scale))
            piece = piece.resize((nw, nh), Image.LANCZOS)
        entry = {"name": p["name"], "file": p["name"] + ".png"}
        sl = p.get("slice", False)
        margins = None
        if sl is True:
            margins = find_nine_slice(piece, args.slice_tol)
            if margins is None:
                entry["note"] = "no stretchable middle found; exported as a plain image"
        elif isinstance(sl, list):
            margins = sl
        if margins and args.compact:
            piece = compact(piece, margins)
        if args.pad:
            padded = Image.new("RGBA", (piece.size[0] + 2 * args.pad, piece.size[1] + 2 * args.pad))
            padded.paste(piece, (args.pad, args.pad))
            piece = padded
            if margins:
                margins = [v + args.pad for v in margins]
        piece.save(os.path.join(args.out, entry["file"]), optimize=True)
        entry["size"] = list(piece.size)
        if margins:
            entry["nine_slice_LTRB"] = margins
            entry["engines"] = engine_values(piece.size, margins)
        if max(piece.size) > 1024:
            entry["warning"] = "bigger than 1024 px: Roblox will downscale it; export smaller"
        kit["pieces"].append(entry)
        print(f"{entry['file']:28s} {piece.size[0]}x{piece.size[1]}"
              + (f"  9-slice {margins}" if margins else "")
              + (f"  NOTE: {entry['note']} (try --slice-tol 15, or set margins by hand)"
                 if "note" in entry else ""))
    with open(os.path.join(args.out, "ui_kit.json"), "w") as f:
        json.dump(kit, f, indent=2)
    print(f"Wrote {len(kit['pieces'])} pieces and {args.out}/ui_kit.json")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("detect", "export"):
        s = sub.add_parser(name)
        s.add_argument("image")
        s.add_argument("--out", default="ui_out")
        s.add_argument("--bg", default="auto", help="auto, none, or #RRGGBB")
        s.add_argument("--tolerance", type=int, default=24)
        s.add_argument("--hard-edges", action="store_true",
                       help="do not soften anti-aliased edges (use for pixel art)")
        if name == "detect":
            s.add_argument("--min-size", type=int, default=12)
            s.add_argument("--gap", type=int, default=3, help="px; shapes closer than this merge")
        else:
            s.add_argument("--spec", required=True)
            s.add_argument("--scale", type=float, default=1.0, help="e.g. 0.5 if art was made at 2x")
            s.add_argument("--compact", action="store_true", help="shrink 9-slice middles")
            s.add_argument("--pad", type=int, default=0, help="transparent padding in px")
            s.add_argument("--slice-tol", type=int, default=10,
                           help="colour tolerance for 9-slice search; raise (12-20) for noisy AI art")
    args = ap.parse_args()
    cmd_detect(args) if args.cmd == "detect" else cmd_export(args)


if __name__ == "__main__":
    main()
