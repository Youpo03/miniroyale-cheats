-- рельеф из настоящих вокселей Ground, сглаженный примерно как в Roblox: args 3, 4 — x, z; 5 — охват; 6 — высота камеры; 7 — поворот; 8 — дальность; 9 — ширина картинки; 10 — «with» = с постройками
return function(env)
	local M, G, W, Kit, Build, Data = env.M, env.req("Game/Ground"), env.req("Game/WorldMap"), env.req("Models/Kit"), env.req("Models/Build"), env.req("Data")
	local a = env.args
	local X, Z, R = tonumber(a[3]), tonumber(a[4]), tonumber(a[5]) or 110
	local root = Instance.new("Folder")
	local floor = math.floor
	local i0, i1, k0, k1 = (X - R) // 4, (X + R) // 4, (Z - R) // 4, (Z + R) // 4
	local occ, mat, wet = {}, {}, {}
	local function key(i, j, k) return ((i + 1024) * 2048 + k + 1024) * 512 + j + 128 end
	local jl, jh = 1e9, -1e9
	M.onVoxels = function(region, m, o, l)
		local lo = region.CFrame.Position - region.Size / 2
		local bi, bj, bk = floor(lo.X / 4 + 0.5), floor(lo.Y / 4 + 0.5), floor(lo.Z / 4 + 0.5)
		for i = 1, #m do for j = 1, #m[i] do for k = 1, #m[i][j] do
			local v, q = o[i][j][k], l[i][j][k]
			local ci, ck = bi + i - 1, bk + k - 1
			if (v > 0 or q > 0) and ci >= i0 and ci <= i1 and ck >= k0 and ck <= k1 then
				local n = key(ci, bj + j - 1, ck)
				if v > 0 then occ[n], mat[n] = v, m[i][j][k].Name jl, jh = math.min(jl, bj + j - 1), math.max(jh, bj + j - 1) end
				if q > 0 then local c = ci * 4096 + ck local t = (bj + j - 1) * 4 + q * 4 if not wet[c] or wet[c] < t then wet[c] = t end end
			end
		end end end
	end
	G.begin()
	occ, mat, wet, jl, jh = {}, {}, {}, 1e9, -1e9
	G.need(X, Z, R * 1.5)
	-- «сети поверхности»: точка в каждом кубе, где заполненность пересекает половину
	local vert = {}
	local function at(i, j, k) return occ[key(i, j, k)] or 0 end
	for i = i0, i1 - 1 do for k = k0, k1 - 1 do for j = jl - 1, jh + 1 do
		local v = {}
		local solid = 0
		for q = 0, 7 do v[q] = at(i + q % 2, j + q // 2 % 2, k + q // 4) if v[q] >= 0.5 then solid += 1 end end
		if solid > 0 and solid < 8 then
			local sx, sy, sz, n = 0, 0, 0, 0
			for q = 0, 7 do for _, b in { 1, 2, 4 } do if q // b % 2 == 0 then
				local p, r = v[q], v[q + b]
				if (p >= 0.5) ~= (r >= 0.5) then
					local t = (0.5 - p) / (r - p)
					sx += q % 2 + (if b == 1 then t else 0) sy += q // 2 % 2 + (if b == 2 then t else 0) sz += q // 4 + (if b == 4 then t else 0)
					n += 1
				end
			end end end
			vert[key(i, j, k)] = Vector3.new((i + 0.5 + sx / n) * 4, (j + 0.5 + sy / n) * 4, (k + 0.5 + sz / n) * 4)
		end
	end end end
	local n = 0
	local function tri(p, q, r, c, m) if (q - p):Cross(r - p).Magnitude > 0.05 then Build.tri(root, p, q, r, 0.06, c, m) n += 1 end end
	local function quad(p, q, r, s, name)
		if not (p and q and r and s) then return end
		local c = Kit.hex(G.colors[name] or "ff00ff")
		local k = 0.93 + (math.sin(p.X * 1.3 + p.Z * 2.1) + math.sin(p.Z * 0.9 - p.Y * 1.7)) * 0.035
		c = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
		local m = if name == "CrackedLava" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if (p - r).Magnitude < (q - s).Magnitude then tri(p, q, r, c, m) tri(p, r, s, c, m) else tri(p, q, s, c, m) tri(q, r, s, c, m) end
	end
	for i = i0 + 1, i1 - 1 do for k = k0 + 1, k1 - 1 do for j = jl - 1, jh + 1 do
		local v = at(i, j, k) >= 0.5
		for d = 1, 3 do
			local i2, j2, k2 = i + (if d == 1 then 1 else 0), j + (if d == 2 then 1 else 0), k + (if d == 3 then 1 else 0)
			if v ~= (at(i2, j2, k2) >= 0.5) then
				local name = mat[if v then key(i, j, k) else key(i2, j2, k2)]
				local function V(x, y, z) return vert[key(i + x, j + y, k + z)] end
				if d == 1 then quad(V(0, -1, -1), V(0, 0, -1), V(0, 0, 0), V(0, -1, 0), name)
				elseif d == 2 then quad(V(-1, 0, -1), V(0, 0, -1), V(0, 0, 0), V(-1, 0, 0), name)
				else quad(V(-1, -1, 0), V(0, -1, 0), V(0, 0, 0), V(-1, 0, 0), name) end
			end
		end
	end end end
	local reg = Data.regions[W.regionAt(X, Z)] or Data.regions.meadow
	-- вода полосами
	for i = i0, i1 do
		local from, lvl
		for k = k0, k1 + 1 do
			local w = if k <= k1 then wet[i * 4096 + k] else nil
			if from and w ~= lvl then
				Kit.part(root, Vector3.new(4, 0.1, (k - from) * 4), CFrame.new(i * 4 + 2, lvl, (from + k) * 2), "2c8c94", Enum.Material.SmoothPlastic, { tr = 0.3, shadow = false })
				from = nil
			end
			if w and not from then from, lvl = k, w end
		end
	end
	if a[10] == "with" then
		for _, s in env.req("Models/Landmarks").sections() do if (s.x - X) ^ 2 + (s.z - Z) ^ 2 < (R + 260) ^ 2 or s.name == "Bridges" or s.name == "Roadside" then
			local f = Instance.new("Folder")
			for _, job in s.jobs do job(f) end
			for _, m in f:GetChildren() do local p = m:FindFirstChildWhichIsA("BasePart", true) if p and math.abs(p.Position.X - X) < R and math.abs(p.Position.Z - Z) < R then m.Parent = root end end
		end end
	end
	local l = reg.light
	local y = W.height(X, Z) or 30
	local yaw, up, far = math.rad(tonumber(a[7]) or 30), tonumber(a[6]) or 70, tonumber(a[8]) or R * 1.1
	print(n, "треугольников", W.regionAt(X, Z), "высота", y)
	local function rgb(h, k) local c = Color3.fromHex(h) return { c.R * k, c.G * k, c.B * k } end
	local w = tonumber(a[9]) or 1100
	return root, { w = w, h = floor(w * 0.58), maxLights = 12, maxParticles = 8, exposure = 1.08, shadowExtent = R * 2, camera = { pos = { X + math.sin(yaw) * far, y + up, Z + math.cos(yaw) * far }, target = { X, y, Z }, fov = 50 },
		ambient = { sky = rgb(l.out, 1.1), ground = rgb(l.amb, 0.8), k = 1.1 }, sun = { dir = { 0.6, -0.8, 0.5 }, color = rgb(l.tint, 1), k = l.bright * 0.8 }, sky = { top = "#6a94c4", bottom = "#" .. l.fog } }
end
