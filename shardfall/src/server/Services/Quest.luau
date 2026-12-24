--!nonstrict
--[[ Задания на сервере: взять, продвинуть, сдать; поручения дня. Логика — Game/Quests.
Quest.event(player, ev) вызывают остальные службы: ev = {k = kill|talk|visit|dungeon|act|secret|touch|abyss|asc, id, …} ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Quests = require(RS.Shared.Game.Quests)
local Items = require(RS.Shared.Game.Items)
local Rng = require(RS.Shared.Core.Rng)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Quest = {}
local roll = math.random

---------------------------------------------------------------- награда
--- Выдаёт награду. r — таблица награды, lvl — уровень задания. Возвращает список того, что получено (для окна).
function Quest.reward(h, r, lvl: number)
	local got = {}
	local P, char = h.P, h.char
	local rng = Svc.Loot.rng
	if r.gold then
		local g = math.floor(Balance.gold(lvl) * 26 * r.gold)
		Svc.Loot.gold(h, g)
		table.insert(got, { "gold", g })
	end
	if r.xp then
		local xp = math.floor(Balance.xpToNext(math.min(lvl, char.lvl)) * r.xp)
		table.insert(got, { "xp", xp })
		Svc.Hero.xp(h, xp)
	end
	if r.pp then
		P:set("char/passivePts", char.passivePts + r.pp)
		table.insert(got, { "pp", r.pp })
	end
	if r.gear then
		local it = Items.make(rng, { il = math.max(lvl, 1), r = r.gear[2], want = r.gear[1], class = char.class, luck = 0.4 })
		if it then
			Svc.Loot.give(h, it)
			table.insert(got, { "item", it })
		end
	end
	for id, n in r.bag or {} do
		Svc.Loot.giveStack(h, id, n)
		table.insert(got, { "stack", id, n })
	end
	if r.gem then
		local id = Items.gemId(r.gem[1], r.gem[2])
		Svc.Loot.giveStack(h, id, 1)
		table.insert(got, { "stack", id, 1 })
	end
	if r.rune then
		-- руна, которая подходит хотя бы одному навыку героя
		local pool = {}
		for _, x in Data.list.runes do
			for sid in char.skills do
				local sk = Data.skills[sid]
				if sk and not sk.hid and require(RS.Shared.Game.SkillCalc).runeFits(x, sk) then
					table.insert(pool, x)
					break
				end
			end
		end
		local id = Items.runeId(rng:pick(if #pool > 0 then pool else Data.list.runes).id, r.rune)
		Svc.Loot.giveStack(h, id, 1)
		table.insert(got, { "stack", id, 1 })
	end
	if r.pet and not P.data.acc.pets[r.pet] then
		Svc.Pet.unlock(h, r.pet)
		table.insert(got, { "pet", r.pet })
	end
	if r.flaskup then
		for id, l in char.flaskLvl do if l < 10 then P:set("char/flaskLvl/" .. id, math.min(10, l + 1)) end end
		table.insert(got, { "flaskup", 1 })
	end
	return got
end

---------------------------------------------------------------- продвижение
local function advance(h, id: string, a, q)
	-- все цели шага выполнены?
	while a.st <= #q.steps do
		for i, g in q.steps[a.st] do if (a.p[tostring(i)] or 0) < Quests.need(g) then return end end
		a.st += 1
		a.p = {}
		h.P:touch("char/quests/active/" .. id, a)
		Net.fire(h.player, "QuestStep", id, a.st)
		-- цели «поговорить/побывать» могли быть выполнены заранее
		local goals = q.steps[a.st]
		if goals then
			for i, g in goals do
				if g[1] == "act" and g[2] == "alloc" then a.p[tostring(i)] = math.min(Quests.need(g), Svc.Grow.allocated(h))
				elseif g[1] == "act" and g[2] == "plus5" and Svc.Progress.get(h.player, "plusMax") >= 5 then a.p[tostring(i)] = 1
				elseif g[1] == "act" and g[2] == "resonance" and next(h.P.data.acc.known.res) then a.p[tostring(i)] = 1
				elseif g[1] == "secret" and h.char.world.secrets[g[2]] then a.p[tostring(i)] = 1
				elseif g[1] == "asc" and h.char.ascDone >= (g[2] or 1) then a.p[tostring(i)] = 1
				elseif g[1] == "abyss" and h.char.abyss.best >= g[2] then a.p[tostring(i)] = 1 end
			end
		end
	end
end
function Quest.event(player, ev)
	local h = Svc.Hero.of[player]
	if not h then return end
	local qs = h.char.quests
	for id, a in qs.active do
		local q = Data.quests[id]
		local goals = q and q.steps[a.st]
		if goals then
			local changed = false
			for i, g in goals do
				local k = tostring(i)
				local need, have = Quests.need(g), a.p[k] or 0
				if have < need then
					local n = Quests.gain(g, ev, roll)
					if n > 0 then
						a.p[k] = math.min(need, have + n)
						h.P:touch(`char/quests/active/{id}/p/{k}`, a.p[k])
						changed = true
					end
				end
			end
			if changed then advance(h, id, a, q) end
		end
	end
	local daily = qs.daily
	if daily then
		for i, e in daily.list do
			if not e.done and e.p < e.n then
				local n = Quests.gain(e.goal, ev, roll)
				if n > 0 then
					e.p = math.min(e.n, e.p + n)
					h.P:touch("char/quests/daily", daily)
				end
			end
		end
	end
end

---------------------------------------------------------------- поручения дня
function Quest.today(): number return math.floor(os.time() / 86400) end
function Quest.daily(h)
	local d = h.char.quests.daily
	local day = Quest.today()
	if d and d.day == day then return end
	h.P:set("char/quests/daily", { day = day, list = Quests.makeDaily(h.char.lvl, Rng.new(`daily{day}{h.player.UserId}{h.char.name}`)) })
end

--- Берёт задание (без проверок расстояния).
function Quest.give(h, id: string)
	local q = Data.quests[id]
	local a = { st = 1, p = {} }
	h.P:set("char/quests/active/" .. id, a)
	if not h.char.quests.track or q.kind == "story" then h.P:set("char/quests/track", id) end
	-- шаги, выполненные заранее
	local first = q.steps[1]
	for i, g in first do
		if g[1] == "act" and g[2] == "alloc" then a.p[tostring(i)] = math.min(Quests.need(g), Svc.Grow.allocated(h))
		elseif g[1] == "act" and g[2] == "plus5" and Svc.Progress.get(h.player, "plusMax") >= 5 then a.p[tostring(i)] = 1
		elseif g[1] == "act" and g[2] == "resonance" and next(h.P.data.acc.known.res) then a.p[tostring(i)] = 1
		elseif g[1] == "secret" and h.char.world.secrets[g[2]] then a.p[tostring(i)] = 1
		elseif g[1] == "asc" and h.char.ascDone >= (g[2] or 1) then a.p[tostring(i)] = 1
		elseif g[1] == "abyss" and h.char.abyss.best >= g[2] then a.p[tostring(i)] = 1 end
	end
	h.P:touch("char/quests/active/" .. id, a)
	advance(h, id, a, q)
end

--- Рядом ли житель (в мире, до 18 студов).
local function near(h, npc: string): boolean
	if not h.space or h.space.kind ~= "world" or not Data.npcs[npc] then return false end
	local x, z = Quests.npcPos(npc)
	return (h.x - x) ^ 2 + (h.z - z) ^ 2 < 20 ^ 2
end
Quest.near = near

function Quest.init()
	Net.handle("Quest.talk", { "string" }, 5, function(player, npc)
		local h = Svc.Hero.of[player]
		if not h or not near(h, npc) then return false, "err_far" end
		Quest.event(player, { k = "talk", id = npc })
		if npc == "marta" or npc == "mira" then Quest.daily(h) end
		return true
	end)
	Net.handle("Quest.accept", { "string" }, 5, function(player, id)
		local h, q = Svc.Hero.of[player], Data.quests[id]
		if not h or not q then return false, "err_quest" end
		local ok, lvl = Quests.canTake(h.char, q)
		if not ok then return false, if lvl then "err_level" else "err_quest" end
		if not near(h, q.giver) then return false, "err_far" end
		local n = 0
		for _ in h.char.quests.active do n += 1 end
		if n >= 25 then return false, "err_quest" end
		Quest.give(h, id)
		return true
	end)
	Net.handle("Quest.turnin", { "string" }, 5, function(player, id)
		local h, q = Svc.Hero.of[player], Data.quests[id]
		if not h or not q or not Quests.ready(h.char, id) then return false, "err_quest" end
		if not near(h, q.turnin) then return false, "err_far" end
		h.P:set("char/quests/active/" .. id, nil)
		h.P:set("char/quests/done/" .. id, true)
		if h.char.quests.track == id then h.P:set("char/quests/track", nil) end
		local got = Quest.reward(h, q.reward, q.lvl)
		Svc.Progress.add(player, "quests", 1)
		Svc.Guild.xp(player, 60)
		if q.kind == "story" then
			local ch = Quests.chapter(h.char)
			Svc.Progress.max(player, "chapters", ch - 1)
			-- следующее сюжетное от того же жителя берётся сразу
			local nx = Quests.current(h.char)
			if nx and nx.giver == q.turnin and Quests.canTake(h.char, nx) then Quest.give(h, nx.id) end
		end
		Svc.Hero.rebuild(h)
		return true, got
	end)
	Net.handle("Quest.abandon", { "string" }, 3, function(player, id)
		local h, q = Svc.Hero.of[player], Data.quests[id]
		if not h or not q or not h.char.quests.active[id] or q.kind == "story" then return false, "err_quest" end
		h.P:set("char/quests/active/" .. id, nil)
		if h.char.quests.track == id then h.P:set("char/quests/track", nil) end
		return true
	end)
	Net.handle("Quest.track", { "string?" }, 5, function(player, id)
		local h = Svc.Hero.of[player]
		if not h or id and not h.char.quests.active[id] then return false, "err_quest" end
		h.P:set("char/quests/track", id)
		return true
	end)
	Net.handle("Quest.daily", { "int" }, 5, function(player, i)
		local h = Svc.Hero.of[player]
		local d = h and h.char.quests.daily
		local e = d and d.list[i]
		if not e or e.done or e.p < e.n then return false, "err_quest" end
		e.done = true
		h.P:touch("char/quests/daily", d)
		local got = Quest.reward(h, Data.dailies[e.id].reward, h.char.lvl)
		Svc.Progress.add(player, "dailies", 1)
		Svc.Guild.xp(player, 120)
		return true, got
	end)
end
function Quest.start()
	Svc.Clock.every(30, function() for _, h in Svc.Hero.of do if h.space then Quest.daily(h) end end end)
end
return Quest
