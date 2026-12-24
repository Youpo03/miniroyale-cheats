-- Кирпичики интерфейса в одном окне (Comp, Slot, Tip, Toast) на живом клиенте: tools/gui.sh kit out.png [ш в]
return function(env)
	local c, Ctl = env.c, env.Ctl
	for _ = 1, 10 do c:admin("item") end
	c:admin("bag ruby:3 5")
	c:admin("bag orb_spark 40")
	c:admin("gold 50000")
	local Ui, Comp, Slot, Tip, Toast, Win = Ctl.Ui, Ctl.Comp, Ctl.Slot, Ctl.Tip, Ctl.Toast, Ctl.Win
	Win.def({ id = "zz", title = { en = "Components", ru = "Кирпичики" }, icon = "hero", build = function(w)
		w:tabs({ { "a", "Первая", "bag" }, { "b", "Вторая" }, { "c", "Третья вкладка" } }, function() end, "b")
		local col = Ui.frame(w.body, { s = Ui.U(0.5, -8, 1, 0), list = "y", gap = 8 })
		Comp.head(col, "Раздел")
		Slot.grid(col, "inv", 1, 24, { size = 44, cols = 8 })
		local row = Ui.frame(col, { s = Ui.U(1, 0, 0, 48), list = "x", gap = 8 })
		Slot.new(row, { ref = "equip/main", empty = "slot_main" })
		Slot.stack(row, "ruby:3", 5)
		Comp.cost(row, { gold = 100, bag = { orb_spark = 3, orb_chaos = 900 } })
		Comp.rewards(col, { gold = 5, xp = 100, points = 1, bag = { ["ruby:3"] = 2 } })
		local col2 = Ui.frame(w.body, { s = Ui.U(0.5, -8, 1, 0), p = Ui.U(0.5, 8, 0, 0), list = "y", gap = 8 })
		for _, k in { "gold", "slate", "red", "green", "blue", "ghost" } do Comp.button(col2, k, { kind = k, icon = "check", key = "Q" }, function() end) end
		Comp.slider(col2, { fmt = function(v) return tostring(v) end }, function() end)
		Comp.toggle(col2, true, nil, function() end)
		Comp.pick(col2, { { 1, "Один" }, { 2, "Два" } }, 2)
		Comp.input(col2, { hint = "Поиск", icon = "search", live = true }, function() end)
		Comp.number(col2, { max = 20 })
		Comp.bar(col2, { c1 = "hp", text = "5/10" }).set(0.5, "10/20")
		Comp.tag(col2, "Метка", "fire")
		Comp.empty(col2, "bag", "Пусто")
	end })
	Win.open("zz")
	Toast.show("Привет, это уведомление", { icon = "info" })
	Toast.gold(100)
end, { full = { class = "mage", lvl = 30 } }
