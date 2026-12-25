--!nonstrict
--[[ Готовые элементы в стиле игры: панели, кнопки, вкладки, списки, полосы, поля ввода, цены, диалоги.
Первый параметр — куда положить, второй/третий — настройки из Ui (s, p, a, o, z …) плюс свои. Все функции возвращают созданное. ]]
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Theme = require(script.Parent.Theme)
local S = Ctl.Shared
local Format = require(S.Core.Format)
local Icon3d = require(S.Models.Icon3d)
local Text = require(S.Game.Text)
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Ctl.Loc.lang == "ru" then ru else en end
local function sound(n) if Ctl.Audio then Ctl.Audio.ui(n) end end

local Comp = {}
local function merge(o, d)
	o = if o then table.clone(o) else {}
	for k, v in d do if o[k] == nil then o[k] = v end end
	return o
end
function Comp.icon(parent, name: string, o)
	if Ctl.Icons then return Ctl.Icons.new(parent, name, o) end
	return Ui.frame(parent, { s = if type(o.size) == "number" then U(0, o.size, 0, o.size) else o.size, p = o.p, a = o.a, z = o.z, o = o.o })
end

---------------------------------------------------------------- поверхности
--- Главная поверхность окон и подсказок: тёмный фон, золотая рамка, тонкая внутренняя линия и ромбы по углам.
function Comp.panel(parent, o)
	o = merge(o, { bg = "ffffff", corner = 8 })
	local f = Ui.frame(parent, o)
	Ui.grad(f, { o.top or "1b2030", "12151f", "0d1018" }, 90)
	local st = Ui.stroke(f, "ffffff", o.edge or 1.5)
	Ui.grad(st, { "f0cf8e", "8a6434", "5c4527", "a98246" }, 65)
	if o.shadow ~= false then Ui.shadow(f, 30, 0.35) end
	local inner = Ui.frame(f, { name = "Line", s = U(1, -8, 1, -8), a = "c", corner = 5, z = 0 })
	Ui.stroke(inner, "gold", 1, 0.84)
	if o.gems ~= false then
		for i = 0, 3 do
			local x, y = i % 2, i // 2
			local g = Ui.frame(f, { name = "Gem", s = U(0, 9, 0, 9), a = V2(0.5, 0.5), p = U(x, if x == 0 then 5 else -5, y, if y == 0 then 5 else -5), bg = "gold", rot = 45, z = 3 })
			Ui.stroke(g, "0d1018", 1.5)
			Ui.frame(g, { s = U(0, 3, 0, 3), a = "c", bg = "fff0c8" })
		end
	end
	return f
end
--- Приподнятая карточка. o.on — выделена золотом.
function Comp.card(parent, o)
	o = merge(o, { bg = "ffffff", corner = 6, stroke = { if o and o.on then "gold" else "line", 1 } })
	local f = Ui.frame(parent, o)
	Ui.grad(f, if o.colors then o.colors else { "212737", "181c28" }, 90)
	return f
end
--- Углубление: списки, поля, полки.
function Comp.well(parent, o)
	return Ui.frame(parent, merge(o, { bg = "0b0d14", tr = 0.25, corner = 6, stroke = { "lineSoft", 1 } }))
end
--- Подзаголовок раздела с линиями по бокам: ——— ◆ Текст ◆ ———. o.x = "l" — слева с одной линией.
function Comp.head(parent, t: string, o)
	o = o or {}
	local f = Ui.frame(parent, merge(o, { s = U(1, 0, 0, 24), list = "x", gap = 8, ax = "c" }))
	local function line(order: number, rot: number)
		local l = Ui.frame(f, { s = U(0, 10, 0, Ui.hair()), bg = "gold", o = order, grow = 1 })
		Ui.grad(l, nil, rot, { 1, 0.25 })
	end
	local function gem(order: number) Ui.frame(f, { s = U(0, 5, 0, 5), bg = "gold", rot = 45, o = order }) end
	if o.x ~= "l" then
		line(1, 0)
		gem(2)
	end
	local tx = Ui.text(f, t, { size = o.size or 15, font = "head", color = o.color or "goldHi", o = 3 })
	gem(4)
	line(5, 180)
	return f, tx
end
function Comp.divider(parent, o)
	local f = Ui.frame(parent, merge(o, { s = U(1, 0, 0, Ui.hair()), bg = "gold" }))
	Ui.grad(f, nil, 0, { 1, 0.35, 1 })
	return f
end

---------------------------------------------------------------- кнопки
local KIND = {
	gold = { bg = { "e8bf78", "9c6f38" }, stroke = "f8e0aa", text = "1a130a", font = "bold" },
	slate = { bg = { "30384d", "1d2231" }, stroke = "46506a", text = "ece6d8", font = "body" },
	red = { bg = { "c04a44", "6c2124" }, stroke = "ea8074", text = "fff0ea", font = "bold" },
	green = { bg = { "5fae62", "2c5f38" }, stroke = "a4e2a0", text = "f2fff0", font = "bold" },
	blue = { bg = { "4a86cc", "254a80" }, stroke = "9cc8f8", text = "f0f8ff", font = "bold" },
	ghost = { bg = nil, stroke = nil, text = "a3a3b2", font = "body" },
}
--- Реакция на наведение и нажатие: осветляет слой Bg, чуть сжимает при нажатии.
function Comp.lively(b, bg)
	local glow = Ui.frame(bg or b, { name = "Glow", s = U(1, 0, 1, 0), bg = "ffffff", tr = 1, corner = Theme.corner, z = 9 })
	local sc = Instance.new("UIScale")
	sc.Name = "Press"
	sc.Parent = b
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Off") or Ui.touch then return end
		Ui.tween(glow, 0.1, { BackgroundTransparency = 0.88 })
		sound("hover")
	end)
	b.MouseLeave:Connect(function()
		Ui.tween(glow, 0.15, { BackgroundTransparency = 1 })
		Ui.tween(sc, 0.1, { Scale = 1 })
	end)
	b.InputBegan:Connect(function(i)
		if b:GetAttribute("Off") then return end
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then Ui.tween(sc, 0.06, { Scale = 0.96 }) end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then Ui.tween(sc, 0.12, { Scale = 1 }, "Back") end
	end)
	return glow
end
--[[ Кнопка. o.kind gold|slate|red|green|blue|ghost · o.icon · o.size размер текста · o.key подпись клавиши · o.off выключена.
Без o.s ширина по тексту, высота 34 (o.h). o.x = "l" — содержимое слева. Текст меняется через Comp.label(кнопка, "…"). ]]
function Comp.button(parent, t: string?, o, fn)
	o = o or {}
	local k = KIND[o.kind or "slate"]
	local side = if not o.s and t and t ~= "" then 14 elseif o.x == "l" then 11 else 0
	local b = Ui.press(parent, merge(o, { s = U(0, 0, 0, o.h or 34), auto = if o.s then nil else "x" }), fn)
	local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = if k.bg then "ffffff" else nil, corner = Theme.corner, z = 0 })
	if k.bg then
		Ui.grad(bg, k.bg, 90)
		Ui.stroke(bg, k.stroke, 1, 0.35)
	end
	local row = Ui.frame(b, { name = "Row", s = if o.s then U(1, 0, 1, 0) else U(0, 0, 1, 0), auto = if o.s then nil else "x", list = "x", gap = 7, ax = o.x or "c", pad = { side, 0 }, z = 2 })
	if o.icon then Comp.icon(row, o.icon, { size = o.isize or 18, color = o.icolor or k.text, o = 1 }) end
	if t and t ~= "" then
		local tx = Ui.text(row, t, { name = "Label", size = o.size or 14, font = o.font or k.font, color = o.color or k.text, o = 2, rich = o.rich })
		if o.s then
			-- длинный текст в кнопке заданной ширины сжимается, а не вылезает
			tx.AutomaticSize = Enum.AutomaticSize.X
			Ui.add(tx, "UISizeConstraint", { MaxSize = V2(math.max(20, (o.s.X.Offset > 0 and o.s.X.Offset or 400) - (if o.icon then 40 else 16)), 100) })
			tx.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end
	if o.key then
		local kf = Ui.frame(row, { s = U(0, 0, 0, 18), auto = "x", bg = "000000", tr = 0.55, corner = 4, pad = { 5, 0 }, o = 3 })
		Ui.text(kf, o.key, { size = 11, font = "bold", color = "goldHi", s = U(0, 0, 1, 0), auto = "x" })
	end
	Comp.lively(b, bg)
	if o.off then Comp.enable(b, false) end
	return b
end
function Comp.enable(b, on: boolean)
	b:SetAttribute("Off", if on then nil else true)
	local bg, row = b:FindFirstChild("Bg"), b:FindFirstChild("Row")
	if bg then bg.BackgroundTransparency = if on then 0 else 0.65 end
	if row then
		for _, c in row:GetDescendants() do
			if c:IsA("TextLabel") then c.TextTransparency = if on then 0 else 0.5 elseif c:IsA("ImageLabel") then c.ImageTransparency = if on then 0 else 0.55 end
		end
	end
end
function Comp.label(b, t: string)
	local row = b:FindFirstChild("Row")
	if row and row:FindFirstChild("Label") then row.Label.Text = t end
end
--- Квадратная кнопка со значком. o.tip — подсказка, o.kind — вид.
function Comp.iconButton(parent, icon: string, o, fn)
	local n = o and o.n or 34
	local b = Comp.button(parent, nil, merge(o, { s = U(0, n, 0, n), icon = icon, isize = math.floor(n * 0.58) }), fn)
	if o and o.tip and Ctl.Tip then Ctl.Tip.text(b, o.tip) end
	return b
end
--- Красный кружок с числом на углу элемента. n = 0/nil прячет.
function Comp.badge(parent, n, o)
	local b = parent:FindFirstChild("Badge")
	if not n or n == 0 then
		if b then b.Visible = false end
		return nil
	end
	if not b then
		b = Ui.frame(parent, merge(o, { name = "Badge", s = U(0, 18, 0, 18), auto = "x", a = V2(0.5, 0.5), p = U(1, -4, 0, 4), bg = "e0403c", corner = 9, stroke = { "2a0a0a", 1.5 }, pad = { 4, 0 }, z = 20 }))
		Ui.text(b, "", { name = "N", size = 11, font = "bold", color = "ffffff", s = U(1, 0, 1, 0), x = "c" })
	end
	b.Visible = true
	b.N.Text = if type(n) == "number" and n > 99 then "99+" else tostring(n)
	return b
end
--- Маленькая плашка-метка.
function Comp.tag(parent, t: string, c, o)
	local col = Theme.color(c or "dim")
	local f = Ui.frame(parent, merge(o, { s = U(0, 0, 0, 19), auto = "x", bg = col, tr = 0.82, corner = 4, stroke = { col, 1, 0.55 }, pad = { 7, 0 } }))
	Ui.text(f, t, { size = 12, font = "bold", color = Theme.shade(col, 0.25), s = U(0, 0, 1, 0), auto = "x" })
	return f
end

---------------------------------------------------------------- вкладки
--[[ list = { {id, текст, значок?}, … }. o.kind "line" (по умолчанию) или "pill"; o.dir "x"|"y". fn(id) — при выборе.
Возвращает { frame, sel, select(id, тихо?), badge(id, n), text(id, t) } ]]
function Comp.tabs(parent, list, o, fn)
	o = o or {}
	local vertical = o.dir == "y"
	local f = Ui.frame(parent, merge(o, { s = if vertical then U(0, 150, 1, 0) else U(1, 0, 0, 34), list = o.dir or "x", gap = o.gap or 4 }))
	local api: any = { frame = f, btn = {}, sel = nil }
	local function paint(id: string, on: boolean)
		local b = api.btn[id]
		if not b then return end
		Ui.tween(b.Bg, 0.12, { BackgroundTransparency = if on then 0 else 1 })
		b.Mark.Visible = on
		for _, c in b.Row:GetChildren() do
			if c:IsA("TextLabel") then c.TextColor3 = if on then Theme.goldHi else Theme.dim elseif c:IsA("ImageLabel") then c.ImageColor3 = if on then Theme.goldHi else Theme.dim end
		end
	end
	function api.select(id: string, quiet: boolean?)
		if api.sel == id then return end
		if api.sel then paint(api.sel, false) end
		api.sel = id
		paint(id, true)
		if not quiet then
			sound("tab")
		end
		if fn then fn(id) end
	end
	for i, q in list do
		local b = Ui.press(f, { name = q[1], s = if vertical then U(1, 0, 0, o.h or 36) else U(0, 0, 1, 0), auto = if vertical then nil else "x", o = i, sound = false }, function() api.select(q[1]) end)
		local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "2a3145", tr = 1, corner = 5, z = 0 })
		Ui.grad(bg, { "ffffff", "8c93a8" }, 90)
		Ui.frame(b, { name = "Mark", s = if vertical then U(0, 3, 1, -12) else U(1, -16, 0, 2), a = if vertical then "l" else "b", bg = "gold", corner = 1, vis = false, z = 3 })
		local row = Ui.frame(b, { name = "Row", s = if vertical then U(1, 0, 1, 0) else U(0, 0, 1, 0), auto = if vertical then nil else "x", list = "x", gap = 7, ax = if vertical then "l" else "c", pad = { 12, 0 }, z = 2 })
		if q[3] then Comp.icon(row, q[3], { size = 18, color = "dim", o = 1 }) end
		if q[2] and q[2] ~= "" then Ui.text(row, q[2], { name = "Label", size = o.size or 14, font = "bold", color = "dim", o = 2 }) end
		Comp.lively(b, bg)
		api.btn[q[1]] = b
	end
	function api.badge(id: string, n) if api.btn[id] then Comp.badge(api.btn[id], n) end end
	function api.text(id: string, t: string) if api.btn[id] then api.btn[id].Row.Label.Text = t end end
	return api
end

---------------------------------------------------------------- прокрутка
--- Прокручиваемая область. По умолчанию — вертикальный список (gap); grid = {w,h,зазор} — сетка; list = false — без раскладки.
function Comp.scroll(parent, o)
	o = merge(o, { s = U(1, 0, 1, 0) })
	local grid, list = o.grid, o.list
	o.grid, o.list = nil, nil
	local pad = o.pad
	o.pad = nil
	local f = Ui.new("ScrollingFrame", parent, o, {
		ScrollBarThickness = 5, ScrollBarImageColor3 = Theme.goldDim, ScrollBarImageTransparency = 0.25, CanvasSize = U(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.None, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, ClipsDescendants = true, Active = true,
	})
	if type(pad) == "table" then Ui.pad(f, { pad[1], pad[2], (pad[3] or pad[1]) + 7, pad[4] or pad[2] }) else Ui.pad(f, { pad or 2, pad or 2, (pad or 2) + 7, pad or 2 }) end
	if grid then Ui.grid(f, grid[1], grid[2], grid[3], o.ax, grid[4]) elseif list ~= false then Ui.list(f, "y", o.gap or 6, o.ax) end
	return f
end
--- Пустое место: значок и пояснение.
function Comp.empty(parent, icon: string, t: string, o)
	local f = Ui.frame(parent, merge(o, { name = "Empty", s = U(1, 0, 0, 150), list = "y", gap = 10, ax = "c", ay = "c" }))
	Comp.icon(f, icon, { size = 44, color = "faint", tr = 0.35, o = 1 })
	Ui.text(f, t, { size = 14, color = "faint", wrap = true, x = "c", s = U(1, -40, 0, 0), auto = "y", o = 2 })
	return f
end
--- Строка «название … значение».
function Comp.stat(parent, name: string, value: string, o)
	o = o or {}
	local f = Ui.frame(parent, merge(o, { s = U(1, 0, 0, 20) }))
	Ui.text(f, name, { size = o.size or 13, color = o.nc or "dim", s = U(0.68, 0, 1, 0), trunc = true })
	local v = Ui.text(f, value, { name = "V", size = o.size or 13, font = "bold", color = o.color or "text", s = U(0.4, 0, 1, 0), a = "tr", x = "r", rich = o.rich })
	return f, v
end

---------------------------------------------------------------- полосы
--- Полоса заполнения. o.c1, o.c2 — цвета; o.text — подпись поверх. Возвращает { frame, set(доля, текст?, сразу?), color(c1, c2) }
function Comp.bar(parent, o)
	o = merge(o, { s = U(1, 0, 0, 14), bg = "07080c", tr = 0.1, corner = 4, stroke = { "000000", 1, 0.3 } })
	local f = Ui.frame(parent, o)
	local fill = Ui.frame(f, { name = "Fill", s = U(0, 0, 1, 0), bg = "ffffff", corner = o.corner, clip = true })
	local g = Ui.grad(fill, { o.c1 or "goldHi", o.c2 or o.c1 or "goldLo" }, 90)
	Ui.frame(fill, { s = U(1, 0, 0.42, 0), bg = "ffffff", tr = 0.82, corner = o.corner })
	local tx = o.text ~= nil and Ui.text(f, o.text or "", { name = "T", s = U(1, 0, 1, 0), x = "c", size = o.size or 11, font = "bold", color = "ffffff", edge = "000000", edgeW = 1.2, z = 5 }) or nil
	local api: any = { frame = f, fill = fill, v = 0 }
	function api.set(v: number, t: string?, now: boolean?)
		v = math.clamp(if v == v then v else 0, 0, 1)
		if math.abs(v - api.v) > 0.0005 then
			api.v = v
			if now then fill.Size = U(v, 0, 1, 0) else Ui.tween(fill, 0.18, { Size = U(v, 0, 1, 0) }) end
		end
		if tx and t then tx.Text = t end
	end
	function api.color(c1, c2) g.Color = ColorSequence.new(Theme.color(c1), Theme.color(c2 or c1)) end
	return api
end

---------------------------------------------------------------- ввод
--- Поле ввода. o.hint — серая подсказка, o.max — длина, o.live — вызывать fn при каждом изменении (иначе — по Enter/уходу).
function Comp.input(parent, o, fn)
	o = o or {}
	local w = Comp.well(parent, merge(o, { s = U(1, 0, 0, 34) }))
	local st = w:FindFirstChildOfClass("UIStroke")
	local x = 10
	if o.icon then
		Comp.icon(w, o.icon, { size = 16, color = "faint", p = U(0, 10, 0.5, 0), a = V2(0, 0.5) })
		x = 32
	end
	local b = Instance.new("TextBox")
	b.Name = "Box"
	b.BackgroundTransparency = 1
	b.Size, b.Position = U(1, -x - 8, 1, 0), U(0, x, 0, 0)
	b.FontFace, b.TextSize, b.TextColor3 = Theme.font.body, o.size or 14, Theme.text
	b.PlaceholderText, b.PlaceholderColor3 = o.hint or "", Theme.faint
	b.Text = o.text or ""
	b.ClearTextOnFocus = false
	b.TextXAlignment = if o.x == "c" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	b.ClipsDescendants = true
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.MultiLine = o.multi or false
	b.TextWrapped = o.multi or false
	if o.multi then b.TextYAlignment = Enum.TextYAlignment.Top Ui.pad(b, { 0, 7 }) end
	b.Parent = w
	b.Focused:Connect(function() if st then st.Color = Theme.gold end end)
	b.FocusLost:Connect(function(enter)
		if st then st.Color = Theme.lineSoft end
		if fn and not o.live then fn(b.Text, enter) end
	end)
	b:GetPropertyChangedSignal("Text"):Connect(function()
		if o.max and utf8.len(b.Text) and utf8.len(b.Text) > o.max then
			local at = utf8.offset(b.Text, o.max + 1)
			if at then b.Text = string.sub(b.Text, 1, at - 1) end
			return
		end
		if o.digits and string.find(b.Text, "%D") then
			b.Text = string.gsub(b.Text, "%D", "")
			return
		end
		if fn and o.live then fn(b.Text) end
	end)
	return { frame = w, box = b, get = function() return b.Text end, set = function(t) b.Text = t end }
end
--- Ползунок. o = { min, max, step, value, fmt = fn(v) → текст }. fn(v, отпустили?) при перемещении.
function Comp.slider(parent, o, fn)
	o = merge(o, { s = U(1, 0, 0, 26), min = 0, max = 1, step = 0.05 })
	local f = Ui.press(parent, { s = o.s, p = o.p, a = o.a, o = o.o, z = o.z, sound = false })
	local tw = if o.fmt then 54 else 0
	local track = Ui.frame(f, { s = U(1, -tw - 16, 0, 6), p = U(0, 8, 0.5, 0), a = V2(0, 0.5), bg = "07080c", corner = 3, stroke = { "line", 1 } })
	local fill = Ui.frame(track, { s = U(0, 0, 1, 0), bg = "gold", corner = 3 })
	local knob = Ui.frame(track, { s = U(0, 16, 0, 16), a = V2(0.5, 0.5), p = U(0, 0, 0.5, 0), bg = "goldHi", corner = 8, stroke = { "3a2a14", 2 }, z = 3 })
	local tx = o.fmt and Ui.text(f, "", { s = U(0, tw, 1, 0), a = "r", x = "r", size = 13, font = "bold" }) or nil
	local api: any = { frame = f, v = o.value or o.min }
	local function show()
		local k = (api.v - o.min) / math.max(1e-6, o.max - o.min)
		fill.Size, knob.Position = U(k, 0, 1, 0), U(k, 0, 0.5, 0)
		if tx then tx.Text = o.fmt(api.v) end
	end
	function api.set(v: number)
		api.v = math.clamp(math.floor(v / o.step + 0.5) * o.step, o.min, o.max)
		show()
	end
	local drag
	local function at(x: number, done: boolean?)
		local k = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local was = api.v
		api.set(o.min + (o.max - o.min) * k)
		if fn and (api.v ~= was or done) then fn(api.v, done or false) end
	end
	f.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
		if drag then drag[1]:Disconnect() drag[2]:Disconnect() end
		at(i.Position.X)
		drag = {
			UserInput.InputChanged:Connect(function(q) if q.UserInputType == Enum.UserInputType.MouseMovement or q == i then at(q.Position.X) end end),
			UserInput.InputEnded:Connect(function(q)
				if q ~= i and q.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
				drag[1]:Disconnect()
				drag[2]:Disconnect()
				drag = nil
				at(q.Position.X, true)
			end),
		}
	end)
	f.Destroying:Connect(function() if drag then drag[1]:Disconnect() drag[2]:Disconnect() end end)
	api.set(api.v)
	return api
end
--- Переключатель да/нет.
function Comp.toggle(parent, value: boolean, o, fn)
	local f
	local api: any = { v = value }
	f = Ui.press(parent, merge(o, { s = U(0, 44, 0, 24) }), function()
		api.set(not api.v)
		if fn then fn(api.v) end
	end)
	local tr = Ui.frame(f, { s = U(0, 44, 0, 22), a = "c", bg = "0b0d14", corner = 11, stroke = { "line", 1 } })
	local kn = Ui.frame(tr, { s = U(0, 16, 0, 16), a = V2(0, 0.5), bg = "dim", corner = 8 })
	api.frame = f
	function api.set(v: boolean, now: boolean?)
		api.v = v
		local t = if now then 0 else 0.12
		Ui.tween(kn, t, { Position = U(0, if v then 25 else 3, 0.5, 0), BackgroundColor3 = if v then Theme.goldHi else Theme.faint })
		Ui.tween(tr, t, { BackgroundColor3 = if v then Color3.fromHex("5c4527") else Color3.fromHex("0b0d14") })
	end
	api.set(value, true)
	return api
end
--- Выбор из нескольких вариантов стрелками. options = { {значение, текст}, … }
function Comp.pick(parent, options, value, o, fn)
	local f = Comp.well(parent, merge(o, { s = U(0, 190, 0, 30) }))
	local tx = Ui.text(f, "", { s = U(1, -56, 1, 0), a = "c", x = "c", size = 13, font = "bold", trunc = true })
	local api: any = { frame = f, i = 1 }
	local function show() tx.Text = options[api.i][2] end
	function api.set(v)
		for i, q in options do if q[1] == v then api.i = i end end
		show()
	end
	local function go(d: number)
		api.i = (api.i - 1 + d) % #options + 1
		show()
		if fn then fn(options[api.i][1]) end
	end
	Comp.iconButton(f, "chev_left", { n = 26, kind = "ghost", p = U(0, 2, 0.5, 0), a = V2(0, 0.5) }, function() go(-1) end)
	Comp.iconButton(f, "chev_right", { n = 26, kind = "ghost", p = U(1, -2, 0.5, 0), a = V2(1, 0.5) }, function() go(1) end)
	api.set(value)
	return api
end
--- Счётчик «− 5 +» с полем. o = {min,max,value}
function Comp.number(parent, o, fn)
	o = merge(o, { min = 1, max = 99, value = 1, s = U(0, 130, 0, 32) })
	local f = Ui.frame(parent, { s = o.s, p = o.p, a = o.a, o = o.o, z = o.z })
	local api: any = { frame = f, v = o.value, max = o.max }
	local box
	function api.set(v: number, quiet: boolean?)
		api.v = math.clamp(math.floor(v), o.min, math.max(o.min, api.max))
		if box.get() ~= tostring(api.v) then box.set(tostring(api.v)) end
		if fn and not quiet then fn(api.v) end
	end
	box = Comp.input(f, { s = U(1, -68, 1, 0), p = U(0, 34, 0, 0), digits = true, max = 9, x = "c", text = tostring(o.value) }, function(t) api.set(tonumber(t) or o.min) end)
	Comp.iconButton(f, "minus", { n = 30, p = U(0, 0, 0.5, 0), a = V2(0, 0.5) }, function() api.set(api.v - 1) end)
	Comp.iconButton(f, "plus", { n = 30, p = U(1, 0, 0.5, 0), a = V2(1, 0.5) }, function() api.set(api.v + 1) end)
	return api
end

---------------------------------------------------------------- деньги и цены
function Comp.gold(parent, n: number, o)
	o = o or {}
	local f = Ui.frame(parent, merge(o, { s = U(0, 0, 0, 22), auto = "x", list = "x", gap = 5 }))
	Comp.icon(f, "gold", { size = o.isize or 17, color = "ffd35a", o = 1 })
	local tx = Ui.text(f, Format.int(n), { name = "N", size = o.size or 14, font = "bold", color = o.color or "goldHi", o = 2 })
	return f, tx
end
--- Цена: { gold = число, bag = { материал = число } }. Чего не хватает — красным. Возвращает рамку и хватает ли всего.
function Comp.cost(parent, cost, o)
	o = o or {}
	local f = Ui.frame(parent, merge(o, { s = U(0, 0, 0, 28), auto = "x", list = "x", gap = 10 }))
	local ok = true
	if (cost.gold or 0) > 0 then
		local enough = Ctl.State.gold() >= cost.gold
		ok = ok and enough
		Comp.gold(f, cost.gold, { o = 1, color = if enough then "goldHi" else "bad" })
	end
	local ids = {}
	for id in cost.bag or {} do table.insert(ids, id) end
	table.sort(ids)
	for i, id in ids do
		local need, have = cost.bag[id], Ctl.State.have(id)
		ok = ok and have >= need
		local r = Ui.frame(f, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 4, o = 1 + i })
		if Ctl.Slot then Ctl.Slot.icon(r, id, { s = U(0, 26, 0, 26), o = 1 }) end
		Ui.text(r, `{Format.short(have)}/{need}`, { size = 13, font = "bold", color = if have >= need then "text" else "bad", o = 2 })
		if Ctl.Tip then Ctl.Tip.stack(r, id) end
	end
	if #ids == 0 and (cost.gold or 0) == 0 then Ui.text(f, L("Free", "Бесплатно"), { size = 14, font = "bold", color = "good" }) end
	return f, ok
end
--- Награды строкой: золото, опыт, стопки.
function Comp.rewards(parent, r, o)
	local f = Ui.frame(parent, merge(o, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 10, wrap = true }))
	local n = 0
	local function chip(icon, color, t, stack)
		n += 1
		local c = Ui.frame(f, { s = U(0, 0, 0, 30), auto = "x", list = "x", gap = 5, bg = "0b0d14", tr = 0.4, corner = 5, pad = { 6, 0, 9, 0 }, o = n })
		if stack and Ctl.Slot then
			Ctl.Slot.icon(c, stack, { s = U(0, 26, 0, 26), o = 1 })
			if Ctl.Tip then Ctl.Tip.stack(c, stack) end
		else Comp.icon(c, icon, { size = 18, color = color, o = 1 }) end
		Ui.text(c, t, { size = 13, font = "bold", color = color, o = 2 })
	end
	if (r.gold or 0) > 0 then chip("gold", "ffd35a", Format.int(r.gold)) end
	if (r.xp or 0) > 0 then chip("xp", "c0a0ff", Format.int(r.xp)) end
	if (r.points or 0) > 0 then chip("tree", "9ff0c8", "+" .. r.points .. " " .. Ctl.Loc.plural(r.points, L("point", "очко древа"), L("points", "очка древа"), L("points", "очков древа"))) end
	for id, k in r.bag or {} do
		local name, color = Text.stack(id)
		chip("gift", color, if k > 1 then name .. " ×" .. k else name, id)
	end
	return f
end

---------------------------------------------------------------- сцена с моделью
--[[ Окошко с объёмной моделью: герой, питомец, монстр. o.turn — вращать мышью/пальцем. o.light {ambient, цвет, направление}
Возвращает { frame, set(model, {pos,target,fov}), spin(угол), world } ]]
function Comp.stage(parent, o)
	o = o or {}
	local vp = Ui.new("ViewportFrame", parent, o, { Ambient = Color3.fromRGB(150, 150, 170), LightColor = Color3.fromRGB(255, 240, 220), LightDirection = Vector3.new(-0.6, -1, -0.7) })
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.Parent = vp
	vp.CurrentCamera = cam
	local api: any = { frame = vp, world = world, cam = cam, yaw = 0 }
	local view
	local function aim()
		if not view then return end
		local t = view.target
		cam.FieldOfView = view.fov or 30
		cam.CFrame = CFrame.lookAt(t + CFrame.Angles(0, api.yaw, 0) * (view.pos - t), t)
	end
	function api.set(model, v)
		world:ClearAllChildren()
		if model then model.Parent = world end
		view = v
		aim()
	end
	function api.spin(a: number)
		api.yaw = a
		aim()
	end
	if o.turn then
		vp.Active = true
		local from
		vp.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then from = { i, i.Position.X, api.yaw } end
		end)
		local c1 = UserInput.InputChanged:Connect(function(i)
			if from and (i == from[1] or i.UserInputType == Enum.UserInputType.MouseMovement) then api.spin(from[3] - (i.Position.X - from[2]) * 0.012) end
		end)
		local c2 = UserInput.InputEnded:Connect(function(i) if from and (i == from[1] or i.UserInputType == Enum.UserInputType.MouseButton1) then from = nil end end)
		vp.Destroying:Connect(function()
			c1:Disconnect()
			c2:Disconnect()
		end)
	end
	return api
end
Comp.show3d = Icon3d.show

---------------------------------------------------------------- диалоги
local modalRoot
--- Диалог по центру поверх всего. build(тело, закрыть). Возвращает функцию закрытия.
function Comp.modal(title: string, o, build): () -> ()
	o = o or {}
	if Ctl.Tip then Ctl.Tip.hide() end -- подсказка нажатой кнопки иначе остаётся поверх диалога
	if not modalRoot or not modalRoot.Parent or not modalRoot.Parent.Parent then modalRoot = Ui.screen("Modal", 50) end
	local shade = Ui.press(modalRoot, { s = U(1, 0, 1, 200), p = U(0, 0, 0, -100), bg = "000000", tr = 1, sound = false })
	Ui.tween(shade, 0.15, { BackgroundTransparency = 0.45 })
	local f = Comp.panel(shade, { s = U(0, o.w or 440, 0, 0), auto = "y", a = "c", active = true })
	local col = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 14, pad = { 22, 18, 22, 20 }, z = 4 })
	Comp.head(col, title, { size = 19, o = 1 })
	local body = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 12, o = 2, ax = "c" })
	local done = false
	local function close()
		if done then return end
		done = true
		sound("close")
		Ui.tween(shade, 0.12, { BackgroundTransparency = 1 })
		f:Destroy()
		task.delay(0.13, function() shade:Destroy() end)
		if o.onClose then o.onClose() end
	end
	if o.outside ~= false then shade.Activated:Connect(close) end
	build(body, close)
	sound("open")
	Ui.pop(f)
	return close
end
--- Вопрос «да/нет». o.yes, o.no — подписи; o.kind — вид кнопки «да». fn(true) при согласии.
function Comp.confirm(title: string, t: string, o, fn): () -> ()
	o = o or {}
	return Comp.modal(title, { w = o.w }, function(body, close)
		Ui.text(body, t, { wrap = true, x = "c", size = 15, color = "text", rich = true, o = 1 })
		if o.build then o.build(body) end
		local row = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 9 })
		if o.no ~= false then Comp.button(row, o.no or L("Cancel", "Отмена"), { s = U(0, 150, 1, 0), o = 1 }, close) end
		Comp.button(row, o.yes or L("Confirm", "Подтвердить"), { s = U(0, 170, 1, 0), kind = o.kind or "gold", o = 2 }, function()
			close()
			fn(true)
		end)
	end)
end
--- Запрос строки. fn(текст)
function Comp.prompt(title: string, t: string?, o, fn): () -> ()
	o = o or {}
	return Comp.modal(title, { w = o.w or 420 }, function(body, close)
		if t then Ui.text(body, t, { wrap = true, x = "c", size = 14, color = "dim", o = 1 }) end
		local inp = Comp.input(body, { hint = o.hint, max = o.max or 40, text = o.text, digits = o.digits, o = 2 })
		local row = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 9 })
		Comp.button(row, L("Cancel", "Отмена"), { s = U(0, 140, 1, 0), o = 1 }, close)
		Comp.button(row, o.yes or L("OK", "Готово"), { s = U(0, 150, 1, 0), kind = "gold", o = 2 }, function()
			local v = inp.get()
			if o.need ~= false and v == "" then return end
			close()
			fn(v)
		end)
		task.defer(function() if not Ui.touch and inp.box.Parent then pcall(inp.box.CaptureFocus, inp.box) end end)
	end)
end
--- Выбор количества. fn(n)
function Comp.amount(title: string, t: string?, max: number, fn, o)
	o = o or {}
	if max <= 1 and not o.always then
		if max == 1 then fn(1) end
		return nil
	end
	return Comp.modal(title, { w = 400 }, function(body, close)
		if t then Ui.text(body, t, { wrap = true, x = "c", size = 14, color = "dim", o = 1 }) end
		local num, sl
		num = Comp.number(body, { min = 1, max = max, value = o.value or max, o = 2, s = U(0, 180, 0, 34) }, function(v) if sl and sl.v ~= v then sl.set(v) end if o.on then o.on(v) end end)
		sl = Comp.slider(body, { min = 1, max = max, step = 1, value = o.value or max, o = 3 }, function(v) num.set(v) end)
		if o.build then o.build(body) end
		if o.on then o.on(num.v) end
		local row = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 9 })
		Comp.button(row, L("Cancel", "Отмена"), { s = U(0, 140, 1, 0), o = 1 }, close)
		Comp.button(row, o.yes or L("OK", "Готово"), { s = U(0, 150, 1, 0), kind = "gold", o = 2 }, function()
			close()
			fn(num.v)
		end)
	end)
end
return Comp
