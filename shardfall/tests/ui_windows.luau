-- Разговоры со всеми жителями, журнал заданий, сундук, настройки.
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local c = T.client("Путник", 9801, "warrior", { lvl = 12 })
local Ctl, h = c.Ctl, c.h
local State, Win = Ctl.State, Ctl.Win
c:admin("gold 200000")
c:admin("god")
T.run(0.5)
local function go(npc)
	local x, z = T.Quests.npcPos(npc)
	T.srv(function() Svc.Hero.move(h, h.space, x, z + 7) end)
	T.wait(function() local P = Ctl.Hero.pos() return P and (P.X - x) ^ 2 + (P.Z - z) ^ 2 < 14 ^ 2 end, 8)
	T.run(0.3)
end
-- первое задание: подойти к Борину, нажать клавишу действия, сдать
go("borin")
T.ok(T.wait(function() return Ctl.Interact.cur ~= nil end, 4), "у Борина есть табличка")
c:run(function() Ctl.Interact.press(true) Ctl.Interact.press(false) end)
T.run(0.6)
T.ok(Win.isOpen("dialog"), "разговор открыт клавишей")
local first = T.Quests.current(State.char)
T.ok(first ~= nil, "сюжет начат")
local id0 = first.id
T.ok(c:click("q_" .. id0, "dialog") or c:click(first.name.ru, "dialog"), "задание в списке")
T.run(0.3)
T.ok(c:click("Сдать задание", "dialog"), "сдать задание")
T.run(0.8)
T.ok(State.char.quests.done[id0] ~= nil, "задание сдано", id0)
T.ok(c:sees("Задание выполнено", "dialog"), "награда показана")
c:click("Дальше", "dialog")
T.run(0.4)
-- все жители: каждая тема и каждая услуга
for _, npc in Data.list.npcs do
	go(npc.id)
	c:run(function() Win.closeAll() end)
	local w = c:open("dialog", { npc = npc.id })
	T.run(0.2)
	T.ok(w and w.shown, "разговор открывается", npc.id)
	for i in npc.topics or {} do
		if c:click("topic" .. i, "dialog") then
			T.run(0.1)
			T.ok(c:click("back", "dialog") or c:click("Назад", "dialog"), "назад из темы", npc.id .. i)
		end
	end
	for _, s in npc.services do
		c:run(function() Win.closeAll() end)
		c:open("dialog", { npc = npc.id })
		T.run(0.1)
		T.ok(c:click("svc_" .. s, "dialog"), "услуга есть", `{npc.id}: {s}`)
		T.run(0.5)
		T.ok(Win.any(), "услуга открывает окно", `{npc.id}: {s}`)
	end
end
c:run(function() Win.closeAll() end)
-- журнал
local w = c:open("quests")
T.run(0.3)
for _, t in { "Побочные", "Поручения", "Сюжет" } do T.ok(c:click(t, "quests"), "вкладка журнала", t) T.run(0.2) end
T.ok(c:click("На карте", "quests"), "цель на карте")
T.run(0.5)
T.ok(Win.isOpen("map"), "карта открылась")
c:run(function() Win.closeAll() end)
-- взять и бросить побочное задание
local side
for _, q in Data.list.quests do if q.kind ~= "story" and not side and T.Quests.canTake(State.char, q) then side = q end end
T.ok(side ~= nil, "есть побочное задание")
if side then
	go(side.giver)
	c:open("dialog", { npc = side.giver })
	T.run(0.2)
	T.ok(c:click("q_" .. side.id, "dialog") or c:click(side.name.ru, "dialog"), "побочное в разговоре", side.id)
	T.run(0.2)
	T.ok(c:click("Берусь", "dialog"), "взять")
	T.run(0.7)
	T.ok(State.char.quests.active[side.id] ~= nil, "задание взято")
	c:run(function() Win.closeAll() end)
	c:open("quests", { id = side.id })
	T.run(0.3)
	T.ok(c:click("Бросить", "quests"), "бросить: вопрос")
	T.run(0.2)
	c:click("Бросить")
	T.run(0.7)
	T.ok(State.char.quests.active[side.id] == nil, "задание брошено")
end
c:run(function() Win.closeAll() end)
-- сундук
go("griznak")
c:admin("item sword 10 2") c:admin("item ring 10 3") c:admin("item helm 10 1")
T.run(0.4)
w = c:open("stash", { npc = "griznak" })
T.run(0.3)
local function count(t) local n = 0 for _ in t do n += 1 end return n end
local n0 = count(State.char.inv)
c:run(function()
	local ref
	for i = 1, 48 do if State.char.inv[tostring(i)] then ref = "inv/" .. i break end end
	Ctl.Net.call("Stash.quick", ref, 1)
end)
T.run(0.5)
T.ok(count(State.char.inv) == n0 - 1 and count(State.acc.stash["1"]) == 1, "вещь в сундуке")
T.ok(c:click("Сложить всё", "stash"), "сложить всё")
T.run(6)
T.ok(count(State.char.inv) == 0, "рюкзак пуст", count(State.char.inv))
local tabs = State.acc.stashTabs
T.ok(c:click("Новая", "stash"), "новая вкладка")
T.run(0.5)
for _, t in { "Купить", "Да" } do if State.acc.stashTabs == tabs then c:click(t) T.run(0.5) end end
T.ok(State.acc.stashTabs == tabs + 1, "вкладка куплена", State.acc.stashTabs)
T.ok(c:click("Потерянное", "stash"), "потерянное открывается")
T.run(0.3)
c:run(function() Win.closeAll() end)
-- настройки
w = c:open("settings")
T.run(0.3)
for _, t in { "Звук", "Графика", "Интерфейс", "Управление", "Герой", "Игра" } do
	T.ok(c:click(t, "settings"), "вкладка настроек", t)
	T.run(0.2)
end
c:click("Управление", "settings")
T.run(0.3)
T.ok(c:click("bind_bag", "settings"), "клавиша выбирается")
T.run(0.2)
M.key(c.ctx, "H", true)
M.key(c.ctx, "H", false)
T.run(0.6)
T.ok(Ctl.Input.keyName("bag") == "H", "клавиша назначена", Ctl.Input.keyName("bag"))
c:run(function() for _, d in w.frame:GetDescendants() do if d:IsA("ScrollingFrame") then d.CanvasPosition = c.ctx.env.Vector2.new(0, 5000) end end end)
T.run(0.2)
T.ok(c:click("keysReset", "settings"), "вернуть клавиши")
T.run(0.5)
T.ok(Ctl.Input.keyName("bag") == "B", "клавиши прежние", Ctl.Input.keyName("bag"))
c:click("Герой", "settings")
T.run(0.2)
c:run(function() w.code.set("HEARTH") end)
T.ok(c:click("useCode", "settings"), "промокод отправляется")
T.run(0.8)
for _, owner in { false, true } do
	Ctl.State.boot.admin = owner
	c:click("Игра", "settings")
	T.run(0.2)
	c:click("Герой", "settings")
	T.run(0.3)
	T.ok((c:find("ownerPanel", "settings") ~= nil) == owner, "панель владельца видна только владельцу", owner)
end
T.ok(c:click("ownerPanel", "settings"), "кнопка панели владельца")
T.run(0.5)
T.ok(c:run(function() return Win.isOpen("admin") end), "панель владельца открылась из настроек")
c:run(function() Win.closeAll() end)
T.finish("окна города")
