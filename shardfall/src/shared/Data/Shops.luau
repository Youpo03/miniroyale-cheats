--!nonstrict
--[[ Лавки. fixed — всегда в продаже {id, цена?, с уровня}, gear — случайные вещи под уровень героя {сколько, виды, веса редкостей},
gems/runes — сколько самоцветов и рун в ассортименте. refresh — секунды до смены товара (у каждого героя свой ассортимент). ]]
return {
	{ id = "smith", refresh = 900, gear = { 10, { "weapon", "armour", "shield" }, { 40, 40, 18, 2 } }, fixed = { { "orb_quality", 60 }, { "scrap", 8 }, { "orb_spark", 40, 1 }, { "key_vault", 350, 5 } } },
	{ id = "jeweller", refresh = 900, gear = { 6, { "ring", "amulet", "belt", "jewel" }, { 25, 45, 27, 3 } }, gems = 10, fixed = { { "orb_socket", 480, 6 }, { "orb_shift", 55, 4 } } },
	{ id = "alchemist", refresh = 900, fixed = { { "bread" }, { "moonherb", 20 }, { "ichor", 30, 10 }, { "elixir_might" }, { "elixir_stone" }, { "scroll_town" } }, flasks = true },
	{ id = "scholar", refresh = 1800, gear = { 4, { "tome", "wand", "staff" }, { 25, 45, 27, 3 } }, runes = 6, fixed = { { "rune_dust", 40 }, { "orb_regret", 420, 10 }, { "book_skill", 1500, 15 }, { "orb_scour", 120, 6 } } },
	{ id = "inn", refresh = 0, fixed = { { "bread" }, { "stew" }, { "scroll_town" } } },
	{ id = "market", refresh = 7200, gear = { 6, { "any" }, { 0, 10, 45, 38, 7 } }, special = true, gamble = true, mul = 3.2, fixed = { { "orb_chaos", 700, 12 }, { "orb_crown", 1600, 18 }, { "key_vault", 300, 5 } } },
	{ id = "traveller", refresh = 1200, gear = { 4, { "boots", "gloves", "cloak" }, { 35, 45, 20 } }, fixed = { { "bread" }, { "scroll_town" }, { "moonherb", 18 } } },
	{ id = "witch", refresh = 1200, gear = { 4, { "wand", "staff", "ring" }, { 10, 50, 35, 5 } }, gems = 3, fixed = { { "stew" }, { "ichor", 26 }, { "elixir_might" }, { "elixir_stone" }, { "scroll_town" } } },
	{ id = "caravan", refresh = 1200, gear = { 8, { "any" }, { 10, 45, 38, 7 } }, gems = 4, fixed = { { "stew" }, { "scroll_town" }, { "orb_rise", 220, 15 } } },
	{ id = "north", refresh = 1200, gear = { 6, { "weapon", "armour", "cloak" }, { 5, 40, 45, 10 } }, fixed = { { "stew" }, { "frost_salt", 45 }, { "ember_ash", 60, 35 }, { "scroll_town" }, { "orb_quality", 60 } } },
	{ id = "sky", refresh = 1200, gear = { 8, { "relic", "amulet", "ring", "jewel" }, { 0, 25, 55, 20 } }, gems = 6, runes = 4, fixed = { { "stew" }, { "scroll_town" }, { "orb_crown", 1500 } } },
	{ id = "abyss", refresh = 0, cur = "abyss_core", fixed = { { "seal_abyss", 1 }, { "orb_exalt", 3 }, { "orb_divine", 6 }, { "orb_corrupt", 5 }, { "orb_lock", 8 }, { "token_respec", 6 }, { "sigil_boss", 5 } } },
}
