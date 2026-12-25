--!nonstrict
--[[ Навыки героя: проверка условий, расход, исполнение по видам (melee, proj, nova, …), поддерживаемые навыки, тотемы, ловушки, рывок.
Клиент присылает Cast(ячейка, точка): 0 — основная атака, 1–5 — панель, 6 — высший навык. Всё считает сервер. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Net = require(RS.Shared.Core.Net)
local SkillCalc = require(RS.Shared.Game.SkillCalc)
local Svc = require(script.Parent.Parent.Svc)

local Skills = {}
local Clock, Combat, Relay, Hero, Mobs
local floor, max, min, sqrt, rad = math.floor, math.max, math.min, math.sqrt, math.rad
local random = math.random
local DO = {}
Skills.DO = DO

local function r1(v: number): number return floor(v * 10 + 0.5) / 10 end
local function yawTo(x1, z1, x2, z2): number return math.atan2(-(x2 - x1), -(z2 - z1)) end
local function fwd(yaw: number): (number, number) return -math.sin(yaw), -math.cos(yaw) end

--- Пакет урона из расчёта навыка.
local function packet(c, mult: number?, extra)
	local pk = { dmg = c.dmg, total = c.sum, crit = c.crit, critMult = c.critMult, ail = c.ail, inc = c.inc, spread = c.spread, ailMult = c.ailMult, dotInc = c.dotInc, dotMore = c.dotMore, c = c, mult = mult }
	if extra then for k, v in extra do pk[k] = v end end
	return pk
end
Skills.packet = packet

local function fx(h, ...) Relay.near(h.space, h.x, h.z, { ... }) end
--- Герой ещё в том же пространстве и жив? (для отложенных ударов)
local function valid(h, sp): boolean return not h.gone and not h.dead and h.space == sp and not sp.gone end
local function later(h, sec: number, fn)
	local sp = h.space
	Clock.after(sec, function() if valid(h, sp) then fn() end end)
end
--- Точка прицела не дальше range и не за стеной.
local function aimPoint(h, x: number, z: number, range: number): (number, number)
	local dx, dz = x - h.x, z - h.z
	local d = sqrt(dx * dx + dz * dz)
	if d > range then x, z = h.x + dx / d * range, h.z + dz / d * range end
	return h.space:cast(h.x, h.z, x, z)
end

---------------------------------------------------------------- зона после снаряда или взрыва
local function leave(h, c, x: number, z: number)
	local lv = c.sk.leave
	if not lv then return end
	-- доля от основного урона навыка
	local k = (lv.s or lv.w) / (c.sk.s or c.sk.w or 1)
	local r = lv.r * c.area
	Combat.zone({ space = h.space, src = h, team = 1, x = x, z = z, r = r, dur = lv.dur * (1 + (h.sheet.add.dur or 0) / 100), tick = lv.tick, fx = lv.fx, dt = lv.dt, onTick = function(t)
		Combat.strike(h, t, packet(c, k, { dot = false, sure = true, crit = 0, ail = lv.poison and { poison = lv.poison } or nil, spread = 0, proc = true }))
	end })
end

---------------------------------------------------------------- виды навыков. a = { x, z — прицел, yaw, mult }
DO.melee = function(h, sk, c, a)
	local hits = c.hits or 1
	local gap = c.cast * 0.5 / hits
	local reach = c.reach
	local function swing(i)
		local pk = packet(c, a.mult)
		local n = 0
		Combat.cone(h.space, 1, h.x, h.z, a.yaw, reach, c.arc or 100, h, nil, function(t)
			n += 1
			local p = pk
			if sk.low and t.hp / t.maxHp < 0.35 then p = packet(c, a.mult * sk.low) end
			Combat.strike(h, t, p)
			if sk.stun and t.boss == nil then Combat.pull(t, h.x, h.z, -2.5) end
		end)
		fx(h, "swing", h.player.UserId, sk.fx, r1(h.x), r1(h.z), r1(a.yaw * 10) / 10, r1(reach), c.arc or 100, i, n > 0)
		if n > 0 then Skills.practice(h, sk) end
	end
	swing(1)
	for i = 2, hits do later(h, gap * (i - 1), function() swing(i) end) end
end

DO.slam = function(h, sk, c, a)
	local fxn, fzn = fwd(a.yaw)
	local function blast(x: number, z: number, r: number, mult: number, kind: string?)
		Relay.near(h.space, x, z, { "blast", kind or sk.fx, r1(x), r1(z), r1(r), c.dt or sk.dt or "phys", r1(a.yaw * 10) / 10 })
		if Combat.circle(h.space, 1, x, z, r, h, packet(c, a.mult * mult)) > 0 then Skills.practice(h, sk) end
	end
	if sk.line then
		-- полоса взрывов впереди
		local len = sk.line * c.area
		later(h, sk.delay or 0, function()
			Relay.near(h.space, h.x, h.z, { "linefx", sk.fx, r1(h.x), r1(h.z), r1(a.yaw * 10) / 10, r1(len), r1(c.r * 1.4), c.dt or sk.dt })
			if Combat.line(h.space, 1, h.x, h.z, a.yaw, len, c.r * 1.4, h, packet(c, a.mult)) > 0 then Skills.practice(h, sk) end
		end)
		return
	end
	local x, z = h.space:cast(h.x, h.z, h.x + fxn * c.r * 0.55, h.z + fzn * c.r * 0.55)
	if sk.waves then
		for i = 1, sk.waves do later(h, (i - 1) * (sk.delay or 0.25) + 0.01, function() blast(x, z, c.r + (i - 1) * sk.wavegrow, 1) end) end
		return
	end
	blast(x, z, c.r, 1)
	for i = 1, (sk.after or 0) + (c.set.after or 0) do later(h, (sk.afterdelay or 0.7) * i, function() blast(x, z, c.r, 0.8, "aftershock") end) end
end

DO.proj = function(h, sk, c, a)
	local n = c.n
	local ring = sk.ring
	local spread = if ring then 360 else sk.spread or min(70, (n - 1) * 9)
	local fxn, fzn = fwd(a.yaw)
	local ox, oz = h.x + fxn * 1.5, h.z + fzn * 1.5
	local shared = {} -- один залп не бьёт одну цель больше трёх раз
	for i = 1, n do
		local off = if ring then (i - 1) / n * 360 elseif n == 1 then 0 else ((i - 1) / (n - 1) - 0.5) * spread
		local yaw = a.yaw + rad(off)
		local dx, dz = fwd(yaw)
		local o = {
			space = h.space, src = h, team = 1, x = ox, z = oz, y = h.y, dx = dx, dz = dz, speed = c.speed, range = c.range, r = c.r,
			pierce = c.pierce, chain = c.chain, ret = c.ret, homing = c.homing > 0 and c.homing or nil, boom = c.boom, fx = sk.fx, dt = sk.dt or (c.dmg.fire > c.dmg.phys and "fire") or nil, who = h.player.UserId,
		}
		if sk.pulse then
			-- медленный шар бьёт молниями вокруг себя
			local z0
			o.onHit = function() end
			z0 = Combat.zone({ space = h.space, src = h, team = 1, x = ox, z = oz, r = sk.pulse.r * c.area, dur = c.range / c.speed, tick = sk.pulse.tick, fx = sk.fx, quiet = true, follow = o, onTick = function() end, every = function(zz)
				local list = zz.space:near(o.x, o.z, zz.r, 2)
				if #list > 1 then table.sort(list, function(p, q) return (p.x - o.x) ^ 2 + (p.z - o.z) ^ 2 < (q.x - o.x) ^ 2 + (q.z - o.z) ^ 2 end) end
				local pts = nil
				for k = 1, min(sk.pulse.n, #list) do
					pts = pts or {}
					Relay.near(zz.space, o.x, o.z, { "chain", "light", { r1(o.x), r1(o.z), r1(list[k].x), r1(list[k].z) } })
					Combat.strike(h, list[k], packet(c, a.mult))
				end
				if pts then Skills.practice(h, sk) end
			end })
			o.onEnd = function() Combat.endZone(z0) end
		else
			local boom = c.boom
			o.onHit = function(t, shot)
				shared[t] = (shared[t] or 0) + 1
				if shared[t] > 3 then return end
				Combat.strike(h, t, packet(c, a.mult * (if shared[t] > 1 and n > 1 then 0.45 else 1), { proj = true }))
				Skills.practice(h, sk)
				if boom then shot.main = t end
			end
			o.onEnd = function(x, z, hit)
				if boom and h.space == o.space then
					Relay.near(o.space, x, z, { "blast", sk.fx, r1(x), r1(z), r1(boom), o.dt or "phys" })
					Combat.circle(o.space, 1, x, z, boom, h, packet(c, a.mult * 0.75), function(t) return t ~= o.main end)
				end
				if sk.leave and h.space == o.space then leave(h, c, x, z) end
			end
		end
		Combat.shoot(o)
	end
end

DO.nova = function(h, sk, c, a)
	local function wave(i)
		fx(h, "nova", sk.fx, r1(h.x), r1(h.z), r1(c.r), c.dt or sk.dt or "phys", i)
		if Combat.circle(h.space, 1, h.x, h.z, c.r, h, packet(c, a.mult)) > 0 and i == 1 then Skills.practice(h, sk) end
	end
	wave(1)
	for i = 2, sk.count or 1 do later(h, (i - 1) * (sk.every or 0.2), function() wave(i) end) end
	for i = 1, c.set.after or 0 do later(h, 0.7 * i, function() wave(1) end) end
end

DO.target = function(h, sk, c, a)
	local tx, tz = h.x, h.z
	if not sk.self then tx, tz = aimPoint(h, a.x, a.z, 62) end
	local sp = h.space
	local delay = sk.delay or 0
	local function strike(x: number, z: number, m: number)
		if sk.fx ~= "rain" then Relay.near(sp, x, z, { "fall", sk.fx, r1(x), r1(z), r1(c.r), delay }) end
		later(h, delay, function()
			Relay.near(sp, x, z, { "blast", sk.fx, r1(x), r1(z), r1(c.r), c.dt or sk.dt or "phys" })
			if Combat.circle(sp, 1, x, z, c.r, h, packet(c, a.mult * m)) > 0 then Skills.practice(h, sk) end
			if sk.leave then leave(h, c, x, z) end
		end)
	end
	local count = sk.count or 1
	if sk.fx == "rain" then Relay.near(sp, tx, tz, { "rain", sk.fx, r1(tx), r1(tz), r1(c.r), delay, count * (sk.every or 0.2) }) end
	for i = 1, count do
		local function go()
			local x, z = tx, tz
			if sk.self then x, z = h.x, h.z end
			if (sk.scatter or 0) > 0 then
				-- половина ударов ищет врага, остальные падают случайно
				local near = i % 2 == 0 and sp:near(x, z, sk.scatter, 2) or {}
				if #near > 0 then
					local t = near[random(#near)]
					x, z = t.x, t.z
				else
					local ang, d = random() * 6.283, sqrt(random()) * sk.scatter
					x, z = sp:cast(x, z, x + math.cos(ang) * d, z + math.sin(ang) * d)
				end
			end
			strike(x, z, 1)
		end
		if i == 1 then go() else later(h, (i - 1) * (sk.every or 0.2), go) end
	end
	if c.set.cascade then
		local fxn, fzn = fwd(a.yaw)
		for _, s in { -1, 1 } do
			local x, z = sp:cast(tx, tz, tx + fxn * s * c.r * 1.7, tz + fzn * s * c.r * 1.7)
			later(h, 0.12, function() strike(x, z, 1) end)
		end
	end
	for i = 1, c.set.after or 0 do later(h, 0.7 * i, function() strike(tx, tz, 1) end) end
end

DO.zone = function(h, sk, c, a)
	local x, z = h.x, h.z
	if not sk.self then x, z = aimPoint(h, a.x, a.z, 58) end
	local places = { { x, z } }
	if c.set.cascade then
		local fxn, fzn = fwd(a.yaw)
		for _, s in { -1, 1 } do
			local px, pz = h.space:cast(x, z, x + fxn * s * c.r * 1.6, z + fzn * s * c.r * 1.6)
			table.insert(places, { px, pz })
		end
	end
	for _, p in places do
		Combat.zone({ space = h.space, src = h, team = 1, x = p[1], z = p[2], r = c.r, dur = c.dur, tick = sk.tick, first = 0.05, fx = sk.fx, dt = c.dt or sk.dt, pull = sk.pull, onTick = function(t)
			if c.sum > 0 then
				Combat.strike(h, t, packet(c, a.mult))
				Skills.practice(h, sk, 0.15)
			end
			if sk.blind then Combat.buff(t, "blind", 1.2) end
		end })
		if sk.allymods or sk.heal then
			Combat.zone({ space = h.space, src = h, team = 1, x = p[1], z = p[2], r = c.r, dur = c.dur, tick = 0.5, first = 0.05, quiet = true, ally = true, onTick = function(t)
				if t.kind ~= "player" then return end
				if sk.allymods then
					local mods = {}
					for i, m in sk.allymods do mods[i] = { m[1], floor((m[2] + m[3] * (c.lvl - 1)) * 10) / 10 } end
					local old = t.buffs["sk_" .. sk.id]
					Combat.buff(t, "sk_" .. sk.id, 0.9, { mods = old and old.mods or mods, aura = true })
				end
				if sk.heal then Combat.heal(t, t.maxHp * sk.heal / 100 * h.sheet.heal) end
			end })
		end
	end
end

DO.chain = function(h, sk, c, a)
	-- первая цель — ближайшая к прицелу в пределах дальности
	local best, bd = nil, 16
	local x, z = aimPoint(h, a.x, a.z, c.range)
	for _, t in h.space:near(x, z, 16, 2) do
		if not t.untargetable then
			local d = sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2) - t.radius
			if d < bd and h.space:los(h.x, h.z, t.x, t.z) then best, bd = t, d end
		end
	end
	if not best then
		bd = c.range
		for _, t in h.space:near(h.x, h.z, c.range, 2) do
			local d = sqrt((t.x - h.x) ^ 2 + (t.z - h.z) ^ 2)
			local diff = math.abs((yawTo(h.x, h.z, t.x, t.z) - a.yaw + math.pi) % 6.2832 - math.pi)
			if not t.untargetable and diff < 0.7 and d < bd and h.space:los(h.x, h.z, t.x, t.z) then best, bd = t, d end
		end
	end
	if best then
		Combat.chainHit(h, h.x, h.z, best, c.n, sk.hop or 20, packet(c, a.mult), sk.dt or "light", 0.92)
		Skills.practice(h, sk)
	else Relay.near(h.space, h.x, h.z, { "chain", sk.dt or "light", { r1(h.x), r1(h.z), r1(x), r1(z) } }) end
end

DO.dash = function(h, sk, c, a)
	local dist = sk.dist
	local yaw = a.yaw
	local fxn, fzn = fwd(yaw)
	local x2, z2 = h.space:cast(h.x, h.z, h.x + fxn * dist, h.z + fzn * dist, false)
	Hero.allow(h, math.abs(dist) + 10)
	local x1, z1 = h.x, h.z
	fx(h, "dash", h.player.UserId, sk.fx, r1(x1), r1(z1), r1(x2), r1(z2), r1(c.cast))
	h.iframe = Clock.now + c.cast * 0.6
	local len = sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
	local dyaw = if dist < 0 then yaw + math.pi else yaw
	if dist < 0 then
		-- отскок: удар на месте старта
		if Combat.circle(h.space, 1, x1, z1, c.r, h, packet(c, a.mult)) > 0 then Skills.practice(h, sk) end
	else
		later(h, c.cast * 0.35, function()
			if Combat.line(h.space, 1, x1, z1, dyaw, len, c.r * 2, h, packet(c, a.mult), function(t) if sk.stun then Combat.pull(t, x1, z1, -5) end end) > 0 then Skills.practice(h, sk) end
		end)
	end
end

DO.leap = function(h, sk, c, a)
	local dx, dz = a.x - h.x, a.z - h.z
	local d = sqrt(dx * dx + dz * dz)
	local dist = min(sk.dist, max(6, d))
	local fxn, fzn = fwd(a.yaw)
	local x2, z2 = h.space:cast(h.x, h.z, h.x + fxn * dist, h.z + fzn * dist)
	if h.space:cell(x2, z2) ~= 1 then
		local fx2, fz2 = h.space:free(x2, z2, 16)
		if fx2 then x2, z2 = fx2, fz2 else x2, z2 = h.x, h.z end
	end
	Hero.allow(h, dist + 14)
	h.iframe = Clock.now + c.cast * 0.75
	fx(h, "leap", h.player.UserId, r1(h.x), r1(h.z), r1(x2), r1(z2), r1(c.cast * 100) / 100)
	later(h, c.cast * 0.8, function()
		Relay.near(h.space, x2, z2, { "blast", sk.fx, r1(x2), r1(z2), r1(c.r), "phys" })
		if Combat.circle(h.space, 1, x2, z2, c.r, h, packet(c, a.mult)) > 0 then Skills.practice(h, sk) end
	end)
end

DO.blink = function(h, sk, c, a)
	local x, z
	if sk.behind then
		local best, bd = nil, 18
		local ax, az = aimPoint(h, a.x, a.z, sk.dist)
		for _, t in h.space:near(ax, az, 18, 2) do
			local d = sqrt((t.x - ax) ^ 2 + (t.z - az) ^ 2)
			if d < bd and not t.untargetable then best, bd = t, d end
		end
		if best then
			local bx, bz = fwd((best.yaw or 0) + math.pi)
			x, z = h.space:cast(best.x, best.z, best.x + bx * (best.radius + 3), best.z + bz * (best.radius + 3), false)
			h.yaw = yawTo(x, z, best.x, best.z)
			later(h, 0.08, function()
				if Combat.circle(h.space, 1, best.x, best.z, sk.r or 5, h, packet(c, a.mult)) > 0 then Skills.practice(h, sk) end
			end)
		end
	end
	if not x then x, z = aimPoint(h, a.x, a.z, sk.dist) end
	if h.space:cell(x, z) ~= 1 then
		x, z = h.space:free(x, z, 14)
		if not x then return end
	end
	fx(h, "blink", h.player.UserId, sk.fx, r1(h.x), r1(h.z), r1(x), r1(z))
	h.iframe = Clock.now + 0.25
	Hero.place(h, x, z, h.yaw)
	if sk.buff then Combat.buff(h, sk.buff, 4) end
end

DO.buff = function(h, sk, c)
	local id = "sk_" .. sk.id
	if sk.aura then
		if h.auras[sk.id] then
			h.auras[sk.id] = nil
			Combat.unbuff(h, id)
		else
			h.auras[sk.id] = true
			Skills.auraTick(h)
		end
		h.buffDirty = true
		fx(h, "buff", h.player.UserId, sk.fx, sk.id)
		return
	end
	local list = if sk.party then Svc.Party.allies(h, sk.party) else { h }
	for _, t in list do Combat.buff(t, id, c.dur, { mods = c.mods, skill = sk.id }) end
	fx(h, "buff", h.player.UserId, sk.fx, sk.id, r1(sk.r or 0))
	if sk.r then
		for _, t in h.space:near(h.x, h.z, sk.r * c.area, 2) do
			Mobs.taunt(t, h)
			if sk.stun and random() * 100 < sk.stun then Combat.control(t, "stun", 1, h) end
		end
	end
	Skills.practice(h, sk)
end

DO.summon = function(h, sk, c)
	for _ = 1, c.n do
		local ang = random() * 6.283
		local x, z = h.space:free(h.x + math.cos(ang) * 5, h.z + math.sin(ang) * 5, 14)
		if x then
			local d = Data.monsters[sk.mob]
			Mobs.summon(h, sk.mob, x, z, {
				max = c.max, group = sk.id, power = c.sum, skill = sk.id, dur = if sk.dur and sk.dur > 0 then c.dur else nil,
				life = 0.45, dt = sk.dt, spd = 1 + (h.sheet.add.minion_spd or 0) / 100,
			})
			Relay.near(h.space, x, z, { "blast", sk.fx, r1(x), r1(z), 4 * (d.size or 1), sk.dt })
		end
	end
	Skills.practice(h, sk)
end

--- Устройства героя: тотемы, ловушки, вращающиеся клинки.
local gadgets = {}
Skills.gadgets = gadgets
local gid = 0
local function gadget(h, kind: string, sk, cap: number, g)
	gid = gid % 60000 + 1
	g.gid, g.h, g.kind, g.sk, g.space, g.nextT = gid, h, kind, sk, h.space, g.nextT or Clock.now
	local mine = {}
	for _, o in gadgets do if o.h == h and o.sk == sk then table.insert(mine, o) end end
	if #mine >= cap then
		table.sort(mine, function(p, q) return p.born < q.born end)
		for i = 1, #mine - cap + 1 do Skills.dropGadget(mine[i]) end
	end
	g.born = Clock.now
	table.insert(gadgets, g)
	Relay.near(g.space, g.x, g.z, { "gadget", g.gid, sk.fx, r1(g.x), r1(g.z), r1(g.ends - Clock.now), h.player.UserId, r1(g.r or 0), g.n })
	return g
end
function Skills.dropGadget(g, fired: boolean?)
	local i = table.find(gadgets, g)
	if i then
		table.remove(gadgets, i)
		if not g.space.gone then Relay.near(g.space, g.x, g.z, { "gend", g.gid, fired }) end
	end
end
DO.totem = function(h, sk, c, a)
	local x, z = aimPoint(h, a.x, a.z, 26)
	x, z = h.space:free(x, z, 10)
	if not x then return end
	gadget(h, "totem", sk, c.max, { x = x, z = z, c = c, mult = a.mult, ends = Clock.now + c.dur })
	Skills.practice(h, sk)
end
DO.trap = function(h, sk, c, a)
	for i = 1, 1 + (c.set.traps or 0) do
		local x, z = aimPoint(h, a.x + (if i > 1 then random() * 14 - 7 else 0), a.z + (if i > 1 then random() * 14 - 7 else 0), 30)
		gadget(h, "trap", sk, c.max + (c.set.traps or 0) * 3, { x = x, z = z, c = c, mult = a.mult, ends = Clock.now + 20, nextT = Clock.now + sk.arm, r = c.r })
	end
end
DO.orbit = function(h, sk, c, a)
	gadget(h, "orbit", sk, 1, { x = h.x, z = h.z, c = c, mult = a.mult * (0.4 + c.n * 0.2), ends = Clock.now + c.dur, r = c.r, n = c.n })
end
local function stepGadgets()
	local now = Clock.now
	for i = #gadgets, 1, -1 do
		local g = gadgets[i]
		if not g then continue end
		local h, sk = g.h, g.sk
		if now > g.ends or not valid(h, g.space) then
			Skills.dropGadget(g)
			continue
		end
		if now < g.nextT then continue end
		if g.kind == "totem" then
			local s = sk.shot
			local best, bd = nil, s.range
			for _, t in g.space:near(g.x, g.z, s.range, 2) do
				if not t.untargetable then
					local d = sqrt((t.x - g.x) ^ 2 + (t.z - g.z) ^ 2)
					if d < bd and g.space:los(g.x, g.z, t.x, t.z) then best, bd = t, d end
				end
			end
			if best then
				g.nextT = now + sk.rate / max(0.4, g.c.rate / (1 / (sk.cast or 0.6)))
				local d = max(0.1, bd)
				local c = g.c
				Combat.shoot({
					space = g.space, src = h, team = 1, x = g.x, z = g.z, y = g.space:height(g.x, g.z), dx = (best.x - g.x) / d, dz = (best.z - g.z) / d, speed = s.speed, range = s.range, r = s.r, pierce = (s.pierce or 0) + (c.pierce or 0), fx = s.fx, dt = c.dt or sk.dt,
					boom = s.boom, onHit = function(t) Combat.strike(h, t, packet(c, g.mult, { proj = true })) end,
					onEnd = function(x, z) if s.boom then
						Relay.near(g.space, x, z, { "blast", s.fx, r1(x), r1(z), s.boom, c.dt or sk.dt })
						Combat.circle(g.space, 1, x, z, s.boom, h, packet(c, g.mult * 0.6))
					end end,
				})
				Relay.near(g.space, g.x, g.z, { "gshot", g.gid, r1(best.x), r1(best.z) })
			else g.nextT = now + 0.2 end
		elseif g.kind == "trap" then
			local near = g.space:near(g.x, g.z, 4.5, 2)
			if #near > 0 then
				Skills.dropGadget(g, true)
				Relay.near(g.space, g.x, g.z, { "blast", sk.fx, r1(g.x), r1(g.z), r1(g.c.r), sk.dt or "phys" })
				Combat.circle(g.space, 1, g.x, g.z, g.c.r, h, packet(g.c, g.mult))
				Skills.practice(h, sk)
				if sk.root then for _, t in g.space:near(g.x, g.z, g.c.r, 2) do if not t.boss then Combat.buff(t, "root", sk.root) end end end
				if sk.leave then leave(h, g.c, g.x, g.z) end
			end
		elseif g.kind == "orbit" then
			g.x, g.z = h.x, h.z
			g.nextT = now + sk.tick
			if Combat.circle(g.space, 1, h.x, h.z, g.r, h, packet(g.c, g.mult)) > 0 then Skills.practice(h, sk, 0.2) end
		end
	end
end
Skills.stepGadgets = stepGadgets

DO.curse = function(h, sk, c, a)
	local x, z = aimPoint(h, a.x, a.z, 58)
	Relay.near(h.space, x, z, { "nova", sk.fx, r1(x), r1(z), r1(c.r), "void" })
	local n = 0
	for _, t in h.space:near(x, z, c.r, 2) do
		if not t.untargetable then
			n += 1
			if sk.dot then
				local dps = c.sum * a.mult / (sk.tick or 0.5) * 0.5 * c.dotInc * c.dotMore
				Combat.dot(t, "drain", dps, c.dur, h, sk.id)
				t.drainHeal = sk.healpct
			else Combat.buff(t, sk.debuff, c.dur, { v = c.power or 10, src = h }) end
			Mobs.alert(t, h)
		end
	end
	if n > 0 then Skills.practice(h, sk) end
end

DO.heal = function(h, sk, c)
	for _, t in Svc.Party.allies(h, c.r) do
		if c.pct then Combat.heal(t, t.maxHp * c.pct / 100, true) end
		if c.barrierPct then Combat.addBarrier(t, t.maxHp * c.barrierPct / 100) end
		Relay.near(h.space, t.x, t.z, { "buff", t.player.UserId, sk.fx, sk.id })
	end
	for _, m in h.minions do Combat.heal(m, m.maxHp * (c.pct or 0) / 100) end
	fx(h, "nova", sk.fx, r1(h.x), r1(h.z), r1(c.r), "heal")
	Skills.practice(h, sk)
end

DO.flicker = function(h, sk, c, a)
	local sp = h.space
	Combat.buff(h, "iframe", sk.count * sk.every + 0.3)
	local lastT = nil
	for i = 1, sk.count do
		Clock.after((i - 1) * sk.every, function()
			if not valid(h, sp) then return end
			local list = {}
			for _, t in sp:near(h.x, h.z, c.r, 2) do if not t.untargetable then table.insert(list, t) end end
			if #list == 0 then return end
			local t = list[random(#list)]
			if t == lastT and #list > 1 then t = list[random(#list)] end
			lastT = t
			Hero.allow(h, sqrt((t.x - h.x) ^ 2 + (t.z - h.z) ^ 2) + 10)
			Relay.near(sp, t.x, t.z, { "flick", h.player.UserId, r1(t.x), r1(t.z), t.id })
			Combat.strike(h, t, packet(c, a.mult))
			if i == 1 then Skills.practice(h, sk) end
		end)
	end
end

---------------------------------------------------------------- поддерживаемые навыки (луч, вихрь)
local function stopChannel(h)
	local ch = h.channel
	if not ch then return end
	h.channel = nil
	h.busy = Clock.now + 0.1
	fx(h, "chend", h.player.UserId)
end
Skills.stopChannel = stopChannel
local function stepChannels()
	local now = Clock.now
	for _, h in Hero.of do
		local ch = h.channel
		if ch then
			if not valid(h, ch.space) or now - ch.beat > 1.2 then
				stopChannel(h)
				continue
			end
			if now >= ch.nextT then
				local sk = ch.sk
				local c = Hero.calc(h, sk.id)
				local sp = 1 + (c.rate * (sk.cast or 0.2) - 1) * 0.5
				ch.nextT = now + (sk.tick or 0.25) / max(0.5, sp)
				ch.n += 1
				if ch.n % 2 == 1 then
					if not Skills.pay(h, c, true) then
						stopChannel(h)
						continue
					end
				end
				local n
				if sk.type == "beam" then
					local len = sk.len * c.area
					local x2, z2 = h.space:cast(h.x, h.z, h.x - math.sin(ch.yaw) * len, h.z - math.cos(ch.yaw) * len)
					len = sqrt((x2 - h.x) ^ 2 + (z2 - h.z) ^ 2)
					n = Combat.line(h.space, 1, h.x, h.z, ch.yaw, len, sk.width * c.area, h, packet(c))
					if ch.n % 2 == 0 then fx(h, "beam", h.player.UserId, r1(ch.yaw * 10) / 10, r1(len)) end
				else n = Combat.circle(h.space, 1, h.x, h.z, c.r, h, packet(c)) end
				if n > 0 then Skills.practice(h, sk, 0.25) end
			end
		end
	end
end

---------------------------------------------------------------- расход и запуск
function Skills.pay(h, c, channel: boolean?): boolean
	local cost = c.mana
	if cost <= 0 then return true end
	if h.sheet.flags.ks_blood then
		if h.hp <= cost + 1 then return false end
		h.hp -= cost
	else
		if h.mp < cost then return false end
		h.mp -= cost
	end
	Hero.vitals(h)
	return true
end
--- Опыт навыка: растёт, когда навык попадает.
function Skills.practice(h, sk, k: number?)
	if sk.hid then return end
	local now = Clock.now
	h.pracT = h.pracT or {}
	local id = sk.id
	if (h.pracT[id] or 0) > now - 0.3 then return end
	h.pracT[id] = now
	Svc.Grow.skillXp(h, id, (k or 1) * (1 + (sk.cd or 0) * 0.35))
end

local function perform(h, sk, c, a)
	local fn = DO[sk.type]
	if fn then fn(h, sk, c, a) end
end

--- Попытка применить навык. Возвращает true или ключ ошибки.
function Skills.cast(h, slot: number, x: number, z: number): (boolean, string?)
	local now = Clock.now
	if h.dead or not h.space then return false, "err_dead" end
	if Combat.has(h, "stun") or Combat.has(h, "freeze") then return false end
	local char = h.char
	local id = if slot == 0 then SkillCalc.basicFor(h.sheet) else char.bar[tostring(slot)]
	local sk = id and Data.skills[id]
	if not sk then return false end
	if slot > 0 and not char.skills[id] then return false, "err_unlearned" end
	if (h.busy or 0) > now + 0.13 then return false end
	if h.channel and h.channel.sk == sk then return true end
	local ok, why = SkillCalc.usable(h.sheet, sk)
	if not ok then return false, why end
	local c = Hero.calc(h, id)
	if (h.cds[id] or 0) > now + 0.12 then return false, "err_cd" end
	if not Skills.pay(h, c) then return false, "err_mana" end
	stopChannel(h) -- луч гаснет, только когда новый приём правда начался
	h.combatCast, h.castT = now, now
	local dx, dz = x - h.x, z - h.z
	local yaw = if dx * dx + dz * dz > 0.3 then math.atan2(-dx, -dz) else h.yaw
	local a = { x = x, z = z, yaw = yaw, mult = 1 }

	if sk.type == "beam" or sk.type == "spin" then
		h.channel = { sk = sk, yaw = yaw, nextT = now + 0.12, beat = now, space = h.space, n = 1 }
		Relay.near(h.space, h.x, h.z, { "chan", h.player.UserId, id, r1(yaw * 10) / 10, r1(c.r or 0) }, h)
		return true
	end

	h.busy = now + c.cast
	local flag = Combat.proc(h, "cast", nil, 0, { tags = sk.tag })
	if c.cd > 0 and flag ~= "nocd" then
		h.cds[id] = now + c.cd
		Relay.to(h, { "cd", id, floor((now + c.cd) * 100) / 100, floor(c.cd * 100) / 100 })
	elseif flag == "nocd" then Relay.to(h, { "cd", id, 0, 0 }) end
	Relay.near(h.space, h.x, h.z, { "cast", h.player.UserId, id, floor(c.cast * 100) / 100, r1(x), r1(z) }, h)
	if c.set.oncast then Combat.buff(h, c.set.oncast, 4) end
	if sk.grant then Combat.buff(h, sk.grant[1], sk.grant[2]) end
	if sk.healall then for _, t in Svc.Party.allies(h, 60) do Combat.heal(t, t.maxHp * sk.healall / 100, true) end end

	local wind = if sk.type == "dash" or sk.type == "leap" or sk.type == "blink" then 0 elseif sk.type == "buff" or sk.type == "flicker" then min(0.1, c.cast * 0.3) else c.cast * 0.42
	local sp = h.space
	local function go()
		if not valid(h, sp) then return end
		perform(h, sk, c, a)
		local reps = (c.set.echo or 0) + (if flag == "echo" then 1 else 0)
		if sk.aura or sk.type == "dash" or sk.type == "leap" or sk.type == "blink" then reps = 0 end
		for i = 1, reps do
			later(h, 0.22 * i, function() perform(h, sk, c, a) end)
		end
	end
	if wind <= 0.02 then go() else Clock.after(wind, go) end
	return true
end

--- Рывок-уклонение (LeftShift).
function Skills.dodge(h, dx: number, dz: number)
	local now = Clock.now
	if h.dead or not h.space then return false end
	if (h.dodgeT or 0) > now + 0.1 then
		-- у клиента часы ушли вперёд: напомним, сколько осталось
		Relay.to(h, { "cd", "dodge", floor(h.dodgeT * 100) / 100, floor(h.sheet.dodgeCd * 100) / 100 })
		return false
	end
	if Combat.has(h, "freeze") or Combat.has(h, "stun") or Combat.has(h, "root") then
		Relay.to(h, { "nocast", "dodge", "err_stun" })
		return false
	end
	h.dodgeT = now + h.sheet.dodgeCd
	stopChannel(h)
	h.busy = now + 0.12
	h.iframe = now + Data.Balance.DODGE_IFRAME
	Hero.allow(h, 34)
	Relay.near(h.space, h.x, h.z, { "dodge", h.player.UserId, r1(dx * 10) / 10, r1(dz * 10) / 10 }, h)
	Relay.to(h, { "cd", "dodge", floor(h.dodgeT * 100) / 100, floor(h.sheet.dodgeCd * 100) / 100 })
	Combat.proc(h, "dodge", nil, 0)
	Svc.Progress.add(h.player, "dodges", 1)
	return true
end

function Skills.resetRandom(h)
	local now = Clock.now
	local l = {}
	for id, t in h.cds do if t > now + 0.3 then table.insert(l, id) end end
	if #l == 0 then return end
	local id = l[random(#l)]
	h.cds[id] = nil
	Relay.to(h, { "cd", id, 0, 0 })
end
function Skills.interrupt(h) stopChannel(h) end
function Skills.stopAll(h)
	stopChannel(h)
	for i = #gadgets, 1, -1 do if gadgets[i] and gadgets[i].h == h then Skills.dropGadget(gadgets[i]) end end
end
--- Ответ на полученный урон (ледяная броня).
function Skills.hurt(h, src, _total)
	if src and src.kind == "mob" and not src.dead then
		local b = h.buffs.sk_ice_armor
		if b and b.t > Clock.now then Combat.buff(src, "chill", 3) end
	end
end

--- Ауры: обновляются раз в секунду всем союзникам рядом.
function Skills.auraTick(h)
	if next(h.auras) == nil or h.dead or not h.space then return end
	for id in h.auras do
		local sk = Data.skills[id]
		if not h.char.skills[id] then
			h.auras[id] = nil
			h.buffDirty = true
			continue
		end
		local c = Hero.calc(h, id)
		h.auraMods = h.auraMods or {}
		local key = c.lvl .. ":" .. (c.mods[1] and c.mods[1][2] or 0)
		local m = h.auraMods[id]
		if not m or m.key ~= key then
			m = { key = key, mods = c.mods }
			h.auraMods[id] = m
		end
		for _, t in Svc.Party.allies(h, sk.party or 60) do
			local cur = t.buffs["sk_" .. id]
			-- чужая, более сильная аура не перебивается
			if not (cur and cur.t > Clock.now and cur.src ~= h and cur.mods and cur.mods[1][2] > m.mods[1][2]) then
				Combat.buff(t, "sk_" .. id, 2.4, { mods = m.mods, aura = true, src = h, skill = id })
			end
		end
	end
end

function Skills.init()
	Clock, Combat, Relay, Hero, Mobs = Svc.Clock, Svc.Combat, Svc.Relay, Svc.Hero, Svc.Mobs
	Net.on("Cast", { "int", "number", "number" }, 14, function(player, slot, x, z)
		local h = Hero.of[player]
		if not h or not h.space or slot < 0 or slot > 6 then return end
		local ok, why = Skills.cast(h, slot, x, z)
		if not ok then Relay.to(h, { "nocast", slot, why }) end
	end)
	Net.on("Aim", { "number", "number" }, 15, function(player, x, z)
		local h = Hero.of[player]
		if h and h.channel then
			local dx, dz = x - h.x, z - h.z
			if dx * dx + dz * dz > 0.3 then h.channel.yaw = math.atan2(-dx, -dz) end
			h.channel.beat = Clock.now
		end
	end)
	Net.on("Release", {}, 10, function(player)
		local h = Hero.of[player]
		if h then stopChannel(h) end
	end)
	Net.on("Dodge", { "number", "number" }, 3, function(player, dx, dz)
		local h = Hero.of[player]
		if not h then return end
		local l = sqrt(dx * dx + dz * dz)
		if l < 0.1 then dx, dz = fwd(h.yaw) else dx, dz = dx / l, dz / l end
		Skills.dodge(h, dx, dz)
	end)
end
function Skills.start()
	Clock.every(0.05, function()
		stepGadgets()
		stepChannels()
	end)
	Clock.every(1, function()
		for _, h in Hero.of do Skills.auraTick(h) end
	end)
end
return Skills
