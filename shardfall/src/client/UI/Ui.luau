--!nonstrict
--[[ Кирпичики интерфейса. Короткие имена свойств (o — таблица настроек, всё необязательно):
  s размер UDim2 · p положение UDim2 · a привязка: Vector2 или буквы "c t b l r tl tr bl br" (без p ставит туда же)
  bg цвет фона (нет — прозрачный) · tr прозрачность фона · z ZIndex · o порядок в списке · name · vis · clip · rot
  auto "x"|"y"|"xy" размер по содержимому · min/max Vector2 · ratio соотношение сторон · grow доля свободного места в списке
  corner радиус · stroke цвет | {цвет, толщина, прозрачность} · pad число | {лево, верх, право, низ}
  grad {цвет1, цвет2, угол?} · fade {прозрачность1, прозрачность2, угол?} · shadow true
  list "y"|"x" + gap, ax "l|c|r", ay "t|c|b", wrap, flexX/flexY "fill|between|around|evenly" · grid {ширина, высота, зазор}
Цвета — Color3, имя из Theme или hex. ]]
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Theme = require(script.Parent.Theme)
local Signal = require(Ctl.Shared.Core.Signal)

local Ui = {
	scale = 1, -- множитель всего интерфейса
	compact = false, -- телефон или маленькое окно: место на экране не меньше 880×480 единиц
	size = Vector2.new(1600, 900), -- экран в единицах интерфейса
	changed = Signal.new(), -- размер экрана изменился
	touch = false, -- управление пальцами
	U = UDim2.new, V2 = Vector2.new,
}
local U, V2 = UDim2.new, Vector2.new
local ANCHOR = { c = V2(0.5, 0.5), t = V2(0.5, 0), b = V2(0.5, 1), l = V2(0, 0.5), r = V2(1, 0.5), tl = V2(0, 0), tr = V2(1, 0), bl = V2(0, 1), br = V2(1, 1) }
local AX = { l = Enum.HorizontalAlignment.Left, c = Enum.HorizontalAlignment.Center, r = Enum.HorizontalAlignment.Right }
local AY = { t = Enum.VerticalAlignment.Top, c = Enum.VerticalAlignment.Center, b = Enum.VerticalAlignment.Bottom }
local FLEX = { fill = Enum.UIFlexAlignment.Fill, between = Enum.UIFlexAlignment.SpaceBetween, around = Enum.UIFlexAlignment.SpaceAround, evenly = Enum.UIFlexAlignment.SpaceEvenly }
local AUTO = { x = Enum.AutomaticSize.X, y = Enum.AutomaticSize.Y, xy = Enum.AutomaticSize.XY }
local color = Theme.color

---------------------------------------------------------------- украшения
local function sub(parent, class: string, props)
	local ok, i = pcall(Instance.new, class)
	if not ok then return nil end
	for k, v in props do pcall(function() i[k] = v end) end
	i.Parent = parent
	return i
end
--- Добавить вспомогательный объект (UISizeConstraint, UIFlexItem …): Ui.add(parent, "UIFlexItem", {FlexMode = …})
Ui.add = sub
function Ui.corner(inst, r: number?) return sub(inst, "UICorner", { CornerRadius = UDim.new(0, r or Theme.corner) }) end
function Ui.stroke(inst, c, t: number?, tr: number?)
	return sub(inst, "UIStroke", { Color = color(c or "line"), Thickness = t or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round })
end
function Ui.pad(inst, p)
	local l, t, r, b
	if type(p) == "table" then l, t, r, b = p[1], p[2], p[3] or p[1], p[4] or p[2] else l, t, r, b = p, p, p, p end
	return sub(inst, "UIPadding", { PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b) })
end
--- Градиент: цвета списком {c1, c2, …}; rot по умолчанию 90 (сверху вниз).
function Ui.grad(inst, list, rot: number?, fade)
	local props: any = { Rotation = rot or 90 }
	if list then
		local n = #list
		local keys = {}
		for i, c in list do table.insert(keys, ColorSequenceKeypoint.new(if n == 1 then 0 else (i - 1) / (n - 1), color(c))) end
		if n == 1 then table.insert(keys, ColorSequenceKeypoint.new(1, color(list[1]))) end
		props.Color = ColorSequence.new(keys)
	end
	if fade then
		local n = #fade
		local keys = {}
		for i, v in fade do table.insert(keys, NumberSequenceKeypoint.new((i - 1) / (n - 1), v)) end
		props.Transparency = NumberSequence.new(keys)
	end
	return sub(inst, "UIGradient", props)
end
--- Мягкая тень вокруг (если движок её поддерживает).
function Ui.shadow(inst, blur: number?, tr: number?, c)
	return sub(inst, "UIShadow", { BlurRadius = UDim.new(0, blur or 24), Transparency = tr or 0.45, Color = color(c or "000000"), Offset = U(0, 0, 0, 6) })
end
function Ui.list(inst, dir: string?, gap: number?, ax: string?, ay: string?, o)
	o = o or {}
	local props: any = {
		FillDirection = if dir == "x" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical, Padding = UDim.new(0, gap or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = AX[ax or "l"], VerticalAlignment = AY[ay or (if dir == "x" then "c" else "t")], Wraps = o.wrap or false,
	}
	if o.flexX then props.HorizontalFlex = FLEX[o.flexX] end
	if o.flexY then props.VerticalFlex = FLEX[o.flexY] end
	return sub(inst, "UIListLayout", props)
end
function Ui.grid(inst, w: number, h: number, gap: number?, ax: string?, cols: number?)
	return sub(inst, "UIGridLayout", { CellSize = U(0, w, 0, h), CellPadding = U(0, gap or 6, 0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = AX[ax or "l"], FillDirectionMaxCells = cols or 0 })
end

---------------------------------------------------------------- создание
local function style(i, o)
	if o.name then i.Name = o.name end
	if o.a then
		local an = if type(o.a) == "string" then ANCHOR[o.a] else o.a
		i.AnchorPoint = an
		if not o.p then i.Position = U(an.X, 0, an.Y, 0) end
	end
	if o.p then i.Position = o.p end
	if o.s then i.Size = o.s end
	if o.auto then i.AutomaticSize = AUTO[o.auto] end
	if o.bg then
		i.BackgroundColor3 = color(o.bg)
		i.BackgroundTransparency = o.tr or 0
	else i.BackgroundTransparency = 1 end
	i.BorderSizePixel = 0
	if o.z then i.ZIndex = o.z end
	if o.o then i.LayoutOrder = o.o end
	if o.vis ~= nil then i.Visible = o.vis end
	if o.clip then i.ClipsDescendants = true end
	if o.rot then i.Rotation = o.rot end
	if o.active then i.Active = true end
	if o.corner then Ui.corner(i, o.corner) end
	if o.stroke then
		if type(o.stroke) == "table" then Ui.stroke(i, o.stroke[1], o.stroke[2], o.stroke[3]) else Ui.stroke(i, o.stroke) end
	end
	if o.pad then Ui.pad(i, o.pad) end
	if o.grad then Ui.grad(i, { o.grad[1], o.grad[2] }, o.grad[3], o.fade) elseif o.fade then Ui.grad(i, nil, o.fade[3], { o.fade[1], o.fade[2] }) end
	if o.shadow then Ui.shadow(i) end
	if o.list then Ui.list(i, o.list, o.gap, o.ax, o.ay, o) end
	if o.grid then Ui.grid(i, o.grid[1], o.grid[2], o.grid[3], o.ax, o.grid[4]) end
	if o.min or o.max then sub(i, "UISizeConstraint", { MinSize = o.min or V2(0, 0), MaxSize = o.max or V2(math.huge, math.huge) }) end
	if o.ratio then sub(i, "UIAspectRatioConstraint", { AspectRatio = o.ratio }) end
	if o.grow then sub(i, "UIFlexItem", { FlexMode = Enum.UIFlexMode.Custom, GrowRatio = o.grow, ShrinkRatio = o.shrink or 1 }) end
	if o.attr then for k, v in o.attr do i:SetAttribute(k, v) end end
end
Ui.style = style

--- Любой класс Roblox с короткими свойствами; полные имена свойств — в таблице raw.
function Ui.new(class: string, parent, o, raw)
	local i = Instance.new(class)
	style(i, o or {})
	if raw then for k, v in raw do i[k] = v end end
	i.Parent = parent
	return i
end
function Ui.frame(parent, o) return Ui.new("Frame", parent, o) end

local XA = { l = Enum.TextXAlignment.Left, c = Enum.TextXAlignment.Center, r = Enum.TextXAlignment.Right }
local YA = { t = Enum.TextYAlignment.Top, c = Enum.TextYAlignment.Center, b = Enum.TextYAlignment.Bottom }
--[[ Надпись. Кроме общих: size (число или имя из Theme.size) · color · font (имя из Theme.font) · x "l|c|r" · y "t|c|b"
wrap перенос (высота растёт сама, если размер не задан) · rich · trunc · line межстрочный · edge обводка (цвет) · scaled {мин, макс} ]]
function Ui.text(parent, t: string?, o)
	o = o or {}
	local i = Instance.new(if o.button then "TextButton" else "TextLabel")
	if not o.s and not o.auto then
		if o.wrap then
			o.s, o.auto = U(1, 0, 0, 0), "y"
		else o.auto = "xy" end
	end
	i.Text = t or ""
	i.FontFace = Theme.font[o.font or "body"]
	local n = Theme.size[o.size or "body"] or o.size
	-- на телефоне мелкие подписи крупнее: масштаб экрана и так уменьшает их в полтора раза
	i.TextSize = if Ui.compact and n < 14 and not o.exact then n + (14 - n) * 0.5 else n
	i.TextColor3 = color(o.color or "text")
	i.TextXAlignment = XA[o.x or "l"]
	i.TextYAlignment = YA[o.y or (if o.wrap then "t" else "c")]
	i.TextWrapped = o.wrap or false
	i.RichText = o.rich or false
	if o.trunc then i.TextTruncate = Enum.TextTruncate.AtEnd end
	if o.line then i.LineHeight = o.line end
	if o.alpha then i.TextTransparency = o.alpha end
	if o.edge then sub(i, "UIStroke", { Color = color(o.edge), Thickness = o.edgeW or 1.5, Transparency = o.edgeTr or 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }) end
	if o.scaled then
		i.TextScaled = true
		sub(i, "UITextSizeConstraint", { MinTextSize = o.scaled[1], MaxTextSize = o.scaled[2] })
	end
	style(i, o)
	i.Parent = parent
	return i
end
function Ui.image(parent, id: string, o, raw)
	local i = Ui.new("ImageLabel", parent, o, raw)
	i.Image = id
	if o and o.color then i.ImageColor3 = color(o.color) end
	if o and o.alpha then i.ImageTransparency = o.alpha end
	return i
end
--- Невидимая поверхность для нажатий с общими звуками; содержимое кладётся внутрь. fn(input?)
function Ui.press(parent, o, fn)
	o = o or {}
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = false
	style(b, o)
	if fn then
		b.Activated:Connect(function(input)
			if b:GetAttribute("Off") then return end
			if o.sound ~= false and Ctl.Audio then Ctl.Audio.ui(o.sound or "click") end
			fn(input)
		end)
	end
	b.Parent = parent
	return b
end

---------------------------------------------------------------- движение
local infos = {}
function Ui.tween(inst, t: number, props, es: string?, ed: string?)
	local key = `{t}{es}{ed}`
	local info = infos[key]
	if not info then
		info = TweenInfo.new(t, (Enum.EasingStyle :: any)[es or "Quad"], (Enum.EasingDirection :: any)[ed or "Out"])
		infos[key] = info
	end
	local tw = TweenService:Create(inst, info, props)
	tw:Play()
	return tw
end
--- Появление с лёгким увеличением.
function Ui.pop(inst, from: number?, t: number?)
	local sc = inst:FindFirstChild("Pop")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Name = "Pop"
		sc.Parent = inst
	end
	sc.Scale = from or 0.94
	Ui.tween(sc, t or 0.18, { Scale = 1 }, "Back")
	return sc
end
--- Числа, которые «докручиваются»: Ui.count(label, 0, 1250, 0.6, format)
function Ui.count(label, from: number, to: number, t: number, fmt)
	local t0 = os.clock()
	local id = (label:GetAttribute("Cnt") or 0) + 1
	label:SetAttribute("Cnt", id)
	task.spawn(function()
		while label.Parent and label:GetAttribute("Cnt") == id do
			local k = math.min(1, (os.clock() - t0) / t)
			label.Text = fmt(from + (to - from) * (1 - (1 - k) ^ 3))
			if k >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end)
end
function Ui.clear(inst)
	for _, c in inst:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
end

---------------------------------------------------------------- экраны
local screens = {}
-- слои: 0 подсказки мира, 5 HUD, 20 окна, 40 уведомления, 60 подсказки, 80 перенос, 100 затемнение
--- Слой интерфейса с общим масштабом. o.full — рисовать и под верхней панелью Roblox.
function Ui.screen(name: string, order: number, o)
	o = o or {}
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.DisplayOrder = order
	g.ResetOnSpawn = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ScreenInsets = if o.full then Enum.ScreenInsets.None else Enum.ScreenInsets.CoreUISafeInsets
	if o.off then g.Enabled = false end
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = U(1, 0, 1, 0)
	local sc = Instance.new("UIScale")
	sc.Scale = Ui.scale
	sc.Parent = root
	root.Parent = g
	g.Parent = Ctl.player:WaitForChild("PlayerGui")
	table.insert(screens, { g = g, root = root, sc = sc })
	-- UIScale растягивает и саму рамку: возвращаем ей размер экрана
	root.Size = U(1 / Ui.scale, 0, 1 / Ui.scale, 0)
	return root, g
end
local function fit()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local v = cam.ViewportSize
	if v.X < 2 then return end
	local inset = GuiService:GetGuiInset()
	local w, h = v.X, v.Y - inset.Y
	Ui.touch = UserInput.TouchEnabled and not UserInput.MouseEnabled
	Ui.compact = v.Y < 620 or v.X < 1000
	local k = math.clamp(Ctl.State and Ctl.State.setting and Ctl.State.setting("scale", 1) or 1, 0.75, 1.3)
	local s = if Ui.compact then math.clamp(math.min(w / 880, h / 480), 0.55, 1) else math.clamp(math.min(w / 1600, (h + inset.Y) / 900), 0.7, 2.4) * k
	-- выбранный игроком масштаб не должен оставлять окнам меньше 1080×600
	if not Ui.compact then s = math.min(s, w / 1080, h / 600) end
	Ui.scale = s
	Ui.size = V2(w / s, h / s)
	for i = #screens, 1, -1 do
		local q = screens[i]
		if q.g.Parent then
			q.sc.Scale = s
			q.root.Size = U(1 / s, 0, 1 / s, 0)
		else table.remove(screens, i) end
	end
	Ui.changed:Fire()
end
Ui.fit = fit
--- Толщина тонкой линии: не меньше пикселя экрана. Roblox округляет края рамок, и линия в 0,66 пикселя местами пропадает (Offset — целое число).
function Ui.hair(): number return math.ceil(1 / math.min(1, Ui.scale) - 0.01) end
function Ui.typing(): boolean return UserInput:GetFocusedTextBox() ~= nil end

--- Положение мыши или пальца в единицах слоя root.
function Ui.point(root, pos: Vector3?): Vector2
	local m = if pos then V2(pos.X, pos.Y) else UserInput:GetMouseLocation() - GuiService:GetGuiInset()
	return (m - root.AbsolutePosition) / Ui.scale
end
function Ui.over(inst, m: Vector2): boolean
	local p, s = inst.AbsolutePosition, inst.AbsoluteSize
	return m.X >= p.X and m.Y >= p.Y and m.X < p.X + s.X and m.Y < p.Y + s.Y
end

fit()
do
	local conn
	local function watch()
		if conn then conn:Disconnect() end
		local cam = Workspace.CurrentCamera
		if cam then conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
	end
	watch()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watch()
		fit()
	end)
end
function Ui.start()
	Ctl.State.on("acc/settings/scale", fit)
	Ctl.State.on("acc", fit)
end
return Ui
