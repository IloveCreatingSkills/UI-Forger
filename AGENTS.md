# AGENTS.md (UI Forger guidance)

Copy this file into your game project root, or merge it into your existing AGENTS.md. Codex reads AGENTS.md files from the project root down to the working directory, so keep it short.

## Making game UI (menus, shops, HUDs, buttons, panels, icons)

When asked to make or restyle game UI, use the `ui-forger` skill if it is installed. If it is not installed, follow these rules:

0. Roblox (the default) and the user did not ask for image art: use Route C. Copy `skills/ui-forger/luau/UIForgerKit.luau` into the game as a ModuleScript, mount a template with `Kit.mount(playerGui, {theme=..., screen=..., data=...})`, check by screenshot if Studio is connected, never upload. See `skills/ui-forger/references/luau.md`. The steps below are for image art and other engines.
1. Ask once for the engine, the image tool the user has, the screens and the target device. Remember the answers.
2. Make the art as images first: one full-screen mockup and one asset sheet in the same style, no text in the art, plain white background, pieces spaced apart. Get the user's OK before cutting.
3. Cut the sheet into transparent PNGs with 9-slice margins (the `ui-forger` scripts do this with Python and Pillow). Panels, buttons, bars and slots stretch with 9-slice; icons and logos do not.
4. Check every stretchable piece at several sizes before wiring it: corners and borders must look the same at every size.
5. Wire the pieces with the engine's own 9-slice: Roblox `ScaleType = Slice` + `SliceCenter`, Unity `Image Type = Sliced` + sprite border, Godot `NinePatchRect` / `StyleBoxTexture`, Unreal Brush `Draw As = Box`, CSS `border-image`.
6. Compare a screenshot of the built screen with the mockup, side by side. Fix sizes and positions first, colours second. Never say it matches if you have not seen the screenshot.
7. Never upload, publish or buy anything for the user, never overwrite approved art (save a new version), and never install packages or models without asking.
8. Tell the user at the end: the look is done; buttons and logic still need scripting.

No image tool? Forge mode draws the kit with code (standard library only; no text, 22 simple glyph icons and a few richer pieces: item slot, title plate, icon button, coin socket): `scripts/forge/forge_ui.py`, then `contact_sheet.py` (show it and get an OK), `verify_kit.py`, `forge_to_ui_kit.py`, then wire as in step 5. Contributors: run `python -m unittest discover -s tests/forge` and `python scripts/sync_skills.py` before a change.

Details: see `.agents/skills/ui-forger/SKILL.md` and its `references/` folder.
