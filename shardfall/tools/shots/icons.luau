-- объёмные значки: args 3 — stack | item | flask
return function(env)
	local I, Data, Kit = env.req("Models/Icon3d"), env.req("Data"), env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local list = {}
	local what = env.args[3] or "stack"
	if what == "stack" then
		for _, d in Data.list.materials do table.insert(list, { d.id, I.stack(d.id) }) end
		for i, g in { "ruby:1", "sapphire:3", "topaz:4", "emerald:5", "amethyst:6", "diamond:7", "opal:8", "onyx:5" } do table.insert(list, { g, I.stack(g) }) end
		for _, g in { "might", "haste", "fire", "cold", "void", "twin_totem" } do table.insert(list, { g, I.stack("rune:" .. g .. ":" .. (#list % 5 + 1)) }) end
		for _, f in Data.list.flasks do table.insert(list, { f.id, I.flask(f.id, f.color, 0.8) }) end
	else
		for _, b in Data.list.bases do
			local want = if what == "jewel" then b.slot == "ring" or b.slot == "amulet" or b.slot == "relic" else (b.tier == 3 or b.tier == 8) and b.slot ~= "ring" and b.slot ~= "amulet" and b.slot ~= "relic"
			if want then table.insert(list, { b.id, I.item({ b = b.id, r = 4, g = {}, up = 0 }) }) end
		end
	end
	local cols = if what == "stack" then 11 else 10
	for i, e in list do
		local m, view = e[2], e[3]
		local cf = I.camera(m, view, 24)
		local _, size = I.span(m, cf.Rotation)
		local k = 2.6 / math.max(size.X, size.Y)
		local at = CFrame.new(((i - 1) % cols) * 3.4, -((i - 1) // cols) * 3.7, 0)
		local mid = I.span(m, cf.Rotation)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local rel = cf.Rotation:ToObjectSpace(p.CFrame)
				p.Size *= k
				p.CFrame = at * CFrame.new((rel.Position - mid) * k) * rel.Rotation
				for _, c in p:GetChildren() do if c:IsA("SpecialMesh") then c.Scale *= k end end
			end
		end
		m.Parent = root
		table.insert(labels, { pos = { at.X, at.Y - 1.65, 0 }, text = e[1], size = 10 })
	end
	local w, h = (cols - 1) * 3.4, ((#list - 1) // cols) * 3.7
	return root, { labels = labels, w = 1500, h = math.floor(1500 * (h + 4.4) / (w + 4)), camera = { pos = { w / 2, -h / 2 - 0.2, 60 }, target = { w / 2, -h / 2 - 0.2, 0 }, fov = 2 * math.deg(math.atan((h + 4.4) / 2 / 60)) }, sun = { dir = { 0.35, -0.6, -1 }, color = { 1, 0.97, 0.9 }, k = 2.2 }, sky = { top = "#20232e", bottom = "#2a2e3c" }, shadows = false, bloomK = 0.2 }
end
