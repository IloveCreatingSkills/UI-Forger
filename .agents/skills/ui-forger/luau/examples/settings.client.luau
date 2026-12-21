--!strict
-- UI Forger recipe: settings. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local settings = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "settings",
	data = {
		title = "Settings",
		toggles = {
			{ id = "music", label = "Music", value = true, icon = "music" },
			{ id = "sfx", label = "Sound effects", value = true, icon = "sound" },
			{ id = "shadows", label = "Shadows", value = true, icon = "star" },
			{ id = "lowgfx", label = "Low graphics mode", value = false, icon = "bolt" },
		},
		sliders = {
			{ id = "volume", label = "Volume", min = 0, max = 100, value = 70, icon = "sound" },
			{ id = "camera", label = "Camera speed", min = 1, max = 10, value = 5, icon = "gear" },
		},
		onChange = function(id, value)
			-- Apply the setting here (and save it on the server if it should stay).
			print("Setting", id, value)
		end,
	},
})
-- settings.Close() hides it with a short animation; settings.Destroy() removes it at once.
