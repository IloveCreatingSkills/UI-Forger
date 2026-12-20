# Forge mode (Route B): draw the UI kit with code

Use this when there is no image generator, or when a consistent, repeatable kit matters more than hand-drawn art. The scripts in `scripts/forge/` draw the whole kit from a theme file with the Python standard library only (no Pillow, no network, no model). Everything below was measured with Python 3.13 on Windows unless it says otherwise.

## When to choose it
- The user has no image tool, or cannot call one from here.
- They want a clean flat, neon, cartoon or glass look fast.
- They want deterministic output: the same theme and options give the same files (two runs hashed identically in the tests).
- They want to change colours or corner radius and re-run, instead of re-prompting an image model.

Choose Route A (image mockup) instead when the user wants painted or textured art, a specific illustrated style, or icons and text-like decoration. Forge mode is code-drawn, not AI art.

## What it makes
8 components, in up to 5 states (`normal`, `hover`, `pressed`, `disabled`, and `on` for the toggle track only):

| component | default size | stretches | states |
|---|---|---|---|
| `button` | 96x40 | both | normal hover pressed disabled |
| `panel` | 128x128 | both | normal |
| `bar-track` | 128x24 | horizontal | normal disabled |
| `bar-fill` | 128x24 | horizontal | normal disabled |
| `toggle-track` | 64x32 | horizontal | normal hover pressed disabled on |
| `toggle-knob` | 28x28 | no (fixed) | normal disabled |
| `slot` | 64x64 | both | normal hover pressed disabled |
| `input-field` | 160x40 | both | normal hover pressed (= focused) disabled |

`--kit` writes all 24 component-state PNGs plus `kit_manifest.json` (sizes, 9-slice insets, a Roblox `SliceCenter` value and a Luau snippet per asset). It draws NO text and NO icons in this version: add text in the engine, and icons come from elsewhere (Route A, or the user's own).

## Commands
Run from the folder that holds this `references/` folder (the skill folder). Use plain `python`, not `python -I`: the scripts import their sibling files.

```bash
python scripts/forge/forge_ui.py --list                                   # components, states, themes
python scripts/forge/forge_ui.py --theme neon --kit --out kit             # the whole kit at 1x
python scripts/forge/forge_ui.py --theme neon --kit --out kit --scale 2   # 2x (--scale 1..4, pixel_ratio is recorded)
python scripts/forge/contact_sheet.py kit --out kit/contact_sheet.png     # one picture of everything: show it to the user
python scripts/forge/verify_kit.py kit --strict                           # slice + stretch + compare every asset
python scripts/forge/forge_to_ui_kit.py kit                               # writes kit/ui_kit.json for the wiring step
```
Other options: `--component button,panel`, `--states normal,hover`, `--size button=120x48`, `--prefix`, `--dry-run`, `--force` (see `--help`).

## The four themes and an honest verdict
Judged by looking at the 2x contact sheets, not by a metric.

| theme | verdict |
|---|---|
| `neon` | Best of the four. Crisp cyan rings, convincing outer glow, readable states. Weak: pressed vs normal differ mostly by darkness; disabled keeps a faint cyan tint. |
| `cartoon-outline` | Strong and cohesive (outline, hard shadow, highlight). Weak: the brown wells are heavy next to the cream panel; the disabled button is a dull beige. |
| `flat-modern` | Clean (blue call-to-action button). Weak: the panel border is barely visible on a dark background; the sky-blue focus border is close in hue to the blue buttons. |
| `glass` | Pleasant on a dark background, but there is no real background blur (impossible in a static PNG), the disabled state is only slightly different from normal, and the recessed wells are almost invisible on dark scenes. |

Theme details and every field: `references/forge_themes.md`.

## A custom theme
1. Copy `scripts/forge/themes/_template.json` (it documents every field with `_` comment keys) to your own file.
2. Change the colours (hex strings), `radius`, `border_width`, and optionally `gradient`, `shadow`, `outline`, `glow`, `highlight`.
3. `python scripts/forge/forge_ui.py --theme my-theme.json --kit --out my_kit`. A wrong value stops with a message per problem (exit 1); an unknown key only warns (exit 2 with `--strict`).
4. Look at the contact sheet, then run `verify_kit.py`.

## Speed
Earlier measurements: a whole 24-asset kit at 1x took about 0.4-0.65 s, at 2x about 1.5-2.6 s; `verify_kit.py` took about 5 s at 1x and about 9 s at 2x, and over a minute at 3x. On the neon run made when this folder was assembled, forging took 0.24 s and verifying 4.4 s (1x).

## Joining the shared wiring step
`forge_to_ui_kit.py` turns `kit_manifest.json` into `ui_kit.json`, in the same shape the image route writes (`source`, `scale`, `pieces[]` with `name`, `file`, `size`, `nine_slice_LTRB`, and `engines` with the Roblox, Unity, Godot, Unreal, CSS and GameMaker values), so `references/engines.md` applies unchanged.
- Filled from the forged kit: names, sizes (checked against each PNG header), 9-slice margins, engine values, plus the extra fields `component`, `state`, `stretch`, `pixel_ratio`.
- `toggle-knob` is fixed size: no `nine_slice_LTRB`, like an icon in the image route.
- `bar-*` and `toggle-track` stretch horizontally only. Their margins are valid 9-slice numbers with a 1 px centre on the vertical axis: stretch them horizontally and keep their height.
- 2x and 3x kits get `engines.roblox_SliceScale = 1 / pixel_ratio`. That is derived, not checked in Studio.
- Left out because a forged kit cannot say it honestly: sheet boxes, detection data, per-piece warnings, text and icons.
- The top-level `scale` is always 1.0 (nothing is resized); the pixel ratio is a separate field.
- `preview_slices.py` (Pillow) reads the margins from this file and should work on it, but that was not run on the machine where this was assembled (no Pillow there).

## Limits
- No text, no icons, no horizontal gradients, no real blur; the glass theme only imitates translucency.
- Code-drawn shapes: rounded rectangles, rings, gradients, shadows and glows. It is not painted art.
- Output is 8-bit PNG with no dithering (dithering would break 9-slice uniformity), so a very smooth gradient can show one-level steps.
- The built-in PNG reader (used by `verify_kit.py` and the slicer) rejects interlaced and 16-bit PNGs.
- Roblox: the `SliceCenter` unit (source-image pixels is the reading that fits the official sample) and `SliceScale = 1 / pixel_ratio` for 2x/3x assets are not verified in Studio. See `references/ROBLOX_FACTS.md`.
- 2x and 3x verification: the repo test suite proves 2x for the cartoon theme only; the other themes passed 2x by hand before a last code edit and were not re-run; 3x was not confirmed for cartoon and glass.
- Nothing was opened in Roblox, Unity, Godot, Unreal or a browser with these pieces.
