--!nonstrict
--[[ Реестр игровых данных. Все таблицы собираются здесь; пакеты из Data/Packs дополняют или заменяют записи.
Data.<вид>[id] — запись, Data.list.<вид> — список в постоянном порядке (одинаков на сервере и клиенте). ]]
local Loc = require(script.Parent.Core.Loc)

local Data = { list = {} }
Data.Balance = require(script.Balance)

-- вид -> модуль; key — поле со списком внутри модуля
local SOURCES = {
	{ "stats", script.Stats }, { "bases", script.Bases }, { "affixes", script.Affixes }, { "gems", script.Gems },
	{ "resonances", script.Resonances }, { "materials", script.Materials }, { "powers", script.Powers }, { "uniques", script.Uniques }, { "sets", script.Sets },
	{ "buffs", script.Buffs }, { "flasks", script.Flasks }, { "skills", script.Skills }, { "runes", script.Runes },
	{ "classes", script.Classes }, { "ascendancies", script.Ascendancies },
	{ "mobSkills", script.MobSkills }, { "monsters", script.Monsters, "list" }, { "elites", script.Monsters, "elite" },
	{ "dungeons", script.Dungeons }, { "seals", script.Seals }, { "regions", script.World, "regions" }, { "places", script.World, "places" }, { "secrets", script.World, "secrets" },
	{ "npcs", script.Npcs }, { "quests", script.Quests, "list" }, { "dailies", script.Quests, "daily" }, { "shops", script.Shops },
	{ "pets", script.Pets }, { "achievements", script.Achievements },
}
local KINDS = {}
for _, s in SOURCES do
	KINDS[s[1]] = true
	Data[s[1]] = {}
	Data.list[s[1]] = {}
end

local function register(kind: string, entries)
	local map, list = Data[kind], Data.list[kind]
	local arr = {}
	if entries[1] ~= nil then
		arr = entries
	else -- словарь: порядок по полю order или по id
		for id, e in entries do
			if e.id == nil then e.id = id end
			table.insert(arr, e)
		end
		table.sort(arr, function(a, b)
			if a.order and b.order and a.order ~= b.order then return a.order < b.order end
			return a.id < b.id
		end)
	end
	for _, e in arr do
		local old = map[e.id]
		if old then
			local i = table.find(list, old)
			if i then list[i] = e end
		else table.insert(list, e) end
		map[e.id] = e
	end
end

for _, s in SOURCES do
	local m = require(s[2])
	local src = if s[3] then m[s[3]] else m
	if s[1] == "gems" then
		Data.gemCuts = src.CUTS.list
		local g = table.clone(src)
		g.CUTS = nil
		src = g
	end
	register(s[1], src)
end
local World = require(script.World)
Data.world = { size = World.SIZE, roads = World.roads }
Data.chapters = require(script.Quests).chapters
Data.guild = require(script.Guild)
local TreeSrc = require(script.TreeClusters)
Data.treeClusters, Data.keystones = table.clone(TreeSrc.clusters), table.clone(TreeSrc.keystones)
Data.strings = require(script.Strings)

-- Пакеты обновлений: модуль возвращает { version=, <вид> = { записи }, treeClusters = {...}, keystones = {...}, roads = {...}, strings = {...}, apply = function(Data) end }
Data.packs = {}
for _, m in (function()
	local l = script.Packs:GetChildren()
	table.sort(l, function(a, b) return a.Name < b.Name end)
	return l
end)() do
	if m:IsA("ModuleScript") then
		local pack = require(m)
		if type(pack) == "table" and pack.enabled ~= false then
			for kind, entries in pack do
				if KINDS[kind] then register(kind, entries)
				elseif kind == "treeClusters" then for _, c in entries do table.insert(Data.treeClusters, c) end
				elseif kind == "keystones" then for _, c in entries do table.insert(Data.keystones, c) end
				elseif kind == "roads" then for _, c in entries do table.insert(Data.world.roads, c) end
				elseif kind == "strings" then for k, v in entries do Data.strings[k] = v end end
			end
			if pack.apply then pack.apply(Data) end
			table.insert(Data.packs, { name = m.Name, version = pack.version, notes = pack.notes })
		end
	end
end

-- ключевые камни и легендарные силы доступны как флаги характеристик
for i, k in Data.keystones do
	Data.stats[k[1]] = { id = k[1], agg = "flag", en = k[3], ru = k[4], order = 9000 + i }
end

Loc.strings = Data.strings

---------------------------------------------------------------- указатели
-- свойства, которые могут выпасть на предмете данного вида
Data.affixFor = {}
function Data.affixList(base)
	local key = base.slot .. ":" .. base.kind
	local l = Data.affixFor[key]
	if not l then
		l = {}
		for _, a in Data.list.affixes do if a.on[base.slot] or a.on[base.kind] then table.insert(l, a) end end
		Data.affixFor[key] = l
	end
	return l
end

Data.basesBySlot = {}
for _, b in Data.list.bases do
	Data.basesBySlot[b.slot] = Data.basesBySlot[b.slot] or {}
	table.insert(Data.basesBySlot[b.slot], b)
end

-- предмет комплекта: id = "<комплект>/<номер>"
Data.setPieces = {}
for _, s in Data.list.sets do
	for i, p in s.pieces do Data.setPieces[s.id .. "/" .. i] = { set = s, piece = p, index = i, base = Data.bases[p.base] } end
end

Data.skillsByClass = {}
for _, c in Data.list.classes do
	local l = {}
	for _, s in Data.list.skills do if s.cls and table.find(s.cls, c.id) then table.insert(l, s) end end
	table.sort(l, function(a, b) return a.lvl < b.lvl end)
	Data.skillsByClass[c.id] = l
end
Data.ascByClass = {}
for _, a in Data.list.ascendancies do
	Data.ascByClass[a.class] = Data.ascByClass[a.class] or {}
	table.insert(Data.ascByClass[a.class], a)
end
for _, s in Data.list.skills do
	s.tag = {}
	for _, t in s.tags do s.tag[t] = true end
end

Data.EQUIP_SLOTS = { "main", "off", "helm", "chest", "gloves", "boots", "belt", "cloak", "amulet", "ring1", "ring2", "relic" }
Data.DAMAGE_TYPES = { "phys", "fire", "cold", "light", "void" }

return Data
