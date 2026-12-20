"""forge_raster - a tiny pure-Python anti-aliased rasteriser for UI shapes (standard library only).

Building blocks used by forge_ui.py, importable on their own:

  * Colours      parse_hex / to_hex / mix / lighten / darken / desaturate. A colour is (r, g, b, a) with r, g, b in
                 0..255 and a in 0..1, straight (not premultiplied).
  * Masks        Mask = one coverage byte (0..255) per pixel. rounded_rect_mask() builds anti-aliased rounded
                 rectangles with per-corner radii by supersampling (ss x ss samples per pixel, default 4). It works
                 on scanline spans, not on a ss-times larger bitmap, and identical rows are cached, so a 256x256
                 shape takes a few milliseconds. Mask maths: subtract, multiply, invert, offset, box blur
                 (three passes, deterministic) and the derived inner_shadow / crescent masks.
  * Paints       Solid colour, vertical or horizontal LinearGradient.
  * Canvas       Premultiplied float accumulation buffer. draw() composites one masked paint "over"; draw_regions()
                 composites several masks that partition a shape (outline ring, border ring, fill) without the
                 conflation seam you get from drawing neighbouring anti-aliased shapes one after another.
                 to_rgba() returns straight-alpha 8-bit RGBA bytes.

  * Shapes       ShapeBuilder (v0.3) collects capsules (line segments with round caps), polylines with round joins,
                 filled polygons (nonzero or even-odd), circles and arcs as scanline spans at the same supersampling
                 and turns them into one anti-aliased Mask. Used by forge_icons.py for the glyph icons.

Everything is deterministic: same input, same bytes. No text rendering exists in this module (glyph icons are drawn
by forge_icons.py from these shape primitives).
"""
from __future__ import annotations

import math
import re
from itertools import accumulate
from typing import Dict, List, Optional, Sequence, Tuple

Color = Tuple[float, float, float, float]
Rect = Tuple[float, float, float, float]
Radii = Tuple[float, float, float, float]  # top-left, top-right, bottom-right, bottom-left

EPS = 1e-9
_HEX_RE = re.compile(r"^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")


# ---------------------------------------------------------------------------------------------- colours

def parse_hex(text: str) -> Color:
    """Parse '#RGB', '#RGBA', '#RRGGBB' or '#RRGGBBAA' into a colour. Raises ValueError otherwise."""
    if not isinstance(text, str) or not _HEX_RE.match(text):
        raise ValueError(f"expected a hex colour like #RRGGBB or #RRGGBBAA, got {text!r}")
    h = text[1:]
    if len(h) in (3, 4):
        h = "".join(ch * 2 for ch in h)
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    a = int(h[6:8], 16) / 255.0 if len(h) == 8 else 1.0
    return (float(r), float(g), float(b), a)


def to_hex(c: Color) -> str:
    """Colour -> '#RRGGBB' (opaque) or '#RRGGBBAA'."""
    r, g, b = (max(0, min(255, int(round(v)))) for v in c[:3])
    a = max(0, min(255, int(round(c[3] * 255))))
    return f"#{r:02x}{g:02x}{b:02x}" + ("" if a == 255 else f"{a:02x}")


def clamp_color(c: Color) -> Color:
    return (min(255.0, max(0.0, c[0])), min(255.0, max(0.0, c[1])), min(255.0, max(0.0, c[2])),
            min(1.0, max(0.0, c[3])))


def mix(a: Color, b: Color, t: float) -> Color:
    """Linear blend of all four channels: t=0 gives a, t=1 gives b."""
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(4))  # type: ignore[return-value]


def lighten(c: Color, amount: float) -> Color:
    """Move the RGB part toward white by amount (0..1); alpha is kept."""
    return (*(c[i] + (255.0 - c[i]) * amount for i in range(3)), c[3])  # type: ignore[return-value]


def darken(c: Color, amount: float) -> Color:
    """Move the RGB part toward black by amount (0..1); alpha is kept."""
    return (*(c[i] * (1.0 - amount) for i in range(3)), c[3])  # type: ignore[return-value]


def luma(c: Color) -> float:
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def desaturate(c: Color, amount: float) -> Color:
    """Move the RGB part toward its own grey (same luma) by amount (0..1); alpha is kept."""
    g = luma(c)
    return (*(c[i] + (g - c[i]) * amount for i in range(3)), c[3])  # type: ignore[return-value]


def with_alpha(c: Color, alpha: float) -> Color:
    return (c[0], c[1], c[2], min(1.0, max(0.0, alpha)))


def scale_alpha(c: Color, factor: float) -> Color:
    return with_alpha(c, c[3] * factor)


# ------------------------------------------------------------------------------------------------ masks

class Mask:
    """A width x height coverage map: rows[y] is a bytes object of length width (0 = outside, 255 = inside)."""

    __slots__ = ("width", "height", "rows")

    def __init__(self, width: int, height: int, rows: List[bytes]) -> None:
        if len(rows) != height or any(len(r) != width for r in rows):
            raise ValueError("mask rows do not match the given size")
        self.width = width
        self.height = height
        self.rows = rows

    @classmethod
    def empty(cls, width: int, height: int) -> "Mask":
        zero = bytes(width)
        return cls(width, height, [zero] * height)

    def at(self, x: int, y: int) -> int:
        return self.rows[y][x]

    def total(self) -> float:
        """Summed coverage in pixels (255 = one full pixel)."""
        return sum(sum(r) for r in self.rows) / 255.0

    def is_empty(self) -> bool:
        return not any(any(r) for r in self.rows)

    def copy(self) -> "Mask":
        return Mask(self.width, self.height, list(self.rows))


_TABLE_CACHE: Dict[int, List[int]] = {}


def _count_table(ss: int) -> List[int]:
    table = _TABLE_CACHE.get(ss)
    if table is None:
        total = ss * ss
        table = [(c * 255 * 2 + total) // (2 * total) for c in range(total + 1)]
        _TABLE_CACHE[ss] = table
    return table


def clamp_radii(width: float, height: float, radii: Radii) -> Tuple[Radii, bool]:
    """Scale the corner radii down so neighbouring corners never overlap (CSS rule).

    Returns (radii, clamped). A single radius above half of the shorter side is reduced to exactly half.
    """
    tl, tr, br, bl = (max(0.0, float(r)) for r in radii)
    f = 1.0
    for total, size in ((tl + tr, width), (bl + br, width), (tl + bl, height), (tr + br, height)):
        if total > size + EPS and total > 0:
            f = min(f, size / total)
    if f >= 1.0:
        return (tl, tr, br, bl), False
    return (tl * f, tr * f, br * f, bl * f), True


def inset_shape(rect: Rect, radii: Radii, d: float) -> Tuple[Rect, Radii]:
    """Shrink a rounded rectangle by d on every side (d < 0 grows it). Radii shrink/grow by d, never below 0."""
    x0, y0, x1, y1 = rect
    return (x0 + d, y0 + d, x1 - d, y1 - d), tuple(max(0.0, r - d) for r in radii)  # type: ignore[return-value]


def rounded_rect_mask(width: int, height: int, rect: Rect, radii: Radii = (0.0, 0.0, 0.0, 0.0),
                      ss: int = 4) -> Mask:
    """Anti-aliased rounded rectangle inside a width x height mask.

    rect = (x0, y0, x1, y1) in pixels (floats allowed), radii = (top-left, top-right, bottom-right, bottom-left),
    ss = samples per pixel along each axis (1 = hard edges, default 4 elsewhere). The radii must already fit
    (see clamp_radii). Sample centres lie at (i + 0.5) / ss; samples exactly on an edge count as inside on both
    sides, which keeps the result mirror-symmetric for mirror-symmetric input.
    """
    if ss < 1:
        raise ValueError("ss must be at least 1")
    x0, y0, x1, y1 = rect
    rtl, rtr, rbr, rbl = radii
    n_sub = width * ss
    spans: List[Optional[Tuple[int, int]]] = []
    for sy in range(height * ss):
        yc = (sy + 0.5) / ss
        if yc < y0 - EPS or yc > y1 + EPS:
            spans.append(None)
            continue
        left, right = x0, x1
        if rtl > 0 and yc < y0 + rtl:
            d = y0 + rtl - yc
            left = max(left, x0 + rtl - math.sqrt(max(0.0, rtl * rtl - d * d)))
        if rbl > 0 and yc > y1 - rbl:
            d = yc - (y1 - rbl)
            left = max(left, x0 + rbl - math.sqrt(max(0.0, rbl * rbl - d * d)))
        if rtr > 0 and yc < y0 + rtr:
            d = y0 + rtr - yc
            right = min(right, x1 - rtr + math.sqrt(max(0.0, rtr * rtr - d * d)))
        if rbr > 0 and yc > y1 - rbr:
            d = yc - (y1 - rbr)
            right = min(right, x1 - rbr + math.sqrt(max(0.0, rbr * rbr - d * d)))
        a = max(0, math.ceil(left * ss - 0.5 - EPS))
        b = min(n_sub, math.floor(right * ss - 0.5 + EPS) + 1)
        spans.append((a, b) if b > a else None)
    table = _count_table(ss)
    cache: Dict[tuple, bytes] = {}
    zero = bytes(width)
    rows: List[bytes] = []
    for py in range(height):
        key = tuple(spans[py * ss:(py + 1) * ss])
        row = cache.get(key)
        if row is None:
            if not any(key):
                row = zero
            else:
                cnt = [0] * (width + 1)
                diff = [0] * (width + 2)
                for span in key:
                    if span is None:
                        continue
                    a, b = span
                    pa, pb = a // ss, (b - 1) // ss
                    if pa == pb:
                        cnt[pa] += b - a
                    else:
                        cnt[pa] += (pa + 1) * ss - a
                        cnt[pb] += b - pb * ss
                        if pb > pa + 1:
                            diff[pa + 1] += ss
                            diff[pb] -= ss
                full = accumulate(diff)
                row = bytes([table[c + f] for c, f in zip(cnt[:width], full)])
            cache[key] = row
        rows.append(row)
    return Mask(width, height, rows)


def _check_same(a: Mask, b: Mask) -> None:
    if (a.width, a.height) != (b.width, b.height):
        raise ValueError("masks differ in size")


def mask_subtract(a: Mask, b: Mask) -> Mask:
    """max(a - b, 0) per pixel (a ring is outer minus inner)."""
    _check_same(a, b)
    cache: Dict[Tuple[bytes, bytes], bytes] = {}
    zero = bytes(a.width)
    rows = []
    for ra, rb in zip(a.rows, b.rows):
        if ra == zero or rb == zero:
            rows.append(ra)
            continue
        key = (ra, rb)
        out = cache.get(key)
        if out is None:
            out = bytes([x - y if x > y else 0 for x, y in zip(ra, rb)])
            cache[key] = out
        rows.append(out)
    return Mask(a.width, a.height, rows)


def mask_multiply(a: Mask, b: Mask) -> Mask:
    """Per-pixel product, rounded: 255 * 255 -> 255, 255 * x -> x."""
    _check_same(a, b)
    cache: Dict[Tuple[bytes, bytes], bytes] = {}
    zero = bytes(a.width)
    rows = []
    for ra, rb in zip(a.rows, b.rows):
        if ra == zero or rb == zero:
            rows.append(zero)
            continue
        key = (ra, rb)
        out = cache.get(key)
        if out is None:
            out = bytes([(x * y + 127) // 255 for x, y in zip(ra, rb)])
            cache[key] = out
        rows.append(out)
    return Mask(a.width, a.height, rows)


def mask_invert(a: Mask) -> Mask:
    table = bytes(255 - i for i in range(256))
    cache: Dict[bytes, bytes] = {}
    rows = []
    for r in a.rows:
        out = cache.get(r)
        if out is None:
            out = r.translate(table)
            cache[r] = out
        rows.append(out)
    return Mask(a.width, a.height, rows)


def mask_scale(a: Mask, factor: float) -> Mask:
    """Multiply every coverage value by factor (0..1)."""
    table = bytes(min(255, max(0, int(i * factor + 0.5))) for i in range(256))
    cache: Dict[bytes, bytes] = {}
    rows = []
    for r in a.rows:
        out = cache.get(r)
        if out is None:
            out = r.translate(table)
            cache[r] = out
        rows.append(out)
    return Mask(a.width, a.height, rows)


def mask_offset(a: Mask, dx: int, dy: int) -> Mask:
    """Shift by whole pixels; what moves outside is dropped, what moves in is empty."""
    w, h = a.width, a.height
    zero = bytes(w)
    rows = list(a.rows)
    if dy > 0:
        rows = [zero] * min(dy, h) + rows[:max(0, h - dy)]
    elif dy < 0:
        rows = rows[min(-dy, h):] + [zero] * min(-dy, h)
    if dx:
        k = min(abs(dx), w)
        pad = bytes(k)
        rows = [(pad + r[:w - k]) if dx > 0 else (r[k:] + pad) for r in rows]
    return Mask(w, h, rows)


def _box_line(line: Sequence[int], rho: int) -> List[int]:
    k = 2 * rho + 1
    padded = [0] * rho + list(line) + [0] * rho
    prefix = [0]
    prefix.extend(accumulate(padded))
    half = k // 2
    return [(b - a + half) // k for a, b in zip(prefix, prefix[k:])]


def split_blur_radius(radius: int) -> List[int]:
    """Three box radii that add up to radius, e.g. 8 -> [3, 3, 2]; the support of the blur is exactly radius."""
    base, rem = divmod(max(0, int(radius)), 3)
    return [base + (1 if i < rem else 0) for i in range(3)]


def mask_blur(a: Mask, radius: int) -> Mask:
    """Deterministic gaussian-like blur: three box blurs (horizontal+vertical) whose radii sum to `radius`.

    Nothing spreads further than `radius` pixels from the source coverage, so a margin of `radius` pixels around
    a shape always contains the whole blurred result.
    """
    if radius <= 0 or a.is_empty():
        return a.copy()
    w, h = a.width, a.height
    rows: List[Sequence[int]] = [[v * 256 for v in r] for r in a.rows]
    for rho in split_blur_radius(radius):
        if rho <= 0:
            continue
        zero_row = [0] * w
        rows = [zero_row if not any(r) else _box_line(r, rho) for r in rows]
        cols = list(zip(*rows))
        cols = [_box_line(c, rho) if any(c) else c for c in cols]
        rows = list(zip(*cols))
    out = [bytes([min(255, (v + 128) >> 8) for v in r]) for r in rows]
    return Mask(w, h, out)


def mask_inner_shadow(shape: Mask, dx: int, dy: int, blur: int) -> Mask:
    """Coverage of `shape` that is NOT covered by a blurred copy of itself moved by (dx, dy).

    dy > 0 gives a soft shadow hugging the top inside edge, dx = dy = 0 an even glow along the whole inside edge.
    """
    moved = mask_blur(mask_offset(shape, dx, dy), blur)
    return mask_multiply(shape, mask_invert(moved))


def mask_crescent(shape: Mask, dy: int) -> Mask:
    """The strip of `shape` along its top edge that is dy pixels thick (shape minus itself moved down by dy)."""
    return mask_subtract(shape, mask_offset(shape, 0, dy))


# ------------------------------------------------------------------------------------------------ paints

Premult = Tuple[float, float, float, float]


def _premult(c: Color, opacity: float) -> Premult:
    a = c[3] * opacity
    return (c[0] * a, c[1] * a, c[2] * a, a * 255.0)


class Solid:
    """One colour everywhere."""

    constant_along_x = True

    def __init__(self, colour: Color) -> None:
        self.colour = colour

    def row(self, y: int, opacity: float) -> Premult:
        return _premult(self.colour, opacity)

    def pixel(self, x: int, y: int, opacity: float) -> Premult:
        return _premult(self.colour, opacity)


class LinearGradient:
    """Linear gradient from c0 to c1 between `start` and `end` (pixel coordinates along the axis).

    direction 'vertical' varies with y (constant along every row), 'horizontal' varies with x. Positions
    outside start..end are clamped. The colour is sampled at pixel centres and blended in straight alpha.
    """

    def __init__(self, direction: str, start: float, end: float, c0: Color, c1: Color) -> None:
        if direction not in ("vertical", "horizontal"):
            raise ValueError("direction must be 'vertical' or 'horizontal'")
        self.direction = direction
        self.start, self.end = float(start), float(end)
        self.c0, self.c1 = c0, c1
        self.constant_along_x = direction == "vertical"

    def _t(self, pos: float) -> float:
        span = self.end - self.start
        if abs(span) < EPS:
            return 0.0
        return min(1.0, max(0.0, (pos - self.start) / span))

    def colour_at(self, x: int, y: int) -> Color:
        pos = (y if self.direction == "vertical" else x) + 0.5
        return mix(self.c0, self.c1, self._t(pos))

    def row(self, y: int, opacity: float) -> Optional[Premult]:
        return _premult(self.colour_at(0, y), opacity) if self.direction == "vertical" else None

    def pixel(self, x: int, y: int, opacity: float) -> Premult:
        return _premult(self.colour_at(x, y), opacity)


# ----------------------------------------------------------------------------------------------- canvas

_FULL_RUN = re.compile(rb"\xff{3,}")


class Canvas:
    """Premultiplied float RGBA accumulation buffer (values 0..255, alpha 0..255)."""

    def __init__(self, width: int, height: int) -> None:
        if width < 1 or height < 1:
            raise ValueError("canvas must be at least 1x1")
        self.width, self.height = width, height
        self.pr = [[0.0] * width for _ in range(height)]
        self.pg = [[0.0] * width for _ in range(height)]
        self.pb = [[0.0] * width for _ in range(height)]
        self.pa = [[0.0] * width for _ in range(height)]

    def draw(self, mask: Mask, paint, opacity: float = 1.0) -> None:
        """Composite `paint` through `mask` over what is already on the canvas."""
        self.draw_regions([(mask, paint, opacity)])

    def draw_regions(self, regions: Sequence[Tuple[Mask, object, float]]) -> None:
        """Composite regions that together form ONE shape.

        Each region is (mask, paint, opacity). Their coverage-weighted colours are summed first and the sum is
        composited over the canvas once, so masks that partition a shape (ring + ring + fill) leave no seam.
        """
        w = self.width
        zero = bytes(w)
        k_all = len(regions)
        for m, _p, _o in regions:
            if (m.width, m.height) != (w, self.height):
                raise ValueError("mask size differs from canvas size")
        for y in range(self.height):
            rows = [regions[k][0].rows[y] for k in range(k_all)]
            live = [k for k in range(k_all) if rows[k] != zero]
            if not live:
                continue
            lo = min(w - len(rows[k].lstrip(b"\0")) for k in live)
            hi = max(len(rows[k].rstrip(b"\0")) for k in live)
            colours = {k: regions[k][1].row(y, regions[k][2]) for k in live}
            segments: List[Tuple[int, int, int]] = []
            for k in live:
                if colours[k] is None:
                    continue
                for match in _FULL_RUN.finditer(rows[k]):
                    a, b = match.span()
                    if all(not rows[j][a:b].strip(b"\0") for j in live if j != k):
                        segments.append((a, b, k))
            segments.sort()
            rr, rg, rb, ra = self.pr[y], self.pg[y], self.pb[y], self.pa[y]
            x = lo
            for a, b, k in segments + [(hi, hi, -1)]:
                if a > x:
                    self._pixels(y, x, a, live, rows, colours, regions, rr, rg, rb, ra)
                if k >= 0:
                    c = colours[k]
                    n = b - a
                    if c[3] >= 254.999:
                        rr[a:b] = [c[0]] * n
                        rg[a:b] = [c[1]] * n
                        rb[a:b] = [c[2]] * n
                        ra[a:b] = [c[3]] * n
                    else:
                        ia = 1.0 - c[3] / 255.0
                        rr[a:b] = [c[0] + v * ia for v in rr[a:b]]
                        rg[a:b] = [c[1] + v * ia for v in rg[a:b]]
                        rb[a:b] = [c[2] + v * ia for v in rb[a:b]]
                        ra[a:b] = [c[3] + v * ia for v in ra[a:b]]
                    x = b

    @staticmethod
    def _pixels(y, x0, x1, live, rows, colours, regions, rr, rg, rb, ra) -> None:
        inv = 1.0 / 255.0
        for x in range(x0, x1):
            sr = sg = sb = sa = 0.0
            for k in live:
                m = rows[k][x]
                if m:
                    c = colours[k]
                    if c is None:
                        c = regions[k][1].pixel(x, y, regions[k][2])
                    f = m * inv
                    sr += c[0] * f
                    sg += c[1] * f
                    sb += c[2] * f
                    sa += c[3] * f
            if sa <= 0.0:
                continue
            ia = 1.0 - sa * inv
            rr[x] = sr + rr[x] * ia
            rg[x] = sg + rg[x] * ia
            rb[x] = sb + rb[x] * ia
            ra[x] = sa + ra[x] * ia

    def to_rgba(self) -> bytes:
        """Straight-alpha 8-bit RGBA. Pixels with alpha below half a level become 0,0,0,0."""
        out = bytearray()
        for y in range(self.height):
            pa = self.pa[y]
            if not any(pa):
                out += bytes(self.width * 4)
                continue
            pr, pg, pb = self.pr[y], self.pg[y], self.pb[y]
            for x in range(self.width):
                a = pa[x]
                ia = int(a + 0.5)
                if ia <= 0:
                    out += b"\x00\x00\x00\x00"
                    continue
                if a > 255.0:
                    a = 255.0
                k = 255.0 / a
                out.append(min(255, int(pr[x] * k + 0.5)))
                out.append(min(255, int(pg[x] * k + 0.5)))
                out.append(min(255, int(pb[x] * k + 0.5)))
                out.append(min(255, ia))
        return bytes(out)


# ------------------------------------------------------------------------------------- shapes (v0.3)

Point = Tuple[float, float]


def arc_points(cx: float, cy: float, r: float, a0: float, a1: float, steps: int = 0) -> List[Point]:
    """Points on a circle arc from angle a0 to a1 (degrees, 0 = +x, 90 = down on screen), both ends included."""
    if steps <= 0:
        steps = max(4, int(math.ceil(abs(a1 - a0) / 5.0)))
    out: List[Point] = []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


class ShapeBuilder:
    """Collects strokes and fills as scanline spans and turns the union into one anti-aliased Mask.

    Same sampling rule as rounded_rect_mask: ss x ss samples per pixel, sample centres at (i + 0.5) / ss, a sample on
    an edge counts as inside. Everything added to one builder is a UNION (overlaps are not counted twice), so a
    polyline made of many capsules has exact round joins and a closed outline has no seams.
    """

    def __init__(self, width: int, height: int, ss: int = 4) -> None:
        if ss < 1:
            raise ValueError("ss must be at least 1")
        self.width, self.height, self.ss = width, height, ss
        self._rows: List[List[Tuple[int, int]]] = [[] for _ in range(height * ss)]

    # -- helpers
    def _put(self, sy: int, left: float, right: float) -> None:
        ss = self.ss
        a = max(0, math.ceil(left * ss - 0.5 - EPS))
        b = min(self.width * ss, math.floor(right * ss - 0.5 + EPS) + 1)
        if b > a:
            self._rows[sy].append((a, b))

    def _row_range(self, y_lo: float, y_hi: float) -> range:
        ss = self.ss
        lo = max(0, math.ceil(y_lo * ss - 0.5 - EPS))
        hi = min(self.height * ss - 1, math.floor(y_hi * ss - 0.5 + EPS))
        return range(lo, hi + 1)

    # -- primitives
    def add_capsule(self, x0: float, y0: float, x1: float, y1: float, r: float) -> None:
        """A segment grown by r: a stadium with round caps. r <= 0 adds nothing; x0,y0 == x1,y1 gives a disc."""
        if r <= 0:
            return
        ss = self.ss
        length = math.hypot(x1 - x0, y1 - y0)
        body: List[Point] = []
        if length > EPS:
            nx, ny = -(y1 - y0) / length * r, (x1 - x0) / length * r
            body = [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]
        ends = ((x0, y0),) if length <= EPS else ((x0, y0), (x1, y1))
        for sy in self._row_range(min(y0, y1) - r, max(y0, y1) + r):
            yc = (sy + 0.5) / ss
            left, right = math.inf, -math.inf
            for cx, cy in ends:
                d = yc - cy
                if abs(d) <= r:
                    dx = math.sqrt(max(0.0, r * r - d * d))
                    left, right = min(left, cx - dx), max(right, cx + dx)
            for i in range(len(body)):
                (xa, ya), (xb, yb) = body[i], body[(i + 1) % 4]
                if abs(ya - yb) < EPS:
                    if abs(yc - ya) <= EPS:
                        left, right = min(left, xa, xb), max(right, xa, xb)
                elif min(ya, yb) <= yc <= max(ya, yb):
                    x = xa + (yc - ya) * (xb - xa) / (yb - ya)
                    left, right = min(left, x), max(right, x)
            if right >= left:
                self._put(sy, left, right)

    def add_circle(self, cx: float, cy: float, r: float) -> None:
        """A filled disc."""
        self.add_capsule(cx, cy, cx, cy, r)

    def add_polyline(self, points: Sequence[Point], width: float, closed: bool = False) -> None:
        """A stroked path with round caps and round joins (width in pixels)."""
        r = width / 2.0
        pts = list(points)
        if not pts:
            return
        if len(pts) == 1:
            self.add_capsule(pts[0][0], pts[0][1], pts[0][0], pts[0][1], r)
            return
        pairs = list(zip(pts, pts[1:]))
        if closed:
            pairs.append((pts[-1], pts[0]))
        for (xa, ya), (xb, yb) in pairs:
            self.add_capsule(xa, ya, xb, yb, r)

    def add_arc(self, cx: float, cy: float, radius: float, a0: float, a1: float, width: float) -> None:
        """A stroked circle arc (angles in degrees, see arc_points)."""
        self.add_polyline(arc_points(cx, cy, radius, a0, a1), width)

    def add_polygon(self, points: Sequence[Point], rule: str = "nonzero") -> None:
        """A filled polygon (implicitly closed). rule 'nonzero' or 'evenodd'."""
        if rule not in ("nonzero", "evenodd"):
            raise ValueError("rule must be 'nonzero' or 'evenodd'")
        pts = list(points)
        if len(pts) < 3:
            return
        ss = self.ss
        crossings: Dict[int, List[Tuple[float, int]]] = {}
        for i in range(len(pts)):
            (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % len(pts)]
            if abs(ya - yb) < EPS:
                continue
            direction = 1 if yb > ya else -1
            y_lo, y_hi = min(ya, yb), max(ya, yb)
            first = max(0, math.ceil(y_lo * ss - 0.5 - EPS))
            last = min(self.height * ss - 1, math.ceil(y_hi * ss - 0.5 - EPS) - 1)
            for sy in range(first, last + 1):
                yc = (sy + 0.5) / ss
                x = xa + (yc - ya) * (xb - xa) / (yb - ya)
                crossings.setdefault(sy, []).append((x, direction))
        for sy, cr in crossings.items():
            cr.sort()
            winding, start = 0, 0.0
            for x, d in cr:
                if rule == "nonzero":
                    if winding == 0:
                        start = x
                    winding += d
                    if winding == 0:
                        self._put(sy, start, x)
                else:
                    if winding == 0:
                        start = x
                        winding = 1
                    else:
                        winding = 0
                        self._put(sy, start, x)

    def add_rounded_polygon(self, points: Sequence[Point], round_by: float) -> None:
        """A filled polygon whose corners are rounded by growing it with a closed stroke of width 2 * round_by."""
        self.add_polygon(points)
        if round_by > 0:
            self.add_polyline(points, 2 * round_by, closed=True)

    # -- result
    def to_mask(self) -> Mask:
        w, ss = self.width, self.ss
        n_sub = w * ss
        table = _count_table(ss)
        zero = bytes(w)
        rows: List[bytes] = []
        for py in range(self.height):
            diff: Optional[List[int]] = None
            for k in range(ss):
                spans = self._rows[py * ss + k]
                if not spans:
                    continue
                spans.sort()
                if diff is None:
                    diff = [0] * (n_sub + 1)
                cur_a, cur_b = spans[0]
                for a, b in spans[1:]:
                    if a <= cur_b:
                        cur_b = max(cur_b, b)
                    else:
                        diff[cur_a] += 1
                        diff[cur_b] -= 1
                        cur_a, cur_b = a, b
                diff[cur_a] += 1
                diff[cur_b] -= 1
            if diff is None:
                rows.append(zero)
                continue
            cover = list(accumulate(diff[:n_sub]))
            rows.append(bytes([table[sum(cover[x * ss:(x + 1) * ss])] for x in range(w)]))
        return Mask(w, self.height, rows)


def mask_union(a: Mask, b: Mask) -> Mask:
    """Per-pixel maximum (the union of two shapes whose edges only touch or overlap)."""
    _check_same(a, b)
    rows = []
    for ra, rb in zip(a.rows, b.rows):
        rows.append(ra if ra == rb or not any(rb) else (rb if not any(ra) else bytes(map(max, ra, rb))))
    return Mask(a.width, a.height, rows)


def mask_bounds(a: Mask) -> Optional[Tuple[int, int, int, int]]:
    """(x0, y0, x1, y1) of the non-empty area (x1, y1 exclusive), or None for an empty mask."""
    ys = [y for y, r in enumerate(a.rows) if any(r)]
    if not ys:
        return None
    x0 = min(a.width - len(a.rows[y].lstrip(b"\0")) for y in ys)
    x1 = max(len(a.rows[y].rstrip(b"\0")) for y in ys)
    return x0, ys[0], x1, ys[-1] + 1
