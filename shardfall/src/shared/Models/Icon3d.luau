--!nonstrict
--[[ Объёмные значки: любой предмет, камень, руна, сфера, склянка или материал как модель.
Icon3d.item(look) и Icon3d.stack(stackId) → model, view {yaw, pitch, roll, pad}; Icon3d.show(viewport, model, view) ставит камеру.
Те же модели лежат на земле как добыча. ]]
local Data = require(script.Parent.Parent.Data)
local Rng = require(script.Parent.Parent.Core.Rng)
local Kit = require(script.Parent.Kit)
local Gems = require(script.Parent.Gems)
local Weapons = require(script.Parent.Weapons)
local Armor = require(script.Parent.Armor)

local M = Enum.Material
local NEON = M.Neon
local V, CF = Vector3.new, CFrame.new
local pi, rad = math.pi, math.rad
local function A(x, y, z) return CFrame.Angles(rad(x or 0), rad(y or 0), rad(z or 0)) end
local Icon3d = {}

local function part(m, s, cf, c, mat, shape, tr) return Kit.part(m, s, cf, c, mat or M.Metal, { shape = shape, tr = tr, shadow = false }) end
local function mesh(m, n, s, cf, c, mat, tr) return Kit.mesh(m, n, cf, { size = s, color = c, mat = mat or M.SmoothPlastic, tr = tr, shadow = false }) end
local function hoop(m, cf, r, w, d, c, mat, n, from, to)
	n, from, to = n or 20, from or 0, to or 2 * pi
	local len = (to - from) * r / n * 1.08
	for i = 0, n - 1 do
		local a = from + (i + 0.5) * (to - from) / n
		part(m, V(len, w, d), cf * CF(math.sin(a) * r, math.cos(a) * r, 0) * CFrame.Angles(0, 0, -a), c, mat)
	end
end

------------------------------------------------------------ украшения крупно
local GOLD, SILVER = "e8b84a", "c8ccd8"
local function ringModel(m, look, i, paint, glow)
	local c = Kit.hex(paint or Armor.RING[i] or "ffcf4a")
	local metal = if i == 1 or i == 6 or i == 9 then SILVER elseif i == 10 then "4a4458" else GOLD
	hoop(m, CF(), 1, 0.24, 0.42, metal, M.Metal, 22)
	hoop(m, CF(), 1.08, 0.12, 0.2, Kit.shade(metal, -0.25), M.Metal, 22)
	for s = -1, 1, 2 do part(m, V(0.3, 0.46, 0.5), CF(s * 0.42, 1.06, 0) * A(0, 0, -s * 24), Kit.shade(metal, 0.15)) end
	part(m, V(0.74, 0.22, 0.66), CF(0, 1.16, 0), metal)
	local g = look.g and look.g["1"]
	if g and g ~= "" then Gems.stone(m, g, CF(0, 1.34, 0), 0.86)
	else mesh(m, if i % 3 == 0 then "Jewel_05" elseif i % 3 == 1 then "Jewel_03" else "Jewel_02", V(0.72, 0.4, 0.72), CF(0, 1.42, 0), c, if i >= 6 or glow then NEON else M.Glass) end
	for q = 0, 3 do part(m, V(0.1, 0.34, 0.1), CF(0, 1.36, 0) * A(0, q * 90 + 45) * CF(0, 0, -0.36), metal) end
	return { yaw = 24, pitch = 14, roll = 0, pad = 1.05 }
end
local function amuletModel(m, look, i, paint, glow)
	local c = Kit.hex(paint or Armor.AMULET[i] or "ffcf4a")
	local metal = if i == 6 or i == 9 then "6a5a88" elseif i == 1 then "c8b490" else GOLD
	hoop(m, CF(0, 0.7, 0), 1.25, 0.1, 0.1, metal, M.Metal, 18, pi * 0.86 - pi * 2 + pi * 0.28, pi * 0.86)
	for s = -1, 1, 2 do part(m, V(0.12, 0.7, 0.12), CF(s * 0.3, -0.5, 0) * A(0, 0, s * 40), metal) end
	part(m, V(0.26, 1.3, 1.3), CF(0, -1.12, 0) * A(0, 90), metal, M.Metal, "Cylinder")
	part(m, V(0.3, 1, 1), CF(0, -1.12, 0) * A(0, 90), Kit.shade(metal, -0.45), M.Metal, "Cylinder")
	if i == 1 then for q = -1, 1 do mesh(m, "Bone_Spike_01", V(0.34, 1.1 - math.abs(q) * 0.3, 0.3), CF(q * 0.44, -1.9 + math.abs(q) * 0.16, 0) * A(180, 0, q * 14), "efe6d0") end end
	local g = look.g and look.g["1"]
	if g and g ~= "" then Gems.stone(m, g, CF(0, -1.12, -0.16) * A(-90), 0.92)
	else mesh(m, if i == 8 then "Jewel_05" else "Jewel_03", V(0.76, 0.36, 0.86), CF(0, -1.12, -0.2) * A(90), c, if i >= 7 or glow then NEON else M.Glass) end
	for q = 0, 3 do mesh(m, "Gem_01", V(0.2, 0.24, 0.2), CF(0, -1.12, -0.05) * A(0, 0, q * 90 + 45) * CF(0, 0.68, 0), c, NEON) end
	return { yaw = 12, pitch = 4, roll = 0, pad = 1.05 }
end

------------------------------------------------------------ предмет
local TILT = { bow = { 90, 0, -40 }, shield = { -22, 6, 0 }, tome = { 112, 12, 8 }, quiver = { 28, 8, -20 } }
--- Модель предмета по его виду look = {b, r, u, st, up, tm, g}.
function Icon3d.item(look, fx: boolean?)
	local b, _, paint, glow = Weapons.resolve(look)
	local slot = Data.bases[look.b].slot
	if b.cat == "weapon" or b.cat == "offhand" then
		local m = Weapons.build(look, { fx = fx })
		local t = TILT[b.kind]
		return m, if t then { yaw = t[1], pitch = t[2], roll = t[3], pad = 1 } else { yaw = if b.kind == "dagger" or b.kind == "sword" or b.kind == "greatsword" then 62 else 74, pitch = 4, roll = -42, pad = 0.98 }
	end
	local m = Instance.new("Model")
	if slot == "ring" then return m, ringModel(m, look, b.tier, paint, glow)
	elseif slot == "amulet" then return m, amuletModel(m, look, b.tier, paint, glow)
	elseif slot == "relic" then
		Armor.relic(m, b.tier, CF(), 2.6, paint, glow)
		local g = look.g and look.g["1"]
		if g and g ~= "" then Gems.stone(m, g, CF(0, -1.5, -0.5) * A(-60), 0.6) end
		return m, { yaw = 18, pitch = 10, roll = 0, pad = 1.05 }
	end
	if slot == "jewel" then
		local c = b.color or "7ac0ff"
		mesh(m, "Gem_02", V(1.7, 2, 1.7), CF(), c, M.Glass)
		mesh(m, "Gem_02", V(1, 1.2, 1), CF(), Kit.mix(c, "ffffff", 0.45), NEON)
		hoop(m, A(78), 1.25, 0.14, 0.14, GOLD)
		for i = 0, 2 do mesh(m, "Gem_01", V(0.3, 0.36, 0.3), A(78) * A(0, 0, i * 120) * CF(0, 1.25, 0), Kit.mix(c, "ffffff", 0.3), NEON) end
		return m, { yaw = 20, pitch = 12, roll = 8, pad = 1.05 }
	end
	local d, list = Armor.dummy({ [slot] = look }, { fx = fx })
	if slot == "gloves" then
		-- одной перчатки достаточно: пара разошлась бы по краям значка
		for _, e in list do if string.sub(e[2], 1, 4) == "Left" then e[1]:Destroy() end end
		mesh(d, "Rock_Rectangle_05", V(0.86, 0.5, 0.86), CF(1.5, 2.02, 0), "2a2622", M.Leather)
		return d, { yaw = 30, pitch = 10, roll = 14, pad = 1.06 }
	end
	return d, if slot == "cloak" then { yaw = 205, pitch = 4, roll = 0, pad = 1 } elseif slot == "belt" then { yaw = 16, pitch = 12, roll = 0, pad = 0.95 } elseif slot == "boots" then { yaw = 34, pitch = 12, roll = 0, pad = 1 } else { yaw = 22, pitch = 6, roll = 0, pad = 1 }
end

------------------------------------------------------------ то, что лежит стопками
local ORB = { orb_spark = { "7ac8ff", 1 }, orb_shift = { "6ae0a0", 2 }, orb_rise = { "5a9aff", 3 }, orb_chaos = { "ff9a4a", 4 }, orb_crown = { "c07aff", 5 }, orb_exalt = { "ffe070", 6 }, orb_null = { "4a4460", 7 }, orb_divine = { "fff2c0", 8 }, orb_scour = { "e8f0f8", 9 }, orb_corrupt = { "a020c0", 10 }, orb_regret = { "9ab0d8", 11 } }
local function orbModel(m, id: string)
	local o = ORB[id]
	local c, k = o[1], o[2]
	local inner = Kit.mix(c, "ffffff", 0.45)
	mesh(m, "GlowingOrb_05", V(1.5, 1.5, 1.5), CF(), inner, NEON)
	mesh(m, "GlowingOrb_05", V(2, 2, 2), CF(), c, M.Glass, 0.45)
	local gold = if k == 7 or k == 10 then "5a4a6a" elseif k == 9 or k == 11 then SILVER else GOLD
	if k == 1 then for i = 0, 5 do mesh(m, "Gem_Spike_01", V(0.24, 0.9, 0.24), A(0, i * 60, 90) * CF(0, 1.2, 0), inner, NEON) end
	elseif k == 2 then hoop(m, A(60), 1.25, 0.16, 0.16, gold, M.Metal, 18, 0, pi * 1.5) mesh(m, "Gem_01", V(0.5, 0.5, 0.5), A(60) * CF(-1.25, 0.1, 0), inner, NEON)
	elseif k == 3 then for i = 0, 2 do mesh(m, "Rock_Spike_03", V(0.4, 1 + i * 0.3, 0.3), CF((i - 1) * 0.62, 1.1 + (i == 1 and 0.3 or 0), 0), gold, M.Metal) end hoop(m, A(90) * CF(0, 0, 0.5), 1.1, 0.2, 0.2, gold)
	elseif k == 4 then for i = 0, 2 do hoop(m, A(i * 60, i * 40), 1.2, 0.12, 0.12, if i == 1 then inner else gold, if i == 1 then NEON else M.Metal, 18) end
	elseif k == 5 then hoop(m, A(90) * CF(0, 0, -0.6), 1, 0.34, 0.2, gold) for i = 0, 5 do mesh(m, "Rock_Spike_03", V(0.3, 0.8, 0.2), A(0, i * 60) * CF(0, 1.1, -0.98), gold, M.Metal) end
	elseif k == 6 then for i = 0, 7 do mesh(m, "Gem_04", V(0.26, 1.1, 0.2), A(0, 0, i * 45) * CF(0, 1.45, 0), if i % 2 == 0 then gold else inner, if i % 2 == 0 then M.Metal else NEON) end
	elseif k == 7 then hoop(m, A(75), 1.35, 0.3, 0.1, "1a1424", M.SmoothPlastic) mesh(m, "GlowingOrb_05", V(0.9, 0.9, 0.9), CF(0, 0, -0.6), "08040c", M.SmoothPlastic)
	elseif k == 8 then for s = -1, 1, 2 do for i = 0, 2 do mesh(m, "Gem_04", V(0.34, 1.5 - i * 0.25, 0.14), CF(s * (1 + i * 0.28), 0.3 - i * 0.34, 0.2) * A(0, 0, -s * (42 + i * 24)), "fff6dc", M.SmoothPlastic) end end hoop(m, CF(0, 1.4, 0) * A(80), 0.7, 0.12, 0.12, "ffe080", NEON)
	elseif k == 9 then for i = -1, 1 do part(m, V(2.2, 0.16, 0.3), CF(0, i * 0.5, -0.9) * A(0, 0, 18), "ffffff", NEON) end
	elseif k == 10 then mesh(m, "Rock_Spike_03", V(1.1, 1.6, 1.1), CF(0, 1.2, 0), c, M.Glass) for i = 0, 4 do mesh(m, "Bone_Horn_01", V(0.3, 1, 0.4), A(0, i * 72) * CF(0, -0.7, -1) * A(-50), "2a1630", M.SmoothPlastic) end
	else hoop(m, A(0, 90), 1.2, 0.14, 0.14, gold) part(m, V(0.14, 1, 0.1), CF(0, 0.3, -1.05), "2a3048") part(m, V(0.7, 0.14, 0.1), CF(0.25, -0.1, -1.05), "2a3048") end
	return { yaw = 20, pitch = 14, roll = 0, pad = 1.02 }
end

local STUFF = {
	orb_socket = function(m) part(m, V(2.4, 0.34, 0.34), A(0, 0, 90), SILVER, M.Metal, "Cylinder") mesh(m, "Rock_Spike_03", V(0.7, 1.1, 0.7), CF(0, -1.6, 0) * A(180), "8af0ff", NEON) part(m, V(1.5, 0.3, 0.5), CF(0, 1.2, 0), "7a5230", M.Wood) part(m, V(0.3, 0.8, 0.3), CF(0.7, 1.6, 0), "7a5230", M.Wood) hoop(m, A(90) * CF(0, 0, 0.7), 0.4, 0.2, 0.2, GOLD) return { yaw = 20, pitch = 8, roll = -28, pad = 1 } end,
	orb_quality = function(m) part(m, V(2.6, 0.8, 1.1), CF(), "8a92a0", M.Slate) part(m, V(2.64, 0.24, 1.14), CF(0, 0.4, 0), "a8d0ff", NEON, nil, 0.4) mesh(m, "Straightsword_01", V(0.5, 3.6, 0.14), CF(0.2, 1, 0) * A(0, 90, 72), SILVER, M.Metal) return { yaw = 30, pitch = 24, roll = 0, pad = 1 } end,
	orb_lock = function(m) part(m, V(0.5, 1.9, 1.9), A(0, 90), "c02a30", M.SmoothPlastic, "Cylinder") for i = 0, 6 do mesh(m, "Rock_Rounded_01", V(0.8, 0.4, 0.8), A(0, 0, i * 51) * CF(0, 0.85, 0) * A(90), "b0242a") end part(m, V(0.6, 1.2, 1.2), CF(0, 0, 0) * A(0, 90), "d84048", M.SmoothPlastic, "Cylinder") mesh(m, "Jewel_05", V(0.8, 0.3, 0.8), CF(0, 0, -0.32) * A(90), "ffd070", M.Metal) return { yaw = 14, pitch = 6, roll = 0, pad = 1.05 } end,
	scrap = function(m) for i, q in { { 0, 0, 0, 20 }, { 0.7, 0.3, -0.4, 80 }, { -0.7, 0.2, -0.3, -40 }, { 0.1, 0.8, 0.1, 130 } } do part(m, V(1.5, 0.3, 0.7), CF(q[1], q[2], q[3]) * A(i * 20, q[4], i * 25), if i % 2 == 0 then "8a8f98" else "a86a48", if i % 2 == 0 then M.Metal else M.CorrodedMetal) end mesh(m, "Tech_Cog_01", V(1.3, 1.3, 0.3), CF(0.2, 0.6, -0.7), "9aa0ac", M.Metal) return { yaw = 24, pitch = 24, roll = 0, pad = 1 } end,
	essence = function(m) mesh(m, "GlowingOrb_05", V(1.2, 1.5, 1.2), CF(0, -0.2, 0), "8ae8ff", NEON) mesh(m, "Rock_Spike_03", V(0.8, 1.6, 0.8), CF(0, 0.9, 0), "8ae8ff", NEON) for i = 0, 2 do mesh(m, "GlowingOrb_05", V(0.3, 0.3, 0.3), CF(math.cos(i * 2.1) * 1, 0.2 + i * 0.4, math.sin(i * 2.1)), "d0f8ff", NEON) end return { yaw = 0, pitch = 6, roll = 8, pad = 1.05 } end,
	starmetal = function(m) for i = 0, 1 do part(m, V(2.2, 0.7, 1), CF(0, i * 0.7, i * 0.2) * A(0, i * 24), "ffe6a0", M.Foil) part(m, V(1.8, 0.1, 0.6), CF(0, i * 0.7 + 0.36, i * 0.2) * A(0, i * 24), "fff8e0", NEON) end mesh(m, "Gem_01", V(0.6, 0.7, 0.6), CF(0.2, 1.7, 0), "fff0b0", NEON) return { yaw = 28, pitch = 26, roll = 0, pad = 1 } end,
	abyss_core = function(m) mesh(m, "GlowingOrb_05", V(1.3, 1.3, 1.3), CF(), "ff5ad0", NEON) for i = 0, 9 do mesh(m, "Rock_Spike_01", V(0.5, 1.4, 0.5), A(i * 137 % 360, i * 97) * CF(0, 0.95, 0), "2a1840", M.Slate) end return { yaw = 20, pitch = 14, roll = 0, pad = 1 } end,
	hide = function(m) mesh(m, "Rock_Flat_02", V(2.6, 0.3, 2.2), A(70), "9a6a40", M.Leather) mesh(m, "Rock_Flat_02", V(2.1, 0.32, 1.7), CF(0, 0, -0.06) * A(70, 0, 0), "b8895a", M.Fabric) for i = -1, 1, 2 do part(m, V(2.4, 0.14, 0.14), CF(0, i * 0.5, -0.4) * A(0, 0, 8), "5a3a22", M.Leather) end return { yaw = 14, pitch = 8, roll = 0, pad = 1 } end,
	ichor = function(m) mesh(m, "Vial_02", V(1, 2.4, 1), CF(), "d8f0c0", M.Glass, 0.3) mesh(m, "GlowingOrb_05", V(0.9, 1.3, 0.9), CF(0, -0.4, 0), "c0e040", NEON) part(m, V(0.3, 0.44, 0.44), CF(0, 1.2, 0) * A(0, 0, 90), "7a5230", M.Wood, "Cylinder") return { yaw = 0, pitch = 6, roll = -16, pad = 1.05 } end,
	frost_salt = function(m) for i = 0, 6 do part(m, V(0.8, 0.8, 0.8), CF(math.cos(i) * 0.7, (i % 3) * 0.45, math.sin(i) * 0.6) * A(i * 40, i * 70, i * 20), "d8f6ff", M.Ice, nil, 0.1) end return { yaw = 20, pitch = 22, roll = 0, pad = 1.05 } end,
	ember_ash = function(m) mesh(m, "Rock_Rounded_01", V(2.6, 1.2, 2.4), CF(0, 0, 0), "3a302c", M.Slate) for i = 0, 7 do mesh(m, "Rock_03", V(0.5, 0.4, 0.5), CF(math.cos(i * 1.9) * (0.3 + i * 0.09), 0.62 - i * 0.03, math.sin(i * 1.9) * (0.3 + i * 0.09)), if i % 2 == 0 then "ff8a30" else "ffcf60", NEON) end return { yaw = 20, pitch = 26, roll = 0, pad = 1.05 } end,
	rune_dust = function(m) mesh(m, "Stone_Vessel_01", V(2.2, 1.3, 2.2), CF(), "7a7488", M.Slate) mesh(m, "Rock_Rounded_01", V(1.7, 0.9, 1.7), CF(0, 0.65, 0), "b090ff", NEON) for i = 0, 3 do mesh(m, "Gem_01", V(0.24, 0.3, 0.24), CF(math.cos(i * 1.6) * 0.6, 1.4 + i * 0.2, math.sin(i * 1.6) * 0.4), "e0d0ff", NEON) end return { yaw = 20, pitch = 20, roll = 0, pad = 1.05 } end,
	moonherb = function(m) for i = -1, 1 do part(m, V(0.14, 2, 0.14), CF(i * 0.3, -0.3, 0) * A(0, 0, -i * 16), "5a9a4a", M.SmoothPlastic) mesh(m, "PurpleFlower", V(1, 0.9, 1), CF(i * 0.62, 0.9 - math.abs(i) * 0.24, 0), "8affd0", NEON) mesh(m, "Gem_04", V(0.34, 1.1, 0.14), CF(i * 0.5, -0.7, -0.2) * A(0, 0, -i * 55 - 10), "4a8a3e") end return { yaw = 10, pitch = 14, roll = 0, pad = 1.05 } end,
	bread = function(m) mesh(m, "GlowingOrb_05", V(2.6, 1.2, 1.4), CF(), "c8843e", M.Sand) for i = -1, 1 do part(m, V(0.18, 0.2, 1), CF(i * 0.6, 0.55, 0) * A(0, 24), "f0c888", M.Sand) end return { yaw = 24, pitch = 24, roll = 8, pad = 1.05 } end,
	stew = function(m) mesh(m, "Cauldron_01", V(2.3, 1.9, 2.4), CF()) mesh(m, "GlowingOrb_05", V(1.6, 0.4, 1.6), CF(0, 0.72, 0), "c8682a") for i = 0, 3 do part(m, V(0.4, 0.4, 0.4), CF(math.cos(i * 1.7) * 0.45, 0.9, math.sin(i * 1.7) * 0.45) * A(i * 30, i * 50), if i % 2 == 0 then "ffa040" else "e8d8a0") end return { yaw = 20, pitch = 26, roll = 0, pad = 1.05 } end,
	scroll_town = function(m) part(m, V(2, 0.6, 0.6), CF(0, 0.7, 0), "e8d8b0", M.Fabric, "Cylinder") part(m, V(1.9, 1.6, 0.1), CF(0, -0.2, -0.24) * A(8), "f0e4c4", M.Fabric) part(m, V(2.5, 0.24, 0.24), CF(0, 0.7, 0), "8a5a30", M.Wood, "Cylinder") hoop(m, CF(0, -0.2, -0.36) * A(8), 0.46, 0.1, 0.06, "ff9a40", NEON, 12) mesh(m, "Gem_01", V(0.36, 0.44, 0.14), CF(0, -0.2, -0.36), "ffb850", NEON) return { yaw = 20, pitch = 8, roll = -10, pad = 1.05 } end,
	book_skill = function(m) part(m, V(1.9, 2.4, 0.6), CF(), "4a2a78", M.Leather) part(m, V(1.75, 2.2, 0.64), CF(0.1, 0, 0), "f0e4c4", M.SmoothPlastic) for y = -1, 1, 2 do part(m, V(0.5, 0.4, 0.7), CF(0.75, y * 1.02, 0), GOLD) end mesh(m, "Jewel_03", V(0.8, 0.3, 0.9), CF(0, 0, -0.36) * A(90), "c090ff", NEON) hoop(m, CF(0, 0, -0.33), 0.7, 0.1, 0.06, GOLD, M.Metal, 14) return { yaw = 28, pitch = 10, roll = 6, pad = 1.05 } end,
	token_respec = function(m) for s = -1, 1, 2 do part(m, V(0.24, 1.7, 1.7), CF(0, s * 1.2, 0) * A(0, 0, 90), GOLD, M.Metal, "Cylinder") mesh(m, "Rock_Spike_05", V(1.2, 1.25, 1.2), CF(0, s * 0.55, 0) * A(if s > 0 then 180 else 0), "c8ecff", M.Glass, 0.3) end for i = 0, 2 do part(m, V(0.16, 2.4, 0.16), A(0, i * 120) * CF(0, 0, -0.74), GOLD) end mesh(m, "Rock_Spike_05", V(0.8, 0.7, 0.8), CF(0, -0.7, 0), "ffd060", NEON) return { yaw = 16, pitch = 10, roll = 14, pad = 1.02 } end,
	seal_abyss = function(m) part(m, V(0.4, 2.3, 2.3), A(0, 90), "2a1a40", M.Slate, "Cylinder") hoop(m, CF(0, 0, -0.18), 1.05, 0.2, 0.2, GOLD) hoop(m, CF(0, 0, -0.22), 0.62, 0.12, 0.08, "c060ff", NEON, 16) for i = 0, 4 do part(m, V(0.12, 1.1, 0.08), CF(0, 0, -0.22) * A(0, 0, i * 72) * CF(0, 0.3, 0), "c060ff", NEON) end return { yaw = 18, pitch = 8, roll = 0, pad = 1.05 } end,
	key_vault = function(m) part(m, V(0.3, 2.2, 0.3), CF(0, -0.4, 0), GOLD) hoop(m, CF(0, 1.1, 0), 0.6, 0.24, 0.3, GOLD, M.Metal, 14) for i = 0, 1 do part(m, V(0.7, 0.26, 0.26), CF(0.4, -1.3 + i * 0.5, 0), GOLD) end mesh(m, "Jewel_02", V(0.5, 0.3, 0.5), CF(0, 1.1, 0) * A(90), "ff5a4a", NEON) return { yaw = 12, pitch = 4, roll = -38, pad = 1 } end,
	sigil_boss = function(m) mesh(m, "Bone_Skull_01", V(1.7, 2, 2), CF(0, 0.1, 0)) hoop(m, CF(0, 0, 0.7), 1.3, 0.2, 0.2, "8a2a2a", M.Metal) for i = 0, 5 do mesh(m, "Bone_Spike_01", V(0.24, 0.9, 0.24), CF(0, 0, 0.7) * A(0, 0, i * 60) * CF(0, 1.6, 0), "ff5a4a", NEON) end return { yaw = 14, pitch = 4, roll = 0, pad = 1 } end,
}
local BOTTLE = { life = "Potion_01", mana = "Potion_02", barrier = "Potion_03", speed = "Potion_04", stone = "Potion_05", rage = "Potion_06", ward = "Potion_07", greed = "Potion_08" }
--- Склянка. full — доля содержимого 0..1.
function Icon3d.flask(id: string, color, full: number?)
	local m = Instance.new("Model")
	local name = BOTTLE[id] or "Potion_09"
	local s = Kit.size(name)
	local k = 2.4 / s.Y
	Kit.mesh(m, name, CF(), { size = s * k, color = Kit.mix(color, "ffffff", 0.7), mat = M.Glass, tr = 0.55 })
	local f = math.clamp(full or 1, 0, 1)
	if f > 0.02 then Kit.mesh(m, name, CF(0, -s.Y * k * 0.06 - s.Y * k * 0.36 * (1 - f), 0), { size = V(s.X * k * 0.86, s.Y * k * 0.74 * f, s.Z * k * 0.86), color = Kit.shade(color, 0.06), mat = M.SmoothPlastic }) end
	part(m, V(0.4, s.X * k * 0.3, s.X * k * 0.3), CF(0, s.Y * k * 0.46, 0) * A(0, 0, 90), "8a5a30", M.Wood, "Cylinder")
	return m, { yaw = 10, pitch = 6, roll = -10, pad = 1.04 }
end
--- Модель стопки: сфера, материал, камень, руна.
function Icon3d.stack(id: string)
	local m = Instance.new("Model")
	local kind, cut = Gems.parse(id)
	if kind and Data.gems[kind] then
		Gems.stone(m, id, CF(), 2)
		return m, { yaw = 22, pitch = 24, roll = 0, pad = 1.08 }, cut
	end
	local rune, rank = string.match(id, "^rune:([%w_]+):(%d+)$")
	if rune then
		local d = Data.runes[rune]
		local c, n = d and d.color or "ffffff", tonumber(rank) or 1
		local rng = Rng.new("glyph/" .. rune)
		Kit.mesh(m, "Rock_Rectangle_05", CF(), { size = V(1.9, 2.5, 0.7), color = Kit.mix("6a6672", c, 0.12), mat = M.Slate })
		-- знак руны: свой узор из чёрточек
		part(m, V(0.2, 1.4, 0.1), CF(0, 0, -0.36), c, NEON)
		for i = 1, 3 + rng:int(0, 1) do part(m, V(0.17, rng:float(0.5, 0.9), 0.1), CF(rng:pick({ -0.26, 0.26, 0 }), rng:float(-0.55, 0.6), -0.37) * A(0, 0, rng:pick({ 45, -45, 90, 60, -60 })), c, NEON) end
		for i = 1, n do mesh(m, "Gem_01", V(0.2, 0.22, 0.16), CF((i - (n + 1) / 2) * 0.3, -1.02, -0.36), "ffe6a0", NEON) end
		return m, { yaw = 20, pitch = 8, roll = 6, pad = 1.02 }, n
	end
	if ORB[id] then return m, orbModel(m, id) end
	local f = STUFF[id]
	if f then return m, f(m) end
	if string.sub(id, 1, 7) == "elixir_" then
		local c = ({ elixir_xp = "b48aff", elixir_luck = "ffd84a", elixir_might = "ff5a4a", elixir_stone = "b8a080" })[id] or "8affc0"
		m:Destroy()
		return Icon3d.flask(({ elixir_xp = "ward", elixir_luck = "greed", elixir_might = "rage", elixir_stone = "stone" })[id] or "life", c, 1)
	end
	mesh(m, "Crate_Wood_02", V(2, 2, 2), CF(), "8a6a42", M.Wood)
	return m, { yaw = 24, pitch = 20, roll = 0, pad = 1 }
end
--- Кучка монет.
function Icon3d.gold(n: number?)
	local m = Instance.new("Model")
	n = n or 100
	Kit.mesh(m, if n < 50 then "Coins_01" elseif n < 400 then "Coins_02" elseif n < 3000 then "Coins_03" else "Coins_04", CF(), { s = 1.3 })
	return m, { yaw = 20, pitch = 30, roll = 0, pad = 1 }
end

--- Границы видимых деталей модели в осях камеры.
local function span(model, rot: CFrame)
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.95 then
			local cf, h = rot:ToObjectSpace(p.CFrame), p.Size / 2
			local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
			local e = V(math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(b.X) * h.Z, math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(b.Y) * h.Z, math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(b.Z) * h.Z)
			lo, hi = lo:Min(cf.Position - e), hi:Max(cf.Position + e)
		end
	end
	if lo.X > hi.X then return V(0, 0, 0), V(1, 1, 1) end
	return (lo + hi) / 2, hi - lo
end
Icon3d.span = span
--- Камера для значка: возвращает CFrame и угол обзора. Лицо модели смотрит на −Z.
function Icon3d.camera(model, view, fov: number?, aspect: number?)
	fov = fov or 24
	local rot = CFrame.Angles(0, rad(180 + (view.yaw or 0)), 0) * CFrame.Angles(rad(-(view.pitch or 0)), 0, 0) * CFrame.Angles(0, 0, rad(-(view.roll or 0)))
	local mid, size = span(model, rot)
	local half = math.max(size.Y / 2, size.X / 2 / (aspect or 1)) * (view.pad or 1) * 1.06
	local d = half / math.tan(rad(fov / 2)) + size.Z / 2
	return rot * CF(mid) * CF(0, 0, d), fov
end
--- Показывает модель в ViewportFrame.
function Icon3d.show(vp, model, view)
	local cam = vp:FindFirstChildOfClass("Camera") or Instance.new("Camera")
	local cf, fov = Icon3d.camera(model, view)
	cam.FieldOfView = fov
	cam.CFrame = cf
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Ambient, vp.LightColor = Color3.fromRGB(150, 150, 165), Color3.fromRGB(255, 250, 238)
	vp.LightDirection = (cf * CFrame.Angles(rad(-28), rad(24), 0)).LookVector
	model.Parent = vp
	return cam
end
return Icon3d
