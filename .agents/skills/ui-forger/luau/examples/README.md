# Luau recipes

One LocalScript per screen, ready to copy into `StarterPlayer > StarterPlayerScripts`:
`shop`, `inventory`, `settings`, `hud`, `confirm`, `rewards`, `quests`, `pause` (`<screen>.client.luau`).
Each one mounts its screen with game-style example data. Change only the `THEME` line and the `data` table.

They need the kit first: the ModuleScript `UIForgerKit` in `ReplicatedStorage`.
- Studio MCP: send `../install/part1.luau`, `part2.luau`, ... in order, each as the code of one `execute_luau` call (`datamodel_type` "Edit"). The last part prints `UIForgerKit <version> OK`.
- By hand: Insert > ModuleScript in ReplicatedStorage, name it `UIForgerKit`, paste `../UIForgerKit.luau`.

Create a recipe through the Studio MCP with `multi_edit`: `file_path` "game.StarterPlayer.StarterPlayerScripts.ShopUI", `className` "LocalScript", one edit with an empty `old_string` and the file text as `new_string`. Details and the screenshot steps: `references/luau.md`.
