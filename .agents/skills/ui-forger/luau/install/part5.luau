-- UIForgerKit 0.5.0 install, part 5 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 6.
local PART, PARTS = 5, 7
local CODE = [====[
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
assert(sig(CODE) == "20140:1617580303", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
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
