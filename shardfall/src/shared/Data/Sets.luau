--!nonstrict
-- Комплекты. pieces — основы предметов, bonus[n] — награда за n надетых частей.
local function S(id, en, ru, color, lvl, pieces, bonus) return { id = id, name = { en = en, ru = ru }, color = color, lvl = lvl, pieces = pieces, bonus = bonus } end
local function P(base, en, ru, mods) return { base = base, name = { en = en, ru = ru }, mods = mods } end
return {
	S("hearthguard", "Hearthguard", "Стражи Очага", "ffb35a", 16, {
		P("helm_plate_3", "Hearthguard Helm", "Шлем стража Очага", { { "life", 20, 35 }, { "res_fire", 12, 18 } }), P("chest_plate_3", "Hearthguard Cuirass", "Кираса стража Очага", { { "life", 35, 50 }, { "l_def_inc", 30, 50 } }),
		P("gloves_plate_3", "Hearthguard Gauntlets", "Рукавицы стража Очага", { { "attack_inc", 12, 20 }, { "str", 10, 16 } }), P("shield_3", "Hearthguard Bulwark", "Щит стража Очага", { { "block", 4, 6 }, { "l_def_inc", 30, 45 } }) },
		{ [2] = { { "life_inc", 8 }, { "res_elem", 8 } }, [3] = { { "block", 6 }, { "melee_inc", 25 } }, [4] = { { "dr", 6 }, { "life_regen_pct", 1.5 }, { "thorns", 60 } } }),
	S("mistwalker", "Mistwalker", "Идущие в тумане", "8fd0b8", 24, {
		P("helm_leather_4", "Mistwalker Hood", "Капюшон идущего в тумане", { { "evasion_inc", 12, 20 }, { "dex", 12, 20 } }), P("chest_leather_4", "Mistwalker Coat", "Куртка идущего в тумане", { { "life", 40, 60 }, { "l_def_inc", 35, 55 } }),
		P("boots_leather_4", "Mistwalker Boots", "Сапоги идущего в тумане", { { "mspd", 14, 20 }, { "dodge_cd", 10, 18 } }), P("cloak_shade", "Mistwalker Cloak", "Плащ идущего в тумане", { { "crit_inc", 20, 30 }, { "res_cold", 14, 22 } }) },
		{ [2] = { { "mspd", 6 }, { "evasion_inc", 20 } }, [3] = { { "crit_inc", 35 }, { "c_full", 20 } }, [4] = { { "dmg_more", 15 }, { "dodge_cd", 40 } } }),
	S("tidebound", "Tidebound", "Связанные приливом", "5ab8e8", 32, {
		P("helm_cloth_5", "Tidebound Circlet", "Обруч связанного приливом", { { "mana", 30, 45 }, { "cold_inc", 15, 25 } }), P("chest_cloth_5", "Tidebound Robe", "Роба связанного приливом", { { "l_def_inc", 40, 60 }, { "mana_regen_inc", 25, 40 } }),
		P("gloves_cloth_5", "Tidebound Wraps", "Обмотки связанного приливом", { { "cspd", 6, 10 }, { "int", 15, 22 } }), P("ring_sapphire", "Tidebound Ring", "Кольцо связанного приливом", { { "add_cold", 6, 12 }, { "res_cold", 10, 16 } }) },
		{ [2] = { { "cold_inc", 25 }, { "mana_inc", 10 } }, [3] = { { "chill_eff", 30 }, { "aoe", 15 } }, [4] = { { "cold_more", 20 }, { "lvl_cold", 2 }, { "freeze_ch", 10 } } }),
	S("sunforged", "Sunforged", "Кованные солнцем", "ffc83a", 40, {
		P("helm_templar_5", "Sunforged Visage", "Лик кованого солнцем", { { "l_def_inc", 40, 60 }, { "res_void", 12, 18 } }), P("chest_templar_6", "Sunforged Plate", "Латы кованого солнцем", { { "life", 60, 80 }, { "l_def_inc", 45, 65 } }),
		P("boots_templar_6", "Sunforged Greaves", "Поножи кованого солнцем", { { "mspd", 15, 20 }, { "res_fire", 20, 28 } }), P("mace_6", "Sunforged Mace", "Булава кованого солнцем", { { "l_phys_inc", 60, 90 }, { "l_fire", 35, 55 } }), P("amulet_gold", "Sunforged Sigil", "Знак кованого солнцем", { { "heal_inc", 15, 25 }, { "attr_all", 8, 14 } }) },
		{ [2] = { { "fire_inc", 30 }, { "heal_inc", 20 } }, [3] = { { "block", 5 }, { "aura_eff", 15 } }, [4] = { { "gx_fire", 25 } }, [5] = { { "fire_more", 20 }, { "life_regen_pct", 2 }, { "resmax_fire", 3 } } }),
	S("plaguebringer", "Plaguebringer", "Несущие мор", "8ac040", 48, {
		P("helm_shadow_6", "Plaguebringer Mask", "Маска несущего мор", { { "poison_dmg", 25, 40 }, { "l_def_inc", 40, 60 } }), P("gloves_shadow_6", "Plaguebringer Gloves", "Перчатки несущего мор", { { "poison_ch", 15, 25 }, { "aspd", 6, 10 } }),
		P("chest_shadow_7", "Plaguebringer Shroud", "Саван несущего мор", { { "life", 65, 90 }, { "dot_inc", 25, 40 } }), P("ring_void", "Plaguebringer Loop", "Петля несущего мор", { { "dot_inc", 18, 28 }, { "res_void", 10, 16 } }) },
		{ [2] = { { "poison_ch", 20 }, { "ail_dur", 20 } }, [3] = { { "poison_dmg", 50 }, { "aoe", 15 } }, [4] = { { "dot_more", 30 }, { "c_poison", 30 } } }),
	S("bonelord", "Bonelord", "Владыка костей", "d8d0c0", 50, {
		P("helm_cloth_7", "Bonelord Diadem", "Диадема владыки костей", { { "minion_dmg", 25, 40 }, { "mana", 40, 60 } }), P("chest_cloth_7", "Bonelord Vestment", "Облачение владыки костей", { { "l_def_inc", 50, 70 }, { "minion_life", 30, 45 } }),
		P("boots_cloth_7", "Bonelord Steps", "Поступь владыки костей", { { "mspd", 14, 20 }, { "minion_spd", 10, 18 } }), P("staff_7", "Bonelord Staff", "Посох владыки костей", { { "minion_dmg", 50, 75 }, { "cspd", 10, 16 } }) },
		{ [2] = { { "minion_n", 1 }, { "minion_dmg", 25 } }, [3] = { { "minion_life", 50 }, { "cdr", 12 } }, [4] = { { "minion_n", 2 }, { "lvl_minion", 2 }, { "dr", 6 } } }),
	S("stormlords", "Stormlord", "Повелитель бури", "f0e05a", 60, {
		P("helm_scale_8", "Stormlord Helm", "Шлем повелителя бури", { { "light_inc", 25, 40 }, { "l_def_inc", 50, 70 } }), P("chest_scale_8", "Stormlord Mail", "Кольчуга повелителя бури", { { "life", 80, 110 }, { "res_light", 25, 35 } }),
		P("gloves_scale_8", "Stormlord Grips", "Краги повелителя бури", { { "aspd", 9, 14 }, { "add_light", 14, 24 } }), P("boots_scale_8", "Stormlord Boots", "Сапоги повелителя бури", { { "mspd", 22, 28 }, { "shock_ch", 10, 16 } }), P("spear_8", "Stormlord Spear", "Копьё повелителя бури", { { "l_phys_inc", 80, 110 }, { "l_light", 80, 120 } }) },
		{ [2] = { { "shock_ch", 20 }, { "mspd", 6 } }, [3] = { { "light_inc", 50 }, { "shock_eff", 25 } }, [4] = { { "chain", 1 }, { "crit_inc", 50 } }, [5] = { { "light_more", 30 }, { "speed_more", 10 } } }),
	S("voidsworn", "Voidsworn", "Присягнувшие пустоте", "9a5aff", 75, {
		P("helm_shadow_9", "Voidsworn Visage", "Лик присягнувшего пустоте", { { "void_inc", 30, 45 }, { "l_def_inc", 60, 85 } }), P("chest_shadow_9", "Voidsworn Raiment", "Одеяние присягнувшего пустоте", { { "barrier", 60, 85 }, { "life", 80, 110 } }),
		P("gloves_shadow_9", "Voidsworn Touch", "Касание присягнувшего пустоте", { { "add_void", 16, 26 }, { "cspd", 9, 13 } }), P("boots_shadow_9", "Voidsworn Tread", "Шаг присягнувшего пустоте", { { "mspd", 24, 30 }, { "res_void", 20, 28 } }), P("cloak_abyss", "Voidsworn Shroud", "Саван присягнувшего пустоте", { { "res_elem", 12, 18 }, { "barrier_inc", 8, 14 } }) },
		{ [2] = { { "void_inc", 40 }, { "res_void", 15 } }, [3] = { { "gx_void", 12 }, { "barrier_inc", 15 } }, [4] = { { "pen_void", 12 }, { "leech", 1 } }, [5] = { { "void_more", 35 }, { "lvl_void", 2 }, { "dr", 6 } } }),
}
