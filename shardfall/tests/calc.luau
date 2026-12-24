--!nocheck
-- Проверка расчётов: предметы, древо, лист героя, навыки. Запуск: lune run tests/calc
local M = require("../tools/sim/roblox")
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
	local function hero(class, lvl, quality)
		local r = Rng.new(class .. lvl)
		local cd = D.classes[class]
		local char = { class = class, lvl = lvl, attr = table.clone(cd.attr), passive = {}, equip = {}, skills = {}, jewels = {} }
		for k, v in cd.perLvl do char.attr[k] += v * (lvl - 1) end
		local best = "str" for k, v in cd.attr do if v > cd.attr[best] then best = k end end
		char.attr[best] += math.floor((lvl - 1) * 2)
		char.attr.vit += (lvl - 1)
		-- снаряжение: лучшее из нескольких вещей каждой ячейки
		for _, slot in D.EQUIP_SLOTS do
			local want = if slot == "ring1" or slot == "ring2" then "ring" else slot
			local bs = -1
			local tries = 4 + math.floor(quality * 6)
			for _ = 1, tries do
				local kind = nil
				if slot == "main" then kind = D.bases[cd.gear.main].kind elseif slot == "off" then kind = cd.gear.off and D.bases[cd.gear.off].kind if not kind then break end end
				local it = Items.make(r, { il = math.max(1, lvl - r:int(0, 3)), r = Items.rollRarity(r, lvl, 0, 1 + quality * 3), want = kind or want, class = class })
				if it then
					local sc = Items.score(it)
					if sc > bs then bs = sc char.equip[slot] = it end
				end
			end
			local it = char.equip[slot]
			if it then
				it.up = math.min(10, lvl // 9)
				if it.s then for i = 1, #it.s do it.s[i] = Items.gemId(r:pick(D.list.gems).id, math.clamp(1 + lvl // 16, 1, 6)) end end
			end
		end
		-- древо: ближайшие звёзды, подходящие классу (жадно)
		local pts = lvl - 1 + math.floor(lvl * 0.26)
		local WANT = { warrior = { "life", "attack", "phys", "melee", "armour", "w_axe", "w_2h" }, paladin = { "life", "fire", "armour", "block", "attack", "melee" }, mage = { "spell", "fire", "cspd", "mana", "elem", "crit" }, assassin = { "crit", "attack", "void", "poison", "w_dagger", "aspd" }, ranger = { "proj", "attack", "w_bow", "aspd", "crit", "evasion" }, blademaster = { "attack", "crit", "w_sword", "aspd", "melee" }, wanderer = { "dmg", "life", "elem", "attack" } }
		local function val(n)
			local v = 0
			for _, m in n.mods do for _, w in WANT[class] do if string.find(m[1], w, 1, true) then v += m[2] * (if string.find(m[1], "_more") then 3 else 1) end end end
			return v
		end
		while pts > 0 do
			local bestP, bv
			for _, n in Tree.list do
				if n.kind == "notable" and not char.passive[n.id] then
					local d = (n.x - Tree.nodes[Tree.starts[class]].x) ^ 2 + (n.y - Tree.nodes[Tree.starts[class]].y) ^ 2
					if d < 700 ^ 2 or lvl > 60 then
						local p = Tree.path(char.passive, class, n.id)
						if p and #p <= pts then
							local v = 0
							for _, id in p do v += val(Tree.nodes[id]) end
							v /= #p
							if not bv or v > bv then bestP, bv = p, v end
						end
					end
				end
			end
			if not bestP then break end
			for _, id in bestP do char.passive[id] = true pts -= 1 end
		end
		return char
	end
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
