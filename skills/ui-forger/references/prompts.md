# UI Forger prompts

## The formula
`screen type + layout + palette + style + must keep + must avoid`

Always add: `game UI asset sheet, flat front view, no text, no letters, plain solid white background, elements separated with clear space, sharp clean edges, consistent style`

## Two images per screen
1. **Mockup** (the target): the full screen as the player sees it.
   `mobile game shop screen mockup, large central panel with 6 item slots in a 3x2 grid, coin counter top right, big buy button bottom centre, close button top right, blue and gold palette, chunky sci-fi frames with soft bevels, no text`
2. **Asset sheet** (what gets cut): the same style, every element alone.
   `game UI asset sheet, same style as reference: one empty large panel frame, one wide button in normal and pressed state, one empty square item slot, one empty horizontal bar frame and its fill, round close button, coin icon, gem icon, blue and gold, chunky sci-fi bevel, flat front view, no text, plain white background, elements spaced apart`

Panels and buttons in the sheet should be **empty**: no icons or text inside, or 9-slice can't find the stretchable middle.

## Style words that work
- Fantasy: `carved wood and gold trim, parchment fill, rounded`
- Sci-fi: `beveled metal panels, glowing cyan edges, dark navy fill`
- Cartoon / simulator: `thick black outline, bright flat colours, glossy highlight, bubbly rounded corners`
- Horror: `rusted metal, scratched dark panels, faint red glow`
- Pixel art: `16-bit pixel art UI, crisp pixels, limited palette` (generate small, upscale with nearest neighbour)

Negative prompt (Stable Diffusion): `text, letters, words, watermark, logo, blurry, lowres, perspective, 3d render, photo, messy background, overlapping elements, cropped`

## Tool notes
- **Local Stable Diffusion (Forge / A1111 / ComfyUI):** SD 1.5 models (DreamShaper 8) on 4 GB GPUs: 512x512 or 512x768, 20-30 steps, CFG 6-8, DPM++ 2M Karras, batch 1, then upscale 2x. Keep the seed of a good result. Use **img2img** with an approved image (denoise 0.35-0.55) to make more pieces in the same style. With the web UI started with `--api`, scripts can call `POST /sdapi/v1/txt2img`.
- **ChatGPT image / Gemini:** paste the formula as plain sentences; attach the style reference image and say "match this style exactly". Ask for a transparent or plain white background. They are good at layout but may sneak in text: say "absolutely no text" and re-ask if it appears.
- **Any tool:** generate the whole set in one image so the style matches. If one piece is off, regenerate only that piece with img2img or the reference image.

## Keeping a set consistent
Keep a `STYLE.md` next to the art: exact style words, palette, negative prompt, tool and model, best seeds. Reuse it for every new screen.

## Thumbnails and icons
- Thumbnail: `game thumbnail, [main character/action], dramatic lighting, bold readable composition, subject centred, 16:9, no text` (add the title later in an editor so it's sharp).
- Icon: `game icon, [one object or face], centred, big and simple shape, strong silhouette, square, no text`.
Then run `scripts/store_sizes.py`.
