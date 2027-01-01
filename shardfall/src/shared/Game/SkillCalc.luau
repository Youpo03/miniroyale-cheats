--!nonstrict
--[[ Числа навыка для данного героя: урон по стихиям, скорость, перезарядка, расход, форма.
SkillCalc.get(sheet, навык, уровень, руны{ {id, ступень} }) -> расчёт. Используется сервером в бою и клиентом в подсказках. ]]
local Data = require(script.Parent.Parent.Data)
local Balance = Data.Balance
local STATS = Data.stats

local SkillCalc = {}
local TYPES = Data.DAMAGE_TYPES
local ELEM = { fire = true, cold = true, light = true }
local WSTAT = { sword = "w_sword", greatsword = "w_sword", axe = "w_axe", greataxe = "w_axe", mace = "w_mace", hammer = "w_mace", dagger = "w_dagger", bow = "w_bow", staff = "w_staff", wand = "w_staff", spear = "w_spear", scythe = "w_spear" }

--- Подходит ли надетое оружие навыку. Возвращает true или ключ ошибки.
function SkillCalc.usable(sheet, sk)
	local w = sk.weapon
	if not w then return true end
	local main, meta = sheet.meta.main, sheet.meta
	if w == "melee" then return main == nil or not main.b.ranged, "err_need_melee"
	elseif w == "bow" then return main ~= nil and main.b.kind == "bow", "err_need_bow"
	elseif w == "caster" then return true
	elseif w == "shield" then return meta.shield, "err_need_shield" end
	return true
end

--- Основная атака героя по оружию.
function SkillCalc.basicFor(sheet): string
	local main = sheet.meta.main
	if main and main.b.kind == "bow" then return "basic_bow" end
	if main and main.b.caster then return "basic_wand" end
	return "basic_melee"
end

function SkillCalc.runeFits(rune, sk): boolean
	if sk.tag.basic and not (rune.need and (table.find(rune.need, "attack") or table.find(rune.need, "spell"))) then return false end
	if rune.ban then for _, t in rune.ban do if sk.tag[t] then return false end end end
	if not rune.need then return true end
	for _, t in rune.need do if sk.tag[t] then return true end end
	return false
end

function SkillCalc.runeSlots(lvl: number): number
	return if lvl >= 16 then 5 elseif lvl >= 12 then 4 elseif lvl >= 8 then 3 elseif lvl >= 4 then 2 else 1
end

--- Значение бонуса руны на ступени 1..5.
function SkillCalc.runeVal(m, tier: number): number
	local v = m[2] + (m[3] - m[2]) * (tier - 1) / 4
	return if math.abs(m[3]) < 4 then math.floor(v * 10 + 0.5) / 10 else math.floor(v + 0.5)
end

--- Уровень навыка с прибавками от вещей.
function SkillCalc.level(sheet, sk, lvl: number): number
	local a = sheet.add
	local b = a.lvl_all or 0
	if sk.tag.attack then b += a.lvl_attack or 0 end
	if sk.tag.spell then b += a.lvl_spell or 0 end
	if sk.tag.minion then b += a.lvl_minion or 0 end
	for _, t in TYPES do if sk.tag[t] then b += a["lvl_" .. t] or 0 end end
	return lvl + math.floor(b + 0.001)
end

function SkillCalc.get(sheet, sk, lvl: number, runes)
	local xa, xm, set = {}, {}, {}
	local costAdd = 0
	for _, r in runes or {} do
		local rune = Data.runes[r[1]]
		if rune and SkillCalc.runeFits(rune, sk) then
			for _, m in rune.mods do
				local v = SkillCalc.runeVal(m, r[2])
				if STATS[m[1]].agg == "more" then xm[m[1]] = (xm[m[1]] or 1) * (1 + v / 100) else xa[m[1]] = (xa[m[1]] or 0) + v end
			end
			for k, v in rune.set or {} do set[k] = v end
			costAdd += rune.cost - 1 -- доплаты рун складываются, а не перемножаются
		end
	end
	local add, more, flags, meta = sheet.add, sheet.more, sheet.flags, sheet.meta
	local function A(k) return (add[k] or 0) + (xa[k] or 0) end
	local function M(k) return (more[k] or 1) * (xm[k] or 1) end
	local tag = sk.tag
	if tag.basic then lvl = 1 + meta.lvl // 5 end -- основная атака растёт вместе с героем
	local eff = SkillCalc.level(sheet, sk, lvl)
	local isAttack = tag.attack == true
	local main, off = meta.main, meta.off
	local c: any = { sk = sk, lvl = eff, own = lvl, set = set, xa = xa, xm = xm, attack = isAttack }

	-- базовый урон
	local base = { phys = 0, fire = 0, cold = 0, light = 0, void = 0 }
	local spread = 0.15
	local aps = 1.2
	local critBase = 6
	if isAttack or sk.w then
		local grow = 1 + 0.045 * (eff - 1)
		local w = (sk.w or 0) * grow
		c.mult = w
		local phys, elem = Balance.weaponDps(meta.lvl) * 0.35 / 1.2, {}
		if main then
			phys = (main.c.phys[1] + main.c.phys[2]) / 2
			spread = (main.c.phys[2] - main.c.phys[1]) / math.max(1, main.c.phys[2] + main.c.phys[1])
			elem = main.c.elem
			aps, critBase = main.c.aps, main.c.crit
			if off then -- два оружия: среднее, но быстрее
				phys = (phys + (off.c.phys[1] + off.c.phys[2]) / 2) / 2
				local e2 = {}
				for _, t in TYPES do e2[t] = ((elem[t] or 0) + (off.c.elem[t] or 0)) / 2 end
				elem = e2
				aps = (aps + off.c.aps) / 2 * 1.12
				critBase = (critBase + off.c.crit) / 2
			end
		end
		if sk.armdmg then phys += sheet.armour * sk.armdmg end
		for _, t in TYPES do base[t] = ((if t == "phys" then phys else elem[t] or 0) + A("add_" .. t)) * w end
	end
	if sk.s then
		local grow = 1 + 0.05 * (eff - 1)
		local s = sk.s * grow
		c.mult = s
		-- жезл и посох усиливают чары целиком, другое оружие — слабее, но его улучшение тоже считается
		local cm = if main and main.c.spell then main.c.spell * (if main.b.hands == 2 then 1.22 else 1) elseif main then 0.8 * main.c.up else 0.75
		local dt = sk.dt or "void"
		if sk.adapt then
			local best = -1
			for _, t in { "void", "fire", "cold", "light" } do
				local v = A(t .. "_inc") + (M(t .. "_more") - 1) * 100
				if v > best then dt, best = t, v end
			end
			c.dt = dt
		end
		base[dt] += Balance.spellBase(meta.lvl) * s * cm
		for _, t in TYPES do base[t] += (A("add_" .. t) + (if main and main.c.spell then main.c.elem[t] or 0 else 0)) * s * 0.9 end
	end

	-- превращения
	local function convert(t, pct)
		local v = base.phys * math.clamp(pct, 0, 100) / 100
		base.phys -= v
		base[t] += v
	end
	for t, p in sk.to or {} do convert(t, p) end
	local cv = {}
	local cvSum = 0
	for t in ELEM do cv[t] = A("cv_phys_" .. t) cvSum += cv[t] end
	cv.void = A("cv_phys_void")
	cvSum += cv.void
	if cvSum > 0 then
		local k = if cvSum > 100 then 100 / cvSum else 1
		local phys = base.phys
		for _, t in { "fire", "cold", "light", "void" } do
			local v = phys * cv[t] * k / 100
			base[t] += v
			base.phys -= v
		end
	end
	local total = 0
	for _, t in TYPES do total += base[t] end
	local gx = {}
	for _, t in { "fire", "cold", "light", "void" } do gx[t] = (total - base[t]) * A("gx_" .. t) / 100 end
	for t, v in gx do base[t] += v end
	if flags.ks_avatar then
		local sum = 0
		for _, t in TYPES do
			sum += base[t]
			base[t] = 0
		end
		base.fire = sum
	end

	-- увеличения и множители
	local isMinion, isTotem = tag.minion == true, tag.trap == true or tag.totem == true
	local inc, mul = 0, 1
	if isMinion then
		inc = A("minion_dmg")
	else
		inc = sheet.dmgInc + (xa.dmg_inc or 0)
		mul = M("dmg_more")
		if isAttack then
			inc += sheet.attackInc + (xa.attack_inc or 0)
			mul *= M("attack_more")
		end
		if tag.spell then
			inc += sheet.spellInc + (xa.spell_inc or 0) + sheet.spellAttr
			mul *= M("spell_more")
		end
		if tag.melee then
			inc += A("melee_inc") + sheet.meleeAttr
			mul *= M("melee_more")
		end
		if tag.proj then
			inc += A("proj_inc") + (if isAttack then sheet.projAttr else 0)
			mul *= M("proj_more")
		end
		if tag.area then
			inc += A("area_inc")
			mul *= M("area_more")
		end
		if tag.dot then
			inc += A("dot_inc") * 0.5
		end
		if isTotem then inc += A("trap_inc") end
		if main then
			local ws = WSTAT[main.b.kind]
			if ws and (isAttack or ws == "w_staff") then inc += A(ws) end
			if off and off.b.kind ~= main.b.kind and isAttack and WSTAT[off.b.kind] then inc += A(WSTAT[off.b.kind]) * 0.5 end
			if meta.twoHand then inc += A("w_2h") end
			if meta.dual then inc += A("w_dual") end
		end
		if meta.shield then inc += A("w_shield") end
		if flags.ks_totem and not isTotem then mul *= 0.6 end
	end
	c.inc = inc
	c.typeInc = {}
	c.dmg = {}
	local sum = 0
	for _, t in TYPES do
		local ti = if isMinion then 0 else A(t .. "_inc") + (if ELEM[t] then A("elem_inc") else 0)
		local tm = if isMinion then 1 else M(t .. "_more")
		c.typeInc[t] = ti
		local v = base[t] * math.max(0.1, 1 + (inc + ti) / 100) * mul * tm
		c.dmg[t] = v
		sum += v
	end
	c.sum, c.spread = sum, math.clamp(spread, 0.05, 0.4)
	if sk.hits then c.hits = sk.hits end

	-- крит
	local baseCrit = if isAttack or sk.w then critBase else (if main and main.b.caster then main.c.crit else 6)
	c.crit = if flags.ks_resolute then 0 else math.clamp(baseCrit * (1 + (sheet.critInc + (xa.crit_inc or 0)) / 100) + sheet.critFlat + (xa.crit_flat or 0), 0, 95)
	c.critMult = (sheet.critMult + (xa.crit_mult or 0)) / 100

	-- темп
	local sm = M("speed_more")
	if isAttack and sk.weapon ~= nil or sk.w and not sk.s then
		c.cast = 1 / math.max(0.2, aps * (sk.cast or 1) * (1 + (sheet.aspd + (xa.aspd or 0)) / 100) * sm)
	else c.cast = (sk.cast or 0.7) / math.max(0.2, (1 + (sheet.cspd + (xa.cspd or 0)) / 100) * sm) end
	c.cast = math.max(0.12, c.cast)
	c.rate = 1 / c.cast
	local cdr = A("cdr")
	local cd = (sk.cd or 0)
	if set.mincd then cd = math.max(cd, set.mincd) end
	c.cd = if cd > 0 then cd / math.max(0.25, 1 + cdr / 100) else 0
	c.mana = math.max(0, math.floor((sk.mana or 0) * (1 + 0.02 * (meta.lvl - 1)) * math.max(0.3, 1 + costAdd) * math.max(0, 1 + A("mana_cost") / 100) + 0.5))
	if sk.aura then c.reserve = sk.aura end

	-- форма
	local area = (1 + math.max(-60, A("aoe")) / 100) ^ 0.6
	c.area = area
	c.r = if sk.r then (if sk.type == "proj" or sk.type == "totem" then sk.r else sk.r * area) else nil
	c.boom = sk.boom and sk.boom * area
	local n = (sk.n or 1) + (if sk.nAt then (function()
		local k = 0
		for _, l in sk.nAt do if eff >= l then k += 1 end end
		return k
	end)() else 0)
	if sk.type == "proj" then n += A("proj_n") end
	if sk.type == "chain" then n += A("chain") + A("proj_n") end
	if sk.type == "summon" then
		c.max = (sk.max or n) + A("minion_n")
		n = math.min(c.max, n)
	end
	if sk.type == "totem" then c.max = (sk.max or 1) + A("totem_n") end
	if sk.type == "trap" then c.max = sk.max or 4 end
	c.n = math.max(1, math.floor(n))
	c.speed = sk.speed and sk.speed * (1 + A("proj_spd") / 100)
	c.range = sk.range and sk.range * (if sk.type == "proj" then 1 + A("proj_spd") / 300 else 1)
	c.pierce = (sk.pierce or 0) + (if sk.type == "proj" or sk.type == "totem" then A("pierce") else 0)
	c.chain = (sk.chain or 0) + (if sk.type == "proj" then A("chain") else 0)
	c.homing = math.max(sk.homing or 0, set.homing or 0)
	c.ret = sk.ret or set.ret
	c.dur = sk.dur and sk.dur * (1 + A("dur") / 100)
	c.count = sk.count
	-- дальность удара в ближнем бою зависит от оружия
	if sk.type == "melee" then c.reach = (if main and not main.b.ranged then main.b.range else 8) + (sk.reach or 0) c.reach *= 1 + (area - 1) * 0.7 end
	c.arc = sk.arc

	-- недуги
	local ail = { ignite = A("ignite_ch") + (sk.ignite or 0), freeze = A("freeze_ch") + (sk.freeze or 0), shock = A("shock_ch") + (sk.shock or 0), bleed = A("bleed_ch") + (sk.bleed or 0), poison = A("poison_ch") + (sk.poison or 0), stun = A("stun_ch") + (sk.stun or 0) }
	c.ail = ail
	c.ailMult = sk.ailmult or 1
	c.dotInc = 1 + A("dot_inc") / 100 -- общие увеличения уже внутри удара, второй раз не умножаем
	c.dotMore = M("dot_more")
	c.isMinion, c.isTotem = isMinion, isTotem

	-- усиления: свойства на текущем уровне
	if sk.mods then
		c.mods = {}
		local ae = sheet.auraEff + (xa.aura_eff or 0) / 100
		for _, m in sk.mods do table.insert(c.mods, { m[1], math.floor((m[2] + m[3] * (eff - 1)) * ae * 10 + 0.5) / 10 }) end
	end
	if sk.pct then c.pct = (sk.pct[1] + sk.pct[2] * (eff - 1)) * sheet.heal end
	if sk.barrier then c.barrierPct = (sk.barrier[1] + sk.barrier[2] * (eff - 1)) * sheet.auraEff end
	if sk.power then c.power = sk.power[1] + sk.power[2] * (eff - 1) end
	return c
end

--- Ожидаемый урон в секунду для окна навыка (без учёта защиты врага).
function SkillCalc.dps(c): number
	local sk = c.sk
	if c.sum <= 0 then return 0 end
	local critF = 1 + c.crit / 100 * (c.critMult - 1)
	local hit = c.sum * critF * (c.hits or 1)
	local t = sk.type
	if t == "summon" then return c.sum * c.max * 0.8 end
	if t == "totem" then return c.sum * critF * c.max / (sk.rate or 1) * math.max(0.4, c.rate * (sk.cast or 0.6)) end
	if t == "zone" or t == "orbit" then return hit / (sk.tick or 0.5) * (if t == "orbit" then 1.5 else 1) end
	if t == "spin" or t == "beam" then return hit / (sk.tick or 0.3) * (1 + (c.rate * (sk.cast or 0.2) - 1) * 0.5) end
	if t == "curse" then return hit / (sk.tick or 0.5) end
	local per = math.max(c.cast, c.cd)
	local n = if t == "target" or t == "nova" or t == "flicker" then sk.count or 1 elseif t == "proj" and not sk.ring then math.max(1, 1 + (c.n - 1) * 0.45) else 1
	if sk.pulse then return hit * sk.pulse.n / sk.pulse.tick end
	return hit * n / per
end

return SkillCalc
