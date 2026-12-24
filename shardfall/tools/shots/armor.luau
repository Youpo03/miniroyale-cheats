-- доспехи на манекене R15: args 3 — виды через запятую, 4 — ступени "1,2,…", 5 — "gems", 6 — поворот
return function(env)
	local A, W, D, Kit = env.req("Models/Armor"), env.req("Models/Weapons"), env.req("Data"), env.req("Models/Kit")
	local root, labels = Instance.new("Folder"), {}
	local kinds = string.split(env.args[3], ",")
	local tiers = {}
	for _, t in string.split(env.args[4] or "1,2,3,4,5,6,7,8,9,10", ",") do table.insert(tiers, tonumber(t)) end
	local G = { "ruby", "sapphire", "topaz", "emerald", "amethyst", "diamond", "onyx", "opal", "moonstone", "amber" }
	local step, rowh = 5, 7.6
	local skin = { "e0b090", "8a5a3a", "f0cba8", "c08a60" }
	for row, kind in kinds do
		for i, t in tiers do
			local x, y = (i - 1) * step, -(row - 1) * rowh
			local at = CFrame.new(x, y, 0) * CFrame.Angles(0, math.rad(180 + (tonumber(env.args[6] or "") or 24)), 0)
			local looks = {}
			local function l(b) local e = { b = b, r = 3 } if env.args[5] == "gems" then e.g = {} for j = 1, 4 do e.g[tostring(j)] = `{G[(t + j * 3) % 10 + 1]}:{math.min(8, t)}` end end return e end
			for _, s in { "helm", "chest", "gloves", "boots" } do if D.bases[`{s}_{kind}_{t}`] then looks[s] = l(`{s}_{kind}_{t}`) end end
			local function pick(slot, n) local list = D.basesBySlot[slot] return list[(n - 1) % #list + 1].id end
			looks.belt = l(pick("belt", t))
			if t % 2 == 0 then looks.cloak = l(pick("cloak", t // 2 + row)) end
			looks.amulet = l(pick("amulet", t)) looks.relic = l(pick("relic", t)) looks.ring2 = l(pick("ring", t))
			local m = A.dummy(looks, { fx = false })
			for n, b in A.BODY do if n == "Head" then Kit.part(m, Vector3.new(1.2, 1.25, 1.25), b[2] * CFrame.Angles(0, 0, math.rad(90)), skin[(i + row) % 4 + 1], nil, { shape = "Cylinder" }) for e = -1, 1, 2 do Kit.part(m, Vector3.new(0.12, 0.26, 0.05), b[2] * CFrame.new(e * 0.2, 0.06, -0.61), "141014") end continue end Kit.part(m, b[1], b[2], if string.find(n, "Torso") or string.find(n, "UpperArm") then "3a5a8a" elseif string.find(n, "Leg") then "2a2e3a" else skin[(i + row) % 4 + 1], nil, { name = n }) end
			local wm = W.build({ b = ({ "sword", "axe", "spear", "staff", "bow", "dagger", "mace", "greatsword", "scythe", "hammer" })[t] .. "_" .. t, r = 3 })
			for _, p in wm:GetChildren() do if p:IsA("BasePart") then p.CFrame = CFrame.new(1.5, 2.0, 0) * CFrame.Angles(math.rad(-90 + 20), 0, 0) * p.CFrame p.Parent = m end end
			for _, p in m:GetChildren() do if p:IsA("BasePart") then p.CFrame = at * p.CFrame end end
			m.Parent = root
			table.insert(labels, { pos = { x, y - 0.6, 0 }, text = `{kind}_{t}`, size = 12 })
		end
	end
	local w, h = #tiers * step, #kinds * rowh
	local d = 80
	return root, { labels = labels, w = 1700, h = math.floor(1700 * h / w), camera = { pos = { w / 2 - step / 2, -h / 2 + rowh - 1 + 8, d }, target = { w / 2 - step / 2, -h / 2 + rowh - 1.2, 0 }, fov = 2 * math.deg(math.atan(h / 2 / d)) }, sky = { top = "#39435a", bottom = "#6a7690" }, bloom = 0.35 }
end
