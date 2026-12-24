--!nonstrict
--[[ Значки интерфейса. Icons.new(parent, имя, {size=UDim2|px, color=Color3|имя Theme|hex, tr, p, a, z, o}) → ImageLabel;
Icons.set(obj, имя, цвет?) · Icons.has(имя) · Icons.list (все имена) · Icons.ready · Icons.whenReady(fn).
Картинки: атласы из Config.ICON_ATLAS, а если их нет — встроенная копия (IconData), распакованная в EditableImage. ]]
local AssetService = game:GetService("AssetService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local Theme = require(script.Parent.Theme)
local IconData = script.Parent.IconData
local Index = require(IconData.Index)

local CELL, COLS, NAMES = Index.cell, Index.cols, Index.names
local PER = COLS * COLS
local ATLASES = math.ceil(Index.count / PER)
local ANCHOR = { c = Vector2.new(0.5, 0.5), t = Vector2.new(0.5, 0), b = Vector2.new(0.5, 1), l = Vector2.new(0, 0.5), r = Vector2.new(1, 0.5), tl = Vector2.new(0, 0), tr = Vector2.new(1, 0), bl = Vector2.new(0, 1), br = Vector2.new(1, 1) }
local BUDGET, BATCH = 0.004, 48 -- за кадр: не дольше 4 мс и не больше 48 ячеек

local Icons = { ready = false, list = {} :: { string } }
for n in NAMES do table.insert(Icons.list, n) end
table.sort(Icons.list)

local images = {} -- номер атласа (с 1) → {id = "rbxassetid://…"} | {content = Content} | {failed = true}
local pending = {} -- значки, чья картинка ещё не готова: obj → true
local waiting = {}
local warned = {}

---------------------------------------------------------------- распаковка
-- Знак → пиксель или повтор: 0–15 — одна точка такой прозрачности, 16–53 — 2…39 пустых, 54–91 — 2…39 сплошных.
local CODE = {}
do
	local k = 0
	for c = 33, 126 do
		if c ~= 34 and c ~= 92 then
			CODE[c] = k
			k += 1
		end
	end
end
local WHITE = {}
for v = 0, 15 do WHITE[v] = v * 17 * 16777216 + 0xFFFFFF end

--- Распаковать одну ячейку в буфер CELL×CELL RGBA (белый рисунок).
function Icons.decode(s: string, buf: buffer?): buffer
	local out = buf or buffer.create(CELL * CELL * 4)
	local at = 0
	for i = 1, #s do
		local k = CODE[string.byte(s, i)]
		local v, n = k, 1
		if k >= 54 then v, n = 15, k - 52 elseif k >= 16 then v, n = 0, k - 14 end
		local px = WHITE[v]
		for _ = 1, n do
			buffer.writeu32(out, at, px)
			at += 4
		end
	end
	assert(at == CELL * CELL * 4, "значок повреждён")
	return out
end

local cellStrings
--- Встроенная копия ячейки по номеру (с нуля).
function Icons.cellData(index: number): string
	if not cellStrings then
		cellStrings = {}
		for i = 1, Index.parts do
			for _, s in require(IconData["Cells" .. i]) do table.insert(cellStrings, s) end
		end
	end
	return cellStrings[index + 1]
end

---------------------------------------------------------------- показ
local function cellOf(name: string): number
	local c = NAMES[name]
	if c then return c end
	if not warned[name] then
		warned[name] = true
		warn("Icons: нет значка «" .. tostring(name) .. "»")
	end
	return NAMES.question
end

-- картинка недоступна: эмодзи или первая буква имени поверх пустого ImageLabel
local function fallback(obj, cell: number)
	local t = obj:FindFirstChild("Fallback")
	if not t then
		t = Instance.new("TextLabel")
		t.Name = "Fallback"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.TextScaled = true
		t.FontFace = Theme.font.bold
		t.ZIndex = obj.ZIndex
		t.Parent = obj
	end
	local e = Index.emoji[cell + 1]
	if not e or e == "" then e = string.upper(string.sub(obj:GetAttribute("Icon") or "?", 1, 1)) end
	t.Text = e
	t.TextColor3 = obj.ImageColor3
	t.TextTransparency = obj.ImageTransparency
end

local function show(obj)
	local cell = obj:GetAttribute("Cell")
	local atlas = images[cell // PER + 1]
	if not atlas then
		pending[obj] = true
		return
	end
	pending[obj] = nil
	if atlas.failed then
		fallback(obj, cell)
		return
	end
	local old = obj:FindFirstChild("Fallback")
	if old then old:Destroy() end
	if atlas.id then
		if obj.Image ~= atlas.id then obj.Image = atlas.id end
	elseif not pcall(function() obj.ImageContent = atlas.content end) then
		fallback(obj, cell)
	end
end

local function publish(a: number, value)
	images[a] = value
	for obj in table.clone(pending) do
		if (obj:GetAttribute("Cell") // PER + 1) == a then show(obj) end
	end
end

local function unpackAtlas(a: number)
	local ok, img = pcall(function() return AssetService:CreateEditableImage({ Size = Vector2.new(CELL * COLS, CELL * COLS) }) end)
	if not ok or not img then
		publish(a, { failed = true })
		return
	end
	local buf = buffer.create(CELL * CELL * 4)
	local size = Vector2.new(CELL, CELL)
	local t0, n = os.clock(), 0
	local done, err = pcall(function()
		for i = (a - 1) * PER, math.min(a * PER, Index.count) - 1 do
			local s = i % PER
			img:WritePixelsBuffer(Vector2.new(s % COLS * CELL, s // COLS * CELL), size, Icons.decode(Icons.cellData(i), buf))
			n += 1
			if n >= BATCH or os.clock() - t0 > BUDGET then
				task.wait()
				t0, n = os.clock(), 0
			end
		end
	end)
	local made, content = pcall(function() return Content.fromObject(img) end)
	if not done or not made then
		warn("Icons: не удалось распаковать значки: " .. tostring(if done then content else err))
		publish(a, { failed = true })
		return
	end
	publish(a, { content = content, image = img })
end

local function start()
	local ids = {}
	for id in string.gmatch(Config.ICON_ATLAS or "", "[^,%s]+") do table.insert(ids, id) end
	for a = 1, ATLASES do
		if ids[a] then publish(a, { id = ids[a] }) else unpackAtlas(a) end
	end
	cellStrings = nil
	Icons.ready = true
	for _, fn in waiting do task.spawn(fn) end
	table.clear(waiting)
end

--- Вызвать fn, когда все картинки готовы (или заменены запасными знаками).
function Icons.whenReady(fn)
	if Icons.ready then task.spawn(fn) else table.insert(waiting, fn) end
end

function Icons.has(name: string): boolean return NAMES[name] ~= nil end

--- Сменить значок (и цвет) у созданного Icons.new.
function Icons.set(obj, name: string, color)
	local cell = cellOf(name)
	local s = cell % PER
	obj:SetAttribute("Icon", name)
	obj:SetAttribute("Cell", cell)
	if color then obj.ImageColor3 = Theme.color(color) end
	obj.ImageRectOffset = Vector2.new(s % COLS * CELL, s // COLS * CELL)
	obj.ImageRectSize = Vector2.new(CELL, CELL)
	show(obj)
end

function Icons.new(parent, name: string, o)
	o = o or {}
	local i = Instance.new("ImageLabel")
	i.Name = "Icon"
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	local size = o.size or 24
	i.Size = if type(size) == "number" then UDim2.fromOffset(size, size) else size
	if o.a then
		local an = if type(o.a) == "string" then ANCHOR[o.a] else o.a
		i.AnchorPoint = an
		if not o.p then i.Position = UDim2.fromScale(an.X, an.Y) end
	end
	if o.p then i.Position = o.p end
	if o.z then i.ZIndex = o.z end
	if o.o then i.LayoutOrder = o.o end
	i.ImageColor3 = Theme.color(o.color or "text")
	if o.tr then i.ImageTransparency = o.tr end
	i.ScaleType = Enum.ScaleType.Fit
	Icons.set(i, name)
	i.Parent = parent
	return i
end

task.spawn(start)
return Icons
