--!nonstrict
-- Самоцветы: 10 видов × 8 огранок. Действие зависит от того, куда вставлен камень:
-- w — оружие, a — доспех/щит/плащ/пояс, j — амулет/кольцо/реликвия/левая рука чародея. Камень виден на предмете.
local CUTS = {
	{ en = "Chipped", ru = "Осколок" }, { en = "Flawed", ru = "Мутный" }, { en = "Rough", ru = "Грубый" }, { en = "Polished", ru = "Гладкий" },
	{ en = "Flawless", ru = "Чистый" }, { en = "Royal", ru = "Королевский" }, { en = "Radiant", ru = "Сияющий" }, { en = "Eternal", ru = "Вечный" },
}
local CUT_LVL = { 1, 8, 18, 28, 40, 54, 68, 84 }

-- {id, имя en, им. ru, род. ru, цвет, w, a, j}; свойство = {стат, от, до, степень}
local T = {
	{ "ruby", "Ruby", "рубин", "рубина", "ff3b3b", { "add_fire", 2, 90, 1.7 }, { "life", 8, 130, 1.2 }, { "fire_inc", 6, 34 } },
	{ "sapphire", "Sapphire", "сапфир", "сапфира", "3f8cff", { "add_cold", 2, 84, 1.7 }, { "mana", 8, 100, 1.2 }, { "cold_inc", 6, 34 } },
	{ "topaz", "Topaz", "топаз", "топаза", "ffd23f", { "add_light", 2, 96, 1.7 }, { "res_light", 6, 26 }, { "crit_inc", 8, 40 } },
	{ "emerald", "Emerald", "изумруд", "изумруда", "35d068", { "poison_ch", 6, 30 }, { "evasion", 14, 340, 1.5 }, { "aspd", 2, 10 } },
	{ "amethyst", "Amethyst", "аметист", "аметиста", "b05cff", { "add_void", 2, 76, 1.7 }, { "barrier", 6, 80, 1.3 }, { "dot_inc", 7, 38 } },
	{ "diamond", "Diamond", "алмаз", "алмаза", "eaf6ff", { "crit_mult", 6, 36 }, { "res_elem", 3, 13 }, { "attr_all", 2, 14 } },
	{ "onyx", "Onyx", "оникс", "оникса", "4a4458", { "add_phys", 2, 70, 1.7 }, { "armour", 14, 340, 1.5 }, { "phys_inc", 6, 34 } },
	{ "opal", "Opal", "опал", "опала", "ffb8e6", { "elem_inc", 6, 34 }, { "xp", 1, 5 }, { "rarity", 6, 26 } },
	{ "moonstone", "Moonstone", "лунный камень", "лунного камня", "bfe6ff", { "minion_dmg", 7, 38 }, { "cdr", 2, 8 }, { "mana_regen_inc", 10, 50 } },
	{ "amber", "Amber", "янтарь", "янтаря", "ff9a2e", { "stun_ch", 5, 22 }, { "thorns", 5, 230, 1.7 }, { "life_regen", 1, 34, 1.6 } },
}

local Gems = {}
for i, g in T do
	local tiers = {}
	for t = 1, 8 do
		local function val(d)
			local v = d[2] + (d[3] - d[2]) * ((t - 1) / 7) ^ (d[4] or 1)
			return { d[1], math.floor(v + 0.5) }
		end
		tiers[t] = { lvl = CUT_LVL[t], w = val(g[6]), a = val(g[7]), j = val(g[8]) }
	end
	Gems[g[1]] = { id = g[1], order = i, en = g[2], ru = g[3], ruGen = g[4], color = g[5], tiers = tiers }
end
Gems.CUTS = { id = "CUTS", list = CUTS }

return Gems
