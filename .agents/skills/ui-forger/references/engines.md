# Wiring UI Forger pieces into each engine

All values come from `ui_out/ui_kit.json`. `nine_slice_LTRB` = pixels from the left, top, right and bottom edge that must NOT stretch (the corners and borders).

## Roblox (Studio)
**Upload (user's step):** Studio → Asset Manager → Bulk Import, or Creator Hub → Creations → Development Items → Images. Copy each image's id. Use the **Image** id (`rbxassetid://123`). An id from a website **Decal** upload is not the image id; pasting it into an Image property in Studio converts it, so check the property afterwards.
- Images over 1024 px are downscaled on upload, and SliceCenter must match the uploaded size, so export at 1024 or less.
- New images go through moderation; a grey square means "still pending", not "broken".

**Build:**
```lua
local panel = Instance.new("ImageLabel")
panel.Image = "rbxassetid://PANEL_ID"
panel.BackgroundTransparency = 1
panel.ScaleType = Enum.ScaleType.Slice
panel.SliceCenter = Rect.new(20, 20, 24, 24) -- roblox_SliceCenter from ui_kit.json
panel.SliceScale = 1          -- lower (0.5) to make corners smaller on screen
panel.Size = UDim2.fromScale(0.4, 0.6)
local ratio = Instance.new("UIAspectRatioConstraint", panel)
ratio.AspectRatio = 4 / 3

local buy = Instance.new("ImageButton")
buy.Image = "rbxassetid://BTN_ID"
buy.PressedImage = "rbxassetid://BTN_PRESSED_ID"
buy.HoverImage = "rbxassetid://BTN_HOVER_ID"
buy.ScaleType = Enum.ScaleType.Slice
buy.SliceCenter = Rect.new(13, 13, 17, 17)
buy.BackgroundTransparency = 1
```
- `Rect.new(left, top, right, bottom)` takes **coordinates**, not margins: right = width - R, bottom = height - B. `ui_kit.json` already does this.
- Text: a TextLabel child with `BackgroundTransparency = 1`, `TextScaled` + `UITextSizeConstraint`, and a `UIStroke` for contrast.
- Icons: `ScaleType = Fit`. Safe areas: `ScreenGui.ScreenInsets = CoreUISafeInsets`.

## Unity (uGUI)
1. Put PNGs in `Assets/UI/`. Import: Texture Type **Sprite (2D and UI)**, Mesh Type **Full Rect**, Compression **None** or High Quality for crisp UI, Filter **Bilinear** (Point for pixel art).
2. Sprite Editor → Border: type each field by its label (**L**, **T**, **R**, **B**) from `nine_slice_LTRB`. Apply. In code (`TextureImporter.spriteBorder`, `Sprite.border`) the Vector4 order is left, bottom, right, top: use `unity_border_LBRT`.
3. UI → Image, Source Image = the sprite, **Image Type = Sliced**, Fill Center on. If corners look too big or small, change **Pixels Per Unit Multiplier** on the Image.
4. Buttons: Button component, Transition **Sprite Swap**, set Highlighted and Pressed sprites (or Color Tint).
5. Canvas Scaler: **Scale With Screen Size**, reference resolution = the mockup's (e.g. 1920x1080), Match 0.5.
- UI Toolkit instead of uGUI: set `-unity-slice-left/top/right/bottom` in USS with the same numbers.

## Godot 4
- Import tab: Filter on for smooth art (off for pixel art), Mipmaps off, re-import.
- **Panels:** `NinePatchRect`, texture = PNG, `patch_margin_left/top/right/bottom` = `godot_patch_margin_LTRB`.
- **Stretchable buttons:** a normal `Button` with theme overrides → Styles → normal/hover/pressed = `StyleBoxTexture` using the PNG, `texture_margin_*` = the same margins (and `content_margin_*` for text padding). `TextureButton` does not 9-slice; use it only for fixed-size buttons and icons (`stretch_mode = Keep Aspect Centered`).
- **Bars:** `TextureProgressBar` with `nine_patch_stretch = true` and `stretch_margin_*`.
- Layout: anchors/containers; Project Settings → Display → Window → Stretch Mode `canvas_items`, Aspect `expand`.

## Unreal (UMG)
- Import PNG, Texture Group **UI**, Compression **UserInterface2D**, no mipmaps.
- In the widget's Brush (Image, Border, Button style): **Draw As = Box**, Margin = `unreal_margin_LTRB` (0-1 fractions of the texture size).
- Button: Normal / Hovered / Pressed brushes. Text in a TextBlock child.

## Web / HTML
```css
.panel {
  border-style: solid;
  border-image: url(panel_main.png) 20 20 20 20 fill / 20px 20px 20px 20px stretch;
}
```
- The four numbers are top, right, bottom, left (CSS order). `css_border_image` in ui_kit.json is ready to paste; replace FILE.
- Pixel art: `image-rendering: pixelated;`. Buttons: swap the image on `:hover` and `:active`.
- Canvas games (Phaser, PixiJS): use their NineSlice objects (`this.add.nineslice` in Phaser 3.60+, `NineSliceSprite` in PixiJS 8) with the same L, R, T, B values.

## Other engines
- **GameMaker:** Sprite editor → Nine Slice on, set left/top/right/bottom (`gamemaker_nine_slice_LTRB`).
- **Defold:** GUI box node, Slice9 = (left, top, right, bottom).
- **LÖVE / custom engines:** draw 9 quads from the image: 4 corners fixed, 4 edges stretched in one direction, the centre stretched both ways, using `nine_slice_LTRB`.
- Anything else: look up "<engine> nine slice" in its docs; the four pixel margins are all it needs.
