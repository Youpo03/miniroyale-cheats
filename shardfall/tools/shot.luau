--!nocheck
-- Сцена для картинки: lune run tools/shot <сценарий.luau> <выход.json>. Сценарий возвращает function(env) -> root, opts
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local luau = require("@lune/luau")
local M = require("./sim/roblox")
M.quiet = process.env.LOUD == nil
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
-- размеры исходных мешей для SpecialMesh
local boxes
M.meshSize = function(id)
	if not boxes then
		boxes = {}
		for _, p in RS.Assets.Kit:GetChildren() do boxes[string.match(p.MeshId, "%d+")] = { p.Size.X, p.Size.Y, p.Size.Z } end
	end
	return boxes[id]
end
pcall(M.makeRig, "preload")
local ctx = M.server
local src = fs.readFile(process.args[1])
local root, opts = M.exec(ctx, function()
	local env = { RS = RS, M = M, args = process.args, req = function(path) local o = RS.Shared for _, n in string.split(path, "/") do o = o[n] end return M.require(ctx, o) end }
	return M.loadChunk(src, process.args[1], ctx)(env)
end)
opts = opts or {}
local scene = M.exportScene(root, opts)
for k, v in opts do if k ~= "particles" and k ~= "maxParticles" then scene[k] = v end end
fs.writeFile(process.args[2], serde.encode("json", scene))
for _, e in M.errors do print("ошибка: " .. tostring(e)) end
print(#scene.parts .. " деталей")
