--!nonstrict
--[[ Эффекты монстров: броски дугой, прыжки, рывки, вращающиеся лучи, исчезновения, оглушение, стадии боссов, гибель.
Доводы — как в событиях сервера. Mob.off(id) — существо исчезло: его лучи и следы гаснут. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local Hit = require(script.Parent.Hit)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos, min, max, clamp = math.pi, math.sin, math.cos, math.min, math.max, math.clamp
local rnd, out, NEON, FIELD, GLASS, SMOOTH = S.rnd, S.out, S.NEON, S.FIELD, S.GLASS, S.SMOOTH
local EL = F.EL
local M = { own = {} } -- own[id] = список эффектов существа

local function ent(id) return Ctl.Entities and id and Ctl.Entities.get(id) or nil end
local function hold(id, e)
	if not id then return e end
	local l = M.own[id]
	if not l then
		l = {}
		M.own[id] = l
	end
	l[#l + 1] = e
	e.done = function()
		local i = table.find(l, e)
		if i then table.remove(l, i) end
		if #l == 0 and M.own[id] == l then M.own[id] = nil end
	end
	return e
end
function M.off(id) for _, e in table.clone(M.own[id] or {}) do e:stop(0.2) end end

--- Замах со стихией: сила стягивается к телу до самого удара.
function M.charge(e, dt: string, wind: number)
	local c = EL[dt] or EL.void
	local s = clamp(e.radius, 1, 6)
	local function at() return if Ctl.Entities.mid then Ctl.Entities.mid(e) else F.at(e.x, e.z, 3) end
	local q = hold(e.id, F.new(min(wind, 2.5), 0.1, 0.1))
	local pull = q:stream("suck", { at = CF(at()), vol = V(1, 1, 1) * (4 + s * 2.4), rate = 24, v = 4 + s * 2.2, s = 0.9 + s * 0.2, c = c.hot .. ">" .. c.a })
	local glow = q:stream("glow", { at = at(), rate = 9, s = 3 + s * 1.6, c = c.a, life = 0.9 })
	q:on(function() pull.at.CFrame, glow.at.CFrame = CF(at()), CF(at()) end)
end

---------------------------------------------------------------- бросок дугой
local LOB = {
	rock = function(e, r) local m = e:mesh("Rock_Round_01", "8a7c68", SMOOTH) m.Size = V(1, 1, 1) * 3 return m, { dust = { rate = 16, s = 1.7 } } end,
	spit = function(e, r) local m = e:part("Ball", "a8f050") m.Size = V(1, 1, 1) * 1.5 return m, { drop = { rate = 32, s = 1.2, v = 0.3, c = "c8ff6a>4aa020" } }, "d8ff8a>4aa020" end,
	bomb = function(e, r) local m = e:mesh("Barrel_01") m.Size *= 2.4 / m.Size.Y return m, { spark = { rate = 34, c = "fff3b0>ff8a2a", v = 0.3 }, smoke = { rate = 12, s = 1.4 } }, "ffd890>ff6a1a" end,
	fire = function(e, r) local m = e:part("Ball", "ffd87a") m.Size = V(1, 1, 1) * 1.8 return m, { flame = { rate = 34, s = 2.4, v = 0.3, c = "fff3a8>ff8a1a>b82006" }, ember = { rate = 18, c = "ffe08a>ff5a14" } }, "fff3a8>ff7a1a" end,
	ice = function(e, r) local m = e:mesh("Gem_01", "bfeaff", GLASS) m.Size = V(1, 1, 1) * 2.2 return m, { snow = { rate = 26, s = 1.4 } }, "ffffff>7ac8ff" end,
	void = function(e, r) local m = e:part("Ball", "12041e", SMOOTH) m.Size = V(1, 1, 1) * 1.9 return m, { wisp = { rate = 24, s = 2.2 } }, "e0a0ff>4a10a0" end,
	web = function(e, r) local m = e:part("Ball", "f4f4ec", SMOOTH) m.Size = V(1, 1, 1) * 1.5 return m, {}, "ffffff>c8c8c0" end,
}
LOB.acid, LOB.hit = LOB.spit, LOB.rock
--- Снаряд летит дугой от существа в точку; удар нарисует blast.
function M.lob(id, x, z, sec: number, fx: string)
	local en = ent(id)
	local b = F.at(x, z, 0.6)
	local a = if en and Ctl.Entities.mid then Ctl.Entities.mid(en) + V(0, 1, 0) else b + V(0, 8, 0)
	local e = F.new(max(0.1, sec))
	local body, puffs, c = (LOB[fx] or LOB.rock)(e)
	local nodes = {}
	for name, o in puffs do o.at = a table.insert(nodes, e:stream(name, o)) end
	local t = c and e:trail(c, 0.26, a, a, { face = true, bright = 1.5 })
	local h = clamp((V(b.X, 0, b.Z) - V(a.X, 0, a.Z)).Magnitude * 0.34, 5, 20)
	F.snd("swing_axe", a, { vol = 0.6 })
	e:on(function(q)
		local p = a:Lerp(b, q) + V(0, 4 * h * q * (1 - q), 0)
		body.CFrame = CF(p) * A(e.t * 7, e.t * 4, 0)
		for _, n in nodes do n.at.CFrame = CF(p) end
		if t then t.a0.CFrame, t.a1.CFrame = CF(p + V(0, 0.6, 0)), CF(p - V(0, 0.6, 0)) end
	end)
end

---------------------------------------------------------------- прыжки и рывки
function M.leap(id, x1, z1, x2, z2, sec: number)
	local en = ent(id)
	local s = if en then clamp(en.radius, 1.2, 6) else 2
	local a = F.at(x1, z1)
	F.burst("dust", a + V(0, 0.4, 0), 10, { s = 1.8 + s, v = 0.8 + s * 0.12, spread = 88 })
	S.shock(a.X, a.Z, 2.5 + s * 2, "f0dcb8", { life = 0.3 })
	S.chunks(a, 3 + s, { mesh = { "Rock_Small_01", "Rock_Small_02" }, c = { "8d806c", "6b6152" }, s = { 0.3, 0.5 + s * 0.15 }, v = { 5, 12 }, up = { 9, 18 }, life = 0.8 })
	F.after(sec, function() -- пыль приземления; сам удар — blast
		local b = F.at(x2, z2)
		F.burst("dust", b + V(0, 0.4, 0), 8, { s = 1.8 + s, v = 1, spread = 88 })
		F.shake(0.03 + s * 0.035, 0.2, b, 50)
	end)
end
local RUSH = { fire = { "fff3a8>ff7a1a>6a1404", "flame", "fff3a8>ff8a1a>b82006" }, cold = { "ffffff>8ad4ff>1d4f9e", "mist", nil }, void = { "e0a0ff>7a2af0>1c0638", "wisp", nil }, light = { "ffffff>ffe25a>8a6a10", "zap", "ffffff>ffe25a" } }
RUSH.ice = RUSH.cold
--- Рывок существа: широкий смаз, пыль и камни из-под ног.
function M.dash(id, x1, z1, x2, z2, sec: number, fx)
	local en = ent(id)
	local s = if en then clamp(en.radius, 1.4, 7) else 2.4
	local a, b = F.at(x1, z1), F.at(x2, z2)
	local d = V(x2 - x1, 0, z2 - z1)
	local f = if d.Magnitude > 0.1 then d.Unit else V(0, 0, -1)
	local look = RUSH[fx or ""] or { "fff0d8>c0a078>5a4632", "dust", nil }
	sec = max(0.06, sec)
	local e = hold(id, F.new(sec, 0, 0))
	local t = e:trail(look[1], 0.32, a, a + V(0, s * 2, 0), { tr = { { 0, 0.3 }, { 0.5, 0.7 }, { 1, 1 } }, w = { 1, 0.6 }, bright = 1.2 })
	local n1 = e:stream(look[2], { at = a, rate = 40, s = 1.4 + s, c = look[3], dir = V(0, 1, 0) - f, spread = 28 })
	local n2 = e:stream("dust", { at = a, rate = 24, s = 1.4 + s, dir = V(0, 1, 0) - f, spread = 34 })
	F.snd(if fx == "fire" then "boom_fire" else "boom_earth", a, { vol = 0.7, pitch = 1.2 })
	F.burst("ring", F.lay(a.X, a.Z, 0.3), 1, { s = 8 + s * 4, c = "ffe0b0" })
	e:on(function(q)
		local m = ent(id)
		local p = if m then V(m.x, m.y, m.z) else a:Lerp(b, q)
		t.a0.CFrame, t.a1.CFrame = CF(p + V(0, 0.4, 0)), CF(p + V(0, 0.6 + s * 2, 0))
		n1.at.CFrame, n2.at.CFrame = F.aim(p + V(0, 1, 0), V(0, 1, 0) - f), F.aim(p + V(0, 0.4, 0), V(0, 1, 0) - f)
	end)
	F.after(sec, function()
		F.burst("dust", b + V(0, 0.4, 0), 7, { s = 1.6 + s, dir = f + V(0, 0.4, 0), spread = 50 })
		F.shake(0.04 + s * 0.02, 0.15, b, 40)
	end)
end

---------------------------------------------------------------- вращающиеся лучи
local BEAM = {
	sun = { "fffbe6", "ffc23a", "mote", "fff6c8>ffc23a", "holy" }, fire = { "fff3b8", "ff6a1a", "ember", "ffe08a>ff5a14", "fire" },
	void = { "f6d8ff", "8a30ff", "wisp", "d890ff>5a10c0", "void" }, cold = { "f4fdff", "46a4f4", "snow", "ffffff>a4e6ff", "cold" },
	light = { "ffffff", "ffd83a", "spark", "ffffff>ffd83a", "light" }, phys = { "ffffff", "ff9a7a", "spark", "ffffff>ffb090", "holy" },
}
function M.beam(id, x, z, yaw, n, len, w, sec, rot, dt, t0)
	local en = ent(id)
	local look = BEAM[dt] or BEAM.phys
	local left = sec - max(0, Ctl.now() - (t0 or Ctl.now()))
	if left <= 0.05 then return end
	local e = hold(id, F.new(left, 0.2, 0.25))
	local h = if en then clamp(en.radius * 0.9 + 1.2, 2, 4.5) else 2.6
	local p = F.at(x, z, h)
	local rays = {}
	for i = 1, n do
		rays[i] = { e:part("Block", look[1]), e:part("Block", look[2], NEON, 0.45), e:beam(look[2], w * 2, w * 2, { tex = "implode", tr = { 0.1, 0.3 }, bright = 1.5 }), (i - 1) / n * 2 * pi }
	end
	local ball, shell = e:part("Ball", look[1]), e:part("Ball", look[2], FIELD)
	local lamp = e:light(p, look[2], 34, 2.6)
	F.cry("boom", look[5], p)
	local sound = F.snd("zone_" .. look[5], p, { loop = true })
	local tick, spin = 0, math.rad(rot or 0)
	t0 = t0 or Ctl.now()
	e:on(function(_, dt2)
		local base = yaw + spin * (Ctl.now() - t0)
		local k = e.a * (1 + 0.1 * sin(e.t * 38))
		tick += dt2
		local puff = tick > 0.06
		if puff then tick = 0 end
		for i, r in rays do
			local f = F.fwd(base + r[4])
			local b = F.at(x + f.X * len, z + f.Z * len, 1.6)
			local cf = CFrame.lookAt((p + b) / 2, b)
			local L = (b - p).Magnitude
			r[1].Size, r[1].CFrame = V(w * 0.3 * k + 0.02, w * 0.26 * k + 0.02, L), cf
			r[2].Size, r[2].CFrame = V(w * 0.85 * k + 0.02, w * 0.5 * k + 0.02, L), cf
			r[3].a0.CFrame, r[3].a1.CFrame = CF(p), CF(b + f * 6)
			r[3].beam.Width0, r[3].beam.Width1 = w * 2.2 * k, w * 2 * k
			if puff then
				local q = rnd(0.15, 1)
				F.burst(look[3], p:Lerp(b, q), 3, { s = if look[3] == "wisp" then 2.6 else 1.6, c = look[4], v = 0.7 })
				if i % 2 == 1 then F.burst("spot", F.lay(x + f.X * len * q, z + f.Z * len * q, 0.2), 1, { s = w * 2.2, c = look[2], life = 1.1 }) end
			end
		end
		ball.Size, ball.CFrame = V(1, 1, 1) * (w * 0.7 + 0.8) * k, CF(p)
		shell.Size, shell.CFrame = V(1, 1, 1) * (w * 1.2 + 1.6) * k, CF(p) * A(e.t * 2, e.t * 3, 0)
		lamp:set(nil, e.a * (0.85 + 0.15 * sin(e.t * 20)))
	end)
	local done = e.done
	e.done = function(q)
		if done then done(q) end
		if sound and Ctl.Audio then Ctl.Audio.stop(sound, 0.3) end
	end
end

---------------------------------------------------------------- исчезновения и состояния
local HIDE = {
	burrow = function(p, s, show)
		F.snd("boom_earth", p, { vol = 0.7 })
		F.burst("dust", p + V(0, 0.4, 0), 12, { s = 2 + s, v = 0.9, c = "c0a078" })
		S.chunks(p, 6 + s, { mesh = { "Rock_Small_01", "Rock_Small_02" }, c = { "7a6448", "93795a" }, s = { 0.4, 0.8 + s * 0.15 }, v = { 4, 12 }, up = { 12, 24 }, r = s })
		S.crown(p.X, p.Z, s * 1.1, 7, 0.8 + s * 0.35, { mesh = { "Rock_01", "Rock_Small_01" }, c = { "7a6448", "5e4c38" }, hold = 1, lean = 0.8 })
	end,
	splash = function(p, s, show)
		F.snd("hit_slime", p, { pitch = 0.8 })
		F.burst("drop", p + V(0, 0.6, 0), 18, { s = 1.7, c = "f0fcff>7ac8e0", v = 0.9 + s * 0.1 })
		F.burst("mist", p + V(0, 0.6, 0), 6, { s = 2.4 + s, c = "d8f4ff" })
		S.shock(p.X, p.Z, 3 + s * 1.8, "d8f8ff", { life = 0.45 })
		F.after(0.1, function() S.shock(p.X, p.Z, 2 + s * 1.4, "8ad0e8", { life = 0.5 }) end)
	end,
	shadowstep = function(p, s, show)
		F.snd("cast_shadow", p, { vol = 0.8 })
		F.burst("wisp", p + V(0, s * 1.2, 0), 10, { s = 2 + s, v = 0.8 + s * 0.12 })
		F.burst("dark", p + V(0, s * 1.2, 0), 5, { s = 2.6 + s * 1.2 })
		if show then S.shock(p.X, p.Z, 3 + s * 1.6, "b070ff", { life = 0.26 }) else F.burst("suck", CF(p + V(0, s * 1.2, 0)), 16, { vol = V(1, 1, 1) * (4 + s * 2), v = 4 + s * 2, s = 1.1 }) end
	end,
}
function M.hide(id, x, z, fx, show: boolean?)
	local en = ent(id)
	M.off(id);
	(HIDE[fx] or HIDE.shadowstep)(F.at(x, z), if en then clamp(en.radius, 1.2, 6) else 2, show)
end
function M.blink(id, x1, z1, x2, z2)
	local en = ent(id)
	local s = if en then clamp(en.radius, 1.2, 6) else 2
	local a, b = F.at(x1, z1), F.at(x2, z2)
	HIDE.shadowstep(a, s, false)
	HIDE.shadowstep(b, s, true)
	local e = F.new(0.28)
	local n = e:beam("c884ff>4a10a0", 0.4, s, { tr = { 0.5, 0.1 }, bright = 1.6 })
	n.a0.CFrame, n.a1.CFrame = CF(a + V(0, s * 1.2, 0)), CF(b + V(0, s * 1.2, 0))
	e:on(function(q) n.beam.Width0, n.beam.Width1 = 0.4 * (1 - q), s * 1.4 * (1 - q) end)
end
--- Оглушение и заморозка: миг, когда приём сработал (сами звёзды и лёд держит Entities).
function M.stun(id, sec, kind)
	local en = ent(id)
	if not en then return end
	local p, s = F.at(en.x, en.z), clamp(en.radius, 1.2, 6)
	if kind == "freeze" then
		F.snd("hit_ice", p)
		S.crown(p.X, p.Z, s * 1.15, 6 + s, 1.6 + s * 0.6, { mesh = { "Gem_04", "Gem_05" }, c = { "d8f4ff", "9adcff" }, mat = GLASS, w = 0.32, tr = 0.12, hold = max(0.3, min(sec or 1, 4) - 0.4), lean = 0.35 })
		F.burst("snow", p + V(0, s * 1.4, 0), 12, { s = 1.5 })
		F.burst("mist", p + V(0, 0.6, 0), 5, { s = 2 + s })
	else
		local h = if Ctl.Entities.head then Ctl.Entities.head(en) else p + V(0, 5, 0)
		F.burst("flare", h, 1, { s = 5 + s, c = "fff0a0" })
		F.burst("ring", F.aim(h, V(0, 1, 0)), 1, { s = 8 + s * 2, c = "ffe25a" })
		F.burst("spark", h, 7, { c = "ffffff>ffe25a", v = 0.5 })
	end
end
--- Босс сменил стадию: рёв, волны и столб силы.
function M.phase(id, n)
	local en = ent(id)
	if not en then return end
	local p, s = F.at(en.x, en.z), clamp(en.radius, 3, 8)
	local dt = en.def and en.def.dt or "fire"
	local c = EL[dt] or EL.fire
	F.flash(p + V(0, 6, 0), "ff6040", 50, 4, 0.8)
	S.pillar(p, s * 0.7, { c = c.b, hot = c.hot, h = 60, life = 0.7 })
	for i = 0, 3 do F.after(i * 0.12, function() S.shock(p.X, p.Z, s * (3 + i * 1.6), if i % 2 == 0 then "ff6a4a" else c.a, { w = 1.2, h = 0.8, life = 0.55 }) end) end
	S.dome(p + V(0, s, 0), s * 2.6, { c = "ff8a6a", life = 0.5 })
	S.cracks(p.X, p.Z, s * 3.4, 8, { glow = c.b, w = 0.9, life = 2.4 })
	F.burst("streak", p + V(0, 0.5, 0), 24, { s = 2.8, vol = V(s * 4, 0.5, s * 4), c = c.hot .. ">" .. c.b, v = 1.8 })
	F.burst("dust", p + V(0, 0.6, 0), 16, { s = 5, v = 2.2, spread = 88 })
	F.shake(0.5, 0.6, p, 110)
end
-- краска души по роду
local SOUL = { undead = "holy", void = "void", spirit = "cold", demon = "fire", slime = "poison", plant = "poison", crystal = "void", cult = "void", construct = "phys", object = "phys" }
--- Гибель: душа вырывается вверх; чем важнее враг, тем ярче.
function M.die(e, x, z)
	local boss, elite = e and e.boss, e and e.elite
	local p, s = F.at(x, z), if e then clamp(e.radius, 1, 8) else 1.6
	local fam = e and e.def and e.def.fam or ""
	local c = EL[SOUL[fam] or "phys"]
	if e and e.team == 3 then
		F.burst("dust", p + V(0, 0.8, 0), 7, { s = 2.2 })
		return
	end
	F.burst("dust", p + V(0, 0.5, 0), if elite or boss then 10 else 5, { s = 1.4 + s, v = 0.7 })
	F.burst("streak", p + V(0, 0.8, 0), if elite then 10 else 4, { s = 0.9 + s * 0.2, vol = V(s, 0.5, s), c = c.hot .. ">" .. c.a, v = 0.8 })
	if elite or boss then
		S.shock(p.X, p.Z, 4 + s * 2, "ffd890", { w = 0.7, life = 0.45 })
		S.pillar(p, 0.5 + s * 0.25, { c = "ffb63a", hot = "fff6d8", h = if boss then 70 else 34, life = if boss then 1.1 else 0.5 })
		F.burst("mote", p + V(0, s, 0), 14, { s = 1.9, vol = V(1, 1, 1) * s * 1.6, c = "fff6c8>ffb63a", v = 1.6 })
		F.flash(p + V(0, 4, 0), "ffcf70", if boss then 50 else 26, 2.8, 0.5)
	end
	if boss then
		for i = 1, 4 do F.after(i * 0.16, function() S.shock(p.X, p.Z, s * (1.6 + i * 1.3), if i % 2 == 0 then "ffe8b0" else c.a, { w = 1.2, h = 0.7, life = 0.6 }) end) end
		S.cracks(p.X, p.Z, s * 2.6, 9, { glow = "ffc850", life = 2.6, w = 0.9 })
		F.burst("streak", p + V(0, 0.5, 0), 26, { s = 3, vol = V(s * 2, 0.5, s * 2), c = "fffbe6>ffb63a", v = 2, life = 1.5 })
		F.burst("rune", F.lay(p.X, p.Z, 0.35), 1, { s = s * 6, c = "fff3c0>ffb63a", life = 2.4 })
	end
end
function M.clear() table.clear(M.own) end
return M
