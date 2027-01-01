-- Вход в игру: загрузка, заставка, создание героя, вход, гибель и возвращение, дар, выход к героям, удаление.
local T = require("./lib")
T.start()
local M, Svc = T.M, T.Svc
local c = T.client("Путник", 9201)
local Ctl = c.Ctl
local Flow, State, Win = Ctl.Flow, Ctl.State, Ctl.Win
local function top() return Win.top and Win.top.id end

T.ok(T.wait(function() return Flow.state == "title" and top() == "title" end, 25), "заставка открылась", Flow.state)
T.run(2)
T.ok(not Ctl.Hud.shown, "на заставке панели боя нет")
T.ok(c:sees("Начать путь"), "новичку предлагают начать")
T.ok(not c:find("Герои", "title"), "выбирать пока некого")
T.ok(c:click("Что нового") and c:sees("Очаг зажжён"), "список нового открывается")
for _, m in c.p.PlayerGui.Modal:GetDescendants() do if m:IsA("GuiButton") and m.Parent.Name == "Root" then m.Parent:ClearAllChildren() break end end
T.ok(c:click("Начать путь"), "кнопка нажимается")
T.ok(T.wait(function() return top() == "create" end, 4), "открылось создание", top())
T.run(0.5)

-- все классы выбираются, кукла и подклассы меняются
for _, cl in T.Data.list.classes do
	T.ok(c:click(cl.id, "create"), "класс " .. cl.id)
	T.ok(Win.top.mem.class == cl.id and c:sees(cl.name.ru) and c:sees(T.Data.ascByClass[cl.id][1].name.ru), "описание класса " .. cl.id)
end
c:click("mage", "create")
T.ok(c:click("Начать путь", "create"), "без имени кнопка отвечает")
T.ok(next(State.boot.chars) == nil, "без имени герой не создан")
local function box()
	for _, d in Win.top.frame:GetDescendants() do if d:IsA("TextBox") then return d end end
	return nil
end
local b = box()
c:run(function() b.Text = "Я" end)
c:click("Начать путь", "create")
T.run(0.5)
T.ok(next(State.boot.chars) == nil, "одна буква — не имя")
-- случайные имена всегда годятся
local seen = {}
for _ = 1, 30 do
	for _, d in Win.top.frame:GetDescendants() do
		if d:IsA("GuiButton") and d.Size.X.Offset == d.Size.Y.Offset and d.Parent == b.Parent.Parent then M.click(d) end
	end
	T.run(0.05)
	local n = utf8.len(b.Text)
	seen[b.Text] = true
	T.ok(n and n >= 2 and n <= 16, "случайное имя подходит", b.Text)
end
local k = 0
for _ in seen do k += 1 end
T.ok(k > 10, "имена разные", k)
c:run(function() b.Text = "Аэлин" end)
T.ok(c:click("Начать путь", "create"), "герой создаётся")
T.ok(T.wait(function() return Flow.state == "play" and Ctl.Hud.shown end, 25), "вошли в мир", Flow.state)
local function bare() return not c.p.PlayerGui:FindFirstChild("Loading") and not c.p.PlayerGui:FindFirstChild("Stage") end
T.ok(T.wait(bare, 10), "подложки убраны")
local h = Svc.Hero.of[c.p]
T.ok(h and h.char.name == "Аэлин" and h.char.class == "mage", "на сервере тот же герой")
T.ok(not Win.any(), "окон поверх мира нет", top())

---------------------------------------------------------------- гибель
T.srv(function() Svc.Hero.die(h, nil) end)
T.ok(T.wait(function() return top() == "death" end, 5), "окно гибели", top())
T.ok(c:sees("Опыт и вещи целы"), "новичок ничего не теряет")
T.ok(not c:click("Подняться"), "сразу подняться нельзя")
T.ok(T.wait(function() return c:click("Подняться") end, 6), "через три секунды можно")
T.ok(T.wait(function() return not h.dead and not Win.any() end, 4), "поднялся, окно закрылось")
T.ok(not c.p.PlayerGui:FindFirstChild("Stage"), "красная подложка убрана")
T.srv(function() h.char.lvl = 25 h.char.xp = 5000 Svc.Hero.die(h, { def = T.Data.list.monsters[3] }) end)
T.wait(function() return top() == "death" end, 5)
T.ok(c:sees(T.Data.list.monsters[3].name.ru) and c:sees("Потеряно опыта"), "сказано, кто сразил и что потеряно")
T.run(3)
c:run(function() Win.top.main() end)
T.ok(T.wait(function() return not h.dead end, 4), "Enter тоже поднимает")

---------------------------------------------------------------- дары
T.run(1)
c:run(function() Win.open("login") end)
T.run(0.3)
T.ok(Flow.reward() == 1, "первый дар ждёт", Flow.reward())
local g0 = h.char.gold
T.ok(c:click("Забрать дар"), "дар забирается")
T.run(1)
T.ok(h.char.gold > g0 and Flow.reward() == nil, "золото пришло, второй раз не дают")
T.ok(c:sees("Следующий дар через"), "видно, сколько ждать")
c:run(function() Win.closeAll() end)

---------------------------------------------------------------- к героям и обратно
T.run(8)
c:run(function() T.ok(Flow.menu(), "выход к героям") end)
T.ok(T.wait(function() return Flow.state == "title" and top() == "chars" end, 6), "список героев", top())
T.ok(Svc.Hero.of[c.p] == nil, "на сервере героя в мире нет")
T.run(1)
T.ok(c:sees("Аэлин") and c:sees("25"), "герой и уровень в списке")
T.ok(c:click("Новый герой"), "ячейка нового героя")
T.ok(T.wait(function() return top() == "create" end, 4), "снова создание")
c:run(function() Flow.back() end)
T.ok(T.wait(function() return top() == "chars" end, 4), "назад — к героям")
T.run(0.5)
T.ok(c:click("Войти в мир"), "вход из списка")
T.ok(T.wait(function() return Flow.state == "play" end, 20), "снова в мире")
T.run(6)
c:run(function() Flow.menu() end)
T.wait(function() return top() == "chars" end, 6)
T.run(0.6)

---------------------------------------------------------------- язык и удаление
c:run(function() Flow.back() end)
T.wait(function() return top() == "title" end, 4)
T.ok(c:sees("Продолжить") and c:sees("Аэлин"), "заставка помнит последнего героя")
c:click("English")
T.run(0.6)
T.ok(c:sees("Continue"), "язык меняется сразу")
c:click("Русский")
T.run(0.6)
c:click("Герои")
T.wait(function() return top() == "chars" end, 4)
T.run(0.4)
T.ok(c:click("Удалить героя"), "удаление спрашивает")
T.ok(Win.top.lock == true and not c:click("Удалить"), "без имени не удалить")
for _, d in c.p.PlayerGui.Modal:GetDescendants() do if d:IsA("TextBox") then c:run(function() d.Text = "Аэлин" end) end end
T.run(0.2)
T.ok(c:click("Удалить"), "с именем — можно")
T.ok(T.wait(function() return top() == "create" end, 4), "героев нет — снова создание", top())
T.ok(next(State.boot.chars) == nil and next(Svc.Profile.of(c.p).data.chars) == nil, "герой удалён")
T.finish("ui_flow")
