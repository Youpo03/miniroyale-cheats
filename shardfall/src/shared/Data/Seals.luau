--!nonstrict
-- Печати Бездны: испытания бесконечного подземелья. Каждый ярус даёт набор печатей; чем выше ярус, тем их больше.
-- from — с какого яруса встречаются; mob — изменения монстров; hero — изменения героев; rule — правило движка подземелья.
local function S(id, icon, en, ru, den, dru, from, d)
	d.id, d.icon, d.name, d.desc, d.from = id, icon, { en = en, ru = ru }, { en = den, ru = dru }, from
	return d
end
return {
	S("fury", "enrage", "Fury", "Ярость", "Monsters deal 25% more damage", "Монстры наносят на 25% больше урона", 1, { mob = { dmg = 1.25 } }),
	S("hide", "leather-armor", "Thick Hide", "Толстая шкура", "Monsters have 35% more life", "У монстров на 35% больше здоровья", 1, { mob = { life = 1.35 } }),
	S("horde", "minions", "Horde", "Орда", "40% more monsters", "Монстров на 40% больше", 2, { mob = { count = 1.4 } }),
	S("swift", "running-ninja", "Haste", "Спешка", "Monsters are 25% faster", "Монстры на 25% быстрее", 3, { mob = { spd = 1.25 } }),
	S("elite", "crowned-skull", "Nobility", "Знать", "Twice as many elites, with one more trait", "Элиты вдвое больше, и у неё на одно свойство больше", 4, { mob = { elite = 2, traits = 1 } }),
	S("volcanic", "volcano", "Volcanic", "Вулканы", "Fire erupts under your feet", "Под ногами извергается огонь", 5, { rule = "volcanic" }),
	S("dusk", "moon", "Dusk", "Сумерки", "Healing is 30% weaker", "Исцеление слабее на 30%", 5, { hero = { { "heal_inc", -30 }, { "potion_eff", -30 } } }),
	S("shield", "bordered-shield", "Warded", "Обереги", "Monsters resist elements by 25%", "У монстров +25% к сопротивлениям", 6, { mob = { res = 25 } }),
	S("explosive", "bright-explosion", "Volatile", "Взрывные", "Slain monsters explode", "Убитые монстры взрываются", 7, { rule = "explosive" }),
	S("curse", "cursed-star", "Weight of Sins", "Груз грехов", "All your Resistances are lowered by 15%", "Все ваши сопротивления ниже на 15%", 8, { hero = { { "res_elem", -15 }, { "res_void", -15 } } }),
	S("hunter", "hunting-horn", "The Hunter", "Охотник", "Something hunts you through the halls", "По залам за вами кто-то охотится", 10, { rule = "hunter" }),
	S("drain", "energy-breath", "Thirst", "Жажда", "Mana regenerates 50% slower", "Мана восстанавливается вдвое медленнее", 11, { hero = { { "mana_regen_inc", -50 } } }),
	S("tyrant", "imperial-crown", "Tyrant", "Тиран", "The boss has 50% more life and hits 20% harder", "У босса на 50% больше здоровья, бьёт на 20% сильнее", 12, { mob = { bossLife = 1.5, bossDmg = 1.2 } }),
	S("gloom", "eye-target", "Gloom", "Мрак", "You see less, monsters are louder", "Видно хуже, зато монстров слышно лучше", 13, { rule = "gloom" }),
	S("twins", "two-shadows", "Twins", "Близнецы", "Two bosses instead of one", "Два босса вместо одного", 18, { rule = "twins" }),
	S("reaper", "grim-reaper", "Reaper's Clock", "Часы жнеца", "Time is shorter by a quarter", "Времени на четверть меньше", 15, { rule = "clock" }),
}
