--!nocheck
-- Собирает assets/Kit.rbxm из скачанных наборов: lune run tools/bake_kit <папка с rbxm> <sel.json>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local dir, sel = process.args[1], serde.decode("json", fs.readFile(process.args[2]))
local by = {}
for _, e in sel do by[string.gsub(e.short, "%s+$", "")] = e end
local packs = {}
local root = roblox.Instance.new("Folder")
root.Name = "Kit"
local n, miss = 0, {}
local seen = {}
local GREEN = { "^Tree_Round", "^Tree_0", "^Tree_TallRound", "^Tree_PolyPine", "^Tree_Swamp_0", "^Pine_Tree", "^Plant_", "^Grass_", "^Moss_", "^Tree_Vines", "^Terrain_Swamp" }
for line in string.gmatch(fs.readFile("tools/assets/kit.txt"), "[^\n]+") do
	if string.sub(line, 1, 1) ~= "#" then
		for name in string.gmatch(line, "%S+") do
			local e = by[name]
			if not e then table.insert(miss, name)
			elseif not seen[name] then
				seen[name] = true
				if not packs[e.pack] then
					packs[e.pack] = {}
					for _, r in roblox.deserializeModel(fs.readFile(`{dir}/{e.pack}.rbxm`)) do
						local list = r:GetDescendants()
						table.insert(list, r)
						for _, d in list do if d.ClassName == "MeshPart" then packs[e.pack][d.Name .. "|" .. d.MeshId] = d end end
					end
				end
				local src = packs[e.pack][e.name .. "|" .. e.mesh]
				if not src then table.insert(miss, name .. " (нет в наборе)")
				else
					-- переносим только нужное: без тяжёлых данных столкновений (сталкиваются невидимые простые детали)
					local c = roblox.Instance.new("MeshPart")
					c.Name = name
					c.MeshId, c.TextureID = src.MeshId, src.TextureID
					c.InitialSize = src.InitialSize
					c.Size = src.InitialSize
					c.Color = src.Color
					c.DoubleSided = src.DoubleSided
					c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery = true, false, false, false
					c.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
					c.RenderFidelity = roblox.Enum.RenderFidelity.Automatic
					c.Material = roblox.Enum.Material.SmoothPlastic
					for _, ch in src:GetChildren() do if ch.ClassName == "SurfaceAppearance" then ch:Clone().Parent = c end end
					-- зелень получает SurfaceAppearance: через неё игра подкрашивает листву (SurfaceAppearance.Color)
					local green = false
					for _, pat in GREEN do if string.find(name, pat) then green = true end end
					if green and not c:FindFirstChildOfClass("SurfaceAppearance") then
						local sa = roblox.Instance.new("SurfaceAppearance")
						sa.ColorMap = "rbxassetid://6341664856"
						sa.Parent = c
					end
					c.Parent = root
					n += 1
				end
			end
		end
	end
end
fs.writeFile("assets/Kit.rbxm", roblox.serializeModel({ root }))
print(`в наборе {n} моделей, {#fs.readFile("assets/Kit.rbxm") // 1024} КБ`)
if #miss > 0 then print("не найдено: " .. table.concat(miss, ", ")) end
