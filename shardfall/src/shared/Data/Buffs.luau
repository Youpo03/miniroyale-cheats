--!nonstrict
--[[ Временные эффекты. mods — свойства на один заряд; v — «подставь силу эффекта»; max — предел зарядов;
flag — особое правило движка: ambush (следующий удар критический), undying (не умирает), iframe (неуязвим), root, stun, freeze, blind.
Эффекты навыков (кличи, ауры, стойки) создаются движком на лету с id "sk_<умение>". bad — вредный эффект. ]]
local function B(id, icon, color, en, ru, mods, extra)
	local t = { id = id, icon = icon, color = color, name = { en = en, ru = ru }, mods = mods }
	for k, v in extra or {} do t[k] = v end
	return t
end
return {
	-- от предметов и подклассов
	B("frenzy", "enrage", "ff7a4a", "Frenzy", "Исступление", { { "aspd", 3 }, { "cspd", 3 }, { "mspd", 1 } }, { max = 8 }),
	B("surge", "burning-meteor", "c080ff", "Arcane Surge", "Чародейский прилив", { { "spell_more", "v" } }),
	B("alchemy", "bubbling-flask", "8aff9a", "Living Alchemy", "Живая алхимия", { { "dmg_inc", "v" } }),
	B("ambush", "ninja-heroic-stance", "9a6aff", "Ambush", "Засада", {}, { flag = "ambush" }),
	B("surge_speed", "wingfoot", "a0ffe0", "Slipstream", "Воздушный поток", { { "aspd", 20 }, { "cspd", 20 } }),
	B("fortify", "stone-tower", "c8c8b8", "Fortify", "Укрепление", { { "dr", 8 } }),
	B("momentum", "running-ninja", "b0ffd0", "Momentum", "Разгон", { { "mspd", 14 } }),
	B("undying", "angel-wings", "fff2b0", "Undying", "Бессмертие", {}, { flag = "undying" }),
	B("iframe", "ghost", "ffffff", "Untouchable", "Неуязвимость", {}, { flag = "iframe" }),
	B("smoke", "smoke-bomb", "a0a0b0", "Shrouded", "Завеса", { { "evasion_more", 40 }, { "crit_inc", 40 }, { "mspd", 15 } }),
	-- эликсиры и еда
	B("elixir_xp", "bubbling-flask", "b0ff9a", "Insight", "Озарение", { { "xp", 30 } }, { save = true }),
	B("elixir_luck", "standing-potion", "ffd86a", "Fortune", "Удача", { { "rarity", 30 } }, { save = true }),
	B("elixir_might", "potion-ball", "ff7a5a", "Might", "Мощь", { { "dmg_more", 15 } }, { save = true }),
	B("elixir_stone", "round-potion", "b8a888", "Stone Skin", "Каменная кожа", { { "dr", 10 } }, { save = true }),
	B("food", "sliced-bread", "e0b070", "Eating", "Трапеза", { { "life_regen_pct", "v" } }),
	B("rested", "campfire", "ffb870", "Rested", "Отдых", { { "xp", 10 }, { "life_regen_pct", 1 } }, { save = true }),
	-- зелья пояса
	B("fl_speed", "wingfoot", "a0ffa0", "Swift Potion", "Зелье прыти", { { "mspd", "v" }, { "cdr", 10 } }, { potion = true }),
	B("fl_stone", "stone-tower", "c0b090", "Stone Potion", "Зелье камня", { { "armour_inc", "v" }, { "dr", 6 } }, { potion = true }),
	B("fl_rage", "enrage", "ff6a4a", "Rage Potion", "Зелье гнева", { { "dmg_more", "v" } }, { potion = true }),
	B("fl_ward", "rainbow-star", "a0d8ff", "Ward Potion", "Зелье оберега", { { "res_elem", "v" }, { "ail_avoid", 50 } }, { potion = true }),
	B("fl_greed", "two-coins", "ffd84a", "Greed Potion", "Зелье жадности", { { "rarity", "v" }, { "gold", "v" } }, { potion = true }),
	B("fl_life", "health-potion", "ff5a6a", "Life Potion", "Зелье жизни", { { "life_regen_pct", "v" } }, { potion = true }),
	B("fl_mana", "magic-potion", "5a9aff", "Mana Potion", "Зелье маны", {}, { potion = true }),
	-- святилища подземелий и мира
	B("shrine_might", "sword-brandish", "ff8a5a", "Shrine of Might", "Святилище мощи", { { "dmg_more", 25 } }),
	B("shrine_haste", "sprint", "a0ffa0", "Shrine of Haste", "Святилище прыти", { { "aspd", 25 }, { "cspd", 25 }, { "mspd", 20 } }),
	B("shrine_guard", "shield-reflect", "8ac0ff", "Shrine of Warding", "Святилище защиты", { { "dr", 20 } }),
	B("shrine_fortune", "clover", "ffe070", "Shrine of Fortune", "Святилище удачи", { { "rarity", 60 }, { "gold", 60 } }),
	B("shrine_arcane", "crystal-ball", "c090ff", "Shrine of the Arcane", "Святилище чар", { { "mana_cost", -60 }, { "cdr", 35 } }),
	B("shrine_blood", "bleeding-heart", "ff5a7a", "Shrine of Blood", "Святилище крови", { { "leech", 2.5 }, { "life_regen_pct", 2 } }),
	-- события сервера
	B("ev_eclipse", "moon", "b08aff", "Eclipse", "Затмение", { { "xp", 40 }, { "rarity", 30 } }),
	B("ev_festival", "party-popper", "ffb0d0", "Hearth Festival", "Праздник Очага", { { "xp", 25 }, { "gold", 50 } }),
	-- вредные
	B("slow", "snail", "b0a080", "Slowed", "Замедление", { { "mspd", "v" } }, { bad = true }),
	B("root", "vine-leaf", "80a050", "Rooted", "Обездвижен", {}, { bad = true, flag = "root" }),
	B("stun", "star-swirl", "fff0a0", "Stunned", "Оглушение", {}, { bad = true, flag = "stun" }),
	B("freeze", "ice-cube", "a0e8ff", "Frozen", "Заморозка", {}, { bad = true, flag = "freeze" }),
	B("chill", "snowflake-1", "80d0ff", "Chilled", "Охлаждение", { { "mspd", -20 }, { "aspd", -15 }, { "cspd", -15 } }, { bad = true }),
	B("shock", "lightning-frequency", "ffe64a", "Shocked", "Шок", { { "dmg_taken", 20 } }, { bad = true }),
	B("ignite", "flame", "ff7a2a", "Burning", "Горение", {}, { bad = true, dot = "fire" }),
	B("bleed", "droplets", "e02a3a", "Bleeding", "Кровотечение", {}, { bad = true, dot = "phys", max = 5 }),
	B("poison", "poison-bottle", "80d04a", "Poisoned", "Отравление", {}, { bad = true, dot = "void", max = 20 }),
	B("mark", "death-note", "c04080", "Marked", "Метка смерти", { { "dmg_taken", "v" } }, { bad = true }),
	B("weaken", "broken-heart", "a08060", "Frailty", "Слабость", { { "dmg_more", "-v" }, { "res_elem", "-v" }, { "res_void", "-v" } }, { bad = true }),
	B("drain", "death-juice", "90ff90", "Soul Drain", "Иссушение", {}, { bad = true, dot = "void" }),
	B("blind", "blindfold", "787078", "Blinded", "Ослепление", {}, { bad = true, flag = "blind" }),
	B("mob_haste", "drum", "ffc04a", "War Drums", "Боевые барабаны", {}, {}),
}
