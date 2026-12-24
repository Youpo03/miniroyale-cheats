--!nonstrict
-- Точка входа сервера: загружает службы в фиксированном порядке, затем запускает.
local Svc = require(script.Parent.Svc)
local folder = script.Parent.Services

local ORDER = {
	"Clock", "Profile", "Space", "Relay", "Combat", "Hero", "Skills", "Mobs", "Loot", "Progress", "Quest", "Inv", "Craft", "Shop", "Grow",
	"Pet", "Party", "Guild", "Trade", "Dungeon", "Ground", "World", "Board", "Admin", "Session",
}
for _, name in ORDER do
	local m = folder:FindFirstChild(name)
	if m then Svc[name] = require(m) else warn("[Main] нет службы " .. name) end
end
for _, name in ORDER do
	local s = Svc[name]
	if type(s) == "table" and s.init then s.init() end
end
for _, name in ORDER do
	local s = Svc[name]
	if type(s) == "table" and s.start then task.spawn(s.start) end
end
Svc.ready = true
workspace:SetAttribute("ServerReady", true)
