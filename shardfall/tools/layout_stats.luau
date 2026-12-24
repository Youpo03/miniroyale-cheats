--!nocheck
-- Сводка по расстановке мест: сколько предметов каких видов и не перекрыты ли точки дел и дороги. lune run tools/layout_stats
local M = require("./sim/roblox")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local L, D, W = M.require(M.server, RS.Shared.Game.Layout), M.require(M.server, RS.Shared.Data), M.require(M.server, RS.Shared.Game.WorldMap)
	local kinds, total, bad = {}, 0, 0
	for _, p in D.list.places do
		local q = L.place(p.id)
		local by = {}
		for _, it in q.items do kinds[it.t] = (kinds[it.t] or 0) + 1 by[it.t] = (by[it.t] or 0) + 1 total += 1 end
		for name in L.SPOTS[p.kind] or {} do
			local x, z = L.spot(p.id, name)
			for _, s in q.solids do if (s.x - x) ^ 2 + (s.z - z) ^ 2 < (s.r + 1.6) ^ 2 then bad += 1 print("точка закрыта", p.id, name) break end end
		end
		for _, n in D.list.npcs do
			if n.at == p.id then local x, z = L.at(p.id, n.off[1], n.off[2]) for _, s in q.solids do if (s.x - x) ^ 2 + (s.z - z) ^ 2 < (s.r + 2) ^ 2 then bad += 1 print("житель закрыт", n.id) break end end end
		end
		local onRoad = 0
		for _, s in q.solids do if W.roadAt(s.x, s.z) < s.r + 3 and p.kind ~= "arena" then onRoad += 1 end end
		print(p.id, p.kind, #q.items, "преград", #q.solids, if onRoad > 0 then "НА ДОРОГЕ " .. onRoad else "")
	end
	local s = {}
	for k, n in kinds do table.insert(s, k .. "=" .. n) end
	table.sort(s)
	print(total, table.concat(s, " "), "фонарей", #L.roadside(), "замечаний", bad)
end)
for _, e in M.errors do print("ошибка", e) end
