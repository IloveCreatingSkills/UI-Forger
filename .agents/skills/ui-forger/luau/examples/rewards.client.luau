--!strict
-- UI Forger recipe: daily rewards. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local rewards = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "rewards",
	data = {
		title = "Daily Rewards",
		day = 3, -- today's day in the streak (read it from your saved data)
		claimed = 2, -- how many days are already claimed
		-- one entry per day: name, icon (guessed from the name when left out), count, rarity
		rewards = {
			{ name = "100 Coins", icon = "coin", count = 100 },
			{ name = "250 Coins", icon = "coin", count = 250 },
			{ name = "5 Gems", icon = "crystal", count = 5, rarity = "rare" },
			{ name = "Lucky Potion", icon = "potion-green", rarity = "uncommon" },
			{ name = "500 Coins", icon = "coin", count = 500, rarity = "rare" },
			{ name = "Golden Key", icon = "key", rarity = "epic" },
			{ name = "Mega Chest", icon = "chest", rarity = "legendary" },
		},
		onClaim = function(day, reward)
			-- Give the reward on the server (RemoteEvent) and save the streak there.
			print("Claimed day", day, reward.name)
		end,
	},
})
-- rewards.Close() hides it with a short animation; rewards.Destroy() removes it at once.
