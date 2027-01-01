--!nonstrict
--[[ Логика заданий без привязки к серверу: что считается продвижением, что доступно, где искать цель на карте.
Состояние в сохранении: char.quests = { active = {[id]={st=шаг, p={["1"]=n}}}, done = {[id]=true}, track = id?, daily = { day, list = {{id, goal, n, p, arg, done}} } } ]]
local Data = require(script.Parent.Parent.Data)
local Loc = require(script.Parent.Parent.Core.Loc)
local Layout = require(script.Parent.Layout)
local WorldMap = require(script.Parent.WorldMap)

local Quests = {}
local function T(en, ru) return { en = en, ru = ru } end

-- семейства монстров: для целей «убей гоблинов» и бестиария
Quests.FAM = {
	goblin = T("Goblins", "Гоблины"), beast = T("Beasts", "Звери"), vermin = T("Vermin", "Гады"), slime = T("Slimes", "Слизни"), plant = T("Living Plants", "Живые растения"),
	undead = T("Undead", "Нежить"), cult = T("Sorcerers", "Колдуны"), human = T("Humans", "Люди"), spirit = T("Spirits", "Духи"), construct = T("Constructs", "Големы"),
	demon = T("Demons", "Демоны"), crystal = T("Crystal Beings", "Кристальные"), void = T("Children of the Void", "Дети пустоты"), boss = T("Bosses", "Боссы"),
}

--- Сколько раз нужно выполнить цель.
function Quests.need(g): number
	local k = g[1]
	if k == "kill" or k == "collect" or k == "act" then return g[3] or 1 end
	return 1
end

--- Подходит ли монстр под описание цели. m = {id, fam, region, place, elite, world}
function Quests.matchMob(target: string, m): boolean
	if target == "any" then return true end
	if target == "elite" then return m.elite == true or m.boss == true end
	if target == "world" then return m.world == true end
	local a, b = string.match(target, "^(%a+):(.+)$")
	if a == "fam" then return m.fam == b end
	if a == "region" then return m.region == b end
	if a == "place" then return m.place == b end
	return m.id == target
end

--- На сколько событие ev продвигает цель g. ev = {k=вид, ...}; roll() -> 0..1 для шанса сбора.
function Quests.gain(g, ev, roll): number
	local k = g[1]
	if ev.k == "kill" then
		if k == "kill" then return if Quests.matchMob(g[2], ev) then 1 else 0 end
		if k == "boss" then return if (g[2] == "world" and ev.world or g[2] == ev.id) then 1 else 0 end
		if k == "collect" then return if Quests.matchMob(g[4], ev) and roll() * 100 < (g[5] or 100) then 1 else 0 end
		return 0
	end
	if k ~= ev.k then return 0 end
	if k == "dungeon" then return if (g[2] == ev.id or g[2] == "any") and (ev.diff or 1) >= (g[3] or 1) then 1 else 0 end
	if k == "abyss" then return if ev.tier >= g[2] then 1 else 0 end
	if k == "asc" then return if ev.n >= (g[2] or 1) then 1 else 0 end
	if k == "act" then return if g[2] == ev.id then ev.n or 1 else 0 end
	return if g[2] == ev.id then 1 else 0
end

function Quests.isDone(char, id: string): boolean return char.quests.done[id] == true end

--- Готовы ли все шаги (осталось сдать).
function Quests.ready(char, id: string): boolean
	local a, q = char.quests.active[id], Data.quests[id]
	return a ~= nil and q ~= nil and a.st > #q.steps
end

--- Можно ли взять задание. Второе значение — уровень, которого не хватает.
function Quests.canTake(char, q): (boolean, number?)
	if char.quests.done[q.id] or char.quests.active[q.id] then return false end
	if q.after and not char.quests.done[q.after] then return false end
	local lvl = if q.kind == "story" then q.lvl - 2 else q.lvl - 1
	if char.lvl < lvl then return false, lvl end
	return true
end

--- Что житель может предложить и принять: {take = {...}, turn = {...}, wait = {...}}
function Quests.forNpc(char, npc: string)
	local out = { take = {}, turn = {}, wait = {}, talk = {} }
	for _, q in Data.list.quests do
		local a = char.quests.active[q.id]
		if a then
			if q.turnin == npc then table.insert(if a.st > #q.steps then out.turn else out.wait, q) end
			if a.st <= #q.steps then
				for i, g in q.steps[a.st] do
					if g[1] == "talk" and g[2] == npc and (a.p[tostring(i)] or 0) < 1 then table.insert(out.talk, q) end
				end
			end
		elseif q.giver == npc and Quests.canTake(char, q) then table.insert(out.take, q) end
	end
	return out
end

--- Значок над головой: "turn" (сдать), "take" (взять), "talk", nil
function Quests.marker(char, npc: string): (string?, boolean?)
	local f = Quests.forNpc(char, npc)
	local story = false
	for _, l in { f.turn, f.take, f.talk } do for _, q in l do if q.kind == "story" then story = true end end end
	if f.turn[1] or f.talk[1] then return "turn", story end
	if f.take[1] then return "take", story end
	return nil
end

function Quests.current(char)
	for _, q in Data.list.quests do if q.kind == "story" and not char.quests.done[q.id] then return q end end
	return nil
end
function Quests.chapter(char): number
	local q = Quests.current(char)
	return if q then q.chapter else #Data.chapters + 1
end

---------------------------------------------------------------- тексты
local function mobTarget(t: string): string
	if t == "any" then return Loc.t(T("Any monsters", "Любые монстры")) end
	if t == "elite" then return Loc.t(T("Elite monsters", "Элитные монстры")) end
	if t == "world" then return Loc.t(T("Any world boss", "Любой мировой босс")) end
	local a, b = string.match(t, "^(%a+):(.+)$")
	if a == "fam" then return Loc.t(Quests.FAM[b]) end
	if a == "region" then return Loc.t(T("Monsters", "Монстры")) .. ": " .. Loc.t(Data.regions[b].name) end
	if a == "place" then return Loc.t(T("Monsters", "Монстры")) .. ": " .. Loc.t(Data.places[b].name) end
	return Loc.t(Data.monsters[t].name)
end
local ACTS = {
	alloc = T("Choose a node in the Tree (P)", "Выбрать узел в Древе (P)"), socket = T("Set a gem into an item", "Вставить самоцвет в предмет"), resonance = T("Awaken a Resonance", "Пробудить резонанс"),
	plus5 = T("Upgrade an item to +5", "Улучшить предмет до +5"), rune = T("Put a rune into a skill (K)", "Вставить руну в умение (K)"), dummy = T("Hit the training dummy", "Ударить манекен у Каэлена"),
	salvage = T("Salvage items", "Разобрать предметы"), craft = T("Use crafting orbs", "Применить сферы ремесла"), rift = T("Close a Rift", "Закрыть Разлом"),
}
Quests.ACTS = ACTS

--- Описание цели одной строкой (без счётчика).
function Quests.goalText(g): string
	local k = g[1]
	local t = Loc.t
	if k == "talk" then return t(T("Talk to", "Поговорить")) .. ": " .. t(Data.npcs[g[2]].name)
	elseif k == "visit" then return t(T("Reach", "Дойти")) .. ": " .. t(Data.places[g[2]].name)
	elseif k == "kill" then return mobTarget(g[2])
	elseif k == "collect" then return t(g[2])
	elseif k == "dungeon" then
		local d = Data.Balance.DIFFICULTY[g[3] or 1]
		return t(T("Clear", "Пройти")) .. ": " .. (if g[2] == "any" then t(T("any dungeon", "любое подземелье")) else t(Data.dungeons[g[2]].name)) .. (if (g[3] or 1) > 1 then " (" .. t(d.name) .. ")" else "")
	elseif k == "boss" then return t(T("Defeat", "Победить")) .. ": " .. mobTarget(g[2])
	elseif k == "act" then return t(ACTS[g[2]] or g[2])
	elseif k == "secret" then return t(T("Find", "Найти")) .. ": " .. t(Data.secrets[g[2]].name)
	elseif k == "touch" then return t(g[3])
	elseif k == "abyss" then return t(T("Reach depth of the Abyss", "Дойти до глубины Бездны")) .. ": " .. g[2]
	elseif k == "asc" then return t(T("Pass the Trial of the Hearth", "Пройти Испытание Очага")) end
	return k
end

---------------------------------------------------------------- где искать
function Quests.npcPos(id: string): (number, number)
	local n = Data.npcs[id]
	if not n then return Data.places.hearth.x, Data.places.hearth.z end
	return Layout.at(n.at, n.off[1], n.off[2])
end
--- Где искать монстров: лагерь по силам героя и поближе к нему.
local function hunt(a: string?, b: string?, target: string, from)
	local lvl, x, z = from.lvl, from.x or 0, from.z or 260
	local best, camp = 0, nil
	for _, c in WorldMap.camps() do
		if (a ~= "region" or c.region == b) and not (from.skip and (from.skip[c.id] or 0) > (from.now or 0)) then
			local w, sum = 0, 0
			for _, m in WorldMap.campMobs(c) do
				sum += m[2]
				if a == "region" or target == "any" or m[1] == target or (a == "fam" and Data.monsters[m[1]].fam == b) then w += m[2] end
			end
			if w > 0 then
				local over = if lvl then c.lvl - lvl else 0
				local fit = if over <= 1 then (if over < -5 then 0.6 else 1) else 0.6 ^ (over - 1)
				local d = math.sqrt((c.x - x) ^ 2 + (c.z - z) ^ 2)
				local s = w / sum * fit / (1 + d / 200)
				if c.place and Data.places[c.place].dense then s *= 1.5 end
				if c.id == from.keep then s *= 1.35 end
				if s > best then best, camp = s, c end
			end
		end
	end
	if camp then return camp.x, camp.z, camp end
	return nil
end
--- Точка на карте для цели или nil; третьим — лагерь, если цель — монстры.
-- from: {lvl, x, z — герой; skip — {[лагерь] = до какого времени пуст}, now; keep — лагерь, который лучше не менять}
function Quests.where(g, from): (number?, number?, any)
	local k, v = g[1], g[2]
	if k == "talk" then return Quests.npcPos(v) end
	-- сам предмет, а если у места он не отмечен — середина
	local function spot(p, name: string): (number, number)
		local x, z = Layout.spot(p.id, name)
		return x or p.x, z or p.z
	end
	if k == "visit" then return Data.places[v].x, Data.places[v].z end
	if k == "touch" then return spot(Data.places[v], "touch") end
	if k == "asc" then return Quests.npcPos("mira") end
	if k == "abyss" then return Quests.npcPos("warden") end
	if k == "act" then
		if v == "socket" or v == "resonance" then return Quests.npcPos("lira") end
		if v == "plus5" or v == "salvage" then return Quests.npcPos("borin") end
		if v == "dummy" then return Quests.npcPos("kaelen") end
		return nil
	end
	for _, p in Data.list.places do
		if k == "secret" and p.secret == v then return spot(p, "secret") end
		if k == "dungeon" and p.dungeon == v then return spot(p, "portal") end
		if k == "boss" and p.boss == v then return p.x, p.z end
	end
	if k == "boss" then
		for _, d in Data.list.dungeons do
			if d.boss == v then return Quests.where({ "dungeon", d.id }) end
		end
		return nil
	end
	local target = if k == "collect" then g[4] else v
	if target == "elite" then return nil end
	local a, b = string.match(target, "^(%a+):(.+)$")
	if a == "place" then return Data.places[b].x, Data.places[b].z end
	return hunt(a, b, target, from or {})
end

---------------------------------------------------------------- ежедневные поручения
--- Три поручения на день для героя. rng — от (день, аккаунт).
function Quests.makeDaily(lvl: number, rng)
	local pool = {}
	for _, d in Data.list.dailies do if lvl >= (d.lvl or 1) then table.insert(pool, d) end end
	rng:shuffle(pool)
	local out = {}
	for i = 1, math.min(3, #pool) do
		local d = pool[i]
		local e = { id = d.id, goal = d.goal, p = 0 }
		if d.make == "region" then
			local best = "forest"
			for _, r in Data.list.regions do if not r.safe and lvl >= r.lvl[1] - 1 then best = r.id end end
			e.goal, e.arg = { "kill", "region:" .. best, d.n }, best
		elseif d.make == "dungeon" then
			local best = "burrows"
			for _, x in Data.list.dungeons do if not x.hidden and not x.endless and lvl >= x.lvl - 2 then best = x.id end end
			e.goal, e.arg = { "dungeon", best }, best
		end
		e.n = Quests.need(e.goal)
		table.insert(out, e)
	end
	return out
end
function Quests.dailyName(e): string
	local d = Data.dailies[e.id]
	local arg = e.arg and (Data.regions[e.arg] or Data.dungeons[e.arg])
	return if arg then string.format(Loc.t(d.name), Loc.t(arg.name)) else Loc.t(d.name)
end

return Quests
