--!nonstrict
--[[ Снаряды. Shot.fly(id, вид, x, y, z, dx, dz, скорость, дальность, r, стихия, id цели, цвет, свой, откуда) — летит сам с момента прихода;
	Shot.stop(id, x, z, попал) — погасить точно там, где сказал сервер; Shot.turn(id, x, z, dx, dz) — сменить путь; Shot.clear().
Вид снаряда — таблица LOOK: функция строит тело внутри эффекта и возвращает step(положение, dt, e) — положение: −Z вперёд. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, min, max = math.pi, math.sin, math.min, math.max
local rnd, NEON, FIELD, GLASS, SMOOTH = S.rnd, S.NEON, S.FIELD, S.GLASS, S.SMOOTH
local EL = F.EL
local ONE = Vector3.one
local M = { list = {} }
local list = M.list

local TRAIL = { { 0, 0.05 }, { 0.6, 0.55 }, { 1, 1 } }
--- Хвост шириной w лицом к камере. step(точка)
local function tail(e, p: Vector3, c: string, w: number, life: number, bright: number?)
	local t = e:trail(c, life, p + V(0, w / 2, 0), p - V(0, w / 2, 0), { face = true, tr = TRAIL, bright = bright or 1.5 })
	return function(at: Vector3) t.a0.CFrame, t.a1.CFrame = CF(at + V(0, w / 2, 0)), CF(at - V(0, w / 2, 0)) end
end
-- стрела со своим хвостом и довеском
local function arrow(c: string, w: number, s: number, extra)
	return function(e, cf: CFrame, r)
		local m = e:mesh("SM_Arrow_01")
		m.Size *= s
		local t = tail(e, cf.Position, c, w, 0.16 + s * 0.05)
		local more = extra and extra(e, cf, r)
		return function(at, dt)
			m.CFrame = at
			t((at * CF(0, 0, -0.55 * s)).Position)
			if more then more(at, dt) end
		end
	end
end
local function stream(e, cf, kinds) -- потоки частиц, которые едут вместе со снарядом
	local nodes = {}
	for name, o in kinds do
		o.at = cf.Position
		table.insert(nodes, e:stream(name, o))
	end
	return function(at) for _, n in nodes do n.at.CFrame = CF(at.Position) end end
end
local function spinner(mesh, size, c, mat, tc, w, spin, extra) -- летящее вращающееся оружие
	return function(e, cf, r)
		local k = size * (r > 2 and r / 3 or 1)
		local m = e:mesh(mesh, c, mat)
		m.Size *= k / max(m.Size.X, m.Size.Y, m.Size.Z)
		local ghost = e:mesh(mesh, tc, NEON, 0.55)
		ghost.Size = m.Size * 1.16
		local t1, t2 = e:trail(tc, 0.2, cf.Position, cf.Position, { tr = TRAIL, bright = 1.4 }), e:trail("ffffff>" .. tc, 0.14, cf.Position, cf.Position, { tr = TRAIL })
		local more = extra and extra(e, cf, r)
		local an = 0
		return function(at, dt)
			an += dt * spin
			local b = CF(at.Position) * A(0, an, 0) * A(pi / 2 - 0.12, 0, 0)
			m.CFrame, ghost.CFrame = b, b
			t1.a0.CFrame, t1.a1.CFrame = b * CF(0, k * 0.5, 0), b * CF(0, k * 0.12, 0)
			t2.a0.CFrame, t2.a1.CFrame = b * CF(0, -k * 0.5, 0), b * CF(0, -k * 0.2, 0)
			if more then more(at, dt) end
		end
	end
end

local LOOK = {}
LOOK.arrow = arrow("ffffff>d8d0b8", 0.3, 1.25)
LOOK.powerarrow = arrow("ffffff>ffe6a0>ffb63a", 1.3, 1.9, function(e, cf, r)
	local core = e:mesh("Gem_04", "fff6d8")
	core.Size = V(0.5, 3.4, 0.5)
	local more, t = stream(e, cf, { mote = { rate = 26, s = 1.4, c = "fff6c8>ffc23a", v = 0.4 } }), 0
	return function(at, dt)
		core.CFrame = at * CF(0, 0, -1.6) * A(-pi / 2, 0, 0)
		more(at)
		t += dt
		if t > 0.07 then
			t = 0
			F.burst("ring", F.aim(at.Position, at.LookVector), 1, { s = 6.5, c = "ffe6a0", life = 0.7 })
		end
	end
end)
LOOK.firearrow = arrow("fff3b8>ff8a2a>c02a08", 0.7, 1.4, function(e, cf) return stream(e, cf, { flame = { rate = 34, s = 1.5, v = 0.3, c = "fff3a8>ff8a1a>c82a06" }, ember = { rate = 20, v = 0.3 , c = "ffe08a>ff5a14" } }) end)
LOOK.icearrow = arrow("ffffff>9adcff>2a7ae0", 0.6, 1.4, function(e, cf)
	local tip = e:mesh("Jewel_05", "e8faff")
	tip.Size = V(0.42, 1.8, 0.42)
	local more = stream(e, cf, { snow = { rate = 30, s = 1.2, v = 0.3 }, mist = { rate = 9, s = 1.3, v = 0.2 } })
	return function(at)
		tip.CFrame = at * CF(0, 0, -1.7) * A(-pi / 2, 0, 0)
		more(at)
	end
end)
LOOK.poisonarrow = arrow("e8ffb0>8aea4a>2a6a10", 0.6, 1.4, function(e, cf) return stream(e, cf, { wisp = { rate = 16, s = 1.4, v = 0.2, c = "b8f060>2a5a14" }, drop = { rate = 22, s = 0.9, v = 0.15, c = "c8ff6a>4aa020" } }) end)
local function orb(size: number, o) -- светящийся сгусток: ядро, ореол, хвост
	return function(e, cf, r, el)
		local c = if o.el then EL[o.el] else el
		local core, halo = e:part("Ball", c.hot), e:part("Ball", c.a, NEON, 0.55)
		local t = tail(e, cf.Position, c.hot .. ">" .. c.a .. ">" .. c.d, size * 1.1, 0.22, 1.8)
		local more = stream(e, cf, { glow = { rate = 16, s = size * 3.4, c = c.a, life = 0.7 }, spark = { rate = 14, s = 0.7, v = 0.18, c = c.hot .. ">" .. c.b } })
		return function(at)
			local k = 1 + 0.12 * sin(e.t * 34)
			core.Size, core.CFrame = ONE * size * k, at
			halo.Size, halo.CFrame = V(size * 1.5, size * 1.5, size * 2.1) * k, at
			t(at.Position)
			more(at)
		end
	end
end
LOOK.bolt = orb(0.85, {})
LOOK.spark = function(e, cf, r, el)
	local step = orb(0.6, { el = "light" })(e, cf, r, el)
	local t = 0
	return function(at, dt)
		step(at)
		t += dt
		if t > 0.05 then
			t = 0
			F.burst("zap", at.Position, 1, { s = 2.4, c = "ffffff>ffe25a" })
		end
	end
end
function LOOK.spit(e, cf, r, el)
	local a, b = e:part("Ball", "c8ff5a"), e:part("Ball", "4aa020", GLASS, 0.35)
	local t = tail(e, cf.Position, "d8ff8a>5ab020>1e4a10", 0.7, 0.2)
	local more = stream(e, cf, { drop = { rate = 34, s = 1.1, v = 0.25, c = "c8ff6a>4aa020" } })
	return function(at)
		local k = 0.16 * sin(e.t * 30)
		a.Size, a.CFrame = V(0.8 - k, 0.8 + k, 1.1), at
		b.Size, b.CFrame = V(1.25 + k, 1.25 - k, 1.5), at
		t(at.Position)
		more(at)
	end
end
function LOOK.fireball(e, cf, r)
	local s = 0.75 + r * 0.42
	local core, mid = e:part("Ball", "fff6c8"), e:part("Ball", "ff9a2a", NEON, 0.25)
	local tongues = {}
	for i = 1, S.many(5, 3) do tongues[i] = e:mesh("Candle_Flame_01", if i % 2 == 0 then "ffb43a" else "ff5a14") end
	local t = tail(e, cf.Position, "fff3a8>ff7a1a>6a1404", s * 1.7, 0.26, 1.8)
	local more = stream(e, cf, { core = { rate = 24, s = s * 1.6, v = 0.25 }, flame = { rate = 30, s = s * 1.8, v = 0.3, c = "fff3a8>ff8a1a>b82006" }, ember = { rate = 26, v = 0.4, c = "ffe08a>ff5a14" }, smoke = { rate = 6, s = s * 1.6, v = 0.3 } })
	return function(at)
		local k = 1 + 0.08 * sin(e.t * 40)
		core.Size, core.CFrame = ONE * s * 1.25 * k, at
		mid.Size, mid.CFrame = ONE * s * 1.75 * k, at
		for i, f in tongues do -- языки сдувает назад
			local an = i / #tongues * 2 * pi + e.t * 7
			local h = s * (2.1 + 0.6 * sin(e.t * 30 + i * 2))
			f.Size = V(s * 0.85, h, s * 0.85)
			f.CFrame = at * A(0, 0, an) * CF(0, s * 0.42, h * 0.36) * A(pi / 2 - 0.25, 0, 0)
		end
		t(at.Position)
		more(at)
	end
end
function LOOK.icelance(e, cf, r)
	local s = 0.8 + r * 0.2
	local a, b = e:mesh("Jewel_05", "bfeaff", GLASS, 0.15), e:mesh("Jewel_05", "ffffff")
	a.Size, b.Size = V(1, 5.4, 1) * s, V(0.42, 4.8, 0.42) * s
	local side = {}
	for i = 1, 3 do
		side[i] = e:mesh("Gem_04", "9adcff", GLASS, 0.1)
		side[i].Size = V(0.4, 2, 0.4) * s
	end
	local t = tail(e, cf.Position, "ffffff>8ad4ff>1d5ab0", 1.1 * s, 0.24)
	local more = stream(e, cf, { snow = { rate = 34, s = 1.4, v = 0.35 }, mist = { rate = 12, s = 2, v = 0.2 } })
	return function(at)
		local turn = at * A(0, 0, e.t * 12)
		a.CFrame, b.CFrame = turn * A(-pi / 2, 0, 0), turn * A(-pi / 2, 0, 0)
		for i, g in side do g.CFrame = turn * A(0, 0, i * 2.094) * CF(0, 0.62 * s, 1.5 * s) * A(-pi / 2 + 0.35, 0, 0) end
		t((at * CF(0, 0, 1.6 * s)).Position)
		more(at)
	end
end
function LOOK.stormorb(e, cf, r)
	local s = r * 0.42
	local core, shell, veil = e:part("Ball", "ffffff"), e:part("Ball", "ffe25a", NEON, 0.6), e:part("Ball", "fff3a0", FIELD)
	local lamp = e:light(cf.Position, "ffe98a", 26, 2.4)
	local t = 0
	return function(at, dt)
		local k = 1 + 0.1 * sin(e.t * 26)
		core.Size, core.CFrame = ONE * s * k, at
		shell.Size, shell.CFrame = ONE * s * 1.6 * (2 - k), at
		veil.Size, veil.CFrame = ONE * r * 1.5 * k, at * A(e.t * 3, e.t * 2, 0)
		lamp:set(at.Position, 0.8 + rnd(0, 0.4))
		t += dt
		if t > 0.06 then
			t = 0
			local d = V(rnd(-1, 1), rnd(-0.7, 0.9), rnd(-1, 1)).Unit
			S.bolt(at.Position + d * s * 0.4, at.Position + d * r * rnd(1, 1.7), { c = "ffe25a", w = 0.12, amp = 0.7, step = 1.1, life = 0.1 })
			F.burst("zap", at.Position, 1, { s = r * 1.9, c = "ffffff>ffe25a" })
			F.burst("spark", at.Position, 2, { c = "ffffff>ffd83a", v = 0.4 })
		end
	end
end
function LOOK.bonespear(e, cf, r)
	local a = e:mesh("Bone_Spike_04", "f4ecd4", SMOOTH)
	a.Size = V(0.95, 6.4, 0.95)
	local ring = {}
	for i = 1, 4 do
		ring[i] = e:mesh("Bone_Spike_04", if i % 2 == 0 then "d8ccae" else "f4ecd4", SMOOTH)
		ring[i].Size = V(0.4, 2, 0.4)
	end
	local t = tail(e, cf.Position, "f8f0dc>a8d8b0>2a5a48", 1.2, 0.26)
	local more = stream(e, cf, { wisp = { rate = 14, s = 1.6, v = 0.2, c = "c8ffe0>1a6a5a" }, dust = { rate = 14, s = 1, v = 0.2, c = "e8e0c8" } })
	return function(at)
		local turn = at * A(0, 0, e.t * 9)
		a.CFrame = turn * A(-pi / 2, 0, 0)
		for i, g in ring do g.CFrame = turn * A(0, 0, i * pi / 2) * CF(0, 0.75, 1.3) * A(-pi / 2 + 0.5, 0, 0) end
		t((at * CF(0, 0, 2)).Position)
		more(at)
	end
end
local function blade(c1, c2, o) -- летящий серп
	return function(e, cf, r, el)
		local hot, col = c1 or el.hot, c2 or el.a
		local set, on = S.moon(e, 9, hot, col, 1.05)
		local ends = { tail(e, cf.Position, col, 0.5, 0.2), tail(e, cf.Position, col, 0.5, 0.2) }
		local wake = e:trail(col, 0.13, cf.Position, cf.Position, { tr = { { 0, 0.45 }, { 0.6, 0.8 }, { 1, 1 } }, w = { 1, 0.3 } }) -- прозрачная волна за лезвием
		local more = stream(e, cf, { [o.p] = { rate = o.rate or 24, s = o.s or 1.2, v = 0.4, c = o.c } })
		return function(at, dt)
			local lift = if o.low then at * CF(0, -1.4, 0) else at
			set(lift, r * 0.95, r * 0.5, 0)
			ends[1](on(lift, r * 0.95, 0.94))
			ends[2](on(lift, r * 0.95, -0.94))
			wake.a0.CFrame, wake.a1.CFrame = CF(on(lift, r * 0.95, 0.6)), CF(on(lift, r * 0.95, -0.6))
			more(lift * CF(rnd(-0.8, 0.8) * r, 0, 0))
		end
	end
end
LOOK.crescent = blade("ffffff", "8ab8ff", { p = "spark", c = "ffffff>8ab8ff" })
LOOK.wave = blade(nil, nil, { p = "dust", low = true, s = 2.2 })
LOOK.throw = spinner("Straightsword_01", 5.2, "d8f4ff", FIELD, "7ac8ff", 0.5, 22, function(e, cf) return stream(e, cf, { mote = { rate = 18, s = 1.4, v = 0.3, c = "e8faff>5aa8ff" } }) end)
LOOK.hammer = spinner("Hammer_Large_Metal_01", 5.4, "ffd76a", NEON, "ffb63a", 0.5, 18, function(e, cf)
	local lamp = e:light(cf.Position, "ffd668", 22, 2)
	local more = stream(e, cf, { mote = { rate = 26, s = 1.7, v = 0.4, c = "fff6c8>ffc23a" }, glow = { rate = 10, s = 6, c = "ffc650" } })
	return function(at)
		lamp:set(at.Position)
		more(at)
	end
end)
local function dirk(mesh, size, c, mat, tc, w, extra) -- клинок остриём вперёд
	return function(e, cf, r)
		local m = e:mesh(mesh, c, mat)
		m.Size *= size / max(m.Size.X, m.Size.Y, m.Size.Z)
		local t = tail(e, cf.Position, tc, w, 0.18)
		local more = extra and extra(e, cf, r)
		return function(at, dt)
			m.CFrame = at * A(0, 0, e.t * 10) * A(-pi / 2, 0, 0)
			t((at * CF(0, 0, size * 0.1)).Position)
			if more then more(at, dt) end
		end
	end
end
LOOK.knife = dirk("Goblin_Shiv_Stone_01", 2, "e4eaf4", Enum.Material.Metal, "ffffff>a8b4c8", 0.32)
LOOK.phantom = dirk("Straightsword_01", 4, "c89aff", NEON, "f0d8ff>9a5aff>2a0a5a", 0.8, function(e, cf) return stream(e, cf, { wisp = { rate = 18, s = 1.6, v = 0.2 } }) end)
LOOK.thorn = dirk("Rock_Spike_03", 2.2, "6a8a3a", SMOOTH, "d8f090>4a7a24", 0.4)
LOOK.shard = function(e, cf, r, el)
	local a = e:mesh("Gem_04", el.a)
	a.Size = V(0.8, 2.6, 0.8)
	local t = tail(e, cf.Position, el.hot .. ">" .. el.a .. ">" .. el.d, 0.7, 0.2)
	return function(at)
		a.CFrame = at * A(0, 0, e.t * 14) * A(-pi / 2, 0, 0)
		t(at.Position)
	end
end
function LOOK.web(e, cf)
	local a, b = e:part("Ball", "f4f4ec", SMOOTH), {}
	for i = 1, 3 do b[i] = e:part("Block", "ffffff", SMOOTH, 0.25) end
	local t = tail(e, cf.Position, "ffffff>d8d8d0", 0.6, 0.35, 1)
	return function(at)
		a.Size, a.CFrame = ONE * 0.9, at
		for i, q in b do q.Size, q.CFrame = V(0.12, 2.6, 0.12), at * A(0, 0, e.t * 8 + i * pi / 3) end
		t(at.Position)
	end
end
M.LOOK = LOOK

-- чем снаряд заканчивает: искры своей стихии, sh — осколки
local NATIVE = { firearrow = "fire", fireball = "fire", icearrow = "cold", icelance = "cold", poisonarrow = "poison", spit = "poison", stormorb = "light", spark = "light", phantom = "void", hammer = "holy" }
local function splash(kind: string, p: Vector3, el: string, r: number, hit: boolean, dir: Vector3)
	local c = EL[el] or EL.phys
	F.burst("flare", p, 1, { s = 3.5 + r, c = c.hot })
	if el == "phys" then
		F.burst("spark", p, 6, { c = "ffffff>ffd090", v = 0.6, dir = -dir, spread = 60 })
		if not hit then F.burst("dust", p, 3, { s = 1.6, v = 0.4 }) end
		return
	end
	F.burst("spark", p, 8, { c = c.hot .. ">" .. c.b, v = 0.6 })
	F.burst("glow", p, 1, { s = 6 + r, c = c.a })
	F.flash(p, c.a, 14, 1.5, 0.2)
	if el == "fire" then F.burst("flame", p, 6, { s = 2.6, c = "fff3a8>ff8a1a>c82a06" })
	elseif el == "cold" then
		F.burst("snow", p, 8, { s = 1.6 })
		S.chunks(p, 4, { mesh = "Gem_04", c = { "e8faff", "9adcff" }, mat = NEON, s = { 0.3, 0.8 }, v = { 6, 13 }, up = { 6, 14 }, life = 0.6 })
	elseif el == "light" then F.burst("zap", p, 2, { s = 4, c = "ffffff>ffe25a" })
	elseif el == "poison" then F.burst("drop", p, 9, { s = 1.2, c = "c8ff6a>4aa020" })
	elseif el == "holy" then F.burst("mote", p, 8, { s = 1.7, c = "fff6c8>ffc23a" })
	else F.burst("wisp", p, 5, { s = 2.6 }) end
end
local FLY = { arrow = "wind", knife = "wind", throw = "holy", hammer = "holy", bonespear = "shadow", phantom = "shadow", web = "wind", thorn = "wind", shard = "void", powerarrow = "wind", poisonarrow = "poison", spit = "poison" }
local HIGH = 2.9 -- высота полёта над землёй

local function finish(s, x: number?, z: number?, hit)
	list[s.id] = nil
	s.done = true
	if x then s.p = V(x, F.y(x, z :: number, s.p.Y - HIGH) + HIGH, z) end
	-- тело ставим в последнюю точку, чтобы хвост дотянулся, и сразу гасим
	s.step(CFrame.lookAt(s.p, s.p + s.d), 0)
	if x then splash(s.fx, s.p, s.el, s.r, hit, s.d) end
	s.e:stop(0)
end
function M.stop(id, x: number, z: number, hit)
	local s = list[id]
	if s then finish(s, x, z, hit) end
end
function M.turn(id, x: number, z: number, dx: number, dz: number)
	local s = list[id]
	if not s then return end
	s.p, s.d, s.left, s.off, s.idle = V(x, s.p.Y, z), V(dx, 0, dz).Unit, s.range, nil, nil
	F.burst("spark", s.p, 5, { c = EL[s.el].hot .. ">" .. EL[s.el].b, v = 0.5 })
end
--- Ближайший герой к точке: цель самонаведения монстров.
local function heroAt(p: Vector3): Vector3?
	local best, bd = nil, 1e9
	for _, pl in game:GetService("Players"):GetPlayers() do
		local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = (root.Position - p).Magnitude
			if d < bd then best, bd = root.Position, d end
		end
	end
	return best
end
function M.fly(id, fx: string, x: number, y: number, z: number, dx: number, dz: number, speed: number, range: number, r: number, dt: string?, target, color, homing: number?, from: Vector3?)
	if list[id] then finish(list[id]) end
	dt = dt or "phys"
	local look = LOOK[fx] or LOOK.bolt
	local el = NATIVE[fx] or dt :: string
	-- руна сменила стихию — берём её краски
	if NATIVE[fx] and (dt == "fire" or dt == "cold" or dt == "light" or dt == "void") and (NATIVE[fx] == "fire" or NATIVE[fx] == "cold") and dt ~= NATIVE[fx] then
		el = dt :: string
		look = if string.find(fx, "arrow") then arrow(EL[el].hot .. ">" .. EL[el].a .. ">" .. EL[el].d, 0.7, 1.4) else orb(0.6 + r * 0.6, {})
	end
	local d = V(dx, 0, dz)
	d = if d.Magnitude > 0.01 then d.Unit else V(0, 0, -1)
	local p = V(x, F.y(x, z, y) + HIGH, z)
	local e = F.new(range / max(1, speed) + 2.5)
	local paint = EL[el] or EL.phys
	if fx == "bolt" and color and dt == "void" then paint = EL.arcane end
	local cf = CFrame.lookAt(p, p + d)
	local s = { id = id, fx = fx, p = p, d = d, v = speed, left = range, range = range, r = r, el = if EL[el] then el else "phys", e = e, target = target, homing = homing or 0, off = from and (from - p) or nil, t = 0 }
	s.step = look(e, cf, r, paint)
	list[id] = s
	F.cry("fly", FLY[fx] or el, p)
	-- вспышка на выходе
	F.burst("flare", from or p, 1, { s = 3 + r, c = paint.hot })
	e:on(function(_, dt2)
		if s.done then return end
		s.t += dt2
		if s.homing > 0 then
			local goal
			if s.target then
				local t = Ctl.Entities and Ctl.Entities.get(s.target)
				goal = if t then V(t.x, 0, t.z) else heroAt(s.p)
			elseif Ctl.Entities then
				local t = Ctl.Entities.near(s.p.X + s.d.X * 14, s.p.Z + s.d.Z * 14, 26)
				goal = t and V(t.x, 0, t.z)
			end
			if goal then
				local to = V(goal.X - s.p.X, 0, goal.Z - s.p.Z)
				if to.Magnitude > 0.5 then
					local n = s.d + (to.Unit - s.d) * min(1, s.homing * dt2 * 3)
					if n.Magnitude > 0.05 then s.d = n.Unit end
				end
			end
		end
		local go = min(s.v * dt2, s.left)
		s.left -= go
		local q = s.p + s.d * go
		local ground = F.y(q.X, q.Z, s.p.Y - HIGH) + HIGH
		s.p = V(q.X, s.p.Y + (ground - s.p.Y) * min(1, dt2 * 14), q.Z)
		-- первые мгновения снаряд сходит с руки или тетивы на свой путь
		local at = s.p
		if s.off then
			local k = 1 - s.t / 0.16
			if k <= 0 then s.off = nil else at += s.off * k * k end
		end
		s.step(CFrame.lookAt(at, at + s.d), dt2)
		if s.left <= 0 then
			-- дальность кончилась; брошенное оружие ждёт приказа вернуться
			s.idle = (s.idle or 0) + dt2
			if (fx == "throw" or fx == "hammer") and s.idle < 0.35 then return end
			list[s.id] = nil
			s.done = true
			F.burst("spark", s.p, 3, { c = paint.hot .. ">" .. paint.b, v = 0.4 })
			s.e:stop(0)
		end
	end)
	return s
end
function M.clear() for _, s in list do s.done = true end table.clear(list) end
return M
