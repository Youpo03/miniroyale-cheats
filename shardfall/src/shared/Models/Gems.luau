--!nonstrict
--[[ Самоцветы на предметах: форма по огранке, цвет по виду, и сияние оружия по лучшему камню. ]]
local Kit = require(script.Parent.Kit)
local Data = require(script.Parent.Parent.Data)
local M = Enum.Material
local V = Vector3.new
local Gems = {}

local CUT = { "Jewel_04", "Jewel_04", "Jewel_06", "Jewel_02", "Jewel_03", "Jewel_07", "Jewel_01", "Jewel_05" }
local DARK = { onyx = "2c2838" }

function Gems.parse(id: string?): (string?, number)
	if not id or id == "" then return nil, 0 end
	local k, c = string.match(id, "^([%a_]+):(%d+)$")
	return k, tonumber(c) or 0
end
--- Цвет камня.
function Gems.color(kind: string): Color3 return Kit.hex(DARK[kind] or Data.gems[kind].color) end

--[[ Камень в точке cf (его ось Y — «наружу»), размер s в стадах. Возвращает деталь. ]]
function Gems.stone(parent, id: string, cf: CFrame, s: number, o)
	local kind, cut = Gems.parse(id)
	if not kind or not Data.gems[kind] then return nil end
	local c = Gems.color(kind)
	local mesh = CUT[cut] or CUT[1]
	local z = Kit.size(mesh)
	local k = s / math.max(z.X, z.Y, z.Z)
	local opt = { size = z * k, color = if cut >= 7 then Kit.shade(c, 0.12) else c, mat = if cut >= 7 then M.Neon elseif cut >= 5 then M.Glass else M.SmoothPlastic, shadow = false, refl = if cut < 5 then 0.12 else nil, name = "Gem" }
	return Kit.mesh(parent, mesh, cf, opt)
end
--- Пустое гнездо.
function Gems.empty(parent, cf: CFrame, s: number)
	Kit.part(parent, V(0.06, s, s), cf * CFrame.Angles(0, 0, math.rad(90)), "1a1820", M.Metal, { shape = "Cylinder", shadow = false, name = "Socket" })
end

--- Частицы стихии камня вдоль детали (клинок, древко, наплечник). k — сила 0..1.
local FX = {
	ruby = { tex = "fire", colors = { "ffc050", "ff3a1a" }, size = { 0.5, 0.08 }, tr = { 0.3, 1 }, life = { 0.35, 0.6 }, rate = 20, speed = { 0.6, 1.6 }, spread = 20, acc = { 0, 4, 0 } },
	sapphire = { tex = "smoke", colors = { "e0f4ff", "7ab8ff" }, size = { 0.35, 0.9 }, tr = { 0.72, 1 }, life = { 0.7, 1.1 }, rate = 11, speed = { 0.2, 0.6 }, spread = 60, acc = { 0, -2, 0 }, light = 0.5 },
	topaz = { tex = "spark", colors = { "fff6c0", "ffd23f" }, size = { 0.34, 0 }, tr = { 0, 0.4 }, life = { 0.12, 0.28 }, rate = 26, speed = { 2, 5 }, spread = 180 },
	emerald = { tex = "glow", colors = { "a0ffb0", "35d068" }, size = { 0.26, 0.05 }, tr = { 0.25, 1 }, life = { 0.5, 0.9 }, rate = 13, speed = { 0, 0.5 }, spread = 30, acc = { 0, -8, 0 } },
	amethyst = { tex = "smoke", colors = { "d8a0ff", "7a2ad0" }, size = { 0.3, 0.8 }, tr = { 0.6, 1 }, life = { 0.6, 1 }, rate = 13, speed = { 0.3, 0.9 }, spread = 90, light = 0.7 },
	diamond = { tex = "spark", color = "ffffff", size = { { 0, 0 }, { 0.4, 0.6 }, { 1, 0 } }, tr = { 0, 0 }, life = { 0.3, 0.6 }, rate = 9, speed = 0, spread = 0 },
	onyx = { tex = "smoke", colors = { "3a3448", "0c0a14" }, size = { 0.35, 0.9 }, tr = { 0.45, 1 }, life = { 0.6, 1.1 }, rate = 14, speed = { 0.3, 0.8 }, spread = 60, acc = { 0, 1.5, 0 }, light = 0 },
	opal = { tex = "spark", colors = { "ffb8e6", "8af0ff" }, size = { { 0, 0.1 }, { 0.5, 0.45 }, { 1, 0 } }, tr = { 0.1, 0.6 }, life = { 0.5, 0.9 }, rate = 13, speed = { 0.2, 0.8 }, spread = 180 },
	moonstone = { tex = "glow", colors = { "ffffff", "9ad0ff" }, size = { 0.5, 0.1 }, tr = { 0.55, 1 }, life = { 0.8, 1.4 }, rate = 8, speed = { 0.2, 0.5 }, spread = 180 },
	amber = { tex = "ember", colors = { "ffd890", "ff8a1a" }, size = { 0.5, 0.05 }, tr = { 0.1, 0.8 }, life = { 0.5, 1 }, rate = 13, speed = { 0.6, 1.6 }, spread = 60, acc = { 0, 2, 0 } },
}
Gems.FX = FX
function Gems.aura(part, kind: string, k: number, s: number?)
	local f = FX[kind]
	if not f then return nil end
	local o = table.clone(f)
	o.rate = f.rate * k
	o.name = "GemFx"
	if s and s ~= 1 then
		o.size = {}
		for i, v in f.size do o.size[i] = if type(v) == "table" then { v[1], v[2] * s } else v * s end
	end
	return Kit.emitter(part, o)
end
return Gems
