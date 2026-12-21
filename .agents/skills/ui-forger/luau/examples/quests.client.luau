--!strict
-- UI Forger recipe: quests. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local quests = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "quests",
	data = {
		title = "Quests",
		currency = "coin", -- the icon next to rewards
		-- name, description, progress, goal, reward, category (one tab each). icon is optional.
		quests = {
			{ name = "Collect 50 coins", description = "Pick up coins anywhere.", progress = 50, goal = 50, reward = 100, category = "Daily" },
			{ name = "Defeat 10 enemies", description = "Any enemy counts.", progress = 6, goal = 10, reward = 250, category = "Daily", icon = "sword" },
			{ name = "Open 3 chests", description = "Chests hide in every zone.", progress = 1, goal = 3, reward = 150, category = "Daily" },
			{ name = "Hatch 5 eggs", description = "Eggs from any zone count.", progress = 5, goal = 5, reward = 500, category = "Weekly", claimed = true },
			{ name = "Play for 60 minutes", progress = 35, goal = 60, reward = 400, category = "Weekly", icon = "clock" },
			{ name = "Win 3 rounds", description = "Finish first in a round.", progress = 0, goal = 3, reward = 750, category = "Weekly" },
		},
		onClaim = function(quest)
			-- Check the quest and give the reward on the server (RemoteEvent).
			print("Claimed", quest.name, quest.reward)
		end,
	},
})
-- quests.Close() hides it with a short animation; quests.Destroy() removes it at once.
