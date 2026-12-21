--!strict
-- UI Forger recipe: hud. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local hud = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "hud",
	data = {
		health = 80, maxHealth = 100,
		energy = 45, maxEnergy = 100,
		level = 12,
		coins = 2500,
		currency = "coin",
		-- up to 5 hotbar slots: names or item tables (icon guessed from the name when left out)
		hotbar = {
			{ name = "Sword", icon = "sword" },
			{ name = "Pickaxe", icon = "pickaxe" },
			{ name = "Health Potion", icon = "potion", count = 3 },
			{ name = "Magnet", icon = "magnet" },
		},
		onMenu = function(name)
			-- name is "backpack", "cart" or "gear": open your inventory, shop or settings here.
			print("Menu button", name)
		end,
	},
})

-- Update the bars later without building the HUD again:
local health = hud.Widgets.Health
if health then
	health.Set(0.8, "80 / 100")
end
