--!nonstrict
--[[ Рюкзак, снаряжение, сундук. Место вещи задаётся строкой: "inv/3", "equip/main", "stash/2/15", "jewel/<узел древа>", "gbank/<ключ>" (хранилище гильдии — в Guild).
Все перемещения проверяются здесь; после смены снаряжения пересчитывается герой и его облик. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Items = require(RS.Shared.Game.Items)
local Sheet = require(RS.Shared.Game.Sheet)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Inv = {}
local floor, max, min = math.floor, math.max, math.min

---------------------------------------------------------------- места
--- Разбирает место: возвращает путь профиля и вид ("inv" | "equip" | "stash" | "jewel"), ключи.
function Inv.path(h, ref: string)
	local a, b, c = string.match(ref, "^(%a+)/([%w_]+)/?(%w*)$")
	if a == "inv" then
		local n = tonumber(b)
		if n and n >= 1 and n <= Balance.INV_SIZE and n % 1 == 0 then return "char/inv/" .. b, a, b end
	elseif a == "equip" then
		if table.find(Data.EQUIP_SLOTS, b) then return "char/equip/" .. b, a, b end
	elseif a == "stash" then
		local t, n = tonumber(b), tonumber(c)
		if t and n and t >= 1 and t <= h.P.data.acc.stashTabs and t % 1 == 0 and n >= 1 and n <= Balance.STASH_TAB and n % 1 == 0 then return `acc/stash/{b}/{c}`, a, b, c end
	elseif a == "jewel" then
		if h.char.jewels[b] then return "char/jewels/" .. b, a, b end
	end
	return nil
end
--- Предмет по месту: предмет, путь, вид места.
function Inv.at(h, ref: string)
	local p, kind, k = Inv.path(h, ref)
	if not p then return nil end
	local it = h.P:get(p)
	if not it then return nil end
	return it, p, kind, k
end

function Inv.free(h): string?
	local inv = h.char.inv
	for i = 1, Balance.INV_SIZE do if not inv[tostring(i)] then return tostring(i) end end
	return nil
end
function Inv.freeCount(h): number
	local n = 0
	for i = 1, Balance.INV_SIZE do if not h.char.inv[tostring(i)] then n += 1 end end
	return n
end
--- Кладёт предмет в рюкзак. Возвращает ключ ячейки или nil.
function Inv.add(h, it): string?
	local k = Inv.free(h)
	if not k then return nil end
	h.P:set("char/inv/" .. k, it)
	return k
end

---------------------------------------------------------------- снаряжение
--- Проверяет требования. Возвращает true или false, ключ.
function Inv.canUse(h, it): (boolean, string?)
	local r = Items.req(it)
	if h.char.lvl < (r.lvl or 1) then return false, "err_level" end
	for _, k in { "str", "dex", "int", "vit" } do if r[k] and h.sheet[k] < r[k] then return false, "err_attr" end end
	return true
end
--- После любых изменений надетого: пересчёт, облик, открытия.
function Inv.changed(h)
	Svc.Hero.rebuild(h)
	Svc.Session.dress(h)
	local known = h.P.data.acc.known
	local fresh
	for _, r in Sheet.resonances(h.char.equip) do
		if not known.res[r.id] then
			h.P:set("acc/known/res/" .. r.id, true)
			fresh = fresh or {}
			table.insert(fresh, r.id)
		end
	end
	if fresh then
		local n = 0
		for _ in h.P.data.acc.known.res do n += 1 end
		Svc.Progress.max(h.player, "resonances", n)
		Svc.Quest.event(h.player, { k = "act", id = "resonance", n = #fresh })
		Net.fire(h.player, "Resonance", fresh)
	end
	for id, n in Sheet.setCounts(h.char.equip) do
		if n >= #Data.sets[id].pieces and not (known.setfull and known.setfull[id]) then
			h.P:set("acc/known/setfull/" .. id, true)
			Svc.Progress.add(h.player, "setsFull", 1)
		end
	end
end

--- Надевает вещь из рюкзака или сундука. to — ячейка (или nil: выберет сам).
function Inv.equip(h, ref: string, to: string?): (boolean, string?)
	local it, path, kind = Inv.at(h, ref)
	if not it or kind == "equip" or kind == "jewel" then return false, "err_item" end
	local b = Items.base(it)
	if not b or b.slot == "jewel" then return false, "err_slot" end
	if kind == "stash" and not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
	local fits = Items.slotsFor(b)
	local eq = h.char.equip
	if to then if not table.find(fits, to) then return false, "err_slot" end
	else
		to = fits[1]
		-- пустая ячейка или та, где вещь слабее
		if fits[2] then
			local main = eq.main and Items.base(eq.main)
			local two = main and main.hands == 2
			if eq[fits[1]] and not (fits[2] == "off" and (two or b.hands == 2)) then
				if not eq[fits[2]] then to = fits[2]
				elseif Items.score(eq[fits[2]]) < Items.score(eq[fits[1]]) and Items.base(eq[fits[2]]).slot == b.slot then to = fits[2] end
			end
		end
	end
	local ok, err = Inv.canUse(h, it)
	if not ok then return false, err end
	-- совместимость рук
	local drop -- что придётся снять дополнительно
	if to == "main" then
		local off = eq.off and Items.base(eq.off)
		if off then
			if off.kind == "quiver" then if b.kind ~= "bow" then drop = "off" end
			elseif b.hands == 2 then drop = "off"
			elseif off.cat == "weapon" and off.caster ~= b.caster then drop = "off" end
		end
	elseif to == "off" then
		local main = eq.main and Items.base(eq.main)
		if b.kind == "quiver" then if not main or main.kind ~= "bow" then return false, "err_need_bow" end
		elseif main and main.hands == 2 then drop = "main"
		elseif b.cat == "weapon" and (not main or main.caster ~= b.caster) then
			if not main then to = "main" else return false, "err_slot" end
		end
	end
	if drop then
		local old = eq[drop]
		-- освободившаяся ячейка рюкзака годится, если вещь берём оттуда и на её место ничего не вернётся
		local spare = Inv.free(h) or (kind == "inv" and not eq[to] and string.match(ref, "/(%w+)$")) or nil
		if not spare then return false, "err_full" end
		h.P:set("char/equip/" .. drop, nil)
		if "char/inv/" .. spare == path then
			h.P:set(path, old)
			h.P:set("char/equip/" .. to, it)
			Inv.changed(h)
			return true
		end
		h.P:set("char/inv/" .. spare, old)
	end
	local old = eq[to]
	h.P:set(path, old)
	h.P:set("char/equip/" .. to, it)
	Inv.changed(h)
	return true
end
function Inv.unequip(h, slot: string, to: string?): (boolean, string?)
	local it = h.char.equip[slot]
	if not it then return false, "err_item" end
	local path
	if to then
		local p, kind = Inv.path(h, to)
		if not p or kind ~= "inv" and kind ~= "stash" then return false, "err_slot" end
		if kind == "stash" and not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
		local there = h.P:get(p)
		if there then
			-- меняем местами, если та вещь подходит сюда
			local b = Items.base(there)
			if b and table.find(Items.slotsFor(b), slot) then return Inv.equip(h, to, slot) end
			p = nil
		end
		path = p
	end
	if not path then
		local k = Inv.free(h)
		if not k then return false, "err_full" end
		path = "char/inv/" .. k
	end
	h.P:set("char/equip/" .. slot, nil)
	h.P:set(path, it)
	if slot == "main" and h.char.equip.off then
		-- колчан без лука не держится
		local ob = Items.base(h.char.equip.off)
		if ob and ob.kind == "quiver" then
			local k = Inv.free(h)
			if k then
				local o = h.char.equip.off
				h.P:set("char/equip/off", nil)
				h.P:set("char/inv/" .. k, o)
			end
		end
	end
	Inv.changed(h)
	return true
end

---------------------------------------------------------------- разбор и продажа
--- Сколько материалов даст вещь.
function Inv.scrapOf(it)
	local rng = Svc.Loot.rng
	local k = 1 + it.il / 40
	local out: any = { scrap = max(1, floor(({ 1.5, 2.5, 4, 6, 9, 14 })[it.r] * k * rng:float(0.8, 1.2) + 0.5)) }
	if it.r == 2 then if rng:chance(0.4) then out.essence = 1 end
	elseif it.r == 3 then out.essence = rng:int(1, 2)
	elseif it.r == 4 then
		out.essence = rng:int(2, 4)
		if rng:chance(0.6) then out.starmetal = 1 end
	elseif it.r >= 5 then
		out.essence = rng:int(4, 6)
		out.starmetal = if it.r == 6 then 5 else rng:int(2, 3)
		if it.r == 6 or rng:chance(0.12) then out.abyss_core = 1 end
	end
	if (it.up or 0) > 0 then
		local back = 0
		for u = 1, it.up do
			local _, s = Balance.upgradeCost(it.il, u)
			back += s
		end
		out.scrap += floor(back * 0.4)
	end
	-- камни возвращаются целыми
	for _, s in it.s or {} do if s ~= "" then out[s] = (out[s] or 0) + 1 end end
	return out
end
function Inv.salvageItem(h, it)
	local got = Inv.scrapOf(it)
	for id, n in got do h.P:give(id, n) end
	Svc.Progress.add(h.player, "salvaged", 1)
	Svc.Quest.event(h.player, { k = "act", id = "salvage", n = 1 })
	return got
end
local function refs(h, list, okKind)
	if type(list) ~= "table" or #list == 0 or #list > 60 then return nil end
	local out, seen = {}, {}
	for _, r in list do
		if type(r) ~= "string" or #r > 40 or seen[r] then return nil end
		seen[r] = true
		local it, path, kind = Inv.at(h, r)
		if it and okKind[kind] and not it.lk then table.insert(out, { it = it, path = path, ref = r }) end
	end
	return out
end

--- Цена продажи стопки: материал, самоцвет или руна.
function Inv.stackValue(id: string): number
	local m = Data.materials[id]
	if m then return m.value or 1 end
	local g, cut = Items.parseGem(id)
	if g then return floor(12 * 2.7 ^ (cut - 1)) end
	local r, t = Items.parseRune(id)
	if r then return floor(35 * 2.8 ^ (t - 1)) end
	return 0
end

--- Порядок сортировки: ячейка, вид, редкость, сила.
local ORDER = { main = 1, off = 2, helm = 3, chest = 4, gloves = 5, boots = 6, belt = 7, cloak = 8, amulet = 9, ring = 10, relic = 11, jewel = 12 }
local function sortBox(h, box, prefix: string, size: number)
	local l = {}
	for i = 1, size do
		local it = box[tostring(i)]
		if it then
			local b = Items.base(it)
			table.insert(l, { it = it, o = b and ORDER[b.slot] or 99, k = b and b.kind or "", s = if b then Items.score(it) else 0 })
		end
	end
	table.sort(l, function(a, b)
		if a.o ~= b.o then return a.o < b.o end
		if a.it.r ~= b.it.r then return a.it.r > b.it.r end
		if a.k ~= b.k then return a.k < b.k end
		if a.s ~= b.s then return a.s > b.s end
		return a.it.id < b.it.id
	end)
	for i = 1, size do
		local k = tostring(i)
		local want = l[i] and l[i].it
		if box[k] ~= want then h.P:set(prefix .. k, want) end
	end
end

---------------------------------------------------------------- расходники
local USE = {}
function USE.heal(h, m)
	if Svc.Hero.fighting(h) then return false, "err_combat" end
	h.regenPool = { left = h.maxHp * m.use.heal / 100, rate = h.maxHp * m.use.heal / 100 / m.use.dur }
	Svc.Combat.buff(h, "food", m.use.dur, { v = 0 })
	return true
end
function USE.town(h)
	if Svc.Hero.fighting(h) then return false, "err_combat" end
	if h.space.dungeon then return false, "err_dungeon" end
	Svc.World.travelHome(h)
	return true
end
function USE.buff(h, m)
	Svc.Combat.buff(h, m.use.buff, m.use.dur * (1 + (h.sheet.add.potion_eff or 0) / 200), { v = 0 })
	return true
end
function USE.skillxp(h, m, arg)
	local s = type(arg) == "string" and h.char.skills[arg]
	if not s or s.lvl >= Balance.SKILL_MAX then return false, "err_max" end
	Svc.Grow.addSkillXp(h, arg, floor(Balance.skillXp(s.lvl) * m.use.skillxp) + 1)
	return true
end
function USE.respec(h)
	Svc.Grow.resetAll(h)
	return true
end
function Inv.use(h, id: string, arg): (boolean, string?)
	local m = Data.materials[id]
	if h.dead then return false, "err_dead" end
	if id == "orb_regret" then
		if not h.P:take(id, 1) then return false, "err_mats" end
		h.P:add("char/refund", 1)
		return true
	end
	if not m or not m.use then return false, "err_item" end
	if h.P:bag(id) < 1 then return false, "err_mats" end
	for k, fn in USE do
		if m.use[k] ~= nil then
			local ok, err = fn(h, m, arg)
			if ok then h.P:take(id, 1) end
			return ok, err
		end
	end
	return false, "err_item"
end

---------------------------------------------------------------- запросы
local function hero(player)
	local h = Svc.Hero.of[player]
	return if h and h.space then h else nil
end
function Inv.init()
	Net.handle("Inv.equip", { "string", "string?" }, 6, function(player, ref, to)
		local h = hero(player)
		if not h then return false, "err_loading" end
		if h.dead then return false, "err_dead" end
		return Inv.equip(h, ref, to)
	end)
	Net.handle("Inv.unequip", { "string", "string?" }, 6, function(player, slot, to)
		local h = hero(player)
		if not h then return false, "err_loading" end
		if h.dead then return false, "err_dead" end
		return Inv.unequip(h, slot, to)
	end)
	Net.handle("Inv.move", { "string", "string" }, 12, function(player, from, to)
		local h = hero(player)
		if not h then return false, "err_loading" end
		if Svc.Trade.busy(player) then return false, "err_busy" end
		local a, pa, ka = Inv.at(h, from)
		if not a then return false, "err_item" end
		if ka == "equip" then return Inv.unequip(h, string.sub(from, 7), to) end
		local pb, kb, k2 = Inv.path(h, to)
		if not pb then return false, "err_slot" end
		if kb == "equip" then return Inv.equip(h, from, k2) end
		if ka == "jewel" or kb == "jewel" then return false, "err_slot" end
		if (ka == "stash" or kb == "stash") and not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
		if pa == pb then return true end
		local b = h.P:get(pb)
		h.P:set(pa, b)
		h.P:set(pb, a)
		return true
	end)
	--- Быстрый перенос между рюкзаком и сундуком: в первую свободную ячейку вкладки.
	Net.handle("Stash.quick", { "string", "int?" }, 12, function(player, from, tab)
		local h = hero(player)
		if not h or not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
		if Svc.Trade.busy(player) then return false, "err_busy" end
		local a, pa, ka = Inv.at(h, from)
		if not a then return false, "err_item" end
		if ka == "stash" then
			local k = Inv.free(h)
			if not k then return false, "err_full" end
			h.P:set(pa, nil)
			h.P:set("char/inv/" .. k, a)
			return true
		elseif ka == "inv" then
			tab = tab or 1
			if tab < 1 or tab > h.P.data.acc.stashTabs then return false, "err_slot" end
			local box = h.P.data.acc.stash[tostring(tab)] or {}
			for i = 1, Balance.STASH_TAB do
				if not box[tostring(i)] then
					h.P:set(pa, nil)
					h.P:set(`acc/stash/{tab}/{i}`, a)
					return true
				end
			end
			return false, "err_full"
		end
		return false, "err_slot"
	end)
	Net.handle("Stash.buy", {}, 1, function(player)
		local h = hero(player)
		if not h or not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
		local n = h.P.data.acc.stashTabs
		if n >= Balance.STASH_TABS_MAX then return false, "err_max" end
		local cost = Inv.tabCost(n)
		if h.char.gold < cost then return false, "err_gold" end
		h.P:set("char/gold", h.char.gold - cost)
		h.P:set("acc/stash/" .. (n + 1), {})
		h.P:set("acc/stashTabs", n + 1)
		return true
	end)
	Net.handle("Stash.name", { "int", "string" }, 2, function(player, tab, name)
		local h = hero(player)
		if not h or tab < 1 or tab > h.P.data.acc.stashTabs then return false, "err_slot" end
		local ok, clean = Svc.Session.filter(player, string.sub(name, 1, 40), 16)
		if not ok then return false, "err_name" end
		h.P:set("acc/stashNames/" .. tab, if clean ~= "" then clean else nil)
		return true
	end)
	Net.handle("Inv.lock", { "string" }, 8, function(player, ref)
		local h = hero(player)
		if not h then return false, "err_loading" end
		local it, path = Inv.at(h, ref)
		if not it then return false, "err_item" end
		it.lk = not it.lk or nil
		h.P:touch(path, it)
		return true
	end)
	Net.handle("Inv.sort", { "string?" }, 1, function(player, tab)
		local h = hero(player)
		if not h or Svc.Trade.busy(player) then return false, "err_busy" end
		if tab then
			local n = tonumber(tab)
			if not n or n < 1 or n > h.P.data.acc.stashTabs or n % 1 ~= 0 then return false, "err_slot" end
			if not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
			sortBox(h, h.P.data.acc.stash[tostring(n)] or {}, `acc/stash/{n}/`, Balance.STASH_TAB)
		else sortBox(h, h.char.inv, "char/inv/", Balance.INV_SIZE) end
		return true
	end)
	Net.handle("Inv.salvage", { "table" }, 4, function(player, list)
		local h = hero(player)
		if not h or Svc.Trade.busy(player) then return false, "err_busy" end
		local l = refs(h, list, { inv = true })
		if not l or #l == 0 then return false, "err_item" end
		local total = {}
		for _, e in l do
			h.P:set(e.path, nil)
			for id, n in Inv.salvageItem(h, e.it) do total[id] = (total[id] or 0) + n end
		end
		return true, { bag = total, n = #l }
	end)
	Net.handle("Inv.sell", { "table" }, 4, function(player, list)
		local h = hero(player)
		if not h or Svc.Trade.busy(player) then return false, "err_busy" end
		if not Svc.World.nearNpc(h, "shop") and not Svc.World.nearNpc(h, "market") then return false, "err_far" end
		local l = refs(h, list, { inv = true })
		if not l or #l == 0 then return false, "err_item" end
		local sum = 0
		h.buyback = h.buyback or {}
		for _, e in l do
			local v = Items.value(e.it)
			for _, s in e.it.s or {} do if s ~= "" then v += Inv.stackValue(s) end end
			sum += v
			h.P:set(e.path, nil)
			table.insert(h.buyback, 1, { it = e.it, price = v })
		end
		while #h.buyback > 12 do table.remove(h.buyback) end
		h.P:set("char/gold", h.char.gold + sum)
		Svc.Progress.add(player, "goldEarned", sum)
		return true, { gold = sum, n = #l, buyback = h.buyback }
	end)
	Net.handle("Inv.sellStack", { "string", "int" }, 6, function(player, id, n)
		local h = hero(player)
		if not h or not (Svc.World.nearNpc(h, "shop") or Svc.World.nearNpc(h, "market")) then return false, "err_far" end
		if n < 1 or h.P:bag(id) < n then return false, "err_mats" end
		local v = Inv.stackValue(id) * n
		if v <= 0 then return false, "err_item" end
		h.P:take(id, n)
		h.P:set("char/gold", h.char.gold + v)
		Svc.Progress.add(player, "goldEarned", v)
		return true, { gold = v }
	end)
	Net.handle("Inv.use", { "string", "any" }, 4, function(player, id, arg)
		local h = hero(player)
		if not h then return false, "err_loading" end
		if arg ~= nil and (type(arg) ~= "string" or #arg > 60) then return false, "err_args" end
		return Inv.use(h, id, arg)
	end)
end
--- Цена следующей вкладки сундука.
function Inv.tabCost(n: number): number return ({ 0, 0, 2500, 8000, 25000, 70000, 180000, 400000, 900000 })[n] or 900000 end
return Inv
