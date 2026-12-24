--!nonstrict
-- Классы: стартовые атрибуты, угол стартовой точки в древе, стартовое снаряжение и навыки.
local function C(id, icon, color, en, ru, den, dru, attr, angle, gear, skills, perLvl, diff)
	return { id = id, icon = icon, color = color, name = { en = en, ru = ru }, desc = { en = den, ru = dru }, attr = attr, angle = angle, gear = gear, skills = skills, perLvl = perLvl, diff = diff }
end
return {
	C("warrior", "viking-helmet", "e0673c", "Warrior", "Воин", "Heavy armour, crushing blows and a voice that carries over the battle.", "Тяжёлые доспехи, сокрушительные удары и голос, который слышен через всё поле боя.",
		{ str = 20, dex = 8, int = 6, vit = 16 }, 210, { main = "axe_1", off = "shield_1", chest = "chest_plate_1", boots = "boots_plate_1" }, { "cleave" }, { str = 2, vit = 1 }, 1),
	C("paladin", "templar-shield", "f0c860", "Paladin", "Паладин", "Sunlight, shield and auras. Hard to kill, good to have nearby.", "Солнечный свет, щит и ауры. Его трудно убить и приятно видеть рядом.",
		{ str = 16, dex = 6, int = 14, vit = 14 }, 150, { main = "mace_1", off = "shield_1", chest = "chest_plate_1", boots = "boots_plate_1" }, { "holy_strike" }, { str = 1, int = 1, vit = 1 }, 1),
	C("mage", "wizard-staff", "6fa0ff", "Mage", "Маг", "Fire, frost, lightning, the dead and the void. Fragile until it is too late for the enemy.", "Огонь, холод, молния, мёртвые и пустота. Хрупок — но врагу обычно уже поздно радоваться.",
		{ str = 5, dex = 9, int = 24, vit = 12 }, 90, { main = "staff_1", chest = "chest_cloth_1", boots = "boots_cloth_1" }, { "fireball" }, { int = 3 }, 2),
	C("assassin", "hooded-assassin", "9a6ae0", "Shadow", "Тень", "Poison, critical hits and never being where the blow lands.", "Яд, критические удары и умение не быть там, куда бьют.",
		{ str = 7, dex = 20, int = 12, vit = 11 }, 30, { main = "dagger_1", off = "dagger_1", chest = "chest_leather_1", boots = "boots_leather_1" }, { "viper_strike" }, { dex = 2, int = 1 }, 3),
	C("ranger", "robin-hood-hat", "6fc86a", "Ranger", "Следопыт", "Bow, traps and beasts. The fight ends before the enemy gets close.", "Лук, ловушки и звери. Бой кончается раньше, чем враг подойдёт.",
		{ str = 8, dex = 23, int = 7, vit = 12 }, 330, { main = "bow_1", off = "quiver_1", chest = "chest_leather_1", boots = "boots_leather_1" }, { "power_shot" }, { dex = 3 }, 1),
	C("blademaster", "sword-array", "e0e0f0", "Blademaster", "Мастер клинка", "Two blades, footwork and a wave of steel.", "Два клинка, работа ног и волна стали.",
		{ str = 15, dex = 16, int = 5, vit = 14 }, 270, { main = "sword_1", off = "sword_1", chest = "chest_leather_1", boots = "boots_leather_1" }, { "flurry" }, { str = 1, dex = 2 }, 2),
	C("wanderer", "walk", "f08ae8", "Wanderer", "Странник", "Belongs to no path and may take any. For those who like to invent their own builds.", "Не принадлежит ни одному пути и может пойти любым. Для тех, кто любит придумывать сборки сам.",
		{ str = 12, dex = 12, int = 12, vit = 14 }, 0, { main = "sword_1", off = "tome_1", chest = "chest_leather_1", boots = "boots_leather_1" }, { "shard_burst" }, { str = 1, dex = 1, int = 1 }, 3),
}
