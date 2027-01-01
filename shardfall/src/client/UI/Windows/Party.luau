--!nonstrict
--[[ Отряд: свои четыре места, приглашения по имени и из списка игроков, открытые отряды сервера.
Приглашение PartyInvite слушается при загрузке модуля. ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot = require(UI.Slot)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

Ctl.Net.on("PartyInvite", function(v)
	Ctl.Toast.ask("party" .. v.id, Theme.rich(Theme.esc(v.from), "goldHi", true) .. L(" invites you to a party", " зовёт тебя в отряд") .. ` ({v.n}/{Balance.PARTY_MAX})`, { icon = "party" }, function(yes)
		if yes then task.spawn(Ctl.ask, "Party.join", v.id) end
	end)
end)

local function noteName(note): string
	if not note or note == "world" then return L("Adventures in the world", "Походы по миру") end
	local d = Data.dungeons[note] or Data.regions[note]
	return d and Loc.t(d.name) or note
end
local function noteOptions()
	local l = { { "world", noteName("world") } }
	for _, d in Data.list.dungeons do if not d.hidden then table.insert(l, { d.id, noteName(d.id) }) end end
	return l
end

local function send(btn, ...)
	local a = table.pack(...)
	if btn then Comp.enable(btn, false) end
	task.spawn(function()
		Ctl.ask(table.unpack(a, 1, a.n))
		task.wait(0.4)
		if btn and btn.Parent then Comp.enable(btn, true) end
	end)
end

local function build(w)
	local small = w.compact
	local W = w.size.X
	local lw = math.floor(W * 0.48)
	local rw = W - lw - 10
	local mine = Comp.card(w.body, { s = U(0, lw, 1, 0) })
	local other = Comp.card(w.body, { s = U(0, rw, 1, 0), p = U(0, lw + 10, 0, 0) })

	---------------------------------------------------------------- свой отряд
	local left = Ui.frame(mine, { s = U(1, -16, 1, -12), p = U(0, 8, 0, 6) })
	local fh = if small then 80 else 128
	local rows = Comp.scroll(left, { s = U(1, 0, 1, -fh - 4), gap = if small then 4 else 8 })
	local foot = Ui.frame(left, { s = U(1, 0, 0, fh), a = V2(0, 1), p = U(0, 0, 1, 0) })
	local note = w.mem.note or "world"
	local function drawMine()
		Ui.clear(rows)
		Ui.clear(foot)
		local pt = State.party
		local lead = not pt or pt.leader == Ctl.uid
		Comp.head(rows, L("Your party", "Твой отряд") .. ` {pt and #pt.members or 1}/{Balance.PARTY_MAX}`, { o = 0 })
		local h = if small then 44 else 72
		local members = pt and pt.members or { { Ctl.uid, Ctl.player.DisplayName, State.char.name, State.char.class, State.char.lvl } }
		for i = 1, Balance.PARTY_MAX do
			local m = members[i]
			local c = Comp.card(rows, { s = U(1, 0, 0, h), o = i, on = m ~= nil and m[1] == Ctl.uid, colors = if m then nil else { "141722", "10121a" } })
			if not m then
				Comp.icon(c, "plus", { size = 18, color = "faint", p = U(0, 14, 0.5, 0), a = V2(0, 0.5) })
				Ui.text(c, L("Free place", "Свободное место"), { size = 14, color = "faint", p = U(0, 44, 0, 0), s = U(1, -50, 1, 0) })
				continue
			end
			local cls = Data.classes[m[4]]
			local n = if small then 30 else 46
			local face = Ui.frame(c, { s = U(0, n, 0, n), p = U(0, 8, 0.5, 0), a = V2(0, 0.5), bg = "0c0f17", corner = 999, stroke = { cls.color, 1.5 } })
			Comp.icon(face, "class_" .. m[4], { size = n - 12, color = cls.color, a = "c", p = U(0.5, 0, 0.5, 0) })
			local btns = if pt and lead and m[1] ~= Ctl.uid then (if small then 76 else 84) else 0
			local x = n + 18
			local nm = Ui.frame(c, { s = U(1, -x - btns - 6, 0, 20), p = U(0, x, 0, if small then 3 else 14), list = "x", gap = 5 })
			if pt and m[1] == pt.leader then Comp.icon(nm, "crown", { size = 15, color = "goldHi", o = 1 }) end
			Ui.text(nm, m[2], { size = if small then 14 else 16, font = "bold", o = 2 })
			Ui.text(c, `{if m[3] ~= "" then m[3] .. " · " else ""}{Loc.t(cls.name)} · {L("lv.", "ур.")} {m[5]}`, { size = 12, color = "dim", p = U(0, x, 0, if small then 23 else 40), s = U(1, -x - btns - 6, 0, 16), trunc = true })
			if btns > 0 then
				local n2 = if small then 34 else 36
				local b1
				b1 = Comp.iconButton(c, "crown", { n = n2, a = V2(1, 0.5), p = U(1, -n2 - 12, 0.5, 0), tip = L("Make leader", "Передать лидерство"), name = "lead" .. m[1] }, function() send(b1, "Party.lead", m[1]) end)
				local b2
				b2 = Comp.iconButton(c, "cross", { n = n2, a = V2(1, 0.5), p = U(1, -6, 0.5, 0), kind = "red", tip = L("Remove from party", "Исключить из отряда"), name = "kick" .. m[1] }, function() send(b2, "Party.kick", m[1]) end)
			end
		end
		-- низ: открытый набор и выход
		local open = pt ~= nil and pt.open == true
		local r1 = Ui.frame(foot, { s = U(1, 0, 0, if small then 34 else 36) })
		Ui.text(r1, L("Open to everyone", "Открытый набор"), { size = 14, font = "bold", s = U(1, -70, 1, 0), color = if lead then "text" else "faint" })
		local tg = Comp.toggle(r1, open, { a = V2(1, 0.5), p = U(1, -4, 0.5, 0) }, function(v)
			if not lead then return end
			send(nil, "Party.open", v, note)
		end)
		if not small then
			Ui.text(foot, L("Others on this server will see the party and can join without an invitation.", "Отряд увидят другие на сервере и смогут вступить без приглашения."), { size = 12, color = "faint", wrap = true, s = U(1, 0, 0, 32), p = U(0, 0, 0, 38) })
		end
		local r2 = Ui.frame(foot, { s = U(1, 0, 0, 36), a = V2(0, 1), p = U(0, 0, 1, 0) })
		local goal
		goal = Comp.button(r2, L("Goal: ", "Цель: ") .. noteName(open and pt.note or note), { s = U(1, if pt then -128 else 0, 0, 34), size = 13, name = "goal" }, function()
			local l = {}
			for _, q in noteOptions() do
				table.insert(l, { q[2], "dungeon", function()
					note = q[1]
					w.mem.note = note
					if open then send(nil, "Party.open", true, note) else drawMine() end
				end })
			end
			Slot.popup(goal, function(box) Ui.text(box, L("What the party is for", "Куда собирается отряд"), { size = 15, font = "head", color = "goldHi" }) end, l)
		end)
		Comp.enable(goal, lead)
		if pt then
			local lv
			lv = Comp.button(r2, L("Leave", "Выйти"), { s = U(0, 120, 0, 34), a = V2(1, 0), p = U(1, 0, 0, 0), kind = "red" }, function() send(lv, "Party.leave") end)
		end
	end

	---------------------------------------------------------------- игроки и открытые отряды
	local right = Ui.frame(other, { s = U(1, -16, 1, -12), p = U(0, 8, 0, 6) })
	local holder = Ui.frame(right, { s = U(1, 0, 1, -40), p = U(0, 0, 0, 40) })
	local found, asked, alive = nil, false, nil
	local tab = w.mem.tab2 or "near"
	local function drawPlayers()
		Ui.clear(holder)
		local r = Ui.frame(holder, { s = U(1, 0, 0, 34) })
		local box
		local inv
		box = Comp.input(r, { s = U(1, -140, 0, 34), hint = L("Player name", "Имя игрока"), icon = "search", max = 24 }, function() end)
		local function byName()
			local t = box.box.Text
			if #t < 2 then
				Ctl.Toast.err("err_player")
				return
			end
			send(inv, "Party.invite", t)
		end
		inv = Comp.button(r, L("Invite", "Позвать"), { s = U(0, 130, 0, 34), a = V2(1, 0), p = U(1, 0, 0, 0), kind = "gold", name = "byName" }, byName)
		local list = Comp.scroll(holder, { s = U(1, 0, 1, -42), p = U(0, 0, 0, 42), gap = 4 })
		local pt = State.party
		local in_ = {}
		for _, m in pt and pt.members or {} do in_[m[1]] = true end
		local me = Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart")
		local all = {}
		for _, p in Players:GetPlayers() do
			if p ~= Ctl.player and p:GetAttribute("Class") and not in_[p.UserId] then
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				table.insert(all, { p, if me and root then (me.Position - root.Position).Magnitude else 1e9 })
			end
		end
		table.sort(all, function(a, b) return a[2] < b[2] end)
		for i, q in all do
			local p, dist = q[1], q[2]
			local cls = Data.classes[p:GetAttribute("Class")]
			local c = Comp.card(list, { s = U(1, 0, 0, 46), o = i })
			Comp.icon(c, "class_" .. cls.id, { size = 24, color = cls.color, p = U(0, 8, 0.5, 0), a = V2(0, 0.5) })
			Ui.text(c, p.DisplayName, { size = 14, font = "bold", p = U(0, 40, 0, 4), s = U(1, -204, 0, 20), trunc = true })
			local where = if (p:GetAttribute("Dungeon") or 0) ~= 0 then L("in a dungeon", "в подземелье") elseif p:GetAttribute("Party") then L("in a party", "в отряде") elseif dist < 120 then L("nearby", "рядом") else L("far away", "далеко")
			Ui.text(c, `{Loc.t(cls.name)} · {L("lv.", "ур.")} {p:GetAttribute("Level") or 1} · {where}`, { size = 12, color = "dim", p = U(0, 40, 0, 24), s = U(1, -204, 0, 16), trunc = true })
			local b
			b = Comp.button(c, L("Invite", "Позвать"), { s = U(0, 108, 0, 34), a = V2(1, 0.5), p = U(1, -6, 0.5, 0), name = "inv" .. p.UserId }, function() send(b, "Party.invite", p.UserId) end)
			Comp.enable(b, not p:GetAttribute("Party") and (not pt or pt.leader == Ctl.uid))
			local more
			more = Comp.iconButton(c, "trade", { n = 34, a = V2(1, 0.5), p = U(1, -120, 0.5, 0), tip = L("Trade, guild", "Обмен, гильдия"), name = "more" .. p.UserId }, function() Ctl.Social.menu(p.UserId, more) end)
		end
		if #all == 0 then Comp.empty(list, "party", L("Nobody else is here yet. Invite friends to the game.", "Пока никого больше нет. Позови друзей в игру."), { o = 1 }) end
	end
	local function drawOpen()
		Ui.clear(holder)
		local r = Ui.frame(holder, { s = U(1, 0, 0, 34) })
		Ui.text(r, L("Parties looking for people", "Отряды, которые зовут к себе"), { size = 13, color = "dim", s = U(1, -130, 1, 0), trunc = true })
		local list = Comp.scroll(holder, { s = U(1, 0, 1, -42), p = U(0, 0, 0, 42), gap = 4 })
		local function fill()
			Ui.clear(list)
			local n = 0
			for _, q in found or {} do
				if State.party and State.party.id == q.id then continue end
				n += 1
				local lead = q.members[1]
				for _, m in q.members do if m[1] == q.leader then lead = m end end
				local c = Comp.card(list, { s = U(1, 0, 0, 54), o = n })
				Ui.text(c, noteName(q.note), { size = 14, font = "bold", color = "goldHi", p = U(0, 10, 0, 5), s = U(1, -130, 0, 20), trunc = true })
				Ui.text(c, `{lead[2]} · {L("lv.", "ур.")} {lead[5]} · {#q.members}/{Balance.PARTY_MAX}`, { size = 12, color = "dim", p = U(0, 10, 0, 28), s = U(1, -210, 0, 18), trunc = true })
				local icons = Ui.frame(c, { s = U(0, 80, 0, 18), a = V2(1, 0), p = U(1, -120, 0, 28), list = "x", gap = 2, ax = "r" })
				for i, m in q.members do Comp.icon(icons, "class_" .. m[4], { size = 17, color = Data.classes[m[4]].color, o = i }) end
				local b
				b = Comp.button(c, L("Join", "Вступить"), { s = U(0, 104, 0, 34), a = V2(1, 0.5), p = U(1, -6, 0.5, 0), kind = "gold", name = "join" .. q.id }, function() send(b, "Party.join", q.id) end)
			end
			if n == 0 then Comp.empty(list, "search", if found then L("No open parties. Open yours — the switch is on the left.", "Открытых отрядов нет. Открой свой — переключатель слева.") else L("Looking…", "Ищем…"), { o = 1 }) end
		end
		local rf
		local function ask()
			if asked then return end
			asked = true
			Comp.enable(rf, false)
			task.spawn(function()
				local ok, res = Ctl.quiet("Party.list")
				if ok then found = res end
				task.wait(0.6)
				asked = false
				if list.Parent then
					Comp.enable(rf, true)
					fill()
				end
			end)
		end
		rf = Comp.button(r, L("Refresh", "Обновить"), { s = U(0, 120, 0, 32), a = V2(1, 0), p = U(1, 0, 0, 0) }, ask)
		fill()
		ask()
	end
	local function drawRight()
		if tab == "open" then drawOpen() else drawPlayers() end
	end
	Comp.tabs(right, { { "near", L("Players", "Игроки"), "party" }, { "open", L("Open parties", "Открытые отряды"), "search" } }, { s = U(1, 0, 0, 34) }, function(id)
		tab = id
		w.mem.tab2 = id
		drawRight()
	end).select(tab, true)
	w:on("party", function()
		drawMine()
		drawRight()
	end)
	-- игроки приходят и уходят
	alive = w.frame
	task.spawn(function()
		while alive.Parent do
			task.wait(4)
			local typing = Ui.typing()
			if w.shown and tab == "near" and not typing then drawPlayers() end
		end
	end)
end

return {
	id = "party", title = { en = "Party", ru = "Отряд" }, icon = "party", w = 1000, h = 620,
	build = build,
}
