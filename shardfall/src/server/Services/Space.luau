--!nonstrict
--[[ Пространства: открытый мир и экземпляры подземелий. Сетка 4 студа для ходьбы монстров, видимости и поиска пути, хеш соседей.
Клетка: 1 — можно идти, 0 — стена (закрывает обзор), 2 — яма, вода или дерево (идти нельзя, стрелять можно).
Координаты подземелья — мировые: origin + план. ]]
local RS = game:GetService("ReplicatedStorage")
local WorldMap = require(RS.Shared.Game.WorldMap)
local Layout = require(RS.Shared.Game.Layout)
local Data = require(RS.Shared.Data)
local Svc = require(script.Parent.Parent.Svc)

local Space = { all = {} }
local S = {}
S.__index = S
local CELL = 4
Space.CELL = CELL
local floor, abs, sqrt, max, min, clamp = math.floor, math.abs, math.sqrt, math.max, math.min, math.clamp
local HASH = 24
local nextId = 0

local function new(kind: string)
	nextId += 1
	local s = setmetatable({ id = nextId, kind = kind, actors = {}, heroes = {}, hash = {}, flows = {} }, S)
	Space.all[s.id] = s
	return s
end

---------------------------------------------------------------- мир
local CH = 16 -- клеток в стороне участка (64 студа)
local N1 = CH + 1
function Space.newWorld()
	local s = new("world")
	s.chunks = {}
	s.ox, s.oz = 0, 0
	return s
end
local function buildChunk(s, cx: number, cz: number)
	local x0, z0 = cx * 64 - WorldMap.SX, cz * 64 - WorldMap.SZ
	local hs, cells = buffer.create(N1 * N1 * 4), buffer.create(CH * CH)
	local gap = {}
	for j = 0, CH do
		for i = 0, CH do
			local x, z = x0 + i * CELL, z0 + j * CELL
			local h = WorldMap.height(x, z)
			local k = j * N1 + i
			if not h then
				gap[k] = true
				h = -40
			end
			buffer.writef32(hs, k * 4, h)
		end
	end
	for j = 0, CH - 1 do
		for i = 0, CH - 1 do
			local k = j * N1 + i
			local v = 1
			if gap[k] or gap[k + 1] or gap[k + N1] or gap[k + N1 + 1] then v = 2
			else
				local a, b, c, d = buffer.readf32(hs, k * 4), buffer.readf32(hs, k * 4 + 4), buffer.readf32(hs, (k + N1) * 4), buffer.readf32(hs, (k + N1) * 4 + 4)
				local lo, hi = min(a, b, c, d), max(a, b, c, d)
				local x, z = x0 + (i + 0.5) * CELL, z0 + (j + 0.5) * CELL
				if hi - lo > 4.6 then v = 0
				elseif lo < WorldMap.SEA - 2.6 then v = 2
				elseif abs(x) > WorldMap.SX - 26 or abs(z) > WorldMap.SZ - 26 then v = 2 end
			end
			buffer.writeu8(cells, j * CH + i, v)
		end
	end
	local function block(x: number, z: number, r: number, value: number)
		for j = max(0, floor((z - r - z0) / CELL)), min(CH - 1, floor((z + r - z0) / CELL)) do
			for i = max(0, floor((x - r - x0) / CELL)), min(CH - 1, floor((x + r - x0) / CELL)) do
				local px, pz = x0 + (i + 0.5) * CELL - x, z0 + (j + 0.5) * CELL - z
				if px * px + pz * pz < (r + 1.6) ^ 2 then buffer.writeu8(cells, j * CH + i, value) end
			end
		end
	end
	for _, f in WorldMap.scatter(cx, cz) do if f.r > 0 then block(f.x, f.z, f.r * f.s, 2) end end
	for _, p in Data.list.places do
		if abs(p.x - x0 - 32) < p.r + 60 and abs(p.z - z0 - 32) < p.r + 60 then
			for _, b in Layout.place(p.id).solids do block(b.x, b.z, b.r, b.v or 0) end
		end
	end
	local c = { hs = hs, cells = cells, x0 = x0, z0 = z0 }
	s.chunks[cz * 64 + cx] = c
	return c
end
local function chunkAt(s, x: number, z: number)
	local cx, cz = floor((x + WorldMap.SX) / 64), floor((z + WorldMap.SZ) / 64)
	if cx < 0 or cz < 0 or cx >= WorldMap.SX // 32 or cz >= WorldMap.SZ // 32 then return nil end
	return s.chunks[cz * 64 + cx] or buildChunk(s, cx, cz)
end
function Space.warm(s, x: number, z: number): boolean -- строит не больше одного нового участка рядом; true — построил
	local cx, cz = floor((x + WorldMap.SX) / 64), floor((z + WorldMap.SZ) / 64)
	for r = 0, 2 do
		for dz = -r, r do
			for dx = -r, r do
				local a, b = cx + dx, cz + dz
				if max(abs(dx), abs(dz)) == r and a >= 0 and b >= 0 and a < WorldMap.SX // 32 and b < WorldMap.SZ // 32 and not s.chunks[b * 64 + a] then
					buildChunk(s, a, b)
					return true
				end
			end
		end
	end
	return false
end

---------------------------------------------------------------- подземелье
--- plan — из DungeonGen, ox/oy/oz — где стоит экземпляр в мире.
function Space.newDungeon(plan, ox: number, oy: number, oz: number)
	local s = new("dungeon")
	s.ox, s.oy, s.oz, s.plan = ox, oy, oz, plan
	local x0, z0 = floor(plan.min.x / CELL) - 2, floor(plan.min.z / CELL) - 2
	local w, h = floor(plan.max.x / CELL) + 3 - x0, floor(plan.max.z / CELL) + 3 - z0
	local cells = buffer.create(w * h)
	s.gx, s.gz, s.gw, s.gh, s.cells = x0, z0, w, h, cells
	for _, c in plan.cells do
		for j = 0, 2 do
			for i = 0, 2 do
				local gx, gz = c.x * 3 + i - x0, c.z * 3 + j - z0
				buffer.writeu8(cells, gz * w + gx, if c.pit then 2 else 1)
			end
		end
	end
	for _, p in plan.props do
		if p.r and p.r > 0 then s:blockLocal(p.x, p.z, p.r, if p.k == "pillar" then 0 else 2) end
	end
	for _, o in plan.objs do
		if o.t ~= "break" and o.t ~= "exit" and o.t ~= "rune" then s:blockLocal(o.x, o.z, 2, 2) end
	end
	return s
end
function S:blockLocal(x: number, z: number, r: number, value: number)
	local w, h = self.gw, self.gh
	for j = max(0, floor((z - r) / CELL) - self.gz), min(h - 1, floor((z + r) / CELL) - self.gz) do
		for i = max(0, floor((x - r) / CELL) - self.gx), min(w - 1, floor((x + r) / CELL) - self.gx) do
			local px, pz = (i + self.gx + 0.5) * CELL - x, (j + self.gz + 0.5) * CELL - z
			if px * px + pz * pz < (r + 1.4) ^ 2 and buffer.readu8(self.cells, j * w + i) == 1 then buffer.writeu8(self.cells, j * w + i, value) end
		end
	end
end
--- Закрывает или открывает клетки плана (ворота): cells = { {x, z}, … }.
function S:setGate(cells, open: boolean)
	for _, c in cells do
		for j = 0, 2 do
			for i = 0, 2 do
				local gx, gz = c[1] * 3 + i - self.gx, c[2] * 3 + j - self.gz
				if gx >= 0 and gz >= 0 and gx < self.gw and gz < self.gh then buffer.writeu8(self.cells, gz * self.gw + gx, if open then 1 else 0) end
			end
		end
	end
	self.flows = {}
end

---------------------------------------------------------------- общие запросы (мировые координаты)
function S:cell(x: number, z: number): number
	if self.kind == "world" then
		local c = chunkAt(self, x, z)
		if not c then return 0 end
		-- clamp: у самой границы участка вычитание может дать -1e-15
		return buffer.readu8(c.cells, clamp((z - c.z0) // CELL, 0, CH - 1) * CH + clamp((x - c.x0) // CELL, 0, CH - 1))
	end
	local gx, gz = floor((x - self.ox) / CELL) - self.gx, floor((z - self.oz) / CELL) - self.gz
	if gx < 0 or gz < 0 or gx >= self.gw or gz >= self.gh then return 0 end
	return buffer.readu8(self.cells, gz * self.gw + gx)
end
function S:height(x: number, z: number): number
	if self.kind ~= "world" then return self.oy end
	local c = chunkAt(self, x, z)
	if not c then return 0 end
	local fx, fz = (x - c.x0) / CELL, (z - c.z0) / CELL
	local i, j = clamp(fx // 1, 0, CH - 1), clamp(fz // 1, 0, CH - 1)
	local tx, tz = fx - i, fz - j
	local k = (j * N1 + i) * 4
	local hs = c.hs
	local a, b, d, e = buffer.readf32(hs, k), buffer.readf32(hs, k + 4), buffer.readf32(hs, k + N1 * 4), buffer.readf32(hs, k + N1 * 4 + 4)
	return (a + (b - a) * tx) * (1 - tz) + (d + (e - d) * tx) * tz
end
function S:walk(x: number, z: number): boolean return self:cell(x, z) == 1 end

--- Идёт по прямой, проверяя каждые 2 студа. ok(cell) — подходит ли клетка. Возвращает долю пути, пройденную до преграды (1 — свободно).
local function trace(self, x1: number, z1: number, x2: number, z2: number, wallOnly: boolean): number
	local dx, dz = x2 - x1, z2 - z1
	local d = sqrt(dx * dx + dz * dz)
	local n = max(1, math.ceil(d / 2))
	for i = 1, n do
		local t = i / n
		local v = self:cell(x1 + dx * t, z1 + dz * t)
		if v == 0 or (not wallOnly and v ~= 1) then return (i - 1) / n end
	end
	return 1
end
function S:los(x1: number, z1: number, x2: number, z2: number): boolean return trace(self, x1, z1, x2, z2, true) >= 1 end
function S:clear(x1: number, z1: number, x2: number, z2: number): boolean return trace(self, x1, z1, x2, z2, false) >= 1 end
--- Точка на луче перед стеной (wallOnly=false — перед любой преградой).
function S:cast(x1: number, z1: number, x2: number, z2: number, wallOnly: boolean?): (number, number)
	local t = trace(self, x1, z1, x2, z2, wallOnly ~= false)
	return x1 + (x2 - x1) * t, z1 + (z2 - z1) * t
end
--- Ближайшая проходимая точка (по спирали) или nil.
function S:free(x: number, z: number, maxR: number?): (number?, number?)
	if self:walk(x, z) then return x, z end
	for r = 1, floor((maxR or 24) / CELL) do
		for a = 0, r * 8 - 1 do
			local t = a / (r * 8) * 6.2832
			local px, pz = x + math.cos(t) * r * CELL, z + math.sin(t) * r * CELL
			if self:walk(px, pz) then return px, pz end
		end
	end
	return nil, nil
end

---------------------------------------------------------------- обитатели
local function hkey(x: number, z: number): number return floor(x / HASH) * 65536 + floor(z / HASH) end
function S:add(a)
	a.space = self
	self.actors[a.id] = a
	if a.kind == "player" then self.heroes[a.id] = a elseif a.kind == "object" then self.objects = (self.objects or 0) + 1 end
	local k = hkey(a.x, a.z)
	a.hk = k
	local b = self.hash[k]
	if not b then
		b = {}
		self.hash[k] = b
	end
	b[a.id] = a
end
function S:remove(a)
	if a.space ~= self then return end
	self.actors[a.id] = nil
	self.heroes[a.id] = nil
	if a.kind == "object" then self.objects -= 1 end
	local b = self.hash[a.hk]
	if b then
		b[a.id] = nil
		if next(b) == nil then self.hash[a.hk] = nil end
	end
	a.space = nil
end
function S:move(a, x: number, z: number)
	a.x, a.z = x, z
	local k = hkey(x, z)
	if k ~= a.hk then
		local b = self.hash[a.hk]
		if b then
			b[a.id] = nil
			if next(b) == nil then self.hash[a.hk] = nil end
		end
		b = self.hash[k]
		if not b then
			b = {}
			self.hash[k] = b
		end
		b[a.id] = a
		a.hk = k
	end
end
--- Все живые в круге: список {actor}. team — только эта команда. Учитывается радиус тела.
function S:near(x: number, z: number, r: number, team: number?)
	local out = {}
	local R = r + 9
	for cx = floor((x - R) / HASH), floor((x + R) / HASH) do
		for cz = floor((z - R) / HASH), floor((z + R) / HASH) do
			local b = self.hash[cx * 65536 + cz]
			if b then
				for _, a in b do
					if not a.dead and (team == nil or a.team == team) then
						local dx, dz = a.x - x, a.z - z
						local rr = r + a.radius
						if dx * dx + dz * dz <= rr * rr then table.insert(out, a) end
					end
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------- поле путей к цели
local FW = 56 -- клеток в стороне окна
local qx, qz = table.create(FW * FW, 0), table.create(FW * FW, 0)
--- Поле расстояний вокруг актёра; пересчитывается, когда он сменил клетку (не чаще 4 раз в секунду).
function S:flow(target)
	local tcx, tcz = floor(target.x / CELL), floor(target.z / CELL)
	local f = self.flows[target.id]
	local now = Svc.Clock.now
	if f and (f.tx == tcx and f.tz == tcz and now - f.t < 2 or now - f.t < 0.25) then return f end
	f = f or { buf = buffer.create(FW * FW * 2) }
	local buf = f.buf
	buffer.fill(buf, 0, 255)
	local bx, bz = tcx - FW // 2, tcz - FW // 2
	f.tx, f.tz, f.t, f.bx, f.bz = tcx, tcz, now, bx, bz
	local head, tail = 1, 1
	qx[1], qz[1] = FW // 2, FW // 2
	buffer.writeu16(buf, (FW // 2 * FW + FW // 2) * 2, 0)
	while head <= tail do
		local cx, cz = qx[head], qz[head]
		head += 1
		local d = buffer.readu16(buf, (cz * FW + cx) * 2) + 1
		for k = 1, 4 do
			local nx = if k == 1 then cx + 1 elseif k == 2 then cx - 1 else cx
			local nz = if k == 3 then cz + 1 elseif k == 4 then cz - 1 else cz
			if nx >= 0 and nz >= 0 and nx < FW and nz < FW then
				local i = (nz * FW + nx) * 2
				if buffer.readu16(buf, i) == 65535 and self:cell((nx + bx + 0.5) * CELL, (nz + bz + 0.5) * CELL) == 1 then
					buffer.writeu16(buf, i, d)
					tail += 1
					qx[tail], qz[tail] = nx, nz
				end
			end
		end
	end
	self.flows[target.id] = f
	return f
end
--- Направление (dx, dz) к цели по полю или nil, если пути нет.
function S:flowDir(f, x: number, z: number): (number?, number?)
	local cx, cz = floor(x / CELL) - f.bx, floor(z / CELL) - f.bz
	if cx < 1 or cz < 1 or cx >= FW - 1 or cz >= FW - 1 then return nil, nil end
	local buf = f.buf
	local best, bi, bj = buffer.readu16(buf, (cz * FW + cx) * 2), 0, 0
	if best == 65535 then best = 65534 end
	for j = -1, 1 do
		for i = -1, 1 do
			if i ~= 0 or j ~= 0 then
				local v = buffer.readu16(buf, ((cz + j) * FW + cx + i) * 2)
				if v < best then
					local ok = true
					if i ~= 0 and j ~= 0 then -- по диагонали — только если не срезаем угол
						ok = buffer.readu16(buf, (cz * FW + cx + i) * 2) ~= 65535 and buffer.readu16(buf, ((cz + j) * FW + cx) * 2) ~= 65535
					end
					if ok then best, bi, bj = v, i, j end
				end
			end
		end
	end
	if bi == 0 and bj == 0 then return nil, nil end
	local tx, tz = (cx + bi + f.bx + 0.5) * CELL - x, (cz + bj + f.bz + 0.5) * CELL - z
	local d = sqrt(tx * tx + tz * tz)
	if d < 0.01 then return nil, nil end
	return tx / d, tz / d
end

function S:destroy()
	for _, a in table.clone(self.actors) do self:remove(a) end
	Space.all[self.id] = nil
	self.gone = true
end

function Space.init() Space.world = Space.newWorld() end
return Space
