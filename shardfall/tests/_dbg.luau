local T = require("./lib")
T.start()
print(pcall(function() return T.srv(function() return T.Svc.World.arrive("hearth") end) end))
print(T.Svc.ready)
local a = T.join("Alpha", 101)
a:must("Boot")
local r = a:must("Char.create", "Alpha", "warrior")
print(a.p.Parent)
local pl = a:must("Char.play", r.slot)
print(pcall(function() return T.srv(function() local h = T.Svc.Hero.of[a.p] return T.Svc.Hero.body(h, 0, 0, T.Svc.Space.world) end) end))
for _, e in T.M.errors do print("E", e) end
for _, e in T.M.warnings do print("W", e) end
T.finish("dbg")
