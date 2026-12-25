--!nonstrict
--[[ Готовые приёмы из деталей: кольца, круги, сектора, молнии, осколки, глыбы, клубы, шипы, столбы света, сферы.
Функции с первым доводом e — рисуют внутри эффекта и возвращают объект с set(…); остальные живут сами. Цвета — hex. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local Kit = require(Ctl.Shared.Models.Kit)

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local NEON, FIELD, GLASS, SMOOTH = Enum.Material.Neon, Enum.Material.ForceField, Enum.Material.Glass, Enum.Material.SmoothPlastic
local pi, sin, cos, min, max, floor, clamp, random = math.pi, math.sin, math.cos, math.min, math.max, math.floor, math.clamp, math.random
local hex = Kit.hex
local S = {}

local function rnd(a: number, b: number): number return a + (b - a) * random() end
local function out(q: number): number return 1 - (1 - q) ^ 3 end
S.rnd, S.out = rnd, out
--- Сколько штук рисовать с учётом богатства (не меньше low).
local function many(n: number, low: number?): number return max(low or 1, floor(n * min(1, 0.35 + 0.65 * F.k * min(F.q, 1)) + 0.5)) end
S.many = many
local function seg(p, a: Vector3, b: Vector3, w: number, d: number?)
	if (b - a).Magnitude < 0.02 then return end
	p.Size, p.CFrame = Kit.seg(a, b, w, d)
end
S.seg = seg

---------------------------------------------------------------- плоское
--- Кольцо из n брусков. set(радиус, ширина, высота, прозрачность, основание?)
function S.hoop(e, base: CFrame, n: number, c, mat: Enum.Material?)
	local h = { base = base }
	for i = 1, n do h[i] = e:part("Block", c, mat) end
	local k = 2 * math.tan(pi / n)
	function h.set(r: number, w: number, y: number, tr: number, b: CFrame?)
		local at = b or h.base
		local size = V(r * k + w * 0.4, y, w)
		for i = 1, n do
			local p = h[i]
			p.Size, p.CFrame, p.Transparency = size, at * A(0, i * 2 * pi / n, 0) * CF(0, 0, -r), tr
		end
	end
	return h
end
--- Черта по земле через точки (замкнутая, если closed): повторяет рельеф.
function S.line(e, pts, c, w: number, y: number?, closed: boolean?, tr: number?)
	local l = {}
	for i = 1, #pts - (if closed then 0 else 1) do
		local a, b = pts[i], pts[i % #pts + 1]
		local d = b - a
		if d.Magnitude > 0.05 then
			local p = e:part("Block", c, NEON, tr or 0)
			p.Size, p.CFrame = V(w, y or 0.12, d.Magnitude + w * 0.5), CFrame.lookAt((a + b) / 2, b)
			l[#l + 1] = p
		end
	end
	return l
end
--- Плоский круг. set(радиус, прозрачность, основание?)
function S.disc(e, base: CFrame, c, y: number?, mat: Enum.Material?)
	local p = e:part("Cylinder", c, mat)
	return { part = p, set = function(r: number, tr: number, b: CFrame?)
		p.Size, p.CFrame, p.Transparency = V(y or 0.08, r * 2, r * 2), (b or base) * A(0, 0, pi / 2), tr
	end }
end
--- Сектор остриём в основании, вперёд по −Z, arc — радианы. set(длина, прозрачность)
function S.fan(e, base: CFrame, arc: number, c, y: number?)
	local n = max(2, math.ceil(arc / 0.3))
	local h, list = arc / n / 2, {}
	for i = 1, n do
		local mid = base * A(0, -arc / 2 + (i - 0.5) * arc / n, 0)
		for s = -1, 1, 2 do list[#list + 1] = { e:part("Wedge", c), mid.Position, mid.LookVector, mid.RightVector * s } end
	end
	local ch, sh = cos(h), sin(h)
	return { parts = list, set = function(len: number, tr: number)
		local a, b = max(len * ch, 0.05), max(len * sh, 0.05)
		for _, q in list do
			local p, at, f, s = q[1], q[2], q[3], q[4]
			p.Size = V(y or 0.08, b, a)
			p.CFrame = CFrame.fromMatrix(at + f * (a / 2) + s * (b / 2), s:Cross(f), s, f)
			p.Transparency = tr
		end
	end }
end

---------------------------------------------------------------- молния
--- Ломаная дуга a→b. o: c ореол, hot сердцевина, w толщина, life, amp размах, fork ветви, step длина звена
function S.bolt(a: Vector3, b: Vector3, o)
	local d = b - a
	local len = d.Magnitude
	if len < 0.4 then return end
	local w, life = o.w or 0.22, o.life or 0.24
	local e = F.new(life, 0, life * 0.5)
	local n = clamp(floor(len / (o.step or 2.4)), 2, 14)
	local dir = d / len
	local u = (if math.abs(dir.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis):Cross(dir).Unit
	local v = dir:Cross(u)
	local amp = o.amp or min(2.2, len * 0.11)
	local hot, halo = o.hot or "ffffff", o.c or "ffe85a"
	local pts, core = {}, {}
	for i = 1, n do core[i] = e:part("Block", hot) end
	local forks = {}
	for i = 1, if F.low then 0 else (o.fork or 0) do
		local g = { at = random(1, max(1, n - 1)), dir = (dir * rnd(0.4, 1) + u * rnd(-1, 1) + v * rnd(-1, 1)).Unit * len * rnd(0.12, 0.26) }
		for j = 1, 3 do g[j] = e:part("Block", halo) end
		forks[i] = g
	end
	local glow = e:beam(halo, w * 9, w * 9, { tex = "implode", tr = { 0.25, 0.25 }, bright = 1.6 })
	glow.a0.CFrame, glow.a1.CFrame = CF(a - dir * len * 0.12), CF(b + dir * len * 0.12)
	local function jag()
		pts[0], pts[n] = a, b
		for i = 1, n - 1 do
			local q = i / n
			local k = amp * (0.4 + 0.6 * sin(q * pi))
			pts[i] = a + d * q + u * rnd(-k, k) + v * rnd(-k, k)
		end
		for i = 1, n do seg(core[i], pts[i - 1], pts[i], w * (1.15 - 0.4 * i / n)) end
		for _, g in forks do
			local p = pts[g.at]
			for j = 1, 3 do
				local q = p + g.dir / 3 + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * amp * 0.45
				seg(g[j], p, q, w * (0.75 - j * 0.17))
				p = q
			end
		end
	end
	jag()
	local left = 0.055
	e:on(function(_, dt)
		left -= dt
		if left <= 0 and e.t < life * 0.7 then
			left = 0.055
			jag()
		end
		local tr = 1 - e.a
		for i = 1, n do core[i].Transparency = tr end
		for _, g in forks do for j = 1, 3 do g[j].Transparency = tr end end
		glow.beam.Width0, glow.beam.Width1 = w * 9 * e.a, w * 9 * e.a
	end)
	return e
end

---------------------------------------------------------------- разлетающееся
--[[ Осколки, камни, щепки: летят по дуге, один раз отскакивают, у земли тают.
o: mesh (имя или список), c (цвет или список), mat, s {мин, макс} размер, long (вытянутость), v {скорость}, up {вверх}, life, r (откуда), g, dir (в одну сторону), cone, ground ]]
function S.chunks(pos: Vector3, n: number, o)
	n = many(n)
	local e = F.new(o.life or 1.1, 0, 0.3)
	local list = {}
	local floorY = o.ground or F.y(pos.X, pos.Z, pos.Y)
	local g = o.g or 70
	for i = 1, n do
		local mesh = if type(o.mesh) == "table" then o.mesh[random(#o.mesh)] else o.mesh or "Rock_Small_01"
		local c = if type(o.c) == "table" then o.c[random(#o.c)] else o.c or "8a7f70"
		local p = e:mesh(mesh, c, o.mat or SMOOTH, o.tr)
		local s = rnd(o.s and o.s[1] or 0.4, o.s and o.s[2] or 1)
		local base = Kit.size(mesh)
		local size = base * (s / max(base.X, base.Y, base.Z))
		if o.long then size = V(size.X, size.Y * o.long, size.Z) end
		local an = if o.dir then math.atan2(-o.dir.X, -o.dir.Z) + rnd(-1, 1) * (o.cone or 0.5) else (i + rnd(-0.4, 0.4)) / n * 2 * pi
		local f = F.fwd(an)
		local sp, up = rnd(o.v and o.v[1] or 8, o.v and o.v[2] or 18), rnd(o.up and o.up[1] or 10, o.up and o.up[2] or 24)
		list[i] = { p = p, size = size, x = pos + f * (o.r or 0.5) * rnd(0.3, 1), v = f * sp + V(0, up, 0), rot = A(rnd(0, 6), rnd(0, 6), rnd(0, 6)), w = V(rnd(-9, 9), rnd(-9, 9), rnd(-9, 9)), low = s * 0.3, hop = true }
	end
	e:on(function(q, dt)
		local k = min(1, q * 8) * e.a
		for _, c in list do
			c.v -= V(0, g * dt, 0)
			c.x += c.v * dt
			if c.x.Y < floorY + c.low and c.v.Y < 0 then
				c.x = V(c.x.X, floorY + c.low, c.x.Z)
				if c.hop then
					c.hop = false
					c.v = V(c.v.X * 0.45, -c.v.Y * 0.32, c.v.Z * 0.45)
					c.w *= 0.5
				else c.v, c.w = Vector3.zero, Vector3.zero end
			end
			c.rot = A(c.w.X * dt, c.w.Y * dt, c.w.Z * dt) * c.rot
			c.p.Size, c.p.CFrame = c.size * max(0.02, k), CF(c.x) * c.rot
		end
	end)
	return e
end
--[[ Округлые клубы: надуваются, меняют цвет и сжимаются. o: c1, c2, s размер, r разлёт, up подъём, life, mat, flat (стелются кольцом), dir ]]
function S.puffs(pos: Vector3, n: number, o)
	n = many(n, 2)
	local e = F.new(o.life or 0.6)
	local list = {}
	local c1, c2 = hex(o.c1), hex(o.c2 or o.c1)
	local cm = if o.cm then hex(o.cm) else c1:Lerp(c2, 0.5)
	local turn, tr = rnd(0, 6), o.tr or 0
	for i = 1, n do
		local p = e:part("Ball", c1, o.mat or SMOOTH)
		local an = turn + i / n * 2 * pi + rnd(-0.3, 0.3)
		local y = if o.flat then rnd(0, 0.12) else rnd(-0.2, 1)
		local f = V(sin(an), y, cos(an))
		if o.dir then f = (f * 0.6 + o.dir).Unit end
		-- у каждого клуба свой жар: ближние к середине светлее и крупнее, дальние уже остыли
		local far = rnd(0.35, 1)
		list[i] = { p = p, f = f * far, s = (o.s or 2) * rnd(0.75, 1.15) * (1.3 - far * 0.65), lag = rnd(0, 0.18), cool = (far - 0.35) * 0.75 + rnd(0, 0.12) }
	end
	e:on(function(q)
		for _, c in list do
			local t = clamp((q - c.lag) / (1 - c.lag), 0, 1)
			local s = c.s * (if t < 0.25 then out(t / 0.25) else 1 - ((t - 0.25) / 0.75) ^ 1.6)
			local x = pos + c.f * (o.r or 3) * out(t) + V(0, (o.up or 1.5) * t, 0)
			local k = min(1, c.cool + t * 1.25)
			c.p.Size, c.p.CFrame, c.p.Color = Vector3.one * max(0.05, s), CF(x), if k < 0.5 then c1:Lerp(cm, k * 2) else cm:Lerp(c2, k * 2 - 1)
			c.p.Transparency = if t <= 0 or t >= 1 then 1 else tr + max(0, k - 0.6) * 2.2 * (1 - tr) -- остывшие тают
		end
	end)
	return e
end
--[[ Шипы и кристаллы из земли. list: { {x, z, высота, задержка, наклон Vector3?}… }.
o: mesh, c, mat, tr, w ширина в долях высоты, hold сколько стоят, life, rise, tip (второй цвет сердцевины) ]]
function S.spikes(list, o)
	local rise, hold, sink = o.rise or 0.12, o.hold or 0.5, o.sink or 0.35
	local last = 0
	for _, q in list do last = max(last, q[4] or 0) end
	local e = F.new(last + rise + hold + sink)
	local all = {}
	for i, q in list do
		local mesh = if type(o.mesh) == "table" then o.mesh[(i - 1) % #o.mesh + 1] else o.mesh or "Rock_Spike_03"
		local c = if type(o.c) == "table" then o.c[(i - 1) % #o.c + 1] else o.c
		local base = Kit.size(mesh)
		local h = q[3]
		local size = if o.w then V(h * o.w, h, h * o.w) else base * (h / base.Y)
		local y = F.y(q[1], q[2], o.y)
		local tilt = q[5] or V(rnd(-0.25, 0.25), 1, rnd(-0.25, 0.25))
		all[i] = { p = e:mesh(mesh, c, o.mat or SMOOTH, 1), size = size, at = F.aim(V(q[1], y, q[2]), tilt) * A(0, rnd(0, 6), 0), d = q[4] or 0, h = h }
	end
	e:on(function()
		for _, s in all do
			local t = e.t - s.d
			if t > 0 then
				local k = if t < rise then out(t / rise) * 1.08 elseif t < rise + hold then 1 + 0.08 * max(0, 1 - (t - rise) / 0.1) else max(0, 1 - ((t - rise - hold) / sink) ^ 2)
				if k <= 0.02 then s.p.Transparency = 1 else
					s.p.Transparency = o.tr or 0
					s.p.Size = V(s.size.X * min(1, 0.45 + 0.55 * k), s.size.Y, s.size.Z * min(1, 0.45 + 0.55 * k))
					s.p.CFrame = s.at * CF(0, s.h * (k - 0.5) - s.h * 0.06, 0)
				end
			end
		end
	end)
	return e
end

---------------------------------------------------------------- объёмное
--- Столб света: сердцевина и мягкий ореол, вырастает и сужается. o: c, hot, h, life, base (кольцо у земли)
function S.pillar(pos: Vector3, r: number, o)
	local life, h = o.life or 0.5, o.h or 40
	local e = F.new(life, 0, life * 0.5)
	local core, shell = e:part("Cylinder", o.hot or "ffffff"), e:part("Cylinder", o.c, NEON, 0.6)
	local halo = e:beam(o.c, r * 5, r * 5, { tex = "implode", tr = { 0.2, 0.2 }, bright = 1.3 })
	halo.a0.CFrame, halo.a1.CFrame = CF(pos - V(0, h * 0.28, 0)), CF(pos + V(0, h * 1.1, 0))
	e:on(function(q)
		local k = (if q < 0.18 then out(q / 0.18) else 1 - ((q - 0.18) / 0.82) ^ 1.5) * r
		local cf = CF(pos + V(0, h / 2, 0)) * A(0, 0, pi / 2)
		core.Size, core.CFrame, core.Transparency = V(h, max(0.05, k), max(0.05, k)), cf, 0.05 + 0.6 * q
		shell.Size, shell.CFrame, shell.Transparency = V(h, max(0.05, k * 1.9), max(0.05, k * 1.9)), cf, 0.62 + 0.38 * q
		halo.beam.Width0, halo.beam.Width1 = k * 5, k * 5
	end)
	return e
end
--- Вспухающая сфера силового поля. o: c, life, from (доля начала), tr
function S.dome(pos: Vector3, r: number, o)
	local e = F.new(o.life or 0.4, 0, (o.life or 0.4) * 0.6)
	local p = e:part("Ball", o.c, o.mat or FIELD, o.tr or 0)
	e:on(function(q)
		local k = r * ((o.from or 0.2) + (1 - (o.from or 0.2)) * out(q))
		p.Size, p.CFrame, p.Transparency = Vector3.one * k * 2, CF(pos), 1 - (1 - (o.tr or 0)) * e.a
	end)
	return e
end
--- Яркий шар, который схлопывается: вспышка в точке удара.
function S.pop(pos: Vector3, r: number, c, life: number?)
	local e = F.new(life or 0.16)
	local p = e:part("Ball", c)
	e:on(function(q)
		local k = if q < 0.3 then out(q / 0.3) else 1 - (q - 0.3) / 0.7
		p.Size, p.CFrame, p.Transparency = Vector3.one * max(0.05, r * 2 * k), CF(pos), 0.1 + 0.5 * q
	end)
	return e
end

---------------------------------------------------------------- удары по земле
--- Кольцо удара: яркий обод бежит от центра. o: w толщина, h высота, life, from (с какой доли радиуса)
function S.shock(x: number, z: number, r: number, c, o)
	o = o or {}
	local life, from = o.life or 0.34, o.from or 0.25
	local e = F.new(life, 0, life * 0.6)
	local h = S.hoop(e, F.lay(x, z, o.y or 0.3, r * 0.6), clamp(floor(r * 1.5) + 6, 12, if F.low then 14 else 30), c)
	e:on(function(q) h.set(r * (from + (1 - from) * out(q)), (o.w or 0.6) * (1 - q) + 0.06, (o.h or 0.3) * (1 - q) + 0.05, 1 - e.a * 0.95) end)
	return e
end
--- Трещины от центра: тёмные, а с glow — раскалённые внутри. o: w, life, c, glow, len {от, до}
function S.cracks(x: number, z: number, r: number, n: number, o)
	o = o or {}
	local life = o.life or 1.6
	local e = F.new(life, 0, life * 0.4)
	local list, turn = {}, rnd(0, 6)
	n = many(n, 3)
	for i = 1, n do
		local a = if o.yaw then o.yaw + rnd(-1, 1) * (o.cone or 0.5) else turn + (i + rnd(-0.3, 0.3)) / n * 2 * pi
		local px, pz, len = x, z, r * rnd(0.65, 1.05)
		for j = 1, 3 do
			local d = F.fwd(a + rnd(-0.5, 0.5)) * len / 3
			local nx, nz = px + d.X, pz + d.Z
			list[#list + 1] = { e:part("Block", o.c or "17110e", SMOOTH, 1), o.glow and e:part("Block", o.glow, NEON, 1), F.at(px, pz, 0.1), F.at(nx, nz, 0.1), (o.w or r * 0.07) * (1.2 - j * 0.3), (j - 1) * 0.03 }
			px, pz = nx, nz
		end
	end
	e:on(function()
		for _, q in list do
			local t = clamp((e.t - q[6]) / 0.05, 0, 1)
			if t > 0 then
				local a, b = q[3], q[3]:Lerp(q[4], t)
				local cf, len = CFrame.lookAt((a + b) / 2, b), (b - a).Magnitude
				q[1].Size, q[1].CFrame, q[1].Transparency = V(q[5], 0.08, len + q[5] * 0.4), cf, 1 - e.a
				if q[2] then q[2].Size, q[2].CFrame, q[2].Transparency = V(q[5] * 0.5 * (1 - 0.6 * e.t / life), 0.14, len + q[5] * 0.2), cf, 1 - e.a end
			end
		end
	end)
	return e
end
--- Венец: шипы кольцом, наклонены наружу (lean). o — как у S.spikes, ещё delay
function S.crown(x: number, z: number, r: number, n: number, h: number, o)
	local list, turn = {}, rnd(0, 6)
	n = many(n, 4)
	for i = 1, n do
		local f, rr, lean = F.fwd(turn + (i + rnd(-0.25, 0.25)) / n * 2 * pi), r * rnd(0.86, 1.1), o.lean or 0.6
		list[i] = { x + f.X * rr, z + f.Z * rr, h * rnd(0.65, 1.2), (o.delay or 0) + rnd(0, 0.05), V(f.X * lean, 1, f.Z * lean) }
	end
	return S.spikes(list, o)
end
--- Жгут: лента дугой из a в b, выгнута вверх на lift. Возвращает узел; двигать S.bend(узел, a, b, lift).
function S.tendril(e, a: Vector3, b: Vector3, lift: number, c, w0: number, w1: number, o)
	o = o or {}
	o.seg, o.c0, o.c1 = o.seg or 10, lift, -lift
	local n = e:beam(c, w0, w1, o)
	S.bend(n, a, b, lift)
	return n
end
function S.bend(n, a: Vector3, b: Vector3, lift: number)
	n.a0.CFrame, n.a1.CFrame = CFrame.fromMatrix(a, V(0, 1, 0), V(1, 0, 0)), CFrame.fromMatrix(b, V(0, 1, 0), V(1, 0, 0))
	n.beam.CurveSize0, n.beam.CurveSize1 = lift, -lift
end
local RISE = { { 0, 0.15 }, { 0.5, 0.55 }, { 1, 1 } }
--- Лучи вверх из земли кольцом радиуса r. Возвращает список узлов (яркость — их beam.Width)
function S.rays(e, x: number, z: number, r: number, n: number, h: number, c, w: number)
	local list = {}
	for i = 1, many(n, 3) do
		local f = F.fwd(i / n * 2 * pi + rnd(-0.2, 0.2))
		local p = F.at(x + f.X * r, z + f.Z * r)
		local b = e:beam(c, w, w * 1.6, { tr = RISE, bright = 1.4 })
		b.a0.CFrame, b.a1.CFrame = CF(p), CF(p + V(f.X * 0.6, h * rnd(0.7, 1.15), f.Z * 0.6))
		b.w = w
		list[#list + 1] = b
	end
	return list
end
--- Две светлые нити вьются вокруг точки снизу вверх. at() → точка у ног. o: r, h, turns, life, w, n
function S.helix(at, c, o)
	local T, r, h = o.life or 0.7, o.r or 3, o.h or 7
	local e = F.new(T)
	local n = o.n or 2
	local list = {}
	local p0 = at()
	for i = 1, n do list[i] = e:trail(c, 0.35, p0, p0, { face = true, tr = { 0, 0.3, 1 }, bright = 1.8 }) end
	e:on(function(q)
		local p = at()
		local k = out(q)
		for i, t in list do
			local a = i / n * 2 * pi + k * (o.turns or 1.6) * 2 * pi
			local rr = r * (o.close and (1 - 0.8 * k) or (0.75 + 0.25 * sin(q * pi)))
			local x = p + V(sin(a) * rr, 0.3 + h * k, cos(a) * rr)
			t.a0.CFrame, t.a1.CFrame = CF(x), CF(x + V(0, (o.w or 0.5), 0))
		end
	end)
	return e
end
--- Всплывающие знаки «плюс» вокруг точки (лечение). at() → точка у ног
function S.pluses(at, r: number, n: number, c, h: number?)
	local e = F.new(1.1, 0, 0.4)
	local list = {}
	for i = 1, many(n, 3) do
		local an, rr = i / n * 2 * pi + rnd(-0.5, 0.5), r * rnd(0.5, 1)
		list[i] = { e:part("Block", c), e:part("Block", c), sin(an) * rr, cos(an) * rr, rnd(0, 0.35), rnd(0.75, 1.2), rnd(0.5, 2.5) }
	end
	e:on(function()
		local p = at()
		for _, q in list do
			local t = clamp((e.t - q[5]) / 0.75, 0, 1)
			if t <= 0 or t >= 1 then q[1].Transparency, q[2].Transparency = 1, 1 else
				local s = q[6] * sin(min(1, t * 2.4) * pi / 2) * min(1, (1 - t) * 3)
				local cf = CF(p + V(q[3], q[7] + (h or 4.5) * out(t), q[4])) * A(0, t * 3, 0)
				q[1].Size, q[1].CFrame, q[1].Transparency = V(s, s * 0.32, s * 0.32), cf, 0
				q[2].Size, q[2].CFrame, q[2].Transparency = V(s * 0.32, s, s * 0.32), cf, 0
			end
		end
	end)
	return e
end
--- Полумесяц из светящихся звеньев, выпуклый вперёд. set(положение, размах r, толщина, прозрачность)
function S.moon(e, n: number, hot, c, bend: number)
	local a, b = {}, {}
	for i = 1, n do a[i], b[i] = e:part("Block", hot), e:part("Block", c) end
	return function(at: CFrame, r: number, w: number, tr: number)
		local R = r / sin(bend)
		local len = 2 * R * math.tan(bend / n) * 1.12
		for i = 1, n do
			local an = ((i - 0.5) / n - 0.5) * 2 * bend
			local k = cos(an / bend * pi / 2) ^ 0.7
			local cf = at * CF(0, 0, R * cos(bend) * 0.4) * A(0, an, 0)
			a[i].Size, a[i].CFrame, a[i].Transparency = V(len, 0.16, max(0.05, w * 0.34 * k)), cf * CF(0, 0, -R), tr
			b[i].Size, b[i].CFrame, b[i].Transparency = V(len, 0.1, max(0.05, w * k)), cf * CF(0, 0, -R + w * 0.42 * k), 0.1 + 0.9 * tr
		end
	end, function(at: CFrame, r: number, u: number): Vector3 -- точка на лезвии: u от -1 до 1
		local R = r / sin(bend)
		return (at * CF(0, 0, R * cos(bend) * 0.4) * A(0, u * bend, 0) * CF(0, 0, -R)).Position
	end
end
local WAKE = { { 0.05, 0.17, 0.75, 0.25 }, { 0.3, 0.62, 1, 0.4 }, { 0.74, 0.93, 0.8, 0.25 } } -- низ, верх, жизнь, плотность
local WHOLE = { { 0.08, 0.95, 1, 0.45 } }
--- След тела при рывке: полосы на разной высоте. → set(точка у ног)
function S.wake(e, p: Vector3, c: string, h: number, life: number)
	local list = {}
	for i, b in if F.k < 0.5 or F.low then WHOLE else WAKE do
		list[i] = { e:trail(c, life * b[3], p + V(0, b[1] * h, 0), p + V(0, b[2] * h, 0), { tr = { { 0, b[4] }, { 0.5, 0.75 }, { 1, 1 } }, w = { 1, 0.3 }, bright = 1.3 }), b[1] * h, b[2] * h }
	end
	return function(q: Vector3) for _, t in list do t[1].a0.CFrame, t[1].a1.CFrame = CF(q + V(0, t[2], 0)), CF(q + V(0, t[3], 0)) end end
end
S.NEON, S.FIELD, S.GLASS, S.SMOOTH = NEON, FIELD, GLASS, SMOOTH
return S
