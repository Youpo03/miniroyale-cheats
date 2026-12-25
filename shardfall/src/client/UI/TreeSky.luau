--!nonstrict
--[[ Звёздное небо древа умений: фон, узлы, пути, перемещение и приближение. Что взято и что в плане, решает окно (Windows/Tree).
  local sky = Sky.new(рамка, { w =, h = размер, left = сколько слева занято панелью, class = "mage", trove = Trove, cam = {x,y,k}?,
      jewel = fn(узел) → цвет камня|nil, tap = fn(id|nil, палец?), hover = fn(id|nil) })
  sky.paint(взято, хочу)          — перекрасить: взятые, добавленные планом, отданные к возврату
  sky.hot({id…}|nil)              — путь под курсором · sky.select(id|nil) — кольцо вокруг узла
  sky.marks({id…}|nil, цвет)      — найденное: кольца поверх затемнённого неба
  sky.fly(x, y, k, сек) · sky.go(id, k?) · sky.all(сек) · sky.home(сек) · sky.zoom(множитель, точка?)
  sky.burst({id…}) — вспышки новых узлов · sky.redraw(id) · sky.spot(id) → рамка на месте узла · sky.at(id) → точка в рамке
  sky.cover(рамка) — под этой рамкой узлы не ловят курсор · sky.step(dt) — каждый кадр, пока небо на виду
  sky.press(ключ, точка) / drag / release — палец или мышь (два ключа сразу — щипок)
  Sky.sprite(parent, "glow|cloud|start|big1|…", цвет, {s,p,a,z,tr}) — рисунки неба для других мест окна.
Двигается один контейнер. Узлы лежат кусками CELL×CELL: за краем экрана куски спрятаны, издалека узлы — точки, вблизи — со значками.
Рисунки узлов считаются при запуске в EditableImage; если он недоступен, узлы и пути — простые рамки. ]]
local AssetService = game:GetService("AssetService")
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui, Comp, Theme = require(script.Parent.Ui), require(script.Parent.Comp), require(script.Parent.Theme)
local Data, Loc = Ctl.Data, Ctl.Loc
local Tree = require(Ctl.Shared.Game.Tree)
local U, V2 = Ui.U, Ui.V2
local clamp, floor, ceil, max, min, sqrt, abs, exp, log = math.clamp, math.floor, math.ceil, math.max, math.min, math.sqrt, math.abs, math.exp, math.log

---------------------------------------------------------------- рисунки
local Art = { budget = 0.002 } -- сколько секунд кадра можно потратить на расчёт; открытое окно поднимает
local SIDE, PAD = 512, 3
local RECT = {} -- имя → { начало, размер } в общей картинке
local waiting = {}

local function cov(d: number): number return if d <= -0.5 then 1 elseif d >= 0.5 then 0 else 0.5 - d end
local function over(l: number, a: number, v: number, c: number): (number, number)
	if c <= 0 then return l, a end
	local n = a + (1 - a) * c
	return (l * a * (1 - c) + v * c) / n, n
end
local function hyp(x: number, y: number): number return sqrt(x * x + y * y) end
local function fade(d: number, w: number): number return clamp(1 - d / w, 0, 1) end
-- Каждая функция: точка от середины (x, y, расстояние r) → яркость, непрозрачность. Цвет потом даёт ImageColor3.
local function orb(R: number, w: number, lit: boolean)
	local Ri = R - w - 1.6
	return function(_, y, r)
		local l, a = if lit then 1 else 0, (if lit then 0.5 else 0.45) * fade(r - R, 5)
		if r < R + 1 then
			l, a = over(l, a, 0.82 - 0.2 * y / R, cov(r - R))
			l, a = over(l, a, 0.04, cov(r - R + w))
			l, a = over(l, a, if lit then 0.17 + 0.42 * (r / Ri) ^ 2 else 0.15 - 0.06 * y / R, cov(r - Ri))
		end
		return l, a
	end
end
local function big(lit: boolean)
	return function(x, y, r)
		local l, a = if lit then 1 else 0, 0.5 * fade(r - 38, 6)
		l, a = over(l, a, 0.88 - 0.2 * y / 38, cov(r - 38))
		l, a = over(l, a, 0.03, cov(r - 34.2))
		l, a = over(l, a, 0.62 - 0.15 * y / 38, cov(r - 32))
		l, a = over(l, a, if lit then 0.17 + 0.42 * (r / 30) ^ 2 else 0.14 - 0.05 * y / 38, cov(r - 30))
		local d = min(hyp(abs(x) - 38, y), hyp(x, abs(y) - 38))
		l, a = over(l, a, 0.03, cov(d - 6))
		return over(l, a, 1, cov(d - 4))
	end
end
local function key(lit: boolean)
	return function(x, y, r)
		local X, Y = abs(x), abs(y)
		local d = min((X + Y) * 0.70711, max(X, Y)) - 47 -- восьмиконечная звезда: ромб и квадрат вместе
		local l, a = if lit then 1 else 0, 0.5 * fade(d, 5)
		if d > 1 then return l, a end
		l, a = over(l, a, 0.88 - 0.16 * y / 66, cov(d))
		l, a = over(l, a, if lit then 0.34 else 0.11, cov(d + 3))
		l, a = over(l, a, 0.55, cov(abs(d + 6.5) - 0.8))
		l, a = over(l, a, 0.03, cov(r - 43.5))
		l, a = over(l, a, 0.96 - 0.15 * y / 42, cov(r - 41.5))
		l, a = over(l, a, 0.03, cov(r - 37.6))
		return over(l, a, if lit then 0.18 + 0.42 * (r / 36) ^ 2 else 0.14 - 0.05 * y / 36, cov(r - 36))
	end
end
local function gem(lit: boolean)
	return function(x, y)
		local X, Y = abs(x), abs(y)
		local d = (X + Y) * 0.70711 - 27
		local l, a = if lit then 1 else 0, 0.5 * fade(d, 5)
		l, a = over(l, a, 0.88 - 0.2 * y / 38, cov(d))
		l, a = over(l, a, 0.03, cov(d + 3.4))
		l, a = over(l, a, 0.55, cov(abs(d + 6) - 0.7))
		l, a = over(l, a, if lit then 0.3 else 0.1, cov(d + 7.6))
		local s = min(hyp(X - 38, Y), hyp(X, Y - 38))
		l, a = over(l, a, 0.03, cov(s - 5.4))
		return over(l, a, 1, cov(s - 3.6))
	end
end
local function start(x, y, r)
	local l, a = over(0, 0.4 * fade(r - 58, 5), 0.9 - 0.2 * y / 58, cov(r - 58))
	l, a = over(l, a, 0.03, cov(r - 54.5))
	if r > 43 and r < 54.5 then
		local t = math.atan2(y, x) % (math.pi / 12)
		l, a = over(l, a, 0.75, cov(math.sin(min(t, math.pi / 12 - t)) * r - 0.9) * cov(abs(r - 49.5) - 3))
	end
	l, a = over(l, a, 0.8, cov(r - 45))
	l, a = over(l, a, 0.03, cov(r - 42.6))
	return over(l, a, 0.13 - 0.05 * y / 42, cov(r - 41))
end
local noise = math.noise
local LIST = { -- имя, ширина, высота, рисунок, без зеркала?
	{ "cloud", 160, 160, function(x, y, r)
		local f = 1 - r / 80
		if f <= 0 then return 1, 0 end
		local n = noise(x * 0.021, y * 0.021, 3.7) * 0.9 + noise(x * 0.047 + 9, y * 0.047, 8.1) * 0.5 + noise(x * 0.1, y * 0.1 + 5, 1.3) * 0.28 + noise(x * 0.21, y * 0.21, 6.4) * 0.14
		return 1, f ^ 1.3 * (0.42 + n * 0.95)
	end, true },
	{ "key", 144, 144, key(false) }, { "key1", 144, 144, key(true) }, { "start", 128, 128, start, true },
	{ "glow", 96, 96, function(_, _, r) return 1, fade(r, 48) ^ 2.2 end },
	{ "ring", 96, 96, function(x, y, r)
		local u, v = max(abs(x), abs(y)), min(abs(x), abs(y))
		return 1, max(cov(abs(r - 41) - 1.5) * cov(11 - v), cov((v - (u - 34) * 0.55) * 0.876) * cov(u - 45))
	end },
	{ "wave", 96, 96, function(_, _, r) return 1, exp(-((r - 38) / 4.5) ^ 2) end },
	{ "big", 88, 88, big(false) }, { "big1", 88, 88, big(true) }, { "gem", 88, 88, gem(false) }, { "gem1", 88, 88, gem(true) },
	{ "small", 56, 56, orb(24, 3.4, false) }, { "small1", 56, 56, orb(24, 3.4, true) },
	{ "dot3", 44, 44, function(x, y, r)
		local q = sqrt(abs(x)) + sqrt(abs(y))
		return 1, max(clamp((4.4 - q) * 1.6 + 0.5, 0, 1), 0.9 * cov(abs(r - 11) - 1.2), 0.3 * fade(r, 22) ^ 1.5)
	end },
	{ "dot2", 32, 32, function(_, _, r) return 1, max(cov(abs(r - 9) - 1.6), cov(r - 4.2), 0.35 * fade(r, 16) ^ 1.5) end },
	{ "road", 32, 32, orb(12, 2.8, false) }, { "road1", 32, 32, orb(12, 2.8, true) },
	{ "dot", 24, 24, function(_, _, r) return 1, max(cov(r - 5.5), 0.42 * fade(r, 12) ^ 1.6) end },
	{ "beam", 8, 24, function(_, y) local t = abs(y) / 12 return 1, exp(-(t / 0.16) ^ 2) + 0.5 * (1 - t) ^ 2.4 end },
	{ "thread", 8, 4, function(_, y) return 1, if abs(y) < 1 then 1 else 0 end },
}
local function drawAtlas(img, rest)
	local x, y, row = 0, 0, 0
	for _, q in LIST do
		local w, h, fn = q[2], q[3], q[4]
		if x + w > SIDE then x, y, row = 0, y + row + PAD, 0 end
		local buf = buffer.create(w * h * 4)
		for j = 0, h - 1 do
			local cy = j + 0.5 - h / 2
			for i = 0, (if q[5] then w else w // 2) - 1 do
				local cx = i + 0.5 - w / 2
				local l, a = fn(cx, cy, sqrt(cx * cx + cy * cy))
				local px = floor(clamp(l, 0, 1) * 255 + 0.5) * 65793 + floor(clamp(a, 0, 1) * 255 + 0.5) * 16777216
				buffer.writeu32(buf, (j * w + i) * 4, px)
				if not q[5] then buffer.writeu32(buf, (j * w + w - 1 - i) * 4, px) end
			end
			rest()
		end
		img:WritePixelsBuffer(V2(x, y), V2(w, h), buf)
		RECT[q[1]] = { V2(x, y), V2(w, h) }
		x += w + PAD
		row = max(row, h)
	end
end
--- Плитка звёзд 256×256, края сходятся.
local function drawStars(img, rest)
	local T = 256
	local buf = buffer.create(T * T * 4)
	for i = 0, T * T - 1 do buffer.writeu32(buf, i * 4, 0xFFFFFF) end
	rest()
	local rnd = Random.new(11)
	local function spot(x, y, a) buffer.writeu8(buf, (y % T * T + x % T) * 4 + 3, max(buffer.readu8(buf, (y % T * T + x % T) * 4 + 3), floor(clamp(a, 0, 1) * 255))) end
	for _ = 1, 130 do
		local x, y, m = rnd:NextInteger(0, T - 1), rnd:NextInteger(0, T - 1), rnd:NextNumber() ^ 3
		local a = 0.22 + 0.78 * m
		spot(x, y, a)
		if m > 0.2 then for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do for s = 1, if m > 0.6 then 4 else 1 do spot(x + d[1] * s, y + d[2] * s, a * 0.55 / s) end end end
	end
	img:WritePixelsBuffer(V2(0, 0), V2(T, T), buf)
end
function Art.start()
	if Art.begun then return end
	Art.begun = true
	local ok, err = pcall(function()
		local img, sky = AssetService:CreateEditableImage({ Size = V2(SIDE, SIDE) }), AssetService:CreateEditableImage({ Size = V2(256, 256) })
		local t0 = os.clock()
		local function rest()
			if os.clock() - t0 > Art.budget then
				task.wait()
				t0 = os.clock()
			end
		end
		drawStars(sky, rest)
		drawAtlas(img, rest)
		Art.keep = { img, sky }
		Art.content, Art.sky = Content.fromObject(img), Content.fromObject(sky)
	end)
	Art.ready, Art.failed = true, not ok
	if not ok then warn("Древо: рисунки недоступны, показываю просто — " .. tostring(err)) end
	for _, fn in waiting do task.spawn(fn) end
	table.clear(waiting)
end
task.delay(8, Art.start) -- считаем заранее, пока игрок осматривается

local LINE = { thread = 0.5, beam = 0.28 } -- доля рисунка, занятая самой линией (для простых рамок)
local function label(parent, name: string?)
	local i = Instance.new("ImageLabel")
	if name then i.Name = name end
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.AnchorPoint = V2(0.5, 0.5)
	if Art.content then i.ImageContent = Art.content end
	i.Parent = parent
	return i
end
local function paint(i, name: string, c: Color3, tr: number?)
	local r = RECT[name]
	if not Art.failed then
		i.ImageRectOffset, i.ImageRectSize = r[1], r[2]
		i.ImageColor3, i.ImageTransparency = c, tr or 0
		return
	end
	if LINE[name] then
		i.BackgroundColor3, i.BackgroundTransparency = c, tr or 0
	elseif name ~= "glow" and name ~= "cloud" then
		if not i:FindFirstChildOfClass("UICorner") then Ui.corner(i).CornerRadius = UDim.new(1, 0) end
		local st = i:FindFirstChildOfClass("UIStroke") or Ui.stroke(i, c, 2)
		st.Color, st.Transparency = c, tr or 0
		local open = name == "ring" or name == "wave"
		i.BackgroundColor3 = if string.sub(name, 1, 3) == "dot" then c else Theme.shade(c, if string.sub(name, -1) == "1" then -0.55 else -0.85)
		i.BackgroundTransparency = if open then 1 else tr or 0
	end
end

---------------------------------------------------------------- цвета и размеры
local TINT = {
	{ "fire", "fire" }, { "ignite", "fire" }, { "burn", "fire" }, { "cold", "cold" }, { "chill", "cold" }, { "freeze", "cold" }, { "light", "light" }, { "shock", "light" }, { "void", "void" }, { "poison", "9be05a" }, { "bleed", "e8505a" },
	{ "elem", "8ae0d0" }, { "barrier", "barrier" }, { "mana", "manaHi" }, { "^mok", "manaHi" }, { "life", "hpHi" }, { "^vit", "f0b0a0" }, { "heal", "8ff0a0" }, { "leech", "ff5a6a" }, { "^lok", "ff5a6a" },
	{ "armour", "d8c49a" }, { "block", "e0c890" }, { "^dr", "d8c49a" }, { "thorn", "d0a080" }, { "evasion", "8fd06a" }, { "dodge", "8fd06a" }, { "mspd", "8fe0a0" }, { "crit", "ffcf4a" }, { "minion", "a8e0a0" },
	{ "totem", "e0b878" }, { "trap", "e0b878" }, { "aura", "ffe6a0" }, { "^res", "c0b0ff" }, { "^str", "e8785a" }, { "^dex", "8fd06a" }, { "^int", "6fa0ff" }, { "^attr", "f0d8a0" }, { "^w_", "e8c8a0" }, { "attack", "ff9a7a" }, { "spell", "a0b0ff" },
}
local tints = {}
local function statColor(id: string): Color3
	local c = tints[id]
	if not c then
		c = Theme.color("e0d8c8")
		for _, q in TINT do
			if string.find(id, q[1]) then
				c = Theme.color(q[2])
				break
			end
		end
		tints[id] = c
	end
	return c
end
local SECTOR = {} -- сектор → цвет класса
for _, c in Data.list.classes do SECTOR[if c.id == "wanderer" then -1 else c.angle // 60] = Theme.color(c.color) end
local GOLD, STEEL, DARK, WHITE = Theme.color("ffdf9a"), Theme.color("6a789f"), Theme.color("0e111a"), Color3.new(1, 1, 1)
local STATE = { lit = GOLD, add = Theme.color("7fe6ff"), del = Theme.color("ff6b5a"), hot = Theme.color("c8f4ff") }
local WIRE = { lit = Theme.color("ffd88a"), add = Theme.color("5fdcff"), del = Theme.color("e0503f"), hot = Theme.color("a8ecff"), open = Theme.color("9c8a62") }
local GLOW = { lit = Theme.color("ffb84a"), add = Theme.color("3ac0ff"), del = Theme.color("ff4a3a") }
local SIZE = { road = 19, small = 30, notable = 47, key = 92, socket = 48, start = 86 } -- поперечник рисунка вблизи, единиц древа
local PIC = { road = "road", small = "small", notable = "big", key = "key", socket = "gem", start = "start" }
local ICON = { small = 16, notable = 24, key = 34, socket = 20, start = 38 }
local FAR = { road = { "dot", 5.5, 15 }, small = { "dot", 8, 24 }, notable = { "dot2", 15, 46 }, key = { "dot3", 29, 92 }, socket = { "dot2", 13, 38 }, start = { "start", 30, 86 } } -- издалека: рисунок, точек экрана, не меньше единиц древа

local R, CELL, GRID = 1780, 445, 130 -- половина стороны полотна; сторона куска; ячейка для поиска узла под курсором
local NEAR = 0.66 -- точек экрана на единицу древа: с этого приближения видны значки

local Sky = { statColor = statColor }
function Sky.whenReady(fn)
	if Art.ready then return fn() end
	Art.budget = 0.009
	table.insert(waiting, fn)
	task.spawn(Art.start)
end
--- Рисунок неба в любом месте окна (когда рисунки готовы).
function Sky.sprite(parent, name: string, color, o)
	o = o or {}
	local i = label(parent, o.name)
	Ui.style(i, { s = o.s, p = o.p, a = o.a or "c", z = o.z, o = o.o, rot = o.rot })
	local c = Theme.color(color)
	Sky.whenReady(function()
		if Art.content then i.ImageContent = Art.content end
		paint(i, name, c, o.tr)
	end)
	return i
end

function Sky.new(parent, o)
	local W, H, small = o.w, o.h, Ui.compact
	local class = o.class
	local begin = Tree.starts[class]
	local own = Theme.color(Data.classes[class].color)
	local rich = Ctl.State.setting("quality", "auto") ~= "low"
	local cx, cy = (W + (o.left or 0)) / 2, H / 2 -- середина свободной части
	local lo = min((W - (o.left or 0)) / (R * 2), H / (R * 2))
	local hi = if Ui.touch or small then 1.9 else 1.7
	local cam = o.cam or { 0, 0, lo }
	local x, y, k = cam[1], cam[2], clamp(cam[3], lo, hi)
	local api: any = {}
	local taken, want, hot, hotE = {}, {}, {}, {}

	local view = Ui.frame(parent, { name = "Sky", s = U(1, 0, 1, 0), bg = "ffffff", clip = true, active = true })
	Ui.grad(view, { "0c1122", "070912", "05060b" }, 90)
	api.view = view
	-- звёзды в две глубины: дальние почти стоят, ближние плывут быстрее
	local stars = {}
	for i, q in { { 256, 0.12, "8fa4d8", 0.45 }, { 372, 0.3, "e6ecff", 0.25 } } do
		if Art.sky then
			local s = Ui.new("ImageLabel", view, { name = "Stars", s = U(1, q[1] * 2, 1, q[1] * 2), z = i })
			s.ImageContent, s.ImageColor3, s.ImageTransparency = Art.sky, Theme.color(q[3]), q[4]
			s.ScaleType, s.TileSize = Enum.ScaleType.Tile, U(0, q[1], 0, q[1])
			table.insert(stars, { s, q[1], q[2] })
		end
	end
	local world = Ui.frame(view, { name = "World", s = U(0, R * 2, 0, R * 2), z = 3 })
	local scale = Instance.new("UIScale")
	scale.Parent = world
	local function layer(z: number) return Ui.frame(world, { s = U(1, 0, 1, 0), z = z }) end
	local mist, wires, glows, stones = layer(1), layer(2), layer(3), layer(4)
	local veil = Ui.frame(world, { s = U(3, 0, 3, 0), a = "c", bg = "04060d", tr = 0.4, z = 5, vis = false })
	local top = layer(6)

	-- туманности классов и круги звёздного атласа
	for _, c in Data.list.classes do
		local mid = c.id == "wanderer"
		local a, r = math.rad(c.angle), if mid then 0 else 980
		local px, py = R + r * math.cos(a), R - r * math.sin(a)
		local mine = c.id == class
		local col = Theme.color(c.color)
		local g = label(mist)
		g.Position, g.Size, g.Rotation = U(0, px, 0, py), U(0, if mid then 1100 else 1900, 0, if mid then 1100 else 1900), c.angle
		paint(g, "cloud", col, if mine then 0.6 else 0.76)
		local e = label(mist)
		e.Position, e.Size = U(0, px, 0, py), U(0, if mid then 700 else 1500, 0, if mid then 700 else 1500)
		paint(e, "glow", col, if mine then 0.8 else 0.88)
		if not mid then Comp.icon(mist, "class_" .. c.id, { size = 430, a = V2(0.5, 0.5), p = U(0, R + 1120 * math.cos(a), 0, R - 1120 * math.sin(a)), color = col, tr = if mine then 0.9 else 0.945, z = 2 }) end
	end
	for _, q in { { 1752, 2, 0.72 }, { 1722, 1, 0.82 }, { 148, 1.5, 0.75 } } do
		local c = Ui.frame(mist, { s = U(0, q[1] * 2, 0, q[1] * 2), a = "c", z = 2 })
		Ui.corner(c).CornerRadius = UDim.new(1, 0)
		Ui.stroke(c, "gold", q[2] * (if small then 3 else 1.6), q[3])
	end

	---------------------------------------------------------------- узлы, пути, куски
	local info, wire, chunks, grid = {}, {}, {}, {}
	local byCell = {}
	local function chunkAt(px, py)
		local i, j = clamp((px + R) // CELL, 0, 7), clamp((py + R) // CELL, 0, 7)
		local ch = byCell[i * 8 + j]
		if not ch then
			ch = { x = i * CELL, y = j * CELL, nodes = {}, wires = {}, vis = false }
			byCell[i * 8 + j] = ch
			table.insert(chunks, ch)
		end
		return ch
	end
	for _, n in Tree.list do
		local d: any = { n = n, st = "idle", ch = chunkAt(n.x, n.y), wires = {}, tint = SECTOR[n.sector] or own }
		local id = n.mods[1] and n.mods[1][1]
		if n.kind == "road" then d.color = statColor(id)
		elseif n.kind == "key" then d.color, d.icon = Theme.color("ffe6c0"):Lerp(d.tint, 0.35), n.icon
		elseif n.kind == "start" then d.color, d.icon = Theme.color(Data.classes[n.class].color), "class_" .. n.class
		elseif n.kind ~= "socket" then d.color, d.icon = statColor(id), "stat_" .. id end
		info[n.id] = d
		table.insert(d.ch.nodes, d)
		local g = ((n.x + R) // GRID) * 100 + (n.y + R) // GRID
		grid[g] = grid[g] or {}
		table.insert(grid[g], n)
	end
	for _, q in Tree.edges do
		local a, b = Tree.nodes[q[1]], Tree.nodes[q[2]]
		local mx, my = (a.x + b.x) / 2, (a.y + b.y) / 2
		local e = { a = q[1], b = q[2], x = mx, y = my, len = hyp(b.x - a.x, b.y - a.y), rot = math.deg(math.atan2(b.y - a.y, b.x - a.x)), st = "idle", ch = chunkAt(mx, my) }
		e.tint = Theme.color("3a4668"):Lerp(info[q[1]].tint, 0.2)
		table.insert(e.ch.wires, e)
		table.insert(wire, e)
		table.insert(info[q[1]].wires, e)
		table.insert(info[q[2]].wires, e)
	end
	-- собираем от своего угла наружу
	local home = Tree.nodes[begin]
	for _, ch in chunks do ch.far = hyp(ch.x + CELL / 2 - R - home.x, ch.y + CELL / 2 - R - home.y) end
	table.sort(chunks, function(p, q) return p.far < q.far end)

	local LOD, unit = -1, nil -- 0 — вблизи; дальше ступени, unit — единиц древа на точку экрана
	local stale = true
	local function drawGlow(d)
		local kind, st = d.n.kind, d.st
		local c = GLOW[st] or kind == "key" and d.tint or nil
		if kind == "start" then c = if d.n.id == begin then own else nil end
		if not c then
			if d.glow then d.glow.Visible = false end
			return
		end
		local g = d.glow
		if not g then
			g = label(glows)
			g.Position = U(0, d.n.x + R, 0, d.n.y + R)
			d.glow = g
		end
		g.Visible = true
		local s = SIZE[kind] * (if kind == "start" then 2.6 else 2)
		if unit then s = max(s, (if kind == "road" then 11 elseif kind == "small" then 15 elseif kind == "start" then 60 else 26) * unit) end
		g.Size = U(0, s, 0, s)
		paint(g, "glow", c, if GLOW[st] and kind ~= "start" then 0.25 else 0.5)
	end
	local function drawNode(d)
		local i, n, st = d.img, d.n, d.st
		local kind = n.kind
		local on = st == "lit" or st == "add"
		local c = STATE[st]
		if kind == "road" then
			c = if st == "lit" then d.color:Lerp(GOLD, 0.55) else c or d.color:Lerp(STEEL, if st == "open" then 0.15 else 0.55)
		elseif kind == "start" then c = if st == "lit" then d.color:Lerp(WHITE, 0.35) else d.color:Lerp(DARK, 0.35)
		elseif not c then
			local rare = kind ~= "small"
			c = STEEL:Lerp(d.tint, if rare then 0.55 else 0.28)
			c = if st == "open" then c:Lerp(GOLD, 0.6) elseif rare then c:Lerp(WHITE, 0.12) else c
		end
		if unit then
			local q = FAR[kind]
			local s = max(q[3], q[2] * unit) * (if on and kind ~= "start" then 1.3 else 1)
			i.Size = U(0, s, 0, s)
			paint(i, q[1], c, if on or STATE[st] or kind == "key" or kind == "start" then 0 elseif st == "open" then 0.1 elseif kind == "road" then 0.45 else 0.22)
			if kind == "start" then
				-- знаки классов видны с любой высоты
				if not d.pic then d.pic = Comp.icon(i, d.icon, { size = 10, a = "c", z = 2 }) end
				local w = floor(s * 0.5)
				d.pic.Size, d.pic.Visible, d.pic.ImageColor3 = U(0, w, 0, w), true, d.color:Lerp(WHITE, if on then 0.5 else 0.15)
			elseif d.pic then d.pic.Visible = false end
			if on and Art.failed ~= true then i.ImageColor3 = c:Lerp(WHITE, 0.25) elseif st == "idle" and kind ~= "start" and Art.failed ~= true then i.ImageColor3 = c:Lerp(WHITE, 0.14) end
		else
			local s = SIZE[kind]
			i.Size = U(0, s, 0, s)
			paint(i, if kind == "start" then "start" else PIC[kind] .. (if on then "1" else ""), c)
			local icon, col = d.icon, d.color
			if kind == "socket" then
				col = o.jewel and o.jewel(n.id)
				icon = if col then "kind_jewel" else "plus"
				col = if col then Theme.color(col) else STEEL
			end
			if icon then
				if not d.pic then d.pic = Comp.icon(i, icon, { size = ICON[kind], a = "c", z = 2 }) elseif kind == "socket" then Ctl.Icons.set(d.pic, icon) end
				d.pic.Visible = true
				if kind == "start" then d.pic.Size = U(0, ICON.start, 0, ICON.start) end
				d.pic.ImageColor3 = if on then col:Lerp(WHITE, 0.25) elseif st == "del" then col:Lerp(DARK, 0.4) elseif st == "open" or st == "hot" then col else col:Lerp(DARK, if kind == "small" then 0.4 else 0.22)
			end
		end
	end
	local function drawWire(e)
		local st, i, u = e.st, e.img, unit or 0
		local hotOne = WIRE[st] ~= nil and st ~= "open"
		local h = if hotOne then max(15, 9 * u) else max(4.4, 2.5 * u)
		local pic = if hotOne then "beam" else "thread"
		if Art.failed then h *= LINE[pic] end
		i.Size = U(0, e.len, 0, h)
		i.ZIndex = if hotOne then 3 elseif st == "open" then 2 else 1
		paint(i, pic, WIRE[st] or e.tint, if st == "hot" then 0.25 elseif st == "idle" then 0.12 else 0)
	end
	local function buildChunk(ch)
		ch.wf = Ui.frame(wires, { s = U(0, CELL, 0, CELL), p = U(0, ch.x, 0, ch.y), vis = ch.vis })
		ch.nf = Ui.frame(stones, { s = U(0, CELL, 0, CELL), p = U(0, ch.x, 0, ch.y), vis = ch.vis })
		for _, e in ch.wires do
			local i = label(ch.wf)
			i.Position, i.Rotation = U(0, e.x + R - ch.x, 0, e.y + R - ch.y), e.rot
			e.img = i
		end
		for _, d in ch.nodes do
			local i = label(ch.nf, d.n.id)
			i.Position = U(0, d.n.x + R - ch.x, 0, d.n.y + R - ch.y)
			d.img = i
		end
		ch.built = true
	end
	--- Достроить и перерисовать видимые куски, не дольше budget секунд за кадр; остальные собрать впрок.
	local function work(budget: number)
		if not stale then return end
		local t0 = os.clock()
		for _, ch in chunks do
			if ch.vis and ch.lod ~= LOD then
				if not ch.built then buildChunk(ch) end
				ch.lod = LOD
				for _, d in ch.nodes do
					drawNode(d)
					drawGlow(d)
				end
				for _, e in ch.wires do drawWire(e) end
				if os.clock() - t0 > budget then return end
			end
		end
		for _, ch in chunks do
			if not ch.built then
				buildChunk(ch)
				if os.clock() - t0 > budget * 0.4 then return end
			end
		end
		stale = false
	end
	api.work = work

	---------------------------------------------------------------- кольца: выбранное и найденное
	local cur = label(top)
	cur.Visible = false
	paint(cur, "ring", Theme.color("e8fbff"))
	local picked = nil
	local marks, markColor = {}, nil
	local function fitRing(i, n, m: number, far: number)
		local s = SIZE[n.kind] * m
		if unit then s = max(s, far * unit) end
		i.Size = U(0, s, 0, s)
	end
	local function drawMarks()
		if picked then fitRing(cur, Tree.nodes[picked], 1.55, 30) end
		for _, m in marks do
			fitRing(m[1], m[3], 1.35, 15)
			fitRing(m[2], m[3], 2.6, 34)
		end
	end
	function api.select(id: string?)
		picked = id
		cur.Visible = id ~= nil
		if id then
			local n = Tree.nodes[id]
			cur.Position = U(0, n.x + R, 0, n.y + R)
			fitRing(cur, n, 1.55, 30)
		end
	end
	function api.marks(list, color, keep: boolean?)
		for _, m in marks do
			m[1]:Destroy()
			m[2]:Destroy()
		end
		table.clear(marks)
		veil.Visible = list ~= nil and not keep
		markColor = Theme.color(color or "7fe6ff")
		for i, id in list or {} do
			if i > 160 then break end
			local n = Tree.nodes[id]
			local ring, glow = label(top), label(top)
			for _, q in { ring, glow } do q.Position = U(0, n.x + R, 0, n.y + R) end
			paint(ring, "wave", markColor:Lerp(WHITE, 0.3))
			paint(glow, "glow", markColor, 0.45)
			table.insert(marks, { ring, glow, n })
		end
		drawMarks()
	end

	---------------------------------------------------------------- камера
	local signs = {}
	for _, c in Data.list.classes do
		if c.id ~= "wanderer" then
			local f = Ui.frame(view, { name = "Sign", auto = "xy", a = V2(0.5, 0.5), list = "x", gap = if small then 4 else 7, z = 4 })
			Comp.icon(f, "class_" .. c.id, { size = if small then 15 else 21, color = c.color, o = 1 })
			Ui.text(f, Loc.t(c.name), { size = if small then 12 else 17, font = "title", color = Theme.shade(Theme.color(c.color), 0.4), edge = "05070d", edgeW = 2, o = 2 })
			local a = math.rad(c.angle)
			table.insert(signs, { f, 1610 * math.cos(a), -1610 * math.sin(a) })
		end
	end
	local spot = Ui.frame(view, { name = "Spot", s = U(0, 1, 0, 1), a = V2(0.5, 0.5) })
	local spotId = nil
	local function at(px: number, py: number): Vector2 return V2(cx + (px - x) * k, cy + (py - y) * k) end
	local function place()
		x, y = clamp(x, -1700, 1700), clamp(y, -1700, 1700)
		local q = k * Ui.scale
		local L = if q >= NEAR then 0 else ceil(log(NEAR / q) / log(1.5))
		if L ~= LOD then
			local u = 1.5 ^ (L - 0.5) / NEAR
			LOD, unit = L, if L == 0 then nil else u * clamp((5.2 / u) ^ 0.75, 0.42, 1) -- на телефоне древо целиком мельче, точки — тоже
			stale = true
			drawMarks()
		end
		scale.Scale = k
		world.Position = U((cx - (x + R) * k) / W, 0, (cy - (y + R) * k) / H, 0)
		for _, s in stars do s[1].Position = U(0, (-x * k * s[3]) % s[2] - s[2], 0, (-y * k * s[3]) % s[2] - s[2]) end
		-- спрятать куски за краем экрана
		local x0, y0 = x + R - cx / k - 95, y + R - cy / k - 95
		local x1, y1 = x0 + W / k + 190, y0 + H / k + 190
		for _, ch in chunks do
			local vis = ch.x + CELL > x0 and ch.x < x1 and ch.y + CELL > y0 and ch.y < y1
			if vis ~= ch.vis then
				ch.vis = vis
				if ch.built then ch.wf.Visible, ch.nf.Visible = vis, vis end
				if vis and ch.lod ~= LOD then stale = true end
			end
		end
		local far = q < 0.42
		for _, s in signs do
			s[1].Visible = far
			if far then
				local p = at(s[2], s[3])
				s[1].Position = U(0, p.X, 0, p.Y)
			end
		end
		if spotId then
			local n = Tree.nodes[spotId]
			local p = at(n.x, n.y)
			spot.Position = U(0, p.X, 0, p.Y)
		end
		api.x, api.y, api.k, api.far = x, y, k, far
	end
	local flight, goal, vx, vy = nil, nil, 0, 0
	api.moves = 0 -- сколько раз двигали камеру
	function api.fly(tx: number, ty: number, tk: number?, sec: number?)
		goal, vx, vy = nil, 0, 0
		api.moves += 1
		tk = clamp(tk or k, lo, hi)
		if sec == 0 then
			x, y, k, flight = tx, ty, tk, nil
			place()
		else flight = { x, y, k, tx, ty, tk, 0, sec or 0.45 } end
	end
	function api.go(id: string, nk: number?)
		local n = Tree.nodes[id]
		api.fly(n.x, n.y, nk or max(k, if small then 1.15 else 0.95))
	end
	function api.all(sec: number?) api.fly(0, 0, lo, sec or 0.5) end
	function api.home(sec: number?)
		-- взятые узлы целиком в кадре, но не мельче удобного
		local a, b, c, d = home.x, home.y, home.x, home.y
		for id in taken do
			local n = Tree.nodes[id]
			if n then a, b, c, d = min(a, n.x), min(b, n.y), max(c, n.x), max(d, n.y) end
		end
		local kk = min((W - (o.left or 0)) / (c - a + 420), H / (d - b + 360))
		if class ~= "wanderer" and next(taken) == nil then a, b, c, d = a, b, a * 1.9, b * 1.9 end
		api.fly((a + c) / 2, (b + d) / 2, clamp(kk, if small then 0.6 else 0.5, if small then 1 else 0.95), sec or 0.5)
	end
	function api.zoom(f: number, p: Vector2?)
		flight, vx, vy = nil, 0, 0
		api.moves += 1
		p = p or V2(cx, cy)
		goal = { clamp((if goal then goal[1] else k) * f, lo, hi), p, x + (p.X - cx) / k, y + (p.Y - cy) / k }
	end
	function api.at(id: string): Vector2
		local n = Tree.nodes[id]
		return at(n.x, n.y)
	end
	function api.spot(id: string)
		spotId = id
		local p, s = api.at(id), SIZE[Tree.nodes[id].kind] * k + 34
		spot.Position, spot.Size = U(0, p.X, 0, p.Y), U(0, s, 0, s)
		return spot
	end

	---------------------------------------------------------------- пальцы и мышь
	--- Узел у точки рамки. Палец ловит с большим запасом.
	local function pick(p: Vector2, finger: boolean?): string?
		local wx, wy = x + (p.X - cx) / k, y + (p.Y - cy) / k
		local reach = (if finger then 21 else 6) / k
		local c = ceil((reach + 46) / GRID)
		local gx, gy = (wx + R) // GRID, (wy + R) // GRID
		local best, bd = nil, reach
		for i = gx - c, gx + c do
			for j = gy - c, gy + c do
				for _, n in grid[i * 100 + j] or {} do
					local d = hyp(n.x - wx, n.y - wy) - SIZE[n.kind] * 0.42
					if d < bd then best, bd = n.id, d end
				end
			end
		end
		return best
	end
	api.pick = pick
	local fingers, count, pinch = {}, 0, nil
	local function two()
		local a, b
		for _, f in fingers do if a then b = f else a = f end end
		if not b then return nil end
		return a, b, (a.p + b.p) / 2, max(20, (a.p - b.p).Magnitude)
	end
	function api.press(id, p: Vector2)
		if fingers[id] then return end
		fingers[id] = { p = p, p0 = p, t = os.clock() }
		count += 1
		api.moves += 1
		flight, goal, vx, vy = nil, nil, 0, 0
		if count == 2 then
			local a, b, m, d = two()
			a.moved, b.moved = true, true
			pinch = { d, k, x + (m.X - cx) / k, y + (m.Y - cy) / k }
		end
	end
	function api.drag(id, p: Vector2)
		local f = fingers[id]
		if not f then return end
		local d = p - f.p
		f.p = p
		if pinch then
			local a, _, m, dist = two()
			if a then
				k = clamp(pinch[2] * dist / pinch[1], lo, hi)
				x, y = pinch[3] - (m.X - cx) / k, pinch[4] - (m.Y - cy) / k
				place()
			end
			return
		end
		if not f.moved and (p - f.p0).Magnitude > 7 then
			f.moved = true
			d = p - f.p0
			if o.hover then o.hover(nil) end
			api.over = nil
		end
		if f.moved then
			x -= d.X / k
			y -= d.Y / k
			local dt = max(1 / 240, os.clock() - (f.last or f.t))
			f.last = os.clock()
			local q = clamp(dt * 18, 0, 1)
			vx, vy = vx + (d.X / dt - vx) * q, vy + (d.Y / dt - vy) * q
			place()
		end
	end
	function api.release(id, finger: boolean?)
		local f = fingers[id]
		if not f then return end
		fingers[id] = nil
		count -= 1
		if count < 2 then pinch = nil end
		if f.last and os.clock() - f.last > 0.08 then vx, vy = 0, 0 end
		if not f.moved and os.clock() - f.t < 0.6 and o.tap then o.tap(pick(f.p, finger), finger, f.p) end
	end
	local function local2(i): Vector2 return Ui.point(view, i.Position) end
	local Kind = Enum.UserInputType
	view.InputBegan:Connect(function(i)
		if i.UserInputType == Kind.MouseButton1 then api.press("mouse", local2(i)) elseif i.UserInputType == Kind.Touch then api.press(i, local2(i)) end
	end)
	view.InputChanged:Connect(function(i)
		if i.UserInputType == Kind.MouseWheel and i.Position.Z ~= 0 then api.zoom(1.24 ^ clamp(i.Position.Z, -3, 3), local2(i)) end
	end)
	o.trove:add(UserInput.InputChanged:Connect(function(i)
		if i.UserInputType == Kind.MouseMovement then api.drag("mouse", local2(i)) elseif i.UserInputType == Kind.Touch then api.drag(i, local2(i)) end
	end))
	o.trove:add(UserInput.InputEnded:Connect(function(i)
		if i.UserInputType == Kind.MouseButton1 then api.release("mouse") elseif i.UserInputType == Kind.Touch then api.release(i, true) end
	end))
	local covers = {}
	function api.cover(f) table.insert(covers, f) return f end
	local function hover()
		if Ui.touch or count > 0 or not o.hover then return end
		local m = UserInput:GetMouseLocation() - game:GetService("GuiService"):GetGuiInset()
		local id
		if not api.off and Ui.over(view, m) then
			local free = true
			for _, c in covers do if c.Visible and c.AbsoluteSize.X > 0 and Ui.over(c, m) then free = false end end
			if free then id = pick(Ui.point(view)) end
		end
		if id ~= api.over then
			api.over = id
			view:SetAttribute("Over", id)
			o.hover(id)
		end
	end

	---------------------------------------------------------------- раскраска
	local function stateOf(n): string
		local id = n.id
		if id == begin then return "lit" end
		if n.kind == "start" then return "idle" end
		if taken[id] then return if want[id] then "lit" else "del" end
		if want[id] then return "add" end
		if hot[id] then return "hot" end
		for _, l in n.links do if want[l] or l == begin then return "open" end end
		return "idle"
	end
	local function wireState(e): string
		local a, b = e.a, e.b
		local ha, hb = taken[a] or a == begin, taken[b] or b == begin
		local wa, wb = want[a] or a == begin, want[b] or b == begin
		if wa and wb then return if ha and hb then "lit" else "add" end
		if ha and hb then return "del" end
		if hotE[e] then return "hot" end
		return if wa or wb then "open" else "idle"
	end
	local function fresh(d, force: boolean?)
		local st = stateOf(d.n)
		if st == d.st and not force then return end
		d.st = st
		if d.ch.lod == LOD and d.ch.built then
			drawNode(d)
			drawGlow(d)
		else d.ch.lod = nil end
	end
	local function freshWire(e)
		local st = wireState(e)
		if st == e.st then return end
		e.st = st
		if e.ch.lod == LOD and e.ch.built then drawWire(e) else e.ch.lod = nil end
	end
	function api.paint(t, w)
		taken, want = t, w
		for _, d in info do fresh(d) end
		for _, e in wire do freshWire(e) end
		stale = true
	end
	function api.redraw(id: string) if info[id] then fresh(info[id], true) end end
	function api.hot(list)
		local old = hot
		hot, hotE = {}, {}
		local prev
		for i, id in list or {} do
			hot[id] = true
			for _, e in info[id].wires do
				local other = if e.a == id then e.b else e.a
				if i == 1 then
					if (want[other] or other == begin) and not prev then
						hotE[e] = true
						prev = id
					end
				elseif other == list[i - 1] then hotE[e] = true end
			end
		end
		for _, set in { old, hot } do
			for id in set do
				fresh(info[id])
				for _, e in info[id].wires do freshWire(e) end
			end
		end
	end
	--- Вспышки на новых узлах — одна за другой.
	function api.burst(list)
		for i, id in list do
			if i > 24 then break end
			local n = Tree.nodes[id]
			task.delay((i - 1) * 0.05, function()
				if not view.Parent then return end
				local w, s = label(top), SIZE[n.kind]
				w.Position, w.Size = U(0, n.x + R, 0, n.y + R), U(0, s, 0, s)
				paint(w, "wave", Theme.color("fff0c0"), 0)
				local big1 = max(s * 3.4, 40 / k)
				Ui.tween(w, 0.55, { Size = U(0, big1, 0, big1), ImageTransparency = 1 })
				task.delay(0.6, function() w:Destroy() end)
			end)
		end
	end

	---------------------------------------------------------------- кадр
	-- огоньки бегут по взятым путям от начала к краям
	local sparks = {}
	for i = 1, if not rich then 0 elseif small then 4 else 7 do
		local s = label(glows)
		s.ZIndex, s.Visible = 5, false
		paint(s, "glow", Theme.color("fff4d0"), 0)
		sparks[i] = { img = s, wait = i * 0.35 }
	end
	local rnd = Random.new(5)
	local function nextWire(s, id: string)
		local list = {}
		for _, e in info[id].wires do if e.st == "lit" and e ~= s.e then table.insert(list, e) end end
		s.e = list[1] and list[rnd:NextInteger(1, #list)] or nil
		s.from, s.t = id, 0
	end
	local function runSparks(dt: number)
		for _, s in sparks do
			if s.wait then
				s.wait -= dt
				if s.wait <= 0 then
					s.wait, s.e = nil, nil
					nextWire(s, begin)
				end
			end
			local e = s.e
			if e then
				s.t += dt * 150 / e.len
				local a, b = Tree.nodes[s.from], Tree.nodes[if e.a == s.from then e.b else e.a]
				local t = min(1, s.t)
				s.img.Position = U(0, a.x + (b.x - a.x) * t + R, 0, a.y + (b.y - a.y) * t + R)
				local w = if unit then max(30, 12 * unit) else 30
				s.img.Size = U(0, w, 0, w)
				if s.t >= 1 then nextWire(s, b.id) end
			elseif not s.wait then s.wait = 0.4 + rnd:NextNumber() * 1.5 end
			s.img.Visible = s.e ~= nil
		end
	end
	local time = 0
	function api.step(dt: number)
		time += dt
		if flight then
			local f = flight
			f[7] = min(1, f[7] + dt / f[8])
			local e = f[7] * f[7] * (3 - 2 * f[7])
			k = f[3] * (f[6] / f[3]) ^ e
			-- при наезде цель идёт по экрану прямо, поэтому доля пути считается по 1/k
			local q = if abs(f[6] / f[3] - 1) > 0.05 then (1 / k - 1 / f[3]) / (1 / f[6] - 1 / f[3]) else e
			x, y = f[1] + (f[4] - f[1]) * q, f[2] + (f[5] - f[2]) * q
			if f[7] >= 1 then flight = nil end
			place()
		elseif goal then
			local to, p = goal[1], goal[2]
			k *= (to / k) ^ (1 - exp(-dt * 14))
			if abs(k / to - 1) < 0.003 then k = to end
			x, y = goal[3] - (p.X - cx) / k, goal[4] - (p.Y - cy) / k
			if k == to then goal = nil end
			place()
		elseif count == 0 and (abs(vx) > 6 or abs(vy) > 6) then
			x -= vx * dt / k
			y -= vy * dt / k
			local q = exp(-dt * 4.5)
			vx, vy = vx * q, vy * q
			place()
		end
		work(0.004)
		hover()
		if picked then cur.Rotation = time * 24 % 360 end
		if #marks > 0 then
			local t = 0.3 + 0.3 * math.sin(time * 4)
			for _, m in marks do m[2].ImageTransparency = t end
		end
		if sparks[1] then runSparks(dt) end
	end
	place()
	return api
end
return Sky
