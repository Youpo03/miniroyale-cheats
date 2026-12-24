--!nonstrict
--[[ Что стоит в каждом месте мира. Общий для сервера (преграды), сборщика карты и клиента (модели строит Models/Landmarks).
Layout.place(id) → { items = { {t, x, z, yaw, s, …} }, solids = { {x, z, r} } }: координаты мировые, yaw — поворот лицом (−Z) в радианах.
Layout.spot(id, имя) → x, z — точки для дел: камень пути, тайник, алтарь, портал. ]]
local Data = require(script.Parent.Parent.Data)
local Rng = require(script.Parent.Parent.Core.Rng)
local WorldMap = require(script.Parent.WorldMap)

local Layout = {}
local pi, rad, sin, cos, sqrt = math.pi, math.rad, math.sin, math.cos, math.sqrt

--- Точки мест: в студах от центра; числа меньше 1.5 — доли радиуса.
local SPOTS = {
	town = { wp = { -22, 20 }, start = { 0, 27 } },
	outpost = { wp = { -10, 3 } },
	shrine = { secret = { 0, -9 } },
	hut = { wp = { -13, 11 } },
	ruin = { secret = { 0.34, -0.38 }, touch = { -0.36, -0.3 } },
	entrance = { portal = { 0, -11 }, wp = { 17, 12 } },
	arena = { altar = { 0, 0.74 }, wp = { 0.42, 0.78 } },
	village_ruin = { secret = { 0.42, -0.34 }, touch = { 0, 2 } },
	shipwreck = { secret = { 4, -13 } },
	oasis = { secret = { 12, -15 }, wp = { -0.55, 0.4 } },
	lake = { secret = { 8, -8 } },
	den = { secret = { 0, -17 } },
	springs = { rest = { 0, -7 }, wp = { -17, 14 } },
	tower = { touch = { 9, 9 } },
	cult_camp = { secret = { 0, -20 } },
	garden = { secret = { 0, -12 }, wp = { -11, 10 } },
}
Layout.SPOTS = SPOTS
--- Поворот места: его ось +Z смотрит на дорогу, по которой приходят. Город и посты не поворачиваются.
local rots = {}
function Layout.rot(id: string): number
	if rots[id] then return rots[id] end
	local p, r = Data.places[id], 0
	if p.kind ~= "town" and p.kind ~= "outpost" then
		local road
		for _, rd in WorldMap.roads do if rd.b == id then road = rd break elseif rd.a == id and not road then road = rd end end
		if road then
			local best = 1e9
			for _, q in road.pts do
				local d = math.abs(sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2) - p.r)
				if d < best then best, r = d, math.atan2(q.x - p.x, q.z - p.z) end
			end
		end
	end
	rots[id] = r
	return r
end
--- Точка в осях места → мировые координаты.
function Layout.at(id: string, dx: number, dz: number): (number, number)
	local p, r = Data.places[id], Layout.rot(id)
	local c, s = cos(r), sin(r)
	return p.x + dx * c + dz * s, p.z - dx * s + dz * c
end
--- Мировые координаты точки места: x, z или nil.
function Layout.spot(id: string, name: string): (number?, number?)
	local p = Data.places[id]
	local s = p and SPOTS[p.kind] and SPOTS[p.kind][name]
	if not s then return nil, nil end
	local function at(v: number): number return if math.abs(v) < 1.5 then v * p.r else v end
	return Layout.at(id, at(s[1]), at(s[2]))
end

------------------------------------------------------------ преграды предметов (в осях предмета при s = 1)
-- прямоугольник {x, z, w, d, h} или круг {x, z, r, h}; h — высота, без неё преграда высокая. Низкие (LOW) не мешают снарядам.
local function box(w: number, d: number, h: number?) return { { x = 0, z = 0, w = w, d = d, h = h } } end
local function dot(r: number, h: number?) return { { x = 0, z = 0, r = r, h = h } } end
local function list(t) local out = {} for i, q in t do out[i] = { x = q[1], z = q[2], r = q[3] } end return out end
local SHAPE = {
	house = function(o) return box(o.w or 14, o.d or 12) end,
	hearth = function() return dot(8.6) end, smithy = function() return { { x = 0, z = 3, w = 17, d = 9 }, { x = -4.4, z = -4.4, r = 2.8, h = 4 }, { x = 1.6, z = -5, r = 1.5, h = 4 }, { x = 5.6, z = -2.2, w = 5, d = 1.6 } } end, tower = function() return dot(8.4) end, bank = function() return box(18, 14) end,
	guildhall = function() return { { x = 0, z = 0, w = 30, d = 19 }, { x = -15, z = -8.4, r = 3 }, { x = 15, z = -8.4, r = 3 }, { x = -7.6, z = -13, r = 2.2 }, { x = 7.6, z = -13, r = 2.2 } } end, inn = function() return { { x = 0, z = 1, w = 24, d = 15 }, { x = -1.6, z = -10.8, r = 0.6 }, { x = 9.6, z = -10.8, r = 0.6 }, { x = 8.4, z = -14.6, r = 2.4, h = 4 }, { x = -9, z = -13.6, r = 2.4, h = 4 } } end, abyssgate = function() return { { x = 0, z = 2, w = 25, d = 6 } } end,
	townwall = function(o) return box(o.len or 18, 4) end, walltower = function() return dot(5) end, gatehouse = function() return { { x = -13, z = 0, r = 5.4 }, { x = 13, z = 0, r = 5.4 } } end,
	stall = function() return box(8.6, 4.6) end, well = function() return dot(2.8) end, tent = function() return box(7, 8) end, bigtent = function() return dot(7) end, wagon = function() return box(5.6, 8.4) end, pen = function() return { { x = 4, z = 4, w = 5, d = 5 } } end,
	fence = function(o) return box(o.len or 10, 1, 6) end, palisade = function(o) return box(o.len or 9, 1.6) end, watchtower = function() return dot(4) end, bonfire = function(o) return dot(if o.small then 1.8 else 2.4, 4) end,
	statue = function() return dot(2.8) end, pillar = function() return dot(2) end, ruinwall = function(o) return box(o.len or 12, 2) end,
	ruinhouse = function(o) local w, d = o.w or 13, o.d or 11 return { { x = 0, z = d / 2, w = w, d = 1.4 }, { x = -w / 2, z = 0, w = 1.4, d = d }, { x = w / 2, z = 0, w = 1.4, d = d } } end,
	rock = function() return dot(3) end, bigrock = function() return dot(7) end, tree = function() return dot(1.5) end, gianttree = function() return dot(11) end, crates = function() return box(6, 3.6) end, boat = function() return box(4.4, 9, 4) end,
	gobtent = function() return dot(5.4) end, gobtower = function() return dot(4.4) end, gobfence = function() return box(10.6, 1.6) end, ribs = function() return { { x = -7.4, z = 0, r = 1.2 }, { x = 7.4, z = 0, r = 1.2 } } end, skullbig = function() return dot(7) end, ship = function() return box(14, 34) end, palm = function() return dot(1.1) end,
	arch = function() return { { x = -21, z = 0, r = 7 }, { x = 21, z = 0, r = 7 } } end, icespike = function() return dot(1.8) end, cavemouth = function() return { { x = -12, z = 0, r = 5 }, { x = 12, z = 0, r = 5 }, { x = 0, z = 9, w = 30, d = 6 } } end,
	towerruin = function() local out = {} for i = 0, 13 do if i ~= 7 then local a = i * 2 * pi / 14 table.insert(out, { x = sin(a) * 8.6, z = cos(a) * 8.6, r = 1.8 }) end end return out end,
	mill = function() return dot(7.4) end, sundial = function() return dot(6.4) end, finger = function() return dot(5) end, throne = function() return box(18, 11) end, forgehut = function() return { { x = 0, z = 0, w = 17, d = 12 }, { x = -7.4, z = 2, r = 2 } } end, stilts = function() return { { x = -2.8, z = 0, r = 1.6 }, { x = 2.8, z = 0, r = 1.6 }, { x = 0, z = 1, w = 6, d = 3 } } end,
	dungeon = function() return { { x = -14, z = 3, w = 13, d = 14 }, { x = 14, z = 3, w = 13, d = 14 }, { x = 0, z = 8, w = 30, d = 10 } } end, pool = function(o) return if o.hot or not o.r then {} else dot(o.r * 0.55) end, cage = function() return dot(1.8) end, obelisk = function() return dot(1.8) end, cult = function() return dot(3.4) end, crystal = function() return dot(1.5) end, table = function() return dot(2, 4) end,
	skyarch = function() return { { x = -9, z = 0, r = 1.9 }, { x = 9, z = 0, r = 1.9 } } end, forgepit = function() return dot(3.4) end, hay = function() return dot(2) end, spire = function() return dot(3.4) end, obsidian = function() return dot(2) end, frozen = function() return dot(2.2) end, menhir = function() return dot(1.3) end, runestone = function() return dot(2.6) end,
	weaponrack = function() return box(6.4, 1.6) end, woodpile = function() return box(6, 4.6) end, cauldron = function() return dot(2.2) end, anvil = function() return dot(1.3, 4) end, board = function() return box(5.8, 0.8) end, fountain = function() return dot(6, 5) end, trellis = function() return { { x = -3.6, z = 0, r = 0.7 }, { x = 3.6, z = 0, r = 0.7 } } end, bookshelf = function() return box(6, 4) end, barrels = function() return dot(2) end, minecart = function() return box(3.6, 5.6) end, grave = function() return { { x = 0, z = 1.6, w = 2.8, d = 1 } } end, gobdrum = function() return dot(1.8) end, flowerbed = function() return box(4, 4, 3) end, lamp = function() return dot(0.6) end, mast = function() return dot(1) end, deck = function() return { { x = 0, z = 3.7, w = 19, d = 1 } } end, urns = function() return dot(2.2) end, spikes = function() return dot(2.2) end, meat = function() return dot(1.6) end, garden = function() return {} end,
}
local LOW = { fence = 2, bonfire = 2, well = 2, crates = 2, barrels = 2, boat = 2, table = 2, hay = 2, fountain = 2, pool = 2, anvil = 2, grave = 2, minecart = 2, flowerbed = 2, urns = 2, forgepit = 2, cauldron = 2, stall = 2, gobdrum = 2, meat = 2, tree = 2, palm = 2, lamp = 2 }
--- Преграды предмета в его осях (без масштаба).
function Layout.shapes(o) local f = SHAPE[o.t] return if f then f(o) else {} end
local function reach(o): number
	local r = 0
	for _, b in Layout.shapes(o) do r = math.max(r, sqrt(b.x ^ 2 + b.z ^ 2) + (if b.w then math.max(b.w, b.d) * 0.55 else b.r)) end
	return math.max(r, 1) * (o.s or 1)
end

------------------------------------------------------------ наборы
local KIND = {}
--- Окрестность места: add(тип, dx, dz, поворот°, поля), face(dx, dz, tx, tz) — поворот к точке, ring — по кругу, clear — нет дороги рядом.
local function maker(p)
	local items = {}
	local rng = Rng.new("layout/" .. p.id)
	local c = { items = items, rng = rng, p = p, r = p.r }
	function c.clear(dx: number, dz: number, gap: number?): boolean return (WorldMap.roadAt(Layout.at(p.id, dx, dz))) > (gap or 8) end
	function c.add(t: string, dx: number, dz: number, yaw: number?, o)
		local it = o or {}
		it.t, it.dx, it.dz, it.yaw, it.s = t, dx, dz, rad(yaw or 0) + Layout.rot(p.id), it.s or 1
		it.x, it.z = Layout.at(p.id, dx, dz)
		table.insert(items, it)
		return it
	end
	-- точки, которые нельзя загораживать: дела, жители, манекены
	local keep = {}
	for _, q in SPOTS[p.kind] or {} do table.insert(keep, { if math.abs(q[1]) < 1.5 then q[1] * p.r else q[1], if math.abs(q[2]) < 1.5 then q[2] * p.r else q[2], 5 }) end
	for _, n in Data.list.npcs do if n.at == p.id then table.insert(keep, { n.off[1], n.off[2], 5 }) end end
	if p.kind == "town" then for _, d in { { 78, 44 }, { 88, 54 }, { 80, 66 } } do table.insert(keep, { d[1], d[2], 6 }) end end
	local function kept(dx: number, dz: number, r: number): boolean
		for _, k in keep do if (k[1] - dx) ^ 2 + (k[2] - dz) ^ 2 < (r + k[3]) ^ 2 then return true end end
		return false
	end
	--- Ставит, только если дорога, жители и другие предметы не мешают.
	function c.try(t: string, dx: number, dz: number, yaw: number?, o, gap: number?)
		local q = o or {}
		q.t = t
		local r = reach(q)
		if not c.clear(dx, dz, r + (gap or 5)) or kept(dx, dz, r) then return nil end
		for _, e in items do
			if SHAPE[e.t] and (e.dx - dx) ^ 2 + (e.dz - dz) ^ 2 < (reach(e) + r) ^ 2 * 0.9 then return nil end
		end
		return c.add(t, dx, dz, yaw, q)
	end
	function c.face(dx: number, dz: number, tx: number?, tz: number?): number return math.deg(math.atan2(dx - (tx or 0), dz - (tz or 0))) end
	--- n предметов по кругу лицом в центр (out — наружу).
	function c.ring(t: string, n: number, r: number, o, from: number?, out: boolean?, gap: number?)
		for i = 0, n - 1 do
			local a = (from or 0) + i * 2 * pi / n
			local x, z = sin(a) * r, cos(a) * r
			if c.clear(x, z, gap or 9) and not kept(x, z, 1) then c.add(t, x, z, c.face(x, z) + (if out then 180 else 0), o and table.clone(o) or nil) end
		end
	end
	--- Россыпь мелочей: n попыток в кольце r0..r1.
	function c.scatter(list, n: number, r0: number, r1: number, o)
		for _ = 1, n do
			local a, r = rng:float(0, 2 * pi), rng:float(r0, r1)
			local q = table.clone(o or {})
			q.s = rng:float(0.8, 1.25) * (q.s or 1)
			c.try(rng:pick(list), sin(a) * r, cos(a) * r, rng:float(0, 360), q, 3)
		end
	end
	return c
end

------------------------------------------------------------ город
local ROOFS = { "9a4a34", "7a3f34", "4a5f7a", "5a6a4a", "8a6a3a", "6a4a6a" }
local WALLS = { "e8dcc0", "e0cfae", "d8d0c0", "e6d2b4", "cfc4b0" }
function KIND.town(c)
	local add = c.add
	add("hearth", 0, 0, 0)
	c.ring("lamp", 8, 21, nil, pi / 8)
	c.ring("bench", 8, 16.5, nil, 0, false, 5)
	add("smithy", -86, 6, -90) add("house", -52, -62, c.face(-52, -62, -50, -44), { v = "jewel", w = 15, d = 12, f = 2, roof = "4a5f8a", wall = "e4e0ea", sign = "gem" })
	add("house", 53, -62, c.face(53, -62, 50, -44), { v = "alchemy", w = 15, d = 12, f = 2, roof = "4a7a5a", wall = "e2dcc4", sign = "flask" })
	add("tower", 0, -104, 180) add("bank", 85, 6, 90) add("guildhall", 78, 77, c.face(78, 77)) add("inn", -32, 91, 0)
	add("abyssgate", 0, 107, 0) add("pen", 36, 90, 0)
	-- рынок
	for i, q in { { -70, 41, "c04a3a" }, { -80, 52, "3a6ab0" }, { -78, 64, "d0a030" }, { -64, 68, "4a9a5a" } } do add("stall", q[1], q[2], c.face(q[1], q[2], -62, 54), { color = q[3], v = i }) end
	add("wagon", -92, 58, 70) add("crates", -88, 44, 20) add("crates", -72, 77, 60, { v = 2 })
	-- тренировочный двор у гильдии
	add("fence", 92, 40, 90, { len = 12 }) add("fence", 97, 54, 90, { len = 12 }) add("weaponrack", 74, 36, 0) add("hay", 84, 34, 0)
	-- мелочи площади
	add("well", 24, -22, 0) add("board", -14, 32, 160) add("statue", 26, 24, -135, { v = 2 }) add("statue", -26, -24, 45, { v = 1 })
	for _, q in { { 34, 0 }, { -34, 0 }, { 0, -36 }, { 0, 44 } } do for _, s in { -1, 1 } do add("flowerbed", q[1] + (if q[1] == 0 then s * 11 else 0), q[2] + (if q[1] == 0 then 0 else s * 11), 0) end end
	-- дома горожан двумя кольцами
	for i = 0, 23 do
		local a = i * pi / 12 + 0.06
		local r = if i % 2 == 0 then 122 else 134
		local x, z = sin(a) * r, cos(a) * r
		local w, f = c.rng:int(12, 17), if c.rng:chance(0.45) then 2 else 1
		c.try("house", x, z, c.face(x, z) + c.rng:float(-12, 12), { w = w, d = c.rng:int(10, 13), f = f, roof = c.rng:pick(ROOFS), wall = c.rng:pick(WALLS), chimney = true }, 6)
	end
	for i = 0, 17 do
		local a = i * pi / 9 + 0.2
		c.try("house", sin(a) * 96, cos(a) * 96, c.face(sin(a), cos(a)) + c.rng:float(-10, 10), { w = c.rng:int(11, 14), d = 10, f = 1, roof = c.rng:pick(ROOFS), wall = c.rng:pick(WALLS), chimney = i % 2 == 0 }, 6)
	end
	-- стена и ворота
	local R = 156
	local gates = {}
	for _, rd in WorldMap.roads do
		if rd.a == c.p.id or rd.b == c.p.id then
			local best, bx, bz = 1e9, 0, 0
			for _, q in rd.pts do
				local d = math.abs(sqrt((q.x - c.p.x) ^ 2 + (q.z - c.p.z) ^ 2) - R)
				if d < best then best, bx, bz = d, q.x - c.p.x, q.z - c.p.z end
			end
			local k = R / sqrt(bx * bx + bz * bz)
			table.insert(gates, { bx * k, bz * k })
			add("gatehouse", bx * k, bz * k, c.face(0, 0, bx, bz), { name = if rd.a == c.p.id then rd.b else rd.a })
		end
	end
	local n = 54
	for i = 0, n - 1 do
		local a = i * 2 * pi / n
		local x, z = sin(a) * R, cos(a) * R
		local free = true
		for _, g in gates do if (g[1] - x) ^ 2 + (g[2] - z) ^ 2 < 22 ^ 2 then free = false end end
		if free then
			add("townwall", x, z, math.deg(a) + 180, { len = 18.6 })
			if i % 6 == 3 then add("walltower", x * 1.01, z * 1.01, math.deg(a) + 180) end
		end
	end
	-- фонари и деревья
	for _, rd in WorldMap.roads do
		if rd.a == c.p.id or rd.b == c.p.id then
			for i, q in rd.pts do
				local dx, dz = q.x - c.p.x, q.z - c.p.z
				local d = sqrt(dx * dx + dz * dz)
				local nx = rd.pts[i + 1] or rd.pts[i - 1]
				if i % 4 == 0 and d > 36 and d < 148 then
					local ux, uz = nx.x - q.x, nx.z - q.z
					local l = sqrt(ux * ux + uz * uz)
					local s = if i % 8 == 0 then 11 else -11
					local lx, lz = dx - uz / l * s, dz + ux / l * s
					if c.clear(lx, lz, 9) then c.try("lamp", lx, lz, 0, nil, 0) end
				end
			end
		end
	end
	c.scatter({ "tree" }, 46, 40, 146, { v = "tree_round" })
	c.scatter({ "bush", "bush", "flowers", "crates", "barrels", "hay" }, 50, 36, 148)
end

------------------------------------------------------------ посты, хижины, лагеря
local OUTPOST = {
	forest = { tent = "8a9a5a", tree = "tree_round", stone = false }, swamp = { tent = "6a7a5a", tree = "tree_dead" }, canyon = { tent = "c8823a", tree = "palm" }, ice = { tent = "7a9ab8", tree = "tree_snow", stone = true }, ash = { tent = "8a4a3a", tree = "tree_burnt", stone = true }, isles = { tent = "8a7ab8", tree = "tree_crystal", stone = true },
}
function KIND.outpost(c)
	local k = OUTPOST[c.p.region] or OUTPOST.forest
	c.add("bonfire", 0, 0, 0)
	for i, a in { 0.5, 2.1, 3.7, 5.2 } do c.try("tent", sin(a) * 16, cos(a) * 16, c.face(sin(a), cos(a)), { color = k.tent, v = i }, 6) end
	c.try("watchtower", 15, -15, c.face(15, -15), { stone = k.stone }, 4)
	c.ring(if k.stone then "ruinwall" else "palisade", 18, c.r - 3, { len = 9, v = 2 }, 0.17, false, 11)
	c.scatter({ "crates", "barrels", "hay", "weaponrack", "woodpile" }, 10, 9, 22)
	c.scatter({ "tree" }, 4, 22, 26, { v = k.tree })
	c.ring("banner", 3, 8, { color = Data.regions[c.p.region].color }, 1)
	if c.p.region == "canyon" then c.try("wagon", -14, -14, 40) c.try("wagon", 13, 15, -60) c.try("stall", 17, 0, 90, { color = "d08030", v = 2 }) end
	if c.p.region == "isles" then c.add("skyarch", 0, -20, 0) c.scatter({ "crystal" }, 6, 14, 28, { color = "a07aff" }) end
	if c.p.region == "swamp" then c.scatter({ "lantern" }, 6, 12, 24) end
end
function KIND.hut(c)
	if c.p.id == "witch_hut" then
		c.add("stilts", 0, -14, 180) c.add("cauldron", 9, 4, 0) c.scatter({ "mushroom", "mushroom", "lantern", "bones", "tree" }, 16, 9, 25, { v = "tree_dead" }) c.add("cage", -11, -4, 30)
	elseif c.p.id == "last_smith" then
		c.add("forgehut", 0, -15, 180) c.add("forgepit", 10, 3, 0) c.add("anvil", 5, -1, 20) c.add("weaponrack", -9, -3, 20) c.scatter({ "crates", "rock", "obsidian", "barrels" }, 14, 11, 25, { v = "ash" })
	else
		c.add("house", 0, -11, 180, { w = 14, d = 11, f = 1, roof = "5a6a3a", wall = "b89a6a", chimney = true, moss = true })
		c.add("garden", 11, 2, 0) c.add("bench", -4, -2, 180) c.add("woodpile", -10, -10, 90) c.add("bonfire", 2, 8, 0, { small = true })
		c.ring("fence", 16, 21, { len = 8.4 }, 0.1, false, 9) c.scatter({ "bush", "flowers", "barrels", "tree" }, 12, 12, 24, { v = "tree_round" })
	end
end
function KIND.shrine(c)
	c.add("runestone", 0, 0, 0)
	c.ring("menhir", 9, 15, nil, 0.2) c.ring("menhir", 5, 25, { s = 0.7 }, 0.5) c.ring("candles", 7, 8, nil, 0)
	c.scatter({ "flowers", "mushroom", "fern", "bush" }, 22, 9, 32) c.scatter({ "tree" }, 8, 26, 33, { v = "tree_birch" })
end
function KIND.goblin_camp(c)
	c.add("bonfire", 0, 0, 0, { spit = true })
	for i, a in { 0.3, 1.4, 2.6, 3.8, 5 } do c.try("gobtent", sin(a) * 19, cos(a) * 19, c.face(sin(a), cos(a)), { v = i % 3 + 1 }, 6) end
	for _, a in { 0.9, 4.4 } do c.try("gobtower", sin(a) * 33, cos(a) * 33, c.face(sin(a), cos(a)), nil, 4) end
	c.ring("gobfence", 20, c.r - 3, nil, 0.05, true, 11)
	c.scatter({ "gobdrum", "crates", "barrels", "cage", "bones", "meat", "spikes", "banner" }, 26, 9, 38, { color = "9a3a2a", v = "goblin" })
end
function KIND.raider_camp(c)
	c.add("bonfire", 0, 0, 0)
	c.add("bigtent", 0, -24, 180, { color = "a03a28" })
	for i, a in { 0.8, 2, 4.2, 5.4 } do c.try("tent", sin(a) * 22, cos(a) * 22, c.face(sin(a), cos(a)), { color = if i % 2 == 0 then "b8763a" else "8a3a2a", v = i }, 6) end
	for _, a in { 1.4, 4.9 } do c.try("watchtower", sin(a) * 33, cos(a) * 33, c.face(sin(a), cos(a)), nil, 4) end
	c.ring("palisade", 26, c.r - 3, { len = 9.6 }, 0.1, false, 11)
	c.scatter({ "crates", "barrels", "cage", "weaponrack", "wagon", "banner", "hay", "bones" }, 24, 9, 38, { color = "b03024" })
end
function KIND.cult_camp(c)
	c.add("cult", 0, 0, 0)
	c.ring("candles", 10, 12, nil, 0) c.ring("obelisk", 6, 20, { color = "ff5030" }, 0.3)
	for i, a in { 0.9, 2.3, 3.9, 5.3 } do c.try("tent", sin(a) * 30, cos(a) * 30, c.face(sin(a), cos(a)), { color = "4a2028", v = i }, 6) end
	c.scatter({ "cage", "bones", "banner", "rock", "obsidian", "candles" }, 24, 16, 40, { color = "d03020", v = "ash" })
end

------------------------------------------------------------ руины
function KIND.ruin(c)
	local id = c.p.id
	if id == "old_mill" then
		c.add("mill", 0, -6, 180) c.scatter({ "hay", "woodpile", "crates", "web", "bush", "barrels" }, 18, 10, 30) c.ring("fence", 14, 28, { len = 9, broken = true }, 0.2, false, 10)
		c.scatter({ "tree" }, 7, 22, 33, { v = "tree_round" })
	elseif id == "observatory" then
		c.add("sundial", 0, 0, 0) c.ring("pillar", 12, 21, { v = "tomb", h = 13 }, 0.12) c.ring("obelisk", 4, 30, { color = "ffcf50", v = "sand" }, pi / 4)
		c.scatter({ "pillar", "rubble", "ruinwall", "urns" }, 16, 24, 34, { v = "tomb", broken = true, h = 7, len = 8 })
	else
		c.add("runestone", 0, 0, 0, { color = "a060ff" })
		c.ring("pillar", 14, 26, { v = "void", h = 15 }, 0.1) c.ring("ruinwall", 9, 38, { len = 13, v = "void", h = 10 }, 0.3)
		c.scatter({ "bookshelf", "rubble", "table", "crystal", "pillar", "float" }, 26, 9, 36, { color = "a07aff", v = "void", broken = true, h = 6 })
	end
end
function KIND.village_ruin(c)
	local burnt = c.p.region == "ash"
	for i = 0, 6 do
		local a = i * 2 * pi / 7 + 0.4
		c.try("ruinhouse", sin(a) * 30, cos(a) * 30, c.face(sin(a), cos(a)), { w = 13 + i % 3, d = 11, burnt = burnt, v = i }, 6)
	end
	c.add("well", -7, -5, 0, { broken = true })
	c.ring("fence", 16, c.r - 4, { len = 8, broken = true }, 0.2, false, 10)
	c.scatter(if burnt then { "rubble", "bones", "firepatch", "wagon", "tree", "barrels" } else { "boat", "reeds", "reeds", "barrels", "rubble", "lantern", "tree", "mushroom" }, 26, 10, 44, { v = if burnt then "tree_burnt" else "tree_dead", burnt = burnt })
end
function KIND.webs(c)
	c.scatter({ "tree" }, 16, 13, 36, { v = "tree_dead", s = 1.25 })
	c.ring("web", 9, 22, nil, 0.2, false, 6) c.scatter({ "eggs", "eggs", "cocoon", "web", "bones" }, 30, 6, 35)
	c.add("eggs", 0, 0, 0, { s = 2.4 })
end
function KIND.shipwreck(c)
	c.add("ship", 0, 6, 24) c.add("ship", -24, -14, 100, { s = 0.62, v = 2 })
	c.scatter({ "crates", "barrels", "boat", "reeds", "bones", "rock", "lantern" }, 26, 16, 38, { v = "swamp" })
	c.add("mast", 22, -12, 40)
end
function KIND.oasis(c)
	c.add("pool", 0, 0, 0, { r = 13, dry = true })
	for i = 0, 8 do local a = i * 0.7 + 0.2 local r = 17 + i % 3 * 3 c.try("palm", sin(a) * r, cos(a) * r, i * 50, { dead = i % 2 == 0 }, 3) end
	c.try("ribs", 24, -20, 30, { s = 0.8 }) c.try("tent", -24, 24, c.face(-24, 24), { color = "c89a5a", v = 1 }) c.try("well", 26, 12, 0, { broken = true })
	c.scatter({ "bones", "rock", "urns", "bush" }, 18, 18, 40, { v = "sand" })
end
function KIND.arch(c)
	c.add("arch", 0, 0, 90)
	c.scatter({ "rock", "bones", "bigrock", "spire" }, 16, 16, 34, { v = "sand", s = 0.9 })
end
function KIND.lake(c)
	c.scatter({ "icespike", "icespike", "rock" }, 26, c.r - 16, c.r - 2, { v = "ice", s = 1.3 })
	c.try("ship", 20, -20, 130, { s = 0.6, frozen = true }) c.try("tent", -34, 30, c.face(-34, 30), { color = "8aa8c0", v = 1 }) c.try("bonfire", -27, 24, 0, { small = true })
	c.scatter({ "frozen" }, 6, 8, 34)
end
function KIND.den(c)
	c.add("cavemouth", 0, -28, 180, { v = "ice" })
	c.scatter({ "bones", "bones", "icespike", "rock", "bigrock", "frozen" }, 26, 12, 38, { v = "ice" })
	c.try("ribs", -20, 10, 70, { s = 0.7 })
end
function KIND.springs(c)
	c.add("pool", -12, -10, 0, { r = 8, hot = true }) c.add("pool", 13, -12, 0, { r = 9, hot = true }) c.add("pool", 14, 13, 0, { r = 7, hot = true })
	c.add("deck", 0, -22, 180) c.scatter({ "lantern", "rock", "bush", "bench" }, 18, 12, 32, { v = "ice" }) c.scatter({ "tree" }, 7, 26, 33, { v = "tree_snow" })
end
function KIND.tower(c)
	c.add("towerruin", 0, -4, 180) c.ring("palisade", 14, 30, { len = 8 }, 0.2, false, 10) c.add("bonfire", 0, 16, 0)
	c.scatter({ "icespike", "crates", "weaponrack", "bones", "banner", "rubble" }, 18, 13, 30, { color = "4a7ab8", v = "ice" })
end
function KIND.lava_bridge(c)
	c.ring("obelisk", 8, c.r - 6, { color = "ff6a20", s = 1.4 }, 0.2) c.scatter({ "obsidian", "obsidian", "rock", "firepatch", "bones" }, 30, 12, 38, { v = "ash", s = 1.3 })
end
function KIND.garden(c)
	if c.p.id == "star_bridge" then
		c.add("runestone", 0, 0, 0, { color = "ffe08a" }) c.ring("skyarch", 6, 25, nil, 0.52, false, 4) c.scatter({ "crystal", "flowers", "float", "fern" }, 26, 12, 38, { color = "ffd880" })
	else
		c.add("gianttree", 0, -26, 0, { v = "crystal", s = 0.55 }) c.ring("trellis", 10, 28, nil, 0.3) c.add("fountain", 0, 0, 0)
		c.scatter({ "crystal", "glowplant", "flowers", "bush", "float", "fern", "mushroom" }, 44, 8, 42, { color = "ff9ae0" }) c.scatter({ "tree" }, 8, 20, 40, { v = "tree_crystal" })
	end
end

------------------------------------------------------------ входы в подземелья и арены боссов
function KIND.entrance(c)
	local dg = c.p.dungeon
	c.add("dungeon", 0, -18, 180, { v = dg })
	c.add("bonfire", -14, 13, 0, { small = true }) c.add("board", -8, 9, 200)
	for s = -1, 1, 2 do c.add("lamp", s * 9, 2, 0) c.add("banner", s * 13, -7, 180, { color = Data.dungeons[dg].color }) end
	local list = { burrows = { "gobfence", "gobdrum", "bones", "spikes", "crates", "meat" }, mine = { "crates", "woodpile", "minecart", "rock", "barrels" }, crypt = { "grave", "grave", "candles", "tree", "bones" }, tomb = { "pillar", "urns", "obelisk", "rock", "rubble" }, citadel = { "icespike", "frozen", "rock", "pillar" }, forge = { "obsidian", "weaponrack", "firepatch", "anvil", "rock" }, voidcitadel = { "crystal", "float", "pillar", "obelisk" } }
	local look = { crypt = "tree_dead", tomb = "sand", citadel = "ice", forge = "ash", voidcitadel = "void", mine = "swamp", burrows = "goblin" }
	c.scatter(list[dg] or { "rock" }, 24, 13, c.r - 3, { v = look[dg], color = Data.dungeons[dg].color, broken = true, h = 8 })
end
function KIND.arena(c)
	local id, r = c.p.id, c.r
	if id == "elder_oak" then
		c.ring("menhir", 14, r - 5, { s = 1.2 }, 0.2) c.add("gianttree", 0, -r + 16, 0, { v = "oak" }) c.scatter({ "mushroom", "fern", "flowers", "bush" }, 34, r * 0.55, r - 7) c.scatter({ "tree" }, 9, r - 9, r - 3, { v = "tree_round", s = 1.3 })
	elseif id == "mother_pool" then
		c.scatter({ "reeds", "reeds", "mushroom", "lantern", "bones" }, 44, r * 0.6, r - 4) c.scatter({ "tree" }, 14, r - 11, r - 3, { v = "tree_swamp", s = 1.3 }) c.ring("menhir", 8, r - 7, nil, 0.3)
	elseif id == "leviathan" then
		for i = -2, 2 do c.add("ribs", i * 1.5, i * 17, 0, { s = 1.9 - math.abs(i) * 0.25 }) end
		c.add("skullbig", 0, -r + 12, 180, { s = 1.5 }) c.scatter({ "bones", "rock", "bigrock" }, 26, r * 0.62, r - 5, { v = "sand" })
	elseif id == "jotun_throne" then
		c.add("throne", 0, -r + 12, 180, { v = "ice", s = 1.5 }) c.ring("icespike", 22, r - 5, { s = 2.2 }, 0.1) c.scatter({ "frozen", "icespike", "rock" }, 22, r * 0.62, r - 8, { v = "ice", s = 1.3 })
	elseif id == "drake_nest" then
		c.add("nest", 0, -r * 0.4, 0) c.ring("obsidian", 20, r - 5, { s = 1.9 }, 0.1) c.scatter({ "firepatch", "bones", "obsidian", "rock", "ribs" }, 26, r * 0.6, r - 8, { v = "ash" })
	elseif id == "palm" then
		for i = 0, 4 do local a = pi + (i - 1.6) * 0.42 c.add("finger", sin(a) * (r - 8), cos(a) * (r - 8), c.face(sin(a), cos(a)), { s = if i == 0 then 0.8 else 1.05 - math.abs(i - 2.4) * 0.1 }) end
		c.scatter({ "crystal", "rubble", "float", "fern" }, 26, r * 0.55, r - 7, { color = "8ad0ff", v = "void" })
	else
		c.ring("pillar", 14, r - 6, { v = "void", h = 17, broken = true }, 0.2) c.ring("obelisk", 6, r * 0.66, { color = "b050ff", s = 1.3 }, 0.3) c.scatter({ "crystal", "float", "rubble" }, 30, r * 0.5, r - 7, { color = "b060ff", v = "void" })
	end
end

local cache = {}
function Layout.place(id: string)
	local q = cache[id]
	if q then return q end
	local p = Data.places[id]
	local c = maker(p)
	if KIND[p.kind] then KIND[p.kind](c) end
	local solids = {}
	for _, it in c.items do
		local cs, sn, v = cos(it.yaw), sin(it.yaw), LOW[it.t]
		local function put(x: number, z: number, r: number)
			x, z = x * it.s, z * it.s
			table.insert(solids, { x = it.x + x * cs + z * sn, z = it.z - x * sn + z * cs, r = r * it.s, v = v })
		end
		for _, b in Layout.shapes(it) do
			if b.r then put(b.x, b.z, b.r) else
				-- прямоугольник кругами (сервер считает клетками по 4 студа)
				local r = math.min(b.w, b.d) / 2
				local step = math.max(r * 1.5, 2.6)
				local nx, nz = math.max(1, math.ceil((b.w - 2 * r) / step) + 1), math.max(1, math.ceil((b.d - 2 * r) / step) + 1)
				for i = 0, nx - 1 do for j = 0, nz - 1 do put(b.x + (if nx == 1 then 0 else -b.w / 2 + r + i * (b.w - 2 * r) / (nx - 1)), b.z + (if nz == 1 then 0 else -b.d / 2 + r + j * (b.d - 2 * r) / (nz - 1)), r) end end
			end
		end
	end
	q = { items = c.items, solids = solids }
	cache[id] = q
	return q
end
--- Указатели и фонари вдоль дорог вне мест: { {t, x, z, yaw, to} }.
function Layout.roadside()
	local out = {}
	for n, rd in WorldMap.roads do
		if not rd.bridge then
			for i = 9, #rd.pts - 8, 14 do
				local a, b = rd.pts[i], rd.pts[i + 1]
				local dx, dz = b.x - a.x, b.z - a.z
				local l = sqrt(dx * dx + dz * dz)
				local s = if (i + n) % 2 == 0 then 10.5 else -10.5
				local x, z = a.x - dz / l * s, a.z + dx / l * s
				if not WorldMap.placeAt(x, z, 4) and WorldMap.roadAt(x, z) > 8 and WorldMap.slope(x, z) < 0.7 then table.insert(out, { t = "lamp", x = x, z = z, yaw = 0, s = 1, v = Data.places[rd.a].region }) end
			end
		end
	end
	return out
end
return Layout
