--!nonstrict
--[[ Лист героя: складывает атрибуты, древо, подкласс, снаряжение, самоцветы, резонансы, комплекты, питомца, гильдию и эффекты.
Sheet.build(ctx) -> накопитель (дорого, при смене вещей); Sheet.finish(acc, buffs) -> готовый лист (дёшево, при смене эффектов).
ctx = { char=..., guildLvl=?, pet={id,lvl}? } ]]
local Data = require(script.Parent.Parent.Data)
local Items = require(script.Parent.Items)
local Tree = require(script.Parent.Tree)
local Balance = Data.Balance

local Sheet = {}
local STATS = Data.stats

local function newAcc() return { add = {}, more = {}, flags = {}, eff = {} } end
Sheet.newAcc = newAcc

--- Прибавляет один бонус к накопителю.
local function put(acc, st: string, v)
	local d = STATS[st]
	if not d then return end
	if d.agg == "add" then acc.add[st] = (acc.add[st] or 0) + v
	elseif d.agg == "more" then acc.more[st] = (acc.more[st] or 1) * (1 + v / 100)
	elseif d.agg == "max" then acc.add[st] = math.max(acc.add[st] or 0, v)
	else acc.flags[st] = true end
end
Sheet.put = put
local function putAll(acc, mods, mul: number?) for _, m in mods do put(acc, m[1], m[2] * (mul or 1)) end end
Sheet.putAll = putAll

--- Копия накопителя: в неё добавляют временные бонусы.
function Sheet.fork(acc) return { add = table.clone(acc.add), more = table.clone(acc.more), flags = table.clone(acc.flags), eff = table.clone(acc.eff), meta = acc.meta } end

local TIERNAME = {}
--- Подсчёт камней и активные резонансы.
function Sheet.resonances(equip)
	local count = {} -- камень -> { огранки по убыванию }
	for _, slot in Data.EQUIP_SLOTS do
		local it = equip[slot]
		if it then
			for _, s in it.s or {} do
				local g, cut = Items.parseGem(s)
				if g then
					count[g.id] = count[g.id] or {}
					table.insert(count[g.id], cut)
				end
			end
		end
	end
	for _, l in count do table.sort(l, function(a, b) return a > b end) end
	local out = {}
	for _, r in Data.list.resonances do
		local ok = true
		for gem, n in r.need do
			local l = count[gem]
			if not l or not l[n] or l[n] < r.tier then ok = false break end
		end
		if ok then table.insert(out, r) end
	end
	return out, count
end

--- Число надетых частей комплектов: id -> n
function Sheet.setCounts(equip)
	local c, seen = {}, {}
	for _, slot in Data.EQUIP_SLOTS do
		local it = equip[slot]
		if it and it.st and not seen[it.st] then
			local p = Data.setPieces[it.st]
			if p then
				seen[it.st] = true
				c[p.set.id] = (c[p.set.id] or 0) + 1
			end
		end
	end
	return c
end

function Sheet.build(ctx)
	local char = ctx.char
	local acc = newAcc()
	local meta: any = { lvl = char.lvl, class = char.class, armour = 0, evasion = 0, barrier = 0 }
	acc.meta = meta
	for k, v in char.attr do put(acc, k, v) end

	-- древо
	local jewels = char.jewels or {}
	for id in char.passive do
		local n = Tree.nodes[id]
		if n then
			putAll(acc, n.mods)
			if n.kind == "key" then acc.flags[id] = true end
			if n.kind == "socket" and jewels[id] then Items.each(jewels[id], function(st, v) put(acc, st, v) end) end
		end
	end
	local start = Tree.nodes[Tree.starts[char.class]]
	if start then putAll(acc, start.mods) end

	-- подкласс: узлы "ветвь_номер" (1 малый, 2 умение, 3 малый, 4 вершина)
	local asc = char.asc and Data.ascendancies[char.asc]
	if asc then
		for i, br in asc.branches do
			for j = 1, 4 do
				if char.ascNodes and char.ascNodes[`{i}_{j}`] then
					if j == 1 or j == 3 then putAll(acc, br.s)
					else
						local nt = br[j // 2]
						putAll(acc, nt[3])
						if nt[4] then table.insert(acc.eff, { eff = nt[4], v = 0, key = `asc_{asc.id}_{i}_{j}` }) end
					end
				end
			end
		end
	end

	-- снаряжение
	local equip = char.equip
	local main, off = equip.main, equip.off
	local mb, ob = main and Items.base(main), off and Items.base(off)
	for _, slot in Data.EQUIP_SLOTS do
		local it = equip[slot]
		if it and Items.base(it) then
			local b = Items.base(it)
			Items.each(it, function(st, v) if not Items.LOCAL[st] then put(acc, st, v) end end)
			local c = Items.computed(it)
			for k, v in c.def do meta[k] += v end
			local p, v = Items.power(it)
			if p then
				acc.flags["pw_" .. p.id] = true
				if p.eff then table.insert(acc.eff, { eff = p.eff, v = v, key = "pw_" .. p.id }) end
			end
			if b.cat == "weapon" then meta[slot] = { c = c, b = b, it = it } end
		end
	end
	meta.shield = ob ~= nil and ob.kind == "shield"
	meta.dual = meta.main ~= nil and meta.off ~= nil
	meta.twoHand = mb ~= nil and mb.hands == 2
	for _, r in Sheet.resonances(equip) do
		putAll(acc, r.mods)
		if r.eff then table.insert(acc.eff, { eff = r.eff, v = 0, key = "rs_" .. r.id }) end
	end
	for id, n in Sheet.setCounts(equip) do
		for k = 2, n do
			local bonus = Data.sets[id].bonus[k]
			if bonus then putAll(acc, bonus) end
		end
	end

	-- питомец и гильдия
	if ctx.pet then
		local p = Data.pets[ctx.pet.id]
		if p then
			local t = (ctx.pet.lvl - 1) / (Balance.PET_MAX - 1)
			put(acc, p.m1[1], p.m1[2] + (p.m1[3] - p.m1[2]) * t)
			if ctx.pet.lvl >= 15 then put(acc, p.m2[1], p.m2[2]) end
		end
	end
	if ctx.guildLvl then
		for l = 1, math.min(ctx.guildLvl, #Data.guild.LEVELS) do putAll(acc, Data.guild.LEVELS[l].mods or {}) end
	end
	return acc
end

local TYPES = Data.DAMAGE_TYPES
local PER10 = { x_str_dmg = "str", x_dex_dmg = "dex", x_int_dmg = "int" }

--- Итоговые числа. acc не меняется.
function Sheet.finish(acc)
	local add, more, flags, meta = acc.add, acc.more, acc.flags, acc.meta
	local lvl = meta.lvl
	local function A(k) return add[k] or 0 end
	local function M(k) return more[k] or 1 end
	local s: any = { add = add, more = more, flags = flags, eff = acc.eff, meta = meta, lvl = lvl }
	-- атрибуты
	for _, k in { "str", "dex", "int", "vit" } do s[k] = math.floor((A(k) + A("attr_all")) * (1 + A(k .. "_inc") / 100)) end
	-- запасы
	local life = (Balance.baseLife(lvl) + s.vit * Balance.lifePerVit + s.str * Balance.lifePerStr + A("life")) * (1 + A("life_inc") / 100) * M("life_more")
	local mana = (Balance.baseMana(lvl) + s.int * Balance.manaPerInt + A("mana")) * (1 + A("mana_inc") / 100) * M("mana_more")
	local barrier = (meta.barrier + A("barrier") + mana * A("x_mana_bar") / 100) * (1 + (A("barrier_inc") + A("def_inc") + s.int * 0.1) / 100) * M("barrier_more")
	if flags.ks_inoculation then life = 1 end
	s.life, s.mana, s.barrier = math.max(1, math.floor(life + 0.5)), math.max(0, math.floor(mana + 0.5)), math.max(0, math.floor(barrier + 0.5))
	-- защита
	local armour = (meta.armour + A("armour") + life * A("x_life_arm") / 100) * (1 + (A("armour_inc") + A("def_inc")) / 100) * M("armour_more")
	local evasion = (meta.evasion + A("evasion")) * (1 + (A("evasion_inc") + A("def_inc") + s.dex * 0.1) / 100) * M("evasion_more")
	if flags.ks_reflex then
		armour += evasion
		evasion = 0
	end
	if flags.ks_unwavering then evasion = 0 end
	s.armour, s.evasion = math.floor(math.max(0, armour)), math.floor(math.max(0, evasion))
	s.block = math.clamp(A("block"), 0, 75)
	s.blockEff = math.clamp(65 + A("block_eff"), 10, 100)
	s.res, s.resMax = {}, {}
	for _, t in { "fire", "cold", "light", "void" } do
		local cap = math.min(Balance.RES_HARD_CAP, Balance.RES_CAP + A("resmax_" .. t) + A("resmax_all"))
		s.resMax[t] = cap
		s["resRaw_" .. t] = A("res_" .. t) + (if t ~= "void" then A("res_elem") else 0)
		s.res[t] = math.clamp(s["resRaw_" .. t], -100, cap)
	end
	if flags.ks_inoculation then s.res.void = 100 end
	s.dr = math.clamp(A("dr"), -100, 60)
	s.dmgTaken = 1 + A("dmg_taken") / 100
	s.drDot = math.clamp(A("dr_dot"), -100, 75)
	s.thorns = A("thorns") * (1 + A("thorns_inc") / 100)
	s.ailAvoid = math.clamp(A("ail_avoid"), 0, 90)
	s.stunRes = if flags.ks_unwavering then 100 else math.clamp(A("stun_res"), 0, 100)
	-- восстановление
	local pct = A("life_regen_pct")
	s.lifeRegen = (A("life_regen") + 1 + lvl * 0.12) * (1 + A("heal_inc") / 200) + s.life * pct / 100
	if flags.ks_insatiable or flags.ks_alchemist then s.lifeRegen = math.min(0, s.life * pct / 100) end
	s.manaRegen = (2.2 + s.mana * 0.022 + A("mana_regen")) * (1 + A("mana_regen_inc") / 100)
	s.barrierRate = 0.22 * (1 + A("barrier_rate") / 100)
	s.barrierDelay = 4 / (1 + A("barrier_delay") / 100)
	s.leech = A("leech") * (if flags.ks_insatiable then 2 else 1) * (if flags.ks_union then 0 else 1)
	s.manaLeech = A("mana_leech")
	s.heal = 1 + A("heal_inc") / 100
	-- темп
	s.speedMore = M("speed_more")
	s.aspd, s.cspd = A("aspd") + s.dex * 0.05, A("cspd") + s.int * 0.05
	s.walk = Balance.BASE_WALK * math.clamp(1 + A("mspd") / 100, 0.3, 1.9)
	s.cdr = A("cdr")
	s.dodgeCd = Balance.DODGE_CD / (1 + A("dodge_cd") / 100)
	-- крит
	s.critMult = 150 + A("crit_mult")
	s.critInc = A("crit_inc") + A("x_eva_crit") * s.evasion / 200
	s.critFlat = A("crit_flat")
	-- общие увеличения урона от связей характеристик
	s.dmgInc = A("dmg_inc") + A("x_arm_dmg") * s.armour / 200 + A("x_mana_dmg") * s.mana / 100 + A("x_mspd_dmg") * math.max(0, A("mspd")) / 10
	s.attackInc = A("attack_inc") + A("x_str_dmg") * s.str / 10 + A("x_dex_dmg") * s.dex / 10
	s.spellInc = A("spell_inc") + A("x_int_dmg") * s.int / 10 + A("x_bar_dmg") * s.barrier / 100
	-- сами атрибуты тоже усиливают: сила — ближний бой, ловкость — снаряды, интеллект — чары
	s.meleeAttr, s.projAttr, s.spellAttr = s.str * 0.2, s.dex * 0.2, s.int * 0.2
	s.auraEff = 1 + A("aura_eff") / 100
	s.minionMax, s.totemMax = A("minion_n"), A("totem_n")
	s.furyMax = 0
	return s
end

--- Полный расчёт одной командой. buffs — список накопленных {mods, множитель}.
function Sheet.compute(ctx, buffs)
	local acc = Sheet.build(ctx)
	if buffs then
		acc = Sheet.fork(acc)
		for _, b in buffs do putAll(acc, b[1], b[2]) end
	end
	return Sheet.finish(acc)
end

--- Условная «сила героя» для списков и подбора сложности.
function Sheet.power(char): number
	local p = char.lvl * 12
	for _, slot in Data.EQUIP_SLOTS do
		local it = char.equip[slot]
		if it then p += Items.score(it) end
	end
	for _ in char.passive do p += 6 end
	for _, sk in char.skills do p += sk.lvl * 3 end
	return math.floor(p)
end

return Sheet
