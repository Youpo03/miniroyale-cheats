--!nonstrict
--[[ Гильдия: guild{npc?, tab?}. Без гильдии — основать (у Каэлена) или найти; с гильдией — обзор, участники, задачи недели,
хранилище, журнал. Приглашение GuildInvite слушается при загрузке модуля. ]]
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip, Pack = require(UI.Slot), require(UI.Tip), require(UI.Pack)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Text = require(S.Game.Text)
local Quests = require(S.Game.Quests)
local G = Data.guild
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local POWER = { leader = 3, officer = 2, member = 1 }

Ctl.Net.on("GuildInvite", function(v)
	Ctl.Toast.ask("guild" .. v.id, Theme.rich(Theme.esc(v.from), "goldHi", true) .. L(" invites you to the guild ", " зовёт в гильдию ") .. Theme.rich(Theme.esc(`{v.name} [{v.tag}]`), G.COLORS[v.color], true) .. ` · {L("lv.", "ур.")} {v.lvl}`, { icon = G.ICONS[v.icon] or "guild", time = 60 }, function(yes)
		task.spawn(Ctl.ask, if yes then "Guild.join" else "Guild.decline", v.id)
	end)
end)

local function rankName(r: string): string
	for _, q in G.RANKS do if q.id == r then return Loc.t(q.name) end end
	return r
end
local function emblem(parent, icon: number, color: number, n: number, o)
	o = o or {}
	local c = G.COLORS[color] or "c8c8d0"
	local f = Ui.frame(parent, { s = U(0, n, 0, n), p = o.p, a = o.a, o = o.o, bg = Theme.shade(Theme.color(c), -0.72), corner = math.floor(n / 6), stroke = { c, 2 } })
	Comp.icon(f, G.ICONS[icon] or "guild", { size = math.floor(n * 0.68), color = c, a = "c", p = U(0.5, 0, 0.5, 0) })
	return f
end
local function kaelen(): boolean
	local root = Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (Ctl.player:GetAttribute("Dungeon") or 0) ~= 0 then return false end
	local x, z = Quests.npcPos("kaelen")
	return (root.Position.X - x) ^ 2 + (root.Position.Z - z) ^ 2 < 22 ^ 2
end
--- Запрос с выключенной на время кнопкой. after(ok, ответ)
local function send(btn, after, ...)
	local a = table.pack(...)
	if btn then Comp.enable(btn, false) end
	task.spawn(function()
		local ok, res = Ctl.ask(table.unpack(a, 1, a.n))
		if btn and btn.Parent then Comp.enable(btn, true) end
		if after then after(ok, res) end
	end)
end
local function modText(mods): string
	local out = {}
	for _, m in mods do table.insert(out, Text.stat(m[1], m[2])) end
	return table.concat(out, ", ")
end
local function levelText(i: number): string
	local q = G.LEVELS[i]
	local out = {}
	if q.text then table.insert(out, Loc.t(q.text)) end
	if q.mods then table.insert(out, modText(q.mods)) end
	if q.cap and not q.text then table.insert(out, L("Members: ", "Мест: ") .. q.cap) end
	if q.bank and not q.text then table.insert(out, L("Vault slots: ", "Ячеек хранилища: ") .. q.bank) end
	return table.concat(out, "; ")
end
--- Сумма бонусов до уровня.
local function bonuses(lvl: number)
	local sum, order = {}, {}
	for i = 1, lvl do
		for _, m in G.LEVELS[i].mods or {} do
			if not sum[m[1]] then table.insert(order, m[1]) end
			sum[m[1]] = (sum[m[1]] or 0) + m[2]
		end
	end
	local out = {}
	for _, id in order do table.insert(out, Text.stat(id, sum[id])) end
	return out
end
--- Выбор значка и цвета.
local function picker(parent, sel, n: number, order: number, changed)
	local box = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 5, wrap = true, o = order })
	local cols = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 6, wrap = true, o = order + 1 })
	local function draw()
		Ui.clear(box)
		Ui.clear(cols)
		for i, name in G.ICONS do
			local b = Ui.press(box, { s = U(0, n, 0, n), o = i, name = "icon" .. i }, function()
				sel.icon = i
				draw()
				changed()
			end)
			Ui.frame(b, { s = U(1, 0, 1, 0), bg = "0c0f17", corner = 5, stroke = { if sel.icon == i then "gold" else "line", if sel.icon == i then 2 else 1 }, z = 0 })
			Comp.icon(b, name, { size = n - 10, color = if sel.icon == i then G.COLORS[sel.color] else "dim", a = "c", p = U(0.5, 0, 0.5, 0) })
		end
		for i, c in G.COLORS do
			local b = Ui.press(cols, { s = U(0, n, 0, math.floor(n * 0.7)), o = i, name = "color" .. i }, function()
				sel.color = i
				draw()
				changed()
			end)
			Ui.frame(b, { s = U(1, 0, 1, 0), bg = c, corner = 5, stroke = { if sel.color == i then "ffffff" else "000000", if sel.color == i then 2 else 1 } })
		end
	end
	draw()
end

---------------------------------------------------------------- без гильдии
local function drawCreate(parent, w)
	local small = w.compact
	local W = w.size.X
	local lw = math.floor(W * 0.36)
	local sel = w.mem.new or { icon = 1, color = 1, name = "", tag = "", motto = "" }
	w.mem.new = sel
	local left = Comp.card(parent, { s = U(0, lw, 1, 0) })
	local right = Comp.card(parent, { s = U(0, W - lw - 10, 1, 0), p = U(0, lw + 10, 0, 0) })
	local col = Comp.scroll(left, { s = U(1, -12, 1, -12), p = U(0, 6, 0, 6), gap = if small then 5 else 10, ax = "c" })
	local preview = Ui.frame(col, { s = U(1, 0, 0, if small then 92 else 158), list = "y", gap = 6, ax = "c", ay = "c", o = 1 })
	local function redraw()
		Ui.clear(preview)
		emblem(preview, sel.icon, sel.color, if small then 56 else 100, { o = 1 })
		Ui.text(preview, (if sel.name ~= "" then Theme.esc(sel.name) else L("Guild name", "Имя гильдии")) .. (if sel.tag ~= "" then ` [{Theme.esc(sel.tag)}]` else ""), { size = if small then 16 else 22, font = "title", color = G.COLORS[sel.color], rich = true, s = U(1, 0, 0, if small then 22 else 30), x = "c", trunc = true, o = 2 })
	end
	redraw()
	Ui.text(col, L("A guild is a reason to come back: shared vault, weekly work and bonuses that grow with every member's deeds.", "Гильдия — повод возвращаться: общее хранилище, задачи на неделю и бонусы, которые растут от дел каждого."), { size = 13, color = "dim", wrap = true, x = "c", s = U(1, -10, 0, 0), auto = "y", o = 2 })
	Comp.head(col, L("What opens", "Что открывается"), { o = 3 })
	for i, q in { 1, 2, 10, 25 } do
		Ui.text(col, Theme.rich(L("lv. ", "ур. ") .. q, "goldHi", true) .. "  " .. levelText(q), { size = 12, rich = true, wrap = true, s = U(1, -10, 0, 0), auto = "y", o = 3 + i })
	end

	local form = Comp.scroll(right, { s = U(1, -16, 1, -(if small then 58 else 72)), p = U(0, 8, 0, 6), gap = if small then 6 else 9 })
	local names = Ui.frame(form, { s = U(1, 0, 0, 36), o = 1 })
	local function field(box, key: string)
		box.box.Text = sel[key]
		box.box:GetPropertyChangedSignal("Text"):Connect(function()
			sel[key] = box.box.Text
			redraw()
		end)
	end
	field(Comp.input(names, { s = U(0.68, -4, 1, 0), hint = L("Name, 3–20 letters", "Название, 3–20 букв"), max = G.NAME_MAX }, function() end), "name")
	field(Comp.input(names, { s = U(0.32, -4, 1, 0), p = U(0.68, 4, 0, 0), hint = L("Tag, 2–5", "Тег, 2–5"), max = G.TAG_MAX }, function() end), "tag")
	local m = Ui.frame(form, { s = U(1, 0, 0, 36), o = 2 })
	field(Comp.input(m, { s = U(1, 0, 1, 0), hint = L("Motto (optional)", "Девиз (по желанию)"), max = 80 }, function() end), "motto")
	Comp.head(form, L("Emblem and colour", "Герб и цвет"), { o = 3 })
	picker(form, sel, if small then 36 else 42, 4, redraw)

	local bar = Ui.frame(right, { s = U(1, -16, 0, if small then 48 else 60), a = V2(0, 1), p = U(0, 8, 1, -6) })
	local cost, enough = Comp.cost(bar, { gold = G.COST }, { a = V2(0, 0), p = U(0, 0, 0, 0) })
	local why = Ui.text(bar, "", { size = 12, color = "warn", s = U(1, -200, 0, 18), p = U(0, 0, 0, if small then 27 else 34), trunc = true })
	local near = kaelen()
	local make
	make = Comp.button(bar, if near then L("Found the guild", "Основать") else L("Show Kaelen", "Где Каэлен"), { s = U(0, 190, 0, if small then 40 else 46), a = V2(1, 0.5), p = U(1, 0, 0.5, 0), kind = "gold", size = 16, name = "create" }, function()
		if not kaelen() then
			local x, z = Quests.npcPos("kaelen")
			Ctl.Win.open("map", { x = x, z = z })
			return
		end
		if (utf8.len(sel.name) or 0) < 3 or (utf8.len(sel.tag) or 0) < 2 then
			Ctl.Toast.err("err_name")
			return
		end
		send(make, nil, "Guild.create", sel.name, sel.tag, sel.icon, sel.color, sel.motto)
	end)
	why.Text = if not near then L("Guilds are founded by Kaelen at the Hearth", "Гильдию основывают у Каэлена, в Очаге") elseif not enough then L("Not enough gold", "Не хватает золота") else ""
	Comp.enable(make, not near or enough)
end

local function drawFind(parent, w)
	local list = Comp.scroll(parent, { gap = 6 })
	local function fill(res, failed)
		Ui.clear(list)
		for i, q in res or {} do
			local c = Comp.card(list, { s = U(1, 0, 0, if w.compact then 56 else 64), o = i })
			emblem(c, q.icon, q.color, 44, { p = U(0, 8, 0.5, 0), a = V2(0, 0.5) })
			Ui.text(c, `{Theme.rich(Theme.esc(q.name), G.COLORS[q.color], true)} [{Theme.esc(q.tag)}]`, { size = 16, rich = true, p = U(0, 62, 0, 6), s = U(1, -210, 0, 22), trunc = true })
			Ui.text(c, `{L("lv.", "ур.")} {q.lvl} · {q.n}/{q.cap}{if q.motto ~= "" then " · " .. q.motto else ""}`, { size = 12, color = "dim", p = U(0, 62, 0, if w.compact then 31 else 36), s = U(1, -210, 0, 18), trunc = true })
			local full = q.n >= q.cap
			local b
			b = Comp.button(c, if full then L("Full", "Мест нет") elseif q.open then L("Join", "Вступить") else L("By invitation", "По приглашению"), { s = U(0, 134, 0, 34), a = V2(1, 0.5), p = U(1, -8, 0.5, 0), kind = if q.open and not full then "gold" else "slate", name = "join" .. i }, function() send(b, nil, "Guild.join", q.id) end)
			Comp.enable(b, q.open and not full)
		end
		if not res or #res == 0 then
			Comp.empty(list, "guild", if failed then L("The guild list is unavailable right now", "Список гильдий сейчас недоступен") elseif res then L("No guilds yet. Be the first!", "Гильдий пока нет. Основай первую!") else L("Looking…", "Ищем…"), { o = 1 })
		end
	end
	fill(nil)
	task.spawn(function()
		local ok, res = Ctl.quiet("Guild.list")
		if list.Parent then fill(if ok then res else {}, not ok) end
	end)
end

---------------------------------------------------------------- в гильдии
local function membersSorted(g)
	local l = {}
	for uid, m in g.members do table.insert(l, { uid, m }) end
	table.sort(l, function(a, b)
		local x, y = a[2], b[2]
		if POWER[x.r] ~= POWER[y.r] then return POWER[x.r] > POWER[y.r] end
		if (g.online[a[1]] == true) ~= (g.online[b[1]] == true) then return g.online[a[1]] == true end
		return (x.c or 0) > (y.c or 0)
	end)
	return l
end

local function editModal(g)
	local sel = { icon = g.icon, color = g.color }
	local open, all, motto = g.open == true, g.all == true, g.motto or ""
	Comp.modal(L("Guild settings", "Настройки гильдии"), { w = 520 }, function(body, close)
		picker(body, sel, 34, 1, function() end)
		local mr = Ui.frame(body, { s = U(1, 0, 0, 34), o = 3 })
		local inp = Comp.input(mr, { s = U(1, 0, 1, 0), hint = L("Motto", "Девиз"), max = 80 }, function() end)
		inp.box.Text = motto
		local function flag(order: number, t: string, v: boolean, fn)
			local r = Ui.frame(body, { s = U(1, 0, 0, 30), o = order })
			Ui.text(r, t, { size = 14, s = U(1, -66, 1, 0), wrap = true })
			Comp.toggle(r, v, { a = V2(1, 0.5), p = U(1, -4, 0.5, 0) }, fn)
		end
		flag(4, L("Anyone may join", "Вступить может любой"), open, function(v) open = v end)
		flag(5, L("Members may take from the vault", "Участники берут из хранилища"), all, function(v) all = v end)
		local row = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 6 })
		Comp.button(row, L("Cancel", "Отмена"), { s = U(0, 150, 1, 0), o = 1 }, close)
		Comp.button(row, L("Save", "Сохранить"), { s = U(0, 170, 1, 0), kind = "gold", o = 2 }, function()
			close()
			send(nil, nil, "Guild.edit", { icon = sel.icon, color = sel.color, motto = inp.box.Text, open = open, all = all })
		end)
	end)
end

local TABS = {}
function TABS.info(parent, w, g)
	local small = w.compact
	local W = w.size.X
	local lw = math.floor(W * 0.46)
	local me = g.members[tostring(Ctl.uid)]
	local left = Comp.card(parent, { s = U(0, lw, 1, 0) })
	local col = Comp.scroll(left, { s = U(1, -12, 1, -12), p = U(0, 6, 0, 6), gap = if small then 6 else 10 })
	local top = Ui.frame(col, { s = U(1, 0, 0, if small then 62 else 90), o = 1 })
	local n = if small then 56 else 86
	emblem(top, g.icon, g.color, n, { p = U(0, 2, 0, 2) })
	Ui.text(top, `{Theme.rich(Theme.esc(g.name), G.COLORS[g.color], true)} [{Theme.esc(g.tag)}]`, { size = if small then 17 else 23, font = "title", rich = true, p = U(0, n + 12, 0, 2), s = U(1, -n - 14, 0, if small then 24 else 30), trunc = true })
	local on = 0
	for _ in g.online do on += 1 end
	local count = 0
	for _ in g.members do count += 1 end
	Ui.text(top, L("Level ", "Уровень ") .. g.lvl .. ` · {count}/{g.cap} · {L("online ", "в игре ")}{on}`, { size = 12, color = "dim", p = U(0, n + 12, 0, if small then 28 else 36), s = U(1, -n - 14, 0, 18), trunc = true })
	if not small then Ui.text(top, if (g.motto or "") ~= "" then `«{g.motto}»` else "", { size = 13, font = "lore", color = "faint", p = U(0, n + 12, 0, 58), s = U(1, -n - 14, 0, 32), wrap = true }) end
	local max = g.lvl >= Balance.GUILD_MAX_LEVEL
	local xp = Comp.bar(col, { s = U(1, 0, 0, 18), c1 = "goldHi", c2 = "goldLo", o = 2, text = "", size = 12 })
	xp.set(if max then 1 else g.xp / g.next, if max then L("Highest level", "Высший уровень") else Format.short(g.xp) .. " / " .. Format.short(g.next) .. L(" XP", " опыта"), true)
	if not max then
		Ui.text(col, Theme.rich(L("Next level: ", "Дальше: "), "goldHi", true) .. levelText(g.lvl + 1), { size = 13, rich = true, wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 3 })
	end
	-- казна
	local tr = Ui.frame(col, { s = U(1, 0, 0, 34), o = 4 })
	Ui.text(tr, L("Donated in total", "Казна (вложено всего)"), { size = 13, color = "dim", s = U(0.55, 0, 0, 16) })
	Comp.gold(tr, g.gold, { p = U(0, 0, 0, 15) })
	local give
	give = Comp.button(tr, L("Donate", "Пожертвовать"), { s = U(0, 140, 0, 34), a = V2(1, 0), p = U(1, 0, 0, 0), kind = "gold", name = "donate" }, function()
		local have = State.gold()
		if have < 100 then
			Ctl.Toast.err("err_gold")
			return
		end
		Comp.amount(L("Donate to the guild", "Пожертвовать гильдии"), L("Every 20 gold gives the guild 1 experience. Donations do not come back.", "Каждые 20 золота — 1 опыт гильдии. Пожертвованное не возвращается."), have, function(v)
			if v < 100 then
				Ctl.Toast.err("err_args")
				return
			end
			send(give, nil, "Guild.donate", v)
		end, { min = 100, value = math.min(1000, have) })
	end)
	local row = Ui.frame(col, { s = U(1, 0, 0, 34), list = "x", gap = 8, o = 5 })
	local bw = math.floor((lw - 30) / 2)
	if POWER[me.r] >= 2 then Comp.button(row, L("Settings", "Настройки"), { s = U(0, bw, 1, 0), icon = "settings", o = 1, name = "edit" }, function() editModal(g) end) end
	local quit
	quit = Comp.button(row, L("Leave guild", "Покинуть"), { s = U(0, bw, 1, 0), kind = "red", o = 2, name = "leave" }, function()
		Comp.confirm(L("Leave the guild?", "Покинуть гильдию?"), L("Your contribution stays with the guild. The last member closes it.", "Твой вклад останется гильдии. Если ты последний, гильдия закроется."), { kind = "red" }, function() send(quit, nil, "Guild.leave") end)
	end)

	local right = Comp.card(parent, { s = U(0, W - lw - 10, 1, 0), p = U(0, lw + 10, 0, 0) })
	local lv = Comp.scroll(right, { s = U(1, -12, 1, -12), p = U(0, 6, 0, 6), gap = 4 })
	local act = bonuses(g.lvl)
	Comp.head(lv, L("Bonuses of every member", "Бонусы каждого участника"), { o = 1 })
	Ui.text(lv, if #act > 0 then table.concat(act, "\n") else L("The first bonus comes at level 2.", "Первый бонус — на 2-м уровне."), { size = 14, color = if #act > 0 then "9fe0a0" else "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 2 })
	Comp.head(lv, L("Path of levels", "Путь уровней"), { o = 3 })
	for i = 1, #G.LEVELS do
		local got = i <= g.lvl
		local r = Ui.frame(lv, { s = U(1, 0, 0, 0), auto = "y", o = 3 + i })
		Comp.icon(r, if got then "check" else "lock", { size = 14, color = if got then "good" else "faint", p = U(0, 2, 0, 1) })
		Ui.text(r, tostring(i), { size = 13, font = "bold", color = if i == g.lvl + 1 then "goldHi" elseif got then "text" else "faint", p = U(0, 22, 0, 0), s = U(0, 24, 0, 16) })
		Ui.text(r, levelText(i), { size = 13, color = if i == g.lvl + 1 then "goldHi" elseif got then "text" else "faint", wrap = true, p = U(0, 50, 0, 0), s = U(1, -52, 0, 0), auto = "y" })
	end
end

function TABS.members(parent, w, g)
	local small = w.compact
	local me = g.members[tostring(Ctl.uid)]
	local my = POWER[me.r]
	local top = Ui.frame(parent, { s = U(1, 0, 0, 34) })
	local list = Comp.scroll(parent, { s = U(1, 0, 1, if my >= 2 then -42 else 0), p = U(0, 0, 0, if my >= 2 then 42 else 0), gap = 4 })
	if my >= 2 then
		local box = Comp.input(top, { s = U(1, -150, 0, 34), hint = L("Invite a player by name", "Позвать игрока по имени"), icon = "search", max = 24 }, function() end)
		local inv
		inv = Comp.button(top, L("Invite", "Позвать"), { s = U(0, 140, 0, 34), a = V2(1, 0), p = U(1, 0, 0, 0), kind = "gold", name = "invite" }, function()
			if #box.box.Text < 2 then
				Ctl.Toast.err("err_player")
				return
			end
			send(inv, function(ok) if ok then Ctl.Toast.show(L("Invitation sent", "Приглашение отправлено")) end end, "Guild.invite", box.box.Text)
		end)
	end
	for i, q in membersSorted(g) do
		local uid, m = q[1], q[2]
		local on = g.online[uid] == true
		local cls = Data.classes[m.k] or Data.classes.warrior
		local c = Comp.card(list, { s = U(1, 0, 0, if small then 46 else 50), o = i, on = uid == tostring(Ctl.uid) })
		Comp.icon(c, "class_" .. cls.id, { size = 26, color = cls.color, p = U(0, 9, 0.5, 0), a = V2(0, 0.5) })
		Ui.text(c, m.n, { size = 14, font = "bold", color = if on then "text" else "dim", p = U(0, 44, 0, 4), s = U(0.42, -44, 0, 20), trunc = true })
		Ui.text(c, `{Loc.t(cls.name)} · {L("lv.", "ур.")} {m.l}`, { size = 12, color = "dim", p = U(0, 44, 0, 25), s = U(0.42, -44, 0, 18), trunc = true })
		Ui.text(c, rankName(m.r), { size = 13, font = "bold", color = if m.r == "leader" then "goldHi" elseif m.r == "officer" then "9cc8f8" else "dim", p = U(0.42, 0, 0, 4), s = U(0.2, 0, 0, 20), trunc = true })
		Ui.text(c, if on then L("online", "в игре") else L("offline", "не в игре"), { size = 12, color = if on then "good" else "faint", p = U(0.42, 0, 0, 25), s = U(0.2, 0, 0, 18) })
		Ui.text(c, L("Contribution ", "Вклад ") .. Format.short(m.c or 0), { size = 12, color = "dim", p = U(0.62, 0, 0, 0), s = U(0.22, 0, 1, 0), trunc = true })
		if uid ~= tostring(Ctl.uid) and my >= 2 and my > POWER[m.r] then
			local b
			b = Comp.button(c, L("Manage", "Действия"), { s = U(0, 100, 0, 34), a = V2(1, 0.5), p = U(1, -6, 0.5, 0), name = "manage" .. uid }, function()
				local acts = {}
				if my >= 3 then
					if m.r == "member" then table.insert(acts, { L("Make officer", "Сделать офицером"), "crown", function() send(b, nil, "Guild.rank", uid, "officer") end })
					else table.insert(acts, { L("Make member", "Разжаловать"), "minus", function() send(b, nil, "Guild.rank", uid, "member") end }) end
					table.insert(acts, { L("Pass leadership", "Передать главенство"), "crown", function()
						Comp.confirm(L("Pass leadership?", "Передать главенство?"), m.n .. L(" will lead the guild, you become an officer.", " возглавит гильдию, ты станешь офицером."), {}, function() send(b, nil, "Guild.rank", uid, "leader") end)
					end })
				end
				table.insert(acts, { L("Expel", "Исключить"), "cross", function()
					Comp.confirm(L("Expel from the guild?", "Исключить из гильдии?"), m.n, { kind = "red" }, function() send(b, nil, "Guild.kick", uid) end)
				end, "red" })
				Slot.popup(b, function(box) Ui.text(box, m.n, { size = 15, font = "head", color = "goldHi" }) end, acts)
			end)
		end
	end
end

function TABS.tasks(parent, w, g)
	local small = w.compact
	local list = Comp.scroll(parent, { gap = 6 })
	local week = g.week or { p = {}, done = {} }
	local left = 604800 - os.time() % 604800
	Ui.text(list, L("Everyone's deeds add up. Tasks renew in ", "Дела всех участников складываются. Новые задачи через ") .. `{left // 86400}{L("d ", " дн. ")}{left % 86400 // 3600}{L("h", " ч.")}`, { size = 13, color = "dim", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 0 })
	for i, t in G.TASKS do
		local done = week.done[t.id] == true
		local have = math.min(t.n, week.p[t.stat] or 0)
		local c = Comp.card(list, { s = U(1, 0, 0, if small then 52 else 64), o = i, on = done })
		Comp.icon(c, if done then "check" else "quests", { size = 26, color = if done then "good" else "gold", p = U(0, 10, 0.5, 0), a = V2(0, 0.5) })
		Ui.text(c, Loc.t(t.name), { size = 15, font = "bold", p = U(0, 46, 0, if small then 5 else 9), s = U(1, -220, 0, 20), trunc = true })
		Ui.text(c, "+" .. Format.int(t.xp) .. L(" guild XP", " опыта гильдии"), { size = 12, font = "bold", color = if done then "good" else "goldHi", a = "tr", p = U(1, -12, 0, if small then 6 else 10), s = U(0, 170, 0, 18), x = "r" })
		local bar = Comp.bar(c, { s = U(1, -58, 0, 16), p = U(0, 46, 1, if small then -22 else -28), c1 = if done then "5fae62" else "goldHi", c2 = if done then "2c5f38" else "goldLo", text = "", size = 11 })
		bar.set(have / t.n, if done then L("Done", "Выполнено") else Format.int(have) .. " / " .. Format.int(t.n), true)
	end
end

function TABS.bank(parent, w, g)
	local small = w.compact
	local W = w.size.X
	local lw = math.floor(W * 0.5)
	local me = g.members[tostring(Ctl.uid)]
	local take = g.all or POWER[me.r] >= 2
	local near = kaelen()
	local left = Comp.card(parent, { s = U(0, lw, 1, 0) })
	local n = if small then 44 else 56
	local used = 0
	for _ in g.bank do used += 1 end
	Comp.head(left, L("Guild vault ", "Хранилище гильдии ") .. `{used}/{g.slots}`, { s = U(1, -20, 0, 24), p = U(0, 10, 0, 8) })
	local grid = Comp.scroll(left, { s = U(1, -16, 1, -68), p = U(0, 8, 0, 36), grid = { n, n, 6 } })
	for i = 1, g.slots do
		local it = g.bank[tostring(i)]
		local c = Ui.press(grid, { s = U(0, n, 0, n), o = i, name = "bank" .. i, sound = false })
		Ui.frame(c, { s = U(1, 0, 1, 0), bg = "0c0f17", corner = 5, stroke = { if it then Theme.rarity and Theme.rarity(it.r) or "gold" else "lineSoft", 1 }, z = 0 })
		if it then
			Slot.icon(c, it, { s = U(1, -4, 1, -4), a = "c" })
			Tip.item(c, function() return it end)
			c.Activated:Connect(function()
				if not take then
					Ctl.Toast.err("err_rank")
					return
				end
				local name = Text.item(it).name
				Comp.confirm(L("Take from the vault?", "Взять из хранилища?"), type(name) == "string" and name or "", { yes = L("Take", "Взять") }, function() send(nil, nil, "Guild.take", tostring(i)) end)
			end)
		end
	end
	Ui.text(left, if take then L("Press an item to take it", "Нажми на вещь, чтобы взять") else L("Only officers may take items", "Брать вещи могут только офицеры"), { size = 12, color = "faint", a = V2(0, 1), p = U(0, 10, 1, -6), s = U(1, -20, 0, 18), x = "c" })
	local right = Comp.card(parent, { s = U(0, W - lw - 10, 1, 0), p = U(0, lw + 10, 0, 0) })
	Comp.head(right, L("Your bag — press to store", "Рюкзак: нажми, чтобы положить"), { s = U(1, -20, 0, 24), p = U(0, 10, 0, 8), size = 14 })
	local pn = if small then 42 else 50
	local cols = math.max(4, (W - lw - 40) // (pn + 6))
	local pack = Comp.scroll(right, { s = U(1, -16, 1, -44), p = U(0, 8, 0, 36), grid = { pn, pn, 6 } })
	local items = {}
	for k, it in State.char.inv do if not it.lk and not it.bd then table.insert(items, { k, it }) end end
	table.sort(items, function(a, b) return (tonumber(a[1]) or 0) < (tonumber(b[1]) or 0) end)
	for i, q in items do
		local k, it = q[1], q[2]
		local c = Ui.press(pack, { s = U(0, pn, 0, pn), o = i, name = "put" .. k, sound = false }, function()
			send(nil, nil, "Guild.put", "inv/" .. k)
		end)
		Ui.frame(c, { s = U(1, 0, 1, 0), bg = "0c0f17", corner = 5, stroke = { "line", 1 }, z = 0 })
		Slot.icon(c, it, { s = U(1, -4, 1, -4), a = "c" })
		Tip.item(c, function() return it end)
	end
	if #items == 0 then Ui.text(right, L("Nothing to store: locked and bound items stay with you.", "Нечего положить: запертые и привязанные вещи остаются у тебя."), { size = 13, color = "faint", wrap = true, x = "c", a = "c", s = U(1, -40, 0, 40) }) end
end

local function logLine(e): string
	local _, kind, who, arg = e[1], e[2], Theme.esc(tostring(e[3])), e[4]
	local name = Theme.rich(who, "goldHi", true)
	local function item(a): string
		if type(a) ~= "table" then return "" end
		local u = a[3] and Data.uniques[a[3]]
		local b = Data.bases[a[1]]
		return Theme.esc(u and Loc.t(u.name) or b and Loc.t(b.name) or "?")
	end
	if kind == "found" then return name .. L(" founded the guild", ": гильдия основана")
	elseif kind == "join" then return name .. L(" joined", " теперь в гильдии")
	elseif kind == "leave" then return name .. L(" left", " уходит из гильдии")
	elseif kind == "kick" then return name .. L(" expelled ", ": исключён участник ") .. Theme.esc(tostring(arg))
	elseif kind == "rank" then return name .. L(" is now: ", " теперь ") .. rankName(tostring(arg)):lower()
	elseif kind == "gold" then return name .. L(" donated ", ": пожертвование ") .. Format.int(arg) .. L(" gold", " золота")
	elseif kind == "put" then return name .. L(" stored: ", " кладёт в хранилище: ") .. item(arg)
	elseif kind == "take" then return name .. L(" took: ", " берёт из хранилища: ") .. item(arg)
	elseif kind == "level" then return Theme.rich(L("The guild reached level ", "Гильдия достигла уровня ") .. tostring(arg), "good", true)
	elseif kind == "task" then
		for _, t in G.TASKS do if t.id == arg then return Theme.rich(L("Weekly task done: ", "Задача недели выполнена: ") .. Loc.t(t.name), "good", true) end end
	end
	return name .. " · " .. kind
end
function TABS.log(parent, w, g)
	local list = Comp.scroll(parent, { gap = 3 })
	for i, e in g.log or {} do
		local c = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", o = i, bg = "0b0d14", tr = if i % 2 == 0 then 0.75 else 0.4, corner = 4 })
		local ago = math.max(0, os.time() - e[1])
		local t = if ago < 3600 then `{math.max(1, ago // 60)}{L("m", " мин")}` elseif ago < 86400 then `{ago // 3600}{L("h", " ч")}` else `{ago // 86400}{L("d", " дн")}`
		Ui.text(c, t, { size = 12, color = "faint", p = U(0, 8, 0, 4), s = U(0, 56, 0, 18) })
		Ui.text(c, logLine(e), { size = 13, rich = true, wrap = true, p = U(0, 66, 0, 4), s = U(1, -72, 0, 0), auto = "y" })
		Ui.frame(c, { s = U(1, 0, 0, 4), p = U(0, 0, 0, 22) })
	end
end

local IN = { { "info", { "Overview", "Обзор" }, "guild" }, { "members", { "Members", "Участники" }, "party" }, { "tasks", { "Week", "Задачи" }, "quests" }, { "bank", { "Vault", "Хранилище" }, "stash" }, { "log", { "Journal", "Журнал" }, "codex" } }
local OUT = { { "create", { "Found", "Основать" }, "plus" }, { "find", { "Find a guild", "Найти гильдию" }, "search" } }

local function build(w)
	local holder = Ui.frame(w.body, { s = U(1, 0, 1, 0) })
	local mode, tab, tabs
	local function draw()
		local g = State.guild
		Ui.clear(holder)
		local f = Ui.frame(holder, { s = U(1, 0, 1, 0) })
		if g then
			if not g.members[tostring(Ctl.uid)] then return end
			TABS[tab](f, w, g)
		elseif tab == "find" then drawFind(f, w)
		else drawCreate(f, w) end
	end
	local function refresh()
		local m = if State.guild then "in" else "out"
		if m ~= mode then
			mode = m
			Ui.clear(w.mid)
			local list = {}
			for _, q in (if m == "in" then IN else OUT) do table.insert(list, { q[1], L(q[2][1], q[2][2]), if w.compact then nil else q[3] }) end
			local want = w.arg and w.arg.tab or w.mem.tab
			tab = list[1][1]
			for _, q in list do if q[1] == want then tab = q[1] end end
			tabs = Comp.tabs(w.mid, list, { s = U(1, 0, 0, if w.compact then 32 else 36), p = U(0, 0, 0.5, 0), a = V2(0, 0.5), gap = if w.compact then 0 else 4 }, function(id)
				tab = id
				w.mem.tab = id
				draw()
			end)
			tabs.select(tab, true)
		else draw() end
	end
	w:on("guild", refresh)
	w:on("char/inv", function() if State.guild and tab == "bank" then draw() end end)
	w:on("char/gold", function() if not State.guild and tab == "create" and not Ui.typing() then draw() end end)
	-- подошёл к Каэлену — кнопки меняются
	local near = kaelen()
	task.spawn(function()
		while holder.Parent do
			task.wait(0.5)
			if w.shown and kaelen() ~= near then
				near = not near
				if not State.guild and tab == "create" and not Ui.typing() then draw() end
			end
		end
	end)
end

return {
	id = "guild", title = { en = "Guild", ru = "Гильдия" }, icon = "guild", w = 1120, h = 660,
	build = build,
}
