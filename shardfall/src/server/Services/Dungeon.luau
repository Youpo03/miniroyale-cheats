--!nonstrict
--[[ Заходы в подземелья: сбор отряда, экземпляр, комнаты, ворота, загадки, ловушки, босс, Бездна и Испытания Очага.
План комнат одинаково строят сервер и клиент по зерну (Game/DungeonGen). Клиенту идут короткие события Net "Dg":
	load(info)  state(snapshot)  room(id, clear)  gate(id)  obj(id, state, arg)  lives(n)  boss({ids})  done(summary)  fail(why)  out()
	simon(room, seq, step)  press(room, i, ok)  curse(room, wave, of, tEnd)  secret(id)  time(tEnd) ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Gen = require(RS.Shared.Game.DungeonGen)
local Runs = require(RS.Shared.Game.Runs)
local Layout = require(RS.Shared.Game.Layout)
local Quests = require(RS.Shared.Game.Quests)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Dungeon = { list = {} }
local Clock, Combat, Mobs, Hero, Relay
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local C = Gen.CELL
local random = math.random
local nextId = 0
local slots = {}
local asks = {} -- лидер -> сбор отряда

local function r1(v: number): number return floor(v * 10 + 0.5) / 10 end
--- Событие всем героям захода.
local function all(I, ...) for p in I.heroes do Net.fire(p, "Dg", ...) end end
local function instOf(h) return h.space and h.space.dungeon end
Dungeon.instOf = instOf

---------------------------------------------------------------- монстры комнат
local TRAITS = {}
for _, e in Data.list.elites do if e.id ~= "golden" then table.insert(TRAITS, e.id) end end
--- Набор свойств элиты: n штук без повторов, не больше, чем положено на этом уровне.
function Dungeon.traits(n: number, lvl: number)
	n = math.clamp(n, 1, if lvl < 14 then 1 elseif lvl < 34 then 2 elseif lvl < 62 then 3 else 5)
	local out = {}
	if random() < 0.06 then table.insert(out, "golden") end
	for _ = 1, 30 do
		if #out >= n then break end
		local t = TRAITS[random(#TRAITS)]
		if not table.find(out, t) then table.insert(out, t) end
	end
	return out
end

local function clearRoom(I, id: number)
	local st = I.rooms[id]
	if st.clear then return end
	st.clear = true
	local r = I.plan.rooms[id]
	all(I, "room", id, true)
	for _, g in I.plan.gates do if g.room == id then Dungeon.gate(I, g) end end
	for _, o in I.plan.objs do if o.room == id and o.t == "chest" and not o.locked and I.objs[o.id] == "shut" then Dungeon.obj(I, o, "ready") end end
	if r.main then I.checkpoint = { r.x, r.z } end
end
function Dungeon.gate(I, g)
	if I.open[g.id] then return end
	I.open[g.id] = true
	I.space:setGate(g.cells, true)
	all(I, "gate", g.id)
end
function Dungeon.obj(I, o, state: string, arg)
	I.objs[o.id] = state
	all(I, "obj", o.id, state, arg)
end

local function explode(I, x: number, z: number, k: number, dt: string, r: number, delay: number)
	local sp = I.space
	Relay.near(sp, x, z, { "tele", "c", r1(x), r1(z), r, 0, 0, delay, dt, "boom" })
	Clock.after(delay, function()
		if sp.gone then return end
		Relay.near(sp, x, z, { "blast", "bomb", r1(x), r1(z), r, dt })
		Combat.circle(sp, 2, x, z, r, nil, { dmg = { [dt] = k }, total = k, spread = 0.1 })
	end)
end

local function spawnMob(I, e, room: number?, extra)
	local o = { yaw = e.yaw, life = I.life, dmg = I.dmg, spd = I.spd, res = I.res, sight = extra and extra.sight }
	if e.elite then o.elite = Dungeon.traits(e.elite, I.lvl) end
	o.onDie = function(m, killer)
		I.kills += 1
		if killer and I.who[killer.player.UserId] then I.who[killer.player.UserId].kills += 1 end
		if I.rules.explosive then explode(I, m.x, m.z, Balance.mobDamage(I.lvl) * I.dmg * 1.6, "fire", 9, 1) end
		if room then
			local st = I.rooms[room]
			st.alive -= 1
			if extra and extra.wave then Dungeon.waveDown(I, room) elseif st.alive <= 0 and st.live and not st.hold then clearRoom(I, room) end
		end
	end
	if extra and extra.noloot then o.noloot = extra.noloot end
	local m = Mobs.spawn(I.space, e.mob, I.lvl, I.ox + e.x, I.oz + e.z, o)
	if room then I.rooms[room].alive += 1 end
	return m
end

local BREAK = { "barrel", "crate", "urn" }
local function bossSpawn(I, room)
	local plan = I.plan
	local n = if I.rules.twins then 2 else 1
	I.bosses, I.bossLeft = {}, n
	for i = 1, n do
		local id = plan.boss
		if i == 2 then
			local pool = { "boss_gnash", "boss_foreman", "boss_morwen", "boss_sekhar", "boss_isgerd", "boss_maggaroth", "boss_valdrak" }
			local k = table.find(pool, id)
			if k then table.remove(pool, k) end
			id = pool[I.plan.seed % #pool + 1]
		end
		local x = I.ox + room.x + (if n == 2 then (i * 2 - 3) * 18 else 0)
		local z = I.oz + room.z - 6
		local m = Mobs.spawn(I.space, id, I.lvl, x, z, { yaw = math.pi, life = I.life * I.bossLife * (if n == 2 then 0.65 else 1), dmg = I.dmg * I.bossDmg, res = I.res, sight = min(60, room.w * C / 2 - 8), onDie = function(m) Dungeon.bossDown(I, m) end })
		I.bosses[i] = m
	end
end
--- Населяет комнату, когда герои подошли к соседней.
local function reveal(I, id: number)
	local st = I.rooms[id]
	if st.live then return end
	st.live = true
	local plan = I.plan
	local room = plan.rooms[id]
	for _, o in plan.objs do
		if o.room == id and o.t == "break" then
			Mobs.spawn(I.space, BREAK[o.v or 1], I.lvl, I.ox + o.x, I.oz + o.z, { yaw = o.yaw })
		end
	end
	for _, g in plan.gates do
		-- треснувшая стена тайника стоит на входе в его коридор
		if g.secret and not I.open[g.id] and not I.walls[g.id] then
			local hall
			for _, h in plan.halls do if h.cells[1] == g.cells[1] then hall = h end end
			if hall and (hall.from == id or hall.to == id) then
				I.walls[g.id] = true
				Mobs.spawn(I.space, "weak_wall", I.lvl, I.ox + g.x, I.oz + g.z, { yaw = (g.dir - 1) * -math.pi / 2, tag = "g" .. g.id, onDie = function()
					Dungeon.gate(I, g)
					all(I, "secret", g.id)
				end })
			end
		end
	end
	if room.kind == "boss" then
		bossSpawn(I, room)
		st.hold = true
		return
	end
	if room.kind == "waves" then
		st.hold = true
		return
	end
	for _, e in plan.spawns[id] or {} do spawnMob(I, e, id) end
end

---------------------------------------------------------------- волны, проклятие, загадки
--- Точки для волны: вокруг центра комнаты, на полу.
local function wavePoints(I, room, n: number)
	local out = {}
	for i = 1, n do
		local a = i / n * 6.283 + random()
		local d = min(room.w, room.h) * C * 0.32
		local x, z = I.space:free(I.ox + room.x + math.cos(a) * d, I.oz + room.z + math.sin(a) * d, 20)
		if x then table.insert(out, { x - I.ox, z - I.oz }) end
	end
	return out
end
local function startWave(I, id: number)
	local room, st = I.plan.rooms[id], I.rooms[id]
	st.wave += 1
	local list
	if room.kind == "waves" then list = I.plan.waves[st.wave]
	else
		list = {}
		local n = floor((4 + st.wave * 1.5) * I.countK + 0.5)
		for _, p in wavePoints(I, room, n) do
			local w = Svc.Loot.rng:weighted(I.def.mobs, 2)
			table.insert(list, { mob = w[1], x = p[1], z = p[2] })
		end
		if st.wave == st.waves and list[1] then list[1].elite = 1 end
	end
	all(I, "curse", id, st.wave, st.waves, st.tEnd)
	for _, e in list do
		Relay.near(I.space, I.ox + e.x, I.oz + e.z, { "tele", "c", r1(I.ox + e.x), r1(I.oz + e.z), 4, 0, 0, 1, "void", "spawn" })
	end
	st.pending = #list
	Clock.after(1, function()
		if I.space.gone or st.clear then return end
		for _, e in list do spawnMob(I, e, id, { wave = true, sight = 120, noloot = if room.kind == "waves" then nil else "less" }) end
		st.pending = 0
	end)
end
function Dungeon.waveDown(I, id: number)
	local st = I.rooms[id]
	if st.alive > 0 or st.pending > 0 or not st.waves then return end
	if st.wave < st.waves then
		Clock.after(1.2, function() if not I.space.gone and not st.clear and st.wave < st.waves and st.alive == 0 and st.pending == 0 then startWave(I, id) end end)
	elseif I.plan.rooms[id].kind == "waves" then
		st.hold = nil
		clearRoom(I, id)
	else Dungeon.curseEnd(I, id, true) end
end
function Dungeon.curseEnd(I, id: number, win: boolean)
	local st = I.rooms[id]
	if not st.waves then return end
	st.waves, st.hold = nil, nil
	all(I, "curse", id, 0, 0, if win then 1 else 0)
	for _, o in I.plan.objs do
		if o.room == id and o.t == "cursed" then
			Dungeon.obj(I, o, "open")
			for _, h in I.heroes do Svc.Loot.chest(h, if win then 4 else 1, I.lvl, I.ox + o.x, I.oz + o.z + 4) end
		end
	end
	clearRoom(I, id)
end

local function unlockChest(I, id: number)
	local pz = I.puzzles[id]
	pz.phase = "done"
	for _, o in I.plan.objs do if o.room == id and o.t == "chest" then Dungeon.obj(I, o, "ready") end end
	for p in I.heroes do Svc.Progress.add(p, "puzzles", 1) end
	all(I, "puzzle", id)
end
local function simonShow(I, id: number)
	local pz = I.puzzles[id]
	pz.phase, pz.i = "show", 1
	pz.t = Clock.now + 1 + pz.n * 0.65
	local seq = {}
	for i = 1, pz.n do seq[i] = I.plan.rooms[id].seq[i] end
	all(I, "simon", id, seq, 0.65)
end
local function plates(I, id: number)
	local out = {}
	for _, o in I.plan.objs do if o.room == id and (o.t == "rune" or o.t == "brazier") then out[o.i] = o end end
	return out
end
local function puzzleTick(I, id: number, here)
	local pz, room = I.puzzles[id], I.plan.rooms[id]
	if pz.phase == "done" then return end
	local now = Clock.now
	if room.puzzle == "simon" then
		if #here == 0 then
			if pz.phase ~= "idle" then pz.phase = "idle" end
			return
		end
		if pz.phase == "idle" then
			pz.phase, pz.t = "wait", now + 1.2
		elseif pz.phase == "wait" then if now > pz.t then simonShow(I, id) end
		elseif pz.phase == "show" then if now > pz.t then pz.phase = "input" end end
		for _, h in here do
			local on = nil
			for i, o in pz.plates do if (h.x - I.ox - o.x) ^ 2 + (h.z - I.oz - o.z) ^ 2 < 5 ^ 2 then on = i end end
			if on ~= h.plate then
				h.plate = on
				if on and pz.phase == "input" then
					if on == room.seq[pz.i] then
						all(I, "press", id, on, true)
						pz.i += 1
						if pz.i > pz.n then
							pz.n += 1
							if pz.n > #room.seq then unlockChest(I, id) return end
							pz.phase, pz.t = "wait", now + 1
						end
					else
						all(I, "press", id, on, false)
						for _, a in here do
							local v = a.maxHp * 0.14
							Combat.strike(nil, a, { dmg = { light = v / max(0.1, 1 - a.sheet.res.light / 100) }, total = v, spread = 0, sure = true })
						end
						pz.phase, pz.t = "wait", now + 1.4
					end
				end
			end
		end
	else
		local lit = 0
		for i, o in pz.plates do
			if pz.lit[i] then
				if now > pz.lit[i] then
					pz.lit[i] = nil
					Dungeon.obj(I, o, "off")
				else lit += 1 end
			end
		end
		if lit >= #pz.plates then
			for _, o in pz.plates do Dungeon.obj(I, o, "lit", 0) end
			unlockChest(I, id)
		end
	end
end

---------------------------------------------------------------- ход захода
local function info(I, h)
	local rooms, open, objs = {}, {}, {}
	for id, st in I.rooms do if st.clear then table.insert(rooms, id) end end
	for id in I.open do table.insert(open, id) end
	for id, s in I.objs do objs[id] = s end
	return {
		inst = I.id, id = I.def.id, seed = I.seed, opts = I.opts, ox = I.ox, oy = I.oy, oz = I.oz, diff = I.diff, tier = I.tier, trial = I.trial, seals = I.seals, lvl = I.lvl,
		lives = I.lives, t0 = I.t0, limit = I.limit, rooms = rooms, open = open, objs = objs, state = I.state, solo = I.size == 1, deaths = h and I.who[h.player.UserId] and I.who[h.player.UserId].deaths or 0,
	}
end
Dungeon.info = info

--- Создаёт экземпляр. o = { diff, tier, trial }
function Dungeon.create(id: string, o, size: number)
	local def = Data.dungeons[id]
	local slot = 0
	while slots[slot] do slot += 1 end
	nextId += 1
	local I: any = { id = nextId, slot = slot, def = def, diff = o.diff or 1, tier = o.tier, trial = o.trial, size = size, seed = o.seed or random(1, 1000000), heroes = {}, who = {}, rooms = {}, objs = {}, open = {}, walls = {}, puzzles = {}, kills = 0, state = "run", rules = {}, born = Clock.now }
	slots[slot] = I
	I.ox, I.oy, I.oz = 8000 + slot * 2000, 1000, 0
	I.lvl = Runs.level(id, I.diff, I.tier or I.trial)
	local life, dmg, loot, xp, count = 1, 1, 1, 1, 1
	I.bossLife, I.bossDmg = 1, 1
	I.opts = {}
	local mods
	if id == "abyss" then
		I.seals = Runs.seals(I.tier, Runs.week(os.time()))
		local sc = Runs.scale(I.tier)
		life, dmg, loot, xp = sc.life, sc.dmg, sc.loot, sc.xp
		mods = {}
		for _, sid in I.seals do
			local s = Data.seals[sid]
			local m = s.mob
			if m then
				life *= m.life or 1
				dmg *= m.dmg or 1
				count *= m.count or 1
				if m.spd then I.spd = (I.spd or 1) * m.spd end
				if m.elite then I.opts.elite = m.elite end
				if m.traits then I.opts.traits = m.traits end
				if m.res then I.res = { fire = m.res, cold = m.res, light = m.res, void = m.res } end
				I.bossLife *= m.bossLife or 1
				I.bossDmg *= m.bossDmg or 1
			end
			for _, x in s.hero or {} do table.insert(mods, x) end
			if s.rule then I.rules[s.rule] = true end
		end
		I.limit = Runs.limit(I.seals)
		if count ~= 1 then I.opts.count = count end
	elseif id ~= "trial" then
		local d = Balance.DIFFICULTY[I.diff]
		life, dmg, loot, xp = d.life, d.dmg, d.loot, d.xp
		if I.diff >= 3 then I.opts.elite = 1 + (I.diff - 2) * 0.4 end
	else
		-- испытание проходят в одиночку: каждое следующее немного жёстче
		life, dmg = 0.9 + I.trial * 0.1, 0.9 + I.trial * 0.08
	end
	I.countK = count
	I.life, I.dmg = life * (1 + Balance.PARTY_LIFE * (size - 1)), dmg * (1 + 0.06 * (size - 1))
	I.lives = Runs.lives(id, I.diff, size)
	local plan = Gen.build(id, I.seed, I.opts)
	I.plan = plan
	local sp = Svc.Space.newDungeon(plan, I.ox, I.oy, I.oz)
	I.space, sp.dungeon = sp, I
	sp.lootMul, sp.xpMul, sp.heroMods = loot, xp, mods
	sp.abyss = I.tier
	for _, r in plan.rooms do
		I.rooms[r.id] = { alive = 0, wave = 0, pending = 0 }
		if r.puzzle then I.puzzles[r.id] = { phase = "idle", n = 3, i = 1, lit = {}, plates = plates(I, r.id) } end
	end
	for _, g in plan.gates do sp:setGate(g.cells, false) end
	for _, ob in plan.objs do
		if ob.t == "chest" then I.objs[ob.id] = if ob.locked then "locked" elseif #(plan.spawns[ob.room] or {}) > 0 then "shut" else "ready" elseif ob.t ~= "break" then I.objs[ob.id] = "ready" end
	end
	I.checkpoint = { plan.start.x, plan.start.z }
	Dungeon.list[I.id] = I
	return I
end

--- Начинает загрузку у игрока: клиент построит залы и ответит DungeonReady.
function Dungeon.load(I, h)
	local p = h.player
	h.loading = I
	h.loadT = Clock.now + 25
	Net.fire(p, "Dg", "load", info(I, h))
end
local function admit(I, h)
	h.loading = nil
	if not h.space or h.gone or I.space.gone then return end
	local p = h.player
	if h.space.kind == "world" then
		h.back = I.back or { h.x, h.z }
	end
	Svc.Loot.clear(h)
	Svc.Trade.cancel(p)
	I.heroes[p] = h
	I.emptyT = nil
	I.who[p.UserId] = I.who[p.UserId] or { name = p.DisplayName, class = h.char.class, kills = 0, deaths = 0, gold0 = h.char.gold }
	if not I.t0 then
		I.t0 = Clock.now
		if I.limit then I.tEnd = I.t0 + I.limit end
	end
	h.dgRoom, h.plate, h.trapT = nil, nil, {}
	h.calm = Clock.now + 2
	local x, z = I.checkpoint[1], I.checkpoint[2]
	local fx, fz = I.space:free(I.ox + x + random() * 8 - 4, I.oz + z + random() * 6 - 3, 30)
	Hero.move(h, I.space, fx or I.ox + x, fz or I.oz + z, 0)
	p:SetAttribute("Dungeon", I.def.id)
	Net.fire(p, "Dg", "state", info(I, h))
end

--- Возвращает героя в мир.
function Dungeon.out(h, why: string?)
	local I = instOf(h)
	h.loading = nil
	if not I then return end
	local p = h.player
	I.heroes[p] = nil
	Svc.Loot.clear(h)
	p:SetAttribute("Dungeon", nil)
	local b = h.back or { Layout.spot("hearth", "start") }
	h.back, h.dgRoom = nil, nil
	if h.dead then
		h.dead = false
		h.hp = h.maxHp * 0.5
		p:SetAttribute("Dead", nil)
		Net.fire(p, "Alive")
	end
	local w = Svc.Space.world
	local x, z = w:free(b[1], b[2], 40)
	Net.fire(p, "Dg", "out", why)
	Hero.move(h, w, x or b[1], z or b[2])
	h.calm = Clock.now + 3
	if next(I.heroes) == nil then I.emptyT = Clock.now end
end
--- Игрок вышел из игры или сменил героя.
function Dungeon.left(player)
	for lead, a in asks do
		if a.list[player] ~= nil then
			a.list[player] = nil
			if lead == player then Dungeon.cancelAsk(lead) else Dungeon.askPush(a) end
		end
	end
	for _, I in Dungeon.list do
		if I.heroes[player] then
			I.heroes[player] = nil
			player:SetAttribute("Dungeon", nil)
			if next(I.heroes) == nil then I.emptyT = Clock.now end
		end
	end
end
function Dungeon.destroy(I)
	Dungeon.list[I.id] = nil
	slots[I.slot] = nil
	for p, h in table.clone(I.heroes) do Dungeon.out(h) end
	for _, a in table.clone(I.space.actors) do if a.kind ~= "player" then Mobs.remove(a) end end
	I.space:destroy()
end

---------------------------------------------------------------- победа и поражение
local function entranceBack(id: string)
	local place, npc = Runs.entrance(id)
	if place then
		local x, z = Layout.spot(place, "portal")
		local p = Data.places[place]
		return { x or p.x, (z or p.z) + 16 }
	end
	local x, z = Quests.npcPos(npc or "mira")
	return { x, z + (if npc == "warden" then -9 else 8) }
end

function Dungeon.bossDown(I, _m)
	I.bossLeft -= 1
	if I.bossLeft > 0 or I.state ~= "run" then return end
	I.state = "done"
	I.doneT = Clock.now
	local time = Clock.now - I.t0
	local id = I.def.id
	local room = I.plan.rooms[I.plan.bossRoom]
	I.rooms[room.id].hold = nil
	clearRoom(I, room.id)
	local inTime = not I.limit or time <= I.limit
	local n = 0
	for _ in I.heroes do n += 1 end
	local list = {}
	for uid, w in I.who do table.insert(list, { uid = uid, name = w.name, class = w.class, kills = w.kills, deaths = w.deaths }) end
	for p, h in I.heroes do
		if h.dead then Hero.revive(h, 0.5) end
		local P, char = h.P, h.char
		local w = I.who[p.UserId]
		local sum: any = { id = id, diff = I.diff, tier = I.tier, trial = I.trial, time = floor(time), kills = I.kills, list = list, inTime = inTime, limit = I.limit }
		if I.trial then
			if Svc.Grow.trialDone(h, I.trial) then sum.asc = 2 end
			Hero.xp(h, Balance.xpToNext(I.lvl) * 0.25, I.lvl)
		else
			local rec = char.dungeons[id] or { d = 0, n = 0, t = {} }
			rec.n += 1
			local key = tostring(if I.tier then 1 else I.diff)
			if not I.tier then
				if I.diff > rec.d then
					rec.d = I.diff
					sum.first = true
				end
				if not rec.t[key] or time < rec.t[key] then
					sum.record = rec.t[key] ~= nil
					rec.t[key] = floor(time)
				end
			end
			P:set("char/dungeons/" .. id, rec)
			Hero.xp(h, Balance.xpToNext(I.lvl) * (if I.tier then 0.05 else 0.09) * (I.space.xpMul or 1) * (if sum.first then 2 else 1), I.lvl)
			Svc.Progress.add(p, "dungeons", 1)
			if w.deaths == 0 then Svc.Progress.add(p, "flawless", 1) end
			if I.diff == 4 then Svc.Progress.add(p, "inferno", 1) end
			if time < 480 then Svc.Progress.add(p, "fastRuns", 1) end
			if n >= 2 then Svc.Progress.add(p, "partyDungeons", 1) end
			Svc.Guild.xp(p, floor(110 * (1 + (I.diff - 1) * 0.5) * (if I.tier then 1.5 + I.tier * 0.05 else 1) * (if n >= 2 then 1.25 else 1)))
			if I.tier then
				if inTime then
					if I.tier > char.abyss.best then
						P:set("char/abyss/best", I.tier)
						sum.first = true
						Svc.Progress.max(p, "abyssBest", I.tier)
						if I.tier % 5 == 0 then Svc.Session.news(h, "abyss", { tier = I.tier }) end
						for _, pet in Data.list.pets do if pet.src == "abyss" and I.tier >= (pet.tier or 10) then Svc.Pet.unlock(h, pet.id) end end
					end
					Svc.Quest.event(p, { k = "abyss", tier = I.tier })
					Svc.Session.abyss(h, I.tier, floor(time))
				end
			else Svc.Quest.event(p, { k = "dungeon", id = id, diff = I.diff }) end
			if sum.first and not I.tier then
				local bag = { [({ "orb_chaos", "orb_crown", "orb_exalt", "orb_divine" })[I.diff]] = 2, key_vault = 1 }
				if I.diff >= 3 then bag.abyss_core = I.diff - 1 end
				for k, v in bag do P:give(k, v) end
				sum.bag = bag
			end
		end
		Net.fire(p, "Dg", "done", sum)
	end
	-- награда: у каждого свой сундук в зале босса; портал домой
	I.reward = {}
	I.objs.reward, I.objs.home = "ready", "ready"
	all(I, "reward", r1(room.x), r1(room.z + 12), r1(room.x), r1(room.z - 14))
	I.closeT = Clock.now + 300
end

local function fail(I, why: string)
	if I.state ~= "run" then return end
	I.state = "fail"
	all(I, "fail", why)
	I.closeT = Clock.now + 9
end

--- Правила гибели внутри подземелья.
function Dungeon.heroDied(h, opts)
	local I = instOf(h)
	local w = I.who[h.player.UserId]
	if w then w.deaths += 1 end
	if I.state == "done" then
		opts.where, opts.wait = "checkpoint", 2
		return
	end
	opts.lives = I.lives
	if I.lives > 0 then opts.where, opts.wait = "checkpoint", min(10, 3 + (w and w.deaths or 1))
	else opts.where, opts.wait = "none", 2 end
	Clock.after(0.1, function() Dungeon.checkFail(I) end)
end
function Dungeon.checkFail(I)
	if I.state ~= "run" or I.lives > 0 then return end
	for _, h in I.heroes do if not h.dead then return end end
	if next(I.heroes) then fail(I, "dead") end
end
function Dungeon.reviveSelf(h)
	local I = instOf(h)
	if I.state == "fail" then return end
	if I.state == "run" then
		if I.lives <= 0 then return end
		I.lives -= 1
		all(I, "lives", I.lives, h.player.UserId)
	end
	local c = I.checkpoint
	local x, z = I.space:free(I.ox + c[1] + random() * 8 - 4, I.oz + c[2] + random() * 8 - 4, 30)
	h.calm = Clock.now + 2
	Hero.revive(h, 1, x or I.ox + c[1], z or I.oz + c[2])
	Hero.fillFlasks(h)
end

---------------------------------------------------------------- сбор отряда
function Dungeon.askPush(a)
	local l = {}
	for p, v in a.list do table.insert(l, { p.UserId, p.DisplayName, v }) end
	for p in a.list do Net.fire(p, "DgAsk", { id = a.id, diff = a.diff, tier = a.tier, lead = a.lead.UserId, list = l, till = a.till }) end
end
function Dungeon.cancelAsk(lead)
	local a = asks[lead]
	if not a then return end
	asks[lead] = nil
	for p in a.list do Net.fire(p, "DgAsk", nil) end
end
local function canJoin(p): boolean
	local h = Svc.Hero.of[p]
	return h ~= nil and h.space ~= nil and h.space.kind == "world" and not h.dead and not h.loading
end
local function begin(a)
	asks[a.lead] = nil
	local list = {}
	for p, v in a.list do
		Net.fire(p, "DgAsk", nil)
		if v == true and canJoin(p) then table.insert(list, Hero.of[p]) end
	end
	local lead = Hero.of[a.lead]
	if not lead or not table.find(list, lead) then return false, "err_player" end
	if a.id == "abyss" and a.tier > 1 and not a.free then
		if not lead.P:take("seal_abyss", 1) then return false, "err_seal" end
	end
	local I = Dungeon.create(a.id, a, #list)
	I.back = entranceBack(a.id)
	for _, h in list do Dungeon.load(I, h) end
	return true, I.id
end
--- Стоит ли герой у входа.
local function atEntrance(h, id: string): boolean
	if not h.space or h.space.kind ~= "world" then return false end
	local place, npc = Runs.entrance(id)
	if npc then return Svc.Quest.near(h, npc) end
	local p = place and Data.places[place]
	return p ~= nil and (h.x - p.x) ^ 2 + (h.z - p.z) ^ 2 < (p.r + 12) ^ 2
end
function Dungeon.enter(h, id: string, diff: number, tier: number?, free: boolean?): (boolean, any)
	local player = h.player
	if h.dead then return false, "err_dead" end
	if h.loading or asks[player] then return false, "err_busy" end
	if not free and not atEntrance(h, id) then return false, "err_far" end
	if Hero.fighting(h) then return false, "err_combat" end
	if id == "abyss" then tier = tier or 1 else tier = nil end
	local ok, err = Runs.can(h.char, id, diff, tier)
	if not ok then return false, err end
	if id == "abyss" and tier > 1 and not free and h.P:bag("seal_abyss") < 1 then return false, "err_seal" end
	local a = { id = id, diff = if id == "abyss" or id == "trial" then 1 else diff, tier = tier, trial = if id == "trial" then h.char.ascDone + 1 else nil, lead = player, list = { [player] = true }, till = Clock.now + 30, free = free }
	local pt = Svc.Party.of[player]
	if pt and id ~= "trial" then
		if pt.leader ~= player then return false, "err_leader" end
		for _, p in pt.list do if p ~= player and canJoin(p) then a.list[p] = "wait" end end
	end
	local others = 0
	for p in a.list do if p ~= player then others += 1 end end
	if others == 0 then return begin(a) end
	asks[player] = a
	Dungeon.askPush(a)
	return true, "ask"
end

---------------------------------------------------------------- взаимодействие
local function objById(I, id: string)
	for _, o in I.plan.objs do if o.id == id then return o end end
	return nil
end
function Dungeon.use(h, id: string, arg): (boolean, any)
	local I = instOf(h)
	if not I then return false, "err_instance" end
	if h.dead then return false, "err_dead" end
	local lx, lz = h.x - I.ox, h.z - I.oz
	local function near(x: number, z: number, r: number?): boolean return (lx - x) ^ 2 + (lz - z) ^ 2 < (r or 13) ^ 2 end
	local uid = h.player.UserId
	if id == "reward" or id == "home" then
		if I.state ~= "done" then return false, "err_instance" end
		local room = I.plan.rooms[I.plan.bossRoom]
		if id == "home" then
			if not near(room.x, room.z - 14, 16) then return false, "err_far" end
			Dungeon.out(h, "done")
			return true
		end
		if not near(room.x, room.z + 12, 16) then return false, "err_far" end
		if I.reward[uid] then return false, "err_taken" end
		I.reward[uid] = true
		local tier = if I.trial then 3 elseif I.tier then (if I.doneT - I.t0 <= I.limit then 4 else 2) else min(5, 1 + I.diff)
		Svc.Loot.chest(h, tier, I.lvl, I.ox + room.x, I.oz + room.z + 16)
		if I.tier and I.doneT - I.t0 <= I.limit then
			Svc.Loot.drop(h, { stack = "seal_abyss", n = 1 }, I.ox + room.x + 3, I.oz + room.z + 16)
			Svc.Loot.drop(h, { stack = "abyss_core", n = 1 + I.tier // 8 }, I.ox + room.x - 3, I.oz + room.z + 16)
		end
		return true
	end
	local g = tonumber(string.match(id, "^gate(%d+)$"))
	if g then
		local gate = I.plan.gates[g]
		if not gate or not gate.vault or I.open[g] then return false, "err_args" end
		if not near(gate.x, gate.z, 18) then return false, "err_far" end
		if not h.P:take("key_vault", 1) then return false, "err_mats" end
		Dungeon.gate(I, gate)
		for p in I.heroes do Svc.Progress.add(p, "vaults", 1) end
		return true
	end
	local o = objById(I, id)
	if not o then return false, "err_args" end
	if not near(o.x, o.z) then return false, "err_far" end
	local st = I.objs[id]
	if o.t == "exit" then
		if Hero.fighting(h) then return false, "err_combat" end
		Dungeon.out(h, "left")
		return true
	elseif o.t == "chest" then
		if st == "locked" then return false, "err_locked" end
		if st == "shut" then return false, "err_reqs" end
		if st ~= "ready" then return false, "err_taken" end
		Dungeon.obj(I, o, "open")
		for _, a in I.heroes do Svc.Loot.chest(a, o.tier, I.lvl, I.ox + o.x, I.oz + o.z + 5) end
		return true
	elseif o.t == "shrine" then
		if st ~= "ready" then return false, "err_taken" end
		local i = table.find(o.pick, arg)
		if not i or i > 3 then return false, "err_args" end
		Dungeon.obj(I, o, "used", arg)
		for _, a in I.heroes do if not a.dead then Combat.buff(a, arg, 150, { v = 0 }) end end
		return true
	elseif o.t == "camp" then
		I.camp = I.camp or {}
		if I.camp[uid] then return false, "err_taken" end
		if Hero.fighting(h) then return false, "err_combat" end
		I.camp[uid] = true
		h.hp, h.mp = h.maxHp, h.maxMp
		Hero.fillFlasks(h)
		Combat.buff(h, "rested", 600, { v = 0 })
		Hero.vitals(h)
		return true
	elseif o.t == "brazier" then
		local pz = I.puzzles[o.room]
		if pz.phase == "done" or pz.lit[o.i] then return false, "err_taken" end
		pz.lit[o.i] = Clock.now + 9
		Dungeon.obj(I, o, "lit", 9)
		if not pz.guard then
			pz.guard = true
			local room = I.plan.rooms[o.room]
			for _, p in wavePoints(I, room, 3) do spawnMob(I, { mob = Svc.Loot.rng:weighted(I.def.mobs, 2)[1], x = p[1], z = p[2] }, nil, { sight = 90, noloot = "less" }) end
		end
		return true
	elseif o.t == "cursed" then
		if st ~= "ready" then return false, "err_taken" end
		Dungeon.obj(I, o, "live")
		local rs = I.rooms[o.room]
		rs.live, rs.hold, rs.waves, rs.wave, rs.clear = true, true, 3, 0, nil
		rs.tEnd = Clock.now + 75
		startWave(I, o.room)
		return true
	end
	return false, "err_args"
end

---------------------------------------------------------------- такт
local TRAP_R = 1.2
local function traps(I)
	local now = Clock.now
	for _, h in I.heroes do
		if not h.dead and h.space == I.space then
			local x, z = h.x - I.ox, h.z - I.oz
			for _, t in I.plan.traps do
				if abs(t.x - x) < 32 and abs(t.z - z) < 32 and (h.trapT[t.id] or 0) <= now then
					local on, tx, tz = Gen.trapState(t, now)
					if on then
						local hit
						if t.r then hit = (x - tx) ^ 2 + (z - tz) ^ 2 < (t.r + (if t.t == "blades" then TRAP_R else 0)) ^ 2
						else hit = abs(x - tx) < t.w / 2 and abs(z - tz) < t.h / 2 end
						if hit and (h.y or 0) - I.oy < 3.2 then
							h.trapT[t.id] = now + (t.tick or if t.t == "blades" then 1 else t.up + 0.3)
							local v = Balance.mobDamage(I.lvl) * t.k * min(2.5, I.dmg)
							Combat.strike(nil, h, { dmg = { [t.dt] = v }, total = v, spread = 0.1, sure = true, mobAil = if t.ail then { t.ail, 40 } else nil })
						end
					end
				end
			end
		end
	end
end
local function enter(I, h, id: number)
	local st, room = I.rooms[id], I.plan.rooms[id]
	h.dgRoom = id
	reveal(I, id)
	for _, r in room.links do reveal(I, r) end
	if room.kind == "waves" and not st.clear and not st.waves then
		st.waves = #I.plan.waves
		Clock.after(1.5, function() if not I.space.gone then startWave(I, id) end end)
	elseif room.kind == "boss" and not st.clear and I.state == "run" and not I.fight then
		I.fight = true
		local ids = {}
		for _, m in I.bosses do table.insert(ids, m.id) end
		all(I, "boss", ids, I.bosses[1] and I.bosses[1].def.id)
	elseif st.alive <= 0 and not st.hold and not st.clear and room.kind ~= "start" then clearRoom(I, id) end
end
local function rules(I)
	local now = Clock.now
	if I.rules.volcanic then
		for _, h in I.heroes do
			if not h.dead and (h.volcT or 0) <= now and h.dgRoom and not I.rooms[h.dgRoom].clear then
				h.volcT = now + 2.6 + random() * 2
				explode(I, h.x + (h.vx or 0) * 0.3, h.z + (h.vz or 0) * 0.3, Balance.mobDamage(I.lvl) * I.dmg * 1.8, "fire", 8, 1.1)
			end
		end
	end
	if I.rules.hunter then
		I.huntT = I.huntT or I.t0 + 45
		if now > I.huntT and (not I.hunter or I.hunter.dead) then
			if I.hunter then
				I.hunter, I.huntT = nil, now + 70
				return
			end
			for _, h in I.heroes do
				if not h.dead then
					local a = random() * 6.283
					local x, z = I.space:free(h.x + math.cos(a) * 46, h.z + math.sin(a) * 46, 40)
					if x then
						I.hunter = Mobs.spawn(I.space, "hunter", I.lvl, x, z, { life = I.life * 0.5, dmg = I.dmg, sight = 400, noloot = "less" })
						I.hunter.target = h
						all(I, "hunter")
					end
					break
				end
			end
		end
	end
end
local function tick()
	local now = Clock.now
	for _, I in table.clone(Dungeon.list) do
		if I.closeT and now > I.closeT then
			Dungeon.destroy(I)
			continue
		end
		if I.emptyT and now - I.emptyT > (if I.state == "run" then 90 else 5) or not I.t0 and now - I.born > 60 then
			Dungeon.destroy(I)
			continue
		end
		local inRoom = {}
		for _, h in I.heroes do
			if h.space == I.space then
				local cell = Gen.cellAt(I.plan, h.x - I.ox, h.z - I.oz)
				if cell then
					local rid = cell.room
					if rid then
						inRoom[rid] = inRoom[rid] or {}
						if not h.dead then table.insert(inRoom[rid], h) end
						if h.dgRoom ~= rid or not I.rooms[rid].live then enter(I, h, rid) end
					elseif cell.hall then
						local hall = I.plan.halls[cell.hall]
						reveal(I, hall.to)
						reveal(I, hall.from)
						h.dgRoom = nil
					end
				end
			end
		end
		if I.state ~= "fail" then
			-- загадки и проклятия работают и после победы: можно спокойно доисследовать
			for id in I.puzzles do puzzleTick(I, id, inRoom[id] or {}) end
			for id, st in I.rooms do if st.waves and st.tEnd and now > st.tEnd then Dungeon.curseEnd(I, id, false) end end
			if I.state == "run" and I.t0 then rules(I) end
		end
	end
	for lead, a in table.clone(asks) do if now > a.till then begin(a) end end
	for _, h in Hero.of do
		if h.loading and now > h.loadT then admit(h.loading, h) end
	end
end

function Dungeon.init()
	Clock, Combat, Mobs, Hero, Relay = Svc.Clock, Svc.Combat, Svc.Mobs, Svc.Hero, Svc.Relay
	Net.handle("Dungeon.start", { "string", "int", "int?" }, 1, function(player, id, diff, tier)
		local h = Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		return Dungeon.enter(h, id, diff, tier)
	end)
	--- Следующий ярус Бездны сразу после победы — печать не нужна.
	Net.handle("Dungeon.next", {}, 1, function(player)
		local h = Hero.of[player]
		local I = h and instOf(h)
		if not I or not I.tier or I.state ~= "done" or I.nexted then return false, "err_instance" end
		if I.doneT - I.t0 > I.limit then return false, "err_reqs" end
		local pt = Svc.Party.of[player]
		if pt and pt.leader ~= player then return false, "err_leader" end
		if h.dead then return false, "err_dead" end
		I.nexted = true
		local list = {}
		for _, x in I.heroes do if not x.dead then table.insert(list, x) end end
		local N = Dungeon.create("abyss", { tier = I.tier + 1 }, #list)
		N.back = I.back
		for _, x in list do Dungeon.load(N, x) end
		return true
	end)
	Net.handle("Dungeon.answer", { "int", "boolean" }, 3, function(player, lead, yes)
		for p, a in asks do
			if p.UserId == lead and a.list[player] ~= nil and p ~= player then
				a.list[player] = yes
				local wait = false
				for _, v in a.list do if v == "wait" then wait = true end end
				if wait then Dungeon.askPush(a) else begin(a) end
				return true
			end
		end
		return false, "err_player"
	end)
	Net.handle("Dungeon.go", {}, 2, function(player)
		local a = asks[player]
		if not a then return false, "err_args" end
		return begin(a)
	end)
	Net.handle("Dungeon.cancel", {}, 2, function(player)
		Dungeon.cancelAsk(player)
		return true
	end)
	Net.handle("Dungeon.leave", {}, 1, function(player)
		local h = Hero.of[player]
		local I = h and instOf(h)
		if not I then return false, "err_instance" end
		if I.state == "run" and Hero.fighting(h) and not h.dead then return false, "err_combat" end
		Dungeon.out(h, "left")
		Dungeon.checkFail(I)
		return true
	end)
	--- Вернуться в заход, из которого вышел или вылетел.
	Net.handle("Dungeon.back", {}, 1, function(player)
		local h = Hero.of[player]
		if not h or not canJoin(player) then return false, "err_busy" end
		local I = Dungeon.lastOf(player)
		if not I then return false, "err_instance" end
		Dungeon.load(I, h)
		return true
	end)
	Net.handle("Dungeon.use", { "string", "string?" }, 5, function(player, id, arg)
		local h = Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		return Dungeon.use(h, id, arg)
	end)
	Net.on("DungeonReady", { "int" }, 2, function(player, inst)
		local h = Hero.of[player]
		if h and h.loading and h.loading.id == inst then
			local I = h.loading
			if instOf(h) then
				-- переход на следующий ярус: выходим из прошлого захода без остановки в мире
				local old = instOf(h)
				old.heroes[player] = nil
				if next(old.heroes) == nil then old.emptyT = Clock.now end
			end
			admit(I, h)
		end
	end)
end
--- Незаконченный заход, в котором участвовал игрок.
function Dungeon.lastOf(player)
	for _, I in Dungeon.list do if I.state == "run" and I.who[player.UserId] and not I.heroes[player] then return I end end
	return nil
end
Dungeon.tick, Dungeon.traps = tick, traps
function Dungeon.start()
	Clock.every(0.2, tick)
	Clock.every(0.1, function() for _, I in Dungeon.list do if I.state ~= "fail" then traps(I) end end end)
end
return Dungeon
