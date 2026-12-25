--!nonstrict
--[[ Земля под ногами: зоны (zone/zend) и предупреждения врагов (tele).
	Zone.open(id, вид, x, z, r, сек, стихия, за кем, свой) · Zone.close(id) — раньше срока
	Zone.warn(форма c r l k, x, z, a, b, yaw, сек, стихия, id врага) — заполнение доходит до края ровно к удару · Zone.calm(id) — приём сорван
	Zone.marked(x, z) — есть ли там предупреждение ]]
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local Kit = require(Ctl.Shared.Models.Kit)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos, min, max, floor, clamp, random = math.pi, math.sin, math.cos, math.min, math.max, math.floor, math.clamp, math.random
local rnd, out, NEON, SMOOTH, GLASS = S.rnd, S.out, S.NEON, S.SMOOTH, S.GLASS
local EL = F.EL
local Z = { list = {}, marks = {} }

---------------------------------------------------------------- зоны
-- каждая: fn(e, p, r, c, at) → step(p, dt)?; at — положение на земле, лежащее по склону
local KIND = {}
local function field(e, p: Vector3, r: number, kinds) -- потоки частиц по всей площади
	local nodes = {}
	for name, o in kinds do
		local h = o.h or 0.4
		o.at, o.vol = V(p.X, p.Y + h / 2 + (o.y or 0), p.Z), V(r * (o.k or 1.5), h, r * (o.k or 1.5))
		table.insert(nodes, { e:stream(name, o), h / 2 + (o.y or 0) })
	end
	return function(q: Vector3) for _, n in nodes do n[1].at.CFrame = CF(q.X, q.Y + n[2], q.Z) end end
end
local function pool(e, base: CFrame, r: number, c, tr: number) -- подсветка земли под зоной
	local n = e:stream("spot", { at = base, rate = 2.4, s = r * 2.5, c = c, life = 2 })
	return n
end
local function tongues(e, p: Vector3, r: number, n: number, h: number, cs) -- неоновые языки пламени, пляшущие на месте
	local list = {}
	for i = 1, S.many(n, 4) do
		local f, k = F.fwd(i * 2.4 + rnd(-0.3, 0.3)), math.sqrt((i - 0.5) / n) * r * 0.86
		list[i] = { e:mesh("Candle_Flame_01", cs[i % #cs + 1]), F.at(p.X + f.X * k, p.Z + f.Z * k), rnd(0.6, 1.25), rnd(0, 6) }
	end
	return function()
		for i, q in list do
			local w = e.t * 9 + q[4]
			local s = h * q[3] * (0.72 + 0.28 * sin(w * 1.7) * sin(w * 0.9 + i)) * e.a
			q[1].Size = V(s * 0.42, max(0.05, s), s * 0.42)
			q[1].CFrame = CF(q[2] + V(0, s * 0.45, 0)) * A(0.12 * sin(w), w * 0.4, 0.12 * cos(w * 1.1))
		end
	end
end
function KIND.fire(e, p, r, c)
	field(e, p, r, { flame = { rate = 16 + r * 3.4, s = 2.6 + r * 0.12, v = 1.1, c = "fff3a8>ff8a1a>b82006" }, ember = { rate = 8 + r, c = "ffe08a>ff5a14" }, smoke = { rate = 3, s = 4, y = 2 } })
	F.burst("scorch", F.lay(p.X, p.Z, 0.12, r * 0.5), 1, { s = r * 2.3, life = max(0.6, e.life / 2.4 + 0.3) })
	return tongues(e, p, r, 7 + r * 0.7, 2.6 + r * 0.1, { "ffd65a", "ff8a24", "ff5414" })
end
KIND.firezone = KIND.fire
function KIND.cold(e, p, r, c)
	field(e, p, r, { mist = { rate = 6 + r, s = 5 + r * 0.16, v = 0.6 }, snow = { rate = 10 + r * 2, s = 1.6, h = 5 } })
	S.crown(p.X, p.Z, r * 0.86, 8 + r * 0.5, 1.9, { mesh = { "Gem_04", "Gem_05" }, c = { "d8f4ff", "9adcff" }, mat = GLASS, w = 0.34, tr = 0.12, hold = max(0.3, e.life - 0.6), lean = 0.6 })
end
function KIND.light(e, p, r, c)
	field(e, p, r, { spark = { rate = 16 + r, c = "ffffff>ffd83a", v = 0.5 }, mote = { rate = 8, c = "ffffff>ffe25a" } })
	local t = 0
	return function(q, dt)
		t -= dt
		if t <= 0 then
			t = rnd(0.07, 0.16) / F.q
			local a, b = F.fwd(rnd(0, 6.3)) * r * random(), F.fwd(rnd(0, 6.3)) * r * rnd(0.4, 1)
			S.bolt(F.at(q.X + a.X, q.Z + a.Z, rnd(0.2, 3)), F.at(q.X + b.X, q.Z + b.Z, 0.3), { c = "ffe25a", w = 0.14, amp = 1.2, step = 2, life = 0.13 })
		end
	end
end
function KIND.void(e, p, r, c)
	field(e, p, r, { wisp = { rate = 12 + r, s = 3.4, v = 0.7, acc = V(0, 3, 0) }, spark = { rate = 8, c = "f6d8ff>8a2aff", v = 0.35 } })
	F.burst("scorch", F.lay(p.X, p.Z, 0.12, r * 0.5), 1, { s = r * 2.3, c = "12041e", life = max(0.6, e.life / 2.4 + 0.3) })
end
function KIND.phys(e, p, r, c) field(e, p, r, { dust = { rate = 14 + r, s = 3.6, v = 0.6 } }) end
function KIND.poisoncloud(e, p, r, c)
	field(e, p, r, { wisp = { rate = 14 + r * 1.6, s = 5.4 + r * 0.14, v = 0.6, h = 3, c = "b8f060>4aa020>1e4a10", life = 1.5 }, mist = { rate = 5 + r * 0.6, s = 6.5, h = 3, c = "a8e060>4a8a2a" }, mote = { rate = 9, c = "e8ffa0>8aea4a" } })
	local bub, base = {}, F.lay(p.X, p.Z, 0.1, r * 0.5)
	for i = 1, S.many(9, 4) do bub[i] = { e:part("Ball", if i % 2 == 0 then "c8ff6a" else "6ac030", NEON, 0.25), rnd(0, 1), 1 } end
	return function(_, dt)
		for _, b in bub do -- пузыри вздуваются и лопаются
			b[2] += dt * rnd(0.8, 1.6)
			if b[2] >= 1 or not b[4] then
				b[2] = b[2] % 1
				local f = F.fwd(rnd(0, 6.3)) * r * 0.85 * math.sqrt(random())
				if b[4] then F.burst("drop", b[4] + V(0, 0.5, 0), 2, { s = 0.9, v = 0.5, c = "c8ff6a>4aa020" }) end
				b[4], b[3] = base * V(f.X, 0, f.Z), rnd(0.6, 1.5)
			end
			b[1].Size, b[1].CFrame = V(1, 1, 1) * max(0.05, b[3] * out(b[2]) * e.a), CF(b[4])
		end
	end
end
KIND.acid = KIND.poisoncloud
function KIND.smoke(e, p, r, c)
	field(e, p, r, { smoke = { rate = 16 + r * 1.8, s = 7.5 + r * 0.2, v = 0.7, h = 4, c = "a8a0b0>5a5464", life = 1.7, acc = V(0, 1.2, 0) }, mist = { rate = 6, s = 8, h = 3, c = "c8c0d0>7a7288" } })
	F.burst("smoke", V(p.X, p.Y + 1.6, p.Z), 14, { s = 6, v = 4, c = "c8c0d0>5a5464", spread = 90 })
end
function KIND.blizzard(e, p, r, c)
	field(e, p, r, { snow = { rate = 40 + r * 3, s = 1.7, h = 10, y = 1, acc = V(0, -10, 0), life = 1.2 }, mist = { rate = 12 + r, s = 7, h = 5, v = 1.4 } })
	local base = F.lay(p.X, p.Z, 0, r * 0.5)
	local wind = {}
	for i = 1, S.many(4, 2) do wind[i] = { e:trail("ffffff>9adcff", 0.42, p, p, { face = true, tr = { 0.2, 0.6, 1 }, bright = 1.3 }), i * 1.57, rnd(0.45, 0.98), rnd(1.5, 7), rnd(4.4, 6.4) } end
	local shard, t = {}, 0
	for i = 1, S.many(8, 4) do shard[i] = { e:mesh("Jewel_05", if i % 2 == 0 then "e8faff" else "9adcff", if i % 2 == 0 then NEON else GLASS), rnd(0, 1) } end
	return function(_, dt)
		for _, w in wind do
			w[2] += dt * w[5]
			local x = base * V(sin(w[2]) * r * w[3], w[4] + sin(w[2] * 0.7), cos(w[2]) * r * w[3])
			w[1].a0.CFrame, w[1].a1.CFrame = CF(x), CF(x + V(0, 0.7, 0))
		end
		for _, s in shard do -- ледышки бьют в землю
			s[2] += dt * 2.6
			if s[2] >= 1 or not s[3] then
				if s[3] then
					F.burst("snow", s[3], 4, { s = 1.3, v = 0.8 })
					F.burst("ring", F.lay(s[3].X, s[3].Z, 0.2), 1, { s = 7, c = "bfeaff" })
				end
				s[2] = s[2] % 1
				local f = F.fwd(rnd(0, 6.3)) * r * 0.92 * math.sqrt(random())
				s[3] = F.at(p.X + f.X, p.Z + f.Z)
			end
			local h = 26 * (1 - s[2])
			s[1].Size, s[1].CFrame, s[1].Transparency = V(0.5, 2.6, 0.5), CF(s[3] + V(h * 0.22, h + 1, 0)) * A(0, 0, -0.21), 1 - e.a
		end
	end
end
function KIND.rift(e, p, r, c)
	local base = F.lay(p.X, p.Z, 0.16, r * 0.5)
	local hole = S.disc(e, base, "050009", 0.1, SMOOTH)
	local rim, rim2 = S.hoop(e, base, 24, "b46aff"), S.hoop(e, base, 16, "f0c8ff")
	field(e, p, r, { wisp = { rate = 12 + r * 0.7, s = 3.6, v = 0.6, acc = V(0, 4, 0) } })
	local pull = e:stream("suck", { at = CF(p + V(0, 2.5, 0)), vol = V(r * 1.9, 4, r * 1.9), rate = 34, v = r * 2, s = 1.6 })
	local arms = {}
	for i = 1, S.many(5, 3) do arms[i] = { e:trail("e0a0ff>7a2af0>1c0638", 0.5, p, p, { tr = { 0, 0.4, 1 }, bright = 1.5 }), i * 1.256 } end
	local lamp = e:light(p + V(0, 4, 0), "9a40ff", r * 2, 2.2)
	local t = 0
	return function(q, dt)
		local k = r * e.a
		hole.set(max(0.1, k * 0.62 + 0.3 * sin(e.t * 5)), 0, base)
		rim.set(max(0.1, k * 0.64), 0.5, 0.3, 0.05, base * A(0, e.t * 1.2, 0))
		rim2.set(max(0.1, k * 0.98), 0.14, 0.12, 0.45, base * A(0, -e.t * 0.6, 0))
		for i, a in arms do -- рукава вихря стекают к центру
			local s = (e.t * 0.75 + i * 0.2) % 1
			if s < (a[3] or 0) then a[1].trail:Clear() end
			a[3] = s
			local d = r * (1 - s) ^ 0.8
			local an = a[2] + e.t * 1.5 + s * 5.5
			local w = 0.4 + 1.1 * (1 - s)
			a[1].a0.CFrame, a[1].a1.CFrame = base * CF(sin(an) * d, 0.25, cos(an) * d), base * CF(sin(an) * (d + w), 0.25, cos(an) * (d + w))
		end
		lamp:set(nil, e.a * (0.8 + 0.2 * sin(e.t * 9)))
	end
end
function KIND.consecrate(e, p, r, c)
	local base = F.lay(p.X, p.Z, 0.2, r * 0.5)
	local a, b = S.hoop(e, base, 28, "ffe08a"), S.hoop(e, base, 18, "fff3c0")
	local star = {}
	for i = 1, 6 do star[i] = e:part("Block", "ffd668", NEON, 0.35) end
	local rays = S.rays(e, p.X, p.Z, r * 0.94, 12, 6.5, "fff3c0>ffc23a", 1.5)
	field(e, p, r, { mote = { rate = 18 + r, s = 1.6, c = "fff6c8>ffc23a" }, streak = { rate = 8, s = 1.5, c = "fffbe6>ffc84a" } })
	local lamp = e:light(p + V(0, 5, 0), "ffd668", r * 2, 1.7)
	return function()
		local k = r * (0.2 + 0.8 * out(min(1, e.t * 3)))
		a.set(k, 0.42, 0.14, 1 - 0.85 * e.a)
		b.set(k * 0.62, 0.22, 0.14, 1 - 0.7 * e.a, base * A(0, -e.t * 0.5, 0))
		for i, s in star do -- шестилучевая звезда внутри круга
			local tri = (i - 1) % 3
			local an = tri * 2.0944 + (if i > 3 then pi / 3 else 0) + e.t * 0.25
			s.Size, s.CFrame, s.Transparency = V(k * 1.7, 0.1, 0.26), base * A(0, an, 0) * CF(0, 0, k * 0.49), 1 - 0.6 * e.a
		end
		for i, q in rays do
			local w = q.w * e.a * (0.7 + 0.3 * sin(e.t * 3 + i * 1.3))
			q.beam.Width0, q.beam.Width1 = w, w * 1.6
		end
		lamp:set(nil, e.a)
	end
end
KIND.holy = KIND.consecrate
function KIND.lava(e, p, r, c)
	local base = F.lay(p.X, p.Z, 0.12, r * 0.5)
	local skin, hot = S.disc(e, base, "c83a0a", 0.12, NEON), S.disc(e, base * CF(0, 0.04, 0), "ffa02a", 0.12, NEON)
	local crust = {}
	for i = 1, S.many(9, 5) do
		crust[i] = { e:mesh(if i % 2 == 0 then "Rock_01" else "Rock_Small_01", "2a1812", SMOOTH), F.fwd(i * 2.4) * r * math.sqrt(i / 10) * 0.86, rnd(1.2, 2.6), rnd(0, 6) }
	end
	field(e, p, r, { flame = { rate = 12 + r * 1.4, s = 2.4, c = "fff3a8>ff8a1a>b82006" }, ember = { rate = 10 + r, c = "ffe08a>ff5a14", v = 1.2 }, smoke = { rate = 3, s = 4, y = 2 } })
	local lamp = e:light(p + V(0, 3, 0), "ff7a24", r * 2.4, 1.9)
	return function()
		local k = r * out(min(1, e.t * 4)) * (if e.a < 1 and e.t > 1 then e.a else 1)
		skin.set(max(0.05, k), 0)
		hot.set(max(0.05, k * (0.78 + 0.04 * sin(e.t * 3))), 0.1)
		for i, q in crust do
			q[1].Size = V(1, 0.34, 1) * q[3] * max(0.02, k / r)
			q[1].CFrame = base * CF(q[2].X * k / r, 0.06 + 0.08 * sin(e.t * 1.7 + i), q[2].Z * k / r) * A(0.06 * sin(e.t + i), q[4] + e.t * 0.12, 0)
		end
		lamp:set(nil, e.a * (0.85 + 0.15 * sin(e.t * 7)))
	end
end
local function whirl(e, p, r, cs, kinds, spin, h) -- водоворот или смерч: витки на земле и столб
	local base = F.lay(p.X, p.Z, 0.2, r * 0.5)
	local arms = {}
	for i = 1, S.many(7, 4) do arms[i] = { e:trail(cs[(i - 1) % #cs + 1], 0.4, p, p, { tr = { 0.05, 0.5, 1 }, bright = 1.2 }), i * 0.9, 0.2 + 0.8 * i / 7, rnd(0.7, 1.3) } end
	field(e, p, r, kinds)
	return function()
		for i, a in arms do
			local an = a[2] + e.t * spin * a[4] / (0.35 + a[3])
			local d, w = r * a[3] * e.a, 0.5 + r * 0.07
			local y = h * (1 - a[3]) * (0.5 + 0.5 * sin(e.t * 2 + i))
			a[1].a0.CFrame, a[1].a1.CFrame = base * CF(sin(an) * d, y, cos(an) * d), base * CF(sin(an) * max(0.1, d - w), y, cos(an) * max(0.1, d - w))
		end
	end
end
function KIND.whirlpool(e, p, r, c)
	local base = F.lay(p.X, p.Z, 0.1, r * 0.5)
	local d = S.disc(e, base, "1a5a80", 0.1, GLASS)
	local step = whirl(e, p, r, { "e8fbff", "7ac8e8", "3a8ab8" }, { mist = { rate = 8 + r * 0.5, s = 4, c = "d8f4ff" }, drop = { rate = 16, s = 1.4, c = "f0fcff>7ac8e0", v = 0.5 } }, 4.5, 0.4)
	local pull = e:stream("suck", { at = CF(p + V(0, 0.8, 0)), vol = V(r * 1.8, 0.6, r * 1.8), rate = 18, v = r * 1.8, s = 1.3, c = "f0fcff>7ac8e0" })
	return function()
		d.set(max(0.1, r * e.a), 0.35)
		step()
	end
end
function KIND.sand(e, p, r, c) return whirl(e, p, r, { "f0d8a0", "d0b070", "a88850" }, { dust = { rate = 24 + r, s = 5, v = 1, c = "e0c890", h = 4 }, spark = { rate = 8, c = "fff0c8>d0a860", v = 0.4 } }, 5.5, 7) end
-- краски каймы и подсветки
local TINT = { poisoncloud = "poison", acid = "poison", smoke = "arcane", firezone = "fire", blizzard = "cold", rift = "void", consecrate = "holy", lava = "fire", whirlpool = "cold", sand = "phys" }
Z.KIND = KIND

function Z.open(id, fx: string, x: number, z: number, r: number, sec: number, dt: string?, follow, mine: boolean?)
	if id and Z.list[id] then Z.close(id) end
	local make = KIND[fx] or KIND[dt or "phys"] or KIND.phys
	local tint = TINT[fx] or (if EL[fx] then fx else dt) or "phys"
	local c = EL[tint] or EL.phys
	local p = F.at(x, z)
	local e = F.new(sec, 0.3, min(0.5, sec * 0.3))
	if id then Z.list[id] = e end
	local n = clamp(floor(r * 1.7) + 8, 16, if F.low then 16 else 34)
	local rim
	local base = F.lay(x, z, 0.28, r * 0.6)
	-- кайма: своя — тонкая и спокойная, вражеская — красная, с чередованием
	if fx ~= "consecrate" and fx ~= "rift" or not mine then rim = S.hoop(e, base, n, if mine then c.a else "ff4a34") end
	local light = not (fx == "rift" or fx == "consecrate" or fx == "lava") and tint ~= "arcane" and e:light(p + V(0, 3.5, 0), c.a, r * 2, 1.3)
	pool(e, base * CF(0, -0.1, 0), r, c.b, 0.3)
	local step = make(e, p, r, c)
	F.cry("zone", if tint == "arcane" then "shadow" else tint, p)
	e:on(function(_, dt2)
		local q = p
		if follow then
			local t = Ctl.Entities and Ctl.Entities.get(follow)
			if t then q = V(t.x, t.y, t.z) end
		end
		if rim then
			local k = r * (0.3 + 0.7 * out(min(1, e.t * 3.5)))
			if mine then rim.set(k, 0.2, 0.1, 1 - 0.55 * e.a, base)
			else rim.set(k, 0.34, 0.14, 1 - e.a * (0.72 + 0.16 * sin(e.t * 6)), base) end
		end
		if light then light:set(nil, e.a * (0.85 + 0.15 * sin(e.t * 8))) end
		if step then step(q, dt2) end
	end)
	e.done = function() if id and Z.list[id] == e then Z.list[id] = nil end end
	return e
end
function Z.close(id)
	local e = Z.list[id]
	if e then
		Z.list[id] = nil
		e:stop(0.35)
	end
end

---------------------------------------------------------------- предупреждения врагов
local RED = Kit.hex("ff2f22")
local function hue(dt: string?): (Color3, Color3) -- опасность с оттенком стихии: заполнение и край
	local c = EL[dt or "phys"]
	if not c or dt == "phys" then return Kit.hex("ff3a2a"), Kit.hex("ffb49a") end
	return RED:Lerp(Kit.hex(c.b), 0.42), Kit.hex("ff7a5a"):Lerp(Kit.hex(c.a), 0.55)
end
--- Край фигуры: точки на земле → тонкая яркая черта по рельефу.
local function edge(e, pts, c, w: number, closed: boolean?) return S.line(e, pts, c, w, 0.14, closed, 1) end
local function arcs(x, z, r, from, to, n) -- точки дуги на земле
	local t = {}
	for i = 0, n do
		local f = F.fwd(from + (to - from) * i / n)
		t[i + 1] = F.at(x + f.X * r, z + f.Z * r, 0.32)
	end
	return t
end
--[[ Полоски, из которых складывается заполнение: каждая — отрезок по земле от внутреннего края к внешнему; рост — вдоль отрезка.
Для круга и конуса — лучи-ломтики, для полосы — плитки поперёк, поэтому фигура повторяет рельеф. ]]
local function slices(e, x, z, r0, r1, from, to, n, c)
	local half = (to - from) / n / 2
	local list = {}
	for i = 1, n do
		local mid = from + (i - 0.5) * 2 * half
		local f = F.fwd(mid)
		local a, b = F.at(x + f.X * r0, z + f.Z * r0, 0.16), F.at(x + f.X * r1, z + f.Z * r1, 0.16)
		local d = (b - a).Unit
		local s = d:Cross(V(0, 1, 0)).Unit
		local u = s:Cross(d)
		list[i] = { e:part("Wedge", c, NEON, 1), e:part("Wedge", c, NEON, 1), a, d, s, u, e:part("Wedge", c, NEON, 1), e:part("Wedge", c, NEON, 1) }
	end
	local th, chh = math.sin(half), math.cos(half)
	local function lay(p1, p2, q, len, tr, h) -- два клина составляют ломтик длиной len
		local L, B = max(0.05, len * chh), max(0.05, len * th)
		for i = 1, 2 do
			local p, s = if i == 1 then p1 else p2, if i == 1 then q[5] else -q[5]
			p.Size = V(0.06, B, L)
			p.CFrame = CFrame.fromMatrix(q[3] + q[4] * (L / 2) + s * (B / 2) + q[6] * h, s:Cross(q[4]), s, q[4])
			p.Transparency = tr
		end
	end
	return function(q, base: number, fill: number)
		for _, s in list do
			lay(s[1], s[2], s, r1, base, 0)
			lay(s[7], s[8], s, r1 * max(0.02, q), fill, 0.06)
		end
	end
end
--- Прицел врага. Возвращает эффект; e.id — чей.
function Z.warn(kind: string, x: number, z: number, a: number, b: number, yaw: number, delay: number, dt: string?, id)
	local c, rimc = hue(dt)
	local fade = 0.16
	local e = F.new(delay + fade, min(0.14, delay * 0.3), fade)
	local fc, rc = c, rimc
	local flat = Ctl.Dungeon and Ctl.Dungeon.info
	local rims, paint = {}, nil
	local function add(list) for _, p in list do rims[#rims + 1] = p end end
	if kind == "c" and (flat or a < 4) then
		-- ровный пол: два круга дешевле ломтиков
		local base = F.lay(x, z, 0.14, a * 0.5)
		local under, over = S.disc(e, base, fc, 0.06), S.disc(e, base * CF(0, 0.06, 0), fc, 0.06)
		paint = function(q, tb, tf) under.set(a, tb) over.set(max(0.05, a * q), tf) end
		add(edge(e, arcs(x, z, a, 0, 2 * pi, clamp(floor(a * 1.4) + 10, 14, 40)), rc, 0.26))
	elseif kind == "c" then
		paint = slices(e, x, z, 0, a, 0, 2 * pi, clamp(floor(a * 0.7) + 7, 10, if F.low then 14 else 22), fc)
		add(edge(e, arcs(x, z, a, 0, 2 * pi, clamp(floor(a * 1.4) + 10, 14, 40)), rc, 0.26))
	elseif kind == "k" then
		local h = math.rad(b) / 2
		local n = max(3, math.ceil(b / 14))
		paint = slices(e, x, z, 0, a, yaw - h, yaw + h, n, fc)
		add(edge(e, arcs(x, z, a, yaw - h, yaw + h, n * 2), rc, 0.28))
		for _, s in { yaw - h, yaw + h } do
			local f, pts = F.fwd(s), {}
			for i = 0, 4 do pts[i + 1] = F.at(x + f.X * a * i / 4, z + f.Z * a * i / 4, 0.32) end
			add(edge(e, pts, rc, 0.28))
		end
	elseif kind == "l" then
		local f = F.fwd(yaw)
		local s = V(-f.Z, 0, f.X) * b / 2
		local n = if flat then 1 else clamp(math.ceil(a / 7), 2, 16)
		local tiles = {}
		for i = 1, n do
			local p1, p2 = F.at(x + f.X * a * (i - 1) / n, z + f.Z * a * (i - 1) / n, 0.16), F.at(x + f.X * a * i / n, z + f.Z * a * i / n, 0.16)
			tiles[i] = { e:part("Block", fc, NEON, 1), e:part("Block", fc, NEON, 1), p1, p2, (i - 1) / n, 1 / n }
		end
		paint = function(q, tb, tf)
			for _, t in tiles do
				local len = (t[4] - t[3]).Magnitude
				t[1].Size, t[1].CFrame, t[1].Transparency = V(b, 0.06, len + 0.05), CFrame.lookAt((t[3] + t[4]) / 2, t[4]), tb
				local k = clamp((q - t[5]) / t[6], 0, 1)
				if k <= 0.01 then t[2].Transparency = 1 else
					local to = t[3]:Lerp(t[4], k) + V(0, 0.06, 0)
					local from = t[3] + V(0, 0.06, 0)
					t[2].Size, t[2].CFrame, t[2].Transparency = V(b, 0.06, len * k), CFrame.lookAt((from + to) / 2, to), tf
				end
			end
		end
		local m = max(2, n)
		for k = -1, 1, 2 do
			local pts = {}
			for i = 0, m do pts[i + 1] = F.at(x + f.X * a * i / m + s.X * k, z + f.Z * a * i / m + s.Z * k, 0.32) end
			add(edge(e, pts, rc, 0.28))
		end
		for _, q in { 0, 1 } do
			local o = V(x, 0, z) + f * a * q
			add(edge(e, { F.at(o.X - s.X, o.Z - s.Z, 0.32), F.at(o.X, o.Z, 0.32), F.at(o.X + s.X, o.Z + s.Z, 0.32) }, rc, 0.28))
		end
	else
		-- кольцо: трапеции между краями, волна идёт от внутреннего к внешнему
		local r0, r1 = b, a
		local n = clamp(floor(r1 * 0.9) + 8, 18, if F.low then 24 else 48)
		local tiles, tg = {}, math.tan(pi / n)
		for i = 1, n do
			local f = F.fwd(i / n * 2 * pi)
			tiles[i] = { e:part("Block", fc, NEON, 1), e:part("Block", fc, NEON, 1), F.at(x + f.X * r0, z + f.Z * r0, 0.16), F.at(x + f.X * r1, z + f.Z * r1, 0.16) }
		end
		paint = function(q, tb, tf)
			for _, t in tiles do
				local p1, p2 = t[3], t[4]
				t[1].Size, t[1].CFrame, t[1].Transparency = V((r0 + r1) * tg, 0.06, (p2 - p1).Magnitude), CFrame.lookAt((p1 + p2) / 2, p2), tb
				local to = p1:Lerp(p2, max(0.02, q)) + V(0, 0.06, 0)
				local from = p1 + V(0, 0.06, 0)
				t[2].Size, t[2].CFrame, t[2].Transparency = V((2 * r0 + (r1 - r0) * q) * tg, 0.06, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), tf
			end
		end
		add(edge(e, arcs(x, z, r1, 0, 2 * pi, clamp(floor(r1 * 1.1) + 10, 24, 56)), rc, 0.3))
		add(edge(e, arcs(x, z, r0, 0, 2 * pi, clamp(floor(r0 * 1.1) + 8, 14, 40)), rc, 0.3))
	end
	e.id, e.x, e.z, e.at = id, x, z, F.clock + delay
	Z.marks[e] = true
	e.done = function() Z.marks[e] = nil end
	e:on(function()
		local q = min(1, e.t / delay)
		-- в последние мгновения всё вспыхивает: пора было уйти
		local hot = clamp((e.t - delay + 0.12) / 0.12, 0, 1)
		paint(q, 1 - e.a * (0.16 + 0.1 * hot), 1 - e.a * (0.34 + 0.3 * hot))
		for _, p in rims do p.Transparency = 1 - e.a * (0.75 + 0.25 * hot) end
	end)
	return e
end
--- Приём врага сорван: его прицелы гаснут.
function Z.calm(id) for e in Z.marks do if e.id == id and not e.keep then e:stop(0.12) end end end
function Z.marked(x: number, z: number): boolean
	for e in Z.marks do if math.abs(e.x - x) < 1.2 and math.abs(e.z - z) < 1.2 then return true end end
	return false
end
function Z.clear()
	table.clear(Z.list)
	table.clear(Z.marks)
end
return Z
