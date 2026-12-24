--!nonstrict
--[[ Отряды до 4 человек. Общий опыт и задания, вход в подземелье вместе, метки на карте. Живёт только на этом сервере. ]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Net = require(RS.Shared.Core.Net)
local Util = require(RS.Shared.Core.Util)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Party = { of = {}, all = {} }
local nextId = 0
local invites = {} -- игрок -> { [отряд] = время }

local function member(p)
	local h = Svc.Hero.of[p]
	return { p.UserId, p.DisplayName, h and h.char.name or "", h and h.char.class or "warrior", h and h.char.lvl or 1 }
end
function Party.view(pt)
	local l = {}
	for _, p in pt.list do table.insert(l, member(p)) end
	return { id = pt.id, leader = pt.leader.UserId, open = pt.open, note = pt.note, members = l }
end
function Party.push(pt)
	local v = Party.view(pt)
	for _, p in pt.list do Net.fire(p, "Party", v) end
end
function Party.create(player)
	nextId += 1
	local pt = { id = nextId, leader = player, list = { player }, open = false }
	Party.of[player] = pt
	Party.all[pt.id] = pt
	return pt
end
local function setAttr(p, pt) p:SetAttribute("Party", pt and pt.id or nil) end
function Party.add(pt, player): boolean
	if #pt.list >= Balance.PARTY_MAX or Party.of[player] then return false end
	table.insert(pt.list, player)
	Party.of[player] = pt
	for _, p in pt.list do setAttr(p, pt) end
	invites[player] = nil
	Party.push(pt)
	return true
end
function Party.leave(player)
	local pt = Party.of[player]
	if not pt then return end
	Party.of[player] = nil
	setAttr(player, nil)
	local i = table.find(pt.list, player)
	if i then table.remove(pt.list, i) end
	if player.Parent then Net.fire(player, "Party", nil) end
	if #pt.list <= 1 and not (pt.open and #pt.list == 1) then
		for _, p in pt.list do
			Party.of[p] = nil
			setAttr(p, nil)
			Net.fire(p, "Party", nil)
		end
		Party.all[pt.id] = nil
		pt.list = {}
		return
	end
	if pt.leader == player then pt.leader = pt.list[1] end
	Party.push(pt)
end
--- Герои отряда рядом (включая самого): в том же пространстве, не дальше radius.
function Party.allies(h, radius: number?)
	local pt = Party.of[h.player]
	if not pt then return { h } end
	local out = {}
	for _, p in pt.list do
		local a = Svc.Hero.of[p]
		if a and a.space and a.space == h.space and (a == h or not radius or (a.x - h.x) ^ 2 + (a.z - h.z) ^ 2 <= radius * radius) then table.insert(out, a) end
	end
	return out
end
function Party.members(player) return if Party.of[player] then Party.of[player].list else { player } end
function Party.refresh(player) if Party.of[player] then Party.push(Party.of[player]) end end

--- Находит игрока по id или началу имени.
function Party.find(who)
	if type(who) == "number" then return Players:GetPlayerByUserId(who) end
	local s = Util.lower(who)
	if #s < 2 then return nil end
	for _, p in Players:GetPlayers() do if Util.lower(p.Name) == s or Util.lower(p.DisplayName) == s then return p end end
	for _, p in Players:GetPlayers() do if string.sub(Util.lower(p.Name), 1, #s) == s or string.sub(Util.lower(p.DisplayName), 1, #s) == s then return p end end
	return nil
end

function Party.init()
	local function ready(p) return Svc.Hero.of[p] ~= nil and Svc.Hero.of[p].space ~= nil end
	Net.handle("Party.invite", { "any" }, 2, function(player, who)
		if type(who) ~= "number" and type(who) ~= "string" then return false, "err_args" end
		local t = Party.find(who)
		if not t or t == player or not ready(t) then return false, "err_player" end
		if Party.of[t] then return false, "err_in_party" end
		local pt = Party.of[player] or Party.create(player)
		if pt.leader ~= player then return false, "err_leader" end
		if #pt.list >= Balance.PARTY_MAX then return false, "err_party_full" end
		invites[t] = invites[t] or {}
		invites[t][pt.id] = Svc.Clock.now + 60
		Net.fire(t, "PartyInvite", { id = pt.id, from = player.DisplayName, uid = player.UserId, n = #pt.list })
		Party.push(pt)
		return true
	end)
	Net.handle("Party.join", { "int" }, 3, function(player, id)
		local pt = Party.all[id]
		local inv = invites[player] and invites[player][id]
		if not pt or not (pt.open or inv and inv > Svc.Clock.now) then return false, "err_player" end
		if Party.of[player] == pt then return true end
		if #pt.list >= Balance.PARTY_MAX then return false, "err_party_full" end
		if Party.of[player] then
			if #Party.of[player].list > 1 then return false, "err_in_party" end
			Party.leave(player)
		end
		Party.add(pt, player)
		return true
	end)
	Net.handle("Party.leave", {}, 2, function(player)
		Party.leave(player)
		return true
	end)
	Net.handle("Party.kick", { "int" }, 2, function(player, uid)
		local pt = Party.of[player]
		local t = Players:GetPlayerByUserId(uid)
		if not pt or pt.leader ~= player then return false, "err_leader" end
		if not t or t == player or Party.of[t] ~= pt then return false, "err_player" end
		Party.leave(t)
		return true
	end)
	Net.handle("Party.lead", { "int" }, 2, function(player, uid)
		local pt = Party.of[player]
		local t = Players:GetPlayerByUserId(uid)
		if not pt or pt.leader ~= player then return false, "err_leader" end
		if not t or Party.of[t] ~= pt then return false, "err_player" end
		pt.leader = t
		Party.push(pt)
		return true
	end)
	--- Открытый отряд виден в поиске, вступить можно без приглашения. note — цель (подземелье или место).
	Net.handle("Party.open", { "boolean", "string?" }, 2, function(player, on, note)
		local pt = Party.of[player]
		if not on and not pt then return true end
		pt = pt or Party.create(player)
		if pt.leader ~= player then return false, "err_leader" end
		pt.open = on
		pt.note = if note and (Data.dungeons[note] or Data.regions[note] or note == "world") then note else nil
		setAttr(player, pt)
		if not on and #pt.list == 1 then Party.leave(player) else Party.push(pt) end
		return true
	end)
	Net.handle("Party.list", {}, 2, function()
		local out = {}
		for _, pt in Party.all do if pt.open and #pt.list < Balance.PARTY_MAX then table.insert(out, Party.view(pt)) end end
		return true, out
	end)
end
function Party.start()
	-- где сейчас товарищи: для карты
	Svc.Clock.every(1, function()
		for _, pt in Party.all do
			if #pt.list > 1 then
				local l = {}
				for _, p in pt.list do
					local h = Svc.Hero.of[p]
					if h and h.space then table.insert(l, { p.UserId, math.floor(h.x), math.floor(h.z), h.space.id }) end
				end
				for _, p in pt.list do Net.fire(p, "PartyPos", l) end
			end
		end
	end)
end
return Party
