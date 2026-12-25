--!nocheck
--[[ Картинка интерфейса без Studio. Запуск через tools/gui.sh <сценарий> <выход.png> [ширина высота] [аргументы].
Сценарий (tools/gui/имя.luau) возвращает function(env) и, если нужно, настройки второй таблицей (или function(args) → таблица):
  full = true | {class = "mage", lvl = 40, name =, locale =, x =, z =, hero = false — без входа героя} — запустить сервер и настоящий клиент
  w, h — размер экрана · mobile — телефон · back — картинка мира под интерфейсом (png) · bg — цвет фона hex · wait — сколько секунд дать на анимации (0.6)
  billboards = false — не рисовать таблички над героями · zoom — во сколько раз крупнее · crop = {x, y, w, h} — вырезать кусок
env: M · req("Core/Rng" | "client/UI/Ui" | модуль) · ctx, player, gui (PlayerGui) · args · run(сек) · shot(имя) — снять ещё один кадр в <выход>_<имя>.png
  screen() → пустой ScreenGui во весь экран · find("текст" | "Имя" | "значок" | функция) → элемент · click(что), hover(что) — нажать, навести мышь по-настоящему
  в полном режиме ещё T (tests/lib), c (клиент: c:admin, c.h), Ctl, open(окно, арг), slot("inv/3") → ячейка на экране
  outfit() — герою полный набор: вещи на кукле и в рюкзаке, самоцветы, руны, материалы, золото
Настройка mobile по умолчанию включается сама при высоте экрана меньше 500. Доводы сценария вида имя=значение разбирает env.opt. ]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local M = require("./sim/roblox")
local L = M.layout
local file, dir, W, H = process.args[1], process.args[2], tonumber(process.args[3]), tonumber(process.args[4])
local args = table.move(process.args, 5, #process.args, 1, {})
M.quiet = process.env.LOUD == nil
local src = fs.readFile(file)
local t0 = os.clock()

---------------------------------------------------------------- выгрузка дерева
local shots, images, imageKey, scenes, sceneKey, imageN = {}, {}, {}, {}, {}, 0
local round = math.round
local function n2(v) return round(v * 100) / 100 end
local function rgb(c) return { round(c.R * 255), round(c.G * 255), round(c.B * 255) } end
local function gradOf(g, k)
	if not g or g.Enabled == false then return nil end
	local cs, as = {}, {}
	for i, p in g.Color.Keypoints do cs[i] = { p.Time, round(p.Value.R * 255), round(p.Value.G * 255), round(p.Value.B * 255) } end
	for i, p in g.Transparency.Keypoints do as[i] = { p.Time, 1 - p.Value } end
	return { c = cs, a = as, r = g.Rotation, x = g.Offset.X, y = g.Offset.Y, s = g._p.Scale and g.Scale or 1, t = g.Type.Name, m = g.TileMode.Name }
end
local function udim(u, side, k) return u.Scale * side + u.Offset * k end
--- картинка → ключ в таблице images ({url} | {raw = файл, w, h})
local function imageOf(o, prop)
	local c = o._p[prop .. "Content"]
	local obj = type(c) == "table" and c._obj
	if obj then
		local rev = obj._rev or 0
		local id = `e{obj._id}_{rev}`
		if not images[id] then
			if not obj._px then return nil end
			images[id] = { raw = id .. ".rgba", w = obj._size.X, h = obj._size.Y }
			table.insert(M.pendingFiles, { id .. ".rgba", obj._px })
		end
		return id
	end
	local s = o._p[prop]
	if c ~= nil and typeof(c) == "Content" and c.Uri then s = c.Uri end
	if not s or s == "" then return nil end
	s = tostring(s)
	if not images[s] then images[s] = { url = s } end
	return s
end
M.pendingFiles = {}
local function sceneOf(v, w, h)
	local cam = v._p.CurrentCamera
	if not M.isInst(cam) then return nil end
	local e = M.exportScene(v)
	if #e.parts == 0 then return nil end
	local s = { w = math.max(1, round(w)), h = math.max(1, round(h)), parts = e.parts, cam = { cam.CFrame:GetComponents() }, fov = cam.FieldOfView, amb = rgb(v.Ambient), light = rgb(v.LightColor), dir = { v.LightDirection.X, v.LightDirection.Y, v.LightDirection.Z } }
	for i, c in s.cam do s.cam[i] = round(c * 10000) / 10000 end
	for _, p in s.parts do for i, c in p.cf do p.cf[i] = round(c * 10000) / 10000 end end
	local key = serde.encode("json", s)
	local id = sceneKey[key]
	if not id then
		table.insert(scenes, s)
		id = #scenes
		sceneKey[key] = id
	end
	return id
end
local function strokeOf(u, w, h, k, text)
	if u.Enabled == false or u.Transparency >= 1 or u.Thickness <= 0 then return nil end
	local side = math.min(w, h)
	local t = if u.StrokeSizingMode.Name == "ScaledSize" then u.Thickness * (text or side) else u.Thickness * k
	return { t = n2(t), c = rgb(u.Color), a = n2(1 - u.Transparency), p = u.BorderStrokePosition.Name, o = n2(udim(u.BorderOffset, side, k)), j = u.LineJoinMode.Name, g = gradOf(u:FindFirstChildOfClass("UIGradient")), z = u.ZIndex }
end
local function radii(c, w, h, k)
	local m = math.min(w, h) / 2
	local o = {}
	for i, n in { "TopLeftRadius", "TopRightRadius", "BottomRightRadius", "BottomLeftRadius" } do
		o[i] = n2(math.clamp(udim(if c._p[n] then c._p[n] else c.CornerRadius, m * 2, k), 0, m))
	end
	return o
end
local fontsUsed = {}
local function textNode(n, N, q, k)
	local r = L.text(n)
	if not r then return end
	local ghost = N.ghost
	local a = 1 - n.TextTransparency
	local tx = { c = rgb(if ghost then n.PlaceholderColor3 else n.TextColor3), a = n2(a), l = {} }
	if n.TextStrokeTransparency < 1 then tx.sa, tx.sc, tx.sw = n2((1 - n.TextStrokeTransparency) * a), rgb(n.TextStrokeColor3), math.max(1, k) end
	for _, ln in r.lines do
		local rs = {}
		for _, u in ln.runs do
			fontsUsed[u.f.key] = u.f.file
			local e = { x = n2(u.x), s = u.s, w = u.adv, f = u.f.key, e = u.em }
			local st = u.st
			if st then
				if st.color then e.c = st.color end
				if st.tr then e.a = n2(1 - st.tr) end
				if st.u then e.u = 1 end
				if st.s then e.d = 1 end
				if st.mark then e.m = { st.mark[1], 1 - st.mark[2] } end
				if st.stroke then e.k = { t = n2(st.stroke[2] * k), c = st.stroke[1], a = 1 - st.stroke[3], j = st.stroke[4] } end
			end
			table.insert(rs, e)
		end
		table.insert(tx.l, { y = n2(ln.y), t = n2(ln.top), h = ln.h, r = rs })
	end
	q.tx = tx
	return r.size
end
local badZ = false
local function dump(n, N, x, y)
	if not N.vis then return nil end
	local w, h, k = N.w, N.h, N.sk
	local P, C = n._p, n._c
	local q = { x = n2(x), y = n2(y), w = n2(w), h = n2(h), n = n._n }
	if N.rot % 360 ~= 0 then q.r = N.rot end
	local comps = {}
	local strokes, shadows, paths
	for _, c in n._ch do
		local cc = c._c
		if cc == "UIStroke" then strokes = strokes or {} table.insert(strokes, c)
		elseif cc == "UIShadow" then shadows = shadows or {} table.insert(shadows, c)
		elseif cc == "Path2D" then paths = paths or {} table.insert(paths, c)
		elseif cc == "UICorner" or cc == "UIGradient" then comps[cc] = comps[cc] or c end
	end
	local a = 1 - n.BackgroundTransparency
	if a > 0 then
		q.b = rgb(n.BackgroundColor3)
		q.a = n2(a)
		local bw = n.BorderSizePixel
		if bw > 0 and not comps.UICorner then q.bd = { bw, rgb(n.BorderColor3), n.BorderMode.Name } end
	end
	if comps.UICorner then q.o = radii(comps.UICorner, w, h, k) end
	if comps.UIGradient and C ~= "ScrollingFrame" and C ~= "TextBox" then q.g = gradOf(comps.UIGradient) end
	if C == "ScrollingFrame" then q.o = nil end
	if shadows then
		q.sh = {}
		for _, s in shadows do
			if s.Enabled ~= false and s.Transparency < 1 then
				local side = math.min(w, h)
				table.insert(q.sh, { b = n2(math.max(0, udim(s.BlurRadius, side, k))), x = n2(udim(s.Offset.X, w, k)), y = n2(udim(s.Offset.Y, h, k)), sx = n2(udim(s.Spread.X, w, k)), sy = n2(udim(s.Spread.Y, h, k)), c = rgb(s.Color), a = n2(1 - s.Transparency), i = s.Inset or nil, bp = s.ShowBehindParent or nil, m = s.Mode.Name, z = s.ZIndex, g = gradOf(s:FindFirstChildOfClass("UIGradient")) })
			end
		end
		table.sort(q.sh, function(p, r) return p.z < r.z end)
	end
	local size
	if N.istext then size = textNode(n, N, q, k) end
	if strokes then
		local bs, ts = {}, {}
		for _, s in strokes do
			local text = N.istext and s.ApplyStrokeMode.Name == "Contextual"
			local e = strokeOf(s, w, h, k, text and (size or 0) or nil)
			if e then table.insert(if text then ts else bs, e) end
		end
		table.sort(bs, function(p, r) return p.z < r.z end)
		if #bs > 0 then q.st = bs end
		if #ts > 0 and q.tx then q.tx.st = ts end
	end
	if C == "ImageLabel" or C == "ImageButton" then
		local ia = 1 - n.ImageTransparency
		local key = ia > 0 and imageOf(n, "Image")
		if key then
			local i = { s = key, a = n2(ia), c = rgb(n.ImageColor3), m = n.ScaleType.Name }
			local ro, rs = n.ImageRectOffset, n.ImageRectSize
			if rs.X > 0 and rs.Y > 0 then i.r = { ro.X, ro.Y, rs.X, rs.Y } end
			if i.m == "Slice" then
				local sc = n.SliceCenter
				i.sl, i.ss = { sc.Min.X, sc.Min.Y, sc.Max.X, sc.Max.Y }, n.SliceScale * k
			elseif i.m == "Tile" then i.t = { n2(udim(n.TileSize.X, w, k)), n2(udim(n.TileSize.Y, h, k)) } end
			if n.ResampleMode.Name == "Pixelated" then i.px = 1 end
			q.i = i
		end
	elseif C == "ViewportFrame" then
		local id = sceneOf(n, w, h)
		if id and n.ImageTransparency < 1 then q.v, q.va, q.vc = id, n2(1 - n.ImageTransparency), rgb(n.ImageColor3) end
	elseif C == "CanvasGroup" then
		if n.GroupTransparency >= 1 then return nil end
		q.cg = { n2(1 - n.GroupTransparency), rgb(n.GroupColor3) }
	elseif C == "ScrollingFrame" then
		local bars = {}
		local fr = N.sf
		if N.bv or N.bh then
			local t = N.th
			if N.bv then
				local len, all = N.wh, math.max(N.ch, N.wh)
				local th = math.max(t, len * len / all)
				table.insert(bars, { n2(if fr.left then x else x + w - t), n2(y + (len - th) * (N.cy / math.max(1e-3, all - len))), n2(t), n2(th), 1 })
			end
			if N.bh then
				local len, all = N.ww, math.max(N.cw, N.ww)
				local th = math.max(t, len * len / all)
				table.insert(bars, { n2(x + (len - th) * (N.cx / math.max(1e-3, all - len))), n2(y + h - t), n2(th), n2(t), 0 })
			end
			local ba = 1 - n.ScrollBarImageTransparency
			if ba > 0 then
				local im = {}
				for i, p in { "TopImage", "MidImage", "BottomImage" } do
					local s = n[p]
					s = tostring(s)
					if not images[s] then images[s] = { url = s } end
					im[i] = s
				end
				q.sb = { b = bars, c = rgb(n.ScrollBarImageColor3), a = n2(ba), i = im }
			end
		end
	end
	if paths then
		q.pa = {}
		for _, p in paths do
			if p.Visible ~= false then
				local seg = {}
				for i, s in L.path(p) do
					local e = {}
					for j, v in s do e[j * 2 - 1], e[j * 2] = n2(v.X), n2(v.Y) end
					seg[i] = e
				end
				if #seg > 0 then table.insert(q.pa, { s = seg, t = n2(p.Thickness * k), c = rgb(p.Color3), a = 1, z = p.Closed or nil, g = gradOf(p:FindFirstChildOfClass("UIGradient")) }) end
			end
		end
	end
	if C == "ScrollingFrame" or C == "CanvasGroup" or n.ClipsDescendants then q.c = 1 end
	if #N.kids > 0 then
		local kids = {}
		for _, c in L.drawOrder(N) do
			local K = c._L
			local e = dump(c, K, x + K.x, y + K.y)
			if e then table.insert(kids, e) end
		end
		if #kids > 0 then q.k = kids end
	end
	return q
end
local function dumpRoot(g)
	local N = L.root(g)
	if #N.kids > 1 and g._p.ZIndexBehavior and g.ZIndexBehavior.Name == "Global" or (not g._p.ZIndexBehavior and g._c == "ScreenGui") then badZ = badZ or g:GetFullName() end
	local out = {}
	for _, c in L.drawOrder(N) do
		local K = c._L
		local e = dump(c, K, N.x + K.x, N.y + L.topbar + K.y)
		if e then table.insert(out, e) end
	end
	local clip = nil
	if g._c ~= "ScreenGui" and g.ClipsDescendants then clip = { n2(N.x), n2(N.y + L.topbar), n2(N.w), n2(N.h) } end
	return { n = g._n, k = out, c = clip }
end
local total = 0
local function count(t) for _, q in t do total += 1 if q.k then count(q.k) end end end
local function snap(name, gui, opts)
	local list = {}
	-- таблички в мире — под экранами, дальние раньше
	if opts.billboards ~= false then
		local cam = M.game:GetService("Workspace").CurrentCamera
		if cam then
			local bb = {}
			local function scan(o) for _, g in o:GetDescendants() do
				if g._c == "BillboardGui" and g.Enabled then
					local a = if M.isInst(g._p.Adornee) then g._p.Adornee else g._par
					local pos = a and (if a._i.anc.BasePart then a.Position elseif a._i.anc.Attachment then a.WorldPosition elseif a._i.anc.Model then a:GetPivot().Position else nil)
					if pos then
						local d = (cam.CFrame.Position - pos).Magnitude
						local z = cam:WorldToViewportPoint(pos).Z
						if z > 0.1 and (g.MaxDistance <= 0 or d <= g.MaxDistance) then table.insert(bb, { g, d }) end
					end
				end
			end end
			scan(gui)
			scan(M.game:GetService("Workspace"))
			table.sort(bb, function(a, b) return a[2] > b[2] end)
			for _, b in bb do table.insert(list, dumpRoot(b[1])) end
		end
	end
	for _, g in L.screens(gui) do table.insert(list, dumpRoot(g)) end
	for _, g in list do count(g.k) end
	table.insert(shots, { name = name, screens = list })
end

---------------------------------------------------------------- окружение сценария
local RS = M.game:GetService("ReplicatedStorage")
local boxes
M.meshSize = function(id)
	if not boxes then
		boxes = {}
		for _, p in RS.Assets.Kit:GetChildren() do boxes[string.match(p.MeshId, "%d+")] = { p.Size.X, p.Size.Y, p.Size.Z } end
	end
	return boxes[id]
end
-- настройки нужны до запуска, поэтому сценарий сначала загружается в пробном окружении
local probe = M.newContext("probe")
local ok, fn, opts = pcall(M.loadChunk, src, file, probe)
if not ok then print("сценарий не загрузился: " .. tostring(fn)) process.exit(1) end
assert(type(fn) == "function", "сценарий должен вернуть function(env)")
M.contexts.probe = nil
if type(opts) == "function" then opts = opts(args) end
opts = opts or {}
W, H = W or opts.w or 1280, H or opts.h or 720
M.viewport = roblox.Vector2.new(W, H)
M.mobile = if opts.mobile ~= nil then opts.mobile else H < 500
if not opts.full then M.loadProject("default.project.json", ".") end -- в полном режиме проект загружает T.start
pcall(M.makeRig, "preload")
local env = { M = M, RS = RS, args = args, layout = L, w = W, h = H, opt = {} }
for _, a in args do
	local k, v = string.match(a, "^([%w_]+)=(.*)$")
	if k then env.opt[k] = v end
end
local function note(s) print(s) end
if opts.full then
	local o = type(opts.full) == "table" and opts.full or {}
	local T = require("../tests/lib")
	T.start()
	M.quiet = process.env.LOUD == nil
	local ok2, c = pcall(T.client, o.name or "Tester", o.id or 501, if o.hero == false then nil else (o.class or "mage"), o)
	if ok2 then env.c, env.player, env.ctx, env.Ctl = c, c.p, c.ctx, c.Ctl
	else
		note("полный клиент запустился не до конца: " .. string.sub(tostring(c), 1, 600))
		for _, x in M.contexts do if x.player then env.player, env.ctx = x.player, x end end
		pcall(function() env.Ctl = M.exec(env.ctx, function() return M.require(env.ctx, env.player.PlayerScripts.Client.Ctl) end) end)
	end
	env.T = T
	--- Набор для показа: каждый раз один и тот же (зависит от seed, класса и уровня).
	function env.outfit(seed)
		local h = env.c and env.c.h
		if not h then return note("набор вещей не выдан: герой не вошёл") end
		local ARMS = { warrior = { "axe", "shield" }, paladin = { "mace", "shield" }, mage = { "wand", "tome" }, assassin = { "dagger", "dagger" }, ranger = { "bow", "quiver" }, blademaster = { "sword", "sword" } }
		local ok3, e = pcall(T.srv, function()
			local Items, Data, Svc, lvl, class = T.Items, T.Data, T.Svc, h.char.lvl, h.char.class
			local rng = M.require(M.server, RS.Shared.Core.Rng).new(seed or "kit")
			local n = 0
			local function make(q)
				n += 1
				q.id, q.il, q.class = "kit" .. n, q.il or lvl, class
				local it = Items.make(rng, q)
				if not it then return nil end
				if q.up then it.up = q.up end
				for i in it.s or {} do if rng:chance(0.8) then it.s[i] = Items.gemId(rng:pick(Data.list.gems).id, rng:int(1, math.clamp(lvl // 12, 1, 6))) end end
				return it
			end
			local arms = ARMS[class] or { "sword", "tome" }
			local set
			for _, x in Data.list.sets do if x.lvl <= lvl and (not set or x.lvl > set.lvl) then set = x end end
			for i, q in { { "main", arms[1], 5, 7 }, { "off", arms[2], 4 }, { "helm", "helm", 4, 3 }, { "chest", "chest", 5, 12 }, { "gloves", "gloves", 3 }, { "belt", "belt", 3 }, { "boots", "boots", 4 }, { "amulet", "amulet", 5 }, { "cloak", "cloak", 2 }, { "ring1", "ring", 4 }, { "ring2", "ring", 3 }, { "relic", "relic", 4 } } do
				local it = make({ want = q[2], r = q[3], up = q[4], sockets = if i < 9 then 3 else nil })
				if it then h.P:set("char/equip/" .. q[1], it) end
			end
			if set then
				for i in set.pieces do
					local it = if i <= 3 then make({ set = `{set.id}/{i}` }) else nil
					local to = it and Items.slotsFor(Items.base(it))[1]
					if to and to ~= "main" then h.P:set("char/equip/" .. to, it) end
				end
			end
			local bag = {}
			local uq = 0
			for _, u in Data.list.uniques do if u.lvl == nil or u.lvl <= lvl then uq += 1 if uq % 5 == 1 and #bag < 5 then table.insert(bag, make({ unique = u.id })) end end end
			for r = 1, 6 do for _ = 1, 4 do table.insert(bag, make({ want = "any", r = r, il = math.max(1, lvl - rng:int(0, 12)) })) end end
			local far = make({ want = "weapon", r = 5, il = math.min(100, lvl + 15) })
			table.insert(bag, far)
			local at = 0
			for i, it in bag do
				at += if i % 9 == 0 then 2 else 1
				if at > Data.Balance.INV_SIZE then break end
				if i == 2 then it.lk = true end
				h.P:set("char/inv/" .. at, it)
			end
			for i, m in Data.list.materials do if i % 3 ~= 0 then h.P:give(m.id, ({ 3, 12, 48, 260, 1450 })[i % 5 + 1]) end end
			for i, g in Data.list.gems do for c = 1, 4 do if (i + c) % 3 ~= 0 then h.P:give(Items.gemId(g.id, c), (i * c) % 9 + 1) end end end
			for i, r in Data.list.runes do if i % 2 == 0 then h.P:give(Items.runeId(r.id, i % 3 + 1), i % 4 + 1) end end
			h.P:set("char/gold", 48250)
			Svc.Inv.changed(h)
			h.hp = h.maxHp
		end)
		if not ok3 then note("набор вещей выдан не весь: " .. string.sub(tostring(e), 1, 400)) end
		M.run(0.6)
	end
	--- Ячейка предмета на экране по ссылке: "inv/3", "equip/main".
	function env.slot(ref)
		local it = env.Ctl.State.item(ref)
		if not it then return note(`в {ref} пусто`) end
		local tmp = env.ctx.env.Instance.new("Folder")
		local key = env.Ctl.Slot.icon(tmp, it):GetAttribute("Key")
		tmp:Destroy()
		return env.find(function(o3) local v = o3._n == "Slot" and o3:FindFirstChildOfClass("ViewportFrame") return v and v:GetAttribute("Key") == key end) or note(`ячейки {ref} на экране нет`)
	end
	function env.open(id, arg)
		local W = env.Ctl.Win
		if W and W.defs and not W.defs[id] then
			local t = {}
			for k in W.defs do table.insert(t, k) end
			table.sort(t)
			note(`окна {id} нет, есть: {table.concat(t, " ")}`)
		end
		local ok3, w = pcall(function() return M.exec(env.ctx, function() return env.Ctl.Win.open(id, arg) end) end)
		if not ok3 then note(`окно {id}: ` .. string.sub(tostring(w), 1, 500)) end
		M.run(0.4)
		return ok3 and w or nil
	end
else
	env.player, env.ctx = M.addPlayer(opts.name or "Tester", 501, { client = false, locale = opts.locale })
	-- код клиента доступен как обычно: PlayerScripts.Client
	local sp = M.game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
	if sp then sp:Clone().Parent = env.player.PlayerScripts end
end
if not M.game:GetService("Workspace").CurrentCamera then M.exec(env.ctx, function() M.game:GetService("Workspace").CurrentCamera = env.ctx.env.Instance.new("Camera") end) end
env.gui = env.player.PlayerGui
local loaded = {}
function env.req(path)
	if M.isInst(path) then return M.require(env.ctx, path) end
	local o = RS.Shared
	local parts = string.split(path, "/")
	if parts[1] == "client" then o = env.player.PlayerScripts.Client table.remove(parts, 1) elseif parts[1] == "shared" then table.remove(parts, 1) end
	for _, n in parts do o = o:FindFirstChild(n) or error(`нет модуля {path} ({n})`, 2) end
	return M.require(env.ctx, o)
end
function env.run(sec) M.run(sec or 0.3, 1 / 30) end
--- Видимый элемент по надписи, имени, значку (Icons) или проверке; при нескольких — верхний из тех, что не обрезаны прокруткой и краем экрана.
function env.find(what, root)
	local list = {}
	local function walk(o, on)
		for _, c in o._ch do
			local vis = on
			if c._i.anc.GuiObject then vis = on and c.Visible elseif c._i.anc.LayerCollector then vis = on and c.Enabled end
			if vis then
				if c._i.anc.GuiObject and (if type(what) == "function" then what(c) else c._n == what or c._i.props.Text and c.ContentText == what or c:GetAttribute("Icon") == what) then table.insert(list, c) end
				walk(c, vis)
			end
		end
	end
	walk(root or env.gui, true)
	for i = #list, 1, -1 do
		local p, s = list[i].AbsolutePosition, list[i].AbsoluteSize
		if table.find(L.at(env.gui, p.X + s.X / 2, p.Y + s.Y / 2), list[i]) then return list[i] end
	end
	return list[#list]
end
local function button(what)
	local o = if M.isInst(what) then what else env.find(what)
	if not o then note(`на экране нет «{what}»`) return nil end
	local b = o
	while b and not b._i.anc.GuiButton and not b._i.anc.TextBox do b = b._par end
	return if b and b._i.anc.GuiObject then b else o
end
function env.click(what, btn)
	local b = button(what)
	if b then M.click(b, btn) M.run(0.3, 1 / 30) end
	return b
end
function env.hover(what)
	local b = button(what)
	if not b then return nil end
	local p, s = b.AbsolutePosition, b.AbsoluteSize
	if M.mobile then
		M.mouse(p.X + s.X / 2, p.Y + L.topbar + s.Y / 2)
		M.mouse(env.ctx, "MouseButton1", true)
		M.run(0.6, 1 / 30)
	else M.mouse(p.X + s.X / 2, p.Y + L.topbar + s.Y / 2) M.run(0.3, 1 / 30) end
	return b
end
function env.shot(name) snap(name, env.gui, opts) end
function env.screen(name, order)
	local I, E = env.ctx.env.Instance, env.ctx.env.Enum
	local g = I.new("ScreenGui")
	g.Name, g.DisplayOrder, g.ScreenInsets, g.ZIndexBehavior = name or "Scene", order or 0, E.ScreenInsets.None, E.ZIndexBehavior.Sibling
	g.Parent = env.gui
	return g
end
local ok4, err = pcall(function()
	M.exec(env.ctx, function() return (M.loadChunk(src, file, env.ctx))(env) end)
end)
if not ok4 then note("ошибка сценария: " .. string.sub(tostring(err), 1, 1500)) end
M.run(opts.wait or 0.6, 1 / 30)
if opts.after then M.exec(env.ctx, function() opts.after(env) end) end
snap("", env.gui, opts)

---------------------------------------------------------------- запись
local atlas = {}
pcall(function() for id in string.gmatch(M.exec(M.server, function() return M.require(M.server, RS.Shared.Config) end).ICON_ATLAS or "", "[^,%s]+") do table.insert(atlas, id) end end)
for i, id in atlas do if images[id] then images[id] = { file = `assets/icons/icons_{i}.png` } end end
for _, f in M.pendingFiles do fs.writeFile(`{dir}/{f[1]}`, f[2]) end
local E = process.env
if E.CROP then opts.crop = {} for v in string.gmatch(E.CROP, "[%d%.]+") do table.insert(opts.crop, tonumber(v)) end end
opts.zoom, opts.back = tonumber(E.ZOOM) or opts.zoom, E.BACK or opts.back
fs.writeFile(`{dir}/ui.json`, serde.encode("json", { w = W, h = H, back = opts.back, bg = opts.bg, zoom = opts.zoom, crop = opts.crop, shots = shots, images = images, scenes = scenes, fonts = fontsUsed }))
local seen, left = {}, 0
for _, e in M.errors do
	local k = string.sub(tostring(e), 1, 160)
	if not seen[k] then
		seen[k] = true
		left += 1
		if left <= 8 then print("ОШИБКА: " .. string.sub(tostring(e), 1, 700)) end
	end
end
if left > 8 then print(`… ещё разных ошибок: {left - 8}`) end
local lw = 0
for _, e in M.warnings do
	local k = string.sub(tostring(e), 1, 160)
	if not seen[k] and lw < 12 then seen[k] = true lw += 1 print("предупреждение: " .. string.sub(tostring(e), 1, 300)) end
end
if badZ then print(`{badZ}: ZIndexBehavior не Sibling — порядок рисования может отличаться`) end
print(`элементов {total}, кадров {#shots}, 3D-картинок {#scenes}, время {string.format("%.1f", os.clock() - t0)} с`)
process.exit(if not ok4 then 1 else 0)
