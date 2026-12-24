-- Рельеф открытого мира и запечённые постройки: воксели совпадают с картой, земля появляется раньше героя, ничего не строится дважды, запечённое место не трогаем, assets/World.rbxm свежий.
local T = require("./lib")
local M, ok = T.M, T.ok
local game = M.game
M.withGround, M.withWorld, M.realClock = true, true, true
local ws = game:GetService("Workspace")
local ter = ws.Terrain

-- учёт записей: какие участки построены и не построен ли какой-то дважды
local wrote, twice, writes = {}, 0, 0
M.onVoxels = function(region)
	local p = region.CFrame.Position
	if p.Y < -300 then return end -- замеры поправки глубоко под картой
	local k = `{p.X},{p.Z}`
	if wrote[k] then twice += 1 end
	wrote[k] = true
	writes += 1
end
local function reset() wrote, twice, writes = {}, 0, 0 end
local function areaOf(x, z) return `{(x + 1536) // 64 * 64 - 1536 + 32},{(z + 1024) // 64 * 64 - 1024 + 32}` end

---------------------------------------------------------------- сервер на незапечённом месте
T.start()
local Svc, S = T.Svc, T.RS.Shared
local Map, Relief = T.req(S.Game.WorldMap), T.req(S.Game.Ground)
local places = T.Data.list.places
local function top(x, z) return ter._hf(x, z, true) end
--- Доля точек вокруг (x, z), где рельеф уже есть и совпадает с картой.
local function covered(x, z, r)
	local n, good, first = 0, 0, nil
	for dx = -r, r, 12 do for dz = -r, r, 12 do
		if dx * dx + dz * dz <= r * r and math.abs(x + dx) < 1530 and math.abs(z + dz) < 1018 then
			local px, pz = (x + dx) // 4 * 4 + 2, (z + dz) // 4 * 4 + 2
			local h, t = Map.column(px, pz), top(px, pz)
			n += 1
			if (h == nil) == (t == nil) and (h == nil or math.abs(h - t) < 0.1) then good += 1 elseif not first then first = `{px},{pz}: карта {h}, рельеф {t}` end
		end
	end end
	return good == n, `{good} из {n}; {first}`
end
ok(Svc.Ground and not Svc.Ground.done(), "мир строится в фоне, а не задерживает запуск")
ok(covered(0, 120, 215), "к запуску готов город с окрестностями", select(2, covered(0, 120, 215)))
ok(ter._paint and ter._paint.Grass and ter.Decoration, "краски и трава настроены")

-- каждая постановка героя в открытом мире: земля под ногами уже есть
local placed, early = 0, 0
local place = Svc.Hero.place
Svc.Hero.place = function(h, x, z, yaw)
	place(h, x, z, yaw)
	if h.space.kind == "world" then
		placed += 1
		local t = top(x, z)
		if (Map.column(x, z)) and not t then early += 1 end
	end
end
local a = T.join("Alice", 11, "warrior")
ok(a.h and placed > 0 and early == 0, "герой появился на готовой земле", `{placed} постановок, без земли {early}`)
local far = T.Data.places.jotun_throne
ok(not wrote[areaOf(far.x, far.z)] and not Svc.Ground.done(), "дальний край ещё не построен")
T.srv(function() Svc.Hero.move(a.h, Svc.Space.world, far.x, far.z) end)
ok(covered(far.x, far.z, 200), "телепорт: рельеф вокруг готов сразу", select(2, covered(far.x, far.z, 200)))
ok(early == 0 and not Svc.Ground.done(), "остальной мир ещё строится", early)
-- бюджет кадра: шаг фоновой постройки не должен занимать кадр целиком
local worst = 0
for _ = 1, 30 do
	local n = writes
	M.step(1 / 60)
	worst = math.max(worst, writes - n)
end
ok(worst > 0 and worst < 60, "за кадр строится немного", worst)
M.removePlayer(a.p)
M.run(0.2)
for _ = 1, 6000 do if Svc.Ground.done() then break end M.step(1 / 60) end
ok(Svc.Ground.done(), "мир достроен", Relief.progress())
ok(twice == 0, "ни один участок не построен дважды", twice)
local n0 = writes
T.srv(function()
	Relief.need(far.x, far.z, 230)
	Relief.build(3, 3)
	Svc.Ground.need(0, 120, 230)
end)
ok(writes == n0, "после готовности ничего не строится повторно", writes - n0)

---------------------------------------------------------------- участок целиком (Map.block) против одиночных столбов
local seen, off, skins = 0, 0, 0
for cx = 1, 47, 3 do for cz = 1, 31, 3 do
	local b = Map.block(cx, cz)
	for k = (cx * 7 + cz * 13) % 11, 255, 11 do
		local x, z = b.x0 + 2 + k % 16 * 4, b.z0 + 2 + k // 16 * 4
		local h, low = Map.column(x, z)
		local q = buffer.readf32(b.top, k * 4)
		seen += 1
		if (h == nil) ~= (q == Map.VOID) or h and (math.abs(h - q) > 0.01 or math.abs(low - buffer.readf32(b.bot, k * 4)) > 0.01) then off += 1 end
		if h then
			local s = (k * 37 % 20) / 10
			local m1, m2 = Map.surface(x, z, h, s)
			local q1, q2 = Map.blockSkin(b, x, z, h, s)
			if m1 ~= q1 or m2 ~= q2 then skins += 1 end
		end
	end
end end
ok(off == 0 and skins == 0, `участки считаются так же, как столбы ({seen} точек)`, `высоты {off}, материалы {skins}`)

---------------------------------------------------------------- воксели против карты
local pts, bad, worstH, holes, water, dry = 0, 0, 0, 0, 0, 0
for x = -1534, 1534, 16 do for z = -1022, 1022, 16 do
	local h, _, w = Map.column(x, z)
	local t = top(x, z)
	pts += 1
	if (h == nil) ~= (t == nil) then holes += 1
	elseif h then
		local d = math.abs(h - t)
		worstH = math.max(worstH, d)
		if d > 0.06 then bad += 1 end
		local l = ter._hf(x, z, false)
		if h < Map.SEA - 0.5 and math.abs(l - (Map.SEA - 0.4)) > 0.45 then water += 1 end
		if h > Map.SEA and l > h + 0.06 then dry += 1 end
	end
end end
ok(bad == 0, `высоты совпадают с картой ({pts} точек)`, `не совпало {bad}, худшее {worstH}`)
ok(holes == 0, "пустоты на своих местах", holes)
ok(water == 0 and dry == 0, "вода только там, где нужно, и на своём уровне", `{water} / {dry}`)
ok(ter._hf(1700, 0, false) ~= nil, "море продолжается за краем карты")

---------------------------------------------------------------- запекание владельцем: без служб, в режиме правки
local bake = game:GetService("ServerScriptService").Server.Bake
local studio = M.newContext("studio")
M.contexts.studio = nil
local function run() return M.exec(studio, function() return M.require(studio, bake)() end) end
ok(run() == false, "при запущенной игре запекание отказывается")
M.edit = true
reset()
ok(run() == true, "запекание прошло", table.concat(M.warnings, "; "))
local cells, areas = ter:CountCells(), writes
ok(twice == 0 and areas > 1500 and cells > 4e6, "построен весь рельеф", `{areas} участков, {cells} клеток`)
ok(type(ter:GetAttribute("GroundStamp")) == "string", "поставлен отпечаток")
reset()
ok(run() == true and ter:CountCells() == cells and writes == areas, "повторное запекание строит заново, а не поверх", `{ter:CountCells()} / {cells}`)
M.edit = false

-- новый сервер на запечённом месте: свежие модули, тот же Terrain
local function server(name)
	local ctx = M.newContext(name)
	M.contexts[name] = nil
	local svc = M.exec(ctx, function()
		local V = M.require(ctx, game:GetService("ServerScriptService").Server.Svc)
		V.Space = { world = { heroes = {} } }
		V.Ground = M.require(ctx, game:GetService("ServerScriptService").Server.Services.Ground)
		V.Ground.init()
		return V
	end)
	return svc, ctx
end
reset()
local v2, c2 = server("server2")
M.exec(c2, function() v2.Ground.need(0, 120, 230) v2.Ground.start() end)
ok(v2.Ground.done() and writes == 0 and ter:CountCells() == cells, "запечённое место не перестраивается", writes)
-- отпечаток другой карты: строим заново
local stamp = ter:GetAttribute("GroundStamp")
ok(Relief.same(stamp, Relief.stamp()), "отпечаток тот же, что у сервера")
ok(not Relief.same(stamp, (string.gsub(stamp, "^[^;]+", "1-7"))), "чужой отпечаток не подходит")
ter:SetAttribute("GroundStamp", (string.gsub(stamp, "^[^;]+", "1-7")))
reset()
M.warnings = {}
local v3 = server("server3")
ok(not v3.Ground.done() and writes > 20 and covered(0, 120, 200), "рельеф по старой карте строится заново", writes)
ok(string.find(table.concat(M.warnings, " "), "по старой карте", 1, true) ~= nil, "и об этом сказано в журнале", table.concat(M.warnings, "; "))

---------------------------------------------------------------- запечённые постройки
local world = ws:FindFirstChild("World")
local L = T.req(S.Models.Landmarks)
local miss, stale = {}, {}
for _, p in places do local f = world and world:FindFirstChild(p.id) if not f or #f:GetChildren() == 0 then table.insert(miss, p.id) end end
ok(world and #miss == 0 and #places == 44, "в World.rbxm есть все места", table.concat(miss, " "))
ok(world and world:FindFirstChild("Bridges") and world:FindFirstChild("Roadside") and #world:GetChildren() == #places + 2, "и мосты с дорогами", world and #world:GetChildren())
local function sum(f) -- подпись папки: сколько деталей и где они
	local n, s, k = 0, 0, 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			local q, z, c = d.Position, d.Size, d.Color
			n += 1
			s += q.X + q.Y * 3 + q.Z * 7
			k += z.X + z.Y * 3 + z.Z * 7 + (c.R + c.G * 2 + c.B * 3) * 5 + d.Transparency * 11
		end
	end
	return n, s, k
end
local parts, loose, unsafe, untagged = 0, 0, 0, 0 -- незакреплённых, ловящих лучи, без меток
M.exec(M.server, function()
	for _, s in L.sections() do
		local f = M.newRaw("Folder")
		for _, job in s.jobs do job(f) end
		local w = world:FindFirstChild(s.name)
		local n, a1, b1 = sum(f)
		local m, a2, b2 = sum(w)
		parts += m
		if n ~= m or math.abs(a1 - a2) > n * 0.02 + 0.5 or math.abs(b1 - b2) > n * 0.05 + 0.5 then table.insert(stale, `{s.name} {n}/{m}`) end
	end
end)
ok(#stale == 0, "World.rbxm собран из нынешних построек (если нет: lune run tools/bake_world)", table.concat(stale, ", "))
ok(parts > 8000 and parts < 40000, "деталей в мире в пределах нормы", parts)
local LIVE = { Float = true, Portal = true, Abyss = true, Lava = true, Pool = true, Cog = true }
for _, m in world:GetDescendants() do
	if m:IsA("BasePart") then
		if not m.Anchored then loose += 1 end
		if m.CanTouch or not m.CanCollide and m.CanQuery then unsafe += 1 end
	elseif m:IsA("Model") then
		local live = false
		for _, d in m:GetDescendants() do if LIVE[d.Name] or d:GetAttribute("Flicker") then live = true end end
		if live ~= m:HasTag("Alive") or (m:GetAttribute("Tall") == true) ~= m:HasTag("Fade") or m.ModelStreamingMode.Name ~= "Atomic" then untagged += 1 end
	end
end
ok(loose == 0 and unsafe == 0, "все детали закреплены, украшения не ловят касаний и лучей", `{loose} / {unsafe}`)
ok(untagged == 0, "метки Fade и Alive расставлены", untagged)

---------------------------------------------------------------- места без папки World: постройки собирает служба
world.Parent = nil
local v4, c4 = server("server4")
M.exec(c4, function() c4.env.task.spawn(v4.Ground.start) end)
for _ = 1, 4000 do
	local w = ws:FindFirstChild("World")
	if w and w:GetAttribute("Ready") then break end
	M.step(1 / 60)
end
local made = ws:FindFirstChild("World")
ok(made and made:GetAttribute("Ready") and #made:GetChildren() == #places + 2, "служба собрала постройки сама", made and #made:GetChildren())
ok(made and (sum(made)) == parts, "те же, что в файле", made and `{(sum(made))} / {parts}`)
T.finish("ground")
