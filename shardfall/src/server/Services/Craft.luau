--!nonstrict
--[[ Ремесло: сферы, улучшение, гнёзда и самоцветы, огранка, усиление рун, перенос облика.
Все действия берут место вещи строкой (см. Inv.path) и возвращают обновлённую вещь. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Items = require(RS.Shared.Game.Items)
local Util = require(RS.Shared.Core.Util)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Craft = {}
local floor, max, min = math.floor, math.max, math.min
local function rng() return Svc.Loot.rng end

---------------------------------------------------------------- сферы
-- запечатанное свойство переживает одну переделку
local function keepSealed(it)
	local s = it.sl and it.a[it.sl]
	it.sl = nil
	return s
end
local function fill(it, n: number)
	for _ = #it.a + 1, n do if not Items.addAffix(rng(), it, 0.1) then break end end
end
local function reroll(it)
	local keep = keepSealed(it)
	it.a = if keep then { keep } else {}
	local r = Balance.RARITY[it.r].affixes
	local n = rng():int(r[1], r[2])
	if it.st then n = max(2, n - 2) end
	fill(it, n)
	it.n = rng():int(1, 9999)
end
-- дары Бездны: особые свойства, которых не бывает на обычных вещах
local GIFTS = {
	weapon = { { "dmg_more", 6 }, { "crit_flat", 1.5 }, { "aspd", 10 }, { "gx_void", 14 }, { "pen_elem", 8 }, { "lvl_attack", 1 }, { "lvl_spell", 1 }, { "leech", 1 } },
	armour = { { "life_inc", 7 }, { "dr", 3 }, { "resmax_all", 1 }, { "mspd", 7 }, { "cdr", 7 }, { "life_regen_pct", 1 }, { "barrier_inc", 14 }, { "attr_all", 14 } },
	jewelry = { { "lvl_all", 1 }, { "attr_all", 18 }, { "dmg_inc", 18 }, { "rarity", 22 }, { "crit_mult", 20 }, { "resmax_all", 1 }, { "xp", 6 }, { "aura_eff", 10 } },
}
Craft.GIFTS = GIFTS
local function giftPool(b)
	if b.cat == "weapon" then return GIFTS.weapon end
	if b.cat == "armour" or b.kind == "shield" or b.slot == "belt" or b.slot == "cloak" then return GIFTS.armour end
	return GIFTS.jewelry
end

--- Действия сфер: fn(предмет, аргумент) -> true | false, ключ ошибки; третье — чем закончилось (для слёз Бездны)
local ACT = {}
Craft.ACT = ACT
function ACT.transmute(it)
	if it.r ~= 1 then return false, "err_rarity" end
	it.r = 2
	reroll(it)
	return true
end
function ACT.alter(it)
	if it.r ~= 2 then return false, "err_rarity" end
	reroll(it)
	return true
end
function ACT.regal(it)
	if it.r ~= 2 then return false, "err_rarity" end
	it.r = 3
	Items.addAffix(rng(), it, 0.15)
	it.n = rng():int(1, 9999)
	return true
end
function ACT.chaos(it)
	if it.r < 3 or it.u then return false, "err_rarity" end
	reroll(it)
	return true
end
function ACT.crown(it)
	if it.r ~= 3 or it.u then return false, "err_rarity" end
	it.r = 4
	Items.addAffix(rng(), it, 0.2)
	return true
end
function ACT.exalt(it)
	if it.r < 2 or it.u then return false, "err_rarity" end
	if #it.a >= Items.maxAffixes(it.r) then return false, "err_noaffix" end
	if not Items.addAffix(rng(), it, 0.3) then return false, "err_noaffix" end
	return true
end
function ACT.annul(it)
	local pool = {}
	for i in it.a do if i ~= it.sl then table.insert(pool, i) end end
	if #pool == 0 then return false, "err_rarity" end
	local i = rng():pick(pool)
	local sealed = it.sl and it.a[it.sl]
	table.remove(it.a, i)
	it.sl = nil
	if sealed and not table.find(it.a, sealed) then table.insert(it.a, sealed) end
	return true
end
function ACT.divine(it)
	if #it.a == 0 and not it.ur and not it.lp then return false, "err_rarity" end
	for i, a in it.a do if i ~= it.sl then a[3] = Util.round(rng():float(), 3) end end
	it.sl = nil
	for i in it.ur or {} do it.ur[i] = Util.round(rng():float(), 2) end
	for i in it.im or {} do it.im[i] = Util.round(rng():float(), 2) end
	if it.lp then it.lp[2] = Util.round(rng():float(), 2) end
	return true
end
function ACT.socket(it)
	local n = it.s and #it.s or 0
	if n >= Items.maxSockets(it) then return false, "err_max" end
	it.s = it.s or {}
	it.s[n + 1] = ""
	return true
end
function ACT.scour(it)
	if it.r < 2 or it.u or it.st then return false, "err_rarity" end
	local keep = keepSealed(it)
	it.a = if keep then { keep } else {}
	it.r = if keep then 2 else 1
	it.lp = nil
	return true
end
function ACT.quality(it)
	local q = it.q or 0
	if q >= Balance.QUALITY_MAX then return false, "err_max" end
	it.q = min(Balance.QUALITY_MAX, q + max(1, 6 - it.r))
	return true
end
function ACT.seal(it, arg)
	local i = tonumber(arg)
	if not i or not it.a[i] then return false, "err_args" end
	if it.sl then return false, "err_known" end
	it.sl = i
	return true
end
function ACT.corrupt(it)
	local b = Items.base(it)
	local r = rng():float()
	it.c = true
	it.sl = nil
	if r < 0.3 then
		local g = rng():pick(giftPool(b))
		it.e = { g[1], g[2] }
		return true, nil, "gift"
	elseif r < 0.48 then
		it.s = it.s or {}
		if Items.maxSockets(it) > 0 then
			table.insert(it.s, "")
			return true, nil, "socket"
		end
		return true, nil, "none"
	elseif r < 0.62 and #it.a > 0 then
		for _, a in it.a do a[3] = 1 end
		return true, nil, "perfect"
	elseif r < 0.72 then
		it.up = min(Balance.UPGRADE_MAX, (it.up or 0) + 2)
		return true, nil, "power"
	elseif r < 0.88 and not it.u then
		it.up = max(0, (it.up or 0) - 2)
		if it.up == 0 then it.up = nil end
		if it.r >= 2 then reroll(it) end
		return true, nil, "curse"
	end
	return true, nil, "none"
end

--- Применяет сферу к вещи. Возвращает ok, ошибка|итог.
function Craft.orb(h, orb: string, ref: string, arg)
	local m = Data.materials[orb]
	if not m or not m.act or not ACT[m.act] then return false, "err_item" end
	local it, path, kind = Svc.Inv.at(h, ref)
	if not it then return false, "err_item" end
	if it.c then return false, "err_corrupted" end
	if h.P:bag(orb) < 1 then return false, "err_mats" end
	local b = Items.base(it)
	if b.slot == "jewel" and (m.act == "socket" or m.act == "quality") then return false, "err_slot" end
	local ok, err, res = ACT[m.act](it, arg)
	if not ok then return false, err end
	h.P:take(orb, 1)
	h.P:touch(path, it)
	Svc.Progress.add(h.player, "crafts", 1)
	Svc.Quest.event(h.player, { k = "act", id = "craft", n = 1 })
	if m.act == "corrupt" then Svc.Progress.add(h.player, "corrupted", 1) end
	if kind == "equip" or kind == "jewel" then Svc.Inv.changed(h) end
	return true, { item = it, res = res }
end

---------------------------------------------------------------- улучшение
--- Цена следующего шага: золото и материалы.
function Craft.upCost(it)
	local up = it.up or 0
	local gold, scrap = Balance.upgradeCost(it.il, up)
	local bag: any = { scrap = scrap }
	if up >= 4 then bag.essence = 1 + (up - 4) // 2 end
	if up >= 7 then bag.starmetal = 1 + (up - 7) // 3 end
	if up >= 10 then bag.abyss_core = 1 + (up - 10) // 3 end
	return gold, bag
end
--- Шанс успеха с учётом прошлых неудач (копится, чтобы полоса невезения не длилась вечно).
function Craft.upChance(it): number
	return min(1, (Balance.UP_CHANCE[(it.up or 0) + 1] or 0) + 0.05 * (it.pf or 0))
end
function Craft.upgrade(h, ref: string)
	local it, path, kind = Svc.Inv.at(h, ref)
	if not it then return false, "err_item" end
	if not Svc.World.nearNpc(h, "smith") then return false, "err_far" end
	if it.c then return false, "err_corrupted" end
	local b = Items.base(it)
	if b.slot == "jewel" then return false, "err_slot" end
	if (it.up or 0) >= Balance.UPGRADE_MAX then return false, "err_max" end
	local gold, bag = Craft.upCost(it)
	if h.char.gold < gold then return false, "err_gold" end
	if not h.P:has(bag) then return false, "err_mats" end
	h.P:set("char/gold", h.char.gold - gold)
	for id, n in bag do h.P:take(id, n) end
	local ok = rng():float() < Craft.upChance(it)
	local before = it.up or 0
	if ok then
		it.up = before + 1
		it.pf = nil
		Svc.Progress.max(h.player, "plusMax", it.up)
		if it.up >= 5 then Svc.Quest.event(h.player, { k = "act", id = "plus5", n = 1 }) end
		if it.up >= 12 then Svc.Session.news(h, "plus", { b = it.b, r = it.r, u = it.u, st = it.st, il = it.il, up = it.up }) end
	else
		it.pf = (it.pf or 0) + 1
		-- начиная с +8 неудача снимает одну ступень
		if before >= 8 then it.up = before - 1 end
	end
	h.P:touch(path, it)
	if kind == "equip" then Svc.Inv.changed(h) end
	return true, { ok = ok, item = it }
end

---------------------------------------------------------------- самоцветы
--- Плата за извлечение камня.
function Craft.pullCost(it): number return floor(Balance.gold(it.il) * 5) end
--- Вставляет камень (id) или вынимает (id = nil). Вставка бесплатна, прежний камень возвращается.
function Craft.gem(h, ref: string, i: number, id: string?)
	local it, path, kind = Svc.Inv.at(h, ref)
	if not it or not it.s or it.s[i] == nil then return false, "err_socket" end
	local old = it.s[i]
	if id then
		local g, cut = Items.parseGem(id)
		if not g then return false, "err_item" end
		if h.char.lvl < g.tiers[cut].lvl then return false, "err_level" end
		if h.P:bag(id) < 1 then return false, "err_mats" end
	elseif old == "" then return false, "err_socket" end
	if old ~= "" then
		local cost = if Svc.World.nearNpc(h, "jewel") then 0 else Craft.pullCost(it)
		if h.char.gold < cost then return false, "err_gold" end
		if cost > 0 then h.P:set("char/gold", h.char.gold - cost) end
		h.P:give(old, 1)
	end
	it.s[i] = ""
	if id then
		h.P:take(id, 1)
		it.s[i] = id
		Svc.Progress.add(h.player, "gemsSet", 1)
		Svc.Quest.event(h.player, { k = "act", id = "socket", n = 1 })
	end
	h.P:touch(path, it)
	if kind == "equip" then Svc.Inv.changed(h) end
	return true, { item = it }
end
--- Огранка: три камня одной ступени -> один следующей.
function Craft.gemCost(cut: number): (number, any)
	local gold = floor(18 * 2.6 ^ (cut - 1))
	return gold, if cut == 7 then { abyss_core = 2 } elseif cut == 6 then { starmetal = 3 } else {}
end
function Craft.gemCombine(h, id: string, times: number)
	local g, cut = Items.parseGem(id)
	if not g or cut >= #Data.gemCuts then return false, "err_max" end
	if not Svc.World.nearNpc(h, "jewel") then return false, "err_far" end
	times = math.clamp(times, 1, 50)
	local gold, extra = Craft.gemCost(cut)
	times = min(times, h.P:bag(id) // 3)
	if times < 1 then return false, "err_mats" end
	for k, n in extra do times = min(times, h.P:bag(k) // n) end
	if times < 1 then return false, "err_mats" end
	times = min(times, h.char.gold // gold)
	if times < 1 then return false, "err_gold" end
	h.P:set("char/gold", h.char.gold - gold * times)
	h.P:take(id, 3 * times)
	for k, n in extra do h.P:take(k, n * times) end
	local up = Items.gemId(g.id, cut + 1)
	Svc.Loot.giveStack(h, up, times)
	return true, { id = up, n = times }
end

---------------------------------------------------------------- руны
function Craft.runeCost(t: number): (number, any)
	return floor(150 * 3.4 ^ (t - 1)), { rune_dust = 4 * t * t }
end
function Craft.runeCombine(h, id: string)
	local r, t = Items.parseRune(id)
	if not r or t >= 5 then return false, "err_max" end
	if not Svc.World.nearNpc(h, "skills") then return false, "err_far" end
	if h.P:bag(id) < 3 then return false, "err_mats" end
	local gold, bag = Craft.runeCost(t)
	if not h.P:has(bag) then return false, "err_mats" end
	if h.char.gold < gold then return false, "err_gold" end
	h.P:set("char/gold", h.char.gold - gold)
	h.P:take(id, 3)
	for k, n in bag do h.P:take(k, n) end
	local up = Items.runeId(r.id, t + 1)
	Svc.Loot.giveStack(h, up, 1)
	return true, { id = up, n = 1 }
end
--- Растереть руну в пыль.
function Craft.runeGrind(h, id: string, n: number)
	local r, t = Items.parseRune(id)
	if not r or n < 1 or h.P:bag(id) < n then return false, "err_mats" end
	h.P:take(id, n)
	local dust = floor(3 * 2.6 ^ (t - 1)) * n
	h.P:give("rune_dust", dust)
	return true, { id = "rune_dust", n = dust }
end

---------------------------------------------------------------- облик
--- Переносит внешний вид: образец расходуется, цель получает его облик.
function Craft.look(h, ref: string, from: string?)
	local it, path, kind = Svc.Inv.at(h, ref)
	if not it then return false, "err_item" end
	if not Svc.World.nearNpc(h, "smith") then return false, "err_far" end
	if from == nil then
		it.tm = nil
	else
		local src, sp, sk = Svc.Inv.at(h, from)
		if not src or src == it or sk ~= "inv" then return false, "err_item" end
		if src.lk then return false, "err_locked" end
		local a, b = Items.base(it), Items.base(src)
		if a.slot ~= b.slot or a.hands ~= b.hands or (a.cat == "weapon") ~= (b.cat == "weapon") then return false, "err_slot" end
		local gold = Craft.lookCost(it)
		if h.char.gold < gold then return false, "err_gold" end
		h.P:set("char/gold", h.char.gold - gold)
		it.tm = if src.u then "u:" .. src.u elseif src.st then "s:" .. src.st else "b:" .. src.b
		for _, s in src.s or {} do if s ~= "" then h.P:give(s, 1) end end
		h.P:set(sp, nil)
	end
	h.P:touch(path, it)
	if kind == "equip" then Svc.Session.dress(h) end
	return true, { item = it }
end
function Craft.lookCost(it): number return floor(Balance.itemValue(it.il) * 6) end

---------------------------------------------------------------- запросы
local function guard(fn)
	return function(player, ...)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		if Svc.Trade.busy(player) then return false, "err_busy" end
		return fn(h, ...)
	end
end
function Craft.init()
	Net.handle("Craft.orb", { "string", "string", "any" }, 10, guard(function(h, orb, ref, arg)
		if arg ~= nil and type(arg) ~= "number" and type(arg) ~= "string" then return false, "err_args" end
		return Craft.orb(h, orb, ref, arg)
	end))
	Net.handle("Craft.upgrade", { "string" }, 5, guard(Craft.upgrade))
	Net.handle("Craft.gem", { "string", "int", "string?" }, 8, guard(Craft.gem))
	Net.handle("Craft.gemCombine", { "string", "int" }, 5, guard(Craft.gemCombine))
	Net.handle("Craft.runeCombine", { "string" }, 5, guard(Craft.runeCombine))
	Net.handle("Craft.runeGrind", { "string", "int" }, 5, guard(Craft.runeGrind))
	Net.handle("Craft.look", { "string", "string?" }, 3, guard(Craft.look))
end
return Craft
