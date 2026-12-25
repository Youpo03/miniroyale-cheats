--!nonstrict
--[[ Высота земли под точкой: Height.at(x, z, y?). Зовут сотни раз за кадр, поэтому — сетка 4 студа с памятью и плавным переходом между узлами.
Узел считается лучом вниз по рельефу и постройкам, не больше 40 лучей за кадр; пока узла нет — формула WorldMap.height. y сильно выше земли (мост, терраса) — отдельный слой.
Height.frame() — раз в кадр · Height.clear() · Height.exact(x, z, y?) — луч ровно в точке, без сетки (для немногих неподвижных вещей) ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local WorldMap = require(Ctl.Shared.Game.WorldMap)

local Height = { rays = 0 }
local STEP, LIMIT, KEEP = 4, 40, 6000
local V3 = Vector3.new
local floor = math.floor
local new, old, size = {}, {}, 0 -- два поколения узлов: старое выбрасываем целиком
local soft = {} -- узлы по формуле: до какого времени не пересчитывать
local solid = nil -- есть ли настоящий рельеф
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include

local function ready(): boolean
	if solid == nil or not solid and os.clock() % 2 < 0.02 then
		local list = { Workspace.Terrain } :: { Instance }
		local w = Workspace:FindFirstChild("World")
		if w then table.insert(list, w) end
		rp.FilterDescendantsInstances = list
		solid = not Workspace:GetAttribute("NoGround")
	end
	return solid :: boolean
end
Workspace.ChildAdded:Connect(function(c) if c.Name == "World" then solid = nil end end)

local VOID = -60 -- под островами ничего нет
local function formula(x: number, z: number): number return WorldMap.height(x, z) or VOID end
--- Луч сверху вниз; невидимые преграды пропускаем. top — откуда, y — где примерно ждём землю.
local function ray(x: number, z: number, top: number, len: number): number?
	local from = V3(x, top, z)
	for _ = 1, 3 do
		Height.rays += 1
		local hit = Workspace:Raycast(from, V3(0, -len, 0), rp)
		if not hit then return nil end
		local p = hit.Instance
		if p == Workspace.Terrain or p.Transparency < 0.95 or p.Name == "Deck" then return hit.Position.Y end
		len -= from.Y - hit.Position.Y + 0.05
		from = hit.Position - V3(0, 0.05, 0)
		if len <= 0 then return nil end
	end
	return nil
end
local function node(ix: number, iz: number, layer: number, y: number?): number
	local k = (ix + 4096) * 8192 + (iz + 4096) + layer * 67108864
	local h = new[k]
	if h then return h end
	h = old[k]
	local t = soft[k]
	if h and not (t and t < os.clock()) then
		new[k] = h
		size += 1
		return h
	end
	local x, z = ix * STEP, iz * STEP
	local f = h or formula(x, z)
	if t and t > os.clock() then return f end
	if Height.rays >= LIMIT or not ready() then
		-- лучей на этот кадр хватит: пока формула, скоро уточним
		old[k] = f
		soft[k] = os.clock() + (if solid then 0.05 + ix % 7 * 0.03 else 4)
		return f
	end
	local top = if layer > 0 and y then y + 5 else f + 7
	local got = ray(x, z, top, if layer > 0 then 30 else 16)
	if got then
		new[k] = got
		soft[k] = nil
		size += 1
	else
		-- кусок ещё не догрузился (или под ногами пустота) — спросим позже
		old[k] = f
		soft[k] = os.clock() + 3
		got = f
	end
	if size > KEEP then
		old, new, size = new, {}, 0
		table.clear(soft)
	end
	return got :: number
end
function Height.at(x: number, z: number, y: number?): number
	local layer = 0
	if y then
		local f = formula(x, z)
		if y > f + 9 then layer = 1 + floor((y - f) / 12) % 6 end
	end
	local gx, gz = x / STEP, z / STEP
	local ix, iz = floor(gx), floor(gz)
	local fx, fz = gx - ix, gz - iz
	local a, b = node(ix, iz, layer, y), node(ix + 1, iz, layer, y)
	local c, d = node(ix, iz + 1, layer, y), node(ix + 1, iz + 1, layer, y)
	-- край уступа или острова: ступень между узлами не размазываем
	if math.max(a, b, c, d) - math.min(a, b, c, d) > 5 then
		local best = if fx < 0.5 then (if fz < 0.5 then a else c) else (if fz < 0.5 then b else d)
		if y then
			-- известно, где стоят: берём узел ближе всего по высоте
			for _, h in { a, b, c, d } do if math.abs(h - y) < math.abs(best - y) then best = h end end
		elseif best == VOID then best = math.max(a, b, c, d) end
		return best
	end
	local p = a + (b - a) * fx
	return p + (c + (d - c) * fx - p) * fz
end
function Height.exact(x: number, z: number, y: number?): (number, boolean)
	local f = formula(x, z)
	if not ready() then return f, false end
	local h = ray(x, z, (y or f) + 7, 20)
	return h or f, h ~= nil
end
function Height.frame() Height.rays = 0 end
function Height.clear()
	table.clear(new) table.clear(old) table.clear(soft)
	size, solid = 0, nil
end
return Height
