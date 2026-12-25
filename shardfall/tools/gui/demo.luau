--[[ Все кирпичики интерфейса (Comp, Slot, Toast) на живом клиенте: tools/gui.sh demo out.png [ш в] [lang=en]
Кроме главной картинки снимает out_confirm, out_amount, out_prompt, out_toast. ]]
return function(env)
	env.outfit()
	local Ctl = env.Ctl
	local Ui, Comp, Slot, Tip, Toast, Win = Ctl.Ui, Ctl.Comp, Ctl.Slot, Ctl.Tip, Ctl.Toast, Ctl.Win
	local U = Ui.U
	Win.def({ id = "zz", title = { en = "Components", ru = "Кирпичики" }, icon = "hero", w = 1300, h = 700, build = function(w)
		w:tabs({ { "a", "Первая", "bag" }, { "b", "Вторая" }, { "c", "Третья вкладка" } }, function() end, "b")
		local W = (w.size.X - 20) / 3
		local function col(i)
			local card = Comp.card(w.body, { s = U(0, W, 1, 0), p = U(0, (i - 1) * (W + 10), 0, 0), pad = 10 })
			return Comp.scroll(card, { gap = 7, pad = 0 })
		end
		local a = col(1)
		Comp.head(a, "Кнопки", { o = 1 })
		for i, k in { "gold", "slate", "red", "green", "blue", "ghost" } do
			local r = Ui.frame(a, { s = U(1, 0, 0, 34), list = "x", gap = 6, o = 1 + i })
			Comp.button(r, k, { kind = k, icon = "check", key = "Q", s = U(0, 140, 0, 34), o = 1 }, function() end)
			Comp.enable(Comp.button(r, "выключена", { kind = k, s = U(0, 120, 0, 34), o = 2 }, function() end), false)
			Comp.badge(Comp.iconButton(r, "sort", { n = 34, kind = k, o = 3 }, function() end), i)
		end
		Comp.divider(a, { o = 10 })
		local tg = Ui.frame(a, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 5, wrap = true, o = 11 })
		for i, c in { "fire", "cold", "8fe06a", "gold" } do Comp.tag(tg, "Метка " .. i, c, { o = i }) end
		Comp.tabs(a, { { 1, "Одна", "bag" }, { 2, "Две" }, { 3, "Три" } }, { o = 12 }, function() end).select(1, true)
		Comp.stat(a, "Показатель", "+125%", { o = 13 })
		Comp.stat(a, "Длинное название показателя, которое не влезает", "1 234 567", { o = 14, color = "good" })
		local well = Comp.well(a, { s = U(1, 0, 0, 40), o = 15 })
		Ui.text(well, "Углубление (well)", { p = U(0, 10, 0, 10) })
		Comp.empty(a, "bag", "Пусто: здесь пока ничего нет", { o = 16 })
		local b = col(2)
		Comp.head(b, "Ввод", { x = "l", o = 1 })
		Comp.slider(b, { o = 2, fmt = function(v) return math.floor(v * 100) .. "%" end }, function() end)
		Comp.toggle(b, true, { o = 3 }, function() end)
		Comp.toggle(b, false, { o = 4 }, function() end)
		Comp.pick(b, { { 1, "Один" }, { 2, "Два" } }, 2, { o = 5 })
		Comp.input(b, { hint = "Поиск", icon = "search", live = true, o = 6 }, function() end)
		Comp.number(b, { max = 20, o = 7 })
		Comp.head(b, "Полосы и цены", { o = 8 })
		Comp.bar(b, { c1 = "hp", text = "5/10", o = 9 }).set(0.5, "10/20")
		Comp.bar(b, { c1 = "d8b0ff", c2 = "8a5ad0", o = 10, s = U(1, 0, 0, 6) }).set(0.3)
		Comp.gold(b, 1234567, { o = 11 })
		Comp.cost(b, { gold = 100, bag = { orb_spark = 3, orb_chaos = 9000 } }, { o = 12 })
		Comp.rewards(b, { gold = 5, xp = 100, points = 1, bag = { ["ruby:3"] = 2 } }, { o = 13 })
		local st = Comp.stage(b, { s = U(1, 0, 0, 170), o = 14 })
		local model = Slot.icon(b, Ctl.State.char.equip.main, { s = U(0, 1, 0, 1), o = 99 })
		task.delay(0.3, function()
			local m = model:FindFirstChildOfClass("Model")
			if m then st.set(m:Clone(), { target = m:GetPivot().Position, pos = m:GetPivot().Position + Vector3.new(0, 1, -7), fov = 40 }) end
			model:Destroy()
		end)
		local c = col(3)
		Comp.head(c, "Ячейки", { o = 1 })
		Slot.grid(c, "inv", 1, 21, { size = 50, cols = 7, o = 2 })
		local row = Ui.frame(c, { s = U(1, 0, 0, 54), list = "x", gap = 6, o = 3 })
		for i, r in { "equip/main", "equip/off", "equip/helm", "equip/amulet" } do Slot.new(row, { ref = r, empty = "slot_main", o = i }) end
		local row2 = Ui.frame(c, { s = U(1, 0, 0, 54), list = "x", gap = 6, o = 4 })
		for i, r in { "ruby:3", "orb_spark", "rune:might:2", "sapphire:1" } do Slot.stack(row2, r, ({ 5, 1200, 0, 40 })[i], { o = i, on = i == 4 }) end
		Ui.text(c, "Заголовок", { font = "title", size = 20, color = "goldHi", o = 5 })
		Ui.text(c, "Обычный текст с переносом на несколько строк, чтобы было видно межстрочный интервал и поля карточки.", { wrap = true, o = 6 })
		Ui.text(c, "Мелкая подпись", { size = 11, color = "faint", o = 7 })
		local all = Ui.frame(c, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 4, wrap = true, o = 8 })
		for i, n in { "gold", "power", "bag", "hero", "skills", "tree", "map", "quests", "guild", "chat", "settings", "warn", "info", "lock", "check", "cross", "plus", "search", "sort", "filter" } do Comp.icon(all, n, { size = 24, color = "gold", o = i }) end
	end })
	Toast.show("Привет, это уведомление", { icon = "info" })
	Toast.show("Не хватает золота", { color = "bad" })
	Toast.big("Последний Очаг", "Открыта новая местность", { icon = "map" })
	Toast.loot(Ctl.State.item("inv/1"))
	Toast.loot("ruby:3", 2)
	Toast.gold(100)
	Toast.xp(5000)
	Toast.ask("p1", "Игрок зовёт в отряд", {}, function() end)
	env.run(1)
	env.shot("toast")
	Toast.unask("p1")
	env.run(9)
	Win.open("zz")
	env.run(0.8)
	for _, q in { { "confirm", function() return Comp.confirm("Точно разобрать?", "Вернуть вещь нельзя. Камни сохранятся.", { yes = "Разобрать", kind = "red" }, function() end) end }, { "amount", function() return Comp.amount("Сколько продать", "Сфера искр", 48, function() end) end }, { "prompt", function() return Comp.prompt("Название гильдии", "От 3 до 20 букв", { hint = "Название" }, function() end) end } } do
		local close = q[2]()
		env.run(0.5)
		env.shot(q[1])
		if close then close() end
		env.run(0.4)
	end
end, function(args)
	return { full = { class = "mage", lvl = 60, locale = if table.find(args, "lang=en") then "en-us" else "ru-ru" } }
end
