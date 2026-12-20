# UI Forger themes (forge_ui.py)

A theme is one JSON file that describes the look of a UI kit. `forge_ui.py` turns it into components, states and a
`kit_manifest.json`. Four themes ship in `scripts/forge/themes/` (next to the scripts): `flat-modern`, `neon`, `cartoon-outline`, `glass`.
Copy `scripts/forge/themes/_template.json` to start your own, then run (from the skill folder, or give the full path):

    python scripts/forge/forge_ui.py --theme path/to/my-theme.json --kit --out my_kit
    python scripts/forge/verify_kit.py my_kit --strict
    python scripts/forge/forge_to_ui_kit.py my_kit     # optional: ui_kit.json for the shared wiring step (see forge.md)

## Rules of the file

* JSON, UTF-8. Keys starting with `_` are comments and are ignored (the template documents every field this way).
* Unknown keys are ignored with a warning (`unknown key 'colors' ignored (did you mean 'colours'?)`). With `--strict`
  a warning makes the tool exit with code 2.
* Wrong values stop the tool with exit code 1 and a message per problem that names the key, for example
  `colours.surface: expected a hex colour like #RRGGBB or #RRGGBBAA, got the string 'red'`.
* Every colour is a hex string: `#RGB`, `#RGBA`, `#RRGGBB`, `#RRGGBBAA` (the last two digits are alpha).
* Lengths are LOGICAL pixels. `--scale N` renders everything N times larger.

## Fields (schema_version 1)

| key | type | default | meaning |
|---|---|---|---|
| `schema_version` | 1 | 1 | format version |
| `name` | string | required | file-name prefix; kebab-cased, max 24 characters (longer is cut with a warning) |
| `description` | string | "" | free text |
| `colours.surface` | hex | required | button face (flat colour, or the base for the hover/pressed shift) |
| `colours.border` | hex | required | border ring colour |
| `colours.accent` | hex | required | bar fill, toggle "on" track, focus border of slot / input field |
| `colours.surface_hover` | hex | surface lightened 10 % | hover face |
| `colours.surface_pressed` | hex | surface darkened 15 % | pressed face |
| `colours.panel` | hex | surface darkened 30 % | panel colour |
| `colours.field` | hex | panel darkened 35 % | recessed wells: bar track, toggle track, slot, input field |
| `colours.knob` | hex | surface mixed 90 % to white | toggle knob |
| `colours.text` | hex | white | reserved, v0.1 renders no text |
| `radius` | number 0-64 | 8 | corner radius of button, slot, input field |
| `panel_radius` | number 0-96 | radius x 1.5 | corner radius of the panel |
| `pill` | bool | true | bars, toggle tracks and knob fully rounded (false: use `radius`) |
| `border_width` | number 0-16 | 1 | border ring, inside the silhouette |
| `gradient` | `{top, bottom}` or null | null | vertical gradient of the button face (only vertical is allowed) |
| `shadow` | `{dx, dy, blur, colour, alpha}` or null | null | drop shadow. dx, dy -32..32, blur 0..32, alpha 0..1. `blur 0` = hard cartoon shadow; a coloured shadow with dx = dy = 0 = outer glow |
| `outline` | `{width, colour}` or null | null | cartoon outline, the outermost ring (width 0-16) |
| `glow` | `{blur, alpha, colour}` or null | null | subtle inner glow along the inside edge; colour null = accent |
| `highlight` | `{alpha, height, colour}` or null | null | light strip just inside the top edge (height 0-8) |

Layers from outside in: shadow, outline ring, border ring, fill (gradient), inner glow, inner shadow (wells and
pressed), highlight. Rings and fill partition the silhouette, so a translucent theme (glass) has no seams and the
shadow is knocked out under the shape (it never shows through a translucent fill).

## Components

| component | default size | stretch | states |
|---|---|---|---|
| `button` | 96x40 | both | normal, hover, pressed, disabled |
| `panel` | 128x128 | both | normal |
| `bar-track` | 128x24 | horizontal | normal, disabled |
| `bar-fill` | 128x24 | horizontal | normal, disabled |
| `toggle-track` | 64x32 | horizontal | normal, hover, pressed, disabled, on |
| `toggle-knob` | 28x28 | none (fixed) | normal, disabled |
| `slot` | 64x64 | both | normal, hover, pressed, disabled |
| `input-field` | 160x40 | both | normal, hover, pressed (= focused), disabled |

Bars, toggles and knob use the theme shadow at 0 % (tracks, bar fill, toggle track) or 60 % (knob) of its size, wells
get an inner shadow along the top edge, and the bar fill sits inside the track with a padding of about
`border_width`. Panel and well colours come from `colours.panel` and `colours.field`.

## State rules (derived from the theme, the numbers live in `forge_ui.py`)

* **hover**: with `surface_hover` the difference to `surface` is added to the face colours (also to a gradient and to the
  border); without it the colours are lightened 10 % (wells and accent shapes 12 %). Glow alpha x 1.3.
* **pressed**: `surface_pressed` difference (or darken 15 %, 8 % for wells and accent shapes); the gradient is flipped
  (top and bottom swapped), the drop shadow loses 75 % of its offset and half of its alpha, the highlight is removed,
  a soft 2 px inner shadow (alpha 0.35) appears along the top edge, glow alpha x 0.6. Wells (slot, input field, toggle
  track) instead get an `accent` border: that is the focused look.
* **disabled**: every colour is desaturated 75 % and mixed 25 % toward mid grey (128), shadow alpha x 0.5, highlight
  alpha x 0.5, no glow. Alpha of translucent colours is kept.
* **on** (toggle-track only): the track is drawn like a bar fill, in `accent`.

When a gradient is set, the panel gets +/-5 % lighten/darken, accent shapes lighten 15 % (top) to darken 12 % (bottom)
and the knob darkens 12 % toward the bottom. Without `gradient` everything is flat.

## 9-slice safety and the recommended insets

The generator keeps the image the size you asked for and keeps the whole shadow inside it: the transparent
margin on each side is `ceil(blur - offset)` (left/top) or `ceil(blur + offset)` (right/bottom) logical pixels. Every
inset is `margin + corner radius + ceil(0.5 x blur-like extent)`, where the extent is the largest of shadow blur,
inner glow blur and the 3 px inner shadow. That is where blurred features near a corner stop varying along the
stretch direction (checked: stretching a rendered button horizontally reproduces the real wide button with a
maximum channel difference of at most 2, asserted by the test suite). The manifest holds the numbers in image pixels (logical x pixel_ratio) for every asset.

Along an axis the component never stretches (pill height, the knob) only a 1 px centre is kept, so `slice_ui.py` prints
"centre is 1 px tall" and, at `--scale 2+`, "not multiples of pixel-ratio" for those assets. That is expected;
`verify_kit.py` ignores exactly those warnings on those axes. A size smaller than `min_logical_size` in the manifest
makes the generator shrink the insets and warn.

## Anti-aliasing and limits

Supersampling (`--ss`, default 4 x 4 samples per pixel, on scanline spans). Colours are blended in sRGB with
premultiplied alpha and written as straight-alpha PNG. 8-bit output means a low-contrast vertical gradient shows steps
of one level (no dithering, so stretched centres stay uniform). Not in v0.1: text, icons, horizontal gradients,
sub-pixel shadow offsets for the blur kernel (the offset itself is sub-pixel, the blur radius is whole pixels).
