--!nonstrict
--[[ Строение монстров и жителей. Monsters.get(look, arch) -> шаблон Rig. Модель смотрит в сторону -Z, начало координат — земля под ногами.
Размер look.size применяется при показе (Rig:spawn), здесь всё строится в росте обычного героя. ]]
local Rig = require(script.Parent.Rig)
local Kit = require(script.Parent.Kit)
local M = Enum.Material
local V, shade, mix = Vector3.new, Kit.shade, Kit.mix
local rad = math.rad
local function C(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local c = CFrame.new(x, y, z)
	if rx or ry or rz then c *= CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0)) end
	return c
end
local Monsters = {}
local B = {}
local NEON = M.Neon

--- Пара светящихся глаз.
local function eyes(r, bone, x, y, z, s, color, mat)
	for i = -1, 1, 2 do r:orb(bone, V(s, s, s * 0.6), C(x * i, y, z), color, mat or NEON, { shadow = false }) end
end
--- Скелет двуногого: ширина плеч, высоты суставов.
local function biped(r, o)
	local hip, waist, neck, sh, w, hw, up, fo = o.hip, o.waist, o.neck, o.shoulder, o.width, o.hipW, o.upper, o.thigh
	r:bone("root", nil, C(0, hip, 0))
	r:bone("torso", "root", C(0, waist - hip, 0, -(o.lean or 0)))
	r:bone("head", "torso", C(0, neck - waist, o.neckZ or 0, o.lean or 0))
	for i, s in { "L", "R" } do
		local k = if i == 1 then -1 else 1
		r:bone("arm" .. s, "torso", C(w * k, sh - waist, 0, (o.lean or 0) * 0.6, 0, (o.armOut or 6) * k))
		r:bone("fore" .. s, "arm" .. s, C(0, -up, 0, o.elbow or 12))
		r:bone("hand" .. s, "fore" .. s, C(0, -(o.fore or up), 0))
		r:bone("leg" .. s, "root", C(hw * k, 0, 0))
		r:bone("shin" .. s, "leg" .. s, C(0, -fo, 0))
	end
end
--- Оружие в правую руку; лук — в левую.
local WEAPON_H = 0
local function weapon(r, look, s)
	local n = look.weapon
	WEAPON_H = 0
	if not n then return end
	r:bone("weapon", "handR", C(0, -0.1, -0.1, -90))
	if n == "bow" then
		r:bone("bow", "handL", C(0, 0, -0.1, -90))
		local bow = require(script.Parent.Weapons).build({ b = `bow_{look.bowTier or 1}` })
		for _, p in bow:GetChildren() do if p.Name ~= "Handle" then r:add("bow", p, p.CFrame) end end
		return
	end
	local size = Kit.size(n)
	s = s or 1
	-- рукоять в ладони: у длинного оружия держим ближе к середине
	local long = size.Y > 5.5
	local grip = if long then size.Y * 0.36 else size.Y * 0.14
	r:mesh("weapon", n, C(0, (size.Y / 2 - grip) * s, 0), { s = s })
	WEAPON_H = size.Y
	if look.shield then
		r:bone("shield", "handL", C(-0.25, 0.25, 0, 0, 90))
		r:mesh("shield", look.shield, C(0, 0, 0.2), { s = 0.85 * s })
	end
end
Monsters.biped, Monsters.eyes = biped, eyes

---------------------------------------------------------------- люди, нежить, рыцари
local STYLE = {}
function B.humanoid(k)
	local r = Rig.new("humanoid")
	local st = k.style or "raider"
	biped(r, { hip = 2.35, waist = 2.55, neck = 4.25, shoulder = 3.95, width = 1.02, hipW = 0.45, upper = 0.95, fore = 0.9, thigh = 1.15, armOut = 7 })
	STYLE[st](r, k)
	weapon(r, k, k.weaponScale)
	return r:done({ anim = "biped", height = 5.4, bow = k.weapon == "bow", two = (WEAPON_H or 0) > 5.5 })
end
--- Тело в одежде: штаны, сапоги, куртка, рукава, голова.
local function body(r, o)
	local skin, cloth, pants, boot = o.skin, o.cloth, o.pants or shade(o.cloth, -0.35), o.boot or "3a2c22"
	local slim = o.slim or 1
	r:box("root", V(1.35 * slim, 0.6, 0.9), C(0, 0.05, 0), pants)
	r:block("torso", V(1.6 * slim, 1.75, 1.05), C(0, 0.82, 0), cloth, o.clothMat)
	for _, s in { "L", "R" } do
		r:limb("leg" .. s, V(0.78 * slim, 1.35, 0.85), C(0, -0.5, 0), pants)
		r:limb("shin" .. s, V(0.7 * slim, 1.2, 0.78), C(0, -0.45, 0), if o.bare then skin else boot)
		r:box("shin" .. s, V(0.72, 0.36, 1.15), C(0, -1.02, -0.18), boot)
		r:limb("arm" .. s, V(0.68 * slim, 1.2, 0.72), C(0, -0.4, 0), if o.sleeve == false then skin else cloth, o.clothMat)
		r:limb("fore" .. s, V(0.58 * slim, 1.05, 0.62), C(0, -0.4, 0), o.fore or skin)
		r:ball("hand" .. s, V(0.52, 0.5, 0.55), C(0, 0, 0), o.glove or skin)
	end
	if o.head ~= false then
		r:orb("head", V(1.12, 1.25, 1.15), C(0, 0.6, 0), skin)
		r:box("head", V(0.5, 0.35, 0.7), C(0, 0.12, -0.05), skin) -- шея и подбородок
	end
	if o.eyes then eyes(r, "head", 0.26, 0.66, -0.52, 0.2, o.eyes, o.eyeMat) end
	if o.belt then
		r:box("root", V(1.5 * slim, 0.28, 1.02), C(0, 0.33, 0), o.belt, M.Leather)
		r:box("root", V(0.34, 0.34, 0.12), C(0, 0.33, -0.52), o.buckle or "d8b060", M.Metal)
	end
end
--- Длинная одежда: раструб до земли.
local function robe(r, color, o)
	o = o or {}
	r:mesh("root", "Tree_Stump_01", C(0, -0.92, 0), { size = V((o.w or 2.3), 3.1, (o.d or 2.0)), color = color, mat = o.mat or M.Fabric })
	if o.trim then r:mesh("root", "Tree_Stump_01", C(0, -1.72, 0), { size = V((o.w or 2.3) * 1.07, 1.1, (o.d or 2.0) * 1.07), color = o.trim, mat = M.Fabric }) end
end
--- Плащ за спиной на отдельной кости.
local function cape(r, color, o)
	o = o or {}
	r:bone("cape", "torso", C(0, 1.5, 0.5, -(o.tilt or 7)))
	r:part("cape", V(1.9 * (o.w or 1), 0.5, 0.12), C(0, -0.2, 0.02), shade(color, 0.08), M.Fabric)
	r:part("cape", V(2.1 * (o.w or 1), 1.4, 0.12), C(0, -1.1, 0.08, -4), color, M.Fabric)
	r:part("cape", V(2.35 * (o.w or 1), 1.5 * (o.l or 1), 0.12), C(0, -2.4, 0.2, -6), shade(color, -0.12), M.Fabric)
end
local function hood(r, color, dark)
	r:drop("head", V(1.62, 1.95, 1.7), C(0, 0.72, 0.08), color, M.Fabric)
	r:orb("head", V(1.05, 1.15, 0.5), C(0, 0.55, -0.55), dark or "0c0a10", nil, { shadow = false })
end
local function pads(r, color, s, mat)
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:mesh("arm" .. n, "Rock_Rounded_01", C(0.12 * q, 0.12, 0, 0, 0, -14 * q), { size = V(1.15, 0.62, 1.2) * (s or 1), color = color, mat = mat or M.Metal })
	end
end

function STYLE.zombie(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, sleeve = false, bare = true, eyes = "d8f0a0", boot = shade(k.skin, -0.25), belt = "4a3a28" })
	r:box("torso", V(0.7, 0.5, 0.2), C(0.25, 0.55, -0.48, 0, 0, 20), shade(k.skin, -0.3))
	r:mesh("torso", "Bone_Ribs_01", C(-0.2, 0.75, -0.42, 0, 90, 0), { size = V(0.5, 0.8, 1), color = "d8d0b8" })
	r:box("head", V(0.7, 0.18, 0.2), C(0, 0.22, -0.5), "2a1c1c")
	r:mesh("head", "Moss_Patch_01", C(0.1, 1.15, 0.15), { size = V(1.1, 0.6, 1.1), color = shade(k.cloth, -0.4) })
	r:mesh("armL", "Moss_Patch_01", C(-0.1, 0.05, 0), { size = V(0.9, 0.5, 0.9), color = "4a6a3a" })
end
function STYLE.witch(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, eyes = "b0ff5a", slim = 0.9 })
	robe(r, k.cloth, { trim = shade(k.cloth, 0.25) })
	r:spike("head", V(0.24, 0.75, 0.24), C(0, 0.5, -0.75, -75), k.skin)
	r:mesh("head", "Rock_Flat_02", C(0, 1.08, 0), { size = V(2.6, 0.22, 2.5), color = k.cloth, mat = M.Fabric })
	r:mesh("head", "Stalagmite_06", C(0, 1.75, 0.18, 12), { size = V(1.5, 2.2, 1.5), color = shade(k.cloth, 0.06), mat = M.Fabric })
	r:box("head", V(1.3, 0.2, 1.3), C(0, 1.25, 0.04), "8a5aa0")
	r:mesh("head", "Plant_Grass_02", C(0, 0.35, 0.35, 160), { size = V(1.5, 1.4, 0.9), color = "8a8a90" })
end
function STYLE.raider(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, sleeve = false, belt = "3a2618", eyes = "2a1a14", eyeMat = M.SmoothPlastic })
	r:mesh("head", "Rock_Rounded_01", C(0, 1.05, 0.03, -6), { size = V(1.5, 0.66, 1.56), color = "a83228", mat = M.Fabric })
	r:box("head", V(1.3, 0.22, 1.32), C(0, 0.82, 0), "8a2820", M.Fabric)
	r:box("head", V(0.3, 0.7, 0.16), C(0.3, 0.7, 0.68, 20, 0, 12), "8a2820", M.Fabric)
	r:box("head", V(0.95, 0.5, 0.35), C(0, 0.3, -0.45), "3a2c2a", M.Fabric)
	r:part("torso", V(0.32, 2.1, 1.16), C(0, 0.8, 0, 0, 0, 36), "3a2618", M.Leather)
	r:mesh("armL", "Rock_Rounded_01", C(-0.1, 0.15, 0, 0, 0, 14), { size = V(1.2, 0.6, 1.15), color = "5a5048", mat = M.Metal })
	r:spike("armL", V(0.22, 0.7, 0.22), C(-0.25, 0.5, 0, 0, 0, 25), "c8c0b0", M.Metal)
	r:spike("armL", V(0.2, 0.55, 0.2), C(-0.45, 0.25, 0, 0, 0, 60), "c8c0b0", M.Metal)
end
function STYLE.cultist(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, fore = k.cloth })
	robe(r, k.cloth, { trim = shade(k.cloth, -0.35) })
	hood(r, k.cloth)
	eyes(r, "head", 0.24, 0.58, -0.78, 0.18, k.glow or "ffd060")
	r:part("torso", V(0.55, 2.3, 0.1), C(0, 0.3, -0.56), shade(k.cloth, -0.4), M.Fabric)
	r:mesh("torso", "Jewel_03", C(0, 1.05, -0.6, 90), { size = V(0.5, 0.12, 0.5), color = k.glow or "ffd060", mat = NEON })
	r:box("root", V(1.6, 0.24, 1.15), C(0, 0.42, 0), "d8b060", M.Fabric)
end
function STYLE.knight(r, k)
	local m, cl = k.metal, k.cloth
	body(r, { skin = m, cloth = m, pants = shade(m, -0.3), boot = shade(m, -0.15), fore = m, glove = shade(m, -0.3), clothMat = M.Metal, head = false })
	r:block("torso", V(1.78, 1.15, 1.25), C(0, 1.15, -0.02), shade(m, 0.1), M.Metal)
	r:box("torso", V(1.5, 0.3, 1.18), C(0, 0.45, 0), shade(m, -0.25), M.Metal)
	pads(r, shade(m, 0.14), 1.15)
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:box("root", V(0.72, 0.9, 0.3), C(0.4 * q, -0.25, -0.45, 10), m, M.Metal)
		r:spike("arm" .. n, V(0.28, 0.75, 0.28), C(0.35 * q, 0.45, 0, 0, 0, -30 * q), shade(m, 0.2), M.Metal)
		r:mesh("shin" .. n, "Rock_Rounded_01", C(0, 0.08, -0.3, -80), { size = V(0.72, 0.3, 0.7), color = shade(m, 0.15), mat = M.Metal })
	end
	r:part("root", V(0.8, 1.5, 0.08), C(0, -0.65, -0.62, 5), cl, M.Fabric)
	r:egg("head", V(1.32, 1.65, 1.42), C(0, 0.68, 0), m, M.Metal)
	r:box("head", V(1.0, 0.14, 0.4), C(0, 0.68, -0.58), "0a0a0e", nil, { shadow = false })
	r:box("head", V(0.2, 0.75, 0.3), C(0, 0.42, -0.68), shade(m, 0.2), M.Metal)
	eyes(r, "head", 0.25, 0.68, -0.79, 0.2, k.glow or "80e0ff")
	r:spike("head", V(0.3, 1.1, 0.55), C(0, 1.62, 0.15, 14), cl, M.Fabric)
	cape(r, cl)
end
function STYLE.shaman(r, k)
	body(r, { skin = k.skin, cloth = "7a8a98", bare = false, belt = "5a4a3a" })
	robe(r, "8a9aa8", { w = 2.1, d = 1.8 })
	r:mesh("torso", "Plant_Hedge_Bush_02", C(0, 1.35, 0.05), { size = V(2.7, 1.15, 1.9), color = k.cloth })
	r:mesh("root", "Plant_Hedge_Bush_01", C(0, 0.25, 0), { size = V(2.0, 0.7, 1.6), color = shade(k.cloth, -0.1) })
	r:mesh("head", "Bone_Skull_02", C(0, 0.75, -0.25, 0, 90, 0), { size = V(1.7, 1.5, 1.5), color = "e8e0cc" })
	eyes(r, "head", 0.28, 0.72, -0.72, 0.18, "70d8ff")
end
function STYLE.statue(r, k)
	local m = k.metal
	body(r, { skin = m, cloth = m, pants = shade(m, -0.12), boot = shade(m, -0.2), fore = m, clothMat = M.Marble })
	r:block("torso", V(1.8, 1.0, 1.25), C(0, 1.2, 0), shade(m, 0.08), M.Marble)
	pads(r, "c8a050", 1.1)
	r:box("root", V(1.6, 0.35, 1.1), C(0, 0.35, 0), "c8a050", M.Metal)
	r:part("root", V(0.9, 1.4, 0.12), C(0, -0.6, -0.56, 4), "c8a050", M.Metal)
	eyes(r, "head", 0.26, 0.66, -0.54, 0.22, k.glow)
	r:mesh("torso", "Jewel_03", C(0, 1.2, -0.66, 90), { size = V(0.55, 0.14, 0.6), color = k.glow, mat = NEON })
	r:mesh("head", "Rock_Rounded_01", C(0, 1.02, 0.02), { size = V(1.3, 0.55, 1.34), color = "c8a050", mat = M.Metal })
	for i = -2, 2 do r:spike("head", V(0.2, 0.85 - math.abs(i) * 0.12, 0.2), C(0.26 * i, 1.35 - math.abs(i) * 0.05, -0.42 + math.abs(i) * 0.12, -8, 0, -12 * i), "e0bc68", M.Metal) end
	r:mesh("foreL", "Shield_Ornate_02", C(-0.45, -0.4, -0.1, 0, 90), { s = 0.8 })
end
function STYLE.mage(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, eyes = k.glow })
	robe(r, k.cloth, { trim = "d8b860" })
	r:part("torso", V(0.6, 2.6, 0.1), C(0, 0.2, -0.56), "d8b860", M.Fabric)
	r:part("torso", V(0.42, 2.6, 0.12), C(0, 0.2, -0.58), shade(k.cloth, 0.2), M.Fabric)
	r:mesh("torso", "Rock_Flat_02", C(0, 1.65, 0.1, 10), { size = V(2.3, 0.4, 1.8), color = shade(k.cloth, -0.25), mat = M.Fabric })
	r:mesh("head", "Plant_Bush_03", C(0, 0.98, 0.12), { size = V(1.35, 0.85, 1.4), color = "5a3a2a" })
	r:spike("head", V(0.4, 0.8, 0.35), C(0, 0.02, -0.42, 160), "5a3a2a")
	cape(r, shade(k.cloth, -0.2), { w = 0.95 })
end
function STYLE.skeleton(r, k)
	local b = k.bone
	local dark = "1a1412"
	r:mesh("root", "Bone_Spine_02", C(0, 0.1, 0), { size = V(1.25, 0.55, 0.7), color = shade(b, -0.08) })
	r:limb("torso", V(0.28, 1.3, 0.3), C(0, 0.35, 0.12), shade(b, -0.12))
	for i = 0, 3 do r:box("torso", V(1.35 - i * 0.1, 0.17, 0.85 - i * 0.06), C(0, 1.45 - i * 0.3, -0.05, 8), if i % 2 == 0 then b else shade(b, -0.1)) end
	r:box("torso", V(0.2, 1.1, 0.16), C(0, 1.0, -0.48), shade(b, 0.1))
	r:box("torso", V(1.95, 0.22, 0.32), C(0, 1.52, 0), b)
	r:orb("head", V(1.18, 1.15, 1.2), C(0, 0.72, 0.04), b)
	r:box("head", V(0.72, 0.38, 0.6), C(0, 0.22, -0.28), shade(b, -0.06))
	for i = -1, 1, 2 do r:orb("head", V(0.34, 0.36, 0.2), C(0.25 * i, 0.68, -0.53), dark, nil, { shadow = false }) end
	eyes(r, "head", 0.25, 0.68, -0.6, 0.15, k.glow or "ff6a4a")
	r:spike("head", V(0.16, 0.22, 0.12), C(0, 0.46, -0.58), dark, nil, { shadow = false })
	for i = -2, 2 do r:box("head", V(0.09, 0.16, 0.06), C(i * 0.12, 0.24, -0.58), "f0ead8", nil, { shadow = false }) end
	for _, s in { "L", "R" } do
		r:mesh("arm" .. s, "Bone_01", C(0, -0.45, 0), { size = V(0.36, 1.15, 0.36), color = b })
		r:mesh("fore" .. s, "Bone_02", C(0, -0.42, 0), { size = V(0.32, 1.05, 0.32), color = b })
		r:ball("hand" .. s, V(0.36, 0.36, 0.38), C(0, 0, 0), shade(b, -0.08))
		r:mesh("leg" .. s, "Bone_01", C(0, -0.55, 0), { size = V(0.42, 1.35, 0.42), color = b })
		r:mesh("shin" .. s, "Bone_02", C(0, -0.5, 0), { size = V(0.36, 1.2, 0.36), color = b })
		r:box("shin" .. s, V(0.42, 0.22, 0.85), C(0, -1.06, -0.2), shade(b, -0.08))
	end
	if k.cloth then
		r:part("root", V(1.3, 1.6, 0.1), C(0, -0.75, -0.42, 6), k.cloth, M.Fabric)
		r:part("root", V(1.3, 1.7, 0.1), C(0, -0.8, 0.42, -6), shade(k.cloth, -0.1), M.Fabric)
		pads(r, k.cloth, 1, M.Fabric)
		if not k.helmet then hood(r, k.cloth, "1a1412") eyes(r, "head", 0.24, 0.58, -0.8, 0.18, k.glow or "80ff9a") end
	else
		r:part("root", V(0.75, 1.0, 0.1), C(0.1, -0.45, -0.36, 6, 0, 4), "5a4636", M.Fabric)
		r:mesh("armL", "Rock_Rounded_01", C(-0.08, 0.1, 0, 0, 0, 12), { size = V(0.95, 0.45, 0.95), color = "6a625a", mat = M.CorrodedMetal })
	end
	if k.helmet then
		r:mesh("head", "Rock_Rounded_01", C(0, 1.08, 0.04), { size = V(1.5, 0.75, 1.55), color = "c8a040", mat = M.Metal })
		r:mesh("head", "Rock_Flat_02", C(0, 0.92, 0), { size = V(1.8, 0.14, 1.85), color = "a88430", mat = M.Metal })
		r:orb("head", V(0.36, 0.36, 0.3), C(0, 1.18, -0.72), "ffe8a0", NEON)
	end
end
function STYLE.mummy(r, k)
	local a, b = k.cloth, shade(k.cloth, -0.18)
	body(r, { skin = a, cloth = a, pants = b, boot = b, fore = b, clothMat = M.Fabric, eyes = "70ffd0" })
	for i = 0, 3 do r:box("torso", V(1.68, 0.14, 1.12), C(0, 0.2 + i * 0.38, 0, 0, 0, if i % 2 == 0 then 7 else -6), b, M.Fabric) end
	for i = 0, 2 do r:box("head", V(1.18, 0.12, 1.18), C(0, 0.3 + i * 0.36, 0, 0, 0, if i % 2 == 0 then 8 else -8), b, M.Fabric) end
	r:box("torso", V(1.95, 0.35, 1.3), C(0, 1.62, 0), k.metal, M.Metal)
	r:box("head", V(1.35, 0.3, 1.35), C(0, 1.12, 0), k.metal, M.Metal)
	for i = -1, 1, 2 do r:part("head", V(0.22, 1.3, 0.9), C(0.66 * i, 0.55, 0.12, 0, 0, 8 * i), "2f6a8a", M.Fabric) end
	r:spike("head", V(0.24, 0.6, 0.24), C(0, 1.4, -0.6, -20), k.metal, M.Metal)
	r:part("root", V(0.85, 1.6, 0.1), C(0, -0.7, -0.52, 4), "2f6a8a", M.Fabric)
	r:box("root", V(1.55, 0.3, 1.1), C(0, 0.36, 0), k.metal, M.Metal)
end
function STYLE.pharaoh(r, k)
	local g, cl = k.metal, k.cloth
	body(r, { skin = "4a3428", cloth = "4a3428", pants = cl, boot = g, fore = "4a3428", eyes = k.glow })
	r:mesh("root", "Tree_Stump_01", C(0, -0.75, 0), { size = V(2.1, 2.4, 1.7), color = cl, mat = M.Fabric })
	r:part("root", V(0.7, 1.9, 0.12), C(0, -0.8, -0.86, 8), g, M.Metal)
	for i = 0, 2 do r:mesh("torso", "Rock_Flat_02", C(0, 1.62 - i * 0.18, 0), { size = V(2.5 - i * 0.3, 0.2, 1.75 - i * 0.12), color = if i == 1 then "2a6a9a" else g, mat = M.Metal }) end
	r:mesh("torso", "Jewel_02", C(0, 0.95, -0.56, 90), { size = V(0.8, 0.2, 0.55), color = "38d0c0", mat = NEON })
	for i, s in { "L", "R" } do
		r:box("fore" .. s, V(0.78, 0.45, 0.82), C(0, -0.45, 0), g, M.Metal)
		r:box("arm" .. s, V(0.85, 0.35, 0.9), C(0, -0.25, 0), g, M.Metal)
	end
	-- немес: полосатый платок
	r:drop("head", V(1.9, 1.5, 1.6), C(0, 0.9, 0.14), g, M.Fabric)
	for i = -1, 1, 2 do
		r:part("head", V(0.5, 1.7, 0.3), C(0.72 * i, 0.1, -0.12, 0, 0, 7 * i), "2a6a9a", M.Fabric)
		r:part("head", V(0.52, 0.18, 0.34), C(0.7 * i, 0.3, -0.12, 0, 0, 7 * i), g, M.Fabric)
		r:part("head", V(0.52, 0.18, 0.34), C(0.75 * i, -0.2, -0.12, 0, 0, 7 * i), g, M.Fabric)
	end
	r:box("head", V(0.24, 0.8, 0.24), C(0, -0.2, -0.55, -10), g, M.Metal)
	-- солнечный диск над головой
	r:bone("halo", "head", C(0, 1.9, 0.5))
	r:part("halo", V(0.18, 2.1, 2.1), C(0, 0.3, 0, 0, 90, 0), k.glow, NEON, { shape = "Cylinder" })
	for i = 0, 7 do
		local a = i / 8 * 360
		r:spike("halo", V(0.24, 0.85, 0.2), C(0, 0.3, 0, 0, 0, a) * CFrame.new(0, 1.4, 0), g, M.Metal)
	end
	cape(r, cl, { l = 1.05 })
end
function STYLE.queen(r, k)
	local m, cl = k.metal, k.cloth
	body(r, { skin = k.skin, cloth = cl, eyes = k.glow, slim = 0.86, fore = cl })
	r:mesh("root", "Tree_Stump_01", C(0, -0.95, 0.1), { size = V(3.1, 3.2, 3.0), color = cl, mat = M.Fabric })
	r:mesh("root", "Tree_Stump_01", C(0, -0.4, 0.02), { size = V(2.1, 2.1, 1.7), color = shade(cl, 0.3), mat = M.Ice })
	r:mesh("torso", "Plant_Hedge_Bush_01", C(0, 1.55, 0.1), { size = V(2.3, 0.7, 1.5), color = "eef8ff" })
	r:mesh("torso", "Jewel_05", C(0, 1.05, -0.58, 90), { size = V(0.45, 0.14, 0.7), color = k.glow, mat = NEON })
	r:mesh("head", "Tree_Stump_01", C(0, 0.2, 0.42, -8), { size = V(1.5, 2.6, 0.9), color = "d8ecf8" })
	r:mesh("head", "Rock_Rounded_01", C(0, 1.05, 0.12), { size = V(1.35, 0.6, 1.4), color = "d8ecf8" })
	for i = -2, 2 do r:gem("head", V(0.26, 1.5 - math.abs(i) * 0.32, 0.26), C(i * 0.3, 1.65 - math.abs(i) * 0.12, -0.3 + math.abs(i) * 0.12, 0, 0, -13 * i), k.glow, M.Glass, { tr = 0.1 }) end
	r:box("head", V(1.3, 0.2, 1.2), C(0, 1.1, 0), m, M.Metal)
	cape(r, "c8e8fa", { w = 1.25, l = 1.2 })
	for i, s in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		for j = 1, 3 do r:shard("arm" .. s, V(0.3, 1.0 - j * 0.18, 0.3), C((0.05 + j * 0.15) * q, 0.35 - j * 0.1, 0.1 * j, 0, 0, -28 * q * j * 0.7), k.glow, M.Glass, { tr = 0.12 }) end
	end
end
function STYLE.king(r, k)
	local m, g = k.metal, k.glow
	STYLE.knight(r, k)
	for i = -2, 2 do r:horn("head", V(0.35, 1.7 - math.abs(i) * 0.3, 0.5), C(i * 0.34, 1.75 - math.abs(i) * 0.16, 0.05, 0, 90, -18 * i), shade(m, 0.22), M.Metal) end
	r:box("head", V(1.45, 0.28, 1.5), C(0, 1.12, 0), shade(m, 0.3), M.Metal)
	for i = -1, 1 do r:mesh("head", "Jewel_03", C(i * 0.42, 1.14, -0.74 + math.abs(i) * 0.08, 90), { size = V(0.28, 0.12, 0.36), color = g, mat = NEON }) end
	r:mesh("torso", "Gem_Spike_02", C(0, 1.05, -0.62, -90), { size = V(0.9, 0.8, 0.9), color = g, mat = NEON })
	r:part("torso", V(0.1, 1.2, 0.1), C(0.45, 0.7, -0.62, 0, 0, 34), g, NEON, { shadow = false })
	r:part("torso", V(0.1, 1.1, 0.1), C(-0.42, 0.75, -0.62, 0, 0, -42), g, NEON, { shadow = false })
	pads(r, shade(m, 0.1), 1.55)
	for i, s in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		for j = 0, 2 do r:horn("arm" .. s, V(0.36, 1.2 - j * 0.2, 0.5), C((0.2 + j * 0.22) * q, 0.65 - j * 0.16, 0, 0, if q > 0 then 0 else 180, -20 - j * 22), shade(m, 0.25), M.Metal) end
	end
end
--- Жители: look = { skin, cloth, pants, hair, hairKind, beard, apron, hat, robe, trim, … }
function STYLE.npc(r, k)
	body(r, { skin = k.skin, cloth = k.cloth, pants = k.pants, boot = k.boot, fore = k.fore or k.cloth, belt = k.belt or "4a3424", eyes = k.eyes or "2a201c", eyeMat = if k.glow then NEON else M.SmoothPlastic, slim = k.slim })
	if k.robe then robe(r, k.robe, { trim = k.trim }) end
	if k.fat then r:orb("torso", V(1.9, 1.7, 1.75), C(0, 0.5, -0.12), k.cloth) end
	if k.apron then
		r:part("torso", V(1.25, 1.3, 0.12), C(0, 0.75, -0.58 - (k.fat and 0.32 or 0)), k.apron, M.Fabric)
		r:part("root", V(1.35, 1.3, 0.1), C(0, -0.45, -0.52 - (k.fat and 0.2 or 0), 5), shade(k.apron, -0.08), M.Fabric)
	end
	if k.vest then for i = -1, 1, 2 do r:part("torso", V(0.6, 1.7, 1.14), C(0.56 * i, 0.82, 0), k.vest, M.Leather) end end
	if k.scarf then r:mesh("torso", "Rock_Flat_02", C(0, 1.68, 0), { size = V(1.7, 0.42, 1.5), color = k.scarf, mat = M.Fabric }) end
	if k.pads then pads(r, k.pads, 1.1) end
	if k.armor then
		r:block("torso", V(1.75, 1.2, 1.2), C(0, 1.1, 0), k.armor, M.Metal)
		for i = -1, 1, 2 do r:box("root", V(0.7, 0.85, 0.3), C(0.4 * i, -0.2, -0.42, 8), k.armor, M.Metal) end
	end
	if k.cape then cape(r, k.cape) end
	local hair = k.hair
	if hair then
		local hk = k.hairKind or "short"
		r:mesh("head", "Rock_Rounded_01", C(0, 1.08, 0.08), { size = V(1.32, 0.62, 1.36), color = hair })
		if hk == "short" then r:box("head", V(1.24, 0.6, 0.45), C(0, 0.72, 0.42), hair)
		elseif hk == "long" then
			r:mesh("head", "Tree_Stump_01", C(0, 0.05, 0.42, -6), { size = V(1.5, 2.6, 0.85), color = hair })
			for i = -1, 1, 2 do r:limb("head", V(0.28, 1.2, 0.5), C(0.58 * i, 0.45, 0.02), hair) end
		elseif hk == "bun" then
			r:box("head", V(1.24, 0.6, 0.45), C(0, 0.72, 0.42), hair)
			r:orb("head", V(0.7, 0.7, 0.7), C(0, 1.35, 0.45), hair)
		elseif hk == "tail" then
			r:box("head", V(1.24, 0.6, 0.45), C(0, 0.72, 0.42), hair)
			r:drop("head", V(0.5, 1.5, 0.5), C(0, 0.35, 0.85, 200), hair)
		elseif hk == "mess" then r:mesh("head", "Plant_Bush_01", C(0, 1.2, 0.1), { size = V(1.7, 1.1, 1.6), color = hair }) end
	end
	if k.beard then
		r:drop("head", V(0.95, k.beard == "long" and 1.7 or 0.85, 0.6), C(0, k.beard == "long" and -0.25 or 0.08, -0.42, 180), k.beardColor or hair or "b0a8a0")
	end
	if k.hat == "straw" then
		r:mesh("head", "Rock_Flat_02", C(0, 1.12, 0), { size = V(2.5, 0.2, 2.5), color = "d8b868", mat = M.Fabric })
		r:mesh("head", "Rock_Rounded_01", C(0, 1.38, 0), { size = V(1.3, 0.6, 1.3), color = "d8b868", mat = M.Fabric })
	elseif k.hat == "wizard" then
		r:mesh("head", "Rock_Flat_02", C(0, 1.12, 0), { size = V(2.4, 0.22, 2.3), color = k.hatColor, mat = M.Fabric })
		r:mesh("head", "Stalagmite_06", C(0, 1.85, 0.2, 14), { size = V(1.5, 2.3, 1.5), color = k.hatColor, mat = M.Fabric })
	elseif k.hat == "turban" then
		r:mesh("head", "Plant_Hedge_Bush_01", C(0, 1.18, 0.02), { size = V(1.75, 0.9, 1.7), color = k.hatColor, mat = M.Fabric })
		r:mesh("head", "Jewel_03", C(0, 1.2, -0.84, 90), { size = V(0.3, 0.1, 0.4), color = "ff5a4a", mat = NEON })
	elseif k.hat == "hood" then hood(r, k.hatColor or k.cloth, if k.glow then nil else k.skin) if k.glow then eyes(r, "head", 0.24, 0.58, -0.8, 0.18, k.glow) end
	elseif k.hat == "tricorn" then
		r:mesh("head", "Rock_Flat_02", C(0, 1.18, 0), { size = V(2.2, 0.35, 1.9), color = k.hatColor, mat = M.Fabric })
		r:mesh("head", "Rock_Rounded_01", C(0, 1.4, 0), { size = V(1.25, 0.6, 1.25), color = k.hatColor, mat = M.Fabric })
	elseif k.hat == "helmet" then
		r:mesh("head", "Rock_Rounded_01", C(0, 1.05, 0.04), { size = V(1.46, 0.8, 1.5), color = k.hatColor, mat = M.Metal })
		r:box("head", V(0.2, 0.7, 0.2), C(0, 0.7, -0.66), k.hatColor, M.Metal)
	elseif k.hat == "crownlet" then
		r:box("head", V(1.25, 0.16, 1.25), C(0, 1.0, 0), "e8c060", M.Metal)
		r:mesh("head", "Jewel_03", C(0, 1.02, -0.64, 90), { size = V(0.26, 0.1, 0.34), color = k.glow or "ff9a4a", mat = NEON })
	end
	if k.glasses then
		for i = -1, 1, 2 do r:part("head", V(0.08, 0.4, 0.4), C(0.27 * i, 0.64, -0.6, 0, 90, 0), "e8c060", M.Metal, { shape = "Cylinder" }) r:part("head", V(0.1, 0.3, 0.3), C(0.27 * i, 0.64, -0.61, 0, 90, 0), "a0e0ff", M.Glass, { shape = "Cylinder", tr = 0.3 }) end
	end
	if k.goggles then
		r:box("head", V(1.28, 0.16, 1.28), C(0, 0.98, 0), "4a3424", M.Leather)
		for i = -1, 1, 2 do r:part("head", V(0.2, 0.44, 0.44), C(0.26 * i, 0.98, -0.66, 0, 90, 0), "c8963a", M.Metal, { shape = "Cylinder" }) r:part("head", V(0.24, 0.32, 0.32), C(0.26 * i, 0.98, -0.67, 0, 90, 0), "8affc0", NEON, { shape = "Cylinder" }) end
	end
	if k.blindfold then r:box("head", V(1.24, 0.3, 1.24), C(0, 0.66, 0), k.trim or "c0d8ff", M.Fabric) r:part("head", V(0.26, 1.1, 0.08), C(0.24, 0.2, 0.68, 8, 0, 6), k.trim or "c0d8ff", M.Fabric) end
	if k.mask then r:box("head", V(1.2, 0.5, 0.36), C(0, 0.3, -0.44), shade(k.cloth, -0.3), M.Fabric) end
	if k.leaf then for i = -1, 1, 2 do r:mesh("head", "Plant_Grass_02", C(0.3 * i, 1.4, 0.1, 0, i * 40, -i * 20), { size = V(0.7, 0.8, 0.6), color = "6ac04a" }) end r:orb("torso", V(0.6, 0.55, 0.6), C(0.95, 1.95, 0.1), "8ad06a", M.Glass) end
	if k.back then r:mesh("torso", k.back, C(0, 0.9, 0.95, 0, k.backRot or 0, 0), { size = k.backSize or V(1.4, 1.5, 0.9) }) end
	if k.wings then
		for i = -1, 1, 2 do for j = 0, 3 do r:shard("torso", V(0.5, 2.2 - j * 0.35, 0.16), C((0.7 + j * 0.35) * i, 1.5 - j * 0.4, 0.7, 10, 0, -(35 + j * 20) * i), k.wings, M.Glass, { tr = 0.25 }) end end
	end
end

---------------------------------------------------------------- гоблины
function B.goblin(k)
	local r = Rig.new("goblin")
	local sk, cl = k.skin, k.cloth
	local big = k.brute
	biped(r, { hip = 1.35, waist = 1.5, neck = if big then 3.1 else 2.75, shoulder = if big then 2.95 else 2.6, width = if big then 1.25 else 0.85, hipW = 0.42, upper = 0.75, fore = 0.75, thigh = 0.65, armOut = if big then 14 else 10, lean = 14, neckZ = -0.15, elbow = 22 })
	local w = if big then 1.45 else 1
	r:box("root", V(1.15 * w, 0.55, 0.9), C(0, 0, 0), cl, M.Leather)
	r:part("root", V(0.8, 0.75, 0.1), C(0, -0.4, -0.45, 8), shade(cl, 0.12), M.Fabric)
	r:part("root", V(0.8, 0.7, 0.1), C(0, -0.4, 0.45, -8), shade(cl, -0.1), M.Fabric)
	r:egg("torso", V(1.45 * w, 1.6 * (if big then 1.12 else 1), 1.15 * w), C(0, 0.62, 0, 180), sk)
	r:part("torso", V(0.26, 1.75, 1.2 * w), C(0, 0.65, 0, 0, 0, 38), shade(cl, -0.2), M.Leather)
	if big then
		r:orb("torso", V(1.7, 1.35, 1.45), C(0, 0.42, -0.25), shade(sk, 0.12))
		r:mesh("armL", "Rock_Rounded_01", C(-0.15, 0.2, 0, 0, 0, 16), { size = V(1.5, 0.75, 1.45), color = "6a6058", mat = M.Metal })
		for j = 0, 2 do r:spike("armL", V(0.26, 0.85, 0.26), C(-0.15 - j * 0.25, 0.75 - j * 0.2, 0, 0, 0, 10 + j * 28), "e0d8c0") end
	end
	for _, s in { "L", "R" } do
		local a = if big then 1.5 else 1
		r:limb("arm" .. s, V(0.48 * a, 0.95, 0.5 * a), C(0, -0.3, 0), sk)
		r:limb("fore" .. s, V(0.5 * a, 0.95, 0.52 * a), C(0, -0.32, 0), shade(sk, -0.08))
		r:box("fore" .. s, V(0.56 * a, 0.3, 0.58 * a), C(0, -0.42, 0), shade(cl, -0.1), M.Leather)
		r:ball("hand" .. s, V(0.5, 0.46, 0.52) * (if big then 1.35 else 1), C(0, 0, 0), sk)
		r:limb("leg" .. s, V(0.55 * w, 0.85, 0.6 * w), C(0, -0.28, 0), shade(sk, -0.06))
		r:limb("shin" .. s, V(0.46 * w, 0.7, 0.5 * w), C(0, -0.25, 0), sk)
		r:box("shin" .. s, V(0.52 * w, 0.28, 0.95), C(0, -0.56, -0.18), shade(cl, -0.25), M.Leather)
	end
	-- голова: крупная, с ушами и носом
	local hs = if big then 1.05 else 1.1
	r:orb("head", V(1.45, 1.22, 1.3) * hs, C(0, 0.5, -0.1), sk)
	r:box("head", V(1.0, 0.36, 0.9) * hs, C(0, 0.12, -0.28), shade(sk, 0.06))
	r:spike("head", V(0.3, 0.75, 0.32), C(0, 0.42, -0.85, -65), shade(sk, 0.1))
	for i = -1, 1, 2 do
		r:spike("head", V(0.42, 1.35, 0.2), C(1.05 * i, 0.72, 0.05, -10, 0, -68 * i), sk)
		r:spike("head", V(0.22, 0.95, 0.12), C(1.0 * i, 0.72, -0.05, -10, 0, -68 * i), "c86a6a")
		r:spike("head", V(0.13, 0.36, 0.13), C(0.3 * i, 0.32, -0.72), "f0e8d0")
	end
	r:box("head", V(1.05, 0.18, 0.4), C(0, 0.86, -0.55, 12), shade(sk, -0.18))
	eyes(r, "head", 0.3, 0.64, -0.68, 0.26, k.glow or "ffe04a")
	if k.hood then r:drop("head", V(1.75, 1.5, 1.6), C(0, 0.85, 0.15), cl, M.Fabric) end
	if k.mask then
		r:mesh("head", "Bone_Skull_01", C(0, 0.75, -0.35, 0, 90), { size = V(1.9, 1.6, 1.6), color = "e8dcc0" })
		r:mesh("torso", "Plant_Grass_02", C(0, 1.25, 0.3, 150), { size = V(1.8, 1.3, 0.9), color = "b04a3a" })
	end
	if k.sack then
		r:orb("torso", V(1.9, 2.0, 1.7), C(0, 0.95, 1.05), "9a7038", M.Fabric)
		r:mesh("torso", "Coins_01", C(0, 1.95, 1.05), { size = V(1.2, 0.35, 1.1), color = "ffd84a", mat = M.Metal })
		r:box("torso", V(0.9, 0.3, 0.9), C(0, 1.8, 1.05), "7a5428", M.Fabric)
	end
	if k.crown then
		-- король носит осколок в кастрюле
		r:mesh("head", "Cauldron_01", C(0, 1.25, 0, 172, 20, 6), { size = V(1.75, 1.35, 1.75) })
		r:gem("head", V(0.5, 1.1, 0.5), C(0, 2.2, 0), "80e8ff", NEON)
		r:mesh("torso", "Bone_Skull_Jaw_01", C(0, 0.95, -0.85), { size = V(1.3, 0.5, 0.4) })
		cape(r, "8a2a3a", { w = 0.95 })
	end
	if k.banner then
		r:limb("torso", V(0.16, 4.2, 0.16), C(0.35, 2.1, 0.75, -6), "8a6a42", M.Wood)
		r:part("torso", V(1.5, 1.9, 0.08), C(-0.45, 3.1, 0.86, -6), cl, M.Fabric)
		r:mesh("torso", "Jewel_03", C(-0.45, 3.2, 0.8, 84), { size = V(0.5, 0.1, 0.6), color = "ffd86a", mat = NEON })
	end
	if k.monocle then
		r:part("head", V(0.1, 0.46, 0.46), C(0.28, 0.42, -0.72, 0, 90), "ffd86a", M.Metal, { shape = "Cylinder" })
		r:part("head", V(0.12, 0.34, 0.34), C(0.28, 0.42, -0.73, 0, 90), "c8f0ff", M.Glass, { shape = "Cylinder", tr = 0.4 })
		for i = -1, 1, 2 do r:box("torso", V(0.34, 0.26, 0.12), C(i * 0.2, 1.24, -0.62, 0, 0, i * 18), k.trim or "e0b040", M.Fabric) end
		r:part("torso", V(0.72, 1.2, 0.1), C(0, 0.6, -0.6), "e8e0d0", M.Fabric)
	end
	weapon(r, k, if big then 1.05 else 0.82)
	return r:done({ anim = "biped", height = if k.crown then 4.6 else 3.9, bow = k.weapon == "bow", hunch = true })
end

---------------------------------------------------------------- звери
function B.wolf(k)
	local r = Rig.new("wolf")
	local f, b = k.fur, k.belly
	local tr = if k.ghost then 0.35 else nil
	local mt = if k.ghost then NEON else nil
	local o = { tr = tr }
	r:bone("root", nil, C(0, 2.1, 0))
	r:bone("chest", "root", C(0, 0.1, -0.9))
	r:bone("head", "chest", C(0, 0.55, -0.75, 6))
	r:bone("jaw", "head", C(0, -0.12, -0.35))
	r:bone("tail", "root", C(0, 0.25, 1.45, -35))
	for i, n in { "FL", "FR", "BL", "BR" } do
		local x, z = if i % 2 == 1 then -0.5 else 0.5, if i < 3 then -0.25 else 1.05
		local p = if i < 3 then "chest" else "root"
		r:bone("leg" .. n, p, C(x, -0.25, z, if i < 3 then 0 else 8))
		r:bone("shin" .. n, "leg" .. n, C(0, -0.85, 0, if i < 3 then -4 else -16))
		r:limb("leg" .. n, V(0.5, 1.2, if i < 3 then 0.6 else 0.85), C(0, -0.32, 0), f, mt, o)
		r:limb("shin" .. n, V(0.34, 1.05, 0.4), C(0, -0.42, 0), shade(f, -0.12), mt, o)
		r:box("shin" .. n, V(0.42, 0.24, 0.6), C(0, -0.9, -0.1), shade(f, -0.3), mt, o)
	end
	r:egg("root", V(1.35, 2.5, 1.35), C(0, 0, 0.35, 90), f, mt, o)
	r:egg("chest", V(1.6, 1.9, 1.65), C(0, 0.12, -0.05, -90), f, mt, o)
	r:box("root", V(0.95, 0.5, 2.2), C(0, -0.45, 0.1), b, mt, o)
	r:mesh("chest", "Plant_Bush_01", C(0, 0.55, 0.05, -20), { size = V(1.75, 1.5, 1.5), color = shade(f, -0.15), tr = tr, mat = mt })
	r:orb("head", V(1.05, 0.98, 1.1), C(0, 0.25, -0.12), f, mt, o)
	r:box("head", V(0.52, 0.42, 0.95), C(0, 0.12, -0.85), shade(f, 0.08), mt, o)
	r:box("head", V(0.26, 0.2, 0.2), C(0, 0.24, -1.32), "1a1616", nil, { shadow = false })
	r:box("jaw", V(0.44, 0.2, 0.8), C(0, -0.1, -0.4), b, mt, o)
	for i = -1, 1, 2 do
		if k.ears == "cat" then r:cone("head", V(0.55, 0.8, 0.34), C(0.36 * i, 0.86, 0.02, 4, 0, -14 * i), f, mt, o) r:cone("head", V(0.3, 0.5, 0.2), C(0.36 * i, 0.82, -0.12, 4, 0, -14 * i), b, mt, o)
		else r:spike("head", V(0.34, 0.75, 0.2), C(0.34 * i, 0.82, 0.05, 8, 0, -12 * i), shade(f, -0.1), mt, o) end
		r:spike("head", V(0.08, 0.26, 0.08), C(0.17 * i, -0.12, -1.15, 180), "f4f0e4")
	end
	eyes(r, "head", 0.3, 0.38, -0.56, 0.18, k.eye or "ffd24a")
	if k.tail == "cat" then
		r:limb("tail", V(0.26, 1.3, 0.26), C(0, 0.25, 0.45, 62), f, mt, o)
		r:limb("tail", V(0.24, 1.1, 0.24), C(0, 0.95, 1.0, 12), shade(f, 0.1), mt, o)
		r:orb("tail", V(0.34, 0.34, 0.34), C(0, 1.5, 1.08), b, mt, o)
	elseif k.tail == "big" then
		r:egg("tail", V(1.05, 2.3, 1.05), C(0, 0.35, 0.8, 68), f, mt, o)
		r:egg("tail", V(0.7, 0.95, 0.7), C(0, 0.78, 1.75, 68), b, mt, o)
	else r:egg("tail", V(0.55, 1.7, 0.55), C(0, 0.15, 0.55, 75), f, mt, o) end
	if k.crown then
		r:box("head", V(0.95, 0.2, 0.95), C(0, 0.78, -0.05), "ffcf5a", M.Metal)
		r:mesh("head", "Jewel_03", C(0, 0.8, -0.56, 90), { size = V(0.24, 0.1, 0.3), color = "40e0d0", mat = NEON })
		r:mesh("chest", "Rock_Flat_02", C(0, 0.35, -0.55, -70), { size = V(1.7, 0.3, 1.4), color = "ffcf5a", mat = M.Metal })
	end
	if k.hot then
		for j = 0, 3 do r:spike("root", V(0.3, 0.9, 0.3), C(0, 0.75, -0.6 + j * 0.55, 30), "ff7a2a", NEON, { shadow = false }) end
		r:box("chest", V(0.5, 0.12, 1.1), C(0, -0.72, 0), "ff9a3a", NEON, { shadow = false })
	end
	return r:done({ anim = "quad", height = 3.4, flame = k.hot })
end
function B.toad(k)
	local r = Rig.new("toad")
	local s, b = k.skin, k.belly
	r:bone("root", nil, C(0, 1.25, 0))
	r:bone("head", "root", C(0, 0.35, -0.7))
	r:bone("jaw", "head", C(0, -0.25, 0))
	r:bone("throat", "root", C(0, -0.25, -1.1))
	r:egg("root", V(2.5, 2.6, 1.9), C(0, 0, 0.3, 72), s)
	r:orb("root", V(2.2, 1.5, 2.3), C(0, -0.35, 0.05), b)
	r:orb("head", V(2.0, 1.1, 1.6), C(0, 0.05, -0.2), s)
	r:box("jaw", V(1.85, 0.3, 1.3), C(0, -0.18, -0.28), b)
	r:box("head", V(1.8, 0.1, 1.45), C(0, -0.22, -0.28), "4a2a2a", nil, { shadow = false })
	r:orb("throat", V(1.3, 0.8, 0.9), C(0, 0, 0), shade(b, 0.1))
	for i = -1, 1, 2 do
		r:orb("head", V(0.7, 0.75, 0.7), C(0.65 * i, 0.55, -0.2), s)
		r:orb("head", V(0.52, 0.52, 0.4), C(0.7 * i, 0.6, -0.44), k.glow or "ffc83a", if k.glow then NEON else nil)
		r:box("head", V(0.12, 0.36, 0.12), C(0.72 * i, 0.6, -0.62), "14100c", nil, { shadow = false })
	end
	for j, p in { { 0.7, 0.75, 0.6 }, { -0.6, 0.8, 0.9 }, { 0.1, 0.95, 1.0 }, { -0.8, 0.45, 0.2 }, { 0.9, 0.35, 1.0 }, { 0.2, 0.9, 0.2 } } do r:ball("root", V(0.4, 0.35, 0.4), C(p[1], p[2], p[3]), if k.glow and j % 2 == 0 then k.glow else shade(s, -0.2), if k.glow and j % 2 == 0 then NEON else nil) end
	for i, n in { "FL", "FR", "BL", "BR" } do
		local q = if i % 2 == 1 then -1 else 1
		if i < 3 then
			r:bone("leg" .. n, "root", C(0.95 * q, -0.25, -0.65, 0, 0, 14 * q))
			r:bone("shin" .. n, "leg" .. n, C(0, -0.5, 0))
			r:limb("leg" .. n, V(0.5, 0.8, 0.55), C(0, -0.25, 0), s)
			r:box("shin" .. n, V(0.75, 0.24, 0.8), C(0.05 * q, -0.4, -0.15), shade(s, -0.12))
		else
			r:bone("leg" .. n, "root", C(1.05 * q, -0.1, 0.85, 0, 0, 0))
			r:bone("shin" .. n, "leg" .. n, C(0.35 * q, 0.05, -0.75))
			r:egg("leg" .. n, V(0.8, 1.7, 0.95), C(0.25 * q, 0.05, -0.05, 62, 0, 0), s)
			r:limb("shin" .. n, V(0.45, 1.35, 0.5), C(0, -0.45, 0.45, -48), shade(s, -0.08))
			r:box("shin" .. n, V(0.85, 0.24, 1.25), C(0.1 * q, -1.05, 0.35), shade(s, -0.15))
		end
	end
	return r:done({ anim = "toad", height = 2.8 })
end

---------------------------------------------------------------- гады
local function legs(r, n, o)
	-- n пар ног: сустав у тела, колено вверх, ступня вниз
	for i = 1, n do
		local t = if n > 1 then (i - 1) / (n - 1) else 0.5
		local yaw = o.from + (o.to - o.from) * t
		for q = -1, 1, 2 do
			local id = (if q < 0 then "L" else "R") .. i
			r:bone("leg" .. id, "root", C(o.x * q, o.y, o.z0 + (o.z1 - o.z0) * t, 0, -yaw * q, 0) * C(0, 0, 0, 0, 0, o.up * q))
			r:bone("shin" .. id, "leg" .. id, C(o.l1 * q, 0, 0, 0, 0, -(o.up + o.down) * q))
			r:limb("leg" .. id, V(o.w, o.l1 * 1.12, o.w), C(o.l1 * 0.5 * q, 0, 0, 0, 0, 90), o.color, o.mat)
			r:spike("shin" .. id, V(o.w * 0.85, o.l2 * 1.1, o.w * 0.85), C(o.l2 * 0.5 * q, 0, 0, 0, 0, -90 * q), o.tip or o.color, o.mat)
		end
	end
end
function B.spider(k)
	local r = Rig.new("spider")
	local b, m = k.body, k.mark
	r:bone("root", nil, C(0, 1.35, 0))
	r:bone("abdomen", "root", C(0, 0.15, 0.7, -12))
	r:bone("head", "root", C(0, 0, -0.75))
	r:orb("root", V(1.35, 0.95, 1.4), C(0, 0, 0), b)
	r:egg("abdomen", V(2.0, 2.4, 1.75), C(0, 0.35, 1.05, 82), shade(b, 0.05))
	for j = 0, 2 do r:mesh("abdomen", "Jewel_03", C(0, 1.18 - j * j * 0.05, 0.55 + j * 0.55, 90 - 12 + j * 12), { size = V(0.55 - j * 0.1, 0.1, 0.55), color = m, mat = NEON }) end
	r:orb("head", V(1.0, 0.8, 0.85), C(0, 0, -0.1), shade(b, -0.1))
	for i = -1, 1, 2 do
		r:orb("head", V(0.26, 0.26, 0.2), C(0.2 * i, 0.18, -0.46), m, NEON, { shadow = false })
		r:orb("head", V(0.16, 0.16, 0.14), C(0.4 * i, 0.26, -0.34), m, NEON, { shadow = false })
		r:orb("head", V(0.13, 0.13, 0.12), C(0.12 * i, 0.38, -0.36), m, NEON, { shadow = false })
		r:horn("head", V(0.2, 0.65, 0.3), C(0.2 * i, -0.38, -0.42, 180, 90 * i, 0), "c8c0a0")
	end
	legs(r, 4, { from = 50, to = -50, x = 0.5, y = 0.1, z0 = -0.5, z1 = 0.45, up = 38, down = 72, l1 = 1.35, l2 = 2.2, w = 0.26, color = b, tip = shade(b, -0.25) })
	return r:done({ anim = "spider", height = 2.4, pairs = 4 })
end
function B.scorpion(k)
	local r = Rig.new("scorpion")
	local s, t = k.shell, k.tail
	r:bone("root", nil, C(0, 1.0, 0))
	r:box("root", V(1.9, 0.75, 1.5), C(0, 0, -0.5), s)
	r:box("root", V(1.7, 0.65, 0.9), C(0, 0.04, 0.5), shade(s, -0.1))
	r:box("root", V(1.35, 0.55, 0.8), C(0, 0.06, 1.15), shade(s, -0.16))
	r:box("root", V(1.5, 0.3, 1.0), C(0, 0.4, -0.5), shade(s, 0.15))
	eyes(r, "root", 0.28, 0.3, -1.25, 0.2, "ff5a3a")
	local prev = "root"
	local pos = C(0, 0.2, 1.5, 22)
	for i = 1, 5 do
		r:bone("tail" .. i, prev, pos)
		r:block("tail" .. i, V(0.7 - i * 0.06, 0.95, 0.62 - i * 0.05), C(0, 0.4, 0), if i % 2 == 0 then t else shade(t, 0.15))
		prev, pos = "tail" .. i, C(0, 0.8, 0, -30)
	end
	r:horn("tail5", V(0.45, 1.1, 0.7), C(0, 1.1, -0.2, 0, -90, 0), "2a1a14")
	r:orb("tail5", V(0.6, 0.6, 0.6), C(0, 0.75, 0), "ffb04a", NEON)
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:bone("arm" .. n, "root", C(0.85 * q, 0.05, -1.0, 0, -28 * q, 0))
		r:bone("fore" .. n, "arm" .. n, C(0.35 * q, 0, -0.9, 0, 38 * q, 0))
		r:bone("claw" .. n, "fore" .. n, C(0.1 * q, 0, -1.05))
		r:limb("arm" .. n, V(0.42, 1.15, 0.42), C(0.17 * q, 0, -0.42, 90, 0, 20 * q), shade(s, -0.15))
		r:egg("fore" .. n, V(0.95, 1.4, 0.7), C(0, 0, -0.55, -90), s)
		r:horn("fore" .. n, V(0.4, 1.15, 0.5), C(-0.28 * q, 0, -1.45, -90, 0, if q > 0 then 90 else -90), shade(s, -0.25))
		r:horn("claw" .. n, V(0.4, 1.15, 0.5), C(0.22 * q, 0, -0.42, -90, 0, if q > 0 then -90 else 90), shade(s, -0.25))
	end
	legs(r, 3, { from = 35, to = -45, x = 0.8, y = -0.1, z0 = -0.4, z1 = 0.9, up = 28, down = 62, l1 = 0.95, l2 = 1.35, w = 0.26, color = shade(s, -0.2), tip = t })
	return r:done({ anim = "scorpion", height = 3, pairs = 3 })
end
function B.scarab(k)
	local r = Rig.new("scarab")
	local s = k.shell
	r:bone("root", nil, C(0, 0.75, 0))
	r:orb("root", V(1.5, 0.7, 1.9), C(0, -0.05, 0), "1c1a18")
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:bone("wing" .. n, "root", C(0.05 * q, 0.35, -0.45))
		r:egg("wing" .. n, V(0.95, 1.9, 0.85), C(0.36 * q, 0.02, 0.62, 90, 0, 6 * q), s, M.Metal)
	end
	r:orb("root", V(1.35, 0.8, 0.8), C(0, 0.12, -0.75), shade(s, -0.2), M.Metal)
	r:orb("root", V(0.8, 0.55, 0.6), C(0, 0, -1.2), "1c1a18")
	r:horn("root", V(0.3, 0.95, 0.4), C(0, 0.35, -1.45, -20, -90, 0), k.glow, M.Metal)
	eyes(r, "root", 0.28, 0.08, -1.45, 0.16, k.glow)
	r:orb("root", V(0.9, 0.3, 1.1), C(0, 0.18, 0.35), k.glow, NEON, { shadow = false })
	legs(r, 3, { from = 40, to = -45, x = 0.55, y = -0.1, z0 = -0.6, z1 = 0.6, up = 25, down = 60, l1 = 0.5, l2 = 0.8, w = 0.16, color = "1c1a18" })
	return r:done({ anim = "scarab", height = 1.6, pairs = 3 })
end
function B.worm(k)
	local r = Rig.new("worm")
	local s = k.skin
	r:bone("root", nil, C(0, 0, 0))
	r:mesh("root", "Rock_Pile_05", C(0, 0.25, 0), { size = V(4.4, 1.0, 4.2), color = shade(s, -0.35) })
	local prev, pos = "root", C(0, -0.6, 0, -10)
	for i = 1, 6 do
		r:bone("seg" .. i, prev, pos)
		local w = 2.1 - math.abs(i - 3) * 0.13
		r:mesh("seg" .. i, "Rock_Round_01", C(0, 0.55, 0, 0, i * 40, 0), { size = V(w, 1.35, w), color = if i % 2 == 0 then s else shade(s, -0.12) })
		if k.glow and i % 2 == 0 then r:mesh("seg" .. i, "Rock_Flat_02", C(0, 1.05, 0), { size = V(w * 0.95, 0.2, w * 0.95), color = k.glow, mat = NEON }) end
		if i > 1 and i < 6 then r:spike("seg" .. i, V(0.35, 0.8, 0.35), C(0, 0.7, w * 0.5, 55), shade(s, -0.35)) end
		prev, pos = "seg" .. i, C(0, 0.98, 0, if i < 3 then 6 else 17)
	end
	r:bone("head", prev, C(0, 1.0, 0, 18))
	r:orb("head", V(1.75, 1.0, 1.75), C(0, 0.35, 0), shade(s, -0.05))
	r:orb("head", V(1.3, 0.5, 1.3), C(0, 0.78, 0), "3a1420", nil, { shadow = false })
	for i = 1, 4 do
		local a = i * 90 + 45
		r:bone("jaw" .. i, "head", C(0, 0.55, 0, 0, a, 0) * C(0, 0, -0.65, -26))
		r:spike("jaw" .. i, V(0.95, 1.45, 0.4), C(0, 0.6, 0), s)
		r:spike("jaw" .. i, V(0.2, 0.7, 0.2), C(-0.18, 0.7, 0.24, 25), k.tooth)
		r:spike("jaw" .. i, V(0.2, 0.7, 0.2), C(0.18, 0.7, 0.24, 25), k.tooth)
	end
	if k.tentacle then
		for i = 1, 4 do
			local a = i * 90
			r:bone("tent" .. i, "root", C(0, 0, 0, 0, a, 0) * C(0, -0.2, -1.9, 22))
			r:bone("tip" .. i, "tent" .. i, C(0, 1.6, 0, -30))
			r:limb("tent" .. i, V(0.55, 1.9, 0.55), C(0, 0.75, 0), shade(s, 0.12))
			r:spike("tip" .. i, V(0.42, 1.9, 0.42), C(0, 0.75, 0), k.tooth, NEON)
		end
	end
	return r:done({ anim = "worm", height = 6.5, segs = 6 })
end

---------------------------------------------------------------- слизни, растения, деревья
function B.slime(k)
	local r = Rig.new("slime")
	local c = k.color
	r:bone("root", nil, C(0, 0, 0))
	r:bone("body", "root", C(0, 0, 0))
	r:mesh("body", "Rock_Round_01", C(0, 1.05, 0, 180), { size = V(2.7, 2.2, 2.6), color = c, mat = if k.hot then NEON else M.Glass, tr = if k.hot then 0.1 else 0.22 })
	r:orb("body", V(1.7, 1.2, 1.6), C(0, 0.85, 0.05), shade(c, if k.hot then 0.55 else -0.25), if k.hot then NEON else nil, { shadow = false })
	r:mesh("body", "Rock_Flat_02", C(0, 0.12, 0), { size = V(3.0, 0.3, 2.9), color = shade(c, -0.12), mat = if k.hot then M.CrackedLava else M.Glass, tr = if k.hot then 0 else 0.15 })
	for i = -1, 1, 2 do
		r:orb("body", V(0.42, 0.55, 0.25), C(0.42 * i, 1.3, -1.12), "14100c", nil, { shadow = false })
		r:orb("body", V(0.15, 0.18, 0.1), C(0.36 * i, 1.42, -1.24), "ffffff", NEON, { shadow = false })
	end
	r:box("body", V(0.6, 0.12, 0.12), C(0, 0.92, -1.24), "14100c", nil, { shadow = false })
	for j, p in { { 0.7, 0.9, 0.5 }, { -0.65, 1.3, 0.4 }, { 0.2, 1.75, -0.2 } } do r:orb("body", V(0.24, 0.24, 0.24), C(p[1], p[2], p[3]), shade(c, 0.5), nil, { shadow = false, tr = 0.3 }) end
	return r:done({ anim = "slime", height = 2.3, squash = true })
end
function B.plant(k)
	local r = Rig.new("plant")
	local s, b = k.stem, k.bloom
	r:bone("root", nil, C(0, 0, 0))
	r:mesh("root", "Rock_Pile_05", C(0, 0.12, 0), { size = V(2.4, 0.55, 2.4), color = "5a4634" })
	for i = 1, 5 do r:mesh("root", "Plant_Grass_01", C(0, 0.4, 0, 0, i * 72, 0) * C(0, 0, -0.9, -25), { size = V(1.4, 0.9, 0.7), color = if i % 2 == 0 then s else shade(s, 0.15) }) end
	r:bone("stem1", "root", C(0, 0.1, 0, -10))
	r:bone("stem2", "stem1", C(0, 1.25, 0, 14))
	r:bone("head", "stem2", C(0, 1.2, 0, 30))
	r:bone("jaw", "head", C(0, 0.15, 0.1))
	r:limb("stem1", V(0.5, 1.5, 0.5), C(0, 0.6, 0), s)
	r:limb("stem2", V(0.42, 1.45, 0.42), C(0, 0.6, 0), shade(s, 0.08))
	for i = -1, 1, 2 do
		r:spike("stem1", V(0.16, 0.5, 0.16), C(0.3 * i, 0.7, 0, 0, 0, -60 * i), "d8c8a0")
		r:spike("stem2", V(0.7, 1.3, 0.14), C(0.55 * i, 0.4, 0.1, 0, 0, -65 * i), shade(s, 0.2))
	end
	for i = 1, 7 do r:spike("head", V(0.75, 1.25, 0.2), C(0, 0.35, 0, 0, i * 360 / 7, 0) * C(0, 0.1, -0.78, -62), if i % 2 == 0 then b else shade(b, 0.2)) end
	r:orb("head", V(1.4, 0.9, 1.4), C(0, 0.45, 0), shade(b, -0.25))
	r:orb("jaw", V(1.0, 0.35, 1.0), C(0, 0.72, -0.1), "3a1420", nil, { shadow = false })
	for i = 1, 6 do r:spike("jaw", V(0.16, 0.45, 0.16), C(0, 0.8, -0.1, 0, i * 60, 0) * C(0, 0, -0.42, 18), "f4ecd8") end
	return r:done({ anim = "plant", height = 3.6 })
end
function B.treant(k)
	local r = Rig.new("treant")
	local b, l = k.bark, k.leaf
	biped(r, { hip = 2.0, waist = 2.2, neck = 5.2, shoulder = 4.6, width = 1.45, hipW = 0.75, upper = 1.5, fore = 1.5, thigh = 1.0, armOut = 16, elbow = 18 })
	r:mesh("root", "Tree_Stump_02", C(0, -0.2, 0, 0, 30, 0), { size = V(3.4, 2.4, 3.4), color = b, mat = M.Wood })
	r:mesh("torso", "Tree_Stump_03", C(0, 1.4, 0), { size = V(2.6, 4.2, 2.5), color = shade(b, 0.06), mat = M.Wood })
	r:mesh("torso", "Moss_Patch_01", C(-0.8, 2.2, 0.4), { size = V(1.6, 1.4, 1.5), color = l, mat = M.Grass })
	-- лицо
	r:box("torso", V(1.5, 0.3, 0.6), C(0, 2.35, -1.05, 14), shade(b, -0.25), M.Wood)
	eyes(r, "torso", 0.42, 2.02, -1.12, 0.42, k.glow or "ffd860")
	r:spike("torso", V(0.36, 0.95, 0.45), C(0, 1.6, -1.25, -20), b, M.Wood)
	r:box("torso", V(1.1, 0.28, 0.3), C(0, 1.05, -1.12), "1c120c", nil, { shadow = false })
	-- крона
	r:mesh("head", "Plant_Bush_03", C(0, 0.4, 0.1), { size = V(4.0, 2.5, 3.8), color = l, mat = M.LeafyGrass })
	r:mesh("head", "Plant_Bush_01", C(1.0, 1.1, 0.3), { size = V(2.4, 2.0, 2.4), color = shade(l, 0.12), mat = M.LeafyGrass })
	r:mesh("head", "Plant_Bush_01", C(-1.1, 0.9, -0.2, 0, 90), { size = V(2.4, 1.9, 2.4), color = shade(l, -0.12), mat = M.LeafyGrass })
	for i, s in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:mesh("arm" .. s, "Tree_Stump_04", C(0, -0.7, 0), { size = V(0.85, 1.9, 0.85), color = b, mat = M.Wood })
		r:mesh("fore" .. s, "Tree_Stump_04", C(0, -0.75, 0, 180), { size = V(0.95, 1.9, 0.95), color = shade(b, -0.08), mat = M.Wood })
		for j = -1, 1 do r:spike("hand" .. s, V(0.28, 1.15, 0.28), C(j * 0.3, -0.35, -0.12, 172, 0, j * 14), shade(b, 0.1), M.Wood) end
		r:mesh("arm" .. s, "Plant_Bush_02", C(0.2 * q, 0.35, 0), { size = V(1.6, 1.1, 1.6), color = shade(l, -0.05), mat = M.LeafyGrass })
		r:mesh("leg" .. s, "Tree_Stump_04", C(0, -0.35, 0, 180), { size = V(1.15, 1.4, 1.15), color = b, mat = M.Wood })
		r:mesh("shin" .. s, "Tree_Stump_02", C(0, -0.35, 0, 0, 60 * q), { size = V(2.1, 1.4, 2.1), color = shade(b, -0.1), mat = M.Wood })
	end
	return r:done({ anim = "biped", height = 7.2, heavy = true })
end

---------------------------------------------------------------- летуны
local FLY = {}
function B.flyer(k)
	local r = Rig.new("flyer")
	return FLY[k.kind](r, k)
end
local function wing(r, side: number, name: string, at: CFrame, w1: number, w2: number, d: number, color, o)
	o = o or {}
	r:bone("wing" .. name, "root", at)
	r:bone("tip" .. name, "wing" .. name, C(w1 * side, 0, 0))
	local mat, tr = o.mat, o.tr
	r:part("wing" .. name, V(w1 * 1.04, o.t or 0.1, d), C(w1 * 0.5 * side, 0, d * 0.12), color, mat, { tr = tr, shadow = false })
	r:part("tip" .. name, V(d * (o.k or 0.85), o.t or 0.1, w2), C(w2 * 0.5 * side, 0, d * 0.12, 0, -90 * side, 0) * C(0, 0, 0, 0, 0, if side > 0 then 90 else -90) * C(0, 0, 0, 0, 0, if side > 0 then -90 else 90), shade(color, 0.1), mat, { tr = tr, shadow = false, shape = "Block" })
	if o.bone then
		r:limb("wing" .. name, V(0.16, w1 * 1.05, 0.18), C(w1 * 0.5 * side, 0.06, -d * 0.36, 0, 0, 90), o.bone)
		r:limb("tip" .. name, V(0.13, w2, 0.15), C(w2 * 0.5 * side, 0.06, -d * 0.36, 0, 0, 90), o.bone)
	end
end
function FLY.insect(r, k)
	r:bone("root", nil, C(0, 0, 0))
	r:orb("root", V(0.8, 0.8, 1.0), C(0, 0, 0), k.body)
	r:egg("root", V(0.7, 1.9, 0.7), C(0, -0.25, 1.1, 68), shade(k.body, 0.15))
	for j = 0, 2 do r:box("root", V(0.72, 0.62, 0.14), C(0, -0.12 - j * 0.16, 0.75 + j * 0.42, -20), "2a201a") end
	r:orb("root", V(0.62, 0.6, 0.6), C(0, 0.05, -0.7), shade(k.body, -0.2))
	eyes(r, "root", 0.24, 0.16, -0.85, 0.34, "e04a3a")
	r:spike("root", V(0.1, 1.4, 0.1), C(0, -0.28, -1.5, -108), "1a1410")
	for i = -1, 1, 2 do
		for j = 0, 2 do r:limb("root", V(0.08, 1.2, 0.08), C(0.45 * i, -0.75, -0.2 + j * 0.35, 20 * (j - 1), 0, 22 * i), "2a201a", nil, { shadow = false }) end
	end
	wing(r, -1, "L", C(-0.25, 0.35, 0, 0, 14, 8), 1.0, 0.9, 0.75, k.wing, { mat = M.Glass, tr = 0.45, t = 0.05 })
	wing(r, 1, "R", C(0.25, 0.35, 0, 0, -14, -8), 1.0, 0.9, 0.75, k.wing, { mat = M.Glass, tr = 0.45, t = 0.05 })
	return r:done({ anim = "flyer", height = 1.6, flap = 34, amp = 40 })
end
function FLY.bird(r, k)
	r:bone("root", nil, C(0, 0, 0))
	r:bone("head", "root", C(0, 0.3, -0.75))
	r:bone("tail", "root", C(0, 0.05, 0.9))
	r:egg("root", V(1.05, 2.1, 1.05), C(0, 0, 0, -78), k.body)
	r:mesh("root", "Plant_Hedge_Bush_01", C(0, 0.3, -0.7), { size = V(0.95, 0.6, 0.8), color = "d8ccc0" })
	r:orb("head", V(0.62, 0.62, 0.7), C(0, 0.25, -0.15), if k.size then k.body else "c87868")
	r:horn("head", V(0.22, 0.62, 0.34), C(0, 0.12, -0.62, -80, -90, 0), "e0b050")
	eyes(r, "head", 0.22, 0.34, -0.38, 0.13, "ffe04a")
	r:part("tail", V(0.9, 0.08, 1.1), C(0, 0, 0.5, -6), k.wing, nil, { shadow = false })
	for i = -1, 1, 2 do r:limb("root", V(0.12, 0.7, 0.12), C(0.25 * i, -0.6, 0.35, 25), "c89a4a") end
	wing(r, -1, "L", C(-0.35, 0.2, -0.1), 1.5, 1.6, 1.15, k.wing, { t = 0.12 })
	wing(r, 1, "R", C(0.35, 0.2, -0.1), 1.5, 1.6, 1.15, k.wing, { t = 0.12 })
	return r:done({ anim = "flyer", height = 1.8, flap = 7, amp = 34 })
end
function FLY.imp(r, k)
	local c = k.body
	r:bone("root", nil, C(0, 0, 0))
	r:bone("head", "root", C(0, 0.75, -0.1))
	r:egg("root", V(1.05, 1.5, 0.9), C(0, 0.1, 0, 180), c)
	r:orb("head", V(1.05, 0.95, 0.95), C(0, 0.35, -0.05), c)
	r:box("head", V(0.7, 0.14, 0.2), C(0, 0.12, -0.48), "2a0c0c", nil, { shadow = false })
	eyes(r, "head", 0.24, 0.45, -0.45, 0.24, "ffe04a")
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:horn("head", V(0.24, 0.8, 0.34), C(0.38 * q, 0.95, 0, 0, if q > 0 then 0 else 180, -14), "2a1614")
		r:spike("head", V(0.26, 0.8, 0.14), C(0.68 * q, 0.4, 0.05, 0, 0, -70 * q), c)
		r:bone("arm" .. n, "root", C(0.58 * q, 0.55, 0, 0, 0, 20 * q))
		r:limb("arm" .. n, V(0.3, 0.85, 0.32), C(0, -0.35, 0), shade(c, -0.1))
		r:spike("arm" .. n, V(0.3, 0.5, 0.3), C(0, -0.85, -0.05, 180), "2a1614")
		r:limb("root", V(0.32, 0.8, 0.36), C(0.28 * q, -0.8, 0.05, 12), shade(c, -0.12))
		r:box("root", V(0.32, 0.2, 0.5), C(0.28 * q, -1.2, 0), "2a1614")
	end
	r:bone("tail", "root", C(0, -0.45, 0.35, -40))
	r:limb("tail", V(0.14, 1.5, 0.14), C(0, 0.6, 0.35, 40), c)
	r:spike("tail", V(0.4, 0.6, 0.16), C(0, 1.35, 0.95, 40), "2a1614")
	wing(r, -1, "L", C(-0.3, 0.6, 0.4, 0, -14, 14), 1.1, 1.0, 1.2, k.wing, { bone = "2a1614", t = 0.06 })
	wing(r, 1, "R", C(0.3, 0.6, 0.4, 0, 14, -14), 1.1, 1.0, 1.2, k.wing, { bone = "2a1614", t = 0.06 })
	return r:done({ anim = "flyer", height = 2.4, flap = 11, amp = 36, arms = true })
end
function FLY.bat(r, k)
	r:bone("root", nil, C(0, 0, 0))
	r:mesh("root", "Rock_Round_01", C(0, 0, 0), { size = V(1.0, 0.95, 1.0), color = k.body })
	for i = -1, 1, 2 do
		r:spike("root", V(0.36, 0.8, 0.18), C(0.3 * i, 0.62, -0.05, 0, 0, -16 * i), shade(k.body, 0.1))
		r:spike("root", V(0.1, 0.28, 0.1), C(0.13 * i, -0.22, -0.5, 180), "f4f0e4")
	end
	eyes(r, "root", 0.22, 0.14, -0.46, 0.18, "ff5a4a")
	wing(r, -1, "L", C(-0.35, 0.1, 0), 1.0, 1.0, 1.1, k.wing, { bone = shade(k.body, -0.2), t = 0.06 })
	wing(r, 1, "R", C(0.35, 0.1, 0), 1.0, 1.0, 1.1, k.wing, { bone = shade(k.body, -0.2), t = 0.06 })
	return r:done({ anim = "flyer", height = 1.2, flap = 16, amp = 46 })
end
function FLY.ray(r, k)
	r:bone("root", nil, C(0, 0, 0))
	r:egg("root", V(1.6, 2.8, 0.7), C(0, 0, 0.1, -88), k.body)
	r:mesh("root", "Rock_Flat_02", C(0, 0.3, 0), { size = V(1.1, 0.2, 1.9), color = k.wing, mat = NEON })
	eyes(r, "root", 0.4, 0.12, -1.15, 0.2, "ffffff")
	for i = -1, 1, 2 do r:spike("root", V(0.24, 0.9, 0.24), C(0.35 * i, 0, -1.6, -90, 0, -14 * i), shade(k.body, -0.15)) end
	r:bone("tail", "root", C(0, 0, 1.4, -4))
	r:bone("tail2", "tail", C(0, 0, 1.4))
	r:limb("tail", V(0.24, 1.6, 0.24), C(0, 0, 0.7, 90), shade(k.body, -0.1))
	r:spike("tail2", V(0.18, 1.7, 0.18), C(0, 0, 0.7, 90), k.wing, NEON)
	wing(r, -1, "L", C(-0.55, 0, 0.1), 1.5, 1.5, 1.9, k.body, { t = 0.18, k = 0.6 })
	wing(r, 1, "R", C(0.55, 0, 0.1), 1.5, 1.5, 1.9, k.body, { t = 0.18, k = 0.6 })
	return r:done({ anim = "flyer", height = 1.2, flap = 4.5, amp = 26 })
end
function FLY.moth(r, k)
	r:bone("root", nil, C(0, 0, 0))
	r:mesh("root", "Plant_Hedge_Bush_02", C(0, 0.1, -0.25), { size = V(1.05, 1.0, 1.1), color = shade(k.body, 0.35) })
	r:egg("root", V(0.8, 2.0, 0.8), C(0, -0.2, 0.9, 72), k.body)
	r:orb("root", V(0.68, 0.65, 0.65), C(0, 0.12, -0.95), shade(k.body, -0.1))
	eyes(r, "root", 0.26, 0.18, -1.15, 0.28, "ff70e0")
	for i = -1, 1, 2 do r:mesh("root", "Plant_Fern_01", C(0.32 * i, 0.68, -1.15, -50, 0, -24 * i), { size = V(0.5, 0.14, 1.0), color = shade(k.wing, 0.3) }) end
	wing(r, -1, "L", C(-0.3, 0.2, -0.2, 0, 10, 0), 1.4, 1.1, 1.9, k.wing, { t = 0.08, tr = 0.08 })
	wing(r, 1, "R", C(0.3, 0.2, -0.2, 0, -10, 0), 1.4, 1.1, 1.9, k.wing, { t = 0.08, tr = 0.08 })
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:part("wing" .. n, V(0.08, 0.9, 0.9), C(0.95 * q, 0.06, 0.25, 0, 0, 90), "ffd0ff", NEON, { shape = "Cylinder", shadow = false })
		r:part("wing" .. n, V(1.1, 0.07, 1.4), C(0.65 * q, -0.08, 1.35, 0, 22 * q, 0), shade(k.wing, -0.2), nil, { shadow = false })
	end
	return r:done({ anim = "flyer", height = 1.6, flap = 6, amp = 44 })
end

---------------------------------------------------------------- громилы
function B.brute(k)
	local r = Rig.new("brute")
	biped(r, { hip = 1.7, waist = 1.95, neck = 3.75, shoulder = 3.65, width = 1.75, hipW = 0.7, upper = 1.35, fore = 1.35, thigh = 0.85, armOut = 12, lean = 16, neckZ = -0.55, elbow = 14 })
	if k.rock then
		local s, g = k.stone, k.glow
		local mt = if k.crystal then M.Glass elseif k.metal then M.CorrodedMetal else M.Slate
		local tr = if k.crystal then 0.06 else nil
		local o = { tr = tr }
		r:mesh("root", "Rock_03", C(0, 0.15, 0), { size = V(1.9, 1.1, 1.5), color = shade(s, -0.12), mat = mt, tr = tr })
		r:mesh("torso", "Rock_01", C(0, 1.15, 0, 0, 20), { size = V(3.4, 2.3, 2.4), color = s, mat = mt, tr = tr })
		r:mesh("torso", "Rock_Round_01", C(0, 1.05, -0.35), { size = V(1.5, 1.4, 1.9), color = g, mat = NEON })
		r:mesh("torso", "Rock_04", C(0, 1.95, 0.55, 20), { size = V(2.8, 1.0, 1.6), color = shade(s, 0.1), mat = mt, tr = tr })
		r:mesh("head", "Rock_03", C(0, 0.35, -0.1), { size = V(1.3, 1.05, 1.2), color = shade(s, 0.08), mat = mt, tr = tr })
		r:box("head", V(1.35, 0.28, 0.5), C(0, 0.62, -0.5, 10), shade(s, -0.15), mt, o)
		eyes(r, "head", 0.3, 0.38, -0.66, 0.26, g)
		for i, n in { "L", "R" } do
			local q = if i == 1 then -1 else 1
			r:mesh("arm" .. n, "Rock_02", C(0.15 * q, 0.15, 0, 0, 90 * i), { size = V(1.55, 1.35, 1.5), color = shade(s, 0.06), mat = mt, tr = tr })
			r:limb("arm" .. n, V(0.85, 1.2, 0.9), C(0, -0.85, 0), shade(s, -0.1), mt, o)
			r:orb("fore" .. n, V(0.6, 0.6, 0.6), C(0, 0, 0), g, NEON, { shadow = false })
			r:mesh("fore" .. n, "Rock_Rectangle_06", C(0, -0.95, 0, 0, 0, 180), { size = V(1.45, 1.9, 1.5), color = s, mat = mt, tr = tr })
			for j = -1, 1 do r:box("hand" .. n, V(0.42, 0.6, 0.55), C(j * 0.42, -0.6, -0.15), shade(s, -0.14), mt, o) end
			r:limb("leg" .. n, V(1.0, 1.15, 1.05), C(0, -0.4, 0), shade(s, -0.08), mt, o)
			r:mesh("shin" .. n, "Rock_Rectangle_06", C(0, -0.35, -0.05), { size = V(1.25, 1.1, 1.45), color = s, mat = mt, tr = tr })
		end
		if k.crystal then
			for j, p in { { -0.9, 2.3, 0.6, 18 }, { 0.2, 2.6, 0.7, -4 }, { 1.1, 2.2, 0.5, -24 }, { -0.3, 2.2, 1.1, 8 } } do r:gem("torso", V(0.6, 1.9 - j * 0.15, 0.6), C(p[1], p[2], p[3], 18, 0, p[4]), g, NEON) end
			for i, n in { "L", "R" } do r:shard("arm" .. n, V(0.5, 1.4, 0.5), C(if i == 1 then -0.5 else 0.5, 0.75, 0.1, 0, 0, if i == 1 then 28 else -28), g, NEON) end
		else
			for i, n in { "L", "R" } do r:spike("arm" .. n, V(0.4, 1.0, 0.4), C(if i == 1 then -0.4 else 0.4, 0.75, 0, 0, 0, if i == 1 then 26 else -26), shade(s, 0.18), mt, o) end
		end
		return r:done({ anim = "biped", height = 5, heavy = true })
	end
	local f, s, h = k.fur, k.skin, k.horn
	r:mesh("root", "Rock_Round_01", C(0, 0.05, 0), { size = V(2.1, 1.3, 1.7), color = shade(f, -0.1) })
	r:mesh("torso", "Plant_Hedge_Bush_02", C(0, 1.15, 0.1, 10), { size = V(3.7, 2.9, 2.7), color = f })
	r:block("torso", V(1.7, 1.7, 0.7), C(0, 0.75, -1.0, 12), s)
	r:mesh("torso", "Plant_Bush_01", C(0, 2.0, 0.6, 30), { size = V(2.8, 1.5, 1.6), color = shade(f, 0.1) })
	r:orb("head", V(1.4, 1.35, 1.25), C(0, 0.35, -0.15), s)
	r:mesh("head", "Plant_Hedge_Bush_01", C(0, 0.75, 0.2), { size = V(1.75, 1.0, 1.35), color = f })
	if k.maw then
		r:bone("jaw", "head", C(0, 0.1, -0.2))
		r:box("jaw", V(1.35, 0.4, 1.0), C(0, -0.35, -0.35), shade(s, -0.15))
		for j = -2, 2 do
			r:spike("jaw", V(0.18, 0.5, 0.18), C(j * 0.24, -0.02, -0.75), "f0e0ff")
			r:spike("head", V(0.18, 0.5, 0.18), C(j * 0.24, 0.12, -0.78, 180), "f0e0ff")
		end
		r:mesh("torso", "Bone_Skull_Jaw_01", C(0, 0.75, -1.4, 90), { size = V(1.6, 0.8, 0.7), color = "f0e0ff" })
		r:orb("torso", V(1.2, 1.2, 0.4), C(0, 0.75, -1.3), "1a0a2a", nil, { shadow = false })
	else
		r:box("head", V(1.05, 0.5, 0.6), C(0, 0.0, -0.55), shade(s, 0.1))
		for i = -1, 1, 2 do r:spike("head", V(0.2, 0.55, 0.2), C(0.34 * i, 0.25, -0.88), "f4ecd8") end
	end
	eyes(r, "head", 0.32, 0.55, -0.7, 0.22, k.glow or (if k.maw then "ff60ff" else "ffd860"))
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:horn("head", V(0.5, 1.5, 0.7), C(0.75 * q, 0.95, 0.05, 0, if q > 0 then 180 else 0, 30), h)
		r:mesh("arm" .. n, "Plant_Hedge_Bush_02", C(0.1 * q, -0.15, 0), { size = V(1.55, 1.6, 1.55), color = f })
		r:limb("arm" .. n, V(1.0, 1.4, 1.05), C(0, -0.75, 0), shade(f, -0.08))
		r:mesh("fore" .. n, "Plant_Hedge_Bush_02", C(0, -0.45, 0), { size = V(1.35, 1.5, 1.35), color = shade(f, 0.05) })
		r:limb("fore" .. n, V(0.95, 1.4, 1.0), C(0, -0.75, 0), s)
		r:ball("hand" .. n, V(1.15, 0.95, 1.15), C(0, -0.1, -0.05), s)
		for j = -1, 1 do r:spike("hand" .. n, V(0.2, 0.55, 0.2), C(j * 0.32, -0.55, -0.4, 165), h) end
		r:limb("leg" .. n, V(1.05, 1.2, 1.15), C(0, -0.35, 0), shade(f, -0.12))
		r:limb("shin" .. n, V(0.85, 0.95, 0.95), C(0, -0.3, 0), s)
		r:box("shin" .. n, V(1.1, 0.4, 1.5), C(0, -0.68, -0.25), shade(s, -0.15))
	end
	if k.demon then
		for i, n in { "L", "R" } do
			local q = if i == 1 then -1 else 1
			r:bone("wing" .. n, "torso", C(0.7 * q, 1.9, 0.9, 0, -30 * q, 22 * q))
			r:limb("wing" .. n, V(0.3, 2.4, 0.3), C(1.0 * q, 0.5, 0.3, 0, 0, -65 * q), "2a1614")
			r:part("wing" .. n, V(2.3, 1.9, 0.12), C(1.25 * q, -0.35, 0.35, 0, 0, 16 * q), "6a1a14", M.Fabric)
			r:part("wing" .. n, V(1.3, 1.3, 0.1), C(2.4 * q, -0.2, 0.4, 0, 0, 38 * q), "7a2018", M.Fabric)
			r:box("fore" .. n, V(1.2, 0.7, 1.25), C(0, -0.65, 0), "3a3030", M.Metal)
		end
		for j = 0, 2 do r:part("torso", V(0.12, 0.9 - j * 0.15, 0.1), C(-0.35 + j * 0.35, 0.85 - j * 0.1, -1.37, 12, 0, 30 - j * 30), k.glow, NEON, { shadow = false }) end
		for j = -1, 1 do r:spike("head", V(0.3, 0.9, 0.3), C(j * 0.32, 1.35, 0.05, -10, 0, -10 * j), k.glow, NEON, { shadow = false }) end
		r:mesh("root", "Rock_Flat_02", C(0, 0.5, 0), { size = V(2.4, 0.5, 2.0), color = "3a3030", mat = M.Metal })
	end
	if k.weapon then weapon(r, k, 1.05) end
	return r:done({ anim = "biped", height = 5.2, heavy = true, wings = k.demon })
end

---------------------------------------------------------------- духи
function B.wraith(k)
	local r = Rig.new("wraith")
	local c, g = k.cloth, k.glow
	r:bone("root", nil, C(0, 2.6, 0))
	r:bone("torso", "root", C(0, 0, 0))
	r:bone("head", "torso", C(0, 1.45, -0.05))
	r:bone("skirt1", "root", C(0, -0.1, 0))
	r:bone("skirt2", "skirt1", C(0, -1.0, 0.1))
	r:bone("skirt3", "skirt2", C(0, -0.8, 0.12))
	local tr = if k.bride then 0.05 else 0.12
	r:egg("torso", V(1.5, 1.9, 1.05), C(0, 0.65, 0, 180), c, M.Fabric)
	r:mesh("skirt1", "Tree_Stump_01", C(0, -0.35, 0), { size = V(1.9, 1.7, 1.5), color = c, mat = M.Fabric, tr = tr })
	r:mesh("skirt2", "Tree_Stump_01", C(0, -0.2, 0), { size = V(if k.bride then 2.7 else 1.9, 1.5, if k.bride then 2.6 else 1.6), color = shade(c, -0.12), mat = M.Fabric, tr = tr + 0.2 })
	r:mesh("skirt3", "Plant_Grass_02", C(0, -0.1, 0, 180), { size = V(if k.bride then 2.9 else 1.8, 1.5, if k.bride then 2.6 else 1.5), color = shade(c, -0.2), mat = M.Fabric, tr = tr + 0.4 })
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:bone("arm" .. n, "torso", C(0.85 * q, 1.2, 0, -30, 0, 14 * q))
		r:bone("fore" .. n, "arm" .. n, C(0, -0.95, 0, 40))
		r:bone("hand" .. n, "fore" .. n, C(0, -0.95, 0))
		r:limb("arm" .. n, V(0.5, 1.15, 0.55), C(0, -0.4, 0), c, M.Fabric)
		r:mesh("fore" .. n, "Tree_Stump_01", C(0, -0.4, 0), { size = V(0.85, 1.15, 0.85), color = c, mat = M.Fabric })
		for j = -1, 1 do r:spike("hand" .. n, V(0.11, 0.65, 0.11), C(j * 0.14, -0.25, -0.05, 170, 0, j * 10), if k.bride then "d8f0e8" else g, if k.bride then nil else NEON) end
	end
	if k.bride then
		r:orb("head", V(1.0, 1.15, 1.0), C(0, 0.5, 0), "cfe8e0")
		eyes(r, "head", 0.23, 0.55, -0.46, 0.2, g)
		r:mesh("head", "Tree_Stump_01", C(0, 0.05, 0.4, -5), { size = V(1.6, 2.9, 1.0), color = "3a5a5a" })
		r:mesh("head", "Rock_Rounded_01", C(0, 0.98, 0.08), { size = V(1.2, 0.5, 1.2), color = "3a5a5a" })
		-- фата и венок
		r:mesh("head", "Tree_Stump_01", C(0, -0.1, 0.62, -9), { size = V(2.3, 3.4, 1.3), color = "e8fff8", mat = M.Fabric, tr = 0.5, shadow = false })
		for j = -2, 2 do r:mesh("head", "Plant_07", C(j * 0.26, 1.1 - math.abs(j) * 0.06, -0.36 + math.abs(j) * 0.14), { size = V(0.5, 0.45, 0.5), color = if j % 2 == 0 then "e8fff8" else g, mat = if j % 2 == 0 then nil else NEON }) end
		r:mesh("torso", "Jewel_05", C(0, 1.0, -0.55, 90), { size = V(0.4, 0.14, 0.6), color = g, mat = NEON })
		r:mesh("torso", "Rock_Flat_02", C(0, 1.42, 0), { size = V(1.9, 0.25, 1.4), color = "e8fff8", mat = M.Fabric })
	else
		r:drop("head", V(1.5, 1.8, 1.55), C(0, 0.45, 0.05), shade(c, -0.05), M.Fabric)
		r:orb("head", V(0.95, 1.05, 0.45), C(0, 0.3, -0.52), "08060c", nil, { shadow = false })
		eyes(r, "head", 0.21, 0.36, -0.74, 0.22, g)
	end
	if k.scythe then
		r:bone("weapon", "handR", C(0, -0.1, -0.1, -90))
		r:limb("weapon", V(0.2, 5.0, 0.2), C(0, 1.0, 0), "3a2c3a", M.Wood)
		r:horn("weapon", V(0.35, 2.8, 1.0), C(0, 3.3, -1.1, 0, -90, 0) * C(0, 0, 0, 0, 0, 78), g, NEON)
	end
	return r:done({ anim = "wraith", height = 5.2 })
end
function B.eye(k)
	local r = Rig.new("eye")
	local f, i0 = k.flesh, k.iris
	r:bone("root", nil, C(0, 0, 0))
	r:bone("ball", "root", C(0, 0, 0))
	r:bone("lidT", "root", C(0, 0, 0, -28))
	r:bone("lidB", "root", C(0, 0, 0, 28))
	r:mesh("root", "Rock_Round_01", C(0, 0, 0.22), { size = V(2.35, 2.35, 2.2), color = f })
	r:orb("ball", V(2.05, 2.05, 2.05), C(0, 0, -0.18), "e8dcec")
	r:part("ball", V(0.12, 1.25, 1.25), C(0, 0, -1.16, 0, 90, 0), i0, NEON, { shape = "Cylinder", shadow = false })
	r:part("ball", V(0.16, 0.55, 0.55), C(0, 0, -1.18, 0, 90, 0), "08040c", nil, { shape = "Cylinder", shadow = false })
	r:orb("ball", V(0.22, 0.22, 0.1), C(0.22, 0.24, -1.26), "ffffff", NEON, { shadow = false })
	r:mesh("lidT", "Rock_Rounded_01", C(0, 0.72, -0.3, -24), { size = V(2.5, 1.0, 2.3), color = shade(f, 0.14) })
	r:mesh("lidB", "Rock_Rounded_01", C(0, -0.78, -0.25, 200), { size = V(2.4, 0.8, 2.2), color = shade(f, 0.05) })
	for j = 1, 7 do
		local a = j * 360 / 7
		r:bone("tent" .. j, "root", C(0, 0, 0.6, 0, 0, a) * C(0, 0.75, 0.35, 38))
		r:bone("tip" .. j, "tent" .. j, C(0, 0.95, 0, 24))
		r:limb("tent" .. j, V(0.3, 1.15, 0.3), C(0, 0.45, 0), shade(f, 0.18))
		r:spike("tip" .. j, V(0.24, 1.2, 0.24), C(0, 0.5, 0), if k.tendrils then i0 else shade(f, 0.35), if k.tendrils then NEON else nil)
	end
	if k.tendrils then
		for j = 1, 5 do
			r:bone("low" .. j, "root", C((j - 3) * 0.35, -0.9, 0.3, 180 - 8 * (j % 2), 0, (j - 3) * 9))
			r:bone("lowb" .. j, "low" .. j, C(0, 1.1, 0, 8))
			r:limb("low" .. j, V(0.24, 1.35, 0.24), C(0, 0.5, 0), shade(f, 0.12))
			r:spike("lowb" .. j, V(0.2, 1.6, 0.2), C(0, 0.6, 0), shade(f, 0.3))
		end
	end
	return r:done({ anim = "eye", height = 1.3, tents = 7, low = k.tendrils and 5 or 0 })
end
function B.crawler(k)
	local r = Rig.new("crawler")
	local c = k.crystal
	r:bone("root", nil, C(0, 1.05, 0))
	r:mesh("root", "Rock_03", C(0, 0, 0), { size = V(1.6, 0.9, 1.7), color = shade(c, -0.45), mat = M.Slate })
	r:orb("root", V(0.9, 0.7, 0.9), C(0, 0.15, -0.35), k.core, NEON, { shadow = false })
	for j, p in { { 0, 0.85, 0.25, 12, 0, 1.7 }, { -0.5, 0.65, 0.2, 10, 28, 1.3 }, { 0.5, 0.65, 0.3, 14, -28, 1.35 }, { -0.25, 0.6, 0.75, 40, 12, 1.1 }, { 0.3, 0.6, -0.35, -20, -10, 0.95 } } do r:gem("root", V(0.55, p[6], 0.55), C(p[1], p[2], p[3], p[4], 0, p[5]), if j % 2 == 0 then shade(c, 0.25) else c, M.Glass, { tr = 0.08 }) end
	eyes(r, "root", 0.3, 0.12, -0.86, 0.2, "ffffff")
	legs(r, 2, { from = 42, to = -42, x = 0.6, y = 0, z0 = -0.45, z1 = 0.5, up = 26, down = 72, l1 = 0.75, l2 = 1.4, w = 0.34, color = shade(c, -0.2), tip = c, mat = M.Glass })
	return r:done({ anim = "crawler", height = 2.4, pairs = 2 })
end

---------------------------------------------------------------- дракон
function B.dragon(k)
	local r = Rig.new("dragon")
	local s, b, w = k.scale, k.belly, k.wing
	r:bone("root", nil, C(0, 3.1, 0))
	r:egg("root", V(2.3, 4.4, 2.2), C(0, 0, 0.3, 90), s)
	r:box("root", V(1.5, 0.7, 3.4), C(0, -0.85, 0.1), b, NEON)
	r:mesh("root", "Rock_Rounded_01", C(0, 0.75, -0.9), { size = V(2.4, 1.0, 2.2), color = shade(s, 0.1) })
	for j = 0, 4 do r:spike("root", V(0.35, 1.05 - math.abs(j - 1.5) * 0.12, 0.6), C(0, 1.35 - j * 0.06, -1.3 + j * 0.75, 22), shade(s, -0.3)) end
	local prev, pos = "root", C(0, 0.45, -1.55, -38)
	for i = 1, 3 do
		r:bone("neck" .. i, prev, pos)
		r:block("neck" .. i, V(1.25 - i * 0.12, 1.45, 1.25 - i * 0.12), C(0, 0.55, 0), s)
		r:box("neck" .. i, V(0.75, 1.1, 0.3), C(0, 0.55, -0.55), b, NEON)
		r:spike("neck" .. i, V(0.26, 0.8, 0.4), C(0, 0.7, 0.62, 60), shade(s, -0.3))
		prev, pos = "neck" .. i, C(0, 1.15, 0, if i == 1 then 12 else 4)
	end
	r:bone("head", "neck3", C(0, 1.15, 0, 22))
	r:bone("jaw", "head", C(0, 0.12, -0.25))
	r:box("head", V(1.25, 0.85, 1.4), C(0, 0.5, -0.2), s)
	r:box("head", V(0.85, 0.55, 1.4), C(0, 0.42, -1.35), shade(s, 0.08))
	r:box("jaw", V(0.75, 0.28, 1.9), C(0, -0.05, -0.95), shade(s, -0.12))
	for i = -1, 1, 2 do
		r:horn("head", V(0.4, 1.7, 0.7), C(0.42 * i, 1.0, 0.75, -62, 90, 0), "2a201c")
		r:spike("head", V(0.24, 0.7, 0.24), C(0.62 * i, 0.4, 0.4, 70, 0, -20 * i), "2a201c")
		for j = 0, 2 do r:spike("head", V(0.13, 0.36, 0.13), C(0.32 * i, 0.08, -1.0 - j * 0.38, 180), "f8f0dc") end
		r:box("head", V(0.3, 0.16, 0.6), C(0.5 * i, 0.98, -0.45, 14, 0, -10 * i), shade(s, -0.25))
	end
	eyes(r, "head", 0.44, 0.76, -0.9, 0.3, k.glow)
	eyes(r, "head", 0.62, 0.72, -0.62, 0.24, k.glow)
	prev, pos = "root", C(0, 0.05, 2.1, 98)
	for i = 1, 5 do
		r:bone("tail" .. i, prev, pos)
		r:block("tail" .. i, V(1.25 - i * 0.19, 1.45, 1.15 - i * 0.16), C(0, 0.6, 0), if i % 2 == 0 then shade(s, -0.08) else s)
		r:spike("tail" .. i, V(0.24, 0.65, 0.35), C(0, 0.6, -(0.65 - i * 0.08), -60), shade(s, -0.3))
		prev, pos = "tail" .. i, C(0, 1.2, 0, if i < 3 then 5 else -7)
	end
	r:gem("tail5", V(0.9, 1.5, 0.35), C(0, 1.6, 0), "2a201c")
	for i, n in { "FL", "FR", "BL", "BR" } do
		local q = if i % 2 == 1 then -1 else 1
		local fr = i < 3
		r:bone("leg" .. n, "root", C(1.0 * q, -0.35, if fr then -1.2 else 1.35, if fr then 10 else -10, 0, 4 * q))
		r:bone("shin" .. n, "leg" .. n, C(0, -1.35, 0, if fr then -14 else 14))
		r:egg("leg" .. n, V(1.0, 1.9, 1.2), C(0.08 * q, -0.55, 0), s)
		r:limb("shin" .. n, V(0.62, 1.5, 0.7), C(0, -0.6, 0), shade(s, -0.08))
		r:box("shin" .. n, V(0.9, 0.36, 1.2), C(0, -1.25, -0.2), shade(s, -0.15))
		for j = -1, 1 do r:spike("shin" .. n, V(0.18, 0.5, 0.18), C(j * 0.28, -1.32, -0.85, -100), "f0e4cc") end
	end
	for i, n in { "L", "R" } do
		local q = if i == 1 then -1 else 1
		r:bone("wing" .. n, "root", C(0.85 * q, 0.85, -0.75, 0, -12 * q, 28 * q))
		r:bone("tip" .. n, "wing" .. n, C(3.0 * q, 0, 0, 0, -10 * q, -22 * q))
		r:limb("wing" .. n, V(0.4, 3.2, 0.45), C(1.5 * q, 0, 0, 0, 0, 90), shade(s, -0.15))
		r:limb("tip" .. n, V(0.3, 3.6, 0.34), C(1.75 * q, 0, 0, 0, 0, 90), shade(s, -0.15))
		r:part("wing" .. n, V(3.0, 0.12, 2.6), C(1.5 * q, -0.06, 1.35), w, M.Fabric)
		r:part("tip" .. n, V(1.6, 0.1, 2.4), C(0.8 * q, -0.06, 1.2), shade(w, 0.08), M.Fabric)
		r:part("tip" .. n, V(1.5, 0.1, 1.7), C(2.3 * q, -0.06, 0.9), shade(w, 0.14), M.Fabric)
		for j = 1, 2 do r:limb("tip" .. n, V(0.16, 2.3 - j * 0.35, 0.16), C((j * 1.4 - 0.6) * q, 0, 1.1, 90), shade(s, -0.2)) end
		r:spike("tip" .. n, V(0.24, 0.7, 0.24), C(0, 0.35, -0.1), "2a201c")
	end
	return r:done({ anim = "dragon", height = 6.5, tails = 5 })
end

---------------------------------------------------------------- предметы и манекен
function B.prop(k)
	local r = Rig.new("prop")
	r:bone("root", nil, C(0, 0, 0))
	local kind = k.kind
	if kind == "barrel" then r:mesh("root", "Barrel_01", C(0, 0, 0), { base = true, size = V(2.6, 3.3, 2.6) })
	elseif kind == "crate" then r:mesh("root", "Crate_Wood_02", C(0, 0, 0, 0, 12), { base = true, size = V(2.9, 2.9, 2.9) })
	elseif kind == "urn" then r:mesh("root", "Vase_04", C(0, 0, 0), { base = true, size = V(2.1, 2.7, 2.1) })
	else
		-- треснувшая стена тайника: шесть глыб по ширине прохода
		for i = 0, 5 do r:mesh("root", if i % 2 == 0 then "Rock_Rectangle_05" else "Rock_Rectangle_06", C(-4.9 + (i % 3) * 4.9, if i < 3 then 0 else 5.6, 0, 0, i * 70, 0), { base = true, size = V(5.6, 6.6, 4.2), color = if i % 2 == 0 then "7a746c" else "6a645e", mat = M.Slate }) end
		for i = 1, 4 do r:part("root", V(0.16, 4.4, 0.16), C(-3 + i * 1.3, 4 + i % 2 * 2, -2.1, 0, 0, i * 50), "1a1614", nil, { shadow = false }) end
	end
	return r:done({ anim = "prop", height = 3 })
end
function B.dummy()
	local r = Rig.new("dummy")
	r:bone("root", nil, C(0, 0, 0))
	r:bone("body", "root", C(0, 0.3, 0))
	r:mesh("root", "Wood_Platform_02", C(0, 0.15, 0), { size = V(2.8, 0.4, 2.8) })
	r:part("body", V(3.6, 0.5, 0.5), C(0, 1.7, 0, 0, 0, 90), "6a4a30", M.Wood, { shape = "Cylinder" })
	r:part("body", V(3.4, 0.42, 0.42), C(0, 3.1, 0), "6a4a30", M.Wood, { shape = "Cylinder" })
	r:mesh("body", "Rock_Rectangle_04", C(0, 2.6, 0), { size = V(1.7, 2.1, 1.3), color = "c8a868", mat = M.Fabric })
	r:mesh("body", "Rock_Round_01", C(0, 4.25, 0), { size = V(1.25, 1.35, 1.25), color = "d8b878", mat = M.Fabric })
	r:box("body", V(1.8, 0.24, 1.4), C(0, 2.1, 0), "7a5030", M.Leather)
	r:part("body", V(0.14, 1.3, 1.3), C(0, 2.75, -0.68, 0, 90), "f0f0e8", nil, { shape = "Cylinder" })
	r:part("body", V(0.16, 0.8, 0.8), C(0, 2.75, -0.7, 0, 90), "d04a3a", nil, { shape = "Cylinder" })
	r:part("body", V(0.18, 0.32, 0.32), C(0, 2.75, -0.72, 0, 90), "f0f0e8", nil, { shape = "Cylinder" })
	return r:done({ anim = "dummy", height = 5 })
end

local cache = {}
--- Шаблон по описанию монстра (def = Data.monsters[id]).
function Monsters.get(def)
	local t = cache[def.id]
	if not t then
		t = (B[def.arch] or B.humanoid)(def.look)
		cache[def.id] = t
	end
	return t
end
--- Наряд жителя по его роли: недостающее в look берётся отсюда.
local HAIR = { long = "long", bun = "bun", wild = "mess", short = "short", braid = "tail" }
local ROLE = {
	keeper = function(k) return { robe = k.cloth, hairKind = "long", scarf = k.trim, hat = if k.blindfold then nil else "crownlet", slim = 0.86 } end,
	smith = function(k) return { apron = k.trim, fore = k.skin, pads = nil, pants = "3a3430", boot = "2a2420", belt = "2a2018", fat = true } end,
	noble = function(k) return { robe = k.cloth, scarf = k.trim, slim = 0.86 } end,
	alchemist = function(k) return { vest = "6a4a30", apron = "c8b890", pants = "4a4038", back = "Cauldron_01", backSize = V(1.3, 1.1, 1.1) } end,
	scholar = function(k) return { robe = k.cloth, scarf = k.trim, hatColor = k.cloth } end,
	knight = function(k) return { armor = k.metal, pads = k.metal, fore = k.metal, pants = k.cloth, boot = shade(k.metal, -0.3), belt = k.trim } end,
	villager = function(k) return { pants = "5a4a38", boot = "3a2c20", scarf = k.trim, apron = k.apron and k.trim or nil, fat = k.big and k.apron or nil, vest = if k.apron then nil else shade(k.cloth, -0.25) } end,
	rogue = function(k) return { hat = "hood", hatColor = k.cloth, vest = shade(k.cloth, -0.2), pants = "2a2430", boot = "1e1a22", belt = k.trim } end,
	warden = function(k) return { hat = "hood", hatColor = k.cloth, robe = k.cloth } end,
	witch = function(k) return { robe = k.cloth, hat = "wizard", hatColor = "2a2a30", scarf = k.trim } end,
	desert = function(k) return { robe = k.cloth, scarf = k.trim, hat = "turban", hatColor = "f0e8d8", fat = true } end,
}
--- Шаблон жителя.
function Monsters.npc(id: string, look)
	local t = cache["npc:" .. id]
	if not t then
		if look.style == "goblin" then t = B.goblin(look)
		else
			local k = table.clone(look)
			local f = ROLE[look.style]
			if f then for a, b in f(look) do if k[a] == nil or k[a] == true then k[a] = b end end end
			k.apron = if type(k.apron) == "string" then k.apron else nil
			k.hairKind = HAIR[look.hairStyle or ""] or k.hairKind or "short"
			if look.beard then k.beard = if look.longBeard then "long" else true end
			k.pants, k.boot = k.pants or shade(look.cloth, -0.35), k.boot or "3a2c22"
			k.style = "npc"
			t = B.humanoid(k)
		end
		cache["npc:" .. id] = t
	end
	return t
end
--- Рост жителя.
function Monsters.npcScale(look): number return if look.style == "goblin" then 0.95 elseif look.big then 1.1 elseif look.small then 0.82 else 1 end
--- Шаблон питомца (def = Data.pets[id]); масштаб — def.look.size.
function Monsters.pet(def)
	local t = cache["pet:" .. def.id]
	if not t then
		t = (B[def.arch] or B.wolf)(def.look)
		cache["pet:" .. def.id] = t
	end
	return t
end
Monsters.B = B
return Monsters
