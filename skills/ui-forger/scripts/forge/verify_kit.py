#!/usr/bin/env python3
"""verify_kit - slice and stretch-test every asset of a forge_ui kit with slice_ui.py and compare.py (stdlib only).

Usage:
    python verify_kit.py kit_dir [--sizes 2x1 1x2 3x3] [--keep work_dir] [--report report.json] [--strict]

For each asset in kit_dir/kit_manifest.json it
  1. runs slice_ui.py on the PNG with the manifest insets (--name/--state/--pixel-ratio as in slice_command),
  2. runs compare.py on the result: the native rebuild from the nine pieces must be identical to the PNG
     (max abs diff 0), then the 9-slice is stretched to every test size (default 2x1, 1x2, 3x3 times the image)
     and the corner, edge/centre uniformity and alpha-halo checks must pass with compare.py's default thresholds,
  3. checks that slice_ui.py raised no warning (a warning means a stretch zone is not uniform); the "centre is
     1 px" notes are expected on axes a component never stretches and are ignored there.
Glyph icons (manifest kind "icon") are fixed-size pieces and are never sliced: they get a sanity check instead (the
PNG has the manifest size and is square, has real transparency, is not empty and not a solid block: glyph coverage
between 3 % and 60 % of the pixels (alpha >= 128), with at least one nearly opaque pixel).
Halo check: compare.py --halo-mode nearest by default (see --halo-mode): the "mean" mode flags the anti-aliased
corner pixels of a thin bright border around a dark fill, although their colour is exactly the border colour.
It prints one line per asset and a summary, plus the PNG size totals (store_sizes.py logic) for the whole kit.
Work files go to a temporary folder (deleted afterwards) unless --keep is given.
Exit codes: 0 ok (or failures without --strict), 1 usage or input error, 2 a check failed and --strict was given.
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
import os
import shutil
import sys
import tempfile
from typing import Any, Dict, List, Optional, Sequence

import compare
import png_io
import slice_ui
import store_sizes
from slice_ui import UsageError

DEFAULT_SCALES = ["2x1", "1x2", "3x3"]


def _quiet(main, argv: List[str]) -> Dict[str, Any]:
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = main(argv)
    return {"code": code, "stdout": out.getvalue(), "stderr": err.getvalue()}


def _expected(line: str, entry: Dict[str, Any]) -> bool:
    """slice_ui warns about a 1 px centre; that is by design on the axes a component never stretches."""
    stretch = entry.get("stretch")
    if "is more than half of the image size" in line:
        return stretch == "none"                   # a fixed-size piece such as the knob is never sliced for real
    if "not multiples of pixel-ratio" in line:
        return stretch in ("horizontal", "none")   # 1 px centre on a never-stretched axis: odd pixel insets
    if "centre is 1 px tall" in line:
        return stretch in ("horizontal", "none")
    if "centre is 1 px wide" in line:
        return stretch == "none"
    return False


ICON_COVERAGE_RANGE = (3.0, 60.0)   # percent of pixels with alpha >= 128


def verify_icon(kit_dir: str, entry: Dict[str, Any]) -> Dict[str, Any]:
    """Sanity check of a fixed-size glyph icon (not 9-sliced): size, square, alpha present, not blank, not a block."""
    result: Dict[str, Any] = {"name": entry["name"], "ok": False, "failures": []}
    try:
        img = png_io.read_png(os.path.join(kit_dir, entry["file"]))
    except (OSError, png_io.PngError) as exc:
        result["failures"].append(f"cannot read {entry['file']}: {exc}")
        return result
    if (img.width, img.height) != (int(entry["width"]), int(entry["height"])):
        result["failures"].append(f"icon is {img.width}x{img.height}, the manifest says {entry['width']}x{entry['height']}")
    if img.width != img.height:
        result["failures"].append(f"icon is not square ({img.width}x{img.height})")
    alpha = img.rgba[3::4]
    total = max(1, len(alpha))
    visible = total - alpha.count(0)
    solid = sum(1 for a in alpha if a >= 128)      # the glyph itself; a soft glow or shadow around it is not counted
    percent = round(100.0 * solid / total, 2)
    result["icon_coverage_percent"] = percent
    if visible == 0:
        result["failures"].append("icon is empty (fully transparent)")
    else:
        if alpha.count(0) == 0:
            result["failures"].append("icon has no transparent pixel (alpha channel missing or a solid block)")
        if max(alpha) < 200:
            result["failures"].append("icon has no nearly opaque pixel")
        lo, hi = ICON_COVERAGE_RANGE
        if not lo <= percent <= hi:
            result["failures"].append(f"icon coverage {percent} % is outside {lo:g}-{hi:g} %")
    result["ok"] = not result["failures"]
    return result


def verify_asset(kit_dir: str, entry: Dict[str, Any], work: str, scales: Sequence[str],
                 halo_mode: str = "nearest") -> Dict[str, Any]:
    """Slice and compare one manifest entry. Returns a result dict with ok/failures."""
    if entry.get("kind") == "icon":
        return verify_icon(kit_dir, entry)
    ins = entry["insets"]
    stem_base = entry["name"].split("--")[0]
    out = os.path.join(work, stem_base)
    argv = [os.path.join(kit_dir, entry["file"]), "--out", out, "--name", stem_base,
            "--left", str(ins["left"]), "--right", str(ins["right"]), "--top", str(ins["top"]),
            "--bottom", str(ins["bottom"])]
    if entry["state"] != "normal":
        argv += ["--state", entry["state"]]
    if entry["pixel_ratio"] != 1:
        argv += ["--pixel-ratio", str(entry["pixel_ratio"])]
    result: Dict[str, Any] = {"name": entry["name"], "ok": False, "failures": []}
    s = _quiet(slice_ui.main, argv)
    if s["code"] != 0:
        result["failures"].append(f"slice_ui exit {s['code']}: {s['stderr'].strip()}")
        return result
    warns = [ln for ln in s["stderr"].splitlines() if ln.startswith("warning:") and not _expected(ln, entry)]
    result["failures"] += [f"slice_ui {w}" for w in warns]
    values = os.path.join(out, "slice_values.json" if entry["state"] == "normal"
                          else f"slice_values--{entry['state']}.json")
    cmp_out = os.path.join(work, "compare_" + entry["name"])
    c = _quiet(compare.main, [values, "--out", cmp_out, "--scales", *scales, "--halo-mode", halo_mode, "--strict"])
    try:
        with open(os.path.join(cmp_out, "compare.json"), "rb") as handle:
            report = json.loads(handle.read().decode("utf-8"))
    except OSError:
        result["failures"].append(f"compare exit {c['code']}: {c['stderr'].strip()}")
        return result
    result["native_max_diff"] = report["native_rebuild"]["max_abs_diff"]
    result["halo_percent_max"] = max((r["alpha_halo"]["halo_percent"] for r in report["sizes"]), default=0.0)
    result["step_max"] = max((info["max_step"] for r in report["sizes"] for info in r["regions"].values()), default=0)
    result["failures"] += report["failures"]
    result["ok"] = not result["failures"]
    return result


def verify_kit(kit_dir: str, scales: Sequence[str] = tuple(DEFAULT_SCALES), keep: Optional[str] = None,
               halo_mode: str = "nearest") -> Dict[str, Any]:
    path = os.path.join(kit_dir, "kit_manifest.json")
    try:
        with open(path, "rb") as handle:
            manifest = json.loads(handle.read().decode("utf-8"))
    except (OSError, ValueError) as exc:
        raise UsageError(f"cannot read {path}: {exc}") from exc
    if "assets" not in manifest:
        raise UsageError(f"{path}: no 'assets' list (not a forge_ui kit_manifest.json?)")
    work = keep or tempfile.mkdtemp(prefix="verify_kit_")
    os.makedirs(work, exist_ok=True)
    try:
        results = [verify_asset(kit_dir, e, work, scales, halo_mode) for e in manifest["assets"]]
    finally:
        if not keep:
            shutil.rmtree(work, ignore_errors=True)
    pngs = sorted(os.path.join(kit_dir, e["file"]) for e in manifest["assets"])
    s = _quiet(store_sizes.main, [*pngs, "--json"])
    totals: Dict[str, Any] = {}
    try:
        totals = json.loads(s["stdout"]).get("totals", {})
    except ValueError:
        pass
    return {"kit": os.path.abspath(kit_dir), "theme": manifest.get("theme", {}).get("name"),
            "assets": results, "checked": len(results), "failed": sum(1 for r in results if not r["ok"]),
            "scales": list(scales), "halo_mode": halo_mode, "store_sizes_totals": totals}


def build_parser() -> argparse.ArgumentParser:
    p = slice_ui._Parser(prog="verify_kit.py", description=(__doc__ or "").split("\n\n")[0],
                         epilog="\n\n".join((__doc__ or "").split("\n\n")[1:]),
                         formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("kit_dir", help="folder with kit_manifest.json and the PNGs")
    p.add_argument("--sizes", nargs="+", metavar="FXxFY", default=DEFAULT_SCALES,
                   help="stretch factors passed to compare.py --scales (default 2x1 1x2 3x3)")
    p.add_argument("--halo-mode", choices=("nearest", "mean"), default="nearest",
                   help="compare.py halo distance: nearest opaque neighbour (default here) or mean of neighbours "
                        "(compare.py's own default; it flags thin high-contrast borders as halos)")
    p.add_argument("--keep", metavar="DIR", help="keep the slice/compare work files in DIR")
    p.add_argument("--report", metavar="FILE", help="also write the result as JSON to FILE")
    p.add_argument("--strict", action="store_true", help="exit 2 when any asset failed")
    return p


def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    parser = build_parser()
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return exc.code if isinstance(exc.code, int) else 1
    try:
        result = verify_kit(args.kit_dir, args.sizes, args.keep, args.halo_mode)
    except (UsageError, png_io.PngError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    for r in result["assets"]:
        detail = "" if r["ok"] else "  " + "; ".join(r["failures"])
        extra = "" if "native_max_diff" not in r else \
            f" native diff {r['native_max_diff']}, max step {r['step_max']}, halo {r['halo_percent_max']}%"
        if "icon_coverage_percent" in r:
            extra = f" icon coverage {r['icon_coverage_percent']}%"
        print(f"{'ok  ' if r['ok'] else 'FAIL'} {r['name']}{extra}{detail}")
    t = result["store_sizes_totals"]
    print(f"{result['checked'] - result['failed']}/{result['checked']} assets passed"
          + (f"; kit totals: {t}" if t else ""))
    if args.report:
        with open(args.report, "wb") as handle:
            handle.write(slice_ui.dumps_json(result).encode("utf-8"))
    return 2 if (result["failed"] and args.strict) else 0


if __name__ == "__main__":
    sys.exit(main())
