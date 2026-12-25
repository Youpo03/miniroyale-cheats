--!nonstrict
--[[ Тела игроков: снаряжение из атрибута Look, позы боя поверх обычной ходьбы, плащ, шаги, питомцы и кукла для окон.
Avatars.get(игрок|uid) → av{player, model, root, hum, look, main, off} · list{игрок→av} · ready — Signal(av): тело собрано
cast(игрок, умение, сек, x, z) · act(игрок, анимация, сек, {x, z, dx, dz, chan}) · stop(игрок) — отпустить луч или вихрь
hand(игрок, "main"|"off") → CFrame ладони (+Y — к острию) · tip(игрок, сторона) → Vector3 острия
doll(look, {uid, class, fx}) → {model, step(t), act(анимация, сек), pose(анимация, доля, приём?), destroy()} — ждёт загрузку внешности
Поза — таблица чисел: градусы суставов, для двуручного оружия — место и направление клинка. Удар всегда на 0.42 времени приёма. ]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data = Ctl.Data
local Kit, Rig, Anim, Monsters = require(S.Models.Kit), require(S.Models.Rig), require(S.Models.Anim), require(S.Models.Monsters)
local Armor, Weapons = require(S.Models.Armor), require(S.Models.Weapons)
local Signal = require(S.Core.Signal)
local sin, cos, min, max, abs, sqrt, exp, clamp, pi = math.sin, math.cos, math.min, math.max, math.abs, math.sqrt, math.exp, math.clamp, math.pi
local atan2, asin, acos, random = math.atan2, math.asin, math.acos, math.random
local CF, V3, angles, ID = CFrame.new, Vector3.new, CFrame.Angles, CFrame.identity
local DEG = pi / 180

local Avatars = { list = {}, ready = Signal.new() }
local list = Avatars.list

---------------------------------------------------------------- поза из чисел
--[[ Большие буквы — правая сторона, малые — левая. T грудь, H голова, A плечо, E локоть, W кисть, L бедро, K колено, F стопа, R и O — поворот и сдвиг таза.
Двуручное: I — доля «руки ведёт оружие», G — где хват (от центра груди), B — {влево, вверх, вокруг клинка}, g — вторая рука на древке (у лука правая на тетиве),
S — сдвиг второй руки по древку, D — натяжение тетивы. m = true — левая рука зеркально правой. +X плеча — вперёд-вверх, +Z правого — наружу, −X груди — наклон вперёд, +Y — влево. ]]
local KEY = { T = 1, H = 2, A = 3, E = 4, W = 5, a = 6, e = 7, w = 8, R = 9, L = 10, K = 11, F = 12, l = 13, k = 14, f = 15, O = 16, G = 17, B = 18 }
local ONE = { I = 55, g = 56, D = 57, S = 58 }
local N = 58
local GROUP = { 1, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 3, 3 } -- грудь, голова, правая рука, левая рука, ноги с тазом
local SWAP = { 1, 2, 6, 7, 8, 3, 4, 5, 9, 13, 14, 15, 10, 11, 12 }
local function P(t)
	local o = table.create(N, false)
	for n, v in t do
		local j = KEY[n]
		if j then
			if type(v) == "number" then v = { v } end
			for i = 1, 3 do o[j * 3 - 3 + i] = v[i] or 0 end
		elseif ONE[n] then o[ONE[n]] = v end
	end
	if t.m then for j = 3, 5 do for i = 1, 3 do local v = o[j * 3 - 3 + i] o[j * 3 + 6 + i] = if v and i > 1 then -v else v end end end
	return o
end
local function flip(p)
	local o = table.clone(p)
	for j, q in SWAP do
		local i, s = j * 3 - 3, q * 3 - 3
		o[i + 1] = p[s + 1]
		o[i + 2] = p[s + 2] and -p[s + 2]
		o[i + 3] = p[s + 3] and -p[s + 3]
	end
	o[46] = p[46] and -p[46]
	return o
end
--- Стойка: недостающее — ноль; веса {грудь, голова, правая, левая, ноги} — насколько она перекрывает обычную анимацию.
local function ST(w, t)
	local p = P(t)
	for i = 1, N do if p[i] == false then p[i] = 0 end end
	p.w = w
	return p
end
local function join(a, b)
	local o = table.clone(a)
	for k, v in b do o[k] = v end
	return o
end
local LEGS = { L = { -16, 0, 9 }, K = -16, l = { 22, 0, -7 }, k = -30 }
local LUNGE = { L = { -34, 0, 8 }, K = -14, l = { 48, 0, -4 }, k = -52 }
local BACK = { L = { -24, 0, 10 }, K = -34, l = { 26, 0, -8 }, k = -14 }
local DEEP = { L = { -34, 0, 8 }, K = -66, l = { 58, 0, -6 }, k = -84 }
local function on(legs, t) return join(legs, t) end

--- calm — покой, ready — бой, run и rush — то же на бегу.
local STANCE = {}
do
	local calm = { A = { 4, 0, 9 }, E = 24, W = { -34, 0, 0 } }
	local run = { A = { -6, 0, 14 }, E = 42, W = { -40, 0, 0 } }
	local ready = on(LEGS, { T = { -5, -24, 0 }, H = { 3, 21, 0 }, A = { 16, 12, 14 }, E = 68, W = { -28, 0, 0 }, a = { 18, -12, -18 }, e = 58 })
	local rush = { T = { -10, -10, 0 }, A = { -26, 0, 20 }, E = 44, W = { -164, 0, 0 }, a = { 6, 0, -12 }, e = 56 }
	STANCE.one = { calm = ST({ 0, 0, 0.85, 0, 0 }, calm), ready = ST({ 0.85, 0.7, 0.95, 0.75, 0.9 }, ready), run = ST({ 0, 0, 0.55, 0, 0 }, run), rush = ST({ 0.35, 0, 0.8, 0.2, 0 }, rush) }
	STANCE.shield = {
		calm = ST({ 0, 0, 0.85, 0.85, 0 }, join(calm, { a = { 8, -34, -8 }, e = 58 })), ready = ST({ 0.85, 0.7, 0.95, 0.95, 0.9 }, join(ready, { a = { 30, -48, -10 }, e = 76 })),
		run = ST({ 0, 0, 0.55, 0.75, 0 }, join(run, { a = { 10, -34, -10 }, e = 64 })), rush = ST({ 0.35, 0, 0.8, 0.85, 0 }, join(rush, { a = { 26, -46, -12 }, e = 78 })),
	}
	STANCE.tome = {
		calm = ST({ 0, 0, 0.85, 0.8, 0 }, join(calm, { a = { 14, -14, -8 }, e = 62, w = { 20, 0, 0 } })), ready = ST({ 0.85, 0.7, 0.95, 0.95, 0.9 }, join(ready, { a = { 36, -20, -12 }, e = 78, w = { 10, 0, 0 } })),
		run = ST({ 0, 0, 0.55, 0.7, 0 }, join(run, { a = { 10, -16, -10 }, e = 74 })), rush = ST({ 0.35, 0, 0.8, 0.8, 0 }, join(rush, { a = { 22, -18, -12 }, e = 84 })),
	}
	STANCE.dual = {
		calm = ST({ 0, 0, 0.85, 0.85, 0 }, join(calm, { m = true })), run = ST({ 0, 0, 0.55, 0.55, 0 }, join(run, { m = true })),
		ready = ST({ 0.85, 0.7, 0.95, 0.95, 0.9 }, on(LEGS, { T = { -10, -16, 0 }, H = { 7, 14, 0 }, A = { 8, 10, 20 }, E = 76, W = { -26, 0, 0 }, a = { 38, -10, -16 }, e = 58, w = { -36, 0, 0 } })),
		rush = ST({ 0.5, 0, 0.9, 0.9, 0 }, { T = { -18, 0, 0 }, A = { -38, 0, 24 }, E = 26, W = { -146, 0, 0 }, m = true }),
	}
	STANCE.two = {
		calm = ST({ 0, 0, 1, 0, 0 }, { I = 1, G = { 1.15, -0.2, -0.92 }, B = { 4, 122, 0 } }), run = ST({ 0, 0, 1, 0, 0 }, { I = 1, G = { 1.15, -0.2, -0.92 }, B = { 4, 120, 0 } }),
		ready = ST({ 0.85, 0.7, 1, 1, 0.9 }, on(LEGS, { T = { -6, -22, 0 }, H = { 3, 19, 0 }, I = 1, g = 1, G = { 0.1, -0.15, -1.1 }, B = { 12, 52, 0 } })),
		rush = ST({ 0.5, 0.3, 1, 1, 0 }, { T = { -12, -18, 0 }, H = { 4, 12, 0 }, I = 1, g = 1, G = { 0.22, -0.2, -1 }, B = { -72, 40, 0 } }),
	}
	STANCE.pole = {
		calm = ST({ 0, 0, 1, 0, 0 }, { I = 1, G = { 1.55, -0.35, -0.6 }, B = { 0, 88, 0 } }), run = ST({ 0, 0, 0.9, 0, 0 }, { I = 1, G = { 1.5, -0.6, -0.5 }, B = { 4, 26, 0 } }),
		ready = ST({ 0.9, 0.8, 1, 1, 0.9 }, on(LEGS, { T = { -4, -44, 0 }, H = { 3, 40, 0 }, I = 1, g = 1, G = { 0.7, -0.45, -0.4 }, B = { 46, 6, 0 } })),
		rush = ST({ 0.5, 0.3, 1, 1, 0 }, { T = { -12, -28, 0 }, H = { 4, 22, 0 }, I = 1, g = 1, G = { 0.62, -0.45, -0.5 }, B = { 36, 18, 0 } }),
	}
	STANCE.staff = {
		calm = STANCE.pole.calm, run = ST({ 0, 0, 0.9, 0, 0 }, { I = 1, G = { 1.5, -0.55, -0.55 }, B = { 4, 38, 0 } }),
		ready = ST({ 0.85, 0.7, 1, 0.8, 0.9 }, on(LEGS, { T = { -4, -18, 0 }, H = { 3, 16, 0 }, I = 1, G = { 1.1, -0.2, -1.05 }, B = { 6, 74, 0 }, a = { 40, -26, -14 }, e = 70 })),
		rush = ST({ 0.4, 0, 0.95, 0.3, 0 }, { T = { -12, -10, 0 }, I = 1, G = { 1.35, -0.45, -0.75 }, B = { -8, 36, 0 }, a = { 10, 0, -14 }, e = 60 }),
	}
	STANCE.bow = {
		calm = ST({ 0, 0, 0, 0.85, 0 }, { a = { 8, 0, -12 }, e = 28 }), run = ST({ 0, 0, 0, 0.6, 0 }, { a = { -4, 0, -14 }, e = 44 }),
		ready = ST({ 0.8, 0.7, 0.7, 0.95, 0.9 }, on(LEGS, { T = { -4, -34, 0 }, H = { 2, 30, 0 }, A = { 24, 24, 12 }, E = 72, a = { 46, 0, -34 }, e = 28, w = { -8, 0, 0 } })),
		rush = ST({ 0.35, 0, 0, 0.8, 0 }, { T = { -10, -8, 0 }, a = { 16, 0, -20 }, e = 52, w = { -14, 0, 0 } }),
	}
	STANCE.none = { calm = ST({ 0, 0, 0, 0, 0 }, {}), run = ST({ 0, 0, 0, 0, 0 }, {}), rush = ST({ 0, 0, 0, 0, 0 }, {}), ready = ST({ 0.8, 0.6, 0.9, 0.9, 0.9 }, on(LEGS, { T = { -5, -18, 0 }, H = { 2, 16, 0 }, A = { 40, 18, 10 }, E = 98, a = { 54, -18, -12 }, e = 88 })) }
	STANCE.wand = STANCE.one
end

---------------------------------------------------------------- приёмы
--[[ D{ время, поза, ход, … } — ключевые позы по долям приёма; чего в позе нет, берётся из стойки. Ход: o — с размаха, i — с ускорением, s — плавно, l — ровно.
legs — вес ног стоя · full — ноги всегда · aim — поворот груди за целью · trail — след клинка · hand — чьё оружие рубит · hold — где ждать, пока держат луч
turn — обороты тела · len — сколько длится вместе с возвратом (в долях) · roll — кувырок. ]]
local REST = P({})
local function D(t)
	local d = { k = {}, on = {}, legs = t.legs or 1, full = t.full, aim = t.aim or 1, trail = t.trail, hand = t.hand, hold = t.hold, turn = t.turn, len = t.len or 1, roll = t.roll, keep = t.keep }
	local hit = 0.42 -- удар приходится ровно на 0.42 времени приёма: сдвигаем позы, если задан чуть позже
	for i = 1, #t, 3 do if t[i] > 0.42 and t[i] < 0.47 and (t[i + 2] == "i" or t[i + 2] == "l") then hit = t[i] end end
	local function at(v: number): number return if v <= hit then v * 0.42 / hit elseif v < 1 then 0.42 + (v - hit) * 0.58 / (1 - hit) else v end
	if d.trail then d.trail = { at(d.trail[1]), at(d.trail[2]) } end
	for i = 1, #t, 3 do
		local p = P(t[i + 1])
		table.insert(d.k, { t = at(t[i]), p = p, e = t[i + 2] })
		for j = 1, 18 do if p[j * 3 - 2] ~= false then d.on[GROUP[j]] = true end end
		if p[55] then d.on[3] = true end
		if p[56] then d.on[4] = true end
	end
	if not d.keep then table.insert(d.k, { t = d.len, p = REST, e = "s" }) end
	return d
end
local function mirror(d)
	local o = table.clone(d)
	o.k, o.on = {}, { d.on[1], d.on[2], d.on[4], d.on[3], d.on[5] }
	for i, q in d.k do o.k[i] = { t = q.t, p = flip(q.p), e = q.e } end
	o.hand = if d.hand == "both" then "both" else "off"
	o.turn = d.turn and -d.turn
	return o
end
--- Переставить позы готового приёма в другом порядке и времени: {время, приём, номер позы, ход, …}.
local function weave(t)
	local d = D({ trail = t.trail, hand = t.hand, legs = t.legs })
	d.k = {}
	for i = 1, #t, 4 do table.insert(d.k, { t = t[i], p = t[i + 1].k[t[i + 2]].p, e = t[i + 3] }) end
	table.insert(d.k, { t = 1, p = REST, e = "s" })
	d.on = { true, true, true, t[2].on[4] or t[6].on[4], true }
	return d
end

local ACT = {}
do
	-- одноручное: справа налево, обратный, сверху
	local fore = D({ 0.29, on(BACK, { T = { 5, -52, 0 }, H = { 0, 42, 0 }, A = { 98, -26, 66 }, E = 80, W = { 8, 0, -20 } }), "o",
		0.37, on(LUNGE, { T = { -2, -26, 0 }, H = { 2, 20, 0 }, A = { 90, -4, 62 }, E = 12, W = { -84, 0, -84 } }), "i",
		0.45, on(LUNGE, { T = { -10, 34, 0 }, H = { 3, -26, 0 }, A = { 86, 0, -16 }, E = 8, W = { -88, 0, -86 } }), "l",
		0.64, on(LUNGE, { T = { -12, 62, 0 }, H = { 3, -46, 0 }, A = { 56, 36, -46 }, E = 36, W = { -84, 0, -90 } }), "o", trail = { 0.31, 0.6 } })
	local back = D({ 0.27, on(LEGS, { T = { 0, 48, 0 }, H = { 0, -36, 0 }, A = { 82, 48, -40 }, E = 98, W = { -14, 0, 84 } }), "o",
		0.36, on(LUNGE, { T = { -4, 26, 0 }, H = { 2, -20, 0 }, A = { 88, 14, -36 }, E = 30, W = { -84, 0, 86 } }), "i",
		0.45, on(LUNGE, { T = { -8, -16, 0 }, H = { 2, 12, 0 }, A = { 88, 0, 22 }, E = 8, W = { -88, 0, 86 } }), "l",
		0.64, on(BACK, { T = { -4, -50, 0 }, H = { 0, 38, 0 }, A = { 76, -10, 66 }, E = 14, W = { -80, 0, 90 } }), "o", trail = { 0.3, 0.6 } })
	local chop = D({ 0.3, on(BACK, { T = { 16, -16, 0 }, H = { 6, 12, 0 }, A = { 176, 0, 16 }, E = 66, W = { 16, 0, 0 } }), "o",
		0.45, on(LUNGE, { T = { -28, 12, 0 }, H = { 20, -6, 0 }, A = { 64, 0, -10 }, E = 6, W = { -50, 0, 0 } }), "i",
		0.62, on(LUNGE, { T = { -34, 16, 0 }, H = { 24, -8, 0 }, A = { 34, 0, -16 }, E = 12, W = { -46, 0, 0 } }), "o", trail = { 0.32, 0.58 } })
	local cross = D({ 0.3, on(BACK, { T = { 14, 0, 0 }, H = { 4, 0, 0 }, A = { 146, -14, 52 }, E = 74, W = { 10, 0, -40 }, m = true }), "o",
		0.45, on(LUNGE, { T = { -26, 0, 0 }, H = { 18, 0, 0 }, A = { 72, 8, -18 }, E = 10, W = { -60, 0, -64 }, m = true }), "i",
		0.63, on(LUNGE, { T = { -32, 0, 0 }, H = { 22, 0, 0 }, A = { 36, 20, -34 }, E = 26, W = { -50, 0, -80 }, m = true }), "o", trail = { 0.32, 0.6 }, hand = "both" })
	-- двуручное: клинок ведёт обе руки
	local fore2 = D({ 0.3, on(BACK, { T = { 6, -54, 0 }, H = { 0, 42, 0 }, I = 1, g = 1, G = { 0.32, 0.32, -0.85 }, B = { -128, 46, -30 } }), "o",
		0.45, on(LUNGE, { T = { -10, 18, 0 }, H = { 3, -12, 0 }, I = 1, g = 1, G = { 0, 0, -1.25 }, B = { 4, 2, -86 } }), "i",
		0.65, on(LUNGE, { T = { -13, 58, 0 }, H = { 3, -42, 0 }, I = 1, g = 1, G = { -0.3, -0.25, -1 }, B = { 116, -12, -95 } }), "o", trail = { 0.31, 0.62 } })
	local back2 = D({ 0.28, on(LEGS, { T = { -8, 50, 0 }, H = { 3, -36, 0 }, I = 1, g = 1, G = { -0.32, -0.25, -0.98 }, B = { 124, -14, 84 } }), "o",
		0.45, on(LUNGE, { T = { -2, -8, 0 }, H = { 2, 6, 0 }, I = 1, g = 1, G = { 0, 0, -1.25 }, B = { 2, 8, 86 } }), "i",
		0.65, on(BACK, { T = { 6, -52, 0 }, H = { 0, 40, 0 }, I = 1, g = 1, G = { 0.32, 0.28, -0.9 }, B = { -118, 40, 80 } }), "o", trail = { 0.3, 0.62 } })
	local chop2 = D({ 0.3, on(BACK, { T = { 18, -8, 0 }, H = { 5, 6, 0 }, I = 1, g = 1, G = { 0, 1.3, -0.4 }, B = { 0, 138, 0 } }), "o",
		0.45, on(LUNGE, { T = { -34, 6, 0 }, H = { 24, 0, 0 }, I = 1, g = 1, G = { 0, -0.3, -1.2 }, B = { 0, -4, 0 } }), "i",
		0.64, on(LUNGE, { T = { -40, 8, 0 }, H = { 28, 0, 0 }, I = 1, g = 1, G = { 0, -0.4, -1.15 }, B = { 0, -10, 0 } }), "o", trail = { 0.32, 0.6 } })
	local thrust = D({ 0.3, on(BACK, { T = { 2, -60, 0 }, H = { 0, 54, 0 }, I = 1, g = 1, G = { 0.8, -0.35, -0.12 }, B = { 60, 3, 0 }, S = 0.1 }), "o",
		0.44, on(LUNGE, { T = { -16, -6, 0 }, H = { 6, 5, 0 }, I = 1, g = 1, G = { 0.3, -0.05, -1.2 }, B = { 6, 3, 0 }, S = -0.95 }), "i",
		0.6, on(LUNGE, { T = { -18, -2, 0 }, H = { 7, 2, 0 }, I = 1, g = 1, G = { 0.28, -0.05, -1.22 }, B = { 3, 3, 0 }, S = -0.95 }), "o", trail = { 0.33, 0.5 } })
	ACT.swing = { one = { fore, back, chop }, dual = { fore, mirror(fore), cross }, two = { fore2, back2, chop2 }, pole = { thrust, fore2, thrust, back2 }, none = { fore, mirror(fore) } }

	local stab = D({ 0.3, on(BACK, { T = { 2, -54, 0 }, H = { 0, 46, 0 }, A = { -40, 0, 12 }, E = 106, W = { -66, 0, 0 } }), "o",
		0.44, on(LUNGE, { T = { -14, 34, 0 }, H = { 6, -26, 0 }, A = { 90, 0, -10 }, E = 4, W = { -88, 0, 0 } }), "i",
		0.62, on(LUNGE, { T = { -16, 38, 0 }, H = { 7, -28, 0 }, A = { 90, 0, -12 }, E = 4, W = { -88, 0, 0 } }), "o", trail = { 0.34, 0.5 } })
	ACT.stab = { one = stab, two = thrust, dual = weave({ 0.24, stab, 1, "o", 0.38, stab, 2, "i", 0.46, mirror(stab), 1, "o", 0.6, mirror(stab), 2, "i", 0.72, mirror(stab), 3, "o", trail = { 0.28, 0.66 }, hand = "both" }) }
	local mfore = mirror(fore)
	ACT.flurry = {
		one = weave({ 0.12, fore, 1, "o", 0.18, fore, 2, "i", 0.24, fore, 3, "l", 0.31, fore, 4, "o", 0.42, back, 3, "i", 0.48, back, 4, "o", 0.6, fore, 3, "i", 0.66, fore, 4, "o", 0.77, back, 3, "i", 0.84, back, 4, "o", trail = { 0.14, 0.84 } }),
		dual = weave({ 0.12, fore, 1, "o", 0.24, fore, 3, "i", 0.32, mfore, 1, "o", 0.42, mfore, 3, "i", 0.51, fore, 1, "o", 0.62, fore, 3, "i", 0.7, cross, 1, "o", 0.8, cross, 2, "i", 0.88, cross, 3, "o", trail = { 0.14, 0.86 }, hand = "both" }),
		two = weave({ 0.15, fore2, 1, "o", 0.3, fore2, 2, "i", 0.38, fore2, 3, "o", 0.52, back2, 2, "i", 0.6, back2, 3, "o", 0.74, fore2, 2, "i", 0.84, fore2, 3, "o", trail = { 0.17, 0.84 } }),
	}
	ACT.sweep = {
		one = D({ 0.3, on(BACK, { T = { 4, -72, 0 }, H = { 0, 56, 0 }, A = { 94, -20, 84 }, E = 46, W = { 0, 0, -60 }, R = { 0, -18, 0 } }), "o",
			0.37, on(LUNGE, { T = { -2, -38, 0 }, H = { 2, 30, 0 }, A = { 92, 0, 74 }, E = 6, W = { -86, 0, -86 }, R = { 0, -4, 0 } }), "i",
			0.45, on(LUNGE, { T = { -10, 26, 0 }, H = { 3, -20, 0 }, A = { 90, 0, 4 }, E = 2, W = { -88, 0, -86 }, R = { 0, 14, 0 } }), "l",
			0.68, on(LUNGE, { T = { -12, 80, 0 }, H = { 3, -58, 0 }, A = { 84, 24, -52 }, E = 22, W = { -84, 0, -90 }, R = { 0, 34, 0 } }), "o", trail = { 0.3, 0.66 } }),
		two = D({ 0.31, on(BACK, { T = { 4, -74, 0 }, H = { 0, 58, 0 }, I = 1, g = 1, G = { 0.36, 0.05, -0.95 }, B = { -140, 16, -80 }, R = { 0, -18, 0 } }), "o",
			0.45, on(LUNGE, { T = { -12, 22, 0 }, H = { 4, -16, 0 }, I = 1, g = 1, G = { 0, -0.05, -1.28 }, B = { 6, 0, -90 }, R = { 0, 14, 0 } }), "i",
			0.7, on(LUNGE, { T = { -14, 78, 0 }, H = { 4, -56, 0 }, I = 1, g = 1, G = { -0.34, -0.1, -1.02 }, B = { 130, 0, -92 }, R = { 0, 34, 0 } }), "o", trail = { 0.31, 0.68 } }),
	}
	ACT.slam = {
		one = D({ 0.3, on(BACK, { T = { 20, 0, 0 }, H = { 8, 0, 0 }, A = { 178, 0, 2 }, E = 46, W = { 24, 0, 0 }, a = { 172, 0, -2 }, e = 50 }), "o",
			0.42, on(DEEP, { T = { -50, 0, 0 }, H = { 36, 0, 0 }, A = { 66, 0, -14 }, E = 4, W = { -36, 0, 0 }, a = { 72, 0, 18 }, e = 16 }), "i",
			0.66, on(DEEP, { T = { -54, 0, 0 }, H = { 40, 0, 0 }, A = { 58, 0, -14 }, E = 6, W = { -36, 0, 0 }, a = { 64, 0, 18 }, e = 18 }), "o", trail = { 0.31, 0.5 } }),
		two = D({ 0.3, on(BACK, { T = { 20, 0, 0 }, H = { 6, 0, 0 }, I = 1, g = 1, G = { 0, 1.32, -0.35 }, B = { 0, 146, 0 } }), "o",
			0.42, on(DEEP, { T = { -48, 0, 0 }, H = { 34, 0, 0 }, I = 1, g = 1, G = { 0, -0.35, -1.18 }, B = { 0, 8, 0 } }), "i",
			0.68, on(DEEP, { T = { -52, 0, 0 }, H = { 38, 0, 0 }, I = 1, g = 1, G = { 0, -0.4, -1.15 }, B = { 0, 7, 0 } }), "o", trail = { 0.31, 0.52 } }),
	}
	-- удар щитом: левое плечо вперёд
	ACT.bash = { one = D({ 0.28, on(BACK, { T = { -4, 40, 0 }, H = { 0, -32, 0 }, a = { 34, -40, -16 }, e = 112 }), "o",
		0.42, on(LUNGE, { T = { -16, -48, 0 }, H = { 6, 38, 0 }, a = { 86, -58, -4 }, e = 46 }), "i",
		0.62, on(LUNGE, { T = { -18, -52, 0 }, H = { 7, 42, 0 }, a = { 88, -60, -2 }, e = 42 }), "o" }) }
	ACT.throw = {
		one = D({ 0.3, on(BACK, { T = { 14, -48, 0 }, H = { 2, 38, 0 }, A = { 152, -10, 44 }, E = 94, W = { 20, 0, 0 }, a = { 70, 0, -10 }, e = 16 }), "o",
			0.43, on(LUNGE, { T = { -20, 32, 0 }, H = { 8, -24, 0 }, A = { 82, 0, -12 }, E = 6, W = { -70, 0, 0 }, a = { -20, 0, -34 }, e = 30 }), "i",
			0.62, on(LUNGE, { T = { -28, 46, 0 }, H = { 14, -34, 0 }, A = { 42, 10, -28 }, E = 14, W = { -50, 0, 0 }, a = { -30, 0, -34 }, e = 30 }), "o", trail = { 0.32, 0.5 } }),
		two = chop2,
	}
	-- удар с разбега, рывок плечом, скачок
	ACT.dash = {
		one = D({ 0.16, { T = { -30, -26, 0 }, H = { 22, 20, 0 }, A = { -40, 0, 30 }, E = 30, W = { -150, 0, 0 }, a = { 50, -40, -6 }, e = 96, L = { -46, 0, 4 }, K = -30, l = { 74, 0, -4 }, k = -70, O = { 0, -0.35, 0 } }, "o",
			0.62, { T = { -26, -20, 0 }, H = { 20, 16, 0 }, A = { 60, 0, 70 }, E = 40, W = { -40, 0, -60 }, a = { 40, -40, -6 }, e = 90, L = { 60, 0, 4 }, K = -64, l = { -40, 0, -4 }, k = -34, O = { 0, -0.35, 0 } }, "s",
			0.92, on(LUNGE, { T = { -18, 56, 0 }, H = { 8, -40, 0 }, A = { 74, 10, -44 }, E = 16, W = { -66, 0, -88 }, a = { -20, 0, -30 }, e = 30 }), "i", full = true, len = 1.35, trail = { 0.55, 1.05 } }),
		two = D({ 0.16, { T = { -30, -34, 0 }, H = { 22, 26, 0 }, I = 1, g = 1, G = { 0.4, -0.35, -0.85 }, B = { -150, 8, -80 }, L = { -46, 0, 4 }, K = -30, l = { 74, 0, -4 }, k = -70, O = { 0, -0.35, 0 } }, "o",
			0.62, { T = { -26, -40, 0 }, H = { 20, 30, 0 }, I = 1, g = 1, G = { 0.4, -0.2, -0.9 }, B = { -130, 12, -80 }, L = { 60, 0, 4 }, K = -64, l = { -40, 0, -4 }, k = -34, O = { 0, -0.35, 0 } }, "s",
			0.92, on(LUNGE, { T = { -18, 50, 0 }, H = { 8, -36, 0 }, I = 1, g = 1, G = { -0.25, -0.15, -1.08 }, B = { 105, -4, -90 } }), "i", full = true, len = 1.35, trail = { 0.55, 1.05 } }),
	}
	ACT.leap = {
		one = D({ 0.1, on(DEEP, { T = { -36, 0, 0 }, H = { 24, 0, 0 }, A = { -40, 0, 24 }, E = 30, W = { -120, 0, 0 }, a = { -40, 0, -24 }, e = 30 }), "o",
			0.45, { T = { 18, 0, 0 }, H = { -4, 0, 0 }, A = { 176, 0, 4 }, E = 50, W = { 20, 0, 0 }, a = { 168, 0, -4 }, e = 54, L = { 46, 0, 4 }, K = -96, l = { 12, 0, -4 }, k = -80 }, "o",
			0.84, { T = { 10, 0, 0 }, H = { 2, 0, 0 }, A = { 180, 0, 4 }, E = 56, W = { 24, 0, 0 }, a = { 172, 0, -4 }, e = 60, L = { 56, 0, 4 }, K = -70, l = { 30, 0, -4 }, k = -60 }, "s",
			1, on(DEEP, { T = { -52, 0, 0 }, H = { 38, 0, 0 }, A = { 64, 0, -14 }, E = 4, W = { -36, 0, 0 }, a = { 70, 0, 18 }, e = 16 }), "i",
			1.16, on(DEEP, { T = { -54, 0, 0 }, H = { 40, 0, 0 }, A = { 58, 0, -14 }, E = 6, W = { -36, 0, 0 }, a = { 64, 0, 18 }, e = 18 }), "o", full = true, len = 1.4, trail = { 0.86, 1.1 } }),
		two = D({ 0.1, on(DEEP, { T = { -36, 0, 0 }, H = { 24, 0, 0 }, I = 1, g = 1, G = { 0.2, -0.4, -0.95 }, B = { -140, -10, 0 } }), "o",
			0.45, { T = { 18, 0, 0 }, H = { -4, 0, 0 }, I = 1, g = 1, G = { 0, 1.3, -0.4 }, B = { 0, 140, 0 }, L = { 46, 0, 4 }, K = -96, l = { 12, 0, -4 }, k = -80 }, "o",
			0.84, { T = { 12, 0, 0 }, H = { 2, 0, 0 }, I = 1, g = 1, G = { 0, 1.32, -0.35 }, B = { 0, 150, 0 }, L = { 56, 0, 4 }, K = -70, l = { 30, 0, -4 }, k = -60 }, "s",
			1, on(DEEP, { T = { -50, 0, 0 }, H = { 36, 0, 0 }, I = 1, g = 1, G = { 0, -0.35, -1.18 }, B = { 0, 8, 0 } }), "i",
			1.16, on(DEEP, { T = { -54, 0, 0 }, H = { 40, 0, 0 }, I = 1, g = 1, G = { 0, -0.4, -1.15 }, B = { 0, 7, 0 } }), "o", full = true, len = 1.4, trail = { 0.86, 1.1 } }),
	}
	-- сальто назад
	ACT.vault = { one = D({ 0.2, { T = { 20, 0, 0 }, H = { 10, 0, 0 }, A = { 150, 0, 30 }, E = 20, a = { 150, 0, -30 }, e = 20, I = 0, g = 0, L = { 60, 0, 4 }, K = -40, l = { 60, 0, -4 }, k = -40, O = { 0, 0.5, 0 } }, "o",
		0.8, { T = { -34, 0, 0 }, H = { -16, 0, 0 }, A = { 60, 20, 10 }, E = 80, a = { 60, -20, -10 }, e = 80, I = 0, g = 0, L = { 96, 0, 4 }, K = -110, l = { 96, 0, -4 }, k = -110, O = { 0, 0.8, 0 } }, "s",
		1.1, on(DEEP, { T = { -24, 0, 0 }, H = { 18, 0, 0 } }), "o", full = true, len = 1.4, roll = { 1, 0.05, 1.05 } }) }

	-- заклинания: правая рука (жезл, книга, щит, парное), левая ладонь, посох
	local point = D({ 0.28, on(BACK, { T = { 4, -34, 0 }, H = { 0, 28, 0 }, A = { 74, -20, 42 }, E = 98, W = { -10, 0, 0 } }), "o",
		0.42, on(LUNGE, { T = { -10, 26, 0 }, H = { 4, -20, 0 }, A = { 92, 0, -10 }, E = 4, W = { -72, 0, 0 } }), "i",
		0.66, on(LUNGE, { T = { -8, 22, 0 }, H = { 4, -16, 0 }, A = { 94, 0, -8 }, E = 8, W = { -66, 0, 0 } }), "o" })
	local palm = D({ 0.28, on(BACK, { T = { 4, 34, 0 }, H = { 0, -26, 0 }, a = { 62, 24, -36 }, e = 104, w = { 40, 0, 0 } }), "o",
		0.42, on(LUNGE, { T = { -10, -30, 0 }, H = { 4, 24, 0 }, a = { 92, 0, 12 }, e = 4, w = { 80, 0, 0 } }), "i",
		0.66, on(LUNGE, { T = { -8, -26, 0 }, H = { 4, 20, 0 }, a = { 94, 0, 10 }, e = 10, w = { 76, 0, 0 } }), "o" })
	ACT.cast = {
		one = palm, wand = point, shield = point, tome = point, dual = point, bow = point, none = point,
		two = D({ 0.28, on(BACK, { T = { 4, 30, 0 }, H = { 0, -22, 0 }, I = 1, g = 0, G = { 1.05, -0.2, -0.9 }, B = { -10, 70, 0 }, a = { 62, 24, -36 }, e = 104, w = { 40, 0, 0 } }), "o",
			0.42, on(LUNGE, { T = { -10, -30, 0 }, H = { 4, 24, 0 }, I = 1, g = 0, G = { 1.1, -0.3, -0.7 }, B = { -20, 74, 0 }, a = { 92, 0, 12 }, e = 4, w = { 80, 0, 0 } }), "i",
			0.66, on(LUNGE, { T = { -8, -26, 0 }, H = { 4, 20, 0 }, I = 1, g = 0, G = { 1.1, -0.3, -0.7 }, B = { -20, 74, 0 }, a = { 94, 0, 10 }, e = 10, w = { 76, 0, 0 } }), "o" }),
		staff = D({ 0.28, on(BACK, { T = { 6, -38, 0 }, H = { 0, 32, 0 }, I = 1, g = 0, G = { 1.05, 0.1, -0.5 }, B = { 10, 106, 0 }, a = { 70, -30, 0 }, e = 74 }), "o",
			0.42, on(LUNGE, { T = { -14, 24, 0 }, H = { 6, -18, 0 }, I = 1, g = 0, G = { 0.5, 0.2, -1.4 }, B = { -10, 34, 0 }, a = { 10, 0, -50 }, e = 44 }), "i",
			0.68, on(LUNGE, { T = { -12, 20, 0 }, H = { 6, -14, 0 }, I = 1, g = 0, G = { 0.5, 0.2, -1.38 }, B = { -8, 38, 0 }, a = { 12, 0, -48 }, e = 46 }), "o" }),
	}
	ACT.castup = {
		one = D({ 0.26, on(DEEP, { T = { -22, 0, 0 }, H = { -8, 0, 0 }, A = { 44, 30, 4 }, E = 96, W = { -20, 0, 0 }, m = true }), "o",
			0.42, on(LEGS, { T = { 14, 0, 0 }, H = { 26, 0, 0 }, A = { 168, 0, 18 }, E = 8, W = { -30, 0, 0 }, a = { 162, 0, -26 }, e = 10, w = { 30, 0, 0 } }), "i",
			0.74, on(LEGS, { T = { 16, 0, 0 }, H = { 28, 0, 0 }, A = { 164, 0, 26 }, E = 12, W = { -30, 0, 0 }, a = { 158, 0, -34 }, e = 14, w = { 30, 0, 0 } }), "o" }),
		two = D({ 0.26, on(DEEP, { T = { -20, 0, 0 }, H = { -6, 0, 0 }, I = 1, g = 1, G = { 0.2, -0.35, -1.05 }, B = { 0, 74, 0 } }), "o",
			0.42, on(LEGS, { T = { 14, -6, 0 }, H = { 26, 4, 0 }, I = 1, g = 0, G = { 0.75, 1.45, -0.4 }, B = { -4, 88, 0 }, a = { 160, 0, -30 }, e = 12, w = { 30, 0, 0 } }), "i",
			0.74, on(LEGS, { T = { 16, -6, 0 }, H = { 28, 4, 0 }, I = 1, g = 0, G = { 0.78, 1.48, -0.36 }, B = { -4, 92, 0 }, a = { 156, 0, -38 }, e = 16, w = { 30, 0, 0 } }), "o" }),
	}
	ACT.nova = {
		one = D({ 0.28, on(DEEP, { T = { -34, 0, 0 }, H = { -10, 0, 0 }, A = { 74, 58, 0 }, E = 108, W = { 0, 0, 0 }, m = true }), "o",
			0.42, on(LEGS, { T = { 12, 0, 0 }, H = { 16, 0, 0 }, A = { 80, 0, 82 }, E = 8, W = { -60, 0, 0 }, m = true }), "i",
			0.7, on(LEGS, { T = { 10, 0, 0 }, H = { 12, 0, 0 }, A = { 70, 0, 86 }, E = 14, W = { -60, 0, 0 }, m = true }), "o" }),
		two = D({ 0.28, on(LEGS, { T = { 12, 0, 0 }, H = { 6, 0, 0 }, I = 1, g = 1, G = { 0.1, 0.95, -0.8 }, B = { 0, 88, 0 } }), "o",
			0.42, on(DEEP, { T = { -30, 0, 0 }, H = { 20, 0, 0 }, I = 1, g = 1, G = { 0.1, -0.2, -1.2 }, B = { 0, 118, 0 } }), "i",
			0.7, on(DEEP, { T = { -30, 0, 0 }, H = { 22, 0, 0 }, I = 1, g = 1, G = { 0.1, -0.2, -1.2 }, B = { 0, 118, 0 } }), "o" }),
	}
	-- поставить на землю: на колено, левая рука вниз
	local kneel = { L = { -8, 0, 6 }, K = -88, l = { 84, 0, -6 }, k = -92 }
	ACT.place = {
		one = D({ 0.42, on(kneel, { T = { -44, -22, 0 }, H = { 10, 12, 0 }, a = { 64, 0, 6 }, e = 10 }), "o", 0.62, on(kneel, { T = { -48, -24, 0 }, H = { 12, 12, 0 }, a = { 58, 0, 8 }, e = 8 }), "s" }),
		two = D({ 0.42, on(kneel, { T = { -44, -22, 0 }, H = { 10, 12, 0 }, I = 1, g = 0, G = { 1.3, -0.1, -0.7 }, B = { -20, 120, 0 }, a = { 64, 0, 6 }, e = 10 }), "o",
			0.62, on(kneel, { T = { -48, -24, 0 }, H = { 12, 12, 0 }, I = 1, g = 0, G = { 1.3, -0.1, -0.7 }, B = { -20, 124, 0 }, a = { 58, 0, 8 }, e = 8 }), "s" }),
		bow = D({ 0.42, on(kneel, { T = { -44, 22, 0 }, H = { 10, -12, 0 }, A = { 64, 0, -6 }, E = 10, a = { 30, 0, -40 }, e = 40 }), "o", 0.62, on(kneel, { T = { -48, 24, 0 }, H = { 12, -12, 0 }, A = { 58, 0, -8 }, E = 8, a = { 30, 0, -40 }, e = 40 }), "s" }),
	}
	ACT.shout = {
		one = D({ 0.24, on(DEEP, { T = { -26, 0, 0 }, H = { -16, 0, 0 }, A = { 56, 44, 0 }, E = 108, W = { 0, 0, 0 }, m = true }), "o",
			0.42, on(LEGS, { T = { 18, 0, 0 }, H = { 28, 0, 0 }, A = { 166, 0, 26 }, E = 14, W = { -20, 0, 0 }, a = { -8, 0, -52 }, e = 56 }), "i",
			0.78, on(LEGS, { T = { 20, 0, 0 }, H = { 30, 0, 0 }, A = { 164, 0, 30 }, E = 18, W = { -16, 0, 0 }, a = { -12, 0, -56 }, e = 60 }), "s" }),
		none = D({ 0.24, on(DEEP, { T = { -26, 0, 0 }, H = { -16, 0, 0 }, A = { 56, 44, 0 }, E = 108, m = true }), "o", 0.42, on(LEGS, { T = { 18, 0, 0 }, H = { 28, 0, 0 }, A = { -8, 0, 56 }, E = 56, m = true }), "i",
			0.78, on(LEGS, { T = { 20, 0, 0 }, H = { 30, 0, 0 }, A = { -12, 0, 60 }, E = 60, m = true }), "s" }),
		two = D({ 0.24, on(DEEP, { T = { -26, 0, 0 }, H = { -16, 0, 0 }, I = 1, g = 1, G = { 0.2, -0.35, -1 }, B = { 30, 50, 0 } }), "o",
			0.42, on(LEGS, { T = { 18, 0, 0 }, H = { 28, 0, 0 }, I = 1, g = 0, G = { 1.35, 1.45, -0.1 }, B = { 10, 84, 0 }, a = { -8, 0, -52 }, e = 56 }), "i",
			0.78, on(LEGS, { T = { 20, 0, 0 }, H = { 30, 0, 0 }, I = 1, g = 0, G = { 1.4, 1.45, -0.05 }, B = { 14, 86, 0 }, a = { -12, 0, -56 }, e = 60 }), "s" }),
	}
	ACT.guard = {
		one = D({ 0.4, on(DEEP, { T = { -14, 10, 0 }, H = { 10, -6, 0 }, A = { 78, 46, -4 }, E = 78, W = { 0, 0, 0 }, a = { 70, -46, -4 }, e = 84 }), "o", 0.8, on(DEEP, { T = { -16, 10, 0 }, H = { 12, -6, 0 }, A = { 80, 46, -4 }, E = 78, a = { 72, -46, -4 }, e = 84 }), "s", len = 1.6 }),
		two = D({ 0.4, on(DEEP, { T = { -12, 0, 0 }, H = { 10, 0, 0 }, I = 1, g = 1, G = { 0.5, 0.1, -1.1 }, B = { 78, 24, -60 }, S = 1.5 }), "o", 0.8, on(DEEP, { T = { -14, 0, 0 }, H = { 12, 0, 0 }, I = 1, g = 1, G = { 0.5, 0.12, -1.1 }, B = { 78, 24, -60 }, S = 1.5 }), "s", len = 1.6 }),
	}
	-- вращения
	ACT.spin = {
		one = D({ 0.3, on(LEGS, { T = { -8, -10, 0 }, H = { 4, 0, 0 }, A = { 88, 0, 66 }, E = 6, W = { -86, 0, -84 }, a = { 70, 0, -70 }, e = 24 }), "o", 0.7, on(LEGS, { T = { -8, -10, 0 }, H = { 4, 0, 0 }, A = { 88, 0, 66 }, E = 6, W = { -86, 0, -84 }, a = { 70, 0, -70 }, e = 24 }), "s", hold = 0.5, turn = 2, trail = { 0.1, 0.9 }, aim = 0 }),
		dual = D({ 0.3, on(LEGS, { T = { -8, 0, 0 }, H = { 4, 0, 0 }, A = { 88, 0, 68 }, E = 6, W = { -86, 0, -84 }, a = { 88, 0, -68 }, e = 6, w = { -86, 0, -84 } }), "o", 0.7, on(LEGS, { T = { -8, 0, 0 }, H = { 4, 0, 0 }, A = { 88, 0, 68 }, E = 6, W = { -86, 0, -84 }, a = { 88, 0, -68 }, e = 6, w = { -86, 0, -84 } }), "s", hold = 0.5, turn = 2, trail = { 0.1, 0.9 }, hand = "both", aim = 0 }),
		two = D({ 0.3, on(LEGS, { T = { -10, -10, 0 }, H = { 6, 0, 0 }, I = 1, g = 1, G = { 0.12, -0.05, -1.25 }, B = { -24, 0, -90 } }), "o", 0.7, on(LEGS, { T = { -10, -10, 0 }, H = { 6, 0, 0 }, I = 1, g = 1, G = { 0.12, -0.05, -1.25 }, B = { -24, 0, -90 } }), "s", hold = 0.5, turn = 2, trail = { 0.1, 0.9 }, aim = 0 }),
	}
	ACT.spinthrow = { one = D({ 0.24, on(DEEP, { T = { -18, 0, 0 }, H = { 6, 0, 0 }, A = { 70, 60, 0 }, E = 104, W = { 0, 0, 0 }, I = 0, g = 0, m = true }), "o",
		0.42, on(LEGS, { T = { 4, 0, 0 }, H = { 6, 0, 0 }, A = { 88, 0, 78 }, E = 4, W = { -60, 0, 0 }, I = 0, g = 0, m = true }), "i",
		0.7, on(LEGS, { T = { 2, 0, 0 }, H = { 4, 0, 0 }, A = { 74, 0, 84 }, E = 12, W = { -50, 0, 0 }, I = 0, g = 0, m = true }), "o", turn = 1, trail = { 0.26, 0.6 }, hand = "both", aim = 0 }) }
	ACT.beam = {
		one = D({ 0.35, on(LUNGE, { T = { -10, -8, 0 }, H = { 5, 6, 0 }, A = { 92, 0, -14 }, E = 6, W = { -74, 0, 0 }, a = { 90, 0, 18 }, e = 14, w = { 76, 0, 0 } }), "o", 0.65, on(LUNGE, { T = { -10, -8, 0 }, H = { 5, 6, 0 }, A = { 92, 0, -14 }, E = 6, W = { -74, 0, 0 }, a = { 90, 0, 18 }, e = 14, w = { 76, 0, 0 } }), "s", hold = 0.5 }),
		two = D({ 0.35, on(LUNGE, { T = { -10, -34, 0 }, H = { 5, 30, 0 }, I = 1, g = 1, G = { 0.35, -0.1, -1.1 }, B = { 36, 10, 0 } }), "o", 0.65, on(LUNGE, { T = { -10, -34, 0 }, H = { 5, 30, 0 }, I = 1, g = 1, G = { 0.35, -0.1, -1.1 }, B = { 36, 10, 0 } }), "s", hold = 0.5 }),
	}

	-- лук: левая рука держит лук на цель, правая тянет тетиву до щеки
	local aimL = { L = { -14, -30, 14 }, K = -14, l = { 20, 0, -8 }, k = -22 }
	local function shot(up, chest, head)
		local a = { 90 + up, 0, -70 }
		return D({ 0.12, on(aimL, { T = { chest * 0.6, -58, 0 }, H = { head * 0.6, 52, 0 }, a = { 80 + up * 0.8, 0, -58 }, e = 14, g = 1, D = 0.02, A = { 70, 0, 20 }, E = 90 }), "o",
			0.36, on(aimL, { T = { chest, -74, 0 }, H = { head, 66, 0 }, a = a, e = 2, g = 1, D = 1, A = { 78, 0, 60 }, E = 130 }), "s",
			0.42, on(aimL, { T = { chest, -76, 0 }, H = { head, 68, 0 }, a = a, e = 2, g = 1, D = 1, A = { 78, 0, 70 }, E = 126 }), "l",
			0.47, on(aimL, { T = { chest, -72, 0 }, H = { head, 64, 0 }, a = { 86 + up, 0, -70 }, e = 6, g = 0, D = 0, A = { 80, 0, 80 }, E = 104 }), "o",
			0.7, on(aimL, { T = { chest, -66, 0 }, H = { head, 60, 0 }, a = { 86 + up, 0, -66 }, e = 8, g = 0, D = 0, A = { 70, 0, 74 }, E = 90 }), "s" })
	end
	ACT.bow = { one = point, bow = shot(0, -2, 2) }
	ACT.bowup = { one = ACT.castup.one, bow = shot(48, 16, 14) }

	-- кувырок, гибель, подъём
	local ball = { T = { -44, 0, 0 }, H = { -30, 0, 0 }, A = { 58, 40, 6 }, E = 112, W = { 0, -80, 0 }, a = { 58, -40, -6 }, e = 112, w = { 0, 80, 0 }, I = 0, g = 0, L = { 108, 0, 8 }, K = -122, l = { 108, 0, -8 }, k = -122, O = { 0, -0.95, 0 } }
	ACT.dodge = { one = D({ 0.18, ball, "o", 0.72, ball, "s", 1, on(DEEP, { T = { -30, 0, 0 }, H = { 20, 0, 0 } }), "o", full = true, len = 1.3, roll = { -1, 0, 0.95 }, aim = 0 }) }
	ACT.death = { one = D({ 0.28, { T = { -30, 10, 0 }, H = { -26, 0, 0 }, A = { 20, 0, 14 }, E = 40, W = { -60, 0, 0 }, a = { 30, 0, -14 }, e = 50, I = 0, g = 0, L = { 40, 0, 8 }, K = -96, l = { 20, 0, -8 }, k = -86, F = 0, f = 0, O = { 0, -0.9, 0 } }, "s",
		0.72, { T = { 8, 6, 0 }, H = { 14, 20, 0 }, A = { 10, 0, 84 }, E = 16, W = { -90, 0, 0 }, a = { 6, 0, -66 }, e = 34, w = { -90, 0, 0 }, I = 0, g = 0, L = { 34, 0, 14 }, K = -46, l = { 6, 0, -12 }, k = -8, R = { 84, 0, 0 }, O = { 0, -1.42, 0.3 } }, "i",
		1, { T = { 2, 6, 0 }, H = { 2, 32, 0 }, A = { 2, 0, 80 }, E = 14, W = { -90, 0, 0 }, a = { 2, 0, -62 }, e = 30, w = { -90, 0, 0 }, I = 0, g = 0, L = { 24, 0, 14 }, K = -40, l = { 2, 0, -12 }, k = -4, R = { 88, 0, 0 }, O = { 0, -1.52, 0.3 } }, "o", full = true, keep = true, aim = 0 }) }
	ACT.rise = { one = D({ 0.3, { T = { -36, 0, 0 }, H = { -8, 0, 0 }, A = { -34, 0, 24 }, E = 20, W = { -40, 0, 0 }, a = { -34, 0, -24 }, e = 20, I = 0, g = 0, L = { 70, 0, 10 }, K = -80, l = { 40, 0, -10 }, k = -60, R = { 34, 0, 0 }, O = { 0, -1.35, 0.2 } }, "s",
		0.62, { T = { -30, 0, 0 }, H = { 16, 0, 0 }, A = { 30, 0, 10 }, E = 40, W = { -30, 0, 0 }, a = { 58, 0, 4 }, e = 30, I = 0, g = 0, L = { -8, 0, 6 }, K = -88, l = { 84, 0, -6 }, k = -92, R = { 0, 0, 0 }, O = { 0, -1.1, 0 } }, "s", full = true, aim = 0 }) }
end
local FALL = { shield = "one", tome = "one", wand = "one", dual = "one", none = "one", bow = "one", pole = "two", staff = "two" }
local function choose(name: string, set: string, i: number)
	local q = ACT[name] or ACT.swing
	local d = q[set] or q[FALL[set]] or q.one
	return if d[1] then d[(i - 1) % #d + 1] else d
end
-- питьё: только левая рука и голова, поверх остального
local SIP = { a = { 104, -44, 0 }, e = 116, w = { -10, 0, 0 } }

local EASE = {
	o = function(u) return 1 - (1 - u) ^ 3 end, i = function(u) return u ^ 2.4 end, l = function(u) return u end, s = function(u) return u * u * (3 - 2 * u) end,
}

---------------------------------------------------------------- скелет R15
local PARTS = { "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LowerTorso", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }
local UP = { 9, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 11, 9, 13, 14 }
local ORDER = { 9, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15 }
local BONE = {}
for i, n in PARTS do BONE[n] = i end
local GRIP = CF(0, -0.15, 0) * angles(-pi / 2, 0, 0)
-- суставы обычного тела: место в родителе и в самой части (для куклы без внешности игрока)
local JOINT = {
	{ 0, 0.2, 0, 0, -0.8, 0 }, { 0, 0.8, 0, 0, -0.5, 0 }, { 1, 0.56, 0, -0.5, 0.39, 0 }, { 0, -0.33, 0, 0, 0.26, 0 }, { 0, -0.5, 0, 0, 0.13, 0 }, { -1, 0.56, 0, 0.5, 0.39, 0 }, { 0, -0.33, 0, 0, 0.26, 0 }, { 0, -0.5, 0, 0, 0.13, 0 },
	{ 0, -0.35, 0, 0, -0.2, 0 }, { 0.5, -0.2, 0, 0, 0.42, 0 }, { 0, -0.4, 0, 0, 0.38, 0 }, { 0, -0.55, 0, 0, 0.1, 0 }, { -0.5, -0.2, 0, 0, 0.42, 0 }, { 0, -0.4, 0, 0, 0.38, 0 }, { 0, -0.55, 0, 0, 0.1, 0 },
}
local function measure(sk)
	for _, s in { 3, 6 } do
		local u, v = (sk.c1i[s] * sk.c0[s + 1]).Position, (sk.c1i[s + 1] * sk.c0[s + 2]).Position
		local a, b = u.Y * v.Y + u.Z * v.Z, u.Z * v.Y - u.Y * v.Z
		local c1 = sk.c1i[s + 2]:Inverse()
		sk[s] = { u = u, v = v, k = u:Dot(u) + v:Dot(v), x = u.X * v.X, a = atan2(b, a), r = max(1e-4, sqrt(a * a + b * b)), c1 = c1, hw = c1.Position }
	end
	sk.k = (sk[3].u.Magnitude + sk[3].v.Magnitude) / 1.63
	sk.l1 = abs((sk.c1i[10] * sk.c0[11]).Position.Y)
	sk.l2 = abs((sk.c1i[11] * sk.c0[12]).Position.Y) + 0.25 * sk.k
	return sk
end
local function gripOf(model, side: string): CFrame
	local h = model and model:FindFirstChild(side .. "Hand")
	local a = h and h:FindFirstChild(side .. "GripAttachment")
	return if a then a.CFrame else GRIP
end
--- Суставы модели (Motor6D старых тел и AnimationConstraint новых). nil — тело ещё не всё пришло.
local function skeleton(model)
	local sk = { c0 = {}, c1i = {}, joint = {}, part = {} }
	for _, d in model:GetDescendants() do
		local c = d.ClassName
		if c == "Motor6D" or c == "AnimationConstraint" then
			local p, c0, c1
			if c == "Motor6D" then p, c0, c1 = d.Part1, d.C0, d.C1
			elseif d.Attachment0 and d.Attachment1 then p, c0, c1 = d.Attachment1.Parent, d.Attachment0.CFrame, d.Attachment1.CFrame end
			local i = p and p.Parent == model and BONE[p.Name]
			if i and not sk.joint[i] then sk.joint[i], sk.part[i], sk.c0[i], sk.c1i[i] = d, p, c0, c1:Inverse() end
		end
	end
	for i = 1, 15 do if not sk.joint[i] then return nil end end
	sk.gR, sk.gL = gripOf(model, "Right"), gripOf(model, "Left")
	return measure(sk)
end
local function plain()
	local sk = { c0 = {}, c1i = {}, joint = {}, part = {}, gR = GRIP, gL = GRIP }
	for i, j in JOINT do sk.c0[i], sk.c1i[i] = CF(j[1], j[2], j[3]), CF(-j[4], -j[5], -j[6]) end
	return measure(sk)
end

--- Поворот, при котором опущенная рука смотрит вдоль d.
local function toward(d: Vector3): CFrame return angles(atan2(-d.Z, -d.Y), 0, asin(clamp(d.X, -1, 1))) end
--- Обратная кинематика руки s (3 правая, 6 левая): кисть в hand (в осях груди) → повороты плеча, локтя и кисти.
local function reach(sk, s: number, hand: CFrame, twist: number)
	local c0, c1i, b = sk.c0, sk.c1i, sk[s]
	local w = c0[s]:PointToObjectSpace(hand * b.hw)
	local d2 = max(w:Dot(w), 1e-4)
	local el = angles(b.a + acos(clamp(((d2 - b.k) / 2 - b.x) / b.r, -1, 1)), 0, 0)
	local l = b.u + el * b.v
	local sh = toward(w / sqrt(d2)) * angles(0, twist, 0) * toward(l.Unit):Inverse()
	local low = c0[s] * sh * c1i[s] * c0[s + 1] * el * c1i[s + 1] * c0[s + 2]
	return sh, el, (low:Inverse() * hand * b.c1).Rotation
end
local function palmOf(sk, s: number, T): CFrame
	local c0, c1i = sk.c0, sk.c1i
	return c0[s] * T[s] * c1i[s] * c0[s + 1] * T[s + 1] * c1i[s + 1] * c0[s + 2] * T[s + 2] * c1i[s + 2]
end

---------------------------------------------------------------- расчёт позы
local PULL = 1.75 -- ход тетивы, студы
local function body(sk)
	return {
		sk = sk, set = "none", kind = nil, n = table.create(N, 0), st = table.create(N, 0), from = table.create(N, 0), T = table.create(15, ID), base = table.create(15, ID), last = {},
		w = { 0, 0, 0, 0, 0 }, sw = { 0, 0, 0, 0, 0 }, ready = 0, fight = 0, move = 0, phase = 0, t = random() * 9, spin = 0, roll = 0, lx = 0, lz = -1, aim = 0, turnTo = 0, kick = 0, stop = 0, combo = 0, sip = nil, k = 0, dur = 1, shaft = 0, str = 0, draw = 0,
	}
end
local function begin(b, name: string, sec: number, i: number?)
	local d = choose(name, b.set, i or 1)
	local f = b.from
	table.move(b.n, 1, N, 1, f)
	for j = 25, 27 do f[j] = (f[j] + 180) % 360 - 180 end
	b.act, b.name, b.k, b.dur, b.spin, b.roll, b.held = d, name, 0, max(0.08, sec), 0, 0, false
	return d
end
--- Числа позы на этот кадр: стойка между покоем, боем и бегом, поверх — приём.
local function track(b, dt: number)
	local set = STANCE[b.set] or STANCE.none
	b.t += dt
	local c, r, u, q = set.calm, set.ready, set.run, set.rush
	local f, m = b.ready, b.move
	local st, n, w, sw = b.st, b.n, b.w, b.sw
	for i = 1, N do
		local x = c[i] + (r[i] - c[i]) * f
		st[i] = x + (u[i] + (q[i] - u[i]) * f - x) * m
	end
	for i = 1, 5 do
		local x = c.w[i] + (r.w[i] - c.w[i]) * f
		sw[i] = x + (u.w[i] + (q.w[i] - u.w[i]) * f - x) * m
	end
	-- дыхание и покачивание на бегу
	local br = sin(b.t * 1.7) * (1 - m)
	st[1] += br * 1.1
	st[7] += br * 1.6
	st[16] += br * 1.6
	st[50] += br * 0.02 + sin(b.phase * 2) * 0.05 * m
	st[53] += br * 1.2 + sin(b.phase * 2 + 0.7) * 3 * m
	local d = b.act
	local rate, aim = 9, 0
	if d then
		if b.stop > 0 then
			b.stop -= dt
			b.k += dt * 0.12 / b.dur
		else b.k += dt / b.dur end
		if d.hold and b.chan and b.k > d.hold then b.k, b.held = d.hold, true end
		local k, keys = b.k, d.k
		local i, prev, nxt = 1, nil, keys[1]
		while nxt and k >= nxt.t do
			prev = nxt
			i += 1
			nxt = keys[i]
		end
		if not nxt and not d.keep then
			b.act, b.spin, b.roll, d = nil, 0, 0, nil
			table.move(st, 1, N, 1, n)
		else
			local pa, t0 = if prev then prev.p else b.from, if prev then prev.t else 0
			local pb = if nxt then nxt.p else pa
			local x = if nxt then EASE[nxt.e]((k - t0) / (nxt.t - t0)) else 1
			for j = 1, N do
				local v0, v1 = pa[j], pb[j]
				if v0 == false then v0 = st[j] end
				if v1 == false then v1 = st[j] end
				n[j] = v0 + (v1 - v0) * x
			end
			local last = not d.keep and nxt == keys[#keys]
			rate, aim = if last then 9 else 24, if last then d.aim * (1 - x) else d.aim
			for j = 1, 5 do
				if d.on[j] and not (last and x > 0.35) then sw[j] = if j == 5 then (if d.full then 1 else d.legs * (1 - m)) elseif j == 2 then 0.9 else 1 end
			end
			if d.turn then
				if d.hold and b.chan then b.spin = (b.spin + dt * 360 * d.turn) % 360
				else
					b.held = false
					b.spin = if d.hold and b.wasChan then b.spin * (1 - x) else 360 * d.turn * (if d.hold then min(1, k / 0.8) else EASE.s(clamp((k - 0.12) / 0.62, 0, 1)))
				end
			end
			if d.roll then
				local a, e = d.roll[2], d.roll[3]
				b.roll = d.roll[1] * 360 * clamp((k - a) / (e - a), 0, 1)
			end
		end
	else
		table.move(st, 1, N, 1, n)
	end
	-- вес меняется плавно: вошли в приём — быстро, вышли — мягко
	local s = 1 - exp(-rate * dt)
	for i = 1, 5 do w[i] += (sw[i] - w[i]) * s end
	b.aim += (b.turnTo * aim - b.aim) * (1 - exp(-16 * dt))
	b.kick *= exp(-9 * dt)
	n[1] += b.kick * 16
	n[2] += b.aim * 0.8
	n[5] += b.aim * 0.3
	if b.held then n[1] += sin(b.t * 31) * 0.7 n[7] += sin(b.t * 37) * 0.9 end
	-- ноги: таз опускается так, чтобы опорная стопа осталась на земле, стопы ровно
	if not (d and d.full) or n[47] == 0 then
		local sk = b.sk
		local h1, k1, h2, k2 = n[28] * DEG, n[31] * DEG, n[37] * DEG, n[40] * DEG
		local e1 = cos(n[30] * DEG) * (sk.l1 * cos(h1) + sk.l2 * cos(h1 + k1))
		local e2 = cos(n[39] * DEG) * (sk.l1 * cos(h2) + sk.l2 * cos(h2 + k2))
		n[47] -= (sk.l1 + sk.l2 - max(e1, e2)) / sk.k
		n[34] = clamp(-(n[28] + n[31]), -45, 60)
		n[43] = clamp(-(n[37] + n[40]), -45, 60)
	end
	b.draw = n[57]
end
--- Числа → повороты суставов b.T поверх base; вторая рука — на древке, у лука правая — на тетиве.
local function shape(b, base)
	local n, w, T, sk = b.n, b.w, b.T, b.sk
	local k = sk.k
	for j = 1, 15 do
		local wt = w[GROUP[j]]
		if wt > 0.002 then
			local i = j * 3 - 3
			local q
			if j == 9 then
				q = CF(n[46] * k, n[47] * k, n[48] * k) * angles(n[25] * DEG, (n[26] + b.spin) * DEG, n[27] * DEG)
				if b.roll ~= 0 then q *= CFrame.fromAxisAngle(V3(-b.lz, 0, b.lx), b.roll * DEG) end
			else q = angles(n[i + 1] * DEG, n[i + 2] * DEG, n[i + 3] * DEG) end
			-- кисть у обычной анимации почти не участвует: оружие держим точно
			if j == 5 or j == 8 then wt = min(1, wt * 3) end
			T[j] = if wt > 0.998 then q else base[j]:Lerp(q, wt)
		else T[j] = base[j] end
	end
	local I = n[55]
	if I > 0.01 and b.two and w[3] > 0.01 then
		local hand = CF(n[49] * k, n[50] * k, n[51] * k) * angles(0, n[52] * DEG, 0) * angles(n[53] * DEG, 0, 0) * angles(0, 0, n[54] * DEG) * angles(-pi / 2, 0, 0) * sk.gR:Inverse()
		local x, y, z = reach(sk, 3, hand, 0.35)
		local v = I * w[3]
		if v > 0.998 then T[3], T[4], T[5] = x, y, z else
			T[3], T[4], T[5] = T[3]:Lerp(x, v), T[4]:Lerp(y, v), T[5]:Lerp(z, min(1, v * 2))
		end
	end
	local g = n[56] * (if b.sip then 0 else 1)
	if g > 0.01 then
		if b.bow then
			local bw = palmOf(sk, 6, T) * sk.gL
			local p = bw * V3(0, 0, b.str + n[57] * PULL * k)
			local x, y, z = reach(sk, 3, CFrame.fromMatrix(p, bw.XVector, bw.ZVector, -bw.YVector) * CF(-sk.gR.Position), 0.9)
			T[3], T[4], T[5] = T[3]:Lerp(x, g), T[4]:Lerp(y, g), T[5]:Lerp(z, g)
		elseif b.two then
			local wp = palmOf(sk, 3, T) * sk.gR
			local up = wp.YVector
			local p = wp * V3(0, b.shaft + n[58], 0)
			local to = sk.c0[6].Position - p
			to -= up * to:Dot(up)
			to = if to.Magnitude > 0.05 then to.Unit else wp.ZVector
			local x, y, z = reach(sk, 6, CFrame.fromMatrix(p, up:Cross(to), up, to) * sk.gL:Inverse(), -0.35)
			g *= w[4]
			T[6], T[7], T[8] = T[6]:Lerp(x, g), T[7]:Lerp(y, g), T[8]:Lerp(z, g)
		end
	end
	if b.sip then
		local q = b.sip
		local v = min(1, q.t / 0.14) * min(1, (q.len - q.t) / 0.18)
		T[6], T[7], T[8] = T[6]:Lerp(q.p[1], v), T[7]:Lerp(q.p[2], v), T[8]:Lerp(q.p[3], v)
		T[2] = T[2]:Lerp(angles(0.42, 0, 0), v * 0.9)
	end
end
local function sipping(b, sec: number)
	b.sip = { t = 0, len = sec, p = { angles(SIP.a[1] * DEG, SIP.a[2] * DEG, 0), angles(SIP.e * DEG, 0, 0), angles(SIP.w[1] * DEG, 0, 0) } }
end

---------------------------------------------------------------- плащ
--- Три звена на «петлях»: угол назад a, в сторону s. rest — места звеньев в покое (в осях груди), half — половины высоты.
local function cape(rest, half)
	local c = { h = {}, half = half, o = { rest[1], rest[2], rest[3] }, a = { 0, 0, 0 }, v = { 0, 0, 0 }, s = 0, t = random() * 6 }
	local top = {}
	for i = 1, 3 do top[i] = rest[i] * CF(0, half[i], 0) end
	c.h[1] = top[1]
	for i = 2, 3 do c.h[i] = top[i - 1]:ToObjectSpace(top[i]) end
	return c
end
local SHARE = { 0.55, 0.3, 0.25 }
local function flow(c, fwd: number, side: number, vy: number, dt: number)
	c.t += dt
	local lift = clamp(atan2(fwd, 17) + max(0, -vy) * 0.02, -0.06, 1.25)
	local gust = 0.018 + abs(fwd) * 0.0045
	c.s += (clamp(side * 0.016, -0.35, 0.35) - c.s) * (1 - exp(-6 * dt))
	local f
	for i = 1, 3 do
		local to = lift * SHARE[i] + sin(c.t * (2.2 + abs(fwd) * 0.42) - i * 1.1) * gust * i
		c.v[i] += ((to - c.a[i]) * (90 - i * 16) - c.v[i] * 11) * dt
		c.a[i] = clamp(c.a[i] + c.v[i] * dt, -0.08, 1.4)
		local turn = angles(-c.a[i], 0, c.s * (if i == 1 then 0.5 else 0.3))
		f = if i == 1 then c.h[1] * turn else f * c.h[i] * turn
		c.o[i] = f * CF(0, -c.half[i], 0)
	end
end

---------------------------------------------------------------- вид: разбор и оружие
local SLOTS = { "main", "off", "chest", "helm", "boots", "gloves", "belt", "cloak", "amulet", "ring1", "ring2", "relic" }
local HIDE = { Hat = "helm", Hair = "helm", Front = "chest", Shoulder = "chest", Jacket = "chest", Sweater = "chest", Shirt = "chest", TShirt = "chest", Back = "cloak", Waist = "belt", LeftShoe = "boots", RightShoe = "boots" }
local SHAFT = { greatsword = -0.55, greataxe = -0.9, hammer = -0.9, scythe = -1.15, spear = 1.25, staff = -0.95 }
local function decode(look)
	if type(look) == "table" then return look end
	if type(look) ~= "string" or look == "" then return {} end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, look)
	return if ok and type(t) == "table" then t else {}
end
local function sign(v): string
	if type(v) ~= "table" or not Data.bases[v.b] then return "" end
	local g = v.g
	return `{v.b}|{v.r}|{v.u}|{v.st}|{v.up}|{v.tm}|{g and g["1"]}|{g and g["2"]}|{g and g["3"]}|{g and g["4"]}`
end
local function kindOf(v): string? local b = v and Data.bases[v.b] and Weapons.resolve(v) return b and b.kind end
--- Как герой держится с таким оружием.
local function setOf(b, main, off)
	local k, o = kindOf(main), kindOf(off)
	b.kind, b.two, b.bow, b.shaft = k, SHAFT[k] ~= nil, k == "bow", SHAFT[k] or 0
	b.set = if k == "bow" then "bow" elseif k == "spear" then "pole" elseif k == "staff" then "staff" elseif b.two then "two"
		elseif o == "shield" then "shield" elseif o == "tome" then "tome" elseif k and o and o ~= "quiver" then "dual" elseif k == "wand" then "wand" elseif k then "one" else "none"
end
local SHIELD = CFrame.fromMatrix(V3(-0.62, -0.42, 0), V3(0, -1, 0), V3(0, 0, -1), V3(1, 0, 0)) -- щит на предплечье лицом наружу
--- Куда крепится: номер части и место рукояти в ней.
local function mount(sk, slot: string, kind: string, cloak: boolean?): (number, CFrame)
	if kind == "bow" then return 8, sk.gL
	elseif kind == "quiver" then return 1, CF(0.3 * sk.k, 0.05, (if cloak then 1.35 else 1) * sk.k) * angles(0, 0, 0.42)
	elseif kind == "shield" then return 7, SHIELD
	elseif slot == "off" then return 8, sk.gL end
	return 5, sk.gR
end
local function rich(): boolean return not Ctl.State or Ctl.State.setting("quality", "auto") ~= "low" end

--- Стрела на тетиве: древко (по оси Z вперёд), наконечник, оперение. Первое — главное, остальные приварены к нему.
local function arrowParts(parent, color)
	local s = Kit.part(parent, V3(0.07, 0.07, 2.9), ID, "c9b48a", Enum.Material.Wood, { shadow = false, name = "Arrow" })
	local h = Kit.part(parent, V3(0.16, 0.05, 0.36), CF(0, 0, -1.55), color, Enum.Material.Metal, { shadow = false, name = "Arrow" })
	local f1 = Kit.part(parent, V3(0.3, 0.03, 0.5), CF(0, 0, 1.1), color, Enum.Material.Fabric, { shadow = false, name = "Arrow" })
	local f2 = Kit.part(parent, V3(0.03, 0.3, 0.5), CF(0, 0, 1.1), color, Enum.Material.Fabric, { shadow = false, name = "Arrow" })
	return { s, h, f1, f2 }
end
local function weld(a, b, c0: CFrame)
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = a, b, c0
	w.Parent = b
	b.Anchored, b.Massless, b.CanCollide, b.CanTouch, b.CanQuery = false, true, false, false, false
	return w
end
--- Живая тетива (два луча к пальцам) и стрела.
local function stringBow(av, m, h)
	local s = m:FindFirstChild("String")
	av.str = s and s:GetAttribute("Z") or 0.3
	if not s then return end
	local q = s.Size.Y / 2
	local top, bot, nock = Kit.attach(h, CF(0, q, av.str), "StrT"), Kit.attach(h, CF(0, -q, av.str), "StrB"), Kit.attach(h, CF(0, 0, av.str), "Nock")
	for _, a in { top, bot } do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.Width0, b.Width1, b.FaceCamera, b.Segments = a, nock, 0.06, 0.06, true, 1
		b.Color, b.Transparency = ColorSequence.new(s.Color), NumberSequence.new(0)
		b.LightEmission, b.LightInfluence = if s.Material == Enum.Material.Neon then 1 else 0, if s.Material == Enum.Material.Neon then 0 else 1
		b.CurveSize0, b.CurveSize1 = 0, 0
		b.Parent = h
	end
	s.Transparency = 1
	local parts = arrowParts(m, s.Color)
	local w = weld(h, parts[1], CF(0, 0, av.str - 1.45))
	for i = 2, #parts do weld(parts[1], parts[i], parts[i].CFrame) end
	for _, p in parts do p.Transparency = 1 end
	av.bowFx = { nock = nock, weld = w, parts = parts, shown = false, d = -1 }
end
local function trail(m, h, glow)
	local a, b = h:FindFirstChild("A0"), h:FindFirstChild("A1")
	if not a or not b then return nil end
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Lifetime, t.LightEmission, t.LightInfluence, t.FaceCamera = a, b, 0.17, 0.55, 0.3, false
	t.Color = ColorSequence.new(Kit.shade(glow, 0.45), glow)
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.35, 0.75), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new(1, 0.35)
	t.Enabled = false
	t.Parent = h
	return t
end
local function armUp(av, slot: string, look)
	local base, _, paint, glow = Weapons.resolve(look)
	local m = Weapons.build(look, { fx = rich() })
	local sk = av.sk
	local i, c0 = mount(sk, slot, base.kind, av.gear.cloak ~= nil)
	m.Name = "Gear_" .. slot
	m:PivotTo(sk.part[i].CFrame * c0)
	local h = Weapons.weld(m)
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1, w.C0 = "Hold", sk.part[i], h, c0
	w.Parent = h
	if slot == "main" then av.bowFx = nil end
	if base.kind == "bow" then stringBow(av, m, h)
	elseif rich() and base.cat == "weapon" then av.trails[slot] = trail(m, h, Kit.hex(glow or paint or "e8eef8")) end
	m.Parent = av.model
	return m
end

---------------------------------------------------------------- тело в мире
local function hideOwn(av) -- своя одежда не торчит из доспехов
	for _, a in av.model:GetChildren() do
		if a:IsA("Accessory") then
			local ok, kind = pcall(function() return a.AccessoryType.Name end)
			local slot = ok and HIDE[kind]
			local h = a:FindFirstChild("Handle")
			if slot and h then
				local hide = av.gear[slot] ~= nil
				local was = av.hid[h]
				if hide and was == nil then
					av.hid[h] = h.Transparency
					h.Transparency = 1
				elseif not hide and was ~= nil then
					av.hid[h] = nil
					h.Transparency = was
				end
			end
		end
	end
end
--- Подвижные детали: плащ, реликвия, парящие осколки. Остальные детали группы привариваем к первой — двигаем только её.
local function movers(av, slot: string, items)
	local mv = {}
	if slot == "cloak" then
		local main, rest, half = {}, {}, {}
		for _, e in items do
			local n = tonumber(string.match(e[1].Name, "^Cape(%d)$"))
			if n then main[n], rest[n], half[n] = e[1], e[3], e[1].Size.Y / 2 - 0.05 end
		end
		if main[1] and main[2] and main[3] then
			for _, e in items do
				local n = tonumber(string.match(e[1].Name, "^CapeTrim(%d)$"))
				if n and main[n] then
					local w = e[1]:FindFirstChildOfClass("Weld")
					w.Part0, w.C0 = main[n], rest[n]:ToObjectSpace(e[3])
				end
			end
			av.cape = cape(rest, half)
			av.cape.w = { main[1]:FindFirstChildOfClass("Weld"), main[2]:FindFirstChildOfClass("Weld"), main[3]:FindFirstChildOfClass("Weld") }
		end
	end
	local lead = {}
	for _, e in items do
		local n = e[1].Name
		if n == "Relic" or n == "Float" then
			local key = n .. e[2]
			local w = e[1]:FindFirstChildOfClass("Weld")
			local l = lead[key]
			if l then w.Part0, w.C0 = l.p, l.c0:ToObjectSpace(e[3])
			else
				lead[key] = { p = e[1], c0 = e[3] }
				table.insert(mv, { w = w, c0 = e[3], relic = n == "Relic", ph = random() * 6 })
			end
		end
	end
	av.mv[slot] = if mv[1] then mv else nil
end
local function dress(av, slot: string)
	local v = av.src[slot]
	local old = av.gear[slot]
	av.gear[slot], av.mv[slot] = nil, nil
	if slot == "cloak" then av.cape = nil end
	if slot == "main" or slot == "off" then
		av.trails[slot] = nil
		av[slot] = nil
		setOf(av, av.src.main, av.src.off)
	end
	if v then
		local ok, err = pcall(function()
			if slot == "main" or slot == "off" then
				av.gear[slot] = armUp(av, slot, v)
				av[slot] = av.gear[slot]
			else
				local m, items = Armor.wear(av.model, { [slot] = v }, { fx = rich() })
				m.Name = "Gear_" .. slot
				av.gear[slot] = m
				movers(av, slot, items)
			end
		end)
		if not ok then warn("[Avatars] " .. slot .. ": " .. tostring(err)) end
	end
	if old then old:Destroy() end
	hideOwn(av)
	if slot == "cloak" and av.src.off and kindOf(av.src.off) == "quiver" and av.gear.off then
		local w = av.gear.off.PrimaryPart and av.gear.off.PrimaryPart:FindFirstChild("Hold")
		if w then local _, c0 = mount(av.sk, "off", "quiver", v ~= nil) w.C0 = c0 end
	end
end
local function read(av)
	av.look = decode(av.player:GetAttribute("Look"))
	if not av.sk then return end
	for _, slot in SLOTS do
		local v = av.look[slot]
		local key = sign(v)
		if av.want[slot] ~= key then
			av.want[slot], av.src[slot] = key, if key == "" then nil else v
			av.todo[slot] = true
			av.busy = true
		end
	end
end

local function drop(av)
	for _, c in av.con do c:Disconnect() end
	if av.pet then av.pet.model:Destroy() end
	if av.sk then for _, m in av.gear do m:Destroy() end end
	table.clear(av.con)
	av.pet, av.sk, av.model, av.root, av.hum = nil, nil, nil, nil, nil
end
local function silence(s) if s:IsA("Sound") and (s.Name == "Running" or s.Name == "Landing") then s.Volume = 0 end end
local function attach(av, model): boolean
	local root, hum = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return false end
	local sk = skeleton(model)
	if not sk then return false end
	for k, v in body(sk) do av[k] = v end
	av.model, av.root, av.hum = model, root, hum
	av.want, av.src, av.todo, av.gear, av.mv, av.trails, av.hid = {}, {}, {}, {}, {}, {}, {}
	av.main, av.off, av.cape, av.bowFx, av.busy, av.act, av.chan = nil, nil, nil, nil, false, nil, nil
	av.px, av.pz, av.py, av.dist, av.vy = root.Position.X, root.Position.Z, root.Position.Y, 0, 0
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	for _, s in root:GetChildren() do silence(s) end
	table.insert(av.con, root.ChildAdded:Connect(silence))
	table.insert(av.con, model.ChildAdded:Connect(function(c) if c:IsA("Accessory") then av.fresh = true end end))
	read(av)
	setOf(av, av.src.main, av.src.off)
	local now = av.player:GetAttribute("Dead") == true
	av.dead = now
	if now then
		begin(av, "death", 0.1)
		av.k = 1
	end
	Avatars.ready:Fire(av)
	return true
end
local function add(player)
	if list[player] then return end
	local av = { player = player, uid = player.UserId, con = {}, look = {}, last = {}, born = os.clock() }
	list[player] = av
	player:GetAttributeChangedSignal("Look"):Connect(function() Ctl.guard("Avatars.Look", read, av) end)
	player:GetAttributeChangedSignal("Dead"):Connect(function()
		local dead = player:GetAttribute("Dead") == true
		if dead ~= av.dead then
			av.dead = dead
			if av.sk then
				av.chan, av.sip = nil, nil
				begin(av, if dead then "death" else "rise", if dead then 0.95 else 0.85)
			end
		end
	end)
	player:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = player:GetAttribute("HP") or 100
		if av.sk and av.hp and hp < av.hp - 3 then av.kick, av.fight = 1, 6 end
		av.hp = hp
	end)
end
local function of(p) return list[if type(p) == "number" then Players:GetPlayerByUserId(p) else p] end

---------------------------------------------------------------- для соседей: приёмы и точки
function Avatars.get(player) return of(player) end
--- Начать анимацию. o: x,z — куда целится; dx,dz — направление кувырка; chan — держать до stop().
function Avatars.act(player, anim: string, sec: number?, o: any)
	local av = of(player)
	if not av or not av.sk or av.dead then return end
	o = o or {}
	local now = os.clock()
	if anim == "drink" then
		sipping(av, sec or 0.75)
		av.flask = true
		return
	end
	local i = 1
	if anim == "swing" then
		av.combo = if now - (av.swingT or 0) < 0.9 + (sec or 0.6) then av.combo + 1 else 1
		av.swingT, i = now, av.combo
	end
	av.chan, av.wasChan = o.chan, o.chan
	begin(av, anim, sec or 0.6, i)
	av.actT = now
	if anim ~= "dodge" and anim ~= "vault" and anim ~= "place" then av.fight = 6 end
	local p, cf = av.root.Position, av.root.CFrame
	local dx, dz = o.dx, o.dz
	if not dx and o.x then dx, dz = o.x - p.X, o.z - p.Z end
	av.turnTo = 0
	if dx and dx * dx + dz * dz > 0.01 then
		local l = cf:VectorToObjectSpace(V3(dx, 0, dz)).Unit
		if anim == "dodge" then av.lx, av.lz = l.X, l.Z else av.turnTo = clamp(atan2(-l.X, -l.Z) / DEG, -65, 65) end
	elseif anim == "dodge" then av.lx, av.lz = 0, -1 end
	if anim ~= "dodge" and anim ~= "vault" then av.goal = if o.x then V3(o.x, 0, o.z) else nil else av.goal = nil end
	if anim == "vault" then av.lx, av.lz = 0, -1 end
end
function Avatars.cast(player, skill, sec: number?, x: number?, z: number?)
	local sk = if type(skill) == "table" then skill else Data.skills[skill]
	if not sk then return end
	local keep = sk.type == "beam" or sk.type == "spin"
	local av = of(player)
	if keep and av and av.chan and av.name == sk.anim then return end
	local anim = sk.anim or "cast"
	-- скачок сквозь пространство короче любого замаха: показываем только низкий старт
	Avatars.act(player, anim, if keep then 0.6 else max(sec or 0.5, if sk.type == "blink" then 0.3 else 0.12), { x = x, z = z, chan = keep or nil })
end
function Avatars.stop(player)
	local av = of(player)
	if av and av.chan then
		av.chan = nil
		if av.act and av.act.hold then av.k = max(av.k, av.act.hold) end
	end
end
--- Ладонь: +Y направлен к острию.
function Avatars.hand(player, side: string?): CFrame?
	local av = of(player)
	if not av or not av.sk then return nil end
	local left = side == "off"
	if av.bow then left = not left end
	local p = av.sk.part[if left then 8 else 5]
	return p.CFrame * (if left then av.sk.gL else av.sk.gR)
end
function Avatars.tip(player, side: string?): Vector3?
	local av = of(player)
	if not av or not av.sk then return nil end
	local m = if side == "off" then av.off else av.main
	local h = m and m.PrimaryPart
	local a = h and h:FindFirstChild("Tip")
	if a and not (av.bow and side ~= "off") then return h.CFrame * a.Position end
	local cf = Avatars.hand(player, side)
	return cf and cf.Position
end

---------------------------------------------------------------- шаги
local M = Enum.Material
local FLOOR = {
	[M.Grass] = "grass", [M.LeafyGrass] = "grass", [M.Ground] = "dirt", [M.Mud] = "mud", [M.Sand] = "sand", [M.Sandstone] = "stone", [M.Salt] = "sand", [M.Snow] = "snow", [M.Glacier] = "ice", [M.Ice] = "ice",
	[M.Wood] = "wood", [M.WoodPlanks] = "wood", [M.Metal] = "metal", [M.DiamondPlate] = "metal", [M.CorrodedMetal] = "metal", [M.Foil] = "metal", [M.Water] = "water", [M.Fabric] = "cloth", [M.Carpet] = "cloth", [M.Leather] = "cloth",
}
local down = RaycastParams.new()
down.FilterType = Enum.RaycastFilterType.Exclude
down.IgnoreWater = false
local function footstep(av, dist: number)
	local A = Ctl.Audio
	if not A or not A.play then return end
	local p = av.root.Position
	down.FilterDescendantsInstances = { av.model }
	local hit = Workspace:Raycast(p, V3(0, -4.6 * max(1, av.sk.k), 0), down)
	if not hit then return end
	local own = av.player == Ctl.player
	A.play("step_" .. (FLOOR[hit.Material] or "stone"), hit.Position, { vol = (if own then 0.5 else 0.32) * (0.85 + random() * 0.3), pitch = 0.92 + random() * 0.16 })
	local boots = av.src.boots and Data.bases[av.src.boots.b]
	if boots and (boots.kind == "plate" or boots.kind == "templar") and dist < 45 then A.play("step_plate", hit.Position, { vol = if own then 0.3 else 0.2, pitch = 0.9 + random() * 0.2 }) end
end

---------------------------------------------------------------- питомцы
local HOVER = { flyer = 2.5, eye = 2.4, wraith = 1, dragon = 0 }
local GAIT = { biped = 5.4, quad = 4.4, toad = 6, spider = 5, scorpion = 5, scarab = 3.6, crawler = 4, slime = 4.5, dragon = 9 }
local function petOf(av)
	local s = av.player:GetAttribute("Pet")
	if s == av.petKey then return end
	av.petKey = s
	if av.pet then
		av.pet.model:Destroy()
		av.pet = nil
	end
	local id, lvl = string.match(s or "", "^([%w_]+):?(%d*)$")
	local def = id and Data.pets[id]
	if not def or not av.root then return end
	local ok, t = pcall(Monsters.pet, def)
	if not ok or not t then
		warn("[Avatars] питомец " .. id .. ": " .. tostring(t))
		return
	end
	local size = (def.look and def.look.size or 0.45) * (1 + min(40, tonumber(lvl) or 1) * 0.004)
	local r = t:spawn(size)
	local p = av.root.CFrame * V3(2.6, 0, 2.4)
	local kind = r.info and r.info.kind or t.kind or def.look and def.look.rig
	r.model.Name = "Pet"
	for _, q in r.parts do q.CanCollide, q.CanQuery, q.CanTouch = false, false, false end
	local hover = HOVER[kind] or (def.look and def.look.float) and 1.6 or 0
	av.pet = { r = r, model = r.model, kind = kind, hover = hover, stride = (GAIT[kind] or 4.6) * size, size = size, x = p.X, z = p.Z, y = av.root.Position.Y - 2.4, yaw = 0, v = 0, t = random() * 9, tx = 0, tz = 0, next = 0, side = if av.uid % 2 == 0 then 1 else -1, still = 0, a = { t = 0, move = 0, phase = 0, fly = hover > 0 } }
	r.model.Parent = Ctl.folder("Pets")
end
local function petStep(av, q, dt: number, far: boolean)
	local cf = av.root.CFrame
	local p = cf.Position
	local feet = p.Y - av.sk.sole
	q.t += dt
	local speed = av.speed or 0
	local tx, tz, stay
	if speed > 2 then
		-- в пути: сбоку и чуть позади
		local at = cf * V3(q.side * (2.7 + q.size * 1.5), 0, 2.2)
		tx, tz, q.next, q.still, stay = at.X, at.Z, q.t + 1.2, 0, 0.6
	else
		-- на привале бродит вокруг, садится, оглядывается
		q.still += dt
		if q.t > q.next then
			q.next = q.t + 2.5 + random() * 4.5
			local a, d = random() * 2 * pi, 2.8 + random() * 2.6
			if random() < 0.55 or q.tx == 0 then q.tx, q.tz = cos(a) * d, sin(a) * d end
			q.look = if random() < 0.5 then random() * 2 * pi else nil
		end
		tx, tz, stay = p.X + q.tx, p.Z + q.tz, 0.8
	end
	local dx, dz = tx - q.x, tz - q.z
	local d = sqrt(dx * dx + dz * dz)
	if d > 42 or abs(feet - q.y) > 24 then
		local at = cf * V3(q.side * 2.7, 0, 2.2)
		q.x, q.z, q.y, d, dx, dz, q.v = at.X, at.Z, feet, 0, 0, 0, 0
	end
	local want = if d < stay then 0 else min(d * 2.4, max(speed * 1.3, if speed > 2 then 14 else 5.5))
	q.v += (want - q.v) * (1 - exp(-7 * dt))
	if d > 0.05 and q.v > 0.05 then
		local s = min(d, q.v * dt)
		q.x += dx / d * s
		q.z += dz / d * s
	end
	local face
	if q.v > 0.8 and d > 0.3 then face = atan2(-dx, -dz)
	elseif av.goal and av.fight > 4.5 then face = atan2(q.x - av.goal.X, q.z - av.goal.Z)
	else face = q.look or atan2(q.x - p.X, q.z - p.Z) end
	q.yaw += ((face - q.yaw + pi) % (2 * pi) - pi) * (1 - exp(-(if q.v > 0.8 then 10 else 4) * dt))
	-- высота: земля под лапами, если она рядом с хозяином (в прыжке хозяина питомец остаётся внизу)
	local W = Ctl.World
	local g = W and W.ground and W.ground(q.x, q.z, feet + 2) or feet
	if abs(g - feet) > 14 then g = feet end
	q.y += (g - q.y) * (1 - exp(-14 * dt))
	q.phase = (q.phase or 0) + q.v * dt * 2 * pi / q.stride
	local a = q.a
	a.t, a.phase = q.t, q.phase
	a.move += (min(1, q.v / 7) - a.move) * (1 - exp(-10 * dt))
	a.sleep = if q.still > 26 and q.hover == 0 then min(1, (q.still - 26) / 1.5) else nil
	if far then return end
	local hop = if q.hover == 0 and q.v < 0.4 and a.sleep == nil then max(0, sin((q.t % 6.5) * 7)) * 0.35 * (if q.t % 6.5 < 0.9 and speed < 1 then 1 else 0) else 0
	local bob = if q.hover > 0 then q.hover + sin(q.t * 2.1) * 0.22 else hop
	Rig.apply(q.r, CF(q.x, q.y + bob, q.z) * angles(0, q.yaw, 0) * angles(if q.hover > 0 then -min(0.3, q.v * 0.018) else 0, 0, 0), Anim.pose(q.r, a), true)
end

---------------------------------------------------------------- кадр
local camP, camD = Vector3.zero, Vector3.zAxis
local frame = 0
--- Поза поверх анимации: пишем после Animator и до физики. Чужое значение отличаем от своего прошлого — иначе поправка копилась бы.
local function live(av, dt: number)
	local joint, base, last, T = av.sk.joint, av.base, av.last, av.T
	track(av, dt)
	local w = av.w
	for j = 1, 15 do
		local c = joint[j].Transform
		if c ~= last[j] then base[j] = c end
	end
	shape(av, base)
	local hands = av.sip ~= nil or av.n[56] > 0.01
	for j = 1, 15 do
		if w[GROUP[j]] > 0.002 or (hands and j >= 2 and j <= 8) then
			joint[j].Transform = T[j]
			last[j] = T[j]
		elseif last[j] then
			if joint[j].Transform == last[j] then joint[j].Transform = base[j] end
			last[j] = nil
		end
	end
end
local function presim(dt: number)
	dt = min(dt, 0.1)
	for _, av in list do
		if av.sk and av.root.Parent and (av.near or av.act) then
			if av.sip then
				av.sip.t += dt
				if av.sip.t >= av.sip.len then av.sip = nil end
			end
			Ctl.guard("Avatars.pose", live, av, dt)
		end
	end
end
local function bowStep(av)
	local f = av.bowFx
	local d = av.draw
	-- после выстрела тетива дрожит
	if d < 0.01 and f.d > 0.4 then f.buzz = 0.25 end
	f.d = d
	local z = d * PULL * av.sk.k
	if f.buzz then
		f.buzz -= Ctl.dt or 0.016
		if f.buzz <= 0 then f.buzz = nil else z = sin(f.buzz * 160) * f.buzz * 0.5 end
	end
	if z ~= f.z then
		f.z = z
		f.nock.Position = V3(0, 0, av.str + z)
		f.weld.C0 = CF(0, 0, av.str + z - 1.45)
	end
	local show = d > 0.015 and av.n[56] > 0.5
	if show ~= f.shown then
		f.shown = show
		for _, p in f.parts do p.Transparency = if show then 0 else 1 end
	end
end
local function flaskProp(av)
	local on2 = av.sip ~= nil
	if on2 and not av.bottle then
		local m = Instance.new("Model")
		m.Name = "Gear_flask"
		local g = Kit.part(m, V3(0.5, 0.62, 0.5), ID, "ff5a5a", Enum.Material.Glass, { shape = "Ball", shadow = false, tr = 0.15 })
		local n = Kit.part(m, V3(0.42, 0.2, 0.2), CF(0, 0.4, 0) * angles(0, 0, pi / 2), "e8f0ff", Enum.Material.Glass, { shape = "Cylinder", shadow = false, tr = 0.3 })
		weld(av.sk.part[8], g, CF(0, -0.3, -0.3) * angles(-0.6, 0, 0))
		weld(g, n, CF(0, 0.4, 0) * angles(0, 0, pi / 2))
		m.Parent = av.model
		av.bottle = m
	elseif not on2 and av.bottle then
		av.bottle:Destroy()
		av.bottle = nil
	end
end
local function step(av, dt: number)
	local root = av.root
	local cf = root.CFrame
	local p = cf.Position
	local dx, dz = p.X - av.px, p.Z - av.pz
	local moved = sqrt(dx * dx + dz * dz)
	if moved > 12 then moved, dx, dz = 0, 0, 0 end -- перенос, не бег
	local k = 1 - exp(-14 * dt)
	av.speed = (av.speed or 0) + (moved / dt - (av.speed or 0)) * k
	av.vy += ((p.Y - av.py) / dt - av.vy) * k
	av.px, av.pz, av.py = p.X, p.Z, p.Y
	local far = (p - camP).Magnitude
	av.far = far
	local seen = far < 14 or (p - camP):Dot(camD) > -4
	av.near = seen and far < 170
	av.move += (clamp((av.speed - 1.5) / 6, 0, 1) - av.move) * (1 - exp(-12 * dt))
	av.phase += moved * 2 * pi / 9.5
	av.fight = max(0, av.fight - dt)
	av.ready += ((if av.fight > 0 and not av.dead then 1 else 0) - av.ready) * (1 - exp(-5 * dt))
	-- цель движется относительно тела: грудь продолжает смотреть на неё
	if av.goal and av.act then
		local l = cf:PointToObjectSpace(V3(av.goal.X, p.Y, av.goal.Z))
		if l.X * l.X + l.Z * l.Z > 4 then av.turnTo = clamp(atan2(-l.X, -l.Z) / DEG, -65, 65) end
	end
	-- шаги
	if av.dead or abs(av.vy) > 14 then av.dist = 0
	elseif far < 70 and not (av.act and av.act.roll) then
		av.dist += moved
		if av.dist > 5.1 then
			av.dist = 0
			footstep(av, far)
		end
	end
	if av.near then
		if av.cape and far < 130 then
			local v = cf:VectorToObjectSpace(V3(dx, 0, dz)) / dt
			if v.Magnitude > 60 then v = v.Unit * 60 end
			av.vf = (av.vf or 0) + (-v.Z - (av.vf or 0)) * k
			av.vs = (av.vs or 0) + (v.X - (av.vs or 0)) * k
			flow(av.cape, if av.dead then 0 else av.vf, av.vs, av.vy, dt)
			for i, w in av.cape.w do w.C0 = av.cape.o[i] end
		end
		if far < 90 then
			for _, l in av.mv do
				for _, q in l do
					q.ph += dt
					if q.relic then q.w.C0 = CF(0, sin(q.ph * 1.6) * 0.14, 0) * q.c0 * angles(0, q.ph * 0.7, 0) else q.w.C0 = CF(0, sin(q.ph * 2) * 0.05, 0) * angles(0, q.ph * 1.3, 0) * q.c0 end
				end
			end
		end
		if av.bowFx then bowStep(av) end
		if av.sip or av.bottle then flaskProp(av) end
	end
	local d = av.act
	for slot, t in av.trails do
		local yes = d and d.trail and av.k >= d.trail[1] and av.k <= d.trail[2] and (d.hand == "both" or (d.hand == "off") == (slot == "off")) or false
		if t.Enabled ~= yes then t.Enabled = yes end
	end
end
function Avatars.step(dt: number)
	if dt <= 0 then return end
	frame += 1
	local cam = Workspace.CurrentCamera
	if cam then camP, camD = cam.CFrame.Position, cam.CFrame.LookVector end
	local t0, built = os.clock(), false
	for _, av in list do
		if av.sk then
			if not av.root.Parent then drop(av)
			else
				Ctl.guard("Avatars.body", step, av, dt)
				if av.pet then
					local far = av.far or 0
					local each = if av.player == Ctl.player or far < 50 then 1 elseif far < 110 then 2 else 6
					if (frame + av.uid) % each == 0 then Ctl.guard("Avatars.pet", petStep, av, av.pet, dt * each, not av.near) end
				end
				-- снаряжение: по одной вещи, не дольше 3 мс в кадре на всех
				if av.busy and (not built or os.clock() - t0 < 0.003) then
					av.busy = false
					for _, slot in SLOTS do
						if av.todo[slot] then
							av.todo[slot] = nil
							dress(av, slot)
							built = true
							if os.clock() - t0 > 0.003 then break end
						end
					end
					if next(av.todo) then av.busy = true end
				end
			end
		end
	end
end
function Avatars.slow()
	for player, av in list do
		local c = player.Character
		if av.model ~= c or (av.sk and not av.root.Parent) then
			if av.sk then drop(av) end
			if c and c.Parent and attach(av, c) then av.sk.sole = av.root.Size.Y / 2 + av.hum.HipHeight end
		end
		if av.sk then
			petOf(av)
			if av.fresh then
				av.fresh = nil
				hideOwn(av)
			end
		end
	end
end

---------------------------------------------------------------- кукла для окон
local faces = {} -- uid → модель внешности | false
local function appearance(uid)
	if not uid or uid <= 0 then return nil end
	while faces[uid] == 0 do task.wait(0.05) end -- уже грузится для другой куклы
	if faces[uid] == nil then
		faces[uid] = 0
		local ok, m = pcall(Players.CreateHumanoidModelFromUserIdAsync, Players, uid)
		if ok and m and not m:FindFirstChild("UpperTorso") then -- у игрока старое тело R6: собрать ту же внешность в R15
			m:Destroy()
			ok, m = pcall(function() return Players:CreateHumanoidModelFromDescriptionAsync(Players:GetHumanoidDescriptionFromUserIdAsync(uid), Enum.HumanoidRigType.R15) end)
		end
		faces[uid] = if ok and m then m else false
		if not faces[uid] then task.delay(20, function() faces[uid] = nil end) end
	end
	return faces[uid] or nil
end
--- Запасное тело: простые части в цветах класса.
local function mannequin(class: string?)
	local m = Instance.new("Model")
	local c = Kit.hex(Data.classes[class] and Data.classes[class].color or "6a7a9a")
	local cloth, trousers, skin = Kit.mix(c, "2a2c36", 0.62), Kit.hex("2a2c36"), Kit.hex("e2b18e")
	local out = {}
	for i, n in PARTS do
		local b = Armor.BODY[n]
		local col = if i == 1 or i == 3 or i == 6 then cloth elseif i == 9 or i == 10 or i == 11 or i == 13 or i == 14 then trousers elseif i == 12 or i == 15 then Kit.hex("1c1a1c") else skin
		out[i] = if n == "Head" then Kit.part(m, V3(1.22, 1.2, 1.2), b[2] * angles(0, 0, pi / 2), col, nil, { shape = "Cylinder" }) else Kit.part(m, b[1], b[2], col)
		out[i].Name = n
	end
	-- лицо: глаза и брови, чтобы было видно, куда смотрит
	local face = {}
	for _, x in { -0.24, 0.24 } do
		table.insert(face, Kit.part(m, V3(0.13, 0.27, 0.06), CF(x, 0.06, -0.6), "17141a", nil, { shadow = false, name = "Eye" }))
		table.insert(face, Kit.part(m, V3(0.27, 0.07, 0.06), CF(x, 0.29, -0.6) * angles(0, 0, if x < 0 then -0.12 else 0.12), "3a2a22", nil, { shadow = false, name = "Brow" }))
	end
	return m, out, face
end
--- Одетая кукла. look — таблица или JSON; без вещей — снаряжение класса. Ступни на нуле, лицом в −Z.
function Avatars.doll(look, o)
	o = o or {}
	look = decode(look)
	local class = o.class or look.c
	local looks, any = {}, false
	for _, slot in SLOTS do
		if sign(look[slot]) ~= "" then looks[slot], any = look[slot], true end
	end
	local own = Data.classes[class]
	if not any and own then for slot, b in own.gear do looks[slot] = { b = b, r = 1 } end end
	if o.hideHelm or look.hideHelm then looks.helm = nil end
	if o.hideCloak or look.hideCloak then looks.cloak = nil end

	local src = appearance(o.uid)
	local model, sk, parts, link, off
	local rest = {}
	if src then
		model = src:Clone()
		sk = skeleton(model)
	end
	parts, link, off = {}, {}, {}
	local rootY = 2.35
	local flat, face = {}, nil
	if sk then
		local root, hum = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		rootY = root.Size.Y / 2 + hum.HipHeight
		root.Transparency, root.Anchored, root.CFrame = 1, true, CF(0, rootY, 0)
		hum.DisplayDistanceType, hum.RequiresNeck, hum.BreakJointsOnDeath = Enum.HumanoidDisplayDistanceType.None, false, false
		flat = sk.part
	else
		if model then model:Destroy() end
		model, flat, face = mannequin(class)
		sk = plain()
	end
	model.Name = "Doll"
	local W = {}
	local function solve(T)
		for _, i in ORDER do
			local up = UP[i]
			W[i] = (if up == 0 then CF(0, rootY, 0) else W[up]) * sk.c0[i] * T[i] * sk.c1i[i]
		end
	end
	solve(table.create(15, ID))
	for i, p in flat do
		p.Anchored, p.CanCollide = true, false
		local turn = if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then angles(0, 0, pi / 2) else ID
		p.CFrame = W[i] * turn
		table.insert(parts, p)
		table.insert(link, i)
		table.insert(off, turn)
	end
	for _, p in face or {} do
		table.insert(parts, p)
		table.insert(link, 2)
		table.insert(off, p.CFrame)
	end
	-- украшения внешности: сдвиг от своей части тела; то, что под доспехами, убираем
	for _, a in model:GetChildren() do
		if a:IsA("Accessory") then
			local ok, kind = pcall(function() return a.AccessoryType.Name end)
			local h = a:FindFirstChild("Handle")
			local w = h and h:FindFirstChildWhichIsA("Weld")
			local limb = w and (if w.Part0 == h then w.Part1 else w.Part0)
			local i = limb and BONE[limb.Name]
			if (ok and HIDE[kind] and looks[HIDE[kind]]) or not i then a:Destroy()
			else
				h.Anchored = true
				table.insert(parts, h)
				table.insert(link, i)
				table.insert(off, if w.Part0 == h then w.C1 * w.C0:Inverse() else w.C0 * w.C1:Inverse())
			end
		elseif a:IsA("BaseScript") then a:Destroy() end
	end
	-- детали ставим сами: живой сустав (окно с WorldModel) тянул бы за собой соседние
	for _, j in model:GetDescendants() do if j:IsA("JointInstance") or j:IsA("WeldConstraint") or j.ClassName == "AnimationConstraint" then j:Destroy() end end
	local b = body(sk)
	setOf(b, looks.main, looks.off)
	-- доспехи
	local wear = {}
	for _, slot in SLOTS do if slot ~= "main" and slot ~= "off" then wear[slot] = looks[slot] end end
	local _, items = Armor.wear(model, wear, { fx = o.fx or false })
	local capeAt, capeRest, capeHalf = {}, {}, {}
	for _, e in items do
		local w = e[1]:FindFirstChildOfClass("Weld")
		if w then w:Destroy() end
		e[1].Anchored = true
		local n = tonumber(string.match(e[1].Name, "^Cape(%d)$"))
		if n then capeAt[n], capeRest[n], capeHalf[n] = e[1], e[3], e[1].Size.Y / 2 - 0.05 end
	end
	local cp = if capeAt[1] and capeAt[2] and capeAt[3] then cape(capeRest, capeHalf) else nil
	local relic = {}
	for _, e in items do
		local n = tonumber(string.match(e[1].Name, "^Cape%a*(%d)$"))
		table.insert(parts, e[1])
		if n and cp then
			table.insert(link, 15 + n)
			table.insert(off, capeRest[n]:ToObjectSpace(e[3]))
		else
			table.insert(link, BONE[e[2]])
			table.insert(off, e[3])
			if e[1].Name == "Relic" then table.insert(relic, { #parts, e[3] }) end
		end
	end
	-- оружие
	local string0, arrow
	for _, slot in { "main", "off" } do
		local v = looks[slot]
		if v then
			local base = Weapons.resolve(v)
			local m = Weapons.build(v, { fx = o.fx or false })
			m.Name = "Gear_" .. slot
			local i, c0 = mount(sk, slot, base.kind, looks.cloak ~= nil)
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, p)
					table.insert(link, i)
					table.insert(off, c0 * p.CFrame)
				end
			end
			if base.kind == "bow" then
				local s = m:FindFirstChild("String")
				b.str = s and s:GetAttribute("Z") or 0.3
				if s then string0 = { s, s.Size, s.Color, c0, m } end
			end
			m.Parent = model
		end
	end
	model.PrimaryPart = flat[9]
	local bent -- натянутая тетива куклы: два отрезка и стрела вместо прямой
	local function strung()
		local d = b.draw
		if not string0 or (d < 0.01 and not bent) then return end
		local s, size, col, c0, m = string0[1], string0[2], string0[3], string0[4], string0[5]
		if not bent then
			bent = { Kit.part(m, size, ID, col, s.Material, { shadow = false }), Kit.part(m, size, ID, col, s.Material, { shadow = false }) }
			arrow = arrowParts(m, col)
			for i, p in arrow do rest[i] = p.CFrame end
		end
		local at = W[8] * c0
		local nock = at * V3(0, 0, b.str + d * PULL * sk.k)
		s.Transparency = 1
		for i, y in { size.Y / 2, -size.Y / 2 } do
			local tip = at * V3(0, y, b.str)
			local dir = tip - nock
			bent[i].Size = V3(size.X, size.Z, dir.Magnitude)
			bent[i].CFrame = CFrame.lookAt(nock, tip, at.ZVector) * CF(0, 0, -dir.Magnitude / 2)
		end
		local a = CFrame.fromMatrix(nock, at.XVector, at.YVector, at.ZVector) * CF(0, 0, -1.45)
		for i, p in arrow do
			p.CFrame = a * rest[i]
			p.Transparency = if d > 0.015 and b.n[56] > 0.5 then 0 else 1
		end
	end
	local base = table.create(15, ID)
	base[10], base[13] = angles(0, 0, 0.05), angles(0, 0, -0.05)
	base[12], base[15] = angles(0, 0, -0.05), angles(0, 0, 0.05)
	-- без оружия и у свободной руки — естественный изгиб
	base[3], base[4], base[6], base[7] = angles(0.02, 0, 0.1), angles(0.2, 0, 0), angles(0.02, 0, -0.1), angles(0.2, 0, 0)
	local api: any = { model = model, look = looks, body = b, world = W }
	local function place()
		shape(b, base)
		solve(b.T)
		if cp then for i = 1, 3 do W[15 + i] = W[1] * cp.o[i] end end
		for i, p in parts do p.CFrame = W[link[i]] * off[i] end
		strung()
	end
	local at
	--- Кадр куклы: t — любое растущее время в секундах; не чаще 30 раз в секунду.
	function api.step(t: number)
		local dt = min(0.1, t - (at or t - 1 / 30))
		if dt < 1 / 32 and dt >= 0 then return end
		at = t
		dt = max(dt, 0)
		track(b, dt)
		base[2] = angles(0.02 + sin(b.t * 0.9) * 0.02, sin(b.t * 0.37) * 0.14, 0)
		if cp then flow(cp, 1.5 + sin(b.t * 0.7) * 1.2, sin(b.t * 0.5), 0, dt) end
		for _, q in relic do off[q[1]] = CF(0, sin(b.t * 1.6) * 0.12, 0) * q[2] end
		place()
	end
	function api.act(anim: string, sec: number?, i: number?) begin(b, anim, sec or 0.7, i) b.fight, b.ready = 6, 1 end
	--- Застыть в позе: анимация (или "calm" "ready" "run" "rush"), доля времени, какой из приёмов связки.
	function api.pose(anim: string, k: number?, i: number?)
		b.act, b.ready, b.move, b.t = nil, if anim == "calm" or anim == "run" then 0 else 1, if anim == "run" or anim == "rush" then 1 else 0, 0
		track(b, 10)
		if ACT[anim] then
			begin(b, anim, 1, i)
			local d = b.act
			b.chan = d.hold ~= nil or nil
			track(b, 0.001)
			track(b, k or 0.42)
			for j = 1, 5 do b.w[j] = b.sw[j] end
		end
		if cp then for _ = 1, 40 do flow(cp, if b.move > 0 then 15 else 1.5, 0, 0, 0.05) end end
		place()
	end
	function api.destroy() model:Destroy() end
	api.step(0)
	return api
end

---------------------------------------------------------------- события
local function hero(uid) return Players:GetPlayerByUserId(uid) end
function Avatars.init()
	for _, p in Players:GetPlayers() do add(p) end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(p)
		local av = list[p]
		if av then
			if av.sk then drop(av) end
			list[p] = nil
		end
	end)
	local function recent(p, name)
		local av = list[p]
		return av and av.name == name and os.clock() - (av.actT or 0) < 0.25
	end
	Ctl.ev("cast", function(uid, id, sec, x, z)
		local p = hero(uid)
		if p and p ~= Ctl.player then Avatars.cast(p, id, sec, x, z) end
	end)
	Ctl.ev("swing", function(uid, _, _, _, _, _, _, _, n)
		-- попал: движение на миг вязнет, удар чувствуется
		local av = list[hero(uid)]
		if av and av.act and (n == true or type(n) == "number" and n > 0) then av.stop = 0.055 end
	end)
	Ctl.ev("dash", function(uid, _, _, _, x2, z2, sec)
		local p = hero(uid)
		if p and p ~= Ctl.player and not recent(p, "dash") and not recent(p, "vault") then Avatars.act(p, "dash", sec, { x = x2, z = z2 }) end
	end)
	Ctl.ev("leap", function(uid, _, _, x2, z2, sec)
		local p = hero(uid)
		if p and not recent(p, "leap") then Avatars.act(p, "leap", sec, { x = x2, z = z2 }) end
	end)
	Ctl.ev("flick", function(uid, x, z)
		local p = hero(uid)
		if p then Avatars.act(p, "swing", 0.26, { x = x, z = z }) end
	end)
	Ctl.ev("chan", function(uid, id, yaw)
		local p = hero(uid)
		local av = p and list[p]
		if not av or not av.sk then return end
		local at = av.root.Position
		Avatars.cast(p, id, 0.6, at.X - sin(yaw) * 30, at.Z - cos(yaw) * 30)
	end)
	Ctl.ev("beam", function(uid, yaw)
		local av = list[hero(uid)]
		if av and av.sk and av.chan then
			local at = av.root.Position
			av.goal = V3(at.X - sin(yaw) * 30, 0, at.Z - cos(yaw) * 30)
		end
	end)
	Ctl.ev("chend", function(uid) Avatars.stop(hero(uid)) end)
	Ctl.ev("dodge", function(uid, dx, dz)
		local p = hero(uid)
		if p and not recent(p, "dodge") then Avatars.act(p, "dodge", 0.36, { dx = dx, dz = dz }) end
	end)
	Ctl.ev("drink", function(uid)
		local av = list[hero(uid)]
		if av and av.sk and not av.sip then Avatars.act(av.player, "drink", 0.75) end
	end)
	Ctl.ev("hdie", function(uid)
		local av = list[hero(uid)]
		if av and av.sk and not av.dead then
			av.dead, av.chan = true, nil
			begin(av, "death", 0.95)
		end
	end)
	Ctl.ev("revive", function(uid)
		local av = list[hero(uid)]
		if av and av.sk and av.dead then
			av.dead = false
			begin(av, "rise", 0.85)
		end
	end)
	RunService.PreSimulation:Connect(presim)
end
function Avatars.start()
	Avatars.slow()
end
return Avatars
