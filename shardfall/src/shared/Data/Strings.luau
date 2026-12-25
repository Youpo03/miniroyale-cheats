--!nonstrict
--[[ Общие подписи: ошибки сервера, стихии, ячейки, виды предметов. Тексты отдельных окон живут рядом с окнами. ]]
local function T(en, ru) return { en = en, ru = ru } end
return {
	-- ошибки
	err_unknown = T("Unknown action", "Неизвестное действие"), err_rate = T("Too fast. Take a breath", "Слишком часто. Выдохни"), err_args = T("Something went wrong", "Что-то пошло не так"),
	err_internal = T("The server stumbled. Try again", "Сервер споткнулся. Попробуй ещё раз"), err_net = T("No connection", "Нет связи"),
	err_loading = T("Still loading", "Ещё загружается"), err_gold = T("Not enough gold", "Не хватает золота"), err_mats = T("Not enough materials", "Не хватает материалов"), err_full = T("Inventory is full", "Рюкзак полон"),
	err_level = T("Level is too low", "Не хватает уровня"), err_attr = T("Attributes are too low", "Не хватает характеристик"), err_slot = T("Does not fit here", "Сюда не подходит"), err_item = T("Item not found", "Предмет не найден"),
	err_locked = T("The item is locked", "Предмет закрыт на замок"), err_far = T("Too far away", "Слишком далеко"), err_combat = T("Not during a fight", "Не во время боя"), err_dead = T("You are dead. Awkward", "Ты мёртв. Неловко вышло"),
	err_points = T("No points left", "Очков больше нет"), err_path = T("Not connected to your path", "Не связано с твоим путём"), err_link = T("Other nodes depend on it", "На нём держатся другие узлы"), err_taken = T("Already taken", "Уже взято"),
	err_corrupted = T("Corrupted items cannot be changed", "Осквернённые предметы нельзя менять"), err_rarity = T("Wrong rarity", "Не та редкость"), err_noaffix = T("No room for another property", "Нет места для свойства"), err_max = T("Already at maximum", "Уже максимум"),
	err_socket = T("No free socket", "Нет свободного гнезда"), err_cd = T("Not ready yet", "Ещё не готово"), err_mana = T("Not enough mana", "Не хватает маны"), err_need_melee = T("Needs a melee weapon", "Нужно оружие ближнего боя"),
	err_need_bow = T("Needs a bow", "Нужен лук"), err_need_shield = T("Needs a shield", "Нужен щит"), err_known = T("Already learned", "Уже изучено"), err_unlearned = T("This skill is not learned yet", "Это умение ещё не изучено"), err_stun = T("You cannot move", "Ты не можешь двигаться"), err_rune = T("The rune does not fit this skill", "Руна не подходит к навыку"),
	err_busy = T("Busy", "Занято"), err_player = T("Player not found", "Игрок не найден"), err_party_full = T("The party is full", "Отряд полон"), err_in_party = T("Already in a party", "Уже в отряде"), err_leader = T("Only the leader can do this", "Это может только лидер"),
	err_guild = T("No guild", "Нет гильдии"), err_in_guild = T("Already in a guild", "Уже в гильдии"), err_guild_full = T("The guild is full", "Гильдия полна"), err_name = T("This name will not do", "Такое имя не подойдёт"), err_name_taken = T("The name is taken", "Имя занято"),
	err_rank = T("Your rank is too low", "Не хватает ранга"), err_service = T("The service is unavailable now", "Служба сейчас недоступна"), err_quest = T("Not available", "Недоступно"), err_reqs = T("Requirements are not met", "Условия не выполнены"),
	err_dungeon = T("The entrance is closed", "Вход закрыт"), err_instance = T("Not in a dungeon", "Только в подземелье"), err_town = T("Only in town", "Только в городе"), err_waypoint = T("Not discovered yet", "Ещё не открыто"), err_bound = T("The item is bound to you", "Предмет привязан к тебе"),
	to_lost = T("No room: the item is waiting in Lost Items", "Нет места: вещь ждёт в «Потерянном»"), err_code = T("This code does not work", "Такой код не подходит"), err_solo = T("This path is walked alone", "Этот путь проходят в одиночку"),
	err_trade = T("The trade was cancelled", "Обмен отменён"), err_seal = T("Needs a Seal of the Abyss", "Нужна печать Бездны"), err_save = T("Your data did not load. Rejoin, nothing is lost", "Данные не загрузились. Перезайди, ничего не потеряно"),
	-- стихии
	dt_phys = T("Physical", "Физический"), dt_fire = T("Fire", "Огонь"), dt_cold = T("Cold", "Холод"), dt_light = T("Lightning", "Молния"), dt_void = T("Void", "Пустота"),
	-- ячейки
	slot_main = T("Weapon", "Оружие"), slot_off = T("Off-hand", "Вторая рука"), slot_helm = T("Helmet", "Шлем"), slot_chest = T("Chest", "Доспех"), slot_gloves = T("Gloves", "Перчатки"), slot_boots = T("Boots", "Сапоги"), slot_belt = T("Belt", "Пояс"),
	slot_cloak = T("Cloak", "Плащ"), slot_amulet = T("Amulet", "Амулет"), slot_ring1 = T("Ring", "Кольцо"), slot_ring2 = T("Ring", "Кольцо"), slot_ring = T("Ring", "Кольцо"), slot_relic = T("Relic", "Реликвия"), slot_jewel = T("Tree Jewel", "Самоцвет древа"),
	-- виды
	kind_sword = T("Sword", "Меч"), kind_axe = T("Axe", "Топор"), kind_mace = T("Mace", "Булава"), kind_dagger = T("Dagger", "Кинжал"), kind_wand = T("Wand", "Жезл"), kind_greatsword = T("Greatsword", "Двуручный меч"), kind_greataxe = T("Greataxe", "Секира"),
	kind_hammer = T("Hammer", "Молот"), kind_spear = T("Spear", "Копьё"), kind_scythe = T("Scythe", "Коса"), kind_staff = T("Staff", "Посох"), kind_bow = T("Bow", "Лук"), kind_shield = T("Shield", "Щит"), kind_tome = T("Tome", "Гримуар"), kind_quiver = T("Quiver", "Колчан"),
	kind_plate = T("Plate", "Латы"), kind_leather = T("Leather", "Кожа"), kind_cloth = T("Cloth", "Ткань"), kind_scale = T("Scale", "Чешуя"), kind_templar = T("Templar", "Храмовая броня"), kind_shadow = T("Shadow", "Теневая броня"),
	kind_belt = T("Belt", "Пояс"), kind_cloak = T("Cloak", "Плащ"), kind_amulet = T("Amulet", "Амулет"), kind_ring = T("Ring", "Кольцо"), kind_relic = T("Relic", "Реликвия"), kind_jewel = T("Tree Jewel", "Самоцвет древа"),
	-- характеристики
	str = T("Strength", "Сила"), dex = T("Dexterity", "Ловкость"), int = T("Intellect", "Интеллект"), vit = T("Vitality", "Живучесть"), lvl = T("Level", "Уровень"),
	life = T("Life", "Здоровье"), mana = T("Mana", "Мана"), barrier = T("Barrier", "Барьер"), armour = T("Armour", "Броня"), evasion = T("Evasion", "Уклонение"), gold = T("Gold", "Золото"), xp = T("Experience", "Опыт"),
	lvl_n = T("Level %d", "Уровень %d"), lvl_short = T("Lv. %d", "Ур. %d"), req_lvl = T("Requires level %d", "Нужен уровень %d"),
}
