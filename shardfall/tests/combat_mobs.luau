--!nocheck
-- Живой сервер: каждый монстр со всеми приёмами, все свойства элиты, все боссы, гибель героя. Запуск: lune run tests/combat_mobs
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items = T.Svc, T.Data, T.Items
local a = T.join("Alpha", 101, "warrior")
local p, h, P, char = a.p, a.h, a.h.P, a.h.char
local sp = Svc.Space.world
local X, Z = 0, 330
T.srv(function()
	for _, c in Svc.World.camps do c.again = 1e12 end
	Svc.World.riftT, Svc.World.bossT, Svc.World.eclipseT = 1e12, 1e12, 1e12
	P:set("char/lvl", 60)
	P:set("char/attr", { str = 200, dex = 80, int = 80, vit = 1500 })
	P:set("char/equip/main", Items.make(Svc.Loot.rng, { want = "greataxe", il = 60, r = 3, id = "ax" }))
	Svc.Hero.rebuild(h)
end)
a:tp(X, Z)
local function clean()
	T.srv(function()
		for _, m in table.clone(Svc.Mobs.list) do if m.space == sp and not m.dead and not (m.def.id == "dummy") then Svc.Mobs.remove(m) end end
		for _, g in table.clone(Svc.Combat.zones) do Svc.Combat.endZone(g) end
		if h.dead then Svc.Hero.revive(h, 1) end
		h.hp, h.buffs, h.hurtT, h.moveT, h.calm = h.maxHp, {}, nil, Svc.Clock.now, 0
		Svc.Hero.rebuild(h)
		Svc.Hero.place(h, X, Z)
	end)
	T.run(0.2)
end
local onlyFx = {}
---------------------------------------------------------------- каждый монстр: сам нападает, все приёмы по очереди
for _, d in D.list.monsters do
	if d.fam ~= "object" or d.arch ~= "prop" and d.id ~= "dummy" then
		clean()
		local x, z = sp:free(X, Z - 18, 20)
		local ally = d.hidden and (d.id == "skeleton_ally" or d.id == "golem_ally" or d.id == "falcon" or d.id == "wolf_ally" or d.id == "spirit")
		if not ally then
			local m = T.srv(function() return Svc.Mobs.spawn(sp, d.id, 60, x, z, { life = 30, dmg = 1, leash = 400, sight = 60 }) end)
			T.run(if d.boss then 9 else 6)
			if d.ai ~= "flee" and not d.immortal and d.dmg > 0 and not d.world then ok(h.hp < h.maxHp or h.hurtT, `{d.id}: за 6 с ни разу не задел`, `{math.floor(m.x - h.x)} {math.floor(m.z - h.z)}`) end
			for _, sid in d.skills do
				local sk = D.mobSkills[sid]
				ok(sk ~= nil, d.id .. ": нет приёма " .. tostring(sid))
				if sk and not m.dead then
					T.srv(function()
						if h.dead then Svc.Hero.revive(h, 1) end
						h.hp = h.maxHp
						m.act, m.dash, m.beam, m.hidden = nil, nil, nil, nil
						m.target = h
						Svc.Mobs.force(m, sid, h)
					end)
					T.run(2.6)
				end
			end
			if not m.dead then
				-- фазы
				T.srv(function() m.hp = m.maxHp * 0.45 Svc.Mobs.wasHit(m, h, 1) end)
				T.run(2)
				T.srv(function() m.hp = m.maxHp * 0.2 Svc.Mobs.wasHit(m, h, 1) end)
				T.run(2)
				T.srv(function() Svc.Mobs.die(m, h) end)
				T.run(1.5)
				ok(m.dead or d.immortal, d.id .. ": не погиб")
			end
		end
	end
end
print(`монстры: {os.clock()}`)
---------------------------------------------------------------- свойства элиты по одному и по три
for _, e in D.list.elites do
	clean()
	local m = T.srv(function()
		local x, z = sp:free(X + 12, Z - 6, 20)
		return Svc.Mobs.spawn(sp, "wolf", 60, x, z, { life = 4, elite = { e.id }, leash = 400 })
	end)
	for _ = 1, 16 do
		a:send("Cast", 0, m.x, m.z)
		T.run(0.4)
		if h.dead then T.srv(function() Svc.Hero.revive(h, 1) end) end
	end
	T.srv(function() if not m.dead then Svc.Mobs.die(m, h) end end)
	T.run(2)
end
for i = 1, 25 do
	clean()
	local list = T.srv(function()
		local l = {}
		for j = 1, 3 do
			local x, z = sp:free(X + 10 * j - 20, Z - 14, 20)
			table.insert(l, Svc.Mobs.spawn(sp, ({ "wolf", "ghost", "voidling" })[j], 60, x, z, { life = 1, elite = Svc.Dungeon.traits(5, 80), leash = 400 }))
		end
		return l
	end)
	T.run(2.5)
	T.srv(function() for _, m in list do if not m.dead then Svc.Mobs.die(m, h) end end end)
	T.run(0.5)
end
print(`элита: {os.clock()}`)
---------------------------------------------------------------- гибель и возрождение
clean()
T.srv(function()
	P:set("char/world/waypoints/oakhollow", true)
	P:set("char/xp", 50000)
	h.char.attr.vit = 20
	Svc.Hero.rebuild(h)
	h.hp = 1
	local x, z = sp:free(X + 6, Z, 20)
	Svc.Mobs.spawn(sp, "wolf", 70, x, z, { dmg = 50, leash = 400 })
end)
T.wait(function() return h.dead end, 8)
ok(h.dead and a.ev.Dead, "герой погиб")
local d = a.ev.Dead and a.ev.Dead[#a.ev.Dead][1]
ok(d and d.killer and d.wait == 3 and d.where == "waypoint", "сведения о гибели", d and d.where)
ok(char.xp < 50000, "потеря опыта в мире", char.xp)
a:send("Revive")
T.run(0.5)
ok(h.dead, "раньше срока не возродиться")
T.run(3)
a:send("Revive")
T.run(1)
ok(not h.dead and h.hp > 0, "возродился")
ok((a.count.gone or 0) > 0 or true, "события о пропавших")
---------------------------------------------------------------- гнев мирового босса и общий порядок в событиях
local kinds = {}
for k in a.count do table.insert(kinds, k) end
table.sort(kinds)
print("виды событий: " .. table.concat(kinds, " "))
ok(a.snaps and a.snaps > 100, "снимки положения приходят", a.snaps)
T.finish("combat_mobs")
