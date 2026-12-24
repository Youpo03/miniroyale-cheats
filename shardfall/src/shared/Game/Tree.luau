--!nonstrict
--[[ Древо умений: превращает гроздья из Data/TreeClusters в узлы с координатами и связями.
Tree.nodes[id] = {id, x, y, kind = start|road|small|notable|key|socket, mods, name?, icon?, links = {id...}, sector, cluster}
Координаты и id одинаковы на сервере и клиенте; id хранятся в сохранениях. ]]
local Data = require(script.Parent.Parent.Data)

local Tree = { nodes = {}, list = {}, edges = {}, starts = {}, clusters = {} }
local ROADS = { 330, 640, 960, 1290 }
local ROAD_N = { 24, 36, 48, 60 }
local MID = { 485, 800, 1125, 1470 }
local SECTOR = { [0] = 30, 90, 150, 210, 270, 330 }
-- атрибут дорог по секторам: на границах чередуется с соседним
local ATTR = { [0] = { "dex", "int" }, { "int", "int" }, { "int", "str" }, { "str", "str" }, { "str", "dex" }, { "dex", "dex" } }

local function polar(r: number, deg: number): (number, number)
	local a = math.rad(deg)
	return r * math.cos(a), -r * math.sin(a) -- ось Y экрана вниз
end

local function add(id, x, y, kind, mods, extra)
	assert(not Tree.nodes[id], "Tree: повтор узла " .. id)
	local n = { id = id, x = math.floor(x * 10 + 0.5) / 10, y = math.floor(y * 10 + 0.5) / 10, kind = kind, mods = mods or {}, links = {} }
	for k, v in extra or {} do n[k] = v end
	Tree.nodes[id] = n
	table.insert(Tree.list, n)
	return n
end
local function link(a, b)
	if a == b or table.find(a.links, b.id) then return end
	table.insert(a.links, b.id)
	table.insert(b.links, a.id)
	table.insert(Tree.edges, { a.id, b.id })
end

local function sectorOf(deg: number): number return math.floor((deg % 360) / 60) end
local function roadMods(deg: number, i: number)
	local s = ATTR[sectorOf(deg)]
	local a = s[i % 2 + 1]
	return { { a, 8 } }
end

---------------------------------------------------------------- дороги
local roads = {}
for r, radius in ROADS do
	roads[r] = {}
	local n = ROAD_N[r]
	for i = 0, n - 1 do
		local deg = i * 360 / n
		local x, y = polar(radius, deg)
		roads[r][i] = add(`road_{r}_{i}`, x, y, "road", roadMods(deg, i), { deg = deg, ring = r, sector = sectorOf(deg) })
	end
	for i = 0, n - 1 do link(roads[r][i], roads[r][(i + 1) % n]) end
end
local function nearestRoad(r: number, deg: number)
	local n = ROAD_N[r]
	return roads[r][math.floor((deg % 360) / (360 / n) + 0.5) % n]
end
-- радиальные пути между дорогами: на границах секторов
for r = 1, 3 do
	for k = 0, 5 do
		local deg = k * 60
		local a, b = nearestRoad(r, deg), nearestRoad(r + 1, deg)
		local prev = a
		for j = 1, 2 do
			local x, y = polar(ROADS[r] + (ROADS[r + 1] - ROADS[r]) * j / 3, deg)
			local n = add(`rad_{r}_{k}_{j}`, x, y, "road", roadMods(deg, j), { deg = deg, ring = r, sector = sectorOf(deg) })
			link(prev, n)
			prev = n
		end
		link(prev, b)
	end
end

---------------------------------------------------------------- старты классов
local center = add("start_wanderer", 0, 0, "start", { { "attr_all", 4 } }, { class = "wanderer", sector = -1 })
Tree.starts.wanderer = center.id
for _, c in Data.list.classes do
	if c.id ~= "wanderer" then
		local x, y = polar(205, c.angle)
		local s = add("start_" .. c.id, x, y, "start", { { "life_inc", 3 } }, { class = c.id, sector = sectorOf(c.angle) })
		Tree.starts[c.id] = s.id
		-- от старта две ветки к первой дороге и тропинка к центру; чужой старт обходится стороной
		local px0, py0 = polar(105, c.angle)
		local core = add("core_" .. c.id, px0, py0, "road", { { "attr_all", 4 } }, { sector = sectorOf(c.angle), ring = 0 })
		link(center, core)
		link(core, s)
		for j, d in { -7.5, 7.5 } do
			local px, py = polar(268, c.angle + d * 1.5)
			local main = c.attr
			local best = "str"
			for _, k in { "dex", "int", "vit" } do if main[k] > main[best] then best = k end end
			local n = add(`gate_{c.id}_{j}`, px, py, "road", { { best, 10 } }, { sector = sectorOf(c.angle), ring = 0 })
			link(s, n)
			link(core, n)
			link(n, nearestRoad(1, c.angle + d))
		end
	end
end

---------------------------------------------------------------- гроздья
local SHAPES = {}
-- u — наружу, v — вдоль дуги; возвращает узлы {u, v, вид}, связи и узлы для внешней дороги
function SHAPES.path(two)
	return { { -62, 0 }, { -26, 14 }, { 8, -12 }, { 48, 0, 1 } }, { { 1, 2 }, { 2, 3 }, { 3, 4 } }, { 1 }, { 4 }
end
function SHAPES.fork()
	return { { -64, 0 }, { -30, 0 }, { 4, -34 }, { 40, -44, 1 }, { 4, 34 }, { 40, 44, 2 } }, { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 2, 5 }, { 5, 6 } }, { 1 }, {}
end
function SHAPES.wheel(two)
	local n = { { -62, 0 }, { -36, -40 }, { 8, -52 }, { -36, 40 }, { 8, 52 }, { 50, 0, 1 } }
	local e = { { 1, 2 }, { 2, 3 }, { 3, 6 }, { 1, 4 }, { 4, 5 }, { 5, 6 } }
	if two then
		table.insert(n, { 0, 0, 2 })
		table.insert(e, { 3, 7 })
		table.insert(e, { 5, 7 })
	end
	return n, e, { 1 }, { 6 }
end
function SHAPES.diamond()
	return { { -58, 0 }, { -14, -36 }, { -14, 36 }, { 34, 0, 1 } }, { { 1, 2 }, { 1, 3 }, { 2, 4 }, { 3, 4 } }, { 1 }, { 4 }
end

local byCell = {}
for _, c in Data.treeClusters do
	local key = c[2] * 10 + c[3]
	byCell[key] = byCell[key] or {}
	table.insert(byCell[key], c)
end
for sector = 0, 5 do
	for ring = 1, 4 do
		local cell = byCell[sector * 10 + ring] or {}
		for i, c in cell do
			local id, shape, smalls = c[1], c[4], c[5]
			local deg = SECTOR[sector] - 30 + 60 * (i - 0.5) / #cell
			local cx, cy = polar(MID[ring], deg)
			local a = math.rad(deg)
			local ux, uy = math.cos(a), -math.sin(a)
			local vx, vy = -uy, ux
			local pts, edges, inner, outer = SHAPES[shape](c[7] ~= nil)
			local nodes = {}
			local cl = { id = id, x = cx, y = cy, sector = sector, ring = ring, nodes = {}, name = c[6] and { en = c[6][1], ru = c[6][2] } }
			for k, p in pts do
				local x, y = cx + ux * p[1] + vx * p[2], cy + uy * p[1] + vy * p[2]
				local nid = `{id}.{k}`
				local n
				if p[3] then
					local nt = c[5 + p[3]]
					n = add(nid, x, y, "notable", nt[3], { name = { en = nt[1], ru = nt[2] }, sector = sector, ring = ring, cluster = id })
				else n = add(nid, x, y, "small", smalls, { sector = sector, ring = ring, cluster = id, of = c[6] }) end
				nodes[k] = n
				table.insert(cl.nodes, nid)
			end
			for _, e in edges do link(nodes[e[1]], nodes[e[2]]) end
			for _, k in inner do link(nodes[k], nearestRoad(ring, deg)) end
			if ring < 4 and i % 2 == 0 then for _, k in outer do link(nodes[k], nearestRoad(ring + 1, deg)) end end
			table.insert(Tree.clusters, cl)
		end
	end
end

---------------------------------------------------------------- ключевые камни и гнёзда
local perSector = {}
for _, k in Data.keystones do
	local s = k[2]
	perSector[s] = (perSector[s] or 0) + 1
	local i = perSector[s]
	-- первые два стоят на внешней границе, остальные — на краях секторов у третьей дороги
	local deg, r, ring
	if i <= 2 then deg, r, ring = SECTOR[s] + (if i == 1 then -15 else 15), 1640, 4
	else deg, r, ring = SECTOR[s] + (if i == 3 then -27.5 else 27.5), 1430 + ((i - 3) // 2) * 60, 4 end
	local road = nearestRoad(ring, deg)
	local x, y = polar(r, deg)
	local key = add(k[1], x, y, "key", k[7], { name = { en = k[3], ru = k[4] }, desc = { en = k[5], ru = k[6] }, icon = k[8], sector = s, ring = 4 })
	if r > 1500 then
		local prev = road
		for j = 1, 2 do
			local px, py = polar(1290 + (r - 1290) * j / 3, deg)
			local n = add(`stem_{k[1]}_{j}`, px, py, "road", roadMods(deg, j), { sector = s, ring = 4 })
			link(prev, n)
			prev = n
		end
		link(prev, key)
	else
		local px, py = polar(1360, deg)
		local n = add(`stem_{k[1]}_1`, px, py, "road", roadMods(deg, 1), { sector = s, ring = 4 })
		link(road, n)
		link(n, key)
	end
end
-- гнёзда для самоцветов древа: по одному на стыках и в глубине секторов
for ring = 2, 4 do
	for k = 0, 5 do
		local deg = k * 60 + (if ring == 3 then 30 else 0) + (if ring == 2 then 5 else 0)
		local off = if ring == 3 then -46 else 46
		if ring == 3 then deg = k * 60 + 30 + 7.5 end
		if ring == 4 then deg = k * 60 + 6 end
		local road = nearestRoad(ring, deg)
		local x, y = polar(ROADS[ring] + off, road.deg)
		local s = add(`socket_{ring}_{k}`, x, y, "socket", {}, { sector = sectorOf(deg), ring = ring })
		link(road, s)
	end
end

for i, n in Tree.list do n.index = i end
Tree.SIZE = 1720

--- Можно ли взять узел: он соседствует со взятым.
function Tree.canTake(taken, class: string, id: string): boolean
	local n = Tree.nodes[id]
	if not n or taken[id] or n.kind == "start" then return false end
	for _, l in n.links do if taken[l] or l == Tree.starts[class] then return true end end
	return false
end

--- Останется ли древо связным, если убрать узел.
function Tree.canDrop(taken, class: string, id: string): boolean
	if not taken[id] then return false end
	local start = Tree.starts[class]
	local seen, queue, n = { [start] = true }, { start }, 0
	local i = 1
	while queue[i] do
		for _, l in Tree.nodes[queue[i]].links do
			if not seen[l] and taken[l] and l ~= id then
				seen[l] = true
				n += 1
				table.insert(queue, l)
			end
		end
		i += 1
	end
	local total = 0
	for k in taken do if Tree.nodes[k] then total += 1 end end
	return n == total - 1
end

--- Кратчайший путь от взятых узлов до цели: список id, которые надо взять (вместе с целью).
function Tree.path(taken, class: string, id: string): { string }?
	if taken[id] or not Tree.nodes[id] or Tree.nodes[id].kind == "start" then return nil end
	local start = Tree.starts[class]
	local from, queue = { [id] = "" }, { id }
	local i = 1
	while queue[i] do
		local cur = queue[i]
		i += 1
		for _, l in Tree.nodes[cur].links do
			if l == start or taken[l] then
				local out = {}
				local c = cur
				while c ~= "" do
					table.insert(out, c)
					c = from[c]
				end
				return out
			end
			if from[l] == nil and Tree.nodes[l].kind ~= "start" then
				from[l] = cur
				table.insert(queue, l)
			end
		end
	end
	return nil
end

return Tree
