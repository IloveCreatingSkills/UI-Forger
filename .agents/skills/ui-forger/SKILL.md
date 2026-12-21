---
name: ui-forger
description: Use when making game UI (HUDs, menus, shops, inventories, daily rewards, quests, pause menus, buttons, panels, bars, icons) or store art. Default for Roblox is Route C: a Luau ModuleScript that builds finished, themed, responsive UI from code with no images (4 themes, 8 ready screens, 55 icons), installed into Studio in a few copy-paste steps. Use Route A or B (an image mockup cut into 9-slice PNG pieces, or a code-drawn PNG kit) when the user wants painted image art or another engine (Unity, Godot, Unreal, web). Free tools only.
---

# UI Forger

Version: 0.5.0 (Route C: Luau UI from code, the default for Roblox)

Goal: game UI that looks hand-made. For Roblox the default is Route C: the whole UI is built from code, no images. The image routes (A, B) stay for painted art and other engines.

Why: UI built only from rectangles, strokes and gradients looks plain. Good-looking UI is drawn as images first, kept in one style, then cut into pieces that stretch cleanly (9-slice). This skill does that whole route with free tools. Route A: any image generator, Python + Pillow, and the engine the user already has. Route B (forge mode): no image tool, the kit is drawn by code from a theme, Python standard library only.

What it does NOT do: it makes the look, not the logic. Buttons, shops, inventories and saving still need scripts. Say this to the user at the end, every time.

Project-wide rules may also live in the project's `AGENTS.md`; follow them if present.

## Tooling notes (Codex)
- Run the Python scripts with your shell tool. If Pillow is missing, ask before installing it (forge mode, step 1b, needs only the Python standard library).
- You usually cannot see the user's engine. Wire pieces by writing the code or the exact property values from `ui_kit.json`, tell the user where they go, and ask for a screenshot of the result. Never claim a screen looks right if you have not seen it.
- To look at `_preview.png`, `_stretch_preview.png` or `compare.png`, open the image if you can; if you cannot view images, ask the user to describe or send them, and say which checks you could not do.

## C. Route C: Luau code, no images (the default for Roblox)
Use this unless the user asks for image art or another engine. Do not write UI code of your own: the kit already has finished screens. Four steps:
1. **Pick** the screen: `shop`, `inventory`, `settings`, `hud`, `confirm`, `rewards` (daily), `quests`, `pause`. Pick the theme from the game's style: simulator, tycoon, obby, pets, kids or not told: `cartoon-outline`; sci-fi, shooter, space, tech: `neon`; calm, fantasy, magic, cozy: `glass`; serious, realistic, strategy: `flat-modern`. Ask only if the screen is unclear.
2. **Install**, once per place. If `ReplicatedStorage.UIForgerKit` exists, skip. Else ask the user to right-click ReplicatedStorage in Studio, choose Insert from File and pick `luau/UIForgerKit.rbxmx` (give its full path), then wait; nothing has to be copied. Only if they cannot: read `luau/install/part1.luau` (in this skill's folder) and send its whole text, unchanged, as the `code` of one `execute_luau` call with `datamodel_type` "Edit". Then part 2, part 3 and so on, in order. Each part prints OK; the last prints `UIForgerKit 0.5.0 OK`. If a part says it was not copied exactly, read it again and send it again. No Studio MCP: the user pastes `luau/UIForgerKit.luau` into a ModuleScript named `UIForgerKit` in ReplicatedStorage.
3. **Mount**: read `luau/examples/<screen>.client.luau` and create it with `multi_edit`: `file_path` "game.StarterPlayer.StarterPlayerScripts.<Screen>UI", `className` "LocalScript", one edit with an empty `old_string` and the file text as `new_string`. Change only the `THEME` line and the `data` table to fit the game (item names, prices, rarity, category; `icon` is optional and guessed from the name, all names: `Kit.describe("icons")`).
4. **Check**: `start_stop_play` true; `execute_luau` (`datamodel_type` "Client"): `task.wait(1) game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)`; `screen_capture` (Client) and look at it; `get_console_output`: fix every `UIForgerKit:` warning in the data; `start_stop_play` false. Without Studio, say plainly that you did not see it.
Then tell the user: the look and the widgets work (tabs, buy dialog, equip, toggles, claim); real purchases, saving and giving items need their own server code (the recipe marks the spot). Never save, publish or upload the place. API, phone sizes and limits: `references/luau.md`.

## 0. Ask once, then remember
- **Engine:** Roblox, Unity, Godot, Unreal, web/HTML, or other (name it). Roblox (or no answer) and no request for image art: use Route C (step C) and skip steps 1 to 5.
- **Image tool:** local Stable Diffusion (Forge, A1111, ComfyUI), ChatGPT, Gemini, or any other. Never assume one is connected; if no tool can be called, write the prompt and let the user generate the image. If the user has no image tool at all, offer forge mode (step 1b).
- **Screens needed** and the **target device** (phone first, PC, console).
- A **style reference** if they have one (a screenshot they like, earlier approved art).

## 1. Mockup prompt (any image tool)
Formula: `screen type + layout + palette (2-3 colours) + style + must keep + must avoid`.
- Ask for a **whole screen set at once** (panel, buttons, slots, bars, icons) so everything matches.
- Always: `game UI asset sheet, flat front view, no text, no letters, plain solid white background, elements separated with clear space between them, sharp clean edges`.
- Ask for a **separate asset sheet** as well as the full-screen mockup: the mockup shows the layout, the sheet is what gets cut.
- Text is never in the art. It is added in the engine so it can change and be translated.
- Tool notes and ready prompts: `references/prompts.md`.
- Show the images and **get the user's OK before cutting**. Keep the approved mockup as `mockup.png`; it is the target for step 5.

## 1b. No image tool? Forge the kit with code (Route B)
Pick this when the user has no image generator (or you cannot call one), wants a consistent flat, neon, cartoon or glass kit fast, or wants the same output every run. It is code-drawn, not AI art: no text and no fonts. The 22 icons (close plus minus check arrows star heart shield coin gear lock bolt home cart gift sword crosshair info play) are simple geometric glyphs, not illustrations. Details, theme verdicts and limits: `references/forge.md`.
1. Ask which theme: `neon` (best looking), `cartoon-outline`, `flat-modern`, `glass` (no real blur), or a custom one (`references/forge.md`).
2. `python scripts/forge/forge_ui.py --theme neon --kit --out kit` (58 PNGs: 12 box pieces plus 22 icons; add `--scale 2` for 2x, `--no-icons` or `--classic` for a smaller kit). Plain `python`, not `-I`: the scripts import their sibling files.
3. `python scripts/forge/contact_sheet.py kit --out kit/contact_sheet.png`. **Show the contact sheet and get the user's OK (or another theme) before continuing.**
4. `python scripts/forge/verify_kit.py kit --strict` (slices and stretches every piece; a few seconds at 1x).
5. `python scripts/forge/forge_to_ui_kit.py kit` writes `kit/ui_kit.json`, the same shape step 2 produces. Then go to step 3 (wiring) with that file; skip step 2.
6. Compose with the new pieces: item slot = `slot-item` + an icon on top; header = `title-plate` (stretch wide) + a TextLabel; close button = `icon-button` + `icon-close`; currency bar = `bar-track`/`bar-fill` + `badge-socket` with `icon-coin`. Icons are fixed-size images (no SliceCenter): an ImageLabel, `ScaleType = Fit`, parented to the slot or button (`references/forge.md`).
## 2. Cut into pieces (Route A, Python, Pillow)
Scripts are in `scripts/` next to this file; run them by their full path (the folder this SKILL.md is in, then `scripts/`). Only Pillow is needed (`python -m pip install pillow`, ask before installing). A full run with real outputs is in `references/worked_example.md`.
1. `python scripts/slice_ui.py detect sheet.png --out ui_out` → numbered `_preview.png` and `_detected.json`.
2. Look at the preview. In `_detected.json`, give each piece a clear name (`panel_shop`, `btn_buy`, `btn_buy_pressed`, `slot_empty`, `bar_hp_fill`, `icon_coin`). Set `"slice": true` for anything that stretches (panels, buttons, bars, slots), `false` for icons and logos. Add `"skip": true` for junk.
3. `python scripts/slice_ui.py export sheet.png --spec ui_out/_detected.json --out ui_out --compact`
   - `--scale 0.5` if the art was made at 2x. `--slice-tol 15` (up to 20) if a stretchable piece prints "no stretchable middle found". `--bg #RRGGBB` if the background is not the corner colour. `--hard-edges` for pixel art (keeps edges sharp instead of softening the light fringe).
   - Use PNG, not JPEG: JPEG noise makes the 9-slice corners bigger than needed.
   - Output: transparent PNGs + `ui_kit.json` with 9-slice margins and ready values per engine.
4. `python scripts/preview_slices.py ui_out/ui_kit.json` → `_stretch_preview.png`: every stretchable piece at its own size, wide, tall and big. Look at it before wiring anything.
- If detection merges two pieces, run `detect` again with `--gap 1`, or write the boxes by hand in the spec (`"box": [x, y, w, h]`).
- Check every 9-slice by eye in `_stretch_preview.png`: corners must hold the whole rounded corner and border, in every copy. If wrong, set the margins by hand (`"slice": [l, t, r, b]`) and export again.
- Keep each piece at most 1024 px on its longest side (Roblox downscales anything bigger).

## 3. Wire into the engine
Follow `references/engines.md` for the user's engine, using the `ui_kit.json` from step 2 or step 1b. Short version:
- **Roblox:** ImageLabel/ImageButton, `ScaleType = Slice`, `SliceCenter` from `ui_kit.json`. Uploading images is the user's step.
- **Unity:** Sprite (2D and UI), Sprite Editor border, `Image Type = Sliced`.
- **Godot:** `NinePatchRect` for panels, `StyleBoxTexture` for stretchable buttons, `TextureRect`/`TextureButton` for icons.
- **Unreal:** UMG Brush `Draw As = Box`, margins as 0-1 fractions.
- **Web:** CSS `border-image` with the slice values.
- **Other:** use `nine_slice_LTRB` (pixels from each edge) in that engine's nine-slice field.
Sizes: relative/anchored layout, aspect-ratio locks, safe areas. Test on the smallest target screen.

## 4. Store art (optional)
`python scripts/store_sizes.py art.png --preset roblox --preset steam --out store` crops (never stretches) to common sizes: Roblox, Steam, itch.io, Google Play, App Store, YouTube. Sizes change: tell the user to check the store's own page before uploading. Keep titles and faces near the centre.

## 5. Check against the mockup
1. Get a screenshot of the built screen at the mockup's aspect ratio (user takes it if you can't).
2. `python scripts/compare.py mockup.png screenshot.png --out compare.png`
3. Look at the picture, not just the number. Fix sizes, positions and missing pieces first, colours second. Under 2% clearly-different area is close.
4. Show the user mockup and result side by side before calling it done.

## 6. Polish rules
- One focus per screen: the main action is the biggest and brightest.
- Thumb-sized buttons on phone. Same corner radius, border and 2-3 colours everywhere; colours mean things (green confirm, red danger, gold currency).
- Every button gets a hover and a pressed look (`_pressed` piece or a 0.92 scale squash) and a short sound.
- Animations 0.1-0.3 s, eased, only on events. At most one looping animation on screen.

## 7. Rules
- Name the scripts' limits honestly: 9-slice margins are found automatically only for pieces with a plain, one-colour middle; a gradient, texture or pattern in the middle needs margins set by hand and a check in the stretch preview.
- Never upload, publish or buy anything for the user. List the files and the steps; the user uploads.
- Never overwrite approved art: save new versions with a new name.
- Never install image models, plugins or packages without asking.
- No paid services needed. If the user wants one, it's their choice.
- Route C: never say a screen looks right without a screenshot of it; say plainly when Studio was not connected.

## Done checklist
- [ ] Route C: last install part printed OK, recipe LocalScript added, screenshot checked (or told the user it was not seen), no warnings left
- [ ] Mockup and asset sheet approved by the user, one style, no text in the art (forge mode: contact sheet approved, `verify_kit.py` passed)
- [ ] Pieces named, transparent, 9-slice margins checked by eye, none over 1024 px
- [ ] Wired into the engine, nothing stretches blurry, works on the smallest screen
- [ ] compare.png shown to the user, big differences fixed
- [ ] Told the user plainly: the look is done, buttons and logic still need scripting
