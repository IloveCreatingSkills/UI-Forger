#!/usr/bin/env python3
"""compare - check a slice_ui.py result by rebuilding and stretching the 9-slice (stdlib only).

Usage:
    python compare.py out_dir                       # or out_dir/slice_values.json
    python compare.py out_dir --scales 2x1 1x2 3x3 --sizes 300x100 --reference bigger_mockup.png --out cmp --strict

What it does:
  1. Rebuild at native size: pastes the piece PNGs listed in slice_values.json back together and compares the
     result with the unchanged source copy. It must be identical (max abs diff 0).
  2. Stretch to each test size with the 9-slice rules (corners fixed, edges stretched on one axis, centre on
     both, nearest-neighbour). Defaults: 2x width, 2x height, 3x both. Add --scales (factors like 1.5x2) and/or
     --sizes (pixels like 300x100).
  3. Per size: corner pixels unchanged, neighbour-step uniformity of edges and centre, alpha-halo check, and
     (with --reference) mean abs diff and percent of differing pixels against the reference image resized to
     the same size (--resample nearest|bilinear).
  4. Writes stretch_WxH.png, diff_WxH.png (only with --reference), diff_native.png (only if step 1 differs)
     and compare.json into --out (default ./compare_out). Existing files need --force (they are backed up).

Alpha-halo heuristic: a semi-transparent pixel (0<alpha<255) that touches a fully transparent pixel and whose
colour differs from the mean of its opaque neighbours by more than --halo-threshold is counted. Fully opaque
fringe pixels are not detected, and 1 px outlines are not flagged. It is a hint, not proof.
Uniformity is measured as the largest colour step between neighbouring pixels along the stretch axis; it does
not judge whether a gradient looks good when scaled.

Thresholds are configurable. They only affect the exit code with --strict.
Exit codes: 0 ok (or thresholds failed without --strict), 1 usage or input error, 2 a threshold failed and
--strict was given.
"""
from __future__ import annotations

import argparse
import glob
import json
import math
import os
import re
import sys
from operator import sub
from typing import Any, Dict, List, Optional, Sequence, Tuple

import png_io
import slice_ui
from png_io import PngError
from slice_ui import Insets, UsageError

TOOL_VERSION = slice_ui.TOOL_VERSION
SCHEMA_VERSION = 1


# --------------------------------------------------------------------------------------------- loading

def find_slice_values(path: str) -> str:
    if os.path.isdir(path):
        found = sorted(glob.glob(os.path.join(path, "slice_values*.json")))
        if not found:
            raise UsageError(f"no slice_values*.json found in {path}")
        if len(found) > 1:
            raise UsageError(f"several slice_values*.json in {path}; pass one of them explicitly")
        return found[0]
    if not os.path.isfile(path):
        raise UsageError(f"not found: {path}")
    return path


def load_slice_values(path: str) -> Tuple[str, Dict[str, Any]]:
    json_path = find_slice_values(path)
    try:
        with open(json_path, "rb") as handle:
            data = json.loads(handle.read().decode("utf-8"))
    except (OSError, ValueError) as exc:
        raise UsageError(f"cannot read {json_path}: {exc}") from exc
    for key in ("source", "insets", "pieces"):
        if key not in data:
            raise UsageError(f"{json_path}: missing key '{key}' (not a slice_values.json from slice_ui.py?)")
    return os.path.dirname(os.path.abspath(json_path)), data


def _read(path: str) -> png_io.PngImage:
    try:
        return png_io.read_png(path)
    except PngError as exc:
        raise UsageError(f"{path}: {exc}") from exc


def rebuild_native(base: str, data: Dict[str, Any]) -> Tuple[png_io.PngImage, bytes, Insets]:
    """Return (source image, rebuilt-from-pieces RGBA, insets)."""
    src = data["source"]
    source = _read(os.path.join(base, src["file"]))
    if (source.width, source.height) != (src["width"], src["height"]):
        raise UsageError("source copy size does not match slice_values.json")
    ins = Insets(**{k: int(data["insets"][k]) for k in ("left", "right", "top", "bottom")})
    placed = []
    for piece in data["pieces"]:
        img = _read(os.path.join(base, piece["file"]))
        if (img.width, img.height) != (piece["w"], piece["h"]):
            raise UsageError(f"piece {piece['file']} is {img.width}x{img.height}, expected {piece['w']}x{piece['h']}")
        placed.append((piece["x"], piece["y"], piece["w"], piece["h"], img.rgba))
    return source, slice_ui.assemble_pieces(source.width, source.height, placed), ins


# ------------------------------------------------------------------------------------------ resizing

def resize_nearest(rgba: bytes, w: int, h: int, nw: int, nh: int) -> bytes:
    xm = [((o * 2 + 1) * w) // (2 * nw) for o in range(nw)]
    ym = [((o * 2 + 1) * h) // (2 * nh) for o in range(nh)]
    rows = []
    for sy in ym:
        base = sy * w * 4
        rows.append(b"".join([rgba[base + sx * 4:base + sx * 4 + 4] for sx in xm]))
    return b"".join(rows)


def _axis_weights(src: int, dst: int) -> List[Tuple[int, int, float]]:
    out = []
    for o in range(dst):
        f = (o + 0.5) * src / dst - 0.5
        i0 = math.floor(f)
        t = f - i0
        out.append((min(max(i0, 0), src - 1), min(max(i0 + 1, 0), src - 1), t))
    return out


def resize_bilinear(rgba: bytes, w: int, h: int, nw: int, nh: int) -> bytes:
    xw, yw = _axis_weights(w, nw), _axis_weights(h, nh)
    out = bytearray(nw * nh * 4)
    pos = 0
    for y0, y1, ty in yw:
        for x0, x1, tx in xw:
            for c in range(4):
                a = rgba[(y0 * w + x0) * 4 + c] * (1 - tx) + rgba[(y0 * w + x1) * 4 + c] * tx
                b = rgba[(y1 * w + x0) * 4 + c] * (1 - tx) + rgba[(y1 * w + x1) * 4 + c] * tx
                out[pos] = int(a * (1 - ty) + b * ty + 0.5)
                pos += 1
    return bytes(out)


# ------------------------------------------------------------------------------------------- metrics

def diff_stats(a: bytes, b: bytes, threshold: int) -> Dict[str, Any]:
    """Compare two equal-size RGBA buffers: mean/max abs diff over all channels, and differing pixels."""
    if len(a) != len(b):
        raise ValueError("buffers differ in length")
    if a == b:
        return {"mean_abs_diff": 0.0, "max_abs_diff": 0, "differing_pixels": 0, "percent_diff_pixels": 0.0}
    diffs = list(map(abs, map(sub, a, b)))
    n_pixels = len(a) // 4
    count = 0
    for i in range(0, len(diffs), 4):
        if max(diffs[i:i + 4]) > threshold:
            count += 1
    return {"mean_abs_diff": sum(diffs) / len(diffs), "max_abs_diff": max(diffs),
            "differing_pixels": count, "percent_diff_pixels": 100.0 * count / n_pixels}


def make_diff_image(shown: bytes, other: bytes, threshold: int) -> bytes:
    """Opaque RGB-in-RGBA image: pixels over the threshold red, the rest the shown image faded to 30%."""
    out = bytearray(len(shown))
    for i in range(0, len(shown), 4):
        if max(abs(shown[i + c] - other[i + c]) for c in range(4)) > threshold:
            out[i:i + 4] = b"\xff\x00\x00\xff"
        else:
            for c in range(3):
                out[i + c] = (shown[i + c] * 3 + 255 * 7 + 5) // 10
            out[i + 3] = 255
    return bytes(out)


def halo_stats(rgba: bytes, w: int, h: int, threshold: int, mode: str = "mean") -> Dict[str, Any]:
    """Count edge pixels next to full transparency whose colour is far from their opaque neighbours.

    Which pixels are examined is the same in both modes (semi-transparent, touching a fully transparent pixel, with
    at least one opaque 8-neighbour). mode "mean" (default): distance to the mean colour of the opaque neighbours.
    mode "nearest": distance to the closest pixel within 2 px that is at least half opaque, so the anti-aliased
    corner of a thin high-contrast border (its colour exists one pixel further along the border) is not flagged,
    while a matte fringe, whose colour exists nowhere nearby, still is."""
    alpha = rgba[3::4]
    edge = semi = halo = 0
    for y in range(h):
        for x in range(w):
            a = alpha[y * w + x]
            if a == 0:
                continue
            touches = ((x > 0 and alpha[y * w + x - 1] == 0) or (x < w - 1 and alpha[y * w + x + 1] == 0) or
                       (y > 0 and alpha[(y - 1) * w + x] == 0) or (y < h - 1 and alpha[(y + 1) * w + x] == 0))
            if not touches:
                continue
            edge += 1
            if a == 255:
                continue
            semi += 1
            sums, cnt = [0, 0, 0], 0
            base = (y * w + x) * 4
            nearest = 256
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    nx, ny = x + dx, y + dy
                    if not ((dx or dy) and 0 <= nx < w and 0 <= ny < h):
                        continue
                    na = alpha[ny * w + nx]
                    nb = (ny * w + nx) * 4
                    if na >= 128:
                        nearest = min(nearest, max(abs(rgba[base + c] - rgba[nb + c]) for c in range(3)))
                    if na == 255 and abs(dx) <= 1 and abs(dy) <= 1:
                        for c in range(3):
                            sums[c] += rgba[nb + c]
                        cnt += 1
            if cnt == 0:
                continue
            dist = nearest if mode == "nearest" else max(abs(rgba[base + c] - sums[c] / cnt) for c in range(3))
            if dist > threshold:
                halo += 1
    return {"edge_pixels": edge, "semi_transparent_edge_pixels": semi, "halo_pixels": halo,
            "halo_percent": round(100.0 * halo / edge, 4) if edge else 0.0, "threshold": threshold, "mode": mode}


def region_checks(norm: bytes, w: int, h: int, ins: Insets, tol: int) -> Dict[str, Any]:
    xl, xr, yt, yb = ins.left, w - ins.right, ins.top, h - ins.bottom
    spec = {"top_edge": (xl, 0, xr, yt, ("x",)), "bottom_edge": (xl, yb, xr, h, ("x",)),
            "left_edge": (0, yt, xl, yb, ("y",)), "right_edge": (xr, yt, w, yb, ("y",)),
            "centre": (xl, yt, xr, yb, ("x", "y"))}
    result: Dict[str, Any] = {}
    for name, (x0, y0, x1, y1, axes) in spec.items():
        if x1 <= x0 or y1 <= y0:
            result[name] = {"present": False, "max_step": 0, "ok": True}
            continue
        step = max(slice_ui.region_max_step(norm, w, x0, y0, x1, y1, ax) for ax in axes)
        result[name] = {"present": True, "axes": list(axes), "max_step": step, "ok": step <= tol}
    return result


def corner_check(stretched: bytes, ow: int, oh: int, native: bytes, w: int, h: int, ins: Insets) -> Dict[str, Any]:
    pairs = [((0, 0), (0, 0), ins.left, ins.top), ((ow - ins.right, 0), (w - ins.right, 0), ins.right, ins.top),
             ((0, oh - ins.bottom), (0, h - ins.bottom), ins.left, ins.bottom),
             ((ow - ins.right, oh - ins.bottom), (w - ins.right, h - ins.bottom), ins.right, ins.bottom)]
    worst = 0
    for (ox, oy), (sx, sy), cw, ch in pairs:
        if cw > 0 and ch > 0:
            worst = max(worst, slice_ui.maxdiff(slice_ui.crop(stretched, ow, ox, oy, cw, ch),
                                                slice_ui.crop(native, w, sx, sy, cw, ch)))
    return {"max_abs_diff": worst, "ok": worst == 0}


# ---------------------------------------------------------------------------------------------- run

def parse_pair(text: str, as_float: bool) -> Tuple[float, float]:
    m = re.fullmatch(r"(\d+(?:\.\d+)?)x(\d+(?:\.\d+)?)" if as_float else r"(\d+)x(\d+)", text.strip().lower())
    if not m:
        raise UsageError(f"bad size '{text}': expected {'FxF like 2x1.5' if as_float else 'WxH like 300x100'}")
    a, b = float(m.group(1)), float(m.group(2))
    if a <= 0 or b <= 0:
        raise UsageError(f"bad size '{text}': values must be above 0")
    return a, b


def build_parser() -> argparse.ArgumentParser:
    p = slice_ui._Parser(prog="compare.py", description=__doc__.split("\n\n")[0],
                         epilog=__doc__.split("\n\n", 1)[1], formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("slice_values", help="slice_values.json from slice_ui.py, or the folder that holds it")
    p.add_argument("--out", default="compare_out", help="output folder (default ./compare_out)")
    p.add_argument("--scales", nargs="+", metavar="FXxFY", help="size factors, default: 2x1 1x2 3x3")
    p.add_argument("--sizes", nargs="+", metavar="WxH", help="extra absolute sizes in pixels")
    p.add_argument("--reference", help="optional reference mockup PNG, resized to every test size")
    p.add_argument("--resample", choices=("nearest", "bilinear"), default="nearest",
                   help="how the reference is resized (default nearest)")
    p.add_argument("--pixel-threshold", type=int, default=8, help="channel diff above this marks a pixel as differing")
    p.add_argument("--max-mean-diff", type=float, default=2.0, help="reference check: max mean abs diff (default 2.0)")
    p.add_argument("--max-diff-percent", type=float, default=1.0,
                   help="reference check: max percent of differing pixels (default 1.0)")
    p.add_argument("--uniform-tolerance", type=int, default=6, help="max neighbour step in stretched zones (default 6)")
    p.add_argument("--native-tolerance", type=int, default=0, help="max abs diff of the native rebuild (default 0)")
    p.add_argument("--halo-threshold", type=int, default=96, help="colour distance that counts as a halo (default 96)")
    p.add_argument("--halo-mode", choices=("mean", "nearest"), default="mean",
                   help="halo colour distance to the mean of the opaque neighbours (default) or to the nearest "
                        "half-opaque pixel within 2 px")
    p.add_argument("--max-halo-percent", type=float, default=10.0,
                   help="max percent of edge pixels flagged as halo (default 10)")
    p.add_argument("--force", action="store_true", help="overwrite existing output files (old ones are backed up)")
    p.add_argument("--strict", action="store_true", help="exit 2 when any threshold fails")
    return p


def run(args: argparse.Namespace) -> int:
    for name in ("pixel_threshold", "uniform_tolerance", "native_tolerance", "halo_threshold"):
        if not 0 <= getattr(args, name) <= 255:
            raise UsageError(f"--{name.replace('_', '-')} must be between 0 and 255")
    if args.max_mean_diff < 0 or not 0 <= args.max_diff_percent <= 100 or not 0 <= args.max_halo_percent <= 100:
        raise UsageError("--max-mean-diff must be >= 0 and the percent limits must be within 0..100")
    base, data = load_slice_values(args.slice_values)
    source, native, ins = rebuild_native(base, data)
    w, h = source.width, source.height
    sizes: List[Tuple[int, int]] = []
    factors = args.scales if args.scales else ([] if args.sizes else ["2x1", "1x2", "3x3"])
    for text in factors:
        fx, fy = parse_pair(text, True)
        sizes.append((max(1, round(w * fx)), max(1, round(h * fy))))
    for text in args.sizes or []:
        a, b = parse_pair(text, False)
        sizes.append((int(a), int(b)))
    sizes = list(dict.fromkeys(sizes))
    reference = _read(args.reference) if args.reference else None
    failures: List[str] = []

    native_stats = diff_stats(native, source.rgba, 0)
    native_ok = native_stats["max_abs_diff"] <= args.native_tolerance
    if not native_ok:
        failures.append(f"native rebuild differs from the source (max abs diff {native_stats['max_abs_diff']})")
    outputs: Dict[str, bytes] = {}
    if native_stats["max_abs_diff"] > 0:
        outputs["diff_native.png"] = png_io.encode_png(w, h, make_diff_image(source.rgba, native, 0))

    size_reports = []
    for ow, oh in sizes:
        if ow < ins.left + ins.right or oh < ins.top + ins.bottom:
            raise UsageError(f"size {ow}x{oh} is smaller than the fixed borders ({ins.left + ins.right}x"
                             f"{ins.top + ins.bottom})")
        stretched = slice_ui.stretch_nine_slice(native, w, h, ins, ow, oh)
        tag = f"{ow}x{oh}"
        outputs[f"stretch_{tag}.png"] = png_io.encode_png(ow, oh, stretched)
        norm = slice_ui.normalize_transparent(stretched)
        regions = region_checks(norm, ow, oh, ins, args.uniform_tolerance)
        corners = corner_check(stretched, ow, oh, native, w, h, ins)
        halo = halo_stats(stretched, ow, oh, args.halo_threshold, args.halo_mode)
        local: List[str] = []
        if not corners["ok"]:
            local.append("corners changed")
        for name, info in regions.items():
            if not info["ok"]:
                local.append(f"{name} not uniform (step {info['max_step']} > {args.uniform_tolerance})")
        if halo["halo_pixels"] and halo["halo_percent"] > args.max_halo_percent:
            local.append(f"alpha halo on {halo['halo_percent']}% of edge pixels (limit {args.max_halo_percent}%)")
        ref_report: Optional[Dict[str, Any]] = None
        if reference is not None:
            resize = resize_nearest if args.resample == "nearest" else resize_bilinear
            ref_px = reference.rgba if (reference.width, reference.height) == (ow, oh) else \
                resize(reference.rgba, reference.width, reference.height, ow, oh)
            stats = diff_stats(slice_ui.normalize_transparent(stretched), slice_ui.normalize_transparent(ref_px),
                               args.pixel_threshold)
            outputs[f"diff_{tag}.png"] = png_io.encode_png(ow, oh, make_diff_image(stretched, ref_px,
                                                                                   args.pixel_threshold))
            ref_report = {"mean_abs_diff": round(stats["mean_abs_diff"], 4), "max_abs_diff": stats["max_abs_diff"],
                          "differing_pixels": stats["differing_pixels"],
                          "percent_diff_pixels": round(stats["percent_diff_pixels"], 4),
                          "diff_file": f"diff_{tag}.png", "resample": args.resample}
            if stats["mean_abs_diff"] > args.max_mean_diff:
                local.append(f"reference mean abs diff {stats['mean_abs_diff']:.3f} > {args.max_mean_diff}")
            if stats["percent_diff_pixels"] > args.max_diff_percent:
                local.append(f"reference differing pixels {stats['percent_diff_pixels']:.3f}% > "
                             f"{args.max_diff_percent}%")
        size_reports.append({"size": {"width": ow, "height": oh}, "stretched_file": f"stretch_{tag}.png",
                             "corners": corners, "regions": regions, "alpha_halo": halo, "reference": ref_report,
                             "failures": local, "ok": not local})
        failures += [f"{tag}: {m}" for m in local]

    report = {"schema_version": SCHEMA_VERSION, "tool_version": TOOL_VERSION,
              "input": os.path.basename(find_slice_values(args.slice_values)),
              "source": {"file": data["source"]["file"], "width": w, "height": h},
              "insets": data["insets"],
              "native_rebuild": {"max_abs_diff": native_stats["max_abs_diff"],
                                 "mean_abs_diff": round(native_stats["mean_abs_diff"], 4),
                                 "differing_pixels": native_stats["differing_pixels"], "ok": native_ok},
              "sizes": size_reports,
              "thresholds": {"pixel_threshold": args.pixel_threshold, "max_mean_diff": args.max_mean_diff,
                             "max_diff_percent": args.max_diff_percent, "uniform_tolerance": args.uniform_tolerance,
                             "native_tolerance": args.native_tolerance, "halo_threshold": args.halo_threshold,
                             "max_halo_percent": args.max_halo_percent, "halo_mode": args.halo_mode},
              "reference": os.path.basename(args.reference) if args.reference else None,
              "not_checked": ["how Roblox actually renders the slices (filtering may differ)",
                              "SliceScale rendering", "visual quality of gradients when stretched"],
              "failures": failures, "ok": not failures}
    outputs["compare.json"] = slice_ui.dumps_json(report).encode("utf-8")

    out = args.out
    backup = slice_ui.guard_outputs(out, sorted(outputs), args.force, "compare")
    os.makedirs(out, exist_ok=True)
    for name in sorted(outputs):
        with open(os.path.join(out, name), "wb") as handle:
            handle.write(outputs[name])

    print(f"native rebuild: max abs diff {native_stats['max_abs_diff']} ({'ok' if native_ok else 'MISMATCH'})")
    for r in size_reports:
        s = r["size"]
        line = f"{s['width']}x{s['height']}: {'ok' if r['ok'] else 'FAIL'}"
        if r["reference"]:
            line += (f", reference mean diff {r['reference']['mean_abs_diff']}, "
                     f"differing {r['reference']['percent_diff_pixels']}%")
        print(line)
    print(f"wrote {len(outputs)} files to {out}" + (f" (old files backed up to {backup})" if backup else ""))
    for message in failures:
        print(f"threshold failed: {message}", file=sys.stderr)
    return 2 if (failures and args.strict) else 0


def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    parser = build_parser()
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return exc.code if isinstance(exc.code, int) else 1
    try:
        return run(args)
    except (UsageError, PngError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
