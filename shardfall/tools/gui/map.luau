--[[ Карта. tools/gui.sh map out.png [ш в] [mini=1 | place=mine | x= z= | travel=1 | dg=crypt] [found=все|n] [lang=en] ]]
return function(env)
	local c, Ctl, o, T = env.c, env.Ctl, env.opt, env.T
	T.srv(function()
		local i = 0
		for _, p in T.Data.list.places do
			i += 1
			if i % 5 ~= 0 then
				c.h.P:set("char/world/places/" .. p.id, true)
				if p.wp then c.h.P:set("char/world/waypoints/" .. p.id, true) end
			end
		end
	end)
	T.wait(function() return Ctl.Map.ready end, 30)
	if o.dg then
		c:admin("god")
		c:admin(`dungeon {o.dg} 1`)
		T.wait(function() return Ctl.Dungeon.info and Ctl.Dungeon.info.state == "run" and Ctl.Dungeon.plan end, 20)
		env.run(2)
		-- пройтись по первым комнатам
		for k = 1, tonumber(o.rooms) or 5 do
			local r = Ctl.Dungeon.plan.rooms[k]
			T.srv(function() T.Svc.Hero.move(c.h, c.h.space, Ctl.Dungeon.info.ox + r.x, Ctl.Dungeon.info.oz + r.z) end)
			env.run(0.7)
		end
		for _, m in { "Cine" } do local g = env.gui:FindFirstChild(m) if g then g:Destroy() end end
	else c:admin("rift") env.run(1) end
	if o.mini then return end
	env.open("map", { place = o.place, x = tonumber(o.x), z = tonumber(o.z), travel = o.travel and true or nil })
	env.run(0.6)
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = "mage", lvl = 24, locale = if o.lang == "en" then "en-us" else "ru-ru", x = tonumber(o.hx), z = tonumber(o.hz) } }
end
