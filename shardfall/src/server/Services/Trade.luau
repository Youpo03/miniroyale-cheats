--!nonstrict
--[[ Обмен между игроками. Обе стороны выкладывают вещи, стопки и золото, видят предложение друг друга, нажимают «Готов», затем «Подтвердить».
Любое изменение снимает готовность у обоих; после готовности подтвердить можно только через 3 секунды — защита от подмены в последний момент. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Items = require(RS.Shared.Game.Items)
local Net = require(RS.Shared.Core.Net)
local Svc = require(script.Parent.Parent.Svc)

local Trade = {}
local of = {} -- игрок -> сделка
local asks = {} -- кому -> { [от кого] = время }
local MAX_ITEMS, MAX_STACKS = 12, 12
local RANGE = 60

function Trade.busy(player): boolean return of[player] ~= nil end
local function other(t, p) return if t.a == p then t.b else t.a end

local function view(t, me)
	local function side(p)
		local s = t.side[p]
		local items = {}
		for _, e in s.items do table.insert(items, { e.ref, e.it }) end
		return { uid = p.UserId, name = p.DisplayName, items = items, stacks = s.stacks, gold = s.gold, ready = s.ready, ok = s.ok }
	end
	return { mine = side(me), his = side(other(t, me)), wait = t.wait }
end
local function push(t)
	Net.fire(t.a, "Trade", view(t, t.a))
	Net.fire(t.b, "Trade", view(t, t.b))
end
local function close(t, why: string?)
	of[t.a], of[t.b] = nil, nil
	for _, p in { t.a, t.b } do if p.Parent then Net.fire(p, "TradeEnd", why) end end
end
function Trade.cancel(player) if of[player] then close(of[player], "err_trade") end end
local function hero(p)
	local h = Svc.Hero.of[p]
	return if h and h.space and not h.dead then h else nil
end
local function closeBy(a, b): boolean return a.space == b.space and (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 < RANGE * RANGE end
local function dirty(t)
	for _, s in t.side do s.ready, s.ok = false, false end
	t.wait = nil
	push(t)
end

--- Обмен состоялся: ещё раз всё проверяем и меняем местами за один проход.
local function finish(t): (boolean, string?)
	local ha, hb = hero(t.a), hero(t.b)
	if not ha or not hb then return false, "err_player" end
	local H = { [t.a] = ha, [t.b] = hb }
	for p, s in t.side do
		local h = H[p]
		if s.gold < 0 or h.char.gold < s.gold then return false, "err_gold" end
		for _, e in s.items do
			local it = h.P:get(e.path)
			if not it or it.id ~= e.it.id or it.lk or it.bd then return false, "err_item" end
		end
		for id, n in s.stacks do if h.P:bag(id) < n then return false, "err_mats" end end
	end
	for p, s in t.side do
		local o = other(t, p)
		if #t.side[o].items > Svc.Inv.freeCount(H[p]) + #s.items then return false, "err_full" end
	end
	-- всё сходится: снимаем у обоих, затем выдаём
	local give = {}
	for p, s in t.side do
		local h = H[p]
		give[p] = {}
		for _, e in s.items do
			table.insert(give[p], h.P:get(e.path))
			h.P:set(e.path, nil)
		end
		for id, n in s.stacks do h.P:take(id, n) end
		h.P:set("char/gold", h.char.gold - s.gold)
	end
	for p, s in t.side do
		local h = H[other(t, p)]
		for _, it in give[p] do if not Svc.Inv.add(h, it) then Svc.Loot.lose(h.P, it) end end
		for id, n in s.stacks do h.P:give(id, n) end
		h.P:set("char/gold", h.char.gold + s.gold)
		Svc.Progress.add(p, "trades", 1)
	end
	-- сохраняем обоих сразу: вещи не раздвоятся при сбое сервера
	task.spawn(Svc.Profile.save, t.a)
	task.spawn(Svc.Profile.save, t.b)
	return true
end

function Trade.init()
	Net.handle("Trade.ask", { "int" }, 1, function(player, uid)
		local h = hero(player)
		local target
		for p, o in Svc.Hero.of do if p.UserId == uid and o.space then target = p end end
		if not h or not target or target == player then return false, "err_player" end
		if of[player] or of[target] then return false, "err_busy" end
		local o = hero(target)
		if not o then return false, "err_player" end
		if not closeBy(h, o) then return false, "err_far" end
		if asks[player] and (asks[player][target] or 0) > Svc.Clock.now then
			-- встречное предложение: начинаем
			asks[player] = nil
			local t = { a = target, b = player, side = {} }
			t.side[target] = { items = {}, stacks = {}, gold = 0, ready = false, ok = false }
			t.side[player] = { items = {}, stacks = {}, gold = 0, ready = false, ok = false }
			of[player], of[target] = t, t
			push(t)
			return true, "start"
		end
		asks[target] = asks[target] or {}
		asks[target][player] = Svc.Clock.now + 45
		Net.fire(target, "TradeAsk", { uid = player.UserId, name = player.DisplayName })
		return true, "sent"
	end)
	Net.handle("Trade.item", { "string" }, 10, function(player, ref)
		local t, h = of[player], hero(player)
		if not t or not h then return false, "err_trade" end
		local s = t.side[player]
		for i, e in s.items do
			if e.ref == ref then
				table.remove(s.items, i)
				dirty(t)
				return true
			end
		end
		local it, path, kind = Svc.Inv.at(h, ref)
		if not it or kind ~= "inv" then return false, "err_item" end
		if it.lk then return false, "err_locked" end
		if it.bd then return false, "err_bound" end
		if #s.items >= MAX_ITEMS then return false, "err_max" end
		table.insert(s.items, { ref = ref, path = path, it = it })
		dirty(t)
		return true
	end)
	Net.handle("Trade.stack", { "string", "int" }, 10, function(player, id, n)
		local t, h = of[player], hero(player)
		if not t or not h then return false, "err_trade" end
		if n < 0 or not (Data.materials[id] or Items.parseGem(id) or Items.parseRune(id)) then return false, "err_args" end
		local s = t.side[player]
		local c = 0
		for _ in s.stacks do c += 1 end
		if not s.stacks[id] and c >= MAX_STACKS then return false, "err_max" end
		n = math.min(n, h.P:bag(id))
		s.stacks[id] = if n > 0 then n else nil
		dirty(t)
		return true
	end)
	Net.handle("Trade.gold", { "int" }, 10, function(player, n)
		local t, h = of[player], hero(player)
		if not t or not h then return false, "err_trade" end
		if n < 0 or n > h.char.gold then return false, "err_gold" end
		t.side[player].gold = n
		dirty(t)
		return true
	end)
	Net.handle("Trade.ready", { "boolean" }, 5, function(player, on)
		local t = of[player]
		if not t then return false, "err_trade" end
		t.side[player].ready = on
		if not on then
			for _, s in t.side do s.ok = false end
			t.wait = nil
		elseif t.side[t.a].ready and t.side[t.b].ready then t.wait = Svc.Clock.now + 3 end
		push(t)
		return true
	end)
	Net.handle("Trade.confirm", {}, 3, function(player)
		local t = of[player]
		if not t then return false, "err_trade" end
		if not t.side[t.a].ready or not t.side[t.b].ready or not t.wait or Svc.Clock.now < t.wait then return false, "err_cd" end
		t.side[player].ok = true
		if t.side[t.a].ok and t.side[t.b].ok then
			local ok, err = finish(t)
			close(t, if ok then "done" else err)
			return ok, err
		end
		push(t)
		return true
	end)
	Net.handle("Trade.cancel", {}, 3, function(player)
		Trade.cancel(player)
		return true
	end)
end
function Trade.start()
	-- разошлись слишком далеко или вышли — обмен прекращается
	Svc.Clock.every(1, function()
		for p, t in table.clone(of) do
			if of[p] == t and t.a == p then
				local a, b = hero(t.a), hero(t.b)
				if not a or not b or not closeBy(a, b) then close(t, "err_far") end
			end
		end
	end)
end
function Trade.left(player)
	Trade.cancel(player)
	asks[player] = nil
	for _, l in asks do l[player] = nil end
end
return Trade
