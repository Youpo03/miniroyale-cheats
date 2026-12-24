--!nonstrict
--[[ Вид оружия и предметов левой руки. Weapons.build(look, o) -> Model.
look = { b = основа, r = редкость, u = уникальный, st = "комплект/номер", up = заточка, tm = облик, g = { ["1"] = "ruby:3" } }
Начало координат — ладонь, ось Y — вдоль клинка от руки, лезвие смотрит в -Z. Щит смотрит в -Z, колчан открыт вверх.
o.fx = true — добавить частицы и свет (в иконках они не видны). PrimaryPart — невидимая рукоять Handle c точками A0, A1 для следа взмаха. ]]
local Kit = require(script.Parent.Kit)
local Gems = require(script.Parent.Gems)
local Data = require(script.Parent.Parent.Data)
local M = Enum.Material
local V, CF = Vector3.new, CFrame.new
local rad = math.rad
local NEON = M.Neon
local function C(x, y, z, rx, ry, rz) return CF(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0)) end
local Weapons = {}

-- Ступени материала: оттенок текстуры, металл, дерево/рукоять, цвет силы
local TIER = {
	{ tint = V(0.95, 0.62, 0.45), metal = "7a5a48", wood = "6a4a34", c = "b08060" },
	{ tint = V(0.92, 0.95, 1.02), metal = "8a8e98", wood = "7a5638", c = "c8ccd8" },
	{ tint = V(1.22, 1.26, 1.38), metal = "c0c6d2", wood = "4a5038", c = "e0e8f8" },
	{ tint = V(1.6, 1.12, 0.58), metal = "d8a048", wood = "a87038", c = "ffb84a", deco = "amber" },
	{ tint = V(0.8, 1.25, 1.75), metal = "a8d8f0", wood = "9ab8c8", c = "8fe0ff", deco = "ice" },
	{ tint = V(0.7, 0.48, 0.42), metal = "4a3a38", wood = "2c2424", c = "ff6a2a", deco = "ember" },
	{ tint = V(1.05, 0.82, 1.75), metal = "9a7ad0", wood = "5a4488", c = "b07aff", deco = "shard" },
	{ tint = V(1.45, 1.5, 1.8), metal = "e0e8ff", wood = "4a5a88", c = "ffe9a0", deco = "star" },
	{ tint = V(0.6, 0.44, 1.05), metal = "3a2c5a", wood = "221a34", c = "8a4aff", deco = "void" },
	{ tint = V(1.9, 1.55, 0.9), metal = "ffdc8a", wood = "f0e4c8", c = "ffd86a", deco = "prime" },
}
Weapons.TIER = TIER

-- g — доля длины, где держит рука; z — сдвиг древка от центра модели; gem — места камней { доля длины, сдвиг по Z, полутолщина } в долях размера; b — отрезок клинка; yaw — доворот модели
local MESH = {
	BrokenSword_01 = { g = 0.16, z = 0.00, gem = { { 0.33, -0.00, 0.50 }, { 0.05, 0.00, 0.19 }, { 0.55, -0.00, 0.21 }, { 0.75, 0.00, 0.22 } }, b = { 0.35, 1 } },
	Straightsword_01 = { g = 0.15, z = 0.27, gem = { { 0.3, -0.05, 0.40 }, { 0.42, 0.12, 0.23 }, { 0.56, 0.15, 0.23 }, { 0.7, 0.20, 0.23 } }, b = { 0.33, 1 } },
	Cutlass_01 = { g = 0.12, z = 0.06, gem = { { 0.23, 0.04, 0.34 }, { 0.38, 0.10, 0.05 }, { 0.52, 0.02, 0.04 }, { 0.66, -0.13, 0.04 } }, b = { 0.26, 1 } },
	Ornate_Sword_01 = { g = 0.16, z = -0.00, gem = { { 0.29, -0.00, 0.49 }, { 0.05, -0.00, 0.27 }, { 0.46, -0.00, 0.27 }, { 0.62, -0.00, 0.14 } }, b = { 0.34, 1 } },
	Ornate_Sword_02 = { g = 0.12, z = 0.00, gem = { { 0.235, -0.00, 0.43 }, { 0.03, 0.00, 0.38 }, { 0.42, 0.00, 0.20 }, { 0.6, 0.00, 0.19 } }, b = { 0.28, 1 } },
	Crystal_Ornate_Straightsword_01 = { g = 0.13, z = -0.00, gem = { { 0.3, -0.00, 0.39 }, { 0.02, -0.00, 0.24 }, { 0.46, -0.00, 0.34 }, { 0.62, -0.01, 0.25 } }, b = { 0.36, 1 } },
	GreatSword_01 = { g = 0.12, z = 0.11, gem = { { 0.24, -0.00, 0.36 }, { 0.42, 0.02, 0.14 }, { 0.58, 0.06, 0.26 }, { 0.74, 0.06, 0.19 } }, b = { 0.28, 1 } },
	Greatsword_Curved_01 = { g = 0.18, z = -0.15, gem = { { 0.34, -0.16, 0.18 }, { 0.46, -0.18, 0.20 }, { 0.6, -0.18, 0.20 }, { 0.74, -0.19, 0.20 } }, b = { 0.34, 1 } },
	Greatsword_Round_01 = { g = 0.12, z = -0.00, gem = { { 0.885, 0.00, 0.33 }, { 0.24, -0.00, 0.47 }, { 0.42, -0.00, 0.35 }, { 0.6, -0.00, 0.35 } }, b = { 0.28, 1 } },
	Greatsword_Straight_01 = { g = 0.1, z = -0.00, gem = { { 0.155, 0.00, 0.50 }, { 0.02, -0.00, 0.47 }, { 0.36, 0.00, 0.26 }, { 0.54, 0.00, 0.26 } }, b = { 0.2, 1 }, yaw = 90 },
	Goblin_Machete_01 = { g = 0.13, z = 0.03, gem = { { 0.3, -0.00, 0.41 }, { 0.45, 0.01, 0.17 }, { 0.6, 0.01, 0.24 }, { 0.72, 0.01, 0.21 } }, b = { 0.3, 1 } },
	Goblin_Machete_Spikes_01 = { g = 0.16, z = -0.04, gem = { { 0.31, 0.06, 0.24 }, { 0.46, -0.02, 0.16 }, { 0.6, -0.01, 0.20 }, { 0.74, -0.02, 0.20 } }, b = { 0.34, 1 } },
	Goblin_Shiv_Bone_01 = { g = 0.24, z = 0.02, gem = { { 0.48, -0.03, 0.44 }, { 0.04, -0.01, 0.02 }, { 0.62, 0.00, 0.41 }, { 0.74, -0.14, 0.42 } }, b = { 0.45, 1 } },
	Goblin_Shiv_Stone_01 = { g = 0.24, z = 0.05, gem = { { 0.58, 0.02, 0.41 }, { 0.04, 0.05, 0.06 }, { 0.72, 0.02, 0.42 }, { 0.84, 0.01, 0.26 } }, b = { 0.6, 1 } },
	HandAxe_01 = { g = 0.18, z = 0.34, gem = { { 0.8, 0.04, 0.10 }, { 0.5, 0.34, 0.33 }, { 0.36, 0.34, 0.42 }, { 0.02, 0.35, 0.22 } }, b = { 0.6, 1 } },
	Axe_01 = { g = 0.18, z = -0.00, gem = { { 0.83, -0.00, 0.48 }, { 0.5, -0.00, 0.29 }, { 0.3, -0.00, 0.29 }, { 0.02, -0.00, 0.50 } }, b = { 0.62, 1 } },
	Axe_Nature_01 = { g = 0.2, z = -0.06, gem = { { 0.8, -0.00, 0.22 }, { 0.6, 0.05, 0.05 }, { 0.45, -0.02, 0.10 }, { 0.32, -0.01, 0.16 } }, b = { 0.62, 1 } },
	Axe_Rune_01 = { g = 0.2, z = 0.19, gem = { { 0.88, 0.02, 0.15 }, { 0.62, 0.11, 0.17 }, { 0.45, 0.18, 0.37 }, { 0.06, 0.05, 0.41 } }, b = { 0.62, 1 } },
	Crystal_Axe_01 = { g = 0.2, z = 0.00, gem = { { 0.86, 0.01, 0.46 }, { 0.6, 0.00, 0.19 }, { 0.42, -0.00, 0.20 }, { 0.04, 0.00, 0.15 } }, b = { 0.55, 1 } },
	Goblin_Axe_01 = { g = 0.18, z = 0.22, gem = { { 0.84, 0.03, 0.42 }, { 0.55, 0.18, 0.32 }, { 0.4, 0.21, 0.22 }, { 0.04, 0.21, 0.28 } }, b = { 0.6, 1 } },
	Goblin_Axe_Spikes_01 = { g = 0.18, z = 0.27, gem = { { 0.84, 0.10, 0.13 }, { 0.62, 0.16, 0.09 }, { 0.45, 0.26, 0.18 }, { 0.04, 0.28, 0.37 } }, b = { 0.55, 1 } },
	Goblin_Bone_Axe_01 = { g = 0.14, z = 0.13, gem = { { 0.84, -0.06, 0.17 }, { 0.66, 0.14, 0.17 }, { 0.5, 0.11, 0.14 }, { 0.04, 0.13, 0.32 } }, b = { 0.45, 1 } },
	Ornate_Axe_01 = { g = 0.16, z = 0.37, gem = { { 0.76, 0.08, 0.21 }, { 0.5, 0.27, 0.23 }, { 0.3, 0.37, 0.27 }, { 0.02, 0.37, 0.16 } }, b = { 0.45, 1 } },
	Ornate_Axe_02 = { g = 0.16, z = -0.00, gem = { { 0.78, -0.00, 0.50 }, { 0.5, -0.00, 0.31 }, { 0.3, -0.00, 0.32 }, { 0.02, 0.00, 0.18 } }, b = { 0.5, 1 } },
	Ornate_GreatAxe_01 = { g = 0.16, z = -0.05, gem = { { 0.75, -0.15, 0.21 }, { 0.56, -0.05, 0.43 }, { 0.4, -0.05, 0.31 }, { 0.04, -0.01, 0.09 } }, b = { 0.58, 1 } },
	Goblin_Axe_Large_01 = { g = 0.22, z = 0.01, gem = { { 0.83, -0.04, 0.12 }, { 0.6, 0.01, 0.12 }, { 0.45, 0.04, 0.09 }, { 0.1, 0.01, 0.09 } }, b = { 0.66, 1 } },
	Goblin_Halberd_01 = { g = 0.3, z = -0.28, gem = { { 0.74, -0.22, 0.12 }, { 0.55, -0.33, 0.47 }, { 0.4, -0.26, 0.24 }, { 0.84, -0.27, 0.12 } }, b = { 0.72, 1 } },
	Crystal_Axe_Large_01 = { g = 0.24, z = 0.36, gem = { { 0.92, 0.08, 0.15 }, { 0.7, 0.35, 0.23 }, { 0.5, 0.36, 0.26 }, { 0.03, 0.36, 0.20 } }, b = { 0.72, 1 } },
	Crysta_Halberdl_01 = { g = 0.2, z = 0.15, gem = { { 0.05, 0.15, 0.36 }, { 0.46, 0.15, 0.39 }, { 0.6, 0.15, 0.17 }, { 0.36, 0.16, 0.31 } }, b = { 0.58, 1 } },
	Halberd_06 = { g = 0.28, z = -0.07, gem = { { 0.83, -0.04, 0.38 }, { 0.62, -0.07, 0.27 }, { 0.5, -0.07, 0.28 }, { 0.04, -0.06, 0.24 } }, b = { 0.66, 1 } },
	Goblin_Club_01 = { g = 0.12, z = 0.09, gem = { { 0.82, -0.02, 0.40 }, { 0.68, -0.05, 0.42 }, { 0.54, -0.02, 0.41 }, { 0.04, 0.05, 0.31 } }, b = { 0.5, 1 } },
	Goblin_Mace_01 = { g = 0.15, z = 0.10, gem = { { 0.86, 0.01, 0.49 }, { 0.6, 0.10, 0.19 }, { 0.4, 0.10, 0.16 }, { 0.04, 0.08, 0.19 } }, b = { 0.7, 1 } },
	Goblin_Gem_Hammer_01 = { g = 0.2, z = 0.04, gem = { { 0.84, 0.02, 0.44 }, { 0.6, 0.02, 0.17 }, { 0.45, 0.04, 0.12 }, { 0.1, 0.04, 0.25 } }, b = { 0.7, 1 } },
	Hammer_Small_01 = { g = 0.16, z = -0.02, gem = { { 0.91, -0.09, 0.18 }, { 0.7, -0.03, 0.17 }, { 0.45, -0.02, 0.14 }, { 0.04, -0.02, 0.05 } }, b = { 0.8, 1 } },
	Hammer_Small_02 = { g = 0.16, z = -0.00, gem = { { 0.89, -0.09, 0.26 }, { 0.7, -0.01, 0.17 }, { 0.45, -0.01, 0.18 }, { 0.04, -0.01, 0.05 } }, b = { 0.78, 1 } },
	Hammer_Mace_Sphere_01 = { g = 0.16, z = 0.06, gem = { { 0.88, -0.01, 0.50 }, { 0.7, 0.06, 0.11 }, { 0.45, 0.06, 0.10 }, { 0.04, 0.06, 0.07 } }, b = { 0.75, 1 } },
	Hammer_Mace_Spikes_01 = { g = 0.12, z = -0.00, gem = { { 0.745, -0.00, 0.26 }, { 0.5, -0.00, 0.07 }, { 0.35, 0.00, 0.03 }, { 0.03, -0.00, 0.03 } }, b = { 0.6, 1 } },
	Hammer_Mace_Stone_01 = { g = 0.16, z = -0.00, gem = { { 0.86, -0.01, 0.50 }, { 0.7, 0.00, 0.15 }, { 0.45, -0.00, 0.13 }, { 0.04, -0.02, 0.15 } }, b = { 0.72, 1 } },
	Mace_Blades_01 = { g = 0.14, z = 0.01, gem = { { 0.86, 0.00, 0.13 }, { 0.68, 0.01, 0.14 }, { 0.5, 0.01, 0.07 }, { 0.02, 0.01, 0.07 } }, b = { 0.7, 1 } },
	Hammer_Large_Wood_01 = { g = 0.2, z = 0.00, gem = { { 0.86, 0.00, 0.34 }, { 0.6, -0.00, 0.09 }, { 0.45, 0.00, 0.08 }, { 0.04, -0.01, 0.11 } }, b = { 0.7, 1 } },
	Hammer_Large_Stone_01 = { g = 0.2, z = 0.01, gem = { { 0.86, -0.00, 0.40 }, { 0.6, -0.00, 0.11 }, { 0.45, -0.00, 0.09 }, { 0.04, -0.01, 0.10 } }, b = { 0.72, 1 } },
	Hammer_Large_Metal_01 = { g = 0.2, z = 0.00, gem = { { 0.87, -0.00, 0.50 }, { 0.6, 0.00, 0.14 }, { 0.45, 0.00, 0.10 }, { 0.04, 0.01, 0.16 } }, b = { 0.74, 1 } },
	Hammer_Large_Metal_010 = { g = 0.2, z = 0.00, gem = { { 0.86, -0.00, 0.39 }, { 0.6, -0.00, 0.11 }, { 0.45, 0.00, 0.08 }, { 0.04, -0.01, 0.12 } }, b = { 0.72, 1 } },
	Spear_01 = { g = 0.38, z = -0.00, gem = { { 0.76, 0.00, 0.50 }, { 0.42, -0.00, 0.34 }, { 0.6, -0.00, 0.25 }, { 0.02, 0.00, 0.20 } }, b = { 0.72, 1 } },
	Spear_02 = { g = 0.36, z = -0.03, gem = { { 0.78, -0.00, 0.40 }, { 0.46, -0.00, 0.29 }, { 0.6, 0.02, 0.26 }, { 0.02, 0.00, 0.50 } }, b = { 0.76, 1 } },
	Goblin_Spear_01 = { g = 0.34, z = 0.16, gem = { { 0.78, 0.04, 0.19 }, { 0.6, 0.05, 0.20 }, { 0.46, 0.08, 0.18 }, { 0.2, 0.24, 0.26 } }, b = { 0.78, 1 } },
	Ornate_Spear_01 = { g = 0.38, z = 0.00, gem = { { 0.75, 0.00, 0.37 }, { 0.5, -0.00, 0.40 }, { 0.6, 0.00, 0.45 }, { 0.02, 0.00, 0.14 } }, b = { 0.72, 1 } },
	Ornate_Spikes_01 = { g = 0.2, z = 0.00, gem = { { 0.76, -0.15, 0.00 }, { 0.5, -0.00, 0.36 }, { 0.36, -0.00, 0.29 }, { 0.02, 0.00, 0.19 } }, b = { 0.6, 1 } },
	Ornate_Spikes_Long_01 = { g = 0.36, z = 0.00, gem = { { 0.875, -0.18, 0.20 }, { 0.7, 0.00, 0.30 }, { 0.5, 0.00, 0.30 }, { 0.02, 0.00, 0.24 } }, b = { 0.75, 1 } },
	Goblin_Staff_01 = { g = 0.34, z = 0.02, gem = { { 0.86, -0.07, 0.18 }, { 0.66, 0.06, 0.21 }, { 0.52, -0.01, 0.05 }, { 0.04, -0.04, 0.08 } }, b = { 0.68, 1 } },
	Staff_Gem_01 = { g = 0.34, z = -0.29, gem = { { 0.86, -0.05, 0.25 }, { 0.72, -0.04, 0.40 }, { 0.52, -0.24, 0.12 }, { 0.03, -0.27, 0.30 } }, b = { 0.72, 1 } },
	SM_Arrow_01 = { g = 0.5, gem = {}, b = { 0, 1 } },
}
Weapons.MESH = MESH

-- Что показывает каждая ступень: { модель или "~построить", длина }
local KIND = {
	sword = { { "BrokenSword_01", 3.1 }, { "Straightsword_01", 3.9 }, { "Cutlass_01", 3.9 }, { "Straightsword_01", 4.1 }, { "Ornate_Sword_01", 4.4 }, { "Crystal_Ornate_Straightsword_01", 4.3 }, { "Goblin_Machete_Spikes_01", 4.3 }, { "Ornate_Sword_02", 4.7 }, { "Ornate_Sword_01", 4.8 }, { "Ornate_Sword_02", 5 } },
	axe = { { "Goblin_Axe_01", 2.9 }, { "HandAxe_01", 3.1 }, { "Axe_01", 3.5 }, { "Ornate_Axe_01", 3.6 }, { "HandAxe_01", 3.7 }, { "Crystal_Axe_01", 3.8 }, { "Axe_Rune_01", 3.7 }, { "Ornate_GreatAxe_01", 3.9 }, { "Goblin_Axe_Spikes_01", 3.9 }, { "Ornate_Axe_02", 4.2 } },
	mace = { { "Goblin_Club_01", 3.1 }, { "Hammer_Mace_Sphere_01", 3.1 }, { "Hammer_Small_01", 3.5 }, { "Goblin_Mace_01", 3.4 }, { "Hammer_Mace_Spikes_01", 3.5 }, { "Hammer_Small_02", 3.6 }, { "Hammer_Mace_Stone_01", 3.6 }, { "Mace_Blades_01", 4 }, { "Hammer_Mace_Spikes_01", 3.9 }, { "Mace_Blades_01", 4.2 } },
	dagger = { { "Goblin_Shiv_Stone_01", 2.1 }, { "Straightsword_01", 2.3 }, { "Goblin_Shiv_Bone_01", 2.2 }, { "Cutlass_01", 2.4 }, { "BrokenSword_01", 2.4 }, { "Crystal_Ornate_Straightsword_01", 2.6 }, { "Goblin_Machete_Spikes_01", 2.5 }, { "Ornate_Sword_02", 2.6 }, { "Ornate_Sword_01", 2.7 }, { "Ornate_Sword_01", 2.9 } },
	wand = { { "~wand", 2.2 }, { "~wand", 2.3 }, { "~wand", 2.3 }, { "Ornate_Spikes_01", 2.7 }, { "~wand", 2.5 }, { "~wand", 2.5 }, { "~wand", 2.6 }, { "Ornate_Spikes_01", 2.9 }, { "~wand", 2.7 }, { "~wand", 2.9 } },
	greatsword = { { "Greatsword_Curved_01", 5.4 }, { "GreatSword_01", 5.5 }, { "Greatsword_Straight_01", 5.8 }, { "Greatsword_Round_01", 5.8 }, { "Ornate_Sword_02", 6 }, { "Crystal_Ornate_Straightsword_01", 6 }, { "Greatsword_Curved_01", 6.2 }, { "Ornate_Sword_01", 6.4 }, { "GreatSword_01", 6.4 }, { "Greatsword_Round_01", 6.6 } },
	greataxe = { { "Goblin_Axe_Large_01", 5.6 }, { "Axe_01", 5.2 }, { "Axe_Nature_01", 5.4 }, { "Halberd_06", 6 }, { "Axe_01", 5.9 }, { "Crystal_Axe_Large_01", 6.4 }, { "Goblin_Bone_Axe_01", 5.8 }, { "Ornate_Axe_02", 5.9 }, { "Goblin_Axe_Large_01", 6.2 }, { "Ornate_GreatAxe_01", 6 } },
	hammer = { { "Hammer_Large_Wood_01", 5.3 }, { "Hammer_Large_Metal_01", 5.3 }, { "Hammer_Large_Stone_01", 5.5 }, { "Hammer_Large_Metal_010", 5.6 }, { "Hammer_Large_Stone_01", 5.8 }, { "Goblin_Gem_Hammer_01", 5.7 }, { "Hammer_Large_Wood_01", 5.9 }, { "Hammer_Large_Metal_010", 6 }, { "Hammer_Large_Stone_01", 6.1 }, { "Hammer_Large_Metal_01", 6.2 } },
	spear = { { "Goblin_Spear_01", 6.4 }, { "Spear_02", 6.8 }, { "Spear_01", 7 }, { "Ornate_Spear_01", 7.2 }, { "Spear_01", 7.3 }, { "Crysta_Halberdl_01", 7.2 }, { "Goblin_Halberd_01", 7.4 }, { "Ornate_Spear_01", 7.6 }, { "Goblin_Halberd_01", 7.8 }, { "Ornate_Spear_01", 8 } },
	scythe = { { "~scythe", 6 }, { "~scythe", 6.1 }, { "~scythe", 6.2 }, { "~scythe", 6.4 }, { "~scythe", 6.5 }, { "~scythe", 6.6 }, { "~scythe", 6.7 }, { "~scythe", 6.8 }, { "~scythe", 7 }, { "~scythe", 7.2 } },
	staff = { { "~staff", 5.8 }, { "~staff", 6 }, { "Goblin_Staff_01", 6.2 }, { "Ornate_Spikes_Long_01", 6.6 }, { "~staff", 6.6 }, { "Staff_Gem_01", 6.4 }, { "~staff", 6.8 }, { "Ornate_Spikes_Long_01", 7.1 }, { "Staff_Gem_01", 7 }, { "~staff", 7.2 } },
	bow = { { "~bow", 4.4 }, { "~bow", 4.6 }, { "~bow", 4.7 }, { "~bow", 4.8 }, { "~bow", 5 }, { "~bow", 5.1 }, { "~bow", 5.2 }, { "~bow", 5.4 }, { "~bow", 5.5 }, { "~bow", 5.7 } },
	shield = { { "Shield_Plank_01", 2.7 }, { "Shield_Round_01", 2.4 }, { "Shield_Heater_01", 3 }, { "Shield_Chitin_01", 3 }, { "Shield_Heater_02", 3.5 }, { "Shield_Spike_01", 3.2 }, { "Shield_Skull_01", 3.2 }, { "Shield_Ornate_02", 5 }, { "Shield_Gravestone_01", 3.6 }, { "Shield_Ornate_01", 5.2 } },
	tome = {}, quiver = {},
}
for t = 1, 10 do
	KIND.tome[t] = { "~tome", 1.6 + t * 0.02 }
	KIND.quiver[t] = { "~quiver", 2.5 }
end

---------------------------------------------------------------- построенные из деталей
local B = {}
local function limb(m, a, b, w, color, mat, mesh)
	local size, cf = Kit.seg(a, b, w)
	return Kit.mesh(m, mesh or "Rock_Pillar_010", cf, { size = size * V(1, 1.06, 1), color = color, mat = mat })
end
function B.wand(m, t, T, len, c)
	local g = 0.45
	limb(m, V(0, -g, 0), V(0, len * 0.62, 0), 0.2, T.wood, M.Wood)
	Kit.part(m, V(0.16, 0.27, 0.27), C(0, 0.42, 0, 0, 0, 90), T.metal, M.Metal, { shape = "Cylinder" })
	Kit.mesh(m, "Rock_Round_03", CF(0, -g, 0), { size = V(0.3, 0.26, 0.3), color = T.metal, mat = M.Metal })
	local top = len * 0.62
	if t == 1 then
		limb(m, V(0, top - 0.1, 0), V(0.14, top + 0.45, 0.05), 0.15, T.wood, M.Wood)
		limb(m, V(0, top - 0.1, 0), V(-0.18, top + 0.3, -0.05), 0.12, T.wood, M.Wood)
		Kit.mesh(m, "GlowingOrb_05", CF(0, top + 0.28, 0), { size = V(0.24, 0.24, 0.24), color = c, mat = NEON })
		return { gem = { { 0, top + 0.28, 0 }, { 0, top * 0.72, 0.12 }, { 0, top * 0.5, 0.12 }, { 0, -g, 0 } }, b = { top * 0.4, len } }
	end
	Kit.part(m, V(0.14, 0.3, 0.3), C(0, top, 0, 0, 0, 90), T.metal, M.Metal, { shape = "Cylinder" })
	for i = 0, 2 do Kit.mesh(m, "Obelisk_01", C(0, top + 0.28, 0, 0, i * 120, 0) * C(0.2, 0, 0, 0, 180, -8), { size = V(0.2, 0.62, 0.1), color = T.metal, mat = M.Metal }) end
	local big = 0.34 + t * 0.012
	if t % 2 == 0 then Kit.mesh(m, "GlowingOrb_05", CF(0, top + 0.36, 0), { size = V(big, big, big), color = c, mat = NEON })
	else Kit.mesh(m, "Gem_01", CF(0, top + 0.46, 0), { size = V(big, big * 2, big), color = c, mat = NEON }) end
	return { gem = { { 0, top + 0.4, 0 }, { 0, top, 0.16 }, { 0, top * 0.55, 0.12 }, { 0, -g, 0 } }, b = { top * 0.4, len } }
end
function B.staff(m, t, T, len, c)
	local lo, hi = -len * 0.36, len * 0.5
	limb(m, V(0, lo, 0), V(0, 0, 0), 0.26, T.wood, M.Wood)
	limb(m, V(0, -0.05, 0), V(0, hi, 0), 0.24, T.wood, M.Wood)
	Kit.mesh(m, "Gem_01", CF(0, lo - 0.15, 0), { size = V(0.26, 0.6, 0.26), color = T.metal, mat = M.Metal })
	for _, y in { -0.55, 0.6, hi - 0.2 } do Kit.part(m, V(0.16, 0.34, 0.34), C(0, y, 0, 0, 0, 90), T.metal, M.Metal, { shape = "Cylinder" }) end
	if t == 1 then
		limb(m, V(0, hi - 0.1, 0), V(0, hi + 0.7, -0.35), 0.2, T.wood, M.Wood)
		limb(m, V(0, hi + 0.65, -0.33), V(0, hi + 0.95, 0.2), 0.16, T.wood, M.Wood)
		Kit.mesh(m, "GlowingOrb_05", CF(0, hi + 0.42, 0.02), { size = V(0.3, 0.3, 0.3), color = c, mat = NEON })
	elseif t == 2 then
		Kit.mesh(m, "GlowingOrb_05", CF(0, hi + 0.36, 0), { size = V(0.52, 0.52, 0.52), color = c, mat = M.Glass })
		for i = 0, 2 do Kit.mesh(m, "Obelisk_01", C(0, hi + 0.25, 0, 0, i * 120, 0) * C(0.3, 0, 0, 0, 180, -6), { size = V(0.26, 0.75, 0.14), color = T.metal, mat = M.Metal }) end
	elseif t == 5 or t == 7 then
		Kit.mesh(m, "Gem_01", CF(0, hi + 0.75, 0), { size = V(0.55, 1.5, 0.55), color = c, mat = if t == 5 then M.Glass else NEON })
		for i = 0, 4 do Kit.mesh(m, "Gem_03", C(0, hi + 0.2, 0, 0, i * 72, 0) * C(0.24, 0.12, 0, 0, 0, -32), { size = V(0.24, 0.85, 0.24), color = Kit.shade(c, if i % 2 == 0 then 0.25 else -0.15), mat = M.Glass }) end
	else
		-- первозданный: кольцо из лучей и камень
		Kit.mesh(m, "Gem_01", CF(0, hi + 0.85, 0), { size = V(0.6, 1.3, 0.6), color = c, mat = NEON })
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local p, q = V(0, hi + 0.85 + math.cos(a) * 0.85, math.sin(a) * 0.85), V(0, hi + 0.85 + math.cos(a + math.pi / 4) * 0.85, math.sin(a + math.pi / 4) * 0.85)
			local size, cf = Kit.seg(p, q, 0.14)
			Kit.part(m, size, cf, T.metal, M.Metal)
			Kit.mesh(m, "Rock_Spike_03", CF(0, hi + 0.85 + math.cos(a) * 1.12, math.sin(a) * 1.12) * CFrame.Angles(a, 0, 0), { size = V(0.14, 0.5, 0.18), color = T.metal, mat = M.Metal })
		end
	end
	return { gem = { { 0, hi + 0.42, -0.02 }, { 0, hi - 0.2, 0.19 }, { 0, 0.6, 0.19 }, { 0, lo + 0.1, 0 } }, b = { hi - 0.3, hi + 1.3 } }
end
function B.scythe(m, t, T, len, c)
	local lo, hi = -len * 0.34, len * 0.62
	limb(m, V(0, lo, 0), V(0, 0.4, 0.05), 0.24, T.wood, M.Wood)
	limb(m, V(0, 0.35, 0.05), V(0, hi, 0), 0.22, T.wood, M.Wood)
	limb(m, V(0, -0.85, 0), V(0, -0.8, 0.55), 0.16, T.wood, M.Wood) -- вторая рукоять
	Kit.mesh(m, "Rock_Rectangle_04", CF(0, hi - 0.12, 0), { size = V(0.36, 0.7, 0.42), color = T.metal, mat = M.Metal })
	-- лезвие: дуга из сужающихся пластин, внутренний край светлее
	local bl, w = len * 0.5, 0.86 + t * 0.03
	local edge = if t >= 4 then Kit.shade(c, 0.15) else Kit.shade(T.metal, 0.35)
	local n = 9
	local function at(f) return V(0, hi - 0.1 + math.sin(f * 2.2) * 0.34 - f * f * bl * 0.52, -0.1 - f * bl) end
	local function inner(f)
		local d = (at(f + 0.01) - at(f - 0.01)).Unit
		return at(f) + V(0, d.Z, -d.Y) * (w * (1 - f) ^ 0.72)
	end
	for i = 0, n - 1 do
		local f, g = i / n, (i + 1) / n
		local p, q, a, b = at(f), at(g), inner(f), inner(g)
		local mid = (p + q + a + b) / 4
		local up = ((q + b) - (p + a)).Unit
		local side = V(1, 0, 0):Cross(up).Unit
		Kit.part(m, V(0.12, ((q + b) - (p + a)).Magnitude / 2 + 0.12, math.max(0.1, ((p - a).Magnitude + (q - b).Magnitude) / 2)), CFrame.fromMatrix(mid, V(1, 0, 0), up, side), T.metal, M.Metal)
		local s1, c1 = Kit.seg(a, b, 0.2, 0.06)
		Kit.part(m, s1 + V(0, 0.05, 0), c1, edge, if t >= 6 then NEON else M.Metal, { shadow = false })
		local s2, c2 = Kit.seg(p, q, 0.16, 0.16)
		Kit.part(m, s2 + V(0, 0.04, 0), c2, Kit.shade(T.metal, -0.25), M.Metal)
	end
	if t >= 3 then Kit.mesh(m, "Rock_Spike_03", C(0, hi - 0.05, 0.42, 78, 0, 0), { size = V(0.2, 0.8, 0.3), color = T.metal, mat = M.Metal }) end
	if t >= 5 then Kit.mesh(m, "Bone_Skull_01", C(0, hi + 0.08, 0.02, 0, 90, 0), { size = V(0.75, 0.62, 0.62), color = if t >= 9 then "3a2c5a" else "d8d0bc" }) end
	Kit.mesh(m, "Gem_01", CF(0, lo - 0.1, 0), { size = V(0.24, 0.6, 0.24), color = T.metal, mat = M.Metal })
	return { gem = { { 0, hi - 0.12, 0 }, { 0, hi - 0.4, -0.6 }, { 0, hi - 0.55, -1.15 }, { 0, 0.4, 0.05 } }, b = { hi - 1, hi + 0.2 }, th = 0.09, edge = { V(0.1, w * 0.9, bl), CF(0, hi - 0.45, -bl * 0.5) * CFrame.Angles(rad(14), 0, 0) } }
end
--- Лук: Y — вверх по луку, тетива со стороны +Z.
function B.bow(m, t, T, len, c)
	local h = len / 2
	local pts = { { 0.32, 0.1 }, { 0.62, -0.16 }, { 0.86, -0.02 }, { 1, 0.36 } } -- доля высоты, вынос к стрелку
	if t >= 4 then pts = { { 0.26, -0.02 }, { 0.55, -0.42 }, { 0.8, -0.26 }, { 0.94, 0.18 }, { 1.02, 0.02 } } end
	if t >= 8 then pts = { { 0.2, -0.05 }, { 0.42, -0.5 }, { 0.7, -0.55 }, { 0.9, -0.05 }, { 1.0, 0.3 }, { 1.1, 0.08 } } end
	Kit.mesh(m, "Rock_Pillar_010", CF(0, 0, 0), { size = V(0.26, h * 0.62, 0.32), color = Kit.shade(T.wood, -0.2), mat = M.Wood })
	Kit.part(m, V(0.36, 0.3, 0.34), C(0, 0, 0, 0, 0, 90), "4a3024", M.Leather, { shape = "Cylinder" })
	local tip
	for _, s in { 1, -1 } do
		local prev = V(0, h * 0.2 * s, 0)
		for i, p in pts do
			local q = V(0, p[1] * h * s, p[2] * 1.05)
			local w = 0.3 - i * 0.03
			local size, cf = Kit.seg(prev, q, w, w * 0.72)
			Kit.mesh(m, "Rock_Pillar_010", cf, { size = size * V(1, 1.14, 1), color = if i % 2 == 0 then T.wood else Kit.shade(T.wood, 0.1), mat = if t >= 7 then M.Metal else M.Wood })
			prev = q
			if i == #pts then tip = q end
		end
		Kit.mesh(m, "Rock_Rectangle_04", CF(0, h * 0.24 * s, 0), { size = V(0.32, 0.22, 0.42), color = T.metal, mat = M.Metal })
		if t >= 3 then Kit.mesh(m, "Rock_Spike_03", CF(0, h * 0.58 * s, -0.45 * (if t >= 4 then 1.2 else 0.7)) * CFrame.Angles(rad(-50 * s + (if s < 0 then 180 else 0)), 0, 0), { size = V(0.14, 0.8, 0.26), color = T.metal, mat = M.Metal }) end
		if t == 5 or t == 7 or t >= 9 then Kit.mesh(m, "Gem_03", CF(0, h * 0.42 * s, -0.5) * CFrame.Angles(rad(-64 * s + (if s < 0 then 180 else 0)), 0, 0), { size = V(0.2, 0.95, 0.24), color = c, mat = if t == 5 then M.Glass else NEON }) end
	end
	local nz = pts[#pts][2] * 1.05
	local str = Kit.part(m, V(0.045, math.abs(tip.Y) * 2, 0.045), CF(0, 0, nz), if t >= 6 then Kit.shade(c, 0.4) else "e8e2d0", if t >= 6 then NEON else M.Fabric, { shadow = false, name = "String" })
	str:SetAttribute("Z", nz)
	return { gem = { { 0, h * 0.24, 0 }, { 0, -h * 0.24, 0 }, { 0, h * 0.5, pts[2][2] * 0.9 }, { 0, -h * 0.5, pts[2][2] * 0.9 } }, b = { -h * 0.9, h * 0.9 }, th = 0.3 }
end
function B.tome(m, t, T, len, c)
	local col = ({ "6a4a34", "3a5a7a", "4a6a44", "a86a2a", "5a9ac0", "4a2420", "6a3ab0", "2a3a7a", "241838", "e8dcc0" })[t]
	local w, d = len * 0.76, 0.42
	Kit.part(m, V(0.09, len, w), CF(-d / 2, 0, 0), col, M.Leather)
	Kit.part(m, V(0.09, len, w), CF(d / 2, 0, 0), col, M.Leather)
	Kit.part(m, V(d + 0.05, len, 0.12), CF(0, 0, w / 2), Kit.shade(col, -0.15), M.Leather)
	Kit.part(m, V(d - 0.06, len * 0.94, w * 0.95), CF(0, 0, -0.02), "f0e4c8", M.SmoothPlastic)
	for _, s in { 1, -1 } do
		for _, q in { 1, -1 } do Kit.part(m, V(d + 0.13, len * 0.17, w * 0.2), CF(0, s * len * 0.42, q * w * 0.41), T.metal, M.Metal) end
		Kit.part(m, V(0.05, 0.55, 0.55), CF(s * (d / 2 + 0.06), 0, 0), T.metal, M.Metal, { shape = "Cylinder" })
		Kit.mesh(m, "Jewel_03", CF(s * (d / 2 + 0.1), 0, 0) * CFrame.Angles(0, rad(90), 0), { size = V(0.36, 0.46, 0.14), color = c, mat = NEON })
	end
	Kit.part(m, V(d + 0.12, 0.2, 0.12), CF(0, 0, -w / 2), T.metal, M.Metal)
	local e = d / 2 + 0.1
	return { gem = { { e, len * 0.28, 0 }, { e, -len * 0.28, 0 }, { e, 0, -w * 0.3 }, { e, 0, w * 0.3 } }, b = { -len / 2, len / 2 }, th = 0, two = true }
end
function B.quiver(m, t, T, len, c)
	local col = ({ "6a4a34", "7a5030", "6a6a5a", "a87038", "b8c8d0", "4a2c28", "5a4488", "3a4a7a", "2a1e40", "e0d0a8" })[t]
	Kit.part(m, V(len, 0.82, 0.82), C(0, 0, 0, 0, 0, 90), col, M.Leather, { shape = "Cylinder" })
	for _, y in { 0.46, -0.1, -0.47 } do Kit.part(m, V(0.2, 0.92, 0.92), C(0, y * len, 0, 0, 0, 90), T.metal, M.Metal, { shape = "Cylinder" }) end
	Kit.mesh(m, "Rock_Rounded_01", C(0, -len * 0.5, 0, 180), { size = V(0.86, 0.3, 0.86), color = T.metal, mat = M.Metal })
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local x, z = math.cos(a) * 0.2, math.sin(a) * 0.2
		local y = len * 0.5 + 0.35 + (i % 3) * 0.12
		Kit.part(m, V(0.07, 1.3, 0.07), CF(x, y - 0.3, z), "a88a60", M.Wood, { shadow = false })
		for q = 0, 1 do Kit.part(m, V(0.02, 0.46, 0.26), CF(x, y + 0.22, z) * CFrame.Angles(0, a + q * math.pi / 2, 0), if i % 2 == 0 then c else Kit.shade(c, -0.3), nil, { shadow = false }) end
	end
	return { gem = { { 0, len * 0.18, -0.44 }, { 0, -len * 0.26, -0.44 }, { 0.44, len * 0.18, 0 }, { -0.44, len * 0.18, 0 } }, b = { 0.4 * len, 0.75 * len }, th = 0, front = true }
end

---------------------------------------------------------------- украшения ступени
local function deco(m, kind: string, t: number, T, p, c)
	local y0, y1 = p.b[1], p.b[2]
	local d = T.deco
	if not d then return end
	local e = p.edge
	local function along(f) return if e then e[2] * CF(0, 0, (f - 0.5) * e[1].Z) else CF(0, y0 + (y1 - y0) * f, 0) end
	if kind == "scythe" and (d == "ice" or d == "shard") then return end
	if kind == "bow" or kind == "tome" or kind == "quiver" or kind == "shield" then return end
	if d == "ice" then
		for i, f in { 0.12, 0.34, 0.55 } do Kit.mesh(m, "Gem_03", along(f) * C(0, 0, 0.12 * (if i % 2 == 0 then -1 else 1), if i % 2 == 0 then -38 else 38), { size = V(0.16, 0.7 - i * 0.1, 0.2), color = c, mat = M.Glass, tr = 0.1 }) end
	elseif d == "shard" then
		for i, f in { 0.08, 0.3 } do for _, q in { 1, -1 } do Kit.mesh(m, "Gem_03", along(f) * C(0.05 * q, 0, 0.16 * q, 30 * q), { size = V(0.15, 0.62 - i * 0.08, 0.18), color = Kit.shade(c, 0.2), mat = NEON }) end end
	elseif d == "ember" then
		if kind ~= "sword" and kind ~= "greatsword" and kind ~= "scythe" and kind ~= "mace" or p.red then return end
		for i, f in { 0.25, 0.5, 0.72 } do Kit.part(m, V((p.th or 0.15) * 2 + 0.03, 0.42, 0.055), along(f) * CFrame.Angles(rad(if i % 2 == 0 then 24 else -20), 0, 0), c, NEON, { shadow = false }) end
	elseif d == "prime" or d == "void" then
		-- осколки, парящие рядом с клинком
		for i = 0, 3 do Kit.mesh(m, "Gem_03", along(0.18 + i * 0.22) * CF(math.sin(i * 2.1) * 0.34, 0, math.cos(i * 2.1) * 0.5) * CFrame.Angles(0.3, i, 0.2), { size = V(0.12, 0.38, 0.12), color = c, mat = NEON, shadow = false, name = "Float" }) end
	end
end

--- Описание облика: какая основа, цвет, уникальный образ.
function Weapons.resolve(look)
	local b, u, st = Data.bases[look.b], look.u and Data.uniques[look.u], look.st and Data.setPieces[look.st]
	if look.tm then
		local k, id = string.match(look.tm, "^(%a+):(.+)$")
		if k == "b" and Data.bases[id] then b, u, st = Data.bases[id], nil, nil
		elseif k == "u" and Data.uniques[id] then u, st = Data.uniques[id], nil b = Data.bases[u.base]
		elseif k == "s" and Data.setPieces[id] then st, u = Data.setPieces[id], nil b = Data.bases[st.base] end
	end
	local lk = u and u.look or {}
	return b, lk, (lk.color or (st and st.set.color)), lk.glow or (st and st.set.color)
end

local function gemsOf(look)
	local l = {}
	for i = 1, 4 do l[i] = look.g and look.g[tostring(i)] or false end
	return l
end

--- Собирает оружие.
function Weapons.build(look, o)
	o = o or {}
	local b, lk, paint, glow = Weapons.resolve(look)
	local kind = b.kind
	local t = b.tier
	local T = TIER[t]
	local c = Kit.hex(glow or paint or T.c)
	local def = KIND[kind][t]
	local mesh, len = lk.model or def[1], def[2]
	local m = Instance.new("Model")
	m.Name = kind
	local h = Kit.part(m, V(0.2, 0.2, 0.2), CF(), "ffffff", nil, { tr = 1, shadow = false, name = "Handle" })
	m.PrimaryPart = h
	local p
	if string.sub(mesh, 1, 1) == "~" then
		local T2 = T
		if paint then
			T2 = table.clone(T)
			T2.metal, T2.wood = Kit.mix(T.metal, paint, 0.55), Kit.mix(T.wood, paint, 0.35)
		end
		p = B[string.sub(mesh, 2)](m, t, T2, len, c)
	else
		local z = Kit.size(mesh)
		if not Kit.find(mesh) then z = V(0.3, 4, 0.8) end
		local k = len / z.Y
		local size = z * k
		if kind == "dagger" then size *= V(1.15, 1, 1.35) elseif kind == "greatsword" and z.Y < 4.5 then size *= V(1.2, 1, 1.3) end
		local tint = T.tint
		if paint then tint = Kit.vec(Kit.mix(paint, "ffffff", 0.25)) * 1.75 end
		if kind == "shield" then
			Kit.tinted(m, mesh, CF(), size, tint)
			local fz = -size.Z * 0.36
			p = { gem = { { 0, 0, fz }, { 0, size.Y * 0.24, fz }, { 0, -size.Y * 0.24, fz }, { 0, size.Y * 0.36, fz } }, b = { -size.Y / 2, size.Y / 2 }, front = true, th = 0, face = size }
		else
			local i = MESH[mesh] or { g = 0.15, z = 0, gem = { { 0.3, 0, 0.5 }, { 0.45, 0, 0.5 }, { 0.6, 0, 0.5 }, { 0.75, 0, 0.5 } }, b = { 0.35, 1 } }
			local g, yaw = i.g * len, i.yaw
			local sx, sz = if yaw then size.Z else size.X, if yaw then size.X else size.Z
			local z0 = (i.z or 0) * sz
			Kit.tinted(m, mesh, CF(0, len / 2 - g, -z0) * CFrame.Angles(0, rad(yaw or 0), 0), size, tint)
			p = { gem = {}, b = { i.b[1] * len - g, i.b[2] * len - g }, red = string.find(mesh, "Cryst") ~= nil, th = sx / 2, z = -z0 }
			for j, f in i.gem do p.gem[j] = { 0, f[1] * len - g, f[2] * sz - z0, f[3] * sx } end
		end
	end
	if not lk.model then deco(m, kind, t, T, p, c) end
	-- камни
	local best, cut = nil, 0
	local s = if kind == "dagger" or kind == "wand" then 0.22 elseif kind == "shield" then 0.42 elseif b.hands == 2 then 0.34 else 0.27
	for i, id in gemsOf(look) do
		local at = p.gem[i]
		if id and at then
			local gk, gc = Gems.parse(id)
			if gc > cut then best, cut = gk, gc end
			local sz = s * (0.8 + gc * 0.06)
			if p.front then Gems.stone(m, id, CF(at[1], at[2], at[3]) * (if math.abs(at[1]) > 0.1 then CFrame.Angles(0, 0, rad(-90)) else CFrame.Angles(rad(-90), 0, 0)), sz)
			else
				-- камень виден с обеих сторон клинка
				for q = 1, -1, -2 do Gems.stone(m, id, CF(if at[1] ~= 0 then at[1] * q else (at[4] or p.th or 0.1) * q, at[2], at[3]) * CFrame.Angles(0, 0, rad(-90 * q)), sz) end
			end
		end
	end
	-- точки следа взмаха
	local tipY, midY = p.b[2], p.b[1]
	if p.edge then
		Kit.attach(h, p.edge[2] * CF(0, 0, -p.edge[1].Z / 2), "A1")
		Kit.attach(h, p.edge[2] * CF(0, 0, p.edge[1].Z / 2), "A0")
	else
		Kit.attach(h, CF(0, tipY, 0), "A1")
		Kit.attach(h, CF(0, midY + (tipY - midY) * 0.35, 0), "A0")
	end
	Kit.attach(h, CF(0, tipY, 0), "Tip")
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Len", len)
	if o.fx then
		local ey, ez, ecf
		if p.edge then ey, ez, ecf = p.edge[1].Y * 0.5, p.edge[1].Z, p.edge[2] elseif p.face then ey, ez, ecf = p.face.Y * 0.8, 0.3, CF(0, 0, -0.2) else ey, ez, ecf = tipY - midY, 0.25, CF(0, (tipY + midY) / 2, 0) end
		local e = Kit.part(m, V(if p.face then p.face.X * 0.8 else 0.12, math.max(0.3, ey), ez), ecf, "ffffff", nil, { tr = 1, shadow = false, name = "Edge" })
		Weapons.effects(e, look, best, cut, c, lk.glow ~= nil or look.st ~= nil)
	end
	return m
end

--- Сияние: лучший камень, заточка, уникальность.
function Weapons.effects(e, look, gem, cut: number, c: Color3, special: boolean)
	local up = look.up or 0
	if gem and cut >= 2 then Gems.aura(e, gem, 0.3 + cut * 0.1, 0.85 + cut * 0.05) end
	local col = if gem then Gems.color(gem) else c
	if up >= 7 or special then
		local k = if up >= 13 then 1 elseif up >= 10 then 0.75 else 0.5
		Kit.emitter(e, { tex = "glow", color = Kit.shade(col, 0.2), size = { { 0, 0.2 }, { 0.4, 0.75 * k + 0.2 }, { 1, 0.1 } }, tr = { { 0, 1 }, { 0.4, 0.72 - k * 0.12 }, { 1, 1 } }, life = { 0.5, 0.9 }, rate = 10 + 14 * k, speed = 0, lock = true, name = "Glow" })
	end
	if up >= 10 then Kit.emitter(e, { tex = "spark", color = Kit.shade(col, 0.45), size = { { 0, 0 }, { 0.3, 0.32 }, { 1, 0 } }, tr = { 0, 0.3 }, life = { 0.5, 1.1 }, rate = 6 + (up - 10) * 3, speed = { 0.3, 1.4 }, spread = 180, acc = { 0, 1, 0 }, name = "Sparks" }) end
	if up >= 15 then Kit.emitter(e, { tex = "fire", colors = { Kit.shade(col, 0.5), col }, size = { 0.7, 0.1 }, tr = { 0.4, 1 }, life = { 0.35, 0.6 }, rate = 22, speed = { 0.4, 1.4 }, spread = 30, acc = { 0, 5, 0 }, name = "Flame" }) end
	if cut >= 5 or up >= 10 or special then Kit.light(e, col, 5 + math.max(cut, up * 0.5), 0.7 + math.max(cut, up / 2) * 0.06) end
end

--- Скреплённая копия для руки: все детали привариваются к Handle.
function Weapons.weld(m)
	local h = m.PrimaryPart
	for _, p in m:GetChildren() do
		if p ~= h and p:IsA("BasePart") then
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = h, p
			w.C0 = h.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
			p.Anchored, p.Massless = false, true
		end
	end
	h.Anchored, h.Massless = false, true
	return h
end
return Weapons
