--!nonstrict
--[[ Клинки: взмахи-полумесяцы, вихрь, рассечения. Полумесяц рисуют следы (Trail) точек, бегущих по дуге: сектор ровно тот, что у сервера.
	Swing.slash{x, z, yaw, reach, arc (рад), i, c, hot, y, time, tilt, follow=fn→Vector3?}  — i-й взмах серии идёт с другой стороны
	Swing.play(вид, {…то же, color}) — готовые виды: slash heavy holy;  Swing.whirl(откуда, r, цвет) → эффект до stop();  Swing.cut(точка, r, цвет) ]]
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos, min, max, random = math.pi, math.sin, math.cos, math.min, math.max, math.random
local rnd = S.rnd
local W = {}

local EDGE, BODY, VEIL = { { 0, 0 }, { 0.45, 0.15 }, { 1, 1 } }, { { 0, 0.15 }, { 0.5, 0.5 }, { 1, 1 } }, { { 0, 0.55 }, { 0.5, 0.8 }, { 1, 1 } }
local NARROW, HALF = { { 0, 1 }, { 1, 0.1 } }, { { 0, 1 }, { 1, 0.45 } }

function W.slash(o)
	local T, reach, arc = o.time or 0.13, o.reach, o.arc
	local e = F.new(T + 0.03)
	local side = if (o.i or 1) % 2 == 1 then 1 else -1
	local h = o.y or 2.7
	local last = F.at(o.x, o.z, h)
	local turn = A(0, o.yaw, 0) * A(rnd(-0.05, 0.05), 0, side * (o.tilt or 0.2))
	local function point(an: number, r: number): Vector3 return last + turn * V(-sin(an) * r, 0, -cos(an) * r) end
	local a0 = side * arc / 2
	local w = o.w or 1
	-- лезвие, тело и прозрачный веер за ним; каждый следующий уже внутри прошлого
	local L = {
		{ 0.9, 1, e:trail(o.hot or "ffffff", 0.17, point(a0, reach * 0.9), point(a0, reach), { tr = EDGE, w = NARROW, bright = 1.6 }) },
		{ 1 - 0.42 * w, 0.97, e:trail(o.c, 0.2, point(a0, reach * (1 - 0.42 * w)), point(a0, reach * 0.97), { tr = BODY, w = HALF, bright = 1.25 }) },
	}
	if F.k > 0.5 and not F.low then L[3] = { max(0.12, 1 - 0.78 * w), 0.82, e:trail(o.c2 or o.c, 0.15, point(a0, reach * 0.22), point(a0, reach * 0.82), { tr = VEIL, w = HALF }) } end
	local q, tick = 0, 0
	e:on(function(_, dt)
		if q >= 1 then return end
		q = min(1, q + min(dt / T, 0.24)) -- при редких кадрах дуга всё равно остаётся круглой
		if q < 1 then e.life = max(e.life, e.t + 0.03) end
		local pos = o.follow and o.follow()
		if pos then last = pos + V(0, h, 0) end
		local an = a0 * (1 - 2 * (1 - (1 - q) ^ 2.2))
		for _, l in L do l[3].a0.CFrame, l[3].a1.CFrame = CF(point(an, reach * l[1])), CF(point(an, reach * l[2])) end
		tick += dt
		if o.spark and tick > 0.028 then
			tick = 0
			local tip = point(an, reach * 0.94)
			F.burst(o.spark, tip, o.sparks or 3, { c = o.sc or o.c, s = o.ss or 1, dir = turn * V(cos(an) * side, 0.35, -sin(an) * side), spread = 28, v = 0.8 })
		end
	end)
	return e
end

local function ends(o, k: number): Vector3 -- точка внутри сектора
	local f = F.fwd(o.yaw)
	return F.at(o.x + f.X * o.reach * k, o.z + f.Z * o.reach * k)
end
local KIND = {}
function KIND.slash(o)
	o.spark, o.c = "spark", o.color or "dfe8ff"
	W.slash(o)
end
function KIND.heavy(o)
	o.c, o.spark, o.sparks, o.time, o.tilt, o.w = o.color or "ffb070", "spark", 5, 0.15, 0.34, 1.25
	W.slash(o)
	local p = ends(o, 0.75)
	F.after(0.1, function()
		F.burst("ring", F.lay(p.X, p.Z, 0.25), 2, { s = o.reach * 1.9, c = o.c })
		F.burst("dust", p, 9, { s = 3.2, v = 1.2 })
		S.chunks(p, 5, { s = { 0.35, 0.8 }, v = { 6, 14 }, up = { 10, 20 }, life = 0.8 })
	end)
end
function KIND.holy(o)
	o.c, o.c2, o.hot, o.spark, o.sparks, o.sc = "ffd35a", "ff9f2a", "fffdf0", "mote", 5, "fff6c8>ffc23a"
	W.slash(o)
	local p = ends(o, 0.7)
	F.burst("spot", F.lay(p.X, p.Z, 0.2), 1, { s = o.reach * 2.2, c = "ffc650" })
	F.after(0.06, function()
		local f = F.fwd(o.yaw)
		for i = -1, 1 do
			local s = V(-f.Z, 0, f.X) * i * o.reach * 0.38
			F.burst("streak", p + s, 4, { s = 1.7, c = "fff8d8>ffc84a", spread = 7 })
			F.burst("flare", p + s + V(0, 2.4, 0), 1, { s = 3.4 - math.abs(i), c = "fff2b8" })
		end
		F.flash(p + V(0, 3, 0), "ffd668", 22, 2.2, 0.3)
	end)
end
-- оттенки отдельных умений поверх вида
local SKILL = {
	rend = function(o)
		o.c, o.c2, o.hot, o.spark, o.sparks, o.sc, o.ss = "f03a3a", "8a1018", "ffd8d0", "drop", 5, "c01822>5a0810", 1.1
		W.slash(o)
	end,
	viper_strike = function(o)
		o.c, o.c2, o.hot, o.spark, o.sc, o.w = "8aea4a", "3a8a24", "f2ffd0", "drop", "a8f050>3a7a1c", 0.7
		W.slash(o)
		F.burst("wisp", ends(o, 0.7) + V(0, 2.4, 0), 5, { s = 2.4, c = "a8f050>2a5a14" })
	end,
	flurry = function(o)
		o.c, o.c2, o.tilt, o.time, o.w, o.spark = "d8c8ff", "8a78e0", 0.55, 0.1, 0.75, "spark"
		W.slash(o)
	end,
	cleave = function(o)
		o.c, o.c2, o.w, o.time, o.tilt, o.spark = "ffe0b0", "d89a50", 1.2, 0.16, 0.1, "spark"
		W.slash(o)
		F.burst("dust", F.at(o.x, o.z), 8, { s = 3, v = 1.3, spread = 88 })
	end,
	execute = function(o)
		o.color, o.c2, o.hot = "ff4040", "8a1010", "fff0e0"
		KIND.heavy(o)
		local p = ends(o, 0.75)
		F.after(0.1, function()
			F.burst("drop", p + V(0, 2, 0), 12, { s = 1.2, c = "d02028>5a0810" })
			F.flash(p + V(0, 2, 0), "ff5040", 18, 2, 0.22)
		end)
	end,
	shield_bash = function(o)
		o.color = "ffe9b0"
		o.c, o.w, o.time, o.y = "ffe9b0", 0.8, 0.1, 3
		W.slash(o)
		local p = ends(o, 0.6) + V(0, 2.8, 0)
		F.burst("flare", p, 2, { s = 7, c = "fff6d8" })
		F.burst("spark", p, 12, { c = "fff2c8>ffb648", dir = F.fwd(o.yaw), spread = 40 })
		F.burst("ring", F.aim(p, F.fwd(o.yaw)), 2, { s = 9, c = "ffe9b0" })
		F.burst("dust", F.at(o.x, o.z), 5, { s = 2.6 })
	end,
}
--- Взмах по виду (slash heavy holy) или по id умения; color — оттенок.
function W.play(kind: string, o, skill: string?)
	local f = skill and SKILL[skill] or SKILL[kind] or KIND[kind] or KIND.slash
	return f(o)
end

--- Вихрь вокруг героя, пока не остановят: два клинка, ветер, пыль. at() → точка у ног.
function W.whirl(at, r: number, color: string?)
	local e = F.new(math.huge, 0.15, 0.2)
	local c = color or "d8e4ff"
	local p0 = at()
	local tr = {}
	for i = 1, 2 do
		local y = 1.6 + i * 0.9
		tr[i] = { i * pi, y, e:trail("ffffff", 0.2, p0 + V(0, y, 0), p0 + V(0, y, 0), { tr = EDGE, w = NARROW, bright = 1.4 }), e:trail(c, 0.3, p0 + V(0, y, 0), p0 + V(0, y, 0), { tr = BODY, w = HALF }) }
	end
	local dust = e:stream("dust", { at = p0, rate = 26, s = 2.6, v = 1.4, spread = 88 })
	local an, tick = 0, 0
	e:on(function(_, dt)
		local p = at()
		an += min(dt * 15, 0.75)
		tick += dt
		for _, t in tr do
			local a = an + t[1]
			local f = V(-sin(a), 0, -cos(a))
			local y = V(0, t[2] + sin(an * 0.7 + t[1]) * 0.5, 0)
			t[3].a0.CFrame, t[3].a1.CFrame = CF(p + y + f * r * 0.88 * e.a), CF(p + y + f * r * e.a)
			t[4].a0.CFrame, t[4].a1.CFrame = CF(p + y + f * r * 0.42 * e.a), CF(p + y + f * r * 0.96 * e.a)
			if tick > 0.05 then F.burst("spark", p + y + f * r * 0.95, 2, { c = "ffffff>" .. c, dir = V(-cos(a), 0.2, sin(a)), spread = 14, v = 0.7 }) end
		end
		if tick > 0.05 then tick = 0 end
		dust.at.CFrame = CF(p + V(0, 0.4, 0))
	end)
	return e
end
--- Рассечение: тонкие росчерки через круг.
function W.cut(pos: Vector3, r: number, c: string, n: number?)
	local e = F.new(0.26)
	local list = {}
	for i = 1, S.many(n or 3) do
		local an = rnd(0, pi)
		local d = V(sin(an), rnd(-0.12, 0.12), cos(an))
		local mid = pos + V(rnd(-0.5, 0.5) * r, rnd(1, 4.5), rnd(-0.5, 0.5) * r)
		local len = r * rnd(0.7, 1.25)
		list[i] = { e:part("Block", "ffffff"), e:part("Block", c, nil, 0.45), mid, d, len, (i - 1) * 0.025 }
		F.burst("spark", mid, 3, { c = "ffffff>" .. c, dir = d, spread = 10, v = 1.1 })
	end
	e:on(function()
		for _, q in list do
			local t = math.clamp((e.t - q[6]) / 0.18, 0, 1)
			local w = if t <= 0 then 0 else (1 - t) ^ 1.4
			if w < 0.02 then
				q[1].Transparency, q[2].Transparency = 1, 1
			else
				local mid, len = q[3] + q[4] * q[5] * (t - 0.5) * 0.5, q[5] * S.out(min(1, t * 2.4))
				local cf = CFrame.lookAt(mid, mid + q[4])
				q[1].Size, q[1].CFrame, q[1].Transparency = V(0.16 * w, 0.16 * w, len), cf, 0
				q[2].Size, q[2].CFrame, q[2].Transparency = V(0.7 * w, 0.4 * w, len * 0.9), cf, 0.5
			end
		end
	end)
	return e
end
return W
