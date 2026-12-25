--!nonstrict
--[[ Удары и взрывы: blast, nova, chain, fall, rain, linefx, conefx, ringfx, попадания по телу.
	Hit.boom(стихия, точка на земле, r) — взрыв стихии · Hit.blast(вид, x, z, r, стихия, yaw, id) · Hit.nova(вид, x, z, r, стихия, i)
	Hit.line(вид, x, z, yaw, длина, ширина, стихия) · Hit.cone(…, угол°, …) · Hit.ring(вид, x, z, r, внутр., стихия) · Hit.fall(вид, x, z, r, сек)
	Hit.rain(x, z, r, задержка, сек) · Hit.chain(стихия, точки) · Hit.touch(точка, стихия, размер, крит, порода) — попадание по телу ]]
local Ctl = require(script.Parent.Parent.Ctl)
local F = require(script.Parent.Core)
local S = require(script.Parent.Shapes)
local Swing = require(script.Parent.Swing)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, min, max, floor, random = math.pi, math.sin, math.min, math.max, math.floor, math.random
local rnd, out, NEON, FIELD, GLASS, SMOOTH = S.rnd, S.out, S.NEON, S.FIELD, S.GLASS, S.SMOOTH
local clamp = math.clamp
local METAL = Enum.Material.Metal
local EL = F.EL
local H = {}

local ICE = { mesh = { "Gem_04", "Gem_05", "Gem_01" }, c = { "d8f4ff", "9adcff", "f4fdff" }, mat = GLASS, w = 0.3, tr = 0.12 }
local STONE = { mesh = { "Rock_Spike_03", "Rock_Spike_01" }, c = { "8d7f6a", "75695a" } }
local FLAMES = { mesh = "Candle_Flame_01", c = { "ffd65a", "ff8a24", "ff5414" }, mat = NEON, w = 0.42, rise = 0.1, hold = 0.16, sink = 0.26 } -- язычки пламени из земли
local RUBBLE = { "Rock_Small_01", "Rock_Small_02", "Rock_01" }
local ROCKS = { "8d806c", "a39680", "6b6152" }
local function up(p: Vector3, h: number): Vector3 return V(p.X, p.Y + h, p.Z) end
local function lay(p: Vector3, r: number, h: number?): CFrame return F.lay(p.X, p.Z, h or 0.2, r * 0.5) end
local function box(r: number, h: number?): Vector3 return V(r * 1.4, h or 0.4, r * 1.4) end
local function with(t, o) return setmetatable(o, { __index = t }) end
local function blood(): boolean return not Ctl.State or Ctl.State.setting("blood", true) ~= false end

---------------------------------------------------------------- взрывы стихий
local BOOM = {}
function BOOM.fire(p: Vector3, r: number, o)
	F.flash(up(p, r * 0.4 + 1), "ff8f38", r * 3.2, 3.4, 0.4)
	S.pop(up(p, r * 0.22), r * 0.4, "fff2b8", 0.14)
	S.puffs(up(p, r * 0.16), 18, { c1 = "fff0a0", cm = "ff7a18", c2 = "5a1004", s = r * 0.36, r = r * 0.7, up = r * 0.34, life = 0.44, mat = NEON })
	F.burst("core", up(p, 1), 8 + r * 0.4, { s = r * 0.5, v = r * 0.3, vol = box(r * 0.5) })
	F.burst("flame", up(p, 0.4), 12, { s = r * 0.42, vol = box(r), v = 1.5, c = "fff3a8>ff8a1a>c82a06" })
	F.burst("spark", up(p, 1), 18, { c = "fff2b0>ff7a18", v = r * 0.12, s = 1.1 })
	F.burst("ember", up(p, 0.6), 9, { vol = box(r * 0.8), c = "ffe08a>ff5a14", v = 1.4 })
	S.shock(p.X, p.Z, r, "ffb45a")
	F.burst("spot", lay(p, r), 1, { s = r * 2.5, c = "ff7418", life = 1.5 })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 2 })
	F.after(0.14, function() F.burst("smoke", up(p, r * 0.3), 6, { s = r * 0.62, vol = box(r * 0.7), v = 1.3 }) end)
end
function BOOM.cold(p: Vector3, r: number, o)
	F.flash(up(p, r * 0.3 + 1), "9ad8ff", r * 2.8, 2.6, 0.36)
	S.pop(up(p, 1.4), r * 0.3, "f0fcff", 0.13)
	S.crown(p.X, p.Z, r * 0.6, 6 + r * 0.45, r * 0.36, with(ICE, { hold = 0.45, lean = 0.7 }))
	S.chunks(up(p, 1), 5 + r * 0.3, { mesh = { "Gem_04", "Jewel_05" }, c = { "e8faff", "a4e6ff" }, mat = NEON, s = { r * 0.05, r * 0.12 }, v = { r * 1.1, r * 2.2 }, up = { 10, 22 }, life = 0.7 })
	F.burst("mist", up(p, 0.7), 8, { s = r * 0.62, v = r * 0.22 })
	F.burst("snow", up(p, 1.4), 18, { s = 1.7, v = r * 0.15 })
	S.shock(p.X, p.Z, r, "d4f4ff")
	F.burst("spot", lay(p, r), 1, { s = r * 2.5, c = "7ac8ff", life = 2 })
end
function BOOM.light(p: Vector3, r: number, o)
	F.flash(up(p, r * 0.3 + 1), "ffeaa0", r * 3.6, 4, 0.22)
	S.pop(up(p, 1), r * 0.22, "ffffff", 0.12)
	local n = S.many(5, 2)
	for i = 1, n do
		local f = F.fwd((i + rnd(-0.3, 0.3)) / n * 2 * pi) * r * rnd(0.65, 1)
		S.bolt(up(p, 1.2), F.at(p.X + f.X, p.Z + f.Z, rnd(0.2, 1.6)), { c = "ffe25a", w = 0.17 + r * 0.008, fork = 1, amp = r * 0.12, life = 0.22 })
	end
	F.burst("spark", up(p, 1), 18, { c = "ffffff>ffd83a", v = r * 0.13 })
	F.burst("flare", up(p, 1.4), 1, { s = r * 1.1, c = "fff6c8" })
	S.shock(p.X, p.Z, r, "fff3a8", { life = 0.24 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.4, c = "ffe25a" })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 1.2 })
end
function BOOM.void(p: Vector3, r: number, o)
	F.flash(up(p, r * 0.3 + 1), "a050ff", r * 2.8, 2.6, 0.36)
	local e = F.new(0.44)
	local core, shell = e:part("Ball", "0c0218", SMOOTH), e:part("Ball", "c884ff", FIELD)
	e:on(function(q)
		local k = r * 0.46 * (if q < 0.35 then out(q / 0.35) else 1 - ((q - 0.35) / 0.65) ^ 2)
		core.Size, core.CFrame = V(1, 1, 1) * max(0.05, k * 2), CF(up(p, r * 0.2))
		shell.Size, shell.CFrame, shell.Transparency = V(1, 1, 1) * max(0.05, k * 2.5), CF(up(p, r * 0.2)), q * 0.6
	end)
	local n = S.many(6, 3)
	for i = 1, n do -- жгуты выплёскиваются и опадают
		local f = F.fwd(i / n * 2 * pi + rnd(-0.3, 0.3)) * r * rnd(0.75, 1.05)
		local b = S.tendril(e, up(p, r * 0.2), up(p, r * 0.2), r * 0.6, "f0c8ff>9a40ff>3a0a80", r * 0.09, 0.05)
		local lift = r * rnd(0.4, 0.9)
		e:on(function(q)
			local k = out(min(1, q * 2.4))
			S.bend(b, up(p, r * 0.2), p + f * k, lift * k * (1 - q * 0.7))
			b.beam.Width0 = r * 0.09 * (1 - q)
		end)
	end
	F.burst("wisp", up(p, 1.4), 11, { s = r * 0.46, v = r * 0.28 })
	F.burst("dark", up(p, 1.4), 4, { s = r * 0.7, v = r * 0.2 })
	F.burst("spark", up(p, 1.4), 12, { c = "f6d8ff>8a2aff", v = r * 0.1 })
	S.shock(p.X, p.Z, r, "c07aff")
	F.burst("spot", lay(p, r), 1, { s = r * 2.5, c = "7a2af0", life = 1.4 })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 1.7, c = "12041e" })
end
function BOOM.phys(p: Vector3, r: number, o)
	F.burst("dust", up(p, 0.5), 9 + r * 0.4, { s = r * 0.42, v = r * 0.16, vol = box(r * 0.5) })
	F.burst("spark", up(p, 0.8), 7, { c = "fff6e0>ffc070", v = r * 0.09 })
	S.chunks(p, 5 + r * 0.35, { mesh = RUBBLE, c = ROCKS, s = { r * 0.05, r * 0.12 }, v = { r * 0.8, r * 1.8 }, up = { 12, 26 }, r = r * 0.4 })
	S.shock(p.X, p.Z, r, "fff0d4")
end
function BOOM.holy(p: Vector3, r: number, o)
	F.flash(up(p, 4), "ffd668", r * 3.4, 3, 0.45)
	S.pillar(p, r * 0.26, { c = "ffcf50", hot = "fffbe8", h = 46, life = 0.5 })
	F.burst("rune", lay(p, r, 0.3), 1, { s = r * 2, c = "ffe08a>ffb63a" })
	F.burst("flare", up(p, 1.6), 1, { s = r * 1.5, c = "fff4c8" })
	F.burst("streak", up(p, 0.4), 12, { s = 1.7, vol = box(r * 1.1), c = "fffbe6>ffc84a", v = 1.4 })
	F.burst("mote", up(p, 1), 12, { s = 2, vol = box(r * 1.1, 2), c = "fff6c8>ffc23a" })
	S.shock(p.X, p.Z, r, "ffe69a")
	F.burst("spot", lay(p, r), 1, { s = r * 2.6, c = "ffc650", life = 1.3 })
end
function BOOM.poison(p: Vector3, r: number, o)
	F.flash(up(p, 2), "8aea4a", r * 2.2, 1.4, 0.3)
	S.puffs(up(p, 0.4), 14, { c1 = "eaff8a", cm = "8ad82c", c2 = "1e5a10", s = r * 0.3, r = r * 0.75, up = r * 0.14, life = 0.48, mat = NEON })
	F.burst("drop", up(p, 0.8), 18, { s = 1.7, c = "c8ff6a>4aa020", v = r * 0.11 })
	F.burst("wisp", up(p, 1), 9, { s = r * 0.5, v = r * 0.2, c = "a8f050>2a5a14" })
	S.shock(p.X, p.Z, r, "b8f060")
	F.burst("spot", lay(p, r), 1, { s = r * 2.4, c = "5ac020", life = 2.2 })
end
function BOOM.heal(p: Vector3, r: number, o)
	F.flash(up(p, 3), "9cf7a0", r * 2, 1.4, 0.5)
	S.shock(p.X, p.Z, r, "c8ffc0", { life = 0.5 })
	S.pluses(function() return p end, r * 0.7, 5, "9cf7a0")
	F.burst("mote", up(p, 1), 14, { s = 1.8, vol = box(r, 2), c = "f0ffe8>5ae080" })
	F.burst("spot", lay(p, r), 1, { s = r * 2.4, c = "5ae080", life = 1 })
end
--- Взрыв стихии (fire cold light void phys holy poison heal) в точке p на земле.
function H.boom(dt: string, p: Vector3, r: number, o)
	F.cry("boom", dt, up(p, 1));
	(BOOM[dt] or BOOM.phys)(p, r, o)
	if r > 6 then F.shake(0.05 + r * 0.012, 0.22, p, 60) end
end

---------------------------------------------------------------- удары по земле (blast)
local BLAST = {}
local NATIVE = { fireball = "fire", firearrow = "fire", icearrow = "cold", meteor = "fire", firetrap = "fire", bolt = "light" }
local function quake(p: Vector3, r: number, o) -- каменный удар
	S.cracks(p.X, p.Z, r, 5 + r * 0.25, { glow = o.glow })
	S.crown(p.X, p.Z, r * 0.72, 6 + r * 0.5, r * 0.26, with(STONE, { hold = 0.4, lean = 0.75 }))
	BOOM.phys(p, r)
	F.burst("dust", up(p, 0.4), 12, { s = r * 0.55, v = r * 0.2, spread = 88 })
	F.flash(up(p, 3), o.c or "ffdca0", r * 2, 1.6, 0.25)
	F.shake(0.12 + r * 0.02, 0.35, p, 70)
end
function BLAST.slam(p, r)
	F.snd("boom_earth", up(p, 1))
	quake(p, r, { glow = "ffb060" })
end
function BLAST.aftershock(p, r)
	F.snd("boom_earth", up(p, 1), { vol = 0.6 })
	S.cracks(p.X, p.Z, r * 0.9, 5, { glow = "ff9a40", life = 1 })
	S.shock(p.X, p.Z, r, "ffcf90", { h = 0.6 })
	S.chunks(p, 6, { mesh = RUBBLE, c = ROCKS, s = { 0.4, 1 }, v = { 5, 14 }, up = { 14, 26 }, r = r * 0.7 })
	F.burst("dust", up(p, 0.4), 9, { s = r * 0.45, v = r * 0.17, vol = box(r) })
	F.shake(0.15, 0.25, p, 60)
end
function BLAST.cataclysm(p, r)
	local n = floor(6 + r * 0.7)
	F.snd("boom_earth", up(p, 1))
	S.crown(p.X, p.Z, r * 0.85, n, 4 + r * 0.16, { mesh = { "Rock_Spike_03", "Rock_Spike_01" }, c = { "4a3a32", "5c483a" }, hold = 0.5, lean = 0.5, rise = 0.1 })
	S.cracks(p.X, p.Z, r * 0.95, 9, { glow = "ff6a1a", w = 1.3, life = 2 })
	for i = 1, S.many(8, 4) do -- пламя рвётся по краю
		local f = F.fwd(i / 8 * 2 * pi + rnd(-0.3, 0.3))
		local q = F.at(p.X + f.X * r * 0.8, p.Z + f.Z * r * 0.8, 0.4)
		F.burst("flame", q, 4, { s = 5.5, v = 2.2, c = "fff0a0>ff7a14>a81c04" })
		if i % 2 == 0 then F.burst("ember", q, 3, { c = "ffe08a>ff5a14", v = 1.6 }) end
	end
	S.chunks(p, 10, { mesh = RUBBLE, c = { "4a3a32", "6a5444", "2e2420" }, s = { 0.7, 1.9 }, v = { 10, r * 1.6 }, up = { 18, 36 }, r = r * 0.7 })
	F.burst("dust", up(p, 0.5), 12, { s = 7, v = r * 0.16, c = "b89a80" })
	S.shock(p.X, p.Z, r, "ffc070", { w = 1.1, h = 1, life = 0.4 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.6, c = "ff6a18", life = 1.6 })
	F.flash(up(p, 5), "ff9040", r * 2.6, 3.4, 0.45)
	F.shake(0.55, 0.45, p, 80)
end
function BLAST.fireball(p, r) H.boom("fire", p, r) end
BLAST.firearrow, BLAST.fire = BLAST.fireball, BLAST.fireball
function BLAST.icearrow(p, r) H.boom("cold", p, r) end
BLAST.ice = BLAST.icearrow
function BLAST.bolt(p, r, dt) H.boom(dt, p, r) end
function BLAST.void(p, r) H.boom("void", p, r) end
function BLAST.firetrap(p, r)
	F.snd("trap_fire", up(p, 1))
	H.boom("fire", p, r)
	F.burst("streak", up(p, 0.5), 16, { s = 2.6, v = 2, vol = box(r * 0.5), c = "fff3a8>ff6a14", spread = 12 })
	F.burst("flame", up(p, 1), 14, { s = 6, v = 4, c = "fff3a8>ff8a1a>c82a06", vol = box(r * 0.4) })
end
function BLAST.spiketrap(p, r)
	F.snd("trap_spikes", up(p, 1))
	local list = {}
	for i = 1, S.many(16, 8) do
		local f, k = F.fwd(i * 2.4), math.sqrt(i / 16) * r * 0.92
		list[i] = { p.X + f.X * k, p.Z + f.Z * k, rnd(2.6, 4.4), rnd(0, 0.04), V(f.X * 0.2, 1, f.Z * 0.2) }
	end
	S.spikes(list, { mesh = "Bone_Spike_01", c = { "d4d8e0", "a8aeba" }, mat = METAL, rise = 0.06, hold = 0.45, w = 0.17 })
	F.burst("spark", up(p, 1), 14, { c = "ffffff>ffd890", v = 0.9 })
	F.burst("dust", up(p, 0.4), 8, { s = 3, v = 1.1, vol = box(r) })
	S.shock(p.X, p.Z, r, "ffe6c8")
	F.shake(0.16, 0.2, p, 50)
end
function BLAST.rain(p, r) -- сами стрелы рисует rain: здесь только пыль попаданий
	for _ = 1, S.many(3, 1) do
		local f = F.fwd(rnd(0, 6.3)) * r * math.sqrt(random())
		F.burst("dust", F.at(p.X + f.X, p.Z + f.Z, 0.4), 2, { s = 2.2, v = 0.6 })
	end
	F.snd("hit_wood", up(p, 1), { vol = 0.5 })
end
function BLAST.meteor(p, r)
	F.snd("boom_fire", up(p, 1))
	BOOM.fire(p, r)
	S.cracks(p.X, p.Z, r * 0.95, 8, { glow = "ff6a1a", w = 1.1, life = 2.2 })
	S.chunks(up(p, 0.5), 9, { mesh = RUBBLE, c = { "3a2a22", "5a4032", "241a16" }, s = { 0.6, 1.7 }, v = { 10, 24 }, up = { 18, 36 } })
	F.burst("streak", up(p, 1), 14, { s = 3, v = 2.4, c = "fff3a8>ff6a14", spread = 42 })
	F.shake(0.22 + r * 0.018, 0.4, p, 90)
end
local function skybolt(p: Vector3, r: number, c, hot) -- молния с неба
	local top = p + V(rnd(-7, 7), 58, rnd(-7, 7))
	S.bolt(top, p, { c = c, hot = hot, w = 0.55 + r * 0.03, fork = 4, amp = 3.2, step = 4.5, life = 0.3 })
	S.bolt(top + V(3, 0, 1), up(p, 0.5), { c = c, hot = c, w = 0.24, fork = 1, amp = 4.6, step = 4.5, life = 0.22 })
end
function BLAST.thunder(p, r)
	F.snd("thunder", up(p, 2))
	skybolt(p, r, "ffe25a")
	BOOM.light(p, r)
	S.cracks(p.X, p.Z, r * 0.7, 5, { glow = "fff3a0", life = 0.9 })
	F.shake(0.2 + r * 0.01, 0.25, p, 80)
end
function BLAST.sunlance(p, r)
	F.snd("boom_holy", up(p, 1))
	BOOM.holy(p, r)
	F.shake(0.14, 0.25, p, 60)
end
function BLAST.sunfall(p, r)
	BLAST.sunlance(p, r)
	F.burst("flame", up(p, 0.4), 10, { s = r * 0.42, vol = box(r), v = 1.5, c = "fffbe0>ffc03a>e06a10" })
end
function BLAST.summon(p, r, dt)
	local c = if dt == "cold" then EL.cold else EL.holy
	F.snd("cast_" .. (if dt == "cold" then "cold" else "wind"), up(p, 1))
	F.burst("rune", lay(p, r, 0.3), 1, { s = r * 2.6, c = c.hot .. ">" .. c.a, life = 1.2 })
	S.helix(function() return p end, c.hot .. ">" .. c.a, { r = r * 0.7, h = r * 1.6, life = 0.6 })
	F.burst("streak", up(p, 0.3), 12, { s = 1.6, vol = box(r * 0.8), c = c.hot .. ">" .. c.b })
	F.burst("mote", up(p, 1.5), 10, { s = 1.7, vol = box(r * 0.8, 3), c = c.hot .. ">" .. c.a })
	S.shock(p.X, p.Z, r * 1.2, c.a, { life = 0.4 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.8, c = c.b, life = 1 })
	F.flash(up(p, 2.5), c.a, 18, 1.8, 0.4)
end
function BLAST.raise(p, r, dt) -- мёртвые встают: земля, кости, призрачный свет
	F.snd("cast_shadow", up(p, 1))
	S.cracks(p.X, p.Z, r * 1.1, 6, { glow = "7af0c0", life = 1.4 })
	S.chunks(p, 8, { mesh = { "Bone_Spike_04", "Rock_Small_01" }, c = { "e8e0c8", "6a5c48", "d8ccb0" }, s = { 0.4, 1 }, v = { 4, 11 }, up = { 14, 26 }, r = r * 0.6 })
	F.burst("dust", up(p, 0.4), 8, { s = r * 0.7, v = 0.7, c = "8a7a62" })
	F.burst("wisp", up(p, 0.8), 10, { s = r * 0.7, c = "b8ffe0>1a6a5a", acc = V(0, 7, 0) })
	F.burst("rune", lay(p, r, 0.3), 1, { s = r * 2.4, c = "b8ffe0>3ac0a0", life = 1.3 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.8, c = "3ac0a0", life = 1.2 })
	F.flash(up(p, 2), "7af0c0", 16, 1.6, 0.45)
end
function BLAST.hit(p, r, dt)
	if dt ~= "phys" then
		H.boom(dt, p, r)
		return
	end
	F.snd("boom_earth", up(p, 1), { vol = 0.8 })
	if r > 9 then quake(p, r, {}) else
		BOOM.phys(p, r)
		S.cracks(p.X, p.Z, r * 0.8, 4, { life = 1.1 })
		F.shake(0.05 + r * 0.012, 0.2, p, 45)
	end
end
function BLAST.rock(p, r)
	F.snd("boom_earth", up(p, 1))
	quake(p, r, { c = "e8d8b8" })
	S.chunks(up(p, 1), 6, { mesh = { "Rock_01", "Rock_03" }, c = ROCKS, s = { r * 0.1, r * 0.2 }, v = { r * 0.8, r * 1.8 }, up = { 14, 28 } })
end
function BLAST.splash(p, r)
	F.snd("hit_slime", up(p, 1), { pitch = 0.7 })
	S.puffs(up(p, 0.3), 18, { c1 = "ffffff", cm = "9adcf4", c2 = "2f7aa8", s = r * 0.17, r = r * 0.78, up = r * 0.34, life = 0.55, tr = 0.2 })
	F.burst("drop", up(p, 0.6), 26, { s = 2, c = "f0fcff>7ac8e0", v = 0.7 + r * 0.07, acc = V(0, -62, 0) })
	F.burst("mist", up(p, 0.6), 9, { s = r * 0.5, v = r * 0.2, c = "d8f4ff" })
	S.shock(p.X, p.Z, r, "d8f8ff")
	F.after(0.12, function() S.shock(p.X, p.Z, r * 0.8, "8ad0e8", { life = 0.5 }) end)
	F.shake(0.1 + r * 0.01, 0.25, p, 60)
end
function BLAST.bomb(p, r)
	H.boom("fire", p, r)
	F.burst("smoke", up(p, 1), 9, { s = r * 0.8, v = 1.8, vol = box(r * 0.5) })
	S.chunks(up(p, 1), 7, { mesh = { "Jewel_04", "Rock_Small_02" }, c = { "5a4632", "3a3a42" }, s = { 0.4, 1 }, v = { 14, 30 }, up = { 14, 32 } })
	F.shake(0.2, 0.3, p, 70)
end
function BLAST.root(p, r)
	F.snd("boom_earth", up(p, 1), { vol = 0.8 })
	local list = {}
	for i = 1, S.many(7, 4) do
		local f, k = F.fwd(i * 2.4 + rnd(-0.3, 0.3)), if i == 1 then 0 else r * rnd(0.35, 0.8)
		list[i] = { p.X + f.X * k, p.Z + f.Z * k, r * rnd(0.5, 0.95), rnd(0, 0.08), V(-f.X * 0.5, 1, -f.Z * 0.5) }
	end
	S.spikes(list, { mesh = { "Vine_Spikes_01", "Vine_Spikes_02", "Vine_Spikes_03" }, hold = 0.55, rise = 0.14 })
	F.burst("dust", up(p, 0.4), 9, { s = r * 0.5, v = 1, c = "8a7a50" })
	F.burst("wisp", up(p, 1), 6, { s = r * 0.4, c = "a8e070>2a4a14" })
	S.chunks(p, 6, { mesh = RUBBLE, c = { "5a4a30", "3e5a28" }, s = { 0.4, 1 }, v = { 6, 14 }, up = { 12, 22 }, r = r * 0.5 })
	S.shock(p.X, p.Z, r, "c8f090")
end
function BLAST.hands(p, r) -- из тьмы смыкаются когти
	F.snd("boom_shadow", up(p, 1))
	S.crown(p.X, p.Z, r * 0.75, 7, r * 0.75, { mesh = "Bone_Spike_04", c = { "1c0c2e", "2a1244" }, hold = 0.35, lean = -0.75, rise = 0.12, w = 0.2 })
	S.crown(p.X, p.Z, r * 0.45, 4, r * 0.55, { mesh = "Bone_Spike_04", c = { "7a3ae0" }, mat = NEON, hold = 0.3, lean = -0.6, rise = 0.12, w = 0.12 })
	F.burst("wisp", up(p, 0.8), 11, { s = r * 0.55, v = 1.3, acc = V(0, 6, 0) })
	F.burst("dark", up(p, 1), 5, { s = r * 0.9 })
	S.shock(p.X, p.Z, r, "a860ff", { life = 0.4 })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 2.2, c = "0a0214", life = 0.8 })
	F.flash(up(p, 2), "8a40ff", r * 2, 1.8, 0.35)
end
function BLAST.spit(p, r, dt) H.boom(if dt == "fire" or dt == "cold" then dt else "poison", p, r) end
BLAST.acid = BLAST.spit
function BLAST.burrow(p, r)
	F.snd("boom_earth", up(p, 1))
	S.crown(p.X, p.Z, r * 0.55, 6 + r * 0.4, r * 0.3, { mesh = { "Rock_01", "Rock_03", "Rock_Small_01" }, c = { "7a6448", "93795a", "5e4c38" }, hold = 0.6, lean = 0.9 })
	S.chunks(p, 10, { mesh = RUBBLE, c = { "7a6448", "93795a", "5e4c38" }, s = { 0.5, 1.5 }, v = { 6, 18 }, up = { 20, 38 }, r = r * 0.4 })
	F.burst("dust", up(p, 0.5), 14, { s = r * 0.6, v = 1.2, c = "c0a078" })
	F.burst("streak", up(p, 0.3), 8, { s = 3, v = 1.6, c = "d8b88a>7a6448", spread = 24 })
	S.shock(p.X, p.Z, r, "f0d8a8")
	F.shake(0.1 + r * 0.02, 0.3, p, 70)
end
function BLAST.shadowstep(p, r, dt)
	F.snd("boom_shadow", up(p, 1), { vol = 0.7 })
	Swing.cut(p, r * 0.7, "a860ff", 4)
	F.burst("wisp", up(p, 1.6), 11, { s = r * 0.5, v = r * 0.2 })
	F.burst("dark", up(p, 1.6), 5, { s = r * 0.6, v = r * 0.2 })
	S.shock(p.X, p.Z, r, "b070ff", { life = 0.26 })
end
function BLAST.spawn(p, r, dt) -- кто-то возник: вихрь и дымка
	local c = EL[dt] or EL.void
	F.burst("wisp", up(p, 1.6), 9, { s = r * 0.6, c = c.a .. ">" .. c.d, v = r * 0.12 })
	F.burst("ring", lay(p, r, 0.3), 2, { s = r * 3.6, c = c.a })
	F.burst("spark", up(p, 1.4), 8, { c = c.hot .. ">" .. c.b, v = 0.7 })
	S.shock(p.X, p.Z, r, c.a, { life = 0.4 })
	F.flash(up(p, 2), c.a, r * 3, 1.4, 0.3)
end
BLAST.boom = function(p, r, dt) H.boom(if dt == "phys" then "fire" else dt, p, r) end
H.BLAST = BLAST
function H.blast(fx: string, x: number, z: number, r: number, dt: string?, yaw, id)
	dt = dt or NATIVE[fx] or "phys"
	local p, f, own = F.at(x, z), BLAST[fx], NATIVE[fx]
	if not f or own and own ~= dt and BOOM[dt] and dt ~= "phys" then H.boom(if BOOM[fx] then fx else dt, p, r) else f(p, r, dt, yaw, id) end
end

---------------------------------------------------------------- кольца от героя и монстров (nova)
local NOVA = {}
function NOVA.frostnova(p, r)
	F.snd("boom_cold", up(p, 1))
	F.flash(up(p, 3), "9ad8ff", r * 2.4, 3, 0.4)
	S.dome(up(p, 0.5), r * 0.9, { c = "bfeaff", life = 0.3 })
	-- лёд встаёт тремя волнами
	for i, k in { 0.42, 0.7, 0.96 } do S.crown(p.X, p.Z, r * k, 6 + i * 4, 1.6 + i * 0.95, with(ICE, { delay = i * 0.05, hold = 0.5 - i * 0.05, lean = 0.55 + i * 0.1 })) end
	F.burst("mist", up(p, 0.8), 14, { s = 6.5, v = r * 0.26, spread = 88 })
	F.burst("snow", up(p, 1.5), 26, { s = 2, v = r * 0.17 })
	S.shock(p.X, p.Z, r, "eafaff", { w = 0.9, h = 0.5 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.4, c = "8ad4ff", life = 2.4 })
	F.shake(0.14, 0.25, p, 50)
end
function NOVA.firenova(p, r)
	F.snd("boom_fire", up(p, 1))
	F.flash(up(p, 3), "ff8a34", r * 2.6, 3.4, 0.45)
	local e = F.new(0.5)
	local n = S.many(20, 10)
	local t = {}
	for i = 1, n do t[i] = { e:mesh("Candle_Flame_01", if i % 3 == 0 then "fff0a0" elseif i % 3 == 1 then "ff9a2a" else "ff5a14"), F.fwd(i / n * 2 * pi), rnd(0.75, 1.3), 0 } end
	e:on(function(q, dt)
		-- стена огня бежит наружу и опадает
		local k, h = r * (0.12 + 0.88 * out(q)), 4.6 * min(1, q * 7) * (1 - q) ^ 0.6
		for i, f in t do
			local x = p + f[2] * k
			local y = h * f[3] * (0.85 + 0.15 * sin(e.t * 40 + i))
			f[1].Size = V(1.9 * (1 - q * 0.4), max(0.05, y), 1.9 * (1 - q * 0.4))
			f[1].CFrame = CF(V(x.X, p.Y + y * 0.45, x.Z)) * A(0, i + e.t * 9, 0)
		end
	end)
	for i = 1, S.many(10, 5) do
		local f = F.fwd(i / 10 * 2 * pi)
		F.burst("flame", up(p, 0.6) + f * r * 0.3, 4, { s = 4.6, v = r * 0.42, dir = f + V(0, 0.12, 0), spread = 16, c = "fff3a8>ff8a1a>b82006", acc = V(0, 10, 0) })
	end
	F.burst("ember", up(p, 0.8), 18, { vol = box(r * 1.1), c = "ffe08a>ff5a14", v = 1.5 })
	S.shock(p.X, p.Z, r, "ffd070", { w = 0.9, h = 0.5 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.5, c = "ff6a18", life = 1.7 })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 2 })
	F.shake(0.18, 0.28, p, 55)
end
function NOVA.cuts(p, r, dt, i)
	F.snd("swing_sword", up(p, 2), { pitch = 1.25, vol = 0.7 })
	Swing.cut(p, r * 0.8, "c4a8ff", 3)
	if (i or 1) % 3 == 1 then
		F.burst("ring", lay(p, r, 0.4), 1, { s = r * 3.4, c = "d8c4ff" })
		S.shock(p.X, p.Z, r, "d8c8ff", { w = 0.3, life = 0.26, from = 0.6 })
	end
	F.burst("flare", up(p, rnd(1.5, 4)) + F.fwd(rnd(0, 6.3)) * r * 0.5 * random(), 1, { s = 4.5, c = "f4ecff" })
end
function NOVA.curse(p, r) -- тёмные руны опускаются и сжимаются
	F.snd("cast_shadow", up(p, 1))
	local e = F.new(0.75, 0.1, 0.3)
	local base = lay(p, r, 0.3)
	local a, b = S.hoop(e, base, 22, "c050e0"), S.hoop(e, base, 16, "7a1ac0")
	e:on(function(q)
		local k = 1 - 0.55 * out(q)
		a.set(r * k, 0.4, 0.2, 1 - e.a, base * CF(0, 5.5 * (1 - out(min(1, q * 1.6))), 0) * A(0, q * 2, 0))
		b.set(r * k * 0.62, 0.28, 0.2, 1 - e.a, base * CF(0, 8 * (1 - out(min(1, q * 1.4))), 0) * A(0, -q * 3, 0))
	end)
	F.burst("rune", lay(p, r, 0.35), 1, { s = r * 2.1, c = "f0a0ff>8a20d0" })
	F.burst("wisp", up(p, 4), 14, { s = 3.6, vol = V(r * 1.3, 2, r * 1.3), v = 0.6, c = "e080ff>3a0a50", acc = V(0, -9, 0) })
	F.burst("scorch", lay(p, r, 0.12), 1, { s = r * 2.2, c = "16041e", life = 0.7 })
	F.flash(up(p, 3), "a030d0", r * 2, 1.7, 0.5)
end
function NOVA.drain(p, r) -- красно-зелёные нити стекаются к герою
	F.snd("cast_blood", up(p, 1))
	local e = F.new(0.55)
	local n = S.many(9, 4)
	for i = 1, n do
		local f = F.fwd(i / n * 2 * pi + rnd(-0.2, 0.2)) * r * rnd(0.8, 1.05)
		local a = F.at(p.X + f.X, p.Z + f.Z, 1)
		local b = S.tendril(e, a, up(p, 2.8), 3, "7a1030>e04060>a8ff9a", 0.15, 0.6)
		local d, lift = rnd(0, 0.2), rnd(1.5, 4)
		e:on(function(q)
			local k = math.clamp((q - d) / 0.7, 0, 1)
			S.bend(b, a:Lerp(up(p, 2.8), k * k), up(p, 2.8), lift * (1 - k))
			b.beam.Width1 = 0.75 * sin(min(1, q * 1.2) * pi) + 0.02
		end)
	end
	F.burst("suck", CF(up(p, 2.6)), 26, { vol = V(1, 0.5, 1) * r * 1.7, v = r * 1.8, s = 1.5, c = "ff6a80>90ff90" })
	S.shock(p.X, p.Z, r, "e05070", { life = 0.3 })
	F.after(0.34, function()
		F.burst("mote", up(p, 2), 10, { s = 1.7, vol = V(3, 3, 3), c = "e8ffd8>5ae080" })
		F.flash(up(p, 3), "90ff90", 16, 1.6, 0.35)
	end)
end
function NOVA.heal(p, r)
	F.snd("cast_holy", up(p, 1))
	BOOM.heal(p, r)
	local e = F.new(0.9, 0.12, 0.5)
	local rays = S.rays(e, p.X, p.Z, r * 0.55, 9, 9, "c8ffc0>5ae080", 1.6)
	e:on(function() for _, b in rays do b.beam.Width0, b.beam.Width1 = b.w * e.a, b.w * 1.6 * e.a end end)
end
NOVA.mheal = NOVA.heal
function NOVA.divine(p, r) -- золотой купол и лучи
	F.snd("boom_holy", up(p, 1))
	F.flash(up(p, 5), "ffd668", r * 1.8, 3, 0.6)
	S.dome(up(p, 0.5), r * 0.95, { c = "ffe08a", life = 0.6, from = 0.1 })
	S.shock(p.X, p.Z, r, "fff0b0", { w = 1, h = 0.5, life = 0.5 })
	F.burst("rune", lay(p, r, 0.35), 1, { s = r * 1.3, c = "fff3c0>ffb63a", life = 1.4 })
	local e = F.new(1, 0.12, 0.6)
	local rays = S.rays(e, p.X, p.Z, r * 0.5, 12, 15, "fff6d0>ffc23a", 2.2)
	e:on(function() for _, b in rays do b.beam.Width0, b.beam.Width1 = b.w * e.a, b.w * 1.6 * e.a end end)
	F.burst("mote", up(p, 1), 26, { s = 2, vol = box(r * 0.9, 3), c = "fff6c8>ffc23a", v = 1.6 })
	F.burst("spot", lay(p, r), 1, { s = r * 2.2, c = "ffc650", life = 1.6 })
end
function NOVA.drum(p, r)
	F.snd("boom_earth", up(p, 1), { pitch = 0.75 })
	for i = 0, 2 do F.after(i * 0.11, function() S.shock(p.X, p.Z, r * (1 - i * 0.16), if i == 1 then "ffb060" else "ff6a3a", { w = 0.8 - i * 0.15, life = 0.45 }) end) end
	F.burst("ember", up(p, 1), 12, { vol = box(r * 0.5), c = "ffd890>ff5a20", v = 1.4 })
	F.burst("dust", up(p, 0.4), 8, { s = 4, v = 1.6 })
end
-- стихии: кольцо, которое бежит наружу со своим характером
function NOVA.fire(p, r) NOVA.firenova(p, r) end
function NOVA.cold(p, r) NOVA.frostnova(p, r) end
function NOVA.light(p, r)
	BOOM.light(p, r)
	local e = F.new(0.3)
	local h = S.hoop(e, lay(p, r, 1.4), 18, "fff3a8")
	e:on(function(q) h.set(r * (0.2 + 0.8 * out(q)), 0.22, 0.22 + rnd(0, 0.5), q * 0.8) end)
	F.cry("boom", "light", up(p, 1))
end
function NOVA.void(p, r)
	F.cry("boom", "void", up(p, 1))
	BOOM.void(p, r * 0.8)
	S.shock(p.X, p.Z, r, "e0b0ff", { w = 1, h = 0.8, life = 0.45 })
	F.burst("wisp", up(p, 1), 12, { s = 4, v = r * 0.3, spread = 90 })
end
function NOVA.phys(p, r)
	F.cry("boom", "phys", up(p, 1))
	S.shock(p.X, p.Z, r, "ffffff", { w = 0.8, h = 0.5 })
	BOOM.phys(p, r * 0.8)
end
H.NOVA = NOVA
function H.nova(fx: string, x: number, z: number, r: number, dt: string?, i)
	local f = NOVA[fx] or NOVA[dt or "phys"] or NOVA.phys
	f(F.at(x, z), r, dt, i)
end

---------------------------------------------------------------- линии, конусы, кольца монстров
--- Пройти по линии: fn(доля, точка на земле, номер) в свой момент; за sec секунд.
local function along(x: number, z: number, yaw: number, len: number, n: number, sec: number, fn)
	local f = F.fwd(yaw)
	for i = 1, n do
		local q = (i - 0.5) / n
		F.after(q * sec, function() fn(q, F.at(x + f.X * len * q, z + f.Z * len * q), i) end)
	end
	return f
end
local LINE = {}
local function row(x, z, yaw, len, w, n, sec, h, o) -- ряды шипов вдоль линии: нарастают к концу
	local f, list = F.fwd(yaw), {}
	local s = V(-f.Z, 0, f.X)
	for i = 1, S.many(n, 6) do
		local q = (i - 0.4) / n
		local a = V(x, 0, z) + f * len * min(1, q) + s * w * rnd(-0.3, 0.3)
		list[i] = { a.X, a.Z, h * (0.65 + 0.6 * q) * rnd(0.8, 1.2), q * sec, V(f.X * 0.35 + s.X * rnd(-0.4, 0.4), 1, f.Z * 0.35 + s.Z * rnd(-0.4, 0.4)) }
	end
	return S.spikes(list, o)
end
function LINE.crack(x, z, yaw, len, w)
	F.snd("boom_earth", F.at(x, z, 1))
	S.cracks(x, z, len, 3, { yaw = yaw, cone = 0.06, w = w * 0.16, glow = "ffa040", life = 1.8 })
	row(x, z, yaw, len, w, 16, 0.24, w * 0.42, with(STONE, { hold = 0.45 }))
	along(x, z, yaw, len, S.many(6, 3), 0.24, function(q, p)
		F.burst("dust", up(p, 0.5), 5, { s = w * 0.42, v = 0.9 })
		S.chunks(p, 3, { mesh = RUBBLE, c = ROCKS, s = { 0.4, 1.1 }, v = { 5, 12 }, up = { 14, 26 }, r = w * 0.3, life = 0.9 })
		F.shake(0.12, 0.15, p, 40)
	end)
end
LINE.rock = LINE.crack
function LINE.shards(x, z, yaw, len, w)
	F.snd("boom_void", F.at(x, z, 1))
	row(x, z, yaw, len, w, 14, 0.2, w * 0.62, { mesh = { "Gem_04", "Gem_05", "Gem_Spike_02" }, c = { "c884ff", "8a3aff", "f0d0ff" }, mat = NEON, hold = 0.5, w = 0.3 })
	along(x, z, yaw, len, S.many(6, 3), 0.2, function(q, p)
		F.burst("wisp", up(p, 1), 4, { s = w * 0.4 })
		F.burst("spark", up(p, 1), 4, { c = "f6d8ff>8a2aff", v = 0.7 })
		if q < 0.2 or q > 0.8 then F.flash(up(p, 2), "a050ff", 18, 1.8, 0.35) end
		F.burst("spot", lay(p, w), 1, { s = w * 1.7, c = "7a2af0", life = 1.3 })
	end)
end
function LINE.ice(x, z, yaw, len, w)
	F.snd("boom_cold", F.at(x, z, 1))
	row(x, z, yaw, len, w, 9 + len * 0.18, 0.22, 2.4 + w * 0.32, with(ICE, { hold = 0.5 }))
	along(x, z, yaw, len, S.many(6, 3), 0.22, function(q, p)
		F.burst("mist", up(p, 0.6), 3, { s = w * 0.55 })
		F.burst("snow", up(p, 1.2), 5, { s = 1.7 })
		F.burst("spot", lay(p, w), 1, { s = w * 2, c = "7ac8ff", life = 1.8 })
	end)
end
local function ray(x, z, yaw, len, w, hot, c, dark) -- луч по земле: вспыхивает по всей длине и сужается
	local e = F.new(0.42, 0, 0.3)
	local f = F.fwd(yaw)
	local a, b = F.at(x, z, 1.8), F.at(x + f.X * len, z + f.Z * len, 1.8)
	local core, shell = e:part("Block", hot, if dark then SMOOTH else NEON), e:part("Block", c, NEON, 0.5)
	local halo = e:beam(c, w * 2, w * 2, { tex = "implode", tr = { 0.1, 0.1 }, bright = 1.6 })
	halo.a0.CFrame, halo.a1.CFrame = CF(a:Lerp(b, -0.1)), CF(a:Lerp(b, 1.1))
	e:on(function(q)
		local k = (if q < 0.15 then q / 0.15 else 1 - ((q - 0.15) / 0.85) ^ 1.5)
		local mid = CFrame.lookAt((a + b) / 2, b)
		-- у тёмного луча чёрная сердцевина лежит поверх сияния, у светлого — просвечивает изнутри
		core.Size, core.CFrame, core.Transparency = if dark then V(w * 0.5 * k + 0.05, 2.8 * k + 0.05, len) else V(w * 0.45 * k + 0.05, 1.6 * k + 0.05, len), mid, 0
		shell.Size, shell.CFrame, shell.Transparency = V(w * (if dark then 0.82 else 1) * k + 0.05, 2.4 * k + 0.05, len), mid, (if dark then 0.15 else 0.5) + q * 0.4
		halo.beam.Width0, halo.beam.Width1 = w * 2.4 * k, w * 2.4 * k
	end)
	return e
end
function LINE.sun(x, z, yaw, len, w)
	F.snd("boom_holy", F.at(x, z, 1))
	ray(x, z, yaw, len, w, "fffbe6", "ffc23a")
	along(x, z, yaw, len, S.many(7, 3), 0.06, function(q, p)
		F.burst("flame", up(p, 0.3), 3, { s = w * 0.55, c = "fffbe0>ffc03a>e06a10" })
		F.burst("mote", up(p, 0.6), 3, { s = 1.7, c = "fff6c8>ffc23a" })
		if q > 0.4 and q < 0.6 then F.flash(up(p, 3), "ffd668", 30, 2.6, 0.35) end
	end)
end
function LINE.void(x, z, yaw, len, w)
	F.snd("boom_void", F.at(x, z, 1))
	ray(x, z, yaw, len, w, "10021e", "b060ff", true)
	local f = F.fwd(yaw)
	for i = -1, 1, 2 do -- по краям бегут жгуты
		local s = V(-f.Z, 0, f.X) * w * 0.4 * i
		S.bolt(F.at(x + s.X, z + s.Z, 2.4), F.at(x + f.X * len + s.X, z + f.Z * len + s.Z, 2.4), { c = "b46aff", hot = "f6e0ff", w = 0.26, amp = w * 0.5, step = 3.6, fork = 2, life = 0.4 })
	end
	along(x, z, yaw, len, S.many(9, 4), 0.08, function(q, p)
		F.burst("wisp", CFrame.lookAt(up(p, 1), up(p, 1) + f), 5, { s = w * 0.6, v = 1.6, vol = V(w * 0.9, 0.5, len / 9), acc = V(0, 6, 0) })
		F.burst("streak", CFrame.lookAt(up(p, 0.4), up(p, 0.4) + f), 2, { s = 1.3, vol = V(w, 0.2, len / 9), c = "f0d8ff>8a2aff" })
		if q > 0.4 and q < 0.6 then F.flash(up(p, 3), "a050ff", 30, 2.4, 0.35) end
	end)
end
function LINE.fire(x, z, yaw, len, w)
	F.snd("boom_fire", F.at(x, z, 1))
	local n, f = S.many(9, 4), F.fwd(yaw)
	row(x, z, yaw, len, w * 0.8, len * 0.5, 0.2, 3.4, FLAMES)
	along(x, z, yaw, len, n, 0.2, function(q, p)
		local at, vol = CFrame.lookAt(up(p, 0.5), up(p, 0.5) + f), V(w * 0.8, 0.4, len / n * 1.1)
		F.burst("flame", at, 9, { s = w * 0.62, v = 2, vol = vol, c = "fff3a8>ff8a1a>c82a06" })
		F.burst("core", at, 3, { s = w * 0.55, vol = vol })
		F.burst("ember", at, 4, { vol = vol, c = "ffe08a>ff5a14", v = 1.4 })
		F.burst("scorch", lay(p, w, 0.12), 1, { s = w * 1.9 })
		F.burst("spot", lay(p, w), 1, { s = w * 2, c = "ff6a14", life = 1.3 })
		if q > 0.4 and q < 0.6 then F.flash(up(p, 3), "ff8a34", 30, 2.6, 0.4) end
	end)
end
function LINE.light(x, z, yaw, len, w)
	F.snd("boom_light", F.at(x, z, 1))
	local f = F.fwd(yaw)
	for i = 1, 3 do S.bolt(F.at(x, z, 1.6), F.at(x + f.X * len, z + f.Z * len, 1.6), { c = "ffe25a", w = 0.3 - i * 0.05, amp = w * 0.3, fork = 2, step = 4, life = 0.3 }) end
	along(x, z, yaw, len, S.many(5, 3), 0.05, function(q, p) F.burst("spark", up(p, 1), 5, { c = "ffffff>ffd83a" }) end)
end
function LINE.hit(x, z, yaw, len, w) -- удар-полоса: волна пыли и камней
	F.snd("boom_earth", F.at(x, z, 1), { vol = 0.8 })
	S.cracks(x, z, len, 2, { yaw = yaw, cone = 0.05, w = w * 0.12, life = 1.2 })
	along(x, z, yaw, len, S.many(6, 3), 0.14, function(q, p)
		F.burst("dust", up(p, 0.5), 4, { s = w * 0.45, v = 0.9 })
		S.chunks(p, 2, { mesh = RUBBLE, c = ROCKS, s = { 0.3, 0.9 }, v = { 5, 12 }, up = { 10, 20 }, r = w * 0.35, life = 0.8 })
	end)
	F.shake(0.12, 0.2, F.at(x, z), 50)
end
function LINE.cart(x, z, yaw, len, w) -- вагонетка пролетает всю полосу
	local f = F.fwd(yaw)
	local T = 0.55
	local e = F.new(T + 0.1)
	local cart = e:mesh("Minecart_02")
	local size = cart.Size
	local k = w * 0.62 / max(0.1, min(size.X, size.Z))
	cart.Size = size * k
	local long = if size.X > size.Z then pi / 2 else 0
	F.snd("boom_earth", F.at(x + f.X * len / 2, z + f.Z * len / 2, 1), { pitch = 1.2 })
	local tick = 0
	e:on(function(_, dt)
		local q = min(1, e.t / T)
		local p = F.at(x + f.X * len * q, z + f.Z * len * q)
		cart.CFrame = CFrame.lookAt(up(p, size.Y * k * 0.5 + 0.2), up(p, size.Y * k * 0.5 + 0.2) + f) * A(rnd(-0.03, 0.03), long, rnd(-0.05, 0.05))
		tick += dt
		if tick > 0.035 then
			tick = 0
			F.burst("dust", up(p, 0.5) - f * 3, 2, { s = 3.4, v = 0.7 })
			F.burst("spark", up(p, 0.3), 4, { c = "fff3c0>ff9a3a", dir = V(-f.X, 0.6, -f.Z), spread = 34 })
		end
		if q >= 1 and not e.over then
			S.chunks(up(p, 1.5), 8, { mesh = { "Jewel_04", "Rock_Small_02" }, c = { "6a4c32", "50505a" }, s = { 0.5, 1.3 }, v = { 8, 18 }, up = { 12, 26 } })
			BOOM.phys(p, w * 0.7)
			F.shake(0.3, 0.3, p, 60)
			e:stop(0)
		end
	end)
end
H.LINE = LINE
function H.line(fx: string, x: number, z: number, yaw: number, len: number, w: number, dt: string?)
	local ALT = { cold = "ice", phys = "hit" }
	local f = LINE[fx] or LINE[ALT[dt] or dt or "hit"] or LINE.hit
	if fx == "hit" and dt and dt ~= "phys" then f = LINE[ALT[dt] or dt] or f end
	f(x, z, yaw, len, w, dt)
end

-- дыхание стихии: струя (вид, сколько, размер, цвета), крапинки (вид, цвета), след на земле (вид, цвет)
local BREATH = {
	fire = { "flame", 7, 3.4, "fff3a8>ff8a1a>b82006", "ember", "ffe08a>ff5a14", "scorch" },
	cold = { "mist", 5, 4, "f4fdff>9adcff", "snow", nil, "spot", "7ac8ff" },
	void = { "wisp", 6, 3.6, "e0a0ff>4a10a0", "spark", "f6d8ff>8a2aff", "spot", "7a2af0" },
	light = { "zap", 5, 3.4, "ffffff>ffe25a", "spark", "ffffff>ffd83a", "spot", "ffe25a" },
	phys = { "dust", 5, 3.4, "e0d0b0", "spark", "fff6e0>ffc070" },
	poison = { "wisp", 6, 3.6, "c8ff6a>3a7a1c", "drop", "d8ff8a>4aa020", "spot", "5ac020" },
}
local AS = { ice = "cold", hit = "phys", acid = "poison", spit = "poison", sun = "fire", thunder = "light" }
--- Конус: струя стихии вырывается из пасти и заполняет сектор до края.
function H.cone(fx: string, x: number, z: number, yaw: number, len: number, arc: number, dt: string?, id)
	local kind = AS[fx] or fx
	if kind == "phys" and dt then kind = dt end
	local b = BREATH[kind] or BREATH.phys
	local a = math.rad(arc)
	local p = F.at(x, z)
	local solid = b == BREATH.phys
	F.cry("boom", if solid then "phys" else kind, up(p, 2))
	if solid then
		Swing.slash({ x = x, z = z, yaw = yaw, reach = len, arc = a, c = "fff0d8", c2 = "c8a878", w = 1.3, y = 2, tilt = 0 })
	else
		local f = F.fwd(yaw)
		F.flash(F.at(x + f.X * len * 0.5, z + f.Z * len * 0.5, 3), EL[kind] and EL[kind].a or "ffffff", len * 1.3, 2.8, 0.45)
	end
	-- струя: несколько волн по веерным направлениям; самые быстрые частицы долетают до края
	local dirs = clamp(math.ceil(arc / 16), 3, 8)
	local reach, chip = F.reach(b[1], len * 0.95, 6), F.reach(b[5], len, 6)
	for wave = 0, if solid then 0 else 3 do
		F.after(wave * 0.055, function()
			for j = 1, dirs do
				local f = F.fwd(yaw + a * ((j - 0.5) / dirs - 0.5) + rnd(-0.05, 0.05))
				local g = F.at(x + f.X * 1.5, z + f.Z * 1.5, 1.5)
				F.burst(b[1], g, b[2], { s = b[3] + len * 0.05, c = b[4], dir = f + V(0, 0.03, 0), spread = arc / dirs * 0.5, v = reach, drag = 6, acc = V(0, 5, 0) })
				if (j + wave) % 2 == 0 then F.burst(b[5], g, 3, { c = b[6], dir = f + V(0, 0.12, 0), spread = arc / dirs * 0.6, v = chip, drag = 6 }) end
			end
		end)
	end
	-- земля: волна добегает до края и оставляет след
	local n = S.many(3 + len * a * 0.22, 4)
	local list = {}
	for i = 1, n do
		local q = 0.2 + 0.76 * math.sqrt((i - 0.5) / n)
		local f = F.fwd(yaw + a * 0.92 * ((i * 0.618) % 1 - 0.5))
		local gx, gz = x + f.X * len * q, z + f.Z * len * q
		list[i] = { gx, gz, rnd(1.2, 2.2) + len * 0.03, q * 0.2, V(f.X * 0.9, 1, f.Z * 0.9) }
		F.after(q * 0.2, function()
			local g = F.at(gx, gz)
			F.burst(if solid then "dust" else b[1], up(g, 0.6), 3, { s = b[3] * 0.9, c = b[4], vol = V(3, 0.3, 3), v = 1.2 })
			if b[7] then F.burst(b[7], lay(g, 4, 0.14), 1, { s = 5 + len * 0.12, c = b[8], life = 0.9 }) end
		end)
	end
	if kind == "cold" then S.spikes(list, with(ICE, { hold = 0.4 }))
	elseif kind == "fire" then S.spikes(list, FLAMES)
	elseif solid then S.spikes(list, with(STONE, { hold = 0.25 }))
	elseif kind == "light" then for i = -1, 1 do local f = F.fwd(yaw + i * a * 0.32) S.bolt(up(p, 2), F.at(x + f.X * len, z + f.Z * len, 1), { c = "ffe25a", w = 0.3, amp = 2.4, fork = 2, step = 3.5 }) end
	elseif kind == "void" then for i = -1, 1 do local f = F.fwd(yaw + i * a * 0.3) S.bolt(up(p, 2), F.at(x + f.X * len, z + f.Z * len, 1), { c = "a050ff", hot = "f0d8ff", w = 0.24, amp = 2.8, fork = 1, step = 3, life = 0.34 }) end end
	F.shake(0.1 + len * 0.004, 0.25, p, 50)
end

--- Кольцо между inner и r: стихия вырывается из земли по всей ширине.
function H.ring(fx: string, x: number, z: number, r: number, inner: number, dt: string?)
	local kind = AS[fx] or fx
	if not BREATH[kind] then kind = dt or "phys" end
	local p = F.at(x, z)
	local mid, w = (r + inner) / 2, r - inner
	F.cry("boom", kind, up(p, 2))
	F.flash(up(p, 5), EL[kind] and EL[kind].a or "ffffff", min(60, r * 1.6), 3, 0.45)
	S.shock(x, z, r, (EL[kind] or EL.phys).hot, { from = inner / r, w = 1, h = 0.6, life = 0.45 })
	local n = S.many(floor(mid * 0.62), 8)
	if kind == "cold" then S.crown(x, z, mid, n * 1.2, w * 0.36, with(ICE, { hold = 0.5, lean = 0.4 })) S.crown(x, z, inner + w * 0.85, n, w * 0.24, with(ICE, { hold = 0.45, lean = 0.8, delay = 0.06 }))
	elseif kind == "fire" then
		S.crown(x, z, inner + w * 0.3, n * 1.2, w * 0.34, with(FLAMES, { lean = 0.2 }))
		S.crown(x, z, inner + w * 0.75, n * 1.4, w * 0.4, with(FLAMES, { lean = 0.2, delay = 0.08 }))
	elseif kind == "phys" then S.crown(x, z, mid, n, w * 0.3, with(STONE, { hold = 0.4, lean = 0.6 })) end
	local b = BREATH[kind] or BREATH.phys
	for i = 1, n do
		local f = F.fwd(i / n * 2 * pi + rnd(-0.1, 0.1))
		local g = F.at(x + f.X * mid, z + f.Z * mid)
		F.burst(b[1], up(g, 0.6), 6, { s = w * 0.42, c = b[4], v = 1.8, vol = V(w * 0.75, 0.4, w * 0.75) })
		if i % 2 == 0 then F.burst(b[5], up(g, 1), 3, { c = b[6], v = 1.1 }) end
		if b[7] then F.burst(b[7], lay(g, 5, 0.14), 1, { s = w * 1.3, c = b[8] }) end
	end
	F.shake(0.25, 0.35, p, r + 40)
end

---------------------------------------------------------------- цепь молний
local CHAIN = { light = { "ffe25a", "ffffff" }, fire = { "ff8a2a", "fff3b8" }, cold = { "7ac8ff", "f4fdff" }, void = { "a050ff", "f6d8ff" }, phys = { "c8d0e0", "ffffff" }, holy = { "ffc23a", "fffbe6" } }
--- Разряд перескакивает по точкам {x, z, x, z, …}.
function H.chain(fx: string, pts, y: number?)
	local c = CHAIN[fx] or CHAIN.light
	F.cry("cast", if CHAIN[fx] then fx else "light", F.at(pts[1], pts[2], 3))
	for i = 1, #pts - 3, 2 do
		local d = (i - 1) * 0.022
		F.after(d, function()
			local a, b = F.at(pts[i], pts[i + 1], y or 3), F.at(pts[i + 2], pts[i + 3], 3)
			S.bolt(a, b, { c = c[1], hot = c[2], w = 0.26, fork = 2, life = 0.28 })
			if not F.low then S.bolt(a, b, { c = c[1], hot = c[1], w = 0.13, fork = 1, amp = 2.4, life = 0.2 }) end
			F.burst("flare", b, 1, { s = 5, c = c[2] })
			F.burst("spark", b, 7, { c = c[2] .. ">" .. c[1], v = 0.7 })
			F.burst("spot", F.lay(b.X, b.Z, 0.2), 1, { s = 8, c = c[1] })
			F.flash(b, c[1], 20, 2.4, 0.2)
		end)
	end
end

---------------------------------------------------------------- падающее с неба
local FALL = {
	meteor = { h = 74, slant = 22, body = function(e, r)
		local s = r * 0.42
		local rock, hot = e:mesh("Rock_Round_01", "2e1c14", SMOOTH), e:part("Ball", "ff8a24")
		rock.Size, hot.Size = V(s, s, s) * 2, V(s, s, s) * 1.86
		return { { rock, CF() }, { hot, CF() } }, { flame = { rate = 60, s = r * 0.55, c = "fff3a8>ff8a1a>b82006" }, smoke = { rate = 16, s = r * 0.5 }, ember = { rate = 24, c = "ffe08a>ff5a14" } }, "fff0a0>ff7a1a>6a1404", s * 1.5, "ff8a34"
	end },
	rock = { h = 46, slant = 5, spin = 6, body = function(e, r)
		local m = e:mesh("Rock_Round_01", "8a7c68", SMOOTH)
		m.Size = V(1, 1, 1) * r * 0.62
		return { { m, CF() } }, { dust = { rate = 14, s = r * 0.3 } }, nil
	end },
	bomb = { h = 40, slant = 8, spin = 7, body = function(e, r)
		local m = e:mesh("Barrel_01")
		m.Size *= 2.6 / m.Size.Y
		return { { m, CF() } }, { spark = { rate = 30, c = "fff3b0>ff8a2a", v = 0.3 }, smoke = { rate = 10, s = 1.6 } }, nil, nil, "ffa040"
	end },
	ice = { h = 48, slant = 3, body = function(e, r)
		local a, b = e:mesh("Jewel_05", "d8f4ff", GLASS, 0.1), e:mesh("Jewel_05", "ffffff")
		a.Size, b.Size = V(r * 0.36, r * 1.1, r * 0.36), V(r * 0.15, r * 0.9, r * 0.15)
		return { { a, CF() }, { b, CF() } }, { snow = { rate = 26, s = 1.6 } }, "ffffff>7ac8ff", 0.7, "9ad8ff"
	end },
	void = { h = 44, slant = 0, body = function(e, r)
		local a, b = e:part("Ball", "0c0218", SMOOTH), e:part("Ball", "c884ff", FIELD)
		a.Size, b.Size = V(1, 1, 1) * r * 0.42, V(1, 1, 1) * r * 0.62
		return { { a, CF() }, { b, CF() } }, { wisp = { rate = 26, s = r * 0.42 } }, "e0a0ff>4a10a0", r * 0.3, "a050ff"
	end },
	spit = { h = 30, slant = 6, body = function(e, r)
		local a = e:part("Ball", "a8f050")
		a.Size = V(1, 1.2, 1) * r * 0.28
		return { { a, CF() } }, { drop = { rate = 30, s = 1.3, c = "c8ff6a>4aa020", v = 0.3 } }, "d8ff8a>4aa020", 0.8, "8aea4a"
	end },
}
FALL.acid, FALL.fire, FALL.cold = FALL.spit, FALL.meteor, FALL.ice
local RISING = { thunder = "fff3a0", sunlance = "ffd668", sunfall = "ffc040", hands = "a050ff", root = "a8e070", light = "fff3a0", holy = "ffd668" }
--- Удар с неба через delay секунд; own — рисовать свой спокойный прицел на земле. Возвращает эффект (его можно закончить раньше).
function H.fall(fx: string, x: number, z: number, r: number, delay: number, own: boolean?)
	local p = F.at(x, z)
	local e = F.new(delay + 0.12, min(0.12, delay * 0.4), 0)
	local c = RISING[fx] or (EL[NATIVE[fx] or AS[fx] or fx] or EL.phys).a
	if own then
		local base = lay(p, r, 0.3)
		local rim, shut = S.hoop(e, base, 20, c), S.hoop(e, base, 16, c)
		e:on(function()
			local q = min(1, e.t / delay)
			rim.set(r, 0.18, 0.1, 1 - 0.75 * e.a)
			shut.set(max(0.2, r * (1 - q)), 0.28, 0.12, 1 - e.a * (0.3 + 0.7 * q))
		end)
		F.burst("spot", lay(p, r), 1, { s = r * 2.2, c = c, life = delay * 1.8 })
	end
	local d = FALL[fx]
	if d then
		local T = min(delay, 0.62) -- летит только последние доли секунды
		local dir = F.fwd(rnd(0, 6.3))
		local from = p + V(dir.X * d.slant, d.h, dir.Z * d.slant)
		local body, puffs, tail, tw, lc = d.body(e, r)
		local nodes = {}
		local lamp, trail
		local axis = (p - from).Unit
		e:on(function()
			local q = (e.t - (delay - T)) / T
			if q < 0 then return end
			if not e.fly then
				e.fly = true
				for name, o in puffs do
					o.at = from
					table.insert(nodes, e:stream(name, o))
				end
				if tail then trail = e:trail(tail, 0.3, from, from, { face = true, bright = 1.6 }) end
				if lc then lamp = e:light(from, lc, r * 3, 2.4) end
				F.cry("fly", NATIVE[fx] or AS[fx] or "phys", p)
			end
			q = min(1, q)
			local at = from:Lerp(p, q ^ 1.5)
			local cf = if d.spin then CF(at) * A(e.t * d.spin, e.t * d.spin * 0.6, 0) else F.aim(at, -axis)
			for _, b in body do b[1].CFrame = cf * b[2] end
			for _, n in nodes do n.at.CFrame = CF(at) end
			if trail then trail.a0.CFrame, trail.a1.CFrame = CF(at + V(0, tw / 2, 0)), CF(at - V(0, tw / 2, 0)) end
			if lamp then lamp:set(at) end
		end)
	elseif fx == "sunlance" or fx == "sunfall" then -- свет сгущается в столб
		local b = e:beam("fff0b0>ffc23a", 0.2, 0.2, { tr = { 0.25, 0.7 }, bright = 1.3 })
		b.a0.CFrame, b.a1.CFrame = CF(p), CF(up(p, 60))
		e:on(function() local q = min(1, e.t / delay) b.beam.Width0, b.beam.Width1 = 0.2 + r * 0.32 * q * q, 0.2 + r * 0.6 * q * q end)
		F.burst("mote", up(p, 1), 8, { s = 1.6, vol = box(r), c = "fff6c8>ffc23a" })
	elseif fx == "thunder" then -- воздух искрит, над местом сгущается заряд
		local ball = e:part("Ball", "fff8d0")
		e:on(function() local q = min(1, e.t / delay) ball.Size, ball.CFrame, ball.Transparency = V(1, 1, 1) * (0.2 + q * 1.3), CF(up(p, 22)), 0.2 end)
		for i = 1, 2 do F.after(delay * (0.25 + i * 0.25), function() local f = F.fwd(rnd(0, 6.3)) * r S.bolt(up(p, 22), F.at(p.X + f.X, p.Z + f.Z, 8), { c = "ffe25a", w = 0.1, amp = 2, life = 0.12 }) end) end
	elseif fx == "hands" then
		F.burst("scorch", lay(p, r, 0.13), 1, { s = r * 2.3, c = "0a0214", life = delay * 0.6 })
		F.burst("wisp", up(p, 0.5), 7, { s = r * 0.36, vol = box(r), acc = V(0, 5, 0) })
	else
		F.burst("dust", up(p, 0.4), 5, { s = r * 0.3, vol = box(r) })
	end
	return e
end

--- Дождь стрел: delay — до первого удара, sec — сколько льёт.
function H.rain(x: number, z: number, r: number, delay: number, sec: number, c)
	c = c or "ffe9a0"
	local p = F.at(x, z)
	local e = F.new(delay + sec + 0.7, 0.2, 0.35)
	local rim = S.hoop(e, lay(p, r, 0.3), 24, c)
	F.snd("cast_wind", up(p, 3))
	local slant = F.fwd(rnd(0, 6.3)) * 12
	local n = S.many(floor(8 + r * 0.9), 6)
	local list = {}
	local T = 0.2
	for i = 1, n do list[i] = { e:mesh("SM_Arrow_01", nil, nil, 1), e:part("Block", c, NEON, 1), max(0.02, delay - T) + (i - 1) / n * 0.5, nil } end
	local last = delay + sec
	local tick = 0
	e:on(function(_, dt)
		rim.set(r, 0.16, 0.1, 1 - 0.55 * e.a)
		tick += dt
		for i, q in list do
			local t = e.t - q[3]
			if t > 0 then
				if not q[4] then
					local f = F.fwd(rnd(0, 6.3)) * r * math.sqrt(random())
					q[4] = F.at(x + f.X, z + f.Z)
					q[5], q[6] = false, slant + V(rnd(-3, 3), 0, rnd(-3, 3))
				end
				local g, s = q[4], q[6] + V(0, 44, 0)
				local dir = -s.Unit
				if t < T then
					local at = g + s * (1 - t / T)
					q[1].CFrame, q[1].Transparency = CFrame.lookAt(at, at + dir), 0
					q[2].Size, q[2].CFrame, q[2].Transparency = V(0.14, 0.14, 9), CFrame.lookAt(at - dir * 5, at), 0.35
				else
					if not q[5] then
						q[5] = true
						q[2].Transparency = 1
						local at = g - dir * 1.1
						q[1].CFrame = CFrame.lookAt(at, at + dir)
						F.burst("dust", up(g, 0.3), 2, { s = 1.6, v = 0.45 })
						if i % 3 == 0 then F.burst("ring", F.lay(g.X, g.Z, 0.2), 1, { s = 6, c = c, life = 0.6 }) end
					end
					if t > T + 0.42 then
						if e.t + T < last then q[3], q[4] = e.t, nil else q[1].Transparency = max(1 - e.a, 0) end
					end
				end
			end
		end
		if tick > 0.16 and e.t > delay and e.t < last then
			tick = 0
			F.snd("fly_wind", up(p, 6), { vol = 0.35 })
		end
	end)
	return e
end

---------------------------------------------------------------- попадание по телу
local BODY = { undead = "bone", construct = "stone", crystal = "ice", slime = "slime", spirit = "ghost", void = "ghost", plant = "wood", object = "wood", ally = "ghost" }
local GORE = { beast = true, vermin = true, human = true, goblin = true, demon = true, cult = true, boss = true }
--- Удар достал цель: искры своей стихии, у живых — кровь (если включена), у камня — крошка.
function H.touch(p: Vector3, dt: string, s: number, crit: boolean?, fam: string?)
	local c = EL[dt] or EL.phys
	if dt == "phys" then
		F.burst("spark", p, if crit then 12 else 6, { c = "ffffff>ffd090", v = 0.75, s = 0.9 })
		if GORE[fam or ""] and blood() then F.burst("drop", p, if crit then 9 else 4, { s = 0.9 + s * 0.12, c = "c82028>5a0810" })
		elseif fam == "undead" then F.burst("dust", p, 3, { s = 1.4 + s * 0.3, c = "e8e0c8", v = 0.4 })
		elseif fam == "construct" or fam == "crystal" then S.chunks(p, 3, { mesh = "Rock_Small_01", c = if fam == "crystal" then "c090ff" else "9a8e7c", s = { 0.25, 0.6 }, v = { 5, 11 }, up = { 4, 12 }, life = 0.6 })
		elseif fam == "slime" then F.burst("drop", p, 6, { s = 1.2, c = "b8f070>4aa020" }) end
	elseif dt == "fire" then
		F.burst("flame", p, 4, { s = 1.7 + s * 0.3, c = "fff3a8>ff8a1a>c82a06" })
		F.burst("spark", p, 6, { c = "fff2b0>ff7a18", v = 0.6 })
	elseif dt == "cold" then
		F.burst("snow", p, 8, { s = 1.4, v = 0.9 })
		F.burst("mist", p, 2, { s = 1.8 + s * 0.3 })
	elseif dt == "light" then
		F.burst("zap", p, 2, { s = 2.6 + s * 0.4, c = "ffffff>ffe25a" })
		F.burst("spark", p, 7, { c = "ffffff>ffd83a", v = 0.75 })
	else
		F.burst("wisp", p, 4, { s = 1.5 + s * 0.3, c = c.a .. ">" .. c.d })
		F.burst("spark", p, 5, { c = c.hot .. ">" .. c.b, v = 0.55 })
	end
	F.burst("flare", p, 1, { s = (if crit then 6.5 else 3) + s * 0.4, c = if crit then "fff3c8" else c.hot })
	if crit then F.burst("ring", F.aim(p, V(rnd(-0.4, 0.4), 1, rnd(-0.4, 0.4))), 1, { s = 11, c = c.a }) end
	F.snd("hit_" .. (BODY[fam or ""] or "flesh"), p, { vol = if crit then 1 else 0.75 })
end
H.EL_BOOM = BOOM
return H
