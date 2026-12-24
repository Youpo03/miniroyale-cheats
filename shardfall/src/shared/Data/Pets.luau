--!nonstrict
--[[ Питомцы: спутники, а не «кнопка победы». Бонус небольшой, растёт с уровнем питомца (1–30), вторая способность открывается на 15.
arch/look — конструктор модели (Models/Monsters), src — откуда берётся: egg (яйца зверолова), quest, boss_*, abyss, ach, guild. ]]
local function P(id, r, en, ru, den, dru, arch, look, m1, m2, src, perk)
	return { id = id, r = r, name = { en = en, ru = ru }, desc = { en = den, ru = dru }, arch = arch, look = look, m1 = m1, m2 = m2, src = src, perk = perk }
end
return {
	P("ember_fox", 2, "Ember Fox", "Уголёк-лис", "Warms your boots at night.", "Ночью греет сапоги.", "wolf", { fur = "e0703a", belly = "fff0d8", eye = "ffd04a", size = 0.42, tail = "big" }, { "fire_inc", 4, 10 }, { "res_fire", 6 }, "egg"),
	P("moss_slime", 1, "Moss Slime", "Мшистый слизень", "Loyal. Slightly sticky.", "Верный. Слегка липкий.", "slime", { color = "8ad06a", size = 0.5 }, { "life", 8, 60 }, { "life_regen_pct", 0.4 }, "egg"),
	P("copper_owl", 2, "Copper Owl", "Медная сова", "Knows the answer. Won't tell.", "Знает ответ. Не скажет.", "flyer", { body = "b87a4a", wing = "8a5a3a", kind = "bird", size = 0.5 }, { "xp", 2, 5 }, { "mana_regen_inc", 15 }, "egg"),
	P("gold_scarab", 3, "Gilded Scarab", "Золотой скарабей", "Brings coins. Do not ask whose.", "Приносит монеты. Не спрашивай чьи.", "scarab", { shell = "e8b830", glow = "fff0a0", size = 0.7 }, { "gold", 8, 25 }, { "rarity", 6 }, "egg", "coins"),
	P("frost_pup", 3, "Frost Pup", "Ледяной щенок", "Will be a wolf one day. Not today.", "Когда-нибудь станет волком. Не сегодня.", "wolf", { fur = "e0f0ff", belly = "ffffff", eye = "50c0ff", size = 0.4 }, { "cold_inc", 4, 10 }, { "res_cold", 6 }, "egg"),
	P("storm_ray_pup", 3, "Little Storm Ray", "Грозовой скатик", "Purrs at 220 volts.", "Мурчит на 220 вольт.", "flyer", { body = "5a8ae8", wing = "9ad0ff", kind = "ray", size = 0.45 }, { "light_inc", 4, 10 }, { "res_light", 6 }, "egg"),
	P("lantern_moth", 2, "Lantern Moth", "Мотылёк-фонарик", "Never lets you walk in the dark.", "Не даёт ходить в темноте.", "flyer", { body = "fff0c0", wing = "ffd890", kind = "moth", size = 0.5, light = true }, { "pickup", 20, 60 }, { "rarity", 5 }, "egg", "pickup"),
	P("mini_golem", 3, "Pebble", "Камешек", "Thinks it is a mountain.", "Считает себя горой.", "brute", { stone = "a09080", glow = "ffd080", size = 0.38, rock = true }, { "armour_inc", 4, 12 }, { "dr", 1.5 }, "egg"),
	P("shade_cat", 4, "Shade Cat", "Теневая кошка", "Sits where the shadow is the warmest.", "Сидит там, где тень теплее.", "wolf", { fur = "3a3050", belly = "5a4a7a", eye = "d080ff", size = 0.4, tail = "cat", ears = "cat" }, { "crit_inc", 8, 20 }, { "dodge_cd", 8 }, "egg"),
	P("bone_imp", 4, "Bone Clerk", "Костяной писарь", "Counts your victories. Approximately.", "Считает твои победы. Примерно.", "humanoid", { style = "skeleton", bone = "f0e8d0", cloth = "6a3a5a", size = 0.45, hat = true }, { "minion_dmg", 6, 16 }, { "skill_xp", 10 }, "boss_foreman"),
	P("tide_spirit", 4, "Tide Spirit", "Дух прилива", "A piece of Morwen that wanted to see the sea.", "Частица Морвейн, которой хотелось увидеть море.", "wraith", { cloth = "a8f0e8", glow = "70ffe8", size = 0.5 }, { "barrier_inc", 4, 11 }, { "mana_inc", 5 }, "boss_morwen"),
	P("sun_sphinx", 4, "Sphinx Kitten", "Котёнок сфинкса", "Asks riddles. All about food.", "Загадывает загадки. Все про еду.", "wolf", { fur = "e8c070", belly = "fff0c8", eye = "40d0c0", size = 0.42, tail = "cat", ears = "cat", crown = true }, { "attr_all", 2, 8 }, { "heal_inc", 8 }, "boss_sekhar"),
	P("void_eye", 5, "Curious Eye", "Любопытный глаз", "Blinks once for yes. Never blinks twice.", "Моргает один раз — «да». Дважды не моргал ни разу.", "eye", { flesh = "4a3080", iris = "ff70ff", size = 0.5 }, { "void_inc", 5, 12 }, { "res_void", 8 }, "abyss"),
	P("ash_drake", 5, "Ash Hatchling", "Пепельный дракончик", "Kalder is not the last one after all.", "Выходит, Кальдер всё-таки не последний.", "dragon", { scale = "7a3a34", belly = "ffb070", wing = "a04a3a", glow = "ff8a3a", size = 0.32 }, { "dmg_inc", 4, 12 }, { "c_boss", 6 }, "wb_drake"),
	P("heart_sprite", 5, "Heartspark", "Искра Сердца", "Warm. Remembers your name.", "Тёплая. Помнит твоё имя.", "crawler", { crystal = "ff90f0", core = "ffffff", size = 0.6, float = true }, { "life_inc", 1, 4 }, { "dmg_more", 3 }, "quest"),
	P("guild_banner", 4, "Banner Bearer", "Знаменосец", "Carries the guild colours and the snacks.", "Несёт цвета гильдии и бутерброды.", "goblin", { skin = "8ac05a", cloth = "4a6ad0", size = 0.5, banner = true }, { "aura_eff", 3, 8 }, { "xp", 3 }, "guild"),
}
