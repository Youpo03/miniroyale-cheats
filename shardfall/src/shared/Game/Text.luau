--!nonstrict
--[[ Превращает числа в читаемый текст: свойства, подсказки предметов, навыков, самоцветов. Язык — Loc.lang.
Строка подсказки: {t = текст, c = цвет hex, k = вид: head sub stat base affix gem power line set flavor req space, ...} ]]
local Data = require(script.Parent.Parent.Data)
local Loc = require(script.Parent.Parent.Core.Loc)
local Format = require(script.Parent.Parent.Core.Format)
local Items = require(script.Parent.Items)
local SkillCalc = require(script.Parent.SkillCalc)

local Text = {}
local Balance = Data.Balance
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local STATS = Data.stats

local COLOR = { base = "c8c8d2", affix = "8fb4ff", gem = "9ff0c8", power = "ffb45a", dim = "8a8a96", bad = "ff6a5a", good = "7fe07f", white = "f2ede2", gold = "ffd98a", gift = "d79bff", corrupt = "e0405a" }
Text.COLOR = COLOR
Text.ELEM = { phys = "d8d0c4", fire = "ff7a3a", cold = "78c8ff", light = "ffe25a", void = "b46aff" }

local function num(v: number): string return if math.abs(v) >= 1000 then Format.int(v) else Format.num(v, 1) end
Text.num = num

--- Свойство словами: Text.stat("life", 25) -> "+25 к максимуму здоровья"
function Text.stat(id: string, v: number?): string
	local d = STATS[id]
	if not d then return id end
	local s = Loc.t(d)
	if d.agg == "flag" or v == nil then return s end
	local a = math.abs(v)
	if v < 0 then
		local n1, n2
		s, n1 = string.gsub(s, "increased", "reduced")
		s, n2 = string.gsub(s, "увеличение", "уменьшение")
		if n1 + n2 == 0 and string.find(s, "{v}", 1, true) then
			if string.find(s, " more ", 1, true) then s = string.gsub(s, " more ", " less ")
			elseif string.find(s, " less ", 1, true) then s = string.gsub(s, " less ", " more ") end
			if string.find(s, "больше", 1, true) then s = string.gsub(s, "больше", "меньше")
			elseif string.find(s, "меньше", 1, true) then s = string.gsub(s, "меньше", "больше") end
			if id == "life_regen_pct" or id == "life_regen" then s = L("Lose {v}% of Life per second", "Теряет {v}% здоровья в секунду") end
		end
	end
	s = string.gsub(s, "{%+}", (if v < 0 then "-" else "+") .. num(a))
	return (string.gsub(s, "{v}", num(a)))
end
function Text.mods(mods)
	local out = {}
	for _, m in mods do table.insert(out, Text.stat(m[1], m[2])) end
	return out
end

--- Текст с подстановкой силы легендарного эффекта.
function Text.power(p, v: number): string return (string.gsub(Loc.t(p.desc), "{v}", num(v))) end

function Text.dmgRange(a: number, b: number): string return num(math.floor(a + 0.5)) .. "–" .. num(math.floor(b + 0.5)) end

local ELEMNAME = { phys = { en = "Physical", ru = "Физический" }, fire = { en = "Fire", ru = "Огонь" }, cold = { en = "Cold", ru = "Холод" }, light = { en = "Lightning", ru = "Молния" }, void = { en = "Void", ru = "Пустота" } }
Text.elemName = function(t) return Loc.t(ELEMNAME[t]) end

local CAT = {
	sword = { "One-Handed Sword", "Одноручный меч" }, axe = { "One-Handed Axe", "Одноручный топор" }, mace = { "Mace", "Булава" }, dagger = { "Dagger", "Кинжал" }, wand = { "Wand", "Жезл" },
	greatsword = { "Two-Handed Sword", "Двуручный меч" }, greataxe = { "Two-Handed Axe", "Двуручный топор" }, hammer = { "Two-Handed Hammer", "Двуручный молот" }, spear = { "Spear", "Копьё" }, scythe = { "Scythe", "Коса" }, staff = { "Staff", "Посох" }, bow = { "Bow", "Лук" },
	shield = { "Shield", "Щит" }, tome = { "Tome", "Гримуар" }, quiver = { "Quiver", "Колчан" }, helm = { "Helmet", "Шлем" }, chest = { "Chest Armour", "Нагрудник" }, gloves = { "Gloves", "Перчатки" }, boots = { "Boots", "Сапоги" },
	belt = { "Belt", "Пояс" }, cloak = { "Cloak", "Плащ" }, amulet = { "Amulet", "Амулет" }, ring = { "Ring", "Кольцо" }, relic = { "Relic", "Реликвия" }, jewel = { "Tree Jewel", "Самоцвет древа" },
}
function Text.kind(b): string
	local c = CAT[b.kind] or CAT[b.slot]
	return if c then L(c[1], c[2]) else b.kind
end

--- Название самоцвета: "Мутный рубин"
function Text.gemName(s: string): string
	local g, cut = Items.parseGem(s)
	if not g then return "?" end
	local c = Data.gemCuts[cut]
	if Loc.lang == "ru" then return if c.ru == "Осколок" then "Осколок " .. g.ruGen else c.ru .. " " .. g.ru end
	return c.en .. " " .. g.en
end
function Text.gemLines(s: string)
	local g, cut = Items.parseGem(s)
	local t = g.tiers[cut]
	return {
		{ L("Weapon", "Оружие"), Text.stat(t.w[1], t.w[2]) },
		{ L("Armour, shield, cloak, belt", "Доспех, щит, плащ, пояс"), Text.stat(t.a[1], t.a[2]) },
		{ L("Jewellery, relic, tome", "Украшения, реликвия, гримуар"), Text.stat(t.j[1], t.j[2]) },
	}
end

--- Полная подсказка предмета. opt = {char=, sheet=, equip= (для комплектов), detail = показывать разброс}
function Text.item(item, opt)
	opt = opt or {}
	local out = {}
	local b = Items.base(item)
	local function add(k, t, c, extra)
		local e = extra or {}
		e.k, e.t, e.c = k, t, c
		table.insert(out, e)
	end
	local rar = Balance.RARITY[item.r]
	add("head", Items.name(item) .. (if (item.up or 0) > 0 then " +" .. item.up else ""), rar.color)
	add("sub", Loc.t(rar.name) .. " · " .. Text.kind(b), rar.color)
	local c = Items.computed(item)
	if c.phys then
		add("big", L("Damage per second", "Урон в секунду"), COLOR.white, { v = num(math.floor(c.dps + 0.5)) })
		if c.phys[2] > 0 then add("base", L("Physical Damage", "Физический урон") .. ": " .. Text.dmgRange(c.phys[1], c.phys[2]), COLOR.base) end
		for _, t in { "fire", "cold", "light", "void" } do
			local v = c.elem[t]
			if v and v > 0 then add("base", Text.elemName(t) .. ": +" .. num(math.floor(v + 0.5)), Text.ELEM[t]) end
		end
		add("base", L("Attacks per second", "Атак в секунду") .. ": " .. Format.num(c.aps, 2) .. "   " .. L("Crit", "Крит") .. ": " .. Format.num(c.crit, 1) .. "%", COLOR.base)
		if c.spell then add("base", L("Spell Power", "Сила заклинаний") .. ": " .. math.floor(c.spell * 100 + 0.5) .. "%", "b8a0ff") end
	end
	for _, k in { "armour", "evasion", "barrier" } do
		local v = c.def[k]
		if v and v > 0 then add("base", Loc.t(k) .. ": " .. num(math.floor(v + 0.5)), COLOR.base) end
	end
	if (item.q or 0) > 0 then add("base", L("Quality", "Качество") .. ": +" .. item.q .. "%", COLOR.dim) end
	-- свойства основы
	local groups = { im = {}, u = {}, a = {}, e = {} }
	Items.each(item, function(st, v, src, lo, hi, tier, index, aff)
		if groups[src] then table.insert(groups[src], { st, v, lo, hi, tier, index, aff }) end
	end)
	local function line(k, g, color)
		local t = Text.stat(g[1], g[2])
		local range = if g[3] and g[4] and g[3] ~= g[4] then "[" .. num(g[3]) .. "–" .. num(g[4]) .. "]" else nil
		local q = if g[3] and g[4] and g[4] ~= g[3] then math.clamp((g[2] - g[3]) / (g[4] - g[3]), 0, 1) else nil
		add(k, t, color, { range = range, tier = g[5], q = q, index = g[6], sealed = g[6] ~= nil and item.sl == g[6] or nil })
	end
	if groups.im[1] then add("line") for _, g in groups.im do line("stat", g, "b8c4d8") end end
	if groups.u[1] or groups.a[1] then add("line") end
	for _, g in groups.u do line("stat", g, "ffcf8a") end
	-- составные свойства (один слот свойства — две характеристики) выводятся подряд
	for _, g in groups.a do line("affix", g, COLOR.affix) end
	local p, v = Items.power(item)
	if p then
		add("line")
		add("power", Loc.t(p.name), COLOR.power)
		add("powertext", Text.power(p, v), "ffd9a8")
	end
	for _, g in groups.e do add("affix", Text.stat(g[1], g[2]), COLOR.gift, { gift = true }) end
	-- гнёзда
	if item.s and #item.s > 0 then
		add("line")
		for i, s in item.s do
			local gem, cut = Items.parseGem(s)
			if gem then
				local m = Items.gemMod(b, gem, cut)
				add("gem", Text.stat(m[1], m[2]), COLOR.gem, { gem = s, i = i })
			else add("gem", L("Empty socket", "Пустое гнездо"), COLOR.dim, { i = i }) end
		end
	end
	-- комплект
	local sp = Items.setPiece(item)
	if sp then
		local set = sp.set
		local have = {}
		for _, slot in Data.EQUIP_SLOTS do
			local it = opt.equip and opt.equip[slot]
			local q = it and Items.setPiece(it)
			if q and q.set == set then have[q.index] = true end
		end
		local n = 0
		for _ in have do n += 1 end
		add("line")
		add("set", Loc.t(set.name) .. " (" .. n .. "/" .. #set.pieces .. ")", "8ef0a0")
		for i, pc in set.pieces do add("setpiece", Loc.t(pc.name), if have[i] then "b8f0c0" else COLOR.dim) end
		for k = 2, #set.pieces do
			if set.bonus[k] then
				for _, m in set.bonus[k] do add("setbonus", "(" .. k .. ") " .. Text.stat(m[1], m[2]), if n >= k then "8ef0a0" else COLOR.dim) end
			end
		end
	end
	local u = Items.unique(item)
	if u and u.lore then
		add("line")
		add("flavor", Loc.t(u.lore), "c89a6a")
	end
	-- требования
	local req = Items.req(item)
	local parts, bad = {}, false
	local char, sheet = opt.char, opt.sheet
	add("line")
	if req.lvl and req.lvl > 1 then
		local low = char ~= nil and char.lvl < req.lvl
		add("req", L("Requires level", "Требуется уровень") .. " " .. req.lvl, if low then COLOR.bad else COLOR.dim)
	end
	for _, k in { "str", "dex", "int" } do
		if (req[k] or 0) > 0 then
			table.insert(parts, Loc.t(k) .. " " .. req[k])
			if sheet and sheet[k] < req[k] then bad = true end
		end
	end
	if parts[1] then add("req", table.concat(parts, " · "), if bad then COLOR.bad else COLOR.dim) end
	add("req", L("Item level", "Уровень предмета") .. " " .. item.il .. "   " .. L("Power", "Сила") .. " " .. Items.score(item), COLOR.dim)
	if item.c then add("sub", L("Corrupted by the Abyss", "Осквернено Бездной"), COLOR.corrupt) end
	if item.bd then add("sub", L("Bound to you", "Привязано к вам"), COLOR.dim) end
	return out
end

---------------------------------------------------------------- навыки
local TYPE = {
	melee = { "Strike", "Удар" }, slam = { "Slam", "Удар по земле" }, proj = { "Projectile", "Снаряд" }, nova = { "Nova", "Волна вокруг" }, target = { "Area", "По области" }, zone = { "Ground", "Зона на земле" }, chain = { "Chain", "Цепь" },
	beam = { "Channelled beam", "Поддерживаемый луч" }, dash = { "Dash", "Рывок" }, leap = { "Leap", "Прыжок" }, blink = { "Blink", "Перемещение" }, buff = { "Buff", "Усиление" }, summon = { "Summon", "Призыв" }, totem = { "Totem", "Тотем" }, trap = { "Trap", "Ловушка" },
	spin = { "Channelled spin", "Вращение" }, orbit = { "Orbiting", "Вокруг героя" }, curse = { "Curse", "Проклятие" }, heal = { "Healing", "Исцеление" }, flicker = { "Series of strikes", "Серия бросков" },
}
Text.TAGS = {
	attack = { "Attack", "Атака" }, spell = { "Spell", "Чары" }, melee = { "Melee", "Ближний" }, proj = { "Projectile", "Снаряд" }, area = { "Area", "Область" }, dot = { "Over time", "Периодический" }, phys = { "Physical", "Физический" }, fire = { "Fire", "Огонь" }, cold = { "Cold", "Холод" }, light = { "Lightning", "Молния" }, void = { "Void", "Пустота" },
	minion = { "Minion", "Приспешник" }, totem = { "Totem", "Тотем" }, trap = { "Trap", "Ловушка" }, aura = { "Aura", "Аура" }, buff = { "Buff", "Усиление" }, curse = { "Curse", "Проклятие" }, move = { "Movement", "Передвижение" }, channel = { "Channelling", "Поддержание" }, guard = { "Guard", "Защита" }, heal = { "Heal", "Исцеление" }, shout = { "Shout", "Клич" }, ultimate = { "Ultimate", "Высший" }, basic = { "Basic", "Основной" },
}
function Text.tag(t: string): string
	local v = Text.TAGS[t]
	return if v then L(v[1], v[2]) else t
end
function Text.tags(sk): string
	local o = {}
	for _, t in sk.tags do if Text.TAGS[t] then table.insert(o, Text.tag(t)) end end
	return table.concat(o, " · ")
end

--- Строки с числами навыка (расчёт SkillCalc.get).
function Text.skill(c)
	local sk = c.sk
	local out = {}
	local function add(name, val, color) table.insert(out, { name, val, color }) end
	add(L("Type", "Вид"), L(TYPE[sk.type][1], TYPE[sk.type][2]))
	if c.sum > 0 then
		add(if c.isMinion then L("Minion hit", "Удар приспешника") else L("Hit damage", "Урон удара"), num(math.floor(c.sum + 0.5)) .. (if (c.hits or 1) > 1 then " × " .. c.hits else ""), COLOR.white)
		for _, t in Data.DAMAGE_TYPES do
			if c.dmg[t] > c.sum * 0.02 and c.dmg[t] < c.sum * 0.98 then add("   " .. Text.elemName(t), num(math.floor(c.dmg[t] + 0.5)), Text.ELEM[t]) end
		end
		add(L("Damage per second", "Урон в секунду"), "≈ " .. Format.short(SkillCalc.dps(c)), COLOR.gold)
		if not c.isMinion then add(L("Critical chance", "Шанс крита"), Format.num(c.crit, 1) .. "%  ×" .. Format.num(c.critMult, 2)) end
	end
	if c.mana > 0 then add(L("Mana cost", "Расход маны"), tostring(c.mana), "7ab0ff") end
	if c.reserve then add(L("Reserves mana", "Занимает маны"), c.reserve .. "%", "7ab0ff") end
	if c.cd > 0 then add(L("Cooldown", "Перезарядка"), Format.num(c.cd, 1) .. L(" s", " с")) end
	if sk.type ~= "buff" then add(L("Use time", "Время применения"), Format.num(c.cast, 2) .. L(" s", " с")) end
	if sk.type == "proj" or sk.type == "summon" then if c.n > 1 then add(if sk.type == "proj" then L("Projectiles", "Снаряды") else L("Summons", "Призывает"), tostring(c.n)) end end
	if c.max then add(L("Maximum active", "Одновременно"), tostring(c.max)) end
	if c.pierce > 0 and c.pierce < 50 then add(L("Pierces", "Пробивает"), tostring(c.pierce)) end
	if c.chain > 0 then add(L("Chains", "Отскоков"), tostring(c.chain)) end
	if c.r and sk.type ~= "proj" and sk.type ~= "totem" then add(L("Radius", "Радиус"), Format.num(c.r, 1)) end
	if c.boom then add(L("Blast radius", "Радиус взрыва"), Format.num(c.boom, 1)) end
	if c.dur then add(L("Duration", "Длительность"), Format.num(c.dur, 1) .. L(" s", " с")) end
	if c.pct then add(L("Heals", "Исцеляет"), Format.num(c.pct, 1) .. "%", COLOR.good) end
	if c.barrierPct then add(L("Barrier", "Барьер"), Format.num(c.barrierPct, 1) .. "% " .. L("of Life", "здоровья"), "8ad8ff") end
	for _, e in { { "ignite", "fire", "Ignite", "Поджог" }, { "freeze", "cold", "Freeze", "Заморозка" }, { "shock", "light", "Shock", "Шок" }, { "bleed", "phys", "Bleed", "Кровотечение" }, { "poison", "void", "Poison", "Яд" }, { "stun", "phys", "Stun", "Оглушение" } } do
		local v = c.ail[e[1]]
		if v > 0 and c.sum > 0 then add(L(e[3], e[4]), math.min(100, math.floor(v + 0.5)) .. "%", Text.ELEM[e[2]]) end
	end
	for _, m in c.mods or {} do table.insert(out, { Text.stat(m[1], m[2]), nil, COLOR.affix }) end
	return out
end

--- Строки руны на ступени.
function Text.rune(r, tier: number)
	local out = {}
	for _, m in r.mods do
		local v = SkillCalc.runeVal(m, tier)
		if v ~= 0 then table.insert(out, Text.stat(m[1], v)) end
	end
	if r.cost ~= 1 then table.insert(out, L("Mana cost", "Расход маны") .. " ×" .. Format.num(r.cost, 2)) end
	return out
end
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
Text.ROMAN = ROMAN
--- Имя и цвет для любой награды стопкой: материал, самоцвет "gem:ruby:3", руна "rune:might:2"
function Text.stack(id: string): (string, string)
	local m = Data.materials[id]
	if m then return Loc.t(m.name), m.color end
	local g, cut = Items.parseGem(id)
	if g then return Text.gemName(id), g.color end
	local r, t = Items.parseRune(id)
	if r then return L("Rune: ", "Руна: ") .. Loc.t(r.name) .. " " .. ROMAN[t], r.color end
	return id, "ffffff"
end

return Text
