-- UIForgerKit 0.5.0 install, part 3 of 7. Send this whole file, unchanged, as the
-- code of ONE execute_luau call (datamodel_type "Edit"). Then send part 4.
local PART, PARTS = 3, 7
local CODE = [====[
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
assert(sig(CODE) == "20783:572893270", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")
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
