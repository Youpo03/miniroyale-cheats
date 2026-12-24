--!nonstrict
--[[ Зелья на поясе (клавиши 1–4). Не расходуются навсегда: заряды копятся с убийств и полностью наполняются в городе.
Уровень зелья повышает алхимик Фенник. val — сила на 1 и 10 уровне, now — доля действия сразу. ]]
local function F(id, icon, color, lvl, en, ru, den, dru, val, dur, extra)
	local t = { id = id, icon = icon, color = color, lvl = lvl, name = { en = en, ru = ru }, desc = { en = den, ru = dru }, val = val, dur = dur }
	for k, v in extra or {} do t[k] = v end
	return t
end
return {
	F("life", "health-potion", "ff4a5a", 1, "Life Potion", "Зелье жизни", "Restores {v}% of Life, half of it at once", "Восстанавливает {v}% здоровья, половину — сразу", { 40, 75 }, 3, { heal = true, now = 0.5 }),
	F("mana", "magic-potion", "4a8aff", 1, "Mana Potion", "Зелье маны", "Restores {v}% of Mana", "Восстанавливает {v}% маны", { 45, 80 }, 2, { mana = true }),
	F("barrier", "potion-ball", "8ae0ff", 8, "Barrier Potion", "Зелье барьера", "Grants a Barrier worth {v}% of maximum Life", "Даёт барьер в {v}% максимума здоровья", { 18, 42 }, 8, { barrier = true }),
	F("speed", "square-bottle", "7aff8a", 12, "Swift Potion", "Зелье прыти", "{v}% increased Movement Speed and faster cooldowns", "+{v}% скорости передвижения и быстрее перезарядка", { 20, 38 }, 6, { buff = "fl_speed" }),
	F("stone", "round-potion", "b8a080", 18, "Stone Potion", "Зелье камня", "{v}% increased Armour, 6% less Damage taken", "+{v}% брони, получаемый урон меньше на 6%", { 40, 130 }, 7, { buff = "fl_stone" }),
	F("rage", "fizzing-flask", "ff7a3a", 24, "Rage Potion", "Зелье гнева", "{v}% more Damage", "На {v}% больше урона", { 12, 26 }, 7, { buff = "fl_rage" }),
	F("ward", "standing-potion", "a0b8ff", 30, "Ward Potion", "Зелье оберега", "+{v}% to Elemental Resistances, cleanses Ailments", "+{v}% к сопротивлению стихиям, снимает недуги", { 15, 35 }, 7, { buff = "fl_ward", cleanse = true }),
	F("greed", "drink-me", "ffd84a", 36, "Greed Potion", "Зелье жадности", "{v}% increased Rarity and Gold", "+{v}% редкости и золота", { 25, 70 }, 10, { buff = "fl_greed" }),
}
