--!nocheck
-- черновая проверка рельефа: воксели против WorldMap
local M = require("./sim/roblox")
M.withGround = true
M.terrainLift = tonumber((require("@lune/process")).args[1]) or 0
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local W, G = M.require(M.server, RS.Shared.Game.WorldMap), M.require(M.server, RS.Shared.Game.Ground)
	local t = os.clock()
	G.paint()
	print("запечён?", G.baked())
	print("отпечаток", G.stamp(), os.clock() - t)
	t = os.clock()
	G.begin()
	print("поправка", G.lift, G.log, os.clock() - t)
	local real = M.onVoxels
	t = os.clock()
	local busy = 0
	local n = 0
	for cx = 0, 47 do for cz = 0, 31 do G.build(cx, cz) n += 1 end end
	print("вся суша", os.clock() - t, "участков", n)
	t = os.clock()
	for cx = -7, 54 do for cz = -7, 38 do G.build(cx, cz) end end
	print("море вокруг", os.clock() - t, G.progress())
	local ter = M.game.Workspace.Terrain
	local bad, worst, void, pts, wbad = 0, 0, 0, 0, 0
	for x = -1534, 1534, 12 do for z = -1022, 1022, 12 do
		local h = W.column(x, z)
		local a = ter._hf(x, z, true)
		pts += 1
		if (h == nil) ~= (a == nil) then void += 1
		elseif h then local d = math.abs(h - a) worst = math.max(worst, d) if d > 0.06 then bad += 1 end
			if h < W.SEA - 0.5 then local w = ter._hf(x, z, false) if math.abs(w - (W.SEA - 0.4)) > 0.45 then wbad += 1 end end
		end
	end end
	print("точек", pts, "не совпало пустот", void, "высот", bad, "худшее", worst, "вода", wbad, "клеток", ter:CountCells())
end)
