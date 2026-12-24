-- оружие: args 3 — вид (или "unique"), 4 — "gems" показать камни
return function(env)
	local W, D, Kit = env.req("Models/Weapons"), env.req("Data"), env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local kinds = string.split(env.args[3], ",")
	local gems = env.args[4] == "gems"
	local G = { "ruby", "sapphire", "topaz", "emerald", "amethyst", "diamond", "onyx", "opal", "moonstone", "amber" }
	local n = 0
	for row, kind in kinds do
		local list = {}
		if kind == "unique" then for _, u in D.list.uniques do local b = D.bases[u.base] if b.cat == "weapon" or b.cat == "offhand" then table.insert(list, { b = u.base, u = u.id }) end end
		else for t = 1, 10 do table.insert(list, { b = `{kind}_{t}` }) end end
		for i, l in list do
			l.r = 3
			l.up = if gems then 5 + i else 0
			if gems then l.g = {} for j = 1, 4 do l.g[tostring(j)] = `{G[(i + j * 3) % 10 + 1]}:{math.min(8, 1 + i // 1.3)}` end end
			local m = W.build(l, { fx = gems })
			local x, y = (i - 1) * 3.4, -(row - 1) * 8.4
			for _, p in m:GetChildren() do if p:IsA("BasePart") then p.CFrame = CFrame.new(x, y, 0) * CFrame.Angles(0, math.rad(if kind == "shield" or kind == "quiver" then 160 else 70), 0) * CFrame.Angles(0, 0, math.rad(0)) * p.CFrame end end
			m.Parent = root
			table.insert(labels, { pos = { x, y - 3.3, 0 }, text = l.u or l.b, size = 11 })
			n = math.max(n, i)
		end
	end
	local w, h = n * 3.4, #kinds * 8.4
	local d = 60
	return root, { labels = labels, w = 1700, h = math.floor(1700 * h / w), camera = { pos = { w / 2 - 1.7, -h / 2 + 4.9, d }, target = { w / 2 - 1.7, -h / 2 + 4.9, 0 }, fov = 2 * math.deg(math.atan(h / 2 / d)) }, sky = { top = "#39435a", bottom = "#6a7690" }, bloom = 0.35 }
end
