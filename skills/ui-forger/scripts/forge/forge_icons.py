"""forge_icons - simple geometric glyph icons drawn in code, themed (standard library only, no fonts, no art).

22 icons: close plus minus check arrow-left arrow-right arrow-up arrow-down star heart shield coin gear lock bolt
home cart gift sword crosshair info play. Each one is a fixed-size 64x64 piece at scale 1 (128 at --scale 2, 192 at
--scale 3), square, never 9-sliced. They are drawn on a 64-unit grid with strokes and filled polygons (forge_raster
ShapeBuilder: round caps, round joins, anti-aliased), so stroke widths grow with the size. Glyphs stay inside a safe
area of about 6 units so the glow or shadow fits in the image.

The theme decides the treatment, from the same keys the other components use (so custom themes work too):
  colour     colours.icon, else colours.accent
  outline    a dark ring around the glyph (cartoon-outline)
  shadow     drop shadow; a coloured shadow with dx = dy = 0 becomes an outer halo (neon)
  glow       a bright "hot core" inside the strokes (neon tube look)
  highlight  a light strip along the top edge of the glyph (glass, cartoon, flat-modern)
  gradient   (only when the theme has no glow) a light-to-dark vertical gradient over the glyph
These are simple geometric glyphs, not illustrations.

    python forge_icons.py --theme neon --out icons [--scale 2] [--sheet icons/sheet.png]
"""
from __future__ import annotations

import argparse
import math
import os
import sys
from typing import Callable, Dict, List, Optional, Sequence, Tuple

import forge_raster as fr
import forge_theme as ft
import png_io
import slice_ui
from forge_raster import Color, Mask, Point, ShapeBuilder
from forge_theme import Theme
from slice_ui import UsageError

ICON_SIZE = 64          # logical px at scale 1
SAFE_HALF = 24.0        # every glyph is shrunk (about the centre) until it lies within 8..56 of the 64 grid
SW = 5.5                # default stroke width in grid units
OUTLINE_K = 0.8         # outline width of the theme x this, in grid units
SHADOW_K = 0.7          # drop shadow of the theme x this
HALO_GAIN = 2.2         # a blurred thin glyph is faint, so a dx = dy = 0 halo is boosted


# ------------------------------------------------------------------------------------------------- pen

class Pen:
    """Records strokes and fills on the 64-unit grid; mask() rasterises them at any scale, optionally grown."""

    def __init__(self) -> None:
        self.ops: List[Tuple[str, str, tuple]] = []   # (layer, kind, args); layer 'main', 'dim' or 'cut'
        self.k = 1.0                                  # fit factor about the centre, set by pen_for (see SAFE_HALF)

    def stroke(self, pts: Sequence[Point], w: float = SW, closed: bool = False, layer: str = "main") -> "Pen":
        self.ops.append((layer, "stroke", (tuple(pts), w, closed)))
        return self

    def fill(self, pts: Sequence[Point], round_by: float = 0.0, layer: str = "main") -> "Pen":
        self.ops.append((layer, "fill", (tuple(pts), round_by)))
        return self

    def disc(self, cx: float, cy: float, r: float, layer: str = "main") -> "Pen":
        self.ops.append((layer, "disc", (cx, cy, r)))
        return self

    def ring(self, cx: float, cy: float, r: float, w: float = SW, layer: str = "main") -> "Pen":
        self.ops.append((layer, "stroke", (tuple(fr.arc_points(cx, cy, r, 0, 360, 72)[:-1]), w, True)))
        return self

    def arc(self, cx: float, cy: float, r: float, a0: float, a1: float, w: float = SW, layer: str = "main") -> "Pen":
        self.ops.append((layer, "stroke", (tuple(fr.arc_points(cx, cy, r, a0, a1)), w, False)))
        return self

    def _apply(self, b: ShapeBuilder, kind: str, args: tuple, f: float, grow: float) -> None:
        k = self.k

        def pt(p: Point) -> Point:
            return ((32.0 + (p[0] - 32.0) * k) * f, (32.0 + (p[1] - 32.0) * k) * f)
        if kind == "stroke":
            pts, w, closed = args
            b.add_polyline([pt(p) for p in pts], w * k * f + 2 * grow, closed)
        elif kind == "fill":
            pts, round_by = args
            scaled = [pt(p) for p in pts]
            b.add_polygon(scaled)
            if round_by * k * f + grow > 0:
                b.add_polyline(scaled, 2 * (round_by * k * f + grow), True)
        else:
            cx, cy, r = args
            x, y = pt((cx, cy))
            b.add_circle(x, y, r * k * f + grow)

    def mask(self, size: int, f: float, ss: int, which: str = "main", grow: float = 0.0) -> Mask:
        """which: 'main' (cuts removed), 'dim' (the soft under-fill) or 'all' (main + dim, no cuts, for outlines).
        grow > 0 (pixels) offsets the shape outward, used for the outline ring; cuts are ignored then."""
        layers = {"main": ("main",), "dim": ("dim",), "all": ("main", "dim")}[which]
        pos = ShapeBuilder(size, size, ss)
        for layer, kind, args in self.ops:
            if layer in layers:
                self._apply(pos, kind, args, f, grow)
        out = pos.to_mask()
        if which == "main" and grow == 0:
            cuts = [op for op in self.ops if op[0] == "cut"]
            if cuts:
                cb = ShapeBuilder(size, size, ss)
                for _l, kind, args in cuts:
                    self._apply(cb, kind, args, f, 0.0)
                out = fr.mask_subtract(out, cb.to_mask())
        return out


def _rot(pts: Sequence[Point], deg: float, c: Point = (32.0, 32.0)) -> List[Point]:
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(c[0] + (x - c[0]) * ca - (y - c[1]) * sa, c[1] + (x - c[0]) * sa + (y - c[1]) * ca) for x, y in pts]


def _quad(p0: Point, p1: Point, p2: Point, n: int = 12) -> List[Point]:
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return out


# ---------------------------------------------------------------------------------------------- glyphs

def _close(p: Pen) -> None:
    p.stroke([(18, 18), (46, 46)]).stroke([(46, 18), (18, 46)])


def _plus(p: Pen) -> None:
    p.stroke([(32, 15), (32, 49)]).stroke([(15, 32), (49, 32)])


def _minus(p: Pen) -> None:
    p.stroke([(15, 32), (49, 32)])


def _check(p: Pen) -> None:
    p.stroke([(14, 33), (26, 45), (50, 19)], 6.0)


def _arrow(deg: float) -> Callable[[Pen], None]:
    def draw(p: Pen) -> None:
        p.stroke(_rot([(13, 32), (50, 32)], deg)).stroke(_rot([(34, 15), (51, 32), (34, 49)], deg))
    return draw


def _star(p: Pen) -> None:
    pts = []
    for i in range(10):
        a = math.radians(-90 + i * 36)
        r = 26.0 if i % 2 == 0 else 11.0
        pts.append((32 + r * math.cos(a), 34 + r * math.sin(a)))
    p.fill(pts, 1.5)


def _heart(p: Pen) -> None:
    pts = []
    for i in range(72):
        t = 2 * math.pi * i / 72
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((32 + 1.4 * x, 30 - 1.4 * y))
    p.fill(pts, 0.5)


def _shield(p: Pen) -> None:
    pts = [(32, 7), (50, 14), (50, 30)] + _quad((50, 30), (49, 46), (32, 57))[1:] + \
        _quad((32, 57), (15, 46), (14, 30))[1:] + [(14, 14)]
    p.fill(pts, 0.0, "dim").stroke(pts, SW, True).stroke([(23, 31), (30, 38), (42, 24)], 4.5)


def _coin(p: Pen) -> None:
    star = []
    for i in range(10):
        a = math.radians(-90 + i * 36)
        r = 11.5 if i % 2 == 0 else 5.0
        star.append((32 + r * math.cos(a), 33 + r * math.sin(a)))
    p.disc(32, 32, 21, "dim").ring(32, 32, 22, SW).fill(star, 1.0)


def _gear(p: Pen) -> None:
    pts = []
    for i in range(8):
        c = i * 45.0
        for ang, rad in ((c - 14, 18.0), (c - 8, 25.0), (c + 8, 25.0), (c + 14, 18.0)):
            a = math.radians(ang)
            pts.append((32 + rad * math.cos(a), 32 + rad * math.sin(a)))
    p.fill(pts, 1.0)
    p.ops.append(("cut", "disc", (32, 32, 8.0)))


def _lock(p: Pen) -> None:
    p.arc(32, 23, 9.5, 180, 360, 5.0).stroke([(22.5, 23), (22.5, 31)], 5.0).stroke([(41.5, 23), (41.5, 31)], 5.0)
    p.fill([(15, 30), (49, 30), (49, 54), (15, 54)], 2.0)
    p.ops.append(("cut", "disc", (32, 40, 3.6)))
    p.ops.append(("cut", "stroke", (((32, 40), (32, 47)), 3.4, False)))


def _bolt(p: Pen) -> None:
    p.fill([(37, 6), (16, 36), (29, 36), (25, 58), (48, 26), (35, 26), (43, 6)], 1.2)


def _home(p: Pen) -> None:
    p.fill([(16, 31), (32, 17), (48, 31), (48, 52), (16, 52)], 0.0, "dim")
    p.stroke([(8, 33), (32, 11), (56, 33)], SW).stroke([(16, 30), (16, 52), (48, 52), (48, 30)], SW)
    p.stroke([(27, 52), (27, 41), (37, 41), (37, 52)], 4.0)


def _cart(p: Pen) -> None:
    p.stroke([(7, 13), (16, 13), (23, 40), (50, 40), (56, 21), (18, 21)], 4.5)
    p.disc(28, 51, 4.6).disc(46, 51, 4.6)


def _gift(p: Pen) -> None:
    p.stroke([(12, 24), (52, 24), (52, 33), (12, 33)], 4.5, True)
    p.stroke([(15, 33), (15, 55), (49, 55), (49, 33)], 4.5)
    p.stroke([(32, 24), (32, 55)], 4.5)
    p.ring(25, 16.5, 5.5, 3.6).ring(39, 16.5, 5.5, 3.6)


def _sword(p: Pen) -> None:
    p.fill([(31.6, 31.6), (51.1, 12.1), (54, 6), (47.9, 8.9), (28.4, 28.4)], 1.4)
    p.stroke([(20, 20), (40, 40)], 5.0).stroke([(30, 30), (14, 46)], 5.0).disc(11.5, 48.5, 4.0)


def _crosshair(p: Pen) -> None:
    p.ring(32, 32, 16, 4.5)
    for pts in (((32, 6), (32, 21)), ((32, 43), (32, 58)), ((6, 32), (21, 32)), ((43, 32), (58, 32))):
        p.stroke(pts, 4.5)
    p.disc(32, 32, 3.0)


def _info(p: Pen) -> None:
    p.ring(32, 32, 23, SW).disc(32, 21, 3.4).stroke([(32, 29.5), (32, 44)], 5.0)


def _play(p: Pen) -> None:
    p.fill([(20, 13), (20, 51), (51, 32)], 3.0)


GLYPHS: Dict[str, Callable[[Pen], None]] = {
    "close": _close, "plus": _plus, "minus": _minus, "check": _check,
    "arrow-left": _arrow(180), "arrow-right": _arrow(0), "arrow-up": _arrow(270), "arrow-down": _arrow(90),
    "star": _star, "heart": _heart, "shield": _shield, "coin": _coin, "gear": _gear, "lock": _lock,
    "bolt": _bolt, "home": _home, "cart": _cart, "gift": _gift, "sword": _sword, "crosshair": _crosshair,
    "info": _info, "play": _play,
}
ICON_NAMES: Tuple[str, ...] = tuple(GLYPHS)


def pen_for(name: str) -> Pen:
    if name not in GLYPHS:
        raise UsageError(f"unknown icon '{name}' (valid: {', '.join(ICON_NAMES)})")
    pen = Pen()
    GLYPHS[name](pen)
    b = fr.mask_bounds(pen.mask(128, 2.0, 2, "all"))
    if b is not None:
        reach = max(32.0 - b[0] / 2.0, b[2] / 2.0 - 32.0, 32.0 - b[1] / 2.0, b[3] / 2.0 - 32.0)
        pen.k = min(1.0, SAFE_HALF / reach) if reach > 0 else 1.0
    return pen


# -------------------------------------------------------------------------------------------- rendering

def render_icon(theme: Theme, name: str, scale: int = 1, ss: int = 4) -> bytes:
    """Straight-alpha RGBA bytes of one icon: (64 * scale) x (64 * scale)."""
    pen = pen_for(name)
    size, f = ICON_SIZE * scale, float(scale)
    main = pen.mask(size, f, ss, "main")
    dim = pen.mask(size, f, ss, "dim")
    body = fr.mask_union(main, dim)
    colour = theme.icon
    canvas = fr.Canvas(size, size)

    outline = theme.outline if theme.outline and theme.outline.width > 0 else None
    shape = pen.mask(size, f, ss, "all", grow=outline.width * OUTLINE_K * f) if outline else body

    sh = theme.shadow
    if sh is not None and sh.alpha > 0:
        dx, dy = int(round(sh.dx * SHADOW_K * f)), int(round(sh.dy * SHADOW_K * f))
        blur = int(round(sh.blur * SHADOW_K * f))
        m = fr.mask_offset(shape, dx, dy)
        alpha = sh.alpha
        if blur > 0:
            m = fr.mask_blur(m, blur)
            if dx == 0 and dy == 0:
                m = fr.mask_scale(m, HALO_GAIN)
                alpha = min(1.0, alpha * 1.3)
        canvas.draw(fr.mask_subtract(m, shape), fr.Solid(sh.colour), alpha)
    if outline is not None:
        canvas.draw(shape, fr.Solid(outline.colour), 1.0)
    if not dim.is_empty():
        canvas.draw(fr.mask_subtract(dim, main), fr.Solid(colour), 0.38)

    paint: object = fr.Solid(colour)
    bounds = fr.mask_bounds(main)
    if theme.gradient is not None and theme.glow is None and bounds is not None:
        paint = fr.LinearGradient("vertical", bounds[1], bounds[3], fr.lighten(colour, 0.22), fr.darken(colour, 0.12))
    canvas.draw(main, paint, 1.0)

    if theme.glow is not None and theme.glow.alpha > 0:
        core = fr.mask_multiply(main, fr.mask_blur(main, max(1, int(round(1.6 * f)))))
        canvas.draw(core, fr.Solid(fr.lighten(colour, 0.75)), min(1.0, 0.55 + theme.glow.alpha))
    if theme.highlight is not None and theme.highlight.alpha > 0 and theme.highlight.height > 0:
        hl = theme.highlight
        canvas.draw(fr.mask_crescent(main, max(1, int(round(hl.height * 1.5 * f)))), fr.Solid(hl.colour),
                    min(1.0, hl.alpha))
    return canvas.to_rgba()


# -------------------------------------------------------------------------------------------- icon sheet

def build_sheet(theme: Theme, names: Optional[Sequence[str]] = None, scale: int = 1, columns: int = 6,
                shrink: bool = True, bg: Tuple[int, int, int] = (0x2a, 0x2d, 0x36)) -> Tuple[int, int, bytes]:
    """A review sheet: every icon at full size, with a row of 32 px (half size) copies below. Returns w, h, rgba."""
    names = list(names or ICON_NAMES)
    cell, gap = ICON_SIZE * scale, 12
    rows = (len(names) + columns - 1) // columns
    row_h = cell + gap + (cell // 2 + gap if shrink else 0)
    width = gap + columns * (cell + gap)
    height = gap + rows * row_h
    canvas = bytearray(bytes((*bg, 255)) * (width * height))

    def put(rgba: bytes, w: int, h: int, x0: int, y0: int) -> None:
        for y in range(h):
            for x in range(w):
                i = (y * w + x) * 4
                a = rgba[i + 3]
                if a == 0:
                    continue
                j = ((y0 + y) * width + x0 + x) * 4
                for c in range(3):
                    canvas[j + c] = (rgba[i + c] * a + canvas[j + c] * (255 - a) + 127) // 255
    for n, name in enumerate(names):
        col, row = n % columns, n // columns
        x0, y0 = gap + col * (cell + gap), gap + row * row_h
        data = render_icon(theme, name, scale)
        put(data, cell, cell, x0, y0)
        if shrink:
            half = cell // 2
            small = _box_half(data, cell)
            put(small, half, half, x0, y0 + cell + gap)
    return width, height, bytes(canvas)


def _box_half(rgba: bytes, w: int) -> bytes:
    """Halve an RGBA image with a 2x2 premultiplied box filter (the 'seen at half size' check)."""
    h = len(rgba) // (w * 4)
    out = bytearray()
    for y in range(0, h - 1, 2):
        for x in range(0, w - 1, 2):
            acc = [0, 0, 0, 0]
            for dy in (0, 1):
                for dx in (0, 1):
                    i = ((y + dy) * w + x + dx) * 4
                    a = rgba[i + 3]
                    acc[0] += rgba[i] * a
                    acc[1] += rgba[i + 1] * a
                    acc[2] += rgba[i + 2] * a
                    acc[3] += a
            if acc[3] == 0:
                out += b"\x00\x00\x00\x00"
            else:
                out += bytes((acc[0] // acc[3], acc[1] // acc[3], acc[2] // acc[3], (acc[3] + 2) // 4))
    return bytes(out)


# ------------------------------------------------------------------------------------------------- CLI

def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    p = argparse.ArgumentParser(prog="forge_icons.py", description=(__doc__ or "").split("\n\n")[0])
    p.add_argument("--theme", required=True, help="theme JSON file or shipped theme name")
    p.add_argument("--out", help="folder for <theme>-icon-<name>.png (optional)")
    p.add_argument("--scale", type=int, default=1, help="1-4 (default 1)")
    p.add_argument("--sheet", help="also write a review sheet PNG (64 px icons and 32 px copies)")
    p.add_argument("--only", help="comma separated icon names (default: all)")
    p.add_argument("--force", action="store_true", help="overwrite existing files")
    args = p.parse_args(argv)
    try:
        theme = ft.load_theme(args.theme)
        if not 1 <= args.scale <= 4:
            raise UsageError("--scale must be a whole number from 1 to 4")
        names = [n.strip() for n in args.only.split(",")] if args.only else list(ICON_NAMES)
        for n in names:
            pen_for(n)
        if args.out:
            os.makedirs(args.out, exist_ok=True)
            for n in names:
                path = os.path.join(args.out, f"{theme.slug}-icon-{n}.png")
                if os.path.exists(path) and not args.force:
                    raise UsageError(f"refusing to overwrite {path}; use --force")
                s = ICON_SIZE * args.scale
                png_io.write_png(path, s, s, render_icon(theme, n, args.scale))
            print(f"wrote {len(names)} icons to {args.out}")
        if args.sheet:
            if os.path.exists(args.sheet) and not args.force:
                raise UsageError(f"refusing to overwrite {args.sheet}; use --force")
            w, h, rgba = build_sheet(theme, names, args.scale)
            png_io.write_png(args.sheet, w, h, rgba)
            print(f"wrote {args.sheet} ({w}x{h})")
        return 0
    except (ft.ThemeError, UsageError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
