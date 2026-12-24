--!nonstrict
-- Случайные свойства предметов: 8 ступеней по уровню предмета. p — префикс, s — суффикс.
-- { id, вид, куда, {статы}, от (ступень 1), до (ступень 8), вес, имя, степень роста }
local LVL = { 1, 9, 18, 28, 38, 50, 64, 80 }

local GROUP = {
	melee = { "sword", "axe", "mace", "dagger", "greatsword", "greataxe", "hammer", "spear", "scythe" },
	attack = { "sword", "axe", "mace", "dagger", "greatsword", "greataxe", "hammer", "spear", "scythe", "bow" },
	caster = { "wand", "staff", "tome" },
	weapon = { "sword", "axe", "mace", "dagger", "greatsword", "greataxe", "hammer", "spear", "scythe", "bow", "wand", "staff" },
	def = { "helm", "chest", "gloves", "boots", "shield" },
	body = { "helm", "chest", "gloves", "boots", "shield", "belt", "cloak" },
	jewelry = { "amulet", "ring", "relic" },
	all = { "helm", "chest", "gloves", "boots", "shield", "belt", "cloak", "amulet", "ring", "relic", "tome", "quiver" },
}
local function P(en, m, f, n, p) return { en = en, m = m, f = f, n = n, p = p } end
local function S(en, ru) return { en = "of " .. en, ru = ru } end

local L = {
	-- оружие
	{ "w_phys", "p", "attack", { "l_phys" }, 2, 60, 100, P("Heavy", "Тяжёлый", "Тяжёлая", "Тяжёлое", "Тяжёлые"), 1.6 },
	{ "w_phys_inc", "p", "attack", { "l_phys_inc" }, 18, 120, 100, P("Cruel", "Жестокий", "Жестокая", "Жестокое", "Жестокие") },
	{ "w_fire", "p", "weapon", { "l_fire" }, 3, 85, 70, P("Flaming", "Пылающий", "Пылающая", "Пылающее", "Пылающие"), 1.6 },
	{ "w_cold", "p", "weapon", { "l_cold" }, 3, 80, 70, P("Freezing", "Леденящий", "Леденящая", "Леденящее", "Леденящие"), 1.6 },
	{ "w_light", "p", "weapon", { "l_light" }, 3, 90, 70, P("Shocking", "Искрящий", "Искрящая", "Искрящее", "Искрящие"), 1.6 },
	{ "w_void", "p", "weapon", { "l_void" }, 5, 72, 35, P("Hollow", "Пустотный", "Пустотная", "Пустотное", "Пустотные"), 1.6 },
	{ "w_aspd", "s", "attack", { "l_aspd" }, 5, 24, 80, S("Haste", "спешки") },
	{ "w_crit", "s", "weapon", { "l_crit" }, 12, 60, 80, S("Precision", "точности") },
	{ "w_spell", "p", "caster", { "spell_inc" }, 12, 95, 110, P("Arcane", "Чародейский", "Чародейская", "Чародейское", "Чародейские") },
	{ "w_cspd", "s", "caster", { "cspd" }, 5, 22, 90, S("Incantation", "заклятий") },
	{ "w_spell_fire", "p", "caster", { "fire_inc" }, 14, 85, 60, P("Scorching", "Палящий", "Палящая", "Палящее", "Палящие") },
	{ "w_spell_cold", "p", "caster", { "cold_inc" }, 14, 85, 60, P("Frosty", "Морозящий", "Морозящая", "Морозящее", "Морозящие") },
	{ "w_spell_light", "p", "caster", { "light_inc" }, 14, 85, 60, P("Thunderous", "Громовой", "Громовая", "Громовое", "Громовые") },
	{ "w_spell_void", "p", "caster", { "void_inc" }, 14, 85, 45, P("Entropic", "Гибельный", "Гибельная", "Гибельное", "Гибельные") },
	{ "w_minion", "p", "caster", { "minion_dmg" }, 14, 85, 50, P("Commanding", "Повелевающий", "Повелевающая", "Повелевающее", "Повелевающие") },
	{ "w_dot", "p", "weapon", { "dot_inc" }, 12, 75, 45, P("Withering", "Иссушающий", "Иссушающая", "Иссушающее", "Иссушающие") },
	{ "w_lvl_attack", "s", "attack", { "lvl_attack" }, 1, 3, 18, S("the Master", "мастера"), 1.4 },
	{ "w_lvl_spell", "s", "caster", { "lvl_spell" }, 1, 3, 18, S("the Magus", "магистра"), 1.4 },
	{ "w_bleed", "s", "melee", { "bleed_ch" }, 10, 35, 50, S("Bleeding", "кровопускания") },
	{ "w_poison", "s", "attack", { "poison_ch" }, 10, 35, 50, S("Venom", "яда") },
	{ "w_ignite", "s", "weapon", { "ignite_ch" }, 10, 35, 40, S("Kindling", "розжига") },
	{ "w_freeze", "s", "weapon", { "freeze_ch" }, 5, 20, 40, S("Rime", "инея") },
	{ "w_shock", "s", "weapon", { "shock_ch" }, 10, 35, 40, S("Sparks", "искр") },
	{ "w_stun", "s", "melee", { "stun_ch" }, 6, 22, 40, S("Impact", "удара") },
	{ "w_leech", "s", "attack", { "leech" }, 0.6, 2.4, 45, S("the Leech", "пиявки") },
	{ "w_elem", "p", "weapon", { "elem_inc" }, 10, 60, 45, P("Elemental", "Стихийный", "Стихийная", "Стихийное", "Стихийные") },
	{ "w_pen", "s", "weapon", { "pen_elem" }, 4, 14, 25, S("Penetration", "пронзания") },
	{ "w_boss", "s", "weapon", { "c_boss" }, 10, 38, 30, S("the Slayer", "истребителя") },
	{ "q_proj", "s", "quiver", { "pierce" }, 1, 2, 30, S("Piercing", "пробивания"), 1.4 },
	{ "q_aspd", "s", "quiver", { "aspd" }, 4, 14, 70, S("Rapid Fire", "скорострельности") },
	{ "sh_block", "s", "shield", { "block" }, 3, 12, 80, S("the Wall", "стены") },
	{ "sh_thorns", "p", "shield,chest,belt", { "thorns" }, 4, 190, 50, P("Barbed", "Шипастый", "Шипастая", "Шипастое", "Шипастые"), 1.7 },
	-- защита
	{ "d_flat", "p", "def", { "l_def" }, 5, 160, 90, P("Sturdy", "Прочный", "Прочная", "Прочное", "Прочные"), 1.5 },
	{ "d_inc", "p", "def", { "l_def_inc" }, 12, 85, 90, P("Reinforced", "Укреплённый", "Укреплённая", "Укреплённое", "Укреплённые") },
	{ "life", "p", "body,jewelry", { "life" }, 8, 110, 130, P("Healthy", "Живучий", "Живучая", "Живучее", "Живучие"), 1.2 },
	{ "life_inc", "p", "chest,belt,amulet", { "life_inc" }, 3, 10, 40, P("Vital", "Полнокровный", "Полнокровная", "Полнокровное", "Полнокровные") },
	{ "mana", "p", "helm,gloves,boots,belt,cloak,jewelry,tome", { "mana" }, 8, 85, 90, P("Azure", "Лазурный", "Лазурная", "Лазурное", "Лазурные"), 1.2 },
	{ "barrier", "p", "belt,cloak,jewelry", { "barrier" }, 5, 65, 60, P("Shimmering", "Мерцающий", "Мерцающая", "Мерцающее", "Мерцающие"), 1.3 },
	{ "armour", "p", "belt,cloak,jewelry", { "armour" }, 12, 300, 45, P("Plated", "Бронированный", "Бронированная", "Бронированное", "Бронированные"), 1.5 },
	{ "evasion", "p", "belt,cloak,jewelry", { "evasion" }, 12, 300, 45, P("Nimble", "Юркий", "Юркая", "Юркое", "Юркие"), 1.5 },
	{ "r_fire", "s", "all", { "res_fire" }, 8, 42, 90, S("the Salamander", "саламандры") },
	{ "r_cold", "s", "all", { "res_cold" }, 8, 42, 90, S("the Yeti", "йети") },
	{ "r_light", "s", "all", { "res_light" }, 8, 42, 90, S("the Thunderbird", "буревестника") },
	{ "r_void", "s", "all", { "res_void" }, 6, 32, 55, S("the Void", "пустоты") },
	{ "r_elem", "s", "chest,shield,cloak,amulet,ring", { "res_elem" }, 4, 16, 35, S("the Rainbow", "радуги") },
	{ "regen", "s", "body,jewelry", { "life_regen" }, 1, 30, 60, S("Regrowth", "возрождения"), 1.6 },
	{ "mregen", "s", "helm,cloak,jewelry,caster", { "mana_regen_inc" }, 12, 60, 70, S("Clarity", "ясности") },
	{ "ail_avoid", "s", "boots,chest,shield,cloak", { "ail_avoid" }, 8, 32, 30, S("Purity", "чистоты") },
	{ "stun_res", "s", "helm,belt,shield", { "stun_res" }, 12, 48, 35, S("Steadfastness", "стойкости") },
	{ "dr", "s", "chest,shield", { "dr" }, 1, 5, 16, S("the Bastion", "бастиона") },
	{ "bar_rate", "s", "helm,chest,shield,relic", { "barrier_rate" }, 10, 40, 40, S("Renewal", "обновления") },
	-- атрибуты
	{ "str", "s", "all,melee", { "str" }, 5, 48, 70, S("the Bear", "медведя") },
	{ "dex", "s", "all,attack", { "dex" }, 5, 48, 70, S("the Fox", "лисы") },
	{ "int", "s", "all,caster", { "int" }, 5, 48, 70, S("the Owl", "совы") },
	{ "vit", "s", "all", { "vit" }, 5, 48, 70, S("the Ox", "вола") },
	{ "attr_all", "s", "amulet,relic,belt", { "attr_all" }, 3, 20, 30, S("Harmony", "гармонии") },
	-- нападение на доспехах и украшениях
	{ "a_phys", "p", "gloves,jewelry,quiver", { "add_phys" }, 1, 26, 60, P("Honed", "Заточенный", "Заточенная", "Заточенное", "Заточенные"), 1.6 },
	{ "a_fire", "p", "gloves,jewelry,quiver", { "add_fire" }, 1, 34, 50, P("Smouldering", "Тлеющий", "Тлеющая", "Тлеющее", "Тлеющие"), 1.6 },
	{ "a_cold", "p", "gloves,jewelry,quiver", { "add_cold" }, 1, 32, 50, P("Chilled", "Студёный", "Студёная", "Студёное", "Студёные"), 1.6 },
	{ "a_light", "p", "gloves,jewelry,quiver", { "add_light" }, 1, 36, 50, P("Humming", "Гудящий", "Гудящая", "Гудящее", "Гудящие"), 1.6 },
	{ "a_void", "p", "gloves,jewelry,quiver", { "add_void" }, 2, 28, 26, P("Darkened", "Омрачённый", "Омрачённая", "Омрачённое", "Омрачённые"), 1.6 },
	{ "crit_inc", "s", "gloves,helm,amulet,ring,relic,quiver,tome", { "crit_inc" }, 8, 38, 60, S("the Falcon", "сокола") },
	{ "crit_mult", "s", "gloves,amulet,relic,attack,caster", { "crit_mult" }, 8, 38, 50, S("Ferocity", "свирепости") },
	{ "aspd", "s", "gloves,ring,amulet", { "aspd" }, 3, 12, 50, S("Swiftness", "проворства") },
	{ "cspd", "s", "gloves,ring,amulet,relic", { "cspd" }, 3, 12, 50, S("the Seer", "провидца") },
	{ "mspd", "p", "boots", { "mspd" }, 6, 28, 130, P("Swift", "Быстрый", "Быстрая", "Быстрое", "Быстрые") },
	{ "mspd2", "s", "cloak,relic", { "mspd" }, 2, 8, 40, S("the Wind", "ветра") },
	{ "cdr", "s", "helm,amulet,relic,tome,boots", { "cdr" }, 3, 13, 40, S("Alacrity", "рвения") },
	{ "aoe", "s", "helm,relic,amulet,staff,hammer", { "aoe" }, 5, 20, 40, S("Expanse", "простора") },
	{ "dur", "s", "helm,relic,belt,tome", { "dur" }, 6, 24, 40, S("Ages", "эпох") },
	{ "loh", "s", "gloves,ring,attack", { "loh" }, 1, 16, 50, S("the Vampire", "вампира"), 1.4 },
	{ "lok", "s", "gloves,ring,cloak,attack", { "lok" }, 2, 60, 50, S("the Hunt", "охоты"), 1.6 },
	{ "mok", "s", "gloves,ring,cloak,caster", { "mok" }, 1, 16, 50, S("the Siphon", "вытягивания"), 1.4 },
	{ "attack_inc", "p", "gloves,amulet,relic", { "attack_inc" }, 8, 38, 45, P("Warlike", "Воинственный", "Воинственная", "Воинственное", "Воинственные") },
	{ "spell_inc", "p", "helm,amulet,relic", { "spell_inc" }, 8, 38, 45, P("Mystic", "Мистический", "Мистическая", "Мистическое", "Мистические") },
	{ "phys_inc", "p", "jewelry", { "phys_inc" }, 8, 34, 40, P("Brutal", "Свирепый", "Свирепая", "Свирепое", "Свирепые") },
	{ "fire_inc", "p", "jewelry", { "fire_inc" }, 8, 34, 40, P("Fiery", "Огненный", "Огненная", "Огненное", "Огненные") },
	{ "cold_inc", "p", "jewelry", { "cold_inc" }, 8, 34, 40, P("Icy", "Льдистый", "Льдистая", "Льдистое", "Льдистые") },
	{ "light_inc", "p", "jewelry", { "light_inc" }, 8, 34, 40, P("Stormy", "Грозовой", "Грозовая", "Грозовое", "Грозовые") },
	{ "void_inc", "p", "jewelry", { "void_inc" }, 8, 34, 28, P("Umbral", "Теневой", "Теневая", "Теневое", "Теневые") },
	{ "minion_dmg", "p", "helm,jewelry", { "minion_dmg" }, 8, 36, 30, P("Summoner's", "Призывающий", "Призывающая", "Призывающее", "Призывающие") },
	{ "minion_life", "s", "helm,chest,jewelry", { "minion_life" }, 8, 36, 28, S("the Flock", "стаи") },
	{ "trap_inc", "p", "gloves,relic,amulet", { "trap_inc" }, 8, 36, 24, P("Cunning", "Коварный", "Коварная", "Коварное", "Коварные") },
	{ "leech", "s", "ring,amulet", { "leech" }, 0.3, 1.2, 25, S("Bloodlust", "кровожадности") },
	-- добыча и удобство
	{ "rarity", "s", "helm,boots,gloves,jewelry,cloak", { "rarity" }, 6, 28, 45, S("Fortune", "удачи") },
	{ "gold", "s", "belt,ring,boots,cloak", { "gold" }, 8, 35, 30, S("Greed", "жадности") },
	{ "xp", "s", "helm,amulet,relic", { "xp" }, 2, 6, 14, S("Learning", "познания") },
	{ "potion_eff", "s", "belt", { "potion_eff" }, 6, 25, 60, S("the Alchemist", "алхимика") },
	{ "potion_gain", "p", "belt", { "potion_gain" }, 10, 40, 60, P("Brewer's", "Зельевой", "Зельевая", "Зельевое", "Зельевые") },
	{ "dodge_cd", "s", "boots,cloak", { "dodge_cd" }, 6, 24, 50, S("the Shadow", "тени") },
	{ "lvl_fire", "s", "amulet,helm,wand,staff", { "lvl_fire" }, 1, 2, 10, S("the Pyromancer", "пироманта"), 2 },
	{ "lvl_cold", "s", "amulet,helm,wand,staff", { "lvl_cold" }, 1, 2, 10, S("the Cryomancer", "криоманта"), 2 },
	{ "lvl_light", "s", "amulet,helm,wand,staff", { "lvl_light" }, 1, 2, 10, S("the Stormcaller", "громовержца"), 2 },
	{ "lvl_void", "s", "amulet,helm,wand,staff", { "lvl_void" }, 1, 2, 8, S("the Warlock", "чернокнижника"), 2 },
	{ "lvl_phys", "s", "amulet,helm,melee", { "lvl_phys" }, 1, 2, 10, S("the Champion", "чемпиона"), 2 },
	{ "lvl_minion", "s", "amulet,helm,tome", { "lvl_minion" }, 1, 2, 10, S("the Shepherd", "пастыря"), 2 },
	-- самоцветы дерева
	{ "j_life", "p", "jewel", { "life_inc" }, 3, 7, 60, P("Vivid", "Яркий", "Яркая", "Яркое", "Яркие") },
	{ "j_bar", "p", "jewel", { "barrier_inc" }, 4, 9, 45, P("Shielding", "Ограждающий", "Ограждающая", "Ограждающее", "Ограждающие") },
	{ "j_dmg", "p", "jewel", { "dmg_inc" }, 6, 14, 60, P("Potent", "Мощный", "Мощная", "Мощное", "Мощные") },
	{ "j_attack", "p", "jewel", { "attack_inc" }, 8, 18, 60, P("Battle", "Боевой", "Боевая", "Боевое", "Боевые") },
	{ "j_spell", "p", "jewel", { "spell_inc" }, 8, 18, 60, P("Glyphic", "Глифовый", "Глифовая", "Глифовое", "Глифовые") },
	{ "j_area", "p", "jewel", { "area_inc" }, 8, 18, 50, P("Blasting", "Взрывной", "Взрывная", "Взрывное", "Взрывные") },
	{ "j_proj", "p", "jewel", { "proj_inc" }, 8, 18, 50, P("Archer's", "Стрелковый", "Стрелковая", "Стрелковое", "Стрелковые") },
	{ "j_minion", "p", "jewel", { "minion_dmg" }, 8, 20, 40, P("Leading", "Ведущий", "Ведущая", "Ведущее", "Ведущие") },
	{ "j_dot", "p", "jewel", { "dot_inc" }, 8, 18, 40, P("Lingering", "Томящий", "Томящая", "Томящее", "Томящие") },
	{ "j_crit", "s", "jewel", { "crit_inc" }, 8, 20, 55, S("the Eye", "глаза") },
	{ "j_critm", "s", "jewel", { "crit_mult" }, 6, 16, 55, S("Potency", "силы") },
	{ "j_aspd", "s", "jewel", { "aspd" }, 2, 5, 50, S("Zeal", "усердия") },
	{ "j_cspd", "s", "jewel", { "cspd" }, 2, 5, 50, S("Enchanting", "чародейства") },
	{ "j_res", "s", "jewel", { "res_elem" }, 4, 10, 55, S("Resistance", "сопротивления") },
	{ "j_attr", "s", "jewel", { "attr_all" }, 4, 10, 50, S("Balance", "равновесия") },
	{ "j_cdr", "s", "jewel", { "cdr" }, 2, 5, 40, S("Readiness", "готовности") },
}

local Affixes = {}
for _, a in L do
	local on = {}
	for _, g in string.split(a[3], ",") do for _, k in GROUP[g] or { g } do on[k] = true end end
	local tiers = {}
	local v1, v8, pw = a[5], a[6], a[9] or 1
	local prev = 0
	for i, lvl in LVL do
		local c = v1 + (v8 - v1) * ((i - 1) / 7) ^ pw
		local lo, hi = c * 0.88, c * 1.12
		if v8 <= 3 and v1 == 1 then -- целые «+1 к уровню»
			lo = math.floor(c + 0.35)
			hi = lo
		elseif v8 < 4 then lo, hi = math.floor(lo * 10 + 0.5) / 10, math.floor(hi * 10 + 0.5) / 10
		else
			lo = math.max(1, math.floor(lo + 0.5))
			hi = math.max(lo, math.floor(hi + 0.5))
			if lo <= prev then lo = prev hi = math.max(hi, lo) end
			prev = hi
		end
		tiers[i] = { lvl, lo, hi }
	end
	Affixes[a[1]] = { id = a[1], kind = a[2], on = on, stats = a[4], tiers = tiers, w = a[7], name = a[8] }
end
return Affixes
