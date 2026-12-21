# Changelog

## v0.5.2 (model file and shop progress bar; version number unchanged)

- Shop: optional `progress` draws a bar under the cards.
- README: comparison GIF and the result of one small blind test.
- `luau/UIForgerKit.rbxmx`: insert the kit once with Insert from File instead of sending 7 parts. A small model had skipped the parts and written its screen by hand.

## v0.5.1 (motion, phones and icons; version number unchanged)

- Motion, on by default and off with `animate = false` or the player's reduced-motion setting: cards, rows and slots pop in one after another when a screen opens; claiming a daily reward or a quest plays a short burst (flash, ring and rays, gone after 0.6 s); the screen's main button (rewards Claim, the first ready quest's Claim, pause Resume) pulses gently until it is hovered, pressed or disabled. Nothing keeps running after `Close()` or `Destroy()`.
- Icons: marks drawn on an icon's own fill (lock, home, info, warning, question) turn white on dark fills, so the cartoon pause "Help" icon is no longer a plain dark disc. Rocket and pickaxe redrawn so they read at small sizes. Still 55 icons.
- Rewards: claimed days show only a check (the reward icon hides). Locked (`disabled`) slots show a padlock.
- Phones: on short screens the HUD menu buttons form a row under the coins, clear of the jump button; on a touch screen held upright the hotbar sits above the jump button. Settings slider labels get more room and wrap onto two lines.
- Checked in Studio: self-test 303 of 303 (new motion check); all 8 screens in the 4 themes on a desktop-size view; every screen and theme on a simulated iPhone 17 Pro in landscape (750x381) and portrait (401x778) with a script that looks for cut-off buttons and labels (none left); the check-mark fix in ScreenGuis with Global and Sibling ZIndex; the animations read back in a playtest. New 0.5.0 pictures in `docs/img/luau_*.jpg`. Not blind-tested yet.

## v0.5.0 (Luau kit for one-prompt use by small models)

- Install through the Studio MCP in 7 parts (`skills/ui-forger/luau/install/`, made by `scripts/make_luau_install.py`); each part checks itself, the last loads the module and runs `Kit.selfTest()`.
- Forgiving names and data: theme, screen, data and item keys in any case with common words, items as plain names, prices as text, icons guessed from item names, one warning per unknown key. New `Kit.describe()` and `Kit.selfTest()`.
- New screens: `rewards` (daily rewards), `quests` and `pause`. A recipe LocalScript for each of the 8 screens in `luau/examples/`.
- 27 new icons (55 in all) and about 200 words that map to icons.
- Look: a round icon badge before window titles, theme title fonts (FredokaOne, Michroma, BuilderSans), a soft `UIShadow` behind windows, rarity chips and NEW/HOT ribbons on shop cards, green Buy and Claim buttons, equipped badges, settings rows with icons, HUD bars with icons. Menus dim and blur the game and open with a short pop; `handle.Close()` closes with one.
- Checked in Studio: install through the 7 parts, self-test 302 of 302, three screens looked at. Not blind-tested yet.

## v0.4.1 (Luau kit polish, version number unchanged)

- Inventory: Equip/Drop pinned below a scrolling detail panel with a hairline divider, so nothing is cut on phones; larger item name, darker rarity-tinted icon well.
- Settings: Reset/Done pinned at the bottom (were hidden below the scroll), section headers with an accent bar and better contrast on glass.
- Shop: darker rarity-tinted picture wells, shorter cards on short screens, price turns red when you cannot afford it.
- Windows get a compact mode on short (landscape phone) screens. Confirm dialog text and icon are centred; darker scrim on glass.
- Icons: dark outline pass on item icons so they read on light backgrounds; cart, crystal, armour and shield redrawn. Icon-only buttons draw bigger glyphs. Small text is 14 px in every theme.
- Slots: hover uses a neutral border, selected gets a tinted fill so it is obvious.

## v0.4.0 (Route C: Luau UI from code, the default for Roblox)

One prompt now gives a finished, themed Roblox UI as code, with no image to make or upload.

- **`skills/ui-forger/luau/UIForgerKit.luau`** (new): one `--!strict` ModuleScript. 4 themes matching `forge/themes/*.json`, 5 templates (shop, inventory, settings, hud, confirm) with default content, 14 parts (window, buttons, icon button, slot grid, tabs, progress bar, toggle, slider, stat row, divider, badge, confirm dialog, icon) and 28 shape-built icons. Hover and press tweens, scale sizing and constraints, 44 px touch targets, wide and narrow layouts, safe-area insets, full cleanup. API: `Kit.mount`, `Kit.demo`, `Kit.new`, `Kit.fitScale`.
- **`references/luau.md`** (new): install (by hand or Studio MCP), API, data shapes, screenshot procedure, what was and was not verified, limits. `luau/examples/` has two tiny LocalScripts.
- **SKILL.md** (both copies): new step C at the top, Route C is the default for Roblox unless the user wants image art or another engine. Version 0.4.0. `sync_skills.py` now mirrors `luau/` into the Codex copy.
- **Verification:** looked at all 4 themes x 5 screens in Studio playtests and fixed what was weak (low-contrast text on the cartoon brown wells, flat glass buttons, star, shield, warning and play icons, overlapping HUD glows, landscape-phone inventory layout); inventory, shop and hud also on a simulated phone. State changes were read back from real tween values. Not covered: real devices, gamepad, real mouse or touch events, Luau type analysis.
- **Tests:** new `tests/luau/test_luau_static.py` (22 text-only checks). Forge mode unchanged: 295 run, 0 failures, about 131 s. Four pictures in `docs/img/luau_*.jpg`.
## v0.3.0 (forge mode: icons and richer pieces)

Closes the gaps a blind comparison on a game shop screen found in forge kits: item slots stayed empty, the close button was a bare square, there was no framed title plate, the progress bar had no end socket, and the neon panel looked grey-purple. Everything is still standard library only, deterministic and anti-aliased.

- **22 glyph icons** (`forge_icons.py`, new): close, plus, minus, check, arrow-left/right/up/down, star, heart, shield, coin, gear, lock, bolt, home, cart, gift, sword, crosshair, info, play. Fixed 64x64 PNGs (128 at `--scale 2`, 192 at 3), named `<theme>-icon-<name>.png`, drawn on a 64-unit grid with round-capped strokes and filled polygons, kept inside 8..56 of the grid. Theme treatment: neon glow plus bright core, cartoon dark outline plus hard shadow, glass soft top highlight, flat-modern plain. Colour: new optional theme key `colours.icon`, falling back to `accent`, so every older and custom theme keeps working. They are simple geometric glyphs, not illustrations. `forge_icons.py --sheet` writes a review sheet (64 px icons with 32 px copies).
- **Four new components:** `title-plate` (header banner, stretches horizontally), `icon-button` (square button without a glyph, 4 states), `slot-item` (richer item slot with vignette, bevel and corner ticks; states normal, hover, pressed, selected, disabled) and `badge-socket` (round fixed-size ring that holds a coin icon; normal, disabled). The plain `slot` and every other old component keep their names and files.
- **Raster primitives** in `forge_raster.py`: `ShapeBuilder` (capsules, polylines with round caps and joins, polygons with nonzero or even-odd fill, circles, arcs, anti-aliased by the same supersampling), `mask_union`, `mask_bounds`, `arc_points`.
- **Kit and CLI:** `forge_ui.py --kit` now writes 58 PNGs (was 24). `--no-icons` leaves the icons out, `--classic` writes exactly the 8 original components. `--component icons` selects all icons, `icon-coin` one. New state `selected`. A general `--size WxH` skips icons (they are fixed size). Manifest entries for icons have `kind: "icon"`, `stretch: "none"`, an `ImageLabel` Luau snippet and no insets, no SliceCenter, no slice command.
- **Bridge and verify:** `forge_to_ui_kit.py` puts the new pieces in `ui_kit.json` (icons as fixed-size pieces without `nine_slice_LTRB` and `engines`, plus `kind`). `verify_kit.py` slices and stretch-tests the new stretchable pieces like the old ones (native rebuild must equal the source) and gives each icon a sanity check (manifest size, square, transparent background, not empty, glyph coverage 3-60 %, a nearly opaque pixel). `contact_sheet.py` flows all icons into one block and shows the title plate stretched.
- **Neon colours changed:** the panel, wells and button faces are now dark blue (`panel #0b2150`, `field #06173a`, `surface #17418a`, hover `#2358b5`, pressed `#0e2a5c`, gradient `#1f4f9e` to `#10306a`; before: `#0c0e25`, `#06071a`, `#171a3d`, `#232862`, `#0d0f27`, `#1f2352` to `#121437`). Border, accent, glow and shadow are unchanged. The other three themes are pixel-identical to 0.2.0 for the old components (checked against hashes made with the 0.2.0 code; one test keeps it that way). `cartoon-outline` got `colours.icon = #ffffff`.
- **Docs:** `references/forge.md` and `forge_themes.md` (new components, colour key, icon treatment, composing a screen, how to put an icon on top of a slot or button in Roblox), both `SKILL.md` step 1b, README, `_template.json`.
- **Tests:** 295 unittest tests (219 from 0.2 plus 76 new in `tests/forge/test_forge_v03.py`). Run with `python -m unittest discover -s tests/forge`; run once with Python 3.13 on Windows: 295 run, 0 failures, 0 errors, about 110 s.
- **Changes to old tests** (consequences of the new default kit and wording, no check was weakened): `test_forge_ui.py` counts now come from the component table (`KIT_N`, 58 assets, 59 files) instead of the literals 24 and 25 in five places; the help-text assertion now expects "NOT in forge mode: no text and no fonts" instead of the old "no icon rendering" sentence; `forge_icons` joined the allowed local imports; the native-rebuild loop skips icons (they are never sliced; `verify_kit` checks them differently).
- **Not verified:** nothing was opened in Roblox Studio or any other engine, so icon placement over an `ImageButton`, `SliceScale` for 2x pieces and click pass-through are untested there. Icons were judged by eye at 64 and 32 px and by coverage tests, not with users. 3x was not run for a full kit. The Pillow route and Codex were not run.

## v0.2.0 (forge mode)

Adds Route B: draw the UI kit with code when there is no image tool. The existing image route (Route A, Pillow) is unchanged.

- **Forge mode:** `skills/ui-forger/scripts/forge/` holds a standard-library-only toolkit: `forge_ui.py` draws 8 components in up to 5 states (24 PNGs plus `kit_manifest.json`) from a theme file; `verify_kit.py` slices, stretches and compares every piece; `contact_sheet.py` draws a preview; `png_io.py`, `slice_ui.py`, `compare.py` and `store_sizes.py` are its stdlib versions of the slice, compare and size tools (kept in that folder so they do not clash with the Pillow scripts). Four themes ship in `scripts/forge/themes/` (`flat-modern`, `neon`, `cartoon-outline`, `glass`) with `_template.json` for your own. No text and no icons are drawn in this version.
- **Bridge:** `forge_to_ui_kit.py` turns `kit_manifest.json` into `ui_kit.json` in the same shape `slice_ui.py export` writes, so `references/engines.md` serves both routes. Extra fields (`component`, `state`, `stretch`, `pixel_ratio`, and `roblox_SliceScale` for 2x+ kits) are additive; fixed-size pieces get no 9-slice, like icons.
- **Tests:** 219 unittest tests in `tests/forge/` (204 from the forge toolkit plus 15 for the bridge); run with `python -m unittest discover -s tests/forge`. Standard library only. Run once with Python 3.13 on Windows: 0 failures, 0 errors.
- **Changes made while moving the toolkit in:** `forge_theme.themes_dir()` now looks for `themes/` next to the script; the tests find the scripts under `skills/ui-forger/scripts/forge/`; messages that pointed at `ROBLOX_FACTS.md` now point to `references/ROBLOX_FACTS.md`. The compare tool has a `--halo-mode mean|nearest` option (default `mean`, unchanged behaviour); `verify_kit.py` uses `nearest`.
- **Docs:** `SKILL.md` step 1b (both copies), `references/forge.md`, `references/forge_themes.md`, `references/ROBLOX_FACTS.md`, `examples/forge-neon/`, a rewritten README with the two routes and a stricter Limits section.
- **sync_skills.py:** now mirrors subfolders of `references/` and `scripts/` (recursively) into the Codex copy and skips `__pycache__` and `*.pyc`; `--check` behaves as before.
- Version 0.2.0 in `plugin.json` and both `SKILL.md` files.
- Not verified: the Pillow smoke test was not run for this version (no Pillow on the machine used); no engine, Roblox Studio or Codex run. See the README Limits section.

## v0.1.0 (first public version)

First public version of the ui-forger skill for Claude Code and Codex: mockup and asset-sheet prompts, `slice_ui.py` (find pieces, cut transparent PNGs, find 9-slice margins, write values for each engine), `compare.py`, `store_sizes.py`, and wiring notes for Roblox, Unity, Godot, Unreal, the web and other engines.

Fixes and additions found while testing the scripts before release:

1. **Transparent sheets kept their outlines.** A sheet that was already transparent was flood-filled again from its corner colour, which removed pure black outlines touching the transparent area. Transparent sheets now keep their own alpha.
2. **No more white halo.** Soft edges blended with the white background used to stay as a light fringe around every piece. The 2 px edge band is now un-mixed from the background colour (`--hard-edges` turns this off for pixel art).
3. **9-slice on noisy art.** The default colour tolerance for the 9-slice search went from 6 to 10, so light noise in a flat middle no longer hides it. A piece where no middle is found now prints a note instead of failing silently.
4. **Detection on big sheets.** The padding used to refine each box now grows with the downscale factor, so edges of pieces on large sheets are not cut off.
5. **compare.py on identical images.** Two identical images reported about 0.2% difference because of a one-pixel crop. Same-shape images are now only scaled, and a screenshot with another shape prints a note before it is cropped.
6. **store_sizes.py.** The "will be upscaled" note now also appears when only the crop needs scaling up (for example a very wide image for a 16:9 thumbnail). App Store icons are flattened onto white, because the App Store does not accept transparent icons; `--bg` flattens every output. YouTube outputs over 2 MB print a note.
7. **Unity border order.** `references/engines.md` now says to fill the Sprite Editor fields by their labels (L, T, R, B) and keeps the L, B, R, T order only for code (`Sprite.border`).

Added: `preview_slices.py` (shows each stretchable piece at several sizes before you open an engine), the worked example in `examples/simple-panel/`, `tests/smoke_test.py`, `scripts/sync_skills.py`, the Codex copy in `.agents/skills/ui-forger/`, `AGENTS.md`, `CONTRIBUTING.md` and issue and pull request templates.
