--!nonstrict
--!native
--!optimize 2
--[[ Рельеф открытого мира: переводит формулы WorldMap в воксели Terrain (официальные WriteVoxelChannels / WriteVoxels).
Участок 64×64 студа — 16×16 столбов по 4 студа. Под поверхностью около 14 студов породы, у обрывов и летающих островов — до самого низа.
Море продолжается за краем карты, чтобы горизонт не обрывался.
Сервер строит рельеф при запуске (служба Ground). Владелец может один раз запечь его в файл места из командной строки Studio:
  require(game.ServerScriptService.Server.Bake)()
Тогда сервер увидит отметку GroundStamp и ничего строить не станет. ]]
local Map = require(script.Parent.WorldMap)
local Data = require(script.Parent.Parent.Data)

local Ground = {}
local VERSION = 1 -- увеличь, если меняешь сам способ постройки: запечённый рельеф будет считаться устаревшим
local SX, SZ, SEA, VOID = Map.SX, Map.SZ, Map.SEA, Map.VOID
local CX, CZ = SX // 32, SZ // 32 -- участков по сторонам
local RING = 7 -- участков моря за краем карты
local THICK = 14 -- порода под самой низкой точкой участка
local WATER = SEA - 0.4 -- желаемый уровень воды
local floor, min, max, sqrt, abs, clamp = math.floor, math.min, math.max, math.sqrt, math.abs, math.clamp
local rf, wf, u8 = buffer.readf32, buffer.writef32, buffer.readu8
local AIR = Enum.Material.Air

---------------------------------------------------------------- краски
-- Яркая сказочная палитра; Terrain подтягивает свои текстуры к этим цветам.
Ground.colors = {
	Grass = "6fa647", LeafyGrass = "7f8fc4", Ground = "8f6c46", Rock = "8d8a84", Mud = "5e5136", Asphalt = "5b6c3e", Sand = "e2c286", Sandstone = "cb8a50",
	Snow = "eaf3fb", Glacier = "a6d0ea", Ice = "b6e0f6", Slate = "6c6a72", Basalt = "3c3234", CrackedLava = "ff6a24", Limestone = "b9aed2", Cobblestone = "a0968a", Pavement = "a99e90",
}
--- Цвета материалов и вид воды.
function Ground.paint()
	local ter = workspace.Terrain
	for name, hex in Ground.colors do
		pcall(function() ter:SetMaterialColor((Enum.Material :: any)[name], Color3.fromHex(hex)) end)
	end
	ter.WaterColor = Color3.fromHex("2c8c94")
	ter.WaterReflectance = 0.35
	ter.WaterTransparency = 0.55
	ter.WaterWaveSize = 0.12
	ter.WaterWaveSpeed = 8
	pcall(function()
		ter.Decoration = true
		ter.GrassLength = 0.35
	end)
end

---------------------------------------------------------------- состояние
local built: { [number]: boolean } = {}
local blocks: { [number]: any } = {} -- посчитанные участки карты: нужны соседям для крутизны
local pool: { [number]: any } = {} -- таблицы вокселей по высоте участка, чтобы не плодить мусор
local MAT: { [string]: any } = {}
local plain = false -- WriteVoxelChannels недоступен
local finished = false
local cells, count = 0, 0
local lift = 1 -- насколько видимая поверхность выше расчёта по заполненности; уточняется в measure (1 — середина между возможными 0 и 2)
local wetY, wetO = 0, 1 -- верхняя клетка воды и её заполненность

local function key(cx: number, cz: number): number return (cx + 64) * 256 + cz + 64 end
local function blockAt(cx: number, cz: number)
	local k = key(cx, cz)
	local b = blocks[k]
	if not b then
		b = Map.block(cx, cz)
		blocks[k] = b
	end
	return b
end
local function mat(name: string)
	local m = MAT[name]
	if not m then
		m = (Enum.Material :: any)[name]
		MAT[name] = m
	end
	return m
end
local function arrays(nx: number, ny: number, nz: number)
	local m, s, l = table.create(nx), table.create(nx), table.create(nx)
	for x = 1, nx do
		m[x], s[x], l[x] = table.create(ny), table.create(ny), table.create(ny)
		for y = 1, ny do m[x][y], s[x][y], l[x][y] = table.create(nz, AIR), table.create(nz, 0), table.create(nz, 0) end
	end
	return { SolidMaterial = m, SolidOccupancy = s, LiquidOccupancy = l }
end
local function write(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, ch)
	local ter = workspace.Terrain
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1))
	if not plain then
		local ok, err = pcall(function() ter:WriteVoxelChannels(region, 4, ch) end)
		if ok then return end
		plain = true
		warn("[Ground] WriteVoxelChannels: " .. tostring(err) .. " — перехожу на WriteVoxels")
	end
	-- запасной путь: в клетке либо порода, либо вода
	local m, s, l = ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy
	local water = Enum.Material.Water
	for x = 1, #m do
		for y = 1, #m[x] do
			local a, b, c = m[x][y], s[x][y], l[x][y]
			for z = 1, #a do
				if b[z] < 0.5 and c[z] > 0 then a[z], b[z] = water, c[z] end
			end
		end
	end
	ter:WriteVoxels(region, 4, m, s)
end

---------------------------------------------------------------- поправка высоты
--[[ Где проходит поверхность в клетке с заполненностью 0.5, в документации не сказано (соседние клетки «перетекают» друг в друга).
Поэтому измеряем: строим глубоко под картой ровную площадку, бросаем луч и запоминаем разницу. Возвращает замеры для журнала. ]]
function Ground.measure()
	local PY = -480
	local ter = workspace.Terrain
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { ter }
	local rock = mat("Grass")
	local function probe(o: number, wet: boolean): number?
		local ch = arrays(8, 5, 8)
		for x = 1, 8 do
			for y = 1, 4 do
				for z = 1, 8 do
					local top = y == 4
					local v = if y < 3 then 1 elseif top then o else 1
					if y < 3 or not wet then ch.SolidMaterial[x][y][z], ch.SolidOccupancy[x][y][z] = rock, v else ch.LiquidOccupancy[x][y][z] = v end
				end
			end
		end
		write(0, PY, 0, 32, PY + 20, 32, ch)
		params.IgnoreWater = not wet
		local hit = workspace:Raycast(Vector3.new(18, PY + 40, 18), Vector3.new(0, -60, 0), params)
		return hit and hit.Position.Y - (PY + 12) -- высота над низом верхней клетки
	end
	local log, sum, n = {}, 0, 0
	for _, o in { 0.25, 0.5, 0.75, 1 } do
		local y = probe(o, false)
		if y then
			sum += y - o * 4
			n += 1
			table.insert(log, string.format("%.2f→%.2f", o, y))
		end
	end
	if n > 0 then lift = clamp(sum / n, -3, 3) end
	-- вода: подбираем клетку и заполненность, при которых уровень ближе всего к нужному
	local best = 1e9
	wetY, wetO = 0, 1
	for _, o in { 1, 0.9, 0.75, 0.5, 0.25 } do
		local y = probe(o, true)
		if y then
			for k = -3, 1 do
				local d = abs(k * 4 + y - WATER)
				if d < best - 0.05 then best, wetY, wetO = d, k * 4, o end
			end
			table.insert(log, string.format("вода %.2f→%.2f", o, y))
		end
	end
	write(0, PY, 0, 32, PY + 20, 32, arrays(8, 5, 8))
	Ground.lift, Ground.log = lift, table.concat(log, " ")
	return lift, wetY, wetO, Ground.log
end

---------------------------------------------------------------- участок
local H = buffer.create(18 * 18 * 4) -- верх столбов участка с каймой от соседей
local TOP, BOT, THR = table.create(256, 0), table.create(256, 0), table.create(256, 0)
local M1, M2, WET = table.create(256), table.create(256), table.create(256, false)
local GX, GZ = Data.places.hearth.x, Data.places.hearth.z

-- Море за краем: есть, если у ближайшего края карты вода.
local function seaBeyond(cx: number, cz: number): boolean
	for s = 0, 2 do
		local x, z = clamp(cx * 64 - SX + 2 + s * 30, 2 - SX, SX - 2), clamp(cz * 64 - SZ + 2 + s * 30, 2 - SZ, SZ - 2)
		local h = Map.column(x, z)
		if h and h < SEA - 4 then return true end
	end
	return false
end
local function buildSea(cx: number, cz: number)
	if not seaBeyond(cx, cz) then return end
	local x0, z0 = cx * 64 - SX, cz * 64 - SZ
	local y0 = -28
	local ny = (wetY - y0) // 4 + 1
	local ch = pool[-1]
	if not ch then
		ch = arrays(16, ny, 16)
		local sand = mat("Sand")
		for x = 1, 16 do
			for y = 1, ny do
				for z = 1, 16 do
					if y <= 2 then ch.SolidMaterial[x][y][z], ch.SolidOccupancy[x][y][z] = sand, 1 else ch.LiquidOccupancy[x][y][z] = if y == ny then wetO else 1 end
				end
			end
		end
		pool[-1] = ch
	end
	write(x0, y0, z0, x0 + 64, y0 + ny * 4, z0 + 64, ch)
	cells += 256 * ny
end

local function buildLand(cx: number, cz: number)
	local b = blockAt(cx, cz)
	local x0, z0 = b.x0, b.z0
	-- верх столбов вместе с каймой
	for dz = -1, 1 do
		for dx = -1, 1 do
			local nx, nz = clamp(cx + dx, 0, CX - 1), clamp(cz + dz, 0, CZ - 1)
			local q = if dx == 0 and dz == 0 then b else blockAt(nx, nz)
			local i0, i1 = if dx < 0 then 0 elseif dx > 0 then 17 else 1, if dx < 0 then 0 elseif dx > 0 then 17 else 16
			local j0, j1 = if dz < 0 then 0 elseif dz > 0 then 17 else 1, if dz < 0 then 0 elseif dz > 0 then 17 else 16
			for j = j0, j1 do
				for i = i0, i1 do
					-- у края карты сосед — сам участок: берём его крайний столб
					local qi = if nx == cx then clamp(i - 1, 0, 15) else (i - 1) % 16
					local qj = if nz == cz then clamp(j - 1, 0, 15) else (j - 1) % 16
					wf(H, (j * 18 + i) * 4, rf(q.top, (qj * 16 + qi) * 4))
				end
			end
		end
	end
	local lo, hi, deep = 1e9, -1e9, b.isle ~= nil
	for k = 0, 323 do
		local t = rf(H, k * 4)
		if t == VOID then deep = true else lo, hi = min(lo, t), max(hi, t) end
	end
	if hi < -1e8 then return end -- вокруг пустота
	local any = false
	local under = 1e9
	for j = 0, 15 do
		for i = 0, 15 do
			local k = j * 16 + i
			local t = rf(b.top, k * 4)
			if t == VOID then
				TOP[k + 1] = VOID
				WET[k + 1] = false
			else
				any = true
				local q = ((j + 1) * 18 + i + 1) * 4
				local e, w, s, n = rf(H, q + 4), rf(H, q - 4), rf(H, q + 72), rf(H, q - 72)
				local slope = 9
				if e ~= VOID and w ~= VOID and s ~= VOID and n ~= VOID then
					local ax, az = e - w, s - n
					slope = sqrt(ax * ax + az * az) / 8
				end
				local a, c = Map.blockSkin(b, x0 + 2 + i * 4, z0 + 2 + j * 4, t, slope)
				M1[k + 1], M2[k + 1] = mat(a), mat(c)
				TOP[k + 1] = t - lift
				-- верхний материал тем толще, чем круче склон: иначе на откосе проступят пятна основы
				THR[k + 1] = t - lift - 3.6 - min(slope, 1.6) * 5
				local bt = if deep then rf(b.bot, k * 4) else -1e8
				BOT[k + 1] = bt
				under = min(under, bt)
				WET[k + 1] = t < SEA + 3 and not (b.isle and u8(b.isle, k) == 1)
			end
		end
	end
	if not any then return end
	local y0 = floor((if deep then under else lo - lift - THICK) / 4) * 4
	local y1 = floor(hi / 4) * 4 + 8
	if lo < SEA + 3 then y1 = max(y1, wetY + 4) end
	local ny = (y1 - y0) // 4
	local ch = pool[ny]
	if not ch then
		ch = arrays(16, ny, 16)
		pool[ny] = ch
	end
	local used = 0
	for i = 1, 16 do
		local mx, sx, lx = ch.SolidMaterial[i], ch.SolidOccupancy[i], ch.LiquidOccupancy[i]
		for y = 1, ny do
			local yb = y0 + (y - 1) * 4
			local my, sy, ly = mx[y], sx[y], lx[y]
			local w = if yb < wetY then 1 elseif yb == wetY then wetO else 0
			local k = i
			for j = 1, 16 do
				local o = (TOP[k] - yb) * 0.25
				if o > 1 then o = 1 end
				local bt = BOT[k]
				if bt > yb then o = min(o, (yb + 4 - bt) * 0.25) end
				if o > 0.004 then
					my[j], sy[j] = if yb + 4 > THR[k] then M1[k] else M2[k], o
					used += 1
				else
					my[j], sy[j] = AIR, 0
				end
				ly[j] = if w > 0 and o < 0.996 and WET[k] then w else 0
				k += 16
			end
		end
	end
	write(x0, y0, z0, x0 + 64, y1, z0 + 64, ch)
	cells += used
end

--- Построить участок (повторный вызов ничего не делает). Номера за пределами карты — море вокруг.
function Ground.build(cx: number, cz: number): boolean
	local k = key(cx, cz)
	if built[k] then return false end
	built[k] = true
	if cx >= 0 and cz >= 0 and cx < CX and cz < CZ then buildLand(cx, cz) else buildSea(cx, cz) end
	count += 1
	return true
end
--- Немедленно построить участки вокруг точки, от ближних к дальним. stop — время os.clock(), после которого остановиться.
function Ground.need(x: number, z: number, r: number, stop: number?)
	if finished then return end
	local cx, cz = floor((x + SX) / 64), floor((z + SZ) / 64)
	local n = math.ceil(r / 64)
	for ring = 0, n do
		for dz = -ring, ring do
			for dx = -ring, ring do
				if max(abs(dx), abs(dz)) == ring then
					local a, b = cx + dx, cz + dz
					if a >= 0 and b >= 0 and a < CX and b < CZ and not built[key(a, b)] then
						local ex, ez = max(0, abs(a * 64 - SX + 32 - x) - 32), max(0, abs(b * 64 - SZ + 32 - z) - 32)
						if ex * ex + ez * ez <= r * r then
							Ground.build(a, b)
							if stop and os.clock() > stop then return end
						end
					end
				end
			end
		end
	end
end

---------------------------------------------------------------- весь мир
--- Отпечаток карты: по нему видно, что запечённый рельеф соответствует нынешним формулам.
function Ground.stamp(): string
	if Ground._stamp then return Ground._stamp end
	local h = 7
	for i = 0, 399 do
		local x, z = (i * 0.6180339 % 1 * 2 - 1) * (SX - 4), (i * 0.7548776 % 1 * 2 - 1) * (SZ - 4)
		local t = Map.column(x, z)
		local v = if t then floor(t * 4 + 0.5) + 4096 else 1
		if t then
			local a = Map.surface(x, z, t, 0.3)
			v = v * 31 + #a * 7 + string.byte(a, 1)
		end
		h = (h * 131 + v) % 2147483647
	end
	Ground._stamp = `{VERSION}-{h}`
	return Ground._stamp
end
--- Рельеф уже лежит в файле места и соответствует карте?
function Ground.baked(): (boolean, string?)
	local ter = workspace.Terrain
	local s = ter:GetAttribute("GroundStamp")
	local ok, n = pcall(function() return ter:CountCells() end)
	n = if ok then n else 0
	if s == Ground.stamp() and n > 0 then
		finished = true
		return true, nil
	end
	return false, if n > 0 then (if s then "old" else "foreign") else nil
end
--- Подготовка: чистый Terrain и поправка высоты.
function Ground.begin()
	workspace.Terrain:Clear()
	workspace.Terrain:SetAttribute("GroundStamp", nil)
	table.clear(built)
	table.clear(blocks)
	table.clear(pool)
	finished, plain, cells, count = false, false, 0, 0
	Ground.measure()
end
function Ground.done(): boolean return finished end
Ground.total = (CX + RING * 2) * (CZ + RING * 2)
--- Доля готового (0..1), занятых клеток, участков.
function Ground.progress(): (number, number, number) return if finished then 1 else count / Ground.total, cells, count end

local order
local function plan()
	if order then return order end
	order = {}
	for cz = -RING, CZ + RING - 1 do
		for cx = -RING, CX + RING - 1 do
			local x, z = cx * 64 - SX + 32, cz * 64 - SZ + 32
			local out = cx < 0 or cz < 0 or cx >= CX or cz >= CZ
			table.insert(order, { cx, cz, (x - GX) ^ 2 + (z - GZ) ^ 2 + (if out then 1e9 else 0) })
		end
	end
	table.sort(order, function(a, b) return a[3] < b[3] end)
	return order
end
--[[ Строит весь мир, уступая кадр каждые budgetMs миллисекунд: сначала вокруг игроков, затем от города к краям.
near() — список точек { x, z }; report(доля) вызывается раз в кадр. ]]
function Ground.run(budgetMs: number, near: (() -> { any })?, report: ((number) -> ())?)
	if finished then return end
	local list = plan()
	local i = 1
	while i <= #list do
		local stop = os.clock() + budgetMs / 1000
		if near then
			for _, p in near() do
				Ground.need(p[1], p[2], 230, stop)
				if os.clock() > stop then break end
			end
		end
		while i <= #list and os.clock() < stop do
			Ground.build(list[i][1], list[i][2])
			i += 1
		end
		if report then report((i - 1) / #list) end
		if i <= #list then task.wait() end
	end
	finished = true
	order = nil
	table.clear(blocks)
	table.clear(pool)
end
--- Отметить рельеф как готовый и соответствующий карте (после запекания).
function Ground.seal() workspace.Terrain:SetAttribute("GroundStamp", Ground.stamp()) end
return Ground
