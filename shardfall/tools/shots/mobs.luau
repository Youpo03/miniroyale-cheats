-- лист монстров: args 3 — id через запятую или номер страницы
return function(env)
	local D, Mon, Rig = env.req("Data"), env.req("Models/Monsters"), env.req("Models/Rig")
	local Anim = env.req("Models/Anim")
	local a = env.args[3] or "1"
	local list = {}
	if tonumber(a) then
		local all = {}
		for _, d in D.list.monsters do if d.fam ~= "object" and not d.boss then table.insert(all, d) end end
		local p = tonumber(a)
		for i = (p - 1) * 18 + 1, p * 18 do table.insert(list, all[i]) end
	elseif a == "boss" then for _, d in D.list.monsters do if d.boss then table.insert(list, d) end end
	elseif a == "npc" then for _, d in D.list.npcs do table.insert(list, d) end
	elseif a == "pet" then for _, d in D.list.pets do table.insert(list, d) end
	else for _, id in string.split(a, ",") do table.insert(list, D.monsters[id]) end end
	local root, labels = Instance.new("Folder"), {}
	local cols = tonumber(env.args[4]) or 6
	local step = tonumber(env.args[5]) or 7
	for i, d in list do
		local t = if a == "npc" then Mon.npc(d.id, d.look) elseif a == "pet" then Mon.pet(d) else Mon.get(d)
		local s = t:spawn(if a == "boss" then 1 elseif a == "npc" then Mon.npcScale(d.look) elseif a == "pet" then (d.look.size or 1) * 2 else math.min(d.size, 1.5))
		local x, z = ((i - 1) % cols) * step, -((i - 1) // cols) * step * 1.2
		local y = if d.arch == "flyer" or d.arch == "eye" then 2.4 else 0
		local poses = string.split(env.args[6] or "idle", ",")
		local pose = Anim.pose(s, poses[(i - 1) % #poses + 1], 0.35)
		Rig.apply(s, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(180 + 28), 0), pose)
		s.model.Parent = root
		table.insert(labels, { pos = { x, -0.2, z + 1.5 }, text = d.id, size = 13 })
	end
	local g = Instance.new("Part")
	g.Size, g.CFrame, g.Anchored, g.Color, g.Material = Vector3.new(400, 1, 400), CFrame.new(0, -0.5, 0), true, Color3.fromHex("6d7a58"), Enum.Material.Grass
	g.Parent = root
	local w = (cols - 1) * step
	local rows = (#list - 1) // cols + 1
	local dist = math.max(w + step, rows * step * 1.3)
	return root, { labels = labels, w = 1600, h = if rows > 1 then 1000 else 640, camera = { pos = { w / 2, 3 + rows * step * 0.55, dist * 0.95 }, target = { w / 2, 2.2, -(rows - 1) * step * 0.6 }, fov = if rows > 1 then 42 else 34 }, shadowExtent = 70 }
end
