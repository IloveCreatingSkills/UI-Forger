-- UIForgerKit 0.5.0 install, part 7 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). This is the last part.
local PART, PARTS = 7, 7
local CODE = [====[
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
assert(sig(CODE) == "17251:1708545517", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
local m: any = RS:FindFirstChild("UIForgerKit")
assert(m and m:IsA("ModuleScript"), "UIForgerKit: send install part 1 first")
local done = m:GetAttribute("UIForgerInstall")
if done ~= nil then
	assert(done == PART - 1, "UIForgerKit: send install part " .. (done + 1) .. " first")
	m.Source ..= CODE
end
assert(sig(m.Source) == "140290:324216604", "UIForgerKit: the module does not match. Send part 1 again, then every part in order.")
m:SetAttribute("UIForgerInstall", nil)
local loaded, Kit = pcall(require, m)
assert(loaded, "UIForgerKit did not load: " .. tostring(Kit))
local passed, report = Kit.selfTest()
print(report)
assert(passed, "UIForgerKit self-test failed, see the lines above")
local msg = "UIForgerKit " .. Kit.Version .. " OK: ReplicatedStorage.UIForgerKit is installed."
print(msg)
return report .. "\n" .. msg
