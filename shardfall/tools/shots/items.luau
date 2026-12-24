-- лист построек: args 3 — список «тип[:вариант]», 4 — столбцы, 5 — шаг, 6 — поворот камеры (0 — спереди)
return function(env)
	local L, Kit = env.req("Models/Landmarks"), env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local cols, step, yaw = tonumber(env.args[4]) or 6, tonumber(env.args[5]) or 30, math.rad(tonumber(env.args[6]) or 25)
	local list = string.split(env.args[3], ",")
	for i, n in list do
		local q = string.split(n, ":")
		local x, z = ((i - 1) % cols) * step, ((i - 1) // cols) * step * 1.25
		local v = q[2] and (tonumber(q[2]) or q[2])
		local o = { t = q[1], x = x, z = z, yaw = 0, s = tonumber(q[3]) or 1, v = v or 1, w = 14, d = 12, f = 2, roof = "8a4a34", wall = "e4d8bc", chimney = true, r = 8, h = 12, len = 12, hot = q[1] == "pool", burnt = v == 2, color = env.args[7] }
		if q[1] == "house" then o.f = v or 1 o.w = 13 + (v or 1) end
		L.build(root, o, 0)
		table.insert(labels, { pos = { x, -0.5, z - step * 0.42 }, text = n, size = 13 })
	end
	local w, d = (cols - 1) * step, ((#list - 1) // cols) * step * 1.25
	Kit.part(root, Vector3.new(900, 1, 900), CFrame.new(w / 2, -0.5, d / 2), "6f8f4e", Enum.Material.Grass)
	local dist = math.max(w * 0.95, d * 1.5) + step * 1.3
	return root, { labels = labels, w = 1700, h = 900, maxLights = 24, maxParticles = 12, exposure = 1.1, camera = { pos = { w / 2 + math.sin(yaw) * dist, dist * 0.55, d / 2 - math.cos(yaw) * dist }, target = { w / 2, step * 0.14, d / 2 }, fov = 40 }, sun = { dir = { 0.5, -1, 0.7 }, color = { 1, 0.94, 0.84 }, k = 2 } }
end
