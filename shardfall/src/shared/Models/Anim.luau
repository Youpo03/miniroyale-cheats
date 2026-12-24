--!nonstrict
--[[ Процедурные движения существ. Без ассетов анимации: поза считается из времени, фазы шага и текущего приёма.
Anim.pose(r, a) -> { кость = CFrame }. Поля a (всё необязательно):
  t — время (с), move — 0..1 скорость шага, phase — фаза шага (рад)
  act — вид движения (MobSkills.anim), q — ход приёма: 0..1 замах, 1..2 удар, 2..3 возврат
  hurt — 0..1 вздрагивание, stun — 0..1 оглушение, dead — 0..1 падение, sleep — 0..1 спит, fly — летит ]]
local Anim = {}
local sin, cos, abs, max, min, floor, pi = math.sin, math.cos, math.abs, math.max, math.min, math.floor, math.pi
local RAD = pi / 180
local angles, new = CFrame.Angles, CFrame.new

local function smooth(x: number): number
	x = if x < 0 then 0 elseif x > 1 then 1 else x
	return x * x * (3 - 2 * x)
end
local function out(x: number): number return 1 - (1 - x) ^ 3 end

-- углы копятся в числах {rx, ry, rz, x, y, z} (градусы и стады), потом превращаются в CFrame
local function put(b, n: string, rx: number, ry: number?, rz: number?, x: number?, y: number?, z: number?)
	local c = b[n]
	if not c then
		c = { 0, 0, 0, 0, 0, 0 }
		b[n] = c
	end
	c[1], c[2], c[3], c[4], c[5], c[6] = rx, ry or 0, rz or 0, x or 0, y or 0, z or 0
end
local function add(b, n: string, rx: number, ry: number?, rz: number?, x: number?, y: number?, z: number?)
	local c = b[n]
	if not c then return put(b, n, rx, ry, rz, x, y, z) end
	c[1] += rx
	c[2] += ry or 0
	c[3] += rz or 0
	c[4] += x or 0
	c[5] += y or 0
	c[6] += z or 0
end

--[[ Приёмы: W — поза в конце замаха, S — поза удара. Значения заменяют базовую позу. ]]
local BIPED = {
	swing = {
		W = { torso = { 0, -38, 0 }, armR = { 128, 0, 34 }, foreR = { 62 }, weapon = { -14 }, armL = { -18, 0, -14 }, foreL = { 30 }, root = { 0, -10, 0, 0, -0.12, 0.1 }, head = { 0, 34, 0 } },
		S = { torso = { -10, 44, 0 }, armR = { 48, 0, -34 }, foreR = { 4 }, weapon = { -50 }, armL = { -32, 0, -20 }, foreL = { 36 }, root = { 0, 12, 0, 0, -0.2, -0.3 }, head = { 0, -36, 0 } },
	},
	stab = {
		W = { torso = { 4, -34, 0 }, armR = { -46, 0, 10 }, foreR = { 96 }, weapon = { -62 }, armL = { 40, 0, 0 }, foreL = { 30 }, root = { 0, -8, 0, 0, -0.1, 0.2 }, head = { 0, 32, 0 } },
		S = { torso = { -12, 36, 0 }, armR = { 80, 0, -10 }, foreR = { 2 }, weapon = { -90 }, armL = { -26, 0, -10 }, foreL = { 40 }, root = { 0, 8, 0, 0, -0.16, -0.5 }, head = { 0, -30, 0 } },
	},
	slam = {
		W = { torso = { 20, 0, 0 }, armR = { 168, 0, 12 }, armL = { 168, 0, -12 }, foreR = { 34 }, foreL = { 34 }, weapon = { -64 }, root = { 0, 0, 0, 0, 0.14, 0.15 }, head = { 8 } },
		S = { torso = { -38, 0, 0 }, armR = { 52, 0, -8 }, armL = { 52, 0, 8 }, foreR = { 0 }, foreL = { 0 }, weapon = { -46 }, root = { 0, 0, 0, 0, -0.42, -0.2 }, head = { 24 } },
	},
	castup = {
		W = { torso = { 12, 0, 0 }, armR = { 158, 0, 24 }, armL = { 150, 0, -30 }, foreR = { 22 }, foreL = { 26 }, weapon = { -108 }, head = { 14 }, root = { 0, 0, 0, 0, 0.08, 0 } },
		S = { torso = { -16, 0, 0 }, armR = { 84, 0, 26 }, armL = { 84, 0, -26 }, foreR = { 6 }, foreL = { 6 }, weapon = { -26 }, head = { -4 }, root = { 0, 0, 0, 0, -0.14, 0 } },
	},
	cast = {
		W = { torso = { 4, -26, 0 }, armR = { 62, 0, 30 }, foreR = { 74 }, weapon = { -48 }, armL = { 58, 0, 6 }, foreL = { 52 }, head = { 0, 22, 0 } },
		S = { torso = { -8, 28, 0 }, armR = { 92, 0, -8 }, foreR = { 4 }, weapon = { -73 }, armL = { -22, 0, -20 }, foreL = { 30 }, head = { 0, -22, 0 } },
	},
	shoot = {
		W = { torso = { 0, -52, 0 }, armL = { 90, 0, 26 }, foreL = { -10 }, armR = { 78, 0, 26 }, foreR = { 116 }, weapon = { 60 }, head = { 0, 50, 0 } },
		S = { torso = { 4, -46, 0 }, armL = { 86, 0, 24 }, foreL = { -8 }, armR = { 46, 0, 46 }, foreR = { 84 }, weapon = { 60 }, head = { 0, 44, 0 } },
	},
	throw = {
		W = { torso = { 14, -34, 0 }, armR = { 172, 0, 26 }, foreR = { 70 }, weapon = { -94 }, armL = { 56, 0, -6 }, foreL = { 16 }, head = { 0, 28, 0 } },
		S = { torso = { -22, 38, 0 }, armR = { 62, 0, -26 }, foreR = { 4 }, weapon = { -68 }, armL = { -30, 0, -14 }, foreL = { 30 }, head = { 10, -30, 0 } },
	},
	roar = {
		W = { torso = { -18, 0, 0 }, armR = { -20, 0, 20 }, armL = { -20, 0, -20 }, foreR = { 60 }, foreL = { 60 }, head = { -18 }, root = { 0, 0, 0, 0, -0.25, 0 } },
		S = { torso = { 22, 0, 0 }, armR = { 34, 0, 74 }, armL = { 34, 0, -74 }, foreR = { 36 }, foreL = { 36 }, head = { 22 }, jaw = { -34 }, root = { 0, 0, 0, 0, 0.1, 0 } },
	},
	spin = {
		W = { torso = { -6, -60, 0 }, armR = { 60, 0, 60 }, armL = { 60, 0, -40 }, foreR = { 14 }, foreL = { 20 }, weapon = { -60 }, root = { 0, -30, 0, 0, -0.3, 0 } },
		S = { torso = { -6, 10, 0 }, armR = { 30, 0, 86 }, armL = { 30, 0, -86 }, foreR = { 0 }, foreL = { 0 }, weapon = { -80 }, root = { 0, 0, 0, 0, -0.2, 0 } },
		spin = true,
	},
	charge = {
		W = { torso = { -34, 0, 0 }, armR = { -40, 0, 22 }, armL = { -40, 0, -22 }, foreR = { 40 }, foreL = { 40 }, head = { 30 }, root = { 0, 0, 0, 0, -0.3, 0.3 }, legL = { 24 }, legR = { -30 } },
		S = { torso = { -44, 0, 0 }, armR = { -60, 0, 26 }, armL = { -60, 0, -26 }, foreR = { 30 }, foreL = { 30 }, head = { 40 }, root = { 0, 0, 0, 0, -0.2, 0 } },
		run = true,
	},
	leap = {
		W = { torso = { -32, 0, 0 }, armR = { -50, 0, 14 }, armL = { -50, 0, -14 }, foreR = { 30 }, foreL = { 30 }, head = { 26 }, root = { 0, 0, 0, 0, -0.62, 0 }, legL = { 50 }, legR = { 50 }, shinL = { -86 }, shinR = { -86 } },
		S = { torso = { 10, 0, 0 }, weapon = { -50 }, armR = { 160, 0, 26 }, armL = { 160, 0, -26 }, foreR = { 20 }, foreL = { 20 }, head = { 0 }, legL = { 36 }, legR = { -14 }, shinL = { -60 }, shinR = { -50 }, root = { 0, 0, 0, 0, 0.2, 0 } },
	},
	burrow = {
		W = { torso = { -40, 0, 0 }, armR = { 70 }, armL = { 70 }, root = { 0, 0, 0, 0, -0.9, 0 } },
		S = { torso = { -50, 0, 0 }, armR = { 80 }, armL = { 80 }, root = { 0, 0, 0, 0, -3, 0 } },
	},
	bite = {
		W = { torso = { 14, 0, 0 }, head = { 20 }, armR = { 30, 0, 30 }, armL = { 30, 0, -30 }, foreR = { 60 }, foreL = { 60 } },
		S = { torso = { -34, 0, 0, 0, 0, -0.3 }, head = { -10 }, armR = { 70, 0, 10 }, armL = { 70, 0, -10 }, foreR = { 40 }, foreL = { 40 }, jaw = { -30 } },
	},
}
local QUAD = {
	bite = { W = { chest = { 8 }, head = { 22, 0, 0, 0, 0, 0.25 }, jaw = { -34 }, root = { 0, 0, 0, 0, -0.14, 0.35 } }, S = { chest = { -8 }, head = { -14, 0, 0, 0, 0, -0.35 }, jaw = { 0 }, root = { 0, 0, 0, 0, 0.05, -0.8 } } },
	leap = { W = { root = { -6, 0, 0, 0, -0.6, 0.3 }, head = { 14 }, legFL = { 40 }, legFR = { 40 }, legBL = { 46 }, legBR = { 46 }, shinFL = { -70 }, shinFR = { -70 }, shinBL = { -76 }, shinBR = { -76 } }, S = { root = { 12, 0, 0, 0, 0.3, 0 }, head = { -8 }, jaw = { -34 }, legFL = { 74 }, legFR = { 66 }, legBL = { -60 }, legBR = { -52 }, shinFL = { -12 }, shinFR = { -20 }, shinBL = { 0 }, shinBR = { -10 } } },
	roar = { W = { chest = { -8 }, head = { -14 } }, S = { chest = { 8 }, head = { 44 }, jaw = { -34 }, tail = { 20 } } },
}
QUAD.swing, QUAD.stab, QUAD.cast, QUAD.castup, QUAD.throw = QUAD.bite, QUAD.bite, QUAD.roar, QUAD.roar, QUAD.bite
local GENERIC = { -- для всех, у кого тело и голова отдельно
	bite = { W = { root = { 10, 0, 0, 0, 0.05, 0.4 }, head = { 14 }, jaw = { -26 } }, S = { root = { -10, 0, 0, 0, 0, -0.7 }, head = { -12 }, jaw = { 0 } } },
	roar = { W = { root = { -8 }, head = { -14 } }, S = { root = { 14 }, head = { 20 }, jaw = { -36 } } },
}
for _, k in { "swing", "stab", "slam", "throw", "shoot", "spin", "charge", "leap" } do GENERIC[k] = GENERIC.bite end
GENERIC.cast, GENERIC.castup = GENERIC.roar, GENERIC.roar
local ACTS = {
	biped = BIPED, wraith = BIPED, quad = QUAD,
	toad = {
		bite = { W = { root = { 10 }, head = { 12 }, jaw = { -10 }, throat = { 0, 0, 0, 0, -0.1, -0.2 } }, S = { root = { -4, 0, 0, 0, 0, -0.3 }, head = { 4 }, jaw = { -34 } } },
		leap = { W = { root = { 4, 0, 0, 0, -0.42, 0 } }, S = { root = { 22, 0, 0, 0, 0.5, 0 }, legBL = { -70 }, legBR = { -70 }, legFL = { 60 }, legFR = { 60 } } },
	},
	scorpion = {
		stab = { W = { tail1 = { -10 }, tail2 = { 14 }, tail3 = { 18 }, tail4 = { 22 }, tail5 = { 20 }, root = { -6 } }, S = { tail1 = { -34 }, tail2 = { -20 }, tail3 = { -14 }, tail4 = { 6 }, tail5 = { 10 }, root = { 8, 0, 0, 0, 0, -0.5 } } },
		swing = { W = { armR = { 0, -30, 0 }, foreR = { 0, -30, 0 }, clawR = { 0, -30, 0 }, armL = { 0, 20, 0 }, root = { 0, 10, 0 } }, S = { armR = { 0, 34, 0 }, foreR = { 0, 30, 0 }, clawR = { 0, 14, 0 }, root = { 0, -14, 0, 0, 0, -0.5 } } },
	},
	worm = {
		bite = { W = { seg2 = { 12 }, seg3 = { 14 }, seg4 = { 12 }, seg5 = { 8 }, head = { 14 }, jaw1 = { -30 }, jaw2 = { -30 }, jaw3 = { -30 }, jaw4 = { -30 } }, S = { seg2 = { -16 }, seg3 = { -20 }, seg4 = { -20 }, seg5 = { -14 }, head = { -6 }, jaw1 = { 16 }, jaw2 = { 16 }, jaw3 = { 16 }, jaw4 = { 16 } } },
		castup = { W = { seg2 = { 6 }, seg3 = { 4 }, seg4 = { 0 }, head = { 24 }, jaw1 = { 4 }, jaw2 = { 4 }, jaw3 = { 4 }, jaw4 = { 4 } }, S = { seg3 = { -4 }, head = { 8 }, jaw1 = { -40 }, jaw2 = { -40 }, jaw3 = { -40 }, jaw4 = { -40 } } },
		burrow = { W = { seg1 = { 0, 0, 0, 0, -2, 0 } }, S = { seg1 = { 0, 0, 0, 0, -8, 0 } } },
	},
	plant = {
		bite = { W = { stem1 = { 16 }, stem2 = { 20 }, head = { -30 }, jaw = { -10 } }, S = { stem1 = { -34 }, stem2 = { -30 }, head = { 10 }, jaw = { 0 } } },
		cast = { W = { stem1 = { 8 }, stem2 = { 10 }, head = { -44 } }, S = { stem1 = { -10 }, stem2 = { -14 }, head = { 16 } } },
	},
	flyer = {
		bite = { W = { root = { 18, 0, 0, 0, 0.5, 0.5 } }, S = { root = { -20, 0, 0, 0, -0.5, -1.1 }, head = { 8 } } },
		cast = { W = { root = { 16, 0, 0, 0, 0.35, 0.2 }, armL = { 120 }, armR = { 120 } }, S = { root = { -12, 0, 0, 0, 0, -0.4 }, armL = { 70 }, armR = { 70 } } },
	},
	dragon = {
		roar = { W = { neck1 = { 14 }, neck2 = { 16 }, neck3 = { 10 }, head = { 10 } }, S = { neck1 = { -26 }, neck2 = { -22 }, neck3 = { -8 }, head = { 6 }, jaw = { -36 }, root = { -4 } } },
		bite = { W = { neck1 = { 16 }, neck2 = { 14 }, head = { -8 }, jaw = { -30 } }, S = { neck1 = { -40 }, neck2 = { -26 }, neck3 = { -10 }, head = { 20 }, jaw = { 0 }, root = { 0, 0, 0, 0, 0, -0.8 } } },
		spin = { W = { root = { 0, 30, 0 }, tail1 = { 0, 0, 26 }, tail2 = { 0, 0, 20 }, tail3 = { 0, 0, 16 } }, S = { root = { 0, 0, 0 }, tail1 = { 0, 0, -30 }, tail2 = { 0, 0, -20 }, tail3 = { 0, 0, -20 } }, spin = true },
		leap = { W = { root = { 4, 0, 0, 0, -0.7, 0 }, wingL = { 0, 0, -30 }, wingR = { 0, 0, 30 } }, S = { root = { 14, 0, 0, 0, 1.5, 0 }, wingL = { 0, 0, 24 }, wingR = { 0, 0, -24 } } },
	},
	eye = { roar = { W = { lidT = { -26 }, lidB = { 26 }, root = { 8 } }, S = { lidT = { 26 }, lidB = { -26 }, root = { -4, 0, 0, 0, 0, -0.2 } } } },
	slime = { bite = { W = { body = { 14, 0, 0, 0, -0.1, 0.2 } }, S = { body = { -24, 0, 0, 0, 0.3, -0.8 } } }, leap = { W = { body = { 0, 0, 0, 0, -0.35, 0 } }, S = { body = { -12, 0, 0, 0, 0.6, 0 } } } },
}
local function act(kind: string, name: string)
	local set = ACTS[kind]
	return set and (set[name] or (kind == "worm" and set.castup) or (kind == "plant" and set.cast) or (kind == "flyer" and set.cast) or (kind == "dragon" and set.roar) or (kind == "scorpion" and set.swing) or (kind == "eye" and set.roar) or (kind == "slime" and set.bite) or (kind == "toad" and set.bite)) or GENERIC[name] or GENERIC.bite
end

---------------------------------------------------------------- базовые позы
local K = {}
local function gait(b, p: string, name: string, ph: number, m: number, swing: number, bend: number)
	local s, c = sin(ph), cos(ph)
	put(b, p .. name, s * swing * m)
	return -max(0, c) * bend * m
end
function K.biped(r, a, b, t, m, ph)
	local info = r.info
	local slow = if info.heavy then 0.7 else 1
	local br = sin(t * 1.9 * slow)
	local hunch = if info.hunch then 6 else 0
	local bob = abs(sin(ph)) * 0.16 * m
	put(b, "root", 0, sin(ph) * 5 * m, 0, 0, bob - 0.05 * m + br * 0.02, 0)
	put(b, "torso", -5 * m - br * 1.2 - hunch * m, -sin(ph) * 7 * m, 0)
	put(b, "head", 3 * m + br, sin(t * 0.7) * 7 * (1 - m), 0)
	for i = 1, 2 do
		local n = if i == 1 then "L" else "R"
		local p = if i == 1 then ph else ph + pi
		put(b, "leg" .. n, sin(p) * 36 * m)
		put(b, "shin" .. n, -max(0, cos(p)) * 52 * m - 4)
		put(b, "arm" .. n, -sin(p) * 28 * m + br * 1.5, 0, 0)
		put(b, "fore" .. n, 10 + 14 * m)
	end
	if r.index.weapon then
		put(b, "armR", 16 + sin(ph) * 12 * m + br * 2, 0, 4)
		put(b, "foreR", if info.two then 34 else 40)
		if info.two then
			put(b, "armL", 44 + br * 2, 0, 24)
			put(b, "foreL", 46)
		end
	end
	if r.index.bow then
		put(b, "armL", 18 + br * 2 - sin(ph) * 10 * m, 0, 0)
		put(b, "foreL", 30)
	end
	if r.index.cape then put(b, "cape", -4 - 26 * m - sin(t * 2.3) * 3 - sin(ph * 2) * 4 * m) end
	if r.index.halo then put(b, "halo", 0, 0, t * 25 % 360) end
	if info.wings then
		put(b, "wingL", 0, sin(t * 1.6) * 10 - 8, 0)
		put(b, "wingR", 0, -sin(t * 1.6) * 10 + 8, 0)
	end
end
function K.quad(r, a, b, t, m, ph)
	local br = sin(t * 2.4)
	put(b, "root", sin(ph * 2) * 3 * m, 0, 0, 0, abs(sin(ph)) * 0.18 * m + br * 0.02, 0)
	put(b, "chest", -sin(ph * 2 + 0.6) * 4 * m + br)
	put(b, "head", 6 * m + br * 2, sin(t * 0.8) * 12 * (1 - m), 0)
	put(b, "jaw", -5 - 5 * max(0, sin(t * 5)) * (1 - m))
	put(b, "tail", 8 * m + sin(t * 2.2) * 5, sin(t * 3.1) * 12, 0)
	-- рысь: диагональные пары ног
	for n, off in { FL = 0, BR = 0.35, FR = pi, BL = pi + 0.35 } do
		local s, c = sin(ph + off), cos(ph + off)
		put(b, "leg" .. n, s * 40 * m)
		put(b, "shin" .. n, -max(0, c) * 56 * m)
	end
end
function K.toad(r, a, b, t, m, ph)
	-- скачки: полпериода в воздухе
	local s = sin(ph)
	local up = max(0, s) * m
	put(b, "root", 14 * up - 6 * max(0, -s) * m, 0, 0, 0, up * 1.3 - 0.12 * max(0, -s) * m + sin(t * 2) * 0.03, 0)
	put(b, "throat", 0, 0, 0, 0, sin(t * 5) * 0.05, -max(0, sin(t * 2.2)) * 0.22)
	put(b, "jaw", 0)
	put(b, "head", -6 * up)
	for i, n in { "BL", "BR" } do
		put(b, "leg" .. n, -58 * up)
		put(b, "shin" .. n, -26 * up)
	end
	for i, n in { "FL", "FR" } do put(b, "leg" .. n, 40 * up) end
end
local function manyLegs(b, n: number, m: number, ph: number, t: number, sw: number, lift: number)
	for i = 1, n do
		for q = 0, 1 do
			local id = (if q == 0 then "L" else "R") .. i
			local side = if q == 0 then -1 else 1
			local p = ph * 1.5 + (if (i + q) % 2 == 0 then 0 else pi) + i * 0.35
			local up = max(0, cos(p)) * m
			put(b, "leg" .. id, 0, -sin(p) * sw * m * side, up * lift * side + sin(t * 1.7 + i) * 1.2 * side)
			put(b, "shin" .. id, 0, 0, -up * lift * 0.5 * side)
		end
	end
end
function K.spider(r, a, b, t, m, ph)
	put(b, "root", 0, 0, 0, 0, sin(t * 2.2) * 0.05 + abs(sin(ph * 1.5)) * 0.06 * m, 0)
	put(b, "abdomen", sin(t * 1.7) * 3)
	put(b, "head", sin(t * 2.6) * 3)
	manyLegs(b, 4, m, ph, t, 20, 16)
end
function K.scorpion(r, a, b, t, m, ph)
	put(b, "root", 0, 0, 0, 0, sin(t * 2) * 0.04, 0)
	for i = 1, 5 do put(b, "tail" .. i, sin(t * 1.6 + i * 0.5) * 2.5, 0, sin(t * 1.1 + i * 0.4) * 2.5) end
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		put(b, "arm" .. n, 0, sin(t * 1.4 + i) * 5 * q, 0)
		put(b, "claw" .. n, 0, max(0, sin(t * 2.3 + i * 2)) * 14 * q, 0)
	end
	manyLegs(b, 3, m, ph, t, 18, 14)
end
function K.scarab(r, a, b, t, m, ph)
	put(b, "root", 0, sin(ph * 1.5) * 4 * m, 0, 0, abs(sin(ph * 2)) * 0.05 * m, 0)
	local fl = if sin(t * 0.9) > 0.86 then abs(sin(t * 40)) * 16 else 0
	put(b, "wingL", fl * 0.5, 0, -fl)
	put(b, "wingR", fl * 0.5, 0, fl)
	manyLegs(b, 3, m, ph * 1.4, t, 22, 16)
end
function K.crawler(r, a, b, t, m, ph)
	put(b, "root", sin(ph * 1.5) * 4 * m, 0, sin(ph) * 4 * m, 0, sin(t * 2.4) * 0.05, 0)
	manyLegs(b, 2, m, ph, t, 24, 18)
end
function K.worm(r, a, b, t, m, ph)
	for i = 1, 6 do put(b, "seg" .. i, sin(t * 1.5 + i * 0.55) * 3.5, 0, sin(t * 1.1 + i * 0.7) * 5) end
	put(b, "head", sin(t * 1.5 + 4) * 5)
	for i = 1, 4 do put(b, "jaw" .. i, sin(t * 2.2 + i * 0.4) * 5 - 4) end
	if r.index.tent1 then
		for i = 1, 4 do
			put(b, "tent" .. i, sin(t * 1.8 + i * 1.4) * 14, 0, cos(t * 1.4 + i) * 12)
			put(b, "tip" .. i, sin(t * 2.2 + i * 1.4 + 1) * 22)
		end
	end
end
function K.slime(r, a, b, t, m, ph)
	local s = sin(ph)
	put(b, "body", -10 * max(0, s) * m + 6 * max(0, -s) * m + sin(t * 2.6) * 2, 0, sin(t * 2.1) * 3 * (1 - m), 0, max(0, s) * 0.85 * m, 0)
end
function K.plant(r, a, b, t, m, ph)
	put(b, "stem1", sin(t * 1.2) * 5, 0, sin(t * 0.9) * 5)
	put(b, "stem2", sin(t * 1.2 + 0.8) * 6, 0, sin(t * 0.9 + 0.7) * 6)
	put(b, "head", sin(t * 1.2 + 1.6) * 6)
end
function K.flyer(r, a, b, t, m, ph)
	local i = r.info
	local f = i.flap
	local w = sin(t * f)
	put(b, "root", -10 * m, 0, sin(t * 1.3) * 3, 0, -w * (if f < 14 then 0.16 else 0.04) + sin(t * 1.9) * 0.18, 0)
	put(b, "wingL", 0, 0, -w * i.amp)
	put(b, "wingR", 0, 0, w * i.amp)
	local w2 = sin(t * f - 0.9)
	put(b, "tipL", 0, 0, -w2 * i.amp * 0.8)
	put(b, "tipR", 0, 0, w2 * i.amp * 0.8)
	put(b, "head", 8 * m + sin(t * 2) * 4, sin(t * 0.9) * 10 * (1 - m), 0)
	put(b, "tail", sin(t * 2.4) * 8, sin(t * 1.7) * 8, 0)
	put(b, "tail2", sin(t * 2.4 - 0.8) * 12, sin(t * 1.7 - 0.8) * 12, 0)
	put(b, "armL", 20 + sin(t * 2) * 8)
	put(b, "armR", 20 - sin(t * 2) * 8)
end
function K.wraith(r, a, b, t, m, ph)
	put(b, "root", -14 * m, 0, sin(t * 1.1) * 3, 0, sin(t * 1.7) * 0.22, 0)
	put(b, "torso", sin(t * 1.7 + 0.5) * 2)
	put(b, "head", 8 * m + sin(t * 1.4) * 3, sin(t * 0.6) * 8, 0)
	put(b, "skirt1", -10 * m + sin(t * 1.9) * 4, 0, sin(t * 1.3) * 3)
	put(b, "skirt2", -14 * m + sin(t * 1.9 - 0.7) * 7, 0, sin(t * 1.3 - 0.7) * 5)
	put(b, "skirt3", -18 * m + sin(t * 1.9 - 1.4) * 10, 0, sin(t * 1.3 - 1.4) * 7)
	for i, n in { "L", "R" } do
		put(b, "arm" .. n, 40 + sin(t * 1.5 + i) * 7, 0, 0)
		put(b, "fore" .. n, 8 + sin(t * 1.5 + i + 0.8) * 8)
		put(b, "hand" .. n, sin(t * 1.5 + i + 1.6) * 12)
	end
end
function K.eye(r, a, b, t, m, ph)
	put(b, "root", -6 * m, 0, sin(t * 1.2) * 4, 0, sin(t * 1.6) * 0.2, 0)
	put(b, "ball", sin(t * 0.83) * 6, sin(t * 1.27) * 9, 0)
	-- моргание
	local bl = t * 0.31 % 1
	local c = if bl < 0.05 then sin(bl / 0.05 * pi) else 0
	put(b, "lidT", -34 * c + sin(t * 1.1) * 3)
	put(b, "lidB", 34 * c - sin(t * 1.1) * 3)
	for i = 1, r.info.tents or 0 do
		put(b, "tent" .. i, sin(t * 2.1 + i * 0.9) * 13 + 10 * m, 0, cos(t * 1.6 + i) * 8)
		put(b, "tip" .. i, sin(t * 2.1 + i * 0.9 - 0.9) * 20)
	end
	for i = 1, r.info.low or 0 do
		put(b, "low" .. i, sin(t * 1.7 + i) * 10 - 16 * m, 0, cos(t * 1.3 + i) * 7)
		put(b, "lowb" .. i, sin(t * 1.7 + i - 1) * 16)
	end
end
function K.dragon(r, a, b, t, m, ph)
	local br = sin(t * 1.4)
	local fly = a.fly or 0
	put(b, "root", 0, sin(ph) * 3 * m, 0, 0, br * 0.07 + abs(sin(ph)) * 0.12 * m, 0)
	for i = 1, 3 do put(b, "neck" .. i, br * 2 + sin(t * 0.9 + i * 0.5) * 2, 0, sin(t * 0.7 + i * 0.6) * 4) end
	put(b, "head", -br * 2, sin(t * 0.7) * 6, 0)
	put(b, "jaw", -4 - 3 * br)
	for i = 1, 5 do put(b, "tail" .. i, sin(t * 1.1 + i * 0.5) * 2, 0, sin(t * 1.3 - i * 0.6) * (5 + i)) end
	for n, off in { FL = 0, BR = 0.4, FR = pi, BL = pi + 0.4 } do
		put(b, "leg" .. n, sin(ph + off) * 26 * m * (1 - fly) + 34 * fly)
		put(b, "shin" .. n, -max(0, cos(ph + off)) * 34 * m * (1 - fly) - 30 * fly)
	end
	local w = sin(t * 5.4) * fly
	local fold = (1 - fly)
	put(b, "wingL", 0, 26 * fold + br * 2, -w * 38 - 16 * fold)
	put(b, "wingR", 0, -26 * fold - br * 2, w * 38 + 16 * fold)
	put(b, "tipL", 0, 62 * fold, -sin(t * 5.4 - 0.9) * 34 * fly + 26 * fold)
	put(b, "tipR", 0, -62 * fold, sin(t * 5.4 - 0.9) * 34 * fly - 26 * fold)
end
function K.dummy(r, a, b, t, m, ph) put(b, "body", 0) end
function K.prop() end

--- Поза существа. a.buf и a.cf переиспользуются между кадрами.
function Anim.pose(r, a, t0, _)
	if type(a) == "string" then -- короткая запись для картинок: ("idle"|"walk"|"swing:0.9", время)
		local n, q = string.match(a, "([%a]+):?([%d.]*)")
		local s = { t = t0 or 0.35 }
		if n == "walk" then s.move, s.phase = 1, tonumber(q) or 0.9 elseif n == "dead" then s.dead = tonumber(q) or 1 elseif n ~= "idle" then s.act, s.q = n, tonumber(q) or 1 end
		a = s
	end
	local b = a.buf
	if b then
		-- поза считается заново: иначе вздрагивания копятся, а кости прошлого приёма застывают
		for _, c in b do c[1], c[2], c[3], c[4], c[5], c[6] = 0, 0, 0, 0, 0, 0 end
	else
		b = {}
		a.buf, a.cf = b, {}
	end
	local info = r.info
	local kind = info.anim or "prop"
	local t = a.t or 0
	local slow = 1 - (a.stun or 0)
	local m = (a.move or 0) * slow
	K[kind](r, a, b, t * (if slow < 0.5 then 0.25 else 1), m, a.phase or 0)
	-- приём
	if a.act and a.q then
		local d = act(kind, a.act)
		local q = a.q
		local w, k
		if q < 1 then w, k = smooth(q * 1.25), 0
		elseif q < 2 then w, k = 1, out(q - 1)
		else w, k = 1 - smooth(q - 2), 1 end
		for n, W in d.W do
			if r.index[n] then
				local S = d.S[n] or W
				local c = b[n]
				if not c then
					put(b, n, 0)
					c = b[n]
				end
				for i = 1, 6 do
					local wv, sv = W[i] or 0, S[i] or 0
					c[i] += (wv + (sv - wv) * k - c[i]) * w
				end
			end
		end
		for n, S in d.S do
			if not d.W[n] and r.index[n] then
				local c = b[n]
				if not c then
					put(b, n, 0)
					c = b[n]
				end
				for i = 1, 6 do c[i] += ((S[i] or 0) * k - c[i]) * w * k end
			end
		end
		if d.spin and q >= 1 then add(b, "root", 0, -((q - 1) * 540 % 360) * (if q < 3 then 1 else 0), 0) end
		if q > 0.45 and q < 1 then -- дрожь перед ударом
			local j = sin(t * 55) * 1.6 * (q - 0.45)
			add(b, if r.index.torso then "torso" else "root", j, 0, j)
		end
	end
	local h = a.hurt or 0
	if h > 0 then
		add(b, if r.index.torso then "torso" else "root", 16 * h, 0, 7 * h * (a.side or 1))
		if r.index.head then add(b, "head", 12 * h) end
	end
	local st = a.stun or 0
	if st > 0 then
		if r.index.head then add(b, "head", -18 * st + sin(t * 5) * 6 * st, 0, sin(t * 4) * 12 * st) end
		if r.index.torso then add(b, "torso", -12 * st, 0, sin(t * 3) * 5 * st) end
	end
	local sl = a.sleep or 0
	if sl > 0 and r.index.head then add(b, "head", -24 * sl) end
	local dd = a.dead or 0
	if dd > 0 then
		local e = out(min(1, dd))
		if kind == "slime" then add(b, "body", 0, 0, 0, 0, -1.2 * e, 0)
		elseif kind == "worm" then add(b, "seg1", 0, 0, 0, 0, -9 * e, 0)
		elseif kind == "flyer" or kind == "eye" or kind == "wraith" then add(b, "root", 40 * e, 0, 60 * e * (a.side or 1), 0, -(info.height or 2) * 0.4 * e, 0)
		elseif kind == "biped" then
			add(b, "root", 84 * e, 0, 10 * e * (a.side or 1), 0, -r.bones[1].c0.Y * (0.72 / (r.scale or 1)) * e, 0.4 * e)
			add(b, "armL", -20 * e, 0, -40 * e)
			add(b, "armR", -20 * e, 0, 44 * e)
			add(b, "legL", 14 * e)
		else add(b, "root", 0, 0, 82 * e * (a.side or 1), 0, -(info.height or 2) * 0.16 * e, 0) end
	end
	local cf, idx, sc = a.cf, r.index, r.scale or 1
	for n, c in b do
		if idx[n] then
			local x, y, z = c[4], c[5], c[6]
			local g = angles(c[1] * RAD, c[2] * RAD, c[3] * RAD)
			cf[n] = if x ~= 0 or y ~= 0 or z ~= 0 then new(x * sc, y * sc, z * sc) * g else g
		end
	end
	return cf
end
Anim.K, Anim.act = K, act
return Anim
