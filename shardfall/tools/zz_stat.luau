--!nocheck
local M = require("./sim/roblox")
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local L, Lay, D, W = M.require(M.server, RS.Shared.Models.Landmarks), M.require(M.server, RS.Shared.Game.Layout), M.require(M.server, RS.Shared.Data), M.require(M.server, RS.Shared.Game.WorldMap)
	local root = M.newRaw("Folder")
	local by, total, n = {}, 0, 0
	local cls = {}
	local t0 = os.clock()
	local perPlace = {}
	local function add(kind, m, place)
		local k = 0
		for _, d in m:GetDescendants() do cls[d.ClassName] = (cls[d.ClassName] or 0) + 1 if d:IsA("BasePart") then k += 1 end end
		by[kind] = by[kind] or { 0, 0 }
		by[kind][1] += 1
		by[kind][2] += k
		total += k
		n += 1
		perPlace[place] = (perPlace[place] or 0) + k
	end
	for _, p in D.list.places do
		for _, it in Lay.place(p.id).items do add(it.t, L.build(root, it, W.height(it.x, it.z) or 0), p.id) end
	end
	for _, b in W.bridges do add("bridge", L.bridge(root, b), "Bridges") end
	for _, o in Lay.roadside() do add("roadlamp", L.build(root, o, W.height(o.x, o.z) or 0), "Roadside") end
	print("построек", n, "деталей", total, "сек", os.clock() - t0)
	local s = {}
	for k, q in by do table.insert(s, { k, q[1], q[2] }) end
	table.sort(s, function(a, b) return a[3] > b[3] end)
	for i, q in s do if i <= 48 then print(string.format("%-12s %5d шт %6d деталей  по %.1f", q[1], q[2], q[3], q[3] / q[2])) end end
	local pp = {}
	for k, v in perPlace do table.insert(pp, { k, v }) end
	table.sort(pp, function(a, b) return a[2] > b[2] end)
	local o = {}
	for _, q in pp do table.insert(o, q[1] .. "=" .. q[2]) end
	print(table.concat(o, " "))
	local c = {}
	for k, v in cls do table.insert(c, k .. "=" .. v) end
	print(table.concat(c, " "))
end)
