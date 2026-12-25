--!nonstrict
--[[ Существа: монстры, боссы, призванные союзники, манекены и разбиваемые предметы. Сервер шлёт только числа (снимки 10 раз в секунду
и события приёмов), здесь из них получаются живые модели: сглаживание пути, походка, приёмы, состояния, гибель.
Entities.list[id] → e{id, def, lvl, x, y, z, yaw, hp 0..1, size, radius, team 1 свой | 2 враг | 3 предмет, traits, owner, tag, boss, elite, state, model}
get(id) · near(x,z,r) → враг, расстояние · pick(луч) → враг под курсором · head(e), mid(e) → Vector3 · flash(id) · outline(id|nil) · added/built/removed/died ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data = Ctl.Data
local Kit, Rig, Anim, Monsters = require(S.Models.Kit), require(S.Models.Rig), require(S.Models.Anim), require(S.Models.Monsters)
local Sounds = require(S.Data.Sounds)
local Signal = require(S.Core.Signal)
local floor, max, min, abs, sqrt, exp, rad, pi = math.floor, math.max, math.min, math.abs, math.sqrt, math.exp, math.rad, math.pi
local sin, cos, clamp, random = math.sin, math.cos, math.clamp, math.random
local CF, V3, angles = CFrame.new, Vector3.new, CFrame.Angles
local btest = bit32.btest

local Entities = { list = {}, added = Signal.new(), built = Signal.new(), removed = Signal.new(), died = Signal.new(), bodies = {} }
local list, bodies = Entities.list, Entities.bodies
local BUF, ROW, EXTRA, BUILD = 6, 5, 0.25, 0.003 -- снимков в запасе, чисел в снимке, сек вперёд, сек кадра на сборку
local LEAP, DASH, HIDE, SHOW = 1, 2, 3, 4 -- особые пути поверх снимков
-- длина шага (студы на полный круг фазы) для тела обычного размера
local STRIDE = { biped = 5.4, quad = 4.4, toad = 6, spider = 5, scorpion = 5, scarab = 3.6, crawler = 4, slime = 4.5, dragon = 9 }
-- цвет праха по роду существа
local DUST = { beast = "c8a888", vermin = "9ab85a", undead = "b8f0d8", construct = "d8b090", crystal = "c090ff", cult = "b080ff", demon = "ff7a3a", goblin = "a8c860", human = "d8c8b8", object = "c09a68", plant = "8ac860", slime = "8ae06a", spirit = "a8e0ff", void = "a060ff", boss = "ffc870", ally = "c0e8ff" }

local now, rt, lag, delay, frame = 0, 0, nil, 0.12, 0
local hx, hz = 0, 0 -- герой (или камера)
local ox, oy, oz, known, dg = 0, 0, 0, false, nil -- начало координат снимков
local quiet = 0 -- до этого времени появление без эффекта: герой только пришёл
local low = false
local queue, warm = {}, 1
local folder, mark, markId
local flashes, chips = {}, {}

---------------------------------------------------------------- мелочи
local function turn(a: number, b: number): number return (b - a + pi) % (2 * pi) - pi end
local function ground(x: number, z: number, y: number): number?
	local W = Ctl.World
	return W and W.ground and W.ground(x, z, y) or nil
end
local function hero()
	local c = Ctl.player.Character
	local p = c and c:FindFirstChild("HumanoidRootPart")
	if not p then
		p = Workspace.CurrentCamera
		if not p then return end
	end
	local v = p.CFrame.Position
	hx, hz = v.X, v.Z
end
--- Голос существа: чем крупнее, тем ниже.
local function voice(e, what: string, vol: number?)
	local A = Ctl.Audio
	if not A or e.team == 3 and what ~= "die" then return end
	local name = `mob_{e.def.fam}_{what}`
	if e.boss and what == "alert" and Sounds.get(`boss_{e.def.id}_roar`) then name = `boss_{e.def.id}_roar` end
	if Sounds.get(name) then A.play(name, V3(e.x, e.y + 2, e.z), { pitch = clamp(1.2 - e.scale * 0.17, 0.62, 1.15), vol = vol }) end
end

---------------------------------------------------------------- снимки
--- Место и поворот на момент t: между снимками — по прямой, дальше последнего — с плавным торможением.
local function sample(e, t: number): (number, number, number, number)
	local b, i = e.b, e.i * ROW
	local t1 = b[i + 1]
	if t >= t1 then
		if e.n > 1 then
			local j = (e.i - 1) % BUF * ROW
			local d = min(t - t1, EXTRA)
			local k = (d - d * d / (2 * EXTRA)) / max(0.05, t1 - b[j + 1])
			return b[i + 2] + (b[i + 2] - b[j + 2]) * k, b[i + 3], b[i + 4] + (b[i + 4] - b[j + 4]) * k, b[i + 5]
		end
		return b[i + 2], b[i + 3], b[i + 4], b[i + 5]
	end
	for n = 1, e.n - 1 do
		local j = (e.i - n) % BUF * ROW
		local t0 = b[j + 1]
		if t >= t0 then
			local k = (t - t0) / (t1 - t0)
			return b[j + 2] + (b[i + 2] - b[j + 2]) * k, b[j + 3] + (b[i + 3] - b[j + 3]) * k, b[j + 4] + (b[i + 4] - b[j + 4]) * k, b[j + 5] + turn(b[j + 5], b[i + 5]) * k
		end
		i, t1 = j, t0
	end
	return b[i + 2], b[i + 3], b[i + 4], b[i + 5]
end
local function push(e, t: number, x: number, y: number, z: number, yaw: number)
	e.i = (e.i + 1) % BUF
	e.n = min(BUF, e.n + 1)
	local b, o = e.b, e.i * ROW
	b[o + 1], b[o + 2], b[o + 3], b[o + 4], b[o + 5] = t, x, y, z, yaw
end
--- Снимки начинаются заново с этой точки (после прыжка, рывка, скачка): старые больше не важны.
local function settle(e, x: number, z: number)
	e.n = 0
	push(e, now - (lag or 0), x, ground(x, z, e.y0) or e.y0, z, e.yaw)
	e.ox, e.oy, e.oz = 0, 0, 0
end
local function feed(e, t: number, x: number, y: number, z: number, yaw: number)
	local b, o = e.b, e.i * ROW
	local tn = b[o + 1]
	if t <= tn then return end
	-- если показ уже обогнал снимки, путь сдвинется: разницу гасим постепенно
	local late = not e.tk and rt > tn - 0.03
	local sx, sy, sz
	if late then sx, sy, sz = sample(e, rt) end
	if t - tn > 0.16 then
		local p = (e.i - 1) % BUF * ROW
		-- стояло и только что пошло: до прошлого шага сервера было на прежнем месте
		if t - tn > 0.45 or e.n < 2 or abs(b[o + 2] - b[p + 2]) + abs(b[o + 4] - b[p + 4]) < 0.1 then push(e, t - 0.1, b[o + 2], b[o + 3], b[o + 4], b[o + 5]) end
	end
	push(e, t, x, y, z, yaw)
	if late then
		local nx, ny, nz = sample(e, rt)
		local ax, ay, az = e.ox + sx - nx, e.oy + sy - ny, e.oz + sz - nz
		if ax * ax + az * az > 144 or abs(ay) > 12 then ax, ay, az = 0, 0, 0 end
		e.ox, e.oy, e.oz = ax, ay, az
	end
end
local function snap(b: buffer)
	local n = Ctl.now()
	local age = (n * 1000 - buffer.readu32(b, 0)) % 4294967296
	if age > 2147483648 then age -= 4294967296 end
	age = clamp(age / 1000, -0.5, 1.5)
	lag = if lag then lag + (age - lag) * 0.1 else age
	local t = n - age
	for o = 4, buffer.len(b) - 11, 11 do
		local e = list[buffer.readu16(b, o)]
		if e then
			feed(e, t, ox + buffer.readi16(b, o + 2) / 16, oy + buffer.readi16(b, o + 4) / 16, oz + buffer.readi16(b, o + 6) / 16, buffer.readu8(b, o + 8) / 255 * 2 * pi)
			e.hp = buffer.readu8(b, o + 9) / 255
			e.state = buffer.readu8(b, o + 10)
		end
	end
end

---------------------------------------------------------------- вид: состояния, черты, сборка
--- Дополнительная деталь на теле: движется вместе со скелетом.
local function extra(e, size: Vector3, at: CFrame, color, mat, o)
	local r = e.rig
	local p = Kit.part(r.model, size, CF(e.x, e.y, e.z), color, mat, o)
	local n = #r.parts + 1
	r.parts[n], r.link[n], r.offs[n] = p, 1, r.bones[1].c0:Inverse() * at
	return p
end
local function rate(n: number): number return if low then n * 0.5 else n end
local FX = {
	fire = function(p, s)
		return { Kit.emitter(p, { tex = "fire", colors = { "ffe08a", "ff6a2a" }, size = { 0.7 * s, 1.2 * s, 0.2 }, tr = { 0.3, 0.5, 1 }, life = { 0.4, 0.75 }, rate = rate(14), speed = { 2 * s, 4 * s }, spread = 12, spin = { -60, 60 }, light = 0.9 }),
			Kit.emitter(p, { tex = "ember", color = "ff9a3a", size = { 0.6, 0.1 }, life = { 0.6, 1.1 }, rate = rate(5), speed = { 3, 6 }, spread = 30 }) }
	end,
	cold = function(p, s)
		return { Kit.emitter(p, { tex = "smoke", colors = { "eafaff", "8fd0ff" }, size = { 0.9 * s, 1.7 * s }, tr = { 0.78, 1 }, life = { 0.7, 1.2 }, rate = rate(8), speed = 0.7, spread = 180, light = 0.4 }),
			Kit.emitter(p, { tex = "spark", color = "c8f0ff", size = { 0.3, 0.1 }, life = { 0.6, 1 }, rate = rate(6), speed = 1, spread = 180, acc = { 0, -4, 0 } }) }
	end,
	shock = function(p, s)
		return { Kit.emitter(p, { tex = "ember", colors = { "fff8c8", "ffe04a" }, size = { 0.8 * s, 0.1 }, tr = { 0, 0.6 }, life = { 0.12, 0.28 }, rate = rate(24), speed = { 4, 10 }, spread = 180, spin = { -400, 400 } }) }
	end,
	poison = function(p, s)
		return { Kit.emitter(p, { tex = "smoke", colors = { "a8f05a", "4a8a2a" }, size = { 0.6 * s, 1.3 * s }, tr = { 0.6, 1 }, life = { 0.7, 1.1 }, rate = rate(8), speed = { 1, 2.4 }, spread = 25, light = 0.35 }),
			Kit.emitter(p, { tex = "glow", color = "9af04a", size = { 0.18, 0.34, 0 }, tr = { 0.2, 0.2, 1 }, life = { 0.5, 0.9 }, rate = rate(5), speed = { 1.5, 3 }, spread = 20 }) }
	end,
	bleed = function(p, s)
		return { Kit.emitter(p, { tex = "glow", color = "b01424", size = { 0.34, 0.16 }, tr = { 0, 0.3 }, life = { 0.4, 0.65 }, rate = rate(9), speed = { 0.5, 2 }, spread = 60, acc = { 0, -26, 0 }, light = 0, influence = 0.6 }) }
	end,
	rage = function(p, s)
		return { Kit.emitter(p, { tex = "ember", colors = { "ff7a4a", "ff1a1a" }, size = { 0.9 * s, 0.1 }, life = { 0.4, 0.8 }, rate = rate(12), speed = { 3, 7 }, spread = 15 }),
			Kit.emitter(p, { tex = "glow", color = "ff2a1a", size = { 1.6 * s, 2.4 * s }, tr = { 0.86, 1 }, life = 0.5, rate = rate(5), speed = 0.2, lock = true }) }
	end,
}
local BITS = { { 1, "fire" }, { 2, "cold" }, { 4, "shock" }, { 8, "poison" }, { 16, "bleed" }, { 128, "rage" } }
local function effect(e, name: string, on: boolean)
	local f = e.fx[name]
	if f then
		if f.on ~= on then
			f.on = on
			for _, x in ipairs(f) do x.Enabled = on end
		end
	elseif on then
		if not e.holder then e.holder = extra(e, V3(e.radius * 1.1, e.h * 0.7, e.radius * 1.1), CF(0, e.h * 0.5 - e.dip, 0), "ffffff", nil, { tr = 1, shadow = false, name = "Fx" }) end
		f = FX[name](e.holder, clamp(e.radius / 1.8, 0.7, 3.4))
		f.on = true
		e.fx[name] = f
	end
end
--- Привести вид в согласие с битами состояния.
local function states(e)
	local st = e.state
	e.shown = st
	for _, b in BITS do effect(e, b[2], btest(st, b[1]) or b[1] == 128 and e.phase ~= nil and e.phase > 1) end
	local shield, ice = btest(st, 64), btest(st, 2) and btest(st, 32)
	if shield ~= (e.bubble ~= nil and e.bubble.Transparency < 1) then
		if not e.bubble then
			local d = max(e.h, e.radius * 2) * 1.18
			e.bubble = extra(e, V3(d, d, d), CF(0, e.h * 0.5 - e.dip, 0), "b0c8ff", Enum.Material.ForceField, { shape = "Ball", shadow = false, name = "Shield" })
		end
		e.bubble.Transparency = if shield then 0 else 1
	end
	if ice ~= (e.frozen == true) then
		e.frozen = ice
		if not e.ice then
			-- глыба из пяти кристаллов вокруг тела
			local w, h = e.radius * 1.25, e.h
			e.ice = {}
			for i = 1, 5 do
				local a, k = i * 1.257 + e.id, 0.75 + (i * 37 % 10) * 0.05
				e.ice[i] = extra(e, V3(w * 0.8, h * k, w * 0.8), CF(sin(a) * w * 0.55, h * k * 0.42 - e.dip, cos(a) * w * 0.55) * angles(cos(a) * 0.28, a, -sin(a) * 0.28), "a8e4ff", Enum.Material.Glass, { shadow = false, name = "Ice" })
			end
		end
		for _, p in e.ice do p.Transparency = if ice then 0.45 else 1 end
	end
end
--- Звёздочки над оглушённым.
local function stars(e, on: boolean)
	if on == (e.stars ~= nil) then return end
	if on then
		e.stars = {}
		for i = 1, 3 do e.stars[i] = Kit.part(e.model, V3(0.34, 0.34, 0.34), CF(e.x, e.y + e.top, e.z), "ffe27a", Enum.Material.Neon, { shadow = false, name = "Star" }) end
	else
		for _, p in e.stars do p:Destroy() end
		e.stars = nil
	end
end
--- Знак отличия: у элиты круг и искры цвета черт, у босса — тёмный жар.
local function aura(e)
	local c1, c2 = nil, nil
	if e.traits then
		c1 = Data.elites[e.traits[1]].color
		c2 = Data.elites[e.traits[#e.traits]].color
	elseif e.boss then c1, c2 = "ff6a3a", "ffb060"
	else return end
	local r = e.radius
	local p = extra(e, V3(r * 1.6, 0.2, r * 1.6), CF(0, 0.25 - e.lift, 0), "ffffff", nil, { tr = 1, shadow = false, name = "Aura" })
	e.aura = p
	Kit.emitter(p, { tex = "ring", color = c1, size = { r * 1.5, r * 3.2 }, tr = { 1, 0.35, 1 }, life = 1.7, rate = 1.3, speed = 0.02, face = "VelocityPerpendicular", dir = "Top", lock = true })
	Kit.emitter(p, { tex = "spark", color = c2, size = { 0.45, 0.6, 0.05 }, tr = { 0.1, 0.2, 1 }, life = { 0.8, 1.5 }, rate = rate(if e.boss then 10 else 7), speed = { 2, 4 }, spread = 8 })
	if not low then Kit.light(p, c1, 8 + r * 2, if e.boss then 1.6 else 1.1) end
end

local function height(e, t)
	local info = t.info
	local s = e.scale
	e.h = (info.height or 4) * s
	local fly = info.anim == "flyer" or info.anim == "eye"
	-- летуны построены вокруг середины тела, остальные — от земли
	e.dip = if fly then e.h * 0.5 else 0
	e.top = e.lift + (if fly then (if info.anim == "eye" then 1.6 else 1) * s else e.h)
	e.bot = if fly then e.lift - 1.3 * s else max(0, e.lift - 0.3)
end
local place
local function build(e)
	local t = Monsters.get(e.def)
	local r = t:spawn(e.scale)
	r.link = table.clone(r.link)
	if r.offs == t.offs then r.offs = table.clone(r.offs) end
	e.rig, e.model, e.kind = r, r.model, t.info.anim or "prop"
	e.still = e.kind == "prop" or e.kind == "dummy"
	e.stride = 2 * pi / ((STRIDE[e.kind] or 8) * e.scale)
	height(e, t)
	r.model.Name = e.def.id
	r.model:SetAttribute("Eid", e.id)
	for _, p in r.parts do if p.CastShadow and (low or p.Size.Magnitude < 0.9) then p.CastShadow = false end end
	aura(e)
	if e.tk == SHOW then e.t0 = now end
	place(e, 0)
	r.model.Parent = if e.hidden then nil else folder
	states(e)
	if markId == e.id then mark.Adornee = r.model end
	Entities.built:Fire(e)
end

---------------------------------------------------------------- осколки: разбитые предметы и камень
local function chip(p, vx: number, vy: number, vz: number, y0: number, life: number)
	table.insert(chips, { p = p, x = p.Position, v = V3(vx, vy, vz), s = V3(random() * 8 - 4, random() * 8 - 4, random() * 8 - 4), cf = p.CFrame.Rotation, y0 = y0, t = 0, life = life })
end
local function shatter(e, n: number)
	if #chips > 90 then return end
	local parts = e.rig.parts
	local own = #parts >= 6 and e.team == 3
	for i = 1, if own then #parts else n do
		local a, k = random() * 6.283, 5 + random() * 9
		local p
		if own then
			p = parts[i]
			p.Parent = folder
		else
			local src = parts[random(#parts)]
			local q = e.scale * (0.25 + random() * 0.5)
			p = Kit.part(folder, V3(q * 1.6, q * 0.5, q), CF(e.x + cos(a) * e.radius * 0.5, e.y + e.lift + e.h * (0.2 + random() * 0.6), e.z + sin(a) * e.radius * 0.5) * angles(a, a * 2, 0), if e.team == 3 then DUST.object else src.Color, src.Material, { shadow = false, name = "Chip" })
		end
		chip(p, cos(a) * k, 9 + random() * 13, sin(a) * k, e.y, 0.9 + random() * 0.5)
	end
end
local function chipStep(dt: number)
	for i = #chips, 1, -1 do
		local c = chips[i]
		c.t += dt
		if c.t > c.life then
			c.p:Destroy()
			chips[i] = chips[#chips]
			chips[#chips] = nil
			continue
		end
		local v = c.v - V3(0, 46 * dt, 0)
		local x = c.x + v * dt
		if x.Y < c.y0 + 0.2 then
			x = V3(x.X, c.y0 + 0.2, x.Z)
			v = V3(v.X * 0.5, abs(v.Y) * 0.3, v.Z * 0.5)
			c.s *= 0.5
		end
		c.x, c.v = x, v
		c.p.CFrame = CF(x) * angles(c.s.X * c.t, c.s.Y * c.t, c.s.Z * c.t) * c.cf
		if c.t > c.life - 0.25 then c.p.Transparency = 1 - (c.life - c.t) / 0.25 end
	end
end

---------------------------------------------------------------- появление и уход
local function add(v)
	local id, kind, lvl, x, y, z, yaw, hp, size, team, traits, owner, tag = table.unpack(v, 1, 13)
	local d = Data.monsters[kind]
	if not d then return end
	if list[id] then Entities.drop(list[id]) end
	local scale = d.size * size
	local lift = if not d.fly then 0 elseif d.arch == "wraith" then max(0.6, d.fly * 0.4) else d.fly
	local e = {
		id = id, def = d, lvl = lvl, x = x, y = y, z = z, yaw = yaw, hp = hp, size = size, team = team, scale = scale, lift = lift,
		radius = d.radius * (if traits then size else 1), traits = traits or nil, owner = owner or nil, tag = tag or nil, boss = d.boss or nil, elite = if traits then true else nil,
		state = 0, shown = 0, fx = {}, b = table.create(BUF * ROW, 0), i = 0, n = 0, y0 = y, ox = 0, oy = 0, oz = 0, gy = 0, kx = 0, kz = 0,
		lx = x, lz = z, v = 0, wait = 0, sink = 0, hop = 0, h = 4.4 * scale, dip = 0, top = lift + 4.6 * scale, bot = 0,
		a = { t = id * 0.73 % 20, move = 0, phase = id % 6, hurt = 0, stun = 0, side = 1 },
	}
	push(e, now - (lag or 0), x, y, z, yaw)
	list[id] = e
	-- возникло рядом с героем (призыв, засада) — вырастает из земли
	local dx, dz = x - hx, z - hz
	if now > quiet and dx * dx + dz * dz < 4900 and d.ai ~= "still" then
		e.tk, e.t0, e.tl = SHOW, now, 0.4
		e.sink = 1
	end
	table.insert(queue, e)
	Entities.added:Fire(e)
end
--- Убрать сразу, без гибели.
function Entities.drop(e)
	if e.gone then return end
	e.gone = true
	if list[e.id] == e then list[e.id] = nil end
	if e.model then e.model:Destroy() end
	e.model, e.rig = nil, nil
	if markId == e.id then Entities.outline(nil) end
	Entities.removed:Fire(e)
end
local function clear()
	for _, e in table.clone(list) do Entities.drop(e) end
	for _, e in bodies do if e.model then e.model:Destroy() end end
	for _, c in chips do c.p:Destroy() end
	table.clear(bodies)
	table.clear(chips)
	table.clear(queue)
	known = false
	quiet = Ctl.now() + 1.5
end
local function die(e)
	list[e.id] = nil
	e.dead, e.hp = true, 0
	if markId == e.id then Entities.outline(nil) end
	Entities.died:Fire(e)
	voice(e, "die")
	if e.model and not e.hidden then
		stars(e, false)
		for _, f in e.fx do for _, x in ipairs(f) do x.Enabled = false end end
		if e.aura then e.aura:Destroy() e.aura = nil end
		for i = #e.rig.parts, 1, -1 do
			if e.rig.parts[i].Parent == nil then
				table.remove(e.rig.parts, i)
				table.remove(e.rig.link, i)
				table.remove(e.rig.offs, i)
				table.clear(e.rig.cfs)
			end
		end
		if e.bubble then e.bubble.Transparency = 1 end
		if e.ice then for _, p in e.ice do p.Transparency = 1 end end
		if e.team == 3 then
			shatter(e, if low then 5 else 9)
			e.model:Destroy()
		else
			if e.def.fam == "construct" or e.def.fam == "crystal" then shatter(e, if low then 3 else 6) end
			e.dt, e.a.act, e.a.side = 0, nil, if random() < 0.5 then 1 else -1
			table.insert(bodies, e)
		end
	elseif e.model then e.model:Destroy() end
	if e.boss and Ctl.Cam and Ctl.Cam.shake then Ctl.Cam.shake(0.6, 0.8) end
	e.gone = true
	Entities.removed:Fire(e)
end

---------------------------------------------------------------- приёмы
local function pose(e, name: string, wind: number, strike: number?, back: number?)
	e.act, e.t1, e.wind, e.strike, e.back = name, now, max(0.05, wind), strike or 0.22, back or 0.35
	e.hold = false
end
--- Ход приёма: 0..1 замах, 1..2 удар, 2..3 возврат; nil — кончился.
local function progress(e): number?
	local t = now - e.t1
	if t < e.wind then return t / e.wind end
	t -= e.wind
	if t < e.strike then return 1 + (if e.hold then min(0.999, t / 0.25) else t / e.strike) end
	t -= e.strike
	return if t < e.back then 2 + t / e.back else nil
end
local function stop(e)
	if e.act then
		local q = progress(e)
		if q and q < 2 then e.t1, e.wind, e.strike = now, 0.0001, 0.0001 end
	end
	e.fy = nil
end
local ON = {}
function ON.act(id, skill, wind, yaw, tx, tz)
	local e = list[id]
	local sk = Data.mobSkills[skill]
	if not e or not sk then return end
	pose(e, sk.anim or "bite", wind)
	if sk.type == "barrage" then
		e.strike = sk.n * sk.every
		e.hold = true
	elseif sk.type == "leap" then e.strike = sk.air
	elseif sk.type == "summon" or sk.type == "ring" then e.strike = 0.45 end
	e.fy, e.fu = yaw, now + wind + 0.25
	voice(e, if e.boss and (sk.anim == "roar" or sk.type == "ring") then "alert" else "attack", 0.8)
end
function ON.lob(id) -- бросок по дуге: рука выпускает камень сразу
	local e = list[id]
	if e and e.act and now - e.t1 < e.wind * 0.6 then e.wind = max(0.12, (now - e.t1) + e.wind * 0.35) end
end
function ON.tele(_, _, _, _, _, _, wait, _, _, id)
	local e = list[id]
	-- черта элиты действует без отдельного приёма: покажем короткий сбор сил
	if e and not e.act and not e.tk and e.elite then pose(e, "castup", wait, 0.25) end
end
local function track(e, kind: number, sec: number, x1, z1, x2, z2)
	e.tk, e.t0, e.tl = kind, now, max(0.03, sec)
	if x1 then
		e.x1, e.y1, e.z1, e.x2, e.z2 = x1, e.y, z1, x2, z2
		e.y2 = ground(x2, z2, e.y) or e.y0
	end
end
function ON.mleap(id, x1, z1, x2, z2, air)
	local e = list[id]
	if not e then return end
	settle(e, x2, z2)
	track(e, LEAP, air, x1, z1, x2, z2)
	local d = sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
	e.arc = clamp(d * 0.28, 3, 6 + e.scale * 3)
	if not e.act then pose(e, "leap", 0.0001) end
	e.t1, e.wind, e.strike = now, 0.0001, air
	e.fy = math.atan2(x1 - x2, z1 - z2)
	e.fu = now + air
end
function ON.mdash(id, x1, z1, x2, z2, sec)
	local e = list[id]
	if not e then return end
	track(e, DASH, sec, x1, z1, x2, z2)
	if not e.act then pose(e, "charge", 0.0001) end
	e.t1, e.wind, e.strike = now, 0.0001, sec
	e.fy = math.atan2(x1 - x2, z1 - z2)
	e.fu = now + sec
end
function ON.mhide(id, x, z, fx)
	local e = list[id]
	if not e then return end
	settle(e, x, z)
	track(e, HIDE, if fx == "burrow" then 0.32 else 0.16)
	e.hidden = true
	stars(e, false)
	if markId == id then Entities.outline(nil) end
end
function ON.mshow(id, x, z, fx)
	local e = list[id]
	if not e then return end
	settle(e, x, z)
	e.hidden = nil
	e.x, e.z, e.lx, e.lz = x, z, x, z
	track(e, SHOW, if fx == "burrow" then 0.28 else 0.16)
	e.act = nil
	if e.model then e.model.Parent = folder end
end
function ON.mblink(id, _, _, x, z)
	local e = list[id]
	if not e then return end
	settle(e, x, z)
	e.x, e.z, e.lx, e.lz = x, z, x, z
	track(e, SHOW, 0.16)
	Entities.flash(id)
end
function ON.mbeam(id, _, _, yaw, _, _, _, dur, rot, _, t0)
	local e = list[id]
	if not e then return end
	if not e.act then pose(e, "castup", 0.0001) end
	e.t1, e.wind, e.strike, e.hold = now, 0.0001, dur, true
	e.by, e.br, e.bt, e.bu = yaw, rad(rot or 0), t0 or now, now + dur
end
function ON.stun(id, sec)
	local e = list[id]
	if not e then return end
	e.stunT = now + sec
	if e.tk == DASH then
		-- рывок прерван: дальше по снимкам
		e.tk = nil
		local x, _, z = sample(e, rt)
		e.ox, e.oz = e.x - x, e.z - z
	end
	if not e.bu or now > e.bu then stop(e) end
end
function ON.spot(id)
	local e = list[id]
	if not e then return end
	e.hop = 1
	voice(e, "alert")
end
function ON.phase(id, n)
	local e = list[id]
	if not e then return end
	e.phase = n
	pose(e, "roar", 0.25, 0.7, 0.4)
	if e.model then
		states(e)
		Entities.flash(id)
	end
	voice(e, "alert")
	if Ctl.Cam and Ctl.Cam.shake then Ctl.Cam.shake(0.45, 0.6) end
end
function ON.dmg(l)
	for i = 1, #l, 3 do
		local kind = l[i + 2] % 10
		if kind < 2 or kind == 4 then
			local e = list[l[i]]
			if e then
				local a = e.a
				a.hurt = if kind == 1 then 1 elseif kind == 4 then 0.35 else max(a.hurt, 0.7)
				a.side = if random() < 0.5 then 1 else -1
				if not e.boss and not e.still then
					-- толчок от героя: только на вид
					local dx, dz = e.x - hx, e.z - hz
					local d = max(0.1, sqrt(dx * dx + dz * dz))
					local k = (if kind == 1 then 0.9 else 0.5) / max(1, e.scale)
					e.kx, e.kz = dx / d * k, dz / d * k
				end
				Entities.flash(e.id)
				if random() < (if kind == 1 then 0.6 else 0.25) then voice(e, "hurt", 0.7) end
			end
		end
	end
end
function ON.ents(l)
	hero()
	now = Ctl.now()
	for _, v in l do
		if not known then
			-- подземелья стоят на высоте 1000, у снимков там своё начало
			known = true
			if v[5] > 700 then
				local b = dg or { ox = 8000 + floor((v[4] - 7000) / 2000) * 2000, oy = 1000, oz = 0 }
				ox, oy, oz = b.ox, b.oy, b.oz
			else ox, oy, oz = 0, 0, 0 end
		end
		add(v)
	end
end
function ON.gone(ids) for _, id in ids do if list[id] then Entities.drop(list[id]) end end end
function ON.clear() clear() end
function ON.die(id) if list[id] then die(list[id]) end end

---------------------------------------------------------------- кадр
--- Числа: где существо сейчас. fade — гашение поправок за кадр.
local function move(e, dt: number, fade: number)
	local k = e.tk
	local x, y, z, yaw
	if k then
		local q = (now - e.t0) / e.tl
		if k <= DASH then
			if q >= 1 then
				e.tk = nil
				if k == DASH then settle(e, e.x2, e.z2) end
			else
				x, z = e.x1 + (e.x2 - e.x1) * q, e.z1 + (e.z2 - e.z1) * q
				y = e.y1 + (e.y2 - e.y1) * q
				e.up = if k == LEAP then 4 * e.arc * q * (1 - q) else 0
			end
		elseif q >= 1 then
			e.tk = nil
			e.sink = if k == HIDE then 1 else 0
			if k == HIDE and e.model then e.model.Parent = nil end
		else e.sink = if k == HIDE then q else 1 - q * (2 - q) end
	end
	if not x then
		x, y, z, yaw = sample(e, rt)
		e.up = 0
		if e.ox ~= 0 or e.oz ~= 0 or e.oy ~= 0 then
			e.ox, e.oy, e.oz = e.ox * fade, e.oy * fade, e.oz * fade
			if abs(e.ox) + abs(e.oy) + abs(e.oz) < 0.01 then e.ox, e.oy, e.oz = 0, 0, 0 end
			x, y, z = x + e.ox, y + e.oy, z + e.oz
		end
	end
	e.x, e.z, e.y0 = x, z, y
	e.y = y + e.gy
	if e.bu then
		if now < e.bu then
			e.yaw = e.by + e.br * (now - e.bt)
			return
		end
		e.bu = nil
	end
	if e.fy then if now < e.fu then yaw = e.fy else e.fy = nil end end
	if yaw then
		local d = turn(e.yaw, yaw)
		if d ~= 0 then e.yaw += d * (1 - exp(-14 * dt)) end
	end
	if e.hidden and now - e.t0 > 5 then ON.mshow(e.id, e.x, e.z) end -- страховка: событие «появился» потерялось
end
--- Поза и детали на места. sdt — сколько прошло с прошлого показа.
function place(e, sdt: number)
	local r, a = e.rig, e.a
	local stunned = btest(e.state, 32) or e.stunT ~= nil and now < e.stunT
	local frozen = e.frozen
	if sdt > 0 then
		local dx, dz = e.x - e.lx, e.z - e.lz
		e.lx, e.lz = e.x, e.z
		local v = sqrt(dx * dx + dz * dz) / sdt
		if v > 130 then v = 0 end
		e.v += (v - e.v) * min(1, sdt * 10)
		a.move = min(1, e.v / 5)
		local back = dx * sin(e.yaw) + dz * cos(e.yaw) > 0.02 -- пятится
		a.phase = (a.phase + (if back then -1 else 1) * min(e.v * e.stride, 24) * sdt) % 125.6637
		if not frozen then a.t += sdt end
		a.hurt = if a.hurt > 0.02 then a.hurt * exp(-7 * sdt) else 0
		local f = exp(-11 * sdt)
		e.kx, e.kz = e.kx * f, e.kz * f
		a.stun += ((if stunned and not frozen then 1 else 0) - a.stun) * min(1, sdt * 9)
		if a.stun < 0.02 then a.stun = 0 end
		if e.hop > 0 then e.hop = max(0, e.hop - sdt * 3.4) end
		if e.act then
			local q = progress(e)
			a.act, a.q = e.act, q
			if not q then e.act, a.act = nil, nil end
		end
		if e.kind == "dragon" then a.fly = (a.fly or 0) + ((if e.tk == LEAP or e.tk == DASH then 1 else 0) - (a.fly or 0)) * min(1, sdt * 6) end
	end
	local yaw = e.yaw
	if e.act == "spin" and e.tk == DASH then yaw -= (now - e.t0) * 13 end
	local y = e.y + e.lift + (e.up or 0) - e.sink * (e.h + e.lift) * 1.05 + (if e.hop > 0 then sin(e.hop * pi) * 0.9 else 0)
	if not frozen or sdt == 0 then Anim.pose(r, a) end
	Rig.apply(r, CF(e.x + e.kx, y, e.z + e.kz) * angles(0, yaw, 0), a.cf, true)
	local s = e.stars
	if s then
		for i = 1, 3 do
			local g = now * 4 + i * 2.094
			local w = 0.5 + e.radius * 0.45
			s[i].CFrame = CF(e.x + cos(g) * w, e.y + e.top + 0.7 + sin(g * 1.5) * 0.15, e.z + sin(g) * w) * angles(g, g, 0)
		end
	end
end

--- Тело погибшего: падает, лежит и рассыпается светящимся прахом. true — всё, можно убирать.
local function fall(e, dt: number): boolean
	e.dt += dt
	local t, r, a = e.dt, e.rig, e.a
	local lie = if e.boss then 1.9 elseif low or #bodies > 14 then 0.6 else 1
	if t < lie then
		a.dead = min(1, t / 0.45)
		a.hurt, a.stun, a.move = 0, 0, 0
		a.t += dt * 0.2
		local y = max(e.y, e.y + e.lift - 34 * t * t)
		Anim.pose(r, a)
		Rig.apply(r, CF(e.x, y, e.z) * angles(0, e.yaw, 0), a.cf, true)
		return false
	end
	local len = if e.boss then 1.4 else 0.65
	local k = (t - lie) / len
	if k >= 1 then return true end
	if not e.base then
		e.base = table.clone(r.cfs)
		if not low then
			local look = e.def.look
			local c = if e.def.fam == "slime" and type(look.color) == "string" then look.color else DUST[e.def.fam] or "ffffff"
			local p = Kit.part(r.model, V3(e.radius * 1.4, 0.6, max(e.radius, e.h) * 0.9), CF(e.x, e.y + 0.6, e.z) * angles(0, e.yaw, 0), c, nil, { tr = 1, shadow = false, name = "Dust" })
			Kit.emitter(p, { tex = "spark", color = c, size = { 0.7, 0.5, 0.05 }, tr = { 0, 0.2, 1 }, life = { 0.6, 1.2 }, rate = if e.boss then 160 else 45, speed = { 3, 7 }, spread = 14 })
			Kit.emitter(p, { tex = "glow", color = c, size = { 1.6, 2.6 }, tr = { 0.75, 1 }, life = { 0.4, 0.7 }, rate = if e.boss then 40 else 12, speed = { 1, 3 }, spread = 40 })
		end
	end
	-- детали всплывают вразнобой и тают
	local up = k * k * 2.4 * max(1, e.scale * 0.7)
	local cfs, base = r.cfs, e.base
	for i = 1, #base do cfs[i] = base[i] + V3(0, up * (0.35 + i * 0.618 % 1), 0) end
	Workspace:BulkMoveTo(r.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local step = floor(k * 6)
	if step ~= e.fadeN then
		e.fadeN = step
		local tr = step / 6
		for _, p in r.parts do if p.Transparency < tr then p.Transparency = tr end end
	end
	return false
end

local function view()
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	return cam.CFrame, math.tan(rad(cam.FieldOfView) / 2), cam.ViewportSize.X / max(1, cam.ViewportSize.Y)
end
--- Сборка моделей: ближние первыми, не дольше BUILD секунд за кадр. Когда ждать нечего — заранее готовим шаблоны всех видов.
local cost = 0.0008
local function builder()
	local t0 = os.clock()
	while #queue > 0 do
		local bi, bd = 1, math.huge
		for i, e in queue do
			local dx, dz = e.x - hx, e.z - hz
			local d = dx * dx + dz * dz
			if d < bd then bi, bd = i, d end
		end
		local e = queue[bi]
		queue[bi] = queue[#queue]
		queue[#queue] = nil
		if not e.gone then
			local t = os.clock()
			Ctl.guard("Entities.build", build, e)
			cost += (os.clock() - t - cost) * 0.2
		end
		if os.clock() - t0 + cost > BUILD then return end
	end
	local d = Data.list.monsters[warm]
	if d and frame % 2 == 0 then
		warm += 1
		Monsters.get(d)
	end
end

function Entities.step(dt: number)
	now = Ctl.now()
	delay += (clamp((lag or 0.05) + 0.06, 0.12, 0.35) - delay) * min(1, dt)
	rt = now - delay
	frame += 1
	hero()
	local cam, tv, asp = view()
	local cp, cl, cr, cu
	if cam then cp, cl, cr, cu = cam.Position, cam.LookVector, cam.RightVector, cam.UpVector end
	local th = tv and tv * asp
	local fade = exp(-10 * dt)
	local n1, n2 = if low then 2500 else 4900, if low then 8100 else 14400
	for id, e in list do
		move(e, dt, fade)
		e.wait += dt
		if not e.rig then continue end
		if e.hidden and not e.tk then continue end
		-- как часто обновлять: на виду и рядом — каждый кадр, дальше — реже, за кадром — совсем редко
		local every = 18
		local dx, dz = e.x - hx, e.z - hz
		local d2 = dx * dx + dz * dz
		if cp then
			local vx, vy, vz = e.x - cp.X, e.y + e.lift + e.h * 0.4 - cp.Y, e.z - cp.Z
			local f = vx * cl.X + vy * cl.Y + vz * cl.Z
			local s = max(e.radius, e.h * 0.7) * 1.5 + 1
			if f > -s and abs(vx * cr.X + vy * cr.Y + vz * cr.Z) < f * th + s and abs(vx * cu.X + vy * cu.Y + vz * cu.Z) < f * tv + s then
				every = if d2 < n1 or e.boss then 1 elseif d2 < n2 then 2 else 3
			end
		end
		local back = e.every == 18 and every < 18 -- только что вернулось в кадр
		e.every = every
		if every > 1 and not back and e.placed and (frame + id) % every ~= 0 then continue end
		if e.state ~= e.shown then states(e) end
		if (frame + id) % 6 == 0 or every > 2 then
			local g = ground(e.x, e.z, e.y0)
			if g then e.gt = clamp(g - e.y0, -1, 1) end
			stars(e, not e.hidden and not e.frozen and (btest(e.state, 32) or e.stunT ~= nil and now < e.stunT))
		end
		if e.gt and e.gt ~= e.gy then
			e.gy += (e.gt - e.gy) * min(1, e.wait * 10)
			if abs(e.gt - e.gy) < 0.01 then e.gy = e.gt end
			e.y = e.y0 + e.gy
		end
		-- неподвижное и нетронутое (бочка, манекен) пересчитывать незачем
		if e.still and e.placed and e.a.hurt == 0 and not e.tk and e.sink == 0 and not e.stars then
			e.wait = 0
			continue
		end
		e.placed = true
		place(e, e.wait)
		e.wait = 0
	end
	for i = #bodies, 1, -1 do
		local e = bodies[i]
		local ok, done = pcall(fall, e, dt)
		if not ok or done then
			e.model:Destroy()
			e.model, e.rig, e.base = nil, nil, nil
			table.remove(bodies, i)
			if not ok then warn("[Entities.fall] " .. tostring(done)) end
		end
	end
	if #chips > 0 then chipStep(dt) end
	for _, f in flashes do
		if f.t then
			local k = (now - f.t) / 0.14
			if k >= 1 or not f.h.Adornee then
				f.t = nil
				f.h.Enabled, f.h.Adornee = false, nil
			else f.h.FillTransparency = 0.3 + 0.7 * k end
		end
	end
	builder()
end
function Entities.slow()
	local q = Ctl.State and Ctl.State.setting("quality", "auto") or "auto"
	low = q == "low"
	-- поступь великанов
	for _, e in list do
		if e.boss and e.v > 3 and e.model and e.scale > 1.8 then
			local n = floor(e.a.phase / pi)
			if n ~= e.foot then
				e.foot = n
				local d = sqrt((e.x - hx) ^ 2 + (e.z - hz) ^ 2)
				if d < 60 and Ctl.Cam and Ctl.Cam.shake then Ctl.Cam.shake(0.14 * (1 - d / 60), 0.2) end
			end
		end
	end
end

---------------------------------------------------------------- для соседей
function Entities.get(id: number) return list[id] end
--- Верх существа в мире (подписи, числа).
function Entities.head(e): Vector3 return V3(e.x, e.y + e.top + (e.up or 0) + 0.4, e.z) end
--- Середина тела (попадания, прицел).
function Entities.mid(e): Vector3 return V3(e.x, e.y + e.bot + (e.top - e.bot) * 0.5 + (e.up or 0), e.z) end
local function aimable(e): boolean return not e.hidden and not e.def.untargetable end
--- Ближайший враг в радиусе r и расстояние до него. things — считать и разбиваемые предметы.
function Entities.near(x: number, z: number, r: number, things: boolean?)
	local best, bd = nil, r * r
	for _, e in list do
		if (e.team == 2 or things and e.team == 3) and aimable(e) then
			local dx, dz = e.x - x, e.z - z
			local d = dx * dx + dz * dz
			if d < bd then best, bd = e, d end
		end
	end
	return best, best and sqrt(bd) or nil
end
--[[ Враг под лучом (Ray или начало и направление): пересечение со стоячим цилиндром. Чуть промахнулись — берём ближайшего к лучу.
Предметы выбираются, только если врага под лучом нет. ]]
function Entities.pick(ray, dir: Vector3?)
	local o = if dir then ray else ray.Origin
	local d = (dir or ray.Direction).Unit
	local px, py, pz, dx, dy, dz = o.X, o.Y, o.Z, d.X, d.Y, d.Z
	local flat = dx * dx + dz * dz
	local best, bt, near, nd = nil, math.huge, nil, math.huge
	for _, e in list do
		if e.team ~= 1 and aimable(e) then
			local cx, cz = e.x - px, e.z - pz
			local r = e.radius * 1.12 + 0.3
			local y0, y1 = e.y + e.bot, e.y + e.top + 0.4
			-- ближайшая к оси точка луча
			local tm = if flat > 1e-6 then (cx * dx + cz * dz) / flat else 0
			local ex, ez = cx - dx * tm, cz - dz * tm
			local off = sqrt(ex * ex + ez * ez)
			if tm < 0 and off > r then continue end
			local half = if off < r and flat > 1e-6 then sqrt((r * r - off * off) / flat) else 0
			local ta, tb = if flat > 1e-6 then tm - half else 0, if flat > 1e-6 then tm + half else math.huge
			if abs(dy) > 1e-6 then
				local a, b = (y0 - py) / dy, (y1 - py) / dy
				ta, tb = max(ta, min(a, b)), min(tb, max(a, b))
			elseif py < y0 or py > y1 then tb = -1 end
			local w = if e.team == 3 then 1e4 else 0
			if off < r and tb >= max(0, ta) then
				if ta + w < bt then best, bt = e, ta + w end
			elseif not best then
				-- промах: расстояние от луча до цилиндра
				local t = max(0, tm)
				local y = py + dy * t
				local g = max(0, off - r) + max(0, y0 - y, y - y1)
				if g < 1.3 and g + w < nd then near, nd = e, g + w end
			end
		end
	end
	return best or near
end
--- Короткая белая вспышка от удара (запас из нескольких Highlight).
function Entities.flash(id: number)
	local e = list[id]
	if low or not e or not e.model or e.hidden then return end
	local use
	for _, f in flashes do
		if f.id == id and f.t then use = f break end
		if not use or (f.t or 0) < (use.t or 0) then use = f end
	end
	if not use then return end
	use.id, use.t = id, now
	use.h.Adornee, use.h.FillTransparency, use.h.Enabled = e.model, 0.3, true
end
--- Обводка одного существа (под прицелом); nil — убрать.
function Entities.outline(id: number?)
	if id == markId then return end
	markId = id
	Entities.aimed = id -- кто под прицелом (для табличек)
	local e = id and list[id]
	if not mark then return end
	if not e or Ctl.State and Ctl.State.setting("outline", true) == false then
		mark.Enabled, mark.Adornee = false, nil
		return
	end
	mark.OutlineColor = Kit.hex(if e.team == 1 then "7af0b0" elseif e.team == 3 then "ffe6b0" elseif e.traits then Data.elites[e.traits[1]].color elseif e.boss then "ffb84a" else "ff6a58")
	mark.Adornee, mark.Enabled = e.model, true
end

function Entities.init()
	folder = Ctl.folder("Entities")
	mark = Instance.new("Highlight")
	mark.Name = "Aim"
	mark.FillTransparency, mark.OutlineTransparency, mark.DepthMode, mark.Enabled = 1, 0.1, Enum.HighlightDepthMode.Occluded, false
	mark.Parent = folder
	for i = 1, 5 do
		local h = Instance.new("Highlight")
		h.Name = "Hit"
		h.FillColor, h.FillTransparency, h.OutlineTransparency, h.DepthMode, h.Enabled = Color3.new(1, 1, 1), 1, 1, Enum.HighlightDepthMode.Occluded, false
		h.Parent = folder
		flashes[i] = { h = h }
	end
	now = Ctl.now()
	rt = now - delay
	for kind, fn in ON do Ctl.ev(kind, fn) end
	Ctl.Net.onSnap(snap)
	Ctl.Net.on("Dg", function(kind, info) if (kind == "load" or kind == "state") and type(info) == "table" and info.ox then dg = info end end)
	if Ctl.State then Ctl.State.playing:Connect(function(char) if not char then clear() end end) end
end
return Entities