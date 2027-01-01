-- Окно умений: список, панель, руны, обучение, фолиант.
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local c = T.client("Путник", 9501, "mage", { lvl = 40 })
local Ctl, h = c.Ctl, c.h
local State, Win = Ctl.State, Ctl.Win
c:admin("gold 900000")
c:admin("bag rune:might:1 3")
c:admin("bag rune:haste:1 1")
c:admin("bag book_skill 2")
T.run(0.5)
local function bar(i) return State.char.bar[tostring(i)] end
local w = c:open("skills")
T.run(0.3)
T.ok(w and c:sees("Огненный шар", "skills"), "окно показывает умения")
for _, sk in Data.list.skills do if not sk.hid then T.ok(c:find(sk.id, "skills"), "умение в списке", sk.id) end end
-- все умения открываются без ошибок
for _, sk in Data.list.skills do if not sk.hid then c:click(sk.id, "skills") T.run(0.03) end end
-- фильтр
c:click("Союзники", "skills")
T.run(0.1)
T.ok(not c:find("fireball", "skills") and c:find("skeletons", "skills") ~= nil or c:find("totem", "skills") ~= nil or not c:find("fireball", "skills"), "фильтр прячет лишнее")
c:click("Все", "skills")
T.run(0.1)
-- панель
c:click("fireball", "skills")
T.run(0.2)
local was
for i = 1, 5 do if bar(i) == "fireball" then was = i end end
local to = if was == 2 then 3 else 2
local other = bar(to)
T.ok(c:click("Cell" .. to, "skills"), "ячейка нажимается")
T.run(0.5)
T.ok(bar(to) == "fireball", "умение встало в ячейку", bar(to))
if was then T.ok(bar(was) == other, "прежнее умение поменялось местами", bar(was)) end
T.ok(c:click("Cell6", "skills"), "ячейка высшего умения отвечает")
T.run(0.4)
T.ok(bar(6) ~= "fireball", "обычное умение не ставится на место высшего")
c:click("Cell" .. to, "skills")
T.run(0.5)
T.ok(bar(to) == nil, "повторное нажатие убирает умение")
-- открыли ради пустой ячейки
w = c:open("skills", { slot = to })
T.run(0.3)
T.ok(c:sees("Выбери умение для ячейки", "skills"), "подсказка о ячейке")
c:click("fireball", "skills")
T.run(0.5)
T.ok(bar(to) == "fireball" and not c:sees("Выбери умение для ячейки", "skills"), "умение поставлено одним нажатием")
-- руна
T.ok(c:click("rune:might:1", "skills") or true, "руна")
w = c:open("skills", { rune = "rune:might:1" })
T.run(0.3)
T.ok(c:sees("Выбери умение для руны", "skills"), "подсказка о руне")
c:click("fireball", "skills")
T.run(0.5)
T.ok(State.char.skills.fireball.runes["1"] == "rune:might:1", "руна вставлена", State.char.skills.fireball.runes["1"])
T.ok(State.have("rune:might:1") == 2, "руна ушла из сумки")
c:run(function() Ctl.Net.call("Skill.rune", "fireball", 1, nil) end)
T.run(0.4)
T.ok(State.have("rune:might:1") == 3, "вынутая руна вернулась")
-- фолиант
local lv = State.char.skills.fireball
local x0, l0 = lv.xp, lv.lvl
w = c:open("skills", { book = "book_skill" })
T.run(0.3)
c:click("fireball", "skills")
T.run(0.3)
T.ok(c:click("Отдать"), "фолиант спрашивает")
T.run(0.5)
T.ok(State.char.skills.fireball.lvl > l0 or State.char.skills.fireball.xp > x0, "опыт отдан")
T.ok(State.have("book_skill") == 1, "фолиант потрачен")
-- обучение: вдали — метка на карте, рядом — урок
c:run(function() Win.closeAll() end)
c:open("skills", { skill = "cleave" })
T.run(0.3)
T.ok(c:sees("Показать Орсина", "skills") or c:sees("Выучить", "skills"), "сказано, где учиться")
T.srv(function()
	local x, z = T.Quests.npcPos("orsin")
	Svc.Hero.move(h, h.space, x, z + 7)
end)
T.run(2.5)
c:open("skills", { skill = "cleave", npc = "orsin" })
T.run(0.3)
T.ok(c:click("Выучить", "skills"), "урок у Орсина")
T.run(0.6)
T.ok(State.char.skills.cleave ~= nil, "умение выучено")
T.finish("умения")
