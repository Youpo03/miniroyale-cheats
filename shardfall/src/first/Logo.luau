--!nonstrict
--[[ Знак игры, общий для загрузки и заставки. Собран из простых деталей, поэтому готов раньше всех моделей и картинок и ни от чего не зависит.
Logo.word(parent, {size, p, z}) — название золотом, по буквам изредка бежит блик → { frame, step(t) }
Logo.heart(parent, {s, p, z}) — расколотое Сердце мира с осколками вокруг → { frame, step(t) }
Logo.rain(parent, n, {size, z, tint}) — падающие осколки → { frame, step(dt) }
Logo.half(list, model, полуширина, высота, CFrame, светлый, тёмный, материал) — гранёная половина кристалла: list получает {деталь, CFrame}
Logo.glow(parent, {s, p, color, tr, z}) — мягкое пятно света · Logo.new(класс, parent, свойства) ]]
local C, U, V2, V3 = Color3.fromHex, UDim2.new, Vector2.new, Vector3.new
local CF, angles, pi, sin, cos = CFrame.new, CFrame.Angles, math.pi, math.sin, math.cos
local NAME = "SHARDFALL"
local FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)

local Logo = {}
local function new(class: string, parent, props)
	local i: any = Instance.new(class)
	for k, v in props do i[k] = v end
	i.Parent = parent
	return i
end
Logo.new = new
local function colors(list)
	local keys = {}
	for i, q in list do keys[i] = ColorSequenceKeypoint.new(q[1], C(q[2])) end
	return ColorSequence.new(keys)
end
local function fades(list)
	local keys = {}
	for i, q in list do keys[i] = NumberSequenceKeypoint.new(q[1], q[2]) end
	return NumberSequence.new(keys)
end
Logo.colors, Logo.fades = colors, fades

--- Круглое пятно света; если движок не умеет круглых переливов — ничего не рисуем, чтобы не вышло пятно с краями.
function Logo.glow(parent, o)
	local f = new("Frame", parent, { Name = "Glow", Size = o.s, Position = o.p or U(0.5, 0, 0.5, 0), AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C(o.color), BackgroundTransparency = o.tr or 0, BorderSizePixel = 0, ZIndex = o.z or 1 })
	local g = new("UIGradient", f, { Transparency = fades({ { 0, 0 }, { 0.35, 0.45 }, { 0.7, 0.88 }, { 1, 1 } }) })
	if not pcall(function() g.Type = Enum.GradientType.Elliptical end) then f.Visible = false end
	return f
end

---------------------------------------------------------------- название
function Logo.word(parent, o)
	local k = o.size
	local box = new("Frame", parent, { Name = "Word", Size = U(0, 0, 0, k * 1.3), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = V2(0.5, 0.5), Position = o.p, BackgroundTransparency = 1, ZIndex = o.z or 1 })
	local function row(dy: number, z: number, make)
		local r = new("Frame", box, { Size = U(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Position = U(0, 0, 0, dy), BackgroundTransparency = 1, ZIndex = z })
		new("UIListLayout", r, { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, k * 0.09) })
		for i = 1, #NAME do
			local t = new("TextLabel", r, { Text = string.sub(NAME, i, i), FontFace = FONT, TextSize = k, TextColor3 = Color3.new(1, 1, 1), Size = U(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = i })
			make(t, i)
		end
		return r
	end
	row(k * 0.07, 1, function(t) t.TextColor3, t.TextTransparency = C("000000"), 0.45 end)
	row(0, 2, function(t)
		new("UIStroke", t, { Color = C("2a1508"), Thickness = math.max(1.5, k * 0.028), Transparency = 0.05, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
		new("UIGradient", t, { Rotation = 90, Color = colors({ { 0, "fffaea" }, { 0.3, "fbe3ac" }, { 0.52, "e9bf74" }, { 0.56, "a8692f" }, { 0.75, "d9a357" }, { 1, "7d4c20" } }) })
	end)
	local shines = {}
	local top = row(0, 3, function(t, i) shines[i] = new("UIGradient", t, { Rotation = 25, Offset = V2(-2, 0), Transparency = fades({ { 0, 1 }, { 0.38, 1 }, { 0.5, 0.12 }, { 0.62, 1 }, { 1, 1 } }) }) end)
	top.Visible = false
	local api = { frame = box }
	function api.step(t: number)
		local q = (t % 7) / 1.5 -- блик раз в семь секунд
		local on = q < 1
		if top.Visible ~= on then top.Visible = on end
		if on then for i, g in shines do g.Offset = V2(q * (#NAME + 3) - i - 1, 0) end end
	end
	return api
end

---------------------------------------------------------------- Сердце мира
-- четырёхгранная половина кристалла: вершина на оси, a — полуширина, h — высота
local function half(list, model, a: number, h: number, at: CFrame, light: string, dark: string, mat)
	for i = 0, 3 do
		local p = new("CornerWedgePart", model, { Size = V3(a, h, a), Color = C(if i % 2 == 0 then light else dark), Material = mat, Anchored = true, CanCollide = false, CastShadow = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
		table.insert(list, { p, at * angles(0, i * pi / 2, 0) * CF(-a / 2, h / 2, a / 2) })
	end
end
Logo.half = half
function Logo.heart(parent, o)
	local vp = new("ViewportFrame", parent, { Name = "Heart", Size = o.s, Position = o.p, AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Ambient = C("8a78b0"), LightColor = C("fff0d8"), LightDirection = V3(0.5, -1, 0.7), ZIndex = o.z or 1 })
	local cam = new("Camera", vp, { FieldOfView = 30, CFrame = CFrame.lookAt(V3(0, 0.6, -14.5), V3(0, -0.1, 0)) })
	vp.CurrentCamera = cam
	local world = new("WorldModel", vp, {})
	local soft, neon = Enum.Material.SmoothPlastic, Enum.Material.Neon
	local flip = angles(pi, 0, 0)
	local main, bits = {}, {}
	half(main, world, 1.18, 2.35, CF(0.1, 0.24, 0) * angles(0, 0, -0.07), "cdb4ff", "8f6cf0", soft)
	half(main, world, 1.18, 2.75, CF(-0.08, -0.14, 0) * angles(0, 0, 0.05) * flip, "9a7af2", "5b3cc0", soft)
	half(main, world, 0.8, 0.62, CF(0, 0.02, 0), "ffdf9a", "ffdf9a", neon)
	half(main, world, 0.8, 0.62, flip, "ffdf9a", "ffdf9a", neon)
	local rng = Random.new(11)
	for i = 1, 9 do
		local s = rng:NextNumber(0.13, 0.3)
		local p = new("Part", world, { Size = V3(s, s * rng:NextNumber(2, 3.4), s), Color = C(({ "cdb4ff", "ffd894", "8f6cf0" })[i % 3 + 1]), Material = if i % 3 == 1 then neon else soft, Anchored = true, CanCollide = false, CastShadow = false })
		bits[i] = { p = p, r = rng:NextNumber(1.7, 2.7), y = rng:NextNumber(-2.1, 2), a = i * 2.4, w = rng:NextNumber(0.25, 0.5), tilt = angles(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.7, 0.7)) }
	end
	local api = { frame = vp }
	function api.step(t: number)
		local root = CF(0, sin(t * 0.9) * 0.1, 0) * angles(0, t * 0.45 + 0.5, 0)
		for _, q in main do q[1].CFrame = root * q[2] end
		for _, b in bits do
			local a = b.a + t * b.w
			b.p.CFrame = CF(cos(a) * b.r, b.y + sin(t * 0.8 + b.a) * 0.16, sin(a) * b.r) * angles(0, t * 0.7 + b.a, 0) * b.tilt
		end
	end
	api.step(0)
	return api
end

---------------------------------------------------------------- падающие осколки
local TINT = { "ffd894", "ffe9c0", "c9b0ff", "a584ff", "ff9a5a" }
function Logo.rain(parent, n: number, o)
	o = o or {}
	local box = new("Frame", parent, { Name = "Rain", Size = U(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = o.z or 1 })
	local rng = Random.new(5)
	local list, tint = {}, o.tint or TINT
	for i = 1, n do
		local far = rng:NextNumber() -- 0 — далеко: мельче, тусклее, медленнее
		local s = math.floor((2 + far * 5) * (o.size or 1) + 0.5)
		local f = new("Frame", box, { Size = U(0, s, 0, s), Rotation = 45, AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C(tint[rng:NextInteger(1, #tint)]), BackgroundTransparency = 0.72 - far * 0.5, BorderSizePixel = 0 })
		list[i] = { f = f, x = rng:NextNumber(), y = rng:NextNumber(), v = 0.012 + far * 0.03, w = rng:NextNumber(0.3, 0.9), k = rng:NextNumber(0.004, 0.014), ph = i * 1.7, spin = rng:NextNumber(-40, 40) }
	end
	local api = { frame = box }
	local t = 0
	function api.step(dt: number)
		t += dt
		for _, q in list do
			q.y += q.v * dt
			if q.y > 1.04 then q.y, q.x = -0.04, rng:NextNumber() end
			q.f.Position = U(q.x + sin(t * q.w + q.ph) * q.k, 0, q.y, 0)
			q.f.Rotation = 45 + t * q.spin
		end
	end
	api.step(0)
	return api
end
return Logo
