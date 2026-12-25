--!nonstrict
--[[ Боевые эффекты: принимает события сервера и отдаёт их рецептам из папки Fx. Здесь решается, насколько богато рисовать:
свой герой — в полную силу, чужие беднее, дальше 120 студов — только важное и просто, дальше 220 — ничего.
Vfx.play(эффект, {x, z | pos, r, yaw, dt, color, len, w, sec}) — любой fx из таблиц Hit, Zone, стихия или level, revive, aura …
Vfx.swing(uid, эффект, x, z, yaw, reach, arc°, i) · burst(pos, {color, n, size, speed, life}) · ring(x, z, r, color, сек) · level(player) · clear()
События своего героя, которых сервер ему не шлёт (cast dodge chan beam chend), присылает Skill через Ctl.emit. ]]
local Players = game:GetService("Players")
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Fx = script.Parent.Parent.Fx
local F, S, Swing, Hit = require(Fx.Core), require(Fx.Shapes), require(Fx.Swing), require(Fx.Hit)
local Shot, Zone, Hero, Mob = require(Fx.Shot), require(Fx.Zone), require(Fx.Hero), require(Fx.Mob)
local Data = Ctl.Data
local Sounds = require(Ctl.Shared.Data.Sounds)
local V = Vector3.new
local abs, sqrt, clamp, rad = math.abs, math.sqrt, math.clamp, math.rad

local Vfx = {}
local me = Ctl.uid
local NEAR, FAR = 120, 220
local here = Vector3.zero -- где герой
local alone = true -- рядом нет других героев: безымянные удары — свои
local recent = {} -- uid → {умение, когда}: чем окрасить взмах
local acts = {} -- id монстра → его текущее умение
local falls = {} -- падает с неба: удар рисуем сами, пришедший следом blast не повторяем
local hooked = false
local DT = { [0] = "phys", "fire", "cold", "light", "void" }

--- Насколько богато рисовать в точке (F.k); false — слишком далеко. major — важное: видно и дальше 120.
local function tune(x: number, z: number, base: number, major: boolean?): boolean
	local dx, dz = x - here.X, z - here.Z
	local d = sqrt(dx * dx + dz * dz)
	if d > (if major then FAR else NEAR) then return false end
	F.k = base * (if d < 50 then 1 elseif d < NEAR then 1 - (d - 50) / (NEAR - 50) * 0.5 else 0.3)
	return true
end
local function who(uid): number return if uid == me then 1 else 0.55 end
local function ours(): number return if alone then 1 else 0.75 end
local function by(uid, major: boolean?) -- герой на виду?
	local at = Hero.at(uid)
	if not at then return false end
	local p = at()
	return tune(p.X, p.Z, who(uid), major)
end

---------------------------------------------------------------- взмахи
-- умение по виду и дуге: событие взмаха не говорит, чем бьют
local ARC = {}
for id, sk in Data.skills do if sk.type == "melee" then ARC[(sk.fx or "slash") .. (sk.arc or 100)] = id end end
local function skillOf(uid, fx: string, arc: number): string?
	local r = recent[uid]
	if r and F.clock - r[2] < 1.5 and Data.skills[r[1]] and Data.skills[r[1]].type == "melee" then return r[1] end
	return ARC[fx .. math.floor(arc + 0.5)]
end
local function weapon(uid): string
	local b
	if uid == me then
		local ch = Ctl.State and Ctl.State.char
		b = ch and ch.equip and ch.equip.main and ch.equip.main.b
	else
		local pl = Players:GetPlayerByUserId(uid)
		local av = pl and Ctl.Avatars and Ctl.Avatars.get and Ctl.Avatars.get(pl)
		local look = av and av.look and av.look.main
		b = type(look) == "table" and look.b
	end
	local base = b and Data.bases[b]
	local k = "swing_" .. tostring(base and base.kind or "sword")
	return if Sounds.get(k) then k else "swing_sword"
end
function Vfx.swing(uid, fx: string, x: number, z: number, yaw: number, reach: number, arc: number?, i: number?)
	if not tune(x, z, who(uid)) then return end
	local id = skillOf(uid, fx, arc or 100)
	local sk = id and Data.skills[id]
	F.snd(weapon(uid), F.at(x, z, 2.5), { pitch = if fx == "heavy" then 0.85 else nil })
	if fx == "holy" then F.snd("fly_holy", F.at(x, z, 2.5), { vol = 0.6 }) end
	Swing.play(fx, { x = x, z = z, yaw = yaw, reach = reach or 8, arc = rad(arc or 100), i = i or 1, color = sk and sk.color, follow = Hero.at(uid, x, z) }, id)
	F.k = 1
end

---------------------------------------------------------------- прямой вызов
local function hexOf(c): string? return if typeof(c) == "Color3" then c:ToHex() else c end
local PLAY = {}
function PLAY.level(p, o) Hero.level(o.uid or me) end
function PLAY.revive(p, o) Hero.revive(o.uid or me, p.X, p.Z) end
function PLAY.dodge(p, o) local f = F.fwd(o.yaw or 0) Hero.dodge(o.uid or me, f.X, f.Z) end
function PLAY.ring(p, o) S.shock(p.X, p.Z, o.r or 8, o.color or "ffe0a0", { life = o.sec }) end
for name in Hero.BUFF do PLAY[name] = function(p, o) Hero.BUFF[name](function() return p end, o.color or "ffe0a0", o.r or 14) end end
--- Сыграть эффект по имени. Незнакомое имя — вспышка появления.
function Vfx.play(name: string, o)
	o = o or {}
	local p = o.pos or V(o.x or here.X, o.y or here.Y, o.z or here.Z)
	p = V(p.X, F.y(p.X, p.Z, p.Y), p.Z)
	o.color = hexOf(o.color)
	if not tune(p.X, p.Z, 1, true) then return end
	local r = o.r or 6
	if o.arc then Vfx.swing(o.uid or me, name, p.X, p.Z, o.yaw or 0, r, o.arc, o.i)
	elseif o.len and Hit.LINE[name] then Hit.line(name, p.X, p.Z, o.yaw or 0, o.len, o.w or 6, o.dt)
	elseif PLAY[name] and not (Hit.NOVA[name] and o.r) then PLAY[name](p, o)
	elseif Hit.BLAST[name] then Hit.blast(name, p.X, p.Z, r, o.dt, o.yaw)
	elseif Hit.NOVA[name] and name ~= "fire" and name ~= "cold" and name ~= "light" and name ~= "void" then Hit.nova(name, p.X, p.Z, r, o.dt)
	elseif Zone.KIND[name] and o.sec then Zone.open(nil, name, p.X, p.Z, r, o.sec, o.dt, nil, true)
	elseif F.EL[name] then Hit.boom(name, p, r)
	else Hit.BLAST.spawn(p, r, o.dt or "void") end
	F.k = 1
end
--- Россыпь искр и огоньков: сбор, открытие, награда.
function Vfx.burst(pos: Vector3, o)
	o = o or {}
	if not tune(pos.X, pos.Z, 1) then return end
	local c, n = "ffffff>" .. (hexOf(o.color) or "ffe0a0"), o.n or 16
	local v, l = (o.speed or 12) / 12, (o.life or 0.8) / 0.8
	F.burst("spark", pos, n * 0.5, { c = c, s = o.size, v = v * 0.55, life = l * 1.6 })
	F.burst("mote", pos, n * 0.5, { c = c, s = (o.size or 1) * 1.8, v = v * 1.6, life = l * 0.7 })
	F.burst("flare", pos, 1, { s = 2.5 + (o.size or 1) * 2, c = hexOf(o.color) or "ffe0a0" })
	F.k = 1
end
function Vfx.ring(x: number, z: number, r: number, color, sec: number?)
	if tune(x, z, 1) then S.shock(x, z, r, hexOf(color) or "ffe0a0", { life = sec }) end
	F.k = 1
end
function Vfx.level(player) Hero.level(player.UserId) end

---------------------------------------------------------------- события
local ON = {}
function ON.swing(uid, ...) if uid ~= me then Vfx.swing(uid, ...) end end -- свой уже нарисовал Skill, отдачу камере он же и даёт
function ON.cast(uid, id, sec, x, z)
	recent[uid] = { id, F.clock }
	if by(uid) then Hero.cast(uid, id, sec, x, z) end
end
-- снаряды
function ON.proj(sid, fx, x, y, z, dx, dz, speed, range, r, dt, target, color, uid)
	if not tune(x, z, if uid == me then 1 elseif uid then 0.55 else 0.85, true) then return end
	local from = uid and Hero.hand(uid) or nil
	if from and (V(from.X, 0, from.Z) - V(x, 0, z)).Magnitude > 9 then from = nil end
	-- цель самонаведения сервер называет только у монстров; призрачные клинки ищут ближайшего сами
	Shot.fly(sid, fx, x, y, z, dx, dz, speed, range, r or 1, dt, target or nil, color or nil, if target then 1.6 elseif uid and fx == "phantom" then 5 else 0, from)
end
function ON.pend(sid, x, z, hit)
	local s = Shot.list[sid]
	if not s then return end
	F.k = s.e.k
	Shot.stop(sid, x, z, hit)
end
function ON.pturn(sid, x, z, dx, dz) Shot.turn(sid, x, z, dx, dz) end
-- земля
function ON.zone(zid, fx, x, z, r, sec, dt, follow, team) if tune(x, z, if team == 1 then ours() else 0.9, true) then Zone.open(zid, fx, x, z, r, sec, dt, follow or nil, team == 1) end end
function ON.zend(zid) Zone.close(zid) end
local STAY = { barrage = true, blink = true, beam = true, nova = true } -- эти приёмы оглушение не срывает
function ON.tele(kind, x, z, a, b, yaw, delay, dt, fx, id)
	if not tune(x, z, 1, true) then return end
	F.k = 1
	if fx == "spawn" then
		-- не удар: здесь сейчас появится враг
		F.burst("rune", F.lay(x, z, 0.3), 2, { s = a * 2.4, c = "f0c8ff>8a2aff", life = delay * 1.5 })
		F.burst("wisp", F.at(x, z, 0.8), 8, { s = a * 0.7, vol = V(a, 0.5, a), acc = V(0, 5, 0), life = delay })
		F.after(delay, function() Hit.BLAST.spawn(F.at(x, z), a, "void") end)
		return
	end
	local e = Zone.warn(kind, x, z, a, b, yaw, delay, dt, id or nil)
	local sk = id and acts[id]
	e.keep = not id or sk and STAY[sk.type] or fx == "boom" or nil
end
-- удары
function ON.blast(fx, x, z, r, dt, yaw, id)
	local best, bd = nil, 0.5
	for _, q in falls do
		local d = abs(F.clock - q.t)
		if abs(q.x - x) < 1.6 and abs(q.z - z) < 1.6 and d < bd then best, bd = q, d end
	end
	if best then
		if best.done then return end
		best.done = true
		best.e:stop(0)
	end
	if tune(x, z, if id then 0.85 else ours(), r >= 8) then Hit.blast(fx, x, z, r, dt, yaw or nil, id or nil) end
end
function ON.fall(fx, x, z, r, delay)
	if not tune(x, z, ours(), true) then return end
	local q = { x = x, z = z, t = F.clock + delay }
	q.e = Hit.fall(fx, x, z, r, delay, not Zone.marked(x, z))
	table.insert(falls, q)
	F.after(delay + 0.07, function() -- удара сервер не прислал: рисуем сами
		if q.done then return end
		q.done = true
		Hit.blast(fx, x, z, r)
	end)
	F.after(delay + 0.6, function() table.remove(falls, table.find(falls, q)) end)
end
function ON.nova(fx, x, z, r, dt, i) if tune(x, z, ours(), r > 20) then Hit.nova(fx, x, z, r, dt or nil, i) end end
function ON.chain(fx, pts) if #pts >= 4 and tune(pts[1], pts[2], ours()) then Hit.chain(fx, pts) end end
function ON.linefx(fx, x, z, yaw, len, w, dt) if tune(x, z, ours(), true) then Hit.line(fx, x, z, yaw, len, w, dt or nil) end end
function ON.rain(fx, x, z, r, delay, sec) if tune(x, z, ours(), true) then Hit.rain(x, z, r, delay, sec) end end
function ON.conefx(fx, x, z, yaw, len, arc, dt, id) if tune(x, z, 0.9) then Hit.cone(fx or "hit", x, z, yaw, len, arc, dt or nil, id) end end
function ON.ringfx(fx, x, z, r, inner, dt) if tune(x, z, 0.9, true) then Hit.ring(fx or "hit", x, z, r, inner, dt or nil) end end
-- герои
function ON.dash(uid, fx, x1, z1, x2, z2, sec) if tune(x1, z1, who(uid)) then Hero.dash(uid, fx, x1, z1, x2, z2, sec) end end
function ON.leap(uid, x1, z1, x2, z2, sec) if tune(x1, z1, who(uid)) then Hero.leap(uid, x1, z1, x2, z2, sec) end end
function ON.blink(uid, fx, x1, z1, x2, z2) if tune(x1, z1, who(uid)) then Hero.blink(uid, fx, x1, z1, x2, z2) end end
function ON.buff(uid, fx, id, r) if by(uid) then Hero.buff(uid, fx, id, r) end end
function ON.gadget(gid, fx, x, z, sec, uid, r, n) if tune(x, z, who(uid), true) then Hero.gadget(gid, fx, x, z, sec, uid, r or nil, n or nil) end end
function ON.gend(gid, fired) Hero.unset(gid, fired) end
function ON.gshot(gid, x, z) if tune(x, z, ours()) then Hero.shot(gid, x, z) end end
function ON.flick(uid, x, z, id) if tune(x, z, who(uid)) then Hero.flick(uid, x, z, id) end end
function ON.chan(uid, id, yaw, r) if by(uid) then Hero.chan(uid, id, yaw, r) end end
function ON.beam(uid, yaw, len) if by(uid) then Hero.beam(uid, yaw, len) end end
function ON.chend(uid) Hero.release(uid) end
function ON.dodge(uid, dx, dz) if by(uid) then Hero.dodge(uid, dx, dz) end end
function ON.drink(uid, flask) if by(uid) then Hero.drink(uid, flask) end end
local grew = {}
function ON.level(_, uid)
	-- несколько уровней разом — один праздник
	if F.clock - (grew[uid] or -9) < 1 or not by(uid, true) then return end
	grew[uid] = F.clock
	Hero.level(uid)
end
function ON.revive(uid, x, z) if tune(x, z, who(uid), true) then Hero.revive(uid, x, z) end end
function ON.hdie(uid)
	Hero.release(uid)
	if by(uid, true) then Hero.fall(uid) end
end
-- монстры
local function ent(id) return Ctl.Entities and Ctl.Entities.get(id) or nil end
function ON.act(id, sid, wind)
	local sk, e = Data.mobSkills[sid], ent(id)
	acts[id] = sk
	if e and sk and sk.dt and sk.dt ~= "phys" and (wind or 0) > 0.3 and tune(e.x, e.z, 0.8) then Mob.charge(e, sk.dt, wind) end
end
function ON.lob(id, x, z, sec, fx) if tune(x, z, 0.85, true) then Mob.lob(id, x, z, sec, fx or "rock") end end
function ON.mleap(id, ...) local x, z = ... if tune(x, z, 0.85) then Mob.leap(id, ...) end end
function ON.mdash(id, ...) local x, z = ... if tune(x, z, 0.85) then Mob.dash(id, ...) end end
function ON.mbeam(id, x, z, ...) if tune(x, z, 1, true) then Mob.beam(id, x, z, ...) end end
function ON.mhide(id, x, z, fx) if tune(x, z, 0.85) then Mob.hide(id, x, z, fx, false) end end
function ON.mshow(id, x, z, fx) if tune(x, z, 0.85) then Mob.hide(id, x, z, fx, true) end end
function ON.mblink(id, x1, z1, x2, z2) if tune(x2, z2, 0.85) then Mob.blink(id, x1, z1, x2, z2) end end
function ON.stun(id, sec, kind)
	Zone.calm(id)
	local e = ent(id)
	if e and tune(e.x, e.z, 0.85) then Mob.stun(id, sec, kind) end
end
function ON.phase(id, n)
	local e = ent(id)
	if e and tune(e.x, e.z, 1, true) then Mob.phase(id, n) end
end
local function gone(id)
	Zone.calm(id)
	Mob.off(id)
	acts[id] = nil
end
function ON.die(id, _, x, z)
	gone(id)
	if not hooked and x and tune(x, z, 0.7) then Mob.die(nil, x, z) end
end
function ON.gone(ids) for _, id in ids do gone(id) end end
function ON.clear() Vfx.clear() end

---------------------------------------------------------------- попадания: только удары своего героя и по нему
local hurtT, block = -1, 0
function ON.dmg(l)
	local En = Ctl.Entities
	local n, crit = 0, false
	for i = 1, #l, 3 do
		local kind, dt = l[i + 2] % 10, DT[l[i + 2] // 10] or "phys"
		local e = En and En.get(l[i])
		if e then
			if kind < 2 and n < 8 and tune(e.x, e.z, 1) then
				n += 1
				local p = En.mid(e)
				Hit.touch(p, dt, clamp(e.radius, 1, 6), kind == 1, e.def.fam)
				if kind == 1 then
					crit = true
					F.snd("crit", p)
				end
			elseif (kind == 4 or kind == 7) and n < 8 and tune(e.x, e.z, 1) then
				n += 1
				local p = En.mid(e)
				F.burst("spark", p, 5, { c = "ffffff>a8b4c8", v = 0.5 })
				F.snd("hit_metal", p, { vol = 0.6 })
			end
		elseif kind == 3 then
			if F.clock > hurtT + 0.35 then
				hurtT = F.clock
				F.snd("hero_hurt")
			end
			if n < 3 then
				n += 1
				local c = F.el(dt)
				F.burst("spark", here, 6, { c = "ffffff>" .. (if dt == "phys" then "ff6a50" else c.a), v = 0.55 })
				if not Ctl.State or Ctl.State.setting("blood", true) ~= false then F.burst("drop", here, 5, { s = 0.9, c = "d02830>5a0810" }) end
			end
		elseif kind == 4 then
			F.snd("block")
			F.burst("flare", here, 1, { s = 6, c = "fff6d8" })
			F.burst("spark", here, 9, { c = "ffffff>ffd890", v = 0.7 })
		elseif kind == 5 then F.snd("evade") end
	end
	if crit then F.shake(0.1, 0.13) end
end
--- Щит героя лопнул.
function ON.v(_, _, _, _, barrier)
	if type(barrier) ~= "number" then return end
	if block > 1 and barrier <= 0 then
		F.snd("barrier_break")
		S.dome(here, 4.4, { c = "8ad0ff", life = 0.4, from = 0.75 })
		S.chunks(here, 9, { mesh = "Gem_04", c = { "c8ecff", "8ad0ff" }, mat = S.NEON, s = { 0.4, 1 }, v = { 7, 15 }, up = { 6, 16 }, life = 0.7 })
		F.flash(here, "8ad0ff", 18, 2, 0.3)
	end
	block = barrier
end

---------------------------------------------------------------- жизнь
function Vfx.clear()
	Shot.clear()
	Zone.clear()
	F.clear()
	Hero.clear()
	Mob.clear()
	table.clear(falls)
	table.clear(acts)
	table.clear(recent)
	block = 0
end
function Vfx.init()
	F.init()
	F.quality("auto")
	for kind, fn in ON do
		Ctl.ev(kind, function(...)
			F.k = 1
			fn(...)
			F.k = 1
		end)
	end
end
function Vfx.start()
	local En = Ctl.Entities
	if En and En.died then
		hooked = true
		En.died:Connect(function(e)
			if tune(e.x, e.z, if e.boss then 1 else 0.75, e.boss) then Ctl.guard("Vfx.die", Mob.die, e, e.x, e.z) end
			F.k = 1
		end)
	end
	if Ctl.State and Ctl.State.playing then Ctl.State.playing:Connect(function(char) if not char then Vfx.clear() end end) end
end
local frame = 1 / 60
function Vfx.step(dt: number)
	frame += (dt - frame) * 0.03
	here = F.me()
	F.step(dt)
end
function Vfx.slow()
	local q = Ctl.State and Ctl.State.setting("quality", "auto") or "auto"
	-- «авто»: на телефоне и при низкой частоте кадров частиц и огней меньше
	if q == "auto" and (UserInput.TouchEnabled and not UserInput.MouseEnabled or frame > (if F.mode == "weak" then 1 / 48 else 1 / 38)) then q = "weak" end
	F.quality(q)
	local n = 0
	for _, pl in Players:GetPlayers() do
		local root = pl ~= Ctl.player and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - here).Magnitude < 150 then n += 1 end
	end
	alone = n == 0
end
return Vfx
