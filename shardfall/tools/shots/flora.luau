-- лист природы: все виды и варианты
return function(env)
	local F, Kit = env.req("Models/Flora"), env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local names = {}
	for k in F.K do table.insert(names, k) end
	table.sort(names)
	local big = { tree = 1, spire = 1, mushroom_big = 1 }
	local x, z, row = 0, 0, 0
	local pass = env.args[3] or "trees"
	for _, k in names do
		local isBig = string.sub(k, 1, 4) == "tree" or k == "spire" or k == "mushroom_big"
		if isBig == (pass == "trees") then
			local step = if isBig then 15 else 7
			for v = 1, F.count(k) do
				F.put(root, k, CFrame.new(x, 0, z), 1, v)
				if v == 1 then table.insert(labels, { pos = { x, -0.5, z - 3 }, text = k, size = 12 }) end
				x += step
			end
			if x > (if isBig then 215 else 105) then x = 0 z += if isBig then 34 else 12 end
		end
	end
	Kit.part(root, Vector3.new(600, 1, 600), CFrame.new(100, -0.5, 60), "6f8a4f", Enum.Material.Grass)
	local w = if pass == "trees" then 250 else 118
	return root, { labels = labels, w = 1700, h = 950, camera = { pos = { w / 2 - 6, w * 0.34, -w * 0.62 }, target = { w / 2 - 6, 4, z * 0.45 }, fov = 46 }, sun = { dir = { 0.5, -1, 0.6 }, color = { 1, 0.95, 0.85 }, k = 2 }, exposure = 1.15 }
end
