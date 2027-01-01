--!nonstrict
-- Все кривые и числа баланса в одном месте. Правишь здесь — меняется вся игра.
local B = {}

B.MAX_LEVEL = 100
B.BASE_WALK = 20
B.PARTY_MAX = 4
B.INV_SIZE = 48
B.STASH_TAB = 60
B.STASH_TABS = 3 -- бесплатных вкладок; дальше — за золото
B.STASH_TABS_MAX = 10
B.CHAR_SLOTS = 6
B.UPGRADE_MAX = 15
B.QUALITY_MAX = 20
B.RES_CAP = 75
B.RES_HARD_CAP = 90
B.DODGE_CD = 2.6
B.DODGE_IFRAME = 0.38
B.LOW_LIFE = 0.35
B.ATTR_PER_LEVEL = 3

--- Интерполяция по опорным точкам {уровень, значение}, между ними — степенная.
local function curve(points)
	return function(l: number): number
		if l <= points[1][1] then return points[1][2] end
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			if l <= b[1] then
				local t = (l - a[1]) / (b[1] - a[1])
				return a[2] * (b[2] / a[2]) ^ t
			end
		end
		local a, b = points[#points - 1], points[#points]
		return b[2] * (b[2] / a[2]) ^ ((l - b[1]) / (b[1] - a[1]))
	end
end
B.curve = curve

-- монстры
B.mobLife = curve({ { 1, 24 }, { 5, 50 }, { 10, 145 }, { 16, 360 }, { 22, 920 }, { 30, 2500 }, { 45, 8800 }, { 60, 27000 }, { 80, 125000 }, { 100, 400000 }, { 130, 2.6e6 } })
B.mobDamage = curve({ { 1, 4.5 }, { 4, 7.5 }, { 7, 13 }, { 10, 22 }, { 20, 56 }, { 30, 98 }, { 45, 195 }, { 60, 330 }, { 80, 630 }, { 100, 1100 }, { 130, 2700 } })
-- сколько врагов разом нападают на одного героя: новичку дают освоиться, дальше — без скидок
B.crowd = curve({ { 1, 3 }, { 3, 3.6 }, { 6, 5 }, { 10, 8 }, { 16, 14 }, { 24, 40 } })
B.mobArmour = curve({ { 1, 4 }, { 20, 60 }, { 40, 260 }, { 60, 800 }, { 80, 2200 }, { 100, 5500 }, { 130, 16000 } })

-- опыт: сколько убийств нужно на уровень × опыт за моба
local killsPerLevel = curve({ { 1, 9 }, { 5, 18 }, { 10, 32 }, { 20, 55 }, { 30, 80 }, { 40, 105 }, { 50, 140 }, { 60, 190 }, { 70, 280 }, { 80, 430 }, { 90, 760 }, { 99, 1500 } })
B.mobXp = curve({ { 1, 10 }, { 10, 45 }, { 30, 260 }, { 60, 1500 }, { 100, 9000 }, { 130, 30000 } })
function B.xpToNext(level: number): number
	return math.floor(killsPerLevel(level) * B.mobXp(level) / 5 + 0.5) * 5
end
--- Штраф, если монстр намного слабее или сильнее героя.
function B.xpPenalty(playerLevel: number, mobLevel: number): number
	local d = playerLevel - mobLevel
	local safe = 4 + playerLevel * 0.06
	if d > safe then return math.max(0.02, 1 - (d - safe) * 0.13) end
	if d < -safe - 4 then return math.max(0.3, 1 + (d + safe + 4) * 0.08) end
	return 1
end

-- герой
B.baseLife = function(l: number) return 82 + 9 * l end
B.baseMana = function(l: number) return 48 + 4 * l end
B.lifePerVit, B.lifePerStr, B.manaPerInt = 4, 1, 1

-- предметы: ожидаемый средний урон оружия в секунду и защита доспеха по уровню предмета
B.weaponDps = curve({ { 1, 10 }, { 4, 17 }, { 8, 25 }, { 16, 42 }, { 24, 66 }, { 32, 100 }, { 40, 145 }, { 50, 215 }, { 60, 310 }, { 75, 500 }, { 90, 760 }, { 100, 980 } })
B.armourVal = curve({ { 1, 9 }, { 10, 26 }, { 20, 60 }, { 30, 115 }, { 40, 195 }, { 50, 300 }, { 60, 440 }, { 75, 720 }, { 90, 1080 }, { 100, 1400 } })
B.barrierVal = curve({ { 1, 5 }, { 10, 12 }, { 20, 24 }, { 30, 40 }, { 40, 60 }, { 50, 84 }, { 60, 112 }, { 75, 160 }, { 90, 215 }, { 100, 260 } })
B.spellBase = curve({ { 1, 7.5 }, { 5, 13 }, { 10, 21 }, { 20, 41 }, { 30, 72 }, { 40, 116 }, { 50, 170 }, { 60, 235 }, { 75, 335 }, { 90, 450 }, { 100, 540 } })
B.gold = curve({ { 1, 3 }, { 10, 9 }, { 20, 20 }, { 40, 60 }, { 60, 150 }, { 80, 330 }, { 100, 700 } })
B.itemValue = curve({ { 1, 6 }, { 10, 22 }, { 20, 55 }, { 40, 190 }, { 60, 520 }, { 80, 1250 }, { 100, 2800 } })

--- Доля физического урона, поглощаемая бронёй. Мелкие удары броня гасит лучше крупных.
function B.armourReduction(armour: number, damage: number): number
	if armour <= 0 then return 0 end
	return math.min(0.85, armour / (armour + 6 * damage + 20))
end
function B.evadeChance(evasion: number, level: number): number
	return math.min(0.7, evasion / (evasion + 40 + level * 16 + level * level * 0.55))
end

-- улучшение: шанс успеха, прибавка к базовым свойствам, цена (доля itemValue)
-- в среднем попыток: до +10 — 12, до +12 — 24, до +13 — 40, до +14 — 80, до +15 — 200
B.UP_CHANCE = { 1, 1, 1, 0.95, 0.9, 0.85, 0.78, 0.7, 0.62, 0.54, 0.46, 0.4, 0.34, 0.28, 0.22 }
function B.upgradeMult(up: number): number
	return 1 + 0.05 * up + 0.004 * up * up
end
function B.upgradeCost(ilvl: number, up: number): (number, number)
	return math.floor(B.itemValue(ilvl) * (0.8 + up * 0.55) * 1.12 ^ up), 1 + up // 2 + up * up // 20
end

-- гильдии и питомцы
B.GUILD_MAX_LEVEL = 25
function B.guildXp(level: number): number return math.floor(4000 * level ^ 1.9) end
B.PET_MAX = 30
function B.petXp(level: number): number return math.floor(60 * level ^ 1.7) end
B.SKILL_MAX = 20
function B.skillXp(level: number): number return math.floor(90 * level ^ 2.05) end

B.RARITY = {
	{ id = "common", name = { en = "Common", ru = "Обычный" }, color = "c8c8c8", affixes = { 0, 0 }, value = 1 },
	{ id = "magic", name = { en = "Uncommon", ru = "Необычный" }, color = "6fd36f", affixes = { 1, 2 }, value = 1.8 },
	{ id = "rare", name = { en = "Rare", ru = "Редкий" }, color = "5b9dff", affixes = { 3, 4 }, value = 3.5 },
	{ id = "epic", name = { en = "Epic", ru = "Эпический" }, color = "b975ff", affixes = { 4, 5 }, value = 7 },
	{ id = "legendary", name = { en = "Legendary", ru = "Легендарный" }, color = "ff9d3c", affixes = { 5, 5 }, value = 18 },
	{ id = "mythic", name = { en = "Mythic", ru = "Мифический" }, color = "ff4f6d", affixes = { 6, 6 }, value = 45 },
}

-- Гнёзда: сколько может быть при данном уровне предмета
function B.maxSockets(ilvl: number, big: boolean): number
	local n = if ilvl < 10 then 1 elseif ilvl < 25 then 2 elseif ilvl < 45 then 3 else 4
	return if big then n else math.max(1, n - 1)
end

B.DIFFICULTY = {
	{ id = "normal", name = { en = "Normal", ru = "Обычная" }, lvl = 0, life = 1, dmg = 1, loot = 1, xp = 1, color = "9ad0a0" },
	{ id = "hard", name = { en = "Hard", ru = "Тяжёлая" }, lvl = 8, life = 1.35, dmg = 1.2, loot = 1.35, xp = 1.25, color = "e8c15a" },
	{ id = "nightmare", name = { en = "Nightmare", ru = "Кошмарная" }, lvl = 20, life = 1.7, dmg = 1.4, loot = 1.8, xp = 1.5, color = "e87a4a" },
	{ id = "inferno", name = { en = "Inferno", ru = "Адская" }, lvl = 34, life = 2.2, dmg = 1.65, loot = 2.4, xp = 1.8, color = "e0405a" },
}
--- Усиление монстров за каждого лишнего участника отряда.
B.PARTY_LIFE = 0.7
B.PARTY_XP = 0.12

-- Подарки за вход: семь дней по кругу. gold — в «убийствах» (Balance.gold(уровень) * n), gems — сколько случайных самоцветов по уровню
B.LOGIN = {
	{ gold = 40, bag = { bread = 5 } }, { bag = { orb_spark = 5, orb_quality = 3 } }, { gems = 2 }, { bag = { orb_chaos = 3, elixir_xp = 1 } },
	{ bag = { key_vault = 1, moonherb = 10 } }, { gold = 80, bag = { orb_crown = 1, rune_dust = 15 } }, { bag = { orb_exalt = 1, orb_divine = 1, book_skill = 1 }, gems = 1 },
}

return B
