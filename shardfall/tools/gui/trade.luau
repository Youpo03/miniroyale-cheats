--[[ Обмен двух игроков. tools/gui.sh trade out.png [ш в] [ask=1 — только приглашение | ready=his|mine|both] [lang=en] ]]
return function(env)
	local c, T, o = env.c, env.T, env.opt
	env.outfit()
	local d = T.client("Аделаида", 777, "ranger", { lvl = 52, x = c.h.x + 6, z = c.h.z + 4 })
	d:run(function() d.Ctl.Net.call("Trade.ask", c.p.UserId) end)
	env.run(0.5)
	if o.ask then return end
	c:run(function() c.Ctl.Net.call("Trade.ask", 777) end)
	env.run(0.5)
	local function offer(q, n, gold, stacks)
		q:run(function()
			local k = 0
			for i = 1, 48 do
				local it = q.h.char.inv[tostring(i)]
				if it and not it.bd and not it.lk and k < n then
					k += 1
					q.Ctl.Net.call("Trade.item", "inv/" .. i)
				end
			end
			q.Ctl.Net.call("Trade.gold", gold)
			for id, x in stacks do q.Ctl.Net.call("Trade.stack", id, x) end
		end)
		env.run(1.6)
	end
	d:admin("gold 90000")
	for r = 2, 5 do d:admin("item " .. ({ "", "bow", "chest", "ring", "amulet" })[r] .. " 50 " .. r) end
	d:admin("bag ruby:5 4")
	d:admin("bag orb_chaos 12")
	env.run(0.5)
	offer(d, 4, 42500, { ["ruby:5"] = 3, orb_chaos = 10 })
	offer(c, 3, 0, { ["rune:might:2"] = 1 })
	if o.ready == "his" or o.ready == "both" then d:run(function() d.Ctl.Net.call("Trade.ready", true) end) end
	if o.ready == "mine" or o.ready == "both" then c:run(function() c.Ctl.Net.call("Trade.ready", true) end) end
	env.run(if o.wait then tonumber(o.wait) else 1)
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = "mage", lvl = 60, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
