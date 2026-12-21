--!strict
-- UI Forger recipe: pause menu. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local pause = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "pause",
	data = {
		title = "Paused",
		buttons = { "Resume", "Settings", "Shop", "Help", "Leave" },
		onResume = function()
			print("Back to the game")
		end,
		onSettings = function()
			print("Open your settings screen here")
		end,
		onShop = function()
			print("Open your shop screen here")
		end,
		onHelp = function()
			print("Show your help text here")
		end,
		onLeave = function()
			-- Runs after the player confirms. For example: Players.LocalPlayer:Kick("Thanks for playing!")
			print("Leave confirmed")
		end,
	},
})
