--!nonstrict
-- Гильдии: уровни 1–25. На каждом уровне открывается что-то своё. mods — бонус всем участникам, cap — мест, bank — ячеек хранилища.
local function T(en, ru) return { en = en, ru = ru } end
local G = {}
G.COST = 5000
G.NAME_MAX, G.TAG_MAX = 20, 5
G.RANKS = { { id = "leader", name = T("Leader", "Глава") }, { id = "officer", name = T("Officer", "Офицер") }, { id = "member", name = T("Member", "Участник") } }
G.ICONS = { "crossed-swords", "lion", "wolf-head", "dragon-head", "eagle-head", "crowned-skull", "feathered-wing", "oak", "crystal-cluster", "sun", "moon", "snowflake-1", "flame", "stone-tower", "spider-face", "bear-head", "viking-longhouse", "eye-shield", "winged-sword", "rose" }
G.COLORS = { "e0503a", "e8a030", "f0d850", "70c050", "40b0a0", "4a90e0", "7a60e0", "c060d0", "e07090", "c8c8d0", "8a6a4a", "3a3a48" }
G.LEVELS = {
	{ cap = 15, bank = 20, text = T("Guild founded: 15 members, vault with 20 slots", "Гильдия основана: 15 мест, хранилище на 20 ячеек") },
	{ mods = { { "xp", 2 } } }, { mods = { { "gold", 5 } } }, { cap = 18 }, { mods = { { "life_inc", 1 } }, bank = 30 },
	{ mods = { { "xp", 2 } } }, { mods = { { "rarity", 4 } } }, { cap = 21 }, { mods = { { "dmg_inc", 3 } } }, { bank = 45, pet = "guild_banner", text = T("Companion for every member: Banner Bearer", "Спутник каждому участнику: Знаменосец") },
	{ mods = { { "skill_xp", 6 } } }, { mods = { { "gold", 5 } } }, { cap = 25 }, { mods = { { "xp", 2 } } }, { mods = { { "res_elem", 2 } }, bank = 60 },
	{ mods = { { "rarity", 4 } } }, { cap = 30 }, { mods = { { "dmg_inc", 3 } } }, { mods = { { "mspd", 1 } } }, { bank = 80, mods = { { "life_inc", 1 } } },
	{ mods = { { "xp", 2 } } }, { cap = 35 }, { mods = { { "rarity", 4 } } }, { mods = { { "dmg_inc", 4 } } }, { cap = 40, bank = 100, mods = { { "attr_all", 5 }, { "xp", 2 } }, text = T("Legend: golden guild name", "Легенда: золотое имя гильдии"), gold = true },
}
-- недельные задачи: вклад всех участников складывается
G.TASKS = {
	{ id = "kills", name = T("Slay monsters", "Уничтожить монстров"), stat = "kills", n = 3000, xp = 9000 },
	{ id = "elites", name = T("Slay elites", "Уничтожить элиту"), stat = "elites", n = 220, xp = 9000 },
	{ id = "dungeons", name = T("Complete dungeons", "Пройти подземелья"), stat = "dungeons", n = 60, xp = 12000 },
	{ id = "bosses", name = T("Defeat world bosses", "Победить мировых боссов"), stat = "worldBosses", n = 12, xp = 12000 },
	{ id = "quests", name = T("Complete quests", "Выполнить задания"), stat = "quests", n = 90, xp = 8000 },
	{ id = "donate", name = T("Donate gold", "Пожертвовать золото"), stat = "guildGold", n = 60000, xp = 8000 },
}
return G
