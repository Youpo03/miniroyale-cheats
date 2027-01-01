--!nonstrict
--[[ Умения своего героя: предсказание приёмов, очередь ввода, удержание, луч и вихрь, ауры, фляги, уклонение.
Skill.hold(ячейка 0..6, нажато) · flask(1..4) · dodge() · cd(ячейка | "dodge") → осталось, всего
Skill.state(ячейка) → {id, sk, left, total, ok, why, on} · flaskState(i) → {id, ch, max, left, total} — таблица у каждой ячейки одна и переиспользуется
  why: "cd" "busy" "mana" "weapon" "stun" "empty" "dry" "noflask" "dead"; on — аура включена, луч или вихрь идёт
Skill.sheet() → лист героя вместе с временными эффектами (как на сервере) · calc(умение) → его числа по этому листу
Приём показываем сразу, решает сервер: отказ ("nocast") возвращает ману, перезарядку и останавливает рывок.
Время своё: следующий приём уходит ровно через cast после прошлого — и до сервера доходит через столько же. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data, Net = Ctl.Data, Ctl.Net
local State = Ctl.State or require(script.Parent.State)
local Sheet = require(S.Game.Sheet)
local SkillCalc = require(S.Game.SkillCalc)
local Util = require(S.Core.Util)
local sqrt, min, max, abs = math.sqrt, math.min, math.max, math.abs
local V3 = Vector3.new

local Skill = {}
local BUFFER = 0.25 -- нажатое за столько до готовности выполнится само
local AIM_EVERY, AIM_KEEP = 1 / 12, 0.5 -- поток прицела луча: не чаще и не реже
local ACTION = { [0] = "attack", "skill1", "skill2", "skill3", "skill4", "skill5", "ult" }
-- кому важно направление: герой поворачивается, а точку без цели отправляем подальше, чтобы задержка не искажала угол
local TURN = { melee = true, slam = true, proj = true, chain = true, beam = true, dash = true, leap = true, blink = true, target = true, zone = true, curse = true, trap = true, totem = true, flicker = true }
local LINE = { melee = true, slam = true, proj = true, chain = true, beam = true, dash = true, flicker = true }
local WHY = { err_cd = "cd", err_mana = "mana", err_need_melee = "weapon", err_need_bow = "weapon", err_need_shield = "weapon", err_known = "empty", err_dead = "dead" }
local ERR = { cd = "err_cd", mana = "err_mana", weapon = "err_need_melee" }

local busyT = 0 -- до какого времени герой занят приёмом
local slack = 0 -- запас, если сервер отказывает из-за скачков задержки
local cds = {} -- умение или "dodge" → {till, total, sent = когда отправили, пока сервер не подтвердил}
local held, order = {}, 0 -- ячейка → порядок нажатия
local once = {} -- аура уже переключена этим нажатием
local queue -- {slot | "dodge", till, again}
local pause = {} -- ячейка → до какого времени не повторять
local sent = {} -- последние отправленные приёмы
local swings = {} -- взмахи, до которых ещё не дошло время
local chan -- луч или вихрь: {slot, id, sk, c, rec, t, yaw, sentYaw, sentT, len, lenT}
local endsN, endsT = 0, 0 -- сколько "chend" ждём в ответ на свои отпускания
local mine = false -- событие разослали сами
local auras, want, auraT = {}, {}, 0 -- включённые ауры; ожидаемые переключения
local flaskT, sip = 0, {} -- общая задержка фляг; выпитое, но ещё не подтверждённое

---------------------------------------------------------------- числа с временными эффектами
local acc, live, calcs = nil, nil, {}
local function stale(all: boolean?)
	live = nil
	if all then acc = nil end
	table.clear(calcs)
end
function Skill.sheet()
	if live then return live end
	acc = acc or Sheet.build(State.source())
	local a = Sheet.fork(acc)
	for id, b in Ctl.Hero.buffs do
		local d = Data.buffs[id]
		if d then
			for _, m in d.mods or {} do
				local v = m[2]
				if v == "v" then v = b.v elseif v == "-v" then v = -(b.v or 0) end
				Sheet.put(a, m[1], (v or 0) * (b.n or 1))
			end
		elseif string.sub(id, 1, 3) == "sk_" and Data.skills[string.sub(id, 4)] then
			for _, m in State.calc(string.sub(id, 4)).mods or {} do Sheet.put(a, m[1], m[2]) end
		end
	end
	live = Sheet.finish(a)
	return live
end
function Skill.calc(id: string)
	local c = calcs[id]
	if not c then
		c = State.calc(id, nil, Skill.sheet())
		calcs[id] = c
	end
	return c
end

---------------------------------------------------------------- можно ли сейчас
local said, saidT = nil, 0
--- Показать, почему не вышло: не чаще раза в секунду об одном и том же.
local function refuse(slot, why: string?)
	if not why or why == "busy" or why == "dead" then return end
	local now, key = os.clock(), tostring(slot) .. why
	if key == said and now - saidT < 1 then return end
	said, saidT = key, now
	if Ctl.Hud and Ctl.Hud.deny then Ctl.Hud.deny(slot, why) elseif Ctl.Toast and ERR[why] then Ctl.Toast.err(ERR[why]) end
end
local function afford(c): boolean
	if c.mana <= 0 then return true end
	-- «магия крови»: расход берётся из здоровья
	if Skill.sheet().flags.ks_blood then return Ctl.Hero.hp > c.mana + 2 end
	return Ctl.Hero.mp >= c.mana
end
--- 0 — можно; больше нуля — через столько секунд; nil — нельзя. Второе значение — причина.
local function check(slot: number): (number?, string?)
	local H = Ctl.Hero
	local id = State.barSkill(slot)
	local sk = id and Data.skills[id]
	if not sk then return nil, "empty" end
	if not H.alive or not H.root then return nil, "dead" end
	local stun = max(H.flag("stun"), H.flag("freeze"))
	if stun > 0 then return stun, "stun" end
	if not SkillCalc.usable(Skill.sheet(), sk) then return nil, "weapon" end
	local now = Ctl.now()
	local cd = cds[id]
	local wait, why = cd and cd.till - now or 0, "cd"
	local b = max(busyT, pause[slot] or 0) - now
	b = max(b, H.left())
	if b > wait then wait, why = b, "busy" end
	if wait > 0 then return wait, why end
	if not afford(Skill.calc(id)) then return nil, "mana" end
	return 0
end

---------------------------------------------------------------- луч и вихрь
local function emit(...)
	mine = true
	Ctl.emit(...)
	mine = false
end
--- tell — сказать серверу (клавишу отпустили); иначе он прервёт сам: новым приёмом или уклонением.
local function endChan(tell: boolean)
	if not chan then return end
	chan = nil
	Ctl.Hero.drag = 0
	if tell then Net.send("Release") end
	endsN, endsT = endsN + 1, Ctl.now() + 1
	emit("chend", Ctl.uid)
end
local function stepChan(now: number)
	local H, ch = Ctl.Hero, chan
	local p = H.pos()
	if not p or not H.alive or H.flag("stun") > 0 or H.flag("freeze") > 0 then
		endChan(true)
		return
	end
	-- клавиша отпущена; даже самое короткое касание (и нажатие из очереди) даёт видимую вспышку
	if not held[ch.slot] and now - ch.t >= 0.2 then
		endChan(true)
		return
	end
	if ch.sk.type == "beam" then
		local x, z = Ctl.Input.aim(ch.sk.len)
		local dx, dz = (x or p.X) - p.X, (z or p.Z) - p.Z
		if dx * dx + dz * dz > 0.3 then ch.yaw = Util.yawOf(V3(dx, 0, dz)) end
		H.face(ch.yaw, 0.12)
	end
	local gap = now - ch.sentT
	if gap >= AIM_KEEP or gap >= AIM_EVERY and abs(Util.angleDiff(ch.sentYaw, ch.yaw)) > 0.02 then
		ch.sentT, ch.sentYaw = now, ch.yaw
		local d = Util.dirOf(ch.yaw)
		Net.send("Aim", p.X + d.X * 30, p.Z + d.Z * 30)
	end
	-- луч ведём сами каждый кадр: события сервера редкие и отстают
	if ch.sk.type == "beam" then
		if now > ch.lenT then
			ch.lenT = now + 0.1
			local full = ch.sk.len * (ch.c.area or 1)
			local d = Util.dirOf(ch.yaw)
			if H.reach then ch.len = H.reach(d.X, d.Z, full) else ch.len = full end
		end
		emit("beam", Ctl.uid, ch.yaw, ch.len)
	end
end

---------------------------------------------------------------- приём
local function auraOn(id: string): boolean
	local w = want[id]
	if w then return w.on end
	return auras[id] == true
end
--- Куда направлен приём: каждому виду — свой прицел.
local function target(sk, c)
	local I, t = Ctl.Input, sk.type
	if t == "blink" and not sk.behind then return I.aim(sk.dist, true) end
	if t == "leap" then return I.aim(sk.dist + 6) end
	if t == "dash" then return I.aim(if sk.dist > 0 then sk.dist + 8 else 60) end
	return I.aim(if t == "proj" or t == "chain" then max(20, c.range or 60) else 60)
end
local function cast(slot: number, again: boolean?)
	local H = Ctl.Hero
	local id = State.barSkill(slot) :: string
	local sk, c = Data.skills[id], Skill.calc(id)
	local p = H.pos()
	local x, z, e = target(sk, c)
	if not p or not x then return end
	local now = Ctl.now()
	local dx, dz = x - p.X, z - p.Z
	local len = sqrt(dx * dx + dz * dz)
	if len > 0.55 then dx, dz = dx / len, dz / len else
		local d = H.root.CFrame.LookVector
		dx, dz = d.X, d.Z
		if LINE[sk.type] then len = 0 end
	end
	local yaw = Util.yawOf(V3(dx, 0, dz))
	-- рывок — всегда вдоль своего направления; остальным направленным приёмам без цели точка нужна дальняя
	if sk.type == "dash" or LINE[sk.type] and not e and len < 24 then x, z = p.X + dx * 30, p.Z + dz * 30 end
	if chan then endChan(false) end
	queue = nil
	Net.send("Cast", slot, x, z)

	local rec = { slot = slot, id = id, t = now, cd = cds[id], again = again }
	table.insert(sent, rec)
	if #sent > 8 then table.remove(sent, 1) end
	if not Skill.sheet().flags.ks_blood then rec.pay = H.spend(c.mana) end
	if sk.type == "beam" or sk.type == "spin" then
		chan = { slot = slot, id = id, sk = sk, c = c, rec = rec, t = now, yaw = yaw, sentYaw = yaw, sentT = now, len = sk.len or 0, lenT = 0 }
		H.drag = sk.slow or 0
		emit("chan", Ctl.uid, id, yaw, c.r or 0)
		return
	end
	-- подряд идущие приёмы считаем от прошлого срока, а не от кадра: частота кадров не замедляет атаку
	busyT = (if now - busyT < 0.05 then busyT else now) + c.cast + slack
	rec.busy = busyT
	if c.cd > 0 then cds[id] = { till = now + c.cd, total = c.cd, sent = now } end
	if sk.aura then
		want[id] = { on = not auraOn(id), t = now }
		once[slot] = true
	end
	if Ctl.Avatars and Ctl.Avatars.cast then Ctl.Avatars.cast(Ctl.player, id, c.cast, x, z) end
	emit("cast", Ctl.uid, id, c.cast, x, z) -- своему герою сервер этого события не шлёт, а эффекты его ждут
	if TURN[sk.type] and not sk.self and sk.type ~= "dash" and sk.type ~= "leap" then H.face(yaw, max(0.25, c.cast * 0.6)) end
	if sk.type == "melee" then
		local hits = c.hits or 1
		for i = 1, hits do
			table.insert(swings, { t = now + c.cast * 0.42 + (i - 1) * c.cast * 0.5 / hits, rec = rec, fx = sk.fx, yaw = yaw, reach = c.reach, arc = c.arc or 100, i = i })
		end
	elseif sk.type == "dash" then
		local back = sk.dist < 0
		H.dash(if back then -dx else dx, if back then -dz else dz, abs(sk.dist), c.cast, yaw)
		rec.move = H.moving
	elseif sk.type == "leap" then
		local d = min(sk.dist, max(6, len))
		H.leap(p.X + dx * d, p.Z + dz * d, c.cast * 0.8)
		rec.move = H.moving
	end
end
--- Свежее нажатие: выполнить, поставить в очередь или объяснить отказ.
local function press(slot: number)
	local wait, why = check(slot)
	if wait == 0 then cast(slot)
	elseif wait and wait <= BUFFER then queue = { slot = slot, till = Ctl.now() + wait + 0.15 }
	else refuse(slot, why) end
end
function Skill.hold(slot: number, down: boolean)
	if down then
		order += 1
		held[slot], once[slot] = order, nil
		press(slot)
	else
		held[slot], once[slot] = nil, nil
	end
end
--- Зажатые клавиши: последняя нажатая — первой, основная атака — когда больше нечего.
local function repeats()
	local all = State.setting("hold", true) ~= false
	local best, bo = nil, -1
	for s, o in held do
		if o > bo and s > 0 and not once[s] and not (chan and (chan.slot == s or o < (held[chan.slot] or 0))) then
			local id = State.barSkill(s)
			local sk = id and Data.skills[id]
			-- луч и вихрь держатся всегда: в этом их смысл
			if sk and (all or sk.type == "beam" or sk.type == "spin") then
				local wait, why = check(s)
				if wait == 0 then best, bo = s, o elseif why == "mana" then refuse(s, why) end
			end
		end
	end
	if not best and held[0] and not chan and check(0) == 0 then best = 0 end
	if best then cast(best) end
end

---------------------------------------------------------------- уклонение
function Skill.dodge(again: boolean?)
	local H = Ctl.Hero
	local p = H.pos()
	if not p or not H.alive then return end
	local now, q = Ctl.now(), cds.dodge
	local bound = max(H.flag("stun"), H.flag("freeze"), H.flag("root"))
	local wait = max(bound, q and q.till - now or 0, H.left())
	if wait > 0 then
		if wait <= BUFFER then queue = { slot = "dodge", till = now + wait + 0.15 } else refuse("dodge", if bound > 0 then "stun" else "cd") end
		return
	end
	-- по направлению бега; стоя — прочь от врага рядом, а если никого нет — вперёд
	local d = H.hum.MoveDirection
	local dx, dz = d.X, d.Z
	if dx * dx + dz * dz < 0.01 then
		local E = Ctl.Entities
		local e = E and E.near and E.near(p.X, p.Z, 14)
		local look = H.root.CFrame.LookVector
		if e then dx, dz = p.X - e.x, p.Z - e.z end
		if dx * dx + dz * dz < 0.01 then dx, dz = look.X, look.Z end
	end
	local l = sqrt(dx * dx + dz * dz)
	dx, dz = dx / l, dz / l
	if chan then endChan(false) end
	queue = nil
	Net.send("Dodge", dx, dz)
	local total = Skill.sheet().dodgeCd
	cds.dodge = { till = now + total, total = total, sent = now }
	busyT = now + 0.12 -- уклонение обрывает занятость прошлым приёмом
	H.dodge(dx, dz)
	emit("dodge", Ctl.uid, dx, dz)
end

---------------------------------------------------------------- фляги
local function flaskOf(i: number)
	return State.char and State.char.flasks[tostring(i)]
end
--- Сколько зарядов осталось с учётом уже выпитого, о чём сервер ещё не ответил.
local function charges(i: number, f): number
	local s = sip[i]
	if s and (s.ch ~= f.ch or Ctl.now() - s.t > 1.5) then
		sip[i] = nil
		s = nil
	end
	return if s then f.ch - 1 else f.ch
end
function Skill.flask(i: number)
	local f = flaskOf(i)
	if not Ctl.Hero.alive then return end
	local now = Ctl.now()
	if not f or charges(i, f) < 1 then
		refuse("flask" .. i, if f then "dry" else "noflask")
		return
	end
	if flaskT > now then
		if flaskT - now <= BUFFER then queue = { slot = "flask" .. i, till = flaskT + 0.15, flask = i } end
		return
	end
	flaskT = now + 1.02
	sip[i] = { ch = f.ch, t = now }
	Net.send("Flask", i)
end
local fviews = {}
for i = 1, 4 do fviews[i] = { ch = 0, max = 0, left = 0, total = 1 } end
function Skill.flaskState(i: number)
	local v, f = fviews[i], flaskOf(i)
	v.id = f and f.id or nil
	v.ch = if f then charges(i, f) else 0
	v.max = if f then 3 + ((State.char.flaskLvl[f.id] or 1) - 1) // 3 else 0
	v.left = if f then max(0, flaskT - Ctl.now()) else 0
	return v
end

---------------------------------------------------------------- состояние для экрана
function Skill.cd(slot): (number, number)
	local q = cds[if type(slot) == "number" then State.barSkill(slot) or "" else slot]
	if not q then return 0, 0 end
	return max(0, q.till - Ctl.now()), q.total
end
local views = {}
for i = 0, 6 do views[i] = {} end
function Skill.state(slot: number)
	local v = views[slot]
	local id = State.barSkill(slot)
	local sk = id and Data.skills[id]
	v.id, v.sk, v.left, v.total, v.on = sk and id or nil, sk, 0, 0, false
	if not sk then
		v.ok, v.why = false, "empty"
		return v
	end
	v.left, v.total = Skill.cd(slot)
	v.on = if sk.aura then auraOn(id) else chan ~= nil and chan.id == id
	local wait, why = check(slot)
	v.ok, v.why = wait == 0, if wait == 0 then nil else why
	-- нехватка маны видна и во время перезарядки
	if (why == "cd" or why == "busy") and not afford(Skill.calc(id)) then v.why = "mana" end
	return v
end

---------------------------------------------------------------- ответы сервера
local function nocast(slot: number, why: string?)
	local now = Ctl.now()
	-- отказ относится к тому нажатию, которое успело дойти до сервера и вернуться
	local r, ri, bd = nil, 0, 1.5
	for i, q in sent do
		local d = abs(now - Ctl.Hero.lat * 2 - q.t)
		if q.slot == slot and d < bd then r, ri, bd = q, i, d end
	end
	local w = if why then WHY[why] or why else nil
	if not r then
		refuse(slot, w)
		return
	end
	table.remove(sent, ri)
	if chan and chan.rec == r then
		chan = nil
		Ctl.Hero.drag = 0
		emit("chend", Ctl.uid)
	end
	if r.busy and r.busy == busyT then busyT = now + 0.06 end
	if cds[r.id] and cds[r.id].sent == r.t then cds[r.id] = r.cd end
	if r.move and Ctl.Hero.moving == r.move then Ctl.Hero.halt() end
	Ctl.Hero.refund(r.pay)
	want[r.id] = nil
	for i = #swings, 1, -1 do if swings[i].rec == r then table.remove(swings, i) end end
	if w then
		pause[slot] = now + 0.35
		refuse(slot, w)
	else
		-- сервер считал героя занятым: дальше держим чуть больший запас, а само нажатие повторяем
		slack = min(0.1, slack + 0.025)
		if not held[slot] and not r.again then queue = { slot = slot, till = now + BUFFER, again = true } end
	end
end
local function reset()
	busyT, slack, flaskT, queue = 0, 0, 0, nil
	endChan(false)
	endsN = 0
	for _, t in { cds, held, once, pause, sent, swings, auras, want, sip } do table.clear(t) end
	stale(true)
end
-- что в профиле меняет характеристики
local PARTS = { equip = true, attr = true, passive = true, jewels = true, asc = true, ascNodes = true, lvl = true, skills = true }

function Skill.init()
	local I, me = Ctl.Input, Ctl.uid
	if I and I.on then
		for s = 0, 6 do I.on(ACTION[s], function(down) Skill.hold(s, down) end) end
		for i = 1, 4 do I.on("flask" .. i, function(down) if down then Skill.flask(i) end end) end
		I.on("dodge", function(down) if down then Skill.dodge() end end)
	end
	State.on("char", function(list)
		for _, path in list do
			local part = string.match(path, "^char/(%a+)")
			if not part or PARTS[part] then stale(true) end
		end
	end)
	State.on("acc/pet", function() stale(true) end)
	State.on("acc/pets", function() stale(true) end)
	State.on("guild", function() stale(true) end)
	State.playing:Connect(reset)
	Ctl.Hero.changed:Connect(function(what)
		if what == "buffs" then stale() elseif what == "dead" and not Ctl.Hero.alive then
			endChan(false)
			endsN = 0
			queue, busyT = nil, 0
			for _, t in { held, once, swings, auras, want, sip } do table.clear(t) end
		end
	end)
	Ctl.ev("nocast", nocast)
	Ctl.ev("cd", function(id, till, total)
		if till <= 0 then
			cds[id] = nil
			return
		end
		local q = cds[id]
		if q and q.sent and Ctl.now() - q.sent < 2 then
			-- срок по своим часам: такая же задержка будет и у следующего нажатия
			Ctl.Hero.heard(till - total - q.sent)
			q.till, q.total, q.sent = q.sent + total, total, nil
		else cds[id] = { till = till - min(0.1, Ctl.Hero.lat), total = total } end
	end)
	Ctl.ev("chend", function(uid)
		if uid ~= me or mine then return end
		if endsN > 0 and Ctl.now() < endsT then
			endsN -= 1
			-- ответ на прошлое отпускание погасил бы уже начатый новый луч: зажигаем снова
			if chan then task.defer(function() if chan then emit("chan", me, chan.id, chan.yaw, chan.c.r or 0) end end) end
			return
		end
		if not chan then return end
		-- сервер прервал сам: кончилась мана или героя оглушили
		pause[chan.slot] = Ctl.now() + 0.6
		chan = nil
		Ctl.Hero.drag = 0
	end)
	Ctl.ev("buff", function(uid, _, id)
		local sk = Data.skills[id]
		if uid ~= me or not sk or not sk.aura then return end
		auras[id] = if auras[id] then nil else true
		want[id], auraT = nil, os.clock()
	end)
	Ctl.ev("swing", function(uid, fx, _, _, yaw, _, _, _, hit)
		if uid ~= me or not hit or not Ctl.Cam then return end
		local d = Util.dirOf(yaw)
		Ctl.Cam.kick(d.X, d.Z, if fx == "heavy" then 0.9 else 0.45)
	end)
end

function Skill.step()
	if not State.char or not Ctl.Hero.root then return end
	local now = Ctl.now()
	for i = #swings, 1, -1 do
		local s = swings[i]
		if now >= s.t then
			table.remove(swings, i)
			local p = Ctl.Hero.pos()
			if p and Ctl.Vfx and Ctl.Vfx.swing then Ctl.Vfx.swing(Ctl.uid, s.fx, p.X, p.Z, s.yaw, s.reach, s.arc, s.i) end
		end
	end
	if chan then stepChan(now) end
	local q = queue
	if q then
		if q.flask then
			if now >= flaskT then
				queue = nil
				Skill.flask(q.flask)
			end
		elseif q.slot == "dodge" then
			queue = nil
			if now <= q.till then Skill.dodge(true) end
			-- ещё рано: dodge сам вернул себя в очередь, но срок остаётся прежним
			if queue and queue.slot == "dodge" then queue.till = q.till end
		else
			local wait = check(q.slot)
			if wait == 0 then cast(q.slot, q.again) elseif not wait or now > q.till then queue = nil end
		end
	end
	if not queue then repeats() end
end
function Skill.slow()
	slack *= 0.985
	local now = Ctl.now()
	-- уклонение сервер отклоняет молча: нет ответа — значит, его не было
	local q = cds.dodge
	if q and q.sent and now - q.sent > 1 then cds.dodge = nil end
	for id, w in want do if now - w.t > 1.5 then want[id] = nil end end
	-- сверяем ауры с занятой маной
	if State.char and os.clock() - auraT > 1.5 and next(want) == nil then
		local sum = 0
		for id in auras do sum += Data.skills[id].aura end
		if min(90, sum) ~= Ctl.Hero.reserve then
			auraT = os.clock()
			table.clear(auras)
			if Ctl.Hero.reserve > 0 then
				for b in Ctl.Hero.buffs do
					local id = string.sub(b, 4)
					if string.sub(b, 1, 3) == "sk_" and Data.skills[id] and Data.skills[id].aura and State.char.skills[id] then auras[id] = true end
				end
			end
		end
	end
end
return Skill
