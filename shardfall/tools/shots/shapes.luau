return function(env)
	local Kit, Rig = env.req("Models/Kit"), env.req("Models/Rig")
	local root = Instance.new("Folder")
	local names = {}
	for k in Rig.SHAPE do table.insert(names, k) end
	table.sort(names)
	local extra = { "Rock_Round_01", "Rock_Rectangle_01", "Rock_Rectangle_05", "Rock_Rectangle_06", "Rock_Pillar_01", "Rock_Pillar_05", "Rock_Spike_01", "Rock_Rounded_01", "Rock_01", "Rock_03", "Rock_Small_01", "Bone_Spike_01", "Bone_Spike_04", "Bone_Horn_01", "Log_Spike_01", "Stalagmite_04", "Stalagmite_06", "Stalagmite_07", "Tree_Stump_01", "Tree_Stump_02", "Tree_Stump_03", "Tree_Stump_04", "Plant_Bush_01", "Plant_Bush_03", "Plant_Hedge_Bush_01", "Plant_Hedge_Bush_02", "Jewel_01", "Jewel_02", "Jewel_03", "Jewel_04", "Jewel_05", "Jewel_06", "Jewel_07", "Gem_02", "Gem_04", "Gem_05", "Mushroom_Giant_01", "Plant_Grass_01", "Moss_Patch_01", "Roots_01", "Vine_Spikes_03", "Bone_Rib_01", "Tree_Swamp_Root_01", "Rock_Flat_02", "Rock_Flat_Platform_Large_02", "RockPile_Pillar_03", "Terrain_DustPile_Small_01" }
	local labels = {}
	local n = 0
	local function put(name, mesh)
		local x, y = n % 12, n // 12
		local sz = Kit.size(mesh)
		local k = 3 / math.max(sz.X, sz.Y, sz.Z)
		Kit.mesh(root, mesh, CFrame.new(x * 4, -y * 5, 0) * CFrame.Angles(0, 0.6, 0), { s = k, color = "b8a890" })
		table.insert(labels, { pos = { x * 4, -y * 5 - 1.7, 0 }, text = name, size = 11 })
		n += 1
	end
	for _, k in names do put(k, Rig.SHAPE[k][1]) end
	for _, e in extra do put(e, e) end
	return root, { labels = labels, w = 1500, h = 720, camera = { pos = { 22, -10, 40 }, target = { 22, -10, 0 }, fov = 34 } }
end
