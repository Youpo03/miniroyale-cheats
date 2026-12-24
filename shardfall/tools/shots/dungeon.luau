-- подземелье: args 3 — id, 4 — зерно, 5 — комната (номер, вид или all), 6 — высота камеры, 7 — поворот
return function(env)
	local Gen, Tiles = env.req("Game/DungeonGen"), env.req("Models/Tiles")
	local a = env.args
	local plan = Gen.build(a[3], tonumber(a[4]) or 1, { count = 1, elite = 1 })
	local root = Instance.new("Folder")
	local view = Tiles.build(plan, Vector3.zero, root, { solid = false, low = a[8] == "low" })
	local r
	for _, q in plan.rooms do if tostring(q.id) == a[5] or q.kind == a[5] then r = r or q end end
	local Data = env.req("Data")
	local L = Data.dungeons[a[3]].light
	local parts = #root:GetDescendants()
	print(a[3], "экземпляров", parts, "зон", #view.zones, "стен", #view.edges)
	env.M.quiet = false
	local function rgb(h, k) local c = Color3.fromHex(h) return { math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k) } end
	local o = { labels = {}, w = 1500, h = 900, sky = { top = "#" .. L.fog, bottom = "#" .. L.fog }, ambient = { sky = rgb(L.amb, 1.5), ground = rgb(L.amb, 0.9), k = 1.7 }, sun = { dir = { -0.35, -1, -0.45 }, color = rgb(L.tint, 1), k = 1.1 }, fog = { color = "#" .. L.fog, near = 70, far = 330 }, maxLights = 40, maxParticles = 14 }
	if not r then
		local x0, x1, z0, z1 = 1e9, -1e9, 1e9, -1e9
		for _, q in plan.rooms do x0, x1, z0, z1 = math.min(x0, q.x - q.w * 6), math.max(x1, q.x + q.w * 6), math.min(z0, q.z - q.h * 6), math.max(z1, q.z + q.h * 6) end
		local s = math.max(x1 - x0, (z1 - z0) * 1.6)
		o.camera = { pos = { (x0 + x1) / 2, s * 0.9, (z0 + z1) / 2 + s * 0.35 }, target = { (x0 + x1) / 2, 0, (z0 + z1) / 2 }, fov = 50 }
	else
		local y, yaw = tonumber(a[6]) or 40, math.rad(tonumber(a[7]) or 0)
		-- прячем ближние стены, как это делает камера игры
		local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		for _, e in view.edges do if e.dx * dir.X + e.dz * dir.Z > 0.3 then for _, p in e.parts do p:Destroy() end end end
		local d = y * 1.35
		o.camera = { pos = { r.x + dir.X * d, y, r.z + dir.Z * d }, target = { r.x, 2, r.z }, fov = 60 }
	end
	return root, o
end
