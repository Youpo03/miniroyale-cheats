--!nonstrict
-- Резонансы: сочетания самоцветов во всём снаряжении. Игрок открывает их сам, экспериментируя.
-- need — сколько камней каждого вида нужно; tier — минимальная огранка; mods/eff — награда; color — цвет ауры.
local function R(id, en, ru, need, tier, color, mods, eff, den, dru)
	return { id = id, name = { en = en, ru = ru }, need = need, tier = tier, color = color, mods = mods, eff = eff, desc = den and { en = den, ru = dru } or nil }
end
return {
	R("pyre", "Pyre", "Кострище", { ruby = 3 }, 1, "ff5a2a", { { "fire_inc", 20 }, { "ignite_ch", 15 } }),
	R("glacier", "Glacier", "Ледник", { sapphire = 3 }, 1, "6fc4ff", { { "cold_inc", 20 }, { "freeze_ch", 8 } }),
	R("tempest", "Tempest", "Буря", { topaz = 3 }, 1, "ffe35a", { { "light_inc", 20 }, { "shock_ch", 15 } }),
	R("serpent", "Serpent", "Змей", { emerald = 3 }, 1, "4ae07c", { { "poison_dmg", 30 }, { "aspd", 5 } }),
	R("eclipse", "Eclipse", "Затмение", { amethyst = 3 }, 1, "a24dff", { { "void_inc", 20 }, { "dot_inc", 15 } }),
	R("prism", "Prism", "Призма", { diamond = 3 }, 2, "f0fbff", { { "res_elem", 10 }, { "resmax_all", 1 } }),
	R("bastion", "Bastion", "Бастион", { onyx = 3 }, 1, "6a6480", { { "armour_inc", 25 }, { "dr", 3 } }),
	R("fortune", "Fortune's Smile", "Улыбка удачи", { opal = 3 }, 1, "ffc2ea", { { "rarity", 25 }, { "gold", 20 } }),
	R("moonlight", "Moonlight", "Лунный свет", { moonstone = 3 }, 1, "cfeaff", { { "minion_dmg", 20 }, { "minion_n", 1 } }),
	R("carapace", "Carapace", "Панцирь", { amber = 3 }, 1, "ffa53d", { { "thorns_inc", 60 }, { "life_regen_pct", 0.8 } }),
	R("inferno_storm", "Firestorm", "Огненная буря", { ruby = 2, topaz = 2 }, 2, "ff9a2e", { { "elem_inc", 18 } }, { on = "crit", ch = 25, cd = 1, act = "nova", dt = "fire", k = 0.6, r = 12 }, "Critical Hits have 25% chance to erupt in flame", "Критические удары с шансом 25% вызывают огненный взрыв"),
	R("shatter", "Shatter", "Раскол", { sapphire = 2, onyx = 2 }, 2, "9fd4ff", { { "c_chill", 25 } }, { on = "kill", ch = 100, cd = 0.3, act = "nova", dt = "cold", k = 0.4, r = 11, need = "chill" }, "Chilled enemies explode on death", "Охлаждённые враги взрываются при гибели"),
	R("toxic_shade", "Toxic Shade", "Ядовитая тень", { emerald = 2, amethyst = 2 }, 2, "7dc46a", { { "poison_ch", 15 }, { "dot_more", 8 } }),
	R("blood_oath", "Blood Oath", "Клятва крови", { ruby = 2, onyx = 2 }, 2, "c22a3a", { { "bleed_ch", 15 }, { "leech", 0.8 } }),
	R("aurora", "Aurora", "Полярное сияние", { sapphire = 2, opal = 1, moonstone = 1 }, 2, "8affdf", { { "mana_regen_inc", 40 }, { "barrier_rate", 25 } }),
	R("thunderhide", "Thunderhide", "Громовая шкура", { topaz = 2, amber = 2 }, 2, "ffd06a", { { "res_light", 15 } }, { on = "hurt", ch = 30, cd = 1.5, act = "chain", dt = "light", k = 0.8, n = 4 }, "When hit, 30% chance to strike back with chain lightning", "При получении удара с шансом 30% отвечает цепной молнией"),
	R("sunblade", "Sunblade", "Солнечный клинок", { ruby = 1, topaz = 1, diamond = 2 }, 3, "fff0a8", { { "crit_mult", 20 }, { "c_full", 15 } }),
	R("night_hunt", "Night Hunt", "Ночная охота", { emerald = 2, topaz = 1, amethyst = 1 }, 3, "6fe0a0", { { "crit_inc", 30 }, { "mspd", 5 } }),
	R("elements", "Elemental Accord", "Согласие стихий", { ruby = 1, sapphire = 1, topaz = 1, diamond = 1 }, 3, "ffffff", { { "elem_inc", 15 }, { "pen_elem", 6 } }),
	R("deep_one", "Voice of the Deep", "Глас глубин", { amethyst = 2, sapphire = 1, onyx = 1 }, 3, "5a4dff", { { "void_inc", 15 }, { "gx_void", 5 } }),
	R("guardian", "Guardian's Vow", "Обет стража", { onyx = 2, amber = 1, diamond = 1 }, 3, "d8d0b8", { { "block", 5 }, { "life_inc", 5 } }),
	R("shepherd", "Shepherd of Souls", "Пастырь душ", { moonstone = 2, amethyst = 2 }, 4, "c8a8ff", { { "minion_life", 25 }, { "minion_spd", 15 }, { "minion_dmg", 15 } }),
	R("golden_age", "Golden Age", "Золотой век", { opal = 2, amber = 1, topaz = 1 }, 4, "ffe08a", { { "quantity", 8 }, { "xp", 4 } }),
	R("shardheart", "Shardheart", "Сердце осколков", { ruby = 1, sapphire = 1, topaz = 1, emerald = 1, amethyst = 1, diamond = 1, onyx = 1, opal = 1 }, 5, "ff8af0", { { "dmg_more", 10 }, { "attr_all", 20 } }),
	R("last_light", "Last Light", "Последний свет", { diamond = 4 }, 6, "ffffff", { { "c_low", 40 }, { "dr", 4 } }, { on = "lowlife", ch = 100, cd = 40, act = "barrier", pct = 60 }, "Falling to low Life grants a barrier (40 s)", "При низком здоровье даёт барьер (раз в 40 с)"),
	R("dragon_king", "Dragon King", "Король драконов", { ruby = 4 }, 6, "ff3a1a", { { "fire_more", 10 }, { "resmax_fire", 3 }, { "ignite_dmg", 40 } }),
	R("worldroot", "Worldroot", "Корень мира", { emerald = 2, amber = 2 }, 5, "a0d060", { { "life_regen_pct", 1.5 }, { "heal_inc", 20 } }),
	R("void_star", "Void Star", "Звезда пустоты", { amethyst = 3, diamond = 1 }, 6, "7a2cff", { { "pen_void", 10 }, { "void_more", 8 } }, { on = "kill", ch = 20, cd = 1, act = "bolt", dt = "void", k = 0.7, n = 3 }, "Kills have 20% chance to release void stars", "Убийства с шансом 20% выпускают звёзды пустоты"),
}
