--!nonstrict
--[[ Эффекты героев: рывки, скачки, усиления, приспособления, луч и вихрь, фляга, уровень, гибель и возрождение.
Hero.at(uid) → функция «точка у ног» (или nil, если героя не видно). Остальное — по одному вызову на событие сервера, доводы те же. ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local Swing = require(script.Parent.Swing)
local Hit = require(script.Parent.Hit)
local Props = require(Ctl.Shared.Models.Props)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos, min, max, clamp = math.pi, math.sin, math.cos, math.min, math.max, math.clamp
local rnd, out, NEON, FIELD, GLASS, SMOOTH = S.rnd, S.out, S.NEON, S.FIELD, S.GLASS, S.SMOOTH
local EL = F.EL
local M = { gadgets = {}, chans = {} }

local function rootOf(uid): BasePart?
	local pl = Players:GetPlayerByUserId(uid)
	local ch = pl and pl.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end
--- Точка у ног героя; пока героя не видно — последняя известная (или x, z).
function M.at(uid, x: number?, z: number?)
	local last = if x then F.at(x, z) else nil
	local root = rootOf(uid)
	if not root and not last then return nil end
	return function(): Vector3
		if root and root.Parent then
			local p = root.Position
			last = V(p.X, max(F.y(p.X, p.Z, p.Y), p.Y - 3.4), p.Z)
		end
		return last or F.me()
	end
end
--- Рука героя: ладонь с оружием или точка на уровне груди.
local function hand(uid): Vector3?
	local Av = Ctl.Avatars
	local pl = Players:GetPlayerByUserId(uid)
	if pl and Av and Av.tip then
		local p = Av.tip(pl, "main")
		if p then return p end
	end
	local root = rootOf(uid)
	return root and (root.CFrame * CF(0.9, 0.6, -1.4)).Position
end
M.hand = hand
--- Цвет умения: hex из данных.
local function hue(id): string?
	local sk = id and Ctl.Data.skills[id]
	return sk and sk.color
end

---------------------------------------------------------------- замах
--- Герой готовит умение: в руке собирается стихия.
function M.cast(uid, id, sec: number, x, z)
	local sk = Ctl.Data.skills[id]
	if not sk or (sec or 0) < 0.18 then return end
	local dt = sk.dt or "phys"
	local tint = if sk.fx == "holy" or sk.fx == "sunlance" or sk.fx == "divine" or sk.fx == "consecrate" or sk.fx == "hammer" then "holy" elseif sk.type == "heal" then "heal" else dt
	if tint == "phys" then return end
	local c = EL[tint] or EL.arcane
	local p = hand(uid)
	if not p then return end
	F.cry("cast", tint, p)
	local e = F.new(min(sec, 1.2), 0.08, 0.1)
	local core = e:part("Ball", c.hot)
	local glow = e:stream("glow", { at = p, rate = 20, s = 3.2, c = c.a, life = 0.8 })
	local pull = e:stream("suck", { at = CF(p), vol = V(5, 5, 5), rate = 26, v = 5, s = 0.9, c = c.a .. ">" .. c.b })
	local lamp = e:light(p, c.a, 14, 1.3)
	e:on(function(q)
		local h = hand(uid) or p
		core.Size, core.CFrame = V(1, 1, 1) * (0.15 + 0.6 * q) * (1 + 0.15 * sin(e.t * 40)), CF(h)
		glow.at.CFrame, pull.at.CFrame = CF(h), CF(h)
		lamp:set(h, q)
	end)
end

---------------------------------------------------------------- рывки и скачки
--- Лента за героем на время движения: полосы у ног, груди и головы сливаются в один смаз.
local function smear(at, c: string, sec: number, h: number?, w: number?)
	local e = F.new(sec)
	local p = at()
	local t = e:trail(c, 0.24, p + V(0, 0.4, 0), p + V(0, h or 5, 0), { tr = { { 0, 0.35 }, { 0.5, 0.75 }, { 1, 1 } }, w = { 1, 0.7 }, bright = 1.2 })
	e:on(function()
		local q = at()
		t.a0.CFrame, t.a1.CFrame = CF(q + V(0, 0.4, 0)), CF(q + V(0, h or 5, 0))
	end)
	return e
end
M.smear = smear
local function between(uid, x1, z1, x2, z2, sec: number) -- место героя в пути, даже если его модели нет
	local real = rootOf(uid) and M.at(uid, x1, z1)
	if real then return real end
	local t0 = F.clock
	return function() local q = clamp((F.clock - t0) / max(0.03, sec), 0, 1) return F.at(x1 + (x2 - x1) * q, z1 + (z2 - z1) * q) end
end
local DASH = {}
function DASH.rush(at, a: Vector3, b: Vector3, f: Vector3, sec) -- бычий таран: огненный клин впереди, пыль позади
	F.burst("dust", a + V(0, 0.5, 0), 12, { s = 3.4, dir = -f + V(0, 0.4, 0), spread = 34, v = 1.6 })
	F.burst("ring", F.lay(a.X, a.Z, 0.3), 1, { s = 16, c = "ffc890" })
	smear(at, "ffd8a0>e0803a>6a2a10", sec)
	local e = F.new(sec, 0.05, 0.05)
	local set = S.moon(e, 9, "fff3d8", "ff9a40", 1.15)
	local back = e:stream("dust", { at = a, rate = 46, s = 2.8, dir = -f + V(0, 0.5, 0), spread = 30 })
	local sp = e:stream("spark", { at = a, rate = 40, c = "fff3c0>ff8a2a", dir = -f, spread = 34, v = 0.8 })
	e:on(function()
		local p = at()
		local mid = p + V(0, 2.4, 0) + f * 2.2
		set(CFrame.lookAt(mid, mid + f) * A(0.25, 0, 0), 2.8, 1.8, 1 - e.a)
		back.at.CFrame, sp.at.CFrame = F.aim(p + V(0, 0.4, 0), -f + V(0, 0.5, 0)), F.aim(mid, -f)
	end)
	F.after(sec, function()
		local p = at()
		S.shock(p.X, p.Z, 7, "ffcf90")
		F.burst("dust", p + V(0, 0.5, 0), 10, { s = 3.2, v = 1.2 })
		F.burst("spark", p + f * 2 + V(0, 2, 0), 10, { c = "fff3c0>ff8a2a", dir = f, spread = 50 })
	end)
end
function DASH.dance(at, a, b, f, sec) -- танец клинка: росчерки по всему пути
	smear(at, "ffffff>c8b0ff>5a3ab0", sec, 5.2)
	F.burst("flare", a + V(0, 2.6, 0), 1, { s = 6, c = "f0e8ff" })
	local n = 4
	for i = 1, n do
		local q = a:Lerp(b, i / n)
		F.after(sec * i / n, function()
			Swing.cut(F.at(q.X, q.Z), 4.6, "c4a8ff", 2)
			F.burst("spark", F.at(q.X, q.Z, 2.6), 5, { c = "ffffff>c4a8ff", v = 0.7 })
		end)
	end
	F.after(sec, function()
		local p = at()
		Swing.slash({ x = p.X, z = p.Z, yaw = math.atan2(-f.X, -f.Z), reach = 6, arc = 4.4, c = "d8c8ff", c2 = "7a5ae0", i = 2, follow = at })
	end)
end
function DASH.vault(at, a, b, f, sec) -- отскок: порыв ветра
	F.burst("dust", a + V(0, 0.5, 0), 9, { s = 3, dir = -f + V(0, 0.6, 0), spread = 40, v = 1.3 })
	for i = 1, 2 do F.after(i * 0.05, function() local p = at() + V(0, 2.4, 0) F.burst("ring", F.aim(p, f), 1, { s = 13 - i * 3, c = "d8ffe0" }) end) end
	smear(at, "f0fff0>a0f0b0>3a8a5a", sec + 0.05)
	local e = F.new(sec)
	local s = e:stream("streak", { at = a, rate = 40, s = 1.2, c = "ffffff>a0f0b0", dir = -f, spread = 12 })
	e:on(function() s.at.CFrame = F.aim(at() + V(rnd(-1.2, 1.2), rnd(0.6, 4.4), rnd(-1.2, 1.2)), -f) end)
end
--- Рывок умением: rush dance vault.
function M.dash(uid, fx: string, x1, z1, x2, z2, sec: number)
	local a, b = F.at(x1, z1), F.at(x2, z2)
	local d = V(x2 - x1, 0, z2 - z1)
	local f = if d.Magnitude > 0.1 then d.Unit else V(0, 0, -1)
	F.snd("dodge", a, { pitch = 0.85 });
	(DASH[fx] or DASH.vault)(between(uid, x1, z1, x2, z2, sec), a, b, f, max(0.08, sec))
end
--- Уклонение: прозрачный смаз и пыль из-под ног.
function M.dodge(uid, dx, dz)
	local at = M.at(uid)
	if not at then return end
	local p = at()
	local f = V(dx, 0, dz)
	f = if f.Magnitude > 0.05 then f.Unit else V(0, 0, -1)
	F.snd("dodge", p)
	F.burst("dust", p + V(0, 0.4, 0), 7, { s = 2.4, dir = -f + V(0, 0.5, 0), spread = 36 })
	smear(at, "ffffff>b8d8ff>5a8ac8", 0.34, 4.6)
	local e = F.new(0.3)
	local s = e:stream("streak", { at = p, rate = 30, s = 0.9, c = "ffffff>b8d8ff", dir = -f, spread = 8 })
	e:on(function() s.at.CFrame = F.aim(at() + V(rnd(-1, 1), rnd(0.6, 4.2), rnd(-1, 1)), -f) end)
end
--- Прыжок: толчок от земли и след; удар нарисует blast.
function M.leap(uid, x1, z1, x2, z2, sec: number)
	local a = F.at(x1, z1)
	F.snd("dodge", a, { pitch = 0.7 })
	F.burst("dust", a + V(0, 0.4, 0), 12, { s = 3.2, v = 1.2, spread = 88 })
	S.shock(a.X, a.Z, 6, "ffe0b0")
	S.chunks(a, 5, { mesh = { "Rock_Small_01", "Rock_Small_02" }, c = { "8d806c", "6b6152" }, s = { 0.3, 0.8 }, v = { 5, 11 }, up = { 10, 18 }, life = 0.8 })
	local root = rootOf(uid)
	if not root then return end
	local e = F.new(sec)
	local p = root.Position
	local t = e:trail("fff0d0>e0a860>6a4420", 0.3, p - V(0, 2, 0), p + V(0, 1.6, 0), { tr = { { 0, 0.2 }, { 1, 1 } }, face = true, bright = 1.3 })
	e:on(function() if root.Parent then local q = root.Position t.a0.CFrame, t.a1.CFrame = CF(q - V(0, 2, 0)), CF(q + V(0, 1.6, 0)) end end)
end
--- Скачок: здесь схлопнулся — там возник. blink | shadowstep
function M.blink(uid, fx: string, x1, z1, x2, z2)
	local a, b = F.at(x1, z1), F.at(x2, z2)
	local up = V(0, 2.6, 0)
	if fx == "shadowstep" then
		F.snd("cast_shadow", b)
		for i, p in { a, b } do
			F.burst("wisp", p + up, 10, { s = 3.4, v = 1.4 })
			F.burst("dark", p + up, 5, { s = 4.4, v = 1.2 })
			F.burst("smoke", p + V(0, 1, 0), 5, { s = 3.6, c = "3a2060>120620" })
		end
		F.after(0.03, function()
			Swing.cut(b, 5, "a860ff", 3)
			S.shock(b.X, b.Z, 5, "b070ff", { life = 0.24 })
		end)
	else
		F.snd("teleport", b, { pitch = 1.3 })
		F.burst("suck", CF(a + up), 20, { vol = V(6, 7, 6), v = 7, s = 1.1, c = "d8d0ff>7a62f4" })
		S.pillar(a, 0.7, { c = "9a8aff", hot = "f4f0ff", h = 14, life = 0.26 })
		S.pop(b + up, 2.6, "e8e4ff", 0.16)
		S.dome(b + up, 4, { c = "b8a4ff", life = 0.32 })
		F.burst("rune", F.lay(b.X, b.Z, 0.3), 1, { s = 9, c = "f0ecff>8a72ff" })
		F.burst("mote", b + up, 14, { s = 1.5, vol = V(4, 5, 4), c = "f4f0ff>8a72ff", v = 1.5 })
		S.shock(b.X, b.Z, 6, "c8baff")
		F.flash(b + up, "a896ff", 20, 2.4, 0.3)
	end
	-- нить между точками
	local e = F.new(0.24)
	local c = if fx == "shadowstep" then "c884ff>4a10a0" else "ffffff>8a72ff"
	local n = e:beam(c, 0.4, 2.2, { tr = { 0.5, 0.15 }, bright = 1.6 })
	n.a0.CFrame, n.a1.CFrame = CF(a + up), CF(b + up)
	e:on(function(q) n.beam.Width0, n.beam.Width1 = 0.4 * (1 - q), 2.4 * (1 - q) end)
end
--- Удар-мелькание по цели (Затмение и подобные).
function M.flick(uid, x, z, id)
	local p = F.at(x, z)
	local en = Ctl.Entities and Ctl.Entities.get(id)
	local s = if en then clamp(en.radius * 1.3 + 2.5, 3.5, 9) else 4.5
	F.snd("swing_dagger", p, { vol = 0.8 })
	Swing.cut(p, s, "b070ff", 3)
	F.burst("dark", p + V(0, 2.4, 0), 3, { s = s * 0.9 })
	F.burst("wisp", p + V(0, 2.2, 0), 5, { s = s * 0.6 })
	F.burst("flare", p + V(0, 2.8, 0), 1, { s = s * 1.3, c = "f0d8ff" })
	F.flash(p + V(0, 3, 0), "a050ff", 16, 1.5, 0.16)
end

---------------------------------------------------------------- усиления
local BUFF = {}
function BUFF.shout(at, c, r) -- боевой клич: волны звука
	local p = at()
	F.snd("boom_wind", p)
	for i = 0, 2 do
		F.after(i * 0.09, function()
			local q = at()
			S.shock(q.X, q.Z, r * (1 - i * 0.18), if i == 1 then "fff0c8" else c, { w = 0.9 - i * 0.2, h = 0.6, life = 0.42 })
			if i < 2 then S.dome(q + V(0, 3, 0), 5 + i * 3, { c = c, life = 0.34, tr = 0.2 }) end
		end)
	end
	F.burst("dust", p + V(0, 0.5, 0), 12, { s = 4, v = 2, spread = 88 })
	F.burst("streak", p + V(0, 1, 0), 14, { s = 1.6, vol = V(5, 1, 5), c = "fff3c8>" .. c, v = 1.2 })
	F.flash(p + V(0, 4, 0), c, 26, 2.4, 0.4)
	F.shake(0.16, 0.3, p, 40)
end
function BUFF.guard(at, c) -- железная кожа: щиты сходятся и вспыхивают
	F.snd("boom_earth", at(), { pitch = 1.5, vol = 0.7 })
	local e = F.new(0.62, 0.08, 0.2)
	local list = {}
	for i = 1, 4 do
		list[i] = e:mesh("Shield_Ornate_01", c, NEON, 0.4)
		list[i].Size *= 3 / max(list[i].Size.X, list[i].Size.Y)
	end
	e:on(function(q)
		local p = at() + V(0, 2.8, 0)
		local k = 4.2 - 2.4 * out(min(1, q * 1.8))
		for i, s in list do
			s.CFrame = CF(p) * A(0, i * pi / 2 + q * 1.6, 0) * CF(0, 0, -k)
			s.Transparency = 1 - 0.65 * e.a
		end
	end)
	F.after(0.26, function()
		local p = at()
		S.dome(p + V(0, 2.8, 0), 3.8, { c = c, life = 0.4, from = 0.7 })
		F.burst("ring", F.lay(p.X, p.Z, 0.3), 1, { s = 16, c = c })
		F.burst("spark", p + V(0, 2.8, 0), 14, { c = "ffffff>" .. c, v = 0.7, spread = 180 })
		F.burst("flare", p + V(0, 3, 0), 1, { s = 8, c = "fffbe8" })
		F.flash(p + V(0, 3, 0), c, 16, 1.8, 0.3)
	end)
end
function BUFF.icearmor(at, c)
	local p = at()
	F.snd("cast_cold", p)
	local e = F.new(0.95, 0.1, 0.3)
	local list = {}
	for i = 1, 8 do
		list[i] = e:mesh(if i % 2 == 0 then "Gem_04" else "Gem_05", if i % 2 == 0 then "e8faff" else "9adcff", if i % 3 == 0 then NEON else GLASS)
		list[i].Size = V(0.9, 2.4, 0.7)
	end
	e:on(function(q) -- кристаллы поднимаются из земли и облегают героя
		local g = at()
		local k = out(min(1, q * 1.6))
		for i, s in list do
			local an = i * pi / 4 + k * 2.4
			local r, y = 5 - 3.3 * k, 0.4 + (1 + i % 3 * 1.3) * k
			s.CFrame = CF(g + V(sin(an) * r, y, cos(an) * r)) * A(0, an, 0) * A(0.35, 0, 0)
			s.Transparency = 1 - 0.9 * e.a
		end
	end)
	F.burst("snow", p + V(0, 2, 0), 18, { s = 1.6, vol = V(5, 4, 5) })
	F.burst("mist", p + V(0, 0.6, 0), 7, { s = 3.8 })
	S.shock(p.X, p.Z, 7, "d4f4ff")
	F.after(0.5, function() S.dome(at() + V(0, 2.8, 0), 3.6, { c = "bfeaff", life = 0.45, from = 0.75 }) F.burst("flare", at() + V(0, 3, 0), 1, { s = 8, c = "e8faff" }) end)
	F.flash(p + V(0, 3, 0), "9ad8ff", 18, 1.9, 0.5)
end
function BUFF.resonance(at, c) -- всплеск всех стихий сразу
	local p = at()
	F.snd("boom_void", p, { pitch = 1.3 })
	S.pillar(p, 1.6, { c = "ff8aff", hot = "fff0ff", h = 30, life = 0.5 })
	for i, k in { "ff7a3a", "78c8ff", "ffe25a", "b46aff" } do
		F.after((i - 1) * 0.07, function()
			local q = at()
			S.shock(q.X, q.Z, 6 + i * 2.2, k, { w = 0.7, life = 0.45 })
			F.burst("streak", q + V(0, 0.6, 0), 6, { s = 1.8, vol = V(4, 0.4, 4), c = "ffffff>" .. k, v = 1.4 })
			F.burst("mote", q + V(0, 2.5, 0), 5, { s = 2, vol = V(4, 4, 4), c = "ffffff>" .. k, v = 1.6 })
		end)
	end
	S.helix(at, "ffffff>ff90ff", { r = 3.4, h = 8, life = 0.8, turns = 2.2, n = 3 })
	F.burst("rune", F.lay(p.X, p.Z, 0.3), 1, { s = 18, c = "ffe8ff>ff90ff", life = 1.4 })
	F.flash(p + V(0, 4, 0), "ff90ff", 30, 3, 0.6)
end
function BUFF.aura(at, c) -- вспыхивает круг, из него поднимаются лучи своего цвета
	local p = at()
	F.snd("cast_holy", p, { vol = 0.7 })
	local e = F.new(1, 0.12, 0.5)
	local rays = S.rays(e, p.X, p.Z, 3.6, 8, 6.5, "ffffff>" .. c, 1.3)
	local h = S.hoop(e, F.lay(p.X, p.Z, 0.25), 20, c)
	e:on(function(q)
		h.set(1 + 5.5 * out(q), 0.36 * (1 - q) + 0.05, 0.14, 1 - e.a)
		for _, b in rays do b.beam.Width0, b.beam.Width1 = b.w * e.a, b.w * 1.6 * e.a end
	end)
	F.burst("rune", F.lay(p.X, p.Z, 0.3), 1, { s = 12, c = "ffffff>" .. c, life = 1.3 })
	F.burst("mote", p + V(0, 0.6, 0), 12, { s = 1.6, vol = V(6, 0.5, 6), c = "ffffff>" .. c, v = 1.2 })
	F.flash(p + V(0, 3, 0), c, 18, 1.6, 0.5)
end
function BUFF.heal(at)
	local p = at()
	F.snd("cast_holy", p)
	S.pluses(at, 2.6, 6, "8af79a")
	S.helix(at, "f0ffe8>5ae080", { r = 2.4, h = 6, life = 0.7 })
	F.burst("mote", p + V(0, 1, 0), 10, { s = 1.5, vol = V(4, 2, 4), c = "f0ffe8>5ae080" })
	F.burst("spot", F.lay(p.X, p.Z, 0.2), 1, { s = 11, c = "5ae080" })
end
function BUFF.divine(at)
	local p = at()
	F.snd("cast_holy", p)
	S.dome(p + V(0, 2.8, 0), 4, { c = "ffe08a", life = 0.8, from = 0.7 })
	S.helix(at, "fffbe6>ffc23a", { r = 2.8, h = 7, life = 0.8, n = 3 })
	F.burst("mote", p + V(0, 1, 0), 12, { s = 1.7, vol = V(4, 3, 4), c = "fff6c8>ffc23a" })
	F.burst("ring", F.lay(p.X, p.Z, 0.3), 1, { s = 16, c = "ffe08a" })
	F.flash(p + V(0, 3, 0), "ffd668", 16, 1.6, 0.5)
end
--- Усиление: вид из умения; r — радиус (клич).
function M.buff(uid, fx: string, id, r)
	local at = M.at(uid)
	if at then (BUFF[fx] or BUFF.aura)(at, hue(id) or "ffe0a0", if type(r) == "number" and r > 2 then r else 14) end
end
M.BUFF = BUFF

---------------------------------------------------------------- приспособления
function M.gadget(gid, fx: string, x, z, sec, uid, r, n)
	if M.gadgets[gid] then M.unset(gid) end
	local p = F.at(x, z)
	local e = F.new(max(0.2, sec), 0.25, 0.3)
	local g = { e = e, x = x, z = z, fx = fx }
	M.gadgets[gid] = g
	if fx == "orbit" then
		-- клинки кружат вокруг героя
		local at = M.at(uid, x, z)
		n, r = clamp(n or 3, 1, 8), r or 9
		local list = {}
		for i = 1, n do
			local m, ghost = e:mesh("Straightsword_01", "eef0ff"), e:mesh("Straightsword_01", "8a9aff", NEON, 0.55)
			m.Size *= 4.6 / max(m.Size.X, m.Size.Y, m.Size.Z)
			ghost.Size = m.Size * 1.2
			local q = at()
			list[i] = { m, ghost, e:trail("ffffff>9aa8ff>2a2a8a", 0.26, q, q, { tr = { 0.1, 0.55, 1 }, bright = 1.4 }) }
		end
		F.snd("swing_sword", p, { pitch = 1.2 })
		local t = 0
		e:on(function(_, dt)
			local q = at()
			t += dt
			for i, b in list do
				local an = e.t * 5.2 + i / n * 2 * pi
				local k = r * 0.82 * out(min(1, e.t * 3)) * (0.4 + 0.6 * e.a)
				local cf = CF(q + V(sin(an) * k, 2.7 + 0.3 * sin(e.t * 3 + i), cos(an) * k)) * A(0, an + pi / 2, 0)
				local blade = cf * A(-pi / 2 + 0.15, 0, 0)
				b[1].CFrame, b[2].CFrame = blade, blade
				b[1].Transparency, b[2].Transparency = 1 - e.a, 1 - 0.45 * e.a
				b[3].a0.CFrame, b[3].a1.CFrame = cf * CF(-1, 0, 1.6), cf * CF(0.9, 0, 1.6)
			end
			if t > 0.5 then t = 0 F.snd("fly_wind", q, { vol = 0.3 }) end
		end)
		return
	end
	local cf = F.lay(x, z, 0, 2)
	local o = Props.gadget(F.home, cf, fx, nil)
	-- у моделей свои огни: общий предел держит только наш запас
	for _, d in o.model:GetDescendants() do if d:IsA("Light") then d:Destroy() end end
	g.o = o
	local trap = fx == "spiketrap" or fx == "firetrap"
	local c = if fx == "totem" then "ffb0ff" elseif fx == "firetrap" then "ff8a30" elseif fx == "spiketrap" then "ff6050" else "ffe0a0"
	F.snd("boom_earth", p, { pitch = 1.4, vol = 0.6 })
	F.burst("dust", p + V(0, 0.4, 0), 8, { s = 2.6 })
	F.burst("ring", F.lay(x, z, 0.3), 1, { s = 14, c = c })
	F.flash(p + V(0, 3, 0), c, 14, 1.4, 0.3)
	local rim = trap and r and r > 0 and S.hoop(e, F.lay(x, z, 0.25, r * 0.5), 18, c)
	local lamp = (fx == "totem" or fx == "firetrap") and e:light(p + V(0, if fx == "totem" then 7 else 2, 0), c, 14, 1.1)
	e:on(function(_, dt)
		if o.step then o.step(e.t, dt) end
		if rim then rim.set(r * out(min(1, e.t * 3)), 0.14, 0.08, 1 - e.a * (0.3 + 0.12 * sin(e.t * 4))) end
	end)
	e.done = function()
		o.model:Destroy()
		if M.gadgets[gid] == g then M.gadgets[gid] = nil end
		if not g.fired then F.burst("dust", p + V(0, 1, 0), 6, { s = 2.6 }) end
	end
end
function M.unset(gid, fired)
	local g = M.gadgets[gid]
	if not g then return end
	M.gadgets[gid] = nil
	g.fired = fired
	g.e:stop(if fired then 0 else 0.25)
end
--- Турель или тотем стреляет в точку.
function M.shot(gid, x, z)
	local g = M.gadgets[gid]
	if not g or not g.o then return end
	if g.o.aim then g.o.aim(x, z) end
	local f = V(x - g.x, 0, z - g.z)
	f = if f.Magnitude > 0.1 then f.Unit else V(0, 0, -1)
	if g.fx == "totem" then
		local p = F.at(g.x, g.z, 7.6)
		F.burst("flare", p, 1, { s = 6, c = "ffe0ff" })
		F.burst("spark", p, 6, { c = "ffffff>ffb0ff", v = 0.5 })
	else
		local p = F.at(g.x, g.z, 3.6) + f * 2.6
		F.snd("swing_bow", p, { pitch = 0.75 })
		F.burst("flare", p, 1, { s = 4, c = "fff0c8" })
		F.burst("dust", p, 3, { s = 1.6, dir = f, spread = 20 })
	end
end

---------------------------------------------------------------- удержание: луч пустоты и вихрь
local function turn(a: number, b: number): number return (b - a + pi) % (2 * pi) - pi end
local function beam(uid, yaw: number, len: number)
	local at = M.at(uid)
	if not at then return nil end
	local e = F.new(math.huge, 0.12, 0.18)
	local ch = { e = e, yaw = yaw, len = len, seen = F.clock, kind = "beam" }
	local core, mid = e:part("Block", "f8e0ff"), e:part("Block", "9a40ff", NEON, 0.4)
	local dark, shell = e:part("Ball", "0c0218", SMOOTH), e:part("Ball", "c884ff", FIELD)
	local halo = e:beam("a050ff", 7, 7, { tex = "implode", tr = { 0.15, 0.15 }, bright = 1.7 })
	local wires = {}
	local p0 = at()
	for i = 1, S.many(4, 2) do wires[i] = S.tendril(e, p0, p0, 1, "f0c8ff>8a2aff", 0.5, 0.3) end
	local puff = e:stream("wisp", { at = p0, vol = V(2, 2, 10), rate = 40, s = 2.4, v = 0.7 })
	local lamp, lamp2 = e:light(p0, "a050ff", 22, 2), e:light(p0, "a050ff", 26, 2.4)
	local tick, cur = 0, yaw
	e:on(function(_, dt)
		local want = ch.yaw
		local root = rootOf(uid)
		if uid == Ctl.uid and root then
			-- свой герой смотрит туда, куда светит: отзывчивее, чем ждать сервера
			local l = root.CFrame.LookVector
			local y = math.atan2(-l.X, -l.Z)
			if math.abs(turn(want, y)) < 0.7 then want = y end
		end
		cur += turn(cur, want) * min(1, dt * 16)
		local f = F.fwd(cur)
		local g = at() + V(0, 2.9, 0)
		local a = hand(uid) or g + f * 1.6
		a = V(a.X, g.Y, a.Z)
		local b = V(g.X + f.X * ch.len, F.y(g.X + f.X * ch.len, g.Z + f.Z * ch.len, g.Y - 3) + 2.4, g.Z + f.Z * ch.len)
		local mid0, long = CFrame.lookAt((a + b) / 2, b), (b - a).Magnitude
		local k = e.a * (1 + 0.16 * sin(e.t * 46))
		core.Size, core.CFrame = V(0.5 * k + 0.02, 0.5 * k + 0.02, long), mid0
		mid.Size, mid.CFrame = V(1.5 * k + 0.02, 1.3 * k + 0.02, long), mid0
		dark.Size, dark.CFrame = V(1, 1, 1) * 1.5 * k, CF(a)
		shell.Size, shell.CFrame = V(1, 1, 1) * 2.6 * k, CF(a) * A(e.t * 5, e.t * 3, 0)
		halo.a0.CFrame, halo.a1.CFrame = CF(a - f * 5), CF(b + f * 5)
		halo.beam.Width0, halo.beam.Width1 = 7 * k, 7 * k
		for i, w in wires do
			S.bend(w, a, b, 3.4 * sin(e.t * (9 + i * 2.3) + i * 1.7))
			w.beam.Width0, w.beam.Width1 = 0.55 * k, 0.3 * k
		end
		puff.at.Size, puff.at.CFrame = V(2, 2, max(1, long)), mid0
		lamp:set(a + f * 4, e.a) lamp2:set(b, e.a)
		tick += dt
		if tick > 0.07 and not e.over then
			tick = 0
			F.burst("wisp", b, 3, { s = 3.4 })
			F.burst("spark", b, 5, { c = "f6d8ff>8a2aff", dir = -f + V(0, 0.6, 0), spread = 60, v = 0.8 })
			F.burst("dark", b, 1, { s = 4 })
			F.burst("spot", F.lay(b.X, b.Z, 0.2), 1, { s = 8, c = "7a2af0", life = 1.2 })
		end
		if F.clock - ch.seen > 1.1 and not e.over then M.release(uid) end -- вестей нет: луч оборвался
	end)
	F.cry("cast", "void", p0)
	ch.sound = F.snd("zone_void", p0, { loop = true })
	return ch
end
--- Начало удержания (чужой герой — событие chan, свой — от Skill).
function M.chan(uid, id, yaw, r)
	M.release(uid)
	local sk = Ctl.Data.skills[id]
	if sk and sk.type == "spin" then
		local at = M.at(uid)
		if not at then return end
		local e = Swing.whirl(at, if type(r) == "number" and r > 2 then r else 10, hue(id))
		M.chans[uid] = { e = e, kind = "spin", seen = F.clock, sound = F.snd("fly_wind", at(), { loop = true }) }
	else M.chans[uid] = beam(uid, yaw or 0, 46) end
end
--- Очередная весть о луче: поворот и длина.
function M.beam(uid, yaw, len)
	local ch = M.chans[uid]
	if not ch or ch.kind ~= "beam" then
		if ch then M.release(uid) end
		ch = beam(uid, yaw, len)
		M.chans[uid] = ch
	end
	if ch then ch.yaw, ch.len, ch.seen = yaw, len, F.clock end
end
function M.release(uid)
	local ch = M.chans[uid]
	if not ch then return end
	M.chans[uid] = nil
	ch.e:stop(0.18)
	if ch.sound and Ctl.Audio then Ctl.Audio.stop(ch.sound, 0.2) end
end

---------------------------------------------------------------- фляга, уровень, жизнь и смерть
function M.drink(uid, flask)
	local at = M.at(uid)
	if not at then return end
	local d = Ctl.Data.flasks[flask]
	local c = d and d.color or "ff6a6a"
	local p = at()
	F.snd("drink", p)
	S.helix(at, "ffffff>" .. c, { r = 2.2, h = 6.4, life = 0.65, turns = 1.8 })
	F.burst("mote", p + V(0, 1.5, 0), 12, { s = 1.5, vol = V(3.4, 3, 3.4), c = "ffffff>" .. c, v = 1.2 })
	F.burst("ring", F.lay(p.X, p.Z, 0.3), 1, { s = 11, c = c })
	F.burst("spot", F.lay(p.X, p.Z, 0.2), 1, { s = 9, c = c })
	F.flash(p + V(0, 3, 0), c, 12, 1.3, 0.35)
end
--- Новый уровень: золотой столб, руна и искры.
function M.level(uid)
	local at = M.at(uid)
	if not at then return end
	local p = at()
	local mine = uid == Ctl.uid
	F.snd("level", if mine then nil else p)
	S.pillar(p, 2.2, { c = "ffc23a", hot = "fffbe6", h = 60, life = 1 })
	S.helix(at, "fffbe6>ffc23a", { r = 4, h = 11, life = 1.1, turns = 2.6, n = 3, w = 0.7 })
	for i = 0, 2 do F.after(i * 0.16, function() local q = at() S.shock(q.X, q.Z, 9 + i * 4, "ffe08a", { w = 0.9, h = 0.4, life = 0.55 }) end) end
	F.burst("rune", F.lay(p.X, p.Z, 0.35), 1, { s = 22, c = "fff3c0>ffb63a", life = 2 })
	F.burst("streak", p + V(0, 0.5, 0), 20, { s = 2.2, vol = V(8, 0.5, 8), c = "fffbe6>ffc84a", v = 1.5 })
	F.burst("mote", p + V(0, 2, 0), 26, { s = 2.2, vol = V(7, 6, 7), c = "fff6c8>ffb63a", v = 1.8, life = 1.4 })
	F.burst("spot", F.lay(p.X, p.Z, 0.2), 1, { s = 30, c = "ffc650", life = 2.4 })
	F.flash(p + V(0, 5, 0), "ffd668", 40, 3.6, 1)
	if mine then F.shake(0.18, 0.5) end
end
function M.revive(uid, x, z)
	local p = F.at(x, z)
	local at = M.at(uid, x, z)
	F.snd("boom_holy", p)
	S.pillar(p, 2.6, { c = "9ae8ff", hot = "ffffff", h = 60, life = 0.9 })
	S.helix(at, "ffffff>9ae8ff", { r = 3.6, h = 9, life = 1, turns = 2.4, n = 3 })
	S.shock(p.X, p.Z, 13, "d8f8ff", { w = 0.9, life = 0.5 })
	F.burst("rune", F.lay(p.X, p.Z, 0.35), 1, { s = 18, c = "ffffff>7ad8ff", life = 1.6 })
	F.burst("mote", p + V(0, 2, 0), 22, { s = 2, vol = V(6, 5, 6), c = "ffffff>9ae8ff", v = 1.6 })
	F.burst("streak", p + V(0, 0.5, 0), 14, { s = 1.9, vol = V(7, 0.5, 7), c = "ffffff>9ae8ff", v = 1.3 })
	F.flash(p + V(0, 5, 0), "b8f0ff", 34, 3.2, 0.8)
end
--- Герой пал: свет уходит из тела.
function M.fall(uid)
	local at = M.at(uid)
	if not at then return end
	local p = at()
	F.snd("hero_die", if uid == Ctl.uid then nil else p)
	S.shock(p.X, p.Z, 9, "ff5040", { life = 0.5, w = 0.8 })
	F.burst("wisp", p + V(0, 2, 0), 10, { s = 3.6, c = "ff8a7a>4a0a10", acc = V(0, 5, 0) })
	F.burst("dark", p + V(0, 2, 0), 5, { s = 5 })
	F.burst("streak", p + V(0, 1, 0), 12, { s = 1.7, vol = V(4, 1, 4), c = "ffffff>ff8a7a", life = 1.6 })
	F.burst("scorch", F.lay(p.X, p.Z, 0.14), 1, { s = 13, c = "2a0408", life = 1.4 })
	F.flash(p + V(0, 3, 0), "ff4030", 26, 2.4, 0.5)
	if uid == Ctl.uid then F.shake(0.5, 0.6) end
end
function M.clear()
	for uid in table.clone(M.chans) do M.release(uid) end
	table.clear(M.gadgets)
end
return M
