# Route C: Luau UI (code, no images)

`luau/UIForgerKit.luau` is one `--!strict` ModuleScript. It builds finished Roblox UI from Frames, UICorner, UIStroke, UIGradient and TextLabels. No image is made, uploaded or needed. Use it unless the user asks for painted image art or a non-Roblox engine.

## Install
1. Copy `luau/UIForgerKit.luau` into the game as a ModuleScript named `UIForgerKit` (for example `ReplicatedStorage`). By hand: Insert > ModuleScript, paste the file.
2. Through the Studio MCP: `multi_edit` with `file_path = "game.ReplicatedStorage.UIForgerKit"`, `className = "ModuleScript"`; the first edit has an empty `old_string` and the file text as `new_string`. The file is large, so add it in a few appended edits (end each chunk with a marker comment and replace the marker with the next chunk).
3. Require it from a LocalScript: `local Kit = require(game.ReplicatedStorage.UIForgerKit)`. Tiny examples: `luau/examples/`.

## One-prompt use
```lua
local handle = Kit.mount(playerGui, { theme = "neon", screen = "shop", data = { coins = 900 } })
-- handle.Destroy() removes the UI and disconnects everything
Kit.demo("inventory", "glass")   -- default content, themed backdrop, local PlayerGui
```
`mount(parent, opts)`: `parent` is a PlayerGui (makes a ScreenGui with `ResetOnSpawn=false`, `ScreenInsets=CoreUISafeInsets`) or any GuiObject (makes a clipped Frame, good for tests at set sizes). Options: `theme` (name or table), `screen`, `data`, `backdrop` (bool), `displayOrder`, `name`. Returns `{Gui, Stage, UI, Screen, Theme, Widgets, Destroy}`.

## Themes (same palettes as `scripts/forge/themes/*.json`)
`neon` (cyan border and glow on dark blue), `cartoon-outline` (thick dark outline, hard shadow, cream panel, brown wells), `glass` (translucent white, hairline border, needs a coloured background), `flat-modern` (slate with a blue call to action). A custom theme is a table shaped like `Kit.themes.neon`. Text on dark wells uses `fieldText` and `fieldTextDim`.

## Screens and data (all optional, defaults included)
- `inventory`: `items` (ItemData list), `tabs`, `title`, `actionText`, `onEquip(item)`, `onClose`. Wide: grid left, detail right. Narrow: grid above, detail below.
- `shop`: `items` (ItemData with `price`, `category`, `owned`), `coins`, `tabs`, `onBuy(item)`. Buy opens a ConfirmDialog.
- `settings`: `toggles` (`{id,label,value}`), `sliders` (`{id,label,min,max,value,step}`), `onChange(id,value)`. Reset opens a danger dialog.
- `hud`: `health`, `maxHealth`, `energy`, `maxEnergy`, `level`, `coins`, `hotbar` (5 ItemData), `onMenu(name)`.
- `confirm`: `title`, `message`, `confirmText`, `cancelText`, `danger`, `onConfirm`, `onCancel`.
ItemData: `{id, name, icon, count, rarity ("common".."legendary"), category, description, stats={{label,value}}, price, owned, disabled, empty}`. `icon` is a name from `Kit.iconNames`.

## Parts (`local ui = Kit.new("neon")`, then `ui:Destroy()`)
`Window` `Button` `IconButton` `Slot` `SlotGrid` `TabBar` `ProgressBar` `Toggle` `Slider` `StatRow` `Divider` `Badge` `ConfirmDialog` `Icon`. Buttons and slots return handles with `Simulate("hover"|"pressed"|"normal")`, `GetState()`, `SetDisabled`; buttons also `Click()`. The state is also an attribute (`State`). Button variants: `primary`, `secondary`, `danger`.
28 icons: close plus minus check arrow-up arrow-down arrow-left arrow-right star heart shield coin gear lock bolt home cart gift info play warning, plus items blaster sword flask chip crystal battery armour. Pure shapes; stroke widths follow the icon size.

## Responsive rules built in
Scale sizing plus `UISizeConstraint` (windows cap at 840x600); every tap target is at least 44 px; grids compute square cells from the width; wide and narrow layouts switch on the body width; bodies scroll. `Kit.fitScale(target, designSize, min, max)` adds an optional `UIScale` (it shrinks touch targets too).

## Verify with screenshots (Studio MCP)
The Edit viewport does not draw StarterGui, so use a playtest:
1. Put the module in `ReplicatedStorage`, then `start_stop_play` true. A playtest copies the place at start, so after editing the module stop and start again.
2. `execute_luau` with `datamodel_type = "Client"`: hide core GUI with `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)`, then `Kit.mount(PlayerGui, {...})`, `task.wait(0.5)`.
3. `screen_capture` with `datamodel_type = "Client"`. The result names a JPG on disk; copy it to keep it. The Roblox top bar may still show; crop it before publishing a picture.
4. Phone sizes: `StudioDeviceSimulatorService:SetDeviceAsync(id)` then `SetOrientationAsync`; afterwards restore the old orientation and call `StopSimulationAsync()`.
5. Remove everything you added to the place when done.

## Verified (Studio screenshots, not unit tests)
All 4 themes x 5 screens were looked at on a desktop-size viewport (about 810x550); inventory, shop and hud also on a simulated phone, portrait 413x735 and landscape 735x413. Icons were checked at 64 and 32 px. State changes (hover, pressed, selected, disabled, toggle, slider, tabs, dialog, cleanup) were read back from real tween values through `Simulate` and the handles. The playtest console showed no errors.

## Limits
- Not tested: real devices, gamepad navigation (focus order is untested), exact 390x844 and 16:9 sizes, older Studio builds. The triangle icons (play, shield, home, crystal) rely on `ClipsDescendants` clipping rotated children, a 2026 engine behaviour.
- Real mouse hover, touch and drag cannot be sent from the tools, so `Simulate` runs the same state code instead of real events.
- No tool here checks Luau types: the module runs clean, but `--!strict` analysis was not run.
- Look: shapes and gradients, not painted art. Icons are simple. Glass has no real blur. Fonts are the built-in Gotham family. No sound; animation is short tweens only.
- It makes the look and basic widget behaviour. Game logic (buying, equipping, saving) is yours.
