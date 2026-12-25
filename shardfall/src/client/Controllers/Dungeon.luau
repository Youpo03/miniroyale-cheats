--!nonstrict
--[[ Подземелье глазами игрока. Сервер шлёт Dg(...), здесь по зерну строится тот же уровень и оживают его предметы.
Dungeon.info (описание захода, поля обновляются на месте; nil — не в подземелье) · plan · view · room (комната, где герой, или nil в коридоре)
seen[комната], halls[коридор] — где уже были · clear[комната] · open[ворота] · curse {room, wave, of, till} · boss {ids, def}
time() → прошло, предел или nil, осталось или nil · height(x, z) → высота пола · use(предмет, довод) — действие с проверкой ошибок
changed: Signal(вид, …) — "load" "state" "room" "clear" "gate" "obj" "lives" "boss" "curse" "done" "fail" "out" ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Data, Shared = Ctl.Data, Ctl.Shared
local Gen, Tiles, Props, Kit = require(Shared.Game.DungeonGen), require(Shared.Models.Tiles), require(Shared.Models.Props), require(Shared.Models.Kit)
local Signal = require(Shared.Core.Signal)
local Ui, Comp = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp)
local home = script.Parent.Parent:WaitForChild("World")
local Here, Sky, Alive, Fade, Cine, Load = require(home.Here), require(home.Sky), require(home.Alive), require(home.Fade), require(home.Cine), require(home.Load)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local U, L, NEON = Ui.U, Here.L, Enum.Material.Neon

local Dungeon = { info = nil, plan = nil, view = nil, room = nil, inside = false, changed = Signal.new(), seen = {}, halls = {}, clear = {}, open = {}, curse = nil, boss = nil }
local FLOOR, WALL = 1000, 16
local SHOW = { 70, 100, 140 } -- на сколько видно зоны, по ступеням качества; туман прячет границу
local FRAME = 0.014 -- секунд постройки в кадре под экраном загрузки
local alive, fade = Alive.new(), Fade.new(6)
local cur, coming = nil, nil -- построенный уровень и тот, что строится
local turn = 0

local function name(t): string return Ctl.Loc.t(t) end
local function toast(t: string, o) if Ctl.Toast then Ctl.Toast.show(t, o) end end
local function big(t: string, s: string?, o) if Ctl.Toast then Ctl.Toast.big(t, s, o) end end
local function sound(n: string, at: Vector3?, o) if Ctl.Audio then return Ctl.Audio.play(n, at, o) end return nil end
local function music(key: string?, layer: string) if Ctl.Audio then Ctl.Audio.music(key, layer) end end
local function burst(at: Vector3, color, n: number?) if Ctl.Vfx and Ctl.Vfx.burst then Ctl.Vfx.burst(at, { color = color, n = n or 24, size = 1, speed = 14, life = 0.9 }) end end
local function shake(k: number, sec: number) if Ctl.Cam and Ctl.Cam.shake then Ctl.Cam.shake(k, sec) end end
local function clock(sec: number): string
	sec = math.max(0, sec // 1)
	return string.format("%d:%02d", sec // 60, sec % 60)
end
local function at(R, x: number, z: number, y: number?): Vector3 return V(R.origin.X + x, R.origin.Y + (y or 0), R.origin.Z + z) end

---------------------------------------------------------------- для соседей
function Dungeon.height(): number return FLOOR end
function Dungeon.time(): (number, number?, number?)
	local i = Dungeon.info
	if not i then return 0, nil, nil end
	local t = math.max(0, (cur and cur.stop or Ctl.now()) - (i.t0 or Ctl.now()))
	local lim = if i.limit and i.limit > 0 then i.limit else nil
	return t, lim, lim and lim - t
end
function Dungeon.use(id: string, arg: string?): boolean
	local ok = Ctl.ask("Dungeon.use", id, arg)
	return ok
end

---------------------------------------------------------------- предметы
local GIFT = {
	shrine_might = { "+25% damage", "+25% к урону" }, shrine_haste = { "+25% attack and cast speed, +20% movement", "+25% к скорости атак и чар, +20% к бегу" },
	shrine_guard = { "20% less damage taken", "На 20% меньше получаемого урона" }, shrine_fortune = { "+60% item rarity and gold", "+60% к редкости добычи и золоту" },
	shrine_arcane = { "Skills cost 60% less mana and return 35% faster", "Умения дешевле на 60% и готовы на 35% чаще" }, shrine_blood = { "Hits heal you, life returns by itself", "Удары лечат, здоровье растёт само" },
}
--- Выбор дара святилища; окно закрывается само, если отойти, если дар выбрал кто-то из отряда или начался бой с хозяином.
local offerAt, offerShut = nil, nil
local function shutGifts()
	local f = offerShut
	offerAt, offerShut = nil, nil
	if f then f() end
end
local function gifts(q)
	shutGifts()
	Comp.modal(L("The shrine offers a gift", "Святилище предлагает дар"), { w = 620, onClose = function() offerAt, offerShut = nil, nil end }, function(body, close)
		offerAt, offerShut = q, close
		Ui.text(body, L("Lasts 150 seconds, for the whole party", "Действует 150 секунд, на весь отряд"), { size = 14, color = "dim", x = "c", s = U(1, 0, 0, 18), o = 0 })
		local row = Ui.frame(body, { s = U(1, 0, 0, 176), list = "x", gap = 12, ax = "c", o = 1 })
		for i = 1, math.min(3, #q.d.pick) do
			local id = q.d.pick[i]
			local b = Data.buffs[id]
			local card = Ui.press(row, { s = U(1 / 3, -8, 1, 0), bg = "141926", corner = 7, stroke = { b.color, 1.4, 0.35 }, list = "y", gap = 7, ax = "c", ay = "c", pad = { 10, 10 }, o = i }, function()
				close()
				Dungeon.use(q.d.id, id)
			end)
			Comp.icon(card, b.icon, { size = 46, color = b.color, o = 1 })
			Ui.text(card, name(b.name), { size = 16, font = "title", color = b.color, x = "c", wrap = true, o = 2 })
			Ui.text(card, L(GIFT[id][1], GIFT[id][2]), { size = 13, color = "text", x = "c", wrap = true, o = 3 })
		end
	end)
end
local WHY = {
	locked = function() return L("sealed: solve the puzzle of this room", "запечатан: разгадай загадку этой комнаты") end,
	shut = function() return L("defeat the guards first", "сначала победи охрану") end,
}
-- вид предмета: make(R, d, cf, parent) → Props, act(R, q) → описание для Interact
local KIND = {}
KIND.exit = {
	make = function(_, _, cf, parent) return Props.portal(parent, cf, "7ab8ff", 0.8, true) end,
	act = function(_, q) return { r = 10, h = 9.4, hold = 1, icon = "exit", text = function() return L("Leave the dungeon", "Выйти из подземелья") end, run = function() Dungeon.use(q.d.id) end } end,
}
KIND.chest = {
	make = function(_, d, cf, parent) return Props.chest(parent, cf, d.tier or 2) end,
	act = function(_, q)
		return { r = 9, h = 5.8, icon = function() return if q.st == "ready" then "locked-chest" else "lock" end, text = function() return L("Open the chest", "Открыть сундук") end,
			note = function() return WHY[q.st] and WHY[q.st]() or nil end, can = function() return q.st ~= "open" end,
			run = function()
				if q.st == "ready" then Dungeon.use(q.d.id)
				elseif WHY[q.st] then toast(WHY[q.st](), { color = "warn", icon = "lock", sound = "error" }) end
			end }
	end,
}
KIND.shrine = {
	make = function(_, d, cf, parent) return Props.shrine(parent, cf, d.pick) end,
	act = function(_, q) return { r = 9, h = 8.6, icon = "runes", text = function() return L("Choose a gift", "Выбрать дар") end, can = function() return q.st == "ready" end, run = function() gifts(q) end } end,
}
KIND.rune = { make = function(_, d, cf, parent) return Props.rune(parent, cf, d.i) end }
KIND.brazier = {
	make = function(R, _, cf, parent) return Props.brazier(parent, cf, R.def.torch) end,
	act = function(_, q)
		return { r = 9, h = 6.6, icon = "flame", text = function() return L("Light the brazier", "Зажечь жаровню") end, note = function() return L("it burns for 9 seconds", "горит 9 секунд") end,
			can = function() return q.st ~= "lit" end, run = function() Dungeon.use(q.d.id) end }
	end,
}
KIND.cursed = {
	make = function(_, d, cf, parent) return Props.cursed(parent, cf, d.tier) end,
	act = function(_, q)
		return { r = 10, h = 8, hold = 1.2, icon = "skull", text = function() return L("Break the curse", "Снять проклятие") end, note = function() return L("survive 3 waves in 75 seconds", "выстоять 3 волны за 75 секунд") end,
			can = function() return q.st == "ready" end, run = function() Dungeon.use(q.d.id) end }
	end,
}
KIND.camp = {
	act = function(R, q)
		return { r = 11, h = 6, hold = 0.8, icon = "campfire", text = function() return L("Rest by the fire", "Отдохнуть у костра") end, note = function() return L("restores everything, once", "восстановит всё, один раз") end,
			can = function() return not R.used[q.d.id] end,
			run = function()
				local ok, r = Ctl.ask("Dungeon.use", q.d.id)
				if ok or r == "err_taken" then R.used[q.d.id] = true end
				if ok then
					toast(L("Rested: life, mana and flasks are full", "Отдых: здоровье, мана и фляги полны"), { color = "ffb870", icon = "campfire", sound = "drink" })
					if Here.pos then burst(Here.pos, "ffb870", 30) end
				end
			end }
	end,
}
local function offer(R, id: string, pos: Vector3, def)
	if not Ctl.Interact then return end
	def.id, def.pos = "dg:" .. id, pos
	table.insert(R.offs, Ctl.Interact.add(def))
end
local function setObj(R, id: string, st: string, arg, instant: boolean?)
	local q = R.objs[id]
	R.info.objs[id] = st
	if not q or q.st == st and not arg then return end
	q.st = st
	if q.o and q.o.set then q.o.set(st, arg, instant) end
end
--- Ставит предмет плана.
local function place(R, d)
	local k = KIND[d.t]
	if not k then return end
	local zone = R.zones["r" .. tostring(d.room)]
	local cf = R.base * CF(d.x, 0, d.z) * A(0, d.yaw or 0, 0)
	local q = { d = d, x = d.x, z = d.z, zone = zone }
	q.o = if k.make then k.make(R, d, cf, zone and zone.model or R.view.root) else nil
	R.objs[d.id] = q
	setObj(R, d.id, R.info.objs[d.id] or "ready", nil, true)
	if d.t == "rune" then
		R.runes[d.room] = R.runes[d.room] or {}
		R.runes[d.room][d.i] = q
	end
	if k.act then offer(R, d.id, cf.Position, k.act(R, q)) end
end
local function setTrap(R, t)
	local c = Gen.cellAt(R.plan, t.x, t.z)
	local zone = c and R.zones[if c.room then "r" .. tostring(c.room) else "h" .. tostring(c.hall)]
	table.insert(R.traps, { t = t, zone = zone, beat = nil, o = Props.trap(zone and zone.model or R.view.root, t, R.origin, R.plan.tiles) })
end
local function setGate(R, g)
	local v = R.view.gates[g.id]
	if not v then return end
	local zone = if type(v.zone) == "table" then v.zone else R.zones[v.zone]
	local o = Props.gate(zone and zone.model or R.view.root, v.cf, v.kind, R.plan.tiles)
	local q = { g = g, o = o, kind = v.kind, x = g.x, z = g.z }
	R.gates[g.id] = q
	if v.kind == "vault" then
		offer(R, "gate" .. g.id, at(R, g.x, g.z), { r = 13, h = 10, hold = 0.7, icon = "key", text = function() return L("Open the vault", "Открыть сокровищницу") end,
			note = function()
				local n = if Ctl.State then Ctl.State.have("key_vault") else 0
				return `<font color="{if n > 0 then "#a8e08a" else "#ff8a7a"}">{name(Data.materials.key_vault.name)}: {n}</font>`
			end,
			can = function() return not Dungeon.open[g.id] end, run = function() Dungeon.use("gate" .. g.id) end })
	end
end
local function openGate(R, id: number, instant: boolean?)
	Dungeon.open[id] = true
	local q = R.gates[id]
	if not q then return end
	if instant then
		-- деревянные ворота мгновенно открываются только из почти открытого положения
		q.o.want = 1
		if q.o.step then q.o.step(0, 10) end
	end
	q.o.set("open", nil, instant)
	if not instant then
		local p = at(R, q.x, q.z, 5)
		sound(if q.kind == "secret" then "boom_earth" else "gate", p)
		if Here.dist(p.X, p.Z) < 60 then shake(if q.kind == "boss" then 0.35 else 0.16, 0.5) end
	end
end

---------------------------------------------------------------- свет
local SUN = { ice = 1.45, crypt = 1.75 } -- светлым стенам света хватает меньше
local AMB = { cave = "cave", mine = "mine", crypt = "crypt", tomb = "tomb", ice = "ice", forge = "forge", void = "void" }
local function light(R, sec: number)
	local l = R.def.light
	local won = R.info.state == "done"
	Sky.set("dungeon", {
		linear = { 80, SHOW[Here.level] + 100 }, clock = 14.3, sun = false, stars = 0, rays = 0, glare = 0, bright = (SUN[R.plan.tiles] or 1.95) + (if won then 0.4 else 0),
		amb = Kit.mix(l.amb, if won then "ffd8a0" else "ffffff", if won then 0.3 else 0.2), out = Kit.mix(l.amb, "ffffff", 0.2), fog = Kit.shade(l.fog, -0.25), decay = l.fog, tint = l.tint, density = 0.3, haze = 0, offset = 0,
		sat = 0.12, contrast = 0.12, bloom = 0.85, size = 28, th = 1.05, diff = 0, spec = 0.2, soft = 0.4, expo = 0.1,
	}, sec)
end

---------------------------------------------------------------- постройка
local function drop(R)
	if not R or R.dead then return end
	R.dead = true
	for _, off in R.offs do off() end
	if R.view then
		for _, z in R.view.zones do z.model:Destroy() end
		R.view.root:Destroy()
	end
	if R.label then R.label.part:Destroy() end
	if cur == R then
		alive:clear()
		fade:clear()
		cur = nil
	end
	if coming == R then coming = nil end
end
local function hush(R, on: boolean)
	if (R.hush or false) == on or not Ctl.Interact then return end
	R.hush = on
	Ctl.Interact.quiet(on)
end
local enter
local function build(info)
	if coming then
		hush(coming, false)
		drop(coming)
	end
	local def = Data.dungeons[info.id]
	local R = { inst = info.inst, info = info, def = def, origin = V(info.ox, info.oy, info.oz), base = CF(info.ox, info.oy, info.oz), objs = {}, traps = {}, gates = {}, zones = {}, runes = {}, used = {}, offs = {}, queue = {}, qi = 1 }
	coming = R
	Cine.stop()
	shutGifts()
	if Ctl.Win then Ctl.Win.closeAll() end
	local df = Data.Balance.DIFFICULTY[info.diff or 1]
	local sub = if (info.tier or 0) > 0 then `{L("depth", "глубина")} {info.tier}` elseif info.trial then `{L("trial", "испытание")} {info.trial}` else name(df.name)
	Load.show({ name = name(def.name), sub = `{sub} · {L("level", "уровень")} {info.lvl}`, color = def.color, icon = "dg_" .. info.id })
	hush(R, true)
	Dungeon.changed:Fire("load", info)
	task.spawn(function()
		task.wait()
		local plan = Gen.build(info.id, info.seed, info.opts)
		R.plan = plan
		local cells = 0
		for _ in plan.cells do cells += 1 end
		local done, t0 = 0, os.clock()
		local ok, view = pcall(Tiles.build, plan, R.origin, Ctl.folder("Level"), { low = Here.level == 1, pause = function(n: number)
			if R.dead then error("уровень больше не нужен", 0) end
			done += n
			Load.set(0.05 + 0.83 * math.min(1, done / (cells * 4.2 + 200)))
			if os.clock() - t0 > FRAME then
				task.wait()
				t0 = os.clock()
			end
		end })
		if R.dead then
			if ok then
				for _, z in view.zones do z.model:Destroy() end
				view.root:Destroy()
			end
			return
		end
		if not ok then
			warn("[Dungeon] постройка: " .. tostring(view))
			hush(R, false)
			Load.hide()
			drop(R)
			return
		end
		R.view = view
		for _, z in view.zones do
			R.zones[z.id] = z
			z.on = true
		end
		-- ворота нужны сразу: через них нельзя пройти; остальное достроится по кадрам
		for _, g in plan.gates do setGate(R, g) end
		local mid = plan.min and plan.max and { (plan.min.x + plan.max.x) / 2, (plan.min.z + plan.max.z) / 2 } or { 0, 0 }
		-- вокруг уровня — тьма цвета тумана: дно, стены и крышка закрывают небо (тени не отбрасывают)
		local dark = Kit.shade(def.light.fog, -0.55)
		for _, b in { { 0, -36, 0, 1600, 1, 1600 }, { 0, 500, 0, 1600, 1, 1600 }, { 800, 232, 0, 1, 540, 1600 }, { -800, 232, 0, 1, 540, 1600 }, { 0, 232, 800, 1600, 540, 1 }, { 0, 232, -800, 1600, 540, 1 } } do
			Kit.part(view.root, V(b[4], b[5], b[6]), R.base * CF(mid[1] + b[1], b[2], mid[2] + b[3]), dark, NEON, { shadow = false, name = "Dark" })
		end
		-- круг света у героя: рядом с ним всё видно и в самом тёмном зале
		R.glow = Kit.part(view.root, V(0.2, 0.2, 0.2), R.base * CF(R.plan.start.x, 9, R.plan.start.z), "ffffff", nil, { tr = 1, shadow = false, name = "Glow" })
		Kit.light(R.glow, Kit.mix(def.torch or "ffc890", "ffffff", 0.45), 46, if SUN[plan.tiles] then 0.6 else 1.1)
		R.built = true
		Load.set(0.94)
		Ctl.Net.send("DungeonReady", info.inst)
		if R.state then enter(R, R.state) end
		-- сервер передумал или связь пропала — не держим игрока на экране загрузки
		task.delay(45, function()
			if coming == R then
				hush(R, false)
				Load.hide()
				drop(R)
			end
		end)
	end)
	return R
end
--- Герой внутри: старое убрать, состояния выставить, предметы — в очередь постройки.
function enter(R, info)
	local old = cur
	cur, coming = R, nil
	if old then
		cur = old
		drop(old)
		cur = R
	end
	R.info = info
	info.objs = info.objs or {}
	Dungeon.info, Dungeon.plan, Dungeon.view, Dungeon.inside = info, R.plan, R.view, true
	Dungeon.room, Dungeon.curse, Dungeon.boss = nil, nil, nil
	for _, t in { Dungeon.seen, Dungeon.halls, Dungeon.clear, Dungeon.open } do table.clear(t) end
	for _, id in info.rooms or {} do Dungeon.clear[id], Dungeon.seen[id] = true, true end
	for _, id in info.open or {} do openGate(R, id, true) end
	for _, z in R.view.zones do alive:add(z.model) end
	local s = R.plan.start
	local function far(d): number return (d.x - s.x) ^ 2 + (d.z - s.z) ^ 2 end
	for _, d in R.plan.objs do table.insert(R.queue, { place, d, far(d) }) end
	for _, t in R.plan.traps do table.insert(R.queue, { setTrap, t, far(t) }) end
	table.sort(R.queue, function(a, b) return a[3] < b[3] end)
	light(R, 0)
	music(R.def.music, "dungeon")
	if Ctl.Audio then Ctl.Audio.ambience(AMB[R.plan.tiles] or "cave") end
	Load.set(1)
	task.delay(0.35, function()
		if R.dead then return end
		hush(R, false)
		Load.hide()
		if info.state == "run" then toast(name(R.def.desc), { color = R.def.color, icon = "dungeon-gate", time = 5 }) end
	end)
	if info.state == "done" then
		local b = R.plan.rooms[R.plan.bossRoom]
		R.stop = Ctl.now()
		R.gift = { b.x, b.z + 12, b.x, b.z - 14 }
	end
	Dungeon.changed:Fire("state", info)
end
local function leave()
	local R = cur
	if coming then
		hush(coming, false)
		drop(coming)
		Load.hide()
	end
	if not R then return end
	hush(R, false)
	Cine.stop()
	shutGifts()
	Dungeon.info, Dungeon.plan, Dungeon.view, Dungeon.room, Dungeon.curse, Dungeon.boss, Dungeon.inside = nil, nil, nil, nil, nil, nil, false
	for _, layer in { "dungeon", "boss", "event" } do music(nil, layer) end
	Sky.set("dungeon", nil, 0)
	-- пол убираем, когда герой уже не на нём
	R.leave = os.clock()
	for _, off in R.offs do off() end
	table.clear(R.offs)
	Dungeon.changed:Fire("out")
end

---------------------------------------------------------------- события сервера
local ON = {}
function ON.load(info) build(info) end
function ON.state(info)
	local R = if coming and coming.inst == info.inst then coming elseif cur and cur.inst == info.inst and not cur.leave then cur else nil
	if not R then R = build(info) end
	R.state = info
	if R == coming and R.built then enter(R, info) end
end
function ON.out() leave() end
ON["room"] = function(id: number, clear: boolean?)
	if clear == false then
		Dungeon.clear[id] = nil
		return
	end
	if Dungeon.clear[id] then return end
	Dungeon.clear[id] = true
	table.insert(cur.info.rooms, id)
	if Dungeon.room and Dungeon.room.id == id and Dungeon.room.kind ~= "boss" and Dungeon.room.kind ~= "start" then sound("seal", nil, { vol = 0.6 }) end
	Dungeon.changed:Fire("clear", id)
end
function ON.gate(id: number)
	if Dungeon.open[id] then return end
	table.insert(cur.info.open, id)
	openGate(cur, id)
	Dungeon.changed:Fire("gate", id)
end
function ON.obj(id: string, st: string, arg)
	local R = cur
	local q = R.objs[id]
	local was = R.info.objs[id]
	setObj(R, id, st, arg)
	if q and was ~= st then
		local p = at(R, q.x, q.z, 3)
		local t = q.d.t
		if t == "chest" then
			if st == "open" then
				sound("chest", p)
				burst(p, "ffd070", 34)
			elseif st == "ready" then
				sound("puzzle_ok", p, { vol = 0.6 })
				burst(p, "ffe9b0", 20)
			end
		elseif t == "shrine" and st == "used" then
			if offerAt == q then shutGifts() end
			local b = Data.buffs[arg]
			sound("shrine", p)
			burst(p, b and b.color or "ffffff", 40)
			if b then toast(`{name(b.name)}: {L(GIFT[arg][1], GIFT[arg][2])}`, { color = b.color, icon = b.icon, time = 4 }) end
		elseif t == "brazier" then
			if st == "lit" then sound("boom_fire", p, { vol = 0.45 }) elseif st == "off" then sound("puzzle_bad", p, { vol = 0.5 }) end
		elseif t == "cursed" then
			if st == "live" then
				sound("boom_void", p)
				shake(0.4, 0.7)
			elseif st == "open" and arg then
				sound("chest", p)
				burst(p, "c070ff", 44)
			end
		end
	end
	Dungeon.changed:Fire("obj", id, st, arg)
end
function ON.lives(n: number, uid: number?)
	cur.info.lives = n
	if n <= 1 then toast(if n == 1 then L("Only one life left", "Осталась одна жизнь") else L("No lives left: do not die", "Жизней не осталось: не умирай"), { color = "bad", icon = "heart" }) end
	Dungeon.changed:Fire("lives", n, uid)
end
function ON.simon(room: number, order, step: number)
	local R = cur
	local list = R.runes[room]
	if not list then return end
	local id = {}
	R.show = id
	toast(L("Remember the order…", "Запомни порядок…"), { color = "info", icon = "puzzle", time = 1 + #order * step })
	for n, i in order do
		task.delay(1 + (n - 1) * step, function()
			if R.dead or R.show ~= id or not list[i] then return end
			if list[i].o.flash then list[i].o.flash() end
			sound("gem_in", at(R, list[i].x, list[i].z, 2), { pitch = 0.75 + i * 0.17 })
			burst(at(R, list[i].x, list[i].z, 2), Props.RUNE[i], 16)
		end)
	end
	task.delay(1 + #order * step, function() if not R.dead and R.show == id then toast(L("Now you: step on the runes in the same order", "Теперь ты: встань на руны в том же порядке"), { color = "goldHi", icon = "puzzle" }) end end)
end
function ON.press(room: number, i: number, ok: boolean)
	local q = cur.runes[room] and cur.runes[room][i]
	if not q then return end
	if q.o.flash then q.o.flash() end
	local p = at(cur, q.x, q.z, 2)
	if ok then sound("gem_in", p, { pitch = 0.75 + i * 0.17 })
	else
		sound("puzzle_bad", p)
		shake(0.2, 0.3)
		toast(L("Wrong rune. Watch again", "Не та руна. Смотри ещё раз"), { color = "warn", icon = "puzzle" })
	end
end
function ON.puzzle(room: number)
	local r = cur.plan.rooms[room]
	cur.show = nil
	sound("puzzle_ok", at(cur, r.x, r.z, 3))
	burst(at(cur, r.x, r.z, 4), "8affc0", 50)
	toast(L("The puzzle is solved", "Загадка разгадана"), { color = "good", icon = "puzzle" })
end
function ON.secret(gate: number)
	toast(L("A hidden passage!", "Тайный ход!"), { color = "goldHi", icon = "secret", sound = "puzzle_ok", time = 4 })
	if not Dungeon.open[gate] then ON.gate(gate) end
end
--- Надпись над полем волн.
local function label(R, room: number, color)
	local r = R.plan.rooms[room]
	local p = Kit.part(Ctl.folder("Level"), V(0.2, 0.2, 0.2), CF(at(R, r.x, r.z, 13)), "ffffff", nil, { tr = 1, shadow = false, name = "Label" })
	local g = Instance.new("BillboardGui")
	g.Size, g.LightInfluence, g.AlwaysOnTop, g.Adornee = UDim2.fromOffset(300, 56), 0, true, p
	g.Parent = p
	local a = Ui.text(g, "", { s = U(1, 0, 0, 26), size = 20, font = "title", color = color, x = "c", edge = "0a0806", edgeW = 1.6 })
	local b = Ui.text(g, "", { s = U(1, 0, 0, 20), p = U(0, 0, 0, 27), size = 16, font = "bold", color = "text", x = "c", edge = "0a0806", edgeW = 1.4 })
	return { part = p, a = a, b = b }
end
function ON.curse(room: number, wave: number, of: number, till: number?)
	local R = cur
	if wave == 0 and of == 0 then
		-- конец: последнее число 1 — выстояли, 0 — нет
		if R.label then
			R.label.part:Destroy()
			R.label = nil
		end
		local c = Dungeon.curse
		Dungeon.curse = nil
		if c then
			if till == 1 then
				toast(if c.timed then L("The curse is broken", "Проклятие снято") else L("The ambush is over", "Засада отбита"), { color = "good", icon = "check", sound = "puzzle_ok", time = 4 })
				Sky.flash(0.3, 0.7)
			else toast(L("The curse has won. The chest crumbled", "Проклятие победило. Сундук рассыпался"), { color = "bad", icon = "skull", sound = "puzzle_bad", time = 4 }) end
		end
	else
		local first = not Dungeon.curse or Dungeon.curse.room ~= room
		Dungeon.curse = { room = room, wave = wave, of = of, till = till, timed = till ~= nil }
		if first then
			if R.label then R.label.part:Destroy() end
			R.label = label(R, room, if till then "d08aff" else "ff9a7a")
			if till then big(L("The curse awakens", "Проклятие пробудилось"), L("Survive until the chest gives up", "Выстой, пока сундук не сдастся"), { color = "c070ff", icon = "skull", time = 2.4 })
			else big(L("Ambush!", "Засада!"), `{L("waves", "волн")}: {of}`, { color = "ff8a6a", icon = "exclaim", sound = "mob_boss_alert", time = 2 }) end
		end
		sound("boom_void", nil, { vol = 0.5 })
	end
	Dungeon.changed:Fire("curse", Dungeon.curse)
end
function ON.hunter()
	big(L("The owner is on the hunt", "Хозяин вышел на охоту"), L("You stayed too long. He knows where you are", "Ты здесь слишком долго. Он знает, где ты"), { color = "bad", icon = "skull_elite", sound = "mob_boss_alert", time = 3.4 })
	shake(0.5, 1)
	Sky.set("event", function(t)
		t.amb, t.tint = t.amb:Lerp(Kit.hex("6a1c1c"), 0.45), t.tint:Lerp(Kit.hex("ffb0a0"), 0.6)
		t.contrast += 0.06
	end, 1.5)
	local R = cur
	task.delay(9, function() if not R.leave then Sky.set("event", nil, 4) end end)
end
function ON.boss(ids, kind: string?)
	local R = cur
	Dungeon.boss = { ids = ids, def = kind }
	shutGifts()
	music(R.def.bossMusic, "boss")
	local def = kind and Data.monsters[kind]
	local r = R.plan.rooms[R.plan.bossRoom]
	if def and not Ctl.player:GetAttribute("Dead") then
		-- «Грызлоп, король нор» → имя и титул
		local parts = string.split(name(def.name), ", ")
		local title = if parts[2] then table.concat(parts, ", ", 2) else name(R.def.name)
		local s = math.clamp((def.size or 1) * 1.6, 2, 7)
		local eye, look = at(R, r.x - 7, r.z + 13 + s * 2, 7 + s), at(R, r.x, r.z - 6, 3 + s)
		Cine.play({ at = eye, look = look, fov = 52, sec = 2.3, title = parts[1], sub = title, color = R.def.color, icon = "skull_boss" })
		sound(kind .. "_roar", look, { vol = 1 })
		task.delay(0.9, shake, 0.45, 0.9)
	end
	Dungeon.changed:Fire("boss", ids, kind)
end
--- Итог: окно, а пока его нет — крупная строка.
local function result(R, sum, title: string, sub: string, color: string, wait: number)
	task.delay(wait, function()
		if R.dead or R.leave then return end
		if Ctl.Win and Ctl.Win.defs.result then Ctl.Win.open("result", sum) else big(title, sub, { color = color, icon = "seals", time = 4 }) end
	end)
end
function ON.done(sum)
	local R = cur
	R.info.state = "done"
	R.stop = Ctl.now()
	Dungeon.curse = nil
	music(nil, "boss")
	music("victory", "event")
	task.delay(14, function() if cur == R and not R.leave then music(nil, "event") end end)
	Sky.set("event", nil, 1)
	Sky.flash(0.5, 1.1)
	light(R, 4)
	result(R, sum, L("Dungeon cleared", "Подземелье пройдено"), clock(sum.time or 0), "goldHi", 2.4)
	Dungeon.changed:Fire("done", sum)
end
local FAIL = { lives = { "No lives left", "Жизни кончились" }, time = { "Time is up", "Время вышло" }, dead = { "The hero has fallen", "Герой пал" }, wipe = { "The party has fallen", "Отряд пал" } }
function ON.fail(why: string?)
	local R = cur
	R.info.state = "fail"
	R.stop = Ctl.now()
	music(nil, "boss")
	music("defeat", "event")
	Sky.set("event", function(t)
		t.sat, t.bright = -0.6, t.bright * 0.7
		t.contrast += 0.08
	end, 2.5)
	local w = FAIL[why or ""] or { "The expedition is over", "Поход окончен" }
	result(R, { fail = why or true, id = R.info.id, diff = R.info.diff, tier = R.info.tier, trial = R.info.trial }, L("Defeat", "Поражение"), L(w[1], w[2]), "bad", 1.2)
	Dungeon.changed:Fire("fail", why)
end
function ON.reward(x: number, z: number, px: number, pz: number) cur.gift = { x, z, px, pz } end
--- Сундук победителя и портал домой.
local function reward(R)
	local g, i = R.gift, R.info
	R.gift = nil
	local tier = if i.trial then 3 elseif (i.tier or 0) > 0 then (if not i.limit or Dungeon.time() <= i.limit then 4 else 2) else math.min(5, 1 + (i.diff or 1))
	local zone = R.zones["r" .. R.plan.bossRoom]
	local parent = zone and zone.model or R.view.root
	local chest = { d = { id = "reward", t = "reward" }, x = g[1], z = g[2], zone = zone, st = "ready", o = Props.chest(parent, R.base * CF(g[1], 0, g[2]), tier) }
	chest.o.set("ready", nil, true)
	R.objs.reward = chest
	offer(R, "reward", at(R, g[1], g[2]), { r = 11, h = 6.4, hold = 0.5, pri = 2, icon = "gift", text = function() return L("Take the reward", "Забрать награду") end, can = function() return chest.st == "ready" end,
		run = function()
			local ok, r = Ctl.ask("Dungeon.use", "reward")
			if not ok and r ~= "err_taken" then return end
			setObj(R, "reward", "open")
			sound("chest", at(R, g[1], g[2], 2))
			burst(at(R, g[1], g[2], 3), "ffd070", 60)
			Sky.flash(0.25, 0.6)
		end })
	local portal = { d = { id = "home", t = "home" }, x = g[3], z = g[4], zone = zone, st = "ready", o = Props.portal(parent, R.base * CF(g[3], 0, g[4]), "ffc860", 1.15, true) }
	R.objs.home = portal
	offer(R, "home", at(R, g[3], g[4]), { r = 11, h = 12.4, hold = 0.6, pri = 4, icon = "portal", text = function() return L("Return to the world", "Вернуться в мир") end, run = function() Dungeon.use("home") end })
	burst(at(R, g[3], g[4], 6), "ffc860", 50)
	sound("portal", at(R, g[3], g[4], 4))
end

---------------------------------------------------------------- где герой
local INTRO = {
	elite = { "skull_elite", "bad", "A champion guards this hall", "Этот зал стережёт чемпион" }, treasure = { "locked-chest", "goldHi", "Treasure room", "Сокровищница" },
	shrine = { "runes", "info", "An ancient shrine", "Древнее святилище" }, cursed = { "skull", "c070ff", "This chest is cursed", "Этот сундук проклят" },
	vault = { "key", "goldHi", "Vault", "Хранилище" }, rest = { "campfire", "ffb870", "A place to catch your breath", "Здесь можно перевести дух" },
	secret = { "secret", "goldHi", "Secret room", "Тайная комната" }, gauntlet = { "wolf-trap", "warn", "Watch your step: traps", "Смотри под ноги: ловушки" }, guardian = { "shield", "warn", "The guards of the boss", "Стража хозяина" },
}
local function where(R)
	local p = Here.pos
	if not p then return end
	local c = Gen.cellAt(R.plan, p.X - R.origin.X, p.Z - R.origin.Z)
	if not c then return end
	if c.hall then Dungeon.halls[c.hall] = true end
	local r = c.room and R.plan.rooms[c.room] or nil
	if r == Dungeon.room then return end
	Dungeon.room = r
	if r and not Dungeon.seen[r.id] then
		Dungeon.seen[r.id] = true
		local w = INTRO[r.kind]
		if w and not Dungeon.clear[r.id] then toast(L(w[3], w[4]), { color = w[2], icon = w[1] })
		elseif r.puzzle and not Dungeon.clear[r.id] then
			toast(if r.puzzle == "simon" then L("Rune puzzle: watch and repeat", "Загадка рун: смотри и повторяй") else L("Light all braziers at once", "Зажги все жаровни разом"), { color = "info", icon = "puzzle", time = 4 })
		end
	end
	Dungeon.changed:Fire("room", r and r.id or nil)
end
--- Дальние зоны прячем: деталей в кадре становится втрое меньше.
local function zones(R)
	local f = Here.focus
	local x, z = f.X - R.origin.X, f.Z - R.origin.Z
	local far = SHOW[Here.level]
	local left = if Here.moved < 1 then 99 else 2
	for _, q in R.view.zones do
		local d = math.sqrt((q.x - x) ^ 2 + (q.z - z) ^ 2) - q.rad
		local want = if q.on then d < far + 25 else d < far
		if want ~= q.on and left > 0 then
			left -= 1
			q.on = want
			q.model.Parent = if want then R.view.root else nil
		end
	end
end
--- Стены между камерой и героем: окно шире самого героя, чтобы видеть, кто рядом.
local function walls(R)
	fade:tick()
	local h, c = Here.pos, Here.cam
	if not h then return end
	local ox, oy, oz = R.origin.X, R.origin.Y, R.origin.Z
	local hx, hz, cx, cz = h.X - ox, h.Z - oz, c.X - ox, c.Z - oz
	for _, e in R.view.edges do
		if e.zone and e.zone.on == false then continue end
		local a = (cx - e.x) * e.dx + (cz - e.z) * e.dz
		if a <= 0 then continue end
		local b = (hx - e.x) * e.dx + (hz - e.z) * e.dz
		if b >= 0.5 then continue end
		local t = a / (a - b)
		local px, pz, py = cx + (hx - cx) * t - e.x, cz + (hz - cz) * t - e.z, c.Y + (h.Y - c.Y) * t - oy
		local side = math.abs(px * -e.dz + pz * e.dx)
		if py < WALL + 9 and side < e.len / 2 + (if e.post then 12 else 15) then
			for _, p in e.parts do fade:want(p, 0.86) end
		end
	end
end

----------------------------------------------------------------
local mute = {} -- вид ловушки → когда звучала
local function trapStep(R, now: number, dt: number)
	local f = Here.focus
	local x, z = f.X - R.origin.X, f.Z - R.origin.Z
	for _, q in R.traps do
		if q.zone and q.zone.on == false then continue end
		local t = q.t
		local d = (t.x - x) ^ 2 + (t.z - z) ^ 2
		if d > 90 * 90 then continue end
		q.o.step(now, dt)
		local beat = if t.t == "blades" then (now + t.phase) // (t.period / 2) else q.o.hit == true
		if beat ~= q.beat then
			local first = q.beat == nil
			q.beat = beat
			if not first and beat and d < 46 * 46 and (mute[t.t] or 0) < Here.t then
				mute[t.t] = Here.t + 0.14
				sound("trap_" .. t.t, at(R, t.x, t.z, 1), { vol = 0.55 })
			end
		end
	end
end
function Dungeon.step(dt: number)
	Load.step(dt)
	local R = cur
	if not R then return end
	if R.leave then
		if Here.focus.X < 6000 or os.clock() - R.leave > 4 then drop(R) end
		return
	end
	local now = Ctl.now()
	-- достройка: предметы и ловушки от ближних к дальним, понемногу
	if R.qi <= #R.queue then
		local t0 = os.clock()
		local lim = if Load.on then 0.008 else 0.0025
		while R.qi <= #R.queue and os.clock() - t0 < lim do
			local q = R.queue[R.qi]
			R.qi += 1
			Ctl.guard("предмет подземелья", q[1], R, q[2])
		end
	end
	if R.gift then reward(R) end
	if Here.pos then R.glow.CFrame = CF(Here.pos + V(0, 8, 1.5)) end
	local f = Here.focus
	local x, z = f.X - R.origin.X, f.Z - R.origin.Z
	for _, q in R.objs do
		if q.o and q.o.step and not (q.zone and q.zone.on == false) and (q.x - x) ^ 2 + (q.z - z) ^ 2 < 110 * 110 then q.o.step(now, dt) end
	end
	for _, q in R.gates do if q.o.step and (q.x - x) ^ 2 + (q.z - z) ^ 2 < 130 * 130 then q.o.step(now, dt) end end
	trapStep(R, now, dt)
	alive:step()
	fade:step(dt)
end
function Dungeon.slow()
	local R = cur
	if not R or R.leave then return end
	turn += 1
	zones(R)
	walls(R)
	if turn % 2 == 0 then where(R) end
	if offerAt and Here.dist(R.origin.X + offerAt.x, R.origin.Z + offerAt.z) > 16 then shutGifts() end
	local c = Dungeon.curse
	if R.label and c then
		R.label.a.Text = `{L("Wave", "Волна")} {c.wave} {L("of", "из")} {c.of}`
		R.label.b.Text = if c.till then clock(c.till - Ctl.now()) else ""
	end
end
function Dungeon.init()
	Ctl.Net.on("Dg", function(kind: string, ...)
		local f = ON[kind]
		if not f then return end
		if kind ~= "load" and kind ~= "state" and kind ~= "out" and not cur then return end
		Ctl.guard("подземелье " .. kind, f, ...)
	end)
	Ctl.State.playing:Connect(function(c) if not c then leave() end end)
end
return Dungeon
