# Changelog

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
