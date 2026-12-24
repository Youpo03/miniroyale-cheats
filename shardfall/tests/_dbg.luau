local T = require("./lib")
local M = T.M
T.start()
local Svc, D = T.Svc, T.Data
local a = T.join("Alpha", 101, "warrior")
local h = a.h
T.srv(function() a.h.P:set("char/lvl", 100) a.h.P:set("char/attr", { str = 300, dex = 300, int = 300, vit = 3000 }) Svc.Hero.rebuild(h) h.hp = h.maxHp end)
local I = T.srv(function() local I = Svc.Dungeon.create("tomb", { diff = 4, seed = 84387 }, 1) I.back = {0, 60} Svc.Dungeon.load(I, h) return I end)
T.run(1)
print(h.space.dungeon == I)
for id, pz in I.puzzles do
	local r = I.plan.rooms[id]
	print("комната", id, r.kind, r.puzzle, pz.phase, #pz.plates)
	for i, o in pz.plates do print("  ", i, o.id, o.t, o.i) end
	if r.puzzle == "braziers" then
		for i, o in pz.plates do
			T.srv(function() Svc.Hero.place(h, I.ox + o.x, I.oz + o.z) h.hp = h.maxHp end)
			T.run(0.4)
			print(i, a:call("Dungeon.use", o.id))
			print(pz.phase, h.dgRoom, I.state)
		end
		for k = 1, 5 do T.run(0.2) print(pz.phase, h.dead, h.dgRoom) end
	end
end
T.finish("dbg")
