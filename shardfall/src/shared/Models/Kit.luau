--!nonstrict
--[[ Набор деталей: клонирует готовые модели из ReplicatedStorage.Assets.Kit и создаёт простые формы.
Любую модель можно заменить своей: положи MeshPart с тем же именем в Assets/Overrides.
Всё создаётся закреплённым и без столкновений; столкновения задаются явно (o.solid). ]]
local RS = game:GetService("ReplicatedStorage")
local Kit = {}

local M = Enum.Material
local folder, over
local function find(name: string)
	if not folder then
		local a = RS:WaitForChild("Assets")
		folder, over = a:FindFirstChild("Kit"), a:FindFirstChild("Overrides")
	end
	return over and over:FindFirstChild(name) or folder and folder:FindFirstChild(name)
end
Kit.find = find

local hexCache: { [string]: Color3 } = {}
--- Цвет из "rrggbb" или Color3.
function Kit.hex(c): Color3
	if typeof(c) == "Color3" then return c end
	local r = hexCache[c]
	if not r then
		r = Color3.fromHex(c)
		hexCache[c] = r
	end
	return r
end
local hex = Kit.hex
--- Светлее (k > 0) или темнее (k < 0).
function Kit.shade(c, k: number): Color3
	c = hex(c)
	return if k >= 0 then c:Lerp(Color3.new(1, 1, 1), k) else c:Lerp(Color3.new(0, 0, 0), -k)
end
function Kit.mix(a, b, t: number): Color3 return hex(a):Lerp(hex(b), t) end

function Kit.vec(c): Vector3
	c = hex(c)
	return Vector3.new(c.R, c.G, c.B)
end
local function setup(p, o)
	p.Anchored, p.CanTouch, p.CanCollide = true, false, o.solid == true
	p.CanQuery = o.query == true or o.solid == true
	if o.tr then p.Transparency = o.tr end
	if o.refl then p.Reflectance = o.refl end
	if o.shadow == false then p.CastShadow = false end
	if o.name then p.Name = o.name end
end

--- Простая форма. o: shape = Block|Ball|Cylinder|Wedge|Corner, tr, mat, shadow, solid, name
function Kit.part(parent, size: Vector3, cf: CFrame, color, mat, o)
	o = o or {}
	local s = o.shape
	local p
	if s == "Wedge" then p = Instance.new("WedgePart")
	elseif s == "Corner" then p = Instance.new("CornerWedgePart")
	else
		p = Instance.new("Part")
		if s then p.Shape = Enum.PartType[s] end
	end
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cf
	p.Color = hex(color)
	p.Material = mat or M.SmoothPlastic
	setup(p, o)
	p.Parent = parent
	return p
end

--[[ Готовая модель. o: s — множитель размера (число или Vector3), size — точный размер, color — перекрасить (тогда без текстуры),
tint — оттенок листвы (для моделей с SurfaceAppearance), tex — другая палитра, mat, tr, shadow, solid, name. Точка cf — центр модели; o.base = true — cf указывает на середину низа. ]]
function Kit.mesh(parent, name: string, cf: CFrame, o)
	o = o or {}
	local t = find(name)
	local p
	if t then p = t:Clone() else
		p = Instance.new("Part")
		p.Size = Vector3.one * 2
	end
	local size = o.size or (if o.s then t and t.Size * o.s or p.Size else p.Size)
	p.Size = size
	if o.color then
		if t then p.TextureID = "" end
		p.Color = hex(o.color)
		p.Material = o.mat or M.SmoothPlastic
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		if sa then sa:Destroy() end
	elseif o.mat then p.Material = o.mat end
	if o.tint or o.tex then
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		if o.tex then
			if sa then sa:Destroy() end
			if t then p.TextureID = o.tex end
		elseif sa then sa.Color = hex(o.tint) end
	end
	p.CFrame = if o.base then cf * CFrame.new(0, size.Y / 2, 0) else cf
	setup(p, o)
	p.Parent = parent
	return p
end
--[[ Модель с перекрашенной текстурой: tint — множитель цвета (Vector3, можно больше 1). MeshPart красить текстуру не умеет, поэтому SpecialMesh. ]]
function Kit.tinted(parent, name: string, cf: CFrame, size: Vector3, tint: Vector3?, o)
	local t = find(name)
	if not t or not t:IsA("MeshPart") or not tint then return Kit.mesh(parent, name, cf, { size = size }) end
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, Color3.new(1, 1, 1), M.SmoothPlastic
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.FileMesh
	m.MeshId, m.TextureId = t.MeshId, t.TextureID
	m.Scale = size / t.Size
	m.VertexColor = tint
	m.Parent = p
	setup(p, o or {})
	p.Name = name
	p.Parent = parent
	return p
end
--- Размер модели в наборе.
function Kit.size(name: string): Vector3
	local t = find(name)
	return if t then t.Size else Vector3.one * 2
end

--- Невидимая преграда.
function Kit.wall(parent, size: Vector3, cf: CFrame, name: string?)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanTouch, p.CastShadow = size, cf, 1, true, false, false
	p.Name = name or "Wall"
	p.Parent = parent
	return p
end

--- Брусок между двумя точками (в плоскости модели). w — толщина, d — глубина.
function Kit.seg(a: Vector3, b: Vector3, w: number, d: number?): (Vector3, CFrame)
	local v = b - a
	local up = v.Unit
	local x = if math.abs(up.X) > 0.99 then Vector3.zAxis else Vector3.xAxis
	local z = x:Cross(up).Unit
	x = up:Cross(z).Unit
	return Vector3.new(d or w, v.Magnitude, w), CFrame.fromMatrix((a + b) / 2, x, up, z)
end

function Kit.light(parent, color, range: number, brightness: number?, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = hex(color), range, brightness or 1.5, shadows == true
	l.Parent = parent
	return l
end

local TEX = "rbxasset://textures/particles/"
Kit.TEX = { fire = TEX .. "fire_main.dds", spark = TEX .. "sparkles_main.dds", smoke = TEX .. "smoke_main.dds", ember = TEX .. "fire_sparks_main.dds", glow = TEX .. "forcefield_glow_main.dds", vortex = TEX .. "forcefield_vortex_main.dds", ring = TEX .. "explosion01_shockwave_main.dds", core = TEX .. "explosion01_core_main.dds", implode = TEX .. "explosion01_implosion_main.dds" }
local function seq(v)
	if type(v) == "number" then return NumberSequence.new(v) end
	local k = {}
	for i, x in v do
		local t = if type(x) == "table" then x[1] else (i - 1) / (#v - 1)
		k[i] = NumberSequenceKeypoint.new(t, if type(x) == "table" then x[2] else x)
	end
	return NumberSequence.new(k)
end
Kit.seq = seq
local function range(v) return if type(v) == "table" then NumberRange.new(v[1], v[2]) else NumberRange.new(v) end
--[[ Частицы. o: tex (имя из Kit.TEX), color | colors {c1,c2}, size {…}, tr {…}, life, rate, speed, spread, acc {x,y,z}, rot, spin, light (0..1), drag, lock, face, enabled ]]
function Kit.emitter(parent, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = Kit.TEX[if o.tex == "glow" then "implode" else o.tex or "implode"] or o.tex -- у forcefield_glow почти нет непрозрачных точек: частиц не видно
	if o.colors then e.Color = ColorSequence.new(hex(o.colors[1]), hex(o.colors[2] or o.colors[1])) else e.Color = ColorSequence.new(hex(o.color or "ffffff")) end
	e.Size = seq(o.size or 1)
	e.Transparency = seq(o.tr or { 0.2, 1 })
	e.Lifetime = range(o.life or 1)
	e.Rate = o.rate or 10
	e.Speed = range(o.speed or 1)
	e.SpreadAngle = Vector2.new(o.spread or 0, o.spread or 0)
	if o.acc then e.Acceleration = if typeof(o.acc) == "Vector3" then o.acc else Vector3.new(o.acc[1], o.acc[2], o.acc[3]) end
	e.Rotation = range(o.rot or { 0, 360 })
	e.RotSpeed = range(o.spin or 0)
	e.LightEmission = o.light or 1
	e.LightInfluence = o.influence or 0
	if o.drag then e.Drag = o.drag end
	if o.lock then e.LockedToPart = true end
	if o.face then e.Orientation = Enum.ParticleOrientation[o.face] end
	if o.dir then e.EmissionDirection = Enum.NormalId[o.dir] end
	if o.z then e.ZOffset = o.z end
	if o.enabled == false then e.Enabled = false end
	if o.name then e.Name = o.name end
	e.Parent = parent
	return e
end
function Kit.attach(part, cf: CFrame?, name: string?)
	local a = Instance.new("Attachment")
	if cf then a.CFrame = cf end
	if name then a.Name = name end
	a.Parent = part
	return a
end
--- Огонь: пламя, искры и мерцающий свет. Возвращает деталь-носитель.
function Kit.flame(parent, cf: CFrame, s: number, color, o)
	o = o or {}
	local c = hex(color or "ff9a3a")
	local p = Kit.part(parent, Vector3.one * 0.2, cf, c, M.Neon, { tr = 1, shadow = false, name = "Flame" })
	Kit.emitter(p, { tex = "fire", colors = { c:Lerp(Color3.new(1, 1, 0.8), 0.45), c }, size = { { 0, 0.9 * s }, { 0.35, 1.5 * s }, { 1, 0.2 * s } }, tr = { { 0, 0.25 }, { 0.6, 0.45 }, { 1, 1 } }, life = { 0.4, 0.75 }, rate = o.rate or 16, speed = { 1.5 * s, 3 * s }, spread = 8, spin = { -60, 60 }, light = 0.9 })
	if o.sparks ~= false then Kit.emitter(p, { tex = "ember", color = c, size = { 0.7 * s, 0.1 }, life = { 0.8, 1.4 }, rate = 3, speed = { 2 * s, 4 * s }, spread = 25, light = 1 }) end
	if o.light ~= false then
		local l = Kit.light(p, c, o.range or 14 * s ^ 0.5, o.brightness or 1.6)
		l:SetAttribute("Flicker", true)
	end
	return p
end
return Kit
