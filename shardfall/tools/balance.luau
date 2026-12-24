--!nocheck
--[[ Пробные бои на живом сервере: бот средней руки ведёт каждый класс через стаи, элиту и босса своего уровня.
lune run tools/balance <класс[,класс]|all> [уровни через запятую] [качество вещей 0..1] [подкласс 0|1] [debug] — каждый уровень считается по SEEDS разным сборкам, в таблице среднее
Столбцы: стая — секунд на одного монстра; урон — % здоровья, потерянный за стаю; фл — фляг за бой; элита и босс — секунд до победы (! — время вышло); гиб — гибелей за все бои. ]]
local T = require("../tests/lib")
local args = require("@lune/process").args
local CFrame = require("@lune/roblox").CFrame
local M = T.M
T.start()
local Svc, D, Items = T.Svc, T.Data, T.Items
local S = T.RS.Shared
local SC, Rng, Sheet = T.req(S.Game.SkillCalc), T.req(S.Core.Rng), T.Sheet
local make = require("../tests/hero")(D, Items, T.Tree, Sheet, SC, Rng)
local classes = if (args[1] or "all") == "all" then (function() local l = {} for _, c in D.list.classes do table.insert(l, c.id) end return l end)() else string.split(args[1], ",")
local levels = {}
for _, l in string.split(args[2] or "1,8,16,30,45,60,80,100", ",") do table.insert(levels, tonumber(l)) end
local quality = tonumber(args[3] or "0.5")
local withAsc = args[4] ~= "0"
local sp = Svc.Space.world
local RANGED = { mage = 26, ranger = 30, wanderer = 16 }
T.srv(function()
	for _, c in Svc.World.camps do c.again = 1e12 end
	Svc.World.riftT, Svc.World.bossT, Svc.World.eclipseT = 1e12, 1e12, 1e12
end)

---------------------------------------------------------------- опасные места на земле
local teles = {}
local near = Svc.Relay.near
Svc.Relay.near = function(space, x, z, ev, except)
	if ev[1] == "tele" then table.insert(teles, { k = ev[2], x = ev[3], z = ev[4], a = ev[5], b = ev[6], yaw = ev[7], t = Svc.Clock.now + ev[8], seen = Svc.Clock.now, roll = math.random() })
	elseif ev[1] == "fall" then table.insert(teles, { k = "c", x = ev[3], z = ev[4], a = ev[5], b = 0, yaw = 0, t = Svc.Clock.now + ev[6], seen = Svc.Clock.now, roll = math.random() }) end
	return near(space, x, z, ev, except)
end
-- откуда берётся урон по боссу (показывает режим debug)
local by
local lose = Svc.Combat.lose
Svc.Combat.lose = function(t, amount, src, pk, kind)
	if by and t.boss and amount > 0 then
		local id = if pk and pk.c and pk.c.sk then pk.c.sk.id elseif src and src.owner then "слуга " .. src.def.id elseif pk and pk.name then pk.name else "прочее"
		if pk and pk.dot then id ..= "~" elseif pk and pk.proc then id ..= "*" end
		by[id] = (by[id] or 0) + math.min(amount, math.max(0, t.hp))
	end
	return lose(t, amount, src, pk, kind)
end
local function inside(q, x, z, pad)
	local dx, dz = x - q.x, z - q.z
	local d = math.sqrt(dx * dx + dz * dz)
	if q.k == "c" then return d < q.a + pad end
	if q.k == "r" then return d < q.a + pad and d > q.b - pad end
	local fx, fz = -math.sin(q.yaw), -math.cos(q.yaw)
	local along, side = dx * fx + dz * fz, math.abs(dx * fz - dz * fx)
	if q.k == "l" then return along > -pad and along < q.a + pad and side < q.b / 2 + pad end
	return d < q.a + pad and along > 0 and math.acos(math.clamp(along / math.max(d, 0.01), -1, 1)) < math.rad(q.b / 2) + 0.15
end

---------------------------------------------------------------- бот
local bot = {}
local SEEDS = 3
local function setup(a, class, lvl, seed)
	local h, P = a.h, a.h.P
	local b = make(class, lvl, quality, seed)
	T.srv(function()
		P:set("char/lvl", lvl)
		P:set("char/attr", b.attr)
		P:set("char/passive", b.passive)
		P:set("char/equip", b.equip)
		if withAsc and lvl >= 30 then
			local asc
			for _, x in D.list.ascendancies do if x.class == class then asc = asc or x end end
			P:set("char/asc", asc.id)
			local n = if lvl >= 75 then 8 elseif lvl >= 60 then 6 elseif lvl >= 45 then 4 else 2
			local nodes = {}
			for i = 1, 3 do for j = 1, 4 do if n > 0 then nodes[`{i}_{j}`] = true n -= 1 end end end
			P:set("char/ascNodes", nodes)
		end
		-- умения: класс знает свои, уровень растёт от применения
		local skills = {}
		local sl = math.clamp(1 + math.floor(lvl / 5.5), 1, 20)
		for _, sk in D.list.skills do
			if sk.cls and table.find(sk.cls, class) and (sk.lvl or 1) <= lvl then
				local runes = {}
				local t = math.clamp(1 + lvl // 30, 1, 3)
				local k = 0
				for _, id in { "might", "haste", "precision", "brutality", "penetration" } do
					local r = D.runes[id]
					if r and SC.runeFits(r, sk) and k < SC.runeSlots(sl) and lvl >= 10 then
						k += 1
						runes[tostring(k)] = `rune:{id}:{t}`
					end
				end
				skills[sk.id] = { lvl = sl, xp = 0, runes = runes }
			end
		end
		P:set("char/skills", skills)
		P:set("char/bar", {})
		P:set("char/flaskLvl", { life = math.clamp(1 + lvl // 9, 1, 10), mana = math.clamp(1 + lvl // 9, 1, 10) })
		Svc.Hero.rebuild(h)
		-- на панель: лучшие по урону, одно подвижное, усиления
		local list = {}
		for id in skills do
			local sk = D.skills[id]
			if SC.usable(h.sheet, sk) and not sk.ult then
				local c = Svc.Hero.calc(h, id)
				local v = SC.dps(c)
				if c.cd > 0 and sk.type ~= "summon" and sk.type ~= "totem" and sk.type ~= "zone" then v = SC.dps(c) * 1.3 end
				local kind = if sk.aura then "aura" elseif sk.type == "summon" then "summon" elseif sk.type == "buff" then "buff" elseif sk.type == "heal" then "heal" elseif sk.type == "dash" or sk.type == "leap" or sk.type == "blink" then "move" else "hit"
				table.insert(list, { id = id, sk = sk, v = v, kind = kind, c = c })
			end
		end
		table.sort(list, function(x, y) return x.v > y.v end)
		bot.bar = {}
		local nb = 0
		local function put(q) nb += 1 bot.bar[nb] = q q.slot = nb P:set("char/bar/" .. nb, q.id) end
		-- основной приём без перезарядки, затем два сильных с перезарядкой, усиление, призыв или аура
		for _, q in list do if q.kind == "hit" and q.c.cd == 0 and q.sk.type ~= "curse" then put(q) break end end
		for _, want in { "summon", "hit", "aura", "hit", "heal", "buff", "hit" } do
			if nb >= 5 then break end
			for _, q in list do if q.kind == want and not q.slot and (want ~= "hit" or q.c.cd > 0 or q.sk.type == "zone" or q.sk.type == "totem") then put(q) break end end
		end
		for id in skills do if D.skills[id].ult then bot.bar[6] = { id = id, sk = D.skills[id], kind = "ult", slot = 6 } P:set("char/bar/6", id) end end
		h.auras = {}
		Svc.Hero.rebuild(h)
		h.hp, h.mp, h.barrier = h.maxHp, h.maxMp, h.maxBarrier
		Svc.Hero.fillFlasks(h)
	end)
	return b
end
local stat
local HL = 0
local function think(a, now, dt)
	local h = a.h
	if h.dead then
		stat.deaths += 1
		Svc.Hero.revive(h, 1)
		Svc.Hero.fillFlasks(h)
		stat.died = true
		return
	end
	-- потери здоровья
	if h.hp < bot.last then stat.lost += (bot.last - h.hp) / h.maxHp end
	bot.last = h.hp
	local px, pz = h.x, h.z
	local walk = h.sheet.walk * dt
	local gx, gz
	-- опасность под ногами: реагирует не сразу и не всегда
	local danger
	for i = #teles, 1, -1 do
		local q = teles[i]
		if q.t < now then table.remove(teles, i)
		elseif q.roll < 0.72 and now - q.seen > 0.32 and inside(q, px, pz, 1.2) then danger = if not danger or q.t < danger.t then q else danger end
	end
	local function move(tx, tz, sp_, to)
		local dx, dz = tx - px, tz - pz
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then return end
		if to and not sp:clear(px, pz, tx, tz) then
			-- в обход препятствий
			local fx, fz = sp:flowDir(sp:flow(to), px, pz)
			if fx then dx, dz, d = fx, fz, math.max(0.01, math.sqrt(fx * fx + fz * fz)) end
		end
		local k = math.min(1, sp_ / d)
		local nx, nz = sp:cast(px, pz, px + dx * k, pz + dz * k, false)
		h.root.CFrame = CFrame.new(nx, h.root.Position.Y, nz)
	end
	if danger and (h.busy or 0) < now + 0.05 then
		local q = danger
		local dx, dz = px - q.x, pz - q.z
		if q.k == "l" or q.k == "k" then
			local fx, fz = -math.sin(q.yaw), -math.cos(q.yaw)
			local s = if dx * fz - dz * fx > 0 then 1 else -1
			dx, dz = fz * s, -fx * s
		end
		local d = math.max(0.01, math.sqrt(dx * dx + dz * dz))
		dx, dz = dx / d, dz / d
		if q.t - now < 0.45 and (h.dodgeT or 0) <= now and Svc.Skills.dodge(h, dx, dz) then
			local nx, nz = sp:cast(px, pz, px + dx * 15, pz + dz * 15, false)
			h.root.CFrame = CFrame.new(nx, h.root.Position.Y, nz)
			return
		end
		move(px + dx * 20, pz + dz * 20, walk)
		return
	end
	-- фляги
	if h.hp < h.maxHp * 0.45 and not Svc.Combat.has(h, "fl_life") then local before = h.flaskT Svc.Hero.useFlask(h, 1) if h.flaskT ~= before then stat.flasks += 1 end end
	if h.mp < h.maxMp * 0.2 then Svc.Hero.useFlask(h, 2) end
	-- цель
	local best, bd
	for _, m in sp:near(px, pz, 90, 2) do
		if not m.dead and not m.untargetable and not m.hidden then
			local d = math.sqrt((m.x - px) ^ 2 + (m.z - pz) ^ 2) - m.radius
			if not bd or d < bd then best, bd = m, d end
		end
	end
	if not best then return end
	local q1 = bot.bar[1] and bot.bar[1].sk
	local range = if q1 and (q1.tag.melee or q1.type == "slam" and not q1.line or q1.type == "nova" or q1.type == "spin") then 4 else RANGED[h.char.class] or 16
	local busy = (h.busy or 0) > now + 0.03 or now < bot.wait
	if bd > range or range > 10 and not sp:los(px, pz, best.x, best.z) then move(best.x, best.z, if busy and range > 6 then 0 else walk, best)
	elseif range > 10 and bd < range * 0.45 and not busy then move(px + (px - best.x), pz + (pz - best.z), walk * 0.9) end
	if h.channel then
		if now > bot.hold or bd > (h.channel.sk.r or 40) + 4 then Svc.Skills.interrupt(h) else h.channel.yaw = math.atan2(-(best.x - px), -(best.z - pz)) end
		return
	end
	if busy then return end
	bot.wait = now + 0.06 + math.random() * 0.08 -- человек нажимает не мгновенно
	-- приём
	local function try(q)
		local c = Svc.Hero.calc(h, q.id)
		if (h.cds[q.id] or 0) > now or h.mp < c.mana + (if q.kind == "hit" and c.cd > 0 then h.maxMp * 0.1 else 0) then return false end
		local reach = if q.sk.type == "melee" then c.reach elseif q.sk.type == "slam" then (q.sk.line or c.r) * 0.8 elseif q.sk.type == "nova" or q.sk.type == "spin" or q.sk.self then (c.r or 8) * 0.8 elseif q.sk.type == "beam" then 40 elseif q.sk.type == "trap" then 14 else math.min(c.range or 40, 45)
		if q.kind == "hit" and bd > reach then return false end
		local ok = Svc.Skills.cast(h, q.slot, best.x, best.z)
		if ok and h.channel then bot.hold = now + 1.1 end
		return ok
	end
	for _, q in bot.bar do
		if q.kind == "aura" and not h.auras[q.id] then if try(q) then return end end
		if q.kind == "summon" then
			local n = 0
			for _, m in h.minions do if not m.dead and m.group == q.id then n += 1 end end
			if n < (Svc.Hero.calc(h, q.id).max or 1) and try(q) then return end
		end
		if q.kind == "heal" and h.hp < h.maxHp * 0.6 and try(q) then return end
		if q.kind == "buff" and bd < 30 and not Svc.Combat.has(h, "sk_" .. q.id) and try(q) then return end
		if q.kind == "ult" and (best.boss or best.elite) and try(q) then return end
	end
	for i = 2, 5 do local q = bot.bar[i] if q and q.kind == "hit" and try(q) then return end end
	if bot.bar[1] and bot.bar[1].kind == "hit" and try(bot.bar[1]) then return end
	local id = SC.basicFor(h.sheet)
	local c = Svc.Hero.calc(h, id)
	if bd <= (c.reach or 40) then Svc.Skills.cast(h, 0, best.x, best.z) end
end
local X, Z = 0, 330
local function clean(h)
	T.srv(function()
		for _, m in table.clone(Svc.Mobs.list) do if m.space == sp and not m.dead and m.def.id ~= "dummy" and m.kind ~= "minion" then Svc.Mobs.remove(m) end end
		for _, g in table.clone(Svc.Combat.zones) do Svc.Combat.endZone(g) end
		if h.dead then Svc.Hero.revive(h, 1) end
		h.hp, h.mp, h.barrier, h.dots = h.maxHp, h.maxMp, h.maxBarrier, nil
		h.cds = {}
		Svc.Hero.place(h, X, Z)
	end)
	table.clear(teles)
	T.run(0.2)
end
--- Бой со списком монстров; возвращает время.
local function fight(a, spawn, limit)
	local h = a.h
	clean(h)
	stat.died = false
	bot.last, bot.wait, bot.hold = h.hp, 0, 0
	local mobs = T.srv(spawn)
	local t0, busyT = M.now, 0
	while M.now - t0 < limit do
		T.srv(function() think(a, Svc.Clock.now, 1 / 30) end)
		M.step(1 / 30)
		local live = 0
		for _, m in mobs do if not m.dead then live += 1 end end
		-- добавки (разделение, призванные) тоже считаются, кроме босса
		if live == 0 then return M.now - t0, true end
	end
	if args[5] == "debug" then for _, m in mobs do if not m.dead then print(`   жив: {m.def.id} hp {math.floor(m.hp / m.maxHp * 100)}% в {math.floor(m.x - h.x)},{math.floor(m.z - h.z)} от героя, спрятан {m.hidden} неуязвим {m.untargetable} дом {math.floor(m.home[1] - m.x)},{math.floor(m.home[2] - m.z)} клетка героя {sp:cell(h.x, h.z)} монстра {sp:cell(m.x, m.z)} цель {m.target ~= nil} сост {m.state} тело {math.floor(h.root.Position.X - h.x)},{math.floor(h.root.Position.Z - h.z)} герой {math.floor(h.x)},{math.floor(h.z)} занят {(h.busy or 0) > Svc.Clock.now} канал {h.channel ~= nil} опасно {#teles} мана {math.floor(h.mp)} оглушён {Svc.Combat.has(h, 'stun')} корни {Svc.Combat.has(h, 'root')} бег {h.sheet.walk} бюджет {math.floor(h.budget or -1)}`) end end end
	return M.now - t0, false
end
local function spawnAt(id, lvl, ang, r, o)
	local x, z = sp:free(X + math.sin(ang) * r, Z + math.cos(ang) * r, 20)
	o = o or {}
	o.noloot, o.leash, o.sight = true, 200, 90
	return Svc.Mobs.spawn(sp, id, math.clamp(lvl, 1, 130), x or X, z or Z + r, o)
end
print("класс         ур   жизнь     ур/с |   стая   урон    фл |  элита |   босс поб  урон/сек |  гиб | панель")
for _, class in classes do
	local a = T.join("B" .. class, 100 + #class * 7 + string.byte(class), class)
	for _, lvl in levels do
		local sum = { life = 0, dps = 0, pack = 0, lost = 0, flasks = 0, elite = 0, boss = 0, bdps = 0, deaths = 0, won = 0 }
		local names
		for seed = 1, SEEDS do
			setup(a, class, lvl, seed)
			local h = a.h
			stat = { deaths = 0, lost = 0, flasks = 0 }
			-- стаи: монстры области подходящего уровня
			local pool, bp
			for _, r in D.list.regions do
				if r.mobs and r.lvl then
					local lo, hi = r.lvl[1], r.lvl[2]
					local d = if lvl < lo then lo - lvl elseif lvl > hi then lvl - hi else 0
					if not bp or d < bp then pool, bp = r.mobs, d end
				end
			end
			local PACKS = 3
			for p = 1, PACKS do
				sum.pack += fight(a, function()
					local l = {}
					local base = math.random() * 6.28
					for i = 1, 5 do table.insert(l, spawnAt(pool[(seed + p * 3 + i * 2) % #pool + 1][1], lvl, base + i * 0.22, 24)) end
					return l
				end, 60) / PACKS / 5
			end
			sum.lost += stat.lost / PACKS * 100
			sum.flasks += stat.flasks / PACKS
			sum.elite += fight(a, function() return { spawnAt(pool[seed % 3 + 1][1], lvl, 0, 22, { elite = Svc.Dungeon.traits(if lvl >= 34 then 2 else 1, lvl) }) } end, 90)
			-- босс ближайшего подземелья
			local boss, bb
			for _, q in D.list.dungeons do if not q.endless and not q.trial and D.monsters[q.boss] then local d = math.abs(q.lvl - lvl) if not bb or d < bb then boss, bb = q.boss, d end end end
			if lvl >= 5 then
				T.srv(function() Svc.Hero.fillFlasks(h) end)
				local hp
				by = {}
				local bt, won = fight(a, function() local m = spawnAt(boss, lvl, 0, 26) hp = m.maxHp return { m } end, 240)
				sum.boss += bt
				if args[5] == "debug" then
					local l, all = {}, 0
					for k, v in by do table.insert(l, { k, v }) all += v end
					table.sort(l, function(a, b) return a[2] > b[2] end)
					local o = {}
					for i = 1, math.min(9, #l) do table.insert(o, `{l[i][1]} {math.floor(l[i][2] / all * 100)}%`) end
					print(`   {lvl}/{seed}: {math.floor(bt)} с — ` .. table.concat(o, ", "))
				end
				by = nil
				if won then sum.won += 1 sum.bdps += hp / bt end
			end
			sum.deaths += stat.deaths
			sum.life += h.maxHp + h.maxBarrier
			sum.dps += bot.bar[1] and T.srv(function() return SC.dps(Svc.Hero.calc(h, bot.bar[1].id)) end) or 0
			names = {}
			for i = 1, 6 do if bot.bar[i] then table.insert(names, bot.bar[i].id) end end
		end
		for k, v in sum do sum[k] = v / SEEDS end
		print(string.format("%-12s %4d %7d %8d | %6.2f %5d%% %5.1f | %6.1f | %6.1f %3d%% %8d | %4.1f | %s", class, lvl, sum.life, sum.dps, sum.pack, sum.lost, sum.flasks, sum.elite, sum.boss, sum.won * 100, sum.bdps, sum.deaths, table.concat(names, " ")))
	end
	clean(a.h)
	M.removePlayer(a.p)
	T.run(0.5)
end
for _, e in M.errors do print("ОШИБКА: " .. e) end
