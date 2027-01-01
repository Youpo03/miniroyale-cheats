--!nonstrict
-- Панель владельца (F8): выдать, перенестись, разбудить босса. Каждая кнопка — команда службы Admin, её же можно набрать вручную.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Costs, Text = require(S.Game.Costs), require(S.Game.Text)
local U = Ui.U
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local log = {} -- последние ответы сервера
local function opts(list, filter)
	local out = {}
	for _, d in list do if not filter or filter(d) then table.insert(out, { d.id, Loc.t(d.name) }) end end
	return out
end
local function build(w)
	local small = w.compact
	local LW = math.floor(w.size.X * 0.62)
	local sc = Comp.scroll(w.body, { s = U(0, LW, 1, 0), gap = 6, pad = { 2, 2, 10, 2 } })
	local right = Comp.well(w.body, { s = U(1, -LW - 12, 1, 0), a = "tr", p = U(1, 0, 0, 0) })
	local out = Comp.scroll(right, { s = U(1, -12, 1, -50), p = U(0, 6, 0, 6), gap = 3 })
	local n = 0
	local function show(line: string, color)
		n += 1
		Ui.text(out, line, { size = 13, font = "mono", color = color, wrap = true, s = U(1, 0, 0, 0), auto = "y", o = n })
		task.defer(function() if out.Parent then out.CanvasPosition = Ui.V2(0, 1e5) end end)
	end
	local function run(line: string)
		task.spawn(function()
			local ok, r = Ctl.quiet("Admin", line)
			for _, q in { { "> " .. line, "goldHi" }, { if ok then tostring(r) else Loc.t(tostring(r)), if ok then "text" else "bad" } } do
				table.insert(log, q)
				if #log > 60 then table.remove(log, 1) end
				if w.frame.Parent then show(q[1], q[2]) end
			end
		end)
	end
	for _, q in log do show(q[1], q[2]) end
	local cmd
	cmd = Comp.input(right, { s = U(1, -12, 0, 34), a = "b", p = U(0.5, 0, 1, -6), hint = L("Command, help — list", "Команда, help — список"), max = 120 }, function(t)
		if t ~= "" then
			cmd.set("")
			run(t)
		end
	end)
	local o = 0
	local function group(t: string)
		o += 1
		Comp.head(sc, t, { x = "l", size = 15, o = o })
		o += 1
		return Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", list = "x", wrap = true, gap = 6, ay = "c", o = o })
	end
	local k = 0
	local function b(g, t: string, line, kind: string?)
		k += 1
		Comp.button(g, t, { h = 32, size = 13, kind = kind, o = k }, function() run(if type(line) == "function" then line() else line) end)
	end
	local function pick(g, list, wide: number?)
		k += 1
		return Comp.pick(g, list, list[1][1], { s = U(0, wide or 220, 0, 32), o = k })
	end
	local function val(p, list) return list[p.i][1] end
	local g = group(L("Hero", "Герой"))
	k += 1
	local lvl = Comp.number(g, { min = 1, max = S.Config and require(S.Config).MAX_LEVEL or 100, value = State.char.lvl, s = U(0, 130, 0, 32), o = k })
	b(g, L("Set level", "Задать уровень"), function() return "level " .. lvl.v end, "gold")
	b(g, L("Gold 100k", "Золото 100 тыс."), "gold 100000")
	b(g, L("Heal", "Вылечить"), "heal")
	b(g, L("God mode", "Бессмертие"), "god")
	b(g, L("All skills", "Все умения"), "skills")
	b(g, L("+10 tree points", "+10 очков древа"), "points 10")
	b(g, L("Speed ×2", "Скорость ×2"), "speed 32")
	b(g, L("Story step", "Шаг сюжета"), "quest")
	b(g, L("Everything at once", "Всё сразу"), "unlock", "gold")
	g = group(L("Things", "Вещи"))
	local kinds, rar = {}, {}
	for _, id in Costs.GAMBLE do
		local name = id
		for _, d in Data.list.bases do if d.kind == id or d.slot == id then name = Text.kind(d) break end end
		table.insert(kinds, { id, name })
	end
	for i, r in Data.Balance.RARITY do table.insert(rar, { i, Loc.t(r.name) }) end
	local p1, p2 = pick(g, kinds), pick(g, rar, 180)
	p2.set(4)
	b(g, L("Create", "Создать"), function() return `item {val(p1, kinds)} {State.char.lvl} {val(p2, rar)}` end, "gold")
	local uniq = opts(Data.list.uniques)
	local p3 = pick(g, uniq, 300)
	b(g, L("Give unique", "Дать уникальную"), function() return "unique " .. val(p3, uniq) end, "gold")
	local sets = opts(Data.list.sets)
	local p4 = pick(g, sets, 300)
	b(g, L("Give the set", "Дать часть комплекта"), function() return `set {val(p4, sets)} {math.random(1, 4)}` end, "gold")
	local mats = opts(Data.list.materials)
	local p5 = pick(g, mats, 300)
	b(g, "+20", function() return `bag {val(p5, mats)} 20` end, "gold")
	g = group(L("World", "Мир"))
	local places = opts(Data.list.places)
	local p6 = pick(g, places, 300)
	b(g, L("Teleport", "Перенестись"), function() return "tp " .. val(p6, places) end, "gold")
	b(g, L("Open the map", "Открыть карту"), "wp")
	local bosses = opts(Data.list.places, function(d) return d.boss ~= nil end)
	local p7 = pick(g, bosses, 300)
	b(g, L("Wake the boss", "Разбудить босса"), function() return "boss " .. val(p7, bosses) end, "gold")
	b(g, L("Rift", "Разлом"), "rift")
	b(g, L("Eclipse", "Затмение"), "eclipse")
	b(g, L("Slay all nearby", "Убить всех рядом"), "kill", "red")
	local mobs = opts(Data.list.monsters)
	local p8 = pick(g, mobs, 300)
	b(g, L("Summon 3", "Призвать 3"), function() return `spawn {val(p8, mobs)} 3` end, "gold")
	g = group(L("Dungeons", "Подземелья"))
	local dgs, diff = opts(Data.list.dungeons, function(d) return d.id ~= "abyss" and d.id ~= "trial" end), {}
	for i, d in Data.Balance.DIFFICULTY do table.insert(diff, { i, Loc.t(d.name) }) end
	local p9, p10 = pick(g, dgs, 300), pick(g, diff, 180)
	b(g, L("Enter", "Войти"), function() return `dungeon {val(p9, dgs)} {val(p10, diff)}` end, "gold")
	k += 1
	local tier = Comp.number(g, { min = 1, max = 200, value = 1, s = U(0, 130, 0, 32), o = k })
	b(g, L("Abyss", "Бездна"), function() return "abyss " .. tier.v end, "gold")
	b(g, L("Trial", "Испытание"), "trial")
	b(g, L("Win at once", "Сразу победить"), "win", "red")
	if #log == 0 then show(L("Only the owner of the game sees this panel.", "Эту панель видит только владелец игры."), "dim") end
	local _ = small, Theme
end
return { id = "admin", title = { en = "Owner's panel", ru = "Панель владельца" }, icon = "crown", w = 1120, h = 660, build = build }
