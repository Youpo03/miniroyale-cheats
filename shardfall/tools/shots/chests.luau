return function(env)
	local Kit = env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local list = { { "Chest_01", "Chest_01_Lid" }, { "Chest_02", "Chest_02_lid" }, { "Chest_03", "Chest_03_lid" }, { "Chest_04", "Chest_04_lid" } }
	for i, p in list do
		local a, b = Kit.size(p[1]), Kit.size(p[2])
		local k = 4 / a.X
		Kit.mesh(root, p[1], CFrame.new(i * 6, a.Y * k / 2, 0), { size = a * k, color = "8a5a34", mat = Enum.Material.Wood })
		Kit.mesh(root, p[2], CFrame.new(i * 6, a.Y * k + b.Y * k / 2 + 0.5, 0), { size = b * k, color = "a06a3c", mat = Enum.Material.Wood })
		Kit.mesh(root, p[1], CFrame.new(i * 6, a.Y * k / 2, 7) * CFrame.Angles(0, math.pi, 0), { size = a * k, color = "8a5a34", mat = Enum.Material.Wood })
		Kit.mesh(root, p[2], CFrame.new(i * 6, a.Y * k + b.Y * k / 2 + 0.5, 7) * CFrame.Angles(0, math.pi, 0), { size = b * k, color = "a06a3c", mat = Enum.Material.Wood })
	end
	return root, { labels = labels, w = 1300, h = 700, camera = { pos = { 15, 9, -17 }, target = { 15, 1, 2 }, fov = 50 } }
end
