--!strict
-- LocalScript in StarterPlayerScripts. Needs UIForgerKit in ReplicatedStorage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local hud = Kit.mount(playerGui, {
	theme = "flat-modern",
	screen = "hud",
	data = { health = 80, maxHealth = 100, coins = 340, level = 3 },
})

-- Update a bar later without remounting:
local health = hud.Widgets.Health
if health then
	health.Set(0.5, "50 / 100")
end
