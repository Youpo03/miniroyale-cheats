--!nocheck
--[[ Путь новичка: от заставки до конца первой главы — только руками игрока, без команд владельца.
Бот идёт туда, куда ведёт золотой знак, говорит с жителями в настоящем окне, дерётся мышью и клавишами, надевает добычу, вкладывает очки,
проходит «Гоблинские норы» и сдаёт задание. Длинные переходы — переносом: физики в имитации нет.
lune run tests/start [класс] — в конце дневник: когда и на каком уровне сдано каждое задание. ]]
local T = require("./lib")
T.start()
local M, Svc, Data = T.M, T.Svc, T.Data
local V3 = require("@lune/roblox").Vector3
local class = require("@lune/process").args[1] or "warrior"
local c = T.client("Новичок", 9301)
local Ctl, ctx, ws = c.Ctl, c.ctx, M.game:GetService("Workspace")
local State, Win = Ctl.State, Ctl.Win
local function top() return Win.top and Win.top.id end
T.ok(T.wait(function() return Ctl.Flow.state == "title" and top() == "title" end, 25), "заставка")
T.run(2.5)
T.ok(c:click("Начать путь"), "кнопка начала")
T.ok(T.wait(function() return top() == "create" end, 4), "создание героя")
T.run(0.6)
c:click(class, "create")
c:run(function() for _, d in Win.top.frame:GetDescendants() do if d:IsA("TextBox") then d.Text = "Искра" end end end)
c:click("Начать путь", "create")
T.ok(T.wait(function() return Ctl.Flow.state == "play" and Ctl.Hud.shown end, 25), "в мире")
-- земли в имитации нет, поэтому занавес ждёт её до конца срока
T.ok(T.wait(function() return not c.p.PlayerGui:FindFirstChild("Loading") end, 9), "занавес открылся")
T.run(0.5)
local h = Svc.Hero.of[c.p]
local t0 = M.now
local Q, Hero, Skill = T.Quests, Ctl.Hero, Ctl.Skill
local deaths = 0
local firstHit = nil
local function clock() local s = M.now - t0 return string.format("%d:%02d", s // 60, s % 60) end
local function note(t) print(`{clock()}  ур. {State.char.lvl}  {t}`) end
local function root() return c.p.Character and c.p.Character:FindFirstChild("HumanoidRootPart") end
local function pos() local r = root() if r then return r.Position.X, r.Position.Z end return h.x, h.z end
local function dist(x, z) local a, b = pos() return math.sqrt((a - x) ^ 2 + (b - z) ^ 2) end
local KEYS = { ["1"] = "One", ["2"] = "Two" }
local function tap(k) M.key(ctx, KEYS[k] or k, true) M.step(1 / 30) M.key(ctx, KEYS[k] or k, false) end
local mouse = false
local function hold(on)
	if mouse ~= on then
		mouse = on
		M.mouse(ctx, "MouseButton1", on)
	end
end
--- Перенос к точке: сервер ставит героя на проходимое место рядом.
local function jump(x, z, off)
	hold(false)
	T.srv(function()
		local sp = h.space
		for r = off or 0, 30, 3 do
			for k = 0, 11 do
				local X, Z = x + math.cos(k * math.pi / 6) * r, z + math.sin(k * math.pi / 6) * r
				if sp:cell(X, Z) == 1 and (r < 4 or sp:clear(X, Z, x, z)) then Svc.Hero.move(h, sp, X, Z) return end
			end
		end
		Svc.Hero.move(h, sp, x, z)
	end)
	T.run(0.7)
end
--- Шаг к точке своими ногами.
local function stride(x, z, stop)
	local a, b = pos()
	local dx, dz = x - a, z - b
	local d = math.sqrt(dx * dx + dz * dz)
	local r = root()
	if d <= stop or not r or not Hero.alive then return false end
	local hum = c.p.Character.Humanoid
	hum:Move(V3.new(dx / d, 0, dz / d))
	if not Hero.moving then r.CFrame += V3.new(dx / d, 0, dz / d) * math.min(d - stop + 0.1, hum.WalkSpeed / 30) end
	return true
end
local function still() if c.p.Character then c.p.Character.Humanoid:Move(V3.zero) end end
--- Ближайший враг, которого видит клиент.
local function foe(r)
	local x, z = pos()
	return c:run(function() return Ctl.Entities.near(x, z, r) end)
end
local function aim(e)
	local p = c:run(function() return ws.CurrentCamera:WorldToViewportPoint(V3.new(e.x, e.y + 2, e.z)) end)
	M.mouse(ctx, p.X, p.Y)
end
local function reachOf()
	local m = State.char.equip.main
	local b = m and T.Items.base(m)
	return if b and b.ranged then 26 else (b and b.range or 7) - 1.5
end
local reach = reachOf()
local turn = 0
--- Бой до условия; возвращает, выполнилось ли оно.
local dealt, fightT = 0, 0
T.srv(function()
	local old = Svc.Mobs.wasHit
	Svc.Mobs.wasHit = function(m, src, total)
		if src == h or src and src.owner == h then dealt += total end
		return old(m, src, total)
	end
end)
local function rise()
	T.wait(function() return top() == "death" end, 4)
	for _ = 1, 16 do
		if Hero.alive then break end
		T.run(1)
		c:click("Подняться", "death")
		T.run(0.4)
	end
	T.run(0.6)
end
local function fight(cond, sec, r)
	local t, lost = M.now, 0
	local drunk = 0
	while M.now - t < sec do
		if cond() then hold(false) still() return true end
		if not Hero.alive then
			hold(false)
			deaths += 1
			note("герой пал: " .. T.srv(function()
				local n, by = 0, {}
				for _, m in h.space:near(h.x, h.z, 70, 2) do
					if m.target == h and not m.dead then
						n += 1
						by[m.def.id] = (by[m.def.id] or 0) + 1
						by.lvl = math.max(by.lvl or 0, m.lvl)
					end
				end
				local o = {}
				for k, v in by do table.insert(o, `{k} {v}`) end
				return `врагов {n} ({table.concat(o, ", ")}) здоровье {h.maxHp} броня {math.floor(h.sheet.armour or 0)} бой {string.format("%.1f", M.now - t)} с, выпито {drunk}`
			end))
			rise()
			return false
		end
		local e = foe(r or 60)
		if not e then
			hold(false)
			still()
			lost += 1
			if lost > 45 then return cond() end
			M.step(1 / 30)
			continue
		end
		lost = 0
		local d = dist(e.x, e.z)
		turn += 1
		if d > reach + 3 then
			hold(false)
			local a, b = pos()
			if d > 34 or not T.srv(function() return h.space:clear(a, b, e.x, e.z) end) then jump(e.x, e.z, math.max(4, reach - 4)) else stride(e.x, e.z, reach) end
		else
			still()
			aim(e)
			hold(true)
			fightT += 1 / 30
			if not firstHit then firstHit = M.now - t0 end
			if turn % 20 == 0 then for i, k in { "Q", "E" } do if Skill.state(i).ok then tap(k) break end end end
		end
		if Hero.hp < Hero.maxHp * 0.5 and turn % 30 == 0 then drunk += 1 tap("1") end
		if Hero.mp < Hero.maxMp * 0.25 and turn % 30 == 15 then tap("2") end
		M.step(1 / 30)
	end
	hold(false)
	return cond()
end

---------------------------------------------------------------- между боями: вещи, очки, умения
local Sheet = T.Sheet
local function power(char) return Sheet.power(char) end
-- рост силы: урон основной атаки и умения против здоровья монстра того же уровня
local seenLvl = 0
local function growth()
	local char = State.char
	if char.lvl == seenLvl then return end
	seenLvl = char.lvl
	local SC = T.req(T.RS.Shared.Game.SkillCalc)
	local o = {}
	local main = State.char.equip.main
	if not T.ok(main ~= nil, "оружие в руках", `ур. {char.lvl}`) and not main then
		for k, it in h.char.equip do print("  надето", k, it.b, it.r, it.il) end
		for k, it in h.char.inv do print("  в рюкзаке", k, it.b, it.r, it.il) end
		for k, it in State.char.equip do print("  у клиента", k, it.b) end
		return
	end
	local basic = SC.basicFor(State.sheet())
	c:run(function()
		for _, id in { State.basic and State.basic() or basic, State.char.bar[1] } do
			local ok, k = pcall(State.calc, id)
			if ok and k then table.insert(o, `{id} {math.floor(SC.dps(k))}`) end
		end
	end)
	note(`сила: урон/с {table.concat(o, " / ")}, оружие {main.r}★{main.il}, жизнь {h.maxHp}; монстр: жизнь {math.floor(Data.Balance.mobLife(char.lvl))}, урон {string.format("%.1f", Data.Balance.mobDamage(char.lvl))}`)
end
local function tend()
	reach = reachOf()
	growth()
	-- надеть всё, что делает героя сильнее: окно «Герой», двойной щелчок по вещи
	local w
	for i = 1, 48 do
		local it = State.char.inv[tostring(i)]
		if it and T.Items.req(it).lvl <= State.char.lvl then
			local b = T.Items.base(it)
			local slot = if b.slot == "ring" then "ring1" elseif b.slot == "jewel" then nil else b.slot
			if slot and not (slot == "off" and T.Items.base(State.char.equip.main).hands == 2) then
				local cur = State.char.equip[slot]
				local ok = T.srv(function()
					local copy = T.copy(h.char)
					local before = power(copy)
					copy.equip[slot] = T.copy(it)
					local good, v = pcall(power, copy)
					return good and v > before * 1.01 or cur == nil
				end)
				if ok then
					w = w or c:open("bag")
					c:run(function() Ctl.quiet("Inv.equip", "inv/" .. i, slot) end)
					T.run(0.25)
				end
			end
		end
	end
	local char = State.char
	if char.attrPts > 0 then
		w = w or c:open("bag")
		local main, mv = "str", 0
		for k, v in Data.classes[class].attr do if v > mv then main, mv = k, v end end
		c:run(function() Ctl.quiet("Char.attr", main, State.char.attrPts) end)
		T.run(0.25)
	end
	if char.passivePts > 0 then
		c:open("tree")
		for _ = 1, 8 do
			if State.char.passivePts < 1 then break end
			local best
			c:run(function()
				local Tree = T.Tree
				for id in Tree.nodes do
					if Tree.canTake(State.char.passive, class, id) then best = id break end
				end
			end)
			if not best then break end
			c:run(function() Ctl.quiet("Tree.alloc", { best }) end)
			T.run(0.25)
		end
	end
	c:run(function() Win.closeAll() end)
end

---------------------------------------------------------------- разговор
local function dump(tag)
	local o = {}
	for _, d in Win.top and Win.top.frame:GetDescendants() or {} do if d:IsA("TextLabel") and d.Text ~= "" then table.insert(o, d.Text) end end
	print(tag, top(), Win.top and Win.top.busy, (table.concat(o, " | "):gsub("<[^>]+>", "")):sub(1, 700))
end
local function press(sec)
	c:run(function() Ctl.Interact.press(true) end)
	T.run(sec or 0.15)
	c:run(function() Ctl.Interact.press(false) end)
	T.run(0.4)
end
local function near(prefix, sec)
	return T.wait(function() local e = Ctl.Interact.cur return e and string.find(tostring(e.id), prefix, 1, true) ~= nil end, sec or 4)
end
local function talk(npc)
	local x, z = Q.npcPos(npc)
	if dist(x, z) > 60 then jump(x, z, 9) end
	for _ = 1, 240 do if dist(x, z) < 7 or not stride(x, z, 6) then break end M.step(1 / 30) end
	still()
	if not near(npc, 5) then
		local e = Ctl.Interact.cur
		T.ok(false, "табличка жителя", `{npc}: вместо него {e and e.id}, до жителя {string.format("%.1f", dist(x, z))}`)
	end
	press()
	if not T.wait(function() return Win.isOpen("dialog") end, 3) then T.ok(false, "разговор не открылся", npc) return end
	local did = 0
	for _ = 1, 6 do
		T.run(0.3)
		local f = Q.forNpc(State.char, npc)
		if f.turn[1] then
			local id = f.turn[1].id
			T.ok(T.wait(function() return c:find("q_" .. id, "dialog") end, 4), "задание в разговоре", id)
			c:click("q_" .. id, "dialog")
			T.ok(T.wait(function() return c:find("Сдать задание", "dialog") end, 4), "можно сдать", id)
			if not c:find("Сдать задание", "dialog") then dump("ждали сдачу " .. id) end
			T.ok(c:click("Сдать задание", "dialog"), "сдать", id)
			T.ok(T.wait(function() return State.char.quests.done[id] end, 4), "сдано", id)
			note(`сдано «{Data.quests[id].name.ru}»`)
			c:click("Дальше", "dialog")
			did += 1
		elseif f.take[1] and (f.take[1].kind == "story") then
			local id = f.take[1].id
			T.ok(T.wait(function() return c:find("q_" .. id, "dialog") end, 4), "новое задание в разговоре", id)
			c:click("q_" .. id, "dialog")
			T.ok(T.wait(function() return c:find("Берусь", "dialog") end, 4), "можно взять", id)
			T.ok(c:click("Берусь", "dialog"), "взять", id)
			T.ok(T.wait(function() return State.char.quests.active[id] end, 4), "взято", id)
			did += 1
		else break end
	end
	c:run(function() Win.closeAll() end)
	return did
end

---------------------------------------------------------------- подземелье
local function weapons()
	local now = power(h.char)
	local function line(where, it)
		local b = T.Items.base(it)
		if b.slot ~= "main" then return end
		local v = T.srv(function()
			local copy = T.copy(h.char)
			copy.equip.main = T.copy(it)
			if b.hands == 2 then copy.equip.off = nil end
			local ok, p = pcall(power, copy)
			return ok and p or tostring(p)
		end)
		print(string.format("   оружие %s: %s r%d il%d нужно ур.%d  урон/с %.1f  сила героя %s (сейчас %s)", where, it.b, it.r, it.il, T.Items.req(it).lvl, T.Items.computed(it).dps, tostring(v), tostring(now)))
	end
	line("в руке", h.char.equip.main)
	for i, it in h.char.inv do line("в рюкзаке " .. i, it) end
end
local function delve(id)
	weapons()
	local p
	for _, q in Data.list.places do if q.dungeon == id then p = q end end
	local gx, gz = T.req(T.RS.Shared.Game.Layout).spot(p.id, "portal")
	jump(gx or p.x, gz or p.z, 4)
	fight(function() return foe(30) == nil end, 30, 30)
	jump(gx or p.x, gz or p.z, 4)
	T.ok(T.wait(function() return Ctl.Interact.cur ~= nil end, 5), "вход предлагается")
	press()
	T.ok(T.wait(function() return Win.isOpen("dungeon") end, 3), "окно подземелья")
	T.wait(function() return not Svc.Hero.fighting(h) end, 12)
	T.ok(c:click("Войти", "dungeon"), "войти")
	local D = Ctl.Dungeon
	if not T.ok(T.wait(function() return D.info ~= nil and D.plan ~= nil end, 15), "внутри") and not D.info then return false end
	note("вошёл в подземелье: " .. T.srv(function()
		local o = {}
		for slot, it in h.char.equip do table.insert(o, `{slot} {it.r}★{it.il}`) end
		table.sort(o)
		return `{table.concat(o, ", ")} | жизнь {h.maxHp} броня {math.floor(h.sheet.armour or 0)} уклон {math.floor(h.sheet.evasion or 0)} побед {State.acc.stats.kills}`
	end))
	T.run(1)
	local guard = 0
	while D.info and D.info.state == "run" and guard < 60 do
		guard += 1
		-- следующая незачищенная комната, куда открыт путь
		local target
		for i, r in D.plan.rooms do
			if not D.clear[i] and not r.secret and not r.vault and r.kind ~= "start" and (not target or i < target.i) then target = { x = r.x, z = r.z, i = i, kind = r.kind } end
		end
		if not target then break end
		jump(D.info.ox + target.x, D.info.oz + target.z, 2)
		T.run(0.6)
		fight(function() return D.info == nil or D.info.state ~= "run" or D.clear[target.i] ~= nil end, 90, 70)
		if D.info and D.info.state == "run" then tend() end
	end
	return D.info ~= nil and D.info.state == "done"
end

---------------------------------------------------------------- глава
local guard, same, lastKey = 0, 0, nil
while not State.char.quests.done.s1_6 and M.now - t0 < 1300 and guard < 120 do
	guard += 1
	if not Hero.alive then
		deaths += 1
		note("герой пал не в бою")
		rise()
	end
	tend()
	T.run(0.3)
	local q, a = Ctl.Guide.quest()
	local x, z, label = Ctl.Guide.target()
	local key = `{q and q.id}/{a and a.st}/{a and a.p and a.p[1]}`
	same = if key == lastKey then same + 1 else 0
	lastKey = key
	if same > 14 then
		T.ok(false, "застрял на задании", `{key} → {label} {x} {z}`)
		break
	end
	if not q then
		T.ok(false, "сюжет потерялся")
		break
	end
	if not a then
		-- задание ещё не взято: знак ведёт к тому, кто его даёт, или просит подрасти
		local ok, lvl = Q.canTake(State.char, q)
		if ok then
			T.ok(x ~= nil, "знак ведёт к тому, кто даст задание", q.id)
			talk(q.giver)
		else
			note(`ждёт уровня {lvl} для «{q.name.ru}»`)
			local cx, cz = Q.where({ "kill", "region:forest", 1 }, { lvl = State.char.lvl, x = h.x, z = h.z })
			jump(cx, cz, 6)
			fight(function() return Q.canTake(State.char, q) == true end, 60, 70)
		end
		continue
	end
	T.ok(x ~= nil, "знак ведёт к цели", key)
	if Q.ready(State.char, q.id) then
		talk(q.turnin)
		continue
	end
	local g = q.steps[a.st]
	local goal
	for i, s in g do if (a.p[i] or 0) < Q.need(s) then goal = s break end end
	if not goal then T.run(0.5) continue end
	local kind = goal[1]
	if kind == "talk" then talk(goal[2])
	elseif kind == "visit" then
		jump(x, z, 0)
		T.run(1)
	elseif kind == "act" then
		tend()
		T.run(0.5)
	elseif kind == "secret" then
		jump(x, z, 3)
		if T.wait(function() return Ctl.Interact.cur ~= nil end, 4) then
			press((Ctl.Interact.cur.hold or 0) + 0.3)
			T.run(1)
			c:run(function() Win.closeAll() end)
			local md = c.p.PlayerGui:FindFirstChild("Modal")
			if md then md:ClearAllChildren() end
		end
	elseif kind == "dungeon" then
		if delve(goal[2]) then
			note("подземелье пройдено")
			T.ok(T.wait(function() return Win.isOpen("result") end, 12), "итог похода")
			T.run(1)
			c:click("Забрать добычу", "result")
			T.run(0.5)
			local D = Ctl.Dungeon
			local r = D.plan.rooms[D.plan.bossRoom]
			jump(D.info.ox + r.x, D.info.oz + r.z + 9, 0)
			T.ok(Ctl.Interact.cur and Ctl.Interact.cur.id == "dg:reward", "сундук награды", Ctl.Interact.cur and Ctl.Interact.cur.id)
			press(0.9)
			jump(D.info.ox + r.x, D.info.oz + r.z - 12, 0)
			press(1)
			T.ok(T.wait(function() return D.info == nil end, 8), "вышел порталом")
			T.run(1)
		end
	else
		-- убить или собрать: идти, куда ведёт знак, и драться
		if x and dist(x, z) > 40 then jump(x, z, 6) end
		local n0 = a.p and table.concat((function() local o = {} for i in g do o[i] = a.p[i] or 0 end return o end)(), ",")
		fight(function()
			local b = State.char.quests.active[q.id]
			if not b or b.st ~= a.st then return true end
			for i, s in g do if (b.p[i] or 0) < Q.need(s) then return false end end
			return true
		end, 60, 70)
	end
end
T.ok(State.char.quests.done.s1_6 ~= nil, "первая глава пройдена")
T.ok(firstHit and firstHit < 180, "первый бой раньше третьей минуты", firstHit)
print(`итог: {clock()}, уровень {State.char.lvl}, побед {State.acc.stats.kills}, падений {deaths}, урон в секунду {math.floor(dealt / math.max(1, fightT))} ({math.floor(fightT)} с), золото {State.gold()}, сила {T.srv(function() return power(h.char) end)}`)
T.finish("путь новичка " .. class)
