#!/usr/bin/env python3
"""contact_sheet - draw a preview PNG of a forge_ui kit: every component and state, plus 9-slice stretches.

Usage:
    python contact_sheet.py kit_dir --out sheet.png [--width 1200] [--bg checker|dark|light]

Reads kit_dir/kit_manifest.json, puts every asset on a neutral background (default: dark checker, so translucent
and glowing assets are visible) in manifest order, then shows the button and the panel stretched with the 9-slice
rules of slice_ui.py at two sizes each. Assets are drawn at their native pixel size (generate the kit with
--scale 2 for a sharper, larger preview). No text is drawn: rows follow the manifest order (component by
component, states left to right). Standard library only.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from typing import Dict, List, Optional, Sequence, Tuple

import png_io
import slice_ui
from slice_ui import Insets, UsageError

GAP = 16
STRETCH_FACTORS = {"button": ((2.0, 1.0), (1.2, 1.8)), "panel": ((1.5, 0.75), (0.8, 1.2)),
                   "title-plate": ((1.6, 1.0), (0.8, 1.0))}


def background(width: int, height: int, mode: str) -> bytearray:
    """Opaque RGBA background: a two-tone checker (cell 12 px), flat dark or flat light."""
    tones = {"checker": ((0x30, 0x33, 0x3d), (0x2a, 0x2d, 0x36)), "dark": ((0x24, 0x27, 0x2f),) * 2,
             "light": ((0xd8, 0xdb, 0xe0),) * 2}
    if mode not in tones:
        raise UsageError(f"unknown background '{mode}' (valid: checker, dark, light)")
    a, b = tones[mode]
    cell = 12
    rows = []
    for variant in (0, 1):
        row = bytearray()
        for x in range(width):
            c = a if ((x // cell) + variant) % 2 == 0 else b
            row += bytes((c[0], c[1], c[2], 255))
        rows.append(bytes(row))
    out = bytearray()
    for y in range(height):
        out += rows[(y // cell) % 2]
    return out


def blend(canvas: bytearray, cw: int, rgba: bytes, w: int, h: int, x0: int, y0: int) -> None:
    """Straight-alpha 'over' of an RGBA image onto the opaque canvas."""
    for y in range(h):
        src = rgba[y * w * 4:(y + 1) * w * 4]
        base = ((y0 + y) * cw + x0) * 4
        alpha = src[3::4]
        if alpha.count(255) == w:
            canvas[base:base + w * 4] = src
            continue
        if not any(alpha):
            continue
        for x in range(w):
            a = alpha[x]
            if a == 0:
                continue
            i, j = x * 4, base + x * 4
            if a == 255:
                canvas[j:j + 4] = src[i:i + 4]
            else:
                inv = 255 - a
                for c in range(3):
                    canvas[j + c] = (src[i + c] * a + canvas[j + c] * inv + 127) // 255


def _load(kit_dir: str, entry: Dict) -> png_io.PngImage:
    return png_io.read_png(os.path.join(kit_dir, entry["file"]))


def _stretched(img: png_io.PngImage, entry: Dict, factors: Tuple[float, float]) -> Tuple[int, int, bytes]:
    ins = Insets(**{k: int(entry["insets"][k]) for k in ("left", "right", "top", "bottom")})
    w = max(ins.left + ins.right + 2, round(img.width * factors[0]))
    h = max(ins.top + ins.bottom + 2, round(img.height * factors[1]))
    return w, h, slice_ui.stretch_nine_slice(img.rgba, img.width, img.height, ins, w, h)


def build_sheet(kit_dir: str, width: int = 1200, bg: str = "checker") -> Tuple[int, int, bytes]:
    """Return (width, height, rgba) of the contact sheet for the kit in kit_dir."""
    path = os.path.join(kit_dir, "kit_manifest.json")
    try:
        with open(path, "rb") as handle:
            manifest = json.loads(handle.read().decode("utf-8"))
    except (OSError, ValueError) as exc:
        raise UsageError(f"cannot read {path}: {exc}") from exc
    # group items: (list of (image, w, h)) per row-group, laid out in flowing lines
    groups: List[List[Tuple[int, int, bytes]]] = []
    by_comp: Dict[str, List[Dict]] = {}
    for entry in manifest["assets"]:
        by_comp.setdefault(entry["component"], []).append(entry)
    icon_group: List[Tuple[int, int, bytes]] = []
    for comp, entries in by_comp.items():
        items = [(img.width, img.height, img.rgba) for img in (_load(kit_dir, e) for e in entries)]
        if entries[0].get("kind") == "icon":
            icon_group += items          # all glyph icons flow together in one block
        else:
            groups.append(items)
    if icon_group:
        groups.append(icon_group)
    stretch_group: List[Tuple[int, int, bytes]] = []
    for comp in ("button", "panel", "title-plate"):
        entries = [e for e in by_comp.get(comp, []) if e["state"] == "normal"]
        if entries:
            img = _load(kit_dir, entries[0])
            for factors in STRETCH_FACTORS[comp]:
                stretch_group.append(_stretched(img, entries[0], factors))
    if stretch_group:
        groups.append(stretch_group)
    placements: List[Tuple[int, int, int, int, bytes]] = []
    y = GAP
    for group in groups:
        x, line_h, any_in_group = GAP, 0, False
        for w, h, rgba in group:
            if x + w + GAP > width and x > GAP:
                y += line_h + GAP
                x, line_h = GAP, 0
            placements.append((x, y, w, h, rgba))
            x += w + GAP
            line_h = max(line_h, h)
            any_in_group = True
        y += line_h + GAP + (GAP if any_in_group else 0)
    height = y
    needed = max((p[0] + p[2] + GAP for p in placements), default=width)
    width = max(width, needed)
    canvas = background(width, height, bg)
    for x, yy, w, h, rgba in placements:
        blend(canvas, width, rgba, w, h, x, yy)
    return width, height, bytes(canvas)


def build_parser() -> argparse.ArgumentParser:
    p = slice_ui._Parser(prog="contact_sheet.py", description=(__doc__ or "").split("\n\n")[0],
                         epilog="\n\n".join((__doc__ or "").split("\n\n")[1:]),
                         formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("kit_dir", help="folder with kit_manifest.json and the PNGs from forge_ui.py")
    p.add_argument("--out", required=True, help="output PNG file")
    p.add_argument("--width", type=int, default=1200, help="sheet width in pixels (default 1200)")
    p.add_argument("--bg", default="checker", help="checker (default), dark or light")
    p.add_argument("--force", action="store_true", help="overwrite an existing output file")
    return p


def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    parser = build_parser()
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return exc.code if isinstance(exc.code, int) else 1
    try:
        if os.path.exists(args.out) and not args.force:
            raise UsageError(f"refusing to overwrite {args.out}; use --force")
        if args.width < 200:
            raise UsageError("--width must be at least 200")
        w, h, rgba = build_sheet(args.kit_dir, args.width, args.bg)
        os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
        png_io.write_png(args.out, w, h, rgba)
        print(f"wrote {args.out} ({w}x{h})")
        return 0
    except (UsageError, png_io.PngError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
