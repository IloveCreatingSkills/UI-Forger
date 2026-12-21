--!strict
--[[
	UIForgerKit 0.5.0 (UI Forger, Route C: Luau UI, no images)

	One ModuleScript. Put it anywhere a LocalScript can require it.
	Everything is built from Frames, UICorner, UIStroke, UIGradient and
	TextLabels. No image assets, nothing is uploaded.

		local Kit = require(path.to.UIForgerKit)
		local handle = Kit.mount(playerGui, { theme = "neon", screen = "inventory" })
		-- later: handle.Close() (short animation) or handle.Destroy()
		Kit.demo("shop", "glass")   -- zero data, mounts into the local PlayerGui
		Kit.describe()              -- prints themes, screens, data keys and icon names

	Names are forgiving: "Cartoon", "flat", "sci-fi", "store" and "backpack"
	all work. Items can be plain strings, prices can be text ("1.2k"), a
	missing icon is guessed from the item name, unknown keys get a warning.

	Themes:  neon, cartoon-outline, glass, flat-modern
	Screens: shop, inventory, settings, hud, confirm, rewards, quests, pause
	Parts:   Kit.new(theme) gives Window, Button, IconButton, SlotGrid,
	         TabBar, ProgressBar, Toggle, Slider, StatRow, Divider, Badge,
	         ConfirmDialog, Icon. ui:Destroy() cleans up everything.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Kit = {}
Kit.Version = "0.5.0"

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
	fontTitle: Font?, -- window titles (default fontBold)
	titleColor: Color3?, -- window title colour (default text)
	titleStroke: Color3?, -- outline around the title letters
	titleUpper: boolean?,
	soft: { color: Color3, transparency: number, blur: number, dy: number }?, -- UIShadow behind windows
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
	mythic = hex("#ff5fa2"),
}

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local function gotham(weight: Enum.FontWeight): Font
	return Font.new(GOTHAM, weight, Enum.FontStyle.Normal)
end

-- A font that ships with Roblox, by its Enum.Font name; the fallback if it is missing.
local function enumFont(name: string, fallback: Font): Font
	local ok, f = pcall(function()
		return Font.fromEnum((Enum.Font :: any)[name])
	end)
	return if ok and typeof(f) == "Font" then f else fallback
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
		soft = { color = hex("#22e6ff"), transparency = 0.72, blur = 26, dy = 0 },
		shine = { transparency = 0.88, height = 1 },
		fontBold = gotham(Enum.FontWeight.Bold), fontMedium = gotham(Enum.FontWeight.Medium),
		fontRegular = gotham(Enum.FontWeight.Regular),
		fontTitle = enumFont("Michroma", gotham(Enum.FontWeight.Bold)), titleUpper = true,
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
		soft = { color = hex("#3b2314"), transparency = 0.78, blur = 18, dy = 8 },
		shine = { transparency = 0.45, height = 3 },
		fontBold = enumFont("FredokaOne", gotham(Enum.FontWeight.Heavy)), fontMedium = gotham(Enum.FontWeight.Bold),
		fontRegular = gotham(Enum.FontWeight.Medium),
		titleColor = hex("#ffffff"), titleStroke = hex("#3b2314"),
		sizeTitle = 24, sizeBody = 17, sizeSmall = 14,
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
		soft = { color = hex("#0b1228"), transparency = 0.72, blur = 30, dy = 10 },
		shine = { transparency = 0.55, height = 1 },
		fontTitle = gotham(Enum.FontWeight.Bold),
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
		soft = { color = hex("#000000"), transparency = 0.6, blur = 28, dy = 12 },
		shine = { transparency = 0.82, height = 1 },
		fontBold = enumFont("BuilderSansBold", gotham(Enum.FontWeight.SemiBold)),
		fontMedium = enumFont("BuilderSansMedium", gotham(Enum.FontWeight.Medium)),
		fontRegular = enumFont("BuilderSans", gotham(Enum.FontWeight.Regular)),
		fontTitle = enumFont("BuilderSansExtraBold", gotham(Enum.FontWeight.Bold)),
		sizeTitle = 20, sizeBody = 16, sizeSmall = 14,
		rarity = RARITY,
	},
}
Kit.themes = themes
Kit.themeNames = { "neon", "cartoon-outline", "glass", "flat-modern" }
Kit.screens = { "shop", "inventory", "settings", "hud", "confirm", "rewards", "quests", "pause" }
Kit.iconNames = {
	"close", "plus", "minus", "check", "arrow-up", "arrow-down", "arrow-left", "arrow-right",
	"star", "heart", "shield", "coin", "gear", "lock", "bolt", "home", "cart", "gift", "info", "play",
	"blaster", "sword", "flask", "chip", "crystal", "battery", "armour", "warning",
	"pickaxe", "key", "chest", "potion", "potion-blue", "potion-green", "potion-purple", "boots", "crown",
	"rocket", "magnet", "trophy", "pin", "backpack", "pause", "exit", "question", "clock", "scroll",
	"egg", "paw", "flame", "skull", "hammer", "wrench", "music", "sound",
}

-- Forgiving names: case, spaces, "-" and "_" do not matter, and common
-- words map to a theme or a screen ("cartoon", "flat", "sci-fi", "store").
local function squash(s: string): string
	return (string.gsub(string.lower(s), "[^%w]", ""))
end

local THEME_ALIASES: { [string]: string } = {
	neon = "neon", scifi = "neon", cyber = "neon", cyberpunk = "neon", futuristic = "neon", future = "neon",
	space = "neon", tech = "neon", dark = "neon", glow = "neon", shooter = "neon",
	cartoon = "cartoon-outline", cartoonoutline = "cartoon-outline", cartoony = "cartoon-outline", toon = "cartoon-outline",
	outline = "cartoon-outline", kids = "cartoon-outline", simulator = "cartoon-outline", fun = "cartoon-outline",
	bright = "cartoon-outline", playful = "cartoon-outline", comic = "cartoon-outline", tycoon = "cartoon-outline", obby = "cartoon-outline",
	glass = "glass", glassy = "glass", frosted = "glass", frost = "glass", ios = "glass", translucent = "glass",
	flat = "flat-modern", flatmodern = "flat-modern", modern = "flat-modern", minimal = "flat-modern",
	clean = "flat-modern", simple = "flat-modern", default = "flat-modern", slate = "flat-modern",
}
local SCREEN_ALIASES: { [string]: string } = {
	shop = "shop", store = "shop", market = "shop", marketplace = "shop", buy = "shop", shopping = "shop", itemshop = "shop",
	inventory = "inventory", inv = "inventory", backpack = "inventory", bag = "inventory", items = "inventory", storage = "inventory",
	settings = "settings", setting = "settings", options = "settings", option = "settings", preferences = "settings", config = "settings",
	hud = "hud", overlay = "hud", ingame = "hud", gameplay = "hud", stats = "hud",
	confirm = "confirm", dialog = "confirm", confirmation = "confirm", popup = "confirm", prompt = "confirm", modal = "confirm",
	rewards = "rewards", reward = "rewards", daily = "rewards", dailyrewards = "rewards", dailyreward = "rewards", login = "rewards", calendar = "rewards",
	quests = "quests", quest = "quests", missions = "quests", mission = "quests", tasks = "quests", challenges = "quests", achievements = "quests",
	pause = "pause", pausemenu = "pause", menu = "pause", gamemenu = "pause", escmenu = "pause",
}
Kit.themeAliases = THEME_ALIASES
Kit.screenAliases = SCREEN_ALIASES

local function resolveName(kind: string, value: any, aliases: { [string]: string }, valid: { string }): string
	local found = if typeof(value) == "string" then aliases[squash(value)] else nil
	if not found then
		error(`UIForgerKit: unknown {kind} "{tostring(value)}". Use one of: {table.concat(valid, ", ")}`, 3)
	end
	return found
end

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

-- One warning per problem, so a weak data table does not flood the output.
local warned: { [string]: boolean } = {}
local quiet = false
local function warnOnce(key: string, msg: string)
	if quiet or warned[key] then
		return
	end
	warned[key] = true
	warn("UIForgerKit: " .. msg)
end

-- "1,250", "1.2k", "$300" and "Free" become numbers; nil when there is none.
local function toNumber(v: any): number?
	if typeof(v) == "number" then
		return v
	elseif typeof(v) ~= "string" then
		return nil
	end
	local s = string.lower(v)
	if string.find(s, "free", 1, true) then
		return 0
	end
	s = string.gsub(s, "[,%s_]", "")
	local digits, suffix = string.match(s, "(%-?%d+%.?%d*)([kmb]?)")
	local n = tonumber(digits)
	if not n then
		return nil
	end
	return n * (if suffix == "k" then 1e3 elseif suffix == "m" then 1e6 elseif suffix == "b" then 1e9 else 1)
end

-- 1250 -> "1,250"
local function commas(n: number): string
	local s = string.format("%d", math.floor(math.abs(n) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return if n < 0 then "-" .. out else out
end
Kit.formatNumber = commas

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
	cut: Color3, -- marks drawn on the icon's own fill: ink on light fills, white on dark ones
}

-- Item and colour icons get a dark outline pass first, so pale shapes read on
-- light fills (cream panels, glass buttons) as well as on dark wells.
local OUTLINE_FRAC = 0.05
local OUTLINED: { [string]: boolean } = {
	blaster = true, sword = true, flask = true, chip = true, crystal = true, battery = true, armour = true,
	shield = true, heart = true, star = true, coin = true, bolt = true, gift = true, warning = true,
	pickaxe = true, key = true, chest = true, potion = true, ["potion-blue"] = true, ["potion-green"] = true,
	["potion-purple"] = true, boots = true, crown = true, rocket = true, magnet = true, trophy = true, pin = true,
	backpack = true, egg = true, paw = true, flame = true, skull = true, hammer = true, wrench = true, scroll = true,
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
local WOOD, WOOD_DARK = hex("#b9773f"), hex("#7a4a22")
local GOLD, GOLD_DARK = hex("#ffd34d"), hex("#e0a526")
local WHITE = Color3.new(1, 1, 1)

-- corked bottle, liquid colour per variant
local function potion(ic: IconCtx, liquid: Color3)
	ibox(ic, 0.4, 0.07, 0.2, 0.12, hex("#a86b3c"), 0.3)
	ibox(ic, 0.42, 0.17, 0.16, 0.14, hex("#dff1f8"), 0.2, 0, 0.1)
	ibox(ic, 0.23, 0.28, 0.54, 0.62, hex("#dff1f8"), 0.32, 0, 0.1)
	ibox(ic, 0.27, 0.45, 0.46, 0.41, liquid, 0.3)
	ibox(ic, 0.31, 0.35, 0.07, 0.42, WHITE, 0.5, 0, 0.45)
end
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
	end
	if #ic.strokes > 0 then
		self.maid:give(root:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	end
	root.Parent = parent
	return root
end

-- An icon over a badge or a shade: every shape gets the same ZIndex, so it
-- also shows in a ScreenGui with Global ZIndexBehavior.
local function liftZ(root: GuiObject, z: number): GuiObject
	root.ZIndex = z
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = z
		end
	end
	return root
end

-- Motion (Kit.mount, unless animate = false or the player turned on reduced motion):
-- cards and rows made while a screen opens pop in one after another ...
local function enlist(ui: UI, inst: GuiObject)
	if ui.stagger then
		table.insert(ui.stagger, inst)
	end
end

-- ... and a claimed reward bursts: a white flash, a ring and eight rays, removed after 0.6 s.
local function burst(ui: UI, target: any)
	if not (ui.motion and target and target.Parent) then
		return
	end
	local th = ui.theme
	local col = if th.name == "cartoon-outline" then GOLD else th.accent
	local info = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fx = make("Frame", { Name = "Burst", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Active = false }, target)
	local flash = make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 7 }, fx)
	corner(flash, th.radius + 2)
	tween(flash, { BackgroundTransparency = 1 }, info)
	local ring = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24), ZIndex = 8 }, fx)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
	tween(ring, { Size = UDim2.fromOffset(150, 150) }, info)
	tween(stroke(ring, col, 5, 0), { Transparency = 1, Thickness = 1 }, info)
	for i = 0, 7 do
		local a = math.rad(45 * i + 22.5)
		local ray = make("Frame", {
			BackgroundColor3 = col, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(a),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 5), ZIndex = 8,
		}, fx)
		corner(ray, 2)
		tween(ray, { Position = UDim2.new(0.5, math.cos(a) * 72, 0.5, math.sin(a) * 72), Size = UDim2.fromOffset(24, 4), BackgroundTransparency = 1 }, info)
	end
	task.delay(0.6, function()
		fx:Destroy()
	end)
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
	elseif variant == "success" then
		local s = th.success
		return { n = s, h = lighten(s, 0.15), p = darken(s, 0.2), d = s:Lerp(th.panel, 0.7),
			tn = if glass then 0.2 else 0, th = if glass then 0.05 else 0, text = th.ink, gradMul = th.gradMul }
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
	icon: string?, -- icon in a round badge before the title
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
	-- soft depth (a glow for neon) from UIShadow where the engine has it
	local soft = th.soft
	if soft then
		pcall(function()
			make("UIShadow", {
				Color = soft.color, Transparency = soft.transparency, BlurRadius = UDim.new(0, soft.blur),
				Offset = UDim2.fromOffset(0, soft.dy),
			}, panel)
		end)
	end
	local plate: any = make("Frame", {
		Name = "Plate", BackgroundColor3 = th.plate, BackgroundTransparency = th.plateTransparency,
		BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 52),
	}, panel)
	skin(self, plate, { radius = th.radius + 2, stroke = if th.name == "cartoon-outline" then th.strokeColor else nil, strokeTh = th.strokeThickness, shine = true })
	local titleText = props.title or ""
	local title = label(self, plate, if th.titleUpper then string.upper(titleText) else titleText, {
		Name = "Title", Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -72, 1, 0),
		FontFace = th.fontTitle or th.fontBold, TextSize = th.sizeTitle,
		TextColor3 = th.titleColor or (if th.name == "cartoon-outline" then th.ink else th.text),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if th.titleStroke then
		make("UIStroke", { Color = th.titleStroke, Thickness = 2.5, LineJoinMode = Enum.LineJoinMode.Round }, title)
	end
	-- the screen's icon in a round badge before the title
	if props.icon then
		local cartoon = th.name == "cartoon-outline"
		local well: any = make("Frame", {
			Name = "TitleIcon", BackgroundColor3 = if cartoon then Color3.new(1, 1, 1) else th.field,
			BackgroundTransparency = if th.name == "glass" then 0.45 else 0, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(42, 42),
		}, plate)
		corner(well, 999)
		stroke(well, if cartoon then th.strokeColor else th.accent, if cartoon then 3 else 1.5, if th.name == "glass" then 0.35 else 0)
		local ic = self:Icon(well, props.icon, { size = 26 })
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.Size = UDim2.fromScale(0.64, 0.64)
		title.Position = UDim2.fromOffset(58, 0)
		title.Size = UDim2.new(1, -114, 1, 0)
	end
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
			local badge: any = plate:FindFirstChild("TitleIcon")
			if badge then
				badge.Size = UDim2.fromOffset(if short then 34 else 42, if short then 34 else 42)
			end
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
	equipped: boolean?, badge: string?,
}
export type SlotHandle = {
	Root: TextButton, SetSelected: (boolean) -> (), SetDisabled: (boolean) -> (), SetEquipped: (boolean) -> (),
	Simulate: (string) -> (), GetState: () -> string,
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
	enlist(self, face)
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
		dimmer = make("Frame", { Name = "Dim", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, Active = false, ZIndex = 2 }, face)
		corner(dimmer, th.radius)
		-- a disabled (locked) item shows a padlock on the shade
		liftZ(self:Icon(dimmer, "lock", { size = 22, color = WHITE, position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5) }), 3)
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
	-- equipped: a round check badge in the top left corner
	local check: any = make("Frame", {
		Name = "Equipped", BackgroundColor3 = th.success, BorderSizePixel = 0, Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(18, 18), Visible = item.equipped == true and not empty, ZIndex = 3, Active = false,
	}, face)
	corner(check, 9)
	stroke(check, th.ink, if cartoon then 2 else 1, 0)
	liftZ(self:Icon(check, "check", { size = 12, color = th.ink, position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5) }), 4)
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
		SetEquipped = function(v: boolean) check.Visible = v and not empty end,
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
	Gui: Instance, Stage: Frame, UI: UI, Screen: string, Theme: Theme, Widgets: { [string]: any },
	Destroy: () -> (), -- removes it at once
	Close: () -> (), -- short close animation, then Destroy
}

-- The close button of a screen: close it, then tell the game.
local function closer(data: Data, handle: Handle): () -> ()
	return function()
		handle.Close()
		if data.onClose then
			data.onClose()
		end
	end
end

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
	local want = squash(tab)
	if want == "all" then
		local out: { ItemData } = table.clone(items)
		return out
	end
	local out: { ItemData } = {}
	for _, it in items do
		if it.category and squash(it.category) == want then table.insert(out, it) end
	end
	return out
end

----------------------------------------------------------------------
-- Forgiving data: every screen's data goes through normalizeData first.
-- Keys are case-insensitive and have aliases; items can be strings or a
-- dictionary; numbers can be text; unknown keys get one warning each.
----------------------------------------------------------------------

local SCREEN_KEYS: { [string]: { string } } = {
	shop = { "title", "coins", "currency", "items", "tabs", "progress", "onBuy", "onClose" },
	inventory = { "title", "items", "tabs", "actionText", "onEquip", "onDrop", "onClose" },
	settings = { "title", "toggles", "sliders", "onChange", "onClose" },
	hud = { "health", "maxHealth", "energy", "maxEnergy", "level", "coins", "currency", "hotbar", "onMenu" },
	confirm = { "title", "message", "icon", "confirmText", "cancelText", "danger", "onConfirm", "onCancel" },
	rewards = { "title", "rewards", "day", "claimed", "nextIn", "onClaim", "onClose" },
	quests = { "title", "quests", "tabs", "currency", "onClaim", "onClose" },
	pause = { "title", "buttons", "onResume", "onSettings", "onShop", "onHelp", "onLeave", "onButton", "onClose" },
}
Kit.screenKeys = SCREEN_KEYS

local DATA_ALIASES: { [string]: string } = {
	progressbar = "progress", tierprogress = "progress", tier = "progress",
	products = "items", goods = "items", offers = "items", catalog = "items", catalogue = "items", stock = "items",
	list = "items", entries = "items", pets = "items", weapons = "items", tools = "items",
	money = "coins", cash = "coins", gold = "coins", gems = "coins", gem = "coins", balance = "coins", wallet = "coins", points = "coins",
	heading = "title", header = "title", name = "title", label = "title",
	categories = "tabs", filters = "tabs",
	hp = "health", maxhp = "maxHealth", healthmax = "maxHealth", stamina = "energy", mana = "energy",
	maxstamina = "maxEnergy", maxmana = "maxEnergy", energymax = "maxEnergy", lvl = "level",
	text = "message", body = "message", description = "message", question = "message",
	switches = "toggles", checkboxes = "toggles", ranges = "sliders",
	toolbar = "hotbar", hotbaritems = "hotbar", slots = "hotbar", quickbar = "hotbar",
	onpurchase = "onBuy", buy = "onBuy", purchase = "onBuy", onbuyitem = "onBuy",
	equip = "onEquip", onequipitem = "onEquip", drop = "onDrop", close = "onClose", onexit = "onClose",
	confirm = "onConfirm", onyes = "onConfirm", onok = "onConfirm", cancel = "onCancel", onno = "onCancel",
	changed = "onChange", onchanged = "onChange", menu = "onMenu",
	yestext = "confirmText", oktext = "confirmText", notext = "cancelText",
	buttontext = "actionText", equiptext = "actionText", currencyicon = "currency", coinicon = "currency",
	days = "rewards", prizes = "rewards", dailyrewards = "rewards", calendar = "rewards", today = "day", currentday = "day",
	streak = "day", claimeddays = "claimed", collected = "claimed", nextreward = "nextIn", countdown = "nextIn", timeleft = "nextIn",
	missions = "quests", tasks = "quests", challenges = "quests", objectives = "quests", achievements = "quests",
	options = "buttons", actions = "buttons", menuitems = "buttons",
	claim = "onClaim", collect = "onClaim", oncollect = "onClaim", onclaimreward = "onClaim",
	resume = "onResume", oncontinue = "onResume", onplay = "onResume", leave = "onLeave", quit = "onLeave", onquit = "onLeave",
	settings = "onSettings", onoptions = "onSettings", shop = "onShop", store = "onShop", onstore = "onShop", help = "onHelp",
	click = "onButton", onclick = "onButton", onpress = "onButton", onselect = "onButton",
}

local ITEM_KEYS: { [string]: string } = {
	id = "id", key = "id", itemid = "id",
	name = "name", title = "name", label = "name", displayname = "name", itemname = "name",
	icon = "icon", image = "icon", iconname = "icon", emoji = "icon", sprite = "icon", picture = "icon", glyph = "icon",
	count = "count", amount = "count", qty = "count", quantity = "count", stack = "count", number = "count",
	rarity = "rarity", tier = "rarity", quality = "rarity", grade = "rarity", rank = "rarity",
	category = "category", type = "category", group = "category", tab = "category", kind = "category", section = "category", class = "category",
	description = "description", desc = "description", info = "description", text = "description", details = "description",
	about = "description", lore = "description", tooltip = "description",
	stats = "stats", stat = "stats", attributes = "stats", properties = "stats",
	price = "price", cost = "price", robux = "price", coins = "price", gems = "price", value = "price",
	owned = "owned", isowned = "owned", bought = "owned", purchased = "owned", unlocked = "owned",
	equipped = "equipped", isequipped = "equipped", equip = "equipped", active = "equipped", worn = "equipped",
	disabled = "disabled", locked = "disabled", islocked = "disabled", empty = "empty",
	badge = "badge", tag = "badge", ribbon = "badge", sale = "badge", flag = "badge", banner = "badge", deal = "badge",
}
Kit.itemFields = "name, icon, price, rarity, category, count, description, stats, owned, equipped, badge, disabled"

local RARITY_ORDER = { "common", "uncommon", "rare", "epic", "legendary", "mythic" }
local RARITY_WORDS: { [string]: string } = {
	common = "common", normal = "common", basic = "common", standard = "common", grey = "common", gray = "common", white = "common",
	uncommon = "uncommon", green = "uncommon",
	rare = "rare", blue = "rare",
	epic = "epic", purple = "epic", superrare = "epic", veryrare = "epic", special = "epic",
	legendary = "legendary", legend = "legendary", gold = "legendary", golden = "legendary", orange = "legendary",
	mythic = "mythic", mythical = "mythic", secret = "mythic", exotic = "mythic", divine = "mythic", ultra = "mythic", red = "mythic", pink = "mythic",
}

-- Shop and HUD currency: the icon name, and the word used in messages.
local CURRENCY_WORDS: { [string]: string } = {
	coin = "coins", crystal = "gems", star = "stars", heart = "hearts", bolt = "energy", gift = "tickets",
}

local function truthy(v: any): boolean
	if typeof(v) == "string" then
		local s = squash(v)
		return s == "true" or s == "yes" or s == "y" or s == "1" or s == "on"
	end
	return v == true or (typeof(v) == "number" and v ~= 0)
end

local function normalizeStats(v: any): { { string } }?
	if typeof(v) ~= "table" then
		return nil
	end
	local out: { { string } } = {}
	if #v > 0 then
		for _, s in v do
			if typeof(s) == "table" then
				table.insert(out, { tostring(s[1] or s.label or s.name or ""), tostring(s[2] or s.value or "") })
			else
				local a, b = string.match(tostring(s), "^(.-):%s*(.+)$")
				table.insert(out, { a or tostring(s), b or "" })
			end
		end
	else
		for k, val in v do
			table.insert(out, { tostring(k), tostring(val) })
		end
		table.sort(out, function(a, b) return a[1] < b[1] end)
	end
	return out
end

local function normalizeItem(raw: any, index: number, ctx: string): ItemData
	local src: { [any]: any } = if typeof(raw) == "table" then raw else { name = tostring(raw) }
	local it: { [string]: any } = {}
	for k, v in src do
		local canon = ITEM_KEYS[squash(tostring(k))]
		if canon then
			if it[canon] == nil then
				it[canon] = v
			end
		elseif typeof(k) == "string" then
			warnOnce(`{ctx}.item.{k}`, `{ctx} items ignore the key "{k}". Item keys: {Kit.itemFields}`)
		end
	end
	if truthy(it.empty) then
		return { empty = true }
	end
	for _, k in { "name", "category", "description" } do
		if it[k] ~= nil then
			it[k] = tostring(it[k])
		end
	end
	if it.badge ~= nil then
		it.badge = if it.badge == true then "NEW" elseif it.badge == false then nil else tostring(it.badge)
	end
	it.price = toNumber(it.price)
	it.count = toNumber(it.count)
	for _, k in { "owned", "equipped", "disabled" } do
		if it[k] ~= nil then
			it[k] = truthy(it[k])
		end
	end
	-- rarity: any case, colour words, or a number 1-6; unknown -> common
	local r = it.rarity
	if typeof(r) == "number" then
		it.rarity = RARITY_ORDER[math.clamp(math.floor(r), 1, #RARITY_ORDER)]
	elseif r ~= nil then
		local found = RARITY_WORDS[squash(tostring(r))]
		if not found then
			warnOnce("rarity:" .. tostring(r), `unknown rarity "{tostring(r)}", using common. Rarities: {table.concat(RARITY_ORDER, ", ")}`)
		end
		it.rarity = found or "common"
	end
	-- icon: a known name or alias, else a guess from the name, else a gift box
	local icon = resolveIcon(it.icon)
	if not icon then
		local guess = guessIcon(it.name) or guessIcon(it.category) or guessIcon(it.description)
		if it.icon ~= nil then
			warnOnce("icon:" .. tostring(it.icon), `no icon named "{tostring(it.icon)}", showing "{guess or "gift"}". All names: Kit.describe("icons")`)
		elseif not guess then
			warnOnce("guess:" .. tostring(it.name), `no icon fits "{tostring(it.name)}", showing "gift". Set icon to a name from Kit.iconNames`)
		end
		icon = guess or "gift"
	end
	it.icon = icon
	it.stats = normalizeStats(it.stats)
	it.id = if it.id ~= nil then tostring(it.id) elseif it.name then squash(it.name) else "item" .. index
	return it :: any
end

local function normalizeItems(v: any, ctx: string, numberKey: string): { ItemData }
	local list: { ItemData } = {}
	if typeof(v) ~= "table" then
		warnOnce(ctx .. ".items", `{ctx} items must be a list of item tables or names`)
		return list
	end
	if #v > 0 then
		for i, raw in v do
			table.insert(list, normalizeItem(raw, i, ctx))
		end
	else
		-- a dictionary: { ["Speed Boots"] = { price = 400 } } or { ["Speed Boots"] = 400 }
		local keys: { any } = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for i, k in keys do
			local raw = v[k]
			local entry: { [any]: any } = if typeof(raw) == "table" then table.clone(raw) else { [numberKey] = raw }
			if entry.name == nil and entry.Name == nil then
				entry.name = tostring(k)
			end
			table.insert(list, normalizeItem(entry, i, ctx))
		end
		if numberKey == "price" then
			table.sort(list, function(a, b) return (a.price or 0) < (b.price or 0) end)
		end
	end
	local seen: { [string]: boolean } = {}
	for i, it in list do
		local id = it.id
		if id then
			if seen[id] then
				it.id = id .. "_" .. i
			end
			seen[it.id :: string] = true
		end
	end
	return list
end

-- Tabs from the item categories: "All" plus each category in order. No tab
-- bar at all when the items have fewer than two categories.
local function deriveTabs(items: { ItemData }): { string }?
	local cats: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, it in items do
		local c = it.category
		if c and c ~= "" and squash(c) ~= "all" and not seen[squash(c)] then
			seen[squash(c)] = true
			table.insert(cats, c)
		end
	end
	if #cats < 2 then
		return nil
	end
	table.insert(cats, 1, "All")
	return cats
end

local function normalizeTabs(v: any): { string }?
	if typeof(v) ~= "table" then
		return nil
	end
	local out: { string } = {}
	for _, t in v do
		table.insert(out, tostring(t))
	end
	return if #out > 0 then out else nil
end

-- Settings rows: { "Music" }, { Music = true }, { Volume = 70 } or full tables.
local ROW_KEYS: { [string]: string } = {
	id = "id", key = "id", label = "label", name = "label", title = "label", text = "label",
	value = "value", default = "value", on = "value", enabled = "value", state = "value", checked = "value",
	min = "min", minimum = "min", max = "max", maximum = "max", step = "step", increment = "step", icon = "icon",
}
local function normalizeRows(v: any, slider: boolean): { { [string]: any } }
	local out: { { [string]: any } } = {}
	if typeof(v) ~= "table" then
		return out
	end
	local entries: { { any } } = {}
	if #v > 0 then
		for _, e in v do
			table.insert(entries, { false, e })
		end
	else
		for k, e in v do
			table.insert(entries, { k, e })
		end
		table.sort(entries, function(a, b) return tostring(a[1]) < tostring(b[1]) end)
	end
	for _, pair in entries do
		local key, e = pair[1], pair[2]
		local row: { [string]: any } = {}
		if typeof(e) == "table" then
			for k, x in e do
				local c = ROW_KEYS[squash(tostring(k))]
				if c then
					row[c] = x
				end
			end
		elseif key == false then
			row.label = e
		else
			row.value = e
		end
		local name = row.label or (if key ~= false then key else nil) or row.id or "Option"
		row.label = tostring(name)
		row.id = tostring(row.id or squash(row.label))
		if slider then
			local lo, hi = toNumber(row.min) or 0, toNumber(row.max) or 100
			if hi <= lo then
				hi = lo + 1
			end
			local span = hi - lo
			row.min, row.max = lo, hi
			row.value = math.clamp(toNumber(row.value) or (lo + hi) / 2, lo, hi)
			row.step = toNumber(row.step) or (if span > 20 then 5 elseif span > 2 then 1 else span / 20)
		else
			row.value = if row.value == nil then true else truthy(row.value)
		end
		table.insert(out, row)
	end
	return out
end

-- Quests: name, description, progress, goal, reward, icon, claimed, category.
local QUEST_KEYS: { [string]: string } = {
	id = "id", key = "id", name = "name", title = "name", label = "name", quest = "name", text = "name",
	description = "description", desc = "description", info = "description", details = "description", subtitle = "description",
	progress = "progress", current = "progress", count = "progress", value = "progress", have = "progress",
	goal = "goal", target = "goal", max = "goal", total = "goal", required = "goal", need = "goal",
	reward = "reward", prize = "reward", coins = "reward", payout = "reward",
	icon = "icon", image = "icon", claimed = "claimed", collected = "claimed",
	complete = "complete", completed = "complete", done = "complete",
	category = "category", type = "category", tab = "category", group = "category",
}
local function normalizeQuests(v: any): { { [string]: any } }
	local out: { { [string]: any } } = {}
	if typeof(v) ~= "table" then
		return out
	end
	for i, e in v do
		local q: { [string]: any } = {}
		if typeof(e) == "table" then
			for k, x in e do
				local c = QUEST_KEYS[squash(tostring(k))]
				if c and q[c] == nil then
					q[c] = x
				end
			end
		else
			q.name = e
		end
		q.name = tostring(q.name or (if typeof(i) == "string" then i else "Quest " .. tostring(i)))
		q.goal = math.max(toNumber(q.goal) or 1, 1)
		q.progress = math.clamp(toNumber(q.progress) or (if truthy(q.complete) then q.goal else 0), 0, q.goal)
		q.reward = toNumber(q.reward)
		q.claimed = truthy(q.claimed)
		q.id = tostring(q.id or (squash(q.name) .. tostring(i)))
		q.icon = resolveIcon(q.icon) or guessIcon(q.name) or "scroll"
		if q.description ~= nil then
			q.description = tostring(q.description)
		end
		if q.category ~= nil then
			q.category = tostring(q.category)
		end
		table.insert(out, q)
	end
	return out
end

local NUMBER_KEYS = { "coins", "health", "maxHealth", "energy", "maxEnergy", "level", "day", "claimed", "nextIn" }

local function normalizeData(screen: string, raw: any): Data
	local out: Data = {}
	if raw == nil then
		return out
	elseif typeof(raw) ~= "table" then
		warnOnce("data:" .. screen, `data must be a table, got {typeof(raw)}; using the defaults`)
		return out
	end
	local keys = SCREEN_KEYS[screen] or {}
	local lookup: { [string]: string } = {}
	for _, k in keys do
		lookup[squash(k)] = k
	end
	local gemWords = false
	for k, v in raw do
		local name = tostring(k)
		local sq = squash(name)
		local alias = DATA_ALIASES[sq]
		local canon = lookup[sq] or (if alias then lookup[squash(alias)] else nil)
		if not canon then
			warnOnce(`data:{screen}:{name}`, `{screen} ignores the data key "{name}". Keys: {table.concat(keys, ", ")}`)
		elseif string.sub(canon, 1, 2) == "on" and typeof(v) ~= "function" then
			warnOnce(`data:{screen}:{name}`, `{canon} must be a function, got {typeof(v)}`)
		elseif out[canon] == nil then
			out[canon] = v
			gemWords = gemWords or sq == "gems" or sq == "gem"
		end
	end
	if gemWords and out.currency == nil and lookup.currency then
		out.currency = "gem"
	end
	if out.items ~= nil then
		out.items = normalizeItems(out.items, screen, if screen == "shop" then "price" else "count")
	end
	if out.hotbar ~= nil then
		out.hotbar = normalizeItems(out.hotbar, screen, "count")
	end
	if out.tabs ~= nil then
		out.tabs = normalizeTabs(out.tabs)
	end
	if out.toggles ~= nil then
		out.toggles = normalizeRows(out.toggles, false)
	end
	if out.sliders ~= nil then
		out.sliders = normalizeRows(out.sliders, true)
	end
	if out.rewards ~= nil then
		out.rewards = normalizeItems(out.rewards, screen, "count")
	end
	if out.quests ~= nil then
		out.quests = normalizeQuests(out.quests)
	end
	if typeof(out.claimed) == "table" then
		local n = 0
		for _, c in out.claimed do
			if truthy(c) then
				n += 1
			end
		end
		out.claimed = n
	end
	if out.buttons ~= nil then
		local names: { string } = {}
		local raw: any = if typeof(out.buttons) == "table" then out.buttons else { out.buttons }
		for _, b in raw do
			local n = if typeof(b) == "table" then (b.name or b.text or b.label or b[1]) else b
			if n ~= nil then
				table.insert(names, tostring(n))
			end
		end
		out.buttons = names
	end
	for _, k in NUMBER_KEYS do
		if out[k] ~= nil then
			local n = toNumber(out[k])
			if n == nil then
				warnOnce(`data:{screen}:{k}:nan`, `{k} should be a number, got "{tostring(out[k])}"`)
			end
			out[k] = n
		end
	end
	if out.currency ~= nil then
		out.currency = resolveIcon(out.currency) or guessIcon(tostring(out.currency)) or "coin"
	end
	for _, k in { "title", "message", "confirmText", "cancelText", "actionText" } do
		if out[k] ~= nil then
			out[k] = tostring(out[k])
		end
	end
	return out
end

local SCREENS: { [string]: (UI, Frame, Data, Handle) -> () } = {}

SCREENS.inventory = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local items: { ItemData } = pick(data, "items", DEFAULT_ITEMS)
	local tabs: { string }? = data.tabs or deriveTabs(items)
	local win = ui:Window(stage, { title = pick(data, "title", "Inventory"), icon = "backpack", onClose = closer(data, handle) })
	local body = win.Body
	local shown = if tabs then filterItems(items, tabs[1]) else table.clone(items)
	local tabBar: TabBarHandle? = nil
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

	local function show(item: ItemData?, index: number?)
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
		local verb = pick(data, "actionText", "Equip")
		ui:Button(actions, {
			text = if item.disabled then "Locked" elseif item.equipped then "Unequip" else verb,
			icon = if item.disabled then "lock" elseif item.equipped then "close" else "check",
			variant = if item.equipped then "secondary" else "primary", size = UDim2.new(0.6, -4, 1, 0),
			disabled = item.disabled == true, name = "Equip",
			onClick = function()
				item.equipped = not item.equipped
				local slot = if index then grid.Slots[index] else nil
				if slot then
					slot.SetEquipped(item.equipped == true)
				end
				if data.onEquip then
					data.onEquip(item, item.equipped == true)
				end
				show(item, index)
			end,
		})
		ui:Button(actions, {
			text = "Drop", variant = "secondary", size = UDim2.new(0.4, -4, 1, 0), layoutOrder = 2, name = "Drop", disabled = item.disabled == true,
			onClick = function()
				if data.onDrop then
					data.onDrop(item)
				end
			end,
		})
	end

	if tabs then
		tabBar = ui:TabBar(body, {
			tabs = tabs, size = UDim2.new(1, 0, 0, MIN_TOUCH),
			onChange = function(_, name)
				shown = filterItems(items, name)
				grid.SetItems(shown)
				show(nil)
			end,
		})
	end
	grid = ui:SlotGrid(body, {
		items = shown, selected = 1, onSelect = function(it, i) show(it, i) end,
	})
	show(shown[1], 1)
	local function relayout()
		local w, h = body.AbsoluteSize.X, body.AbsoluteSize.Y
		local top = if tabBar then MIN_TOUCH + 8 else 0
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
	local tabs: { string }? = data.tabs or deriveTabs(products)
	local currency: string = data.currency or "coin"
	local unit = CURRENCY_WORDS[currency] or "coins"
	local win = ui:Window(stage, { title = pick(data, "title", "Shop"), icon = "cart", onClose = closer(data, handle) })
	win.Title.Size = UDim2.new(1, -(win.Title.Position.X.Offset + 214), 1, 0)
	local pill: any = make("Frame", {
		Name = "Coins", BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -56, 0.5, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34),
	}, win.Plate)
	skin(ui, pill, { radius = 17, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 2 else 1, strokeTr = 0.2 })
	pad(pill, 8, 0, 12, 0)
	list(pill, false, 6).VerticalAlignment = Enum.VerticalAlignment.Center
	ui:Icon(pill, currency, { size = 22 })
	local coinLabel = label(ui, pill, commas(coins), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), FontFace = th.fontBold, TextColor3 = th.fieldText, LayoutOrder = 2 })

	local cards: { [string]: ButtonHandle } = {}
	local body = win.Body
	local shown: string = if tabs then tabs[1] else "All"
	local top = if tabs then MIN_TOUCH + 8 else 0
	local scroll: any = make("ScrollingFrame", {
		Name = "Products", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = th.accent, ElasticBehavior = Enum.ElasticBehavior.Never,
	}, body)
	-- Optional bar under the cards: progress = 0.4, or { label = "Tier", value = 2, max = 5 }.
	local pr: any = data.progress
	if pr ~= nil then
		local t: any = if type(pr) == "table" then pr else {}
		local value = tonumber(if type(pr) == "table" then t.value or t.current or t.have else pr) or 0
		local max = tonumber(t.max or t.goal or t.total) or (if value > 1 then 100 else 1)
		local frac = math.clamp(value / math.max(max, 1e-6), 0, 1)
		local amount = if max == 1 or max == 100 then `{math.floor(frac * 100 + 0.5)}%` else `{commas(value)} / {commas(max)}`
		local name = t.label or t.text or t.name
		local bar = ui:ProgressBar(body, { value = frac, height = 24, name = "ShopProgress", text = if name then `{name}  {amount}` else amount, size = UDim2.new(1, -12, 0, 24) })
		bar.Root.Position = UDim2.new(0, 6, 1, -24)
		scroll.Size = UDim2.new(1, 0, 1, -top - 32)
	end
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
		local name = it.name or "this item"
		if coins < price then
			ui:ConfirmDialog(stage, { title = `Not enough {unit}`, message = `You need {commas(price - coins)} more {unit} for {name}.`, single = true, confirmText = "OK", icon = currency })
			return
		end
		ui:ConfirmDialog(stage, {
			title = "Confirm purchase", message = if price > 0 then `Buy {name} for {commas(price)} {unit}?` else `Get {name} for free?`,
			confirmText = if price > 0 then "Buy" else "Get", icon = it.icon or "cart",
			onConfirm = function()
				-- onBuy can return false to cancel (for example when the server says no)
				if data.onBuy and data.onBuy(it) == false then
					return
				end
				coins -= price
				coinLabel.Text = commas(coins)
				it.owned = true
				local b = cards[it.id or ""]
				if b then b.SetText("Owned"); b.SetDisabled(true) end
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
			if squash(shown) == "all" or (it.category ~= nil and squash(it.category) == squash(shown)) then
				order += 1
				local rc = th.rarity[it.rarity or "common"] or th.rarity.common
				local card: any = make("Frame", {
					Name = "Card_" .. (it.id or tostring(order)), BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency,
					BorderSizePixel = 0, LayoutOrder = order,
				}, scroll)
				skin(ui, card, { radius = th.radius + 2, stroke = th.slotStroke, strokeTh = if th.name == "cartoon-outline" then 3 else 1.5, strokeTr = 0.25 })
				enlist(ui, card)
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
				-- rarity chip (top left) and an optional ribbon such as "NEW" or "-20%" (top right corner)
				local chip: any = make("Frame", {
					Name = "Rarity", BackgroundColor3 = rc, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 8),
					AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 17), ZIndex = 2, Active = false,
				}, pic)
				corner(chip, 8)
				pad(chip, 6, 0, 6, 0)
				label(ui, chip, string.upper(it.rarity or "common"), {
					AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 17), FontFace = th.fontBold, TextSize = 11,
					TextColor3 = th.ink, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
				})
				if it.badge then
					local tag: any = make("Frame", {
						Name = "Ribbon", BackgroundColor3 = th.danger, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, 4, 0, 6), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22),
						ZIndex = 6, Rotation = 8, Active = false,
					}, card)
					corner(tag, 6)
					stroke(tag, if th.name == "cartoon-outline" then th.strokeColor else Color3.new(1, 1, 1), 2, if th.name == "cartoon-outline" then 0 else 0.3)
					pad(tag, 8, 0, 8, 0)
					local tl = label(ui, tag, string.upper(tostring(it.badge)), {
						AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), FontFace = th.fontBold, TextSize = 13,
						TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
					})
					make("UIStroke", { Color = darken(th.danger, 0.5), Thickness = 1.5 }, tl)
				end
				label(ui, card, it.name or "", { Name = "ItemName", Position = UDim2.fromOffset(8, picH + 14), Size = UDim2.new(1, -16, 0, 20), FontFace = th.fontBold, TextSize = th.sizeBody - 1, TextColor3 = th.fieldText, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
				local pr = make("Frame", { Name = "Price", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, picH + 36), Size = UDim2.new(1, 0, 0, 20) }, card)
				local pl = list(pr, false, 5)
				pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
				pl.VerticalAlignment = Enum.VerticalAlignment.Center
				local free = (it.price or 0) <= 0
				if not free then ui:Icon(pr, currency, { size = 18 }) end
				label(ui, pr, if free then "FREE" else commas(it.price or 0), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), FontFace = th.fontBold, TextColor3 = if coins >= (it.price or 0) then th.fieldText else th.danger, LayoutOrder = 2 })
				local owned = it.owned == true
				cards[it.id or tostring(order)] = ui:Button(card, {
					text = if owned then "Owned" else "Buy", icon = if owned then "check" else nil, variant = "success", disabled = owned,
					position = UDim2.new(0, 8, 1, -8), anchor = Vector2.new(0, 1), size = UDim2.new(1, -16, 0, 50), name = "Buy",
					onClick = function() buy(it) end,
				})
			end
		end
	end
	local tabBar = if tabs then ui:TabBar(body, { tabs = tabs, onChange = function(_, name) shown = name; build() end }) else nil
	build()
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	refit()
	handle.Widgets = { Window = win, Tabs = tabBar, Cards = cards, Buy = buy, Coins = coinLabel }
end

SCREENS.settings = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local toggles: { { [string]: any } } = pick(data, "toggles", {
		{ id = "music", label = "Music", value = true, icon = "music" }, { id = "sfx", label = "Sound effects", value = true, icon = "sound" },
		{ id = "vibration", label = "Vibration", value = false, icon = "bolt" }, { id = "shadows", label = "Shadows", value = true, icon = "star" },
	})
	local sliders: { { [string]: any } } = pick(data, "sliders", {
		{ id = "volume", label = "Master volume", min = 0, max = 100, value = 70, step = 5, icon = "sound" },
		{ id = "sens", label = "Sensitivity", min = 1, max = 10, value = 5, step = 1, icon = "gear" },
		{ id = "fov", label = "Field of view", min = 50, max = 110, value = 70, step = 5, icon = "pin" },
	})
	local win = ui:Window(stage, { title = pick(data, "title", "Settings"), icon = "gear", maxSize = Vector2.new(620, 600), onClose = closer(data, handle) })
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
	-- every option sits on its own soft strip, with its icon when the data gives one
	local cartoon = th.name == "cartoon-outline"
	local anyIcon = false
	for _, r in toggles do
		anyIcon = anyIcon or r.icon ~= nil
	end
	for _, r in sliders do
		anyIcon = anyIcon or r.icon ~= nil
	end
	local function strip(r: { [string]: any }, h: number): (any, number)
		local f: any = make("Frame", {
			Name = "Row_" .. tostring(r.id), BackgroundColor3 = if cartoon then Color3.new(1, 1, 1) else th.field,
			BackgroundTransparency = if cartoon then 0.35 elseif th.name == "glass" then 0.72 else 0.45,
			BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, h), LayoutOrder = nextOrder(),
		}, scroll)
		corner(f, th.radius)
		pad(f, 12, 0, 10, 0)
		enlist(ui, f)
		if not anyIcon then
			return f, 0
		end
		if r.icon then
			ui:Icon(f, tostring(r.icon), { size = 24, position = UDim2.new(0, 0, 0.5, 0), anchor = Vector2.new(0, 0.5) })
		else
			local dot = make("Frame", {
				Name = "Dot", BackgroundColor3 = th.accent, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(8, 8),
			}, f)
			corner(dot, 4)
		end
		return f, 34
	end
	header("Sound and feel")
	for _, t in toggles do
		local row, x = strip(t, 52)
		label(ui, row, t.label, { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -72 - x, 1, 0) })
		widgets[t.id] = ui:Toggle(row, {
			value = t.value, anchor = Vector2.new(1, 0.5), position = UDim2.new(1, 0, 0.5, 0),
			onChange = function(v) if data.onChange then data.onChange(t.id, v) end end, name = "Toggle_" .. t.id,
		})
	end
	header("Controls")
	for _, s in sliders do
		local row, x = strip(s, 56)
		-- narrow rows: a label of several words wraps onto two lines, one long word gets "..."
		label(ui, row, s.label, { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0.4, -x, 1, 0), TextWrapped = string.find(s.label, " ", 1, true) ~= nil, TextTruncate = Enum.TextTruncate.AtEnd })
		local val = label(ui, row, tostring(s.value), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, FontFace = th.fontBold })
		widgets[s.id] = ui:Slider(row, {
			min = s.min, max = s.max, value = s.value, step = s.step, position = UDim2.fromScale(0.4, 0), size = UDim2.new(0.6, -50, 1, 0),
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
	ui:Button(actions, { text = "Done", icon = "check", size = UDim2.new(0.6, -4, 1, 0), layoutOrder = 2, name = "Done", onClick = closer(data, handle) })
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
	make("UISizeConstraint", { MaxSize = Vector2.new(300, 86) }, tl)
	skin(ui, tl, { radius = th.panelRadius, stroke = th.panelStroke, strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency, glow = true })
	pad(tl, 10, 10, 12, 10)
	local lv = make("Frame", { Name = "Level", BackgroundColor3 = th.accent, BorderSizePixel = 0, Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) }, tl)
	corner(lv, th.radius)
	if th.name == "cartoon-outline" then stroke(lv, th.strokeColor, 3, 0) end
	label(ui, lv, tostring(pick(data, "level", 12)), { TextXAlignment = Enum.TextXAlignment.Center, FontFace = th.fontBold, TextSize = 24, TextColor3 = th.ink })
	local bars = make("Frame", { Name = "Bars", BackgroundTransparency = 1, Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -62, 1, 0) }, tl)
	list(bars, true, 8).VerticalAlignment = Enum.VerticalAlignment.Center
	-- each bar gets its icon (heart, bolt) on the left
	local function vital(name: string, icon: string, v: number, color: Color3, text: string, h: number, order: number): ProgressHandle
		local row = make("Frame", { Name = name .. "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h), LayoutOrder = order }, bars)
		ui:Icon(row, icon, { size = h, position = UDim2.fromScale(0, 0.5), anchor = Vector2.new(0, 0.5) })
		local pb = ui:ProgressBar(row, { value = v, color = color, text = text, height = h, name = name, size = UDim2.new(1, -(h + 6), 0, h) })
		pb.Root.Position = UDim2.fromOffset(h + 6, 0)
		return pb
	end
	local hpBar = vital("Health", "heart", hp / math.max(hpMax, 1), th.danger, `{hp} / {hpMax}`, 24, 1)
	local enBar = vital("Energy", "bolt", en / math.max(enMax, 1), th.accent, `{en} / {enMax}`, 20, 2)
	-- top right: coins
	local coins: any = make("Frame", {
		Name = "Coins", BackgroundColor3 = th.panel, BackgroundTransparency = math.max(th.panelTransparency, 0.15), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44),
	}, frame)
	skin(ui, coins, { radius = 22, stroke = th.panelStroke, strokeTh = th.strokeThickness, strokeTr = th.strokeTransparency })
	pad(coins, 10, 0, 16, 0)
	list(coins, false, 8).VerticalAlignment = Enum.VerticalAlignment.Center
	ui:Icon(coins, data.currency or "coin", { size = 28 })
	label(ui, coins, commas(pick(data, "coins", 1250)), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44), FontFace = th.fontBold, TextSize = th.sizeTitle, LayoutOrder = 2 })
	-- right: menu buttons
	local menu: any = make("Frame", { Name = "Menu", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(52, 204) }, frame)
	local menuList = list(menu, true, 12)
	local buttons: { [string]: ButtonHandle } = {}
	for i, name in { "backpack", "cart", "gear" } do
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
	-- short screens (landscape phones): the menu turns into a row under the coins, clear of
	-- the jump button; on a touch screen held upright the hotbar sits above the jump button
	onSize(ui, frame, function()
		local s = frame.AbsoluteSize
		if s.X <= 0 then
			return
		end
		local short = s.Y < 460
		local touch = false
		pcall(function()
			touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		end)
		menuList.FillDirection = if short then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		menu.AnchorPoint = Vector2.new(1, if short then 0 else 0.5)
		menu.Position = if short then UDim2.new(1, 0, 0, 56) else UDim2.fromScale(1, 0.5)
		menu.Size = if short then UDim2.fromOffset(3 * 52 + 2 * 12, 56) else UDim2.fromOffset(52, 204)
		bar.Position = UDim2.new(0.5, 0, 1, if touch and s.Y > s.X then -96 else 0)
	end)
	handle.Widgets = { Health = hpBar, Energy = enBar, Buttons = buttons, Hotbar = slots }
end

SCREENS.confirm = function(ui, stage, data, handle)
	local d = ui:ConfirmDialog(stage, {
		title = pick(data, "title", "Delete this item?"), message = pick(data, "message", "The Ion Blade will be removed from your inventory. This cannot be undone."),
		confirmText = pick(data, "confirmText", "Delete"), cancelText = pick(data, "cancelText", "Keep it"), danger = pick(data, "danger", true),
		icon = data.icon,
		-- the answer closes the whole screen (and its blur), then tells the game
		onConfirm = function()
			handle.Destroy()
			if data.onConfirm then
				data.onConfirm()
			end
		end,
		onCancel = function()
			handle.Destroy()
			if data.onCancel then
				data.onCancel()
			end
		end,
	})
	handle.Widgets = { Dialog = d }
end

-- Daily rewards: one card per day, today's card is lit, one Claim button.
SCREENS.rewards = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local cartoon = th.name == "cartoon-outline"
	local rewards: { ItemData } = pick(data, "rewards", {
		{ name = "100 Coins", icon = "coin", count = 100 }, { name = "250 Coins", icon = "coin", count = 250 },
		{ name = "5 Gems", icon = "crystal", count = 5, rarity = "rare" }, { name = "Lucky Potion", icon = "potion-green", rarity = "uncommon" },
		{ name = "500 Coins", icon = "coin", count = 500, rarity = "rare" }, { name = "Golden Key", icon = "key", rarity = "epic" },
		{ name = "Mega Chest", icon = "chest", rarity = "legendary" },
	})
	if #rewards == 0 then
		rewards = { { name = "Reward", icon = "gift" } }
	end
	local n = #rewards
	local day = math.clamp(math.floor(pick(data, "day", math.min(3, n))), 1, n)
	local claimed = math.clamp(math.floor(pick(data, "claimed", day - 1)), 0, n)
	local nextIn: number? = data.nextIn
	local win = ui:Window(stage, { title = pick(data, "title", "Daily Rewards"), icon = "gift", maxSize = Vector2.new(760, 560), onClose = closer(data, handle) })
	local body = win.Body
	local FOOT = MIN_TOUCH + 4 + 3
	local grid: any = make("Frame", { Name = "Days", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -(FOOT + 10)) }, body)
	local cards: { any } = {}
	for i, it in rewards do
		local rc = th.rarity[it.rarity or "common"] or th.rarity.common
		local big = i == n and n > 1
		local card: any = make("Frame", { Name = "Day" .. i, BackgroundColor3 = th.field, BackgroundTransparency = th.fieldTransparency, BorderSizePixel = 0 }, grid)
		skin(ui, card, { radius = th.radius + 2, stroke = th.slotStroke, strokeTh = if cartoon then 3 else 1.5, strokeTr = 0.25, glow = true })
		local tint = make("Frame", { Name = "Tint", BackgroundColor3 = rc, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = false }, card)
		corner(tint, th.radius + 2)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, if big then 0.35 else 0.6) }) }, tint)
		label(ui, card, `DAY {i}`, {
			Name = "Day", Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 18), FontFace = th.fontBold,
			TextSize = th.sizeSmall, TextColor3 = th.fieldTextDim, TextXAlignment = Enum.TextXAlignment.Center,
		})
		local ic = ui:Icon(card, it.icon or "gift", { size = 48 })
		ic.Name = "Item"
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.Size = UDim2.fromScale(if big then 0.5 else 0.44, if big then 0.5 else 0.44)
		label(ui, card, if it.count and it.count > 1 then commas(it.count) else (it.name or ""), {
			Name = "Amount", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -6), Size = UDim2.new(1, -8, 0, 20),
			FontFace = th.fontBold, TextSize = th.sizeBody, TextColor3 = th.fieldText, TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local dim = make("Frame", { Name = "Dim", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4, Active = false }, card)
		corner(dim, th.radius + 2)
		local check: any = make("Frame", { Name = "Check", BackgroundColor3 = th.success, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(36, 36), ZIndex = 5, Active = false }, card)
		corner(check, 18)
		stroke(check, th.ink, 2, 0)
		liftZ(ui:Icon(check, "check", { size = 22, color = th.ink, position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5) }), 6)
		cards[i] = card
		enlist(ui, card)
	end
	local foot: any = make("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, FOOT) }, body)
	local note = label(ui, foot, "", { Name = "Note", Size = UDim2.new(0.55, -8, 1, 0), TextColor3 = th.textDim, TextSize = th.sizeSmall, TextWrapped = true })
	local claimBtn: ButtonHandle
	local function hms(s: number): string
		local t = math.max(math.floor(s), 0)
		return string.format("%02d:%02d:%02d", t // 3600, (t % 3600) // 60, t % 60)
	end
	local function paint()
		for i, card in cards do
			local state = if i <= claimed then "claimed" elseif i == day then "today" else "later"
			card:SetAttribute("State", state)
			local s: any = card:FindFirstChildOfClass("UIStroke")
			if s then
				s.Color = if state == "today" then (if cartoon then th.success else th.accent) else th.slotStroke
				s.Thickness = if state == "today" then (if cartoon then 4 else 3) else (if cartoon then 3 else 1.5)
				s.Transparency = if state == "today" then 0 else 0.25
			end
			local g: any = card:FindFirstChild("Glow")
			if g then
				g.Visible = state == "today"
			end
			card.Dim.Visible = state == "claimed"
			card.Check.Visible = state == "claimed"
			card.Item.Visible = state ~= "claimed"
			card.Day.Text = if state == "today" then "TODAY" else `DAY {i}`
			card.Day.TextColor3 = if state == "today" then (if cartoon then th.success else th.accent) else th.fieldTextDim
		end
		local done = claimed >= day
		claimBtn.SetDisabled(done)
		claimBtn.SetText(if done then "Claimed" else "Claim")
		local nextOne = rewards[day + 1]
		note.Text = if not done then `Day {day} is ready. Claim it!`
			elseif nextIn then `Next reward in {hms(nextIn)}`
			elseif nextOne then `Come back tomorrow for {nextOne.name or "the next reward"}!`
			else "You claimed every reward!"
	end
	claimBtn = ui:Button(foot, {
		text = "Claim", icon = "gift", variant = "success", name = "Claim", anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), size = UDim2.new(0.45, 0, 1, 0),
		onClick = function()
			if claimed >= day then
				return
			end
			claimed = day
			paint()
			burst(ui, cards[day])
			if data.onClaim then
				data.onClaim(day, rewards[day])
			end
		end,
	})
	paint()
	ui.cta = claimBtn
	if nextIn then
		local t0, base = os.clock(), nextIn
		task.spawn(function()
			while foot.Parent do
				task.wait(1)
				nextIn = math.max(base - (os.clock() - t0), 0)
				if foot.Parent and claimed >= day then
					note.Text = `Next reward in {hms(nextIn :: number)}`
				end
			end
		end)
	end
	-- 4 columns (3 on narrow screens); the last day fills the rest of its row
	local function relayout()
		local w, h = grid.AbsoluteSize.X, grid.AbsoluteSize.Y
		if w <= 0 or h <= 0 then
			return
		end
		local cols = math.min(if w >= 520 then 4 else 3, n)
		local rows = math.ceil(n / cols)
		local gap = 10
		local cw = (w - gap * (cols - 1)) / cols
		local ch = math.min((h - gap * (rows - 1)) / rows, cw * 1.3)
		local y0 = math.max((h - (ch * rows + gap * (rows - 1))) / 2, 0)
		for i, card in cards do
			local r, c = (i - 1) // cols, (i - 1) % cols
			local span = if i == n then cols - c else 1
			card.Position = UDim2.fromOffset(math.floor(c * (cw + gap)), math.floor(y0 + r * (ch + gap)))
			card.Size = UDim2.fromOffset(math.floor(cw * span + gap * (span - 1)), math.floor(ch))
		end
	end
	onSize(ui, grid, relayout)
	handle.Widgets = { Window = win, Cards = cards, Claim = claimBtn }
end

-- Quests: rows with an icon, progress bar, reward and a Claim button.
SCREENS.quests = function(ui, stage, data, handle)
	local th = themeOf(ui)
	local cartoon = th.name == "cartoon-outline"
	local quests: { { [string]: any } } = data.quests or normalizeQuests({
		{ name = "Collect 50 coins", description = "Pick up coins anywhere in the world.", progress = 50, goal = 50, reward = 100, category = "Daily" },
		{ name = "Defeat 10 enemies", description = "Any enemy counts.", progress = 6, goal = 10, reward = 250, category = "Daily", icon = "sword" },
		{ name = "Open 3 chests", description = "Chests hide in every zone.", progress = 1, goal = 3, reward = 150, category = "Daily" },
		{ name = "Hatch 5 eggs", description = "Eggs from any zone count.", progress = 5, goal = 5, reward = 500, category = "Weekly", claimed = true },
		{ name = "Play for 60 minutes", progress = 35, goal = 60, reward = 400, category = "Weekly", icon = "clock" },
		{ name = "Win 3 rounds", description = "Finish first in a round.", progress = 0, goal = 3, reward = 750, category = "Weekly" },
	})
	local currency: string = data.currency or "coin"
	local tabs: { string }? = data.tabs or deriveTabs(quests :: any)
	local win = ui:Window(stage, { title = pick(data, "title", "Quests"), icon = "scroll", maxSize = Vector2.new(720, 600), onClose = closer(data, handle) })
	local body = win.Body
	local top = if tabs then MIN_TOUCH + 8 else 0
	local scroll: any = make("ScrollingFrame", {
		Name = "QuestList", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = th.accent,
		ElasticBehavior = Enum.ElasticBehavior.Never, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	}, body)
	pad(scroll, 2, 2, 6, 6)
	list(scroll, true, 8)
	local shown = if tabs then tabs[1] else "All"
	local buttons: { [string]: ButtonHandle } = {}
	local narrow = false
	local build: () -> ()
	local function claim(q: { [string]: any })
		if q.claimed or q.progress < q.goal then
			return
		end
		q.claimed = true
		if data.onClaim then
			data.onClaim(q)
		end
		build()
		burst(ui, scroll:FindFirstChild("Quest_" .. q.id))
	end
	build = function()
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		table.clear(buttons)
		local order = 0
		local rightW = if narrow then 96 else 128
		local wellW = if narrow then 44 else 56
		local midX = wellW + 22
		for _, q in quests do
			if squash(shown) == "all" or (q.category ~= nil and squash(q.category) == squash(shown)) then
				order += 1
				local done = q.progress >= q.goal
				local ready = done and not q.claimed
				local row: any = make("Frame", {
					Name = "Quest_" .. q.id, BackgroundColor3 = if cartoon then Color3.new(1, 1, 1) else th.field,
					BackgroundTransparency = if cartoon then 0.35 elseif th.name == "glass" then 0.72 else 0.45,
					BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 84), LayoutOrder = order,
				}, scroll)
				skin(ui, row, {
					radius = th.radius + 2, stroke = if ready then (if cartoon then th.success else th.accent) else th.slotStroke,
					strokeTh = if ready then 2 else 1, strokeTr = if ready then 0 else 0.5,
				})
				enlist(ui, row)
				local well: any = make("Frame", {
					Name = "IconWell", BackgroundColor3 = darken(th.field, 0.25), BackgroundTransparency = math.max(th.fieldTransparency - 0.1, 0),
					BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(wellW, wellW),
				}, row)
				corner(well, th.radius)
				local ic = ui:Icon(well, q.icon, { size = math.floor(wellW * 0.64) })
				ic.AnchorPoint = Vector2.new(0.5, 0.5)
				ic.Position = UDim2.fromScale(0.5, 0.5)
				local mid = make("Frame", { Name = "Text", BackgroundTransparency = 1, Position = UDim2.fromOffset(midX, 8), Size = UDim2.new(1, -(midX + rightW + 22), 1, -16) }, row)
				label(ui, mid, q.name, { Name = "QuestName", Size = UDim2.new(1, 0, 0, 22), FontFace = th.fontBold, TextSize = th.sizeBody, TextTruncate = Enum.TextTruncate.AtEnd })
				if q.description then
					label(ui, mid, q.description, {
						Name = "Desc", Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 18), FontFace = th.fontRegular,
						TextSize = th.sizeSmall, TextColor3 = th.textDim, TextTruncate = Enum.TextTruncate.AtEnd,
					})
				end
				local bar = ui:ProgressBar(mid, {
					value = q.progress / q.goal, color = if done then th.success else th.accent,
					text = `{commas(q.progress)} / {commas(q.goal)}`, height = 20, name = "Progress",
				})
				bar.Root.AnchorPoint = Vector2.new(0, 1)
				bar.Root.Position = UDim2.fromScale(0, 1)
				local right = make("Frame", { Name = "Right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(rightW, 70) }, row)
				if q.reward then
					local chip = make("Frame", { Name = "Reward", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }, right)
					local cl = list(chip, false, 4)
					cl.HorizontalAlignment = Enum.HorizontalAlignment.Center
					cl.VerticalAlignment = Enum.VerticalAlignment.Center
					ui:Icon(chip, currency, { size = 18 })
					label(ui, chip, "+" .. commas(q.reward), { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), FontFace = th.fontBold, TextSize = th.sizeBody - 1, LayoutOrder = 2 })
				end
				buttons[q.id] = ui:Button(right, {
					text = if q.claimed then "Claimed" elseif done then "Claim" else `{math.floor(q.progress / q.goal * 100)}%`,
					icon = if q.claimed then "check" else nil, variant = if ready then "success" else "secondary",
					disabled = not ready, anchor = Vector2.new(0, 1), position = UDim2.fromScale(0, 1),
					size = UDim2.new(1, 0, 0, MIN_TOUCH), name = "Claim", onClick = function() claim(q) end,
				})
				if ready and not ui.cta then
					ui.cta = buttons[q.id]
				end
			end
		end
	end
	local tabBar = if tabs then ui:TabBar(body, { tabs = tabs, onChange = function(_, name) shown = name; build() end }) else nil
	onSize(ui, scroll, function()
		local now = scroll.AbsoluteSize.X > 0 and scroll.AbsoluteSize.X < 440
		if now ~= narrow or #scroll:GetChildren() <= 2 then
			narrow = now
			build()
		end
	end)
	handle.Widgets = { Window = win, Tabs = tabBar, Buttons = buttons, Claim = claim }
end

-- Pause menu: a column of big buttons (two columns on short screens).
SCREENS.pause = function(ui, stage, data, handle)
	local names: { string } = pick(data, "buttons", { "Resume", "Settings", "Shop", "Help", "Leave" })
	local ICON_FOR: { [string]: string } = {
		resume = "play", play = "play", continue = "play", settings = "gear", options = "gear", shop = "cart", store = "cart",
		help = "question", leave = "exit", quit = "exit", exit = "exit", inventory = "backpack", home = "home", lobby = "home",
	}
	local function isLeave(key: string): boolean
		return key == "leave" or key == "quit" or key == "exit"
	end
	local function resume()
		handle.Close()
		if data.onResume then
			data.onResume()
		end
		if data.onClose then
			data.onClose()
		end
	end
	local win = ui:Window(stage, {
		title = pick(data, "title", "Paused"), icon = "pause", size = UDim2.new(0.86, 0, 0, 400),
		minSize = Vector2.new(260, 200), maxSize = Vector2.new(420, 600), onClose = resume,
	})
	local stack: any = make("Frame", { Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, win.Body)
	local grid: any = make("UIGridLayout", {
		CellPadding = UDim2.fromOffset(10, 10), CellSize = UDim2.new(1, 0, 0, 56), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
	}, stack)
	local widgets: { [string]: ButtonHandle } = {}
	for i, name in names do
		local key = squash(name)
		widgets[name] = ui:Button(stack, {
			text = name, icon = ICON_FOR[key] or resolveIcon(name) or guessIcon(name),
			variant = if i == 1 then "primary" elseif isLeave(key) then "danger" else "secondary",
			layoutOrder = i, name = "Button_" .. key,
			onClick = function()
				if data.onButton then
					data.onButton(name)
				end
				if key == "resume" or key == "play" or key == "continue" then
					resume()
				elseif isLeave(key) then
					ui:ConfirmDialog(stage, {
						title = "Leave the game?", message = "Are you sure you want to leave?", confirmText = "Leave",
						cancelText = "Stay", danger = true, icon = "exit", onConfirm = data.onLeave,
					})
				elseif (key == "settings" or key == "options") and data.onSettings then
					data.onSettings()
				elseif (key == "shop" or key == "store") and data.onShop then
					data.onShop()
				elseif key == "help" and data.onHelp then
					data.onHelp()
				end
			end,
		})
		enlist(ui, widgets[name].Root)
		if i == 1 then
			ui.cta = widgets[name]
		end
	end
	-- the window fits its buttons; short screens (landscape phones) get two columns
	local root: any = win.Root
	local limit: any = root:FindFirstChildOfClass("UISizeConstraint")
	local function fit()
		local ph = stage.AbsoluteSize.Y
		if ph <= 0 then
			return
		end
		local count = math.max(#names, 1)
		local short = ph < 460
		local cols = if short and count > 2 then 2 else 1
		local rows = math.ceil(count / cols)
		local chrome = if short then 70 else 82
		local want = math.min(chrome + 12 + rows * 56 + (rows - 1) * 10, math.floor(ph * 0.94))
		root.Size = UDim2.new(if cols == 2 then 0.9 else 0.86, 0, 0, want)
		if limit then
			limit.MaxSize = Vector2.new(if cols == 2 then 600 else 420, 600)
			limit.MinSize = Vector2.new(260, math.min(200, want))
		end
		local cellH = math.floor((want - chrome - 12 - (rows - 1) * 10) / rows)
		grid.CellSize = UDim2.new(1 / cols, if cols == 2 then -5 else 0, 0, math.clamp(cellH, MIN_TOUCH, 56))
	end
	onSize(ui, stage, fit)
	handle.Widgets = { Window = win, Buttons = widgets }
end

----------------------------------------------------------------------
-- mount, demo, fit
----------------------------------------------------------------------

export type MountOptions = {
	theme: (string | Theme)?, -- default "flat-modern"
	screen: string?, -- shop | inventory | settings | hud | confirm | rewards | quests | pause (default "inventory")
	data: Data?,
	backdrop: boolean?, -- paint a theme background behind the screen (default false)
	dim: boolean?, -- darken the game behind a menu (default true, PlayerGui only)
	blur: boolean?, -- blur the 3D view behind a menu (default true, PlayerGui only)
	animate: boolean?, -- open/close pop, cards popping in, claim burst, main-button pulse (default true; off with reduced motion)
	displayOrder: number?,
	name: string?,
}

local MOUNT_KEYS: { [string]: string } = {
	theme = "theme", style = "theme", skin = "theme", screen = "screen", template = "screen", page = "screen",
	data = "data", content = "data", props = "data", backdrop = "backdrop", background = "backdrop",
	dim = "dim", blur = "blur", animate = "animate", animation = "animate", displayorder = "displayOrder", name = "name",
}

function Kit.mount(parent: Instance, opts: MountOptions?): Handle
	if typeof(parent) ~= "Instance" then
		error(`UIForgerKit.mount: the first argument must be a PlayerGui or a GuiObject, got {typeof(parent)}`, 2)
	end
	local o: { [string]: any } = {}
	local extra: { [string]: any } = {}
	for k, v in (opts or {}) :: any do
		local canon = MOUNT_KEYS[squash(tostring(k))]
		if canon then
			o[canon] = v
		else
			extra[tostring(k)] = v
		end
	end
	local screen = resolveName("screen", o.screen or "inventory", SCREEN_ALIASES, Kit.screens)
	local build = SCREENS[screen]
	if not build then
		error(`UIForgerKit: unknown screen "{screen}". Use one of: {table.concat(Kit.screens, ", ")}`, 2)
	end
	-- data keys written straight into the options still count as data
	local rawData: any = o.data
	if next(extra) then
		rawData = if typeof(rawData) == "table" then table.clone(rawData) else {}
		for k, v in extra do
			if rawData[k] == nil then
				rawData[k] = v
			end
		end
	end
	local data = normalizeData(screen, rawData)
	local ui = Kit.new(o.theme or "flat-modern")
	local reduced = false
	pcall(function()
		reduced = GuiService.ReducedMotionEnabled
	end)
	local motion = o.animate ~= false and not reduced
	ui.motion = motion
	ui.stagger = if motion then {} else nil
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
	-- Menus over the game get a dimmed backdrop and a blurred 3D view
	-- (PlayerGui only; dim = false or blur = false turn them off).
	local modal = screen ~= "hud" and not parent:IsA("GuiObject") and not o.backdrop
	local scrim: any = nil
	local blur: any = nil
	if modal and o.dim ~= false and screen ~= "confirm" then
		local th = ui.theme
		scrim = make("ScreenGui", {
			Name = gui.Name .. "_Dim", ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None,
			DisplayOrder = (o.displayOrder or 10) - 1,
		}, nil)
		make("Frame", {
			Name = "Dim", BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if th.name == "glass" then darken(th.backdrop, 0.6) else darken(th.backdropEnd, 0.88),
			BackgroundTransparency = if th.name == "glass" then 0.35 else 0.45,
		}, scrim)
		scrim.Parent = parent
	end
	local camera = workspace.CurrentCamera
	if modal and o.blur ~= false and camera then
		blur = make("BlurEffect", { Name = "UIForgerBlur", Size = 12 }, camera)
	end
	local pop: UIScale? = nil
	local closing = false
	local handle: Handle
	handle = {
		Gui = gui, Stage = stage, UI = ui, Screen = screen, Theme = ui.theme, Widgets = {},
		Destroy = function()
			ui:Destroy()
			if gui.Parent then gui:Destroy() end
			if scrim then scrim:Destroy() end
			if blur then blur:Destroy() end
		end,
		Close = function()
			if closing then
				return
			end
			closing = true
			local p = pop
			if p and p.Parent then
				tween(p, { Scale = 0.9 }, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
				task.delay(0.12, handle.Destroy)
			else
				handle.Destroy()
			end
		end,
	}
	build(ui, stage, data, handle)
	-- open with a short pop of the window (not for the HUD), then the cards and
	-- rows one after another; the screen's main button breathes until it is used
	local w: any = handle.Widgets.Window or (handle.Widgets.Dialog and handle.Widgets.Dialog.Window)
	if motion and w and w.Root then
		local p = make("UIScale", { Scale = 0.9 }, w.Root)
		pop = p
		ui.pop = p
		tween(p, { Scale = 1 }, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
	end
	for i, it in ui.stagger or {} do
		if it.Parent then
			local sc = it:FindFirstChildOfClass("UIScale") or make("UIScale", nil, it)
			tween(sc, { Scale = 0.6 }, TweenInfo.new(0)) -- also stops a state tween on the same scale
			task.delay(0.05 + math.min(i - 1, 12) * 0.035, function()
				if sc.Parent then
					tween(sc, { Scale = 1 }, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
				end
			end)
		end
	end
	ui.stagger = nil
	local cta: any = ui.cta
	local face: any = if motion and cta and cta.GetState() ~= "disabled" then cta.Face else nil
	local sc: any = face and face:FindFirstChildOfClass("UIScale")
	if sc then
		-- any state change (hover, press, disable) tweens this scale too, which ends the pulse
		local pulse = TweenService:Create(sc, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.045 })
		pulse:Play()
		ui.maid:give(function()
			pulse:Cancel()
		end)
	end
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

local EXAMPLES: { [string]: string } = {
	shop = 'coins = 2500, items = { { name = "Speed Boots", price = 400, rarity = "rare", category = "Gear" } }, progress = { label = "Tier", value = 2, max = 5 }, onBuy = function(item) return true end',
	inventory = 'items = { { name = "Fire Sword", rarity = "epic", category = "Weapons", equipped = true }, { name = "Health Potion", count = 5 } }, onEquip = function(item, on) end',
	settings = 'toggles = { { id = "music", label = "Music", value = true } }, sliders = { { id = "volume", label = "Volume", min = 0, max = 100, value = 70 } }, onChange = function(id, value) end',
	hud = 'health = 80, maxHealth = 100, energy = 40, maxEnergy = 100, level = 7, coins = 1250, hotbar = { "Sword", "Bow", "Health Potion" }',
	confirm = 'title = "Sell item?", message = "Sell the Fire Sword for 300 coins?", confirmText = "Sell", onConfirm = function() end',
	rewards = 'day = 3, rewards = { { name = "100 Coins", icon = "coin", count = 100 }, "Lucky Potion", { name = "Mega Chest", rarity = "legendary" } }, onClaim = function(day, reward) end',
	quests = 'quests = { { name = "Collect 50 coins", progress = 20, goal = 50, reward = 100, category = "Daily" } }, onClaim = function(quest) end',
	pause = 'buttons = { "Resume", "Settings", "Shop", "Leave" }, onResume = function() end, onLeave = function() end',
}

-- Prints what the kit understands: themes, screens with their data keys,
-- item fields, icon names. Topic: "themes", "screens", "items", "icons" or a screen.
function Kit.describe(topic: string?): string
	local lines: { string } = {}
	local function add(s: string)
		table.insert(lines, s)
	end
	local t = if typeof(topic) == "string" then squash(topic) else ""
	local one = if t ~= "" then SCREEN_ALIASES[t] else nil
	if t == "" then
		add("UIForgerKit " .. Kit.Version .. ': Kit.mount(playerGui, { theme = "...", screen = "...", data = { ... } })')
	end
	if t == "" or t == "themes" then
		add("Themes: " .. table.concat(Kit.themeNames, ", ") .. ' (also "cartoon", "flat", "sci-fi", "modern", "glassy" and more)')
	end
	if t == "" or t == "screens" or one then
		add("Screens and their data keys (all optional, defaults included):")
		for _, s in Kit.screens do
			if not one or one == s then
				add(`  {s}: {table.concat(SCREEN_KEYS[s] or {}, ", ")}`)
				if one then
					add(`  example data: {EXAMPLES[s] or ""}`)
				end
			end
		end
	end
	if t == "" or t == "items" or one == "shop" or one == "inventory" or one == "hud" then
		add("Item fields: " .. Kit.itemFields .. ". Rarity: " .. table.concat(RARITY_ORDER, ", ") .. ". An item can also be a plain name.")
	end
	if t == "" or t == "icons" then
		add(`Icons ({#Kit.iconNames}): {table.concat(Kit.iconNames, " ")}`)
		if t == "icons" then
			local words: { string } = {}
			for k, v in ICON_ALIASES do
				if ICONS[v] then
					table.insert(words, k .. ">" .. v)
				end
			end
			table.sort(words)
			add("Also understood: " .. table.concat(words, " "))
			add("A missing icon is guessed from the item name; if nothing fits it shows a gift box and warns once.")
		else
			add('Kit.describe("icons") also lists the words that map to icons.')
		end
	end
	if #lines == 0 then
		add(`Nothing named "{tostring(topic)}". Topics: themes, screens, items, icons, or a screen name.`)
	end
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

function UI.describe(_self: UI, topic: string?): string
	return Kit.describe(topic)
end

-- Builds every screen in every theme and every icon into a detached frame,
-- then destroys it all. Returns ok and a short report. Safe in Edit mode.
function Kit.selfTest(): (boolean, string)
	local failures: { string } = {}
	local count = 0
	local host: any = make("Frame", { Name = "UIForgerSelfTest", Size = UDim2.fromOffset(820, 560) })
	local function try(name: string, fn: () -> ())
		count += 1
		local ok, err = pcall(fn)
		if not ok then
			table.insert(failures, `{name}: {tostring(err)}`)
		end
	end
	quiet = true
	for _, t in Kit.themeNames do
		for _, s in Kit.screens do
			try(`{t}/{s}`, function()
				Kit.mount(host, { theme = t, screen = s, animate = false }).Destroy()
			end)
		end
	end
	local ui = Kit.new("neon")
	for _, n in Kit.iconNames do
		try("icon " .. n, function()
			ui:Icon(host, n, { size = 32 })
		end)
	end
	ui:Destroy()
	for k, v in ICON_ALIASES do
		count += 1
		if not ICONS[v] then
			table.insert(failures, `icon word {k} points to a missing icon {v}`)
		end
	end
	try("forgiving data", function()
		Kit.mount(host, { Theme = "Cartoon", Screen = "Store", animate = false, data = {
			Coins = "1,200", items = { "Laser Gun", { Name = "Mana Potion", Price = "1.5k", Rarity = "EPIC" }, { name = "Mystery", icon = "nope" } },
		} }).Destroy()
	end)
	try("motion", function()
		for _, s in { "rewards", "quests", "pause", "inventory", "shop", "settings" } do
			local h = Kit.mount(host, { theme = "cartoon-outline", screen = s })
			if s == "rewards" then
				h.Widgets.Claim.Click()
			end
			h.Destroy()
		end
	end)
	quiet = false
	host:Destroy()
	local ok = #failures == 0
	local report = `UIForgerKit {Kit.Version} self-test: {count - #failures} of {count} checks passed`
	if not ok then
		report ..= "\n" .. table.concat(failures, "\n")
	end
	return ok, report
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
