#!/usr/bin/env python3
"""Turn a forged kit (kit_manifest.json + PNGs) into ui_kit.json, the file the image route (slice_ui.py export) writes.

    python forge_to_ui_kit.py KIT_DIR                 # writes KIT_DIR/ui_kit.json
    python forge_to_ui_kit.py KIT_DIR --out FILE.json
    python forge_to_ui_kit.py KIT_DIR --dry-run       # print the JSON, write nothing

Both routes then share one wiring step (references/engines.md reads ui_kit.json).

What is filled in, and from where (nothing is invented):
  name, file                      from kit_manifest.json
  size [w, h]                     from kit_manifest.json, checked against the PNG header of every file
  nine_slice_LTRB                 the manifest insets of pieces that stretch (stretch = both or horizontal). Pieces with
                                  stretch = none (the toggle knob, the badge socket and the glyph icons) get no
                                  nine_slice and no engines block, like an icon in the image route.
                                  A "horizontal" piece has a 1 px centre on the other axis: its margins are valid, but only
                                  the horizontal margins are meant to be stretched.
  engines.*                       the same six keys slice_ui.py export writes, computed from size + margins with the
                                  same formulas (Roblox Rect.new(l, t, w - r, h - b); Unity L,B,R,T; Godot and
                                  GameMaker L,T,R,B; Unreal fractions; CSS border-image with the literal word FILE).
  extra fields (not in the image route; consumers that ignore unknown keys are unaffected):
    component, state, stretch     from the manifest (state: normal, hover, pressed, disabled, on, selected)
    kind                          "icon" for the glyph icons (fixed size, put them on top of a slot or button)
    pixel_ratio                   1 for a 1x kit, 2 for --scale 2, and so on
    engines.roblox_SliceScale     only when pixel_ratio is not 1: 1 / pixel_ratio (derived, NOT verified in Studio)
Left out on purpose: bounding boxes and detection data (a forged kit has no source sheet), per-piece warnings and text
(a forged kit has none; its icons are simple geometric glyphs). The top-level "source" is the manifest file name and
"scale" is always 1.0 (no resizing is done here; the pixel ratio is a separate field).

Exit codes: 0 ok, 1 usage or input error (nothing written), 2 with --strict when the manifest carried warnings.
Only the Python standard library is used.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from typing import Any, Dict, List, Optional, Sequence

import png_io
import slice_ui
from slice_ui import UsageError

MANIFEST_NAME = "kit_manifest.json"
OUT_NAME = "ui_kit.json"
SUPPORTED_SCHEMA = 1
STRETCHABLE = ("both", "horizontal")


def load_manifest(kit_dir: str) -> Dict[str, Any]:
    path = os.path.join(kit_dir, MANIFEST_NAME)
    if not os.path.isfile(path):
        raise UsageError(f"{MANIFEST_NAME} not found in {kit_dir} (run forge_ui.py --kit --out {kit_dir} first)")
    try:
        with open(path, "rb") as handle:
            data = json.loads(handle.read().decode("utf-8"))
    except (ValueError, OSError) as exc:
        raise UsageError(f"cannot read {path}: {exc}") from exc
    if not isinstance(data, dict) or not isinstance(data.get("assets"), list):
        raise UsageError(f"{path} is not a forge manifest (no 'assets' list)")
    if data.get("schema_version") != SUPPORTED_SCHEMA:
        raise UsageError(f"{path}: schema_version {data.get('schema_version')!r} is not supported "
                         f"(this tool reads {SUPPORTED_SCHEMA})")
    return data


def _num(value: float) -> Any:
    return int(value) if float(value).is_integer() else round(float(value), 4)


def engine_values(w: int, h: int, l: int, t: int, r: int, b: int, pixel_ratio: float) -> Dict[str, Any]:
    """The same six keys and formulas as slice_ui.py export (engine_values), plus roblox_SliceScale for 2x+ kits."""
    out: Dict[str, Any] = {
        "roblox_SliceCenter": f"Rect.new({l}, {t}, {w - r}, {h - b})",
        "unity_border_LBRT": [l, b, r, t],
        "godot_patch_margin_LTRB": [l, t, r, b],
        "unreal_margin_LTRB": [round(l / w, 4), round(t / h, 4), round(r / w, 4), round(b / h, 4)],
        "css_border_image": f"border-image: url(FILE) {t} {r} {b} {l} fill / {t}px {r}px {b}px {l}px stretch;",
        "gamemaker_nine_slice_LTRB": [l, t, r, b],
    }
    if pixel_ratio != 1:
        out["roblox_SliceScale"] = _num(1.0 / pixel_ratio)
    return out


def convert_asset(kit_dir: str, asset: Dict[str, Any]) -> Dict[str, Any]:
    for key in ("name", "file", "width", "height", "stretch"):
        if key not in asset:
            raise UsageError(f"manifest asset {asset.get('name', '?')!r} has no '{key}'")
    name, file, w, h = asset["name"], asset["file"], int(asset["width"]), int(asset["height"])
    png = os.path.join(kit_dir, file)
    if not os.path.isfile(png):
        raise UsageError(f"{file} is listed in the manifest but missing in {kit_dir}")
    info = png_io.read_png_info(png)
    if (info.width, info.height) != (w, h):
        raise UsageError(f"{file} is {info.width}x{info.height} but the manifest says {w}x{h}")
    ratio = asset.get("pixel_ratio", 1)
    piece: Dict[str, Any] = {"name": name, "file": file, "size": [w, h]}
    stretch = asset["stretch"]
    if stretch in STRETCHABLE:
        ins = asset.get("insets") or {}
        try:
            l, t, r, b = (int(ins[k]) for k in ("left", "top", "right", "bottom"))
        except (KeyError, TypeError, ValueError) as exc:
            raise UsageError(f"{name}: stretchable asset without complete insets") from exc
        try:   # raises for impossible margins; its warnings (a 1 px centre on a never-stretched axis) are expected here
            slice_ui.validate_insets(w, h, slice_ui.Insets(left=l, right=r, top=t, bottom=b))
        except UsageError as exc:
            raise UsageError(f"{name}: insets do not fit the image: {exc}") from exc
        piece["nine_slice_LTRB"] = [l, t, r, b]
        piece["engines"] = engine_values(w, h, l, t, r, b, ratio)
    elif stretch != "none":
        raise UsageError(f"{name}: unknown stretch value {stretch!r}")
    for key in ("component", "state", "kind"):
        if key in asset:
            piece[key] = asset[key]
    piece["stretch"] = stretch
    piece["pixel_ratio"] = _num(ratio)
    return piece


def convert(kit_dir: str) -> Dict[str, Any]:
    manifest = load_manifest(kit_dir)
    pieces: List[Dict[str, Any]] = [convert_asset(kit_dir, a) for a in manifest["assets"]]
    names = [p["name"] for p in pieces]
    if len(set(names)) != len(names):
        raise UsageError("duplicate asset names in the manifest")
    ratios = sorted({p["pixel_ratio"] for p in pieces})
    kit: Dict[str, Any] = {
        "source": MANIFEST_NAME,
        "scale": 1.0,
        "generator": "forge_ui.py",
        "theme": manifest.get("theme", {}).get("name"),
        "pixel_ratio": ratios[0] if len(ratios) == 1 else ratios,
        "pieces": pieces,
    }
    return kit


def build_parser() -> argparse.ArgumentParser:
    p = slice_ui._Parser(prog="forge_to_ui_kit.py", description=(__doc__ or "").split("\n\n")[0],
                         epilog="\n\n".join((__doc__ or "").split("\n\n")[1:]),
                         formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("kit_dir", help="folder written by forge_ui.py (holds kit_manifest.json and the PNGs)")
    p.add_argument("--out", metavar="FILE", help=f"output file (default: <kit_dir>/{OUT_NAME})")
    p.add_argument("--force", action="store_true", help="overwrite an existing output file")
    p.add_argument("--dry-run", action="store_true", help="print the JSON and write nothing")
    p.add_argument("--strict", action="store_true", help="exit 2 when the manifest carried warnings")
    return p


def run(args: argparse.Namespace) -> int:
    kit = convert(args.kit_dir)
    manifest_warnings = load_manifest(args.kit_dir).get("warnings") or []
    text = slice_ui.dumps_json(kit)
    if args.dry_run:
        sys.stdout.write(text)
        return 0
    out = args.out or os.path.join(args.kit_dir, OUT_NAME)
    if os.path.exists(out) and not args.force:
        raise UsageError(f"{out} already exists (use --force to overwrite)")
    folder = os.path.dirname(os.path.abspath(out))
    if folder != os.path.abspath(args.kit_dir):
        print(f"note: {out} is not next to the PNGs; engines read the 'file' names relative to ui_kit.json, so keep them together")
    os.makedirs(folder, exist_ok=True)
    with open(out, "wb") as handle:
        handle.write(text.encode("utf-8"))
    stretchy = sum(1 for p in kit["pieces"] if "nine_slice_LTRB" in p)
    print(f"Wrote {len(kit['pieces'])} pieces ({stretchy} with 9-slice margins) to {out}")
    for w in manifest_warnings:
        print(f"warning (from the manifest): {w}")
    return 2 if (manifest_warnings and args.strict) else 0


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
    except (png_io.PngError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
