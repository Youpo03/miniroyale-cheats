--!nocheck
-- черновая проверка рельефа: воксели против WorldMap. args: поправка, кривая(1)
local M = require("./sim/roblox")
local args = (require("@lune/process")).args
M.withGround = true
M.realClock = true
M.terrainLift = tonumber(args[1]) or 0
if args[2] == "1" then M.terrainCurve = function(o) return if o >= 0.5 then 0.5 + (o - 0.5) / o else 0.5 / (1 - o) - 0.5 end end
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local W, G = M.require(M.server, RS.Shared.Game.WorldMap), M.require(M.server, RS.Shared.Game.Ground)
	local t = os.clock()
	G.paint()
	print("запечён?", G.baked())
	print("отпечаток", #G.stamp(), string.sub(G.stamp(), 1, 60), G.same(G.stamp(), G.stamp()), os.clock() - t)
	t = os.clock()
	G.begin()
	print("поправка", G.lift, G.log, os.clock() - t)
	M.voxelsOff = true
	t = os.clock()
	for cx = 0, 47 do for cz = 0, 31 do G.build(cx, cz) end end
	print("вся суша без разбора вокселей", os.clock() - t)
	M.voxelsOff = false
	G.begin()
	t = os.clock()
	G.run(1000)
	print("весь мир с имитацией записи", os.clock() - t, G.progress())
	local ter = M.game.Workspace.Terrain
	local bad, worst, void, pts, wbad, sum = 0, 0, 0, 0, 0, 0
	for x = -1534, 1534, 8 do for z = -1022, 1022, 8 do
		local h = W.column(x, z)
		local a = ter._hf(x, z, true)
		pts += 1
		if (h == nil) ~= (a == nil) then void += 1
		elseif h then local d = math.abs(h - a) sum += d worst = math.max(worst, d) if d > 0.06 then bad += 1 end
			if h < W.SEA - 0.5 then local w = ter._hf(x, z, false) if math.abs(w - (W.SEA - 0.4)) > 0.45 then wbad += 1 end end
		end
	end end
	print("точек", pts, "не совпало пустот", void, "высот", bad, "худшее", worst, "среднее", sum / pts, "вода", wbad, "клеток", ter:CountCells())
end)
for _, e in M.errors do print("ОШИБКА", e) end
for _, e in M.warnings do print("предупреждение", e) end
