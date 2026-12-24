--!nocheck
-- Живой сервер: вход, герои, рюкзак, ремесло, лавки, развитие, спутники, задания, подарки, сохранение. Запуск: lune run tests/server_core
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items, Tree, Quests = T.Svc, T.Data, T.Items, T.Tree, T.Quests
local Costs = T.req(T.RS.Shared.Game.Costs)
local a = T.join("Alpha", 101, "warrior")
local p, h, P, char = a.p, a.h, a.h.P, a.h.char

--- Копия профиля у клиента должна совпадать с настоящим профилем.
T.skip = { ["/played"] = true, ["/lock"] = true, ["/chars/1/played"] = true, ["/chars/2/played"] = true, ["/acc/played"] = true, ["/buffs"] = true }
local function same(where: string)
	T.run(0.4)
	local d = T.diff(a.mirror.char, char)
	ok(d == nil, "копия героя у клиента: " .. where, d)
	if d then a.mirror.char = T.copy(char) end
end
local function npc(id: string)
	local x, z = Quests.npcPos(id)
	a:tp(x + 4, z + 4)
	ok(Svc.Quest.near(h, id), "дошёл до " .. id, `{h.x} {h.z} / {x} {z}`)
end
local function give(list) T.srv(function() for id, n in list do P:give(id, n) end end) end
local function item(o)
	o.id = o.id or "t" .. math.random(1e9)
	return T.srv(function()
		local it = Items.make(Svc.Loot.rng, o)
		return "inv/" .. Svc.Inv.add(h, it), it
	end)
end
local function gold(n) T.srv(function() P:set("char/gold", n) end) end

---------------------------------------------------------------- вход
ok(h.regionId == "town", "герой появился в городе", h.regionId)
ok(char.equip.main and char.equip.chest, "стартовое снаряжение надето")
ok(char.quests.active[D.list.quests[1].id] ~= nil, "первое задание сюжета взято само")
ok(char.bar["1"] ~= nil, "первый навык на панели", char.bar["1"])
ok(p:GetAttribute("Look") and p:GetAttribute("Class") == "warrior" and p:GetAttribute("Level") == 1, "атрибуты игрока для других")
same("после входа")
a:no("err_busy", "Char.play", "1")
a:no("err_name", "Char.create", "x", "mage")
T.run(1)
a:no("err_name", "Char.create", "badword", "mage")
T.run(1)
local r = a:must("Char.create", "Вторая", "mage")
ok(r and r.slot == "2" and r.chars["2"].class == "mage", "второй герой создан")
T.run(1)
a:no("err_args", "Char.create", "Третий", "нет")

---------------------------------------------------------------- рюкзак
T.srv(function() P:set("char/lvl", 40) P:set("char/attr", { str = 200, dex = 200, int = 200, vit = 50 }) Svc.Hero.rebuild(h) end)
for _, cls in D.list.classes do
	for slot, base in cls.gear do
		local ref = item({ base = base, il = 1, r = 1 })
		if slot == "off" and D.bases[base].kind == "quiver" then
			T.run(0.4)
			-- колчан без лука не надевается
			local b0 = char.equip.main and D.bases[char.equip.main.b].kind
			if b0 ~= "bow" then a:no("err_need_bow", "Inv.equip", ref) end
		end
	end
	T.run(0.5)
end
-- перебираем все сочетания рук: после любого действия правая и левая рука совместимы
local kinds = { "sword", "axe", "dagger", "wand", "greatsword", "spear", "scythe", "staff", "bow", "shield", "tome", "quiver" }
T.srv(function() P:set("char/inv", {}) end)
for _, k in kinds do item({ want = k, il = 20, r = 2 }) item({ want = k, il = 20, r = 3 }) end
local function handsOk()
	local m, o = char.equip.main and Items.base(char.equip.main), char.equip.off and Items.base(char.equip.off)
	if not o then return true end
	if o.kind == "quiver" then return m and m.kind == "bow" end
	if m and m.hands == 2 then return false end
	if o.cat == "weapon" then return m and m.caster == o.caster end
	return true
end
local total = function()
	local n = 0
	for _ in char.inv do n += 1 end
	for _ in char.equip do n += 1 end
	return n
end
local before = total()
for i = 1, 160 do
	local keys = {}
	for k in char.inv do table.insert(keys, k) end
	local k = keys[math.random(#keys)]
	T.srv(function()
		if math.random() < 0.2 then Svc.Inv.unequip(h, if math.random() < 0.5 then "main" else "off") else Svc.Inv.equip(h, "inv/" .. k, nil) end
	end)
	if not handsOk() then ok(false, "несовместимые руки", `{char.equip.main and char.equip.main.b} + {char.equip.off and char.equip.off.b}`) break end
end
ok(total() == before, "вещи не теряются и не множатся при смене рук", `{before} → {total()}`)
-- то же при забитом рюкзаке
T.srv(function() while Svc.Inv.free(h) do Svc.Inv.add(h, Items.make(Svc.Loot.rng, { want = kinds[math.random(#kinds)], il = 10, r = 2, id = "f" .. math.random(1e9) })) end end)
before = total()
for i = 1, 200 do
	T.srv(function()
		if math.random() < 0.15 then Svc.Inv.unequip(h, if math.random() < 0.5 then "main" else "off") else Svc.Inv.equip(h, "inv/" .. math.random(48), nil) end
	end)
	if not handsOk() then ok(false, "несовместимые руки (рюкзак полон)") break end
end
ok(total() == before, "полный рюкзак: вещи на месте", `{before} → {total()}`)
same("после смены рук")
a:must("Inv.sort")
local seen, dup = {}, false
for _, it in char.inv do if seen[it.id] then dup = true end seen[it.id] = true end
ok(not dup and total() == before, "сортировка ничего не дублирует")
same("после сортировки")
-- замок, разбор, продажа
a:must("Inv.lock", "inv/1")
local n1 = total()
T.run(0.5)
local s = a:must("Inv.salvage", { "inv/1", "inv/2", "inv/3" })
ok(s and s.n == 2 and total() == n1 - 2 and char.inv["1"] ~= nil, "разбор пропускает запертую вещь", s and s.n)
ok(s and (s.bag.scrap or 0) > 0 and P:bag("scrap") >= s.bag.scrap, "разбор дал материалы")
a:no("err_far", "Inv.sell", { "inv/4" })
npc("borin")
local g0 = char.gold
s = a:must("Inv.sell", { "inv/4", "inv/5" })
ok(s and char.gold == g0 + s.gold and #h.buyback == 2, "продажа")
local back = s.buyback[1]
a:must("Shop.buyback", back.it.id)
ok(#h.buyback == 1, "выкуп")
npc("griznak")
a:must("Inv.move", "inv/6", "stash/1/1")
ok(P:get("acc/stash/1/1") ~= nil, "вещь в сундуке")
a:must("Stash.quick", "stash/1/1")
a:must("Stash.quick", "inv/7", 2)
ok(P:get("acc/stash/2/1") ~= nil, "быстрый перенос в сундук")
gold(1e6)
a:must("Stash.buy")
ok(P.data.acc.stashTabs == 4 and char.gold == 1e6 - Costs.tab(3), "новая вкладка сундука", char.gold)
T.run(1)
a:must("Stash.name", 4, "Клинки")
a:must("Inv.sort", "2")
a:no("err_slot", "Inv.move", "inv/8", "stash/9/1")
same("после сундука")

---------------------------------------------------------------- ремесло
T.srv(function() P:set("char/inv", {}) end)
give({ orb_spark = 50 })
for _, m in D.list.materials do if m.act then give({ [m.id] = 200 }) end end
local ref, it = item({ want = "sword", il = 40, r = 1 })
local acts = {}
for _, m in D.list.materials do if m.act then acts[m.act] = m.id end end
local function orb(act, arg) T.run(0.12) return a:call("Craft.orb", acts[act], ref, arg) end
ok(orb("transmute"), "обычная → необычная")
ok(char.inv["1"].r == 2 and #char.inv["1"].a >= 1, "появились свойства")
ok(orb("alter"), "переделка")
ok(orb("regal"), "необычная → редкая")
ok(orb("seal", 1), "печать")
local kept = char.inv["1"].a[1][1]
ok(orb("chaos"), "хаос")
ok(char.inv["1"].a[1][1] == kept, "запечатанное свойство уцелело")
ok(orb("crown"), "редкая → эпическая")
while orb("exalt") do end
ok(#char.inv["1"].a <= Items.maxAffixes(char.inv["1"].r), "свойств не больше предела", #char.inv["1"].a)
ok(orb("annul"), "снятие свойства")
ok(orb("divine"), "божественная")
while orb("socket") do end
ok(#char.inv["1"].s == Items.maxSockets(char.inv["1"]), "гнёзда до предела", char.inv["1"].s and #char.inv["1"].s)
while orb("quality") do end
ok(char.inv["1"].q == 20, "качество 20", char.inv["1"].q)
-- камни
give({ ["ruby:3"] = 9, ["sapphire:2"] = 9 })
a:must("Craft.gem", ref, 1, "ruby:3")
a:must("Craft.gem", ref, 2, "ruby:3")
ok(char.inv["1"].s[1] == "ruby:3" and P:bag("ruby:3") == 7, "камень в гнезде")
a:must("Craft.gem", ref, 1, "sapphire:2")
ok(P:bag("ruby:3") == 8, "прежний камень вернулся", P:bag("ruby:3"))
a:must("Craft.gem", ref, 1)
ok(char.inv["1"].s[1] == "", "камень вынут")
a:no("err_socket", "Craft.gem", ref, 9, "ruby:3")
a:no("err_far", "Craft.gemCombine", "ruby:3", 1)
npc("lira")
s = a:must("Craft.gemCombine", "ruby:3", 5)
ok(s and s.id == "ruby:4" and s.n == 2 and P:bag("ruby:4") == 2, "огранка", s and s.n)
-- улучшение
npc("borin")
gold(1e9)
give({ scrap = 1e5, essence = 1e4, starmetal = 1e4, abyss_core = 1e3 })
a:must("Inv.equip", ref, "main")
local pw = h.sheet
local ups = 0
for i = 1, 1500 do
	T.run(0.21)
	local good, u = a:call("Craft.upgrade", "equip/main")
	if not good then ok(u == "err_max", "улучшение остановилось у предела", u) break end
	ups = i
end
ok(char.equip.main.up == 15, "улучшено до +15", `{char.equip.main.up} за {ups}`)
same("после ремесла")
-- облик
local from = item({ want = "axe", il = 10, r = 3 })
local was = char.equip.main.b
a:must("Craft.look", "equip/main", from)
ok(char.equip.main.tm and char.equip.main.b == was, "облик перенесён", char.equip.main.tm)
ok(string.find(p:GetAttribute("Look"), "b:axe", 1, true) ~= nil, "новый облик виден другим")
T.run(0.5)
a:must("Craft.look", "equip/main")
-- слёзы Бездны: ничего не ломают на любых вещах
give({ [acts.corrupt] = 500, [acts.chaos] = 10 })
T.srv(function()
	for i = 1, 400 do
		local want = ({ "sword", "chest", "ring", "amulet", "belt", "shield", "tome", "quiver", "relic", "jewel", "cloak", "bow" })[i % 12 + 1]
		local x = Items.make(Svc.Loot.rng, { want = want, il = 60, r = i % 5 + 1, id = "c" .. i })
		if x then
			P:set("char/inv/48", x)
			local good, e = Svc.Craft.orb(h, acts.corrupt, "inv/48")
			if not good then ok(false, "слёзы: " .. want, e) end
			Items.score(x) Items.value(x) Items.name(x, "ru")
			local good2, e2 = Svc.Craft.orb(h, acts.chaos, "inv/48")
			if good2 or e2 ~= "err_corrupted" then ok(false, "осквернённая вещь не должна меняться") end
		end
	end
	P:set("char/inv/48", nil)
end)
-- руны
npc("orsin")
local rid = D.list.runes[1].id
give({ [Items.runeId(rid, 1)] = 7, rune_dust = 100 })
s = a:must("Craft.runeCombine", Items.runeId(rid, 1))
ok(s and s.id == Items.runeId(rid, 2), "усиление руны")
s = a:must("Craft.runeGrind", Items.runeId(rid, 1), 2)
ok(s and s.n == Costs.dust(1) * 2, "пыль")

---------------------------------------------------------------- лавки
local visited = {}
for _, n in D.list.npcs do
	if n.shop and not visited[n.shop] then
		visited[n.shop] = true
		npc(n.id)
		T.run(0.3)
		local sh = a:must("Shop.open", n.shop)
		if sh then
			local cur = sh.cur
			if cur then give({ [cur] = 1e5 }) end
			T.srv(function() P:set("char/inv", {}) end)
			for i, e in sh.gear do
				T.run(0.13)
				local good, e2 = a:call("Shop.buy", n.shop, "g" .. i)
				ok(good, `покупка {n.shop} g{i}`, e2)
			end
			for i in sh.gems do T.run(0.13) a:must("Shop.buy", n.shop, "j" .. i) end
			for i in sh.runes do T.run(0.13) a:must("Shop.buy", n.shop, "r" .. i) end
			for i in sh.fixed do T.run(0.13) a:must("Shop.buy", n.shop, "f" .. i, 2) end
			if sh.special then a:must("Shop.buy", n.shop, "s") end
			if #sh.gear > 0 then a:no("err_item", "Shop.buy", n.shop, "g1") end
			local again = a:must("Shop.open", n.shop)
			ok(again and T.diff(sh.gear, again.gear) == nil, "товар лавки не меняется при повторном открытии")
		end
	end
end
T.srv(function() P:set("char/inv", {}) end)
npc("zafira")
for _, k in Costs.GAMBLE do T.run(0.26) a:must("Shop.gamble", k) end
same("после лавок")

---------------------------------------------------------------- развитие
local ptsBefore = char.attrPts
T.srv(function() P:set("char/attrPts", 30) end)
a:must("Char.attr", "str", 10)
ok(char.attrPts == 20, "атрибуты вложены")
a:must("Char.respecAttr")
ok(char.attrPts == 3 * 39, "сброс атрибутов", char.attrPts)
T.srv(function() P:set("char/passivePts", 60) end)
-- идём к ближайшим крупным узлам
local target
for id, n in Tree.nodes do if n.kind == "socket" then
	local path = Tree.path(char.passive, char.class, id)
	if path and #path > 0 and (not target or #path < #target) then target = path end
end end
ok(target ~= nil, "путь к гнезду древа найден")
a:must("Tree.alloc", target)
local node = target[#target]
ok(char.passive[node] and char.passivePts == 60 - #target, "узлы взяты")
a:no("err_path", "Tree.alloc", { "нет" })
local jr = item({ want = "jewel", il = 30, r = 3 })
a:must("Tree.jewel", node, jr)
ok(char.jewels[node] ~= nil, "самоцвет древа вставлен")
a:no("err_link", "Tree.refund", target[1])
gold(1e6)
a:must("Tree.refund", node)
ok(char.jewels[node] == nil and not char.passive[node], "узел возвращён, камень вынут")
same("после древа")
-- подкласс
a:no("err_reqs", "Asc.choose", D.ascByClass.warrior[1].id)
T.srv(function() Svc.Grow.trialDone(h, 1) Svc.Grow.trialDone(h, 2) end)
ok(char.ascPts == 4 and char.ascDone == 2, "очки подкласса за испытания", char.ascPts)
T.run(0.6)
a:must("Asc.choose", D.ascByClass.warrior[1].id)
a:must("Asc.alloc", "1_1")
a:must("Asc.alloc", "1_2")
a:no("err_path", "Asc.alloc", "2_2")
gold(1e7)
T.run(1)
a:must("Asc.choose", D.ascByClass.warrior[2].id)
ok(char.ascPts == 4 and next(char.ascNodes) == nil, "смена подкласса возвращает очки")
-- навыки
npc("orsin")
local foreign
for _, sk in D.list.skills do if sk.cls and table.find(sk.cls, "mage") and not table.find(sk.cls, "warrior") and not sk.ult and not sk.hid and sk.lvl <= 20 then foreign = sk break end end
a:must("Skill.learn", foreign.id)
a:must("Skill.bar", 5, foreign.id)
ok(char.bar["5"] == foreign.id, "чужой навык на панели")
a:no("err_slot", "Skill.bar", 6, foreign.id)
local SC = T.req(T.RS.Shared.Game.SkillCalc)
local fit
for _, x in D.list.runes do if SC.runeFits(x, foreign) then fit = x break end end
give({ [Items.runeId(fit.id, 1)] = 2 })
a:must("Skill.rune", foreign.id, 1, Items.runeId(fit.id, 1))
ok(char.skills[foreign.id].runes["1"] ~= nil, "руна в навыке")
a:no("err_slot", "Skill.rune", foreign.id, 4, Items.runeId(fit.id, 1))
a:must("Skill.rune", foreign.id, 1)
give({ book_skill = 3 })
a:must("Inv.use", "book_skill", foreign.id)
ok(char.skills[foreign.id].lvl > 1 or char.skills[foreign.id].xp > 0, "книга навыка", char.skills[foreign.id].xp)
-- зелья
npc("fennick")
give({ moonherb = 1000, ichor = 1000, frost_salt = 1000, ember_ash = 1000 })
for _, f in D.list.flasks do
	T.run(0.3)
	local good, e = a:call("Flask.up", f.id)
	ok(good or e == "err_level", "зелье " .. f.id, e)
end
a:must("Flask.set", 3, "life")
ok(char.flasks["3"].id == "life", "зелья меняются местами")
T.srv(function() h.hp = 10 Svc.Hero.fillFlasks(h) end)
a:send("Flask", 3)
T.run(4)
ok(h.hp > 20, "зелье лечит", h.hp)
for _, id in { "bread", "elixir_xp", "scroll_town" } do
	if D.materials[id] then
		give({ [id] = 1 })
		T.run(0.3)
		a:must("Inv.use", id)
	end
end
same("после развития")

---------------------------------------------------------------- спутники
npc("twig")
gold(1e9)
for i = 1, 20 do
	T.run(0.6)
	local good, id = a:call("Pet.egg")
	if not good then ok(id == "err_max", "яйца закончились", id) break end
end
local pets = P.data.acc.pets
local first = next(pets)
a:must("Pet.set", first)
give({ stew = 50 })
a:must("Pet.feed", first, "stew", 50)
ok(pets[first].lvl > 1, "спутник вырос", pets[first].lvl)
ok(string.find(p:GetAttribute("Pet") or "", first, 1, true) ~= nil, "спутник виден другим")

---------------------------------------------------------------- подарки, коды, настройки, достижения
s = a:must("Login.claim")
ok(s and s.i == 1 and #s.got > 0, "подарок за вход")
T.run(1)
a:no("err_taken", "Login.claim")
T.run(1)
a:must("Code.use", " hearth ")
T.run(2)
a:no("err_taken", "Code.use", "HEARTH")
T.run(2)
a:no("err_code", "Code.use", "NOPE")
local claimed = 0
for _, ac in D.list.achievements do
	T.run(0.21)
	if a:call("Ach.claim", ac.id) then claimed += 1 end
end
ok(claimed > 0, "достижения выдают награды", claimed)
local title = next(P.data.acc.titles)
if title then
	a:must("Set.title", title)
	ok(p:GetAttribute("Title") == title, "титул виден другим", p:GetAttribute("Title"))
end
a:no(nil, "Set.set", "нет", true)
ok(a:call("Inspect", 101), "осмотр игрока")
a:no("err_player", "Inspect", 5)

---------------------------------------------------------------- потерянное
T.srv(function() Svc.Loot.lose(P, Items.make(Svc.Loot.rng, { want = "ring", il = 5, r = 4, id = "lost1" })) end)
local key = next(P.data.acc.lost)
ok(key ~= nil, "вещь в потерянном")
npc("griznak")
a:must("Lost.take", key)
ok(P.data.acc.lost[key] == nil, "вещь возвращена")
same("перед выходом")

---------------------------------------------------------------- выход, сохранение, повторный вход
a:must("Char.menu")
ok(Svc.Hero.of[p] == nil, "герой убран")
T.run(3)
a:must("Char.play", "2")
T.wait(function() return Svc.Hero.of[p] and Svc.Hero.of[p].space end, 8)
ok(Svc.Hero.of[p] and Svc.Hero.of[p].char.class == "mage", "игра вторым героем")
local copy = T.copy(P.data)
M.removePlayer(p)
T.run(3)
ok(Svc.Profile.of(p) == nil, "профиль закрыт")
local b = T.join("Alpha", 101)
local boot = b:must("Boot")
ok(boot and boot.chars["1"].lvl == copy.chars["1"].lvl and boot.chars["2"] ~= nil, "герои на месте после повторного входа")
local P2 = Svc.Profile.of(b.p)
copy.acc.login, copy.chars["2"].buffs, P2.data.chars["2"].buffs = P2.data.acc.login, nil, nil
local d = T.diff(copy, P2.data)
ok(d == nil, "профиль сохранился без потерь", d)
b:must("Char.delete", "2", "Вторая")
ok(P2.data.chars["2"] == nil, "герой удалён")
T.finish("server_core")
