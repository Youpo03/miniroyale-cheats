--!nocheck
-- Живой сервер: бот проходит все сюжетные и побочные задания по порядку. Проверяет, что каждое можно взять, выполнить и сдать,
-- и считает, сколько монстров нужно победить между заданиями (темп роста). Запуск: lune run tests/story [класс]
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items, Quests = T.Svc, T.Data, T.Items, T.Quests
local SkillCalc = T.req(T.RS.Shared.Game.SkillCalc)
local Tree = T.Tree
local W = Svc.World
local class = require("@lune/process").args[1] or "warrior"
local a = T.join("Hero", 101, class)
local h, P, char = a.h, a.h.P, a.h.char
local sp = Svc.Space.world
T.srv(function()
	h.god = true
	W.riftT, W.bossT, W.eclipseT = 1e12, 1e12, 1e12
	for _, c in W.camps do c.again = 1e12 end -- монстров для подсчёта ставим сами
end)
local kills, grind = 0, 0
local function free(x, z, r) return T.srv(function() return sp:free(x, z, r or 40) end) end
local function go(x, z)
	local fx, fz = free(x, z)
	if fx then a:tp(fx, fz) end
	return fx ~= nil
end
local function toNpc(id)
	local x, z = Quests.npcPos(id)
	go(x, z + 4)
	T.run(0.25)
end
--- Победить монстра; возвращает, засчитан ли опыт.
local function kill(id, lvl, x, z, elite, camp)
	T.srv(function()
		local fx, fz = sp:free(x or h.x + 6, z or h.z + 6, 40)
		local m = Svc.Mobs.spawn(sp, id, lvl, fx or h.x, fz or h.z, { camp = camp, elite = elite and Svc.Dungeon.traits(1, lvl) or nil })
		Svc.Hero.place(h, m.x + 4, m.z)
		m.contrib[a.p] = m.maxHp
		Svc.Mobs.die(m, h)
		-- разделившиеся монстры
		for _, k in table.clone(sp:near(h.x, h.z, 30, 2)) do if not k.dead and k.def.id ~= "dummy" and k ~= m and not k.immortal then k.contrib[a.p] = k.maxHp Svc.Mobs.die(k, h) end end
	end)
	kills += 1
	if kills % 6 == 0 then T.run(0.1) end
end
local function regionOf(id) return D.regions[id] end
--- Кого и где бить для цели.
local function targetMob(target)
	local k, v = string.match(target, "^(%a+):(.+)$")
	if k == "region" then return D.regions[v].mobs[1][1], nil, v end
	if k == "place" then
		local p = D.places[v]
		return (p.mobs or D.regions[p.region].mobs)[1][1], p
	end
	local best
	for _, r in D.list.regions do
		for _, e in r.mobs or {} do
			local m = D.monsters[e[1]]
			if k == "fam" and m.fam == v or target == "any" or target == "elite" or e[1] == target then best = best or { e[1], r.id } end
		end
	end
	for _, p in D.list.places do
		for _, e in p.mobs or {} do
			local m = D.monsters[e[1]]
			if k == "fam" and m.fam == v or e[1] == target then best = best or { e[1], p.region, p } end
		end
	end
	if not best then
		for _, d in D.list.dungeons do for _, e in d.mobs or {} do
			local m = D.monsters[type(e) == "table" and e[1] or e]
			if m and (k == "fam" and m.fam == v or m.id == target) then best = best or { m.id, "dungeon:" .. d.id } end
		end end
	end
	if not best then return nil end
	return best[1], best[3], best[2]
end
local function level(l) return math.max(1, math.min(100, l)) end
--- Обычный монстр для набора опыта: место с подходящим уровнем.
local function grindSpot(lvl)
	local best, bd
	for _, c in W.camps do
		local d = math.abs(c.lvl - lvl)
		if not bd or d < bd then best, bd = c, d end
	end
	return best
end
--- Растёт до уровня; возвращает число побед.
local function growTo(lvl)
	local n = 0
	while char.lvl < lvl and n < 7000 do
		local c = grindSpot(char.lvl)
		local place = c.place and D.places[c.place]
		local pool = place and place.mobs or D.regions[c.region].mobs
		kill(pool[n % #pool + 1][1], level(char.lvl), c.x, c.z, n % 14 == 13)
		n += 1
	end
	grind += n
	return n
end
--- Трата очков, чтобы проверить весь путь развития.
local function spend()
	T.srv(function()
		-- очки древа: к ближайшему значимому узлу
		while char.passivePts > 0 do
			local best, bl
			for _, nd in Tree.nodes do
				if not char.passive[nd.id] and nd.kind == "notable" then
					local p = Tree.path(char.passive, char.class, nd.id)
					if p and (not bl or #p < bl) then best, bl = p, #p end
				end
			end
			if not best then break end
			local list = {}
			for i = 1, math.min(#best, char.passivePts) do list[i] = best[i] end
			if not Svc.Grow.alloc(h, list) then break end
		end
	end)
end
local didAct = {}
local ACT = {
	alloc = function()
		if char.passivePts > 0 then
			for _, nd in Tree.nodes do if not char.passive[nd.id] and nd.kind ~= "start" and Tree.canTake(char.passive, char.class, nd.id) then return a:must("Tree.alloc", { nd.id }) end end
		else growTo(char.lvl + 1) end
	end,
	socket = function()
		T.srv(function() P:set("char/equip/chest", Items.make(Svc.Loot.rng, { want = "chest", il = char.lvl, r = 3, sockets = 3, class = char.class, id = "sockchest" })) P:give("ruby:1", 3) end)
		for i = 1, 3 do a:must("Craft.gem", "equip/chest", i, "ruby:1") T.run(0.3) end
	end,
	resonance = function()
		T.srv(function()
			local r = D.list.resonances[1]
			local slots, ids = { "chest", "helm", "gloves", "boots" }, {}
			for g, n in r.need or r.gem do for _ = 1, n do table.insert(ids, g) end end
			for _, s in slots do P:set("char/equip/" .. s, Items.make(Svc.Loot.rng, { want = s, il = char.lvl, r = 3, sockets = 1, class = char.class, id = "res" .. s })) end
			for _, g in ids do P:give(g .. ":" .. r.tier, 1) end
			h.resWant = {}
			local q = 1
			for _, s in slots do
				local it = char.equip[s]
				for i = 1, #it.s do if ids[q] then table.insert(h.resWant, { s, i, ids[q] .. ":" .. r.tier }) q += 1 end end
			end
		end)
		for _, w in h.resWant do a:must("Craft.gem", "equip/" .. w[1], w[2], w[3]) T.run(0.3) end
		T.run(0.5)
	end,
	plus5 = function()
		T.srv(function()
			P:set("char/equip/helm", Items.make(Svc.Loot.rng, { want = "helm", il = char.lvl, r = 2, class = char.class, id = "uphelm" }))
			P:set("char/gold", char.gold + 1e6)
			P:give("scrap", 4000)
			P:give("essence", 200)
		end)
		toNpc("borin")
		for _ = 1, 30 do
			if (char.equip.helm.up or 0) >= 5 then break end
			a:must("Craft.upgrade", "equip/helm")
			T.run(0.4)
		end
	end,
	rune = function()
		T.srv(function()
			for id, s in char.skills do
				local sk = D.skills[id]
				if sk and not sk.hid and s.lvl >= 1 then
					for _, r in D.list.runes do if SkillCalc.runeFits(r, sk) and not next(s.runes) then P:give(`rune:{r.id}:1`, 1) h.runeWant = { id, `rune:{r.id}:1` } return end end
				end
			end
		end)
		a:must("Skill.rune", h.runeWant[1], 1, h.runeWant[2])
	end,
	dummy = function()
		local x, z
		for _, m in Svc.Mobs.list do if m.def.id == "dummy" then x, z = m.x, m.z end end
		go(x + 4, z)
		T.run(0.4)
		a:send("Cast", 0, x, z)
		T.run(0.8)
	end,
	salvage = function()
		T.srv(function() Svc.Inv.add(h, Items.make(Svc.Loot.rng, { il = char.lvl, r = 1, id = "sv" .. math.random(1e9) })) end)
		for k, it in char.inv do if not it.lk then a:must("Inv.salvage", { "inv/" .. k }) return T.run(0.4) end end
	end,
	craft = function()
		local ref
		T.srv(function() ref = "inv/" .. Svc.Inv.add(h, Items.make(Svc.Loot.rng, { want = "ring", il = char.lvl, r = 1, id = "cr" .. math.random(1e9) })) P:give("orb_spark", 1) end)
		a:must("Craft.orb", "orb_spark", ref)
		T.srv(function() P:set("char/" .. ref, nil) end)
		T.run(0.3)
	end,
	rift = function() T.srv(function() Svc.Quest.event(a.p, { k = "act", id = "rift", n = 1 }) end) end, -- сам разлом проверяет server_world
}
local function dungeon(id, diff, tier)
	T.run(0.2)
	T.srv(function() h.combatT, h.hurtT, h.hitT = 0, 0, 0 end)
	-- честная проверка условий входа: уровень и прошлые сложности
	local lvl0 = char.lvl
	local can, why, need = T.Runs.can(char, id, diff, tier)
	ok(can or why == "err_level", `вход в {id} ×{diff}`, why)
	if not can then
		grind += growTo(need)
		-- прокачка — это бой: перед входом герой отдышался
		T.srv(function() h.combatT, h.hurtT, h.hitT = 0, 0, 0 end)
	end
	local good, e = T.srv(function() return Svc.Dungeon.enter(h, id, diff, tier, true) end)
	ok(good, `вход в {id}`, e)
	T.wait(function() return h.space.dungeon end, 5)
	local I = h.space.dungeon
	if not I then return end
	-- все монстры подземелья, затем босс
	local n = 0
	for rid, list in I.plan.spawns do n += #list end
	kills += n
	T.srv(function()
		for rid, list in I.plan.spawns do
			for _, s in list do
				local m = Svc.Mobs.spawn(I.space, s.mob or s[1], I.lvl, h.x, h.z, { noloot = "less" })
				m.contrib[a.p] = m.maxHp
				Svc.Mobs.die(m, h)
			end
		end
	end)
	T.run(0.3)
	local b = I.plan.rooms[I.plan.bossRoom]
	T.srv(function() Svc.Hero.place(h, I.ox + b.x, I.oz + b.z) end)
	T.run(1)
	T.srv(function() for _, m in table.clone(I.bosses or {}) do m.contrib[a.p] = m.maxHp Svc.Mobs.die(m, h) end end)
	T.run(1)
	ok(I.state == "done", `{id} пройдено`, I.state)
	T.srv(function() Svc.Dungeon.out(h) end)
	T.run(0.6)
	ok(h.space == sp, "вышел из " .. id)
	T.srv(function() Svc.Dungeon.destroy(I) end)
end
local function doGoal(q, g, have)
	local k = g[1]
	local need = Quests.need(g)
	if k == "talk" then
		toNpc(g[2])
		a:must("Quest.talk", g[2])
	elseif k == "visit" then
		local p = D.places[g[2]]
		ok(go(p.x, p.z), "дойти до " .. g[2])
		T.run(1.4)
	elseif k == "kill" or k == "collect" then
		local target = if k == "kill" then g[2] else g[4]
		local mob, place, region = targetMob(target)
		ok(mob ~= nil, `{q.id}: есть кого бить для «{target}»`)
		if mob then
			local x, z = h.x, h.z
			if place then x, z = place.x, place.z elseif region and D.regions[region] then
				for _, c in W.camps do if c.region == region then x, z = c.x, c.z break end end
			end
			for n = 1, 80 do
				local st = char.quests.active[q.id]
				if not st or st.st ~= have.st or (st.p[have.i] or 0) >= need then break end
				if region and string.sub(region, 1, 8) == "dungeon:" then
					-- встречается только в подземелье
					T.srv(function() Svc.Quest.event(a.p, { k = "kill", id = mob, fam = D.monsters[mob].fam }) end)
				else kill(mob, level(q.lvl), x, z, target == "elite", place and { place = place.id, region = place.region } or nil) end
			end
		end
	elseif k == "dungeon" then
		for d = 1, g[3] or 1 do
			local id = if g[2] == "any" then "burrows" else g[2]
			if T.Runs.best(char, id) < d or d == (g[3] or 1) then dungeon(id, d) end
		end
	elseif k == "abyss" then
		for t = 1, g[2] do if char.abyss.best < t then dungeon("abyss", 1, t) end end
	elseif k == "asc" then
		dungeon("trial", 1)
		ok(char.ascDone >= 1, "испытание засчитано")
	elseif k == "boss" then
		local id = g[2]
		if id == "world" then id = "wb_treant" end
		local d = D.monsters[id]
		ok(d ~= nil, `{q.id}: есть босс {g[2]}`)
		if d and d.world then
			local place
			for _, p in D.list.places do if p.boss == id then place = p end end
			ok(place ~= nil, `{q.id}: логово босса {id}`)
			go(place.x, place.z + 10)
			T.srv(function()
				local m = Svc.Mobs.spawn(sp, id, place.lvl, place.x, place.z, {})
				m.contrib[a.p] = m.maxHp
				Svc.Mobs.die(m, h)
			end)
			T.run(0.5)
		else ok(false, `{q.id}: босс {id} не мировой`) end
	elseif k == "act" then
		ok(ACT[g[2]] ~= nil, "действие " .. tostring(g[2]))
		for _ = 1, 40 do
			local st = char.quests.active[q.id]
			if not st or st.st ~= have.st or (st.p[have.i] or 0) >= need then break end
			ACT[g[2]]()
			T.run(0.2)
		end
	elseif k == "secret" then
		local place
		for _, p in D.list.places do if p.secret == g[2] then place = p end end
		ok(place ~= nil, `{q.id}: где находка {g[2]}`)
		local x, z = T.Layout.spot(place.id, "secret")
		go(x, z)
		T.run(0.3)
		if not char.world.secrets[g[2]] then a:must("World.use", "secret", g[2]) end
	elseif k == "touch" then
		local x, z = T.Layout.spot(g[2], "touch")
		local how = "touch"
		if not x then
			how = "rest"
			x, z = T.Layout.spot(g[2], "rest")
		end
		ok(x ~= nil, `{q.id}: чего коснуться в {g[2]}`)
		if x then
			go(x, z)
			T.run(0.3)
			T.srv(function() h.combatT = 0 end)
			a:must("World.use", how, g[2])
		end
	else ok(false, "неизвестная цель " .. k) end
	T.run(0.2)
end
local function quest(q)
	local g0 = grind
	local need = if q.kind == "story" then q.lvl - 2 else q.lvl - 1
	if char.lvl < need then growTo(need) end
	local lvlA = char.lvl
	if not char.quests.active[q.id] and not char.quests.done[q.id] then
		toNpc(q.giver)
		a:must("Quest.accept", q.id)
	end
	for s = 1, #q.steps do
		for i, g in q.steps[s] do
			local st = char.quests.active[q.id]
			if st and st.st == s and (st.p[tostring(i)] or 0) < Quests.need(g) then doGoal(q, g, { st = s, i = tostring(i) }) end
		end
		local st = char.quests.active[q.id]
		ok(st and st.st > s, `{q.id}: шаг {s} выполнен`, st and st.st)
	end
	toNpc(q.turnin)
	local got = a:must("Quest.turnin", q.id)
	ok(char.quests.done[q.id], q.id .. " сдано")
	T.srv(function() P:set("char/inv", {}) end)
	spend()
	return grind - g0, lvlA
end
local t0 = Svc.Clock.now
local lastCh
for _, q in D.list.quests do
	if q.kind == "story" then
		if q.chapter ~= lastCh then
			lastCh = q.chapter
			print(`глава {q.chapter}: уровень {char.lvl}, побед {kills}, из них на прокачку {grind}, золото {char.gold}`)
		end
		quest(q)
	end
end
print(`история закончена: уровень {char.lvl}, побед {kills}, из них на прокачку {grind}, золото {char.gold}`)
for _, q in D.list.quests do if q.kind ~= "story" then quest(q) end end
print(`все задания: уровень {char.lvl}, побед {kills}, из них на прокачку {grind}, очков древа всего {char.passivePts + Svc.Grow.allocated(h)}`)
local left = 0
for _, q in D.list.quests do if not char.quests.done[q.id] then left += 1 end end
ok(left == 0, "все задания выполнены", left)
growTo(100)
spend()
print(`уровень 100: побед {kills}, очков древа {char.passivePts + Svc.Grow.allocated(h)}`)
ok(char.lvl == 100, "сотый уровень", char.lvl)
-- поручения дня: можно выполнить и получить награду
toNpc("marta")
a:must("Quest.talk", "marta")
local dl = char.quests.daily
ok(dl and #dl.list == 3, "три поручения дня", dl and #dl.list)
T.finish("story " .. class)
