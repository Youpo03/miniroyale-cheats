--!nocheck
--[[ Средний герой: собирается сам на любой уровень — атрибуты, вещи, самоцветы, древо, умения. Для расчётов и пробных боёв.
quality 0..1 — насколько хорошо игрок одет для своего уровня (0.5 — обычный: вещи отстают до 6 уровней, заточка к сотому +8; 1 — старательный). ]]
local WANT = {
	warrior = { "attack", "phys", "melee", "w_axe", "w_2h", "dmg" }, paladin = { "fire", "attack", "melee", "w_mace", "dmg" },
	mage = { "spell", "fire", "cspd", "mana", "elem", "crit", "dmg" }, assassin = { "crit", "attack", "void", "poison", "w_dagger", "aspd", "dmg" },
	ranger = { "proj", "attack", "w_bow", "aspd", "crit", "evasion", "dmg" }, blademaster = { "attack", "crit", "w_sword", "aspd", "melee", "dmg" }, wanderer = { "dmg", "elem", "spell", "area" },
}
-- что вставляет игрок: в оружие, в броню, в украшения
local GEMS = { warrior = { "ruby", "ruby", "ruby" }, paladin = { "ruby", "ruby", "ruby" }, mage = { "ruby", "sapphire", "ruby" }, assassin = { "amethyst", "ruby", "ruby" }, ranger = { "emerald", "ruby", "emerald" }, blademaster = { "ruby", "ruby", "emerald" }, wanderer = { "ruby", "ruby", "ruby" } }
return function(D, Items, Tree, Sheet, SC, Rng)
	return function(class, lvl, quality, seed)
		local r = Rng.new(class .. lvl .. (seed or ""))
		local cd = D.classes[class]
		local char = { class = class, lvl = lvl, attr = table.clone(cd.attr), passive = {}, equip = {}, skills = {}, jewels = {} }
		for k, v in cd.perLvl do char.attr[k] += v * (lvl - 1) end
		local best = "str"
		for k, v in cd.attr do if v > cd.attr[best] then best = k end end
		char.attr[best] += math.floor((lvl - 1) * 2)
		char.attr.vit += (lvl - 1)
		-- снаряжение: лучшее из нескольких вещей каждой ячейки
		for _, slot in D.EQUIP_SLOTS do
			local want = if slot == "ring1" or slot == "ring2" then "ring" else slot
			local bs = -1
			local tries = 4 + math.floor(quality * 6)
			for _ = 1, tries do
				local kind = nil
				if slot == "main" then kind = D.bases[cd.gear.main].kind
				elseif slot == "off" then
					kind = cd.gear.off and D.bases[cd.gear.off].kind
					if not kind then break end
				end
				local it = Items.make(r, { il = math.max(1, lvl - r:int(0, math.floor(2 + (1 - quality) * 9))), r = Items.rollRarity(r, lvl, 0, 1 + quality * 3), want = kind or want, class = class })
				if it then
					local sc = Items.score(it)
					if sc > bs then bs = sc char.equip[slot] = it end
				end
			end
			local it = char.equip[slot]
			if it then
				it.up = math.min(12, math.floor(lvl / (15 - 6 * quality)))
				local k = if slot == "main" or slot == "off" then 1 elseif string.find(slot, "ring") or slot == "amulet" or slot == "relic" then 3 else 2
				if it.s then for i = 1, #it.s do it.s[i] = Items.gemId(GEMS[class][k], math.clamp(1 + math.floor(lvl / (22 - 8 * quality)), 1, 7)) end end
			end
		end
		-- древо: ближайшие звёзды, подходящие классу (жадно)
		local pts = lvl - 1 + math.floor(lvl * 0.26)
		local function val(n)
			local v = 0
			for _, m in n.mods do
				for _, w in WANT[class] do if string.find(m[1], w, 1, true) then v += m[2] * (if string.find(m[1], "_more") then 3 else 1) end end
				if m[1] == "life_inc" then v += m[2] * 1.2 end -- здоровье нужно всем
			end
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
end
