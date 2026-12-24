--!nocheck
-- Из чего складывается урон среднего героя: основа, увеличения, множители, крит, темп. lune run tools/dps_parts [уровни] [качество] [классы]
local args = require("@lune/process").args
local M = require("./sim/roblox")
M.quiet = true
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
M.exec(M.server, function()
	local req = function(m) return M.require(M.server, m) end
	local D, Items, Sheet, Tree, SC, Rng = req(RS.Shared.Data), req(RS.Shared.Game.Items), req(RS.Shared.Game.Sheet), req(RS.Shared.Game.Tree), req(RS.Shared.Game.SkillCalc), req(RS.Shared.Core.Rng)
	local hero = require("../tests/hero")(D, Items, Tree, Sheet, SC, Rng)
	local MAIN = { warrior = "cleave", paladin = "holy_strike", mage = "fireball", assassin = "viper_strike", ranger = "power_shot", blademaster = "flurry", wanderer = "shard_burst" }
	print(string.format("%-11s %4s | %8s %6s %6s %6s %6s %6s %5s | %8s | вклад «больше»", "класс", "ур", "основа", "увел%", "×больше", "крит%", "×крит", "×сум", "темп", "ур/с"))
	for _, c in string.split(args[3] or "warrior,paladin,mage,assassin,ranger,blademaster,wanderer", ",") do
		for _, ls in string.split(args[1] or "16,45,80,100", ",") do
			local lvl = tonumber(ls)
			local h = hero(c, lvl, tonumber(args[2] or "0.5"))
			local s = Sheet.compute({ char = h })
			local runes = {}
			if lvl >= 10 then for _, id in { "might", "haste", "precision", "brutality", "penetration" } do if #runes < SC.runeSlots(math.clamp(1 + math.floor(lvl / 5.5), 1, 20)) then table.insert(runes, { id, math.clamp(1 + lvl // 30, 1, 3) }) end end end
			local sk = D.skills[MAIN[c]]
			local k = SC.get(s, sk, math.clamp(1 + math.floor(lvl / 5.5), 1, 20), runes)
			local sumInc = 0
			for t, v in k.dmg do sumInc += v * (1 + 0) end
			local mores = {}
			for id, v in s.more do if v ~= 1 and (string.find(id, "dmg") or string.find(id, "attack") or string.find(id, "spell") or string.find(id, "melee") or string.find(id, "proj") or string.find(id, "speed") or string.find(id, "phys") or string.find(id, "fire") or string.find(id, "cold") or string.find(id, "void") or string.find(id, "area")) then table.insert(mores, `{id}={math.floor(v * 100) / 100}`) end end
			local best = 0
			for t, v in k.typeInc do if k.dmg[t] > 0 and v > best then best = v end end
			local base = 0
			local mul = 1
			for t, v in k.dmg do local b = v / math.max(0.1, 1 + (k.inc + k.typeInc[t]) / 100) base += b end
			local critF = 1 + k.crit / 100 * (k.critMult - 1)
			local w = s.meta.main
			local ws, ad = "", 0
			for _, t in { "phys", "fire", "cold", "light", "void" } do ad += s.add["add_" .. t] or 0 end
			if w then
				local el = 0
				for _, v in w.c.elem do el += v end
				ws = `оружие {math.floor((w.c.phys[1] + w.c.phys[2]) / 2)}+{math.floor(el)} ×{math.floor(w.c.aps * 100) / 100} ур{w.it.il} р{w.it.r} +{w.it.up}; прибавки {math.floor(ad)}; доля {math.floor(k.mult * 100) / 100}; чары {w.c.spell and math.floor(w.c.spell * 100) / 100}`
			end
			table.insert(mores, 1, ws)
			print(string.format("%-11s %4d | %8d %6d %6s %6.1f %6.2f %6.2f %5.2f | %8d | %s", c, lvl, base, k.inc + best, "", k.crit, k.critMult, critF, k.rate, SC.dps(k), table.concat(mores, " ")))
		end
	end
end)
for _, e in M.errors do print(e) end
