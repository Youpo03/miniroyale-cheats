--!nonstrict
--[[ Развитие героя: атрибуты, древо умений, самоцветы древа, подкласс, навыки и руны, панель, зелья на поясе. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Tree = require(RS.Shared.Game.Tree)
local Items = require(RS.Shared.Game.Items)
local SkillCalc = require(RS.Shared.Game.SkillCalc)
local Util = require(RS.Shared.Core.Util)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Grow = {}
local floor, max, min = math.floor, math.max, math.min
Grow.FREE_RESPEC = 20 -- до этого уровня узлы древа возвращаются бесплатно

function Grow.allocated(h): number
	local n = 0
	for _ in h.char.passive do n += 1 end
	return n
end

---------------------------------------------------------------- атрибуты
function Grow.attr(h, st: string, n: number)
	if not table.find({ "str", "dex", "int", "vit" }, st) or n < 1 then return false, "err_args" end
	if h.char.attrPts < n then return false, "err_points" end
	h.P:set("char/attr/" .. st, h.char.attr[st] + n)
	h.P:set("char/attrPts", h.char.attrPts - n)
	Svc.Hero.rebuild(h)
	return true
end
--- Атрибуты, которые герой имел бы без вложенных очков.
local function baseAttr(char)
	local c = Data.classes[char.class]
	local a = Util.copy(c.attr)
	for k, v in c.perLvl do a[k] += v * (char.lvl - 1) end
	return a
end
function Grow.resetAttr(h)
	h.P:set("char/attr", baseAttr(h.char))
	h.P:set("char/attrPts", Balance.ATTR_PER_LEVEL * (h.char.lvl - 1))
end
function Grow.attrCost(lvl: number): number return if lvl <= Grow.FREE_RESPEC then 0 else floor(Balance.gold(lvl) * 90) end

---------------------------------------------------------------- древо
function Grow.alloc(h, list)
	local char = h.char
	if #list == 0 or #list > 60 then return false, "err_args" end
	if #list > char.passivePts then return false, "err_points" end
	-- сначала проверяем весь путь на копии
	local taken = table.clone(char.passive)
	for _, id in list do
		if type(id) ~= "string" or not Tree.canTake(taken, char.class, id) then return false, "err_path" end
		taken[id] = true
	end
	for _, id in list do h.P:set("char/passive/" .. id, true) end
	h.P:set("char/passivePts", char.passivePts - #list)
	Svc.Progress.max(h.player, "treePoints", Grow.allocated(h))
	Svc.Quest.event(h.player, { k = "act", id = "alloc", n = #list })
	Svc.Hero.rebuild(h)
	return true
end
function Grow.refundCost(h): number
	if h.char.lvl <= Grow.FREE_RESPEC or h.char.refund > 0 then return 0 end
	return floor(Balance.gold(h.char.lvl) * 14)
end
--- Вынимает камень древа: в рюкзак, а если нет места — в «потерянное».
local function popJewel(h, node: string)
	local it = h.char.jewels[node]
	if not it then return end
	h.P:set("char/jewels/" .. node, nil)
	if not Svc.Inv.add(h, it) then Svc.Loot.lose(h.P, it) end
end
function Grow.refund(h, id: string)
	local char = h.char
	if not char.passive[id] then return false, "err_args" end
	if not Tree.canDrop(char.passive, char.class, id) then return false, "err_link" end
	local cost = Grow.refundCost(h)
	if char.gold < cost then return false, "err_gold" end
	if cost > 0 then h.P:set("char/gold", char.gold - cost)
	elseif char.lvl > Grow.FREE_RESPEC then h.P:set("char/refund", char.refund - 1) end
	popJewel(h, id)
	h.P:set("char/passive/" .. id, nil)
	h.P:set("char/passivePts", char.passivePts + 1)
	Svc.Hero.rebuild(h)
	return true
end
--- Полный сброс древа и атрибутов (Часы возвращения).
function Grow.resetAll(h)
	local n = Grow.allocated(h)
	for node in table.clone(h.char.jewels) do popJewel(h, node) end
	h.P:set("char/passive", {})
	h.P:set("char/passivePts", h.char.passivePts + n)
	Grow.resetAttr(h)
	Svc.Hero.rebuild(h)
end
function Grow.jewel(h, node: string, ref: string?)
	local t = Tree.nodes[node]
	if not t or t.kind ~= "socket" or not h.char.passive[node] then return false, "err_slot" end
	if ref then
		local it, path, kind = Svc.Inv.at(h, ref)
		if not it or kind ~= "inv" or Items.base(it).slot ~= "jewel" then return false, "err_slot" end
		local ok, err = Svc.Inv.canUse(h, it)
		if not ok then return false, err end
		local old = h.char.jewels[node]
		h.P:set(path, old)
		h.P:set("char/jewels/" .. node, it)
	else
		if not h.char.jewels[node] then return false, "err_item" end
		if not Svc.Inv.free(h) then return false, "err_full" end
		popJewel(h, node)
	end
	Svc.Hero.rebuild(h)
	return true
end

---------------------------------------------------------------- подкласс
function Grow.choose(h, id: string)
	local a, char = Data.ascendancies[id], h.char
	if not a or a.class ~= char.class then return false, "err_args" end
	if char.ascDone < 1 then return false, "err_reqs" end
	if char.asc == id then return false, "err_known" end
	if char.asc then
		-- смена пути: очки возвращаются за золото
		local cost = Grow.ascCost(char.lvl)
		if char.gold < cost then return false, "err_gold" end
		h.P:set("char/gold", char.gold - cost)
	end
	h.P:set("char/ascNodes", {})
	h.P:set("char/ascPts", char.ascDone * 2)
	h.P:set("char/asc", id)
	h.player:SetAttribute("Asc", id)
	Svc.Hero.rebuild(h)
	Svc.Session.summary(h)
	return true
end
function Grow.ascCost(lvl: number): number return floor(Balance.gold(lvl) * 220) end
function Grow.ascAlloc(h, key: string)
	local char = h.char
	local b, j = string.match(key, "^([123])_([1234])$")
	if not b or not char.asc then return false, "err_args" end
	if char.ascNodes[key] then return false, "err_known" end
	if char.ascPts < 1 then return false, "err_points" end
	if j ~= "1" and not char.ascNodes[`{b}_{tonumber(j) - 1}`] then return false, "err_path" end
	h.P:set("char/ascNodes/" .. key, true)
	h.P:set("char/ascPts", char.ascPts - 1)
	Svc.Hero.rebuild(h)
	return true
end
function Grow.ascReset(h)
	local char = h.char
	if not char.asc then return false, "err_args" end
	local cost = Grow.ascCost(char.lvl)
	if char.gold < cost then return false, "err_gold" end
	h.P:set("char/gold", char.gold - cost)
	h.P:set("char/ascNodes", {})
	h.P:set("char/ascPts", char.ascDone * 2)
	Svc.Hero.rebuild(h)
	return true
end
--- Испытание пройдено: n — какое по счёту (1..4).
function Grow.trialDone(h, n: number)
	if h.char.ascDone >= n then return false end
	h.P:set("char/ascDone", n)
	h.P:set("char/ascPts", h.char.ascPts + 2)
	Svc.Progress.max(h.player, "trials", n)
	Svc.Quest.event(h.player, { k = "asc", n = n })
	return true
end

---------------------------------------------------------------- навыки
--- Цена урока у Орсина и уровень, с которого он доступен.
function Grow.lesson(char, sk): (number, number)
	local native = sk.class == char.class
	local lvl = if native then sk.lvl elseif sk.ult then max(60, sk.lvl + 10) else sk.lvl + 4
	local cost = floor(Balance.itemValue(max(4, sk.lvl)) * (if sk.ult then 60 elseif native then 10 else 22))
	return cost, lvl
end
function Grow.learn(h, id: string)
	local sk = Data.skills[id]
	if not sk or sk.hid or not sk.class then return false, "err_args" end
	if h.char.skills[id] then return false, "err_known" end
	if not Svc.World.nearNpc(h, "skills") then return false, "err_far" end
	local cost, lvl = Grow.lesson(h.char, sk)
	if h.char.lvl < lvl then return false, "err_level" end
	if h.char.gold < cost then return false, "err_gold" end
	h.P:set("char/gold", h.char.gold - cost)
	h.P:set("char/skills/" .. id, { lvl = 1, xp = 0, runes = {} })
	return true
end
--- Начисляет готовый опыт навыку.
function Grow.addSkillXp(h, id: string, xp: number)
	local s = h.char.skills[id]
	if not s or s.lvl >= Balance.SKILL_MAX then return end
	local v, lvl = s.xp + xp, s.lvl
	while lvl < Balance.SKILL_MAX and v >= Balance.skillXp(lvl) do
		v -= Balance.skillXp(lvl)
		lvl += 1
	end
	if lvl >= Balance.SKILL_MAX then v = 0 end
	s.xp = floor(v)
	if lvl > s.lvl then
		s.lvl = lvl
		h.P:touch("char/skills/" .. id, s)
		h.calcs = {}
		Net.fire(h.player, "SkillUp", id, lvl)
		if lvl >= Balance.SKILL_MAX then Svc.Progress.add(h.player, "skills20", 1) end
	else
		-- мелкие прибавки отправляем пачкой (Grow.start)
		h.skDirty = h.skDirty or {}
		h.skDirty[id] = true
	end
end
--- Практика: k — «вес» применения (навыки с долгой перезарядкой учат больше).
function Grow.skillXp(h, id: string, k: number)
	Grow.addSkillXp(h, id, k * (6 + h.lvl * 0.8) * (1 + (h.sheet.add.skill_xp or 0) / 100))
end
function Grow.bar(h, slot: number, id: string?)
	local char = h.char
	if slot < 1 or slot > 6 then return false, "err_slot" end
	if id then
		local sk = Data.skills[id]
		if not sk or not char.skills[id] then return false, "err_args" end
		if (sk.ult == true) ~= (slot == 6) then return false, "err_slot" end
		-- уже на панели: меняем местами
		for i = 1, 6 do
			if char.bar[tostring(i)] == id and i ~= slot then
				h.P:set("char/bar/" .. i, char.bar[tostring(slot)])
				break
			end
		end
	end
	local old = char.bar[tostring(slot)]
	if old and old ~= id and h.auras[old] then
		-- убрали ауру с панели — она гаснет
		h.auras[old] = nil
		Svc.Hero.buffsChanged(h)
	end
	h.P:set("char/bar/" .. slot, id)
	return true
end
function Grow.rune(h, id: string, slot: number, stack: string?)
	local sk, s = Data.skills[id], h.char.skills[id]
	if not sk or not s then return false, "err_args" end
	if slot < 1 or slot > SkillCalc.runeSlots(s.lvl) then return false, "err_slot" end
	local key = tostring(slot)
	if stack then
		local r = Items.parseRune(stack)
		if not r or not SkillCalc.runeFits(r, sk) then return false, "err_rune" end
		for i, x in s.runes do
			if i ~= key then
				local o = Items.parseRune(x)
				if o and o.id == r.id then return false, "err_known" end
			end
		end
		if not h.P:take(stack, 1) then return false, "err_mats" end
	elseif not s.runes[key] then return false, "err_args" end
	if s.runes[key] then h.P:give(s.runes[key], 1) end
	h.P:set(`char/skills/{id}/runes/{key}`, stack)
	h.calcs = {}
	if h.auras[id] then Svc.Hero.buffsChanged(h) end
	if stack then Svc.Quest.event(h.player, { k = "act", id = "rune", n = 1 }) end
	return true
end

---------------------------------------------------------------- зелья
--- Цена следующего уровня зелья (или открытия): золото, материалы, нужный уровень героя.
function Grow.flaskCost(id: string, cur: number): (number, any, number)
	local d = Data.flasks[id]
	local n = cur + 1
	local lvl = max(d.lvl, (n - 1) * 7)
	local bag: any = { moonherb = 2 + n * 2 }
	if n >= 4 then bag.ichor = n end
	if n >= 6 then bag.frost_salt = n - 3 end
	if n >= 8 then bag.ember_ash = n - 4 end
	return floor(Balance.itemValue(max(2, lvl)) * (5 + n)), bag, lvl
end
function Grow.flaskUp(h, id: string)
	if not Data.flasks[id] then return false, "err_args" end
	if not Svc.World.nearNpc(h, "alchemy") then return false, "err_far" end
	local cur = h.char.flaskLvl[id] or 0
	if cur >= 10 then return false, "err_max" end
	local gold, bag, lvl = Grow.flaskCost(id, cur)
	if h.char.lvl < lvl then return false, "err_level" end
	if h.char.gold < gold then return false, "err_gold" end
	if not h.P:has(bag) then return false, "err_mats" end
	h.P:set("char/gold", h.char.gold - gold)
	for k, n in bag do h.P:take(k, n) end
	h.P:set("char/flaskLvl/" .. id, cur + 1)
	if cur == 0 then
		-- новое зелье сразу на пояс, если есть место
		for i = 1, 4 do
			if not h.char.flasks[tostring(i)] then
				h.P:set("char/flasks/" .. i, { id = id, ch = Svc.Hero.flaskMax(1) })
				break
			end
		end
	end
	return true
end
function Grow.flaskSet(h, slot: number, id: string?)
	local fl = h.char.flasks
	if slot < 1 or slot > 4 then return false, "err_slot" end
	if Svc.Hero.fighting(h) then return false, "err_combat" end
	if id then
		if not h.char.flaskLvl[id] then return false, "err_known" end
		for i = 1, 4 do
			local f = fl[tostring(i)]
			if f and f.id == id then
				if i ~= slot then
					local other = fl[tostring(slot)]
					h.P:set("char/flasks/" .. i, other)
					h.P:set("char/flasks/" .. slot, f)
				end
				return true
			end
		end
		h.P:set("char/flasks/" .. slot, { id = id, ch = 0 })
	else h.P:set("char/flasks/" .. slot, nil) end
	return true
end

---------------------------------------------------------------- запросы
local function guard(fn)
	return function(player, ...)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		return fn(h, ...)
	end
end
function Grow.init()
	Net.handle("Char.attr", { "string", "int" }, 8, guard(Grow.attr))
	Net.handle("Char.respecAttr", {}, 1, guard(function(h)
		local cost = Grow.attrCost(h.char.lvl)
		if h.char.gold < cost then return false, "err_gold" end
		h.P:set("char/gold", h.char.gold - cost)
		Grow.resetAttr(h)
		Svc.Hero.rebuild(h)
		return true
	end))
	Net.handle("Tree.alloc", { "table" }, 6, guard(Grow.alloc))
	Net.handle("Tree.refund", { "string" }, 8, guard(Grow.refund))
	Net.handle("Tree.jewel", { "string", "string?" }, 5, guard(Grow.jewel))
	Net.handle("Asc.choose", { "string" }, 2, guard(Grow.choose))
	Net.handle("Asc.alloc", { "string" }, 5, guard(Grow.ascAlloc))
	Net.handle("Asc.reset", {}, 1, guard(Grow.ascReset))
	Net.handle("Skill.learn", { "string" }, 4, guard(Grow.learn))
	Net.handle("Skill.bar", { "int", "string?" }, 8, guard(Grow.bar))
	Net.handle("Skill.rune", { "string", "int", "string?" }, 8, guard(Grow.rune))
	Net.handle("Flask.up", { "string" }, 4, guard(Grow.flaskUp))
	Net.handle("Flask.set", { "int", "string?" }, 6, guard(Grow.flaskSet))
end
function Grow.start()
	Svc.Clock.every(1.5, function()
		for _, h in Svc.Hero.of do
			if h.skDirty then
				for id in h.skDirty do
					local s = h.char.skills[id]
					if s then h.P:touch(`char/skills/{id}/xp`, s.xp) end
				end
				h.skDirty = nil
			end
		end
	end)
end
return Grow
