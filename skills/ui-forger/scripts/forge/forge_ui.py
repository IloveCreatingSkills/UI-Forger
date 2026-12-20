#!/usr/bin/env python3
"""forge_ui - generate 9-slice-safe Roblox UI components in code from a theme (stdlib only, no AI, no network).

Usage:
    python forge_ui.py --theme neon --component button --states normal,hover,pressed,disabled --out kit
    python forge_ui.py --theme themes/glass.json --kit --out kit --scale 2
    python forge_ui.py --theme cartoon-outline --kit --size button=120x48 --size panel=200x160 --out kit --dry-run

Theme -> generate -> slice -> verify: forge_ui writes PNGs plus kit_manifest.json; every manifest entry holds the
exact slice_ui.py command and the Roblox 9-slice values (ScaleType, SliceCenter, SliceScale, a Luau snippet).
scripts/verify_kit.py then slices and stretches every asset with slice_ui.py and compare.py.

Components (default logical size, states):
    button 96x40 (normal hover pressed disabled)   panel 128x128 (normal)   bar-track 128x24 (normal disabled)
    bar-fill 128x24 (normal disabled)   toggle-track 64x32 (normal hover pressed disabled on)
    toggle-knob 28x28 (normal disabled)   slot 64x64 (normal hover pressed disabled)
    input-field 160x40 (normal hover pressed disabled; "pressed" is the focused look)
State rules (derived from the theme, see THEMES.md): hover = lighter; pressed = darker, gradient flipped, soft drop
shadow reduced, inner shadow along the top edge (wells: accent border); disabled = desaturated, lower contrast,
no glow. "on" (toggle-track) = accent-filled track.

Every component is 9-slice-safe: shadow, rounded corners, glow and highlights end inside the border insets, the
centre is uniform along the stretch directions (vertical-only gradients). Bars and toggles are pill shaped, so
their vertical insets leave a 2 px centre: stretch them horizontally only.
Sizes are LOGICAL pixels; --scale N renders N times larger (pixel_ratio N is recorded, insets scale along).
Anti-aliasing is supersampling (--ss, default 4). The output is deterministic: same input, byte-identical files.

NOT in v0.1: no text and no icon rendering (add labels in Roblox with TextLabel and icons as separate images).
Exit codes: 0 ok, 1 usage or input error (bad theme, unknown component, refusing to overwrite), 2 warnings were
raised and --strict was given. Existing files are never overwritten silently: use --force (old files are copied
to a backup folder first). --dry-run prints the manifest and writes nothing.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys
import time
from dataclasses import dataclass, replace
from typing import Any, Dict, List, Optional, Sequence, Tuple

import forge_raster as fr
import forge_theme as ft
import png_io
import slice_ui
from forge_raster import Color
from forge_theme import Glow, Highlight, Outline, Shadow, Theme, ThemeError
from slice_ui import Insets, UsageError

TOOL_VERSION = "0.1.0"
MANIFEST_SCHEMA_VERSION = 1
MANIFEST_NAME = "kit_manifest.json"
STATE_ORDER = ("normal", "hover", "pressed", "disabled", "on")
MAX_STEM = 48

WHITE: Color = (255.0, 255.0, 255.0, 1.0)
BLACK: Color = (0.0, 0.0, 0.0, 1.0)

# Documented numeric rules (THEMES.md quotes these values).
HOVER_LIGHTEN = 0.10
PRESSED_DARKEN = 0.15
DISABLED_DESATURATE = 0.75
DISABLED_GREY_MIX = 0.25
RECESS = {"dy": 2.0, "blur": 3, "alpha": 0.40}
PRESSED_INSET = {"dy": 2.0, "blur": 3, "alpha": 0.35}


@dataclass(frozen=True)
class Component:
    """Static description of a component; the look comes from the theme."""
    name: str
    size: Tuple[int, int]
    states: Tuple[str, ...]
    stretch: str          # 'both', 'horizontal' or 'none'
    shape: str            # 'rect', 'panel', 'pill', 'circle'
    base: str             # 'surface', 'panel', 'well', 'accent', 'knob'
    shadow_scale: float
    glow_scale: float
    highlight_scale: float
    recess: bool
    note: str


COMPONENTS: Dict[str, Component] = {c.name: c for c in (
    Component("button", (96, 40), ("normal", "hover", "pressed", "disabled"), "both", "rect", "surface",
              1.0, 1.0, 1.0, False, "clickable button face"),
    Component("panel", (128, 128), ("normal",), "both", "panel", "panel", 1.0, 0.5, 0.5, False,
              "window / card background"),
    Component("bar-track", (128, 24), ("normal", "disabled"), "horizontal", "pill", "well", 0.0, 0.5, 0.0, True,
              "recessed track of a progress or health bar"),
    Component("bar-fill", (128, 24), ("normal", "disabled"), "horizontal", "pill", "accent", 0.0, 1.0, 1.0, False,
              "fill of a progress bar; place it inside the track with a padding of about the border width"),
    Component("toggle-track", (64, 32), ("normal", "hover", "pressed", "disabled", "on"), "horizontal", "pill",
              "well", 0.0, 0.5, 0.0, True, "switch track; state 'on' is the accent-filled version"),
    Component("toggle-knob", (28, 28), ("normal", "disabled"), "none", "circle", "knob", 0.6, 0.0, 1.0, False,
              "round switch knob (fixed size, not meant to be stretched)"),
    Component("slot", (64, 64), ("normal", "hover", "pressed", "disabled"), "both", "rect", "well", 0.0, 0.5, 0.0,
              True, "inventory slot frame (empty, put an icon on top)"),
    Component("input-field", (160, 40), ("normal", "hover", "pressed", "disabled"), "both", "rect", "well", 0.0,
              0.5, 0.0, True, "text box background; 'pressed' is the focused look"),
)}
COMPONENT_ORDER = tuple(COMPONENTS)


@dataclass(frozen=True)
class InnerShadow:
    dy: float
    blur: float
    alpha: float
    colour: Color


@dataclass(frozen=True)
class Style:
    """Everything the renderer needs for one component in one state (all lengths in logical pixels)."""
    top: Color
    bottom: Color
    border: Color
    border_width: float
    outline: Optional[Outline]
    shadow: Optional[Shadow]
    glow: Optional[Glow]
    highlight: Optional[Highlight]
    inner_shadow: Optional[InnerShadow]


@dataclass(frozen=True)
class Geometry:
    """State-independent layout of one component at one logical size (all in logical pixels)."""
    width: int
    height: int
    margins: Tuple[int, int, int, int]       # left, top, right, bottom: transparent space kept for the shadow
    radii: Tuple[float, float, float, float]
    insets: Insets                           # in IMAGE pixels (already multiplied by the scale)
    min_size: Tuple[int, int]                # logical px
    warnings: Tuple[str, ...]


@dataclass(frozen=True)
class ForgedAsset:
    component: str
    state: str
    width: int                    # pixels
    height: int
    pixel_ratio: int
    insets: Insets                # pixels
    rgba: bytes
    warnings: Tuple[str, ...]
    seconds: float


# ------------------------------------------------------------------------------------------- state rules

def _shift(c: Color, delta: Tuple[float, float, float, float]) -> Color:
    return fr.clamp_color(tuple(c[i] + delta[i] for i in range(4)))  # type: ignore[arg-type]


def _lighter(c: Color, theme: Theme, base: str) -> Color:
    if base == "surface" and theme.hover_delta is not None:
        return _shift(c, theme.hover_delta)
    return fr.lighten(c, HOVER_LIGHTEN if base == "surface" else 0.12)


def _darker(c: Color, theme: Theme, base: str) -> Color:
    if base == "surface" and theme.pressed_delta is not None:
        return _shift(c, theme.pressed_delta)
    return fr.darken(c, PRESSED_DARKEN if base == "surface" else 0.08)


def _disabled(c: Color) -> Color:
    return fr.mix(fr.desaturate(c, DISABLED_DESATURATE), (128.0, 128.0, 128.0, c[3]), DISABLED_GREY_MIX)


def _base_colours(theme: Theme, comp: Component, state: str) -> Tuple[Color, Color, Color]:
    """(top, bottom, border) of the normal look of the component's base."""
    base = "accent" if state == "on" else comp.base
    if base == "surface":
        top, bottom = theme.gradient if theme.gradient else (theme.surface, theme.surface)
        return top, bottom, theme.border
    if base == "panel":
        c = theme.panel
        if theme.gradient:
            return fr.lighten(c, 0.05), fr.darken(c, 0.05), theme.border
        return c, c, theme.border
    if base == "well":
        return theme.well, theme.well, theme.border
    if base == "accent":
        c = theme.accent
        border = fr.darken(c, 0.30)
        if theme.gradient:
            return fr.lighten(c, 0.15), fr.darken(c, 0.12), border
        return c, c, border
    c = theme.knob
    if theme.gradient:
        return c, fr.darken(c, 0.12), theme.border
    return c, c, theme.border


def make_style(theme: Theme, comp: Component, state: str) -> Style:
    """Resolve theme + component + state into a concrete Style (the documented state rules live here)."""
    if state not in comp.states:
        raise UsageError(f"component '{comp.name}' has no state '{state}' (valid: {', '.join(comp.states)})")
    base = "accent" if state == "on" else comp.base
    top, bottom, border = _base_colours(theme, comp, state)
    outline = theme.outline if theme.outline and theme.outline.width > 0 else None

    shadow: Optional[Shadow] = None
    if theme.shadow and comp.shadow_scale > 0 and theme.shadow.alpha > 0:
        s, k = theme.shadow, comp.shadow_scale
        shadow = Shadow(s.dx * k, s.dy * k, s.blur * k, s.colour, s.alpha)
    glow: Optional[Glow] = None
    if theme.glow and comp.glow_scale > 0 and theme.glow.alpha > 0 and theme.glow.blur > 0:
        g = theme.glow
        glow = Glow(g.blur, min(1.0, g.alpha * comp.glow_scale), g.colour or theme.accent)
    highlight: Optional[Highlight] = None
    if theme.highlight and comp.highlight_scale > 0 and theme.highlight.alpha > 0 and theme.highlight.height > 0:
        h = theme.highlight
        highlight = Highlight(h.alpha * comp.highlight_scale, h.height, h.colour)
    inner: Optional[InnerShadow] = None
    if comp.recess:
        inner = InnerShadow(RECESS["dy"], RECESS["blur"], RECESS["alpha"], BLACK)

    if state == "hover":
        top, bottom, border = (_lighter(c, theme, base) for c in (top, bottom, border))
        if glow:
            glow = replace(glow, alpha=min(1.0, glow.alpha * 1.3))
    elif state == "pressed":
        top, bottom, border = (_darker(c, theme, base) for c in (top, bottom, border))
        if base == "well":
            border = theme.accent        # focused / pressed well: accent border
        else:
            top, bottom = bottom, top    # flipped gradient: the face looks pushed in
        if shadow:
            shadow = replace(shadow, dy=shadow.dy * 0.25, alpha=shadow.alpha * 0.5)
        highlight = None
        if base != "well":
            inner = InnerShadow(PRESSED_INSET["dy"], PRESSED_INSET["blur"], PRESSED_INSET["alpha"], BLACK)
        if glow:
            glow = replace(glow, alpha=glow.alpha * 0.6)
    elif state == "disabled":
        top, bottom, border = (_disabled(c) for c in (top, bottom, border))
        if outline:
            outline = Outline(outline.width, _disabled(outline.colour))
        if shadow:
            shadow = replace(shadow, alpha=shadow.alpha * 0.5, colour=_disabled(shadow.colour))
        if highlight:
            highlight = replace(highlight, alpha=highlight.alpha * 0.5)
        glow = None
    return Style(top, bottom, border, theme.border_width, outline, shadow, glow, highlight, inner)


# ------------------------------------------------------------------------------------------------ geometry

def parse_size(text: str) -> Tuple[int, int]:
    m = re.fullmatch(r"\s*(\d+)\s*[xX]\s*(\d+)\s*", text)
    if not m:
        raise UsageError(f"bad size '{text}': expected WxH in whole pixels, like 120x48")
    w, h = int(m.group(1)), int(m.group(2))
    if not (1 <= w <= 2048 and 1 <= h <= 2048):
        raise UsageError(f"bad size '{text}': width and height must be between 1 and 2048 logical pixels")
    return w, h


def _margins(theme: Theme, comp: Component, scale: int) -> Tuple[int, int, int, int]:
    """Transparent border (logical px, left/top/right/bottom) that holds the whole blurred shadow."""
    s = theme.shadow
    if not s or comp.shadow_scale <= 0 or s.alpha <= 0:
        return (0, 0, 0, 0)
    k = comp.shadow_scale
    blur_px = int(round(s.blur * k * scale))
    dx, dy = s.dx * k * scale, s.dy * k * scale

    def reach(v: float) -> int:
        return max(0, int(math.ceil((blur_px + v) / scale - 1e-9)))
    return (reach(-dx), reach(-dy), reach(dx), reach(dy))


def feature_extent(theme: Theme, comp: Component) -> float:
    """Largest blur-like feature (shadow, glow, inner shadow) that makes the edge region non-uniform near corners."""
    blur = 0.0
    if theme.shadow and comp.shadow_scale > 0 and theme.shadow.alpha > 0:
        blur = max(blur, theme.shadow.blur * comp.shadow_scale)
    if theme.glow and comp.glow_scale > 0 and theme.glow.alpha > 0:
        blur = max(blur, theme.glow.blur)
    if comp.recess:
        blur = max(blur, float(RECESS["blur"]))
    elif comp.base == "surface":
        blur = max(blur, float(PRESSED_INSET["blur"]))   # the pressed state adds an inner shadow
    return blur


EXTENT_FACTOR = 0.5


def compute_geometry(theme: Theme, comp: Component, size: Optional[Tuple[int, int]] = None,
                     scale: int = 1) -> Geometry:
    """Margins, corner radii and recommended 9-slice insets (all logical pixels) for one component and size."""
    w, h = size if size else comp.size
    warnings: List[str] = []
    ml, mt, mr, mb = _margins(theme, comp, scale)
    sw, sh = w - ml - mr, h - mt - mb
    if sw < 1 or sh < 1:
        raise UsageError(f"{comp.name}: size {w}x{h} is too small for the theme's shadow margins "
                         f"({ml + mr}x{mt + mb} px); use a larger --size")
    if comp.shape == "pill":
        r = sh / 2.0 if theme.pill else theme.radius
    elif comp.shape == "circle":
        r = min(sw, sh) / 2.0
    elif comp.shape == "panel":
        r = theme.panel_radius if theme.panel_radius is not None else theme.radius * 1.5
    else:
        r = theme.radius
    radii, clamped = fr.clamp_radii(sw, sh, (r, r, r, r))
    if clamped and comp.shape in ("rect", "panel") and r > 0:
        warnings.append(f"{comp.name}: radius {r:g} is larger than half of the {sw}x{sh} shape; "
                        f"clamped to {radii[0]:g}")
    elif clamped and comp.shape == "pill":
        pass
    e = int(math.ceil(feature_extent(theme, comp) * EXTENT_FACTOR - 1e-9))
    left = ml + int(math.ceil(max(radii[0], radii[3]) - 1e-9)) + e
    right = mr + int(math.ceil(max(radii[1], radii[2]) - 1e-9)) + e
    top = mt + int(math.ceil(max(radii[0], radii[1]) - 1e-9)) + e
    bottom = mb + int(math.ceil(max(radii[2], radii[3]) - 1e-9)) + e
    min_w, min_h = left + right + 2, top + bottom + 2
    # Insets are returned in image pixels. The centre keeps at least 2 logical px where the component stretches and
    # exactly 1 px along axes it never stretches (a 1 px strip has no neighbour steps, so pill caps and circles stay
    # "uniform" by construction; on those axes the insets may be odd at --scale 2+).
    ideal = (left * scale, right * scale, top * scale, bottom * scale)
    centre_w = 1 if comp.stretch == "none" else 2 * scale
    centre_h = 1 if comp.stretch in ("horizontal", "none") else 2 * scale
    left, right = _shrink(ideal[0], ideal[1], w * scale, centre_w)
    top, bottom = _shrink(ideal[2], ideal[3], h * scale, centre_h)
    if (left, right, top, bottom) != ideal:
        silent_v = comp.stretch in ("horizontal", "none")
        silent_h = comp.stretch == "none"
        shrunk_h = (left, right) != (ideal[0], ideal[1])
        shrunk_v = (top, bottom) != (ideal[2], ideal[3])
        if (shrunk_h and not silent_h) or (shrunk_v and not silent_v):
            warnings.append(f"{comp.name}: size {w}x{h} is smaller than the recommended minimum {min_w}x{min_h}; "
                            f"insets were reduced, so corners or the shadow may be distorted when stretched")
    return Geometry(w, h, (ml, mt, mr, mb), radii, Insets(left, right, top, bottom), (min_w, min_h), tuple(warnings))


def _shrink(a: int, b: int, total: int, centre: int) -> Tuple[int, int]:
    """Reduce two borders until at least `centre` pixels remain between them (split evenly, a gets the floor)."""
    room = max(0, total - centre)
    if a + b <= room:
        return a, b
    first = min(a, (room - 1) // 2 if (room % 2 and centre == 1) else room // 2)
    second = min(b, room - first)
    return first, second


# ------------------------------------------------------------------------------------------------ rendering

def _px(value: float, scale: int) -> int:
    return int(round(value * scale))


def render_box(geo: Geometry, style: Style, scale: int = 1, ss: int = 4) -> bytes:
    """Rasterise one component state to straight-alpha RGBA bytes (geo.width*scale x geo.height*scale)."""
    W, H = geo.width * scale, geo.height * scale
    ml, mt, mr, mb = (m * scale for m in geo.margins)
    rect = (float(ml), float(mt), float(W - mr), float(H - mb))
    radii = tuple(r * scale for r in geo.radii)

    def shape_mask(inset: float) -> fr.Mask:
        r, rr = fr.inset_shape(rect, radii, inset)  # type: ignore[arg-type]
        return fr.rounded_rect_mask(W, H, r, rr, ss)

    sil = shape_mask(0.0)
    ow = style.outline.width * scale if style.outline else 0.0
    bw = style.border_width * scale
    inner_o = shape_mask(ow) if ow > 0 else sil
    fill = shape_mask(ow + bw) if bw > 0 else inner_o
    canvas = fr.Canvas(W, H)

    sh = style.shadow
    if sh is not None:
        srect = (rect[0] + sh.dx * scale, rect[1] + sh.dy * scale, rect[2] + sh.dx * scale, rect[3] + sh.dy * scale)
        smask = fr.rounded_rect_mask(W, H, srect, radii, ss)  # type: ignore[arg-type]
        smask = fr.mask_blur(smask, _px(sh.blur, scale))
        smask = fr.mask_multiply(smask, fr.mask_invert(sil))
        canvas.draw(smask, fr.Solid(sh.colour), sh.alpha)

    if style.top == style.bottom:
        fill_paint: Any = fr.Solid(style.top)
    else:
        fill_paint = fr.LinearGradient("vertical", rect[1], rect[3], style.top, style.bottom)
    regions: List[Tuple[fr.Mask, Any, float]] = []
    if ow > 0 and style.outline:
        regions.append((fr.mask_subtract(sil, inner_o), fr.Solid(style.outline.colour), 1.0))
    if bw > 0:
        regions.append((fr.mask_subtract(inner_o, fill), fr.Solid(style.border), 1.0))
    regions.append((fill, fill_paint, 1.0))
    canvas.draw_regions(regions)

    if style.glow is not None:
        gm = fr.mask_inner_shadow(fill, 0, 0, max(1, _px(style.glow.blur, scale)))
        canvas.draw(gm, fr.Solid(style.glow.colour or style.border), style.glow.alpha)
    if style.inner_shadow is not None:
        i = style.inner_shadow
        im = fr.mask_inner_shadow(fill, 0, _px(i.dy, scale), max(1, _px(i.blur, scale)))
        canvas.draw(im, fr.Solid(i.colour), i.alpha)
    if style.highlight is not None:
        hl = style.highlight
        cm = fr.mask_crescent(fill, max(1, _px(hl.height, scale)))
        canvas.draw(cm, fr.Solid(hl.colour), hl.alpha)
    return canvas.to_rgba()


def forge_asset(theme: Theme, component: str, state: str = "normal", size: Optional[Tuple[int, int]] = None,
                scale: int = 1, ss: int = 4) -> ForgedAsset:
    """Render one component in one state. Sizes are logical pixels; the PNG is size*scale pixels."""
    if component not in COMPONENTS:
        raise UsageError(f"unknown component '{component}' (valid: {', '.join(COMPONENT_ORDER)})")
    if not 1 <= scale <= 4:
        raise UsageError("--scale must be a whole number from 1 to 4")
    if not 1 <= ss <= 8:
        raise UsageError("--ss must be a whole number from 1 to 8")
    comp = COMPONENTS[component]
    t0 = time.perf_counter()
    geo = compute_geometry(theme, comp, size, scale)
    style = make_style(theme, comp, state)
    rgba = render_box(geo, style, scale, ss)
    ins = geo.insets
    return ForgedAsset(component, state, geo.width * scale, geo.height * scale, scale, ins, rgba, geo.warnings,
                       time.perf_counter() - t0)


# ------------------------------------------------------------------------------------------------ kit + manifest

def asset_stem(prefix: str, component: str, state: str) -> str:
    base = f"{prefix}-{component}"
    return base if state == "normal" else f"{base}--{state}"


def slice_command(stem_base: str, file: str, state: str, ins: Insets, ratio: int) -> str:
    parts = ["python", "slice_ui.py", file, "--out", f"sliced/{stem_base}", "--name", stem_base]
    if state != "normal":
        parts += ["--state", state]
    parts += ["--left", str(ins.left), "--right", str(ins.right), "--top", str(ins.top), "--bottom", str(ins.bottom)]
    if ratio != 1:
        parts += ["--pixel-ratio", str(ratio)]
    return " ".join(parts)


def manifest_entry(prefix: str, a: ForgedAsset) -> Dict[str, Any]:
    comp = COMPONENTS[a.component]
    stem_base = f"{prefix}-{a.component}"
    stem = asset_stem(prefix, a.component, a.state)
    scale_value = 1.0 / a.pixel_ratio
    return {
        "name": stem, "file": stem + ".png", "component": a.component, "state": a.state,
        "width": a.width, "height": a.height, "pixel_ratio": a.pixel_ratio,
        "insets": {"left": a.insets.left, "right": a.insets.right, "top": a.insets.top, "bottom": a.insets.bottom},
        "stretch": comp.stretch,
        "slice_command": slice_command(stem_base, stem + ".png", a.state, a.insets, a.pixel_ratio),
        "roblox": {
            "ScaleType": "Slice",
            "SliceCenter": {"min": {"x": a.insets.left, "y": a.insets.top},
                            "max": {"x": a.width - a.insets.right, "y": a.height - a.insets.bottom}},
            "SliceScale": slice_ui._num(scale_value),
            "luau": slice_ui.luau_snippet(stem, a.width, a.height, a.insets, scale_value),
        },
    }


def theme_summary(theme: Theme) -> Dict[str, Any]:
    return {"name": theme.name, "slug": theme.slug, "description": theme.description, "source": theme.source,
            "colours": {k: fr.to_hex(v) for k, v in sorted(theme.colours.items())}}


@dataclass
class Kit:
    assets: List[ForgedAsset]
    manifest: Dict[str, Any]
    files: Dict[str, bytes]           # relative name -> bytes (PNGs and the manifest)
    warnings: List[str]


def plan_requests(components: Sequence[str], states: Optional[Sequence[str]]) -> Tuple[List[Tuple[str, str]], List[str]]:
    """Expand component and state choices into (component, state) pairs; returns (pairs, warnings)."""
    warnings: List[str] = []
    for s in states or []:
        if s not in STATE_ORDER:
            raise UsageError(f"unknown state '{s}' (valid: {', '.join(STATE_ORDER)})")
    pairs: List[Tuple[str, str]] = []
    for name in components:
        comp = COMPONENTS[name]
        wanted = [s for s in comp.states if (not states or s in states)]
        if states:
            for s in states:
                if s not in comp.states:
                    warnings.append(f"component '{name}' has no state '{s}' (valid: {', '.join(comp.states)}); skipped")
        pairs += [(name, s) for s in wanted]
    return pairs, warnings


def build_kit(theme: Theme, components: Sequence[str], states: Optional[Sequence[str]] = None,
              sizes: Optional[Dict[str, Tuple[int, int]]] = None, scale: int = 1, ss: int = 4,
              prefix: Optional[str] = None, render: bool = True) -> Kit:
    """Render the requested components and states and build the manifest (render=False: manifest only)."""
    names = list(dict.fromkeys(components))
    for n in names:
        if n not in COMPONENTS:
            raise UsageError(f"unknown component '{n}' (valid: {', '.join(COMPONENT_ORDER)})")
    for n in (sizes or {}):
        if n not in COMPONENTS:
            raise UsageError(f"--size names an unknown component '{n}' (valid: {', '.join(COMPONENT_ORDER)})")
    pairs, warnings = plan_requests(names, states)
    if not pairs:
        raise UsageError("nothing to generate: none of the requested states exists for the requested components")
    warnings = list(theme.warnings) + warnings
    pre = slice_ui.slugify(prefix, 60) if prefix else theme.slug
    if len(pre) > ft.MAX_THEME_SLUG:
        cut = pre[:ft.MAX_THEME_SLUG].strip("-")
        warnings.append(f"file prefix '{pre}' is longer than {ft.MAX_THEME_SLUG} characters; using '{cut}'")
        pre = cut
    assets: List[ForgedAsset] = []
    entries: List[Dict[str, Any]] = []
    files: Dict[str, bytes] = {}
    comp_info: Dict[str, Any] = {}
    for name, state in pairs:
        comp = COMPONENTS[name]
        size = (sizes or {}).get(name)
        if render:
            a = forge_asset(theme, name, state, size, scale, ss)
        else:
            geo = compute_geometry(theme, comp, size, scale)
            w, h = geo.width * scale, geo.height * scale
            ins = geo.insets
            a = ForgedAsset(name, state, w, h, scale, ins, b"", geo.warnings, 0.0)
        assets.append(a)
        entry = manifest_entry(pre, a)
        entries.append(entry)
        if render:
            files[entry["file"]] = png_io.encode_png(a.width, a.height, a.rgba)
        if name not in comp_info:
            geo = compute_geometry(theme, comp, size, scale)
            comp_info[name] = {"stretch": comp.stretch, "logical_size": {"width": geo.width, "height": geo.height},
                               "min_logical_size": {"width": geo.min_size[0], "height": geo.min_size[1]},
                               "note": comp.note}
            for wmsg in geo.warnings:
                if wmsg not in warnings:
                    warnings.append(wmsg)
    stems = [e["name"] for e in entries]
    if len(set(stems)) != len(stems) or any(len(s) > MAX_STEM for s in stems):
        raise UsageError("internal error: duplicate or over-long asset names")
    manifest = {
        "schema_version": MANIFEST_SCHEMA_VERSION, "tool_version": TOOL_VERSION,
        "theme": theme_summary(theme),
        "options": {"scale": scale, "supersampling": ss, "prefix": pre,
                    "sizes": {k: f"{v[0]}x{v[1]}" for k, v in sorted((sizes or {}).items())}},
        "notes": ["Sizes and insets are in image pixels (logical size x pixel_ratio). SliceScale = 1 / pixel_ratio "
                  "(SliceCenter unit and SliceScale behaviour are still to be confirmed in Studio, see "
                  "references/ROBLOX_FACTS.md).",
                  "No text or icons are rendered. Run each slice_command from the folder that holds the PNG; "
                  "slice_ui.py must be on the path (for example scripts/forge/slice_ui.py)."],
        "components": comp_info,
        "assets": entries,
        "warnings": warnings,
    }
    files[MANIFEST_NAME] = slice_ui.dumps_json(manifest).encode("utf-8")
    return Kit(assets, manifest, files, warnings)


def write_kit(kit: Kit, out_dir: str, force: bool = False) -> Optional[str]:
    """Write the kit; refuses to overwrite unless force (old files then go to a backup folder). Returns backup path."""
    try:
        backup = slice_ui.guard_outputs(out_dir, sorted(kit.files), force, "forge")
    except UsageError as exc:
        raise UsageError(str(exc).replace(" or --rename-on-collision", "")) from exc
    os.makedirs(out_dir, exist_ok=True)
    for name in sorted(kit.files):
        with open(os.path.join(out_dir, name), "wb") as handle:
            handle.write(kit.files[name])
    return backup


# ------------------------------------------------------------------------------------------------------- CLI

def build_parser() -> argparse.ArgumentParser:
    doc = __doc__ or ""
    p = slice_ui._Parser(prog="forge_ui.py", description=doc.split("\n\n")[0],
                         epilog="\n\n".join(doc.split("\n\n")[1:]), formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", help="theme JSON file, or the name of a shipped theme (flat-modern, neon, "
                                   "cartoon-outline, glass)")
    p.add_argument("--component", action="append", metavar="NAME",
                   help="component to generate (repeatable or comma separated): " + ", ".join(COMPONENT_ORDER))
    p.add_argument("--kit", action="store_true", help="generate every component in every state")
    p.add_argument("--states", help="comma separated states (default: all states of each component): "
                                    + ", ".join(STATE_ORDER))
    p.add_argument("--size", action="append", metavar="[NAME=]WxH",
                   help="logical size override; 'WxH' applies to every selected component, 'button=120x48' to one "
                        "(repeatable)")
    p.add_argument("--scale", type=int, default=1, help="render N times larger (1-4, default 1); records pixel_ratio N")
    p.add_argument("--ss", type=int, default=4, help="anti-aliasing samples per pixel per axis (1-8, default 4)")
    p.add_argument("--prefix", help="file-name prefix (default: the theme name), kebab-case, max 24 characters")
    p.add_argument("--out", help="output folder (created if missing); required unless --dry-run or --list")
    p.add_argument("--force", action="store_true", help="overwrite existing files (old ones are backed up first)")
    p.add_argument("--dry-run", action="store_true", help="print the manifest JSON only; render and write nothing")
    p.add_argument("--strict", action="store_true", help="exit 2 when any warning was raised")
    p.add_argument("--list", action="store_true", help="list components, states, default sizes and shipped themes")
    p.add_argument("-v", "--verbose", action="store_true", help="print the render time of every asset")
    return p


def _split(values: Optional[Sequence[str]]) -> List[str]:
    out: List[str] = []
    for v in values or []:
        out += [x.strip() for x in v.split(",") if x.strip()]
    return out


def parse_sizes(values: Optional[Sequence[str]], selected: Sequence[str]) -> Dict[str, Tuple[int, int]]:
    sizes: Dict[str, Tuple[int, int]] = {}
    for v in values or []:
        if "=" in v:
            name, text = v.split("=", 1)
            name = name.strip()
            if name not in COMPONENTS:
                raise UsageError(f"--size names an unknown component '{name}' (valid: {', '.join(COMPONENT_ORDER)})")
            sizes[name] = parse_size(text)
        else:
            wh = parse_size(v)
            for name in selected:
                sizes.setdefault(name, wh)
    return sizes


def list_text() -> str:
    lines = ["components:"]
    for c in COMPONENTS.values():
        lines.append(f"  {c.name:<13} {c.size[0]}x{c.size[1]:<4} stretch={c.stretch:<10} states: {', '.join(c.states)}")
    names = []
    if os.path.isdir(ft.themes_dir()):
        names = sorted(n[:-5] for n in os.listdir(ft.themes_dir()) if n.endswith(".json") and not n.startswith("_"))
    lines.append("shipped themes: " + (", ".join(names) or "none found"))
    return "\n".join(lines)


def run(args: argparse.Namespace) -> int:
    if args.list:
        print(list_text())
        return 0
    if not args.theme:
        raise UsageError("--theme is required (a JSON file or a shipped theme name)")
    if args.kit and args.component:
        raise UsageError("use either --kit or --component, not both")
    if not args.kit and not args.component:
        raise UsageError("choose what to generate: --component NAME (repeatable) or --kit")
    if not args.dry_run and not args.out:
        raise UsageError("--out is required (or use --dry-run)")
    if not 1 <= args.scale <= 4:
        raise UsageError("--scale must be a whole number from 1 to 4")
    if not 1 <= args.ss <= 8:
        raise UsageError("--ss must be a whole number from 1 to 8")
    try:
        theme = ft.load_theme(args.theme)
    except ThemeError as exc:
        raise UsageError(str(exc)) from exc
    names = list(COMPONENT_ORDER) if args.kit else _split(args.component)
    for n in names:
        if n not in COMPONENTS:
            raise UsageError(f"unknown component '{n}' (valid: {', '.join(COMPONENT_ORDER)})")
    states = _split([args.states]) if args.states else None
    sizes = parse_sizes(args.size, names)
    t0 = time.perf_counter()
    kit = build_kit(theme, names, states, sizes, args.scale, args.ss, args.prefix, render=not args.dry_run)
    if args.dry_run:
        sys.stdout.write(slice_ui.dumps_json(kit.manifest))
    else:
        backup = write_kit(kit, args.out, args.force)
        if args.verbose:
            for a in kit.assets:
                print(f"  {a.component}--{a.state}: {a.width}x{a.height} in {a.seconds:.3f}s")
        print(f"theme '{theme.name}': wrote {len(kit.assets)} PNG(s) + {MANIFEST_NAME} to {args.out} "
              f"in {time.perf_counter() - t0:.2f}s")
        if backup:
            print(f"previous files were backed up to {backup}")
    for w in kit.warnings:
        print(f"warning: {w}", file=sys.stderr)
    return 2 if (kit.warnings and args.strict) else 0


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
