--!nocheck
-- Подземелья на клиенте: все девять загрузить, осмотреть предметы, пройти командой win, забрать награду, выйти; утечки и время готовности. lune run tests/client_dungeon
local T = require("./lib")
local M = T.M
T.start()
local Svc, Data = T.Svc, T.Data
local V, CF = M.server.env.Vector3.new, M.server.env.CFrame
local c = T.client("Delver", 712, "mage", { lvl = 80 })
local C, p = c.Ctl, c.p
local ws, Lighting = M.game:GetService("Workspace"), M.game:GetService("Lighting")
local D = C.Dungeon
local function run(sec)
	for _ = 1, math.ceil(sec * 30) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local at = root.Position
			c:run(function() ws.CurrentCamera.CFrame = CF.lookAt(at + V(0, 36, 28), at) end)
		end
		M.step(1 / 30)
	end
end
local function until_(f, sec)
	local t = M.now
	while M.now - t < sec do
		if f() then return true end
		run(1 / 30)
	end
	return f()
end
local function cur() local e = C.Interact.cur return e and e.id end
local function press(sec)
	c:run(function() C.Interact.press(true) end)
	run(sec or 0.1)
	c:run(function() C.Interact.press(false) end)
	run(0.4)
end
local function inst() return c.h and c.h.space and c.h.space.dungeon or T.srv(function() for _, I in Svc.Dungeon.list or {} do if I.heroes[p] then return I end end end) end
local function to(x, z, sec)
	local i = D.info
	T.srv(function() Svc.Hero.move(c.h, c.h.space, i.ox + x, i.oz + z) end)
	run(sec or 0.7)
end
local function level() local f = ws.Local:FindFirstChild("Level") return f and #f:GetDescendants() or 0 end
c:admin("god")
run(1)
local function census()
	local out, sum = {}, 0
	for _, f in ws.Local:GetChildren() do out[f.Name] = #f:GetDescendants() sum += out[f.Name] end
	out.gui = #p.PlayerGui:GetDescendants()
	-- всё, что существует, но ни к чему не прикреплено: сюда попали бы забытые зоны
	out.loose = M.instanceCount - #M.game:GetDescendants()
	return out
end
local base, first = M.instanceCount, census()
-- зёрна, где есть все виды комнат: руны, жаровни, проклятия, хранилища, тайники
local SEED = { burrows = 2, mine = 5, crypt = 13, tomb = 14, forge = 55 }
T.srv(function()
	local create = Svc.Dungeon.create
	Svc.Dungeon.create = function(id, o, size)
		o.seed = SEED[id]
		return create(id, o, size)
	end
end)

local seen = {}
local function tour(cmd, id, look)
	local t0 = M.now
	c:admin(cmd)
	T.ok(until_(function() return D.info ~= nil end, 12), id .. ": вошли")
	if not D.info then return end
	local wait = M.now - t0
	T.ok(wait < 8, id .. ": готовность вовремя", wait)
	run(1.2)
	local I = D.info
	T.ok(I.id == id, id .. ": то самое подземелье", I.id)
	T.ok(D.room and D.room.kind == "start", id .. ": герой в первой комнате", D.room and D.room.kind)
	T.ok(p.Character.HumanoidRootPart.Position.Y > 999, id .. ": стоит на полу")
	T.ok(Lighting.FogEnd < 400 and not Lighting:FindFirstChildOfClass("Atmosphere"), id .. ": свет подземелья", Lighting.FogEnd)
	T.ok(D.height(I.ox, I.oz) == 1000 and c:run(function() return C.World.ground(I.ox + 5, I.oz + 5) end) == 1000, id .. ": высота пола")
	local on = 0
	for _, z in D.view.zones do if z.on then on += 1 end end
	T.ok(on > 0 and on < #D.view.zones or #D.view.zones < 6, id .. ": дальние зоны спрятаны", `{on} из {#D.view.zones}`)
	T.ok(D.time() < 30, id .. ": время идёт", D.time())
	for _, d in D.plan.objs do seen[d.t] = (seen[d.t] or 0) + 1 end
	if look then look(I) end
	-- закрытые ворота держат, открытые пускают
	c:admin("win")
	run(0.6)
	T.ok(D.boss ~= nil, id .. ": показ босса")
	T.ok(until_(function() return D.info and D.info.state == "done" end, 14), id .. ": пройдено", D.info and D.info.state)
	run(3)
	local r = D.plan.rooms[D.plan.bossRoom]
	c:run(function() C.Win.closeAll() end)
	for g in D.plan.gates do if not D.plan.gates[g].secret and not D.plan.gates[g].vault then T.ok(D.open[g], id .. ": ворота открыты", g) end end
	to(r.x, r.z + 9)
	T.ok(cur() == "dg:reward", id .. ": награда предлагается", cur())
	press(0.8)
	T.ok(cur() ~= "dg:reward", id .. ": награда взята", cur())
	to(r.x, r.z - 12)
	T.ok(cur() == "dg:home", id .. ": портал домой", cur())
	press(0.9)
	T.ok(until_(function() return D.info == nil end, 5), id .. ": вышли")
	run(1)
	T.ok(level() == 0, id .. ": уровень убран", level())
	T.ok(Lighting.FogEnd > 1000 and Lighting:FindFirstChildOfClass("Atmosphere"), id .. ": свет мира вернулся")
	T.ok(p.Character.HumanoidRootPart.Position.X < 6000, id .. ": герой в мире")
end

--- Осмотр: каждый предмет предлагается, если доступен, и меняет состояние.
local function look(I)
	for _, d in table.clone(D.plan.objs) do
		if d.t == "rune" or d.t == "break" then continue end
		if D.info == nil then return end
		c:admin("kill")
		to(d.x, d.z + 5, 0.9)
		local st = D.info.objs[d.id]
		if d.t == "exit" then T.ok(cur() == "dg:" .. d.id, "выход предлагается", cur())
		elseif d.t == "chest" and st ~= "open" then
			T.ok(cur() == "dg:" .. d.id, "сундук предлагается " .. tostring(st), cur())
			if st == "ready" then
				press()
				T.ok(D.info.objs[d.id] == "open", "сундук открылся", D.info.objs[d.id])
			end
		elseif d.t == "shrine" and st == "ready" then
			T.ok(cur() == "dg:" .. d.id, "святилище предлагается", cur())
			press()
			local function modals()
				local n, root = 0, p.PlayerGui:FindFirstChild("Modal")
				for _, g in root and root:GetDescendants() or {} do if g:IsA("TextLabel") then n += 1 end end
				return n
			end
			T.ok(modals() > 0, "окно даров открылось")
			c:run(function() D.use(d.id, d.pick[2]) end)
			run(1)
			T.ok(modals() == 0, "окно даров закрылось", modals())
			T.ok(D.info.objs[d.id] == "used", "дар выбран", D.info.objs[d.id])
		elseif d.t == "camp" then T.ok(cur() == "dg:" .. d.id, "привал предлагается", cur())
		elseif d.t == "cursed" and st == "ready" then
			T.ok(cur() == "dg:" .. d.id, "проклятый сундук предлагается", cur())
			press(1.4)
			T.ok(D.curse and D.curse.of == 3, "волны пошли", D.curse and D.curse.of)
			for _ = 1, 40 do
				if not D.curse then break end
				c:admin("kill")
				run(1)
			end
			T.ok(D.curse == nil, "волны кончились")
		end
	end
	for _, r in D.plan.rooms do
		if r.puzzle == "simon" then
			-- смотрим показ и повторяем, ряд растёт с трёх до полного
			c:admin("kill")
			to(r.x, r.z, 1.3 + 1 + 3 * 0.65 + 0.5)
			for n = 3, #r.seq do
				for i = 1, n do
					for _, d in D.plan.objs do
						if d.t == "rune" and d.room == r.id and d.i == r.seq[i] then to(d.x, d.z, 0.3) end
					end
					to(r.x, r.z, 0.25)
				end
				run(1.4 + 1 + (n + 1) * 0.65 + 0.6)
			end
			for _, d in D.plan.objs do if d.room == r.id and d.t == "chest" then T.ok(D.info.objs[d.id] == "ready", "руны открыли сундук", D.info.objs[d.id]) seen.simon = true end end
		elseif r.puzzle == "braziers" then
			c:admin("kill")
			to(r.x, r.z, 0.5)
			local all = {}
			for _, d in D.plan.objs do if d.t == "brazier" and d.room == r.id then table.insert(all, d) end end
			for _, d in all do
				to(d.x, d.z + 3, 0.5)
				T.ok(cur() == "dg:" .. d.id, "жаровня предлагается", cur())
				press()
				T.ok(D.info.objs[d.id] == "lit", "жаровня горит", D.info.objs[d.id])
			end
			run(10)
			for _, d in all do T.ok(D.info.objs[d.id] == "lit", "жаровни больше не гаснут", D.info.objs[d.id]) end
			seen.braziers = true
		end
	end
	for _, g in D.plan.gates do
		if g.vault then
			c:admin("bag key_vault 1")
			to(g.x, g.z, 0.6)
			T.ok(cur() == "dg:gate" .. g.id, "хранилище предлагается", cur())
			press(0.9)
			T.ok(D.open[g.id], "хранилище открыто")
			seen.vault = true
		elseif g.secret then
			-- слабую стену ломают ударами
			to(g.x, g.z, 0.5)
			T.srv(function() for _, I in Svc.Dungeon.list do for _, m in I.space.actors do if m.def and m.def.id == "weak_wall" then Svc.Mobs.die(m, c.h) end end end end)
			run(0.6)
			if D.open[g.id] then seen.secret = true end
		end
	end
	-- ходим по комнатам: зоны включаются, стены гаснут, комната узнаётся
	for _, r in D.plan.rooms do
		if r.kind ~= "boss" and r.kind ~= "waves" then
			to(r.x + 7, r.z + 5, 0.5)
			T.ok(D.room and D.room.id == r.id, "комната узнана " .. r.kind, D.room and D.room.id)
			T.ok(D.seen[r.id], "комната отмечена")
		end
	end
end

for i, id in { "burrows", "mine", "crypt", "tomb", "citadel", "forge", "voidcitadel" } do
	c:admin("unlock")
	tour(`dungeon {id} 1`, id, if SEED[id] then look else nil)
	if #M.errors > 0 then break end
end
if #M.errors == 0 then
	tour("abyss 1", "abyss")
	-- следующая глубина сразу после победы: старый уровень убирается, новый на его месте
	c:admin("abyss 1")
	until_(function() return D.info ~= nil end, 10)
	c:admin("win")
	T.ok(until_(function() return D.info.state == "done" end, 14), "бездна пройдена")
	local old = D.info.inst
	run(1)
	c:run(function() C.Net.call("Dungeon.next") end)
	T.ok(until_(function() return D.info and D.info.inst ~= old end, 10), "следующая глубина", D.info and D.info.tier)
	run(1.5)
	T.ok(D.info.tier == 2 and #ws.Local.Level:GetChildren() == 1, "уровень один", #ws.Local.Level:GetChildren())
	T.ok(D.room and D.room.kind == "start" and D.info.state == "run", "начали заново", D.room and D.room.kind)
	-- редкие события: охотник, жизни, поражение
	local Net = M.require(M.server, M.game:GetService("ReplicatedStorage").Shared.Core.Net)
	local function fire(...)
		local a = table.pack(...)
		T.srv(function() Net.fire(p, "Dg", table.unpack(a, 1, a.n)) end)
		run(0.4)
	end
	fire("hunter")
	fire("lives", 1, 712)
	T.ok(D.info.lives == 1, "жизни обновились", D.info.lives)
	fire("fail", "time")
	T.ok(D.info.state == "fail", "поражение", D.info.state)
	run(2)
	T.srv(function() Svc.Dungeon.out(c.h, "fail") end)
	run(1.5)
	T.ok(D.info == nil and level() == 0, "после поражения чисто", level())
	tour("trial", "trial")
end
local list = {}
for k, v in seen do table.insert(list, k .. "×" .. tostring(v)) end
print("встретились: " .. table.concat(list, " "))
for _, k in { "simon", "braziers", "vault", "secret", "cursed", "shrine", "camp" } do T.ok(seen[k], "в обходе был вид " .. k) end
-- выход посреди загрузки и выбор героя изнутри
c:admin("dungeon burrows 1")
run(0.02)
until_(function() return D.info ~= nil end, 10)
run(1)
T.srv(function() Svc.Dungeon.out(c.h, "left") end)
run(1.2)
T.ok(D.info == nil and level() == 0, "вышли через сервер", level())
run(3)
print("экземпляров было " .. base .. ", стало " .. M.instanceCount)
local last = census()
for k, v in last do if math.abs(v - (first[k] or 0)) > 60 then print(`  {k}: {first[k] or 0} → {v}`) end end
for _, k in { "Level", "Interact", "Spots", "Folk", "Weather" } do T.ok((last[k] or 0) - (first[k] or 0) < 150, "не копится " .. k, `{first[k]} → {last[k]}`) end
T.finish("client_dungeon")
