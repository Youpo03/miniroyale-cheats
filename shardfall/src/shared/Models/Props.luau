--!nonstrict
--[[ Предметы мира, у которых есть состояние: сундуки, ворота, ловушки, алтари, жаровни, руны, порталы, камни пути, жилы, тотемы.
Каждая функция возвращает объект:
  { model, pos = Vector3, set(state, arg, instant), step(t, dt) }   — set меняет состояние, step вызывается каждый кадр (если есть)
t — время сервера (workspace:GetServerTimeNow()), у ловушек по нему считается ход. ]]
local Gen = require(script.Parent.Parent.Game.DungeonGen)
local Kit = require(script.Parent.Kit)
local Tiles = require(script.Parent.Tiles)

local M = Enum.Material
local NEON = M.Neon
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, rad = math.pi, math.rad
local Props = {}

local function model(parent, name: string)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
--- Запоминает положение деталей относительно cf, чтобы потом двигать их вместе.
local function group(cf: CFrame, parts)
	local g = { cf = cf }
	for i, p in parts do g[i] = { p, cf:ToObjectSpace(p.CFrame) } end
	return g
end
local function move(g, cf: CFrame) for _, q in ipairs(g) do q[1].CFrame = cf * q[2] end end
Props.group, Props.move = group, move
local function since(m, n: number) local k, out = m:GetChildren(), {} for i = n + 1, #k do table.insert(out, k[i]) end return out end
local function each(root, class: string, f) for _, d in root:GetDescendants() do if d:IsA(class) then f(d) end end end
local function power(root, on: boolean)
	each(root, "ParticleEmitter", function(e) e.Enabled = on end)
	each(root, "PointLight", function(l) l.Enabled = on end)
end
Props.power = power
local function ease(x: number): number return 1 - (1 - x) ^ 3 end

--- Кольцо из отрезков.
local function ring(m, cf: CFrame, r: number, w: number, h: number, color, mat, n: number?, tr: number?)
	n = n or math.clamp(math.floor(r * 2.4), 10, 32)
	local len, out = 2 * pi * r / n * 1.04, {}
	for i = 0, n - 1 do table.insert(out, Kit.part(m, V(len, h, w), cf * A(0, i * pi * 2 / n, 0) * CF(0, 0, -r), color, mat, { shadow = false, tr = tr, name = "Ring" })) end
	return out
end
Props.ring = ring

------------------------------------------------------------ сундуки
local CHEST = {
	{ "Chest_01", "Chest_01_Lid", "7a5230", "4a4a50", nil },
	{ "Chest_02", "Chest_02_lid", "8a5a34", "8a8f98", nil },
	{ "Chest_03", "Chest_03_lid", "6a2f2a", "e0b040", "ff5a4a" },
	{ "Chest_04", "Chest_04_lid", "2f4a78", "ffd060", "50c8ff" },
	{ "Chest_03", "Chest_03_lid", "3a2358", "ffd888", "c070ff" },
}
--- Сундук (1..5). Состояния: locked, shut, ready, open.
function Props.chest(parent, cf: CFrame, tier: number)
	local d = CHEST[math.clamp(tier or 1, 1, 5)]
	local m = model(parent, "Chest")
	local a, b = Kit.size(d[1]), Kit.size(d[2])
	local k = (3.6 + tier * 0.3) / a.X
	local wood, metal = { color = d[3], mat = M.Wood }, d[4]
	local bh = a.Y * k
	Kit.mesh(m, d[1], cf * CF(0, bh / 2, 0), { size = a * k, color = wood.color, mat = wood.mat })
	for _, x in { -0.34, 0.34 } do Kit.part(m, V(0.34, bh * 0.92, a.Z * k * 1.02), cf * CF(x * a.X * k, bh / 2, 0), metal, M.Metal) end
	Kit.part(m, V(a.X * k * 0.94, 0.1, a.Z * k * 0.9), cf * CF(0, bh * 0.8, 0), "ffcf5a", M.Foil)
	local glow = Kit.part(m, V(a.X * k * 0.86, 0.1, a.Z * k * 0.8), cf * CF(0, bh * 0.86, 0), d[5] or "ffe090", NEON, { tr = 1 })
	local n = #m:GetChildren()
	local lh = b.Y * k
	Kit.mesh(m, d[2], cf * CF(0, bh + lh / 2 - 0.05, 0), { size = b * k, color = Kit.shade(d[3], 0.12), mat = M.Wood })
	for _, x in { -0.34, 0.34 } do Kit.part(m, V(0.34, lh * 0.98, b.Z * k * 0.86), cf * CF(x * a.X * k, bh + lh * 0.5, 0), metal, M.Metal) end
	Kit.part(m, V(0.9, 0.9, 0.3), cf * CF(0, bh + 0.05, -b.Z * k / 2 - 0.02), metal, M.Metal)
	Kit.part(m, V(0.42, 0.42, 0.36), cf * CF(0, bh + 0.05, -b.Z * k / 2 - 0.05) * A(0, 0, pi / 4), d[5] or "2a2420", d[5] and NEON or M.Metal)
	local hinge = cf * CF(0, bh, a.Z * k / 2)
	local lid = group(hinge, since(m, n))
	local beam = Kit.part(m, V(0.4, 0.4, 0.4), cf * CF(0, bh, 0), d[5] or "ffe090", NEON, { tr = 1 })
	Kit.emitter(beam, { tex = "glow", colors = { d[5] or "ffe8a0" }, size = { 0.5, 0.1 }, life = { 1, 2 }, rate = if tier >= 3 then 9 else 4, speed = { 1, 3 }, spread = 40, name = "Idle" })
	local burst = Kit.emitter(beam, { tex = "spark", colors = { "fff0b0", d[5] or "ffb040" }, size = { 0.8, 0.1 }, life = { 0.6, 1.3 }, rate = 0, speed = { 8, 18 }, spread = 60, acc = V(0, -20, 0), name = "Burst" })
	local light = Kit.light(beam, d[5] or "ffd880", 10 + tier * 2, 0.8)
	local chains = {}
	for i = -1, 1, 2 do table.insert(chains, Kit.part(m, V(5.4, 0.3, 0.3), cf * CF(0, bh * 0.9, -a.Z * k / 2 - 0.2) * A(0, 0, i * 0.5), "6a6a74", M.Metal)) end
	table.insert(chains, Kit.part(m, V(1, 1.1, 0.5), cf * CF(0, bh * 0.85, -a.Z * k / 2 - 0.4), "c0a050", M.Metal))
	local o = { model = m, pos = cf.Position + V(0, 2, 0), angle = 0, want = 0 }
	function o.set(state, _, instant)
		for _, c in chains do c.Transparency = if state == "locked" then 0 else 1 end
		local open = state == "open"
		if open and o.want == 0 and not instant then burst:Emit(26 + tier * 8) end
		o.want = if open then 1 else 0
		if instant then o.angle = o.want end
		glow.Transparency = if open then 0.1 else 1
		light.Enabled = state ~= "locked"
		beam.Idle.Enabled = state ~= "locked"
		move(lid, hinge * A(rad(108) * ease(o.angle), 0, 0))
	end
	function o.step(_, dt)
		if o.angle ~= o.want then
			o.angle = math.clamp(o.angle + (if o.want > o.angle then 1 else -1) * dt * 2.2, 0, 1)
			move(lid, hinge * A(rad(108) * ease(o.angle), 0, 0))
		end
	end
	o.set("shut", nil, true)
	return o
end

------------------------------------------------------------ ворота
--- Ворота прохода шириной 24. kind: gate boss secret vault. Состояния: shut, open. −Z смотрит в сторону, откуда пришли.
function Props.gate(parent, cf: CFrame, kind: string, tiles: string)
	local st = Tiles.SET[tiles] or Tiles.SET.crypt
	local m = model(parent, "Gate")
	local W, H = 24, Tiles.H
	local wood = tiles == "cave" or tiles == "mine"
	local o = { model = m, pos = cf.Position + V(0, 4, 0), k = 0, want = 0 }
	local n
	if kind == "secret" then
		-- кусок стены, который уходит в пол
		n = 0
		for _, x in { -6, 6 } do
			if wood then Kit.mesh(m, "Cave_Large_01", cf * CF(x, H * 0.55, 0) * A(0, pi, 0), { size = V(13.4, H * 1.15, 4.6), color = st.w, mat = st.wm })
			else
				Kit.mesh(m, "Wall_05", cf * CF(x, H / 2, 0), { size = V(12.3, H, 1.8), color = st.w, mat = st.wm })
				Kit.mesh(m, "Wall_Trim_Top_02", cf * CF(x, H - 0.4, 0), { size = V(12.3, 1.8, 2.4), color = st.k, mat = st.km })
			end
		end
	else
		-- рама
		if wood then
			for _, x in { -10.6, 10.6 } do
				Kit.part(m, V(2.6, H + 1, 2.6), cf * CF(x, H / 2, 0), "6a4c30", M.WoodPlanks)
				Kit.mesh(m, "RockPile_Pillar_03", cf * CF(x * 1.12, 8, 0), { size = V(5, 17, 6), color = st.w, mat = st.wm })
			end
			Kit.part(m, V(W, 2, 3), cf * CF(0, H + 0.4, 0), "74532f", M.WoodPlanks)
			for _, x in { -8.6, 8.6 } do Kit.part(m, V(1, 6, 1), cf * CF(x, H - 2.4, 0) * A(0, 0, rad(if x < 0 then -45 else 45)), "604427", M.WoodPlanks) end
			if kind == "boss" then Kit.mesh(m, "Bone_Skull_01", cf * CF(0, H + 1.2, -2) * A(0, 0, 0), { size = V(4, 4.4, 4.6) }) end
		else
			Kit.mesh(m, "Door_Large_Frame_01", cf * CF(0, (H + 2) / 2, 0), { size = V(W + 1.4, H + 2, 5.2), color = if kind == "gate" then Kit.shade(st.w, 0.05) else st.k, mat = if kind == "gate" then st.wm else st.km })
			for _, x in { -10.4, 10.4 } do Kit.part(m, V(3.4, H, 1.4), cf * CF(x, H / 2, 0), Kit.shade(st.w, -0.1), st.wm) end
		end
		n = #m:GetChildren()
		if kind == "gate" then
			if wood then
				for i = -3, 3 do Kit.mesh(m, "Log_Spike_01", cf * CF(i * 2.7, 6.6, 0), { size = V(2, 13.4 + (i % 2) * 1.4, 2) }) end
				for _, y in { 3.4, 9.4 } do Kit.part(m, V(19.4, 0.9, 0.7), cf * CF(0, y, -1), "5a4028", M.WoodPlanks) end
			else
				Kit.mesh(m, "Portcullis_01", cf * CF(0, 7.4, 0), { size = V(17.6, 15.4, 1), color = "3a3c44", mat = M.Metal })
			end
		elseif kind == "boss" then
			for i, x in { -4.4, 4.4 } do
				if tiles == "tomb" or tiles == "void" or tiles == "ice" then Kit.mesh(m, if i == 1 then "Door_Large_Stone_01" else "Door_Large_Stone_02", cf * CF(x, 7.4, 0), { size = V(8.7, 15.2, 1.8), color = Kit.shade(st.w, 0.1), mat = st.wm })
				else Kit.mesh(m, if i == 1 then "Door_Large_Stone_01" else "Door_Large_Stone_02", cf * CF(x, 7.4, 0), { size = V(8.7, 15.2, 1.8), color = if wood then "6a4a2c" else "4a4550", mat = if wood then M.WoodPlanks else M.Metal }) end
				for _, y in { 3, 11.6 } do Kit.part(m, V(8.4, 0.9, 2.2), cf * CF(x, y, 0), st.k == "d8ecfa" and "a8c8e0" or st.k, M.Metal) end
			end
		else
			Kit.mesh(m, "Door_Metal_01", cf * CF(0, 7.2, 0), { size = V(17.4, 14.8, 1.8), color = "8a7440", mat = M.Metal })
			Kit.part(m, V(1.2, 5, 5), cf * CF(0, 7, -0.6) * A(0, pi / 2, 0), "e8c050", M.Foil, { shape = "Cylinder" })
			Kit.part(m, V(1.4, 2.2, 2.2), cf * CF(0, 7, -0.8) * A(0, pi / 2, 0), "2a2018", M.Metal, { shape = "Cylinder" })
			Kit.part(m, V(0.7, 1.6, 0.4), cf * CF(0, 6.4, -1.5), "ffd060", NEON)
		end
	end
	local bars = group(cf, since(m, n))
	-- печать, пока ворота закрыты
	local seal
	if kind == "boss" then
		seal = model(m, "Seal")
		local c = "ff4a3a"
		ring(seal, cf * CF(0, 7.6, -1.6) * A(pi / 2, 0, 0), 3.6, 0.35, 0.3, c, NEON, 20)
		Kit.mesh(seal, "Bone_Skull_01", cf * CF(0, 7.4, -2), { size = V(2.6, 3, 2.8), color = Kit.mix(c, "ffffff", 0.5), mat = NEON })
		Kit.light(seal:GetChildren()[1], c, 22, 1.4)
	end
	local wall = Kit.wall(m, V(W, 60, 3.6), cf * CF(0, 28, 0), "Barrier")
	local dust = Kit.part(m, V(16, 0.4, 3), cf * CF(0, 0.4, 0), "ffffff", nil, { tr = 1, shadow = false })
	local puff = Kit.emitter(dust, { tex = "smoke", colors = { "a09080", "605850" }, size = { 2, 5 }, tr = { 0.5, 1 }, life = { 0.8, 1.6 }, rate = 0, speed = { 2, 5 }, spread = 60, light = 0, influence = 1 })
	local function apply()
		local k = ease(o.k)
		if kind == "boss" and #bars >= 2 then
			local half = #bars // 2
			for i, q in ipairs(bars) do
				local s = if i <= half then -1 else 1
				q[1].CFrame = cf * CF(s * 8.8, 0, 0) * A(0, s * rad(100) * k, 0) * CF(-s * 8.8, 0, 0) * q[2]
			end
		else move(bars, cf * CF(0, if kind == "secret" then -(H * 1.3) * k elseif kind == "vault" then 0 else (H - 1.2) * k, 0) * (if kind == "vault" then CF(17 * k, 0, 0) else CF())) end
	end
	function o.set(state, _, instant)
		local open = state == "open"
		wall.CanCollide = not open
		if seal then
			for _, p in seal:GetChildren() do p.Transparency = if open then 1 else 0 end
			power(seal, not open)
		end
		if open and o.want == 0 and not instant then puff:Emit(24) end
		o.want = if open then 1 else 0
		if instant then o.k = o.want end
		apply()
		if kind == "gate" and (instant or not wood) then for _, q in ipairs(bars) do q[1].Transparency = if open and instant then 1 else 0 end end
	end
	function o.step(_, dt)
		if o.k ~= o.want then
			o.k = math.clamp(o.k + (if o.want > o.k then 1 else -1) * dt * (if kind == "boss" then 0.7 else 1.1), 0, 1)
			apply()
			if o.k == 1 and kind == "gate" then for _, q in ipairs(bars) do q[1].Transparency = 1 end elseif kind == "gate" then for _, q in ipairs(bars) do q[1].Transparency = 0 end end
		end
	end
	o.set("shut", nil, true)
	return o
end

------------------------------------------------------------ ловушки
--- Ловушка плана подземелья (t — запись plan.traps).
function Props.trap(parent, t, origin: Vector3, tiles: string)
	local st = Tiles.SET[tiles] or Tiles.SET.crypt
	local m = model(parent, "Trap")
	local cf = CF(origin + V(t.x, 0, t.z))
	local o = { model = m, pos = cf.Position, on = nil }
	local soft = { shadow = false }
	if t.t == "spikes" then
		Kit.part(m, V(t.w, 0.16, t.h), cf * CF(0, 0.04, 0), Kit.shade(st.floor[1], -0.35), M.Metal, soft)
		for _, s in { -1, 1 } do Kit.part(m, V(t.w, 0.3, 0.5), cf * CF(0, 0.1, s * t.h / 2), "5a4a40", M.CorrodedMetal, soft) Kit.part(m, V(0.5, 0.3, t.h), cf * CF(s * t.w / 2, 0.1, 0), "5a4a40", M.CorrodedMetal, soft) end
		local parts = {}
		for i = -1, 1 do for j = -1, 1 do
			Kit.part(m, V(2.6, 0.06, 2.6), cf * CF(i * 3.4, 0.13, j * 3.4), "0c0a0a", M.SmoothPlastic, soft)
			table.insert(parts, Kit.mesh(m, "Trap_Spikes_01", cf * CF(i * 3.4, 1.7, j * 3.4) * A(0, i + j * 2, 0), { size = V(2.7, 3.6, 2.7) }))
		end end
		local g = group(cf, parts)
		local y = -3.8
		function o.step(now, dt)
			local on, _, _, p = Gen.trapState(t, now)
			local left = t.period - (p or 0)
			-- шипы чуть высовываются перед ударом
			local want = if on then 0 elseif left < 0.55 then -2.9 else -3.8
			y += math.clamp(want - y, -dt * 9, dt * 40)
			move(g, cf * CF(0, y, 0))
			if on ~= o.on then o.on = on o.hit = on end
		end
	elseif t.t == "blades" then
		local along = V(t.dx, 0, t.dz)
		local yaw = if t.dx ~= 0 then pi / 2 else 0
		local len = along.Magnitude * 2 + 5
		Kit.part(m, V(1.1, 0.12, len), cf * A(0, yaw, 0) * CF(0, 0.07, 0), "1a1616", M.Metal, soft)
		for _, s in { -1, 1 } do Kit.part(m, V(0.3, 0.3, len), cf * A(0, yaw, 0) * CF(s * 0.75, 0.12, 0), "7a7a84", M.Metal, soft) end
		local parts, r = {}, t.r
		for i = 0, 1 do table.insert(parts, Kit.part(m, V(0.24, r * 1.7, r * 1.7), cf * A(i * pi / 4, 0, 0), "b8bcc8", M.Metal)) end
		for i = 0, 7 do table.insert(parts, Kit.part(m, V(0.3, r * 0.5, 0.9), cf * A(i * pi / 4, 0, 0) * CF(0, r * 0.95, 0) * A(0.5, 0, 0), "e4e8f0", M.Metal)) end
		table.insert(parts, Kit.part(m, V(1.1, 1.3, 1.3), cf, "6a4a3a", M.CorrodedMetal, { shape = "Cylinder" }))
		local g = group(cf, parts)
		local spark = Kit.part(m, V(0.4, 0.4, 1.6), cf, "ffffff", nil, { tr = 1, shadow = false })
		Kit.emitter(spark, { tex = "ember", colors = { "ffe0a0", "ff9040" }, size = { 0.5, 0.1 }, life = { 0.2, 0.5 }, rate = 16, speed = { 6, 14 }, spread = 40, acc = V(0, -30, 0) })
		function o.step(now)
			local _, x, z = Gen.trapState(t, now)
			local at = CF(origin.X + x, origin.Y + 0.5, origin.Z + z) * A(0, yaw, 0)
			move(g, at * CF(0, r * 0.25, 0) * A(now * 14 % (pi * 2), 0, 0))
			spark.CFrame = at
		end
	else
		local R = t.r or t.w / 2
		local look = {
			gas = { c = "8fd040", tex = "smoke", size = { 2.5, 6 }, tr = { 0.45, 1 }, speed = { 5, 9 }, rate = 26, light = 0.15, acc = V(0, -1, 0), life = { 1, 1.8 } },
			fire = { c = "ff7a20", tex = "fire", size = { 2.2, 3.4, 0.6 }, tr = { 0.15, 1 }, speed = { 9, 15 }, rate = 60, light = 1, life = { 0.4, 0.8 } },
			ice = { c = "9fe8ff", tex = "smoke", size = { 1.5, 4 }, tr = { 0.5, 1 }, speed = { 2, 6 }, rate = 20, light = 0.6, life = { 0.6, 1.2 } },
			void = { c = "a050ff", tex = "vortex", size = { 3, 1 }, tr = { 0.2, 1 }, speed = { 1, 5 }, rate = 26, light = 1, life = { 0.6, 1.1 } },
		}
		local q = look[t.t] or look.fire
		local glow
		local spikes
		if t.t == "gas" or t.t == "fire" then
			for i = -1, 1 do for j = -1, 1 do if t.t == "fire" or (i == 0 and j == 0) then
				Kit.part(m, V(3, 0.14, 3), cf * CF(i * 3.5, 0.05, j * 3.5), "1a1412", M.Metal, soft)
				for b = -1, 1 do Kit.part(m, V(0.34, 0.24, 3), cf * CF(i * 3.5 + b, 0.1, j * 3.5), "6a5a50", M.CorrodedMetal, soft) end
			end end end
			glow = Kit.part(m, if t.t == "fire" then V(t.w - 1, 0.1, t.h - 1) else V(2.8, 0.1, 2.8), cf * CF(0, 0.02, 0), q.c, NEON, { tr = 0.6, shadow = false })
		else
			ring(m, cf * CF(0, 0.06, 0), R, 0.5, 0.12, q.c, NEON, nil, 0.25)
			ring(m, cf * CF(0, 0.06, 0), R * 0.6, 0.25, 0.12, q.c, NEON, nil, 0.45)
			for i = 0, 5 do Kit.part(m, V(0.24, 0.1, R * 0.9), cf * A(0, i * pi / 3, 0) * CF(0, 0.05, -R * 0.52), q.c, NEON, { tr = 0.55, shadow = false }) end
			glow = Kit.part(m, V(0.1, R * 1.9, R * 1.9), cf * CF(0, 0.04, 0) * A(0, 0, pi / 2), q.c, NEON, { tr = 0.8, shadow = false, shape = "Cylinder" })
			if t.t == "ice" then
				local parts = {}
				for i = 0, 8 do
					local a, d = i * 2.4, R * math.sqrt((i + 0.4) / 9.6)
					local s = 3 + (i * 7 % 5) * 0.6
					table.insert(parts, Kit.mesh(m, "Rock_Spike_01", cf * A(0, a, 0) * CF(0, s * 0.42, -d) * A(rad(-14), 0, 0), { size = V(1.4, s, 1.4), color = "c8f2ff", mat = M.Ice, tr = 0.1 }))
				end
				spikes = group(cf, parts)
			end
		end
		local src = Kit.part(m, if t.t == "fire" then V(t.w - 2, 0.2, t.h - 2) elseif t.t == "gas" then V(3, 0.2, 3) else V(R * 1.5, 0.2, R * 1.5), cf * CF(0, 0.2, 0), "ffffff", nil, { tr = 1, shadow = false })
		local e = Kit.emitter(src, { tex = q.tex, colors = { Kit.mix(q.c, "ffffff", 0.35), q.c }, size = q.size, tr = q.tr, life = q.life, rate = q.rate, speed = q.speed, spread = if t.t == "gas" then 70 else 12, light = q.light, acc = q.acc, spin = { -80, 80 }, enabled = false })
		local l = Kit.light(src, q.c, R * 2.4, 1.8)
		local y = -5
		function o.step(now, dt)
			local on, _, _, p = Gen.trapState(t, now)
			local left = t.period - (p or 0)
			local warn = not on and left < 0.8
			if on ~= o.on then o.on = on e.Enabled = on l.Enabled = on o.hit = on end
			glow.Transparency = if on then 0.25 elseif warn then 0.35 + 0.3 * math.sin(now * 25) else 0.8
			if spikes then
				y += math.clamp((if on then 0 else -5) - y, -dt * 8, dt * 60)
				move(spikes, cf * CF(0, y, 0))
			end
		end
	end
	return o
end

------------------------------------------------------------ алтари, жаровни, руны
local SHRINE = { shrine_might = "ff5a40", shrine_haste = "ffe050", shrine_guard = "60a8ff", shrine_fortune = "ffc030", shrine_arcane = "b070ff", shrine_blood = "e02848" }
Props.SHRINE = SHRINE
--- Святилище: ready | used.
function Props.shrine(parent, cf: CFrame, pick)
	local c = SHRINE[pick and pick[1] or ""] or "ffd070"
	local m = model(parent, "Shrine")
	Kit.mesh(m, "Pillar_Square_04", cf * CF(0, 3.2, 0), { size = V(3.4, 4.2, 3.4), color = "9a948a", mat = M.Limestone })
	Kit.mesh(m, "Stone_Vessel_01", cf * CF(0, 6, 0), { size = V(3.8, 2.4, 3.6), color = "b0a898", mat = M.Limestone })
	local gem = Kit.mesh(m, "Gem_04", cf * CF(0, 9, 0), { size = V(1.6, 3.4, 1.6), color = c, mat = NEON })
	local small = {}
	for i = 0, 2 do table.insert(small, Kit.mesh(m, "Gem_01", cf, { size = V(0.7, 0.7, 0.7), color = SHRINE[pick and pick[i + 1] or ""] or c, mat = NEON })) end
	Kit.emitter(gem, { tex = "glow", colors = { c }, size = { 0.9, 0.1 }, life = { 1, 2 }, rate = 12, speed = { 0.5, 2 }, spread = 180 })
	Kit.light(gem, c, 24, 1.6)
	local o = { model = m, pos = cf.Position + V(0, 5, 0) }
	function o.set(state)
		o.used = state == "used"
		power(gem, not o.used)
		gem.Material = if o.used then M.Slate else NEON
		gem.Color = Kit.hex(if o.used then "4a4650" else c)
		for _, s in small do s.Transparency = if o.used then 1 else 0 end
	end
	function o.step(t)
		local y = if o.used then 7.4 else 9 + math.sin(t * 1.6) * 0.35
		gem.CFrame = cf * CF(0, y, 0) * A(0, if o.used then 0 else t * 0.9 % (pi * 2), if o.used then 1.2 else 0)
		if not o.used then for i, s in small do s.CFrame = cf * A(0, t * 1.3 % (pi * 2) + i * pi * 2 / 3, 0) * CF(0, 8.6 + math.sin(t * 2 + i) * 0.5, -2.6) * A(t % (pi * 2), 0, 0.4) end end
	end
	return o
end
--- Жаровня загадки: off | ready | lit (arg — сколько секунд горит, 0 — навсегда).
function Props.brazier(parent, cf: CFrame, color)
	local m = model(parent, "PuzzleBrazier")
	Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.3, 0), { size = V(6, 0.7, 6), color = "8a8478", mat = M.Limestone })
	Kit.mesh(m, "Stone_Vessel_01", cf * CF(0, 2.6, 0), { size = V(4.2, 4.2, 4), color = "7a746a", mat = M.Limestone })
	Kit.part(m, V(0.3, 3, 3), cf * CF(0, 4.6, 0) * A(0, 0, pi / 2), "2a201a", M.Basalt, { shape = "Cylinder" })
	local f = Kit.flame(m, cf * CF(0, 4.8, 0), 2.2, color or "ffa040", { range = 26 })
	local r = ring(m, cf * CF(0, 0.7, 0), 2.7, 0.22, 0.1, color or "ffa040", NEON)
	local o = { model = m, pos = cf.Position + V(0, 4, 0) }
	function o.set(state, arg)
		o.lit = state == "lit"
		o.till = nil
		o.arg = arg
		power(f, o.lit)
		for _, p in r do p.Transparency = if o.lit then 0 else 0.85 end
	end
	o.set("ready")
	return o
end
local RUNE = { "ff5a4a", "50b8ff", "6ae070", "ffd040" }
Props.RUNE = RUNE
--- Рунная плита (i = 1..4): вспыхивает при нажатии (flash) и при показе.
function Props.rune(parent, cf: CFrame, i: number)
	local m = model(parent, "RunePlate")
	local c = RUNE[(i - 1) % 4 + 1]
	Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.2, 0), { size = V(8.4, 0.5, 8.4), color = "6a665e", mat = M.Slate })
	local top = Kit.part(m, V(0.16, 6.6, 6.6), cf * CF(0, 0.5, 0) * A(0, 0, pi / 2), c, NEON, { shape = "Cylinder", tr = 0.72, shadow = false })
	local g = {}
	-- знак: разный узор у каждой плиты
	for k = 0, i + 1 do table.insert(g, Kit.part(m, V(0.5, 0.14, 4.4), cf * CF(0, 0.6, 0) * A(0, k * pi / (i + 2), 0), c, NEON, { shadow = false })) end
	for _, p in ring(m, cf * CF(0, 0.6, 0), 3.4, 0.35, 0.14, c, NEON) do table.insert(g, p) end
	local l = Kit.light(top, c, 18, 0)
	local o = { model = m, pos = cf.Position + V(0, 2, 0), k = 0 }
	function o.flash() o.k = 1 end
	function o.set() end
	function o.step(_, dt)
		o.k = math.max(0, o.k - dt * 1.8)
		local col = Kit.mix(Kit.shade(c, -0.55), Kit.mix(c, "ffffff", 0.35), o.k)
		for _, p in g do p.Color = col end
		top.Transparency = 0.86 - 0.6 * o.k
		l.Brightness = 3 * o.k
	end
	return o
end
--- Проклятый алтарь: ready | live | open.
function Props.cursed(parent, cf: CFrame, tier: number?)
	local m = model(parent, "CursedAltar")
	Kit.mesh(m, "Alter_01", cf * CF(0, 3.4, 0) * A(0, pi, 0), { size = V(8.6, 7, 6.2), color = "4a4252", mat = M.Slate })
	local skull = Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 7.7, 0.6), { size = V(1.9, 2.2, 2.3) })
	for i = -1, 1, 2 do Kit.mesh(m, "Candles_03", cf * CF(i * 2.7, 6.7, 0.9), { s = 1.4 }) end
	local a = Kit.flame(m, cf * CF(-0.1, 8.2, 0), 1.8, "b040ff", { range = 24 })
	local r = ring(m, cf * CF(0, 0.1, 0), 6.4, 0.4, 0.14, "b040ff", NEON)
	local chest = Props.chest(m, cf * CF(0, 0, -6.2), tier or 3)
	local o = { model = m, pos = cf.Position + V(0, 5, 0), chest = chest }
	function o.set(state, arg, instant)
		o.live = state == "live"
		power(a, state ~= "open")
		skull.Color = Kit.hex("ffffff")
		for _, p in r do p.Color = Kit.hex(if o.live then "ff3050" else "b040ff") p.Transparency = if state == "open" then 1 else 0 end
		for _, p in chest.model:GetDescendants() do if p:IsA("BasePart") and p.Name ~= "Barrier" then p.LocalTransparencyModifier = if state == "open" then 0 else 1 end end
		if state == "open" then chest.set(if arg == "looted" then "open" else "ready", nil, instant) else power(chest.model, false) end
	end
	function o.step(t, dt)
		skull.CFrame = cf * CF(0, 7.7 + math.sin(t * 2) * 0.2, 0.6) * A(0, if o.live then t * 3 % (pi * 2) else math.sin(t * 0.7) * 0.5, 0)
		chest.step(t, dt)
	end
	o.set("ready")
	return o
end

------------------------------------------------------------ порталы и камни пути
--- Портал: овал с вихрем. color — цвет, s — размер (1 = 7 студов ширины).
function Props.portal(parent, cf: CFrame, color, s: number?, frame: boolean?)
	s = s or 1
	local c = color or "50b0ff"
	local m = model(parent, "Portal")
	local w, h = 6 * s, 9 * s
	local mid = cf * CF(0, h / 2 + 0.6, 0)
	Kit.mesh(m, "GlowingOrb_05", mid, { size = V(w, h, 0.5 * s), color = c, mat = NEON, tr = 0.3 })
	Kit.mesh(m, "GlowingOrb_05", mid, { size = V(w * 0.72, h * 0.74, 0.62 * s), color = Kit.mix(c, "101028", 0.5), mat = NEON, tr = 0.35 })
	Kit.mesh(m, "GlowingOrb_05", mid, { size = V(w * 0.36, h * 0.4, 0.74 * s), color = Kit.mix(c, "ffffff", 0.6), mat = NEON, tr = 0.25 })
	local n = 24
	local rim = {}
	for i = 1, n do table.insert(rim, Kit.mesh(m, "Gem_04", mid, { size = V(0.55, 1.5, 0.55) * s, color = Kit.mix(c, "ffffff", 0.35), mat = NEON })) end
	if frame then
		ring(m, cf * CF(0, 0.2, 0), 5.4 * s, 1.4 * s, 0.6, "8a8478", M.Limestone)
		for i = -1, 1, 2 do Kit.mesh(m, "Obelisk_02", cf * CF(i * 5.6 * s, 4.6 * s, 0.4) * A(0, 0, 0), { size = V(1.9, 9.4, 2.4) * s, color = "6a6474", mat = M.Slate }) end
	end
	local src = Kit.part(m, V(w * 0.6, h * 0.6, 0.4), mid, "ffffff", nil, { tr = 1, shadow = false })
	Kit.emitter(src, { tex = "vortex", colors = { Kit.mix(c, "ffffff", 0.5), c }, size = { { 0, 4.4 * s }, { 1, 0.4 * s } }, tr = { { 0, 1 }, { 0.3, 0.35 }, { 1, 0.9 } }, life = { 1, 1.6 }, rate = 9, speed = 0.1, spin = { 120, 220 } })
	Kit.emitter(src, { tex = "spark", colors = { "ffffff", c }, size = { 0.5 * s, 0.1 }, life = { 0.8, 1.5 }, rate = 12, speed = { 1, 4 }, spread = 180 })
	Kit.light(src, c, 26 * s, 2)
	local o = { model = m, pos = cf.Position + V(0, 4 * s, 0) }
	function o.set(state) power(src, state ~= "off") for _, p in m:GetChildren() do if p.Material == NEON then p.LocalTransparencyModifier = if state == "off" then 1 else 0 end end end
	function o.step(t)
		for i, p in rim do
			local a = (i - 1) * pi * 2 / n + t * 0.5
			local k = 1 + math.sin(t * 3 + i * 1.7) * 0.03
			-- осколки лежат вдоль обода
			p.CFrame = mid * CF(math.cos(a) * w * 0.53 * k, math.sin(a) * h * 0.52 * k, 0) * A(0, 0, math.atan2(math.cos(a) * h, -math.sin(a) * w) - pi / 2)
		end
	end
	o.step(0)
	return o
end
--- Камень пути: off (не открыт) | on.
function Props.waypoint(parent, cf: CFrame, color)
	local c = color or "60c8ff"
	local m = model(parent, "Waypoint")
	Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.3, 0), { size = V(12, 0.9, 12), color = "8f8a7e", mat = M.Limestone })
	Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.9, 0), { size = V(8, 0.7, 8), color = "a8a294", mat = M.Limestone })
	for i = 0, 3 do Kit.mesh(m, "Pillar_Square_03", cf * A(0, i * pi / 2 + pi / 4, 0) * CF(0, 2.6, -5.2), { size = V(1.5, 4.6, 1.5), color = "8f8a7e", mat = M.Limestone }) end
	local n = #m:GetChildren()
	local r1 = ring(m, cf * CF(0, 1.32, 0), 3.4, 0.4, 0.12, c, NEON)
	local r2 = ring(m, cf * CF(0, 0.8, 0), 5.2, 0.3, 0.1, c, NEON)
	for i = 0, 3 do Kit.mesh(m, "Gem_01", cf * A(0, i * pi / 2 + pi / 4, 0) * CF(0, 5.3, -5.2), { size = V(0.8, 0.9, 0.8), color = c, mat = NEON }) end
	local gem = Kit.mesh(m, "Gem_04", cf * CF(0, 5.6, 0), { size = V(1.9, 4.2, 1.9), color = Kit.mix(c, "ffffff", 0.25), mat = NEON })
	local lit = since(m, n)
	Kit.emitter(gem, { tex = "glow", colors = { c }, size = { 0.8, 0.1 }, life = { 1.4, 2.4 }, rate = 10, speed = { 0.6, 2 }, spread = 180 })
	Kit.light(gem, c, 28, 1.6)
	local o = { model = m, pos = cf.Position + V(0, 4, 0), on = true }
	function o.set(state)
		o.on = state == "on"
		power(gem, o.on)
		for _, p in lit do p.Material = if o.on then NEON else M.Slate p.Color = Kit.hex(if o.on then (if p == gem then Kit.mix(c, "ffffff", 0.25) else c) else "5a5a62") end
	end
	function o.step(t) gem.CFrame = cf * CF(0, 5.6 + (if o.on then math.sin(t * 1.4) * 0.4 else -1.2), 0) * A(0, if o.on then t * 0.8 % (pi * 2) else 0.3, if o.on then 0 else 0.5) end
	return o
end

------------------------------------------------------------ добыча мира
local ORE = { scrap = "a8b0bc", essence = "5ad0ff", frost_salt = "c8f4ff", ember_ash = "ff7a30", starmetal = "ffe08a", moonherb = "8affd0", ichor = "c0e040" }
Props.ORE = ORE
--- Источник: kind herb | ore | crystal. Состояния: full | empty.
function Props.node(parent, cf: CFrame, kind: string, mat: string)
	local c = ORE[mat] or "c0c0c0"
	local m = model(parent, "Node")
	local live = {}
	if kind == "herb" then
		Kit.mesh(m, "Plant_Fern_02", cf * CF(0, 0.9, 0), { size = V(3.6, 1.8, 3.6) })
		for i = 0, 4 do
			local a, d = i * 1.3, 0.5 + (i % 3) * 0.45
			local h = 2 + (i * 5 % 4) * 0.35
			table.insert(live, Kit.part(m, V(0.12, h, 0.12), cf * CF(math.cos(a) * d, h / 2, math.sin(a) * d) * A(math.sin(a) * 0.15, 0, -math.cos(a) * 0.15), "5a9a4a", M.SmoothPlastic, { shadow = false }))
			table.insert(live, Kit.mesh(m, if mat == "ichor" then "GlowingOrb_05" else "PurpleFlower", cf * CF(math.cos(a) * d * 1.25, h + 0.2, math.sin(a) * d * 1.25) * A(0, a, 0), { size = V(0.8, 0.8, 0.8), color = c, mat = NEON }))
		end
	elseif kind == "ore" then
		Kit.mesh(m, "Rock_Boulder_01", cf * CF(0, 1.5, 0), { size = V(5.2, 4, 4.6), color = "6a6660", mat = M.Slate })
		Kit.mesh(m, "Rock_Pile_05", cf * CF(0.4, 0.5, -0.5), { size = V(6.4, 1.5, 5.6), color = "5e5a55", mat = M.Slate })
		for i, p in { { 0.9, 3, -1.2, 20, -25 }, { -1.2, 2.5, -1.5, 35, 30 }, { 0, 1.7, -2.2, 70, 0 }, { 1.9, 1.7, -0.7, 20, -60 }, { -1.9, 1.5, 0.2, 0, 65 }, { 0.2, 3.5, 0.6, -10, 8 } } do
			table.insert(live, Kit.mesh(m, if i % 2 == 0 then "Gem_Spike_01" else "Gem_01", cf * CF(p[1], p[2], p[3]) * A(rad(-p[4]), 0, rad(p[5])), { size = if i % 2 == 0 then V(0.7, 1.5, 0.7) else V(0.95, 1, 0.95), color = c, mat = if mat == "scrap" then M.Metal else NEON }))
		end
	else
		Kit.mesh(m, "Rock_Pile_05", cf * CF(0, 0.5, 0), { size = V(5.4, 1.4, 5), color = "5a5470", mat = M.Slate })
		for i = 0, 5 do
			local a = i * 1.05
			local h = if i == 0 then 4.6 else 2 + (i * 3 % 4) * 0.5
			local d = if i == 0 then 0 else 1.2
			table.insert(live, Kit.mesh(m, "Gem_04", cf * CF(math.cos(a) * d, h * 0.4 + 0.3, math.sin(a) * d) * A(math.sin(a) * d * 0.3, a, -math.cos(a) * d * 0.3), { size = V(h * 0.3, h, h * 0.3), color = Kit.mix(c, "ffffff", 0.1 * (i % 3)), mat = NEON }))
		end
	end
	local src = Kit.part(m, V(3, 2, 3), cf * CF(0, 2, 0), "ffffff", nil, { tr = 1, shadow = false })
	Kit.emitter(src, { tex = "spark", colors = { "ffffff", c }, size = { 0.45, 0.05 }, life = { 0.8, 1.6 }, rate = 4, speed = { 0.4, 1.4 }, spread = 180 })
	Kit.light(src, c, 11, 0.8)
	local o = { model = m, pos = cf.Position + V(0, 2, 0) }
	function o.set(state)
		o.full = state ~= "empty"
		for _, p in live do p.Transparency = if o.full then 0 else 1 end
		power(src, o.full)
	end
	o.set("full")
	return o
end
--- Клад или камень с письменами: secret kind chest | lore.
function Props.lore(parent, cf: CFrame)
	local m = model(parent, "Lore")
	Kit.mesh(m, "Rune_Pillar_02", cf * CF(0, 3, 0), { size = V(3.2, 6.6, 2), color = "7a7488", mat = M.Slate })
	local g = {}
	for i = 0, 3 do table.insert(g, Kit.part(m, V(1.8 - (i % 2) * 0.6, 0.22, 0.1), cf * CF((i % 2) * 0.2, 4.6 - i * 0.8, -1.02), "9ad8ff", NEON, { shadow = false })) end
	table.insert(g, Kit.mesh(m, "Gem_01", cf * CF(0, 7.4, 0), { size = V(0.8, 1, 0.8), color = "9ad8ff", mat = NEON }))
	Kit.emitter(g[5], { tex = "glow", colors = { "9ad8ff" }, size = { 0.6, 0.05 }, life = { 1, 2 }, rate = 6, speed = { 0.4, 1.2 }, spread = 180 })
	Kit.light(g[5], "9ad8ff", 14, 1)
	local o = { model = m, pos = cf.Position + V(0, 4, 0) }
	function o.set(state) o.read = state == "open" for _, p in g do p.Color = Kit.hex(if o.read then "5a6a78" else "9ad8ff") end power(g[5], not o.read) end
	return o
end
--- Место для дела (touch): свиток с печатью на пюпитре; off после использования.
function Props.touch(parent, cf: CFrame, color)
	local c = color or "ffd070"
	local m = model(parent, "Touch")
	Kit.mesh(m, "Pillar_Square_03", cf * CF(0, 1.6, 0), { size = V(1.8, 3.2, 1.8), color = "7a6a54", mat = M.Limestone })
	Kit.mesh(m, "Book_01", cf * CF(0, 3.5, 0) * A(rad(20), 0, 0), { size = V(1.5, 0.4, 1.9), color = "7a3a28", mat = M.Leather })
	local r = ring(m, cf * CF(0, 0.12, 0), 3, 0.3, 0.1, c, NEON)
	local gem = Kit.mesh(m, "Gem_01", cf * CF(0, 5.2, 0), { size = V(0.7, 0.9, 0.7), color = c, mat = NEON })
	Kit.emitter(gem, { tex = "spark", colors = { "ffffff", c }, size = { 0.5, 0.05 }, life = { 0.8, 1.6 }, rate = 7, speed = { 0.4, 1.6 }, spread = 180 })
	Kit.light(gem, c, 16, 1.2)
	local o = { model = m, pos = cf.Position + V(0, 3, 0) }
	function o.set(state) local on = state ~= "off" power(gem, on) gem.Transparency = if on then 0 else 1 for _, p in r do p.Transparency = if on then 0 else 1 end end
	function o.step(t) gem.CFrame = cf * CF(0, 5.2 + math.sin(t * 2) * 0.25, 0) * A(0, t % (pi * 2), 0) end
	return o
end
--- Алтарь призыва мирового босса.
function Props.altar(parent, cf: CFrame, color)
	local c = color or "ff5040"
	local m = model(parent, "BossAltar")
	Kit.mesh(m, "Pillar_Square_Round_01", cf * CF(0, 0.3, 0), { size = V(14, 1, 14), color = "6a625a", mat = M.Slate })
	Kit.mesh(m, "Alter_01", cf * CF(0, 3.2, 0), { size = V(7.4, 5.4, 5.4), color = "5a544e", mat = M.Slate })
	for i = 0, 3 do Kit.mesh(m, "Bone_Rib_01", cf * A(0, i * pi / 2 + pi / 4, 0) * CF(0, 3.4, -6) * A(rad(20), 0, 0), { size = V(1.4, 6.8, 3) }) end
	local f = Kit.flame(m, cf * CF(0, 6.4, 0), 2, c, { range = 26 })
	ring(m, cf * CF(0, 0.85, 0), 5.8, 0.35, 0.12, c, NEON)
	return { model = m, pos = cf.Position + V(0, 5, 0), set = function(state) power(f, state ~= "off") end }
end
--- Разлом: рваная трещина в воздухе и камни вокруг.
function Props.rift(parent, cf: CFrame)
	local m = model(parent, "Rift")
	local c = "a040ff"
	local list = {}
	for i = 0, 8 do
		local y = i * 1.5
		local x = math.sin(i * 1.9) * 0.9
		Kit.mesh(m, "Gem_04", cf * CF(x, 2.4 + y, 0) * A(0, 0, math.cos(i * 1.9) * 0.6), { size = V(1.5 - math.abs(i - 4) * 0.22, 2.6, 0.5), color = Kit.mix(c, "ffffff", 0.45), mat = NEON })
	end
	for i = 0, 9 do table.insert(list, Kit.mesh(m, if i % 2 == 0 then "Rock_01" else "Rock_03", cf, { size = V(1.6, 1.4, 1.5) * (0.7 + (i * 3 % 5) * 0.22), color = "3a3048", mat = M.Slate })) end
	ring(m, cf * CF(0, 0.12, 0), 9, 0.5, 0.12, c, NEON) ring(m, cf * CF(0, 0.12, 0), 34, 0.6, 0.12, c, NEON, 40, 0.35)
	local src = Kit.part(m, V(2, 12, 1), cf * CF(0, 8, 0), "ffffff", nil, { tr = 1, shadow = false })
	Kit.emitter(src, { tex = "smoke", colors = { c, "200838" }, size = { 3, 7 }, tr = { 0.4, 1 }, life = { 1, 2 }, rate = 14, speed = { 2, 6 }, spread = 180, light = 0.6 })
	Kit.emitter(src, { tex = "spark", colors = { "ffffff", c }, size = { 0.9, 0.1 }, life = { 0.6, 1.4 }, rate = 20, speed = { 3, 9 }, spread = 180 })
	Kit.light(src, c, 44, 3)
	local o = { model = m, pos = cf.Position + V(0, 6, 0) }
	function o.step(t) for i, p in list do local a = t * (0.3 + i % 3 * 0.12) + i * 0.7 p.CFrame = cf * A(0, a, 0) * CF(0, 3 + i * 1.1 + math.sin(t + i) * 0.7, -5 - i % 4) * A(t * 0.6 + i, t * 0.4, 0) end end
	return o
end

------------------------------------------------------------ тотемы, ловушки героев, турели
--- Приспособление героя по виду эффекта навыка.
function Props.gadget(parent, cf: CFrame, fx: string, r: number?)
	local m = model(parent, "Gadget")
	local o = { model = m, pos = cf.Position + V(0, 3, 0), born = nil }
	if fx == "ballista" then
		for i = 0, 2 do Kit.part(m, V(0.4, 3.4, 0.4), cf * A(0, i * 2.09, 0) * CF(0, 1.4, -0.9) * A(rad(-28), 0, 0), "7a5230", M.Wood) end
		local n = #m:GetChildren()
		Kit.part(m, V(0.6, 0.6, 4), cf * CF(0, 3.2, 0), "8a5e38", M.Wood)
		Kit.part(m, V(3.4, 0.4, 0.5), cf * CF(-1.4, 3.3, -1.3) * A(0, rad(24), 0), "6a4628", M.Wood)
		Kit.part(m, V(3.4, 0.4, 0.5), cf * CF(1.4, 3.3, -1.3) * A(0, rad(-24), 0), "6a4628", M.Wood)
		Kit.part(m, V(0.24, 0.24, 3.6), cf * CF(0, 3.6, -0.8), "c8c8d0", M.Metal)
		Kit.part(m, V(1, 0.8, 0.8), cf * CF(0, 3.2, 1.6), "c89a40", M.Metal)
		local g, yaw, want, kick = group(cf, since(m, n)), 0, 0, 0
		function o.aim(x, z) local d = V(x, 0, z) - cf.Position want = math.atan2(-d.X, -d.Z) - select(2, cf:ToOrientation()) kick = 1 end
		function o.step(_, dt)
			yaw += ((want - yaw + pi) % (pi * 2) - pi) * math.min(1, dt * 14)
			kick = math.max(0, kick - dt * 5)
			move(g, cf * A(0, yaw, 0) * CF(0, 0, kick * 0.6))
		end
	elseif fx == "totem" then
		Kit.mesh(m, "Pillar_Square_06", cf * CF(0, 2.4, 0), { size = V(1.8, 5, 1.8), color = "7a5a3c", mat = M.Wood })
		for i, c in { "ff6a30", "60c8ff", "ffe060" } do Kit.part(m, V(1.96, 0.5, 1.96), cf * CF(0, 0.6 + i * 1.3, 0), c, NEON) end
		Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 5.8, 0), { size = V(1.7, 1.9, 2) })
		local gem = Kit.mesh(m, "Gem_01", cf * CF(0, 7.6, 0), { size = V(1, 1.2, 1), color = "ffb0ff", mat = NEON })
		Kit.emitter(gem, { tex = "glow", colors = { "ffb0ff" }, size = { 0.7, 0.1 }, life = { 0.6, 1.2 }, rate = 10, speed = { 1, 3 }, spread = 180 })
		Kit.light(gem, "ffb0ff", 14, 1.2)
		function o.aim() end
		function o.step(t) gem.CFrame = cf * CF(0, 7.6 + math.sin(t * 3) * 0.3, 0) * A(0, t * 2 % (pi * 2), 0) end
	elseif fx == "spiketrap" then
		Kit.part(m, V(0.24, 3.6, 3.6), cf * CF(0, 0.14, 0) * A(0, 0, pi / 2), "4a4a52", M.Metal, { shape = "Cylinder" })
		for i = 0, 9 do Kit.mesh(m, "Bone_Spike_01", cf * A(0, i * pi / 5, 0) * CF(0, 0.6, -1.7) * A(rad(-35), 0, 0), { size = V(0.34, 1.2, 0.34), color = "c8c8d0", mat = M.Metal }) end
		Kit.part(m, V(0.3, 1, 1), cf * CF(0, 0.3, 0) * A(0, 0, pi / 2), "ff5040", NEON, { shape = "Cylinder" })
	elseif fx == "firetrap" then
		Kit.part(m, V(0.4, 2.6, 2.6), cf * CF(0, 0.2, 0) * A(0, 0, pi / 2), "3a2a24", M.Metal, { shape = "Cylinder" })
		Kit.mesh(m, "GlowingOrb_05", cf * CF(0, 0.9, 0), { size = V(1.4, 1.4, 1.4), color = "ff7a30", mat = NEON })
		Kit.flame(m, cf * CF(0, 1.2, 0), 0.7, "ff8a30", { range = 10 })
	else
		local c = "c0c8ff"
		Kit.mesh(m, "Gem_04", cf * CF(0, 2.2, 0), { size = V(1, 3, 1), color = c, mat = NEON })
		Kit.light(m:GetChildren()[1], c, 12, 1)
	end
	if r and r > 0 then ring(m, cf * CF(0, 0.08, 0), r, 0.18, 0.08, "ffffff", NEON, nil, 0.7) end
	return o
end

--- Костёр, доска объявлений, сундук хранилища — простые предметы без состояний.
function Props.campfire(parent, cf: CFrame)
	local m = model(parent, "Campfire")
	Kit.mesh(m, "Prop_CampFire_01", cf * CF(0, 0.7, 0), { s = 1.2 })
	Kit.flame(m, cf * CF(0, 1, 0), 2, "ff9a40", { range = 28 })
	return { model = m, pos = cf.Position + V(0, 2, 0) }
end

return Props
