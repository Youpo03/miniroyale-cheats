--[[ Сюда кладутся обновления. Один файл = один патч. Пример:

return {
	version = "1.1",
	notes = { en = "Autumn update", ru = "Осеннее обновление" },
	uniques = { { id = "pumpkin_helm", base = "helm_cloth_4", name = { en = "Pumpkin", ru = "Тыква" }, lore = {...}, mods = { { "life", 40, 60 } }, from = "any", r = 5, w = 100, look = {} } },
	monsters = { ... }, quests = { ... }, strings = { key = { en = "...", ru = "..." } },
	apply = function(Data) Data.Balance.MAX_LEVEL = 110 end, -- для точечных правок
}

Запись с уже существующим id заменяет старую. Подробно — docs/PATCHES.md ]]
return { enabled = false }
