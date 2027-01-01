--!nonstrict
-- Выбор героя: список слева направо — кукла, её история в цифрах, остальные герои. Ведёт Controllers/Flow.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Format = require(Ctl.Shared.Core.Format)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local function who(c): string
	local cls = Loc.t(Data.classes[c.class].name)
	local a = c.asc and Data.ascendancies[c.asc]
	return if a then `{Loc.t(a.name)} · {cls}` else cls
end
local function played(sec: number): string
	local h = sec // 3600
	return if h > 0 then `{h} {L("h", "ч")}` else `{math.max(1, sec // 60)} {L("min", "мин")}`
end
local function chapter(c): string
	local t = Data.chapters[c.chapter]
	return if t then Loc.t(t) else L("Story complete", "История пройдена")
end
local function remove(w, slot: string, c)
	w.lock = true
	Comp.modal(L("Part with the hero?", "Проститься с героем?"), { w = 460 }, function(body, close)
		body.Destroying:Connect(function() w.lock = nil end)
		Ui.text(body, L(`<b>{Theme.esc(c.name)}</b> will be gone forever together with everything in the bag and on the body. Items in the shared stash stay.`, `<b>{Theme.esc(c.name)}</b> исчезнет навсегда вместе со всем, что на теле и в рюкзаке. Вещи в общем сундуке останутся.`), { wrap = true, rich = true, x = "c", size = 15, o = 1 })
		Ui.text(body, L("To confirm, type the hero's name.", "Чтобы подтвердить, впиши имя героя."), { wrap = true, x = "c", size = 14, color = "dim", o = 2 })
		local yes
		local inp = Comp.input(body, { hint = c.name, max = 20, x = "c", o = 3, live = true }, function(t) if yes then Comp.enable(yes, t == c.name) end end)
		local row = Ui.frame(body, { s = U(1, 0, 0, 38), list = "x", gap = 12, ax = "c", o = 4 })
		Comp.button(row, L("Keep", "Оставить"), { s = U(0, 150, 1, 0), o = 1 }, close)
		yes = Comp.button(row, L("Delete", "Удалить"), { s = U(0, 150, 1, 0), kind = "red", icon = "trash", o = 2, off = true }, function()
			if inp.get() ~= c.name then return end
			Comp.enable(yes, false)
			local ok, r = Ctl.ask("Char.delete", slot, c.name)
			if ok then
				State.boot.chars = r.chars
				if State.boot.cur == slot then State.boot.cur = nil end
				w.mem.slot = nil
			end
			close()
			if ok then Ctl.Flow.go(if #Ctl.Flow.heroes() > 0 then "chars" else "create") end
		end)
	end)
end
return {
	id = "chars", title = { en = "Heroes", ru = "Герои" }, full = true, bare = true, free = true, clear = true,
	build = function(w)
		local Flow = Ctl.Flow
		local small = w.compact
		local W, H = w.size.X, w.size.Y
		local heroes, chars = Flow.heroes(), State.boot.chars
		local side = if small then 330 else 440
		local left = W - side - (if small then 10 else 30)
		-- слева: герой на круге и его история
		local pod = Flow.podium(w.body, { s = U(0, left, 1, if small then -84 else -150), p = U(0, 0, 0, if small then 4 else 20), mark = if small then 260 else 460 })
		local plate = Ui.frame(w.body, { s = U(0, left, 0, if small then 84 else 138), a = "bl", p = U(0, 0, 1, 0), z = 5 })
		local cards = {}
		local play, del
		local function pick(slot: string)
			local c = chars[slot]
			w.mem.slot = slot
			pod.set(c.class, c.look)
			for s, f in cards do f.Mark.Visible = s == slot end
			Ui.clear(plate)
			local col = Ui.frame(plate, { s = U(1, 0, 1, 0), list = "y", gap = if small then 1 else 6, ax = "c", ay = "b" })
			Ui.text(col, c.name, { size = if small then 24 else 38, font = "title", color = "goldHi", edge = "000000", o = 1 })
			Ui.text(col, `{who(c)}, {c.lvl} {L("level", "уровень")}`, { size = if small then 14 else 17, font = "bold", color = Data.classes[c.class].color, edge = "000000", o = 2 })
			local facts = Ui.frame(col, { s = U(1, 0, 0, if small then 20 else 30), list = "x", gap = if small then 14 else 26, ax = "c", ay = "c", o = 3 })
			local function fact(i: number, icon: string, t: string)
				local f = Ui.frame(facts, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 6, ay = "c", o = i })
				Comp.icon(f, icon, { size = if small then 14 else 18, color = "gold", o = 1 })
				Ui.text(f, t, { size = if small then 13 else 15, color = "text", edge = "000000", o = 2 })
			end
			fact(1, "power", Format.int(c.power))
			fact(2, "book", chapter(c))
			if (c.abyss or 0) > 0 then fact(3, "abyss", `{L("Abyss", "Бездна")} {c.abyss}`) end
			fact(4, "clock", played(c.played or 0))
		end
		w.main = function()
			if w.sent or not w.mem.slot then return end
			w.sent = true
			Comp.enable(play, false)
			task.spawn(Flow.play, w.mem.slot)
		end
		-- справа: все ячейки
		local box = Ui.frame(w.body, { s = U(0, side, 1, 0), a = "tr", list = "y", gap = if small then 6 else 12, pad = { 0, if small then 2 else 24, 0, if small then 2 else 20 } })
		local top = Ui.frame(box, { s = U(1, 0, 0, if small then 32 else 40), o = 1 })
		Ui.text(top, L("Your heroes", "Твои герои"), { size = if small then 19 else 27, font = "title", color = "goldHi", s = U(0.6, 0, 1, 0) })
		Comp.button(top, L("Back", "Назад"), { icon = "chev_left", a = "tr", h = if small then 32 else 36, size = 13 }, Flow.back)
		local max = State.acc.charSlots or 6
		local sc = Comp.scroll(box, { s = U(1, 0, 1, if small then -32 - 44 - 12 - 4 else -40 - 58 - 40 - 36 - 44), gap = if small then 6 else 9, o = 2 })
		local rowH = if small then 58 else 82
		for i = 1, max do
			local slot = tostring(i)
			local c = chars[slot]
			local b = Ui.press(sc, { name = "Hero" .. i, s = U(1, 0, 0, rowH), o = if c then i else 100 + i, sound = if c then "tab" else nil }, function()
				if not c then return Flow.go("create") end
				if w.mem.slot == slot and not Ui.touch then return end
				pick(slot)
			end)
			local bg = Comp.card(b, { name = "Bg", s = U(1, 0, 1, 0), tr = if c then 0.08 else 0.55 })
			local mark = Ui.frame(b, { name = "Mark", s = U(1, 0, 1, 0), corner = 6, stroke = { "gold", 2 }, vis = false, z = 6 })
			cards[slot] = b
			mark.Visible = false
			if c then
				local n = rowH - (if small then 14 else 20)
				Flow.medal(b, c.class, n, { p = U(0, if small then 8 else 12, 0.5, 0), a = V2(0, 0.5), z = 3 })
				local col = Ui.frame(b, { s = U(1, -n - 90, 1, 0), p = U(0, n + (if small then 18 else 26), 0, 0), list = "y", gap = 2, ay = "c", z = 3 })
				Ui.text(col, c.name, { size = if small then 15 else 18, font = "bold", s = U(1, 0, 0, if small then 18 else 22), trunc = true, o = 1 })
				Ui.text(col, who(c), { size = 13, color = Data.classes[c.class].color, s = U(1, 0, 0, 17), trunc = true, o = 2 })
				if not small then Ui.text(col, chapter(c), { size = 12, color = "dim", s = U(1, 0, 0, 16), trunc = true, o = 3 }) end
				local lv = Ui.frame(b, { s = U(0, 60, 1, 0), a = "tr", p = U(1, -12, 0, 0), list = "y", gap = 0, ax = "r", ay = "c", z = 3 })
				Ui.text(lv, tostring(c.lvl), { size = if small then 20 else 26, font = "black", color = "goldHi", o = 1 })
				Ui.text(lv, L("level", "уровень"), { size = 11, color = "faint", o = 2 })
			else
				local r = Ui.frame(b, { s = U(1, 0, 1, 0), list = "x", gap = 9, ax = "c", ay = "c", z = 3 })
				Comp.icon(r, "plus", { size = 18, color = "dim", o = 1 })
				Ui.text(r, L("New hero", "Новый герой"), { size = 15, color = "dim", font = "bold", o = 2 })
			end
			Comp.lively(b, bg)
		end
		play = Comp.button(box, L("Enter the world", "Войти в мир"), { s = U(1, 0, 0, if small then 44 else 58), kind = "gold", icon = "play", size = if small then 17 else 21, font = "head", isize = 22, o = 3 }, function() w.main() end)
		del = Comp.button(if small then plate.Parent else box, L("Delete hero", "Удалить героя"), { s = U(0, 150, 0, if small then 30 else 32), kind = "ghost", icon = "trash", size = 13, isize = 15, o = 4, a = if small then "tl" else nil, z = 8 }, function()
			local s = w.mem.slot
			if s and chars[s] then remove(w, s, chars[s]) end
		end)
		local first = w.arg or w.mem.slot or State.boot.cur
		if not first or not chars[first] then first = heroes[1] end
		if first then pick(first) else
			del.Visible = false
			Comp.enable(play, false)
		end
	end,
}
