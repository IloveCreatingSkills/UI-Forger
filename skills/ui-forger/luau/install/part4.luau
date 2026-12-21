-- UIForgerKit 0.5.0 install, part 4 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 5.
local PART, PARTS = 4, 7
local CODE = [====[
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
assert(sig(CODE) == "20701:80733284", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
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
