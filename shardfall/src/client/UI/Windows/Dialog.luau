--!nonstrict
--[[ Разговор с жителем: портрет крупно, речь печатается, варианты — задания, расспросы, услуги. Открыть: Win.open("dialog", {npc="borin"}).
Зелья у алхимика улучшаются прямо в разговоре; отдых у Марты — тоже. ]]
local RunService = game:GetService("RunService")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot = require(UI.Slot)
local Journal = require(script.Parent.Quests)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Quests = require(S.Game.Quests)
local Costs = require(S.Game.Costs)
local Text = require(S.Game.Text)
local Monsters, Rig, Anim = require(S.Models.Monsters), require(S.Models.Rig), require(S.Models.Anim)
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local def = { id = "dialog", icon = "talk", w = 1060, h = 640, title = function(arg)
	local n = arg and Data.npcs[arg.npc]
	return if n then Loc.t(n.name) else L("Talk", "Разговор")
end }

---------------------------------------------------------------- портрет
local function portrait(w, parent, npc)
	local look = npc.look or {}
	local back = Ui.frame(parent, { s = U(1, -12, 1, if w.compact then -52 else -66), p = U(0, 6, 0, 6), bg = "ffffff", corner = 7, clip = true })
	Ui.grad(back, { "31384f", "171b29", "0a0c12" }, 90)
	if look.glow then
		local halo = Ui.frame(back, { s = U(1.1, 0, 0.7, 0), a = V2(0.5, 0.5), p = U(0.5, 0, 0.42, 0), bg = look.glow, corner = 400 })
		Ui.grad(halo, nil, 90, { 1, 0.82, 1 })
	end
	local stage = Comp.stage(back, { s = U(1, 0, 1, 0), turn = true })
	local r = Monsters.npc(npc.id, look):spawn(Monsters.npcScale(look))
	for _, p in r.parts do p.CanQuery, p.CanCollide = false, false end
	local h = (r.info.height or 5.6) * r.scale
	local pose = { t = 0, move = 0, phase = 0 }
	Rig.apply(r, CFrame.new(), Anim.pose(r, pose), false)
	-- по грудь: камера чуть сбоку, лицо — в верхней трети
	local target = Vector3.new(0, h * 0.7, 0)
	stage.set(r.model, { target = target, pos = target + Vector3.new(h * 0.32, h * 0.08, -h * 1.22), fov = 34 })
	local t = 0
	w.anim = function(dt: number)
		t += dt
		pose.t = t
		Rig.apply(r, CFrame.new(), Anim.pose(r, pose), true)
	end
	Ui.frame(back, { s = U(1, 0, 0, 40), a = "b", p = U(0.5, 0, 1, 0), bg = "07080c", fade = { 1, 0, 90 }, z = 3 })
	Ui.text(parent, Loc.t(npc.name), { size = if w.compact then 18 else 24, font = "title", color = "goldHi", x = "c", s = U(1, -12, 0, if w.compact then 22 else 30), p = U(0, 6, 1, if w.compact then -44 else -58), trunc = true })
	Ui.text(parent, Loc.t(npc.title), { size = 13, color = "dim", x = "c", s = U(1, -12, 0, 18), p = U(0, 6, 1, if w.compact then -22 else -27), trunc = true })
end

---------------------------------------------------------------- речь
local function say(w, text: string, instant: boolean?)
	local tx = w.speech
	if w.said == text then instant = true end
	w.said = text
	tx.Text = text
	w.typed, w.total = 0, utf8.len(text) or #text
	if instant then w.typed = w.total end
	tx.MaxVisibleGraphemes = if instant then -1 else 0
	w.speechBox.CanvasPosition = V2(0, 0)
end
local function typeStep(w, dt: number)
	if not w.total or w.typed >= w.total then return end
	w.typed += dt * 70
	w.speech.MaxVisibleGraphemes = if w.typed >= w.total then -1 else math.floor(w.typed)
end

---------------------------------------------------------------- строка выбора
local function option(w, parent, icon: string, text: string, order: number, o, fn)
	o = o or {}
	local b = Ui.press(parent, { name = o.name, s = U(1, 0, 0, if w.compact then 36 else 42), o = order }, fn)
	local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", corner = 6, stroke = { if o.gold then "gold" else "line", 1 }, z = 0 })
	Ui.grad(bg, if o.gold then { "3a3122", "241f18" } else { "252c3e", "191d2a" }, 90)
	Comp.lively(b, bg)
	Comp.icon(b, icon, { size = 20, color = o.color or "goldHi", a = "l", p = U(0, 12, 0.5, 0) })
	Ui.text(b, text, { size = 15, font = if o.gold then "bold" else "body", color = o.tcolor or "text", s = U(1, if o.right then -150 else -56, 1, 0), p = U(0, 44, 0, 0), trunc = true })
	if o.right then Ui.text(b, o.right, { size = 12, font = "bold", color = o.color or "dim", x = "r", s = U(0, 100, 1, 0), a = "tr", p = U(1, -12, 0, 0) }) end
	return b
end
local function footer(w, list)
	Ui.clear(w.foot)
	w.foot.Visible = list ~= nil
	local bh = if w.compact then 36 else 42
	w.content.Size = U(1, 0, 1, if list then -bh - 8 else 0)
	for i, q in list or {} do
		local b = Comp.button(w.foot, q[1], { kind = q[2], icon = q[3], h = bh, size = 15, o = i }, q[4])
		if q[5] then b.Name = q[5] end
		if q[6] then Comp.enable(b, false) end
	end
end

local views = {}
local function go(w, view: string, a, b)
	w.view, w.va, w.vb = view, a, b
	Ui.clear(w.content)
	w.content.CanvasPosition = V2(0, 0)
	footer(w, nil)
	views[view](w, a, b)
end
local function back(w) go(w, "main") end

---------------------------------------------------------------- услуги
local function far(w) return w.npc end
local function open(id: string, arg)
	Ctl.Win.open(id, arg)
end
local SERVICE = {
	shop = { "shop", "Show me your goods", "Покажи товар", function(w) open("shop", { id = w.def_.shop, npc = far(w) }) end },
	market = { "shop_market", "Show me your goods", "Покажи товар", function(w) open("shop", { id = w.def_.shop or "market", npc = far(w) }) end },
	smith = { "hammer", "Upgrade and reforge", "Улучшить и переделать вещи", function(w) open("craft", { npc = far(w) }) end },
	jewel = { "gem", "Work with gems", "Самоцветы: вставить и объединить", function(w) open("craft", { tab = "gems", npc = far(w) }) end },
	alchemy = { "alchemy", "Improve my flasks", "Улучшить зелья", function(w) go(w, "flasks") end },
	skills = { "skills", "Teach me skills and join runes", "Обучение умениям и руны", function(w) open("skills", { npc = far(w) }) end },
	stash = { "stash", "Open my stash", "Открыть сундук", function(w) open("stash", { npc = far(w) }) end },
	guild = { "guild", "Guild matters", "Дела гильдии", function(w) open("guild", { npc = far(w) }) end },
	party = { "party", "Find companions", "Найти спутников", function() open("party") end },
	board = { "quest_daily", "Errands of the day", "Поручения дня", function() open("quests", { tab = "daily" }) end },
	pets = { "pets", "Pets and eggs", "Питомцы и яйца", function(w) open("pets", { npc = far(w) }) end },
	abyss = { "svc_abyss", "Descend into the Abyss", "Спуститься в Бездну", function() open("dungeon", { id = "abyss" }) end },
	asc = { "asc", "Ascendancy", "Восхождение", function() open("tree", { tab = "asc" }) end },
	inn = { "inn", "Rest by the fire", "Отдохнуть у огня", function(w)
		if w.busy then return end
		w.busy = true
		task.spawn(function()
			local ok = Ctl.ask("World.use", "rest", "inn")
			w.busy = nil
			if ok and w.shown then
				say(w, L("Sit, eat, sleep a little. There. Your flasks are full and you look like a person again.", "Садись, поешь, вздремни. Вот. Фляги полные, и ты снова похож на человека."))
				Ctl.Toast.show(L("Rested: 15 minutes of bonus", "Отдых: бодрость на 15 минут"), { icon = "inn", color = "good" })
			end
		end)
	end },
}

---------------------------------------------------------------- виды
local function hasTopic(t): boolean return not t[3] or State.char.quests.done[t[3]] == true end

function views.main(w)
	local npc = w.def_
	say(w, Loc.t(w.hi))
	local f = Quests.forNpc(State.char, npc.id)
	local order = 0
	local c = w.content
	local function quest(q, mode: string)
		order += 1
		local _, color, icon = Journal.tag(q)
		local right = if mode == "turn" then L("hand in", "сдать") elseif mode == "take" then L("new quest", "задание") else L("in progress", "в работе")
		option(w, c, if mode == "turn" then "quest_ready" elseif mode == "take" then "quest_new" else icon, Loc.t(q.name), order, { gold = mode ~= "wait", color = if mode == "wait" then "dim" elseif mode == "turn" then "8fe06a" else color, right = right, name = "q_" .. q.id }, function() go(w, "quest", q.id, mode) end)
	end
	for _, q in f.turn do quest(q, "turn") end
	for _, q in f.take do quest(q, "take") end
	for _, q in f.wait do quest(q, "wait") end
	for i, t in npc.topics or {} do
		if hasTopic(t) then
			order += 1
			option(w, c, "talk", Loc.t(t[1]), order, { color = "8ab8ff", name = "topic" .. i }, function() go(w, "topic", i) end)
		end
	end
	for _, s in npc.services or {} do
		local v = SERVICE[s]
		if v then
			order += 1
			option(w, c, v[1], L(v[2], v[3]), order, { name = "svc_" .. s }, function() v[4](w) end)
		end
	end
	option(w, c, "exit", L("Goodbye", "До встречи"), order + 1, { color = "dim", tcolor = "dim", name = "bye" }, function() w:close() end)
end

function views.topic(w, i: number)
	local t = w.def_.topics[i]
	w.mem["read_" .. w.def_.id .. i] = true
	say(w, Loc.t(t[2]))
	Ui.text(w.content, "— " .. Loc.t(t[1]), { size = 15, color = "8ab8ff", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 1 })
	local n = 2
	for k, o in w.def_.topics do
		if k ~= i and hasTopic(o) then
			option(w, w.content, "talk", Loc.t(o[1]), n, { color = "8ab8ff", name = "topic" .. k }, function() go(w, "topic", k) end)
			n += 1
		end
	end
	footer(w, { { L("Back", "Назад"), "slate", "left", function() back(w) end, "back" } })
end

local function questHead(parent, q, order: number)
	local kind, color, icon = Journal.tag(q)
	local h = Ui.frame(parent, { s = U(1, 0, 0, 24), list = "x", gap = 8, ay = "c", o = order })
	Comp.icon(h, icon, { size = 20, color = color, o = 1 })
	Ui.text(h, Loc.t(q.name), { size = 17, font = "head", color = color, o = 2 })
	Comp.tag(h, L("level ", "уровень ") .. q.lvl, "dim", { o = 3 })
end

function views.quest(w, id: string, mode: string)
	local q = Data.quests[id]
	local a = State.char.quests.active[id]
	say(w, Loc.t(if mode == "turn" then q.done else q.desc))
	local c = w.content
	questHead(c, q, 1)
	if mode ~= "turn" then
		Comp.head(c, if a then L("Goals", "Цели") else L("What to do", "Что нужно сделать"), { o = 2, x = "l", size = 13 })
		Journal.goals(c, q, a, { o = 3 })
	end
	Comp.head(c, L("Reward", "Награда"), { o = 4, x = "l", size = 13 })
	Journal.chips(c, Journal.preview(q.reward, q.lvl), { o = 5 })
	local later = { L("Later", "Позже"), "slate", "left", function() back(w) end, "back" }
	if mode == "take" then
		footer(w, { later, { L("I'll do it", "Берусь"), "gold", "check", function()
			if w.busy then return end
			w.busy = true
			footer(w, { later, { L("I'll do it", "Берусь"), "gold", "check", function() end, "accept", true } })
			task.spawn(function()
				local ok = Ctl.ask("Quest.accept", id)
				w.busy = nil
				if not w.shown then return end
				if ok then
					if Ctl.Audio then Ctl.Audio.ui("quest") end
					go(w, "main")
				else go(w, "quest", id, mode) end
			end)
		end, "accept" } })
	elseif mode == "turn" then
		footer(w, { later, { L("Hand in", "Сдать задание"), "gold", "gift", function()
			if w.busy then return end
			w.busy = true
			footer(w, { later, { L("Hand in", "Сдать задание"), "gold", "gift", function() end, "turnin", true } })
			task.spawn(function()
				local ok, got = Ctl.ask("Quest.turnin", id)
				w.busy = nil
				if not w.shown then return end
				if ok then
					if Ctl.Audio then Ctl.Audio.ui("quest") end
					go(w, "reward", id, got)
				else go(w, "quest", id, mode) end
			end)
		end, "turnin" } })
	else
		local tracked = State.char.quests.track == id
		footer(w, {
			{ L("Back", "Назад"), "slate", "left", function() back(w) end, "back" },
			{ if tracked then L("Tracked", "Слежу за ним") else L("Track", "Следить"), if tracked then "slate" else "gold", "pin", function()
				task.spawn(function()
					if Ctl.ask("Quest.track", id) and w.shown then go(w, "quest", id, mode) end
				end)
			end, "track", tracked },
			{ L("Journal", "В журнале"), "slate", "quests", function() open("quests", { id = id }) end, "journal" },
		})
	end
end

function views.reward(w, id: string, got)
	local q = Data.quests[id]
	local c = w.content
	local band = Ui.frame(c, { s = U(1, 0, 0, if w.compact then 34 else 48), o = 1 })
	Comp.head(band, L("Quest complete", "Задание выполнено"), { s = U(1, 0, 1, 0), size = if w.compact then 18 else 24 })
	Ui.text(c, Loc.t(q.name), { size = 15, color = "dim", x = "c", s = U(1, 0, 0, 20), o = 2 })
	Journal.chips(c, got, { big = true, ax = "c", o = 3 })
	Ui.pop(band, 0.7, 0.25)
	footer(w, { { L("Onward", "Дальше"), "gold", "right", function()
		local nx = Quests.current(State.char)
		if q.kind == "story" and nx and nx.giver == q.turnin and State.char.quests.active[nx.id] then go(w, "quest", nx.id, "wait") else back(w) end
	end, "next" } })
end

function views.flasks(w)
	say(w, L("Every flask can be brewed stronger. Bring me herbs and coin, and do not ask what is in the pot.", "Любое зелье можно сварить покрепче. Неси травы и монеты — и не спрашивай, что в котле."), w.typed ~= nil and w.said ~= nil)
	local char = State.char
	local n = 0
	for _, fl in Data.list.flasks do
		n += 1
		local cur = char.flaskLvl[fl.id] or 0
		local card = Comp.card(w.content, { s = U(1, 0, 0, 0), auto = "y", o = n, pad = 8 })
		Comp.icon(card, fl.icon, { size = 26, color = fl.color, p = U(0, 0, 0, 0) })
		local col = Ui.frame(card, { s = U(1, -36, 0, 0), auto = "y", p = U(0, 36, 0, 0), list = "y", gap = 4 })
		Ui.text(col, Loc.t(fl.name) .. (if cur > 0 then " " .. Text.ROMAN[cur] else ""), { size = 15, font = "head", color = fl.color, s = U(1, 0, 0, 18), o = 1 })
		local v = fl.val[1] + (fl.val[2] - fl.val[1]) * (math.max(1, cur) - 1) / 9
		Ui.text(col, (string.gsub(Loc.t(fl.desc), "{v}", tostring(math.floor(v + 0.5)))), { size = 12, color = "dim", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 2 })
		if cur >= 10 then
			Ui.text(col, L("Brewed to the limit", "Крепче уже некуда"), { size = 13, font = "bold", color = "good", s = U(1, 0, 0, 18), o = 3 })
		else
			local gold, bag, lvl = Costs.flask(fl.id, cur)
			local row = Ui.frame(col, { s = U(1, 0, 0, 34), o = 3 })
			local _, ok = Comp.cost(row, { gold = gold, bag = bag }, { p = U(0, 0, 0.5, 0), a = V2(0, 0.5) })
			local low = char.lvl < lvl
			local b
			b = Comp.button(row, if low then L("Level ", "С уровня ") .. lvl elseif cur == 0 then L("Brew", "Сварить") else L("Stronger", "Покрепче"), { kind = "gold", s = U(0, 130, 0, 32), a = "r", p = U(1, 0, 0.5, 0), off = low or not ok }, function()
				Comp.enable(b, false)
				task.spawn(function()
					if not Ctl.ask("Flask.up", fl.id) and b.Parent then Comp.enable(b, true) end
				end)
			end)
			b.Name = "flask_" .. fl.id
		end
	end
	footer(w, { { L("Back", "Назад"), "slate", "left", function() back(w) end, "back" } })
end

---------------------------------------------------------------- окно
function def.build(w)
	local compact = w.compact
	local W, H = w.size.X, w.size.Y
	local pw = math.floor(math.min(if compact then 230 else 350, W * 0.34))
	w.side_ = Comp.card(w.body, { s = U(0, pw, 1, 0) })
	local right = Ui.frame(w.body, { s = U(1, -pw - 10, 1, 0), p = U(0, pw + 10, 0, 0) })
	local sh = math.floor(if compact then math.max(96, H * 0.3) else math.max(150, H * 0.3))
	local bubble = Comp.card(right, { s = U(1, 0, 0, sh), colors = { "262d40", "1c2130" }, stroke = { "goldLo", 1 } })
	local tail = Ui.frame(right, { s = U(0, 12, 0, 12), a = V2(0.5, 0.5), p = U(0, 0, 0, 30), bg = "242a3c", rot = 45, z = 0 })
	w.speechBox = Comp.scroll(bubble, { s = U(1, -12, 1, -10), p = U(0, 6, 0, 5), pad = { 12, if compact then 6 else 12 } })
	w.speech = Ui.text(w.speechBox, "", { size = if compact then 15 else 19, color = "text", wrap = true, s = U(1, 0, 0, 0), auto = "y" })
	-- нажатие по речи — дочитать сразу
	local skip = Ui.press(bubble, { name = "skip", s = U(1, -16, 1, 0), sound = false, z = 5 }, function()
		if w.typed and w.typed < w.total then
			w.typed = w.total
			w.speech.MaxVisibleGraphemes = -1
		end
	end)
	w.skip = skip
	local low = Ui.frame(right, { s = U(1, 0, 1, -sh - 8), p = U(0, 0, 0, sh + 8) })
	w.content = Comp.scroll(low, { s = U(1, 0, 1, 0), gap = if compact then 5 else 7 })
	w.foot = Ui.frame(low, { s = U(1, 0, 0, if compact then 36 else 42), a = "b", p = U(0.5, 0, 1, 0), list = "x", gap = 10, ax = "c", vis = false })
	w.trove:add(RunService.Heartbeat:Connect(function(dt)
		if not w.shown then return end
		typeStep(w, dt)
		if w.anim then w.anim(dt) end
		w.skip.Visible = w.typed ~= nil and w.typed < w.total
	end))
	local function refresh()
		if not w.shown or not w.def_ or w.busy then return end
		if w.view == "main" or w.view == "flasks" then
			local at = w.content.CanvasPosition
			go(w, w.view)
			w.content.CanvasPosition = at
		end
	end
	w:on("char/quests", refresh)
	w:on("char/flaskLvl", refresh)
end

function def.open(w, arg)
	local npc = arg and Data.npcs[arg.npc]
	if not npc then
		task.defer(function() w:close() end)
		return
	end
	w.npc, w.def_, w.busy, w.said = npc.id, npc, nil, nil
	w.hi = npc.hi[math.random(#npc.hi)]
	Ui.clear(w.side_)
	portrait(w, w.side_, npc)
	go(w, "main")
	task.spawn(function()
		-- сообщаем серверу, что поговорили: продвигает задания «поговорить»
		Ctl.quiet("Quest.talk", npc.id)
	end)
	if arg.quest and Data.quests[arg.quest] then go(w, "quest", arg.quest, arg.mode or "wait") end
	if arg.topic and npc.topics and npc.topics[arg.topic] then go(w, "topic", arg.topic) end
	if arg.view == "flasks" then go(w, "flasks") end
	if arg.instant then
		w.typed = w.total
		w.speech.MaxVisibleGraphemes = -1
	end
end

function def.close(w) w.anim = nil end

return def
