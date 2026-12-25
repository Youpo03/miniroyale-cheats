--!nocheck
-- Проверка расчётов: предметы, древо, лист героя, навыки. Запуск: lune run tests/calc
local M = require("../tools/sim/roblox")
local makeHero = require("./hero") -- только здесь: внутри M.exec require Lune зависает
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local fails = 0
local function ok(c, name) if not c then fails += 1 print("  ПРОВАЛ: " .. name) end end
M.exec(M.server, function()
	local D = M.require(M.server, RS.Shared.Data)
	local Items = M.require(M.server, RS.Shared.Game.Items)
	local Sheet = M.require(M.server, RS.Shared.Game.Sheet)
	local Tree = M.require(M.server, RS.Shared.Game.Tree)
	local SC = M.require(M.server, RS.Shared.Game.SkillCalc)
	local Rng = M.require(M.server, RS.Shared.Core.Rng)
	local B = D.Balance
	-- предметы
	local rng = Rng.new("test")
	local names = {}
	for i = 1, 3000 do
		local il = rng:int(1, 100)
		local it = Items.make(rng, { il = il, r = rng:int(1, 6), class = D.list.classes[i % 7 + 1].id })
		ok(it ~= nil, "предмет создаётся")
		if it then
			local pre, suf = 0, 0
			for _, a in it.a do if D.affixes[a[1]].kind == "p" then pre += 1 else suf += 1 end end
			ok(pre <= 3 and suf <= 3, "не больше трёх приставок и окончаний")
			ok(#(it.s or {}) <= Items.maxSockets(it), "гнёзд не больше предела")
			local n1, n2 = Items.name(it, "ru"), Items.name(it, "en")
			ok(#n1 > 2 and #n2 > 2, "имя")
			if i <= 14 then table.insert(names, n1 .. " / " .. n2) end
			local c = Items.computed(it)
			ok(Items.score(it) > 0 and Items.value(it) > 0, "оценка")
			local req = Items.req(it)
			ok(req.lvl <= math.max(it.il, Items.base(it).lvl), "требование уровня")
		end
	end
	print(table.concat(names, "\n"))
	for _, u in D.list.uniques do local it = Items.make(rng, { unique = u.id, il = 1 }) ok(it and it.u == u.id, "уник " .. u.id) Items.name(it) end
	for id in D.setPieces do local it = Items.make(rng, { set = id, il = 50 }) ok(it and it.st == id, "комплект " .. id) end
	-- древо
	for _, c in D.list.classes do
		local taken, n = {}, 0
		local target = D.keystones[1][1]
		local path = Tree.path(taken, c.id, target)
		ok(path and #path > 5 and #path < 70, "путь к ключу " .. c.id .. " " .. (path and #path or -1))
		for _, id in path do ok(Tree.canTake(taken, c.id, id), "узел доступен") taken[id] = true end
		ok(not Tree.canDrop(taken, c.id, path[1]), "нельзя убрать середину пути")
		ok(Tree.canDrop(taken, c.id, path[#path]), "можно убрать конец")
	end
	-- средний герой на уровне: автоматический сбор
	local hero = makeHero(D, Items, Tree, Sheet, SC, Rng)
	local MAIN = { warrior = "cleave", paladin = "holy_strike", mage = "fireball", assassin = "viper_strike", ranger = "power_shot", blademaster = "flurry", wanderer = "shard_burst" }
	print(string.format("%-12s %4s %8s %8s %8s %6s %6s %6s %6s", "класс", "ур", "жизнь", "ур/с", "моб хп", "TTK", "ударов", "атрсилы", "крит"))
	for _, lvl in { 1, 5, 10, 20, 30, 45, 60, 80, 100 } do
		for _, c in D.list.classes do
			local h = hero(c.id, lvl, 0.6)
			local s = Sheet.compute({ char = h })
			local runes = {}
			local sl = math.clamp(1 + lvl // 5, 1, 20)
			if lvl >= 10 then table.insert(runes, { "might", 1 + lvl // 30 }) end
			local k = SC.get(s, D.skills[MAIN[c.id]], sl, runes)
			local dps = SC.dps(k)
			local mhp = B.mobLife(lvl)
			local red = B.armourReduction(B.mobArmour(lvl), k.sum) * (k.dmg.phys / math.max(1, k.sum))
			local eff = dps * (1 - red)
			-- сколько ударов моба выдержит
			local hit = B.mobDamage(lvl)
			local taken = hit * (1 - B.armourReduction(s.armour, hit)) * (1 - B.evadeChance(s.evasion, lvl))
			print(string.format("%-12s %4d %8d %8d %8d %6.2f %6.1f %6d %6.1f%%", c.id, lvl, s.life + s.barrier, eff, mhp, mhp / eff, (s.life + s.barrier) / taken, h.attr.str + h.attr.dex + h.attr.int, k.crit))
			ok(s.life > 0 and dps > 0 and dps == dps, "лист " .. c.id)
		end
	end
	-- все навыки считаются на всех листах
	local h = hero("wanderer", 50, 0.5)
	local s = Sheet.compute({ char = h })
	for _, sk in D.list.skills do
		local k = SC.get(s, sk, 10, {})
		ok(k.sum == k.sum and k.cast > 0 and k.mana >= 0, "навык " .. sk.id)
		SC.dps(k)
	end
end)
for _, e in M.errors do print(e) fails += 1 end
print(fails == 0 and "РАСЧЁТЫ В ПОРЯДКЕ" or "ПРОВАЛОВ: " .. fails)
