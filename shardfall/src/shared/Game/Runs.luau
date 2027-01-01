--!nonstrict
--[[ Правила заходов в подземелья: кто может войти, какой уровень у монстров, какие печати у яруса Бездны.
Общий код: сервер проверяет, клиент показывает те же числа в окне входа. ]]
local Data = require(script.Parent.Parent.Data)
local Rng = require(script.Parent.Parent.Core.Rng)
local Balance = Data.Balance

local Runs = {}
Runs.TRIALS = { 30, 45, 60, 75 } -- уровни четырёх испытаний Очага
Runs.WEEK = 604800

--- Откуда входят: место на карте или житель.
function Runs.entrance(id: string): (string?, string?)
	if id == "abyss" then return nil, "warden" end
	if id == "trial" then return nil, "mira" end
	for _, p in Data.list.places do if p.dungeon == id then return p.id, nil end end
	return nil, nil
end

--- Лучшая пройденная сложность (0 — ещё не пройдено).
function Runs.best(char, id: string): number
	local r = char.dungeons[id]
	return r and r.d or 0
end

--- Уровень монстров.
function Runs.level(id: string, diff: number, tier: number?): number
	if id == "abyss" then return math.min(100, 60 + (tier or 1)) end
	if id == "trial" then return Runs.TRIALS[tier or 1] end
	return math.min(100, Data.dungeons[id].lvl + Balance.DIFFICULTY[diff].lvl)
end

--- Можно ли войти. Возвращает true или false, ключ ошибки, недостающий уровень.
function Runs.can(char, id: string, diff: number, tier: number?): (boolean, string?, number?)
	local d = Data.dungeons[id]
	if not d then return false, "err_dungeon" end
	if id == "trial" then
		local n = char.ascDone + 1
		if n > #Runs.TRIALS then return false, "err_max" end
		if char.lvl < Runs.TRIALS[n] then return false, "err_level", Runs.TRIALS[n] end
		return true
	end
	if id == "abyss" then
		tier = tier or 1
		if char.lvl < d.lvl then return false, "err_level", d.lvl end
		if tier < 1 or tier > char.abyss.best + 1 then return false, "err_reqs" end
		return true
	end
	if not Balance.DIFFICULTY[diff] then return false, "err_dungeon" end
	if diff > 1 and Runs.best(char, id) < diff - 1 then return false, "err_reqs" end
	local need = math.min(95, math.max(1, if diff == 1 then d.lvl - 2 else d.lvl + Balance.DIFFICULTY[diff].lvl - 5))
	if char.lvl < need then return false, "err_level", need end
	return true
end

function Runs.week(now: number): number return now // Runs.WEEK end
--- Печати яруса: одинаковые для всех игроков в течение недели, чтобы рекорды были честными.
function Runs.seals(tier: number, week: number): { string }
	local rng = Rng.new(`seals/{week}/{tier}`)
	local pool = {}
	for _, s in Data.list.seals do if s.from <= tier then table.insert(pool, s.id) end end
	rng:shuffle(pool)
	local out = {}
	for i = 1, math.min(#pool, 1 + tier // 4, 7) do out[i] = pool[i] end
	return out
end
--- Усиление яруса: здоровье, урон, добыча, опыт.
function Runs.scale(tier: number)
	return { life = 1.15 * 1.09 ^ (tier - 1), dmg = 1.1 * 1.042 ^ (tier - 1), loot = 1.7 + 0.11 * tier, xp = 1.4 + 0.04 * tier }
end
--- Время на ярус в секундах.
function Runs.limit(seals: { string }): number return if table.find(seals, "reaper") then 450 else 600 end
--- Общий запас возрождений отряда.
function Runs.lives(id: string, diff: number, n: number): number
	if id == "trial" then return 0 end
	if id == "abyss" then return 2 + n end
	-- первое подземелье учит, а не наказывает
	local first = if diff == 1 and Data.dungeons[id] and Data.dungeons[id].lvl <= 6 then 4 else 0
	return (if diff >= 4 then 2 elseif diff == 3 then 3 else 4) + (n - 1) * 2 + first
end
return Runs
