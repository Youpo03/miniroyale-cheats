--!nocheck
-- Существа, тела игроков, полоски и добыча на настоящем клиенте.
local T = require("./lib")
local M = T.M
T.start()
local WS = M.game:GetService("Workspace")
local c = T.client("Tester", 501, "warrior", { lvl = 30, x = 900, z = 900 })
local E = c.Ctl.Entities
T.ok(E ~= nil, "Entities загрузился")
c:admin("god")
c:admin("spawn wolf 5")
T.run(1.2)
local n, built = 0, 0
for id, e in E.list do n += 1 if e.model then built += 1 end end
print("существ", n, "собрано", built)
T.finish("client_entities")
