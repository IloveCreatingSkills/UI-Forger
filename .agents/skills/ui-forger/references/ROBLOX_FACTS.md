# Roblox facts used by UI Forger

Checked against the official Roblox docs on 2026-12-20. "VERIFIED" means the sentence is on the cited official page.
Anything else is marked UNVERIFIED and the scripts say so.

## 9-slice properties

| Fact | Status | Source |
|---|---|---|
| `ImageLabel` / `ImageButton` have `ScaleType`, `SliceCenter` (Rect) and `SliceScale` (number). | VERIFIED | https://create.roblox.com/docs/reference/engine/classes/ImageLabel |
| `Enum.ScaleType.Slice` has value 1 (Stretch 0, Slice 1, Tile 2, Fit 3, Crop 4). | VERIFIED | https://create.roblox.com/docs/reference/engine/enums/ScaleType |
| `SliceCenter` "sets the slice boundaries of a 9-sliced image" when `ScaleType` is `Slice`. | VERIFIED | https://create.roblox.com/docs/reference/engine/classes/ImageLabel.md |
| `SliceScale` "scales the 9-slice edges by the specified ratio ... as if you'd uploaded a new version of the texture upscaled. Defaults to 1.0". | VERIFIED | same page |
| With Slice, the four corners have no scaling, top/bottom edges scale horizontally, left/right edges vertically, the centre both ways. | VERIFIED | https://create.roblox.com/docs/ui/9-slice |
| `Rect.new(minX, minY, maxX, maxY)` four-number form, and `Rect.new(min: Vector2, max: Vector2)`. | VERIFIED | https://create.roblox.com/docs/reference/engine/datatypes/Rect |
| `SliceCenter` units are pixels of the source image, measured from the top-left, `max = size - right/bottom inset`. | UNVERIFIED | The docs do not state the unit. The official ImageLabel code sample uses `Rect.new(30, 30, 34, 34)` for 64x64 images, which fits this reading. The 9-slice page says the editor offsets are "not the same" as the `SliceCenter` values. Confirm in Studio before relying on it. |
| Inclusive or exclusive max edge, behaviour with a 0 px border, minimum on-screen size of the element. | UNVERIFIED | Not documented on the pages above. |
| What `SliceScale` does to a `pixel_ratio` 2 image: UI Forger writes `SliceScale = 1 / pixel_ratio` so the on-screen border stays the logical size. | DERIVED, UNVERIFIED | Inferred from the verified `SliceScale` sentence; test in Studio. |

## Image upload limits (used by store_sizes.py)

| Fact | Status | Source |
|---|---|---|
| Image/Decal assets through Open Cloud: formats png, jpeg, bmp, tga; "up to 20 MB"; "smaller than 8000x8000 pixels". MB vs MiB and per-side vs per-area are not spelled out; the scripts use 20,000,000 bytes and 8000 px per side. | VERIFIED (wording), interpretation UNVERIFIED | https://create.roblox.com/docs/cloud/guides/usage-assets |
| Textures: up to 4096x4096. Whether this applies to UI images is not stated, so it is not enforced. | VERIFIED for textures, UNVERIFIED for UI images | https://create.roblox.com/docs/art/modeling/texture-specifications |
| No power-of-two requirement is documented for UI images. | not documented | pages above |
| Defaults 1024 px, 8 MiB and multiple of 4 in `store_sizes.py` | UNVERIFIED default (project convention) | none |
