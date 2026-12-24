--!nocheck
-- Клиент целиком: запуск, вход героя, основа интерфейса и открытие всех окон без ошибок.
local T = require("./lib")
local M = T.M
T.start()
local Items, Rng = T.Items, T.req(T.RS.Shared.Core.Rng)
local c = T.client("Tester", 501, "mage", { lvl = 40 })
T.ok(M.game:GetService("Workspace"):GetAttribute("ClientReady") == true, "клиент загрузился")
T.ok(c.h ~= nil, "герой в мире")
for _ = 1, 14 do c:admin("item") end
c:admin("bag ruby:3 5")
c:admin("bag orb_spark 40")
c:admin("bag rune:might:2 3")
c:admin("gold 50000")
c:run(function()
	local Ctl = c.Ctl
	local Ui, Comp, Slot, Tip, Toast, Win, State = Ctl.Ui, Ctl.Comp, Ctl.Slot, Ctl.Tip, Ctl.Toast, Ctl.Win, Ctl.State
	T.ok(State.char.inv["1"] ~= nil, "предметы дошли до клиента")
	Win.def({ id = "zz", title = { en = "Test", ru = "Проверка" }, icon = "hero", build = function(w)
		local got
		w:tabs({ { "a", "Первая", "bag" }, { "b", "Вторая" } }, function(id) got = id end, "b")
		T.ok(got == "b", "вкладка по умолчанию")
		local col = Ui.frame(w.body, { s = Ui.U(0.5, 0, 1, 0), list = "y", gap = 8 })
		Comp.head(col, "Раздел")
		Slot.grid(col, "inv", 1, 48, { size = 44, cols = 8 })
		Slot.new(col, { ref = "equip/main", empty = "slot_main" })
		Slot.stack(col, "ruby:3", 5)
		Comp.cost(col, { gold = 100, bag = { orb_spark = 3, orb_chaos = 900 } })
		Comp.rewards(col, { gold = 5, xp = 100, points = 1, bag = { ["ruby:3"] = 2 } })
		for _, k in { "gold", "slate", "red", "green", "blue", "ghost" } do Comp.button(col, k, { kind = k, icon = "check", key = "Q" }, function() end) end
		Comp.slider(col, { fmt = function(v) return tostring(v) end }, function() end)
		Comp.toggle(col, true, nil, function() end)
		Comp.pick(col, { { 1, "Один" }, { 2, "Два" } }, 2)
		Comp.input(col, { hint = "Поиск", icon = "search", live = true }, function() end)
		Comp.number(col, { max = 20 })
		Comp.bar(col, { c1 = "hp", text = "5/10" }).set(0.5, "10/20")
		Comp.stage(col, { s = Ui.U(0, 100, 0, 100), turn = true })
		Comp.tag(col, "Метка", "fire")
		Comp.empty(col, "bag", "Пусто")
		w:on("char/inv", function() w.mem.n = (w.mem.n or 0) + 1 end)
	end })
	local w = Win.open("zz")
	T.ok(w and w.shown and Win.any(), "окно открылось")
	-- подсказки: все предметы, материалы, камни, руны, умения
	for i = 1, 14 do
		local it = State.item("inv/" .. i)
		if it then Tip.show(w.body, function() Tip.fill.item(Tip.box(), it, { diff = true, detail = true }) end) end
	end
	for id in Ctl.Data.materials do Tip.show(w.body, function() Tip.fill.stack(Tip.box(), id) end) end
	for id in Ctl.Data.gems do Tip.show(w.body, function() Tip.fill.stack(Tip.box(), id .. ":3") end) end
	for id in Ctl.Data.runes do Tip.show(w.body, function() Tip.fill.stack(Tip.box(), "rune:" .. id .. ":2") end) end
	for id in Ctl.Data.skills do Tip.show(w.body, function() Tip.fill.skill(Tip.box(), id) end) end
	for u in Ctl.Data.uniques do
		local item = Items.make(Rng.new("x"), { unique = u, il = 60, id = "x" .. u })
		Tip.show(w.body, function() Tip.fill.item(Tip.box(), item, { diff = true }) end)
	end
	Tip.hide()
	Toast.show("Привет", { icon = "info" })
	Toast.err("err_gold")
	Toast.big("Лес", "Подпись", { icon = "map" })
	Toast.loot(State.item("inv/1"))
	Toast.loot("ruby:3", 2)
	Toast.gold(100)
	Toast.gold(100)
	Toast.xp(5000)
	Toast.ask("p1", "Приглашение", {}, function() end)
	Comp.confirm("Вопрос", "Точно?", {}, function() end)
	Comp.amount("Сколько", "Текст", 20, function() end)
	Comp.prompt("Имя", nil, { hint = "имя" }, function() end)
	Slot.menu({ item = State.item("inv/1"), ref = "inv/1", frame = w.body, o = {} })
	Slot.closeMenu()
end)
T.run(1)
-- действия через ячейки
c:run(function()
	local St, Slot = c.Ctl.State, c.Ctl.Slot
	local from
	for i = 1, 14 do if St.item("inv/" .. i) then from = i break end end
	local it = St.item("inv/" .. from)
	Slot.move("inv/" .. from, "inv/40")
	T.ok(St.item("inv/40") == it, "перестановка видна сразу")
end)
T.run(0.6)
T.ok(c.h.char.inv["40"] ~= nil and c:run(function() return c.Ctl.State.item("inv/40") end) ~= nil, "перестановка дошла до сервера")
c:run(function() c.Ctl.Slot.salvage({ "inv/40" }, true) end)
T.run(0.6)
T.ok(c.h.char.inv["40"] == nil and c:run(function() return c.Ctl.State.item("inv/40") end) == nil, "предмет разобран")
-- смена языка и размера экрана пересобирает окно
c:run(function() c.Ctl.State.setSetting("lang", "en") end)
T.run(0.5)
T.ok(c:run(function() return c.Ctl.Win.isOpen("zz") end), "окно пережило смену языка")
M.setViewport(812, 375)
T.run(0.5)
T.ok(c:run(function() return c.Ctl.Ui.compact and c.Ctl.Win.isOpen("zz") end), "окно пережило смену экрана")
c:run(function() c.Ctl.Win.close("zz") end)
-- все окна
for id in c:run(function() return table.clone(c.Ctl.Win.defs) end) do
	if id ~= "zz" then
		for _, v in { { 1600, 900 }, { 812, 375 } } do
			M.setViewport(v[1], v[2])
			T.run(0.1)
			c:open(id)
			T.run(0.2)
			c:run(function() c.Ctl.Win.closeAll() end)
		end
	end
end
T.run(0.5)
T.finish("client")
