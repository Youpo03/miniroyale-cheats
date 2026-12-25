--!nonstrict
-- Окно «Герой»: снаряжение на кукле, атрибуты и характеристики, рюкзак. Образец оформления для остальных окон.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip, Pack, Doll, Stats = require(UI.Slot), require(UI.Tip), require(UI.Pack), require(UI.Doll), require(UI.Stats)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Sheet = require(S.Game.Sheet)
local Costs = require(S.Game.Costs)
local Text = require(S.Game.Text)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local LEFT, RIGHT = { "helm", "chest", "gloves", "belt", "boots" }, { "amulet", "cloak", "ring1", "ring2", "relic" }

---------------------------------------------------------------- снаряжение
local function flaskPopup(i: string, frame)
	local char = State.char
	local list = {}
	for _, f in Data.list.flasks do
		local own = char.flaskLvl[f.id]
		if own or char.lvl >= f.lvl then
			table.insert(list, { Loc.t(f.name) .. (if own then "  " .. Text.ROMAN[own] else ""), f.icon, function() task.spawn(Ctl.ask, "Flask.set", tonumber(i), f.id) end, if char.flasks[i] and char.flasks[i].id == f.id then "gold" else nil })
		end
	end
	local cur = char.flasks[i]
	if cur then table.insert(list, { L("Empty the slot", "Убрать"), "minus", function() task.spawn(Ctl.ask, "Flask.set", tonumber(i)) end, "ghost" }) end
	Slot.popup(frame, function(box)
		local f = cur and Data.flasks[cur.id]
		Ui.text(box, if f then Loc.t(f.name) else L("Empty flask slot", "Пустая ячейка фляги"), { size = 16, font = "head", color = if f then f.color else "goldHi", o = 1 })
		if f then Ui.text(box, Loc.t(f.desc), { size = 13, wrap = true, o = 2 }) end
		Ui.text(box, L("Flasks refill by fighting: a little from every enemy, fully in town. Fennick the alchemist improves them.", "Фляги наполняются в бою: понемногу с каждого врага, полностью — в городе. Улучшает их алхимик Фенник."), { size = 12, color = "dim", wrap = true, o = 3 })
	end, list)
end
local function drawFlask(parent, w, i: string, n: number, order: number)
	local f = Ui.press(parent, { s = U(0, n, 0, n), o = order })
	Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0c0f17", corner = 5, stroke = { "line", 1 }, z = 0 })
	local ic = Slot.icon(f, nil, { s = U(1, -4, 1, -4), a = "c", z = 2 })
	local tx = Ui.text(f, "", { size = 11, font = "black", edge = "000000", s = U(1, -5, 0, 13), a = "br", p = U(1, -3, 1, -2), x = "r", z = 4 })
	local key = Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName("flask" .. i) or i
	Ui.text(f, key, { size = 10, font = "bold", color = "faint", p = U(0, 4, 0, 2), z = 4 })
	w:on("char/flasks/" .. i, function()
		local q = State.char.flasks[i]
		Slot.setIcon(ic, if q then "flask:" .. q.id else nil)
		local max = q and 3 + ((State.char.flaskLvl[q.id] or 1) - 1) // 3
		tx.Text = if q then `{math.floor(q.ch)}/{max}` else ""
	end)
	f.Activated:Connect(function() flaskPopup(i, f) end)
	Tip.text(f, function()
		local q = State.char.flasks[i]
		local d = q and Data.flasks[q.id]
		return if d then { Loc.t(d.name) .. " " .. Text.ROMAN[State.char.flaskLvl[d.id] or 1], Loc.t(d.desc), d.color } else { L("Empty flask slot", "Пустая ячейка фляги"), L("Press to choose", "Нажми, чтобы выбрать") }
	end)
end
local function drawGear(parent, w, W: number, H: number)
	local small = w.compact
	local n = if small then 44 elseif H < 560 then 48 else 54
	local card = Comp.card(parent, { s = U(0, W, 0, H), o = 1 })
	-- имя, класс, сила
	local top = Ui.frame(card, { s = U(1, -20, 0, if small then 40 else 58), p = U(0, 10, 0, if small then 5 else 9) })
	local name = Ui.text(top, "", { size = if small then 16 else 20, font = "title", color = "goldHi", s = U(1, -90, 0, 24), trunc = true })
	local sub = Ui.text(top, "", { size = 12, color = "dim", s = U(1, -90, 0, 16), p = U(0, 0, 0, if small then 21 else 25), trunc = true, rich = true })
	local pow = Ui.frame(top, { s = U(0, 0, 0, 24), auto = "x", a = "tr", list = "x", gap = 5 })
	Comp.icon(pow, "power", { size = 20, color = "goldHi", o = 1 })
	local powT = Ui.text(pow, "", { size = 18, font = "black", color = "goldHi", o = 2 })
	Tip.text(pow, { L("Power", "Сила героя"), L("A rough measure of gear, tree and skills. Other players see it too.", "Грубая оценка вещей, древа и навыков. Её видят и другие игроки.") })
	local lvlT = Ui.text(top, "", { size = 12, color = "dim", s = U(0, 90, 0, 16), a = "tr", p = U(1, 0, 0, if small then 21 else 25), x = "r" })
	local xp
	if not small then
		xp = Comp.bar(top, { s = U(1, 0, 0, 6), p = U(0, 0, 0, 49), c1 = "d8b0ff", c2 = "8a5ad0" })
		Tip.text(xp.frame, function()
			local need = Balance.xpToNext(State.char.lvl)
			return { Loc.t("xp"), Format.int(State.char.xp) .. " / " .. Format.int(need) }
		end)
	end
	-- кукла
	local y0 = if small then 48 else 74
	local bottom = if small then 58 else 118
	local dh = H - y0 - bottom
	local back = Ui.frame(card, { s = U(1, -n * 2 - 36, 0, dh), p = U(0.5, 0, 0, y0), a = "t", bg = "ffffff", corner = 8 })
	Ui.grad(back, { "2b3450", "141824", "0b0d14" }, 90)
	Ui.stroke(back, "gold", 1, 0.8)
	Ui.frame(back, { s = U(0.72, 0, 0, 16), a = "b", p = U(0.5, 0, 1, -8), bg = "000000", tr = 0.55, corner = 30 })
	-- угол обзора ViewportFrame — по высоте: в узкой рамке отходим дальше, чтобы влезли руки с наплечниками (5 стадов); ступни — на тени
	local far = math.max(if small then 14.5 else 13.2, 5 * dh / (W - n * 2 - 36) / 0.48)
	Doll.new(back, { s = U(1, 0, 1, 0), far = far, high = far * 0.24 - 0.4 })
	-- спрятать шлем и плащ
	local eyes = Ui.frame(back, { s = U(0, 26, 0, 0), auto = "y", a = "tr", p = U(1, -5, 0, 5), list = "y", gap = 4, z = 5 })
	for i, q in { { "hideHelm", "slot_helm", L("Show helmet", "Показывать шлем") }, { "hideCloak", "slot_cloak", L("Show cloak", "Показывать плащ") } } do
		local b
		b = Comp.iconButton(eyes, q[2], { n = 26, kind = "ghost", o = i, tip = q[3] }, function() State.setSetting(q[1], not State.setting(q[1], false)) end)
		w:on("acc/settings/" .. q[1], function() b.Row:FindFirstChildWhichIsA("ImageLabel").ImageTransparency = if State.setting(q[1], false) then 0.7 else 0.1 end)
	end
	-- ячейки
	local step = math.min(n + 8, (dh - n) / 4)
	local pad0 = (dh - n - step * 4) / 2
	for side, list in { LEFT, RIGHT } do
		for i, slot in list do
			Slot.new(card, { ref = "equip/" .. slot, size = n, empty = "slot_" .. (if string.sub(slot, 1, 4) == "ring" then "ring" else slot), hint = Loc.t("slot_" .. slot), p = if side == 1 then U(0, 10, 0, y0 + pad0 + (i - 1) * step) else U(1, -10 - n, 0, y0 + pad0 + (i - 1) * step), accept = function(item, ref)
				if not ref then return false end
				Slot.equip(ref, slot)
				return true
			end })
		end
	end
	local row = Ui.frame(card, { s = U(1, -20, 0, n + (if small then 2 else 6)), p = U(0, 10, 0, H - bottom + (if small then 6 else 8)), list = "x", gap = 6, ay = "c" })
	for i, slot in { "main", "off" } do
		Slot.new(row, { ref = "equip/" .. slot, size = n + (if small then 0 else 6), empty = "slot_" .. slot, hint = Loc.t("slot_" .. slot), o = i, accept = function(item, ref)
			if not ref then return false end
			Slot.equip(ref, slot)
			return true
		end })
	end
	Ui.frame(row, { s = U(0, 4, 0, 1), grow = 1, o = 3 })
	for i = 1, 4 do drawFlask(row, w, tostring(i), n - (if small then 2 else 6), 3 + i) end
	-- комплекты и резонансы
	if not small then
		local st = Ui.frame(card, { s = U(1, -20, 0, 26), p = U(0, 10, 1, -36), list = "x", gap = 6, clip = true })
		w:on("char/equip", function()
			Ui.clear(st)
			local k = 0
			for id, cnt in State.sets() do
				local d = Data.sets[id]
				k += 1
				local t = Comp.tag(st, `{Loc.t(d.name)} {cnt}/{#d.pieces}`, "8fe06a", { o = k })
				Tip.custom(t, function(box)
					Ui.text(box, Loc.t(d.name), { size = 15, font = "head", color = "8fe06a", o = 1 })
					for m = 2, #d.pieces do
						if d.bonus[m] then for j, x in d.bonus[m] do Ui.text(box, `({m}) ` .. Text.stat(x[1], x[2]), { size = 13, wrap = true, color = if cnt >= m then "text" else "faint", o = m * 10 + j }) end end
					end
				end)
			end
			for _, r in Sheet.resonances(State.char.equip) do
				k += 1
				local t = Comp.tag(st, Loc.t(r.name), r.color, { o = 10 + k })
				Tip.custom(t, function(box)
					Ui.text(box, Loc.t(r.name), { size = 15, font = "head", color = r.color, o = 1 })
					Ui.text(box, L("Gem resonance", "Резонанс самоцветов"), { size = 12, color = "dim", o = 2 })
					for j, m in r.mods or {} do Ui.text(box, Text.stat(m[1], m[2]), { size = 13, wrap = true, color = "8fb4ff", o = 2 + j }) end
					if r.desc then Ui.text(box, Loc.t(r.desc), { size = 13, wrap = true, o = 20 }) end
				end)
			end
			if k == 0 then
				local t = Ui.text(st, L("No set or gem resonance yet", "Пока нет ни комплекта, ни резонанса камней"), { size = 12, color = "faint" })
				Tip.text(t, { L("Resonance", "Резонанс"), L("Several gems of the right kinds on all your items together wake a resonance. Recipes are in the Codex.", "Несколько самоцветов нужных видов на всех вещах вместе пробуждают резонанс. Рецепты — в Летописи.") })
			end
		end)
	end
	w:on("char", function()
		local c = State.char
		local cl, asc = Data.classes[c.class], c.asc and Data.ascendancies[c.asc]
		name.Text = c.name
		sub.Text = Theme.rich(Loc.t(cl.name), cl.color, true) .. (if asc then "  ·  " .. Theme.rich(Loc.t(asc.name), asc.color, true) else "") .. (if State.guild then "  ·  &lt;" .. Theme.esc(State.guild.tag) .. "&gt;" else "")
		lvlT.Text = Loc.f("lvl_n", c.lvl)
		powT.Text = Format.int(Sheet.power(c))
		if xp then xp.set(c.xp / math.max(1, Balance.xpToNext(c.lvl))) end
	end)
	return card
end

---------------------------------------------------------------- атрибуты и характеристики
local ATTR = {
	{ "str", "e8785a", "Life, melee damage", "Здоровье, урон ближнего боя" }, { "dex", "8fd06a", "Evasion, projectile damage, attack speed", "Уклонение, урон снарядов, скорость атаки" },
	{ "int", "6fa0ff", "Mana, barrier, spell damage, cast speed", "Мана, барьер, урон чар, скорость чар" }, { "vit", "f0b0a0", "A lot of Life", "Много здоровья" },
}
local function drawStats(parent, w, W: number, H: number)
	local card = Comp.card(parent, { s = U(0, W, 0, H), o = 2, pad = { 10, 8 } })
	local head, ht = Comp.head(card, L("Attributes", "Атрибуты"), { size = 15, s = U(1, 0, 0, 22) })
	local rows = Ui.frame(card, { s = U(1, 0, 0, 4 * 27), p = U(0, 0, 0, 27), list = "y", gap = 1 })
	local wait, sent = {}, 0
	local labels, plus = {}, {}
	local function left(): number
		local n = State.char.attrPts
		for _, k in wait do n -= k end
		return n
	end
	local function show()
		local sh = State.sheet()
		local free = left()
		for _, a in ATTR do
			local k = wait[a[1]] or 0
			labels[a[1]].Text = Format.int(sh[a[1]] + k)
			labels[a[1]].TextColor3 = if k > 0 then Theme.good else Theme.text
			plus[a[1]].Visible = free > 0 or k > 0
			Comp.enable(plus[a[1]], free > 0)
		end
		ht.Text = L("Attributes", "Атрибуты") .. (if free > 0 then `  +{free}` else "")
		ht.TextColor3 = if free > 0 then Theme.good else Theme.goldHi
	end
	local function push(stat: string, n: number)
		n = math.min(n, left())
		if n <= 0 then return end
		wait[stat] = (wait[stat] or 0) + n
		show()
		sent += 1
		local my = sent
		-- несколько быстрых нажатий уходят одним запросом
		task.delay(0.35, function()
			if my ~= sent then return end
			local q = wait
			wait = {}
			for st, k in q do Ctl.ask("Char.attr", st, k) end
			if labels[stat].Parent then show() end
		end)
	end
	for i, a in ATTR do
		local r = Ui.frame(rows, { s = U(1, 0, 0, 26), o = i })
		Comp.icon(r, a[1], { size = 20, color = a[2], p = U(0, 2, 0.5, 0), a = V2(0, 0.5) })
		Ui.text(r, Loc.t(a[1]), { size = 14, s = U(1, -100, 1, 0), p = U(0, 30, 0, 0) })
		labels[a[1]] = Ui.text(r, "", { size = 15, font = "black", s = U(0, 60, 1, 0), a = "tr", p = U(1, -32, 0, 0), x = "r" })
		local b = Comp.iconButton(r, "plus", { n = 24, kind = "green", a = "r", p = U(1, 0, 0.5, 0) }, function() push(a[1], 1) end)
		b.MouseButton2Click:Connect(function() push(a[1], 10) end)
		plus[a[1]] = b
		Tip.custom(r, function(box)
			Stats.tip(box, { Loc.t(a[1]), nil, a[2], { a[1], "attr_all", a[1] .. "_inc" }, L("Gives: ", "Даёт: ") .. L(a[3], a[4]) .. "." .. (if left() > 0 then L("\nRight click on the plus: 10 points at once.", "\nПравая кнопка на плюсе — сразу 10 очков.") else "") })
		end)
	end
	local reset = Comp.iconButton(head, "undo", { n = 22, kind = "ghost", o = 9 }, function()
		local cost = Costs.attr(State.char.lvl)
		Comp.confirm(L("Reset attributes?", "Сбросить атрибуты?"), L("All spent points come back.", "Все потраченные очки вернутся."), { yes = L("Reset", "Сбросить"), build = function(b) Comp.cost(b, { gold = cost }, { o = 2 }) end }, function() task.spawn(Ctl.ask, "Char.respecAttr") end)
	end)
	Tip.text(reset, L("Reset attributes", "Сбросить атрибуты"))
	local y = 27 + 4 * 27 + 4
	local kind = w.mem.stats or "attack"
	local area = Comp.scroll(card, { s = U(1, 4, 1, -y - 38), p = U(0, 0, 0, y + 38), gap = 0, pad = 0 })
	local function list()
		if not area.Parent then return end
		local at = area.CanvasPosition
		Ui.clear(area)
		for i, r in Stats.rows(kind, State.sheet()) do
			local f
			if r[2] then f = Comp.stat(area, r[1], r[2], { color = r[3], o = i, s = U(1, 0, 0, 21) })
			else f = Ui.text(area, r[1], { size = 12, color = r[3], wrap = true, o = i, pad = { 0, 2 } }) end
			f.Active = true
			Tip.custom(f, function(box) Stats.tip(box, r) end, { w = 300 })
		end
		area.CanvasPosition = at
	end
	local tb = Comp.tabs(card, { { "attack", L("Attack", "Атака") }, { "defence", L("Defence", "Защита") }, { "other", L("Other", "Прочее") } }, { p = U(0, 0, 0, y), s = U(1, 0, 0, 32), size = 13, gap = 2 }, function(id)
		kind = id
		w.mem.stats = id
		list()
	end)
	tb.select(kind, true)
	local due = false
	local function all()
		if due then return end
		due = true
		task.defer(function()
			due = false
			if card.Parent then
				show()
				list()
			end
		end)
	end
	for _, p in { "char/equip", "char/attr", "char/attrPts", "char/lvl", "char/passive", "char/jewels", "char/ascNodes", "char/bar", "char/skills", "acc/pet", "acc/pets" } do w:on(p, all) end
	return card
end

---------------------------------------------------------------- рюкзак
--- Что попадёт в разбор: не на замке, не уникальное и не из комплекта, не выше выбранной редкости.
local function junk(max: number): { string }
	local list = {}
	for i = 1, Balance.INV_SIZE do
		local it = State.char.inv[tostring(i)]
		if it and it.r <= max and not it.lk and not it.u and not it.st then table.insert(list, "inv/" .. i) end
	end
	return list
end
local function filterModal()
	Comp.modal(L("Loot rules", "Правила добычи"), { w = 480 }, function(body)
		local function row(order: number, name: string, about: string, make)
			local r = Ui.frame(body, { s = U(1, 0, 0, 0), auto = "y", o = order, min = V2(0, 44) })
			local t = Ui.frame(r, { s = U(1, -200, 0, 0), auto = "y", list = "y", gap = 2 })
			Ui.text(t, name, { size = 14, font = "bold", o = 1 })
			Ui.text(t, about, { size = 12, color = "dim", wrap = true, o = 2 })
			make(r)
		end
		local rar = { { 0, L("Off", "Выключено") } }
		for i = 1, 4 do table.insert(rar, { i, Loc.t(Balance.RARITY[i].name) }) end
		row(1, L("Salvage on pickup", "Разбирать при подборе"), L("Items up to this rarity turn into materials at once.", "Вещи до этой редкости сразу становятся материалами."), function(r) Comp.pick(r, rar, State.setting("autoSalvage", 0), { a = "r", s = U(0, 180, 0, 32) }, function(v) State.setSetting("autoSalvage", v) end) end)
		local low = {}
		for i = 1, 5 do table.insert(low, { i, Loc.t(Balance.RARITY[i].name) }) end
		row(2, L("Pick up from", "Подбирать начиная с"), L("Weaker items stay on the ground.", "Вещи слабее остаются лежать."), function(r) Comp.pick(r, low, State.setting("lootMin", 1), { a = "r", s = U(0, 180, 0, 32) }, function(v) State.setSetting("lootMin", v) end) end)
		row(3, L("Pick up items automatically", "Подбирать вещи самому"), L("Materials and gold are always collected.", "Материалы и золото собираются всегда."), function(r) Comp.toggle(r, State.setting("autoLoot", true), { a = "r" }, function(v) State.setSetting("autoLoot", v) end) end)
	end)
end
local function drawBag(parent, w, W: number, H: number, n: number)
	local small = w.compact
	local card = Comp.card(parent, { s = U(0, W, 0, H), o = 3, pad = { 8, if small then 5 else 8 } })
	Pack.new(card, { w = w, size = n, cols = 8, search = not small, tab = w.arg and w.arg.pack })
	local foot = Ui.frame(card, { s = U(1, 0, 0, if small then 34 else 78), a = "bl", list = "y", gap = 8, ay = "b" })
	local line = Ui.frame(foot, { s = U(1, 0, 0, 34), o = 2, list = "x", gap = 7 })
	local gold = Ui.frame(line, { s = U(0, 0, 1, 0), auto = "x", o = 1, list = "x", gap = 5 })
	Comp.icon(gold, "gold", { size = 19, color = "ffd35a", o = 1 })
	local gt = Ui.text(gold, "", { size = 16, font = "black", color = "goldHi", o = 2 })
	local used = Ui.text(line, "", { size = 13, color = "dim", o = 2 })
	Ui.frame(line, { s = U(0, 2, 0, 1), grow = 1, o = 3 })
	local lost = Comp.button(line, "", { icon = "warn", kind = "red", o = 4, h = 32, size = 12, icolor = "ffe0a0" }, function() Ctl.Toast.show(L("Griznak the storekeeper in Lasthearth keeps lost items", "Потерянные вещи хранит кладовщик Гризнак в Последнем Очаге"), { icon = "stash" }) end)
	Comp.iconButton(line, "filter", { n = 32, o = 5, tip = L("Loot rules", "Правила добычи") }, filterModal)
	Comp.iconButton(line, "sort", { n = 32, o = 6, tip = L("Sort", "Разложить по порядку") }, function() task.spawn(Ctl.ask, "Inv.sort") end)
	local max = w.mem.junk or 1
	local go
	local function count()
		local k = #junk(max)
		Comp.label(go, (if small then "" else L("Salvage", "Разобрать") .. ": ") .. k)
		Comp.enable(go, k > 0)
	end
	local rar = {}
	for i = 1, 4 do table.insert(rar, { i, Loc.t(Balance.RARITY[i].name) }) end
	local box = if small then line else Ui.frame(foot, { s = U(1, 0, 0, 34), o = 1, list = "x", gap = 7 })
	if not small then
		Ui.text(box, L("Up to rarity", "До редкости"), { size = 13, color = "dim", o = 1 })
	end
	Comp.pick(box, rar, max, { s = if small then U(0, 124, 0, 32) else U(0, 60, 0, 32), o = 7, grow = if small then nil else 1 }, function(v)
		max = v
		w.mem.junk = v
		count()
	end)
	go = Comp.button(box, "0", { icon = "salvage", kind = "red", o = 8, h = 32, s = if small then U(0, 66, 0, 32) else U(0, 150, 0, 32), size = 13 }, function() Slot.salvage(junk(max)) end)
	Tip.text(go, L("Turns unlocked items of this rarity and below into materials. Uniques and set pieces are not touched.", "Разбирает на материалы вещи этой редкости и ниже. Уникальные, комплектные и закрытые на замок не трогает."))
	w:on("char/gold", function() gt.Text = Format.int(State.gold()) end)
	w:on("char/inv", function()
		local k = 0
		for _ in State.char.inv do k += 1 end
		used.Text = `{k}/{Balance.INV_SIZE}`
		used.TextColor3 = if k >= Balance.INV_SIZE then Theme.bad elseif k >= Balance.INV_SIZE - 6 then Theme.warn else Theme.dim
		count()
	end)
	w:on("acc/lost", function()
		local k = 0
		for _ in State.acc.lost do k += 1 end
		lost.Visible = k > 0
		Comp.label(lost, L("Lost: ", "Потеряно: ") .. k)
	end)
	return card
end

return {
	id = "bag", title = { en = "Hero", ru = "Герой" }, icon = "hero", w = 1240, h = 684,
	build = function(w)
		local W, H = w.size.X, w.size.Y
		if w.compact then
			local n = math.clamp(math.floor((H - 34 - 46 - 10 - 25) / 6), 40, 50)
			local packW = n * 8 + 35 + 16
			local left = Ui.frame(w.body, { s = U(0, W - packW - 8, 1, 0) })
			w:tabs({ { "gear", L("Gear", "Снаряжение"), "equip" }, { "stats", L("Stats", "Характеристики"), "stats" } }, function(id)
				Ui.clear(left)
				if id == "gear" then drawGear(left, w, W - packW - 8, H) else drawStats(left, w, W - packW - 8, H) end
			end)
			drawBag(w.body, w, packW, H, n).Position = U(1, -packW, 0, 0)
			return
		end
		local row = Ui.frame(w.body, { s = U(1, 0, 1, 0), list = "x", gap = 10, ay = "t" })
		local n = if W >= 1180 then 52 else 45
		local packW = n * 8 + 35 + 16
		local statW = if W >= 1180 then 320 else 286
		drawGear(row, w, W - packW - statW - 20, H)
		drawStats(row, w, statW, H)
		drawBag(row, w, packW, H, n)
	end,
}
