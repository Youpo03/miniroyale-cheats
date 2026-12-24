--!nocheck
-- сравнение старых и новых функций рельефа
local M = require("./sim/roblox")
local fs = require("@lune/fs")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local old = fs.readFile("/tmp/claude-0/s/437515310123/scratchpad/WorldMapOld.luau")
M.exec(M.server, function()
	local W = M.require(M.server, RS.Shared.Game.WorldMap)
	local ms = M.newRaw("ModuleScript")
	rawset(ms, "_src", old)
	ms.Name = "WorldMapOld"
	ms.Parent = RS.Shared.Game
	local O = M.require(M.server, ms)
	print("старый модуль", O ~= nil)
	local t0 = os.clock()
	local n, bad, worst = 0, 0, 0
	if O then
		for x = -W.SX + 2, W.SX - 2, 12 do for z = -W.SZ + 2, W.SZ - 2, 12 do
			local a, b, c = O.column(x, z)
			local d, e, f = W.column(x, z)
			n += 1
			if a ~= d or b ~= e or c ~= f then bad += 1 worst = math.max(worst, math.abs((a or 0) - (d or 0))) end
			if a then local p, q = O.surface(x, z, a, 0.4) local p2, q2 = W.surface(x, z, a, 0.4) if p ~= p2 or q ~= q2 then bad += 1 end end
		end end
		print("column/surface: точек", n, "расхождений", bad, worst)
	end
	-- участки против столбов
	local t = os.clock()
	local blocks = {}
	for cx = 0, 47 do for cz = 0, 31 do blocks[cx * 32 + cz] = W.block(cx, cz) end end
	print("все участки, сек", os.clock() - t)
	n, bad, worst = 0, 0, 0
	local sk, sbad = 0, 0
	t = os.clock()
	for cx = 0, 47 do for cz = 0, 31 do
		local b = blocks[cx * 32 + cz]
		for k = (cx * 7 + cz * 13) % 9, 255, 9 do
			local x, z = b.x0 + 2 + k % 16 * 4, b.z0 + 2 + k // 16 * 4
			local h, lo = W.column(x, z)
			local q = buffer.readf32(b.top, k * 4)
			n += 1
			if (h == nil) ~= (q == W.VOID) then bad += 1 elseif h then local d = math.abs(h - q) worst = math.max(worst, d) if d > 0.01 then bad += 1 end if math.abs(lo - buffer.readf32(b.bot, k * 4)) > 0.01 then bad += 1 end end
			if h then local s = (k * 37 % 20) / 10 sk += 1 local p, q1 = W.surface(x, z, h, s) local p2, q2 = W.blockSkin(b, x, z, h, s) if p ~= p2 or q1 ~= q2 then sbad += 1 end end
		end
	end end
	print("участки: точек", n, "расхождений", bad, "худшее", worst, "| материалы", sk, "расхождений", sbad)
end)
