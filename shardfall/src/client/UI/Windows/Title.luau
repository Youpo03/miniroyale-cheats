--!nonstrict
-- Заставка: продолжить последним героем, выбрать другого или начать заново. Фон, название и осколки рисует src/first/Screen.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Config = require(Ctl.Shared.Config)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local function news()
	Comp.modal(L("What is new", "Что нового"), { w = 560 }, function(body)
		local sc = Comp.scroll(body, { s = U(1, 0, 0, 300), gap = 10, o = 1 })
		local function entry(i: number, head: string, notes)
			local c = Comp.card(sc, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 5, pad = 12, o = i })
			Ui.text(c, head, { size = 16, font = "head", color = "goldHi", o = 1 })
			for k, t in if type(notes) == "table" and notes[1] then notes else { notes } do
				Ui.text(c, "• " .. Loc.t(t), { size = 14, color = "text", wrap = true, o = 1 + k })
			end
		end
		-- самые свежие наборы сверху
		for i = #Data.packs, 1, -1 do
			local p = Data.packs[i]
			entry(#Data.packs - i + 1, `{p.version or p.name}`, p.notes or "")
		end
		entry(99, L("1.0 · The Hearth is lit", "1.0 · Очаг зажжён"), {
			{ en = "The first journey: seven classes, twenty-one subclasses, a story in seven chapters.", ru = "Первое путешествие: семь классов, двадцать один подкласс, история в семи главах." },
			{ en = "Dungeons with seals, the endless Abyss, world bosses and rifts.", ru = "Подземелья с печатями, бездонная Бездна, мировые боссы и разломы." },
			{ en = "Gems, runes, resonances, guilds and trade between players.", ru = "Самоцветы, руны, резонансы, гильдии и обмен между игроками." },
		})
	end)
end
-- крупная кнопка заставки: знак класса, строка и пояснение под ней
local function big(parent, o, fn)
	local b = Comp.button(parent, nil, { s = o.s, kind = o.kind, o = o.o }, fn)
	local row = Ui.frame(b, { s = U(1, 0, 1, 0), list = "x", gap = 14, ax = "c", ay = "c", z = 4 })
	local dark = o.kind == "gold"
	if o.class then Ctl.Flow.medal(row, o.class, o.n, { o = 1 }) elseif o.icon then Comp.icon(row, o.icon, { size = o.n * 0.62, color = if dark then "1a130a" else "gold", o = 1 }) end
	local col = Ui.frame(row, { s = U(0, 0, 0, 0), auto = "xy", list = "y", gap = 1, o = 2 })
	Ui.text(col, o.text, { size = o.size, font = "head", color = if dark then "1a130a" else "goldHi", o = 1 })
	if o.sub then Ui.text(col, o.sub, { size = 13, font = "bold", color = if dark then "4a3416" else "dim", o = 2 }) end
	return b
end
return {
	id = "title", title = { en = "Shardfall", ru = "Shardfall" }, full = true, bare = true, free = true, clear = true,
	build = function(w)
		local Flow = Ctl.Flow
		local list = Flow.heroes()
		local cur = State.boot and State.boot.cur
		if not cur or not State.boot.chars[cur] then cur = list[1] end
		local c = cur and State.boot.chars[cur]
		local small = w.compact
		local wide = if small then 320 else 400
		local col = Ui.frame(w.body, { s = U(0, wide, 0, 0), auto = "y", a = V2(0.5, 0), p = U(0.5, 0, if small then 0.585 else 0.57, 0), list = "y", gap = if small then 8 else 12, ax = "c" })
		local function go(b, fn)
			Comp.enable(b, false)
			fn()
		end
		if c then
			local cls = Data.classes[c.class]
			local b
			b = big(col, { s = U(1, 0, 0, if small then 56 else 74), kind = "gold", class = c.class, n = if small then 40 else 52, size = if small then 18 else 23, text = L("Continue", "Продолжить"), sub = `{Theme.esc(c.name)} · {Loc.t(cls.name)}, {c.lvl} {L("level", "уровень")}`, o = 1 }, function() go(b, w.main) end)
			w.main = function() task.spawn(Flow.play, cur) end
			local row = Ui.frame(col, { s = U(1, 0, 0, if small then 38 else 46), list = "x", gap = 10, o = 2 })
			Comp.button(row, L("Heroes", "Герои"), { s = U(0.5, -5, 1, 0), icon = "hero", size = 15, o = 1 }, function() Flow.go("chars") end)
			Comp.button(row, L("What is new", "Что нового"), { s = U(0.5, -5, 1, 0), icon = "scroll", size = 15, o = 2 }, news)
		else
			w.main = function() Flow.go("create") end
			big(col, { s = U(1, 0, 0, if small then 56 else 74), kind = "gold", icon = "sword", n = if small then 40 else 52, size = if small then 18 else 23, text = L("Begin the journey", "Начать путь"), sub = L("Create your first hero", "Создай своего первого героя"), o = 1 }, w.main)
			Comp.button(col, L("What is new", "Что нового"), { s = U(0.6, 0, 0, if small then 36 else 42), icon = "scroll", size = 15, o = 2 }, news)
		end
		-- язык: имя языка видно и тому, кто не понимает текущий
		local lang = Ui.frame(w.body, { s = U(0, 0, 0, 34), auto = "x", a = "tr", list = "x", gap = 6 })
		for i, q in { { "ru", "Русский" }, { "en", "English" } } do
			Comp.button(lang, q[2], { h = 34, size = 13, kind = if Loc.lang == q[1] then "gold" else "slate", o = i }, function() State.setSetting("lang", q[1]) end)
		end
		Ui.text(w.body, `{Config.VERSION}`, { size = 13, color = "faint", a = "bl", p = U(0, 6, 1, -4) })
		local ev = State.boot and State.boot.events
		if ev and ev.festival then
			local f = Ui.frame(w.body, { s = U(0, 0, 0, 30), auto = "x", list = "x", gap = 8, a = "br", p = U(1, -6, 1, -4) })
			Comp.icon(f, "event_festival", { size = 22, color = "gold", o = 1 })
			Ui.text(f, L("The festival is on in Lasthearth", "В Последнем Очаге праздник"), { size = 14, color = "goldHi", o = 2 })
		end
	end,
}
