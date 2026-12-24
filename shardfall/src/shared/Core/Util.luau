--!nonstrict
local Util = {}

function Util.copy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in t do o[k] = if type(v) == "table" then Util.copy(v) else v end
	return o
end

-- string.lower в Luau понимает только латиницу: русские и украинские буквы переводим сами
local LOWER = {}
do
	local up = "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯЁІЇЄҐ"
	local low = "абвгдежзийклмнопрстуфхцчшщъыьэюяёіїєґ"
	local l = {}
	for _, c in utf8.codes(low) do table.insert(l, utf8.char(c)) end
	local i = 0
	for _, c in utf8.codes(up) do
		i += 1
		LOWER[utf8.char(c)] = l[i]
	end
end
--- Строчные буквы для латиницы и кириллицы (поиск, сравнение названий).
function Util.lower(s: string): string
	return (string.gsub(string.lower(s), "[\208-\210][\128-\191]", LOWER))
end

function Util.count(t)
	local n = 0
	for _ in t do n += 1 end
	return n
end

function Util.round(x: number, digits: number?): number
	local m = 10 ^ (digits or 0)
	return math.floor(x * m + 0.5) / m
end

function Util.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

--- Дополняет таблицу недостающими полями из шаблона (для старых сохранений).
function Util.reconcile(t, template)
	for k, v in template do
		if t[k] == nil then t[k] = Util.copy(v)
		elseif type(v) == "table" and type(t[k]) == "table" and next(v) ~= nil and v[1] == nil then Util.reconcile(t[k], v) end
	end
	return t
end

local splitCache = {}
local function split(path: string)
	local c = splitCache[path]
	if not c then
		c = string.split(path, "/")
		splitCache[path] = c
	end
	return c
end

function Util.get(root, path: string)
	local cur = root
	for _, k in split(path) do
		if type(cur) ~= "table" then return nil end
		cur = cur[k]
	end
	return cur
end

--- Записывает значение по пути "a/b/c"; недостающие уровни создаются. value=nil удаляет ключ.
function Util.set(root, path: string, value)
	local parts = split(path)
	local cur = root
	for i = 1, #parts - 1 do
		local n = cur[parts[i]]
		if type(n) ~= "table" then
			if value == nil then return end
			n = {}
			cur[parts[i]] = n
		end
		cur = n
	end
	cur[parts[#parts]] = value
end

local uidN = 0
--- Короткий уникальный идентификатор предмета.
function Util.uid(): string
	uidN += 1
	local t = math.floor(DateTime.now().UnixTimestampMillis % 1e11)
	return string.format("%x%x%x", t, uidN, math.random(0, 0xFFFFF))
end

function Util.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Util.flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

--- Поворот вокруг Y так, чтобы -Z смотрел вдоль d.
function Util.yawOf(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end

function Util.dirOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

function Util.angleDiff(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

function Util.hex(h: string): Color3
	return Color3.fromHex(h)
end

--- Плавное приближение, не зависящее от частоты кадров.
function Util.damp(a, b, k: number, dt: number)
	local t = 1 - math.exp(-k * dt)
	if type(a) == "number" then return a + (b - a) * t end
	return a:Lerp(b, t)
end

return Util
