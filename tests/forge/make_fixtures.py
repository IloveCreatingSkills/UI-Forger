"""Procedural test fixtures: tiny PNGs built in code, plus an independent hand-written PNG builder.

The hand-written builder (build_png) implements all five scanline filters itself, so the decoder in
skills/ui-forger/scripts/forge/png_io.py is tested against code that does not share its implementation.
Run directly (python tests/forge/make_fixtures.py OUT_DIR) to write a few example PNGs for manual experiments.
"""
from __future__ import annotations

import contextlib
import io
import os
import struct
import sys
import zlib
from typing import Callable, List, Optional, Sequence, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.normpath(os.path.join(HERE, "..", "..", "skills", "ui-forger", "scripts", "forge"))
if SCRIPTS not in sys.path:
    sys.path.insert(0, SCRIPTS)

import png_io  # noqa: E402

SIGNATURE = b"\x89PNG\r\n\x1a\n"


def chunk(ctype: bytes, body: bytes) -> bytes:
    return struct.pack(">I", len(body)) + ctype + body + struct.pack(">I", zlib.crc32(ctype + body) & 0xFFFFFFFF)


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def filter_row(ftype: int, row: bytes, prev: bytes, bpp: int) -> bytes:
    """Apply PNG filter ftype (0-4) to one raw scanline."""
    out = bytearray(len(row))
    for i, x in enumerate(row):
        a = row[i - bpp] if i >= bpp else 0
        b = prev[i]
        c = prev[i - bpp] if i >= bpp else 0
        if ftype == 0:
            pred = 0
        elif ftype == 1:
            pred = a
        elif ftype == 2:
            pred = b
        elif ftype == 3:
            pred = (a + b) >> 1
        else:
            pred = _paeth(a, b, c)
        out[i] = (x - pred) & 255
    return bytes(out)


def build_png(width: int, height: int, color_type: int, rows: Sequence[bytes], *, bit_depth: int = 8,
              filter_types: Optional[Sequence[int]] = None, palette: Optional[bytes] = None,
              trns: Optional[bytes] = None, interlace: int = 0, before_idat: Sequence[bytes] = (),
              idat_parts: int = 1) -> bytes:
    """Build PNG bytes from raw sample rows. `height` may differ from len(rows) to make broken files."""
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color_type]
    bpp = channels
    prev = bytes(width * channels)
    raw = bytearray()
    for y, row in enumerate(rows):
        ft = filter_types[y % len(filter_types)] if filter_types else 0
        raw.append(ft)
        raw += filter_row(ft, row, prev, bpp)
        prev = row
    comp = zlib.compress(bytes(raw), 9)
    parts = max(1, idat_parts)
    size = max(1, -(-len(comp) // parts))
    pieces = [comp[i:i + size] for i in range(0, len(comp), size)] or [b""]
    out = bytearray(SIGNATURE)
    out += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, bit_depth, color_type, 0, 0, interlace))
    if palette is not None:
        out += chunk(b"PLTE", palette)
    if trns is not None:
        out += chunk(b"tRNS", trns)
    for extra in before_idat:
        out += extra
    for piece in pieces:
        out += chunk(b"IDAT", piece)
    out += chunk(b"IEND", b"")
    return bytes(out)


def header_only_png(width: int, height: int, bit_depth: int = 8, color_type: int = 6, interlace: int = 0) -> bytes:
    """Signature + IHDR only: enough for store_sizes (it reads headers), not decodable."""
    return SIGNATURE + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, bit_depth, color_type, 0, 0, interlace))


def pattern_bytes(n: int, seed: int = 7) -> bytes:
    """Deterministic pseudo-random bytes (no `random` module needed)."""
    return bytes((i * 37 + i * i * 11 + seed * 13 + (i >> 3) * 5) % 256 for i in range(n))


def solid(w: int, h: int, rgba: Tuple[int, int, int, int]) -> bytes:
    return bytes(rgba) * (w * h)


def button(w: int = 24, h: int = 24, border: int = 4, rounded: bool = True) -> bytes:
    """RGBA button: dark outline `border` px thick, vertical gradient inside, transparent rounded corner pixels."""
    out = bytearray()
    inner_h = max(1, h - 2 * border)
    for y in range(h):
        for x in range(w):
            edge = x < border or y < border or x >= w - border or y >= h - border
            if edge:
                px = (40, 40, 40, 255)
            else:
                t = (y - border) / max(1, inner_h - 1)
                px = (round(95 + (45 - 95) * t), round(168 + (111 - 168) * t), round(255 + (209 - 255) * t), 255)
            if rounded:
                cx = min(x, w - 1 - x)
                cy = min(y, h - 1 - y)
                if cx < border and cy < border and (border - cx - 0.5) ** 2 + (border - cy - 0.5) ** 2 > border ** 2:
                    px = (0, 0, 0, 0)
            out += bytes(px)
    return bytes(out)


def padded(rgba: bytes, w: int, h: int, pad: int) -> Tuple[bytes, int, int]:
    """Surround an RGBA image with `pad` fully transparent pixels on every side."""
    nw, nh = w + 2 * pad, h + 2 * pad
    out = bytearray(nw * nh * 4)
    for y in range(h):
        start = ((y + pad) * nw + pad) * 4
        out[start:start + w * 4] = rgba[y * w * 4:(y + 1) * w * 4]
    return bytes(out), nw, nh


def save(path: str, w: int, h: int, rgba: bytes) -> str:
    png_io.write_png(path, w, h, rgba)
    return path


def run_cli(main: Callable[[Optional[Sequence[str]]], int], argv: Sequence[str]) -> Tuple[int, str, str]:
    """Call a script's main(argv) and return (exit code, stdout, stderr)."""
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = main(list(argv))
    return code, out.getvalue(), err.getvalue()


def list_files(root: str) -> List[str]:
    found = []
    for base, _dirs, names in os.walk(root):
        for name in names:
            found.append(os.path.relpath(os.path.join(base, name), root).replace("\\", "/"))
    return sorted(found)


if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else "fixtures_out"
    os.makedirs(target, exist_ok=True)
    save(os.path.join(target, "button_24.png"), 24, 24, button())
    save(os.path.join(target, "odd_7x5.png"), 7, 5, pattern_bytes(7 * 5 * 4))
    save(os.path.join(target, "one_pixel.png"), 1, 1, bytes((10, 20, 30, 255)))
    print("wrote fixtures to", target)
