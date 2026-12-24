--!nocheck
-- Печатает имена значков из данных игры: имя<TAB>где; строки «@stat|@region|@kind<TAB>id» — для производных имён. Запуск: lune run tools/icons/scan
local M = require("../sim/roblox")
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local Data = M.require(M.server, RS.Shared.Data)
	local found, seen = {}, {}
	local function put(name, where)
		if type(name) ~= "string" or name == "" then return end
		found[name] = found[name] or {}
		table.insert(found[name], where)
	end
	local function walk(t, where, depth)
		if seen[t] or depth > 7 then return end
		seen[t] = true
		for k, v in t do
			if type(v) == "table" then
				if type(k) == "string" and string.find(string.lower(k), "icon") then for _, n in v do put(n, where .. "." .. k) end
				else walk(v, `{where}.{if type(v.id) == "string" then v.id else tostring(k)}`, depth + 1) end
			elseif type(k) == "string" and string.find(string.lower(k), "icon") then put(v, where) end
		end
	end
	for kind, l in Data.list do for _, v in l do walk(v, `{kind}.{tostring(v.id)}`, 0) end end
	walk(Data, "Data", 0)
	for _, k in Data.keystones do put(k[8], "keystones." .. k[1]) end
	local names = {}
	for n in found do table.insert(names, n) end
	table.sort(names)
	for _, n in names do print(n .. "\t" .. table.concat(found[n], " ")) end
	for _, s in Data.list.stats do print("@stat\t" .. s.id) end
	for _, r in Data.list.regions do print("@region\t" .. r.id) end
	local kinds = {}
	for _, p in Data.list.places do
		local k = p.kind
		if k and not kinds[k] then kinds[k] = true print("@kind\t" .. k) end
	end
end)
