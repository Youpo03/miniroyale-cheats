--[[ Окно «Древо»: узлы нажимаются прямо в небе. tools/gui.sh tree out.png [ш в] [class=mage] [lvl=60] [lang=en] [points=60] [done=2] [asc=stormcaller] [ascpts=4] [bag=1] [plain=1 — без EditableImage] [jewel=auto] [имя=значение → довод окна] go="шаг;шаг…"
Шаги: m_spell.6 — нажать узел · ?m_spell.6 — навести · !Apply — кнопка по имени, надписи или значку · =имя — снимок в out_имя.png · ~2 — подождать, сек ·
  @m_spell.6 — подлететь · #жизнь — вписать в поиск · -tab=asc — открыть окно заново с доводом ]]
local OWN = { class = 1, lvl = 1, lang = 1, points = 1, done = 1, asc = 1, ascpts = 1, bag = 1, plain = 1, go = 1, ["do"] = 1 }
return function(env)
	local o, M, L = env.opt, env.M, env.layout
	local P = env.c.h.P
	if o.plain then M.noEditable = true end
	if o.bag then env.outfit() end
	P:set("char/passivePts", tonumber(o.points) or 60)
	if o.done then P:set("char/ascDone", tonumber(o.done)) end
	if o.asc then P:set("char/asc", o.asc) end
	if o.ascpts then P:set("char/ascPts", tonumber(o.ascpts)) end
	for cmd in string.gmatch(o["do"] or "", "[^;]+") do env.c:admin(cmd) end
	local arg
	for k, v in o do
		if not OWN[k] then
			arg = arg or {}
			arg[k] = if v == "true" then true else tonumber(v) or v
		end
	end
	env.run(16) -- поздравления с уровнем уходят
	local cover = env.gui:FindFirstChild("Loading") -- заставка входа
	if cover then cover:Destroy() end
	if arg and arg.jewel == "auto" then for i, it in env.Ctl.State.char.inv do if string.find(it.b, "^jewel_") then arg.jewel = "inv/" .. i end end end
	env.open("tree", arg)
	env.run(2.5)
	local function over(id)
		local f = env.find(id)
		if not f then return end
		local p, s = f.AbsolutePosition, f.AbsoluteSize
		M.mouse(p.X + s.X / 2, p.Y + L.topbar + s.Y / 2)
		M.run(0.1, 1 / 30)
	end
	for q in string.gmatch(o.go or "", "[^;]+") do
		local k, v = string.sub(q, 1, 1), string.sub(q, 2)
		if k == "?" then over(v)
		elseif k == "!" then env.click(v)
		elseif k == "=" then env.shot(v)
		elseif k == "~" then env.run(tonumber(v))
		elseif k == "-" then
			local a, b = string.match(v, "(%w+)=(.*)")
			env.open("tree", { [a] = b })
			env.run(1)
		elseif k == "#" then
			M.type(env.find(function(x) return x.ClassName == "TextBox" end), v, false)
			env.run(0.4)
		else
			over(q)
			M.mouse(env.ctx, "MouseButton1", true)
			M.run(0.07, 1 / 30)
			M.mouse(env.ctx, "MouseButton1", false)
			M.run(0.4, 1 / 30)
		end
	end
	env.run(0.4)
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = o.class or "mage", lvl = tonumber(o.lvl) or 60, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
