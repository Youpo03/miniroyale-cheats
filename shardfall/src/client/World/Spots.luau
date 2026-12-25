--!nonstrict
--[[ Точки открытого мира: камни пути, входы в подземелья, жилы и травы, тайники и записи, места заданий, алтари, костры, разлом, портал возврата, место мирового босса, салют.
Каждая живёт только рядом (SHOW), вид — из Props, состояние — из данных героя и событий сервера, действие — через Interact.
Spots.slow() · Spots.step(dt) · Spots.event(ключ, событие|nil) · Spots.portal(данные|nil) · Spots.clear() · Spots.find(ключ) → точка («wp:hearth», «node:12», «secret:lore_1», «touch:mossford» …) ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Data, Shared = Ctl.Data, Ctl.Shared
local Props, Kit = require(Shared.Models.Props), require(Shared.Models.Kit)
local WorldMap, Layout, Quests, Runs = require(Shared.Game.WorldMap), require(Shared.Game.Layout), require(Shared.Game.Quests), require(Shared.Game.Runs)
local Ui, Comp = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp)
local Here = require(script.Parent.Here)
local Height = require(script.Parent.Height)
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local NEON = Enum.Material.Neon
local L = Here.L

local Spots = {}
local SHOW = { 150, 190, 230 }
local list, byKey, shown, folder = nil, {}, {}, nil
local till = {} -- жила → когда вырастет снова
local quest = {} -- место → подпись дела по заданию
local boss, rift, festival = nil, nil, false

local function name(t): string return Ctl.Loc.t(t) end
local function char() return Ctl.State and Ctl.State.char end
local function clock(sec: number): string
	sec = math.max(0, sec // 1)
	return string.format("%d:%02d", sec // 60, sec % 60)
end
local function burst(pos: Vector3, color, n: number?)
	if Ctl.Vfx and Ctl.Vfx.burst then Ctl.Vfx.burst(pos, { color = color, n = n or 24, size = 1, speed = 14, life = 0.9 }) end
end
local function toast(t: string, o) if Ctl.Toast then Ctl.Toast.show(t, o) end end
--- Надпись в воздухе: api.set(заголовок, строка).
local function label(at: Vector3, color, dist: number?)
	local p = Kit.part(folder, V(0.2, 0.2, 0.2), CF(at), "ffffff", nil, { tr = 1, shadow = false, name = "Label" })
	local g = Instance.new("BillboardGui")
	g.Size, g.LightInfluence, g.MaxDistance, g.AlwaysOnTop = UDim2.fromOffset(300, 52), 0, dist or 320, true
	g.Adornee = p
	g.Parent = p
	local a = Ui.text(g, "", { s = Ui.U(1, 0, 0, 24), size = 18, font = "title", color = color, x = "c", edge = "0a0806", edgeW = 1.6 })
	local b = Ui.text(g, "", { s = Ui.U(1, 0, 0, 18), p = Ui.U(0, 0, 0, 25), size = 14, font = "reg", color = "text", x = "c", edge = "0a0806", edgeW = 1.3 })
	return { part = p, set = function(t: string, s: string)
		if a.Text ~= t then a.Text = t end
		if b.Text ~= s then b.Text = s end
	end }
end
--- Столб света: видно издалека, куда бежать.
local function shaft(x: number, y: number, z: number, color, w: number)
	local out = {}
	for i, q in { { w, 0.72 }, { w * 0.4, 0.45 } } do
		out[i] = Kit.part(folder, V(420, q[1], q[1]), CF(x, y + 208, z) * A(0, 0, math.pi / 2), if i == 2 then Kit.mix(color, "ffffff", 0.5) else color, NEON, { shape = "Cylinder", tr = q[2], shadow = false, name = "Shaft" })
	end
	return out
end

---------------------------------------------------------------- виды точек
-- make(точка, cf) → предмет Props; state(точка, герой) → состояние; act(точка) → описание для Interact; on(точка) — показывать ли; far — видно дальше обычного
local KIND = {}
KIND.wp = {
	make = function(s, cf) return Props.waypoint(folder, cf, Data.regions[s.place.region].color) end,
	state = function(s, c) return if c and c.world.waypoints[s.id] then "on" else "off" end,
	change = function(s, st) if st == "on" then burst(V(s.x, s.y + 5, s.z), Data.regions[s.place.region].color, 40) end end,
	act = function(s)
		return { r = 12, h = 9.4, icon = "poi_waypoint", text = function() return L("Fast travel", "Быстрое путешествие") end, note = function() return name(s.place.name) end,
			can = function() return s.st == "on" end, run = function() if Ctl.Win then Ctl.Win.open("map", { travel = true }) end end }
	end,
}
KIND.gate = {
	act = function(s)
		local id = s.place.dungeon
		return { r = 15, h = 9, icon = if Ctl.Icons and Ctl.Icons.has("dg_" .. id) then "dg_" .. id else "dungeon-gate", text = function() return L("Enter: ", "Войти: ") .. name(Data.dungeons[id].name) end,
			note = function()
				local c = char()
				if not c then return nil end
				local ok, _, need = Runs.can(c, id, 1)
				return if ok then `{L("level", "уровень")} {Data.dungeons[id].lvl}` else `<font color="#ff8a7a">{L("needs level", "нужен уровень")} {need or Data.dungeons[id].lvl}</font>`
			end,
			run = function() if Ctl.Win then Ctl.Win.open("dungeon", { id = id }) end end }
	end,
}
KIND.node = {
	make = function(s, cf) return Props.node(folder, cf, s.node.k, s.node.mat) end,
	state = function(s) return if (till[s.id] or 0) > Ctl.now() then "empty" else "full" end,
	act = function(s)
		local m = Data.materials[s.node.mat]
		return { r = 9, h = 5.4, hold = 0.9, icon = m.icon or "sickle", text = function() return (if s.node.k == "herb" then L("Gather: ", "Сорвать: ") else L("Mine: ", "Добыть: ")) .. name(m.name) end,
			can = function() return s.st == "full" end,
			run = function()
				local ok, r = Ctl.quiet("World.use", "node", s.id)
				if ok and type(r) == "table" then
					till[s.id] = r.till or Ctl.now() + 300
					burst(V(s.x, s.y + 2, s.z), Props.ORE[s.node.mat] or "ffffff", 26)
					if Ctl.Audio then Ctl.Audio.play(if s.node.k == "herb" then "pick" else "gem_in", V(s.x, s.y + 2, s.z)) end
					if Ctl.Toast then Ctl.Toast.loot(r.stack, r.n) end
				elseif r == "err_cd" then
					-- сорвано раньше, до перезахода: придёт позже
					till[s.id] = Ctl.now() + 60
					toast(L("It has not grown back yet", "Ещё не выросло"), { color = "warn", icon = "hourglass" })
				elseif Ctl.Toast then Ctl.Toast.err(r) end
			end }
	end,
}
--- Прочитать запись из истории мира.
local function read(id: string)
	local sec = Data.secrets[id]
	Comp.modal(name(sec.name), { w = 520 }, function(body, close)
		Comp.icon(body, "lore", { size = 44, color = "9ad8ff", o = 0 })
		Ui.text(body, name(sec.text), { wrap = true, x = "c", size = 19, font = "lore", color = "f0e6d0", line = 1.12, o = 1 })
		Comp.button(body, L("Close", "Закрыть"), { s = Ui.U(0, 170, 0, 36), kind = "gold", o = 3 }, close)
	end)
end
KIND.secret = {
	make = function(s, cf) return if s.sec.kind == "lore" then Props.lore(folder, cf) else Props.chest(folder, cf, s.sec.tier or 2) end,
	state = function(s, c) return if c and c.world.secrets[s.id] then "open" else "ready" end,
	act = function(s)
		local lore = s.sec.kind == "lore"
		return { r = 9, h = if lore then 9.2 else 5.6, hold = if lore then nil else 0.6, icon = if lore then "lore" else "locked-chest", text = function() return (if lore then L("Read: ", "Прочесть: ") else L("Open: ", "Открыть: ")) .. name(s.sec.name) end,
			can = function() return lore or s.st ~= "open" end,
			run = function()
				if s.st == "open" then
					if lore then read(s.id) end
					return
				end
				local ok = Ctl.ask("World.use", "secret", s.id)
				if not ok then return end
				s.taken = true
				if Ctl.Audio then Ctl.Audio.play(if lore then "quest_step" else "chest", V(s.x, s.y + 2, s.z)) end
				burst(V(s.x, s.y + 4, s.z), if lore then "9ad8ff" else "ffd070", 36)
				if lore then read(s.id) else toast(`{L("Stash found", "Найден тайник")}: {name(s.sec.name)}`, { color = "goldHi", icon = "secret" }) end
			end }
	end,
}
KIND.touch = {
	on = function(s) return quest[s.id] ~= nil end,
	make = function(s, cf) return Props.touch(folder, cf) end,
	act = function(s)
		return { r = 9, h = 8, hold = 1, pri = 3, icon = "quest_ready", text = function() return quest[s.id] or "" end, can = function() return quest[s.id] ~= nil end,
			run = function()
				if Ctl.ask("World.use", "touch", s.id) then
					if Ctl.Audio then Ctl.Audio.play(if s.id == "mossford" then "shrine" else "quest_step", V(s.x, s.y + 3, s.z)) end
					burst(V(s.x, s.y + 4, s.z), "ffd070", 36)
				end
			end }
	end,
}
KIND.rest = {
	make = function(_, cf) return Props.campfire(folder, cf) end,
	act = function(s)
		return { r = 12, h = 6, hold = 0.8, icon = "campfire", text = function() return quest[s.id] or L("Rest by the fire", "Отдохнуть у огня") end, note = function() return L("restores everything and gives a bonus", "восстановит всё и даст прибавку") end,
			run = function()
				if Ctl.ask("World.use", "rest", s.id) then
					toast(L("Rested: life, mana and flasks are full", "Отдых: здоровье, мана и фляги полны"), { color = "ffb870", icon = "campfire", sound = "drink" })
					local p = Here.pos
					if p then burst(p, "ffb870", 30) end
				end
			end }
	end,
}
KIND.altar = {
	make = function(s, cf) return Props.altar(folder, cf, Data.monsters[s.place.boss].look and "ff5040" or nil) end,
	state = function() return if boss and boss.live then "off" else "on" end,
	act = function(s)
		return { r = 13, h = 9, hold = 1.6, icon = "event_boss", text = function() return L("Summon: ", "Призвать: ") .. name(Data.monsters[s.place.boss].name) end,
			note = function()
				local n = if Ctl.State then Ctl.State.have("sigil_boss") else 0
				return `<font color="{if n > 0 then "#a8e08a" else "#ff8a7a"}">{name(Data.materials.sigil_boss.name)}: {n}</font>`
			end,
			can = function() return not boss end,
			run = function() if Ctl.ask("World.use", "altar", s.id) and Ctl.Audio then Ctl.Audio.play("boom_void", V(s.x, s.y, s.z)) end end }
	end,
}
KIND.back = {
	make = function(_, cf) return Props.portal(folder, cf, "60b8ff", 0.95, true) end,
	act = function(s)
		return { r = 11, h = 10.6, pri = 2, icon = "portal", text = function() return L("Go back to: ", "Вернуться: ") .. s.to end, note = function() return `{L("closes in", "закроется через")} {clock(s.till - Ctl.now())}` end,
			run = function() Ctl.ask("World.back") end }
	end,
	tick = function(s) if Ctl.now() > s.till then Spots.portal(nil) end end,
}
KIND.rift = {
	far = 420,
	make = function(s, cf)
		s.label = label(V(s.x, s.y + 21, s.z), "d0a0ff", 420)
		s.shaft = shaft(s.x, s.y, s.z, "a040ff", 5)
		return Props.rift(folder, cf)
	end,
	tick = function(s) if rift and s.label then s.label.set(`{L("Rift", "Разлом")} · {L("level", "уровень")} {rift.lvl}`, `{L("wave", "волна")} {math.min(rift.wave or 1, 4)}/4 · {clock((rift.t1 or 0) - Ctl.now())}`) end end,
	gone = function(s) burst(V(s.x, s.y + 7, s.z), "c070ff", 60) end,
}
KIND.boss = {
	far = 520,
	make = function(s)
		s.label = label(V(s.x, s.y + 24, s.z), "ff8a70", 520)
		s.shaft = shaft(s.x, s.y, s.z, "ff4030", 6)
		return nil
	end,
	tick = function(s)
		if not boss or not s.label then return end
		local t = name(Data.monsters[boss.mob].name)
		s.label.set(t, if boss.live then L("the hunt is on!", "охота началась!") else `{L("awakens in", "пробудится через")} {clock((boss.t0 or 0) - Ctl.now())}`)
	end,
}

---------------------------------------------------------------- список
local function add(kind: string, id: string, x: number?, z: number?, yaw: number?, more)
	if not x or not z then return nil end
	local s = more or {}
	s.kind, s.id, s.key, s.x, s.z, s.yaw, s.y = kind, id, kind .. ":" .. id, x, z, yaw or 0, 0
	byKey[s.key] = s
	table.insert(list, s)
	return s
end
local function build()
	list = {}
	for _, p in Data.list.places do
		local rot = Layout.rot(p.id)
		if p.wp then
			local x, z = Layout.spot(p.id, "wp")
			add("wp", p.id, x, z, rot, { place = p })
		end
		if p.dungeon then
			local x, z = Layout.spot(p.id, "portal")
			add("gate", p.id, x, z, rot, { place = p })
		end
		if p.secret then
			local x, z = Layout.spot(p.id, "secret")
			add("secret", p.secret, x, z, rot + math.pi, { place = p, sec = Data.secrets[p.secret] })
		end
		if p.boss then
			local x, z = Layout.spot(p.id, "altar")
			add("altar", p.id, x, z, rot, { place = p })
		end
		if p.rest then
			local x, z = Layout.spot(p.id, "rest")
			add("rest", p.id, x, z, rot, { place = p })
		end
	end
	for _, q in Data.list.quests do
		for _, step in q.steps do
			for _, g in step do
				if type(g) == "table" and g[1] == "touch" and not byKey["touch:" .. g[2]] and not byKey["rest:" .. g[2]] then
					local x, z = Layout.spot(g[2], "touch")
					add("touch", g[2], x, z, Layout.rot(g[2]), { place = Data.places[g[2]] })
				end
			end
		end
	end
	for _, n in WorldMap.nodes() do add("node", tostring(n.id), n.x, n.z, n.id * 1.7 % 6.28, { node = n }) end
end
function Spots.find(key: string) return byKey[key] end
function Spots.all()
	if not list then build() end
	return list
end

---------------------------------------------------------------- показ
local function sync(s, quiet: boolean?)
	local k = KIND[s.kind]
	if not k.state then return end
	local st = k.state(s, char())
	if s.taken and st == "ready" then st = "open" end
	if st == s.st then return end
	local first = s.st == nil
	s.st = st
	if s.o and s.o.set then s.o.set(st, nil, first or quiet) end
	if not first and k.change then k.change(s, st) end
end
local function show(s)
	local k = KIND[s.kind]
	folder = folder or Ctl.folder("Spots")
	s.y, s.sure = Height.exact(s.x, s.z)
	s.checked = Here.t
	s.o = if k.make then k.make(s, CF(s.x, s.y, s.z) * A(0, s.yaw, 0)) else nil
	s.st, s.taken = nil, nil
	sync(s, true)
	if k.act and Ctl.Interact then
		local a = k.act(s)
		a.id, a.pos = s.key, V(s.x, s.y, s.z)
		s.off = Ctl.Interact.add(a)
	end
	shown[s] = true
end
local function hide(s)
	shown[s] = nil
	if s.off then s.off() end
	if s.o then s.o.model:Destroy() end
	if s.label then s.label.part:Destroy() end
	for _, p in s.shaft or {} do p:Destroy() end
	s.off, s.o, s.label, s.shaft, s.st = nil, nil, nil, nil, nil
end
local function remove(s)
	if shown[s] then
		local k = KIND[s.kind]
		if k.gone then k.gone(s) end
		hide(s)
	end
	byKey[s.key] = nil
	local i = list and table.find(list, s)
	if i then table.remove(list, i) end
end
-- какие дела (touch) сейчас нужны герою
local function wants()
	table.clear(quest)
	local c = char()
	for id, a in c and c.quests.active or {} do
		local q = Data.quests[id]
		local step = q and q.steps[a.st]
		for i, g in step or {} do
			if type(g) == "table" and g[1] == "touch" and ((a.p and a.p[tostring(i)]) or 0) < 1 then quest[g[2]] = name(g[3] or Data.places[g[2]].name) end
		end
	end
end
local turn = 0
function Spots.slow()
	if not char() then return end
	if not list then build() end
	turn += 1
	if turn % 3 == 1 then wants() end
	local r = SHOW[Here.level]
	local made = 0
	for _, s in list do
		local k = KIND[s.kind]
		local far = k.far or r
		local d = Here.dist(s.x, s.z)
		local on = d < far and (not k.on or k.on(s))
		if shown[s] then
			if not on and (d > far + 25 or k.on and not k.on(s)) then
				hide(s)
				continue
			end
			sync(s)
			if k.tick then k.tick(s) end
			-- земля догрузилась — ставим предмет точно на неё
			if not s.sure and Here.t - s.checked > 2.5 then
				local y, sure = Height.exact(s.x, s.z)
				s.checked, s.sure = Here.t, sure
				if sure and math.abs(y - s.y) > 0.25 then
					hide(s)
					show(s)
				end
			end
		elseif on and made < 2 then
			made += 1
			show(s)
		end
	end
end

---------------------------------------------------------------- салют в праздник
local sky, nextBoom, shot = nil, 0, 0
local COLORS = { "ff6a5a", "ffd45a", "7ae08a", "6ab8ff", "d08aff", "ff9ad0" }
local function fireworks()
	if not festival or Here.t < nextBoom or Here.level == 1 then return end
	nextBoom = Here.t + 0.7 + math.random() * 1.6
	local p = Data.places.hearth
	if Here.dist(p.x, p.z) > 330 then return end
	if not sky then
		sky = {}
		for i, c in COLORS do
			local a = Kit.part(folder, V(1, 1, 1), CF(0, 6000, 0), "ffffff", nil, { tr = 1, shadow = false, name = "Sky" })
			sky[i] = { a, Kit.emitter(a, { tex = "spark", colors = { c, "ffffff" }, size = { { 0, 1.6 }, { 0.7, 1.1 }, { 1, 0 } }, tr = { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }, life = { 1.1, 1.9 }, rate = 0, speed = { 26, 40 }, spread = 180, acc = V(0, -11, 0), drag = 1.5 }) }
		end
	end
	shot = shot % #COLORS + 1
	local q = sky[shot]
	local a, d = math.random() * 6.28, 30 + math.random() * 90
	q[1].CFrame = CF(p.x + math.cos(a) * d, WorldMap.placeHeight.hearth and WorldMap.placeHeight.hearth + 80 + math.random() * 34 or 110, p.z + math.sin(a) * d)
	task.defer(function() if q[1].Parent then q[2]:Emit(54) end end)
end
function Spots.step(dt: number)
	local t = Here.t
	for s in shown do
		local o = s.o
		if o and o.step then
			local d = Here.dist(s.x, s.z)
			if d < 170 and Here.seen(s.x, s.y + 4, s.z, 10) then o.step(t, dt) end
		end
		if s.shaft then
			local k = 0.06 * math.sin(t * 2.2)
			s.shaft[1].Transparency, s.shaft[2].Transparency = 0.74 + k, 0.5 + k
		end
	end
	if festival then fireworks() end
end

---------------------------------------------------------------- события мира
function Spots.event(key: string, ev)
	if not list then build() end
	if key == "rift" then
		local old = byKey["rift:rift"]
		if ev and old and old.x == ev.x and old.z == ev.z then
			if rift and ev.wave ~= rift.wave and shown[old] then burst(V(old.x, old.y + 6, old.z), "c070ff", 46) end
			rift = ev
			return
		end
		if old then remove(old) end
		rift = ev
		if ev then add("rift", "rift", ev.x, ev.z, 0) end
	elseif key == "boss" then
		local old = byKey["boss:boss"]
		if ev and old and old.at == ev.place then
			boss = ev
			return
		end
		if old then remove(old) end
		boss = ev
		if ev then
			local p = Data.places[ev.place]
			add("boss", "boss", p.x, p.z, 0, { at = ev.place })
		end
	elseif key == "festival" then festival = ev ~= nil end
end
--- Портал возврата в городе; данные {x, z, till} — куда он ведёт.
function Spots.portal(d)
	if not list then build() end
	local old = byKey["back:back"]
	if old then remove(old) end
	if not d then return end
	local x, z = Layout.at("hearth", 12, 27)
	local p = WorldMap.placeAt(d.x, d.z, 12)
	local to = if p then name(p.name) else name(Data.regions[WorldMap.regionAt(d.x, d.z)].name)
	add("back", "back", x, z, math.pi, { till = d.till, to = to })
end
function Spots.clear()
	for s in table.clone(shown) do hide(s) end
	for _, key in { "rift:rift", "boss:boss", "back:back" } do if byKey[key] then remove(byKey[key]) end end
	for _, q in sky or {} do q[1]:Destroy() end
	sky = nil
	boss, rift, festival = nil, nil, false
	table.clear(quest) table.clear(till)
end
return Spots
