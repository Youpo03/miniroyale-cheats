-- место мира с рельефом и природой: args 3 — id, 4 — охват, 5 — высота камеры, 6 — поворот от дороги, 7 — дальность камеры, 8 — ширина картинки
return function(env)
	local L, Kit, Layout, W, Flora, Data, Mon, Rig = env.req("Models/Landmarks"), env.req("Models/Kit"), env.req("Game/Layout"), env.req("Game/WorldMap"), env.req("Models/Flora"), env.req("Data"), env.req("Models/Monsters"), env.req("Models/Rig")
	local Anim = env.req("Models/Anim")
	local root, labels = Instance.new("Folder"), {}
	local p = Data.places[env.args[3]]
	local r = tonumber(env.args[4]) or p.r + 60
	local n = 0
	for _, q in Data.list.places do
		if math.abs(q.x - p.x) < r + q.r and math.abs(q.z - p.z) < r + q.r then
			for _, it in Layout.place(q.id).items do if (it.x - p.x) ^ 2 + (it.z - p.z) ^ 2 < r * r then L.build(root, it, W.height(it.x, it.z) or 0) n += 1 end end
			for _, c in Data.list.npcs do if c.at == q.id then local x, z = Layout.at(q.id, c.off[1], c.off[2]) local t = Mon.npc(c.id, c.look):spawn(Mon.npcScale(c.look)) t.model.Parent = root Rig.apply(t, CFrame.new(x, W.height(x, z) or 0, z) * CFrame.Angles(0, math.rad(c.yaw) + Layout.rot(q.id), 0), Anim.pose(t, { t = x })) end end
		end
	end
	for _, b in W.bridges do local mx, mz = (b.ax + b.bx) / 2, (b.az + b.bz) / 2 if (mx - p.x) ^ 2 + (mz - p.z) ^ 2 < (r + 100) ^ 2 then L.bridge(root, b) end end
	for _, o in Layout.roadside() do if (o.x - p.x) ^ 2 + (o.z - p.z) ^ 2 < r * r then L.build(root, o, W.height(o.x, o.z) or 0) end end
	local fl = 0
	for cx = math.floor((p.x - r + W.SX) / 64), math.floor((p.x + r + W.SX) / 64) do for cz = math.floor((p.z - r + W.SZ) / 64), math.floor((p.z + r + W.SZ) / 64) do
		if cx >= 0 and cz >= 0 and cx < W.SX // 32 and cz < W.SZ // 32 then for i, f in W.scatter(cx, cz) do Flora.put(root, f.k, CFrame.new(f.x, f.y - 0.2, f.z) * CFrame.Angles(0, f.yaw, 0), f.s, i) fl += 1 end end
	end end
	local COL = { Grass = "6a9a48", LeafyGrass = "6f8a4a", Ground = "8a6a48", Rock = "8a8880", Mud = "5e5238", Asphalt = "57663e", Sand = "dcbc84", Sandstone = "c88a50", Snow = "e4eef6", Glacier = "a8cce0", Ice = "b8dcf0", Slate = "6a6a70", Basalt = "3a3230", CrackedLava = "a04020", Limestone = "c0b8c8", Cobblestone = "9a9286", Pavement = "a09888", Salt = "e8e4dc", Concrete = "908a80", WoodPlanks = "7a5a38", Brick = "9a6a50" }
	local step = if r > 160 then 4 else 3
	local m = math.floor(r * 2 / step)
	local T = { x0 = p.x - r, z0 = p.z - r, step = step, nx = m, nz = m, h = {}, c = {}, sea = if p.region == "isles" then nil else W.SEA - 0.4, water = if p.region == "swamp" then "#4a5a3a" else "#3a7a8a" }
	for j = 0, m - 1 do for i = 0, m - 1 do
		local x, z = T.x0 + i * step, T.z0 + j * step
		local h = W.column(x, z)
		table.insert(T.h, if h then math.floor(h * 100) / 100 else -99)
		table.insert(T.c, if h then COL[(W.surface(x, z, h, W.slope(x, z)))] or "ff00ff" else "000000")
	end end
	local reg = Data.regions[p.region]
	local l = reg.light
	local y = W.height(p.x, p.z) or 0
	local yaw, ch, far = Layout.rot(p.id) + math.rad(tonumber(env.args[6]) or 24), tonumber(env.args[5]) or 60, tonumber(env.args[7]) or r * 0.95
	print(n, "построек", fl, "растений")
	local function rgb(h, k) local c = Color3.fromHex(h) return { c.R * k, c.G * k, c.B * k } end
	return root, { labels = labels, terrain = T, w = tonumber(env.args[8]) or 1700, h = math.floor((tonumber(env.args[8]) or 1700) * 0.56), maxLights = 26, maxParticles = 14, exposure = 1.08, camera = { pos = { p.x + math.sin(yaw) * far, y + ch, p.z + math.cos(yaw) * far }, target = { p.x, y + 6, p.z }, fov = 46 }, fog = { color = "#" .. l.fog, near = 200, far = 1100 }, ambient = { sky = rgb(l.out, 1.1), ground = rgb(l.amb, 0.8), k = 1.1 }, sun = { dir = { 0.6, -0.8, 0.5 }, color = rgb(l.tint, 1), k = l.bright * 0.8 }, sky = { top = "#6a94c4", bottom = "#" .. l.fog } }
end
