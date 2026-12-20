#!/usr/bin/env python3
"""slice_ui - cut a UI mockup PNG into 9-slice pieces and write the Roblox slice values (stdlib only).

Usage (manual borders, pixel insets measured from each edge of the source image):
    python slice_ui.py mockup.png --out out_dir --left 12 --right 12 --top 12 --bottom 12
Usage (heuristic detection, always confirm the result by eye):
    python slice_ui.py mockup.png --out out_dir --auto

Writes into --out (and nowhere else):
    <name>[--state].png                      unchanged byte-for-byte copy of the source
    pieces/<name>-<piece>[--state].png       the nine pieces (top-left, top, top-right, left, center, right,
                                             bottom-left, bottom, bottom-right); zero-size pieces are skipped
    slice_values[--state].json               pixel insets, piece rectangles, Roblox values, warnings
Names are kebab-case, the asset name is at most 48 characters, "--hover" / "--pressed" / "--disabled" style
state suffixes use a double dash, and --rename-on-collision picks name-2, name-3 ... instead of failing.

Roblox values: ScaleType = Slice, SliceCenter = Rect.new(left, top, width - right, height - bottom),
SliceScale = 1 / pixel_ratio unless --slice-scale is given. See references/ROBLOX_FACTS.md in the skill folder: the
official docs do NOT state the SliceCenter unit; source-image pixels is the documented-by-example reading
and is still to be confirmed in Studio. Roblox behaviour with a 0-pixel border is not verified.

Safety: existing files are never overwritten silently. Without --force the run stops (exit 1). With --force the
old files are first copied to <out>/slice_backup_<timestamp>/. --dry-run prints the JSON and writes nothing.
Output is deterministic: the same input and options give byte-identical files (backup folder names aside).

Exit codes: 0 ok, 1 usage or input error, 2 only warnings were raised and --strict was given.
Nothing is read from the network; no third-party packages are used.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import sys
import time
import unicodedata
from dataclasses import dataclass
from operator import sub
from typing import Any, Dict, List, Optional, Sequence, Tuple

import png_io
from png_io import PngError, PngImage

TOOL_VERSION = "0.1.0"
SCHEMA_VERSION = 1
MAX_NAME_LEN = 48
PIECE_GRID: Tuple[Tuple[str, str, str], ...] = (
    ("top-left", "top", "top-right"),
    ("left", "center", "right"),
    ("bottom-left", "bottom", "bottom-right"),
)


class UsageError(Exception):
    """A usage or input problem that maps to exit code 1."""


@dataclass(frozen=True)
class Insets:
    left: int
    right: int
    top: int
    bottom: int


@dataclass(frozen=True)
class Piece:
    key: str
    x: int
    y: int
    w: int
    h: int


# ------------------------------------------------------------------------------------------- naming

_TRANSLIT = {"\u0131": "i", "\u00df": "ss", "\u00f8": "o", "\u0111": "d", "\u0142": "l", "\u00e6": "ae", "\u0153": "oe"}


def slugify(text: str, max_len: int = MAX_NAME_LEN) -> str:
    """Lowercase kebab-case ASCII slug, at most max_len characters, never empty."""
    lowered = text.lower()
    for src, dst in _TRANSLIT.items():
        lowered = lowered.replace(src, dst)
    folded = unicodedata.normalize("NFKD", lowered).encode("ascii", "ignore").decode("ascii")
    slug = re.sub(r"[^a-z0-9]+", "-", folded).strip("-")[:max_len].strip("-")
    return slug or "asset"


def unique_slug(slug: str, taken: Sequence[str], max_len: int = MAX_NAME_LEN) -> str:
    """Return slug, or slug-2, slug-3 ... when it is already in taken (length limit kept)."""
    if slug not in taken:
        return slug
    n = 2
    while True:
        suffix = f"-{n}"
        candidate = slug[:max_len - len(suffix)].rstrip("-") + suffix
        if candidate not in taken:
            return candidate
        n += 1


def _num(value: float) -> Any:
    value = float(value)
    return int(value) if value.is_integer() else round(value, 6)


# ----------------------------------------------------------------------------------------- pixel helpers

def normalize_transparent(rgba: bytes) -> bytes:
    """Zero the RGB of fully transparent pixels so they compare equal (their colour is invisible)."""
    alpha = rgba[3::4]
    if 0 not in alpha:
        return rgba
    out = bytearray(rgba)
    for i in range(3, len(out), 4):
        if out[i] == 0:
            out[i - 3] = out[i - 2] = out[i - 1] = 0
    return bytes(out)


def maxdiff(a: bytes, b: bytes) -> int:
    """Largest absolute byte difference between two equal-length byte strings."""
    if a == b or not a:
        return 0
    return max(map(abs, map(sub, a, b)))


def crop(rgba: bytes, width: int, x: int, y: int, w: int, h: int) -> bytes:
    """Copy the w*h rectangle at (x, y) out of an RGBA buffer that is `width` pixels wide."""
    return b"".join(rgba[((y + r) * width + x) * 4:((y + r) * width + x + w) * 4] for r in range(h))


def region_max_step(norm: bytes, width: int, x0: int, y0: int, x1: int, y1: int, axis: str) -> int:
    """Largest difference between neighbouring pixels along axis 'x' or 'y' inside [x0,x1) x [y0,y1)."""
    best = 0
    if x1 <= x0 or y1 <= y0:
        return 0
    if axis == "x":
        for y in range(y0, y1):
            row = norm[(y * width + x0) * 4:(y * width + x1) * 4]
            if len(row) > 4:
                best = max(best, maxdiff(row[:-4], row[4:]))
    else:
        prev = None
        for y in range(y0, y1):
            row = norm[(y * width + x0) * 4:(y * width + x1) * 4]
            if prev is not None:
                best = max(best, maxdiff(prev, row))
            prev = row
    return best


def axis_map(src: int, lo: int, hi: int, out: int) -> List[int]:
    """For each output index, the source index under 9-slice rules (fixed ends, centre-sampled nearest stretch)."""
    mid_src, mid_out = src - lo - hi, out - lo - hi
    result: List[int] = []
    for o in range(out):
        if o < lo:
            result.append(o)
        elif o >= out - hi:
            result.append(src - (out - o))
        else:
            result.append(lo + ((o - lo) * 2 + 1) * mid_src // (2 * mid_out))
    return result


def stretch_nine_slice(rgba: bytes, width: int, height: int, ins: Insets, out_w: int, out_h: int) -> bytes:
    """Stretch an RGBA image to out_w x out_h: corners fixed, edges on one axis, centre on both (nearest)."""
    if out_w < ins.left + ins.right or out_h < ins.top + ins.bottom:
        raise UsageError(f"target size {out_w}x{out_h} is smaller than the fixed borders "
                         f"({ins.left + ins.right}x{ins.top + ins.bottom})")
    xmap = axis_map(width, ins.left, ins.right, out_w)
    ymap = axis_map(height, ins.top, ins.bottom, out_h)
    cache: Dict[int, bytes] = {}
    rows: List[bytes] = []
    for sy in ymap:
        row = cache.get(sy)
        if row is None:
            base = sy * width * 4
            row = b"".join([rgba[base + sx * 4:base + sx * 4 + 4] for sx in xmap])
            cache[sy] = row
        rows.append(row)
    return b"".join(rows)


def assemble_pieces(width: int, height: int, placed: Sequence[Tuple[int, int, int, int, bytes]]) -> bytes:
    """Paste (x, y, w, h, rgba) pieces onto a transparent width x height canvas."""
    canvas = bytearray(width * height * 4)
    for x, y, w, h, data in placed:
        for r in range(h):
            start = ((y + r) * width + x) * 4
            canvas[start:start + w * 4] = data[r * w * 4:(r + 1) * w * 4]
    return bytes(canvas)


# ---------------------------------------------------------------------------------------- geometry

def validate_insets(width: int, height: int, ins: Insets) -> List[str]:
    """Raise UsageError for impossible borders; return warnings for legal-but-suspicious ones."""
    for name, value in (("left", ins.left), ("right", ins.right), ("top", ins.top), ("bottom", ins.bottom)):
        if value < 0:
            raise UsageError(f"--{name} must be 0 or larger (got {value})")
    if ins.left + ins.right >= width:
        raise UsageError(f"left+right borders ({ins.left}+{ins.right}) must be smaller than the image width "
                         f"{width}: the centre needs at least 1 px")
    if ins.top + ins.bottom >= height:
        raise UsageError(f"top+bottom borders ({ins.top}+{ins.bottom}) must be smaller than the image height "
                         f"{height}: the centre needs at least 1 px")
    warnings: List[str] = []
    for name, value, size in (("left", ins.left, width), ("right", ins.right, width),
                              ("top", ins.top, height), ("bottom", ins.bottom, height)):
        if value * 2 > size:
            warnings.append(f"{name} border ({value}) is more than half of the image size ({size})")
    cw, ch = width - ins.left - ins.right, height - ins.top - ins.bottom
    if cw == 1:
        warnings.append("centre is 1 px wide: horizontal stretch repeats a single pixel column")
    if ch == 1:
        warnings.append("centre is 1 px tall: vertical stretch repeats a single pixel row")
    return warnings


def plan_pieces(width: int, height: int, ins: Insets) -> Tuple[List[Piece], List[Dict[str, str]]]:
    """Return the non-empty pieces and a list of omitted (zero-size) ones."""
    xs = [0, ins.left, width - ins.right, width]
    ys = [0, ins.top, height - ins.bottom, height]
    pieces: List[Piece] = []
    omitted: List[Dict[str, str]] = []
    for row, keys in enumerate(PIECE_GRID):
        for col, key in enumerate(keys):
            w, h = xs[col + 1] - xs[col], ys[row + 1] - ys[row]
            if w <= 0 or h <= 0:
                omitted.append({"name": key, "reason": "zero-size (border is 0)"})
            else:
                pieces.append(Piece(key, xs[col], ys[row], w, h))
    return pieces, omitted


def stretch_zone_warnings(img: PngImage, ins: Insets, tolerance: int) -> List[str]:
    """Warn when a stretched zone (edges, centre) is not uniform along its stretch direction."""
    norm = normalize_transparent(img.rgba)
    w, h = img.width, img.height
    xl, xr, yt, yb = ins.left, w - ins.right, ins.top, h - ins.bottom
    checks = [("top edge", xl, 0, xr, yt, "x"), ("bottom edge", xl, yb, xr, h, "x"),
              ("left edge", 0, yt, xl, yb, "y"), ("right edge", xr, yt, w, yb, "y"),
              ("centre", xl, yt, xr, yb, "x"), ("centre", xl, yt, xr, yb, "y")]
    warnings: List[str] = []
    for label, x0, y0, x1, y1, axis in checks:
        step = region_max_step(norm, w, x0, y0, x1, y1, axis)
        if step > tolerance:
            warnings.append(f"{label} varies along {axis} (max neighbour step {step} > {tolerance}): "
                            f"stretching it will smear detail; move the border or simplify the mockup")
    return warnings


# ------------------------------------------------------------------------------------ auto detection

def _detect_axis(sigs: List[bytes], transparent: List[bool], tol: int) -> Dict[str, Any]:
    n = len(sigs)
    d = [maxdiff(sigs[i], sigs[i + 1]) for i in range(n - 1)]
    runs: List[Tuple[int, int]] = []
    start = 0
    for i, v in enumerate(d):
        if v > tol:
            runs.append((start, i))
            start = i + 1
    runs.append((start, n - 1))
    cands = [r for r in runs if not all(transparent[r[0]:r[1] + 1])]
    margin_skipped = bool(cands) and len(cands) < len(runs)
    if not cands:
        cands = runs
    centre = (n - 1) / 2
    ordered = sorted(cands, key=lambda r: (r[1] - r[0] + 1, -abs((r[0] + r[1]) / 2 - centre)), reverse=True)
    a, b = ordered[0]
    length = b - a + 1
    second = (ordered[1][1] - ordered[1][0] + 1) if len(ordered) > 1 else 0
    bounds = ([d[a - 1]] if a > 0 else []) + ([d[b]] if b < n - 1 else [])
    clarity = 0.5 if not bounds else min(1.0, min(bounds) / max(16, 4 * tol))
    size_factor = min(1.0, length / 4)
    ambiguous = second >= 2 and second >= 0.6 * length
    no_band = length == 1 and n >= 3
    conf = clarity * size_factor * (0.6 if ambiguous else 1.0)
    if no_band:
        conf = min(conf, 0.1)
    return {"band": [a, b], "band_length": length, "lo": a, "hi": n - 1 - b, "confidence": conf,
            "boundary_diffs": bounds, "ambiguous": ambiguous, "no_band": no_band, "margin_skipped": margin_skipped,
            "span": maxdiff(sigs[a], sigs[b])}


def detect_insets(img: PngImage, tolerance: int = 6) -> Tuple[Insets, Dict[str, Any], List[str]]:
    """Heuristic border detection: the stretchable centre is the longest run of neighbouring columns (rows)
    that are identical within `tolerance` (max channel difference), ignoring fully transparent margins.
    Returns (insets, details, warnings). It is a guess: the confidence is never 1.0."""
    w, h = img.width, img.height
    norm = normalize_transparent(img.rgba)
    alpha = img.rgba[3::4]
    stride = w * 4
    col_sigs = [b"".join(norm[x * 4 + c::stride] for c in range(4)) for x in range(w)]
    row_sigs = [norm[y * stride:(y + 1) * stride] for y in range(h)]
    col_tr = [not any(alpha[x::w]) for x in range(w)]
    row_tr = [not any(alpha[y * w:(y + 1) * w]) for y in range(h)]
    ax = _detect_axis(col_sigs, col_tr, tolerance)
    ay = _detect_axis(row_sigs, row_tr, tolerance)
    ins = Insets(ax["lo"], ax["hi"], ay["lo"], ay["hi"])
    conf = min(0.95, ax["confidence"], ay["confidence"])
    label = "low" if conf < 0.4 else ("medium" if conf < 0.75 else "high")
    warns: List[str] = []
    for name, ad, size in (("horizontal", ax, w), ("vertical", ay, h)):
        if ad["no_band"]:
            warns.append(f"auto: no uniform {name} band found; the middle pixel line was used as a 1 px centre")
        if ad["ambiguous"]:
            warns.append(f"auto: {name} axis is ambiguous (a second uniform band of similar size exists)")
        if ad["margin_skipped"]:
            warns.append(f"auto: fully transparent {name} margin ignored; it counts as part of the border, "
                         f"consider trimming the canvas")
        if ad["band_length"] == size:
            warns.append(f"auto: the whole {name} axis is uniform, so no {name} border was detected")
    if ins.left != ins.right and min(ins.left, ins.right) > 0 and abs(ins.left - ins.right) > 2:
        warns.append(f"auto: left ({ins.left}) and right ({ins.right}) borders differ; check the mockup is symmetric")
    if ins.top != ins.bottom and min(ins.top, ins.bottom) > 0 and abs(ins.top - ins.bottom) > 2:
        warns.append(f"auto: top ({ins.top}) and bottom ({ins.bottom}) borders differ; check the mockup is symmetric")
    if label == "low":
        warns.append(f"auto: detection confidence is low ({conf:.2f}); confirm or give --left/--right/--top/--bottom")
    details = {"method": "longest run of identical neighbouring columns/rows (heuristic)", "tolerance": tolerance,
               "confidence": round(conf, 2), "confidence_label": label,
               "horizontal": {k: ax[k] for k in ("band", "band_length", "span")},
               "vertical": {k: ay[k] for k in ("band", "band_length", "span")},
               "note": "heuristic guess, not a guarantee; confirm visually"}
    return ins, details, warns


# --------------------------------------------------------------------------------------------- report

def luau_snippet(asset: str, img_w: int, img_h: int, ins: Insets, slice_scale: float) -> str:
    return "\n".join([
        f"-- ui-forger: {asset}",
        "local image = script.Parent -- an ImageLabel or ImageButton that shows the uploaded source image",
        "image.ScaleType = Enum.ScaleType.Slice",
        f"image.SliceCenter = Rect.new({ins.left}, {ins.top}, {img_w - ins.right}, {img_h - ins.bottom})",
        f"image.SliceScale = {_num(slice_scale)}",
    ])


def build_report(img: PngImage, ins: Insets, asset: str, state: Optional[str], pixel_ratio: float,
                 slice_scale: float, source_file: str, sha256: str, pieces: List[Piece],
                 omitted: List[Dict[str, str]], piece_files: Dict[str, str], auto: Optional[Dict[str, Any]],
                 warnings: List[str]) -> Dict[str, Any]:
    transparent = img.rgba[3::4].count(0)
    return {
        "schema_version": SCHEMA_VERSION,
        "asset_name": asset,
        "state": state,
        "source": {"file": source_file, "width": img.width, "height": img.height, "sha256": sha256,
                   "transparent_pixels": transparent},
        "pixel_ratio": _num(pixel_ratio),
        "insets": {"left": ins.left, "right": ins.right, "top": ins.top, "bottom": ins.bottom},
        "pieces": [{"name": p.key, "file": piece_files[p.key], "x": p.x, "y": p.y, "w": p.w, "h": p.h}
                   for p in pieces],
        "omitted": omitted,
        "roblox": {
            "ScaleType": "Slice",
            "SliceCenter": {"min": {"x": ins.left, "y": ins.top},
                            "max": {"x": img.width - ins.right, "y": img.height - ins.bottom}},
            "SliceScale": _num(slice_scale),
            "luau": luau_snippet(asset, img.width, img.height, ins, slice_scale),
        },
        "atlas": None,
        "auto_detect": auto,
        "warnings": warnings,
        "tool_version": TOOL_VERSION,
    }


def dumps_json(data: Any) -> str:
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"


# ----------------------------------------------------------------------------------------------- IO

def guard_outputs(out_dir: str, rels: Sequence[str], force: bool, backup_prefix: str) -> Optional[str]:
    """Refuse to overwrite existing files unless force; with force copy them to a backup folder first."""
    if os.path.exists(out_dir) and not os.path.isdir(out_dir):
        raise UsageError(f"--out {out_dir} exists and is not a folder")
    existing = [r for r in rels if os.path.exists(os.path.join(out_dir, r))]
    if not existing:
        return None
    if not force:
        raise UsageError(f"refusing to overwrite {len(existing)} existing file(s) in {out_dir} "
                         f"(first: {existing[0]}); use --force (old files are copied to a backup folder first)"
                         f" or --rename-on-collision")
    stamp = time.strftime("%Y%m%d-%H%M%S")
    backup = os.path.join(out_dir, f"{backup_prefix}_backup_{stamp}")
    n = 2
    while os.path.exists(backup):
        backup = os.path.join(out_dir, f"{backup_prefix}_backup_{stamp}-{n}")
        n += 1
    for rel in existing:
        target = os.path.join(backup, rel)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copyfile(os.path.join(out_dir, rel), target)
    return backup


def planned_paths(asset: str, state: Optional[str], n: int, keys: Sequence[str]) -> Dict[str, Any]:
    """Relative output paths for collision round n (n=1 means no -N suffix on the JSON name)."""
    sfx = f"--{state}" if state else ""
    nsfx = "" if n == 1 else f"-{n}"
    return {"source": f"{asset}{sfx}.png",
            "pieces": {k: f"pieces/{asset}-{k}{sfx}.png" for k in keys},
            "json": f"slice_values{nsfx}{sfx}.json"}


class _Parser(argparse.ArgumentParser):
    def error(self, message: str) -> None:  # usage errors exit with 1, not argparse's default 2
        self.print_usage(sys.stderr)
        print(f"{self.prog}: error: {message}", file=sys.stderr)
        raise SystemExit(1)


def build_parser() -> argparse.ArgumentParser:
    p = _Parser(prog="slice_ui.py", description=__doc__,
                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("input", help="source mockup, a PNG (8-bit, not interlaced; convert JPEG/WebP to PNG first)")
    p.add_argument("--out", help="output folder (created if missing); required unless --dry-run")
    p.add_argument("--left", type=int, help="left border in source pixels")
    p.add_argument("--right", type=int, help="right border in source pixels")
    p.add_argument("--top", type=int, help="top border in source pixels")
    p.add_argument("--bottom", type=int, help="bottom border in source pixels")
    p.add_argument("--auto", action="store_true", help="detect borders heuristically (prints a confidence value)")
    p.add_argument("--auto-tolerance", type=int, default=6,
                   help="max channel difference still counted as 'identical' by --auto (default 6)")
    p.add_argument("--uniform-tolerance", type=int, default=6,
                   help="warn when a stretched zone has a neighbour step above this (default 6)")
    p.add_argument("--name", help="asset name (default: input file name); slugified to kebab-case, max 48 chars")
    p.add_argument("--state", help="state suffix, e.g. hover, pressed, disabled; adds --<state> to every file name")
    p.add_argument("--pixel-ratio", type=float, default=1.0,
                   help="source image is authored at this multiple of the logical size (default 1)")
    p.add_argument("--slice-scale", type=float,
                   help="Roblox SliceScale to write (default 1/pixel-ratio)")
    p.add_argument("--force", action="store_true", help="overwrite existing output files (old ones are backed up)")
    p.add_argument("--rename-on-collision", action="store_true",
                   help="use name-2, name-3 ... instead of failing when the output names already exist")
    p.add_argument("--dry-run", action="store_true", help="print the JSON report only; write nothing")
    p.add_argument("--strict", action="store_true", help="exit 2 when any warning was raised")
    return p


def _read_source(path: str) -> Tuple[bytes, PngImage]:
    try:
        with open(path, "rb") as handle:
            data = handle.read()
    except OSError as exc:
        raise UsageError(f"cannot read input {path}: {exc.strerror or exc}") from exc
    try:
        return data, png_io.decode_png(data)
    except PngError as exc:
        raise UsageError(f"{path}: {exc}") from exc


def run(args: argparse.Namespace) -> int:
    if args.pixel_ratio <= 0:
        raise UsageError("--pixel-ratio must be greater than 0")
    if args.slice_scale is not None and args.slice_scale <= 0:
        raise UsageError("--slice-scale must be greater than 0")
    if args.auto_tolerance < 0 or args.uniform_tolerance < 0:
        raise UsageError("tolerances must be 0 or larger")
    manual = [args.left, args.right, args.top, args.bottom]
    if args.auto and any(v is not None for v in manual):
        raise UsageError("use either --auto or --left/--right/--top/--bottom, not both")
    if not args.auto and all(v is None for v in manual):
        raise UsageError("give at least one of --left/--right/--top/--bottom (missing ones count as 0), or --auto")
    if not args.dry_run and not args.out:
        raise UsageError("--out is required (or use --dry-run)")
    state = None
    if args.state is not None:
        state = slugify(args.state)
        if state == "asset" and not re.search(r"[A-Za-z0-9]", args.state):
            raise UsageError("--state must contain letters or digits")

    data, img = _read_source(args.input)
    auto_details: Optional[Dict[str, Any]] = None
    warnings: List[str] = []
    if args.auto:
        ins, auto_details, auto_warns = detect_insets(img, args.auto_tolerance)
        warnings += auto_warns
    else:
        ins = Insets(*(0 if v is None else v for v in manual))
    warnings += validate_insets(img.width, img.height, ins)
    pieces, omitted = plan_pieces(img.width, img.height, ins)
    warnings += stretch_zone_warnings(img, ins, args.uniform_tolerance)
    alpha = img.rgba[3::4]
    if not any(alpha):
        warnings.append("the whole image is fully transparent")
    else:
        for p in pieces:
            if p.key == "center" and not any(crop(img.rgba, img.width, p.x, p.y, p.w, p.h)[3::4]):
                warnings.append("the centre piece is fully transparent (fine for a hollow frame)")
    ratio = args.pixel_ratio
    if ratio != 1 and (img.width % ratio or img.height % ratio or any(
            v % ratio for v in (ins.left, ins.right, ins.top, ins.bottom))):
        warnings.append(f"size or borders are not multiples of pixel-ratio {_num(ratio)}: "
                        f"logical borders would be fractional")
    slice_scale = args.slice_scale if args.slice_scale is not None else 1.0 / ratio

    base = slugify(args.name if args.name else os.path.splitext(os.path.basename(args.input))[0])
    keys = [p.key for p in pieces]
    asset, n = base, 1
    if not args.dry_run and args.out:
        if args.rename_on_collision:
            taken: List[str] = []
            while True:
                asset = unique_slug(base, taken)
                paths = planned_paths(asset, state, n, keys)
                rels = [paths["source"], paths["json"], *paths["pieces"].values()]
                if not any(os.path.exists(os.path.join(args.out, r)) for r in rels):
                    break
                taken.append(asset)
                n += 1
    paths = planned_paths(asset, state, n, keys)
    report = build_report(img, ins, asset, state, ratio, slice_scale, paths["source"],
                          hashlib.sha256(data).hexdigest(), pieces, omitted, paths["pieces"], auto_details, warnings)
    text = dumps_json(report)

    if args.dry_run:
        sys.stdout.write(text)
    else:
        out = args.out
        rels = [paths["json"], *paths["pieces"].values()]
        same_as_input = os.path.exists(os.path.join(out, paths["source"])) and \
            os.path.samefile(args.input, os.path.join(out, paths["source"]))
        if not same_as_input:
            rels.insert(0, paths["source"])
        backup = guard_outputs(out, rels, args.force, "slice")
        os.makedirs(os.path.join(out, "pieces"), exist_ok=True)
        if not same_as_input:
            with open(os.path.join(out, paths["source"]), "wb") as handle:
                handle.write(data)
        for p in pieces:
            png_io.write_png(os.path.join(out, paths["pieces"][p.key]), p.w, p.h,
                             crop(img.rgba, img.width, p.x, p.y, p.w, p.h))
        with open(os.path.join(out, paths["json"]), "wb") as handle:
            handle.write(text.encode("utf-8"))
        print(f"{asset}: {img.width}x{img.height}, insets L{ins.left} R{ins.right} T{ins.top} B{ins.bottom}, "
              f"SliceCenter Rect.new({ins.left}, {ins.top}, {img.width - ins.right}, {img.height - ins.bottom}), "
              f"SliceScale {_num(slice_scale)}")
        print(f"wrote {len(pieces)} pieces + source copy + {paths['json']} to {out}")
        if backup:
            print(f"previous files were backed up to {backup}")
        if auto_details:
            print(f"auto-detect (heuristic, confirm visually): confidence {auto_details['confidence_label']} "
                  f"({auto_details['confidence']})")
    for w in warnings:
        print(f"warning: {w}", file=sys.stderr)
    return 2 if (warnings and args.strict) else 0


def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    parser = build_parser()
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return exc.code if isinstance(exc.code, int) else 1
    try:
        return run(args)
    except UsageError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    except (PngError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
