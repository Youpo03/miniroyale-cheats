--!nonstrict
--[[ Предметы: создание, разбор свойств, имя, цена. Общий для сервера и клиента.
Сохранённый вид: {id, b=основа, il=уровень, r=редкость 1..6, im={броски врождённых 0..1}, a={{id,ступень,бросок}}, up=улучшение, q=качество,
s={"ruby:3",""}=гнёзда, u=уникальный, ur={броски}, st="комплект/номер", lp={сила,бросок}, e={стат,знач}=дар Бездны, c=осквернён, sl=номер запечатанного свойства, lk=замок, n=зерно имени} ]]
local Data = require(script.Parent.Parent.Data)
local Loc = require(script.Parent.Parent.Core.Loc)
local Util = require(script.Parent.Parent.Core.Util)
local Balance = Data.Balance

local Items = {}

local BIG = { chest = true, main = true }
local HAS_SOCKETS = { main = true, off = true, helm = true, chest = true, gloves = true, boots = true, belt = true, cloak = true, amulet = true, ring = true, relic = true }

function Items.base(item) return Data.bases[item.b] end
function Items.unique(item) return item.u and Data.uniques[item.u] or nil end
function Items.setPiece(item) return item.st and Data.setPieces[item.st] or nil end

--- В какие ячейки снаряжения подходит предмет.
function Items.slotsFor(base): { string }
	if base.slot == "ring" then return { "ring1", "ring2" } end
	if base.slot == "main" and base.hands == 1 and not base.caster then return { "main", "off" } end
	if base.slot == "main" and base.kind == "wand" then return { "main", "off" } end
	return { base.slot }
end

function Items.maxSockets(item): number
	local b = Items.base(item)
	if not HAS_SOCKETS[b.slot] then return 0 end
	if b.slot == "ring" or b.slot == "amulet" or b.slot == "relic" or b.slot == "belt" or b.slot == "cloak" then return if item.il >= 40 and b.slot ~= "ring" then 2 else 1 end
	return Balance.maxSockets(item.il, BIG[b.slot] or false)
end

---------------------------------------------------------------- создание
--- Вес основы при выпадении: чем ближе уровень основы к уровню предмета, тем чаще.
local function baseWeight(b, il: number): number
	if b.lvl > il then return 0 end
	if b.cat == "trinket" or b.cat == "jewel" then return 1 / (1 + (il - b.lvl) * 0.03) end
	local d = il - b.lvl
	return if d <= 10 then 10 elseif d <= 20 then 2.5 else 0.25
end

local SLOT_W = { main = 26, off = 9, helm = 11, chest = 11, gloves = 11, boots = 11, belt = 6, cloak = 6, amulet = 4.5, ring = 8, relic = 2.5, jewel = 2.5 }
local GROUPS = {
	weapon = function(b) return b.cat == "weapon" end, armour = function(b) return b.cat == "armour" end,
	jewelry = function(b) return b.slot == "ring" or b.slot == "amulet" or b.slot == "relic" end, any = function() return true end,
}

--- Подбирает основу. want — вид, ячейка или группа (weapon armour jewelry any); class — приоритет подходящих классу вещей.
function Items.pickBase(rng, il: number, want: string?, class: string?)
	local test = GROUPS[want or "any"] or function(b) return b.slot == want or b.kind == want end
	local list = {}
	local affinity = class and Items.AFFINITY[class]
	for _, b in Data.list.bases do
		if b.lvl <= il and test(b) then
			local w = baseWeight(b, il)
			if w > 0 then
				if affinity then w *= affinity[b.kind] or (if b.cat == "trinket" or b.cat == "jewel" then 1 else 0.35) end
				list[#list + 1] = { b = b, w = w }
			end
		end
	end
	if #list == 0 then return nil end
	if want == nil or want == "any" or want == "armour" then -- сначала ячейка, потом основа: иначе украшения терялись бы в массе доспехов
		local slots = {}
		for _, e in list do slots[e.b.slot] = true end
		local sl = {}
		for s in slots do table.insert(sl, { s = s, w = SLOT_W[s] or 5 }) end
		table.sort(sl, function(a, b) return a.s < b.s end)
		local s = rng:weighted(sl, "w").s
		local f = {}
		for _, e in list do if e.b.slot == s then table.insert(f, e) end end
		list = f
	end
	return rng:weighted(list, "w").b
end
-- что чаще падает каждому классу
Items.AFFINITY = {
	warrior = { axe = 3, greataxe = 3, hammer = 3, greatsword = 2.5, mace = 2, sword = 1.5, shield = 2, plate = 3, scale = 1 },
	paladin = { mace = 3, hammer = 2, sword = 1.5, shield = 3, plate = 2, templar = 3, tome = 0.8 },
	mage = { staff = 3, wand = 3, tome = 3, cloth = 3, templar = 0.8, scythe = 1 },
	assassin = { dagger = 4, scythe = 2, sword = 1, leather = 2.5, shadow = 3, wand = 0.6 },
	ranger = { bow = 4, quiver = 3, spear = 1.5, leather = 3, scale = 1.2, shadow = 1 },
	blademaster = { sword = 3.5, greatsword = 2, dagger = 1.5, spear = 2.5, scale = 3, leather = 2, plate = 1 },
	wanderer = { sword = 1.5, wand = 1.5, staff = 1.5, spear = 1.5, scythe = 2, bow = 1.2, tome = 2, shield = 1, leather = 1.5, cloth = 1.5, plate = 1.5, templar = 2, shadow = 2, scale = 2 },
}

local function tierIndex(aff, il: number): number
	local t = 0
	for i, x in aff.tiers do if x[1] <= il then t = i end end
	return t
end

--- Случайная ступень: верхние редки, но возможны; quality сдвигает к лучшим.
function Items.rollTier(rng, aff, il: number, luck: number?): number
	local top = tierIndex(aff, il)
	if top <= 1 then return math.max(1, top) end
	local t = top
	local p = 0.42 - (luck or 0) * 0.12
	while t > 1 and rng:chance(p) do t -= 1 end
	return t
end

--- Добавляет случайное свойство. Возвращает true, если нашлось место.
function Items.addAffix(rng, item, luck: number?): boolean
	local b = Items.base(item)
	local pre, suf, have = 0, 0, {}
	for _, a in item.a do
		local d = Data.affixes[a[1]]
		have[a[1]] = true
		if d then if d.kind == "p" then pre += 1 else suf += 1 end end
	end
	local pool = {}
	for _, a in Data.affixList(b) do
		if not have[a.id] and a.tiers[1][1] <= item.il and (if a.kind == "p" then pre < 3 else suf < 3) then table.insert(pool, a) end
	end
	local a = rng:weighted(pool, "w")
	if not a then return false end
	table.insert(item.a, { a.id, Items.rollTier(rng, a, item.il, luck), Util.round(rng:float(), 3) })
	return true
end

function Items.maxAffixes(r: number): number
	return if r <= 1 then 0 elseif r == 2 then 2 elseif r == 3 then 4 elseif r == 4 then 5 elseif r == 5 then 5 else 6
end

local function powerFor(rng, base)
	local pool = {}
	for _, p in Data.list.powers do
		if p.on == "any" or (p.on == "weapon" and (base.cat == "weapon" or base.slot == "off" and base.kind ~= "shield")) or (p.on == "armour" and (base.cat == "armour" or base.kind == "shield" or base.slot == "belt" or base.slot == "cloak"))
			or (p.on == "jewelry" and (base.slot == "amulet" or base.slot == "ring" or base.slot == "relic")) then table.insert(pool, p) end
	end
	return rng:pick(pool)
end

--- Создаёт предмет. opts: il, r, base (id), want, class, unique (id), set ("id/n"), sockets (число), luck (0..1)
function Items.make(rng, opts)
	local il = math.max(1, math.floor(opts.il or 1))
	local uq = opts.unique and Data.uniques[opts.unique]
	local sp = opts.set and Data.setPieces[opts.set]
	local base = if uq then Data.bases[uq.base] elseif sp then sp.base elseif opts.base then Data.bases[opts.base] else Items.pickBase(rng, il, opts.want, opts.class)
	if not base then return nil end
	il = math.max(il, base.lvl)
	local item: any = { id = opts.id or Util.uid(), b = base.id, il = il, r = if uq then uq.r else opts.r or 1, a = {}, n = rng:int(1, 9999) }
	if base.imr and #base.imr > 0 then
		item.im = {}
		for i = 1, #base.imr do item.im[i] = Util.round(rng:float(), 2) end
	end
	if uq then
		item.u = uq.id
		item.ur = {}
		for i = 1, #uq.mods do item.ur[i] = Util.round(rng:float(), 2) end
		if uq.power then item.lp = { uq.power, Util.round(rng:float(), 2) } end
	else
		if sp then
			item.st = opts.set
			item.r = math.max(item.r, 4)
			item.ur = {}
			for i = 1, #sp.piece.mods do item.ur[i] = Util.round(rng:float(), 2) end
		end
		local range = Balance.RARITY[item.r].affixes
		local n = rng:int(range[1], range[2])
		if sp then n = math.max(2, n - 2) end
		for _ = 1, n do Items.addAffix(rng, item, opts.luck) end
		if item.r >= 5 and not sp then
			local p = powerFor(rng, base)
			if p then item.lp = { p.id, Util.round(rng:float(), 2) } end
		end
	end
	local maxS = Items.maxSockets(item)
	local n = opts.sockets
	if not n then
		n = 0
		local p = 0.22 + item.r * 0.05
		while n < maxS and rng:chance(p) do
			n += 1
			p *= 0.55
		end
	end
	if math.min(n, maxS) > 0 then
		item.s = {}
		for i = 1, math.min(n, maxS) do item.s[i] = "" end
	end
	return item
end

--- Редкость выпавшего предмета. magic — «увеличение редкости» в %, bonus — множитель источника (элита, босс).
function Items.rollRarity(rng, il: number, magic: number?, bonus: number?): number
	local m = (1 + (magic or 0) / 100) * (bonus or 1)
	local eff = 1 + (m - 1) * 0.75
	local w = {
		{ r = 1, w = 100 / math.max(1, m) ^ 0.8 }, { r = 2, w = 46 }, { r = 3, w = if il >= 3 then 13 * eff else 3 },
		{ r = 4, w = if il >= 10 then 2.6 * eff else 0 }, { r = 5, w = if il >= 16 then 0.34 * eff else 0 }, { r = 6, w = if il >= 55 then 0.03 * eff else 0 },
	}
	return rng:weighted(w, "w").r
end

--- Руны хранятся стопками "rune:<вид>:<ступень>".
function Items.runeId(kind: string, tier: number): string return "rune:" .. kind .. ":" .. tier end
function Items.parseRune(s: string)
	local k, t = string.match(s, "^rune:([%w_]+):(%d)$")
	local r = k and Data.runes[k]
	if not r then return nil, nil end
	return r, tonumber(t)
end

---------------------------------------------------------------- самоцветы
function Items.gemId(kind: string, cut: number): string return kind .. ":" .. cut end
function Items.parseGem(s: string)
	if not s or s == "" then return nil end
	local k, t = string.match(s, "^(%w+):(%d+)$")
	local g = k and Data.gems[k]
	local n = tonumber(t)
	if g and n and g.tiers[n] then return g, n end
	return nil
end
--- Что даёт камень в этом предмете.
function Items.gemMod(base, gem, cut: number)
	local t = gem.tiers[cut]
	if base.cat == "weapon" then return t.w end
	if base.cat == "armour" or base.kind == "shield" or base.slot == "belt" or base.slot == "cloak" then return t.a end
	return t.j
end

---------------------------------------------------------------- свойства
local function lerpRoll(lo: number, hi: number, roll: number): number
	local v = lo + (hi - lo) * roll
	if math.abs(hi) < 4 and (lo % 1 ~= 0 or hi % 1 ~= 0) then return Util.round(v, 1) end
	return Util.round(v)
end
Items.lerpRoll = lerpRoll

function Items.affixValue(a): (number, number, number)
	local d = Data.affixes[a[1]]
	if not d then return 0, 0, 0 end
	local t = d.tiers[a[2]] or d.tiers[1]
	return lerpRoll(t[2], t[3], a[3]), t[2], t[3]
end

--- Легендарная сила предмета: запись, значение.
function Items.power(item)
	if not item.lp then return nil end
	local p = Data.powers[item.lp[1]]
	if not p then return nil end
	return p, lerpRoll(p.lo, p.hi, item.lp[2])
end
local function subst(mods, v)
	local o = {}
	for _, m in mods or {} do table.insert(o, { m[1], if m[2] == "v" then v elseif m[2] == "-v" then -v else m[2] }) end
	return o
end
Items.subst = subst

--- Врождённое свойство с большим разбросом растёт с уровнем предмета, бросок решает остальное: иначе пояс новичка давал бы броню мастера.
local function implicit(b, m, il: number, roll: number): number
	if m[3] >= m[2] * 3 then roll = math.min(1, 0.85 * math.clamp((il - b.lvl) / math.max(20, 75 - b.lvl), 0, 1) + 0.15 * roll) end
	return lerpRoll(m[2], m[3], roll)
end
--- Все бонусы предмета по источникам: fn(стат, значение, источник)
function Items.each(item, fn)
	local b = Items.base(item)
	if not b then return end
	for _, m in b.im or {} do fn(m[1], m[2], "im") end
	for i, m in b.imr or {} do fn(m[1], implicit(b, m, item.il or 1, (item.im and item.im[i]) or 0.5), "im") end
	local uq, sp = Items.unique(item), Items.setPiece(item)
	local fixed = (uq and uq.mods) or (sp and sp.piece.mods)
	if fixed then for i, m in fixed do fn(m[1], lerpRoll(m[2], m[3], (item.ur and item.ur[i]) or 0.5), "u", m[2], m[3]) end end
	for i, a in item.a or {} do
		local d = Data.affixes[a[1]]
		if d then
			local v, lo, hi = Items.affixValue(a)
			for _, st in d.stats do fn(st, v, "a", lo, hi, a[2], i, d) end
		end
	end
	if item.s then
		for _, s in item.s do
			local g, cut = Items.parseGem(s)
			if g then
				local m = Items.gemMod(b, g, cut)
				fn(m[1], m[2], "g")
			end
		end
	end
	local p, v = Items.power(item)
	if p and p.mods then for _, m in subst(p.mods, v) do fn(m[1], m[2], "p") end end
	if item.e then fn(item.e[1], item.e[2], "e") end
end

local LOCAL = { l_phys = true, l_phys_inc = true, l_fire = true, l_cold = true, l_light = true, l_void = true, l_aspd = true, l_crit = true, l_def = true, l_def_inc = true }
Items.LOCAL = LOCAL

--- Основа растёт вместе с уровнем предмета до следующего яруса: меч 6 уровня заметно лучше такого же первого.
local function grown(b, il: number, curve): number
	if not b.top or il <= b.lvl then return 1 end
	return (curve(math.min(il, b.top)) / curve(b.lvl)) ^ 0.85
end
--- Итоговые свойства самого предмета с учётом улучшения, качества и местных свойств.
function Items.computed(item)
	local b = Items.base(item)
	local L = {}
	Items.each(item, function(st, v) if LOCAL[st] then L[st] = (L[st] or 0) + v end end)
	local up = Balance.upgradeMult(item.up or 0) * (1 + (item.q or 0) / 100)
	local out: any = { def = {}, up = up }
	if b.cat == "weapon" then
		local inc = 1 + (L.l_phys_inc or 0) / 100
		local add = L.l_phys or 0
		local g = grown(b, item.il, Balance.weaponDps)
		out.phys = { (b.dmg[1] * g + add * 0.8) * up * inc, (b.dmg[2] * g + add * 1.2) * up * inc }
		if b.caster then out.phys = { b.dmg[1] * g * up, b.dmg[2] * g * up } end
		out.elem = {}
		for _, t in { "fire", "cold", "light", "void" } do
			local v = L["l_" .. t]
			if v then out.elem[t] = v * (0.7 + 0.3 * up) end
		end
		out.aps = b.aps * (1 + (L.l_aspd or 0) / 100)
		out.crit = b.crit * (1 + (L.l_crit or 0) / 100)
		local total = (out.phys[1] + out.phys[2]) / 2
		for _, v in out.elem do total += v end
		out.avg = total
		out.dps = total * out.aps
		out.spell = if b.caster then up else nil -- жезлы и посохи: улучшение усиливает чары
	end
	local n = 0
	for _ in b.def or {} do n += 1 end
	for k, v in b.def or {} do
		local flat = (L.l_def or 0) / math.max(1, n) * (if k == "barrier" then 0.25 else 1)
		out.def[k] = (v * grown(b, item.il, if k == "barrier" then Balance.barrierVal else Balance.armourVal) + flat) * up * (1 + (L.l_def_inc or 0) / 100)
	end
	return out
end

---------------------------------------------------------------- требования, цена, оценка
function Items.req(item)
	local b = Items.base(item)
	local r = table.clone(b.req)
	local uq = Items.unique(item)
	if uq and uq.lvl then r.lvl = math.max(r.lvl or 1, uq.lvl) end
	-- хорошие свойства поднимают нужный уровень, но не выше уровня предмета
	local top = r.lvl or 1
	for _, a in item.a or {} do
		local d = Data.affixes[a[1]]
		if d then top = math.max(top, math.floor(d.tiers[a[2]][1] * 0.8)) end
	end
	r.lvl = math.max(1, math.min(top, math.max(r.lvl or 1, item.il)))
	return r
end

function Items.value(item): number
	local v = Balance.itemValue(item.il) * Balance.RARITY[item.r].value * (1 + (item.up or 0) * 0.15)
	local b = Items.base(item)
	if b.slot == "jewel" then v *= 1.5 end
	return math.max(1, math.floor(v))
end

-- вес характеристик для быстрой оценки «лучше/хуже»
local SCORE = {
	life = 0.6, mana = 0.35, barrier = 0.9, armour = 0.16, evasion = 0.16, str = 1.1, dex = 1.1, int = 1.1, vit = 1.6, attr_all = 4, res_fire = 1, res_cold = 1, res_light = 1, res_void = 1.1, res_elem = 2.8,
	crit_mult = 1.2, crit_inc = 0.8, aspd = 3.4, cspd = 3.4, mspd = 3, cdr = 3, life_inc = 6, dr = 9, leech = 14, proj_n = 45, lvl_all = 30, lvl_attack = 22, lvl_spell = 22, block = 3.5, add_phys = 1.3, add_fire = 1.1, add_cold = 1.1, add_light = 1.1, add_void = 1.3,
	life_regen = 1.2, life_regen_pct = 14, loh = 1.8, lok = 0.5, mok = 0.8, thorns = 0.2, rarity = 0.6, gold = 0.3, xp = 3, resmax_all = 22, pierce = 9, chain = 16, minion_n = 30, totem_n = 25, dmg_more = 8,
}
--- Число «мощи» предмета: для сортировки и стрелочек сравнения, не для боя.
function Items.score(item): number
	local b = Items.base(item)
	local c = Items.computed(item)
	local s = 0
	if c.dps then s += (if b.caster then Balance.weaponDps(b.lvl) * c.spell * (if b.hands == 2 then 1.6 else 1.05) + (c.avg - (c.phys[1] + c.phys[2]) / 2) * 0.8 else c.dps) * 1.9 / (if b.hands == 2 then 1.3 else 1) end
	for k, v in c.def do s += v * (if k == "barrier" then 0.9 else 0.32) end
	Items.each(item, function(st, v, src)
		if LOCAL[st] then return end
		local w = SCORE[st] or (if string.sub(st, -4) == "_inc" then 0.75 elseif string.sub(st, -5) == "_more" then 4 elseif string.sub(st, 1, 2) == "c_" then 0.45 else 0.6)
		s += v * w * (1 + item.il / 60)
	end)
	if item.lp then s *= 1.12 end
	return math.max(1, math.floor(s + 0.5))
end

---------------------------------------------------------------- имя
local GENDER = { m = "m", f = "f", n = "n", p = "p" }
local RARE_NAMES = {
	{ "Doom", "Рока" }, { "Storm", "Бури" }, { "Raven", "Ворона" }, { "Ash", "Пепла" }, { "Oath", "Клятвы" }, { "Dusk", "Сумерек" }, { "Wolf", "Волка" }, { "Dawn", "Рассвета" }, { "Bone", "Костей" }, { "Star", "Звезды" },
	{ "Grief", "Скорби" }, { "Fate", "Судьбы" }, { "Wrath", "Гнева" }, { "Winter", "Зимы" }, { "Blood", "Крови" }, { "Silence", "Тишины" }, { "Glory", "Славы" }, { "Echo", "Эха" }, { "King", "Короля" }, { "Abyss", "Бездны" },
}
local RARE_HEAD = {
	{ "Bane", "Проклятие" }, { "Whisper", "Шёпот" }, { "Call", "Зов" }, { "Edge", "Грань" }, { "Vow", "Обет" }, { "Song", "Песнь" }, { "Mark", "Знак" }, { "Heart", "Сердце" }, { "Shadow", "Тень" }, { "Grasp", "Хватка" },
	{ "Legacy", "Наследие" }, { "Ward", "Оберег" }, { "Fury", "Ярость" }, { "Memory", "Память" }, { "Promise", "Обещание" }, { "Breath", "Дыхание" },
}
local function cap(s: string): string
	local first = utf8.codepoint(s, 1)
	-- заглавная буква для русского и английского
	if first >= 1072 and first <= 1103 then first -= 32 elseif first == 1105 then first = 1025 elseif first >= 97 and first <= 122 then first -= 32 end
	local off = utf8.offset(s, 2) or (#s + 1)
	return utf8.char(first) .. string.sub(s, off)
end
Items.cap = cap

function Items.baseName(b, lang: string?): string
	local l = lang or Loc.lang
	if b.name then return Loc.t(b.name, l) end
	return cap(Loc.adj(b.adj, GENDER[b.noun.g], l) .. " " .. (if l == "ru" then b.noun.ru else b.noun.en))
end

function Items.name(item, lang: string?): string
	local l = lang or Loc.lang
	local b = Items.base(item)
	if not b then return "?" end
	local uq, sp = Items.unique(item), Items.setPiece(item)
	local s
	if uq then s = Loc.t(uq.name, l)
	elseif sp then s = Loc.t(sp.piece.name, l)
	elseif item.r >= 3 then
		local h, t = RARE_HEAD[item.n % #RARE_HEAD + 1], RARE_NAMES[item.n // 16 % #RARE_NAMES + 1]
		s = if l == "ru" then h[2] .. " " .. t[2] else t[1] .. " " .. h[1]
	else
		s = Items.baseName(b, l)
		local pre, suf
		for _, a in item.a or {} do
			local d = Data.affixes[a[1]]
			if d then if d.kind == "p" then pre = pre or d else suf = suf or d end end
		end
		if pre then
			local g = if b.noun then b.noun.g else "n"
			if l == "ru" then s = cap(Loc.adj(pre.name, if b.name then Items.trinketGender(b) else g, l)) .. " " .. string.gsub(s, "^" .. utf8.char(utf8.codepoint(s, 1)), function(c) return string.lower(c) == c and c or Items.lower(c) end) else s = pre.name.en .. " " .. s end
		end
		if suf then s ..= " " .. (if l == "ru" then suf.name.ru else suf.name.en) end
	end
	if (item.up or 0) > 0 then s ..= " +" .. item.up end
	return s
end
function Items.lower(c: string): string
	local p = utf8.codepoint(c, 1)
	if p >= 1040 and p <= 1071 then return utf8.char(p + 32) elseif p == 1025 then return "ё" end
	return string.lower(c)
end
-- род украшений по последнему существительному
local TG = { ["пояс"] = "m", ["кушак"] = "m", ["ремень"] = "m", ["плащ"] = "m", ["амулет"] = "m", ["медальон"] = "m", ["талисман"] = "m", ["око"] = "n", ["кольцо"] = "n", ["осколок"] = "m", ["идол"] = "m", ["часы"] = "p", ["чаша"] = "f", ["компас"] = "m", ["тотем"] = "m", ["зеркало"] = "n", ["обломок"] = "m", ["самоцвет"] = "m" }
function Items.trinketGender(b): string
	for w in string.gmatch(b.name.ru, "%S+") do
		local lw = Items.lower(string.sub(w, 1, (utf8.offset(w, 2) or 2) - 1)) .. string.sub(w, utf8.offset(w, 2) or 2)
		if TG[lw] then return TG[lw] end
	end
	return "m"
end

--- Внешний вид предмета для моделей: { b, r, u, st, up, tm, g = {["1"] = камень} }.
function Items.look(item)
	local gems
	for i, id in item.s or {} do
		if id ~= "" then
			gems = gems or {}
			gems[tostring(i)] = id
		end
	end
	return { b = item.b, r = item.r, u = item.u, st = item.st, up = item.up, tm = item.tm, g = gems }
end
function Items.color(item): Color3
	if item.u then return Color3.fromHex("d98a3a") end
	if item.st then return Color3.fromHex("4fd68a") end
	return Color3.fromHex(Balance.RARITY[item.r].color)
end

--- Цвет свечения предмета: самый сильный самоцвет или уникальный облик.
function Items.glow(item)
	local best, cut = nil, 0
	for _, s in item.s or {} do
		local g, c = Items.parseGem(s)
		if g and c > cut then best, cut = g, c end
	end
	if best then return best.color, cut end
	local uq = Items.unique(item)
	if uq and uq.look.glow then return uq.look.glow, 5 end
	return nil, 0
end

return Items
