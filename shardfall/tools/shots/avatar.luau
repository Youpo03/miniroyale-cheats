-- позы героя: args 3 — снаряжение через запятую (sword shield dual tome wand greatsword hammer spear staff bow none), 4 — анимации (или calm ready run rush),
-- 5 — доли времени "0.3,0.42,0.62", 6 — поворот в градусах, 7 — сколько в ряд, 8 — "bare" без доспехов; анимация "swing:2" — второй приём связки
return function(env)
	env.req("Core/Net")
	local M = env.M
	local _, ctx = M.addPlayer("Shot", 1, { client = false })
	return M.exec(ctx, function()
	local Av = M.require(ctx, M.game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.Avatars)
	local W = { sword = { "sword_4" }, shield = { "axe_3", "shield_3" }, dual = { "sword_5", "sword_5" }, tome = { "sword_2", "tome_4" }, wand = { "wand_5" }, greatsword = { "greatsword_4" }, hammer = { "hammer_4" }, scythe = { "scythe_5" }, spear = { "spear_4" }, staff = { "staff_5" }, bow = { "bow_4", "quiver_3" }, dagger = { "dagger_3", "dagger_3" }, none = {} }
	local C = { sword = "blademaster", shield = "warrior", dual = "blademaster", tome = "wanderer", wand = "mage", greatsword = "warrior", hammer = "paladin", scythe = "mage", spear = "blademaster", staff = "mage", bow = "ranger", dagger = "assassin", none = "wanderer" }
	local root, labels = Instance.new("Folder"), {}
	local cell, stepx, rowh = 0, 7.6, 8.4
	local cols = tonumber(env.args[7] or "") or 6
	local ks = {}
	for _, t in string.split(env.args[5] or "0.3,0.42,0.62", ",") do table.insert(ks, tonumber(t)) end
	local turn = tonumber(env.args[6] or "") or 30
	for _, kind in string.split(env.args[3], ",") do
		for _, anim in string.split(env.args[4], ",") do
			local name, nth = string.match(anim, "^(%a+):?(%d*)$")
			for _, k in ks do
				local i, row = cell % cols + 1, cell // cols + 1
				cell += 1
				local w = W[kind]
				local look = { main = w[1] and { b = w[1], r = 3 }, off = w[2] and { b = w[2], r = 3 }, c = C[kind] }
				if env.args[8] ~= "bare" then
					local a = ({ warrior = "plate", paladin = "templar", mage = "cloth", ranger = "leather", assassin = "shadow", blademaster = "leather", wanderer = "leather" })[C[kind]]
					look.chest, look.boots, look.gloves, look.cloak = { b = `chest_{a}_3`, r = 3 }, { b = `boots_{a}_3`, r = 3 }, { b = `gloves_{a}_3`, r = 3 }, { b = "cloak_ember", r = 3 }
				end
				local d = Av.doll(look, { class = C[kind] })
				d.pose(name, k, tonumber(nth) or 1)
				local at = CFrame.new((i - 1) * stepx, -(row - 1) * rowh, 0) * CFrame.Angles(0, math.rad(180 + turn), 0)
				for _, p in d.model:GetDescendants() do if p:IsA("BasePart") then p.CFrame = at * p.CFrame end end
				d.model.Parent = root
				table.insert(labels, { pos = { (i - 1) * stepx, -(row - 1) * rowh - 0.7, 0 }, text = `{kind} {anim} {k}`, size = 12 })
			end
		end
	end
	local w, h = cols * stepx, math.ceil(cell / cols) * rowh
	local px = 1700
	return root, { labels = labels, w = px, h = math.floor(px * h / w), camera = { pos = { w / 2 - stepx / 2, -h / 2 + rowh - 1 + 14, 80 }, target = { w / 2 - stepx / 2, -h / 2 + rowh - 1.4, 0 }, fov = 2 * math.deg(math.atan(h / 2 / 80)) }, sky = { top = "#39435a", bottom = "#6a7690" }, bloom = 0.3 }
	end)
end
