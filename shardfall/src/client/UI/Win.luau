--!nonstrict
--[[ Менеджер окон. Окно — модуль в UI/Windows, возвращающий описание:
  return {
    id = "bag", title = {en="Hero", ru="Герой"} (или функция(arg) → текст), icon = "hero",
    w = 1080, h = 640,       -- желаемый размер на большом экране; на телефоне окно занимает весь экран
    full = true,             -- почти весь экран всегда (древо, карта)
    keep = true,             -- не разрушать при закрытии (тяжёлые окна); обновления копятся до открытия
    over = true,             -- открывается поверх текущего, не закрывая его
    bare = true,             -- без рамки и шапки: w.body — пустая рамка размером с окно
    build = function(w, arg) … end,   -- собрать содержимое в w.body
    open  = function(w, arg) … end,   -- каждый раз при показе (после build)
    close = function(w) … end,
  }
Поля w: body · size (Vector2 места под содержимое) · compact · mem (память между открытиями: выбранная вкладка и т. п.) · arg · trove
  w:on("char/inv", fn) — подписка на профиль: fn сразу и при каждом изменении, пока окно открыто
  w:tabs({ {id, текст, значок?}, … }, fn, "первая") → вкладки в шапке, выбор запоминается в mem.tab
  w:title(текст) · w.side — место справа в шапке (список слева направо) · w:close()
Win.open(id, arg) · Win.close(id?) · Win.toggle(id, arg) · Win.isOpen(id) · Win.any() · Win.closeAll() · Win.badge(id, число)
arg.npc = "borin" — окно закроется само, если герой отойдёт от этого жителя. ]]
local Lighting = game:GetService("Lighting")
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local Signal = require(Ctl.Shared.Core.Signal)
local Trove = require(Ctl.Shared.Core.Trove)
local Loc = Ctl.Loc
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Win = {
	defs = {}, live = {}, top = nil,
	badges = {}, -- id окна → число на значке меню
	changed = Signal.new(), -- открылось или закрылось окно
}
--- Лента разделов над окном и меню на экране: {окно, значок, en, ru, действие Input}
Win.NAV = {
	{ "bag", "hero", "Hero", "Герой" }, { "skills", "skills", "Skills", "Умения" }, { "tree", "tree", "Tree", "Древо" }, { "craft", "anvil", "Craft", "Ремесло" }, { "pets", "pets", "Pets", "Питомцы" },
	{ "quests", "quests", "Quests", "Задания" }, { "map", "map", "Map", "Карта" }, { "party", "party", "Party", "Отряд" }, { "guild", "guild", "Guild", "Гильдия" }, { "codex", "book", "Codex", "Летопись" }, { "settings", "settings", "Settings", "Настройки" },
}
local isNav = {}
for _, q in Win.NAV do isNav[q[1]] = true end

local layer, strip, blur
local function ensure()
	if layer and layer.Parent and layer.Parent.Parent then return end
	layer = Ui.screen("Windows", 20)
	strip = nil
end

---------------------------------------------------------------- лента разделов
local function drawStrip()
	ensure()
	local cur = Win.top
	if not cur or not isNav[cur.id] then
		if strip then
			strip.f:Destroy()
			strip = nil
		end
		return
	end
	local mode = `{Loc.lang}{Ui.compact}{Ui.size.X // 1}`
	if strip and strip.mode ~= mode then
		strip.f:Destroy()
		strip = nil
	end
	if not strip then
		local compact = Ui.compact
		local wide = not compact and Ui.size.X > 1330
		local f = Ui.frame(layer, { name = "Strip", s = if compact then U(0, 44, 1, -8) else U(0, 0, 0, 40), auto = if compact then nil else "x", p = if compact then U(0, 4, 0, 4) else U(0.5, 0, 0, 6), a = if compact then "tl" else "t", list = if compact then "y" else "x", gap = if compact then 2 else 3, ax = "c", ay = "c", bg = "0b0d14", tr = 0.12, corner = 8, stroke = { "goldDim", 1, 0.35 }, pad = if compact then { 2, 3 } else { 5, 3 }, active = true })
		strip = { f = f, mode = mode, b = {} }
		for i, q in Win.NAV do
			if not Win.defs[q[1]] then continue end
			local b = Ui.press(f, { name = q[1], s = if compact then U(1, 0, 0, 40) else U(0, 0, 1, 0), auto = if compact then nil else "x", o = i, sound = "tab", max = V2(200, 60) }, function() Win.open(q[1]) end)
			if compact then Ui.add(b, "UIFlexItem", { FlexMode = Enum.UIFlexMode.Shrink }) end
			local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", tr = 1, corner = 6, z = 0 })
			Ui.grad(bg, { "e8bf78", "8a6434" }, 90)
			local row = Ui.frame(b, { name = "Row", s = if compact then U(1, 0, 1, 0) else U(0, 0, 1, 0), auto = if compact then nil else "x", list = "x", gap = 7, ax = "c", pad = if compact then nil else { 11, 0 }, z = 2 })
			Comp.icon(row, q[2], { size = if compact then 24 else 20, o = 1 })
			if not compact then
				local t = Ui.text(row, L(q[3], q[4]), { name = "Label", size = 13, font = "bold", o = 2 })
				t.Visible = wide
			end
			Comp.lively(b, bg)
			if Ctl.Tip then Ctl.Tip.text(b, function()
				local key = Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName(q[1])
				return { L(q[3], q[4]), if key then L("Key: ", "Клавиша: ") .. key else nil }
			end) end
			strip.b[q[1]] = b
		end
		strip.wide = wide
	end
	for id, b in strip.b do
		local on = id == cur.id
		b.Bg.BackgroundTransparency = if on then 0 else 1
		for _, c in b.Row:GetChildren() do
			if c:IsA("TextLabel") then
				c.TextColor3 = if on then Color3.fromHex("1a130a") else Theme.dim
				c.Visible = strip.wide or on
			elseif c:IsA("ImageLabel") then c.ImageColor3 = if on then Color3.fromHex("1a130a") else Theme.dim end
		end
		Comp.badge(b, Win.badges[id])
	end
end
function Win.badge(id: string, n: number?)
	if n == 0 then n = nil end
	if Win.badges[id] == n then return end
	Win.badges[id] = n
	if strip and strip.b[id] then Comp.badge(strip.b[id], n) end
	Win.changed:Fire()
end

---------------------------------------------------------------- рамка окна
local function area(def): (Vector2, Vector2)
	-- возвращает размер окна и его середину
	local sc = Ui.size
	if Ui.compact then
		local left = if isNav[def.id] then 52 else 4
		return V2(sc.X - left - 4, sc.Y - 8), V2((sc.X + left - 4) / 2, sc.Y / 2)
	end
	local top = if isNav[def.id] then 52 else 8
	local mx, my = sc.X - 20, sc.Y - top - 10
	if def.full then return V2(mx, my), V2(sc.X / 2, top + my / 2) end
	local w, h = math.min(def.w or 1000, mx), math.min(def.h or 620, my)
	return V2(w, h), V2(sc.X / 2, top + math.max(h / 2, my / 2 - 14))
end
local Class = {}
Class.__index = Class
local function titleOf(def, arg): string
	local t = def.title
	if type(t) == "function" then t = t(arg) end
	return Loc.t(t or "")
end
local function build(w)
	ensure()
	local def = w.def
	local size, mid = area(def)
	w.compact = Ui.compact
	w.mode = `{Loc.lang}{Ui.compact}{size.X // 1}x{size.Y // 1}`
	w.trove = Trove.new()
	w.subs = {}
	local f
	if def.bare then
		f = Ui.frame(layer, { name = def.id, s = U(0, size.X, 0, size.Y), a = V2(0.5, 0.5), p = U(0, mid.X, 0, mid.Y) })
		w.frame, w.body, w.size = f, f, size
	else
		f = Comp.panel(layer, { name = def.id, s = U(0, size.X, 0, size.Y), a = V2(0.5, 0.5), p = U(0, mid.X, 0, mid.Y), active = true, corner = if Ui.compact then 6 else 9 })
		w.frame = f
		local hh = if Ui.compact then 38 else 48
		local pd = if Ui.compact then 8 else 14
		local head = Ui.frame(f, { name = "Head", s = U(1, -4, 0, hh), p = U(0, 2, 0, 2), z = 5, active = true })
		local bg = Ui.frame(head, { s = U(1, 0, 1, 0), bg = "2a3145", tr = 0.35, corner = 7 })
		Ui.grad(bg, { "ffffff", "6c7288" }, 90, { 0.1, 0.75 })
		local ln = Ui.frame(head, { s = U(1, -8, 0, Ui.hair()), a = V2(0.5, 1), p = U(0.5, 0, 1, 0), bg = "gold" })
		Ui.grad(ln, nil, 0, { 0.85, 0.2, 0.85 })
		local row = Ui.frame(head, { s = U(1, -hh, 1, 0), list = "x", gap = if Ui.compact then 10 else 16, pad = { pd, 0, 6, 0 }, z = 2 })
		local tl = Ui.frame(row, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 9, o = 1 })
		Comp.icon(tl, def.icon or "info", { size = if Ui.compact then 20 else 26, color = "gold", o = 1 })
		w.label = Ui.text(tl, titleOf(def, w.arg), { size = if Ui.compact then 16 else 21, font = "title", color = "goldHi", o = 2 })
		w.mid = Ui.frame(row, { name = "Mid", s = U(0, 10, 1, 0), grow = 1, o = 2 })
		w.side = Ui.frame(row, { name = "Side", s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 10, ax = "r", o = 3 })
		Comp.iconButton(head, "cross", { n = hh - 12, kind = "ghost", a = "r", p = U(1, -7, 0.5, 0), z = 6, tip = L("Close", "Закрыть") }, function() Win.close(def.id) end)
		w.body = Ui.frame(f, { name = "Body", s = U(1, -pd * 2, 1, -hh - pd * 2 - 2), p = U(0, pd, 0, hh + pd + 2), z = 4 })
		w.size = V2(size.X - pd * 2, size.Y - hh - pd * 2 - 2)
		-- перетаскивание за шапку
		if not Ui.compact and not def.full then
			local from
			w.trove:add(head.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 then from = { V2(i.Position.X, i.Position.Y), f.Position } end
			end))
			w.trove:add(UserInput.InputChanged:Connect(function(i)
				if not from or i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
				local d = (V2(i.Position.X, i.Position.Y) - from[1]) / Ui.scale
				local x = math.clamp(from[2].X.Offset + d.X, 60, Ui.size.X - 60)
				local y = math.clamp(from[2].Y.Offset + d.Y, size.Y / 2 - 4, Ui.size.Y + size.Y / 2 - 60)
				f.Position = U(0, x, 0, y)
			end))
			w.trove:add(UserInput.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then from = nil end end))
		end
	end
	Ctl.guard("окно " .. def.id, def.build, w, w.arg)
end
function Class:on(path: string, fn)
	local q = { fn = fn }
	table.insert(self.subs, q)
	self.trove:add(Ctl.State.on(path, function(list)
		if self.shown then fn(list) else q.dirty = true end
	end))
	Ctl.guard("окно " .. self.id, fn, {})
end
function Class:tabs(list, fn, first: string?)
	local t
	t = Comp.tabs(self.mid, list, { s = U(1, 0, 0, if Ui.compact then 32 else 36), p = U(0, 0, 0.5, 0), a = V2(0, 0.5) }, function(id)
		self.mem.tab = id
		fn(id)
	end)
	local want = self.arg and self.arg.tab or self.mem.tab
	local ok = false
	for _, q in list do if q[1] == want then ok = true end end
	t.select(if ok then want else first or list[1][1], true)
	return t
end
function Class:title(t: string) if self.label then self.label.Text = t end end
function Class:close() Win.close(self.id) end

---------------------------------------------------------------- открытие и закрытие
local function setBlur()
	local on = Win.top ~= nil and not Win.top.def.clear and Ctl.State.setting("quality", "auto") ~= "low"
	if on and not blur then
		blur = Instance.new("BlurEffect")
		blur.Name = "WindowBlur"
		blur.Size = 0
		blur.Parent = Lighting
	end
	if blur then Ui.tween(blur, 0.2, { Size = if on then 9 else 0 }) end
end
local function pickTop()
	Win.top = nil
	for _, w in Win.live do if w.shown and (not Win.top or w.n > Win.top.n) then Win.top = w end end
	drawStrip()
	setBlur()
	Win.changed:Fire()
end
local function drop(w)
	Win.live[w.id] = nil
	if w.trove then w.trove:clean() end
	if w.frame then w.frame:Destroy() end
end
function Win.def(def)
	assert(def.id and def.build, "окно без id или build")
	Win.defs[def.id] = def
end
local count = 0
local mems = {}
function Win.isOpen(id: string): boolean return Win.live[id] ~= nil and Win.live[id].shown == true end
function Win.any(): boolean return Win.top ~= nil end
function Win.get(id: string) return Win.live[id] end
local function hide(w, quiet: boolean?)
	if not w.shown then return end
	w.shown = false
	if Ctl.Tip then Ctl.Tip.hide() end
	if Ctl.Slot then Ctl.Slot.closeMenu() end
	if w.def.close then Ctl.guard("окно " .. w.id, w.def.close, w) end
	if w.def.keep then w.frame.Visible = false else drop(w) end
	if not quiet and Ctl.Audio then Ctl.Audio.ui("close") end
end
function Win.close(id: string?)
	local w = if id then Win.live[id] else Win.top
	if not w or not w.shown then return end
	hide(w)
	pickTop()
end
function Win.closeAll()
	for _, w in table.clone(Win.live) do hide(w, true) end
	pickTop()
end
function Win.open(id: string, arg)
	local def = Win.defs[id]
	if not def then
		if Ctl.Toast then Ctl.Toast.show(L("This section is not ready yet", "Этот раздел ещё не готов"), { color = "warn" }) end
		return nil
	end
	if not def.free and not Ctl.State.char then return nil end
	if not def.over then for _, o in table.clone(Win.live) do if o.id ~= id then hide(o, true) end end end
	local w = Win.live[id]
	local size = area(def)
	if w and w.mode ~= `{Loc.lang}{Ui.compact}{size.X // 1}x{size.Y // 1}` then
		drop(w)
		w = nil
	end
	local fresh = w == nil or not w.shown
	count += 1
	if not w then
		mems[id] = mems[id] or {}
		w = setmetatable({ id = id, def = def, arg = arg, mem = mems[id], n = count }, Class)
		Win.live[id] = w
		build(w)
	end
	w.arg, w.n, w.shown = arg, count, true
	w.frame.Visible = true
	w.frame.ZIndex = 10 + count % 1000
	if w.label then w.label.Text = titleOf(def, arg) end
	for _, q in w.subs do
		if q.dirty then
			q.dirty = nil
			Ctl.guard("окно " .. id, q.fn, {})
		end
	end
	if def.open then Ctl.guard("окно " .. id, def.open, w, arg) end
	if fresh then
		if Ctl.Audio then Ctl.Audio.ui(def.sound or "open") end
		Ui.pop(w.frame, 0.96, 0.16)
	end
	pickTop()
	return w
end
function Win.toggle(id: string, arg) if Win.isOpen(id) then Win.close(id) else Win.open(id, arg) end end

--- Пересобрать открытые окна (смена языка, размера экрана).
local function rebuild()
	local list = {}
	for _, w in table.clone(Win.live) do
		if w.shown then
			table.insert(list, w)
			w.shown = false
			if w.def.close then Ctl.guard("окно " .. w.id, w.def.close, w) end
		end
		drop(w)
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	local over = {}
	for _, w in list do
		over[w.id] = w.def.over
		w.def.over = true
		Win.open(w.id, w.arg)
		w.def.over = over[w.id]
	end
	pickTop()
end
local Quests
function Win.slow()
	-- отошли от жителя — окно его услуг закрывается
	for _, w in table.clone(Win.live) do
		local id = w.shown and type(w.arg) == "table" and w.arg.npc
		local root = id and Ctl.Hero and Ctl.Hero.root
		if root then
			Quests = Quests or require(Ctl.Shared.Game.Quests)
			local x, z = Quests.npcPos(id)
			if x and (V2(x, z) - V2(root.Position.X, root.Position.Z)).Magnitude > 26 then Win.close(w.id) end
		end
	end
end
function Win.init()
	Loc.changed:Connect(rebuild)
	local last = ""
	Ui.changed:Connect(function()
		local key = `{Ui.compact}{Ui.size.X // 1}x{Ui.size.Y // 1}`
		if key ~= last then
			last = key
			rebuild()
		end
	end)
	Ctl.State.playing:Connect(function(char) if not char then Win.closeAll() end end)
end
return Win
