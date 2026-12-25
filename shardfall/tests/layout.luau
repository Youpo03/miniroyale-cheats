--!nocheck
-- Раскладка интерфейса в имитации (tools/sim/layout.luau): случаи, где поведение Roblox известно точно. Запуск: tests/run.sh layout
local M = require("../tools/sim/roblox")
local T = require("./lib")
M.quiet = true
M.viewport = require("@lune/roblox").Vector2.new(1000, 758)
local p, ctx = M.addPlayer("Ui", 7, { client = false })
local E = ctx.env
local U, V2 = E.UDim2.new, E.Vector2.new
local gui = p.PlayerGui
local function I(class, parent, o)
	local i = E.Instance.new(class)
	for k, v in o or {} do if type(k) == "string" then i[k] = v else v.Parent = i end end
	i.Parent = parent
	return i
end
local function near(a, b) return math.abs(a - b) < 0.02 end
local function is(text, v, x, y) T.ok(near(v.X, x) and near(v.Y, y), text, `ждали {x}, {y}; вышло {v.X}, {v.Y}`) end
local function eq(text, v, w) T.ok(if type(v) == "number" then near(v, w) else v == w, text, `ждали {w}, вышло {v}`) end
local function screen(o)
	local g = I("ScreenGui", gui, { ScreenInsets = E.Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = E.Enum.ZIndexBehavior.Sibling })
	for k, v in o or {} do g[k] = v end
	return g
end
local EN = E.Enum
M.exec(ctx, function()
	---------------------------------------------------------------- экран и вставки
	local s = screen()
	is("экран под верхней панелью: место", s.AbsolutePosition, 0, 0)
	is("экран под верхней панелью: размер", s.AbsoluteSize, 1000, 700)
	local full = screen({ ScreenInsets = EN.ScreenInsets.None })
	is("экран во весь экран: место", full.AbsolutePosition, 0, -58)
	is("экран во весь экран: размер", full.AbsoluteSize, 1000, 758)
	local old = screen({ IgnoreGuiInset = true })
	T.ok(old.ScreenInsets == EN.ScreenInsets.DeviceSafeInsets, "IgnoreGuiInset меняет ScreenInsets")
	is("IgnoreGuiInset: размер", old.AbsoluteSize, 1000, 758)

	---------------------------------------------------------------- место, размер, якорь
	local f = I("Frame", s, { Size = U(0.5, 10, 0, 100), Position = U(0.5, 0, 0.5, 5), AnchorPoint = V2(0.5, 1) })
	is("UDim2: размер", f.AbsoluteSize, 510, 100)
	is("UDim2 и якорь: место", f.AbsolutePosition, 500 - 255, 355 - 100)
	local k = I("Frame", f, { Size = U(1, 0, 0.1, 0), SizeConstraint = EN.SizeConstraint.RelativeXX })
	is("SizeConstraint RelativeXX", k.AbsoluteSize, 510, 51)
	k.SizeConstraint = EN.SizeConstraint.RelativeYY
	is("SizeConstraint RelativeYY", k.AbsoluteSize, 100, 10)
	f.Rotation, k.Rotation = 30, 15
	eq("поворот складывается", k.AbsoluteRotation, 45)
	f:Destroy()

	---------------------------------------------------------------- поля и масштаб
	f = I("Frame", s, { Size = U(0, 200, 0, 100), Position = U(0, 10, 0, 20), I("UIPadding", nil, { PaddingLeft = E.UDim.new(0, 10), PaddingTop = E.UDim.new(0.1, 0), PaddingRight = E.UDim.new(0, 30), PaddingBottom = E.UDim.new(0, 5) }) })
	k = I("Frame", f, { Size = U(1, 0, 1, 0) })
	is("UIPadding: размер ребёнка", k.AbsoluteSize, 160, 85)
	is("UIPadding: место ребёнка", k.AbsolutePosition, 20, 30)
	local sc = I("UIScale", f, { Scale = 0.5 })
	is("UIScale: свой размер", f.AbsoluteSize, 100, 50)
	is("UIScale: место не масштабируется", f.AbsolutePosition, 10, 20)
	is("UIScale: ребёнок", k.AbsoluteSize, 80, 42.5)
	sc:Destroy()
	f:Destroy()

	---------------------------------------------------------------- ограничения
	f = I("Frame", s, { Size = U(0, 400, 0, 100), I("UIAspectRatioConstraint", nil, { AspectRatio = 1 }) })
	is("UIAspectRatioConstraint: вписан", f.AbsoluteSize, 100, 100)
	f:FindFirstChildOfClass("UIAspectRatioConstraint").AspectType = EN.AspectType.ScaleWithParentSize
	is("UIAspectRatioConstraint: по родителю", f.AbsoluteSize, 700, 700)
	f:Destroy()
	f = I("Frame", s, { Size = U(1, 0, 0, 10), I("UISizeConstraint", nil, { MaxSize = V2(300, 1000), MinSize = V2(0, 40) }) })
	is("UISizeConstraint", f.AbsoluteSize, 300, 40)
	f:Destroy()

	---------------------------------------------------------------- список
	local function list(o, n, size, lo)
		local fr = I("Frame", s, { Size = U(0, 300, 0, 100) })
		local l = I("UIListLayout", fr, o)
		local out = {}
		for i = 1, n do out[i] = I("Frame", fr, { Name = "c" .. i, Size = size or U(0, 50, 0, 20), LayoutOrder = lo and lo[i] or i }) end
		return fr, l, out
	end
	local fr, l, c = list({ Padding = E.UDim.new(0, 5), FillDirection = EN.FillDirection.Horizontal, SortOrder = EN.SortOrder.LayoutOrder }, 3)
	is("список: третий", c[3].AbsolutePosition, 110, 0)
	is("список: AbsoluteContentSize", l.AbsoluteContentSize, 160, 20)
	c[2].Visible = false
	is("список: невидимый пропущен", c[3].AbsolutePosition, 55, 0)
	c[2].Visible = true
	l.HorizontalAlignment, l.VerticalAlignment = EN.HorizontalAlignment.Center, EN.VerticalAlignment.Bottom
	is("список: по центру и вниз", c[1].AbsolutePosition, 70, 80)
	c[3].LayoutOrder = 0
	is("список: порядок LayoutOrder", c[3].AbsolutePosition, 70, 80)
	c[1].Position, c[1].AnchorPoint = U(0, 500, 0, 500), V2(1, 1)
	is("список: Position и AnchorPoint детей не действуют", c[1].AbsolutePosition, 125, 80)
	l.SortOrder = EN.SortOrder.Name
	is("список: порядок Name", c[1].AbsolutePosition, 70, 80)
	fr:Destroy()
	fr, l, c = list({ FillDirection = EN.FillDirection.Horizontal, SortOrder = EN.SortOrder.LayoutOrder, Wraps = true, Padding = E.UDim.new(0, 10) }, 4, U(0, 90, 0, 20))
	is("список с переносом: четвёртый на второй строке", c[4].AbsolutePosition, 0, 30)
	fr:Destroy()
	fr, l, c = list({ FillDirection = EN.FillDirection.Horizontal, SortOrder = EN.SortOrder.LayoutOrder, Padding = E.UDim.new(0, 10) }, 3)
	I("UIFlexItem", c[2], { FlexMode = EN.UIFlexMode.Fill })
	is("UIFlexItem Fill занимает остаток", c[2].AbsoluteSize, 180, 20)
	is("UIFlexItem Fill: следующий у края", c[3].AbsolutePosition, 250, 0)
	c[2]:ClearAllChildren()
	l.HorizontalFlex = EN.UIFlexAlignment.SpaceBetween
	is("HorizontalFlex SpaceBetween", c[2].AbsolutePosition, 125, 0)
	fr:Destroy()

	---------------------------------------------------------------- сетка
	fr = I("Frame", s, { Size = U(0, 230, 0, 100) })
	l = I("UIGridLayout", fr, { CellSize = U(0, 50, 0, 40), CellPadding = U(0, 10, 0, 6), SortOrder = EN.SortOrder.LayoutOrder })
	c = {}
	for i = 1, 6 do c[i] = I("Frame", fr, { LayoutOrder = i }) end
	is("сетка: размер ячейки", c[1].AbsoluteSize, 50, 40)
	is("сетка: пятая на второй строке", c[5].AbsolutePosition, 0, 46)
	is("сетка: AbsoluteContentSize", l.AbsoluteContentSize, 230, 86)
	l.FillDirectionMaxCells = 3
	is("сетка: не больше трёх в ряд", c[4].AbsolutePosition, 0, 46)
	fr:Destroy()

	---------------------------------------------------------------- размер по содержимому
	fr = I("Frame", s, { Size = U(0, 0, 0, 0), AutomaticSize = EN.AutomaticSize.XY, I("UIPadding", nil, { PaddingLeft = E.UDim.new(0, 7), PaddingRight = E.UDim.new(0, 3), PaddingTop = E.UDim.new(0, 2) }), I("UIListLayout", nil, { Padding = E.UDim.new(0, 4), SortOrder = EN.SortOrder.LayoutOrder }) })
	for i = 1, 3 do I("Frame", fr, { Size = U(0, 40 + i * 10, 0, 10) }) end
	is("AutomaticSize XY со списком и полями", fr.AbsoluteSize, 80, 40)
	fr.Size = U(0, 200, 0, 0)
	is("AutomaticSize не меньше Size", fr.AbsoluteSize, 200, 40)
	fr:Destroy()

	---------------------------------------------------------------- текст: известные замеры
	local ts = E.game:GetService("TextService")
	is("GetTextSize SourceSans 14", ts:GetTextSize("LABEL LABEL LABEL LABEL LABEL", 14, EN.Font.SourceSans, V2(1000, 1000)), 168, 14)
	is("GetTextSize Code 12", ts:GetTextSize("command line", 12, EN.Font.Code, V2(1000, 1000)), 72, 12)
	is("GetTextSize Code 18", ts:GetTextSize("command line", 18, EN.Font.Code, V2(1000, 1000)), 108, 18)
	local t = I("TextLabel", s, { Size = U(0, 0, 0, 0), AutomaticSize = EN.AutomaticSize.XY, Font = EN.Font.SourceSans, TextSize = 14, Text = "LABEL LABEL LABEL LABEL LABEL" })
	is("AutomaticSize по тексту", t.AbsoluteSize, 168, 14)
	t.RichText = true
	t.Text = "<b></b>LABEL <font color=\"#ff0000\">LABEL</font> LABEL LABEL LABEL"
	is("RichText: теги не занимают места", t.AbsoluteSize, 168, 14)
	eq("RichText: ContentText без тегов", t.ContentText, "LABEL LABEL LABEL LABEL LABEL")
	t.Text = "a<br/>b"
	eq("RichText: <br/> — новая строка", t.TextBounds.Y, 28)
	t.RichText, t.Text = false, "LABEL LABEL LABEL LABEL LABEL"
	t.TextWrapped, t.AutomaticSize, t.Size = true, EN.AutomaticSize.Y, U(0, 100, 0, 0)
	is("перенос строк: высота по тексту", t.AbsoluteSize, 100, 28)
	t.LineHeight = 1.5
	T.ok(t.AbsoluteSize.Y > 28, "LineHeight увеличивает высоту", t.AbsoluteSize.Y)
	t.LineHeight, t.AutomaticSize, t.Size = 1, EN.AutomaticSize.None, U(0, 100, 0, 14)
	T.ok(t.TextFits == false, "TextFits: две строки не влезли в одну")
	t.Size = U(0, 100, 0, 28)
	T.ok(t.TextFits == true, "TextFits: влезли")
	t.TextScaled, t.Text, t.Size = true, "I", U(0, 500, 0, 60)
	eq("TextScaled: по высоте", t.TextBounds.Y, 60)
	I("UITextSizeConstraint", t, { MaxTextSize = 20 })
	eq("UITextSizeConstraint", t.TextBounds.Y, 20)
	t:Destroy()

	---------------------------------------------------------------- прокрутка
	local sf = I("ScrollingFrame", s, { Size = U(0, 200, 0, 100), CanvasSize = U(0, 0, 0, 0), AutomaticCanvasSize = EN.AutomaticSize.Y, ScrollBarThickness = 10, BorderSizePixel = 0, VerticalScrollBarInset = EN.ScrollBarInset.ScrollBar, I("UIListLayout", nil, { SortOrder = EN.SortOrder.LayoutOrder }) })
	for i = 1, 5 do I("TextButton", sf, { Name = "b" .. i, Size = U(1, 0, 0, 50), LayoutOrder = i, Text = "" }) end
	eq("прокрутка: холст по содержимому", sf.AbsoluteCanvasSize.Y, 250)
	is("прокрутка: окно без полосы", sf.AbsoluteWindowSize, 190, 100)
	eq("прокрутка: дети по ширине окна", sf.b1.AbsoluteSize.X, 190)
	sf.CanvasPosition = V2(0, 1000)
	eq("прокрутка: CanvasPosition не дальше конца", sf.CanvasPosition.Y, 150)
	eq("прокрутка: дети сдвинуты", sf.b1.AbsolutePosition.Y, -150)
	sf.CanvasPosition = V2(0, 0)

	---------------------------------------------------------------- нажатия и наведение
	local hits = {}
	for i = 1, 5 do sf["b" .. i].Activated:Connect(function() hits[i] = (hits[i] or 0) + 1 end) end
	T.ok(M.click(sf.b1) and hits[1] == 1, "нажатие на кнопку")
	T.ok(not M.click(sf.b4) and not hits[4], "за краем прокрутки не нажимается")
	local cover = I("Frame", s, { Size = U(0, 60, 0, 60), Position = U(0, 70, 0, 0), ZIndex = 5 })
	T.ok(M.click(sf.b1), "рамка без Active нажатий не забирает")
	cover.Active = true
	T.ok(not M.click(sf.b1), "рамка с Active перекрывает")
	cover.ZIndex = 0
	T.ok(M.click(sf.b1), "ZIndex: рамка ниже не мешает")
	cover:Destroy()
	sf.b1.Visible = false
	T.ok(not M.click(sf.b1), "невидимая не нажимается")
	sf.b1.Visible = true
	local log = {}
	sf.b2.MouseEnter:Connect(function() table.insert(log, "in") end)
	sf.b2.MouseLeave:Connect(function() table.insert(log, "out") end)
	M.mouse(50, 58 + 75)
	M.mouse(60, 58 + 75)
	M.mouse(500, 500)
	eq("MouseEnter и MouseLeave по разу", table.concat(log, " "), "in out")
	local under = gui:GetGuiObjectsAtPosition(50, 75)
	T.ok(under[1] == sf.b2 and under[2] == sf, "GetGuiObjectsAtPosition: сверху вниз", #under)
	sf:Destroy()
	local order = {}
	local a = I("TextButton", s, { Size = U(0, 100, 0, 100), Text = "" })
	local ch = I("TextButton", a, { Size = U(1, 0, 1, 0), Text = "", ZIndex = -5 })
	a.Activated:Connect(function() table.insert(order, "parent") end)
	ch.Activated:Connect(function() table.insert(order, "child") end)
	M.click(ch)
	eq("Sibling: ребёнок всегда над родителем", table.concat(order, " "), "child")
	a:Destroy()
	-- перетаскивание держится на том, что InputObject один и тот же
	local box = I("Frame", s, { Size = U(0, 50, 0, 50), Active = true })
	local st
	local ended = false
	box.InputBegan:Connect(function(i)
		if i.UserInputType ~= EN.UserInputType.MouseButton1 then return end
		st = i
		i.Changed:Connect(function() if i.UserInputState == EN.UserInputState.End then ended = true end end)
	end)
	M.drag(box, V2(400, 400))
	T.ok(st and ended, "перетаскивание: тот же InputObject до отпускания")
	box:Destroy()

	---------------------------------------------------------------- события смены размера
	local par = I("Frame", s, { Size = U(0, 100, 0, 100) })
	local inner = I("Frame", par, { Size = U(0.5, 0, 1, 0) })
	local cnt = 0
	inner:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() cnt += 1 end)
	M.step()
	cnt = 0
	par.Size = U(0, 300, 0, 100)
	M.step()
	eq("сигнал AbsoluteSize ребёнка", cnt, 1)
	par.Size = U(0, 300, 0, 100)
	M.step()
	eq("без перемен сигнала нет", cnt, 1)
	par:Destroy()
	M.resize(800, 458)
	is("смена размера экрана", s.AbsoluteSize, 800, 400)
	M.resize(1000, 758)

	---------------------------------------------------------------- скорость: 3000 элементов
	local root = I("ScrollingFrame", s, { Size = U(1, 0, 1, 0), AutomaticCanvasSize = EN.AutomaticSize.Y, I("UIListLayout", nil, { SortOrder = EN.SortOrder.LayoutOrder }) })
	local rows = {}
	for i = 1, 600 do
		local r = I("Frame", root, { Size = U(1, 0, 0, 0), AutomaticSize = EN.AutomaticSize.Y, LayoutOrder = i, I("UIListLayout", nil, { FillDirection = EN.FillDirection.Horizontal }) })
		for j = 1, 4 do I("TextLabel", r, { Size = U(0.25, 0, 0, 0), AutomaticSize = EN.AutomaticSize.Y, TextWrapped = true, Text = `Строка {i}, столбец {j}: текст, который переносится` }) end
		rows[i] = r
	end
	local t0 = os.clock()
	local h = root.AbsoluteCanvasSize.Y
	local first = os.clock() - t0
	t0 = os.clock()
	for i = 1, 20 do
		rows[i * 30].TextLabel.Text = string.rep("длинный текст ", i)
		h = root.AbsoluteCanvasSize.Y
	end
	local again = (os.clock() - t0) / 20
	T.ok(h > 600 * 8, "холст посчитан", h)
	T.ok(first < 1, "3000 элементов: первый расчёт", first)
	T.ok(again < 0.05, "3000 элементов: одна перемена", again)
	print(string.format("3000 элементов: первый расчёт %.0f мс, одна перемена %.1f мс", first * 1000, again * 1000))
end)
T.finish("layout")
