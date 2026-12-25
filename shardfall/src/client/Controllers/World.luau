--!nonstrict
--[[ Открытый мир глазами игрока: свет, погода и музыка региона, природа, жители, точки, живые постройки, события.
World.region (id), World.place (запись места или nil), World.changed (Signal: "region"|"place", id) · World.ground(x, z, y?) → высота земли, и в подземелье тоже
World.npc(id) → {model, pos} · World.mood(таблица|nil, сек?) — временный свет поверх остального (поля — World/Sky) · World.flash(сила, сек)
Вся работа — в помощниках client/World/*; здесь они запускаются по очереди и делят кадр. ]]
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Data = Ctl.Data
local WorldMap = require(Ctl.Shared.Game.WorldMap)
local Signal = require(Ctl.Shared.Core.Signal)
local Ui = require(script.Parent.Parent.UI.Ui)
local Kit = require(Ctl.Shared.Models.Kit)
local home = script.Parent.Parent:WaitForChild("World")
local Here, Height, Sky, Weather, Green = require(home.Here), require(home.Height), require(home.Sky), require(home.Weather), require(home.Green)
local Folk, Spots, Alive, Fade = require(home.Folk), require(home.Spots), require(home.Alive), require(home.Fade)
local hex, L = Kit.hex, Here.L

local World = { region = nil, place = nil, changed = Signal.new(), events = {}, inside = false }
local alive, fade = Alive.new(), Fade.new(4.5)
local tall = {} -- высокие постройки: модель → {pos, cf, size, parts}
local seen, greeted = {}, false -- в каких регионах уже были
local turn = 0
local BUDGET = { 1.6, 2.2, 3 } -- миллисекунд на природу в кадре
local NEAR = 480 -- о разломе и боссе сообщаем, если они в этих пределах; дальние видны в списке событий HUD

local function name(t): string return Ctl.Loc.t(t) end
local function char() return Ctl.State and Ctl.State.char end
local function toast(t: string, o) if Ctl.Toast then Ctl.Toast.show(t, o) end end
local function big(t: string, s: string?, o) if Ctl.Toast then Ctl.Toast.big(t, s, o) end end
local function icon(id: string, other: string): string return if Ctl.Icons and Ctl.Icons.has(id) then id else other end

---------------------------------------------------------------- свет регионов
-- сверх Data.regions[..].light: насыщенность, лучи, звёзды, сияние
local LOOK = {
	town = { sat = 0.1, rays = 0.09, bloom = 0.6, glare = 0.2, decay = "c89a70" },
	forest = { sat = 0.12, rays = 0.13, contrast = 0.08, decay = "8aa078" },
	swamp = { sat = -0.06, contrast = 0.1, rays = 0.03, decay = "5a6a50", offset = 0.05 },
	canyon = { sat = 0.1, rays = 0.1, glare = 0.35, contrast = 0.08, decay = "c88a58" },
	ice = { sat = 0.02, rays = 0.06, glare = 0.25, bloom = 0.65, decay = "90a8c8" },
	ash = { sat = 0.08, contrast = 0.14, glare = 0.5, bloom = 0.8, th = 1.1, decay = "a0402a", rays = 0.04 },
	isles = { sat = 0.18, bloom = 0.9, th = 1.1, stars = 4500, glare = 0.3, decay = "6a50a8", contrast = 0.06, rays = 0.05 },
}
-- особые места: правят итоговый свет региона
local function tone(k: number, fog: string, more)
	local c = hex(fog)
	return function(t)
		t.fog, t.amb, t.out = t.fog:Lerp(c, k), t.amb:Lerp(c, k * 0.35), t.out:Lerp(c, k * 0.35)
		for n, v in more or {} do t[n] += v end
	end
end
local PLACE = {
	hearth = tone(0.25, "ffd8a0", { bloom = 0.12, sat = 0.03 }),
	spider_hollow = tone(0.55, "8a9a72", { density = 0.09, haze = 0.8, bright = -0.5, sat = -0.08 }),
	elder_oak = tone(0.3, "c8f0a0", { density = 0.04, bloom = 0.2 }),
	whisper_glade = tone(0.4, "b8f0e0", { bloom = 0.25, sat = 0.06 }),
	mother_pool = tone(0.45, "7a9a5a", { density = 0.06, bright = -0.3 }),
	leviathan = tone(0.3, "f0c088", { contrast = 0.04 }),
	hot_springs = tone(0.35, "e8f0f0", { density = 0.05, bright = 0.1 }),
	jotun_throne = tone(0.45, "8ab8e8", { density = 0.07, bright = -0.5, sat = -0.05 }),
	frozen_lake = tone(0.25, "b8e0ff", { bloom = 0.15 }),
	drake_nest = tone(0.45, "a03820", { density = 0.05, contrast = 0.05 }),
	obsidian_bridge = tone(0.35, "b04020", { bloom = 0.2 }),
	void_citadel = tone(0.5, "5a30a0", { density = 0.05, bright = -0.6, contrast = 0.05 }),
	abyss_edge = tone(0.55, "4a2090", { density = 0.05, bright = -0.7, contrast = 0.06 }),
	palm = tone(0.3, "c0a0ff", { bloom = 0.15 }),
}
local function eclipse(t)
	local v = hex("5a2f96")
	t.fog, t.amb, t.out = t.fog:Lerp(v, 0.72), t.amb:Lerp(hex("4a3278"), 0.62), t.out:Lerp(hex("5c3c94"), 0.62)
	t.decay, t.tint = hex("8a30c0"), t.tint:Lerp(hex("dcc4ff"), 0.75)
	t.clock, t.bright, t.stars, t.rays = 18.35, 0.9, 5000, 0
	t.density = math.min(0.5, t.density + 0.05)
	t.haze += 0.5
	t.contrast += 0.08
	t.bloom += 0.3
end
local function light(sec: number?)
	local r = World.region
	if not r then return end
	local t = Sky.look(Data.regions[r].light)
	for k, v in LOOK[r] or {} do t[k] = v end
	Sky.set("region", t, sec)
	Sky.set("place", World.place and PLACE[World.place.id] or nil, sec)
end
function World.mood(t, sec: number?) Sky.set("mood", t, sec or (t and t.sec) or 1.5) end
function World.flash(k: number, sec: number?) Sky.flash(k, sec) end

---------------------------------------------------------------- где герой
local function levels(r): string return `{L("levels", "уровни")} {r.lvl[1] or r.lvl.a}–{r.lvl[2] or r.lvl.b}` end
local function visited(id: string): boolean
	local c = char()
	if not c then return true end
	for p in c.world.places do if Data.places[p] and Data.places[p].region == id then return true end end
	return false
end
local function enter(id: string)
	local r = Data.regions[id]
	local first = not seen[id] and not visited(id)
	seen[id] = true
	if first then big(name(r.name), `{levels(r)} · {name(r.desc)}`, { color = r.color, icon = icon("region_" .. id, "map"), sound = "quest_new", time = 4.5 })
	elseif greeted then toast(`{name(r.name)} · {levels(r)}`, { color = r.color, icon = icon("region_" .. id, "map"), time = 3 }) end
	greeted = true
	local c = char()
	if c and (r.lvl[1] or r.lvl.a) > c.lvl + 7 then toast(L("The monsters here are much stronger than you", "Здешние монстры намного сильнее тебя"), { color = "bad", icon = "skull" }) end
end
local function where()
	local f = Here.focus
	local id = (Here.pos and Ctl.player:GetAttribute("Region")) or WorldMap.regionAt(f.X, f.Z)
	if not Data.regions[id] then id = WorldMap.regionAt(f.X, f.Z) end
	local p = WorldMap.placeAt(f.X, f.Z, 14)
	local quick = if World.region == nil then 0 elseif Here.moved < 0.6 then 0.8 else 3
	if World.region ~= id then
		World.region, World.place = id, p
		light(quick)
		Weather.set(id)
		if char() and Here.pos then enter(id) end
		World.changed:Fire("region", id)
	elseif World.place ~= p then
		World.place = p
		light(quick)
		World.changed:Fire("place", p and p.id or nil)
	end
end

---------------------------------------------------------------- музыка
local song = {}
local function music(layer: string, key: string?)
	if song[layer] == key then return end
	song[layer] = key
	if Ctl.Audio then Ctl.Audio.music(key, layer) end
end
local amb
local function sounds()
	local play = char() ~= nil and not World.inside
	local r = play and World.region and Data.regions[World.region]
	if play then
		music("region", r and (r.music or World.region) or nil)
		if amb ~= World.region then
			amb = World.region
			if Ctl.Audio then Ctl.Audio.ambience(amb) end
		end
	else
		music("region", nil)
		amb = nil
	end
	local e = World.events
	local b, q = play and e.boss, play and e.rift
	local p = b and Data.places[b.place]
	if p and b.live and Here.dist(p.x, p.z) < 130 then
		music("boss", if b.lvl < 25 then "boss1" elseif b.lvl < 45 then "boss2" elseif b.lvl < 58 then "boss3" else "boss4")
	elseif song.boss then music("boss", nil) end
	music("event", if q and Here.dist(q.x, q.z) < 70 then "dungeon3" elseif play and e.eclipse and World.region ~= "town" then "void" else nil)
end

---------------------------------------------------------------- события мира
-- закончилось само, по времени (победу сообщает лента новостей)
local function expired(ev): boolean return ev.t1 ~= nil and Ctl.now() >= ev.t1 - 1.5 end
local function event(key: string, ev, quiet: boolean?)
	local old = World.events[key]
	World.events[key] = ev
	Spots.event(key, ev)
	if key == "eclipse" then
		Sky.set("event", if ev and not World.inside then eclipse else nil, 6)
		Weather.want("eclipse", ev ~= nil and not World.inside)
	elseif key == "festival" then Weather.want("festival", ev ~= nil and World.region == "town") end
	if quiet or not char() or World.inside then return end
	if key == "boss" then
		local e = ev or old
		local p = e and Data.places[e.place]
		if not p or Here.dist(p.x, p.z) > NEAR then return end
		local n = name(Data.monsters[e.mob].name)
		local at = `{name(p.name)} · {L("level", "уровень")} {e.lvl}`
		if not ev then
			if expired(old) then toast(`{n}: {L("gone for now", "на этот раз ушёл")}`, { color = "dim", icon = "event_boss" }) end
		elseif ev.live and not (old and old.live) then toast(`{n}: {L("the hunt is on!", "охота началась!")}`, { color = "ff8a70", icon = "event_boss", time = 6, sound = "mob_boss_alert" })
		elseif not old then big(n, `{L("awakens soon", "скоро пробудится")} · {at}`, { color = "ff7a5a", icon = "event_boss", sound = "mob_boss_alert", time = 4 }) end
	elseif key == "rift" then
		local e = ev or old
		if not e or Here.dist(e.x, e.z) > NEAR then return end
		if not ev then
			if expired(old) then toast(L("The rift has closed by itself", "Разлом закрылся сам"), { color = "dim", icon = "event_rift" }) end
		elseif not old then
			local p = WorldMap.placeAt(ev.x, ev.z, 60)
			local at = name(if p then p.name else Data.regions[WorldMap.regionAt(ev.x, ev.z)].name)
			big(L("A rift has opened", "Открылся разлом"), `{at} · {L("level", "уровень")} {ev.lvl}`, { color = "c080ff", icon = "event_rift", sound = "portal", time = 3.5 })
		end
	elseif key == "eclipse" then
		if ev then
			big(L("Eclipse", "Затмение"), L("Monsters are stronger, the loot is richer", "Монстры сильнее, добыча щедрее"), { color = "b070ff", icon = "event_eclipse", sound = "boom_void", time = 4 })
			Sky.flash(0.35, 1.2)
		elseif old then toast(L("The sun is back", "Солнце вернулось"), { color = "ffd070", icon = "event_eclipse" }) end
	elseif key == "festival" and ev then big(L("Festival of the Hearth", "Праздник Очага"), L("Weekend bonuses for everyone", "Всем — прибавки до конца выходных"), { color = "ffd070", icon = "event_festival", time = 4 }) end
end

---------------------------------------------------------------- постройки
local function track(m)
	if tall[m] then return end
	tall[m] = { pos = m:GetPivot().Position }
end
local function measure(m, e)
	local cf, size = m:GetBoundingBox()
	e.cf, e.size, e.pos, e.r = cf, size, cf.Position, size.Magnitude / 2
	e.parts = {}
	for _, d in m:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 0.95 then table.insert(e.parts, d) end end
	e.whole = math.max(size.X, size.Z) < 46
	e.at = os.clock()
end
local function occlude()
	fade:tick()
	local a, b = Here.cam, Here.pos
	if not b or World.inside then return end
	b += Vector3.new(0, 1, 0)
	local f = Here.focus
	for m, e in tall do
		local dx, dz = e.pos.X - f.X, e.pos.Z - f.Z
		local reach = 90 + (e.r or 60)
		if dx * dx + dz * dz < reach * reach then
			-- модель могла догрузиться по частям — раз в несколько секунд перечитываем
			if not e.parts or #e.parts == 0 and os.clock() - e.at > 3 then measure(m, e) end
			if Fade.box(e.cf, e.size, a, b, 0.5) then
				for _, p in e.parts do
					if e.whole or Fade.box(p.CFrame, p.Size, a, b, 4) then fade:want(p, 0.8) end
				end
			end
		end
	end
	Green.hide(fade)
end

---------------------------------------------------------------- для соседей
function World.ground(x: number, z: number, y: number?): number
	if x > 6000 then
		local D = Ctl.Dungeon
		return if D and D.height then D.height(x, z) else 1000
	end
	return Height.at(x, z, y)
end
function World.npc(id: string) return Folk.get(id) end
function World.spot(key: string) return Spots.find(key) end

---------------------------------------------------------------- миг темноты при переносе
local shade
local function blink()
	if Ctl.Flow and Ctl.Flow.fade then return end
	if not shade then
		local root = Ui.screen("Blink", 90, { full = true })
		shade = Ui.frame(root, { s = Ui.U(1, 0, 1, 0), bg = "05060a", tr = 1 })
	end
	shade.BackgroundTransparency = 0.05
	Ui.tween(shade, 0.7, { BackgroundTransparency = 1 }, "Quad", "In")
end

----------------------------------------------------------------
function World.step(dt: number)
	Here.tick(dt)
	Height.frame()
	World.inside = Here.focus.X > 6000
	Sky.step(dt)
	Weather.step()
	fade:step(dt)
	if World.inside then return end
	Ctl.guard("природа", Green.step, BUDGET[Here.level])
	Ctl.guard("жители", Folk.step, dt)
	Ctl.guard("точки", Spots.step, dt)
	alive:step()
end
local was = false
function World.slow()
	Sky.slow()
	Weather.slow()
	turn += 1
	if World.inside ~= was then
		-- вошли в подземелье или вышли: погода и события остаются снаружи
		was = World.inside
		if was then
			Green.reset()
			Folk.clear()
			Weather.set(nil)
			Weather.want("festival", false)
			World.region, World.place = nil, nil
			Sky.set("place", nil, 0.5)
		end
		local e = World.events.eclipse
		Sky.set("event", if e and not was then eclipse else nil, 1)
		Weather.want("eclipse", e ~= nil and not was)
	end
	if not was then
		where()
		if World.events.festival then Weather.want("festival", World.region == "town") end
		Ctl.guard("природа", Green.slow)
		Ctl.guard("жители", Folk.slow)
		Ctl.guard("точки", Spots.slow)
	end
	occlude()
	if turn % 5 == 0 then sounds() end
end

local function known()
	for key, ev in Ctl.State.boot and Ctl.State.boot.events or {} do if not World.events[key] then event(key, ev, true) end end
end
function World.init()
	Sky.init()
	local Net = Ctl.Net
	Net.on("Event", function(key, ev) event(key, ev) end)
	Net.on("Portal", function(d)
		Spots.portal(d)
		if d and char() then toast(`{L("A portal back is waiting by the Hearth", "У Очага ждёт портал обратно")}: {Spots.find("back:back").to}`, { color = "7ab8ff", icon = "portal", sound = "portal", time = 5 }) end
	end)
	Net.on("Fade", blink)
	Net.on("Found", function(id)
		local p = Data.places[id]
		if not p then return end
		big(name(p.name), `{L("place discovered", "открыто новое место")} · {L("level", "уровень")} {p.lvl}`, { color = Data.regions[p.region].color, icon = icon("place_" .. p.kind, "map"), sound = "achieve", time = 2.8 })
	end)
	Net.on("Waypoint", function(id)
		local p = Data.places[id]
		if p then toast(`{L("Waypoint opened", "Открыт камень пути")}: {name(p.name)}`, { color = "7ad0ff", icon = "poi_waypoint", sound = "shrine", time = 4 }) end
	end)
	-- словами о победе скажет лента, здесь — только вспышка
	Net.on("RiftDone", function() Sky.flash(0.4, 0.8) end)
	Ctl.State.playing:Connect(function(c)
		if c then
			known()
			return
		end
		-- вернулись к выбору героя
		Spots.clear()
		table.clear(seen)
		greeted = false
		for key, ev in table.clone(World.events) do Spots.event(key, ev) end
	end)
	CollectionService:GetInstanceAddedSignal("Fade"):Connect(track)
	CollectionService:GetInstanceAddedSignal("Alive"):Connect(function(m) alive:add(m) end)
	CollectionService:GetInstanceRemovedSignal("Fade"):Connect(function(m) tall[m] = nil end)
	CollectionService:GetInstanceRemovedSignal("Alive"):Connect(function(m) alive:remove(m) end)
end
function World.start()
	for _, m in CollectionService:GetTagged("Fade") do if m:IsDescendantOf(Workspace) then track(m) end end
	for _, m in CollectionService:GetTagged("Alive") do if m:IsDescendantOf(Workspace) then alive:add(m) end end
	known()
end
return World
