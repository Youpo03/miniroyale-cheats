--!nonstrict
--[[ Постройки и предметы открытого мира. Что и где стоит — в Game/Layout, как выглядит — здесь.
Landmarks.build(parent, предмет, y) → Model. Каждый строитель: B[тип](m, cf, o, rng) — cf на земле, лицом −Z, размеры при s = 1.
Landmarks.sections() — список всего, что стоит в мире: по нему tools/bake_world собирает assets/World.rbxm. После правок здесь запусти lune run tools/bake_world.
Чтобы добавить новый вид: напишите строитель, размеры преграды — в Layout.SHAPE. ]]
local Data = require(script.Parent.Parent.Data)
local Layout = require(script.Parent.Parent.Game.Layout)
local WorldMap = require(script.Parent.Parent.Game.WorldMap)
local Rng = require(script.Parent.Parent.Core.Rng)
local Build = require(script.Parent.Build)
local Flora = require(script.Parent.Flora)
local Kit = require(script.Parent.Kit)

local M = Enum.Material
local NEON = M.Neon
local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local pi, sin, cos = math.pi, math.sin, math.cos
local shade = Kit.shade
local P, X, bar, tri, cone, cyl, ball = Build.P, Build.X, Build.bar, Build.tri, Build.cone, Build.cyl, Build.ball
local L = {}
local B = {}
L.B = B
local function spin(cf: CFrame, deg: number): CFrame return cf * A(0, rad(deg), 0) end
local function flora(kind: string) return function(m, cf, o, rng) Flora.put(m, kind, cf, 1, o.v2 or rng:int(1, 40)) end end
--- Светящийся кристалл с основанием.
local function gem(m, cf, color, h: number, mat)
	return Kit.mesh(m, "Gem_02", cf * CF(0, h / 2, 0), { size = V(h * 0.4, h, h * 0.34), color = color, mat = mat or NEON })
end
local function ringOf(n: number, r: number, f) for i = 0, n - 1 do local a = i * 2 * pi / n f(CF(sin(a) * r, 0, cos(a) * r) * A(0, a, 0), i, a) end end

---------------------------------------------------------------- город
function B.hearth(m, cf)
	for i, q in { { 9.4, 0.9, "9a9184" }, { 7.8, 1.7, "a89e90" }, { 6.2, 2.5, "b8ae9e" } } do cyl(m, cf, q[1], q[2], q[3], M.Slate) end
	Build.cyl(m, cf * CF(0, 1.72, 0), 7.2, 0.12, "ffb050", NEON, { tr = 0.35, shadow = false })
	Kit.mesh(m, "Stone_Vessel_01", cf * CF(0, 6.4, 0), { size = V(11.5, 8, 11.5), color = "6a5f58", mat = M.Slate })
	cyl(m, cf * CF(0, 9.9, 0), 4.6, 0.5, "ff8a2a", NEON, { shadow = false })
	for i = 0, 7 do
		local a = i * pi / 4 + pi / 8
		local c = cf * CF(sin(a) * 7.4, 1.7, cos(a) * 7.4) * A(0, a, 0)
		P(m, 0.9, 5.2, 0.9, c * CF(0, 2.6, 0), "8a8074", M.Slate)
		Kit.mesh(m, "Gem_02", c * CF(0, 6, 0), { size = V(0.8, 1.6, 0.7), color = Data.regions[({ "forest", "swamp", "canyon", "ice", "ash", "isles", "town", "town" })[i + 1]].color, mat = NEON, name = "Float" })
	end
	-- сердце пламени и парящие осколки
	Kit.mesh(m, "Gem_Large_01", cf * CF(0, 13.4, 0), { size = V(3.4, 6.4, 3.2), color = "ffe2a0", mat = NEON, name = "Float" })
	for i = 0, 5 do Kit.mesh(m, "Gem_02", cf * A(0, i * pi / 3, 0) * CF(0, 14 + i % 3 * 1.8, -4.4) * A(0.3, 0, 0.3), { size = V(0.7, 1.7, 0.6), color = "ffc060", mat = NEON, name = "Float" }) end
	Kit.flame(m, cf * CF(0, 10.4, 0), 4.6, "ff9a3a", { range = 60, brightness = 2.2, rate = 22 })
	ringOf(4, 12.2, function(c) X(m, "Brazier_01", cf * c, { size = V(2.6, 1.8, 2.4), color = "4a4440", mat = M.Metal }) Kit.flame(m, cf * c * CF(0, 1.9, 0), 0.9, "ffa040", { range = 14, brightness = 0.9 }) end)
end
function B.house(m, cf, o, rng)
	Build.house(m, cf, o)
	-- мелочи у стены
	local w, d = o.w or 14, o.d or 12
	if o.v == "jewel" then for s = -1, 1, 2 do Kit.mesh(m, "Gem_Large_01", cf * CF(s * (w / 2 - 1), 1.6, -d / 2 - 2), { size = V(1.8, 3, 1.8), color = if s < 0 then "ff6a9a" else "6ac8ff", mat = NEON }) end
	elseif o.v == "alchemy" then X(m, "Cauldron_01", cf * CF(w / 2 - 1, 0, -d / 2 - 2.6), { s = 1.1, color = "3a3a40", mat = M.Metal }) cyl(m, cf * CF(w / 2 - 1, 2.2, -d / 2 - 2.6), 1.2, 0.2, "8aff6a", NEON) X(m, "Mushroom_Giant_04", cf * CF(-w / 2 + 0.6, 0, -d / 2 - 2), { s = 0.8 })
	else
		local s = if rng:chance(0.5) then 1 else -1
		X(m, rng:pick({ "Barrel_01", "Crate_Wood_02", "Plant_Bush_01", "Flowers_02" }), cf * CF(s * w * 0.36, 0.2, -d / 2 - 1.9), { s = 0.8, tint = "a8f070" })
		if o.moss then X(m, "Moss_Patch_01", cf * CF(-w / 2, 6, 0), { s = 1, tint = "90d060" }) end
	end
end
function B.lamp(m, cf, o)
	local reg = o.v
	local c = if reg == "swamp" then "9aff9a" elseif reg == "ice" then "a8d8ff" elseif reg == "ash" then "ff8a4a" else "ffc870"
	cyl(m, cf, 0.7, 0.7, "6a655e", M.Slate)
	P(m, 0.45, 8.6, 0.45, cf * CF(0, 4.6, 0), "3e3228", M.Wood)
	bar(m, cf, V(0, 8.2, 0), V(0, 8.8, -1.8), 0.3, "3e3228", M.Wood)
	bar(m, cf, V(0, 6.9, 0), V(0, 8.4, -1.1), 0.22, "3e3228", M.Wood)
	Build.lamp(m, cf * CF(0, 7.5, -1.7), c, 18, 1)
end
function B.bench(m, cf) X(m, "Bench_01", cf) end
function B.smithy(m, cf)
	Build.house(m, cf * CF(0, 0, 3), { w = 16, d = 8, h = 9, roof = "5a4a44", wall = "b8a888", stone = "8a8078", rh = 4.5 })
	-- навес с горном
	for _, x in { -8, 8 } do P(m, 0.8, 8.4, 0.8, cf * CF(x, 4.2, -7), "4a3626", M.Wood) bar(m, cf, V(x, 6.2, -7), V(x, 8.2, -4.6), 0.5, "4a3626", M.Wood) end
	for i = 0, 3 do P(m, 18, 0.4, 2.5, cf * CF(0, 10.2 - i * 0.55, -2.2 - i * 1.9) * A(-0.24, 0, 0), shade("5a4a44", if i % 2 == 0 then 0.06 else -0.04), M.RoofShingles) end
	X(m, "Forge_FirePit_01", cf * CF(-4.4, 0, -4.4), { size = V(5, 2.6, 5) })
	Kit.flame(m, cf * CF(-4.4, 2.3, -4.4), 1.5, "ff7a2a", { range = 22, brightness = 1.8 })
	P(m, 2.6, 12, 2.6, cf * CF(-6.4, 7, 0.6), "6a5a52", M.Brick) Build.smoke(m, cf * CF(-6.4, 16, 0.6), 1.3, "6a625c")
	B.anvil(m, cf * CF(1.6, 0, -5) * A(0, 0.5, 0)) B.weaponrack(m, cf * CF(5.6, 0, -2.2))
	X(m, "Barrel_01", cf * CF(-0.8, 0, -2.2), { s = 0.85 }) Build.sign(m, cf * CF(8.2, 7.4, -7), "sword")
end
function B.anvil(m, cf)
	cyl(m, cf, 1.1, 1.5, "5a4028", M.Wood)
	P(m, 1.1, 0.5, 1.6, cf * CF(0, 1.75, 0), "4a4e56", M.Metal) P(m, 0.7, 0.6, 1.1, cf * CF(0, 2.2, 0), "4a4e56", M.Metal) P(m, 1, 0.6, 2.4, cf * CF(0, 2.75, 0), "5a5e68", M.Metal)
	Kit.mesh(m, "Rock_Spike_01", cf * CF(0, 2.75, -1.7) * A(-pi / 2, 0, 0), { size = V(0.7, 1.4, 0.5), color = "5a5e68", mat = M.Metal })
	Kit.mesh(m, "Hammer_Small_01", cf * CF(0.1, 3.15, 0.3) * A(0, 0.4, pi / 2), { size = V(0.5, 2.2, 0.9) })
end
function B.weaponrack(m, cf) X(m, "WeaponRack_01", cf) for i, n in { "Straightsword_01", "Spear_01", "Axe_01" } do Kit.mesh(m, n, cf * CF(-1.8 + i * 1.1, 2.4, -0.6) * A(-0.14, 0, pi), { s = 0.8 }) end end
function B.tower(m, cf)
	Build.round(m, cf, 7.6, 30, "b0a8b8", M.Limestone, { bands = { 9, 19 }, roof = "3a4a8a", rh = 15, n = 12 })
	for i, y in { 5.5, 14, 24, 14, 24 } do Build.window(m, cf * A(0, i * 1.25 - 2.4, 0) * CF(0, y, -7.6), 1.8, 3.2, "4a3a5a", "b8a0ff") end
	X(m, "Door_Frame_Round_01", cf * CF(0, 0, -7.4), { size = V(6, 8.4, 2), color = "8a8094", mat = M.Slate }) Kit.mesh(m, "Door_01", cf * CF(0, 3.4, -7.9), { size = V(3.6, 6.4, 0.6), color = "5a3a7a", mat = M.WoodPlanks })
	-- балкон с телескопом
	P(m, 6, 0.6, 4, cf * CF(0, 18.6, -9), "8a8094", M.Slate) for _, x in { -2.8, 2.8 } do P(m, 0.4, 2, 4, cf * CF(x, 19.8, -9), "6a5a7a", M.Wood) end
	bar(m, cf, V(0, 20.4, -9), V(0.6, 23, -12.4), 0.9, "d8b050", M.Metal) P(m, 0.4, 2, 0.4, cf * CF(0, 19.7, -9), "5a4a34", M.Metal)
	for i = 0, 4 do Kit.mesh(m, "Book_01", cf * A(0, i * 1.26, 0) * CF(0, 11 + i % 2 * 2.4, -10.4) * A(0.4, 0.3, 0.2), { size = V(0.5, 1.6, 1.2), color = ({ "a03a3a", "3a6aa0", "3a8a5a", "a0803a", "7a3aa0" })[i + 1], mat = M.Leather, name = "Float" }) end
	Kit.mesh(m, "Gem_Large_01", cf * CF(0, 49.5, 0), { size = V(1.8, 3.4, 1.8), color = "b0a0ff", mat = NEON, name = "Float" }) Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 49.5, 0), "ffffff", nil, { tr = 1 }), "a090ff", 30, 1.4)
	Build.sign(m, cf * CF(-4.2, 8, -7.2), "book")
end
function B.bank(m, cf)
	local c, k = "a89e8e", "8a8074"
	P(m, 18.4, 1.4, 14, cf * CF(0, 0.7, 0), k, M.Cobblestone) P(m, 16.5, 11, 11.4, cf * CF(0, 6.9, 0.8), c, M.Limestone)
	P(m, 18, 1.2, 13.4, cf * CF(0, 12.8, 0), k, M.Slate) Build.gable(m, cf * CF(0, 13.4, 0), 17, 12.6, 5, "4a5a52", c, { wmat = M.Limestone, over = 0.9 })
	for _, x in { -7, -3.4, 3.4, 7 } do X(m, "Pillar_Square_02", cf * CF(x, 1.4, -5.8), { size = V(1.9, 10.9, 1.9), color = "b8ae9e", mat = M.Limestone }) end
	Kit.mesh(m, "Door_Metal_01", cf * CF(0, 5, -5.1), { size = V(5, 7.2, 0.8), color = "5a5e68", mat = M.Metal }) P(m, 6.2, 8.4, 0.5, cf * CF(0, 5.4, -4.9), "d0a848", M.Metal)
	for _, x in { -1, 0, 1 } do ball(m, cf * CF(x * 1.4, 7.6, -5.6), 0.3, "ffd860", M.Foil) end
	P(m, 0.6, 3.4, 3.4, cf * CF(0, 15.8, -6.9) * A(0, pi / 2, 0), "ffcf4a", M.Foil, { shape = "Cylinder" }) Kit.mesh(m, "Gem_02", cf * CF(0, 15.8, -7.3), { size = V(1, 1.8, 0.4), color = "fff0b0", mat = NEON })
	for s = -1, 1, 2 do Build.lamp(m, cf * CF(s * 5.2, 7.6, -6.9)) X(m, "Chest_02", cf * CF(s * 8.2, 0, -8.4) * A(0, s * 0.4, 0), { size = V(3, 1.4, 1.8), color = "7a5230", mat = M.Wood }) X(m, "Chest_02_lid", cf * CF(s * 8.2, 1.4, -8.4) * A(0, s * 0.4, 0), { size = V(3.1, 1.1, 1.9), color = "8a6238", mat = M.Wood }) end
	P(m, 7, 0.5, 2.6, cf * CF(0, 0.9, -7.8), k, M.Slate)
end
function B.guildhall(m, cf)
	Build.house(m, cf, { w = 29, d = 17, h = 10, f = 2, stone = "9a9286", roof = "7a3434", wall = "e6dcc4", rh = 10.5, door = 6, chimney = true, light = 18 })
	-- портал, знамёна, башенки
	P(m, 11, 13.4, 1.6, cf * CF(0, 6.7, -9.2), "a89e90", M.Limestone) P(m, 7.4, 9.6, 1.8, cf * CF(0, 4.8, -9.3), "3a2a20", M.WoodPlanks)
	for s = -1, 1, 2 do
		Kit.mesh(m, "Door_Large_Wood_01", cf * CF(s * 1.8, 5, -10.2) * A(0, if s < 0 then 0 else pi, 0), { size = V(3.5, 9.4, 1.4), color = "6a4426", mat = M.WoodPlanks })
		Build.banner(m, cf * CF(s * 9.6, 9.6, -10), "a03a30", 12, "ffd070", true)
		Build.round(m, cf * CF(s * 15, 0, -8.4), 2.6, 22, "9a9286", M.Cobblestone, { roof = "7a3434", rh = 7, n = 8, bands = { 11.4 } })
		X(m, "Statue_02", spin(cf, 0) * CF(s * 7.6, 1.8, -13), { s = 0.7, color = "b8b0a2", mat = M.Limestone }) P(m, 4, 1.8, 4, cf * CF(s * 7.6, 0.9, -13), "8a8478", M.Slate)
		X(m, "Brazier_01", cf * CF(s * 4.6, 0, -12), { size = V(2.4, 1.8, 2.2), color = "4a4440", mat = M.Metal }) Kit.flame(m, cf * CF(s * 4.6, 1.9, -12), 0.9, "ffb050", { range = 16, brightness = 1 })
	end
	Kit.mesh(m, "Shield_Ornate_01", cf * CF(0, 16, -10.4), { size = V(3.6, 5.4, 0.7) }) for s = -1, 1, 2 do Kit.mesh(m, "GreatSword_01", cf * CF(0, 16, -10.2) * A(0, 0, s * 0.8), { size = V(0.4, 9, 1.4) }) end
end
function B.inn(m, cf)
	Build.house(m, cf * CF(0, 0, 1), { w = 23, d = 14, h = 8.6, f = 2, roof = "8a6a34", wall = "ecdcb8", rh = 8, chimney = true, sign = "mug", door = 4.6, light = 20 })
	P(m, 12, 0.5, 5, cf * CF(4, 10.4, -8.6), "5a4028", M.WoodPlanks) for i = 0, 5 do P(m, 0.3, 2, 0.3, cf * CF(-1.6 + i * 2.2, 11.6, -10.9), "4a3626", M.Wood) end P(m, 12, 0.35, 0.4, cf * CF(4, 12.7, -10.9), "4a3626", M.Wood)
	for _, x in { -1.6, 9.6 } do P(m, 0.6, 10.2, 0.6, cf * CF(x, 5.1, -10.8), "4a3626", M.Wood) end
	for i, q in { { 8.4, -14.6 }, { -9, -13.6 } } do
		X(m, "Table_Round_01", cf * CF(q[1], 0, q[2]), { s = 0.85 }) for j = 0, 2 do X(m, "Stool_01", cf * CF(q[1], 0, q[2]) * A(0, j * 2.1 + i, 0) * CF(0, 0, -3), { s = 0.8 }) end
		Kit.mesh(m, "Candles_02", cf * CF(q[1], 3.2, q[2]), { s = 0.8 })
	end
	for i = 0, 4 do Kit.mesh(m, "GlowingOrb_05", cf * CF(-10 + i * 5, 9.4 - i % 2 * 0.4, -7.2), { size = V(0.8, 1, 0.8), color = ({ "ffb050", "ff7a5a", "ffd870" })[i % 3 + 1], mat = NEON }) end
	X(m, "Barrel_Large_01", cf * CF(-14.5, 0, -2) * A(0, pi / 2, 0), { s = 0.8 })
end
function B.abyssgate(m, cf)
	for i = 0, 2 do P(m, 26 - i * 3, 0.8, 12 - i * 2.4, cf * CF(0, 0.4 + i * 0.8, 1), shade("4a4456", i * 0.05), M.Slate) end
	X(m, "Door_Large_Frame_01", cf * CF(0, 2.2, 2), { size = V(21, 21, 5.5), color = "3a3448", mat = M.Slate })
	Kit.mesh(m, "GlowingOrb_05", cf * CF(0, 9.6, 2), { size = V(12.4, 15, 0.7), color = "7a3aff", mat = NEON, tr = 0.12, name = "Abyss" }) Kit.mesh(m, "GlowingOrb_05", cf * CF(0, 9.6, 1.7), { size = V(8, 10, 0.8), color = "1a0a3a", mat = NEON, name = "Abyss" })
	local e = P(m, 10, 12, 0.4, cf * CF(0, 9.6, 1.4), "ffffff", nil, { tr = 1, shadow = false }) Kit.emitter(e, { tex = "glow", colors = { "a060ff", "5a2aff" }, size = { 1.2, 0.2 }, life = { 1.4, 2.6 }, rate = 16, speed = { 1, 3 }, spread = 30, dir = "Front" }) Kit.light(e, "8a4aff", 34, 1.8)
	for s = -1, 1, 2 do X(m, "Obelisk_02", cf * CF(s * 13.4, 0, -1), { size = V(3.4, 14, 4.4), color = "3e384e", mat = M.Slate }) gem(m, cf * CF(s * 13.4, 14.4, -1), "b070ff", 3.2).Name = "Float" for i = 0, 2 do P(m, 0.3, 1.6, 0.8, cf * CF(s * 13.4 - s * 1.75, 4 + i * 3, -1.4), "a060ff", NEON) end end
	Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 21.4, -1), { size = V(5, 4.6, 6), color = "d0c8d8" })
end
function B.pen(m, cf)
	ringOf(9, 9, function(c, i) if i ~= 5 and i ~= 4 then X(m, "Prop_Fence_01", cf * c, { size = V(6.4, 3, 0.7) }) end end)
	Build.gable(m, cf * CF(4, 3, 4), 5, 5, 2.2, "8a5a3a", "b89a6a", { over = 0.6, row = 1.6 }) P(m, 5, 3, 4.6, cf * CF(4, 1.5, 4), "a8885a", M.WoodPlanks) P(m, 2, 2.2, 0.4, cf * CF(4, 1.1, 1.6), "2a201a", M.Slate)
	B.hay(m, cf * CF(-4.4, 0, 4)) for i, c in { "d05a4a", "4a8ad0", "e0b040" } do cyl(m, cf * CF(-3 + i * 1.7, 0, -1), 0.7, 0.4, c, M.SmoothPlastic) end ball(m, cf * CF(-2, 0.6, 2), 0.6, "ff6a4a", M.SmoothPlastic)
end
function B.stall(m, cf, o)
	local c, v = o.color or "c04a3a", o.v or 1
	for _, x in { -3.8, 3.8 } do P(m, 0.4, 7.6, 0.4, cf * CF(x, 3.8, -1.9), "5a4028", M.Wood) P(m, 0.4, 8.8, 0.4, cf * CF(x, 4.4, 1.9), "5a4028", M.Wood) end
	for i = 0, 5 do P(m, 1.52, 0.2, 5.6, cf * CF(-3.8 + i * 1.52, 8.3, 0) * A(0.24, 0, 0), if i % 2 == 0 then c else "f0e6d4", M.Fabric) P(m, 1.52, 0.9, 0.15, cf * CF(-3.8 + i * 1.52, 7.2, -2.75), if i % 2 == 0 then c else "f0e6d4", M.Fabric) end
	P(m, 8.2, 2.6, 2, cf * CF(0, 1.3, -1.3), "7a5a38", M.WoodPlanks) P(m, 8.6, 0.3, 2.6, cf * CF(0, 2.75, -1.3), "8a6a44", M.WoodPlanks)
	for i = -3, 3 do
		local q = cf * CF(i * 1.15, 2.9, -1.3)
		if v == 1 then for j = 0, 2 do ball(m, q * CF(j % 2 * 0.5 - 0.2, 0.35, j * 0.5 - 0.5), 0.36, ({ "d04030", "e0a030", "6aa03a", "c06090" })[(i + 3) % 4 + 1], M.SmoothPlastic) end
		elseif v == 2 then Kit.mesh(m, "Potion_0" .. (i % 5 + 1), q * CF(0, 0.6, 0), { s = 1.6, color = ({ "ff5a5a", "5a9aff", "6ae08a", "ffc84a", "c07aff" })[i % 5 + 1], mat = M.Glass, tr = 0.1 })
		elseif v == 3 then P(m, 0.8, 0.8, 2, q * CF(0, 0.4, 0) * A(0, pi / 2, 0), ({ "b03a4a", "3a6ab0", "d0a040", "4a8a5a" })[(i + 3) % 4 + 1], M.Fabric, { shape = "Cylinder" })
		else Kit.mesh(m, "Vase_0" .. (i % 6 + 1), q * CF(0, 0.6, 0), { s = 0.5 }) end
	end
	X(m, "Crate_Wood_02", cf * CF(3, 0, 1.6), { s = 0.6 })
end
function B.wagon(m, cf, o)
	P(m, 4.4, 0.4, 8, cf * CF(0, 2.6, 0), "6a4a2c", M.WoodPlanks) for _, x in { -2.2, 2.2 } do P(m, 0.3, 1.6, 8, cf * CF(x, 3.4, 0), "7a5634", M.WoodPlanks) end
	for _, x in { -2.7, 2.7 } do for _, z in { -2.6, 2.6 } do local c = cf * CF(x, 1.6, z) Kit.part(m, V(0.4, 3.2, 3.2), c, "4a3220", M.Wood, { shape = "Cylinder" }) Kit.part(m, V(0.5, 2.4, 2.4), c, "8a6a42", M.WoodPlanks, { shape = "Cylinder" }) Kit.part(m, V(0.8, 0.8, 0.8), c, "3a2a1c", M.Metal, { shape = "Cylinder" }) end end
	local cl = o.color or "e0d4b8"
	for i = 0, 4 do local a = -pi / 2 + (i + 0.5) * pi / 5 P(m, 0.2, 1.75, 7.4, cf * CF(sin(a) * 2.3, 4.2 + cos(a) * 2.9, 0) * A(0, 0, pi / 2 - a + pi / 2 - pi / 2), cl, M.Fabric) end
	bar(m, cf, V(-0.9, 2.4, -4), V(-0.7, 1.4, -8), 0.35, "5a4028", M.Wood) bar(m, cf, V(0.9, 2.4, -4), V(0.7, 1.4, -8), 0.35, "5a4028", M.Wood)
end
function B.crates(m, cf, o, rng) X(m, "Crate_Wood_01", cf, { s = 0.8 }) X(m, "Crate_Wood_03", cf * CF(3, 0, 0.6) * A(0, 0.4, 0), { s = 0.72 }) X(m, if o.v == 2 then "Crate_Rocks_01" else "Crate_Wood_02", cf * CF(0.5, 3.05, 0.2) * A(0, 0.5, 0), { s = 0.62 }) if rng:chance(0.5) then X(m, "Barrel_01", cf * CF(-0.6, 0, -3), { s = 0.85 }) end end
function B.barrels(m, cf, _, rng) X(m, "Barrel_01", cf) X(m, "Barrel_03", cf * CF(2.8, 0, 0.6)) if rng:chance(0.6) then X(m, "Barrel_02", cf * CF(0.8, 0, -3) * A(0, 0.5, 0)) end end
function B.fence(m, cf, o, rng)
	local l = o.len or 10
	if o.broken and rng:chance(0.35) then X(m, "Prop_Fence_02", cf * CF(0, -0.4, 0) * A(0.5, 0, 0.08), { size = V(l * 0.8, 2.6, 0.5) }) else X(m, "Prop_Fence_01", cf, { size = V(l, 3.6, 0.8) }) end
end
function B.hay(m, cf) for i, q in { { 0, 0, 0 }, { 2.6, 0.4, 0 }, { 1.2, 0.2, 2.1 } } do P(m, 2.5, 1.9, 2.5, cf * CF(q[1], if i == 3 then 2.8 else 0.95, if i == 3 then 0 else q[3]) * A(0, q[2], 0), shade("d8b456", i * 0.04 - 0.06), M.Grass) end Kit.mesh(m, "Goblin_Spear_01", cf * CF(-1.6, 3, 0) * A(0.15, 0, -0.2), { s = 0.9 }) end
function B.well(m, cf, o)
	ringOf(8, 2.3, function(c, i) P(m, 2, 2.6 - (if o.broken and i % 3 == 0 then 1.2 else 0), 0.9, cf * c * CF(0, 1.2, 0), shade("8a8478", i % 2 * 0.08 - 0.04), M.Cobblestone) end)
	cyl(m, cf, 1.9, 0.7, if o.broken then "2a2622" else "2a6a8a", if o.broken then M.Slate else M.Glass)
	for _, x in { -2.3, 2.3 } do P(m, 0.45, 6.4, 0.45, cf * CF(x, 3.6, 0) * A(0, 0, if o.broken then x * 0.05 else 0), "5a4028", M.Wood) end
	if not o.broken then Build.gable(m, cf * CF(0, 6.4, 0), 4.6, 4.4, 1.8, "8a4a34", nil, { over = 0.5, row = 1.5 }) P(m, 4.6, 0.4, 0.4, cf * CF(0, 5.6, 0), "4a3424", M.Wood) P(m, 0.1, 2, 0.1, cf * CF(0.4, 4.6, 0), "c8b890", M.Fabric) cyl(m, cf * CF(0.4, 2.9, 0), 0.6, 0.9, "6a4a2c", M.WoodPlanks) end
end
function B.board(m, cf)
	for _, x in { -2.6, 2.6 } do P(m, 0.5, 6.4, 0.5, cf * CF(x, 3.2, 0), "4a3424", M.Wood) end P(m, 5.6, 3.6, 0.3, cf * CF(0, 4, 0), "7a5a38", M.WoodPlanks)
	Build.gable(m, cf * CF(0, 6.1, 0), 5.8, 1.8, 0.9, "6a4030", nil, { over = 0.4, row = 1.2 })
	for i, q in { { -1.7, 4.7, 0.05, "f0e4c4" }, { 0, 4.3, -0.04, "e8d8b0" }, { 1.6, 4.8, 0.08, "f4ead0" }, { -0.9, 3.1, -0.06, "e4d4a8" }, { 1.3, 3.2, 0.03, "f0e0b8" } } do P(m, 1.2, if i == 2 then 1.6 else 1.1, 0.08, cf * CF(q[1], q[2], -0.2) * A(0, 0, q[3]), q[4], M.SmoothPlastic) ball(m, cf * CF(q[1], q[2] + 0.4, -0.28), 0.09, "c03a30", M.SmoothPlastic) end
end
function B.statue(m, cf, o) P(m, 5, 0.8, 5, cf * CF(0, 0.4, 0), "8a8478", M.Slate) P(m, 3.8, 2.2, 3.8, cf * CF(0, 1.9, 0), "a09888", M.Limestone) X(m, if o.v == 2 then "Statue_04" else "Statue_03", cf * CF(0, 3, 0) * A(0, 0, 0), { s = 0.85, color = "b4ac9c", mat = M.Limestone }) end
function B.flowerbed(m, cf) P(m, 4, 0.7, 4, cf * CF(0, 0.35, 0), "8a8478", M.Slate) P(m, 3.3, 0.3, 3.3, cf * CF(0, 0.7, 0), "4a3626", M.Ground) X(m, "Plant_Hedge_Bush_02", cf * CF(0, 0.7, 0), { s = 0.8, tint = "a0f060" }) for i, n in { "Flowers_01", "PurpleFlower", "Plant_Flowers_01", "Flowers_01" } do X(m, n, cf * CF((i - 2.5) * 0.9, 0.75, if i % 2 == 0 then -1.2 else 1.1), { s = 0.6 }) end end
function B.townwall(m, cf, o)
	local l = o.len or 18
	P(m, l, 12, 3, cf * CF(0, 6, 0), "958c7e", M.Cobblestone) P(m, l, 1.6, 4, cf * CF(0, 0.8, 0), "7a7266", M.Slate) P(m, l, 0.8, 4.6, cf * CF(0, 12.2, 0), "7a7266", M.Slate)
	for i = 0, 3 do P(m, l / 7, 2, 1.1, cf * CF(-l / 2 + l / 8 + i * l / 4, 13.6, 1.7), "8c8375", M.Cobblestone) end
end
function B.walltower(m, cf) Build.round(m, cf, 4.6, 18, "8f8678", M.Cobblestone, { roof = "7a3a30", rh = 8, n = 10, bands = { 12 } }) Build.window(m, cf * CF(0, 14.6, -4.6), 1.3, 2.4, "4a3626") bar(m, cf, V(0, 26, 0), V(0, 30.4, 0), 0.2, "5a4330", M.Wood) tri(m, cf * V(0, 30.2, 0), cf * V(0, 28, 0), cf * V(3.6, 29, 0.4), 0.12, "d0a030", M.Fabric) end
function B.gatehouse(m, cf)
	for s = -1, 1, 2 do
		Build.round(m, cf * CF(s * 13, 0, 0), 4.8, 21, "8f8678", M.Cobblestone, { roof = "7a3a30", rh = 9, n = 10, bands = { 13 } })
		Build.banner(m, cf * CF(s * 13, 6.5, -5.1), "a03a30", 11, "ffd070", true) X(m, "Torch_Ornate_02", cf * CF(s * 8.4, 6, -2.4), { s = 1 }) Kit.flame(m, cf * CF(s * 8.4, 9.4, -2.8), 0.9, "ffa040", { range = 18, brightness = 1.1 })
	end
	P(m, 18, 5, 5, cf * CF(0, 15, 0), "958c7e", M.Cobblestone) P(m, 18, 0.8, 6, cf * CF(0, 17.8, 0), "7a7266", M.Slate) for i = 0, 4 do P(m, 2, 1.8, 1, cf * CF(-7.2 + i * 3.6, 19, -2.6), "8c8375", M.Cobblestone) end
	Kit.mesh(m, "Portcullis_01", cf * CF(0, 14.2, 0), { size = V(16, 7, 0.9), color = "4a4a50", mat = M.CorrodedMetal })
	Kit.mesh(m, "Shield_Heater_02", cf * CF(0, 15.3, -2.9), { size = V(2.8, 4, 0.6) })
end
B.bush, B.flowers, B.fern, B.reeds, B.glowplant, B.obsidian, B.icespike, B.bones, B.mushroom = flora("bush"), flora("flowers"), flora("fern"), flora("reeds"), flora("glowplant"), flora("obsidian"), flora("ice_spike"), flora("bones"), flora("mushroom_big")
function B.tree(m, cf, o, rng) Flora.put(m, o.v or "tree_round", cf, 1.15, rng:int(1, 40)) end
function B.spire(m, cf, _, rng) Flora.put(m, "spire", cf, 1.4, rng:int(1, 9)) end
local ROCK = { ash = "rock_ash", sand = "rock_red", ice = "rock_snow", void = "rock_isle", swamp = "rock" }
function B.rock(m, cf, o, rng) Flora.put(m, ROCK[o.v] or "rock", cf, 0.95, rng:int(1, 40)) end
local STONE = { ash = { "4a403e", M.Basalt }, sand = { "c08a54", M.Sandstone }, ice = { "a8c4d8", M.Glacier }, void = { "4e4670", M.Slate }, tomb = { "c8a468", M.Sandstone }, swamp = { "6a7260", M.Slate }, goblin = { "7a6a54", M.Slate } }
local function stone(v) local q = STONE[v] return if q then q[1] else "8f887c", if q then q[2] else M.Slate end
function B.bigrock(m, cf, o, rng) local c, mat = stone(o.v) X(m, rng:pick({ "Rock_Cluster_Large_04", "Rock_Cluster_Large_05" }), cf * CF(0, -2, 0), { s = 0.55, color = c, mat = mat }) end

---------------------------------------------------------------- посты и лагеря
function B.bonfire(m, cf, o)
	X(m, "Prop_CampFire_01", cf, { s = if o.small then 0.9 else 1.3 }) Kit.flame(m, cf * CF(0, 0.9, 0), if o.small then 1.2 else 2, "ff9a3a", { range = 26, brightness = 1.6 })
	if not o.small then for i = 0, 2 do X(m, "Tree_Log_02", cf * A(0, i * 2.09 + 0.5, 0) * CF(0, 0, -5.4) * A(0, pi / 2, 0), { size = V(1.5, 1.6, 6) }) end end
	if o.spit then X(m, "Goblin_Rotisserie_Meat_01", cf, { s = 0.8 }) end
end
function B.tent(m, cf, o)
	local c = o.color or "a08a5a"
	local h, w, d = 6.6, 7, 8
	local a, b = cf * V(0, h, -d / 2), cf * V(0, h, d / 2)
	for s = -1, 1, 2 do
		local p, q = cf * V(s * w / 2, 0.1, -d / 2), cf * V(s * w / 2, 0.1, d / 2)
		tri(m, a, b, p, 0.2, shade(c, s * 0.05), M.Fabric) tri(m, b, p, q, 0.2, shade(c, s * 0.05), M.Fabric)
		tri(m, a, p, cf * V(s * 1.5, 0.1, -d / 2 - 0.6), 0.15, shade(c, -0.14), M.Fabric)
		bar(m, cf, V(s * w / 2, 0.2, -d / 2), V(-s * 0.4, h + 0.9, -d / 2), 0.28, "5a4028", M.Wood)
		bar(m, cf, V(s * (w / 2 + 1.6), 0.1, 0), V(s * w / 4, h * 0.52, 0), 0.1, "c8b890", M.Fabric)
	end
	tri(m, b, cf * V(-w / 2, 0.1, d / 2), cf * V(w / 2, 0.1, d / 2), 0.2, shade(c, -0.1), M.Fabric)
	P(m, 2.4, 0.4, 5, cf * CF(0.6, 0.3, 0.6), "7a4a3a", M.Fabric) P(m, 2, 0.5, 1, cf * CF(0.6, 0.5, 2.6), "e0d4b8", M.Fabric) P(m, 0.35, 0.35, d + 1, cf * CF(0, h + 0.1, 0), "5a4028", M.Wood)
end
function B.bigtent(m, cf, o)
	local c = o.color or "a03a28"
	ringOf(12, 6.8, function(k, i) if i ~= 6 then P(m, 3.6, 7, 0.25, cf * k * CF(0, 3.5, 0), if i % 2 == 0 then c else "e0cfa8", M.Fabric) end P(m, 3.7, 1, 0.3, cf * k * CF(0, 6.6, -0.0) * CF(0, 0, 0.2), "d8a840", M.Fabric) end)
	cone(m, cf * CF(0, 7, 0), 7.6, 6.4, 12, c, "e0cfa8", M.Fabric, 0.25) ball(m, cf * CF(0, 13.7, 0), 0.5, "e0b850", M.Foil) bar(m, cf, V(0, 13, 0), V(0, 17, 0), 0.2, "5a4028", M.Wood) tri(m, cf * V(0, 16.8, 0), cf * V(0, 15, 0), cf * V(3, 16, 0.3), 0.12, "2a2220", M.Fabric)
	P(m, 6, 0.2, 7, cf * CF(0, 0.15, -1), "7a2a24", M.Carpet) X(m, "Table_Round_02", cf * CF(0, 0, 2)) X(m, "Candles_03", cf * CF(0, 1.2, 2))
end
function B.watchtower(m, cf, o)
	if o.stone then
		Build.round(m, cf, 3.5, 15, "8a857c", M.Cobblestone, { bands = { 8 }, n = 8 }) for i = 0, 3 do P(m, 0.4, 4, 0.4, cf * A(0, i * pi / 2 + 0.7, 0) * CF(0, 17.4, -3), "4a3424", M.Wood) end cone(m, cf * CF(0, 19.2, 0), 4.6, 4, 8, "5a4a44", "4e403a", M.RoofShingles)
		Kit.flame(m, cf * CF(0, 16.4, 0), 1.6, "ffa040", { range = 30, brightness = 1.4 })
	else
		for _, x in { -1, 1 } do for _, z in { -1, 1 } do bar(m, cf, V(x * 3.4, 0, z * 3.4), V(x * 2.4, 18, z * 2.4), 0.7, "5a4028", M.Wood) end bar(m, cf, V(x * 3.3, 1, -3.3), V(x * 2.8, 10, 2.8), 0.35, "6a4c30", M.Wood) bar(m, cf, V(-3.3, 1, x * 3.3), V(2.8, 10, x * 2.8), 0.35, "6a4c30", M.Wood) end
		P(m, 7.4, 0.5, 7.4, cf * CF(0, 11.6, 0), "7a5a38", M.WoodPlanks) for i = 0, 3 do P(m, 7, 1.8, 0.25, cf * A(0, i * pi / 2, 0) * CF(0, 13.2, -3.5), "6a4c30", M.WoodPlanks) end
		cone(m, cf * A(0, pi / 4, 0) * CF(0, 17.6, 0), 6, 4.4, 4, "7a4a34", "6e4230", M.RoofShingles, 0.4) X(m, "Ladder_01", cf * CF(0, 0, -4) * A(0.1, 0, 0), { size = V(2, 12, 0.5) }) Build.lamp(m, cf * CF(0, 15.4, 0), nil, 24, 1.2)
	end
end
function B.palisade(m, cf, o) X(m, "SpikeFence_02", cf, { size = V(o.len or 9, 7.4, 1.8) }) end
function B.woodpile(m, cf) for i, q in { { -1.6, 0.8 }, { 0, 0.8 }, { 1.6, 0.8 }, { -0.8, 2.15 }, { 0.8, 2.15 }, { 0, 3.5 } } do P(m, 6, 1.55, 1.55, cf * CF(q[1], q[2], 0) * A(0, pi / 2, 0), shade("7a5634", i % 3 * 0.06 - 0.06), M.Wood, { shape = "Cylinder" }) end for _, x in { -2.6, 2.6 } do P(m, 0.4, 4, 0.4, cf * CF(x, 2, 2), "4a3424", M.Wood) P(m, 0.4, 4, 0.4, cf * CF(x, 2, -2), "4a3424", M.Wood) end end
function B.banner(m, cf, o) Build.banner(m, cf, o.color or "a03a30", 10) end
function B.skyarch(m, cf)
	for s = -1, 1, 2 do X(m, "Pillar_Round_02", cf * CF(s * 9, 0, 0), { size = V(3.4, 15, 3.4), color = "d8d0ec", mat = M.Marble }) P(m, 4, 1, 4, cf * CF(s * 9, 0.5, 0), "a89cc8", M.Marble) gem(m, cf * CF(s * 9, 15.4, 0), "a0d8ff", 2.6).Name = "Float" end
	X(m, "Prop_Pillar_Arch_01", cf * CF(0, 12.6, 0), { size = V(22, 7, 2.6), color = "d8d0ec", mat = M.Marble }) for i = -2, 2 do P(m, 0.8, 1.4, 0.3, cf * CF(i * 3.2, 17.4 - math.abs(i) * 0.7, -1.4), "8ae0ff", NEON) end
	Kit.mesh(m, "Gem_Large_01", cf * CF(0, 22, 0), { size = V(2.6, 4, 2.6), color = "b8f0ff", mat = NEON, name = "Float" }) Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 21, 0), "ffffff", nil, { tr = 1 }), "8ad8ff", 28, 1.2)
end
function B.crystal(m, cf, o, rng)
	local c = o.color or "b08aff"
	local n = rng:int(1, 3)
	X(m, ({ "Gem_Spike_01", "Gem_Spike_02", "Gem_Large_01" })[n], cf * CF(0, -0.4, 0), { s = ({ 0.85, 1.3, 1 })[n], color = c, mat = if n == 3 then M.Glass else NEON, tr = 0.08 })
	if rng:chance(0.45) then Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 3, 0), "ffffff", nil, { tr = 1 }), c, 14, 0.9) end
end
function B.lantern(m, cf, _, rng) local k = rng:float(-0.14, 0.14) bar(m, cf, V(0, 0, 0), V(k * 6, 6, 0), 0.4, "4a3a2c", M.Wood) bar(m, cf, V(k * 6, 5.8, 0), V(k * 6, 6.4, -1.7), 0.26, "4a3a2c", M.Wood) Build.lamp(m, cf * CF(k * 6, 5, -1.6), "a8ff8a", 16, 1) end
function B.candles(m, cf, _, rng) X(m, "Candles_0" .. rng:int(1, 4), cf, { s = 1.7 }) local f = Kit.part(m, V(0.2, 0.2, 0.2), cf * CF(0, 2.5, 0), "ffc060", NEON, { tr = 1 }) Kit.emitter(f, { tex = "fire", colors = { "ffe0a0", "ff9a40" }, size = { 0.7, 0.1 }, life = { 0.4, 0.7 }, rate = 8, speed = { 0.6, 1.2 }, spread = 40 }) Kit.light(f, "ffb060", 9, 0.8) end
function B.stilts(m, cf)
	-- избушка на курьих ножках
	for s = -1, 1, 2 do
		bar(m, cf, V(s * 2.6, 0.6, -0.6), V(s * 3.2, 4, 1.4), 1, "c08a3a", M.Leather) bar(m, cf, V(s * 3.2, 4, 1.4), V(s * 2.8, 7.4, 0), 1.7, "a8783a", M.Leather)
		for i = -1, 1 do bar(m, cf, V(s * 2.6, 0.5, -0.6), V(s * 2.6 + i * 1.6, 0.2, -3.2), 0.7, "c08a3a", M.Leather) Kit.mesh(m, "Rock_Spike_01", cf * CF(s * 2.6 + i * 1.75, 0.2, -3.6) * A(-pi / 2, 0, 0), { size = V(0.5, 1, 0.4), color = "3a3028" }) end
		bar(m, cf, V(s * 2.6, 0.5, -0.4), V(s * 2.6, 0.2, 1.4), 0.6, "c08a3a", M.Leather)
	end
	local h = cf * CF(0, 7, 0) * A(0, 0, 0.05)
	P(m, 11.6, 0.7, 10.6, h, "4a3826", M.WoodPlanks) for i = 0, 5 do for _, z in { -4.4, 4.4 } do P(m, 10.6, 1.15, 1.15, h * CF(0, 0.9 + i * 1.12, z), shade("6a5238", i % 2 * 0.07), M.Wood, { shape = "Cylinder" }) end for _, x in { -4.6, 4.6 } do P(m, 9.6, 1.15, 1.15, h * CF(x, 1.4 + i * 1.12, 0) * A(0, pi / 2, 0), shade("5e4830", i % 2 * 0.07), M.Wood, { shape = "Cylinder" }) end end
	P(m, 9.4, 6.6, 8.8, h * CF(0, 3.8, 0), "3a2c20", M.WoodPlanks) Build.gable(m, h * CF(0, 7.4, 0) * A(0, pi / 2, 0), 10.4, 10.6, 8, "5a6a34", "4a3828", { mat = M.Grass, wmat = M.WoodPlanks, beam = "3a2c20" })
	Kit.mesh(m, "Door_03", h * CF(0, 3.3, -5.1), { size = V(2.8, 5.4, 0.6), color = "5a3a24", mat = M.WoodPlanks }) for _, x in { -3.2, 3.2 } do Build.window(m, h * CF(x, 4.4, -5), 1.4, 1.7, "3a2a1c", "b0ff6a") end Build.window(m, h * CF(0, 10.4, -5.3), 1.4, 1.6, "3a2a1c", "b0ff6a")
	Kit.mesh(m, "Bone_Skull_01", h * CF(0, 13.4, -6), { size = V(1.8, 1.7, 2.3), color = "e0d8c4" }) X(m, "Ladder_01", cf * CF(0, 0, -6.6) * A(0.16, 0, 0), { size = V(1.9, 7.6, 0.5) }) Build.chimney(m, h * CF(3, 9.4, 1.4), 5, "6a625a") Build.lamp(m, h * CF(2.4, 5.8, -5.6), "a8ff7a", 18)
end
function B.cauldron(m, cf) X(m, "Cauldron_01", cf * CF(0, 0.9, 0), { s = 1.5, color = "3a3a40", mat = M.Metal }) cyl(m, cf * CF(0, 3.9, 0), 1.7, 0.25, "8aff4a", NEON) local e = P(m, 1.6, 0.2, 1.6, cf * CF(0, 4.2, 0), "8aff4a", nil, { tr = 1 }) Kit.emitter(e, { tex = "glow", colors = { "b8ff7a", "5ad03a" }, size = { 0.9, 0.2 }, life = { 0.8, 1.6 }, rate = 9, speed = { 1, 2.4 }, spread = 30 }) Kit.light(e, "8aff5a", 18, 1.3) Kit.flame(m, cf * CF(0, 0.5, 0), 1, "ff9040", { light = false }) for i = 0, 2 do X(m, "Tree_Log_01", cf * A(0, i * 1.05, 0), { size = V(0.7, 0.7, 5) }) end end
function B.cage(m, cf) X(m, "Toture_Cage_01", cf) end
function B.forgehut(m, cf)
	Build.house(m, cf, { w = 16, d = 11, h = 9.4, stone = "4e4644", roof = "3a3230", wall = "4e4644", beam = "2e2624", base = "3a3432", rh = 5.6, chimney = true, brick = "4a3a36", sign = "sword" })
	P(m, 3.4, 13, 3.4, cf * CF(-7.4, 6.5, 2), "4a3e3a", M.Basalt) for i = 0, 2 do P(m, 3.5, 0.4, 0.8, cf * CF(-7.4, 3 + i * 3.4, 0.4), "ff6a20", NEON) end Build.smoke(m, cf * CF(-7.4, 13.4, 2), 1.6, "4a4240")
end
function B.forgepit(m, cf) X(m, "Forge_FirePit_01", cf, { s = 0.8 }) cyl(m, cf * CF(0, 2.5, 0), 2.2, 0.3, "ff6a1a", NEON) Kit.flame(m, cf * CF(0, 2.7, 0), 2, "ff7a2a", { range = 28, brightness = 2 }) end
function B.garden(m, cf) for i = -1, 1 do P(m, 2, 0.7, 9, cf * CF(i * 3, 0.3, 0), "4a3424", M.Ground) for j = -1, 1 do X(m, ({ "Plant_04", "Plant_Fern_03", "Plant_Flowers_01" })[i + 2], cf * CF(i * 3, 0.6, j * 2.8), { s = 0.8, tint = "a8f060" }) end end P(m, 0.4, 6, 0.4, cf * CF(0, 3, 4), "5a4028", M.Wood) P(m, 4.4, 0.35, 0.35, cf * CF(0, 4.4, 4), "5a4028", M.Wood) ball(m, cf * CF(0, 6.4, 4), 0.9, "d8a848", M.Fabric) P(m, 2.6, 2.6, 0.7, cf * CF(0, 3.9, 4), "8a4a3a", M.Fabric) end

---------------------------------------------------------------- святилища, гоблины, культ
function B.runestone(m, cf, o)
	local c = o.color or "8aff9a"
	cyl(m, cf, 6, 0.6, "6f6b62", M.Slate) cyl(m, cf, 4.2, 1.2, "7f7a70", M.Slate)
	X(m, "Rune_Pillar_01", cf * CF(0, 1.2, 0), { size = V(4.2, 11, 4.2), color = "716c64", mat = M.Slate })
	for i = 0, 3 do for j = 0, 2 do P(m, 0.7, 1.3, 0.2, cf * A(0, i * pi / 2, 0) * CF((j % 2 - 0.5) * 0.9, 4 + j * 2.1, -2) * A(0, 0, j * 0.6), c, NEON, { shadow = false }) end end
	Build.cyl(m, cf * CF(0, 1.22, 0), 3.6, 0.1, c, NEON, { tr = 0.3 }) for i = 0, 4 do Kit.mesh(m, "Gem_02", cf * A(0, i * 1.257, 0) * CF(0, 13 + i % 2, -3) * A(0.3, 0, 0), { size = V(0.6, 1.5, 0.5), color = c, mat = NEON, name = "Float" }) end
	Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 8, -3), "ffffff", nil, { tr = 1 }), c, 26, 1.3)
end
function B.menhir(m, cf, _, rng) local h = rng:float(6, 9) X(m, "Rock_Pillar_0" .. rng:pick({ "1", "5" }), cf * CF(0, -0.4, 0) * A(rng:float(-0.08, 0.08), rng:float(0, 6), rng:float(-0.1, 0.1)), { size = V(2.6, h, 2.2), color = "7c786e", mat = M.Slate }) if rng:chance(0.6) then P(m, 0.6, 1.1, 0.2, cf * CF(0, h * 0.6, -1.15), "8affb0", NEON, { tr = 0.2 }) end X(m, "Plant_Fern_03", cf * CF(1.2, 0, -0.8), { tint = "a0f060" }) end
function B.gobtent(m, cf, o) X(m, "Goblin_Tent_0" .. (o.v or 1), cf, { s = 0.92 }) end
function B.gobtower(m, cf) X(m, "Goblin_Tower_01", cf) Kit.flame(m, cf * CF(0, 14.4, -2), 1, "ffa040", { range = 20 }) end
function B.gobfence(m, cf, o, rng) X(m, "Goblin_Fence_0" .. rng:int(1, 2), cf, { s = 1.5 }) end
function B.gobdrum(m, cf) X(m, "Goblin_Drum_01", cf, { s = 1.2 }) end
function B.meat(m, cf) X(m, "Goblin_Rotisserie_01", cf, { s = 0.7 }) Kit.mesh(m, "Goblin_Meat_01", cf * CF(0, 3.6, 0) * A(0, pi / 2, 0), { s = 0.8 }) Kit.flame(m, cf * CF(0, 0.4, 0), 1, "ff9a3a", { range = 14, brightness = 1 }) end
function B.spikes(m, cf, _, rng) X(m, "Goblin_Spikes_0" .. rng:int(1, 4), cf * CF(0, -0.6, 0), { s = 0.55 }) end
function B.cult(m, cf)
	X(m, "Tiles_Pentagram_01", cf * CF(0, 0.05, 0), { s = 1.5, color = "2e2428", mat = M.Basalt }) for i = 0, 4 do bar(m, cf, V(sin(i * 1.2566) * 9.6, 0.75, cos(i * 1.2566) * 9.6), V(sin((i + 2) * 1.2566) * 9.6, 0.75, cos((i + 2) * 1.2566) * 9.6), 0.35, "ff3a20", NEON, 0.15) end
	X(m, "Alter_01", cf * CF(0, 0.6, 0), { s = 0.62, color = "3a2e32", mat = M.Basalt }) Kit.flame(m, cf * CF(0, 6, 0), 2.2, "ff4a2a", { range = 34, brightness = 2 }) for i = 0, 4 do local c = cf * A(0, i * 1.2566, 0) * CF(0, 0.6, -9.6) X(m, "Candle_Stand_01", c, { s = 0.7, color = "3a3034", mat = M.Metal }) Kit.flame(m, c * CF(0, 4.4, 0), 0.5, "ff6a40", { light = false, sparks = false }) end
	Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 7.6, 1.6), { s = 0.3 })
end
function B.obelisk(m, cf, o) local c = o.color or "b050ff" local k, mat = stone(o.v or "ash") X(m, "Obelisk_02", cf, { size = V(3, 11, 3.8), color = k, mat = mat }) for i = 0, 3 do P(m, 0.6, 1.2, 0.2, cf * CF(0, 2.4 + i * 2, -1.55 + i * 0.13) * A(0, 0, i % 2 * 0.7), c, NEON) end gem(m, cf * CF(0, 11.4, 0), c, 2).Name = "Float" end

---------------------------------------------------------------- руины
function B.mill(m, cf)
	for i = 0, 4 do cyl(m, cf * CF(0, i * 4, 0), 7 - i * 0.42, 4.1, shade("9a9080", i % 2 * 0.06 - 0.03), M.Cobblestone) end
	cone(m, cf * CF(0, 20, 0) * A(0.08, 0, 0.06), 6.8, 6, 10, "6a5a44", "5c4e3a", M.RoofShingles) Build.window(m, cf * CF(3, 12, -5.6) * A(0, -0.5, 0), 1.6, 2.2, "4a3626", false) Kit.mesh(m, "Door_04", cf * CF(0, 3.4, -7) * A(0, 0, 0.06), { size = V(3.6, 6.6, 0.7), color = "5a4028", mat = M.WoodPlanks })
	local hub = cf * CF(0, 18, -7.4) P(m, 3, 1.4, 1.4, hub * A(0, pi / 2, 0), "4a3424", M.Wood, { shape = "Cylinder" })
	for i = 0, 3 do
		local c = hub * A(0, 0, i * pi / 2 + 0.35) * CF(0, 0, -1)
		local l = if i == 2 then 5 else 12 P(m, 0.5, l, 0.4, c * CF(0, l / 2, 0), "5a4028", M.Wood)
		if i ~= 2 then P(m, 2.4, l * 0.72, 0.12, c * CF(1.4, l * 0.58, 0), "d0c4a4", M.Fabric, { tr = 0.05 }) for j = 0, 4 do P(m, 2.6, 0.2, 0.25, c * CF(1.3, l * 0.24 + j * l * 0.18, 0), "5a4028", M.Wood) end end
	end
	bar(m, cf, V(9, 0.3, -10), V(14, 0.6, -3), 0.5, "5a4028", M.Wood) P(m, 2.4, 0.12, 6, cf * CF(12.4, 0.4, -7.4) * A(0, -0.6, 0), "c0b494", M.Fabric)
end
function B.web(m, cf, _, rng)
	local h = rng:float(7, 10) bar(m, cf, V(-5, 0, 0), V(-4.4, h, 0.4), 0.8, "4a3c30", M.Wood) bar(m, cf, V(5, 0, 0), V(4.2, h + 1, 0), 0.8, "4a3c30", M.Wood)
	local o = { tr = 0.25, shadow = false }
	local pts = {} for i = 0, 6 do local a = i * 2 * pi / 7 pts[i] = V(sin(a) * 4.5, h * 0.55 + cos(a) * h * 0.45, 0) bar(m, cf, V(0, h * 0.55, 0), pts[i], 0.09, "f0f0f8", M.SmoothPlastic, nil, o) end
	for _, k in { 0.4, 0.75 } do for i = 0, 6 do local a, b = pts[i], pts[(i + 1) % 7] local c0 = V(0, h * 0.55, 0) bar(m, cf, c0:Lerp(a, k), c0:Lerp(b, k), 0.07, "f0f0f8", M.SmoothPlastic, nil, o) end end
end
function B.eggs(m, cf, _, rng) for i = 0, 5 do local r = rng:float(0.6, 1.2) local a = i * 1.05 local c = cf * CF(sin(a) * 1.7 * (i > 0 and 1 or 0), r * 1.1, cos(a) * 1.7 * (i > 0 and 1 or 0)) Kit.mesh(m, "GlowingOrb_05", c, { size = V(r * 2, r * 2.7, r * 2), color = "ece6d8", mat = M.SmoothPlastic }) if i % 2 == 0 then Kit.mesh(m, "GlowingOrb_05", c * CF(0, 0.2, -r * 0.55), { size = V(r, r * 1.2, r), color = "a8e070", mat = NEON, tr = 0.3 }) end end end
function B.cocoon(m, cf, _, rng) local c = cf * CF(0, 2.6, 0) * A(rng:float(-0.4, 0.4), 0, rng:float(-0.4, 0.4)) Kit.mesh(m, "GlowingOrb_05", c, { size = V(2.4, 5.6, 2.2), color = "e8e2d4", mat = M.Fabric }) for i = 0, 4 do local h = i * 0.95 - 1.9 local d = 2.42 * math.sqrt(1 - (h / 2.8) ^ 2) + 0.1 P(m, 0.13, d, d, c * CF(0, h, 0) * A(0.12 - i % 3 * 0.1, 0, pi / 2 + 0.1 - i % 2 * 0.2), "ffffff", M.SmoothPlastic, { shape = "Cylinder", tr = 0.15 }) end bar(m, cf, V(0, 5, 0), V(1.5, 9, 1), 0.12, "f0f0f8", M.SmoothPlastic) end
function B.sundial(m, cf)
	for i, q in { { 11, 0.7 }, { 9, 1.3 }, { 6, 2 } } do cyl(m, cf, q[1], q[2], shade("c8a468", i * 0.05 - 0.1), M.Sandstone) end
	for i = 0, 11 do P(m, 0.7, 0.2, 2, cf * A(0, i * pi / 6, 0) * CF(0, 1.4, -7.4), "ffd860", if i % 3 == 0 then NEON else M.Foil) end
	Kit.part(m, V(0.7, 9, 8), cf * CF(0, 6.4, 0), "e0b040", M.Foil, { shape = "Wedge" }) for i = 0, 15 do local a = i * pi / 8 P(m, 3.5, 0.5, 0.5, cf * CF(0, 11, 0) * A(0.5, 0, 0) * A(0, a, 0) * CF(0, 0, -8.6), "e0b850", M.Foil) end
	Kit.mesh(m, "Gem_Large_01", cf * CF(0, 14.4, 0), { size = V(2.2, 3.6, 2.2), color = "ffe080", mat = NEON, name = "Float" }) Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 14, 0), "ffffff", nil, { tr = 1 }), "ffd060", 34, 1.6)
end
function B.pillar(m, cf, o, rng)
	local c, mat = stone(o.v) local h = o.h or 12
	P(m, 4, 1, 4, cf * CF(0, 0.5, 0), shade(c, -0.12), mat)
	if o.broken and rng:chance(0.75) then local k = rng:float(0.35, 0.8) * h X(m, "Pillar_Broken_02", cf * CF(0, 1, 0) * A(0, rng:float(0, 6), 0), { size = V(3.2, k, 3.2), color = c, mat = mat }) if rng:chance(0.5) then X(m, "Pillar_Broken_Pile_01", cf * CF(3.4, 0, 1) * A(0, rng:float(0, 6), 0), { s = 1.1, color = c, mat = mat }) end
	else X(m, "Pillar_Round_02", cf * CF(0, 1, 0), { size = V(3.2, h, 3.2), color = c, mat = mat }) if o.v == "void" then gem(m, cf * CF(0, h + 1.6, 0), "a070ff", 1.9).Name = "Float" end end
end
function B.rubble(m, cf, o, rng) local c, mat = stone(if o.burnt then "ash" else o.v) X(m, rng:pick({ "Rubble_01", "Rubble_02", "Rubble_03" }), cf, { s = 1.2, color = c, mat = mat }) X(m, "Rock_Brick_Simple_02", cf * CF(3, 0, 1) * A(0, rng:float(0, 6), 0), { s = 1.3, color = c, mat = mat }) end
function B.urns(m, cf, _, rng) X(m, "Vase_Group_01", cf, { s = 0.9 }) if rng:chance(0.5) then X(m, "Vase_Broken_03", cf * CF(3, 0, 1)) end end
function B.bookshelf(m, cf) X(m, "Bookcase_01", cf, { s = 1.5 }) X(m, "BookPile_01", cf * CF(3.6, 0, -1.6), { s = 1.4 }) end
function B.table(m, cf) X(m, "StoneTable_01", cf, { s = 0.7, color = "6a6088", mat = M.Slate }) X(m, "BookPile_01", cf * CF(1, 2, 0), { s = 1.1 }) Kit.mesh(m, "GlowingOrb_05", cf * CF(-1, 2.8, 0), { size = V(1.2, 1.2, 1.2), color = "9ad0ff", mat = NEON }) end
function B.float(m, cf, o, rng) local s = rng:float(0.7, 1.5) local c = cf * CF(0, rng:float(5, 10), 0) * A(pi, rng:float(0, 6), 0) Kit.mesh(m, "RockPile_Rounded_01", c, { s = s, color = "5a5078", mat = M.Slate, name = "Float" }) Kit.mesh(m, "Gem_02", c * CF(0.8, -2.2 * s, 0) * A(pi, 0, 0.3), { size = V(0.8, 2.4, 0.7) * s, color = o.color or "b08aff", mat = NEON, name = "Float" }) end
function B.ruinwall(m, cf, o, rng)
	local c, mat = stone(o.v) if o.v == 2 then c, mat = "8f887c", M.Cobblestone end local l, h, n = o.len or 12, o.h or 7, 3
	for i = 0, n - 1 do local q = h * rng:float(0.4, 1) P(m, l / n + 0.05, q, 2, cf * CF(-l / 2 + (i + 0.5) * l / n, q / 2, 0), shade(c, rng:float(-0.06, 0.06)), mat) if rng:chance(0.6) then P(m, l / n * 0.45, rng:float(0.8, 1.6), 1.9, cf * CF(-l / 2 + (i + 0.3) * l / n, q + 0.5, 0), c, mat) end end
	P(m, l, 1, 2.8, cf * CF(0, 0.5, 0), shade(c, -0.14), mat) if rng:chance(0.6) then X(m, "Rubble_02", cf * CF(rng:float(-3, 3), 0, -2.4), { color = c, mat = mat }) end
end
function B.ruinhouse(m, cf, o, rng)
	local w, d = o.w or 13, o.d or 11 local wall, beam = if o.burnt then "3e3532" else "8a9080", if o.burnt then "1e1816" else "4a4234"
	P(m, w + 1.4, 0.9, d + 1.4, cf * CF(0, 0.45, 0), if o.burnt then "3a3432" else "6a7060", M.Cobblestone)
	local function seg(x: number, z: number, l: number, yaw: number) local h = rng:float(3, 9) P(m, l, h, 0.9, cf * CF(x, 0.9 + h / 2, z) * A(0, yaw, 0), shade(wall, rng:float(-0.08, 0.05)), if o.burnt then M.Slate else M.Plaster) return h end
	for i = -1, 1 do seg(i * w / 3, d / 2, w / 3, 0) end for _, s in { -1, 1 } do for i = 0, 2 do seg(s * w / 2, -d / 3 + i * d / 3, d / 3, pi / 2) end seg(s * w / 3, -d / 2, w / 3, 0) end
	for _, x in { -1, 1 } do for _, z in { -1, 1 } do P(m, 0.9, rng:float(6, 10.5), 0.9, cf * CF(x * w / 2, 5, z * d / 2), beam, M.Wood) end end
	for i = 0, 2 do bar(m, cf, V(-w / 2 + i * w / 2.4, 8 - i, d / 2), V(-w / 2 + i * w / 2.4 + rng:float(-2, 2), rng:float(1.4, 9), -d / 2 + rng:float(0, 4)), 0.6, beam, M.Wood) end
	if o.v % 2 == 0 then for i = 0, 2 do P(m, w * 0.6, 0.4, 2.6, cf * CF(-w * 0.12, 8.4 - i * 1.3, d / 2 - 1.4 - i * 2) * A(-0.6, 0, 0.05), if o.burnt then "2a2220" else "5a5a44", M.RoofShingles) end end
	if o.burnt then Kit.flame(m, cf * CF(rng:float(-3, 3), 1, rng:float(-2, 3)), 1.7, "ff7a2a", { range = 20 }) Build.smoke(m, cf * CF(0, 6, 0), 1.6, "3a3230") for _ = 1, 3 do P(m, 1.6, 0.2, 1, cf * CF(rng:float(-5, 5), 1, rng:float(-4, 4)), "ff5a1a", NEON, { tr = 0.1 }) end
	else X(m, "Plant_Reeds_01", cf * CF(w / 2 + 1, 0, -2), { s = 1.4, tint = "c0d870" }) X(m, "Moss_Patch_01", cf * CF(0, 4, d / 2 - 0.6), { s = 0.8, tint = "90d060" }) end
end
function B.boat(m, cf) local w = "6a5036" P(m, 2.6, 0.4, 7, cf * CF(0, 0.6, 0), w, M.WoodPlanks) for s = -1, 1, 2 do P(m, 0.3, 2, 7.4, cf * CF(s * 1.8, 1.4, 0) * A(0, 0, -s * 0.42), shade(w, s * 0.05), M.WoodPlanks) bar(m, cf, V(s * 2.2, 2.1, -3.6), V(0, 2.6, -6), 0.5, w, M.WoodPlanks, 1.4) end P(m, 3.6, 1.8, 0.3, cf * CF(0, 1.4, 3.7), w, M.WoodPlanks) P(m, 3.4, 0.25, 1.2, cf * CF(0, 1.6, 0.6), "7a5e40", M.WoodPlanks) bar(m, cf, V(-3, 0.4, 2), V(1.6, 2.6, -1), 0.24, "5a4430", M.Wood) end
function B.firepatch(m, cf, _, rng) cyl(m, cf * CF(0, -0.05, 0), 2.6, 0.2, "1e1816", M.Basalt) for i = 1, 2 do Kit.flame(m, cf * CF(rng:float(-1.4, 1.4), 0.2, rng:float(-1.4, 1.4)), rng:float(0.9, 1.7), "ff7a2a", { light = i == 1, range = 15, brightness = 1.1 }) end end
function B.ship(m, cf, o)
	local w1, w2 = if o.frozen then "8aa0b4" else "5a4836", if o.frozen then "a8c0d4" else "6a563e" local tilt = cf * CF(0, -0.6, 0) * A(0, 0, 0.16)
	local S = { { -19, 0.6, 7 }, { -13, 4.6, 1.6 }, { -4, 6.8, 0 }, { 6, 6.8, 0 }, { 15, 5.4, 1.4 } }
	for s = -1, 1, 2 do for r = 0, 4 do for i = 1, 4 do local a, b = S[i], S[i + 1] local k0, k1 = 0.35 + r * 0.17, 0.35 + r * 0.17 if not ((r + i * 2 + (if s > 0 then 1 else 0)) % 9 == 4) then bar(m, tilt, V(s * a[2] * k0, a[3] * 0.4 + r * 2, a[1]), V(s * b[2] * k1, b[3] * 0.4 + r * 2, b[1]), 0.5, if r % 2 == 0 then w1 else w2, M.WoodPlanks, 2.2) end end end end
	for i = 2, 5 do local a = S[i] P(m, a[2] * 1.9, 0.5, 0.8, tilt * CF(0, 8.2, a[1]), w2, M.WoodPlanks) end P(m, 11, 0.5, 9, tilt * CF(0, 8, 1), w2, M.WoodPlanks) P(m, 10, 6, 7, tilt * CF(0, 11, 12), w1, M.WoodPlanks) P(m, 11, 0.6, 8, tilt * CF(0, 14.2, 12), w2, M.WoodPlanks) for _, x in { -2.6, 2.6 } do Build.window(m, tilt * CF(x, 11.4, 8.4), 1.6, 2, "3a2c20", if o.frozen then "a8e8ff" else "9aff9a") end
	P(m, 1.1, 20, 1.1, tilt * CF(0, 18, 0) * A(0, 0, -0.06), w1, M.Wood) P(m, 13, 0.7, 0.7, tilt * CF(0, 24, 0) * A(0, 0.2, 0.12), w1, M.Wood) local sail = if o.frozen then "c8dcec" else "a89c80"
	tri(m, tilt * V(-6, 23.4, -0.4), tilt * V(5.6, 24.8, 0.4), tilt * V(-4, 14, 1), 0.15, sail, M.Fabric) tri(m, tilt * V(5.6, 24.8, 0.4), tilt * V(-4, 14, 1), tilt * V(2, 15.5, 1.4), 0.15, shade(sail, -0.06), M.Fabric)
	if o.frozen then for i = 0, 4 do Flora.put(m, "ice_spike", cf * CF((i % 2 * 2 - 1) * 8, 0, -12 + i * 6), 1.3, i + 1) end else Kit.light(P(m, 0.2, 0.2, 0.2, tilt * CF(0, 11, 6), "ffffff", nil, { tr = 1 }), "8aff9a", 22, 1) end
end
function B.mast(m, cf) local c = cf * A(0, 0, 0.5) P(m, 1, 17, 1, c * CF(0, 7, 0), "5a4836", M.Wood) cyl(m, c * CF(0, 13, 0), 1.9, 1.8, "6a563e", M.WoodPlanks) P(m, 8, 0.6, 0.6, c * CF(0, 11, 0) * A(0, 0, 0.1), "5a4836", M.Wood) tri(m, c * V(-3.8, 10.6, 0), c * V(3.8, 11.4, 0), c * V(-1, 4, 0.6), 0.15, "a89c80", M.Fabric) end
function B.pool(m, cf, o, rng)
	local r = o.r or 8 local w = if o.dry then "6a7a4a" else "4ad0e0" local n = math.floor(r * 1.7)
	cyl(m, cf * CF(0, -0.3, 0), r, 0.5, if o.dry then "8a6a44" else "5a5248", if o.dry then M.CrackedLava else M.Pebble) cyl(m, cf * CF(0, 0.1, 0), if o.dry then r * 0.55 else r - 0.4, 0.35, w, M.Glass, { tr = 0.25, name = "Pool" })
	ringOf(n, r, function(c, i) X(m, ({ "Rock_Rounded_01", "Rock_Small_01", "Rock_Rounded_01" })[i % 3 + 1], cf * c * CF(0, -0.4, 0) * A(0, i, 0), { s = rng:float(0.6, 0.95), color = if o.dry then "b08a5a" else "8a867e", mat = M.Slate }) end)
	if o.hot then local e = P(m, r * 1.4, 0.2, r * 1.4, cf * CF(0, 0.6, 0), "ffffff", nil, { tr = 1 }) Kit.emitter(e, { tex = "smoke", colors = { "ffffff" }, size = { 2, 6 }, tr = { { 0, 1 }, { 0.3, 0.78 }, { 1, 1 } }, life = { 3, 5 }, rate = 7, speed = { 1, 2.4 }, spread = 14, light = 0.3, influence = 0.8 }) Kit.light(e, "7ae0ff", 18, 0.8) end
end
function B.palm(m, cf, o, rng)
	local k, p = rng:float(-0.5, 0.5), V(0, 0, 0) for i = 0, 5 do local q = p + V(k * (0.4 + i * 0.34), 2.3, 0.1 * i) bar(m, cf, p, q, 1.15 - i * 0.09, shade("8a6a44", i % 2 * 0.1 - 0.05), M.Wood) p = q end
	local c = if o.dead then "a89050" else "7ab048" for i = 0, 7 do local a = i * pi / 4 local d1, d2 = V(sin(a), 0, cos(a)), V(cos(a), 0, -sin(a)) local e1, e2 = p + d1 * 3.4 + V(0, 1.1, 0), p + d1 * 6.6 + V(0, -1.6 - i % 2, 0)
		tri(m, cf * p, cf * (e1 + d2 * 0.9), cf * (e1 - d2 * 0.9), 0.15, c, M.Grass) tri(m, cf * (e1 + d2 * 0.9), cf * (e1 - d2 * 0.9), cf * e2, 0.15, shade(c, -0.1), M.Grass) end
	if not o.dead then for i = 0, 2 do ball(m, cf * CF(p) * CF(sin(i * 2) * 0.8, -0.5, cos(i * 2) * 0.8), 0.5, "6a4a2c", M.Wood) end end
end
function B.ribs(m, cf, o) X(m, "Bone_Ribs_01", cf * CF(0, -0.8, 0), { size = V(15.5, 12, 6.4), color = "d8ccae", mat = M.Limestone }) end
function B.skullbig(m, cf) Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 5, 0) * A(-0.12, 0, 0), { size = V(14, 12, 18), color = "ddd2b6", mat = M.Limestone }) end
function B.arch(m, cf)
	for s = -1, 1, 2 do X(m, "Rock_Cluster_Large_05", cf * CF(s * 21, -3, 0) * A(0, s, 0), { size = V(17, 22, 18), color = "b8743e", mat = M.Sandstone }) end
	for i = 0, 8 do local a = rad(24 + i * 16.5) local r = 11.5 - math.abs(i - 4) * 0.35 Kit.mesh(m, "Rock_Boulder_01", cf * CF(cos(a) * 21, 7 + sin(a) * 23, sin(i * 2) * 1.2) * A(i, i * 2, 0), { size = V(r, r * 0.85, r), color = shade("bc783f", i % 2 * 0.08 - 0.04), mat = M.Sandstone }) end
end
function B.frozen(m, cf, _, rng) local h = rng:float(6, 8) P(m, 4, h, 3.6, cf * CF(0, h / 2, 0) * A(0.05, 0, 0.06), "a8dcf8", M.Ice, { tr = 0.42 }) X(m, rng:pick({ "Statue_02", "Statue_04" }), cf * CF(0, 0.3, 0), { size = V(2.4, h * 0.78, 2), color = "4a6278", mat = M.SmoothPlastic }) Flora.put(m, "ice_spike", cf * CF(2.4, 0, 0.6), 0.6, 1) Flora.put(m, "ice_spike", cf * CF(-2.4, 0, -0.6), 0.5, 2) end
function B.cavemouth(m, cf, o) local c, mat = stone(o.v) X(m, "Rock_CaveEntrance_01", cf * CF(0, -1.5, 4), { size = V(34, 25, 19), color = c, mat = mat }) P(m, 14, 13, 1, cf * CF(0, 6, 7), "0c1420", M.SmoothPlastic) for s = -1, 1, 2 do Flora.put(m, "ice_spike", cf * CF(s * 12, 0, -5), 1.5, 1) end Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 6, -2), "ffffff", nil, { tr = 1 }), "7ac8ff", 26, 1.2) for s = -1, 1, 2 do Kit.mesh(m, "Bone_Skull_01", cf * CF(s * 7, 2, -6) * A(0, s * 0.5, 0), { s = 0.36 }) end end
function B.deck(m, cf)
	P(m, 20, 0.6, 9, cf * CF(0, 0.6, 0), "7a5a3a", M.WoodPlanks) for _, x in { -9, -3, 3, 9 } do P(m, 0.7, 9, 0.7, cf * CF(x, 4.8, 3.6), "5a3a28", M.Wood) P(m, 0.7, 8, 0.7, cf * CF(x, 4.4, -3.6), "5a3a28", M.Wood) end
	Build.gable(m, cf * CF(0, 8.8, 0), 20, 8.6, 3.6, "3a4a5a", nil, { over = 1.8, beam = "8a3a2a" }) P(m, 19, 7.4, 0.3, cf * CF(0, 4.6, 3.7), "d8c8a4", M.WoodPlanks) for i = -2, 2 do Kit.mesh(m, "GlowingOrb_05", cf * CF(i * 4, 7.2, -4), { size = V(1.3, 1.7, 1.3), color = "ff8a5a", mat = NEON }) end Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 6.6, -4), "ffffff", nil, { tr = 1 }), "ff9a60", 24, 1.2) X(m, "Bench_01", cf * CF(-4, 0.9, 1.6)) X(m, "Barrel_01", cf * CF(7.4, 0.9, 1.6), { s = 0.8 })
end
function B.towerruin(m, cf, _, rng)
	for i = 0, 13 do local a = i * 2 * pi / 14 if i ~= 7 then local h = 7 + 15 * (0.5 + 0.5 * cos(a * 1.0)) * rng:float(0.8, 1.05) local k = cf * A(0, a, 0) * CF(0, 0, 8.6) P(m, 4, h, 1.8, k * CF(0, h / 2, 0), shade("8a8c94", rng:float(-0.07, 0.07)), M.Cobblestone) if rng:chance(0.5) then P(m, 1.8, 1.6, 1.7, k * CF(rng:float(-0.8, 0.8), h + 0.7, 0), "7e8088", M.Cobblestone) end if h > 13 then P(m, 4.1, 0.7, 2.6, k * CF(0, 11, 0), "6a6c74", M.Slate) end end end
	for i = 0, 5 do local a = 1.9 + i * 0.5 P(m, 4, 0.5, 2.6, cf * A(0, a, 0) * CF(0, 1.4 + i * 1.7, 6.4), "6e5a44", M.WoodPlanks) end P(m, 9, 0.5, 6, cf * CF(0, 11.4, 5) * A(0, 0, 0.05), "6e5a44", M.WoodPlanks) for s = -1, 1, 2 do Build.banner(m, cf * CF(s * 5.6, 3, -8.4), "4a7ab8", 9, "d8e8ff", false) end
	for i = 0, 4 do bar(m, cf, V(-3 + i * 1.5, 20, 7), V(-3 + i * 1.5, 16.4 - i % 2, 7), 0.12, "c8d0dc", M.Metal) P(m, 0.4, 2, 0.4, cf * CF(-3 + i * 1.5, 15.4 - i % 2, 7), "a8e0ff", NEON) end P(m, 9, 0.5, 0.5, cf * CF(0, 20, 7), "5a4a3c", M.Wood)
end
-- концы ветвей ствола гигантского дерева: у кристального здесь растёт крона
local TIPS = { V(-5, 21, -20), V(-10, 24, -19), V(-16, 19, -15), V(-14, 21, -11), V(-17, 20, -8), V(-15, 36, -5), V(-19, 19, -1), V(-13, 41, 0), V(-6, 43, 3), V(-16, 21, 10), V(-9, 39, 6), V(-17, 19, 13), V(-11, 18, 20), V(-4, 32, 11), V(-6, 18, 20),
	V(0, 36, 14), V(6, 34, 11), V(7, 39, 6), V(6, 42, 4), V(19, 24, 0), V(19, 23, -4), V(16, 40, -4), V(17, 36, -8), V(14, 24, -10), V(12, 24, -14), V(9, 33, -16), V(5, 35, -16) }
local CROWN = { { "ffc4f0", "ff94de" }, { "c0eeff", "86d8ff" }, { "dcc6ff", "bb94ff" } } -- стекло и свечение
function B.gianttree(m, cf, o, rng)
	local cr = o.v == "crystal"
	Kit.mesh(m, "Tree_Generic_Giant_trunk", cf * CF(0, 20.5, 0), { size = V(40, 46, 42), color = if cr then "8a78b0" else "5a4636", mat = M.Wood })
	if cr then
		for i, p in TIPS do
			local up = V(p.X, 13, p.Z).Unit
			local side = up:Cross(Vector3.zAxis).Unit
			local c = cf * CFrame.fromMatrix(p, side, up)
			local h, q = rng:float(12, 16), CROWN[i % 3 + 1]
			Kit.mesh(m, "Gem_Large_01", c * CF(0, h * 0.34, 0) * A(0, i * 1.7, 0), { size = V(h * 0.72, h, h * 0.7), color = q[1], mat = M.Glass, tr = 0.08 })
			local k = h * rng:float(0.5, 0.65)
			Kit.mesh(m, "Gem_Spike_01", c * A(0, i * 2.4, 0) * A(rng:float(0.5, 0.8), 0, 0) * CF(0, k * 0.42, 0), { size = V(k * 0.64, k, k * 0.5), color = CROWN[(i + 1) % 3 + 1][2], mat = NEON, tr = 0.06 })
		end
	else Kit.mesh(m, "Leaves_Tree_Generic_Giant_leaf_card", cf * CF(0, 41, 0), { size = V(72, 48, 72), tint = "a0e058" }) end
	for i = 0, 9 do local a = i * 2.4 Kit.mesh(m, "GlowingOrb_05", cf * CF(sin(a) * (10 + i * 1.4), 23 + i % 4 * 3, cos(a) * (10 + i * 1.4)), { size = V(1.7, 2.2, 1.7), color = if cr then "9af0ff" else "ffe080", mat = NEON, name = "Float" }) end
	if not cr then for _, x in { -2.4, 2.4 } do Kit.mesh(m, "GlowingOrb_05", cf * CF(x, 13, 8.2), { size = V(1.8, 1.1, 1.2), color = "ffd040", mat = NEON }) end end
	Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 18, 14), "ffffff", nil, { tr = 1 }), if cr then "ffa0e0" else "ffe090", 44, 1.4)
end
function B.trellis(m, cf, _, rng) for s = -1, 1, 2 do P(m, 0.7, 9, 0.7, cf * CF(s * 3.6, 4.5, 0), "d8d0ec", M.Marble) X(m, "Tree_Vines_01", cf * CF(s * 3.6, 3, -0.4), { size = V(2, 6, 0.3), tint = "a0ff70" }) end P(m, 9.4, 0.7, 1.2, cf * CF(0, 9.2, 0), "d8d0ec", M.Marble) for i = -1, 1 do X(m, "Plant_Hedge_Bush_02", cf * CF(i * 2.6, 8.6, 0), { size = V(3.4, 2, 2.4), color = rng:pick({ "f090d0", "90d070", "b8a0f0" }), mat = M.Grass }) Kit.mesh(m, "GlowingOrb_05", cf * CF(i * 2.6, 7.6 - math.abs(i), 0), { size = V(0.7, 1, 0.7), color = "ffd0f0", mat = NEON }) end end
function B.fountain(m, cf) cyl(m, cf, 6, 1.4, "c8c0dc", M.Marble) cyl(m, cf * CF(0, 1.1, 0), 5.3, 0.4, "7ae8ff", NEON, { tr = 0.35 }) cyl(m, cf, 1, 5.6, "d8d0ec", M.Marble) cyl(m, cf * CF(0, 5, 0), 2.7, 0.8, "c8c0dc", M.Marble) cyl(m, cf * CF(0, 5.6, 0), 2.3, 0.3, "7ae8ff", NEON, { tr = 0.35 }) gem(m, cf * CF(0, 6.4, 0), "c0f4ff", 3).Name = "Float" local e = P(m, 0.4, 0.4, 0.4, cf * CF(0, 6.4, 0), "ffffff", nil, { tr = 1 }) Kit.emitter(e, { tex = "glow", colors = { "d8f8ff", "6ad8ff" }, size = { 0.5, 0.2 }, life = { 0.9, 1.2 }, rate = 40, speed = { 7, 9 }, spread = 24, acc = { 0, -20, 0 } }) Kit.light(e, "8ae8ff", 26, 1.2) end

---------------------------------------------------------------- входы в подземелья
local function portal(m, cf, w: number, h: number, color) P(m, w, h, 0.6, cf * CF(0, h / 2, 0), shade(color, -0.78), NEON, { name = "Portal", shadow = false }) local e = P(m, w * 0.8, h * 0.8, 0.3, cf * CF(0, h / 2, -0.6), "ffffff", nil, { tr = 1, shadow = false }) Kit.emitter(e, { tex = "glow", colors = { shade(color, 0.3), color }, size = { 1, 0.1 }, life = { 1.4, 2.8 }, rate = 12, speed = { 1, 2.6 }, spread = 24, dir = "Front" }) Kit.light(e, color, 30, 1.7) end
local D = {}
function D.burrows(m, cf, c)
	X(m, "Rock_CaveEntrance_02", cf * CF(0, -1.4, 5), { size = V(36, 24, 21), color = "6f7a4a", mat = M.LeafyGrass }) portal(m, cf * CF(0, 0, 4), 13, 13, c)
	for s = -1, 1, 2 do X(m, "Goblin_Spikes_03", cf * CF(s * 11, -0.4, -4), { s = 0.8 }) X(m, "Goblin_Fence_01", cf * CF(s * 14, 0, -7) * A(0, s * 0.5, 0), { s = 1.2 }) X(m, "TorchStick_01", cf * CF(s * 7.6, 0, -5), { size = V(0.5, 6.4, 0.5) }) Kit.flame(m, cf * CF(s * 7.6, 6.6, -5), 1.3, "ffb040", { range = 20 }) end
	Kit.mesh(m, "Bone_Skull_01", cf * CF(0, 16.4, -5.4), { size = V(7, 6, 8) }) for s = -1, 1, 2 do Kit.mesh(m, "Bone_Horn_01", cf * CF(s * 4.8, 18.6, -4) * A(0, 0, -s * 0.7), { s = 0.8 }) end for i = -1, 1 do Flora.put(m, "tree_round", cf * CF(i * 11, 17 - math.abs(i) * 3, 9), 0.7, i + 3) end
end
function D.mine(m, cf, c)
	for s = -1, 1, 2 do X(m, "Rock_Cluster_Large_05", cf * CF(s * 16, -3, 9), { size = V(20, 24, 20), color = "6a675c", mat = M.Slate }) end X(m, "Rock_Cluster_Large_04", cf * CF(0, 11, 12), { size = V(30, 16, 22), color = "726e62", mat = M.Slate })
	X(m, "MineTunnel_Entrance_01", cf * CF(0, 0, -0.5), { size = V(19, 14, 2.4) }) X(m, "MineTunnel_Straight_01", cf * CF(0, 0, 6), { size = V(13, 12.6, 12) }) portal(m, cf * CF(0, 0, 5), 11, 11.4, c)
	X(m, "Minetrack_Straight_01", cf * CF(0, 0, -8), { size = V(6, 0.7, 17) }) X(m, "Minecart_02", cf * CF(0, 0.6, -11.4), { s = 1.1 }) Kit.mesh(m, "Rock_Pile_02", cf * CF(0, 4, -11.4), { size = V(3.4, 2, 4.4) }) for s = -1, 1, 2 do Build.lamp(m, cf * CF(s * 6.6, 10.4, -2.4), "ffb850", 24, 1.4) X(m, "Wood_Supports_01", cf * CF(s * 15, 0, -2), { size = V(6, 17, 6) }) end X(m, "Wood_Construction_Wheel_02", cf * CF(-12.6, 9, -3) * A(0, pi / 2, 0), { size = V(3, 9, 9) })
end
function D.crypt(m, cf, c)
	X(m, "Entrance_Crypt_01", cf * CF(0, 0, 7), { size = V(20, 22, 26), color = "74807c", mat = M.Slate }) portal(m, cf * CF(0, 1.4, -5.4), 7.4, 9, c) for i = 0, 2 do P(m, 14 - i * 2, 0.5, 4 - i, cf * CF(0, 0.25 + i * 0.5, -8 + i * 0.6), "5e6864", M.Slate) end
	for s = -1, 1, 2 do X(m, "Statue_03", cf * CF(s * 10.6, 1.6, -7), { s = 0.95, color = "8a948e", mat = M.Slate }) P(m, 6, 1.6, 5, cf * CF(s * 10.6, 0.8, -7), "5e6864", M.Slate) X(m, "Metal_Fence_01", cf * CF(s * 18, 0, -4) * A(0, s * 0.25, 0), { size = V(9, 7, 0.5), color = "2e3436", mat = M.CorrodedMetal }) X(m, "Candle_Stand_01", cf * CF(s * 5.4, 0, -10)) Kit.flame(m, cf * CF(s * 5.4, 6.2, -10), 0.9, "6affc0", { range = 18 }) end X(m, "Tree_Twisted_01", cf * CF(-14, 0, 6), { size = V(9, 18, 8), color = "3a342e", mat = M.Wood })
end
function D.tomb(m, cf, c)
	X(m, "Entrance_Large_01", cf * CF(0, 0, 4), { size = V(40, 34, 12), color = "d0a868", mat = M.Sandstone }) portal(m, cf * CF(0, 0.6, 3), 21, 22, c) for i = 0, 3 do P(m, 26 - i * 3, 0.6, 7 - i * 1.4, cf * CF(0, 0.3 + i * 0.6, -7 + i * 0.7), shade("c09858", i * 0.04), M.Sandstone) end
	P(m, 1.2, 8, 8, cf * CF(0, 25, -3) * A(0, pi / 2, 0), "ffc83a", M.Foil, { shape = "Cylinder" }) P(m, 1.5, 5, 5, cf * CF(0, 25, -3) * A(0, pi / 2, 0), "ffe890", NEON, { shape = "Cylinder" }) for i = 0, 11 do P(m, 0.8, 3.2, 0.5, cf * CF(0, 25, -3) * A(0, 0, i * pi / 6) * CF(0, 6, 0), "ffc83a", M.Foil) end
	for s = -1, 1, 2 do X(m, "Statue_01", cf * CF(s * 15, 2, -8), { size = V(8, 15, 9), color = "d8b070", mat = M.Sandstone }) P(m, 10, 2, 11, cf * CF(s * 15, 1, -8), "b08a4c", M.Sandstone) X(m, "Brazier_01", cf * CF(s * 7.4, 0, -10), { s = 1, color = "c89a3a", mat = M.Metal }) Kit.flame(m, cf * CF(s * 7.4, 2.2, -10), 1.4, "ffc040", { range = 24 }) end
end
function D.citadel(m, cf, c)
	X(m, "Door_Large_Frame_02", cf * CF(0, 0, 2), { size = V(26, 28, 7), color = "8ab0cc", mat = M.Glacier }) portal(m, cf * CF(0, 0.4, 2), 17, 21, c)
	for s = -1, 1, 2 do Build.round(m, cf * CF(s * 17, 0, 4), 5, 30, "9ab8d0", M.Glacier, { roof = "5a86b0", rh = 13, n = 8, bands = { 10, 20 } }) P(m, 8, 20, 4, cf * CF(s * 25, 10, 6), "8ab0cc", M.Glacier) for i = 0, 2 do X(m, "Gem_Spike_01", cf * CF(s * (9 + i * 6), -1, -6 + i * 3) * A(0, i, -s * 0.12), { s = 1.3 + i * 0.3, color = "a8e0ff", mat = M.Glass, tr = 0.12 }) end Kit.flame(m, cf * CF(s * 9.4, 9, -2.4), 1.5, "6ac8ff", { range = 26 }) end
	for i = -3, 3 do Kit.mesh(m, "Stalactite_01", cf * CF(i * 3, 25 - i % 2, -1.6), { size = V(1.4, 4 + i % 3 * 1.6, 1.3), color = "c8ecff", mat = M.Ice, tr = 0.1 }) end Kit.mesh(m, "Gem_Large_01", cf * CF(0, 33, 1), { size = V(4, 8, 4), color = "b8ecff", mat = NEON, name = "Float" })
end
function D.forge(m, cf, c)
	for s = -1, 1, 2 do X(m, "Rock_Cluster_Large_05", cf * CF(s * 19, -3, 8), { size = V(24, 34, 24), color = "3a302e", mat = M.Basalt }) X(m, "Tech_Chamber_02", cf * CF(s * 10.4, 0, -4), { size = V(5, 14, 5), color = "4a4244", mat = M.CorrodedMetal }) Kit.flame(m, cf * CF(s * 10.4, 14.4, -4), 2.6, "ff6a20", { range = 30 }) P(m, 2.6, 0.5, 18, cf * CF(s * 7, 0.1, -8), "ff6a1a", NEON, { name = "Lava" }) P(m, 0.9, 18, 1.4, cf * CF(s * 14, 12, -3.4) * A(0, 0, s * 0.12), "ff7a2a", NEON, { name = "Lava" }) end
	X(m, "Rock_Cluster_Large_04", cf * CF(0, 17, 10), { size = V(40, 20, 24), color = "3e3432", mat = M.Basalt }) X(m, "Door_Large_Frame_01", cf * CF(0, 0, 0), { size = V(24, 22, 6), color = "5a4a48", mat = M.DiamondPlate }) portal(m, cf * CF(0, 0.4, 0), 13, 15, c)
	for i, q in { { -9, 20, 3.4 }, { 9, 20, 3.4 }, { 0, 23, 5 } } do Kit.mesh(m, "Tech_Cog_02", cf * CF(q[1], q[2], -3), { size = V(q[3] * 1.7, q[3] * 1.7, 1.2), color = "7a5a44", mat = M.CorrodedMetal, name = "Cog" }) end Build.smoke(m, cf * CF(0, 38, 10), 4, "3a2e2c")
end
function D.voidcitadel(m, cf, c)
	X(m, "Entrance_Large_01", cf * CF(0, 0, 4), { size = V(42, 38, 12), color = "4a4070", mat = M.Slate }) portal(m, cf * CF(0, 0.6, 3), 22, 24, c) for i = 0, 4 do P(m, 28 - i * 3, 0.6, 9 - i * 1.6, cf * CF(0, 0.3 + i * 0.6, -8 + i * 0.8), shade("5a5088", i * 0.04), M.Marble) end
	for s = -1, 1, 2 do Build.round(m, cf * CF(s * 23, 0, 4), 5, 34, "4e447a", M.Slate, { roof = "2e2650", rh = 16, n = 8, bands = { 12, 24 } }) for i = 0, 3 do Kit.mesh(m, "Gem_Large_01", cf * CF(s * (10 + i * 3), 16 + i * 6, -4 + i), { size = V(2.4, 5, 2.4), color = "b070ff", mat = NEON, name = "Float" }) end Kit.flame(m, cf * CF(s * 9, 7, -5), 1.8, "a060ff", { range = 28 }) P(m, 2.4, 6.6, 2.4, cf * CF(s * 9, 3.3, -5), "5a5088", M.Marble) end
	Kit.mesh(m, "GlowingOrb_05", cf * CF(0, 45, 4), { size = V(9, 9, 9), color = "2a1050", mat = NEON, name = "Float" }) for i = 0, 17 do local a = i * pi / 9 P(m, 2.6, 0.5, 0.5, cf * CF(0, 45, 4) * A(0.5, 0, 0) * A(0, a, 0) * CF(0, 0, -7.4), "c080ff", NEON) end
end
function B.dungeon(m, cf, o) (D[o.v] or D.crypt)(m, cf, Data.dungeons[o.v].color) end
function B.minecart(m, cf) X(m, "Minecart_02", cf) X(m, "Minetrack_Broken_01", cf * CF(0, -0.2, 4), { s = 0.6 }) end
function B.grave(m, cf, _, rng) local t = cf * A(rng:float(-0.1, 0.1), 0, rng:float(-0.12, 0.12)) if rng:chance(0.5) then P(m, 2.4, 2.8, 0.6, t * CF(0, 1.4, 1.6), "7a827c", M.Slate) P(m, 0.6, 2.4, 2.4, t * CF(0, 2.8, 1.6) * A(0, pi / 2, 0), "7a827c", M.Slate, { shape = "Cylinder" }) else P(m, 0.8, 4.4, 0.6, t * CF(0, 2.2, 1.6), "7a827c", M.Slate) P(m, 2.8, 0.8, 0.6, t * CF(0, 3.2, 1.6), "7a827c", M.Slate) end Kit.mesh(m, "GlowingOrb_05", cf * CF(0, 0, -0.8), { size = V(2.8, 1.2, 4.6), color = "4a4234", mat = M.Ground }) end
---------------------------------------------------------------- арены
function B.throne(m, cf)
	local c, k = "8ab4d0", "6a94b4" P(m, 18, 3, 11, cf * CF(0, 1.5, 0), k, M.Glacier) P(m, 10, 3.4, 7, cf * CF(0, 4.6, 0.6), c, M.Glacier) P(m, 10.4, 15, 2.4, cf * CF(0, 11, 4) * A(-0.06, 0, 0), c, M.Glacier) for s = -1, 1, 2 do P(m, 2.4, 5, 7.6, cf * CF(s * 6, 6.4, 0.6), k, M.Glacier) Kit.mesh(m, "Bone_Skull_01", cf * CF(s * 6, 9.6, -2), { size = V(3, 2.8, 3.8) }) end
	for i = -3, 3 do X(m, "Gem_Spike_02", cf * CF(i * 2, 17 - math.abs(i), 4.4) * A(0, i, -i * 0.12), { size = V(2.4, 9 - math.abs(i) * 1.4, 2.2), color = "b8e8ff", mat = M.Glass, tr = 0.1 }) end Kit.mesh(m, "Gem_Large_01", cf * CF(0, 14, 2.6), { size = V(2.4, 3.6, 1.6), color = "8ad8ff", mat = NEON }) Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 10, -4), "ffffff", nil, { tr = 1 }), "8ad0ff", 34, 1.4)
end
function B.nest(m, cf, _, rng) for i = 0, 27 do local a = i * 2 * pi / 28 bar(m, cf, V(sin(a) * 15, 0.6 + i % 3, cos(a) * 15), V(sin(a + 0.55) * 15.5, 2.4 + (i * 7) % 4, cos(a + 0.55) * 15.5), 1, shade("4a3a30", i % 4 * 0.05), M.Wood) end for i, q in { { 0, 0 }, { 4, 2 }, { -3, 3.6 } } do Kit.mesh(m, "GlowingOrb_05", cf * CF(q[1], 2.6, q[2]) * A(0.2, 0, i * 0.15), { size = V(4.4, 6, 4.4), color = ({ "8a3a2a", "a8542a", "6a2a34" })[i], mat = M.CrackedLava }) end cyl(m, cf, 13.5, 0.8, "5a4636", M.Grass) Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(0, 5, 0), "ffffff", nil, { tr = 1 }), "ff7a3a", 30, 1.3) end
function B.finger(m, cf)
	local c, mat = "b8b4d0", M.Marble local a = cf for i, q in { { 9.6, 14, 0.1 }, { 8.4, 12, 0.34 }, { 7, 9, 0.5 } } do a = a * A(-q[3], 0, 0) Kit.mesh(m, "Rock_Rectangle_05", a * CF(0, q[2] / 2, 0), { size = V(q[1], q[2] * 1.06, q[1] * 0.94), color = shade(c, i * -0.05), mat = mat }) P(m, q[1] * 0.9, 0.8, q[1] * 0.86, a * CF(0, q[2], 0), "7a74a0", M.Slate) a = a * CF(0, q[2], 0) end
	P(m, 5, 4.6, 0.6, a * CF(0, -3, 3.4) * A(0.1, 0, 0), "d8d4ec", M.Marble) for i = 0, 2 do P(m, 0.5, 4, 0.3, cf * CF(-2 + i * 2, 5 + i * 1.4, -4.7) * A(0, 0, 0.3 - i * 0.3), "8ad0ff", NEON) end
end

---------------------------------------------------------------- сборка
local function scaleModel(m, cf: CFrame, s: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = cf:ToObjectSpace(d.CFrame)
			d.Size *= s
			d.CFrame = cf * (rel.Rotation + rel.Position * s)
		elseif d:IsA("PointLight") then d.Range = math.min(60, d.Range * s) end
	end
end
-- мелочь, через которую камера и так видит; всё высокое и крупное игра делает прозрачным, если оно закрыло героя
local TALL = 9
--- Ставит предмет расстановки; y — высота земли.
function L.build(parent, o, y: number)
	local m = Instance.new("Model")
	m.Name = o.t
	local cf = CF(o.x, y, o.z) * A(0, o.yaw or 0, 0)
	local f = B[o.t]
	if not f then error("нет строителя: " .. tostring(o.t)) end
	f(m, cf, o, Rng.new(`{o.t}{math.floor(o.x * 3)}/{math.floor(o.z * 3)}`))
	local s = o.s or 1
	if s ~= 1 then scaleModel(m, cf, s) end
	-- преграды
	for _, b in Layout.shapes(o) do
		local h = (b.h or 16) * (if b.h then s else 1)
		if b.w then Kit.wall(m, V(b.w * s, h, b.d * s), cf * CF(b.x * s, h / 2 - 1, b.z * s), "Solid")
		else
			local p = Kit.wall(m, V(h, b.r * 2 * s, b.r * 2 * s), cf * CF(b.x * s, h / 2 - 1, b.z * s) * A(0, 0, pi / 2), "Solid")
			p.Shape = Enum.PartType.Cylinder
		end
	end
	local top = 0
	for _, d in m:GetChildren() do if d:IsA("BasePart") and d.Name ~= "Solid" and d.Transparency < 0.9 then top = math.max(top, d.Position.Y + d.Size.Magnitude * 0.35 - y) end end
	if top > TALL then m:SetAttribute("Tall", true) end
	m.Parent = parent
	return m
end
--- Мост островов: настил, перила, кристаллы. Настил твёрдый.
function L.bridge(parent, r)
	local m = Instance.new("Model")
	m.Name = "Bridge"
	local n = math.max(4, math.floor(r.len / 9))
	local ux, uz = r.dx / r.len, r.dz / r.len
	local prev
	for i = 0, n do
		local t = r.t0 * r.len + (r.t1 - r.t0) * r.len * i / n
		local p = V(r.ax + ux * t, WorldMap.bridgeY(r, t), r.az + uz * t)
		if prev then
			local mid, dir = (p + prev) / 2, p - prev
			local cf = CFrame.lookAt(mid, mid + dir)
			P(m, 15, 1.2, dir.Magnitude + 0.7, cf * CF(0, -0.65, 0), if i % 2 == 0 then "8a80b4" else "7c72a6", M.Marble, { solid = true, name = "Deck" })
			P(m, 9, 0.3, dir.Magnitude * 0.5, cf * CF(0, -0.02, 0), "a89cd4", M.Marble)
			for s = -1, 1, 2 do P(m, 0.9, 1.2, dir.Magnitude + 0.4, cf * CF(s * 7.4, 0.5, 0), "6a6094", M.Slate) Kit.wall(m, V(0.8, 9, dir.Magnitude + 0.6), cf * CF(s * 7.7, 4, 0), "Rail") end
			if i % 3 == 1 then for s = -1, 1, 2 do P(m, 1.5, 3.4, 1.5, cf * CF(s * 7.4, 1.6, 0), "5e5488", M.Slate) Kit.mesh(m, "Gem_02", cf * CF(s * 7.4, 5, 0), { size = V(0.9, 2.2, 0.8), color = "a8d8ff", mat = NEON, name = "Float" }) if i % 6 == 1 then Kit.light(P(m, 0.2, 0.2, 0.2, cf * CF(s * 7.4, 5, 0), "ffffff", nil, { tr = 1 }), "9ac8ff", 20, 1) end end end
			if i % 2 == 0 then Kit.mesh(m, "Rock_Pile_03", cf * CF(0, -4.4, 0) * A(pi, i, 0), { size = V(10, 7, 9), color = "5a5078", mat = M.Slate }) end
		end
		prev = p
	end
	m.Parent = parent
	return m
end
--[[ Готовит постройку к жизни в мире: приходит клиенту целиком (Atomic), мелочь не отбрасывает теней и не ловит лучи.
Метки CollectionService: Fade — высокая, прячется, если заслонила героя; Alive — есть что оживлять (детали Float, Portal, Abyss, Lava, Pool, Cog или огонь с атрибутом Flicker). ]]
local ALIVE = { Float = true, Portal = true, Abyss = true, Lava = true, Pool = true, Cog = true }
function L.finish(m)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local alive = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
			if ALIVE[d.Name] then alive = true end
			if not d.CanCollide then
				d.CanQuery = false
				local s = d.Size
				local big = math.max(s.X, s.Y, s.Z)
				local mid = s.X + s.Y + s.Z - big - math.min(s.X, s.Y, s.Z)
				if big < 2.6 or mid < 0.6 or d.Material == NEON or d.Transparency > 0.5 then d.CastShadow = false end
			end
		elseif d:GetAttribute("Flicker") then alive = true end
	end
	if m:GetAttribute("Tall") then m:AddTag("Fade") end
	if alive then m:AddTag("Alive") end
	return m
end
--- Всё, что стоит в открытом мире: { {name, x, z, jobs = {fn(папка), …}}, … } — места из Data.places, затем Bridges и Roadside.
function L.sections()
	local out = {}
	local function add(name: string, x: number, z: number, list, f)
		local jobs = {}
		for _, it in list do table.insert(jobs, function(folder) return L.finish(f(folder, it)) end) end
		table.insert(out, { name = name, x = x, z = z, jobs = jobs })
	end
	local function item(folder, it) return L.build(folder, it, WorldMap.height(it.x, it.z) or 0) end
	for _, p in Data.list.places do add(p.id, p.x, p.z, Layout.place(p.id).items, item) end
	local b = WorldMap.bridges[1]
	add("Bridges", b.ax, b.az, WorldMap.bridges, L.bridge)
	add("Roadside", Data.places.hearth.x, Data.places.hearth.z, Layout.roadside(), item)
	return out
end
return L
