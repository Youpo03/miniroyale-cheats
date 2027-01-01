--!nonstrict
--[[ Открытый мир: лагеря монстров вокруг героев, путевые камни, сбор, находки, события (разломы, мировые боссы, затмение, праздник).
World.events — что сейчас происходит; клиенту приходит Net "Event"(ключ, описание | nil). ]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local WorldMap = require(RS.Shared.Game.WorldMap)
local Layout = require(RS.Shared.Game.Layout)
local Quests = require(RS.Shared.Game.Quests)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local World = { events = {} }
local Clock, Combat, Mobs, Hero
local floor, max, min, sqrt, random = math.floor, math.max, math.min, math.sqrt, math.random
local SHOW, HIDE = 150, 235 -- на каком расстоянии от героя лагерь оживает и исчезает

---------------------------------------------------------------- жители и путевые камни
local byService = {}
for _, n in Data.list.npcs do
	local x, z = Quests.npcPos(n.id)
	for _, s in n.services do
		byService[s] = byService[s] or {}
		table.insert(byService[s], { n.id, x, z })
	end
end
--- Житель с нужной услугой рядом с героем.
function World.nearNpc(h, service: string): string?
	if not h.space or h.space.kind ~= "world" then return nil end
	for _, e in byService[service] or {} do
		if (h.x - e[2]) ^ 2 + (h.z - e[3]) ^ 2 < 22 ^ 2 then return e[1] end
	end
	return nil
end
local function wpSpot(id: string): (number, number)
	local x, z = Layout.spot(id, "wp")
	local p = Data.places[id]
	return x or p.x, z or p.z
end
--- Ближайший открытый путевой камень: id, x, z (точка рядом с камнем).
function World.nearestWp(h): (string, number, number)
	local best, bd = "hearth", math.huge
	for id in h.char.world.waypoints do
		if Data.places[id] and Data.places[id].wp then
			local x, z = wpSpot(id)
			local d = (h.x - x) ^ 2 + (h.z - z) ^ 2
			if d < bd then best, bd = id, d end
		end
	end
	return best, World.arrive(best)
end
--- Куда ставить героя у камня.
function World.arrive(id: string): (number, number)
	local x, z = wpSpot(id)
	if id == "hearth" then x, z = Layout.spot("hearth", "start") end
	local fx, fz = Svc.Space.world:free(x + 3, z + 6, 30)
	return fx or x, fz or z
end
function World.nearestWaypoint(h): (number, number)
	local _, x, z = World.nearestWp(h)
	return x, z
end
local function canTravel(h): (boolean, string?)
	if not h or not h.space then return false, "err_loading" end
	if h.dead then return false, "err_dead" end
	if h.space.kind ~= "world" then return false, "err_dungeon" end
	if Hero.fighting(h) then return false, "err_combat" end
	if h.loading or Svc.Trade.busy(h.player) then return false, "err_busy" end
	return true
end
local function travel(h, x: number, z: number)
	Svc.Loot.clear(h)
	Net.fire(h.player, "Fade")
	h.calm = Clock.now + 3
	Hero.move(h, Svc.Space.world, x, z)
end
--- Свиток: домой, с возможностью один раз вернуться.
function World.travelHome(h)
	h.portal = { x = h.x, z = h.z, till = Clock.now + 420 }
	Net.fire(h.player, "Portal", h.portal)
	travel(h, World.arrive("hearth"))
end

--- Герой оказался в новом регионе.
function World.entered(h, region: string)
	if region == "town" then Svc.Quest.daily(h) end
end
local function count(t): number
	local n = 0
	for _ in t do n += 1 end
	return n
end
local function discover(h, p)
	local w = h.char.world
	h.P:set("char/world/places/" .. p.id, true)
	Svc.Hero.xp(h, Balance.xpToNext(min(h.lvl, p.lvl)) * 0.05, p.lvl)
	Net.fire(h.player, "Found", p.id)
	Svc.Progress.max(h.player, "placesFound", count(w.places))
end
local function explore()
	for _, h in Hero.of do
		if h.space and h.space.kind == "world" and not h.dead then
			local p = WorldMap.placeAt(h.x, h.z, 4)
			h.placeId = p and p.id or nil
			if p then
				if not h.char.world.places[p.id] then discover(h, p) end
				if p.wp and not h.char.world.waypoints[p.id] then
					local x, z = wpSpot(p.id)
					if (h.x - x) ^ 2 + (h.z - z) ^ 2 < 15 ^ 2 then
						h.P:set("char/world/waypoints/" .. p.id, true)
						Net.fire(h.player, "Waypoint", p.id)
					end
				end
				Svc.Quest.event(h.player, { k = "visit", id = p.id })
			end
		end
	end
end

---------------------------------------------------------------- лагеря
local camps
World.eliteK = 1
World.strays = {} -- одиночки без лагеря (золотые гоблины): исчезают, когда рядом никого
local function now0(): number return Clock.now end
local function fill(c)
	local place = c.place and Data.places[c.place]
	local pool = place and place.mobs or Data.regions[c.region].mobs
	local lvl = c.lvl
	local budget = (if place and place.dense then 5 elseif lvl <= 3 then 2.6 else 3.6) + random() * 1.6
	local sp = Svc.Space.world
	local rng = Svc.Loot.rng
	c.mobs, c.alive = {}, 0
	local list = {}
	while budget > 0 and #list < 9 do
		local id = rng:weighted(pool, 2)[1]
		local d = Data.monsters[id]
		local cost = if d.life >= 2.4 then 2.2 elseif d.life < 0.6 then 0.6 else 1
		if cost > budget + 1.1 then
			id = pool[1][1]
			cost = 1
		end
		budget -= cost
		table.insert(list, id)
	end
	local heavy = 1
	for i, id in list do if Data.monsters[id].life > Data.monsters[list[heavy]].life then heavy = i end end
	local elite = random() < 0.075 * World.eliteK and lvl >= 2
	for i, id in list do
		local a, r = random() * 6.283, sqrt(random()) * max(8, c.r)
		local x, z = sp:free(c.x + math.cos(a) * r, c.z + math.sin(a) * r, 16)
		if x then
			local m = Mobs.spawn(sp, id, max(1, lvl + random(-1, 1)), x, z, { camp = c, leash = 95, elite = if elite and i == heavy then Svc.Dungeon.traits(if lvl < 14 then 1 elseif lvl < 34 then 2 else 3, lvl) else nil })
			table.insert(c.mobs, m)
			c.alive += 1
		end
	end
	if lvl >= 3 and random() < 0.022 * World.eliteK then
		local x, z = sp:free(c.x + 6, c.z + 6, 20)
		if x then World.strays[Mobs.spawn(sp, "gold_goblin", lvl, x, z, { leash = 400 })] = now0() end
	end
end
function World.campDied(m)
	local c = m.camp
	if not c.mobs then return end
	c.alive -= 1
	if c.alive <= 0 then
		c.mobs = nil
		c.again = Clock.now + 45 + random() * 40
	end
end
local function campTick()
	local now = Clock.now
	local near = {}
	for _, h in Svc.Space.world.heroes do
		for _, c in camps do
			local dx, dz = c.x - h.x, c.z - h.z
			local d = dx * dx + dz * dz
			if d < HIDE * HIDE then near[c] = min(near[c] or math.huge, d) end
		end
	end
	local want = {}
	for c, d in near do
		c.seenT = now
		if not c.mobs and d < SHOW * SHOW and (c.again or 0) <= now then table.insert(want, { c, d }) end
	end
	-- за раз оживает немного лагерей, зато первыми — ближайшие
	table.sort(want, function(a, b) return a[2] < b[2] end)
	for i = 1, min(#want, 5) do
		fill(want[i][1])
		World.live[want[i][1]] = true
	end
	for c in table.clone(World.live) do
		if not near[c] and now - (c.seenT or 0) > 12 then
			for _, m in c.mobs or {} do if not m.dead then Mobs.remove(m) end end
			c.mobs = nil
			World.live[c] = nil
		elseif not c.mobs then World.live[c] = nil end
	end
	for m, t in table.clone(World.strays) do
		if m.dead then World.strays[m] = nil
		elseif #Svc.Space.world:near(m.x, m.z, HIDE, 1) > 0 then World.strays[m] = now
		elseif now - t > 12 then
			World.strays[m] = nil
			Mobs.remove(m)
		end
	end
end
World.live = {}

---------------------------------------------------------------- события
local function push(key: string) Net.fireAll("Event", key, World.events[key]) end
World.push = push
local function ended(key: string)
	World.events[key] = nil
	push(key)
end

--- Мировой босс у своего алтаря.
function World.wake(placeId: string, by: string?)
	local p = Data.places[placeId]
	local sp = Svc.Space.world
	local x, z = sp:free(p.x, p.z, 40)
	local m = Mobs.spawn(sp, p.boss, p.lvl, x or p.x, z or p.z, { leash = 130, tag = "world", onDie = function(b) World.bossGone(b) end })
	m.baseHp = m.maxHp
	m.scaleN = 1
	World.bossMob = m
	World.events.boss = { k = "boss", place = placeId, mob = p.boss, lvl = p.lvl, live = true, t1 = Clock.now + 900, by = by, id = m.id }
	push("boss")
	return m
end
function World.bossGone(m)
	if World.bossMob == m then
		World.bossMob = nil
		ended("boss")
		World.bossT = Clock.now + Config.WORLD_BOSS_EVERY
	end
end
--- Вызывается добычей: список участников.
function World.bossDied(m, list)
	local names = {}
	for h in list do
		table.insert(names, h.player.DisplayName)
		Svc.Guild.xp(h.player, 200)
	end
	Net.fireAll("News", { k = "worldboss", mob = m.def.id, names = names })
end
local function bossTick()
	local now = Clock.now
	local m = World.bossMob
	if m then
		local n = 0
		for pl in m.contrib do
			local h = Hero.of[pl]
			if h and h.space == m.space and (h.x - m.x) ^ 2 + (h.z - m.z) ^ 2 < 220 ^ 2 then n += 1 end
		end
		if n > m.scaleN then
			-- больше героев — крепче босс
			local k = (1 + 0.65 * (n - 1)) / (1 + 0.65 * (m.scaleN - 1))
			m.maxHp *= k
			m.hp *= k
			m.scaleN = n
		end
		local ev = World.events.boss
		if ev and now > ev.t1 and not m.target then
			Mobs.remove(m)
			World.bossGone(m)
		end
		return
	end
	local ev = World.events.boss
	if ev and not ev.live then
		if now >= ev.t0 then World.wake(ev.place) end
	elseif now >= World.bossT and next(Svc.Space.world.heroes) then
		-- выбираем босса поближе к уровням тех, кто в игре
		local pool = {}
		for _, p in Data.list.places do
			if p.boss then
				local w = 0.2
				for _, h in Hero.of do w += max(0, 1 - math.abs(h.lvl - p.lvl) / 14) end
				table.insert(pool, { p = p, w = w })
			end
		end
		local p = Svc.Loot.rng:weighted(pool, "w").p
		World.events.boss = { k = "boss", place = p.id, mob = p.boss, lvl = p.lvl, t0 = now + 120 }
		push("boss")
	end
end

-- разломы: волны теней недалеко от кого-нибудь из героев
local rift
local RIFT_MOBS = { { "shade", 5 }, { "voidling", 6 }, { "ghost", 3 } }
local function riftWave()
	local ev = World.events.rift
	rift.wave += 1
	ev.wave = rift.wave
	push("rift")
	local sp = Svc.Space.world
	local n = 4 + rift.wave + floor(#rift.heroes * 1.5)
	local rng = Svc.Loot.rng
	for i = 1, n do
		local a = i / n * 6.283 + random()
		local x, z = sp:free(rift.x + math.cos(a) * 15, rift.z + math.sin(a) * 15, 20)
		if x then
			local own = Data.regions[rift.region].mobs
			local pool = if random() < 0.6 or not own or #own == 0 then RIFT_MOBS else own
			local id = rng:weighted(pool, 2)[1]
			rift.alive += 1
			local m = Mobs.spawn(sp, id, rift.lvl, x, z, { leash = 110, sight = 70, home = { rift.x, rift.z }, noloot = "less", elite = if rift.wave == 4 and i == 1 then Svc.Dungeon.traits(2, rift.lvl) else nil, onDie = function()
				if rift then rift.alive -= 1 end
			end })
			table.insert(rift.mobs, m)
		end
	end
end
local function riftClose(win: boolean)
	local r = rift
	rift = nil
	World.riftT = Clock.now + Config.RIFT_EVERY
	for _, m in r.mobs do if not m.dead and not m.target then Mobs.remove(m) end end
	ended("rift")
	if not win then return end
	for h in r.who do
		if h.space == Svc.Space.world and (h.x - r.x) ^ 2 + (h.z - r.z) ^ 2 < 90 ^ 2 then
			Svc.Loot.chest(h, 3, r.lvl, r.x, r.z)
			Svc.Hero.xp(h, Balance.xpToNext(r.lvl) * 0.06, r.lvl)
			Svc.Progress.add(h.player, "rifts", 1)
			Svc.Guild.xp(h.player, 80)
			Svc.Quest.event(h.player, { k = "act", id = "rift", n = 1 })
			Net.fire(h.player, "RiftDone", r.lvl)
		end
	end
end
local function riftTick()
	local now = Clock.now
	if rift then
		local here = {}
		for _, h in Svc.Space.world.heroes do
			if not h.dead and (h.x - rift.x) ^ 2 + (h.z - rift.z) ^ 2 < 40 ^ 2 then
				table.insert(here, h)
				rift.who[h] = true
			end
		end
		rift.heroes = here
		if rift.wave == 0 then
			if #here > 0 then riftWave() elseif now > rift.till then riftClose(false) end
		elseif rift.alive <= 0 then
			if rift.wave >= 4 then riftClose(true) else riftWave() end
		elseif now > rift.till + 150 then riftClose(false) end
		return
	end
	if now < World.riftT then return end
	World.riftT = now + 20
	local pool = {}
	for _, h in Svc.Space.world.heroes do if h.regionId and h.regionId ~= "town" and not h.dead then table.insert(pool, h) end end
	if #pool == 0 then return end
	local h = pool[random(#pool)]
	for _ = 1, 24 do
		local a, d = random() * 6.283, 70 + random() * 80
		local x, z = h.x + math.cos(a) * d, h.z + math.sin(a) * d
		if WorldMap.regionAt(x, z) ~= "town" and not WorldMap.placeAt(x, z, 20) and Svc.Space.world:walk(x, z) and Svc.Space.world:clear(x - 12, z, x + 12, z) and Svc.Space.world:clear(x, z - 12, x, z + 12) then
			World.openRift(x, z)
			return
		end
	end
end
function World.openRift(x: number, z: number)
	local lvl = WorldMap.levelAt(x, z)
	rift = { x = x, z = z, lvl = lvl, region = WorldMap.regionAt(x, z), wave = 0, alive = 0, till = Clock.now + 240, mobs = {}, who = {}, heroes = {} }
	World.events.rift = { k = "rift", x = floor(x), z = floor(z), lvl = lvl, wave = 0, t1 = rift.till }
	push("rift")
end

-- затмение и праздник: общие эффекты для всех героев
local function setMods(key: string, on: boolean, ev)
	local mods = Data.buffs["ev_" .. key].mods
	local i = table.find(Hero.worldMods, mods)
	if on and not i then table.insert(Hero.worldMods, mods) elseif not on and i then table.remove(Hero.worldMods, i) else return end
	World.events[key] = if on then ev or { k = key } else nil
	push(key)
	for _, h in Hero.of do Hero.buffsChanged(h) end
end
function World.eclipse(sec: number)
	World.eliteK = 2.5
	World.eclipseEnd = Clock.now + sec
	setMods("eclipse", true, { k = "eclipse", t1 = World.eclipseEnd })
end
local function skyTick()
	local now = Clock.now
	if World.eclipseEnd then
		if now > World.eclipseEnd then
			World.eclipseEnd = nil
			World.eliteK = 1
			World.eclipseT = now + 2400 + random() * 900
			setMods("eclipse", false)
		end
	elseif now > World.eclipseT and next(Hero.of) then World.eclipse(360) end
	-- суббота и воскресенье по UTC (1 января 1970 — четверг)
	local wd = (os.time() // 86400 + 4) % 7
	setMods("festival", wd == 0 or wd == 6)
end

---------------------------------------------------------------- взаимодействие
local USE = {}
function USE.node(h, id: string)
	local n = WorldMap.nodes()[tonumber(id) or 0]
	if not n then return false, "err_args" end
	if (h.x - n.x) ^ 2 + (h.z - n.z) ^ 2 > 13 ^ 2 then return false, "err_far" end
	h.nodes = h.nodes or {}
	if (h.nodes[n.id] or 0) > Clock.now then return false, "err_cd" end
	h.nodes[n.id] = Clock.now + 300
	local k = random(2, 4)
	Svc.Loot.giveStack(h, n.mat, k)
	if n.k == "crystal" and random() < 0.25 then Svc.Loot.giveStack(h, "essence", 1) end
	Svc.Hero.xp(h, Balance.mobXp(n.lvl) * 2, n.lvl)
	Svc.Guild.xp(h.player, 3)
	return true, { stack = n.mat, n = k, till = h.nodes[n.id] }
end
function USE.secret(h, id: string)
	local s = Data.secrets[id]
	local place
	for _, p in Data.list.places do if p.secret == id then place = p end end
	if not s or not place then return false, "err_args" end
	local x, z = Layout.spot(place.id, "secret")
	if not x or (h.x - x) ^ 2 + (h.z - z) ^ 2 > 15 ^ 2 then return false, "err_far" end
	if h.char.world.secrets[id] then return false, "err_taken" end
	h.P:set("char/world/secrets/" .. id, true)
	if s.kind == "chest" then
		Svc.Loot.chest(h, s.tier, place.lvl, x, z + 5)
		local n = 0
		for k in h.char.world.secrets do if Data.secrets[k] and Data.secrets[k].kind == "chest" then n += 1 end end
		Svc.Progress.max(h.player, "chestsFound", n)
	else
		local n = 0
		for k in h.char.world.secrets do if Data.secrets[k] and Data.secrets[k].kind == "lore" then n += 1 end end
		Svc.Progress.max(h.player, "loreFound", n)
		Svc.Hero.xp(h, Balance.xpToNext(min(h.lvl, place.lvl)) * 0.08, place.lvl)
	end
	Svc.Quest.event(h.player, { k = "secret", id = id })
	return true, { kind = s.kind, id = id }
end
function USE.touch(h, id: string)
	local x, z = Layout.spot(id, "touch")
	if not x then return false, "err_args" end
	if (h.x - x) ^ 2 + (h.z - z) ^ 2 > 15 ^ 2 then return false, "err_far" end
	Svc.Quest.event(h.player, { k = "touch", id = id })
	return true
end
function USE.altar(h, id: string)
	local p = Data.places[id]
	local x, z = Layout.spot(id, "altar")
	if not p or not p.boss or not x then return false, "err_args" end
	if (h.x - x) ^ 2 + (h.z - z) ^ 2 > 16 ^ 2 then return false, "err_far" end
	if World.bossMob then return false, "err_busy" end
	if not h.P:take("sigil_boss", 1) then return false, "err_mats" end
	World.events.boss = nil
	World.wake(id, h.player.DisplayName)
	return true
end
function USE.rest(h, id: string)
	local ok = false
	if id == "inn" then ok = World.nearNpc(h, "inn") ~= nil
	else
		local x, z = Layout.spot(id, "rest")
		ok = x ~= nil and (h.x - x) ^ 2 + (h.z - z) ^ 2 < 18 ^ 2
	end
	if not ok then return false, "err_far" end
	if Hero.fighting(h) then return false, "err_combat" end
	Combat.buff(h, "rested", 900, { v = 0 })
	h.hp, h.mp = h.maxHp, h.maxMp
	Hero.fillFlasks(h)
	Hero.vitals(h)
	Svc.Quest.event(h.player, { k = "touch", id = id })
	return true
end

function World.init()
	Clock, Combat, Mobs, Hero = Svc.Clock, Svc.Combat, Svc.Mobs, Svc.Hero
	World.bossT = Clock.now + min(420, Config.WORLD_BOSS_EVERY)
	World.riftT = Clock.now + min(150, Config.RIFT_EVERY)
	World.eclipseT = Clock.now + 1500 + random() * 600
	camps = WorldMap.camps()
	World.camps = camps
	Net.handle("World.travel", { "string" }, 1, function(player, id)
		local h = Hero.of[player]
		local ok, err = canTravel(h)
		if not ok then return false, err end
		if not h.char.world.waypoints[id] then return false, "err_waypoint" end
		local near = h.regionId == "town"
		if not near then
			for wid in h.char.world.waypoints do
				if Data.places[wid] then
					local x, z = wpSpot(wid)
					if (h.x - x) ^ 2 + (h.z - z) ^ 2 < 26 ^ 2 then near = true end
				end
			end
		end
		if not near then return false, "err_far" end
		travel(h, World.arrive(id))
		h.char.at = id
		return true
	end)
	Net.handle("World.back", {}, 1, function(player)
		local h = Hero.of[player]
		local ok, err = canTravel(h)
		if not ok then return false, err end
		local t = h.portal
		if not t or t.till < Clock.now then return false, "err_args" end
		h.portal = nil
		Net.fire(player, "Portal", nil)
		travel(h, t.x, t.z)
		return true
	end)
	--- К товарищу по отряду: из города или от камня, если он в мире.
	Net.handle("World.join", { "int" }, 0.5, function(player, uid)
		local h = Hero.of[player]
		local ok, err = canTravel(h)
		if not ok then return false, err end
		local t = Players:GetPlayerByUserId(uid)
		local o = t and Hero.of[t]
		if not o or not Svc.Party.of[player] or Svc.Party.of[player] ~= Svc.Party.of[t] then return false, "err_player" end
		if not o.space or o.space.kind ~= "world" then return false, "err_dungeon" end
		local id = World.nearestWp(o)
		if not h.char.world.waypoints[id] then return false, "err_waypoint" end
		travel(h, World.arrive(id))
		return true
	end)
	Net.handle("World.use", { "string", "string" }, 5, function(player, kind, id)
		local h = Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		if h.dead then return false, "err_dead" end
		if h.space.kind ~= "world" or not USE[kind] then return false, "err_args" end
		return USE[kind](h, id)
	end)
end
function World.start()
	local sp = Svc.Space.world
	for _, d in { { 78, 44 }, { 88, 54 }, { 80, 66 } } do
		local x, z = sp:free(d[1], 120 + d[2], 12)
		if x then Mobs.spawn(sp, "dummy", 1, x, z, { yaw = 1.57, noloot = true }) end
	end
	Clock.every(1, campTick)
	Clock.every(1, explore, 0.5)
	Clock.every(1, bossTick, 0.3)
	Clock.every(1, riftTick, 0.7)
	Clock.every(5, skyTick)
end
World.tick = { camp = campTick, explore = explore, boss = bossTick, rift = riftTick, sky = skyTick }
return World
