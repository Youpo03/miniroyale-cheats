--!nonstrict
--[[ Настройки: игра, звук, графика, интерфейс, управление, герой (промокод, «застрял», смена героя, сброс).
Ключи — Progress.SETTINGS на сервере; всё применяется сразу. Открыть: Win.open("settings", {tab="keys"}). ]]
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp = require(UI.Ui), require(UI.Comp)
local Journal = require(script.Parent.Quests)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local def = { id = "settings", title = { en = "Settings", ru = "Настройки" }, icon = "settings", w = 960, h = 650 }

---------------------------------------------------------------- строки
--- Строка настройки: название, пояснение и место под переключатель справа.
local function line(w, list, order: number, name: string, about: string?, cw: number)
	local f = Comp.card(list, { s = U(1, 0, 0, 0), auto = "y", o = order })
	local col = Ui.frame(f, { s = U(1, -cw - 30, 0, 0), auto = "y", p = U(0, 12, 0, 0), list = "y", gap = 2, pad = { 0, if w.compact then 6 else 9 } })
	Ui.text(col, name, { size = 15, font = "bold", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 1 })
	if about then Ui.text(col, about, { size = 12, color = "dim", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 2 }) end
	Ui.frame(f, { s = U(0, 1, 0, if w.compact then 38 else 46) })
	return Ui.frame(f, { s = U(0, cw, 0, 36), a = "r", p = U(1, -12, 0.5, 0) })
end
local function toggle(w, list, order, key: string, default: boolean, name, about)
	local r = line(w, list, order, name, about, 60)
	local t = Comp.toggle(r, State.setting(key, default) == true, { a = "r", p = U(1, 0, 0.5, 0) }, function(v) State.setSetting(key, v) end)
	t.frame.Name = "set_" .. key
end
local function pick(w, list, order, key: string, default, options, name, about)
	local r = line(w, list, order, name, about, if w.compact then 190 else 220)
	local p = Comp.pick(r, options, State.setting(key, default), { s = U(1, 0, 0, 32), a = "r", p = U(1, 0, 0.5, 0) }, function(v) State.setSetting(key, v) end)
	p.frame.Name = "set_" .. key
end
local function percent(v: number): string return math.floor(v * 100 + 0.5) .. "%" end
local function slider(w, list, order, key: string, default: number, min: number, max: number, name, about, live)
	local r = line(w, list, order, name, about, if w.compact then 230 else 300)
	local s = Comp.slider(r, { s = U(1, 0, 0, 28), a = "r", p = U(1, 0, 0.5, 0), min = min, max = max, step = 0.05, value = State.setting(key, default), fmt = percent }, function(v, done)
		if done then State.setSetting(key, v)
		elseif live and State.acc then
			State.acc.settings[key] = v
			live()
		end
	end)
	s.frame.Name = "set_" .. key
end
local function note(list, order: number, t: string)
	Ui.text(list, t, { size = 12, color = "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", x = "c", o = order })
end

---------------------------------------------------------------- разделы
local TAB = {}

function TAB.game(w, list)
	Comp.head(list, L("Fight", "Бой"), { o = 1, x = "l" })
	toggle(w, list, 2, "autoTarget", true, L("Aim at the nearest enemy", "Целиться в ближайшего врага"), L("Skills turn to an enemy near the cursor by themselves.", "Умения сами поворачиваются к врагу рядом с курсором."))
	toggle(w, list, 3, "hold", true, L("Repeat while the key is held", "Повторять, пока клавиша зажата"), L("Hold a skill key and the hero keeps using it.", "Зажми клавишу умения — герой будет применять его снова и снова."))
	Comp.head(list, L("Loot", "Добыча"), { o = 4, x = "l" })
	toggle(w, list, 5, "autoLoot", true, L("Pick up items by walking over", "Подбирать вещи самому"), L("Materials and gold are always collected.", "Материалы и золото собираются всегда."))
	local from, salv = {}, { { 0, L("Keep everything", "Ничего") } }
	for i = 1, 5 do table.insert(from, { i, Loc.t(Balance.RARITY[i].name) }) end
	for i = 1, 4 do table.insert(salv, { i, Loc.t(Balance.RARITY[i].name) }) end
	pick(w, list, 6, "lootMin", 1, from, L("Pick up from", "Подбирать начиная с"), L("Weaker items stay on the ground.", "Вещи слабее остаются лежать."))
	pick(w, list, 7, "autoSalvage", 0, salv, L("Salvage on pickup", "Разбирать при подборе"), L("Items up to this rarity turn into materials at once.", "Вещи до этой редкости сразу становятся материалами."))
	Comp.head(list, L("Learning", "Обучение"), { o = 8, x = "l" })
	toggle(w, list, 9, "help", true, L("Hints for the first steps", "Подсказки первых шагов"), L("Short cards that appear when you need them.", "Короткие карточки, которые появляются, когда нужны."))
	local r = line(w, list, 10, L("Show the training again", "Показать обучение заново"), L("All cards will appear once more.", "Все карточки появятся ещё раз."), 160)
	local b
	b = Comp.button(r, L("Start over", "Заново"), { icon = "refresh", s = U(1, 0, 0, 34), a = "r", p = U(1, 0, 0.5, 0) }, function()
		State.setSetting("tut", 0)
		State.setSetting("help", true)
		Comp.enable(b, false)
		Ctl.Toast.show(L("The hints will appear again.", "Подсказки появятся снова."), { icon = "info" })
	end)
	b.Name = "tutReset"
end

function TAB.sound(w, list)
	local function live() if Ctl.Audio and Ctl.Audio.volumes then Ctl.Audio.volumes() end end
	local d = Ctl.Audio and Ctl.Audio.defaults or { master = 1, music = 0.6, sfx = 0.8, ui = 0.7, ambient = 0.6 }
	for i, q in {
		{ "master", L("Overall volume", "Общая громкость"), nil },
		{ "music", L("Music", "Музыка"), nil },
		{ "sfx", L("Fight and world", "Бой и мир"), L("Blows, skills, footsteps, chests.", "Удары, умения, шаги, сундуки.") },
		{ "ambient", L("Ambience", "Звуки природы"), L("Wind, water, birds, the crackle of the Hearth.", "Ветер, вода, птицы, треск Очага.") },
		{ "ui", L("Interface", "Интерфейс"), L("Buttons, windows, notifications.", "Кнопки, окна, уведомления.") },
	} do slider(w, list, i, q[1], d[q[1]], 0, 1, q[2], q[3], live) end
end

function TAB.graphics(w, list)
	pick(w, list, 1, "quality", "auto", { { "low", L("Low", "Низкое") }, { "auto", L("Auto", "Само") }, { "high", L("High", "Высокое") } }, L("Quality", "Качество"), L("Low: half the particles, no shadows or extra light. Choose it if the game stutters.", "Низкое: вдвое меньше частиц, без теней и лишнего света. Выбери, если игра тормозит."))
	toggle(w, list, 2, "shake", true, L("Camera shake", "Тряска камеры"), L("Heavy blows and explosions shake the screen.", "Тяжёлые удары и взрывы встряхивают экран."))
	toggle(w, list, 3, "outline", true, L("Outline the target", "Обводка цели"), L("The enemy under the cursor is outlined.", "Враг под курсором обведён контуром."))
	toggle(w, list, 4, "blood", true, L("Blood", "Кровь"), L("Red splashes on hits.", "Красные брызги при ударах."))
end

function TAB.ui(w, list)
	local r = line(w, list, 1, "Язык · Language", L("The whole game switches at once.", "Вся игра переключается сразу."), if w.compact then 190 else 220)
	local p = Comp.pick(r, { { "ru", "Русский" }, { "en", "English" } }, Loc.lang, { s = U(1, 0, 0, 32), a = "r", p = U(1, 0, 0.5, 0) }, function(v) State.setSetting("lang", v) end)
	p.frame.Name = "set_lang"
	if Ui.compact then note(list, 2, L("Interface size on a phone is chosen by the screen.", "На телефоне размер интерфейса подбирается по экрану."))
	else slider(w, list, 2, "scale", 1, 0.75, 1.3, L("Interface size", "Размер интерфейса"), L("Larger or smaller windows and panels.", "Крупнее или мельче окна и панели.")) end
	toggle(w, list, 3, "dmg", true, L("Damage numbers", "Числа урона"), L("Numbers above enemies and the hero.", "Цифры над врагами и героем."))
	toggle(w, list, 4, "names", true, L("Names over heads", "Имена над головами"), L("Names of other players.", "Подписи с именами других игроков."))
	toggle(w, list, 5, "news", true, L("Server news", "Новости сервера"), L("Rare finds and deeds of other players.", "Редкие находки и подвиги других игроков."))
end

local GROUPS = { { "fight", "Fight", "Бой" }, { "flask", "Flasks", "Фляги" }, { "other", "Other", "Прочее" }, { "window", "Windows", "Окна" } }
function TAB.keys(w, list)
	local Input = Ctl.Input
	if not Input then return end
	if Ui.touch then note(list, 0, L("Keys work with a keyboard. On a touch screen use the buttons on the screen.", "Клавиши нужны при игре с клавиатурой. На сенсорном экране жми кнопки прямо на нём.")) end
	note(list, 1, L("Press a key to change it, then press the new one. Esc cancels. Moving (WASD) stays as it is.", "Нажми на клавишу, потом на новую. Esc — отмена. Ходьба (WASD) не меняется."))
	local cols = if w.compact then 1 else 2
	local n = 1
	local function label(id: string): string
		local out = {}
		for _, k in Input.keys(id) do table.insert(out, Input.nice(k)) end
		return if #out > 0 then table.concat(out, ", ") else "—"
	end
	local admin = State.boot and State.boot.admin
	for _, g in GROUPS do
		n += 1
		Comp.head(list, L(g[2], g[3]), { o = n, x = "l" })
		n += 1
		local grid = Ui.frame(list, { s = U(1, 0, 0, 0), auto = "y", list = "x", wrap = true, gap = 6, o = n })
		local i = 0
		for _, a in Input.ACTIONS do
			if a.group ~= g[1] or a.id == "admin" and not admin then continue end
			i += 1
			local cell = Comp.card(grid, { s = U(1 / cols, -4, 0, 38), o = i })
			Ui.text(cell, Loc.t(a.name), { size = 14, s = U(1, -150, 1, 0), p = U(0, 10, 0, 0), trunc = true })
			local waiting = w.wait == a.id
			local b = Comp.button(cell, if waiting then L("Press a key…", "Нажми клавишу…") else label(a.id), { kind = if waiting then "gold" else "slate", s = U(0, 132, 0, 30), a = "r", p = U(1, -4, 0.5, 0), size = 13 }, function()
				if w.cancel then w.cancel() end
				w.wait = a.id
				w.draw()
				w.cancel = Input.capture(function(name)
					w.cancel, w.wait = nil, nil
					if name then
						local ok, from = Input.bind(a.id, name)
						if not ok then Ctl.Toast.show(L("This key cannot be used.", "Эту клавишу занять нельзя."), { color = "warn" })
						elseif from then
							for _, x in Input.ACTIONS do
								if x.id == from then Ctl.Toast.show(L("The key was taken from: ", "Клавиша забрана у действия: ") .. Loc.t(x.name), { color = "warn" }) end
							end
						end
					end
					if w.shown then w.draw() end
				end)
			end)
			b.Name = "bind_" .. a.id
		end
	end
	n += 1
	local foot = Ui.frame(list, { s = U(1, 0, 0, 40), o = n })
	local b = Comp.button(foot, L("Default keys", "Вернуть обычные клавиши"), { icon = "undo", a = "c" }, function()
		Input.reset()
		w.draw()
	end)
	b.Name = "keysReset"
end

local function changeHero(w)
	Comp.confirm(L("Change hero?", "Сменить героя?"), L("You will return to the hero list. Everything is saved.", "Вернёшься к списку героев. Всё сохранится."), { yes = L("To the list", "К героям") }, function()
		task.spawn(function()
			local F = Ctl.Flow
			local ok = if F and F.menu then F.menu() else State.menu()
			if ok ~= false then Ctl.Win.close("settings") end
		end)
	end)
end
local function resetAll(w)
	Comp.confirm(L("Reset settings?", "Сбросить настройки?"), L("Sound, graphics, interface and keys become as they were. Language stays.", "Звук, графика, интерфейс и клавиши станут как были. Язык останется."), { kind = "red", yes = L("Reset", "Сбросить") }, function()
		task.spawn(function()
			local keys = {}
			for k in State.acc.settings do if k ~= "lang" and k ~= "tut" and k ~= "keys" then table.insert(keys, k) end end
			if State.acc.settings.keys and Ctl.Input then Ctl.Input.reset() end
			-- сервер принимает не больше нескольких настроек в секунду
			for _, k in keys do
				State.setSetting(k, nil)
				task.wait(0.2)
			end
			if Ctl.Audio and Ctl.Audio.volumes then Ctl.Audio.volumes() end
			Ctl.Toast.show(L("Settings are back to the usual ones.", "Настройки снова обычные."), { icon = "check", color = "good" })
			if w.shown then w.draw() end
		end)
	end)
end

function TAB.hero(w, list)
	Comp.head(list, L("Promo code", "Промокод"), { o = 1, x = "l" })
	local card = Comp.card(list, { s = U(1, 0, 0, 0), auto = "y", o = 2, pad = 10, list = "y", gap = 8 })
	local row = Ui.frame(card, { s = U(1, 0, 0, 36), o = 1 })
	local box, b
	local function use()
		local code = box.get()
		if code == "" or w.busy then return end
		w.busy = true
		Comp.enable(b, false)
		task.spawn(function()
			local ok, got = Ctl.ask("Code.use", code)
			w.busy = nil
			if ok then
				w.got = got
				if Ctl.Audio then Ctl.Audio.ui("achieve") end
			end
			if w.shown then w.draw() end
		end)
	end
	box = Comp.input(row, { s = U(1, -150, 1, 0), hint = L("Enter the code", "Введи код"), max = 30 }, function(_, enter) if enter then use() end end)
	box.frame = box.frame or row
	b = Comp.button(row, L("Redeem", "Получить"), { kind = "gold", icon = "gift", s = U(0, 140, 1, 0), a = "tr", p = U(1, 0, 0, 0) }, use)
	b.Name = "useCode"
	w.code = box
	if w.got then
		Ui.text(card, L("Received:", "Получено:"), { size = 13, color = "good", s = U(1, 0, 0, 16), o = 2 })
		Journal.chips(card, w.got, { o = 3 })
	end
	Comp.head(list, L("Hero", "Герой"), { o = 3, x = "l" })
	local function act(order, name, about, label, icon, kind, id, fn)
		local r = line(w, list, order, name, about, 180)
		local x = Comp.button(r, label, { icon = icon, kind = kind, s = U(1, 0, 0, 34), a = "r", p = U(1, 0, 0.5, 0) }, fn)
		x.Name = id
	end
	act(4, L("Stuck?", "Застрял?"), L("Moves you to the nearest free spot: a waystone in the world. Not in a fight.", "Перенесёт на свободное место: в мире — к путевому камню. Только вне боя."), L("Get me out", "Выбраться"), "move", "slate", "unstuck", function()
		Ctl.Net.send("Unstuck")
		Ctl.Win.close("settings")
	end)
	act(5, L("Another hero", "Другой герой"), L("Back to the list of your heroes.", "Вернуться к списку своих героев."), L("Change hero", "Сменить героя"), "person", "slate", "changeHero", function() changeHero(w) end)
	act(6, L("Reset settings", "Сброс настроек"), L("Return everything as it was at the start.", "Вернуть всё, как было в начале."), L("Reset", "Сбросить"), "undo", "red", "resetAll", function() resetAll(w) end)
	if State.boot and State.boot.admin then -- в Studio клавишу F8 может перехватить сама программа, а на телефоне её нет
		act(7, L("Owner's panel", "Панель владельца"), L("Levels, items, dungeons and bosses for testing. Only you see this line.", "Уровни, вещи, подземелья и боссы для проверки. Эту строку видишь только ты."), L("Open", "Открыть"), "crown", "gold", "ownerPanel", function()
			Ctl.Win.open("admin")
		end)
	end
end

---------------------------------------------------------------- окно
function def.build(w)
	local tab = "game"
	local function draw()
		local at = if w.list and w.list.Parent and w.listTab == tab then w.list.CanvasPosition else V2(0, 0)
		Ui.clear(w.body)
		local list = Comp.scroll(w.body, { s = U(1, 0, 1, 0), gap = if w.compact then 5 else 7 })
		w.list, w.listTab = list, tab
		TAB[tab](w, list)
		list.CanvasPosition = at
	end
	w.draw = draw
	local compact = w.compact
	local function t(id, en, ru, icon) return { id, L(en, ru), if compact then nil else icon } end
	w:tabs({ t("game", "Game", "Игра", "play"), t("sound", "Sound", "Звук", "sound"), t("graphics", "Graphics", "Графика", "graphics"), t("ui", "Interface", "Интерфейс", "grid"), t("keys", "Controls", "Управление", "keyboard"), t("hero", "Hero", "Герой", "hero") }, function(id)
		if w.cancel then w.cancel() end
		w.cancel, w.wait, w.got = nil, nil, nil
		tab = id
		draw()
	end)
end
function def.close(w)
	if w.cancel then w.cancel() end
	w.cancel, w.wait = nil, nil
end

return def
