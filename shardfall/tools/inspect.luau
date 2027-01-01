-- Что внутри собранного места: lune run tools/inspect Shardfall.rbxl
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local game = roblox.deserializePlace(fs.readFile(require("@lune/process").args[1]))
local n, by, big = 0, {}, {}
for _, d in game:GetDescendants() do
	n += 1
	by[d.ClassName] = (by[d.ClassName] or 0) + 1
	if d:IsA("LuaSourceContainer") then
		local len = #d.Source
		if len > 150000 then table.insert(big, d:GetFullName() .. " " .. len) end
	end
end
print("всего", n)
local l = {}
for k, v in by do table.insert(l, k .. "=" .. v) end
table.sort(l)
print(table.concat(l, " "))
print("крупные:", table.concat(big, "; "))
for _, s in game:GetChildren() do print(s.ClassName, #s:GetChildren()) end
