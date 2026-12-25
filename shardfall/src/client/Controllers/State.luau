--!nonstrict
--[[ Зеркало профиля: то, что сервер прислал при входе, и все дальнейшие правки.
State.acc — аккаунт, State.char — текущий герой (форматы — в server/Services/Profile и docs/ARCHITECTURE.md).
State.on("char/inv", fn) — вызвать fn(список путей), когда что-то внутри изменилось (не чаще раза в кадр). ]]
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data, Net, Loc = Ctl.Data, Ctl.Net, Ctl.Loc
local Items = require(S.Game.Items)
local Sheet = require(S.Game.Sheet)
local SkillCalc = require(S.Game.SkillCalc)
local Signal = require(S.Core.Signal)
local Util = require(S.Core.Util)

local State = {
	acc = nil, char = nil, slot = nil, -- slot — номер ячейки героя
	boot = nil, -- ответ Boot: список героев, события, день входа
	playing = Signal.new(), -- (char) герой вошёл в мир; (nil) вернулся к выбору героя
	guild = nil, party = nil, -- последние виды гильдии и отряда
}

---------------------------------------------------------------- подписки
local subs, queued = {}, false
local function flush()
	queued = false
	for _, s in table.clone(subs) do
		if s.dirty and not s.dead then
			local list = s.dirty
			s.dirty = nil
			Ctl.guard("State.on " .. s.path, s.fn, list)
		end
	end
end
local function mark(path: string)
	for _, s in subs do
		local a, b = s.path, path
		if #a > #b then a, b = b, a end
		-- совпадает начало пути целыми кусками
		if a == "" or a == b or string.sub(b, 1, #a) == a and string.sub(b, #a + 1, #a + 1) == "/" then
			s.dirty = s.dirty or {}
			table.insert(s.dirty, path)
			if not queued then
				queued = true
				task.defer(flush)
			end
		end
	end
end
State.touch = mark
--- Подписка на часть профиля. Возвращает функцию отписки. Особые пути: "guild", "party".
function State.on(path: string, fn): () -> ()
	local s = { path = path, fn = fn }
	table.insert(subs, s)
	return function()
		s.dead = true
		local i = table.find(subs, s)
		if i then table.remove(subs, i) end
	end
end

---------------------------------------------------------------- расчёты
local sheet, calcs, setN
local function stale() sheet, calcs, setN = nil, {}, nil end
stale()
-- от этих частей зависят характеристики
local AFFECT = { "char/equip", "char/attr", "char/passive", "char/jewels", "char/asc", "char/ascNodes", "char/lvl", "char/skills", "acc/pet", "acc/pets", "char" }
local function affects(path: string): boolean
	for _, a in AFFECT do if path == a or string.sub(path, 1, #a + 1) == a .. "/" and a ~= "char" then return true end end
	return false
end
--- Данные для расчёта листа героя; over — временные замены (сравнение предметов): {equip = {...}}.
function State.source(over)
	local char = State.char
	if over then
		char = table.clone(char)
		for k, v in over do char[k] = v end
	end
	local id = State.acc.pet
	local pet = id and State.acc.pets[id]
	return { char = char, guildLvl = State.guild and State.guild.lvl or 0, pet = pet and { id = id, lvl = pet.lvl } or nil }
end
--- Лист характеристик без временных эффектов (как на сервере).
function State.sheet(over)
	if over then return Sheet.compute(State.source(over)) end
	sheet = sheet or Sheet.compute(State.source())
	return sheet
end
--- Расчёт умения для текущего героя. lvl и runes можно подменить.
function State.calc(id: string, lvl: number?, sh)
	if not lvl and not sh and calcs[id] then return calcs[id] end
	local own = State.char.skills[id]
	local runes = {}
	if own and own.runes then
		for i = 1, SkillCalc.runeSlots(lvl or own.lvl) do
			local d, t = Items.parseRune(own.runes[tostring(i)] or "")
			if d then table.insert(runes, { d.id, t }) end
		end
	end
	local c = SkillCalc.get(sh or State.sheet(), Data.skills[id], lvl or own and own.lvl or 1, runes)
	if not lvl and not sh then calcs[id] = c end
	return c
end
--- Умение в ячейке панели: 0 — основная атака, 1–5, 6 — высшее.
function State.barSkill(slot: number): string?
	if not State.char then return nil end
	return if slot == 0 then SkillCalc.basicFor(State.sheet()) else State.char.bar[tostring(slot)]
end

---------------------------------------------------------------- доступ
function State.get(path: string)
	local root, rest = string.match(path, "^(%a+)/?(.*)$")
	local t = State[root]
	if rest == "" or t == nil then return t end
	return Util.get(t, rest)
end
--- Предмет по ссылке сервера: "inv/3", "equip/main", "stash/2/15", "jewel/<узел>".
function State.item(ref: string?)
	if not ref or not State.char then return nil end
	local p = string.split(ref, "/")
	if p[1] == "inv" then return State.char.inv[p[2]] end
	if p[1] == "equip" then return State.char.equip[p[2]] end
	if p[1] == "stash" then return State.acc.stash[p[2]] and State.acc.stash[p[2]][p[3]] end
	if p[1] == "jewel" then return State.char.jewels[p[2]] end
	return nil
end
function State.have(stack: string): number return State.acc and State.acc.bag[stack] or 0 end
function State.gold(): number return State.char and State.char.gold or 0 end
--- Свободная ячейка рюкзака или nil.
function State.freeInv(): string?
	for i = 1, Data.Balance.INV_SIZE do if not State.char.inv[tostring(i)] then return tostring(i) end end
	return nil
end
function State.setting(key: string, default)
	local v = State.acc and State.acc.settings[key]
	if v == nil then return default end
	return v
end
--- Меняет настройку сразу у себя и отправляет серверу.
function State.setSetting(key: string, value)
	if not State.acc then return end
	State.acc.settings[key] = value
	mark("acc/settings/" .. key)
	task.spawn(Net.call, "Set.set", key, value)
end
--- Части комплектов на герое: {["комплект"] = число}.
function State.sets()
	setN = setN or Sheet.setCounts(State.char.equip)
	return setN
end

---------------------------------------------------------------- сеть
function State.apply(list)
	for _, p in list do
		local path, value = p[1], p[2]
		local root, rest = string.match(path, "^(%a+)/(.+)$")
		if root and State[root] then
			Util.set(State[root], rest, value)
			if affects(path) then stale() end
			mark(path)
		end
	end
end
function State.init()
	Net.on("Patch", State.apply)
	Net.on("Guild", function(v)
		State.guild = v
		stale()
		mark("guild")
	end)
	Net.on("Party", function(v)
		State.party = v
		mark("party")
	end)
	State.on("acc/settings/lang", function() Loc.set(State.setting("lang", Loc.lang)) end)
end
--- Первый запрос: аккаунт и список героев.
function State.load()
	for try = 1, 20 do
		local ok, r = Net.call("Boot")
		if ok then
			State.boot, State.acc = r, r.acc
			Loc.set(r.acc.settings.lang or Loc.fromLocaleId(Ctl.player.LocaleId))
			mark("acc")
			return r
		end
		task.wait(math.min(3, try * 0.5))
	end
	return nil
end
--- Вход в мир выбранным героем.
function State.play(slot: string): (boolean, string?)
	local ok, r = Ctl.ask("Char.play", slot)
	if not ok then return false, r end
	State.char, State.slot = r.char, r.slot
	stale()
	mark("char")
	State.playing:Fire(State.char)
	return true
end
--- Возврат к выбору героя.
function State.menu(): (boolean, string?)
	local ok, r = Ctl.ask("Char.menu")
	if not ok then return false, r end
	State.boot.chars, State.boot.cur = r.chars, r.cur
	if r.acc then State.acc = r.acc end
	State.char, State.slot, State.party = nil, nil, nil
	State.playing:Fire(nil)
	return true
end
return State
