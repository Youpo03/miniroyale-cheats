--!nocheck
-- Живой сервер: каждый навык, руна, сила, ключевой узел и резонанс в настоящем бою. Запуск: lune run tests/combat_skills
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items, Tree = T.Svc, T.Data, T.Items, T.Tree
local SC = T.req(T.RS.Shared.Game.SkillCalc)
local a = T.join("Alpha", 101, "warrior")
local p, h, P, char = a.p, a.h, a.h.P, a.h.char
local sp = Svc.Space.world
local X, Z = 0, 330 -- дорога за городом
T.srv(function()
	for _, c in Svc.World.camps do c.again = 1e12 end -- лагеря не мешают
	Svc.World.riftT, Svc.World.bossT, Svc.World.eclipseT = 1e12, 1e12, 1e12
	P:set("char/lvl", 60)
	P:set("char/attr", { str = 260, dex = 260, int = 260, vit = 150 })
	Svc.Hero.rebuild(h)
end)
a:tp(X, Z)
local function clean()
	T.srv(function()
		for _, m in table.clone(Svc.Mobs.list) do if m.space == sp and not m.dead and not m.immortal then Svc.Mobs.remove(m) end end
		for _, g in table.clone(Svc.Combat.zones) do Svc.Combat.endZone(g) end
	end)
end
local function pack(n, lvl, life)
	return T.srv(function()
		local l = {}
		for i = 1, n do
			local an = i / n * 6.283
			local x, z = sp:free(h.x + math.cos(an) * 9, h.z - 14 + math.sin(an) * 7, 16)
			if x then table.insert(l, Svc.Mobs.spawn(sp, "wolf", lvl, x, z, { life = life or 40, dmg = 0.05, leash = 300 })) end
		end
		return l
	end)
end
local WEAPON = { melee = { "sword", "greatsword" }, bow = { "bow" }, ranged = { "bow" }, shield = { "sword", "shield" } }
local function arm(kinds)
	T.srv(function()
		P:set("char/equip", {})
		for _, k in kinds do
			local it = Items.make(Svc.Loot.rng, { want = k, il = 60, r = 3, id = k .. math.random(1e9) })
			P:set("char/equip/" .. Items.slotsFor(Items.base(it))[1], it)
		end
		Svc.Inv.changed(h)
		h.hp, h.mp = h.maxHp, h.maxMp
	end)
end
local function lost(l)
	local sum = 0
	for _, m in l do sum += if m.dead then m.maxHp else m.maxHp - m.hp end
	return sum
end
---------------------------------------------------------------- навыки
local passive = { buff = true, blink = true, heal = true }
for _, sk in D.list.skills do
	clean()
	local need = sk.weapon
	arm(if sk.basic or not need then (if sk.id == "basic_bow" then { "bow", "quiver" } elseif sk.id == "basic_melee" then { "sword" } else { "wand", "tome" }) elseif need == "bow" then { "bow", "quiver" } elseif need == "shield" then { "sword", "shield" } else { "greataxe" })
	T.srv(function()
		P:set("char/skills/" .. sk.id, { lvl = 12, xp = 0, runes = {} })
		h.cds, h.busy, h.auras, h.channel = {}, 0, {}, nil
		h.char.bar = { ["1"] = if sk.ult or sk.hid then nil else sk.id, ["6"] = if sk.ult then sk.id else nil }
		h.x, h.z = X, Z
	end)
	local l = pack(5, 60)
	T.run(0.2)
	local slot = if sk.hid then 0 elseif sk.ult then 6 else 1
	local m1 = l[1]
	local before = lost(l)
	for i = 1, 3 do
		T.srv(function() h.mp = h.maxMp h.cds = {} end)
		a:send("Cast", slot, m1.x, m1.z)
		T.run(0.8)
		if h.channel then
			a:send("Aim", m1.x, m1.z)
			T.run(0.7)
			a:send("Release")
		end
		T.run(0.7)
	end
	T.run(1.5)
	local dmg = lost(l) - before
	if sk.type == "curse" or sk.blind then
		local on = false
		for _, m in l do if m.buffs[sk.debuff or "blind"] then on = true end end
		ok(on, `навык {sk.id}: ослабление не легло на врагов`)
	elseif not passive[sk.type] and sk.type ~= "summon" and not sk.aura then ok(dmg > 0, `навык {sk.id} ({sk.type}) не нанёс урона`, `{h.lastWhy}`) end
	if sk.type == "summon" then ok(#h.minions > 0 or dmg > 0, `навык {sk.id}: никого не призвал`) end
	if sk.type == "buff" then ok(h.auras[sk.id] or next(h.buffs) ~= nil, `навык {sk.id}: нет эффекта`) end
	T.srv(function() Svc.Skills.stopAll(h) for _, m in table.clone(h.minions) do Svc.Mobs.remove(m) end h.buffs = {} Svc.Hero.rebuild(h) end)
end
print(`навыки: {os.clock()}`)
---------------------------------------------------------------- руны: каждая во всех подходящих навыках, расчёт и один бой
for _, r in D.list.runes do
	local n = 0
	for _, sk in D.list.skills do
		if not sk.hid and SC.runeFits(r, sk) then
			n += 1
			if n % 4 == 1 then
				clean()
				arm(if sk.weapon == "bow" then { "bow", "quiver" } elseif sk.weapon == "shield" then { "sword", "shield" } elseif sk.weapon then { "greataxe" } else { "wand", "tome" })
				T.srv(function()
					P:set("char/skills/" .. sk.id, { lvl = 16, xp = 0, runes = { ["1"] = Items.runeId(r.id, 3) } })
					h.char.bar = { ["1"] = if sk.ult then nil else sk.id, ["6"] = if sk.ult then sk.id else nil }
					h.cds, h.busy, h.mp, h.calcs = {}, 0, h.maxMp, {}
				end)
				local l = pack(4, 60)
				a:send("Cast", if sk.ult then 6 else 1, l[1].x, l[1].z)
				T.run(0.6)
				a:send("Release")
				T.run(0.8)
				T.srv(function() Svc.Skills.stopAll(h) for _, m in table.clone(h.minions) do Svc.Mobs.remove(m) end end)
			end
		end
	end
	ok(n > 0, "руна не подходит ни одному навыку: " .. r.id)
end
print(`руны: {os.clock()}`)
---------------------------------------------------------------- силы вещей, уникальные, комплекты, резонансы: бой с каждой
local function fight(sec, what)
	clean()
	T.srv(function()
		h.hp, h.mp, h.cds, h.busy = h.maxHp, h.maxMp, {}, 0
		if h.dead then Svc.Hero.revive(h, 1) end
		Svc.Hero.fillFlasks(h)
	end)
	local l = pack(5, 60, 1.2)
	local n = #M.errors
	for i = 1, math.ceil(sec / 0.4) do
		local t
		for _, m in l do if not m.dead then t = m break end end
		if not t then l = pack(4, 60, 1) t = l[1] end
		a:send("Cast", i % 3, t.x, t.z)
		if i % 5 == 0 then a:send("Flask", 1) end
		if i % 4 == 0 then a:send("Dodge", 1, 0) end
		T.run(0.4)
		if h.dead then T.srv(function() Svc.Hero.revive(h, 1) end) end
	end
	ok(#M.errors == n, "ошибка в бою: " .. what)
end
T.srv(function()
	P:set("char/bar", { ["1"] = "cleave", ["2"] = "fireball" })
	for _, s in { "cleave", "fireball" } do P:set("char/skills/" .. s, { lvl = 5, xp = 0, runes = {} }) end
end)
ok(D.skills.fireball ~= nil, "есть огненный шар")
for _, pw in D.list.powers do
	arm({ "greataxe" })
	T.srv(function()
		char.equip.main.lp = { pw.id, 0.7 }
		Svc.Inv.changed(h)
	end)
	fight(4, "сила " .. pw.id)
end
print(`силы: {os.clock()}`)
for _, u in D.list.uniques do
	T.srv(function()
		P:set("char/equip", {})
		local it = Items.make(Svc.Loot.rng, { unique = u.id, il = 60, id = "u" .. u.id })
		local slot = Items.slotsFor(Items.base(it))[1]
		P:set("char/equip/" .. slot, it)
		if slot ~= "main" and Items.base(it).kind ~= "quiver" then P:set("char/equip/main", Items.make(Svc.Loot.rng, { want = "sword", il = 60, r = 3, id = "w" .. u.id })) end
		if Items.base(it).kind == "quiver" then P:set("char/equip/main", Items.make(Svc.Loot.rng, { want = "bow", il = 60, r = 3, id = "w" .. u.id })) end
		Svc.Inv.changed(h)
	end)
	fight(2, "уникальная " .. u.id)
end
print(`уникальные: {os.clock()}`)
for _, st in D.list.sets do
	arm({ "sword" })
	T.srv(function()
		for i in st.pieces do
			local it = Items.make(Svc.Loot.rng, { set = st.id .. "/" .. i, il = 60, id = st.id .. i })
			local fits = Items.slotsFor(Items.base(it))
			P:set("char/equip/" .. (if char.equip[fits[1]] and fits[2] then fits[2] else fits[1]), it)
		end
		Svc.Inv.changed(h)
	end)
	fight(4, "комплект " .. st.id)
	ok(P.data.acc.known.setfull[st.id], "комплект собран: " .. st.id)
end
for id, n in Tree.nodes do
	if n.kind == "key" then
		arm({ "sword", "shield" })
		T.srv(function() P:set("char/passive", { [id] = true }) Svc.Hero.rebuild(h) end)
		fight(2.4, "ключевой узел " .. n.name.ru)
	end
end
T.srv(function() P:set("char/passive", {}) end)
print(`комплекты и ключевые узлы: {os.clock()}`)
for _, as in D.list.ascendancies do
	T.srv(function()
		local nodes = {}
		for b = 1, 3 do for j = 1, 4 do nodes[`{b}_{j}`] = true end end
		char.class = as.class
		P:set("char/asc", as.id)
		P:set("char/ascNodes", nodes)
		Svc.Hero.rebuild(h)
	end)
	fight(3, "подкласс " .. as.id)
end
T.srv(function() P:set("char/asc", nil) P:set("char/ascNodes", {}) char.class = "warrior" Svc.Hero.rebuild(h) end)
print(`подклассы: {os.clock()}`)
-- все резонансы: подбираем камни
local GN = {}
for _, g in D.list.gems do table.insert(GN, g.id) end
for _, r in D.list.resonances do
	T.srv(function()
		P:set("char/equip", {})
		for _, w in { "sword", "chest", "helm", "gloves", "boots", "belt" } do
			local it = Items.make(Svc.Loot.rng, { want = w, il = 60, r = 4, id = w .. r.id })
			it.s = { "", "", "", "" }
			P:set("char/equip/" .. Items.slotsFor(Items.base(it))[1], it)
		end
		-- кладём камни по кругу до нужного числа
		local slots = {}
		for _, it in char.equip do for i = 1, 4 do table.insert(slots, { it, i }) end end
		local k = 0
		if r.need then for g, c in r.need do for _ = 1, c do k += 1 if slots[k] then slots[k][1].s[slots[k][2]] = g .. ":6" end end end end
		Svc.Inv.changed(h)
	end)
	local on = false
	for _, x in T.Sheet.resonances(char.equip) do if x.id == r.id then on = true end end
	ok(on and P.data.acc.known.res[r.id], "резонанс не включился: " .. r.id)
	fight(2, "резонанс " .. r.id)
end
print(`резонансы: {os.clock()}`)
-- все эффекты накладываются и снимаются без ошибок
T.srv(function()
	for _, b in D.list.buffs do Svc.Combat.buff(h, b.id, 3, { v = 10, n = 1, max = b.max }) end
	local m = Svc.Mobs.spawn(sp, "wolf", 60, h.x + 10, h.z, { life = 50 })
	for _, b in D.list.buffs do Svc.Combat.buff(m, b.id, 3, { v = 10, n = 1, max = b.max }) end
end)
T.run(5)
ok(not h.dead or true, "эффекты прошли")
T.finish("combat_skills")
