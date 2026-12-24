--!nocheck
-- Рисует карту мира сверху в PPM (для проверки): lune run tools/bake_preview <файл.ppm> [шаг] [полоса] [всего полос]
local fs = require("@lune/fs")
local process = require("@lune/process")
local M = require("./sim/roblox")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local out = M.exec(M.server, function()
	local t0 = os.clock()
	local D = M.require(M.server, RS.Shared.Data)
	local t1 = os.clock()
	local W = M.require(M.server, RS.Shared.Game.WorldMap)
	print("загрузка данных", t1 - t0, "полей карты", os.clock() - t1)
	local step = tonumber(process.args[2] or 4)
	local part, parts = tonumber(process.args[3] or 0), tonumber(process.args[4] or 1)
	local w, hAll = W.SX * 2 // step, W.SZ * 2 // step
	local j0, j1 = part * hAll // parts, (part + 1) * hAll // parts
	local h = j1 - j0
	local COL = { Grass = { 84, 130, 58 }, LeafyGrass = { 120, 120, 190 }, Ground = { 120, 92, 62 }, Rock = { 110, 110, 108 }, Mud = { 82, 72, 50 }, Asphalt = { 78, 92, 56 }, Sand = { 220, 190, 130 }, Sandstone = { 186, 120, 74 }, Snow = { 236, 242, 250 }, Ice = { 150, 200, 235 }, Glacier = { 180, 215, 240 }, Basalt = { 58, 52, 54 }, Slate = { 84, 76, 76 }, CrackedLava = { 255, 110, 30 }, Limestone = { 150, 140, 180 }, Cobblestone = { 150, 140, 130 }, Pavement = { 170, 160, 145 } }
	local buf = {}
	local t2 = os.clock()
	local walk, land = 0, 0
	for j = 0, h - 1 do
		local row = {}
		for i = 0, w - 1 do
			local x, z = i * step - W.SX, (j + j0) * step - W.SZ
			local top, _, water = W.column(x, z)
			local c
			if not top then c = { 26, 18, 44 }
			else
				land += 1
				local tl = W.column(x - 4, z - 4) or top
				local sl = W.slope(x, z)
				if sl < 0.9 and not water then walk += 1 end
				local m = W.surface(x, z, top, sl)
				local b = COL[m]
				local sh = math.clamp(1 + (top - tl) * 0.11, 0.45, 1.5)
				c = { b[1] * sh, b[2] * sh, b[3] * sh }
				if water then c = { 40, 90 + (top - water) * 2, 110 + (top - water) * 2 } end
			end
			if W.bridgeAt(x, z) then c = { 230, 210, 160 } end
			row[i + 1] = string.char(math.clamp(c[1], 0, 255) // 1, math.clamp(c[2], 0, 255) // 1, math.clamp(c[3], 0, 255) // 1)
		end
		buf[j + 1] = table.concat(row)
	end
	print("столбцы", os.clock() - t2, "проходимо", walk / land)
	if part == 0 then
	local camps, nodes = W.camps(), W.nodes()
	print("лагерей", #camps, "сбор", #nodes)
	local by = {}
	for _, c in camps do by[c.region] = (by[c.region] or 0) + 1 end
	for k, v in by do print(" ", k, v) end
	local n = 0
	local t3 = os.clock()
	for cx = 0, W.SX * 2 // 64 - 1 do for cz = 0, W.SZ * 2 // 64 - 1 do n += #W.scatter(cx, cz) end end
	print("растений", n, os.clock() - t3)
	end
	return `P6\n{w} {h}\n255\n` .. table.concat(buf)
end)
fs.writeFile(process.args[1], out)
for _, e in M.errors do print(e) end
