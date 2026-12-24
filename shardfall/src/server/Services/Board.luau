--!nonstrict
-- Таблицы лидеров: уровень, сила снаряжения, глубина Бездны (упорядоченные хранилища Roblox).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Net = require(RS.Shared.Core.Net)
local Sheet = require(RS.Shared.Game.Sheet)
local Svc = require(script.Parent.Parent.Svc)

local Board = {}
local KINDS = { level = true, power = true, abyss = true }
local stores = {}
local cache = {} -- вид -> { t, list }
local names = {}

local function store(kind: string)
	if not Svc.Profile.online or not Svc.Profile.getStore() then return nil end
	if not stores[kind] then
		local ok, s = pcall(function() return DataStoreService:GetOrderedDataStore(`{Config.STORE}_top_{kind}`) end)
		stores[kind] = ok and s or nil
	end
	return stores[kind]
end
local function put(kind: string, userId: number, v: number)
	local s = store(kind)
	if not s then return end
	v = math.floor(v)
	pcall(function() s:UpdateAsync(tostring(userId), function(old) return if old and old >= v then nil else v end) end)
end
--- Рекорд Бездны: ярус важнее времени.
function Board.abyss(userId: number, tier: number, time: number) task.spawn(put, "abyss", userId, tier * 10000 + math.max(0, 9999 - time)) end
function Board.send(player)
	local h = Svc.Hero.of[player]
	if not h then return end
	put("level", player.UserId, h.char.lvl * 1000 + math.min(999, math.floor(h.char.xp / require(RS.Shared.Data).Balance.xpToNext(h.char.lvl) * 1000)))
	put("power", player.UserId, Sheet.power(h.char))
end
local function nameOf(id: number): string
	if names[id] then return names[id] end
	local p = Players:GetPlayerByUserId(id)
	if p then names[id] = p.DisplayName else
		local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(id) end)
		names[id] = ok and n or "?"
	end
	return names[id]
end
function Board.init()
	Net.handle("Board.get", { "string" }, 1, function(_player, kind)
		if not KINDS[kind] then return false, "err_args" end
		local c = cache[kind]
		if c and os.clock() - c.t < 120 then return true, c.list end
		local s = store(kind)
		if not s then return false, "err_service" end
		cache[kind] = { t = os.clock(), list = c and c.list or {} }
		local ok, pages = pcall(function() return s:GetSortedAsync(false, 50) end)
		if not ok then return false, "err_service" end
		local list = {}
		for i, e in pages:GetCurrentPage() do
			local id = tonumber(e.key)
			if id then list[i] = { id, nameOf(id), e.value } end
		end
		cache[kind].list = list
		return true, list
	end)
end
function Board.start()
	-- по одному игроку раз в 15 секунд, чтобы не тратить лимит запросов
	local i = 0
	Svc.Clock.every(15, function()
		local l = Players:GetPlayers()
		if #l == 0 then return end
		i = i % #l + 1
		task.spawn(Board.send, l[i])
	end)
end
return Board
