--!nocheck
--[[ Запекает постройки открытого мира в assets/World.rbxm (Workspace.World в default.project.json): lune run tools/bake_world </dev/null
Запускай после правок Layout, Landmarks, Build, Flora, Kit или набора моделей — иначе в игре останутся прежние постройки (tests/ground это заметит).
Внутри: папка на каждое место (имя — id из Data.places), Bridges, Roadside. Потом файл загружается обратно и сверяется деталь за деталью. ]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local M = require("./sim/roblox")
local OUT = process.args[1] or "assets/World.rbxm"
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local root = M.newRaw("Folder")
root.Name = "World"
local t0 = os.clock()
M.exec(M.server, function()
	for _, s in M.require(M.server, RS.Shared.Models.Landmarks).sections() do
		local f = M.newRaw("Folder")
		f.Name = s.name
		for _, job in s.jobs do job(f) end
		f.Parent = root
	end
end)
local parts, models, loud, tags, rows = 0, 0, 0, {}, {}
for _, f in root:GetChildren() do
	local n = 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			if d.CanCollide then loud += 1 end
			assert(d.Anchored, d:GetFullName() .. " не закреплена")
		elseif d:IsA("Model") then
			models += 1
			for _, t in d:GetTags() do tags[t] = (tags[t] or 0) + 1 end
		end
	end
	parts += n
	table.insert(rows, `{f.Name} {n}`)
end
local data = roblox.serializeModel({ M.toNative(root) })
fs.writeFile(OUT, data)

-- сверка: что записано, то и прочитается
local lost, seen = {}, 0
local function same(a, b)
	if a == b then return true end
	if type(a) == "number" and type(b) == "number" then return math.abs(a - b) <= 1e-3 * math.max(1, math.abs(a)) end
	local sa, sb = tostring(a), tostring(b)
	if sa == sb then return true end
	local x, y = {}, {}
	for v in string.gmatch(sa, "%-?[%d%.]+e?%-?%d*") do table.insert(x, tonumber(v)) end
	for v in string.gmatch(sb, "%-?[%d%.]+e?%-?%d*") do table.insert(y, tonumber(v)) end
	if #x ~= #y or #x == 0 then return false end
	for i, v in x do if not y[i] or math.abs(v - y[i]) > 0.006 * math.max(1, math.abs(v) / 100) then return false end end
	return true
end
local function compare(a, b, path)
	seen += 1
	local function bad(what) lost[what] = (lost[what] or 0) + 1 end
	if a._c ~= b._c or a._n ~= b._n then bad(`{a._c} {a._n} стал {b._c} {b._n}`) return end
	for k, v in a._p do
		local w = b._p[k]
		if w == nil then pcall(function() w = b[k] end) end
		if not M.isInst(v) and not same(v, w) then bad(`{a._c}.{k}: {tostring(v)} → {tostring(w)}`) end
	end
	for k, v in a._attr do if not same(v, b._attr[k]) then bad(`атрибут {k}`) end end
	for k in a._tags do if not b._tags[k] then bad(`тег {k}`) end end
	if #a._ch ~= #b._ch then bad(`{path}/{a._n}: детей {#a._ch} → {#b._ch}`) return end
	for i, c in a._ch do compare(c, b._ch[i], path .. "/" .. a._n) end
end
compare(root, M.loadModel(OUT)[1], "")
table.sort(rows)
print(`{OUT}: {#data // 1024} КБ, моделей {models}, деталей {parts} (твёрдых {loud}), Fade {tags.Fade or 0}, Alive {tags.Alive or 0}, {math.floor((os.clock() - t0) * 10) / 10} с`)
if process.args[2] then print(table.concat(rows, ", ")) end
local n = 0
for k, v in lost do
	n += v
	print(`  потеряно ×{v}: {string.sub(k, 1, 200)}`)
end
print(if n == 0 then `сверка: {seen} экземпляров, потерь нет` else `сверка: РАСХОЖДЕНИЙ {n}`)
process.exit(if n == 0 then 0 else 1)
