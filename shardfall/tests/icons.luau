--!nocheck
-- Проверка значков: все имена из данных есть, встроенная копия совпадает с атласом, распаковка не тормозит. lune run tests/icons
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local M = require("../tools/sim/roblox")
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local Module = M.game:GetService("StarterPlayer").StarterPlayerScripts.Client.UI.Icons

local fails, checks = 0, 0
local function ok(cond, text, extra)
	checks += 1
	if not cond then
		fails += 1
		if fails <= 15 then print("  FAIL " .. text .. (if extra ~= nil then " → " .. tostring(extra) else "")) end
	end
end

--- Загрузить Icons в свежем окружении; atlas — значение Config.ICON_ATLAS.
local function load(atlas, noEditable)
	M.noEditable = noEditable
	local ctx = M.newContext("icons" .. checks .. tostring(noEditable) .. (atlas or ""))
	local Icons, Data, parent = M.exec(ctx, function()
		if atlas then M.require(ctx, RS.Shared.Config).ICON_ATLAS = atlas end
		local Icons = M.require(ctx, Module)
		return Icons, M.require(ctx, RS.Shared.Data), ctx.env.Instance.new("Frame")
	end)
	return Icons, Data, parent, ctx
end
local function wait(Icons)
	local frames = 0
	while not Icons.ready and frames < 600 do M.step(1 / 60) frames += 1 end
	ok(Icons.ready, "значки готовы")
	return frames
end

-- 1. встроенная копия
local t0 = os.clock()
local Icons, Data, parent, ctx = load(nil, false)
local early = M.exec(ctx, function() return Icons.new(parent, "bag", { size = 32, color = "gold", a = "c" }) end)
local frames = wait(Icons)
local spent = os.clock() - t0
ok(frames >= 5, "распаковка разложена по кадрам", frames)
ok(spent < 8, "распаковка укладывается по времени", spent)
ok(early.ImageContent ~= nil and early:FindFirstChild("Fallback") == nil, "значок, созданный до готовности, получил картинку", tostring(early.ImageContent) .. " " .. tostring(early:FindFirstChild("Fallback") and early.Fallback.Text) .. " " .. tostring(M.warnings[1]))
ok(early.ImageRectSize.X == 64 and early.Size.X.Offset == 32 and early.AnchorPoint.X == 0.5, "размер, привязка и вырезка")

-- 2. все имена из данных
local used, seen = {}, {}
local function walk(t, depth)
	if seen[t] or depth > 7 then return end
	seen[t] = true
	for k, v in t do
		local icon = type(k) == "string" and string.find(string.lower(k), "icon")
		if type(v) == "table" then
			if icon then for _, n in v do if type(n) == "string" then used[n] = true end end else walk(v, depth + 1) end
		elseif icon and type(v) == "string" and v ~= "" then used[v] = true end
	end
end
for _, l in Data.list do for _, v in l do walk(v, 0) end end
walk(Data, 0)
for _, k in Data.keystones do used[k[8]] = true end
local count = 0
for n in used do
	count += 1
	ok(Icons.has(n), "значок из данных", n)
end
ok(count > 200, "имена из данных собраны", count)
for _, s in Data.list.stats do ok(Icons.has("stat_" .. s.id), "значок характеристики", s.id) end
for _, c in Data.list.classes do ok(Icons.has("class_" .. c.id), "значок класса", c.id) end
for _, a in Data.list.ascendancies do ok(Icons.has("asc_" .. a.id), "значок подкласса", a.id) end
for n in string.gmatch("bag tree skills quests map guild party trade pets trophy bestiary settings shop stash anvil gem socket lock unlock salvage sort search plus minus cross check left right up down gold xp heart mana barrier shield sword str dex int vit armour evasion block crit aspd cspd walk regen leech cdr res_fire res_cold res_light res_void phys fire cold light void slot_main slot_off slot_helm slot_chest slot_gloves slot_boots slot_belt slot_cloak slot_amulet slot_ring slot_relic slot_flask poi_town poi_outpost poi_dungeon poi_shrine poi_boss poi_camp poi_ruin poi_secret poi_waypoint skull skull_elite skull_boss clock laurel crown star gift mouse_left mouse_right hand eye chat exit info warning question refresh link home sound music graphics keyboard language touch dodge interact menu mail friend ban edit filter list grid zoom_in zoom_out target dice potion anvil hammer scales book scroll key", "%S+") do
	ok(Icons.has(n), "значок интерфейса", n)
end

-- 3. set, неизвестное имя
M.exec(ctx, function() Icons.set(early, "map", "#ff0000") end)
ok(early:GetAttribute("Icon") == "map" and early.ImageColor3.R > 0.99 and early.ImageColor3.G < 0.01, "set меняет значок и цвет")
local before = #M.warnings
M.exec(ctx, function() Icons.set(early, "net_takogo") Icons.set(early, "net_takogo") end)
ok(#M.warnings == before + 1, "одно предупреждение о неизвестном имени", #M.warnings - before)
ok(not Icons.has("net_takogo") and #Icons.list > 500, "has и list")

-- 4. распаковка против атласа: каждая 7-я ячейка
local function readPng(path)
	local s = fs.readFile(path)
	local at, idat, w, h = 9, {}, 0, 0
	while at < #s do
		local len, kind = string.unpack(">I4c4", s, at)
		if kind == "IHDR" then w, h = string.unpack(">I4I4", s, at + 8) elseif kind == "IDAT" then table.insert(idat, string.sub(s, at + 8, at + 7 + len)) end
		at += len + 12
	end
	return serde.decompress("zlib", table.concat(idat)), w, h
end
local atlas, checked = {}, 0
local index = M.exec(ctx, function() return M.require(ctx, Module.Parent.IconData.Index) end)
for i = 0, index.count - 1, 7 do
	local a, cell = i // 256 + 1, i % 256
	if not atlas[a] then
		local raw, w, h = readPng(`assets/icons/icons_{a}.png`)
		ok(w == 1024 and h == 1024 and #raw == (1024 * 4 + 1) * 1024, "размер атласа " .. a)
		atlas[a] = raw
	end
	local buf = Icons.decode(Icons.cellData(i))
	local x0, y0 = cell % 16 * 64, cell // 16 * 64
	local worst, filled = 0, 0
	for y = 0, 63 do
		for x = 0, 63 do
			local alpha = string.byte(atlas[a], (y0 + y) * (1024 * 4 + 1) + 1 + (x0 + x) * 4 + 4)
			worst = math.max(worst, math.abs(alpha - buffer.readu8(buf, (y * 64 + x) * 4 + 3)))
			if alpha > 128 then filled += 1 end
		end
	end
	ok(worst <= 8 and filled > 50, "ячейка совпадает с атласом " .. i, `{worst} / {filled}`)
	checked += 1
end
for _, f in fs.readDir("src/client/UI/IconData") do ok(#fs.readFile("src/client/UI/IconData/" .. f) < 190000, "модуль не больше 190000 знаков", f) end

-- 5. без EditableImage — запасные знаки
local I2, _, p2, c2 = load(nil, true)
local o2 = M.exec(c2, function() return I2.new(p2, "lock") end)
wait(I2)
ok(o2:FindFirstChild("Fallback") and o2.Fallback.Text ~= "", "запасной знак в TextLabel")
M.noEditable = false

-- 6. атласы из Config.ICON_ATLAS
local I3, _, p3, c3 = load("rbxassetid://1,rbxassetid://2,rbxassetid://3", true)
wait(I3)
local o3 = M.exec(c3, function() return I3.new(p3, "bag") end)
ok(string.match(o3.Image, "^rbxassetid://%d$") and o3:FindFirstChild("Fallback") == nil, "картинка из загруженного атласа", o3.Image)

for _, e in M.errors do ok(false, "ошибка выполнения", e) end
print(`{if fails > 0 then "FAIL" else "PASS"} icons: проверок {checks}, не прошло {fails}; имён {#Icons.list}, сверено ячеек {checked}, распаковка {string.format("%.2f", spent)} с за {frames} кадров`)
process.exit(if fails > 0 then 1 else 0)
