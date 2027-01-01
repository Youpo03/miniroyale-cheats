--!nonstrict
--[[ Уведомления.
  Toast.show(текст, {color, icon, time, sound})  — строка вверху по центру
  Toast.err(ключ ошибки)                          — красная строка
  Toast.big(заголовок, подпись, {color, icon, time, sound}) — крупная надпись: новый регион, уровень, босс
  Toast.loot(предмет | стопка, число)             — лента добычи справа снизу; Toast.gold(n), Toast.xp(n) складываются
  Toast.ask(id, текст, {icon, yes, no, time}, fn(да?)) — приглашение с кнопками справа; Toast.unask(id) ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S = Ctl.Shared
local Items = require(S.Game.Items)
local Text = require(S.Game.Text)
local Format = require(S.Core.Format)
local Loc = Ctl.Loc
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Toast = {}
local root, top, feed, asks
local function ensure()
	if root and root.Parent and root.Parent.Parent then return end
	root = Ui.screen("Toasts", 40)
	top = Ui.frame(root, { s = U(0, 560, 0, 0), auto = "y", a = "t", p = U(0.5, 0, 0, if Ui.compact then 54 else 92), list = "y", gap = 5, ax = "c" })
	feed = Ui.frame(root, { s = U(0, 270, 0, 300), a = "br", p = U(1, -14, 1, if Ui.compact then -210 else -230), list = "y", gap = 4, ax = "r", ay = "b" })
	asks = Ui.frame(root, { s = U(0, 330, 0, 0), auto = "y", a = "tr", p = U(1, -14, 0, if Ui.compact then 60 else 270), list = "y", gap = 8, ax = "r" })
end
local n = 0
local last = {} -- одинаковые сообщения не повторяем подряд
function Toast.show(t: string, o)
	o = o or {}
	if t == "" then return end
	ensure()
	local now = os.clock()
	if last[t] and last[t][1] > now - 1.2 and last[t][2].Parent then
		Ui.pop(last[t][2], 1.06)
		last[t][1] = now
		return
	end
	n += 1
	local col = Theme.color(o.color or "text")
	local f = Ui.frame(top, { s = U(0, 0, 0, 0), auto = "xy", o = n, max = V2(540, 200) })
	local bg = Ui.frame(f, { auto = "xy", bg = "0b0d14", tr = 0.18, corner = 6, stroke = { col, 1, 0.5 }, pad = { 14, 8 }, list = "x", gap = 8 })
	if o.icon then Comp.icon(bg, o.icon, { size = 18, color = col, o = 1 }) end
	local tx = Ui.text(bg, t, { size = 14, font = "bold", color = col, o = 2, rich = o.rich })
	if (utf8.len(t) or #t) > (if o.rich then 130 else 62) then
		tx.AutomaticSize = Enum.AutomaticSize.Y
		tx.Size = U(0, 470, 0, 0)
		tx.TextWrapped = true
	end
	last[t] = { now, f }
	Ui.pop(f, 0.85)
	if o.sound and Ctl.Audio then Ctl.Audio.ui(o.sound) end
	local all = {}
	for _, c in top:GetChildren() do if c:IsA("GuiObject") then table.insert(all, c) end end
	if #all > 4 then
		table.sort(all, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		all[1]:Destroy()
	end
	task.delay(o.time or 2.6, function()
		if not f.Parent then return end
		for _, d in f:GetDescendants() do
			if d:IsA("TextLabel") then Ui.tween(d, 0.25, { TextTransparency = 1 }) elseif d:IsA("ImageLabel") then Ui.tween(d, 0.25, { ImageTransparency = 1 }) elseif d:IsA("UIStroke") then Ui.tween(d, 0.25, { Transparency = 1 }) end
		end
		Ui.tween(bg, 0.25, { BackgroundTransparency = 1 })
		task.wait(0.28)
		f:Destroy()
	end)
	return f
end
function Toast.err(key)
	if not key then return end
	Toast.show(Loc.t(key), { color = "bad", sound = "error" })
end

---------------------------------------------------------------- крупная надпись
local bigs, busy = {}, nil
local function nextBig()
	if busy and busy.Parent then return end
	busy = nil
	local q = table.remove(bigs, 1)
	if not q then return end
	ensure()
	local o = q[3]
	local col = Theme.color(o.color or "goldHi")
	local f = Ui.frame(root, { s = U(0, 760, 0, 130), a = "c", p = U(0.5, 0, 0.27, 0) })
	busy = f
	local band = Ui.frame(f, { s = U(1, 0, 1, 0), bg = "05060a", tr = 0.25 })
	Ui.grad(band, nil, 0, { 1, 0.25, 0.1, 0.25, 1 })
	local l1 = Ui.frame(f, { s = U(0, 0, 0, Ui.hair()), a = V2(0.5, 0), p = U(0.5, 0, 0, 6), bg = col })
	local l2 = Ui.frame(f, { s = U(0, 0, 0, Ui.hair()), a = V2(0.5, 1), p = U(0.5, 0, 1, -6), bg = col })
	for _, l in { l1, l2 } do Ui.grad(l, nil, 0, { 1, 0, 1 }) end
	local col1 = Ui.frame(f, { s = U(1, 0, 1, 0), list = "y", gap = 4, ax = "c", ay = "c", z = 3 })
	if o.icon then Comp.icon(col1, o.icon, { size = 30, color = col, o = 1 }) end
	local t1 = Ui.text(col1, q[1], { size = if Ui.compact then 28 else 36, font = "title", color = col, edge = "000000", o = 2 })
	local t2 = q[2] and Ui.text(col1, q[2], { size = 15, color = "text", edge = "000000", o = 3, rich = true })
	for _, t in { t1, t2 or nil } do
		t.TextTransparency = 1
		Ui.tween(t, 0.4, { TextTransparency = 0 })
	end
	for _, l in { l1, l2 } do Ui.tween(l, 0.5, { Size = U(0.8, 0, 0, Ui.hair()) }) end
	if o.sound and Ctl.Audio then Ctl.Audio.ui(o.sound) end
	task.delay(o.time or 2.8, function()
		for _, d in f:GetDescendants() do
			if d:IsA("TextLabel") then Ui.tween(d, 0.4, { TextTransparency = 1 })
				local st = d:FindFirstChildOfClass("UIStroke")
				if st then Ui.tween(st, 0.4, { Transparency = 1 }) end
			elseif d:IsA("ImageLabel") then Ui.tween(d, 0.4, { ImageTransparency = 1 }) elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then Ui.tween(d, 0.4, { BackgroundTransparency = 1 }) end
		end
		task.wait(0.45)
		f:Destroy()
		if busy == f then busy = nil end
		nextBig()
	end)
end
--- Большая надпись поверх открытого окна только мешает: сообщаем строкой.
local function covered(): boolean
	local top = Ctl.Win and Ctl.Win.top
	return top ~= nil and not (top.def and top.def.bare)
end
local function asLine(t: string, subt, o)
	Toast.show(t .. (if subt and subt ~= "" then "  ·  " .. string.gsub(subt, "\n", "  ·  ") else ""), { color = o.color, icon = o.icon })
end
function Toast.big(t: string, subt: string?, o)
	if covered() then return asLine(t, subt, o or {}) end
	-- очередь короткая: важнее свежее
	if #bigs >= 3 then table.remove(bigs, 1) end
	table.insert(bigs, { t, subt or false, o or {} })
	nextBig()
end

---------------------------------------------------------------- добыча
local lines = {} -- ключ -> { рамка, надпись, число, время }
local function feedLine(key: string, icon, t: string, color, count: number, fmt, look)
	ensure()
	local e = lines[key]
	if e and e.f.Parent and os.clock() - e.t < 3.2 then
		e.n += count
		e.tx.Text = fmt(e.n)
		e.t = os.clock()
		Ui.pop(e.f, 1.05)
		return
	end
	n += 1
	local col = Theme.color(color)
	local f = Ui.frame(feed, { s = U(0, 0, 0, 34), auto = "x", o = n })
	local bg = Ui.frame(f, { s = U(0, 0, 1, 0), auto = "x", bg = "0b0d14", tr = 0.25, corner = 5, list = "x", gap = 7, pad = { 6, 0, 12, 0 }, stroke = { col, 1, 0.65 } })
	if look and Ctl.Slot then Ctl.Slot.icon(bg, look, { s = U(0, 30, 0, 30), o = 1 }) else Comp.icon(bg, icon, { size = 18, color = col, o = 1 }) end
	local tx = Ui.text(bg, fmt(count), { size = 13, font = "bold", color = col, o = 2 })
	e = { f = f, tx = tx, n = count, t = os.clock() }
	lines[key] = e
	Ui.pop(f, 0.8)
	task.spawn(function()
		while f.Parent and os.clock() - e.t < 3.6 do task.wait(0.3) end
		if lines[key] == e then lines[key] = nil end
		if f.Parent then
			Ui.tween(bg, 0.25, { BackgroundTransparency = 1 })
			Ui.tween(tx, 0.25, { TextTransparency = 1 })
			task.wait(0.26)
			f:Destroy()
		end
	end)
	local all = {}
	for _, c in feed:GetChildren() do if c:IsA("GuiObject") then table.insert(all, c) end end
	if #all > 7 then
		table.sort(all, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		all[1]:Destroy()
	end
end
function Toast.loot(x, count: number?)
	if type(x) == "table" then
		local name = Items.name(x)
		feedLine("item" .. n, nil, name, Ctl.Data.Balance.RARITY[x.r].color, 1, function() return name end, x)
	else
		local name, color = Text.stack(x)
		feedLine(x, nil, name, color, count or 1, function(k) return if k > 1 then name .. " ×" .. k else name end, x)
	end
end
function Toast.gold(k: number) feedLine("gold", "gold", "", "ffd35a", k, function(v) return "+" .. Format.int(v) end) end
function Toast.xp(k: number) feedLine("xp", "xp", "", "c0a0ff", k, function(v) return "+" .. Format.short(v) .. L(" XP", " опыта") end) end

---------------------------------------------------------------- приглашения
local open = {}
function Toast.unask(id: string)
	local q = open[id]
	open[id] = nil
	if q and q.Parent then q:Destroy() end
end
function Toast.ask(id: string, t: string, o, fn)
	ensure()
	Toast.unask(id)
	n += 1
	local f = Comp.panel(asks, { s = U(1, 0, 0, 0), auto = "y", gems = false, o = n, active = true })
	open[id] = f
	local col = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 9, pad = 12, z = 4 })
	local hd = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", o = 1 })
	Comp.icon(hd, o.icon or "info", { size = 26, color = o.color or "goldHi", p = U(0, 0, 0, 2) })
	Ui.text(hd, t, { size = 14, wrap = true, rich = true, s = U(1, -38, 0, 0), auto = "y", p = U(0, 38, 0, 0) })
	local row = Ui.frame(col, { s = U(1, 0, 0, 32), list = "x", gap = 8, ax = "r", o = 2 })
	local done = false
	local function finish(yes: boolean)
		if done then return end
		done = true
		if open[id] == f then open[id] = nil end
		f:Destroy()
		fn(yes)
	end
	Comp.button(row, o.no or L("Decline", "Отклонить"), { o = 1, h = 32 }, function() finish(false) end)
	Comp.button(row, o.yes or L("Accept", "Принять"), { kind = "gold", o = 2, h = 32 }, function() finish(true) end)
	local bar = Ui.frame(f, { s = U(1, -12, 0, 2), a = V2(0, 1), p = U(0, 6, 1, -4), bg = "gold", z = 5 })
	local t0 = o.time or 25
	Ui.tween(bar, t0, { Size = U(0, 0, 0, 2) }, "Linear")
	task.delay(t0, function() if f.Parent then finish(false) end end)
	Ui.pop(f)
	if Ctl.Audio then Ctl.Audio.ui("invite") end
end
function Toast.init()
	Ctl.Net.on("Toast", function(key)
		if key == "to_lost" then Toast.show(Loc.t(key), { color = "warn" }) else Toast.err(key) end
	end)
	if Ctl.Win and Ctl.Win.changed then
		Ctl.Win.changed:Connect(function()
			if not covered() then return end
			if busy then busy.Visible = false end
			for _, q in bigs do asLine(q[1], q[2], q[3]) end
			table.clear(bigs)
		end)
	end
	Ui.changed:Connect(function()
		if root and root.Parent then
			root.Parent:Destroy()
			root = nil
		end
	end)
end
return Toast
