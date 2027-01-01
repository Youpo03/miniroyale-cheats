-- Малые окна: питомцы, летопись, панель владельца, меню другого игрока.
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local c = T.client("Путник", 9601, "warrior", { lvl = 30 })
local Ctl, h = c.Ctl, c.h
local State, Win = Ctl.State, Ctl.Win
-- питомцы
c:admin("gold 500000")
c:admin("pet ember_fox")
c:admin("pet frost_pup")
c:admin("bag bread 10")
T.run(0.5)
T.ok(State.acc.pet == "ember_fox", "первый питомец идёт рядом сам", State.acc.pet)
local w = c:open("pets")
T.run(0.3)
for _, p in Data.list.pets do
	T.ok(c:click(p.id, "pets"), "питомец выбирается", p.id)
	T.run(0.1)
	T.ok(c:sees(p.name.ru, "pets"), "имя показано", p.id)
end
c:click("frost_pup", "pets")
T.ok(c:click("Взять с собой", "pets"), "взять другого")
T.run(0.6)
T.ok(State.acc.pet == "frost_pup", "теперь рядом щенок", State.acc.pet)
c:run(function() Ctl.Net.call("Pet.feed", "frost_pup", "bread", 5) end)
T.run(0.5)
T.ok(State.acc.pets.frost_pup.lvl > 1 or State.acc.pets.frost_pup.xp > 0, "накормлен")
T.ok(c:click("Оставить дома", "pets"), "оставить дома")
T.run(0.6)
T.ok(State.acc.pet == nil, "питомец дома")
T.srv(function()
	local x, z = T.Quests.npcPos("twig")
	Svc.Hero.move(h, h.space, x, z + 7)
end)
T.run(2)
w = c:open("pets", { npc = "twig" })
T.run(0.3)
local function count() local n = 0 for _ in State.acc.pets do n += 1 end return n end
local n0 = count()
T.ok(c:click("Вырастить из яйца", "pets"), "яйцо у Веточки")
T.run(0.8)
T.ok(count() == n0 + 1, "вылупился новый", count())
-- летопись
w = c:open("codex")
T.run(0.3)
local ready = Ctl.Feed.claims()
T.ok(ready > 0, "есть что забрать", ready)
T.ok(c:click("claim_level", "codex"), "забрать одну награду")
T.run(1)
T.ok(Ctl.Feed.claims() == ready - 1 and State.acc.ach.level == 1, "награда получена", Ctl.Feed.claims())
c:click("Отлично")
T.ok(c:click("Забрать всё", "codex"), "забрать всё")
T.run(4)
local left = {}
for _, a in Data.list.achievements do
	local v, took, got = State.acc.stats[a.stat] or 0, State.acc.ach[a.id] or 0, 0
	for i, need in a.tiers do if v >= need then got = i end end
	if got > took then table.insert(left, `{a.id} {took}/{got}`) end
end
T.ok(#left == 0, "ничего не осталось", table.concat(left, ", "))
c:click("Отлично")
T.srv(function() h.P:set("acc/titles/slayer", true) end)
c:run(function() w = Win.get("codex") end)
T.ok(c:click("Титулы", "codex"), "вкладка титулов")
T.run(0.3)
T.ok(c:click("title_slayer", "codex"), "титул надевается")
T.run(0.5)
T.ok(State.acc.title == "slayer" and c.p:GetAttribute("Title") == "slayer", "титул над головой", State.acc.title)
T.ok(c:click("title_nil", "codex"), "снять титул")
T.run(17)
T.ok(c:click("Лучшие", "codex"), "вкладка лучших")
T.run(1)
T.ok(c:sees("уровень " .. State.char.lvl, "codex"), "в таблице уровней есть герой", State.char.lvl)
for _, t in { "Сила героя", "Бездна", "Уровень" } do T.ok(c:click(t, "codex"), "таблица переключается", t) T.run(0.6) end
T.run(0.5)
T.ok(State.acc.title == nil, "титул снят")
c:run(function() Win.closeAll() end)
-- панель владельца
State.boot.admin = true
w = c:open("admin")
T.run(0.3)
local g0, l0 = State.gold(), State.char.lvl
T.ok(c:click("Золото 100 тыс.", "admin"), "кнопка золота")
T.run(0.5)
T.ok(State.gold() == g0 + 100000, "золото пришло", State.gold() - g0)
T.ok(c:sees("> gold 100000", "admin"), "команда в журнале")
for _, t in { "Вылечить", "Создать", "Дать уникальную", "Дать часть комплекта", "+20", "Открыть карту", "Призвать 3", "Убить всех рядом", "Разлом" } do
	T.ok(c:click(t, "admin"), "кнопка нажимается", t)
	T.run(0.3)
end
T.ok(not c:sees("ошибка", "admin") and not c:sees("не вышло", "admin") and not c:sees("нет так", "admin"), "команды выполнены")
local _ = l0
c:run(function() Win.closeAll() end)
-- другой игрок рядом
T.srv(function() Svc.Hero.move(h, h.space, 30, 60) end)
T.run(1)
local d = T.client("Сосед", 9602, "mage", { lvl = 30, x = h.x + 4, z = h.z })
T.run(1)
T.srv(function() Svc.Hero.move(d.h, h.space, h.x + 4, h.z) end)
T.ok(T.wait(function() return Ctl.Interact.cur and Ctl.Interact.cur.id == "player" end, 5), "табличка рядом с игроком", Ctl.Interact.cur and Ctl.Interact.cur.id)
c:run(function()
	Ctl.Interact.press(true)
	Ctl.Interact.press(false)
end)
T.run(0.5)
T.ok(c:click("Позвать в отряд"), "меню игрока: отряд")
T.run(0.6)
T.ok(d:sees("зовёт тебя в отряд"), "приглашение пришло")
T.ok(d:click("Принять"), "согласие")
T.run(0.8)
T.ok(State.party and #State.party.members == 2, "отряд собран")
c:open("party")
T.run(0.4)
T.ok(c:sees("Сосед", "party"), "в окне отряда видно соседа")
T.finish("малые окна")
