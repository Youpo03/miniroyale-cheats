--!nonstrict
-- Новый герой: семь классов, кукла в стартовом снаряжении, характер боя, подклассы впереди и имя.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Tip = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Tip)
local Items = require(Ctl.Shared.Game.Items)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local DIFF = { { { en = "Easy to learn", ru = "Легко освоить" }, "good" }, { { en = "Takes practice", ru = "Нужна сноровка" }, "warn" }, { { en = "For the curious", ru = "Для опытных" }, "bad" } }
local ATTR = { { "str", "Strength", "Сила", "fire" }, { "dex", "Dexterity", "Ловкость", "good" }, { "int", "Intellect", "Разум", "mana" }, { "vit", "Vitality", "Живучесть", "hp" } }
-- имена из слогов: быстрый выбор для тех, кто не хочет придумывать
local A = { en = { "Ar", "Bel", "Cor", "Dra", "El", "Fen", "Gar", "Hel", "Is", "Kel", "Lor", "Mor", "Nor", "Or", "Ral", "Syl", "Tor", "Val", "Wyn", "Zar" }, ru = { "Ар", "Бел", "Вар", "Гор", "Дра", "Ил", "Кай", "Лор", "Мир", "Нор", "Ор", "Рад", "Сил", "Тар", "Ул", "Фен", "Хель", "Эл", "Яр", "Зор" } }
local B = { en = { "a", "e", "i", "o", "ia", "ae", "u" }, ru = { "а", "е", "и", "о", "ия", "э", "у" } }
local C = { en = { "dan", "ric", "wen", "mir", "th", "ron", "las", "vin", "dor", "nys", "rak", "lian", "gar" }, ru = { "дан", "рик", "вен", "мир", "рон", "лас", "вин", "дор", "нис", "рак", "лиан", "гар", "мар" } }
local function pickOf(t) return t[math.random(#t)] end
local function randomName(): string
	local l = Loc.lang
	return pickOf(A[l] or A.en) .. pickOf(B[l] or B.en) .. pickOf(C[l] or C.en)
end
local function lookOf(class: string)
	local out: any = { c = class }
	for slot, base in Data.classes[class].gear do out[slot] = Items.look({ b = base, r = 1, il = 1 }) end
	return out
end
return {
	id = "create", title = { en = "New hero", ru = "Новый герой" }, full = true, bare = true, free = true, clear = true,
	build = function(w)
		local Flow = Ctl.Flow
		local small = w.compact
		local W, H = w.size.X, w.size.Y
		local listW = if small then 132 else 270
		local sideW = if small then 330 else 450
		local gap = if small then 8 else 24
		local midW = W - listW - sideW - gap * 2
		local cards = {}
		local go, name, side, sideBox
		-- слева: классы
		local left = Ui.frame(w.body, { s = U(0, listW, 1, 0), list = "y", gap = if small then 4 else 9, pad = { 0, if small then 2 else 24, 0, if small then 2 else 20 } })
		Comp.button(left, L("Back", "Назад"), { s = U(1, 0, 0, if small then 32 else 38), icon = "chev_left", size = 13, o = 0 }, Flow.back)
		local n = #Data.list.classes
		local cardH = math.floor((H - (if small then 4 + 32 + n * 4 else 44 + 38 + n * 9)) / n)
		cardH = math.min(cardH, if small then 58 else 104)
		-- середина: герой и имя
		local pod = Flow.podium(w.body, { s = U(0, midW, 1, if small then -92 else -150), p = U(0, listW + gap, 0, if small then 4 else 16), mark = if small then 240 else 440 })
		local foot = Ui.frame(w.body, { s = U(0, math.min(midW, 460), 0, if small then 86 else 128), a = V2(0.5, 1), p = U(0, listW + gap + midW / 2, 1, if small then -2 else -18), list = "y", gap = if small then 6 else 12, ay = "b", z = 6 })
		-- справа: о классе
		side = Comp.panel(w.body, { s = U(0, sideW, 1, if small then -4 else -44), a = "tr", p = U(1, 0, 0, if small then 2 else 24), gems = not small })
		sideBox = Comp.scroll(side, { s = U(1, -12, 1, -12), a = "c", gap = if small then 7 else 11, pad = if small then 8 else 14, z = 4 })
		local function valid(): boolean
			local k = utf8.len(name.get())
			return k ~= nil and k >= 2 and k <= 16
		end
		local function check() Comp.enable(go, not w.sent) end
		local function pick(id: string)
			w.mem.class = id
			local c = Data.classes[id]
			for k, b in cards do b.Mark.Visible = k == id end
			pod.set(id, lookOf(id))
			Ui.clear(sideBox)
			sideBox.CanvasPosition = V2(0, 0)
			local hd = Ui.frame(sideBox, { s = U(1, 0, 0, if small then 30 else 44), o = 1 })
			Ui.text(hd, Loc.t(c.name), { size = if small then 23 else 33, font = "title", color = c.color, s = U(0.62, 0, 1, 0) })
			local df = DIFF[c.diff]
			Comp.tag(hd, Loc.t(df[1]), df[2], { a = "r" })
			Ui.text(sideBox, Loc.t(c.desc), { size = if small then 14 else 16, wrap = true, color = "text", line = 1.1, o = 2 })
			Comp.head(sideBox, L("Attributes", "Атрибуты"), { x = "l", o = 3, size = 14 })
			local at = Ui.frame(sideBox, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 5, o = 4 })
			for i, q in ATTR do
				local r = Ui.frame(at, { s = U(1, 0, 0, if small then 18 else 20), o = i })
				Comp.icon(r, "stat_" .. q[1], { size = 16, color = q[4], a = "l" })
				Ui.text(r, L(q[2], q[3]), { size = 13, color = "dim", s = U(0, 100, 1, 0), p = U(0, 24, 0, 0) })
				local bar = Comp.bar(r, { s = U(1, -168, 0, 9), a = V2(0, 0.5), p = U(0, 126, 0.5, 0), c1 = q[4], c2 = Theme.shade(Theme.color(q[4]), -0.35) })
				bar.set(c.attr[q[1]] / 26, nil, true)
				Ui.text(r, tostring(c.attr[q[1]]), { size = 13, font = "bold", s = U(0, 34, 1, 0), a = "tr", x = "r" })
			end
			Comp.head(sideBox, L("First skill", "Первое умение"), { x = "l", o = 5, size = 14 })
			for i, sid in c.skills do
				local sk = Data.skills[sid]
				local r = Comp.well(sideBox, { s = U(1, 0, 0, if small then 48 else 58), o = 5 + i })
				local ic = Ui.frame(r, { s = U(0, if small then 36 else 44, 0, if small then 36 else 44), a = V2(0, 0.5), p = U(0, 7, 0.5, 0), bg = "1b2030", corner = 6, stroke = { c.color, 1, 0.3 } })
				Comp.icon(ic, sk.icon, { size = if small then 26 else 32, a = "c", color = sk.color or Theme[sk.dt or ""] and sk.dt or "goldHi" })
				local col = Ui.frame(r, { s = U(1, if small then -58 else -66, 1, 0), p = U(0, if small then 52 else 60, 0, 0), list = "y", gap = 1, ay = "c" })
				Ui.text(col, Loc.t(sk.name), { size = 15, font = "bold", s = U(1, 0, 0, 18), trunc = true, o = 1 })
				Ui.text(col, L("Hover to see the details", "Наведи, чтобы узнать подробности"), { size = 12, color = "faint", s = U(1, 0, 0, 15), trunc = true, o = 2, vis = not Ui.touch })
				Tip.custom(r, function(box) Tip.fill.skill(box, sid) end, { w = 320 })
			end
			Comp.head(sideBox, L("Ahead on the way", "Умения впереди"), { x = "l", o = 8, size = 14 })
			local more = Ui.frame(sideBox, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = if small then 5 else 7, wrap = true, o = 9 })
			for i, sk in Data.skillsByClass[id] do
				if sk.hid or table.find(c.skills, sk.id) then continue end
				local f = Ui.press(more, { s = U(0, if small then 34 else 42, 0, if small then 34 else 42), bg = "141824", corner = 6, stroke = { "line", 1 }, o = i, sound = false })
				Comp.icon(f, sk.icon, { size = if small then 24 else 30, a = "c", color = sk.color or "goldHi" })
				Ui.text(f, tostring(sk.lvl), { size = 11, exact = true, font = "bold", color = "dim", a = "br", p = U(1, -3, 1, -1), edge = "000000", z = 3 })
				Tip.custom(f, function(box) Tip.fill.skill(box, sk.id) end, { w = 320 })
			end
			Comp.head(sideBox, L("Paths from level 30", "Пути с 30 уровня"), { x = "l", o = 10, size = 14 })
			for i, a in Data.ascByClass[id] or {} do
				local r = Ui.frame(sideBox, { s = U(1, 0, 0, if small then 36 else 44), o = 10 + i })
				Comp.icon(r, a.icon, { size = if small then 26 else 32, color = a.color, a = "l" })
				local col = Ui.frame(r, { s = U(1, -46, 1, 0), p = U(0, if small then 38 else 46, 0, 0), list = "y", gap = 0, ay = "c" })
				Ui.text(col, Loc.t(a.name), { size = 15, font = "bold", color = a.color, s = U(1, 0, 0, 18), trunc = true, o = 1 })
				Ui.text(col, Loc.t(a.desc), { size = 13, color = "dim", s = U(1, 0, 0, 16), trunc = true, o = 2 })
			end
		end
		for i, c in Data.list.classes do
			local b = Ui.press(left, { name = c.id, s = U(1, 0, 0, cardH), o = i, sound = "tab" }, function() if w.mem.class ~= c.id then pick(c.id) end end)
			local bg = Comp.card(b, { name = "Bg", s = U(1, 0, 1, 0), tr = 0.08 })
			Ui.frame(b, { name = "Mark", s = U(1, 0, 1, 0), corner = 6, stroke = { c.color, 2 }, vis = false, z = 6 })
			local m = cardH - (if small then 12 else 24)
			Flow.medal(b, c.id, m, { a = V2(0, 0.5), p = U(0, if small then 5 else 12, 0.5, 0), z = 3 })
			local x = m + (if small then 11 else 26)
			local col = Ui.frame(b, { s = U(1, -x - 4, 1, 0), p = U(0, x, 0, 0), list = "y", gap = 4, ay = "c", z = 3 })
			Ui.text(col, Loc.t(c.name), { size = if small then 12 else 18, exact = small, font = "bold", s = U(1, 0, 0, if small then 30 else 22), wrap = small, y = "c", trunc = not small, o = 1 })
			if not small then
				local dots = Ui.frame(col, { s = U(1, 0, 0, 8), list = "x", gap = 5, o = 2 })
				for k = 1, 3 do Ui.frame(dots, { s = U(0, 8, 0, 8), corner = 4, bg = if k <= c.diff then DIFF[c.diff][2] else "3a4052", o = k }) end
			end
			cards[c.id] = b
			Comp.lively(b, bg)
		end
		local row = Ui.frame(foot, { s = U(1, 0, 0, if small then 36 else 44), o = 1 })
		name = Comp.input(row, { s = U(1, if small then -42 else -52, 1, 0), hint = L("Hero's name", "Имя героя"), max = 16, x = "c", size = if small then 16 else 18, text = w.mem.name or "", live = true }, function(t)
			w.mem.name = t
		end)
		Comp.iconButton(row, "dice", { n = if small then 36 else 44, a = "tr", tip = L("Random name", "Случайное имя") }, function() name.set(randomName()) end)
		w.main = function()
			if w.sent then return end
			if not valid() then
				Ctl.Toast.show(L("Give your hero a name: 2 to 16 letters", "Дай герою имя: от 2 до 16 букв"), { color = "warn" })
				if not Ui.touch then name.box:CaptureFocus() end
				return
			end
			w.sent = true
			check()
			local ok, r = Ctl.ask("Char.create", name.get(), w.mem.class)
			w.sent = nil
			if not ok then
				if go.Parent then check() end
				return
			end
			State.boot.chars = r.chars
			w.mem.name = nil
			Flow.play(r.slot)
		end
		go = Comp.button(foot, L("Begin the journey", "Начать путь"), { s = U(1, 0, 0, if small then 42 else 58), kind = "gold", icon = "play", font = "head", size = if small then 17 else 21, o = 2 }, function() w.main() end)
		check()
		pick(if w.mem.class and Data.classes[w.mem.class] then w.mem.class else Data.list.classes[1].id)
	end,
}
