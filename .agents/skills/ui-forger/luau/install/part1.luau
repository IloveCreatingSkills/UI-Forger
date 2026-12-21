-- UIForgerKit 0.5.0 install, part 1 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 2.
local PART, PARTS = 1, 7
local CODE = [====[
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
assert(sig(CODE) == "20810:1082550859", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
local old = RS:FindFirstChild("UIForgerKit")
if old then
	old:Destroy()
end
local m = Instance.new("ModuleScript")
m.Name = "UIForgerKit"
m.Source = CODE
m:SetAttribute("UIForgerInstall", 1)
m.Parent = RS
local msg = "UIForgerKit install part " .. PART .. " of " .. PARTS .. " OK. Now send part " .. (PART + 1) .. "."
print(msg)
return msg
