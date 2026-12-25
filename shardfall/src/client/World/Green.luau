--!nonstrict
--[[ Природа вокруг героя: деревья и камни из WorldMap.scatter и своя мелочь у ног, из запаса деталей и по кусочку за кадр.
Green.step(мс) — достроить не дольше стольких миллисекунд, покачать ближнее · Green.slow() — столкновения у стволов, список ближних
Green.hide(fade) — просветить кроны между камерой и героем · Green.clear() · Green.done — всё ли вокруг поставлено ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Models = Ctl.Shared.Models
local Flora, Kit = require(Models.Flora), require(Models.Kit)
local WorldMap = require(Ctl.Shared.Game.WorldMap)
local Rng = require(Ctl.Shared.Core.Rng)
local Here = require(script.Parent.Here)
local Height = require(script.Parent.Height)
local Weather = require(script.Parent.Weather)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local floor, sin, sqrt = math.floor, math.sin, math.sqrt
local SX, SZ, CELL = WorldMap.SX, WorldMap.SZ, 64

local Green = { done = false, count = 0 }
local BIG, SMALL = { 210, 270, 400 }, { 80, 115, 165 } -- на сколько видно крупное и мелкое, по ступеням качества
local SWAY = { 0, 45, 75 }
local SOLID, AWAY, KEEP = 80, CF(0, 6000, 0), 60
-- мелочь сверх общей расстановки: {вид, вес, мин., макс.}; только для глаз
local MEADOW = {
	town = { n = 4, { "flowers", 6, 0.7, 1.1 }, { "bush", 3, 0.6, 0.9 } },
	forest = { n = 5, { "fern", 5, 0.7, 1.3 }, { "flowers", 5, 0.7, 1.2 }, { "bush", 3, 0.6, 1.1 }, { "mushrooms", 2, 0.7, 1.4 }, { "rock_small", 2, 0.3, 0.6 } },
	swamp = { n = 8, { "reeds", 7, 0.7, 1.4 }, { "mushrooms", 4, 0.8, 1.7 }, { "fern", 4, 0.7, 1.3 }, { "rock_small", 2, 0.4, 0.7 } },
	canyon = { n = 7, { "bush_dry", 6, 0.6, 1.2 }, { "rock_red", 5, 0.14, 0.34 }, { "bones", 1, 0.5, 0.9 } },
	ice = { n = 7, { "bush_snow", 6, 0.6, 1.1 }, { "rock_snow", 4, 0.14, 0.32 }, { "ice_spike", 2, 0.22, 0.42 } },
	ash = { n = 7, { "rock_ash", 7, 0.14, 0.36 }, { "obsidian", 2, 0.2, 0.42 }, { "bones", 1, 0.5, 0.8 } },
	isles = { n = 9, { "glowplant", 6, 0.7, 1.3 }, { "fern", 5, 0.7, 1.2 }, { "flowers", 3, 0.7, 1.1 }, { "crystal", 1, 0.2, 0.4 } },
}
local SOFT = { bush = 0.05, flowers = 0.07, fern = 0.08, reeds = 0.08, bush_dry = 0.05, bush_snow = 0.03, glowplant = 0.06 }

local folder, trunks
local patches, shown, queue, qi = {}, {}, {}, 1
local pool, awayP, awayC = {}, {}, {}
local lastX, lastZ, lvl = 1e9, 1e9, 0
local rush = 0

---------------------------------------------------------------- что где растёт
local forms = {}
--- Высота и полуширина вида при размере 1.
local function form(q)
	local f = forms[q]
	if not f then
		local h, w = 0, 0
		for _, d in q do
			local s, p = d[3], d[2].Position
			h = math.max(h, p.Y + s.Y / 2)
			w = math.max(w, math.max(s.X, s.Z) / 2 + math.abs(p.X) * 0.5)
		end
		f = { h = h, w = w }
		forms[q] = f
	end
	return f
end
local function plant(kind: string, x: number, z: number, y: number, s: number, yaw: number, r: number)
	return { k = kind, x = x, z = z, y = y, s = s, yaw = yaw, r = r, v = floor(x * 7 + z * 13) % 997 + 1, tree = string.sub(kind, 1, 5) == "tree_", soft = SOFT[kind] or (if string.sub(kind, 1, 5) == "tree_" then 0.011 else nil) }
end
local function meadow(cx: number, cz: number, out)
	local x0, z0 = cx * CELL - SX, cz * CELL - SZ
	local rng = Rng.new(`meadow{cx},{cz}`)
	local set = MEADOW[WorldMap.regionAt(x0 + 32, z0 + 32)]
	if not set then return end
	local tot = 0
	for _, d in set do if type(d) == "table" then tot += d[2] end end
	for _ = 1, 3 do
		-- кучками: так живее, чем ровно
		local ax, az = x0 + rng:float(4, 60), z0 + rng:float(4, 60)
		for _ = 1, set.n do
			local a, d = rng:float(0, 6.283), sqrt(rng:float()) * 15
			local x, z = ax + math.cos(a) * d, az + sin(a) * d
			local roll, sr, yaw = rng:float() * tot, rng:float(), rng:float(0, 6.283)
			local pick
			for _, f in set do
				if type(f) == "table" then
					roll -= f[2]
					if roll < 0 then
						pick = f
						break
					end
				end
			end
			if pick and WorldMap.roadAt(x, z) > 8.5 and not WorldMap.placeAt(x, z, 2) then
				local h, _, water = WorldMap.column(x, z)
				if h and (not water or pick[1] == "reeds" and h > WorldMap.SEA - 1.6) then
					local mat = WorldMap.surface(x, z, h, 0)
					if mat ~= "CrackedLava" and mat ~= "Ice" then table.insert(out, plant(pick[1], x, z, h, pick[3] + (pick[4] - pick[3]) * sr, yaw, 0)) end
				end
			end
		end
	end
end
local function patch(k: number, cx: number, cz: number)
	local p = patches[k]
	if p then return p end
	p = { cx = cx, cz = cz, big = {}, small = {}, nb = 0, ns = 0 }
	for _, f in WorldMap.scatter(cx, cz) do table.insert(if f.r > 0 then p.big else p.small, plant(f.k, f.x, f.z, f.y, f.s, f.yaw, f.r)) end
	meadow(cx, cz, p.small)
	patches[k] = p
	return p
end

---------------------------------------------------------------- запас деталей
local function show(f, small: boolean)
	local q = Flora.proto(f.k, f.v)
	f.q = q
	if small and not f.exact then
		local y, sure = Height.exact(f.x, f.z, f.y)
		if sure then f.y, f.exact = y, true end
	end
	local root = CF(f.x, f.y - (if small then 0.12 else 0.35), f.z) * A(0, f.yaw, 0)
	local parts, base = table.create(#q), table.create(#q)
	for i, d in q do
		local list = pool[d]
		local p = list and table.remove(list)
		if not p then
			p = d[1]:Clone()
			p.CastShadow = not small and Here.level > 1
			p.Parent = folder
			Green.count += 1
		end
		local cf = root * (d[2].Rotation + d[2].Position * f.s)
		p.Size = d[3] * f.s
		p.CFrame = cf
		parts[i], base[i] = p, cf
	end
	f.parts, f.base, f.root = parts, base, root
end
local function drop(f)
	if not f.parts then return end
	for i, d in f.q do
		local p = f.parts[i]
		local list = pool[d]
		if not list then
			list = {}
			pool[d] = list
		end
		if #list < KEEP then
			table.insert(list, p)
			table.insert(awayP, p)
			table.insert(awayC, AWAY)
		else
			p:Destroy()
			Green.count -= 1
		end
	end
	f.parts, f.base = nil, nil
end
local function hideList(list) for _, f in list do drop(f) end end

---------------------------------------------------------------- что строить дальше
local function plan()
	local f = Here.focus
	lastX, lastZ = f.X, f.Z
	local rb, rs = BIG[lvl], SMALL[lvl]
	local mx, mz = floor((f.X + SX) / CELL), floor((f.Z + SZ) / CELL)
	local n = rb // CELL + 1
	table.clear(queue)
	qi = 1
	if math.abs(f.X) < SX + rb and math.abs(f.Z) < SZ + rb then
		for cx = math.max(0, mx - n), math.min(SX * 2 // CELL - 1, mx + n) do
			for cz = math.max(0, mz - n), math.min(SZ * 2 // CELL - 1, mz + n) do
				local k = cx * 100 + cz
				local d = sqrt((cx * CELL - SX + 32 - f.X) ^ 2 + (cz * CELL - SZ + 32 - f.Z) ^ 2)
				local s = shown[k]
				if d < rb and not (s and s.big) then table.insert(queue, { k = k, cx = cx, cz = cz, d = d, small = false }) end
				if d < rs and not (s and s.small) then table.insert(queue, { k = k, cx = cx, cz = cz, d = d + 40, small = true }) end
			end
		end
	end
	table.sort(queue, function(a, b) return a.d < b.d end)
	for k, s in shown do
		local p = s.p
		local d = sqrt((p.cx * CELL - SX + 32 - f.X) ^ 2 + (p.cz * CELL - SZ + 32 - f.Z) ^ 2)
		if d > rs + 40 and p.ns > 0 then
			hideList(p.small)
			p.ns, s.small = 0, nil
		end
		if d > rb + 60 then
			hideList(p.big)
			p.nb, s.big = 0, nil
			shown[k] = nil
		end
	end
end
local function flush()
	if #awayP == 0 then return end
	Workspace:BulkMoveTo(awayP, awayC, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(awayP) table.clear(awayC)
end
local function build(ms: number)
	local t0, lim = os.clock(), ms / 1000
	while qi <= #queue do
		local q = queue[qi]
		local s = shown[q.k]
		if not s then
			s = { p = patch(q.k, q.cx, q.cz) }
			shown[q.k] = s
		end
		local p = s.p
		local list, n = if q.small then p.small else p.big, if q.small then p.ns else p.nb
		local skip = if lvl == 1 then 2 else 1
		while n < #list do
			n += 1
			if n % skip == 0 and not list[n].parts then show(list[n], q.small) end
			if os.clock() - t0 > lim then
				if q.small then p.ns = n else p.nb = n end
				return
			end
		end
		if q.small then p.ns, s.small = n, true else p.nb, s.big = n, true end
		qi += 1
		if os.clock() - t0 > lim then return end
	end
end

---------------------------------------------------------------- ближнее: стволы, ветер
local near, sway, trees = {}, {}, {}
local used, free = {}, {}
local swP, swC = {}, {}
local turn = 0
--- Собирает то, что рядом с героем (10 раз в секунду, без новых таблиц).
function Green.slow()
	if not folder then return end
	local f = Here.focus
	table.clear(near) table.clear(sway) table.clear(trees)
	local mx, mz = floor((f.X + SX) / CELL), floor((f.Z + SZ) / CELL)
	local rs = SWAY[lvl] or 0
	for cx = mx - 2, mx + 2 do
		for cz = mz - 2, mz + 2 do
			local s = shown[cx * 100 + cz]
			if s and cz >= 0 then
				for _, p in s.p.big do
					if p.parts then
						local d = (p.x - f.X) ^ 2 + (p.z - f.Z) ^ 2
						if d < SOLID * SOLID then
							near[p] = true
							if p.tree or p.k == "spire" then table.insert(trees, p) end
						end
						if p.soft and d < rs * rs then table.insert(sway, p) end
					end
				end
				if rs > 0 then for _, p in s.p.small do if p.parts and p.soft and (p.x - f.X) ^ 2 + (p.z - f.Z) ^ 2 < rs * rs * 0.7 then table.insert(sway, p) end end end
			end
		end
	end
	for p, c in used do
		if not near[p] then
			used[p] = nil
			c.CFrame = AWAY
			table.insert(free, c)
		end
	end
	for p in near do
		if not used[p] then
			local c = table.remove(free) or Kit.part(trunks, V(26, 1, 1), AWAY, "ffffff", Enum.Material.SmoothPlastic, { shape = "Cylinder", tr = 1, shadow = false, name = "Trunk" })
			local r = p.r * p.s * (if p.tree then 0.62 else 0.85)
			c.Size = V(if p.k == "log" then 5 else 26, r * 2, r * 2)
			c.CanCollide = true
			c.CFrame = CF(p.x, p.y + (if p.k == "log" then 0 else 9), p.z) * A(0, 0, math.pi / 2)
			used[p] = c
		end
	end
end
local function wind()
	local n, t = 0, Here.t
	local w = 0.5 + Weather.wind.X * 1.1
	local hero = Here.pos
	for _, p in sway do
		if p.parts and Here.seen(p.x, p.y + 4, p.z, 9) then
			local a = p.soft * w
			local ph = p.x * 0.11 + p.z * 0.07
			local s = if p.tree then 0.9 else 1.7
			local ax, az = sin(t * s + ph) * a + a * 0.5, sin(t * s * 0.77 + ph * 1.9) * a * 0.7
			-- трава раздаётся перед героем
			if hero and not p.tree then
				local dx, dz = p.x - hero.X, p.z - hero.Z
				local d = dx * dx + dz * dz
				if d < 14 then
					local k = (1 - d / 14) * 0.45 / math.max(0.4, sqrt(d))
					ax, az = ax + dz * k, az - dx * k
				end
			end
			local c = CF(p.x, p.y, p.z)
			local m = c * A(ax, 0, az) * c:Inverse()
			for i, q in p.parts do
				n += 1
				swP[n], swC[n] = q, m * p.base[i]
			end
		end
	end
	if n == 0 then return end
	for i = n + 1, #swP do swP[i], swC[i] = nil, nil end
	Workspace:BulkMoveTo(swP, swC, Enum.BulkMoveMode.FireCFrameChanged)
end
--- Кроны и столбы между камерой и героем.
function Green.hide(fade)
	local a, b = Here.cam, Here.pos
	if not b then return end
	local dx, dz = b.X - a.X, b.Z - a.Z
	local len = dx * dx + dz * dz
	if len < 1 then return end
	for _, p in trees do
		if p.parts then
			local t = math.clamp(((p.x - a.X) * dx + (p.z - a.Z) * dz) / len, 0, 1)
			local ex, ez = a.X + dx * t - p.x, a.Z + dz * t - p.z
			local f = form(p.q)
			local w = f.w * p.s * 0.8 + 1.5
			local y = a.Y + (b.Y - a.Y) * t
			if t < 0.985 and ex * ex + ez * ez < w * w and y < p.y + f.h * p.s + 1 then for _, q in p.parts do fade:want(q, 0.78) end end
		end
	end
end

----------------------------------------------------------------
function Green.step(ms: number)
	if not folder then
		folder, trunks = Ctl.folder("Green"), Ctl.folder("Trunks")
	end
	if lvl ~= Here.level then
		Green.reset()
		lvl = Here.level
	end
	local f = Here.focus
	if (f.X - lastX) ^ 2 + (f.Z - lastZ) ^ 2 > 24 * 24 then plan() end
	if Here.jump then rush = 2 end
	rush = math.max(0, rush - Here.dt)
	if qi <= #queue then build(if rush > 0 then ms * 3 else ms) end
	flush()
	Green.done = qi > #queue
	turn += 1
	if #sway > 0 and (lvl == 3 or turn % 2 == 0) then wind() end
end
--- Убрать всё показанное, запас оставить.
function Green.reset()
	for k, s in shown do
		hideList(s.p.big)
		hideList(s.p.small)
		s.p.nb, s.p.ns = 0, 0
		shown[k] = nil
	end
	flush()
	table.clear(queue)
	qi, lastX, lastZ = 1, 1e9, 1e9
end
--- Убрать совсем, вместе с запасом.
function Green.clear()
	if not folder then return end
	Green.reset()
	folder:ClearAllChildren()
	trunks:ClearAllChildren()
	table.clear(pool) table.clear(used) table.clear(free) table.clear(near) table.clear(sway) table.clear(trees)
	Green.count, Green.done = 0, false
end
return Green
