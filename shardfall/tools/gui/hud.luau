--[[ Экран боя с придуманным боем: босс, цель, отряд, эффекты, события. tools/gui.sh hud out.png [ш в] [lang=en] [class=…] [lvl=…] [boss=1] [party=1] [dungeon=1] [calm=1] ]]
return function(env)
	local o, Ctl = env.opt, env.Ctl
	if not o.empty then env.outfit() end
	local now = Ctl.now()
	local sheet = Ctl.State.sheet()
	if not o.calm then
		local H = Ctl.Hero
		if not H or not H.buffs then
			H = { buffs = {}, root = env.player.Character and env.player.Character:FindFirstChild("HumanoidRootPart") }
			Ctl.Hero = H
		end
		H.maxHp, H.hp, H.maxMp, H.mp = sheet.life, sheet.life * (tonumber(o.hp) or 0.63), sheet.mana, sheet.mana * 0.55
		H.maxBarrier, H.barrier, H.reserve = sheet.life * 0.3, sheet.life * 0.18, 0.3
		H.buffs = { sk_aura_might = { t = now + 1e6, n = 1, v = 1 }, frenzy = { t = now + 6, n = 5, v = 0, t0 = 8 }, elixir_xp = { t = now + 1500, n = 1, v = 0, t0 = 1800 }, chill = { t = now + 2, n = 1, v = 0, t0 = 3 }, fortify = { t = now + 4, n = 1, v = 0, t0 = 5 } }
		local cds = { [0] = { 0, 0 }, { 0, 0 }, { 2.4, 6 }, { 0, 0, "mana" }, { 7.2, 9 }, { 0, 0, nil, true }, { 31, 70 } }
		Ctl.Skill = Ctl.Skill or {}
		Ctl.Skill.state = function(i)
			local id = Ctl.State.barSkill(i)
			local c = cds[i]
			return { id = id, sk = id and Ctl.Data.skills[id], left = c[1], total = c[2], ok = not c[3], why = c[3], on = c[4] }
		end
		Ctl.Skill.cd = function() return 0.6, 1.4 end
		Ctl.Skill.flaskState = function(i)
			local q = Ctl.State.char.flasks[tostring(i)]
			return q and { id = q.id, ch = q.ch, max = 3, left = i == 1 and 2 or 0, total = 4 }
		end
	end
	local function set(name, t) if Ctl[name] == nil then Ctl[name] = {} end for k, v in t do Ctl[name][k] = v end end
	local root = Ctl.Hero and Ctl.Hero.root
	local x, z = root and root.Position.X or 0, root and root.Position.Z or 0
	if o.boss then set("Entities", { list = { [1] = { id = 1, def = Ctl.Data.monsters[o.boss == "1" and "boss_sekhar" or o.boss], lvl = 30, hp = 0.58, x = x, z = z, team = 2, boss = true } } })
	elseif not o.calm then
		local e = { id = 2, def = Ctl.Data.monsters.goblin_brute or Ctl.Data.monsters.goblin_grunt or Ctl.Data.list.monsters[3], lvl = 24, hp = 0.72, x = x, z = z, team = 2, elite = true, traits = { "swift", "vampiric", "molten" } }
		set("Entities", { list = {} })
		set("Input", { aim = function() return x, z, e end })
	end
	if o.dungeon then set("Dungeon", { info = { id = "sun_tomb", diff = 2, tier = 0, lvl = 38, lives = 4, limit = 600, t0 = now - 200 }, time = function() return 214 end }) if not Ctl.Data.dungeons.sun_tomb then Ctl.Dungeon.info.id = Ctl.Data.list.dungeons[4].id end end
	if o.party then
		Ctl.State.party = { id = 1, leader = 7, members = { { Ctl.uid, "Tester", "Tester", "mage", 60 }, { 7, "Anna", "Морвейн", "paladin", 58 }, { 8, "Bob", "Торвальд", "warrior", 61 }, { 9, "Kate", "Лиса", "ranger", 59 } } }
		Ctl.State.touch("party")
	end
	if o.events then
		Ctl.Net.on("Event", function() end)
	end
	Ctl.Hud.rebuild()
	env.run(0.4)
	if o.note then Ctl.Hud.deny(3, "mana") env.run(0.15) end
	if o.feed then
		local M = env.M
		local Net = M.exec(M.server, function() return M.require(M.server, M.game:GetService("ReplicatedStorage").Shared.Core.Net) end)
		local function net(...) local a = { ... } M.exec(M.server, function() Net.fire(env.player, table.unpack(a)) end) end
		local w = o.feed
		if w == "level" then Ctl.emit("level", 1, Ctl.uid, tonumber(o.at) or 30)
		elseif w == "res" then net("Resonance", { "pyre" })
		else
			net("SkillUp", "fireball", 4)
			net("Learned", { "meteor" })
			net("Studied", "wolf")
			net("News", { k = "found", name = "Kate", uid = 9, b = "sword_5", r = 5, il = 40 })
		end
		env.run(0.7)
	end
	if o.click then for t in string.gmatch(o.click, "[^;]+") do env.click(t) end end
	if o.hover then env.hover(o.hover) end
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = o.class or "mage", lvl = tonumber(o.lvl) or 60, locale = if o.lang == "en" then "en-us" else "ru-ru" }, bg = "3a4a3a" }
end
