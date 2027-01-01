--[[ Окно настоящего клиента. Герой с полным набором вещей, самоцветов, рун и материалов.
tools/gui.sh win out.png [ш в] <окно|-> [имя=значение …]
  class=mage · lvl=60 · lang=en · empty=1 — герой без вещей · do="wp;points 5" — команды админа через ;
  hover=inv/2 | equip/main | "Надпись" — навести мышь (подсказка) · menu=inv/2 — нажать на ячейку · click="Надпись", Имя элемента или значок (filter) — нажать кнопку; несколько — через ;
  wait=20 — подождать перед окном · toasts=1 — не прятать сообщения
остальное уходит окну: win bag tab=stats pack=gems → Win.open("bag", {tab = "stats", pack = "gems"}) ]]
local OWN = { class = 1, lvl = 1, lang = 1, empty = 1, ["do"] = 1, hover = 1, menu = 1, click = 1, at = 1, wait = 1, toasts = 1 }
return function(env)
	local o, id = env.opt, env.args[1] or "-"
	if not o.empty then env.outfit() end
	env.run(4.5) -- пусть уйдут надписи об уровне
	for cmd in string.gmatch(o["do"] or "", "[^;]+") do env.c:admin(cmd) end
	if o.at then
		-- встать рядом с жителем
		local x, z = env.T.Quests.npcPos(o.at)
		env.T.srv(function() env.T.Svc.Hero.move(env.c.h, env.c.h.space, x, z + 9) end)
		env.run(1)
	end
	if o.wait then env.run(tonumber(o.wait)) end
	local arg
	for k, v in o do
		if not OWN[k] then
			arg = arg or {}
			arg[k] = if v == "true" then true else tonumber(v) or v
		end
	end
	if id ~= "-" then env.open(id, arg) end
	if o.click then for t in string.gmatch(o.click, "[^;]+") do env.click(t) end end
	local function at(q) return if string.match(q, "^%l+/%w+$") then env.slot(q) else q end
	if o.menu then
		local f = at(o.menu)
		if f then env.click(f) end
	end
	if o.hover then
		local f = at(o.hover)
		if f then env.hover(f) end
	end
	local ts = env.gui:FindFirstChild("Toasts")
	if ts and id ~= "-" and not o.toasts then ts.Enabled = false end
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = o.class or "mage", lvl = tonumber(o.lvl) or 60, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
