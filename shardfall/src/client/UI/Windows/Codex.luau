--!nonstrict
-- Летопись: достижения с наградами, титулы и лучшие игроки. Бестиарий добавится первым обновлением.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format, Text = require(S.Core.Format), require(S.Game.Text)
local U = Ui.U
local POINTS = { 5, 10, 20, 40, 80 }
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

--- Состояние достижения: взято ступеней, достигнуто, счётчик, следующий порог.
local function look(a)
	local v, took, got = State.acc.stats[a.stat] or 0, State.acc.ach[a.id] or 0, 0
	for i, need in a.tiers do if v >= need then got = i end end
	return took, got, v, a.tiers[math.min(took + 1, #a.tiers)]
end
-- лучшие: вид → { когда спросили, список {uid, имя, число} | ключ ошибки }
local tops = {}
local TOP = {
	{ "level", "Level", "Уровень", function(v: number) return L("level ", "уровень ") .. v // 1000 end },
	{ "power", "Gear power", "Сила героя", function(v: number) return Format.int(v) end },
	{ "abyss", "Abyss", "Бездна", function(v: number) return L("tier ", "ярус ") .. v // 10000 .. "  ·  " .. Format.time(math.max(0, 9999 - v % 10000)) end },
}
local MEDAL = { "ffd35a", "d5deea", "e09a5c" }
local function build(w, arg)
	local small = w.compact
	local W = w.size.X
	local tab, busy, sc = "ach", false, nil
	local draw
	local head = Ui.frame(w.body, { s = U(1, 0, 0, if small then 30 else 40) })
	local holder = Ui.frame(w.body, { s = U(1, 0, 1, if small then -34 else -46), p = U(0, 0, 0, if small then 34 else 46) })
	local function claim(list)
		if busy then return end
		busy = true
		task.spawn(function()
			local bag, any = {}, false
			for _, id in list do
				local ok, r = Ctl.ask("Ach.claim", id)
				if not ok then break end
				any = true
				for k, n in r.bag do bag[k] = (bag[k] or 0) + n end
				task.wait(0.22)
			end
			busy = false
			if w.frame.Parent then draw() end
			if any then
				if Ctl.Audio then Ctl.Audio.ui("achieve") end
				Comp.modal(L("Rewards", "Награды"), { w = 420, outside = true }, function(body, close)
					Comp.rewards(body, { bag = bag }, { o = 1 })
					Comp.button(body, L("Good", "Отлично"), { s = U(0, 160, 0, 38), kind = "gold", o = 2 }, close)
				end)
			end
		end)
	end
	local function achievements()
		local pts, ready, all = 0, {}, {}
		for i, a in Data.list.achievements do
			local took, got, v, need = look(a)
			for k = 1, took do pts += POINTS[k] or 0 end
			for _ = took + 1, got do table.insert(ready, a.id) end
			local done = took >= #a.tiers
			table.insert(all, { a = a, took = took, got = got, v = v, need = need, done = done, s = (if got > took then 0 elseif done then 2e6 else 1e6 - math.min(1, v / need) * 1e5) + i })
		end
		table.sort(all, function(x, y) return x.s < y.s end)
		Ui.text(head, `{L("Achievement points", "Очки достижений")}: {Theme.rich(Format.int(pts), "goldHi", true)}`, { size = if small then 14 else 16, rich = true, s = U(1, -240, 1, 0), p = U(0, 4, 0, 0), y = "c" })
		if #ready > 0 then Comp.button(head, `{L("Claim all", "Забрать всё")} · {#ready}`, { s = U(0, 220, 1, -2), a = "tr", p = U(1, 0, 0, 0), kind = "gold", icon = "gift" }, function() claim(ready) end) end
		local cols = 2
		local gw = math.floor((W - 30 - (cols - 1) * 8) / cols)
		local g = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { gw, if small then 58 else 78, 8 } })
		for i, q in all do
			local a = q.a
			local can = q.got > q.took
			local c = Comp.card(g, { o = i, on = can })
			c.Name = a.id
			local n = if small then 32 else 46
			Comp.icon(c, a.icon, { size = n, color = if q.done then "goldHi" elseif can then "goldHi" else "8a93b0", a = "l", p = U(0, 10, 0.5, 0) })
			local x, rw = n + 20, if can then (if small then 92 else 128) else 12
			Ui.text(c, Loc.t(a.name) .. (if q.took > 0 and #a.tiers > 1 then " " .. Text.ROMAN[q.took] else ""), { size = if small then 14 else 16, font = "bold", color = if q.done then "goldHi" else "text", s = U(1, -x - rw, 0, 20), p = U(0, x, 0, if small then 4 else 9), trunc = true })
			Ui.text(c, if q.done then L("Completed", "Выполнено") .. (if a.title then " · " .. Loc.t(a.title) else "") else (string.gsub(Loc.t(a.desc), "{n}", Format.int(q.need))), { size = 12, color = "dim", s = U(1, -x - rw, 0, 16), p = U(0, x, 0, if small then 22 else 31), trunc = true })
			if not q.done then
				local b = Comp.bar(c, { s = U(1, -x - rw, 0, if small then 9 else 13), p = U(0, x, 1, if small then -15 else -23), c1 = "goldHi", c2 = "goldDim", text = if small then nil else `{Format.int(math.min(q.v, q.need))} / {Format.int(q.need)}` })
				b.set(math.min(1, q.v / q.need), nil, true)
			end
			if can then Comp.button(c, L("Claim", "Забрать"), { s = U(0, if small then 80 else 110, 0, if small then 30 else 36), a = "r", p = U(1, -8, 0.5, 0), kind = "gold", size = 13, name = "claim_" .. a.id }, function() claim({ a.id }) end) end
		end
	end
	local function titles()
		Ui.text(head, L("The title is shown over your head. The last tier of an achievement gives it.", "Титул виден над головой. Его даёт последняя ступень достижения."), { size = 13, color = "dim", s = U(1, -8, 1, 0), p = U(0, 4, 0, 0), y = "c", trunc = true })
		local cols = if small then 2 else 3
		local gw = math.floor((W - 30 - (cols - 1) * 8) / cols)
		local g = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { gw, if small then 46 else 56, 8 } })
		local function one(id, t: string, sub: string, has: boolean, o: number)
			local on = State.acc.title == id
			local b = Ui.press(g, { name = "title_" .. tostring(id), o = o }, function()
				if has then task.spawn(Ctl.ask, "Set.title", id) else Ctl.Toast.show(sub, { color = "warn" }) end
			end)
			Comp.card(b, { s = U(1, 0, 1, 0), on = on })
			Ui.text(b, t, { size = if small then 14 else 16, font = "title", color = if on then "goldHi" elseif has then "text" else "faint", s = U(1, -40, 0, 22), p = U(0, 12, 0, if small then 3 else 8), trunc = true, z = 3 })
			Ui.text(b, sub, { size = 12, color = "dim", s = U(1, -40, 0, 16), p = U(0, 12, 0, if small then 25 else 31), trunc = true, z = 3 })
			Comp.icon(b, if on then "check" elseif has then "crown" else "lock", { size = 18, color = if on then "good" elseif has then "gold" else "faint", a = "r", p = U(1, -10, 0.5, 0), z = 3 })
		end
		one(nil, L("No title", "Без титула"), L("Only the name", "Только имя"), true, 0)
		for i, a in Data.list.achievements do
			if a.title then
				local has = State.acc.titles[a.id] == true
				one(a.id, Loc.t(a.title), if has then Loc.t(a.name) else (string.gsub(Loc.t(a.desc), "{n}", Format.int(a.tiers[#a.tiers]))), has, if has then i else i + 100)
			end
		end
	end
	local function top()
		local kind = w.mem.top or "level"
		local row
		for _, q in TOP do if q[1] == kind then row = q end end
		local opts = {}
		for i, q in TOP do opts[i] = { q[1], L(q[2], q[3]) } end
		local quiet = true
		local tt = Comp.tabs(head, opts, { s = U(1, if small then -170 else -220, 1, 0), size = if small then 13 else 15 }, function(v)
			if quiet then return end
			w.mem.top = v
			w.same = false
			draw()
		end)
		tt.select(kind, true)
		quiet = false
		if not small then Ui.text(head, L("Updated every two minutes", "Обновляется раз в две минуты"), { size = 12, color = "faint", s = U(0, 215, 1, 0), a = "tr", p = U(1, -4, 0, 0), x = "r", trunc = true }) end
		local c = tops[kind]
		if not c or os.clock() - c.t > 60 then
			local old = c and c.list
			c = { t = os.clock(), list = old }
			tops[kind] = c
			task.spawn(function()
				local ok, r = Ctl.Net.call("Board.get", kind)
				c.list = if ok then r else c.list or r or "err_service"
				if w.frame.Parent and tab == "top" and (w.mem.top or "level") == kind then draw() end
			end)
		end
		if type(c.list) ~= "table" then
			Comp.empty(sc, "crown", if c.list then Loc.t(c.list) else L("Asking the chroniclers…", "Спрашиваем летописцев…"))
			return
		end
		if #c.list == 0 then
			Comp.empty(sc, "crown", L("Nobody is here yet. Be the first!", "Здесь пока никого. Стань первым!"))
			return
		end
		for i, q in c.list do
			local mine = q[1] == Ctl.uid
			local r = Comp.card(sc, { s = U(1, -4, 0, if small then 34 else 42), o = i, on = mine })
			r.Name = "top" .. i
			Ui.text(r, tostring(i), { size = if i <= 3 then 20 else 15, font = "title", color = MEDAL[i] or "dim", s = U(0, 44, 1, 0), x = "c" })
			Ui.text(r, tostring(q[2]), { size = if small then 14 else 16, font = "bold", color = if mine then "goldHi" else "text", s = U(0.6, -56, 1, 0), p = U(0, 56, 0, 0), trunc = true })
			Ui.text(r, row[4](tonumber(q[3]) or 0), { size = if small then 13 else 15, font = "bold", color = "goldHi", s = U(0.4, -14, 1, 0), a = "tr", p = U(1, -14, 0, 0), x = "r", trunc = true })
		end
	end
	function draw()
		local at = sc and sc.CanvasPosition
		Ui.clear(head)
		Ui.clear(holder)
		sc = Comp.scroll(holder, { pad = { 1, 1, 10, 1 } })
		if tab == "ach" then achievements() elseif tab == "top" then top() else titles() end
		if at and w.same then sc.CanvasPosition = at end
		w.same = true
	end
	local tb
	tb = w:tabs({ { "ach", L("Achievements", "Достижения"), "ach" }, { "titles", L("Titles", "Титулы"), "crown" }, { "top", L("Best heroes", "Лучшие"), "poi_boss" } }, function(id)
		tab = id
		w.same = false
		draw()
	end, arg and arg.tab or "ach")
	w:on("acc", function() task.defer(function() if w.frame.Parent and not busy and tab ~= "top" then draw() end end) end)
	return tb
end
return { id = "codex", title = { en = "Codex", ru = "Летопись" }, icon = "book", w = 1040, h = 640, build = build }
