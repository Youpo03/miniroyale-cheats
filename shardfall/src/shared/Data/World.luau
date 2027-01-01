--!nonstrict
--[[ Открытый мир: регионы и места. Координаты в стадах, север = -Z, город около (0, 120).
Рельеф строит Game/WorldMap, предметы расставляет server/World. Регион точки определяется ближайшим местом (с шумом на границе). ]]
local function T(en, ru) return { en = en, ru = ru } end
local W = {}
W.SIZE = { x = 1536, z = 1024 }
W.regions = {
	{ id = "town", name = T("Lasthearth", "Последний Очаг"), lvl = { 1, 100 }, biome = "town", color = "f0c070", music = "town", safe = true,
		desc = T("The last warm place in a broken world.", "Последнее тёплое место в разбитом мире."),
		light = { amb = "8a7f78", out = "a89c90", fog = "d8c8b0", density = 0.28, haze = 1.4, clock = 16.2, bright = 2.6, tint = "fff4e4" } },
	{ id = "forest", name = T("Whispering Forest", "Шепчущий лес"), lvl = { 1, 10 }, biome = "forest", color = "6fc060", music = "forest",
		desc = T("The trees gossip about travellers. Lately they mostly warn them.", "Деревья сплетничают о путниках. В последнее время — больше предупреждают."),
		mobs = { { "wolf", 10 }, { "slime", 9 }, { "goblin_scout", 9 }, { "forest_spider", 7, 2 }, { "thornling", 5 }, { "goblin_archer", 5, 3 }, { "goblin_shaman", 2, 4 }, { "goblin_brute", 2, 4 } },
		light = { amb = "7a8670", out = "93a088", fog = "b8d0b0", density = 0.33, haze = 1.7, clock = 10.5, bright = 2.5, tint = "f6ffe8" } },
	{ id = "swamp", name = T("Mire of the Drowned", "Топь Утопленников"), lvl = { 10, 20 }, biome = "swamp", color = "7a9a5a", music = "swamp",
		desc = T("Water remembers everyone who came in. It does not mention those who came out.", "Вода помнит всех, кто вошёл. О вышедших не упоминает."),
		mobs = { { "drowned", 11 }, { "toad", 8 }, { "bog_slime", 7 }, { "mosquito", 7 }, { "leech_worm", 4 }, { "bog_witch", 4 }, { "rot_treant", 2 } },
		light = { amb = "5f6e60", out = "6f7f6a", fog = "8a9c7c", density = 0.46, haze = 2.6, clock = 7.2, bright = 1.8, tint = "e4f0dc" } },
	{ id = "canyon", name = T("Amber Canyon", "Янтарный каньон"), lvl = { 20, 30 }, biome = "canyon", color = "e0a050", music = "canyon",
		desc = T("The sun has a master here, and he does not like visitors.", "Здесь у солнца есть хозяин, и гостей он не любит."),
		mobs = { { "scorpion", 9 }, { "raider", 9 }, { "scarab", 9 }, { "raider_archer", 6 }, { "vulture", 6 }, { "sun_cultist", 5 }, { "sandworm", 3 } },
		light = { amb = "9a8468", out = "b89a74", fog = "e8c898", density = 0.3, haze = 1.8, clock = 13.5, bright = 3.1, tint = "fff0d4" } },
	{ id = "ice", name = T("Peaks of the Ice Fang", "Пики Ледяного Клыка"), lvl = { 30, 40 }, biome = "ice", color = "9fd4f0", music = "ice",
		desc = T("The wind here has a voice. It says the same thing all night.", "У ветра здесь есть голос. Всю ночь он повторяет одно и то же."),
		mobs = { { "frost_wolf", 10 }, { "frozen_soldier", 8 }, { "ice_wraith", 7 }, { "frost_shaman", 4 }, { "yeti", 4 }, { "ice_golem", 2 } },
		light = { amb = "8898ac", out = "a8bcd0", fog = "d8e8f4", density = 0.4, haze = 2.3, clock = 9, bright = 2.5, tint = "ecf6ff" } },
	{ id = "ash", name = T("Ashen Wastes", "Пепельные пустоши"), lvl = { 40, 50 }, biome = "ash", color = "e0603a", music = "ash",
		desc = T("It snows here too. Do not catch it on your tongue.", "Здесь тоже идёт снег. Только не лови его языком."),
		mobs = { { "imp", 10 }, { "hellhound", 9 }, { "ash_cultist", 6 }, { "magma_slime", 7 }, { "infernal_knight", 5 }, { "lava_golem", 2 } },
		light = { amb = "7a5648", out = "8a5e4c", fog = "6e4438", density = 0.45, haze = 2.9, clock = 17.6, bright = 1.9, tint = "ffe2d0" } },
	{ id = "isles", name = T("Shattered Isles", "Расколотые острова"), lvl = { 50, 60 }, biome = "isles", color = "b08aff", music = "isles",
		desc = T("When the Heart broke, the land here forgot which way is down.", "Когда Сердце разбилось, земля здесь забыла, где низ."),
		mobs = { { "shardling", 10 }, { "storm_ray", 7 }, { "renegade_mage", 6 }, { "void_moth", 7 }, { "sentinel", 4 }, { "crystal_golem", 2 }, { "voidling", 3 } },
		light = { amb = "7a6ea0", out = "9080c0", fog = "a898d8", density = 0.34, haze = 1.6, clock = 5.6, bright = 2.2, tint = "f0e8ff" } },
}
-- Места. kind — конструктор в server/World; wp — точка перемещения; r — радиус ровной площадки; calm — во сколько раз шире влияет уровень места; ring — сколько лагерей для начинающих вокруг
local function P(id, region, x, z, kind, r, lvl, en, ru, extra)
	local t = { id = id, region = region, x = x, z = z, kind = kind, r = r, lvl = lvl, name = T(en, ru) }
	for k, v in extra or {} do t[k] = v end
	return t
end
W.places = {
	P("hearth", "town", 0, 120, "town", 165, 1, "Lasthearth", "Последний Очаг", { wp = true, start = true }),
	-- лес
	P("forest_edge", "forest", 0, 345, "outpost", 30, 1, "Forest Edge", "Лесная опушка", { wp = true, calm = 5, ring = 9 }),
	P("whisper_glade", "forest", -230, 470, "shrine", 34, 3, "Glade of Whispers", "Поляна шёпотов", { secret = "lore_1" }),
	P("ragged_ear", "forest", 235, 560, "goblin_camp", 44, 4, "Ragged Ear Camp", "Лагерь Рваного Уха", { mobs = { { "goblin_scout", 11 }, { "goblin_archer", 4 }, { "goblin_brute", 2 }, { "goblin_shaman", 1 } }, dense = true }),
	P("hermit", "forest", 90, 700, "hut", 26, 5, "Hermit's Hut", "Хижина отшельника", { wp = true, npc = "hermit" }),
	P("old_mill", "forest", -430, 690, "ruin", 34, 7, "Old Mill", "Старая мельница", { secret = "chest_mill", mobs = { { "forest_spider", 6 }, { "wolf", 5 } } }),
	P("spider_hollow", "forest", -170, 800, "webs", 38, 6, "Spider Hollow", "Паучья лощина", { mobs = { { "forest_spider", 10 }, { "slime", 2 } }, dense = true }),
	P("burrows", "forest", 420, 800, "entrance", 30, 5, "Goblin Burrows", "Гоблинские норы", { dungeon = "burrows", wp = true }),
	P("elder_oak", "forest", 120, 920, "arena", 60, 10, "The Elder Oak", "Дуб-патриарх", { boss = "wb_treant" }),
	-- топь
	P("causeway", "swamp", -640, 440, "outpost", 28, 10, "The Causeway", "Гать", { wp = true }),
	P("mossford", "swamp", -880, 300, "village_ruin", 50, 13, "Drowned Mossford", "Затопленные Мшары", { mobs = { { "drowned", 12 }, { "bog_slime", 3 } }, dense = true, secret = "lore_2" }),
	P("mine", "swamp", -760, 800, "entrance", 30, 12, "Abandoned Mine", "Заброшенная шахта", { dungeon = "mine", wp = true }),
	P("witch_hut", "swamp", -1130, 580, "hut", 28, 16, "Witch's Hut", "Хижина ведьмы", { wp = true, npc = "witch" }),
	P("ship_grave", "swamp", -1390, 680, "shipwreck", 40, 17, "Ship Graveyard", "Кладбище кораблей", { secret = "chest_ship", mobs = { { "drowned", 8 }, { "mosquito", 5 } } }),
	P("crypt", "swamp", -1350, 330, "entrance", 30, 18, "Crypt of the Drowned", "Склеп утопленников", { dungeon = "crypt", wp = true }),
	P("mother_pool", "swamp", -1080, 880, "arena", 62, 20, "The Mother's Pool", "Омут матери", { boss = "wb_toad" }),
	-- каньон
	P("caravan", "canyon", 650, 400, "outpost", 30, 20, "Caravan Rest", "Караванный привал", { wp = true, npc = "caravaneer" }),
	P("raider_camp", "canyon", 900, 240, "raider_camp", 44, 23, "Cutthroat Camp", "Лагерь головорезов", { mobs = { { "raider", 9 }, { "raider_archer", 6 } }, dense = true }),
	P("dead_oasis", "canyon", 1010, 560, "oasis", 44, 25, "Dead Oasis", "Мёртвый оазис", { wp = true, secret = "lore_3" }),
	P("giant_arch", "canyon", 1270, 420, "arch", 36, 26, "Giants' Arch", "Арка великанов", { mobs = { { "vulture", 6 }, { "scorpion", 6 } } }),
	P("observatory", "canyon", 1260, 170, "ruin", 36, 27, "Sun Observatory", "Обсерватория солнца", { secret = "chest_obs", mobs = { { "sun_cultist", 8 }, { "scarab", 6 } }, dense = true }),
	P("tomb", "canyon", 1380, 700, "entrance", 32, 28, "Tomb of the Sun", "Гробница Солнца", { dungeon = "tomb", wp = true }),
	P("leviathan", "canyon", 1010, 870, "arena", 66, 30, "Leviathan's Bones", "Кости Левиафана", { boss = "wb_worm" }),
	-- лёд
	P("watchpost", "ice", -560, -190, "outpost", 30, 30, "Last Watch", "Последняя застава", { wp = true, npc = "captain" }),
	P("frozen_lake", "ice", -900, -260, "lake", 60, 32, "Frozen Lake", "Замёрзшее озеро", { mobs = { { "frost_wolf", 8 }, { "ice_wraith", 5 } }, secret = "lore_4" }),
	P("yeti_den", "ice", -1290, -300, "den", 40, 35, "Yeti Den", "Логово йети", { mobs = { { "yeti", 7 }, { "frost_wolf", 5 } }, dense = true, secret = "chest_yeti" }),
	P("hot_springs", "ice", -610, -580, "springs", 34, 34, "Hot Springs", "Горячие источники", { wp = true, rest = true }),
	P("howling_peak", "ice", -1180, -640, "tower", 34, 37, "Howling Peak", "Воющий пик", { mobs = { { "frost_shaman", 5 }, { "frozen_soldier", 7 } }, dense = true }),
	P("citadel", "ice", -860, -850, "entrance", 34, 38, "Ice Citadel", "Ледяная цитадель", { dungeon = "citadel", wp = true }),
	P("jotun_throne", "ice", -1380, -880, "arena", 66, 40, "Jotun's Throne", "Трон йотуна", { boss = "wb_jotun" }),
	-- пепел
	P("ash_road", "ash", 560, -190, "outpost", 30, 40, "Cinder Road", "Пепельный тракт", { wp = true }),
	P("burnt_village", "ash", 820, -280, "village_ruin", 48, 42, "Burnt Hollow", "Сожжённая лощина", { mobs = { { "hellhound", 8 }, { "imp", 6 } }, dense = true, secret = "lore_5" }),
	P("obsidian_bridge", "ash", 1080, -470, "lava_bridge", 40, 45, "Obsidian Bridge", "Обсидиановый мост", { mobs = { { "magma_slime", 7 }, { "lava_golem", 3 } } }),
	P("preachers", "ash", 1350, -260, "cult_camp", 44, 46, "Camp of the End", "Лагерь Конца", { mobs = { { "ash_cultist", 9 }, { "infernal_knight", 5 } }, dense = true, secret = "chest_ash" }),
	P("last_smith", "ash", 820, -620, "hut", 28, 47, "The Last Smith", "Последний кузнец", { wp = true, npc = "smith" }),
	P("forge", "ash", 1320, -760, "entrance", 34, 48, "Infernal Forge", "Адская кузня", { dungeon = "forge", wp = true }),
	P("drake_nest", "ash", 960, -890, "arena", 70, 50, "Kalder's Nest", "Гнездо Кальдера", { boss = "wb_drake" }),
	-- острова
	P("sky_stair", "isles", 0, -270, "outpost", 32, 50, "Skyward Stair", "Небесная лестница", { wp = true, npc = "oracle" }),
	P("hanging_gardens", "isles", -230, -430, "garden", 44, 53, "Hanging Gardens", "Висячие сады", { mobs = { { "void_moth", 7 }, { "shardling", 6 } }, secret = "lore_6" }),
	P("academy", "isles", 240, -470, "ruin", 44, 55, "Shard of the Academy", "Осколок академии", { mobs = { { "renegade_mage", 9 }, { "sentinel", 3 } }, dense = true, secret = "chest_academy" }),
	P("star_bridge", "isles", 0, -610, "garden", 40, 56, "Bridge of Stars", "Мост звёзд", { wp = true }),
	P("palm", "isles", -300, -790, "arena", 64, 60, "Palm of the Colossus", "Ладонь колосса", { boss = "wb_colossus" }),
	P("void_citadel", "isles", 0, -900, "entrance", 36, 58, "Citadel of the Void", "Цитадель Пустоты", { dungeon = "voidcitadel", wp = true }),
	P("abyss_edge", "isles", 310, -820, "arena", 66, 65, "Edge of the Abyss", "Край Бездны", { boss = "wb_eye", wp = true }),
}
-- дороги: пары мест, между которыми прокладывается тропа
W.roads = {
	{ "hearth", "forest_edge" }, { "forest_edge", "whisper_glade" }, { "forest_edge", "ragged_ear" }, { "forest_edge", "hermit" }, { "hermit", "elder_oak" }, { "ragged_ear", "burrows" }, { "whisper_glade", "old_mill" }, { "hermit", "spider_hollow" },
	{ "hearth", "causeway" }, { "old_mill", "causeway" }, { "causeway", "mossford" }, { "causeway", "mine" }, { "mossford", "witch_hut" }, { "witch_hut", "crypt" }, { "witch_hut", "ship_grave" }, { "witch_hut", "mother_pool" },
	{ "hearth", "caravan" }, { "ragged_ear", "caravan" }, { "caravan", "raider_camp" }, { "caravan", "dead_oasis" }, { "dead_oasis", "giant_arch" }, { "giant_arch", "observatory" }, { "giant_arch", "tomb" }, { "dead_oasis", "leviathan" },
	{ "hearth", "watchpost" }, { "watchpost", "frozen_lake" }, { "watchpost", "hot_springs" }, { "frozen_lake", "yeti_den" }, { "hot_springs", "citadel" }, { "frozen_lake", "howling_peak" }, { "howling_peak", "jotun_throne" }, { "howling_peak", "citadel" },
	{ "hearth", "ash_road" }, { "ash_road", "burnt_village" }, { "burnt_village", "obsidian_bridge" }, { "obsidian_bridge", "preachers" }, { "obsidian_bridge", "last_smith" }, { "last_smith", "drake_nest" }, { "obsidian_bridge", "forge" },
	{ "hearth", "sky_stair" }, { "sky_stair", "hanging_gardens" }, { "sky_stair", "academy" }, { "sky_stair", "star_bridge" }, { "star_bridge", "palm" }, { "star_bridge", "void_citadel" }, { "star_bridge", "abyss_edge" },
}
-- Находки: записи истории и тайники (по одному разу на героя)
W.secrets = {
	lore_1 = { kind = "lore", name = T("Moss-covered Tablet", "Плита во мху"), text = T("\"When the king asked the Heart for one life, the Heart asked for the world in return. The king said: agreed.\"", "«Когда король попросил у Сердца одну жизнь, Сердце попросило взамен мир. Король сказал: согласен».") },
	lore_2 = { kind = "lore", name = T("Wet Letter", "Размокшее письмо"), text = T("\"My dear V. The boat is small and the water is quiet. I will be back before the wedding. — M.\"", "«Милый В. Лодка маленькая, а вода тихая. Вернусь ещё до свадьбы. — М.»") },
	lore_3 = { kind = "lore", name = T("Carving on a Dry Well", "Надпись на сухом колодце"), text = T("\"He gave each ruler a shard and took an oath in return. Sekhar asked for the sun. Nobody asked what it was for.\"", "«Каждому правителю он дал осколок и взял клятву. Сехар попросил солнце. Никто не спросил зачем».") },
	lore_4 = { kind = "lore", name = T("Letter under the Ice", "Письмо подо льдом"), text = T("\"Sister, stop the day before she left. If you cannot bring her back, at least let it never be tomorrow. — V.\"", "«Сестра, останови день перед её отъездом. Если нельзя её вернуть — пусть хотя бы не наступит завтра. — В.»") },
	lore_5 = { kind = "lore", name = T("Scorched Ledger", "Обгоревшая книга заказов"), text = T("\"Item: one crown, to hold what cannot be held. Paid with a memory. The customer no longer remembers which one.\"", "«Изделие: корона, чтобы удержать то, что не удержать. Оплачено воспоминанием. Заказчик уже не помнит, каким».") },
	lore_6 = { kind = "lore", name = T("Star Chart", "Звёздная карта"), text = T("\"The Heart did not die. It is looking for itself. That is why the shard in your chest is warm.\"", "«Сердце не умерло. Оно ищет само себя. Поэтому осколок в твоей груди тёплый».") },
	chest_mill = { kind = "chest", name = T("Miller's Stash", "Тайник мельника"), tier = 2 },
	chest_ship = { kind = "chest", name = T("Captain's Chest", "Сундук капитана"), tier = 3 },
	chest_obs = { kind = "chest", name = T("Astronomer's Coffer", "Ларец звездочёта"), tier = 3 },
	chest_yeti = { kind = "chest", name = T("What the Yeti Collected", "Коллекция йети"), tier = 3 },
	chest_ash = { kind = "chest", name = T("Tithe of the End", "Десятина Конца"), tier = 4 },
	chest_academy = { kind = "chest", name = T("Headmaster's Safe", "Сейф ректора"), tier = 4 },
}
return W
