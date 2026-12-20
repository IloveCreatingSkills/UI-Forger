# Worked example: one panel, one button, one icon

A small, complete UI Forger run you can repeat on your own computer. Every file in this folder was made by the commands below.

> [!NOTE]
> The two input images are drawn by `make_example_sheet.py` with Pillow. They stand in for what an image generator would give you, so the example runs without one. Real AI art is noisier; see "Limits" in the main README.

## The flow

`example_mockup.png` (the target) + `example_sheet.png` (the pieces) → `slice_ui.py detect` → name the pieces → `slice_ui.py export` → `preview_slices.py` → wire into an engine → `compare.py`

Run everything from this folder (`examples/simple-panel/`). Only Pillow is needed.

### 1. The two images

```bash
python make_example_sheet.py
```

| Mockup (what the player should see) | Asset sheet (what gets cut) |
|---|---|
| ![mockup](example_mockup.png) | ![sheet](example_sheet.png) |

### 2. Find the pieces

```bash
python ../../skills/ui-forger/scripts/slice_ui.py detect example_sheet.png --out ui_out
```

```text
Found 4 pieces. Look at ui_out/_preview.png, then rename them ...
```

![numbered preview](ui_out/_preview.png)

### 3. Name them

`ui_out/_detected.json` lists the boxes as `piece_01` to `piece_04`. `spec.json` is that file with real names, `"slice": true` for the three pieces that stretch and `false` for the coin:

```json
{"name": "panel_main", "box": [29, 29, 302, 222], "slice": true},
{"name": "btn_buy", "box": [379, 29, 222, 72], "slice": true},
{"name": "btn_buy_pressed", "box": [379, 129, 222, 72], "slice": true},
{"name": "icon_coin", "box": [439, 239, 92, 92], "slice": false}
```

### 4. Cut, find the 9-slice margins, shrink the middles

```bash
python ../../skills/ui-forger/scripts/slice_ui.py export example_sheet.png --spec spec.json --out ui_out --compact
```

```text
panel_main.png               63x63  9-slice [30, 30, 29, 29]
btn_buy.png                  48x49  9-slice [21, 24, 23, 21]
btn_buy_pressed.png          48x46  9-slice [21, 21, 23, 21]
icon_coin.png                92x92
Wrote 4 pieces and ui_out/ui_kit.json
```

The numbers are pixels from the left, top, right and bottom edge that must not stretch. `--compact` cut each stretchable middle down to 4 px, so a 302 x 222 panel became a 63 x 63 file. The button's top margin (24) is bigger than its bottom one (21) because the light strip near the top must not stretch.

`ui_out/ui_kit.json` also has the same margins written for each engine. For `panel_main`:

| Engine | Value |
|---|---|
| Roblox `SliceCenter` | `Rect.new(30, 30, 34, 34)` |
| Unity sprite border, code order L, B, R, T | `[30, 29, 29, 30]` |
| Godot `patch_margin` L, T, R, B | `[30, 30, 29, 29]` |
| Unreal Box margin (0-1) | `[0.4762, 0.4762, 0.4603, 0.4603]` |
| CSS | `border-image: url(FILE) 30 29 29 30 fill / 30px 29px 29px 30px stretch;` |

### 5. Check the stretching before opening an engine

```bash
python ../../skills/ui-forger/scripts/preview_slices.py ui_out/ui_kit.json
```

![stretch preview](ui_out/_stretch_preview.png)

Each piece at its own size, wide, tall and big. The corners and the gold trim look the same in every copy, so the margins are right.

### 6. Build the screen and compare it with the mockup

In a real project you build the screen in your engine (see `references/engines.md`) and take a screenshot. Here `build_screen.py` puts the pieces together with the same 9-slice rule an engine uses, so the check can run anywhere:

```bash
python build_screen.py ui_out built_screen.png
python ../../skills/ui-forger/scripts/compare.py example_mockup.png built_screen.png --out compare.png
```

```text
Saved compare.png. Area that clearly differs: 0.7% of the screen.
```

![compare](compare.png)

The thin red lines in the difference panel are 1 px offsets at the edges: close enough. A missing or misplaced piece shows as a solid red shape.

## Files

| File | Made by |
|---|---|
| `make_example_sheet.py`, `build_screen.py`, `spec.json` | written by hand |
| `example_mockup.png`, `example_sheet.png` | `make_example_sheet.py` |
| `ui_out/_preview.png`, `ui_out/_detected.json` | `slice_ui.py detect` |
| `ui_out/*.png` pieces, `ui_out/ui_kit.json` | `slice_ui.py export` |
| `ui_out/_stretch_preview.png` | `preview_slices.py` |
| `built_screen.png` | `build_screen.py` |
| `compare.png` | `compare.py` |
