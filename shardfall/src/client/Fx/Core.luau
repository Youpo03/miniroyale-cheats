--!nonstrict
--[[ Основа эффектов: запасы деталей, частиц, лучей, следов и огней, жизненный цикл, предел нагрузки. Рецепты — соседние файлы.
	local e = F.new(сек, появление, угасание) — эффект сам вернёт всё взятое, когда кончится; e.a — видимость 0..1 с появлением и угасанием
	e:part(форма, цвет, материал) · e:mesh(имя, цвет|nil, материал) — деталь из запаса; e:on(function(q, dt, e) … end) — каждый кадр, q = 0..1
	e:light(точка, цвет, радиус, яркость) · e:stream(вид, {at, rate, vol, …}) · e:beam(цвет, …) · e:trail(цвет, …) · e:stop(угасание)
	F.burst(вид, точка|CFrame, сколько, {c, s, v, dir, life, vol …}) — разовая вспышка частиц (виды — таблица P); 1–2 штуки не урезаются
	F.flash(точка, цвет, радиус, яркость, сек) — вспышка света · F.after(сек, fn) · F.snd · F.shake · F.y / F.lay — земля
Цвет частиц — строка "начало>середина>конец" из hex. F.k — насколько богато рисовать (свой герой 1, чужие меньше): ставит Vfx. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Kit = require(Ctl.Shared.Models.Kit)
local WorldMap = require(Ctl.Shared.Game.WorldMap)

local V, CF = Vector3.new, CFrame.new
local UP = Vector3.yAxis
local NEON = Enum.Material.Neon
local AWAY = CF(0, 9000, 0)
local floor, min, max, random = math.floor, math.min, math.max, math.random
local hex, seq = Kit.hex, Kit.seq

local F = { clock = 0, k = 1, q = 1, cap = 700, load = 0, maxLights = 6, low = false }

-- стихии: раскалённое ядро, основной, тёмный, глубина, дым
F.EL = {
	fire = { hot = "fff3b8", a = "ffa03a", b = "ff4f14", d = "8a1c06", smoke = "2c2220" },
	cold = { hot = "f2fcff", a = "a4e6ff", b = "46a4f4", d = "1d4f9e", smoke = "d4ecfa" },
	light = { hot = "ffffff", a = "ffef8a", b = "ffc93c", d = "8a6a10", smoke = "fff4c8" },
	void = { hot = "f6d8ff", a = "c070ff", b = "7a2af0", d = "1c0638", smoke = "3a1460" },
	phys = { hot = "ffffff", a = "e4e8f0", b = "b4bccc", d = "5a5f6c", smoke = "cbbda2" },
	holy = { hot = "fffbe6", a = "ffe48a", b = "ffb63a", d = "9a6410", smoke = "fff0c0" },
	poison = { hot = "eaffb0", a = "a6f04a", b = "4fae24", d = "1e4a10", smoke = "6a9a3a" },
	blood = { hot = "ffb0a8", a = "f0403c", b = "a81420", d = "4a060c", smoke = "6a1a1e" },
	heal = { hot = "f0ffe8", a = "9cf7a0", b = "44d070", d = "14703a", smoke = "d0ffd8" },
	sand = { hot = "fff4d8", a = "e8cc90", b = "b88c50", d = "5a4428", smoke = "d8c090" },
	arcane = { hot = "f4f0ff", a = "b8a4ff", b = "7a62f4", d = "2c1e78", smoke = "7a6ac0" },
}
--- Краски стихии (неизвестная — физическая).
function F.el(dt) return F.EL[dt] or F.EL.phys end

---------------------------------------------------------------- виды частиц
-- Поля — как у Kit.emitter, плюс bright, squash, shape, inn, surf. Размер указан для масштаба 1 (задаётся s в студах).
local FLAT = "VelocityPerpendicular"
local STREAK = "VelocityParallel"
local P = {
	-- свет
	glow = { tex = "implode", size = { 0.7, 1, 0.8 }, tr = { { 0, 0 }, { 0.35, 0.15 }, { 1, 1 } }, life = { 0.2, 0.26 }, speed = 0, bright = 1.5 },
	flare = { tex = "spark", size = { { 0, 0.35 }, { 0.3, 1 }, { 1, 0.1 } }, tr = { 0, 0, 0.6 }, life = { 0.16, 0.24 }, speed = 0, spin = { -160, 160 }, bright = 2 },
	mote = { tex = "implode", size = { { 0, 0 }, { 0.2, 0.26 }, { 0.7, 0.2 }, { 1, 0 } }, tr = { 0.1, 0.1, 0.6 }, life = { 0.8, 1.6 }, speed = { 0.6, 2.6 }, spread = 180, acc = V(0, 1.4, 0), drag = 0.7, bright = 2.4 },
	streak = { tex = "implode", face = STREAK, squash = 2.3, size = { { 0, 0.1 }, { 0.25, 0.55 }, { 1, 0.12 } }, tr = { 0.1, 0.2, 1 }, life = { 0.4, 0.85 }, speed = { 6, 15 }, spread = 3, rot = 0, bright = 2.2 },
	spark = { tex = "implode", face = STREAK, squash = { 1.7, 1.3, 0.2 }, size = { 0.5, 0.4, 0.05 }, tr = { 0, 0, 0.5 }, life = { 0.2, 0.5 }, speed = { 14, 38 }, spread = 75, rot = 0, acc = V(0, -36, 0), drag = 3, bright = 2.6 },
	ember = { tex = "implode", size = { 0.24, 0.28, 0.03 }, tr = { 0, 0.05, 0.8 }, life = { 0.6, 1.5 }, speed = { 3, 10 }, spread = 60, acc = V(0, 4, 0), drag = 1.7, bright = 2.6 },
	zap = { tex = "vortex", size = { 0.5, 1 }, tr = { 0, 0.4 }, life = { 0.06, 0.14 }, speed = 0, bright = 2.6 },
	-- на земле
	ring = { tex = "ring", face = FLAT, size = { { 0, 0.15 }, { 0.3, 0.68 }, { 1, 1 } }, tr = { { 0, 0 }, { 0.5, 0.3 }, { 1, 1 } }, life = 0.42, speed = 0.02, z = 0.3, bright = 1.8 },
	spot = { tex = "implode", face = FLAT, size = { 0.75, 1, 1 }, tr = { { 0, 0.1 }, { 0.3, 0.25 }, { 1, 1 } }, life = 0.55, speed = 0.02, z = 0.2, bright = 1.2 },
	scorch = { tex = "implode", face = FLAT, size = { 0.85, 1, 1 }, tr = { { 0, 0.15 }, { 0.55, 0.3 }, { 1, 1 } }, life = 2.4, speed = 0.02, z = 0.12, light = 0, c = "0c0808" },
	rune = { tex = "vortex", face = FLAT, size = { { 0, 0.5 }, { 0.25, 1 }, { 1, 1.08 } }, tr = { { 0, 0.4 }, { 0.2, 0 }, { 0.7, 0.2 }, { 1, 1 } }, life = 0.8, speed = 0.02, spin = 110, z = 0.3, bright = 2.4 },
	-- огонь и дым
	flame = { tex = "fire", size = { { 0, 0.3 }, { 0.3, 1 }, { 1, 0.12 } }, tr = { { 0, 0.3 }, { 0.2, 0 }, { 0.6, 0.25 }, { 1, 1 } }, life = { 0.3, 0.62 }, speed = { 2, 5.5 }, spread = 16, acc = V(0, 8, 0), rot = { -20, 20 }, spin = { -60, 60 }, light = 0.92, bright = 4 },
	core = { tex = "core", size = { { 0, 0.3 }, { 0.25, 0.85 }, { 1, 1.2 } }, tr = { { 0, 0 }, { 0.4, 0.15 }, { 1, 1 } }, life = { 0.3, 0.52 }, speed = { 1, 6 }, spread = 180, drag = 4, spin = { -90, 90 }, light = 0.7, bright = 1.7 },
	smoke = { tex = "smoke", size = { 0.45, 1, 1.4 }, tr = { { 0, 1 }, { 0.14, 0.1 }, { 0.5, 0.4 }, { 1, 1 } }, life = { 0.8, 1.6 }, speed = { 1, 4 }, spread = 50, drag = 1.8, acc = V(0, 3.4, 0), spin = { -35, 35 }, light = 0, influence = 0.5, c = "2e2622" },
	dust = { tex = "smoke", size = { 0.4, 1, 1.25 }, tr = { { 0, 0.6 }, { 0.12, 0.05 }, { 0.5, 0.4 }, { 1, 1 } }, life = { 0.45, 1 }, speed = { 4, 12 }, spread = 85, drag = 4.6, acc = V(0, 2, 0), spin = { -50, 50 }, light = 0.05, influence = 0.7, c = "d2c2a2" },
	mist = { tex = "smoke", size = { 0.5, 1, 1.4 }, tr = { { 0, 1 }, { 0.2, 0.15 }, { 0.6, 0.45 }, { 1, 1 } }, life = { 0.8, 1.7 }, speed = { 0.8, 4 }, spread = 85, drag = 2, spin = { -30, 30 }, light = 0.45, influence = 0.1, c = "cdeeff" },
	-- осколки и капли
	snow = { tex = "spark", size = { { 0, 0.1 }, { 0.2, 0.34 }, { 1, 0.05 } }, tr = { 0, 0.1, 0.9 }, life = { 0.5, 1.2 }, speed = { 2, 9 }, spread = 90, drag = 2.2, acc = V(0, -6, 0), spin = { -200, 200 }, bright = 1.9, c = "ffffff>a4e6ff" },
	drop = { tex = "implode", face = STREAK, squash = { 0.9, 0.5 }, size = { 0.42, 0.36, 0.1 }, tr = { 0, 0, 0.4 }, life = { 0.35, 0.75 }, speed = { 8, 20 }, spread = 60, rot = 0, acc = V(0, -58, 0), light = 0.1, influence = 0.2 },
	-- тьма
	dark = { tex = "implode", size = { 0.7, 1, 0.9 }, tr = { { 0, 0.3 }, { 0.3, 0 }, { 0.7, 0.1 }, { 1, 1 } }, life = { 0.35, 0.6 }, speed = { 0.5, 2.5 }, spread = 180, light = 0, c = "07000f" },
	wisp = { tex = "smoke", size = { { 0, 0.3 }, { 0.3, 1 }, { 1, 0.2 } }, tr = { { 0, 1 }, { 0.2, 0 }, { 0.6, 0.25 }, { 1, 1 } }, life = { 0.45, 0.9 }, speed = { 1, 4 }, spread = 180, spin = { 140, 320 }, light = 0.75, bright = 2.6, c = "d890ff>5a10c0" },
	suck = { tex = "implode", face = STREAK, squash = 2, size = { { 0, 0.1 }, { 0.4, 0.5 }, { 1, 0.1 } }, tr = { 0.7, 0.05, 0.2 }, life = { 0.4, 0.46 }, speed = 1, rot = 0, shape = "Sphere", inn = true, surf = true, bright = 2.2, c = "d890ff>7a2af0" },
}
F.P = P
for name, k in { smoke = 0.55, dust = 0.5, mist = 0.55, wisp = 0.45, core = 0.45, dark = 0.4, flame = 0.35, glow = 0.45 } do P[name].lift = k end
for _, p in P do
	p.lo = if type(p.life) == "table" then p.life[1] else p.life
	p.hi = if type(p.life) == "table" then p.life[2] else p.life
	p.v1 = if type(p.speed) == "table" then p.speed[1] else p.speed
	p.v2 = if type(p.speed) == "table" then p.speed[2] else p.speed
	p.c = p.c or "ffffff"
	p.sizes, p.rate, p.enabled, p.colors = {}, 0, false, { "ffffff", "ffffff" }
end

local colorCache, seqCache = {}, setmetatable({}, { __mode = "k" })
--- Цвета по строке "ffffff>ff8800>aa0000" (через равные доли).
local function colors(s: string): ColorSequence
	local r = colorCache[s]
	if not r then
		local list = string.split(s, ">")
		if #list == 1 then r = ColorSequence.new(hex(list[1])) else
			local k = {}
			for i, c in list do k[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), hex(c)) end
			r = ColorSequence.new(k)
		end
		colorCache[s] = r
	end
	return r
end
F.colors = colors
--- Последовательность чисел: таблица-описание запоминается по ссылке.
local function numbers(t): NumberSequence
	local r = seqCache[t]
	if not r then
		r = seq(t)
		seqCache[t] = r
	end
	return r
end

---------------------------------------------------------------- запасы
local home: Folder, anchor: BasePart
local pools: { [string]: any } = {}
local function take(key: string, make, arg)
	local p = pools[key]
	if not p then
		p = { free = {}, low = 0 }
		pools[key] = p
	end
	local free = p.free
	local n = #free
	if n == 0 then
		p.low = 0
		return make(arg)
	end
	local o = free[n]
	free[n] = nil
	if n - 1 < p.low then p.low = n - 1 end
	return o
end
local function give(key: string, o)
	local free = pools[key].free
	free[#free + 1] = o
end
local function kill(o)
	if typeof(o) == "Instance" then o:Destroy() else for _, i in o.all do i:Destroy() end end
end
local rests = {} -- узлы, у которых догорают частицы или следы: {когда, ключ, узел, сколько частиц}
local function rest(sec: number, key: string, o, n: number?)
	rests[#rests + 1] = { F.clock + sec, key, o, n or 0 }
	F.load += n or 0
end
-- что пролежало без дела весь промежуток (8 с), больше не нужно: убираем понемногу каждый кадр
local trimT = 0
local function trim(dt: number)
	trimT += dt
	if trimT > 8 then
		trimT = 0
		for _, p in pools do p.cut, p.low = p.low, #p.free end
	end
	local left = 6
	for _, p in pools do
		while (p.cut or 0) > 0 and left > 0 do
			local o = table.remove(p.free)
			p.cut -= 1
			if not o then p.cut = 0 break end
			kill(o)
			left -= 1
			p.low = min(p.low, #p.free)
		end
	end
end

local function newPart(shape: string) return Kit.part(home, Vector3.one, AWAY, "ffffff", NEON, { shape = shape, tr = 1, shadow = false }) end
-- Размер моделей из набора помним: приёмы меняют его под себя, а следующий должен получить модель как новую.
local natural: { [string]: Vector3 } = {}
local function newMesh(name: string)
	local p = Kit.mesh(home, name, AWAY, { color = "ffffff", mat = NEON, tr = 1, shadow = false })
	natural[name] = p.Size
	return p
end
local function newProp(name: string)
	local p = Kit.mesh(home, name, AWAY, { tr = 1, shadow = false })
	natural[name] = p.Size
	return p
end
local function attach(): Attachment
	local a = Instance.new("Attachment")
	a.Parent = anchor
	return a
end

---------------------------------------------------------------- частицы
local function newNode(name: string)
	local vol = string.sub(name, 1, 1) == "*"
	local p = P[if vol then string.sub(name, 2) else name]
	local at = if vol then newPart("Block") else attach()
	local em = Kit.emitter(at, p)
	if p.bright then em.Brightness = p.bright end
	if p.squash then em.Squash = seq(p.squash) end
	if p.shape then
		em.Shape = (Enum.ParticleEmitterShape :: any)[p.shape]
		if p.inn then em.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward end
		if p.surf then em.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface end
	end
	em.Rate = 10
	return { at = at, em = em, P = p, all = { at }, s = -1, v = 1, l = 1, sp = p.spread or 0, z = p.z or 0 }
end
local ZERO = Vector3.zero
local function paint(n, o)
	local em, p = n.em, n.P
	local c = o.c or p.c
	if n.c ~= c then
		n.c = c
		em.Color = colors(c)
	end
	local s = floor((o.s or 1) * 20 + 0.5) / 20
	if n.s ~= s then
		n.s = s
		local z = p.sizes[s]
		if not z then
			local k = {}
			local src = if type(p.size) == "table" then p.size else { p.size, p.size }
			for i, x in src do k[i] = if type(x) == "table" then { x[1], x[2] * s } else { (i - 1) / (#src - 1), x * s } end
			z = seq(k)
			p.sizes[s] = z
		end
		em.Size = z
	end
	local v = o.v or 1
	if n.v ~= v then
		n.v = v
		em.Speed = NumberRange.new(p.v1 * v, p.v2 * v)
	end
	local l = o.life or 1
	if n.l ~= l then
		n.l = l
		em.Lifetime = NumberRange.new(p.lo * l, p.hi * l)
	end
	local sp = o.spread or p.spread or 0
	if n.sp ~= sp then
		n.sp = sp
		em.SpreadAngle = Vector2.new(sp, sp)
	end
	local acc = o.acc or p.acc or ZERO
	if n.acc ~= acc then
		n.acc = acc
		em.Acceleration = acc
	end
	local drag = o.drag or p.drag or 0
	if n.drag ~= drag then
		n.drag = drag
		em.Drag = drag
	end
	local z = o.z or p.z or (if p.lift then s * p.lift else 0) -- крупные облака сдвинуты к камере, чтобы земля их не срезала
	if n.z ~= z then
		n.z = z
		em.ZOffset = z
	end
end
--- Во сколько раз ускорить частицы вида, чтобы самые быстрые пролетели len за свою жизнь.
function F.reach(name: string, len: number, drag: number?): number
	local p = P[name]
	local d = drag or p.drag or 0
	return len / (p.v2 * (if d > 0.01 then (1 - math.exp(-d * p.hi)) / d else p.hi))
end
--- Положение с «верхом» вдоль dir.
function F.aim(pos: Vector3, dir: Vector3): CFrame
	local u = if dir.Magnitude > 1e-4 then dir.Unit else UP
	local r = (if math.abs(u.Y) > 0.98 then Vector3.xAxis else UP):Cross(u).Unit
	return CFrame.fromMatrix(pos, r, u)
end
local function amount(n: number): number
	if n <= 2 then return if F.load > F.cap * 1.25 then 0 else n end
	n *= F.k * F.q
	local room = 1 - F.load / F.cap
	if room < 0.35 then n *= max(0, room / 0.35) end
	local i = floor(n)
	return if random() < n - i then i + 1 else i
end
local EMPTY = {}
--- Разовая вспышка: вид, точка или CFrame (частицы летят вдоль его верха), сколько, {c, s, v, life, spread, acc, dir, vol}.
function F.burst(name: string, at, n: number, o)
	o = o or EMPTY
	local count = amount(n)
	if count < 1 then return end
	local key = if o.vol or P[name].shape then "*" .. name else name
	local node = take(key, newNode, key)
	node.at.CFrame = if o.dir then F.aim(at, o.dir) elseif typeof(at) == "Vector3" then CF(at) else at
	if o.vol then node.at.Size = o.vol end
	paint(node, o)
	node.em:Emit(count)
	rest(P[name].hi * node.l + 0.1, key, node, count)
end

---------------------------------------------------------------- огни (не больше F.maxLights)
local lamps = {}
local function lampFor(w: number)
	local free, weak
	local used = 0
	for _, l in lamps do
		if l.w <= 0 then free = free or l else
			used += 1
			if not weak or l.w < weak.w then weak = l end
		end
	end
	if used >= F.maxLights then
		if not weak or weak.w >= w then return nil end
		weak.gen += 1
		return weak
	end
	if free then
		free.gen += 1
		return free
	end
	local at = attach()
	local l = { at = at, light = Kit.light(at, "ffffff", 10, 0), w = 0, gen = 0 }
	l.light.Enabled = false
	table.insert(lamps, l)
	return l
end
local function lampOff(l)
	l.w, l.life = 0, nil
	l.light.Enabled = false
end
local function lampOn(l, pos: Vector3, c, r: number, b: number)
	l.at.CFrame = CF(pos)
	l.light.Color, l.light.Range, l.light.Brightness = hex(c), min(r, 60), b
	l.light.Enabled = true
	l.w, l.b, l.t = b * F.k * (r / 20), b, 0
end
--- Короткая вспышка света.
function F.flash(pos: Vector3, c, r: number, b: number, life: number?)
	if F.maxLights < 1 then return end
	local l = lampFor(b * F.k * (r / 20))
	if not l then return end
	lampOn(l, pos, c, r, b)
	l.life = life or 0.3
end
local Lamp = {}
Lamp.__index = Lamp
--- Огонь эффекта: передвинуть; b — доля яркости.
function Lamp:set(pos: Vector3?, b: number?)
	local l = self.l
	if not l or l.gen ~= self.gen then return end
	if pos then l.at.CFrame = CF(pos) end
	if b then l.light.Brightness = l.b * b end
end

---------------------------------------------------------------- эффект
local live = {}
F.live = live
local E = {}
E.__index = E
--- Новый эффект на life секунд (math.huge — до stop). fin, fout — появление и угасание e.a.
function F.new(life: number, fin: number?, fout: number?)
	local e = setmetatable({ t = 0, life = life, fin = fin or 0, fout = fout or 0, a = if fin and fin > 0 then 0 else 1, k = F.k, own = {}, fns = {}, n = 0 }, E)
	live[#live + 1] = e
	return e
end
local function keep(e, key: string, o)
	e.own[e.n + 1], e.own[e.n + 2] = key, o
	e.n += 2
	return o
end
--- Деталь из запаса: Block Ball Cylinder Wedge. Пока не задан CFrame, её не видно.
function E:part(shape: string, c, mat: Enum.Material?, tr: number?): BasePart
	mat = mat or NEON
	local p = keep(self, "#" .. shape .. (mat :: any).Name, take("#" .. shape .. (mat :: any).Name, newPart, shape))
	if p.Material ~= mat then p.Material = mat end
	p.Color, p.Transparency = hex(c), tr or 0
	return p
end
--- Готовая модель из набора одним цветом; без цвета — со своей раскраской.
function E:mesh(name: string, c, mat: Enum.Material?, tr: number?): BasePart
	if not c then
		local q = keep(self, "=" .. name, take("=" .. name, newProp, name))
		q.Transparency = tr or 0
		if q.Size ~= natural[name] then q.Size = natural[name] end
		return q
	end
	mat = mat or NEON
	local key = "@" .. name .. (mat :: any).Name
	local p = keep(self, key, take(key, newMesh, name))
	if p.Size ~= natural[name] then p.Size = natural[name] end
	if p.Material ~= mat then p.Material = mat end
	p.Color, p.Transparency = hex(c), tr or 0
	return p
end
--- Каждый кадр: fn(q, dt, e), q — доля прожитого (у бесконечных — 0).
function E:on(fn)
	self.fns[#self.fns + 1] = fn
	return self
end
--- Непрерывный поток частиц. o: at, vol, rate и всё, что у burst. Возвращает узел: node.at.CFrame двигать, node.em.Rate менять.
function E:stream(name: string, o)
	local key = if o.vol or P[name].shape then "*" .. name else name
	local node = keep(self, key, take(key, newNode, key))
	if o.at then node.at.CFrame = if o.dir then F.aim(o.at, o.dir) elseif typeof(o.at) == "Vector3" then CF(o.at) else o.at end
	if o.vol then node.at.Size = o.vol end
	paint(node, o)
	local room = math.clamp((1 - F.load / F.cap) / 0.35, 0.15, 1)
	node.rate = (o.rate or 10) * self.k * F.q * room
	node.em.Rate = node.rate
	node.em.Enabled = true
	node.n = node.rate * P[name].hi * node.l * 0.8
	F.load += node.n
	node.on = true
	return node
end
--- Выключить поток раньше конца эффекта (частицы догорят).
function F.off(node)
	if node.on then
		node.on = false
		node.em.Enabled = false
		F.load -= node.n
	end
end
local function newBeam()
	local a0, a1 = attach(), attach()
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence, b.Enabled, b.TextureSpeed = a0, a1, true, 1, 0, false, 0
	b.Parent = anchor
	return { a0 = a0, a1 = a1, beam = b, all = { b, a0, a1 } }
end
local FULL = { 0, 0 }
--- Лента лицом к камере между a0 и a1 узла (двигать их CFrame; изгиб — вдоль оси X). o: tr, seg, c0, c1, tex, light, z, bright.
function E:beam(c: string, w0: number, w1: number?, o)
	o = o or EMPTY
	local n = keep(self, "beam", take("beam", newBeam))
	local b = n.beam
	b.Color, b.Transparency = colors(c), numbers(o.tr or FULL)
	b.Width0, b.Width1, b.Segments, b.CurveSize0, b.CurveSize1 = w0, w1 or w0, o.seg or 1, o.c0 or 0, o.c1 or 0
	b.LightEmission, b.ZOffset, b.Brightness = o.light or 1, o.z or 0, o.bright or 1
	local tex = if o.tex then Kit.TEX[o.tex] else ""
	if n.tex ~= tex then
		n.tex = tex
		b.Texture = tex
		b.TextureMode, b.TextureLength = Enum.TextureMode.Stretch, 1
	end
	b.Enabled = true
	return n
end
local function newTrail()
	local a0, a1 = attach(), attach()
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.LightEmission, t.LightInfluence, t.Enabled, t.MinLength = a0, a1, 1, 0, false, 0.05
	t.Parent = anchor
	return { a0 = a0, a1 = a1, trail = t, all = { t, a0, a1 } }
end
local FADE, TAPER = { 0.1, 1 }, { 1, 0 }
--- След между a0 и a1 узла (двигать их CFrame каждый кадр). p0, p1 — где он начинается. o: tr, w, light, bright, face.
function E:trail(c: string, life: number, p0: Vector3, p1: Vector3, o)
	o = o or EMPTY
	local n = keep(self, "trail", take("trail", newTrail))
	local t = n.trail
	n.a0.CFrame, n.a1.CFrame = CF(p0), CF(p1)
	t.Color, t.Transparency, t.WidthScale = colors(c), numbers(o.tr or FADE), numbers(o.w or TAPER)
	t.Lifetime, t.LightEmission, t.Brightness, t.FaceCamera = life, o.light or 1, o.bright or 1, o.face == true
	t:Clear()
	t.Enabled = true
	n.life = life
	return n
end
--- Огонь, который живёт вместе с эффектом: lamp:set(точка, доля яркости).
function E:light(pos: Vector3, c, r: number, b: number)
	local l = if F.maxLights > 0 then lampFor(b * self.k * (r / 20) * 1.2) else nil
	local h = setmetatable({ l = l, gen = l and l.gen }, Lamp)
	if l then
		lampOn(l, pos, c, r, b)
		l.life = nil
		self.lamps = self.lamps or {}
		table.insert(self.lamps, h)
	end
	return h
end
local function release(key: string, o)
	if typeof(o) == "Instance" then
		o.CFrame, o.Transparency = AWAY, 1
		give(key, o)
	elseif o.em then
		F.off(o)
		rest(P[if string.byte(key) == 42 then string.sub(key, 2) else key].hi * o.l + 0.1, key, o, 0)
	elseif o.trail then
		o.trail.Enabled = false
		rest(o.life + 0.1, key, o, 0)
	else
		o.beam.Enabled = false
		give(key, o)
	end
end
--- Вернуть деталь раньше конца эффекта.
function E:drop(o)
	for i = 2, self.n, 2 do
		if self.own[i] == o then
			release(self.own[i - 1], o)
			self.own[i - 1], self.own[i] = self.own[self.n - 1], self.own[self.n]
			self.own[self.n - 1], self.own[self.n] = nil, nil
			self.n -= 2
			return
		end
	end
end
local function finish(e)
	if e.dead then return end
	e.dead = true
	for i = 1, e.n, 2 do release(e.own[i], e.own[i + 1]) end
	table.clear(e.own)
	e.n = 0
	for _, h in e.lamps or EMPTY do if h.l.gen == h.gen then lampOff(h.l) end end
	if e.done then e.done(e) end
end
--- Закончить: сразу или с угасанием (e.a уходит в 0). Потоки частиц выключаются сразу.
function E:stop(fade: number?)
	if self.dead or self.over then return end
	fade = fade or 0
	self.over = true
	for i = 2, self.n, 2 do
		local o = self.own[i]
		if type(o) == "table" and o.em then F.off(o) end
	end
	self.a0, self.fout, self.life = self.a, fade, self.t + fade
	if self.stopped then self.stopped(self) end
	if fade <= 0 then self.life = self.t end
end

---------------------------------------------------------------- отложенное
local soon = {}
--- Выполнить через sec секунд (с тем же богатством рисунка).
function F.after(sec: number, fn)
	if sec <= 0 then fn() else soon[#soon + 1] = { F.clock + sec, fn, F.k } end
end

---------------------------------------------------------------- земля
--- Высота земли в точке; near — примерная высота (этаж).
function F.y(x: number, z: number, near: number?): number
	local D, W = Ctl.Dungeon, Ctl.World
	if D and D.info and D.height then return D.height(x, z) end -- под землёй пол ровный
	return W and W.ground and W.ground(x, z, near) or WorldMap.height(x, z) or near or 0
end
--- Точка на земле (h — приподнять).
function F.at(x: number, z: number, h: number?, near: number?): Vector3 return V(x, F.y(x, z, near) + (h or 0), z) end
--- Наклон земли вокруг точки: в подземелье — ровно.
function F.up(x: number, z: number, r: number?, near: number?): Vector3
	if Ctl.Dungeon and Ctl.Dungeon.info then return UP end
	r = max(r or 2, 1)
	local n = V(F.y(x - r, z, near) - F.y(x + r, z, near), 2 * r, F.y(x, z - r, near) - F.y(x, z + r, near)).Unit
	return if n.Y > 0.995 then UP else n
end
--- Положение «лежит на земле»: верх по склону, вперёд (−Z) — по yaw.
function F.lay(x: number, z: number, h: number?, r: number?, yaw: number?): CFrame
	local y = F.y(x, z)
	local up = F.up(x, z, r)
	local pos = V(x, y, z) + up * (h or 0.1)
	if up == UP then return CF(pos) * CFrame.Angles(0, yaw or 0, 0) end
	local fwd = V(-math.sin(yaw or 0), 0, -math.cos(yaw or 0))
	local right = fwd:Cross(up).Unit
	return CFrame.fromMatrix(pos, right, up)
end
--- Направление вперёд по yaw сервера.
function F.fwd(yaw: number): Vector3 return V(-math.sin(yaw), 0, -math.cos(yaw)) end

---------------------------------------------------------------- звук и камера
local said = {}
--- Звук не чаще раза в 0.05 с. at — точка или деталь.
function F.snd(name: string, at, o)
	local Au = Ctl.Audio
	if not Au or (said[name] or -1) > F.clock - 0.05 then return nil end
	said[name] = F.clock
	return Au.play(name, at, o)
end
--- Звук по стихии: F.cry("boom", "fire", точка).
local VOICE = { heal = "holy", arcane = "void" }
function F.cry(kind: string, dt: string, at, o) return F.snd(kind .. "_" .. (VOICE[dt] or dt), at, o) end
--- Где сейчас герой (или камера, если героя нет).
function F.me(): Vector3
	local H = Ctl.Hero
	local p = H and H.pos and H.pos()
	if p then return p end
	local ch = Ctl.player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root then return root.Position end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or ZERO
end
--- Тряска камеры: слабеет с расстоянием от точки.
function F.shake(p: number, sec: number, at: Vector3?, r: number?)
	local C = Ctl.Cam
	if not C or not C.shake then return end
	if at then p *= 1 - min(1, (at - F.me()).Magnitude / (r or 60)) end
	if p > 0.02 then C.shake(min(1, p), sec) end
end

---------------------------------------------------------------- цикл
local QUAL = { low = { 0.5, 260, 2 }, weak = { 0.7, 420, 4 }, auto = { 1, 700, 6 }, high = { 1.35, 1300, 8 } }
--- Качество: low | weak (слабое устройство) | auto | high — доля частиц, предел живых, огней.
function F.quality(name: string)
	local q = QUAL[name] or QUAL.auto
	if F.mode == name then return end
	F.mode, F.low = name, name == "low"
	F.q, F.cap, F.maxLights = q[1], q[2], q[3]
	for _, l in lamps do if l.w > 0 then lampOff(l) l.gen += 1 end end
end
function F.init()
	home = Ctl.folder("Vfx")
	anchor = Kit.part(home, Vector3.one * 0.2, CF(), "ffffff", nil, { tr = 1, shadow = false, name = "Anchor" })
	F.home, F.anchor = home, anchor
end
local function run(e, dt: number)
	e.t += dt
	local t, a = e.t, 1
	if e.over then
		a = if e.fout > 0 then e.a0 * max(0, (e.life - t) / e.fout) else 0
	else
		if t < e.fin then a = t / e.fin end
		if e.life - t < e.fout then a = min(a, max(0, (e.life - t) / e.fout)) end
	end
	e.a = a
	F.k = e.k
	local q = if e.life == math.huge then 0 else min(1, t / e.life)
	for _, f in e.fns do f(q, dt, e) end
end
function F.step(dt: number)
	F.clock += dt
	local now = F.clock
	for i = #soon, 1, -1 do
		local s = soon[i]
		if now >= s[1] then
			soon[i] = soon[#soon]
			soon[#soon] = nil
			F.k = s[3]
			Ctl.guard("Vfx.after", s[2])
		end
	end
	for i = #live, 1, -1 do
		local e = live[i]
		if e.dead or not Ctl.guard("Vfx эффект", run, e, dt) or e.t >= e.life then
			finish(e)
			live[i] = live[#live]
			live[#live] = nil
		end
	end
	F.k = 1
	for i = #rests, 1, -1 do
		local r = rests[i]
		if now >= r[1] then
			rests[i] = rests[#rests]
			rests[#rests] = nil
			F.load -= r[4]
			give(r[2], r[3])
		end
	end
	for _, l in lamps do
		if l.life then
			l.t += dt
			local k = 1 - l.t / l.life
			if k <= 0 then lampOff(l) else l.light.Brightness = l.b * k * k end
		end
	end
	trim(dt)
end
--- Убрать всё немедленно (выход из мира, смена места).
function F.clear()
	table.clear(soon)
	for i = #live, 1, -1 do
		finish(live[i])
		live[i] = nil
	end
end
--- Ничего не живёт и не догорает.
function F.idle(): boolean return #live == 0 and #rests == 0 and #soon == 0 end
return F
