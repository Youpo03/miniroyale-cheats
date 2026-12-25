--!nonstrict
--[[ Вести: новый уровень и что он открыл, рост умений, резонансы, питомцы, бестиарий, достижения, события сервера.
Названия мест и регионов показывает Controllers/World, итоги подземелья — окно result. ]]
local TextChat = game:GetService("TextChatService")
local Ctl = require(script.Parent.Parent.Ctl)
local Theme = require(script.Parent.Theme)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Runs = require(S.Game.Runs)
local Text = require(S.Game.Text)
local Items = require(S.Game.Items)
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Feed: any = {}
local Toast = Ctl.Toast

--- Строка в общем чате (если чат включён); без разметки не останется даже при сбое.
local function chat(t: string)
	pcall(function()
		local ch = TextChat:FindFirstChild("TextChannels")
		local gen = ch and (ch:FindFirstChild("RBXSystem") or ch:FindFirstChild("RBXGeneral"))
		if gen then gen:DisplaySystemMessage(t) end
	end)
end
Feed.chat = chat

---------------------------------------------------------------- новый уровень
--- Что открывает этот уровень: подземелья, регионы, испытания, гнёзда.
function Feed.unlocks(lvl: number): { string }
	local out = {}
	for _, r in Data.list.regions do
		if r.lvl[1] == lvl and lvl > 1 then table.insert(out, L("New land: ", "Новые земли: ") .. Loc.t(r.name)) end
	end
	for _, d in Data.list.dungeons do
		if d.id == "abyss" then
			if d.lvl == lvl then table.insert(out, L("The Abyss is open", "Открыта Бездна")) end
		elseif d.id ~= "trial" and math.max(1, d.lvl - 2) == lvl and lvl > 1 then table.insert(out, L("Dungeon: ", "Подземелье: ") .. Loc.t(d.name)) end
	end
	local n = table.find(Runs.TRIALS, lvl)
	if n then table.insert(out, if n == 1 then L("Trial of the Hearth: choose an ascendancy", "Испытание Очага: выбор восхождения") else L("Next Trial of the Hearth", "Следующее Испытание Очага")) end
	return out
end
local function level(lvl: number)
	local sub = L("+3 attribute points  ·  +1 tree point", "+3 очка атрибутов  ·  +1 очко древа")
	local open = Feed.unlocks(lvl)
	if #open > 0 then sub ..= "\n" .. Theme.rich(table.concat(open, "  ·  "), "goldHi") end
	Toast.big(L("Level ", "Уровень ") .. lvl, sub, { icon = "upgrade", sound = "level", time = if #open > 0 then 4 else 2.6 })
end

---------------------------------------------------------------- достижения
local known: any = nil
local function reached(a): number
	local v = State.acc.stats[a.stat] or 0
	local n = 0
	for i, need in a.tiers do if v >= need then n = i end end
	return n
end
--- Сколько наград за достижения ждёт.
function Feed.claims(): number
	local n = 0
	if not State.acc then return 0 end
	for _, a in Data.list.achievements do n += math.max(0, reached(a) - (State.acc.ach[a.id] or 0)) end
	return n
end
local function achievements()
	if not State.acc then return end
	local fresh = known ~= nil
	known = known or {}
	for _, a in Data.list.achievements do
		local r = reached(a)
		if fresh and r > (known[a.id] or 0) then
			Toast.show(L("Achievement: ", "Достижение: ") .. Loc.t(a.name) .. (if #a.tiers > 1 then " " .. Text.ROMAN[r] else ""), { icon = a.icon, color = "goldHi", time = 4, sound = "achieve" })
		end
		known[a.id] = r
	end
end

---------------------------------------------------------------- вести сервера
local function rare(r: number?): string return (Data.Balance.RARITY[r or 5] or Data.Balance.RARITY[5]).color end
local function itemName(e): string
	-- вещь пришла без лишнего: только основа, редкость, уникальность
	local it = { n = e.n or 0, b = e.b, r = e.r, u = e.u, st = e.st, il = e.il or 1, up = e.up or 0, q = 0, s = {}, a = {}, im = false }
	local ok, name = pcall(Items.name, it)
	return Theme.rich("[" .. (if ok then name else "?") .. "]", rare(it.r))
end
local NEWS = {
	found = function(e) return { who = e.name, t = L(" found ", " находит ") .. itemName(e), icon = "diamond", color = rare(e.r) } end,
	plus = function(e) return { who = e.name, t = L(" upgraded ", " улучшает ") .. itemName(e) .. L(" to ", " до ") .. "+" .. e.up, icon = "upgrade", color = "ffb050" } end,
	pet = function(e) return Data.pets[e.id] and { who = e.name, t = L(" got a companion: ", " получает спутника: ") .. Loc.t(Data.pets[e.id].name), icon = "pets", color = "8ad0ff" } end,
	abyss = function(e) return { who = e.name, t = L(" passed depth ", " проходит глубину ") .. e.tier .. L(" of the Abyss", " Бездны"), icon = "abyss", color = "c080ff" } end,
	worldboss = function(e)
		local m = Data.monsters[e.mob]
		return m and { t = Loc.t(m.name) .. L(" has fallen. Heroes: ", " повержен. Герои: ") .. table.concat(e.names or {}, ", "), icon = "poi_boss", color = "ff8a5a" }
	end,
}
local function news(e)
	local f = NEWS[e.k]
	local x = f and f(e)
	if not x then return end
	local mine = e.uid == Ctl.uid
	local line = (if x.who then Theme.rich(x.who, "text") else "") .. x.t
	chat(line)
	-- свои находки уже показала лента добычи, чужое — только редкое и не посреди боя с боссом
	if mine and e.k == "found" or State.setting("news", true) == false then return end
	Toast.show(line, { icon = x.icon, color = x.color, time = 3.5, rich = true })
end

---------------------------------------------------------------- подписки
function Feed.init()
	local Net = Ctl.Net
	Ctl.ev("level", function(_, uid, lvl) if uid == Ctl.uid then level(lvl) end end)
	Net.on("SkillUp", function(id, lvl)
		local sk = Data.skills[id]
		if not sk then return end
		local slot = table.find({ 1, 4, 8, 12, 16 }, lvl)
		Toast.show(Loc.t(sk.name) .. ": " .. L("level ", "уровень ") .. lvl .. (if slot then L(". A new rune socket is open", ". Открыто новое гнездо для руны") else ""), { icon = sk.icon, color = if slot then "goldHi" else "b0c8ff", sound = "node", time = if slot then 4 else 2.4 })
	end)
	Net.on("Learned", function(ids)
		for _, id in ids do
			local sk = Data.skills[id]
			if sk and not sk.hid then Toast.show(L("New skill: ", "Новое умение: ") .. Loc.t(sk.name), { icon = sk.icon, color = "goldHi", time = 4, sound = "keynode" }) end
		end
	end)
	Net.on("Studied", function(id)
		local m = Data.monsters[id]
		if m then Toast.show(L("Studied: ", "Изучен: ") .. Loc.t(m.name) .. L(" (+5% damage to it)", " (+5% урона по нему)"), { icon = "bestiary", color = "good", time = 3.5, sound = "achieve" }) end
	end)
	Net.on("Resonance", function(ids)
		for _, id in ids do
			local r = Data.resonances[id]
			if r then Toast.big(L("Resonance: ", "Резонанс: ") .. Loc.t(r.name), if r.desc then Loc.t(r.desc) else table.concat(Text.mods(r.mods), "  ·  "), { icon = r.icon or "gem", color = r.color or "c0a0ff", sound = "gem_in", time = 3.5 }) end
		end
	end)
	Net.on("PetNew", function(id)
		local p = Data.pets[id]
		if p then Toast.big(L("New companion: ", "Новый спутник: ") .. Loc.t(p.name), L("Choose it in the Companions window", "Возьми его с собой в окне «Питомцы»"), { icon = "pets", color = "8ad0ff", sound = "achieve" }) end
	end)
	Net.on("PetUp", function(id, lvl)
		local p = Data.pets[id]
		if p then Toast.show(Loc.t(p.name) .. ": " .. L("level ", "уровень ") .. lvl, { icon = "pets", color = "8ad0ff", sound = "node" }) end
	end)
	Net.on("RiftDone", function(lvl) Toast.big(L("The rift is closed", "Разлом закрыт"), L("Level ", "Уровень ") .. lvl, { icon = "portal", color = "d080ff", sound = "quest_done" }) end)
	Net.on("GuildUp", function(lvl) Toast.big(L("Guild level ", "Уровень гильдии ") .. lvl, L("New bonuses are active", "Новые бонусы уже действуют"), { icon = "guild", color = "ffd070", sound = "guild" }) end)
	Net.on("News", news)
	State.on("acc/stats", achievements)
	State.playing:Connect(function(c)
		if c then achievements() else known = nil end
	end)
end
return Feed
