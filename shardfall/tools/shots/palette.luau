-- одни и те же модели в разных палитрах: args 3 — имена, 4 — номера текстур
return function(env)
	local Kit = env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local names, texs = string.split(env.args[3], ","), string.split(env.args[4], ",")
	for j, t in texs do
		for i, n in names do
			local p = Kit.mesh(root, n, CFrame.new((i - 1) * 21, 0, (j - 1) * 26), { base = true })
			if t ~= "0" then p.TextureID = "rbxassetid://" .. t end
			if j == 1 then print(n, p.TextureID) end
		end
		table.insert(labels, { pos = { -14, 2, (j - 1) * 26 }, text = t, size = 13 })
	end
	Kit.part(root, Vector3.new(600, 1, 600), CFrame.new(80, -0.5, 60), "7f9a5a", Enum.Material.Grass)
	local w, d = #names * 21, #texs * 26
	return root, { labels = labels, w = 1700, h = 900, camera = { pos = { w / 2 - 12, w * 0.42, -w * 0.55 }, target = { w / 2 - 12, 4, d * 0.4 }, fov = 52 }, sun = { dir = { 0.5, -1, 0.6 }, color = { 1, 0.95, 0.85 }, k = 2 } }
end
