# Route C: Luau UI (code, no images)

`luau/UIForgerKit.luau` is one `--!strict` ModuleScript. It builds finished Roblox UI from Frames, UICorner, UIStroke, UIGradient and TextLabels. No image is made, uploaded or needed. Use it unless the user asks for painted image art or a non-Roblox engine.

## Install
1. Through the Studio MCP: read `luau/install/part1.luau` and send its whole text, unchanged, as the `code` of one `execute_luau` call (`datamodel_type` "Edit"); then part 2, part 3 and so on, in order (7 parts, each under 30,000 characters). Each part checks that it arrived intact and answers OK; the last loads the module, runs `Kit.selfTest()` and answers `UIForgerKit 0.5.0 OK`. After editing the module run `python scripts/make_luau_install.py` (`--check` says whether the parts are stale).
2. By hand: Insert > ModuleScript named `UIForgerKit` in `ReplicatedStorage`, then paste `luau/UIForgerKit.luau`.
3. Require it from a LocalScript: `local Kit = require(game.ReplicatedStorage.UIForgerKit)`. Tiny examples: `luau/examples/`.

## One-prompt use
```lua
local handle = Kit.mount(playerGui, { theme = "neon", screen = "shop", data = { coins = 900 } })
-- handle.Close() plays a short close pop; handle.Destroy() removes it at once
Kit.demo("inventory", "glass")   -- default content, themed backdrop, local PlayerGui
```
`mount(parent, opts)`: `parent` is a PlayerGui (makes a ScreenGui with `ResetOnSpawn=false`, `ScreenInsets=CoreUISafeInsets`) or any GuiObject (makes a clipped Frame, good for tests at set sizes). Options: `theme` (name or table), `screen`, `data`, `backdrop` (bool), `dim` and `blur` (a menu in a PlayerGui darkens and blurs the game behind it; default on), `animate` (default on: open and close pop; cards, rows and slots pop in one after another; claiming a reward or a quest plays a short burst; the screen's main button, i.e. rewards Claim, the first ready quest's Claim or pause Resume, pulses gently until it is hovered, pressed or disabled. `animate = false` or the player's reduced-motion setting turns all of it off; nothing keeps running after Close or Destroy), `displayOrder`, `name`. Returns `{Gui, Stage, UI, Screen, Theme, Widgets, Close, Destroy}`.

Forgiving input for small models: theme, screen and key names work in any case and with common words ("Cartoon", "sci-fi", "store", `products` for `items`, `money` for `coins`); an item can be a plain name; prices can be text ("1.2k"); a missing icon is guessed from the item name; an unknown key or icon warns once and lists the valid names. `Kit.describe()` prints themes, screens, data keys and icons (`Kit.describe("shop")` adds example data). `Kit.selfTest()` builds every screen in every theme and every icon in a detached frame and returns ok and a report.

## Themes (same palettes as `scripts/forge/themes/*.json`)
`neon` (cyan border and glow on dark blue), `cartoon-outline` (thick dark outline, hard shadow, cream panel, brown wells), `glass` (translucent white, hairline border, needs a coloured background), `flat-modern` (slate with a blue call to action). A custom theme is a table shaped like `Kit.themes.neon`. Text on dark wells uses `fieldText` and `fieldTextDim`.

## Screens and data (all optional, defaults included)
- `inventory`: `items` (ItemData list), `tabs`, `title`, `actionText`, `onEquip(item, equipped)`, `onDrop(item)`, `onClose`. Wide: grid left, detail right. Narrow: grid above, detail below.
- `shop`: `items` (ItemData with `price`, `category`, `owned`, `badge`), `coins`, `currency` (icon name), `tabs`, `progress` (a bar under the cards: 0.4, or `{label, value, max}`; none when left out), `onBuy(item)` (return false to cancel). Buy opens a ConfirmDialog.
- `settings`: `toggles` (`{id,label,value}`), `sliders` (`{id,label,min,max,value,step}`), `onChange(id,value)`. Reset opens a danger dialog.
- `hud`: `health`, `maxHealth`, `energy`, `maxEnergy`, `level`, `coins`, `hotbar` (5 ItemData), `onMenu(name)`. On short screens the menu buttons form a row under the coins; on a touch screen held upright the hotbar sits above the jump button.
- `confirm`: `title`, `message`, `confirmText`, `cancelText`, `danger`, `onConfirm`, `onCancel`.
- `rewards`: `rewards` (ItemData list, one per day), `day`, `claimed`, `nextIn` (seconds; shows a countdown), `title`, `onClaim(day, reward)`, `onClose`. Today's card is lit, claimed days show a check in place of the reward, the last day fills its row.
- `quests`: `quests` (`{name, description, progress, goal, reward, icon, claimed, category}`), `currency`, `tabs`, `onClaim(quest)`, `onClose`. Tabs come from the categories.
- `pause`: `buttons` (names; default Resume, Settings, Shop, Help, Leave), `onResume`, `onSettings`, `onShop`, `onHelp`, `onLeave` (asks first), `onButton(name)`, `title`. Two columns on short screens.
ItemData: `{id, name, icon, count, rarity ("common".."mythic"), category, description, stats={{label,value}}, price, owned, equipped, badge, disabled, empty}`. `icon` is a name from `Kit.iconNames` or a word such as "gun" or "pet"; `badge` ("NEW", "-20%") puts a ribbon on a shop card; a `disabled` item's slot shows a padlock. Without `tabs`, tabs come from the item categories ("All" first).

## Parts (`local ui = Kit.new("neon")`, then `ui:Destroy()`)
`Window` `Button` `IconButton` `Slot` `SlotGrid` `TabBar` `ProgressBar` `Toggle` `Slider` `StatRow` `Divider` `Badge` `ConfirmDialog` `Icon`. Buttons and slots return handles with `Simulate("hover"|"pressed"|"normal")`, `GetState()`, `SetDisabled`; buttons also `Click()`. The state is also an attribute (`State`). Button variants: `primary`, `secondary`, `danger`, `success`.
55 icons: close plus minus check arrow-up arrow-down arrow-left arrow-right star heart shield coin gear lock bolt home cart gift info play warning pause exit question clock music sound, plus items blaster sword flask chip crystal battery armour pickaxe key chest potion potion-blue potion-green potion-purple boots crown rocket magnet trophy pin backpack scroll egg paw flame skull hammer wrench. About 200 words map to them (`Kit.describe("icons")` lists them). Pure shapes; stroke widths follow the icon size; item icons get a dark outline.

## Responsive rules built in
Scale sizing plus `UISizeConstraint` (windows cap at 840x600); every tap target is at least 44 px; grids compute square cells from the width; wide and narrow layouts switch on the body width; bodies scroll. `Kit.fitScale(target, designSize, min, max)` adds an optional `UIScale` (it shrinks touch targets too).

## Verify with screenshots (Studio MCP)
For still pictures, a ScreenGui put in StarterGui shows in the Edit viewport (while `StarterGui.ShowDevelopmentGui` is on) without the Roblox top bar; remove it afterwards. For PlayerGui behaviour, touch controls and animations use a playtest:
1. Put the module in `ReplicatedStorage`, then `start_stop_play` true. A playtest copies the place at start, so after editing the module stop and start again.
2. `execute_luau` with `datamodel_type = "Client"`: hide core GUI with `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)`, then `Kit.mount(PlayerGui, {...})`, `task.wait(0.5)`.
3. `screen_capture` with `datamodel_type = "Client"`. The result names a JPG on disk; copy it to keep it. The Roblox top bar may still show; crop it before publishing a picture.
4. Phone sizes: `StudioDeviceSimulatorService:SetDeviceAsync(id)` then `SetOrientationAsync`; afterwards restore the old orientation and call `StopSimulationAsync()`.
5. Remove everything you added to the place when done.

## Verified (Studio screenshots, not unit tests)
All 4 themes x 5 screens were looked at on a desktop-size viewport (about 810x550); inventory, shop and hud also on a simulated phone, portrait 413x735 and landscape 735x413. Icons were checked at 64 and 32 px. State changes (hover, pressed, selected, disabled, toggle, slider, tabs, dialog, cleanup) were read back from real tween values through `Simulate` and the handles. The playtest console showed no errors.

0.5.0: installed in Studio through the 7 install parts (every part answered OK); `Kit.selfTest()` passes 303 of 303 checks (8 screens x 4 themes, 55 icons, every icon word, forgiving data, motion on and off). All 8 screens were looked at in the 4 themes on a 1066x548 view; check marks on claimed days and equipped slots were checked in ScreenGuis with Global and Sibling ZIndex. Every screen and theme was mounted on a simulated iPhone 17 Pro in landscape (750x381) and portrait (401x778) and a script looked for cut-off buttons and labels (none left); every screen but confirm was also looked at in portrait, and the HUD, rewards and inventory in landscape. The 55 icons were looked at together on a dark and a light sheet at 56 px. The animations were read back in a playtest: stagger scales, the pulse range (1 to 1.045), the burst appearing and removing itself, no pulse or burst with `animate = false`, nothing left after `Close()`. No blind test has been run: it is not known yet whether judges prefer a small model's screen made with this kit.

## Limits
- Not tested: real devices, gamepad navigation (focus order is untested), exact 390x844 and 16:9 sizes, older Studio builds. The triangle icons (play, shield, home, crystal) rely on `ClipsDescendants` clipping rotated children, a 2026 engine behaviour.
- Real mouse hover, touch and drag cannot be sent from the tools, so `Simulate` runs the same state code instead of real events.
- No tool here checks Luau types: the module runs clean, but `--!strict` analysis was not run.
- Look: shapes and gradients, not painted art. Icons are simple. Glass has no real blur of its own (menus blur the 3D view behind them). Fonts are built-in Roblox fonts (Gotham, FredokaOne, Michroma, BuilderSans). No sound; animation is short tweens only.
- It makes the look and basic widget behaviour. Game logic (buying, equipping, saving) is yours.
