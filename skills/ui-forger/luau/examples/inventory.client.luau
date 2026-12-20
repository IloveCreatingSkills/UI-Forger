--!strict
-- LocalScript in StarterPlayerScripts. Needs UIForgerKit in ReplicatedStorage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Zero data: default items. Change only `data` to use your own content.
local handle = Kit.mount(playerGui, {
	theme = "neon", -- neon | cartoon-outline | glass | flat-modern
	screen = "inventory", -- shop | inventory | settings | hud | confirm
	data = {
		onEquip = function(item)
			print("equip", item.id)
		end,
	},
})

-- handle.Destroy() removes the UI and disconnects its events.
_ = handle
