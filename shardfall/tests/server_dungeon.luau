--!nocheck
-- Живой сервер: полный проход каждого подземелья ботом (комнаты, ворота, загадки, проклятия, хранилища, тайники, босс, награда),
-- Бездна со всеми печатями, испытания, отряд, поражение. Запуск: lune run tests/server_dungeon
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items = T.Svc, T.Data, T.Items
local Dg = Svc.Dungeon
local function hero(name, id, class)
	local a = T.join(name, id, class)
	T.srv(function()
		local P = a.h.P
		P:set("char/lvl", 100)
		P:set("char/attr", { str = 300, dex = 300, int = 300, vit = 3000 })
		P:set("char/equip/main", Items.make(Svc.Loot.rng, { want = "greataxe", il = 60, r = 3, id = "ax" .. id }))
		Svc.Hero.rebuild(a.h)
		a.h.hp, a.h.god = a.h.maxHp, true
	end)
	return a
end
local a = hero("Alpha", 101, "warrior")
local h, P, char = a.h, a.h.P, a.h.char
T.srv(function()
	for _, c in Svc.World.camps do c.again = 1e12 end
	Svc.World.riftT, Svc.World.bossT, Svc.World.eclipseT = 1e12, 1e12, 1e12
end)
local function keep() T.srv(function() for _, x in Svc.Hero.of do if not x.dead then x.hp = x.maxHp x.moveT = Svc.Clock.now end end end) end
local function put(I, x, z, who)
	T.srv(function()
		local w = who or h
		if w.dead then Svc.Hero.revive(w, 1) end -- бот не играет, а проверяет: гибель от ловушек и печатей не мешает
		Svc.Hero.place(w, I.ox + x, I.oz + z)
	end)
	T.run(0.45)
	keep()
end
local function killRoom(I, id)
	local st = I.rooms[id]
	for _ = 1, 60 do
		local n = 0
		T.srv(function()
			for _, m in table.clone(I.space.actors) do
				if m.kind == "mob" and m.team == 2 and not m.dead and not m.def.immortal then
					local c = T.req_gen.cellAt(I.plan, m.x - I.ox, m.z - I.oz)
					if c and not m.boss and (c.room == id or st.waves) then n += 1 Svc.Mobs.die(m, h) end
				end
			end
		end)
		T.run(0.5)
		keep()
		if st.clear and n == 0 then return end
	end
end
T.req_gen = T.req(T.RS.Shared.Game.DungeonGen)
local Gen = T.req_gen
--- Достижима ли клетка b из a (по сетке сервера).
local function reach(I, ax, az, bx, bz)
	local sp = I.space
	local s, t = { math.floor((ax) / 4), math.floor((az) / 4) }, { math.floor(bx / 4), math.floor(bz / 4) }
	local seen, q, i = { [s[1] * 4096 + s[2]] = true }, { s }, 1
	while q[i] do
		local c = q[i]
		i += 1
		if c[1] == t[1] and c[2] == t[2] then return true end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nx, nz = c[1] + d[1], c[2] + d[2]
			local k = nx * 4096 + nz
			if not seen[k] and sp:cell(I.ox + nx * 4 + 2, I.oz + nz * 4 + 2) == 1 then
				seen[k] = true
				table.insert(q, { nx, nz })
			end
		end
	end
	return false
end
local seenKinds = {}
local function solve(I, room)
	local pz = I.puzzles[room.id]
	local plates = pz.plates
	if room.puzzle == "simon" then
		for _ = 1, 400 do
			if pz.phase == "done" then break end
			T.run(0.2)
			if pz.phase == "input" then
				local o = plates[room.seq[pz.i]]
				T.srv(function() h.x, h.z = I.ox + o.x, I.oz + o.z h.plate = nil Svc.Dungeon.tick() h.x, h.z = I.ox + room.x, I.oz + room.z h.plate = nil end)
			else T.srv(function() h.x, h.z = I.ox + room.x, I.oz + room.z end) end
		end
	else
		for _, o in plates do
			put(I, o.x, o.z)
			local good, e = a:call("Dungeon.use", o.id)
			ok(good, "жаровня", e)
		end
		T.run(0.5)
	end
	if pz.phase ~= "done" then
		local l = {}
		for i, x in pz.plates do table.insert(l, `{i}:{pz.lit[i] and math.floor((pz.lit[i] - Svc.Clock.now) * 10) / 10}`) end
		print("  жаровни: " .. table.concat(l, " ") .. ` зерно {I.seed} состояние {I.state} загадок {#plates} мёртв {h.dead} в списке {Dg.list[I.id] == I}`)
		for id, x in I.puzzles do print("   ", id, I.plan.rooms[id].puzzle, x.phase, #x.plates) end
		for _ = 1, 4 do T.run(0.3) print("   через 0.3", pz.phase, Svc.Clock.now) end
	end
	ok(pz.phase == "done", `{I.def.id}: загадка {room.puzzle} решена`, pz.phase)
	T.srv(function() for _, m in table.clone(I.space.actors) do if m.kind == "mob" and not m.dead and m.team == 2 and not m.boss then Svc.Mobs.die(m, h) end end end)
end
local function useAll(I, room)
	for _, o in I.plan.objs do
		if o.room == room.id then
			put(I, o.x, o.z + 5)
			if o.t == "chest" then
				if I.objs[o.id] ~= "open" then
					local good, e = a:call("Dungeon.use", o.id)
					ok(good, `{I.def.id} {room.kind}: сундук`, `{e} {I.objs[o.id]}`)
				end
			elseif o.t == "shrine" then
				local good, e = a:call("Dungeon.use", o.id, o.pick[1])
				ok(good and h.buffs[o.pick[1]], "святилище", e)
			elseif o.t == "camp" then
				T.run(5.5)
				ok(a:call("Dungeon.use", o.id), "привал")
			elseif o.t == "cursed" then
				local good, e = a:call("Dungeon.use", o.id)
				ok(good, "проклятый сундук", e)
				T.run(1.5)
				killRoom(I, room.id)
				ok(I.objs[o.id] == "open", "проклятие снято", I.objs[o.id])
			end
			T.run(0.25)
		end
	end
end
--- Полный проход. o.next — не выходить после победы.
local function clear(I, label, o)
	o = o or {}
	local plan = I.plan
	ok(h.space == I.space, label .. ": герой внутри")
	local boss = plan.rooms[plan.bossRoom]
	-- проход по главному пути и всем боковым комнатам
	local done, order = {}, {}
	local function visit(id)
		if done[id] then return end
		done[id] = true
		table.insert(order, id)
	end
	visit(1)
	local i = 1
	while order[i] do
		local r = plan.rooms[order[i]]
		i += 1
		for _, l in r.links do if plan.rooms[l].kind ~= "boss" then visit(l) end end
	end
	visit(boss.id)
	for _, id in order do
		local r = plan.rooms[id]
		seenKinds[r.kind] = true
		-- дверь хранилища
		for _, g in plan.gates do
			local hall
			for _, x in plan.halls do if x.cells[1] == g.cells[1] then hall = x end end
			if hall and hall.to == id then
				if g.vault then
					T.srv(function() P:give("key_vault", 1) end)
					local from = plan.rooms[hall.from]
					put(I, g.x + (from.x - g.x) * 0.2, g.z + (from.z - g.z) * 0.2)
					local good, e = a:call("Dungeon.use", "gate" .. g.id)
					ok(good, label .. ": хранилище открыто", e)
				elseif g.secret then
					put(I, plan.rooms[hall.from].x, plan.rooms[hall.from].z)
					local wall
					for _, m in I.space.actors do if m.def and m.def.id == "weak_wall" and m.tag == "g" .. g.id then wall = m end end
					ok(wall ~= nil, label .. ": треснувшая стена стоит")
					if wall then
						-- по стене должен доставать обычный удар из комнаты
						local hit = T.srv(function()
							local from = plan.rooms[hall.from]
							local dx, dz = I.ox + from.x - wall.x, I.oz + from.z - wall.z
							local l = math.sqrt(dx * dx + dz * dz)
							local px, pz = wall.x + dx / l * 11, wall.z + dz / l * 11
							Svc.Hero.place(h, px, pz)
							local n = 0
							Svc.Combat.circle(I.space, 1, px + (wall.x - px) * 0.4, pz + (wall.z - pz) * 0.4, 5, nil, nil, function(m) if m == wall then n += 1 end return false end)
							Svc.Mobs.die(wall, h)
							return n
						end)
						ok(I.open[g.id], label .. ": тайник открылся")
					end
				else ok(I.open[g.id] or r.kind ~= "boss", label .. ": ворота перед комнатой " .. r.kind .. " открыты") end
			end
		end
		put(I, r.x, r.z)
		ok(h.dgRoom == id or r.kind == "gauntlet", label .. ": комната опознана", `{h.dgRoom} / {id} {r.kind}`)
		if r.kind == "boss" then break end
		killRoom(I, id)
		if r.puzzle then solve(I, r) end
		useAll(I, r)
		ok(I.rooms[id].clear or r.kind == "start" or r.kind == "cursed" , label .. ": комната зачищена " .. r.kind)
	end
	ok(reach(I, plan.start.x, plan.start.z, boss.x, boss.z), label .. ": к боссу можно дойти")
	T.run(1)
	ok(I.bosses and #I.bosses >= 1, label .. ": босс на месте")
	T.srv(function() for _, m in I.bosses do m.hp = 1 Svc.Mobs.die(m, h) end end)
	T.run(1)
	ok(I.state == "done", label .. ": победа", I.state)
	local sum = a.ev.Dg[#a.ev.Dg]
	for k = #a.ev.Dg, 1, -1 do if a.ev.Dg[k][1] == "done" then sum = a.ev.Dg[k][2] break end end
	ok(sum and sum.id == I.def.id, label .. ": итог пришёл")
	put(I, boss.x, boss.z + 10)
	ok(a:call("Dungeon.use", "reward"), label .. ": сундук босса")
	a:no("err_taken", "Dungeon.use", "reward")
	return sum
end
local function enter(id, diff, tier)
	T.srv(function() char.dungeons[id] = { d = 4, n = 1, t = {} } char.abyss.best = 60 end)
	T.run(5.5)
	local good, e = T.srv(function() return Dg.enter(h, id, diff or 1, tier, true) end)
	ok(good, "вход в " .. id, e)
	T.wait(function() return h.space.dungeon end, 5)
	return h.space.dungeon
end
local function home(I)
	local b = I.plan.rooms[I.plan.bossRoom]
	put(I, b.x, b.z - 12)
	ok(a:call("Dungeon.use", "home"), "портал домой")
	T.run(0.5)
	ok(h.space == Svc.Space.world, "вернулся в мир")
	T.run(7)
	ok(Dg.list[I.id] == nil, "пустой заход убран")
	T.srv(function() P:set("char/inv", {}) end)
end
local part = require("@lune/process").args[1]
if part ~= "abyss" then
	for _, d in D.list.dungeons do
		if d.id ~= "abyss" and d.id ~= "trial" then
			for n = 1, 2 do
				local I = enter(d.id, (n - 1) * 3 + 1)
				if I then
					local mb = #T.M.errors
					clear(I, `{d.id} сложность {I.diff}`)
					home(I)
				end
			end
		end
	end
	for _, k in { "combat", "elite", "guardian", "treasure", "shrine", "puzzle", "cursed", "vault", "rest", "secret" } do ok(seenKinds[k], "встретилась комната " .. k) end
	print(`подземелья: {os.clock()}`)
end
if part ~= "main" then
	-- испытания
	for n = 1, 4 do
		T.srv(function() P:set("char/ascDone", n - 1) end)
		local I = enter("trial")
		if I then
			clear(I, "испытание " .. n)
			ok(char.ascDone == n, "испытание засчитано", char.ascDone)
			home(I)
		end
	end
	-- Бездна: ярусы с разными печатями, переход на следующий ярус без печати
	for _, tier in { 1, 12, 30, 45 } do
		local I = enter("abyss", 1, tier)
		if I then
			T.run(3)
			clear(I, `Бездна {tier} [{table.concat(I.seals, " ")}]`)
			if tier == 12 then
				local good, e = a:call("Dungeon.next")
				ok(good, "следующий ярус", e)
				T.run(1)
				local J = h.space.dungeon
				ok(J and J ~= I and J.tier == 13, "герой на следующем ярусе", J and J.tier)
				T.run(6)
				ok(Dg.list[I.id] == nil, "прошлый ярус убран")
				a:must("Dungeon.leave")
				T.run(1)
			else home(I) end
		end
	end
	-- каждая печать по отдельности: 12 секунд боя
	local Runs = T.Runs
	local old = Runs.seals
	for _, s in D.list.seals do
		Runs.seals = function() return { s.id } end
		local I = enter("abyss", 1, 5)
		if I then
			local r = I.plan.rooms[2]
			put(I, r.x, r.z)
			for _ = 1, 24 do T.run(0.5) keep() end
			T.srv(function() I.t0 -= 120 end)
			T.run(4)
			keep()
			Dg.out(h)
			T.run(1)
			T.srv(function() Dg.destroy(I) end)
		end
	end
	Runs.seals = old
	print(`испытания и Бездна: {os.clock()}`)
	-- поражение: гибель до последней жизни
	local I = enter("burrows", 1)
	T.srv(function() I.lives = 1 end)
	T.srv(function() Svc.Hero.die(h, nil) end)
	T.run(5)
	a:send("Revive")
	T.run(0.6)
	ok(not h.dead and I.lives == 0 and h.space == I.space, "возрождение у костра", `{h.dead} {I.lives}`)
	T.srv(function() h.calm = 0 h.buffs = {} Svc.Hero.die(h, nil) end)
	T.run(1)
	ok(I.state == "fail", "поражение", I.state)
	T.run(10)
	ok(h.space == Svc.Space.world and not h.dead, "после поражения герой снова в мире")
	-- вход по правилам: у входа, с требованиями
	T.srv(function() P:set("char/dungeons", {}) P:set("char/lvl", 5) end)
	a:tp(0, 40)
	a:no("err_far", "Dungeon.start", "burrows", 1)
	local place = T.Runs.entrance("burrows")
	local pl = D.places[place]
	a:tp(pl.x, pl.z)
	T.run(5)
	a:no(nil, "Dungeon.start", "burrows", 4)
	T.run(1)
	-- отряд из трёх
	local b, c = hero("Beta", 102, "mage"), hero("Gamma", 103, "ranger")
	T.srv(function() P:set("char/lvl", 70) Svc.Hero.rebuild(h) end)
	a:must("Party.invite", 102)
	T.run(0.6)
	b:must("Party.join", b.ev.PartyInvite[1][1].id)
	a:must("Party.invite", 103)
	T.run(0.6)
	c:must("Party.join", c.ev.PartyInvite[1][1].id)
	T.run(1)
	b:no(nil, "Dungeon.start", "burrows", 1)
	local r = a:must("Dungeon.start", "burrows", 1)
	ok(r == "ask", "сбор отряда", r)
	T.run(0.5)
	b:must("Dungeon.answer", 101, true)
	c:must("Dungeon.answer", 101, false)
	T.run(1.5)
	I = h.space.dungeon
	ok(I and b.h.space == I.space and c.h.space ~= I.space, "вошли согласившиеся")
	ok(I and I.size == 2, "сила врагов под двоих", I and I.size)
	if I then
		-- пропал со связи и вернулся
		b:must("Dungeon.leave")
		T.run(1)
		ok(b.h.space ~= I.space, "вышел")
		b:must("Dungeon.back")
		T.run(1)
		ok(b.h.space == I.space, "вернулся в тот же заход")
		-- павшего поднимают
		clear(I, "отряд")
		local x = b.h.char.dungeons.burrows
		ok(x and x.n == 1, "победа засчитана товарищу")
		M.removePlayer(b.p)
		T.run(1)
		home(I)
	end
end
T.finish("server_dungeon " .. (part or ""))
