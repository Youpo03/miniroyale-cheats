--!nonstrict
--[[ Погода вокруг героя: частицы на детали, которая едет за ним. Дождь и гроза на болоте, пыльца и светляки в лесу, пыль в каньоне, снег во льдах, пепел и искры, звёздная пыль островов.
Weather.set(регион | nil) — сменить (старая тает) · Weather.flash — вызывается при молнии · Weather.step(dt), Weather.slow() · сила ливня и ветра едина для всех: считается по серверному времени ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Kit = require(Ctl.Shared.Models.Kit)
local Here = require(script.Parent.Here)
local Sky = require(script.Parent.Sky)
local V, CF = Vector3.new, CFrame.new

local Weather = { id = nil :: string?, wind = Vector3.zero, storm = 0 }
local box, near, low, list = nil, nil, nil, {} -- детали над головой, вокруг и у земли; list — работающие частицы
local LEAF, DUST = "ember", "smoke"
-- top — сыплется сверху, иначе рождается вокруг; k — как меняется со временем
local SETS = {
	town = {
		{ tex = "glow", color = "ffe9b0", size = { { 0, 0 }, { 0.3, 0.16 }, { 1, 0 } }, tr = { { 0, 1 }, { 0.3, 0.45 }, { 1, 1 } }, life = { 5, 9 }, rate = 9, speed = { 0.3, 1 }, spread = 180, light = 0.8, influence = 0, acc = V(0.6, 0.25, 0) },
	},
	forest = {
		{ tex = "glow", color = "f4ffc0", size = { { 0, 0 }, { 0.3, 0.18 }, { 1, 0 } }, tr = { { 0, 1 }, { 0.3, 0.35 }, { 1, 1 } }, life = { 5, 9 }, rate = 26, speed = { 0.3, 1.2 }, spread = 180, light = 0.7, influence = 0, acc = V(0.5, 0.2, 0.2) },
		-- светляки: ярче и живее
		{ tex = "glow", color = "c8ff70", size = { { 0, 0 }, { 0.2, 0.42 }, { 0.5, 0.12 }, { 0.75, 0.42 }, { 1, 0 } }, tr = { { 0, 1 }, { 0.2, 0.05 }, { 0.5, 0.75 }, { 0.75, 0.05 }, { 1, 1 } }, life = { 4, 7 }, rate = 7, speed = { 0.8, 2.4 }, spread = 180, light = 1, influence = 0, low = true, night = true },
		-- листопад
		{ top = true, tex = LEAF, colors = { "9ac05a", "d8b04a" }, size = 0.5, tr = { { 0, 1 }, { 0.1, 0 }, { 0.85, 0 }, { 1, 1 } }, life = { 7, 10 }, rate = 5, speed = { 2, 4 }, spread = 40, spin = { -160, 160 }, rot = { 0, 360 }, light = 0, influence = 1, acc = V(1.4, -0.7, 0.4), drag = 0.3 },
	},
	swamp = {
		{ rain = true, top = true, tex = "glow", color = "bcd0d4", size = 0.9, tr = { { 0, 0.55 }, { 1, 0.72 } }, life = { 0.7, 0.85 }, rate = 320, speed = { 62, 74 }, spread = 3, light = 0.15, influence = 1, face = "VelocityParallel", squash = 3.2 },
		-- брызги у земли
		{ rain = true, tex = "glow", color = "c8dcdc", size = { { 0, 0.1 }, { 1, 0.6 } }, tr = { { 0, 0.45 }, { 1, 1 } }, life = { 0.18, 0.32 }, rate = 70, speed = { 2, 5 }, spread = 40, light = 0.1, influence = 1, floor = true },
		{ tex = DUST, colors = { "8a9a84", "6c7c6c" }, size = { 9, 17 }, tr = { { 0, 1 }, { 0.35, 0.9 }, { 1, 1 } }, life = { 7, 11 }, rate = 5, speed = { 0.4, 1.4 }, spread = 180, light = 0, influence = 1, spin = { -8, 8 }, rot = { 0, 360 }, acc = V(0.7, 0, 0), floor = true },
	},
	canyon = {
		{ wind = true, tex = DUST, colors = { "e4c48c", "c89a62" }, size = { 6, 15 }, tr = { { 0, 1 }, { 0.3, 0.88 }, { 1, 1 } }, life = { 3, 5 }, rate = 9, speed = { 6, 12 }, spread = 25, dir = "Right", light = 0, influence = 1, spin = { -20, 20 }, rot = { 0, 360 }, floor = true },
		{ wind = true, tex = "glow", color = "f0d8a0", size = 0.14, tr = { { 0, 0.2 }, { 1, 0.7 } }, life = { 1.6, 2.6 }, rate = 55, speed = { 16, 30 }, spread = 14, dir = "Right", light = 0.2, influence = 1, face = "VelocityParallel", squash = 1.6 },
	},
	ice = {
		{ top = true, tex = "glow", color = "ffffff", size = { { 0, 0.26 }, { 1, 0.34 } }, tr = { { 0, 1 }, { 0.1, 0.1 }, { 0.85, 0.15 }, { 1, 1 } }, life = { 5, 7 }, rate = 95, speed = { 5, 9 }, spread = 24, light = 0.35, influence = 1, acc = V(2.4, -0.6, 0.8), drag = 0.15 },
		{ wind = true, tex = DUST, colors = { "f0f8ff", "d8e8f8" }, size = { 6, 13 }, tr = { { 0, 1 }, { 0.3, 0.9 }, { 1, 1 } }, life = { 2.4, 4 }, rate = 6, speed = { 8, 15 }, spread = 16, dir = "Right", light = 0.1, influence = 1, spin = { -20, 20 }, rot = { 0, 360 }, floor = true },
	},
	ash = {
		{ top = true, tex = "smoke", colors = { "6a625e", "4a4440" }, size = { { 0, 0.4 }, { 1, 0.55 } }, tr = { { 0, 1 }, { 0.1, 0.25 }, { 0.85, 0.3 }, { 1, 1 } }, life = { 6, 9 }, rate = 48, speed = { 3, 5 }, spread = 30, light = 0, influence = 1, spin = { -90, 90 }, rot = { 0, 360 }, acc = V(1.6, -0.3, 0), drag = 0.2 },
		{ tex = "ember", colors = { "ffc060", "ff5a20" }, size = { { 0, 0 }, { 0.15, 0.34 }, { 1, 0 } }, tr = { { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } }, life = { 2.5, 5 }, rate = 24, speed = { 1, 4 }, spread = 60, light = 1, influence = 0, acc = V(1.8, 3, 0.4), drag = 0.4, spin = { -140, 140 }, low = true },
	},
	isles = {
		{ tex = "spark", colors = { "e0c8ff", "90b8ff" }, size = { { 0, 0 }, { 0.3, 0.42 }, { 0.6, 0.2 }, { 1, 0 } }, tr = { { 0, 0.2 }, { 1, 0.6 } }, life = { 4, 8 }, rate = 26, speed = { 0.4, 1.8 }, spread = 180, light = 1, influence = 0, acc = V(0, 0.7, 0), spin = { -40, 40 } },
		{ tex = DUST, colors = { "c8b0f0", "a898d8" }, size = { 10, 20 }, tr = { { 0, 1 }, { 0.35, 0.93 }, { 1, 1 } }, life = { 8, 12 }, rate = 4, speed = { 0.6, 2 }, spread = 180, light = 0.3, influence = 1, rot = { 0, 360 }, spin = { -6, 6 }, floor = true },
	},
	eclipse = {
		{ tex = "ember", colors = { "d090ff", "6020c0" }, size = { { 0, 0 }, { 0.2, 0.4 }, { 1, 0 } }, tr = { { 0, 0 }, { 0.8, 0.3 }, { 1, 1 } }, life = { 3, 6 }, rate = 22, speed = { 0.6, 2.4 }, spread = 60, light = 1, influence = 0, acc = V(0, 1.6, 0), low = true },
	},
	festival = {
		{ top = true, tex = "glow", colors = { "ffd070", "ff8ab0" }, size = 0.4, tr = { { 0, 1 }, { 0.1, 0 }, { 0.9, 0 }, { 1, 1 } }, life = { 6, 9 }, rate = 16, speed = { 2, 4 }, spread = 50, light = 0.6, influence = 0, acc = V(0.8, -0.4, 0), drag = 0.3, spin = { -200, 200 } },
	},
}
local function make(key: string)
	if not box then
		local f = Ctl.folder("Weather")
		box = Kit.part(f, V(120, 1, 120), CF(0, 6000, 0), "ffffff", Enum.Material.SmoothPlastic, { tr = 1, shadow = false, name = "Top" })
		near = Kit.part(f, V(110, 22, 110), CF(0, 6000, 0), "ffffff", Enum.Material.SmoothPlastic, { tr = 1, shadow = false, name = "Air" })
		low = Kit.part(f, V(100, 1, 100), CF(0, 6000, 0), "ffffff", Enum.Material.SmoothPlastic, { tr = 1, shadow = false, name = "Low" })
	end
	for _, d in SETS[key] or {} do
		local o = table.clone(d)
		if d.top then o.dir = "Bottom" end
		local e = Kit.emitter(if d.top then box elseif d.floor then low else near, o)
		if d.squash then e.Squash = NumberSequence.new(d.squash) end
		e.Rate = 0
		table.insert(list, { e = e, d = d, key = key, k = 0, goal = 1 })
	end
end
--- Что сейчас идёт: регион, затмение и праздник складываются.
local on = {}
function Weather.want(key: string, yes: boolean?)
	if (on[key] or false) == (yes or false) then return end
	on[key] = yes or nil
	for _, l in list do if l.key == key then l.goal = if yes then 1 else 0 end end
	if yes then
		for _, l in list do if l.key == key then return end end
		make(key)
	end
end
function Weather.set(id: string?)
	if Weather.id == id then return end
	if Weather.id then Weather.want(Weather.id, false) end
	Weather.id = id
	if id then Weather.want(id, true) end
end
-- плавная «погода» по времени: 0..1, одинаковая у всех
local function wave(t: number, a: number, b: number): number return math.clamp(0.5 + 0.38 * math.sin(t / a) + 0.32 * math.sin(t / b + 1.7), 0, 1) end
local bolt = 0
local rainLoop
function Weather.slow()
	local t = Ctl.now()
	local wind = 0.35 + 0.65 * wave(t, 41, 17)
	Weather.wind = V(wind, 0, wind * 0.3)
	local storm = if on.swamp then math.clamp((wave(t, 140, 53) - 0.3) * 1.8, 0.12, 1) else 0
	Weather.storm = storm
	local mul = if Here.level == 1 then 0.35 elseif Here.level == 2 then 0.65 else 1
	for i = #list, 1, -1 do
		local l = list[i]
		l.k += math.clamp(l.goal - l.k, -0.06, 0.06)
		if l.k <= 0.001 and l.goal == 0 then
			-- последние частицы догорят на месте
			l.e.Rate = 0
			game:GetService("Debris"):AddItem(l.e, 12)
			table.remove(list, i)
			continue
		end
		local d = l.d
		local k = l.k * mul
		if d.rain then k *= storm elseif d.wind then k *= wind elseif d.night and Sky.cur.clock then
			local c = Sky.cur.clock
			k *= if c > 19 or c < 6 then 1.6 elseif c > 17 or c < 8 then 1 else 0.45
		end
		if d.low and Here.level == 1 then k = 0 end
		local rate = (d.rate * k * 4 + 0.5) // 1 / 4
		if l.rate ~= rate then
			l.rate = rate
			l.e.Rate = rate
		end
	end
	-- шум дождя и гром
	local A = Ctl.Audio
	if A then
		if storm > 0.3 and not rainLoop then rainLoop = A.play("rain", nil, { vol = 0.45, loop = true, fade = 3 })
		elseif storm <= 0.2 and rainLoop then
			A.stop(rainLoop, 3)
			rainLoop = nil
		end
	end
	if storm > 0.75 and t > bolt and not Weather.quiet then
		if bolt > 0 then
			Sky.flash(0.55, 0.4)
			task.delay(0.12, Sky.flash, 0.3, 0.5)
			if A then task.delay(math.random() * 1.4 + 0.5, A.play, "thunder", nil, { vol = 0.7, pitch = 0.9 + math.random() * 0.2 }) end
		end
		bolt = t + 14 + math.random() * 26
	end
end
function Weather.step()
	if not box or #list == 0 then return end
	local f = Here.focus
	-- чуть впереди по взгляду: за спиной частицы не нужны
	local look = Here.cf.LookVector * V(1, 0, 1)
	f += if look.Magnitude > 0.05 then look.Unit * 22 else V(0, 0, 0)
	box.CFrame = CF(f.X, f.Y + 34, f.Z)
	near.CFrame = CF(f.X, f.Y + 9, f.Z)
	low.CFrame = CF(f.X, f.Y - 1.5, f.Z)
end
function Weather.clear()
	for k in table.clone(on) do on[k] = nil end
	Weather.id = nil
	for i = #list, 1, -1 do
		list[i].e:Destroy()
		table.remove(list, i)
	end
	if rainLoop and Ctl.Audio then Ctl.Audio.stop(rainLoop, 1) end
	rainLoop, bolt = nil, 0
end
return Weather
