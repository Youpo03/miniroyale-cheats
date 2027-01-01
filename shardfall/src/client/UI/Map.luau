--!nonstrict
--[[ Карта мира: общая отрисовка для миникарты и большого окна.
Map.draw(parent, {s, p, a, corner, dim}) → api{frame, canvas, k, x, z, view(x, z, k), at(x, z) → точка в рамке, world(px, py) → x, z, sync(список значков), free()}
  значок: {id, x, z, icon, color, n = размер, text = подпись, tc = её цвет, back = подложка, tip, click, edge = прижать к краю, pr = слой, dot = точка без значка}
Map.plan(parent, {…}) → то же для плана подземелья: комнаты, где были, и соседние двери; draw() перерисовать
Map.gather({places, folk, foes, far = радиус, x, z}) → список значков открытого мира · Map.wp(id) → x, z путевого камня
Map.mini(рамка, телефон) — миникарта, зовёт Hud при сборке · Map.mark(x, z, подпись) — поставить свою метку · Map.party — где товарищи ]]
local AssetService = game:GetService("AssetService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data, Loc = Ctl.Shared, Ctl.Data, Ctl.Loc
local Config = require(S.Config)
local Quests = require(S.Game.Quests)
local Layout = require(S.Game.Layout)
local Gen = require(S.Game.DungeonGen)
local U, V2 = Ui.U, Ui.V2
local min, max, clamp, abs = math.min, math.max, math.clamp, math.abs
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local SX, SZ = Data.world.size.x, Data.world.size.z

local Map: any = { party = {}, portal = nil, ready = false }

---------------------------------------------------------------- картинка мира
local content, failed, wanted, loading = nil, false, {}, false
local Image
local function rough(parent)
	-- картинок нет вовсе: цветные полосы вместо рисунка
	Image = Image or require(script.Parent.MapData.Image)
	local cols, rows = Image.cols, Image.rows
	local part = 16
	for y = 0, rows - 1 do
		for from = 0, cols - 2, part do
			local keys = {}
			for i = 0, part do
				local at = (y * cols + min(from + i, cols - 1)) * 6 + 1
				table.insert(keys, ColorSequenceKeypoint.new(i / part, Color3.fromHex(string.sub(Image.grid, at, at + 5))))
			end
			local f = Ui.frame(parent, { name = "Row", s = U(part / (cols - 1), 1, 1 / rows, 1), p = U(from / (cols - 1), 0, y / rows, 0), bg = "ffffff" })
			Ui.add(f, "UIGradient", { Color = ColorSequence.new(keys) })
		end
	end
end
local function paint(img)
	if Config.MAP_IMAGE ~= "" then
		img.Image = Config.MAP_IMAGE
		Map.ready = true
		return
	end
	if content and pcall(function() img.ImageContent = content end) then return end
	if failed then return rough(img) end
	wanted[img] = true
	if loading then return end
	loading = true
	task.spawn(function()
		local ok, err = pcall(function()
			Image = Image or require(script.Parent.MapData.Image)
			local Jpeg = require(script.Parent.MapData.Jpeg)
			local picture = AssetService:CreateEditableImage({ Size = V2(Image.w, Image.h) })
			assert(picture, "нет памяти под карту")
			local t0 = os.clock()
			local function pause()
				if os.clock() - t0 > 0.004 then
					task.wait()
					t0 = os.clock()
				end
			end
			local data = Jpeg.unpack(Image.data, Image.bytes, pause)
			Jpeg.decode(data, pause, function(y: number, rows: number, buf)
				if rows * Image.w * 4 < buffer.len(buf) then
					local cut = buffer.create(rows * Image.w * 4)
					buffer.copy(cut, 0, buf, 0, rows * Image.w * 4)
					buf = cut
				end
				picture:WritePixelsBuffer(V2(0, y), V2(Image.w, rows), buf)
			end)
			content = Content.fromObject(picture)
		end)
		if not ok then
			failed = true
			warn("Карта мира: " .. tostring(err))
		end
		Map.ready = true
		for i in wanted do
			if i.Parent and not (content and pcall(function() i.ImageContent = content end)) then rough(i) end
		end
		wanted = {}
	end)
end

---------------------------------------------------------------- значки
local function layer(api, frame, canvas, toScale)
	-- значки живут на холсте в долях его размера: при движении карты их двигать не надо
	local marks = {}
	local function shape(m, q)
		if m.key == `{q.icon}{q.color}{q.n}{q.text}{q.back}{q.dot}{q.tc}` then return end
		m.key = `{q.icon}{q.color}{q.n}{q.text}{q.back}{q.dot}{q.tc}`
		Ui.clear(m.f)
		local n = q.n or 20
		m.f.Size = U(0, n, 0, n)
		if q.dot then
			Ui.frame(m.f, { s = U(1, 0, 1, 0), bg = q.color, corner = n, stroke = { "0a0c12", 1, 0.2 } })
		else
			if q.back then Ui.frame(m.f, { s = U(1, 0, 1, 0), bg = "0d1018", tr = 0.18, corner = n, stroke = { q.back, 1.5, 0.15 } }) end
			Comp.icon(m.f, q.icon, { size = math.floor(if q.back then n * 0.66 else n), color = q.color, a = "c", z = 2 })
		end
		if q.text then Ui.text(m.f, q.text, { size = q.ts or 12, exact = true, font = q.font or "bold", color = q.tc or "text", edge = "06080e", edgeW = 1.6, x = "c", a = V2(0.5, 0), p = U(0.5, 0, 1, 1), z = 3 }) end
	end
	function api.sync(list)
		local live = {}
		for i, q in list do
			local m = marks[q.id]
			if not m then
				local f = Ui.press(canvas, { name = "Mark", s = U(0, 20, 0, 20), a = V2(0.5, 0.5), sound = false }, function() if m.q.click then m.q.click(m.q) end end)
				m = { f = f, q = q }
				marks[q.id] = m
				if q.tip and Ctl.Tip then Ctl.Tip.text(f, function() return m.q.tip end) end
			end
			m.q = q
			shape(m, q)
			m.f.ZIndex = 4 + (q.pr or 1)
			m.f.Active = q.click ~= nil
			m.f.Interactable = q.click ~= nil or q.tip ~= nil
			local sx, sy = toScale(q.x, q.z)
			if q.edge then
				-- прижатая к краю метка: считаем в пикселях рамки
				local c, s = canvas.Size, api.size()
				local px, py = sx * c.X.Offset + canvas.Position.X.Offset + s.X / 2, sy * c.Y.Offset + canvas.Position.Y.Offset + s.Y / 2
				local pad = (q.n or 20) / 2 + 2
				local cx, cy = clamp(px, pad, s.X - pad), clamp(py, pad, s.Y - pad)
				sx, sy = (cx - canvas.Position.X.Offset - s.X / 2) / c.X.Offset, (cy - canvas.Position.Y.Offset - s.Y / 2) / c.Y.Offset
			end
			m.f.Position = U(sx, 0, sy, 0)
			live[q.id] = true
		end
		for id, m in marks do
			if not live[id] then
				m.f:Destroy()
				marks[id] = nil
			end
		end
	end
	api.marks = marks
end
local function base(parent, o)
	local f = Ui.frame(parent, { name = "View", s = o.s or U(1, 0, 1, 0), p = o.p, a = o.a, z = o.z, clip = true, bg = "0a0d15", corner = o.corner, active = o.active })
	local canvas = Ui.frame(f, { name = "Canvas", s = U(0, 10, 0, 10), p = U(0.5, 0, 0.5, 0) })
	local api: any = { frame = f, canvas = canvas, k = 1, x = 0, z = 0 }
	function api.size(): Vector2
		-- место в единицах интерфейса: настоящий размер известен только после раскладки
		local s = f.AbsoluteSize / Ui.scale
		return if s.X > 1 then s else o.px or V2(190, 190)
	end
	return f, canvas, api
end
function Map.draw(parent, o)
	local f, canvas, api = base(parent, o)
	local img = Instance.new("ImageLabel")
	img.Name, img.BackgroundTransparency, img.Size, img.BorderSizePixel = "World", 1, U(1, 0, 1, 0), 0
	if o.dim then img.ImageColor3 = Theme.color(o.dim) end
	img.Parent = canvas
	paint(img)
	local function scale(x: number, z: number): (number, number) return (x + SX) / (SX * 2), (z + SZ) / (SZ * 2) end
	function api.view(x: number, z: number, k: number)
		api.x, api.z, api.k = x, z, k
		canvas.Size = U(0, SX * 2 * k, 0, SZ * 2 * k)
		canvas.Position = U(0.5, -(x + SX) * k, 0.5, -(z + SZ) * k)
	end
	function api.at(x: number, z: number): Vector2 return api.size() / 2 + V2((x - api.x) * api.k, (z - api.z) * api.k) end
	function api.world(px: number, py: number): (number, number)
		local s = api.size()
		return api.x + (px - s.X / 2) / api.k, api.z + (py - s.Y / 2) / api.k
	end
	layer(api, f, canvas, scale)
	return api
end

---------------------------------------------------------------- план подземелья
local ROOM = {
	boss = { "poi_boss", "ff6b5a" }, treasure = { "locked-chest", "goldHi" }, shrine = { "poi_shrine", "8ad0ff" }, elite = { "skull_elite", "ff9a6a" }, cursed = { "skull", "c070ff" }, vault = { "key", "goldHi" },
	rest = { "campfire", "ffb870" }, secret = { "secret", "goldHi" }, puzzle = { "runes", "b48cff" }, start = { "flag", "9ff0c8" },
}
function Map.plan(parent, o)
	local f, canvas, api = base(parent, o)
	local plan, x0, z0, w, h
	local rooms = {}
	local function scale(x: number, z: number): (number, number) return (x - x0) / w, (z - z0) / h end
	function api.view(x: number, z: number, k: number)
		api.x, api.z, api.k = x, z, k
		if not plan then return end
		canvas.Size = U(0, w * k, 0, h * k)
		canvas.Position = U(0.5, -(x - x0) * k, 0.5, -(z - z0) * k)
	end
	--- Целиком в рамку.
	function api.fit()
		if not plan then return end
		local s = api.size()
		api.view(x0 + w / 2, z0 + h / 2, min((s.X - 30) / w, (s.Y - 30) / h, 2.6))
	end
	layer(api, f, canvas, scale)
	local last = ""
	function api.draw()
		local D = Ctl.Dungeon
		if not D or not D.plan then return end
		if D.plan ~= plan then
			plan = D.plan
			x0, z0 = plan.min.x, plan.min.z
			w, h = plan.max.x - x0, plan.max.z - z0
			Ui.clear(canvas)
			table.clear(api.marks)
			rooms, last = {}, ""
			api.view(api.x, api.z, api.k)
		end
		-- видно: где были, и двери соседних комнат
		local near = {}
		for id in D.seen do for _, hall in plan.halls do if hall.from == id then near[hall.to] = true elseif hall.to == id then near[hall.from] = true end end end
		local key = ""
		for _, r in plan.rooms do key ..= (if D.seen[r.id] then (if D.clear[r.id] then "c" else "s") elseif near[r.id] then "n" else "-") end
		for id in D.halls do key ..= tostring(id) .. "," end
		key ..= tostring(D.room and D.room.id)
		if key == last then return end
		last = key
		for _, q in rooms do q:Destroy() end
		rooms = {}
		local C = Gen.CELL
		for id, hall in plan.halls do
			local from, to = D.seen[hall.from], D.seen[hall.to]
			if not D.halls[id] and not from and not to then continue end
			local a, b, c, d = 1e9, 1e9, -1e9, -1e9
			for _, q in hall.cells do a, b, c, d = min(a, q[1]), min(b, q[2]), max(c, q[1] + 1), max(d, q[2] + 1) end
			local sx, sz = scale(a * C, b * C)
			table.insert(rooms, Ui.frame(canvas, { name = "Hall", s = U((c - a) * C / w, 0, (d - b) * C / h, 0), p = U(sx, 0, sz, 0), bg = "59617a", tr = if D.halls[id] then 0.15 else 0.6, z = 1 }))
		end
		for _, r in plan.rooms do
			local seen = D.seen[r.id]
			if not seen and not near[r.id] then continue end
			if not seen and r.kind == "secret" then continue end -- тайное остаётся тайным
			local here = D.room and D.room.id == r.id
			local clear = D.clear[r.id]
			local sx, sz = scale(r.x0 * C, r.z0 * C)
			local q = ROOM[r.kind] or (r.puzzle and ROOM.puzzle)
			local c = if here then "e8bf78" elseif clear then "6c7690" elseif seen then "8a5a52" else "2a3043"
			local b = Ui.frame(canvas, { name = "Room", s = U(r.w * C / w, 0, r.h * C / h, 0), p = U(sx, 0, sz, 0), bg = c, tr = if seen then 0.1 else 0.35, corner = if r.shape == "round" then 60 elseif r.shape == "cut" then 9 else 3, stroke = { if here then "fff0c8" else "0a0c12", 1.5, 0.1 }, z = 2 })
			table.insert(rooms, b)
			if seen and q or r.kind == "boss" then Comp.icon(b, q[1], { size = if Ui.compact then 15 else o.icon or 18, color = if here then "1a130a" elseif clear and r.kind ~= "start" then "b8c0d4" else q[2], a = "c", z = 3 })
			elseif not seen then Ui.text(b, "?", { size = 15, font = "black", color = "7f89a5", a = "c", z = 3 }) end
		end
	end
	return api
end

---------------------------------------------------------------- что показывать
function Map.wp(id: string): (number, number)
	local x, z = Layout.spot(id, "wp")
	local p = Data.places[id]
	return x or p.x, z or p.z
end
--- Открыт ли перенос отсюда: в городе — всегда, в мире — рядом с открытым путевым камнем.
function Map.canTravel(): boolean
	local P = Ctl.Hero and Ctl.Hero.pos and Ctl.Hero.pos()
	local ch = Ctl.State.char
	if not P or not ch or Ctl.Dungeon and Ctl.Dungeon.info then return false end
	if Ctl.player:GetAttribute("Region") == "town" then return true end
	for id in ch.world.waypoints do
		if Data.places[id] then
			local x, z = Map.wp(id)
			if (P.X - x) ^ 2 + (P.Z - z) ^ 2 < 25 ^ 2 then return true end
		end
	end
	return false
end
local EVENT = { boss = { "event_boss", "ff6b5a" }, rift = { "event_rift", "c080ff" } }
local folk, folkT = {}, 0
function Map.gather(o)
	local list = {}
	local ch = Ctl.State.char
	if not ch then return list end
	local far2 = o.far and o.far * o.far
	local function near(x: number, z: number): boolean return not far2 or (x - o.x) ^ 2 + (z - o.z) ^ 2 < far2 end
	if o.places ~= false then
		for _, p in Data.list.places do
			if not near(p.x, p.z) then continue end
			local found = ch.world.places[p.id] or ch.world.waypoints[p.id]
			local wp = p.wp and ch.world.waypoints[p.id]
			local q: any = { id = "p:" .. p.id, x = p.x, z = p.z, place = p, found = found, pr = if found then 2 else 1 }
			if not found then q.icon, q.color, q.n = "question", "c8b890", o.n and o.n * 0.72 or 13
			else
				q.icon = if p.dungeon then "poi_dungeon" elseif p.boss then "poi_boss" else "poi_" .. p.kind
				q.color = if p.dungeon then "d8a0ff" elseif p.boss then "ff8a78" else "f0e0b8"
				q.back = if wp then "6fd0ff" elseif p.dungeon then "a060e0" else "8a7448"
				q.n = o.n or 20
			end
			table.insert(list, q)
		end
	end
	if o.folk then
		-- у кого есть задание: пересчёт раз в секунду
		if os.clock() - folkT > 1 then
			folkT = os.clock()
			folk = {}
			for _, n in Data.list.npcs do
				local m, story = Quests.marker(ch, n.id)
				if m == "turn" or m == "take" then
					local x, z = Quests.npcPos(n.id)
					table.insert(folk, { id = "n:" .. n.id, x = x, z = z, icon = if m == "turn" then "quest_ready" else "quest_new", color = if story then "ffd35a" else "8ab8ff", pr = 4, npc = n.id })
				end
			end
		end
		for _, q in folk do
			if near(q.x, q.z) then
				q.n = if o.n then o.n * 0.9 else 18
				table.insert(list, q)
			end
		end
	end
	for key, ev in Ctl.World and Ctl.World.events or {} do
		local q = EVENT[ev.k]
		if not q then continue end
		local p = ev.place and Data.places[ev.place]
		local x, z = ev.x or p and p.x, ev.z or p and p.z
		if x and near(x, z) then table.insert(list, { id = "e:" .. key, x = x, z = z, icon = q[1], color = q[2], back = q[2], n = (o.n or 20) * 1.15, pr = 5, event = ev }) end
	end
	if Map.portal and near(Map.portal.x, Map.portal.z) then table.insert(list, { id = "portal", x = Map.portal.x, z = Map.portal.z, icon = "poi_portal", color = "8ad0ff", n = o.n or 20, pr = 4 }) end
	return list
end
--- Товарищи по отряду там же, где мы: {x, z, имя, uid}.
function Map.mates()
	local out, mine = {}, nil
	for _, q in Map.party do if q[1] == Ctl.uid then mine = q[4] end end
	if mine == nil then return out end
	local names = {}
	for _, m in Ctl.State.party and Ctl.State.party.members or {} do names[m[1]] = m[3] or m[2] end
	for _, q in Map.party do if q[1] ~= Ctl.uid and q[4] == mine then table.insert(out, { uid = q[1], x = q[2], z = q[3], name = names[q[1]] or "" }) end end
	return out
end

---------------------------------------------------------------- миникарта
local mini
function Map.mini(frame, compact: boolean)
	Ui.clear(frame)
	local n = if compact then 96 else 190
	local hold = Ui.press(frame, { s = U(1, 0, 1, 0), sound = false }, function() Ctl.Win.open("map") end)
	Ui.shadow(hold, 14, 0.45)
	local px = V2(n, n)
	local world = Map.draw(hold, { px = px, corner = 8 })
	local plan = Map.plan(hold, { px = px, corner = 8, icon = 15 })
	plan.frame.Visible = false
	-- золотой обод, стороны света и стрелка героя поверх обеих карт
	local rim = Ui.frame(hold, { s = U(1, 0, 1, 0), corner = 8, z = 20 })
	local st = Ui.stroke(rim, "ffffff", if compact then 1.5 else 2)
	Ui.grad(st, { "f0cf8e", "6c5030", "a98246" }, 60)
	local arrow = Comp.icon(hold, "pointer", { size = if compact then 15 else 21, color = "fff0c8", a = "c", z = 22 })
	if not compact then Ui.text(hold, L("N", "С"), { size = 11, font = "black", color = "goldHi", edge = "06080e", a = "t", p = U(0.5, 0, 0, 3), z = 21 }) end
	mini = { frame = frame, world = world, plan = plan, arrow = arrow, compact = compact, k = if compact then 0.42 else 0.62, n = n }
	world.view(0, 120, mini.k)
	Map.slow()
	Map.step()
end
local function origin()
	local i = Ctl.Dungeon and Ctl.Dungeon.info
	return i, i and i.ox or 0, i and i.oz or 0
end
function Map.step()
	local m = mini
	if not m or not m.frame.Parent or not Ctl.Hud.shown then return end
	local P = Ctl.Hero and Ctl.Hero.pos and Ctl.Hero.pos()
	if not P then return end
	local inside, ox, oz = origin()
	local v = if inside then m.plan else m.world
	local x, z = P.X - ox, P.Z - oz
	if abs(v.x - x) + abs(v.z - z) > 0.2 then v.view(x, z, v.k) end
	local root = Ctl.Hero.root
	if root and root.Parent then
		local l = root.CFrame.LookVector
		local a = math.deg(math.atan2(l.X, -l.Z))
		if abs(m.arrow.Rotation - a) > 1 then m.arrow.Rotation = a end
	end
end
function Map.slow()
	local m = mini
	if not m or not m.frame.Parent or not Ctl.Hud.shown or not Ctl.State.char then return end
	local P = Ctl.Hero and Ctl.Hero.pos and Ctl.Hero.pos()
	if not P then return end
	local inside, ox, oz = origin()
	m.world.frame.Visible, m.plan.frame.Visible = not inside, inside ~= nil
	local v = if inside then m.plan else m.world
	local list
	if inside then
		v.draw()
		if not Ctl.Dungeon.plan then return end
		if v.k ~= (if m.compact then 0.42 else 0.72) then v.view(P.X - ox, P.Z - oz, if m.compact then 0.42 else 0.72) end
		list = {}
	else list = Map.gather({ x = P.X, z = P.Z, far = m.n / m.k * 0.78, folk = true, n = if m.compact then 15 else 21 }) end
	-- враги — точками, чем важнее, тем крупнее
	if Ctl.Entities then
		local k = 0
		local r = m.n / v.k * 0.55
		for id, e in Ctl.Entities.list do
			if e.team == 2 and (e.hp or 1) > 0 and not e.hidden and abs(e.x - P.X) < r and abs(e.z - P.Z) < r then
				if inside and not e.boss and not (Ctl.Dungeon.room or e.state) then continue end
				k += 1
				table.insert(list, { id = "m" .. id, x = e.x - ox, z = e.z - oz, dot = true, color = if e.boss then "ff4a3a" elseif e.elite then "ff9a3a" else "e05a50", n = if e.boss then 11 elseif e.elite then 8 else 5, pr = 3 })
				if k >= 40 then break end
			end
		end
	end
	for _, q in Map.mates() do table.insert(list, { id = "u" .. q.uid, x = q.x - ox, z = q.z - oz, dot = true, color = "6fe08a", n = if m.compact then 7 else 9, edge = true, pr = 6 }) end
	if not inside and Ctl.Guide then
		local x, z, _, q = Ctl.Guide.target()
		if x then table.insert(list, { id = "goal", x = x, z = z, icon = q and q.icon or "pin", color = q and q.color or "goldHi", n = if m.compact then 16 else 22, edge = true, pr = 8 }) end
	end
	v.sync(list)
end
function Map.mark(x: number, z: number, text: string?) if Ctl.Guide and Ctl.Guide.pin then Ctl.Guide.pin(x, z, text) end end
function Map.init()
	Ctl.Net.on("PartyPos", function(list) Map.party = list end)
	Ctl.Net.on("Portal", function(d) Map.portal = d end)
	Ctl.State.playing:Connect(function(ch) if not ch then Map.party, Map.portal = {}, nil end end)
	Ctl.State.on("party", function() if not Ctl.State.party then Map.party = {} end end)
end
return Map
