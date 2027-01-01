--!nonstrict
-- Всё, что хранится стопками: сферы ремесла, материалы, расходники, ключи.
-- kind: orb | mat | use | key; value — цена продажи; r — редкость (цвет); act — действие ремесла (Services/Craft)
local function M(id, kind, r, en, ru, den, dru, value, extra)
	local t = { id = id, kind = kind, r = r, name = { en = en, ru = ru }, desc = { en = den, ru = dru }, value = value }
	for k, v in extra or {} do t[k] = v end
	return t
end
return {
	-- сферы ремесла: w — вес выпадения, lvl — с какого уровня падают
	M("orb_spark", "orb", 1, "Spark Orb", "Сфера искры", "Turns a Common item into an Uncommon one", "Превращает обычный предмет в необычный", 8, { act = "transmute", w = 100, lvl = 1, icon = "spark-spirit", color = "8fe08f" }),
	M("orb_shift", "orb", 1, "Shifting Orb", "Сфера перемен", "Rerolls the properties of an Uncommon item", "Меняет свойства необычного предмета", 8, { act = "alter", w = 90, lvl = 4, icon = "cycle", color = "7fb8ff" }),
	M("orb_rise", "orb", 2, "Orb of Rise", "Сфера возвышения", "Raises an Uncommon item to Rare, adding a property", "Делает необычный предмет редким и добавляет свойство", 30, { act = "regal", w = 34, lvl = 8, icon = "upgrade", color = "5b9dff" }),
	M("orb_chaos", "orb", 3, "Orb of Turmoil", "Сфера смуты", "Rerolls all properties of a Rare or better item", "Меняет все свойства редкого предмета или лучше", 60, { act = "chaos", w = 30, lvl = 12, icon = "vortex", color = "ffb04a" }),
	M("orb_crown", "orb", 3, "Crown Orb", "Сфера венца", "Raises a Rare item to Epic, adding a property", "Делает редкий предмет эпическим и добавляет свойство", 90, { act = "crown", w = 14, lvl = 18, icon = "crown", color = "b975ff" }),
	M("orb_exalt", "orb", 4, "Exalted Orb", "Сфера ликования", "Adds a new property if there is room for one", "Добавляет новое свойство, если есть место", 220, { act = "exalt", w = 7, lvl = 24, icon = "sun-radiations", color = "ffe58a" }),
	M("orb_null", "orb", 4, "Null Orb", "Сфера забвения", "Removes one random property", "Убирает одно случайное свойство", 140, { act = "annul", w = 7, lvl = 24, icon = "nothing-to-say", color = "a8a8b8" }),
	M("orb_divine", "orb", 5, "Divine Orb", "Божественная сфера", "Rerolls the values of all properties", "Заново определяет значения всех свойств", 400, { act = "divine", w = 4, lvl = 30, icon = "angel-wings", color = "fff6c8" }),
	M("orb_socket", "orb", 3, "Jeweller's Drill", "Сверло ювелира", "Adds a gem socket", "Добавляет гнездо для самоцвета", 90, { act = "socket", w = 20, lvl = 6, icon = "drill", color = "d8d8e8" }),
	M("orb_scour", "orb", 2, "Cleansing Orb", "Сфера очищения", "Removes all properties, leaving a Common item", "Снимает все свойства, предмет становится обычным", 25, { act = "scour", w = 24, lvl = 6, icon = "soap", color = "e8f4ff" }),
	M("orb_corrupt", "orb", 5, "Abyssal Tear", "Слеза Бездны", "Corrupts an item: a gift or a curse. It can never be crafted again", "Оскверняет предмет: дар или проклятие. Изменить его больше нельзя", 300, { act = "corrupt", w = 5, lvl = 35, icon = "evil-moon", color = "8a2be2" }),
	M("orb_quality", "orb", 2, "Whetstone of Mastery", "Точильный камень", "Improves item quality by up to 5%", "Повышает качество предмета, до 5%", 20, { act = "quality", w = 50, lvl = 3, icon = "stone-block", color = "c8c0b0" }),
	M("orb_regret", "orb", 3, "Orb of Regret", "Сфера сожаления", "Grants a passive tree refund point", "Даёт очко отмены для древа умений", 80, { act = "regret", w = 22, lvl = 10, icon = "back-forth", color = "9adfd0" }),
	M("orb_lock", "orb", 5, "Sealing Wax", "Сургуч мастера", "Locks one property: it survives the next craft", "Запечатывает одно свойство: оно переживёт следующую переделку", 350, { act = "seal", w = 3, lvl = 40, icon = "wax-seal", color = "e05050" }),
	-- материалы
	M("scrap", "mat", 1, "Scrap", "Лом", "From salvaged gear. Used to upgrade items", "Из разобранных вещей. Нужен для улучшения", 1, { icon = "metal-scales", color = "b0a898" }),
	M("essence", "mat", 2, "Essence", "Эссенция", "From salvaged magical items", "Из разобранных волшебных вещей", 5, { icon = "fluffy-swirl", color = "7fb8ff" }),
	M("starmetal", "mat", 4, "Starmetal", "Звёздный металл", "From salvaged Epic and better items", "Из разобранных эпических вещей и лучше", 40, { icon = "metal-bar", color = "d8b8ff" }),
	M("abyss_core", "mat", 5, "Abyssal Core", "Ядро Бездны", "Needed for upgrades above +10", "Нужно для улучшений выше +10", 250, { icon = "abstract-010", color = "8a4dff" }),
	M("hide", "mat", 1, "Tough Hide", "Прочная шкура", "Dropped by beasts", "Добывается со зверей", 2, { icon = "animal-hide", color = "a87848" }),
	M("ichor", "mat", 2, "Ichor", "Ихор", "Dropped by monsters of the swamp and the Abyss", "Добывается с тварей топи и Бездны", 6, { icon = "acid-blob", color = "7ac46a" }),
	M("frost_salt", "mat", 2, "Frost Salt", "Морозная соль", "Found in the frozen peaks", "Находится в ледяных пиках", 9, { icon = "powder", color = "c8f0ff" }),
	M("ember_ash", "mat", 2, "Living Ash", "Живой пепел", "Still warm", "Всё ещё тёплый", 12, { icon = "burning-embers", color = "ff8a4a" }),
	M("rune_dust", "mat", 2, "Rune Dust", "Рунная пыль", "Used to raise runes", "Нужна для усиления рун", 8, { icon = "powder", color = "a8a0ff" }),
	M("moonherb", "mat", 1, "Moonherb", "Луноцвет", "The alchemist's favourite", "Любимая трава алхимика", 4, { icon = "herbs-bundle", color = "a8e8c8" }),
	-- расходники
	M("bread", "use", 1, "Traveller's Bread", "Дорожный хлеб", "Restores 35% Life over 6 seconds", "Восстанавливает 35% здоровья за 6 секунд", 3, { use = { heal = 35, dur = 6 }, icon = "sliced-bread", color = "e0b070", price = 12 }),
	M("stew", "use", 2, "Hearty Stew", "Сытное рагу", "Restores 70% Life over 8 seconds", "Восстанавливает 70% здоровья за 8 секунд", 9, { use = { heal = 70, dur = 8 }, icon = "camp-cooking-pot", color = "d08040", price = 45, lvl = 15 }),
	M("scroll_town", "use", 1, "Hearth Scroll", "Свиток очага", "Returns you to Lasthearth", "Возвращает в Последний Очаг", 5, { use = { town = true }, icon = "scroll-unfurled", color = "f0dca0", price = 25 }),
	M("elixir_xp", "use", 4, "Elixir of Insight", "Эликсир озарения", "+30% Experience for 20 minutes", "+30% опыта на 20 минут", 60, { use = { buff = "elixir_xp", dur = 1200 }, icon = "bubbling-flask", color = "b0ff9a" }),
	M("elixir_luck", "use", 4, "Elixir of Fortune", "Эликсир удачи", "+30% item Rarity for 20 minutes", "+30% редкости предметов на 20 минут", 60, { use = { buff = "elixir_luck", dur = 1200 }, icon = "standing-potion", color = "ffd86a" }),
	M("elixir_might", "use", 3, "Elixir of Might", "Эликсир мощи", "+15% Damage for 15 minutes", "+15% урона на 15 минут", 40, { use = { buff = "elixir_might", dur = 900 }, icon = "potion-ball", color = "ff7a5a", price = 400, lvl = 20 }),
	M("elixir_stone", "use", 3, "Elixir of Stone", "Эликсир камня", "10% less Damage taken for 15 minutes", "Получаемый урон меньше на 10% на 15 минут", 40, { use = { buff = "elixir_stone", dur = 900 }, icon = "round-potion", color = "b8a888", price = 400, lvl = 20 }),
	M("book_skill", "use", 4, "Tome of Insight", "Фолиант прозрения", "Grants experience to a chosen skill", "Даёт опыт выбранному умению", 90, { use = { skillxp = 0.35 }, icon = "spell-book", color = "a0c8ff" }),
	M("token_respec", "use", 5, "Hourglass of Return", "Часы возвращения", "Fully resets the passive tree and attributes", "Полностью сбрасывает древо умений и атрибуты", 250, { use = { respec = true }, icon = "hourglass", color = "ffe0a0" }),
	-- ключи и печати
	M("seal_abyss", "key", 4, "Abyssal Seal", "Печать Бездны", "Opens the endless Abyss at the Warden", "Открывает бесконечную Бездну у Проводника", 30, { icon = "ancient-ruins", color = "a060ff" }),
	M("key_vault", "key", 3, "Vault Key", "Ключ сокровищницы", "Opens locked vaults inside dungeons", "Открывает запертые хранилища в подземельях", 25, { icon = "key", color = "ffd060" }),
	M("sigil_boss", "key", 5, "Sigil of the Fallen", "Знак павших", "Summons a world boss at its altar", "Призывает мирового босса у его алтаря", 200, { icon = "summits", color = "ff6a6a" }),
}
