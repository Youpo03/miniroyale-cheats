--!nocheck
-- Существа, тела игроков, таблички и добыча глазами клиента: появление, слежение за сервером, гибель и уборка, снаряжение и приёмы, подбор, утечки, время кадра.
local T = require("./lib")
local M = T.M
T.start()
local Data = T.Data
local WS = M.game:GetService("Workspace")
local X, Z = 900, 900
table.insert(T.Config.ADMINS, 502)
local b = T.join("Boris", 502, "ranger")
local a = T.client("Anna", 501, "blademaster", { lvl = 30, x = X, z = Z })
local Ctl = a.Ctl
local E, A, P, D = Ctl.Entities, Ctl.Avatars, Ctl.Plates, Ctl.Drops
local Svc = T.Svc
local function admin(who, line) T.srv(function() Svc.Admin.run(who.p, line) end) end
local function emit(...) local q = table.pack(...) a:run(function() Ctl.emit(table.unpack(q, 1, q.n)) end) end
local function size(t) local n = 0 for _ in t do n += 1 end return n end
local function inside(name) local f = WS.Local:FindFirstChild(name) return if f then #f:GetDescendants() else 0 end
-- экземпляры в папке существ, которые не принадлежат живым: остаться должны только обводка и вспышки
local function stray()
	local n = inside("Entities")
	for _, e in E.list do if e.model and e.model.Parent then n -= 1 + #e.model:GetDescendants() end end
	return n
end
local function finite(cf) local p = cf.Position return p.X == p.X and p.Y == p.Y and p.Z == p.Z and math.abs(p.X) < 1e5 and cf.LookVector.X == cf.LookVector.X end
local function part(...) if #M.args > 0 and not table.find(M.args, (...)) then return false end print("— " .. (...)) return true end
M.args = M.args or {}
T.ok(E and A and P and D, "все четыре модуля загрузились")
admin(a, "god")
admin(b, "god")
admin(b, "level 30")
b:tp(X + 8, Z + 5)
T.run(1.5)
local died, built, removed = 0, 0, 0
a:run(function()
	E.died:Connect(function() died += 1 end)
	E.built:Connect(function() built += 1 end)
	E.removed:Connect(function() removed += 1 end)
end)

---------------------------------------------------------------- существа: появление, слежение, гибель
local empty = stray()
if part("слежение") then
	local n0 = size(E.list)
	admin(a, "spawn wolf 5")
	admin(a, "spawn goblin_archer 3")
	admin(a, "spawn goblin_brute 3")
	T.run(1)
	local n, ready = 0, 0
	for _, e in E.list do
		n += 1
		if e.model and e.rig then ready += 1 end
	end
	T.ok(n - n0 == 11, "существа появились", n - n0)
	T.ok(ready == n, "у всех есть модель", `{ready}/{n}`)
	local worst, sum, cnt, who, loose, jump = 0, 0, 0, "", {}, 0
	local last, there, past, now = {}, {}, {}, 0
	for _ = 1, 60 * 7 do
		M.step(1 / 60)
		for id, e in E.list do
			local m = Svc.Mobs.list[id]
			-- прыжок, рывок и ныряние сервер совершает мгновенно, а клиент показывает: их не сравниваем
			if e.tk or e.hidden or m and there[id] and math.abs(m.x - there[id][1]) + math.abs(m.z - there[id][2]) > 2 then loose[id] = M.now end
			there[id] = m and { m.x, m.z }
			if m then
				-- показ отстаёт на буфер снимков, поэтому сверяем с путём сервера за последние 0.2 с
				past[id] = past[id] or {}
				table.insert(past[id], { m.x, m.z })
				if #past[id] > 12 then table.remove(past[id], 1) end
			end
			if m and M.now - (loose[id] or 0) > 0.4 then
				local d = 1e9
				for _, p in past[id] do d = math.min(d, math.sqrt((p[1] - e.x) ^ 2 + (p[2] - e.z) ^ 2)) end
				now = math.max(now, math.sqrt((m.x - e.x) ^ 2 + (m.z - e.z) ^ 2))
				sum += d
				cnt += 1
				if d > worst then worst, who = d, `{m.def.id} {e.act}` end
				local l = last[id]
				if l then jump = math.max(jump, math.sqrt((l[1] - e.x) ^ 2 + (l[2] - e.z) ^ 2)) end
				last[id] = { e.x, e.z }
			else last[id] = nil end
		end
	end
	print(string.format("  расхождение с путём сервера: среднее %.2f, худшее %.2f (%s); с положением в этот же миг %.2f; скачок за кадр %.2f", sum / cnt, worst, who, now, jump))
	T.ok(worst <= 2.5, "расхождение с сервером не больше 2.5 студа", worst)
	T.ok(jump < 1.2, "движение без рывков", jump)
	-- прицел и ближайший
	a:run(function()
		local e = E.near(X, Z, 60)
		T.ok(e ~= nil, "ближайший найден")
		local mid = E.mid(e)
		local from = mid + a.ctx.env.Vector3.new(20, 36, 20)
		local hit = E.pick(from, (mid - from).Unit)
		T.ok(hit ~= nil, "луч находит существо")
		E.outline(e.id)
		T.ok(E.aimed == e.id, "обводка")
		E.outline(nil)
		E.flash(e.id)
	end)
	admin(a, "kill")
	T.run(0.3)
	T.ok(died >= 11, "гибель замечена", died)
	T.run(4)
	local ghosts = 0
	for id in E.list do if not Svc.Mobs.list[id] or Svc.Mobs.list[id].dead then ghosts += 1 end end
	T.ok(#E.bodies == 0 and ghosts == 0, "тела убраны", `{#E.bodies} {ghosts}`)
	T.ok(removed >= 11, "сигнал removed", removed)
	T.ok(stray() <= empty, "после гибели нет лишних экземпляров", `{empty} → {stray()}`)
end

---------------------------------------------------------------- все виды и все их приёмы
if part("виды") then
	admin(a, "kill")
	T.run(4)
	local ids = {}
	for id in Data.monsters do table.insert(ids, id) end
	table.sort(ids)
	local uid, shown, acts = 900000, 0, 0
	for i = 1, #ids, 12 do
		local rec, gone = {}, {}
		for j = i, math.min(i + 11, #ids) do
			uid += 1
			local ang = j * 0.52
			table.insert(rec, { uid, ids[j], 30, X + math.cos(ang) * 26, a.h.y or 0, Z + math.sin(ang) * 26, ang, 1, Data.monsters[ids[j]].size or 1, 2, if j % 5 == 0 then { "charged", "golden" } else false, false, false })
			table.insert(gone, uid)
		end
		emit("ents", rec)
		T.run(1.2)
		for _, id in gone do
			local e = E.list[id]
			if e and e.model and e.rig then shown += 1 else T.ok(false, "нет модели", e and e.def.id or id) end
		end
		for n = 1, 9 do
			local any = false
			for _, id in gone do
				local e = E.list[id]
				local s = e and e.def.skills and e.def.skills[n]
				local sid = if type(s) == "table" then s.id or s[1] else s
				if sid and Data.mobSkills[sid] then
					any = true
					acts += 1
					emit("act", id, sid, 0.35, 1, X, Z)
				end
			end
			if not any then break end
			T.run(0.5)
		end
		for k, id in gone do
			local e = E.list[id]
			local q = k % 7
			if q == 0 then emit("stun", id, 0.4) elseif q == 1 then emit("mleap", id, e.x, e.z, e.x + 9, e.z, 0.5) elseif q == 2 then emit("mdash", id, e.x, e.z, e.x, e.z + 12, 0.4)
			elseif q == 3 then emit("mhide", id, e.x, e.z, "") elseif q == 4 then emit("mblink", id, e.x, e.z, e.x + 6, e.z + 6) elseif q == 5 then emit("phase", id, 2) else emit("spot", id) end
			e.state = bit32.lshift(1, k % 8)
		end
		T.run(0.35)
		for k, id in gone do
			if k % 7 == 3 then emit("mshow", id, X, Z + 9, "") end
			local e = E.list[id]
			for _, p in e.model:GetDescendants() do if p:IsA("BasePart") and not finite(p.CFrame) then T.ok(false, "деталь улетела", e.def.id) break end end
		end
		T.run(0.35)
		for k, id in gone do if k % 2 == 0 then emit("die", id, false, X, Z) end end
		T.run(0.6)
		emit("gone", gone)
		T.run(3.2)
	end
	-- те же виды ещё раз: образцы уже собраны, поэтому новых экземпляров ни в мире, ни вне его остаться не должно
	local function loose() return M.instanceCount - #M.game:GetDescendants() end
	local l0 = loose()
	for round = 1, 3 do
		local rec, gone = {}, {}
		for j = 1, 24 do
			table.insert(rec, { 950000 + round * 100 + j, ids[j], 30, X + j - 12, a.h.y or 0, Z + 14, 0, 1, 1, 2, false, false, false })
			table.insert(gone, 950000 + round * 100 + j)
		end
		emit("ents", rec)
		T.run(1.2)
		for j = 1, 24, 2 do emit("die", gone[j], false, X, Z) end
		T.run(0.3)
		emit("gone", gone)
		T.run(3)
	end
	T.run(1.5)
	T.ok(loose() - l0 < 60, "повторный показ не копит экземпляры вне мира", `{l0} → {loose()}`)
	print(`  видов {#ids}, приёмов {acts}`)
	T.ok(shown == #ids, "все виды собраны", `{shown}/{#ids}`)
	local left = 0
	for id in E.list do if id > 900000 then left += 1 end end
	T.ok(left == 0 and #E.bodies == 0, "никого не осталось", `{left} {#E.bodies}`)
	T.ok(stray() <= empty, "после gone экземпляры возвращаются", `{empty} → {stray()}`)
end

---------------------------------------------------------------- игроки: снаряжение, приёмы, гибель, спутник
local function equip(line, slot)
	admin(b, line)
	T.run(0.3)
	local want = string.split(line, " ")[2]
	for k, it in b.mirror.char.inv do if it.b == want then
		for _, x in { "str", "dex", "int", "vit" } do b.h.sheet[x] = 999 end -- требования вещей здесь не проверяем
		b:must("Inv.equip", "inv/" .. k, slot)
		break
	end end
	T.run(0.7)
end
if part("игроки") then
	local av = A.list[b.p]
	T.ok(av ~= nil and av.sk ~= nil, "тело второго игрока найдено")
	T.ok(av.gear.main ~= nil and av.gear.main.Parent ~= nil, "оружие второго игрока видно")
	T.ok(av.gear.chest ~= nil, "доспех второго игрока виден")
	T.ok(av.set == "bow", "набор поз — лук", av.set)
	local me = A.get(a.p)
	T.ok(me ~= nil and me.gear.main ~= nil, "своё оружие в руке")
	a:run(function()
		local h, t = A.hand(a.p, "main"), A.tip(a.p, "main")
		T.ok(typeof(h) == "CFrame" and typeof(t) == "Vector3" and (h.Position - t).Magnitude > 1 and (h.Position - t).Magnitude < 8, "ладонь и остриё", `{h} {t}`)
	end)
	local n0 = #b.p.Character:GetDescendants()
	local was = av.gear.main
	equip("item greatsword_3 30 3")
	T.ok(av.look.main and av.look.main.b == "greatsword_3", "новое оружие в облике")
	T.ok(av.gear.main ~= was and was.Parent == nil and av.gear.main.Parent ~= nil, "модель сменилась")
	T.ok(av.set == "two", "набор поз — двуручный", av.set)
	equip("item helm_plate_3 30 4")
	equip("item cloak_ember 30 4")
	T.ok(av.gear.helm ~= nil and av.gear.cloak ~= nil, "шлем и плащ надеты")
	local n1 = #b.p.Character:GetDescendants()
	for _, w in { "sword_4", "staff_3", "greatsword_4", "dagger_2", "greatsword_2" } do equip(`item {w} 30 2`, "main") end
	local n2 = #b.p.Character:GetDescendants()
	print(`  экземпляров на теле: {n0} → {n1} → после пяти смен {n2}`)
	T.ok(n2 <= n1 + 25, "смена вещей не копит экземпляры", `{n1} → {n2}`)

	-- все приёмы на живом теле и по событиям сервера
	local tried = 0
	local function check(what)
		for i = 1, 15 do
			if not finite(av.sk.joint[i].Transform) then T.ok(false, "сустав сломан: " .. what) return end
		end
	end
	for id, s in Data.skills do
		if s.anim then
			tried += 1
			emit("cast", 502, id, 0.4, X + 20, Z)
			T.run(0.2)
			check(id)
			if tried % 6 == 0 then T.run(0.4) end
		end
	end
	for _, ev in { { "swing", 502, "", X + 8, Z + 5, 1, 7, 2, 1, true }, { "swing", 502, "", X + 8, Z + 5, 1, 7, 2, 2, false }, { "dash", 502, "", X, Z, X + 9, Z, 0.3 }, { "leap", 502, X, Z, X + 9, Z, 0.6 }, { "flick", 502, X, Z, 1 }, { "chan", 502, "whirlwind", 1, 6 }, { "beam", 502, 1, 20 }, { "chend", 502 }, { "dodge", 502, 1, 0 }, { "drink", 502, "life" }, { "cast", 99999, "x", 1, 0, 0 } } do
		emit(table.unpack(ev))
		T.run(0.25)
		check(ev[1])
	end
	T.run(1.5)
	T.ok(av.act == nil, "приём закончился", av.act)

	-- гибель и подъём
	local function head() M.solve(b.p.Character) return b.p.Character.Head.Position.Y - (b.h.y or 0) end
	local up = head()
	T.srv(function() Svc.Hero.die(b.h) end)
	T.run(1.6)
	local low = head()
	T.ok(av.dead == true and low < up - 1.6, "павший герой лежит", string.format("%.2f → %.2f", up, low))
	T.srv(function() Svc.Hero.revive(b.h, 1) end)
	T.run(2)
	av = A.list[b.p]
	T.ok(av and not av.dead and math.abs(head() - up) < 0.6, "после возрождения стоит", string.format("%.2f → %.2f", up, head()))

	-- спутник
	local pet = Data.list and Data.list.pets and Data.list.pets[1].id or next(Data.pets)
	admin(a, "pet " .. pet)
	T.run(0.4)
	if not a.p:GetAttribute("Pet") then a.p:SetAttribute("Pet", pet .. ":3") end
	T.run(1.5)
	local mine = A.get(a.p)
	T.ok(inside("Pets") > 0 and mine.pet ~= nil, "спутник появился")
	T.srv(function() Svc.Hero.move(a.h, a.h.space, X + 14, Z) end)
	T.run(2.5)
	local q = mine.pet
	local root = a.p.Character.HumanoidRootPart.Position
	T.ok(q and math.sqrt((q.x - root.X) ^ 2 + (q.z - root.Z) ^ 2) < 12, "спутник догнал", q and `{q.x} {q.z} / {root}`)
	a.p:SetAttribute("Pet", nil)
	T.run(0.6)
	T.ok(inside("Pets") == 0, "спутник убран", inside("Pets"))
	T.srv(function() Svc.Hero.move(a.h, a.h.space, X, Z) end)
	T.run(0.5)
end

---------------------------------------------------------------- куклы: все наборы и все приёмы
if part("куклы") then
	local anims = { "calm", "ready", "run", "rush" }
	for _, s in Data.skills do if s.anim and not table.find(anims, s.anim) then table.insert(anims, s.anim) end end
	for _, x in { "dodge", "death", "rise" } do table.insert(anims, x) end
	local looks = { { "sword_4" }, { "axe_3", "shield_3" }, { "sword_2", "tome_3" }, { "dagger_3", "dagger_2" }, { "greatsword_4" }, { "spear_4" }, { "scythe_4" }, { "staff_5" }, { "bow_4", "quiver_3" }, { "wand_5" }, {} }
	local poses = 0
	for i, w in looks do
		local d = a:run(function() return A.doll({ main = w[1] and { b = w[1], r = 1 + i % 6 }, off = w[2] and { b = w[2], r = 3 }, helm = { b = "helm_plate_2", r = 2 }, cloak = { b = "cloak_storm", r = 3 } }, { class = "warrior", uid = if i % 2 == 0 then 501 else nil }) end)
		T.ok(d and d.model and d.model:FindFirstChildWhichIsA("BasePart", true), "кукла собрана", i)
		a:run(function()
			for _, an in anims do for _, k in { 0, 0.2, 0.42, 0.6, 0.95 } do
				d.pose(an, k, 1 + poses % 3)
				poses += 1
			end end
			d.act("swing", 0.5)
			for f = 1, 40 do d.step(f / 30) end
		end)
		for _, p in d.model:GetDescendants() do if p:IsA("BasePart") and not (finite(p.CFrame) and p.CFrame.Position.Magnitude < 14) then T.ok(false, "деталь куклы улетела", `{i} {p}`) break end end
		a:run(function() d.destroy() end)
	end
	print(`  поз {poses}, приёмов {#anims}`)
	local d = a:run(function() return A.doll({}, { class = "mage", uid = 777 }) end)
	T.ok(d and d.look and d.look.main ~= nil, "кукла без вещей одета по классу")
end

---------------------------------------------------------------- таблички
local function plates() local n = 0 for _, g in WS.Local.Plates:GetDescendants() do if g:IsA("BillboardGui") and g.Enabled then n += 1 end end return n end
local function fake(id, kind, x, z, o)
	o = o or {}
	return { id, kind, 20, x, a.h.y or 0, z, 0, o.hp or 1, 1, o.team or 2, o.traits or false, false, false }
end
if part("таблички") then
	T.run(0.5)
	local own = plates()
	T.ok(own == 1, "табличка второго игрока", own)
	local function said(t) for _, g in WS.Local.Plates:GetDescendants() do if g:IsA("TextLabel") and string.find(g.Text, t, 1, true) then return true end end return false end
	T.ok(said("Boris"), "имя второго игрока")
	emit("ents", { fake(910001, "wolf", X + 5, Z + 9), fake(910002, "wolf", X + 9, Z + 9, { hp = 0.4 }), fake(910003, "goblin_brute", X - 9, Z + 9, { traits = { "charged", "giant" } }), fake(910004, "boss_palm", X, Z + 30) })
	T.run(1)
	T.ok(plates() == own + 2, "таблички: раненый и элита, но не целый и не босс", plates())
	T.ok(said(Data.monsters.goblin_brute.name.ru) and said(Data.elites.giant.ru), "имя и черты элиты")
	local outline = E.outline -- каждый кадр обводку ставит прицел игрока: на время проверки держим свою
	E.outline = function() end
	a:run(function() outline(910001) end)
	T.run(0.3)
	T.ok(plates() == own + 3, "под прицелом — табличка", plates())
	E.outline = outline
	a:run(function() outline(nil) end)
	emit("gone", { 910001, 910002, 910003, 910004 })
	T.run(0.4)
	T.ok(plates() == own, "таблички убраны", plates())
	local rec, ids = {}, {}
	for i = 1, 60 do
		table.insert(rec, fake(911000 + i, "wolf", X + (i % 10) * 5 - 25, Z + 8 + i // 10 * 5, { hp = 0.5 }))
		table.insert(ids, 911000 + i)
	end
	emit("ents", rec)
	T.run(2)
	T.ok(plates() == 40, "не больше сорока сразу", plates())
	emit("gone", ids)
	T.run(5)
	local stock = 0
	for _, x in WS.Local.Plates:GetDescendants() do if x:IsA("BillboardGui") then stock += 1 end end
	T.ok(stock <= own + 8, "лишний запас табличек уничтожен", stock)
end

---------------------------------------------------------------- добыча
if part("добыча") then
	local base = inside("Drops")
	-- вид всех редкостей и стопок
	local rec = 0
	for i, info in { { "sword_3", 1, false, 10 }, { "helm_plate_2", 2, false, 10 }, { "bow_3", 3, false, 10 }, { "ring_gold", 4, false, 10 }, { "staff_4", 5, false, 10 }, { "greatsword_5", 6, false, 10 } } do
		if Data.bases[info[1]] then
			emit("drop", 700000 + i, info, X + 30 + i * 3, a.h.y or 0, Z + 30, X + 30, Z + 24, true)
			rec += 1
		else T.ok(false, "нет основы", info[1]) end
	end
	for i, s in { "orb_spark", "ruby:3", "rune:might:2" } do emit("drop", 700010 + i, { s, i }, X + 30 + i * 3, a.h.y or 0, Z + 34, X + 30, Z + 24, false) end
	T.run(1.5)
	T.ok(size(D.list) == rec + 3, "находки лежат", size(D.list))
	for id, d in D.list do T.ok(d.model ~= nil and d.label ~= nil and d.name ~= "", "находка с моделью и подписью", id) end
	for i = 1, 20 do emit("got", 700000 + i) end
	T.run(1)
	T.ok(size(D.list) == 0 and inside("Drops") <= base, "находки убраны", `{base} → {inside("Drops")}`)
	-- настоящая добыча: летит, подбирается, приходит в рюкзак, объявляется
	local said, gold = {}, 0
	local loot, gd = Ctl.Toast.loot, Ctl.Toast.gold
	Ctl.Toast.loot = function(x, n) table.insert(said, x) return loot(x, n) end
	Ctl.Toast.gold = function(n) gold += n return gd(n) end
	local n0 = size(a.h.char.inv)
	local g0 = a.h.char.gold
	local seen = 0
	T.srv(function()
		for _ = 1, 3 do Svc.Loot.drop(a.h, { item = Svc.Loot.rollItem(a.h, 30, 0, nil, 3) }, X + 4, Z + 2) end
		Svc.Loot.drop(a.h, { stack = "orb_spark", n = 4 }, X + 3, Z - 2)
		Svc.Loot.gold(a.h, 500, X + 5, Z)
	end)
	for _ = 1, 90 do
		M.step(1 / 30)
		seen = math.max(seen, size(D.list))
	end
	-- разлетелось дальше семи студов — подойти
	for _ = 1, 6 do
		local _, d = next(D.list)
		if not d then break end
		T.srv(function() Svc.Hero.move(a.h, a.h.space, d.x, d.z) end)
		T.run(0.8)
	end
	T.srv(function() Svc.Hero.move(a.h, a.h.space, X, Z) end)
	T.run(1.5)
	T.ok(seen == 4, "добыча вылетела", seen)
	T.ok(size(D.list) == 0, "вся добыча подобрана", size(D.list))
	T.ok(size(a.h.char.inv) == n0 + 3 and size(Ctl.State.char.inv) == n0 + 3, "вещи в рюкзаке", `{n0} → {size(a.h.char.inv)}`)
	T.ok(#said == 4, "подобранное объявлено", #said)
	T.ok(gold > 0 and a.h.char.gold > g0, "золото объявлено", gold)
	T.ok(inside("Drops") <= base, "следов добычи не осталось", `{base} → {inside("Drops")}`)
	-- далеко лежащее не подбирается, clear убирает всё
	do -- настройки подбора: «сам» выключен — вещь лежит, щелчок поднимает; слабая редкость не поднимается сама
		local St = a.Ctl.State
		local x0, z0 = a.h.x, a.h.z
		local function lay(r)
			local id, it
			T.srv(function()
				it = Svc.Loot.rollItem(a.h, 30, 0, nil, r)
				id = Svc.Loot.drop(a.h, { item = it }, x0, z0)
			end)
			T.run(0.3)
			return id, it
		end
		T.srv(function() a.h.P:set("acc/settings/autoLoot", false) end)
		local id, it = lay(3)
		T.run(1.6)
		local d = a.Ctl.Drops.list[id]
		T.ok(d ~= nil, "без автоподбора вещь лежит")
		T.ok(d and d.name == T.Items.name(it, "ru"), "подпись редкой вещи — её настоящее имя", `{d and d.name} / {T.Items.name(it, "ru")}`)
		a:run(function() a.Ctl.Net.send("Pick", id) end)
		T.run(0.5)
		T.ok(a.Ctl.Drops.list[id] == nil, "щелчок поднимает")
		T.srv(function() a.h.P:set("acc/settings/autoLoot", true) a.h.P:set("acc/settings/lootMin", 3) end)
		local low, hi = lay(1), lay(4)
		T.run(1.8)
		T.ok(a.Ctl.Drops.list[low] ~= nil and a.Ctl.Drops.list[hi] == nil, "слабая лежит, ценная поднята")
		T.srv(function() a.h.P:set("acc/settings/lootMin", nil) end)
		T.run(1.2)
		T.ok(a.Ctl.Drops.list[low] == nil, "настройка снята — поднята и слабая")
	end
	T.srv(function() Svc.Loot.drop(a.h, { stack = "orb_spark", n = 1 }, X + 40, Z + 40) end)
	T.run(1.5)
	T.ok(size(D.list) == 1, "далёкая находка ждёт", size(D.list))
	a:run(function() D.clear() end)
	T.ok(size(D.list) == 0 and inside("Drops") <= base, "clear убирает всё")
end

---------------------------------------------------------------- время кадра на 60 существах
if part("скорость") then
	local kinds = { "wolf", "goblin_archer", "goblin_brute", "skeleton", "spider" }
	for i = #kinds, 1, -1 do if not Data.monsters[kinds[i]] then table.remove(kinds, i) end end
	local rec, ids = {}, {}
	for i = 1, 60 do
		local ang, r = i * 2.4, 10 + i * 1.6
		table.insert(rec, fake(920000 + i, kinds[i % #kinds + 1], X + math.cos(ang) * r, Z + math.sin(ang) * r))
		table.insert(ids, 920000 + i)
	end
	emit("ents", rec)
	T.run(2.5)
	local function time(f, n) local t0 = os.clock() for _ = 1, n do f() end return (os.clock() - t0) / n * 1000 end
	local Anim = a:run(function() return M.require(a.ctx, T.RS.Shared.Models.Anim) end)
	a:run(function()
		local parts = 0
		for _, id in ids do for _, p in E.list[id].model:GetDescendants() do if p:IsA("BasePart") then parts += 1 end end end
		local fast, full = 0, 0
		for _ = 1, 4 do
			fast += time(function() E.step(1 / 60) end, 40) / 4
			-- «до»: каждому каждый кадр, без уровней подробности
			full += time(function()
				for _, id in ids do E.list[id].placed = false end
				E.step(1 / 60)
			end, 40) / 4
		end
		local av = time(function() A.step(1 / 60) end, 120)
		local pl = time(function() P.step(1 / 60) end, 120)
		print(string.format("  60 существ, %d деталей: кадр %.2f мс, без уровней подробности %.2f мс; тела игроков %.2f мс; таблички %.3f мс (имитация медленнее Roblox)", parts, fast, full, av, pl))
		T.ok(fast < full, "уровни подробности экономят время", `{fast} {full}`)
	end)
	emit("gone", ids)
	T.run(3)
end
local bad = {}
for _, w in M.warnings do
	w = tostring(w)
	if string.find(w, "Entities") or string.find(w, "Avatars") or string.find(w, "Plates") or string.find(w, "Drops") or string.find(w, "[событие", 1, true) then table.insert(bad, w) end
end
for i = 1, math.min(#bad, 8) do print("  ! " .. string.sub(bad[i], 1, 400)) end
T.ok(#bad == 0, "без предупреждений", #bad)
T.finish("client_entities")
