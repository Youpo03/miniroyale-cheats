--!nonstrict
--[[ Монстры, боссы и призванные союзники: появление, ИИ, приёмы, свойства элиты, гибель.
Каждый моб «думает» ~10 раз в секунду. Приём: замах (клиент показывает анимацию и отметку) -> исполнение -> восстановление.
События: act (анимация), tele (отметка: c круг, r кольцо, l полоса, k сектор), blast/linefx/conefx/ringfx (удар). ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Mobs = { list = {} }
local Clock, Combat, Relay
local floor, max, min, sqrt, rad, abs = math.floor, math.max, math.min, math.sqrt, math.rad, math.abs
local sin, cos, atan2 = math.sin, math.cos, math.atan2
local random = math.random
local list = Mobs.list

local function r1(v: number): number return floor(v * 10 + 0.5) / 10 end
local function r2(v: number): number return floor(v * 100 + 0.5) / 100 end
local function fwd(yaw: number): (number, number) return -sin(yaw), -cos(yaw) end
local function dist(a, b): number return sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
local function yawTo(a, x: number, z: number): number return atan2(-(x - a.x), -(z - a.z)) end

---------------------------------------------------------------- появление
--[[ o: yaw, elite (свойства {id}), life/dmg/spd (множители), size, camp, owner, group, power, dur, home {x,z}, leash, tag, noloot, aggro, onDie, res, sleep ]]
function Mobs.spawn(space, id: string, lvl: number, x: number, z: number, o)
	o = o or {}
	local d = Data.monsters[id]
	local m = {
		id = Combat.newId(), kind = if o.owner then "minion" elseif d.object then "object" else "mob", team = if o.owner then 1 elseif d.object then 3 else 2,
		def = d, lvl = lvl, x = x, z = z, y = space:height(x, z), yaw = o.yaw or random() * 6.283, radius = d.radius, size = o.size or 1,
		buffs = {}, contrib = {}, cds = {}, home = o.home or { x, z }, leash = o.leash, camp = o.camp, tag = o.tag, owner = o.owner, group = o.group,
		noloot = o.noloot, onDie = o.onDie, untargetable = d.untargetable, immortal = d.immortal, boss = d.boss or nil, res = table.clone(d.res or {}), state = 0,
		dmgMul = o.dmg or 1, spdMul = o.spd or 1, aspd = 1, nt = Clock.now + random() * 0.2, lt = Clock.now, born = Clock.now, sight = o.sight,
	}
	local life = Balance.mobLife(lvl) * d.life * (o.life or 1)
	if o.elite then
		m.elite = true
		m.traits = o.elite
		m.size *= 1.18
		life *= 3.2
		m.dmgMul *= 1.25
		for _, tid in o.elite do
			local t = Data.elites[tid]
			if t.spd then m.spdMul *= t.spd end
			if t.aspd then m.aspd *= t.aspd end
			if t.life then life *= t.life end
			if t.dmg then m.dmgMul *= t.dmg end
			if t.size then m.size *= t.size end
			if t.res then for k, v in t.res do m.res[k] = (m.res[k] or 0) + v end end
			if t.ail then m.ail = t.ail end
			if t.leech then m.leech = t.leech end
			if t.regen then m.regen = t.regen end
			if t.thorns then m.thorns = t.thorns end
			if t.shield then m.shieldK = t.shield end
		end
		m.radius *= m.size
	end
	if o.res then for k, v in o.res do m.res[k] = (m.res[k] or 0) + v end end
	if d.object then life = 1 end
	if o.owner then
		local h = o.owner
		life = h.maxHp * (o.lifeK or 0.45) * d.life * (1 + (h.sheet.add.minion_life or 0) / 100)
		m.power, m.skill, m.mdt = o.power, o.skill, o.dt
		m.spdMul *= 1 + (h.sheet.add.minion_spd or 0) / 100
		for k, v in h.sheet.res do m.res[k] = v end
		if o.dur then m.dieT = Clock.now + o.dur * (1 + (h.sheet.add.dur or 0) / 100) end
		table.insert(h.minions, m)
	end
	m.maxHp = max(1, floor(life))
	m.hp = m.maxHp
	if m.shieldK then
		m.shield = m.maxHp * m.shieldK
		m.maxShield = m.shield
	end
	m.power = m.power or Balance.mobDamage(lvl) * d.dmg
	m.armour = Balance.mobArmour(lvl) * (if d.fam == "construct" or d.fam == "crystal" then 2 elseif d.ai == "brute" or d.boss then 1.5 else 1)
	m.sleep = o.sleep
	space:add(m)
	list[m.id] = m
	if o.owner then
		-- союзник виден сразу
		Relay.interest(space)
	end
	return m
end
--- Призыв союзника героем с ограничением числа.
function Mobs.summon(h, id: string, x: number, z: number, o)
	local same = {}
	for _, m in h.minions do if m.group == o.group then table.insert(same, m) end end
	table.sort(same, function(a, b) return a.born < b.born end)
	for i = 1, #same - o.max + 1 do Mobs.remove(same[i]) end
	return Mobs.spawn(h.space, id, h.lvl, x, z, { owner = h, group = o.group, power = o.power, skill = o.skill, dur = o.dur, lifeK = o.life, dt = o.dt, spd = 1 })
end
--- Убирает без добычи.
function Mobs.remove(m)
	if m.removed then return end
	m.removed, m.dead = true, true
	list[m.id] = nil
	if m.owner then
		local i = table.find(m.owner.minions, m)
		if i then table.remove(m.owner.minions, i) end
	end
	if m.space then m.space:remove(m) end
	Combat.freeId(m.id)
end

---------------------------------------------------------------- урон и состояние
local has
local function pwr(m): number
	if m.owner then
		-- сила союзника следует за навыком хозяина
		if m.skill and not m.owner.gone and m.owner.char.skills[m.skill] then return Svc.Hero.calc(m.owner, m.skill).sum * m.def.dmg end
		return (m.power or 1) * m.def.dmg
	end
	return m.power * m.dmgMul * (if m.enraged then 1.12 else 1)
end
local function packet(m, sk, k: number?, extra)
	local dt = sk.dt or m.mdt or "phys"
	local v = pwr(m) * (k or sk.k or 1)
	local pk = { dmg = { [dt] = v }, total = v, spread = 0.1, stun = sk.stun, slow = sk.slow, mobAil = sk.ail or m.ail }
	if m.owner then
		pk.crit, pk.critMult, pk.dotInc, pk.dotMore = 6 + (m.owner.sheet.add.minion_crit or 0), 1.6, 1, 1
		pk.mobAil = nil
		if sk.ail then pk.ail = { [sk.ail[1]] = sk.ail[2] } end
	end
	if extra then for a, b in extra do pk[a] = b end end
	return pk
end
Mobs.packet = packet
local function speed(m): number
	if has(m, "root") or has(m, "freeze") or has(m, "stun") then return 0 end
	local v = m.def.spd * m.spdMul
	if has(m, "mob_haste") then v *= 1.25 end
	if m.enraged then v *= 1.12 end
	if has(m, "chill") then v *= 0.75 end
	if has(m, "slow") then v *= max(0.25, 1 + m.buffs.slow.v / 100) end
	return v
end
local function tempo(m): number return m.aspd * (if has(m, "mob_haste") then 1.25 else 1) * (if m.enraged then 1.25 else 1) * (if has(m, "chill") then 0.85 else 1) end

--- Биты состояния для клиента: 1 огонь, 2 холод, 4 шок, 8 яд, 16 кровь, 32 оглушён, 64 щит, 128 ярость.
local function flags(m): number
	local f = 0
	local d = m.dots
	if d then
		if d.ignite then f += 1 end
		if d.poison or d.drain then f += 8 end
		if d.bleed then f += 16 end
	end
	if has(m, "chill") or has(m, "freeze") then f += 2 end
	if has(m, "shock") then f += 4 end
	if has(m, "stun") or has(m, "freeze") or has(m, "root") then f += 32 end
	if (m.shield or 0) > 0 or m.shieldMul then f += 64 end
	if m.enraged or has(m, "mob_haste") then f += 128 end
	return f
end

---------------------------------------------------------------- движение
local function passable(m, x: number, z: number): boolean
	local c = m.space:cell(x, z)
	return c == 1 or (c == 2 and m.def.fly ~= nil)
end
--- Шаг со скольжением вдоль преграды. Возвращает true, если сдвинулся.
local function step(m, dx: number, dz: number, d: number): boolean
	local nx, nz = m.x + dx * d, m.z + dz * d
	if not passable(m, nx, nz) then
		if abs(dx) > 0.15 and passable(m, m.x + (if dx > 0 then d else -d) * 0.8, m.z) then nx, nz = m.x + (if dx > 0 then d else -d) * 0.8, m.z
		elseif abs(dz) > 0.15 and passable(m, m.x, m.z + (if dz > 0 then d else -d) * 0.8) then nx, nz = m.x, m.z + (if dz > 0 then d else -d) * 0.8
		else return false end
	end
	m.space:move(m, nx, nz)
	m.y = m.space:height(nx, nz)
	Relay.mark(m)
	return true
end
local function turn(m, yaw: number, rate: number, dt: number)
	local d = (yaw - m.yaw + math.pi) % 6.283185 - math.pi
	local k = rate * dt
	m.yaw += if abs(d) <= k then d else (if d > 0 then k else -k)
	Relay.mark(m)
end
--- Идёт к точке: прямо, если видно, иначе по полю путей к цели.
local function walk(m, tx: number, tz: number, sp: number, dt: number, target): boolean
	local dx, dz = tx - m.x, tz - m.z
	local d = sqrt(dx * dx + dz * dz)
	if d < 0.4 or sp <= 0 then return false end
	dx, dz = dx / d, dz / d
	if target and d > 5 then
		-- проверяем видимость пути изредка
		if (m.clrT or 0) < Clock.now then
			m.clrT = Clock.now + 0.35 + random() * 0.15
			m.clr = if m.def.fly then m.space:los(m.x, m.z, tx, tz) else m.space:clear(m.x, m.z, tx, tz)
		end
		if not m.clr then
			local fx, fz = m.space:flowDir(m.space:flow(target), m.x, m.z)
			if fx then dx, dz = fx, fz end
		end
	end
	turn(m, atan2(-dx, -dz), 9, dt)
	return step(m, dx, dz, min(d, sp * dt))
end
--- Расталкивание, чтобы толпа не сливалась в одну точку.
local function separate(m, dt: number)
	if m.boss or m.def.ai == "still" then return end
	local px, pz, n = 0, 0, 0
	for _, o in m.space:near(m.x, m.z, m.radius * 0.8, m.team) do
		if o ~= m and o.kind ~= "player" then
			local dx, dz = m.x - o.x, m.z - o.z
			local d = sqrt(dx * dx + dz * dz)
			local want = (m.radius + o.radius) * 0.95
			if d < want then
				if d < 0.05 then dx, dz, d = random() - 0.5, random() - 0.5, 0.5 end
				local k = (want - d) / want
				px += dx / d * k
				pz += dz / d * k
				n += 1
				if n >= 5 then break end
			end
		end
	end
	if n > 0 then
		local l = sqrt(px * px + pz * pz)
		if l > 0.05 then step(m, px / l, pz / l, min(l * 6, 5) * dt) end
	end
end

---------------------------------------------------------------- отметки и удары
local function tele(m, kind: string, x: number, z: number, a: number, b: number, yaw: number, delay: number, sk)
	if m.team == 2 then Relay.near(m.space, x, z, { "tele", kind, r1(x), r1(z), r1(a), r1(b), r2(yaw), r2(delay), sk.dt or "phys", sk.fx or false, m.id }) end
end
local function alive(m, sp): boolean return not m.dead and m.space == sp and not sp.gone end
local function later(m, sec: number, fn)
	local sp = m.space
	Clock.after(sec, function() if alive(m, sp) then fn() end end)
end
local function blast(m, x: number, z: number, r: number, sk, k: number?)
	Relay.near(m.space, x, z, { "blast", sk.fx or "hit", r1(x), r1(z), r1(r), sk.dt or "phys", false, m.id })
	Combat.circle(m.space, m.team, x, z, r, m, packet(m, sk, k))
end

--- Начало приёма: act = { sk, t (конец замаха), yaw, tx, tz, target }
local START, FIN = {}, {}
local function begin(m, sk, target)
	local now = Clock.now
	local tm = tempo(m)
	local wind = sk.wind / (if m.boss then min(tm, 1.25) else tm)
	local tx, tz = target.x, target.z
	-- упреждение для снарядов и прыжков
	if target.kind == "player" and (sk.type == "proj" or sk.type == "slam" and sk.at ~= "self") and random() < 0.4 and target.vx then
		local lead = if sk.type == "proj" then wind + dist(m, target) / sk.speed else wind
		tx, tz = m.space:cast(tx, tz, tx + target.vx * lead * 0.7, tz + target.vz * lead * 0.7)
	end
	local yaw = yawTo(m, tx, tz)
	m.yaw = yaw
	m.cds[sk.id] = now + (sk.cd + sk.wind) / tm * (0.9 + random() * 0.25)
	m.gcd = now + wind + (if m.boss then 0.55 else 0.35) / tm
	m.act = { sk = sk, t = now + wind, yaw = yaw, tx = tx, tz = tz, target = target, wind = wind }
	Relay.near(m.space, m.x, m.z, { "act", m.id, sk.id, r2(wind), r2(yaw), r1(tx), r1(tz) })
	local st = START[sk.type]
	if st then st(m, sk, m.act) end
	Relay.mark(m)
end
Mobs.begin = begin

FIN.melee = function(m, sk, a)
	Combat.cone(m.space, m.team, m.x, m.z, a.yaw, sk.range * max(1, m.size * m.def.size * 0.7) + 2, sk.arc, m, packet(m, sk))
end
local function slamAt(m, sk, a): (number, number)
	if sk.at == "self" then
		local fx, fz = fwd(a.yaw)
		local o = (sk.off or 0)
		return m.x + fx * o, m.z + fz * o
	end
	return a.tx, a.tz
end
START.slam = function(m, sk, a)
	a.cx, a.cz = slamAt(m, sk, a)
	tele(m, "c", a.cx, a.cz, sk.r, 0, 0, a.wind, sk)
	if sk.lob then Relay.near(m.space, m.x, m.z, { "lob", m.id, r1(a.cx), r1(a.cz), r2(a.wind), sk.fx }) end
end
FIN.slam = function(m, sk, a) blast(m, a.cx, a.cz, sk.r, sk) end
FIN.proj = function(m, sk, a)
	local n = sk.n or 1
	-- доворот на цель к моменту выстрела
	if not sk.ring and a.target and not a.target.dead and n < 4 then a.yaw = yawTo(m, a.tx, a.tz) end
	for i = 1, n do
		local off = if sk.ring then (i - 1) / n * 360 elseif n == 1 then 0 else ((i - 1) / (n - 1) - 0.5) * sk.spread
		local dx, dz = fwd(a.yaw + rad(off))
		local boom = nil
		Combat.shoot({
			space = m.space, src = m, team = m.team, x = m.x + dx * m.radius, z = m.z + dz * m.radius, y = m.y, dx = dx, dz = dz, speed = sk.speed, range = sk.range + 14, r = sk.r, homing = sk.homing, aim = sk.homing and a.target or nil,
			fx = sk.fx, dt = sk.dt or m.mdt, boom = boom, onHit = function(t) Combat.strike(m, t, packet(m, sk, nil, { proj = true })) end,
		})
	end
end
local function lines(m, sk, a, fn)
	local n = sk.n or 1
	for i = 1, n do fn(a.yaw + rad(if n == 1 then 0 elseif (sk.fan or 0) * n >= 360 then (i - 1) * 360 / n else (i - (n + 1) / 2) * sk.fan)) end
end
START.line = function(m, sk, a)
	a.x0, a.z0 = m.x, m.z
	lines(m, sk, a, function(yaw) tele(m, "l", m.x, m.z, sk.len, sk.w, yaw, a.wind, sk) end)
end
FIN.line = function(m, sk, a)
	lines(m, sk, a, function(yaw)
		Relay.near(m.space, a.x0, a.z0, { "linefx", sk.fx or "hit", r1(a.x0), r1(a.z0), r2(yaw), sk.len, sk.w, sk.dt or "phys" })
		Combat.line(m.space, m.team, a.x0, a.z0, yaw, sk.len, sk.w, m, packet(m, sk), function(t) if sk.pull and not t.dead then Combat.pull(t, m.x, m.z, sk.pull) end end)
	end)
end
START.cone = function(m, sk, a) tele(m, "k", m.x, m.z, sk.len, sk.arc, a.yaw, a.wind, sk) end
FIN.cone = function(m, sk, a)
	Relay.near(m.space, m.x, m.z, { "conefx", sk.fx or "hit", r1(m.x), r1(m.z), r2(a.yaw), sk.len, sk.arc, sk.dt or "phys", m.id })
	Combat.cone(m.space, m.team, m.x, m.z, a.yaw, sk.len, sk.arc, m, packet(m, sk))
end
START.ring = function(m, sk, a) tele(m, "r", m.x, m.z, sk.r, sk.inner, 0, a.wind, sk) end
FIN.ring = function(m, sk)
	Relay.near(m.space, m.x, m.z, { "ringfx", sk.fx or "hit", r1(m.x), r1(m.z), sk.r, sk.inner, sk.dt or "phys" })
	Combat.circle(m.space, m.team, m.x, m.z, sk.r, m, packet(m, sk), function(t) return dist(m, t) > sk.inner - t.radius * 0.5 end)
end
START.leap = function(m, sk, a)
	-- приземляется рядом с целью, но не в стену
	local d = max(0.1, sqrt((a.tx - m.x) ^ 2 + (a.tz - m.z) ^ 2))
	local reach = min(d, sk.range)
	a.cx, a.cz = m.space:cast(m.x, m.z, m.x + (a.tx - m.x) / d * reach, m.z + (a.tz - m.z) / d * reach)
	if not passable(m, a.cx, a.cz) then
		local x, z = m.space:free(a.cx, a.cz, 14)
		a.cx, a.cz = x or m.x, z or m.z
	end
	tele(m, "c", a.cx, a.cz, sk.r, 0, 0, a.wind + sk.air, sk)
end
FIN.leap = function(m, sk, a)
	Relay.near(m.space, m.x, m.z, { "mleap", m.id, r1(m.x), r1(m.z), r1(a.cx), r1(a.cz), sk.air })
	m.space:move(m, a.cx, a.cz)
	m.y = m.space:height(a.cx, a.cz)
	m.airT = Clock.now + sk.air
	m.gcd = max(m.gcd, m.airT + 0.4)
	later(m, sk.air, function() blast(m, a.cx, a.cz, sk.r, sk) end)
end
START.charge = function(m, sk, a)
	local fx, fz = fwd(a.yaw)
	a.x2, a.z2 = m.space:cast(m.x, m.z, m.x + fx * sk.len, m.z + fz * sk.len, m.def.fly ~= nil)
	a.len = sqrt((a.x2 - m.x) ^ 2 + (a.z2 - m.z) ^ 2)
	a.rep = a.rep or sk.repeats or 1
	tele(m, "l", m.x, m.z, max(4, a.len), sk.w, a.yaw, a.wind, sk)
end
FIN.charge = function(m, sk, a)
	if a.len < 2 then return end
	m.dash = { x1 = m.x, z1 = m.z, x2 = a.x2, z2 = a.z2, t0 = Clock.now, t1 = Clock.now + a.len / sk.speed, sk = sk, hit = {}, a = a }
	Relay.near(m.space, m.x, m.z, { "mdash", m.id, r1(m.x), r1(m.z), r1(a.x2), r1(a.z2), r2(a.len / sk.speed), sk.fx })
	m.gcd = m.dash.t1 + 0.5
end
FIN.summon = function(m, sk)
	m.kids = m.kids or {}
	for i = #m.kids, 1, -1 do if m.kids[i].dead then table.remove(m.kids, i) end end
	for _ = 1, min(sk.n, sk.max - #m.kids) do
		local ang = random() * 6.283
		local r = m.radius + 5 + random() * 6
		local x, z = m.space:free(m.x + cos(ang) * r, m.z + sin(ang) * r, 16)
		if x then
			local k = Mobs.spawn(m.space, sk.mob, m.lvl, x, z, { life = 0.8 * (m.kidLife or 1), dmg = m.dmgMul, noloot = "less", home = m.home, leash = m.leash, camp = nil })
			k.target = m.target
			k.kid = true
			table.insert(m.kids, k)
			Relay.near(m.space, x, z, { "blast", "raise", r1(x), r1(z), 4, "void" })
		end
	end
end
local function zoneAt(m, sk, x: number, z: number)
	Combat.zone({
		space = m.space, src = m, team = m.team, x = x, z = z, r = sk.r, dur = sk.dur, tick = sk.tick, fx = sk.fx, dt = sk.dt or "phys", pull = sk.pull, slow = sk.slow,
		onTick = function(t)
			local pk = packet(m, sk)
			pk.sure, pk.dot = true, false
			pk.stun, pk.slow, pk.mobAil = nil, nil, nil
			pk.ground = true
			Combat.strike(m, t, pk)
		end,
	})
end
START.zone = function(m, sk, a)
	a.pts = {}
	for i = 1, sk.n or 1 do
		local x, z = a.tx, a.tz
		if i > 1 then
			local ang, d = random() * 6.283, (0.4 + random() * 0.6) * sk.scatter
			x, z = m.space:cast(a.tx, a.tz, a.tx + cos(ang) * d, a.tz + sin(ang) * d)
		end
		table.insert(a.pts, { x, z })
		tele(m, "c", x, z, sk.r, 0, 0, a.wind, sk)
	end
end
FIN.zone = function(m, sk, a) for _, p in a.pts do zoneAt(m, sk, p[1], p[2]) end end
FIN.buff = function(m, sk)
	for _, o in m.space:near(m.x, m.z, sk.r, m.team) do if o.kind ~= "player" then Combat.buff(o, sk.buff, sk.dur) end end
	Relay.near(m.space, m.x, m.z, { "nova", "drum", r1(m.x), r1(m.z), sk.r, "fire" })
end
-- у слабых лекарей песнь слабее, а несколько песен подряд почти не складываются: иначе два шамана держат стаю бесконечно
FIN.heal = function(m, sk)
	local v = sk.pct / 100 * math.clamp(0.45 + m.lvl / 30, 0.5, 1)
	for _, o in m.space:near(m.x, m.z, sk.r, m.team) do
		if o.kind ~= "player" and not o.boss then
			Combat.heal(o, o.maxHp * v * (if (o.sung or 0) > Clock.now then 0.3 else 1))
			o.sung = Clock.now + sk.cd
		end
	end
	Relay.near(m.space, m.x, m.z, { "nova", "mheal", r1(m.x), r1(m.z), sk.r, "heal" })
end
-- серия ударов: отметки появляются одна за другой, каждая падает через время замаха
START.barrage = function(m, sk, a)
	local sp = m.space
	for i = 1, sk.n do
		local function mark()
			if not alive(m, sp) then return end
			local t = a.target
			if not t or t.dead or t.space ~= sp then t = m.target end
			local tx, tz = if t then t.x else a.tx, if t then t.z else a.tz
			local x, z = tx, tz
			if sk.scatter > 0 and i % 3 ~= 1 then
				local ang, d = random() * 6.283, sqrt(random()) * sk.scatter
				x, z = sp:cast(tx, tz, tx + cos(ang) * d, tz + sin(ang) * d)
			end
			local delay = max(0.85, sk.wind)
			tele(m, "c", x, z, sk.r, 0, 0, delay, sk)
			Relay.near(sp, x, z, { "fall", sk.fx or "rock", r1(x), r1(z), sk.r, r2(delay) })
			later(m, delay, function() blast(m, x, z, sk.r, sk) end)
		end
		if i == 1 then mark() else Clock.after((i - 1) * sk.every, mark) end
	end
	m.gcd = max(m.gcd, Clock.now + sk.n * sk.every * 0.6 + 0.3)
end
FIN.barrage = function() end -- всё уже запущено в начале приёма
START.beam = function(m, sk, a)
	for i = 1, sk.n do tele(m, "l", m.x, m.z, sk.len, sk.w, a.yaw + rad((i - 1) * 360 / sk.n), a.wind, sk) end
end
FIN.beam = function(m, sk, a)
	m.beam = { sk = sk, yaw = a.yaw, t0 = Clock.now, ends = Clock.now + sk.dur, hit = {} }
	m.gcd = m.beam.ends + 0.4
	Relay.near(m.space, m.x, m.z, { "mbeam", m.id, r1(m.x), r1(m.z), r2(a.yaw), sk.n, sk.len, sk.w, sk.dur, sk.rot, sk.dt or "phys", r2(Clock.now) })
end
START.blink = function(m, sk, a)
	-- исчезает сразу по окончании замаха и появляется под целью после задержки
	a.wind = sk.wind
end
FIN.blink = function(m, sk, a)
	local t = a.target
	local tx, tz = if t and not t.dead then t.x else a.tx, if t and not t.dead then t.z else a.tz
	local x, z = m.space:free(tx, tz, 16)
	x, z = x or m.x, z or m.z
	m.hidden = true
	Relay.near(m.space, m.x, m.z, { "mhide", m.id, r1(m.x), r1(m.z), sk.fx })
	tele(m, "c", x, z, sk.r, 0, 0, sk.delay or 0.8, sk)
	m.gcd = Clock.now + (sk.delay or 0.8) + 0.6
	local sp = m.space
	Clock.after(sk.delay or 0.8, function()
		if m.dead or m.space ~= sp then return end
		m.hidden = nil
		sp:move(m, x, z)
		m.y = sp:height(x, z)
		if m.def.ai == "still" then m.home = { x, z } end
		Relay.near(sp, x, z, { "mshow", m.id, r1(x), r1(z), sk.fx })
		if sk.k then blast(m, x, z, sk.r, sk) end
		Relay.mark(m)
	end)
end

--- Приём из союзного навыка или события, минуя выбор.
function Mobs.force(m, skillId: string, target) begin(m, Data.mobSkills[skillId], target) end

---------------------------------------------------------------- рывок и луч (продолжительные действия)
local function dashing(m, now: number)
	local d = m.dash
	local t = min(1, (now - d.t0) / max(0.01, d.t1 - d.t0))
	local nx, nz = d.x1 + (d.x2 - d.x1) * t, d.z1 + (d.z2 - d.z1) * t
	local ox, oz = m.x, m.z
	m.space:move(m, nx, nz)
	m.y = m.space:height(nx, nz)
	Relay.mark(m)
	local len = sqrt((nx - ox) ^ 2 + (nz - oz) ^ 2)
	for _, q in m.space:near((ox + nx) / 2, (oz + nz) / 2, len / 2 + d.sk.w / 2, Combat.enemyOf(m.team)) do
		if not d.hit[q] and not q.untargetable then
			d.hit[q] = true
			Combat.strike(m, q, packet(m, d.sk))
			if not q.dead then Combat.pull(q, m.x, m.z, -6) end
			if m.dead then return end
		end
	end
	if t >= 1 then
		m.dash = nil
		local rep = d.a.rep - 1
		if rep > 0 and m.target and not m.target.dead then
			-- серия рывков: короткий замах и снова
			local sk = d.sk
			local tg = m.target
			local a = { sk = sk, t = now + 0.55, wind = 0.55, yaw = yawTo(m, tg.x, tg.z), tx = tg.x, tz = tg.z, target = tg, rep = rep }
			m.yaw = a.yaw
			m.act = a
			Relay.near(m.space, m.x, m.z, { "act", m.id, sk.id, 0.55, r2(a.yaw), r1(tg.x), r1(tg.z) })
			START.charge(m, sk, a)
		end
	end
end
local function beaming(m, now: number)
	local b = m.beam
	if now >= b.ends then
		m.beam = nil
		return
	end
	local sk = b.sk
	local yaw = b.yaw + rad(sk.rot) * (now - b.t0)
	for i = 1, sk.n do
		Combat.line(m.space, m.team, m.x, m.z, yaw + rad((i - 1) * 360 / sk.n), sk.len, sk.w, m, nil, function(t)
			if (b.hit[t] or 0) < now - 0.45 then
				b.hit[t] = now
				Combat.strike(m, t, packet(m, sk))
			end
		end)
	end
end

---------------------------------------------------------------- выбор цели
--- Можно ли видеть и атаковать цель.
local function good(m, t): boolean
	return t ~= nil and not t.dead and t.space == m.space and not t.untargetable and not t.hidden and not (t.kind == "player" and (t.afk or Combat.has(t, "smoke")))
end
local function nearest(m, r: number)
	local best, bd = nil, r
	for _, t in m.space:near(m.x, m.z, r, Combat.enemyOf(m.team)) do
		if good(m, t) then
			local d = dist(m, t) - (if t.def and t.def.taunt then 14 else 0) + (if t.kind == "minion" then 5 else 0)
			if d < bd and (d < 9 or m.space:los(m.x, m.z, t.x, t.z)) then best, bd = t, d end
		end
	end
	return best
end
--- Есть ли место среди нападающих на героя. Тот, кого ударили, отвечает всегда; остальные ждут очереди.
local function room(h): boolean
	local cap = if h.kind == "player" and h.char then Balance.crowd(h.char.lvl) else 99
	if cap >= 30 then return true end
	if (h.foesT or 0) <= Clock.now then
		h.foesT = Clock.now + 0.25
		h.foes = 0
		for _, m in h.space:near(h.x, h.z, 60, 2) do if m.target == h and not m.dead and not m.boss then h.foes += 1 end end
	end
	if h.foes >= math.floor(cap + 0.5) then return false end
	h.foes += 1
	return true
end
--- Поднимает группу: сосед замечает врага вместе с раненым.
function Mobs.alert(m, src, r: number?)
	if m.kind ~= "mob" or m.dead or not src or src.dead then return end
	m.sleep = nil
	if not m.target or m.target.dead then
		m.target = src
		m.aggroT = Clock.now
	end
	if (m.callT or 0) > Clock.now then return end
	m.callT = Clock.now + 3
	for _, o in m.space:near(m.x, m.z, r or 18, m.team) do
		if o ~= m and o.kind == "mob" and not o.target and not o.immortal and (o.boss or room(src)) then
			o.sleep = nil
			o.target = src
			o.aggroT = Clock.now
			o.callT = Clock.now + 1.5
		end
	end
end
function Mobs.taunt(m, h)
	if m.kind ~= "mob" or m.dead then return end
	m.target, m.tauntT, m.sleep = h, Clock.now + 3, nil
end

---------------------------------------------------------------- решения
--- Подходящий приём из готовых: редкие (с долгой перезарядкой) в приоритете.
local function choose(m, d: number)
	local now = Clock.now
	local best, bw = nil, 0
	local hp = m.hp / m.maxHp
	for _, id in m.def.skills do
		local s = Data.mobSkills[id]
		if s and (m.cds[id] or 0) <= now and (not s.hp or hp <= s.hp) then
			local reach = s.range * (if s.type == "melee" then max(1, m.size * m.def.size * 0.7) else 1)
			if d <= reach + (if s.type == "melee" then 1 else 0) and d >= (s.min or 0) then
				local w = s.cd * (0.6 + random() * 0.8)
				if s.type == "heal" then
					-- лечит, только если есть кого
					local need = false
					for _, o in m.space:near(m.x, m.z, s.r, m.team) do if o.hp < o.maxHp * 0.7 and not o.boss then need = true break end end
					if not need then w = 0 end
				elseif s.type == "buff" then
					if has(m, s.buff) then w = 0 end
				elseif s.type == "summon" then
					local n = 0
					for _, k in m.kids or {} do if not k.dead then n += 1 end end
					if n >= s.max * 0.6 then w = 0 end
				end
				if w > bw then best, bw = s, w end
			end
		end
	end
	return best
end

local function goHome(m)
	m.target = nil
	m.back = true
	m.contrib = {}
	m.act, m.dash, m.beam = nil, nil, nil
end
--- Особенности элиты в бою.
local function traits(m, now: number)
	for _, id in m.traits do
		local t = Data.elites[id]
		local key = "t_" .. id
		if (m.cds[key] or 0) <= now then
			if t.trail then
				m.cds[key] = now + 1.3
				zoneAt(m, { r = 4, dur = 3.5, tick = 0.5, fx = "lava", dt = "fire", k = 0.22 }, m.x, m.z)
			elseif t.nova then
				m.cds[key] = now + 5.5
				local x, z = m.x, m.z
				local sk = { k = 1.1, dt = "cold", fx = "ice", ail = { "chill", 100 } }
				tele(m, "c", x, z, 11, 0, 0, 1, sk)
				later(m, 1, function() blast(m, x, z, 11, sk) end)
			elseif t.sparks then
				m.cds[key] = now + 4
				for i = 1, 5 do
					local dx, dz = fwd(random() * 6.283)
					local sk = { k = 0.7, dt = "light", ail = { "shock", 40 } }
					Combat.shoot({ space = m.space, src = m, team = m.team, x = m.x, z = m.z, y = m.y, dx = dx, dz = dz, speed = 26, range = 34, r = 1.5, fx = "spark", dt = "light", onHit = function(q) Combat.strike(m, q, packet(m, sk, nil, { proj = true })) end })
				end
			elseif t.blink then
				m.cds[key] = now + 6
				local tg = m.target
				if tg and dist(m, tg) > 9 and m.def.ai ~= "still" then
					local ang = random() * 6.283
					local x, z = m.space:free(tg.x + cos(ang) * 6, tg.z + sin(ang) * 6, 10)
					if x then
						Relay.near(m.space, m.x, m.z, { "mblink", m.id, r1(m.x), r1(m.z), r1(x), r1(z) })
						m.space:move(m, x, z)
						m.y = m.space:height(x, z)
						Relay.mark(m)
					end
				end
			elseif t.aura then
				m.cds[key] = now + 2
				for _, o in m.space:near(m.x, m.z, 22, m.team) do if o ~= m and o.kind == "mob" then Combat.buff(o, t.aura, 2.6) end end
			elseif t.clones then
				if m.hp < m.maxHp * 0.5 then
					m.cds[key] = math.huge
					for _ = 1, t.clones do
						local x, z = m.space:free(m.x + random() * 10 - 5, m.z + random() * 10 - 5, 10)
						if x then
							local k = Mobs.spawn(m.space, m.def.id, m.lvl, x, z, { life = 0.7, dmg = m.dmgMul * 0.7, noloot = "less", home = m.home, leash = m.leash, size = m.size * 0.85 })
							k.target = m.target
						end
					end
				end
			else m.cds[key] = math.huge end
		end
	end
	if m.maxShield and m.shield <= 0 and not m.shieldT then m.shieldT = now + 9 end
	if m.shieldT and now > m.shieldT then
		m.shieldT = nil
		m.shield = m.maxShield * 0.6
	end
end

local function idle(m, now: number, dt: number)
	if m.back then
		-- возвращается домой и залечивает раны
		local d = sqrt((m.home[1] - m.x) ^ 2 + (m.home[2] - m.z) ^ 2)
		if d < 5 or (m.backT or now) < now - 14 then
			if d > 30 then
				m.space:move(m, m.home[1], m.home[2])
				m.y = m.space:height(m.x, m.z)
			end
			m.back, m.backT = nil, nil
			m.hp = m.maxHp
			m.enraged = nil
			Relay.mark(m)
		else
			m.backT = m.backT or now
			walk(m, m.home[1], m.home[2], max(speed(m), 14) * 1.2, dt)
			if m.hp < m.maxHp then m.hp = min(m.maxHp, m.hp + m.maxHp * 0.15 * dt) end
		end
		return
	end
	if m.immortal or m.def.object then return end
	-- заметить героя
	if (m.lookT or 0) <= now then
		m.lookT = now + 0.3 + random() * 0.2
		local r = m.sight or (if m.boss then 60 elseif m.space.kind == "world" then 32 else 40)
		if m.sleep then r = 12 end
		local t = nearest(m, r)
		m.gaze = nil
		if t and not (t.kind == "player" and t.calm and t.calm > now) then
			if not m.boss and not room(t) then
				-- очередь занята: смотрит на героя, но не лезет
				m.gaze = t
				return
			end
			m.target = t
			Mobs.alert(m, t)
			m.gcd = max(m.gcd or 0, now + 0.25 + random() * 0.4)
			Relay.near(m.space, m.x, m.z, { "spot", m.id })
			return
		end
	end
	if m.def.ai == "still" or m.sleep or m.boss then return end
	if m.gaze then
		turn(m, yawTo(m, m.gaze.x, m.gaze.z), 5, dt)
		return
	end
	-- бродит возле дома
	if m.wander then
		local d = sqrt((m.wander[1] - m.x) ^ 2 + (m.wander[2] - m.z) ^ 2)
		if d < 1.5 or now > m.wanderT or not walk(m, m.wander[1], m.wander[2], m.def.spd * 0.35, dt) then
			m.wander = nil
			m.wanderT = now + 2 + random() * 6
		end
	elseif (m.wanderT or 0) <= now then
		local ang, r = random() * 6.283, 4 + random() * 9
		local x, z = m.home[1] + cos(ang) * r, m.home[2] + sin(ang) * r
		if m.space:walk(x, z) and m.space:clear(m.x, m.z, x, z) then
			m.wander = { x, z }
			m.wanderT = now + 6
		else m.wanderT = now + 2 end
	end
end

--- Трус: убегает от героя (золотой гоблин).
local function flee(m, now: number, dt: number)
	local t = m.target
	local dx, dz = m.x - t.x, m.z - t.z
	local d = max(0.1, sqrt(dx * dx + dz * dz))
	if (m.fleeT or 0) <= now then
		m.fleeT = now + 0.8 + random() * 0.8
		local base = atan2(-dx, -dz) + (random() - 0.5) * 1.6
		for i = 0, 5 do
			local yaw = base + (if i % 2 == 0 then 1 else -1) * i * 0.5
			local fx, fz = fwd(yaw)
			if m.space:clear(m.x, m.z, m.x + fx * 16, m.z + fz * 16) then
				m.fyaw = yaw
				break
			end
		end
	end
	local fx, fz = fwd(m.fyaw or 0)
	turn(m, m.fyaw or 0, 10, dt)
	step(m, fx, fz, speed(m) * (if d < 26 then 1 else 0.7) * dt)
end

local function combat(m, now: number, dt: number)
	local t = m.target
	if not good(m, t) then
		m.target = nil
		local nt = nearest(m, 46)
		if nt then m.target = nt else goHome(m) end
		return
	end
	local d = dist(m, t) - t.radius
	-- поводок в открытом мире
	if m.leash and (m.x - m.home[1]) ^ 2 + (m.z - m.home[2]) ^ 2 > m.leash * m.leash and not (m.tauntT and m.tauntT > now) then
		goHome(m)
		return
	end
	if d > 150 then
		goHome(m)
		return
	end
	-- пересмотр цели
	if (m.reT or 0) <= now and not (m.tauntT and m.tauntT > now) then
		m.reT = now + 1.2 + random()
		if m.boss then
			-- босс: чаще бьёт того, кто наносит больше урона, но не забывает ближних
			local best, bs = t, -1
			for _, q in m.space:near(m.x, m.z, 90, Combat.enemyOf(m.team)) do
				if good(m, q) then
					local s = (if q.player then (m.contrib[q.player] or 0) / m.maxHp else 0) * 2 + 1 - dist(m, q) / 90 + random() * 0.6 + (if q.def and q.def.taunt then 1 else 0)
					if s > bs then best, bs = q, s end
				end
			end
			m.target = best
		elseif d > 14 then
			local n = nearest(m, min(40, d * 0.6))
			if n then m.target = n end
		end
		t = m.target
		d = dist(m, t) - t.radius
	end
	if m.traits then traits(m, now) end
	if m.def.ai == "flee" then
		flee(m, now, dt)
		return
	end
	-- приём
	if (m.gcd or 0) <= now and (m.airT or 0) <= now then
		local sk = choose(m, d)
		if sk and (sk.type == "summon" or sk.type == "buff" or sk.type == "heal" or sk.type == "blink" or d < 8 or m.space:los(m.x, m.z, t.x, t.z)) then
			begin(m, sk, t)
			return
		end
	end
	-- движение
	local ai = m.def.ai
	if ai == "still" then
		turn(m, yawTo(m, t.x, t.z), 5, dt)
		return
	end
	local sp = speed(m)
	if ai == "ranged" or ai == "support" then
		local want = 26
		if d < 12 and (m.gcd or 0) > now - 1 and random() < 0.9 then
			-- отступает, не поворачиваясь спиной
			local dx, dz = m.x - t.x, m.z - t.z
			local l = max(0.1, sqrt(dx * dx + dz * dz))
			turn(m, yawTo(m, t.x, t.z), 8, dt)
			step(m, dx / l, dz / l, sp * 0.7 * dt)
		elseif d > want or not m.space:los(m.x, m.z, t.x, t.z) then walk(m, t.x, t.z, sp, dt, t)
		else
			-- кружит
			m.side = m.side or (if random() < 0.5 then 1 else -1)
			if random() < 0.015 then m.side = -m.side end
			local yaw = yawTo(m, t.x, t.z)
			turn(m, yaw, 8, dt)
			local fx, fz = fwd(yaw + m.side * 1.57)
			if not step(m, fx, fz, sp * 0.35 * dt) then m.side = -m.side end
		end
	else
		local reach = m.radius * 0.6 + (if m.boss then 6 else 3)
		if d > reach then
			-- рой заходит с разных сторон
			local tx, tz = t.x, t.z
			if d > 7 and d < 40 and not m.boss then
				m.flank = m.flank or (random() - 0.5) * 2
				local yaw = yawTo(m, t.x, t.z)
				local fx, fz = fwd(yaw + 1.57)
				local k = min(9, d * 0.35) * m.flank
				local ax, az = t.x + fx * k, t.z + fz * k
				if m.space:walk(ax, az) then tx, tz = ax, az end
			end
			walk(m, tx, tz, sp, dt, t)
		else turn(m, yawTo(m, t.x, t.z), 9, dt) end
	end
	separate(m, dt)
end

--- Союзник: держится рядом с хозяином и дерётся с его врагами.
local function minion(m, now: number, dt: number)
	local h = m.owner
	if h.gone or h.dead or h.space ~= m.space or (m.dieT and now > m.dieT) then
		Mobs.die(m, nil, nil)
		return
	end
	local od = dist(m, h)
	if od > 85 then
		local x, z = m.space:free(h.x + random() * 8 - 4, h.z + random() * 8 - 4, 14)
		if x then
			m.space:move(m, x, z)
			m.y = m.space:height(x, z)
			m.target = nil
			Relay.mark(m)
		end
		return
	end
	local t = m.target
	if (m.reT or 0) <= now then
		m.reT = now + 0.5 + random() * 0.3
		local foe = h.lastFoe
		if foe and good(m, foe) and dist(h, foe) < 60 and (h.hitT or 0) > now - 4 then t = foe
		elseif not good(m, t) or dist(h, t) > 55 then
			local best, bd = nil, 38
			for _, q in m.space:near(h.x, h.z, 38, 2) do
				if good(m, q) and not q.immortal and (q.target or (h.combatT or 0) > now - 4) then
					local d = dist(m, q)
					if d < bd then best, bd = q, d end
				end
			end
			t = best
		end
		m.target = t
		if m.def.taunt and t and (m.cds.taunt or 0) <= now then
			m.cds.taunt = now + 4
			for _, q in m.space:near(m.x, m.z, 16, 2) do Mobs.taunt(q, m) end
		end
	end
	local sp = speed(m)
	if t and good(m, t) then
		local d = dist(m, t) - t.radius
		if (m.gcd or 0) <= now and (m.airT or 0) <= now then
			local sk = choose(m, d)
			if sk then
				begin(m, sk, t)
				return
			end
		end
		if m.def.ai == "ranged" then
			if d > 24 then walk(m, t.x, t.z, sp, dt, t) else turn(m, yawTo(m, t.x, t.z), 9, dt) end
		elseif d > m.radius * 0.6 + 3 then walk(m, t.x, t.z, sp, dt, t)
		else turn(m, yawTo(m, t.x, t.z), 9, dt) end
	elseif od > 9 then walk(m, h.x, h.z, max(sp, h.sheet.walk * 1.1), dt, h)
	end
	separate(m, dt)
end

local function think(m, now: number, dt: number)
	local st = flags(m)
	if st ~= m.state then
		m.state = st
		Relay.mark(m)
	end
	if m.regen and m.hp < m.maxHp then
		m.hp = min(m.maxHp, m.hp + m.maxHp * m.regen * dt)
		Relay.mark(m)
	end
	if m.hidden or (m.airT or 0) > now then return end
	if m.dash then
		dashing(m, now)
		return
	end
	if has(m, "stun") or has(m, "freeze") then return end
	if m.beam then
		beaming(m, now)
		return
	end
	if m.act then
		local a = m.act
		-- во время замаха обычные мобы чуть доворачиваются за целью
		if now >= a.t then
			m.act = nil
			FIN[a.sk.type](m, a.sk, a)
		elseif a.sk.type == "melee" and a.target and not a.target.dead and a.t - now > 0.12 then
			turn(m, yawTo(m, a.target.x, a.target.z), 4, dt)
			a.yaw = m.yaw
		end
		return
	end
	if m.kind == "minion" then
		minion(m, now, dt)
		return
	end
	if m.target then combat(m, now, dt) else idle(m, now, dt) end
end
--- Один проход: шаг ИИ для мобов, рядом с которыми есть герои.
function Mobs.step()
	local now = Clock.now
	for _, m in list do
		if m.nt <= now and not m.dead then
			local dt = min(0.3, now - m.lt)
			m.lt = now
			-- рывки и лучи обновляются чаще
			m.nt = now + (if m.dash then 0.03 elseif m.act then 0.05 else 0.1)
			if m.kind == "object" or m.space == nil then m.nt = math.huge
			else think(m, now, dt) end
		end
	end
end

---------------------------------------------------------------- реакция на события
function Mobs.interrupted(m, kind: string, dur: number)
	if m.act and not (m.boss and m.act.sk.type == "beam") then m.act = nil end
	m.dash = nil
	m.gcd = Clock.now + dur + 0.2
	Relay.near(m.space, m.x, m.z, { "stun", m.id, r2(dur), kind })
	Relay.mark(m)
end
function Mobs.wasHit(m, src, total: number)
	if m.kind == "object" then return end
	local who = if src and src.owner then src.owner else src
	if m.kind == "mob" then
		m.sleep = nil
		if src and (not m.target or m.back) and not src.dead then
			m.back = nil
			Mobs.alert(m, src)
		elseif src and src.kind == "player" and m.target ~= src and not m.boss and random() < 0.12 and dist(m, src) < 40 and not (m.tauntT and m.tauntT > Clock.now) then m.target = src end
		if m.thorns and who and who.sheet and not who.dead and src == who then Combat.lose(who, min(total * m.thorns, who.maxHp * 0.06), m, { proc = true }, 0) end
		if m.boss and not m.dead then
			local hp = m.hp / m.maxHp
			local ph = if hp <= 0.25 then 3 elseif hp <= 0.5 then 2 else 1
			if ph > (m.phase or 1) then
				m.phase = ph
				if ph == 3 then m.enraged = true end
				Relay.near(m.space, m.x, m.z, { "phase", m.id, ph })
			end
		end
	end
	if who and who.sheet then who.lastFoe = m end
end
--- Вампиризм элиты: вызывает Combat, когда моб нанёс урон.
function Mobs.dealt(m, total: number)
	if m.leech and not m.dead then Combat.heal(m, total * m.leech / 100 * 3) end
end

--- Гибель: событие клиентам, особенности, добыча и опыт.
function Mobs.die(m, src, pk)
	if m.dead then return end
	m.dead = true
	local sp = m.space
	local who = if src and src.owner then src.owner else src
	local hero = who and who.sheet and who or nil
	Relay.died(m, hero)
	if m.kind == "minion" then
		Mobs.remove(m)
		return
	end
	if m.kind == "mob" then
		if m.def.split and not m.kid then
			for _ = 1, 2 do
				local x, z = sp:free(m.x + random() * 6 - 3, m.z + random() * 6 - 3, 8)
				if x then
					local k = Mobs.spawn(sp, m.def.split, m.lvl, x, z, { life = 0.6, dmg = m.dmgMul, noloot = "less", home = m.home, leash = m.leash })
					-- в открытом мире осколки исчезают, когда рядом никого нет
					if k and sp.kind == "world" and Svc.World.strays then Svc.World.strays[k] = Clock.now end
					k.target, k.kid = m.target, true
				end
			end
		end
		if m.traits then
			for _, id in m.traits do
				if Data.elites[id].boom then
					-- взрыв после смерти, от которого можно убежать
					local x, z, k = m.x, m.z, pwr(m) * 2
					Relay.near(sp, x, z, { "tele", "c", r1(x), r1(z), 13, 0, 0, 1.3, "fire", "boom", m.id })
					Clock.after(1.3, function()
						if sp.gone then return end
						Relay.near(sp, x, z, { "blast", "bomb", r1(x), r1(z), 13, "fire" })
						Combat.circle(sp, 2, x, z, 13, nil, { dmg = { fire = k }, total = k, spread = 0.1 })
					end)
				end
			end
		end
		if hero then
			hero.killT = Clock.now
			Combat.proc(hero, "kill", m, pk and pk.total or 0)
		end
		if m.boss then for _, k in m.kids or {} do if not k.dead then Mobs.die(k, nil, nil) end end end
		Svc.Loot.mobDied(m, hero)
	else
		Svc.Loot.objectBroken(m, hero)
	end
	if m.onDie then xpcall(m.onDie, Clock.guard, m, hero) end
	if m.camp then Svc.World.campDied(m) end
	Mobs.remove(m)
end

--- Манекен считает урон в секунду.
function Mobs.dummyHit(m, h, total: number)
	local now = Clock.now
	local d = h.dps
	if not d or now - d.last > 3 or d.m ~= m then
		d = { t0 = now, sum = 0, last = now, m = m, sent = now }
		h.dps = d
	end
	d.sum += total
	d.last = now
	if now - d.sent > 0.5 then
		d.sent = now
		Relay.to(h, { "dps", floor(d.sum / max(1, now - d.t0)), r1(now - d.t0) })
		Svc.Quest.event(h.player, { k = "act", id = "dummy", n = 1 })
	end
	h.lastFoe = m
end

function Mobs.init()
	Clock, Combat, Relay = Svc.Clock, Svc.Combat, Svc.Relay
	has = Combat.has
end
function Mobs.start() Clock.every(1 / 30, Mobs.step) end
return Mobs
