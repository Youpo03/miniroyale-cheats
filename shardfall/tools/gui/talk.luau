--[[ Окна разговора, журнала и настроек с заданиями в нужном состоянии.
tools/gui.sh talk out.png [ш в] <dialog|quests|settings> [имя=значение …]
  npc=borin — герой встанет рядом · give=id,id — взять задания · done=id,id — выполненные · lang=en · lvl=30 · daily=1 — одно поручение готово
  click="Имя;…" — нажать · остальное уходит окну ]]
local OWN = { lvl = 1, lang = 1, give = 1, done = 1, click = 1, daily = 1, npcpos = 1 }
return function(env)
	local o, id, T = env.opt, env.args[1] or "dialog", env.T
	local h = env.c.h
	local npc = o.npc
	T.srv(function()
		local Quests = T.req(T.RS.Shared.Game.Quests)
		for q in string.gmatch(o.done or "", "[^,]+") do h.P:set("char/quests/done/" .. q, true) end
		for q in string.gmatch(o.give or "", "[^,]+") do T.Svc.Quest.give(h, q) end
		if npc then
			local x, z = Quests.npcPos(npc)
			T.Svc.Hero.move(h, h.space, x + 6, z + 6)
		end
		if o.daily then
			local d = h.char.quests.daily
			d.list[1].p = d.list[1].n
			d.list[2].p = d.list[2].n // 2
			h.P:touch("char/quests/daily", d)
		end
	end)
	env.run(0.6)
	-- загрузочный экран входа здесь не нужен
	for _, g in env.gui:GetChildren() do if g:IsA("ScreenGui") and (g.DisplayOrder >= 90 or string.find(g.Name, "Load") or string.find(g.Name, "First")) then g.Enabled = false end end
	local arg = { instant = true }
	for k, v in o do
		if not OWN[k] then arg[k] = if v == "true" then true else tonumber(v) or v end
	end
	env.open(id, arg)
	env.run(0.4)
	for t in string.gmatch(o.click or "", "[^;]+") do
		env.click(t)
		env.run(0.5)
	end
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { wait = 3, full = { class = "mage", lvl = tonumber(o.lvl) or 20, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
