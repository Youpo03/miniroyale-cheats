--!nonstrict
--[[ Вход и выход, выбор героя, облик для других игроков, объявления, подарки за вход, промокоды, осмотр. ]]
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local Items = require(RS.Shared.Game.Items)
local Quests = require(RS.Shared.Game.Quests)
local Sheet = require(RS.Shared.Game.Sheet)
local WorldMap = require(RS.Shared.Game.WorldMap)
local Net = require(RS.Shared.Core.Net)
local Util = require(RS.Shared.Core.Util)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Session = {}
local why = {} -- игрок -> почему не загрузился профиль

---------------------------------------------------------------- тексты игроков
--- Проверяет чужой текст: без разметки, не длиннее n символов, прошёл фильтр Roblox. Возвращает true, текст или false.
function Session.filter(player, text: string, n: number): (boolean, string?)
	text = string.gsub(text, "[%c<>&\"\\{}]", "")
	text = string.gsub(string.gsub(text, "%s+", " "), "^ ", "")
	text = string.gsub(text, " $", "")
	local len = utf8.len(text)
	if not len or len > n then return false, nil end
	if text == "" then return true, "" end
	local ok, res = pcall(function() return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync() end)
	if not ok then return RunService:IsStudio(), text end
	if res ~= text then return false, nil end
	return true, text
end

---------------------------------------------------------------- облик и объявления
local SHOWN = { "main", "off", "helm", "chest", "gloves", "boots", "cloak", "belt", "amulet", "ring1", "ring2", "relic" }
--- Как герой выглядит: краткое описание вещей для всех клиентов.
function Session.lookOf(char, settings): string
	local out: any = { c = char.class }
	for _, slot in SHOWN do
		local it = char.equip[slot]
		if it and not (slot == "helm" and settings and settings.hideHelm) and not (slot == "cloak" and settings and settings.hideCloak) then
			out[slot] = Items.look(it)
		end
	end
	return HttpService:JSONEncode(out)
end
function Session.dress(h) h.player:SetAttribute("Look", Session.lookOf(h.char, h.P.data.acc.settings)) end
--- Строка в списке игроков и подписи над головой.
function Session.summary(h)
	local p, char = h.player, h.char
	local ls = p:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		local v = Instance.new("IntValue")
		v.Name = "Lvl"
		v.Parent = ls
		ls.Parent = p
	end
	ls.Lvl.Value = char.lvl
	p:SetAttribute("Level", char.lvl)
	p:SetAttribute("Class", char.class)
	p:SetAttribute("Asc", char.asc)
	p:SetAttribute("CharName", char.name)
	p:SetAttribute("Title", h.P.data.acc.title)
	Svc.Party.refresh(p)
end
--- Объявление на весь сервер о чём-то редком.
function Session.news(h, kind: string, data)
	local ev = table.clone(data or {})
	ev.k, ev.name, ev.uid = kind, h.player.DisplayName, h.player.UserId
	Net.fireAll("News", ev)
end
function Session.abyss(h, tier: number, time: number) Svc.Board.abyss(h.player.UserId, tier, time) end

---------------------------------------------------------------- герой
local function brief(c)
	return { name = c.name, class = c.class, lvl = c.lvl, asc = c.asc, played = c.played, power = Sheet.power(c), look = Session.lookOf(c), chapter = Quests.chapter(c), abyss = c.abyss.best }
end
local function briefs(P)
	local l = {}
	for k, c in P.data.chars do l[k] = brief(c) end
	return l
end
--- Новый герой: снаряжение класса, первые навыки.
function Session.newChar(P, name: string, class: string)
	local ch = Svc.Profile.newChar(name, class)
	local g = Data.classes[class].gear
	for slot, base in g do ch.equip[slot] = Items.make(Svc.Loot.rng, { base = base, il = 1, r = 1, id = Util.uid() }) end
	ch.gold = 60
	return ch
end
--- Ставит выбранного героя в мир.
function Session.play(player, slot: string): (boolean, any)
	local P = Svc.Profile.of(player)
	local char = P and P.data.chars[slot]
	if not char then return false, "err_args" end
	if Svc.Hero.of[player] then return false, "err_busy" end
	P.data.cur = slot
	P.patches = {}
	local h = Svc.Hero.create(player, P, char)
	Svc.Hero.learnNative(h)
	Svc.Hero.rebuild(h)
	h.hp, h.mp, h.barrier = h.maxHp, h.maxMp, h.maxBarrier
	Session.summary(h)
	Session.dress(h)
	Svc.Pet.show(h)
	Svc.Quest.daily(h)
	local fresh = next(char.quests.active) == nil and next(char.quests.done) == nil
	if fresh then
		local q = Quests.current(char)
		if q then Svc.Quest.give(h, q.id) end
	end
	P.live, P.ready = true, true
	P.patches = {}
	local at = if Data.places[char.at] and char.world.waypoints[char.at] then char.at else "hearth"
	task.spawn(function()
		local x, z = Svc.World.arrive(at)
		h.yaw = 0
		local ok = false
		for _ = 1, 5 do
			if h.gone or not player.Parent then return end
			if Svc.Hero.body(h, x, z, Svc.Space.world) then ok = true break end
			task.wait(1)
		end
		if not ok then warn("[Session] тело не создано: " .. player.Name) return end
		h.calm = Svc.Clock.now + 6
		Net.fire(player, "Spawned")
		local back = Svc.Dungeon.lastOf(player)
		if back then Net.fire(player, "DgBack", { id = back.def.id, diff = back.diff, tier = back.tier }) end
	end)
	task.spawn(Svc.Guild.enter, player)
	return true, { char = char, slot = slot }
end
--- Записывает в профиль то, что живёт только в герое (место, эффекты, время в игре).
function Session.sync(player)
	local h = Svc.Hero.of[player]
	if not h then return end
	Svc.Hero.store(h)
	local add = math.floor(h.played or 0)
	if add > 0 then
		h.played -= add
		h.char.played += add
		h.P.data.acc.played += add
	end
	if h.space and h.space.kind == "world" then h.char.at = (Svc.World.nearestWp(h)) end
end
--- Герой уходит из мира (выход или смена героя).
function Session.leave(player)
	Svc.Trade.left(player)
	local h = Svc.Hero.of[player]
	if h then
		Session.sync(player)
		if h.space then Svc.Loot.clear(h) end
	end
	Svc.Dungeon.left(player)
	Svc.Party.leave(player)
	Svc.Guild.left(player)
	Svc.Hero.remove(player)
end

---------------------------------------------------------------- подарки
function Session.gift(h, r)
	local got = {}
	if r.gold then
		local g = math.floor(Balance.gold(h.char.lvl) * r.gold)
		Svc.Loot.gold(h, g)
		table.insert(got, { "gold", g })
	end
	for id, n in r.bag or {} do
		Svc.Loot.giveStack(h, id, n)
		table.insert(got, { "stack", id, n })
	end
	for _ = 1, r.gems or 0 do
		local id = Svc.Loot.rollGem(h.char.lvl, 1)
		Svc.Loot.giveStack(h, id, 1)
		table.insert(got, { "stack", id, 1 })
	end
	return got
end
local function today(): number return os.time() // 86400 end

---------------------------------------------------------------- вход
-- пока героя нет, игрок видит город за заставкой: вокруг этой точки ему и присылается мир
local focus: BasePart? = nil
local function watch(player)
	if not focus then
		local home = Data.places.hearth
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency, p.Size = "TitleFocus", true, 1, Vector3.one
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Position = Vector3.new(home.x, WorldMap.height(home.x, home.z) + 15, home.z)
		p.Parent = workspace
		focus = p
	end
	player.ReplicationFocus = focus
end
local function joined(player)
	watch(player)
	local P, reason = Svc.Profile.open(player)
	if not P then
		if player.Parent then
			why[player] = reason
			player:Kick("Could not load your save. Nothing is lost, please rejoin in a minute.\nНе удалось загрузить сохранение. Ничего не пропало, зайди снова через минуту.")
		end
		return
	end
	player:SetAttribute("Loaded", true)
end
function Session.init()
	Net.handle("Boot", {}, 1, function(player)
		local t = os.clock()
		while not Svc.Profile.of(player) and player.Parent and os.clock() - t < 45 do task.wait(0.1) end
		local P = Svc.Profile.of(player)
		if not P then return false, "err_save" end
		return true, {
			acc = P.data.acc, chars = briefs(P), cur = P.data.cur, playing = Svc.Hero.of[player] ~= nil, events = Svc.World.events, online = Svc.Profile.online, version = Config.VERSION, admin = Svc.Admin.is(player),
			login = if P.data.acc.login.day < today() then P.data.acc.login.n % #Balance.LOGIN + 1 else nil,
		}
	end)
	Net.handle("Char.create", { "string", "string" }, 1, function(player, name, class)
		local P = Svc.Profile.of(player)
		if not P then return false, "err_loading" end
		if not Data.classes[class] then return false, "err_args" end
		local ok, nm = Session.filter(player, name, 16)
		if not ok or not nm or (utf8.len(nm) or 0) < 2 then return false, "err_name" end
		local slot
		for i = 1, P.data.acc.charSlots do if not P.data.chars[tostring(i)] then slot = tostring(i) break end end
		if not slot then return false, "err_full" end
		P.data.chars[slot] = Session.newChar(P, nm, class)
		return true, { slot = slot, chars = briefs(P) }
	end)
	Net.handle("Char.play", { "string" }, 1, function(player, slot) return Session.play(player, slot) end)
	Net.handle("Char.delete", { "string", "string" }, 0.5, function(player, slot, name)
		local P = Svc.Profile.of(player)
		local c = P and P.data.chars[slot]
		if not c or Svc.Hero.of[player] then return false, "err_args" end
		if c.name ~= name then return false, "err_name" end
		P.data.chars[slot] = nil
		if P.data.cur == slot then P.data.cur = nil end
		return true, { chars = briefs(P) }
	end)
	--- Вернуться к выбору героя.
	Net.handle("Char.menu", {}, 0.5, function(player)
		local h = Svc.Hero.of[player]
		if not h then return false, "err_args" end
		if Svc.Hero.fighting(h) then return false, "err_combat" end
		Session.leave(player)
		local P = Svc.Profile.of(player)
		P.live = false
		if player.Character then player.Character:Destroy() end
		player.Character = nil
		watch(player)
		for _, a in { "Look", "Region", "Space", "Dungeon", "HP", "Dead", "Pet", "GuildTag" } do player:SetAttribute(a, nil) end
		task.spawn(Svc.Profile.save, player)
		return true, { chars = briefs(P), cur = P.data.cur, acc = P.data.acc }
	end)
	Net.handle("Login.claim", {}, 1, function(player)
		local h = Svc.Hero.of[player]
		if not h then return false, "err_loading" end
		local l = h.P.data.acc.login
		if l.day >= today() then return false, "err_taken" end
		local i = l.n % #Balance.LOGIN + 1
		h.P:set("acc/login", { day = today(), n = l.n + 1 })
		Svc.Progress.add(player, "days", 1)
		return true, { i = i, got = Session.gift(h, Balance.LOGIN[i]) }
	end)
	Net.handle("Code.use", { "string" }, 0.5, function(player, code)
		local h = Svc.Hero.of[player]
		if not h then return false, "err_loading" end
		code = string.upper((string.gsub(string.sub(code, 1, 30), "%s", "")))
		local c = Config.CODES[code]
		if not c or c.till and os.time() > c.till then return false, "err_code" end
		if h.P.data.acc.codes[code] then return false, "err_taken" end
		h.P:set("acc/codes/" .. code, true)
		local got = {}
		if c.gold then
			h.P:set("char/gold", h.char.gold + c.gold)
			table.insert(got, { "gold", c.gold })
		end
		for id, n in c.bag or {} do
			Svc.Loot.giveStack(h, id, n)
			table.insert(got, { "stack", id, n })
		end
		return true, got
	end)
	--- Осмотреть другого игрока.
	Net.handle("Inspect", { "int" }, 2, function(_player, uid)
		local t = Players:GetPlayerByUserId(uid)
		local o = t and Svc.Hero.of[t]
		if not o then return false, "err_player" end
		local d = Svc.Guild.docOf(t)
		local c, s = o.char, o.sheet
		return true, {
			uid = uid, name = t.DisplayName, char = c.name, class = c.class, asc = c.asc, lvl = c.lvl, power = Sheet.power(c), equip = c.equip, title = o.P.data.acc.title, abyss = c.abyss.best,
			guild = d and { name = d.name, tag = d.tag, icon = d.icon, color = d.color, lvl = d.lvl } or nil, points = Svc.Progress.points(o.P), played = c.played, busy = Svc.Trade.busy(t),
			sheet = { str = s.str, dex = s.dex, int = s.int, vit = s.vit, life = s.life, mana = s.mana, barrier = s.barrier, armour = s.armour, evasion = s.evasion, block = s.block, res = s.res },
		}
	end)
end
function Session.start()
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(player)
		Session.leave(player)
		Svc.Profile.close(player)
		why[player] = nil
	end)
	for _, p in Players:GetPlayers() do if not Svc.Profile.of(p) then task.spawn(joined, p) end end
	-- отошедшие от клавиатуры не нужны монстрам
	Svc.Clock.every(5, function()
		local now = Svc.Clock.now
		for _, h in Svc.Hero.of do
			if h.space then h.afk = now - math.max(h.moveT or 0, h.castT or 0, h.hitT or 0, h.bornT or 0) > 300 end
		end
	end)
end
return Session
