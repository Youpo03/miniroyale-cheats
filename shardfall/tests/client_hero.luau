--!nocheck
-- Свой герой целиком: ввод, предсказание приёмов, очередь, луч и вихрь, рывки и прыжки, уклонение, фляги, отказы, гибель, перенос, клавиши, касания.
local T = require("./lib")
local M = T.M
T.start()
local Svc, Data = T.Svc, T.Data
local V3 = require("@lune/roblox").Vector3
local ws = M.game:GetService("Workspace")
local WorldMap = T.req(T.RS.Shared.Game.WorldMap)

-- ровная открытая поляна вдали от построек: вокруг на 48 студов можно ходить
local function meadow(x0, z0)
	return T.srv(function()
		local sp = Svc.Space.world
		for i = 0, 9000 do
			local a, r = i * 2.4, 14 * math.sqrt(i)
			local x, z = x0 + math.cos(a) * r, z0 + math.sin(a) * r
			local ok = sp:cell(x, z) == 1 and WorldMap.regionAt(x, z) ~= "town" and not WorldMap.placeAt(x, z, 40)
			for k = 0, 15 do
				if not ok then break end
				local dx, dz = math.cos(k * math.pi / 8), math.sin(k * math.pi / 8)
				ok = sp:clear(x, z, x + dx * 48, z + dz * 48) and sp:cell(x + dx * 46, z + dz * 46) == 1 and math.abs(sp:height(x + dx * 40, z + dz * 40) - sp:height(x, z)) < 10
			end
			if ok then return x, z end
		end
		return nil
	end)
end
local c = T.client("Hero", 701, "warrior", { lvl = 40 })
local h, Ctl, ctx = c.h, c.Ctl, c.ctx
local px, pz = meadow(h.x, h.z)
T.ok(px, "нашлась поляна")
if not px then T.finish("client_hero") return end
local Hero, Skill, Input = Ctl.Hero, Ctl.Skill, Ctl.Input
T.ok(Hero and Skill and Input and Ctl.Cam, "модули загрузились")

-- что дошло до сервера
local log, denied = {}, {}
T.srv(function()
	local old = Svc.Skills.cast
	Svc.Skills.cast = function(who, slot, x, z)
		local ok, why = old(who, slot, x, z)
		table.insert(log, { slot = slot, ok = ok, why = why, t = M.now, x = x, z = z })
		return ok, why
	end
end)
local function count(slot, ok)
	local n = 0
	for _, q in log do if (slot == nil or q.slot == slot) and (ok == nil or q.ok == ok) then n += 1 end end
	return n
end
c:run(function()
	if Ctl.Hud then
		local old = Ctl.Hud.deny
		Ctl.Hud.deny = function(slot, why) table.insert(denied, { slot, why }) return old(slot, why) end
	end
end)
local DIGIT = { ["1"] = "One", ["2"] = "Two", ["3"] = "Three", ["4"] = "Four" }
local function key(k, down) M.key(ctx, DIGIT[k] or k, down) end
local function tap(k)
	key(k, true)
	T.run(0.034)
	key(k, false)
end
local function root() return c.p.Character.HumanoidRootPart end
local function off() local p = root().Position return math.sqrt((p.X - h.x) ^ 2 + (p.Z - h.z) ^ 2) end
local function strikes() return h.strikes or 0 end
local function go(x, z)
	T.srv(function() Svc.Hero.move(h, Svc.Space.world, x, z) end)
	T.run(0.9)
end
-- навести мышь на точку мира через настоящую камеру
local function point(x, z, y)
	local p = c:run(function() return ws.CurrentCamera:WorldToViewportPoint(V3.new(x, y or root().Position.Y - 3, z)) end)
	M.mouse(ctx, p.X, p.Y)
	T.run(0.05)
end
local function bar(list)
	for i, id in list do
		local ok, why = c:run(function() return Ctl.quiet("Skill.bar", i, id) end)
		T.ok(ok, "умение на панель: " .. id, why)
	end
	T.run(0.2)
end
local function mob(id)
	c:admin("spawn " .. id .. " 1")
	T.run(0.3)
	return T.srv(function()
		for _, t in h.space:near(h.x, h.z, 40, 2) do if t.def.id == id and not t.dead then return t end end
	end)
end
local function clear() c:admin("kill") T.run(0.3) end

---------------------------------------------------------------- вход, камера, ходьба
c:admin("skills")
c:admin("god")
go(px, pz)
clear()
T.ok(Hero.root == root() and Hero.alive and Hero.maxHp == h.maxHp, "герой узнал своё тело и запасы", `{Hero.hp}/{Hero.maxHp} сервер {h.maxHp}`)
do
	local cam = ws.CurrentCamera
	local d = (cam.CFrame.Position - root().Position).Magnitude
	T.ok(math.abs(d - 34) < 2, "камера на начальном расстоянии", d)
	T.ok(cam.CFrame.LookVector.Y < -0.5 and cam.CFrame.LookVector.Y > -0.8, "камера смотрит сверху-сзади", cam.CFrame.LookVector.Y)
	T.ok(c.p.CameraMinZoomDistance == 10 and c.p.CameraMaxZoomDistance == 60, "пределы камеры")
	M.wheel(ctx, -1)
	T.run(1)
	T.ok(h.P.data.acc.settings.zoom and h.P.data.acc.settings.zoom > 35, "расстояние камеры запомнилось", h.P.data.acc.settings.zoom)
end
local hum = c.p.Character.Humanoid
T.ok(math.abs(hum.WalkSpeed - h.sheet.walk) < 0.1, "скорость ходьбы от сервера", hum.WalkSpeed)
-- физики в имитации нет: бежим сами, как бежал бы Humanoid
local function run(dx, dz, sec)
	hum:Move(V3.new(dx, 0, dz))
	local t = M.now
	while M.now - t < sec do
		if not Hero.moving then root().CFrame += V3.new(dx, 0, dz) * hum.WalkSpeed / 30 end
		M.step(1 / 30)
	end
	hum:Move(V3.zero)
end
run(1, 0, 1.5)
run(-1, 0, 1.5)
T.ok(strikes() == 0 and off() < 1.5, "обычный бег сервер не возвращает", `{strikes()} {off()}`)

---------------------------------------------------------------- основная атака
bar({ "cleave", "leap_slam", "bull_rush", "whirlwind", "aura_might" })
local m = mob("thornling")
T.ok(m, "монстр появился")
go(m.x + 5, m.z)
point(m.x, m.z, m.y + 1)
local _, _, e = c:run(function() return Input.aim() end)
T.ok(Ctl.Entities == nil or e and e.id == m.id, "прицел нашёл монстра под курсором", e and e.id)
local swung = 0
c:run(function()
	local V = Ctl.Vfx or {}
	local old = V.swing
	V.swing = function(...) swung += 1 if old then return old(...) end end
	Ctl.Vfx = V
end)
local shown = {}
c:run(function() Ctl.ev("cast", function(uid, id, sec) if uid == 701 then table.insert(shown, { id, sec }) end end) end)
table.clear(log)
local hp = m.hp
M.mouse(ctx, "MouseButton1", true, false)
T.run(0.05)
M.mouse(ctx, "MouseButton1", false, false)
T.run(1)
T.ok(count(0, true) == 1 and #log == 1, "щелчок — один удар", #log)
T.ok(m.dead or m.hp < hp, "удар нанёс урон", `{hp} → {m.hp}`)
T.ok(swung == 1, "взмах показан сразу", swung)
T.ok(#shown == 1 and shown[1][1] == "basic_melee" and shown[1][2] > 0, "свой приём объявлен эффектам один раз", #shown)
-- удержание: ни одного отказа и темп как у сервера
table.clear(log)
local cast = c:run(function() return Skill.calc(Input and Ctl.State.barSkill(0)).cast end)
M.mouse(ctx, "MouseButton1", true, false)
T.run(4)
M.mouse(ctx, "MouseButton1", false, false)
T.run(0.3)
local want = 4 / cast
T.ok(count(0, false) == 0, "удержание: сервер принял все удары", count(0, false))
T.ok(math.abs(count(0, true) - want) <= 1.6, "удержание: темп атаки", `{count(0, true)} из {want}`)
local n0 = #log
T.run(1)
T.ok(#log == n0, "отпустили — атака прекратилась")

---------------------------------------------------------------- умение: мана, очередь, перезарядка, повтор
table.clear(log)
T.run(1)
local mp0 = Hero.mp
local cost = c:run(function() return Skill.calc("cleave").mana end)
key("Q", true)
T.ok(math.abs(Hero.mp - (mp0 - cost)) < 0.01, "мана списана сразу", `{mp0} → {Hero.mp}, цена {cost}`)
T.run(0.05)
key("Q", false)
T.run(0.25)
T.ok(count(1, true) == 1, "умение дошло до сервера", #log)
T.ok(math.abs(Hero.mp - h.mp) < 3, "мана сходится с сервером", `{Hero.mp} / {h.mp}`)
-- очередь: нажато за 0.2 с до конца прошлого приёма
T.run(1)
table.clear(log)
local cc = c:run(function() return Skill.calc("cleave").cast end)
point(h.x + 22, h.z + 4)
tap("Q")
T.run(math.max(0, cc - 0.034 - 0.2))
tap("E")
T.run(0.5)
T.ok(count(1, true) == 1 and count(2, true) == 1 and count(nil, false) == 0, "нажатое заранее выполнилось само", `{count(1, true)} {count(2, true)} {count(nil, false)}`)
local left, total = c:run(function() return Skill.cd(2) end)
T.ok(total > 0 and math.abs(left - (h.cds.leap_slam - Svc.Clock.now)) < 0.15, "перезарядка сходится", `{left} / {h.cds.leap_slam and h.cds.leap_slam - Svc.Clock.now}`)
table.clear(denied)
table.clear(log)
tap("E")
T.run(0.3)
T.ok(#log == 0 and #denied == 1 and denied[1][2] == "cd", "перезарядка: отказ объяснён, запрос не ушёл", #denied)
-- удержание повторяет умение
key("Q", true)
T.run(cc * 3 + 0.2)
key("Q", false)
T.ok(count(1, true) >= 3 and count(1, false) == 0, "удержание повторяет умение", count(1, true))
T.run(1)

---------------------------------------------------------------- рывок, прыжок, скачок
local ends = {}
c:run(function()
	Ctl.ev("dash", function(uid, _, _, _, x, z) if uid == 701 then ends.dash = { x, z } end end)
	Ctl.ev("leap", function(uid, _, _, x, z) if uid == 701 then ends.leap = { x, z } end end)
	Ctl.ev("blink", function(uid, _, _, _, x, z) if uid == 701 then ends.blink = { x, z } end end)
end)
--- Перемещение клавишей: где кончилось у клиента и у сервера, были ли возвраты.
local function trip(name, k, kind, dx, dz, least)
	go(px, pz)
	clear()
	T.srv(function() h.cds = {} end)
	c:run(function() Ctl.emit("cd", kind[1], 0, 0) end)
	T.run(0.3)
	local s0, p0 = strikes(), root().Position
	point(p0.X + dx, p0.Z + dz)
	ends[kind[2]] = nil
	tap(k)
	T.run(1.1)
	local p, to = root().Position, ends[kind[2]]
	local moved = math.sqrt((p.X - p0.X) ^ 2 + (p.Z - p0.Z) ^ 2)
	T.ok(to ~= nil, name .. ": сервер принял")
	if not to then return end
	local far = math.sqrt((p.X - to[1]) ^ 2 + (p.Z - to[2]) ^ 2)
	T.ok(moved > least, name .. ": герой переместился", moved)
	T.ok(far < 3, name .. ": клиент и сервер сошлись", far)
	T.ok(off() < 3 and strikes() == s0, name .. ": без возврата", `{off()} {strikes() - s0}`)
	T.ok(root().AssemblyLinearVelocity.Magnitude < 1 and not Hero.moving, name .. ": скорость погашена")
	T.ok(math.abs(p.Y - 3 - Svc.Space.world:height(p.X, p.Z)) < 1.6, name .. ": стоит на земле", p.Y - 3 - Svc.Space.world:height(p.X, p.Z))
end
trip("прыжок", "E", { "leap_slam", "leap" }, 18, 14, 18)
trip("рывок", "R", { "bull_rush", "dash" }, -20, 6, 28)
bar({ "fireball", "teleport", "vault_back", "void_beam", "shadow_step", "ult_assassin" })
trip("скачок", "E", { "teleport", "blink" }, 16, -18, 20)
trip("отскок", "R", { "vault_back", "dash" }, 20, 0, 20)
-- высшее умение тени: двенадцать прыжков между целями
do
	go(px, pz)
	clear()
	c:admin("spawn thornling 4")
	T.run(0.6)
	T.srv(function() h.mp = h.maxMp end)
	local s0 = strikes()
	table.clear(log)
	tap("X")
	T.run(3)
	T.ok(count(6, true) == 1, "череда ударов: сервер принял", log[1] and log[1].why)
	T.ok(strikes() == s0 and off() < 3, "череда ударов: без возврата", strikes() - s0)
	clear()
end

---------------------------------------------------------------- луч и вихрь
go(px, pz)
T.srv(function() h.mp = h.maxMp Svc.Hero.vitals(h) end)
T.run(0.3)
local p0 = root().Position
point(p0.X + 20, p0.Z)
key("F", true)
T.run(0.5)
T.ok(h.channel ~= nil and h.channel.sk.id == "void_beam", "луч начался")
T.ok(hum.WalkSpeed < h.sheet.walk * 0.6, "луч замедляет", hum.WalkSpeed)
T.ok(c:run(function() return Skill.state(4).on end) == true, "луч отмечен включённым")
point(p0.X, p0.Z + 20)
T.run(0.3)
T.ok(h.channel and math.abs((h.channel.yaw - math.atan2(0, -20) + math.pi) % (2 * math.pi) - math.pi) < 0.15, "луч идёт за курсором", h.channel and h.channel.yaw)
T.run(1.5)
T.ok(h.channel ~= nil, "луч держится, пока зажата клавиша")
key("F", false)
T.run(0.2)
T.ok(h.channel == nil and math.abs(hum.WalkSpeed - h.sheet.walk) < 0.1, "отпустили — луч погас", hum.WalkSpeed)
-- короткое касание во время другого приёма: луч зажигается из очереди и гаснет сам
T.run(0.6)
table.clear(log)
M.mouse(ctx, "MouseButton1", true, false)
T.run(0.034)
M.mouse(ctx, "MouseButton1", false, false)
T.run(math.max(0, c:run(function() return Skill.calc(Ctl.State.barSkill(0)).cast end) - 0.25))
tap("F")
local lit = false
for _ = 1, 30 do M.step(1 / 30) lit = lit or h.channel ~= nil end
T.ok(lit and count(4, true) == 1, "касание: луч вспыхнул", count(4, true))
T.ok(h.channel == nil and not c:run(function() return Skill.state(4).on end) and Hero.drag == 0, "касание: луч погас сам", h.channel and "горит")
-- открытое окно отпускает клавиши
key("F", true)
T.run(0.3)
T.ok(h.channel ~= nil, "луч снова начался")
key("B", true)
T.run(0.3)
T.ok(c:run(function() return Ctl.Win.isOpen("bag") end), "клавиша открыла рюкзак")
T.ok(h.channel == nil and not c:run(function() return Input.isDown("skill4") end), "окно отпустило луч")
key("B", false)
key("F", false)
tap("I")
T.run(0.2)
T.ok(not c:run(function() return Ctl.Win.isOpen("bag") end), "вторая клавиша закрыла рюкзак")
-- мана кончилась посреди луча
T.srv(function() h.mp = 6 Svc.Hero.vitals(h) end)
T.run(0.3)
key("F", true)
T.run(1.2)
local chans = count(4, true)
T.run(1)
T.ok(count(4, true) - chans <= 3, "без маны луч не дёргается", count(4, true) - chans)
key("F", false)
T.run(0.3)

---------------------------------------------------------------- отказы
table.clear(denied)
table.clear(log)
T.srv(function() h.mp = 0 Svc.Hero.vitals(h) end)
T.run(0.2)
tap("Q")
T.run(0.3)
T.ok(#log == 0 and denied[1] and denied[1][1] == 1 and denied[1][2] == "mana", "без маны: отказ у клиента", denied[1] and denied[1][2])
-- клиент думал, что мана есть, а сервер отказал: предсказание откатывается
T.srv(function() h.mp = h.maxMp Svc.Hero.vitals(h) end)
T.run(1.2)
T.srv(function() h.mp = 0 end)
c:run(function() Ctl.emit("cd", "teleport", 0, 0) end)
table.clear(log)
tap("E")
T.run(0.25)
T.ok(log[1] and log[1].why == "err_mana" and c:run(function() return Skill.cd(2) end) == 0, "отказ сервера вернул перезарядку", log[1] and log[1].why)

---------------------------------------------------------------- уклонение
go(px, pz)
T.srv(function() h.dodgeT = 0 end)
c:run(function() Ctl.emit("cd", "dodge", 0, 0) end)
do
	local s0, a = strikes(), root().Position
	hum:Move(V3.new(0, 0, 1))
	tap("LeftShift")
	T.run(0.45)
	hum:Move(V3.zero)
	local b = root().Position
	T.ok(b.Z - a.Z > 22 and b.Z - a.Z < 30 and math.abs(b.X - a.X) < 0.5, "уклонение по направлению бега", `{b.X - a.X} {b.Z - a.Z}`)
	T.ok((h.dodgeT or 0) > Svc.Clock.now and strikes() == s0 and off() < 2, "уклонение принято", strikes() - s0)
	local l = c:run(function() return Skill.cd("dodge") end)
	T.ok(math.abs(l - (h.dodgeT - Svc.Clock.now)) < 0.15, "перезарядка уклонения", l)
	table.clear(denied)
	tap("LeftShift")
	T.run(0.4)
	T.ok((root().Position - b).Magnitude < 1 and denied[1] and denied[1][1] == "dodge", "второе уклонение рано", denied[1] and denied[1][2])
end
-- толчок от сервера
do
	local a, s0 = root().Position, strikes()
	T.srv(function() Svc.Combat.pull(h, h.x + 10, h.z, 6) end)
	T.run(0.6)
	local d = (root().Position - a).Magnitude
	T.ok(d > 3 and d < 8 and strikes() == s0, "толчок исполнен", d)
end

---------------------------------------------------------------- фляга
do
	clear()
	c:admin("god") -- выключить неуязвимость
	T.srv(function() h.hp = h.maxHp * 0.3 Svc.Hero.vitals(h) end)
	T.run(0.2)
	local ch = h.char.flasks["1"].ch
	key("1", true)
	T.ok(c:run(function() return Skill.flaskState(1).ch end) == ch - 1, "заряд фляги ушёл сразу")
	T.run(0.3)
	key("1", false)
	T.ok(h.char.flasks["1"].ch == ch - 1 and h.hp > h.maxHp * 0.34, "фляга вылечила", `{h.hp}/{h.maxHp}`)
	tap("1")
	T.run(0.5)
	T.ok(h.char.flasks["1"].ch == ch - 1, "вторая фляга подряд не тратится", `{ch} → {h.char.flasks["1"].ch}`)
end

---------------------------------------------------------------- гибель и возрождение
key("Q", true)
T.run(0.1)
T.srv(function() Svc.Hero.die(h) end)
T.run(0.3)
T.ok(not Hero.alive and Hero.hp == 0 and hum.WalkSpeed == 0, "гибель: управление выключено", hum.WalkSpeed)
T.ok(not c:run(function() return Input.isDown("skill1") end), "гибель отпустила клавиши")
key("Q", false)
table.clear(log)
tap("Q")
T.run(0.2)
T.ok(#log == 0, "мёртвый герой не бьёт")
T.run(2.8)
c:run(function() Ctl.Net.send("Revive") end)
T.run(0.8)
T.ok(not h.dead and Hero.alive and Hero.hp > 0, "возрождение", Hero.hp)
T.ok(math.abs(hum.WalkSpeed - h.sheet.walk) < 0.1 and off() < 3, "после возрождения можно идти", hum.WalkSpeed)
c:admin("god")

---------------------------------------------------------------- перенос
local fx, fz = meadow(px + 260, pz + 60)
go(fx, fz)
M.mouse(ctx, "MouseButton1", true, false)
T.run(0.1)
T.ok(c:run(function() return Input.isDown("attack") end), "атака зажата")
do
	local s0 = strikes()
	go(px, pz)
	local p = root().Position
	T.ok(math.abs(p.X - px) < 3 and math.abs(p.Z - pz) < 3 and off() < 3 and strikes() == s0, "перенос точный", off())
	T.ok(not c:run(function() return Input.isDown("attack") end), "перенос отпустил атаку")
	T.ok((ws.CurrentCamera.CFrame.Position - p).Magnitude < 62, "камера перешла вместе с героем")
end
M.mouse(ctx, "MouseButton1", false, false)

---------------------------------------------------------------- клавиши
bar({ "cleave", "leap_slam", "bull_rush", "whirlwind", "aura_might" })
T.srv(function() h.mp = h.maxMp Svc.Hero.vitals(h) end)
T.run(0.3)
T.ok(c:run(function() return Input.keyName("attack") .. Input.keyName("skill1") .. Input.keyName("flask1") .. Input.keyName("dodge") end) == "ЛКМQ1Shift", "подписи клавиш")
T.ok(c:run(function() return Input.bind("skill1", "Z") end) == true, "клавиша назначена")
T.run(0.3)
T.ok(h.P.data.acc.settings.keys == "skill1=Z", "сервер сохранил клавиши", h.P.data.acc.settings.keys)
table.clear(log)
tap("Q")
T.run(0.3)
T.ok(#log == 0, "старая клавиша больше не работает")
tap("Z")
T.run(1)
T.ok(count(1, true) == 1, "новая клавиша работает", #log)
local ok, from = c:run(function() return Input.bind("skill2", "Z") end)
T.ok(ok and from == "skill1" and c:run(function() return Input.keyName("skill1") end) == nil, "клавиша отобрана у прежнего действия", from)
T.ok(c:run(function() return Input.bind("skill1", "W") end) == false, "движение не отдаём")
c:run(function() Input.reset() end)
T.run(0.3)
T.ok(c:run(function() return Input.keyName("skill1") end) == "Q" and h.P.data.acc.settings.keys == "", "сброс клавиш")
local got = "нет"
c:run(function() Input.capture(function(k) got = k end) end)
table.clear(log)
tap("Q")
T.run(0.3)
T.ok(got == "Q" and #log == 0, "захват клавиши для настроек", got)

---------------------------------------------------------------- вихрь, повтор по настройке, геймпад
do
	clear()
	T.srv(function() h.mp = h.maxMp h.cds = {} Svc.Hero.vitals(h) end)
	c:run(function() Ctl.emit("cd", "whirlwind", 0, 0) end)
	local t = mob("thornling")
	go(t.x + 4, t.z)
	T.run(0.3)
	local was = t.hp
	key("F", true)
	T.run(0.8)
	T.ok(h.channel ~= nil and h.channel.sk.id == "whirlwind", "вихрь начался")
	T.ok(hum.WalkSpeed > 6 and (t.dead or t.hp < was), "вихрь бьёт на ходу", `{hum.WalkSpeed} {was} → {t.hp}`)
	key("F", false)
	T.run(0.3)
	T.ok(h.channel == nil, "вихрь остановился")
	-- без повтора: одно нажатие — один приём, основная атака повторяется всегда
	T.srv(function() h.mp = h.maxMp Svc.Hero.vitals(h) end)
	c:run(function() Ctl.State.setSetting("hold", false) end)
	T.run(0.6)
	table.clear(log)
	key("Q", true)
	T.run(2)
	key("Q", false)
	T.ok(count(1, true) == 1, "повтор выключен: одно нажатие — один приём", count(1, true))
	table.clear(log)
	M.mouse(ctx, "MouseButton1", true, false)
	T.run(2)
	M.mouse(ctx, "MouseButton1", false, false)
	T.ok(count(0, true) >= 2, "основная атака повторяется всегда", count(0, true))
	c:run(function() Ctl.State.setSetting("hold", true) end)
	T.run(0.8)
	-- геймпад: события те же, но другого вида
	local E, uis = ctx.env.Enum, M.game:GetService("UserInputService")
	local function pad(name, down)
		local io = M.newRaw("InputObject")
		io._p.KeyCode, io._p.UserInputType = E.KeyCode[name], E.UserInputType.Gamepad1
		io._p.UserInputState = if down then E.UserInputState.Begin else E.UserInputState.End
		for _, q in table.clone(uis._sig[if down then "InputBegan" else "InputEnded"]._c) do
			if q.Connected and q._x == ctx then M.exec(ctx, q._f, io, false) end
		end
	end
	table.clear(log)
	pad("ButtonR2", true)
	pad("ButtonR2", false)
	T.run(0.8)
	T.ok(count(0, true) == 1, "геймпад: курок бьёт", #log)
	clear()
end

---------------------------------------------------------------- аура
T.srv(function() h.mp = h.maxMp Svc.Hero.vitals(h) end)
T.run(1)
key("C", true)
T.ok(c:run(function() return Skill.state(5).on end) == true, "аура включилась сразу")
T.run(1.5)
key("C", false)
T.ok(h.auras.aura_might == true and c:run(function() return Skill.state(5).on end) == true and Hero.reserve > 0, "аура включена один раз", Hero.reserve)
tap("C")
T.run(1.8)
T.ok(h.auras.aura_might == nil and c:run(function() return Skill.state(5).on end) == false, "аура выключена")

---------------------------------------------------------------- касания
M.mobile = true
T.run(0.4)
T.ok(c:run(function() return Input.mode end) == "touch" and c:run(function() return Input.keyName("skill1") end) == nil, "режим касаний", c:run(function() return Input.mode end))
do
	clear()
	local t = mob("thornling")
	go(t.x + 5, t.z)
	local _, _, a = c:run(function() return Input.aim() end)
	T.ok(Ctl.Entities == nil or a and a.id == t.id, "касания: цель выбрана сама", a and a.id)
	table.clear(log)
	local was = t.hp
	c:run(function() Input.press("attack", true) end)
	T.run(1.5)
	c:run(function() Input.press("attack", false) end)
	T.run(0.6)
	local n = #log
	T.ok(count(0, true) >= 2 and count(0, false) == 0 and (t.dead or t.hp < was), "касания: удержание бьёт", `{count(0, true)} {was} → {t.hp}`)
	T.run(1)
	T.ok(#log == n, "касания: отпустили — прекратили")
	local ch = h.char.flasks["2"] and h.char.flasks["2"].ch
	if ch and ch > 1 then
		c:run(function() Input.press("flask2", true) end)
		T.run(1.2)
		c:run(function() Input.press("flask2", true) end)
		T.run(0.4)
		T.ok(h.char.flasks["2"].ch == ch - 2, "фляга с экрана: каждое нажатие", h.char.flasks["2"].ch)
	end
end
M.mobile = false
T.run(0.4)
T.ok(c:run(function() return Input.mode end) == "kbm", "вернулись к клавишам")

---------------------------------------------------------------- стены
do
	go(px, pz)
	clear()
	ws:SetAttribute("NoGround", nil)
	T.srv(function() h.cds, h.dodgeT = {}, 0 end)
	c:run(function()
		Ctl.emit("cd", "bull_rush", 0, 0)
		Ctl.emit("cd", "dodge", 0, 0)
	end)
	local a = root().Position
	local w = ctx.env.Instance.new("Part")
	w.Name, w.Anchored, w.Size, w.CFrame = "Wall", true, V3.new(4, 60, 60), ctx.env.CFrame.new(a.X + 14, a.Y, a.Z)
	w.Parent = ws
	point(a.X + 20, a.Z)
	tap("R")
	T.run(0.8)
	local x = root().Position.X - a.X
	T.ok(x > 6 and x < 11.2, "рывок остановился у стены", x)
	hum:Move(V3.new(1, 0, 0))
	tap("LeftShift")
	T.run(0.5)
	hum:Move(V3.zero)
	T.ok(root().Position.X - a.X < 11.2, "уклонение не прошло сквозь стену", root().Position.X - a.X)
	T.ok(c:run(function() return Hero.sees(a.X + 10, a.Z) and not Hero.sees(a.X + 30, a.Z) end), "за стеной не видно")
	w:Destroy()
	ws:SetAttribute("NoGround", true)
end
for _, s in M.warnings do
	for _, tag in { "Input", "Cam", "Hero", "Skill", "событие" } do
		if string.find(s, "%[" .. tag) then T.ok(false, "предупреждение клиента", string.sub(s, 1, 400)) break end
	end
end
T.finish("client_hero")
