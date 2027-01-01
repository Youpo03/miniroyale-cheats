-- Лавки и обмен: товар, покупка, продажа, выкуп, удача; две стороны обмена, подмена предложения, отмена.
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local c = T.client("Путник", 9401, "warrior", { lvl = 30 })
local Ctl, h = c.Ctl, c.h
local State, Win = Ctl.State, Ctl.Win
c:admin("gold 500000")
T.run(0.5)
local function go(npc)
	local x, z = T.Quests.npcPos(npc)
	T.srv(function() Svc.Hero.move(h, h.space, x, z + 7) end)
	T.wait(function() local P = Ctl.Hero.pos() return P and (P.X - x) ^ 2 + (P.Z - z) ^ 2 < 20 ^ 2 end, 8)
end
local function inv(): number
	local n = 0
	for _ in State.char.inv do n += 1 end
	return n
end
-- каждая лавка открывается у своего хозяина
for _, d in Data.list.shops do
	local who
	for _, n in Data.list.npcs do if n.shop == d.id then who = n end end
	T.ok(who ~= nil, "у лавки есть хозяин", d.id)
	if not who then continue end
	T.ok(table.find(who.services, "shop") or table.find(who.services, "market"), "хозяин предлагает товар", d.id)
	go(who.id)
	local w = c:open("shop", { id = d.id, npc = who.id })
	T.ok(w ~= nil and T.wait(function() return c:sees("Всегда в продаже", "shop") end, 4), "товар выложен", d.id)
	for _, t in { "back", "luck", "buy" } do
		if t ~= "luck" or d.gamble then c:run(function() w.tb.select(t) end) T.run(0.1) end
	end
	c:run(function() Win.closeAll() end)
end
-- покупка у кузнеца
go("borin")
local w = c:open("shop", { id = "smith", npc = "borin" })
T.wait(function() return c:sees("Всегда в продаже", "shop") end, 4)
local g0, s0 = State.gold(), State.have("scrap")
T.ok(c:click("Лом", "shop") and c:click("Купить одну штуку"), "стопка покупается")
T.run(0.6)
T.ok(State.have("scrap") == s0 + 1 and State.gold() == g0 - 8, "лом куплен, золото списано", `{State.have("scrap") - s0} {g0 - State.gold()}`)
local n0 = inv()
-- первая вещь витрины: щелчок по карточке
local card
for _, d in w.frame:GetDescendants() do if d:IsA("TextLabel") and string.find(d.Text, "ур. ") and not card then card = d:FindFirstAncestorWhichIsA("GuiButton") end end
T.ok(card ~= nil, "вещь на витрине")
c:click(card)
T.run(0.2)
T.ok(c:click("Купить за"), "предложено купить")
T.run(0.6)
T.ok(inv() == n0 + 1, "вещь в рюкзаке", inv() - n0)
T.ok(c:sees("Куплено", "shop"), "на витрине отмечено")
-- продажа
c:admin("item sword 20 1") c:admin("item axe 20 1") c:admin("item ring 20 2")
T.run(0.5)
local g1, n1 = State.gold(), inv()
T.ok(c:click("Продать", "shop"), "кнопка продажи отвечает и без выбора")
T.run(0.3)
T.ok(State.gold() == g1, "без выбора ничего не продано")
T.ok(c:click("Обычный", "shop"), "отметить все обычные")
T.run(0.2)
T.ok(c:click("Продать", "shop"), "продать отмеченное")
T.run(0.8)
T.ok(inv() < n1 and State.gold() > g1, "вещи проданы", `{n1 - inv()} за {State.gold() - g1}`)
local sold = n1 - inv()
c:run(function() w.tb.select("back") end)
T.run(0.2)
local card2
for _, d in w.frame:GetDescendants() do if d.Name == "Slot" and not card2 and d:FindFirstAncestorWhichIsA("ScrollingFrame") then card2 = d:FindFirstAncestorWhichIsA("GuiButton") end end
c:click(card2)
T.run(0.2)
T.ok(c:click("Выкупить за"), "вещь можно выкупить")
T.run(0.6)
T.ok(inv() == n1 - sold + 1, "выкупленное вернулось")
c:run(function() Win.closeAll() end)
-- удача
go("zafira")
w = c:open("shop", { id = "market", npc = "zafira" })
T.wait(function() return c:sees("Всегда в продаже", "shop") end, 4)
c:run(function() w.tb.select("luck") end)
T.run(0.2)
local n2 = inv()
T.ok(c:click("Одноручный меч", "shop"), "купить кота в мешке")
T.run(0.6)
T.ok(inv() == n2 + 1 and c:sees("Из мешка появилось", "shop"), "вещь показана", `{inv() - n2} {c:sees("Из мешка появилось", "shop")} {State.gold()}`)
c:run(function() Win.closeAll() end)

-- обмен
local d = T.client("Сосед", 9402, "mage", { lvl = 30, x = h.x + 6, z = h.z + 4 })
d:admin("gold 1000")
d:admin("bag ruby:3 5")
d:admin("item amulet 25 3")
T.run(0.5)
local function near()
	T.srv(function() Svc.Hero.move(d.h, h.space, h.x + 5, h.z + 3) end)
	T.run(1)
end
near()
local function invite()
	c:run(function() Ctl.Social.trade(9402) end)
	T.run(0.5)
	return d:click("Обмен")
end
T.ok(invite(), "сосед получил приглашение и согласился")
T.ok(T.wait(function() return Win.isOpen("trade") and d.Ctl.Win.isOpen("trade") end, 5), "окно обмена у обоих")
local function slotOf(q)
	for i = 1, 48 do local it = q.Ctl.State.char.inv[tostring(i)] if it and not it.bd and not it.lk then return "inv/" .. i, it end end
	return nil
end
local ref, item = slotOf(d)
T.ok(ref ~= nil, "у соседа есть что менять")
d:run(function() d.Ctl.Net.call("Trade.item", ref) end)
d:run(function() d.Ctl.Net.call("Trade.stack", "ruby:3", 2) end)
d:run(function() d.Ctl.Net.call("Trade.gold", 700) end)
T.run(0.6)
T.ok(c:sees("700", "trade"), "видно чужое золото")
T.ok(c:click("Готов", "trade"), "я готов")
T.run(0.5)
T.ok(c:sees("Ждём", "trade"), "ждём соседа")
d:run(function() d.Ctl.Net.call("Trade.gold", 10) end)
T.run(0.5)
T.ok(c:sees("Предложение изменилось", "trade"), "подмена замечена")
d:run(function() d.Ctl.Net.call("Trade.gold", 700) end)
T.run(0.5)
c:click("Готов", "trade")
T.run(0.4)
d:click("Готов", "trade")
T.run(0.5)
T.ok(c:sees("Проверь всё", "trade") and not c:click("Обменяться", "trade"), "выдержка перед обменом")
T.run(3.2)
local gold, gems = State.gold(), State.have("ruby:3")
T.ok(c:click("Обменяться", "trade"), "согласие")
T.run(0.5)
T.ok(d:click("Обменяться", "trade"), "согласие соседа")
T.ok(T.wait(function() return not Win.isOpen("trade") and not d.Ctl.Win.isOpen("trade") end, 5), "окна закрылись")
T.run(0.5)
T.ok(State.gold() == gold + 700 and State.have("ruby:3") == gems + 2, "золото и камни перешли", `{State.gold() - gold} {State.have("ruby:3") - gems}`)
local got = false
for _, it in State.char.inv do if it.id == item.id then got = true end end
T.ok(got, "вещь перешла")
-- закрытое окно отменяет обмен
near()
T.ok(invite(), "второе приглашение")
T.ok(T.wait(function() return Win.isOpen("trade") and d.Ctl.Win.isOpen("trade") end, 5), "второй обмен начался")
c:run(function() Win.close("trade") end)
T.ok(T.wait(function() return not d.Ctl.Win.isOpen("trade") end, 4), "у соседа обмен закрылся")
T.ok(not Svc.Trade.busy(c.p), "сервер забыл обмен")
T.finish("лавки и обмен")
