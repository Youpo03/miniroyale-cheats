--[[ Окна для компании: tools/gui.sh group out.png [ш в] <guild|party|dungeon|result|ask> [tab=Участники] [lang=en] — с соседями, гильдией и итогом похода. ]]
return function(env)
	local c, T, o, what = env.c, env.T, env.opt, env.args[1] or "guild"
	env.outfit()
	c:admin("gold 90000")
	local names = { { "Аделаида", "ranger", 52 }, { "Тихон", "warrior", 58 }, { "Kestrel", "assassin", 47 } }
	local mates = {}
	for i, q in names do table.insert(mates, T.client(q[1], 800 + i, q[2], { lvl = q[3], x = c.h.x + 5 * i, z = c.h.z + 6 })) end
	env.run(1)
	for _, m in mates do
		c:run(function() c.Ctl.Net.call("Party.invite", m.p.UserId) end)
		env.run(1.2)
		m:run(function() m.Ctl.Net.call("Party.join", 1) end)
		env.run(0.4)
	end
	if what == "guild" and not o.none then
		local x, z = T.Quests.npcPos("kaelen")
		T.srv(function() T.Svc.Hero.move(c.h, c.h.space, x, z + 6) end)
		env.run(1)
		c:run(function() print(c.Ctl.Net.call("Guild.create", "Хранители огня", "ОГН", 5, 4, "Вместе теплее")) end)
		env.run(1)
		for _, m in mates do
			c:run(function() c.Ctl.Net.call("Guild.invite", m.p.UserId) end)
			env.run(1.2)
			m:run(function() m.Ctl.Net.call("Guild.join", c.Ctl.State.guild.id) end)
			env.run(0.8)
		end
	end
	local p = env.gui:FindFirstChild("Toasts")
	if what == "result" or what == "ask" then
		if what == "ask" then
			T.srv(function()
				local L = T.req(T.RS.Shared.Game.Layout)
				for _, q in T.Data.list.places do
					if q.dungeon == "burrows" then
						local x, z = L.spot(q.id, "gate")
						T.Svc.Hero.move(c.h, c.h.space, (x or q.x) + 2, (z or q.z) + 3)
					end
				end
			end)
			env.run(1.5)
			c:run(function() print(c.Ctl.Net.call("Dungeon.start", "burrows", 1)) end)
			env.run(1)
		else
			c:admin("dungeon burrows")
			env.run(1)
			for _, m in mates do m:run(function() m.Ctl.Net.call("Dungeon.answer", c.p.UserId, true) end) end
			env.run(6)
			c:admin("win")
			env.run(6)
		end
	else
		c:open(what, if what == "dungeon" then { id = o.id or "burrows" } else nil)
		env.run(0.5)
		if o.tab then c:click(o.tab, what) end
		env.run(0.5)
	end
	if p then p.Enabled = false end
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = "mage", lvl = 60, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
