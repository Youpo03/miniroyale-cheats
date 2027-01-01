--!nonstrict
-- Основы предметов. Строятся из типов × 10 ступеней материала, поэтому новый тип = одна строка.
local Balance = require(script.Parent.Balance)

local TIER_LVL = { 1, 8, 16, 24, 32, 40, 50, 60, 75, 90 }

local function A(en, m, f, n, p) return { en = en, m = m, f = f, n = n, p = p } end
local MAT = {
	metal = {
		A("Rusty", "Ржавый", "Ржавая", "Ржавое", "Ржавые"), A("Iron", "Железный", "Железная", "Железное", "Железные"),
		A("Steel", "Стальной", "Стальная", "Стальное", "Стальные"), A("Ambersteel", "Янтарный", "Янтарная", "Янтарное", "Янтарные"),
		A("Frostforged", "Морозный", "Морозная", "Морозное", "Морозные"), A("Ashen", "Пепельный", "Пепельная", "Пепельное", "Пепельные"),
		A("Shardsteel", "Осколочный", "Осколочная", "Осколочное", "Осколочные"), A("Starsteel", "Звёздный", "Звёздная", "Звёздное", "Звёздные"),
		A("Abyssal", "Глубинный", "Глубинная", "Глубинное", "Глубинные"), A("Primordial", "Первозданный", "Первозданная", "Первозданное", "Первозданные"),
	},
	wood = {
		A("Crooked", "Кривой", "Кривая", "Кривое", "Кривые"), A("Yew", "Тисовый", "Тисовая", "Тисовое", "Тисовые"),
		A("Bogwood", "Болотный", "Болотная", "Болотное", "Болотные"), A("Sunwood", "Солнечный", "Солнечная", "Солнечное", "Солнечные"),
		A("Icewood", "Ледяной", "Ледяная", "Ледяное", "Ледяные"), A("Charred", "Обугленный", "Обугленная", "Обугленное", "Обугленные"),
		A("Shardwood", "Осколочный", "Осколочная", "Осколочное", "Осколочные"), A("Starwood", "Звёздный", "Звёздная", "Звёздное", "Звёздные"),
		A("Abyssal", "Глубинный", "Глубинная", "Глубинное", "Глубинные"), A("Primordial", "Первозданный", "Первозданная", "Первозданное", "Первозданные"),
	},
	leather = {
		A("Worn", "Потёртый", "Потёртая", "Потёртое", "Потёртые"), A("Leather", "Кожаный", "Кожаная", "Кожаное", "Кожаные"),
		A("Wolfhide", "Волчий", "Волчья", "Волчье", "Волчьи"), A("Scorpion", "Скорпионий", "Скорпионья", "Скорпионье", "Скорпионьи"),
		A("Snowhide", "Снежный", "Снежная", "Снежное", "Снежные"), A("Drakeskin", "Драконий", "Драконья", "Драконье", "Драконьи"),
		A("Shardhide", "Осколочный", "Осколочная", "Осколочное", "Осколочные"), A("Starhide", "Звёздный", "Звёздная", "Звёздное", "Звёздные"),
		A("Abyssal", "Глубинный", "Глубинная", "Глубинное", "Глубинные"), A("Primordial", "Первозданный", "Первозданная", "Первозданное", "Первозданные"),
	},
	cloth = {
		A("Ragged", "Рваный", "Рваная", "Рваное", "Рваные"), A("Linen", "Льняной", "Льняная", "Льняное", "Льняные"),
		A("Woven", "Тканый", "Тканая", "Тканое", "Тканые"), A("Silken", "Шёлковый", "Шёлковая", "Шёлковое", "Шёлковые"),
		A("Hoarfrost", "Инеистый", "Инеистая", "Инеистое", "Инеистые"), A("Cinder", "Угольный", "Угольная", "Угольное", "Угольные"),
		A("Shardwoven", "Осколочный", "Осколочная", "Осколочное", "Осколочные"), A("Starwoven", "Звёздный", "Звёздная", "Звёздное", "Звёздные"),
		A("Abyssal", "Глубинный", "Глубинная", "Глубинное", "Глубинные"), A("Primordial", "Первозданный", "Первозданная", "Первозданное", "Первозданные"),
	},
}
local function N(en, ru, g) return { en = en, ru = ru, g = g } end

-- Оружие. dps — доля от ожидаемого урона, aps — ударов в секунду, crit — %, range — дальность удара.
local WEAPONS = {
	{ "sword", "metal", { N("Sword", "меч", "m"), N("Blade", "клинок", "m"), N("Broadsword", "палаш", "m") }, hands = 1, dps = 1.0, aps = 1.45, crit = 6, range = 10, spread = 0.25, req = { str = 0.6, dex = 0.6 }, im = { { "aspd", 6 } } },
	{ "axe", "metal", { N("Axe", "топор", "m"), N("Cleaver", "секира", "f"), N("Reaver", "колун", "m") }, hands = 1, dps = 1.02, aps = 1.3, crit = 5, range = 9.5, spread = 0.4, req = { str = 0.9, dex = 0.3 }, im = { { "bleed_ch", 15 } } },
	{ "mace", "metal", { N("Mace", "булава", "f"), N("Flail", "палица", "f"), N("Warmace", "шестопёр", "m") }, hands = 1, dps = 1.04, aps = 1.15, crit = 5, range = 9.5, spread = 0.3, req = { str = 1.1 }, im = { { "stun_ch", 12 } } },
	{ "dagger", "metal", { N("Dagger", "кинжал", "m"), N("Stiletto", "стилет", "m"), N("Kris", "крис", "m") }, hands = 1, dps = 0.94, aps = 1.75, crit = 9, range = 8, spread = 0.35, req = { dex = 0.9, int = 0.3 }, im = { { "crit_mult", 20 } } },
	{ "wand", "wood", { N("Wand", "жезл", "m"), N("Scepter", "скипетр", "m"), N("Focus Rod", "стержень", "m") }, hands = 1, dps = 0.7, aps = 1.4, crit = 7, range = 45, spread = 0.3, req = { int = 1.1 }, im = { { "spell_inc", 10, 60 } }, caster = true, ranged = true },
	{ "greatsword", "metal", { N("Greatsword", "двуручный меч", "m"), N("Claymore", "клеймор", "m"), N("Zweihander", "фламберг", "m") }, hands = 2, dps = 1.55, aps = 1.12, crit = 6, range = 12.5, spread = 0.25, req = { str = 1.0, dex = 0.4 }, im = { { "aoe", 12 } } },
	{ "greataxe", "metal", { N("Greataxe", "двуручный топор", "m"), N("Halberd", "алебарда", "f"), N("Executioner", "бердыш", "m") }, hands = 2, dps = 1.58, aps = 1.02, crit = 5.5, range = 12.5, spread = 0.4, req = { str = 1.3 }, im = { { "bleed_ch", 25 } } },
	{ "hammer", "metal", { N("Warhammer", "молот", "m"), N("Maul", "кувалда", "f"), N("Earthbreaker", "сокрушитель", "m") }, hands = 2, dps = 1.62, aps = 0.92, crit = 5, range = 12, spread = 0.3, req = { str = 1.5 }, im = { { "stun_ch", 25 } } },
	{ "spear", "metal", { N("Spear", "копьё", "n"), N("Pike", "пика", "f"), N("Glaive", "глефа", "f") }, hands = 2, dps = 1.5, aps = 1.3, crit = 6.5, range = 15, spread = 0.2, req = { str = 0.6, dex = 0.9 }, im = { { "pen_arm", 15 } } },
	{ "scythe", "metal", { N("Scythe", "коса", "f"), N("Reaper", "серпорез", "m"), N("Harvester", "жатва", "f") }, hands = 2, dps = 1.5, aps = 1.08, crit = 7, range = 13.5, spread = 0.35, req = { dex = 0.7, int = 0.7 }, im = { { "lok", 6, 60 } } },
	{ "staff", "wood", { N("Staff", "посох", "m"), N("Runestaff", "рунный посох", "m"), N("Greatstaff", "жреческий посох", "m") }, hands = 2, dps = 0.95, aps = 1.1, crit = 7, range = 45, spread = 0.3, req = { int = 1.5 }, im = { { "spell_inc", 20, 110 } }, caster = true, ranged = true },
	{ "bow", "wood", { N("Bow", "лук", "m"), N("Longbow", "длинный лук", "m"), N("Warbow", "боевой лук", "m") }, hands = 2, dps = 1.4, aps = 1.3, crit = 6, range = 60, spread = 0.3, req = { dex = 1.4 }, im = { { "proj_spd", 15 } }, ranged = true },
}
-- Левая рука
local OFFHAND = {
	{ "shield", "metal", { N("Shield", "щит", "m"), N("Kite Shield", "треугольный щит", "m"), N("Tower Shield", "башенный щит", "m") }, req = { str = 0.9 }, def = "armour", mul = 1.0, im = { { "block", 22 } } },
	{ "tome", "cloth", { N("Tome", "фолиант", "m"), N("Grimoire", "гримуар", "m"), N("Codex", "кодекс", "m") }, req = { int = 0.9 }, def = "barrier", mul = 0.9, im = { { "spell_inc", 8, 45 } } },
	{ "quiver", "leather", { N("Quiver", "колчан", "m"), N("Ranger Quiver", "следопытский колчан", "m"), N("War Quiver", "боевой колчан", "m") }, req = { dex = 0.9 }, im = { { "proj_inc", 8, 45 } } },
}
-- Доспехи: вид → {материал, защита, требование}
local ARMOUR_KIND = {
	{ "plate", "metal", { armour = 1 }, { str = 1.1 }, 1 },
	{ "leather", "leather", { evasion = 1 }, { dex = 1.1 }, 1 },
	{ "cloth", "cloth", { barrier = 1 }, { int = 1.1 }, 1 },
	{ "scale", "metal", { armour = 0.55, evasion = 0.55 }, { str = 0.6, dex = 0.6 }, 3 },
	{ "templar", "metal", { armour = 0.55, barrier = 0.55 }, { str = 0.6, int = 0.6 }, 3 },
	{ "shadow", "leather", { evasion = 0.55, barrier = 0.55 }, { dex = 0.6, int = 0.6 }, 3 },
}
local ARMOUR_SLOT = {
	helm = { mul = 0.62, names = {
		plate = { N("Helmet", "шлем", "m"), N("Bascinet", "бацинет", "m"), N("Greathelm", "топфхельм", "m") }, leather = { N("Hood", "капюшон", "m"), N("Mask", "маска", "f"), N("Cowl", "куколь", "m") },
		cloth = { N("Circlet", "обруч", "m"), N("Diadem", "диадема", "f"), N("Crown", "корона", "f") }, scale = { N("Scale Helm", "чешуйчатый шлем", "m"), N("Coif", "койф", "m"), N("War Mask", "боевая маска", "f") },
		templar = { N("Templar Helm", "храмовый шлем", "m"), N("Halo Helm", "сияющий шлем", "m"), N("Sallet", "саллет", "m") }, shadow = { N("Veil", "вуаль", "f"), N("Night Hood", "ночной капюшон", "m"), N("Shade Mask", "личина", "f") } } },
	chest = { mul = 1.6, names = {
		plate = { N("Cuirass", "кираса", "f"), N("Plate Armour", "латный доспех", "m"), N("Warplate", "панцирь", "m") }, leather = { N("Jerkin", "куртка", "f"), N("Vest", "жилет", "m"), N("Leather Armour", "доспех следопыта", "m") },
		cloth = { N("Robe", "роба", "f"), N("Vestment", "облачение", "n"), N("Mantle", "мантия", "f") }, scale = { N("Scale Armour", "чешуя", "f"), N("Brigandine", "бригантина", "f"), N("Lamellar", "ламелляр", "m") },
		templar = { N("Surcoat", "сюрко", "n"), N("Templar Plate", "доспех храмовника", "m"), N("Holy Plate", "освящённый панцирь", "m") }, shadow = { N("Shadow Garb", "одеяние тени", "n"), N("Night Coat", "ночной плащ-доспех", "m"), N("Assassin Garb", "костюм убийцы", "m") } } },
	gloves = { mul = 0.42, names = {
		plate = { N("Gauntlets", "рукавицы", "p"), N("Plate Gloves", "латные перчатки", "p"), N("Warfists", "боевые кулаки", "p") }, leather = { N("Gloves", "перчатки", "p"), N("Bracers", "наручи", "p"), N("Grips", "захваты", "p") },
		cloth = { N("Wraps", "обмотки", "p"), N("Silk Gloves", "тонкие перчатки", "p"), N("Sleeves", "чародейские рукава", "p") }, scale = { N("Scale Gloves", "чешуйчатые перчатки", "p"), N("Mitts", "краги", "p"), N("Serpent Grips", "змеиные краги", "p") },
		templar = { N("Templar Gloves", "храмовые перчатки", "p"), N("Prayer Bracers", "молитвенные наручи", "p"), N("Holy Gauntlets", "освящённые рукавицы", "p") }, shadow = { N("Shadow Gloves", "теневые перчатки", "p"), N("Knife Bracers", "ножевые наручи", "p"), N("Night Grips", "ночные перчатки", "p") } } },
	boots = { mul = 0.42, names = {
		plate = { N("Sabatons", "сабатоны", "p"), N("Greaves", "поножи", "p"), N("Warboots", "латные сапоги", "p") }, leather = { N("Boots", "сапоги", "p"), N("Shoes", "башмаки", "p"), N("Trackers", "следопытские сапоги", "p") },
		cloth = { N("Sandals", "сандалии", "p"), N("Slippers", "туфли", "p"), N("Silk Boots", "мягкие сапожки", "p") }, scale = { N("Scale Boots", "чешуйчатые сапоги", "p"), N("Mail Boots", "кольчужные сапоги", "p"), N("Serpent Boots", "змеиные сапоги", "p") },
		templar = { N("Templar Boots", "храмовые сапоги", "p"), N("Pilgrim Boots", "сапоги паломника", "p"), N("Holy Greaves", "освящённые поножи", "p") }, shadow = { N("Shadow Boots", "теневые сапоги", "p"), N("Silent Boots", "бесшумные сапоги", "p"), N("Night Boots", "ночные сапоги", "p") } } },
}
-- Украшения и прочее: варианты отличаются врождённым свойством. {id, имя, свойства {стат, от, до}, мин. уровень}
local TRINKETS = {
	belt = {
		{ "belt_leather", { en = "Leather Belt", ru = "Кожаный пояс" }, { { "life", 12, 60 } }, 1 }, { "belt_chain", { en = "Chain Belt", ru = "Кольчужный пояс" }, { { "armour", 20, 320 } }, 5 },
		{ "belt_rope", { en = "Rope Sash", ru = "Верёвочный кушак" }, { { "mana", 12, 60 } }, 3 }, { "belt_stud", { en = "Studded Belt", ru = "Клёпаный ремень" }, { { "attr_all", 4, 16 } }, 18 },
		{ "belt_alch", { en = "Alchemist's Belt", ru = "Пояс алхимика" }, { { "potion_eff", 15, 30 } }, 24 }, { "belt_heavy", { en = "Heavy Belt", ru = "Тяжёлый пояс" }, { { "str", 15, 45 } }, 30 },
		{ "belt_vanguard", { en = "Vanguard Belt", ru = "Пояс авангарда" }, { { "armour", 60, 260 }, { "evasion", 60, 260 } }, 48 }, { "belt_void", { en = "Voidstring Belt", ru = "Пояс пустоты" }, { { "res_void", 12, 20 }, { "barrier", 15, 45 } }, 60 },
	},
	cloak = {
		{ "cloak_travel", { en = "Traveller's Cloak", ru = "Дорожный плащ" }, { { "evasion", 8, 120 } }, 1 }, { "cloak_wool", { en = "Woollen Cloak", ru = "Шерстяной плащ" }, { { "res_cold", 10, 22 } }, 10 },
		{ "cloak_ember", { en = "Ember Cloak", ru = "Плащ углей" }, { { "res_fire", 10, 22 } }, 14 }, { "cloak_storm", { en = "Storm Cloak", ru = "Плащ бури" }, { { "res_light", 10, 22 } }, 18 },
		{ "cloak_shade", { en = "Shade Cloak", ru = "Плащ тени" }, { { "dodge_cd", 10, 20 } }, 28 }, { "cloak_star", { en = "Starlit Cloak", ru = "Звёздный плащ" }, { { "res_elem", 6, 12 } }, 45 },
		{ "cloak_abyss", { en = "Cloak of the Abyss", ru = "Плащ Бездны" }, { { "res_void", 10, 20 }, { "barrier_inc", 5, 12 } }, 62 },
	},
	amulet = {
		{ "amulet_bone", { en = "Bone Amulet", ru = "Костяной амулет" }, { { "life_regen", 1, 12 } }, 1 }, { "amulet_coral", { en = "Coral Amulet", ru = "Коралловый амулет" }, { { "str", 8, 30 } }, 5 },
		{ "amulet_jade", { en = "Jade Amulet", ru = "Нефритовый амулет" }, { { "dex", 8, 30 } }, 5 }, { "amulet_lapis", { en = "Lapis Amulet", ru = "Лазуритовый амулет" }, { { "int", 8, 30 } }, 5 },
		{ "amulet_gold", { en = "Gold Amulet", ru = "Золотой амулет" }, { { "rarity", 10, 20 } }, 20 }, { "amulet_onyx", { en = "Onyx Amulet", ru = "Ониксовый амулет" }, { { "attr_all", 8, 18 } }, 30 },
		{ "amulet_eye", { en = "Watcher's Eye", ru = "Око стража" }, { { "crit_inc", 15, 30 } }, 38 }, { "amulet_heart", { en = "Heart Locket", ru = "Медальон сердца" }, { { "life_inc", 4, 8 } }, 50 },
		{ "amulet_rift", { en = "Rift Talisman", ru = "Талисман разлома" }, { { "void_inc", 15, 30 }, { "res_void", 5, 12 } }, 64 },
	},
	ring = {
		{ "ring_iron", { en = "Iron Ring", ru = "Железное кольцо" }, { { "add_phys", 1, 14 } }, 1 }, { "ring_ruby", { en = "Ruby Ring", ru = "Рубиновое кольцо" }, { { "res_fire", 12, 30 } }, 8 },
		{ "ring_sapphire", { en = "Sapphire Ring", ru = "Сапфировое кольцо" }, { { "res_cold", 12, 30 } }, 8 }, { "ring_topaz", { en = "Topaz Ring", ru = "Топазовое кольцо" }, { { "res_light", 12, 30 } }, 8 },
		{ "ring_coral", { en = "Coral Ring", ru = "Коралловое кольцо" }, { { "life", 14, 55 } }, 12 }, { "ring_moon", { en = "Moonstone Ring", ru = "Кольцо лунного камня" }, { { "barrier", 8, 40 } }, 20 },
		{ "ring_prism", { en = "Prismatic Ring", ru = "Радужное кольцо" }, { { "res_elem", 7, 13 } }, 32 }, { "ring_gold", { en = "Gold Ring", ru = "Золотое кольцо" }, { { "rarity", 6, 15 } }, 25 },
		{ "ring_steel", { en = "Steel Ring", ru = "Стальное кольцо" }, { { "add_phys", 8, 22 } }, 50 }, { "ring_void", { en = "Void Ring", ru = "Кольцо пустоты" }, { { "res_void", 12, 24 } }, 55 },
		{ "ring_opal", { en = "Opal Ring", ru = "Опаловое кольцо" }, { { "elem_inc", 15, 28 } }, 70 },
	},
	relic = {
		{ "relic_shard", { en = "Heart Shard", ru = "Осколок Сердца" }, { { "dmg_inc", 8, 25 } }, 28 }, { "relic_idol", { en = "Forgotten Idol", ru = "Забытый идол" }, { { "minion_dmg", 12, 35 } }, 28 },
		{ "relic_hourglass", { en = "Broken Hourglass", ru = "Разбитые часы" }, { { "cdr", 6, 14 } }, 36 }, { "relic_chalice", { en = "Dusk Chalice", ru = "Чаша сумерек" }, { { "heal_inc", 10, 25 }, { "life_regen_pct", 0.4, 1 } }, 36 },
		{ "relic_compass", { en = "Wanderer's Compass", ru = "Компас странника" }, { { "mspd", 4, 9 }, { "rarity", 8, 18 } }, 42 }, { "relic_totem", { en = "Ancestor Totem", ru = "Тотем предков" }, { { "trap_inc", 15, 40 } }, 42 },
		{ "relic_mirror", { en = "Black Mirror", ru = "Чёрное зеркало" }, { { "aura_eff", 6, 14 } }, 60 }, { "relic_crown", { en = "Fragment of the Crown", ru = "Обломок короны" }, { { "lvl_all", 1, 1 } }, 75 },
	},
	jewel = {
		{ "jewel_crimson", { en = "Crimson Jewel", ru = "Багровый самоцвет" }, {}, 12 }, { "jewel_viridian", { en = "Viridian Jewel", ru = "Изумрудный самоцвет" }, {}, 12 }, { "jewel_cobalt", { en = "Cobalt Jewel", ru = "Кобальтовый самоцвет" }, {}, 12 },
	},
}

local Bases = {}
local function add(b) Bases[b.id] = b return b end
local function variant(t: number) return if t <= 3 then 1 elseif t <= 7 then 2 else 3 end
local function reqs(req, lvl)
	local r = { lvl = if lvl <= 1 then 1 else math.floor(lvl * 0.92) }
	for k, m in req do
		local v = math.floor((4 + lvl * 1.45) * m)
		if lvl >= 8 then r[k] = v end
	end
	return r
end
local function implicit(list, lvl)
	local o = {}
	for _, m in list do
		if m[3] then
			local v = m[2] + (m[3] - m[2]) * (lvl / 90)
			table.insert(o, { m[1], if m[3] <= 2 then math.floor(v * 10 + 0.5) / 10 else math.floor(v + 0.5) })
		else table.insert(o, { m[1], m[2] }) end
	end
	return o
end

for _, w in WEAPONS do
	local kind, mat, nouns = w[1], w[2], w[3]
	for t, lvl in TIER_LVL do
		local dps = Balance.weaponDps(lvl) * w.dps
		local avg = dps / w.aps
		add({ id = `{kind}_{t}`, slot = "main", kind = kind, cat = "weapon", tier = t, lvl = lvl, top = TIER_LVL[t + 1] or 104, adj = MAT[mat][t], noun = nouns[variant(t)], hands = w.hands, mat = mat, ranged = w.ranged, caster = w.caster,
			dmg = { math.max(1, math.floor(avg * (1 - w.spread) + 0.5)), math.max(2, math.floor(avg * (1 + w.spread) + 0.5)) }, aps = w.aps, crit = w.crit, range = w.range, req = reqs(w.req, lvl), im = implicit(w.im, lvl), look = { kind, t } })
	end
end
for _, w in OFFHAND do
	local kind, mat, nouns = w[1], w[2], w[3]
	for t, lvl in TIER_LVL do
		local b = add({ id = `{kind}_{t}`, slot = "off", kind = kind, cat = "offhand", tier = t, lvl = lvl, top = TIER_LVL[t + 1] or 104, adj = MAT[mat][t], noun = nouns[variant(t)], mat = mat, req = reqs(w.req, lvl), im = implicit(w.im, lvl), look = { kind, t }, def = {} })
		if w.def == "armour" then b.def.armour = math.floor(Balance.armourVal(lvl) * w.mul) elseif w.def == "barrier" then b.def.barrier = math.floor(Balance.barrierVal(lvl) * w.mul) end
	end
end
for slot, s in ARMOUR_SLOT do
	for _, k in ARMOUR_KIND do
		local kind, mat, def, req, from = k[1], k[2], k[3], k[4], k[5]
		for t, lvl in TIER_LVL do
			if t >= from then
				local d = {}
				for id, m in def do d[id] = math.max(1, math.floor((if id == "barrier" then Balance.barrierVal(lvl) else Balance.armourVal(lvl)) * m * s.mul)) end
				add({ id = `{slot}_{kind}_{t}`, slot = slot, kind = kind, cat = "armour", tier = t, lvl = lvl, top = TIER_LVL[t + 1] or 104, adj = MAT[mat][t], noun = s.names[kind][variant(t)], mat = mat, req = reqs(req, lvl), im = {}, def = d, look = { kind, t } })
			end
		end
	end
end
for slot, list in TRINKETS do
	for i, e in list do add({ id = e[1], slot = slot, kind = slot, cat = if slot == "jewel" then "jewel" else "trinket", tier = i, lvl = e[4], name = e[2], req = { lvl = e[4] }, im = {}, imr = e[3], look = { slot, i }, def = {} }) end
end

return Bases
