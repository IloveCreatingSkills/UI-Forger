# Forge mode (Route B): draw the UI kit with code

Use this when there is no image generator, or when a consistent, repeatable kit matters more than hand-drawn art. The scripts in `scripts/forge/` draw the whole kit from a theme file with the Python standard library only (no Pillow, no network, no model). Everything below was measured with Python 3.13 on Windows unless it says otherwise.

## When to choose it
- The user has no image tool, or cannot call one from here.
- They want a clean flat, neon, cartoon or glass look fast.
- They want deterministic output: the same theme and options give the same files (two runs hashed identically in the tests).
- They want to change colours or corner radius and re-run, instead of re-prompting an image model.

Choose Route A (image mockup) instead when the user wants painted or textured art, a specific illustrated style, illustrated icons (item art, characters) or text-like decoration. Forge mode is code-drawn, not AI art, and its icons are simple geometric glyphs.

## What it makes
12 box components in up to 6 states (`normal`, `hover`, `pressed`, `disabled`, `on` for the toggle track only, `selected` for the item slot only), plus 22 glyph icons:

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
| `title-plate` (0.3) | 192x44 | horizontal | normal |
| `icon-button` (0.3) | 44x44 | both | normal hover pressed disabled |
| `slot-item` (0.3) | 64x64 | both | normal hover pressed selected disabled |
| `badge-socket` (0.3) | 44x44 | no (fixed) | normal disabled |
| `icon-<name>` (0.3, 22 icons) | 64x64 | no (fixed) | normal |

What the new pieces are:
- `title-plate`: a framed header banner (border, inner line, bevel, a rivet at each end). It stretches horizontally only (its vertical centre is 1 px). Put a `TextLabel` on top; there is no text in the art.
- `icon-button`: a square button with an inner line, for close / settings / back. NO glyph is baked in: put an icon image on top. It has a vertical gradient in themes that have one, so stretch it wide or keep it near square.
- `slot-item`: a richer item slot than `slot`: dark vignette round the inside edge, a light inner bevel along the bottom, and small corner ticks in the accent colour. `selected` = accent border and glow on a slightly tinted well; `pressed` is darker and keeps the normal border (so pressed and selected differ). The plain `slot` is unchanged.
- `badge-socket`: a small round ring-in-a-well. Fixed size, not stretched. It sits at the left end of a bar and holds an `icon-coin`.
- Icons (22): `close plus minus check arrow-left arrow-right arrow-up arrow-down star heart shield coin gear lock bolt home cart gift sword crosshair info play`. Each is a square 64x64 PNG at 1x (128 at `--scale 2`, 192 at `--scale 3`), drawn on a 64-unit grid with round-capped strokes and filled polygons, glyph kept inside 8..56 so the glow fits. They are simple geometric glyphs, not illustrations, and they carry no text. The theme decides the treatment: neon = cyan glow plus a bright core, cartoon-outline = dark outline and hard shadow, glass = soft top highlight, flat-modern = plain colour. The colour is `colours.icon`, or the accent when a theme has no `icon` key.

`--kit` writes every component and state: 58 PNGs (24 from the original 8 components, 12 from the 4 new boxes, 22 icons) plus `kit_manifest.json` (sizes, 9-slice insets, a Roblox `SliceCenter` value and a Luau snippet per stretchable asset; icons get an `ImageLabel` snippet and no insets). `--kit --no-icons` leaves the icons out (36 PNGs); `--kit --classic` writes exactly the old 8-component kit (24 PNGs). It draws NO text and loads no fonts: add text in the engine.

## Commands
Run from the folder that holds this `references/` folder (the skill folder). Use plain `python`, not `python -I`: the scripts import their sibling files.

```bash
python scripts/forge/forge_ui.py --list                                   # components, states, themes
python scripts/forge/forge_ui.py --theme neon --kit --out kit             # the whole kit at 1x
python scripts/forge/forge_ui.py --theme neon --kit --out kit --scale 2   # 2x (--scale 1..4, pixel_ratio is recorded)
python scripts/forge/forge_ui.py --theme neon --kit --no-icons --out kit  # without the 22 icons
python scripts/forge/forge_ui.py --theme neon --kit --classic --out kit   # only the 8 original components (24 PNGs)
python scripts/forge/forge_ui.py --theme neon --component icons --out icons  # only the icons (or icon-coin,icon-close)
python scripts/forge/forge_icons.py --theme neon --sheet icons_sheet.png   # review sheet: icons at 64 px and shrunk to 32 px
python scripts/forge/contact_sheet.py kit --out kit/contact_sheet.png     # one picture of everything: show it to the user
python scripts/forge/verify_kit.py kit --strict                           # slice + stretch + compare every asset
python scripts/forge/forge_to_ui_kit.py kit                               # writes kit/ui_kit.json for the wiring step
```
Other options: `--component button,panel`, `--states normal,hover`, `--size button=120x48` (icons are fixed size: a general `--size WxH` skips them), `--prefix`, `--dry-run`, `--force` (see `--help`).

## The four themes and an honest verdict
Judged by looking at the 2x contact sheets, not by a metric.

| theme | verdict |
|---|---|
| `neon` | Best of the four. Crisp cyan rings, convincing outer glow, readable states. Since 0.3 the panel, wells and button faces are dark blue (they were a grey-purple navy before). Weak: pressed vs normal differ mostly by darkness; the hover state of the dark wells turns greyish; disabled keeps a faint cyan tint. |
| `cartoon-outline` | Strong and cohesive (outline, hard shadow, highlight). Weak: the brown wells are heavy next to the cream panel; the disabled button is a dull beige. |
| `flat-modern` | Clean (blue call-to-action button). Weak: the panel border is barely visible on a dark background; the sky-blue focus border is close in hue to the blue buttons. |
| `glass` | Pleasant on a dark background, but there is no real background blur (impossible in a static PNG), the disabled state is only slightly different from normal, and the recessed wells are almost invisible on dark scenes. |

Theme details and every field: `references/forge_themes.md`.

## A custom theme
1. Copy `scripts/forge/themes/_template.json` (it documents every field with `_` comment keys) to your own file.
2. Change the colours (hex strings), `radius`, `border_width`, and optionally `gradient`, `shadow`, `outline`, `glow`, `highlight`.
3. `python scripts/forge/forge_ui.py --theme my-theme.json --kit --out my_kit`. A wrong value stops with a message per problem (exit 1); an unknown key only warns (exit 2 with `--strict`).
4. Look at the contact sheet, then run `verify_kit.py`.

## Composing a screen (the pieces go together like this)
| you want | build it from |
|---|---|
| an item slot with an item in it | `slot-item` as an `ImageButton` (Slice), the item icon as a child `ImageLabel` |
| a window header | `title-plate` (Slice, stretch it wide, keep its height) + a `TextLabel` on top |
| a close or settings button | `icon-button` (Slice) + `icon-close` or `icon-gear` as a child `ImageLabel` |
| a currency bar | `bar-track` + `bar-fill` inside it, `badge-socket` at the left end with `icon-coin` in the middle |
| a call-to-action button | `button` + a `TextLabel` (and maybe `icon-play` or `icon-cart` next to it) |

## Putting an icon on top of a slot or button (Roblox)
Icons are plain fixed-size images: no `SliceCenter`, and no 9-slice at all. Make each icon its own `ImageLabel` and parent it to the slot or button, so it moves, scales and hides with it:
```lua
local slot = script.Parent.Slot                  -- an ImageButton showing neon-slot-item (ScaleType = Slice, SliceCenter from ui_kit.json)
local icon = Instance.new("ImageLabel")
icon.BackgroundTransparency = 1
icon.Image = "rbxassetid://YOUR_COIN_ID"         -- you upload neon-icon-coin.png; nothing is uploaded for you
icon.ScaleType = Enum.ScaleType.Fit              -- Fit, not Slice
icon.AnchorPoint = Vector2.new(0.5, 0.5)
icon.Position = UDim2.fromScale(0.5, 0.5)
icon.Size = UDim2.fromScale(0.6, 0.6)            -- or UDim2.fromOffset(32, 32): the 64 px PNG shrinks well to 32 px
icon.Parent = slot
```
- Set `SliceCenter` / `SliceScale` only on the stretchable pieces. For a 2x kit those pieces carry `SliceScale = 0.5` in `ui_kit.json` (derived, not verified in Studio); the 128 px icons need no SliceScale, just a `Size`.
- Icons ship in the theme colour. To recolour one, use `ImageColor3` (tinting works best on the light cartoon and neon glyphs).
- Keep an icon around 50 to 70 percent of a slot so the corner ticks of `slot-item` stay visible.
- Whether an `ImageLabel` child lets clicks reach the parent `ImageButton` was not checked in Studio.

## Speed
Earlier measurements: a whole 24-asset kit at 1x took about 0.4-0.65 s, at 2x about 1.5-2.6 s; `verify_kit.py` took about 5 s at 1x and about 9 s at 2x, and over a minute at 3x. Measured on the 0.3.0 kit (58 assets, Python 3.13, Windows): forging plus writing took about 0.5-0.6 s at 1x for each theme, forge + `verify_kit.py` together 4.5-7 s at 1x and 8-12 s at 2x.

## Joining the shared wiring step
`forge_to_ui_kit.py` turns `kit_manifest.json` into `ui_kit.json`, in the same shape the image route writes (`source`, `scale`, `pieces[]` with `name`, `file`, `size`, `nine_slice_LTRB`, and `engines` with the Roblox, Unity, Godot, Unreal, CSS and GameMaker values), so `references/engines.md` applies unchanged.
- Filled from the forged kit: names, sizes (checked against each PNG header), 9-slice margins, engine values, plus the extra fields `component`, `state`, `stretch`, `pixel_ratio`.
- `toggle-knob`, `badge-socket` and all icons are fixed size: no `nine_slice_LTRB` and no `engines` block, like an icon in the image route. Icons also carry `kind: "icon"`.
- `title-plate` stretches horizontally only (1 px vertical centre); `icon-button` and `slot-item` stretch both ways.
- `bar-*` and `toggle-track` stretch horizontally only. Their margins are valid 9-slice numbers with a 1 px centre on the vertical axis: stretch them horizontally and keep their height.
- 2x and 3x kits get `engines.roblox_SliceScale = 1 / pixel_ratio`. That is derived, not checked in Studio.
- Left out because a forged kit cannot say it honestly: sheet boxes, detection data, per-piece warnings and text.
- The top-level `scale` is always 1.0 (nothing is resized); the pixel ratio is a separate field.
- `preview_slices.py` (Pillow) reads the margins from this file and should work on it, but that was not run on the machine where this was assembled (no Pillow there).

## Limits
- No text and no fonts, no horizontal gradients, no real blur; the glass theme only imitates translucency.
- Icons are 22 simple geometric glyphs (strokes and flat polygons), not illustrations: no item art, no characters, no per-icon colours (one theme colour plus the theme's glow, outline or highlight). At 32 px they were checked by eye on the contact sheet and by a coverage test, not with real users.
- Code-drawn shapes: rounded rectangles, rings, gradients, shadows and glows. It is not painted art.
- Output is 8-bit PNG with no dithering (dithering would break 9-slice uniformity), so a very smooth gradient can show one-level steps.
- The built-in PNG reader (used by `verify_kit.py` and the slicer) rejects interlaced and 16-bit PNGs.
- Roblox: the `SliceCenter` unit (source-image pixels is the reading that fits the official sample) and `SliceScale = 1 / pixel_ratio` for 2x/3x assets are not verified in Studio. See `references/ROBLOX_FACTS.md`.
- 2x and 3x verification: the repo test suite proves a 2x kit for the cartoon theme (old components) and for neon (the full 0.3 kit). A one-off script run (not part of the suite) forged and verified the full 58-asset 2x kit for all four themes with 0 failures. 3x was not run for the full kit (3x icons were only checked for size and coverage in tests).
- Nothing was opened in Roblox, Unity, Godot, Unreal or a browser with these pieces.
