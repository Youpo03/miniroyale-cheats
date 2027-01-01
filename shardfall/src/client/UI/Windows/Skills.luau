--!nonstrict
-- Окно «Умения»: список по видам, выбранное умение с числами, гнёзда рун, обучение у Орсина и панель из шести ячеек.
-- Доводы: slot = ячейка (выбрать, что поставить), rune = стопка (выбрать умение для руны), book = фолиант (кому отдать опыт), skill = id, npc
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Slot, Tip, Pack = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Slot), require(UI.Tip), require(UI.Pack)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Util = require(S.Core.Util)
local Items = require(S.Game.Items)
local Costs = require(S.Game.Costs)
local Text = require(S.Game.Text)
local SkillCalc = require(S.Game.SkillCalc)
local Quests = require(S.Game.Quests)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local OPENS = { 1, 4, 8, 12, 16 } -- с какого уровня умения открываются гнёзда рун
local FILTER = {
	all = { "All", "Все" }, attack = { "Attacks", "Атаки", { attack = true } }, spell = { "Spells", "Чары", { spell = true } },
	ally = { "Allies", "Союзники", { minion = true, totem = true, trap = true } }, buff = { "Support", "Помощь", { buff = true, aura = true, curse = true, heal = true, guard = true, move = true } },
}
local function near(service: string): boolean
	local P = Ctl.Hero and Ctl.Hero.pos and Ctl.Hero.pos()
	if not P then return false end
	for _, n in Data.list.npcs do
		if n.services and table.find(n.services, service) then
			local x, z = Quests.npcPos(n.id)
			if x and (x - P.X) ^ 2 + (z - P.Z) ^ 2 < 26 ^ 2 then return true end
		end
	end
	return false
end
local function keyName(i: number): string
	return Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName(if i == 6 then "ult" else "skill" .. i) or tostring(i)
end
--- Плитка умения: значок на подложке его цвета.
local function badge(parent, sk, n: number, o)
	o = o or {}
	local f = Ui.frame(parent, { s = U(0, n, 0, n), p = o.p, a = o.a, o = o.o, z = o.z, bg = "ffffff", corner = math.floor(n * 0.16), stroke = { if o.dim then "line" else sk.color, 1.5, if o.dim then 0.3 else 0.25 } })
	Ui.grad(f, if o.dim then { "1c2232", "10131c" } else { Theme.shade(Theme.color(sk.color), -0.55), Theme.shade(Theme.color(sk.color), -0.84) }, 90)
	local ic = Comp.icon(f, sk.icon, { size = math.floor(n * 0.72), color = Theme.shade(Theme.color(sk.color), 0.25), a = "c", z = 2 })
	if o.dim then ic.ImageTransparency = 0.55 end
	return f
end

local function build(w, arg)
	local small = w.compact
	local W, H = w.size.X, w.size.Y
	local LW = if small then math.floor(W * 0.36) else 452
	local DW = W - LW - (if small then 8 else 14)
	local sel, mode, text, filter, slotSel = nil, nil, "", w.mem.filter or "all", nil
	local drawList, drawDetail, drawBar

	-- действия: одно за раз
	local busy = false
	local function act(name: string, ...)
		if busy then return end
		busy = true
		local a = table.pack(...)
		local after = a[a.n]
		a.n -= 1
		task.spawn(function()
			local ok, r = Ctl.ask(name, table.unpack(a, 1, a.n))
			busy = false
			if ok and after then after(r) end
		end)
	end
	local function show(id: string)
		sel, slotSel = id, nil
		w.mem.skill = id
		drawList()
		drawDetail()
		drawBar()
	end
	local function done()
		mode = nil
		drawList()
		drawBar()
	end
	local function put(slot: number, id: string?)
		act("Skill.bar", slot, id, function()
			if Ctl.Audio then Ctl.Audio.ui(if id then "equip_cloth" else "item_drop") end
			if mode and mode.slot then done() end
		end)
	end
	local function free(id: string): number?
		local own = State.char.skills[id]
		for i = 1, SkillCalc.runeSlots(own.lvl) do if not own.runes[tostring(i)] then return i end end
		return nil
	end
	local function fits(id: string, stack: string): boolean
		local r = Items.parseRune(stack)
		if not r or not SkillCalc.runeFits(r, Data.skills[id]) then return false end
		for _, x in State.char.skills[id].runes do
			local q = Items.parseRune(x)
			if q and q.id == r.id then return false end
		end
		return true
	end
	local function rune(id: string, slot: number, stack: string?)
		act("Skill.rune", id, slot, stack, function()
			if Ctl.Audio then Ctl.Audio.ui(if stack then "gem_in" else "item_drop") end
			slotSel = nil
			if mode and mode.rune then done() end
		end)
	end
	--- Щелчок по умению в списке: обычный выбор или завершение действия, с которым окно открыли.
	local function click(id: string)
		local sk, own = Data.skills[id], State.char.skills[id]
		if mode and own then
			if mode.slot then
				if (sk.ult == true) ~= (mode.slot == 6) then
					Ctl.Toast.show(if mode.slot == 6 then L("This cell is for the ultimate skill", "Эта ячейка — для высшего умения") else L("The ultimate skill has its own cell", "У высшего умения своя ячейка"), { color = "warn" })
				else put(mode.slot, id) end
			elseif mode.rune then
				if not fits(id, mode.rune) then Ctl.Toast.show(L("This rune does not suit the skill", "Эта руна не подходит умению"), { color = "warn" })
				else
					local i = free(id)
					if i then rune(id, i, mode.rune) else Ctl.Toast.show(L("No free socket: choose which rune to replace", "Свободных гнёзд нет: выбери, какую руну заменить"), { color = "warn" }) end
				end
			elseif mode.book then
				local book = mode.book
				Comp.confirm(L("Tome of Insight", "Фолиант прозрения"), L("Give the experience to this skill?", "Отдать опыт этому умению?") .. "\n" .. Loc.t(sk.name), { yes = L("Give", "Отдать") }, function(yes)
					if yes then act("Inv.use", book, id, function()
						if Ctl.Audio then Ctl.Audio.ui("level") end
						if State.have(book) < 1 then done() end
					end) end
				end)
			end
		end
		show(id)
	end

	---------------------------------------------------------------- список
	local left = Ui.frame(w.body, { s = U(0, LW, 1, 0) })
	local top = Ui.frame(left, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6 })
	local banner = Ui.frame(top, { s = U(1, 0, 0, 0), auto = "y", o = 1, vis = false })
	if not small then
		Comp.input(top, { hint = L("Search by name or kind", "Поиск по имени или виду"), icon = "search", s = U(1, 0, 0, 34), o = 2, live = true, max = 24 }, function(t)
			text = Util.lower(t)
			drawList()
		end)
	end
	local list = {}
	for _, k in { "all", "attack", "spell", "ally", "buff" } do table.insert(list, { k, L(FILTER[k][1], FILTER[k][2]) }) end
	local tb = Comp.tabs(top, list, { s = U(1, 0, 0, if small then 28 else 32), o = 3, size = if small then 11 else 13, gap = 2 }, function(id)
		filter = id
		w.mem.filter = id
		if drawList then drawList() end
	end)
	local hold = Ui.frame(left, { s = U(1, 0, 1, 0) })
	local function match(sk): boolean
		if filter ~= "all" then
			local any = false
			for _, t in sk.tags do if FILTER[filter][3][t] then any = true end end
			if not any then return false end
		end
		return text == "" or string.find(Util.lower(Loc.t(sk.name) .. " " .. Text.tags(sk)), text, 1, true) ~= nil
	end
	local sc, at
	function drawList()
		local ch = State.char
		if sc then at = sc.CanvasPosition end
		Ui.clear(hold)
		Ui.clear(banner)
		banner.Visible = mode ~= nil
		local hh = (if small then 28 else 78) + (if mode then (if small then 50 else 62) else 0)
		hold.Size, hold.Position = U(1, 0, 1, -hh), U(0, 0, 0, hh)
		if mode then
			local f = Ui.frame(banner, { s = U(1, 0, 0, if small then 44 else 54), bg = "3a2c12", tr = 0.1, corner = 7, stroke = { "gold", 1, 0.2 } })
			if mode.slot then Ui.text(f, `{L("Choose a skill for cell", "Выбери умение для ячейки")} {keyName(mode.slot)}`, { size = if small then 12 else 14, font = "bold", color = "goldHi", s = U(1, -50, 1, 0), p = U(0, 12, 0, 0), y = "c", wrap = true })
			else
				local id = mode.rune or mode.book
				Slot.icon(f, id, { s = U(0, if small then 38 else 48, 0, if small then 38 else 48), a = "l", p = U(0, 6, 0.5, 0), z = 2 })
				Ui.text(f, if mode.rune then L("Choose a skill for the rune", "Выбери умение для руны") else L("Who will read the tome?", "Какому умению отдать опыт?"), { size = if small then 12 else 14, font = "bold", color = "goldHi", s = U(1, -106, 1, 0), p = U(0, 62, 0, 0), y = "c", wrap = true })
			end
			Comp.iconButton(f, "cross", { n = 28, kind = "ghost", a = "r", p = U(1, -8, 0.5, 0), z = 3 }, done)
		end
		local groups = { { L("Known", "Изучены"), {} }, { L("Can be learned", "Можно выучить"), {} }, { L("Later", "Откроются позже"), {} } }
		for _, sk in Data.list.skills do
			if sk.hid or not match(sk) then continue end
			local own = ch.skills[sk.id]
			local cost, lvl = Costs.lesson(ch, sk)
			table.insert(groups[if own then 1 elseif ch.lvl >= lvl then 2 else 3][2], { sk, lvl, cost })
		end
		sc = Comp.scroll(hold, { gap = if small then 5 else 8, pad = { 2, 2, 8, 6 } })
		local cols = if small then 2 else 3
		local tw = math.floor((LW - (if small then 22 else 26) - (cols - 1) * 6) / cols)
		local th = if small then 42 else 52
		local any = false
		for gi, g in groups do
			if #g[2] == 0 then continue end
			any = true
			table.sort(g[2], function(a, b)
				if (a[1].ult == true) ~= (b[1].ult == true) then return b[1].ult == true end
				if a[2] ~= b[2] then return a[2] < b[2] end
				return a[1].id < b[1].id
			end)
			Comp.head(sc, `{g[1]}  {#g[2]}`, { x = "l", size = 13, o = gi * 2 })
			local gr = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { tw, th, 6 }, o = gi * 2 + 1 })
			for i, q in g[2] do
				local sk = q[1]
				local own = ch.skills[sk.id]
				local bad = mode and (not own or mode.rune and not fits(sk.id, mode.rune) or mode.slot and (sk.ult == true) ~= (mode.slot == 6) or mode.book and own.lvl >= Balance.SKILL_MAX)
				local f = Ui.press(gr, { name = sk.id, o = i, sound = "tab" }, function() click(sk.id) end)
				local bg = Comp.card(f, { name = "Bg", s = U(1, 0, 1, 0), on = sel == sk.id })
				local n = th - 10
				badge(f, sk, n, { a = "l", p = U(0, 5, 0.5, 0), z = 2, dim = gi ~= 1 })
				local tx = Ui.frame(f, { s = U(1, -n - 14, 1, 0), p = U(0, n + 10, 0, 0), list = "y", ay = "c", gap = 1, z = 2 })
				Ui.text(tx, Loc.t(sk.name), { size = if small then 11 else 13, font = "bold", color = if gi == 1 then "text" else "dim", s = U(1, 0, 0, 0), auto = "y", wrap = true, line = 0.92, o = 1 })
				local on
				for k, x in ch.bar do if x == sk.id then on = tonumber(k) end end
				Ui.text(tx, if own then L("lvl ", "ур. ") .. own.lvl .. (if not on then "" elseif Ui.touch then L(" · ready", " · на панели") else " · " .. keyName(on)) elseif gi == 2 then L("teachable", "есть учитель") else L("from level ", "с уровня ") .. q[2], { size = if small then 10 else 11, color = if own then (if on then "good" else "goldHi") elseif gi == 2 then "8ab8ff" else "faint", o = 2, s = U(1, 0, 0, 12), trunc = true })
				if bad then
					for _, d in f:GetDescendants() do
						if d:IsA("TextLabel") then d.TextTransparency = 0.6 elseif d:IsA("ImageLabel") then d.ImageTransparency = math.max(d.ImageTransparency, 0.6) end
					end
				end
				Comp.lively(f, bg)
				if not Ui.touch then Tip.skill(f, sk.id) end
			end
		end
		if not any then Comp.empty(sc, "search", L("Nothing like that", "Ничего похожего нет")) end
		if at then sc.CanvasPosition = at end
	end

	---------------------------------------------------------------- выбранное умение
	local barH = if small then 58 else 104
	local right = Comp.panel(w.body, { s = U(0, DW, 1, -barH - (if small then 6 else 10)), a = "tr", p = U(1, 0, 0, 0), gems = false, shadow = false })
	local inner = Ui.frame(right, { s = U(1, -16, 1, -12), a = "c", z = 3 })
	local function numbers(box, id: string)
		local own = State.char.skills[id]
		local c = State.calc(id, if own then nil else 1)
		local nxt = {}
		if own and own.lvl < Balance.SKILL_MAX then for i, q in Text.skill(State.calc(id, own.lvl + 1)) do nxt[q[1]] = q[2] end end
		for i, q in Text.skill(c) do
			if not q[2] then
				Ui.text(box, q[1], { size = 14, color = q[3] or "text", wrap = true, o = 10 + i })
				continue
			end
			local f = Ui.frame(box, { s = U(1, 0, 0, if small then 17 else 21), o = 10 + i })
			Ui.text(f, q[1], { size = if small then 12 else 14, color = "dim", s = U(0.56, 0, 1, 0), trunc = true })
			local r = Ui.frame(f, { s = U(0.6, 0, 1, 0), a = "tr", p = U(1, 0, 0, 0), list = "x", gap = 6, ax = "r" })
			Ui.text(r, q[2], { size = if small then 12 else 14, font = "bold", color = q[3] or "text", o = 1 })
			local nx = nxt[q[1]]
			if nx and nx ~= q[2] then
				Comp.icon(r, "chev_right", { size = 11, color = "faint", o = 2 })
				Ui.text(r, (string.gsub(nx, "^≈ ", "")), { size = if small then 11 else 13, color = "good", o = 3 })
			end
		end
		if next(nxt) then Ui.text(box, L("In green: on the next skill level", "Зелёным — на следующем уровне умения"), { size = 12, font = "lore", color = "faint", o = 80 }) end
		local ok, why = SkillCalc.usable(State.sheet(), Data.skills[id])
		if not ok then Ui.text(box, Loc.t(why), { size = 13, font = "bold", color = "bad", wrap = true, o = 9 }) end
	end
	local function runeBox(box, id: string)
		local own = State.char.skills[id]
		local open = SkillCalc.runeSlots(own.lvl)
		local n = if small then 40 else 54
		Comp.head(box, L("Support runes", "Руны поддержки"), { x = "l", size = 14, o = 1 })
		local row = Ui.frame(box, { s = U(1, 0, 0, n + (if small then 2 else 4)), list = "x", gap = if small then 6 else 9, ay = "c", o = 2 })
		for i = 1, 5 do
			local stack = own.runes[tostring(i)]
			if i > open then
				local f = Ui.frame(row, { s = U(0, n, 0, n), bg = "0c0f17", corner = 6, stroke = { "line", 1, 0.5 }, o = i, active = true })
				Comp.icon(f, "lock", { size = 16, color = "faint", a = "c", p = U(0.5, 0, 0.5, -6) })
				Ui.text(f, L("lvl ", "ур. ") .. OPENS[i], { size = 10, exact = true, color = "faint", a = "b", p = U(0.5, 0, 1, -4), x = "c" })
				Tip.text(f, { L("Closed socket", "Закрытое гнездо"), L("Opens when the skill reaches level ", "Откроется, когда умение дорастёт до уровня ") .. OPENS[i] })
			elseif stack then
				local f
				f = Slot.stack(row, stack, nil, { size = n, o = i, s = U(0, n, 0, n), on = slotSel == i, click = function()
					Slot.popup(f, function(b) Tip.fill.stack(b, stack) end, {
						{ L("Replace", "Заменить"), "runes", function()
							slotSel = i
							drawDetail()
						end, "gold" },
						{ L("Take out", "Вынуть"), "minus", function() rune(id, i, nil) end },
					})
				end })
			else
				local f = Ui.press(row, { s = U(0, n, 0, n), o = i, sound = "tab" }, function()
					slotSel = if slotSel == i then nil else i
					drawDetail()
				end)
				local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0c0f17", corner = 6, stroke = { if slotSel == i then "goldHi" else "goldDim", if slotSel == i then 2 else 1, 0.1 }, z = 0 })
				Comp.icon(f, "plus", { size = math.floor(n * 0.36), color = if slotSel == i then "goldHi" else "dim", a = "c", z = 2 })
				Comp.lively(f, bg)
				Tip.text(f, { L("Empty socket", "Пустое гнездо"), L("Choose a rune below", "Выбери руну ниже") })
			end
		end
		-- что дают вставленные
		local k = 0
		for i = 1, open do
			local r, t = Items.parseRune(own.runes[tostring(i)] or "")
			if r and not small then
				k += 1
				Ui.text(box, `{Loc.t(r.name)} {Text.ROMAN[t]}: {table.concat(Text.rune(r, t), ", ")}`, { size = 12, color = Theme.shade(Theme.color(r.color), 0.25), wrap = true, o = 2 + k })
			end
		end
		-- подходящие руны из сумки
		local bag = {}
		for _, g in Pack.stacks("runes", function(x) return fits(id, x) end) do for _, q in g[2] do table.insert(bag, q) end end
		Ui.text(box, if #bag > 0 then L("From your bag, press to insert", "Из сумки: нажми, чтобы вставить") else L("No suitable runes in the bag. They drop from elites and bosses, and Orsin sells them.", "Подходящих рун в сумке нет. Их роняют чемпионы и боссы, продаёт Орсин."), { size = 12, color = "dim", wrap = true, o = 10 })
		if #bag > 0 then
			local m = if small then 38 else 46
			local gr = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", grid = { m, m, 6 }, o = 11 })
			for i, q in bag do
				local f
				f = Slot.stack(gr, q.id, q.n, { size = m, o = i, s = U(0, m, 0, m), on = mode and mode.rune == q.id, click = function()
					local to = slotSel or free(id)
					local acts = {}
					if to then table.insert(acts, { L("Insert", "Вставить"), "runes", function() rune(id, to, q.id) end, "gold" })
					else table.insert(acts, { L("All sockets are full", "Все гнёзда заняты"), "lock", function() end, "ghost" }) end
					table.insert(acts, { L("Grind to dust", "Растереть в пыль"), "salvage", function()
						local _, t = Items.parseRune(q.id)
						Comp.amount(L("Grind to dust", "Растереть в пыль"), `{(Text.stack(q.id))}\n{L("Rune dust for each", "Рунной пыли за каждую")}: {Costs.dust(t)}`, q.n, function(x) act("Craft.runeGrind", q.id, x, function()
							if Ctl.Audio then Ctl.Audio.ui("up_break") end
						end) end)
					end })
					Slot.popup(f, function(b) Tip.fill.stack(b, q.id) end, acts)
				end })
			end
		end
		Comp.button(box, L("Join runes", "Объединить руны"), { kind = "ghost", icon = "runes", size = 13, h = 28, o = 12 }, function() Ctl.Win.open("craft", { tab = "runes", npc = arg and arg.npc }) end)
	end
	local function learnBox(box, id: string)
		local ch, sk = State.char, Data.skills[id]
		local cost, lvl = Costs.lesson(ch, sk)
		local native = sk.cls and table.find(sk.cls, ch.class)
		Comp.head(box, L("How to learn", "Как выучить"), { x = "l", size = 14, o = 1 })
		if native then
			Ui.text(box, `{L("Your class learns this skill by itself at level", "Твой класс освоит это умение сам на уровне")} {lvl}.`, { size = 14, wrap = true, o = 2 })
			Ui.text(box, `{L("Now", "Сейчас")}: {ch.lvl}`, { size = 13, color = "dim", o = 3 })
			return
		end
		Ui.text(box, L("Archivist Orsin teaches skills of any class in Lasthearth.", "Архивариус Орсин в Последнем Очаге учит умениям любого класса."), { size = 14, wrap = true, o = 2 })
		Comp.cost(box, { gold = cost }, { o = 3 })
		if ch.lvl < lvl then
			Ui.text(box, Loc.f("req_lvl", lvl), { size = 14, font = "bold", color = "bad", o = 4 })
			return
		end
		if near("skills") then
			Comp.button(box, L("Learn", "Выучить"), { s = U(1, 0, 0, if small then 36 else 42), kind = "gold", icon = "skills", size = 15, o = 5 }, function()
				act("Skill.learn", id, function()
					if Ctl.Audio then Ctl.Audio.ui("keynode") end
					Ctl.Toast.show(`{L("New skill", "Новое умение")}: {Loc.t(sk.name)}`, { color = sk.color, icon = sk.icon })
					show(id)
				end)
			end)
		else
			Comp.button(box, L("Show Orsin on the map", "Показать Орсина на карте"), { s = U(1, 0, 0, if small then 34 else 38), icon = "pin", size = 14, o = 5 }, function()
				local x, z = Quests.npcPos("orsin")
				if x and Ctl.Guide then
					Ctl.Guide.pin(x, z, Loc.t(Data.npcs.orsin.name))
					Ctl.Win.open("map", { x = x, z = z })
				end
			end)
		end
	end
	local scr, sat
	function drawDetail()
		if scr then sat = scr.CanvasPosition end
		scr = nil
		Ui.clear(inner)
		if not sel then return Comp.empty(inner, "skills", L("Choose a skill", "Выбери умение")) end
		local sk, own = Data.skills[sel], State.char.skills[sel]
		local hh = if small then 46 else 84
		local head = Ui.frame(inner, { s = U(1, 0, 0, hh) })
		local glow = Ui.frame(head, { s = U(1, 0, 1, 0), bg = sk.color, tr = 0.84, corner = 7 })
		Ui.grad(glow, nil, 0, { 0, 0.5, 1 })
		local n = hh - (if small then 8 else 14)
		badge(head, sk, n, { a = "l", p = U(0, if small then 4 else 7, 0.5, 0), z = 2, dim = not own })
		local tx = Ui.frame(head, { s = U(1, -n - (if small then 130 else 210), 1, 0), p = U(0, n + (if small then 12 else 20), 0, 0), list = "y", ay = "c", gap = 2, z = 2 })
		Ui.text(tx, Loc.t(sk.name), { size = if small then 16 else 23, font = "title", color = Theme.shade(Theme.color(sk.color), 0.4), s = U(1, 0, 0, if small then 18 else 28), trunc = true, o = 1 })
		Ui.text(tx, Text.tags(sk), { size = 12, color = "dim", s = U(1, 0, 0, 15), trunc = true, o = 2 })
		if own then
			local need = Balance.skillXp(own.lvl)
			local max = own.lvl >= Balance.SKILL_MAX
			local lv = Ui.frame(head, { s = U(0, if small then 110 else 176, 1, 0), a = "tr", p = U(1, -8, 0, 0), list = "y", ay = "c", gap = if small then 3 else 6, ax = "r", z = 2 })
			local eff = SkillCalc.level(State.sheet(), sk, own.lvl)
			Ui.text(lv, `{L("Level", "Уровень")} {own.lvl}` .. (if eff > own.lvl then ` +{eff - own.lvl}` else ""), { size = if small then 14 else 18, font = "head", color = "goldHi", o = 1 })
			local b = Comp.bar(lv, { s = U(1, 0, 0, if small then 5 else 7), o = 2, c1 = "ffe09a", c2 = "c08a3a" })
			b.set(if max then 1 else (own.xp or 0) / need, nil, true)
			if not small then Ui.text(lv, if max then L("Mastered", "Постигнуто до конца") else `{Format.short(own.xp or 0)} / {Format.short(need)}`, { size = 12, color = "dim", o = 3 }) end
			Tip.text(lv, { L("Skill level", "Уровень умения"), L("Skills grow as you use them in battle. A Tome of Insight speeds it up.", "Умения растут, когда ты применяешь их в бою. Фолиант прозрения ускоряет рост.") })
		end
		local area = Ui.frame(inner, { s = U(1, 0, 1, -hh - 8), p = U(0, 0, 0, hh + 8) })
		if small then
			scr = Comp.scroll(area, { gap = 6, pad = { 2, 2, 6, 4 } })
			Ui.text(scr, Loc.t(sk.desc), { size = 13, wrap = true, o = 1 })
			local b = Ui.frame(scr, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6, o = 2 })
			if own then runeBox(b, sel) else learnBox(b, sel) end
			Comp.head(scr, L("Numbers", "Числа"), { x = "l", size = 13, o = 3 })
			numbers(Ui.frame(scr, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 2, o = 4 }), sel)
			if sat then scr.CanvasPosition = sat end
		else
			local half = math.floor((DW - 16 - 22) / 2)
			local a = Comp.scroll(area, { s = U(0, half, 1, 0), gap = 4, pad = { 4, 2, 8, 4 } })
			Ui.text(a, Loc.t(sk.desc), { size = 15, font = "lore", color = "text", wrap = true, o = 1 })
			Comp.divider(a, { o = 2 })
			numbers(a, sel)
			Ui.frame(area, { s = U(0, Ui.hair(), 1, -16), a = "c", bg = "gold", tr = 0.75 })
			scr = Comp.scroll(area, { s = U(0, half, 1, 0), a = "tr", p = U(1, 0, 0, 0), gap = 7, pad = { 4, 2, 8, 4 } })
			if own then runeBox(scr, sel) else learnBox(scr, sel) end
			if sat then scr.CanvasPosition = sat end
		end
	end

	---------------------------------------------------------------- панель
	local bar = Comp.card(w.body, { s = U(0, DW, 0, barH), a = "br", p = U(1, 0, 1, 0) })
	function drawBar()
		Ui.clear(bar)
		local sk = sel and Data.skills[sel]
		local own = sel and State.char.skills[sel]
		local on
		for i = 1, 6 do if State.char.bar[tostring(i)] == sel then on = i end end
		if not small then
			Ui.text(bar, if mode and mode.slot then L("Choose a skill on the left", "Выбери умение слева") elseif not own then L("Your skill bar", "Твоя панель умений") elseif on then `{Loc.t(sk.name)} — {L("key", "клавиша")} {keyName(on)}` else L("Press a cell to put the skill there", "Нажми ячейку, чтобы поставить туда умение"), { size = 13, font = "bold", color = if own and not on then "goldHi" else "dim", x = "c", s = U(1, 0, 0, 18), p = U(0, 0, 0, 7) })
		end
		local n = if small then 44 else 60
		local row = Ui.frame(bar, { s = U(1, 0, 0, n + 4), a = "b", p = U(0.5, 0, 1, if small then -5 else -10), list = "x", gap = if small then 9 else 14, ax = "c", ay = "c" })
		for i = 1, 6 do
			local id = State.char.bar[tostring(i)]
			local q = id and Data.skills[id]
			local fit = sk and own and (sk.ult == true) == (i == 6)
			local hot = mode and mode.slot == i or on == i
			local f = Ui.press(row, { name = "Cell" .. i, s = U(0, n, 0, n), o = i, sound = false }, function()
				if on == i and not mode then return put(i, nil) end
				if not own then
					slotSel = nil
					mode = { slot = i }
					drawList()
					drawBar()
					return
				end
				if not fit then
					Ctl.Toast.show(if i == 6 then L("This cell is for the ultimate skill", "Эта ячейка — для высшего умения") else L("The ultimate skill has its own cell", "У высшего умения своя ячейка"), { color = "warn" })
					return
				end
				put(i, sel)
			end)
			local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0c0f17", corner = 8, stroke = { if hot then "goldHi" elseif i == 6 then "gold" else "line", if hot then 2.5 else 1.5, if hot then 0 else 0.2 }, z = 0 })
			if q then badge(f, q, n - 6, { a = "c", z = 2 }) else Comp.icon(f, "plus", { size = math.floor(n * 0.34), color = if fit then "goldHi" else "faint", a = "c", z = 2 }) end
			if own and not fit then Ui.frame(f, { s = U(1, 0, 1, 0), bg = "05070c", tr = 0.45, corner = 8, z = 3 }) end
			local kf = Ui.frame(f, { s = U(0, 0, 0, 15), auto = "x", a = "c", p = U(0.5, 0, 1, -1), bg = "0a0c12", corner = 4, stroke = { "goldDim", 1, 0.3 }, pad = { 4, 0 }, z = 7 })
			if not (Ui.touch and keyName(i) == "") then Ui.text(kf, keyName(i), { size = 10, exact = true, font = "bold", color = "goldHi", s = U(0, 0, 1, 0), auto = "x" }) end
			Comp.lively(f, bg)
			if q and not Ui.touch then Tip.skill(f, id) end
		end
	end

	function w.go(q)
		q = q or {}
		arg = q
		mode = if q.slot then { slot = q.slot } elseif q.rune and State.have(q.rune) > 0 then { rune = q.rune } elseif q.book and State.have(q.book) > 0 then { book = q.book } else nil
		local want = q.skill or q.slot and State.char.bar[tostring(q.slot)] or w.mem.skill
		if not want or not Data.skills[want] then
			want = State.char.bar["1"]
			if not want then for id in State.char.skills do want = id break end end
		end
		at, sat = nil, nil
		show(want)
	end
	tb.select(filter, true)
	w:on("char/skills", function()
		if not sel then return end
		drawList()
		drawDetail()
		drawBar()
	end)
	w:on("char/bar", function()
		if not sel then return end
		drawList()
		drawBar()
	end)
	w:on("acc/bag", function() if sel and State.char.skills[sel] then drawDetail() end end)
	w:on("char/equip", function() if sel then drawDetail() end end)
	w:on("char/lvl", function() if sel then drawList() end end)
end
return {
	id = "skills", title = { en = "Skills", ru = "Умения" }, icon = "skills", w = 1180, h = 700, keep = true,
	build = build,
	open = function(w, arg) if w.go then w.go(arg) end end,
}
