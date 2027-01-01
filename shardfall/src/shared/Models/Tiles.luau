--!nonstrict
--[[ Облик подземелий. Строит по плану DungeonGen пол, стены, ямы, арки, свет и убранство в стиле набора plan.tiles.
Tiles.build(plan, origin, parent, o) → view:
  zones[i]  = { id = "r3"|"h2", room|hall, model, x, z, rad }          — кусок для скрытия вдали
  edges[i]  = { x, z, dx, dz, len, parts, zone }                        — стена, которую прячет камера
  gates[id] = { x, z, dir, cf, kind }                                   — места ворот (сами ворота ставит Props.gate)
o = { low = меньше мелочей, pause = функция(число созданных деталей), solid = false — без столкновений } ]]
local Rng = require(script.Parent.Parent.Core.Rng)
local Gen = require(script.Parent.Parent.Game.DungeonGen)
local Kit = require(script.Parent.Kit)

local M = Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local C = Gen.CELL
local Tiles = { H = 16 }
local H = Tiles.H
local NEON = M.Neon

--[[ Набор: floor {цвет, материал}; tile — плитки (имя = вес); wall — стены; w/wm — цвет и материал стен; t/tm — плитки;
k/km — отделка; post — столб на углу; pillar — колонна; torch — вид светильника; clutter, rubble — мелочи; air — частицы ]]
local SET = {
	cave = { floor = { "57482f", M.Ground }, wall = { "cliff" }, w = "77664a", wm = M.Slate, k = "5c4c34", km = M.Slate, post = "rock", pillar = "rock", torch = "stick", air = "dust", plant = { "Mushroom_Giant_01", "Mushroom_Small_01", "Plant_Mushrooms_02", "Plant_Fern_01" } },
	mine = { floor = { "4c4336", M.Slate }, wall = { "cliff" }, w = "655b4e", wm = M.Slate, k = "7a5a38", km = M.WoodPlanks, post = "timber", pillar = "timber", torch = "lantern", air = "dust", plant = { "Mushroom_Small_02", "Plant_Mushrooms_01" }, rails = true },
	crypt = { floor = { "2f3a3a", M.Slate }, tile = { "Tiles_01", "Tiles_02", "Tiles_03", "Tiles_06" }, big = { "Tiles_04", "Tiles_05" }, wall = { "Wall_01", "Wall_01_Alt", "Wall_03", "Wall_04", "Wall_05" }, niche = "Wall_Alcove_Small_01", w = "5d7470", wm = M.Slate, t = "566865", tm = M.Slate, k = "4a5f5c", km = M.Slate, post = "Pillar_Square_06", pillar = "Pillar_Round_02", torch = "sconce", air = "mist", plant = { "Plant_Fern_02", "Plant_Fern_01", "Plant_Mushrooms_04" }, vines = true },
	tomb = { floor = { "8a6f45", M.Sandstone }, tile = { "Tiles_09", "Tiles_07", "Tiles_08" }, big = { "Tiles_010", "Tiles_04" }, wall = { "Wall_01", "Wall_01_Alt", "Wall_06" }, niche = "Wall_Alcove_Small_02", w = "c9a468", wm = M.Sandstone, t = "b8955e", tm = M.Sandstone, k = "d9b060", km = M.Limestone, post = "Pillar_Round_01", pillar = "Pillar_Round_01", torch = "bowl", air = "sand", plant = {}, gold = true },
	ice = { floor = { "7fa6c4", M.Glacier }, tile = { "Tiles_07", "Tiles_09", "Tiles_03" }, big = { "Tiles_010", "Tiles_05" }, wall = { "Wall_01", "Wall_01_Alt", "Wall_05" }, niche = "Wall_Window_02", w = "9cc0dc", wm = M.Glacier, t = "8fb4d0", tm = M.Ice, k = "d8ecfa", km = M.Snow, post = "Pillar_Square_06", pillar = "Pillar_Square_05", torch = "crystal", air = "snow", plant = {}, icy = true },
	forge = { floor = { "332a28", M.Basalt }, tile = { "Tiles_04", "Tiles_05", "Tiles_09" }, big = { "Tiles_010" }, plate = true, wall = { "Wall_01", "Wall_06", "Wall_03" }, niche = "Wall_Fireplace_01", w = "75645f", wm = M.Basalt, t = "6a5a55", tm = M.Basalt, k = "a06a4c", km = M.CorrodedMetal, post = "Pillar_Square_01", pillar = "Pillar_Square_04", torch = "bowl", air = "ember", plant = {}, chains = true },
	void = { floor = { "2a2140", M.Marble }, tile = { "Tiles_07", "Tiles_08", "Tiles_09" }, big = { "Tiles_Ornate_01", "Tiles_Ornate_02" }, wall = { "Wall_01_Alt", "Wall_01", "Wall_05" }, niche = "Wall_Window_01", w = "8478b4", wm = M.Marble, t = "7468a6", tm = M.Marble, k = "e6bc5c", km = M.Foil, post = "Pillar_Round_03", pillar = "Pillar_Round_03", torch = "shard", air = "void", plant = {}, floats = true },
}
Tiles.SET = SET

local AIR = {
	dust = { colors = { "d8c8a0" }, size = { 0.08, 0.14 }, life = { 6, 9 }, rate = 7, speed = { 0.2, 0.6 }, tr = 0.55, light = 0.1 },
	mist = { colors = { "9ce8dc" }, size = { 5, 8 }, life = { 7, 10 }, rate = 3, speed = { 0.3, 0.8 }, tr = 0.93, tex = "smoke", light = 0.1 },
	sand = { colors = { "f0d090" }, size = { 0.08, 0.16 }, life = { 5, 8 }, rate = 10, speed = { 0.4, 1 }, tr = 0.4, light = 0.3 },
	snow = { colors = { "f0faff" }, size = { 0.12, 0.26 }, life = { 6, 9 }, rate = 12, speed = { 0.4, 1.2 }, tr = 0.2, light = 0.3, acc = V(0.2, -0.5, 0.1) },
	ember = { colors = { "ffb050", "ff5a20" }, size = { 0.12, 0.24 }, life = { 3, 5 }, rate = 12, speed = { 0.8, 2 }, tr = 0.1, light = 1, acc = V(0, 1.2, 0) },
	void = { colors = { "c090ff", "7040e0" }, size = { 0.12, 0.3 }, life = { 4, 7 }, rate = 9, speed = { 0.3, 0.9 }, tr = 0.15, light = 1, acc = V(0, 0.5, 0) },
}

--- Светильник у стены. cf — точка на стене, −Z смотрит внутрь комнаты.
function Tiles.torch(parent, kind: string, cf: CFrame, color, dim: boolean?)
	local at, s = cf, 1
	if kind == "stick" then
		Kit.mesh(parent, "TorchStick_01", cf * CF(0, 4.4, -0.7) * A(math.rad(-14), 0, 0), { s = 1.25 })
		at = cf * CF(0, 7.4, -1.5)
	elseif kind == "lantern" then
		Kit.part(parent, V(0.35, 0.35, 2.4), cf * CF(0, 9.2, -1.1), "6a4c30", M.Wood)
		Kit.mesh(parent, "Lantern_02", cf * CF(0, 7.7, -2), { s = 1.15 })
		at, s = cf * CF(0, 7.5, -2), 0.4
	elseif kind == "sconce" then
		Kit.mesh(parent, "Torch_Ornate_02", cf * CF(0, 7, -1.1), { s = 1.2 })
		at = cf * CF(0, 8.7, -1.9)
	elseif kind == "bowl" then
		Kit.mesh(parent, "Brazier_01", cf * CF(0, 4.6, -2), { s = 1.05 })
		Kit.part(parent, V(3.6, 0.7, 0.7), cf * CF(0, 3.4, -2.1) * A(0, 0, math.rad(90)), "4a3c30", M.Metal, { shape = "Cylinder" })
		at, s = cf * CF(0, 5.5, -2), 1.5
	elseif kind == "crystal" or kind == "shard" then
		local c = Kit.mix(color, "ffffff", 0.35)
		Kit.mesh(parent, "Torch_Ornate_02", cf * CF(0, 6.6, -1.1), { s = 1.15, color = if kind == "shard" then "c9a24e" else "a8c4d8", mat = M.Metal })
		Kit.mesh(parent, "Gem_04", cf * CF(0, 8.9, -1.9) * A(0, 0.6, 0), { size = V(0.8, 2.2, 0.8), color = c, mat = NEON })
		at, s = cf * CF(0, 8.8, -1.9), 0
	end
	local p = Kit.part(parent, V(0.3, 0.3, 0.3), at, color, M.Neon, { tr = 1, name = "Torch" })
	if s > 0 then Kit.flame(p, at, s, color, { light = false }) end
	Kit.light(p, color, if dim then 20 else 27, if dim then 0.9 else 1.35)
	return p
end

--- Мелочь у стены (v 1..6) в стиле набора.
local CLUTTER = {
	cave = { { "Goblin_Meat_01", 1 }, { "BonePile_01", 1.4 }, { "Crate_Wood_02", 1 }, { "Barrel_Broken_01", 1 }, { "Goblin_Drum_01", 0.9 }, { "Goblin_Spikes_02", 0.8 } },
	mine = { { "Crate_Rocks_01", 1.2 }, { "Minecart_02", 0.9 }, { "Crate_Wood_04", 1 }, { "Barrel_02", 1 }, { "Rubble_Plank_01", 0.9 }, { "Rock_Pile_05", 0.25 } },
	crypt = { { "Coffin_02", 0.9 }, { "Vase_Group_01", 0.9 }, { "Candle_Stand_01", 1 }, { "BonePile_03", 1.5 }, { "Bookcase_03", 1 }, { "Skeleton_Slave_Wall_Sitting_01", 1 } },
	tomb = { { "Vase_Group_01", 1 }, { "Vase_04", 1.3 }, { "Coins_04", 1.4 }, { "Statue_04", 0.75 }, { "Crate_Ornate_01", 1 }, { "Pillar_Broken_01", 1.3 } },
	ice = { { "Statue_04", 0.75 }, { "Crate_Metal_01", 0.9 }, { "Stone_Vessel_01", 0.9 }, { "Skeleton_01", 1 }, { "WeaponRack_01", 1 }, { "Pillar_Broken_01", 1.4 } },
	forge = { { "WeaponRack_01", 1 }, { "Crate_Metal_01", 1 }, { "Tech_Turbine_01", 0.9 }, { "Tech_Cog_01", 1 }, { "Cauldron_01", 1.4 }, { "Barrel_03", 1 } },
	void = { { "Bookcase_01", 1.1 }, { "Vase_06", 1.3 }, { "Table_Round_Broken_01", 1 }, { "Statue_02", 0.7 }, { "Candle_Stand_01", 1.1 }, { "BookPile_01", 1.6 } },
}

--- Строит подземелье. Возвращает view (см. шапку).
function Tiles.build(plan, origin: Vector3, parent, o)
	o = o or {}
	local st = SET[plan.tiles] or SET.crypt
	local rng = Rng.new(`{plan.id}/{plan.seed}/deco`)
	local color = o.torch or plan.def.torch or "ffa040"
	local low, pause = o.low, o.pause or function() end
	local cells = plan.cells
	local view = { zones = {}, edges = {}, gates = {}, set = st, origin = origin }
	local root = Instance.new("Folder")
	root.Name = "Dungeon"
	local solids = Instance.new("Folder")
	solids.Name = "Solids"
	solids.Parent = root
	local base = CF(origin)
	local function cell(x, z) return cells[Gen.key(x, z)] end

	-- куски: комнаты и коридоры
	local zoneOf = {}
	local function zone(id, x, z, rad, extra)
		local m = Instance.new("Model")
		m.Name = id
		m.Parent = root
		local q = { id = id, model = m, x = x, z = z, rad = rad }
		for k, v in extra do q[k] = v end
		table.insert(view.zones, q)
		return q
	end
	for _, r in plan.rooms do zoneOf[`r{r.id}`] = zone(`r{r.id}`, r.x, r.z, math.max(r.w, r.h) * C * 0.72, { room = r.id }) end
	for _, h in plan.halls do
		local x, z = 0, 0
		for _, c in h.cells do x += (c[1] + 0.5) * C z += (c[2] + 0.5) * C end
		zoneOf[`h{h.id}`] = zone(`h{h.id}`, x / #h.cells, z / #h.cells, 14 + #h.cells * 3, { hall = h.id })
	end
	local function zoneAt(c) return zoneOf[if c.room then `r{c.room}` else `h{c.hall}`] end

	local list = {}
	for _, c in cells do table.insert(list, c) end
	table.sort(list, function(a, b) return if a.z == b.z then a.x < b.x else a.z < b.z end)

	------------------------------------------------------------ пол
	local hazard = nil
	local rows = {}
	for _, c in list do
		if c.pit then hazard = c.pit else
			local zn = zoneAt(c)
			local last = rows[#rows]
			if last and last.z == c.z and last.x1 == c.x - 1 and last.zone == zn then last.x1 = c.x else table.insert(rows, { z = c.z, x0 = c.x, x1 = c.x, zone = zn }) end
		end
	end
	for _, r in rows do
		local w = (r.x1 - r.x0 + 1) * C
		Kit.part(r.zone.model, V(w, 2, C), base * CF((r.x0 + r.x1 + 1) / 2 * C, if st.tile then -1.3 else -1, (r.z + 0.5) * C), st.floor[1], st.floor[2], { solid = o.solid ~= false, name = "Floor", shadow = false })
		if st.tile and o.solid ~= false then Kit.wall(solids, V(w, 2, C), base * CF((r.x0 + r.x1 + 1) / 2 * C, -1, (r.z + 0.5) * C), "Floor") end
	end
	pause(#rows)
	local byRoom = {}
	for _, r in plan.rooms do byRoom[r.id] = r end
	if st.tile then
		for i, c in list do
			if not c.pit then
				local r = c.room and byRoom[c.room]
				local wx, wz = (c.x + 0.5) * C, (c.z + 0.5) * C
				local name = rng:pick(st.tile)
				if r then
					-- узор: крест или кольцо из крупных плит
					local dx, dz = c.x + 0.5 - (r.x0 + r.w / 2), c.z + 0.5 - (r.z0 + r.h / 2)
					local ring = math.max(math.abs(dx), math.abs(dz))
					if (r.kind == "boss" or r.kind == "guardian") and (ring < 1 or (ring > 3 and ring < 4)) then name = rng:pick(st.big)
					elseif r.kind ~= "combat" and ring < 1.1 then name = rng:pick(st.big)
					elseif (c.x + c.z) % 5 == 0 and rng:chance(0.5) then name = rng:pick(st.big) end
				end
				local sz = Kit.size(name)
				local tint = Kit.mix(st.t, "000000", rng:float(0, 0.1))
				local ornate = string.find(name, "Ornate") ~= nil
				Kit.mesh(zoneAt(c).model, name, base * CF(wx, -math.min(sz.Y, 0.4) / 2 + rng:float(0, 0.05), wz) * A(0, rng:int(0, 3) * math.pi / 2, 0), { size = V(C, math.min(sz.Y, 0.4), C), color = if ornate then nil else tint, mat = if ornate then nil else st.tm, shadow = false, name = "Tile" })
			end
			if i % 40 == 0 then pause(40) end
		end
	else
		-- пещерный пол: каменные плиты и щебень
		for i, c in list do
			if not c.pit and rng:chance(if low then 0.2 else 0.5) then
				local wx, wz = (c.x + rng:float(0.15, 0.85)) * C, (c.z + rng:float(0.15, 0.85)) * C
				if st.rails and c.hall then continue end
				local s = rng:float(4, 9)
				Kit.mesh(zoneAt(c).model, rng:pick({ "Rock_Flat_02", "Rock_Flat_03" }), base * CF(wx, 0.02, wz) * A(0, rng:float(0, 6.28), 0), { size = V(s, 0.34, s * rng:float(0.7, 1)), color = Kit.mix(st.floor[1], st.w, rng:float(0.2, 0.7)), mat = M.Slate, shadow = false })
			end
			if i % 40 == 0 then pause(20) end
		end
	end

	------------------------------------------------------------ ямы
	if hazard then
		for _, r in plan.rooms do
			local x0, x1, z0, z1
			for _, c in list do
				if c.room == r.id and c.pit then x0, x1, z0, z1 = math.min(x0 or c.x, c.x), math.max(x1 or c.x, c.x), math.min(z0 or c.z, c.z), math.max(z1 or c.z, c.z) end
			end
			if x0 then
				local m = zoneOf[`r{r.id}`].model
				local w, d = (x1 - x0 + 1) * C, (z1 - z0 + 1) * C
				local cx, cz = (x0 + x1 + 1) / 2 * C, (z0 + z1 + 1) / 2 * C
				local cc = base * CF(cx, 0, cz)
				if hazard == "lava" then
					local p = Kit.part(m, V(w, 1, d), cc * CF(0, -2.2, 0), "ff6a1a", NEON, { name = "Lava" })
					Kit.light(p, "ff7a30", 40, 1.6)
					Kit.emitter(p, { tex = "ember", colors = { "ffd070", "ff5a20" }, size = { 0.3, 0.6 }, life = { 1.5, 3 }, rate = 14, speed = { 3, 7 }, acc = V(0, -2, 0), light = 1, dir = "Top" })
					for _ = 1, 7 do Kit.mesh(m, "Rock_Flat_02", cc * CF(rng:float(-0.42, 0.42) * w, -1.68, rng:float(-0.42, 0.42) * d) * A(0, rng:float(0, 6), 0), { size = V(rng:float(3, 6), 0.3, rng:float(3, 6)), color = "2a1a16", mat = M.Basalt }) end
				elseif hazard == "water" then
					Kit.part(m, V(w, 0.6, d), cc * CF(0, -5, 0), "1a3a38", M.Slate)
					Kit.part(m, V(w, 0.4, d), cc * CF(0, -1.5, 0), "3fb8a8", M.Glass, { tr = 0.45, refl = 0.1, name = "Water" })
					for _ = 1, 4 do Kit.mesh(m, rng:pick({ "Plant_Lillypad_Large_01", "Plant_Lillypad_Large_02" }), cc * CF(rng:float(-0.4, 0.4) * w, -1.25, rng:float(-0.4, 0.4) * d) * A(0, rng:float(0, 6), 0), { s = 0.8 }) end
				elseif hazard == "ice" then
					Kit.part(m, V(w, 0.6, d), cc * CF(0, -6, 0), "123a5c", M.Slate)
					Kit.part(m, V(w, 0.5, d), cc * CF(0, -1.6, 0), "a8e4ff", M.Ice, { tr = 0.25, refl = 0.15, name = "Ice" })
					for _ = 1, 7 do
						local s = rng:float(2.5, 6)
						Kit.mesh(m, rng:pick({ "Rock_Spike_01", "Rock_Spike_03" }), cc * CF(rng:float(-0.4, 0.4) * w, s * 0.35 - 1.4, rng:float(-0.4, 0.4) * d) * A(rng:float(-0.2, 0.2), rng:float(0, 6), rng:float(-0.2, 0.2)), { size = V(s * 0.5, s, s * 0.5), color = "bfeaff", mat = M.Ice, tr = 0.15 })
					end
				else
					local p = Kit.part(m, V(w, 0.4, d), cc * CF(0, -22, 0), "5a20b0", NEON, { name = "Abyss" })
					Kit.light(p, "8a40ff", 34, 2)
					Kit.emitter(p, { tex = "smoke", colors = { "7a3ae0", "2a1050" }, size = { 6, 10 }, life = { 3, 5 }, rate = 9, speed = { 3, 5 }, tr = 0.7, light = 0.6, dir = "Top" })
					for _ = 1, 6 do
						local s = rng:float(1.5, 3.4)
						Kit.mesh(m, "Rock_Rounded_01", cc * CF(rng:float(-0.4, 0.4) * w, rng:float(-6, 1.5), rng:float(-0.4, 0.4) * d) * A(rng:float(0, 6), rng:float(0, 6), 0), { size = V(s, s, s), color = "3a2f5a", mat = M.Marble, name = "Float" })
					end
				end
				-- бортики
				for k = 0, 3 do
					local L, D = if k % 2 == 0 then w else d, if k % 2 == 0 then d else w
					local cf = cc * A(0, k * math.pi / 2, 0) * CF(0, 0, -D / 2)
					Kit.part(m, V(L, if hazard == "abyss" then 16 else 5, 0.4), cf * CF(0, if hazard == "abyss" then -8.2 else -2.7, 0.1), Kit.shade(st.floor[1], -0.25), st.floor[2])
					Kit.mesh(m, if st.tile then "Wall_Trim_Floor_01" else "Rock_Pile_Curved_01", cf * CF(0, 0.3, -0.5), { size = V(L + 1.6, 1.1, 2.2), color = st.k, mat = st.km })
				end
				if o.solid ~= false then Kit.wall(solids, V(w - 1, 40, d - 1), cc * CF(0, 18, 0), "Pit") end
			end
		end
	end
	pause(30)

	------------------------------------------------------------ стены
	local doorEdge = {} -- клетки у ворот: там рама, а не факел
	for _, g in plan.gates do for _, c in g.cells do doorEdge[Gen.key(c[1], c[2])] = true end end
	local n = 0
	for _, c in list do
		for d = 1, 4 do
			local D = Gen.DIRS[d]
			if not cell(c.x + D[1], c.z + D[2]) then
				n += 1
				local zn = zoneAt(c)
				local ex, ez = (c.x + 0.5 + D[1] / 2) * C, (c.z + 0.5 + D[2] / 2) * C
				local cf = CFrame.lookAt(origin + V(ex, 0, ez), origin + V(ex - D[1], 0, ez - D[2]))
				local before = #zn.model:GetChildren()
				local m = zn.model
				local r = c.room and byRoom[c.room]
				local along = if D[1] == 0 then c.x else c.z
				local lit = not doorEdge[Gen.key(c.x, c.z)] and (along + (if r then r.id else 0)) % 3 == 1 and (r ~= nil or d <= 2)
				local tint = Kit.shade(st.w, rng:float(-0.12, 0.06))
				if st.wall[1] == "cliff" then
					local hh = H * rng:float(1.05, 1.5)
					Kit.mesh(m, "Cave_Large_01", cf * CF(rng:float(-0.6, 0.6), hh / 2 - 0.6, 1.7) * A(0, math.pi, 0), { size = V(C * rng:float(1.12, 1.35), hh, 5.2), color = tint, mat = st.wm })
					if rng:chance(0.55) then
						local s = rng:float(3.4, 6.5)
						Kit.mesh(m, rng:pick({ "Rock_01", "Rock_02", "Rock_03", "Rock_Boulder_01" }), cf * CF(rng:float(-5, 5), s * 0.2, 0.2) * A(0, rng:float(0, 6.28), 0), { size = V(s, s * rng:float(0.6, 1), s * 0.75), color = Kit.shade(tint, -0.05), mat = st.wm })
					end
					if plan.tiles == "mine" and (along % 2 == 0) then
						for _, sx in { -1, 1 } do Kit.part(m, V(1, H - 2, 1), cf * CF(sx * 4.6, (H - 2) / 2, -0.7), "6a4c30", M.WoodPlanks) end
						Kit.part(m, V(11.4, 1.1, 1.2), cf * CF(0, H - 1.6, -0.7), "74532f", M.WoodPlanks)
						Kit.part(m, V(0.7, 4.4, 0.7), cf * CF(-3.4, H - 3.4, -0.7) * A(0, 0, math.rad(-45)), "604427", M.WoodPlanks)
						Kit.part(m, V(0.7, 4.4, 0.7), cf * CF(3.4, H - 3.4, -0.7) * A(0, 0, math.rad(45)), "604427", M.WoodPlanks)
					end
				else
					local niche = r ~= nil and not lit and r.kind ~= "secret" and rng:chance(0.13)
					local name = if niche then st.niche else rng:pick(st.wall)
					local sz = Kit.size(name)
					Kit.mesh(m, name, cf * CF(0, H / 2, sz.Z / 2 - 0.35) * A(0, if niche then math.pi else 0, 0), { size = V(C + 0.2, H, sz.Z), color = tint, mat = st.wm })
					Kit.mesh(m, "Wall_Trim_Top_02", cf * CF(0, H - 0.4, 0.3), { size = V(C + 0.3, 1.8, 2), color = st.k, mat = st.km })
					Kit.mesh(m, "Wall_Trim_Floor_01", cf * CF(0, 0.45, 0), { size = V(C + 0.3, 1, 2.2), color = Kit.shade(st.w, -0.18), mat = st.wm })
					if niche and st.icy then Kit.part(m, V(C - 5, 9, 0.3), cf * CF(0, 8, 0.8), "9fe0ff", NEON, { tr = 0.35 })
					elseif niche and st.floats then Kit.part(m, V(C - 2.4, 6, 0.3), cf * CF(0, 7.6, 1), "8a50ff", NEON, { tr = 0.25 })
					elseif niche and st.chains then
						Kit.part(m, V(C - 3, H - 2, 0.4), cf * CF(0, H / 2, sz.Z - 0.6), "1a100e", M.Basalt)
						local f = Kit.part(m, V(3.4, 0.6, 1), cf * CF(0, 1, 0.6), "ff6a20", NEON)
						Kit.flame(f, f.CFrame * CF(0, 0.3, 0), 1.6, "ff8a30")
					elseif niche then
						local what = if st.gold then rng:pick({ "Statue_04", "Vase_01" }) else rng:pick({ "Skeleton_Slave_Shackles_01", "Statue_02", "Coffin_02" })
						local s2 = Kit.size(what)
						local k = math.min(8 / s2.Y, 4.4 / math.max(s2.X, s2.Z))
						Kit.mesh(m, what, cf * CF(0, s2.Y * k / 2 + 0.6, 2.6) * A(0, math.pi, 0), { s = k, color = if st.gold then "d8aa50" else nil, mat = if st.gold then M.Foil else nil })
					end
					-- полотнища и цепи
					if not niche and not lit and r and not low then
						if r.kind == "boss" and along % 2 == 0 then
							Kit.mesh(m, "Wall_Banner_01", cf * CF(0, 8.6, -0.5) * A(0, math.pi, 0), { size = V(5.4, 11, 0.5), color = Kit.shade(plan.def.color or "8a2020", -0.35), mat = M.Fabric })
						elseif st.vines and rng:chance(0.25) then
							Kit.mesh(m, rng:pick({ "Tree_Vines_01", "Tree_Vines_03" }), cf * CF(rng:float(-3, 3), H - 5, -0.7), { size = V(5, 9, 1.4) })
						elseif st.chains and rng:chance(0.3) then
							for _ = 1, 2 do Kit.mesh(m, "Chain_01", cf * CF(rng:float(-4, 4), H - 5, -1.2), { size = V(0.5, 9, 0.5) }) end
						elseif st.icy and rng:chance(0.45) then
							for _ = 1, 3 do local s = rng:float(1.6, 4) Kit.mesh(m, "Stalagmite_04", cf * CF(rng:float(-5, 5), H - 1.2 - s / 2, -0.6) * A(math.pi, 0, 0), { size = V(0.9, s, 0.9), color = "cdf0ff", mat = M.Ice, tr = 0.2 }) end
						end
					end
				end
				if lit then Tiles.torch(m, st.torch, cf * CF(0, 0, if st.wall[1] == "cliff" then -0.2 else 0), color, low) end
				local kids, parts = m:GetChildren(), {}
				for i = before + 1, #kids do table.insert(parts, kids[i]) end
				table.insert(view.edges, { x = ex, z = ez, dx = D[1], dz = D[2], len = C, parts = parts, zone = zn })
				if n % 12 == 0 then pause(40) end
			end
		end
	end
	-- столкновения стен: длинные прямые куски
	if o.solid ~= false then
		for d = 1, 4 do
			local D = Gen.DIRS[d]
			local seen = {}
			for _, c in list do
				local k = Gen.key(c.x, c.z)
				if not seen[k] and not cell(c.x + D[1], c.z + D[2]) then
					local sx, sz = if D[1] == 0 then 1 else 0, if D[1] == 0 then 0 else 1
					local len = 0
					while true do
						local q = cell(c.x + sx * len, c.z + sz * len)
						if not q or cell(c.x + sx * len + D[1], c.z + sz * len + D[2]) then break end
						seen[Gen.key(c.x + sx * len, c.z + sz * len)] = true
						len += 1
					end
					local mx, mz = (c.x + 0.5 + sx * (len - 1) / 2 + D[1] / 2) * C + D[1] * 2, (c.z + 0.5 + sz * (len - 1) / 2 + D[2] / 2) * C + D[2] * 2
					Kit.wall(solids, V(if sx == 1 then len * C + 4 else 4, 60, if sx == 1 then 4 else len * C + 4), base * CF(mx, 28, mz), "Wall")
				end
			end
		end
	end
	-- столбы на выступающих углах
	local posts = {}
	for _, c in list do
		for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			if cell(c.x + s[1], c.z) and cell(c.x, c.z + s[2]) and not cell(c.x + s[1], c.z + s[2]) then
				local px, pz = (c.x + 0.5 + s[1] / 2) * C, (c.z + 0.5 + s[2] / 2) * C
				local k = `{px},{pz}`
				if not posts[k] then
					posts[k] = true
					local m, cf = zoneAt(c).model, base * CF(px + s[1] * 0.6, 0, pz + s[2] * 0.6)
					local p = {}
					if st.post == "rock" then
						table.insert(p, Kit.mesh(m, "RockPile_Pillar_03", cf * CF(0, 9.4, 0) * A(0, rng:float(0, 6), 0), { size = V(7.4, rng:float(18, 23), 8), color = Kit.shade(st.w, -0.06), mat = st.wm }))
						table.insert(p, Kit.mesh(m, "Rock_Boulder_01", cf * CF(-s[1] * 2.6, 0.9, -s[2] * 2.2) * A(0, rng:float(0, 6), 0), { size = V(3.6, 2.6, 3.2), color = Kit.shade(st.w, -0.02), mat = st.wm }))
					elseif st.post == "timber" then
						table.insert(p, Kit.part(m, V(2.4, H + 1, 2.4), cf * CF(0, H / 2, 0), "6a4c30", M.WoodPlanks))
						for _, y in { 3, 12 } do table.insert(p, Kit.part(m, V(2.7, 0.7, 2.7), cf * CF(0, y, 0), "4a4a50", M.CorrodedMetal)) end
					else
						table.insert(p, Kit.mesh(m, st.post, cf * CF(0, (H + 1.6) / 2, 0), { size = V(4, H + 1.6, 4), color = st.k, mat = st.km }))
					end
					table.insert(view.edges, { x = px, z = pz, dx = s[1], dz = s[2], len = 4, post = true, parts = p, zone = zoneAt(c) })
				end
			end
		end
	end
	pause(30)

	------------------------------------------------------------ арки коридоров и места ворот
	for _, g in plan.gates do
		local D = Gen.DIRS[g.dir]
		view.gates[g.id] = { id = g.id, x = g.x, z = g.z, dir = g.dir, kind = if g.boss then "boss" elseif g.secret then "secret" elseif g.vault then "vault" else "gate", cf = CFrame.lookAt(origin + V(g.x, 0, g.z), origin + V(g.x - D[1], 0, g.z - D[2])), zone = zoneAt(cell(g.cells[1][1], g.cells[1][2]) or list[1]) }
	end
	-- рельсы
	if st.rails then
		for _, h in plan.halls do
			local D = Gen.DIRS[h.dir]
			local zn = zoneOf[`h{h.id}`]
			local first, last = h.cells[1], h.cells[#h.cells]
			local len = if D[1] ~= 0 then math.abs(last[1] - first[1]) + 1 else math.abs(last[2] - first[2]) + 1
			local yaw = if D[1] ~= 0 then math.pi / 2 else 0
			local k = math.max(1, math.round(len * C / 17.4))
			for i = 1, k do
				local t = ((i - 0.5) / k - 0.5) * len * C
				Kit.mesh(zn.model, if rng:chance(0.2) then "Minetrack_Broken_01" else "Minetrack_Straight_01", base * CF(zn.x + (if D[1] ~= 0 then t else 0), 0.35, zn.z + (if D[1] ~= 0 then 0 else t)) * A(0, yaw, 0), { size = V(7.4, 0.8, len * C / k) })
			end
		end
	end

	------------------------------------------------------------ обстановка из плана
	for i, p in plan.props do
		local c = Gen.cellAt(plan, p.x, p.z)
		local m = (c and zoneAt(c) or view.zones[1]).model
		Tiles.prop(m, plan, st, p, base * CF(p.x, 0, p.z) * A(0, p.yaw, 0), rng, color)
		if o.solid ~= false and p.r > 0 then
			local s = Kit.part(solids, V(30, p.r * 1.8, p.r * 1.8), base * CF(p.x, 14, p.z) * A(0, 0, math.rad(90)), "ffffff", M.SmoothPlastic, { shape = "Cylinder", tr = 1, solid = true, shadow = false, name = "Prop" })
			s.CanQuery = false
		end
		if i % 6 == 0 then pause(20) end
	end
	-- растения, камешки, кости по краям комнат
	if not low then
		for _, r in plan.rooms do
			local m = zoneOf[`r{r.id}`].model
			local hw, hh = r.w * C / 2, r.h * C / 2
			for _ = 1, 3 + r.w // 2 do
				local a = rng:float(0, 6.28)
				local x, z = r.x + math.cos(a) * hw * rng:float(0.55, 0.93), r.z + math.sin(a) * hh * rng:float(0.55, 0.93)
				local c = Gen.cellAt(plan, x, z)
				if c and c.room == r.id and not c.pit then
					local name
					if #st.plant > 0 and rng:chance(0.6) then name = rng:pick(st.plant) else name = rng:pick({ "Rubble_Pebbles_01", "Rubble_Pebbles_02", "BonePile_Small_01", "Bone_Skull_01", "Rubble_Pebbles_03", "Vase_Broken_01" }) end
					local s2 = Kit.size(name)
					local k = math.min(1.4, 3.6 / math.max(s2.X, s2.Y, s2.Z)) * rng:float(0.8, 1.2)
					Kit.mesh(m, name, base * CF(x, s2.Y * k / 2 - 0.05, z) * A(0, rng:float(0, 6.28), 0), { s = k, shadow = false })
				end
			end
			local air = AIR[st.air]
			local box = Kit.part(m, V(hw * 1.7, 9, hh * 1.7), base * CF(r.x, 5.5, r.z), "ffffff", M.SmoothPlastic, { tr = 1, name = "Air", shadow = false })
			local e = table.clone(air)
			e.rate = air.rate * math.clamp(r.w * r.h / 48, 0.5, 2.4)
			e.tex = air.tex or "glow"
			Kit.emitter(box, e)
			pause(10)
		end
	end
	root.Parent = parent
	view.root, view.solids = root, solids
	return view
end

--- Крупный предмет обстановки плана (столб, завал, алтарь, украшение зала босса).
function Tiles.prop(m, plan, st, p, cf: CFrame, rng, color)
	local k = p.k
	if k == "pillar" then
		if st.pillar == "rock" then
			local h = 15 * p.s
			Kit.mesh(m, "Stalagmite_05", cf * CF(0, h / 2 - 0.6, 0) * A(0, rng:float(0, 6), 0), { size = V(6.6, h, 5.4) * p.s, color = Kit.shade(st.w, -0.04), mat = st.wm })
			Kit.mesh(m, "Rock_Pile_05", cf * CF(0, 0.7, 0) * A(0, rng:float(0, 6), 0), { size = V(6.4, 1.8, 6), color = Kit.shade(st.w, -0.12), mat = st.wm })
			for _ = 1, 3 do local a = rng:float(0, 6.28) Kit.mesh(m, "Mushroom_Small_01", cf * CF(math.cos(a) * 2.9, 0.7, math.sin(a) * 2.9) * A(0, a, 0), { size = V(0.9, 1.3, 0.9), color = "7affc8", mat = NEON }) end
		elseif st.pillar == "timber" then
			Kit.part(m, V(2.2, H, 2.2) * p.s, cf * CF(0, H / 2 * p.s, 0), "74532f", M.WoodPlanks)
			for i = 0, 3 do Kit.part(m, V(0.7, 5.4, 0.7), cf * A(0, i * math.pi / 2, 0) * CF(0, H * p.s - 2.6, -2.2) * A(math.rad(-42), 0, 0), "604427", M.WoodPlanks) end
			Kit.part(m, V(8.4, 1, 1.4), cf * CF(0, H * p.s - 0.2, 0), "6a4c30", M.WoodPlanks)
			Kit.part(m, V(1.4, 1, 8.4), cf * CF(0, H * p.s - 0.25, 0), "6a4c30", M.WoodPlanks)
			Kit.mesh(m, "Rock_Pile_05", cf * CF(0, 0.6, 0), { size = V(4.6, 1.5, 4.6), color = st.w, mat = M.Slate })
			Kit.mesh(m, "Lantern_02", cf * CF(0, 8.6, -1.6), { s = 1 })
			Kit.light(Kit.part(m, V(0.4, 0.5, 0.4), cf * CF(0, 8.4, -1.6), color, NEON), color, 20, 1)
		else
			local h = (H + 1) * p.s
			local w = (if st.pillar == "Pillar_Square_05" then 4 elseif st.pillar == "Pillar_Square_04" then 4 else 4.2) * p.s
			Kit.mesh(m, st.pillar, cf * CF(0, h / 2, 0), { size = V(w, h, w), color = Kit.shade(st.w, 0.06), mat = st.wm })
			Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.35, 0), { size = V(6, 0.8, 6) * p.s, color = st.k, mat = st.km })
			if st.icy then for i = 1, 4 do local a, s = i * 1.7, rng:float(2, 4.4) Kit.mesh(m, "Rock_Spike_01", cf * CF(math.cos(a) * 2.4, s * 0.4, math.sin(a) * 2.4) * A(math.sin(a) * 0.35, a, -math.cos(a) * 0.35), { size = V(1.3, s, 1.3), color = "bfeaff", mat = M.Ice, tr = 0.12 }) end end
			if st.floats then Kit.part(m, V(w * 1.04, 0.5, w * 1.04), cf * CF(0, h * 0.62, 0), "a060ff", NEON) end
			if st.gold then for _, y in { 0.2, 0.86 } do Kit.part(m, V(0.9, w * 0.84, w * 0.84), cf * CF(0, h * y, 0) * A(0, 0, math.pi / 2), "e0b040", M.Foil, { shape = "Cylinder" }) end end
			if st.chains then Kit.part(m, V(w * 0.9, 0.7, w * 0.9), cf * CF(0, h * 0.5, 0), "ff7a30", NEON) end
		end
		-- огни на колоннах: середина большого зала иначе тёмная. Колонны босса (s > 1.2) повёрнуты к центру и светят дальше
		local boss = p.s > 1.2
		if st.pillar ~= "timber" and (boss or st.pillar == "rock") then
			local l = Tiles.torch(m, st.torch, cf * CF(0, 0, if st.pillar == "rock" then -2.3 * p.s else -2.1 * p.s), color):FindFirstChildOfClass("PointLight")
			if boss and l then l.Range, l.Brightness = 42, 1.9 end
		end
	elseif k == "rubble" then
		if st.tile then
			Kit.mesh(m, rng:pick({ "Rubble_01", "Rubble_02" }), cf * CF(0, 0.8, 0), { s = 1.15 * p.s, color = Kit.shade(st.w, -0.05), mat = st.wm })
			Kit.mesh(m, "Pillar_Broken_01", cf * CF(1.2, 1.3, 0.4) * A(0, 0.7, 0.12), { s = 1.2, color = st.k, mat = st.km })
			Kit.mesh(m, "Pillar_Broken_Pile_01", cf * CF(-1.6, 0.9, -0.6), { s = 1.2, color = Kit.shade(st.w, 0.05), mat = st.wm })
		else
			Kit.mesh(m, "Rock_Pile_05", cf * CF(0, 1.1, 0), { size = V(6.4, 3, 5.6) * p.s, color = st.w, mat = st.wm })
			Kit.mesh(m, "Rock_Boulder_01", cf * CF(0.8, 1.6, -0.6) * A(0, 1, 0), { size = V(3.6, 3.4, 3.4) * p.s, color = Kit.shade(st.w, 0.06), mat = st.wm })
		end
	elseif k == "clutter" then
		local q = (CLUTTER[plan.tiles] or CLUTTER.crypt)[p.v or 1]
		local s = Kit.size(q[1]) * q[2] * p.s
		Kit.mesh(m, q[1], cf * CF(0, s.Y / 2 - 0.05, 0), { size = s })
	elseif k == "altar" then
		Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.3, 0), { size = V(13, 1, 13), color = st.k, mat = st.km })
		Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.9, 0), { size = V(9, 0.9, 9), color = Kit.shade(st.k, 0.1), mat = st.km })
	elseif k == "campfire" then
		Kit.mesh(m, "Prop_CampFire_01", cf * CF(0, 0.7, 0), { s = 1.2 })
		local f = Kit.part(m, V(1, 0.4, 1), cf * CF(0, 0.8, 0), "ff8a30", NEON, { tr = 0.3 })
		Kit.flame(f, f.CFrame * CF(0, 0.2, 0), 2, "ff9a40", { range = 30 })
		for i = 0, 2 do Kit.mesh(m, "Tree_Log_01", cf * A(0, i * 2.1 + 0.4, 0) * CF(0, 0.7, 5.2) * A(0, math.pi / 2, 0), { size = V(1.5, 1.4, 5) }) end
		Kit.mesh(m, "Bed_02", cf * CF(-6.5, 0.7, 3), { s = 0.9 })
	elseif k == "bossdeco" then Tiles.bossDeco(m, plan, st, cf, rng, color) end
end

--- Середина и края зала босса.
function Tiles.bossDeco(m, plan, st, cf: CFrame, rng, color)
	local t = plan.tiles
	local function ring(count: number, r: number, f) for i = 0, count - 1 do f(cf * A(0, i * math.pi * 2 / count, 0) * CF(0, 0, -r), i) end end
	local function band(r: number, w: number, c, mat)
		local k = 28
		local len = 2 * math.pi * r / k * 1.03
		for i = 0, k - 1 do Kit.part(m, V(len, 0.12, w), cf * A(0, i * math.pi * 2 / k, 0) * CF(0, 0.07, -r), c, mat, { shadow = false }) end
	end
	if t == "cave" or t == "mine" then
		ring(10, 62, function(c, i) if i % 5 ~= 0 then Kit.mesh(m, if t == "cave" then "Goblin_Spikes_01" else "Wood_Supports_01", c * CF(0, if t == "cave" then 2 else 8, 0), if t == "cave" then { s = 1.1 } else { size = V(12, 17, 3) }) end end)
		if t == "cave" then
			ring(4, 50, function(c) Kit.mesh(m, "Banner_05", c * CF(0, 6, 0) * A(0, math.pi, 0), { s = 1.5 }) end)
			for _ = 1, 9 do local a, r = rng:float(0, 6.28), rng:float(44, 60) Kit.mesh(m, rng:pick({ "Coins_04", "BonePile_02", "Coins_02" }), cf * CF(math.cos(a) * r, 0.5, math.sin(a) * r), { s = 1.7 }) end
		else
			band(34, 0.5, "5a5650", M.Metal) band(31, 0.5, "5a5650", M.Metal)
			for i = 0, 29 do Kit.part(m, V(1, 0.1, 6), cf * A(0, i * math.pi / 15, 0) * CF(0, 0.05, -32.5), "5a4028", M.WoodPlanks, { shadow = false }) end
			ring(3, 54, function(c) Kit.mesh(m, "Minecart_02", c * CF(0, 1.9, 0) * A(0, 1.2, 0), { s = 1.1 }) end)
		end
	elseif t == "crypt" then
		Kit.part(m, V(9, 0.1, 104), cf * CF(0, 0.08, 0), "7a2a3a", M.Fabric, { shadow = false })
		for _, sx in { -1, 1 } do Kit.part(m, V(0.5, 0.12, 104), cf * CF(sx * 4.4, 0.09, 0), "d8c890", M.Fabric, { shadow = false }) for i = -3, 3 do if i ~= 0 then Kit.mesh(m, "Bench_01", cf * CF(sx * 13, 1.1, i * 13) * A(0, math.pi / 2, 0), { s = 1 }) end end end
		ring(8, 58, function(c) Kit.mesh(m, "Candle_Stand_01", c * CF(0, 3.6, 0), { s = 1.2 }) end)
	elseif t == "tomb" then
		band(40, 1.6, "f0c050", M.Foil) band(26, 0.7, "ffdf80", NEON) band(12, 0.7, "ffdf80", NEON)
		for i = 0, 11 do Kit.part(m, V(1, 0.12, 13), cf * A(0, i * math.pi / 6, 0) * CF(0, 0.07, -19), "f0c050", M.Foil, { shadow = false }) end
		ring(4, 60, function(c, i) if i % 2 == 1 then Kit.mesh(m, "Statue_01", c * CF(0, 8, 0) * A(0, math.pi, 0), { s = 1.05, color = "d8b070", mat = M.Sandstone }) end end)
	elseif t == "ice" then
		band(40, 1, "e8f8ff", NEON) band(24, 0.5, "a0e0ff", NEON)
		ring(9, 62, function(c) local s = rng:float(9, 15) Kit.mesh(m, "Rock_Spike_03", c * CF(0, s * 0.4, 0) * A(rng:float(-0.2, 0.2), rng:float(0, 6), 0.15), { size = V(s * 0.45, s, s * 0.45), color = "bfeaff", mat = M.Ice, tr = 0.12 }) end)
	elseif t == "forge" then
		band(42, 2, "6a5046", M.DiamondPlate) band(39, 0.6, "ff6a20", NEON) band(20, 0.6, "ff6a20", NEON)
		ring(4, 60, function(c, i) if i % 2 == 1 then Kit.mesh(m, "Forge_FirePit_01", c * CF(0, 1.9, 0), { s = 1.2 }) Kit.part(m, V(6, 0.4, 6), c * CF(0, 3.4, 0), "ff6a1a", NEON) Kit.flame(m, c * CF(0, 3.6, 0), 3, "ff8030") end end)
		ring(6, 63, function(c) Kit.mesh(m, "Tech_Cog_02", c * CF(3, 9, 0), { s = 2.4 }) end)
	else
		band(42, 1.2, "c9a24e", M.Foil) band(30, 0.6, "a060ff", NEON) band(14, 0.6, "a060ff", NEON)
		Kit.part(m, V(10, 0.1, 60), cf * CF(0, 0.16, 36), "5a2a90", M.Fabric, { shadow = false })
		for _, sx in { -1, 1 } do Kit.part(m, V(0.6, 0.12, 60), cf * CF(sx * 4.8, 0.17, 36), "c9a24e", M.Foil, { shadow = false }) end
		ring(7, 58, function(c) local s = rng:float(3, 6) Kit.mesh(m, "Gem_04", c * CF(0, rng:float(6, 12), 0) * A(rng:float(-0.4, 0.4), rng:float(0, 6), rng:float(-0.4, 0.4)), { size = V(s * 0.4, s, s * 0.4), color = "b070ff", mat = NEON, name = "Float" }) end)
	end
end

return Tiles
