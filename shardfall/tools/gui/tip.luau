--[[ Подсказки поверх пустого мира, живой клиент.
tools/gui.sh tip out.png [ш в] <вид> [что] [class= lvl= lang= r=редкость seed=]
  item [основа или вид: helm, staff …] · compare [вид] — новая вещь рядом с надетой · unique [id] · set [id/n]
  orb [материал] · gem [ruby:3] · rune [might:2] · skill [id] · text · all — все виды в ряд (лучше 1900 900) ]]
return function(env)
	env.outfit()
	local Ctl, o = env.Ctl, env.opt
	local Tip, State, Data = Ctl.Tip, Ctl.State, Ctl.Data
	local Items = env.req("Game/Items")
	local rng = env.req("Core/Rng").new(o.seed or "tip")
	local Fill = Tip.fill
	local n = 0
	local function box(w)
		n += 1
		return Tip.box(w, n)
	end
	local function make(q)
		q.il, q.id, q.class = State.char.lvl, "tip" .. n, State.char.class
		local it = Items.make(rng, q)
		for i in it.s or {} do if i > 1 then it.s[i] = Items.gemId(rng:pick(Data.list.gems).id, 3) end end
		return it
	end
	local function first(list, ok) for _, x in list do if ok(x) then return x.id end end return list[1].id end
	local lvl = State.char.lvl
	local K
	K = {
		item = function(id)
			local it = make({ base = if id and Data.bases[id] then id else nil, want = if id and Data.bases[id] then nil else id or "helm", r = tonumber(o.r) or 5, sockets = 3 })
			it.up = 7
			Fill.item(box(), it, { diff = true, detail = true })
		end,
		compare = function(id)
			local it = make({ want = id or "chest", r = tonumber(o.r) or 4, sockets = 2 })
			local to = Tip.slotFor(it)
			local old = to and State.char.equip[to]
			Fill.item(box(), it, { diff = true, to = to })
			if old then Fill.item(box(), old, { worn = true }) end
		end,
		unique = function(id) Fill.item(box(), make({ unique = id or first(Data.list.uniques, function(u) return (u.lvl or 1) <= lvl and u.power end) }), { diff = true, detail = true }) end,
		set = function(id) Fill.item(box(), make({ set = id or first(Data.list.sets, function(s) return s.lvl <= lvl end) .. "/1" }), { diff = true }) end,
		orb = function(id) Fill.stack(box(290), id or first(Data.list.materials, function(m) return m.kind == "orb" end)) end,
		gem = function(id) Fill.stack(box(290), id or "ruby:3") end,
		rune = function(id) Fill.stack(box(290), if id then (if string.sub(id, 1, 5) == "rune:" then id else "rune:" .. id) else Items.runeId(Data.list.runes[1].id, 2)) end,
		skill = function(id) Fill.skill(box(320), id or State.char.bar and State.char.bar["1"] or "fireball") end,
		text = function() Ctl.Ui.text(box(260), "Просто текст подсказки, который переносится на вторую строку", { size = 13, wrap = true }) end,
		all = function() for _, k in { "item", "unique", "set", "gem", "rune", "skill", "orb" } do if n < env.w // 260 then K[k]() end end end,
	}
	local kind, id = env.args[1] or "item", env.args[2]
	if id and string.find(id, "=") then id = nil end
	if not K[kind] then
		print("виды подсказок: item compare unique set orb gem rune skill text all")
		kind = "item"
	end
	local gui = env.screen("Anchor")
	Tip.show(gui, function() K[kind](id) end, Vector2.new(40, 20))
end, function(args)
	local o = {}
	for _, a in args do
		local k, v = string.match(a, "^([%w_]+)=(.*)$")
		if k then o[k] = v end
	end
	return { full = { class = o.class or "mage", lvl = tonumber(o.lvl) or 60, locale = if o.lang == "en" then "en-us" else "ru-ru" } }
end
