--!nonstrict
-- Локализация. Строки данных хранятся как {en=..., ru=...}; общие подписи интерфейса — в Data/Strings.
local Signal = require(script.Parent.Signal)

local Loc = { lang = "ru", changed = Signal.new(), strings = {} }

local CYR = { ru = true, uk = true, be = true, kk = true, ky = true, uz = true, tg = true, hy = true, az = true }
function Loc.fromLocaleId(id: string?): string
	local two = string.lower(string.sub(id or "en", 1, 2))
	return if CYR[two] then "ru" else "en"
end

function Loc.set(lang: string)
	if lang ~= Loc.lang then
		Loc.lang = lang
		Loc.changed:Fire(lang)
	end
end

--- Текст на текущем языке. Принимает {en,ru}, ключ Strings или готовую строку.
function Loc.t(v, lang: string?): string
	local l = lang or Loc.lang
	if type(v) == "table" then return v[l] or v.en or v.ru or "?" end
	local s = Loc.strings[v]
	if s then return s[l] or s.en end
	return if v == nil then "" else tostring(v)
end

--- Текст с подстановкой: Loc.f("lvl_n", 5). Аргументы {en,ru} тоже переводятся.
function Loc.f(key, ...): string
	local args = { ... }
	for i, a in args do if type(a) == "table" then args[i] = Loc.t(a) end end
	local s = Loc.t(key)
	if #args == 0 then return s end
	local ok, r = pcall(string.format, s, table.unpack(args))
	return if ok then r else s
end

--- Прилагательное в нужном роде: {en="Rusty", m="Ржавый", f="Ржавая", n="Ржавое", p="Ржавые"}.
function Loc.adj(a, gender: string?, lang: string?): string
	if (lang or Loc.lang) == "ru" then return a[gender or "m"] or a.m or a.en end
	return a.en
end

--- Русские числительные: plural(5, "очко", "очка", "очков").
function Loc.plural(n: number, one: string, few: string, many: string): string
	local a, b = math.floor(math.abs(n)) % 10, math.floor(math.abs(n)) % 100
	if a == 1 and b ~= 11 then return one end
	if a >= 2 and a <= 4 and (b < 12 or b > 14) then return few end
	return many
end

return Loc
