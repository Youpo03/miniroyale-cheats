--[[ Живой мир и подземелье под интерфейсом: табличка у жителя, загрузка уровня, дар святилища, волны проклятия, показ босса.
tools/gui.sh world out.png [ш в] [id=crypt] [seed=13] → кадры out_load, out_shrine, out_curse, out_boss и основной (житель) ]]
return function(env)
	local c, Ctl, o, T = env.c, env.Ctl, env.opt, env.T
	local D, Svc = Ctl.Dungeon, T.Svc
	local id = o.id or "crypt"
	T.srv(function()
		local create = Svc.Dungeon.create
		Svc.Dungeon.create = function(i, p, size)
			p.seed = tonumber(o.seed) or 13
			return create(i, p, size)
		end
	end)
	c:admin("god")
	local function to(x, z)
		local i = D.info
		T.srv(function() Svc.Hero.move(c.h, c.h.space, (i and i.ox or 0) + x, (i and i.oz or 0) + z) end)
	end
	local first = env.shot
	c:admin(`dungeon {id} 1`)
	env.run(0.07)
	env.shot("load")
	env.run(6)
	local function find(kind) for _, d in D.plan.objs do if d.t == kind then return d end end return nil end
	local s = find("shrine")
	if s then
		c:admin("kill")
		to(s.x, s.z + 5)
		env.run(1)
		Ctl.Interact.press(true)
		env.run(0.6)
		Ctl.Interact.press(false)
		env.shot("shrine")
		Ctl.Win.closeAll()
	end
	local q = find("cursed")
	if q then
		c:admin("kill")
		to(q.x, q.z + 6)
		env.run(1)
		Ctl.Interact.press(true)
		env.run(1.5)
		Ctl.Interact.press(false)
		env.run(1)
		env.shot("curse")
	end
	c:admin("win")
	env.run(1.1)
	env.shot("boss")
	env.run(8)
	T.srv(function() Svc.Dungeon.out(c.h, "left") end)
	env.run(3)
	-- житель с заданием
	local Quests = env.req("Game/Quests")
	local x, z = Quests.npcPos(o.npc or "borin")
	to(x + 2, z + 5)
	env.run(2.5)
end, { full = { class = "mage", lvl = 40 }, wait = 1 }
