--!nonstrict
--[[ Лавки. Ассортимент у каждого героя свой и воспроизводится по зерну (герой, лавка, период), поэтому в сохранении лежат только покупки:
char.shops[лавка] = { k = период, l = уровень героя на его начало, b = { ["g3"] = true } } ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Items = require(RS.Shared.Game.Items)
local Rng = require(RS.Shared.Core.Rng)
local Util = require(RS.Shared.Core.Util)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Shop = {}
local floor, max, min = math.floor, math.max, math.min
Shop.BUY = 4 -- во сколько раз покупка дороже продажи

--- Рядом ли житель, у которого эта лавка.
local function near(h, id: string): boolean
	for _, n in Data.list.npcs do if n.shop == id and Svc.Quest.near(h, n.id) then return true end end
	return false
end

local cache = setmetatable({}, { __mode = "k" }) -- герой -> { [лавка] = {ключ, товар} }
--- Товар лавки для героя: { gear, gems, runes, fixed, special, next, cur }
function Shop.stock(h, id: string)
	local d = Data.shops[id]
	local now = os.time()
	local k = if d.refresh > 0 then now // d.refresh else 0
	local st = h.char.shops[id]
	if not st or st.k ~= k then
		st = { k = k, l = h.char.lvl, b = {} }
		h.P:set("char/shops/" .. id, st)
	end
	local c = cache[h]
	if not c then
		c = {}
		cache[h] = c
	end
	local key = k .. "/" .. st.l
	if c[id] and c[id].key == key then return c[id], st end
	local rng = Rng.new(`shop{h.player.UserId}{h.char.created}{h.char.name}{id}{k}`)
	local lvl = st.l
	local mul = (d.mul or 1) * Shop.BUY
	local out: any = { key = key, gear = {}, gems = {}, runes = {}, fixed = {}, cur = d.cur, next = if d.refresh > 0 then (k + 1) * d.refresh else nil }
	local function price(v: number): number return max(1, floor(v * mul)) end
	if d.gear then
		local n, kinds, w = d.gear[1], d.gear[2], d.gear[3]
		for i = 1, n do
			local pool = {}
			for r, x in w do if x > 0 and (r < 4 or lvl >= 10) and (r < 5 or lvl >= 16) then table.insert(pool, { r = r, w = x }) end end
			local r = rng:weighted(pool, "w").r
			local it = Items.make(rng, { il = max(1, lvl + rng:int(-2, 1)), r = r, want = kinds[(i - 1) % #kinds + 1], class = if rng:chance(0.6) then h.char.class else nil, id = "shop" .. i })
			if it then out.gear[i] = { it, price(Items.value(it)) } end
		end
	end
	if d.special then
		local pool = {}
		for _, u in Data.list.uniques do
			local ul = u.lvl or Data.bases[u.base].lvl
			if u.from == "any" and u.r == 5 and ul <= lvl + 2 and ul >= lvl - 30 then table.insert(pool, u) end
		end
		if #pool > 0 then
			local it = Items.make(rng, { il = lvl, unique = rng:pick(pool).id, id = "shopS" })
			out.special = { it, price(Items.value(it) * 1.4) }
		end
	end
	for i = 1, d.gems or 0 do
		local g = rng:pick(Data.list.gems)
		local cut = math.clamp(1 + lvl // 13 - (if rng:chance(0.6) then 1 else 0) - (if rng:chance(0.4) then 1 else 0), 1, 6)
		local s = Items.gemId(g.id, cut)
		out.gems[i] = { s, price(Svc.Inv.stackValue(s)) }
	end
	for i = 1, d.runes or 0 do
		local r = rng:pick(Data.list.runes)
		local t = math.clamp(1 + lvl // 25 - (if rng:chance(0.65) then 1 else 0), 1, 4)
		local s = Items.runeId(r.id, t)
		out.runes[i] = { s, price(Svc.Inv.stackValue(s) * 1.5) }
	end
	for i, f in d.fixed or {} do
		if lvl >= (f[3] or 1) then
			local m = Data.materials[f[1]]
			out.fixed[tostring(i)] = { f[1], f[2] or m.price or max(1, floor(m.value * Shop.BUY)) }
		end
	end
	c[id] = out
	return out, st
end

local function pay(h, cur: string?, cost: number): (boolean, string?)
	if cur then
		if not h.P:take(cur, cost) then return false, "err_mats" end
		return true
	end
	if h.char.gold < cost then return false, "err_gold" end
	h.P:set("char/gold", h.char.gold - cost)
	return true
end

function Shop.buy(h, id: string, key: string, n: number)
	local d = Data.shops[id]
	if not d then return false, "err_item" end
	if not near(h, id) then return false, "err_far" end
	local s, st = Shop.stock(h, id)
	local kind, i = string.sub(key, 1, 1), tonumber(string.sub(key, 2))
	if kind == "f" then
		local f = i and s.fixed[tostring(i)]
		if not f or n < 1 or n > 100 then return false, "err_item" end
		local ok, err = pay(h, s.cur, f[2] * n)
		if not ok then return false, err end
		Svc.Loot.giveStack(h, f[1], n)
		return true, { stack = f[1], n = n }
	end
	if st.b[key] then return false, "err_item" end
	if kind == "g" or kind == "s" then
		local e = if kind == "s" then s.special else s.gear[i or 0]
		if not e then return false, "err_item" end
		if not Svc.Inv.free(h) then return false, "err_full" end
		local ok, err = pay(h, s.cur, e[2])
		if not ok then return false, err end
		local it = Util.copy(e[1])
		it.id = Util.uid()
		Svc.Loot.give(h, it)
		h.P:set(`char/shops/{id}/b/{key}`, true)
		return true, { item = it }
	elseif kind == "j" or kind == "r" then
		local e = (if kind == "j" then s.gems else s.runes)[i or 0]
		if not e then return false, "err_item" end
		local ok, err = pay(h, s.cur, e[2])
		if not ok then return false, err end
		Svc.Loot.giveStack(h, e[1], 1)
		h.P:set(`char/shops/{id}/b/{key}`, true)
		return true, { stack = e[1], n = 1 }
	end
	return false, "err_item"
end

--- Загадочная вещь Зафиры: платишь за вид, редкость — судьба.
Shop.GAMBLE = { "sword", "axe", "mace", "dagger", "wand", "greatsword", "greataxe", "hammer", "spear", "scythe", "staff", "bow", "shield", "tome", "quiver", "helm", "chest", "gloves", "boots", "belt", "cloak", "amulet", "ring", "relic" }
function Shop.gambleCost(lvl: number, kind: string): number
	return floor(Balance.itemValue(lvl) * (if kind == "relic" or kind == "amulet" then 14 elseif kind == "ring" then 11 else 8))
end
function Shop.gamble(h, kind: string)
	if not table.find(Shop.GAMBLE, kind) then return false, "err_item" end
	if not Svc.World.nearNpc(h, "market") then return false, "err_far" end
	if not Svc.Inv.free(h) then return false, "err_full" end
	local rng = Svc.Loot.rng
	local lvl = h.char.lvl
	local it = Items.make(rng, { il = max(1, lvl + rng:int(-1, 2)), r = rng:weighted({ { r = 2, w = 54 }, { r = 3, w = 34 }, { r = 4, w = if lvl >= 10 then 10.5 else 0 }, { r = 5, w = if lvl >= 16 then 1.5 else 0 } }, "w").r, want = kind, luck = 0.2 })
	if not it then return false, "err_level" end
	local cost = Shop.gambleCost(lvl, kind)
	if h.char.gold < cost then return false, "err_gold" end
	h.P:set("char/gold", h.char.gold - cost)
	Svc.Loot.give(h, it)
	return true, { item = it }
end

function Shop.init()
	Net.handle("Shop.open", { "string" }, 4, function(player, id)
		local h = Svc.Hero.of[player]
		if not h or not Data.shops[id] then return false, "err_loading" end
		if not near(h, id) then return false, "err_far" end
		local s, st = Shop.stock(h, id)
		return true, { gear = s.gear, gems = s.gems, runes = s.runes, fixed = s.fixed, special = s.special, next = s.next, cur = s.cur, bought = st.b, lvl = st.l, buyback = h.buyback or {} }
	end)
	Net.handle("Shop.buy", { "string", "string", "int?" }, 8, function(player, id, key, n)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		return Shop.buy(h, id, key, n or 1)
	end)
	Net.handle("Shop.gamble", { "string" }, 4, function(player, kind)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		return Shop.gamble(h, kind)
	end)
	Net.handle("Shop.buyback", { "string" }, 5, function(player, uid)
		local h = Svc.Hero.of[player]
		if not h or not h.buyback then return false, "err_item" end
		if not Svc.World.nearNpc(h, "shop") and not Svc.World.nearNpc(h, "market") then return false, "err_far" end
		for i, e in h.buyback do
			if e.it.id == uid then
				if h.char.gold < e.price then return false, "err_gold" end
				if not Svc.Inv.add(h, e.it) then return false, "err_full" end
				h.P:set("char/gold", h.char.gold - e.price)
				table.remove(h.buyback, i)
				return true, { buyback = h.buyback }
			end
		end
		return false, "err_item"
	end)
end
return Shop
