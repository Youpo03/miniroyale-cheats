--!nocheck
--[[ Боевые эффекты, расставленные рядами в миг расцвета. tools/shot.sh S fx выход.png <группа> [day] [low] [t=0.05 — сдвиг момента] [only=имя,имя] [near]
Группы: swing shot blast nova line cone zone tele fall hero aura gadget mob. film:<группа>:<имя> — один эффект в шести моментах подряд.
Играет настоящий Controllers/Vfx: события подаются через Ctl.emit так, чтобы к общему мигу каждый эффект был на своём пике. ]]
return function(env)
	local M, args = env.M, env.args
	local opt = {}
	for i = 4, #args do local k, v = string.match(args[i], "^(%w+)=(.+)$") if k then opt[k] = v else opt[args[i]] = true end end
	local group = args[3] or "blast"
	M.recordFx()
	env.req("Core/Net")
	local _, ctx = M.addPlayer("Fx", 501, { client = false })
	for i = 1, 24 do M.addPlayer("Hero" .. i, 1000 + i, { client = false }) end -- по герою на каждый эффект
	local labels, bounds = {}, { 1e9, 1e9, -1e9, -1e9 }
	local cam = { h = 1, step = 30, cols = 5 }
	local root = M.exec(ctx, function()
		local C = M.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		local function req(m) return M.require(ctx, m) end
		local Ctl = req(C.Ctl)
		local Kit, Data = req(Ctl.Shared.Models.Kit), Ctl.Data
		local V, CF, rad = Vector3.new, CFrame.new, math.rad
		Ctl.Dungeon = { info = {}, height = function() return 0 end }
		local mobs = {}
		Ctl.Entities = {
			get = function(id) return mobs[id] end, mid = function(e) return V(e.x, 3 * e.radius / 1.6, e.z) end, head = function(e) return V(e.x, 6 * e.radius / 1.6, e.z) end,
			near = function() return nil end,
		}
		local at = V(60, 3, 40)
		Ctl.Hero = { pos = function() return at end }
		local set = { quality = opt.low and "low" or "high" }
		Ctl.State = { setting = function(k, d) if set[k] ~= nil then return set[k] end return d end }
		local Vfx, F = req(C.Controllers.Vfx), req(C.Fx.Core)
		Ctl.Vfx = Vfx
		-- чучела вместо героев и монстров
		local world = Ctl.folder("Shot")
		local function body(x, z, color, s)
			s = s or 1
			local b = {}
			for _, q in { { V(1.9, 2.1, 1), V(0, 3.1, 0) }, { V(0.9, 2, 0.95), V(-0.5, 1, 0) }, { V(0.9, 2, 0.95), V(0.5, 1, 0) }, { V(0.85, 2, 0.9), V(-1.45, 3.1, 0) }, { V(0.85, 2, 0.9), V(1.45, 3.1, 0) }, { V(1.15, 1.15, 1.15), V(0, 4.8, 0) } } do
				table.insert(b, { Kit.part(world, q[1] * s, CF(x, 0, z) * CF(q[2] * s), color or "6a5f58", Enum.Material.SmoothPlastic), q[2] * s })
			end
			return function(cf) for _, q in b do q[1].CFrame = cf * CF(q[2]) end end
		end
		local Players = game:GetService("Players")
		local uid = 1000
		local function hero(x, z, yaw)
			uid += 1
			local ch = Instance.new("Model")
			local turn = CFrame.Angles(0, yaw or 0, 0)
			local r = Kit.part(ch, V(2, 2, 1), CF(x, 3, z) * turn, "ffffff", nil, { tr = 1, name = "HumanoidRootPart" })
			ch.Parent = world
			Players:GetPlayerByUserId(uid).Character = ch
			local mv = body(x, z, "8a7a6a")
			mv(CF(x, 0, z) * turn)
			return uid, function(px, pz) r.CFrame = CF(px, 3, pz) * turn mv(CF(px, 0, pz) * turn) end
		end
		local id = 0
		local function mob(x, z, r)
			id += 1
			mobs[id] = { id = id, x = x, y = 0, z = z, radius = r or 1.6, def = { fam = "beast", dt = "fire" }, team = 2 }
			body(x, z, "5a4a48", (r or 1.6) / 1.6)
			return id
		end
		local list = {}
		local sid = 0
		local function add(name, peak, fn, w) table.insert(list, { name = name, peak = peak, fn = fn, w = w or 1 }) end
		local function say(...) Ctl.emit(...) end
		local G = {}
		function G.swing()
			for _, s in { { "basic_melee", 9 }, { "cleave", 11 }, { "rend", 10 }, { "viper_strike", 9 }, { "flurry", 9 }, { "execute", 9.5 }, { "shield_bash", 8.5 }, { "holy_strike", 10 } } do
				local sk = Data.skills[s[1]]
				add(s[1], 0.17, function(x, z)
					body(x, z)
					body(x, z - 7, "5a4a48")
					Ctl.emit("cast", 501, s[1], 0.4, x, z)
					Vfx.swing(501, sk.fx, x, z, 0, s[2], sk.arc or 100, 1)
				end)
			end
			add("whirl", 0.5, function(x, z) body(x, z) req(C.Fx.Swing).whirl(function() return V(x, 0, z) end, 10, "d0d8e8") end)
			add("cuts", 0.14, function(x, z) for i = 1, 3 do say("nova", "cuts", x, z, 12, "void", i) end end)
		end
		function G.shot()
			local c = { bolt = "b0a0ff" }
			local dts = { bolt = "void", spit = "void", shard = "void", wave = "fire", firearrow = "fire", icearrow = "cold", fireball = "fire", icelance = "cold", stormorb = "light", spark = "light", phantom = "void", hammer = "fire", poisonarrow = "void" }
			local rs = { fireball = 2, stormorb = 3, bonespear = 2.2, crescent = 4, throw = 3, hammer = 3, wave = 3.2 }
			for _, fx in { "arrow", "powerarrow", "firearrow", "icearrow", "poisonarrow", "bolt", "knife", "phantom", "fireball", "icelance", "stormorb", "bonespear", "crescent", "throw", "hammer", "wave", "spit", "spark", "thorn", "shard", "web" } do
				add(fx, 0.22, function(x, z)
					sid += 1
					say("proj", sid, fx, x - 8, 0, z, 1, 0.12, if fx == "stormorb" then 30 else 60, 90, rs[fx] or 1.5, dts[fx] or "phys", false, c[fx] or false, false)
				end)
			end
			cam.step, cam.cols, cam.h = 22, 5, 0.7
		end
		function G.blast()
			local r = { slam = 12, cataclysm = 15, meteor = 14, burrow = 12, splash = 14, rock = 13, summon = 4, raise = 5, spiketrap = 8, spawn = 5 }
			local dt = { summon = "cold", hit = "phys", bolt = "light", shadowstep = "void" }
			for _, fx in { "slam", "aftershock", "cataclysm", "fireball", "icearrow", "void", "bolt", "meteor", "thunder", "sunlance", "sunfall", "spiketrap", "firetrap", "summon", "raise", "hit", "rock", "splash", "bomb", "root", "hands", "spit", "burrow", "shadowstep", "spawn" } do
				add(fx, if fx == "raise" or fx == "summon" then 0.3 elseif fx == "thunder" then 0.08 else 0.17, function(x, z) say("blast", fx, x, z, r[fx] or 9, dt[fx] or false, 0, false) end)
			end
			cam.step = 34
		end
		function G.nova()
			for _, q in { { "frostnova", 16 }, { "firenova", 15 }, { "curse", 12 }, { "drain", 12 }, { "heal", 14 }, { "divine", 20 }, { "light", 12 }, { "void", 12 }, { "phys", 12 }, { "drum", 16 } } do
				add(q[1], if q[1] == "curse" then 0.35 elseif q[1] == "divine" or q[1] == "heal" then 0.3 else 0.2, function(x, z) say("nova", q[1], x, z, q[2], "phys", 1) end)
			end
			for _, dt in { "light", "fire", "cold", "void" } do add("chain " .. dt, 0.09, function(x, z) for _, q in { { 0, 0 }, { 10, -6 }, { 16, 4 } } do body(x - 8 + q[1], z + q[2], "5a4a48") end say("chain", dt, { x - 8, z, x + 2, z - 6, x + 8, z + 4 }) end) end
			cam.step, cam.cols = 42, 5
		end
		function G.line()
			for _, q in { { "crack", 34, 7 }, { "shards", 24, 6 }, { "ice", 36, 6 }, { "sun", 48, 5 }, { "void", 40, 6 }, { "fire", 30, 7 }, { "light", 30, 6 }, { "hit", 26, 5 }, { "cart", 60, 12 } } do
				add(q[1], if q[1] == "sun" or q[1] == "void" or q[1] == "light" then 0.1 elseif q[1] == "cart" then 0.35 else 0.3, function(x, z) say("linefx", q[1], x, z + 18, 0, q[2], q[3], "phys") end)
			end
			cam.step, cam.cols = 22, 9
		end
		function G.cone()
			for _, q in { { "fire", 24, 60 }, { "ice", 24, 70 }, { "void", 22, 130 }, { "hit", 20, 100 }, { "acid", 22, 60 } } do add("cone " .. q[1], 0.24, function(x, z) mob(x, z, 2.4) say("conefx", q[1], x, z, 0, q[2], q[3], "phys", id) end) end
			for _, q in { { "fire", 30, 11 }, { "ice", 32, 12 }, { "void", 32, 12 }, { "hit", 30, 11 } } do add("ring " .. q[1], 0.24, function(x, z) say("ringfx", q[1], x, z, q[2], q[3], "phys") end) end
			cam.step, cam.cols = 70, 3
		end
		function G.zone()
			local r = { blizzard = 16, rift = 15, consecrate = 14, smoke = 13, poisoncloud = 11, firezone = 11, sand = 13, whirlpool = 11, lava = 10 }
			for _, fx in { "firezone", "blizzard", "poisoncloud", "smoke", "rift", "consecrate", "fire", "cold", "light", "void", "acid", "lava", "whirlpool", "sand" } do
				add(fx, 1.6, function(x, z) sid += 1 say("zone", sid, fx, x, z, r[fx] or 9, 6, "phys", false, if fx == "acid" or fx == "lava" or fx == "whirlpool" or fx == "sand" then 2 else 1) end)
			end
			cam.step = 38
		end
		function G.tele()
			for i, q in { { "c", 8, 0, "phys" }, { "c", 12, 0, "fire" }, { "r", 15, 6, "void" }, { "l", 26, 6, "phys" }, { "l", 26, 6, "cold" }, { "k", 22, 60, "fire" }, { "k", 18, 120, "void" }, { "c", 9, 0, "light" }, { "c", 9, 0, "cold" } } do
				local done = ({ 0.25, 0.5, 0.75, 0.97 })[(i - 1) % 4 + 1]
				add(`{q[1]} {q[4]} {done * 100}%`, 1.2 * done, function(x, z) say("tele", q[1], x, z + (if q[1] == "l" or q[1] == "k" then 11 else 0), q[2], q[3], 0, 1.2, q[4], false, nil) body(x + 3, z + 2) end)
			end
			add("spawn", 0.6, function(x, z) say("tele", "c", x, z, 4, 0, 0, 1, "void", "spawn") end)
			cam.step = 34
		end
		function G.fall()
			for _, q in { { "meteor", 14, 0.95 }, { "thunder", 8, 0.4 }, { "sunlance", 9, 0.5 }, { "bomb", 8, 1 }, { "rock", 8, 1 }, { "ice", 7, 1 }, { "void", 7, 1 }, { "spit", 7, 1 }, { "hands", 7, 1 }, { "root", 7, 1 } } do
				add(q[1], q[3] * 0.86, function(x, z) say("fall", q[1], x, z, q[2], q[3]) end)
			end
			add("rain", 0.9, function(x, z) say("rain", "rain", x, z, 13, 0.45, 1.2) end)
			cam.step = 34
		end
		function G.hero()
			for _, q in { "rush", "dance", "vault" } do add(q, 0.24, function(x, z) local u, mv = hero(x - 10, z, -math.pi / 2) say("dash", u, q, x - 10, z, x + 10, z, 0.3) return function(t) mv(x - 10 + 20 * math.min(1, t / 0.3), z) end end) end
			for _, q in { "blink", "shadowstep" } do add(q, 0.12, function(x, z) local u = hero(x + 8, z) say("blink", u, q, x - 8, z, x + 8, z) end) end
			add("dodge", 0.24, function(x, z) local u, mv = hero(x - 8, z, -math.pi / 2) say("dodge", u, 1, 0) return function(t) mv(x - 8 + 16 * math.min(1, t / 0.3), z) end end)
			add("leap", 0.12, function(x, z) local u, mv = hero(x - 8, z) say("leap", u, x - 8, z, x + 8, z, 0.4) return function(t) mv(x - 8 + 16 * math.min(1, t / 0.4), z) end end)
			add("flick", 0.09, function(x, z) mob(x, z) say("flick", 501, x, z, id) end)
			add("beam", 0.6, function(x, z) local u = hero(x - 10, z + 6, -1.2) say("beam", u, -1.2, 26) end)
			add("drink", 0.3, function(x, z) local u = hero(x, z) say("drink", u, (next(Data.flasks))) end)
			add("level", 0.35, function(x, z) local u = hero(x, z) say("level", 1, u, 10) end)
			add("revive", 0.35, function(x, z) local u = hero(x, z) say("revive", u, x, z) end)
			add("hdie", 0.25, function(x, z) local u = hero(x, z) say("hdie", u) end)
			add("cast fire", 0.45, function(x, z) local u = hero(x, z) say("cast", u, "fireball", 0.6, x, z) end)
			cam.step, cam.cols = 32, 5
		end
		function G.aura()
			for _, q in { { "shout", "war_cry", 0.22 }, { "guard", "iron_skin", 0.3 }, { "icearmor", "ice_armor", 0.42 }, { "resonance", "ult_wanderer", 0.32 }, { "aura", "aura_might", 0.4 }, { "aura", "aura_guard", 0.4 }, { "aura", "aura_haste", 0.4 }, { "heal", "heal", 0.4 }, { "divine", "divine_shield", 0.4 } } do
				add(q[1] .. " " .. q[2], q[3], function(x, z) local u = hero(x, z) say("buff", u, q[1], q[2], if q[1] == "shout" then 14 else false) end)
			end
			for i, fx in { "ballista", "totem", "spiketrap", "firetrap", "orbit" } do add(fx, 0.9, function(x, z) local u = if fx == "orbit" then hero(x, z) else 501 say("gadget", i, fx, x, z, 9, u, 9, 3) end) end
			cam.step = 30
		end
		function G.mob()
			for _, fx in { "rock", "spit", "bomb", "fire" } do add("lob " .. fx, 0.45, function(x, z) mob(x - 10, z) say("lob", id, x + 10, z, 0.8, fx) end) end
			for _, fx in { "fire", "void", "phys" } do add("mdash " .. fx, 0.28, function(x, z) local m = mob(x + 8, z, 2.6) say("mdash", 9000 + m, x - 14, z, x + 10, z, 0.4, fx) end) end
			for _, fx in { "burrow", "splash", "shadowstep" } do add("mhide " .. fx, 0.2, function(x, z) say("mshow", 0, x, z, fx) end) end
			add("mblink", 0.1, function(x, z) say("mblink", 0, x - 9, z, x + 9, z) end)
			add("stun", 0.12, function(x, z) mob(x, z, 2) say("stun", id, 1, "stun") end)
			add("freeze", 0.4, function(x, z) mob(x, z, 2) say("stun", id, 2, "freeze") end)
			add("phase", 0.35, function(x, z) mob(x, z, 4) say("phase", id, 2) end)
			add("charge", 0.5, function(x, z) mob(x, z, 2.4) req(C.Fx.Mob).charge(mobs[id], "fire", 0.8) end)
			for _, q in { { "die", 1.6 }, { "die elite", 2, true }, { "die boss", 5, true, true } } do add(q[1], 0.3, function(x, z) req(C.Fx.Mob).die({ radius = q[2], elite = q[3], boss = q[4], team = 2, def = { fam = "undead" } }, x, z) end) end
			for _, dt in { "crit phys", "fire", "cold", "light", "void" } do add("touch " .. dt, 0.08, function(x, z) req(C.Fx.Hit).touch(V(x, 3, z), if dt == "crit phys" then "phys" else dt, 1.6, dt == "crit phys", "beast") end) end
			cam.step = 32
		end
		function G.beam()
			for _, q in { { "sun", 3, 50, 5 }, { "void", 4, 60, 6 }, { "cold", 4, 50, 5 } } do add("mbeam " .. q[1], 0.8, function(x, z) mob(x, z, 4) say("mbeam", id, x, z, 0.3, q[2], q[3], q[4], 5, 30, q[1], Ctl.now()) end) end
			cam.step, cam.cols = 110, 3
		end
		local film = string.split(group, ":")
		if film[1] == "film" then
			G[film[2]]()
			local src
			for _, q in list do if q.name == film[3] then src = q end end
			list = {}
			for i = 1, 6 do table.insert(list, { name = `{film[3]} {string.format("%.2f", src.peak * i / 3.2)}`, peak = src.peak * i / 3.2, fn = src.fn }) end
			cam.cols = 3
		else G[group]() end
		if opt.only then
			local want = "," .. opt.only .. ","
			local keep = {}
			for _, q in list do if string.find(want, "," .. q.name .. ",", 1, true) then table.insert(keep, q) end end
			list = keep
			cam.cols = math.min(cam.cols, math.ceil(math.sqrt(#list * 1.4)))
		end
		Vfx.init()
		Vfx.slow()
		local top, shift = 0, tonumber(opt.t) or 0
		for i, q in list do
			q.x, q.z = ((i - 1) % cam.cols) * cam.step, ((i - 1) // cam.cols) * cam.step * 0.92
			q.peak += shift
			top = math.max(top, q.peak)
			bounds[1], bounds[2], bounds[3], bounds[4] = math.min(bounds[1], q.x), math.min(bounds[2], q.z), math.max(bounds[3], q.x), math.max(bounds[4], q.z)
			table.insert(labels, { pos = { q.x, 0, q.z + cam.step * 0.42 }, text = q.name, size = 14 })
		end
		at = V((bounds[1] + bounds[3]) / 2, 3, (bounds[2] + bounds[4]) / 2)
		local cfg = { cap = F.cap, lights = F.maxLights }
		F.cap, F.maxLights = 1e5, if opt.low then 2 else 60 -- все сразу: общий предел тут ни при чём
		F.mode = "shot"
		local t, dt = 0, 1 / 60
		while t < top + 0.3 do
			for _, q in list do
				if not q.on and t >= top + 0.25 - q.peak - 1e-6 then
					q.on = t
					q.move = q.fn(q.x, q.z)
				end
				if type(q.move) == "function" then q.move(t - q.on) end
			end
			if t >= top + 0.25 then break end
			Vfx.step(dt)
			task.wait(dt)
			t += dt
		end
		for _, w in M.warnings do print("ПРЕДУПРЕЖДЕНИЕ " .. string.sub(tostring(w), 1, 400)) end
		local parts = 0
		for _, d in Ctl.folder("Vfx"):GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then parts += 1 end end
		print(`эффектов {#F.live}, деталей {parts}, частиц по счёту {math.floor(F.load)}`)
		local w, d = bounds[3] - bounds[1] + cam.step * 6, bounds[4] - bounds[2] + cam.step * 6
		Kit.part(world, V(w, 1, d), CF(at.X, -0.5, at.Z), if opt.day then "7c8a5a" else "4c4a54", if opt.day then Enum.Material.Grass else Enum.Material.Slate)
		return workspace:FindFirstChild("Local")
	end)
	local cx, cz = (bounds[1] + bounds[3]) / 2, (bounds[2] + bounds[4]) / 2 + cam.step * 0.1
	local w = math.max(bounds[3] - bounds[1] + cam.step * 1.1, (bounds[4] - bounds[2] + cam.step) * 1.15)
	local fov = 36
	local dist = w * 0.5 / math.tan(math.rad(fov / 2)) / 1.32 * (tonumber(opt.zoom) and 1 / tonumber(opt.zoom) or 1)
	local light = if opt.day then { ambient = { sky = { 0.8, 0.85, 0.95 }, ground = { 0.5, 0.45, 0.4 }, k = 1.5 }, sun = { dir = { -0.4, -1, -0.5 }, color = { 1, 0.95, 0.88 }, k = 2.4 } } else { ambient = { sky = { 0.5, 0.52, 0.65 }, ground = { 0.35, 0.3, 0.3 }, k = 1.1 }, sun = { dir = { -0.4, -1, -0.5 }, color = { 0.8, 0.85, 1 }, k = 0.8 } }
	return root, { labels = labels, w = 1700, h = 1250, camera = { pos = { cx, dist * 0.8, cz + dist * 0.6 }, target = { cx, 1, cz }, fov = fov }, sky = { top = "#30364a", bottom = "#50586a" }, ambient = light.ambient, sun = light.sun, maxLights = 40, shadowExtent = 120, maxParticles = 60 }
end
