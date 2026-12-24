--!nonstrict
--[[ Доспехи и украшения поверх тела игрока (R15). Каждая деталь описана в размерах обычного тела
и пересчитывается под настоящие размеры частей, поэтому подходит любому аватару.
Armor.wear(char, looks) — надеть всё; Armor.dummy(looks) — то же на невидимом манекене (для значков и меню).
looks = { helm = look, chest = look, … }, look как у оружия. ]]
local Kit = require(script.Parent.Kit)
local Rig = require(script.Parent.Rig)
local Gems = require(script.Parent.Gems)
local Data = require(script.Parent.Parent.Data)
local Weapons = require(script.Parent.Weapons)
local M = Enum.Material
local V, CF = Vector3.new, CFrame.new
local rad = math.rad
local NEON = M.Neon
local shade, mix, hex = Kit.shade, Kit.mix, Kit.hex
local function C(x, y, z, rx, ry, rz) return CF(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0)) end
local Armor = {}

-- обычное тело: размер и место части в покое (земля на нуле, лицо в -Z)
local BODY = {
	Head = { V(1.25, 1.2, 1.25), CF(0, 4.5, 0) }, UpperTorso = { V(2, 1.6, 1), CF(0, 3.2, 0) }, LowerTorso = { V(2, 0.4, 1), CF(0, 2.2, 0) },
	LeftUpperArm = { V(1, 1.17, 1), CF(-1.5, 3.37, 0) }, RightUpperArm = { V(1, 1.17, 1), CF(1.5, 3.37, 0) },
	LeftLowerArm = { V(1, 1.05, 1), CF(-1.5, 2.78, 0) }, RightLowerArm = { V(1, 1.05, 1), CF(1.5, 2.78, 0) },
	LeftHand = { V(1, 0.3, 1), CF(-1.5, 2.15, 0) }, RightHand = { V(1, 0.3, 1), CF(1.5, 2.15, 0) },
	LeftUpperLeg = { V(1, 1.22, 1), CF(-0.5, 1.58, 0) }, RightUpperLeg = { V(1, 1.22, 1), CF(0.5, 1.58, 0) },
	LeftLowerLeg = { V(1, 1.19, 1), CF(-0.5, 0.8, 0) }, RightLowerLeg = { V(1, 1.19, 1), CF(0.5, 0.8, 0) },
	LeftFoot = { V(1, 0.3, 1), CF(-0.5, 0.15, 0) }, RightFoot = { V(1, 0.3, 1), CF(0.5, 0.15, 0) },
}
Armor.BODY = BODY

-- { основной, отделка, сияние }
local METAL = { { "7a5140", "5a4a40" }, { "82868f", "5a5e68" }, { "b4bcc8", "c8a04a" }, { "c8873a", "ffd27a", "ffb84a" }, { "8ec4e0", "e8f6ff", "8fe0ff" }, { "5c484a", "b0643a", "ff6a2a" }, { "6f58a8", "c9b4f0", "b07aff" }, { "d4dcf4", "ffd86a", "ffe9a0" }, { "46386e", "8a5ae8", "9a5aff" }, { "f2e2b8", "ffc84a", "ffd86a" } }
local LEATHER = { { "6b523a", "3e2e22" }, { "8a5a34", "c8a04a" }, { "5e5a58", "a8a098" }, { "a8692e", "5a3418", "ffb84a" }, { "b4c4d0", "f4f8fc", "8fe0ff" }, { "7a2a22", "d87a3a", "ff6a2a" }, { "5a4694", "b89af0", "b07aff" }, { "2e3c70", "ffe08a", "ffe9a0" }, { "3c2e5c", "8a5aff", "9a5aff" }, { "d8c088", "fff0c0", "ffd86a" } }
local CLOTH = { { "8a7c66", "5a4e3e" }, { "d0c29c", "7a5a3a" }, { "4e7a5a", "c8a04a" }, { "a83a4a", "ffd27a", "ffb84a" }, { "9ac8e4", "ffffff", "8fe0ff" }, { "3c2c30", "ff7a3a", "ff6a2a" }, { "7246c0", "d8c0ff", "b07aff" }, { "24346a", "ffe08a", "ffe9a0" }, { "33265a", "9a6aff", "9a5aff" }, { "f4ead0", "ffc84a", "ffd86a" } }

local function palette(kind: string, t: number, paint, glow)
	local src = if kind == "cloth" then CLOTH elseif kind == "leather" or kind == "shadow" then LEATHER else METAL
	local p = src[t]
	local main, trim, g = hex(p[1]), hex(p[2]), hex(p[3] or p[2])
	if kind == "shadow" then main = mix(main, "1c1628", 0.42) end
	if paint then
		main = mix(main, paint, 0.62)
		trim = mix(trim, shade(paint, 0.45), 0.5)
		g = hex(glow or paint)
	end
	return { m = main, d = shade(main, -0.35), l = shade(main, 0.2), t = trim, g = g, lit = p[3] ~= nil or glow ~= nil,
		mat = if kind == "cloth" then M.Fabric elseif kind == "leather" or kind == "shadow" then M.Leather else M.Metal,
		cloth = if kind == "templar" then hex(({ "8a7a60", "9aa0a8", "f0f0f0", "a83a3a", "e8f4ff", "5a2420", "4a2a90", "2a3a80", "1c1430", "fffaf0" })[t]) else shade(main, -0.35), n = if t <= 3 then 1 elseif t <= 7 then 2 else 3, tier = t }
end

---------------------------------------------------------------- сборка
--[[ Каждая деталь: add(часть тела, форма или имя модели, размер, место, цвет, материал, настройки).
Форма: имя из Rig.SHAPE, "part"/"cyl"/"wedge" или имя меша. ]]
local function maker(m, limbs)
	local list = {}
	local function add(limb: string, shape: string, size: Vector3, cf: CFrame, color, mat, o)
		local L = limbs[limb]
		if not L then return nil end
		local k = L.k
		local sz, at = size * k, CF(cf.Position * k) * cf.Rotation
		local w = L.cf * at
		local p
		o = o or {}
		if shape == "part" or shape == "cyl" or shape == "wedge" or shape == "sphere" then
			p = Kit.part(m, sz, w, color, mat or M.SmoothPlastic, { shape = if shape == "cyl" then "Cylinder" elseif shape == "wedge" then "Wedge" elseif shape == "sphere" then "Ball" else nil, tr = o.tr, shadow = o.shadow, refl = o.refl })
		else
			local s = Rig.SHAPE[shape]
			p = Kit.mesh(m, if s then s[1] else shape, w, { size = sz, color = color, mat = mat, tr = o.tr, shadow = o.shadow })
		end
		p.Name = o.name or shape
		table.insert(list, { p, limb, at })
		return p
	end
	local function both(limb: string, f) for _, s in { -1, 1 } do f((if s < 0 then "Left" else "Right") .. limb, s) end end
	return add, both, list
end
local function gem(ctx, look, i: number, limb: string, cf: CFrame, s: number)
	local id = look.g and look.g[tostring(i)]
	if not id then return end
	local L = ctx.limbs[limb]
	if not L then return end
	local at = CF(cf.Position * L.k) * cf.Rotation
	local p = Gems.stone(ctx.model, id, L.cf * at, s * L.k.Y)
	if p then table.insert(ctx.list, { p, limb, at }) end
	local kind, cut = Gems.parse(id)
	if cut > (ctx.cut or 0) then ctx.cut, ctx.gem, ctx.gemLimb = cut, kind, limb end
end

--- Подкладка под доспех: закрывает тело целиком.
local function under(ctx, color, mat, legs)
	local add = ctx.add
	add("UpperTorso", "part", V(2.05, 1.65, 1.05), CF(), color, mat, { shadow = false })
	add("LowerTorso", "part", V(2.05, 0.46, 1.05), CF(), color, mat, { shadow = false })
	ctx.both("UpperArm", function(l) add(l, "part", V(1.05, 1.21, 1.05), CF(), color, mat, { shadow = false }) end)
	if legs then ctx.both("UpperLeg", function(l) add(l, "part", V(1.04, 1.0, 1.04), C(0, 0.14, 0), color, mat, { shadow = false }) end) end
end
local SLOT = {}
-------------------------------- нагрудник
local PAULDRON = "Rock_Rounded_01"
local function spikes(add, limb, s, P)
	if P.tier == 4 then add(limb, "horn", V(0.4, 0.9, 0.24), C(s * 0.35, 0.95, 0, 0, if s > 0 then 180 else 0, -14), P.t, M.Metal)
	elseif P.tier == 5 or P.tier == 7 then
		for i, q in { { 0.3, 0.95, -0.1, 24, 0.95 }, { 0.52, 0.72, 0.18, 48, 0.75 }, { 0.12, 0.88, 0.24, 8, 0.65 } } do add(limb, "shard", V(0.24, q[5], 0.24), C(s * q[1], q[2], q[3], 0, 0, -s * q[4]), P.g, if P.tier == 5 then M.Glass else NEON) end
	elseif P.tier == 6 then for i = 0, 2 do add(limb, "spike", V(0.26, 0.85 - i * 0.12, 0.26), C(s * (0.2 + i * 0.22), 0.88 - i * 0.2, 0, 0, 0, -s * (15 + i * 28)), P.t, M.Metal) end
	elseif P.tier == 8 or P.tier == 10 then for i = 0, 3 do add(limb, "Gem_04", V(0.13, 1.15 - i * 0.18, 0.34), C(s * (0.42 + i * 0.1), 0.95 - i * 0.2, 0.18 + i * 0.05, -18, 0, -s * (24 + i * 20)), if P.tier == 10 then P.t else P.l, M.Metal) end
	elseif P.tier == 9 then
		add(limb, "horn", V(0.55, 1.4, 0.3), C(s * 0.5, 1.0, 0, 0, if s > 0 then 180 else 0, -30), P.d, M.Slate)
		add(limb, "shard", V(0.2, 0.7, 0.2), C(s * 0.15, 0.88, 0, 0, 0, -s * 10), P.g, NEON)
	end
end
function SLOT.chest(ctx, look, kind, P)
	local add, both = ctx.add, ctx.both
	local T, L = "UpperTorso", "LowerTorso"
	under(ctx, if kind == "cloth" then P.m else P.d, if kind == "cloth" or kind == "plate" or kind == "templar" then M.Fabric else M.Leather, kind ~= "cloth")
	if kind == "plate" or kind == "templar" then
		add(T, "box", V(2.2, 1.62, 1.26), C(0, 0.02, 0), P.m, P.mat)
		for _, s in { -1, 1 } do add(T, "block", V(0.98, 0.86, 0.34), C(s * 0.48, 0.28, -0.56, -8, s * -8, 0), P.l, P.mat) end
		for i = 0, 1 do add(T, "box", V(1.5 - i * 0.14, 0.28, 0.24), C(0, -0.34 - i * 0.26, -0.58), P.m, P.mat) end
		add(T, "box", V(1.42, 0.34, 1.2), C(0, 0.82, 0.02), P.t, M.Metal)
		add(T, "block", V(1.5, 1.2, 0.3), C(0, 0.12, 0.6), P.d, P.mat)
		add(L, "box", V(2.12, 0.52, 1.2), C(0, 0, 0), P.d, P.mat)
		if kind == "templar" then
			-- накидка с крестом
			add(T, "part", V(0.92, 1.5, 0.08), C(0, -0.02, -0.76), P.cloth, M.Fabric)
			add(L, "part", V(0.96, 1.25, 0.08), C(0, -0.5, -0.66), P.cloth, M.Fabric)
			add(L, "part", V(1.5, 1.35, 0.08), C(0, -0.52, 0.66), P.cloth, M.Fabric)
			add(T, "part", V(0.16, 0.95, 0.05), C(0, 0.1, -0.82), P.t, if P.n >= 3 then NEON else M.Metal)
			add(T, "part", V(0.6, 0.16, 0.05), C(0, 0.28, -0.82), P.t, if P.n >= 3 then NEON else M.Metal)
			add(L, "part", V(1.0, 0.1, 0.1), C(0, -1.08, -0.66), P.t, M.Metal)
		else
			add(T, "part", V(0.14, 1.3, 0.1), C(0, 0.05, -0.74), P.t, M.Metal)
			for i = -1, 1 do add(L, "block", V(0.66, 0.66, 0.16), C(i * 0.64, -0.36, -0.58, 10), if i == 0 then P.l else P.m, P.mat) end
		end
		both("UpperLeg", function(l, s) add(l, "block", V(0.3, 0.86, 1.02), C(s * 0.46, 0.12, 0, 0, 0, s * 8), P.m, P.mat) end)
		both("UpperArm", function(l, s)
			add(l, PAULDRON, V(1.5, 0.82, 1.5), C(s * 0.14, 0.44, 0, 0, 0, -s * 10), P.m, P.mat)
			if P.n >= 2 then add(l, "box", V(1.36, 0.3, 1.36), C(s * 0.16, 0.1, 0, 0, 0, -s * 8), P.l, P.mat) end
			add(l, "part", V(1.44, 0.1, 1.44), C(s * 0.13, 0.26, 0, 0, 0, -s * 10), P.t, M.Metal)
			spikes(add, l, s, P)
		end)
	elseif kind == "scale" then
		add(T, "box", V(2.14, 1.6, 1.18), C(0, 0, 0), P.d, M.Leather)
		-- ряды чешуи
		for i = 0, 4 do
			local y = 0.6 - i * 0.3
			for x = -2, 2 do add(T, "drop", V(0.5, 0.46, 0.2), C(x * 0.42 + (i % 2) * 0.1, y, -0.6, 170), if (x + i) % 2 == 0 then P.m else P.l, P.mat) end
			add(T, "part", V(2.18, 0.2, 0.16), C(0, y, 0.6, -10), P.m, P.mat)
		end
		add(T, "box", V(1.3, 0.3, 1.14), C(0, 0.82, 0), P.t, M.Metal)
		add(L, "box", V(2.12, 0.5, 1.18), C(0, 0, 0), P.d, M.Leather)
		both("UpperLeg", function(l, s) for i = 0, 2 do add(l, "drop", V(0.42, 0.7, 0.2), C(-0.34 + i * 0.34, 0.2, -0.54, 172), if i % 2 == 0 then P.m else P.l, P.mat) end add(l, "block", V(0.24, 0.8, 1), C(s * 0.5, 0.14, 0, 0, 0, s * 8), P.m, P.mat) end)
		both("UpperArm", function(l, s)
			for i = 0, 2 do add(l, "box", V(1.36 - i * 0.08, 0.34, 1.32 - i * 0.06), C(s * 0.1, 0.5 - i * 0.26, 0, 0, 0, -s * 9), if i % 2 == 0 then P.m else P.l, P.mat) end
			if P.n >= 2 then spikes(add, l, s, P) end
		end)
	elseif kind == "leather" or kind == "shadow" then
		add(T, "box", V(2.12, 1.58, 1.14), C(0, 0, 0), P.m, P.mat)
		add(T, "part", V(0.5, 1.3, 0.08), C(0, 0.06, -0.6), P.d, M.Fabric)
		for i = 0, 3 do add(T, "part", V(0.62, 0.05, 0.05), C(0, 0.45 - i * 0.28, -0.66, 0, 0, if i % 2 == 0 then 18 else -18), P.t, M.Fabric) end
		add(T, "part", V(0.26, 2.05, 1.22), C(0, 0.05, 0, 0, 0, 38), shade(P.d, -0.2), M.Leather)
		add(T, "part", V(0.34, 0.34, 0.1), C(0.2, 0.05, -0.64, 0, 0, 38), P.t, M.Metal)
		add(L, "box", V(2.1, 0.5, 1.14), C(0, 0, 0), P.d, P.mat)
		both("UpperLeg", function(l, s) for i = 0, 1 do add(l, "part", V(0.42, 0.85, 0.1), C(-0.24 + i * 0.48, 0.12, -0.55, 5), if i == 0 then P.m else P.d, P.mat) end add(l, "part", V(0.1, 0.9, 0.9), C(s * 0.55, 0.12, 0, 0, 0, s * 5), P.m, P.mat) end)
		both("UpperArm", function(l, s)
			if P.tier == 3 or P.tier == 5 then add(l, "Plant_Hedge_Bush_01", V(1.55, 0.75, 1.55), C(s * 0.12, 0.5, 0), P.t, M.Fabric)
			else
				add(l, PAULDRON, V(1.34, 0.6, 1.34), C(s * 0.12, 0.46, 0, 0, 0, -s * 14), P.m, P.mat)
				add(l, "box", V(1.24, 0.24, 1.24), C(s * 0.12, 0.2, 0, 0, 0, -s * 12), P.t, P.mat)
			end
			if P.n >= 2 and P.tier ~= 5 then for i = 0, 1 do add(l, "spike", V(0.2, 0.62, 0.2), C(s * (0.24 + i * 0.26), 0.82 - i * 0.18, 0, 0, 0, -s * (18 + i * 30)), if P.lit and P.tier >= 7 then P.g else P.t, if P.tier >= 7 then NEON else M.Metal) end end
		end)
		if kind == "shadow" then
			add(T, "box", V(1.6, 0.5, 1.4), C(0, 0.84, 0), P.d, M.Fabric)
			add(T, "part", V(0.44, 1.7, 0.08), C(0.5, 0.05, 0.68, -8, 0, 6), P.d, M.Fabric)
			add(T, "part", V(0.36, 1.4, 0.08), C(0.1, 0.2, 0.7, -10, 0, -4), P.m, M.Fabric)
		end
	else -- роба: широкие полы на ногах, чтобы ткань шла вместе с шагом
		add(T, "box", V(2.12, 1.6, 1.14), C(0, 0, 0), P.m, M.Fabric)
		add(T, "part", V(0.62, 1.55, 0.08), C(0, 0, -0.6), P.d, M.Fabric)
		for _, s in { -1, 1 } do add(T, "part", V(0.12, 1.55, 0.1), C(s * 0.34, 0, -0.62), P.t, M.Fabric) end
		add(T, "box", V(1.5, 0.42, 1.26), C(0, 0.8, 0.04), P.t, M.Fabric)
		add(L, "box", V(2.14, 0.56, 1.2), C(0, -0.04, 0), P.m, M.Fabric)
		add(L, "part", V(0.7, 1.7, 0.07), C(0, -0.85, -0.74, 4), P.d, M.Fabric)
		add(L, "part", V(0.72, 0.12, 0.09), C(0, -1.62, -0.78, 4), P.t, M.Fabric)
		both("UpperLeg", function(l, s) add(l, "block", V(1.22, 1.5, 1.34), C(s * 0.06, 0, 0), P.m, M.Fabric) end)
		both("LowerLeg", function(l, s)
			add(l, "block", V(1.36, 1.3, 1.5), C(s * 0.08, 0.14, 0), P.m, M.Fabric)
			add(l, "part", V(1.24, 0.12, 1.38), C(s * 0.08, -0.4, 0), P.t, M.Fabric)
		end)
		both("UpperArm", function(l, s)
			add(l, "block", V(1.16, 1.15, 1.16), C(0, 0, 0), P.m, M.Fabric)
			add(l, PAULDRON, V(1.4, 0.55, 1.4), C(s * 0.1, 0.48, 0, 0, 0, -s * 12), if P.n >= 2 then P.t else P.d, if P.n >= 2 then M.Metal else M.Fabric)
			if P.n >= 2 then add(l, "gem", V(0.24, 0.5, 0.24), C(s * 0.4, 0.86, 0, 0, 0, -s * 20), P.g, NEON) end
			if P.n >= 3 then for i = 0, 1 do add(l, "shard", V(0.2, 0.7, 0.2), C(s * (0.62 + i * 0.16), 0.6 - i * 0.28, 0, 0, 0, -s * (48 + i * 26)), P.t, M.Metal) end end
		end)
	end
	if P.lit and not (look.g and look.g["1"]) and kind ~= "templar" then add(T, "Jewel_03", V(0.4, 0.16, 0.4), C(0, 0.34, -0.8, 90), P.g, NEON) end
	gem(ctx, look, 1, T, C(0, 0.34, -0.82, -90), 0.5)
	gem(ctx, look, 2, T, C(-0.52, 0.42, -0.76, -90), 0.32)
	gem(ctx, look, 3, T, C(0.52, 0.42, -0.76, -90), 0.32)
	gem(ctx, look, 4, T, C(0, 0.84, -0.66, -90), 0.3)
end
-------------------------------- шлем
local function hood(add, P, tall)
	local H = "Head"
	add(H, PAULDRON, V(1.66, 0.72, 1.72), C(0, 0.62, 0.1), P.m, M.Fabric)
	add(H, "block", V(1.52, 1.3, 0.9), C(0, -0.08, 0.42), P.m, M.Fabric)
	for _, s in { -1, 1 } do add(H, "block", V(0.26, 1.3, 1.24), C(s * 0.68, -0.08, 0.1, 0, 0, s * -3), P.m, M.Fabric) end
	add(H, "part", V(1.4, 0.14, 0.12), C(0, 0.42, -0.72, -12), P.t, M.Fabric)
	add(H, "cone", V(0.8, if tall then 1.2 else 0.8, 0.8), C(0, 0.62, 0.62, 58), P.m, M.Fabric)
	add(H, "box", V(1.62, 0.36, 1.5), C(0, -0.68, 0.08), P.d, M.Fabric)
end
function SLOT.helm(ctx, look, kind, P)
	local add = ctx.add
	local H = "Head"
	local t = P.tier
	local front = -0.78
	if kind == "plate" or kind == "templar" then
		local tpl = kind == "templar"
		add(H, "block", V(1.5, if tpl then 1.6 else 1.3, 1.56), C(0, if tpl then 0.04 else -0.06, 0.02), P.m, P.mat)
		if not tpl then add(H, PAULDRON, V(1.56, 0.86, 1.62), C(0, 0.46, 0.02), P.l, P.mat) else add(H, "box", V(1.56, 0.2, 1.62), C(0, 0.72, 0.02), P.t, M.Metal) end
		add(H, "part", V(1.06, 0.15, 0.1), C(0, 0.1, front), "0c0a10", M.SmoothPlastic, { shadow = false })
		if tpl then
			add(H, "part", V(0.18, 1.2, 0.12), C(0, 0, front - 0.02), P.t, M.Metal)
			add(H, "part", V(1.2, 0.12, 0.12), C(0, 0.24, front - 0.02), P.t, M.Metal)
			for i = -1, 1, 2 do for j = 0, 2 do add(H, "part", V(0.08, 0.08, 0.06), C(i * (0.24 + j * 0.16), -0.24 - (j % 2) * 0.14, front), "0c0a10", nil, { shadow = false }) end end
			if P.n >= 2 then for i = 0, 11 do local a = i / 12 * math.pi * 2 add(H, "part", V(0.4, 0.08, 0.1), CF(math.sin(a) * 0.74, 1.15, math.cos(a) * 0.74 + 0.1) * CFrame.Angles(0, a, 0), P.g, NEON, { shadow = false }) end end
			if P.n >= 3 then for _, s in { -1, 1 } do for i = 0, 3 do add(H, "Gem_04", V(0.1, 1.2 - i * 0.2, 0.32), C(s * (0.84 + i * 0.05), 0.5 - i * 0.16, 0.18 + i * 0.12, -28 - i * 14, 0, -s * 14), P.t, M.Metal) end end end
		else
			add(H, "part", V(0.12, 0.62, 0.1), C(0, -0.26, front), "0c0a10", M.SmoothPlastic, { shadow = false })
			add(H, "part", V(1.6, 0.14, 1.66), C(0, 0.3, 0.02), P.t, M.Metal)
			for _, s in { -1, 1 } do add(H, "cyl", V(0.12, 0.34, 0.34), C(s * 0.8, 0.1, 0), P.t, M.Metal) end
			if t == 3 then add(H, "egg", V(0.26, 1.7, 0.66), C(0, 0.92, 0.12, 78), "b02a2a", M.Fabric)
			elseif t == 4 then for i = -1, 1 do add(H, "shard", V(0.22, 0.9 - math.abs(i) * 0.25, 0.2), C(i * 0.3, 0.95 - math.abs(i) * 0.1, -0.45, 0, 0, -i * 22), P.t, M.Metal) end
			elseif t == 5 then for _, s in { -1, 1 } do add(H, "horn", V(0.42, 1.1, 0.26), C(s * 0.82, 0.8, 0, 0, if s > 0 then 180 else 0, -24), P.g, M.Glass) end
			elseif t == 6 then for _, s in { -1, 1 } do add(H, "horn", V(0.5, 1.35, 0.32), C(s * 0.9, 0.78, -0.05, 12, if s > 0 then 180 else 0, -34), P.t, M.Metal) end
			elseif t == 7 then for i = 0, 4 do local a = (i - 2) * 0.55 add(H, "shard", V(0.22, 1.05 - math.abs(i - 2) * 0.2, 0.22), C(math.sin(a) * 0.62, 0.95, math.cos(a) * 0.4, -14, 0, -math.deg(a) * 0.5), P.g, NEON) end
			elseif t == 8 or t == 10 then
				for _, s in { -1, 1 } do for i = 0, 3 do add(H, "Gem_04", V(0.1, 1.25 - i * 0.2, 0.34), C(s * (0.84 + i * 0.05), 0.55 - i * 0.14, 0.12 + i * 0.14, -24 - i * 16, 0, -s * 16), if t == 10 then P.t else P.l, M.Metal) end end
				if t == 10 then add(H, "gem", V(0.34, 0.9, 0.34), C(0, 1.05, -0.4, 8), P.g, NEON) end
			elseif t == 9 then for _, s in { -1, 1 } do add(H, "horn", V(0.7, 1.8, 0.36), C(s * 1.0, 0.86, 0.06, -8, if s > 0 then 180 else 0, -30), P.d, M.Slate) end add(H, "part", V(1.02, 0.1, 0.06), C(0, 0.1, front - 0.03), P.g, NEON, { shadow = false }) end
		end
	elseif kind == "scale" then
		add(H, PAULDRON, V(1.62, 0.84, 1.68), C(0, 0.56, 0.02), P.m, P.mat)
		add(H, "part", V(1.5, 0.16, 1.54), C(0, 0.24, 0.02), P.t, M.Metal)
		add(H, "part", V(0.18, 0.62, 0.14), C(0, 0.0, -0.76), P.t, M.Metal)
		for _, s in { -1, 1 } do for i = 0, 1 do add(H, "drop", V(0.2, 0.82, 0.5), C(s * 0.72, -0.2, -0.38 + i * 0.46, 180), if i == 0 then P.l else P.m, P.mat) end end
		for i = -1, 1 do add(H, "drop", V(0.5, 0.95, 0.24), C(i * 0.44, -0.26, 0.72, 176), if i == 0 then P.l else P.m, P.mat) end
		if P.n == 1 then add(H, "spike", V(0.24, 0.6, 0.24), C(0, 1.0, 0), P.t, M.Metal)
		else for i = 0, 3 do add(H, "shard", V(0.14, 0.9 - i * 0.12, 0.4), C(0, 0.96 - i * 0.14, -0.4 + i * 0.34, -30 - i * 14), if P.tier >= 5 then P.g else P.t, if P.tier >= 7 then NEON elseif P.tier == 5 then M.Glass else M.Metal) end end
		if P.n == 3 then for _, s in { -1, 1 } do add(H, "horn", V(0.4, 1.0, 0.24), C(s * 0.86, 0.66, 0, 0, if s > 0 then 180 else 0, -36), P.t, M.Metal) end end
	elseif kind == "leather" then
		if t == 3 or t == 5 then
			-- волчья голова
			add(H, PAULDRON, V(1.7, 0.8, 1.74), C(0, 0.66, 0.08), P.m, M.Fabric)
			add(H, "block", V(1.56, 1.4, 0.8), C(0, -0.16, 0.5), P.m, M.Fabric)
			add(H, "drop", V(0.7, 0.9, 0.44), C(0, 0.76, -0.85, 76), P.t, M.Fabric)
			add(H, "ball", V(0.24, 0.2, 0.2), C(0, 0.74, -1.3), "1a1618")
			for _, s in { -1, 1 } do add(H, "spike", V(0.42, 0.62, 0.2), C(s * 0.52, 1.02, 0, 0, 0, -s * 12), P.d, M.Fabric) add(H, "part", V(0.16, 0.08, 0.06), C(s * 0.26, 0.94, -0.74), P.g, NEON, { shadow = false }) add(H, "block", V(0.24, 1.2, 0.9), C(s * 0.7, -0.2, 0.16), P.m, M.Fabric) end
			add(H, "Plant_Hedge_Bush_01", V(1.95, 0.6, 1.8), C(0, -0.62, 0.14), P.t, M.Fabric)
		else
			hood(add, P)
			if P.n >= 2 then add(H, "box", V(1.36, 0.56, 0.36), C(0, -0.36, -0.58), P.d, M.Leather) end
			if P.n >= 3 then add(H, "shard", V(0.22, 0.6, 0.12), C(0, 0.66, -0.78, -14), P.g, NEON) end
		end
	elseif kind == "shadow" then
		hood(add, P, true)
		add(H, "block", V(1.34, 1.1, 0.3), C(0, -0.12, -0.56), "0e0b14", M.SmoothPlastic)
		if P.n >= 2 then for _, s in { -1, 1 } do add(H, "part", V(0.34, 0.1, 0.06), C(s * 0.28, 0.12, -0.74, 0, 0, s * 14), P.g, NEON, { shadow = false }) end end
		if P.n >= 3 then for i = -1, 1 do add(H, "shard", V(0.16, 0.66, 0.14), C(i * 0.34, 0.86, -0.5, -10, 0, -i * 20), P.t, M.Metal) end end
	else -- обруч, диадема, корона
		local ring = if P.n == 1 then P.t else P.t
		for i = 0, 11 do local a = i / 12 * math.pi * 2 add(H, "part", V(0.38, if P.n == 3 then 0.3 else 0.17, 0.09), CF(math.sin(a) * 0.66, 0.42, math.cos(a) * 0.66) * CFrame.Angles(0, a, 0), ring, M.Metal, { shadow = false }) end
		add(H, "Jewel_03", V(0.24, 0.12, 0.28), C(0, 0.46, -0.72, 90), P.g, NEON)
		if P.n == 1 then
			add(H, "cyl", V(0.1, 2.3, 2.3), C(0, 0.58, 0, 0, 0, 90) * CFrame.Angles(0, rad(-5), 0), P.m, M.Fabric)
			add(H, "cyl", V(0.24, 1.42, 1.42), C(0, 0.68, 0, 0, 0, 90), P.t, M.Fabric)
			add(H, "Stalagmite_06", V(1.5, 1.9, 1.5), C(0, 1.42, 0.12, 9), P.m, M.Fabric)
		elseif P.n == 2 then for i = -2, 2 do local a = i * 0.42 add(H, if t == 5 or t == 7 then "shard" else "spike", V(0.16, 0.72 - math.abs(i) * 0.14, 0.14), CF(-math.sin(a) * 0.66, 0.74 - math.abs(i) * 0.05, -math.cos(a) * 0.66) * CFrame.Angles(rad(8), a, 0), if i % 2 == 0 then P.g else P.t, if t == 5 then M.Glass elseif t == 7 then NEON else M.Metal) end
		else
			for i = 0, 7 do local a = i / 8 * math.pi * 2 add(H, "spike", V(0.2, if i % 2 == 0 then 0.95 else 0.6, 0.12), CF(math.sin(a) * 0.68, 0.8, math.cos(a) * 0.68) * CFrame.Angles(0, a, 0) * CFrame.Angles(rad(8), 0, 0), P.t, M.Metal) end
			for i = 0, 2 do local a = (i - 1) * 0.9 + math.pi add(H, "shard", V(0.16, 0.5, 0.16), CF(math.sin(a) * 0.5, 1.4, math.cos(a) * 0.5), P.g, NEON, { shadow = false, name = "Float" }) end
		end
	end
	local gy = if kind == "cloth" then 0.48 elseif kind == "leather" or kind == "shadow" then 0.6 else 0.44
	gem(ctx, look, 1, H, C(0, gy, -0.82, -90), 0.34)
	gem(ctx, look, 2, H, C(-0.78, gy - 0.1, -0.1, 0, 0, 90), 0.26)
	gem(ctx, look, 3, H, C(0.78, gy - 0.1, -0.1, 0, 0, -90), 0.26)
end
-------------------------------- перчатки
function SLOT.gloves(ctx, look, kind, P)
	local add = ctx.add
	ctx.both("LowerArm", function(l, s)
		local hand = (if s < 0 then "Left" else "Right") .. "Hand"
		if kind == "plate" or kind == "templar" then
			add(l, "block", V(1.2, 0.9, 1.2), C(0, -0.08, 0), P.m, P.mat)
			add(l, "Tree_Stump_01", V(1.62, 0.42, 1.62), C(0, 0.26, 0, 180), P.l, P.mat)
			add(l, "part", V(1.26, 0.1, 1.26), C(0, -0.4, 0), P.t, M.Metal)
			add(hand, "box", V(1.16, 0.46, 1.18), C(0, -0.02, 0), P.d, P.mat)
			if kind == "templar" then add(l, "part", V(0.06, 0.6, 0.14), C(s * 0.62, -0.05, 0), P.t, M.Metal) add(l, "part", V(0.06, 0.14, 0.42), C(s * 0.62, 0.05, 0), P.t, M.Metal)
			elseif P.n >= 2 then add(l, if P.tier == 5 or P.tier == 7 then "shard" else "spike", V(0.18, 0.8, 0.3), C(s * 0.66, 0.3, 0.1, -16, 0, -s * 12), if P.tier >= 5 then P.g else P.t, if P.tier == 5 then M.Glass elseif P.tier >= 6 then NEON else M.Metal) end
		elseif kind == "scale" then
			for i = 0, 2 do add(l, "box", V(1.24 - i * 0.05, 0.36, 1.24 - i * 0.05), C(0, 0.26 - i * 0.26, 0, 4), if i % 2 == 0 then P.m else P.l, P.mat) end
			add(hand, "box", V(1.1, 0.4, 1.12), C(0, 0, 0), P.d, M.Leather)
			if P.n >= 2 then add(l, "shard", V(0.14, 0.7, 0.4), C(s * 0.62, 0.1, 0, 0, 0, -s * 10), P.t, M.Metal) end
		elseif kind == "leather" or kind == "shadow" then
			add(l, "part", V(1.1, 0.85, 1.1), C(0, -0.08, 0), P.m, P.mat)
			for i = 0, 2 do add(l, "part", V(1.14, 0.1, 1.14), C(0, 0.2 - i * 0.26, 0, 0, 0, if i % 2 == 0 then 6 else -6), P.d, M.Leather) end
			if P.tier == 3 or P.tier == 5 then add(l, "Plant_Hedge_Bush_01", V(1.5, 0.42, 1.5), C(0, 0.3, 0), P.t, M.Fabric) else add(l, "part", V(1.2, 0.16, 1.2), C(0, 0.32, 0), P.t, P.mat) end
			add(hand, "part", V(1.07, 0.38, 1.07), C(0, 0, 0), P.d, M.Leather)
			if kind == "shadow" and P.n >= 2 then add(l, "Gem_04", V(0.08, 1.1, 0.3), C(s * 0.62, -0.05, -0.1, 0, 0, s * 4), if P.n == 3 then P.g else P.t, if P.n == 3 then NEON else M.Metal) end
		else
			add(l, "block", V(1.3, 1.1, 1.3), C(0, 0, 0), P.m, M.Fabric)
			add(l, "Tree_Stump_01", V(1.95, 0.7, 1.95), C(0, -0.28, 0), P.m, M.Fabric)
			add(l, "part", V(1.42, 0.12, 1.42), C(0, -0.56, 0), P.t, M.Fabric)
			add(hand, "part", V(1.05, 0.32, 1.05), C(0, 0, 0), P.d, M.Fabric)
			if P.n >= 2 then add(l, "part", V(1.2, 0.14, 1.2), C(0, 0.2, 0), P.t, M.Metal) end
			if P.n >= 3 then for i = 0, 2 do local a = i / 3 * math.pi * 2 add(l, "shard", V(0.12, 0.42, 0.12), CF(math.sin(a) * 0.86, -0.1, math.cos(a) * 0.86), P.g, NEON, { shadow = false, name = "Float" }) end end
		end
		gem(ctx, look, 1, l, C(s * 0.64, -0.12, 0, 0, 0, -s * 90), 0.32)
		if s > 0 then gem(ctx, look, 2, l, C(0, -0.1, -0.64, -90), 0.26) else gem(ctx, look, 3, l, C(0, -0.1, -0.64, -90), 0.26) end
	end)
end
-------------------------------- сапоги
function SLOT.boots(ctx, look, kind, P)
	local add = ctx.add
	ctx.both("LowerLeg", function(l, s)
		local foot = (if s < 0 then "Left" else "Right") .. "Foot"
		if kind == "plate" or kind == "templar" then
			add(l, "block", V(1.18, 1.06, 1.22), C(0, -0.1, 0), P.m, P.mat)
			add(l, "ball", V(0.94, 0.66, 0.56), C(0, 0.42, -0.42), P.l, P.mat)
			add(l, "part", V(0.18, 0.86, 0.12), C(0, -0.16, -0.62), P.t, M.Metal)
			add(foot, "box", V(1.18, 0.5, 1.44), C(0, 0.08, -0.14), P.d, P.mat)
			add(foot, "part", V(1.1, 0.14, 0.4), C(0, 0.24, -0.62), P.t, M.Metal)
			if P.n >= 2 and kind == "plate" then add(l, if P.tier == 5 or P.tier == 7 then "shard" else "spike", V(0.2, 0.6, 0.24), C(0, 0.72, -0.56, -14), if P.tier >= 5 then P.g else P.t, if P.tier == 5 then M.Glass elseif P.tier >= 6 then NEON else M.Metal) end
			if P.n >= 3 then for i = 0, 1 do add(l, "Gem_04", V(0.08, 0.8 - i * 0.2, 0.3), C(s * (0.64 + i * 0.06), 0.24 - i * 0.12, 0.3 + i * 0.14, -34 - i * 18, 0, -s * 10), P.t, M.Metal) end end
		elseif kind == "scale" then
			for i = 0, 2 do add(l, "box", V(1.22 - i * 0.03, 0.42, 1.24 - i * 0.03), C(0, 0.24 - i * 0.3, 0, 4), if i % 2 == 0 then P.m else P.l, P.mat) end
			add(l, "drop", V(0.7, 0.8, 0.4), C(0, 0.42, -0.5, 176), P.t, M.Metal)
			add(foot, "box", V(1.14, 0.46, 1.4), C(0, 0.06, -0.12), P.d, M.Leather)
		elseif kind == "leather" or kind == "shadow" then
			add(l, "part", V(1.1, 1.0, 1.1), C(0, -0.14, 0), P.m, P.mat)
			for i = 0, 2 do add(l, "part", V(1.14, 0.09, 1.14), C(0, 0.12 - i * 0.26, 0, 0, 0, if i % 2 == 0 then 5 else -5), P.d, M.Leather) end
			if P.tier == 3 or P.tier == 5 then add(l, "Plant_Hedge_Bush_01", V(1.5, 0.44, 1.5), C(0, 0.36, 0), P.t, M.Fabric) else add(l, "box", V(1.26, 0.28, 1.26), C(0, 0.34, 0), P.t, P.mat) end
			add(foot, "box", V(1.12, 0.42, 1.32), C(0, 0.04, -0.12), P.d, M.Leather)
			if P.n >= 2 then add(l, "part", V(0.1, 0.62, 0.3), C(s * 0.6, 0, 0), P.t, M.Metal) end
		else
			add(l, "part", V(1.06, 0.5, 1.06), C(0, -0.4, 0), P.d, M.Fabric)
			add(foot, "box", V(1.1, 0.42, 1.3), C(0, 0.04, -0.1), P.m, M.Fabric)
			add(foot, "cone", V(0.5, 0.6, 0.4), C(0, 0.18, -0.84, -62), P.t, M.Fabric)
			if P.n >= 2 then add(foot, "part", V(1.14, 0.1, 1.34), C(0, 0.2, -0.1), P.t, M.Metal) end
		end
		gem(ctx, look, 1, l, C(0, 0.44, -0.72, -90), 0.32)
		if s > 0 then gem(ctx, look, 2, l, C(s * 0.62, 0, 0, 0, 0, -90), 0.26) else gem(ctx, look, 3, l, C(s * 0.62, 0, 0, 0, 0, 90), 0.26) end
	end)
end
-------------------------------- пояс
local BELT = { { "7a5230", "c8a04a", "Leather" }, { "8a8e98", "d8dce4", "Metal" }, { "c8a870", "e8d8b0", "Fabric" }, { "4a3a34", "d8dce4", "Leather" }, { "6a5a3a", "5ad08a", "Leather" }, { "5a4a40", "a8acb8", "Leather" }, { "6a7a9a", "ffd27a", "Metal" }, { "241a3a", "9a5aff", "Leather" } }
function SLOT.belt(ctx, look, kind, P, paint)
	local add = ctx.add
	local L = "LowerTorso"
	local i = Data.bases[look.b].tier
	local b = BELT[i] or BELT[1]
	local c, t, mat = hex(b[1]), hex(b[2]), M[b[3]]
	if paint then c, t = mix(c, paint, 0.6), shade(paint, 0.3) end
	local h = if i >= 6 then 0.46 else 0.34
	add(L, "part", V(2.2, h, 1.24), C(0, 0.06, 0), c, mat)
	add(L, "block", V(0.58, h + 0.2, 0.18), C(0, 0.06, -0.66), t, if i == 3 then M.Fabric else M.Metal)
	if i == 2 then for x = -3, 3 do add(L, "cyl", V(0.1, 0.26, 0.26), C(x * 0.32, -0.12 - (3 - math.abs(x)) * 0.05, -0.66, 0, 90, 0), t, M.Metal) end
	elseif i == 3 then for q = 0, 1 do add(L, "part", V(0.2, 1.1, 0.12), C(0.12 + q * 0.2, -0.55, -0.68, 4, 0, q * 10 - 4), c, M.Fabric) end
	elseif i == 4 or i == 6 then for x = -4, 4 do if x ~= 0 then add(L, "ball", V(0.14, 0.14, 0.1), C(x * 0.23, 0.06, -0.64), t, M.Metal) end end
	elseif i == 5 then for q, col in { "ff5a5a", "5a9aff", "6ae08a" } do local x = if q == 1 then -0.72 elseif q == 2 then 0.62 else 0.92 add(L, "ball", V(0.3, 0.32, 0.28), C(x, -0.24, -0.66), col, M.Glass) add(L, "cyl", V(0.18, 0.12, 0.12), C(x, 0, -0.66, 0, 0, 90), "c8b088", M.Wood) end
	elseif i == 7 then for _, s in { -1, 1 } do add(L, "block", V(0.5, 0.66, 0.16), C(s * 0.62, -0.14, -0.66, 6), c, M.Metal) add(L, "block", V(0.16, 0.66, 0.6), C(s * 1.1, -0.14, 0), c, M.Metal) end
	elseif i == 8 then add(L, "part", V(2.24, 0.07, 1.28), C(0, 0.06, 0), t, NEON) end
	if look.g and look.g["1"] then gem(ctx, look, 1, L, C(0, 0.06, -0.8, -90), 0.34) end
	gem(ctx, look, 2, L, C(-0.55, 0.06, -0.72, -90), 0.24)
end
-------------------------------- плащ: три звена, их качает клиент (Cape1 → Cape2 → Cape3)
local CLOAK = { { "5a6a4a", "8a6a42" }, { "b8b0a0", "e8e4dc" }, { "8a2a1a", "ff8a3a" }, { "2a4a8a", "ffe46a" }, { "2a2436", "6a5a88" }, { "1e2a5a", "ffe9a0" }, { "150e26", "9a5aff" } }
function SLOT.cloak(ctx, look, kind, P, paint, glow)
	local add = ctx.add
	local T = "UpperTorso"
	local i = Data.bases[look.b].tier
	local b = CLOAK[i] or CLOAK[1]
	local c, t = hex(b[1]), hex(b[2])
	if paint then c, t = mix(c, paint, 0.6), shade(paint, 0.35) end
	local lit = i >= 6 or glow ~= nil
	add(T, "box", V(2.2, 0.36, 1.3), C(0, 0.8, 0.06), c, M.Fabric)
	if i == 2 then add(T, "Plant_Hedge_Bush_01", V(2.7, 0.62, 1.75), C(0, 0.84, 0.05), t, M.Fabric) end
	for _, s in { -1, 1 } do add(T, "cyl", V(0.14, 0.32, 0.32), C(s * 0.62, 0.62, -0.62, 0, 90, 0), t, M.Metal) end
	local w, y = { 2.1, 2.36, 2.62 }, { 0, -1.12, -2.24 }
	for n = 1, 3 do
		add(T, "part", V(w[n], 1.24, 0.1), C(0, 0.28 + y[n], 0.7 + (n - 1) * 0.12, -6), if n == 2 then shade(c, -0.05) else c, M.Fabric, { name = "Cape" .. n })
		for _, s in { -1, 1 } do add(T, "part", V(0.1, 1.24, 0.13), C(s * (w[n] / 2 - 0.05), 0.28 + y[n], 0.7 + (n - 1) * 0.12, -6), t, if lit then NEON else M.Fabric, { name = "CapeTrim" .. n, shadow = false }) end
	end
	add(T, "part", V(w[3], 0.14, 0.14), C(0, -2.5, 0.97, -6), t, if lit then NEON else M.Fabric, { name = "CapeTrim3", shadow = false })
	if i == 6 then
		local r = { { 0.4, 0.4 }, { -0.5, 0.1 }, { 0.2, -0.6 }, { -0.3, -0.9 }, { 0.8, -1.2 }, { -0.8, -1.6 }, { 0.1, -1.9 }, { 0.6, -2.2 } }
		for _, q in r do add(T, "Jewel_02", V(0.14, 0.14, 0.06), C(q[1], q[2], 0.8 + math.max(0, -q[2]) * 0.1, -6), t, NEON, { name = "CapeTrim" .. (if q[2] > -0.35 then 1 elseif q[2] > -1.45 then 2 else 3), shadow = false }) end
	end
	gem(ctx, look, 1, T, C(-0.62, 0.62, -0.74, -90), 0.3)
	gem(ctx, look, 2, T, C(0.62, 0.62, -0.74, -90), 0.3)
end
-------------------------------- мелочи
local AMULET = { "e8dcc0", "ff7a6a", "4ad08a", "3a6aff", "ffcf4a", "3a3448", "ffe06a", "ff4a6a", "a05aff" }
function SLOT.amulet(ctx, look, kind, P, paint, glow)
	local add = ctx.add
	local T = "UpperTorso"
	local i = Data.bases[look.b].tier
	local c = hex(paint or AMULET[i] or "ffcf4a")
	for _, s in { -1, 1 } do add(T, "part", V(0.07, 0.62, 0.07), C(s * 0.24, 0.62, -0.8, 0, 0, s * 42), "d8b060", M.Metal, { shadow = false }) end
	add(T, "cyl", V(0.1, 0.36, 0.36), C(0, 0.34, -0.84, 0, 90, 0), "d8b060", M.Metal, { shadow = false })
	add(T, if i == 1 then "tusk" elseif i == 8 then "Jewel_05" else "Jewel_03", if i == 1 then V(0.14, 0.42, 0.14) else V(0.26, 0.12, 0.3), if i == 1 then C(0, 0.24, -0.88, 180) else C(0, 0.34, -0.9, 90), c, if i >= 7 or glow then NEON else M.Glass, { shadow = false })
	gem(ctx, look, 1, T, C(0, 0.16, -0.9, -90), 0.24)
end
local RING = { "a8acb8", "ff3b3b", "3f8cff", "ffd23f", "ff8a6a", "bfe6ff", "ffb8e6", "ffcf4a", "d0d8e8", "9a5aff", "ffe0f4" }
Armor.RING, Armor.AMULET = RING, AMULET
local function ring(limb)
	return function(ctx, look, kind, P, paint, glow)
		local add = ctx.add
		local s = if limb == "LeftHand" then -1 else 1
		local c = hex(paint or RING[Data.bases[look.b].tier] or "ffcf4a")
		add(limb, "part", V(0.34, 0.12, 1.24), C(s * 0.2, -0.04, 0), "d8b060", M.Metal, { shadow = false })
		add(limb, "Jewel_02", V(0.24, 0.16, 0.24), C(s * 0.2, -0.04, -0.66, 90), c, NEON, { shadow = false })
		gem(ctx, look, 1, limb, C(s * 0.2, -0.04, -0.72, -90), 0.26)
	end
end
SLOT.ring1, SLOT.ring2 = ring("LeftHand"), ring("RightHand")
--- Реликвия парит за плечом (клиент качает деталь Relic).
function Armor.relic(m, i: number, cf: CFrame, s: number, paint, glow)
	local c = hex(paint or ({ "b07aff", "8ad0a0", "ffe0a0", "ffb05a", "8ad8ff", "c88a4a", "6a5aa8", "ffd86a" })[i] or "b07aff")
	local out = {}
	local function mesh(name, size, at, col, mat) table.insert(out, Kit.mesh(m, name, cf * CF(at.Position * s) * at.Rotation, { size = size * s, color = col, mat = mat or M.Metal, shadow = false })) end
	local function part(size, at, col, mat, shape) table.insert(out, Kit.part(m, size * s, cf * CF(at.Position * s) * at.Rotation, col, mat or M.Metal, { shape = shape, shadow = false })) end
	if i == 1 then mesh("Gem_01", V(0.34, 0.9, 0.34), CF(), c, NEON) for q = 0, 2 do mesh("Gem_03", V(0.14, 0.4, 0.14), CFrame.Angles(0, q * 2.1, 0) * C(0.34, -0.1, 0, 0, 0, 20), shade(c, 0.3), NEON) end
	elseif i == 2 then mesh("Rock_Rectangle_04", V(0.44, 0.8, 0.4), CF(), "7a7f88", M.Slate) for q = -1, 1, 2 do part(V(0.1, 0.08, 0.06), CF(q * 0.1, 0.16, -0.2), c, NEON) end part(V(0.26, 0.06, 0.06), CF(0, -0.08, -0.2), c, NEON)
	elseif i == 3 then for q = -1, 1, 2 do part(V(0.08, 0.56, 0.56), C(0, q * 0.42, 0, 0, 0, 90), "d8b060", nil, "Cylinder") mesh("Rock_Spike_05", V(0.4, 0.44, 0.4), C(0, q * 0.2, 0, if q > 0 then 180 else 0), c, M.Glass) for r = 0, 2 do local a = r * 2.1 part(V(0.05, 0.42, 0.05), CF(math.cos(a) * 0.22, q * 0.2, math.sin(a) * 0.22), "d8b060") end end
	elseif i == 4 then mesh("Tree_Stump_01", V(0.56, 0.4, 0.56), C(0, 0.2, 0, 180), "ffcf6a") part(V(0.4, 0.1, 0.1), C(0, -0.08, 0, 0, 0, 90), "ffcf6a", nil, "Cylinder") part(V(0.07, 0.4, 0.4), C(0, -0.28, 0, 0, 0, 90), "ffcf6a", nil, "Cylinder") part(V(0.06, 0.4, 0.4), C(0, 0.36, 0, 0, 0, 90), c, NEON, "Cylinder")
	elseif i == 5 then part(V(0.14, 0.72, 0.72), C(0, 0, 0, 0, 90, 0), "c8963a", nil, "Cylinder") part(V(0.17, 0.56, 0.56), C(0, 0, 0, 0, 90, 0), "f0e8d0", M.SmoothPlastic, "Cylinder") mesh("Gem_04", V(0.1, 0.5, 0.06), C(0, 0, -0.1, 0, 0, 32), c, NEON)
	elseif i == 6 then mesh("Rock_Pillar_010", V(0.4, 0.95, 0.4), CF(), c, M.Wood) for q = 0, 1 do part(V(0.3, 0.06, 0.05), CF(0, 0.22 - q * 0.34, -0.2), "ffe0a0", NEON) for r = -1, 1, 2 do part(V(0.08, 0.08, 0.05), CF(r * 0.09, 0.34 - q * 0.34, -0.2), "ffe0a0", NEON) end end
	elseif i == 7 then mesh("Rock_Flat_02", V(0.7, 0.12, 0.9), C(0, 0, 0, 90), "d8d0f0") mesh("Rock_Flat_02", V(0.54, 0.14, 0.72), C(0, 0, -0.02, 90), "0c0814", M.Glass) mesh("Jewel_03", V(0.16, 0.1, 0.16), C(0, 0.46, -0.05, 90), c, NEON)
	else for q = 0, 5 do local a = (q - 2.5) * 0.5 mesh("Rock_Spike_03", V(0.16, 0.6, 0.12), CF(math.sin(a) * 0.42, 0.14, -math.cos(a) * 0.42 + 0.3) * CFrame.Angles(0, -a, 0), "ffcf4a") part(V(0.24, 0.16, 0.08), CF(math.sin(a) * 0.42, -0.14, -math.cos(a) * 0.42 + 0.3) * CFrame.Angles(0, -a, 0), "ffcf4a") end mesh("Jewel_03", V(0.2, 0.12, 0.24), C(0, -0.12, -0.18, 90), c, NEON) end
	return out
end
function SLOT.relic(ctx, look, kind, P, paint, glow)
	local L = ctx.limbs.UpperTorso
	if not L then return end
	local at = CF(V(1.35, 1.55, 0.95) * L.k)
	for _, p in Armor.relic(ctx.model, Data.bases[look.b].tier, L.cf * at, 0.85, paint, glow) do
		p.Name = "Relic"
		table.insert(ctx.list, { p, "UpperTorso", L.cf:ToObjectSpace(p.CFrame) })
	end
end

---------------------------------------------------------------- надеть
local ORDER = { "chest", "belt", "helm", "gloves", "boots", "cloak", "amulet", "ring1", "ring2", "relic" }
Armor.ORDER = ORDER
local function buildInto(m, limbs, looks, o)
	local add, both, list = maker(m, limbs)
	local ctx = { model = m, limbs = limbs, add = add, both = both, list = list }
	for _, slot in ORDER do
		local look = looks[slot]
		local b = look and Data.bases[look.b]
		if b then
			local _, lk, paint, glow = Weapons.resolve(look)
			local bb = Weapons.resolve(look)
			local P = if bb.cat == "armour" then palette(bb.kind, bb.tier, paint, glow) else nil
			ctx.cut, ctx.gem, ctx.gemLimb = 0, nil, nil
			local from = #list
			SLOT[slot](ctx, if bb == b then look else setmetatable({ b = bb.id }, { __index = look }), bb.kind, P, paint, glow)
			if o.fx then
				local up = look.up or 0
				local limb = if slot == "chest" or slot == "cloak" or slot == "amulet" or slot == "relic" then "UpperTorso" elseif slot == "helm" then "Head" elseif slot == "gloves" then "RightLowerArm" elseif slot == "boots" then "RightLowerLeg" else nil
				local strong = ctx.cut >= 6
				if limb and limbs[limb] and (up >= 10 or strong) then
					local L = limbs[limb]
					local e = Kit.part(m, L.size * 1.1, L.cf, "ffffff", nil, { tr = 1, shadow = false, name = "Fx" })
					table.insert(list, { e, limb, CF() })
					local col = if ctx.gem then Gems.color(ctx.gem) elseif P then P.g else hex(paint or "ffe0a0")
					if up >= 10 then Kit.emitter(e, { tex = "spark", color = shade(col, 0.35), size = { { 0, 0 }, { 0.3, 0.26 }, { 1, 0 } }, tr = { 0.1, 0.5 }, life = { 0.6, 1.2 }, rate = 3 + (up - 10) * 1.4, speed = { 0.2, 0.9 }, spread = 180, acc = { 0, 1, 0 }, name = "Sparks" }) end
					if strong then Gems.aura(e, ctx.gem, 0.25 + (ctx.cut - 6) * 0.12, 0.9) end
				end
			end
			for i = from + 1, #list do list[i][4] = slot end
		end
	end
	return list
end

--- Манекен: снаряжение без тела, стоит на земле. fx — с частицами.
function Armor.dummy(looks, o)
	local m = Instance.new("Model")
	local limbs = {}
	for n, b in BODY do limbs[n] = { k = V(1, 1, 1), cf = b[2], size = b[1] } end
	local list = buildInto(m, limbs, looks, o or {})
	return m, list
end

--- Размер головы: у старых голов Part 2×1×1 с мешем.
local function limbSize(p): Vector3
	if p.Name == "Head" and not p:IsA("MeshPart") then return V(1.25, 1.2, 1.25) * p.Size.Y end
	return p.Size
end
--- Надевает снаряжение на персонажа. Возвращает модель Gear (Destroy снимает всё).
function Armor.wear(char, looks, o)
	local old = char:FindFirstChild("Gear")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "Gear"
	local limbs = {}
	for n, b in BODY do
		local p = char:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local s = limbSize(p)
			limbs[n] = { k = s / b[1], cf = p.CFrame, size = s, part = p }
		end
	end
	local list = buildInto(m, limbs, looks, o or {})
	for _, e in list do
		local p, limb = e[1], limbs[e[2]].part
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = limb, p, e[3]
		w.Parent = p
		p.Anchored, p.Massless, p.CanCollide, p.CanTouch, p.CanQuery = false, true, false, false, false
	end
	m.Parent = char
	return m, list
end
return Armor
