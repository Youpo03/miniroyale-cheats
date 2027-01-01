--!nonstrict
--!native
--!optimize 2
--[[ Открытый мир в формулах: высота, материал, регион, уровень, проходимость, расстановка деревьев, лагерей и находок.
Один и тот же результат на сервере, клиенте и при запекании карты (tools/bake). Сетка грубых полей — 16 студов, дорог — 8. ]]
local Data = require(script.Parent.Parent.Data)
local Rng = require(script.Parent.Parent.Core.Rng)

local Map = {}
local SX, SZ = Data.world.size.x, Data.world.size.z
local SEA = 4
Map.SEA, Map.SX, Map.SZ = SEA, SX, SZ
Map.FLOOR = -36 -- низ материка
local noise = math.noise
local min, max, floor, abs, exp, sqrt, clamp = math.min, math.max, math.floor, math.abs, math.exp, math.sqrt, math.clamp

local REG = {}
Map.regions = REG
for i, r in Data.list.regions do REG[i] = r.id end
local NREG = #REG
local REGI = {}
for i, id in REG do REGI[id] = i end
local ISLES = REGI.isles

-- высоты площадок
local H = {
	hearth = 22, forest_edge = 22, whisper_glade = 28, ragged_ear = 26, hermit = 30, old_mill = 20, spider_hollow = 14, burrows = 30, elder_oak = 34,
	causeway = 12, mossford = 7, mine = 26, witch_hut = 8.5, ship_grave = 6, crypt = 11, mother_pool = 6.5,
	caravan = 26, raider_camp = 44, dead_oasis = 20, giant_arch = 40, observatory = 66, tomb = 34, leviathan = 20,
	watchpost = 36, frozen_lake = 46, hot_springs = 60, yeti_den = 74, howling_peak = 118, citadel = 104, jotun_throne = 128,
	ash_road = 28, burnt_village = 30, obsidian_bridge = 40, preachers = 34, last_smith = 52, forge = 62, drake_nest = 84,
	sky_stair = 44, hanging_gardens = 70, academy = 78, star_bridge = 96, palm = 106, void_citadel = 124, abyss_edge = 100,
}
local PL = {}
for i, p in Data.list.places do
	PL[i] = { p = p, x = p.x, z = p.z, r = p.r, h = p.h or H[p.id] or 24, reg = REGI[p.region], lvl = p.lvl, isle = p.region == "isles" and p.id ~= "sky_stair" }
end
Map.placeHeight = {}
for _, q in PL do Map.placeHeight[q.p.id] = q.h end

local function smooth(a: number, b: number, v: number): number
	local t = clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function fbm(x: number, z: number, s: number): number return noise(x / s, z / s, 0.37) + noise(x * 2.1 / s, z * 2.1 / s, 7.7) * 0.45 end

---------------------------------------------------------------- грубые поля
local CS = 16
local CW, CH = SX * 2 // CS + 1, SZ * 2 // CS + 1
local function f32(n: number) return buffer.create(n * 4) end
local rf, wf = buffer.readf32, buffer.writef32
local fMacro, fLvl, fRoad = f32(CW * CH), f32(CW * CH), f32(CW * CH)
local fReg = {}
for i = 1, NREG do fReg[i] = f32(CW * CH) end

for cz = 0, CH - 1 do
	for cx = 0, CW - 1 do
		local x, z = cx * CS - SX, cz * CS - SZ
		local wx, wz = x + noise(x / 130, z / 130, 3.1) * 70, z + noise(x / 130, z / 130, 9.4) * 70
		local best = table.create(NREG, 1e9)
		local sh, sl, sw, lw = 0, 0, 0, 0
		for _, q in PL do
			local dx, dz = wx - q.x, wz - q.z
			local d2 = dx * dx + dz * dz
			local d = sqrt(d2) - q.r * 0.5
			if d < best[q.reg] then best[q.reg] = d end
			local rx, rz = x - q.x, z - q.z
			local w = 1 / (rx * rx + rz * rz + 3600) ^ 1.35
			sh += q.h * w
			sw += w
			-- calm: у этого места спокойно далеко вокруг
			w *= q.p.calm or 1
			sl += q.lvl * w
			lw += w
		end
		local i = (cz * CW + cx) * 4
		wf(fMacro, i, sh / sw)
		wf(fLvl, i, sl / lw)
		wf(fRoad, i, 200)
		local m = 1e9
		for r = 1, NREG do m = min(m, best[r]) end
		local tot = 0
		local ws = table.create(NREG, 0)
		for r = 1, NREG do
			ws[r] = exp(-(best[r] - m) / 26)
			tot += ws[r]
		end
		for r = 1, NREG do wf(fReg[r], i, ws[r] / tot) end
	end
end

local function sample(f, x: number, z: number): number
	local gx, gz = clamp((x + SX) / CS, 0, CW - 1.001), clamp((z + SZ) / CS, 0, CH - 1.001)
	local ix, iz = floor(gx), floor(gz)
	local tx, tz = gx - ix, gz - iz
	local i = (iz * CW + ix) * 4
	local a, b = rf(f, i), rf(f, i + 4)
	local c, d = rf(f, i + CW * 4), rf(f, i + CW * 4 + 4)
	return (a + (b - a) * tx) * (1 - tz) + (c + (d - c) * tx) * tz
end

---------------------------------------------------------------- дороги
local RS = 8
local RW, RH = SX * 2 // RS + 1, SZ * 2 // RS + 1
local fRD, fRH = f32(RW * RH), f32(RW * RH)
for i = 0, RW * RH - 1 do wf(fRD, i * 4, 99) end
Map.roads = {}
for n, rd in Data.world.roads do
	local a, b
	for _, q in PL do
		if q.p.id == rd[1] then a = q elseif q.p.id == rd[2] then b = q end
	end
	local dx, dz = b.x - a.x, b.z - a.z
	local len = sqrt(dx * dx + dz * dz)
	local px, pz = -dz / len, dx / len
	local rng = Rng.new("road" .. rd[1] .. rd[2])
	local bridge = a.isle or b.isle
	local amp = if bridge then 0 else len * 0.1
	local o1, o2 = rng:float(-1, 1) * amp, rng:float(-1, 1) * amp
	local pts = {}
	local steps = max(4, floor(len / 6))
	for s = 0, steps do
		local t = s / steps
		-- кубическая кривая Безье с двумя сдвинутыми опорами
		local u = 1 - t
		local off = 3 * u * u * t * o1 + 3 * u * t * t * o2
		local x, z = a.x + dx * t + px * off, a.z + dz * t + pz * off
		-- высота меняется между краями площадок, а не между центрами
		local t0, t1 = a.r * 0.9 / len, 1 - b.r * 0.9 / len
		local h = a.h + (b.h - a.h) * smooth(t0, t1, t)
		pts[s + 1] = { x = x, z = z, h = h }
	end
	Map.roads[n] = { a = rd[1], b = rd[2], pts = pts, bridge = bridge, len = len }
	for s, p in pts do
		if not bridge then
			local cx, cz = floor((p.x + SX) / RS + 0.5), floor((p.z + SZ) / RS + 0.5)
			for gz = max(0, cz - 5), min(RH - 1, cz + 5) do
				for gx = max(0, cx - 5), min(RW - 1, cx + 5) do
					local ex, ez = gx * RS - SX - p.x, gz * RS - SZ - p.z
					local d = sqrt(ex * ex + ez * ez)
					local i = (gz * RW + gx) * 4
					if d < rf(fRD, i) then
						wf(fRD, i, d)
						wf(fRH, i, p.h)
					end
				end
			end
		end
		if s % 3 == 1 then
			local cx, cz = floor((p.x + SX) / CS + 0.5), floor((p.z + SZ) / CS + 0.5)
			for gz = max(0, cz - 8), min(CH - 1, cz + 8) do
				for gx = max(0, cx - 8), min(CW - 1, cx + 8) do
					local ex, ez = gx * CS - SX - p.x, gz * CS - SZ - p.z
					local d = sqrt(ex * ex + ez * ez)
					local i = (gz * CW + gx) * 4
					if d < rf(fRoad, i) then wf(fRoad, i, d) end
				end
			end
		end
	end
end
-- высоту дороги распространяем чуть дальше её края, чтобы интерполяция не ловила нули
for i = 0, RW * RH - 1 do if rf(fRD, i * 4) > 98 then wf(fRH, i * 4, -999) end end

--- Расстояние до ближайшей дороги (точно до 40 студов) и её высота.
local function roadAt(x: number, z: number): (number, number)
	local gx, gz = clamp((x + SX) / RS, 0, RW - 1.001), clamp((z + SZ) / RS, 0, RH - 1.001)
	local ix, iz = floor(gx), floor(gz)
	local tx, tz = gx - ix, gz - iz
	local i = (iz * RW + ix) * 4
	local j = i + RW * 4
	local d = (rf(fRD, i) * (1 - tx) + rf(fRD, i + 4) * tx) * (1 - tz) + (rf(fRD, j) * (1 - tx) + rf(fRD, j + 4) * tx) * tz
	if d > 45 then return d, 0 end
	local h, w = 0, 0
	for k, q in { i, i + 4, j, j + 4 } do
		local v = rf(fRH, q)
		if v > -900 then
			local ww = (if k % 2 == 1 then 1 - tx else tx) * (if k <= 2 then 1 - tz else tz) + 1e-4
			h += v * ww
			w += ww
		end
	end
	if w == 0 then return 99, 0 end
	return d, h / w
end
Map.roadAt = roadAt

---------------------------------------------------------------- рельеф регионов
local RELIEF = {
	town = function(x, z) return fbm(x, z, 150) * 4 end,
	forest = function(x, z) return fbm(x, z, 150) * 13 + noise(x / 38, z / 38, 1.5) * 4 end,
	swamp = function(x, z) return fbm(x, z, 85) * 6 + noise(x / 26, z / 26, 2.2) * 2.6 - 8 end,
	canyon = function(x, z)
		local m = noise(x / 135, z / 135, 4.4) + noise(x / 60, z / 60, 8.8) * 0.28
		return smooth(0.13, 0.2, m) * 24 + smooth(0.34, 0.4, m) * 20 + smooth(0.52, 0.57, m) * 16 - smooth(-0.3, -0.42, m) * 7 + noise(x / 30, z / 48, 5.1) * 2.2
	end,
	ice = function(x, z)
		local r = 1 - abs(noise(x / 165, z / 165, 6.6)) * 2.1
		return max(0, r) ^ 2.4 * 62 - 10 + noise(x / 44, z / 44, 3.3) * 6
	end,
	ash = function(x, z)
		local s = max(0, noise(x / 70, z / 70, 12.1) - 0.28)
		return fbm(x, z, 120) * 11 + s * 70
	end,
	isles = function() return 0 end,
}
local RF = {}
for i, id in REG do RF[i] = RELIEF[id] or RELIEF.forest end
local EDGE = { town = -18, forest = -22, swamp = -20, canyon = -20, ice = 170, ash = -20, isles = 0 }
local EDGEV = {}
for i, id in REG do EDGEV[i] = EDGE[id] or -20 end

--- Прожилка лавы: 0..1.
local function lavaAt(x: number, z: number): number
	local v = abs(noise(x / 110 + 40, z / 110, 2.9) + noise(x / 37, z / 37, 6.1) * 0.22)
	return smooth(0.055, 0.03, v)
end

local BUCKET = 128
local buckets = {}
for _, q in PL do
	local R = q.r + 60
	for bx = floor((q.x - R + SX) / BUCKET), floor((q.x + R + SX) / BUCKET) do
		for bz = floor((q.z - R + SZ) / BUCKET), floor((q.z + R + SZ) / BUCKET) do
			local k = bz * 64 + bx
			buckets[k] = buckets[k] or {}
			table.insert(buckets[k], q)
		end
	end
end
local EMPTY = {}
local function near(x: number, z: number) return buckets[floor((z + SZ) / BUCKET) * 64 + floor((x + SX) / BUCKET)] or EMPTY end

--- Место, внутри площадки которого находится точка.
function Map.placeAt(x: number, z: number, extra: number?)
	for _, q in near(x, z) do
		local dx, dz = x - q.x, z - q.z
		local R = q.r + (extra or 0)
		if dx * dx + dz * dz <= R * R then return q.p end
	end
	return nil
end

--- Веса регионов в точке: индекс главного и сам вес островов.
local function mainRegion(x: number, z: number): (number, number)
	local b, bv = 1, -1
	for i = 1, NREG do
		local v = sample(fReg[i], x, z)
		if v > bv then b, bv = i, v end
	end
	return b, bv
end
function Map.regionAt(x: number, z: number): string
	local p = Map.placeAt(x, z, 10)
	if p then return p.region end
	return REG[(mainRegion(x, z))]
end
function Map.levelAt(x: number, z: number): number
	local r = Data.regions[Map.regionAt(x, z)]
	return clamp(floor(sample(fLvl, x, z) + 0.5), r.lvl[1], r.lvl[2])
end

local function islandColumn(x: number, z: number, list): (number?, number?)
	-- летающие острова: у каждого места свой, толщина убывает к краю
	local top, bottom
	for _, q in list do
		if q.isle then
			local dx, dz = x - q.x, z - q.z
			local d = sqrt(dx * dx + dz * dz)
			local ang = math.atan2(dz, dx)
			local R = q.r + 15 + noise(math.cos(ang) * 1.7 + q.x * 0.01, math.sin(ang) * 1.7 + q.z * 0.01, 5.5) * 16
			if d < R then
				local e = d / R
				local h = q.h + noise(x / 20, z / 20, 4.2) * 1.4 * smooth(q.r * 0.6, q.r, d) - smooth(R - 9, R, d) * 3
				local th = (1 - e * e) * R * 0.62 + 5 + noise(x / 13, z / 13, 8.1) * 5
				top, bottom = h, h - max(3, th)
			end
		end
	end
	return top, bottom
end

-- Веса регионов в точке складываются в W; заодно главный регион, общая высота и даль от дорог — всё с одной сетки за один проход.
local W = table.create(NREG, 0)
local ALL = {}
for i = 1, NREG do ALL[i] = i end
local function fields(x: number, z: number, act): (number, number, number)
	local gx, gz = clamp((x + SX) / CS, 0, CW - 1.001), clamp((z + SZ) / CS, 0, CH - 1.001)
	local ix, iz = floor(gx), floor(gz)
	local tx, tz = gx - ix, gz - iz
	local uz = 1 - tz
	local i = (iz * CW + ix) * 4
	local j = i + CW * 4
	local b, bv = 1, -1
	for _, r in act do
		local f = fReg[r]
		local p, q = rf(f, i), rf(f, j)
		local v = (p + (rf(f, i + 4) - p) * tx) * uz + (q + (rf(f, j + 4) - q) * tx) * tz
		W[r] = v
		if v > bv then b, bv = r, v end
	end
	local p, q = rf(fMacro, i), rf(fMacro, j)
	local macro = (p + (rf(fMacro, i + 4) - p) * tx) * uz + (q + (rf(fMacro, j + 4) - q) * tx) * tz
	p, q = rf(fRoad, i), rf(fRoad, j)
	return b, macro, (p + (rf(fRoad, i + 4) - p) * tx) * uz + (q + (rf(fRoad, j + 4) - q) * tx) * tz
end
-- Высота материка; веса регионов уже лежат в W. nil — обрыв над пустотой.
local function land(x: number, z: number, list, act, main: number, macro: number, far: number, rd: number, rh: number): number?
	local wi = W[ISLES]
	local roadW = smooth(30, 9, rd)
	local pw, ph = 0, 0
	for _, q in list do
		if not q.isle then
			local dx, dz = x - q.x, z - q.z
			local d = sqrt(dx * dx + dz * dz)
			local w = smooth(q.r + 38, q.r + 2, d)
			if w > pw then pw, ph = w, q.h end
		end
	end
	if wi > 0.5 and roadW < 0.6 and pw < 0.5 then return nil end
	local h = macro
	local relief, edge = 0, 0
	for _, i in act do
		if i ~= ISLES then
			local w = W[i]
			if w > 0.02 then relief += RF[i](x, z) * w end
			edge += EDGEV[i] * w
		end
	end
	-- у дорог горы расступаются
	relief *= 0.18 + 0.82 * smooth(16, 95, far)
	h += relief
	-- края мира
	local e = min(SX - abs(x), SZ - abs(z))
	if e < 130 then h += (edge - h) * smooth(130, 25, e) * (if edge > 0 then 0.75 else 1) end
	h = h + (rh - h) * roadW
	h = h + (ph - h) * pw
	if wi > 0.3 then h -= smooth(0.3, 0.5, wi) * 3 * (1 - max(roadW, pw)) end
	if REG[main] == "ash" and pw < 0.05 and roadW < 0.1 then
		local l = lavaAt(x, z)
		if l > 0 then h -= l * 4 end
	end
	return h
end

--- Верх земли, низ столба, уровень воды (или nil). Верх nil — пустота.
function Map.column(x: number, z: number): (number?, number?, number?)
	if abs(x) > SX or abs(z) > SZ then return nil, nil, nil end
	local list = near(x, z)
	local it, ib = islandColumn(x, z, list)
	if it then return it, ib, nil end
	local main, macro, far = fields(x, z, ALL)
	local rd, rh = roadAt(x, z)
	local h = land(x, z, list, ALL, main, macro, far, rd, rh)
	if not h then return nil, nil, nil end
	return h, Map.FLOOR, if h < SEA then SEA else nil
end

--- Высота поверхности для существ: земля, мосты и лёд. nil — пустота.
function Map.height(x: number, z: number): number?
	local h = Map.column(x, z)
	local b = Map.bridgeAt(x, z)
	if b and (not h or b > h) then return b end
	return h
end

--- Высота моста под точкой (мосты островов).
function Map.bridgeAt(x: number, z: number): number?
	for _, r in Map.bridges do
		if x > r.x1 and x < r.x2 and z > r.z1 and z < r.z2 then
			local t = ((x - r.ax) * r.dx + (z - r.az) * r.dz) / r.len
			if t >= 0 and t <= r.len then
				local side = abs((x - r.ax) * -r.dz + (z - r.az) * r.dx) / r.len
				if side <= 8 then return Map.bridgeY(r, t) end
			end
		end
	end
	return nil
end
function Map.bridgeY(r, t: number): number
	local k = t / r.len
	local base = r.ah + (r.bh - r.ah) * smooth(r.t0, r.t1, k)
	return base + math.sin(clamp((k - r.t0) / (r.t1 - r.t0), 0, 1) * math.pi) * r.arch
end
Map.bridges = {}
for _, r in Map.roads do
	if r.bridge then
		local a, b = r.pts[1], r.pts[#r.pts]
		local pa, pb = Data.places[r.a], Data.places[r.b]
		local dx, dz = b.x - a.x, b.z - a.z
		table.insert(Map.bridges, {
			a = r.a, b = r.b, ax = a.x, az = a.z, bx = b.x, bz = b.z, dx = dx, dz = dz, len = r.len, ah = a.h, bh = b.h, arch = 5, t0 = pa.r * 0.92 / r.len, t1 = 1 - pb.r * 0.92 / r.len,
			x1 = min(a.x, b.x) - 9, x2 = max(a.x, b.x) + 9, z1 = min(a.z, b.z) - 9, z2 = max(a.z, b.z) + 9,
		})
	end
end

function Map.slope(x: number, z: number): number
	local a, b, c, d = Map.column(x - 2, z), Map.column(x + 2, z), Map.column(x, z - 2), Map.column(x, z + 2)
	if not (a and b and c and d) then return 9 end
	return sqrt((b - a) ^ 2 + (d - c) ^ 2) / 4
end

-- rd — до дороги, n — пятна, p — место, reg — регион
local function skin(x: number, z: number, h: number, slope: number, rd: number, n: number, p, reg: string): (string, string)
	local onRoad = rd < 7.5 + n * 2.5
	if reg == "town" then
		if p then
			local d = sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2)
			if d < 52 + n * 4 then return "Cobblestone", "Ground" end
			if d < 150 and (abs((x - p.x)) < 9 or abs((z - p.z)) < 9) then return "Pavement", "Ground" end
		end
		if onRoad then return "Pavement", "Ground" end
		if slope > 1 then return "Rock", "Rock" end
		return "Grass", "Ground"
	elseif reg == "forest" then
		if h < SEA + 1.5 then return "Sand", "Ground" end
		if slope > 1.05 then return "Rock", "Rock" end
		if onRoad or (p and n > 0.12) then return "Ground", "Ground" end
		return "Grass", "Ground"
	elseif reg == "swamp" then
		if slope > 1.2 then return "Rock", "Rock" end
		if onRoad then return "Ground", "Mud" end
		return if h < SEA + 0.8 or n > 0.16 then "Mud" else "Asphalt", "Mud"
	elseif reg == "canyon" then
		if slope > 0.7 then return "Sandstone", "Sandstone" end
		if onRoad then return "Sandstone", "Sandstone" end
		return if n > 0.3 then "Sandstone" else "Sand", "Sandstone"
	elseif reg == "ice" then
		if p and p.id == "frozen_lake" and (x - p.x) ^ 2 + (z - p.z) ^ 2 < (p.r - 6 + n * 6) ^ 2 then return "Ice", "Glacier" end
		if slope > 1.5 then return "Rock", "Rock" end
		if slope > 0.95 then return "Glacier", "Rock" end
		return "Snow", "Glacier"
	elseif reg == "ash" then
		if not p and rd > 14 and lavaAt(x, z) > 0.35 then return "CrackedLava", "Basalt" end
		if onRoad then return "Slate", "Basalt" end
		return if n > 0.22 and slope < 0.8 then "Slate" else "Basalt", "Basalt"
	end
	if slope > 0.9 then return "Limestone", "Limestone" end
	if p and n > 0.2 then return "Limestone", "Limestone" end
	return "LeafyGrass", "Limestone"
end
--- Материал поверхности: верхний слой и основа (имена Enum.Material).
function Map.surface(x: number, z: number, h: number, slope: number): (string, string)
	local rd = roadAt(x, z)
	local n = noise(x / 24, z / 24, 1.1)
	local p = Map.placeAt(x, z, 6 + n * 8)
	return skin(x, z, h, slope, rd, n, p, if p then p.region else REG[(mainRegion(x + n * 12, z - n * 12))])
end

---------------------------------------------------------------- участки рельефа
local VOID = -1e9
Map.VOID = VOID
--[[ Участок 64×64 сразу: 16×16 столбов, середина столба (i, j) — x0 + 2 + i*4, z0 + 2 + j*4, номер j*16 + i.
Общее для участка (дороги, места, регионы) ищется один раз, поэтому это в несколько раз быстрее, чем column по одному.
top — верх (VOID — пустота), bot — низ, isle — столб летающего острова. ]]
function Map.block(cx: number, cz: number)
	local x0, z0 = cx * 64 - SX, cz * 64 - SZ
	local list, isles = {}, false
	for _, q in PL do
		local R = q.r + 62
		if q.x > x0 - R and q.x < x0 + 64 + R and q.z > z0 - R and q.z < z0 + 64 + R then
			table.insert(list, q)
			if q.isle then isles = true end
		end
	end
	local road = false
	for iz = (z0 + SZ) // RS, min(RH - 1, (z0 + SZ) // RS + 8) do
		for ix = (x0 + SX) // RS, min(RW - 1, (x0 + SX) // RS + 8) do
			if rf(fRD, (iz * RW + ix) * 4) < 46 then road = true break end
		end
		if road then break end
	end
	-- какие регионы вообще есть рядом и нет ли среди них бесспорного
	local act, sure = {}, nil
	for r = 1, NREG do
		local lo, hi = 1, 0
		for iz = max(0, (z0 + SZ) // CS - 1), min(CH - 1, (z0 + SZ) // CS + 5) do
			for ix = max(0, (x0 + SX) // CS - 1), min(CW - 1, (x0 + SX) // CS + 5) do
				local v = rf(fReg[r], (iz * CW + ix) * 4)
				lo, hi = min(lo, v), max(hi, v)
			end
		end
		W[r] = 0
		if hi > 1e-5 then table.insert(act, r) end
		if lo > 0.5 then sure = REG[r] end
	end
	local top, bot, isle = f32(256), f32(256), if isles then buffer.create(256) else nil
	for j = 0, 15 do
		local z = z0 + 2 + j * 4
		for i = 0, 15 do
			local x = x0 + 2 + i * 4
			local k = j * 16 + i
			local t, b
			if isles then t, b = islandColumn(x, z, list) end
			if t then
				buffer.writeu8(isle :: buffer, k, 1)
			else
				local main, macro, far = fields(x, z, act)
				local rd, rh = 99, 0
				if road then rd, rh = roadAt(x, z) end
				t, b = land(x, z, list, act, main, macro, far, rd, rh), Map.FLOOR
			end
			wf(top, k * 4, t or VOID)
			wf(bot, k * 4, b)
		end
	end
	return { x0 = x0, z0 = z0, top = top, bot = bot, isle = isle, list = list, road = road, sure = sure }
end
--- Материал столба участка: то же, что surface, но с готовыми данными участка.
function Map.blockSkin(b, x: number, z: number, h: number, slope: number): (string, string)
	local rd = if b.road then (roadAt(x, z)) else 99
	local n = noise(x / 24, z / 24, 1.1)
	local p
	local extra = 6 + n * 8
	for _, q in b.list do
		local dx, dz, R = x - q.x, z - q.z, q.r + extra
		if dx * dx + dz * dz <= R * R then p = q.p break end
	end
	return skin(x, z, h, slope, rd, n, p, if p then p.region else b.sure or REG[(mainRegion(x + n * 12, z - n * 12))])
end

---------------------------------------------------------------- расстановка
-- природа региона: {вид, вес, радиус преграды (0 — не мешает), мин. и макс. размер}
Map.FLORA = {
	town = { gap = 26, { "tree_round", 6, 2, 0.9, 1.3 }, { "bush", 6, 0, 0.8, 1.2 }, { "flowers", 5, 0, 0.8, 1.2 }, { "rock_small", 2, 1.4, 0.8, 1.2 } },
	forest = { gap = 14, { "tree_round", 10, 2.2, 0.9, 1.7 }, { "tree_birch", 6, 1.6, 0.9, 1.5 }, { "tree_pine", 5, 2, 1, 1.7 }, { "bush", 9, 0, 0.8, 1.5 }, { "fern", 10, 0, 0.8, 1.6 }, { "rock", 3, 3, 0.7, 1.4 }, { "rock_small", 3, 1.4, 0.8, 1.4 }, { "mushrooms", 4, 0, 0.8, 1.6 }, { "log", 2, 2.2, 0.9, 1.2 }, { "flowers", 5, 0, 0.8, 1.3 } },
	swamp = { gap = 16, { "tree_swamp", 9, 2.4, 0.9, 1.6 }, { "tree_willow", 5, 2.4, 0.9, 1.4 }, { "tree_dead", 5, 1.6, 0.8, 1.4 }, { "reeds", 12, 0, 0.8, 1.5 }, { "mushrooms", 6, 0, 1, 2 }, { "log", 3, 2.2, 0.9, 1.3 }, { "rock_small", 3, 1.4, 0.8, 1.4 }, { "fern", 5, 0, 0.8, 1.4 } },
	canyon = { gap = 26, { "cactus", 6, 1.4, 0.8, 1.5 }, { "rock_red", 6, 3.4, 0.7, 1.8 }, { "tree_dead", 3, 1.6, 0.7, 1.1 }, { "bush_dry", 8, 0, 0.8, 1.3 }, { "bones", 2, 1.5, 0.8, 1.6 }, { "spire", 2, 5, 0.8, 1.5 } },
	ice = { gap = 19, { "tree_snow", 11, 2, 0.9, 1.7 }, { "rock_snow", 5, 3.2, 0.7, 1.7 }, { "ice_spike", 4, 2, 0.7, 1.7 }, { "bush_snow", 5, 0, 0.8, 1.3 }, { "rock_small", 2, 1.4, 0.8, 1.4 } },
	ash = { gap = 21, { "tree_burnt", 8, 1.6, 0.8, 1.5 }, { "rock_ash", 7, 3.2, 0.7, 1.9 }, { "obsidian", 4, 2.4, 0.7, 1.7 }, { "bones", 2, 1.5, 0.8, 1.5 }, { "vent", 2, 2, 0.8, 1.3 } },
	isles = { gap = 13, { "tree_crystal", 5, 1.8, 0.8, 1.5 }, { "crystal", 5, 1.6, 0.6, 1.6 }, { "glowplant", 9, 0, 0.8, 1.6 }, { "fern", 7, 0, 0.8, 1.3 }, { "rock_isle", 4, 2.6, 0.6, 1.3 } },
}
--- Природа одного участка 64×64: список {k, x, z, y, s, yaw, r}.
function Map.scatter(cx: number, cz: number)
	local out = {}
	local x0, z0 = cx * 64 - SX, cz * 64 - SZ
	local rng = Rng.new(`flora{cx},{cz}`)
	local reg0 = Map.regionAt(x0 + 32, z0 + 32)
	local gap = Map.FLORA[reg0].gap
	local n = floor(64 / gap + 0.5)
	local step = 64 / n
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = x0 + (i + rng:float(0.1, 0.9)) * step, z0 + (j + rng:float(0.1, 0.9)) * step
			local roll, sr, yaw = rng:float(), rng:float(), rng:float(0, 6.283)
			local reg = Map.regionAt(x, z)
			local list = Map.FLORA[reg]
			local tot = 0
			for _, f in list do if type(f) == "table" then tot += f[2] end end
			roll *= tot
			local pick
			for _, f in list do
				if type(f) == "table" then
					roll -= f[2]
					if roll < 0 then pick = f break end
				end
			end
			local dens = noise(x / 75, z / 75, 15.5)
			if pick and dens > -0.28 then
				local rd = roadAt(x, z)
				local p = Map.placeAt(x, z, 4)
				local need = if pick[3] > 0 then 13 else 9
				if rd > need and (not p or (p.r > 40 and p.kind ~= "town" and p.kind ~= "arena" and pick[3] == 0)) then
					local h, _, water = Map.column(x, z)
					local sl = if h then Map.slope(x, z) else 9
					if h and not water and sl < 0.85 and (reg ~= "ash" or lavaAt(x, z) < 0.05) then
						table.insert(out, { k = pick[1], x = x, z = z, y = h, s = pick[4] + (pick[5] - pick[4]) * sr, yaw = yaw, r = pick[3] })
					end
				end
			end
		end
	end
	return out
end

--- Лагеря монстров: постоянные точки по всему миру. {id, x, z, region, place?, lvl}
function Map.camps()
	if Map._camps then return Map._camps end
	local out = {}
	local rng = Rng.new("camps")
	for _, q in PL do
		local p = q.p
		if p.mobs and not p.boss then
			local n = if p.dense then 4 else 2
			for i = 1, n do
				local a = i / n * 6.283 + rng:float(0, 1)
				local d = p.r * (if n > 2 then 0.55 else 0.4)
				local x, z = p.x + math.cos(a) * d, p.z + math.sin(a) * d
				table.insert(out, { x = x, z = z, region = p.region, place = p.id, lvl = p.lvl, r = p.r * 0.35 })
			end
		end
	end
	-- вокруг первых мест — лагеря для тех, кто только начал
	local ring = #out
	for _, q in PL do
		local p = q.p
		for i = 1, p.ring or 0 do
			for try = 1, 14 do
				local a = (i - 0.5) / p.ring * 6.283 + rng:float(-0.35, 0.35)
				local d = p.r + rng:float(36, 64 + try * 3)
				local x, z = p.x + math.cos(a) * d, p.z + math.sin(a) * d
				local h, _, water = Map.column(x, z)
				local near = false
				for k = ring + 1, #out do if (out[k].x - x) ^ 2 + (out[k].z - z) ^ 2 < 46 ^ 2 then near = true end end
				if h and not water and not near and roadAt(x, z) > 15 and Map.regionAt(x, z) == p.region and not Map.placeAt(x, z, 26) and Map.slope(x, z) < 0.6 then
					table.insert(out, { x = x, z = z, region = p.region, lvl = p.lvl + (if d > p.r + 60 then 1 else 0), r = 12 })
					break
				end
			end
		end
	end
	local last = #out
	local gap = 84
	for gx = 0, SX * 2 // gap do
		for gz = 0, SZ * 2 // gap do
			local x, z = -SX + (gx + rng:float(0.15, 0.85)) * gap, -SZ + (gz + rng:float(0.15, 0.85)) * gap
			local h, _, water = Map.column(x, z)
			local rd = roadAt(x, z)
			local reg = Map.regionAt(x, z)
			if h and not water and rd > 20 and not Map.placeAt(x, z, 26) and reg ~= "town" and Map.slope(x, z) < 0.6 and min(SX - abs(x), SZ - abs(z)) > 60 and rng:chance(0.86) then
				local near = false
				for k = ring + 1, last do if (out[k].x - x) ^ 2 + (out[k].z - z) ^ 2 < 52 ^ 2 then near = true end end
				if near then continue end
				table.insert(out, { x = x, z = z, region = reg, lvl = Map.levelAt(x, z), r = 14 })
			end
		end
	end
	for i, c in out do c.id = i end
	Map._camps = out
	return out
end

--- Кто водится в лагере: {монстр, вес, с какого уровня лагеря}. Слабым лагерям тяжёлые и дальнобойные не достаются.
local pools = {}
function Map.campMobs(c)
	local src = c.place and Data.places[c.place].mobs or Data.regions[c.region].mobs
	local key = (c.place or c.region) .. c.lvl
	local out = pools[key]
	if not out then
		out = {}
		for _, m in src do if c.lvl >= (m[3] or 0) then table.insert(out, m) end end
		if #out == 0 then out = src end
		pools[key] = out
	end
	return out
end

--- Растения и руда для сбора: {id, k, x, z, mat, region}
local NODE = {
	forest = { { "herb", "moonherb" }, { "ore", "scrap" } }, swamp = { { "herb", "moonherb" }, { "herb", "ichor" } }, canyon = { { "ore", "scrap" }, { "ore", "essence" } },
	ice = { { "ore", "frost_salt" }, { "ore", "scrap" } }, ash = { { "ore", "ember_ash" }, { "ore", "essence" } }, isles = { { "crystal", "starmetal" }, { "crystal", "essence" }, { "herb", "moonherb" } },
}
function Map.nodes()
	if Map._nodes then return Map._nodes end
	local out = {}
	local rng = Rng.new("nodes")
	local count = {}
	for _ = 1, 4200 do
		local x, z = rng:float(-SX + 80, SX - 80), rng:float(-SZ + 80, SZ - 80)
		local reg = Map.regionAt(x, z)
		local pick = rng:float()
		if NODE[reg] and (count[reg] or 0) < 22 then
			local h, _, water = Map.column(x, z)
			local p = Map.placeAt(x, z, 2)
			if h and not water and Map.slope(x, z) < 0.6 and roadAt(x, z) > 11 and not (p and (p.kind == "arena" or p.kind == "entrance")) then
				local ok = true
				for _, o in out do if (o.x - x) ^ 2 + (o.z - z) ^ 2 < 70 ^ 2 then ok = false break end end
				if ok then
					local k = NODE[reg][floor(pick * #NODE[reg]) + 1]
					count[reg] = (count[reg] or 0) + 1
					table.insert(out, { id = #out + 1, k = k[1], mat = k[2], x = x, z = z, region = reg, lvl = Map.levelAt(x, z) })
				end
			end
		end
	end
	Map._nodes = out
	return out
end

return Map
