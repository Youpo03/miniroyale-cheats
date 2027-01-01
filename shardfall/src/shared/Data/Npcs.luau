--!nonstrict
--[[ Жители. at — место из Data/World, off — сдвиг {x, z}, yaw — поворот в градусах (0 = лицом на север, -Z).
services — кнопки в разговоре: shop smith jewel alchemy skills stash guild party market pets abyss inn asc
hi — приветствия, topics — темы для расспросов {вопрос, ответ, условие: выполненное задание}. ]]
local function T(en, ru) return { en = en, ru = ru } end
local function N(id, at, off, yaw, en, ru, ten, tru, look, services, hi, topics, extra)
	local t = { id = id, at = at, off = off, yaw = yaw, name = T(en, ru), title = T(ten, tru), look = look, services = services, hi = hi, topics = topics }
	for k, v in extra or {} do t[k] = v end
	return t
end
return {
	N("mira", "hearth", { 9, -9 }, 135, "Mira", "Мира", "Keeper of the Hearth", "Хранительница Очага",
		{ style = "keeper", skin = "f0d0b8", hair = "c8583a", hairStyle = "long", cloth = "f0ead8", trim = "ffb050", glow = "ffb868" }, { "asc" },
		{ T("The fire says you are not cold any more. That is good.", "Огонь говорит, что ты больше не мёрзнешь. Это хорошо."), T("Sit for a minute. The world has been ending for a hundred years, it can wait.", "Посиди минуту. Мир кончается уже сто лет, подождёт."), T("I counted: you have come back more often than you left. I like that number.", "Я посчитала: ты возвращаешься чаще, чем уходишь. Мне нравится это число.") },
		{
			{ T("What is the Hearth?", "Что такое Очаг?"), T("A fire that needs no wood. They say it was found burning in an empty field a hundred years ago, and a town grew around it. I have been looking after it for as long as I can remember. I cannot remember very far.", "Огонь, которому не нужны дрова. Говорят, сто лет назад его нашли горящим посреди пустого поля, и вокруг вырос город. Я слежу за ним столько, сколько себя помню. Помню я себя недолго.") },
			{ T("Who are the Shardbearers?", "Кто такие Осколконосцы?"), T("When the Heart of the World broke, its splinters fell like rain. Most fell into stones, some into monsters. A few fell into people who were dying anyway. Those people stood up again. You are one of them.", "Когда Сердце Мира разбилось, осколки падали дождём. Большинство — в камни, некоторые — в чудовищ. А несколько — в людей, которые и так умирали. Эти люди встали снова. Ты — из них.") },
			{ T("Who was Valdrak?", "Кем был Валдрак?"), T("A king whom everyone called kind. Then he struck the Heart with his own sword. Nobody knows why. I dream about his hands sometimes. Strange, is it not? I have never seen him.", "Король, которого все звали добрым. А потом он ударил по Сердцу собственным мечом. Никто не знает почему. Мне иногда снятся его руки. Странно, правда? Я же никогда его не видела.") },
			{ T("Do you know who you were?", "Ты знаешь, кем была?"), T("Now I do. A memory someone paid with. It turned out memories burn well. But a fire is not only what was burned, it is also everyone who was warmed. I am staying.", "Теперь — да. Воспоминанием, которым расплатились. Оказалось, память хорошо горит. Но огонь — это не только то, что сгорело, но и все, кто согрелся. Я остаюсь."), "s6_4" },
		}),
	N("borin", "hearth", { -66, 6 }, 270, "Borin", "Борин", "Blacksmith", "Кузнец",
		{ style = "smith", skin = "c89070", hair = "4a3020", beard = true, cloth = "7a4a30", trim = "3a2a20", weapon = "Hammer_Small_01", big = true }, { "smith", "shop" },
		{ T("Bring metal, bring money, bring it in one piece. Any two of three.", "Неси металл, неси деньги, неси целым. Любые два из трёх."), T("Good blade. Bad edge. Let me see it.", "Клинок хорош. Заточка — нет. Дай сюда."), T("+10 and above I do with my eyes closed. So I don't have to watch.", "Выше +10 точу с закрытыми глазами. Чтобы не смотреть.") },
		{
			{ T("Where did you learn the trade?", "Где ты учился?"), T("From my brother Dorn. He went north to find the best fire for steel. Found it, I think. Never wrote what it cost.", "У брата, Дорна. Он ушёл на север искать лучший огонь для стали. Думаю, нашёл. Чего это стоило — не написал.") },
			{ T("Can an item break?", "Вещь может сломаться?"), T("Not in my hands. If the upgrade fails, you lose materials and I lose my temper. The item stays.", "Не в моих руках. Если улучшение не вышло, ты теряешь материалы, я — терпение. Вещь остаётся.") },
			{ T("I met Dorn.", "Я встретил Дорна."), T("Alive? ...Grumpy? Then it is him. Here, this round is on the forge.", "Живой? …Ворчит? Значит, точно он. Держи, сегодня угощает кузница."), "s5_3" },
		}, { shop = "smith" }),
	N("lira", "hearth", { -50, -44 }, 315, "Lira", "Лира", "Jeweller", "Ювелир",
		{ style = "noble", skin = "8a5a40", hair = "2a2028", hairStyle = "bun", cloth = "5a3a8a", trim = "f0c860", glasses = true }, { "jewel", "shop" },
		{ T("Don't breathe on the opal, please. It gets shy.", "Не дышите на опал, пожалуйста. Он стесняется."), T("Three rubies together do not simply shine. They talk.", "Три рубина вместе не просто блестят. Они разговаривают."), T("Every socket is a question. A gem is an answer. Not always the right one.", "Каждое гнездо — вопрос. Самоцвет — ответ. Не всегда правильный.") },
		{
			{ T("What do gems do?", "Что дают самоцветы?"), T("The same stone behaves differently in a sword, in armour and in a ring. And it changes the look of the thing. Three equal stones make a better one. That is arithmetic, not magic.", "Один и тот же камень ведёт себя по-разному в мече, в доспехе и в кольце. И меняет вид вещи. Из трёх одинаковых выходит один получше. Это арифметика, а не магия.") },
			{ T("What is a Resonance?", "Что такое резонанс?"), T("When certain stones are worn together, they begin to sound. I know a dozen combinations. I suspect there are over two dozen. Experiment! You have more fingers than I have patience.", "Когда определённые камни носят вместе, они начинают звучать. Я знаю дюжину сочетаний. Подозреваю, что их больше двух дюжин. Пробуйте! Пальцев у вас больше, чем у меня терпения.") },
		}, { shop = "jeweller" }),
	N("fennick", "hearth", { 50, -44 }, 45, "Fennick", "Фенник", "Alchemist", "Алхимик",
		{ style = "alchemist", skin = "e8c0a0", hair = "6aa84a", hairStyle = "wild", cloth = "4a6a4a", trim = "c0a060", goggles = true }, { "alchemy", "shop" },
		{ T("The explosion you just heard was planned. The second one was not.", "Взрыв, который ты сейчас слышал, — по плану. Второй — нет."), T("Drink this. If it goes green, that's me. If you go green, that's also me.", "Выпей. Позеленеет зелье — это я. Позеленеешь ты — тоже я."), T("Moonherb! Did you bring moonherb? You have a moonherb face.", "Луноцвет! Ты принёс луноцвет? У тебя лицо человека с луноцветом.") },
		{
			{ T("How do belt potions work?", "Как работают зелья на поясе?"), T("They never run out, they just get tired. Kills refill them, elites refill faster, the town refills them fully. I can make them stronger, for herbs.", "Они не кончаются, а устают. Убийства их наполняют, элита — быстрее, город — полностью. Могу сделать сильнее, за травы.") },
			{ T("Are you all right?", "Ты в порядке?"), T("Define «all right». I sleep, I eat, my shadow left me in spring. We write to each other.", "Смотря что считать порядком. Сплю, ем, тень ушла от меня весной. Переписываемся.") },
		}, { shop = "alchemist" }),
	N("orsin", "hearth", { 0, -84 }, 0, "Archivist Orsin", "Архивариус Орсин", "Keeper of Skills", "Хранитель умений",
		{ style = "scholar", skin = "d8b898", hair = "e8e8f0", beard = true, longBeard = true, cloth = "3a4a7a", trim = "d8c070", hat = "wizard", weapon = "Staff_Gem_01" }, { "skills", "shop" },
		{ T("Quietly, please. The books are asleep.", "Тише, пожалуйста. Книги спят."), T("I have read everything here twice. The second time some of it was different.", "Я прочёл здесь всё дважды. Во второй раз кое-что было другим."), T("There are no useless skills. There are useless combinations. I collect those as well.", "Бесполезных умений нет. Есть бесполезные сочетания. Их я тоже собираю.") },
		{
			{ T("How do I learn other classes' skills?", "Как выучить чужие умения?"), T("Anyone may learn anything. Pay for the lesson and practise. A skill grows only when used, not when owned.", "Любой может выучить что угодно. Плати за урок и упражняйся. Умение растёт, когда им пользуются, а не когда оно есть.") },
			{ T("What are runes for?", "Зачем нужны руны?"), T("A skill is a word. Runes are the grammar. Up to five per skill, and the slots open as the skill grows. Fireball plus Splitting plus Echo is already a sentence. A rude one.", "Умение — это слово. Руны — грамматика. До пяти на умение, места открываются с его ростом. Огненный шар плюс Расщепление плюс Эхо — уже целое предложение. Неприличное.") },
			{ T("What do you know about the Heart?", "Что ты знаешь о Сердце?"), T("In the old tongue one word, «mir», means the world, and peace, and it was also a woman's name. So nobody can say for sure what «the Heart of Mir» really means. Translators have been arguing for three hundred years.", "На старом языке одно слово «мир» значит и свет, и покой. А ещё так звали женщин. Так что никто не знает точно, что такое «Сердце Мира» — чьё оно. Переводчики спорят триста лет.") },
		}, { shop = "scholar" }),
	N("griznak", "hearth", { 66, 6 }, 90, "Griznak", "Гризнак", "Vault Keeper", "Хранитель сокровищницы",
		{ style = "goblin", skin = "7aa84a", cloth = "3a3a4a", trim = "e0b040", monocle = true, small = true }, { "stash" },
		{ T("All your things are here. I checked. Twice. With pleasure.", "Все твои вещи здесь. Проверял. Дважды. С удовольствием."), T("Goblins do not steal. Goblins take early. I am retired.", "Гоблины не крадут. Гоблины берут заранее. Я на пенсии."), T("New shelf? Gold first, shelf second, joke third.", "Новая полка? Сначала золото, потом полка, потом шутка.") },
		{
			{ T("A goblin guards the vault?", "Сокровищницу охраняет гоблин?"), T("Who knows better how it can be robbed? Forty years, not one theft. Except the first week. We do not talk about the first week.", "А кто лучше знает, как её ограбить? Сорок лет — ни одной кражи. Кроме первой недели. О первой неделе мы не говорим.") },
			{ T("Do you know Gnash?", "Ты знаешь Грызлопа?"), T("Cousin. Always wanted a crown. We gave him a pot, for a laugh. Nobody expected him to rule well.", "Двоюродный брат. Всегда хотел корону. Мы дали ему кастрюлю, для смеху. Никто не думал, что он станет править.") },
		}),
	N("kaelen", "hearth", { 58, 58 }, 135, "Commander Kaelen", "Командор Каэлен", "Guilds and Parties", "Гильдии и отряды",
		{ style = "knight", skin = "b88868", hair = "2a2a30", cloth = "2a4a7a", metal = "b8c0cc", trim = "e0c060", cape = "2a4a8a", weapon = "Ornate_Sword_01", big = true }, { "guild", "party", "board" },
		{ T("Alone you are brave. Together you come back.", "В одиночку ты храбр. Вместе — ещё и возвращаешься."), T("The board has work. The work has teeth. Take a friend.", "На доске есть работа. У работы есть зубы. Возьми друга."), T("My record is eleven minutes without someone asking about the bank.", "Мой рекорд — одиннадцать минут без вопроса о хранилище.") },
		{
			{ T("Why join a guild?", "Зачем вступать в гильдию?"), T("Shared vault, weekly work, bonuses that grow with the guild. And someone who asks why you were not here yesterday.", "Общее хранилище, недельная работа, бонусы, которые растут вместе с гильдией. И кто-то, кто спросит, почему тебя вчера не было.") },
			{ T("How does party loot work?", "Как делится добыча?"), T("Everyone sees only their own loot. I introduced that rule after the Great Chandelier Quarrel.", "Каждый видит только свою добычу. Я ввёл это правило после Великой ссоры из-за люстры.") },
		}),
	N("marta", "hearth", { -26, 66 }, 200, "Marta", "Марта", "Innkeeper", "Хозяйка таверны",
		{ style = "villager", skin = "f0c8a8", hair = "e0b060", hairStyle = "bun", cloth = "a04a3a", trim = "f0ead0", apron = true, big = true }, { "inn", "shop" },
		{ T("Hungry heroes make mistakes. Sit down.", "Голодный герой делает ошибки. Садись."), T("The stew is hot, the bread is fresh, the bard is asleep. Perfect evening.", "Рагу горячее, хлеб свежий, бард спит. Идеальный вечер."), T("Boots off the table. The hero may stay.", "Сапоги со стола. Герой может остаться.") },
		{
			{ T("What do people say?", "Что говорят люди?"), T("That something crawls out of rifts every now and then, and whoever closes it goes home rich. That a golden goblin runs around the forest. That the old oak moved. I moved my cellar, just in case.", "Что время от времени из разломов что-то лезет, и кто разлом закроет — уходит богатым. Что по лесу бегает золотой гоблин. Что старый дуб пошевелился. Я на всякий случай перенесла погреб.") },
			{ T("A room for the night?", "Есть комната на ночь?"), T("Fifteen minutes by the fire is enough for you people. You rest like cats: anywhere, and with one eye.", "Вашему брату хватает пяти минут у огня. Вы отдыхаете как коты: где угодно и одним глазом.") },
		}, { shop = "inn" }),
	N("zafira", "hearth", { -66, 52 }, 235, "Zafira", "Зафира", "Night Market", "Ночной рынок",
		{ style = "rogue", skin = "a87050", cloth = "3a2a4a", trim = "c06ad0", hood = true, mask = true }, { "market" },
		{ T("The goods change every few hours. So do I.", "Товар меняется каждые несколько часов. Я тоже."), T("I don't know where it's from. You don't know who sold it. Everyone is happy.", "Я не знаю, откуда это. Ты не знаешь, кто продал. Все счастливы."), T("Gamble? I call it «investing with closed eyes».", "Азарт? Я зову это «вложением вслепую».") },
		{
			{ T("What is the wheel of chance?", "Что за покупка вслепую?"), T("You pay, I give you a wrapped thing of the kind you ask for. Mostly junk. Sometimes a legend. The mathematics is on my side, the hope is on yours.", "Ты платишь — я даю завёрнутую вещь того вида, какой просишь. Чаще хлам. Иногда легенда. Математика на моей стороне, надежда — на твоей.") },
		}, { shop = "market" }),
	N("twig", "hearth", { 26, 70 }, 170, "Twig", "Веточка", "Beast Friend", "Зверолов",
		{ style = "villager", skin = "e8c8a0", hair = "7ab04a", hairStyle = "short", cloth = "5a7a3a", trim = "e0c080", small = true, leaf = true }, { "pets" },
		{ T("Shh. It's hatching. Or thinking. Hard to tell with eggs.", "Тсс. Оно вылупляется. Или думает. С яйцами не поймёшь."), T("He likes you! He bites everyone he likes.", "Ты ему нравишься! Он кусает всех, кто ему нравится."), T("A companion is not a weapon. It is a reason to come home.", "Спутник — не оружие. Это причина вернуться домой.") },
		{
			{ T("What do companions give?", "Что дают спутники?"), T("A little help and a lot of company. They grow with you. At level fifteen they learn a trick. No pet will win a fight for you. The best ones will make you want to win it.", "Немного помощи и много компании. Они растут вместе с тобой. На пятнадцатом уровне учат трюк. Ни один питомец не победит за тебя. Лучшие — заставят захотеть победить.") },
		}),
	N("warden", "hearth", { 0, 88 }, 180, "The Warden", "Проводник", "Gate of the Abyss", "Врата Бездны",
		{ style = "warden", skin = "6a6a80", cloth = "1a1628", trim = "a060ff", glow = "a060ff", hood = true, weapon = "Staff_Gem_01", big = true }, { "abyss", "shop" },
		{ T("You look down. It is polite to wait until it looks back.", "Ты смотришь вниз. Вежливо подождать, пока оно посмотрит в ответ."), T("Every depth has its price. I only collect the seals.", "У каждой глубины своя цена. Я лишь собираю печати."), T("I went to the bottom once. I am still going.", "Однажды я пошёл ко дну. Я всё ещё иду.") },
		{
			{ T("What is the Abyss?", "Что такое Бездна?"), T("The crack that opened under the Heart. It has no floors, only depths we have named. Each depth is worse and pays better. The clock is not mine.", "Трещина, что открылась под Сердцем. У неё нет этажей, только глубины, которым мы дали имена. Каждая хуже и щедрее предыдущей. Часы — не мои.") },
			{ T("How deep has anyone gone?", "Как глубоко доходили?"), T("The names are on the stone by the Hearth. The ones who went deeper than the stone knows did not come to carve.", "Имена — на камне у Очага. Те, кто ушёл глубже, чем знает камень, не вернулись их высечь.") },
		}, { shop = "abyss" }),
	------------------------------------------------------------------ в мире
	N("hermit", "hermit", { 6, 4 }, 160, "Prohor", "Прохор", "Hermit", "Отшельник",
		{ style = "villager", skin = "d8b090", hair = "c8c8c0", beard = true, longBeard = true, cloth = "6a6048", trim = "8a7a50", weapon = "Goblin_Staff_01" }, { "shop" },
		{ T("Seven years of silence. You are the ninth to interrupt it this week.", "Семь лет молчания. Ты девятый, кто его прервал на этой неделе."), T("The mushrooms on the left are food. On the right — conversation.", "Грибы слева — еда. Справа — собеседники.") },
		{ { T("Why do you live here?", "Почему ты живёшь здесь?"), T("Listening to trees. They all repeat one word since the Heart broke. «Return.» I do not know whether it is a request or a warning.", "Слушаю деревья. С тех пор как разбилось Сердце, они повторяют одно слово: «Верни». Не знаю, просьба это или предупреждение.") } }, { shop = "traveller" }),
	N("witch", "witch_hut", { -4, 2 }, 170, "Aunt Moss", "Тётушка Мох", "Bog Witch (Retired)", "Болотная ведьма на покое",
		{ style = "witch", skin = "a8b890", hair = "5a6a3a", hairStyle = "long", cloth = "3a4a3a", trim = "90b060", hat = "witch", weapon = "Goblin_Staff_01" }, { "shop" },
		{ T("I don't eat travellers. Too many bones, too many stories.", "Путников не ем. Много костей и много историй."), T("Wipe your feet. Then wipe them again, it's a swamp.", "Вытирай ноги. Потом ещё раз — это болото.") },
		{ { T("Did you know Morwen?", "Ты знала Морвейн?"), T("Everyone knew. She laughed so loud the frogs stopped to listen. She went across the lake to bring wedding ribbons, and the water kept her. The king came here on his knees and asked me to return her. I said it cannot be done. He said: then I will find someone who lies better.", "Все знали. Смеялась так, что лягушки замолкали послушать. Поплыла через озеро за свадебными лентами, и вода её не отдала. Король приходил сюда на коленях, просил вернуть. Я сказала: нельзя. Он ответил: тогда найду того, кто врёт лучше.") } }, { shop = "witch" }),
	N("caravaneer", "caravan", { 6, 3 }, 200, "Nazir", "Назир", "Caravaneer", "Караванщик",
		{ style = "desert", skin = "b07848", hair = "2a2020", beard = true, cloth = "d8a850", trim = "a03a3a", turban = true, big = true }, { "shop" },
		{ T("For you, a special price. For everyone it is special.", "Для тебя — особая цена. Для каждого она особая."), T("The camel died. The business did not.", "Верблюд умер. Дело — нет.") },
		{ { T("Why is it always noon?", "Почему всегда полдень?"), T("Sekhar was given a shard and asked the sun to stay. It stayed. The wells dried in a year. He is still pleased, they say. Under the ground, where he cannot see it.", "Сехару дали осколок, и он попросил солнце не уходить. Солнце осталось. Колодцы высохли за год. Говорят, он до сих пор доволен. Под землёй, откуда не видно.") } }, { shop = "caravan" }),
	N("captain", "watchpost", { 6, 3 }, 200, "Captain Helga", "Капитан Хельга", "Last Watch", "Последняя застава",
		{ style = "knight", skin = "f0d0c0", hair = "e8d8a0", hairStyle = "braid", cloth = "4a6a8a", metal = "a8b8c8", trim = "e0e8f0", cape = "e8eef4", weapon = "Halberd_06" }, { "shop" },
		{ T("The relief is late. By sixty years.", "Смена опаздывает. На шестьдесят лет."), T("Stamp your feet. Those who don't, stay.", "Топай ногами. Кто не топает — остаётся.") },
		{ { T("What happened to the city?", "Что случилось с городом?"), T("Isgerd, the king's sister. She loved him too much to refuse. He asked her to stop the last day when his bride was alive. She stopped it. With everyone inside.", "Исгерд, сестра короля. Слишком любила его, чтобы отказать. Он попросил остановить последний день, когда его невеста была жива. Она остановила. Вместе со всеми, кто там был.") } }, { shop = "north" }),
	N("smith", "last_smith", { -4, 2 }, 190, "Dorn", "Дорн", "The Last Smith", "Последний кузнец",
		{ style = "smith", skin = "a06a50", hair = "d0d0d0", beard = true, cloth = "4a3030", trim = "ff8a3a", weapon = "Hammer_Small_02", big = true }, { "smith", "shop" },
		{ T("Borin sent you? Tell him his soldering was bad then and is bad now.", "Борин послал? Передай: паял он плохо тогда и плохо сейчас."), T("Here even the anvil sweats.", "Здесь потеет даже наковальня.") },
		{ { T("What did the crown cost?", "Чего стоила корона?"), T("Maggaroth does not take gold. The king paid with a memory: the brightest one. They threw it into the furnace. It would not melt. It just burned and burned. In the end the demon got scared and threw it out, somewhere to the south. A little fire in an empty field.", "Маггарот не берёт золото. Король заплатил воспоминанием — самым ярким. Его бросили в печь. А оно не плавилось, только горело и горело. Под конец демон испугался и вышвырнул его куда-то на юг. Маленький огонёк в пустом поле.") } }, { shop = "north" }),
	N("oracle", "sky_stair", { 6, 3 }, 200, "Il", "Иль", "Oracle", "Оракул",
		{ style = "keeper", skin = "c8d0f0", hair = "f0f0ff", hairStyle = "long", cloth = "6a5ab0", trim = "c0d8ff", glow = "a0b8ff", blindfold = true }, { "shop" },
		{ T("I knew you would come. I say that to everyone, but this time it is true.", "Я знала, что ты придёшь. Я всем так говорю, но сейчас это правда."), T("Do not look down. There is no down here.", "Не смотри вниз. Здесь нет низа.") },
		{ { T("Can the Heart be restored?", "Можно ли восстановить Сердце?"), T("It is doing it by itself. Piece by piece, in you, in others like you. The question is what it will be when it remembers. Hearts are not repaired to the way they were. They are repaired to the way they can be.", "Оно восстанавливает себя само. По кусочку — в тебе, в таких, как ты. Вопрос в том, каким оно станет, когда вспомнит. Сердца чинят не так, как было, а так, как получится.") } }, { shop = "sky" }),
}
