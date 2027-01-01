--!nonstrict
--[[ Окно «Ремесло». Слева — выбор вещи, в середине — вещь крупно (вращается; видны камни, сияние, примерка нового вида) и свойства с разбором ступеней,
справа — действие: улучшение, сферы (с показом «было — стало»), самоцветы (гнёзда, огранка, резонансы), руны, облик.
Доводы: ref — вещь · orb — сфера · tab = up|orbs|gems|runes|look · gem, rune — стопка · npc — у кого открыто.
Правила «что можно» повторяют server/Services/Craft, цены и шансы — Game/Costs. ]]
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip, Pack, Doll = require(UI.Slot), require(UI.Tip), require(UI.Pack), require(UI.Doll)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Util = require(S.Core.Util)
local Items = require(S.Game.Items)
local Sheet = require(S.Game.Sheet)
local Costs = require(S.Game.Costs)
local Text = require(S.Game.Text)
local Quests = require(S.Game.Quests)
local Icon3d = require(S.Models.Icon3d)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local num = Text.num
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local function sound(n: string) if Ctl.Audio then Ctl.Audio.ui(n) end end

---------------------------------------------------------------- у кого это делают
local HELP = { smith = { "borin", "smith" }, jewel = { "lira" }, skills = { "orsin" } }
local TAB_OF = { smith = "up", jewel = "gems", skills = "runes" }
local WHO = {
	smith = { "Only a smith can do this: ", "Это делает только кузнец: " }, jewel = { "Only a jeweller can do this: ", "Это делает только ювелир: " }, skills = { "Runes are joined by the archivist: ", "Руны объединяет архивариус: " },
}
--- Житель с нужной услугой рядом с героем (сервер проверяет то же самое, 22 стада).
local function near(service: string): string?
	local root = Ctl.Hero and Ctl.Hero.root or Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local p = root.Position
	for _, id in HELP[service] do
		local x, z = Quests.npcPos(id)
		if x and (x - p.X) ^ 2 + (z - p.Z) ^ 2 < 21.5 ^ 2 then return id end
	end
	return nil
end
--- Полоса «к кому идти» с кнопкой карты.
local function sendTo(parent, service: string, o)
	local n = Data.npcs[HELP[service][1]]
	o.s, o.list, o.gap, o.bg, o.tr, o.corner, o.stroke, o.pad = U(1, 0, 0, 34), "x", 8, "warn", 0.9, 5, { "warn", 1, 0.65 }, { 9, 0, 3, 0 }
	local r = Ui.frame(parent, o)
	Comp.icon(r, "npc", { size = 18, color = "warn", o = 1 })
	Ui.text(r, L(WHO[service][1], WHO[service][2]) .. Theme.rich(Loc.t(n.name), "ffe9c0", true) .. ", " .. Loc.t(Data.places[n.at].name), { size = 12, color = "ffdca8", rich = true, wrap = true, y = "c", s = U(0, 20, 1, 0), grow = 1, o = 2 })
	Comp.button(r, L("Map", "На карте"), { icon = "map", h = 28, size = 12, isize = 15, o = 3 }, function()
		local x, z = Quests.npcPos(n.id)
		Ctl.Win.open("map", { x = x, z = z })
	end)
	return r
end

---------------------------------------------------------------- строки
--- Строка-пояснение со значком.
local function note(parent, icon: string, t: string, color, order: number)
	local f = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", o = order })
	Comp.icon(f, icon, { size = 15, color = color, p = U(0, 1, 0, 1) })
	Ui.text(f, t, { size = 12, color = color, wrap = true, rich = true, s = U(1, -23, 0, 0), auto = "y", p = U(0, 23, 0, 1) })
	return f
end
--- «Название … было → стало».
local function change(parent, q, order: number)
	local f = Ui.frame(parent, { s = U(1, 0, 0, 19), o = order })
	Ui.text(f, q[1], { size = 13, color = "dim", s = U(0.48, 0, 1, 0), trunc = true })
	Ui.text(f, Theme.rich(q[2], "faint") .. "  →  " .. Theme.rich(q[3], if q[4] then "good" else "bad", true), { size = 13, rich = true, s = U(0.52, 0, 1, 0), a = "tr", x = "r" })
end
local function list(parent, order: number, gap: number?) return Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = gap or 6, o = order }) end
--- Углубление со списком внутри.
local function well(parent, title: string?, order: number)
	local f = Comp.well(parent, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 3, pad = { 10, 7 }, o = order })
	if title then Ui.text(f, title, { size = 12, font = "bold", color = "goldDim", o = 0 }) end
	return f
end
--- Прокрутка, которая помнит место после перерисовки.
local function remember(cx, key: string, area)
	local at = cx.at[key]
	if at then task.defer(function() if area.Parent then area.CanvasPosition = at end end) end
	area:GetPropertyChangedSignal("CanvasPosition"):Connect(function() cx.at[key] = area.CanvasPosition end)
	return area
end
--- Что изменится в самой вещи: { {название, было, стало, лучше?}, … }
local function growth(a, b)
	local out = {}
	local x, y = Items.computed(a), Items.computed(b)
	local function put(name: string, p, q, fmt)
		local s, t = fmt(p or 0), fmt(q or 0)
		if s ~= t then table.insert(out, { name, s, t, (q or 0) > (p or 0) }) end
	end
	local function whole(v) return num(math.floor(v + 0.5)) end
	if x.phys then
		put(L("Damage per second", "Урон в секунду"), x.dps, y.dps, whole)
		local s, t = Text.dmgRange(x.phys[1], x.phys[2]), Text.dmgRange(y.phys[1], y.phys[2])
		if s ~= t then table.insert(out, { L("Physical Damage", "Физический урон"), s, t, y.phys[2] > x.phys[2] }) end
		for _, e in { "fire", "cold", "light", "void" } do put(Text.elemName(e), x.elem[e], y.elem[e], whole) end
		put(L("Spell Power", "Сила заклинаний"), x.spell, y.spell, function(v) return math.floor(v * 100 + 0.5) .. "%" end)
		put(L("Attacks per second", "Атак в секунду"), x.aps, y.aps, function(v) return Format.num(v, 2) end)
		put(L("Crit", "Крит"), x.crit, y.crit, function(v) return Format.num(v, 1) .. "%" end)
	end
	for _, k in { "armour", "evasion", "barrier" } do put(Loc.t(k), x.def[k], y.def[k], whole) end
	local im = {}
	Items.each(a, function(st, v, src) if src == "im" then table.insert(im, { st, v }) end end)
	local i = 0
	Items.each(b, function(st, v, src)
		if src ~= "im" then return end
		i += 1
		if im[i] and im[i][2] ~= v then table.insert(out, { Text.stat(st, v), num(im[i][2]), num(v), v > im[i][2] }) end
	end)
	return out
end

---------------------------------------------------------------- что это даст герою
--- Снаряжение героя с этой вещью: надетая меняется на месте, вещь из рюкзака — как если бы её надели.
local function dressed(ref: string, it)
	local worn = string.match(ref, "^equip/(.+)$")
	if not worn then return Tip.tryOn(it) end
	local eq = table.clone(State.char.equip)
	eq[worn] = it
	return eq
end
local function heroList(cx, old, new)
	if Items.base(old).slot == "jewel" then return {} end
	return Tip.compare(State.sheet({ equip = dressed(cx.ref, old) }), State.sheet({ equip = dressed(cx.ref, new) }))
end
local function diffText(q): string
	local v = q[2]
	return if q[3] == "x" then "✕" else (if v > 0 then "+" else "−") .. Format.num(math.abs(v), if q[3] == "%" and math.abs(v) < 10 then 1 else 0) .. q[3]
end
local function diffBox(cx, parent, l, order: number, max: number)
	if #l == 0 then return nil end
	local f = well(parent, if string.sub(cx.ref, 1, 6) == "equip/" then L("Your hero", "Твоему герою") else L("Your hero, if equipped", "Герою, если надеть"), order)
	for i, q in l do
		if i > max then break end
		Comp.stat(f, q[1], diffText(q), { color = if q[2] > 0 then "good" else "bad", o = i, s = U(1, 0, 0, 18) })
	end
	return f
end
--- Резонансы, которые появятся и погаснут после замены вещи.
local function wakes(cx, old, new)
	local a, b, on, off = {}, {}, {}, {}
	for _, r in Sheet.resonances(dressed(cx.ref, old)) do a[r.id] = r end
	for _, r in Sheet.resonances(dressed(cx.ref, new)) do b[r.id] = r end
	for id, r in b do if not a[id] then table.insert(on, r) end end
	for id, r in a do if not b[id] then table.insert(off, r) end end
	return on, off
end

---------------------------------------------------------------- вещь крупно
local RISE = { ruby = 0.34, amber = 0.24, onyx = 0.16, amethyst = 0.18, opal = 0.08, moonstone = 0.1, sapphire = -0.12, emerald = -0.26, topaz = 0, diamond = 0 }
local function lookKey(it): string return table.concat({ it.b, it.r, it.u or "", it.st or "", it.tm or "", it.up or 0, table.concat(it.s or {}, ",") }, "|") end
--[[ Сцена: api.show(вещь | стопка), api.hero(облик | nil) — на герое, api.burst(цвет, удача, надпись) — вспышка. Крутится сама и мышью.
Частицы внутри ViewportFrame движок не рисует, поэтому сияние камней — радужный круг позади и искры поверх. ]]
local function newStage(parent, w, o)
	local W, H, low = o.w, o.h, o.low or 0
	local f = Ui.frame(parent, { s = U(0, W, 0, H), p = o.p, bg = "ffffff", corner = 8, clip = true, active = true })
	Ui.grad(f, { "2b3450", "141824", "0b0d14" }, 90)
	Ui.stroke(f, "gold", 1, 0.8)
	local n = math.floor(math.min(W, H) * 1.2)
	local halo = Ui.frame(f, { s = U(0, n, 0, n), a = "c", p = U(0.5, 0, 0.5, -low / 2), bg = "ffffff", corner = n // 2, z = 1, vis = false })
	local hg = Ui.grad(halo, { "ffffff", "ffffff" }, 0, { 0.35, 0.8, 1 })
	local radial = hg ~= nil and pcall(function() hg.Type = (Enum :: any).GradientType.Radial end)
	local vp = Ui.new("ViewportFrame", f, { s = U(1, 0, 1, -low), z = 3 }, { Ambient = Color3.fromRGB(150, 150, 165), LightColor = Color3.fromRGB(255, 250, 238) })
	local cam = Instance.new("Camera")
	cam.FieldOfView = 24
	cam.Parent = vp
	vp.CurrentCamera = cam
	local api: any = { frame = f, yaw = 0 }
	local cur, key, doll
	local sparks, count, rise, rest = {}, 0, 0.1, 0
	local function turn(v, a: number): CFrame
		return CFrame.Angles(0, math.rad(180 + (v.yaw or 0)) + a, 0) * CFrame.Angles(math.rad(-(v.pitch or 0)), 0, 0) * CFrame.Angles(0, 0, math.rad(-(v.roll or 0)))
	end
	local function aim()
		if not cur then return end
		local rot = turn(cur.view, api.yaw)
		cam.CFrame = rot + (cur.mid - rot.LookVector * cur.dist)
		vp.LightDirection = (rot * CFrame.Angles(math.rad(-28), math.rad(24), 0)).LookVector
	end
	local function aura(what)
		local c, cut, kind, up = nil, 0, nil, 0
		if type(what) == "table" then
			c, cut = Items.glow(what)
			up = what.up or 0
			for _, s in what.s or {} do
				local g, q = Items.parseGem(s)
				if g and q == cut and g.color == c then kind = g.id end
			end
			if not c and up >= 7 then c = "ffd98a" end
		elseif what then
			local r, t = Items.parseRune(what)
			if r then c, cut = r.color, t end
		end
		local k = if c then math.clamp(cut / 8 + up / 34 + 0.12, 0, 1) else 0
		halo.Visible = radial and c ~= nil
		if c then
			halo.BackgroundColor3 = Theme.color(c)
			halo.BackgroundTransparency = 0.72 - 0.6 * k
		end
		rise = RISE[kind or ""] or 0.14
		count = if c and State.setting("quality", "auto") ~= "low" then math.floor(3 + k * 12) else 0
		for i = 1, math.max(count, #sparks) do
			local q = sparks[i]
			if not q then
				q = { f = Ui.frame(f, { s = U(0, 3 + i % 3, 0, 3 + i % 3), a = V2(0.5, 0.5), bg = "ffffff", tr = 1, rot = 45, z = 5 }), t = i / 15, life = 1.4, x = 0.3 + (i * 0.37) % 0.4, y = 0.25 + (i * 0.23) % 0.5, s = i }
				sparks[i] = q
			end
			q.f.Visible = i <= count
			if c then q.f.BackgroundColor3 = Theme.shade(Theme.color(c), if i % 3 == 0 then 0.6 else 0.25) end
		end
	end
	function api.show(what)
		local k = if what == nil then "" elseif type(what) == "string" then what else lookKey(what)
		if k == key then return end
		key = k
		if cur then
			cur.model:Destroy()
			cur = nil
		end
		if what then
			local model, view
			if type(what) == "string" then model, view = Icon3d.stack(what) else model, view = Icon3d.item(Items.look(what), false) end
			-- охват при любом повороте, чтобы вещь не вылезала за край, пока крутится
			local mid = (Icon3d.span(model, CFrame.new()))
			local half, deep = 0.1, 0
			for i = 0, 5 do
				local rot = turn(view, i * math.pi / 3)
				local c, size = Icon3d.span(model, rot)
				local d = c - rot:PointToObjectSpace(mid)
				half = math.max(half, math.abs(d.Y) + size.Y / 2, (math.abs(d.X) + size.X / 2) * (H - low) / W)
				deep = math.max(deep, size.Z / 2)
			end
			model.Parent = vp
			cur = { model = model, view = view, mid = mid, dist = half * 1.1 / math.tan(math.rad(12)) + deep }
		end
		aura(what)
		aim()
	end
	function api.hero(look)
		if look and not doll then
			local far = math.max(13.6, 5 * H / W / 0.48)
			doll = Doll.new(f, { s = U(1, 0, 1, 0), z = 4, look = look, far = far, high = far * 0.24 - 0.4 })
		elseif look then doll.set(look) end
		if doll then doll.frame.Visible = look ~= nil end
		vp.Visible = look == nil
	end
	function api.burst(c, good: boolean, t: string?)
		c = Theme.color(c)
		local fl = Ui.frame(f, { s = U(1, 0, 1, 0), bg = c, tr = if good then 0.55 else 0.7, corner = 8, z = 8 })
		local gone = { fl }
		Ui.tween(fl, 0.5, { BackgroundTransparency = 1 })
		if good and State.setting("quality", "auto") ~= "low" then
			for i = 1, 16 do
				local a, r, s = i / 16 * 6.283 + math.random() * 0.3, 0.2 + math.random() * 0.26, 5 + i % 3 * 2
				local q = Ui.frame(f, { s = U(0, s, 0, s), a = V2(0.5, 0.5), p = U(0.5, 0, 0.47, 0), bg = if i % 2 == 0 then c else "ffffff", rot = 45, z = 9 })
				Ui.tween(q, 0.55 + math.random() * 0.3, { Position = U(0.5 + math.cos(a) * r, 0, 0.47 + math.sin(a) * r, 0), BackgroundTransparency = 1 })
				table.insert(gone, q)
			end
		end
		if t then
			local tx = Ui.text(f, t, { size = if string.sub(t, 1, 1) == "+" then 52 else 24, font = "black", color = Theme.shade(c, 0.25), edge = "000000", a = "c", p = U(0.5, 0, 0.44, 0), z = 10 })
			Ui.pop(tx, 0.5, 0.25)
			task.delay(0.8, function() if tx.Parent then Ui.tween(tx, 0.35, { TextTransparency = 1 }) end end)
			table.insert(gone, tx)
		end
		if not good then
			task.spawn(function()
				for _, x in { 9, -8, 6, -4, 2, 0 } do
					vp.Position = U(0, x, 0, 0)
					task.wait(0.04)
				end
			end)
		end
		task.delay(1.3, function() for _, q in gone do q:Destroy() end end)
	end
	local from
	f.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then from = { i, i.Position.X, api.yaw } end
	end)
	w.trove:add(UserInput.InputChanged:Connect(function(i)
		if from and (i == from[1] or i.UserInputType == Enum.UserInputType.MouseMovement) then
			api.yaw, rest = from[3] - (i.Position.X - from[2]) * 0.012, 3
			aim()
		end
	end))
	w.trove:add(UserInput.InputEnded:Connect(function(i) if from and (i == from[1] or i.UserInputType == Enum.UserInputType.MouseButton1) then from = nil end end))
	w.trove:add(RunService.Heartbeat:Connect(function(dt)
		if not w.shown or not f.Visible then return end
		rest = math.max(0, rest - dt)
		if not from and rest == 0 and vp.Visible then
			api.yaw += dt * 0.45
			aim()
		end
		for i = 1, count do
			local q = sparks[i]
			q.t += dt / q.life
			if q.t >= 1 then q.t, q.life, q.x, q.y = 0, 0.8 + math.random() * 1.1, 0.28 + math.random() * 0.44, 0.3 + math.random() * 0.42 end
			q.f.Position = U(q.x + math.sin(q.t * 5 + q.s) * 0.012, 0, q.y - rise * q.t, 0)
			q.f.BackgroundTransparency = 1 - math.sin(q.t * math.pi) * 0.9
		end
	end))
	return api
end

---------------------------------------------------------------- свойства с разбором ступеней
local TIER = { "787e92", "8b93a6", "8fb4c8", "6fd36f", "5b9dff", "b975ff", "ff9d3c", "ffd86a" }
local function affName(it, d): string
	local b = Items.base(it)
	return if d.kind == "p" then Items.cap(Loc.adj(d.name, if b.noun then b.noun.g else Items.trinketGender(b), Loc.lang)) else Loc.t(d.name)
end
local function counts(it): (number, number)
	local p, s = 0, 0
	for _, a in it.a do
		local d = Data.affixes[a[1]]
		if d then if d.kind == "p" then p += 1 else s += 1 end end
	end
	return p, s
end
local function chip(parent, t: number)
	local c = Theme.color(TIER[t] or TIER[8])
	local f = Ui.frame(parent, { s = U(0, 22, 0, 17), bg = c, tr = 0.82, corner = 4, stroke = { c, 1, 0.5 } })
	Ui.text(f, tostring(t), { size = 11, font = "black", color = Theme.shade(c, 0.3), s = U(1, 0, 1, 0), x = "c" })
	return f
end
--- Разброс и удачность броска справа в строке.
local function rollBar(f, lo: number, hi: number, q: number)
	Ui.text(f, num(lo) .. "–" .. num(hi), { size = 11, color = "faint", s = U(0, 58, 0, 14), a = "tr", x = "r" })
	local bar = Ui.frame(f, { s = U(0, 44, 0, 3), a = "tr", p = U(1, 0, 0, 15), bg = "07080c", corner = 1 })
	Ui.frame(bar, { s = U(math.max(0.06, q), 0, 1, 0), bg = if q > 0.85 then "goldHi" elseif q > 0.45 then "gold" else "faint", corner = 1 })
end
local function affRow(parent, order: number, it, i: number)
	local a = it.a[i]
	local d = Data.affixes[a[1]]
	if not d then return nil end
	local v, lo, hi = Items.affixValue(a)
	local q = if hi ~= lo then math.clamp((v - lo) / (hi - lo), 0, 1) else 1
	local lines = {}
	for _, st in d.stats do table.insert(lines, Text.stat(st, v)) end
	local f = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", o = order, active = true, min = V2(0, 20) })
	chip(f, a[2])
	Ui.text(f, table.concat(lines, "\n"), { size = 13, color = if it.sl == i then "goldHi" else "8fb4ff", wrap = true, s = U(1, -90, 0, 0), auto = "y", p = U(0, 29, 0, 1) })
	if hi ~= lo then rollBar(f, lo, hi, q) end
	if it.sl == i then Comp.icon(f, "sealed", { size = 15, color = "ff7a6a", a = "tr", p = U(1, -60, 0, 1) }) end
	Tip.custom(f, function(box)
		local top = 1
		for t, x in d.tiers do if x[1] <= it.il then top = t end end
		Ui.text(box, (if d.kind == "p" then L("Prefix ", "Приставка ") else L("Suffix ", "Окончание ")) .. "«" .. affName(it, d) .. "»", { size = 15, font = "head", color = "goldHi", wrap = true, o = 1 })
		Comp.stat(box, L("Tier", "Ступень"), a[2] .. L(" of ", " из ") .. #d.tiers, { o = 2, color = Theme.shade(Theme.color(TIER[a[2]] or TIER[8]), 0.2) })
		Comp.stat(box, L("Best tier at item level ", "Предел для уровня вещи ") .. it.il, tostring(top), { o = 3 })
		if hi ~= lo then Comp.stat(box, L("Luck of the roll", "Удачность броска"), math.floor(q * 100 + 0.5) .. "%", { o = 4 }) end
		local nx = d.tiers[a[2] + 1]
		if nx then
			Ui.text(box, L(`Next tier: {num(nx[2])}–{num(nx[3])}, from item level {nx[1]}`, `Следующая ступень: {num(nx[2])}–{num(nx[3])}, с {nx[1]} уровня вещи`), { size = 12, color = "dim", wrap = true, o = 5 })
		end
		if it.sl == i then Ui.text(box, L("Sealed: it survives the next change", "Под сургучом: переживёт следующую переделку"), { size = 12, color = "ff9a8a", wrap = true, o = 6 }) end
	end, { w = 300 })
	return f
end
local function plainRow(parent, order: number, t: string, color, lo, hi, q)
	local f = Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", o = order, min = V2(0, 18) })
	Ui.frame(f, { s = U(0, 5, 0, 5), p = U(0, 9, 0, 7), rot = 45, bg = color, tr = 0.2 })
	Ui.text(f, t, { size = 13, color = color, wrap = true, s = U(1, if lo then -90 else -29, 0, 0), auto = "y", p = U(0, 29, 0, 1) })
	if lo then rollBar(f, lo, hi, q) end
	return f
end
--- Полный разбор вещи: числа основы, врождённое, свойства по ступеням, сила, гнёзда, комплект, требования.
local function props(box, it)
	local n, last, seen = 0, nil, nil
	local function nx(): number
		n += 1
		return n
	end
	for i, e in Text.item(it, { char = State.char, sheet = State.sheet(), equip = State.char.equip }) do
		if e.k == "head" or e.k == "sub" and i <= 2 or e.k == "setpiece" then continue end
		if e.k == "line" then
			last = n > 0
			continue
		end
		if last then
			last = nil
			Comp.divider(box, { o = nx() })
		end
		if e.k == "big" then
			local f = Ui.frame(box, { s = U(1, 0, 0, 25), o = nx(), list = "x", gap = 8, ay = "b" })
			Ui.text(f, e.v, { size = 23, font = "black", o = 1 })
			Ui.text(f, e.t, { size = 12, color = "dim", o = 2 })
		elseif e.k == "affix" and e.index then
			-- составное свойство приходит двумя строками, показываем одной
			if e.index ~= seen then
				seen = e.index
				affRow(box, nx(), it, e.index)
			end
		elseif e.k == "stat" or e.k == "affix" then
			local lo, hi = string.match(e.range or "", "%[(.-)–(.-)%]")
			local f = plainRow(box, nx(), e.t, Theme.color(e.c), nil)
			if lo then
				f:FindFirstChildOfClass("TextLabel").Size = U(1, -90, 0, 0)
				Ui.text(f, lo .. "–" .. hi, { size = 11, color = "faint", s = U(0, 58, 0, 14), a = "tr", x = "r" })
				local bar = Ui.frame(f, { s = U(0, 44, 0, 3), a = "tr", p = U(1, 0, 0, 15), bg = "07080c", corner = 1 })
				Ui.frame(bar, { s = U(math.max(0.06, e.q or 0), 0, 1, 0), bg = if (e.q or 0) > 0.85 then "goldHi" elseif (e.q or 0) > 0.45 then "gold" else "faint", corner = 1 })
			end
		elseif e.k == "gem" then
			local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = nx(), min = V2(0, 22) })
			if e.gem then Slot.icon(f, e.gem, { s = U(0, 22, 0, 22) }) else Ui.frame(f, { s = U(0, 12, 0, 12), p = U(0, 5, 0, 5), corner = 6, bg = "07080c", stroke = { "goldDim", 1.5 } }) end
			Ui.text(f, e.t, { size = 13, color = e.c, wrap = true, s = U(1, -29, 0, 0), auto = "y", p = U(0, 29, 0, 3) })
		elseif e.k == "power" then Ui.text(box, "◆ " .. e.t, { size = 14, font = "head", color = e.c, wrap = true, o = nx() })
		elseif e.k == "flavor" then Ui.text(box, "«" .. e.t .. "»", { size = 12, font = "lore", color = e.c, wrap = true, o = nx() })
		elseif e.k == "set" then Ui.text(box, e.t, { size = 14, font = "head", color = e.c, o = nx() })
		else Ui.text(box, e.t, { size = if e.k == "req" or e.k == "sub" then 12 else 13, color = e.c, wrap = true, o = nx() }) end
	end
end

---------------------------------------------------------------- середина: вещь
local function newMid(cx, parent, o)
	local w, small = cx.w, cx.small
	local W, H, pd = o.w, o.h, if cx.small then 7 else 10
	local card = Comp.card(parent, { s = U(0, W, 0, H), p = o.p })
	local right = if small then 38 else 0
	local name = Ui.text(card, "", { size = if small then 14 else 18, font = "title", s = U(1, -pd * 2 - right, 0, 22), p = U(0, pd, 0, if small then 4 else 8), trunc = true })
	local sub = Ui.text(card, "", { size = 12, color = "dim", s = U(1, -pd * 2 - right, 0, 16), p = U(0, pd, 0, if small then 24 else 31), trunc = true })
	local y = if small then 44 else 54
	local sh = math.floor(if small then H * 0.4 else math.clamp(H * 0.43, 190, 320))
	local stage = newStage(card, w, { w = W - pd * 2, h = sh, p = U(0, pd, 0, y), low = 34 })
	cx.stage = stage
	local strip = Ui.frame(stage.frame, { s = U(1, 0, 0, 34), a = "b", p = U(0.5, 0, 1, -6), list = "x", gap = 8, ax = "c", z = 6 })
	local try = Comp.tag(stage.frame, L("Preview", "Примерка"), "good", { a = "t", p = U(0.5, 0, 0, 7), z = 6 })
	local eye
	eye = Comp.iconButton(stage.frame, "hero", { n = 30, kind = "ghost", p = U(0, 5, 0, 5), z = 7 }, function()
		w.mem.hero = not w.mem.hero
		cx.mid.draw()
	end)
	Tip.text(eye, function() return if w.mem.hero then { L("The item alone", "Только вещь") } else { L("On the hero", "На герое"), L("How it looks when worn, with the stones and the new appearance", "Как это смотрится на тебе — с камнями и новым обликом") } end)
	if small then
		Comp.iconButton(card, "swap", { n = 34, a = "tr", p = U(1, -5, 0, 5), tip = L("Another item", "Другая вещь") }, function()
			cx.picking = true
			cx.arrange()
		end)
	end
	local info = Ui.text(card, "", { size = 12, color = "faint", s = U(1, -pd * 2, 0, 16), p = U(0, pd, 0, y + sh + 5), trunc = true })
	local top = y + sh + 24
	local area = Comp.scroll(card, { s = U(1, -pd * 2 + 5, 1, -top - 6), p = U(0, pd, 0, top), gap = 4, pad = 0 })
	local api: any = { card = card }
	local shown
	function api.draw()
		local it = cx.item
		Ui.clear(strip)
		if w.mem.tab == "runes" then return api.rune(w.mem.rune) end
		eye.Visible = it ~= nil and Items.base(it).slot ~= "jewel"
		try.Visible = cx.show ~= nil
		if not it then
			name.Text, sub.Text, info.Text = L("No item", "Вещи нет"), "", ""
			stage.show(nil)
			Ui.clear(area)
			shown = nil
			return
		end
		local b, rar = Items.base(it), Balance.RARITY[it.r]
		name.Text, name.TextColor3 = Items.name(it), Theme.color(rar.color)
		sub.Text = Loc.t(rar.name) .. " · " .. Text.kind(b) .. " · " .. L("item level ", "уровень вещи ") .. it.il
		stage.show(cx.show or it)
		local hero = w.mem.hero and b.slot ~= "jewel"
		if hero then
			local look = { c = State.char.class }
			for slot, q in dressed(cx.ref, cx.show or it) do look[slot] = Items.look(q) end
			stage.hero(look)
		else stage.hero(nil) end
		local max = if b.slot == "jewel" then 0 else Items.maxSockets(it)
		for i = 1, math.max(max, it.s and #it.s or 0) do
			local id = it.s and it.s[i]
			local show = cx.show and cx.show.s and cx.show.s[i] or id
			local g = show and Items.parseGem(show)
			local on = w.mem.tab == "gems" and w.mem.sub == "set" and w.mem.sock == i and id ~= nil
			local s = Ui.press(strip, { s = U(0, 32, 0, 32), o = i, bg = "07080c", tr = if id then 0.15 else 0.6, corner = 16, stroke = { if on then "goldHi" elseif g then g.color else "goldDim", if on then 2.5 else 1.5, if id then 0 else 0.6 } }, function()
				if id then w.mem.sock = i end
				w.mem.sub = "set"
				cx.go("gems")
			end)
			if g then Slot.icon(s, show, { s = U(0, 27, 0, 27), a = "c" }) else Comp.icon(s, if id then "socket" else "socket_add", { size = 15, color = "goldDim", a = "c", tr = if id then 0.2 else 0.5 }) end
			Tip.text(s, function()
				if not id then return { L("Room for a socket", "Место под гнездо"), L("A Jeweller's Drill opens it", "Откроет его Сверло ювелира") } end
				local q, cut = Items.parseGem(id)
				if not q then return { L("Empty socket", "Пустое гнездо"), L("Press to choose a gem", "Нажми, чтобы выбрать камень") } end
				local m = Items.gemMod(b, q, cut)
				return { Text.gemName(id), Text.stat(m[1], m[2]), q.color }
			end)
		end
		if it.u then info.Text = L("Unique: the properties are fixed, only the numbers vary", "Уникальная вещь: свойства постоянны, меняются лишь числа")
		else
			local p, s = counts(it)
			info.Text = L(`Properties {#it.a}/{Items.maxAffixes(it.r)} · prefixes {p}/3 · suffixes {s}/3`, `Свойства {#it.a}/{Items.maxAffixes(it.r)} · приставки {p}/3 · окончания {s}/3`)
		end
		if shown ~= it or api.stamp ~= lookKey(it) then area.CanvasPosition = V2(0, 0) end
		shown, api.stamp = it, lookKey(it)
		Ui.clear(area)
		props(area, it)
	end
	function api.rune(id: string?)
		eye.Visible, try.Visible = false, false
		stage.hero(nil)
		stage.show(id)
		Ui.clear(area)
		shown = nil
		if not id then
			name.Text, sub.Text, info.Text = L("No runes yet", "Рун пока нет"), "", ""
			return
		end
		local t, c = Text.stack(id)
		name.Text, name.TextColor3 = t, Theme.color(c)
		sub.Text = L("Socketed into a skill", "Вставляется в умение")
		info.Text = L("In the bag: ", "В сумке: ") .. State.have(id)
		cx.runeText(area, id)
	end
	return api
end

---------------------------------------------------------------- низ раздела: цена и кнопка
--[[ o = { cost, text, icon, kind, off, run(кнопка), service — у кого, w }. Возвращает занятую высоту и кнопку.
Кнопка выключена, пока ждём ответа, не хватает цены или нужного жителя нет рядом. ]]
local function footer(cx, box, o)
	local small = cx.small
	local h = if small then 38 elseif o.cost then 78 else 44
	local f = Ui.frame(box, { s = U(1, 0, 0, h), a = "bl" })
	local enough, far = true, o.service ~= nil and near(o.service) == nil
	if o.cost then
		local _, ok = Comp.cost(f, o.cost, if small then { a = "l" } else { a = "t" })
		enough = ok
	end
	local b
	b = Comp.button(f, o.text, { s = if small then U(0, o.w or 230, 1, 0) else U(1, 0, 0, 42), a = "br", kind = o.kind or "gold", icon = o.icon, size = if small then 14 else 16, isize = 20 }, function() o.run(b) end)
	Comp.enable(b, not o.off and enough and not far and not cx.busy)
	if far then
		sendTo(box, o.service, { a = "bl", p = U(0, 0, 1, -h - 7) })
		h += 41
	end
	return h + 8, b
end
--- Запрос: пока сервер не ответил, окно не принимает новых нажатий и не перерисовывается.
local function run(cx, btn, fn)
	if cx.busy then return end
	cx.busy = true
	Comp.enable(btn, false)
	task.spawn(function()
		Ctl.guard("Ремесло", fn)
		cx.busy = false
		cx.refresh()
	end)
end
--- Две части раздела: на телефоне рядом, на большом экране друг под другом. Возвращает рамки со списками и ширину первой.
local function halves(cx, box, W: number, H: number, k: number?)
	if cx.small then
		local a = math.floor((W - 12) * (k or 0.5))
		local l = Comp.scroll(box, { s = U(0, a + 4, 0, H), gap = 7, pad = 0 })
		return l, Comp.scroll(box, { s = U(0, W - 12 - a, 0, H), p = U(0, a + 12, 0, 0), gap = 7, pad = 0 }), a
	end
	local l = Comp.scroll(box, { s = U(1, 5, 0, H), gap = 10, pad = 0 })
	return list(l, 1, 9), list(l, 2, 9), W
end

---------------------------------------------------------------- улучшение
local MILE = { [7] = { "The weapon begins to glow", "Оружие начинает светиться" }, [10] = { "Sparks run over it", "По вещи бегут искры" }, [13] = { "The glow turns bright", "Сияние становится ярким" }, [15] = { "It burns with a flame of its own", "Вещь горит собственным пламенем" } }
local function mile(it, i: number): string?
	local b = Items.base(it)
	local q = MILE[i]
	if not q or not (b.cat == "weapon" or b.cat == "offhand") and (i ~= 10 or b.slot == "ring" or b.slot == "belt") then return nil end
	return L(q[1], q[2])
end
local function drawUp(cx, box, W: number, H: number)
	local it, small = cx.item, cx.small
	local b, up = Items.base(it), it.up or 0
	local new = Util.copy(it)
	new.up = up + 1
	local grow = if up < Balance.UPGRADE_MAX and b.slot ~= "jewel" then growth(it, new) else {}
	local why
	if b.slot == "jewel" then why = L("Tree jewels are not upgraded: only orbs change them.", "Самоцветы древа не улучшают: их меняют только сферы.")
	elseif it.c then why = L("Corrupted by the Abyss: this item can no longer be upgraded.", "Осквернено Бездной: улучшить эту вещь уже нельзя.")
	elseif up >= Balance.UPGRADE_MAX then why = L("This is the limit. Nothing in the world is forged better.", "Это предел. Лучше не куют нигде на свете.")
	elseif #grow == 0 then why = L("This item has no damage or defence of its own, so upgrading gives it nothing. Save the scrap for weapons and armour.", "У этой вещи нет своего урона и защиты, и улучшение ничего ей не даст. Прибереги лом для оружия и доспехов.") end
	local low = 0
	if not why then
		local gold, bag = Costs.up(it)
		low = footer(cx, box, { cost = { gold = gold, bag = bag }, text = L("Upgrade to +", "Улучшить до +") .. up + 1, icon = "anvil", service = "smith", run = function(btn)
			run(cx, btn, function()
				local ok, r = Ctl.ask("Craft.upgrade", cx.ref)
				if not ok then return end
				if r.ok then
					sound("up_ok")
					cx.stage.burst("goldHi", true, "+" .. r.item.up)
				else
					sound(if up >= Costs.UP_DROP then "up_break" else "up_fail")
					cx.stage.burst("bad", false, L("Failed", "Неудача"))
				end
			end)
		end })
	end
	local A, B = halves(cx, box, W, H - low, 0.52)
	local t = Ui.frame(A, { s = U(1, 0, 0, if small then 38 else 54), list = "x", gap = 14, ax = "c", o = 1 })
	Ui.text(t, "+" .. up, { size = if small then 24 else 32, font = "black", color = if why and up > 0 then "goldHi" else "dim", o = 1 })
	if not why then
		Comp.icon(t, "chev_right", { size = 22, color = "gold", o = 2 })
		Ui.text(t, "+" .. up + 1, { size = if small then 32 else 44, font = "black", color = "goldHi", o = 3 })
	end
	local tr = Ui.frame(A, { s = U(1, -8, 0, 30), o = 2, list = "x", gap = 3 })
	for i = 1, Balance.UPGRADE_MAX do
		local c = Ui.frame(tr, { s = U(0, 8, 1, 0), grow = 1, o = i, active = true })
		local on, nxt = i <= up, i == up + 1
		local p = Ui.frame(c, { s = U(1, 0, 0, if nxt then 13 else 9), p = U(0, 0, 0, 8), a = V2(0, 0.5), bg = if on then "ffffff" elseif nxt then "4a3a20" else "0b0d14", corner = 3, stroke = { if nxt then "goldHi" elseif on then "gold" else "line", 1 } })
		if on then Ui.grad(p, { "f4d79a", "a8793a" }, 90) end
		local ml = mile(it, i)
		if ml then Comp.icon(c, "sparkle", { size = 13, color = if on then "3a2a14" else "gold", a = "c", p = U(0.5, 0, 0, 8), z = 3 }) end
		Ui.text(c, tostring(i), { size = 11, font = if ml then "bold" else "body", color = if on then "goldHi" elseif ml then "gold" else "faint", s = U(1, 4, 0, 13), p = U(0, -2, 0, 17), x = "c" })
		Tip.text(c, function()
			return { "+" .. i, L("Base numbers of the item: ", "Числа самой вещи: ") .. "+" .. Format.num((Balance.upgradeMult(i) - 1) * 100, 0) .. "%\n" .. L("Chance of this step: ", "Шанс этой ступени: ") .. Format.num(Costs.upChance({ up = i - 1 }) * 100, 0) .. "%" .. (if ml then "\n" .. ml else "") }
		end)
	end
	if why then
		note(A, "info", why, "warn", 3)
		return
	end
	local g = well(A, L("The item will gain", "Что вырастет"), 3)
	for i, q in grow do change(g, q, i) end
	for i = up + 1, Balance.UPGRADE_MAX do
		local ml = mile(it, i)
		if ml then
			note(A, "sparkle", `+{i}: ` .. ml, "goldDim", 4)
			break
		end
	end
	diffBox(cx, B, heroList(cx, it, new), 1, if small then 3 else 5)
	local ch = Costs.upChance(it)
	local c = well(B, nil, 2)
	Comp.stat(c, L("Chance of success", "Шанс успеха"), math.floor(ch * 100 + 0.5) .. "%", { size = 14, color = if ch >= 0.85 then "good" elseif ch >= 0.5 then "warn" else "bad", o = 1, s = U(1, 0, 0, 20), nc = "text" })
	Comp.bar(c, { s = U(1, 0, 0, 9), c1 = if ch >= 0.85 then "8fe090" elseif ch >= 0.5 then "ffcf7a" else "ff8a70", c2 = if ch >= 0.85 then "3f8a4a" elseif ch >= 0.5 then "b07a30" else "a03428", o = 2 }).set(ch, nil, true)
	if ch < 1 then
		local pity = "+" .. Format.num(Costs.UP_PITY * 100, 0) .. "%"
		if up >= Costs.UP_DROP then note(c, "warn", L(`Failure takes one step away. The next chance grows by {pity}.`, `Неудача отнимет одну ступень. Зато следующий шанс вырастет: {pity}.`), "ff9a8a", 3)
		else note(c, "shield", L(`Failure does not harm the item, and the next chance grows by {pity}.`, `Неудача вещь не портит, а следующий шанс вырастет: {pity}.`), "dim", 3) end
		if (it.pf or 0) > 0 then note(c, "up", L("Failures in a row: ", "Неудач подряд: ") .. it.pf .. L(". The chance above already counts them.", ". В шансе выше это уже учтено."), "good", 4) end
	else note(c, "check", L("Cannot fail at this step.", "На этой ступени осечек не бывает."), "good", 3) end
end

---------------------------------------------------------------- сферы
local ORBS = { "orb_quality", "orb_socket", "orb_spark", "orb_shift", "orb_rise", "orb_chaos", "orb_crown", "orb_exalt", "orb_null", "orb_divine", "orb_scour", "orb_lock", "orb_corrupt" }
local PLAIN = { quality = true, socket = true, seal = true } -- свойств не меняют: сравнение «было — стало» не нужно
local HARSH = { alter = true, chaos = true, annul = true, scour = true, divine = true, corrupt = true }
local FATE = {
	gift = { "gift", "d79bff", "A gift: a property never found on ordinary items", "Дар: свойство, каких не бывает на обычных вещах" }, socket = { "socket_add", "9ff0c8", "One more socket, above the limit", "Ещё одно гнездо сверх предела" },
	perfect = { "star", "ffd86a", "Every property reaches its maximum", "Все свойства достигнут предела" }, power = { "up", "7fd884", "+2 to the upgrade", "+2 к улучшению" },
	curse = { "corrupt", "ff6b5a", "A curse: properties are shuffled, −2 to the upgrade", "Проклятие: свойства перемешаются, улучшение −2" }, none = { "minus", "a3a3b2", "Nothing will happen", "Ничего не произойдёт" },
}
--- Годится ли сфера вещи: да | нет, почему. Те же правила, что на сервере.
local function orbFits(act: string, it): (boolean, string?)
	local r, jewel, n = it.r, Items.base(it).slot == "jewel", #it.a
	local uq = L("Not for unique items", "Не для уникальных вещей")
	if it.c then return false, L("Corrupted: cannot be changed", "Осквернено: не изменить") end
	if act == "transmute" then if r ~= 1 then return false, L("For a Common item", "Для обычной вещи") end
	elseif act == "alter" or act == "regal" then if r ~= 2 then return false, L("For an Uncommon item", "Для необычной вещи") end
	elseif act == "chaos" then
		if it.u then return false, uq end
		if r < 3 then return false, L("For a Rare item or better", "Для редкой вещи и лучше") end
	elseif act == "crown" then
		if it.u then return false, uq end
		if r ~= 3 then return false, L("For a Rare item", "Для редкой вещи") end
	elseif act == "exalt" then
		if it.u then return false, uq end
		if r < 2 then return false, L("For an Uncommon item or better", "Для необычной вещи и лучше") end
		if n >= Items.maxAffixes(r) then return false, L("No room for a property", "Нет места для свойства") end
	elseif act == "annul" then if n - (if it.sl then 1 else 0) <= 0 then return false, L("Nothing to remove", "Нечего убирать") end
	elseif act == "divine" then if n == 0 and not it.ur and not it.lp then return false, L("No properties to reroll", "Нет свойств, нечего менять") end
	elseif act == "socket" then
		if jewel or Items.maxSockets(it) == 0 then return false, L("This item has no sockets", "Здесь гнёзд не бывает") end
		if (it.s and #it.s or 0) >= Items.maxSockets(it) then return false, L("All sockets are open", "Все гнёзда открыты") end
	elseif act == "scour" then
		if it.u or it.st then return false, L("Not for uniques and sets", "Не для уникальных и комплектов") end
		if r < 2 then return false, L("It is Common already", "Вещь и так обычная") end
	elseif act == "quality" then
		if jewel then return false, L("Not for tree jewels", "Не для самоцветов древа") end
		if (it.q or 0) >= Balance.QUALITY_MAX then return false, L("Quality is at its limit", "Качество уже предельное") end
		local q = Util.copy(it)
		q.q = Balance.QUALITY_MAX
		if #growth(it, q) == 0 then return false, L("Gives nothing to this item", "Этой вещи ничего не даст") end
	elseif act == "seal" then
		if n == 0 then return false, L("No properties to seal", "Нет свойств под печать") end
		if it.sl then return false, L("The seal is already set", "Печать уже стоит") end
	end
	return true, nil
end
--- Что будет именно с этой вещью: { {значок, текст, цвет}, … }
local function orbSay(it, act: string)
	local out = {}
	local function add(icon: string, t: string, c: string?) table.insert(out, { icon, t, c or "dim" }) end
	local n = #it.a
	local function range(r: number): string
		local a, b = Balance.RARITY[r].affixes[1], Balance.RARITY[r].affixes[2]
		if it.st then a, b = math.max(2, a - 2), math.max(2, b - 2) end
		return if a == b then tostring(a) else a .. "–" .. b
	end
	if act == "transmute" then add("up", L("New properties: ", "Новых свойств: ") .. range(2), "good")
	elseif act == "alter" or act == "chaos" then add("reroll", L(`{n} old properties disappear, {range(it.r)} new ones take their place`, `Прежние свойства ({n}) исчезнут, вместо них выпадет новых: {range(it.r)}`), "warn")
	elseif act == "regal" or act == "crown" then add("up", L("The old properties stay, one more is added", "Прежние свойства останутся, добавится ещё одно"), "good")
	elseif act == "exalt" then
		local p, s = counts(it)
		add("plus", L(`One more property. Room left: prefixes {3 - p}, suffixes {3 - s}`, `Добавится одно свойство. Свободно приставок {3 - p}, окончаний {3 - s}`), "good")
	elseif act == "annul" then add("minus", L(`One of {n} disappears, the choice is random: 1 in {n}`, `Исчезнет одно свойство из {n}, какое — решит случай`), "warn")
	elseif act == "divine" then
		local sum, k = 0, 0
		for _, a in it.a do sum += a[3] k += 1 end
		for _, v in it.ur or {} do sum += v k += 1 end
		add("reroll", L("The properties stay, their numbers are rolled anew within the tier", "Свойства останутся, а числа выпадут заново в пределах ступени"))
		if k > 0 then add("dice", L("Luck of the current rolls: ", "Удачность нынешних бросков: ") .. math.floor(sum / k * 100 + 0.5) .. "%", if sum / k > 0.6 then "warn" else "good") end
	elseif act == "scour" then add("minus", L("The item becomes Common, without properties", "Вещь станет обычной, без свойств"), "warn")
	elseif act == "quality" then
		local q = it.q or 0
		local to = math.min(Balance.QUALITY_MAX, q + math.max(1, 6 - it.r))
		add("quality", L(`Quality {q}% → {to}%, up to {Balance.QUALITY_MAX}%. The rarer the item, the smaller the step`, `Качество {q}% → {to}%, предел {Balance.QUALITY_MAX}%. Чем реже вещь, тем меньше шаг`), "good")
		local new = Util.copy(it)
		new.q = to
		for i, g in growth(it, new) do if i <= 3 then add("up", g[1] .. ": " .. g[2] .. " → " .. g[3], "good") end end
	elseif act == "socket" then add("socket_add", L(`Sockets: {it.s and #it.s or 0} → {(it.s and #it.s or 0) + 1}, up to {Items.maxSockets(it)}`, `Гнёзд: {it.s and #it.s or 0} → {(it.s and #it.s or 0) + 1}, предел {Items.maxSockets(it)}`), "good") end
	if it.sl and HARSH[act] and act ~= "corrupt" then add("sealed", L("The sealed property survives, the seal burns out", "Свойство под сургучом уцелеет, печать сгорит"), "ff9a8a") end
	if not PLAIN[act] and act ~= "corrupt" then add("check", L("Sockets, gems and the upgrade stay", "Гнёзда, камни и улучшение останутся")) end
	return out
end
local function useOrb(cx, btn, id: string)
	local d = Data.materials[id]
	local act, old = d.act, Util.copy(cx.item)
	local arg = if act == "seal" then cx.seal else nil
	local function go()
		run(cx, btn, function()
			local ok, r = Ctl.ask("Craft.orb", id, cx.ref, arg)
			if not ok then return end
			cx.seal = nil
			sound("craft")
			local bad = r.res == "curse" or r.res == "none"
			if not PLAIN[act] then cx.res = { orb = id, old = old, new = Util.copy(r.item), res = r.res } end
			cx.stage.burst(if bad then "bad" else d.color, not bad, if act == "quality" then "+" .. (r.item.q - (old.q or 0)) .. "%" else nil)
		end)
	end
	if act == "corrupt" then
		Comp.confirm(Loc.t(d.name), L("The Abyss answers once. After that the item cannot be changed by orbs or upgraded.", "Бездна отвечает один раз. После этого вещь не изменить сферами и не улучшить."), { yes = L("Give it to the Abyss", "Отдать Бездне"), kind = "red", w = 460 }, go)
	elseif cx.item.lk and HARSH[act] then
		Comp.confirm(L("The item is locked", "Вещь на замке"), L("You locked it for a reason. Change it anyway?", "Ты запер её не просто так. Всё равно изменить?"), { yes = L("Change", "Изменить"), kind = "red" }, go)
	else go() end
end

--- Строки вещи для сравнения: ключ, текст, число, ступень.
local function rowsOf(it)
	local out, k = {}, 0
	Items.each(it, function(st, v, src, _, _, tier, index)
		k += 1
		if src == "a" then table.insert(out, { key = it.a[index][1] .. st, t = Text.stat(st, v), v = v, tier = tier })
		elseif src == "im" or src == "u" then table.insert(out, { key = src .. k, t = Text.stat(st, v), v = v, fixed = true })
		elseif src == "e" then table.insert(out, { key = "e", t = Text.stat(st, v), v = v, gift = true }) end
	end)
	local p, v = Items.power(it)
	if p then table.insert(out, { key = "p", t = Loc.t(p.name) .. ": " .. Text.power(p, v), v = v, fixed = true }) end
	return out
end
local function drawSide(parent, it, other, fresh: boolean, o)
	local f = Comp.well(parent, o)
	Ui.stroke(f, if fresh then "gold" else "line", 1, if fresh then 0.3 else 0)
	local box = Comp.scroll(f, { s = U(1, -12, 1, -12), p = U(0, 8, 0, 7), gap = 5, pad = 0 })
	local rar = Balance.RARITY[it.r]
	Ui.text(box, if fresh then L("NOW", "СТАЛО") else L("BEFORE", "БЫЛО"), { size = 12, font = "black", color = if fresh then "good" else "faint", o = 1 })
	Ui.text(box, Items.name(it), { size = 14, font = "head", color = rar.color, wrap = true, o = 2 })
	Ui.text(box, Loc.t(rar.name), { size = 12, color = if other.r ~= it.r and fresh then rar.color else "dim", o = 3 })
	Comp.divider(box, { o = 4 })
	local was, any = {}, false
	for _, q in rowsOf(other) do was[q.key] = q end
	for i, q in rowsOf(it) do
		local p = was[q.key]
		local same = p ~= nil and p.v == q.v and p.tier == q.tier
		if q.fixed and same then continue end
		any = true
		local r = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = 10 + i, min = V2(0, 18) })
		if q.tier then chip(r, q.tier) else Comp.icon(r, if q.gift then "gift" else "dot", { size = 14, color = if q.gift then "d79bff" else "ffcf8a", p = U(0, 4, 0, 2) }) end
		local c, t = "dim", q.t
		if not p then
			c = if q.gift then "d79bff" elseif fresh then "good" else "ff8a7a"
			if not fresh then t = "<s>" .. t .. "</s>" end
		elseif not same and fresh then
			c = if q.v > p.v or q.v == p.v and (q.tier or 0) > (p.tier or 0) then "good" else "ff8a7a"
			t = t .. (if q.v > p.v then "  ▲" elseif q.v < p.v then "  ▼" else "")
		elseif not same then c = "text" end
		Ui.text(r, t, { size = 13, color = c, wrap = true, rich = true, s = U(1, -30, 0, 0), auto = "y", p = U(0, 28, 0, 1) })
	end
	if not any then Ui.text(box, L("No properties", "Свойств нет"), { size = 13, color = "faint", o = 10 }) end
	local function extra(icon: string, name: string, a: number, b: number, order: number)
		if a ~= b then note(box, icon, name .. (if icon == "up" then "+" else "") .. a, if not fresh then "dim" elseif a > b then "good" else "ff8a7a", order) end
	end
	extra("up", L("Upgrade: ", "Улучшение: "), it.up or 0, other.up or 0, 60)
	extra("socket", L("Sockets: ", "Гнёзд: "), it.s and #it.s or 0, other.s and #other.s or 0, 61)
end
local function drawResult(cx, box, W: number, H: number)
	local r, small = cx.res, cx.small
	local d = Data.materials[r.orb]
	local have = State.have(r.orb)
	local fits = orbFits(d.act, cx.item)
	local bw = (W - 10) / 2
	local foot = Ui.frame(box, { s = U(1, 0, 0, if small then 38 else 42), a = "bl" })
	Comp.button(foot, L("Back to orbs", "К сферам"), { s = U(0, bw, 1, 0), icon = "prev", size = 14 }, function()
		cx.res = nil
		cx.refresh()
	end)
	local again
	again = Comp.button(foot, if have > 0 then L("Once more", "Ещё раз") .. `  ·  {have}` else L("No more orbs", "Сферы кончились"), { s = U(0, bw, 1, 0), a = "tr", kind = "gold", icon = d.icon, size = 14 }, function() useOrb(cx, again, r.orb) end)
	Comp.enable(again, fits and have > 0 and not cx.busy)
	-- шапка: чем закончилось
	local hd = Ui.frame(box, { s = U(1, 0, 0, if small then 34 else 46), bg = d.color, tr = 0.86, corner = 6 })
	Ui.grad(hd, nil, 0, { 0, 0.9 })
	Slot.icon(hd, r.orb, { s = U(0, if small then 32 else 42, 1, -2), p = U(0, 4, 0, 1) })
	local fate = r.res and FATE[r.res]
	Ui.text(hd, Loc.t(d.name), { size = if small then 14 else 16, font = "head", color = d.color, s = U(1, -60, 0, 18), p = U(0, if small then 42 else 54, 0, if small then 1 else 5), trunc = true })
	Ui.text(hd, if fate then L(fate[3], fate[4]) else Loc.t(d.desc), { size = 12, color = if fate then fate[2] else "dim", s = U(1, -60, 0, 15), p = U(0, if small then 42 else 54, 0, if small then 18 else 25), trunc = true })
	local y = if small then 40 else 56
	local diff = heroList(cx, r.old, r.new)
	local low = (if small then 38 else 42) + 8
	local dh = 0
	if #diff > 0 then
		dh = if small then 22 else 26 + math.min(#diff, 5) * 21 + 14
		if small then
			local t = {}
			for i, q in diff do if i <= 4 then table.insert(t, Theme.rich(q[1], "dim") .. " " .. Theme.rich(diffText(q), if q[2] > 0 then "good" else "bad", true)) end end
			Ui.text(box, table.concat(t, "   "), { size = 12, rich = true, s = U(1, 0, 0, 18), a = "bl", p = U(0, 0, 1, -low), trunc = true })
		else
			local f = Ui.frame(box, { s = U(1, 0, 0, dh), a = "bl", p = U(0, 0, 1, -low), list = "y", ay = "b" })
			diffBox(cx, f, diff, 1, 5)
		end
		dh += 6
	end
	local ch = H - y - low - dh
	drawSide(box, r.old, r.new, false, { s = U(0, bw, 0, ch), p = U(0, 0, 0, y) })
	drawSide(box, r.new, r.old, true, { s = U(0, bw, 0, ch), p = U(0, bw + 10, 0, y) })
end

local function drawOrbs(cx, box, W: number, H: number)
	if cx.res then return drawResult(cx, box, W, H) end
	local m, it, small = cx.w.mem, cx.item, cx.small
	if not m.orb or not table.find(ORBS, m.orb) then
		for _, id in ORBS do
			if State.have(id) > 0 and orbFits(Data.materials[id].act, it) then
				m.orb = id
				break
			end
		end
		m.orb = m.orb or ORBS[1]
	end
	local cur = m.orb
	local d = Data.materials[cur]
	local fits, why = orbFits(d.act, it)
	local have = State.have(cur)
	local low = footer(cx, box, { text = L("Use", "Применить") .. (if have > 0 then L("  ·  have ", "  ·  есть ") .. have else ""), icon = d.icon, off = not fits or have < 1 or d.act == "seal" and not cx.seal, kind = if d.act == "corrupt" then "red" else "gold", run = function(btn) useOrb(cx, btn, cur) end })
	-- список сфер
	local cols = if small then 5 else 2
	local gw = if small then math.floor((W - 12) * 0.44) else W
	local cw = math.floor((gw - (cols - 1) * 6) / cols)
	local ch = if small then math.min(cw, (H - 12) // 3) else math.clamp(math.floor((H - low - 196) / 7) - 6, 36, 50)
	local gr = Ui.frame(box, { s = U(0, gw, 0, 0), auto = "y", grid = { cw, ch, 6, cols } })
	if gr:FindFirstChildOfClass("UIGridLayout") then gr:FindFirstChildOfClass("UIGridLayout").CellSize = U(0, cw, 0, ch) end
	for i, id in ORBS do
		local q = Data.materials[id]
		local n, ok, no = State.have(id), orbFits(q.act, it)
		local on = id == cur
		local f = Ui.press(gr, { o = i }, function()
			m.orb = id
			cx.seal = nil
			cx.refresh()
		end)
		Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = if on then "2c3450" else "131722", corner = 6, stroke = { if on then "goldHi" elseif ok and n > 0 then q.color else "line", if on then 2 else 1, if on then 0 else 0.45 }, z = 0 })
		local ic = Slot.icon(f, id, if small then { s = U(1, -8, 1, -8), a = "c", z = 2 } else { s = U(0, ch - 6, 0, ch - 6), p = U(0, 5, 0.5, 0), a = V2(0, 0.5), z = 2 })
		ic.ImageTransparency = if n < 1 then 0.65 elseif not ok then 0.35 else 0
		if small then
			Ui.text(f, Format.short(n), { size = 11, font = "black", edge = "000000", color = if n > 0 then "text" else "bad", s = U(1, -5, 0, 14), a = "br", p = U(1, -4, 1, -2), x = "r", z = 5 })
			if ok and n > 0 then Ui.frame(f, { s = U(0, 7, 0, 7), corner = 4, bg = "good", p = U(0, 4, 0, 4), z = 5 }) end
		else
			Ui.text(f, Loc.t(q.name), { size = 13, font = "bold", color = if n > 0 then "text" else "faint", s = U(1, -ch - 46, 0, 16), p = U(0, ch + 4, 0.5, -17), trunc = true, z = 3 })
			Ui.text(f, if ok then L("Fits", "Подходит") else no, { size = 11, color = if ok then "good" else "faint", s = U(1, -ch - 12, 0, 15), p = U(0, ch + 4, 0.5, 1), trunc = true, z = 3 })
			Ui.text(f, "×" .. Format.short(n), { size = 13, font = "black", color = if n > 0 then "goldHi" else "faint", s = U(0, 44, 0, 16), a = "tr", p = U(1, -8, 0.5, -17), x = "r", z = 3 })
		end
		Tip.stack(f, id)
	end
	-- что произойдёт
	local gh = math.ceil(#ORBS / cols) * (ch + 6) + 4
	local info = Comp.well(box, { s = if small then U(0, W - 12 - gw, 0, H - low) else U(1, 0, 0, H - low - gh), p = if small then U(0, gw + 12, 0, 0) else U(0, 0, 0, gh) })
	local bx = remember(cx, "orb", Comp.scroll(info, { s = U(1, -14, 1, -12), p = U(0, 10, 0, 7), gap = 6, pad = 0 }))
	Ui.text(bx, Loc.t(d.name), { size = 16, font = "head", color = d.color, o = 1 })
	Ui.text(bx, Loc.t(d.desc) .. ".", { size = 13, wrap = true, o = 2 })
	if not fits then note(bx, "warn", why .. ".", "warn", 3)
	else for i, q in orbSay(it, d.act) do note(bx, q[1], q[2] .. ".", q[3], 10 + i) end end
	if have < 1 then note(bx, "info", L(`You have none. They drop from enemies and chests from level {d.lvl or 1}.`, `Таких сфер у тебя нет. Падают с врагов и из сундуков с {d.lvl or 1} уровня.`), "dim", 4) end
	if fits and d.act == "seal" then
		note(bx, "sealed", L("Choose a property. It will outlive one change: Turmoil, Shifting, Null, Divine or Cleansing.", "Выбери свойство. Оно переживёт одну переделку: смуту, перемены, забвение, очищение или божественную сферу."), "ff9a8a", 30)
		for i, a in it.a do
			local q = Data.affixes[a[1]]
			if not q then continue end
			local b = Ui.press(bx, { name = "seal" .. i, s = U(1, 0, 0, 26), o = 30 + i, bg = if cx.seal == i then "4a2424" else "171b27", corner = 5, stroke = { if cx.seal == i then "ff7a6a" else "line", 1 } }, function()
				cx.seal = i
				cx.refresh()
			end)
			local c = chip(b, a[2])
			c.Position = U(0, 6, 0, 5)
			Ui.text(b, Text.stat(q.stats[1], (Items.affixValue(a))), { size = 13, color = if cx.seal == i then "text" else "8fb4ff", s = U(1, -42, 1, 0), p = U(0, 36, 0, 0), trunc = true })
		end
	elseif fits and d.act == "corrupt" then
		local sum = {}
		for _, q in Costs.corrupt(it) do sum[q[1]] = (sum[q[1]] or 0) + q[2] end
		for i, k in { "gift", "socket", "perfect", "power", "none", "curse" } do
			if not sum[k] or sum[k] <= 0 then continue end
			local q = FATE[k]
			local f = note(bx, q[1], L(q[3], q[4]), q[2], 30 + i)
			f:FindFirstChildOfClass("TextLabel").Size = U(1, -70, 0, 0)
			Ui.text(f, math.floor(sum[k] * 100 + 0.5) .. "%", { size = 13, font = "bold", color = q[2], s = U(0, 42, 0, 16), a = "tr", x = "r" })
		end
	end
end

---------------------------------------------------------------- самоцветы: гнёзда
local GLOW = {
	ruby = { "tongues of flame", "языки пламени" }, sapphire = { "a frosty mist", "морозная дымка" }, topaz = { "crackling lightning", "треск молний" }, emerald = { "drops of venom", "капли яда" }, amethyst = { "the haze of the Void", "дымка Пустоты" },
	diamond = { "glints of light", "блики света" }, onyx = { "dark smoke", "тёмный дым" }, opal = { "a play of colours", "радужные переливы" }, moonstone = { "moonlight", "лунное сияние" }, amber = { "warm embers", "тёплые угольки" },
}
--- Как камень изменит вид вещи.
local function lookSay(it, id: string): string
	local b = Items.base(it)
	local g, cut = Items.parseGem(id)
	local fx = L(GLOW[g.id][1], GLOW[g.id][2])
	local arms = b.cat == "weapon" or b.cat == "offhand"
	local from = if arms then 2 elseif b.cat == "armour" then 6 else nil
	if not from then return L("The stone will be seen in the setting", "Камень будет виден в оправе") end
	if cut < from then return L("The stone will be seen on the item. From the cut ", "Камень будет виден на вещи. С огранки ") .. "«" .. Loc.t(Data.gemCuts[from]) .. "»" .. L(" it also gives ", " появятся ещё и ") .. fx end
	return L("The stone will be seen on the item, and around it: ", "Камень будет виден на вещи, а вокруг неё — ") .. fx .. (if arms and cut >= 5 then L(". The weapon itself will shine", ". Само оружие засветится") else "")
end
local function gemSet(cx, box, W: number, H: number)
	local m, it, small = cx.w.mem, cx.item, cx.small
	local b = Items.base(it)
	local s = it.s or {}
	local max = if b.slot == "jewel" then 0 else Items.maxSockets(it)
	if max == 0 and #s == 0 then
		Comp.empty(box, "socket", L("Such items have no sockets. Choose a weapon, armour or jewellery", "У таких вещей гнёзд не бывает. Выбери оружие, доспех или украшение"), { s = U(1, 0, 0, 220) })
		return
	end
	if not m.sock or s[m.sock] == nil then
		m.sock = 1
		for i, id in s do if id == "" then m.sock = i break end end
	end
	if m.gem and State.have(m.gem) < 1 then m.gem = nil end
	local free = near("jewel") ~= nil
	local pull = if free then 0 else Costs.pull(it)
	local cur = s[m.sock]
	local g, cut = Items.parseGem(m.gem or "")
	local low, new = nil, nil
	if g and cur ~= nil then
		new = Util.copy(it)
		new.s[m.sock] = m.gem
		cx.show = if cur ~= m.gem then new else nil
	end
	local need = if g then g.tiers[cut].lvl else 0
	local take = cur ~= nil and cur ~= "" and cur ~= m.gem
	low = footer(cx, box, {
		cost = if small and g and take then { gold = pull } else nil, icon = "socket_gem", kind = "gold", w = if small then 230 else nil,
		text = if #s == 0 then L("No open sockets", "Нет открытых гнёзд") elseif not g then L("Choose a gem", "Выбери камень") elseif cur == m.gem then L("Already here", "Он уже здесь") elseif take then L("Replace", "Заменить") .. (if small then "" elseif pull > 0 then L("  ·  gold ", "  ·  золота ") .. Format.int(pull) else L("  ·  free", "  ·  бесплатно")) else L("Set into the socket", "Вставить в гнездо"),
		off = not g or cur == nil or cur == m.gem or State.char.lvl < need or take and State.gold() < pull,
		run = function(btn)
			local id, at = m.gem, m.sock
			run(cx, btn, function()
				if not Ctl.ask("Craft.gem", cx.ref, at, id) then return end
				sound("gem_in")
				cx.stage.burst(g.color, true)
				-- дальше — следующее пустое гнездо
				for i, q in s do if q == "" and i ~= at then m.sock = i break end end
			end)
		end,
	})
	-- гнёзда
	local aw = if small then math.floor((W - 12) * 0.52) else W
	local rh = if small then 38 else 44
	local rows = Ui.frame(box, { s = U(0, aw, 0, 0), auto = "y", list = "y", gap = 5 })
	local n = 0
	for i, id in s do
		n += 1
		local q, qc = Items.parseGem(id)
		local on = m.sock == i
		local f = Ui.press(rows, { s = U(1, 0, 0, rh), o = i }, function()
			m.sock = i
			cx.refresh()
		end)
		Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = if on then "2c3450" else "131722", corner = 6, stroke = { if on then "goldHi" elseif q then q.color else "line", if on then 2 else 1, if on then 0 else 0.45 }, z = 0 })
		local ring = Ui.frame(f, { s = U(0, rh - 10, 0, rh - 10), p = U(0, 6, 0.5, 0), a = V2(0, 0.5), corner = rh, bg = "07080c", stroke = { if q then q.color else "goldDim", 1.5 }, z = 2 })
		if q then
			local md = Items.gemMod(b, q, qc)
			Slot.icon(ring, id, { s = U(1, -4, 1, -4), a = "c" })
			Ui.text(f, Text.gemName(id), { size = 13, font = "bold", color = q.color, s = U(1, -rh - 100, 0, 16), p = U(0, rh + 4, 0.5, -16), trunc = true, z = 3 })
			Ui.text(f, Text.stat(md[1], md[2]), { size = 12, color = "9ff0c8", s = U(1, -rh - 100, 0, 15), p = U(0, rh + 4, 0.5, 1), trunc = true, z = 3 })
			local out
			out = Comp.button(f, L("Take out", "Вынуть"), { s = U(0, 82, 0, 28), a = "r", p = U(1, -7, 0.5, 0), size = 12, z = 4 }, function()
				run(cx, out, function()
					if Ctl.ask("Craft.gem", cx.ref, i) then
						sound("item_take")
						m.sock = i
					end
				end)
			end)
			Comp.enable(out, State.gold() >= pull and not cx.busy)
			Tip.text(out, { L("Take the gem out", "Вынуть камень"), if free then L("Free at the jeweller. The gem returns to the bag", "У ювелира — бесплатно. Камень вернётся в сумку") else L("Costs ", "Стоит ") .. Format.int(pull) .. L(" gold; free at Lira the jeweller", " золота; у ювелира Лиры — бесплатно") })
		else
			Comp.icon(ring, "socket", { size = 16, color = "goldDim", a = "c" })
			Ui.text(f, L("Empty socket", "Пустое гнездо"), { size = 13, color = if on then "text" else "dim", s = U(1, -rh - 10, 1, 0), p = U(0, rh + 4, 0, 0), z = 3 })
		end
	end
	if #s < max then
		n += 1
		local have = State.have("orb_socket")
		local f = Ui.frame(rows, { s = U(1, 0, 0, rh), o = 20, bg = "0b0d14", tr = 0.4, corner = 6, stroke = { "lineSoft", 1 } })
		Slot.icon(f, "orb_socket", { s = U(0, rh - 10, 0, rh - 10), p = U(0, 6, 0.5, 0), a = V2(0, 0.5) })
		Ui.text(f, L(`Room for a socket: {#s} of {max}`, `Место под гнездо: открыто {#s} из {max}`), { size = 12, color = "dim", wrap = true, y = "c", s = U(1, -rh - 140, 1, 0), p = U(0, rh + 4, 0, 0) })
		local dr
		dr = Comp.button(f, L("Drill", "Сверлить") .. ` · {have}`, { s = U(0, 118, 0, 28), a = "r", p = U(1, -7, 0.5, 0), size = 12, icon = "socket_add", isize = 14 }, function() useOrb(cx, dr, "orb_socket") end)
		Comp.enable(dr, have > 0 and not it.c and not cx.busy)
		Tip.stack(f, "orb_socket")
	end
	local ah = n * (rh + 5)
	-- что даст
	local ih = if small then H - low - ah - 3 else 176
	local info = Comp.well(box, { s = U(0, aw, 0, ih), p = if small then U(0, 0, 0, ah + 3) else U(0, 0, 0, H - low - ih) })
	local bx = Comp.scroll(info, { s = U(1, -14, 1, -12), p = U(0, 10, 0, 7), gap = 5, pad = 0 })
	if g then
		local md = Items.gemMod(b, g, cut)
		Ui.text(bx, Text.gemName(m.gem), { size = 15, font = "head", color = g.color, o = 1 })
		note(bx, "socket_gem", L("In this item: ", "В этой вещи: ") .. Theme.rich(Text.stat(md[1], md[2]), "9ff0c8", true), "text", 2)
		if State.char.lvl < need then note(bx, "warn", L("Needs level ", "Нужен уровень ") .. need .. ".", "bad", 3) end
		if take then
			local q, qc = Items.parseGem(cur)
			local od = Items.gemMod(b, q, qc)
			note(bx, "swap", L("Instead of: ", "Вместо: ") .. Text.stat(od[1], od[2]) .. L(". The old gem returns to the bag", ". Прежний камень вернётся в сумку"), "dim", 4)
		end
		if new and cur ~= m.gem then
			local on, off = wakes(cx, it, new)
			for i, r in on do note(bx, "resonance", L("Wakes the resonance ", "Пробудит резонанс ") .. (if State.acc.known.res[r.id] then "«" .. Loc.t(r.name) .. "»" else L("you have not seen yet", "которого ты ещё не видел")), r.color, 5 + i) end
			for i, r in off do note(bx, "resonance", L("The resonance will fade: ", "Погаснет резонанс ") .. "«" .. Loc.t(r.name) .. "»", "bad", 8 + i) end
			note(bx, "eye", lookSay(it, m.gem) .. ".", "c8d4f0", 12)
			diffBox(cx, bx, heroList(cx, it, new), 14, 4)
		end
	else
		Ui.text(bx, L("Every gem works in its own way", "Каждый камень работает по-своему"), { size = 15, font = "head", color = "goldHi", wrap = true, o = 1 })
		Ui.text(bx, L("The same stone gives one thing to a weapon, another to armour and a third to jewellery. It is also seen on the item: the better the cut, the brighter the glow. Press a gem to try it on.", "Один и тот же камень даёт оружию одно, доспеху другое, украшению третье. И виден на вещи: чем лучше огранка, тем ярче сияние. Нажми на камень, чтобы примерить."), { size = 13, color = "dim", wrap = true, o = 2 })
	end
	-- камни из сумки
	local gx, gy = if small then aw + 12 else 0, if small then 0 else ah + 4
	local gb = Comp.well(box, { s = U(0, W - gx, 0, (if small then H - low else H - low - ih - 9) - gy), p = U(0, gx, 0, gy) })
	local c = if small then 46 else 50
	local gems = Pack.stacks("gems")[1][2]
	if #gems == 0 then
		Comp.empty(gb, "gem", L("No gems yet. They drop from enemies and chests", "Самоцветов пока нет. Они падают с врагов и из сундуков"), { s = U(1, 0, 1, 0) })
		return
	end
	local sc = remember(cx, "gems", Comp.scroll(gb, { grid = { c, c, 5 }, pad = 7 }))
	for i, q in gems do
		local kind, qc = Items.parseGem(q.id)
		Slot.stack(sc, q.id, q.n, { size = c, o = i, on = q.id == m.gem, off = State.char.lvl < kind.tiers[qc].lvl, click = function(id)
			m.gem = if m.gem == id then nil else id
			cx.refresh()
		end })
	end
end

---------------------------------------------------------------- самоцветы: огранка
local function pair(parent, a: string, k: number, b: string, order: number, small: boolean)
	-- «3 × камень → камень»
	local n = if small then 46 else 64
	local f = Ui.frame(parent, { s = U(1, 0, 0, n + 4), list = "x", gap = 12, ax = "c", o = order })
	Ui.text(f, k .. " ×", { size = if small then 18 else 22, font = "black", color = "dim", o = 1 })
	Slot.stack(f, a, State.have(a), { size = n, o = 2 })
	Comp.icon(f, "chev_right", { size = 24, color = "gold", o = 3 })
	Slot.stack(f, b, nil, { size = n, o = 4, on = true })
end
local function gemCut(cx, box, W: number, H: number)
	local m, small = cx.w.mem, cx.small
	local gems = Pack.stacks("gems", function(id) return select(2, Items.parseGem(id)) < #Data.gemCuts end)[1][2]
	if #gems == 0 then
		Comp.empty(box, "gem", L("Nothing to cut. Three gems of one kind and cut become one of the next cut", "Гранить нечего. Три камня одного вида и огранки складываются в один следующей огранки"), { s = U(1, 0, 0, 220) })
		return
	end
	if not m.cut or State.have(m.cut) < 1 or select(2, Items.parseGem(m.cut)) >= #Data.gemCuts then
		m.cut = gems[1].id
		for i = #gems, 1, -1 do if gems[i].n >= 3 then m.cut = gems[i].id break end end
		cx.times = 1
	end
	local id = m.cut
	local g, cut = Items.parseGem(id)
	local up = Items.gemId(g.id, cut + 1)
	local gold, extra = Costs.gem(cut)
	local have = State.have(id)
	local can = math.min(have // 3, 50)
	for k, v in extra do can = math.min(can, State.have(k) // v) end
	can = math.max(1, math.min(can, State.gold() // math.max(1, gold)))
	cx.times = math.clamp(cx.times or 1, 1, can)
	local bag = { [id] = 3 * cx.times }
	for k, v in extra do bag[k] = v * cx.times end
	local low = footer(cx, box, { cost = { gold = gold * cx.times, bag = bag }, text = L("Cut", "Огранить") .. (if cx.times > 1 then " ×" .. cx.times else ""), icon = "cat_gem", service = "jewel", run = function(btn)
		run(cx, btn, function()
			local ok = Ctl.ask("Craft.gemCombine", id, cx.times)
			if not ok then return end
			sound("gem_in")
			cx.times = 1
		end)
	end })
	local gw = if small then math.floor((W - 12) * 0.46) else W
	local c = if small then 46 else 50
	local gh = if small then H - low else math.clamp(H - low - 300, 120, 292)
	local gb = Comp.well(box, { s = U(0, gw, 0, gh) })
	local sc = remember(cx, "cut", Comp.scroll(gb, { grid = { c, c, 5 }, pad = 7 }))
	for i, q in gems do
		Slot.stack(sc, q.id, q.n, { size = c, o = i, on = q.id == id, off = q.n < 3, click = function(x)
			m.cut, cx.times = x, 1
			cx.refresh()
		end })
	end
	local B = Comp.scroll(box, { s = if small then U(0, W - 12 - gw, 0, H - low) else U(1, 5, 0, H - low - gh - 10), p = if small then U(0, gw + 12, 0, 0) else U(0, 0, 0, gh + 10), gap = 8, pad = 0 })
	pair(B, id, 3, up, 1, small)
	local t = well(B, Text.gemName(up), 2)
	local a, z = g.tiers[cut], g.tiers[cut + 1]
	for i, q in { { L("In a weapon", "В оружии"), "w" }, { L("In armour", "В доспехе"), "a" }, { L("In jewellery", "В украшении"), "j" } } do
		local st, old, new = z[q[2]][1], a[q[2]][2], z[q[2]][2]
		local r = Ui.frame(t, { s = U(1, 0, 0, 0), auto = "y", o = i })
		Ui.text(r, q[1], { size = 12, color = "faint", s = U(0, 92, 0, 16) })
		Ui.text(r, Text.stat(st, new) .. (if new ~= old then Theme.rich(L("  was ", "  было ") .. num(old), "faint") else ""), { size = 13, color = "9ff0c8", rich = true, wrap = true, s = U(1, -96, 0, 0), auto = "y", p = U(0, 96, 0, 0) })
	end
	Comp.stat(t, L("Needs hero level", "Нужен уровень героя"), tostring(z.lvl), { color = if State.char.lvl >= z.lvl then "text" else "bad", size = 12, o = 5 })
	local r = Ui.frame(B, { s = U(1, 0, 0, 34), list = "x", gap = 8, ax = "c", o = 3 })
	Ui.text(r, L("How many", "Сколько"), { size = 13, color = "dim", o = 1 })
	Comp.number(r, { min = 1, max = can, value = cx.times, o = 2 }, function(v)
		if v == cx.times then return end
		cx.times = v
		task.defer(cx.refresh)
	end)
	Comp.button(r, L("All", "Все") .. " " .. can, { h = 32, size = 13, o = 3, off = can <= 1 }, function()
		cx.times = can
		cx.refresh()
	end)
	if have < 3 then note(B, "info", L(`Three are needed, you have {have}.`, `Нужно три таких камня, у тебя {have}.`), "warn", 4) end
end

---------------------------------------------------------------- самоцветы: резонансы
local function gemRes(cx, box, W: number, H: number)
	local small = cx.small
	local active, count = Sheet.resonances(State.char.equip)
	local on, known, total = {}, State.acc.known.res, 0
	for _, r in active do on[r.id] = true end
	-- камни на всём снаряжении
	local top = Comp.well(box, { s = U(1, 0, 0, if small then 34 else 40), list = "x", gap = if small then 10 else 12, pad = { 10, 0 } })
	Ui.text(top, L("On you now:", "Сейчас на тебе:"), { size = 12, color = "dim", o = 1 })
	for i, g in Data.list.gems do
		local l = count[g.id]
		if l then
			total += #l
			local f = Ui.frame(top, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 3, o = 1 + i, active = true })
			Comp.icon(f, "gem_" .. g.id, { size = 19, color = g.color, o = 1 })
			Ui.text(f, tostring(#l), { size = 14, font = "black", o = 2 })
			Tip.text(f, function()
				local t = {}
				for _, c in l do table.insert(t, Text.gemName(Items.gemId(g.id, c))) end
				return { Items.cap(L(g.en, g.ru)), table.concat(t, "\n"), g.color }
			end)
		end
	end
	if total == 0 then Ui.text(top, L("not a single gem", "ни одного камня"), { size = 13, color = "faint", o = 2 }) end
	local sc = remember(cx, "res", Comp.scroll(box, { s = U(1, 5, 0, H - (if small then 41 else 48)), p = U(0, 0, 0, if small then 41 else 48), gap = 7, pad = 0 }))
	Ui.text(sc, L("Gems on all your items together wake resonances. Which ones — find out for yourself: a silent stone lights up as soon as it is the right one.", "Камни на всех вещах вместе пробуждают резонансы. Какие именно — узнаешь сам: верный камень в неизвестном рецепте загорается, как только окажется на тебе."), { size = 12, color = "dim", wrap = true, o = 0 })
	local rows, silent = {}, 0
	for i, r in Data.list.resonances do
		local got, need = 0, 0
		for gem, n in r.need do
			local c = 0
			for _, cut in count[gem] or {} do if cut >= r.tier then c += 1 end end
			got += math.min(n, c)
			need += n
		end
		if on[r.id] or known[r.id] or got > 0 then table.insert(rows, { r = r, got = got, need = need, k = (if on[r.id] then 10 elseif known[r.id] then 5 else 0) + got / need, i = i }) else silent += 1 end
	end
	table.sort(rows, function(a, b) return if a.k ~= b.k then a.k > b.k else a.i < b.i end)
	for i, q in rows do
		local r = q.r
		local live, open = on[r.id], known[r.id] or on[r.id]
		local col = Theme.color(if open then r.color else "6d7082")
		local f = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", o = i, bg = if live then col else "131722", tr = if live then 0.86 else 0, corner = 6, stroke = { col, 1, if live then 0.15 else 0.6 }, pad = { 11, 8 }, list = "y", gap = 5 })
		local hd = Ui.frame(f, { s = U(1, 0, 0, 20), o = 1 })
		Ui.text(hd, if open then Loc.t(r.name) else L("Unknown resonance", "Неизвестный резонанс"), { size = 15, font = "head", color = if open then Theme.shade(col, 0.15) else "dim", s = U(0.6, 0, 1, 0), trunc = true })
		local st = Ui.frame(hd, { s = U(0, 0, 1, 0), auto = "x", a = "tr", list = "x", gap = 3 })
		local k = 0
		for _, g in Data.list.gems do
			local n = r.need[g.id]
			if not n then continue end
			local c = 0
			for _, cut in count[g.id] or {} do if cut >= r.tier then c += 1 end end
			for j = 1, n do
				k += 1
				local lit = j <= c
				Comp.icon(st, if lit or open then "gem_" .. g.id else "question", { size = 18, color = if lit or open then g.color else "faint", tr = if lit then 0 else 0.62, o = k })
			end
		end
		Ui.text(st, if live then L("active", "горит") else `{q.got}/{q.need}`, { size = 12, font = "bold", color = if live then "good" else "dim", o = 20 })
		if open then
			local t = {}
			for _, m in r.mods or {} do table.insert(t, Text.stat(m[1], m[2])) end
			if r.desc then table.insert(t, Loc.t(r.desc)) end
			Ui.text(f, table.concat(t, "\n"), { size = 13, color = if live then "text" else "8fa4c8", wrap = true, o = 2 })
		end
		if not live then
			local miss = {}
			if open then
				for _, g in Data.list.gems do
					local n = r.need[g.id]
					if not n then continue end
					local c = 0
					for _, cut in count[g.id] or {} do if cut >= r.tier then c += 1 end end
					if n > c then table.insert(miss, Theme.rich(L(g.en, g.ru), g.color, true) .. " ×" .. n - c) end
				end
			end
			Ui.text(f, (if open then L("Missing: ", "Не хватает: ") .. table.concat(miss, ", ") .. ". " else "") .. (if r.tier > 1 then L("Cut from ", "Огранка от ") .. "«" .. Loc.t(Data.gemCuts[r.tier]) .. "»." else L("Any cut.", "Огранка любая.")), { size = 12, color = "dim", rich = true, wrap = true, o = 3 })
		end
	end
	if silent > 0 then note(sc, "hidden", L("More resonances that have not answered yet: ", "Ещё молчат, не отзываясь ни на один твой камень: ") .. silent .. ".", "faint", 100) end
end
local SUBS = { set = gemSet, cut = gemCut, res = gemRes }
local function drawGems(cx, box, W: number, H: number)
	local m = cx.w.mem
	if not SUBS[m.sub or ""] then m.sub = "set" end
	local th = if cx.small then 30 else 34
	local body = Ui.frame(box, { s = U(1, 0, 1, -th - 7), p = U(0, 0, 0, th + 7) })
	local first = true
	local tb = Comp.tabs(box, { { "set", L("Sockets", "Гнёзда"), "socket_gem" }, { "cut", L("Cutting", "Огранка"), "cat_gem" }, { "res", L("Resonances", "Резонансы"), "resonance" } }, { s = U(1, 0, 0, th), size = 13, gap = 3 }, function(id)
		m.sub = id
		if first then return end
		cx.refresh()
	end)
	tb.select(m.sub, true)
	first = false
	SUBS[m.sub](cx, body, W, H - th - 7)
end

---------------------------------------------------------------- руны
--- Действие руны по ступеням, нынешняя выделена.
local function runeText(box, id: string)
	local r, t = Items.parseRune(id)
	Ui.text(box, Loc.t(r.desc) .. ".", { size = 13, wrap = true, o = 1 })
	local function tags(l) local o = {} for _, q in l do table.insert(o, Util.lower(Text.tag(q))) end return table.concat(o, ", ") end
	if r.need then note(box, "skills", L("For skills: ", "Для умений: ") .. tags(r.need) .. ".", "dim", 2) end
	if r.ban then note(box, "ban", L("Not for: ", "Не подходит: ") .. tags(r.ban) .. ".", "faint", 3) end
	Comp.divider(box, { o = 4 })
	for k = 1, 5 do
		local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", o = 4 + k, bg = if k == t then r.color else nil, tr = 0.86, corner = 5, pad = { 8, 5 }, min = V2(0, 24) })
		Ui.text(f, Text.ROMAN[k], { size = 13, font = "black", color = if k == t then r.color elseif k == t + 1 then "goldHi" else "faint", s = U(0, 28, 0, 16) })
		Ui.text(f, table.concat(Text.rune(r, k), "\n"), { size = 13, color = if k == t then "text" elseif k == t + 1 then "8fe0a0" else "dim", wrap = true, s = U(1, -30, 0, 0), auto = "y", p = U(0, 30, 0, 0) })
	end
end
local function drawRunes(cx, box, W: number, H: number)
	local m, small = cx.w.mem, cx.small
	local id = m.rune
	if not id then
		Comp.empty(box, "runes", L("No runes yet. Elites and bosses carry them", "Рун пока нет. Их носят элитные враги и боссы"), { s = U(1, 0, 0, 220) })
		return
	end
	local r, t = Items.parseRune(id)
	local have, low = State.have(id), 0
	local up = if t < 5 then Items.runeId(r.id, t + 1) else nil
	if up then
		local gold, bag = Costs.rune(t)
		bag = table.clone(bag)
		bag[id] = 3
		low = footer(cx, box, { cost = { gold = gold, bag = bag }, text = L("Join three into one", "Объединить три в одну"), icon = "runes", service = "skills", run = function(btn)
			run(cx, btn, function()
				local ok, q = Ctl.ask("Craft.runeCombine", id)
				if not ok then return end
				sound("craft")
				if State.have(id) < 3 then m.rune = q.id end
				cx.stage.burst(r.color, true, Text.ROMAN[t + 1])
			end)
		end })
	end
	local A, B = halves(cx, box, W, H - low, 0.54)
	if small then
		local _, c = Text.stack(id)
		Ui.text(A, (Text.stack(id)), { size = 15, font = "head", color = c, o = 0 })
		runeText(list(A, 1), id)
	end
	local C = if small then B else A
	Comp.head(C, L("Joining", "Объединение"), { x = "l", size = 14, o = 1 })
	if up then
		pair(C, id, 3, up, 2, small)
		if not small then
			local g = well(C, L("The next tier", "Следующая ступень"), 3)
			for i, q in Text.rune(r, t + 1) do Ui.text(g, q, { size = 13, color = "8fe0a0", wrap = true, o = i }) end
		end
		if have < 3 then note(C, "info", L(`Three are needed, you have {have}.`, `Нужны три одинаковые руны, у тебя {have}.`), "warn", 4) end
	else note(C, "star", L("The highest tier: there is nothing above it.", "Высшая ступень: сильнее уже не бывает."), "goldHi", 2) end
	-- в пыль
	Comp.head(C, L("Grinding", "В пыль"), { x = "l", size = 14, o = 10 })
	cx.grind = math.clamp(cx.grind or 1, 1, math.max(1, have))
	Ui.text(C, L("Spare runes become dust, and dust is needed for joining. You have dust: ", "Лишние руны можно растереть: пыль нужна для объединения. Сейчас пыли: ") .. Format.int(State.have("rune_dust")) .. ".", { size = 13, color = "dim", wrap = true, o = 11 })
	local f = Ui.frame(C, { s = U(1, 0, 0, 34), list = "x", gap = 8, o = 12 })
	local go
	local function label() Comp.label(go, L("Grind", "Растереть") .. ` · +{Format.int(Costs.dust(t) * cx.grind)}`) end
	Comp.number(f, { min = 1, max = math.max(1, have), value = cx.grind, o = 1, s = U(0, if small then 112 else 130, 0, 32) }, function(v)
		cx.grind = v
		if go then label() end
	end)
	go = Comp.button(f, "", { s = U(0, 60, 0, 34), grow = 1, icon = "salvage", kind = "red", size = 13, o = 2 }, function()
		local k = cx.grind
		local function doit()
			run(cx, go, function()
				local ok, q = Ctl.ask("Craft.runeGrind", id, k)
				if not ok then return end
				sound("craft")
				cx.grind = 1
				if Ctl.Toast then Ctl.Toast.loot("rune_dust", q.n) end
			end)
		end
		if t >= 3 then Comp.confirm(L("Grind the runes?", "Растереть руны?"), (Text.stack(id)) .. " ×" .. k, { yes = L("Grind", "Растереть"), kind = "red" }, doit) else doit() end
	end)
	-- пустая надпись не создаётся кнопкой: подпись добавляем сами
	if not go.Row:FindFirstChild("Label") then Ui.text(go.Row, "", { name = "Label", size = 13, font = "bold", color = "fff0ea", o = 2 }) end
	label()
	Comp.enable(go, have > 0 and not cx.busy)
end

---------------------------------------------------------------- облик
local function lookName(tm: string): string
	local k, id = string.match(tm, "^(%a+):(.+)$")
	if k == "u" and Data.uniques[id] then return Loc.t(Data.uniques[id].name) end
	if k == "s" and Data.setPieces[id] then return Loc.t(Data.setPieces[id].piece.name) end
	return if Data.bases[id] then Items.baseName(Data.bases[id]) else "?"
end
local function sameKind(a, b): boolean return a.slot == b.slot and a.hands == b.hands and (a.cat == "weapon") == (b.cat == "weapon") end
local function drawLook(cx, box, W: number, H: number)
	local it, small = cx.item, cx.small
	local b = Items.base(it)
	if b.slot == "jewel" then
		Comp.empty(box, "slot_jewel", L("Tree jewels are not worn, so their look does not change", "Самоцветы древа не носят на себе — облик им ни к чему"), { s = U(1, 0, 0, 220) })
		return
	end
	local found = {}
	for i = 1, Balance.INV_SIZE do
		local q = State.char.inv[tostring(i)]
		if q and q.id ~= it.id and sameKind(b, Items.base(q)) then table.insert(found, { "inv/" .. i, q }) end
	end
	local src
	for _, q in found do if q[2].id == cx.from then src = q end end
	if not src then cx.from = nil end
	if src then
		local new = Util.copy(it)
		local q = src[2]
		new.tm = if q.u then "u:" .. q.u elseif q.st then "s:" .. q.st else "b:" .. q.b
		cx.show = new
	end
	local low = footer(cx, box, { cost = { gold = Costs.look(it) }, text = if src then L("Take this look", "Перенять облик") else L("Choose a sample", "Выбери образец"), icon = "put_on", service = "smith", off = src == nil or src[2].lk == true, run = function(btn)
		local function go()
			run(cx, btn, function()
				if not Ctl.ask("Craft.look", cx.ref, src[1]) then return end
				sound("craft")
				cx.from = nil
				cx.stage.burst("goldHi", true)
			end)
		end
		if src[2].r >= 4 then Comp.confirm(L("The sample will be lost", "Образец исчезнет"), Theme.rich(Theme.esc(Items.name(src[2])), Balance.RARITY[src[2].r].color, true) .. "\n" .. L("Only its look remains. Its gems return to the bag.", "Останется только её облик. Камни из неё вернутся в сумку."), { yes = L("Take the look", "Перенять"), kind = "red" }, go) else go() end
	end })
	local top = Comp.scroll(box, { s = U(1, 5, 0, if small then 92 else 172), gap = 6, pad = 0 })
	Ui.text(top, L("Wear what is strong, look the way you like", "Носи сильное, выгляди как хочешь"), { size = 15, font = "head", color = "goldHi", wrap = true, o = 1 })
	Ui.text(top, L("The item takes the look of another one of the same kind. Properties, gems and the upgrade stay as they are. The sample disappears, its gems return to the bag.", "Вещь перенимает вид другой такой же по назначению. Свойства, камни и улучшение останутся прежними. Образец исчезнет, его камни вернутся в сумку."), { size = 13, color = "dim", wrap = true, o = 2 })
	local now = Ui.frame(top, { s = U(1, 0, 0, 34), list = "x", gap = 8, o = 3 })
	Comp.icon(now, "eye", { size = 17, color = "gold", o = 1 })
	Ui.text(now, L("Look now: ", "Сейчас: ") .. Theme.rich(if it.tm then lookName(it.tm) else L("its own", "свой собственный"), "text", true), { size = 13, color = "dim", rich = true, trunc = true, s = U(0, 20, 1, 0), grow = 1, o = 2 })
	if it.tm then
		local back
		back = Comp.button(now, L("Own look back", "Вернуть свой"), { icon = "undo", h = 30, size = 12, o = 3 }, function()
			run(cx, back, function() if Ctl.ask("Craft.look", cx.ref) then cx.stage.burst("goldHi", true) end end)
		end)
		Comp.enable(back, near("smith") ~= nil and not cx.busy)
		Tip.text(back, L("Free, but also only at a smith", "Бесплатно, но тоже только у кузнеца"))
	end
	local y = if small then 98 else 180
	local gb = Comp.well(box, { s = U(1, 0, 0, H - low - y), p = U(0, 0, 0, y) })
	if #found == 0 then
		Comp.empty(gb, "slot_" .. b.slot, L("No samples in the backpack: you need another item of the same kind", "В рюкзаке нет образцов: нужна ещё одна вещь для этого же места") .. " — " .. Util.lower(Text.kind(b)), { s = U(1, 0, 1, 0) })
		return
	end
	local c = if small then 50 else 58
	local sc = remember(cx, "look", Comp.scroll(gb, { grid = { c, c, 6 }, pad = 8 }))
	for i, q in found do
		local s = Slot.new(sc, { ref = q[1], size = c, s = U(0, c, 0, c), o = i, fixed = true, click = function(api)
			if not api.item then return end
			cx.from = if cx.from == api.item.id then nil else api.item.id
			cx.refresh()
		end })
		s.off(q[2].lk == true)
		if q[2].id == cx.from then s.mark(true) end
	end
	if src and src[2].lk then Ui.text(gb, L("The sample is locked", "Образец на замке"), { size = 12, color = "warn", a = "b", p = U(0.5, 0, 1, -6) }) end
end

---------------------------------------------------------------- слева: выбор вещи
local WEAR = { "main", "off", "helm", "chest", "gloves", "belt", "boots", "cloak", "amulet", "ring1", "ring2", "relic" }
local STOCK = { "scrap", "essence", "starmetal", "abyss_core", "rune_dust" }
local function newPick(cx, parent, W: number, H: number, n: number)
	local w, small = cx.w, cx.small
	local cols = if small then 6 else 8
	local card = Comp.card(parent, { s = U(0, W, 0, H), pad = { 8, 7 } })
	local box = if small then Comp.scroll(card, { s = U(1, 7, 1, 0), gap = 7, pad = 0 }) else Ui.frame(card, { s = U(1, 0, 1, 0), list = "y", gap = 7 })
	local function pick(api)
		if not api.item or cx.busy then return end
		w.mem.ref, w.mem.id = api.ref, api.item.id
		cx.res, cx.seal, cx.from, cx.picking = nil, nil, nil, false
		w.mem.sock = nil
		sound("item_take")
		cx.refresh()
		cx.arrange()
	end
	Comp.head(box, L("Equipped", "Надето"), { x = "l", size = 13, o = 1, s = U(1, 0, 0, 18) })
	local top = Ui.frame(box, { s = U(1, 0, 0, n * 2 + 5), o = 2 })
	local gr = Ui.frame(top, { s = U(0, cols * (n + 5), 1, 0), grid = { n, n, 5, cols } })
	local worn = {}
	for i, slot in WEAR do
		table.insert(worn, Slot.new(gr, { ref = "equip/" .. slot, size = n, s = U(0, n, 0, n), o = i, empty = "slot_" .. (if string.sub(slot, 1, 4) == "ring" then "ring" else slot), hint = Loc.t("slot_" .. slot), click = pick, quick = pick, fixed = true }))
	end
	if not small then
		local g = Ui.frame(top, { s = U(0, 4 * n + 15, 0, n), p = U(0, 4 * (n + 5), 0, n + 5), list = "x", gap = 6, ax = "r", pad = { 0, 0, 4, 0 } })
		Comp.icon(g, "gold", { size = 20, color = "ffd35a", o = 1 })
		local gt = Ui.text(g, "", { size = 17, font = "black", color = "goldHi", o = 2 })
		w:on("char/gold", function() gt.Text = Format.int(State.gold()) end)
	end
	Comp.head(box, L("Backpack", "Рюкзак"), { x = "l", size = 13, o = 3, s = U(1, 0, 0, 18) })
	local pack = Pack.new(box, { w = w, size = n, cols = cols, tabs = { "items" }, search = not small, o = 4, dim = function(it) return cx.dim(it) end, slot = { click = pick, quick = pick, fixed = true } })
	-- запас материалов, если остаётся место
	if not small and H >= 8 * n + 260 then
		Comp.head(box, L("Materials", "Материалы"), { x = "l", size = 13, o = 5, s = U(1, 0, 0, 18) })
		local st = Ui.frame(box, { s = U(1, 0, 0, n), o = 6, list = "x", gap = 5 })
		w:on("acc/bag", function()
			Ui.clear(st)
			for i, id in STOCK do Slot.stack(st, id, State.have(id), { size = n, o = i }) end
		end)
	end
	function cx.marks()
		for _, s in worn do s.off(s.item ~= nil and cx.dim(s.item)) end
		pack.redim()
		for _, l in { worn, pack.slots } do
			for _, s in l do
				local on = s.ref == cx.ref
				if on or s.marked then s.mark(on) end
				s.marked = on
			end
		end
	end
	return card
end

---------------------------------------------------------------- окно
local DRAW = { up = drawUp, orbs = drawOrbs, gems = drawGems, runes = drawRunes, look = drawLook }
local function build(w)
	local W, H, small = w.size.X, w.size.Y, w.compact
	local m = w.mem
	local cx: any = { w = w, small = small, at = {}, runeText = runeText }
	w.cx = cx
	m.sub = m.sub or "set"
	--- Доводы открытия: что показать.
	function cx.take(arg)
		cx.arg = arg
		if type(arg) ~= "table" then return end
		local it = State.item(arg.ref)
		if it then m.ref, m.id, m.sock = arg.ref, it.id, nil end
		if arg.npc and not arg.tab and Data.npcs[arg.npc] then for _, s in Data.npcs[arg.npc].services or {} do m.tab = TAB_OF[s] or m.tab end end
		if arg.orb and table.find(ORBS, arg.orb) then m.orb, m.tab = arg.orb, "orbs" end
		if arg.gem and Items.parseGem(arg.gem) then m.gem, m.tab, m.sub = arg.gem, "gems", "set" end
		if arg.rune and Items.parseRune(arg.rune) then m.rune, m.tab = arg.rune, "runes" end
		if arg.tab and DRAW[arg.tab] then m.tab = arg.tab end
		cx.res, cx.seal, cx.from = nil, nil, nil
	end
	cx.take(w.arg)
	m.tab = if DRAW[m.tab or ""] then m.tab else "up"
	--- Находит выбранную вещь, даже если её переложили; если её нет — берёт первую под рукой.
	local function sync()
		local it = State.item(m.ref)
		if m.id and (not it or it.id ~= m.id) then
			it = nil
			for slot, q in State.char.equip do if q.id == m.id then m.ref, it = "equip/" .. slot, q end end
			for i, q in State.char.inv do if q.id == m.id then m.ref, it = "inv/" .. i, q end end
		end
		if not it then
			m.ref = nil
			for _, slot in WEAR do
				if State.char.equip[slot] then
					m.ref = "equip/" .. slot
					break
				end
			end
			if not m.ref then for i = 1, Balance.INV_SIZE do if State.char.inv[tostring(i)] then m.ref = "inv/" .. i break end end end
			it = State.item(m.ref)
		end
		m.id = it and it.id
		cx.item, cx.ref = it, m.ref
		-- выбранная руна
		if not m.rune or State.have(m.rune) < 1 then
			local l = Pack.stacks("runes")[1][2]
			m.rune = l[1] and l[1].id
		end
	end
	function cx.dim(it): boolean
		local b = Items.base(it)
		if m.tab == "up" then return b.slot == "jewel" or it.c == true or (it.up or 0) >= Balance.UPGRADE_MAX or not b.dmg and next(b.def or {}) == nil end
		if m.tab == "orbs" then return m.orb ~= nil and not orbFits(Data.materials[m.orb].act, it) end
		if m.tab == "gems" then return b.slot == "jewel" or Items.maxSockets(it) == 0 and not (it.s and it.s[1]) end
		return b.slot == "jewel"
	end
	-- ширины: слева рюкзак, в середине вещь, справа действие
	local LW, MW, n
	if small then
		LW = math.floor(math.clamp(W * 0.33, 276, 330))
		n = (LW - 16 - 25) // 6
		MW = LW
	else
		n = math.clamp(math.min((H - 153) // 8, math.floor(W * 0.33 - 51) // 8), 36, 52)
		LW = n * 8 + 35 + 16
		MW = math.floor(math.clamp(W * 0.285, 270, 410))
	end
	local pick = newPick(cx, w.body, LW, H, n)
	-- выбор руны на том же месте
	local runes = Comp.card(w.body, { s = U(0, LW, 0, H), pad = { 8, 7 }, vis = false })
	local rb = Ui.frame(runes, { s = U(1, 0, 1, 0), list = "y", gap = 7 })
	Comp.head(rb, L("Runes", "Руны"), { x = "l", size = 13, o = 1, s = U(1, 0, 0, 18) })
	Pack.new(rb, { w = w, size = n, cols = if small then 6 else 8, tabs = { "runes" }, o = 2, s = U(1, 0, 1, -25), stack = function(id)
		if cx.busy then return end
		m.rune, cx.grind = id, 1
		cx.refresh()
	end })
	local gap = if small then 8 else 10
	cx.mid = newMid(cx, w.body, { w = MW, h = H, p = if small then nil else U(0, LW + gap, 0, 0) })
	local rx = if small then LW + gap else LW + MW + gap * 2
	local pd = if small then 8 else 10
	local right = Comp.card(w.body, { s = U(0, W - rx, 0, H), p = U(0, rx, 0, 0) })
	local box = Ui.frame(right, { s = U(1, -pd * 2, 1, -pd * 2), p = U(0, pd, 0, pd) })
	local bw, bh = W - rx - pd * 2, H - pd * 2
	function cx.arrange()
		local r = m.tab == "runes"
		pick.Visible = not r and (not small or cx.picking == true)
		runes.Visible = r
		cx.mid.card.Visible = not small or not r and not cx.picking
	end
	function cx.refresh()
		if not right.Parent or cx.busy or not State.char then return end
		sync()
		cx.show = nil
		Ui.clear(box)
		if cx.item or m.tab == "runes" then Ctl.guard("Ремесло " .. m.tab, DRAW[m.tab], cx, box, bw, bh)
		else Comp.empty(box, "anvil", L("Nothing to work with: put something on or pick up a trophy", "Работать не с чем: надень что-нибудь или подбери трофей"), { s = U(1, 0, 0, 240) }) end
		cx.mid.draw()
		cx.marks()
	end
	local ready = false
	local tabs = w:tabs({
		{ "up", L("Upgrade", "Улучшить"), "anvil" }, { "orbs", L("Orbs", "Сферы"), "cat_orb" }, { "gems", L("Gems", "Самоцветы"), "gems" }, { "runes", L("Runes", "Руны"), "runes" }, { "look", L("Look", "Облик"), "put_on" },
	}, function(id)
		m.tab = id
		if not ready then return end
		cx.res, cx.picking = nil, false
		cx.arrange()
		cx.refresh()
	end)
	ready = true
	function cx.go(id: string)
		if m.tab == id then cx.refresh() else tabs.select(id) end
	end
	cx.arrange()
	cx.refresh()
	-- изменения профиля: одна перерисовка на пачку правок
	local due = false
	local function changed()
		if due then return end
		due = true
		task.defer(function()
			due = false
			cx.refresh()
		end)
	end
	for _, p in { "char/inv", "char/equip", "char/jewels", "char/gold", "char/lvl", "acc/bag", "acc/known/res" } do
		local skip = true
		w:on(p, function()
			if skip then skip = false else changed() end
		end)
	end
	-- подошли к мастеру или отошли от него
	local t, was = 0, `{near("smith")}{near("jewel")}{near("skills")}`
	w.trove:add(RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.5 or not w.shown then return end
		t = 0
		local now = `{near("smith")}{near("jewel")}{near("skills")}`
		if now ~= was then
			was = now
			changed()
		end
	end))
end

return {
	id = "craft", title = { en = "Craft", ru = "Ремесло" }, icon = "anvil", w = 1420, h = 790,
	build = build,
	open = function(w, arg)
		local cx = w.cx
		if not cx or cx.arg == arg then return end
		cx.take(arg)
		cx.go(w.mem.tab)
	end,
}
