--!nonstrict
--[[ Добыча: у каждого героя своя. Предметы и стопки падают на землю, подбираются сами, когда герой рядом; золото и опыт начисляются сразу.
Не подобранное редкое не пропадает: попадает в «Потерянные вещи» у Марты (acc.lost). ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local Items = require(RS.Shared.Game.Items)
local Rng = require(RS.Shared.Core.Rng)
local Net = require(RS.Shared.Core.Net)
local WorldMap = require(RS.Shared.Game.WorldMap)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Loot = {}
local Clock, Combat, Relay
local rng = Rng.new(os.clock() * 7919e3 % 1e9 + 17)
Loot.rng = rng
local floor, max, min = math.floor, math.max, math.min
local random = math.random
local drops = {} -- герой -> { [номер] = запись }
Loot.drops = drops
local dropId = 0
local LIFE = 240 -- секунд лежит добыча
local LOST_MAX = 24

---------------------------------------------------------------- на земле
--- d = { item = предмет } или { stack = id, n = число }
function Loot.drop(h, d, x: number, z: number)
	dropId = dropId % 1000000 + 1
	local id = dropId
	local sp = h.space
	if not sp then return end
	-- разлетается вокруг точки
	local ang, r = random() * 6.283, 2 + random() * 5
	local tx, tz = sp:cast(x, z, x + math.cos(ang) * r, z + math.sin(ang) * r, false)
	d.id, d.x, d.z, d.t, d.space = id, tx, tz, Clock.now, sp
	drops[h] = drops[h] or {}
	drops[h][id] = d
	local info
	if d.item then
		local it = d.item
		info = { it.b, it.r, it.u or it.st or false, it.il, it.n or 0 }
	else info = { d.stack, d.n } end
	Relay.to(h, { "drop", id, info, floor(tx * 10) / 10, floor(sp:height(tx, tz) * 10) / 10, floor(tz * 10) / 10, floor(x * 10) / 10, floor(z * 10) / 10, d.item ~= nil })
	return id
end

--- Считается ли вещь ценной: такое нельзя терять.
local function precious(it): boolean return it.r >= 4 or it.u ~= nil or it.st ~= nil end
Loot.precious = precious
--- Кладёт вещь в «потерянное».
function Loot.lose(P, it)
	local lost = P.data.acc.lost
	local free, oldest, on = nil, nil, 0
	local n = 0
	for k in lost do
		n += 1
		local i = tonumber(k) or 0
		if oldest == nil or i < oldest then oldest = i end
		on = max(on, i)
	end
	if n >= LOST_MAX then P:set("acc/lost/" .. oldest, nil) end
	free = on + 1
	P:set("acc/lost/" .. free, it)
end

--- Учитывает находку в счётчиках и коллекции.
local function found(h, it)
	local pl = h.player
	if it.r >= 5 then Svc.Progress.add(pl, "legendaries", 1) end
	if it.u then
		if not h.P.data.acc.known.uq or not h.P.data.acc.known.uq[it.u] then
			h.P:set("acc/known/uq/" .. it.u, true)
			local n = 0
			for _ in h.P.data.acc.known.uq do n += 1 end
			Svc.Progress.max(pl, "uniqueKinds", n)
		end
	end
	if it.st and not (h.P.data.acc.known.set and h.P.data.acc.known.set[string.gsub(it.st, "/", ":")]) then h.P:set("acc/known/set/" .. string.gsub(it.st, "/", ":"), true) end
	if it.r >= 5 or it.u then Svc.Session.news(h, "found", { n = it.n, b = it.b, r = it.r, u = it.u, st = it.st, il = it.il }) end
end

--- Подбирает запись. false — нет места.
local function take(h, d): boolean
	if d.stack then
		h.P:give(d.stack, d.n)
		Loot.stackSeen(h, d.stack)
		return true
	end
	local it = d.item
	local auto = h.P.data.acc.settings.autoSalvage or 0
	if it.r <= auto and not it.u and not it.st then
		Svc.Inv.salvageItem(h, it)
		return true
	end
	if not Svc.Inv.add(h, it) then return false end
	found(h, it)
	return true
end
--- Первое получение руны — для достижения.
function Loot.stackSeen(h, id: string)
	local r = Items.parseRune(id)
	if r and not (h.P.data.acc.known.rune and h.P.data.acc.known.rune[r.id]) then
		h.P:set("acc/known/rune/" .. r.id, true)
		local n = 0
		for _ in h.P.data.acc.known.rune do n += 1 end
		Svc.Progress.max(h.player, "runeKinds", n)
	end
	local _, cut = Items.parseGem(id)
	if cut and cut >= #Data.gemCuts then Svc.Progress.add(h.player, "eternalGems", 1) end
end

function Loot.pick(h, id: number)
	local l = drops[h]
	local d = l and l[id]
	if not d or h.dead or d.space ~= h.space then return end
	if take(h, d) then
		l[id] = nil
		Relay.to(h, { "got", id })
	else
		if (h.fullT or 0) < Clock.now then
			h.fullT = Clock.now + 8
			Net.fire(h.player, "Toast", "err_full")
		end
	end
end
--- Выдать напрямую: в сумку, а если нет места — в «потерянное».
function Loot.give(h, it)
	if Svc.Inv.add(h, it) then found(h, it) else
		Loot.lose(h.P, it)
		Net.fire(h.player, "Toast", "to_lost")
	end
end
function Loot.giveStack(h, id: string, n: number)
	h.P:give(id, n)
	Loot.stackSeen(h, id)
end
--- Убирает всё, что лежит: ценное — в «потерянное».
function Loot.clear(h)
	local l = drops[h]
	drops[h] = nil
	if not l then return end
	for id, d in l do
		if d.item and precious(d.item) then Loot.lose(h.P, d.item) elseif d.stack then h.P:give(d.stack, d.n) end
		Relay.to(h, { "got", id })
	end
end

---------------------------------------------------------------- броски
local function rollOrb(lvl: number): string
	local pool = {}
	for _, m in Data.list.materials do if m.kind == "orb" and lvl >= m.lvl then table.insert(pool, m) end end
	return rng:weighted(pool, "w").id
end
Loot.rollOrb = rollOrb
local function rollGem(lvl: number, bonus: number?): string
	local g = rng:pick(Data.list.gems)
	local top = 1 + floor(lvl / 13)
	local cut = top - (if rng:chance(0.55) then 1 else 0) - (if rng:chance(0.35) then 1 else 0) + (bonus or 0)
	return Items.gemId(g.id, math.clamp(cut, 1, #Data.gemCuts - 1))
end
Loot.rollGem = rollGem
local function rollRune(lvl: number, bonus: number?): string
	local r = rng:pick(Data.list.runes)
	local top = 1 + floor(lvl / 22)
	local t = top - (if rng:chance(0.6) then 1 else 0) + (bonus or 0)
	return Items.runeId(r.id, math.clamp(t, 1, 5))
end
Loot.rollRune = rollRune

--- Чего герою не хватает: пустая ячейка или вещь, из которой он давно вырос. Только в начале пути.
local NEED = { "main", "helm", "chest", "gloves", "boots", "belt", "cloak", "amulet", "ring1", "ring2" }
local function lacking(h): string?
	local lvl, equip = h.char.lvl, h.char.equip
	if lvl > 16 then return nil end
	local out = {}
	for _, s in NEED do
		if not equip[s] or lvl - equip[s].il > (if s == "main" then 3 else 5) then table.insert(out, if s == "ring1" or s == "ring2" then "ring" else s) end
	end
	return if #out > 0 then rng:pick(out) else nil
end
--- Случайный предмет для героя. bonus — множитель редкости источника.
function Loot.rollItem(h, lvl: number, bonus: number?, want: string?, minR: number?)
	local il = max(1, floor(lvl + rng:int(-2, 2)))
	if not want and rng:chance(0.5) then want = lacking(h) end
	local class = if rng:chance(if h.char.lvl <= 16 then 0.85 else 0.65) then h.char.class else nil
	local rare = (h.sheet.add.rarity or 0)
	local r = max(minR or 1, Items.rollRarity(rng, il, rare, bonus))
	local luck = min(1, ((bonus or 1) - 1) * 0.05)
	-- уникальные и комплекты
	if r >= 5 or (r == 4 and rng:chance(0.12)) then
		if rng:chance(0.45) then
			local pool = {}
			for _, u in Data.list.uniques do
				local b = Data.bases[u.base]
				local ul = u.lvl or b.lvl
				local src = if u.from == "any" then 1 elseif u.from == "abyss" then (if h.space and h.space.abyss then 1.5 else 0) else 0.12
				if ul <= il + 2 and u.r <= r and src > 0 then table.insert(pool, { u = u, w = u.w * src / (1 + max(0, il - ul) * 0.05) }) end
			end
			if #pool > 0 then return Items.make(rng, { il = il, unique = rng:weighted(pool, "w").u.id }) end
		elseif rng:chance(0.55) then
			local pool = {}
			for id, p in Data.setPieces do
				if p.base.lvl <= il + 2 and (p.set.lvl or 1) <= il + 2 then table.insert(pool, { id = id, w = (if p.set.class == h.char.class then 3 else 1) / (1 + max(0, il - p.base.lvl) * 0.05) }) end
			end
			if #pool > 0 then
				table.sort(pool, function(a, b) return a.id < b.id end)
				return Items.make(rng, { il = il, r = max(4, r), set = rng:weighted(pool, "w").id, luck = luck })
			end
		end
	end
	return Items.make(rng, { il = il, r = r, want = want, class = class, luck = luck })
end

--- Уникальная вещь босса, если у него есть своя.
local function bossUnique(h, bossId: string, lvl: number)
	local pool = {}
	for _, u in Data.list.uniques do if u.from == bossId then table.insert(pool, u) end end
	if #pool == 0 then return nil end
	return Items.make(rng, { il = max(lvl, 1), unique = rng:pick(pool).id })
end

---------------------------------------------------------------- монстры
function Loot.gold(h, amount: number, x: number?, z: number?)
	amount = floor(amount * (1 + (h.sheet.add.gold or 0) / 100) * Config.RATE_GOLD + 0.5)
	if amount <= 0 then return end
	h.P:set("char/gold", h.char.gold + amount)
	Svc.Progress.add(h.player, "goldEarned", amount)
	Relay.to(h, { "gold", amount, x and floor(x * 10) / 10, z and floor(z * 10) / 10 })
end

--- Кто получает награду за моба: { герой = доля }
local function sharers(m)
	local out, n = {}, 0
	local sp = m.space
	if not sp then return out, 0 end
	if sp.dungeon then
		for _, h in sp.heroes do
			out[h] = 1
			n += 1
		end
		return out, n
	end
	for pl, dmg in m.contrib do
		local h = Svc.Hero.of[pl]
		if h and h.space == sp and not out[h] and dmg >= m.maxHp * (if m.boss then 0.004 else 0.03) then
			out[h] = 1
			n += 1
			for _, a in Svc.Party.allies(h, 150) do
				if not out[a] then
					out[a] = 1
					n += 1
				end
			end
		end
	end
	return out, n
end
Loot.sharers = sharers

function Loot.mobDied(m, killer)
	local sp = m.space
	local d = m.def
	local list, n = sharers(m)
	if n == 0 then return end
	local x, z, lvl = m.x, m.z, m.lvl
	local noloot = m.noloot
	local place = m.camp and m.camp.place
	local region = if m.camp then m.camp.region elseif sp.kind == "world" then WorldMap.regionAt(x, z) else nil
	local ev = { k = "kill", id = d.id, fam = d.fam, region = region, place = place, elite = m.elite, boss = m.boss, world = d.world }
	local cost = if d.life >= 2.4 then 2 elseif d.life < 0.6 then 0.5 else 1
	local share = if sp.dungeon then 1 + Balance.PARTY_XP * (n - 1) else 1 / math.sqrt(n)
	if m.boss then share = 1 end
	local q = (sp.lootMul or 1) * Config.RATE_LOOT
	local gold6 = false
	local lootBonus = 1
	if m.traits then for _, id in m.traits do
		local t = Data.elites[id]
		if t.gold then gold6 = true end
		if t.loot then lootBonus *= t.loot end
	end end
	for h in list do
		local mul = share * (if noloot == true then 0 elseif noloot == "less" then 0.25 else 1)
		local eff = Balance.xpPenalty(h.lvl, lvl)
		local dropMul = mul * (if eff < 0.5 then 0.35 else 1) * lootBonus
		-- опыт
		local xp = Balance.mobXp(lvl) * d.xp * (if m.elite then 5 else 1) * (sp.xpMul or 1) * mul
		Svc.Hero.xp(h, xp, lvl)
		-- счётчики
		Svc.Progress.add(h.player, "kills", 1)
		if m.elite then Svc.Progress.add(h.player, "elites", 1) end
		Svc.Quest.event(h.player, ev)
		Svc.Progress.beast(h, m)
		Svc.Hero.charge(h, if m.boss then 9 elseif m.elite then 1 else 0.125 * cost)
		if h.sheet.add.lok and h.sheet.add.lok > 0 then Combat.heal(h, h.sheet.add.lok * h.sheet.heal) end
		if h.sheet.add.mok and h.sheet.add.mok > 0 then h.mp = min(h.maxMp, h.mp + h.sheet.add.mok) end
		Svc.Pet.gain(h, (if m.boss then 25 elseif m.elite then 5 else 1) * mul)
		-- золото
		if mul > 0 and (m.boss or m.elite or rng:chance(0.42 * cost)) then
			local g = Balance.gold(lvl) * rng:float(0.7, 1.3) * (if m.boss then 40 elseif m.elite then 5 else 1) * cost ^ 0.5 * (if gold6 then 6 else 1) * (if d.id == "gold_goblin" then 60 else 1)
			Loot.gold(h, g * mul * (if eff < 0.5 then 0.4 else 1) * math.sqrt(q), x, z)
		end
		if d.drop and mul > 0 and rng:chance(0.24 * cost * dropMul) then Loot.drop(h, { stack = d.drop, n = rng:int(1, if m.elite then 4 else 2) }, x, z) end
		if dropMul > 0 then
			if m.boss then
				Loot.boss(h, m, x, z, q)
			elseif m.elite or d.id == "gold_goblin" then
				local big = d.id == "gold_goblin"
				for _ = 1, floor((if big then 3 else 1) * q + rng:float() * 0.999 + (if rng:chance(0.45) then 1 else 0)) do Loot.drop(h, { item = Loot.rollItem(h, lvl, if big then 5 else 3) }, x, z) end
				if rng:chance(0.45 * dropMul) then Loot.drop(h, { stack = rollOrb(lvl), n = 1 }, x, z) end
				if rng:chance(0.25 * dropMul) then Loot.drop(h, { stack = rollGem(lvl), n = 1 }, x, z) end
				if rng:chance(0.08 * dropMul) then Loot.drop(h, { stack = rollRune(lvl), n = 1 }, x, z) end
				if sp.dungeon and rng:chance(0.05 * dropMul) then Loot.drop(h, { stack = "key_vault", n = 1 }, x, z) end
			else
				-- первые уровни щедрее: герою нужно одеться
				local p = 0.12 * cost * dropMul * q * (1 + 0.8 * math.clamp((15 - h.char.lvl) / 12, 0, 1))
				if rng:chance(p) then Loot.drop(h, { item = Loot.rollItem(h, lvl, 1) }, x, z) end
				if rng:chance(0.035 * cost * dropMul * q) then Loot.drop(h, { stack = rollOrb(lvl), n = 1 }, x, z) end
				if rng:chance(0.025 * cost * dropMul * q) then Loot.drop(h, { stack = rollGem(lvl), n = 1 }, x, z) end
				if rng:chance(0.007 * cost * dropMul * q) then Loot.drop(h, { stack = rollRune(lvl), n = 1 }, x, z) end
			end
		end
	end
	if m.boss then
		for h in list do Svc.Progress.boss(h, d) end
		if d.world then Svc.World.bossDied(m, list) end
	end
	if d.id == "gold_goblin" then for h in list do Svc.Progress.add(h.player, "goldGoblins", 1) end end
end

--- Добыча босса одному герою.
function Loot.boss(h, m, x: number, z: number, q: number)
	local lvl = m.lvl
	local world = m.def.world
	local count = floor((if world then 4 else 3) * math.sqrt(q) + rng:float() * 1.5 + 0.5)
	Loot.drop(h, { item = Loot.rollItem(h, lvl, 8, nil, 3) }, x, z)
	for _ = 2, count do Loot.drop(h, { item = Loot.rollItem(h, lvl, 5, nil, 2) }, x, z) end
	local own = bossUnique(h, m.def.id, lvl)
	if own and rng:chance((if world then 0.16 else 0.07) * math.sqrt(q)) then Loot.drop(h, { item = own }, x, z) end
	for _ = 1, rng:int(2, 3) do Loot.drop(h, { stack = rollOrb(lvl), n = 1 }, x, z) end
	for _ = 1, rng:int(1, 2) do Loot.drop(h, { stack = rollGem(lvl, if rng:chance(0.3) then 1 else 0), n = 1 }, x, z) end
	if rng:chance(0.5) then Loot.drop(h, { stack = rollRune(lvl, if rng:chance(0.2) then 1 else 0), n = 1 }, x, z) end
	if lvl >= 40 and rng:chance(if world then 0.8 else 0.3) then Loot.drop(h, { stack = "abyss_core", n = 1 }, x, z) end
	if lvl >= 55 and rng:chance(0.5) then Loot.drop(h, { stack = "seal_abyss", n = 1 }, x, z) end
	if world and rng:chance(0.1) then Loot.drop(h, { stack = "sigil_boss", n = 1 }, x, z) end
	for _, p in Data.list.pets do
		if p.src == m.def.id and not h.P.data.acc.pets[p.id] and rng:chance(0.05 * math.sqrt(q)) then Svc.Pet.unlock(h, p.id) end
	end
end
--- Самоцвет от эффекта «находит камни».
function Loot.gemDrop(h, m) Loot.drop(h, { stack = rollGem(m.lvl or h.lvl), n = 1 }, m.x, m.z) end

--- Разбитая бочка или ваза.
function Loot.objectBroken(m, h)
	if not h then return end
	local x, z, lvl = m.x, m.z, m.lvl
	if rng:chance(0.5) then Loot.gold(h, Balance.gold(lvl) * rng:float(0.6, 1.6), x, z) end
	if rng:chance(0.05) then Loot.drop(h, { stack = rollGem(lvl), n = 1 }, x, z) end
	if rng:chance(0.05) then Loot.drop(h, { stack = "orb_quality", n = 1 }, x, z) end
	if rng:chance(0.08) then Svc.Hero.charge(h, 1) end
end

--- Содержимое сундука. tier 1..5.
function Loot.chest(h, tier: number, lvl: number, x: number, z: number)
	local q = math.sqrt(h.space and h.space.lootMul or 1)
	Loot.gold(h, Balance.gold(lvl) * (8 + tier * 9) * rng:float(0.8, 1.2), x, z)
	for _ = 1, floor((0.6 + tier * 0.6) * q + rng:float()) do Loot.drop(h, { item = Loot.rollItem(h, lvl, 1 + tier * 1.3, nil, if tier >= 4 then 3 elseif tier >= 2 then 2 else 1) }, x, z) end
	for _ = 1, floor(tier * 0.6 + rng:float()) do Loot.drop(h, { stack = rollOrb(lvl), n = 1 }, x, z) end
	if rng:chance(0.25 + tier * 0.12) then Loot.drop(h, { stack = rollGem(lvl, if tier >= 4 then 1 else 0), n = 1 }, x, z) end
	if rng:chance(0.04 + tier * 0.06) then Loot.drop(h, { stack = rollRune(lvl), n = 1 }, x, z) end
	Loot.drop(h, { stack = "scrap", n = rng:int(2, 3 + tier * 2) }, x, z)
end

---------------------------------------------------------------- подбор
local function collect()
	local now = Clock.now
	for h, l in drops do
		if h.gone then
			drops[h] = nil
			continue
		end
		local r = 7 * (1 + (h.sheet.add.pickup or 0) / 100)
		local set = h.P.data.acc.settings
		for id, d in l do
			if d.space ~= h.space or now - d.t > LIFE then
				l[id] = nil
				if d.item and precious(d.item) then
					Loot.lose(h.P, d.item)
					Net.fire(h.player, "Toast", "to_lost")
				elseif d.stack then h.P:give(d.stack, d.n) end
				Relay.to(h, { "got", id })
			elseif d.item and (set.autoLoot == false or d.item.r < (set.lootMin or 1) and not d.item.u and not d.item.st) then
				continue -- игрок сам решает, что поднимать: такое берут щелчком (Pick)
			elseif not h.dead and now - d.t > 0.55 and (d.wait or 0) < now then
				local dx, dz = d.x - h.x, d.z - h.z
				if dx * dx + dz * dz < r * r then
					Loot.pick(h, id)
					if l[id] then d.wait = now + 2 end
				end
			end
		end
	end
end
Loot.collect = collect

function Loot.init()
	Clock, Combat, Relay = Svc.Clock, Svc.Combat, Svc.Relay
	Net.on("Pick", { "int" }, 12, function(player, id)
		local h = Svc.Hero.of[player]
		local d = h and drops[h] and drops[h][id]
		if d and (d.x - h.x) ^ 2 + (d.z - h.z) ^ 2 < 24 ^ 2 then Loot.pick(h, id) end
	end)
	-- забрать потерянную вещь у Марты
	Net.handle("Lost.take", { "string" }, 5, function(player, key)
		local h = Svc.Hero.of[player]
		if not h or not Svc.World.nearNpc(h, "stash") then return false, "err_far" end
		local it = h.P.data.acc.lost[key]
		if not it then return false, "err_item" end
		if not Svc.Inv.add(h, it) then return false, "err_full" end
		h.P:set("acc/lost/" .. key, nil)
		return true
	end)
end
function Loot.start() Clock.every(0.15, collect) end
return Loot
