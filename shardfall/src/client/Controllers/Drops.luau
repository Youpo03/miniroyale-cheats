--!nonstrict
--[[ Добыча на земле: вылетает дугой из побеждённого, ложится, медленно вращается; редкое светится столбом и подписано издалека.
Drops.list[id] → d{id, item, r, x, y, z, look | stack, n, name, color} · подбор сам: стопки всегда, вещи — по настройкам autoLoot и lootMin,
если есть место; остальное — щелчком по подписи или кнопкой взаимодействия рядом. Решает сервер: событие got уносит находку к герою. ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data, Loc = Ctl.Data, Ctl.Loc
local Kit, Icon3d = require(S.Models.Kit), require(S.Models.Icon3d)
local Items, Text = require(S.Game.Items), require(S.Game.Text)
local Ui, Theme = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Theme)
local CF, V3, angles, U = CFrame.new, Vector3.new, CFrame.Angles, UDim2.new
local sin, cos, min, max, pi, random, clamp, floor = math.sin, math.cos, math.min, math.max, math.pi, math.random, math.clamp, math.floor
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Drops = { list = {} }
local list = Drops.list
local FLY, AUTO, HAND, MODELS, FAR = 0.52, 7, 22, 34, 95 -- сек полёта; студы: подбор сам, рукой; моделей сразу; дальше — без движения
local folder, base, screen -- папка, опора точек (в начале координат), слой подписей
local queue, away, coins, spare = {}, {}, {}, {} -- на сборку; летят в героя; монеты; запас монет
local known = {} -- предметы, о которых уже сказано
local hero = Vector3.zero
local alive, clock, sendT, frame, models = false, 0, 0, 0, 0
local MAT_R = { orb_spark = 2, orb_shift = 2, orb_quality = 2, scrap = 1, orb_exalt = 5, orb_divine = 5, orb_crown = 5, orb_corrupt = 4 }

local function setting(k, v) return if Ctl.State then Ctl.State.setting(k, v) else v end
local function low(): boolean return setting("quality", "auto") == "low" end
local function sound(name: string, at, o) if Ctl.Audio and Ctl.Audio.play then Ctl.Audio.play(name, at, o) end end
local function point(at: Vector3)
	local a = Instance.new("Attachment")
	a.Position = at
	a.Parent = base
	return a
end

---------------------------------------------------------------- модель
--- Уменьшить модель до размера s и запомнить места деталей относительно её середины.
local function pack(m, s: number)
	local parts, offs = {}, {}
	local lo, hi = Vector3.one * 1e6, Vector3.one * -1e6
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			local c, h = p.CFrame, p.Size / 2
			local x, y, z = c.XVector * h.X, c.YVector * h.Y, c.ZVector * h.Z
			local e = V3(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
			lo, hi = lo:Min(c.Position - e), hi:Max(c.Position + e)
		end
	end
	local size = hi - lo
	local k = min(1.6, s / max(0.2, size.X, size.Y, size.Z))
	local mid = (lo + hi) / 2
	for i, p in parts do
		local c = p.CFrame
		offs[i] = CF((c.Position - mid) * k) * c.Rotation
		p.Size *= k
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	end
	return parts, offs, size * k
end
local function build(d)
	local m, tilt, s
	if d.item then
		m = Icon3d.item(d.look, d.r >= 5 and not low())
		local b = Data.bases[d.look.b]
		local long = b.cat == "weapon"
		s, tilt = if long then 3 else 1.9, if long then angles(0, 0, -0.62) else angles(-0.12, 0, 0)
	else m, s, tilt = Icon3d.stack(d.stack), 1.25, angles(-0.15, 0, 0) end
	local parts, offs, size = pack(m, s)
	d.parts, d.offs, d.cfs, d.tilt, d.model = parts, offs, table.create(#parts, CFrame.identity), tilt, m
	d.lift = 0.45 + (if d.item and s == 3 then 1.05 else size.Y / 2)
	m.Name = "Drop"
	models += 1
	if d.seed then
		d.seed:Destroy()
		d.seed = nil
	end
end
local function put(d, cf: CFrame)
	if d.parts then
		local c, o, t = d.cfs, d.offs, cf * d.tilt
		for i = 1, #o do c[i] = t * o[i] end
		Workspace:BulkMoveTo(d.parts, c, Enum.BulkMoveMode.FireCFrameChanged)
		if not d.model.Parent then d.model.Parent = folder end
	elseif d.seed then d.seed.CFrame = cf end
end

---------------------------------------------------------------- свет, подпись
local function glow(d)
	local r = d.r
	local c = d.color
	local at = V3(d.x, d.y, d.z)
	d.fx = {}
	if r >= 2 then
		-- столб света: широкий мягкий и узкий яркий
		local h = 3 + r * 2.6
		local a, b = point(at + V3(0, 0.05, 0)), point(at + V3(0, h, 0))
		table.insert(d.fx, a)
		table.insert(d.fx, b)
		for i = 1, if r >= 3 and not low() then 2 else 1 do
			local w = (if i == 1 then 0.5 + r * 0.16 else 0.12 + r * 0.03)
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = a, b, w, w * 0.6, true, 1
			beam.Color = ColorSequence.new(if i == 1 then c else c:Lerp(Color3.new(1, 1, 1), 0.55))
			beam.LightEmission, beam.LightInfluence, beam.CurveSize0, beam.CurveSize1 = 1, 0, 0, 0
			local t = if i == 1 then 0.72 - r * 0.03 else 0.35
			beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t), NumberSequenceKeypoint.new(0.35, t + 0.08), NumberSequenceKeypoint.new(1, 1) })
			beam.Parent = a
		end
		if r >= 4 then
			Kit.emitter(a, { tex = "spark", color = c:Lerp(Color3.new(1, 1, 1), 0.3), size = { { 0, 0 }, { 0.3, 0.34 }, { 1, 0 } }, tr = { 0, 0.5 }, life = { 0.8, 1.6 }, rate = (if low() then 3 else 5) + r * 1.5, speed = { 1, 3 }, spread = 60, acc = { 0, 2, 0 }, name = "Rise" })
			if not low() then Kit.light(a, c, 7 + r, 0.9 + r * 0.12) end
		end
	end
	-- пятно света на земле
	local spot = Kit.part(folder, V3(0.06, 1.5 + r * 0.35, 1.5 + r * 0.35), CF(d.x, d.y + 0.06, d.z) * angles(0, 0, pi / 2), c, Enum.Material.Neon, { shape = "Cylinder", tr = 0.86 - r * 0.035, shadow = false, name = "Spot" })
	table.insert(d.fx, spot)
end
local function pickUp(d)
	if not alive or not list[d.id] then return end
	local dx, dz = d.x - hero.X, d.z - hero.Z
	if dx * dx + dz * dz > HAND * HAND then
		if Ctl.Audio then Ctl.Audio.ui("error") end
		return
	end
	Ctl.Net.send("Pick", d.id)
end
local function label(d)
	local g = Instance.new("BillboardGui")
	g.Name, g.Adornee, g.Size, g.AlwaysOnTop, g.LightInfluence, g.Active, g.ResetOnSpawn = "Loot", d.at, U(0, 260, 0, 30), true, 0, true, false
	g.MaxDistance = 120
	local b = Ui.press(g, { s = U(0, 0, 0, 24), auto = "x", p = U(0.5, 0, 0.5, 0), a = "c", bg = "090b11", tr = 0.22, corner = 5, stroke = { d.color, 1, 0.45 }, pad = { 8, 0 }, sound = false }, function() pickUp(d) end)
	Ui.text(b, d.name, { s = U(0, 0, 1, 0), auto = "x", size = if d.r >= 4 then 15 else 14, font = "bold", color = Theme.shade(d.color, 0.12), x = "c", edge = "000000", edgeW = 1, edgeTr = 0.45 })
	local sc = Instance.new("UIScale")
	sc.Scale = max(0.84, min(1, Ui.scale))
	sc.Parent = b
	g.Parent = screen
	d.label = g
end

---------------------------------------------------------------- жизнь находки
local function describe(d, info)
	if d.item then
		local v = info[3] or nil
		local uq = v and Data.uniques[v]
		d.look = { b = info[1], r = info[2], n = info[5] or 0, u = if uq then v else nil, st = if v and not uq then v else nil }
		d.r = if v then 5 else info[2] :: number
		if info[2] > 5 then d.r = info[2] end
		d.color = Items.color(d.look)
		d.name = if v or info[2] >= 3 then Items.name(d.look) else Items.baseName(Data.bases[info[1]], Loc.lang)
		d.il = info[4]
	else
		d.stack, d.n = info[1], info[2]
		local name, color = Text.stack(d.stack)
		local gem, cut = Items.parseGem(d.stack)
		d.color = Color3.fromHex(color)
		d.r = MAT_R[d.stack] or (gem and clamp(1 + floor((cut or 1) / 2), 2, 5)) or (string.sub(d.stack, 1, 5) == "rune:" and 4) or 2
		d.name = if (d.n or 1) > 1 then name .. " ×" .. d.n else name
	end
end
local function forget(d)
	list[d.id] = nil
	if d.label then d.label:Destroy() end
	if d.at then d.at:Destroy() end
	for _, i in d.fx or {} do i:Destroy() end
	d.label, d.at, d.fx = nil, nil, nil
end
local function vanish(d)
	if d.model then
		d.model:Destroy()
		d.model = nil
		models -= 1
	end
	if d.seed then d.seed:Destroy() end
	d.parts, d.seed, d.gone = nil, nil, true
end
local function drop(id, info, x, y, z, fx, fz, item)
	if list[id] then return end
	local W = Ctl.World
	local g = W and W.ground and W.ground(x, z, y + 3)
	if g and math.abs(g - y) < 3 then y = g end
	local d: any = { id = id, item = item == true, x = x, y = y, z = z, fx0 = fx or x, fz0 = fz or z, t = 0, spin = random() * 6.28, rate = 1.1 + random() * 0.5, row = 0, tryT = 0 }
	describe(d, info)
	for _, o in list do if (o.x - x) ^ 2 + (o.z - z) ^ 2 < 9 then d.row = (o.row + 1) % 5 end end
	if d.item and Ctl.State and Ctl.State.char then for _, it in Ctl.State.char.inv do if it.id then known[it.id] = true end end end
	d.at = point(V3(fx or x, y + 2, fz or z))
	-- пока настоящая модель ждёт очереди — светлая искра
	d.seed = Kit.part(folder, V3(0.55, 0.55, 0.55), CF(fx or x, y + 2, fz or z), d.color, Enum.Material.Neon, { shape = "Ball", shadow = false, tr = 0.15, name = "Seed" })
	list[id] = d
	table.insert(queue, d)
end
local function sayItem(d, try: number)
	local St = Ctl.State
	for _, it in (St and St.char and St.char.inv) or {} do
		if it.id and not known[it.id] and it.b == d.look.b and it.r == d.look.r and it.il == d.il then
			known[it.id] = true
			if Ctl.Toast and Ctl.Toast.loot then Ctl.Toast.loot(it) end
			return
		end
	end
	if try < 5 then task.delay(0.15, sayItem, d, try + 1) end
end
local function got(id)
	local d = list[id]
	if not d then return end
	local dx, dz = d.x - hero.X, d.z - hero.Z
	local near = alive and dx * dx + dz * dz < 34 * 34
	d.py = d.y + (d.lift or 1)
	forget(d)
	if not near then
		vanish(d)
		return
	end
	d.t = 0
	table.insert(away, d)
	if d.item then sayItem(d, 1) elseif Ctl.Toast and Ctl.Toast.loot then Ctl.Toast.loot(d.stack, d.n) end
end

---------------------------------------------------------------- золото
local function coin()
	local p = table.remove(spare)
	if p then return p end
	return Kit.part(nil, V3(0.12, 0.62, 0.62), CFrame.identity, "ffd24a", Enum.Material.Neon, { shape = "Cylinder", shadow = false, name = "Coin" })
end
local function gold(n: number, x, z)
	if Ctl.Toast and Ctl.Toast.gold then Ctl.Toast.gold(n) end
	if not x or not alive or #coins > 60 then return end
	local W = Ctl.World
	local y = W and W.ground and W.ground(x, z, hero.Y) or hero.Y - 2.4
	if math.abs(y - hero.Y) > 30 then y = hero.Y - 2.4 end
	local many = clamp(floor(2.5 + math.log10(max(1, n)) * 1.7), 3, if low() then 4 else 9)
	for i = 1, many do
		local a, r = random() * 6.28, 1 + random() * 2.2
		local p = coin()
		p.Parent = folder
		table.insert(coins, { p = p, t = -i * 0.025, x = x, y = y + 1.2, z = z, tx = x + cos(a) * r, tz = z + sin(a) * r, g = y + 0.35, a = a, s = 6 + random() * 8, last = i == many })
	end
end

---------------------------------------------------------------- кадр
local function chest(): Vector3 return hero + V3(0, 0.3, 0) end
local function auto(d): boolean
	if not d.item then return true end
	if setting("autoLoot", true) ~= true then return false end
	if d.look.r < (setting("lootMin", 1) or 1) and not d.look.u and not d.look.st then return false end
	return not Ctl.State or not Ctl.State.char or Ctl.State.freeInv() ~= nil
end
function Drops.step(dt: number)
	clock += dt
	frame += 1
	-- сборка моделей: не дольше 2 мс в кадре
	if queue[1] then
		local t0 = os.clock()
		while queue[1] and os.clock() - t0 < 0.002 do
			local d = table.remove(queue, 1)
			if not d.gone and list[d.id] and models < MODELS then
				local ok, err = pcall(build, d)
				if not ok then warn(`[Drops.build] {d.look and d.look.b or d.stack}: {err}`) end
			end
		end
	end
	local names = Ctl.Input and Ctl.Input.isDown and Ctl.Input.isDown("names")
	for id, d in list do
		d.t += dt
		local dx, dz = d.x - hero.X, d.z - hero.Z
		local d2 = dx * dx + dz * dz
		if d.t < FLY then
			local u = d.t / FLY
			local x, z = d.fx0 + (d.x - d.fx0) * u, d.fz0 + (d.z - d.fz0) * u
			local h = d.lift or 0.8
			local y = d.y + 2 + (h - 2) * u + 4 * 3.4 * u * (1 - u)
			put(d, CF(x, y, z) * angles(d.t * 9, d.spin + d.t * 14, 0))
			d.at.Position = V3(x, y + 1.3, z)
		else
			if not d.land then
				d.land = d.t
				d.at.Position = V3(d.x, d.y + (d.lift or 0.8) + 1.5 + d.row * 0.95, d.z)
				glow(d)
				label(d)
				sound("drop_" .. clamp(d.r, 1, 6), V3(d.x, d.y + 1, d.z), { vol = 0.45 + d.r * 0.07 })
				if d.r >= 4 and Ctl.Vfx and Ctl.Vfx.burst then Ctl.Vfx.burst(V3(d.x, d.y + 0.8, d.z), { color = d.color, n = 6 + d.r * 2, size = 0.5, speed = 9, life = 0.5 }) end
			end
			if d2 < FAR * FAR and (d2 < 1600 or (frame + id) % 3 == 0) or not d.set then
				d.set = d.parts ~= nil
				local s = d.t - d.land
				-- подпрыгнуть при падении, потом парить
				local hop = if s < 0.26 then sin(s / 0.26 * pi) * 0.45 else 0
				put(d, CF(d.x, d.y + (d.lift or 0.8) + hop + sin(d.t * 1.9 + d.spin) * 0.09, d.z) * angles(0, d.spin + d.t * d.rate, 0))
			end
			local show = d2 < (if d.r >= 3 then 90 * 90 elseif names then 60 * 60 else 12 * 12)
			if d.shown ~= show then
				d.shown = show
				d.label.Enabled = show
			end
		end
	end
	-- подобранное летит в героя
	if away[1] then
		local c = chest()
		for i = #away, 1, -1 do
			local d = away[i]
			d.t += dt
			local u = min(1, d.t / 0.3)
			local k = u * u
			local x, y, z = d.x + (c.X - d.x) * k, d.py + (c.Y - d.py) * k + sin(u * pi) * 1.4, d.z + (c.Z - d.z) * k
			if u >= 1 then
				vanish(d)
				table.remove(away, i)
				sound("pick", c, { vol = 0.5, pitch = 0.95 + d.r * 0.04 })
				if Ctl.Vfx and Ctl.Vfx.burst then Ctl.Vfx.burst(c, { color = d.color, n = 5, size = 0.35, speed = 6, life = 0.3 }) end
			else put(d, CF(x, y, z) * angles(u * 6, d.spin + u * 12, 0)) end
		end
	end
	if coins[1] then
		local c = chest()
		local ring = false
		for i = #coins, 1, -1 do
			local q = coins[i]
			q.t += dt
			local t = q.t
			if t < 0 then q.p.CFrame = CF(q.x, q.y - 40, q.z)
			elseif t < 0.34 then
				local u = t / 0.34
				q.p.CFrame = CF(q.x + (q.tx - q.x) * u, q.y + (q.g - q.y) * u + 4 * 2.2 * u * (1 - u), q.z + (q.tz - q.z) * u) * angles(t * q.s, q.a + t * q.s, 0)
			elseif t < 0.46 then q.p.CFrame = CF(q.tx, q.g, q.tz) * angles(0, q.a + t * q.s, 0)
			else
				local u = min(1, (t - 0.46) / 0.3)
				local k = u * u
				if u >= 1 then
					q.p.Parent = nil
					if #spare < 18 then table.insert(spare, q.p) else q.p:Destroy() end
					table.remove(coins, i)
					ring = ring or q.last
				else q.p.CFrame = CF(q.tx + (c.X - q.tx) * k, q.g + (c.Y - q.g) * k + sin(u * pi) * 1.2, q.tz + (c.Z - q.tz) * k) * angles(t * q.s, q.a + t * q.s, 0) end
			end
		end
		if ring then sound("gold", c, { vol = 0.45, pitch = 0.94 + random() * 0.12 }) end
	end
end
function Drops.slow()
	local me = Ctl.player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart")
	alive = root ~= nil and Ctl.player:GetAttribute("Dead") ~= true
	if root then hero = root.Position end
	Drops.manual = nil
	if not alive then return end
	local best = 81
	for id, d in list do
		if d.t > FLY + 0.12 then
			local dx, dz = d.x - hero.X, d.z - hero.Z
			local d2 = dx * dx + dz * dz
			if d2 < 100 then
				if auto(d) then
					if d2 < AUTO * AUTO and clock > d.tryT and clock > sendT then
						d.tryT, sendT = clock + 1.2, clock + 0.12
						Ctl.Net.send("Pick", id)
					end
				elseif d2 < best then best, Drops.manual = d2, d end
			end
		end
	end
	-- освободившееся место в запасе моделей
	if not queue[1] and models < MODELS then
		for _, d in list do if not d.model then table.insert(queue, d) if #queue > 4 then break end end end
	end
end

---------------------------------------------------------------- запуск
function Drops.clear()
	for _, d in table.clone(list) do
		forget(d)
		vanish(d)
	end
	for _, d in away do vanish(d) end
	for _, q in coins do q.p:Destroy() end
	table.clear(away)
	table.clear(coins)
	table.clear(queue)
	models = 0
end
function Drops.init()
	folder = Ctl.folder("Drops")
	base = Kit.part(folder, Vector3.one * 0.05, CFrame.identity, "ffffff", nil, { tr = 1, shadow = false, name = "Points" })
	screen = Instance.new("Folder")
	screen.Name = "LootNames"
	screen.Parent = Ctl.player:WaitForChild("PlayerGui")
	Ctl.ev("drop", drop)
	Ctl.ev("got", got)
	Ctl.ev("gold", gold)
	if Ctl.State then Ctl.State.playing:Connect(function(ch) if not ch then Drops.clear() end end) end
end
function Drops.start()
	if Ctl.Interact and Ctl.Interact.add then
		Ctl.Interact.add({
			id = "drop", r = 9, icon = "bag", h = 1.6,
			pos = function() local d = Drops.manual return d and list[d.id] and V3(d.x, d.y + 1, d.z) or nil end,
			text = function() local d = Drops.manual return if d then L("Pick up: ", "Подобрать: ") .. d.name else "" end,
			can = function() return Drops.manual ~= nil end,
			run = function() if Drops.manual then pickUp(Drops.manual) end end,
		})
	end
end
return Drops
