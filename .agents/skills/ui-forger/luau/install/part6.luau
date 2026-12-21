-- UIForgerKit 0.5.0 install, part 6 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 7.
local PART, PARTS = 6, 7
local CODE = [====[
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
assert(sig(CODE) == "20291:134047653", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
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
