--!nocheck
-- Живой сервер: лагеря, находки, сбор, путешествия, разломы, мировые боссы, затмение, нагрузка. Запуск: lune run tests/server_world
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items = T.Svc, T.Data, T.Items
local WorldMap = T.req(T.RS.Shared.Game.WorldMap)
local W = Svc.World
local a = T.join("Alpha", 101, "warrior")
local h, P, char = a.h, a.h.P, a.h.char
local sp = Svc.Space.world
T.srv(function()
	P:set("char/lvl", 60)
	P:set("char/attr", { str = 200, dex = 200, int = 200, vit = 2000 })
	P:set("char/equip/main", Items.make(Svc.Loot.rng, { want = "greataxe", il = 60, r = 3, id = "ax" }))
	Svc.Hero.rebuild(h)
	h.hp = h.maxHp
	W.riftT, W.bossT, W.eclipseT = 1e12, 1e12, 1e12
	h.god = true
end)
local function alive() T.srv(function() if h.dead then Svc.Hero.revive(h, 1) end h.hp = h.maxHp h.moveT = Svc.Clock.now end) end
---------------------------------------------------------------- каждое место: дойти можно, лагеря живут, находка берётся
local reached, spawned = 0, 0
local town = { sp:free(0, 60, 20) }
for _, p in D.list.places do
	local x, z = T.srv(function() return sp:free(p.x, p.z + p.r * 0.5, 80) end)
	ok(x ~= nil, "есть где стоять: " .. p.id)
	if x then
		a:tp(x, z)
		alive()
		T.run(1.6)
		ok(char.world.places[p.id], "место открыто: " .. p.id, `{h.placeId}`)
		if p.wp then
			local wx, wz = T.Layout.spot(p.id, "wp")
			local fx, fz = T.srv(function() return sp:free(wx + 3, wz + 6, 30) end)
			ok(fx ~= nil and (fx - wx) ^ 2 + (fz - wz) ^ 2 < 15 ^ 2, "к путевому камню можно подойти: " .. p.id)
			a:tp(fx, fz)
			T.run(1.6)
			ok(char.world.waypoints[p.id], "камень открыт: " .. p.id)
		end
		for _, s in { "secret", "touch", "altar", "rest" } do
			local sx, sz = T.Layout.spot(p.id, s)
			if sx and (s ~= "secret" or p.secret) and (s ~= "altar" or p.boss) and (s ~= "rest" or p.rest) then
				local fx, fz = T.srv(function() return sp:free(sx, sz, 16) end)
				ok(fx ~= nil, `{s} доступен: {p.id}`)
				if fx then
					a:tp(fx, fz)
					alive()
					T.run(0.3)
					if s == "secret" then
						local r = a:must("World.use", "secret", p.secret)
						ok(r and r.id == p.secret, "находка " .. p.secret)
						a:no("err_taken", "World.use", "secret", p.secret)
					elseif s == "touch" then a:must("World.use", "touch", p.id)
					elseif s == "rest" then
						T.run(5.2)
						T.srv(function() h.combatT = 0 end)
						a:must("World.use", "rest", p.id)
						ok(h.buffs.rested ~= nil, "отдых")
					end
				end
			end
		end
	end
	alive()
end
local n = 0
for _ in char.world.places do n += 1 end
ok(n == #D.list.places, "открыты все места", `{n}/{#D.list.places}`)
local sec = 0
for _ in char.world.secrets do sec += 1 end
ok(sec == #D.list.secrets, "взяты все находки", `{sec}/{#D.list.secrets}`)
print(`места: {os.clock()}`)
---------------------------------------------------------------- лагеря
local bad, total, tries = 0, 0, 0
for i, c in W.camps do
	if i % 5 == 0 then
		tries += 1
		local x, z = T.srv(function() return sp:free(c.x, c.z, 24) end)
		if not x then ok(false, "лагерь в недоступном месте", `{c.region} {c.x} {c.z}`)
		else
			a:tp(x, z)
			alive()
			T.run(1.3)
			if not c.mobs or #c.mobs == 0 then bad += 1 else total += #c.mobs end
			if i % 10 == 0 then
				T.srv(function() for _, m in table.clone(c.mobs or {}) do if not m.dead then m.contrib[a.p] = m.maxHp Svc.Mobs.die(m, h) end end end)
				T.run(0.2)
				ok(c.mobs == nil and (c.again or 0) > Svc.Clock.now, "лагерь зачищен и вернётся позже")
			end
		end
	end
end
ok(bad == 0, "лагеря оживают рядом с героем", `{bad} из {tries}`)
ok(total / tries >= 2.5, "монстров в лагере достаточно", total / tries)
a:tp(0, 60)
T.run(16)
local live = 0
for _, m in Svc.Mobs.list do if m.kind == "mob" and m.def.id ~= "dummy" and not m.dead then live += 1 end end
ok(live < 30, "вдали от героя лагеря убираются", live)
print(`лагеря: {os.clock()}`)
---------------------------------------------------------------- сбор
local got = {}
for i, nd in WorldMap.nodes() do
	if not got[nd.k] and i % 7 == 0 then
		local x, z = T.srv(function() return sp:free(nd.x, nd.z, 12) end)
		if x then
			a:tp(x, z)
			alive()
			local before = P:bag(nd.mat)
			local r = a:must("World.use", "node", tostring(nd.id))
			ok(r and P:bag(nd.mat) > before, "собрано " .. nd.mat)
			a:no("err_cd", "World.use", "node", tostring(nd.id))
			got[nd.k] = true
		end
	end
end
ok(got.herb and got.ore and got.crystal, "все виды сбора")
---------------------------------------------------------------- путешествия
a:tp(0, 60)
T.run(5.5)
T.srv(function() h.combatT = 0 end)
T.run(1)
a:must("World.travel", "caravan")
T.run(1)
local wx, wz = T.Layout.spot("caravan", "wp")
ok((h.x - wx) ^ 2 + (h.z - wz) ^ 2 < 30 ^ 2, "перенёсся к каравану", `{h.x} {h.z}`)
T.srv(function() P:give("scroll_town", 1) h.combatT = 0 end)
a:must("Inv.use", "scroll_town")
T.run(1)
ok(h.regionId == "town", "свиток домой", h.regionId)
a:must("World.back")
T.run(1)
ok(h.regionId ~= "town", "вернулся по порталу")
a:tp(500, 60)
T.srv(function() h.combatT = 0 end)
T.run(1)
a:no("err_far", "World.travel", "hearth")
---------------------------------------------------------------- разлом
a:tp(0, 330)
T.srv(function() W.riftT = 0 for _, c in W.camps do c.again = 1e12 end end)
T.run(2.5)
local ev = W.events.rift
ok(ev ~= nil, "разлом открылся")
if ev then
	local rifts = Svc.Progress.get(a.p, "rifts")
	local fx, fz = T.srv(function() return sp:free(ev.x, ev.z, 20) end)
	a:tp(fx, fz)
	for _ = 1, 40 do
		if not W.events.rift then break end
		alive()
		T.srv(function() for _, m in sp:near(h.x, h.z, 60, 2) do if not m.immortal then m.contrib[a.p] = m.maxHp Svc.Mobs.die(m, h) end end end)
		T.run(1.2)
	end
	ok(W.events.rift == nil and Svc.Progress.get(a.p, "rifts") == rifts + 1, "разлом закрыт, награда получена", Svc.Progress.get(a.p, "rifts"))
end
---------------------------------------------------------------- мировые боссы: все семь
T.srv(function() W.riftT = 1e12 end)
for _, p in D.list.places do
	if p.boss then
		local x, z = T.Layout.spot(p.id, "altar")
		local fx, fz = T.srv(function() return sp:free(x, z, 16) end)
		a:tp(fx, fz)
		alive()
		T.srv(function() P:give("sigil_boss", 1) h.combatT = 0 end)
		T.run(0.4)
		a:must("World.use", "altar", p.id)
		local m = W.bossMob
		ok(m and m.def.id == p.boss, "босс пробуждён: " .. p.boss)
		for _ = 1, 10 do
			T.srv(function()
				alive = alive
				if h.dead then Svc.Hero.revive(h, 1) end
				h.hp = h.maxHp
				h.moveT = Svc.Clock.now
			end)
			a:send("Cast", 0, m.x, m.z)
			T.run(1)
		end
		local w = Svc.Progress.get(a.p, "worldBosses")
		T.srv(function() m.contrib[a.p] = m.maxHp Svc.Mobs.die(m, h) end)
		T.run(1.5)
		ok(W.events.boss == nil and Svc.Progress.get(a.p, "worldBosses") == w + 1, "победа над мировым боссом засчитана: " .. p.boss)
		T.srv(function() P:set("char/inv", {}) W.bossT = 1e12 end)
	end
end
T.srv(function() W.bossT = 0 end)
T.run(3)
ok(W.events.boss and W.events.boss.t0, "босс объявлен по расписанию")
T.run(122)
alive()
ok(W.events.boss and W.events.boss.live, "босс пришёл")
---------------------------------------------------------------- затмение
local xp0 = h.sheet.add.xp or 0
T.srv(function() W.eclipse(8) end)
T.run(1)
ok((h.sheet.add.xp or 0) >= xp0 + 40, "затмение усиливает опыт", h.sheet.add.xp)
T.run(14)
ok((h.sheet.add.xp or 0) < xp0 + 40, "затмение закончилось")
---------------------------------------------------------------- нагрузка: 12 героев бегают и дерутся
T.srv(function() for _, c in W.camps do c.again = 0 end end)
local crowd = {}
for i = 1, 12 do crowd[i] = T.join("Bot" .. i, 300 + i, ({ "warrior", "mage", "ranger", "assassin", "paladin", "blademaster", "wanderer" })[i % 7 + 1]) end
for i, q in crowd do
	local c = W.camps[i * 17]
	local x, z = T.srv(function() q.h.P:set("char/attr", { str = 50, dex = 50, int = 50, vit = 900 }) Svc.Hero.rebuild(q.h) q.h.hp = q.h.maxHp return sp:free(c.x, c.z, 24) end)
	q:tp(x or c.x, z or c.z)
end
local t0, b0 = os.clock(), M.stats.bytes
for s = 1, 40 do
	for _, q in crowd do
		local t = q.h.space and T.srv(function() local l = q.h.space:near(q.h.x, q.h.z, 30, 2) return l[1] end)
		if t then q:send("Cast", s % 3, t.x, t.z) end
	end
	T.run(0.5)
end
local cpu = (os.clock() - t0) / 20
local actors = 0
for _ in sp.actors do actors += 1 end
print(`нагрузка: {actors} существ, {string.format("%.1f", cpu * 100)}% одного ядра (вместе с имитацией), сеть {math.floor((M.stats.bytes - b0) / 20 / 12 / 1024 * 10) / 10} КБ/с на игрока`)
ok(cpu < 0.5, "сервер справляется", cpu)
T.finish("server_world")
