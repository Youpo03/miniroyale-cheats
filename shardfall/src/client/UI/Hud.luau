--!nonstrict
--[[ Экран боя: сферы здоровья и маны, панель умений, фляги, временные эффекты, босс и цель, отряд, события мира,
подземелье, кнопки окон. Только показывает: State, Ctl.Hero, Ctl.Skill, Ctl.Entities, Ctl.Dungeon.
Hud.show(да) · Hud.note(текст, цвет) строка над панелью · Hud.deny(ячейка, причина) умение не вышло
Hud.slots.mini (рамка миникарты для Map) · Hud.slots.track (список слежения для Guide). Кнопки пальцев рисует Touch. ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Text = require(S.Game.Text)
local Util = require(S.Core.Util)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local KP = NumberSequenceKeypoint.new
local floor, max, min, clamp = math.floor, math.max, math.min, math.clamp
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Hud: any = { shown = true, slots = {} }
local root, fxRoot
local parts: any = {}
local events = {}

---------------------------------------------------------------- сферы
--- прозрачность круга, залитого снизу на долю v
local function level(v: number, tr: number)
	if v <= 0.004 then return NumberSequence.new(1) end
	if v >= 0.996 then return NumberSequence.new(tr) end
	local t = 1 - v
	return NumberSequence.new({ KP(0, 1), KP(t * 0.985, 1), KP(t, tr), KP(1, tr) })
end
local function band(v: number)
	if v <= 0.03 or v >= 0.99 then return NumberSequence.new(1) end
	local t = 1 - v
	local a, b = max(0.001, t - 0.012), min(0.998, t + 0.045)
	return NumberSequence.new({ KP(0, 1), KP(a * 0.99, 1), KP((a + t) / 2, 0.25), KP(b, 1), KP(1, 1) })
end
local function orb(parent, n: number, o)
	local f = Ui.frame(parent, { s = U(0, n, 0, n), a = o.a, p = o.p, z = o.z })
	Ui.frame(f, { s = U(1, 12, 1, 12), a = "c", bg = "0a0c12", corner = n, stroke = { "gold", 2, 0.25 }, z = 0 })
	Ui.frame(f, { s = U(1, 5, 1, 5), a = "c", bg = "050608", corner = n, stroke = { "goldLo", 1, 0.3 }, z = 1 })
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		Ui.frame(f, { s = U(0, 8, 0, 8), a = "c", p = U(0.5, math.cos(a) * (n / 2 + 6), 0.5, math.sin(a) * (n / 2 + 6)), bg = "gold", rot = 45, z = 2, stroke = { "2a1c08", 1 } })
	end
	local back = Ui.frame(f, { s = U(1, -2, 1, -2), a = "c", bg = "ffffff", corner = n, z = 2 })
	Ui.grad(back, { Theme.shade(Theme.color(o.c2), -0.86), Theme.shade(Theme.color(o.c2), -0.62) }, 90)
	local function layer(c1, c2, z)
		local q = Ui.frame(f, { s = U(1, -4, 1, -4), a = "c", bg = "ffffff", corner = n, z = z })
		local g = Ui.grad(q, { c1, c2 }, 90)
		g.Transparency = NumberSequence.new(1)
		return g
	end
	local ghost = layer(o.ghost, o.ghost, 3)
	local fill = layer(o.c1, o.c2, 4)
	local line = layer("ffffff", o.c1, 5)
	local over = layer(o.over or "ffffff", o.over2 or "ffffff", 6)
	Ui.frame(f, { s = U(0.46, 0, 0.24, 0), p = U(0.17, 0, 0.09, 0), bg = "ffffff", tr = 0.86, corner = n, rot = -20, z = 7 })
	Ui.frame(f, { s = U(1, -4, 1, -4), a = "c", corner = n, stroke = { "000000", 3, 0.55 }, z = 7 })
	local big = Ui.text(f, "", { size = o.big or 20, font = "black", color = "ffffff", edge = "000000", edgeW = 1.6, edgeTr = 0.1, x = "c", s = U(1, 0, 0, 22), a = "c", p = U(0.5, 0, 0.5, 0), z = 9 })
	local sub = Ui.text(f, "", { size = 11, font = "bold", color = "ffffff", edge = "000000", edgeW = 1.2, alpha = 0.2, x = "c", s = U(1, 0, 0, 14), a = "c", p = U(0.5, 0, 0.5, 16), z = 9 })
	local ext = Ui.text(f, "", { size = 12, font = "bold", color = "barrier", edge = "000000", edgeW = 1.2, x = "c", s = U(1, 0, 0, 14), a = "c", p = U(0.5, 0, 0.5, -17), z = 9 })
	local api: any = { frame = f, v = -1, g = 0, b = -1 }
	--- v — доля, b — доля поверх (барьер или занятая аурами мана сверху)
	function api.set(v: number, b: number, dt: number)
		local k = 1 - math.exp(-dt * 12)
		local nv = if api.v < 0 then v else api.v + (v - api.v) * k
		if math.abs(nv - v) < 0.002 then nv = v end
		if nv ~= api.v then
			api.v = nv
			fill.Transparency = level(nv, 0)
			line.Transparency = band(nv)
		end
		-- светлый след медленно догоняет потерянное
		local ng = if api.g < nv then nv else api.g + (nv - api.g) * (1 - math.exp(-dt * 2.2))
		if math.abs(ng - api.g) > 0.0015 or ng == nv and api.g ~= ng then
			api.g = ng
			ghost.Transparency = level(ng, 0.25)
		end
		if math.abs(b - api.b) > 0.003 then
			api.b = b
			if o.top then
				-- занятая часть — сверху
				over.Transparency = if b <= 0.004 then NumberSequence.new(1) else NumberSequence.new({ KP(0, 0.25), KP(min(0.99, b), 0.25), KP(min(0.995, b + 0.012), 1), KP(1, 1) })
			else over.Transparency = level(b, 0.42) end
		end
	end
	api.big, api.sub, api.ext = big, sub, ext
	return api
end
--- плавные полосы для телефона
local function thin(parent, o)
	local b = Comp.bar(parent, o)
	return b
end

---------------------------------------------------------------- ячейка умения
local WHY = {
	mana = { en = "Not enough mana", ru = "Не хватает маны" }, weapon = { en = "Wrong weapon", ru = "Не то оружие" }, cd = { en = "Not ready yet", ru = "Ещё не готово" },
	stun = { en = "Stunned", ru = "Оглушение" }, busy = nil, empty = { en = "The slot is empty: open Skills", ru = "Ячейка пуста: открой «Навыки»" },
}
local function keyOf(action: string): string
	return Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName(action) or ""
end
--- Общая с Touch: квадратная или круглая ячейка с иконкой, перезарядкой и подписью клавиши.
function Hud.cell(parent, i, n: number, o)
	o = o or {}
	local r = if o.round then n else 8
	local b = Ui.press(parent, { s = U(0, n, 0, n), o = o.o, p = o.p, a = o.a, z = o.z, sound = false }, o.click)
	local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", corner = r, z = 0 })
	local gr = Ui.grad(bg, { "232a3c", "11141d" }, 90)
	local st = Ui.stroke(bg, if o.gold then "gold" else "line", if o.gold then 2 else 1.5, 0.1)
	local ic = Comp.icon(b, o.icon or "plus", { size = floor(n * 0.7), a = "c", z = 2 })
	local shade = Ui.frame(b, { s = U(1, 0, 0, 0), a = "b", bg = "05060a", tr = 0.32, corner = r, z = 3 })
	local dim = Ui.frame(b, { s = U(1, 0, 1, 0), bg = "05060a", tr = 1, corner = r, z = 3 })
	local flash = Ui.frame(b, { s = U(1, 0, 1, 0), bg = "fff2c8", tr = 1, corner = r, z = 5 })
	local num = Ui.text(b, "", { size = floor(n * 0.36), font = "black", color = "ffffff", edge = "000000", edgeW = 1.6, x = "c", s = U(1, 0, 1, 0), z = 6 })
	local key
	if o.key and o.key ~= "" then
		local kf = Ui.frame(b, { s = U(0, 0, 0, 15), auto = "x", a = "c", p = U(0.5, 0, 1, -1), bg = "0a0c12", corner = 4, stroke = { "goldDim", 1, 0.3 }, pad = { 4, 0 }, z = 7 })
		key = Ui.text(kf, o.key, { size = 10, font = "bold", color = "goldHi", s = U(0, 0, 1, 0), auto = "x" })
	end
	local c: any = { i = i, frame = b, id = false, left = 0, icon = ic, key = key }
	function c.look(id: string?, icon: string?, color)
		if c.id == (id or "") then return end
		c.id = id or ""
		local col = Theme.color(color or "line")
		if icon then
			Ctl.Icons.set(ic, icon, Theme.shade(col, 0.18))
			ic.ImageTransparency = 0
			gr.Color = ColorSequence.new(Theme.shade(col, -0.68), Theme.shade(col, -0.9))
		else
			Ctl.Icons.set(ic, "plus", "faint")
			ic.ImageTransparency = 0.55
			gr.Color = ColorSequence.new(Theme.bg2, Theme.bg0)
		end
	end
	--- left/total — перезарядка; ok — можно применить; on — включено
	function c.state(left: number, total: number, ok: boolean, on: boolean?)
		local k = if left > 0 and total > 0 then clamp(left / total, 0, 1) else 0
		if k ~= c.k then
			c.k = k
			shade.Size = U(1, 0, k, 0)
			shade.Visible = k > 0
		end
		local t = if left <= 0.05 then "" elseif left < 3 then string.format("%.1f", left) elseif left < 100 then tostring(math.ceil(left)) else Format.time(left)
		if num.Text ~= t then num.Text = t end
		if left <= 0 and c.left > 0 and (c.total or 0) > 1.2 then
			flash.BackgroundTransparency = 0.35
			Ui.tween(flash, 0.4, { BackgroundTransparency = 1 })
		end
		c.left, c.total = left, total
		if ok ~= c.ok then
			c.ok = ok
			dim.BackgroundTransparency = if ok then 1 else 0.45
		end
		on = on or false
		if on ~= c.on then
			c.on = on
			st.Color = if on then Theme.goldHi elseif o.gold then Theme.gold else Theme.line
			st.Thickness = if on or o.gold then 2 else 1.5
		end
	end
	function c.deny()
		flash.BackgroundColor3 = Theme.bad
		flash.BackgroundTransparency = 0.45
		Ui.tween(flash, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function() flash.BackgroundColor3 = Theme.color("fff2c8") end)
	end
	if Ctl.Tip and not o.notip then
		if type(i) == "number" then Ctl.Tip.skill(b, function() return State.barSkill(i) end) end
	end
	return c
end
local function stepCell(c)
	if not (Ctl.Skill and Ctl.Skill.state) then
		local id = State.barSkill(c.i)
		local sk = id and Data.skills[id]
		c.look(id, sk and sk.icon, sk and sk.color)
		c.state(0, 0, true)
		return
	end
	local st = Ctl.Skill.state(c.i)
	local sk = st and st.sk
	c.look(st and st.id, sk and sk.icon, sk and sk.color)
	if st and st.id then c.state(st.left or 0, st.total or 0, st.ok ~= false or st.why == "cd" or st.why == "busy", st.on) else c.state(0, 0, true) end
end
--- Ячейка фляги.
function Hud.flask(parent, i: number, w: number, h: number, o)
	o = o or {}
	local b = Ui.press(parent, { s = U(0, w, 0, h), o = o.o, p = o.p, a = o.a, sound = false }, function()
		if Ctl.Skill and Ctl.Skill.flask then Ctl.Skill.flask(i) end
	end)
	local r = if o.round then w else 7
	local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", corner = r, z = 0 })
	Ui.grad(bg, { "1d2231", "0c0e15" }, 90)
	local st = Ui.stroke(bg, "line", 1.5, 0.1)
	local glow = Ui.frame(b, { s = U(1, 0, 0, 0), a = "b", bg = "ffffff", tr = 0.72, corner = r, z = 1 })
	local ic = Ctl.Slot.icon(b, nil, { s = U(1, -4, 1, -8), a = "c", p = U(0.5, 0, 0.5, -2), z = 2 })
	local num = Ui.text(b, "", { size = 12, font = "black", color = "ffffff", edge = "000000", edgeW = 1.4, x = "r", s = U(1, -4, 0, 14), a = "br", p = U(1, -4, 1, if o.key then -12 else -3), z = 4 })
	if o.key and o.key ~= "" then
		local kf = Ui.frame(b, { s = U(0, 0, 0, 14), auto = "x", a = "c", p = U(0.5, 0, 1, -1), bg = "0a0c12", corner = 4, stroke = { "goldDim", 1, 0.3 }, pad = { 4, 0 }, z = 7 })
		Ui.text(kf, o.key, { size = 10, font = "bold", color = "goldHi", s = U(0, 0, 1, 0), auto = "x" })
	end
	if Ctl.Tip then Ctl.Tip.text(b, function()
		local q = State.char and State.char.flasks[tostring(i)]
		local d = q and Data.flasks[q.id]
		return if d then { Loc.t(d.name) .. " " .. Text.ROMAN[State.char.flaskLvl[d.id] or 1], Loc.t(d.desc), d.color } else { L("Empty flask slot", "Пустая ячейка фляги"), L("Choose a flask in the Hero window", "Флягу можно выбрать в окне «Герой»") }
	end) end
	local c: any = { i = i, frame = b }
	function c.step()
		local q = State.char and State.char.flasks[tostring(i)]
		local id = q and q.id
		if id ~= c.id then
			c.id = id
			Ctl.Slot.setIcon(ic, if id then "flask:" .. id else nil)
			local col = if id then Theme.color(Data.flasks[id].color) else Theme.line
			glow.BackgroundColor3 = col
			st.Color = if id then Theme.shade(col, -0.35) else Theme.line
		end
		if not id then
			num.Text = ""
			glow.Visible = false
			return
		end
		local fs = Ctl.Skill and Ctl.Skill.flaskState and Ctl.Skill.flaskState(i)
		local ch = if fs then fs.ch else q.ch
		num.Text = tostring(floor(ch))
		num.TextColor3 = if ch >= 1 then Color3.new(1, 1, 1) else Theme.bad
		ic.ImageTransparency = if ch >= 1 then 0 else 0.55
		local left, total = fs and fs.left or 0, fs and fs.total or 0
		glow.Visible = left > 0
		if left > 0 and total > 0 then glow.Size = U(1, 0, clamp(left / total, 0, 1), 0) end
	end
	return c
end

---------------------------------------------------------------- временные эффекты
local function buffInfo(id: string)
	local d = Data.buffs[id]
	if d then return d.icon, d.color, Loc.t(d.name), d.bad, d end
	local sk = string.sub(id, 1, 3) == "sk_" and Data.skills[string.sub(id, 4)]
	if sk then return sk.icon, sk.color, Loc.t(sk.name), false, nil, sk end
	local f = Data.flasks[id] or Data.flasks[(string.gsub(id, "^fl_", ""))]
	if f then return f.icon, f.color, Loc.t(f.name), false end
	return nil
end
local function buffRow(parent, n: number, o)
	local row = Ui.frame(parent, o)
	local list = {}
	local api = {}
	function api.step()
		local H = Ctl.Hero
		local now = Ctl.now()
		local cur = {}
		if H and H.buffs then
			for id, b in H.buffs do
				local left = (b.t or 0) - now
				if left > 0 and buffInfo(id) then table.insert(cur, { id, b, left }) end
			end
		end
		table.sort(cur, function(a, b)
			local la, lb = a[3] > 600, b[3] > 600
			if la ~= lb then return la end
			return a[1] < b[1]
		end)
		local seen = {}
		for i, q in cur do
			if i > (o.most or 14) then break end
			local id, b, left = q[1], q[2], q[3]
			seen[id] = true
			local e = list[id]
			if not e then
				local icon, color, name, bad, d, sk = buffInfo(id)
				local col = Theme.color(color)
				local f = Ui.press(row, { s = U(0, n, 0, n), sound = false })
				local bg = Ui.frame(f, { s = U(1, 0, 1, 0), bg = "ffffff", corner = 6, z = 0 })
				Ui.grad(bg, { Theme.shade(col, -0.7), Theme.shade(col, -0.9) }, 90)
				Ui.stroke(bg, if bad then "bad" else "goldDim", 1.5, 0.15)
				Comp.icon(f, icon, { size = floor(n * 0.68), color = Theme.shade(col, 0.2), a = "c", z = 2 })
				local wipe = Ui.frame(f, { s = U(1, 0, 0, 0), bg = "05060a", tr = 0.42, corner = 6, z = 3 })
				local cnt = Ui.text(f, "", { size = 11, font = "black", color = "ffffff", edge = "000000", x = "r", s = U(1, -3, 0, 12), a = "tr", p = U(1, -2, 0, 1), z = 5 })
				local tm = Ui.text(f, "", { size = 10, font = "bold", color = "ffffff", edge = "000000", x = "c", s = U(1, 0, 0, 12), a = "b", p = U(0.5, 0, 1, 1), z = 5 })
				e = { f = f, wipe = wipe, cnt = cnt, tm = tm }
				list[id] = e
				if Ctl.Tip then Ctl.Tip.custom(f, function(box)
					Ui.text(box, name, { size = 15, font = "head", color = color, o = 1 })
					if sk then Ui.text(box, Loc.t(sk.desc), { size = 13, wrap = true, o = 2 }) end
					local cb = Ctl.Hero and Ctl.Hero.buffs[id]
					for j, m in d and d.mods or {} do
						local v = if m[2] == "v" then cb and cb.v or 0 else m[2] * (cb and cb.n or 1)
						if v ~= 0 then Ui.text(box, Text.stat(m[1], v), { size = 13, wrap = true, color = if bad then "bad" else "8fb4ff", o = 2 + j }) end
					end
				end) end
				Ui.pop(f, 0.6)
			end
			e.f.LayoutOrder = i
			local cn = if (b.n or 1) > 1 then tostring(b.n) else ""
			if e.cnt.Text ~= cn then e.cnt.Text = cn end
			local tt = if left > 600 then "" elseif left >= 60 then floor(left / 60) .. L("m", "м") else tostring(math.ceil(left))
			if e.tm.Text ~= tt then e.tm.Text = tt end
			local tot = b.t0 or 0
			e.wipe.Size = U(1, 0, if left > 600 or tot <= 0 then 0 else clamp(1 - left / tot, 0, 1), 0)
		end
		for id, e in list do
			if not seen[id] then
				list[id] = nil
				e.f:Destroy()
			end
		end
	end
	return api
end

---------------------------------------------------------------- босс и цель
local function traitText(e): string
	local l = {}
	for _, t in e.traits or {} do
		local d = Data.elites[t]
		table.insert(l, if d then Theme.rich(Loc.t(d), d.color or "goldHi") else tostring(t))
	end
	return table.concat(l, "  ·  ")
end
local function bossBar(parent, e, w: number, small: boolean)
	local f = Ui.frame(parent, { s = U(0, w, 0, if small then 34 else 58), o = 1 })
	local d = e.def
	Ui.text(f, Loc.t(d.name), { size = if small then 14 else 19, font = "title", color = "goldHi", edge = "000000", edgeW = 1.4, x = "c", s = U(1, 0, 0, if small then 16 else 22), trunc = true })
	local back = Ui.frame(f, { s = U(1, 0, 0, if small then 12 else 17), p = U(0, 0, 0, if small then 18 else 25), bg = "07080c", corner = 4, stroke = { "gold", 1.5, 0.2 } })
	local ghost = Ui.frame(back, { s = U(1, 0, 1, 0), bg = "ffd8a0", corner = 4, z = 1 })
	local fill = Ui.frame(back, { s = U(1, 0, 1, 0), bg = "ffffff", corner = 4, z = 2 })
	Ui.grad(fill, { "ff5a4a", "a01828", "7a1020" }, 90)
	Ui.frame(fill, { s = U(1, 0, 0.4, 0), bg = "ffffff", tr = 0.85, corner = 4 })
	for _, k in { 0.33, 0.66 } do Ui.frame(back, { s = U(0, 2, 1, 0), p = U(k, -1, 0, 0), bg = "000000", tr = 0.35, z = 3 }) end
	for _, x in { 0, 1 } do Ui.frame(back, { s = U(0, 10, 0, 10), a = "c", p = U(x, 0, 0.5, 0), bg = "gold", rot = 45, stroke = { "2a1c08", 1 }, z = 5 }) end
	local tx = Ui.text(back, "", { size = 11, font = "bold", color = "ffffff", edge = "000000", x = "c", s = U(1, 0, 1, 0), z = 6 })
	if not small then Ui.text(f, (if d.title then Loc.t(d.title) .. "  ·  " else "") .. Loc.f("lvl_n", e.lvl), { size = 12, color = "dim", edge = "000000", x = "c", s = U(1, 0, 0, 14), p = U(0, 0, 0, 44) }) end
	local g = 1
	return { f = f, step = function(dt: number)
		local v = clamp(e.hp or 1, 0, 1)
		fill.Size = U(v, 0, 1, 0)
		g = if g < v then v else g + (v - g) * (1 - math.exp(-dt * 2))
		ghost.Size = U(g, 0, 1, 0)
		tx.Text = string.format("%.1f%%", v * 100)
	end }
end
local bosses, targetT, target = {}, 0, nil
local function stepBosses(dt: number)
	local top = parts.top
	if not top then return end
	local E = Ctl.Entities
	local H = Ctl.Hero
	local n = 0
	if E and E.list and H and H.root then
		local p = H.root.Position
		for id, e in E.list do
			if e.boss and e.team == 2 and (e.hp or 0) > 0 and n < 2 then
				local far = (e.x - p.X) ^ 2 + (e.z - p.Z) ^ 2
				-- полоса появляется, когда босс рядом, и держится, пока бой идёт
				if far < 85 ^ 2 or bosses[id] and far < 140 ^ 2 then
					n += 1
					if not bosses[id] then
						bosses[id] = bossBar(top, e, if Ui.compact then 300 else 560, Ui.compact)
						Ui.pop(bosses[id].f, 0.8, 0.35)
					end
					bosses[id].seen = true
				end
			end
		end
	end
	for id, b in bosses do
		if b.seen and b.f.Parent then
			b.seen = nil
			b.step(dt)
		else
			b.f:Destroy()
			bosses[id] = nil
		end
	end
	-- кого видит прицел
	local t = parts.target
	if not t then return end
	local now = os.clock()
	local e = nil
	if E and Ctl.Input and Ctl.Input.aim and n == 0 then
		local _, _, a = Ctl.Input.aim()
		if a and a.team == 2 and (a.hp or 0) > 0 then e = a end
	end
	if e then target, targetT = e, now + 2.2 end
	if target and (now > targetT or (target.hp or 0) <= 0 and now > targetT - 1.8 or n > 0) then target = nil end
	t.f.Visible = target ~= nil
	if target then
		if t.id ~= target.id then
			t.id = target.id
			local d = target.def
			t.name.Text = Loc.t(d.name)
			t.name.TextColor3 = if target.elite then Theme.goldHi else Theme.text
			t.lvl.Text = Loc.f("lvl_short", target.lvl)
			local tr = traitText(target)
			t.tr.Text = tr
			t.tr.Visible = tr ~= ""
			t.bar.set(target.hp or 1, nil, true)
		end
		t.bar.set(target.hp or 0)
	end
end

---------------------------------------------------------------- отряд
local function drawParty()
	local box = parts.party
	if not box then return end
	Ui.clear(box)
	parts.mates = {}
	local pt = State.party
	if not pt then return end
	local small = Ui.compact
	for i, m in pt.members do
		if m[1] == Ctl.uid then continue end
		local cl = Data.classes[m[4]] or Data.classes.warrior
		local f = Ui.press(box, { s = U(0, if small then 128 else 176, 0, if small then 30 else 42), o = i }, function()
			local p = Players:GetPlayerByUserId(m[1])
			local lead = pt.leader == Ctl.uid
			local acts = { { L("Look over", "Осмотреть"), "eye", function() Ctl.Win.open("inspect", { uid = m[1] }) end } }
			if p then table.insert(acts, { L("Trade", "Обмен"), "trade", function() task.spawn(Ctl.ask, "Trade.ask", m[1]) end }) end
			table.insert(acts, { L("Join them", "Перейти к нему"), "portal", function() task.spawn(Ctl.ask, "World.join", m[1]) end })
			if lead then
				table.insert(acts, { L("Make leader", "Сделать вожаком"), "crown", function() task.spawn(Ctl.ask, "Party.lead", m[1]) end })
				table.insert(acts, { L("Remove", "Исключить"), "person_remove", function() task.spawn(Ctl.ask, "Party.kick", m[1]) end, "red" })
			end
			Ctl.Slot.popup(parts.mates[m[1]].f, function(b)
				Ui.text(b, if m[3] ~= "" then m[3] else m[2], { size = 16, font = "head", color = "goldHi", o = 1 })
				Ui.text(b, "@" .. m[2] .. "  ·  " .. Loc.t(cl.name) .. "  ·  " .. Loc.f("lvl_n", m[5]), { size = 13, color = "dim", o = 2 })
			end, acts)
		end)
		local n = if small then 26 else 36
		local ring = Ui.frame(f, { s = U(0, n, 0, n), a = "l", bg = "10131b", corner = n, stroke = { cl.color, 1.5, 0.1 } })
		Comp.icon(ring, "class_" .. cl.id, { size = floor(n * 0.68), color = cl.color, a = "c" })
		if pt.leader == m[1] then Comp.icon(ring, "crown", { size = 13, color = "goldHi", a = "c", p = U(0.5, 0, 0, 0), z = 5 }) end
		local x = n + 7
		Ui.text(f, (if m[3] ~= "" then m[3] else m[2]) .. "  " .. Theme.rich(tostring(m[5]), "dim"), { size = if small then 12 else 13, font = "bold", rich = true, edge = "000000", s = U(1, -x, 0, 15), p = U(0, x, 0, if small then 1 else 4), trunc = true })
		local bar = Comp.bar(f, { s = U(1, -x, 0, if small then 6 else 9), p = U(0, x, 0, if small then 18 else 22), c1 = "hpHi", c2 = "hp" })
		local note = Ui.text(f, "", { size = 11, color = "warn", edge = "000000", s = U(1, -x, 0, 12), p = U(0, x, 0, if small then 17 else 31) })
		parts.mates[m[1]] = { f = f, bar = bar, note = note, ring = ring }
	end
end
local function stepParty()
	for uid, m in parts.mates or {} do
		local p = Players:GetPlayerByUserId(uid)
		local hp = p and p:GetAttribute("HP")
		local dead = p and p:GetAttribute("Dead")
		m.bar.set(if dead then 0 else (hp or 0) / 100)
		local same = p and p:GetAttribute("Space") == Ctl.player:GetAttribute("Space")
		m.note.Text = if not p then L("offline", "не в сети") elseif dead then L("fallen", "пал в бою") elseif not same then L("elsewhere", "в другом месте") else ""
		m.ring.BackgroundColor3 = if dead then Theme.color("3a1014") else Theme.color("10131b")
	end
end

---------------------------------------------------------------- события мира и подземелье
local EVENT = {
	boss = { "event_boss", "ff6b5a" }, rift = { "event_rift", "c080ff" }, eclipse = { "event_eclipse", "a24dff" }, festival = { "event_festival", "ffd86a" },
}
local function drawEvents()
	local box = parts.events
	if not box then return end
	for _, c in box:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	parts.evs = {}
	local i = 0
	for key, ev in events do
		local q = EVENT[ev.k] or EVENT[key]
		if not q then continue end
		i += 1
		local f = Ui.press(box, { s = U(1, 0, 0, if Ui.compact then 22 else 30), o = i }, function()
			if Ctl.Map and Ctl.Map.mark and ev.x then Ctl.Map.mark(ev.x, ev.z) end
			Ctl.Win.open("map", if ev.place then { place = ev.place } elseif ev.x then { x = ev.x, z = ev.z } else nil)
		end)
		local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0b0d14", tr = 0.3, corner = 6, stroke = { q[2], 1, 0.55 }, z = 0 })
		Comp.lively(f, bg)
		Comp.icon(f, q[1], { size = if Ui.compact then 16 else 20, color = q[2], a = "l", p = U(0, 7, 0.5, 0), z = 2 })
		local name = if ev.k == "boss" then Loc.t(Data.monsters[ev.mob].name) elseif ev.k == "rift" then L("Rift of the Abyss", "Разлом Бездны") elseif ev.k == "eclipse" then L("Eclipse", "Затмение") else L("Hearth Festival", "Праздник Очага")
		Ui.text(f, name, { size = 12, font = "bold", color = Theme.shade(Theme.color(q[2]), 0.3), s = U(1, -88, 1, 0), p = U(0, if Ui.compact then 28 else 34, 0, 0), trunc = true, z = 2 })
		local tm = Ui.text(f, "", { size = 12, font = "bold", color = "text", x = "r", s = U(0, 56, 1, 0), a = "tr", p = U(1, -8, 0, 0), z = 2 })
		table.insert(parts.evs, { ev = ev, tm = tm })
		if Ctl.Tip then Ctl.Tip.text(f, function()
			if ev.k == "boss" then return { name, (if ev.place then Loc.t(Data.places[ev.place].name) .. "  ·  " else "") .. Loc.f("lvl_n", ev.lvl), q[2] } end
			if ev.k == "rift" then return { name, L("Hold out against the waves around the tear. Level ", "Выстой против волн вокруг разрыва. Уровень ") .. ev.lvl, q[2] } end
			if ev.k == "eclipse" then return { name, L("Monsters are stronger, loot is richer until the sun returns.", "Монстры сильнее, добыча богаче, пока не вернётся солнце."), q[2] } end
			return { name }
		end) end
	end
end
local function stepEvents()
	local now = Ctl.now()
	for _, q in parts.evs or {} do
		local ev = q.ev
		local t = if ev.k == "boss" and not ev.live then (ev.t0 or now) - now else (ev.t1 or 0) - now
		local s = if t <= 0 then (if ev.live then L("now", "идёт") else "") else (if ev.k == "boss" and not ev.live then L("in ", "через ") else "") .. Format.time(t)
		if q.tm.Text ~= s then q.tm.Text = s end
	end
end
local function drawDungeon()
	local box = parts.dungeon
	if not box then return end
	Ui.clear(box)
	parts.dg = nil
	local info = Ctl.Dungeon and Ctl.Dungeon.info
	box.Visible = info ~= nil
	if not info then return end
	local d = Data.dungeons[info.id]
	local df = Balance.DIFFICULTY[info.diff or 1]
	local small = Ui.compact
	local card = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", bg = "0b0d14", tr = 0.25, corner = 6, stroke = { "goldDim", 1, 0.4 }, list = "y", gap = 3, pad = { 10, 7 } })
	Ui.text(card, Loc.t(d.name), { size = if small then 13 else 15, font = "head", color = d.color or "goldHi", s = U(1, 0, 0, 18), trunc = true, o = 1 })
	Ui.text(card, if (info.tier or 0) > 0 then L("Depth ", "Глубина ") .. info.tier elseif info.trial then L("Trial ", "Испытание ") .. info.trial else Loc.t(df.name) .. "  ·  " .. Loc.f("lvl_short", info.lvl), { size = 12, color = if (info.tier or 0) > 0 then "c080ff" else df.color, s = U(1, 0, 0, 14), o = 2 })
	local row = Ui.frame(card, { s = U(1, 0, 0, 20), o = 3 })
	local hearts = Ui.frame(row, { s = U(1, -60, 1, 0), list = "x", gap = 2, ay = "c" })
	local tm = Ui.text(row, "", { size = 14, font = "bold", color = "text", x = "r", s = U(0, 90, 1, 0), a = "tr", p = U(1, 0, 0, 0) })
	local bar = if info.limit and info.limit > 0 then Comp.bar(card, { s = U(1, 0, 0, 5), o = 4, c1 = "ffd86a", c2 = "c07a2a" }) else nil
	parts.dg = { hearts = hearts, tm = tm, bar = bar, info = info }
end
local function stepDungeon()
	local q = parts.dg
	local info = Ctl.Dungeon and Ctl.Dungeon.info
	if (q and q.info) ~= info then
		drawDungeon()
		q = parts.dg
	end
	if not q then return end
	local lives = info.lives or 0
	if lives ~= q.lives then
		q.lives = lives
		Ui.clear(q.hearts)
		if lives > 6 then
			Comp.icon(q.hearts, "heart", { size = 16, color = "hp", o = 1 })
			Ui.text(q.hearts, "×" .. lives, { size = 13, font = "bold", o = 2 })
		else for i = 1, lives do Comp.icon(q.hearts, "heart", { size = 16, color = "hp", o = i }) end end
		if lives <= 0 then Ui.text(q.hearts, L("No lives left", "Жизней больше нет"), { size = 12, color = "bad" }) end
	end
	local t = if Ctl.Dungeon.time then Ctl.Dungeon.time() else Ctl.now() - (info.t0 or Ctl.now())
	if q.bar then
		local left = info.limit - t
		q.tm.Text = if left >= 0 then Format.time(left) else "-" .. Format.time(-left)
		q.tm.TextColor3 = if left < 0 then Theme.bad elseif left < 60 then Theme.warn else Theme.text
		q.bar.set(left / info.limit)
	else q.tm.Text = Format.time(t) end
end

---------------------------------------------------------------- кнопки окон
local function badges()
	local c, acc = State.char, State.acc
	if not c or not acc then return end
	local W = Ctl.Win
	W.badge("bag", c.attrPts)
	W.badge("tree", (c.passivePts or 0) + (c.ascPts or 0))
	local ready = 0
	local Q = require(S.Game.Quests)
	for id in c.quests.active do if Q.ready(c, id) then ready += 1 end end
	W.badge("quests", ready)
end
local HINTS = {
	{ "attrPts", "bag", "biceps", { "attribute point", "attribute points" }, { "очко атрибутов", "очка атрибутов", "очков атрибутов" } },
	{ "passivePts", "tree", "tree", { "tree point", "tree points" }, { "очко древа", "очка древа", "очков древа" } },
	{ "ascPts", "tree", "asc", { "ascendancy point", "ascendancy points" }, { "очко восхождения", "очка восхождения", "очков восхождения" }, "asc" },
}
local function drawHints()
	local box = parts.hints
	if not box or not State.char then return end
	Ui.clear(box)
	for i, h in HINTS do
		local n = State.char[h[1]] or 0
		if n > 0 then
			local t = if Loc.lang == "ru" then `{n} {Loc.plural(n, h[5][1], h[5][2], h[5][3])}` else `{n} {if n == 1 then h[4][1] else h[4][2]}`
			local b = Comp.button(box, t, { kind = "gold", icon = h[3], h = 28, size = 12, isize = 16, o = i }, function() Ctl.Win.open(h[2], if h[6] then { tab = h[6] } else nil) end)
			b.Name = h[1]
		end
	end
end
local function drawMenu(box)
	parts.menu = {}
	for i, q in Ctl.Win.NAV do
		local b = Ui.press(box, { name = q[1], s = U(0, 38, 0, 38), o = i }, function() Ctl.Win.toggle(q[1]) end)
		local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", tr = 0.12, corner = 7, z = 0 })
		Ui.grad(bg, { "232a3c", "10131b" }, 90)
		Ui.stroke(bg, "line", 1, 0.1)
		Comp.icon(b, q[2], { size = 22, color = "goldHi", a = "c", z = 2 })
		Comp.lively(b, bg)
		if Ctl.Tip then Ctl.Tip.text(b, function()
			local key = keyOf(q[1])
			return { L(q[3], q[4]), if key ~= "" then L("Key: ", "Клавиша: ") .. key else nil }
		end) end
		parts.menu[q[1]] = b
	end
end
local function showBadges()
	for id, b in parts.menu or {} do Comp.badge(b, Ctl.Win.badges[id]) end
	if parts.menuBtn then
		local n = 0
		for _, v in Ctl.Win.badges do n += v end
		Comp.badge(parts.menuBtn, n)
	end
end

---------------------------------------------------------------- сборка
local function column(w: number, x: number)
	-- правый столбик: миникарта, подземелье, события, слежение
	local small = Ui.compact
	local col = Ui.frame(root, { name = "Side", s = U(0, w, 0, 0), auto = "y", a = "tr", p = U(1, -x, 0, if small then 4 else 10), list = "y", gap = if small then 4 else 8, ax = "r" })
	local n = if small then 96 else 190
	local mini = Ui.frame(col, { name = "Mini", s = U(0, n, 0, n + (if small then 0 else 22)), o = 1 })
	Hud.slots.side = col
	Hud.slots.mini = Ui.frame(mini, { s = U(0, n, 0, n) })
	parts.place = Ui.text(mini, "", { size = if small then 11 else 13, font = "head", color = "goldHi", edge = "000000", x = "c", s = U(1, 40, 0, 18), a = "b", p = U(0.5, 0, 1, if small then 8 else 0), z = 6 })
	parts.dungeon = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", o = 2, vis = false })
	parts.events = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 4, o = 3 })
	Hud.slots.track = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6, o = 4 })
end
local function buildBig()
	local N = 116
	local inner = 4 * 42 + 5 * 3 + 14 + 46 + 5 * 52 + 62 + 42 + 7 * 6
	local W = inner + 2 * (N + 12)
	local base = Ui.frame(root, { name = "Bar", s = U(0, W, 0, 150), a = "b", p = U(0.5, 0, 1, -12) })
	-- плита под панелью
	local plate = Ui.frame(base, { s = U(1, -N, 0, 86), a = "b", p = U(0.5, 0, 1, -2), bg = "ffffff", corner = 8, z = 0 })
	Ui.grad(plate, { "1b2030", "0b0d14" }, 90)
	Ui.stroke(plate, "goldDim", 1.5, 0.2)
	Ui.frame(plate, { s = U(1, -60, 0, 1), a = "t", p = U(0.5, 0, 0, 4), bg = "gold", tr = 0.65 })
	parts.hp = orb(base, N, { a = "bl", p = U(0, 6, 1, -6), c1 = "ff6a58", c2 = "8a0f1e", ghost = "ffe0b0", over = "bff0ff", over2 = "4aa8e8", z = 3 })
	parts.mp = orb(base, N, { a = "br", p = U(1, -6, 1, -6), c1 = "6fb0ff", c2 = "10307a", ghost = "8ab8ff", over = "0a0f1c", over2 = "141c30", top = true, z = 3 })
	local row = Ui.frame(base, { s = U(0, inner, 0, 62), a = "b", p = U(0.5, 0, 1, -23), list = "x", gap = 6, ay = "c", ax = "c", z = 2 })
	parts.flasks, parts.cells = {}, {}
	local fl = Ui.frame(row, { s = U(0, 4 * 42 + 9, 0, 56), list = "x", gap = 3, ay = "c", o = 1 })
	for i = 1, 4 do parts.flasks[i] = Hud.flask(fl, i, 42, 54, { o = i, key = keyOf("flask" .. i) }) end
	Ui.frame(row, { s = U(0, 2, 0, 44), bg = "goldDim", tr = 0.6, o = 2 })
	local function open(i: number) return function() Ctl.Win.open("skills", { slot = i }) end end
	table.insert(parts.cells, Hud.cell(row, 0, 46, { o = 3, key = keyOf("attack"), click = open(0) }))
	for i = 1, 5 do table.insert(parts.cells, Hud.cell(row, i, 52, { o = 3 + i, key = keyOf("skill" .. i), click = open(i) })) end
	table.insert(parts.cells, Hud.cell(row, 6, 62, { o = 9, key = keyOf("ult"), click = open(6), gold = true }))
	parts.dodge = Hud.cell(row, "dodge", 42, { o = 10, key = keyOf("dodge"), round = true, notip = true, icon = "dodge" })
	parts.dodge.look("dodge", "dodge", "a0ffe0")
	if Ctl.Tip then Ctl.Tip.text(parts.dodge.frame, { L("Dodge", "Уклонение"), L("A roll through attacks: for an instant nothing can hit you.", "Перекат сквозь удары: на миг тебя ничто не заденет."), "a0ffe0" }) end
	-- опыт
	parts.xp = Comp.bar(base, { s = U(0, inner, 0, 6), a = "b", p = U(0.5, 0, 1, -4), c1 = "c8a0ff", c2 = "7a4ad0", z = 2 })
	local lv = Ui.frame(base, { s = U(0, 40, 0, 18), a = "c", p = U(0.5, 0, 1, -7), bg = "12151f", corner = 6, stroke = { "gold", 1.5, 0.1 }, z = 6 })
	parts.lvl = Ui.text(lv, "", { size = 13, font = "black", color = "goldHi", s = U(1, 0, 1, 0), x = "c" })
	if Ctl.Tip then Ctl.Tip.text(parts.xp.frame, function()
		local need = Balance.xpToNext(State.char.lvl)
		return { Loc.f("lvl_n", State.char.lvl), Format.int(State.char.xp) .. " / " .. Format.int(need) .. "  (" .. floor(State.char.xp / max(1, need) * 100) .. "%)" }
	end) end
	parts.buffs = buffRow(root, 32, { s = U(0, 620, 0, 34), a = "b", p = U(0.5, 0, 1, -118), list = "x", gap = 4, ax = "c", ay = "b" })
	parts.note = Ui.text(root, "", { size = 14, font = "bold", color = "warn", edge = "000000", x = "c", s = U(0, 500, 0, 18), a = "b", p = U(0.5, 0, 1, -158) })
	parts.top = Ui.frame(root, { s = U(0, 600, 0, 0), auto = "y", a = "t", p = U(0.5, 0, 0, 8), list = "y", gap = 6, ax = "c" })
	parts.party = Ui.frame(root, { s = U(0, 180, 0, 0), auto = "y", a = "l", p = U(0, 16, 0.46, 0), list = "y", gap = 8 })
	local corner = Ui.frame(root, { s = U(0, 6 * 38 + 5 * 5, 0, 2 * 38 + 5), a = "br", p = U(1, -14, 1, -14), grid = { 38, 38, 5 } })
	local g = corner:FindFirstChildOfClass("UIGridLayout")
	if g then
		g.HorizontalAlignment = Enum.HorizontalAlignment.Right
		g.StartCorner = Enum.StartCorner.TopLeft
	end
	drawMenu(corner)
	parts.hints = Ui.frame(root, { s = U(0, 260, 0, 0), auto = "y", a = "br", p = U(1, -14, 1, -104), list = "y", gap = 5, ax = "r" })
	column(236, 14)
end
local function buildSmall()
	-- телефон: полосы слева сверху, умения рисует Touch
	local f = Ui.frame(root, { name = "Bars", s = U(0, 232, 0, 50), p = U(0, 6, 0, 4) })
	local ring = Ui.press(f, { s = U(0, 46, 0, 46) }, function() Ctl.Win.open("bag") end)
	Ui.frame(ring, { s = U(1, 0, 1, 0), bg = "10131b", corner = 46, stroke = { "gold", 2, 0.1 }, z = 0 })
	local cl = State.char and Data.classes[State.char.class] or Data.classes.warrior
	Comp.icon(ring, "class_" .. cl.id, { size = 28, color = cl.color, a = "c", z = 2 })
	local lv = Ui.frame(ring, { s = U(0, 26, 0, 15), a = "c", p = U(0.5, 0, 1, -2), bg = "12151f", corner = 5, stroke = { "gold", 1, 0.1 }, z = 4 })
	parts.lvl = Ui.text(lv, "", { size = 11, font = "black", color = "goldHi", s = U(1, 0, 1, 0), x = "c" })
	parts.hpBar = thin(f, { s = U(1, -54, 0, 17), p = U(0, 54, 0, 2), c1 = "hpHi", c2 = "hp", text = "", size = 11 })
	parts.shield = Ui.frame(parts.hpBar.frame, { s = U(0, 0, 0, 4), a = "bl", p = U(0, 0, 1, 0), bg = "barrier", corner = 2, z = 4 })
	parts.mpBar = thin(f, { s = U(1, -54, 0, 13), p = U(0, 54, 0, 22), c1 = "manaHi", c2 = "mana", text = "", size = 10 })
	parts.keep = Ui.frame(parts.mpBar.frame, { s = U(0, 0, 1, 0), a = "r", bg = "05060a", tr = 0.25, corner = 3, z = 3 })
	parts.xp = Comp.bar(f, { s = U(1, -54, 0, 5), p = U(0, 54, 0, 38), c1 = "c8a0ff", c2 = "7a4ad0" })
	parts.buffs = buffRow(root, 26, { s = U(0, 300, 0, 28), p = U(0, 8, 0, 60), list = "x", gap = 3, ay = "t", most = 10 })
	parts.note = Ui.text(root, "", { size = 13, font = "bold", color = "warn", edge = "000000", x = "c", s = U(0, 360, 0, 18), a = "b", p = U(0.5, 0, 1, -60) })
	parts.top = Ui.frame(root, { s = U(0, 320, 0, 0), auto = "y", a = "t", p = U(0.5, 0, 0, 4), list = "y", gap = 4, ax = "c" })
	parts.party = Ui.frame(root, { s = U(0, 130, 0, 0), auto = "y", p = U(0, 8, 0, 94), list = "y", gap = 5 })
	column(176, 6)
	local b = Comp.iconButton(root, "menu", { n = 38, a = "tr", p = U(1, -188, 0, 4) }, function() Ctl.Win.toggle("bag") end)
	parts.menuBtn = b
	parts.hints = Ui.frame(root, { s = U(0, 0, 0, 28), auto = "x", a = "b", p = U(0.5, 0, 1, -6), list = "x", gap = 5 })
end
local function buildTarget()
	local small = Ui.compact
	local w = if small then 210 else 300
	local f = Ui.frame(parts.top, { s = U(0, w, 0, 0), auto = "y", bg = "0b0d14", tr = 0.3, corner = 6, stroke = { "line", 1, 0.2 }, list = "y", gap = 3, pad = { 9, 6 }, vis = false, o = 5 })
	local r = Ui.frame(f, { s = U(1, 0, 0, 16), o = 1 })
	local name = Ui.text(r, "", { size = if small then 12 else 14, font = "bold", s = U(1, -50, 1, 0), trunc = true })
	local lvl = Ui.text(r, "", { size = 12, color = "dim", x = "r", s = U(0, 60, 1, 0), a = "tr", p = U(1, 0, 0, 0) })
	local bar = Comp.bar(f, { s = U(1, 0, 0, if small then 6 else 8), c1 = "ff6a58", c2 = "a01828", o = 2 })
	local tr = Ui.text(f, "", { size = 11, wrap = true, rich = true, x = "c", o = 3 })
	parts.target = { f = f, name = name, lvl = lvl, bar = bar, tr = tr }
end
local function vignette()
	fxRoot = Ui.screen("HudFx", 1, { full = true })
	parts.low = {}
	for _, q in { { U(1, 0, 0.3, 0), "t", 90 }, { U(1, 0, 0.3, 0), "b", 270 }, { U(0.18, 0, 1, 0), "l", 0 }, { U(0.18, 0, 1, 0), "r", 180 } } do
		local e = Ui.frame(fxRoot, { s = q[1], a = q[2], bg = "b0101c", tr = 1 })
		Ui.grad(e, nil, q[3], { 0.25, 1 })
		table.insert(parts.low, e)
	end
end
local lastBuilt
local function rebuild()
	if not State.char then return end
	if not root then root = Ui.screen("Hud", 5) end
	for _, c in root:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	if fxRoot then fxRoot.Parent:Destroy() end
	parts, bosses, target = {}, {}, nil
	Hud.slots = {}
	lastBuilt = `{Loc.lang}{Ui.compact}{Ui.size.X // 1}x{Ui.size.Y // 1}`
	if Ui.compact then buildSmall() else buildBig() end
	buildTarget()
	vignette()
	drawParty()
	drawEvents()
	drawHints()
	badges()
	showBadges()
	root.Visible = Hud.shown
	if Ctl.Map and Ctl.Map.mini then Ctl.guard("Map.mini", Ctl.Map.mini, Hud.slots.mini, Ui.compact) end
	if Ctl.Guide and Ctl.Guide.tracker then Ctl.guard("Guide.tracker", Ctl.Guide.tracker, Hud.slots.track, Ui.compact) end
	if Ctl.Touch and Ctl.Touch.build then Ctl.guard("Touch.build", Ctl.Touch.build) end
end
Hud.rebuild = rebuild

---------------------------------------------------------------- наружу
function Hud.show(on: boolean)
	Hud.shown = on
	if root then root.Visible = on end
	if Ctl.Touch and Ctl.Touch.show then Ctl.Touch.show(on) end
end
local noteN = 0
function Hud.note(t: string, color)
	if not parts.note then return end
	noteN += 1
	local my = noteN
	local n = parts.note
	n.Text = t
	n.TextColor3 = Theme.color(color or "warn")
	n.TextTransparency = 0
	Ui.pop(n, 1.12, 0.12)
	task.delay(1.1, function() if my == noteN and n.Parent then Ui.tween(n, 0.3, { TextTransparency = 1 }) end end)
end
local denied = 0
function Hud.deny(slot, why: string?)
	for _, l in { parts.cells or {}, Ctl.Touch and Ctl.Touch.cells or {} } do for _, c in l do if c.i == slot then c.deny() end end end
	local t = WHY[why]
	if t and os.clock() - denied > 0.5 then
		denied = os.clock()
		Hud.note(Loc.t(t), if why == "mana" then "manaHi" else "warn")
		if Ctl.Audio then Ctl.Audio.ui("error") end
	end
end

---------------------------------------------------------------- жизнь
local hurt, lastHp = 0, 0
function Hud.step(dt: number)
	if not root or not State.char or not parts.lvl then return end
	local H = Ctl.Hero
	local hp, mh, mp, mm, ba, mb, rs = 0, 1, 0, 1, 0, 0, 0
	if H and (H.maxHp or 0) > 0 then hp, mh, mp, mm, ba, mb, rs = H.hp or 0, H.maxHp, H.mp or 0, max(1, H.maxMp or 1), H.barrier or 0, H.maxBarrier or 0, H.reserve or 0 end
	-- удар: краснеют края экрана; мало здоровья — пульсируют
	if hp < lastHp - mh * 0.04 then hurt = min(1, hurt + (lastHp - hp) / mh * 2.5) end
	lastHp = hp
	hurt = max(0, hurt - dt * 1.8)
	local low = if mh > 1 and hp > 0 and hp / mh < 0.35 then (0.35 - hp / mh) / 0.35 * (0.55 + 0.25 * math.sin(os.clock() * 5)) else 0
	local a = 1 - clamp(max(hurt * 0.6, low * 0.7), 0, 0.75)
	if parts.low and math.abs(a - (parts.lowA or 1)) > 0.01 then
		parts.lowA = a
		for _, e in parts.low do e.BackgroundTransparency = a end
	end
	if not root.Visible then return end
	if parts.hp then
		parts.hp.set(hp / mh, if mb > 0 then clamp(ba / mh, 0, 1) else 0, dt)
		parts.mp.set(mp / mm * (1 - rs), rs, dt)
	end
	for _, c in parts.cells or {} do stepCell(c) end
	if parts.dodge and Ctl.Skill and Ctl.Skill.cd then
		local left, total = Ctl.Skill.cd("dodge")
		parts.dodge.state(left or 0, total or 0, true)
	end
	stepBosses(dt)
end
Hud.stepCell = stepCell
function Hud.slow(dt: number)
	if not root or not State.char or not parts.lvl or not root.Visible then return end
	local c = State.char
	local H = Ctl.Hero
	local lv = tostring(c.lvl)
	if parts.lvl.Text ~= lv then parts.lvl.Text = lv end
	parts.xp.set(c.xp / max(1, Balance.xpToNext(c.lvl)))
	if H and (H.maxHp or 0) > 0 then
		local hp, mp = Format.int(max(0, H.hp or 0)), Format.int(max(0, H.mp or 0))
		if parts.hp then
			parts.hp.big.Text, parts.hp.sub.Text = hp, "/ " .. Format.int(H.maxHp)
			parts.hp.ext.Text = if (H.barrier or 0) >= 1 then "+" .. Format.int(H.barrier) else ""
			parts.mp.big.Text, parts.mp.sub.Text = mp, "/ " .. Format.int(H.maxMp)
		else
			parts.hpBar.set((H.hp or 0) / H.maxHp, hp .. " / " .. Format.int(H.maxHp))
			parts.shield.Size = U(clamp((H.barrier or 0) / H.maxHp, 0, 1), 0, 0, 4)
			parts.mpBar.set((H.mp or 0) / max(1, H.maxMp or 1) * (1 - (H.reserve or 0)), mp)
			parts.keep.Size = U(clamp(H.reserve or 0, 0, 1), 0, 1, 0)
		end
	end
	for _, f in parts.flasks or {} do f.step() end
	parts.buffs.step()
	stepParty()
	stepEvents()
	stepDungeon()
	if parts.place then
		local dg = Ctl.Dungeon and Ctl.Dungeon.info
		local pl = Ctl.World and (Ctl.World.place and Data.places[Ctl.World.place] or Ctl.World.region and Data.regions[Ctl.World.region])
		local t = if dg then "" elseif pl then Loc.t(pl.name) else ""
		if parts.place.Text ~= t then parts.place.Text = t end
	end
end
function Hud.init()
	Ctl.Net.on("Event", function(key, ev)
		local was = events[key]
		events[key] = ev
		drawEvents()
		if ev and not was and Ctl.Toast then
			local q = EVENT[ev.k]
			local t = if ev.k == "boss" then L("A great beast stirs: ", "Пробуждается: ") .. Loc.t(Data.monsters[ev.mob].name) elseif ev.k == "rift" then L("A Rift of the Abyss has opened", "Открылся Разлом Бездны") elseif ev.k == "eclipse" then L("The sun goes dark", "Солнце гаснет") else L("The Hearth Festival has begun", "Начался Праздник Очага")
			Ctl.Toast.show(t, { icon = q and q[1], color = q and q[2], time = 5 })
		end
	end)
	Ctl.ev("nocast", function(slot, why) Hud.deny(slot, why) end)
	State.on("party", drawParty)
	for _, k in { "char/attrPts", "char/passivePts", "char/ascPts" } do State.on(k, drawHints) end
	State.on("char", badges)
	Ctl.Win.changed:Connect(showBadges)
	-- большое окно закрывает правый столбец целиком, чтобы он не выглядывал над рамкой
	Ctl.Win.changed:Connect(function()
		local top = Ctl.Win.top
		if Hud.slots.side then Hud.slots.side.Visible = not (top and top.def.full) end
	end)
	Ui.changed:Connect(function()
		if lastBuilt and lastBuilt ~= `{Loc.lang}{Ui.compact}{Ui.size.X // 1}x{Ui.size.Y // 1}` then rebuild() end
	end)
	Loc.changed:Connect(function() if root then rebuild() end end)
	State.playing:Connect(function(c)
		if c then
			for k, v in State.boot and State.boot.events or {} do events[k] = events[k] or v end
			rebuild()
		elseif root then
			root.Parent:Destroy()
			if fxRoot then fxRoot.Parent:Destroy() end
			root, fxRoot, parts, bosses = nil, nil, {}, {}
		end
	end)
	if Ctl.Input and Ctl.Input.modeChanged then Ctl.Input.modeChanged:Connect(function() if root then rebuild() end end) end
end
return Hud
