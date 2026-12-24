-- лист готовых моделей: args 3 — имена через запятую, 4 — столбцы, 5 — шаг, 6 — поворот
return function(env)
	local Kit = env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local cols, step, yaw = tonumber(env.args[4]) or 12, tonumber(env.args[5]) or 3, math.rad(tonumber(env.args[6]) or 180)
	local list = string.split(env.args[3], ",")
	for i, n in list do
		local x, y = ((i - 1) % cols) * step, -((i - 1) // cols) * step * 2.3
		local sz = Kit.size(n)
		Kit.mesh(root, n, CFrame.new(x, y, 0) * CFrame.Angles(0, yaw, 0), {})
		table.insert(labels, { pos = { x, y - sz.Y / 2 - 0.35, 0 }, text = `{n} {math.round(sz.X * 10) / 10}x{math.round(sz.Y * 10) / 10}x{math.round(sz.Z * 10) / 10}`, size = 10 })
	end
	local w, h = (cols - 1) * step, ((#list - 1) // cols) * step * 2.3
	local d = math.max(w * 0.95, h * 1.8 + 8)
	return root, { labels = labels, w = 1700, h = math.floor(1700 * (h + step * 2.6) / (w + step)), camera = { pos = { w / 2, -h / 2, d * 2 }, target = { w / 2, -h / 2, 0 }, fov = 2 * math.deg(math.atan((h + step * 2.6) / 2 / (d * 2))) } }
end
