-- Все возможности стенда на одном экране (без клиента): tools/gui.sh lab out.png 1600 900. Образец того, как писать сценарии на голых экземплярах.
return function(env)
	local g = env.screen("Demo")
	local C, U2, V2 = Color3.fromHex, UDim2.fromOffset, Vector2.new
	local function new(class, parent, props, kids)
		local i = Instance.new(class)
		if i:IsA("GuiObject") then i.BorderSizePixel = 0 end
		for k, v in props or {} do i[k] = v end
		for _, k in kids or {} do k.Parent = i end
		i.Parent = parent
		return i
	end
	local GOTHAM, MERRI = "rbxasset://fonts/families/GothamSSm.json", "rbxasset://fonts/families/Merriweather.json"
	local function text(parent, t, props)
		local i = new("TextLabel", parent, { BackgroundTransparency = 1, Text = t, TextSize = 14, TextColor3 = C("e8e2d0"), FontFace = Font.new(GOTHAM, Enum.FontWeight.Medium), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.fromScale(1, 1) })
		for k, v in props or {} do i[k] = v end
		return i
	end
	local function seq(...)
		local a, k = { ... }, {}
		for i, c in a do k[i] = ColorSequenceKeypoint.new((i - 1) / (#a - 1), C(c)) end
		return ColorSequence.new(k)
	end
	local back = new("Frame", g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("20242f", "0d0f14"), Rotation = 90 }) })
	local cols, w, h = 5, 304, 196
	local n = 0
	local function cell(title)
		local x, y = n % cols, n // cols
		n += 1
		local f = new("Frame", back, { Position = U2(12 + x * (w + 12), 66 + y * (h + 10)), Size = U2(w, h), BackgroundColor3 = C("1a1e28"), Name = title })
		new("UICorner", f)
		text(f, title, { Position = U2(8, 6), Size = UDim2.new(1, -16, 0, 14), TextSize = 12, TextColor3 = C("8b93a7") })
		return new("Frame", f, { Position = U2(8, 26), Size = UDim2.new(1, -16, 1, -34), BackgroundTransparency = 1 })
	end
	local Radius = function(r) return new("UICorner", nil, { CornerRadius = UDim.new(0, r) }) end

	local a = cell("UICorner, UIStroke")
	for i, j in { "Round", "Bevel", "Miter" } do new("Frame", a, { Position = U2(8 + (i - 1) * 60, 8), Size = U2(44, 40), BackgroundColor3 = C("3b4a6b") }, { new("UIStroke", nil, { Thickness = 5, Color = C("e8c37a"), LineJoinMode = Enum.LineJoinMode[j] }) }) end
	for i, p in { "Outer", "Center", "Inner" } do new("Frame", a, { Position = U2(196 + (i - 1) * 0, 8 + (i - 1) * 52), Size = U2(80, 34), BackgroundColor3 = C("3b4a6b"), BackgroundTransparency = 0.3 }, { Radius(10), new("UIStroke", nil, { Thickness = 4, Color = C("7ad0e8"), Transparency = 0.3, BorderStrokePosition = Enum.BorderStrokePosition[p] }) }) end
	new("Frame", a, { Position = U2(8, 70), Size = U2(80, 34), BackgroundColor3 = C("6b3b3b") }, { Radius(100), new("UIStroke", nil, { Thickness = 3, Color = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ff5a5a", "ffd35a", "5aff8c") }) }) })
	new("Frame", a, { Position = U2(104, 70), Size = U2(70, 34), BackgroundColor3 = C("3b6b4a") }, { new("UICorner", nil, { TopLeftRadius = UDim.new(0, 16), BottomRightRadius = UDim.new(0, 16), TopRightRadius = UDim.new(), BottomLeftRadius = UDim.new() }), new("UIStroke", nil, { Thickness = 1, Color = C("ffffff") }) })
	new("Frame", a, { Position = U2(8, 122), Size = U2(60, 24), BackgroundColor3 = C("ffffff"), BorderSizePixel = 2, BorderColor3 = C("e04040") })
	new("Frame", a, { Position = U2(96, 122), Size = U2(60, 24), BackgroundColor3 = C("333333") }, { new("UIStroke", nil, { Thickness = 2, Color = C("e04040"), BorderOffset = UDim.new(0, 4) }) })

	a = cell("UIGradient")
	for i, r in { 0, 45, 90, 180 } do new("Frame", a, { Position = U2((i - 1) * 72, 0), Size = U2(64, 40), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ff4d4d", "4d6bff"), Rotation = r }) }) end
	new("Frame", a, { Position = U2(0, 50), Size = U2(136, 30), BackgroundColor3 = C("ffd36b") }, { new("UIGradient", nil, { Transparency = NumberSequence.new(0, 1) }) })
	new("Frame", a, { Position = U2(148, 50), Size = U2(136, 30), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ff4d4d", "4d6bff"), Offset = V2(0.5, 0) }) })
	text(a, "Градиент на тексте", { Position = U2(0, 90), Size = U2(280, 28), TextSize = 26, TextColor3 = C("ffffff"), FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold), TextXAlignment = Enum.TextXAlignment.Center }):SetAttribute("x", 1)
	new("UIGradient", a:GetChildren()[#a:GetChildren()], { Color = seq("ffe9a8", "d08a2e"), Rotation = 90 })
	new("Frame", a, { Position = U2(0, 126), Size = U2(64, 32), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ffffff", "304070"), Type = Enum.GradientType.Radial }) })
	new("Frame", a, { Position = U2(76, 126), Size = U2(64, 32), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ffffff", "304070"), Type = Enum.GradientType.Conical }) })
	new("Frame", a, { Position = U2(152, 126), Size = U2(128, 32), BackgroundColor3 = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ffffff", "304070"), Scale = 0.25, TileMode = Enum.GradientTileMode.Mirror }) })

	a = cell("UIShadow, CanvasGroup")
	a.BackgroundTransparency, a.BackgroundColor3 = 0, C("8a94a8")
	new("Frame", a, { Position = U2(20, 16), Size = U2(90, 50), BackgroundColor3 = C("f0ead8") }, { Radius(10), new("UIShadow", nil, { BlurRadius = UDim.new(0, 16), Offset = U2(0, 6), Transparency = 0.4 }) })
	new("Frame", a, { Position = U2(150, 16), Size = U2(90, 50), BackgroundColor3 = C("f0ead8") }, { new("UIShadow", nil, { BlurRadius = UDim.new(0, 10), Inset = true, Transparency = 0.2 }) })
	local cg = new("CanvasGroup", a, { Position = U2(12, 84), Size = U2(120, 64), BackgroundColor3 = C("30406b"), GroupTransparency = 0.35 }, { Radius(20) })
	new("Frame", cg, { Position = U2(-10, 10), Size = U2(80, 20), BackgroundColor3 = C("e04040") })
	new("Frame", cg, { Position = U2(40, 20), Size = U2(120, 30), BackgroundColor3 = C("40e080") })
	local plain = new("Frame", a, { Position = U2(148, 84), Size = U2(120, 64), BackgroundColor3 = C("30406b"), ClipsDescendants = true }, { Radius(20) })
	new("Frame", plain, { Position = U2(-10, 10), Size = U2(80, 20), BackgroundColor3 = C("e04040") })
	new("Frame", plain, { Position = U2(40, 20), Size = U2(120, 60), BackgroundColor3 = C("40e080") })

	a = cell("Поворот, ZIndex, Path2D")
	local rot = new("Frame", a, { Position = U2(60, 50), AnchorPoint = V2(0.5, 0.5), Size = U2(90, 50), BackgroundColor3 = C("30406b"), Rotation = 20 }, { Radius(8), new("UIStroke", nil, { Color = C("ffffff"), Thickness = 2 }) })
	text(rot, "поворот", { TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
	for i, z in { 3, 2, 1 } do new("Frame", a, { Position = U2(130 + i * 14, 10 + i * 12), Size = U2(40, 40), BackgroundColor3 = C(({ "e04040", "40e080", "4060e0" })[i]), ZIndex = z }) end
	local p = new("Path2D", a, { Color3 = C("ffd36b"), Thickness = 3 })
	p:SetControlPoints({ Path2DControlPoint.new(U2(10, 140), U2(0, 0), U2(40, -60)), Path2DControlPoint.new(U2(120, 120), U2(-40, 40), U2(40, -40)), Path2DControlPoint.new(U2(270, 140), U2(-60, -40), U2(0, 0)) })
	local p2 = new("Path2D", a, { Color3 = C("7ad0e8"), Thickness = 4, Closed = true })
	p2:SetControlPoints({ Path2DControlPoint.new(U2(240, 20)), Path2DControlPoint.new(U2(276, 80)), Path2DControlPoint.new(U2(220, 70)) })

	a = cell("Картинки: Stretch Fit Crop Tile Slice, цвет")
	local IMG = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	for i, m in { "Stretch", "Fit", "Crop" } do new("ImageLabel", a, { Position = U2((i - 1) * 90, 0), Size = U2(80, 44), Image = IMG, ScaleType = Enum.ScaleType[m], BackgroundColor3 = C("30406b"), ImageColor3 = C(({ "ffffff", "ffd36b", "ffffff" })[i]) }) end
	new("ImageLabel", a, { Position = U2(0, 54), Size = U2(130, 50), Image = IMG, ScaleType = Enum.ScaleType.Tile, TileSize = U2(24, 24), BackgroundColor3 = C("30406b") })
	new("ImageLabel", a, { Position = U2(140, 54), Size = U2(130, 50), Image = "rbxasset://textures/ui/Controls/DefaultController/Thumbstick2.png", BackgroundTransparency = 1 })
	new("ImageLabel", a, { Position = U2(0, 112), Size = U2(130, 44), Image = "rbxasset://textures/ui/TopBar/iconBase.png", ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(10, 10, 34, 34), BackgroundTransparency = 1, ImageColor3 = C("7ad0e8") })
	new("ImageLabel", a, { Position = U2(140, 112), Size = U2(60, 44), Image = IMG, BackgroundColor3 = C("30406b"), ImageTransparency = 0 }, { Radius(12), new("UIGradient", nil, { Color = seq("ff4d4d", "4d6bff") }) })

	a = cell("UIListLayout: направления и flex")
	local function row(y, hh, o, sizes, flex)
		local f = new("Frame", a, { Position = U2(0, y), Size = UDim2.new(1, 0, 0, hh), BackgroundColor3 = C("0f1118") })
		local l = new("UIListLayout", f, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
		for k, v in o do l[k] = v end
		for i, s in sizes do
			local q = new("Frame", f, { Size = U2(s, 16), BackgroundColor3 = C(({ "e04040", "40e080", "4060e0", "e0c040", "a060e0" })[(i - 1) % 5 + 1]) })
			if flex and flex[i] then new("UIFlexItem", q, { FlexMode = Enum.UIFlexMode.Custom, GrowRatio = flex[i], ShrinkRatio = 1 }) end
		end
		return f
	end
	row(0, 20, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }, { 30, 40, 50 })
	row(24, 20, { HorizontalFlex = Enum.UIFlexAlignment.SpaceBetween }, { 30, 40, 50 })
	row(48, 20, { HorizontalFlex = Enum.UIFlexAlignment.Fill }, { 30, 40, 50 })
	row(72, 20, {}, { 30, 40, 50 }, { 1, nil, 2 })
	row(96, 60, { Wraps = true, HorizontalAlignment = Enum.HorizontalAlignment.Right }, { 60, 70, 80, 90, 50, 60, 70 })

	a = cell("UIGridLayout, прокрутка")
	local gr = new("Frame", a, { Size = U2(130, 160), BackgroundColor3 = C("0f1118") }, { new("UIGridLayout", nil, { CellSize = U2(28, 28), CellPadding = U2(4, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }), new("UIPadding", nil, { PaddingTop = UDim.new(0, 6) }) })
	for i = 1, 14 do new("TextLabel", gr, { Text = tostring(i), TextSize = 12, TextColor3 = C("ffffff"), BackgroundColor3 = C("30406b"), FontFace = Font.new(GOTHAM), LayoutOrder = i }) end
	local sf = new("ScrollingFrame", a, { Position = U2(144, 0), Size = U2(140, 160), BackgroundColor3 = C("0f1118"), ScrollBarThickness = 6, ScrollBarImageColor3 = C("ffd36b"), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar }, { new("UIListLayout", nil, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
	for i = 1, 20 do new("TextLabel", sf, { Size = UDim2.new(1, 0, 0, 22), Text = "Строка " .. i, TextSize = 12, TextColor3 = C("ffffff"), BackgroundColor3 = C("30406b"), FontFace = Font.new(GOTHAM), LayoutOrder = i }) end
	sf.CanvasPosition = V2(0, 90)

	a = cell("AutomaticSize, отступы, ограничения")
	local au = new("Frame", a, { AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C("30406b"), Size = U2(0, 0) }, { new("UIPadding", nil, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }), new("UIListLayout", nil, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }), Radius(6) })
	text(au, "Размер по тексту", { AutomaticSize = Enum.AutomaticSize.XY, Size = U2(0, 0) })
	text(au, "Перенос при ограничении ширины 200 пикселей", { AutomaticSize = Enum.AutomaticSize.XY, Size = U2(0, 0), TextWrapped = true, TextSize = 12, TextColor3 = C("ffd36b") })
	new("UISizeConstraint", au, { MaxSize = V2(200, math.huge) })
	new("Frame", a, { Position = U2(0, 90), Size = U2(120, 60), BackgroundColor3 = C("3b6b4a") }, { new("Frame", nil, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundColor3 = C("ffd36b") }, { new("UIAspectRatioConstraint", nil, { AspectRatio = 1 }) }) })
	local sc = new("Frame", a, { Position = U2(140, 90), Size = U2(60, 30), BackgroundColor3 = C("6b3b6b") }, { new("UIScale", nil, { Scale = 1.8 }), Radius(6), new("UIStroke", nil, { Color = C("ffffff") }) })
	text(sc, "×1.8", { TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })

	a = cell("RichText")
	text(a, 'Обычный <b>жирный</b> <i>курсив</i> <u>черта</u> <s>зачёркнут</s><br/><font color="#ff6b6b">цвет</font> <font size="22">крупный</font> <font size="10">мелкий</font> <font face="Merriweather" weight="700">Merriweather</font><br/><stroke color="#000000" thickness="2">обводка</stroke> <uc>заглавные</uc> <sc>Капитель</sc> <mark color="#4060e0" transparency="0.4">маркер</mark> &lt;тег&gt; <font transparency="0.6">бледный</font>', { RichText = true, TextWrapped = true, TextSize = 16 })
	a = cell("Перенос, усечение, выравнивание")
	text(a, "Много слов, которые не помещаются в одну строку и обрезаются", { Size = U2(280, 18), TextTruncate = Enum.TextTruncate.AtEnd })
	text(a, "Тот же текст в две строки с многоточием на последней видимой строке, остальное не видно совсем", { Position = U2(0, 22), Size = U2(280, 30), TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd })
	text(a, "справа, по центру высоты\nдве строки, LineHeight 1.4", { Position = U2(0, 58), Size = U2(280, 50), TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Center, LineHeight = 1.4, BackgroundTransparency = 0, BackgroundColor3 = C("0f1118") })
	text(a, "TextScaled", { Position = U2(0, 114), Size = U2(136, 44), TextScaled = true, BackgroundTransparency = 0, BackgroundColor3 = C("0f1118"), TextXAlignment = Enum.TextXAlignment.Center })
	text(a, "TextScaled длинный текст в несколько строк", { Position = U2(144, 114), Size = U2(136, 44), TextScaled = true, BackgroundTransparency = 0, BackgroundColor3 = C("0f1118"), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })

	a = cell("Обводка текста")
	text(a, "Contextual 2px", { TextSize = 24, FontFace = Font.new(MERRI, Enum.FontWeight.Bold), Size = U2(280, 30), TextColor3 = C("ffe9a8") })
	new("UIStroke", a:GetChildren()[1], { Thickness = 2, Color = C("5a1e0c") })
	text(a, "TextStroke", { Position = U2(0, 38), TextSize = 18, Size = U2(120, 24), TextStrokeTransparency = 0, TextStrokeColor3 = C("c04040") })
	local tb = text(a, "Border", { Position = U2(130, 38), TextSize = 14, Size = U2(80, 24), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
	new("UIStroke", tb, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = C("7ad0e8") })
	Radius(6).Parent = tb
	local ts = text(a, "Градиент в обводке", { Position = U2(0, 74), TextSize = 22, Size = U2(280, 30), FontFace = Font.new(GOTHAM, Enum.FontWeight.Heavy), TextColor3 = C("14161c") })
	new("UIStroke", ts, { Thickness = 2, Color = C("ffffff") }, { new("UIGradient", nil, { Color = seq("ff5a5a", "ffd35a", "5aff8c") }) })
	local tsh = text(a, "Тень текста", { Position = U2(0, 112), TextSize = 24, Size = U2(280, 30), FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold) })
	new("UIShadow", tsh, { Mode = Enum.ApplyShadowMode.Text, BlurRadius = UDim.new(0, 6), Offset = U2(0, 4), Transparency = 0.1 })

	a = cell("Шрифты")
	local y = 0
	for _, f in { { "GothamSSm", 400 }, { "GothamSSm", 800 }, { "Merriweather", 700 }, { "SourceSansPro", 400 }, { "Roboto", 500 }, { "RobotoMono", 400 }, { "Oswald", 600 }, { "FredokaOne", 400 }, { "Bangers", 400 } } do
		text(a, `{f[1]} {f[2]}: Клинок Бездны +15% AaGgQq`, { Position = U2(0, y), Size = U2(290, 16), FontFace = Font.new(`rbxasset://fonts/families/{f[1]}.json`, Enum.FontWeight[({ [400] = "Regular", [500] = "Medium", [600] = "SemiBold", [700] = "Bold", [800] = "ExtraBold" })[f[2]]]) })
		y += 18
	end

	a = cell("ViewportFrame, EditableImage")
	local vp = new("ViewportFrame", a, { Size = U2(130, 130), BackgroundColor3 = C("30406b") }, { Radius(12) })
	local cam = new("Camera", vp, { CFrame = CFrame.lookAt(Vector3.new(4, 3.4, 5), Vector3.new(0, 0, 0)), FieldOfView = 40 })
	vp.CurrentCamera = cam
	local function part(cf, size, c, mat, shape) return new("Part", vp, { CFrame = cf, Size = size, Color = C(c), Material = Enum.Material[mat], Shape = Enum.PartType[shape or "Block"], Anchored = true }) end
	part(CFrame.new(0, -1, 0), Vector3.new(3, 0.3, 3), "7a8a5a", "Grass")
	part(CFrame.new(0, 0, 0) * CFrame.Angles(0, 0.6, 0), Vector3.new(1.2, 1.6, 1.2), "8a5a3a", "Wood")
	part(CFrame.new(0, 1.2, 0), Vector3.new(0.9, 0.9, 0.9), "ff8a3a", "Neon", "Ball")
	local img = game:GetService("AssetService"):CreateEditableImage({ Size = V2(32, 32) })
	local buf = buffer.create(32 * 32 * 4)
	for i = 0, 1023 do buffer.writeu32(buf, i * 4, (i % 32) * 8 + (i // 32) * 8 * 256 + 128 * 65536 + 4278190080) end
	img:WritePixelsBuffer(V2(0, 0), V2(32, 32), buf)
	new("ImageLabel", a, { Position = U2(144, 0), Size = U2(64, 64), ImageContent = Content.fromObject(img) })
	new("ImageLabel", a, { Position = U2(216, 0), Size = U2(64, 64), ImageContent = Content.fromObject(img), ResampleMode = Enum.ResamplerMode.Pixelated })
	new("ImageLabel", a, { Position = U2(144, 72), Size = U2(64, 64), Image = "rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150", BackgroundColor3 = C("2a303e") }, { Radius(32) })

	a = cell("Поля и кнопки")
	new("TextBox", a, { Size = U2(200, 28), PlaceholderText = "Поле ввода", Text = "", TextSize = 14, BackgroundColor3 = C("0f1118"), TextColor3 = C("ffffff"), PlaceholderColor3 = C("7a8296"), FontFace = Font.new(GOTHAM), TextXAlignment = Enum.TextXAlignment.Left }, { new("UIPadding", nil, { PaddingLeft = UDim.new(0, 8) }), Radius(6) })
	new("TextButton", a, { Position = U2(0, 40), Size = U2(120, 32), Text = "Кнопка", TextSize = 16, BackgroundColor3 = C("ffffff"), TextColor3 = C("20160a"), FontFace = Font.new(GOTHAM, Enum.FontWeight.Bold) }, { Radius(8), new("UIGradient", nil, { Color = seq("ffe0a0", "c08a3a"), Rotation = 90 }), new("UIStroke", nil, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = C("fff0cc"), Transparency = 0.5 }) })
	text(a, "Старый стиль без настроек:", { Position = U2(0, 84), TextSize = 12, Size = U2(200, 14) })
	local old = Instance.new("TextButton")
	old.Position, old.Size, old.Parent = U2(4, 104), U2(100, 40), a
end
