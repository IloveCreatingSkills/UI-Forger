--!strict
--[[
	UIForgerKit 0.4.0 (UI Forger, Route C: Luau UI, no images)

	One ModuleScript. Put it anywhere a LocalScript can require it.
	Everything is built from Frames, UICorner, UIStroke, UIGradient and
	TextLabels. No image assets, nothing is uploaded.

		local Kit = require(path.to.UIForgerKit)
		local handle = Kit.mount(playerGui, { theme = "neon", screen = "inventory" })
		-- later: handle.Destroy()
		Kit.demo("shop", "glass")   -- zero data, mounts into the local PlayerGui

	Themes:  neon, cartoon-outline, glass, flat-modern
	Screens: shop, inventory, settings, hud, confirm
	Parts:   Kit.new(theme) gives Window, Button, IconButton, SlotGrid,
	         TabBar, ProgressBar, Toggle, Slider, StatRow, Divider, Badge,
	         ConfirmDialog, Icon. ui:Destroy() cleans up everything.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Kit = {}
Kit.Version = "0.4.0"

local MIN_TOUCH = 44 -- smallest tap target in pixels

----------------------------------------------------------------------
-- Types
----------------------------------------------------------------------

export type Theme = {
	name: string,
	backdrop: Color3,
	backdropEnd: Color3,
	panel: Color3,
	panelTransparency: number,
	plate: Color3,
	plateTransparency: number,
	field: Color3,
	fieldTransparency: number,
	surface: Color3,
	surfaceHover: Color3,
	surfacePressed: Color3,
	surfaceTransparency: number,
	surfaceHoverTransparency: number,
	gradMul: Color3?, -- multiplies the face from the top (white) to the bottom
	secondary: Color3,
	secondaryHover: Color3,
	secondaryPressed: Color3,
	danger: Color3,
	success: Color3,
	accent: Color3,
	knob: Color3,
	text: Color3,
	textOnSurface: Color3,
	textDim: Color3,
	fieldText: Color3, -- text colour on top of `field` fills
	fieldTextDim: Color3,
	ink: Color3, -- dark colour for glyphs drawn on bright fills
	strokeColor: Color3,
	strokeThickness: number,
	strokeTransparency: number,
	panelStroke: Color3,
	slotStroke: Color3,
	radius: number,
	panelRadius: number,
	glow: { color: Color3, transparency: number, thickness: number }?,
	shadow: { dx: number, dy: number, color: Color3, transparency: number }?,
	shine: { transparency: number, height: number },
	fontBold: Font,
	fontMedium: Font,
	fontRegular: Font,
	sizeTitle: number,
	sizeBody: number,
	sizeSmall: number,
	rarity: { [string]: Color3 },
}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local RARITY: { [string]: Color3 } = {
	common = hex("#9aa5b1"),
	uncommon = hex("#4ade80"),
	rare = hex("#38bdf8"),
	epic = hex("#c084fc"),
	legendary = hex("#fbbf24"),
}

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local function gotham(weight: Enum.FontWeight): Font
	return Font.new(GOTHAM, weight, Enum.FontStyle.Normal)
end

local themes: { [string]: Theme } = {
	["neon"] = {
		name = "neon",
		backdrop = hex("#071329"), backdropEnd = hex("#030814"),
		panel = hex("#0b2150"), panelTransparency = 0.04,
		plate = hex("#10306a"), plateTransparency = 0,
		field = hex("#06173a"), fieldTransparency = 0,
		surface = hex("#1f4f9e"), surfaceHover = hex("#2d68c4"), surfacePressed = hex("#0e2a5c"),
		surfaceTransparency = 0, surfaceHoverTransparency = 0,
		gradMul = Color3.fromRGB(150, 170, 190),
		secondary = hex("#0e2a5c"), secondaryHover = hex("#163a7a"), secondaryPressed = hex("#081a3b"),
		danger = hex("#ff4d6d"), success = hex("#34f5a0"), accent = hex("#22e6ff"),
		knob = hex("#e6fbff"), text = hex("#e6fbff"), textOnSurface = hex("#e6fbff"),
		textDim = hex("#8fb4d8"), ink = hex("#04122b"),
		fieldText = hex("#e6fbff"), fieldTextDim = hex("#8fb4d8"),
		strokeColor = hex("#22e6ff"), strokeThickness = 2, strokeTransparency = 0,
		panelStroke = hex("#22e6ff"), slotStroke = hex("#1c6fa8"),
		radius = 6, panelRadius = 10,
		glow = { color = hex("#22e6ff"), transparency = 0.72, thickness = 5 },
		shadow = nil,
		shine = { transparency = 0.88, height = 1 },
		fontBold = gotham(Enum.FontWeight.Bold), fontMedium = gotham(Enum.FontWeight.Medium),
		fontRegular = gotham(Enum.FontWeight.Regular),
		sizeTitle = 20, sizeBody = 16, sizeSmall = 14,
		rarity = RARITY,
	},
	["cartoon-outline"] = {
		name = "cartoon-outline",
		backdrop = hex("#6cc4ff"), backdropEnd = hex("#b7e6ff"),
		panel = hex("#fff0cf"), panelTransparency = 0,
		plate = hex("#ffb62e"), plateTransparency = 0,
		field = hex("#7a4a2e"), fieldTransparency = 0,
		surface = hex("#ffd75e"), surfaceHover = hex("#ffe488"), surfacePressed = hex("#f0a31c"),
		surfaceTransparency = 0, surfaceHoverTransparency = 0,
		gradMul = Color3.fromRGB(255, 190, 120),
		secondary = hex("#ffffff"), secondaryHover = hex("#fff6dd"), secondaryPressed = hex("#ead9b0"),
		danger = hex("#ff5a5a"), success = hex("#4ade80"), accent = hex("#4ade80"),
		knob = hex("#ffffff"), text = hex("#3b2314"), textOnSurface = hex("#3b2314"),
		textDim = hex("#7a5a44"), ink = hex("#3b2314"),
		fieldText = hex("#fff0cf"), fieldTextDim = hex("#e6cfa8"),
		strokeColor = hex("#3b2314"), strokeThickness = 3, strokeTransparency = 0,
		panelStroke = hex("#3b2314"), slotStroke = hex("#3b2314"),
		radius = 12, panelRadius = 16,
		glow = nil,
		shadow = { dx = 0, dy = 4, color = hex("#3b2314"), transparency = 0.45 },
		shine = { transparency = 0.45, height = 3 },
		fontBold = gotham(Enum.FontWeight.Heavy), fontMedium = gotham(Enum.FontWeight.Bold),
		fontRegular = gotham(Enum.FontWeight.Medium),
		sizeTitle = 22, sizeBody = 17, sizeSmall = 14,
		rarity = RARITY,
	},
	["glass"] = {
		name = "glass",
		backdrop = hex("#5b3cc4"), backdropEnd = hex("#1fa2ff"),
		panel = hex("#ffffff"), panelTransparency = 0.74,
		plate = hex("#ffffff"), plateTransparency = 0.78,
		field = hex("#0b1228"), fieldTransparency = 0.62,
		surface = hex("#7dd3fc"), surfaceHover = hex("#a5e3ff"), surfacePressed = hex("#4cb9ee"),
		surfaceTransparency = 0.3, surfaceHoverTransparency = 0.15,
		gradMul = nil,
		secondary = hex("#ffffff"), secondaryHover = hex("#ffffff"), secondaryPressed = hex("#ffffff"),
		danger = hex("#ff6b81"), success = hex("#6ee7b7"), accent = hex("#7dd3fc"),
		knob = hex("#ffffff"), text = hex("#ffffff"), textOnSurface = hex("#0b1228"),
		textDim = hex("#d6e4ff"), ink = hex("#0b1228"),
		fieldText = hex("#ffffff"), fieldTextDim = hex("#d6e4ff"),
		strokeColor = hex("#ffffff"), strokeThickness = 1, strokeTransparency = 0.45,
		panelStroke = hex("#ffffff"), slotStroke = hex("#ffffff"),
		radius = 10, panelRadius = 16,
		glow = nil,
		shadow = { dx = 0, dy = 4, color = hex("#000000"), transparency = 0.82 },
		shine = { transparency = 0.55, height = 1 },
		fontBold = gotham(Enum.FontWeight.SemiBold), fontMedium = gotham(Enum.FontWeight.Medium),
		fontRegular = gotham(Enum.FontWeight.Regular),
		sizeTitle = 20, sizeBody = 16, sizeSmall = 14,
		rarity = RARITY,
	},
	["flat-modern"] = {
		name = "flat-modern",
		backdrop = hex("#0f172a"), backdropEnd = hex("#020617"),
		panel = hex("#1e293b"), panelTransparency = 0,
		plate = hex("#273449"), plateTransparency = 0,
		field = hex("#0f172a"), fieldTransparency = 0,
		surface = hex("#3b82f6"), surfaceHover = hex("#5b98f8"), surfacePressed = hex("#2c6ad8"),
		surfaceTransparency = 0, surfaceHoverTransparency = 0,
		gradMul = nil,
		secondary = hex("#334155"), secondaryHover = hex("#42526a"), secondaryPressed = hex("#273449"),
		danger = hex("#ef4444"), success = hex("#22c55e"), accent = hex("#38bdf8"),
		knob = hex("#f1f5f9"), text = hex("#f8fafc"), textOnSurface = hex("#ffffff"),
		textDim = hex("#94a3b8"), ink = hex("#0f172a"),
		fieldText = hex("#f8fafc"), fieldTextDim = hex("#94a3b8"),
		strokeColor = hex("#2d63c9"), strokeThickness = 1, strokeTransparency = 0,
		panelStroke = hex("#334155"), slotStroke = hex("#334155"),
		radius = 8, panelRadius = 12,
		glow = nil,
		shadow = { dx = 0, dy = 3, color = hex("#000000"), transparency = 0.6 },
		shine = { transparency = 0.82, height = 1 },
		fontBold = gotham(Enum.FontWeight.SemiBold), fontMedium = gotham(Enum.FontWeight.Medium),
		fontRegular = gotham(Enum.FontWeight.Regular),
		sizeTitle = 20, sizeBody = 16, sizeSmall = 14,
		rarity = RARITY,
	},
}
Kit.themes = themes
Kit.themeNames = { "neon", "cartoon-outline", "glass", "flat-modern" }
Kit.screens = { "shop", "inventory", "settings", "hud", "confirm" }
Kit.iconNames = {
	"close", "plus", "minus", "check", "arrow-up", "arrow-down", "arrow-left", "arrow-right",
	"star", "heart", "shield", "coin", "gear", "lock", "bolt", "home", "cart", "gift", "info", "play",
	"blaster", "sword", "flask", "chip", "crystal", "battery", "armour", "warning",
}

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------

local function make(class: string, props: { [string]: any }?, parent: Instance?): any
	local inst: any = Instance.new(class)
	if props then
		for key, value in props do
			inst[key] = value
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent: Instance, radius: number): any
	return make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function pad(parent: Instance, l: number, t: number, r: number, b: number): any
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b),
	}, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number): any
	return make("UIStroke", {
		Color = color, Thickness = thickness, Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function gradient(parent: Instance, c0: Color3, c1: Color3, rotation: number): any
	return make("UIGradient", { Color = ColorSequence.new(c0, c1), Rotation = rotation }, parent)
end

local function list(parent: Instance, vertical: boolean, gap: number): any
	return make("UIListLayout", {
		FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

local function lighten(c: Color3, a: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), a)
end
local function darken(c: Color3, a: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), a)
end

local TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function tween(inst: Instance, props: { [string]: any }, info: TweenInfo?)
	TweenService:Create(inst, info or TWEEN, props):Play()
end

----------------------------------------------------------------------
-- Maid: collects connections and instances so Destroy cleans everything
----------------------------------------------------------------------

local Maid = {}
Maid.__index = Maid
export type Maid = typeof(setmetatable({} :: { items: { any } }, Maid))

function Maid.new(): Maid
	return setmetatable({ items = {} }, Maid)
end

function Maid.give(self: Maid, item: any): any
	table.insert(self.items, item)
	return item
end

function Maid.clean(self: Maid)
	local items = self.items
	self.items = {}
	for _, item in items do
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			item:Destroy()
		elseif kind == "function" then
			item()
		end
	end
end

----------------------------------------------------------------------
-- Icons: shapes only (Frames, UICorner, UIStroke). Everything is laid out
-- on a unit square (0..1) so one recipe fits any size.
----------------------------------------------------------------------

type IconCtx = {
	root: Frame,
	color: Color3,
	accent: Color3,
	ink: Color3,
	strokes: { { inst: any, frac: number } },
	outline: number, -- > 0 while drawing the dark outline pass: every shape grows by this much
}

-- Item and colour icons get a dark outline pass first, so pale shapes read on
-- light fills (cream panels, glass buttons) as well as on dark wells.
local OUTLINE_FRAC = 0.05
local OUTLINED: { [string]: boolean } = {
	blaster = true, sword = true, flask = true, chip = true, crystal = true, battery = true, armour = true,
	shield = true, heart = true, star = true, coin = true, bolt = true, gift = true, warning = true,
}

local function ibox(ic: IconCtx, x: number, y: number, w: number, h: number, color: Color3, round: number?, rot: number?, alpha: number?): any
	local o = ic.outline
	if o > 0 then
		x, y, w, h, color, alpha = x - o, y - o, w + o * 2, h + o * 2, ic.ink, 0
	end
	local f = make("Frame", {
		BackgroundColor3 = color, BackgroundTransparency = alpha or 0, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x + w / 2, y + h / 2),
		Size = UDim2.fromScale(w, h), Rotation = rot or 0,
	}, ic.root)
	if round and round > 0 then
		make("UICorner", { CornerRadius = UDim.new(round, 0) }, f)
	end
	return f
end

local function icircle(ic: IconCtx, cx: number, cy: number, d: number, color: Color3, alpha: number?): any
	return ibox(ic, cx - d / 2, cy - d / 2, d, d, color, 0.5, 0, alpha)
end

local function iline(ic: IconCtx, x1: number, y1: number, x2: number, y2: number, th: number, color: Color3, alpha: number?): any
	if ic.outline > 0 then
		th, color, alpha = th + ic.outline * 2, ic.ink, 0
	end
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	local f = make("Frame", {
		BackgroundColor3 = color, BackgroundTransparency = alpha or 0, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2),
		Size = UDim2.fromScale(len + th, th), Rotation = math.deg(math.atan2(dy, dx)),
	}, ic.root)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	return f
end

-- Outline shape: a hollow frame whose UIStroke thickness follows the icon size.
local function iring(ic: IconCtx, x: number, y: number, w: number, h: number, frac: number, color: Color3, round: number, alpha: number?): any
	local o = ic.outline
	if o > 0 then
		x, y, w, h, frac, color, alpha = x - o, y - o, w + o * 2, h + o * 2, frac + o * 2, ic.ink, 0
	end
	local f = make("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x + w / 2, y + h / 2),
		Size = UDim2.fromScale(w - frac * 2, h - frac * 2),
	}, ic.root)
	make("UICorner", { CornerRadius = UDim.new(round, 0) }, f)
	local s = stroke(f, color, 2, alpha or 0)
	table.insert(ic.strokes, { inst = s, frac = frac })
	return f
end

-- Triangle with a 90 degree tip made by clipping a rotated square.
local function itri(ic: IconCtx, x: number, y: number, w: number, dir: string, color: Color3, alpha: number?): any
	local horizontal = dir == "left" or dir == "right"
	local o = ic.outline
	if o > 0 then
		-- offset a right-angled triangle by o: base edge moves o, the tip o * sqrt(2)
		local grow = o * (1 + math.sqrt(2))
		if horizontal then
			y, w = y - grow, w + grow * 2
			x = if dir == "right" then x - o else x - (grow - o)
		else
			x, w = x - grow, w + grow * 2
			y = if dir == "down" then y - o else y - (grow - o)
		end
		color, alpha = ic.ink, 0
	end
	local cw, ch = if horizontal then w / 2 else w, if horizontal then w else w / 2
	local clip = make("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
		Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(cw, ch),
	}, ic.root)
	local s = w / math.sqrt(2)
	local px, py = 0.5, 0.5
	if dir == "up" then py = 1 elseif dir == "down" then py = 0 elseif dir == "right" then px = 0 else px = 1 end
	local d = make("Frame", {
		BackgroundColor3 = color, BackgroundTransparency = alpha or 0, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(px, py),
		Size = UDim2.fromScale(s / cw, s / ch), Rotation = 45,
	}, clip)
	make("UICorner", { CornerRadius = UDim.new(0.14, 0) }, d)
	return clip
end

local function rot(x: number, y: number, k: number): (number, number)
	if k == 1 then return 1 - y, x end -- down
	if k == 2 then return 1 - x, 1 - y end -- left
	if k == 3 then return y, 1 - x end -- up
	return x, y
end

local function arrow(ic: IconCtx, k: number)
	local function l(x1: number, y1: number, x2: number, y2: number)
		local a, b = rot(x1, y1, k)
		local c, d = rot(x2, y2, k)
		iline(ic, a, b, c, d, 0.13, ic.color)
	end
	l(0.18, 0.5, 0.8, 0.5)
	l(0.8, 0.5, 0.54, 0.24)
	l(0.8, 0.5, 0.54, 0.76)
end

local STEEL, STEEL_DARK = hex("#b6c4d4"), hex("#6b7c93")
local ICONS: { [string]: (IconCtx) -> () } = {
	close = function(ic)
		iline(ic, 0.27, 0.27, 0.73, 0.73, 0.13, ic.color)
		iline(ic, 0.73, 0.27, 0.27, 0.73, 0.13, ic.color)
	end,
	plus = function(ic)
		iline(ic, 0.22, 0.5, 0.78, 0.5, 0.13, ic.color)
		iline(ic, 0.5, 0.22, 0.5, 0.78, 0.13, ic.color)
	end,
	minus = function(ic)
		iline(ic, 0.22, 0.5, 0.78, 0.5, 0.13, ic.color)
	end,
	check = function(ic)
		iline(ic, 0.22, 0.52, 0.42, 0.72, 0.14, ic.color)
		iline(ic, 0.42, 0.72, 0.8, 0.3, 0.14, ic.color)
	end,
	["arrow-right"] = function(ic) arrow(ic, 0) end,
	["arrow-down"] = function(ic) arrow(ic, 1) end,
	["arrow-left"] = function(ic) arrow(ic, 2) end,
	["arrow-up"] = function(ic) arrow(ic, 3) end,
	star = function(ic)
		local px: { number }, py: { number } = {}, {}
		for i = 0, 4 do
			local a = math.rad(-90 + 72 * i)
			px[i + 1], py[i + 1] = 0.5 + 0.4 * math.cos(a), 0.55 + 0.4 * math.sin(a)
		end
		for i = 1, 5 do
			local j = (i + 1) % 5 + 1
			iline(ic, px[i], py[i], px[j], py[j], 0.15, ic.color)
		end
		icircle(ic, 0.5, 0.55, 0.36, ic.color)
		icircle(ic, 0.44, 0.47, 0.1, Color3.new(1, 1, 1), 0.55)
	end,
	heart = function(ic)
		ibox(ic, 0.3, 0.34, 0.4, 0.4, ic.color, 0.06, 45)
		icircle(ic, 0.358, 0.4, 0.42, ic.color)
		icircle(ic, 0.642, 0.4, 0.42, ic.color)
		icircle(ic, 0.3, 0.32, 0.1, Color3.new(1, 1, 1), 0.55)
	end,
	shield = function(ic)
		-- heater shield: rim, lighter inner face, centre ridge and a boss
		-- box top + a 45 degree square for the point, so the outline pass stays even
		local rim = darken(ic.color, 0.28)
		local outer, inner = 0.33 * math.sqrt(2), 0.25 * math.sqrt(2)
		ibox(ic, 0.17, 0.1, 0.66, 0.42, rim, 0.16)
		ibox(ic, 0.5 - outer / 2, 0.5 - outer / 2, outer, outer, rim, 0.12, 45)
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
		icircle(ic, 0.5, 0.62, 0.12, ic.ink, 0.25)
		iline(ic, 0.5, 0.62, 0.5, 0.76, 0.06, ic.ink, 0.25)
	end,
	bolt = function(ic)
		iline(ic, 0.62, 0.1, 0.3, 0.54, 0.15, ic.color)
		iline(ic, 0.3, 0.54, 0.7, 0.46, 0.15, ic.color)
		iline(ic, 0.7, 0.46, 0.38, 0.9, 0.15, ic.color)
	end,
	home = function(ic)
		ibox(ic, 0.22, 0.44, 0.56, 0.42, ic.color, 0.08)
		itri(ic, 0.1, 0.1, 0.8, "up", ic.color)
		ibox(ic, 0.43, 0.58, 0.14, 0.28, ic.ink, 0.15, 0, 0.3)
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
		icircle(ic, 0.5, 0.3, 0.11, ic.ink)
		ibox(ic, 0.45, 0.43, 0.1, 0.33, ic.ink, 0.4)
	end,
	play = function(ic)
		itri(ic, 0.3, 0.16, 0.68, "right", ic.color)
	end,
	warning = function(ic)
		ibox(ic, 0.2, 0.2, 0.6, 0.6, ic.color, 0.16, 45)
		ibox(ic, 0.46, 0.3, 0.08, 0.24, ic.ink, 0.5)
		icircle(ic, 0.5, 0.65, 0.09, ic.ink)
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
}

local ICON_DEFAULTS: { [string]: Color3 } = {
	star = hex("#ffd23f"), heart = hex("#ff4d6d"), coin = hex("#ffc83d"), shield = hex("#5aa9ff"),
	bolt = hex("#ffe14d"), gift = hex("#ff7ab8"), info = hex("#60a5fa"), warning = hex("#fbbf24"),
}

----------------------------------------------------------------------
-- The UI object: holds the theme and everything that must be cleaned up
----------------------------------------------------------------------

local UI = {}
UI.__index = UI
export type UI = typeof(setmetatable({} :: { theme: Theme, maid: Maid }, UI))

export type ButtonProps = {
	text: string?,
	variant: string?, -- "primary" | "secondary" | "danger"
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
	if typeof(theme) == "string" then
		local found = themes[theme]
		if not found then
			error(`UIForgerKit: unknown theme "{theme}". Use one of: {table.concat(Kit.themeNames, ", ")}`, 2)
		end
		resolved = found
	else
		resolved = theme
	end
	return setmetatable({ theme = resolved, maid = Maid.new() }, UI)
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
	local recipe = ICONS[name]
	if not recipe then
		error(`UIForgerKit: unknown icon "{name}"`, 2)
	end
	local opts: IconOpts = o or {}
	local px = opts.size or 24
	local root: any = make("Frame", {
		Name = "Icon_" .. name, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(px, px), Position = opts.position or UDim2.new(),
		AnchorPoint = opts.anchor or Vector2.zero, LayoutOrder = opts.layoutOrder or 0, Active = false,
	}, nil)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, root)
	local ic: IconCtx = {
		root = root,
		color = opts.color or ICON_DEFAULTS[name] or self.theme.text,
		accent = opts.accent or self.theme.accent,
		ink = self.theme.ink,
		strokes = {},
		outline = 0,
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
	end
	if #ic.strokes > 0 then
		self.maid:give(root:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	end
	root.Parent = parent
	return root
end

----------------------------------------------------------------------
-- Button and IconButton
----------------------------------------------------------------------

type Palette = { n: Color3, h: Color3, p: Color3, d: Color3, tn: number, th: number, text: Color3, gradMul: Color3? }

local function paletteFor(th: Theme, variant: string): Palette
	local glass = th.name == "glass"
	if variant == "danger" then
		local d = th.danger
		return { n = d, h = lighten(d, 0.18), p = darken(d, 0.25), d = d:Lerp(th.panel, 0.7),
			tn = if glass then 0.25 else 0, th = if glass then 0.1 else 0,
			text = if th.name == "cartoon-outline" then Color3.new(1, 1, 1) else th.textOnSurface,
			gradMul = th.gradMul }
	elseif variant == "secondary" then
		return { n = th.secondary, h = th.secondaryHover, p = th.secondaryPressed, d = th.secondary,
			tn = if glass then 0.86 else 0, th = if glass then 0.74 else 0, text = th.text, gradMul = nil }
	end
	return { n = th.surface, h = th.surfaceHover, p = th.surfacePressed,
		d = th.surface:Lerp(Color3.fromRGB(110, 114, 124), 0.75),
		tn = th.surfaceTransparency, th = th.surfaceHoverTransparency, text = th.textOnSurface, gradMul = th.gradMul }
end

local function buildButton(self: UI, parent: Instance, props: ButtonProps, iconOnly: boolean): ButtonHandle
	local th = self.theme
	local variant = props.variant or "primary"
	local pal = paletteFor(th, variant)
	local dy = if th.shadow then math.max(th.shadow.dy - 1, 0) else 0
	local size = props.size or (if iconOnly then UDim2.fromOffset(MIN_TOUCH, MIN_TOUCH + dy) else UDim2.new(1, 0, 0, MIN_TOUCH + 4 + dy))

	local root: any = make("Frame", {
		Name = props.name or (if iconOnly then "IconButton" else "Button"), BackgroundTransparency = 1,
		Size = size, Position = props.position or UDim2.new(), AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.layoutOrder or 0,
	}, nil)
	local shadow = make("Frame", {
		Name = "Shadow", BackgroundColor3 = if th.shadow then th.shadow.color else Color3.new(), BackgroundTransparency = if th.shadow then th.shadow.transparency else 1,
		BorderSizePixel = 0, Active = false, Position = UDim2.fromOffset(0, dy), Size = UDim2.new(1, 0, 1, -dy),
	}, root)
	corner(shadow, th.radius)
	local face: any = make("TextButton", {
		Name = "Face", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		BackgroundColor3 = pal.n, BackgroundTransparency = pal.tn,
		Position = UDim2.new(), Size = UDim2.new(1, 0, 1, -dy), ClipsDescendants = false,
	}, root)
	local strokeInst = skin(self, face, {
		radius = th.radius, stroke = if variant == "secondary" and th.name ~= "cartoon-outline" and th.name ~= "neon" then th.slotStroke else th.strokeColor,
		strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency, glow = variant ~= "secondary", shine = true, gradMul = pal.gradMul,
	})
	local scale = make("UIScale", { Scale = 1 }, face)
	local content = make("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Active = false }, face)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}, content)
	pad(content, 8, 0, 8, 0)
	local iconColor = if variant == "secondary" then th.text else pal.text
	if props.icon then
		-- icon-only buttons: glyph about half the button, never under 24 px
		local glyph = 22
		if iconOnly then
			local sz = props.size
			glyph = if sz then math.max(24, math.floor(math.min(sz.X.Offset, sz.Y.Offset - dy) * 0.52)) else 24
		end
		self:Icon(content, props.icon, { size = glyph, color = iconColor, accent = th.accent })
	end
	local text: any = nil
	if props.text and not iconOnly then
		text = label(self, content, props.text, {
			Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = th.fontBold,
			TextColor3 = pal.text, LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Center,
		})
		if th.name == "neon" or th.name == "glass" then
			text.TextStrokeColor3 = th.ink
			text.TextStrokeTransparency = 0.7
		end
	end

	local hover, down, disabled = false, false, props.disabled == true
	local state = "normal"
	local function apply(s: string)
		state = s
		face:SetAttribute("State", s)
		local col, tr, sc, py = pal.n, pal.tn, 1, 0
		if s == "hover" then
			col, tr, sc = pal.h, pal.th, 1.02
		elseif s == "pressed" then
			col, tr, sc, py = pal.p, pal.tn, if dy > 0 then 1 else 0.97, if dy > 0 then dy - 1 else 0
		elseif s == "disabled" then
			col, tr = pal.d, math.min(pal.tn + 0.25, 0.95)
		end
		tween(face, { BackgroundColor3 = col, BackgroundTransparency = tr, Position = UDim2.fromOffset(0, py) })
		tween(scale, { Scale = sc })
		if strokeInst then
			local bright = th.glow ~= nil and s == "hover"
			tween(strokeInst, { Transparency = if s == "disabled" then 0.7 else if bright then 0 else th.strokeTransparency })
		end
		if text then
			text.TextTransparency = if s == "disabled" then 0.45 else 0
		end
	end
	local function refresh()
		if disabled then apply("disabled") elseif down then apply("pressed") elseif hover then apply("hover") else apply("normal") end
	end
	local function click()
		if not disabled and props.onClick then
			props.onClick()
		end
	end
	face.MouseEnter:Connect(function() hover = true; refresh() end)
	face.MouseLeave:Connect(function() hover = false; down = false; refresh() end)
	face.MouseButton1Down:Connect(function() down = true; refresh() end)
	face.MouseButton1Up:Connect(function() down = false; refresh() end)
	face.SelectionGained:Connect(function() hover = true; refresh() end)
	face.SelectionLost:Connect(function() hover = false; refresh() end)
	face.Activated:Connect(click)
	face.Interactable = not disabled
	if disabled then
		apply("disabled")
	else
		face:SetAttribute("State", "normal")
	end
	root.Parent = parent
	local handle: ButtonHandle = {
		Root = root, Face = face,
		SetDisabled = function(v: boolean) disabled = v; face.Interactable = not v; refresh() end,
		SetText = function(t: string) if text then text.Text = t end end,
		Simulate = function(s: string)
			hover, down = s == "hover" or s == "pressed", s == "pressed"
			refresh()
		end,
		Click = click,
		GetState = function() return state end,
	}
	return handle
end

function UI.Button(self: UI, parent: Instance, props: ButtonProps): ButtonHandle
	return buildButton(self, parent, props, false)
end

function UI.IconButton(self: UI, parent: Instance, props: ButtonProps): ButtonHandle
	return buildButton(self, parent, props, true)
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------

export type WindowProps = {
	title: string?,
	size: UDim2?,
	maxSize: Vector2?,
	minSize: Vector2?,
	position: UDim2?,
	onClose: (() -> ())?,
	closable: boolean?,
	name: string?,
}
export type WindowHandle = {
	Root: Frame, Panel: Frame, Plate: Frame, Body: Frame, Title: TextLabel, Close: ButtonHandle?,
}

function UI.Window(self: UI, parent: Instance, props: WindowProps): WindowHandle
	local th = self.theme
	local root: any = make("Frame", {
		Name = props.name or "Window", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.position or UDim2.fromScale(0.5, 0.5), Size = props.size or UDim2.fromScale(0.92, 0.88),
	}, parent)
	make("UISizeConstraint", { MinSize = props.minSize or Vector2.new(300, 240), MaxSize = props.maxSize or Vector2.new(840, 600) }, root)
	local sh = dropShadow(self, root, th.panelRadius)
	if sh then
		sh.Size = UDim2.fromScale(1, 1)
		sh.Position = UDim2.fromOffset(th.shadow and th.shadow.dx or 0, (th.shadow and th.shadow.dy or 0) + 2)
	end
	local panel: any = make("Frame", {
		Name = "Panel", BackgroundColor3 = th.panel, BackgroundTransparency = th.panelTransparency,
		BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = true,
	}, root)
	skin(self, panel, { radius = th.panelRadius, stroke = th.panelStroke, strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency, glow = true, shine = false })
	local plate: any = make("Frame", {
		Name = "Plate", BackgroundColor3 = th.plate, BackgroundTransparency = th.plateTransparency,
		BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 52),
	}, panel)
	skin(self, plate, { radius = th.radius + 2, stroke = if th.name == "cartoon-outline" then th.strokeColor else nil, strokeTh = th.strokeThickness, shine = true })
	local title = label(self, plate, props.title or "", {
		Name = "Title", Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -72, 1, 0),
		FontFace = th.fontBold, TextSize = th.sizeTitle, TextColor3 = if th.name == "cartoon-outline" then th.ink else th.text,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local closeHandle: ButtonHandle? = nil
	if props.closable ~= false then
		closeHandle = self:IconButton(plate, {
			icon = "close", variant = "danger", name = "Close", anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -4, 0.5, 0), size = UDim2.fromOffset(MIN_TOUCH, MIN_TOUCH),
			onClick = props.onClose,
		})
	end
	local body: any = make("Frame", {
		Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 70), Size = UDim2.new(1, -24, 1, -82),
	}, panel)
	-- Short screens (landscape phones): the window takes more of the screen and
	-- the title plate gets 8 px shorter, so the body keeps room for content.
	local host: any = parent
	if host:IsA("GuiBase2d") then
		local function fit()
			local ph = host.AbsoluteSize.Y
			if ph <= 0 then return end
			local short = ph < 460
			if not props.size then
				root.Size = if short then UDim2.fromScale(0.94, 0.94) else UDim2.fromScale(0.92, 0.88)
			end
			plate.Size = UDim2.new(1, -16, 0, if short then 44 else 52)
			body.Position = UDim2.fromOffset(12, if short then 60 else 70)
			body.Size = UDim2.new(1, -24, 1, if short then -70 else -82)
		end
		self.maid:give(host:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
		fit()
	end
	return { Root = root, Panel = panel, Plate = plate, Body = body, Title = title, Close = closeHandle }
end

----------------------------------------------------------------------
-- Small pieces: Divider, Badge, StatRow, ProgressBar
----------------------------------------------------------------------

function UI.Divider(self: UI, parent: Instance, layoutOrder: number?): Frame
	local th = self.theme
	local f: any = make("Frame", {
		Name = "Divider", BackgroundColor3 = if th.name == "cartoon-outline" then th.strokeColor else th.textDim,
		BackgroundTransparency = if th.name == "cartoon-outline" then 0.6 else 0.7, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, if th.name == "cartoon-outline" then 2 else 1), LayoutOrder = layoutOrder or 0,
	}, parent)
	return f
end

function UI.Badge(self: UI, parent: Instance, text: string, color: Color3?, layoutOrder: number?): Frame
	local th = self.theme
	local f: any = make("Frame", {
		Name = "Badge", BackgroundColor3 = color or th.accent, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 22), LayoutOrder = layoutOrder or 0,
	}, parent)
	corner(f, 11)
	if th.name == "cartoon-outline" then
		stroke(f, th.strokeColor, 2, 0)
	end
	pad(f, 9, 0, 9, 0)
	label(self, f, text, {
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), FontFace = th.fontBold,
		TextSize = th.sizeSmall, TextColor3 = th.ink, TextXAlignment = Enum.TextXAlignment.Center,
	})
	return f
end

export type StatRowHandle = { Root: Frame, Value: TextLabel }
function UI.StatRow(self: UI, parent: Instance, text: string, value: string, o: { icon: string?, color: Color3?, layoutOrder: number?, onField: boolean? }?): StatRowHandle
	local th = self.theme
	local opts = o or {}
	local row: any = make("Frame", {
		Name = "StatRow", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = opts.layoutOrder or 0,
	}, parent)
	local x = 0
	if opts.icon then
		self:Icon(row, opts.icon, { size = 20, position = UDim2.new(0, 0, 0.5, 0), anchor = Vector2.new(0, 0.5) })
		x = 28
	end
	label(self, row, text, { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0.6, -x, 1, 0), TextColor3 = if opts.onField then th.fieldTextDim else th.textDim, TextSize = th.sizeBody - 1 })
	local v = label(self, row, value, {
		Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, FontFace = th.fontBold, TextColor3 = opts.color or (if opts.onField then th.fieldText else th.text),
	})
	return { Root = row, Value = v }
end

export type ProgressProps = { value: number?, color: Color3?, text: string?, height: number?, size: UDim2?, layoutOrder: number?, name: string? }
export type ProgressHandle = { Root: Frame, Fill: Frame, Label: TextLabel, Set: (number, string?) -> () }
function UI.ProgressBar(self: UI, parent: Instance, props: ProgressProps): ProgressHandle
	local th = self.theme
	local h = props.height or 22
	local color = props.color or th.accent
	local track: any = make("Frame", {
		Name = props.name or "ProgressBar", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
		Size = props.size or UDim2.new(1, 0, 0, h), LayoutOrder = props.layoutOrder or 0,
	}, parent)
	local r = math.min(th.radius, h / 2)
	skin(self, track, { radius = r, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 2 else 1, strokeTr = if th.name == "glass" then 0.5 else 0.2 })
	pad(track, 3, 3, 3, 3)
	local fill: any = make("Frame", {
		Name = "Fill", BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.new(math.clamp(props.value or 0, 0, 1), 0, 1, 0),
	}, track)
	corner(fill, math.max(r - 2, 2))
	gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170), 90)
	if th.glow then
		stroke(fill, color, 1, 0.5)
	end
	local txt = label(self, track, props.text or "", {
		Name = "Label", Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, FontFace = th.fontBold,
		TextSize = math.max(th.sizeSmall - 2, 12), TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.5,
		TextStrokeColor3 = Color3.new(0, 0, 0), ZIndex = 3,
	})
	local handle: ProgressHandle = {
		Root = track, Fill = fill, Label = txt,
		Set = function(v: number, t: string?)
			tween(fill, { Size = UDim2.new(math.clamp(v, 0, 1), 0, 1, 0) }, TweenInfo.new(0.25, Enum.EasingStyle.Quad))
			if t then txt.Text = t end
		end,
	}
	return handle
end

----------------------------------------------------------------------
-- Toggle, Slider, TabBar
----------------------------------------------------------------------

export type ToggleHandle = { Root: TextButton, Set: (boolean, boolean?) -> (), Get: () -> boolean }
function UI.Toggle(self: UI, parent: Instance, props: { value: boolean?, onChange: ((boolean) -> ())?, position: UDim2?, anchor: Vector2?, layoutOrder: number?, name: string? }): ToggleHandle
	local th = self.theme
	local on = props.value == true
	local root: any = make("TextButton", {
		Name = props.name or "Toggle", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(64, MIN_TOUCH), Position = props.position or UDim2.new(), AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.layoutOrder or 0,
	}, parent)
	local track: any = make("Frame", {
		Name = "Track", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(54, 30), Active = false,
	}, root)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, track)
	local ts = stroke(track, if th.name == "cartoon-outline" then th.strokeColor else th.slotStroke, if th.name == "cartoon-outline" then 3 else 1.5, 0.1)
	local knob: any = make("Frame", {
		Name = "Knob", BackgroundColor3 = th.knob, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(22, 22), Active = false,
	}, track)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, knob)
	if th.name == "cartoon-outline" then
		stroke(knob, th.strokeColor, 2, 0)
	end
	local function render(animate: boolean)
		local pos = UDim2.new(0, if on then 28 else 4, 0.5, 0)
		local col = if on then th.accent else th.field
		local tr = if on then 0 else th.fieldTransparency
		root:SetAttribute("On", on)
		if animate then
			tween(knob, { Position = pos })
			tween(track, { BackgroundColor3 = col, BackgroundTransparency = tr })
			tween(ts, { Color = if on and th.name ~= "cartoon-outline" then th.accent else (if th.name == "cartoon-outline" then th.strokeColor else th.slotStroke) })
		else
			knob.Position = pos
			track.BackgroundColor3 = col
			track.BackgroundTransparency = tr
		end
	end
	render(false)
	local function set(v: boolean, silent: boolean?)
		on = v
		render(true)
		if not silent and props.onChange then
			props.onChange(on)
		end
	end
	root.Activated:Connect(function() set(not on) end)
	return { Root = root, Set = set, Get = function() return on end }
end

export type SliderHandle = { Root: Frame, Set: (number, boolean?) -> (), Get: () -> number }
function UI.Slider(self: UI, parent: Instance, props: { min: number?, max: number?, value: number?, step: number?, onChange: ((number) -> ())?, size: UDim2?, position: UDim2?, anchor: Vector2?, layoutOrder: number?, name: string? }): SliderHandle
	local th = self.theme
	local lo, hi = props.min or 0, props.max or 100
	local value = math.clamp(props.value or lo, lo, hi)
	local root: any = make("Frame", {
		Name = props.name or "Slider", BackgroundTransparency = 1, Size = props.size or UDim2.new(1, 0, 0, MIN_TOUCH),
		Position = props.position or UDim2.new(), AnchorPoint = props.anchor or Vector2.zero, LayoutOrder = props.layoutOrder or 0,
	}, parent)
	local track: any = make("Frame", {
		Name = "Track", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0), Size = UDim2.new(1, -22, 0, 10), Active = false,
	}, root)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, track)
	stroke(track, if th.name == "cartoon-outline" then th.strokeColor else th.slotStroke, if th.name == "cartoon-outline" then 2 else 1, 0.2)
	local fill: any = make("Frame", { Name = "Fill", BackgroundColor3 = th.accent, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Active = false }, track)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175), 90)
	local knob: any = make("Frame", {
		Name = "Knob", BackgroundColor3 = th.knob, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Active = false,
	}, track)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, knob)
	stroke(knob, if th.name == "cartoon-outline" then th.strokeColor else th.accent, if th.name == "cartoon-outline" then 3 else 2, 0)
	local hit: any = make("TextButton", { Name = "Hit", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, root)

	local function render()
		local t = if hi > lo then (value - lo) / (hi - lo) else 0
		fill.Size = UDim2.fromScale(t, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		root:SetAttribute("Value", value)
	end
	render()
	local function set(v: number, silent: boolean?)
		if props.step and props.step > 0 then
			v = lo + math.round((v - lo) / props.step) * props.step
		end
		v = math.clamp(v, lo, hi)
		if v == value then
			return
		end
		value = v
		render()
		if not silent and props.onChange then
			props.onChange(value)
		end
	end
	local dragging = false
	local function fromX(x: number)
		local w = math.max(track.AbsoluteSize.X, 1)
		set(lo + math.clamp((x - track.AbsolutePosition.X) / w, 0, 1) * (hi - lo))
	end
	hit.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromX(input.Position.X)
		end
	end)
	self.maid:give(UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end))
	self.maid:give(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	return { Root = root, Set = set, Get = function() return value end }
end

export type TabBarHandle = { Root: Frame, Select: (number, boolean?) -> (), Selected: () -> number, Buttons: { TextButton } }
function UI.TabBar(self: UI, parent: Instance, props: { tabs: { string }, selected: number?, onChange: ((number, string) -> ())?, size: UDim2?, position: UDim2?, layoutOrder: number? }): TabBarHandle
	local th = self.theme
	local n = #props.tabs
	local current = props.selected or 1
	local root: any = make("Frame", {
		Name = "TabBar", BackgroundTransparency = 1, Size = props.size or UDim2.new(1, 0, 0, MIN_TOUCH),
		Position = props.position or UDim2.new(), LayoutOrder = props.layoutOrder or 0,
	}, parent)
	local buttons: { TextButton } = {}
	local parts: { { face: any, stroke: any, grad: any, text: any, hover: boolean } } = {}
	local selPal, offPal = paletteFor(th, "primary"), paletteFor(th, "secondary")
	local function style(i: number)
		local p = parts[i]
		local sel = i == current
		local pal = if sel then selPal else offPal
		local col = if sel then pal.n elseif p.hover then offPal.h else offPal.n
		local tr = if sel then pal.tn elseif p.hover then offPal.th else offPal.tn
		tween(p.face, { BackgroundColor3 = col, BackgroundTransparency = tr })
		tween(p.text, { TextColor3 = if sel then pal.text else (if p.hover then th.text else th.textDim) })
		p.grad.Enabled = sel and pal.gradMul ~= nil
		p.stroke.Color = if sel then th.strokeColor else th.slotStroke
		p.stroke.Transparency = if sel then th.strokeTransparency else 0.35
		p.face:SetAttribute("Selected", sel)
	end
	for i, name in props.tabs do
		local face: any = make("TextButton", {
			Name = "Tab_" .. name, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
			BackgroundColor3 = offPal.n, Position = UDim2.new((i - 1) / n, 2, 0, 0), Size = UDim2.new(1 / n, -4, 1, 0),
		}, root)
		local s = skin(self, face, { radius = th.radius, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 2 else 1, shine = false })
		local g = gradient(face, Color3.new(1, 1, 1), selPal.gradMul or Color3.new(1, 1, 1), 90)
		local t = label(self, face, name, { TextXAlignment = Enum.TextXAlignment.Center, FontFace = th.fontBold, TextSize = th.sizeBody - 1, TextTruncate = Enum.TextTruncate.AtEnd, Active = false })
		parts[i] = { face = face, stroke = s, grad = g, text = t, hover = false }
		buttons[i] = face
		face.MouseEnter:Connect(function() parts[i].hover = true; style(i) end)
		face.MouseLeave:Connect(function() parts[i].hover = false; style(i) end)
		face.Activated:Connect(function()
			if current ~= i then
				local old = current
				current = i
				style(old)
				style(i)
				if props.onChange then props.onChange(i, name) end
			end
		end)
	end
	for i = 1, n do style(i) end
	return {
		Root = root, Buttons = buttons, Selected = function() return current end,
		Select = function(i: number, silent: boolean?)
			if i == current or i < 1 or i > n then return end
			local old = current
			current = i
			style(old)
			style(i)
			if not silent and props.onChange then props.onChange(i, props.tabs[i]) end
		end,
	}
end

----------------------------------------------------------------------
-- Item slots and the slot grid
----------------------------------------------------------------------

export type ItemData = {
	id: string?, name: string?, icon: string?, count: number?, rarity: string?, disabled: boolean?, empty: boolean?,
	category: string?, description: string?, price: number?, owned: boolean?, stats: { { string } }?, key: string?,
}
export type SlotHandle = {
	Root: TextButton, SetSelected: (boolean) -> (), SetDisabled: (boolean) -> (), Simulate: (string) -> (), GetState: () -> string,
}

function UI.Slot(self: UI, parent: Instance, item: ItemData, size: UDim2?, onClick: (() -> ())?): SlotHandle
	local th = self.theme
	local rarityColor = th.rarity[item.rarity or "common"] or th.rarity.common
	local face: any = make("TextButton", {
		Name = "Slot", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = th.field,
		BackgroundTransparency = th.fieldTransparency, Size = size or UDim2.fromOffset(64, 64),
	}, parent)
	local cartoon = th.name == "cartoon-outline"
	local st = skin(self, face, { radius = th.radius, stroke = th.slotStroke, strokeTh = if cartoon then 3 else 2, strokeTr = if th.name == "glass" then 0.5 else 0.25, glow = true })
	local glow: any = face:FindFirstChild("Glow")
	if glow then glow.Visible = false end
	local scale = make("UIScale", { Scale = 1 }, face)
	local empty = item.empty == true or item.icon == nil
	local icon: any = nil
	local dimmer: any = nil
	if not empty then
		local tint = make("Frame", {
			Name = "Tint", BackgroundColor3 = rarityColor, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = false,
		}, face)
		corner(tint, th.radius)
		make("UIGradient", {
			Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.55) }),
		}, tint)
		icon = self:Icon(face, item.icon :: string, { size = 40, accent = th.accent })
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.46)
		icon.Size = UDim2.fromScale(0.6, 0.6)
		local bar = make("Frame", {
			Name = "RarityBar", BackgroundColor3 = rarityColor, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(0.6, 0, 0, 3), Active = false,
		}, face)
		corner(bar, 2)
		dimmer = make("Frame", { Name = "Dim", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, Active = false, ZIndex = 2 }, face)
		corner(dimmer, th.radius)
		if item.count and item.count > 1 then
			local badge = make("Frame", {
				Name = "Count", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0,
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 3), AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 16), Active = false,
			}, face)
			corner(badge, 8)
			pad(badge, 5, 0, 5, 0)
			label(self, badge, tostring(item.count), {
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 16), FontFace = th.fontBold, TextSize = 12,
				TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center,
			})
		end
	end
	local hover, selected, disabled, down = false, false, item.disabled == true, false
	local state = "normal"
	local function apply()
		state = if disabled then "disabled" elseif selected then "selected" elseif down then "pressed" elseif hover then "hover" else "normal"
		face:SetAttribute("State", state)
		local col, tr = th.field, th.fieldTransparency
		local sc, sCol, sTh, sTr = 1, th.slotStroke, if cartoon then 3 else 2, if th.name == "glass" then 0.5 else 0.25
		if state == "hover" then
			-- hover: lighter well and a neutral bright border (accent is kept for selected)
			col, sc, sCol, sTr = lighten(th.field, 0.12), 1.04, if cartoon then th.slotStroke else lighten(th.slotStroke, 0.35), 0
			if th.name == "glass" then tr = math.max(th.fieldTransparency - 0.15, 0) end
		elseif state == "pressed" then
			sc, col = 0.95, darken(th.field, 0.15)
		elseif state == "selected" then
			sCol, sTh, sTr, sc = th.accent, if cartoon then 4 else 3, 0, 1.0
			if cartoon then sCol = th.success end
			col = th.field:Lerp(sCol, 0.16)
		elseif state == "disabled" then
			tr = math.min(tr + 0.3, 0.9)
			sTr = 0.7
		end
		tween(face, { BackgroundColor3 = col, BackgroundTransparency = tr })
		tween(scale, { Scale = sc })
		if st then
			tween(st, { Color = sCol, Thickness = sTh, Transparency = sTr })
		end
		if glow then glow.Visible = state == "selected" end
		if dimmer then dimmer.Visible = state == "disabled" end
	end
	apply()
	face.MouseEnter:Connect(function() hover = true; apply() end)
	face.MouseLeave:Connect(function() hover = false; down = false; apply() end)
	face.MouseButton1Down:Connect(function() down = true; apply() end)
	face.MouseButton1Up:Connect(function() down = false; apply() end)
	face.Interactable = not disabled
	face.Activated:Connect(function()
		if not disabled and onClick then onClick() end
	end)
	return {
		Root = face,
		SetSelected = function(v: boolean) selected = v; apply() end,
		SetDisabled = function(v: boolean) disabled = v; face.Interactable = not v; apply() end,
		Simulate = function(s: string) hover, down = s == "hover" or s == "pressed", s == "pressed"; apply() end,
		GetState = function() return state end,
	}
end

export type GridProps = { items: { ItemData }, onSelect: ((ItemData, number) -> ())?, selected: number?, minCell: number?, size: UDim2?, position: UDim2? }
export type GridHandle = { Root: ScrollingFrame, Slots: { SlotHandle }, SetItems: ({ ItemData }) -> (), Select: (number) -> () }

function UI.SlotGrid(self: UI, parent: Instance, props: GridProps): GridHandle
	local th = self.theme
	local scroll: any = make("ScrollingFrame", {
		Name = "SlotGrid", BackgroundTransparency = 1, BorderSizePixel = 0, Size = props.size or UDim2.fromScale(1, 1),
		Position = props.position or UDim2.new(), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = th.accent,
		ScrollBarImageTransparency = 0.2, ElasticBehavior = Enum.ElasticBehavior.Never,
	}, parent)
	pad(scroll, 6, 6, 6, 6)
	local grid: any = make("UIGridLayout", {
		CellPadding = UDim2.fromOffset(8, 8), CellSize = UDim2.fromOffset(64, 64), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
	}, scroll)
	local slots: { SlotHandle } = {}
	local items = props.items
	local selected = props.selected or 0
	local function refit()
		local w = scroll.AbsoluteSize.X - 12 - scroll.ScrollBarThickness - 2
		if w <= 0 then return end
		local gap = 8
		local cols = math.max(2, math.floor((w + gap) / ((props.minCell or 72) + gap)))
		local cell = math.floor((w - gap * (cols - 1)) / cols)
		grid.CellSize = UDim2.fromOffset(cell, cell)
	end
	local handle: GridHandle
	local function select(i: number)
		selected = i
		for j, s in slots do s.SetSelected(j == i) end
		local it = items[i]
		if it and props.onSelect then props.onSelect(it, i) end
	end
	local function rebuild()
		for _, s in slots do s.Root:Destroy() end
		table.clear(slots)
		for i, it in items do
			local s = self:Slot(scroll, it, nil, function() select(i) end)
			s.Root.LayoutOrder = i
			slots[i] = s
		end
		if selected > 0 and slots[selected] then slots[selected].SetSelected(true) end
	end
	rebuild()
	refit()
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	handle = {
		Root = scroll, Slots = slots,
		SetItems = function(list2: { ItemData }) items = list2; selected = 0; rebuild() end,
		Select = select,
	}
	return handle
end

----------------------------------------------------------------------
-- Confirm dialog
----------------------------------------------------------------------

export type DialogProps = {
	title: string?, message: string?, confirmText: string?, cancelText: string?, danger: boolean?, single: boolean?,
	icon: string?, onConfirm: (() -> ())?, onCancel: (() -> ())?,
}
export type DialogHandle = { Root: Frame, Window: WindowHandle, Confirm: ButtonHandle, Cancel: ButtonHandle?, Close: () -> () }

function UI.ConfirmDialog(self: UI, parent: Instance, props: DialogProps): DialogHandle
	local th = self.theme
	-- glass: tint the scrim with the backdrop colour instead of grey, so the
	-- frosted panel keeps colour and white text stays readable on it
	local glassy = th.name == "glass"
	local dim: any = make("Frame", {
		Name = "Dialog", BackgroundColor3 = if glassy then darken(th.backdrop, 0.55) else Color3.new(0, 0, 0),
		BackgroundTransparency = if glassy then 0.3 else 0.45, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 50, Active = true,
	}, parent)
	local function close()
		if dim.Parent then dim:Destroy() end
	end
	local win = self:Window(dim, {
		title = props.title or "Are you sure?", size = UDim2.new(0.88, 0, 0, 224), minSize = Vector2.new(280, 224),
		maxSize = Vector2.new(440, 224), name = "DialogWindow",
		onClose = function() close(); if props.onCancel then props.onCancel() end end,
	})
	local ic = props.icon or (if props.danger then "warning" else "info")
	-- message area between the title and the buttons; icon and text are centred
	-- in it so short and two-line messages both sit balanced
	local msg = make("Frame", { Name = "Message", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -64) }, win.Body)
	self:Icon(msg, ic, { size = 40, position = UDim2.new(0, 4, 0.5, 0), anchor = Vector2.new(0, 0.5) })
	label(self, msg, props.message or "This cannot be undone.", {
		Name = "Text", Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -64, 1, 0), TextWrapped = true,
		TextColor3 = th.text, TextSize = th.sizeBody, LineHeight = 1.1,
	})
	local row = make("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 56) }, win.Body)
	list(row, false, 10)
	local cancel: ButtonHandle? = nil
	if not props.single then
		cancel = self:Button(row, {
			text = props.cancelText or "Cancel", variant = "secondary", size = UDim2.new(0.5, -5, 1, 0), name = "Cancel",
			onClick = function() close(); if props.onCancel then props.onCancel() end end,
		})
	end
	local confirm = self:Button(row, {
		text = props.confirmText or "Confirm", variant = if props.danger then "danger" else "primary",
		size = if props.single then UDim2.fromScale(1, 1) else UDim2.new(0.5, -5, 1, 0), name = "Confirm", layoutOrder = 2,
		onClick = function() close(); if props.onConfirm then props.onConfirm() end end,
	})
	return { Root = dim, Window = win, Confirm = confirm, Cancel = cancel, Close = close }
end

----------------------------------------------------------------------
-- Screen templates. Each has default content so Kit.demo(name) works.
----------------------------------------------------------------------

type Data = { [string]: any }
export type Handle = {
	Gui: Instance, Stage: Frame, UI: UI, Screen: string, Theme: Theme, Widgets: { [string]: any }, Destroy: () -> (),
}

local DEFAULT_ITEMS: { ItemData } = {
	{ id = "blaster", name = "Pulse Blaster", icon = "blaster", rarity = "rare", category = "Weapons", description = "Rapid-fire energy weapon with a short cooldown.", stats = { { "Damage", "34" }, { "Rate", "6 / s" }, { "Range", "48 m" } } },
	{ id = "sword", name = "Ion Blade", icon = "sword", rarity = "epic", category = "Weapons", description = "A humming blade that cuts through light armour.", stats = { { "Damage", "52" }, { "Speed", "1.2 s" }, { "Reach", "4 m" } } },
	{ id = "flask", name = "Repair Flask", icon = "flask", rarity = "common", count = 12, category = "Items", description = "Restores a chunk of health over a few seconds.", stats = { { "Heals", "+60 HP" }, { "Cooldown", "8 s" } } },
	{ id = "chip", name = "Logic Chip", icon = "chip", rarity = "uncommon", count = 4, category = "Items", description = "Spare part used to craft and upgrade gear.", stats = { { "Used for", "Crafting" } } },
	{ id = "crystal", name = "Core Crystal", icon = "crystal", rarity = "legendary", count = 2, category = "Items", description = "Rare crystal that powers high-tier machines.", stats = { { "Power", "900" }, { "Stack", "10" } } },
	{ id = "battery", name = "Power Cell", icon = "battery", rarity = "uncommon", count = 27, category = "Items", description = "Portable energy for turrets and tools.", stats = { { "Charge", "250" } } },
	{ id = "armour", name = "Guard Plate", icon = "armour", rarity = "rare", category = "Gear", description = "Chest plate that absorbs a share of incoming damage.", stats = { { "Armour", "28" }, { "Weight", "Medium" } } },
	{ id = "shield", name = "Aegis Shield", icon = "shield", rarity = "epic", category = "Gear", description = "Raise it to block frontal attacks.", stats = { { "Block", "70%" }, { "Weight", "Heavy" } } },
	{ id = "gift", name = "Supply Crate", icon = "gift", rarity = "common", count = 3, category = "Items", description = "Open it for a random reward.", stats = { { "Contains", "1-3 items" } } },
	{ id = "bolt", name = "Overdrive", icon = "bolt", rarity = "rare", category = "Gear", disabled = true, description = "Locked until level 15.", stats = { { "Requires", "Level 15" } } },
	{ id = "star", name = "Gold Star", icon = "star", rarity = "legendary", category = "Items", description = "A trophy for the best builders.", stats = { { "Value", "500" } } },
	{ id = "heart", name = "Life Charm", icon = "heart", rarity = "uncommon", category = "Gear", description = "Raises your maximum health.", stats = { { "Health", "+20" } } },
}

local function themeOf(ui: UI): Theme
	return ui.theme
end

local function pick(data: Data, key: string, default: any): any
	local v = data[key]
	if v == nil then return default end
	return v
end

local function onSize(ui: UI, inst: GuiObject, fn: () -> ())
	ui.maid:give(inst:GetPropertyChangedSignal("AbsoluteSize"):Connect(fn))
	fn()
end

local function filterItems(items: { ItemData }, tab: string): { ItemData }
	if tab == "All" then
		local out: { ItemData } = table.clone(items)
		return out
	end
	local out: { ItemData } = {}
	for _, it in items do
		if it.category == tab then table.insert(out, it) end
	end
	return out
end

local SCREENS: { [string]: (UI, Frame, Data, Handle) -> () } = {}

SCREENS.inventory = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local items: { ItemData } = pick(data, "items", DEFAULT_ITEMS)
	local tabs: { string } = pick(data, "tabs", { "All", "Weapons", "Gear", "Items" })
	local win = ui:Window(stage, { title = pick(data, "title", "Inventory"), onClose = data.onClose or function() handle.Destroy() end })
	local body = win.Body
	local shown = filterItems(items, tabs[1])
	local tabBar: TabBarHandle
	local grid: GridHandle
	local detail: any = make("Frame", {
		Name = "Detail", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
	}, body)
	skin(ui, detail, { radius = th.radius, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 2 else 1, strokeTr = 0.3 })
	-- The action buttons are pinned to the bottom of the detail panel, outside
	-- the scrolling part, so a short panel (phones) never cuts them off.
	local ACTIONS_H = MIN_TOUCH + 4
	local scroll: any = make("ScrollingFrame", {
		Name = "DetailScroll", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -(ACTIONS_H + 25)),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ScrollBarImageColor3 = th.accent,
		ScrollBarImageTransparency = 0.3, ElasticBehavior = Enum.ElasticBehavior.Never, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	}, detail)
	pad(scroll, 12, 12, 12, 8)
	list(scroll, true, 8)
	local actions: any = make("Frame", {
		Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(1, -24, 0, ACTIONS_H),
	}, detail)
	list(actions, false, 8)
	-- hairline between the scrolling text and the pinned buttons
	local rule: any = make("Frame", {
		Name = "FooterRule", BackgroundColor3 = th.fieldTextDim, BackgroundTransparency = 0.8, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -(ACTIONS_H + 18)), Size = UDim2.new(1, -24, 0, 1),
	}, detail)

	local function clear(container: Instance)
		for _, c in container:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	local function show(item: ItemData?)
		clear(scroll)
		clear(actions)
		scroll.CanvasPosition = Vector2.zero
		if not item then
			actions.Visible = false
			rule.Visible = false
			scroll.Size = UDim2.fromScale(1, 1)
			label(ui, scroll, "Select an item", { Size = UDim2.new(1, 0, 0, 40), TextColor3 = th.fieldTextDim, TextXAlignment = Enum.TextXAlignment.Center })
			return
		end
		actions.Visible = true
		rule.Visible = true
		scroll.Size = UDim2.new(1, 0, 1, -(ACTIONS_H + 25))
		local rc = th.rarity[item.rarity or "common"] or th.rarity.common
		local head = make("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 1 }, scroll)
		-- darker well than the panel so pale item icons keep their contrast
		local box = make("Frame", { Name = "IconWell", BackgroundColor3 = darken(th.field, 0.35), BackgroundTransparency = math.max(th.fieldTransparency - 0.2, 0), BorderSizePixel = 0, Size = UDim2.fromOffset(64, 64) }, head)
		skin(ui, box, { radius = th.radius, stroke = rc, strokeTh = 2, strokeTr = 0 })
		local wellTint = make("Frame", { Name = "Tint", BackgroundColor3 = rc, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = false }, box)
		corner(wellTint, th.radius)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.6) }) }, wellTint)
		local ic = ui:Icon(box, item.icon or "gift", { size = 40 })
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.Size = UDim2.fromScale(0.7, 0.7)
		label(ui, head, item.name or "", { Name = "ItemName", Position = UDim2.fromOffset(76, 6), Size = UDim2.new(1, -76, 0, 24), FontFace = th.fontBold, TextSize = th.sizeBody + 2, TextColor3 = th.fieldText, TextTruncate = Enum.TextTruncate.AtEnd })
		local badge = ui:Badge(head, string.upper(item.rarity or "common"), rc)
		badge.Position = UDim2.fromOffset(76, 36)
		local desc = label(ui, scroll, item.description or "", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextColor3 = th.fieldTextDim,
			FontFace = th.fontRegular, TextSize = th.sizeSmall, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, LineHeight = 1.1,
		})
		desc.Name = "Desc"
		local statsBox = make("Frame", { Name = "Stats", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 3 }, scroll)
		list(statsBox, true, 0)
		for i, st in item.stats or {} do
			if i > 1 then ui:Divider(statsBox, i * 2 - 1).BackgroundTransparency = 0.85 end
			ui:StatRow(statsBox, st[1], st[2], { layoutOrder = i * 2, onField = true })
		end
		local equip: ButtonHandle
		equip = ui:Button(actions, {
			text = if item.disabled then "Locked" else pick(data, "actionText", "Equip"), icon = if item.disabled then "lock" else "check", size = UDim2.new(0.6, -4, 1, 0),
			disabled = item.disabled == true, name = "Equip",
			onClick = function()
				equip.SetText("Equipped")
				if data.onEquip then data.onEquip(item) end
			end,
		})
		ui:Button(actions, { text = "Drop", variant = "secondary", size = UDim2.new(0.4, -4, 1, 0), layoutOrder = 2, name = "Drop", disabled = item.disabled == true })
	end

	tabBar = ui:TabBar(body, {
		tabs = tabs, size = UDim2.new(1, 0, 0, MIN_TOUCH),
		onChange = function(_, name)
			shown = filterItems(items, name)
			grid.SetItems(shown)
			show(nil)
		end,
	})
	grid = ui:SlotGrid(body, {
		items = shown, selected = 1, onSelect = function(it) show(it) end,
	})
	show(shown[1])
	local function relayout()
		local w, h = body.AbsoluteSize.X, body.AbsoluteSize.Y
		local top = MIN_TOUCH + 8
		if w >= 560 then
			grid.Root.Position = UDim2.fromOffset(0, top)
			grid.Root.Size = UDim2.new(0.6, -6, 1, -top)
			detail.Position = UDim2.new(0.6, 6, 0, top)
			detail.Size = UDim2.new(0.4, -6, 1, -top)
		else
			-- grid keeps at least one row of cells; the detail panel gets the rest, up to 280
			local dh = math.clamp(h * 0.46, 196, 280)
			dh = math.max(math.min(dh, h - top - 8 - 96), 160)
			grid.Root.Position = UDim2.fromOffset(0, top)
			grid.Root.Size = UDim2.new(1, 0, 1, -top - dh - 8)
			detail.Position = UDim2.new(0, 0, 1, -dh)
			detail.Size = UDim2.new(1, 0, 0, dh)
		end
	end
	onSize(ui, body, relayout)
	handle.Widgets = { Window = win, Tabs = tabBar, Grid = grid, Detail = detail, Show = show }
end

SCREENS.shop = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local coins: number = pick(data, "coins", 1250)
	local products: { ItemData } = pick(data, "items", {
		{ id = "p1", name = "Pulse Blaster", icon = "blaster", rarity = "rare", price = 450, category = "Weapons" },
		{ id = "p2", name = "Ion Blade", icon = "sword", rarity = "epic", price = 900, category = "Weapons" },
		{ id = "p3", name = "Guard Plate", icon = "armour", rarity = "uncommon", price = 300, category = "Gear" },
		{ id = "p4", name = "Aegis Shield", icon = "shield", rarity = "rare", price = 520, category = "Gear" },
		{ id = "p5", name = "Repair Flask", icon = "flask", rarity = "common", price = 60, category = "Boosts" },
		{ id = "p6", name = "Power Cell", icon = "battery", rarity = "common", price = 40, category = "Boosts" },
		{ id = "p7", name = "Core Crystal", icon = "crystal", rarity = "legendary", price = 2400, category = "Boosts" },
		{ id = "p8", name = "Supply Crate", icon = "gift", rarity = "uncommon", price = 150, category = "Boosts", owned = true },
	})
	local tabs: { string } = pick(data, "tabs", { "All", "Weapons", "Gear", "Boosts" })
	local win = ui:Window(stage, { title = pick(data, "title", "Shop"), onClose = data.onClose or function() handle.Destroy() end })
	win.Title.Size = UDim2.new(1, -230, 1, 0)
	local pill: any = make("Frame", {
		Name = "Coins", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -56, 0.5, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34),
	}, win.Plate)
	skin(ui, pill, { radius = 17, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 2 else 1, strokeTr = 0.2 })
	pad(pill, 8, 0, 12, 0)
	list(pill, false, 6).VerticalAlignment = Enum.VerticalAlignment.Center
	ui:Icon(pill, "coin", { size = 22 })
	local coinLabel = label(ui, pill, tostring(coins), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), FontFace = th.fontBold, TextColor3 = th.fieldText, LayoutOrder = 2 })

	local cards: { [string]: ButtonHandle } = {}
	local body = win.Body
	local shown: string = "All"
	local scroll: any = make("ScrollingFrame", {
		Name = "Products", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, MIN_TOUCH + 8),
		Size = UDim2.new(1, 0, 1, -(MIN_TOUCH + 8)), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = th.accent, ElasticBehavior = Enum.ElasticBehavior.Never,
	}, body)
	pad(scroll, 6, 6, 6, 6)
	local grid: any = make("UIGridLayout", {
		CellPadding = UDim2.fromOffset(10, 10), CellSize = UDim2.fromOffset(150, 216), SortOrder = Enum.SortOrder.LayoutOrder,
	}, scroll)
	-- Card height: 216 normally, 184 when the list is short (landscape phones)
	-- so one whole row of cards stays visible.
	local cardH = 216
	local build: () -> ()
	local function refit()
		local w = scroll.AbsoluteSize.X - 12 - 6
		if w <= 0 then return end
		local cols = math.clamp(math.floor((w + 10) / 160), 2, 5)
		local want = if scroll.AbsoluteSize.Y > 0 and scroll.AbsoluteSize.Y < 236 then 184 else 216
		grid.CellSize = UDim2.fromOffset(math.floor((w - 10 * (cols - 1)) / cols), want)
		if want ~= cardH then
			cardH = want
			build()
		end
	end
	local function buy(it: ItemData)
		local price = it.price or 0
		if coins < price then
			ui:ConfirmDialog(stage, { title = "Not enough coins", message = `You need {price - coins} more coins for {it.name}.`, single = true, confirmText = "OK", icon = "coin" })
			return
		end
		ui:ConfirmDialog(stage, {
			title = "Confirm purchase", message = `Buy {it.name} for {price} coins?`, confirmText = "Buy", icon = "cart",
			onConfirm = function()
				coins -= price
				coinLabel.Text = tostring(coins)
				it.owned = true
				local b = cards[it.id or ""]
				if b then b.SetText("Owned"); b.SetDisabled(true) end
				if data.onBuy then data.onBuy(it) end
			end,
		})
	end
	build = function()
		local picH = cardH - 124
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		table.clear(cards)
		local order = 0
		for _, it in products do
			if shown == "All" or it.category == shown then
				order += 1
				local rc = th.rarity[it.rarity or "common"] or th.rarity.common
				local card: any = make("Frame", {
					Name = "Card_" .. (it.id or tostring(order)), BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency,
					BorderSizePixel = 0, LayoutOrder = order,
				}, scroll)
				skin(ui, card, { radius = th.radius + 2, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 3 else 1.5, strokeTr = 0.25 })
				-- picture well: darker than the card, rarity glow from the bottom, rarity line on top
				local pic = make("Frame", { Name = "Pic", BackgroundColor3 = darken(th.field, 0.3), BackgroundTransparency = math.max(th.fieldTransparency - 0.2, 0), BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, picH), ClipsDescendants = true }, card)
				corner(pic, th.radius)
				local glowFill = make("Frame", { Name = "RarityGlow", BackgroundColor3 = rc, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = false }, pic)
				corner(glowFill, th.radius)
				make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.92), NumberSequenceKeypoint.new(1, 0.45) }) }, glowFill)
				local rline = make("Frame", { Name = "RarityLine", BackgroundColor3 = rc, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, -2 * th.radius, 0, 3), Active = false }, pic)
				corner(rline, 2)
				local iconPx = math.min(picH - 16, 68)
				local ic = ui:Icon(pic, it.icon or "gift", { size = iconPx })
				ic.AnchorPoint = Vector2.new(0.5, 0.5)
				ic.Position = UDim2.fromScale(0.5, 0.52)
				label(ui, card, it.name or "", { Name = "ItemName", Position = UDim2.fromOffset(8, picH + 14), Size = UDim2.new(1, -16, 0, 20), FontFace = th.fontBold, TextSize = th.sizeBody - 1, TextColor3 = th.fieldText, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
				local pr = make("Frame", { Name = "Price", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, picH + 36), Size = UDim2.new(1, 0, 0, 20) }, card)
				local pl = list(pr, false, 5)
				pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
				pl.VerticalAlignment = Enum.VerticalAlignment.Center
				ui:Icon(pr, "coin", { size = 18 })
				label(ui, pr, tostring(it.price or 0), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), FontFace = th.fontBold, TextColor3 = if coins >= (it.price or 0) then th.fieldText else th.danger, LayoutOrder = 2 })
				local owned = it.owned == true
				cards[it.id or tostring(order)] = ui:Button(card, {
					text = if owned then "Owned" else "Buy", icon = if owned then "check" else nil, variant = "primary", disabled = owned,
					position = UDim2.new(0, 8, 1, -8), anchor = Vector2.new(0, 1), size = UDim2.new(1, -16, 0, 50), name = "Buy",
					onClick = function() buy(it) end,
				})
			end
		end
	end
	local tabBar = ui:TabBar(body, { tabs = tabs, onChange = function(_, name) shown = name; build() end })
	build()
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	refit()
	handle.Widgets = { Window = win, Tabs = tabBar, Cards = cards, Buy = buy, Coins = coinLabel }
end

SCREENS.settings = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local toggles: { { [string]: any } } = pick(data, "toggles", {
		{ id = "music", label = "Music", value = true }, { id = "sfx", label = "Sound effects", value = true },
		{ id = "vibration", label = "Vibration", value = false }, { id = "shadows", label = "Shadows", value = true },
	})
	local sliders: { { [string]: any } } = pick(data, "sliders", {
		{ id = "volume", label = "Master volume", min = 0, max = 100, value = 70, step = 5 },
		{ id = "sens", label = "Sensitivity", min = 1, max = 10, value = 5, step = 1 },
		{ id = "fov", label = "Field of view", min = 50, max = 110, value = 70, step = 5 },
	})
	local win = ui:Window(stage, { title = pick(data, "title", "Settings"), maxSize = Vector2.new(620, 600), onClose = data.onClose or function() handle.Destroy() end })
	local scroll: any = make("ScrollingFrame", {
		Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -(MIN_TOUCH + 4 + 12)), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = th.accent, ElasticBehavior = Enum.ElasticBehavior.Never,
	}, win.Body)
	pad(scroll, 0, 2, 12, 8)
	list(scroll, true, 6)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	-- Section header: accent bar + small caps on a faint strip (glass gets a
	-- dark strip so the white caption keeps its contrast on bright backdrops).
	local function header(text: string)
		local o = nextOrder()
		local strip: any = make("Frame", {
			Name = "Header", BackgroundColor3 = if th.name == "glass" then th.field elseif th.name == "cartoon-outline" then th.plate else th.field,
			BackgroundTransparency = if th.name == "glass" then 0.55 elseif th.name == "cartoon-outline" then 0.55 else 0.35,
			BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = o,
		}, scroll)
		corner(strip, math.max(th.radius - 2, 4))
		local bar = make("Frame", {
			Name = "Bar", BackgroundColor3 = if th.name == "cartoon-outline" then th.strokeColor else th.accent, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(4, 16),
		}, strip)
		corner(bar, 2)
		label(ui, strip, string.upper(text), {
			Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = th.fontBold, TextSize = th.sizeSmall,
			TextColor3 = if th.name == "cartoon-outline" then th.ink elseif th.name == "glass" then th.fieldText else th.text,
		})
	end
	local widgets: { [string]: any } = {}
	header("Sound and feel")
	for _, t in toggles do
		local row = make("Frame", { Name = "Row_" .. t.id, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = nextOrder() }, scroll)
		label(ui, row, t.label, { Size = UDim2.new(1, -72, 1, 0) })
		widgets[t.id] = ui:Toggle(row, {
			value = t.value, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, 0, 0.5, 0),
			onChange = function(v) if data.onChange then data.onChange(t.id, v) end end, name = "Toggle_" .. t.id,
		})
	end
	header("Controls")
	for _, s in sliders do
		local row = make("Frame", { Name = "Row_" .. s.id, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = nextOrder() }, scroll)
		label(ui, row, s.label, { Size = UDim2.new(0.34, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
		local val = label(ui, row, tostring(s.value), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, FontFace = th.fontBold })
		widgets[s.id] = ui:Slider(row, {
			min = s.min, max = s.max, value = s.value, step = s.step, position = UDim2.fromScale(0.34, 0), size = UDim2.new(0.66, -50, 1, 0),
			onChange = function(v)
				val.Text = tostring(v)
				if data.onChange then data.onChange(s.id, v) end
			end, name = "Slider_" .. s.id,
		})
	end
	-- footer pinned under the scrolling rows: Reset and Done never scroll away
	local actions = make("Frame", { Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -12, 0, MIN_TOUCH + 4 + 3) }, win.Body)
	list(actions, false, 8)
	ui:Button(actions, {
		text = "Reset", variant = "danger", icon = "arrow-left", size = UDim2.new(0.4, -4, 1, 0), name = "Reset",
		onClick = function()
			ui:ConfirmDialog(stage, {
				title = "Reset settings", message = "Put every option back to its default value?", danger = true, confirmText = "Reset",
				onConfirm = function()
					for _, t in toggles do widgets[t.id].Set(t.value, true) end
					for _, s in sliders do widgets[s.id].Set(s.value, true) end
				end,
			})
		end,
	})
	ui:Button(actions, { text = "Done", icon = "check", size = UDim2.new(0.6, -4, 1, 0), layoutOrder = 2, name = "Done", onClick = data.onClose or function() handle.Destroy() end })
	handle.Widgets = widgets
	widgets.Window = win
end

SCREENS.hud = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local hp, hpMax = pick(data, "health", 72), pick(data, "maxHealth", 100)
	local en, enMax = pick(data, "energy", 45), pick(data, "maxEnergy", 100)
	local frame: any = make("Frame", { Name = "Hud", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage)
	pad(frame, 12, 12, 12, 12)
	-- top left: level + bars
	local tl = make("Frame", { Name = "Vitals", BackgroundColor3 = th.panel, BackgroundTransparency = math.max(th.panelTransparency, 0.15), BorderSizePixel = 0, Size = UDim2.new(0.6, 0, 0, 86) }, frame)
	make("UISizeConstraint", { MaxSize = Vector2.new(280, 86) }, tl)
	skin(ui, tl, { radius = th.panelRadius, stroke = th.panelStroke, strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency, glow = true })
	pad(tl, 10, 10, 12, 10)
	local lv = make("Frame", { Name = "Level", BackgroundColor3 = th.accent, BorderSizePixel = 0, Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) }, tl)
	corner(lv, th.radius)
	if th.name == "cartoon-outline" then stroke(lv, th.strokeColor, 3, 0) end
	label(ui, lv, tostring(pick(data, "level", 12)), { TextXAlignment = Enum.TextXAlignment.Center, FontFace = th.fontBold, TextSize = 24, TextColor3 = th.ink })
	local bars = make("Frame", { Name = "Bars", BackgroundTransparency = 1, Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -62, 1, 0) }, tl)
	list(bars, true, 8).VerticalAlignment = Enum.VerticalAlignment.Center
	local hpBar = ui:ProgressBar(bars, { value = hp / hpMax, color = th.danger, text = `{hp} / {hpMax}`, height = 24, name = "Health" })
	local enBar = ui:ProgressBar(bars, { value = en / enMax, color = th.accent, text = `{en} / {enMax}`, height = 20, name = "Energy", layoutOrder = 2 })
	-- top right: coins
	local coins: any = make("Frame", {
		Name = "Coins", BackgroundColor3 = th.panel, BackgroundTransparency = math.max(th.panelTransparency, 0.15), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44),
	}, frame)
	skin(ui, coins, { radius = 22, stroke = th.panelStroke, strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency })
	pad(coins, 10, 0, 16, 0)
	list(coins, false, 8).VerticalAlignment = Enum.VerticalAlignment.Center
	ui:Icon(coins, "coin", { size = 28 })
	label(ui, coins, string.format("%d", pick(data, "coins", 1250)), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44), FontFace = th.fontBold, TextSize = th.sizeTitle, LayoutOrder = 2 })
	-- right: menu buttons
	local menu = make("Frame", { Name = "Menu", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(52, 204) }, frame)
	list(menu, true, 12)
	local buttons: { [string]: ButtonHandle } = {}
	for i, name in { "armour", "cart", "gear" } do
		buttons[name] = ui:IconButton(menu, { icon = name, size = UDim2.fromOffset(52, 56), layoutOrder = i, name = "Menu_" .. name, variant = if name == "gear" then "secondary" else "primary", onClick = if data.onMenu then function() data.onMenu(name) end else nil })
	end
	-- bottom: hotbar
	local bar: any = make("Frame", { Name = "Hotbar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0, 5 * 64 + 4 * 8, 0, 64) }, frame)
	make("UISizeConstraint", { MaxSize = Vector2.new(5 * 64 + 4 * 8, 64) }, bar)
	list(bar, false, 8)
	local hotbar: { ItemData } = pick(data, "hotbar", { DEFAULT_ITEMS[1], DEFAULT_ITEMS[2], DEFAULT_ITEMS[3], { empty = true }, { empty = true } })
	local slots: { SlotHandle } = {}
	for i = 1, 5 do
		local it = hotbar[i] or { empty = true }
		local s = ui:Slot(bar, it, UDim2.fromOffset(64, 64))
		s.Root.LayoutOrder = i
		label(ui, s.Root, tostring(i), { Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(16, 16), TextSize = 12, FontFace = th.fontBold, TextColor3 = th.fieldTextDim, Active = false })
		slots[i] = s
	end
	if slots[1] then slots[1].SetSelected(true) end
	handle.Widgets = { Health = hpBar, Energy = enBar, Buttons = buttons, Hotbar = slots }
end

SCREENS.confirm = function(ui, stage, data, handle)
	local d = ui:ConfirmDialog(stage, {
		title = pick(data, "title", "Delete this item?"), message = pick(data, "message", "The Ion Blade will be removed from your inventory. This cannot be undone."),
		confirmText = pick(data, "confirmText", "Delete"), cancelText = pick(data, "cancelText", "Keep it"), danger = pick(data, "danger", true),
		onConfirm = data.onConfirm, onCancel = data.onCancel,
	})
	handle.Widgets = { Dialog = d }
end

----------------------------------------------------------------------
-- mount, demo, fit
----------------------------------------------------------------------

export type MountOptions = {
	theme: (string | Theme)?, -- default "flat-modern"
	screen: string?, -- shop | inventory | settings | hud | confirm (default "inventory")
	data: Data?,
	backdrop: boolean?, -- paint a theme background behind the screen (default false)
	displayOrder: number?,
	name: string?,
}

function Kit.mount(parent: Instance, opts: MountOptions?): Handle
	local o: MountOptions = opts or {}
	local screen = o.screen or "inventory"
	local build = SCREENS[screen]
	if not build then
		error(`UIForgerKit: unknown screen "{screen}". Use one of: {table.concat(Kit.screens, ", ")}`, 2)
	end
	local ui = Kit.new(o.theme or "flat-modern")
	local gui: Instance
	local stage: any
	if parent:IsA("GuiObject") then
		stage = make("Frame", {
			Name = o.name or ("UIForger_" .. screen), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ClipsDescendants = true,
		}, parent)
		gui = stage
	else
		local sg: any = make("ScreenGui", {
			Name = o.name or ("UIForger_" .. screen), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, DisplayOrder = o.displayOrder or 10,
		}, nil)
		stage = make("Frame", { Name = "Stage", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, sg)
		sg.Parent = parent
		gui = sg
	end
	if o.backdrop then
		local bg = make("Frame", { Name = "Backdrop", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 0, Active = false }, stage)
		make("UIGradient", { Color = ColorSequence.new(ui.theme.backdrop, ui.theme.backdropEnd), Rotation = 125 }, bg)
	end
	local handle: Handle
	handle = {
		Gui = gui, Stage = stage, UI = ui, Screen = screen, Theme = ui.theme, Widgets = {},
		Destroy = function()
			ui:Destroy()
			if gui.Parent then gui:Destroy() end
		end,
	}
	build(ui, stage, o.data or {}, handle)
	return handle
end

-- Mounts a screen with default content and a themed backdrop into the local PlayerGui.
function Kit.demo(screen: string, theme: string?): Handle
	local player = Players.LocalPlayer
	if not player then
		error("UIForgerKit.demo needs a LocalPlayer (run it from a LocalScript or in a playtest client)", 2)
	end
	return Kit.mount(player:WaitForChild("PlayerGui"), { screen = screen, theme = theme or "neon", backdrop = true })
end

-- Optional: shrink a block on small screens. `reference` decides the size
-- (default: target's parent). Touch targets shrink too, so keep minScale near 0.8.
function Kit.fitScale(target: GuiObject, design: Vector2, minScale: number?, maxScale: number?, reference: GuiObject?): () -> ()
	local ref: GuiObject? = reference or (target.Parent :: any)
	local us: UIScale = target:FindFirstChildOfClass("UIScale") or make("UIScale", nil, target)
	local function update()
		if not ref then return end
		local a = ref.AbsoluteSize
		if a.X <= 0 or a.Y <= 0 then return end
		us.Scale = math.clamp(math.min(a.X / design.X, a.Y / design.Y), minScale or 0.8, maxScale or 1)
	end
	local conn: RBXScriptConnection? = nil
	if ref then conn = ref:GetPropertyChangedSignal("AbsoluteSize"):Connect(update) end
	update()
	return function()
		if conn then conn:Disconnect() end
	end
end

return Kit
