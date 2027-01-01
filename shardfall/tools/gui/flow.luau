--[[ Вход в игру: заставка, герои, создание, дары, гибель.
tools/gui.sh flow out.png [ш в] <title|chars|create|login|death> [lang=en] [n=3 героев] [class=mage] [where=checkpoint lives=2] ]]
return function(env)
	local T, M, c, Ctl, o = env.T, env.M, env.c, env.Ctl, env.opt
	local what = env.args[1] or "title"
	local Svc = T.Svc
	local n = tonumber(o.n) or 3
	T.wait(function() return Ctl.Flow.state == "title" end, 20)
	if n > 0 then
		T.srv(function()
			local P = Svc.Profile.of(c.p)
			local demo = { { "mage", "Эльдан", 42, "pyromancer", 31200 }, { "warrior", "Горрик", 17, nil, 9100 }, { "assassin", "Сильвен", 71, nil, 250000 }, { "ranger", "Яра", 3, nil, 700 }, { "paladin", "Тарвин", 28, nil, 800 }, { "blademaster", "Зорнис", 5, nil, 800 } }
			for i = 1, n do
				local d = demo[i]
				local ch = Svc.Session.newChar(P, d[2], d[1])
				ch.lvl, ch.played = d[3], d[5]
				local a = T.Data.ascByClass[d[1]]
				if d[3] >= 30 then ch.asc = a[1].id end
				local look = { weapon = nil }
				for _, sl in { "helm", "chest", "gloves", "boots", "cloak" } do
					local b = nil
					for _, q in T.Data.list.bases do if q.slot == sl and (q.lvl or 1) <= d[3] and q.lvl and (not b or q.lvl >= b.lvl) then b = q end end
					if b and d[3] > 10 then ch.equip[sl] = T.Items.make(Svc.Loot.rng, { base = b.id, il = d[3], r = 3, id = T.Util and T.Util.uid and T.Util.uid() or sl .. i }) end
				end
				P.data.chars[tostring(i)] = ch
			end
			P.data.cur = "1"
		end)
		c:run(function()
			Ctl.State.load()
		end)
	end
	if what == "login" or what == "death" then
		c:run(function() Ctl.Flow.play("1") end)
		T.wait(function() return Ctl.Flow.state == "play" end, 20)
		env.run(1)
		if what == "login" then
			if o.taken then T.srv(function() c.h = Svc.Hero.of[c.p] c.h.P:set("acc/login", { day = os.time() // 86400, n = tonumber(o.taken) }) end) end
			env.run(0.3)
			Ctl.Win.open("login")
		else
			Ctl.Win.closeAll()
			Ctl.Flow.dead = { killer = "crypt_knight", wait = 3, where = o.where or "waypoint", loss = if o.where then nil else 1234, lives = tonumber(o.lives), at = Ctl.now() + 1 }
			for id in T.Data.monsters do if not T.Data.monsters[Ctl.Flow.dead.killer] then Ctl.Flow.dead.killer = id end end
			Ctl.Win.open("death", Ctl.Flow.dead)
		end
		env.run(0.8)
		return
	end
	if what == "create" and o.class then Ctl.Win.defs.create.demo = o.class end
	c:run(function() Ctl.Win.closeAll() Ctl.Flow.go(what) end)
	env.run(1.2)
	if what == "create" and o.class then env.click(T.Loc.t(T.Data.classes[o.class].name)) env.run(0.6) end
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { hero = false, locale = if o.lang == "en" then "en-us" else "ru-ru" }, bg = "1c2440" }
end
