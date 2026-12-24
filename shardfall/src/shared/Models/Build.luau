--!nonstrict
--[[ Строительные приёмы для мира: треугольники, конусы, двускатные крыши, дома, стены, столбы, вывески.
Все функции получают модель m и CFrame cf; размеры в студах. ]]
local Kit = require(script.Parent.Kit)
local M = Enum.Material
local NEON = M.Neon
local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local pi, sin, cos = math.pi, math.sin, math.cos
local shade = Kit.shade
local B = {}

function B.P(m, x: number, y: number, z: number, cf: CFrame, color, mat, o) return Kit.part(m, V(x, y, z), cf, color, mat, o) end
local P = B.P
--- Модель, стоящая низом на cf.
function B.X(m, name: string, cf: CFrame, o)
	o = o or {}
	if o.base == nil then o.base = true end
	return Kit.mesh(m, name, cf, o)
end
local X = B.X
--- Брусок между точками a и b (в осях cf).
function B.bar(m, cf: CFrame, a: Vector3, b: Vector3, w: number, color, mat, d: number?, o)
	local size, c = Kit.seg(cf * a, cf * b, w, d)
	return Kit.part(m, size, c, color, mat, o)
end
local bar = B.bar
--- Треугольник из двух клиньев (мировые точки).
function B.tri(m, a: Vector3, b: Vector3, c: Vector3, t: number, color, mat, o)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then c, a = a, c elseif acd > bcd and acd > abd then a, b = b, a end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local h = math.abs(ab:Dot(up))
	o = o and table.clone(o) or {}
	o.shape = "Wedge"
	Kit.part(m, V(t, h, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), color, mat, o)
	Kit.part(m, V(t, h, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, mat, o)
end
local tri = B.tri
--- Конус: n граней, цвета чередуются. top — смещение вершины.
function B.cone(m, cf: CFrame, r: number, h: number, n: number, c1, c2, mat, t: number?, top: Vector3?)
	local apex = cf * (V(0, h, 0) + (top or Vector3.zero))
	for i = 0, n - 1 do
		local a0, a1 = i * 2 * pi / n, (i + 1) * 2 * pi / n
		tri(m, cf * V(sin(a0) * r, 0, cos(a0) * r), cf * V(sin(a1) * r, 0, cos(a1) * r), apex, t or 0.35, if i % 2 == 0 then c1 else c2 or c1, mat)
	end
end
function B.cyl(m, cf: CFrame, r: number, h: number, color, mat, o)
	o = o or {}
	o.shape = "Cylinder"
	return Kit.part(m, V(h, r * 2, r * 2), cf * CF(0, h / 2, 0) * A(0, 0, pi / 2), color, mat, o)
end
local cyl = B.cyl
function B.ball(m, cf: CFrame, r, color, mat, o)
	if typeof(r) == "Vector3" then return Kit.mesh(m, "GlowingOrb_05", cf, { size = r * 2, color = color, mat = mat, tr = o and o.tr, name = o and o.name }) end
	o = o or {}
	o.shape = "Ball"
	return Kit.part(m, V(r * 2, r * 2, r * 2), cf, color, mat, o)
end
--- Двускатная крыша: конёк вдоль X; w — длина, d — глубина, h — высота; ряды черепицы внахлёст.
function B.gable(m, cf: CFrame, w: number, d: number, h: number, color, wall, o)
	o = o or {}
	local over, mat = o.over or 1.3, o.mat or M.RoofShingles
	-- чердак
	if wall then for s = -1, 1, 2 do Kit.part(m, V(w, h, d / 2), cf * A(0, if s < 0 then 0 else pi, 0) * CF(0, h / 2, -d / 4), wall, o.wmat or M.Plaster, { shape = "Wedge" }) end end
	local run = d / 2 + over
	local rise = h * run / (d / 2)
	local L, ang = math.sqrt(run * run + rise * rise), math.atan2(rise, run)
	local n = math.max(2, math.floor(L / (o.row or 2.5) + 0.5))
	local len = w + over * 2
	for s = -1, 1, 2 do
		local base = cf * CF(0, h + 0.15, 0) * A(0, if s < 0 then 0 else pi, 0)
		for i = 0, n - 1 do
			local t = (i + 0.5) / n * L
			P(m, len, 0.42, L / n + 0.55, base * A(-ang, 0, 0) * CF(0, 0.12, -t) * A(-0.07, 0, 0), shade(color, if (i + s) % 2 == 0 then 0.04 else -0.05), mat)
		end
		if o.beam then
			for e = -1, 1, 2 do bar(m, cf, V(e * (len / 2 + 0.05), h + 0.35, 0), V(e * (len / 2 + 0.05), h - rise + 0.2, s * run), 0.42, o.beam, M.WoodPlanks, 0.8) end
		end
	end
	P(m, len + 0.3, 0.6, 0.9, cf * CF(0, h + 0.5, 0), shade(color, -0.25), mat)
end
--- Окно с тёплым светом.
function B.window(m, cf: CFrame, w: number, h: number, frame, lit)
	P(m, w + 0.6, h + 0.6, 0.3, cf, frame, M.Wood)
	P(m, w, h, 0.36, cf, lit or "ffcf7a", if lit == false then M.Glass else NEON, { tr = if lit == false then 0.2 else 0.12, shadow = false })
	P(m, 0.18, h, 0.46, cf, frame, M.Wood, { shadow = false })
	P(m, w, 0.18, 0.46, cf, frame, M.Wood, { shadow = false })
	P(m, w + 1, 0.3, 0.8, cf * CF(0, -h / 2 - 0.35, -0.2), frame, M.Wood)
end
function B.lamp(m, cf: CFrame, color, range: number?, k: number?)
	local p = X(m, "Lantern_01", cf, { base = false, s = 1, color = "3a3430", mat = M.Metal })
	local g = Kit.mesh(m, "GlowingOrb_05", cf * CF(0, -0.15, 0), { size = V(0.55, 0.75, 0.55), color = color or "ffc870", mat = NEON, name = "Glow" })
	if range ~= 0 then Kit.light(g, color or "ffc070", range or 16, k or 1) end
	return p
end
--- Вывеска на кронштейне: gem flask sword coin mug book paw.
local SIGN = { gem = function(m, c) Kit.mesh(m, "Gem_02", c, { size = V(0.9, 1.3, 0.5), color = "5ac8ff", mat = NEON }) end, flask = function(m, c) Kit.mesh(m, "Potion_02", c, { size = V(0.9, 1.4, 0.5), color = "6ae08a", mat = NEON }) end,
	sword = function(m, c) Kit.mesh(m, "Hammer_Small_01", c, { size = V(0.4, 1.5, 0.9), color = "d0d4dc", mat = M.Metal }) end, coin = function(m, c) Kit.part(m, V(0.3, 1.2, 1.2), c * A(0, pi / 2, 0), "ffcf4a", M.Foil, { shape = "Cylinder" }) end,
	mug = function(m, c) Kit.part(m, V(1, 0.8, 0.5), c * A(0, 0, pi / 2), "c89048", M.Wood, { shape = "Cylinder" }) Kit.part(m, V(0.9, 0.3, 0.55), c * CF(0, 0.6, 0), "fff4e0", M.SmoothPlastic) end,
	book = function(m, c) Kit.mesh(m, "Book_01", c * A(0, pi / 2, 0), { size = V(0.5, 1.3, 1), color = "7a4ab0", mat = M.Leather }) end }
function B.sign(m, cf: CFrame, kind: string, wood)
	bar(m, cf, V(0, 1.4, 0), V(0, 1.4, -3), 0.3, wood or "4a3524", M.Wood)
	P(m, 0.35, 2.2, 2.4, cf * CF(0, 0.1, -1.7), "6a4a2e", M.WoodPlanks)
	P(m, 0.3, 2.5, 2.7, cf * CF(0, 0.1, -1.7), wood or "3a2a1c", M.Wood)
	for _, x in { -0.32, 0.32 } do if SIGN[kind] then SIGN[kind](m, cf * CF(x, 0.1, -1.7) * A(0, pi / 2, 0)) end end
end
function B.smoke(m, cf: CFrame, s: number?, color)
	s = s or 1
	local p = P(m, 0.3, 0.3, 0.3, cf, "808080", nil, { tr = 1, shadow = false, name = "Smoke" })
	Kit.emitter(p, { tex = "smoke", colors = { color or "b8b0a8", color or "d8d4d0" }, size = { 1.2 * s, 5 * s }, tr = { { 0, 0.72 }, { 0.3, 0.6 }, { 1, 1 } }, life = { 4, 6 }, rate = 3, speed = { 2 * s, 3.5 * s }, spread = 8, acc = { 0.6, 0, 0.3 }, light = 0.1, influence = 1 })
	return p
end
function B.chimney(m, cf: CFrame, h: number, color)
	P(m, 2, h, 2, cf * CF(0, h / 2, 0), color or "8a6a5a", M.Brick)
	P(m, 2.6, 0.6, 2.6, cf * CF(0, h, 0), shade(color or "8a6a5a", -0.2), M.Slate)
	B.smoke(m, cf * CF(0, h + 0.6, 0))
end
--[[ Фахверковый дом лицом −Z. q: w, d, f этажей, h высота этажа, roof, wall, beam, base (цвета), chimney, sign, door, gab — фронтон на улицу, dark — без света, stone — первый этаж каменный ]]
function B.house(m, cf: CFrame, q)
	local w, d, h, f = q.w or 14, q.d or 12, q.h or 9, q.f or 1
	local beam, wall, base = q.beam or "4a3626", q.wall or "e4d8bc", q.base or "8a8478"
	local lit = if q.dark then false else nil
	P(m, w + 1.2, 1.4, d + 1.2, cf * CF(0, 0.7, 0), base, M.Cobblestone)
	local y = 1.4
	local ww, dd = w, d
	for i = 1, f do
		if i > 1 then
			ww, dd = w + 1.8, d + 1.8
			P(m, ww + 0.3, 0.8, dd + 0.3, cf * CF(0, y + 0.1, 0), beam, M.WoodPlanks)
			for _, x in { -ww / 2 + 1, ww / 2 - 1 } do bar(m, cf, V(x * 0.98, y - 2, -d / 2), V(x * 0.98, y, -dd / 2), 0.5, beam, M.Wood) end
		end
		local stone = i == 1 and q.stone
		P(m, ww, h, dd, cf * CF(0, y + h / 2, 0), if stone then q.stone else wall, if stone then M.Cobblestone else M.Plaster)
		if not stone then
			for _, x in { -1, 1 } do for _, z in { -1, 1 } do P(m, 0.9, h, 0.9, cf * CF(x * (ww / 2 - 0.3), y + h / 2, z * (dd / 2 - 0.3)), beam, M.Wood) end end
			P(m, ww + 0.24, 0.6, dd + 0.24, cf * CF(0, y + h - 0.3, 0), beam, M.Wood)
			if i > 1 or not q.stone then
				for _, x in { -1, 1 } do
					bar(m, cf, V(x * (ww / 2 - 0.8), y + 0.3, -dd / 2 - 0.02), V(x * (ww / 2 - 3.4), y + h - 0.6, -dd / 2 - 0.02), 0.5, beam, M.Wood, 0.3)
					bar(m, cf, V(x * (ww / 2 - 0.8), y + 0.3, dd / 2 + 0.02), V(x * (ww / 2 - 3.4), y + h - 0.6, dd / 2 + 0.02), 0.5, beam, M.Wood, 0.3)
				end
			end
		else
			P(m, ww + 0.5, 0.7, dd + 0.5, cf * CF(0, y + h - 0.35, 0), shade(q.stone, -0.2), M.Slate)
		end
		-- окна
		local fx = if i == 1 then { -ww * 0.31, ww * 0.31 } else (if ww > 17 then { -ww * 0.33, 0, ww * 0.33 } else { -ww * 0.22, ww * 0.22 })
		for _, x in fx do B.window(m, cf * CF(x, y + h * 0.55, -dd / 2 - 0.05), 2.1, 2.7, beam, lit) end
		for _, s in { -1, 1 } do B.window(m, cf * CF(s * (ww / 2 + 0.05), y + h * 0.55, 0) * A(0, s * -pi / 2, 0), 2, 2.6, beam, if i == 1 and s > 0 then false else lit) end
		if i == f then B.window(m, cf * CF(0, y + h * 0.55, dd / 2 + 0.05) * A(0, pi, 0), 2, 2.6, beam, lit) end
		y += h
	end
	-- дверь
	local dw = q.door or 3.8
	P(m, dw + 1.1, 7.5, 0.6, cf * CF(0, 1.4 + 3.6, -d / 2 - 0.05), beam, M.Wood)
	Kit.mesh(m, "Door_01", cf * CF(0, 1.4 + 3.4, -d / 2 - 0.35), { size = V(dw, 6.8, 0.6), color = "7a5230", mat = M.WoodPlanks })
	P(m, dw + 1.6, 0.5, 2, cf * CF(0, 0.9, -d / 2 - 1.4), base, M.Slate)
	P(m, dw + 2, 0.5, 3, cf * CF(0, 0.35, -d / 2 - 1.9), base, M.Slate)
	B.lamp(m, cf * CF(dw / 2 + 1.4, 7, -d / 2 - 0.8), nil, q.light or 15)
	-- крыша
	local rh = q.rh or math.min(ww, dd) * 0.52
	local top = cf * CF(0, y, 0)
	if q.gab then
		B.gable(m, top * A(0, pi / 2, 0), dd, ww, rh * 1.1, q.roof or "8a4a34", wall, { beam = beam })
		B.window(m, top * CF(0, rh * 0.42, -dd / 2 - 0.05), 1.7, 2, beam, lit)
	else
		B.gable(m, top, ww, dd, rh, q.roof or "8a4a34", wall, { beam = beam })
	end
	if q.chimney then B.chimney(m, top * CF(ww * 0.3, rh * 0.2, dd * 0.18), rh + 2.2, q.brick) end
	if q.sign then B.sign(m, cf * CF(-dw / 2 - 1.9, 8.4, -d / 2), q.sign, beam) end
	return y, rh
end
--- Круглая башня: r, h, цвет, крыша {цвет, высота}.
function B.round(m, cf: CFrame, r: number, h: number, color, mat, o)
	o = o or {}
	cyl(m, cf, r + 0.7, 1.6, shade(color, -0.12), M.Slate)
	cyl(m, cf * CF(0, 1.6, 0), r, h - 1.6, color, mat)
	for _, y in o.bands or { h * 0.5 } do cyl(m, cf * CF(0, y, 0), r + 0.25, 0.7, shade(color, -0.18), M.Slate) end
	cyl(m, cf * CF(0, h - 0.4, 0), r + 0.8, 1, shade(color, -0.12), M.Slate)
	if o.roof then
		B.cone(m, cf * CF(0, h + 0.5, 0), r + 1.7, o.rh or r * 1.9, o.n or 12, o.roof, shade(o.roof, -0.12), M.RoofShingles, 0.5)
		B.ball(m, cf * CF(0, h + (o.rh or r * 1.9) + 0.7, 0), 0.5, "e0b850", M.Foil)
	else
		local n = o.n or 10
		for i = 0, n - 1 do P(m, r * 2 * pi / n * 0.55, 1.8, 1, cf * A(0, i * 2 * pi / n, 0) * CF(0, h + 1.4, -r - 0.2), color, mat) end
	end
end
--- Знамя на шесте или на стене.
function B.banner(m, cf: CFrame, color, h: number?, trim, wall: boolean?)
	h = h or 9
	if not wall then
		P(m, 0.4, h, 0.4, cf * CF(0, h / 2, 0), "5a4330", M.Wood)
		B.ball(m, cf * CF(0, h + 0.2, 0), 0.35, trim or "e0b850", M.Foil)
	end
	local z = if wall then -0.25 else -0.35
	P(m, 3.2, 0.3, 0.3, cf * CF(0, h - 0.8, z), "5a4330", M.Wood)
	local L = h * 0.5
	P(m, 2.7, L, 0.12, cf * CF(0, h - 0.9 - L / 2, z), color, M.Fabric, { name = "Cloth" })
	tri(m, cf * V(-1.35, h - 0.9 - L, z), cf * V(1.35, h - 0.9 - L, z), cf * V(0, h - 2.4 - L, z), 0.12, color, M.Fabric)
	P(m, 2.72, 0.35, 0.18, cf * CF(0, h - 1.5, z), trim or "e0b850", M.Fabric)
	Kit.mesh(m, "Gem_02", cf * CF(0, h - 0.9 - L * 0.55, z - 0.08), { size = V(0.9, 1.5, 0.2), color = trim or "ffe0a0", mat = M.Foil })
end
return B
