-- UIForgerKit 0.5.0 install, part 2 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 3.
local PART, PARTS = 2, 7
local CODE = [====[
		ibox(ic, 0.25, 0.18, 0.5, 0.34, ic.color, 0.12)
		ibox(ic, 0.5 - inner / 2, 0.5 - inner / 2, inner, inner, ic.color, 0.12, 45)
		ibox(ic, 0.25, 0.18, 0.25, 0.3, Color3.new(1, 1, 1), 0.12, 0, 0.8)
		iline(ic, 0.5, 0.22, 0.5, 0.68, 0.06, rim)
		icircle(ic, 0.5, 0.4, 0.16, lighten(ic.color, 0.55))
	end,
	coin = function(ic)
		icircle(ic, 0.5, 0.5, 0.86, ic.color)
		iring(ic, 0.21, 0.21, 0.58, 0.58, 0.05, ic.ink, 0.5, 0.55)
		iline(ic, 0.5, 0.34, 0.5, 0.66, 0.09, ic.ink, 0.25)
	end,
	gear = function(ic)
		for i = 0, 7 do
			local a = math.rad(45 * i)
			iline(ic, 0.5 + 0.3 * math.cos(a), 0.5 + 0.3 * math.sin(a), 0.5 + 0.38 * math.cos(a), 0.5 + 0.38 * math.sin(a), 0.14, ic.color)
		end
		iring(ic, 0.17, 0.17, 0.66, 0.66, 0.15, ic.color, 0.5)
		icircle(ic, 0.5, 0.5, 0.14, ic.color)
	end,
	lock = function(ic)
		iring(ic, 0.3, 0.1, 0.4, 0.62, 0.09, ic.color, 0.5)
		ibox(ic, 0.2, 0.44, 0.6, 0.44, ic.color, 0.16)
		icircle(ic, 0.5, 0.62, 0.12, ic.cut, 0.25)
		iline(ic, 0.5, 0.62, 0.5, 0.76, 0.06, ic.cut, 0.25)
	end,
	bolt = function(ic)
		iline(ic, 0.62, 0.1, 0.3, 0.54, 0.15, ic.color)
		iline(ic, 0.3, 0.54, 0.7, 0.46, 0.15, ic.color)
		iline(ic, 0.7, 0.46, 0.38, 0.9, 0.15, ic.color)
	end,
	home = function(ic)
		ibox(ic, 0.22, 0.44, 0.56, 0.42, ic.color, 0.08)
		itri(ic, 0.1, 0.1, 0.8, "up", ic.color)
		ibox(ic, 0.43, 0.58, 0.14, 0.28, ic.cut, 0.15, 0, 0.3)
	end,
	cart = function(ic)
		-- handle, a basket that narrows to the bottom, base rail, two wheels
		iline(ic, 0.08, 0.18, 0.22, 0.18, 0.11, ic.color)
		iline(ic, 0.22, 0.18, 0.33, 0.66, 0.11, ic.color)
		ibox(ic, 0.26, 0.27, 0.66, 0.22, ic.color, 0.25)
		ibox(ic, 0.31, 0.42, 0.53, 0.16, ic.color, 0.3)
		iline(ic, 0.33, 0.68, 0.82, 0.68, 0.09, ic.color)
		icircle(ic, 0.4, 0.84, 0.17, ic.color)
		icircle(ic, 0.75, 0.84, 0.17, ic.color)
	end,
	gift = function(ic)
		ibox(ic, 0.2, 0.46, 0.6, 0.4, ic.color, 0.1)
		ibox(ic, 0.14, 0.32, 0.72, 0.18, ic.color, 0.2)
		ibox(ic, 0.45, 0.32, 0.1, 0.54, ic.accent, 0.2)
		iring(ic, 0.26, 0.1, 0.24, 0.24, 0.06, ic.accent, 0.5)
		iring(ic, 0.5, 0.1, 0.24, 0.24, 0.06, ic.accent, 0.5)
	end,
	info = function(ic)
		icircle(ic, 0.5, 0.5, 0.86, ic.color)
		icircle(ic, 0.5, 0.3, 0.11, ic.cut)
		ibox(ic, 0.45, 0.43, 0.1, 0.33, ic.cut, 0.4)
	end,
	play = function(ic)
		itri(ic, 0.3, 0.16, 0.68, "right", ic.color)
	end,
	warning = function(ic)
		ibox(ic, 0.2, 0.2, 0.6, 0.6, ic.color, 0.16, 45)
		ibox(ic, 0.46, 0.3, 0.08, 0.24, ic.cut, 0.5)
		icircle(ic, 0.5, 0.65, 0.09, ic.cut)
	end,
	-- item icons: fixed palette, accent from the theme
	blaster = function(ic)
		ibox(ic, 0.08, 0.36, 0.66, 0.22, STEEL, 0.3)
		ibox(ic, 0.7, 0.4, 0.24, 0.13, STEEL_DARK, 0.3)
		ibox(ic, 0.24, 0.52, 0.17, 0.34, STEEL_DARK, 0.2, -14)
		ibox(ic, 0.3, 0.28, 0.24, 0.1, STEEL_DARK, 0.4)
		icircle(ic, 0.42, 0.47, 0.11, ic.accent)
		iline(ic, 0.14, 0.42, 0.3, 0.42, 0.04, Color3.new(1, 1, 1), 0.4)
	end,
	sword = function(ic)
		iline(ic, 0.8, 0.12, 0.36, 0.56, 0.13, hex("#e4edf7"))
		iline(ic, 0.74, 0.18, 0.4, 0.52, 0.04, Color3.new(1, 1, 1), 0.3)
		iline(ic, 0.24, 0.5, 0.5, 0.76, 0.1, ic.accent)
		iline(ic, 0.38, 0.62, 0.2, 0.8, 0.1, hex("#8a5a3b"))
		icircle(ic, 0.17, 0.83, 0.12, ic.accent)
	end,
	flask = function(ic)
		ibox(ic, 0.4, 0.12, 0.2, 0.3, hex("#cfe7f5"), 0.2, 0, 0.15)
		ibox(ic, 0.34, 0.08, 0.32, 0.08, hex("#9fb3c8"), 0.5)
		icircle(ic, 0.5, 0.64, 0.62, hex("#cfe7f5"), 0.15)
		icircle(ic, 0.5, 0.68, 0.5, hex("#ff5d8f"))
		icircle(ic, 0.4, 0.58, 0.1, Color3.new(1, 1, 1), 0.4)
	end,
	chip = function(ic)
		for i = 0, 2 do
			local p = 0.34 + 0.16 * i
			ibox(ic, p - 0.03, 0.1, 0.06, 0.16, STEEL, 0.3)
			ibox(ic, p - 0.03, 0.74, 0.06, 0.16, STEEL, 0.3)
			ibox(ic, 0.1, p - 0.03, 0.16, 0.06, STEEL, 0.3)
			ibox(ic, 0.74, p - 0.03, 0.16, 0.06, STEEL, 0.3)
		end
		ibox(ic, 0.22, 0.22, 0.56, 0.56, hex("#1f9d73"), 0.12)
		ibox(ic, 0.32, 0.32, 0.36, 0.36, hex("#34d399"), 0.1)
		icircle(ic, 0.5, 0.5, 0.12, ic.ink, 0.3)
	end,
	crystal = function(ic)
		-- cut gem: trapezoid crown (box + two 45 degree halves), pointed pavilion,
		-- darker centre facet, crown facet lines and a girdle highlight
		local hi, mid, deep, edge = hex("#a5f3fc"), hex("#22c3ee"), hex("#0e7490"), hex("#38bdf8")
		itri(ic, 0.14, 0.18, 0.44, "up", hi)
		itri(ic, 0.42, 0.18, 0.44, "up", hi)
		ibox(ic, 0.34, 0.18, 0.32, 0.22, hi)
		itri(ic, 0.14, 0.4, 0.72, "down", mid)
		itri(ic, 0.34, 0.4, 0.32, "down", deep)
		iline(ic, 0.37, 0.2, 0.5, 0.39, 0.035, edge)
		iline(ic, 0.63, 0.2, 0.5, 0.39, 0.035, edge)
		iline(ic, 0.16, 0.405, 0.84, 0.405, 0.035, hex("#ecfeff"))
		icircle(ic, 0.31, 0.3, 0.07, Color3.new(1, 1, 1), 0.1)
	end,
	battery = function(ic)
		ibox(ic, 0.14, 0.3, 0.66, 0.4, hex("#cbd5e1"), 0.18)
		ibox(ic, 0.78, 0.42, 0.1, 0.16, hex("#cbd5e1"), 0.3)
		ibox(ic, 0.2, 0.36, 0.54, 0.28, ic.ink, 0.15, 0, 0.35)
		for i = 0, 2 do
			ibox(ic, 0.23 + i * 0.17, 0.39, 0.13, 0.22, hex("#4ade80"), 0.2)
		end
	end,
	armour = function(ic)
		-- chest plate: shoulder guards, torso, belt, collar and a chest gem
		local plate, guard = hex("#b4c3d6"), hex("#5d6f8a")
		icircle(ic, 0.25, 0.32, 0.3, guard)
		icircle(ic, 0.75, 0.32, 0.3, guard)
		ibox(ic, 0.27, 0.2, 0.46, 0.64, plate, 0.22)
		ibox(ic, 0.27, 0.62, 0.46, 0.1, hex("#43536b"), 0.3)
		ibox(ic, 0.4, 0.17, 0.2, 0.1, hex("#43536b"), 0.5)
		iline(ic, 0.5, 0.3, 0.5, 0.58, 0.05, Color3.new(1, 1, 1), 0.35)
		icircle(ic, 0.5, 0.44, 0.13, ic.accent)
	end,
	pickaxe = function(ic)
		iline(ic, 0.2, 0.84, 0.6, 0.42, 0.11, WOOD)
		-- a curved head: each arm bends back toward the handle at its tip
		iline(ic, 0.62, 0.36, 0.4, 0.15, 0.13, STEEL)
		iline(ic, 0.42, 0.15, 0.2, 0.22, 0.1, STEEL)
		iline(ic, 0.62, 0.36, 0.83, 0.58, 0.13, STEEL)
		iline(ic, 0.83, 0.56, 0.76, 0.8, 0.1, STEEL)
		icircle(ic, 0.62, 0.37, 0.18, STEEL_DARK)
		iline(ic, 0.56, 0.27, 0.42, 0.14, 0.035, WHITE, 0.3)
	end,
	key = function(ic)
		iring(ic, 0.1, 0.1, 0.42, 0.42, 0.11, GOLD, 0.5)
		iline(ic, 0.44, 0.44, 0.84, 0.84, 0.11, GOLD)
		iline(ic, 0.64, 0.64, 0.76, 0.52, 0.1, GOLD)
		iline(ic, 0.76, 0.76, 0.88, 0.64, 0.1, GOLD)
		icircle(ic, 0.22, 0.22, 0.08, WHITE, 0.4)
	end,
	chest = function(ic)
		ibox(ic, 0.12, 0.42, 0.76, 0.44, WOOD, 0.12)
		ibox(ic, 0.12, 0.18, 0.76, 0.32, hex("#cf8c4c"), 0.4)
		ibox(ic, 0.12, 0.44, 0.76, 0.06, WOOD_DARK)
		ibox(ic, 0.25, 0.18, 0.07, 0.68, GOLD_DARK)
		ibox(ic, 0.68, 0.18, 0.07, 0.68, GOLD_DARK)
		ibox(ic, 0.41, 0.38, 0.18, 0.22, GOLD, 0.25)
		ibox(ic, 0.48, 0.45, 0.04, 0.09, ic.ink, 0.5)
	end,
	potion = function(ic) potion(ic, hex("#ff4d6d")) end,
	["potion-blue"] = function(ic) potion(ic, hex("#4d9bff")) end,
	["potion-green"] = function(ic) potion(ic, hex("#3ddc84")) end,
	["potion-purple"] = function(ic) potion(ic, hex("#b46cff")) end,
	boots = function(ic)
		local c = hex("#ef6a3a")
		iline(ic, 0.06, 0.42, 0.2, 0.42, 0.05, ic.accent)
		iline(ic, 0.04, 0.56, 0.2, 0.56, 0.05, ic.accent)
		ibox(ic, 0.3, 0.12, 0.3, 0.52, c, 0.18)
		ibox(ic, 0.3, 0.48, 0.58, 0.3, c, 0.45)
		ibox(ic, 0.27, 0.74, 0.64, 0.1, hex("#5a3220"), 0.5)
		ibox(ic, 0.28, 0.1, 0.34, 0.1, WHITE, 0.4)
	end,
	crown = function(ic)
		ibox(ic, 0.15, 0.42, 0.7, 0.34, GOLD, 0.1)
		iline(ic, 0.21, 0.5, 0.17, 0.25, 0.15, GOLD)
		iline(ic, 0.5, 0.5, 0.5, 0.17, 0.15, GOLD)
		iline(ic, 0.79, 0.5, 0.83, 0.25, 0.15, GOLD)
		icircle(ic, 0.17, 0.22, 0.13, hex("#fff3c4"))
		icircle(ic, 0.5, 0.14, 0.14, hex("#fff3c4"))
		icircle(ic, 0.83, 0.22, 0.13, hex("#fff3c4"))
		ibox(ic, 0.15, 0.66, 0.7, 0.1, GOLD_DARK, 0.2)
		icircle(ic, 0.5, 0.54, 0.13, hex("#ff4d6d"))
	end,
	rocket = function(ic)
		local red = hex("#ff4d6d")
		-- swept fins, the flame between them, a white body, a round red nose and a window
		iline(ic, 0.19, 0.52, 0.44, 0.58, 0.13, red)
		iline(ic, 0.48, 0.81, 0.42, 0.56, 0.13, red)
		icircle(ic, 0.24, 0.76, 0.26, hex("#ffb020"))
		icircle(ic, 0.23, 0.77, 0.12, hex("#fff1a8"))
		iline(ic, 0.36, 0.64, 0.62, 0.38, 0.24, hex("#e8eef6"))
		icircle(ic, 0.66, 0.34, 0.24, red)
		icircle(ic, 0.74, 0.26, 0.12, red)
		icircle(ic, 0.5, 0.5, 0.11, ic.accent)
	end,
	magnet = function(ic)
		local red = hex("#ef4444")
		local px, py = 0.26, 0.52
		for i = 1, 6 do
			local a = math.rad(180 - 30 * i)
			local x, y = 0.5 + 0.24 * math.cos(a), 0.52 + 0.24 * math.sin(a)
			iline(ic, px, py, x, y, 0.2, red)
			px, py = x, y
		end
		iline(ic, 0.26, 0.26, 0.26, 0.52, 0.2, red)
		iline(ic, 0.74, 0.26, 0.74, 0.52, 0.2, red)
		ibox(ic, 0.16, 0.12, 0.2, 0.16, STEEL, 0.2)
		ibox(ic, 0.64, 0.12, 0.2, 0.16, STEEL, 0.2)
	end,
	trophy = function(ic)
		iring(ic, 0.06, 0.2, 0.28, 0.28, 0.07, GOLD_DARK, 0.5)
		iring(ic, 0.66, 0.2, 0.28, 0.28, 0.07, GOLD_DARK, 0.5)
		ibox(ic, 0.22, 0.12, 0.56, 0.3, GOLD, 0.12)
		icircle(ic, 0.5, 0.4, 0.56, GOLD)
		ibox(ic, 0.44, 0.62, 0.12, 0.14, GOLD_DARK)
		ibox(ic, 0.28, 0.74, 0.44, 0.13, GOLD, 0.3)
		ibox(ic, 0.31, 0.17, 0.09, 0.3, WHITE, 0.5, 0, 0.5)
	end,
	pin = function(ic)
		local red = hex("#ff4d6d")
		iline(ic, 0.5, 0.86, 0.35, 0.56, 0.16, red)
		iline(ic, 0.5, 0.86, 0.65, 0.56, 0.16, red)
		iline(ic, 0.5, 0.86, 0.5, 0.5, 0.2, red)
		icircle(ic, 0.5, 0.38, 0.58, red)
		icircle(ic, 0.5, 0.38, 0.24, WHITE)
	end,
	backpack = function(ic)
		local body, dark = hex("#e8873a"), hex("#b65f1c")
		iring(ic, 0.36, 0.05, 0.28, 0.22, 0.06, dark, 0.5)
		ibox(ic, 0.2, 0.16, 0.6, 0.72, body, 0.28)
		ibox(ic, 0.2, 0.16, 0.6, 0.3, hex("#f29b52"), 0.45)
		ibox(ic, 0.3, 0.54, 0.4, 0.26, dark, 0.25)
		ibox(ic, 0.45, 0.4, 0.1, 0.12, GOLD, 0.3)
	end,
	pause = function(ic)
		ibox(ic, 0.25, 0.18, 0.17, 0.64, ic.color, 0.3)
		ibox(ic, 0.58, 0.18, 0.17, 0.64, ic.color, 0.3)
	end,
	exit = function(ic)
		iline(ic, 0.5, 0.16, 0.2, 0.16, 0.1, ic.color)
		iline(ic, 0.2, 0.16, 0.2, 0.84, 0.1, ic.color)
		iline(ic, 0.2, 0.84, 0.5, 0.84, 0.1, ic.color)
		iline(ic, 0.4, 0.5, 0.86, 0.5, 0.11, ic.color)
		iline(ic, 0.86, 0.5, 0.67, 0.31, 0.11, ic.color)
		iline(ic, 0.86, 0.5, 0.67, 0.69, 0.11, ic.color)
	end,
	question = function(ic)
		icircle(ic, 0.5, 0.5, 0.86, ic.color)
		local px, py = 0.5 + 0.14 * math.cos(math.rad(200)), 0.4 + 0.14 * math.sin(math.rad(200))
		for i = 1, 5 do
			local a = math.rad(200 + 38 * i)
			local x, y = 0.5 + 0.14 * math.cos(a), 0.4 + 0.14 * math.sin(a)
			iline(ic, px, py, x, y, 0.09, ic.cut)
			px, py = x, y
		end
		iline(ic, px, py, 0.5, 0.6, 0.09, ic.cut)
		icircle(ic, 0.5, 0.73, 0.1, ic.cut)
	end,
	clock = function(ic)
		iring(ic, 0.1, 0.1, 0.8, 0.8, 0.1, ic.color, 0.5)
		iline(ic, 0.5, 0.5, 0.5, 0.27, 0.09, ic.color)
		iline(ic, 0.5, 0.5, 0.67, 0.6, 0.09, ic.color)
		icircle(ic, 0.5, 0.5, 0.13, ic.color)
	end,
	scroll = function(ic)
		ibox(ic, 0.2, 0.16, 0.6, 0.66, hex("#f6e3b4"), 0.06)
		ibox(ic, 0.12, 0.1, 0.76, 0.14, hex("#d8b273"), 0.5)
		ibox(ic, 0.12, 0.76, 0.76, 0.14, hex("#d8b273"), 0.5)
		for i = 0, 2 do
			ibox(ic, 0.3, 0.33 + i * 0.13, if i == 2 then 0.26 else 0.4, 0.05, hex("#a8834f"), 0.5)
		end
	end,
	egg = function(ic)
		local shell = hex("#fff1d6")
		icircle(ic, 0.5, 0.6, 0.64, shell)
		icircle(ic, 0.5, 0.38, 0.5, shell)
		ibox(ic, 0.25, 0.38, 0.5, 0.22, shell)
		icircle(ic, 0.38, 0.5, 0.12, ic.accent)
		icircle(ic, 0.62, 0.66, 0.14, ic.accent)
		icircle(ic, 0.5, 0.26, 0.09, ic.accent)
		icircle(ic, 0.36, 0.34, 0.08, WHITE, 0.2)
	end,
	paw = function(ic)
		local c = hex("#e8956b")
		ibox(ic, 0.27, 0.48, 0.46, 0.38, c, 0.5)
		icircle(ic, 0.19, 0.42, 0.19, c)
		icircle(ic, 0.37, 0.23, 0.19, c)
		icircle(ic, 0.63, 0.23, 0.19, c)
		icircle(ic, 0.81, 0.42, 0.19, c)
	end,
	flame = function(ic)
		local o, y = hex("#ff7a1a"), hex("#ffd23f")
		icircle(ic, 0.5, 0.64, 0.6, o)
		iline(ic, 0.52, 0.1, 0.3, 0.52, 0.2, o)
		iline(ic, 0.52, 0.1, 0.7, 0.55, 0.16, o)
		iline(ic, 0.52, 0.1, 0.5, 0.5, 0.24, o)
		icircle(ic, 0.5, 0.7, 0.34, y)
		iline(ic, 0.52, 0.42, 0.5, 0.66, 0.16, y)
	end,
	skull = function(ic)
		local bone = hex("#eef2f7")
		icircle(ic, 0.5, 0.42, 0.68, bone)
		ibox(ic, 0.32, 0.56, 0.36, 0.3, bone, 0.25)
		icircle(ic, 0.37, 0.46, 0.18, ic.ink)
		icircle(ic, 0.63, 0.46, 0.18, ic.ink)
		ibox(ic, 0.47, 0.58, 0.06, 0.08, ic.ink, 0.5)
		for i = 0, 2 do
			ibox(ic, 0.39 + i * 0.09, 0.74, 0.04, 0.1, ic.ink, 0.5)
		end
	end,
	hammer = function(ic)
		iline(ic, 0.22, 0.86, 0.6, 0.44, 0.11, WOOD)
		ibox(ic, 0.36, 0.27, 0.52, 0.22, STEEL, 0.15, 45)
		ibox(ic, 0.701, 0.411, 0.12, 0.22, STEEL_DARK, 0.2, 45)
	end,
	wrench = function(ic)
		iline(ic, 0.2, 0.82, 0.62, 0.4, 0.13, STEEL)
		icircle(ic, 0.64, 0.38, 0.26, STEEL)
		iline(ic, 0.64, 0.38, 0.85, 0.35, 0.13, STEEL)
		iline(ic, 0.64, 0.38, 0.67, 0.17, 0.13, STEEL)
		icircle(ic, 0.25, 0.77, 0.06, STEEL_DARK)
	end,
	music = function(ic)
		icircle(ic, 0.3, 0.74, 0.22, ic.color)
		icircle(ic, 0.7, 0.66, 0.22, ic.color)
		iline(ic, 0.39, 0.74, 0.39, 0.24, 0.08, ic.color)
		iline(ic, 0.79, 0.66, 0.79, 0.16, 0.08, ic.color)
		iline(ic, 0.39, 0.24, 0.79, 0.16, 0.12, ic.color)
	end,
	sound = function(ic)
		ibox(ic, 0.12, 0.38, 0.16, 0.24, ic.color, 0.2)
		itri(ic, 0.16, 0.2, 0.6, "left", ic.color)
		for _, r in { 0.17, 0.31 } do
			local px, py = 0, 0
			for i = 0, 4 do
				local a = math.rad(-50 + 25 * i)
				local x, y = 0.5 + r * math.cos(a), 0.5 + r * math.sin(a)
				if i > 0 then
					iline(ic, px, py, x, y, 0.07, ic.color)
				end
				px, py = x, y
			end
		end
	end,
}

local ICON_DEFAULTS: { [string]: Color3 } = {
	star = hex("#ffd23f"), heart = hex("#ff4d6d"), coin = hex("#ffc83d"), shield = hex("#5aa9ff"),
	bolt = hex("#ffe14d"), gift = hex("#ff7ab8"), info = hex("#60a5fa"), warning = hex("#fbbf24"),
	question = hex("#60a5fa"),
}

-- Words that mean an icon. Keys are lower case letters and digits only.
local ICON_ALIASES: { [string]: string } = {
	cross = "close", add = "plus", remove = "minus", tick = "check", ok = "check", done = "check", claim = "check",
	gun = "blaster", pistol = "blaster", rifle = "blaster", laser = "blaster", raygun = "blaster",
	weapon = "sword", blade = "sword", knife = "sword", dagger = "sword", katana = "sword", saber = "sword",
	heal = "potion", healing = "potion", elixir = "potion", tonic = "potion", brew = "potion", redpotion = "potion",
	healthpotion = "potion", bluepotion = "potion-blue", manapotion = "potion-blue", greenpotion = "potion-green",
	luckpotion = "potion-green", purplepotion = "potion-purple", magicpotion = "potion-purple",
	bottle = "flask", medkit = "flask", science = "flask", lab = "flask", chemical = "flask",
	health = "heart", hp = "heart", life = "heart", love = "heart", lives = "heart", like = "heart",
	gem = "crystal", diamond = "crystal", jewel = "crystal", ruby = "crystal", emerald = "crystal", sapphire = "crystal", shard = "crystal",
	cash = "coin", money = "coin", gold = "coin", robux = "coin", token = "coin", currency = "coin", buck = "coin", dollar = "coin",
	armor = "armour", chestplate = "armour", vest = "armour", defense = "shield", defence = "shield", protection = "shield", guard = "shield",
	energy = "bolt", power = "bolt", lightning = "bolt", electric = "bolt", stamina = "bolt", charge = "battery", cell = "battery",
	settings = "gear", options = "gear", cog = "gear", config = "gear", locked = "lock", secure = "lock",
	house = "home", base = "home", lobby = "home", spawn = "home",
	shop = "cart", store = "cart", buy = "cart", market = "cart",
	reward = "gift", present = "gift", bonus = "gift", pack = "gift", bundle = "gift", daily = "gift",
	crate = "chest", box = "chest", loot = "chest", treasure = "chest", lootbox = "chest",
	xp = "star", level = "star", luck = "star", favorite = "star", favourite = "star", rank = "star",
	help = "question", faq = "question", unknown = "question", random = "question", about = "info", tip = "info",
	start = "play", resume = "play", alert = "warning", danger = "warning",
	cpu = "chip", circuit = "chip", part = "chip", tech = "chip",
	pick = "pickaxe", mine = "pickaxe", mining = "pickaxe", drill = "pickaxe", dig = "pickaxe", ore = "pickaxe",
	unlock = "key", door = "key", keycard = "key",
	boost = "rocket", launch = "rocket", jetpack = "rocket", spaceship = "rocket",
	speed = "boots", boot = "boots", shoe = "boots", shoes = "boots", sneaker = "boots", run = "boots", sprint = "boots",
	vip = "crown", king = "crown", queen = "crown", royal = "crown", premium = "crown",
	collect = "magnet", attract = "magnet",
	award = "trophy", win = "trophy", winner = "trophy", wins = "trophy", leaderboard = "trophy", cup = "trophy", achievement = "trophy",
	teleport = "pin", location = "pin", map = "pin", waypoint = "pin", world = "pin", zone = "pin",
	storage = "backpack", bag = "backpack", inventory = "backpack",
	paused = "pause", leave = "exit", quit = "exit", logout = "exit",
	time = "clock", timer = "clock", hour = "clock", cooldown = "clock", countdown = "clock",
	quest = "scroll", mission = "scroll", task = "scroll", note = "scroll", letter = "scroll", recipe = "scroll", book = "scroll",
	hatch = "egg",
	pet = "paw", dog = "paw", cat = "paw", puppy = "paw", kitten = "paw", animal = "paw", companion = "paw",
	fire = "flame", burn = "flame", lava = "flame", streak = "flame", torch = "flame",
	death = "skull", dead = "skull", kill = "skull", kills = "skull", enemy = "skull", boss = "skull",
	build = "hammer", craft = "hammer", crafting = "hammer", anvil = "hammer", smith = "hammer", forge = "hammer",
	tool = "wrench", repair = "wrench", fix = "wrench", spanner = "wrench", mechanic = "wrench",
	song = "music", tune = "music", radio = "music", melody = "music",
	audio = "sound", volume = "sound", sfx = "sound", speaker = "sound", mute = "sound",
}
local POTION_TINT: { [string]: string } = {
	blue = "potion-blue", mana = "potion-blue", water = "potion-blue", ice = "potion-blue", frost = "potion-blue",
	green = "potion-green", luck = "potion-green", lucky = "potion-green", poison = "potion-green", toxic = "potion-green",
	purple = "potion-purple", magic = "potion-purple", mystery = "potion-purple", shadow = "potion-purple", void = "potion-purple",
}

local function singular(w: string): string
	if #w > 4 and string.sub(w, -3) == "ies" then
		return string.sub(w, 1, -4) .. "y"
	elseif #w > 3 and string.sub(w, -2) == "es" and ICONS[string.sub(w, 1, -3)] then
		return string.sub(w, 1, -3)
	elseif #w > 3 and string.sub(w, -1) == "s" and string.sub(w, -2) ~= "ss" then
		return string.sub(w, 1, -2)
	end
	return w
end

-- "Sword", "swords", "gun" and "Blue Potion" all resolve; nil when nothing fits.
local function resolveIcon(name: any): string?
	if typeof(name) ~= "string" then
		return nil
	end
	local key = string.gsub(string.lower(name), "[%s_]+", "-")
	if ICONS[key] then
		return key
	end
	local sq = squash(key)
	for _, k in { sq, singular(sq) } do
		if ICONS[k] then
			return k
		end
		local a = ICON_ALIASES[k]
		if a and ICONS[a] then
			return a
		end
	end
	return nil
end

-- Reads an item name: icon names first, last word first ("Fire Sword" ->
-- sword), then the alias words ("Laser Gun" -> blaster).
local function guessIcon(text: any): string?
	if typeof(text) ~= "string" then
		return nil
	end
	local words: { string } = {}
	for w in string.gmatch(string.lower(text), "%a+") do
		if #w >= 2 then
			table.insert(words, w)
		end
	end
	local found: string? = nil
	for i = #words, 1, -1 do
		local w = words[i]
		if ICONS[w] then
			found = w
		elseif ICONS[singular(w)] then
			found = singular(w)
		end
		if found then
			break
		end
	end
	if not found then
		for i = #words, 1, -1 do
			found = resolveIcon(words[i])
			if found then
				break
			end
		end
	end
	if found == "potion" or found == "flask" then
		for _, w in words do
			local tint = POTION_TINT[w]
			if tint and ICONS[tint] then
				return tint
			end
		end
	end
	return found
end
Kit.resolveIcon = resolveIcon
Kit.guessIcon = guessIcon

----------------------------------------------------------------------
-- The UI object: holds the theme and everything that must be cleaned up
----------------------------------------------------------------------

local UI = {}
UI.__index = UI
export type UI = typeof(setmetatable({} :: { theme: Theme, maid: Maid, pop: UIScale?, motion: boolean?, stagger: { GuiObject }?, cta: any }, UI))

export type ButtonProps = {
	text: string?,
	variant: string?, -- "primary" | "secondary" | "danger" | "success"
	icon: string?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	disabled: boolean?,
	layoutOrder: number?,
	name: string?,
	onClick: (() -> ())?,
}
export type ButtonHandle = {
	Root: Frame,
	Face: TextButton,
	SetDisabled: (boolean) -> (),
	SetText: (string) -> (),
	Simulate: (string) -> (), -- "hover" | "pressed" | "normal": runs the real state code
	Click: () -> (),
	GetState: () -> string,
}

function Kit.new(theme: string | Theme): UI
	local resolved: Theme
	if typeof(theme) == "table" then
		resolved = theme
	else
		resolved = themes[resolveName("theme", theme, THEME_ALIASES, Kit.themeNames)]
	end
	return setmetatable({ theme = resolved, maid = Maid.new(), pop = nil }, UI)
end

function UI.Destroy(self: UI)
	self.maid:clean()
end

local function label(ui: UI, parent: Instance, text: string, o: { [string]: any }?): any
	local th = ui.theme
	local props: { [string]: any } = {
		BackgroundTransparency = 1, Text = text, TextColor3 = th.text,
		FontFace = th.fontMedium, TextSize = th.sizeBody, BorderSizePixel = 0,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		Size = UDim2.fromScale(1, 1),
	}
	if o then
		for k, v in o do
			props[k] = v
		end
	end
	return make("TextLabel", props, parent)
end

-- Rounded fill with border, glow and top shine, from theme values.
local function skin(ui: UI, inst: any, o: { radius: number, stroke: Color3?, strokeTh: number?, strokeTr: number?, glow: boolean?, shine: boolean?, gradMul: Color3? }): any
	local th = ui.theme
	corner(inst, o.radius)
	local s: any = nil
	if o.stroke then
		s = stroke(inst, o.stroke, o.strokeTh or th.strokeThickness, o.strokeTr or 0)
	end
	if o.gradMul then
		gradient(inst, Color3.new(1, 1, 1), o.gradMul, 90)
	end
	if o.glow and th.glow then
		local g = make("Frame", {
			Name = "Glow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 4, 1, 4), Active = false,
		}, inst)
		corner(g, o.radius + 2)
		stroke(g, th.glow.color, th.glow.thickness, th.glow.transparency)
	end
	if o.shine then
		local inset = math.floor(o.radius * 0.7) + 2
		local sh = make("Frame", {
			Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
			BackgroundTransparency = th.shine.transparency, Active = false,
			Position = UDim2.fromOffset(inset, 2), Size = UDim2.new(1, -inset * 2, 0, th.shine.height),
		}, inst)
		corner(sh, 2)
	end
	return s
end

-- Soft or hard drop shadow as a frame behind a target (Frame must share the parent).
local function dropShadow(ui: UI, parent: Instance, radius: number): any
	local sh = ui.theme.shadow
	if not sh then
		return nil
	end
	local f = make("Frame", {
		Name = "Shadow", BackgroundColor3 = sh.color, BackgroundTransparency = sh.transparency,
		BorderSizePixel = 0, Active = false,
		Position = UDim2.fromOffset(sh.dx, sh.dy), Size = UDim2.fromScale(1, 1), ZIndex = 0,
	}, parent)
	corner(f, radius)
	return f
end

----------------------------------------------------------------------
-- Icon
----------------------------------------------------------------------

export type IconOpts = {
	size: number?, -- pixels (default 24)
	color: Color3?,
	accent: Color3?,
	position: UDim2?,
	anchor: Vector2?,
	layoutOrder: number?,
	outline: boolean?, -- dark outline pass (default: on for item and colour icons)
}

function UI.Icon(self: UI, parent: Instance, name: string, o: IconOpts?): Frame
	local resolved = resolveIcon(name)
	if not resolved then
		resolved = guessIcon(name) or "gift"
		warnOnce("icon:" .. tostring(name), `no icon named "{tostring(name)}", showing "{resolved}". All names: Kit.describe("icons")`)
	end
	name = resolved :: string
	local recipe = ICONS[name]
	local opts: IconOpts = o or {}
	local px = opts.size or 24
	local root: any = make("Frame", {
		Name = "Icon_" .. name, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(px, px), Position = opts.position or UDim2.new(),
		AnchorPoint = opts.anchor or Vector2.zero, LayoutOrder = opts.layoutOrder or 0, Active = false,
	}, nil)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, root)
	local color = opts.color or ICON_DEFAULTS[name] or self.theme.text
	local ic: IconCtx = {
		root = root,
		color = color,
		accent = opts.accent or self.theme.accent,
		ink = self.theme.ink,
		strokes = {},
		outline = 0,
		cut = if color.R * 0.3 + color.G * 0.59 + color.B * 0.11 < 0.45 then WHITE else self.theme.ink,
	}
	local outlined = if opts.outline == nil then OUTLINED[name] == true else opts.outline
	if outlined then
		ic.outline = OUTLINE_FRAC
		recipe(ic)
		ic.outline = 0
	end
	recipe(ic)
	local function refit()
		local w = math.max(root.AbsoluteSize.X, 1)
		for _, s in ic.strokes do
			s.inst.Thickness = math.max(1, w * s.frac)
		end
	end
	for _, s in ic.strokes do
		s.inst.Thickness = math.max(1, px * s.frac)
]====]
local function sig(s: string): string
	local h, n = 0, 0
	for i = 1, #s do
		local b = string.byte(s, i)
		if b > 32 then
			n += 1
			h = (h * 31 + b) % 2147483647
		end
	end
	return n .. ":" .. h
end
local RS = game:GetService("ReplicatedStorage")
assert(sig(CODE) == "20275:1397434464", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
local m: any = RS:FindFirstChild("UIForgerKit")
assert(m and m:IsA("ModuleScript"), "UIForgerKit: send install part 1 first")
local done = m:GetAttribute("UIForgerInstall")
if done ~= PART then
	assert(done == PART - 1, "UIForgerKit: send install part " .. ((done or 0) + 1) .. " first")
	m.Source ..= CODE
	m:SetAttribute("UIForgerInstall", PART)
end
local msg = "UIForgerKit install part " .. PART .. " of " .. PARTS .. " OK. Now send part " .. (PART + 1) .. "."
print(msg)
return msg
