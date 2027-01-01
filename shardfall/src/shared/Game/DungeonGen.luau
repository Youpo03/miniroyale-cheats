--!nonstrict
--[[ Генератор подземелий. По id и зерну строит одинаковый план на сервере и клиенте.
План: клетки по 12 студов, комнаты, коридоры, ворота, ловушки, предметы обстановки и расстановка монстров.
Координаты — относительно начала подземелья; y = 0 — уровень пола. ]]
local Data = require(script.Parent.Parent.Data)
local Rng = require(script.Parent.Parent.Core.Rng)

local Gen = { CELL = 12 }
local C = Gen.CELL
local DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } } -- север, восток, юг, запад
Gen.DIRS = DIRS

local function key(x: number, z: number): number return (x + 512) * 1024 + (z + 512) end
Gen.key = key

--- Клетки комнаты по форме (размеры чётные).
local function maskOf(shape: string, w: number, h: number)
	local out = {}
	for x = 0, w - 1 do
		for z = 0, h - 1 do
			local ok = true
			if shape == "cut" then
				local c = if math.min(w, h) >= 8 then 2 else 1
				local dx, dz = math.min(x, w - 1 - x), math.min(z, h - 1 - z)
				ok = dx + dz >= c
			elseif shape == "cross" then
				local a, b = w // 4, h // 4
				ok = (x >= a and x < w - a) or (z >= b and z < h - b)
			elseif shape == "round" then
				local dx, dz = (x + 0.5 - w / 2) / (w / 2), (z + 0.5 - h / 2) / (h / 2)
				ok = dx * dx + dz * dz <= 1.02
			end
			if ok then table.insert(out, { x, z }) end
		end
	end
	return out
end

local SIDE_KINDS = {
	{ k = "treasure", w = 10 }, { k = "shrine", w = 9 }, { k = "puzzle", w = 9 }, { k = "elite", w = 8 }, { k = "cursed", w = 7 }, { k = "vault", w = 4 }, { k = "rest", w = 5 }, { k = "secret", w = 6 },
}
local ROOM_SIZE = { start = { 6, 6 }, combat = { 6, 8 }, elite = { 6, 8 }, guardian = { 8, 8 }, boss = { 12, 12 }, treasure = { 4, 6 }, shrine = { 4, 6 }, puzzle = { 6, 6 }, cursed = { 6, 6 }, vault = { 4, 4 }, rest = { 4, 6 }, secret = { 4, 4 }, gauntlet = { 6, 14 }, waves = { 10, 10 } }

--- Строит план. opts: count (множитель монстров), elite (множитель элиты), traits (лишние свойства), boss (замена), tiles (замена), trial (номер испытания)
function Gen.build(id: string, seed: number, opts)
	opts = opts or {}
	local def = Data.dungeons[id]
	local rng = Rng.new(`{id}/{seed}`)
	local lay, pop = rng:sub("layout"), rng:sub("pop")
	local plan: any = { id = id, seed = seed, tiles = opts.tiles or (def.tilesets and lay:pick(def.tilesets)) or def.tiles, rooms = {}, halls = {}, gates = {}, cells = {}, traps = {}, props = {}, objs = {}, spawns = {}, def = def }
	local cells = plan.cells

	local function free(x: number, z: number, allow): boolean
		local c = cells[key(x, z)]
		return c == nil or (allow ~= nil and c.room == allow)
	end

	local function addRoom(kind: string, x0: number, z0: number, w: number, h: number, shape: string)
		local r = { id = #plan.rooms + 1, kind = kind, x0 = x0, z0 = z0, w = w, h = h, shape = shape, x = (x0 + w / 2) * C, z = (z0 + h / 2) * C, links = {}, main = false }
		plan.rooms[r.id] = r
		for _, m in maskOf(shape, w, h) do cells[key(x0 + m[1], z0 + m[2])] = { x = x0 + m[1], z = z0 + m[2], room = r.id } end
		return r
	end

	--- Пытается пристроить комнату к a в направлении d.
	local function attach(a, d: number, kind: string, tries: number, narrow: boolean?)
		local dir = DIRS[d]
		local px, pz = -dir[2], dir[1] -- вбок
		for _ = 1, tries do
			local size = ROOM_SIZE[kind]
			local w, h = lay:int(size[1] // 2, size[2] // 2) * 2, lay:int(size[1] // 2, size[2] // 2) * 2
			if kind == "gauntlet" then
				if dir[1] ~= 0 then w, h = 14, 6 else w, h = 6, 14 end
			end
			local shape = if kind == "boss" then lay:pick({ "round", "cut", "cut" }) elseif w >= 6 and h >= 6 then lay:pick({ "rect", "rect", "cut", "cross", "round" }) else "rect"
			if plan.tiles == "cave" and shape == "rect" and w >= 6 and h >= 6 then shape = "cut" end
			if kind == "gauntlet" or kind == "puzzle" then shape = "rect" end
			local len1, jog, len2 = lay:int(2, 3), 0, 0
			if lay:chance(0.35) then
				jog = lay:int(2, 4) * (if lay:chance(0.5) then 1 else -1)
				len2 = lay:int(2, 3)
			end
			-- клетки коридора шириной 2: ведём пару клеток от середины стены
			local hall = {}
			local seen = {}
			local function put(x, z)
				local k = key(x, z)
				if not seen[k] then
					seen[k] = true
					table.insert(hall, { x, z })
				end
			end
			-- начало: две центральные клетки за стеной комнаты a
			local ax = if dir[1] == 0 then a.x0 + a.w // 2 - 1 elseif dir[1] > 0 then a.x0 + a.w else a.x0 - 1
			local az = if dir[2] == 0 then a.z0 + a.h // 2 - 1 elseif dir[2] > 0 then a.z0 + a.h else a.z0 - 1
			local lx, lz = math.abs(px), math.abs(pz) -- вторая клетка ширины
			local x, z = ax, az
			for i = 1, len1 do
				put(x, z)
				put(x + lx, z + lz)
				if i < len1 or jog ~= 0 then x += dir[1] z += dir[2] end
			end
			if jog ~= 0 then
				local s = if jog > 0 then 1 else -1
				-- поворот: два ряда вбок
				for j = 0, math.abs(jog) + 1 do
					local sx, sz = x + lx * s * j, z + lz * s * j
					if s < 0 then sx, sz = x + lx * (1 - j), z + lz * (1 - j) end
					put(sx, sz)
					put(sx + dir[1], sz + dir[2])
				end
				x += lx * jog + dir[1] * 2
				z += lz * jog + dir[2] * 2
				for i = 1, len2 do
					put(x, z)
					put(x + lx, z + lz)
					if i < len2 then x += dir[1] z += dir[2] end
				end
			end
			-- комната b примыкает к концу коридора серединой стены
			local bx = if dir[1] == 0 then x - w // 2 + 1 elseif dir[1] > 0 then x + 1 else x - w
			local bz = if dir[2] == 0 then z - h // 2 + 1 elseif dir[2] > 0 then z + 1 else z - h
			local ok = true
			for cx = bx - 1, bx + w do
				for cz = bz - 1, bz + h do if not free(cx, cz) then ok = false break end end
				if not ok then break end
			end
			if ok then
				for _, c in hall do
					for dx = -1, 1 do for dz = -1, 1 do if not free(c[1] + dx, c[2] + dz, a.id) then ok = false end end end
				end
			end
			if ok then
				-- коридор не должен заходить в саму комнату a
				for _, c in hall do if cells[key(c[1], c[2])] then ok = false end end
			end
			if ok then
				local r = addRoom(kind, bx, bz, w, h, shape)
				local hid = #plan.halls + 1
				plan.halls[hid] = { id = hid, from = a.id, to = r.id, dir = d, cells = hall }
				for _, c in hall do cells[key(c[1], c[2])] = { x = c[1], z = c[2], hall = hid } end
				table.insert(a.links, r.id)
				table.insert(r.links, a.id)
				r.hall, r.dir = hid, d
				return r
			end
		end
		return nil
	end

	------------------------------------------------------------ главный путь
	local start = addRoom("start", -3, -3, 6, 6, "cut")
	start.main = true
	local order = { start }
	local kinds = {}
	if def.trial then kinds = { "gauntlet", "waves", "boss" }
	else
		local n = lay:int(def.rooms[1], def.rooms[2])
		n = math.max(4, n - 3) -- часть комнат уйдёт в ответвления
		local g1 = math.floor(n * 0.45 + 0.5)
		for i = 1, n do kinds[i] = if i == g1 or i == n then "guardian" elseif lay:chance(0.18) then "elite" else "combat" end
		table.insert(kinds, "boss")
	end
	local lastDir = 1
	for _, k in kinds do
		local prev = order[#order]
		local made
		for back = 0, 3 do
			local from = order[#order - back]
			if not from or (back > 0 and k == "boss" and from.kind ~= "guardian") then break end
			local dirs = lay:shuffle({ 1, 1, 2, 4, lastDir })
			table.insert(dirs, 3)
			if from.kind == "gauntlet" then dirs = { from.dir } end -- полосу препятствий проходят насквозь
			for _, d in dirs do
				if from.dir == nil or DIRS[d][1] ~= -DIRS[from.dir][1] or DIRS[d][2] ~= -DIRS[from.dir][2] then
					made = attach(from, d, k, 6)
					if made then lastDir = d break end
				end
			end
			if made then break end
		end
		if made then
			made.main = true
			table.insert(order, made)
		else
			-- места не нашлось: пробуем все стороны подольше
			for d = 1, if prev.kind == "gauntlet" then 0 else 4 do
				made = attach(prev, d, k, 40)
				if made then break end
			end
			if made then
				made.main = true
				table.insert(order, made)
			elseif k == "boss" then return Gen.build(id, seed + 7919, opts) end
		end
	end
	if order[#order].kind ~= "boss" then return Gen.build(id, seed + 7919, opts) end

	-- ворота: после каждой комнаты стража (и перед боссом)
	for i = 2, #order do
		local r, prev = order[i], order[i - 1]
		local need = if def.trial then true else prev.kind == "guardian"
		if need and r.hall and plan.halls[r.hall].from == prev.id and prev.kind ~= "start" then
			local hall = plan.halls[r.hall]
			local g = { id = #plan.gates + 1, room = prev.id, dir = hall.dir, cells = { hall.cells[1], hall.cells[2] } }
			g.x = (hall.cells[1][1] + hall.cells[2][1] + 1) / 2 * C
			g.z = (hall.cells[1][2] + hall.cells[2][2] + 1) / 2 * C
			g.boss = r.kind == "boss"
			table.insert(plan.gates, g)
		end
	end

	------------------------------------------------------------ ответвления
	if not def.trial then
		local total = lay:int(3, 5)
		local used = {}
		local cand = {}
		for _, r in order do if r.kind == "combat" or r.kind == "elite" or r.kind == "guardian" then table.insert(cand, r) end end
		for _ = 1, total do
			local pool = {}
			for _, s in SIDE_KINDS do if (used[s.k] or 0) < (if s.k == "treasure" then 2 else 1) then table.insert(pool, s) end end
			local k = lay:weighted(pool, "w").k
			for _ = 1, 6 do
				local from = lay:pick(cand)
				local r = attach(from, lay:int(1, 4), k, 5)
				if r then
					used[k] = (used[k] or 0) + 1
					r.side = true
					if k == "secret" then
						local hall = plan.halls[r.hall]
						table.insert(plan.gates, { id = #plan.gates + 1, room = 0, secret = true, dir = hall.dir, cells = { hall.cells[1], hall.cells[2] }, x = (hall.cells[1][1] + hall.cells[2][1] + 1) / 2 * C, z = (hall.cells[1][2] + hall.cells[2][2] + 1) / 2 * C })
					elseif k == "vault" then
						local hall = plan.halls[r.hall]
						table.insert(plan.gates, { id = #plan.gates + 1, room = 0, vault = true, dir = hall.dir, cells = { hall.cells[1], hall.cells[2] }, x = (hall.cells[1][1] + hall.cells[2][1] + 1) / 2 * C, z = (hall.cells[1][2] + hall.cells[2][2] + 1) / 2 * C })
					end
					break
				end
			end
		end
	end

	------------------------------------------------------------ обстановка
	local function prop(kind: string, x: number, z: number, r: number, yaw: number?, s: number?, extra)
		local p = { k = kind, x = math.floor(x * 10) / 10, z = math.floor(z * 10) / 10, r = r, yaw = yaw or 0, s = s or 1 }
		for k2, v in extra or {} do p[k2] = v end
		table.insert(plan.props, p)
		return p
	end
	local function obj(t: string, room, x: number, z: number, extra)
		local o = { id = `{t}{#plan.objs + 1}`, t = t, room = room.id, x = x, z = z, yaw = 0 }
		for k2, v in extra or {} do o[k2] = v end
		table.insert(plan.objs, o)
		return o
	end
	local hazard = if def.lava or plan.tiles == "forge" then "lava" elseif def.water or plan.tiles == "crypt" then "water" elseif plan.tiles == "void" then "abyss" elseif plan.tiles == "ice" then "ice" else nil
	for _, r in plan.rooms do
		local rr = rng:sub("room" .. r.id)
		local hw, hh = r.w * C / 2, r.h * C / 2
		if r.kind == "combat" or r.kind == "elite" or r.kind == "guardian" or r.kind == "waves" then
			local style = rr:pick(if r.w >= 8 and r.h >= 8 then { "ring", "pit", "corners", "rows", "pit" } else { "corners", "rows", "scatter", "corners" })
			if style == "pit" and hazard then
				-- озеро в центре: клетки непроходимы, но через них видно
				for x = r.x0 + r.w // 2 - 1, r.x0 + r.w // 2 do for z = r.z0 + r.h // 2 - 1, r.z0 + r.h // 2 do
					local c = cells[key(x, z)]
					if c then c.pit = hazard end
				end end
				r.pit = true
			elseif style == "ring" then
				for i = 0, 7 do
					local a = i * math.pi / 4 + math.pi / 8
					prop("pillar", r.x + math.cos(a) * hw * 0.55, r.z + math.sin(a) * hh * 0.55, 2.4)
				end
			elseif style == "corners" then
				for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do prop("pillar", r.x + sx * hw * 0.48, r.z + sz * hh * 0.48, 2.4) end end
			elseif style == "rows" then
				local along = r.w >= r.h
				for i = -1, 1 do for _, s in { -1, 1 } do
					if along then prop("pillar", r.x + i * hw * 0.55, r.z + s * hh * 0.45, 2.4) else prop("pillar", r.x + s * hw * 0.45, r.z + i * hh * 0.55, 2.4) end
				end end
			else
				for _ = 1, 3 do
					local x, z = r.x + rr:float(-0.5, 0.5) * hw, r.z + rr:float(-0.5, 0.5) * hh
					local c = cells[key(math.floor(x / C), math.floor(z / C))]
					if c and c.room == r.id then prop("rubble", x, z, 2.8, rr:float(0, 6.28), rr:float(0.8, 1.2)) end
				end
			end
			-- вдоль стен: бочки, ящики, кости
			for _ = 1, rr:int(3, 6) do
				local side = rr:int(1, 4)
				local d = DIRS[side]
				local t = rr:float(-0.75, 0.75)
				if math.abs(t) > 0.28 then
					local x = r.x + (if d[1] ~= 0 then d[1] * (hw - 4) else t * hw)
					local z = r.z + (if d[2] ~= 0 then d[2] * (hh - 4) else t * hh)
					local c = cells[key(math.floor(x / C), math.floor(z / C))]
					if c and c.room == r.id then
						if rr:chance(0.6) then obj("break", r, x, z, { yaw = rr:float(0, 6.28), v = rr:int(1, 3) }) else prop("clutter", x, z, 2, rr:float(0, 6.28), rr:float(0.85, 1.15), { v = rr:int(1, 6) }) end
					end
				end
			end
		elseif r.kind == "start" then
			obj("exit", r, r.x, r.z + hh - 14)
			for _, sx in { -1, 1 } do prop("pillar", r.x + sx * hw * 0.55, r.z - hh * 0.2, 2.4) end
		elseif r.kind == "boss" then
			for i = 0, 5 do
				local a = i * math.pi / 3 + math.pi / 6
				prop("pillar", r.x + math.cos(a) * hw * 0.72, r.z + math.sin(a) * hh * 0.72, 2.6, math.pi / 2 - a, 1.25)
			end
			prop("bossdeco", r.x, r.z, 0, 0, 1)
		elseif r.kind == "treasure" then
			obj("chest", r, r.x, r.z - 4, { tier = 2 })
			for _, sx in { -1, 1 } do
				local x, z = r.x + sx * (hw - 5), r.z - hh + 5
				local c = cells[key(math.floor(x / C), math.floor(z / C))]
				if c and c.room == r.id then prop("clutter", x, z, 2, rr:float(0, 6.28), 1, { v = rr:int(1, 6) }) end
			end
		elseif r.kind == "shrine" then
			obj("shrine", r, r.x, r.z, { pick = rr:shuffle({ "shrine_might", "shrine_haste", "shrine_guard", "shrine_fortune", "shrine_arcane", "shrine_blood" }) })
			prop("altar", r.x, r.z, 3)
		elseif r.kind == "puzzle" then
			local kind = rr:pick({ "simon", "braziers" })
			local n = 4
			r.puzzle = kind
			for i = 1, n do
				local a = (i - 1) * math.pi * 2 / n + math.pi / 4
				obj(if kind == "simon" then "rune" else "brazier", r, r.x + math.cos(a) * hw * 0.55, r.z + math.sin(a) * hh * 0.55, { i = i })
			end
			local seq = {}
			for i = 1, 5 do seq[i] = rr:int(1, n) end
			r.seq = seq
			obj("chest", r, r.x, r.z, { tier = 3, locked = true })
		elseif r.kind == "cursed" then
			obj("cursed", r, r.x, r.z, { tier = 3 })
		elseif r.kind == "vault" then
			for i = -1, 1 do obj("chest", r, r.x + i * 11, r.z - 4, { tier = 3 }) end
		elseif r.kind == "secret" then
			obj("chest", r, r.x, r.z, { tier = 3 })
		elseif r.kind == "rest" then
			obj("camp", r, r.x, r.z)
			prop("campfire", r.x, r.z, 2)
		end
	end

	------------------------------------------------------------ ловушки
	local function trap(t: string, d)
		d.t, d.id = t, #plan.traps + 1
		table.insert(plan.traps, d)
	end
	local TRAP = {
		spikes = function(x, z, r2) trap("spikes", { x = x, z = z, w = 11, h = 11, period = 3.2, up = 1, phase = r2:float(0, 3.2), k = 1.3, dt = "phys" }) end,
		gas = function(x, z, r2) trap("gas", { x = x, z = z, r = 8, period = 6, up = 3, phase = r2:float(0, 6), k = 0.35, tick = 0.5, dt = "void", ail = "poison" }) end,
		fire = function(x, z, r2) trap("fire", { x = x, z = z, w = 11, h = 11, period = 4, up = 1.6, phase = r2:float(0, 4), k = 0.5, tick = 0.4, dt = "fire", ail = "ignite" }) end,
		ice = function(x, z, r2) trap("ice", { x = x, z = z, r = 6, period = 3.6, up = 0.5, phase = r2:float(0, 3.6), k = 1.4, dt = "cold", ail = "chill" }) end,
		void = function(x, z, r2) trap("void", { x = x, z = z, r = 7, period = 5, up = 2, phase = r2:float(0, 5), k = 0.45, tick = 0.4, dt = "void" }) end,
		blades = function(x, z, r2, dir) trap("blades", { x = x, z = z, dx = if dir[1] == 0 then 11 else 0, dz = if dir[1] == 0 then 0 else 11, r = 3.4, period = 3, phase = r2:float(0, 3), k = 1.5, dt = "phys" }) end,
	}
	local tr = rng:sub("traps")
	for _, h in plan.halls do
		local to = plan.rooms[h.to]
		if to.main and to.id > 2 and #h.cells >= 6 and tr:chance(0.55) and (not def.trial) then
			local kind = tr:pick(def.traps)
			local c = h.cells[tr:int(3, #h.cells - 2)]
			local d = DIRS[h.dir]
			TRAP[kind]((c[1] + 0.5) * C, (c[2] + 0.5) * C, tr, d)
			if tr:chance(0.5) and #h.cells >= 10 then
				local c2 = h.cells[tr:int(5, #h.cells - 2)]
				if c2 ~= c then TRAP[kind]((c2[1] + 0.5) * C, (c2[2] + 0.5) * C, tr, d) end
			end
		end
	end
	for _, r in plan.rooms do
		if r.kind == "gauntlet" then
			-- полоса препятствий испытания
			local horiz = DIRS[r.dir][1] ~= 0
			local len = (if horiz then r.w else r.h) * C
			for i = 1, 6 do
				local t = -len / 2 + 12 + i * (len - 24) / 7
				local kind = def.traps[i % #def.traps + 1]
				for j = -1, 1 do
					local s = j * 18
					if kind == "blades" then if j == 0 then trap("blades", { x = r.x + (horiz and t or 0), z = r.z + (horiz and 0 or t), dx = horiz and 0 or 28, dz = horiz and 28 or 0, r = 3.6, period = 2.6, phase = i * 0.7, k = 1.6, dt = "phys" }) end
					else TRAP[kind](r.x + (horiz and t or s), r.z + (horiz and s or t), tr, { 0, 1 }) end
				end
			end
		end
	end

	------------------------------------------------------------ монстры
	local count = (opts.count or 1) * (if def.lvl <= 6 then 0.85 else 1) -- в первом подземелье просторнее
	local function pack(room, n: number, elite: number?, avoid: number?)
		local list = {}
		local hw, hh = room.w * C / 2 - 8, room.h * C / 2 - 8
		local cx, cz = room.x + pop:float(-0.4, 0.4) * hw, room.z + pop:float(-0.4, 0.4) * hh
		local budget = n
		while budget > 0 do
			local m = pop:weighted(def.mobs, 2)
			local d = Data.monsters[m[1]]
			local cost = if d.life >= 2.4 then 2.4 elseif d.life < 0.6 then 0.7 else 1
			if cost > budget + 1.2 then
				m = def.mobs[1]
				d = Data.monsters[m[1]]
				cost = 1
			end
			budget -= cost
			for _ = 1, 12 do
				local a, dist = pop:float(0, 6.283), pop:float(2, 15)
				local x, z = math.clamp(cx + math.cos(a) * dist, room.x - hw, room.x + hw), math.clamp(cz + math.sin(a) * dist, room.z - hh, room.z + hh)
				local c = cells[key(math.floor(x / C), math.floor(z / C))]
				local free2 = c and c.room == room.id and not c.pit
				if free2 then for _, p in plan.props do if p.r > 0 and (p.x - x) ^ 2 + (p.z - z) ^ 2 < (p.r + d.radius + 0.5) ^ 2 then free2 = false break end end end
				if free2 then
					table.insert(list, { mob = m[1], x = math.floor(x * 10) / 10, z = math.floor(z * 10) / 10, yaw = pop:float(0, 6.28) })
					break
				end
			end
		end
		if elite and list[1] then
			local best = list[1]
			for _, e in list do if Data.monsters[e.mob].life > Data.monsters[best.mob].life then best = e end end
			best.elite = elite
		end
		return list
	end
	local eliteP = 0.22 * (opts.elite or 1)
	for i, r in order do
		local depth = i / #order
		local s = {}
		if r.kind == "combat" then
			local packs = if r.w * r.h >= 48 then 2 else 1
			for p = 1, packs do for _, e in pack(r, math.floor((5 + depth * 3) * count + 0.5), if pop:chance(eliteP) then 1 else nil) do table.insert(s, e) end end
		elseif r.kind == "elite" then
			for _, e in pack(r, 6 * count, 1) do table.insert(s, e) end
			for _, e in pack(r, 4 * count, if (opts.elite or 1) > 1 then 1 else nil) do table.insert(s, e) end
		elseif r.kind == "guardian" then
			for _, e in pack(r, 7 * count, 2) do table.insert(s, e) end
			for _, e in pack(r, 5 * count, if pop:chance(eliteP) then 1 else nil) do table.insert(s, e) end
		end
		plan.spawns[r.id] = s
	end
	for _, r in plan.rooms do
		if r.side then
			local s = {}
			if r.kind == "treasure" then for _, e in pack(r, 4 * count) do table.insert(s, e) end
			elseif r.kind == "elite" then
				for _, e in pack(r, 7 * count, 2) do table.insert(s, e) end
				obj("chest", r, r.x, r.z, { tier = 2, guarded = true })
			elseif r.kind == "secret" and pop:chance(0.4) then for _, e in pack(r, 3 * count) do table.insert(s, e) end end
			plan.spawns[r.id] = s
		end
	end
	for _, s in plan.spawns do for _, e in s do if e.elite then e.elite += opts.traits or 0 end end end
	if def.trial then
		-- волны второй комнаты
		plan.waves = {}
		local arena = order[3]
		for w = 1, 3 do plan.waves[w] = pack(arena, 6 + w * 2, if w >= 2 then w - 1 else nil) end
	end

	local boss = order[#order]
	plan.bossRoom = boss.id
	plan.boss = opts.boss or (if def.boss == "random" then pop:pick({ "boss_gnash", "boss_foreman", "boss_morwen", "boss_sekhar", "boss_isgerd", "boss_maggaroth", "boss_valdrak" }) else def.boss)
	plan.order = {}
	for i, r in order do
		plan.order[i] = r.id
		r.index = i
	end
	plan.start = { x = start.x, z = start.z + 8 }
	-- границы для сетки проходимости
	local x1, x2, z1, z2 = 1e9, -1e9, 1e9, -1e9
	for _, c in cells do
		x1, x2, z1, z2 = math.min(x1, c.x), math.max(x2, c.x), math.min(z1, c.z), math.max(z2, c.z)
	end
	plan.min = { x = (x1 - 1) * C, z = (z1 - 1) * C }
	plan.max = { x = (x2 + 2) * C, z = (z2 + 2) * C }
	return plan
end

function Gen.cellAt(plan, x: number, z: number) return plan.cells[key(math.floor(x / C), math.floor(z / C))] end

--- Активна ли ловушка в момент t; для лезвий — ещё и её положение.
function Gen.trapState(t, now: number)
	local p = (now + t.phase) % t.period
	if t.t == "blades" then
		local k = math.sin(p / t.period * math.pi * 2)
		return true, t.x + t.dx * k, t.z + t.dz * k
	end
	return p < t.up, t.x, t.z, p
end

return Gen
