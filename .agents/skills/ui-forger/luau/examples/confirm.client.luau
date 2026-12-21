--!strict
-- UI Forger recipe: confirm dialog. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local dialog = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "confirm",
	data = {
		title = "Sell this item?",
		message = "Sell the Fire Sword for 300 coins? This cannot be undone.",
		confirmText = "Sell",
		cancelText = "Keep it",
		danger = true, -- red confirm button
		icon = "coin",
		onConfirm = function()
			print("Confirmed") -- ask the server to do it here
		end,
		onCancel = function()
			print("Cancelled")
		end,
	},
})
