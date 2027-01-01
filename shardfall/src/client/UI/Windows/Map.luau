--!nonstrict
-- Большая карта: мир целиком, найденные места, перенос между путевыми камнями, своя метка; в подземелье — план комнат.
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Map = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Map)
local WorldMap = require(Ctl.Shared.Game.WorldMap)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local SX, SZ = Data.world.size.x, Data.world.size.z

local KIND = {
	town = { "The last town", "Последний город" }, outpost = { "Outpost", "Застава" }, shrine = { "Shrine", "Святилище" }, goblin_camp = { "Goblin camp", "Лагерь гоблинов" }, hut = { "Lonely house", "Одинокий дом" }, ruin = { "Ruins", "Руины" },
	webs = { "Spider nest", "Паучье гнездо" }, entrance = { "Dungeon entrance", "Вход в подземелье" }, arena = { "Lair of a great beast", "Логово великого зверя" }, village_ruin = { "Abandoned village", "Брошенная деревня" }, shipwreck = { "Shipwreck", "Кладбище кораблей" },
	raider_camp = { "Raider camp", "Лагерь налётчиков" }, oasis = { "Oasis", "Оазис" }, arch = { "Stone arch", "Каменная арка" }, tower = { "Tower", "Башня" }, lake = { "Lake", "Озеро" }, den = { "Den", "Берлога" }, springs = { "Hot springs", "Горячие источники" },
	lava_bridge = { "Bridge over lava", "Мост над лавой" }, cult_camp = { "Cult camp", "Лагерь культа" }, garden = { "Garden", "Сад" },
}
-- середина региона на карте; подпись ставим рядом, где она не ложится на места
local MID, SPOT = {}, {}
for _, r in Data.list.regions do
	local x, z, n = 0, 0, 0
	for _, p in Data.list.places do
		if p.region == r.id then
			x += p.x
			z += p.z
			n += 1
		end
	end
	x, z = x / math.max(1, n), z / math.max(1, n)
	MID[r.id] = { x, z, n }
	local best, score = MID[r.id], -math.huge
	for dx = -260, 260, 65 do
		for dz = -240, 240, 40 do
			local ax, az = x + dx, z + dz
			if math.abs(ax) > SX - 330 or math.abs(az) > SZ - 90 or WorldMap.regionAt(ax - 200, az) ~= r.id or WorldMap.regionAt(ax + 200, az) ~= r.id then continue end
			local near = 2
			for _, p in Data.list.places do near = math.min(near, math.max(math.abs(p.x - ax) / 270, math.abs(p.z - az) / 75)) end
			local v = near * 3 - (math.abs(dx) + math.abs(dz)) / 400
			if v > score then best, score = { ax, az }, v end
		end
	end
	SPOT[r.id] = best
end

---------------------------------------------------------------- колесо, щипок, перетаскивание
local function control(w, api, onMove, onTap)
	local f = api.frame
	local keys = {} -- зажатые пальцы или мышь: вход → место
	local moved, from, pinch = 0, nil, nil
	local function at(i) return V2(i.Position.X, i.Position.Y) end
	local function inside(p: Vector2): Vector2 return (p - f.AbsolutePosition) / Ui.scale end
	local function count(): number
		local n = 0
		for _ in keys do n += 1 end
		return n
	end
	w.trove:add(f.InputBegan:Connect(function(i)
		local t = i.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
		keys[i] = at(i)
		if count() == 1 then moved, from = 0, { at(i), api.x, api.z } else from = nil end
	end))
	w.trove:add(UserInput.InputChanged:Connect(function(i)
		local t = i.UserInputType
		if t == Enum.UserInputType.MouseWheel then
			if Ui.over(f, at(i)) then onMove("zoom", if i.Position.Z > 0 then 1.22 else 1 / 1.22, inside(at(i))) end
			return
		end
		local k = if t == Enum.UserInputType.Touch then keys[i] else next(keys)
		if not k or t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
		if t == Enum.UserInputType.Touch then keys[i] = at(i) end
		if count() >= 2 then
			local a, b
			for _, p in keys do if not a then a = p elseif not b then b = p end end
			local d = (a - b).Magnitude
			if pinch and d > 4 then onMove("zoom", d / pinch, inside((a + b) / 2)) end
			pinch = d
			moved = 99
		elseif from then
			local d = (at(i) - from[1]) / Ui.scale
			moved = math.max(moved, d.Magnitude)
			if moved > 4 then onMove("to", from[2] - d.X / api.k, from[3] - d.Y / api.k) end
		end
	end))
	w.trove:add(UserInput.InputEnded:Connect(function(i)
		local k = if i.UserInputType == Enum.UserInputType.MouseButton1 then next(keys) elseif keys[i] then i else nil
		if not k then return end
		keys[k] = nil
		pinch = nil
		if count() == 0 then
			if moved <= 4 and from and Ui.over(f, at(i)) then onTap(inside(at(i))) end
			from = nil
		end
	end))
end

---------------------------------------------------------------- подземелье
local function buildPlan(w)
	local info = Ctl.Dungeon.info
	local api = Map.plan(w.body, { px = w.size, icon = 26, corner = 6, active = true })
	local hint = Ui.text(w.body, L("The plan grows as you explore", "План растёт, пока ты исследуешь"), { size = 14, color = "dim", font = "lore", a = "b", p = U(0.5, 0, 1, -8), z = 9 })
	hint.Active = false
	local arrow
	local function fresh()
		if not Ctl.Dungeon.info then return w:close() end
		api.draw()
		if not w.placed then api.fit() end
		w.placed = true
		local P = Ctl.Hero.pos()
		local list = {}
		if P then table.insert(list, { id = "me", x = P.X - info.ox, z = P.Z - info.oz, icon = "pointer", color = "fff0c8", n = 26, pr = 9 }) end
		for _, q in Map.mates() do table.insert(list, { id = "u" .. q.uid, x = q.x - info.ox, z = q.z - info.oz, dot = true, color = "6fe08a", n = 13, text = q.name, pr = 8 }) end
		api.sync(list)
		arrow = api.marks.me
		if arrow and Ctl.Hero.root then
			local l = Ctl.Hero.root.CFrame.LookVector
			arrow.f.Rotation = math.deg(math.atan2(l.X, -l.Z))
		end
	end
	control(w, api, function(kind, a, b)
		if kind == "to" then api.view(a, b, api.k) else api.view(api.x, api.z, math.clamp(api.k * a, 0.25, 4)) end
	end, function() end)
	fresh()
	w.trove:add(task.spawn(function()
		while w.frame.Parent do
			task.wait(0.15)
			if w.shown then Ctl.guard("карта подземелья", fresh) end
		end
	end))
end

---------------------------------------------------------------- мир
local function build(w, arg)
	if Ctl.Dungeon and Ctl.Dungeon.info then return buildPlan(w) end
	local small = w.compact
	local W, H = w.size.X, w.size.Y
	local sideW = if small then 276 else 340
	local mapW = if small then W else W - sideW - 12
	local api = Map.draw(w.body, { s = U(0, mapW, 1, 0), px = V2(mapW, H), corner = 6, active = true })
	Ui.frame(api.frame, { s = U(1, 0, 1, 0), corner = 6, stroke = { "goldDim", 1, 0.3 }, z = 30 })
	local low = math.max(mapW / (SX * 2), H / (SZ * 2)) -- мир закрывает всю рамку
	local free = if small then sideW else 0
	local picked -- выбранное место
	local side, dirty = nil, true
	local function view(x: number, z: number, k: number)
		k = math.clamp(k, low, low * 5)
		local hx, hz = mapW / 2 / k, H / 2 / k
		x = math.clamp(x, -SX + hx, SX - hx + (if picked then free / k else 0))
		z = math.clamp(z, -SZ + hz, SZ - hz)
		api.view(x, z, k)
		w.mem.view = { x, z, k }
		dirty = true
	end

	-- подписи регионов: видны издалека, тают вблизи
	local labels = {}
	for _, r in Data.list.regions do
		local m = SPOT[r.id]
		if r.id == "town" then continue end
		local f = Ui.frame(api.canvas, { s = U(0, 10, 0, 10), a = V2(0.5, 0.5), p = U((m[1] + SX) / (SX * 2), 0, (m[2] + SZ) / (SZ * 2), 0), z = 3 })
		local a = Ui.text(f, Loc.t(r.name), { size = if small then 15 else 24, font = "title", color = "fff4dc", edge = "06080e", edgeW = 2.2, a = V2(0.5, 1), p = U(0.5, 0, 0.5, 0) })
		local b = Ui.text(f, `{L("levels", "уровни")} {r.lvl[1]}–{r.lvl[2]}`, { size = if small then 12 else 14, font = "bold", color = Theme.shade(Theme.color(r.color), 0.3), edge = "06080e", edgeW = 1.8, a = V2(0.5, 0), p = U(0.5, 0, 0.5, 2) })
		table.insert(labels, { a, b })
	end

	-- правая сторона: мир или выбранное место
	local drawSide
	local function pick(p)
		picked = p
		dirty = true
		drawSide()
	end
	local function travel(p, b)
		Comp.enable(b, false)
		task.spawn(function()
			local ok = Ctl.ask("World.travel", p.id)
			if ok then w:close() elseif b.Parent then Comp.enable(b, true) end
		end)
	end
	local function head(box, t: string, sub: string, color)
		local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 2, o = 1 })
		Ui.text(f, t, { size = if small then 18 else 24, font = "title", color = color or "goldHi", wrap = true, o = 1 })
		if sub ~= "" then Ui.text(f, sub, { size = 13, color = "dim", wrap = true, o = 2 }) end
	end
	local function drawPlace(box, p)
		local ch = State.char
		local r = Data.regions[p.region]
		local found = ch.world.places[p.id] or ch.world.waypoints[p.id]
		local k = KIND[p.kind]
		local pin = Ctl.Guide and Ctl.Guide.pinned()
		local mine = pin and pin.x == p.x and pin.z == p.z
		if found then
			head(box, Loc.t(p.name), `{if k then L(k[1], k[2]) else ""} · {Loc.t(r.name)}`)
			local lv = Ui.frame(box, { s = U(1, 0, 0, 20), list = "x", gap = 8, o = 2 })
			Comp.tag(lv, `{L("level", "уровень")} {p.lvl}`, if p.lvl > ch.lvl + 4 then "bad" elseif p.lvl > ch.lvl + 1 then "warn" else "good", { o = 1 })
			if p.wp then Comp.tag(lv, if ch.world.waypoints[p.id] then L("waypoint lit", "путевой камень") else L("waypoint sleeps", "камень спит"), if ch.world.waypoints[p.id] then "6fd0ff" else "faint", { o = 2 }) end
			if p.dungeon then
				local d = Data.dungeons[p.dungeon]
				local c = Comp.card(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 4, pad = 10, o = 3 })
				local t = Ui.frame(c, { s = U(1, 0, 0, 24), list = "x", gap = 8, o = 1 })
				Comp.icon(t, d.icon or "poi_dungeon", { size = 22, color = d.color or "d8a0ff", o = 1 })
				Ui.text(t, Loc.t(d.name), { size = 15, font = "head", color = d.color or "d8a0ff", o = 2 })
				if d.desc then Ui.text(c, Loc.t(d.desc), { size = 13, color = "dim", wrap = true, o = 2 }) end
			end
			if p.boss and Data.monsters[p.boss] then
				local m = Data.monsters[p.boss]
				local c = Comp.card(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 4, pad = 10, o = 4 })
				Ui.text(c, Loc.t(m.name), { size = 15, font = "head", color = "ff8a78", wrap = true, o = 1 })
				Ui.text(c, L("A world boss wakes here from time to time. Bring friends: everyone gets loot.", "Время от времени здесь просыпается мировой босс. Зови друзей: добыча достанется каждому."), { size = 13, color = "dim", wrap = true, o = 2 })
			end
			if p.mobs then
				Comp.head(box, L("Who lives here", "Кто здесь водится"), { x = "l", size = 13, o = 5 })
				local t = {}
				for _, q in p.mobs do if Data.monsters[q[1]] then table.insert(t, Loc.t(Data.monsters[q[1]].name)) end end
				Ui.text(box, table.concat(t, ", "), { size = 14, wrap = true, o = 6 })
			end
			local secret = p.secret and Data.secrets and Data.secrets[p.secret]
			if p.secret and secret ~= nil then
				local got = ch.world.secrets[p.secret]
				Ui.text(box, if got then L("The secret of this place is yours.", "Тайна этого места раскрыта.") else L("They say something is hidden here. Look around.", "Говорят, здесь что-то спрятано. Осмотрись."), { size = 13, font = "lore", color = if got then "good" else "goldHi", wrap = true, o = 7 })
			end
			for i, n in Data.list.npcs do
				if n.at == p.id and p.id ~= "hearth" then Ui.text(box, `{Loc.t(n.name)} · {Loc.t(n.title)}`, { size = 14, color = "8ab8ff", wrap = true, o = 7 + i }) end
			end
		else
			head(box, L("Unknown place", "Неизвестное место"), Loc.t(r.name), "c8b890")
			Ui.text(box, L("Nobody has told you what is there. Go and see: a new place gives experience, and sometimes more.", "Никто не рассказал тебе, что там. Сходи и посмотри: новое место даёт опыт, а иногда и больше."), { size = 14, color = "text", wrap = true, o = 2 })
			Comp.tag(box, `{L("about level", "примерно уровень")} {p.lvl}`, if p.lvl > ch.lvl + 4 then "bad" elseif p.lvl > ch.lvl + 1 then "warn" else "good", { o = 3 })
		end
		local foot = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 7, o = 40 })
		if ch.world.waypoints[p.id] then
			local can = Map.canTravel()
			local b
			b = Comp.button(foot, L("Travel here", "Перенестись"), { s = U(1, 0, 0, if small then 38 else 44), kind = "gold", icon = "poi_waypoint", size = 16, o = 1, off = not can }, function() travel(p, b) end)
			if not can then Ui.text(foot, L("Stand by any lit waypoint or go back to Lasthearth with a town scroll.", "Встань у любого зажжённого путевого камня или вернись в Последний Очаг свитком."), { size = 13, color = "warn", wrap = true, o = 2 }) end
		end
		Comp.button(foot, if mine then L("Remove the mark", "Убрать метку") else L("Lead me there", "Вести меня туда"), { s = U(1, 0, 0, if small then 34 else 38), icon = "pin", size = 14, o = 3 }, function()
			if mine then Ctl.Guide.pin() else Ctl.Guide.pin(p.x, p.z, if found then Loc.t(p.name) else L("Unknown place", "Неизвестное место")) end
			pick(p)
		end)
		Comp.button(foot, L("Back to the world", "Ко всему миру"), { s = U(1, 0, 0, if small then 30 else 32), kind = "ghost", icon = "chev_left", size = 13, o = 4 }, function() pick(nil) end)
	end
	local function drawWorld(box)
		local ch = State.char
		if arg and arg.travel then
			head(box, L("Where to?", "Куда отправимся?"), L("Choose a lit waypoint", "Выбери зажжённый путевой камень"))
		else head(box, L("The broken world", "Разбитый мир"), L("Every question mark is worth the walk", "Каждый знак вопроса стоит дороги")) end
		for i, r in Data.list.regions do
			local n, all = 0, 0
			for _, p in Data.list.places do
				if p.region == r.id then
					all += 1
					if ch.world.places[p.id] or ch.world.waypoints[p.id] then n += 1 end
				end
			end
			local low1 = r.lvl[1]
			local c = Ui.press(box, { s = U(1, 0, 0, if small then 42 else 50), o = 10 + i, sound = "tab" }, function()
				picked = nil
				view(MID[r.id][1], MID[r.id][2], low * 2.4)
			end)
			local bg = Comp.card(c, { name = "Bg", s = U(1, 0, 1, 0) })
			Ui.frame(c, { s = U(0, 4, 1, -14), a = V2(0, 0.5), p = U(0, 7, 0.5, 0), bg = r.color, corner = 2, z = 2 })
			Ui.text(c, Loc.t(r.name), { size = 15, font = "bold", color = if low1 > ch.lvl + 3 then "dim" else "text", p = U(0, 20, 0, if small then 4 else 7), s = U(1, -92, 0, 18), trunc = true, z = 2 })
			Ui.text(c, if r.id == "town" then L("safe", "здесь безопасно") else `{L("levels", "уровни")} {r.lvl[1]}–{r.lvl[2]}`, { size = 12, color = if low1 > ch.lvl + 3 then "bad" else "dim", p = U(0, 20, 0, if small then 22 else 27), z = 2 })
			Ui.text(c, `{n}/{all}`, { size = 16, font = "black", color = if n >= all then "good" else "goldHi", a = "r", p = U(1, -12, 0.5, 0), z = 2 })
			Comp.lively(c, bg)
		end
		local k = 0
		for key, ev in Ctl.World and Ctl.World.events or {} do
			local p = ev.place and Data.places[ev.place]
			local x, z = ev.x or p and p.x, ev.z or p and p.z
			if not x then continue end
			k += 1
			if k == 1 then Comp.head(box, L("Happening now", "Сейчас в мире"), { x = "l", size = 13, o = 30 }) end
			local boss = ev.k == "boss"
			Comp.button(box, if boss then Loc.t(Data.monsters[ev.mob].name) else L("Rift of the Abyss", "Разлом Бездны"), { s = U(1, 0, 0, 34), icon = if boss then "event_boss" else "event_rift", icolor = if boss then "ff6b5a" else "c080ff", size = 13, x = "l", o = 30 + k }, function()
				view(x, z, low * 3.2)
				Ctl.Guide.pin(x, z, if boss then Loc.t(Data.monsters[ev.mob].name) else L("Rift of the Abyss", "Разлом Бездны"))
			end)
		end
	end
	function drawSide()
		if side then side:Destroy() end
		side = nil
		if small and not picked and not w.mem.list then
			-- телефон: список по кнопке, карта во весь экран
			side = Comp.button(w.body, L("Regions", "Земли"), { icon = "menu", a = "tr", p = U(1, -6, 0, 6), h = 34, z = 40 }, function()
				w.mem.list = true
				drawSide()
			end)
			return
		end
		side = Comp.panel(w.body, { s = U(0, sideW, 1, if small then -8 else 0), a = "tr", p = U(1, if small then -4 else 0, 0, if small then 4 else 0), z = 40, gems = false, shadow = small, active = true })
		local sc = Comp.scroll(side, { s = U(1, -8, 1, -8), a = "c", gap = if small then 7 else 9, pad = if small then 8 else 12, z = 3 })
		if picked then drawPlace(sc, picked) else
			drawWorld(sc)
			if small then Comp.button(sc, L("Hide the list", "Спрятать список"), { s = U(1, 0, 0, 30), kind = "ghost", size = 13, o = 60 }, function()
				w.mem.list = nil
				drawSide()
			end) end
		end
	end

	control(w, api, function(kind, a, b)
		if kind == "to" then return view(a, b, api.k) end
		-- приближаем к точке под курсором
		local x, z = api.world(b.X, b.Y)
		local k = math.clamp(api.k * a, low, low * 5)
		view(x - (b.X - mapW / 2) / k, z - (b.Y - H / 2) / k, k)
	end, function(p)
		local best, bd = nil, (if Ui.touch then 30 else 20) ^ 2
		for _, q in Map.gather({}) do
			if not q.place then continue end
			local at = api.at(q.x, q.z)
			local d = (at.X - p.X) ^ 2 + (at.Y - p.Y) ^ 2
			if d < bd then best, bd = q.place, d end
		end
		if best then
			if Ctl.Audio then Ctl.Audio.ui("tab") end
			pick(best)
		elseif picked then pick(nil) end
	end)

	local function marks()
		local near = api.k > low * 1.9
		local list = Map.gather({ folk = true, n = if small then 20 else 25 })
		for _, q in list do
			local p = q.place
			if p then
				if near and q.found then q.text, q.ts = Loc.t(p.name), if small then 11 else 13 end
				if not q.found then q.n = if small then 15 else 18 end
				if arg and arg.travel and not (p.wp and State.char.world.waypoints[p.id]) then q.color, q.back = "6a7082", nil end
				if p == picked then
					q.back, q.n, q.pr = "fff0c8", q.n * 1.35, 7
					if not q.found then q.icon = "question" end
				end
			end
		end
		local x, z, text, q = Ctl.Guide.target()
		if x then table.insert(list, { id = "goal", x = x, z = z, icon = q and q.icon or "pin", color = q and q.color or "goldHi", n = 27, pr = 8, text = if near then text else nil }) end
		for _, m in Map.mates() do table.insert(list, { id = "u" .. m.uid, x = m.x, z = m.z, dot = true, color = "6fe08a", n = 12, text = m.name, pr = 8 }) end
		local P = Ctl.Hero.pos()
		if P then table.insert(list, { id = "me", x = P.X, z = P.Z, icon = "pointer", color = "fff0c8", back = "e8bf78", n = 30, pr = 9 }) end
		api.sync(list)
		local me = api.marks.me
		if me and Ctl.Hero.root then
			local l = Ctl.Hero.root.CFrame.LookVector
			me.f.Rotation = math.deg(math.atan2(l.X, -l.Z))
		end
		for _, l in labels do
			local a = math.clamp((api.k / low - 2.6) / 1.2, 0, 1)
			for _, t in l do
				t.TextTransparency = a
				local st = t:FindFirstChildOfClass("UIStroke")
				if st then st.Transparency = 0.2 + a * 0.8 end
			end
		end
	end
	function w.go(q)
		arg = q
		local P = Ctl.Hero.pos()
		picked = nil
		if q and q.place and Data.places[q.place] then
			picked = Data.places[q.place]
			view(picked.x, picked.z, low * 3)
		elseif q and q.x then view(q.x, q.z, low * 3)
		elseif q and q.travel then view(0, 0, low)
		elseif w.mem.view then view(w.mem.view[1], w.mem.view[2], w.mem.view[3])
		elseif P then view(P.X, P.Z, low * 1.6) end
		drawSide()
		marks()
	end
	w:on("char/world", function() if side then drawSide() end end)
	-- кнопки приближения: пальцем и мышью без колеса
	local zoom = Ui.frame(w.body, { s = U(0, 38, 0, 80), a = "bl", p = U(0, 10, 1, -10), list = "y", gap = 4, z = 35 })
	Comp.iconButton(zoom, "plus", { n = 38, o = 1 }, function() view(api.x, api.z, api.k * 1.45) end)
	Comp.iconButton(zoom, "minus", { n = 38, o = 2 }, function() view(api.x, api.z, api.k / 1.45) end)
	w.trove:add(task.spawn(function()
		local t = 0
		while w.frame.Parent do
			task.wait()
			t += 1
			if w.shown and (dirty or t % 12 == 0) then
				dirty = false
				Ctl.guard("карта", marks)
			end
		end
	end))
end
return {
	id = "map", icon = "map", full = true,
	title = function()
		local i = Ctl.Dungeon and Ctl.Dungeon.info
		return if i then Data.dungeons[i.id].name else { en = "Map", ru = "Карта" }
	end,
	build = build,
	open = function(w, arg) if w.go then w.go(arg) end end,
}
