-- Карта: миникарта, большое окно, неизвестные места, метка, перенос, приближение, план подземелья.
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local c = T.client("Путник", 9301, "mage", { lvl = 24 })
local Ctl, h = c.Ctl, c.h
local Map, State, Guide = Ctl.Map, Ctl.State, Ctl.Guide
T.ok(T.wait(function() return Map.ready end, 60), "карта распакована")
T.run(1)

-- миникарта
local mini = Ctl.Hud.slots.mini
local function view(root, n: number)
	local k = 0
	for _, d in root:GetDescendants() do
		if d.Name == "View" then
			k += 1
			if k == n then return d end
		end
	end
	return nil
end
local function marks(v): number
	local n = 0
	for _, d in v.Canvas:GetChildren() do if d.Name == "Mark" then n += 1 end end
	return n
end
T.ok(mini and view(mini, 1) and view(mini, 1).Visible and not view(mini, 2).Visible, "в мире видна карта мира")
T.ok(marks(view(mini, 1)) >= 3, "на миникарте есть метки", marks(view(mini, 1)))
local before = view(mini, 1).Canvas.Position
T.srv(function() Svc.Hero.move(h, h.space, 60, 180) end)
T.run(1.5)
T.ok(view(mini, 1).Canvas.Position ~= before, "миникарта едет за героем")

-- большое окно
local w = c:open("map")
T.ok(w and Ctl.Win.isOpen("map"), "окно карты открылось")
T.run(0.4)
for _, r in Data.list.regions do T.ok(c:sees(r.name.ru, "map"), "земля " .. r.id) end
T.ok(not c:sees("Гоблинские норы", "map"), "неизвестное место не подписано")
T.ok(not Ctl.Hud.slots.side.Visible, "правый столбец спрятан под большим окном")

-- нажатие по значку: найти место в пикселях окна
local function spot(x, z)
	local f = w.frame:FindFirstChild("View", true)
	local cv = f.Canvas
	local a, s = cv.AbsolutePosition, cv.AbsoluteSize
	return a.X + (x + 1536) / 3072 * s.X, a.Y + (z + 1024) / 2048 * s.Y
end
local function tap(x, z)
	c:run(function() w.go({ x = x, z = z }) end)
	T.run(0.2)
	local px, py = spot(x, z)
	M.mouse(c.ctx, px, py + 58)
	M.mouse(c.ctx, "MouseButton1", true)
	M.mouse(c.ctx, "MouseButton1", false)
	T.run(0.3)
end
local b = Data.places.burrows
tap(b.x, b.z)
T.ok(c:sees("Неизвестное место", "map"), "неизвестное место не раскрывает тайну")
T.ok(not c:sees(b.name.ru, "map"), "имя неизвестного места скрыто")
T.ok(c:click("Вести меня туда", "map"), "метку можно поставить")
T.ok(Guide.pinned() and Guide.pinned().x == b.x, "метка стоит на месте")
T.ok(c:click("Убрать метку", "map") and not Guide.pinned(), "метку можно убрать")
T.ok(not c:find("Перенестись", "map"), "переноса без путевого камня нет")

-- открыли место: карточка ожила, перенос из города работает
T.srv(function()
	h.P:set("char/world/places/burrows", true)
	h.P:set("char/world/waypoints/burrows", true)
end)
T.run(0.5)
T.ok(c:sees(b.name.ru, "map") and c:sees(Data.dungeons.burrows.name.ru, "map"), "место подписано, подземелье названо")
T.ok(Map.canTravel(), "из города можно перенестись")
T.ok(c:click("Перенестись", "map"), "кнопка переноса нажимается")
T.ok(T.wait(function() return not Ctl.Win.isOpen("map") end, 6), "после переноса карта закрылась")
T.ok((h.x - b.x) ^ 2 + (h.z - b.z) ^ 2 < 60 ^ 2, "герой у нового места", `{h.x // 1} {h.z // 1}`)

-- вдали от камня переноса нет
T.srv(function() Svc.Hero.move(h, h.space, 300, 480) end)
T.wait(function() local P = Ctl.Hero.pos() return P and math.abs(P.X - 300) < 8 end, 6)
T.ok(not Map.canTravel(), "вдали от камня перенос закрыт")
w = c:open("map", { place = "hearth" })
T.run(0.3)
T.ok(c:sees("Встань у любого", "map"), "объяснено, откуда переноситься")
T.ok(not c:click("Перенестись", "map"), "кнопка переноса выключена")

-- колесо и перетаскивание
local f = w.frame:FindFirstChild("View", true)
local s0 = f.Canvas.Size.X.Offset
M.mouse(c.ctx, 500, 400)
M.wheel(c.ctx, 1)
T.run(0.1)
T.ok(f.Canvas.Size.X.Offset > s0, "колесо приближает", `{s0} → {f.Canvas.Size.X.Offset}`)
local p0 = f.Canvas.Position
M.mouse(c.ctx, "MouseButton1", true)
M.mouse(c.ctx, 420, 350)
T.run(0.1)
M.mouse(c.ctx, "MouseButton1", false)
T.ok(f.Canvas.Position ~= p0, "карту можно тащить")
for _ = 1, 30 do M.wheel(c.ctx, -1) end
T.run(0.1)
local fw = f.AbsoluteSize / Ctl.Ui.scale
T.ok(f.Canvas.Size.X.Offset >= fw.X - 1 and f.Canvas.Size.Y.Offset >= fw.Y - 1, "мир всегда закрывает рамку")
for _ = 1, 60 do M.wheel(c.ctx, 1) end
T.run(0.1)
T.ok(f.Canvas.Size.X.Offset <= math.max(fw.X / 3072, fw.Y / 2048) * 5 * 3072 + 2, "предел приближения есть")
c:run(function() Ctl.Win.closeAll() end)
T.ok(Ctl.Hud.slots.side.Visible, "правый столбец вернулся")

-- подземелье: план
c:admin("god")
c:admin("dungeon crypt 1")
T.ok(T.wait(function() return Ctl.Dungeon.info and Ctl.Dungeon.plan end, 25), "вошли в подземелье")
T.run(2)
T.ok(view(mini, 2).Visible and not view(mini, 1).Visible, "на миникарте — план")
local function rooms(v): number
	local n = 0
	for _, d in v.Canvas:GetChildren() do if d.Name == "Room" then n += 1 end end
	return n
end
local r1 = rooms(view(mini, 2))
T.ok(r1 >= 1 and r1 < #Ctl.Dungeon.plan.rooms, "видны только свои комнаты", `{r1}/{#Ctl.Dungeon.plan.rooms}`)
w = c:open("map")
T.run(0.5)
T.ok(w.label.Text == Data.dungeons.crypt.name.ru, "в заголовке имя подземелья", w.label.Text)
for k = 2, 6 do
	local r = Ctl.Dungeon.plan.rooms[k]
	T.srv(function() Svc.Hero.move(h, h.space, Ctl.Dungeon.info.ox + r.x, Ctl.Dungeon.info.oz + r.z) end)
	T.run(0.9)
end
local r2 = rooms(w.frame:FindFirstChild("View", true))
T.ok(r2 > r1, "план растёт", `{r1} → {r2}`)
c:run(function() Ctl.Win.closeAll() end)
T.finish("карта")
