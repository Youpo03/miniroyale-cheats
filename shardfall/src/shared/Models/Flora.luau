--!nonstrict
--[[ Природа: деревья, кусты, камни, кристаллы. Виды совпадают с WorldMap.FLORA.
Flora.put(parent, вид, cf, s, вариант) → список деталей; cf — точка на земле. Вариант — любое целое, берётся по кругу.
Детали клонируются из заготовок, поэтому расстановка дешёвая: клиент ставит и убирает участки на ходу. ]]
local Kit = require(script.Parent.Kit)
local M = Enum.Material
local NEON = M.Neon
local V, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local Flora = {}

-- палитры текстур набора природы
local ORANGE = "rbxassetid://6900342670"
--[[ Деталь: { меш или форма (#Block, #Ball, #Cylinder), размер (число — множитель, вектор — точный), смещение низа {x,y,z}, поля }
поля: c цвет, m материал, tr прозрачность, tex палитра, r {x,y,z} поворот°, mid — y задаёт середину, fx — частицы ]]
-- оттенки листвы: множители к серо-зелёной палитре
local FRESH, LIME, DEEP, OLIVE, TEAL, MOSS = "b4ff66", "e6ff58", "80dc70", "ccdc68", "78f0b0", "9cd860"
local function pines(o)
	return {
		{ { "Tree_PolyPine_01", 0.72, nil, { tint = DEEP } } }, { { "Tree_PolyPine_02", 0.9, nil, { tint = "78d890" } } }, { { "Tree_PolyPine_03", 1.05, nil, { tint = DEEP } } }, { { "Tree_PolyPine_Sparse_02", 0.85, nil, { tint = "8cd880" } } }, { { "Tree_PolyPine_02", 1.05, nil, { tint = "90e070" } } },
	}
end
local SNOW, SNOWM = "dfeaf4", M.Snow
local function snowy(mesh: string, k: number, y: number)
	-- тёмная хвоя и белая шапка той же формы чуть выше
	return { { mesh, k, nil, { c = "4f6f78", m = M.Grass } }, { mesh, V(k * 0.97, k * 0.93, k * 0.97), { 0, y, 0 }, { c = SNOW, m = SNOWM } } }
end
local function cactus(h: number, arms)
	local out = { { "#Cylinder", V(h, 1.7, 1.7), { 0, h / 2, 0 }, { mid = true, r = { 0, 0, 90 }, c = "5a8a4a", m = M.Grass } }, { "#Ball", V(1.7, 1.7, 1.7), { 0, h, 0 }, { mid = true, c = "5a8a4a", m = M.Grass } } }
	for _, a in arms do
		local x, y, l = a[1], a[2], a[3]
		table.insert(out, { "#Cylinder", V(math.abs(x), 1.15, 1.15), { x / 2, y, 0 }, { mid = true, c = "568446", m = M.Grass } })
		table.insert(out, { "#Ball", V(1.15, 1.15, 1.15), { x, y, 0 }, { mid = true, c = "568446", m = M.Grass } })
		table.insert(out, { "#Cylinder", V(l, 1.15, 1.15), { x, y + l / 2, 0 }, { mid = true, r = { 0, 0, 90 }, c = "5a8a4a", m = M.Grass } })
		table.insert(out, { "#Ball", V(1.15, 1.15, 1.15), { x, y + l, 0 }, { mid = true, c = "5a8a4a", m = M.Grass } })
	end
	table.insert(out, { "Plant_Flowers_01", 0.5, { 0, h + 0.6, 0 }, { c = "ff6a8a" } })
	return out
end
local function gemtree(trunk: string, k: number, h: number, c1, c2)
	return {
		{ trunk, V(k, h, k), nil, { c = "4a3a6a", m = M.Slate, exact = true } },
		{ "Gem_Large_01", V(7, 9, 7), { 0, h * 0.78, 0 }, { c = c1, m = M.Glass, tr = 0.12, exact = true } },
		{ "Gem_Large_02", V(5, 5.4, 5), { 3.2, h * 0.62, 1 }, { c = c2, m = M.Glass, tr = 0.12, r = { 10, 40, -22 }, exact = true } },
		{ "Gem_Large_01", V(4.4, 6, 4.4), { -3, h * 0.66, -1 }, { c = c2, m = NEON, tr = 0.1, r = { -8, 0, 20 }, exact = true } },
	}
end
local function rock(c, m) return {
	{ { "Rock_Pile_01", 0.5, { 0, -0.5, 0 }, { c = c, m = m } } }, { { "Rock_Pile_02", 0.52, { 0, -0.5, 0 }, { c = c, m = m } } }, { { "Rock_Pile_03", 0.48, { 0, -0.5, 0 }, { c = c, m = m } } }, { { "Rock_Boulder_01", 0.62, { 0, -1, 0 }, { c = c, m = m } } }, { { "RockPile_Rounded_01", 1, { 0, -0.3, 0 }, { c = c, m = m } } },
} end
local function capped(c, m, cap)
	local out = rock(c, m)
	for _, q in out do
		local t = q[1]
		table.insert(q, { t[1], V(t[2] * 0.96, t[2] * 0.7, t[2] * 0.96), { 0, t[3][2] + (if t[1] == "RockPile_Rounded_01" then 1.05 else 1.9), 0 }, { c = cap, m = SNOWM } })
	end
	return out
end
local K = {
	tree_round = { { { "Tree_Round_01", 0.9, nil, { tint = FRESH } } }, { { "Tree_Round_02", 0.8, nil, { tint = LIME } } }, { { "Tree_Round_03", 0.95, nil, { tint = FRESH } } }, { { "Tree_Round_04", 0.9, nil, { tint = DEEP } } }, { { "Tree_Round_05", 0.78, nil, { tint = FRESH } } }, { { "Tree_01", 0.66, nil, { tint = LIME } } }, { { "Tree_04", 0.8, nil, { tint = MOSS } } }, { { "Tree_Round_01", 0.95, nil, { tex = ORANGE } } }, { { "Tree_02", 0.62, nil, { tint = FRESH } } } },
	tree_birch = { { { "Birch_Tree_Birch_01_trunk", 0.95 }, { "Birch_Tree_Birch_01_leaf_card", 0.95, { 0, 5.4, 0 }, { tint = "c8ff70" } } }, { { "Tree_Birch_02_trunk", 0.85 }, { "Tree_Birch_02_leaf_card", 0.85, { 0, 3.2, 0 }, { tint = "d8ff80" } } } },
	tree_pine = pines(),
	tree_swamp = { { { "Tree_Swamp_01", 0.72 } }, { { "Tree_Swamp_02", 0.72 }, { "Tree_Vines_01", 1.3, { 1.6, 9, 0 }, { tint = MOSS } } }, { { "Tree_Swamp_01", V(0.95, 0.6, 0.95) }, { "Terrain_Swamp_Growth_01", 1.4, { 0, 0.1, 0 } } } },
	tree_willow = { { { "Willow_Tree_Willow_Medium_trunk", 0.75 }, { "Willow_Tree_Willow_Medium_leaf_card", 0.85, { 0, 3, 0 }, { tint = "a8cc68" } } } },
	tree_dead = { { { "Tree_Twisted_01", 2.7, { 0, -0.4, 0 }, { c = "5a4a3c", m = M.Wood } } }, { { "Tree_Pine_Dead_01", 0.5, nil, { c = "5e5044", m = M.Wood } } }, { { "branches_tree_dead02", V(2.2, 1.35, 2.2), { 0, -0.5, 0 }, { c = "564638", m = M.Wood } } }, { { "small_dead_tree", 2.8, { 0, -0.3, 0 }, { c = "5a4a3c", m = M.Wood } } } },
	tree_snow = { snowy("Tree_PolyPine_01", 0.72, 1.5), snowy("Tree_PolyPine_02", 0.9, 1.4), snowy("Tree_PolyPine_03", 1.05, 1.3), snowy("Tree_PolyPine_Sparse_02", 0.85, 1.3) },
	tree_burnt = { { { "Tree_Pine_Dead_01", 0.55, nil, { c = "2a2220", m = M.Basalt } } }, { { "Tree_Twisted_01", 3, { 0, -0.4, 0 }, { c = "2c2320", m = M.Basalt } }, { "#Ball", V(0.9, 0.9, 0.9), { 0, 3.4, -0.5 }, { mid = true, c = "ff6a2a", m = NEON, tr = 0.2 } } }, { { "Tree_Stump_03", 1.4, { 0, -0.2, 0 }, { c = "2a2220", m = M.Basalt } } }, { { "Tree_Pine_Dead_01", V(0.7, 0.42, 0.7), nil, { c = "332824", m = M.Basalt } } } },
	tree_crystal = { gemtree("Tree_Twisted_01", 6, 13, "ff9ae0", "9ad0ff"), gemtree("Tree_Twisted_02", 5, 11, "b08aff", "ff8ad8"), gemtree("small_dead_tree", 4, 12, "8ae0ff", "c0a0ff") },
	bush = { { { "Plant_Bush_01", 0.62, nil, { tint = FRESH } } }, { { "Plant_Bush_02", 0.55, nil, { tint = DEEP } } }, { { "Plant_Bush_03", 0.55, nil, { tint = LIME } } }, { { "Plant_Hedge_Bush_01", 0.85, nil, { tint = FRESH } } }, { { "Plant_Hedge_Bush_02", 1.1, nil, { tint = MOSS } } } },
	bush_dry = { { { "Plant_Hedge_Bush_02", 1, nil, { c = "a88a4a", m = M.Grass } } }, { { "Plant_PalmBush_01", 0.62, nil, { c = "9a8a48", m = M.Grass } } }, { { "Grass_03", 1, nil, { c = "b89a58", m = M.Grass } } }, { { "Plant_Reeds_02", 1.3, nil, { c = "c0a464", m = M.Grass } } } },
	bush_snow = { { { "Plant_Hedge_Bush_01", 0.8, nil, { c = "5a7a80", m = M.Grass } }, { "Plant_Hedge_Bush_01", V(0.76, 0.6, 0.76), { 0, 0.9, 0 }, { c = SNOW, m = SNOWM } } }, { { "Plant_Hedge_Bush_02", 1, nil, { c = "5a7a80", m = M.Grass } }, { "Plant_Hedge_Bush_02", V(0.96, 0.7, 0.96), { 0, 0.95, 0 }, { c = SNOW, m = SNOWM } } } },
	flowers = { { { "Flowers_01", 0.9 } }, { { "Flowers_02", 0.8 } }, { { "Plant_Flowers_01", 0.8 } }, { { "PurpleFlower", 0.7 } }, { { "Tree_Dandelion_03", 0.6 } } },
	fern = { { { "Plant_Fern_01", 0.95, nil, { tint = FRESH } } }, { { "Plant_Fern_02", 0.9, nil, { tint = LIME } } }, { { "Plant_Fern_03", 1.3, nil, { tint = FRESH } } }, { { "Plant_02", 1, nil, { tint = DEEP } } }, { { "Grass_03", 0.8, nil, { tint = LIME } } } },
	reeds = { { { "Plant_Reeds_01", 1.5, nil, { tint = OLIVE } } }, { { "Plant_Reeds_02", 1.7, nil, { tint = MOSS } } }, { { "Plant_05", 1.1, nil, { tint = OLIVE } } } },
	mushrooms = { { { "Mushroom_Small_01", 0.7 } }, { { "Mushroom_Small_04", 1 } }, { { "Plant_Mushrooms_02", 1.1 } }, { { "Plant_Mushrooms_05", 1.3 } }, { { "Plant_Mushrooms_01", 1.3 } } },
	mushroom_big = { { { "Mushroom_Giant_01", 1 } }, { { "Mushroom_Giant_02", 1 } }, { { "Mushroom_Giant_05", 1.1 } }, { { "Mushroom_Giant_04", 1.2 } } },
	glowplant = {
		{ { "Plant_Fern_02", 0.9, nil, { c = "5a4a9a", m = M.Grass } }, { "GlowingOrb_05", 0.8, { 0, 1.6, 0 }, { c = "8af0ff", m = NEON } }, { "GlowingOrb_05", 0.5, { 0.9, 1.1, 0.4 }, { c = "ff9af0", m = NEON } } },
		{ { "Plant_Mushrooms_03", 1.3, nil, { c = "7a6ad0", m = M.SmoothPlastic } }, { "GlowingOrb_05", 0.45, { 0, 3.6, 0 }, { c = "c0a0ff", m = NEON } } },
		{ { "Plant_06", 0.6, nil, { c = "4a6aa8", m = M.Grass } }, { "GlowingOrb_05", 0.6, { 0, 1.5, 0 }, { c = "a0ffd8", m = NEON } } },
	},
	log = { { { "Tree_Log_01", 0.62 } }, { { "Tree_Log_02", 0.75 } }, { { "Tree_Stump_01", 0.8 } } },
	cactus = { cactus(6.4, { { 1.9, 2.6, 2.2 }, { -1.8, 3.4, 1.5 } }), cactus(5, { { -1.8, 2, 1.8 } }), cactus(7.4, { { 2, 3.6, 2 }, { -1.9, 2.4, 2.8 } }) },
	bones = { { { "BonePile_02", 1.1, nil, { c = "d8cfb8" } } }, { { "Bone_Rib_01", 0.7, { 0, -1, 0 }, { c = "d8cfb8" } }, { "Bone_Rib_01", 0.6, { 0, -1, 3 }, { c = "d0c6ae" } } }, { { "Bone_Skull_01", 0.3, { 0, -0.3, 0 }, { c = "ddd4bc" } } }, { { "BonePile_01", 1.2, nil, { c = "d8cfb8" } } } },
	rock = { { { "Rock_Pile_01", 0.5, { 0, -0.5, 0 } } }, { { "Rock_Pile_02", 0.52, { 0, -0.5, 0 } } }, { { "Rock_Pile_03", 0.48, { 0, -0.5, 0 } } }, { { "Rock_Boulder_01", 0.62, { 0, -1, 0 } } }, { { "RockPile_Rounded_01", 1, { 0, -0.3, 0 } } } },
	rock_small = { { { "Rock_Small_01", 0.9, { 0, -0.2, 0 } } }, { { "Rock_04", 1.4, { 0, -0.2, 0 } } }, { { "Rock_Rounded_01", 0.7, { 0, -0.2, 0 } } } },
	rock_red = rock("b0683e", M.Sandstone), rock_snow = capped("6a7a8a", M.Slate, SNOW), rock_ash = rock("3e3634", M.Basalt),
	rock_isle = { { { "Rock_Pile_02", 0.52, { 0, -0.5, 0 }, { c = "5a5078", m = M.Slate } } }, { { "Rock_Pile_03", 0.48, { 0, -0.5, 0 }, { c = "5a5078", m = M.Slate } }, { "Gem_Spike_02", 0.6, { 1.4, 2.6, 0 }, { c = "b08aff", m = NEON, r = { 0, 0, -20 } } } }, { { "Rock_Boulder_01", 0.55, { 0, -1, 0 }, { c = "62588a", m = M.Slate } } } },
	ice_spike = { { { "Gem_Spike_01", 1, { 0, -0.6, 0 }, { c = "a8dcff", m = M.Glass, tr = 0.14 } } }, { { "Gem_Spike_02", 1.3, { 0, -0.5, 0 }, { c = "bfe6ff", m = M.Glass, tr = 0.14 } } }, { { "Stalagmite_05", 1.5, { 0, -0.3, 0 }, { c = "b4deff", m = M.Ice, tr = 0.08 } } }, { { "Gem_Large_01", 1.1, { 0, -1, 0 }, { c = "9ad4ff", m = M.Glass, tr = 0.14, r = { 8, 0, 10 } } } } },
	obsidian = { { { "Gem_Spike_01", 0.95, { 0, -0.6, 0 }, { c = "1c1622", m = M.Glass, refl = 0.12 } } }, { { "Gem_Spike_02", 1.3, { 0, -0.5, 0 }, { c = "221a28", m = M.Glass, refl = 0.12 } }, { "Gem_02", 0.7, { 1.2, -0.4, 0.5 }, { c = "ff6a2a", m = NEON, r = { 0, 0, -18 } } } }, { { "Stalagmite_06", 1.7, { 0, -0.3, 0 }, { c = "1e1820", m = M.Basalt } } } },
	crystal = { { { "Gem_Spike_01", 0.7, { 0, -0.4, 0 }, { c = "b08aff", m = NEON, tr = 0.08 } } }, { { "Gem_Large_01", 0.9, { 0, -0.6, 0 }, { c = "ff9ae0", m = M.Glass, tr = 0.12 } }, { "Gem_02", 1, { 1.7, -0.2, 0.3 }, { c = "ffc0f0", m = NEON, r = { 0, 0, -16 } } } }, { { "Gem_Spike_02", 1, { 0, -0.5, 0 }, { c = "8ad0ff", m = NEON, tr = 0.08 } } } },
	spire = { { { "Stalagmite_01", V(3, 4.4, 3), { 0, -1, 0 }, { c = "b8703e", m = M.Sandstone } } }, { { "Stalagmite_06", V(3.4, 5, 3.4), { 0, -1, 0 }, { c = "a8623a", m = M.Sandstone } } }, { { "RockPile_Pillar_01", V(1.3, 2, 1.3), { 0, -1, 0 }, { c = "b8703e", m = M.Sandstone } } } },
	vent = { { { "Volcanic_01", 0.62, { 0, -0.3, 0 }, { c = "3a302e", m = M.Basalt } }, { "#Cylinder", V(0.5, 2.3, 2.3), { 0, 1.85, 0 }, { mid = true, r = { 0, 0, 90 }, c = "ff6a20", m = NEON, fx = "smoke" } } } },
}
Flora.K = K
function Flora.count(kind: string): number return #(K[kind] or K.bush) end

local protos = {}
--- Заготовка вида: { {деталь, смещение, размер} }.
local function proto(kind: string, v: number)
	local list = K[kind] or K.bush
	local i = (v - 1) % #list + 1
	local key = kind .. i
	local q = protos[key]
	if q then return q end
	q = {}
	for _, d in list[i] do
		local name, k, off, o = d[1], d[2], d[3] or { 0, 0, 0 }, d[4] or {}
		local size, p
		local r = o.r or { 0, 0, 0 }
		local rot = A(rad(r[1]), rad(r[2]), rad(r[3]))
		if string.sub(name, 1, 1) == "#" then
			size = k
			p = Kit.part(nil, size, CF(), o.c, o.m, { shape = string.sub(name, 2), tr = o.tr, refl = o.refl, name = kind })
		else
			size = if o.exact then k else Kit.size(name) * k
			p = Kit.mesh(nil, name, CF(), { size = size, color = o.c, mat = o.m, tr = o.tr, refl = o.refl, name = kind, tint = o.tint, tex = o.tex })
		end
		if o.fx == "smoke" then Kit.emitter(p, { tex = "smoke", colors = { "5a4a44", "2a2422" }, size = { 1, 4 }, tr = { { 0, 0.5 }, { 1, 1 } }, life = { 2, 3.4 }, rate = 5, speed = { 3, 5 }, spread = 12, light = 0, influence = 1, dir = "Right" }) end
		local cf = CF(off[1], off[2] + (if o.mid then 0 else size.Y / 2), off[3]) * rot
		table.insert(q, { p, cf, size })
	end
	protos[key] = q
	return q
end
Flora.proto = proto
--- Ставит растение или камень; into — список, куда дописать детали.
function Flora.put(parent, kind: string, cf: CFrame, s: number?, v: number?, into)
	s = s or 1
	local out = into or {}
	for _, q in proto(kind, v or 1) do
		local p = q[1]:Clone()
		p.Size = q[3] * s
		p.CFrame = cf * (q[2].Rotation + q[2].Position * s)
		p.Parent = parent
		table.insert(out, p)
	end
	return out
end
return Flora
