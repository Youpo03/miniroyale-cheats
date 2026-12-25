--!nonstrict
--[[ Окно входа в подземелье: dungeon{id, diff?, tier?}. Здесь же сбор отряда (DgAsk) и приглашение вернуться (DgBack). ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip = require(UI.Slot), require(UI.Tip)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Runs = require(S.Game.Runs)
local Quests = require(S.Game.Quests)
local Text = require(S.Game.Text)
local Monsters = require(S.Models.Monsters)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local ABYSS_FACE = "devourer"
local ORB = { "orb_chaos", "orb_crown", "orb_exalt", "orb_divine" }

local function bossDef(d)
	return Data.monsters[if d.boss == "random" then ABYSS_FACE else d.boss] or Data.monsters.boss_gnash
end

--- Модель монстра целиком в окошке.
local function portrait(st, def)
	local t = Monsters.get(def)
	local r = t:spawn(1)
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for _, p in r.parts do
		if p.Transparency < 0.95 then
			local half = p.Size / 2
			lo = Vector3.new(math.min(lo.X, p.Position.X - half.X), math.min(lo.Y, p.Position.Y - half.Y), math.min(lo.Z, p.Position.Z - half.Z))
			hi = Vector3.new(math.max(hi.X, p.Position.X + half.X), math.max(hi.Y, p.Position.Y + half.Y), math.max(hi.Z, p.Position.Z + half.Z))
		end
	end
	local mid, size = (lo + hi) / 2, hi - lo
	local dist = math.max(size.Y, size.X * 0.9) / 2 / math.tan(math.rad(14)) * 1.08 + size.Z / 2
	st.set(r.model, { target = mid, pos = mid + Vector3.new(dist * 0.28, dist * 0.08, -dist), fov = 28 })
end

local function entrance(id: string): (number, number, number)
	local place, npc = Runs.entrance(id)
	if npc then
		local x, z = Quests.npcPos(npc)
		return x, z, 22
	end
	local p = Data.places[place] or Data.places.hearth
	return p.x, p.z, p.r + 12
end
local function atEntrance(id: string): boolean
	local ch = Ctl.player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root or (Ctl.player:GetAttribute("Dungeon") or 0) ~= 0 then return false end
	local x, z, r = entrance(id)
	return (root.Position.X - x) ^ 2 + (root.Position.Z - z) ^ 2 < r * r
end
local function entranceName(id: string): string
	local place, npc = Runs.entrance(id)
	if npc then return Loc.t(Data.npcs[npc].name) end
	return Loc.t(Data.places[place].name)
end

local function why(err: string, need: number?): string
	if err == "err_level" then return L("Requires level ", "Нужен уровень ") .. tostring(need) end
	if err == "err_max" then return L("All four trials are passed", "Все четыре испытания пройдены") end
	return Loc.t(err)
end

---------------------------------------------------------------- особая добыча
local function lootRow(parent, d, size: number, order: number)
	local from = if d.endless then "abyss" else d.boss
	local row = Ui.frame(parent, { s = U(1, 0, 0, size), list = "x", gap = 6, o = order })
	local n = 0
	local function cell(color)
		n += 1
		return Ui.frame(row, { s = U(0, size, 0, size), o = n, bg = "0c0f17", corner = 5, stroke = { color, 1, 0.35 }, active = true })
	end
	for _, u in Data.list.uniques do
		if u.from == from and n < 5 then
			local c = cell("e0803a")
			Slot.icon(c, { b = u.base, u = u.id, r = 5 }, { s = U(1, -4, 1, -4), a = "c" })
			Tip.custom(c, function(box)
				Ui.text(box, Loc.t(u.name), { size = 16, font = "head", color = "e8903a", wrap = true, o = 1, s = U(1, 0, 0, 0), auto = "y" })
				Ui.text(box, Loc.t(Data.bases[u.base].name), { size = 12, color = "dim", o = 2 })
				for i, m in u.mods do Ui.text(box, Text.stat(m[1], m[3]), { size = 13, color = "9cc8f8", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 2 + i }) end
				Ui.text(box, Loc.t(u.lore), { size = 12, font = "lore", color = "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 20 })
				Ui.text(box, L("Unique item. Values up to these.", "Уникальная вещь. Показаны лучшие значения."), { size = 11, color = "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 21 })
			end, { w = 280 })
		end
	end
	for _, p in Data.list.pets do
		if p.src == from and n < 6 then
			local c = cell("b070ff")
			Comp.icon(c, "pets", { size = size - 16, color = "c8a0ff", a = "c", p = U(0.5, 0, 0.5, 0) })
			Tip.text(c, { Loc.t(p.name), L("Companion. ", "Спутник. ") .. Loc.t(p.desc), "c8a0ff" })
		end
	end
	if d.endless then
		for _, id in { "abyss_core", "seal_abyss" } do
			local c = cell("8040e0")
			Slot.icon(c, id, { s = U(1, -4, 1, -4), a = "c" })
			Tip.stack(c, id)
		end
	end
	return row, n
end

---------------------------------------------------------------- сбор отряда
local ask = nil -- { data, close, body }
local function drawAsk()
	local v, body = ask.data, ask.body
	Ui.clear(body)
	local d = Data.dungeons[v.id]
	local lead = v.lead == Ctl.uid
	local what = if v.id == "abyss" then L("tier ", "ярус ") .. (v.tier or 1) else Loc.t(Balance.DIFFICULTY[v.diff or 1].name)
	Ui.text(body, `{Theme.rich(Theme.esc(Loc.t(d.name)), d.color, true)}  ·  {what}`, { size = 17, rich = true, x = "c", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 1 })
	local rows = Ui.frame(body, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 4, o = 2 })
	table.sort(v.list, function(a, b) return a[1] == v.lead or (b[1] ~= v.lead and a[2] < b[2]) end)
	local mine
	for i, q in v.list do
		if q[1] == Ctl.uid then mine = q[3] end
		local r = Comp.card(rows, { s = U(1, 0, 0, 30), o = i })
		if q[1] == v.lead then Comp.icon(r, "crown", { size = 15, color = "goldHi", p = U(0, 8, 0.5, 0), a = V2(0, 0.5) }) end
		Ui.text(r, q[2], { size = 14, font = "bold", p = U(0, 30, 0, 0), s = U(0.6, -30, 1, 0), trunc = true })
		local t, c = L("thinking", "думает"), "warn"
		if q[3] == true then t, c = L("going", "идёт"), "good" elseif q[3] == false then t, c = L("stays", "остаётся"), "bad" end
		Ui.text(r, t, { size = 13, font = "bold", color = c, a = "tr", p = U(1, -10, 0, 0), s = U(0.4, 0, 1, 0), x = "r" })
	end
	local left = math.max(0, v.till - Ctl.now())
	local bar = Comp.bar(body, { s = U(1, 0, 0, 14), o = 3, text = "" })
	bar.set(left / 30, "", true)
	ask.bar = bar
	local btns = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 4 })
	local function send(...)
		local a = table.pack(...)
		for _, c in btns:GetChildren() do if c:IsA("GuiButton") then Comp.enable(c, false) end end
		task.spawn(function() Ctl.ask(table.unpack(a, 1, a.n)) end)
	end
	if lead then
		Comp.button(btns, L("Cancel", "Отменить"), { s = U(0, 150, 1, 0), o = 1 }, function() send("Dungeon.cancel") end)
		Comp.button(btns, L("Start now", "Идти сейчас"), { s = U(0, 180, 1, 0), kind = "gold", o = 2 }, function() send("Dungeon.go") end)
	elseif mine == "wait" then
		Comp.button(btns, L("Stay", "Остаться"), { s = U(0, 150, 1, 0), o = 1 }, function() send("Dungeon.answer", v.lead, false) end)
		Comp.button(btns, L("I'm in", "Иду!"), { s = U(0, 180, 1, 0), kind = "gold", o = 2 }, function() send("Dungeon.answer", v.lead, true) end)
	else
		Ui.text(btns, L("Waiting for the others…", "Ждём остальных…"), { size = 14, color = "dim", s = U(1, 0, 1, 0), x = "c" })
	end
end
local function onAsk(v)
	if not v then
		if ask then
			local c = ask.close
			ask = nil
			c()
		end
		return
	end
	if not ask then
		ask = { data = v }
		ask.close = Comp.modal(L("Gathering the party", "Сбор отряда"), { w = 420, outside = false }, function(body) ask.body = body end)
		if Ctl.Audio then Ctl.Audio.ui("invite") end
		local me = ask
		task.spawn(function()
			while ask == me do
				local left = me.data.till - Ctl.now()
				if me.bar then me.bar.set(math.max(0, left) / 30, Format.time(math.max(0, left)), true) end
				if left < -3 then
					ask = nil
					me.close()
				end
				task.wait(0.2)
			end
		end)
	end
	ask.data = v
	drawAsk()
end
Ctl.Net.on("DgAsk", onAsk)
Ctl.Net.on("DgBack", function(v)
	local d = v and Data.dungeons[v.id]
	if not d then return end
	Ctl.Toast.ask("dgback", L("Your run is still open: ", "Твой поход ещё не окончен: ") .. Theme.rich(Loc.t(d.name), d.color, true), { icon = "dungeon", yes = L("Return", "Вернуться"), no = L("Leave it", "Бросить"), time = 60 }, function(yes)
		if yes then task.spawn(Ctl.ask, "Dungeon.back") end
	end)
end)

---------------------------------------------------------------- окно
local function build(w)
	local id = w.arg and w.arg.id or "burrows"
	if not Data.dungeons[id] then id = "burrows" end
	local d = Data.dungeons[id]
	w:title(Loc.t(d.name))
	local small = w.compact
	local W, H = w.size.X, w.size.Y
	local lw = math.floor(W * (if small then 0.31 else 0.37))
	local rw = W - lw - 10
	local char = State.char
	local sel = math.clamp(w.arg and w.arg.diff or math.min(4, Runs.best(char, id) + 1), 1, 4)
	while sel > 1 and not Runs.can(char, id, sel) do sel -= 1 end
	local tier = math.max(1, w.arg and w.arg.tier or char.abyss.best + 1)

	-- обложка
	local cover = Comp.card(w.body, { s = U(0, lw, 1, 0), colors = { "1c2030", "10121b" } })
	local glow = Ui.frame(cover, { s = U(1, -8, 0.68, 0), p = U(0, 4, 0, 4), bg = d.color, corner = 6 })
	Ui.grad(glow, nil, 90, { 0.62, 0.99 })
	local halo = Ui.frame(cover, { s = U(0, math.min(lw, H) * 0.62, 0, math.min(lw, H) * 0.62), a = V2(0.5, 0.5), p = U(0.5, 0, 0.33, 0), bg = d.color, tr = 0.86, corner = 999 })
	Ui.grad(halo, nil, 90, { 0, 0.8 })
	local th = if small then 92 else 176
	local st = Comp.stage(cover, { s = U(1, -8, 1, -th - 6), p = U(0, 4, 0, 4), turn = true, z = 2 })
	local def = bossDef(d)
	portrait(st, def)
	local info = Ui.frame(cover, { s = U(1, -20, 0, th - 8), a = V2(0, 1), p = U(0, 10, 1, -8), list = "y", gap = if small then 2 else 4, ax = "c", ay = "b", z = 3 })
	local parts = string.split(Loc.t(def.name), ", ")
	Ui.text(info, if d.endless then L("Any of the seven lords", "Любой из семи владык") else parts[1], { size = if small then 16 else 22, font = "title", color = "goldHi", s = U(1, 0, 0, if small then 22 else 28), x = "c", trunc = true, o = 1 })
	if not d.endless and parts[2] then Ui.text(info, table.concat(parts, ", ", 2), { size = 12, color = d.color, s = U(1, 0, 0, 16), x = "c", trunc = true, o = 2 }) end
	Comp.divider(info, { s = U(0.7, 0, 0, Ui.hair()), o = 3 })
	Ui.text(info, Loc.t(d.desc), { size = if small then 12 else 14, font = "lore", color = "dim", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y", o = 4 })
	if not small and def.lore then
		Ui.text(info, Loc.t(def.lore), { size = 12, font = "lore", color = "faint", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y", o = 5 })
	end

	-- правая часть
	local bh = if small then 62 else 76
	local right = Ui.frame(w.body, { s = U(0, rw, 1, 0), p = U(0, lw + 10, 0, 0) })
	local list = Comp.scroll(right, { s = U(1, 0, 1, -bh - 6), gap = if small then 6 else 10 })
	local bar = Comp.card(right, { s = U(1, 0, 0, bh), a = V2(0, 1), p = U(0, 0, 1, 0) })
	local note = Ui.text(bar, "", { size = if small then 13 else 14, wrap = true, rich = true, s = U(1, if small then -204 else -250, 1, -8), p = U(0, 12, 0, 4) })
	local busy, mapMode = false, false
	local go
	local draw
	go = Comp.button(bar, L("Enter", "Войти"), { s = U(0, if small then 176 else 214, 0, if small then 44 else 52), a = V2(1, 0.5), p = U(1, -10, 0.5, 0), kind = "gold", size = if small then 16 else 18, icon = "dungeon" }, function()
		if busy then return end
		if mapMode then
			local x, z = entrance(id)
			Ctl.Win.open("map", { x = x, z = z })
			return
		end
		busy = true
		Comp.enable(go, false)
		task.spawn(function()
			local ok = Ctl.ask("Dungeon.start", id, if d.endless or d.trial then 1 else sel, if d.endless then tier else nil)
			busy = false
			if ok then Ctl.Win.close("dungeon") elseif w.shown then draw() end
		end)
	end)

	local function diffCards(order: number)
		local box = Ui.frame(list, { s = U(1, 0, 0, if small then 96 else 132), list = "x", gap = 6, o = order })
		local best = Runs.best(char, id)
		local rec = char.dungeons[id]
		local cw = math.floor((rw - 9 - 18) / 4)
		for i, q in Balance.DIFFICULTY do
			local ok, err, need = Runs.can(char, id, i)
			local c = Ui.press(box, { s = U(0, cw, 1, 0), o = i, name = "diff" .. i }, function()
				sel = i
				draw()
			end)
			local bg = Comp.card(c, { s = U(1, 0, 1, 0), on = sel == i, colors = if sel == i then { "333048", "201c2c" } else nil })
			local top = Ui.frame(bg, { s = U(1, -12, 0, 3), p = U(0, 6, 0, 3), bg = q.color, corner = 2, tr = if ok then 0 else 0.6 })
			local col = Ui.frame(bg, { s = U(1, -8, 1, -10), p = U(0, 4, 0, 8), list = "y", gap = if small then 1 else 3, ax = "c" })
			Ui.text(col, Loc.t(q.name), { size = if small then 14 else 16, font = "head", color = if ok then q.color else "faint", s = U(1, 0, 0, if small then 18 else 22), x = "c", trunc = true, o = 1 })
			Ui.text(col, L("Level ", "Уровень ") .. Runs.level(id, i), { size = if small then 12 else 14, font = "bold", color = if ok then "text" else "faint", o = 2 })
			Ui.text(col, L("Loot ×", "Добыча ×") .. Format.num(q.loot), { size = 12, color = "dim", o = 3 })
			if not small then Ui.text(col, L("XP ×", "Опыт ×") .. Format.num(q.xp), { size = 12, color = "dim", o = 4 }) end
			local t = rec and rec.t[tostring(i)]
			local line, lc = L("Not cleared", "Не пройдено"), "faint"
			if best >= i then line, lc = (if t then L("Best ", "Рекорд ") .. Format.time(t) else L("Cleared", "Пройдено")), "good"
			elseif not ok then line, lc = if err == "err_level" then L("From level ", "С уровня ") .. need else L("Clear previous", "Сперва легче"), "bad" end
			Ui.text(col, line, { size = 12, font = "bold", color = lc, s = U(1, 0, 0, 16), x = "c", trunc = true, o = 9 })
			if not ok then
				Comp.icon(bg, "lock", { size = 14, color = "faint", a = V2(1, 0), p = U(1, -5, 0, 10) })
				Tip.text(c, { Loc.t(q.name), if err == "err_level" then why(err, need) else L("First clear this dungeon on «", "Сначала пройди это подземелье на сложности «") .. Loc.t(Balance.DIFFICULTY[i - 1].name) .. L("»", "»") })
			end
		end
	end

	local function abyssBlock()
		local best = char.abyss.best
		local head = Comp.card(list, { s = U(1, 0, 0, if small then 62 else 84), o = 1 })
		local function step(dx: number)
			tier = math.clamp(tier + dx, 1, best + 1)
			draw()
		end
		local n = if small then 34 else 42
		for i, q in { { -5, "‹‹" }, { -1, "‹" }, { 1, "›" }, { 5, "››" } } do
			local x = if i <= 2 then 10 + (i - 1) * (n + 6) else -10 - n - (4 - i) * (n + 6)
			local b = Comp.button(head, q[2], { s = U(0, n, 0, n), a = V2(0, 0.5), p = U(if i <= 2 then 0 else 1, x, 0.5, 0), size = 22, name = "step" .. q[1] }, function() step(q[1]) end)
			Comp.enable(b, if q[1] < 0 then tier > 1 else tier <= best)
		end
		Ui.text(head, L("Tier ", "Ярус ") .. tier, { size = if small then 22 else 30, font = "title", color = "c8a0ff", s = U(1, 0, 0, if small then 30 else 40), p = U(0, 0, 0, if small then 6 else 10), x = "c" })
		Ui.text(head, L("Level ", "Монстры ") .. Runs.level(id, 1, tier) .. L(" monsters", "-го уровня") .. "  ·  " .. L("record: ", "твой рекорд: ") .. best, { size = 12, color = "dim", s = U(1, 0, 0, 16), p = U(0, 0, 1, if small then -23 else -28), x = "c" })
		local seals = Runs.seals(tier, Runs.week(Ctl.now()))
		Comp.head(list, L("Seals of the week", "Печати недели"), { o = 2 })
		local box = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 6, wrap = true, o = 3 })
		for i, sid in seals do
			local s = Data.seals[sid]
			local c = Ui.frame(box, { s = U(0, 0, 0, 30), auto = "x", list = "x", gap = 6, bg = "241a34", corner = 5, stroke = { "7a50b0", 1 }, pad = { 8, 0, 10, 0 }, o = i, active = true })
			Comp.icon(c, s.icon, { size = 18, color = "d0a0ff", o = 1 })
			Ui.text(c, Loc.t(s.name), { size = 13, font = "bold", color = "e8d8ff", o = 2 })
			Tip.text(c, { Loc.t(s.name), Loc.t(s.desc), "c8a0ff" })
		end
		local sc = Runs.scale(tier)
		Ui.text(list, L("Time limit ", "На всё ") .. Format.time(Runs.limit(seals)) .. "  ·  " .. L("loot ×", "добыча ×") .. Format.num(sc.loot) .. "  ·  " .. L("XP ×", "опыт ×") .. Format.num(sc.xp), { size = 14, font = "bold", color = "text", s = U(1, 0, 0, 18), o = 4 })
		local have = State.have("seal_abyss")
		Ui.text(list, if tier == 1 then L("The first tier needs no seal. Beat the boss in time to open the next tier.", "Первый ярус — без печати. Убей владыку вовремя, и откроется следующий.")
			else L("Entry costs one Abyss Seal. You have: ", "Вход стоит одну Печать Бездны. У тебя: ") .. Theme.rich(tostring(have), if have > 0 then "good" else "bad", true) .. L(". Winning in time drops a new one.", ". За победу вовремя выпадет новая."), { size = 13, color = "dim", rich = true, wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 5 })
	end

	local function trialBlock()
		local box = Ui.frame(list, { s = U(1, 0, 0, if small then 80 else 112), list = "x", gap = 6, o = 1 })
		local cw = math.floor((rw - 9 - 18) / 4)
		local roman = { "I", "II", "III", "IV" }
		for i, lvl in Runs.TRIALS do
			local done, cur = char.ascDone >= i, char.ascDone + 1 == i
			local c = Comp.card(box, { s = U(0, cw, 1, 0), o = i, on = cur })
			local col = Ui.frame(c, { s = U(1, -8, 1, -8), p = U(0, 4, 0, 4), list = "y", gap = 3, ax = "c", ay = "c" })
			Ui.text(col, roman[i], { size = if small then 22 else 30, font = "title", color = if done then "good" elseif cur then "goldHi" else "faint", o = 1 })
			Ui.text(col, L("Level ", "Уровень ") .. lvl, { size = 12, color = if done or cur then "text" else "faint", o = 2 })
			Ui.text(col, if done then L("Passed", "Пройдено") elseif cur then L("Next", "Твоё") else L("Later", "Позже"), { size = 12, font = "bold", color = if done then "good" elseif cur then "goldHi" else "faint", o = 3 })
		end
		Comp.head(list, L("Rules of the trial", "Правила испытания"), { o = 2 })
		for i, t in {
			L("Alone: the party waits at the Hearth.", "Только в одиночку: отряд ждёт у Очага."),
			L("No revivals. Fall once and start over.", "Возрождений нет. Пал — начинай сначала."),
			L("Victory grants 2 ascension points and unlocks your path.", "Победа даёт 2 очка восхождения и открывает путь подкласса."),
		} do
			local r = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", o = 2 + i })
			Comp.icon(r, if i == 3 then "gift" else "skull", { size = 16, color = if i == 3 then "goldHi" else "bad", p = U(0, 2, 0, 1) })
			Ui.text(r, t, { size = 14, wrap = true, s = U(1, -30, 0, 0), auto = "y", p = U(0, 28, 0, 0) })
		end
	end

	local function partyBlock()
		if d.trial then return end
		Comp.head(list, L("Who goes", "Кто идёт"), { o = 30 })
		local pt = State.party
		if not pt then
			local r = Ui.frame(list, { s = U(1, 0, 0, 34), o = 31 })
			Ui.text(r, L("You go alone. A party is tougher for monsters and richer for you.", "Идёшь в одиночку. С отрядом монстры крепче, а опыта и добычи больше."), { size = 13, color = "dim", wrap = true, s = U(1, -140, 1, 0) })
			Comp.button(r, L("Party", "Отряд"), { s = U(0, 126, 0, 32), a = V2(1, 0.5), p = U(1, 0, 0.5, 0), icon = "party" }, function() Ctl.Win.open("party") end)
			return
		end
		local box = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 6, wrap = true, o = 31 })
		local cw = math.floor((rw - 9 - 6) / 2)
		for i, m in pt.members do
			local p = Players:GetPlayerByUserId(m[1])
			local c = Comp.card(box, { s = U(0, cw, 0, 40), o = i })
			Comp.icon(c, "class_" .. m[4], { size = 24, color = Data.classes[m[4]].color, p = U(0, 8, 0.5, 0), a = V2(0, 0.5) })
			Ui.text(c, (if m[1] == pt.leader then "♛ " else "") .. m[2], { size = 13, font = "bold", s = U(1, -46, 0, 18), p = U(0, 40, 0, 3), trunc = true })
			local t, col = L("ready", "готов"), "good"
			if not p then t, col = L("offline", "не в игре"), "faint"
			elseif (p:GetAttribute("Dungeon") or 0) ~= 0 then t, col = L("in a dungeon", "в подземелье"), "warn"
			elseif p:GetAttribute("Dead") then t, col = L("fallen", "пал"), "bad" end
			Ui.text(c, `{L("Lv.", "Ур.")} {m[5]} · {Theme.rich(t, col)}`, { size = 12, color = "dim", rich = true, s = U(1, -46, 0, 16), p = U(0, 40, 0, 21), trunc = true })
		end
	end

	function draw()
		if not w.shown and w.drawn then return end
		w.drawn = true
		char = State.char
		Ui.clear(list)
		if d.endless then abyssBlock() elseif d.trial then trialBlock() else diffCards(1) end
		local diff = if d.endless or d.trial then 1 else sel
		if not d.endless and not d.trial then
			local lives = Runs.lives(id, diff, if State.party then #State.party.members else 1)
			local r = Ui.frame(list, { s = U(1, 0, 0, 20), list = "x", gap = 4, o = 2 })
			Ui.text(r, L("Revivals for the party: ", "Возрождений на всех: "), { size = 14, color = "dim", o = 1 })
			for i = 1, lives do Comp.icon(r, "heart", { size = 15, color = "e0505a", o = 1 + i }) end
			if Runs.best(char, id) < diff then
				local r2 = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6, o = 3 })
				Comp.head(r2, L("First victory reward", "Награда за первую победу"), { o = 1 })
				local bag = { [ORB[diff]] = 2, key_vault = 1 }
				if diff >= 3 then bag.abyss_core = diff - 1 end
				Comp.rewards(r2, { bag = bag }, { o = 2 })
			end
		elseif d.endless then
			Ui.text(list, L("Revivals for the party: ", "Возрождений на всех: ") .. Runs.lives(id, 1, if State.party then #State.party.members else 1), { size = 14, color = "dim", s = U(1, 0, 0, 18), o = 6 })
		end
		if not d.trial then
			Comp.head(list, L("Found only here", "Особая добыча"), { o = 20 })
			local _, n = lootRow(list, d, if small then 44 else 56, 21)
			if n == 0 then Ui.text(list, L("Rich chest of the boss", "Богатый сундук в зале владыки"), { size = 13, color = "faint", s = U(1, 0, 0, 18), o = 22 }) end
		end
		partyBlock()
		-- нижняя полоса
		local ok, err, need = Runs.can(char, id, diff, if d.endless then tier else nil)
		local text, color = nil, "dim"
		mapMode = false
		local pt = State.party
		if not ok then text, color = why(err, need), "bad"
		elseif not atEntrance(id) then
			mapMode = true
			text, color = L("The entrance is elsewhere: ", "Вход не здесь: ") .. Theme.rich(entranceName(id), "goldHi", true), "warn"
		elseif d.endless and tier > 1 and State.have("seal_abyss") < 1 then text, color, ok = L("You need an Abyss Seal", "Нужна Печать Бездны"), "bad", false
		elseif pt and not d.trial and pt.leader ~= Ctl.uid then text, color, ok = L("Only the party leader starts the run", "Поход начинает вожак отряда"), "warn", false
		elseif pt and not d.trial and #pt.members > 1 then text = L("Your party will be asked before the start", "Отряд получит вызов, начнёте вместе")
		else text = L("All set. Good luck!", "Всё готово. Удачи!") end
		note.Text = text
		note.TextColor3 = Theme.color(color)
		Comp.label(go, if mapMode then L("Show on map", "На карте") elseif pt and not d.trial and #pt.members > 1 then L("Gather party", "Созвать отряд") else L("Enter", "Войти"))
		Comp.enable(go, not busy and (ok or mapMode))
	end
	for _, path in { "char/lvl", "char/dungeons", "char/abyss", "char/ascDone", "acc/bag", "party" } do w:on(path, function() draw() end) end
	-- расстояние до входа меняется на ходу
	local near = atEntrance(id)
	task.spawn(function()
		while w.frame and w.frame.Parent do
			task.wait(0.5)
			if w.shown and atEntrance(id) ~= near then
				near = not near
				draw()
			end
		end
	end)
end

return {
	id = "dungeon", title = { en = "Dungeon", ru = "Подземелье" }, icon = "dungeon", w = 1120, h = 660,
	build = build,
}
