"""forge_theme - load and validate UI Forger theme files (JSON, standard library only).

A theme describes the LOOK (colours, radius, border, gradient, shadow, outline, glow, highlight). forge_ui.py turns a
theme into components. The format is documented in THEMES.md; unknown keys only produce warnings, mistakes in known
keys raise ThemeError with the path of the offending key (for example "colours.surface: expected a hex colour ...").
Keys that start with "_" are comments and are ignored silently.
"""
from __future__ import annotations

import difflib
import json
import os
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Tuple

import forge_raster as fr
import slice_ui
from forge_raster import Color

THEME_SCHEMA_VERSION = 1
MAX_THEME_SLUG = 24

REQUIRED_COLOURS = ("surface", "border", "accent")
OPTIONAL_COLOURS = ("surface_hover", "surface_pressed", "panel", "field", "knob", "text", "icon")
ROOT_KEYS = ("schema_version", "name", "description", "colours", "radius", "panel_radius", "pill", "border_width",
             "gradient", "shadow", "outline", "glow", "highlight")


class ThemeError(Exception):
    """A theme file that cannot be used; the message names the file and the key."""


@dataclass(frozen=True)
class Shadow:
    dx: float
    dy: float
    blur: float
    colour: Color
    alpha: float


@dataclass(frozen=True)
class Outline:
    width: float
    colour: Color


@dataclass(frozen=True)
class Glow:
    blur: float
    alpha: float
    colour: Optional[Color]  # None = use the accent colour


@dataclass(frozen=True)
class Highlight:
    alpha: float
    height: float
    colour: Color


@dataclass
class Theme:
    name: str
    slug: str
    description: str
    colours: Dict[str, Color]          # required + optional colours that were given
    radius: float
    panel_radius: Optional[float]
    pill: bool
    border_width: float
    gradient: Optional[Tuple[Color, Color]]
    shadow: Optional[Shadow]
    outline: Optional[Outline]
    glow: Optional[Glow]
    highlight: Optional[Highlight]
    source: str = ""
    warnings: List[str] = field(default_factory=list)

    # ---- derived palette (rules are documented in THEMES.md) ----
    @property
    def surface(self) -> Color:
        return self.colours["surface"]

    @property
    def border(self) -> Color:
        return self.colours["border"]

    @property
    def accent(self) -> Color:
        return self.colours["accent"]

    @property
    def panel(self) -> Color:
        return self.colours.get("panel") or fr.darken(self.surface, 0.30)

    @property
    def well(self) -> Color:
        """Colour of recessed wells (bar track, slot, input field): `field`, else the panel colour darkened 35 %."""
        return self.colours.get("field") or fr.darken(self.panel, 0.35)

    @property
    def knob(self) -> Color:
        return self.colours.get("knob") or fr.mix(self.surface, (255.0, 255.0, 255.0, self.surface[3]), 0.9)

    @property
    def icon(self) -> Color:
        """Colour of the glyph icons (v0.3): `icon`, else the accent colour."""
        return self.colours.get("icon") or self.accent

    @property
    def hover_delta(self) -> Optional[Tuple[float, float, float, float]]:
        """Explicit surface_hover - surface (per channel incl. alpha), or None when derived by the lighten rule."""
        if "surface_hover" not in self.colours:
            return None
        h, s = self.colours["surface_hover"], self.surface
        return tuple(h[i] - s[i] for i in range(4))  # type: ignore[return-value]

    @property
    def pressed_delta(self) -> Optional[Tuple[float, float, float, float]]:
        if "surface_pressed" not in self.colours:
            return None
        p, s = self.colours["surface_pressed"], self.surface
        return tuple(p[i] - s[i] for i in range(4))  # type: ignore[return-value]


# --------------------------------------------------------------------------------------------- helpers

def _is_num(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def _num(value: Any, path: str, lo: float, hi: float, errors: List[str]) -> Optional[float]:
    if not _is_num(value):
        errors.append(f"{path}: expected a number, got {_describe(value)}")
        return None
    if not lo <= value <= hi:
        errors.append(f"{path}: {value} is outside the allowed range {lo:g}..{hi:g}")
        return None
    return float(value)


def _describe(value: Any) -> str:
    if isinstance(value, str):
        return f"the string {value!r}"
    if value is None:
        return "null"
    return type(value).__name__ + f" {value!r}"


def _colour(value: Any, path: str, errors: List[str]) -> Optional[Color]:
    try:
        return fr.parse_hex(value)
    except ValueError:
        errors.append(f"{path}: expected a hex colour like #RRGGBB or #RRGGBBAA, got {_describe(value)}")
        return None


def _check_keys(obj: Dict[str, Any], allowed: Tuple[str, ...], path: str, warnings: List[str]) -> None:
    for key in obj:
        if key.startswith("_") or key in allowed:
            continue
        near = difflib.get_close_matches(key, allowed, n=1, cutoff=0.6)
        hint = f" (did you mean '{near[0]}'?)" if near else ""
        where = f"{path}.{key}" if path else key
        warnings.append(f"unknown key '{where}' ignored{hint}")


def _section(root: Dict[str, Any], key: str, errors: List[str]) -> Optional[Dict[str, Any]]:
    value = root.get(key)
    if value is None:
        return None
    if not isinstance(value, dict):
        errors.append(f"{key}: expected an object or null, got {_describe(value)}")
        return None
    return value


# ------------------------------------------------------------------------------------------- validation

def parse_theme(data: Any, source: str = "<theme>") -> Theme:
    """Validate parsed JSON and build a Theme. Raises ThemeError listing every problem found."""
    errors: List[str] = []
    warnings: List[str] = []
    if not isinstance(data, dict):
        raise ThemeError(f"{source}: the theme must be a JSON object, got {_describe(data)}")
    _check_keys(data, ROOT_KEYS, "", warnings)

    version = data.get("schema_version", THEME_SCHEMA_VERSION)
    if version != THEME_SCHEMA_VERSION or isinstance(version, bool):
        errors.append(f"schema_version: this tool reads version {THEME_SCHEMA_VERSION}, the file says {version!r}")

    name = data.get("name")
    slug = ""
    if not isinstance(name, str) or not name.strip():
        errors.append("name: required, a non-empty string (it becomes the file-name prefix)")
        name = ""
    else:
        slug = slice_ui.slugify(name, 60)
        if slug == "asset" and "asset" not in name.lower():
            errors.append(f"name: {name!r} has no letters or digits to build a file-name prefix from")
        if len(slug) > MAX_THEME_SLUG:
            cut = slug[:MAX_THEME_SLUG].strip("-")
            warnings.append(f"name '{name}' is longer than {MAX_THEME_SLUG} characters as a file prefix; "
                            f"file names use '{cut}'")
            slug = cut
    description = data.get("description", "")
    if not isinstance(description, str):
        errors.append(f"description: expected a string, got {_describe(description)}")
        description = ""

    colours: Dict[str, Color] = {}
    raw = data.get("colours")
    if raw is None:
        errors.append("colours: required, an object with at least surface, border and accent")
    elif not isinstance(raw, dict):
        errors.append(f"colours: expected an object, got {_describe(raw)}")
    else:
        _check_keys(raw, REQUIRED_COLOURS + OPTIONAL_COLOURS, "colours", warnings)
        for key in REQUIRED_COLOURS:
            if key not in raw:
                errors.append(f"colours.{key}: required but missing")
        for key in REQUIRED_COLOURS + OPTIONAL_COLOURS:
            if key in raw:
                c = _colour(raw[key], f"colours.{key}", errors)
                if c is not None:
                    colours[key] = c

    radius = _num(data.get("radius", 8), "radius", 0, 64, errors) if "radius" in data else 8.0
    panel_radius = _num(data["panel_radius"], "panel_radius", 0, 96, errors) if data.get("panel_radius") is not None \
        else None
    pill = data.get("pill", True)
    if not isinstance(pill, bool):
        errors.append(f"pill: expected true or false, got {_describe(pill)}")
        pill = True
    border_width = _num(data["border_width"], "border_width", 0, 16, errors) if "border_width" in data else 1.0

    gradient: Optional[Tuple[Color, Color]] = None
    sec = _section(data, "gradient", errors)
    if sec is not None:
        _check_keys(sec, ("top", "bottom", "direction"), "gradient", warnings)
        for key in ("top", "bottom"):
            if key not in sec:
                errors.append(f"gradient.{key}: required when a gradient is given")
        if "direction" in sec and sec["direction"] != "vertical":
            errors.append("gradient.direction: only 'vertical' is supported (a horizontal gradient cannot be "
                          "9-sliced safely)")
        top = _colour(sec["top"], "gradient.top", errors) if "top" in sec else None
        bottom = _colour(sec["bottom"], "gradient.bottom", errors) if "bottom" in sec else None
        if top is not None and bottom is not None:
            gradient = (top, bottom)

    shadow: Optional[Shadow] = None
    sec = _section(data, "shadow", errors)
    if sec is not None:
        _check_keys(sec, ("dx", "dy", "blur", "colour", "alpha"), "shadow", warnings)
        dx = _num(sec.get("dx", 0), "shadow.dx", -32, 32, errors)
        dy = _num(sec.get("dy", 2), "shadow.dy", -32, 32, errors)
        blur = _num(sec.get("blur", 4), "shadow.blur", 0, 32, errors)
        col = _colour(sec.get("colour", "#000000"), "shadow.colour", errors)
        alpha = _num(sec.get("alpha", 0.35), "shadow.alpha", 0, 1, errors)
        if None not in (dx, dy, blur, col, alpha):
            shadow = Shadow(dx, dy, blur, col, alpha)  # type: ignore[arg-type]

    outline: Optional[Outline] = None
    sec = _section(data, "outline", errors)
    if sec is not None:
        _check_keys(sec, ("width", "colour"), "outline", warnings)
        width = _num(sec.get("width", 2), "outline.width", 0, 16, errors)
        col = _colour(sec["colour"], "outline.colour", errors) if "colour" in sec else None
        if "colour" not in sec:
            errors.append("outline.colour: required when an outline is given")
        if width is not None and col is not None:
            outline = Outline(width, col)

    glow: Optional[Glow] = None
    sec = _section(data, "glow", errors)
    if sec is not None:
        _check_keys(sec, ("blur", "alpha", "colour"), "glow", warnings)
        blur = _num(sec.get("blur", 4), "glow.blur", 0, 32, errors)
        alpha = _num(sec.get("alpha", 0.4), "glow.alpha", 0, 1, errors)
        col = None
        if sec.get("colour") is not None:
            col = _colour(sec["colour"], "glow.colour", errors)
        if blur is not None and alpha is not None and (sec.get("colour") is None or col is not None):
            glow = Glow(blur, alpha, col)

    highlight: Optional[Highlight] = None
    sec = _section(data, "highlight", errors)
    if sec is not None:
        _check_keys(sec, ("alpha", "height", "colour"), "highlight", warnings)
        alpha = _num(sec.get("alpha", 0.2), "highlight.alpha", 0, 1, errors)
        height = _num(sec.get("height", 1), "highlight.height", 0, 8, errors)
        col = _colour(sec.get("colour", "#ffffff"), "highlight.colour", errors)
        if None not in (alpha, height, col):
            highlight = Highlight(alpha, height, col)  # type: ignore[arg-type]

    if errors:
        lines = "\n".join(f"  - {e}" for e in errors)
        raise ThemeError(f"{source}: {len(errors)} problem(s) in the theme:\n{lines}")
    assert radius is not None and border_width is not None
    return Theme(name=name, slug=slug, description=description, colours=colours, radius=radius,
                 panel_radius=panel_radius, pill=pill, border_width=border_width, gradient=gradient, shadow=shadow,
                 outline=outline, glow=glow, highlight=highlight, source=source, warnings=warnings)


def themes_dir() -> str:
    """The folder with the shipped themes: the themes/ folder next to this file (scripts/forge/themes)."""
    return os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "themes"))


def resolve_theme_path(spec: str) -> str:
    """A file path, or the name of a shipped theme ('neon' -> themes/neon.json)."""
    if os.path.isfile(spec):
        return spec
    for candidate in (os.path.join(themes_dir(), spec), os.path.join(themes_dir(), spec + ".json")):
        if os.path.isfile(candidate):
            return candidate
    known = sorted(n[:-5] for n in os.listdir(themes_dir()) if n.endswith(".json") and not n.startswith("_")) \
        if os.path.isdir(themes_dir()) else []
    raise ThemeError(f"theme not found: {spec!r} (not a file; shipped themes: {', '.join(known) or 'none found'})")


def load_theme(spec: str) -> Theme:
    """Load a theme from a path or a shipped-theme name. Raises ThemeError."""
    path = resolve_theme_path(spec)
    try:
        with open(path, "rb") as handle:
            text = handle.read().decode("utf-8-sig")
    except (OSError, UnicodeDecodeError) as exc:
        raise ThemeError(f"{path}: cannot read the file ({exc})") from exc
    try:
        data = json.loads(text)
    except ValueError as exc:
        raise ThemeError(f"{path}: not valid JSON ({exc})") from exc
    return parse_theme(data, os.path.basename(path))
