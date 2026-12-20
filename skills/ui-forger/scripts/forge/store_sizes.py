#!/usr/bin/env python3
"""store_sizes - report PNG sizes and texture-budget warnings for Roblox UI assets (stdlib only).

Usage:
    python store_sizes.py button.png panel.png
    python store_sizes.py out_dir --recursive --max-dim 512 --json

For every PNG: width, height, power-of-two flag, file bytes, decoded RGBA memory (width*height*4, no mipmaps)
and an estimate with mipmaps (x4/3, an estimate only). Folders are searched for *.png (add --recursive to
descend). Only the PNG header is read, so pixel data is NOT validated here.

Budgets and where the numbers come from (see references/ROBLOX_FACTS.md):
  VERIFIED hard limits, reported as errors: image assets uploaded through Open Cloud must be "smaller than
    8000x8000 pixels" and "up to 20 MB" (https://create.roblox.com/docs/cloud/guides/usage-assets). The units
    (per side? MB or MiB?) are not spelled out, so 8000 px per side and 20,000,000 bytes are used.
  UNVERIFIED defaults, reported as warnings (project conventions, NOT Roblox rules; change them freely):
    --max-dim 1024 px on a side, --max-bytes 8388608 (8 MiB), --multiple-of 4. Roblox does not document a
    power-of-two requirement for UI images, so power-of-two is only a flag unless you pass --warn-npot.
  Roblox's texture page lists 4096x4096 as the maximum for textures; whether that applies to UI images is not
  documented, so it is not enforced.

Exit codes: 0 ok, 1 usage/input error (unreadable or non-PNG file, no files found; the other files are still
reported), 2 warnings or errors-level findings exist and --strict was given.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from typing import Any, Dict, List, Optional, Sequence

import png_io
from png_io import PngError

TOOL_VERSION = "0.1.0"
SCHEMA_VERSION = 1
DEFAULT_MAX_DIM = 1024          # unverified default
DEFAULT_MAX_BYTES = 8 * 1024 * 1024   # unverified default
DEFAULT_MULTIPLE_OF = 4         # unverified default
HARD_MAX_SIDE_EXCLUSIVE = 8000  # verified (Open Cloud image assets: "smaller than 8000x8000 pixels")
HARD_MAX_BYTES = 20_000_000     # verified wording "up to 20 MB"; MB vs MiB unspecified, the smaller is used
DOC_URL = "https://create.roblox.com/docs/cloud/guides/usage-assets"


def is_power_of_two(n: int) -> bool:
    return n > 0 and (n & (n - 1)) == 0


def collect(paths: Sequence[str], recursive: bool) -> tuple[List[str], List[Dict[str, str]]]:
    files: List[str] = []
    errors: List[Dict[str, str]] = []
    seen = set()

    def add(p: str) -> None:
        key = os.path.abspath(p)
        if key not in seen:
            seen.add(key)
            files.append(p)

    for path in paths:
        if os.path.isdir(path):
            if recursive:
                for root, dirs, names in os.walk(path):
                    dirs.sort()
                    for name in sorted(names):
                        if name.lower().endswith(".png"):
                            add(os.path.join(root, name))
            else:
                for name in sorted(os.listdir(path)):
                    full = os.path.join(path, name)
                    if name.lower().endswith(".png") and os.path.isfile(full):
                        add(full)
        elif os.path.isfile(path):
            add(path)
        else:
            errors.append({"path": _p(path), "message": "not found"})
    return files, errors


def _p(path: str) -> str:
    return path.replace("\\", "/")


def inspect_file(path: str, args: argparse.Namespace) -> Dict[str, Any]:
    info = png_io.read_png_info(path)
    size = os.path.getsize(path)
    w, h = info.width, info.height
    rgba = w * h * 4
    warnings: List[Dict[str, str]] = []

    def warn(level: str, code: str, message: str) -> None:
        warnings.append({"level": level, "code": code, "message": message})

    if w >= HARD_MAX_SIDE_EXCLUSIVE or h >= HARD_MAX_SIDE_EXCLUSIVE:
        warn("error", "over_open_cloud_dimension_limit",
             f"{w}x{h} is not smaller than {HARD_MAX_SIDE_EXCLUSIVE}x{HARD_MAX_SIDE_EXCLUSIVE} ({DOC_URL})")
    if size > HARD_MAX_BYTES:
        warn("error", "over_open_cloud_file_limit", f"{size} bytes is over 20 MB ({DOC_URL})")
    if args.max_dim and max(w, h) > args.max_dim:
        warn("warning", "over_max_dim", f"{max(w, h)} px side is over the budget of {args.max_dim} px")
    if args.max_bytes and size > args.max_bytes:
        warn("warning", "over_max_bytes", f"{size} bytes is over the budget of {args.max_bytes} bytes")
    if args.multiple_of and (w % args.multiple_of or h % args.multiple_of):
        warn("warning", "not_multiple", f"{w}x{h} is not a multiple of {args.multiple_of}")
    if args.max_mem_mib and rgba > args.max_mem_mib * 1024 * 1024:
        warn("warning", "over_max_memory", f"decoded RGBA {rgba / 1048576:.2f} MiB is over {args.max_mem_mib} MiB")
    if args.warn_npot and not (is_power_of_two(w) and is_power_of_two(h)):
        warn("warning", "not_power_of_two", f"{w}x{h} is not a power of two")
    if not info.decodable:
        warn("note", "not_decodable_by_ui_forger",
             f"header read only: bit depth {info.bit_depth}, interlace {info.interlace}; the other ui-forger "
             f"scripts cannot decode this file")
    return {"path": _p(path), "width": w, "height": h, "power_of_two": is_power_of_two(w) and is_power_of_two(h),
            "file_bytes": size, "rgba_bytes": rgba, "mip_estimate_bytes": rgba * 4 // 3,
            "color_type": info.color_type, "bit_depth": info.bit_depth, "interlaced": bool(info.interlace),
            "warnings": warnings}


def build_parser() -> argparse.ArgumentParser:
    from slice_ui import _Parser
    p = _Parser(prog="store_sizes.py", description=__doc__.split("\n\n")[0], epilog=__doc__.split("\n\n", 1)[1],
                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("paths", nargs="+", help="PNG files or folders")
    p.add_argument("--recursive", action="store_true", help="descend into sub-folders")
    p.add_argument("--max-dim", type=int, default=DEFAULT_MAX_DIM,
                   help="warn when a side is longer than this (default 1024, unverified default; 0 disables)")
    p.add_argument("--max-bytes", type=int, default=DEFAULT_MAX_BYTES,
                   help="warn when the file is larger (default 8388608 = 8 MiB, unverified default; 0 disables)")
    p.add_argument("--max-mem-mib", type=float, default=0,
                   help="warn when decoded RGBA memory is larger, in MiB (default off)")
    p.add_argument("--multiple-of", type=int, default=DEFAULT_MULTIPLE_OF,
                   help="warn when a side is not a multiple of this (default 4, unverified default; 0 disables)")
    p.add_argument("--warn-npot", action="store_true", help="also warn about non power-of-two sizes")
    p.add_argument("--json", action="store_true", help="print JSON instead of the table")
    p.add_argument("--strict", action="store_true", help="exit 2 when any warning or error-level finding exists")
    return p


def render_table(rows: List[Dict[str, Any]], totals: Dict[str, int]) -> str:
    header = ["file", "size", "pow2", "file KiB", "RGBA MiB", "findings"]
    body = []
    for r in rows:
        codes = ",".join(w["code"] for w in r["warnings"] if w["level"] != "note") or "-"
        body.append([r["path"], f"{r['width']}x{r['height']}", "yes" if r["power_of_two"] else "no",
                     f"{r['file_bytes'] / 1024:.1f}", f"{r['rgba_bytes'] / 1048576:.3f}", codes])
    widths = [max(len(header[i]), *(len(row[i]) for row in body)) if body else len(header[i]) for i in range(6)]
    lines = ["  ".join(header[i].ljust(widths[i]) for i in range(6)).rstrip()]
    for row in body:
        lines.append("  ".join(row[i].ljust(widths[i]) for i in range(6)).rstrip())
    lines.append(f"total: {totals['files']} file(s), {totals['file_bytes'] / 1024:.1f} KiB on disk, "
                 f"{totals['rgba_bytes'] / 1048576:.3f} MiB decoded RGBA")
    return "\n".join(lines)


def main(argv: Optional[Sequence[str]] = None) -> int:
    png_io.configure_utf8_streams()
    parser = build_parser()
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return exc.code if isinstance(exc.code, int) else 1
    if min(args.max_dim, args.max_bytes, args.multiple_of) < 0 or args.max_mem_mib < 0:
        print("error: budgets must be 0 (off) or larger", file=sys.stderr)
        return 1
    files, errors = collect(args.paths, args.recursive)
    rows: List[Dict[str, Any]] = []
    for path in files:
        try:
            rows.append(inspect_file(path, args))
        except (PngError, OSError) as exc:
            errors.append({"path": _p(path), "message": str(exc)})
    if not files and not errors:
        errors.append({"path": ",".join(_p(p) for p in args.paths), "message": "no PNG files found"})
    totals = {"files": len(rows), "file_bytes": sum(r["file_bytes"] for r in rows),
              "rgba_bytes": sum(r["rgba_bytes"] for r in rows)}
    all_warnings = [w for r in rows for w in r["warnings"] if w["level"] in ("warning", "error")]
    report = {"schema_version": SCHEMA_VERSION, "tool_version": TOOL_VERSION,
              "limits": {"max_dim": args.max_dim, "max_bytes": args.max_bytes, "max_mem_mib": args.max_mem_mib,
                         "multiple_of": args.multiple_of, "warn_npot": args.warn_npot,
                         "hard_max_side_exclusive": HARD_MAX_SIDE_EXCLUSIVE, "hard_max_bytes": HARD_MAX_BYTES,
                         "unverified_defaults": ["max_dim", "max_bytes", "multiple_of"],
                         "verified_from": DOC_URL},
              "files": rows, "errors": errors, "totals": totals}
    if args.json:
        sys.stdout.write(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    else:
        print(render_table(rows, totals))
        for r in rows:
            for w in r["warnings"]:
                print(f"{w['level']}: {r['path']}: {w['message']}")
        print(f"limits used: max-dim {args.max_dim} px, max-bytes {args.max_bytes}, multiple-of {args.multiple_of} "
              f"(unverified defaults); hard limits 8000 px / 20,000,000 bytes (verified, see references/ROBLOX_FACTS.md)")
    for e in errors:
        print(f"error: {e['path']}: {e['message']}", file=sys.stderr)
    if errors:
        return 1
    return 2 if (all_warnings and args.strict) else 0


if __name__ == "__main__":
    sys.exit(main())
