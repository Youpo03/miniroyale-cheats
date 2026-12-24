--!nonstrict
--[[ Всплывающие подсказки. Привязка к элементу один раз при создании:
  Tip.text(gui, "текст" | {заголовок, текст} | функция → то же)
  Tip.item(gui, функция → предмет, ссылка)   — с разбором свойств, надетой вещью рядом и разницей характеристик
  Tip.stack(gui, id | функция → id)           — материал, самоцвет, руна
  Tip.skill(gui, id | функция → id, {lvl})    — умение с расчётом для текущего героя
  Tip.custom(gui, function(box) … end, {w = ширина})
Мышь — сразу при наведении, палец — при удержании. Внутренности (Tip.fill.*) можно строить в любой рамке со списком. ]]
local UserInput = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data = Ctl.Shared, Ctl.Data
local Items = require(S.Game.Items)
local SkillCalc = require(S.Game.SkillCalc)
local Text = require(S.Game.Text)
local Format = require(S.Core.Format)
local Loc = Ctl.Loc
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Tip = { fill = {} }
local Fill = Tip.fill
local W = 316

---------------------------------------------------------------- кирпичики
local function row(box, t: string, o)
	o = o or {}
	o.wrap, o.size = true, o.size or 13
	return Ui.text(box, t, o)
end
--- Строка свойства: ромбик, текст, справа — ступень или разброс.
local function prop(box, order: number, t: string, color, right: string?, q: number?, mark)
	local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = order })
	if mark then mark(f) else Ui.frame(f, { s = U(0, 5, 0, 5), p = U(0, 4, 0, 6), rot = 45, bg = color, tr = 0.25 }) end
	local rw = if right then 62 else 0
	Ui.text(f, t, { size = 13, color = color, wrap = true, s = U(1, -18 - rw, 0, 0), auto = "y", p = U(0, 18, 0, 0) })
	if right then
		Ui.text(f, right, { size = 11, color = "faint", s = U(0, rw, 0, 16), a = "tr", x = "r" })
		if q then
			-- насколько удачен бросок
			local b = Ui.frame(f, { s = U(0, 34, 0, 2), a = "tr", p = U(1, 0, 0, 15), bg = "07080c" })
			Ui.frame(b, { s = U(math.max(0.06, q), 0, 1, 0), bg = if q > 0.85 then "goldHi" elseif q > 0.45 then "gold" else "faint" })
		end
	end
	return f
end

---------------------------------------------------------------- предмет
--- Какую ячейку займёт предмет (то же правило, что на сервере).
function Tip.slotFor(item): string?
	local b = Items.base(item)
	local fits = b and Items.slotsFor(b)
	if not fits or not fits[1] then return nil end
	local eq = Ctl.State.char.equip
	local to = fits[1]
	if fits[2] then
		local main = eq.main and Items.base(eq.main)
		local two = main and main.hands == 2
		if eq[fits[1]] and not (fits[2] == "off" and (two or b.hands == 2)) then
			if not eq[fits[2]] then to = fits[2]
			elseif Items.score(eq[fits[2]]) < Items.score(eq[fits[1]]) and Items.base(eq[fits[2]]).slot == b.slot then to = fits[2] end
		end
	end
	return to
end
--- Снаряжение героя, если надеть предмет.
function Tip.tryOn(item, to: string?)
	local eq = table.clone(Ctl.State.char.equip)
	local b = Items.base(item)
	to = to or Tip.slotFor(item)
	if not to then return eq end
	if to == "main" then
		local off = eq.off and Items.base(eq.off)
		if off and (off.kind == "quiver" and b.kind ~= "bow" or b.hands == 2 and off.kind ~= "quiver" or off.cat == "weapon" and off.caster ~= b.caster) then eq.off = nil end
	elseif to == "off" then
		local main = eq.main and Items.base(eq.main)
		if main and main.hands == 2 and b.kind ~= "quiver" then eq.main = nil end
	end
	eq[to] = item
	return eq
end
local DIFF = {
	{ "life", "Life", "Здоровье" }, { "barrier", "Barrier", "Барьер" }, { "mana", "Mana", "Мана" }, { "armour", "Armour", "Броня" }, { "evasion", "Evasion", "Уклонение" }, { "block", "Block", "Блок", "%" },
	{ "str", "Strength", "Сила" }, { "dex", "Dexterity", "Ловкость" }, { "int", "Intellect", "Интеллект" }, { "vit", "Vitality", "Живучесть" }, { "lifeRegen", "Life per second", "Здоровья в секунду" }, { "manaRegen", "Mana per second", "Маны в секунду" }, { "walk", "Movement speed", "Скорость бега" },
}
--- Умение, по которому судим об уроне: первое боевое на панели или основная атака.
function Tip.mainSkill(): string
	local char = Ctl.State.char
	for i = 1, 5 do
		local id = char.bar[tostring(i)]
		if id and char.skills[id] and Ctl.State.calc(id).sum > 0 and not Data.skills[id].aura then return id end
	end
	return SkillCalc.basicFor(Ctl.State.sheet())
end
--- Список изменений { {название, число, "%"?}, … } между двумя листами; первым — урон главного умения.
function Tip.compare(a, b)
	local out = {}
	local id = Tip.mainSkill()
	local sk = Data.skills[id]
	if sk.hid then
		-- основная атака зависит от оружия
		local ia, ib = SkillCalc.basicFor(a), SkillCalc.basicFor(b)
		local da, db = SkillCalc.dps(Ctl.State.calc(ia, 1, a)), SkillCalc.dps(Ctl.State.calc(ib, 1, b))
		if da > 0 then table.insert(out, { L("Damage", "Урон"), (db / da - 1) * 100, "%" }) end
	elseif SkillCalc.usable(b, sk) then
		local da, db = SkillCalc.dps(Ctl.State.calc(id, nil, a)), SkillCalc.dps(Ctl.State.calc(id, nil, b))
		if da > 0 then table.insert(out, { L("Damage: ", "Урон: ") .. Loc.t(sk.name), (db / da - 1) * 100, "%" }) end
	else table.insert(out, { L("Cannot use: ", "Не работает: ") .. Loc.t(sk.name), -100, "x" }) end
	for _, q in DIFF do
		local d: number = (b[q[1]] or 0) - (a[q[1]] or 0)
		if q[1] == "walk" then d = d / Data.Balance.BASE_WALK * 100 end
		if math.abs(d) >= 0.5 then table.insert(out, { L(q[2], q[3]), d, q[4] or (if q[1] == "walk" then "%" else "") }) end
	end
	for _, t in { "fire", "cold", "light", "void" } do
		local d = (b.res[t] or 0) - (a.res[t] or 0)
		if math.abs(d) >= 0.5 then table.insert(out, { L("Resistance: ", "Сопротивление: ") .. Text.elemName(t), d, "%" }) end
	end
	return out
end
function Fill.diff(box, item, to: string?, order: number)
	local list = Tip.compare(Ctl.State.sheet(), Ctl.State.sheet({ equip = Tip.tryOn(item, to) }))
	if #list == 0 then return end
	local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 2, bg = "000000", tr = 0.65, corner = 5, pad = { 9, 7 }, o = order })
	Ui.text(f, L("If equipped", "Если надеть"), { size = 12, font = "bold", color = "goldDim", o = 0 })
	for i, q in list do
		if i > 9 then break end
		local v = q[2]
		local t = if q[3] == "x" then "✕" else (if v > 0 then "+" else "−") .. Format.num(math.abs(v), if q[3] == "%" and math.abs(v) < 10 then 1 else 0) .. q[3]
		Comp.stat(f, q[1], t, { color = if v > 0 then "good" else "bad", o = i, s = U(1, 0, 0, 17) })
	end
end
--- Полное описание предмета. o = { worn = надет, diff = показать разницу, detail = разброс значений, to = ячейка }
function Fill.item(box, item, o)
	o = o or {}
	local State = Ctl.State
	local char = State.char
	local lines = Text.item(item, { char = char, sheet = char and State.sheet(), equip = o.equip or char and char.equip })
	local col = Theme.color(Data.Balance.RARITY[item.r].color)
	local n = 0
	local function nx(): number
		n += 1
		return n
	end
	-- шапка
	local hd = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = nx(), bg = col, tr = 0.86, corner = 5, pad = { 10, 8 }, min = V2(0, 62) })
	Ui.grad(hd, nil, 0, { 0, 1 })
	local tx = Ui.frame(hd, { s = U(1, -58, 0, 0), auto = "y", list = "y", gap = 3 })
	if Ctl.Slot then Ctl.Slot.icon(hd, item, { s = U(0, 54, 0, 54), a = "tr", p = U(1, 4, 0, -4), look = true }) end
	local two = {}
	for i, e in lines do
		if e.k == "head" then Ui.text(tx, e.t, { size = 16, font = "head", color = e.c, wrap = true, o = 1 })
		elseif e.k == "sub" and i <= 2 then
			Ui.text(tx, e.t, { size = 12, color = Theme.shade(col, 0.2), wrap = true, o = 2 })
			if o.worn then Ui.text(tx, L("Equipped", "Надето"), { size = 11, font = "bold", color = "good", o = 3 }) end
		elseif e.k == "big" then
			local f = Ui.frame(box, { s = U(1, 0, 0, 30), o = nx(), list = "x", gap = 8, ay = "b" })
			Ui.text(f, e.v, { size = 26, font = "black", color = "text", o = 1 })
			Ui.text(f, e.t, { size = 12, color = "dim", o = 2 })
		elseif e.k == "line" then two = { true }
		else
			if two[1] then
				two = {}
				Comp.divider(box, { o = nx() })
			end
			if e.k == "stat" or e.k == "affix" then
				local right = if o.detail and e.range then e.range elseif e.tier then "T" .. e.tier else nil
				local f = prop(box, nx(), e.t, Theme.color(e.c), right, e.q, if e.sealed then function(p) Comp.icon(p, "lock", { size = 12, color = "gold", p = U(0, 1, 0, 2) }) end else nil)
				f:SetAttribute("Affix", e.index)
			elseif e.k == "gem" then
				local f = Ui.frame(box, { s = U(1, 0, 0, 22), o = nx() })
				if e.gem and Ctl.Slot then Ctl.Slot.icon(f, e.gem, { s = U(0, 22, 0, 22), p = U(0, -3, 0, 0) })
				else Ui.frame(f, { s = U(0, 12, 0, 12), p = U(0, 2, 0.5, 0), a = V2(0, 0.5), corner = 6, bg = "07080c", stroke = { "goldDim", 1.5 } }) end
				Ui.text(f, e.t, { size = 13, color = e.c, s = U(1, -24, 1, 0), p = U(0, 24, 0, 0), wrap = true, y = "c" })
			elseif e.k == "power" then Ui.text(box, "◆ " .. e.t, { size = 14, font = "head", color = e.c, o = nx() })
			elseif e.k == "powertext" then row(box, e.t, { color = e.c, o = nx() })
			elseif e.k == "flavor" then row(box, "«" .. e.t .. "»", { font = "lore", color = e.c, o = nx() })
			elseif e.k == "set" then Ui.text(box, e.t, { size = 14, font = "head", color = e.c, o = nx() })
			elseif e.k == "setpiece" then row(box, "· " .. e.t, { size = 12, color = e.c, o = nx() })
			else row(box, e.t, { size = if e.k == "req" or e.k == "sub" then 12 else 13, color = e.c, o = nx() }) end
		end
	end
	if item.lk then Ui.text(box, L("Locked: cannot be sold or salvaged", "На замке: нельзя продать и разобрать"), { size = 12, color = "goldDim", o = nx() }) end
	if o.diff and char and Items.base(item).slot ~= "jewel" then Fill.diff(box, item, o.to, nx()) end
	return n
end

---------------------------------------------------------------- стопка: материал, камень, руна
local USE = { orb = { "Craft currency: use at Borin's forge or in the Craft window", "Сфера ремесла: применяется в окне ремесла" }, mat = { "Crafting material", "Материал для ремесла" }, use = { "Use from the bag", "Применяется из сумки" }, key = { "Opens the way", "Открывает путь" } }
function Fill.stack(box, id: string)
	local name, color = Text.stack(id)
	local have = Ctl.State.have(id)
	local hd = Ui.frame(box, { s = U(1, 0, 0, 58), o = 1, bg = color, tr = 0.88, corner = 5, pad = { 10, 6 } })
	Ui.grad(hd, nil, 0, { 0, 1 })
	if Ctl.Slot then Ctl.Slot.icon(hd, id, { s = U(0, 50, 0, 50), a = "r", p = U(1, 4, 0.5, 0) }) end
	local tx = Ui.frame(hd, { s = U(1, -54, 1, 0), list = "y", gap = 3, ay = "c" })
	Ui.text(tx, name, { size = 16, font = "head", color = color, wrap = true, o = 1 })
	Ui.text(tx, L("You have: ", "Есть: ") .. Format.int(have), { size = 12, color = "dim", o = 2 })
	local m = Data.materials[id]
	local gem = Items.parseGem(id)
	local rune, tier = Items.parseRune(id)
	if m then
		row(box, Loc.t(m.desc), { color = "text", o = 2 })
		if USE[m.kind] then row(box, L(USE[m.kind][1], USE[m.kind][2]), { size = 12, color = "faint", o = 3 }) end
	elseif gem then
		for i, q in Text.gemLines(id) do
			Ui.text(box, q[1], { size = 12, color = "dim", wrap = true, o = i * 2 })
			prop(box, i * 2 + 1, q[2], Theme.color("9ff0c8"))
		end
		if gem.tiers then row(box, L("Three gems of one cut combine into the next cut", "Три камня одной огранки складываются в следующую"), { size = 12, color = "faint", o = 20 }) end
	elseif rune then
		row(box, L("Socket into a skill", "Вставляется в умение"), { size = 12, color = "dim", o = 2 })
		for i, t in Text.rune(rune, tier) do prop(box, 2 + i, t, Theme.color("8fb4ff")) end
	end
end

---------------------------------------------------------------- умение
function Fill.skill(box, id: string, o)
	o = o or {}
	local sk = Data.skills[id]
	local State = Ctl.State
	local own = State.char and State.char.skills[id]
	local col = Theme.color(sk.color or "gold")
	local hd = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = 1, bg = col, tr = 0.86, corner = 5, pad = { 10, 8 }, min = V2(0, 58) })
	Ui.grad(hd, nil, 0, { 0, 1 })
	Comp.icon(hd, sk.icon, { size = 40, color = col, a = "tr", p = U(1, 0, 0, 0) })
	local tx = Ui.frame(hd, { s = U(1, -48, 0, 0), auto = "y", list = "y", gap = 3 })
	Ui.text(tx, Loc.t(sk.name), { size = 16, font = "head", color = Theme.shade(col, 0.35), wrap = true, o = 1 })
	Ui.text(tx, Text.tags(sk), { size = 12, color = "dim", wrap = true, o = 2 })
	if own and not sk.hid then
		local lvl = o.lvl or own.lvl
		Ui.text(tx, L("Level ", "Уровень ") .. lvl .. (if lvl < Data.Balance.SKILL_MAX and not o.lvl then "  ·  " .. Format.short(own.xp or 0) .. " / " .. Format.short(Data.Balance.skillXp(own.lvl)) else ""), { size = 12, font = "bold", color = "goldHi", o = 3 })
	end
	row(box, Loc.t(sk.desc), { color = "text", o = 2 })
	if State.char then
		Comp.divider(box, { o = 3 })
		local c = State.calc(id, o.lvl)
		for i, q in Text.skill(c) do
			if q[2] then Comp.stat(box, q[1], q[2], { color = q[3] or "text", o = 3 + i, s = U(1, 0, 0, 17) }) else prop(box, 3 + i, q[1], Theme.color(q[3] or "text")) end
		end
		local ok, why = SkillCalc.usable(State.sheet(), sk)
		if not ok then row(box, Loc.t(why), { size = 12, color = "bad", o = 60 }) end
		if not own and sk.lvl and not sk.hid then row(box, Loc.f("req_lvl", sk.lvl), { size = 12, color = if State.char.lvl >= sk.lvl then "dim" else "bad", o = 61 }) end
	end
end

---------------------------------------------------------------- показ
local layer, holder
local cur -- { gui, w }
local function ensure()
	if layer and layer.Parent and layer.Parent.Parent then return end
	layer = Ui.screen("Tips", 60)
	holder = Ui.frame(layer, { auto = "xy", list = "x", gap = 8, ay = "t", vis = false })
end
function Tip.hide()
	cur = nil
	if holder then
		holder.Visible = false
		Ui.clear(holder)
	end
end
--- Новая рамка подсказки в общем ряду.
function Tip.box(w: number?, order: number?)
	local f = Comp.panel(holder, { s = U(0, w or W, 0, 0), auto = "y", o = order or 1, gems = false, shadow = false, corner = 6 })
	local box = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 5, pad = { 9, 9, 9, 10 }, z = 4 })
	return box
end
local function place()
	if not cur then return end
	local sz = holder.AbsoluteSize / Ui.scale
	local scr = Ui.size
	local m = if cur.at then cur.at else Ui.point(layer)
	local x, y = m.X + 18, m.Y + 14
	if x + sz.X > scr.X - 6 then x = m.X - sz.X - 14 end
	if x < 6 then x = math.clamp(scr.X - sz.X - 6, 6, math.max(6, scr.X - 60)) end
	if y + sz.Y > scr.Y - 6 then y = math.max(6, scr.Y - sz.Y - 6) end
	holder.Position = U(0, x, 0, y)
end
--- Показать подсказку у курсора (или у точки at). build() создаёт рамки через Tip.box.
function Tip.show(gui, build, at: Vector2?)
	ensure()
	Tip.hide()
	if Ctl.Slot and Ctl.Slot.dragging then return end
	cur = { gui = gui, at = at, t = os.clock() }
	local ok = Ctl.guard("Tip", build)
	if not ok then return Tip.hide() end
	holder.Visible = true
	place()
end
local function visible(gui): boolean
	local q = gui
	while q do
		if q:IsA("GuiObject") and not q.Visible then return false end
		if q:IsA("LayerCollector") then return q.Enabled end
		q = q.Parent
	end
	return false
end
function Tip.step()
	if not cur then return end
	-- элемент исчез или курсор ушёл (события ухода иногда теряются)
	local m = UserInput:GetMouseLocation() - GuiService:GetGuiInset()
	if not visible(cur.gui) or not cur.at and not Ui.touch and os.clock() - cur.t > 0.05 and not Ui.over(cur.gui, m) then return Tip.hide() end
	place()
end
--- Привязать показ к элементу.
function Tip.bind(gui, build)
	gui.MouseEnter:Connect(function() if not Ui.touch then Tip.show(gui, build) end end)
	gui.MouseLeave:Connect(function() if cur and cur.gui == gui and not cur.at then Tip.hide() end end)
	local token = 0
	gui.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Touch then return end
		token += 1
		local my = token
		task.delay(0.32, function()
			if token == my and gui.Parent then Tip.show(gui, build, Ui.point(layer or Ui.screen("Tips", 60), i.Position)) end
		end)
	end)
	gui.InputEnded:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Touch then return end
		token += 1
		if cur and cur.gui == gui then Tip.hide() end
	end)
	gui.Destroying:Connect(function() if cur and cur.gui == gui then Tip.hide() end end)
end
local function val(v) if type(v) == "function" then return v() end return v end
function Tip.text(gui, t, o)
	Tip.bind(gui, function()
		local v = val(t)
		if not v or v == "" then return end
		local box = Tip.box(o and o.w or 260)
		if type(v) == "table" and v[1] then
			if v[1] ~= "" then Ui.text(box, v[1], { size = 15, font = "head", color = v[3] or "goldHi", wrap = true, o = 1 }) end
			if v[2] and v[2] ~= "" then row(box, v[2], { color = "text", rich = true, o = 2 }) end
		else row(box, Loc.t(v), { color = "text", rich = true }) end
	end)
end
function Tip.custom(gui, build, o) Tip.bind(gui, function() build(Tip.box(o and o.w)) end) end
function Tip.stack(gui, id) Tip.bind(gui, function() local v = val(id) if v then Fill.stack(Tip.box(290), v) end end) end
function Tip.skill(gui, id, o) Tip.bind(gui, function() local v = val(id) if v then Fill.skill(Tip.box(320), v, val(o)) end end) end
--- Подробности (разброс значений) — при зажатом Alt.
function Tip.detail(): boolean return UserInput:IsKeyDown(Enum.KeyCode.LeftAlt) end
function Tip.item(gui, get)
	Tip.bind(gui, function()
		local item, ref = get()
		if not item then return end
		local worn = ref ~= nil and string.sub(ref, 1, 6) == "equip/"
		local to = if Ctl.State.char and not worn then Tip.slotFor(item) else nil
		local old = to and Ctl.State.char.equip[to]
		Fill.item(Tip.box(), item, { worn = worn, diff = to ~= nil, to = to, detail = Tip.detail() })
		if old and not Ui.compact then Fill.item(Tip.box(nil, 2), old, { worn = true, detail = Tip.detail() }) end
	end)
end
return Tip
