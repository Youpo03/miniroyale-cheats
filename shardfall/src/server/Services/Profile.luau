--!nonstrict
--[[ Сохранения. Один ключ на игрока: { v, acc = общее на аккаунт, chars = { ["1"] = герой, … }, cur = "1" }.
Замок сеанса не даёт двум серверам писать один профиль (защита от дублирования вещей).
P:set("char/gold", 10) меняет данные и отправляет клиенту заплатку; пути начинаются с acc/ или char/. ]]
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Util = require(RS.Shared.Core.Util)
local Net = require(RS.Shared.Core.Net)
local Data = require(RS.Shared.Data)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Profile = { list = {}, VERSION = 1, online = true }
local LOCK_LIFE = 300 -- замок старше считается брошенным
local SAVE_EVERY = 90
local P = {}
P.__index = P

---------------------------------------------------------------- образцы
local ACC = {
	bag = {}, stash = { ["1"] = {}, ["2"] = {}, ["3"] = {} }, stashTabs = 3, stashNames = {},
	pets = {}, bestiary = {}, stats = {}, ach = {}, titles = {}, settings = {}, lost = {}, known = { res = {} }, charSlots = Balance.CHAR_SLOTS,
	login = { day = 0, n = 0 }, codes = {}, created = 0, played = 0,
}
local CHAR = {
	name = "", class = "warrior", lvl = 1, xp = 0, gold = 0,
	attr = { str = 5, dex = 5, int = 5, vit = 5 }, attrPts = 0,
	passive = {}, passivePts = 0, refund = 0, jewels = {}, ascPts = 0, ascNodes = {}, ascDone = 0,
	skills = {}, bar = {}, flasks = { ["1"] = { id = "life", ch = 3 }, ["2"] = { id = "mana", ch = 3 } }, flaskLvl = { life = 1, mana = 1 },
	inv = {}, equip = {}, buffs = {},
	quests = { active = {}, done = {} },
	world = { waypoints = { hearth = true }, places = { hearth = true }, secrets = {}, taken = {} },
	dungeons = {}, abyss = { best = 0 }, shops = {}, at = "hearth", played = 0, deaths = 0,
}
Profile.ACC, Profile.CHAR = ACC, CHAR

-- изменения формата: [версия] = function(data) — вызываются по порядку для старых сохранений
local MIGRATE = {}

local function fresh()
	return { v = Profile.VERSION, acc = Util.copy(ACC), chars = {}, cur = nil }
end
local function upgrade(d)
	for v = (d.v or 1) + 1, Profile.VERSION do if MIGRATE[v] then MIGRATE[v](d) end end
	d.v = Profile.VERSION
	Util.reconcile(d, { acc = ACC, chars = {} })
	for _, c in d.chars do Util.reconcile(c, CHAR) end
	return d
end

---------------------------------------------------------------- хранилище
local store
local function getStore()
	if store ~= nil then return store end
	local ok, s = pcall(function() return DataStoreService:GetDataStore(Config.STORE) end)
	if ok then
		-- в Studio без доступа к API первый же запрос вернёт ошибку: играем без сохранений
		local ok2, err = pcall(function() s:GetAsync("probe") end)
		if ok2 or not RunService:IsStudio() then
			store = s
			return store
		end
		warn("[Profile] Сохранения выключены: " .. tostring(err))
	end
	store = false
	Profile.online = false
	return store
end
Profile.getStore = getStore
local JOB = if game.JobId ~= "" then game.JobId else "studio"

local function keyOf(userId: number): string return "p_" .. userId end

--- Загружает профиль и ставит замок. Возвращает таблицу или nil, причину.
local function load(player)
	local s = getStore()
	if not s then return fresh() end
	local key = keyOf(player.UserId)
	for try = 1, 14 do
		if player.Parent == nil then return nil, "left" end
		local busy = false
		local ok, res = pcall(function()
			return s:UpdateAsync(key, function(old)
				busy = false
				local now = os.time()
				old = old or fresh()
				local lock = old.lock
				if lock and lock.job ~= JOB and now - lock.t < LOCK_LIFE then
					busy = true
					return nil -- не трогаем чужой сеанс
				end
				old.lock = { job = JOB, t = now }
				return old
			end)
		end)
		if ok and not busy and res then return upgrade(res) end
		if not ok then warn("[Profile] загрузка: " .. tostring(res)) end
		task.wait(if busy then 4 else math.min(2 ^ try, 12))
	end
	return nil, "lock"
end

local function save(p, release: boolean?): boolean
	local s = getStore()
	if not s then return false end
	local d = p.data
	for try = 1, 5 do
		local lost = false
		local ok, err = pcall(function()
			s:UpdateAsync(keyOf(p.userId), function(old)
				lost = false
				if old and old.lock and old.lock.job ~= JOB then
					lost = true -- сеанс уже принадлежит другому серверу: не перезаписываем
					return nil
				end
				d.lock = if release then nil else { job = JOB, t = os.time() }
				return d
			end, { p.userId })
		end)
		if ok then
			if lost then
				warn("[Profile] замок потерян: " .. p.userId)
				p.lost = true
				if p.player.Parent then p.player:Kick("Session was opened on another server / Сеанс открыт на другом сервере") end
				return false
			end
			p.savedAt = os.clock()
			return true
		end
		warn(`[Profile] сохранение ({try}): {err}`)
		task.wait(math.min(2 ^ try, 10))
	end
	return false
end

---------------------------------------------------------------- доступ к данным
function P:char() return self.data.cur and self.data.chars[self.data.cur] end
local function resolve(self, path: string)
	local head = string.sub(path, 1, 5)
	if head == "char/" then return self.data.chars[self.data.cur], string.sub(path, 6) end
	if string.sub(path, 1, 4) == "acc/" then return self.data.acc, string.sub(path, 5) end
	error("Profile: путь должен начинаться с acc/ или char/: " .. path)
end
function P:get(path: string)
	local root, rest = resolve(self, path)
	return Util.get(root, rest)
end
function P:set(path: string, value)
	local root, rest = resolve(self, path)
	Util.set(root, rest, value)
	self:touch(path, value)
end
--- Сообщает клиенту, что ветка уже изменена на месте.
function P:touch(path: string, value)
	local n = #self.patches
	local last = self.patches[n]
	if last and last[1] == path then last[2] = value else self.patches[n + 1] = { path, value } end
	Profile.dirty[self] = true
end
function P:add(path: string, n: number): number
	local v = (self:get(path) or 0) + n
	self:set(path, v)
	return v
end
--- Стопки (материалы, самоцветы, руны).
function P:bag(id: string): number return self.data.acc.bag[id] or 0 end
function P:give(id: string, n: number)
	local v = math.min(999999, self:bag(id) + n)
	self:set("acc/bag/" .. id, if v > 0 then v else nil)
end
function P:take(id: string, n: number): boolean
	local h = self:bag(id)
	if h < n then return false end
	self:set("acc/bag/" .. id, if h - n > 0 then h - n else nil)
	return true
end
function P:has(costs): boolean
	for id, n in costs do if self:bag(id) < n then return false end end
	return true
end

Profile.dirty = {}
local function flush()
	if next(Profile.dirty) == nil then return end
	local d = Profile.dirty
	Profile.dirty = {}
	for p in d do
		if p.live and #p.patches > 0 then
			Net.fire(p.player, "Patch", p.patches)
			p.patches = {}
		end
	end
end
Profile.flush = flush

function Profile.of(player) return Profile.list[player] end
function Profile.save(player)
	local p = Profile.list[player]
	if p and not p.lost then
		Svc.Session.sync(player)
		save(p)
	end
end

--- Загружает профиль игрока; nil — не удалось (игрок будет отключён).
function Profile.open(player)
	local d, why = load(player)
	if not d then return nil, why end
	if d.acc.created == 0 then d.acc.created = os.time() end
	local p = setmetatable({ player = player, userId = player.UserId, data = d, patches = {}, live = false, savedAt = os.clock() }, P)
	Profile.list[player] = p
	return p
end
function Profile.close(player)
	local p = Profile.list[player]
	if not p then return end
	Profile.list[player] = nil
	Profile.dirty[p] = nil
	if not p.lost then
		Profile.closing = (Profile.closing or 0) + 1
		save(p, true)
		Profile.closing -= 1
	end
end

function Profile.newChar(name: string, class: string)
	local c = Data.classes[class]
	local ch = Util.copy(CHAR)
	ch.name, ch.class = name, class
	ch.attr = Util.copy(c.attr)
	ch.created = os.time()
	return ch
end

function Profile.start()
	Svc.Clock.every(0, flush)
	Svc.Clock.every(5, function()
		for _, p in Profile.list do
			if p.ready and not p.saving and os.clock() - p.savedAt > SAVE_EVERY then
				p.saving = true
				Svc.Session.sync(p.player)
				task.spawn(function()
					save(p)
					p.saving = false
				end)
				break -- по одному за раз, чтобы не упираться в лимиты
			end
		end
	end)
	game:BindToClose(function()
		for player in table.clone(Profile.list) do
			task.spawn(function()
				Svc.Session.leave(player)
				Profile.close(player)
			end)
		end
		local t = os.clock()
		while (next(Profile.list) or (Profile.closing or 0) > 0) and os.clock() - t < 25 do task.wait(0.2) end
	end)
end
return Profile
