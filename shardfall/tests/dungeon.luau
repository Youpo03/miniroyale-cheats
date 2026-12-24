--!nocheck
-- Проверка генератора: планы связны, боссы на месте, одинаковы при одном зерне. Запуск: lune run tests/dungeon [id зерно — нарисовать план]
local process = require("@lune/process")
local M = require("../tools/sim/roblox")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local fails = 0
M.exec(M.server, function()
	local D = M.require(M.server, RS.Shared.Data)
	local G = M.require(M.server, RS.Shared.Game.DungeonGen)
	local function draw(p)
		local ch = { start = "S", boss = "B", guardian = "G", elite = "E", combat = ".", treasure = "T", shrine = "H", puzzle = "P", cursed = "C", vault = "V", rest = "R", secret = "?", gauntlet = "g", waves = "w" }
		for z = p.min.z / 12, p.max.z / 12 - 1 do
			local l = {}
			for x = p.min.x / 12, p.max.x / 12 - 1 do
				local c = p.cells[G.key(x, z)]
				table.insert(l, not c and " " or c.pit and "~" or c.hall and "+" or ch[p.rooms[c.room].kind])
			end
			print(table.concat(l))
		end
	end
	if process.args[1] then
		local p = G.build(process.args[1], tonumber(process.args[2] or 1))
		draw(p)
		return
	end
	for _, d in D.list.dungeons do
		local mobs, rooms, sides, traps, elites, maxs = 0, 0, 0, 0, 0, 0
		local N = 60
		for seed = 1, N do
			local p = G.build(d.id, seed)
			local q = G.build(d.id, seed)
			if #p.rooms ~= #q.rooms or #p.objs ~= #q.objs or p.rooms[#p.rooms].x ~= q.rooms[#q.rooms].x then fails += 1 print("не воспроизводится", d.id, seed) end
			-- связность по клеткам без закрытых ворот
			local start = G.cellAt(p, p.start.x, p.start.z)
			local seen, queue = { [start] = true }, { start }
			local i = 1
			while queue[i] do
				local c = queue[i]
				i += 1
				for _, dd in G.DIRS do local n = p.cells[G.key(c.x + dd[1], c.z + dd[2])] if n and not seen[n] then seen[n] = true table.insert(queue, n) end end
			end
			local total = 0
			for _ in p.cells do total += 1 end
			if #queue ~= total then fails += 1 print("не связно", d.id, seed, #queue, total) end
			-- за воротами стража без него не пройти: босс недостижим, пока ворота закрыты
			local blocked = {}
			for _, g in p.gates do if not g.secret and not g.vault then for _, c in g.cells do blocked[G.key(c[1], c[2])] = true end end end
			seen, queue, i = { [start] = true }, { start }, 1
			while queue[i] do
				local c = queue[i]
				i += 1
				for _, dd in G.DIRS do local k = G.key(c.x + dd[1], c.z + dd[2]) local n = p.cells[k] if n and not seen[n] and not blocked[k] then seen[n] = true table.insert(queue, n) end end
			end
			for c in seen do if c.room == p.bossRoom then fails += 1 print("босс доступен без стража", d.id, seed) break end end
			rooms += #p.rooms
			traps += #p.traps
			maxs = math.max(maxs, #p.rooms)
			for _, r in p.rooms do if r.side then sides += 1 end end
			for _, s in p.spawns do for _, e in s do mobs += 1 if e.elite then elites += 1 end if not G.cellAt(p, e.x, e.z) then fails += 1 print("монстр в стене", d.id, seed) end end end
			for _, o in p.objs do if not G.cellAt(p, o.x, o.z) then fails += 1 print("предмет в стене", d.id, seed, o.t) end end
			for _, o in p.props do if not G.cellAt(p, o.x, o.z) then fails += 1 print("колонна в стене", d.id, seed, o.k) end end
			if p.rooms[p.bossRoom].kind ~= "boss" then fails += 1 end
		end
		print(string.format("%-12s комнат %.1f (побочных %.1f) монстров %.0f элиты %.1f ловушек %.1f", d.id, rooms / N, sides / N, mobs / N, elites / N, traps / N))
	end
end)
for _, e in M.errors do print(e) fails += 1 end
print(fails == 0 and "ПОДЗЕМЕЛЬЯ В ПОРЯДКЕ" or "ПРОВАЛОВ: " .. fails)
