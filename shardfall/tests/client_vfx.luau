--!nocheck
-- Боевые эффекты: у каждого fx из данных и кода сервера есть свой вид; каждое событие, каждое умение героя и монстра играется без ошибок; после паузы ничего не остаётся.
local T = require("./lib")
local M = T.M
T.start()
local Svc, Data, Items = T.Svc, T.Data, T.Items
-- мир не мешает: лагеря, разломы и боссы стоят
T.srv(function()
	for _, q in Svc.World.camps do q.again = 1e12 end
	Svc.World.riftT, Svc.World.bossT, Svc.World.eclipseT = 1e12, 1e12, 1e12
end)
local X, Z = 0, 330
local c = T.client("Tester", 501, "mage", { lvl = 60, x = X, z = Z })
local Ctl, h = c.Ctl, c.h
local Vector3, Color3 = c.ctx.env.Vector3, c.ctx.env.Color3
local mods = {}
c:run(function() for _, m in Ctl.Vfx and c.p.PlayerScripts.Client.Fx:GetChildren() or {} do mods[m.Name] = M.require(c.ctx, m) end end)
T.ok(Ctl.Vfx and Ctl.Floaters and mods.Core, "контроллеры загрузились")
local F, Hit, Shot, Zone = mods.Core, mods.Hit, mods.Shot, mods.Zone
local folder = c:run(function() return Ctl.folder("Vfx") end)
local function count(): number return #folder:GetDescendants() end
local heard = #M.warnings
--- Новые жалобы с прошлого раза: ошибки эффектов ловит Ctl.guard и печатает через warn.
local function quiet(what: string)
	for i = heard + 1, #M.warnings do
		local w = tostring(M.warnings[i])
		if string.find(w, "Vfx") or string.find(w, "Floaters") or string.find(w, "событие") or string.find(w, "нет звука") or string.find(w, "Fx%.") then T.ok(false, what, string.sub(w, 1, 700)) end
	end
	heard = #M.warnings
end
local function rest(sec) -- дать всему догореть
	T.run(sec, 1 / 20)
end

--- Что ещё живо: для сообщения об утечке.
local function left(): string
	local t = {}
	for _, e in F.live do table.insert(t, `{math.floor(e.t * 10) / 10}/{e.life}:{tostring(e.own[1])}`) end
	for uid, ch in mods.Hero.chans do table.insert(t, "удержание " .. uid .. ch.kind) end
	return table.concat(t, " ")
end

---------------------------------------------------------------- у каждого fx свой рецепт
local need = { blast = {}, nova = {}, line = {}, zone = {}, proj = {}, fall = {} }
for _, sk in Data.list.skills do
	local fx = sk.fx
	if sk.type == "slam" or sk.type == "leap" then need[if Hit.LINE[fx] then "line" else "blast"][fx] = true end
	if sk.type == "target" or sk.type == "summon" or sk.type == "trap" then need.blast[fx] = true end
	if sk.type == "proj" then need.proj[fx] = true end
	if sk.type == "nova" or sk.type == "heal" or sk.type == "curse" or sk.type == "drain" then need.nova[fx] = true end
	if sk.type == "zone" then need.zone[fx] = true end
end
for _, sk in Data.list.mobSkills or {} do
	local fx = sk.fx or "hit"
	local k = ({ slam = "blast", barrage = "blast", leap = "blast", blink = "blast", line = "line", proj = "proj", zone = "zone" })[sk.type]
	if k then need[k][fx] = true end
end
for _, fx in { "aftershock", "cataclysm", "bomb", "raise" } do need.blast[fx] = true end
local HAVE = { blast = Hit.BLAST, nova = Hit.NOVA, line = Hit.LINE, zone = Zone.KIND, proj = Shot.LOOK }
for k, list in need do for fx in list do T.ok(k == "fall" or HAVE[k][fx] ~= nil or HAVE.blast[fx] ~= nil or HAVE.nova[fx] ~= nil or HAVE.zone[fx] ~= nil or fx == "rain", `нет вида {k}:{fx}`) end end

---------------------------------------------------------------- каждое событие с каждым fx, без сервера
local function emit(...)
	local a = table.pack(...)
	c:run(function() Ctl.emit(table.unpack(a, 1, a.n)) end)
end
rest(1)
local mob, big = nil, nil
T.srv(function()
	mob = Svc.Mobs.spawn(Svc.Space.world, "wolf", 60, X + 12, Z, { life = 900, dmg = 0, leash = 300 })
	big = Svc.Mobs.spawn(Svc.Space.world, "wolf", 60, X - 12, Z, { life = 900, dmg = 0, leash = 300, elite = { (next(Data.elites)) } })
end)
rest(0.6)
rest(20)
local base = count()
quiet("запуск")
local EL = { "phys", "fire", "cold", "light", "void" }
local me = 501
local n = 0
local function each(list, fn) for k, v in list do n += 1 fn(if type(k) == "string" then k else v, n) T.run(0.07, 0.035) end end
c:run(function() Ctl.State.setSetting("quality", "high") end)
for _, id in { "basic_melee", "cleave", "rend", "viper_strike", "flurry", "execute", "shield_bash", "holy_strike" } do
	local sk = Data.skills[id]
	for i = 1, 2 do c:run(function() Ctl.Vfx.swing(me, sk.fx, X, Z, i, 9, sk.arc or 100, i) end) T.run(0.07, 0.035) end
	emit("cast", 777, id, 0.5, X, Z)
	emit("swing", 777, sk.fx, X, Z, 1, 9, sk.arc or 100, 1, true)
end
each(Hit.BLAST, function(fx, i) emit("blast", fx, X + i % 5 * 6 - 12, Z + 14, 6 + i % 9, EL[i % 5 + 1], 0.5, false) end)
each(EL, function(dt) emit("blast", "hit", X, Z + 8, 9, dt, false, mob.id) emit("blast", "fireball", X, Z + 8, 9, dt, 0) end)
each(Hit.NOVA, function(fx) emit("nova", fx, X, Z, 14, "fire", 1) end)
each(EL, function(dt) emit("chain", dt, { X, Z, X + 12, Z, X + 20, Z + 9 }) emit("nova", dt, X, Z, 9, dt) end)
each(Hit.LINE, function(fx) emit("linefx", fx, X, Z, 0.4, 40, 8, "phys") end)
each(EL, function(dt) emit("linefx", "hit", X, Z, 0.4, 26, 6, dt) emit("conefx", "hit", X, Z, 1, 22, 90, dt, mob.id) emit("ringfx", "hit", X, Z, 34, 11, dt) end)
each({ "fire", "ice", "void", "acid", "sun", "thunder" }, function(fx) emit("conefx", fx, X, Z, 2, 24, 70, "phys", mob.id) emit("ringfx", fx, X, Z, 38, 12, "phys") end)
each({ "meteor", "thunder", "sunlance", "sunfall", "bomb", "rock", "hands", "ice", "void", "root", "spit", "fire", "cold", "light", "phys" }, function(fx) emit("fall", fx, X, Z + n % 20, 8, 0.7) end)
emit("rain", "rain", X, Z, 13, 0.45, 1.1)
emit("rain", "rain", X, Z, 24, 0.45, 3.5)
each(Zone.KIND, function(fx, i) emit("zone", "z" .. i, fx, X, Z, 9 + i % 6, 2 + i % 3, EL[i % 5 + 1], if i % 3 == 0 then mob.id else false, 1 + i % 2) if i % 4 == 0 then emit("zend", "z" .. i) end end)
each(Shot.LOOK, function(fx, i)
	emit("proj", i, fx, X, h.y, Z, math.sin(i), math.cos(i), 60, 60, 2, EL[i % 5 + 1], if i % 3 == 0 then mob.id else false, "b0a0ff", if i % 2 == 0 then me else false)
	T.run(0.1, 0.05)
	if i % 2 == 0 then emit("pturn", i, X + 5, Z + 5, 1, 0) end
	if i % 3 ~= 1 then emit("pend", i, X + 8, Z + 8, true) end
end)
quiet("события ударов")
each({ "c", "r", "l", "k" }, function(k) for i, dt in EL do emit("tele", k, X + i * 3, Z, 14, if k == "k" then 80 else 6, i, 0.6 + i * 0.1, dt, if i == 5 then "void" else false, if i % 2 == 0 then mob.id else nil) end end)
emit("tele", "c", X, Z, 4, 0, 0, 1, "void", "spawn")
each({ "rush", "dance", "vault" }, function(fx) emit("dash", me, fx, X, Z, X + 20, Z, 0.3) emit("dash", 777, fx, X, Z, X + 20, Z, 0.3) end)
emit("leap", me, X, Z, X + 15, Z, 0.4)
each({ "blink", "shadowstep" }, function(fx) emit("blink", me, fx, X, Z, X + 18, Z + 4) end)
for id, sk in Data.skills do if sk.type == "buff" or sk.aura or sk.type == "aura" then n += 1 emit("buff", me, sk.fx, id, 18) T.run(0.07, 0.035) end end
each({ "heal", "divine" }, function(fx) emit("buff", me, fx, "heal", false) end)
each({ "ballista", "totem", "spiketrap", "firetrap", "orbit" }, function(fx, i)
	emit("gadget", "g" .. i, fx, X + i % 7, Z, 2, me, 9, 3)
	T.run(0.2, 0.05)
	emit("gshot", "g" .. i, X + 20, Z)
	if i % 2 == 0 then emit("gend", "g" .. i, true) end
end)
for i = 1, 4 do emit("flick", me, X + i, Z, mob.id) end
emit("chan", me, "whirlwind", 0, 10)
T.run(0.4, 0.05)
emit("chend", me)
for i = 1, 6 do emit("beam", me, i * 0.2, 46) T.run(0.08, 0.04) end
emit("chend", me)
emit("dodge", me, 1, 0)
for id in Data.flasks do emit("drink", me, id) end
emit("level", h.id, me, 61)
emit("revive", me, X, Z)
emit("hdie", me)
quiet("события героев")
each({ "rock", "spit", "bomb", "fire", "ice", "void", "web" }, function(fx) emit("lob", mob.id, X + 20, Z, 0.8, fx) end)
emit("mleap", mob.id, X, Z, X + 20, Z, 0.5)
each({ "fire", "void", "ice", false }, function(fx) emit("mdash", mob.id, X, Z, X + 30, Z, 0.4, fx or nil) end)
each({ "sun", "void", "cold", "fire", "phys" }, function(dt) emit("mbeam", mob.id, X, Z, 0, 3, 50, 5, 1.2, 38, dt, c:run(Ctl.now)) end)
each({ "burrow", "splash", "shadowstep" }, function(fx) emit("mhide", big.id, X, Z, fx) T.run(0.1, 0.05) emit("mshow", big.id, X + 4, Z, fx) end)
emit("mblink", big.id, X, Z, X + 20, Z)
emit("act", mob.id, Data.list.mobSkills and Data.list.mobSkills[1].id or "bite", 0.8, 0, X, Z)
emit("stun", mob.id, 1, "stun")
emit("stun", mob.id, 1, "freeze")
emit("phase", big.id, 2)
for kind = 0, 7 do for dt = 0, 4 do emit("dmg", { if kind == 3 or kind == 5 then h.id else mob.id, 130 + kind * 900 * dt, kind + dt * 10 }) end end
emit("xp", 130)
emit("xp", 50)
emit("v", 100, 100, 10, 10, 50, 50, 16, 0)
emit("v", 100, 100, 10, 10, 0, 50, 16, 0)
c:run(function()
	local p = Vector3.new(X, h.y + 3, Z)
	Ctl.Vfx.burst(p, { color = "ff8080", n = 20, size = 1, speed = 10, life = 0.8 })
	Ctl.Vfx.ring(X, Z, 9, Color3.new(1, 1, 0), 0.5)
	Ctl.Vfx.level(Ctl.player)
	for _, name in { "hit", "boom", "spawn", "fire", "heal", "divine", "aura", "blizzard", "level", "revive", "crack", "совсем незнакомое" } do Ctl.Vfx.play(name, { x = X, z = Z, r = 8, len = if name == "crack" then 30 else nil, w = 6, sec = if name == "blizzard" then 2 else nil }) end
	Ctl.Floaters.text(p, "Проверка", "ffffff", 20)
	Ctl.Floaters.number(p, 1e6, 1)
end)
T.run(0.3, 0.05)
quiet("события монстров")
local peak = count()
for _, i in { mob, big } do T.srv(function() Svc.Mobs.die(i, h) end) end
rest(6)
T.ok(#F.live == 0, "эффекты закончились", #F.live)
rest(36)
T.ok(F.idle(), "ничего не догорает", left())
T.ok(math.abs(F.load) < 1, "счётчик частиц сошёлся", F.load)
T.ok(count() <= base + 24, "экземпляры вернулись к исходному", `{base} → {peak} → {count()}`)

---------------------------------------------------------------- настоящие умения героя: сервер бьёт по живым монстрам
local sp = Svc.Space.world
c:admin("skills")
local function gear(want, k)
	T.srv(function()
		local it = Items.make(Svc.Loot.rng, { want = want, il = 60, r = 3, id = "t" .. want })
		Svc.Hero.of[c.p].P:set("char/equip/" .. k, it)
	end)
end
local dummies = {}
T.srv(function() for i = 1, 5 do dummies[i] = Svc.Mobs.spawn(sp, "wolf", 60, X + i * 3 - 9, Z - 12, { life = 4000, dmg = 0, leash = 300 }) end end)
T.run(0.4)
local seen = {}
for kind, l in { proj = 1, swing = 1, blast = 1, nova = 1, zone = 1, linefx = 1, fall = 1, rain = 1, chain = 1, dash = 1, leap = 1, blink = 1, buff = 1, gadget = 1, beam = 1, chend = 1, flick = 1 } do c:run(function() Ctl.ev(kind, function() seen[kind] = (seen[kind] or 0) + 1 end) end) end
local function wear(a, b)
	if a then gear(a, "main") end
	T.srv(function() Svc.Hero.of[c.p].P:set("char/equip/off", nil) end)
	if b then gear(b, "off") end
	T.srv(function() Svc.Inv.changed(h) end)
end
local last
for _, sk in Data.list.skills do
	local set = if sk.weapon == "bow" then "bow" elseif sk.weapon == "melee" or sk.weapon == "shield" then "sword" else "wand"
	if set ~= last then
		last = set
		if set == "bow" then wear("bow", "quiver") elseif set == "sword" then wear("sword", "shield") else wear("wand", "tome") end
	end
	T.srv(function()
		Svc.Skills.stopAll(h)
		h.cds, h.busy, h.auras, h.channel = {}, 0, {}, nil
		h.hp, h.mp = h.maxHp, h.maxMp
		h.P:set("char/skills/" .. sk.id, { lvl = 12, xp = 0, runes = {} })
		h.char.bar = { ["1"] = sk.id, ["6"] = if sk.ult then sk.id else nil }
		Svc.Hero.move(h, sp, X, Z)
	end)
	local slot = if sk.hid then 0 elseif sk.ult then 6 else 1
	c:run(function() Ctl.Net.send("Cast", slot, X, Z - 14) end)
	if sk.type == "beam" or sk.type == "spin" then
		c:run(function() Ctl.emit("chan", me, sk.id, 0, 10) end)
		T.run(0.6, 1 / 20)
		c:run(function() Ctl.Net.send("Release") end)
	end
	T.run(0.55, 1 / 20)
	quiet("умение " .. sk.id)
end
for _, k in { "proj", "swing", "blast", "nova", "zone", "linefx", "fall", "rain", "chain", "dash", "leap", "blink", "buff", "gadget", "beam", "flick" } do T.ok(seen[k], "сервер прислал событие " .. k) end
T.srv(function() for _, m in dummies do Svc.Mobs.remove(m) end Svc.Skills.stopAll(h) end)

---------------------------------------------------------------- приёмы монстров
local list = {}
for _, sk in Data.list.mobSkills or {} do table.insert(list, sk) end
local kinds = {}
for _, d in Data.list.monsters do for _, sid in d.skills or {} do local id = if type(sid) == "table" then sid[1] else sid kinds[id] = kinds[id] or d.id end end
c:run(function() Ctl.State.setSetting("quality", "low") end)
local group = 6
local function sweep() for _, m in table.clone(Svc.Mobs.list) do if not m.dead then Svc.Mobs.remove(m) end end end
for i = 1, #list, group do
	local ms = {}
	T.srv(function()
		h.hp = h.maxHp
		for j = 0, group - 1 do
			local sk = list[i + j]
			if sk then
				local m = Svc.Mobs.spawn(sp, kinds[sk.id] or "wolf", 60, X + j * 8 - 20, Z - 18, { life = 4000, dmg = 0.01, leash = 300 })
				m.target = h
				ms[j + 1] = m
				Svc.Mobs.force(m, sk.id, h)
			end
		end
	end)
	T.run(1.7, 1 / 15)
	T.srv(function()
		for _, m in ms do if not m.dead and not m.boss then Svc.Mobs.die(m, h) end end
		sweep()
	end)
	quiet("приёмы " .. (list[i].id or i))
end
rest(4)
T.srv(sweep)
rest(26)
quiet("тишина")
T.ok(F.idle(), "после боя пусто", left())
T.ok(count() <= base + 24, "после боя экземпляры вернулись", `{base} → {count()}`)
-- модели берутся из запаса повторно: десятый выстрел должен быть того же размера, что и первый
local function biggest(): number
	local m = 0
	for _, e in F.live do
		for _, o in e.own do
			local ok, part = pcall(function() return o:IsA("BasePart") end)
			if ok and part and o.CFrame.Position.Y < 5000 then m = math.max(m, o.Size.X, o.Size.Y, o.Size.Z) end
		end
	end
	return m
end
for fx in Shot.LOOK do
	local first, last
	for i = 1, 10 do
		c:run(function() Shot.fly("same" .. fx, fx, X, 3, Z, 1, 0, 40, 30, 1.2, "phys") end)
		T.run(0.12, 1 / 30)
		last = biggest()
		first = first or last
		T.run(1.6, 1 / 15)
	end
	T.ok(first > 0 and last < first * 1.1 + 0.05, "снаряд не растёт: " .. fx, `{first} → {last}`)
end
quiet("снаряды подряд")
T.finish("client_vfx")
