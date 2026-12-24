--!nonstrict
--[[ Спутники: коллекция на аккаунт, активный один. acc.pets[id] = { lvl, xp }, acc.pet = id. Сам спутник рисуется у клиентов по атрибуту Pet. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Pet = {}
local floor, min = math.floor, math.min
local EGG_W = { 40, 32, 20, 8, 2 }
Pet.EGG_LVL = 8

local function owned(P): number
	local n = 0
	for _ in P.data.acc.pets do n += 1 end
	return n
end
function Pet.unlock(h, id: string)
	local P = h.P
	if not Data.pets[id] or P.data.acc.pets[id] then return false end
	P:set("acc/pets/" .. id, { lvl = 1, xp = 0 })
	Svc.Progress.max(h.player, "petsOwned", owned(P))
	Net.fire(h.player, "PetNew", id)
	if not P.data.acc.pet then Pet.set(h, id) end
	Svc.Session.news(h, "pet", { id = id })
	return true
end
function Pet.set(h, id: string?)
	if id and not h.P.data.acc.pets[id] then return false, "err_args" end
	h.P:set("acc/pet", id)
	Pet.show(h)
	Svc.Hero.rebuild(h)
	return true
end
function Pet.show(h)
	local id = h.P.data.acc.pet
	local p = id and h.P.data.acc.pets[id]
	h.player:SetAttribute("Pet", if p then id .. ":" .. p.lvl else nil)
end
--- Опыт активному (или указанному) спутнику.
function Pet.addXp(h, id: string, xp: number)
	local p = h.P.data.acc.pets[id]
	if not p or p.lvl >= Balance.PET_MAX or xp <= 0 then return end
	local v, lvl = p.xp + xp, p.lvl
	while lvl < Balance.PET_MAX and v >= Balance.petXp(lvl) do
		v -= Balance.petXp(lvl)
		lvl += 1
	end
	if lvl >= Balance.PET_MAX then v = 0 end
	p.xp = floor(v * 10) / 10
	if lvl > p.lvl then
		p.lvl = lvl
		h.P:touch("acc/pets/" .. id, p)
		Svc.Progress.max(h.player, "petMax", lvl)
		Net.fire(h.player, "PetUp", id, lvl)
		if id == h.P.data.acc.pet then
			Pet.show(h)
			Svc.Hero.rebuild(h)
		end
	else h.petDirty = id end
end
function Pet.gain(h, k: number)
	local id = h.P.data.acc.pet
	if id and k > 0 then Pet.addXp(h, id, k * (1 + h.lvl * 0.12)) end
end

---------------------------------------------------------------- яйца
--- Кого ещё можно вырастить из яйца.
local function eggPool(P)
	local pool = {}
	for _, p in Data.list.pets do if p.src == "egg" and not P.data.acc.pets[p.id] then table.insert(pool, { id = p.id, w = EGG_W[p.r] or 1 }) end end
	return pool
end
function Pet.eggCost(P): number
	local n = 0
	for id in P.data.acc.pets do if Data.pets[id] and Data.pets[id].src == "egg" then n += 1 end end
	return floor(900 * (n + 1) ^ 1.9)
end
--- Чем кормить и сколько опыта это даёт.
Pet.FOOD = { bread = 40, stew = 160, moonherb = 30, hide = 22, ichor = 45, frost_salt = 70, ember_ash = 90 }

function Pet.init()
	local function hero(player)
		local h = Svc.Hero.of[player]
		return if h and h.space then h else nil
	end
	Net.handle("Pet.set", { "string?" }, 3, function(player, id)
		local h = hero(player)
		if not h then return false, "err_loading" end
		return Pet.set(h, id)
	end)
	Net.handle("Pet.egg", {}, 2, function(player)
		local h = hero(player)
		if not h or not Svc.World.nearNpc(h, "pets") then return false, "err_far" end
		if h.char.lvl < Pet.EGG_LVL then return false, "err_level" end
		local pool = eggPool(h.P)
		if #pool == 0 then return false, "err_max" end
		local cost = Pet.eggCost(h.P)
		if h.char.gold < cost then return false, "err_gold" end
		h.P:set("char/gold", h.char.gold - cost)
		local id = Svc.Loot.rng:weighted(pool, "w").id
		Pet.unlock(h, id)
		return true, id
	end)
	Net.handle("Pet.feed", { "string", "string", "int" }, 6, function(player, id, food, n)
		local h = hero(player)
		if not h then return false, "err_loading" end
		local v, p = Pet.FOOD[food], h.P.data.acc.pets[id]
		if not v or not p or n < 1 or n > 1000 then return false, "err_args" end
		if p.lvl >= Balance.PET_MAX then return false, "err_max" end
		if not h.P:take(food, n) then return false, "err_mats" end
		Pet.addXp(h, id, v * n)
		h.P:touch("acc/pets/" .. id, p)
		return true
	end)
end
function Pet.start()
	Svc.Clock.every(2, function()
		for _, h in Svc.Hero.of do
			if h.petDirty then
				local p = h.P.data.acc.pets[h.petDirty]
				if p then h.P:touch(`acc/pets/{h.petDirty}/xp`, p.xp) end
				h.petDirty = nil
			end
		end
	end)
end
return Pet
