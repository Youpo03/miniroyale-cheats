return function(env)
	local P, Kit, Gen = env.req("Models/Props"), env.req("Models/Kit"), env.req("Game/DungeonGen")
	local root, labels = Instance.new("Folder"), {}
	local x, z, list = 0, 0, {}
	local function put(o, name, w) table.insert(list, o) table.insert(labels, { pos = { x, -0.6, z - 5 }, text = name, size = 11 }) x += w end
	Kit.part(root, Vector3.new(400, 1, 200), CFrame.new(80, -0.5, 0), "6a665e", Enum.Material.Slate)
	local set = env.args[3] or "a"
	local cf = function() return CFrame.new(x, 0, z) end
	if set == "a" then
		for i = 1, 5 do local o = P.chest(root, cf(), i) o.set(if i % 2 == 0 then "open" elseif i == 3 then "locked" else "ready", nil, true) put(o, "chest" .. i, 8) end
		local o = P.shrine(root, cf(), { "shrine_might", "shrine_arcane", "shrine_guard" }) o.set("ready") put(o, "shrine", 10)
		o = P.brazier(root, cf(), "ffa040") o.set("lit", 0) put(o, "brazier", 9)
		for i = 1, 4 do o = P.rune(root, cf(), i) if i == 2 then o.flash() end put(o, "rune" .. i, 10) end
		x, z = 0, 24
		o = P.cursed(root, cf(), 4) o.set("open", nil, true) put(o, "cursed", 16)
		o = P.portal(root, cf(), "50b0ff", 1, true) put(o, "portal", 16)
		o = P.waypoint(root, cf()) o.set("on") put(o, "waypoint", 15)
		o = P.waypoint(root, cf()) o.set("off") put(o, "waypoint off", 14)
		o = P.altar(root, cf()) put(o, "altar", 15)
		o = P.rift(root, cf()) put(o, "rift", 10)
	elseif set == "b" then
		for i, k in { { "herb", "moonherb" }, { "herb", "ichor" }, { "ore", "scrap" }, { "ore", "ember_ash" }, { "ore", "frost_salt" }, { "crystal", "starmetal" }, { "crystal", "essence" } } do put(P.node(root, cf(), k[1], k[2]), k[2], 8) end
		put(P.lore(root, cf()), "lore", 7) put(P.touch(root, cf()), "touch", 8)
		for _, f in { "ballista", "totem", "spiketrap", "firetrap" } do put(P.gadget(root, cf(), f), f, 7) end
		x, z = 0, 26
		for _, t in { { t = "spikes", w = 11, h = 11 }, { t = "gas", r = 8 }, { t = "fire", w = 11, h = 11 }, { t = "ice", r = 6 }, { t = "void", r = 7 }, { t = "blades", dx = 6, dz = 0, r = 3.4 } } do
			t.x, t.z, t.period, t.up, t.phase = x, z, 4, 2, 0
			put(P.trap(root, t, Vector3.zero, "crypt"), t.t, 19)
		end
	else
		local tiles = env.args[4] or "crypt"
		for _, k in { "gate", "boss", "vault", "secret" } do local o = P.gate(root, CFrame.new(x, 0, 0), k, tiles) if env.args[5] == "open" then o.set("open", nil, true) end put(o, k, 28) end
	end
	for _ = 1, 20 do for _, o in list do if o.step then o.step(1, 0.05) end end end
	local w = if set == "c" then 84 elseif set == "a" then 92 else 90
	return root, { labels = labels, w = 1600, h = 800, maxLights = 40, maxParticles = 10, camera = { pos = { w / 2, 30, -62 }, target = { w / 2, 4, 8 }, fov = 42 }, sun = { dir = { 0.4, -1, 0.7 }, color = { 1, 0.95, 0.85 }, k = 1.6 }, sky = { top = "#30364a", bottom = "#4a5068" } }
end
