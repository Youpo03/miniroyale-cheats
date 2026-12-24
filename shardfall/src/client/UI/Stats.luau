--!nonstrict
--[[ Характеристики героя для показа: разделы, строки, пояснения и источники.
Stats.rows(раздел, лист) → { {имя, значение, цвет?, {id характеристик}?, пояснение?}, … }; разделы attack, defence, other.
Stats.sources(id, герой) → { {название, число, цвет}, … } — откуда набралась характеристика. Stats.tip(box, строка) — подсказка строки. ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data, Loc = Ctl.Shared, Ctl.Data, Ctl.Loc
local Format = require(S.Core.Format)
local Items = require(S.Game.Items)
local Sheet = require(S.Game.Sheet)
local SkillCalc = require(S.Game.SkillCalc)
local Text = require(S.Game.Text)
local Tree = require(S.Game.Tree)
local Balance = Data.Balance
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Stats = {}
-- характеристики, у которых есть собственная строка: в списке «остальное» их не повторяем
local OWN = {}
for _, id in { "str", "dex", "int", "vit", "attr_all", "str_inc", "dex_inc", "int_inc", "vit_inc", "life", "life_inc", "life_more", "mana", "mana_inc", "mana_more", "barrier", "barrier_inc", "barrier_more", "armour", "armour_inc", "armour_more", "evasion", "evasion_inc", "evasion_more", "def_inc", "block", "block_eff", "res_fire", "res_cold", "res_light", "res_void", "res_elem", "resmax_fire", "resmax_cold", "resmax_light", "resmax_void", "resmax_all", "life_regen", "life_regen_pct", "mana_regen", "mana_regen_inc", "aspd", "cspd", "mspd", "crit_inc", "crit_flat", "crit_mult", "cdr", "dodge_cd", "dr", "dr_dot", "stun_res", "ail_avoid", "leech", "mana_leech", "thorns", "thorns_inc", "xp", "rarity", "quantity", "gold", "barrier_rate", "barrier_delay" } do OWN[id] = true end
local DEF = { "^life", "^mana", "^barrier", "^armour", "^evasion", "^block", "^res", "^dr", "^dmg_taken", "^thorns", "^stun_res", "^ail_avoid", "^heal", "^flask", "^regen", "^x_life_arm", "^x_mana_bar" }
local OTHER = { "^mspd", "^xp", "^rarity", "^quantity", "^gold", "^dodge", "^light_r", "^magic", "^reserve", "^attr", "^fury" }
local function group(id: string): string
	for _, p in DEF do if string.find(id, p) then return "defence" end end
	for _, p in OTHER do if string.find(id, p) then return "other" end end
	return "attack"
end
local function pct(v: number, d: number?): string return Format.num(v, d or 0) .. "%" end
local function signed(v: number): string return (if v >= 0 then "+" else "−") .. Format.num(math.abs(v), 1) .. "%" end

function Stats.rows(kind: string, s)
	local out = {}
	local function add(...) table.insert(out, { ... }) end
	local lvl = s.lvl
	if kind == "attack" then
		local id = Ctl.Tip.mainSkill()
		local c = Ctl.State.calc(id)
		local own = c.sum > 0
		add(Loc.t(Data.skills[id].name), "≈ " .. Format.short(SkillCalc.dps(c)) .. L(" DPS", " ур/с"), "goldHi", nil, L("Average damage per second of your main attacking skill, with criticals and speed counted.", "Средний урон в секунду главного боевого навыка с учётом критов и скорости."))
		if own then
			add(L("Critical chance", "Шанс крита"), pct(c.crit, 1), nil, { "crit_inc", "crit_flat" }, L("Base chance comes from the weapon or the skill.", "Основа — шанс оружия или навыка."))
		end
		add(L("Critical damage", "Урон крита"), pct(s.critMult), nil, { "crit_mult" }, L("How much a critical hit deals compared to a normal one.", "Сколько наносит критический удар в сравнении с обычным."))
		add(L("Attack speed", "Скорость атаки"), signed(s.aspd), nil, { "aspd" }, L("Dexterity adds a little.", "Немного прибавляет ловкость."))
		add(L("Cast speed", "Скорость чар"), signed(s.cspd), nil, { "cspd" }, L("Intellect adds a little.", "Немного прибавляет интеллект."))
		add(L("Cooldown recovery", "Восстановление навыков"), signed(s.cdr), nil, { "cdr" })
		if s.dmgInc ~= 0 then add(L("All damage", "Весь урон"), signed(s.dmgInc), nil, { "dmg_inc" }) end
		if s.attackInc ~= 0 then add(L("Attack damage", "Урон атак"), signed(s.attackInc), nil, { "attack_inc" }) end
		if s.spellInc ~= 0 then add(L("Spell damage", "Урон чар"), signed(s.spellInc), nil, { "spell_inc" }) end
	elseif kind == "defence" then
		local hit = 6 + lvl * 4
		add(Loc.t("life"), Format.int(s.life), "hpHi", { "life", "life_inc", "life_more", "vit", "str" })
		add(L("   per second", "   в секунду"), Format.num(s.lifeRegen, 1), nil, { "life_regen", "life_regen_pct" })
		add(Loc.t("mana"), Format.int(s.mana), "manaHi", { "mana", "mana_inc", "mana_more", "int" })
		add(L("   per second", "   в секунду"), Format.num(s.manaRegen, 1), nil, { "mana_regen", "mana_regen_inc" })
		if s.barrier > 0 then
			add(Loc.t("barrier"), Format.int(s.barrier), "barrier", { "barrier", "barrier_inc", "barrier_more", "def_inc" }, L("Takes damage before Life and refills after a few seconds without being hit.", "Принимает урон раньше здоровья и сам восстанавливается через несколько секунд без ударов."))
			add(L("   refills after", "   восстановится через"), Format.num(s.barrierDelay, 1) .. L(" s", " с"), nil, { "barrier_delay", "barrier_rate" })
		end
		add(Loc.t("armour"), Format.int(s.armour), nil, { "armour", "armour_inc", "armour_more", "def_inc" }, L("Softens physical hits. Against an ordinary enemy of your level: ", "Смягчает физические удары. Против обычного врага твоего уровня: ") .. "−" .. pct(Balance.armourReduction(s.armour, hit) * 100))
		add(Loc.t("evasion"), Format.int(s.evasion), nil, { "evasion", "evasion_inc", "evasion_more", "def_inc" }, L("Chance to avoid a hit of an enemy of your level: ", "Шанс избежать удара врага твоего уровня: ") .. pct(Balance.evadeChance(s.evasion, lvl) * 100))
		if s.block > 0 then add(L("Block", "Блок"), pct(s.block), nil, { "block" }, L("A blocked hit loses ", "Заблокированный удар теряет ") .. pct(s.blockEff)) end
		for _, t in { "fire", "cold", "light", "void" } do
			local raw, cap = s["resRaw_" .. t], s.resMax[t]
			add(Text.elemName(t), pct(s.res[t]) .. (if raw > cap then ` (+{Format.num(raw - cap, 0)})` else ""), Text.ELEM[t], { "res_" .. t, if t ~= "void" then "res_elem" else "res_void", "resmax_" .. t, "resmax_all" }, L("Part of this damage you do not take. Limit: ", "Доля такого урона, которую ты не получаешь. Предел: ") .. pct(cap))
		end
		if s.dr ~= 0 then add(L("Damage reduction", "Снижение урона"), pct(s.dr), nil, { "dr" }) end
		if s.stunRes > 0 then add(L("Stun resistance", "Стойкость к оглушению"), pct(s.stunRes), nil, { "stun_res" }) end
		if s.ailAvoid > 0 then add(L("Avoid ailments", "Избежать недугов"), pct(s.ailAvoid), nil, { "ail_avoid" }) end
		if s.leech > 0 then add(L("Life leech", "Похищение здоровья"), pct(s.leech, 1), nil, { "leech" }) end
		if s.manaLeech > 0 then add(L("Mana leech", "Похищение маны"), pct(s.manaLeech, 1), nil, { "mana_leech" }) end
		if s.thorns > 0 then add(L("Thorns", "Шипы"), Format.int(s.thorns), nil, { "thorns", "thorns_inc" }) end
	else
		add(L("Movement speed", "Скорость бега"), signed((s.walk / Balance.BASE_WALK - 1) * 100), nil, { "mspd" })
		add(L("Dodge cooldown", "Перезарядка уклонения"), Format.num(s.dodgeCd, 1) .. L(" s", " с"), nil, { "dodge_cd" })
		add(L("Item rarity", "Редкость добычи"), signed(s.add.rarity or 0), nil, { "rarity" })
		add(L("Item quantity", "Количество добычи"), signed(s.add.quantity or 0), nil, { "quantity" })
		add(L("Gold found", "Находимое золото"), signed(s.add.gold or 0), nil, { "gold" })
		add(L("Experience", "Опыт"), signed(s.add.xp or 0), nil, { "xp" })
		if s.minionMax > 0 then add(L("Minion limit", "Предел приспешников"), "+" .. s.minionMax, nil, { "minion_n" }) end
	end
	-- всё остальное, что есть у героя, готовыми строками
	for _, st in Data.list.stats do
		if OWN[st.id] or group(st.id) ~= kind then continue end
		local v = s.add[st.id]
		if v and v ~= 0 then add(Text.stat(st.id, v), nil, "8fb4ff", { st.id })
		elseif s.more[st.id] and math.abs(s.more[st.id] - 1) > 0.001 then add(Text.stat(st.id, (s.more[st.id] - 1) * 100), nil, "8fb4ff", { st.id }) end
	end
	return out
end

--- Источники характеристики id у героя: предметы по одному, остальное — группами.
function Stats.sources(id: string, char)
	local out = {}
	local function sum(mods) local v = 0 for _, m in mods or {} do if m[1] == id then v += m[2] end end return v end
	local function put(name: string, v: number, color) if math.abs(v) > 0.001 then table.insert(out, { name, v, color or "dim" }) end end
	put(L("Attributes of the hero", "Свои атрибуты героя"), char.attr[id] or 0)
	for _, slot in Data.EQUIP_SLOTS do
		local it = char.equip[slot]
		if it then
			local v = 0
			Items.each(it, function(st, x) if st == id and not Items.LOCAL[st] then v += x end end)
			put(Items.name(it), v, Balance.RARITY[it.r].color)
		end
	end
	local tree, jew = 0, 0
	for node in char.passive do
		local n = Tree.nodes[node]
		if n then
			tree += sum(n.mods)
			if n.kind == "socket" and char.jewels[node] then Items.each(char.jewels[node], function(st, x) if st == id then jew += x end end) end
		end
	end
	local start = Tree.nodes[Tree.starts[char.class]]
	put(L("Passive tree", "Древо умений"), tree + sum(start and start.mods), "c8b090")
	put(L("Tree jewels", "Самоцветы древа"), jew, "c8b090")
	local asc = char.asc and Data.ascendancies[char.asc]
	if asc then
		local v = 0
		for i, br in asc.branches do for j = 1, 4 do if char.ascNodes[`{i}_{j}`] then v += sum(if j % 2 == 1 then br.s else br[j // 2][3]) end end end
		put(Loc.t(asc.name), v, asc.color)
	end
	local rs = 0
	for _, r in Sheet.resonances(char.equip) do rs += sum(r.mods) end
	put(L("Gem resonances", "Резонансы камней"), rs, "9ff0c8")
	for set, n in Sheet.setCounts(char.equip) do
		local v = 0
		for k = 2, n do v += sum(Data.sets[set].bonus[k]) end
		put(Loc.t(Data.sets[set].name), v, "8fe06a")
	end
	local src = Ctl.State.source()
	if src.pet then
		local p = Data.pets[src.pet.id]
		local t = (src.pet.lvl - 1) / (Balance.PET_MAX - 1)
		put(Loc.t(p.name), (if p.m1[1] == id then p.m1[2] + (p.m1[3] - p.m1[2]) * t else 0) + (if src.pet.lvl >= 15 and p.m2[1] == id then p.m2[2] else 0), "f0b0d0")
	end
	local g = 0
	for l = 1, math.min(src.guildLvl, #Data.guild.LEVELS) do g += sum(Data.guild.LEVELS[l].mods) end
	put(L("Guild", "Гильдия"), g, "guild")
	return out
end
--- Подсказка: пояснение и источники по каждой связанной характеристике.
function Stats.tip(box, r)
	Ui.text(box, r[1], { size = 15, font = "head", color = r[3] or "goldHi", wrap = true, o = 1 })
	if r[5] then Ui.text(box, r[5], { size = 13, wrap = true, o = 2 }) end
	local n = 3
	for _, id in r[4] or {} do
		local list = Stats.sources(id, Ctl.State.char)
		if #list == 0 then continue end
		n += 1
		local total = 0
		for _, q in list do total += q[2] end
		Ui.text(box, Text.stat(id, total), { size = 12, color = "8fb4ff", wrap = true, o = n })
		for i, q in list do
			if i > 9 then break end
			n += 1
			local v = Format.num(math.abs(q[2]), 1)
			Comp.stat(box, "   " .. q[1], (if q[2] > 0 then "+" else "−") .. v, { nc = q[3], size = 12, o = n, s = Ui.U(1, 0, 0, 16) })
		end
	end
	if n == 3 and not r[5] then Theme.esc("") end
end
return Stats
