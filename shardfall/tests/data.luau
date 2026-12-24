--!nocheck
-- Проверка данных: все ссылки между таблицами существуют. Запуск: lune run tests/data
local M = require("../tools/sim/roblox")
M.quiet = false
M.loadProject("default.project.json", ".")
local RS = M.game:GetService("ReplicatedStorage")
local errs = {}
local function E(...) local t = {} for _, v in { ... } do table.insert(t, tostring(v)) end table.insert(errs, table.concat(t, " ")) end
M.exec(M.server, function()
	local D = M.require(M.server, RS.Shared.Data)
	local counts = {}
	for k, l in D.list do table.insert(counts, k .. "=" .. #l) end
	table.sort(counts)
	print(table.concat(counts, " "))
	local function loc(x, where) if type(x) ~= "table" or type(x.en) ~= "string" or type(x.ru) ~= "string" or x.en == "" or x.ru == "" then E("нет перевода:", where) end end
	local function mods(list, where)
		if type(list) ~= "table" then return E("не список модов", where, list) end
		for i, m in list do
			if type(m) ~= "table" or not D.stats[m[1]] then E("нет характеристики", tostring(type(m) == "table" and m[1] or m), "в", where)
			elseif m[2] == nil then E("нет значения", m[1], where) end
		end
	end
	local TYPES = { phys = 1, fire = 1, cold = 1, light = 1, void = 1 }
	for id, s in D.stats do if not s.en or not s.ru or not ({ add = 1, more = 1, max = 1, flag = 1 })[s.agg] then E("плохая характеристика", id) end end
	for _, b in D.list.bases do
		if not b.name then
			if not b.adj or not b.adj.en or not b.adj.m or not b.adj.f or not b.adj.n or not b.adj.p then E("прилагательное", b.id) end
			if not b.noun or not b.noun.g then E("существительное", b.id) end
		else loc(b.name, b.id) end
		mods(b.im or {}, b.id)
		mods(b.imr or {}, b.id)
		if #D.affixList(b) < 6 then E("мало свойств для", b.id, #D.affixList(b)) end
	end
	for _, a in D.list.affixes do
		for _, s in a.stats do if not D.stats[s] then E("аффикс", a.id, s) end end
		if #a.tiers ~= 8 then E("ступени", a.id) end
		if a.kind == "p" then if not a.name.m or not a.name.f or not a.name.n or not a.name.p then E("имя приставки", a.id) end else if not a.name.ru or not a.name.en then E("имя", a.id) end end
	end
	for _, g in D.list.gems do
		if #g.tiers ~= 8 then E("огранки", g.id) end
		for i, t in g.tiers do for _, k in { "w", "a", "j" } do if not t[k] or not D.stats[t[k][1]] then E("самоцвет", g.id, i, k) end end end
	end
	local EFF_ACT = { nova = 1, bolt = 1, chain = 1, zone = 1, buff = 1, heal = 1, barrier = 1, cdr = 1, summon = 1, curse = 1, echo = 1, cull = 1, gemdrop = 1, revive = 1, nocd = 1, extra = 1, meteor = 1 }
	local EFF_ON = { hit = 1, crit = 1, kill = 1, hurt = 1, block = 1, cast = 1, dodge = 1, potion = 1, lowlife = 1, stun = 1, cull = 1, death = 1 }
	local function eff(e, where)
		if not e then return end
		if not EFF_ON[e.on] then E("событие", tostring(e.on), where) end
		if e.act and not EFF_ACT[e.act] then E("действие", tostring(e.act), where) end
		if not e.act then E("нет действия", where) end
		if e.dt and not TYPES[e.dt] then E("стихия", e.dt, where) end
		if e.buff and type(e.buff) == "string" and not D.buffs[e.buff] then E("эффект", e.buff, where) end
		if e.debuff and type(e.debuff) == "string" and not D.buffs[e.debuff] then E("проклятие", e.debuff, where) end
		if e.mob and not D.monsters[e.mob] then E("монстр", e.mob, where) end
	end
	for _, r in D.list.resonances do
		for g in r.need do if not D.gems[g] then E("резонанс", r.id, g) end end
		mods(r.mods or {}, r.id)
		eff(r.eff, r.id)
		loc(r.name, r.id)
		if not r.eff and #(r.mods or {}) == 0 then E("пустой резонанс", r.id) end
	end
	for _, p in D.list.powers do
		loc(p.name, p.id) loc(p.desc, p.id)
		mods(p.mods or {}, p.id)
		eff(p.eff, p.id)
		if not p.eff and not p.mods then E("пустая сила", p.id) end
	end
	for _, u in D.list.uniques do
		if not D.bases[u.base] then E("уникальный", u.id, "основа", u.base) end
		if u.power and not D.powers[u.power] then E("уникальный", u.id, "сила", u.power) end
		mods(u.mods, u.id) loc(u.name, u.id) loc(u.lore, u.id)
		if u.from ~= "any" and u.from ~= "abyss" and not D.monsters[u.from] then E("источник", u.id, u.from) end
		if u.look.model == nil and u.look.color == nil and u.look.glow == nil then E("облик", u.id) end
	end
	for _, s in D.list.sets do
		for i, p in s.pieces do
			if not D.bases[p.base] then E("комплект", s.id, p.base) end
			mods(p.mods, s.id) loc(p.name, s.id)
		end
		for n, b in s.bonus do mods(b, s.id .. n) if n > #s.pieces then E("бонус комплекта", s.id, n) end end
	end
	for _, b in D.list.buffs do
		loc(b.name, b.id)
		for _, m in b.mods or {} do if not D.stats[m[1]] then E("эффект", b.id, m[1]) end end
	end
	for _, f in D.list.flasks do loc(f.name, f.id) loc(f.desc, f.id) if f.buff and not D.buffs[f.buff] then E("зелье", f.id, f.buff) end end
	local STYPE = {}
	for t in string.gmatch("melee slam proj nova target zone chain beam dash leap blink buff summon totem trap spin orbit curse heal flicker", "%a+") do STYPE[t] = true end
	for _, s in D.list.skills do
		loc(s.name, s.id) loc(s.desc, s.id)
		if not STYPE[s.type] then E("вид навыка", s.id, s.type) end
		if s.dt and not TYPES[s.dt] then E("стихия", s.id) end
		for t in s.to or {} do if not TYPES[t] then E("превращение", s.id, t) end end
		for _, m in s.mods or {} do if not D.stats[m[1]] or not m[2] or not m[3] then E("мод навыка", s.id, m[1]) end end
		for _, m in s.allymods or {} do if not D.stats[m[1]] then E("мод союзника", s.id, m[1]) end end
		if s.grant and not D.buffs[s.grant[1]] then E("дар навыка", s.id, tostring(s.grant[1])) end
		if s.debuff and type(s.debuff) == "string" and not D.buffs[s.debuff] then E("проклятие навыка", s.id, s.debuff) end
		if s.mob and not D.monsters[s.mob] then E("призыв", s.id, s.mob) end
		for _, c in s.cls or {} do if not D.classes[c] then E("класс навыка", s.id, c) end end
	end
	for _, r in D.list.runes do
		loc(r.name, r.id) loc(r.desc, r.id)
		for _, m in r.mods do if not D.stats[m[1]] then E("руна", r.id, m[1]) end end
		local fits = 0
		local SC = M.require(M.server, RS.Shared.Game.SkillCalc)
		for _, s in D.list.skills do if SC.runeFits(r, s) then fits += 1 end end
		if fits < 2 then E("руна почти никуда не подходит", r.id, fits) end
	end
	for _, c in D.list.classes do
		loc(c.name, c.id)
		for slot, b in c.gear do if not D.bases[b] then E("снаряжение класса", c.id, b) end end
		for _, s in c.skills do if not D.skills[s] then E("навык класса", c.id, s) end end
		if #(D.ascByClass[c.id] or {}) < 2 then E("мало подклассов", c.id) end
		if not D.skills["ult_" .. c.id] then E("нет ульты", c.id) end
		if #D.skillsByClass[c.id] < 8 then E("мало навыков", c.id, #D.skillsByClass[c.id]) end
	end
	for _, a in D.list.ascendancies do
		if not D.classes[a.class] then E("подкласс", a.id) end
		if #a.branches ~= 3 then E("ветви", a.id, #a.branches) end
		for i, br in a.branches do
			mods(br.s, a.id)
			for j = 1, 2 do
				if not br[j] then E("ветвь", a.id, i, j) else mods(br[j][3], a.id) eff(br[j][4], a.id .. i .. j) end
			end
		end
	end
	for _, c in D.treeClusters do mods(c[5], c[1]) if c[6] then mods(c[6][3], c[1]) end if c[7] then mods(c[7][3], c[1]) end end
	for _, k in D.keystones do mods(k[7], k[1]) end
	local MT = {}
	for t in string.gmatch("melee proj slam line cone leap charge summon zone buff heal barrage ring beam blink pull", "%a+") do MT[t] = true end
	for _, s in D.list.mobSkills do
		if not MT[s.type] then E("приём", s.id, s.type) end
		if s.mob and not D.monsters[s.mob] then E("приём", s.id, s.mob) end
		if s.buff and not D.buffs[s.buff] then E("приём", s.id, s.buff) end
		if s.ail and not D.buffs[s.ail[1]] then E("недуг", s.id, s.ail[1]) end
		if s.dt and not TYPES[s.dt] then E("стихия", s.id) end
	end
	for _, m in D.list.monsters do
		loc(m.name, m.id)
		for _, s in m.skills do if not D.mobSkills[s] then E("монстр", m.id, "приём", s) end end
		if m.drop and not D.materials[m.drop] then E("добыча", m.id, m.drop) end
		if m.split and not D.monsters[m.split] then E("деление", m.id, m.split) end
		for t in m.res do if not TYPES[t] then E("сопротивление", m.id, t) end end
		if not m.hidden then loc(m.lore, m.id) end
	end
	for _, r in D.list.regions do for _, m in r.mobs or {} do if not D.monsters[m[1]] then E("регион", r.id, m[1]) end end end
	for _, p in D.list.places do
		if not D.regions[p.region] then E("место", p.id) end
		if p.secret and not D.secrets[p.secret] then E("секрет", p.id, p.secret) end
		if p.npc and not D.npcs[p.npc] then E("житель", p.id, p.npc) end
		if p.dungeon and not D.dungeons[p.dungeon] then E("подземелье", p.id) end
		if p.boss and not D.monsters[p.boss] then E("босс", p.id) end
		for _, m in p.mobs or {} do if not D.monsters[m[1]] then E("место", p.id, m[1]) end end
		if math.abs(p.x) + p.r > D.world.size.x or math.abs(p.z) + p.r > D.world.size.z then E("за краем мира", p.id) end
		for _, q in D.list.places do if q ~= p and (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 < (q.r + p.r) ^ 2 then E("места пересекаются", p.id, q.id) end end
	end
	for _, r in D.world.roads do if not D.places[r[1]] or not D.places[r[2]] then E("дорога", r[1], r[2]) end end
	for _, d in D.list.dungeons do
		for _, m in d.mobs do if not D.monsters[m[1]] then E("подземелье", d.id, m[1]) end end
		if d.boss ~= "random" and not D.monsters[d.boss] then E("босс подземелья", d.id, d.boss) end
	end
	for _, s in D.list.seals do mods(s.hero or {}, s.id) end
	for _, p in D.list.pets do
		if not D.stats[p.m1[1]] or not D.stats[p.m2[1]] then E("питомец", p.id) end
		loc(p.name, p.id)
	end
	for _, n in D.list.npcs do
		if n.at and not D.places[n.at] then E("житель", n.id, tostring(n.at)) end
		if n.shop and not D.shops[n.shop] then E("лавка", n.id, n.shop) end
		for _, t in n.topics or {} do loc(t[1], n.id) loc(t[2], n.id) if t[3] and not D.quests[t[3]] then E("разговор", n.id, t[3]) end end
		for _, h in n.hi do loc(h, n.id) end
	end
	for _, s in D.list.shops do
		for _, f in s.fixed do if not D.materials[f[1]] then E("лавка", s.id, f[1]) end end
		for _, k in (s.gear and s.gear[2]) or {} do
			local ok = k == "weapon" or k == "armour" or k == "jewelry" or k == "any"
			for _, b in D.list.bases do if b.slot == k or b.kind == k then ok = true end end
			if not ok then E("вид в лавке", s.id, k) end
		end
	end
	-- задания
	local GTARGET = function(t, q)
		if t == "elite" or t == "any" then return end
		local k, v = string.match(t, "^(%a+):(.+)$")
		if k == "fam" then for _, m in D.list.monsters do if m.fam == v then return end end E("семейство", q, v)
		elseif k == "region" then if not D.regions[v] then E("регион", q, v) end
		elseif k == "place" then if not D.places[v] then E("место", q, v) end
		elseif not D.monsters[t] then E("цель", q, t) end
	end
	local ACT = { alloc = 1, socket = 1, resonance = 1, plus5 = 1, rune = 1, dummy = 1, salvage = 1, craft = 1, rift = 1 }
	local function goals(list, q)
		for _, g in list do
			local k = g[1]
			if k == "talk" then if not D.npcs[g[2]] then E("разговор", q, g[2]) end
			elseif k == "visit" or k == "touch" then if not D.places[g[2]] then E("место", q, g[2]) end
			elseif k == "kill" then GTARGET(g[2], q)
			elseif k == "collect" then loc(g[2], q) GTARGET(g[4], q)
			elseif k == "dungeon" then if not D.dungeons[g[2]] and g[2] ~= "any" then E("подземелье", q, g[2]) end
			elseif k == "boss" then if g[2] ~= "world" and not D.monsters[g[2]] then E("босс", q, g[2]) end
			elseif k == "act" then if not ACT[g[2]] then E("действие", q, g[2]) end
			elseif k == "secret" then if not D.secrets[g[2]] then E("находка", q, g[2]) end
			elseif k == "abyss" or k == "asc" then if type(g[2]) ~= "number" then E("число", q) end
			else E("цель задания", q, tostring(k)) end
		end
	end
	local pp = 0
	for _, q in D.list.quests do
		loc(q.name, q.id) loc(q.desc, q.id)
		if q.giver and not D.npcs[q.giver] then E("задание", q.id, q.giver) end
		if q.turnin and not D.npcs[q.turnin] then E("задание", q.id, q.turnin) end
		if q.after and type(q.after) == "string" and not D.quests[q.after] then E("задание", q.id, q.after) end
		if type(q.after) == "table" then for _, a in q.after do if not D.quests[a] then E("задание", q.id, a) end end end
		for _, st in q.steps do goals(st, q.id) end
		local r = q.reward or {}
		pp += r.pp or 0
		for m in r.bag or {} do if not D.materials[m] then E("награда", q.id, m) end end
		if r.pet and not D.pets[r.pet] then E("награда", q.id, r.pet) end
		if r.gem and r.gem[1] ~= "any" and not D.gems[r.gem[1]] then E("награда", q.id, r.gem[1]) end
	end
	print("очков древа за задания:", pp)
	for i, l in D.guild.LEVELS do mods(l.mods or {}, "guild" .. i) if l.pet and not D.pets[l.pet] then E("гильдия", l.pet) end end

	-- древо
	local Tree = M.require(M.server, RS.Shared.Game.Tree)
	local kinds = {}
	for _, n in Tree.list do kinds[n.kind] = (kinds[n.kind] or 0) + 1 end
	print("узлов:", #Tree.list, "связей:", #Tree.edges, "звёзды", kinds.notable, "ключи", kinds.key, "гнёзда", kinds.socket, "малые", kinds.small, "дороги", kinds.road)
	-- связность и наложения
	local seen, q = { start_wanderer = true }, { "start_wanderer" }
	local i = 1
	while q[i] do for _, l in Tree.nodes[q[i]].links do if not seen[l] then seen[l] = true table.insert(q, l) end end i += 1 end
	if #q ~= #Tree.list then E("древо не связно", #q, #Tree.list) end
	local close = 0
	for a = 1, #Tree.list do for b = a + 1, #Tree.list do
		local A, B = Tree.list[a], Tree.list[b]
		local need = 24 + (A.kind == "key" and 14 or A.kind == "notable" and 6 or 0) + (B.kind == "key" and 14 or B.kind == "notable" and 6 or 0)
		local d = math.sqrt((A.x - B.x) ^ 2 + (A.y - B.y) ^ 2)
		if d < need then close += 1 if close <= 12 then E("узлы слишком близко", A.id, B.id, math.floor(d)) end end
	end end
	if close > 0 then E("всего близких пар", close) end
	for _, n in Tree.list do mods(n.mods, n.id) if n.x ~= n.x or n.y ~= n.y then E("координаты", n.id) end end
end)
for _, e in M.errors do E(e) end
print(#errs == 0 and "ДАННЫЕ В ПОРЯДКЕ" or ("ОШИБОК: " .. #errs))
for i, e in errs do if i <= 80 then print(" - " .. string.sub(e, 1, 300)) end end
