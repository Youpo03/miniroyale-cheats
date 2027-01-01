--!nonstrict
--[[ Боевое ядро: здоровье, удар, защита, недуги, периодический урон, эффекты предметов, снаряды и зоны.
Актёр: { id, kind = player|mob|minion|object, team (1 герои, 2 монстры), space, x, y, z, yaw, radius, hp, maxHp, sheet? (герой), def?, buffs, dots }.
Пакет удара pk: { dmg = {стихия = число}, crit = %, critMult, ail = {вид = %}, inc, tags, c = расчёт навыка, proc = вторичный, dot = периодический, name } ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Rng = require(RS.Shared.Core.Rng)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Combat = {}
local TYPES = Data.DAMAGE_TYPES
local TI = { phys = 0, fire = 1, cold = 2, light = 3, void = 4 }
Combat.TI = TI
local rng = Rng.new(os.clock() * 1e6 % 1e9)
Combat.rng = rng
local random = math.random
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
local Clock, Relay
local ids, idN = {}, 0

--- Свободный номер актёра (1..65000).
function Combat.newId(): number
	repeat idN = idN % 65000 + 1 until not ids[idN]
	ids[idN] = true
	return idN
end
function Combat.freeId(id: number) Clock.after(3, function() ids[id] = nil end) end

---------------------------------------------------------------- эффекты на актёрах
--[[ actor.buffs[id] = { t = конец, n = заряды, v = сила, mods = свои моды?, mul, src } ]]
function Combat.buff(a, id: string, dur: number, opt)
	if a.dead then return end
	opt = opt or {}
	local d = Data.buffs[id]
	local b = a.buffs[id]
	local cap = opt.max or d and d.max or 1
	local now = Clock.now
	if not b then
		b = { t = 0, n = 0, v = 0 }
		a.buffs[id] = b
	end
	local n0, v0, m0, live = b.n, b.v, b.mods, b.t > now
	b.n = min(cap, (if live then b.n else 0) + (opt.n or 1))
	if opt.set then b.n = min(cap, opt.set) end
	b.t = if live then max(b.t, now + dur) else now + dur
	b.t0 = dur
	b.v = if live then max(b.v, opt.v or 0) else opt.v or 0
	if opt.v and opt.v < 0 then b.v = if live then min(v0, opt.v) else opt.v end
	b.mods, b.src = opt.mods or b.mods, opt.src or b.src
	b.aura, b.name, b.skill = opt.aura, opt.name, opt.skill
	if a.kind == "player" then
		if not live or b.n ~= n0 or b.v ~= v0 or b.mods ~= m0 then Svc.Hero.buffsChanged(a) elseif not opt.aura then a.buffTouch = true end
	end
	return b
end
function Combat.unbuff(a, id: string)
	if a.buffs[id] then
		a.buffs[id] = nil
		if a.kind == "player" then Svc.Hero.buffsChanged(a) end
	end
end
function Combat.has(a, id: string): boolean
	local b = a.buffs[id]
	return b ~= nil and b.t > Clock.now
end
local has = Combat.has

--- Оглушение, заморозка, обездвиживание с учётом сопротивления. Боссы держатся лучше и временно невосприимчивы после контроля.
function Combat.control(a, kind: string, dur: number, src)
	local now = Clock.now
	if a.dead or a.immortal then return false end
	if a.sheet then
		if a.sheet.stunRes > 0 and random() * 100 < a.sheet.stunRes then return false end
		if a.sheet.flags.ks_unwavering then return false end
		dur = min(dur, 1.6)
	end
	if (a.ccImmune or 0) > now then return false end
	if a.boss then
		dur *= 0.45
		a.ccImmune = now + dur + 5
	elseif a.elite then
		dur *= 0.7
		a.ccImmune = now + dur + 2
	else a.ccImmune = now + dur + 0.8 end
	Combat.buff(a, kind, dur, { src = src })
	if a.kind ~= "player" then Svc.Mobs.interrupted(a, kind, dur) else Svc.Skills.interrupt(a) end
	return true
end

---------------------------------------------------------------- периодический урон
local DOT = { ignite = { "fire", 1, 4, 0.9 }, bleed = { "phys", 3, 5, 0.6 }, poison = { "void", 20, 6, 0.27 }, drain = { "void", 3, 4, 1 } } -- стихия, заряды, время, доля удара за всё время
--- dps — урон в секунду уже с усилениями источника.
function Combat.dot(a, kind: string, dps: number, dur: number, src, name: string?)
	if a.dead or dps <= 0 then return end
	local k = DOT[kind]
	a.dots = a.dots or {}
	local l = a.dots[kind]
	if not l then
		l = {}
		a.dots[kind] = l
	end
	if #l >= k[2] then
		local wi, wv = 1, math.huge
		for i, e in l do if e[1] < wv then wi, wv = i, e[1] end end
		if wv >= dps then return end
		table.remove(l, wi)
	end
	table.insert(l, { dps, Clock.now + dur, src, name })
	Combat.buff(a, kind, dur, { set = #l, max = k[2], src = src })
	Relay.mark(a)
end
function Combat.hasDot(a, kind: string): boolean return a.dots ~= nil and a.dots[kind] ~= nil and #a.dots[kind] > 0 end

local function ailing(a, k: string): boolean
	if k == "poison" or k == "bleed" or k == "ignite" then return Combat.hasDot(a, k) end
	if k == "chill" then return has(a, "chill") or has(a, "freeze") end
	return has(a, k)
end
Combat.ailing = ailing

---------------------------------------------------------------- нападение
-- условные усиления героя: складываются с обычными увеличениями
local function conditional(h, t, pk): number
	local add = h.sheet.add
	local xa = pk.c and pk.c.xa
	local function A(k) return (add[k] or 0) + (xa and xa[k] or 0) end
	local v = 0
	local now = Clock.now
	if h.hp >= h.maxHp * 0.99 then v += A("c_full") end
	if h.hp <= h.maxHp * Balance.LOW_LIFE then v += A("c_low") end
	if t.boss or t.elite then v += A("c_boss") end
	if Combat.hasDot(t, "ignite") then v += A("c_burn") end
	if has(t, "chill") or has(t, "freeze") then v += A("c_chill") end
	if has(t, "shock") then v += A("c_shock") end
	if Combat.hasDot(t, "bleed") then v += A("c_bleed") end
	if Combat.hasDot(t, "poison") then v += A("c_poison") end
	if has(t, "stun") then v += A("c_stun") end
	local dx, dz = t.x - h.x, t.z - h.z
	local d = sqrt(dx * dx + dz * dz) - t.radius
	if d < 14 then v += A("c_close") elseif d > 30 then v += A("c_far") end
	if (h.killT or 0) > now - 4 then v += A("c_kill") end
	if (h.blockT or 0) > now - 4 then v += A("c_blocked") end
	if (h.potionT or 0) > now then v += A("c_potion") end
	if h.barrier > 0 then v += A("c_barrier") end
	return v, d
end

--- Удар. Возвращает нанесённый урон (0 — промах) и был ли крит.
function Combat.strike(src, t, pk): (number, boolean)
	if t.dead or t.hidden then return 0, false end
	if t.kind == "object" then
		Svc.Mobs.die(t, src, pk)
		return 0, false
	end
	local now = Clock.now
	if src and src.kind == "player" and src.dead and not pk.dot then return 0, false end
	-- владелец приспешника получает урон, опыт и эффекты
	local h = if src and src.owner then src.owner else src
	local hero = h and h.sheet and h or nil
	local tsheet = t.sheet
	-- уклонение цели
	if not pk.dot then
		if (t.iframe or 0) > now or has(t, "iframe") then
			if tsheet then Relay.dmg(t, t.id, 0, 5) end
			if tsheet then Svc.Hero.dodged(t) end
			return 0, false
		end
		if tsheet and not pk.sure then
			local ev = Balance.evadeChance(tsheet.evasion, src and src.lvl or t.lvl)
			if src and has(src, "blind") then ev += 0.3 end
			if random() < ev or (tsheet.flags.ks_acrobat and random() < 0.25) then
				Relay.dmg(t, t.id, 0, 5)
				Svc.Hero.evaded(t)
				return 0, false
			end
		elseif src and has(src, "blind") and random() < 0.3 and not hero then return 0, false end
	end

	local mult = pk.mult or 1
	local crit = false
	local dist = 0
	if hero then
		local flags = hero.sheet.flags
		local isMinion = src ~= hero
		if not pk.dot then
			if not isMinion then
				local cond
				cond, dist = conditional(hero, t, pk)
				if cond ~= 0 then
					local inc = 1 + (pk.inc or 0) / 100
					mult *= max(0.1, inc + cond / 100) / max(0.1, inc)
				end
				if flags.ks_lone and not hero.minions[1] then mult *= 1.2 end
				if flags.ks_swift then mult *= if (hero.moveT or 0) > now - 0.35 then 1.2 else 0.85 end
				if flags.ks_pointblank and pk.proj then mult *= if dist < 14 then 1.35 elseif dist > 34 then 0.75 else 1.35 - (dist - 14) * 0.03 end
				if flags.pw_executioner and t.boss then mult *= 1 + (hero.effV.pw_executioner or 0) / 100 end
			end
			local cc = pk.crit or 0
			if has(hero, "ambush") and not isMinion and not pk.proc and cc > 0 then
				cc = 100
				hero.ambushUsed = true
			end
			if cc > 0 and random() * 100 < cc then
				crit = true
				local cm = pk.critMult or 1.5
				if flags.ks_agony then mult *= 0.6 end
				mult *= cm
			end
			if t.boss == nil and (t.maxHp > 0) then
				local cl = pk.c and pk.c.set.cull or 0
				local pow = hero.cull or 0
				local c = max(cl, pow) / 100
				if c > 0 and t.hp / t.maxHp < c and not t.immortal then mult = 1e9 end
			end
		end
	elseif src and not pk.dot then
		-- монстр: лёгкий разброс и редкий сильный удар
		mult *= 0.9 + random() * 0.2
		if has(src, "weaken") then mult *= max(0.2, 1 - src.buffs.weaken.v / 100) end
	end
	if hero and t.def and Svc.Progress.studied(hero, t.def) then mult *= 1.05 end -- изученный монстр
	if has(t, "shock") and not tsheet then mult *= 1 + 0.2 * (t.buffs.shock.v > 0 and t.buffs.shock.v or 1) end
	if has(t, "mark") and not tsheet then mult *= 1 + t.buffs.mark.v / 100 end
	if t.dmgTaken then mult *= t.dmgTaken end

	-- защита
	local total = 0
	local big, bigT = 0, "phys"
	local spread = if pk.dot then 0 else pk.spread or 0.1
	local roll = 1 + (random() * 2 - 1) * spread
	local pen = hero and hero.sheet.add or nil
	local xa = pk.c and pk.c.xa
	for _, ty in TYPES do
		local v = pk.dmg[ty]
		if v and v > 0 then
			v *= mult * roll
			if v > 1e8 then v = t.hp + (t.barrier or 0) + 1
			elseif ty == "phys" then
				local ar
				if tsheet then ar = tsheet.armour
				else
					ar = t.armour or 0
					if pen then ar *= max(0, 1 - ((pen.pen_arm or 0) + (xa and xa.pen_arm or 0)) / 100) end
				end
				if not pk.dot then v *= 1 - Balance.armourReduction(ar, v) end
				if t.res and t.res.phys then v *= 1 - t.res.phys / 100 end
			else
				local r
				if tsheet then r = tsheet.res[ty]
				else
					r = (t.res and t.res[ty] or 0)
					if has(t, "weaken") then r -= t.buffs.weaken.v end
					if pen then
						local p = if ty == "void" then (pen.pen_void or 0) + (xa and xa.pen_void or 0) else (pen.pen_elem or 0) + (pen["pen_" .. ty] or 0) + (xa and (xa.pen_elem or 0) + (xa["pen_" .. ty] or 0) or 0)
						if r > 0 then r = max(-20, r - p) else r -= p * 0.4 end
					end
					r = min(90, r)
				end
				v *= 1 - r / 100
			end
			total += v
			if v > big then big, bigT = v, ty end
		end
	end
	if total <= 0 then return 0, false end

	local kind = if pk.dot then 2 elseif crit then 1 else 0
	local blocked = false
	if tsheet then
		local s = tsheet
		total *= max(0.15, (1 - s.dr / 100) * s.dmgTaken)
		if pk.dot then total *= 1 - s.drDot / 100 end
		if has(t, "shock") then total *= 1.2 end
		if has(t, "mark") then total *= 1 + t.buffs.mark.v / 100 end
		if s.flags.ks_wind then total *= if (t.hurtT or 0) < now - 4 then 0.75 else 1.1 end
		if s.flags.ks_lone and not t.minions[1] then total *= 0.92 end
		if not pk.dot then
			if s.block > 0 and random() * 100 < s.block then
				total *= 1 - s.blockEff / 100
				blocked = true
				kind = 4
			end
		end
	end
	if t.shieldMul then total *= t.shieldMul end -- элитный щит, фазы боссов
	if t.immortal then
		if hero then
			Relay.dmg(hero, t.id, total, kind + 10 * TI[bigT])
			Svc.Mobs.dummyHit(t, hero, total)
		end
	else
		Combat.lose(t, total, src, pk, kind + 10 * TI[bigT])
	end

	-- последствия удара
	if not pk.dot then
		if hero then Combat.afterHit(hero, src, t, pk, total, crit) end
		if tsheet then Svc.Hero.wasHit(t, src, total, blocked, pk) end
		if src and src.leech then Svc.Mobs.dealt(src, total) end
		if not tsheet and not t.dead then Svc.Mobs.wasHit(t, src, total) end
	end
	return total, crit
end

--- Снимает здоровье (сначала барьер), вызывает гибель.
function Combat.lose(t, amount: number, src, pk, kind: number)
	if t.god then amount = 0 end -- неуязвимость тестировщика
	local h = if src and src.owner then src.owner else src
	if h and h.sheet and h ~= t then Relay.dmg(h, t.id, amount, kind) end
	local left = amount
	if t.sheet then
		Relay.dmg(t, t.id, amount, if kind % 10 == 4 then 4 else 3 + floor(kind / 10) * 10)
		if t.sheet.flags.ks_mind and t.mp > 0 then
			local m = min(t.mp, left * 0.35)
			t.mp -= m
			left -= m
		end
	end
	if (t.barrier or 0) > 0 then
		local b = min(t.barrier, left)
		t.barrier -= b
		left -= b
	end
	if t.shield and t.shield > 0 then
		local b = min(t.shield, left)
		t.shield -= b
		left -= b
	end
	if left > 0 then t.hp -= left end
	t.hurtBy = src or t.hurtBy
	if t.kind == "mob" then
		if h and h.sheet then t.contrib[h.player] = (t.contrib[h.player] or 0) + amount end
		Relay.mark(t)
	end
	if t.hp <= 0 then
		if t.sheet and Svc.Hero.cheatDeath(t, src) then return end
		t.hp = 0
		if t.sheet then Svc.Hero.die(t, src) else Svc.Mobs.die(t, src, pk) end
	elseif t.sheet then Svc.Hero.vitals(t) end
end

function Combat.heal(t, amount: number, show: boolean?)
	if t.dead or amount <= 0 then return end
	local d = min(amount, t.maxHp - t.hp)
	if d <= 0 then return end
	t.hp += d
	if t.sheet then
		Svc.Hero.vitals(t)
		if show and d >= t.maxHp * 0.02 then Relay.dmg(t, t.id, d, 6) end
	else Relay.mark(t) end
end
function Combat.addBarrier(t, amount: number)
	if t.dead then return end
	local cap = (t.maxBarrier or 0) + t.maxHp * 0.6
	t.barrier = max(t.barrier or 0, min(cap, (t.barrier or 0) + amount))
	if t.sheet then Svc.Hero.vitals(t) end
end

---------------------------------------------------------------- последствия удара героя
local AIL = { "ignite", "freeze", "shock", "bleed", "poison", "stun" }
local ELEM_OF = { ignite = "fire", freeze = "cold", shock = "light", bleed = "phys" }
function Combat.afterHit(h, src, t, pk, dealt: number, crit: boolean)
	local s = h.sheet
	local now = Clock.now
	h.hitT, h.combatT = now, now
	local minion = src ~= h
	if h.ambushUsed then
		h.ambushUsed = nil
		Combat.unbuff(h, "ambush")
	end
	-- вытягивание
	if not minion and not pk.proc then
		local xa = pk.c and pk.c.xa
		local leech = s.leech + (xa and xa.leech or 0) * (if s.flags.ks_insatiable then 2 else 1) * (if s.flags.ks_union then 0 else 1)
		if leech > 0 then h.leechPool = min(h.maxHp * 0.6, (h.leechPool or 0) + dealt * leech / 100 * s.heal) end
		local ml = s.manaLeech + (xa and xa.mana_leech or 0)
		if ml > 0 then h.mp = min(h.maxMp, h.mp + min(h.maxMp * 0.06, dealt * ml / 100)) end
		if (s.add.loh or 0) > 0 then Combat.heal(h, s.add.loh * s.heal) end
		-- удары оружием понемногу возвращают ману, обычная атака — заметно
		local sk0 = pk.c and pk.c.sk
		local back = (s.add.moh or 0) + (if sk0 and sk0.hid then h.maxMp * 0.03 elseif sk0 and pk.c.attack then h.maxMp * 0.005 else 0)
		if back > 0 then h.mp = min(h.maxMp, h.mp + back) end
		if pk.c and pk.c.sk.healhit then Combat.heal(h, h.maxHp * pk.c.sk.healhit / 100 * s.heal) end
	end
	if t.dead then return end
	-- недуги
	local ail = pk.ail
	if ail and not t.immortal then
		local boost = if crit and s.flags.ks_agony then 2 else 1
		for _, k in AIL do
			local ch = ail[k]
			if ch and ch > 0 then
				local el = ELEM_OF[k]
				local share = if el then (pk.dmg[el] or 0) else dealt
				if share > 0 and random() * 100 < ch then
					local base = dealt * (if el and pk.total and pk.total > 0 then max(0.35, share / pk.total) else 1) * (pk.ailMult or 1) * boost
					if k == "stun" then
						if Combat.control(t, "stun", 0.9, h) then Combat.proc(h, "stun", t, dealt) end
					elseif k == "freeze" then
						if not Combat.control(t, "freeze", 1.3, h) then Combat.buff(t, "chill", 3, { src = h }) end
					elseif k == "shock" then
						Combat.buff(t, "shock", 4 * (1 + (s.add.ail_dur or 0) / 100), { v = 1 + (s.add.shock_eff or 0) / 100, src = h })
					else
						local d = DOT[k]
						local dur = d[3] * (1 + (s.add.ail_dur or 0) / 100)
						local dmgInc = s.add[k .. "_dmg"] or 0
						local xi = pk.c and pk.c.xa and pk.c.xa[k .. "_dmg"] or 0
						local mul = (pk.dotInc or 1) * (pk.dotMore or 1) * (1 + (dmgInc + xi) / 100)
						Combat.dot(t, k, base * d[4] * mul / d[3], dur, src, k)
					end
				end
			end
		end
	end
	if (pk.dmg.cold or 0) > dealt * 0.2 and not t.dead then Combat.buff(t, "chill", 2.5, { src = h }) end
	-- особенности навыка
	local sk = pk.c and pk.c.sk
	if sk and not pk.proc then
		if sk.slowfoe then Combat.buff(t, "slow", 2.5, { v = -sk.slowfoe }) end
		if sk.debuff then Combat.buff(t, sk.debuff, sk.dur or 5, { v = pk.c.power or 10, src = h }) end
		if pk.c.set.onhit and not minion then Combat.buff(h, pk.c.set.onhit, 4) end
	end
	-- эффекты предметов
	if not pk.proc then
		if not minion or random() < 0.3 then Combat.proc(h, "hit", t, dealt) end
		if crit then Combat.proc(h, "crit", t, dealt) end
	end
end

--- Бочки, вазы и ящики (команда 3) ломаются от любого удара героев.
local function smash(space, x: number, z: number, r: number, src, test)
	if (space.objects or 0) <= 0 then return end
	for _, t in space:near(x, z, r, 3) do if not test or test(t) then Svc.Mobs.die(t, src, nil) end end
end
Combat.smash = smash

---------------------------------------------------------------- снаряды
local shots = {}
Combat.shots = shots
local shotId = 0
--[[ o: { space, src, team (чья атака), x, z, y, dx, dz, speed, range, r, pierce, chain, ret, homing, boom, fx, dt, color, onHit(t, shot), onEnd(x, z), delay, wave (растёт) } ]]
function Combat.shoot(o)
	shotId = shotId % 60000 + 1
	o.sid = shotId
	o.left = o.range
	o.hit = {}
	o.pierce, o.chain = o.pierce or 0, o.chain or 0
	table.insert(shots, o)
	Relay.near(o.space, o.x, o.z, { "proj", o.sid, o.fx or "bolt", floor(o.x * 10) / 10, floor((o.y or 0) * 10) / 10, floor(o.z * 10) / 10, floor(o.dx * 1000) / 1000, floor(o.dz * 1000) / 1000, floor(o.speed), floor(o.range), o.r, o.dt or "phys", o.aim and o.aim.id or false, o.color or false, o.who })
	return o
end
local function enemyOf(team: number): number return if team == 1 then 2 else 1 end
Combat.enemyOf = enemyOf

local function endShot(o, i: number, hit: boolean)
	table.remove(shots, i)
	Relay.near(o.space, o.x, o.z, { "pend", o.sid, floor(o.x * 10) / 10, floor(o.z * 10) / 10, hit })
	if o.onEnd then o.onEnd(o.x, o.z, hit) end
end
local function stepShots(dt: number)
	for i = #shots, 1, -1 do
		local o = shots[i]
		if o.space.gone then
			table.remove(shots, i)
			continue
		end
		-- самонаведение
		if o.homing and o.homing > 0 then
			local aim = o.aim
			if not aim or aim.dead or o.hit[aim] then
				aim = nil
				local bd = 34
				for _, t in o.space:near(o.x + o.dx * 14, o.z + o.dz * 14, 26, enemyOf(o.team)) do
					if not o.hit[t] and not t.untargetable then
						local d = sqrt((t.x - o.x) ^ 2 + (t.z - o.z) ^ 2)
						if d < bd then aim, bd = t, d end
					end
				end
				o.aim = aim
			end
			if aim then
				local tx, tz = aim.x - o.x, aim.z - o.z
				local d = max(0.01, sqrt(tx * tx + tz * tz))
				local k = min(1, o.homing * dt * 3)
				o.dx += (tx / d - o.dx) * k
				o.dz += (tz / d - o.dz) * k
				local l = max(0.01, sqrt(o.dx * o.dx + o.dz * o.dz))
				o.dx /= l
				o.dz /= l
			end
		end
		local step = min(o.left, o.speed * dt)
		local nx, nz = o.x + o.dx * step, o.z + o.dz * step
		if o.grow then o.r += o.grow * dt end
		-- стены
		local wall = false
		if not o.ghost then
			local cx, cz = o.space:cast(o.x, o.z, nx, nz)
			if cx ~= nx or cz ~= nz then
				wall = true
				nx, nz = cx, cz
			end
		end
		-- цели на отрезке, ближайшие первыми
		local mx, mz = (o.x + nx) / 2, (o.z + nz) / 2
		local stop = false
		local cand
		for _, t in o.space:near(mx, mz, step / 2 + o.r, enemyOf(o.team)) do
			if not o.hit[t] and not t.untargetable then
				local tt = math.clamp((t.x - o.x) * o.dx + (t.z - o.z) * o.dz, 0, step)
				local ex, ez = o.x + o.dx * tt - t.x, o.z + o.dz * tt - t.z
				if ex * ex + ez * ez <= (o.r + t.radius) ^ 2 then
					cand = cand or {}
					table.insert(cand, { tt, t })
				end
			end
		end
		if cand then
			if #cand > 1 then table.sort(cand, function(a, b) return a[1] < b[1] end) end
			for _, e in cand do
				local t = e[2]
				o.hit[t] = true
				o.onHit(t, o)
				if o.boom then
					nx, nz = o.x + o.dx * e[1], o.z + o.dz * e[1]
					stop = true
					break
				end
				if o.chain > 0 then
					-- отскок к следующему
					local bt, bd = nil, 30
					for _, q in o.space:near(t.x, t.z, 30, enemyOf(o.team)) do
						if not o.hit[q] and not q.untargetable then
							local d = sqrt((q.x - t.x) ^ 2 + (q.z - t.z) ^ 2)
							if d < bd and o.space:los(t.x, t.z, q.x, q.z) then bt, bd = q, d end
						end
					end
					if bt then
						o.chain -= 1
						nx, nz = t.x, t.z
						local d = max(0.01, bd)
						o.dx, o.dz = (bt.x - t.x) / d, (bt.z - t.z) / d
						o.left = max(o.left, bd + 6)
						Relay.near(o.space, t.x, t.z, { "pturn", o.sid, floor(t.x * 10) / 10, floor(t.z * 10) / 10, floor(o.dx * 1000) / 1000, floor(o.dz * 1000) / 1000 })
						break
					end
				end
				if o.pierce > 0 then o.pierce -= 1
				else
					nx, nz = o.x + o.dx * e[1], o.z + o.dz * e[1]
					stop = true
					break
				end
			end
		end
		if o.team == 1 then smash(o.space, nx, nz, o.r + 0.5, o.src) end
		o.x, o.z = nx, nz
		o.left -= step
		if (stop or wall or o.left <= 0) and o.ret and not o.back then
			-- бумеранг: летит обратно к хозяину и может ударить ещё раз
			o.back = true
			o.hit = {}
			o.pierce = 99
			o.chain = 0
			local tx, tz = o.src.x - o.x, o.src.z - o.z
			local d = max(0.01, sqrt(tx * tx + tz * tz))
			o.dx, o.dz, o.left = tx / d, tz / d, d + 4
			o.homing, o.ghost = 0, true
			Relay.near(o.space, o.x, o.z, { "pturn", o.sid, floor(o.x * 10) / 10, floor(o.z * 10) / 10, floor(o.dx * 1000) / 1000, floor(o.dz * 1000) / 1000 })
		elseif stop or wall or o.left <= 0 then
			endShot(o, i, stop)
		end
	end
end

---------------------------------------------------------------- зоны на земле
local zones = {}
Combat.zones = zones
local zoneId = 0
--[[ o: { space, src, team, x, z, r, dur, tick, fx, dt, onTick(t), pull, slow, follow (актёр), ally (действует на своих), quiet } ]]
function Combat.zone(o)
	zoneId = zoneId % 60000 + 1
	o.zid = zoneId
	o.ends = Clock.now + o.dur
	o.nextT = Clock.now + (o.first or o.tick)
	table.insert(zones, o)
	if not o.quiet then Relay.near(o.space, o.x, o.z, { "zone", o.zid, o.fx or "fire", floor(o.x * 10) / 10, floor(o.z * 10) / 10, floor(o.r * 10) / 10, floor(o.dur * 10) / 10, o.dt or "phys", o.follow and o.follow.id or false, o.team }) end
	return o
end
function Combat.endZone(o)
	local i = table.find(zones, o)
	if i then
		table.remove(zones, i)
		if not o.quiet then Relay.near(o.space, o.x, o.z, { "zend", o.zid }) end
	end
end
local function stepZones()
	local now = Clock.now
	for i = #zones, 1, -1 do
		local o = zones[i]
		if o.space.gone or now >= o.ends or o.follow and (o.follow.dead or o.follow.space ~= o.space) then
			table.remove(zones, i)
			if o.onEnd and not o.space.gone then o.onEnd(o) end
			continue
		end
		if o.follow then o.x, o.z = o.follow.x, o.follow.z end
		if now >= o.nextT then
			o.nextT += o.tick
			if o.nextT < now then o.nextT = now + o.tick end
			for _, t in o.space:near(o.x, o.z, o.r, if o.ally then o.team else enemyOf(o.team)) do
				if not t.untargetable or o.ally then
					o.onTick(t, o)
					if o.slow then Combat.buff(t, "slow", 0.8, { v = -o.slow }) end
					if o.pull and not t.boss then Combat.pull(t, o.x, o.z, o.pull * o.tick) end
				end
			end
			if o.every then o.every(o) end
		end
	end
end
Combat.stepZones = stepZones

--- Подтянуть к точке (отрицательное — отбросить).
function Combat.pull(t, x: number, z: number, dist: number)
	if t.def and (t.def.ai == "still" or t.boss) or not t.space then return end -- space нет у того, кого убрали в этот же миг
	local dx, dz = x - t.x, z - t.z
	local d = sqrt(dx * dx + dz * dz)
	if d < 0.5 then return end
	if dist > 0 then dist = min(dist, d - 0.5) end
	if t.sheet then
		Relay.to(t, { "push", floor(dx / d * dist * 10) / 10, floor(dz / d * dist * 10) / 10 })
		Svc.Hero.allow(t, math.abs(dist) + 4)
	else
		local nx, nz = t.space:cast(t.x, t.z, t.x + dx / d * dist, t.z + dz / d * dist, false)
		t.space:move(t, nx, nz)
		t.y = t.space:height(nx, nz)
		Relay.mark(t)
	end
end

---------------------------------------------------------------- область
--- Удар по всем врагам в круге. fn(t) или пакет.
function Combat.circle(space, team: number, x: number, z: number, r: number, src, pk, extra)
	local n = 0
	for _, t in space:near(x, z, r, enemyOf(team)) do
		if not t.untargetable and (not extra or extra(t)) then
			Combat.strike(src, t, pk)
			n += 1
		end
	end
	if team == 1 then smash(space, x, z, r, src) end
	return n
end
--- В секторе: yaw — направление, arc — полный угол в градусах.
function Combat.cone(space, team: number, x: number, z: number, yaw: number, len: number, arc: number, src, pk, each)
	local fx, fz = -math.sin(yaw), -math.cos(yaw)
	local half = math.rad(arc / 2)
	local n = 0
	for _, t in space:near(x, z, len, enemyOf(team)) do
		if not t.untargetable then
			local dx, dz = t.x - x, t.z - z
			local d = sqrt(dx * dx + dz * dz)
			local ok = d < t.radius + 2
			if not ok then
				local a = math.acos(math.clamp((dx * fx + dz * fz) / d, -1, 1))
				ok = a <= half + math.asin(min(1, t.radius / d))
			end
			if ok then
				local dealt = if pk then Combat.strike(src, t, pk) else 0
				if each then each(t, dealt) end
				n += 1
			end
		end
	end
	if team == 1 then smash(space, x + fx * len * 0.5, z + fz * len * 0.5, len * 0.6, src) end
	return n
end
--- На отрезке шириной w.
function Combat.line(space, team: number, x: number, z: number, yaw: number, len: number, w: number, src, pk, each)
	local fx, fz = -math.sin(yaw), -math.cos(yaw)
	local n = 0
	for _, t in space:near(x + fx * len / 2, z + fz * len / 2, len / 2 + w, enemyOf(team)) do
		if not t.untargetable then
			local dx, dz = t.x - x, t.z - z
			local along, side = dx * fx + dz * fz, math.abs(dx * -fz + dz * fx)
			if along > -t.radius and along < len + t.radius and side < w / 2 + t.radius then
				local dealt = if pk then Combat.strike(src, t, pk) else 0
				if each then each(t, dealt) end
				n += 1
			end
		end
	end
	if team == 1 then
		smash(space, x + fx * len / 2, z + fz * len / 2, len / 2 + w, src, function(t)
			local dx, dz = t.x - x, t.z - z
			return math.abs(dx * -fz + dz * fx) < w / 2 + t.radius
		end)
	end
	return n
end

---------------------------------------------------------------- эффекты предметов, подклассов и резонансов
--- Пакет вторичного урона (не вызывает новых эффектов «при ударе»).
local function procPk(h, dt: string, amount: number, ail: string?)
	local pk = { dmg = { [dt] = amount }, total = amount, crit = 0, proc = true, spread = 0.1, dotInc = 1, dotMore = 1 }
	if ail then pk.ail = { [ail] = 100 } end
	return pk
end
Combat.procPk = procPk
--- «Сила заклинаний» героя для эффектов вида s/sv.
function Combat.spellPower(h): number
	local s = h.sheet
	return Balance.spellBase(s.lvl) * (1 + (s.dmgInc + s.spellInc + s.spellAttr) / 100) * (s.more.dmg_more or 1)
end
local ACT = {}
--- event: hit crit kill hurt block cast dodge potion lowlife stun. t — вторая сторона, dealt — урон удара, info — {tag=…, x, z}
function Combat.proc(h, event: string, t, dealt: number?, info)
	local list = h.effBy and h.effBy[event]
	if not list or h.dead then return nil end
	local now = Clock.now
	local res = nil
	for _, e in list do
		local f = e.eff
		if (h.effCd[e.key] or 0) <= now then
			local go = true
			if f.every then
				h.effN[e.key] = (h.effN[e.key] or 0) + 1
				if h.effN[e.key] < f.every then go = false else h.effN[e.key] = 0 end
			else
				local ch = if f.chv then e.v else f.ch or 100
				go = ch >= 100 or random() * 100 < ch
			end
			if go and f.need and not (t and ailing(t, f.need)) then go = false end
			if go and f.tag and not (info and info.tags and info.tags[f.tag]) then go = false end
			if go then
				if (f.cd or 0) > 0 then h.effCd[e.key] = now + f.cd end
				local fn = ACT[f.act]
				if fn then
					local r = fn(h, f, e.v, t, dealt or 0, info)
					if r then res = r end
				end
			end
		end
	end
	return res
end
local function amount(h, f, v: number, dealt: number): number
	if f.kv then return dealt * v / 100 end
	if f.k then return dealt * f.k end
	local sp = Combat.spellPower(h)
	if f.sv then return sp * v / 100 end
	return sp * (f.s or 1)
end
local function pct(h, f, v: number): number return h.maxHp * (if f.pctv then v else f.pct or 5) / 100 end
local function at(h, t) if t then return t.x, t.z end return h.x, h.z end
ACT.nova = function(h, f, v, t, dealt)
	local x, z = at(h, if f.on == "hurt" or f.on == "block" or f.on == "dodge" then nil else t)
	local a = amount(h, f, v, dealt)
	Relay.near(h.space, x, z, { "nova", f.dt, floor(x * 10) / 10, floor(z * 10) / 10, f.r or 11, f.dt })
	local pk = procPk(h, f.dt, a, f.ail)
	Combat.circle(h.space, h.team, x, z, f.r or 11, h, pk)
end
ACT.bolt = function(h, f, v, t, dealt)
	local x, z = h.x, h.z
	if f.on == "kill" and t then x, z = t.x, t.z end
	local a = amount(h, f, v, dealt)
	local base = if t and (t.x ~= x or t.z ~= z) then math.atan2(-(t.x - x), -(t.z - z)) else h.yaw
	local n = f.n or 1
	for i = 1, n do
		local yaw = if f.wave then base + math.rad((i - (n + 1) / 2) * 14) else base + math.rad((i - (n + 1) / 2) * 38 + (random() - 0.5) * 20)
		Combat.shoot({ space = h.space, src = h, team = h.team, x = x, z = z, y = h.y, dx = -math.sin(yaw), dz = -math.cos(yaw), speed = 48, range = 46, r = if f.wave then 2.2 else 1.4, homing = if f.wave then 0 else 2.4, pierce = if f.wave then 5 else 0, fx = if f.wave then "wave" else "phantom", dt = f.dt, onHit = function(q) Combat.strike(h, q, procPk(h, f.dt, a)) end })
	end
end
ACT.chain = function(h, f, v, t, dealt)
	local from = if t and not t.dead then t else h
	Combat.chainHit(h, from.x, from.z, if from == t then t else nil, f.n or 4, 22, procPk(h, f.dt, amount(h, f, v, dealt)), f.dt)
end
--- Цепная молния: ищет до n целей, каждая следующая ближе range к предыдущей.
function Combat.chainHit(h, x: number, z: number, first, n: number, range: number, pk, fx: string, falloff: number?)
	local done = {}
	local pts = { floor(x * 10) / 10, floor(z * 10) / 10 }
	local cur = first
	for i = 1, n do
		if i > 1 or not cur then
			local bt, bd = nil, range + 8
			for _, q in h.space:near(x, z, range, enemyOf(h.team)) do
				if not done[q] and not q.untargetable then
					local d = sqrt((q.x - x) ^ 2 + (q.z - z) ^ 2)
					if d < bd and h.space:los(x, z, q.x, q.z) then bt, bd = q, d end
				end
			end
			cur = bt
		end
		if not cur then break end
		done[cur] = true
		x, z = cur.x, cur.z
		table.insert(pts, floor(x * 10) / 10)
		table.insert(pts, floor(z * 10) / 10)
		Combat.strike(h, cur, pk)
		if falloff then pk.mult = (pk.mult or 1) * falloff end
		cur = nil
	end
	if #pts > 2 then Relay.near(h.space, x, z, { "chain", fx, pts }) end
	return (#pts - 2) / 2
end
ACT.zone = function(h, f, v, t, dealt)
	local x, z = at(h, t)
	local a = amount(h, f, v, dealt)
	Combat.zone({ space = h.space, src = h, team = h.team, x = x, z = z, r = f.r or 9, dur = f.dur or 4, tick = 0.5, fx = f.dt, dt = f.dt, onTick = function(q)
		local pk = procPk(h, f.dt, a * 0.5)
		pk.dot = true
		Combat.strike(h, q, pk)
	end })
end
ACT.buff = function(h, f, v)
	Combat.buff(h, f.buff, f.dur or 4, { n = f.stacks or 1, max = if f.stackv then v else nil, v = if f.valv then v else nil })
end
ACT.heal = function(h, f, v)
	Combat.heal(h, pct(h, f, v) * h.sheet.heal, true)
	if f.party then for _, a in Svc.Party.allies(h, 60) do if a ~= h then Combat.heal(a, a.maxHp * (f.pct or 5) / 100, true) end end end
end
ACT.mana = function(h, f, v) h.mp = min(h.maxMp, h.mp + h.maxMp * (if f.pctv then v else f.pct or 5) / 100) end
ACT.barrier = function(h, f, v) Combat.addBarrier(h, pct(h, f, v)) end
ACT.cdr = function(h) Svc.Skills.resetRandom(h) end
ACT.summon = function(h, f)
	local x, z = h.space:free(h.x + random() * 8 - 4, h.z + random() * 8 - 4, 12)
	if x then Svc.Mobs.summon(h, f.mob, x, z, { dur = f.dur, max = f.max or 3, group = "proc_" .. f.mob, power = Combat.spellPower(h) * 0.55 * (1 + (h.sheet.add.minion_dmg or 0) / 100), life = 0.5 }) end
end
ACT.curse = function(h, f, _v, t)
	if not t then return end
	for _, q in h.space:near(t.x, t.z, f.r or 12, enemyOf(h.team)) do Combat.buff(q, f.debuff, f.dur or 5, { v = f.pow or 10, src = h }) end
	Relay.near(h.space, t.x, t.z, { "nova", "curse", floor(t.x), floor(t.z), f.r or 12, "void" })
end
ACT.echo = function() return "echo" end
ACT.nocd = function() return "nocd" end
ACT.gemdrop = function(h, _f, _v, t) if t then Svc.Loot.gemDrop(h, t) end end
ACT.extra = function(h, f, v, t, dealt) if t and not t.dead then Combat.strike(h, t, procPk(h, f.dt, dealt * v / 100)) end end
ACT.meteor = function(h, f, v, t, dealt)
	if not t then return end
	local x, z, sp = t.x, t.z, h.space
	local a = amount(h, f, v, dealt)
	local delay = f.delay or 0.7
	Relay.near(sp, x, z, { "fall", if f.dt == "fire" then "meteor" else f.dt, floor(x * 10) / 10, floor(z * 10) / 10, f.r or 11, delay })
	Clock.after(delay, function()
		if sp.gone or h.space ~= sp then return end
		Combat.circle(sp, h.team, x, z, f.r or 11, h, procPk(h, f.dt, a))
		Relay.near(sp, x, z, { "blast", if f.dt == "fire" then "meteor" else f.dt, floor(x * 10) / 10, floor(z * 10) / 10, f.r or 11, f.dt })
	end)
end

---------------------------------------------------------------- цикл
local function stepDots()
	local now = Clock.now
	for _, sp in Svc.Space.all do
		for _, a in sp.actors do
			if not a.dead then
				local dots = a.dots
				if dots then
					local any = false
					for kind, l in dots do
						local sum, src = 0, nil
						for i = #l, 1, -1 do
							if l[i][2] <= now then table.remove(l, i)
							else
								sum += l[i][1]
								src = l[i][3]
							end
						end
						if #l == 0 then
							dots[kind] = nil
							Relay.mark(a)
						elseif sum > 0 then
							any = true
							if src and src.space ~= sp then src = nil end
							Combat.strike(src, a, { dmg = { [DOT[kind][1]] = sum * 0.5 }, dot = true })
							if a.dead then break end
						end
					end
					if not any and next(dots) == nil then a.dots = nil end
				end
				if a.kind ~= "player" then
					for id, b in a.buffs do
						if b.t <= now then
							a.buffs[id] = nil
							Relay.mark(a)
						end
					end
				end
			end
		end
	end
end
Combat.stepDots = stepDots
Combat.stepShots = stepShots

function Combat.init() Clock, Relay = Svc.Clock, Svc.Relay end
function Combat.start()
	Clock.every(1 / 30, stepShots)
	Clock.every(0.1, stepZones)
	Clock.every(0.5, stepDots)
end
return Combat
