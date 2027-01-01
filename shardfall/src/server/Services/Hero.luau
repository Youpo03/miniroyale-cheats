--!nonstrict
--[[ Герой в мире: лист характеристик, здоровье и мана, уровни, эффекты, зелья, гибель и возрождение, перемещение.
Hero.of[player] -> актёр. Положение задаёт клиент (его физика), сервер следит за скоростью и пропастями. ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local Sheet = require(RS.Shared.Game.Sheet)
local SkillCalc = require(RS.Shared.Game.SkillCalc)
local Items = require(RS.Shared.Game.Items)
local WorldMap = require(RS.Shared.Game.WorldMap)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Hero = { of = {}, worldMods = {} }
local Clock, Combat, Relay
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

---------------------------------------------------------------- лист
--- Полный пересчёт: после смены вещей, древа, уровня.
function Hero.rebuild(h)
	local char = h.char
	local pid = h.P.data.acc.pet
	local pet = pid and h.P.data.acc.pets[pid]
	h.lvl = char.lvl
	h.acc = Sheet.build({ char = char, guildLvl = Svc.Guild.levelOf(h.player), pet = pet and { id = pid, lvl = pet.lvl } or nil })
	Hero.refresh(h)
	h.player:SetAttribute("Power", Sheet.power(char))
end
--- Быстрый пересчёт: добавляет временные эффекты к готовому накопителю.
function Hero.refresh(h)
	local now = Clock.now
	local acc = Sheet.fork(h.acc)
	for id, b in h.buffs do
		if b.t > now then
			local d = Data.buffs[id]
			local mods = b.mods or d and d.mods
			if mods then
				for _, m in mods do
					local v = m[2]
					if v == "v" then v = b.v elseif v == "-v" then v = -b.v end
					Sheet.put(acc, m[1], v * (if b.mods then 1 else b.n))
				end
			end
		end
	end
	for _, m in Hero.worldMods do Sheet.putAll(acc, m) end
	if h.space and h.space.heroMods then Sheet.putAll(acc, h.space.heroMods) end
	local s = Sheet.finish(acc)
	local old = h.maxHp
	h.sheet = s
	h.maxHp = s.life
	local reserve = 0
	for id in h.auras do reserve += Data.skills[id].aura or 0 end
	h.reserve = min(90, reserve)
	h.maxMp = max(1, floor(s.mana * (1 - h.reserve / 100)))
	h.maxBarrier = s.barrier
	if old and old > 0 and h.maxHp ~= old and not h.dead then h.hp = max(1, min(h.maxHp, h.hp * (if h.maxHp > old then 1 else h.maxHp / old))) end
	h.hp, h.mp = min(h.hp, h.maxHp), min(h.mp, h.maxMp)
	h.calcs = {}
	h.effBy, h.effV, h.cull = {}, {}, 0
	for _, e in s.eff do
		local on = e.eff.on
		h.effBy[on] = h.effBy[on] or {}
		table.insert(h.effBy[on], e)
		h.effV[e.key] = e.v
		if on == "cull" then h.cull = max(h.cull, if e.eff.valv then 15 else e.eff.pow or 10) end
	end
	h.buffDirty = false
	Hero.vitals(h)
end
function Hero.buffsChanged(h) h.buffDirty = true end
function Hero.vitals(h) h.vit = true end

--- Расчёт навыка для героя (кэшируется до следующего пересчёта листа).
function Hero.calc(h, id: string)
	local c = h.calcs[id]
	if c then return c end
	local sk = Data.skills[id]
	local own = h.char.skills[id]
	local runes = {}
	if own and own.runes then
		local slots = SkillCalc.runeSlots(own.lvl)
		for i = 1, slots do
			local r = own.runes[tostring(i)]
			local d, t = Items.parseRune(r or "")
			if d then table.insert(runes, { d.id, t }) end
		end
	end
	c = SkillCalc.get(h.sheet, sk, own and own.lvl or 1, runes)
	h.calcs[id] = c
	return c
end

---------------------------------------------------------------- опыт
function Hero.xp(h, amount: number, mobLvl: number?, quiet: boolean?)
	local char, P = h.char, h.P
	if char.lvl >= Config.MAX_LEVEL or amount <= 0 then return end
	amount *= Config.RATE_XP * (1 + (h.sheet.add.xp or 0) / 100)
	if mobLvl then amount *= Balance.xpPenalty(char.lvl, mobLvl) end
	amount = max(1, floor(amount + 0.5))
	local xp, lvl = char.xp + amount, char.lvl
	while lvl < Config.MAX_LEVEL and xp >= Balance.xpToNext(lvl) do
		xp -= Balance.xpToNext(lvl)
		lvl += 1
	end
	if lvl >= Config.MAX_LEVEL then xp = 0 end
	local gained = lvl - char.lvl
	P:set("char/xp", xp)
	if not quiet then Relay.to(h, { "xp", amount }) end
	if gained > 0 then
		P:set("char/lvl", lvl)
		P:set("char/attrPts", char.attrPts + Balance.ATTR_PER_LEVEL * gained)
		P:set("char/passivePts", char.passivePts + gained)
		for k, v in Data.classes[char.class].perLvl do P:set("char/attr/" .. k, char.attr[k] + v * gained) end
		Hero.learnNative(h)
		Hero.rebuild(h)
		h.hp, h.mp, h.barrier = h.maxHp, h.maxMp, max(h.barrier, h.maxBarrier)
		h.player:SetAttribute("Level", lvl)
		Relay.near(h.space, h.x, h.z, { "level", h.id, h.player.UserId, lvl })
		Svc.Progress.max(h.player, "maxLevel", lvl)
		if lvl >= 30 then Svc.Progress.classes(h.player) end
		Svc.Session.summary(h)
	end
end
--- Навыки своего класса открываются сами по мере роста.
function Hero.learnNative(h)
	local char, P = h.char, h.P
	local new = {}
	for _, s in Data.skillsByClass[char.class] do
		if s.lvl <= char.lvl and not char.skills[s.id] and not s.hid then
			P:set("char/skills/" .. s.id, { lvl = 1, xp = 0, runes = {} })
			table.insert(new, s.id)
			-- пустая ячейка панели заполняется сразу
			for i = 1, 5 do
				if not s.ult and not char.bar[tostring(i)] then
					P:set("char/bar/" .. i, s.id)
					break
				end
			end
			if s.ult and not char.bar["6"] then P:set("char/bar/6", s.id) end
		end
	end
	if #new > 0 and h.space then Net.fire(h.player, "Learned", new) end
end

---------------------------------------------------------------- урон по герою
function Hero.dodged(_h) end
function Hero.evaded(_h) end
function Hero.wasHit(h, src, total: number, blocked: boolean, pk)
	local now = Clock.now
	h.hurtT, h.combatT = now, now
	if blocked then
		h.blockT = now
		Combat.proc(h, "block", src, total)
	end
	if src and not src.dead and src ~= h then
		local th = h.sheet.thorns
		if th > 0 and src.kind == "mob" and not pk.proj then
			Combat.strike(h, src, Combat.procPk(h, "phys", th))
		end
		Combat.proc(h, "hurt", src, total)
	end
	-- недуги от монстров
	if pk.mobAil and not h.dead and math.random() * 100 < pk.mobAil[2] then Hero.ail(h, pk.mobAil[1], total, src) end
	if pk.stun and not h.dead and math.random() * 100 < pk.stun then Combat.control(h, "stun", 0.9, src) end
	if pk.slow and not h.dead then Combat.buff(h, "slow", 2, { v = -pk.slow }) end
	if not h.dead and h.hp < h.maxHp * Balance.LOW_LIFE and not h.wasLow then
		h.wasLow = true
		Combat.proc(h, "lowlife", src, total)
	end
	Svc.Skills.hurt(h, src, total)
end
function Hero.ail(h, kind: string, dealt: number, src)
	if math.random() * 100 < h.sheet.ailAvoid then return end
	if kind == "freeze" then Combat.control(h, "freeze", 0.9, src)
	elseif kind == "chill" then Combat.buff(h, "chill", 2.5)
	elseif kind == "shock" then Combat.buff(h, "shock", 4)
	elseif kind == "ignite" then Combat.dot(h, "ignite", dealt * 0.22, 4, src)
	elseif kind == "poison" then Combat.dot(h, "poison", dealt * 0.1, 5, src)
	elseif kind == "bleed" then Combat.dot(h, "bleed", dealt * 0.14, 5, src) end
end

--- Последний шанс: воскрешение от вещей и эффект бессмертия.
function Hero.cheatDeath(h, src): boolean
	if Combat.has(h, "undying") then
		h.hp = 1
		return true
	end
	for _, e in h.effBy.death or {} do
		if (h.effCd[e.key] or 0) <= Clock.now then
			h.effCd[e.key] = Clock.now + (e.eff.cd or 120)
			h.hp = h.maxHp * (if e.eff.pctv then e.v else e.eff.pct or 50) / 100
			h.dots = nil
			for _, k in { "ignite", "bleed", "poison", "drain" } do h.buffs[k] = nil end
			Combat.buff(h, "iframe", 1.5)
			Relay.near(h.space, h.x, h.z, { "revive", h.player.UserId, h.x, h.z })
			Hero.vitals(h)
			return true
		end
	end
	return false
end

function Hero.die(h, src)
	if h.dead then return end
	h.dead = true
	h.hp, h.barrier = 0, 0
	h.dots = nil
	for id, b in h.buffs do
		local d = Data.buffs[id]
		if not (d and d.save) then h.buffs[id] = nil end
	end
	h.auras = {}
	h.buffDirty = true
	Svc.Skills.stopAll(h)
	h.player:SetAttribute("Dead", true)
	if h.hum then h.hum.WalkSpeed = 0 end
	h.P:add("char/deaths", 1)
	Svc.Progress.add(h.player, "deaths", 1)
	local killer = src and src.def and src.def.id or nil
	local opts = { killer = killer, wait = 3, where = "waypoint" }
	if h.space and h.space.dungeon then Svc.Dungeon.heroDied(h, opts)
	elseif h.char.lvl >= 20 then
		local loss = floor(min(h.char.xp, Balance.xpToNext(h.char.lvl) * 0.03))
		if loss > 0 then h.P:set("char/xp", h.char.xp - loss) end
		opts.loss = loss
	end
	h.deadT = Clock.now
	h.deadOpts = opts
	Net.fire(h.player, "Dead", opts)
	Relay.near(h.space, h.x, h.z, { "hdie", h.player.UserId })
	Hero.vitals(h)
end
--- Возвращает к жизни на месте или в указанной точке.
function Hero.revive(h, pct: number, x: number?, z: number?)
	if not h.dead then return end
	h.dead = false
	h.wasLow = false
	h.hp, h.mp = max(1, h.maxHp * pct), max(h.mp, h.maxMp * 0.5)
	h.player:SetAttribute("Dead", nil)
	Combat.buff(h, "iframe", 2)
	if h.hum then h.hum.WalkSpeed = h.sheet.walk end
	if x then Hero.place(h, x, z) end
	Net.fire(h.player, "Alive")
	Relay.near(h.space, h.x, h.z, { "revive", h.player.UserId, h.x, h.z })
	Hero.refresh(h)
end

---------------------------------------------------------------- положение
--- Разрешает рывок или толчок: на столько студов герой может сместиться сверх обычного.
function Hero.allow(h, dist: number) h.budget = (h.budget or 0) + dist end

--- Ставит героя в точку текущего пространства.
function Hero.place(h, x: number, z: number, yaw: number?)
	local sp = h.space
	if sp.kind == "world" then Svc.Ground.need(x, z, 90) end -- земля под ногами должна быть раньше героя
	local y = sp:height(x, z)
	h.x, h.y, h.z = x, y, z
	sp:move(h, x, z)
	h.safe = { x, y, z }
	h.budget = 60
	h.placeT = Clock.now
	if yaw then h.yaw = yaw end
	local cf = CFrame.new(x, y + 3.2, z) * CFrame.Angles(0, h.yaw or 0, 0)
	if h.root and h.root.Parent then
		h.root.AssemblyLinearVelocity = Vector3.zero
		h.root.CFrame = cf
	end
	Net.fire(h.player, "Place", x, y, z, h.yaw or 0)
end
--- Переносит в другое пространство.
function Hero.move(h, space, x: number, z: number, yaw: number?)
	if h.space and h.space ~= space then h.space:remove(h) end
	h.x, h.z = x, z
	if h.space ~= space then
		h.y = space:height(x, z)
		space:add(h)
		Relay.reset(h)
		h.player:SetAttribute("Space", space.id)
	end
	for _, m in table.clone(h.minions) do
		if m.space ~= space then Svc.Mobs.remove(m) end
	end
	if space.kind == "world" then
		Svc.Ground.need(x, z, 230)
		for _ = 1, 9 do if not Svc.Space.warm(space, x, z) then break end end
		task.spawn(function() pcall(function() h.player:RequestStreamAroundAsync(Vector3.new(x, h.y, z), 4) end) end)
	end
	Hero.place(h, x, z, yaw)
	Hero.refresh(h)
end

--- Создаёт тело и ставит героя в мир.
function Hero.body(h, x: number, z: number, space)
	local player = h.player
	local ok, err = pcall(function() player:LoadCharacterAsync() end)
	if not ok then
		warn("[Hero] LoadCharacter: " .. tostring(err))
		return false
	end
	local char = player.Character
	if not char then return false end
	h.model = char
	player.ReplicationFocus = nil -- мир присылается вокруг тела
	h.root = char:WaitForChild("HumanoidRootPart", 10)
	h.hum = char:WaitForChild("Humanoid", 10)
	if not h.root or not h.hum then return false end
	h.hum.BreakJointsOnDeath = false
	h.hum.RequiresNeck = false
	h.hum.MaxHealth, h.hum.Health = 100, 100
	h.hum.UseJumpPower = false
	h.hum.JumpHeight = 6
	h.hum.WalkSpeed = h.sheet.walk
	h.hum.Died:Once(function()
		-- падение за карту или кнопка сброса: собираем тело заново у последней безопасной точки
		if Hero.of[player] == h and h.model == char then
			task.wait(1)
			if Hero.of[player] == h and player.Parent then
				local s = h.safe
				Hero.body(h, s and s[1] or h.x, s and s[3] or h.z, h.space)
			end
		end
	end)
	Hero.move(h, space, x, z, h.yaw)
	Svc.Session.dress(h)
	return true
end

function Hero.create(player, P, char)
	local h = {
		id = Combat.newId(), kind = "player", team = 1, player = player, P = P, char = char, lvl = char.lvl, x = 0, y = 0, z = 0, yaw = 0, radius = 1.6,
		hp = 1, maxHp = 0, mp = 0, maxMp = 1, barrier = 0, maxBarrier = 0, buffs = {}, auras = {}, minions = {}, seen = {}, effCd = {}, effN = {}, effBy = {}, effV = {}, cds = {}, calcs = {}, contribs = {}, bornT = Clock.now,
	}
	for id, sec in char.buffs or {} do
		if Data.buffs[id] and sec > 1 then h.buffs[id] = { t = Clock.now + sec, n = 1, v = 0, t0 = sec } end
	end
	Hero.of[player] = h
	Hero.rebuild(h)
	h.hp, h.mp, h.barrier = h.maxHp, h.maxMp, h.maxBarrier
	return h
end
--- Записывает то, что должно пережить выход (эликсиры, заряды зелий).
function Hero.store(h)
	local save = {}
	for id, b in h.buffs do
		local d = Data.buffs[id]
		if d and d.save and b.t > Clock.now then save[id] = floor(b.t - Clock.now) end
	end
	h.char.buffs = save
end
function Hero.remove(player)
	local h = Hero.of[player]
	if not h then return end
	Hero.store(h)
	Svc.Skills.stopAll(h)
	for _, m in table.clone(h.minions) do Svc.Mobs.remove(m) end
	if h.space then h.space:remove(h) end
	Combat.freeId(h.id)
	Hero.of[player] = nil
	h.gone = true
end

--- Герой в безопасном месте (город)?
function Hero.inTown(h): boolean return h.space ~= nil and h.space.kind == "world" and h.regionId == "town" end
function Hero.fighting(h): boolean return (h.combatT or 0) > Clock.now - 5 end

---------------------------------------------------------------- зелья
function Hero.flaskMax(lvl: number): number return 3 + (lvl - 1) // 3 end
function Hero.useFlask(h, slot: number)
	if h.dead then return end
	local now = Clock.now
	local char, P = h.char, h.P
	local f = char.flasks[tostring(slot)]
	if not f or (h.flaskT or 0) > now then return end
	local d = Data.flasks[f.id]
	if f.ch < 1 then
		Net.fire(h.player, "Toast", "err_cd")
		return
	end
	h.flaskT = now + 1
	P:set(`char/flasks/{slot}/ch`, f.ch - 1)
	local lvl = char.flaskLvl[f.id] or 1
	local s = h.sheet
	local v = (d.val[1] + (d.val[2] - d.val[1]) * (lvl - 1) / 9) * (1 + (s.add.potion_eff or 0) / 100)
	if d.heal then
		local total = h.maxHp * v / 100 * s.heal
		Combat.heal(h, total * d.now, true)
		Combat.buff(h, "fl_life", d.dur, { v = 0 })
		h.regenPool = { left = total * (1 - d.now), rate = total * (1 - d.now) / d.dur }
	elseif d.mana then
		h.mp = min(h.maxMp, h.mp + s.mana * v / 100 * 0.6)
		h.manaPool = { left = s.mana * v / 100 * 0.4, rate = s.mana * v / 100 * 0.4 / d.dur }
		Combat.buff(h, "fl_mana", d.dur, { v = 0 })
	elseif d.barrier then Combat.addBarrier(h, h.maxHp * v / 100)
	elseif d.buff then Combat.buff(h, d.buff, d.dur, { v = floor(v * 10) / 10 }) end
	if d.cleanse then
		h.dots = nil
		for id in h.buffs do if Data.buffs[id] and Data.buffs[id].bad then h.buffs[id] = nil end end
		h.buffDirty = true
	end
	h.potionT = now + d.dur
	Combat.proc(h, "potion", nil, 0)
	Svc.Progress.add(h.player, "potions", 1)
	Relay.near(h.space, h.x, h.z, { "drink", h.player.UserId, f.id })
	Hero.vitals(h)
end
--- Заряды от убийств: n — сколько (дробные копятся).
function Hero.charge(h, n: number)
	n *= 1 + (h.sheet.add.potion_gain or 0) / 100
	h.flaskAcc = (h.flaskAcc or 0) + n
	while h.flaskAcc >= 1 do
		h.flaskAcc -= 1
		-- сначала самое пустое
		local best, bv = nil, 1
		for i = 1, 4 do
			local f = h.char.flasks[tostring(i)]
			if f then
				local r = f.ch / Hero.flaskMax(h.char.flaskLvl[f.id] or 1)
				if r < bv then best, bv = i, r end
			end
		end
		if not best then
			h.flaskAcc = min(h.flaskAcc, 0.9)
			return
		end
		h.P:add(`char/flasks/{best}/ch`, 1)
	end
end
function Hero.fillFlasks(h)
	for i = 1, 4 do
		local f = h.char.flasks[tostring(i)]
		if f then
			local m = Hero.flaskMax(h.char.flaskLvl[f.id] or 1)
			if f.ch < m then h.P:set(`char/flasks/{i}/ch`, m) end
		end
	end
end

---------------------------------------------------------------- такты
local function regen(dt: number)
	local now = Clock.now
	for _, h in Hero.of do
		if h.space and not h.dead then
			local s = h.sheet
			local town = Hero.inTown(h)
			local k = if town then 6 else 1
			local hp0, mp0, b0 = h.hp, h.mp, h.barrier
			local r = s.lifeRegen
			if r > 0 then r *= k end
			if town and r <= 0 then r = h.maxHp * 0.05 end
			local gain = r * dt
			if h.leechPool and h.leechPool > 0 then
				local l = min(h.leechPool, h.maxHp * 0.12 * dt)
				h.leechPool -= l
				gain += l
			end
			if h.regenPool then
				local l = min(h.regenPool.left, h.regenPool.rate * dt)
				h.regenPool.left -= l
				gain += l
				if h.regenPool.left <= 0 then h.regenPool = nil end
			end
			h.hp = math.clamp(h.hp + gain, 1, h.maxHp)
			h.mp = math.clamp(h.mp + s.manaRegen * k * dt, 0, h.maxMp)
			if h.manaPool then
				local l = min(h.manaPool.left, h.manaPool.rate * dt)
				h.manaPool.left -= l
				h.mp = min(h.maxMp, h.mp + l)
				if h.manaPool.left <= 0 then h.manaPool = nil end
			end
			if h.barrier > h.maxBarrier then h.barrier = max(h.maxBarrier, h.barrier - (h.maxBarrier + h.maxHp * 0.1) * 0.12 * dt)
			elseif h.barrier < h.maxBarrier and (h.hurtT or 0) < now - s.barrierDelay then h.barrier = min(h.maxBarrier, h.barrier + h.maxBarrier * s.barrierRate * k * dt) end
			if h.wasLow and h.hp > h.maxHp * 0.5 then h.wasLow = false end
			if h.hp ~= hp0 or h.mp ~= mp0 or h.barrier ~= b0 then h.vit = true end
		end
	end
end
local function buffTick()
	local now = Clock.now
	for _, h in Hero.of do
		for id, b in h.buffs do
			if b.t <= now then
				h.buffs[id] = nil
				h.buffDirty = true
			end
		end
		if (h.buffDirty or h.buffTouch) and h.space then
			if h.buffDirty then Hero.refresh(h) end
			h.buffTouch = false
			local l = {}
			for id, b in h.buffs do table.insert(l, { id, floor(b.t * 10) / 10, b.n, b.v, floor((b.t0 or 0) * 10) / 10 }) end
			Relay.to(h, { "buffs", l })
		end
		if h.vit and h.space then
			h.vit = false
			local s = h.sheet
			Relay.to(h, { "v", math.ceil(h.hp), h.maxHp, floor(h.mp), h.maxMp, math.ceil(h.barrier), h.maxBarrier, floor(s.walk * 10) / 10, h.reserve })
		end
	end
end
local function slowTick()
	for _, h in Hero.of do
		if h.space then
			local pct = math.ceil(h.hp / h.maxHp * 100)
			if h.lastPct ~= pct then
				h.lastPct = pct
				h.player:SetAttribute("HP", pct)
			end
			h.played = (h.played or 0) + 0.5
			if h.space.kind == "world" then
				local reg = WorldMap.regionAt(h.x, h.z)
				if reg ~= h.regionId then
					h.regionId = reg
					h.player:SetAttribute("Region", reg)
					Svc.World.entered(h, reg)
				end
				if reg == "town" and not Hero.fighting(h) then Hero.fillFlasks(h) end
			else h.regionId = nil end
		end
	end
end

--- Каждый кадр: читаем положение тел, следим за скоростью и падениями.
local function track(dt: number)
	local now = Clock.now
	for _, h in Hero.of do
		local root = h.root
		if h.space and root and root.Parent then
			local p = root.Position
			local dx, dz = p.X - h.x, p.Z - h.z
			local d = sqrt(dx * dx + dz * dz)
			local walk = h.sheet.walk
			h.budget = min(70 + walk, (h.budget or 0) + walk * 1.5 * dt)
			-- сразу после переноса от клиента ещё идут старые положения: далёкие пропускаем, а не наказываем
			if d > 40 and now - (h.placeT or 0) < 1.2 then continue end
			if d > h.budget then
				-- слишком быстро: возвращаем на место
				h.strikes = (h.strikes or 0) + 1
				Hero.place(h, h.x, h.z)
				continue
			end
			h.budget -= d
			local vk = if dt > 0 then 0.2 / dt else 0
			h.vx, h.vz = (h.vx or 0) * 0.8 + dx * vk, (h.vz or 0) * 0.8 + dz * vk
			if d > 0.04 then
				h.moveT = now
				h.space:move(h, p.X, p.Z)
			end
			local look = root.CFrame.LookVector
			h.yaw = math.atan2(-look.X, -look.Z)
			local g = h.space:height(p.X, p.Z)
			h.y = p.Y - 3
			if p.Y < g - 26 or (h.space.kind ~= "world" and p.Y < (h.space.oy or 0) - 12) then
				local s = h.safe or { h.x, 0, h.z }
				Hero.place(h, s[1], s[3])
				if not h.dead then
					h.hp = max(1, h.hp - h.maxHp * 0.12)
					Hero.vitals(h)
				end
			elseif h.space:cell(p.X, p.Z) == 1 and math.abs(p.Y - 3 - g) < 3.5 then
				h.safe = h.safe or {}
				h.safe[1], h.safe[2], h.safe[3] = p.X, g, p.Z
			end
		end
	end
end
Hero.track, Hero.regen, Hero.buffTick, Hero.slowTick = track, regen, buffTick, slowTick

function Hero.init()
	Clock, Combat, Relay = Svc.Clock, Svc.Combat, Svc.Relay
	Net.on("Flask", { "int" }, 3, function(player, slot)
		local h = Hero.of[player]
		if h and h.space and slot >= 1 and slot <= 4 then Hero.useFlask(h, slot) end
	end)
	Net.on("Revive", {}, 1, function(player)
		local h = Hero.of[player]
		if not h or not h.dead or Clock.now - h.deadT < h.deadOpts.wait - 0.3 then return end
		if h.space.dungeon then Svc.Dungeon.reviveSelf(h)
		else
			local x, z = Svc.World.nearestWaypoint(h)
			Hero.revive(h, 1, x, z)
			Hero.fillFlasks(h)
		end
	end)
	Net.on("Unstuck", {}, 0.1, function(player)
		local h = Hero.of[player]
		if not h or not h.space or h.dead or Hero.fighting(h) then return end
		if h.space.kind == "world" then
			local x, z = Svc.World.nearestWaypoint(h)
			Hero.place(h, x, z)
		else
			local x, z = h.space:free(h.x, h.z, 60)
			if x then Hero.place(h, x, z) end
		end
	end)
end
function Hero.start()
	Clock.every(0, track)
	Clock.every(0.2, regen)
	Clock.every(0.1, buffTick)
	Clock.every(0.5, slowTick)
	-- новые участки карты готовим заранее, понемногу
	Clock.every(0.05, function()
		for _, h in Hero.of do
			if h.space and h.space.kind == "world" and Svc.Space.warm(h.space, h.x, h.z) then return end
		end
	end)
end
return Hero
