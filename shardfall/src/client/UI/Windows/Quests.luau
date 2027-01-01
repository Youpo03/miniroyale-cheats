--!nonstrict
--[[ Журнал заданий: сюжет по главам, побочные по регионам, поручения дня. Открыть: Win.open("quests", {id?, tab="story"|"side"|"daily"}).
Для окна разговора: def.preview(задание) → награды заранее · def.chips(куда, награды, настройки) · def.goals(куда, задание, ход, o) · def.tag(задание). ]]
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip = require(UI.Slot), require(UI.Tip)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Quests = require(S.Game.Quests)
local Items = require(S.Game.Items)
local Text = require(S.Game.Text)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local def = { id = "quests", title = { en = "Journal", ru = "Журнал заданий" }, icon = "quests", w = 1100, h = 660 }

---------------------------------------------------------------- общее с разговором
local GEAR = {
	weapon = { "Weapon", "Оружие", "sword" }, helm = { "Helmet", "Шлем", "slot_helm" }, chest = { "Body armour", "Нагрудник", "slot_chest" }, gloves = { "Gloves", "Перчатки", "slot_gloves" },
	boots = { "Boots", "Сапоги", "slot_boots" }, belt = { "Belt", "Пояс", "slot_belt" }, cloak = { "Cloak", "Плащ", "slot_cloak" }, amulet = { "Amulet", "Амулет", "slot_amulet" },
	ring = { "Ring", "Кольцо", "slot_ring" }, relic = { "Relic", "Реликвия", "slot_relic" }, jewel = { "Tree jewel", "Самоцвет древа", "slot_jewel" },
}
--- Что дадут за задание (или поручение уровня героя): список того же вида, что присылает сервер после сдачи.
function def.preview(r, lvl: number)
	local out, char = {}, State.char
	if r.gold then table.insert(out, { "gold", math.floor(Balance.gold(lvl) * 26 * r.gold) }) end
	if r.xp then table.insert(out, { "xp", math.floor(Balance.xpToNext(math.min(lvl, char.lvl)) * r.xp) }) end
	if r.pp then table.insert(out, { "pp", r.pp }) end
	if r.gear then table.insert(out, { "gear", r.gear[1], r.gear[2] }) end
	local ids = {}
	for id in r.bag or {} do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ids do table.insert(out, { "stack", id, r.bag[id] }) end
	if r.gem then table.insert(out, { "stack", Items.gemId(r.gem[1], r.gem[2]), 1 }) end
	if r.rune then table.insert(out, { "rune", r.rune }) end
	if r.pet and not State.acc.pets[r.pet] then table.insert(out, { "pet", r.pet }) end
	if r.flaskup then table.insert(out, { "flaskup", 1 }) end
	return out
end
--- Награды плитками. o.big — крупно (сводка после сдачи).
function def.chips(parent, list, o)
	o = o or {}
	local h = if o.big then 46 else 34
	local ic = if o.big then 36 else 28
	local f = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", list = "x", wrap = true, gap = 8, ax = o.ax, o = o.o })
	for i, q in list do
		local c = Ui.frame(f, { s = U(0, 0, 0, h), auto = "x", list = "x", gap = 7, ay = "c", bg = "0b0d14", tr = 0.3, corner = 6, stroke = { "lineSoft", 1 }, pad = { 7, 0, 11, 0 }, o = i })
		local kind, text, color, icon, icolor = q[1], "", "text", nil, nil
		local holder = Ui.frame(c, { s = U(0, ic, 0, ic), o = 1 })
		if kind == "gold" then icon, text, color = "gold", Format.int(q[2]), "ffd35a"
		elseif kind == "xp" then icon, text, color = "xp", Format.int(q[2]) .. L(" XP", " опыта"), "c0a0ff"
		elseif kind == "pp" then icon, text, color = "tree", `+{q[2]} ` .. Loc.plural(q[2], L("tree point", "очко древа"), L("tree points", "очка древа"), L("tree points", "очков древа")), "9ff0c8"
		elseif kind == "gear" then
			local g, rar = GEAR[q[2]] or GEAR.weapon, Balance.RARITY[q[3]]
			icon, color = g[3], rar.color
			text = L(g[1], g[2]) .. " · " .. Loc.t(rar.name)
			Tip.text(c, { L(g[1], g[2]), L("A new item of this rarity, made for your class and level.", "Новая вещь этой редкости под твой класс и уровень.") })
		elseif kind == "item" then
			local it = q[2]
			local slot = Slot.new(holder, { size = ic })
			slot.set(it)
			Tip.item(slot.frame, function() return it end)
			Tip.item(c, function() return it end)
			text, color = Items.name(it), Items.color(it)
		elseif kind == "stack" then
			local name, col = Text.stack(q[2])
			Slot.icon(holder, q[2])
			Tip.stack(c, q[2])
			text, color = if q[3] > 1 then `{name} ×{q[3]}` else name, col
		elseif kind == "rune" then
			icon, color = "runes", "b090ff"
			text = L("Rune for your skill", "Руна под твоё умение") .. " " .. Text.ROMAN[q[2]]
			Tip.text(c, { L("Rune", "Руна"), L("A random rune that fits one of the skills you know.", "Случайная руна, которая подходит одному из твоих умений.") })
		elseif kind == "pet" then
			local p = Data.pets[q[2]]
			icon, color = "pet_" .. q[2], "8fe0c0"
			text = L("Pet: ", "Питомец: ") .. (if p then Loc.t(p.name) else q[2])
			if p and p.desc then Tip.text(c, { Loc.t(p.name), Loc.t(p.desc) }) end
		elseif kind == "flaskup" then icon, text, color = "potion", L("All flasks +1 level", "Все фляги +1 уровень"), "ff8a9a" end
		if icon then Comp.icon(holder, icon, { size = ic - 6, color = color, a = "c" }) end
		Ui.text(c, text, { size = if o.big then 15 else 13, font = "bold", color = color, o = 2 })
	end
	return f
end
--- Строки целей шага. a — ход (nil: ещё не взято — покажем первый шаг).
function def.goals(parent, q, a, o)
	o = o or {}
	local f = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 5, o = o.o })
	local n = 0
	local function line(mark: string, text: string, count: string, color: string)
		n += 1
		local r = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", o = n })
		Comp.icon(r, mark, { size = 14, color = if mark == "check" then "good" elseif mark == "question" then "faint" else "gold", p = U(0, 0, 0, 2) })
		Ui.text(r, text, { size = 14, wrap = true, color = color, s = U(1, if count ~= "" then -76 else -22, 0, 0), auto = "y", p = U(0, 22, 0, 0) })
		if count ~= "" then Ui.text(r, count, { size = 14, font = "bold", color = if mark == "check" then "good" else "goldHi", x = "r", s = U(0, 50, 0, 18), a = "tr", p = U(1, 0, 0, 0) }) end
	end
	local st = if a then a.st else 1
	for s, goals in q.steps do
		if s < st then
			for _, g in goals do line("check", Quests.goalText(g), "", "faint") end
		elseif s == st then
			for i, g in goals do
				local need = Quests.need(g)
				local have = if a then math.min(need, a.p[tostring(i)] or 0) else 0
				line(if have >= need then "check" else "diamond", Quests.goalText(g), if need > 1 then `{have}/{need}` else "", if have >= need then "faint" else "text")
			end
		end
	end
	if a and st > #q.steps then line("quest_ready", L("Return to", "Вернуться") .. ": " .. Loc.t(Data.npcs[q.turnin].name), "", "good")
	elseif st < #q.steps then line("question", L("What comes next is not known yet", "Что дальше — пока неизвестно"), "", "faint") end
	return f
end
function def.tag(q): (string, string, string)
	if q.kind == "story" then return L("Story", "Сюжет"), "goldHi", "quest_story" end
	return L("Side quest", "Побочное"), "8ab8ff", "quest_side"
end

---------------------------------------------------------------- где и в каком состоянии
--- "active" | "ready" | "done" | "open" | "locked"
local function status(q): (string, number?)
	local c = State.char
	if c.quests.done[q.id] then return "done" end
	local a = c.quests.active[q.id]
	if a then return if a.st > #q.steps then "ready" else "active" end
	local ok, lvl = Quests.canTake(c, q)
	if ok then return "open" end
	return "locked", lvl
end
local function showMap(q)
	local a = State.char.quests.active[q.id]
	local x, z
	if not a then x, z = Quests.npcPos(q.giver)
	elseif a.st > #q.steps then x, z = Quests.npcPos(q.turnin)
	else
		for i, g in q.steps[a.st] do
			if (a.p[tostring(i)] or 0) < Quests.need(g) then
				x, z = Quests.where(g)
				if x then break end
			end
		end
	end
	if x then Ctl.Win.open("map", { x = x, z = z })
	else Ctl.Toast.show(L("No particular place: this can be done anywhere.", "Особого места нет: это можно сделать где угодно."), { icon = "map" }) end
end

---------------------------------------------------------------- подробности
local function who(parent, label: string, id: string, order: number)
	local n = Data.npcs[id]
	local place = Data.places[n.at]
	Ui.text(parent, `<font color="#a3a3b2">{label}:</font> {Loc.t(n.name)}` .. (if place then ` <font color="#6d7080">· {Loc.t(place.name)}</font>` else ""), { size = 13, rich = true, s = U(1, 0, 0, 17), trunc = true, o = order })
end
local function detail(w, box, q)
	Ui.clear(box)
	if not q then
		Comp.empty(box, "quests", L("Choose a quest on the left", "Выбери задание слева"), { s = U(1, 0, 1, 0) })
		return
	end
	local c = State.char
	local a = c.quests.active[q.id]
	local st, need = status(q)
	local kind, color, icon = def.tag(q)
	local foot = st ~= "done"
	local bh = if w.compact then 34 else 40
	local sc = Comp.scroll(box, { s = U(1, -16, 1, if foot then -bh - 24 else -16), p = U(0, 8, 0, 8), gap = if w.compact then 6 else 9 })
	local head = Ui.frame(sc, { s = U(1, 0, 0, 30), o = 1 })
	Comp.icon(head, icon, { size = 24, color = color, a = "l" })
	Ui.text(head, Loc.t(q.name), { size = if w.compact then 18 else 22, font = "title", color = color, s = U(1, -34, 1, 0), p = U(0, 32, 0, 0), trunc = true })
	local tags = Ui.frame(sc, { s = U(1, 0, 0, 20), list = "x", gap = 6, o = 2 })
	Comp.tag(tags, kind, color, { o = 1 })
	Comp.tag(tags, if q.kind == "story" then L("Chapter ", "Глава ") .. q.chapter else Loc.t(Data.regions[q.region].name), "dim", { o = 2 })
	Comp.tag(tags, L("level ", "уровень ") .. q.lvl, if c.lvl < q.lvl - 2 then "bad" else "dim", { o = 3 })
	if st == "done" then Comp.tag(tags, L("completed", "выполнено"), "good", { o = 4 }) elseif st == "ready" then Comp.tag(tags, L("ready to hand in", "можно сдать"), "good", { o = 4 }) end
	Ui.text(sc, Loc.t(q.desc), { size = 14, wrap = true, color = "text", s = U(1, 0, 0, 0), auto = "y", o = 3 })
	who(sc, L("Given by", "Поручил"), q.giver, 4)
	if q.turnin ~= q.giver then who(sc, L("Hand in to", "Сдать"), q.turnin, 5) end
	if st == "done" then
		Comp.head(sc, L("How it ended", "Чем кончилось"), { o = 6, x = "l" })
		Ui.text(sc, Loc.t(q.done), { size = 14, wrap = true, color = "dim", s = U(1, 0, 0, 0), auto = "y", o = 7 })
	elseif st == "locked" then
		Ui.text(sc, if need then L("Opens at level ", "Откроется на уровне ") .. need else L("Opens after an earlier quest.", "Откроется после другого задания."), { size = 14, font = "bold", color = "warn", o = 6, s = U(1, 0, 0, 18) })
	else
		Comp.head(sc, if a then L("Goals", "Цели") else L("First step", "С чего начать"), { o = 6, x = "l" })
		def.goals(sc, q, a, { o = 7 })
		Comp.head(sc, L("Reward", "Награда"), { o = 8, x = "l" })
		def.chips(sc, def.preview(q.reward, q.lvl), { o = 9 })
	end
	if not foot then return end
	local row = Ui.frame(box, { s = U(1, -16, 0, bh), a = "b", p = U(0.5, 0, 1, -8), list = "x", gap = 8, ax = "c" })
	if a then
		local tracked = c.quests.track == q.id
		local b
		b = Comp.button(row, if tracked then L("Stop tracking", "Не следить") else L("Track", "Следить"), { kind = if tracked then "slate" else "gold", icon = "pin", h = bh, o = 1 }, function()
			Comp.enable(b, false)
			task.spawn(function()
				Ctl.ask("Quest.track", if tracked then nil else q.id)
				if b.Parent then Comp.enable(b, true) end
			end)
		end)
	end
	if st ~= "locked" then Comp.button(row, L("Show on map", "На карте"), { icon = "map", h = bh, o = 2 }, function() showMap(q) end) end
	if a and q.kind ~= "story" then
		Comp.button(row, L("Abandon", "Бросить"), { kind = "ghost", icon = "cross", h = bh, o = 3 }, function()
			Comp.confirm(L("Abandon the quest?", "Бросить задание?"), L("The progress will be lost. You can take it again from the same person.", "Ход задания пропадёт. Взять его заново можно у того же жителя."), { kind = "red", yes = L("Abandon", "Бросить") }, function()
				task.spawn(Ctl.ask, "Quest.abandon", q.id)
			end)
		end)
	end
end

---------------------------------------------------------------- список
local function row(w, list, q, order: number)
	local st, need = status(q)
	local _, color, icon = def.tag(q)
	local b = Ui.press(list, { name = "q_" .. q.id, s = U(1, 0, 0, if w.compact then 38 else 40), o = order }, function()
		w.sel = q.id
		w.mem[w.mem.tab] = q.id
		w.draw()
	end)
	local on = w.sel == q.id
	local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = if on then "2c344a" else "161a26", tr = if st == "done" then 0.55 else 0, corner = 5, stroke = { if on then "gold" else "lineSoft", 1 }, z = 0 })
	Comp.lively(b, bg)
	Comp.icon(b, if st == "done" then "check" elseif st == "ready" then "quest_ready" elseif st == "locked" then "lock" elseif st == "open" then "quest_new" else icon, { size = 18, color = if st == "done" then "good" elseif st == "locked" then "faint" elseif st == "ready" then "good" else color, a = "l", p = U(0, 9, 0.5, 0) })
	local right = if State.char.quests.track == q.id then L("tracked", "слежу") elseif st == "ready" then L("hand in", "сдать") elseif st == "open" then L("new", "новое") elseif need then L("lvl ", "ур. ") .. need else ""
	Ui.text(b, Loc.t(q.name), { size = 14, font = if st == "done" then "body" else "bold", color = if st == "done" or st == "locked" then "faint" else "text", s = U(1, if right ~= "" then -104 else -42, 1, 0), p = U(0, 36, 0, 0), trunc = true })
	if right ~= "" then Ui.text(b, right, { size = 12, color = if st == "ready" or st == "open" then "good" else "goldHi", x = "r", s = U(0, 70, 1, 0), a = "tr", p = U(1, -9, 0, 0) }) end
	return b
end
local function note(list, t: string, order: number, color: string?)
	Ui.text(list, t, { size = 12, color = color or "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", pad = { 10, 0 }, o = order })
end
local function story(w, list)
	local order, first, pick = 0, nil, nil
	local cur = Quests.current(State.char)
	local chapter = Quests.chapter(State.char)
	for ci, name in Data.chapters do
		order += 1
		local known = ci <= chapter
		Comp.head(list, L("Chapter ", "Глава ") .. ci .. (if known then ". " .. Loc.t(name) else ". ???"), { o = order, x = "l", size = 14, color = if known then "goldHi" else "faint" })
		if not known then continue end
		for _, q in Data.list.quests do
			if q.kind ~= "story" or q.chapter ~= ci then continue end
			order += 1
			local b = row(w, list, q, order)
			first = first or q.id
			if cur and q.id == cur.id then
				pick, w.scrollTo = q.id, b
				break -- дальше — без спойлеров
			end
		end
		if ci == chapter then
			order += 1
			note(list, L("The story goes on. Its next pages open as you play.", "История продолжается. Следующие страницы откроются по ходу игры."), order)
		end
	end
	return pick or first
end
local function side(w, list)
	local order, pick = 0, nil
	local RANK = { ready = 1, active = 2, open = 3, done = 4 }
	for _, r in Data.list.regions do
		local shown, hidden, done, total = {}, 0, 0, 0
		for _, q in Data.list.quests do
			if q.kind ~= "side" or q.region ~= r.id then continue end
			total += 1
			local st = status(q)
			if st == "done" then done += 1 end
			if st == "locked" then hidden += 1 else table.insert(shown, { q = q, k = RANK[st] * 1000 + q.lvl }) end
		end
		if total == 0 then continue end
		table.sort(shown, function(a, b) return a.k < b.k end)
		order += 1
		Comp.head(list, `{Loc.t(r.name)} · {done}/{total}`, { o = order, x = "l", size = 14, color = if #shown > 0 then "goldHi" else "faint" })
		for _, e in shown do
			order += 1
			row(w, list, e.q, order)
			pick = pick or (if e.k < 4000 then e.q.id else nil)
		end
		if hidden > 0 then
			order += 1
			note(list, L(`Hidden for now: {hidden} (levels {r.lvl[1]}+)`, `Пока скрыто: {hidden} (с уровня {r.lvl[1]})`), order)
		end
	end
	return pick
end

local function daily(w, body)
	local c = State.char
	local d = c.quests.daily
	if not d or not d.list[1] then
		Comp.empty(body, "quest_daily", L("No errands yet. Talk to Mira by the Hearth or to Marta at the inn.", "Поручений пока нет. Поговори с Мирой у Очага или с Мартой на постоялом дворе."), { s = U(1, 0, 1, 0) })
		return
	end
	local compact = w.compact
	local top = Ui.frame(body, { s = U(1, 0, 0, if compact then 22 else 40) })
	local left = Ui.text(top, "", { size = 14, color = "dim", x = "c", s = U(1, 0, 1, 0) })
	local function tick()
		left.Text = L("New errands in ", "Новые поручения через ") .. Format.time(math.max(0, (d.day + 1) * 86400 - Ctl.now()))
	end
	tick()
	w.tick = tick
	local H = w.size.Y - (if compact then 26 else 46)
	local holder = Ui.frame(body, { s = U(1, 0, 0, math.min(H, 430)), p = U(0, 0, 0, if compact then 26 else 46), list = "x", gap = if compact then 8 else 14, ax = "c" })
	local cw = math.min(340, (w.size.X - (if compact then 16 else 28)) / 3)
	for i, e in d.list do
		local def_ = Data.dailies[e.id]
		local ready = not e.done and e.p >= e.n
		local card = Comp.card(holder, { s = U(0, cw, 1, 0), o = i, stroke = { if ready then "gold" else "line", 1 } })
		local inner = Ui.frame(card, { s = U(1, -20, 1, if compact then -50 else -66), p = U(0, 10, 0, 8), list = "y", gap = if compact then 4 else 9, ax = "c", clip = true })
		if not compact then Comp.icon(inner, def_.id, { size = 46, color = if e.done then "faint" else "goldHi", o = 1 }) end
		Ui.text(inner, Quests.dailyName(e), { size = if compact then 14 else 17, font = "head", color = if e.done then "faint" else "goldHi", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y", o = 2 })
		Ui.text(inner, Quests.goalText(e.goal), { size = 12, color = "dim", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y", o = 3 })
		Comp.bar(inner, { s = U(1, -8, 0, 16), o = 4, c1 = if e.p >= e.n then "8fe06a" else "goldHi", c2 = if e.p >= e.n then "3f8a3a" else "goldLo", text = `{math.min(e.p, e.n)} / {e.n}` }).set(math.clamp(e.p / e.n, 0, 1))
		local chips = def.chips(inner, def.preview(def_.reward, c.lvl), { o = 5, ax = "c" })
		if compact then
			-- на телефоне плиткам тесно: прокручиваются
			local sc = Comp.scroll(inner, { s = U(1, 0, 1, -78), o = 5 })
			chips.Parent = sc
		end
		local b
		b = Comp.button(card, if e.done then L("Received", "Получено") elseif ready then L("Claim", "Забрать") else L("In progress", "Выполняется"), { kind = if ready then "gold" else "slate", icon = if e.done then "check" else "gift", s = U(1, -20, 0, if compact then 32 else 40), a = "b", p = U(0.5, 0, 1, -8), off = not ready }, function()
			Comp.enable(b, false)
			task.spawn(function()
				local ok, got = Ctl.ask("Quest.daily", i)
				if ok then
					if Ctl.Audio then Ctl.Audio.ui("quest_done") end
					Comp.modal(L("Errand complete", "Поручение выполнено"), { w = 460 }, function(m, close)
						def.chips(m, got, { big = true, ax = "c", o = 1 })
						Comp.button(m, L("Good", "Хорошо"), { kind = "gold", s = U(0, 180, 0, 38), o = 2 }, close)
					end)
				elseif b.Parent then Comp.enable(b, true) end
			end)
		end)
		b.Name = "claim" .. i
	end
end

function def.build(w)
	local body = w.body
	local tab = "story"
	local function draw()
		local at = if w.listFrame and w.listFrame.Parent and w.listTab == tab then w.listFrame.CanvasPosition else nil
		Ui.clear(body)
		w.tick, w.scrollTo = nil, nil
		if tab == "daily" then
			daily(w, body)
			return
		end
		local lw = if w.compact then math.floor(w.size.X * 0.4) else 390
		local lwell = Comp.well(body, { s = U(0, lw, 1, 0) })
		local list = Comp.scroll(lwell, { s = U(1, -8, 1, -8), p = U(0, 4, 0, 4), gap = 4 })
		local box = Comp.card(body, { s = U(1, -lw - 10, 1, 0), p = U(0, lw + 10, 0, 0) })
		w.sel = w.mem[tab]
		local pick = (if tab == "story" then story else side)(w, list)
		if w.sel and status(Data.quests[w.sel]) == "locked" and tab == "side" then w.sel = nil end
		if not w.sel and pick then
			w.sel = pick
			w.mem[tab] = pick
			Ui.clear(list)
			;(if tab == "story" then story else side)(w, list)
		end
		detail(w, box, w.sel and Data.quests[w.sel])
		w.listFrame, w.listTab = list, tab
		if at then list.CanvasPosition = at
		elseif w.scrollTo then
			local b = w.scrollTo
			task.defer(function()
				if b.Parent then list.CanvasPosition = V2(0, math.max(0, (b.AbsolutePosition.Y - list.AbsolutePosition.Y) / Ui.scale - list.AbsoluteSize.Y / Ui.scale * 0.5)) end
			end)
		end
	end
	w.draw = draw
	w.tabs2 = w:tabs({ { "story", L("Story", "Сюжет"), "quest_story" }, { "side", L("Side quests", "Побочные"), "quest_side" }, { "daily", L("Errands", "Поручения"), "quest_daily" } }, function(id)
		tab = id
		draw()
	end)
	local function badge()
		local d, n = State.char.quests.daily, 0
		for _, e in d and d.list or {} do if not e.done and e.p >= e.n then n += 1 end end
		w.tabs2.badge("daily", n)
	end
	w:on("char/quests", function()
		draw()
		badge()
	end)
	local t = 0
	w.trove:add(game:GetService("RunService").Heartbeat:Connect(function(dt)
		t += dt
		if t > 1 then
			t = 0
			if w.tick then w.tick() end
		end
	end))
end

function def.open(w, arg)
	local q = arg and arg.id and Data.quests[arg.id]
	if not q then return end
	local tab = if q.kind == "story" then "story" else "side"
	w.mem[tab] = q.id
	w.mem.tab = tab
	w.tabs2.select(tab, true)
	w.draw()
end

return def
