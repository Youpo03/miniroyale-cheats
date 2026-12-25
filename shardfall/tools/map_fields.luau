--!nocheck
--[[ Поля открытого мира для картинки карты (её рисует tools/map_paint.py, запускает tools/map_image.sh).
lune run tools/map_fields <файл> <ширина> <высота> <полоса> <всего полос>
lune run tools/map_fields <файл> things — деревья, камни и постройки строками: вид x z размер | вид x z поворот ширина глубина (или радиус)
На точку 6 байт: u16 высота (h + 100) × 64, 0 — пустота · u8 номер региона · u8 материал · u8 расстояние до дороги × 4 · u8 признаки: 1 вода, 2 мост, 4 летающий остров ]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local M = require("./sim/roblox")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local file, w, h, part, parts = process.args[1], tonumber(process.args[2]), tonumber(process.args[3]), tonumber(process.args[4]), tonumber(process.args[5])
if process.args[2] == "things" then w, h = nil, nil end
local MAT = { Grass = 1, LeafyGrass = 2, Ground = 3, Rock = 4, Mud = 5, Asphalt = 6, Sand = 7, Sandstone = 8, Snow = 9, Ice = 10, Glacier = 11, Basalt = 12, Slate = 13, CrackedLava = 14, Limestone = 15, Cobblestone = 16, Pavement = 17 }
local out = M.exec(M.server, function()
	local W = M.require(M.server, RS.Shared.Game.WorldMap)
	if not h then
		local Layout, list = M.require(M.server, RS.Shared.Game.Layout), {}
		local function add(...) table.insert(list, table.concat({ ... }, " ")) end
		local function n(v) return math.round(v * 100) / 100 end
		for cx = 0, W.SX * 2 // 64 - 1 do for cz = 0, W.SZ * 2 // 64 - 1 do for _, t in W.scatter(cx, cz) do add("flora", t.k, n(t.x), n(t.z), n(t.s)) end end end
		for id in W.placeHeight do
			for _, o in Layout.place(id).items do
				local cs, sn = math.cos(o.yaw), math.sin(o.yaw)
				for _, b in Layout.shapes(o) do
					local x, z = b.x * o.s, b.z * o.s
					x, z = n(o.x + x * cs + z * sn), n(o.z - x * sn + z * cs)
					if b.r then add("dot", o.t, x, z, n(b.r * o.s)) else add("box", o.t, x, z, n(o.yaw), n(b.w * o.s), n(b.d * o.s)) end
				end
			end
		end
		return table.concat(list, "\n")
	end
	local reg = {}
	for i, id in W.regions do reg[id] = i end
	local j0, j1 = part * h // parts, (part + 1) * h // parts
	local buf = buffer.create((j1 - j0) * w * 6)
	local at = 0
	for j = j0, j1 - 1 do
		local z = (j + 0.5) / h * W.SZ * 2 - W.SZ
		for i = 0, w - 1 do
			local x = (i + 0.5) / w * W.SX * 2 - W.SX
			local top, bottom, water = W.column(x, z)
			local bridge = W.bridgeAt(x, z)
			local fl = (if water then 1 else 0) + (if bridge then 2 else 0)
			if top then
				if bottom and bottom > W.FLOOR + 1 then fl += 4 end
				buffer.writeu16(buf, at, math.clamp((top + 100) * 64, 1, 65535) // 1)
				buffer.writeu8(buf, at + 3, MAT[(W.surface(x, z, top, 0.2))] or 0)
			end
			buffer.writeu8(buf, at + 2, reg[W.regionAt(x, z)])
			buffer.writeu8(buf, at + 4, math.clamp(W.roadAt(x, z) * 4, 0, 255) // 1)
			buffer.writeu8(buf, at + 5, fl)
			at += 6
		end
	end
	return buf
end)
fs.writeFile(file, out)
for _, e in M.errors do print(e) end
