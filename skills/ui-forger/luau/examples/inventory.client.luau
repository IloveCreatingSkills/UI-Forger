--!strict
-- UI Forger recipe: inventory. A LocalScript for StarterPlayerScripts.
-- Needs the UIForgerKit ModuleScript in ReplicatedStorage (send luau/install/part1, part2, ... first).
-- Change THEME and the data table to fit the game. Keep the rest as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("UIForgerKit"))

local THEME = "cartoon-outline" -- cartoon-outline | neon | glass | flat-modern

local inventory = Kit.mount(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	theme = THEME,
	screen = "inventory",
	data = {
		title = "Inventory",
		-- name, rarity, category (one tab each), count, description, stats, equipped.
		-- Optional: icon (guessed from the name when left out), disabled (shows a lock).
		items = {
			{ name = "Fire Sword", rarity = "epic", category = "Weapons", icon = "sword", equipped = true,
				description = "A blade that burns what it hits.", stats = { Damage = 45, Speed = "1.1 s" } },
			{ name = "Laser Blaster", rarity = "rare", category = "Weapons", icon = "blaster",
				description = "Fast shots, short cooldown.", stats = { Damage = 30, Range = "40 m" } },
			{ name = "Iron Armour", rarity = "uncommon", category = "Gear", icon = "armour",
				description = "Takes some of the hits for you.", stats = { Armour = 20 } },
			{ name = "Speed Boots", rarity = "rare", category = "Gear", icon = "boots", equipped = true,
				description = "Run faster everywhere.", stats = { Speed = "+25%" } },
			{ name = "Royal Crown", rarity = "legendary", category = "Gear", icon = "crown", disabled = true,
				description = "Unlocks at level 20." },
			{ name = "Health Potion", count = 8, rarity = "common", category = "Items", icon = "potion",
				description = "Heals 50 health.", stats = { Heals = "+50 HP" } },
			{ name = "Mana Potion", count = 3, rarity = "uncommon", category = "Items", icon = "potion-blue",
				description = "Refills your energy." },
			{ name = "Golden Key", count = 1, rarity = "legendary", category = "Items", icon = "key",
				description = "Opens one locked chest." },
			{ name = "Treasure Chest", count = 2, rarity = "epic", category = "Items", icon = "chest",
				description = "Open it with a key for a big reward." },
			{ name = "Dragon Egg", count = 1, rarity = "mythic", category = "Items", icon = "egg",
				description = "Something is moving inside." },
		},
		onEquip = function(item, equipped)
			-- Tell the server here (RemoteEvent) so the character really gets the item.
			print(if equipped then "Equipped" else "Unequipped", item.name)
		end,
	},
})
-- inventory.Close() hides it with a short animation; inventory.Destroy() removes it at once.
