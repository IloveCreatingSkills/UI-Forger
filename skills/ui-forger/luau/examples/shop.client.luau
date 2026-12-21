--!strict
-- UI Forger recipe: shop. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (insert luau/UIForgerKit.rbxmx first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local shop = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "shop",
	data = {
		title = "Shop",
		coins = 2500, -- the player's money (read it from your own data)
		currency = "coin", -- the icon next to prices: coin, gem, star ...
		-- Bar under the cards (level, tier, collection ...). Remove the line for no bar.
		progress = { label = "Shop level", value = 2, max = 5 },
		-- name, price, rarity (common uncommon rare epic legendary mythic), category (one tab each).
		-- Optional: icon (guessed from the name when left out), badge ("NEW", "HOT", "-20%"), owned, description.
		items = {
			{ name = "Speed Boots", price = 400, rarity = "uncommon", category = "Gear", icon = "boots", owned = true },
			{ name = "Golden Pickaxe", price = 1200, rarity = "rare", category = "Gear", icon = "pickaxe", badge = "NEW" },
			{ name = "Coin Magnet", price = 750, rarity = "rare", category = "Gear", icon = "magnet" },
			{ name = "VIP Crown", price = 9999, rarity = "mythic", category = "Gear", icon = "crown" },
			{ name = "Lucky Potion", price = 250, rarity = "common", category = "Boosts", icon = "potion-green" },
			{ name = "2x Coins", price = 1500, rarity = "epic", category = "Boosts", icon = "coin", badge = "HOT" },
			{ name = "Rocket Jump", price = 900, rarity = "uncommon", category = "Boosts", icon = "rocket" },
			{ name = "Puppy", price = 2000, rarity = "rare", category = "Pets", icon = "paw" },
			{ name = "Mystery Egg", price = 3500, rarity = "legendary", category = "Pets", icon = "egg" },
		},
		onBuy = function(item)
			-- The look is done; the real purchase is yours: ask the server with a RemoteEvent,
			-- check and save the money there. Return false to cancel the purchase.
			print("Bought", item.name, item.price)
			return true
		end,
	},
})
-- shop.Close() hides it with a short animation; shop.Destroy() removes it at once.
