local T = require("./lib")
T.start()
print("старт", os.clock())
local a = T.join("Alpha", 101, "warrior")
print("вход", os.clock(), a.h and a.h.hp, a.h and a.h.maxHp)
T.run(5)
print("5 с", os.clock())
if a.h then print(a.h.x, a.h.y, a.h.z, a.h.regionId) end
for k, v in a.count or {} do print(k, v) end
T.finish("smoke")
