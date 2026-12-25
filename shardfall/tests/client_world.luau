--!nocheck
-- Открытый мир на клиенте: все места и регионы, природа, жители, точки, события, утечки. lune run tests/client_world
local T = require("./lib")
local M = T.M
T.start()
local Svc, Data, Layout, Quests = T.Svc, T.Data, T.Layout, T.Quests
local V, CF = M.server.env.Vector3.new, M.server.env.CFrame
local c = T.client("Walker", 611, "mage", { lvl = 60 })
local C, p = c.Ctl, c.p
local ws, Lighting = M.game:GetService("Workspace"), M.game:GetService("Lighting")
local function mod(name) return c:run(function() return M.require(c.ctx, p.PlayerScripts.Client.World[name]) end) end
local Here, Spots, Folk, Green, Sky, Weather, Height = mod("Here"), mod("Spots"), mod("Folk"), mod("Green"), mod("Sky"), mod("Weather"), mod("Height")
local WorldMap = T.req(T.RS.Shared.Game.WorldMap)

-- камера идёт за героем, как в игре: сверху и сзади
local function run(sec)
	local n = math.ceil(sec * 30)
	for _ = 1, n do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local at = root.Position
			c:run(function() ws.CurrentCamera.CFrame = CF.lookAt(at + V(0, 34, 30), at) end)
		end
		M.step(1 / 30)
	end
end
local function go(x, z, sec)
	T.srv(function() Svc.Hero.move(c.h, c.h.space, x, z) end)
	run(sec or 0.6)
end
local function count(name) local f = ws.Local:FindFirstChild(name) return f and #f:GetChildren() or 0 end
local function press(sec)
	c:run(function() C.Interact.press(true) end)
	run(sec or 0.1)
	c:run(function() C.Interact.press(false) end)
	run(0.5)
end
local function cur() local e = C.Interact.cur return e and e.id end
c:admin("god")

---------------------------------------------------------------- город
run(3)
T.ok(C.World.region == "town" and C.World.place == "hearth", "герой в городе", C.World.region)
T.ok(count("Folk") >= 9, "жители города на месте", count("Folk"))
T.ok(Green.done and count("Green") > 20, "природа поставлена", count("Green"))
T.ok(Spots.find("wp:hearth").st == "on", "камень города открыт", Spots.find("wp:hearth").st)
T.ok(Lighting.ClockTime > 15 and Lighting.ClockTime < 17, "свет города", Lighting.ClockTime)
for _, n in { "Atmosphere", "Sky", "ColorCorrectionEffect", "BloomEffect", "SunRaysEffect" } do T.ok(Lighting:FindFirstChildOfClass(n), "есть " .. n) end
-- разговоры со всеми жителями
for _, n in Data.list.npcs do
	local x, z = Quests.npcPos(n.id)
	go(x + 4, z + 3, 1.2)
	local q = C.World.npc(n.id)
	T.ok(q and q.model, "житель виден: " .. n.id)
	T.ok(cur() == "npc:" .. n.id, "можно поговорить: " .. n.id, cur())
	press()
	c:run(function() C.Win.closeAll() end)
end
-- поворот к герою
local x, z = Quests.npcPos("mira")
go(x + 6, z, 2)
local yaw = C.World.npc("mira").yaw
T.ok(math.abs((yaw - math.atan2(-6, 0) + math.pi) % (2 * math.pi) - math.pi) < 0.4, "Мира повернулась к герою", yaw)

---------------------------------------------------------------- все места
local regions = {}
for _, q in Data.list.places do
	c:admin("tp " .. q.id)
	run(1.6)
	regions[C.World.region or "?"] = true
	T.ok(C.World.region == q.region, "регион места " .. q.id, C.World.region)
	T.ok(C.World.place == q.id, "место " .. q.id, C.World.place)
	T.ok(Green.done, "природа достроена у " .. q.id)
	if #M.errors > 0 then break end
end
local nr = 0
for _ in regions do nr += 1 end
T.ok(nr == 7, "обошли все регионы", nr)
T.ok(Weather.id == "isles" or Data.regions[Weather.id], "погода идёт за регионом", Weather.id)

---------------------------------------------------------------- точки
local kinds = {}
for _, s in Spots.all() do kinds[s.kind] = (kinds[s.kind] or 0) + 1 end
for k, v in kinds do print("точек " .. k .. ": " .. v) end
for id, qs in Data.quests do
	for _, step in qs.steps do for _, g in step do if type(g) == "table" and g[1] == "touch" then T.ok(Spots.find("touch:" .. g[2]) or Spots.find("rest:" .. g[2]), "есть точка дела " .. id, g[2]) end end end
end
for _, s in table.clone(Spots.all()) do
	if s.kind == "wp" then
		go(s.x + 5, s.z, 1.2)
		T.ok(s.st == "on", "камень открылся " .. s.id, s.st)
		T.ok(cur() == s.key, "камень предлагает путь " .. s.id, cur())
	elseif s.kind == "gate" then
		go(s.x, s.z + 6, 0.8)
		T.ok(cur() == s.key, "вход предлагается " .. s.id, cur())
		press()
		c:run(function() C.Win.closeAll() end)
	elseif s.kind == "secret" then
		go(s.x + 3, s.z + 3, 1)
		T.ok(cur() == s.key, "тайник предлагается " .. s.id, cur())
		press(0.9)
		T.ok(s.st == "open" and C.State.char.world.secrets[s.id], "тайник открыт " .. s.id, s.st)
		run(0.4)
		T.ok((cur() == s.key) == (s.sec.kind == "lore"), "после открытия " .. s.id, cur())
	end
end
-- жилы: собрать, увидеть пустую, дождаться новой
local done = {}
for _, s in Spots.all() do
	if s.kind == "node" and not done[s.node.mat .. s.node.k] then
		done[s.node.mat .. s.node.k] = true
		go(s.x + 3, s.z + 2, 1)
		T.ok(cur() == s.key, "жила предлагается " .. s.node.mat, cur())
		press(1.1)
		T.ok(s.st == "empty", "жила опустела " .. s.node.mat, s.st)
		T.ok(cur() ~= s.key, "пустую не предлагаем", cur())
	end
end
-- дело по заданию
T.srv(function()
	local q = { st = 1, p = {} }
	for id, d in Data.quests do for i, step in d.steps do for _, g in step do if type(g) == "table" and g[1] == "touch" and g[2] == "mossford" then q.st = i c.h.P:set("char/quests/active/" .. id, q) end end end end
end)
local s = Spots.find("touch:mossford")
go(s.x + 3, s.z + 1, 1.6)
T.ok(s.o ~= nil, "предмет задания появился")
T.ok(cur() == s.key, "дело предлагается", cur())
press(1.2)
run(0.6)
T.ok(s.o == nil, "сделано — предмет убран")
-- костёр у источников
s = Spots.find("rest:hot_springs")
go(s.x + 4, s.z, 1.4)
-- у костра отдыхают только вне боя
for _ = 1, 20 do
	c:admin("kill")
	run(0.5)
	if not T.srv(function() return Svc.Hero.fighting(c.h) end) then break end
end
T.srv(function() c.h.hp = 5 end)
T.ok(cur() == s.key, "у костра можно отдохнуть", cur())
press(1)
T.ok(c.h.hp > c.h.maxHp * 0.9, "отдых лечит", c.h.hp)

---------------------------------------------------------------- события
s = Spots.find("altar:elder_oak")
c:admin("bag sigil_boss 1")
go(s.x + 4, s.z + 2, 1.4)
T.ok(cur() == s.key, "алтарь предлагает призыв", cur())
press(1.8)
T.ok(C.World.events.boss ~= nil and Spots.find("boss:boss"), "босс разбужен")
run(1)
T.ok(Spots.find("boss:boss") and Spots.find("boss:boss").label, "столб света над боссом")
c:admin("kill")
run(1)
c:admin("tp hermit")
run(0.5)
c:admin("rift")
run(1)
T.ok(C.World.events.rift ~= nil and Spots.find("rift:rift") and Spots.find("rift:rift").o, "разлом виден")
local fogBefore = Lighting:FindFirstChildOfClass("Atmosphere").Color
c:admin("eclipse")
run(7)
T.ok(Lighting.ClockTime > 18 and Lighting.Brightness < 1.1, "затмение темнит мир", `{Lighting.ClockTime} {Lighting.Brightness}`)
T.ok(Lighting:FindFirstChildOfClass("Atmosphere").Color ~= fogBefore, "дымка сменила цвет")
T.srv(function() Svc.World.eclipseEnd = 0 end)
run(8)
T.ok(Lighting.ClockTime < 12, "солнце вернулось", Lighting.ClockTime)
-- съёмочный свет
c:run(function() C.World.mood({ clock = 3, fog = "ff0000" }, 0.2) end)
run(0.5)
T.ok(math.abs(Lighting.ClockTime - 3) < 0.1, "mood меняет свет", Lighting.ClockTime)
c:run(function() C.World.mood(nil, 0.2) end)
run(0.5)
T.ok(Lighting.ClockTime > 9, "mood снят", Lighting.ClockTime)
-- портал возврата
c:run(function() C.Net.call("World.travel", "hearth") end)
T.srv(function() c.h.portal = { x = 90, z = 700, till = Svc.Clock.now + 200 } M.exec(M.server, function() T.req(T.RS.Shared.Core.Net).fire(p, "Portal", c.h.portal) end) end)
c:admin("tp hearth")
s = Spots.find("back:back")
T.ok(s, "портал возврата есть")
if s then
	go(s.x, s.z - 4, 1.4)
	T.ok(cur() == s.key, "портал зовёт обратно", cur())
	press()
	run(0.6)
	local r = p.Character.HumanoidRootPart.Position
	T.ok((r - V(90, r.Y, 700)).Magnitude < 40, "вернулись порталом", tostring(r))
end

---------------------------------------------------------------- утечки
local function tour()
	for _, id in { "hearth", "whisper_glade", "mossford", "dead_oasis", "hot_springs", "last_smith", "star_bridge", "hearth" } do
		c:admin("tp " .. id)
		run(1.4)
	end
	run(2)
end
local function census()
	local out = {}
	for _, f in ws.Local:GetChildren() do out[f.Name] = #f:GetDescendants() end
	out.gui, out.all = #p.PlayerGui:GetDescendants(), M.instanceCount
	return out
end
tour()
local a, ga = census(), Green.count
tour()
tour()
local b = census()
-- только своё: у соседей (эффекты, таблички, существа) свои запасы и свои проверки
for _, k in { "Green", "Folk", "Spots", "Weather", "Interact", "Level" } do T.ok((b[k] or 0) - (a[k] or 0) < 45, "экземпляры не копятся: " .. k, `{a[k]} → {b[k]}`) end
T.ok(Green.count - ga < 40, "запас природы не растёт", Green.count - ga)
print("экземпляров " .. M.instanceCount .. ", деталей природы в запасе " .. Green.count)
-- быстрый бег по лесу: 24 студа в секунду
c:admin("tp whisper_glade")
run(1)
for i = 1, 40 do go(-230 + i * 12, 470 + i * 6, 0.1) end
T.ok(Green.done, "на бегу природа успевает")
T.ok(count("Trunks") > 3, "у стволов есть столкновения", count("Trunks"))
-- высота земли
local bad = 0
for i = 1, 400 do
	local x, z = math.sin(i * 1.7) * 900, math.cos(i * 2.3) * 700
	local h = WorldMap.height(x, z)
	local g = c:run(function() return C.World.ground(x, z) end)
	if h and math.abs(g - h) > 4 then bad += 1 end
end
T.ok(bad < 14, "ground близко к формуле", bad)
-- постройка между камерой и героем тает, подвижные детали качаются, за спиной всё возвращается
do
	go(0, 175, 1)
	local at = p.Character.HumanoidRootPart.Position
	local m = T.srv(function()
		local E = M.server.env
		local model = E.Instance.new("Model")
		local function part(name, x, y, z, sx, sy, sz)
			local q = E.Instance.new("Part")
			q.Name, q.Size, q.CFrame, q.Anchored, q.Parent = name, E.Vector3.new(sx, sy, sz), E.CFrame.new(at.X + x, at.Y + y, at.Z + z), true, model
			return q
		end
		part("Wall", 0, 12, 14, 24, 30, 3)
		part("Float", 4, 30, 14, 2, 2, 2)
		model:AddTag("Fade")
		model:AddTag("Alive")
		model.Parent = E.workspace
		return model
	end)
	run(1.5)
	T.ok(m.Wall.LocalTransparencyModifier > 0.6, "стена перед героем тает", m.Wall.LocalTransparencyModifier)
	local y0, moved = m.Float.Position.Y, 0
	for _ = 1, 20 do
		run(0.1)
		moved = math.max(moved, math.abs(m.Float.Position.Y - y0))
	end
	T.ok(moved > 0.03, "подвижная деталь качается", moved)
	go(70, 175, 2)
	T.ok(m.Wall.LocalTransparencyModifier < 0.05, "стена снова видна", m.Wall.LocalTransparencyModifier)
	m:Destroy()
	run(0.5)
end
T.finish("client_world")
