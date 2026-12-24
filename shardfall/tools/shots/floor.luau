-- плитки пола сверху: args 3 — имена, 4 — столбцы
return function(env)
	local Kit = env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local cols = tonumber(env.args[4]) or 6
	for i, n in string.split(env.args[3], ",") do
		local x, z = ((i - 1) % cols) * 14, ((i - 1) // cols) * 16
		Kit.mesh(root, n, CFrame.new(x, 0, z), {})
		table.insert(labels, { pos = { x, 0.5, z + 7 }, text = n, size = 11 })
	end
	local rows = math.ceil(#string.split(env.args[3], ",") / cols)
	return root, { labels = labels, w = 1500, h = math.floor(1500 * rows * 16 / (cols * 14)), camera = { pos = { (cols - 1) * 7, 200, (rows - 1) * 8 + 30 }, target = { (cols - 1) * 7, 0, (rows - 1) * 8 }, fov = 2 * math.deg(math.atan(rows * 8 / 200)) } }
end
