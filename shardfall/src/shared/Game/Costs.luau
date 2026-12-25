--!nonstrict
--[[ Цены, шансы и пороги, которые нужны и серверу, и окнам клиента. Сервер по ним списывает, клиент показывает — расхождений быть не может. ]]
local Data = require(script.Parent.Parent.Data)
local Items = require(script.Parent.Items)
local Balance = Data.Balance
local floor, max, min = math.floor, math.max, math.min

local Costs = {}
Costs.BUY = 4 -- во сколько раз покупка дороже продажи
Costs.FREE_RESPEC = 20 -- до этого уровня узлы древа и атрибуты сбрасываются бесплатно
Costs.EGG_LVL = 8
--- Чем кормить спутника и сколько опыта это даёт.
Costs.FOOD = { bread = 40, stew = 160, moonherb = 30, hide = 22, ichor = 45, frost_salt = 70, ember_ash = 90 }
--- Что можно купить у Зафиры не глядя.
Costs.GAMBLE = { "sword", "axe", "mace", "dagger", "wand", "greatsword", "greataxe", "hammer", "spear", "scythe", "staff", "bow", "shield", "tome", "quiver", "helm", "chest", "gloves", "boots", "belt", "cloak", "amulet", "ring", "relic" }

---------------------------------------------------------------- вещи
--- Следующая ступень улучшения: золото, материалы.
function Costs.up(it): (number, any)
	local up = it.up or 0
	local gold, scrap = Balance.upgradeCost(it.il, up)
	local bag: any = { scrap = scrap }
	if up >= 4 then bag.essence = 1 + (up - 4) // 2 end
	if up >= 7 then bag.starmetal = 1 + (up - 7) // 3 end
	if up >= 10 then bag.abyss_core = 1 + (up - 10) // 3 end
	return gold, bag
end
Costs.UP_DROP = 10 -- с этой ступени неудача снимает одну
Costs.UP_PITY = 0.06
--- Шанс успеха с учётом прошлых неудач (копится, чтобы полоса невезения не длилась вечно).
function Costs.upChance(it): number return min(1, (Balance.UP_CHANCE[(it.up or 0) + 1] or 0) + Costs.UP_PITY * (it.pf or 0)) end
--- Извлечь камень вдали от ювелира.
function Costs.pull(it): number return floor(Balance.gold(it.il) * 5) end
--- Перенос облика.
function Costs.look(it): number return floor(Balance.itemValue(it.il) * 6) end
--- Что даст разбор: список { материал, от, до, шанс }.
function Costs.scrap(it): { any }
	local k = 1 + it.il / 40
	local base = ({ 1.5, 2.5, 4, 6, 9, 14 })[it.r] * k
	local back = 0
	for u = 1, it.up or 0 do
		local _, s = Balance.upgradeCost(it.il, u)
		back += s
	end
	back = floor(back * 0.4)
	local out: { any } = { { "scrap", max(1, floor(base * 0.8 + 0.5)) + back, max(1, floor(base * 1.2 + 0.5)) + back, 1 } }
	local function add(id: string, a: number, b: number, ch: number) table.insert(out, { id, a, b, ch }) end
	if it.r == 2 then add("essence", 1, 1, 0.4)
	elseif it.r == 3 then add("essence", 1, 2, 1)
	elseif it.r == 4 then
		add("essence", 2, 4, 1)
		add("starmetal", 1, 1, 0.6)
	elseif it.r == 5 then
		add("essence", 4, 6, 1)
		add("starmetal", 2, 3, 1)
		add("abyss_core", 1, 1, 0.12)
	elseif it.r >= 6 then
		add("essence", 4, 6, 1)
		add("starmetal", 5, 5, 1)
		add("abyss_core", 1, 1, 1)
	end
	-- камни возвращаются целыми
	for _, s in it.s or {} do if s ~= "" then add(s, 1, 1, 1) end end
	return out
end

--- Слеза Бездны: исходы для этой вещи { {итог, шанс}, … }, в сумме 1. Итоги: gift дар, socket гнездо, perfect предел свойств, power +2, curse проклятие, none ничего.
function Costs.corrupt(it): { any }
	local jewel = Items.base(it).slot == "jewel"
	local perfect = if #it.a == 0 then 0 elseif jewel then 0.24 else 0.14
	return {
		{ "gift", 0.3 }, { if Items.maxSockets(it) > 0 then "socket" else "none", 0.18 }, { "perfect", perfect }, { "power", 0.24 - perfect },
		{ if it.u then "none" else "curse", 0.16 }, { "none", 0.12 },
	}
end

---------------------------------------------------------------- камни и руны
--- Огранка: три камня одной ступени -> один следующей.
function Costs.gem(cut: number): (number, any)
	return floor(18 * 2.6 ^ (cut - 1)), if cut == 7 then { abyss_core = 2 } elseif cut == 6 then { starmetal = 3 } else {}
end
function Costs.rune(t: number): (number, any) return floor(150 * 3.4 ^ (t - 1)), { rune_dust = 4 * t * t } end
--- Пыль за одну растёртую руну.
function Costs.dust(t: number): number return floor(3 * 2.6 ^ (t - 1)) end
--- Цена продажи одной штуки: материал, самоцвет или руна.
function Costs.stack(id: string): number
	local m = Data.materials[id]
	if m then return m.value or 1 end
	local g, cut = Items.parseGem(id)
	if g then return floor(12 * 2.7 ^ (cut - 1)) end
	local r, t = Items.parseRune(id)
	if r then return floor(35 * 2.8 ^ (t - 1)) end
	return 0
end

---------------------------------------------------------------- лавки и сундук
function Costs.tab(n: number): number return ({ 0, 0, 2500, 8000, 25000, 70000, 180000, 400000, 900000 })[n] or 900000 end
function Costs.gamble(lvl: number, kind: string): number
	return floor(Balance.itemValue(lvl) * (if kind == "relic" or kind == "amulet" then 14 elseif kind == "ring" then 11 else 8))
end

---------------------------------------------------------------- развитие героя
function Costs.attr(lvl: number): number return if lvl <= Costs.FREE_RESPEC then 0 else floor(Balance.gold(lvl) * 90) end
function Costs.refund(char): number
	if char.lvl <= Costs.FREE_RESPEC or char.refund > 0 then return 0 end
	return floor(Balance.gold(char.lvl) * 14)
end
function Costs.asc(lvl: number): number return floor(Balance.gold(lvl) * 220) end
--- Урок у Орсина: цена и уровень, с которого он доступен.
function Costs.lesson(char, sk): (number, number)
	local native = sk.cls ~= nil and table.find(sk.cls, char.class) ~= nil
	local lvl = if native then sk.lvl elseif sk.ult then max(60, sk.lvl + 10) else sk.lvl + 4
	return floor(Balance.itemValue(max(4, sk.lvl)) * (if sk.ult then 60 elseif native then 10 else 22)), lvl
end
--- Следующий уровень зелья (или его открытие): золото, материалы, нужный уровень героя.
function Costs.flask(id: string, cur: number): (number, any, number)
	local d = Data.flasks[id]
	local n = cur + 1
	local lvl = max(d.lvl, (n - 1) * 7)
	local bag: any = { moonherb = 2 + n * 2 }
	if n >= 4 then bag.ichor = n end
	if n >= 6 then bag.frost_salt = n - 3 end
	if n >= 8 then bag.ember_ash = n - 4 end
	return floor(Balance.itemValue(max(2, lvl)) * (5 + n)), bag, lvl
end
--- Яйцо спутника: чем больше выращено, тем дороже.
function Costs.egg(pets): number
	local n = 0
	for id in pets do if Data.pets[id] and Data.pets[id].src == "egg" then n += 1 end end
	return floor(900 * (n + 1) ^ 1.9)
end
return Costs
