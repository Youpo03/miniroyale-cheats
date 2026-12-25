--!nonstrict
--[[ Свет, воздух и небо. Слои от младшего к старшему: region, place, dungeon, event, mood; каждый — таблица замен или функция(t), правящая итог.
Sky.set("region", таблица | функция | nil, сек = 3) — плавно перейти · Sky.flash(сила, сек) — вспышка (молния, гибель босса) · Sky.look(запись Data.light) → таблица
Поля: clock bright density haze glare offset sat contrast lift bloom size th rays stars diff spec soft expo — числа; amb out fog decay tint — цвета; sun — видны ли светила;
linear = {ближе, дальше} — прямой туман вместо дымки (подземелья: за ним прячутся выключенные зоны) ]]
local Lighting = game:GetService("Lighting")
local Ctl = require(script.Parent.Parent.Ctl)
local Kit = require(Ctl.Shared.Models.Kit)
local Here = require(script.Parent.Here)
local hex = Kit.hex

local Sky = { cur = {} }
local NUM = { clock = 14, bright = 2.4, density = 0.3, haze = 1.5, glare = 0.1, offset = 0.12, sat = 0.06, contrast = 0.06, lift = 0, bloom = 0.5, size = 24, th = 1.3, rays = 0.05, stars = 1500, diff = 0.45, spec = 0.6, soft = 0.25, expo = 0 }
local COL = { amb = "808080", out = "909090", fog = "c0c8d0", decay = "808890", tint = "ffffff" }
local ORDER = { "region", "place", "dungeon", "event", "mood" }
local layers = {}
local from, to, k, time = nil, nil, 1, 3
local cur = Sky.cur
local fx, last = {}, {}
local flash, flashT, flashK = 0, 1, 0
local sun, linear = true, nil

local function effect(class: string, name: string)
	local i = Lighting:FindFirstChildOfClass(class)
	if not i then
		i = Instance.new(class)
		i.Name = name
		i.Parent = Lighting
	end
	return i
end
function Sky.init()
	fx.air = effect("Atmosphere", "Air")
	fx.sky = effect("Sky", "Sky")
	fx.cc = effect("ColorCorrectionEffect", "Grade")
	fx.bloom = effect("BloomEffect", "Bloom")
	fx.rays = effect("SunRaysEffect", "Rays")
	fx.rays.Spread = 0.7
end
-- итог всех слоёв
local function total()
	local t = {}
	for n, v in NUM do t[n] = v end
	for n, v in COL do t[n] = hex(v) end
	t.sun = true
	for _, id in ORDER do
		local l = layers[id]
		if type(l) == "function" then l(t)
		elseif l then
			for n, v in l do
				if COL[n] then t[n] = hex(v) elseif NUM[n] or n == "sun" or n == "linear" then t[n] = v end
			end
		end
	end
	return t
end
local function put(inst, prop: string, v)
	local q = last[inst]
	if not q then
		q = {}
		last[inst] = q
	end
	if q[prop] ~= v then
		q[prop] = v
		inst[prop] = v
	end
end
local function apply()
	if not fx.air then return end
	local c = cur
	put(Lighting, "ClockTime", c.clock % 24)
	put(Lighting, "Brightness", c.bright + flashK * 2)
	put(Lighting, "Ambient", c.amb)
	put(Lighting, "OutdoorAmbient", c.out)
	put(Lighting, "EnvironmentDiffuseScale", c.diff)
	put(Lighting, "EnvironmentSpecularScale", c.spec)
	put(Lighting, "ShadowSoftness", c.soft)
	put(Lighting, "ExposureCompensation", c.expo)
	if linear then
		put(Lighting, "FogColor", c.fog)
		put(Lighting, "FogStart", linear[1])
		put(Lighting, "FogEnd", linear[2])
	else put(Lighting, "FogEnd", 100000) end
	put(fx.air, "Parent", if linear then nil else Lighting)
	put(fx.air, "Density", c.density)
	put(fx.air, "Haze", c.haze)
	put(fx.air, "Glare", c.glare)
	put(fx.air, "Offset", c.offset)
	put(fx.air, "Color", c.fog)
	put(fx.air, "Decay", c.decay)
	put(fx.cc, "TintColor", c.tint)
	put(fx.cc, "Saturation", c.sat)
	put(fx.cc, "Contrast", c.contrast)
	put(fx.cc, "Brightness", c.lift + flashK * 0.16)
	put(fx.bloom, "Intensity", c.bloom)
	put(fx.bloom, "Size", c.size)
	put(fx.bloom, "Threshold", c.th)
	put(fx.rays, "Intensity", c.rays)
	put(fx.sky, "StarCount", math.floor(c.stars))
	put(fx.sky, "CelestialBodiesShown", sun)
end
function Sky.set(layer: string, v, sec: number?)
	if layers[layer] == nil and v == nil then return end
	layers[layer] = v
	to = total()
	sun, linear = to.sun, to.linear
	if not cur.clock or sec == 0 then
		for n, x in to do cur[n] = x end
		k = 1
		apply()
		return
	end
	from, k, time = table.clone(cur), 0, sec or 3
end
function Sky.get(layer: string) return layers[layer] end
--- Свет региона из Data.regions[..].light; decay — цвет дымки против солнца, если не задан, берётся темнее тумана.
function Sky.look(l)
	local t = table.clone(l)
	t.decay = t.decay or hex(l.fog):Lerp(hex(l.amb), 0.6)
	return t
end
function Sky.flash(power: number, sec: number?) flash, flashT = power, sec or 0.35 end

function Sky.step(dt: number)
	if k >= 1 and flash == 0 and flashK == 0 then return end
	if k < 1 then
		k = math.min(1, k + dt / time)
		local e = k * k * (3 - 2 * k)
		for n in NUM do
			local a, b = from[n], to[n]
			-- солнце идёт кратчайшим путём
			if n == "clock" then b = a + (b - a + 12) % 24 - 12 end
			cur[n] = a + (b - a) * e
		end
		for n in COL do cur[n] = from[n]:Lerp(to[n], e) end
	end
	if flash > 0 then flashK, flash = flash, 0 elseif flashK > 0 then flashK = math.max(0, flashK - dt / flashT) end
	apply()
end
--- Лишнее на слабых устройствах выключаем.
local lvl
function Sky.slow()
	if lvl == Here.level or not fx.bloom then return end
	lvl = Here.level
	fx.bloom.Enabled = lvl > 1
	fx.rays.Enabled = lvl > 2
	Lighting.GlobalShadows = lvl > 1
end
return Sky
