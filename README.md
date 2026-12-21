<div align="center">

<img src="assets/social_preview.png" alt="UI Forger: an anvil with a glowing UI plate next to the name. Forge, slice and verify game UI. Code or images, no tools to buy." width="720">

**A Claude Code and Codex skill that makes game-ready UI pieces with 9-slice, for any engine: from an image mockup, or drawn with code when you have no image tool.** ✂️

![Claude Code](https://img.shields.io/badge/Claude%20Code-supported-D97757)
![Codex](https://img.shields.io/badge/Codex-untested-lightgrey)
![Python](https://img.shields.io/badge/Python%203-forge%20mode%3A%20stdlib%20only-3776AB)

**318 automated tests (295 for forge mode, 23 static checks for Route C; Python unittest, standard library only). Route C was checked by Studio screenshots, not unit tests; see [Limits](#-limits-and-honesty).**
Run them: `python -m unittest discover -s tests/forge`

<p align="center">
  <img src="docs/img/haiku_compare.gif" alt="The same shop screen prompt given to Claude Haiku twice: without the skill the items are single letters in circles; with UI Forger they have drawn icons, rarity colours and a progress bar" width="820">
</p>

<sub>Same prompt, Claude Haiku at low effort, one run each, in Roblox Studio. With the skill, the kit was already in the place, and its shop got a progress bar after an earlier run on this same screen lacked one. <a href="#-route-c-luau-code-no-images-default-for-roblox">How it was judged</a>.</sub>

<p align="center">
  <img src="examples/simple-panel/ui_out/_stretch_preview.png" alt="A panel and two buttons cut by UI Forger, each shown at its own size, wide, tall and big, with sharp corners at every size" width="640">
</p>

<sub>Route A: pieces cut from the example sheet in <a href="examples/simple-panel/">examples/simple-panel</a>, stretched with their 9-slice margins.</sub>

</div>

## 📑 Contents

[Two routes](#-two-routes) · [What is this](#-what-is-this) · [Why](#-why-ai-made-ui-looks-flat) · [How it works](#%EF%B8%8F-how-it-works) · [What you get](#%EF%B8%8F-what-you-get) · [Quick start](#-quick-start) · [Examples](#%EF%B8%8F-examples) · [Limits](#-limits-and-honesty) · [FAQ](#-faq) · [Contributing](#-contributing) · [License](#-license)

## 🧩 Route C: Luau code, no images (default for Roblox)

For Roblox, start here. `skills/ui-forger/luau/UIForgerKit.luau` is one `--!strict` ModuleScript that builds finished UI from Frames, rounded corners, strokes and gradients. No image is made, uploaded or needed, so one prompt can give a working screen.

- 4 themes (`neon`, `cartoon-outline`, `glass`, `flat-modern`, same palettes as Route B), 8 ready screens (`shop`, `inventory`, `settings`, `hud`, `confirm`, `rewards`, `quests`, `pause`) with default content, 55 shape-built icons and about 200 words that map to them.
- Parts with hover/press tweens: window, buttons (primary, secondary, danger), icon button, item slot grid, tabs, progress bar, toggle, slider, stat row, divider, badge, confirm dialog.
- Scale sizing, size constraints, 44 px touch targets, a wide and a narrow layout, safe-area insets, `destroy()` cleanup.
- Aimed at small models: forgiving names and data (any case, common words, items as plain names, prices as text, icons guessed from item names, one warning per unknown key), `Kit.describe()`, `Kit.selfTest()`, a recipe per screen in `luau/examples/`, a model file you insert once in Studio (`luau/UIForgerKit.rbxmx`, Insert from File), and as a fallback a 7-part install through the Studio MCP (`luau/install/`) where each part checks itself. In one early run a small model skipped the 7-part install and wrote the screen by hand, which is why the model file exists.
- Motion on by default: menus open with a short pop and dim and blur the game behind them, cards and rows pop in one after another, a claimed reward bursts, and the screen's main button pulses gently until it is used. `animate = false` or the player's reduced-motion setting turns it all off.

```lua
local Kit = require(game.ReplicatedStorage.UIForgerKit)
Kit.mount(playerGui, { theme = "neon", screen = "shop", data = { coins = 900 } })
```

Pictures of 0.5.0 from the Studio edit view (no Roblox top bar): [cartoon inventory](docs/img/luau_cartoon_inventory.jpg), [neon shop](docs/img/luau_neon_shop.jpg), [glass inventory](docs/img/luau_glass_inventory.jpg), [neon inventory on a simulated phone](docs/img/luau_neon_inventory_phone.jpg). Full API, data shapes and the screenshot procedure: [references/luau.md](skills/ui-forger/references/luau.md). Routes A and B below are for painted image art and other engines.

**One small blind test.** On the shop screen at the top of this page, six Claude Sonnet judges saw the two screenshots without being told which was which, three with each one first. All six preferred the screen made with the skill (mean 3.0 against 2.1 out of 5). This is one pair of pictures, one run each and judges from one model family: one comparison, not proof. Only the pictures were judged, not behaviour or installing, and the judges' shared complaint was the large empty area around the three cards. Version 0.5.0 was installed in Studio and passes its self-test (303 of 303 checks).
## 🛣️ Two routes

| | Route A: image from a generator | Route B: forge with code (no image tool) |
|---|---|---|
| You need | Any image generator, Python + Pillow | Python 3 only (standard library, no installs) |
| Art comes from | An AI image you approve | A theme file: `flat-modern`, `neon`, `cartoon-outline`, `glass`, or your own |
| Look | Whatever the image model paints | Clean code-drawn shapes: rounded rectangles, rings, gradients, shadows, glow. Not AI art |
| Same output every run | No | Yes (same theme and options give the same files) |
| Text and icons | Not in the art (added in the engine) | No text, no fonts. 22 simple geometric glyph icons (not illustrations) as separate images |
| Both end in | `ui_kit.json` with 9-slice margins and engine values, then the same wiring step | the same `ui_kit.json` |

## 🤔 What is this

A skill (version 0.5.0, see [docs/CHANGELOG.md](docs/CHANGELOG.md)) that makes your agent build game UI from pieces that stretch cleanly instead of plain rectangles. Route A starts from an image mockup: a script cuts the art into transparent PNG pieces and finds the 9-slice margins. Route B (forge mode) needs no image at all: a script draws a whole kit from a theme file: 12 components in up to 6 states (button, panel, bars, toggles, slots, input field, plus the 0.3 title plate, icon button, item slot and coin socket) and 22 glyph icons. Either way you end with `ui_kit.json`, which holds ready values for Roblox, Unity, Godot, Unreal, CSS and other engines. Free tools only.

It makes the **look**, not the logic: buttons and menus still need scripting.

## 🧱 Why AI-made UI looks flat

Ask an AI to "make a shop menu" and you usually get rectangles, a gradient and a border, because that is what code alone can draw. Good game UI is drawn as images first, kept in one style, then cut into pieces whose corners stay sharp when they stretch. Doing that by hand takes hours; UI Forger does the cutting and measuring for you. When you have no image tool, forge mode gives you a consistent, honest, code-drawn kit instead (see its limits below).

## ⚙️ How it works

```mermaid
flowchart TD
    S["Start: which route?"] --> Q{"Image tool available?"}
    Q -->|"yes: Route A"| A1["Mockup + asset sheet from an image generator"]
    A1 --> A2["slice_ui.py: detect, name, export PNGs + 9-slice"]
    A2 --> J["ui_kit.json"]
    Q -->|"no: Route B"| B1["forge_ui.py: draw the kit from a theme"]
    B1 --> B2["contact_sheet.py: you approve the look"]
    B2 --> B3["verify_kit.py + forge_to_ui_kit.py"]
    B3 --> J
    J --> P["preview_slices.py (Route A, Pillow)"]
    J --> W["Wire into the engine (references/engines.md)"]
    P --> W
    W --> C["compare with the mockup (Route A)"]
    C -->|"big differences"| W
```

**Route A (image):**
1. **Mockup first:** the agent writes prompts for the image tool you already use (local Stable Diffusion, ChatGPT, Gemini...): one full-screen mockup and one asset sheet in the same style, no text in the art. You approve them.
2. **Cut it up:** `slice_ui.py` removes the background, finds every piece, softens the edge fringe and exports clean transparent PNGs.
3. **9-slice:** it finds the stretchable middle of each panel and button, shrinks it to a few pixels, and writes the margins for each engine.
4. **Check the stretch:** `preview_slices.py` shows every piece at several sizes, so a wrong corner shows up before you open an engine.

**Route B (forge):**
1. **Pick a theme** and run `forge_ui.py --kit`: 58 PNGs (12 components in their states, 22 icons) and `kit_manifest.json`. `--no-icons` and `--classic` make smaller kits.
2. **Look at the contact sheet** from `contact_sheet.py` and approve it, or pick another theme.
3. **Verify:** `verify_kit.py` slices and stretches every piece and checks corners, uniformity and edge fringes.
4. **Convert:** `forge_to_ui_kit.py` writes `ui_kit.json` in the same shape Route A writes.

**Both routes:**
5. **Wire it in:** Roblox `SliceCenter`, Unity sprite borders, Godot `NinePatchRect`, Unreal `Box` brushes, CSS `border-image`, or any engine's nine-slice.
6. **Compare (Route A):** `compare.py` puts the mockup and a screenshot of the built screen side by side with a difference map.
7. **Store art too (optional):** `store_sizes.py` crops thumbnails and icons to Roblox, Steam, itch.io, Google Play, App Store and YouTube sizes.

## 🗂️ What you get

| Path | Purpose |
|---|---|
| `skills/ui-forger/` | The skill for Claude Code (source of truth): `SKILL.md`, `references/`, `scripts/` |
| `.agents/skills/ui-forger/` | The same skill for Codex |
| `AGENTS.md` | Short project guidance for Codex |
| `skills/ui-forger/scripts/` | Route A (Pillow): `slice_ui.py`, `preview_slices.py`, `compare.py`, `store_sizes.py` |
| `skills/ui-forger/scripts/forge/` | Route B (standard library only): `forge_ui.py` (draws the kit), `forge_icons.py` (the 22 glyph icons), `forge_to_ui_kit.py` (bridge to `ui_kit.json`), `verify_kit.py`, `contact_sheet.py`, and their helpers (`forge_raster.py`, `forge_theme.py`, `png_io.py`, `slice_ui.py`, `compare.py`, `store_sizes.py`) |
| `skills/ui-forger/scripts/forge/themes/` | The four themes and `_template.json` for your own |
| `skills/ui-forger/references/` | `engines.md` (wiring per engine), `prompts.md` (image prompts), `worked_example.md`, `forge.md` (forge mode), `forge_themes.md` (theme format), `ROBLOX_FACTS.md` (what is verified and what is not) |
| `examples/simple-panel/` | Route A: a complete run with every input and output file |
| `examples/forge-neon/` | Route B: a forged neon kit with its manifest, `ui_kit.json` and contact sheet |
| `tests/forge/` | 295 unittest tests for forge mode (standard library only) |
| `tests/smoke_test.py` | Checks the Pillow scripts on generated test sheets (needs Pillow) |
| `scripts/sync_skills.py` | Keeps the Claude Code and Codex copies identical |
| `.claude-plugin/` | Plugin and marketplace files for Claude Code |
| `docs/CHANGELOG.md` | What changed in each version |

## 🚀 Quick start

Route B needs only Python 3 (standard library, no installs). It is written to parse as Python 3.8 (checked by a syntax-only parse) but was run only with Python 3.13; its test suite needs Python 3.10 or newer.
Route A needs Python 3 with Pillow:

```bash
python -m pip install pillow
```

### 🟠 Claude Code, as a plugin

```text
/plugin marketplace add IloveCreatingSkills/UI-Forger
/plugin install ui-forger@ui-forger
```

### 🟠 Claude Code, by copying the skill

```bash
git clone https://github.com/IloveCreatingSkills/UI-Forger.git
```

PowerShell (Windows):
```powershell
New-Item -ItemType Directory -Force "$HOME\.claude\skills" | Out-Null
Copy-Item -Recurse UI-Forger\skills\ui-forger "$HOME\.claude\skills\"
```
bash (macOS/Linux/Git Bash):
```bash
mkdir -p ~/.claude/skills
cp -r UI-Forger/skills/ui-forger ~/.claude/skills/
```
For one project only, copy into `<project>/.claude/skills/ui-forger/`. Then restart Claude Code and ask:

```text
Make a shop screen for my game with UI Forger. Engine: Godot. Style: cartoon, blue and gold.
```

Or drop in a screenshot you like:

```text
Make my inventory look like this, with UI Forger, for Roblox.
```

Or, with no image tool:

```text
Forge a neon UI kit with UI Forger for my Roblox game. I have no image generator.
```

### ⚪ Codex (untested)

PowerShell (Windows):
```powershell
New-Item -ItemType Directory -Force "$HOME\.agents\skills" | Out-Null
Copy-Item -Recurse UI-Forger\.agents\skills\ui-forger "$HOME\.agents\skills\"
```
bash (macOS/Linux/Git Bash):
```bash
mkdir -p ~/.agents/skills
cp -r UI-Forger/.agents/skills/ui-forger ~/.agents/skills/
```
Optional: copy [AGENTS.md](AGENTS.md) into your project root. Then restart Codex and ask:

```text
$ui-forger make a pause menu for my Unity game, dark fantasy style
```

### 🐍 The scripts on their own

Route A (needs Pillow):
```bash
python skills/ui-forger/scripts/slice_ui.py detect sheet.png --out ui_out
python skills/ui-forger/scripts/slice_ui.py export sheet.png --spec ui_out/_detected.json --out ui_out --compact
python skills/ui-forger/scripts/preview_slices.py ui_out/ui_kit.json
python skills/ui-forger/scripts/compare.py mockup.png screenshot.png --out compare.png
python skills/ui-forger/scripts/store_sizes.py art.png --preset roblox --preset steam --out store
```

Route B (standard library only):
```bash
python skills/ui-forger/scripts/forge/forge_ui.py --theme neon --kit --out kit
python skills/ui-forger/scripts/forge/contact_sheet.py kit --out kit/contact_sheet.png
python skills/ui-forger/scripts/forge/verify_kit.py kit --strict
python skills/ui-forger/scripts/forge/forge_to_ui_kit.py kit
```

Every script prints its options with `--help`. Run the forge scripts with plain `python` (not `python -I`): they import their sibling files.

The tests:
```bash
python -m unittest discover -s tests/forge
```

## 🖼️ Examples

### Route A: from an image

[examples/simple-panel](examples/simple-panel/) is a full run you can repeat: a mockup and an asset sheet (drawn by a script, standing in for image-generator art) → numbered pieces → named spec → cut PNGs with 9-slice → stretch preview → a built screen compared with the mockup.

| Numbered pieces | Mockup vs. built screen |
|---|---|
| ![numbered preview](examples/simple-panel/ui_out/_preview.png) | ![compare](examples/simple-panel/compare.png) |

The panel's margins came out as `[30, 30, 29, 29]`, which `ui_kit.json` also gives as Roblox `Rect.new(30, 30, 34, 34)`, Godot `patch_margin` and a CSS `border-image` line.

### Route B: forged with code

[examples/forge-neon](examples/forge-neon/) holds a neon kit made with `forge_ui.py --theme neon --kit` (58 PNGs at 1x, about 300 KB for the whole folder), its `kit_manifest.json`, the `ui_kit.json` written by `forge_to_ui_kit.py` (58 pieces, 32 with 9-slice margins, the 22 icons and 4 other fixed pieces without), and a contact sheet. `verify_kit.py --strict` on it reported 58 of 58 assets passing (rebuilding each stretchable piece from its 9-slice gave zero difference; each icon passed the size, alpha and coverage check).

<p align="center">
  <img src="docs/img/kit_neon.png" alt="Contact sheet of the forged neon kit at 2x on a dark checkerboard: dark blue buttons in four states with cyan neon outlines, a panel, bar tracks and fills, toggle switches and knobs, slots and input fields, a title plate, icon buttons, item slots with corner ticks, a round coin socket, 22 glyph icons, then a few pieces stretched to other sizes. No text." width="480">
</p>

<sub>The neon theme at 2x (the committed example is the 1x kit). There is no text: it is added in the engine. Neon colours changed in 0.3 (dark blue instead of grey-purple navy).</sub>

The 22 icons are simple geometric glyphs drawn from strokes and polygons, not illustrations. This is the neon set at 64 px with a 32 px copy under each one:

<p align="center">
  <img src="docs/img/icons_neon.png" alt="The 22 neon glyph icons (close, plus, minus, check, four arrows, star, heart, shield, coin, gear, lock, bolt, home, cart, gift, sword, crosshair, info, play) at 64 px, each with a 32 px copy below" width="480">
</p>

Compose a screen from the pieces: an item slot is `slot-item` with an icon image on top, a header is `title-plate` plus a text label, a close button is `icon-button` plus `icon-close`, a currency bar is `bar-track` + `bar-fill` + `badge-socket` holding `icon-coin`. How to place an icon in Roblox (an `ImageLabel` over the `ImageButton`, fixed size, no `SliceCenter`) is in [forge.md](skills/ui-forger/references/forge.md).

The four themes: `neon` looks best; `cartoon-outline` is strong but its brown wells are heavy; `flat-modern` is clean but its panel edge is weak on dark backgrounds; `glass` has no real blur and its disabled state and recessed wells are hard to tell apart. More in [forge.md](skills/ui-forger/references/forge.md).

## 🔍 Limits and honesty

> [!NOTE]
> This is an early version (v0.5.0). Here is exactly what was and was not tested.

**Tested:**
- **Route C: 23 static tests** (python -I -B -m unittest discover -s tests/luau, 23 run, 0 failures, under 1 s on Windows). **Forge mode (Route B): 295 automated tests** (Python `unittest`, standard library only), run with Python 3.13 on Windows: 295 run, 0 failures, 0 errors, about 110 s (the first 219 are the 0.2 tests, 76 are new for 0.3). Command: `python -m unittest discover -s tests/forge`. They cover the PNG reader and writer, the slicer, the compare tool, the four themes, every component in every state, the 22 icons (all four themes, scale 1 and 2, a shrunk-to-32-px coverage check), the four new components, the neon palette, the bridge to `ui_kit.json`, the icon check in `verify_kit.py`, and the command-line tools started as real processes. One test pins the pixels of the 8 original components in the flat-modern, cartoon-outline and glass themes to their 0.2.0 values (neon is excluded because its colours changed).
- All four shipped themes, every component and state at 1x (58 assets), pass slice + stretch + compare checks in that suite, and the icons pass their sanity check. The committed `examples/forge-neon` kit also passes `verify_kit.py --strict` (58 of 58).
- Forge output is deterministic: two runs of the same kit hash identically (tested for the glass theme at 2x).

**Not tested yet:**
- **The Pillow route (Route A) in this version.** Its smoke test (`tests/smoke_test.py`) was NOT run on the machine used to merge the two routes, because that machine has no Pillow. Route A was last reported working in v0.1 (on Linux with Pillow); that was not repeated for v0.2.
- **Engines.** No engine (Roblox, Unity, Godot, Unreal, the web) was opened with these pieces. The wiring steps in `references/engines.md` are written from each engine's documentation.
- **Roblox Studio.** The `SliceCenter` units, the edge handling, and `SliceScale = 1 / pixel_ratio` for 2x and 3x assets are not verified in Studio. See `skills/ui-forger/references/ROBLOX_FACTS.md`.
- **2x and 3x forged kits.** The suite proves a 2x kit for the cartoon theme (old components) and for neon (the full 0.3 kit). A one-off script run, not part of the suite, verified the full 58-asset 2x kit of all four themes with 0 failures. 3x was not run for a full kit.
- **Icons in an engine and by people.** The icons were checked by eye on rendered sheets at 64 px and 32 px and by coverage tests; nobody has tried them in a real game. The sword and the check inside the shield are the smallest details and the least clear at 32 px. An `ImageLabel` icon over an `ImageButton` was not tried in Roblox Studio, so whether the click still reaches the button is unconfirmed.
- **Codex.** The `.agents/skills` copy and `AGENTS.md` have not been run in Codex.
- **Linux and macOS for forge mode.** It was run on Windows only. The code uses only the standard library, but that is not a test.
- **Python versions.** Forge mode was run only with Python 3.13 (the scripts parse as Python 3.8 syntax, which is not a run).
- **Real image-generator art** with Route A. The test sheets are drawn by scripts. Real AI sheets are messier: pieces can touch, shadows can join them, backgrounds are not always flat.

**Known limits of Route C (Luau):**
- 0.4.x was checked by looking at Studio screenshots (4 themes x 5 screens on a desktop-size view, three screens on a simulated phone) and by reading tween values back in a playtest, not by unit tests. 0.5.0 was installed through the 7 parts and passes its self-test in Studio; all 8 screens were looked at in the 4 themes on a desktop-size view, every screen and theme was checked by script for cut-off buttons and labels on a simulated iPhone in portrait and landscape, and the animations were read back in a playtest. One small blind test of the shop screen is described under [Route C](#-route-c-luau-code-no-images-default-for-roblox). The 23 tests in `tests/luau` only read the files: strict header, no deprecated calls, themes and screens named in the docs exist, versions and mirrors match.
- Not tested: real devices, gamepad navigation, real mouse or touch events (the tools cannot send them), older Studio versions. Luau type checking (`--!strict` analysis) was not run.
- It is shapes and gradients, not painted art; icons are simple; glass has no real blur. It makes the look and widget states, not game logic.
**Known limits of forge mode:**
- Forged kits contain no text and no fonts. Icons are simple geometric glyphs (strokes and flat polygons), not illustrations: no item art, no characters, one theme colour per icon.
- The glass theme has no real background blur (impossible in a static PNG); its disabled state and wells are hard to tell apart.
- The built-in PNG reader does not support interlaced or 16-bit PNGs.
- It draws rounded shapes, rings, gradients, shadows and glows. It is code-drawn, not painted or AI art.
- 8-bit output with no dithering: a very smooth gradient can show one-level steps.

**Known limits of Route A:**
- Automatic 9-slice works only for pieces with a plain, one-colour middle. A gradient, texture or pattern in the middle needs margins set by hand (`"slice": [l, t, r, b]` in the spec).
- Use PNG sheets. JPEG noise makes the corners bigger than needed (still correct, just less stretchy).
- The background must be one colour at the corners (or already transparent). Pieces that touch each other are found as one piece; split them by hand in the spec.
- Edge softening assumes the art was drawn over the background colour. Use `--hard-edges` for pixel art.
- The image prompts in `references/prompts.md` are starting points; results depend on your model.

**Both routes:** it makes the look, not the logic. It does not upload anything to an engine or a store.

## ❓ FAQ

**Do I need a paid image tool?** No. Any image generator works, including free local Stable Diffusion, and forge mode needs no image tool at all.

**Which route should I use?** If you have an image tool and want painted, illustrated art: Route A. If you have none, or want a clean, repeatable kit fast: Route B. You can also forge a kit first and replace pieces later.

**Does forge mode make AI art?** No. It draws shapes with code from a theme file. It is consistent and repeatable, and it is plainer than good painted art.

**Does it connect to my engine?** No. It writes the values and the wiring steps; you (or your agent's own engine tools) put them in.

**Will it upload or publish anything?** No. The skill's rules say never upload, publish or buy anything for you, and never overwrite approved art.

**Does it work with Codex?** There is a Codex copy in `.agents/skills`, but it has not been tested.

**Why is my piece printed with "no stretchable middle found"?** (Route A) Its middle is not one flat colour. Try `--slice-tol 15`, or set the margins by hand and check them with `preview_slices.py`.

## 🤝 Contributing

**Missing an icon?** [Open an icon request](../../issues/new?template=icon_request.md) and say what it is for.

Issues and pull requests are welcome, especially results from real image-generator sheets and from wiring the pieces into an engine. See [CONTRIBUTING.md](CONTRIBUTING.md) and the templates in `.github/`.

## 📄 License

MIT, see [LICENSE](LICENSE). Made by **IloveCreatingSkills**. Repo: github.com/IloveCreatingSkills/UI-Forger.

UI Forger is an independent project. It is not affiliated with or endorsed by the makers of Stable Diffusion, Roblox, Unity, Godot, Unreal, Claude Code, Codex, ChatGPT or Gemini.
