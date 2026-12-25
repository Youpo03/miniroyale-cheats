-- Окно «Древо»: небо, план, вложение и возврат, движение, поиск, гнёзда, восхождение, телефон и запасной вид без рисунков.
local T = require("./lib")
T.start()
local M, Tree = T.M, T.Tree
local Costs = T.req(T.RS.Shared.Game.Costs)

local function client(name, id, class, lvl)
	local c = T.client(name, id, class, { lvl = lvl })
	T.srv(function() c.h.P:set("char/gold", 1000000) end)
	T.run(6)
	local cover = c.p.PlayerGui:FindFirstChild("Loading")
	if cover then cover:Destroy() end
	c.Ui = c:run(function() return M.require(c.ctx, c.p.PlayerScripts.Client.UI.Ui) end)
	c.top = c:run(function() return M.game:GetService("GuiService"):GetGuiInset() end).Y
	return c
end
local function win(c) return c.Ctl.Win.get("tree") end
local function plan(c) return win(c).mem.plan end
local function find(root, name) return root:FindFirstChild(name, true) end
--- Точка узла на экране.
local function where(c, id)
	local sky = win(c).sky
	local p, o = c:run(function() return sky.at(id) end), sky.view.AbsolutePosition
	return o.X + p.X * c.Ui.scale, o.Y + p.Y * c.Ui.scale + c.top
end
local function tap(c, id)
	M.mouse(c.ctx, where(c, id))
	T.run(0.1)
	M.mouse(c.ctx, "MouseButton1", true)
	T.run(0.07)
	M.mouse(c.ctx, "MouseButton1", false)
	T.run(0.45)
end
local function go(c, id)
	c:run(function() win(c).sky.go(id, 1) end)
	T.run(0.7)
end
local function points(c, n) T.srv(function() c.h.P:set("char/passivePts", n) end) T.run(0.2) end
local function apply(c)
	local b = find(win(c).body, "Apply")
	T.ok(b and M.click(b), "кнопка плана нажимается")
	T.wait(function() return not c.busyTree and #plan(c).seq == 0 and next(plan(c).del) == nil end, 6)
	T.run(0.3)
end

---------------------------------------------------------------- компьютер
local c = client("Звездочёт", 9101, "mage", 40)
local w = c:open("tree")
T.ok(T.wait(function() return w.sky end, 15), "небо построено")
T.run(4)
local nodes = 0
for _, o in w.sky.view.World:GetDescendants() do if Tree.nodes[o.Name] then nodes += 1 end end
T.ok(nodes == #Tree.list, "все узлы на небе", nodes)
T.ok(w.sky.k > 0.45 and w.sky.y < -150, "после обзора древа показан свой угол", w.sky.y)

points(c, 30)
local char = c.h.char
go(c, "m_barrier.6")
M.mouse(c.ctx, where(c, "m_barrier.6"))
T.run(0.3)
T.ok(w.sky.over == "m_barrier.6", "узел под курсором", w.sky.over)
local far = #c:run(function() return Tree.path({}, "mage", "m_barrier.6") end)
tap(c, "m_barrier.6")
T.ok(plan(c).add == far, "щелчок добавил путь в план", plan(c).add)
tap(c, "m_barrier.6")
T.ok(plan(c).add == far - 1, "второй щелчок убрал узел", plan(c).add)
tap(c, "m_barrier.6")
apply(c)
T.ok(char.passive["m_barrier.6"] and char.passivePts == 30 - far, "сервер принял план", char.passivePts)

-- замена: вернуть один узел и взять другую ветвь одной кнопкой
local gold = char.gold
tap(c, "m_barrier.6")
T.ok(plan(c).back == 1, "взятый узел отмечен к возврату", plan(c).back)
tap(c, "m_spell.6")
local add = plan(c).add
T.ok(add > 0, "путь к другому узлу в том же плане", add)
apply(c)
T.ok(not char.passive["m_barrier.6"] and char.passive["m_spell.6"], "древо перестроено")
T.ok(char.gold == gold - Costs.refund({ lvl = char.lvl, refund = 0 }), "возврат стоил золота", gold - char.gold)
T.ok(char.passivePts == 30 - far + 1 - add, "очки сходятся", char.passivePts)
-- возврат ветви целиком: щелчок по узлу у корня забирает всё, что за ним держится
local root = c:run(function() return Tree.path({}, "mage", "m_spell.6")[1] end)
tap(c, root)
local n = 0
for _ in char.passive do n += 1 end
T.ok(plan(c).back >= n - 1 and plan(c).back > 4, "вместе с корнем отмечена вся ветвь", plan(c).back .. "/" .. n)
T.srv(function() c.h.P:set("char/refund", 50) end)
T.run(0.2)
gold = char.gold
apply(c)
T.ok(char.gold == gold and char.refund < 50, "сначала тратятся очки возврата", char.refund)
T.run(0.5)

-- план длиннее, чем очков: берётся начало, остальное ждёт
points(c, 3)
go(c, "m_light.6")
tap(c, "m_light.6")
local long = plan(c).add
T.ok(long > 5, "длинный план", long)
M.click(find(w.body, "Apply"))
T.run(1)
T.ok(char.passivePts == 0 and plan(c).add == long - 3, "взяты три узла, остальные в плане", plan(c).add)
points(c, 40)
apply(c)
T.ok(char.passive["m_light.6"], "план доведён до конца")

-- колесо приближает к курсору, перетаскивание двигает небо и не щёлкает
go(c, "m_barrier.6")
local sky = w.sky
c:run(function() sky.zoom(0.7) end)
T.run(0.8)
local x, y = where(c, "m_spell.6")
local k = sky.k
M.mouse(c.ctx, x, y)
T.run(0.1)
for _ = 1, 2 do M.wheel(c.ctx, 1) T.run(0.1) end
T.run(1)
local x2, y2 = where(c, "m_spell.6")
T.ok(sky.k > k * 1.3, "колесо приближает", sky.k / k)
T.ok(math.abs(x2 - x) < 2 and math.abs(y2 - y) < 2, "точка под курсором на месте", `{x2 - x} {y2 - y}`)
local before, sx = plan(c).add + plan(c).back, sky.x
M.mouse(c.ctx, "MouseButton1", true)
for i = 1, 10 do M.mouse(c.ctx, x - i * 12, y) M.step(1 / 60) end
T.ok(math.abs((sky.x - sx) * sky.k * c.Ui.scale - 120) < 3, "небо идёт за мышью", (sky.x - sx) * sky.k * c.Ui.scale)
local kx = sky.x
M.mouse(c.ctx, "MouseButton1", false)
T.run(1.5)
T.ok(sky.x > kx + 5, "после броска небо плывёт дальше")
T.ok(plan(c).add + plan(c).back == before, "перетаскивание не меняет план")
-- два пальца
c:run(function()
	local V = c.ctx.env.Vector2.new
	sky.fly(0, -600, 0.6, 0)
	sky.press("a", V(500, 300))
	sky.press("b", V(700, 300))
	local ax = (600 - sky.at("m_barrier.6").X) / sky.k -- узел стоит на x = 0
	sky.drag("a", V(400, 300))
	sky.drag("b", V(800, 300))
	T.ok(math.abs(sky.k - 1.2) < 0.01, "щипок вдвое шире — вдвое ближе", sky.k)
	T.ok(math.abs((600 - sky.at("m_barrier.6").X) / sky.k - ax) < 0.5, "середина между пальцами на месте")
	sky.release("a", true)
	sky.release("b", true)
end)
T.run(0.3)

-- поиск
local box = find(w.body, "Side"):FindFirstChildWhichIsA("TextBox", true)
M.type(box, "барьер", false)
T.run(0.5)
local counter = find(w.body, "N")
T.ok(counter.Parent.Visible and (tonumber(counter.Text) or 0) > 10, "поиск нашёл узлы барьера", counter.Text)
M.type(box, "zzz", false)
T.run(0.3)
T.ok(counter.Text == "ничего", "а чепуху — нет", counter.Text)
M.click(find(w.body, "Clear"))
T.run(0.3)
T.ok(not counter.Parent.Visible, "поиск очищен")

-- самоцвет: окно открыли с камнем из рюкзака
points(c, 60)
go(c, "socket_2_1")
tap(c, "socket_2_1")
apply(c)
c:admin("item jewel_crimson")
local ref
for i, it in char.inv do if it.b == "jewel_crimson" then ref = "inv/" .. i end end
T.ok(ref, "самоцвет в рюкзаке")
c:open("tree", { jewel = ref })
T.run(1)
T.ok(find(w.body, "Banner"), "просит выбрать гнездо")
go(c, "socket_2_1")
tap(c, "socket_2_1")
T.run(0.5)
T.ok(char.jewels.socket_2_1 and char.jewels.socket_2_1.b == "jewel_crimson", "камень вставлен")
T.ok(not find(w.body, "Banner"), "просьба убрана")
tap(c, "socket_2_1")
T.ok(find(c.p.PlayerGui.Modal, "Row"), "щелчок по взятому гнезду открывает выбор камня")
T.ok(c:run(function() return sky.off end), "под диалогом узлы не ловят курсор")
local out
for _, o in c.p.PlayerGui.Modal:GetDescendants() do if o:IsA("TextLabel") and o.Text == "Вынуть" then out = o.Parent.Parent end end
T.ok(out and M.click(out), "кнопка «Вынуть»")
T.run(0.6)
T.ok(char.jewels.socket_2_1 == nil, "камень вернулся")

---------------------------------------------------------------- восхождение
local function word(text, root2) for _, o in (root2 or c.p.PlayerGui.Modal):GetDescendants() do if o:IsA("TextLabel") and o.Text == text and o.Parent.Name == "Row" then return o.Parent.Parent end end return nil end
c:open("tree", { tab = "asc" })
T.run(0.5)
local pick = find(w.body, "Pick")
T.ok(pick and pick:GetAttribute("Off"), "до первого Испытания путь не выбрать")
T.srv(function() c.h.P:set("char/ascDone", 2) end)
T.run(0.4)
pick = find(find(w.body, "Asc_elementalist"), "Pick")
T.ok(pick and not pick:GetAttribute("Off"), "после Испытания — можно")
M.click(pick)
T.run(0.4)
M.click(word("Выбрать путь"))
T.run(1)
T.ok(char.asc == "elementalist" and char.ascPts == 4, "путь выбран", char.asc)
M.click(find(w.body, "Asc_2_2"))
T.run(0.3)
M.click(find(w.body, "AscApply"))
T.run(1.6)
T.ok(char.ascNodes["2_1"] and char.ascNodes["2_2"] and char.ascPts == 2, "ступени взяты по порядку", char.ascPts)
M.click(word("Сбросить", w.body))
T.run(0.4)
gold = char.gold
M.click(word("Сбросить"))
T.run(0.8)
T.ok(next(char.ascNodes) == nil and char.ascPts == 4 and char.gold == gold - Costs.asc(char.lvl), "сброс вернул очки за золото", char.ascPts)

-- смена языка собирает окно заново: план и камера остаются
c:open("tree", { tab = "tree" })
go(c, "m_cold.6")
tap(c, "m_cold.6")
local kept, kx2 = plan(c).add, sky.x
c:run(function() c.Ctl.Loc.set("en") end)
T.run(1.5)
w = win(c)
T.ok(w and w.sky ~= sky, "окно собрано заново")
T.ok(kept > 0 and plan(c).add == kept, "план пережил смену языка", plan(c).add)
T.ok(math.abs(w.sky.x - kx2) < 1, "камера на том же месте", w.sky.x - kx2)
c:run(function() c.Ctl.Win.closeAll() end)

---------------------------------------------------------------- телефон без EditableImage
M.noEditable, M.mobile = true, true
M.setViewport(812, 375)
local d = client("Телефон", 9102, "warrior", 15)
points(d, 20)
local v = d:open("tree")
T.ok(T.wait(function() return v.sky end, 15), "простое небо построено")
T.run(3)
T.ok(v.compact, "вид для телефона")
go(d, "w_melee.6")
tap(d, "w_melee.6")
T.ok(find(v.body, "Card") and plan(d).add == 0, "первое касание показывает узел")
tap(d, "w_melee.6")
T.ok(plan(d).add > 0, "второе — добавляет путь", plan(d).add)
apply(d)
T.ok(d.h.char.passive["w_melee.6"], "сервер принял план с телефона")
d:open("tree", { tab = "asc" })
T.run(0.5)
T.ok(find(v.body, "Asc_1_1") or find(v.body, "Pick"), "восхождение на телефоне")
T.finish("ui_tree")
