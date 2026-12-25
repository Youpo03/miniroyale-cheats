--!nonstrict
--[[ Итог похода: result{итог из Dg done} — победа, result{fail=причина, id, diff, tier, trial} — поражение. ]]
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local S, Data, Loc = Ctl.Shared, Ctl.Data, Ctl.Loc
local Format = require(S.Core.Format)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local FAIL = { lives = { "No lives left", "Жизни кончились" }, time = { "Time is up", "Время вышло" }, dead = { "The hero has fallen", "Герой пал" }, wipe = { "The party has fallen", "Отряд пал" } }
local TIPS = {
	{ "Improve your gear with a smith and put gems into empty sockets.", "Улучши вещи у кузнеца и вставь самоцветы в пустые гнёзда." },
	{ "Spend free attribute and tree points before the next try.", "Вложи свободные очки характеристик и древа перед новой попыткой." },
	{ "Raise resistances to the damage of this place.", "Подними сопротивление тому урону, которым тут бьют." },
	{ "Call a friend: a party shares revivals.", "Позови друга: у отряда общий запас возрождений." },
}

local function rays(parent, color)
	local hub = Ui.frame(parent, { s = U(0, 0, 0, 0), p = U(0.5, 0, 0, 40), z = 0 })
	for i = 0, 11 do
		local r = Ui.frame(hub, { s = U(0, 620, 0, if i % 2 == 0 then 26 else 12), a = V2(0.5, 0.5), bg = color, rot = i * 15, z = 0 })
		Ui.grad(r, nil, 0, { 1, 0.86, 1 })
	end
	task.spawn(function()
		while hub.Parent do
			hub.Rotation = (os.clock() * 5) % 360
			task.wait(1 / 30)
		end
	end)
end

local function build(w, sum)
	sum = sum or {}
	local small = w.compact
	local win = not sum.fail
	local id = sum.id or "burrows"
	local d = Data.dungeons[id] or Data.dungeons.burrows
	local tier, trial = sum.tier, sum.trial
	local W, H = w.size.X, w.size.Y
	local back = Ui.frame(w.body, { s = U(1, 0, 1, 0), clip = true, corner = 8 })
	local tint = Ui.frame(back, { s = U(1, 0, 1, 0), bg = if win then "d8a040" else "8a2020", corner = 8, z = 0 })
	Ui.grad(tint, nil, 90, { 0.72, 0.99 })
	if win then rays(back, "ffdc8a") end

	local top = Ui.frame(back, { s = U(1, 0, 0, if small then 66 else 126), list = "y", gap = 2, ax = "c", ay = "c", z = 3 })
	local title = Ui.text(top, if win then L("VICTORY", "ПОБЕДА") else L("DEFEAT", "ПОРАЖЕНИЕ"), { size = if small then 34 else 56, font = "title", color = if win then "ffe2a0" else "f07068", edge = "000000", edgeW = 2, o = 1 })
	Ui.pop(title, 0.4, 0.45)
	local what = if d.endless then L("tier ", "ярус ") .. (tier or 1) elseif d.trial then L("trial ", "испытание ") .. (trial or 1) else Loc.t(Balance.DIFFICULTY[sum.diff or 1].name)
	Ui.text(top, `{Theme.rich(Theme.esc(Loc.t(d.name)), d.color, true)}  ·  {what}`, { size = if small then 14 else 18, rich = true, o = 2 })

	local bh = if small then 40 else 50
	local list = Comp.scroll(back, { s = U(1, 0, 1, -(if small then 66 else 126) - bh - 10), p = U(0, 0, 0, if small then 66 else 126), gap = if small then 6 else 10, ax = "c", z = 3 })
	local cw = math.min(W - 24, 660)

	if win then
		local time = Ui.frame(list, { s = U(0, cw, 0, if small then 46 else 64), list = "x", gap = if small then 26 else 48, ax = "c", ay = "c", o = 1 })
		local function big(order: number, label: string, value: string, color)
			local c = Ui.frame(time, { s = U(0, if small then 150 else 180, 1, 0), list = "y", gap = 0, ax = "c", ay = "c", o = order })
			Ui.text(c, value, { size = if small then 22 else 32, font = "black", color = color, o = 1 })
			Ui.text(c, label, { size = 12, color = "dim", o = 2 })
		end
		local t = sum.time or 0
		big(1, if sum.record then L("new record!", "новый рекорд!") else L("time", "время"), Format.time(t), if sum.record then "good" else "goldHi")
		big(2, L("monsters slain", "монстров убито"), Format.int(sum.kills or 0), "text")
		if sum.limit then big(3, if sum.inTime then L("made it in time", "успели вовремя") else L("too slow for the next tier", "не успели: ярус не открыт"), Format.time(sum.limit), if sum.inTime then "good" else "bad") end

		local rows = sum.list or {}
		local card = Comp.card(list, { s = U(0, cw, 0, 0), auto = "y", o = 2 })
		local col = Ui.frame(card, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 2, pad = { 10, 6 } })
		local function row(order: number, icon, color, name: string, k, deaths, head: boolean?)
			local r = Ui.frame(col, { s = U(1, 0, 0, if head then 16 else 26), o = order })
			if icon then Comp.icon(r, icon, { size = 20, color = color, p = U(0, 2, 0.5, 0), a = V2(0, 0.5) }) end
			local c = if head then "faint" else "text"
			Ui.text(r, name, { size = if head then 12 else 14, font = "bold", color = c, p = U(0, 30, 0, 0), s = U(0.6, -30, 1, 0), trunc = true })
			Ui.text(r, tostring(k), { size = if head then 12 else 14, color = c, p = U(0.6, 0, 0, 0), s = U(0.2, 0, 1, 0), x = "r" })
			Ui.text(r, tostring(deaths), { size = if head then 12 else 14, color = if head then "faint" elseif deaths ~= 0 then "bad" else "good", p = U(0.8, 0, 0, 0), s = U(0.2, -4, 1, 0), x = "r" })
		end
		row(0, nil, nil, L("Hero", "Герой"), L("Kills", "Убито"), L("Falls", "Падений"), true)
		table.sort(rows, function(a, b) return a.kills > b.kills end)
		for i, q in rows do row(i, "class_" .. q.class, Data.classes[q.class].color, q.name, q.kills, q.deaths) end

		if sum.bag or sum.asc then
			local prize = Comp.card(list, { s = U(0, cw, 0, 0), auto = "y", on = true, o = 3 })
			local c = Ui.frame(prize, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6, pad = { 12, 8 }, ax = "c" })
			Comp.head(c, if sum.asc then L("Ascension", "Восхождение") else L("First victory reward", "Награда за первую победу"), { o = 1 })
			if sum.bag then Comp.rewards(c, { bag = sum.bag }, { o = 2 }) end
			if sum.asc then Ui.text(c, L("+2 ascension points. Spend them in the tree window, «Ascension» tab.", "+2 очка восхождения. Вложи их в окне древа, вкладка «Восхождение»."), { size = 14, color = "goldHi", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y", o = 3 }) end
		end
		local hint = Ui.frame(list, { s = U(0, cw, 0, 0), auto = "y", o = 4 })
		Ui.text(hint, if d.endless and sum.first then L("A new Abyss record! Your chest waits in the boss hall.", "Новый рекорд Бездны! Твой сундук ждёт в зале владыки.")
			else L("Your chest waits in the boss hall. Open it before leaving.", "Твой сундук ждёт в зале владыки — открой его перед уходом."), { size = 13, color = "warn", wrap = true, x = "c", s = U(1, 0, 0, 0), auto = "y" })
	else
		local f = FAIL[type(sum.fail) == "string" and sum.fail or ""] or { "The expedition is over", "Поход окончен" }
		Comp.icon(list, "skull", { size = if small then 44 else 76, color = "e06058", o = 1 })
		Ui.text(list, L(f[1], f[2]), { size = if small then 18 else 24, font = "head", color = "text", s = U(0, cw, 0, if small then 24 else 32), x = "c", o = 2 })
		local card = Comp.card(list, { s = U(0, cw, 0, 0), auto = "y", o = 3 })
		local col = Ui.frame(card, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 6, pad = 12 })
		Comp.head(col, L("What helps", "Что поможет"), { o = 1 })
		for i, t in TIPS do Ui.text(col, "◆ " .. L(t[1], t[2]), { size = 14, color = "dim", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 1 + i }) end
	end

	local bar = Ui.frame(back, { s = U(1, 0, 0, bh), a = V2(0, 1), p = U(0, 0, 1, -2), list = "x", gap = 10, ax = "c", z = 5 })
	local bw = math.min(220, math.floor((W - 40) / 3))
	local busy = false
	local function button(order: number, t: string, kind: string, fn)
		return Comp.button(bar, t, { s = U(0, bw, 1, -6), kind = kind, o = order, size = if small then 14 else 16 }, function()
			if busy then return end
			fn()
		end)
	end
	local function leave(again: boolean)
		busy = true
		task.spawn(function()
			local ok = if (Ctl.player:GetAttribute("Dungeon") or 0) ~= 0 then (Ctl.ask("Dungeon.leave")) else true
			busy = false
			if not ok then return end
			Ctl.Win.close("result")
			if again then
				task.wait(0.6)
				Ctl.Win.open("dungeon", { id = id, diff = sum.diff, tier = tier })
			end
		end)
	end
	button(1, L("Leave", "Выйти в мир"), "slate", function() leave(false) end)
	if win then
		button(2, L("Collect the loot", "Забрать добычу"), if d.endless and sum.inTime then "slate" else "gold", function() Ctl.Win.close("result") end)
		if d.endless and sum.inTime then
			button(3, L("Deeper: tier ", "Глубже: ярус ") .. ((tier or 1) + 1), "gold", function()
				busy = true
				task.spawn(function()
					local ok = Ctl.ask("Dungeon.next")
					busy = false
					if ok then Ctl.Win.close("result") end
				end)
			end)
		elseif not d.trial then
			button(3, L("Run again", "Ещё раз"), "slate", function() leave(true) end)
		end
	else
		button(2, L("Try again", "Попробовать снова"), "gold", function() leave(true) end)
	end
end

return {
	id = "result", title = { en = "Expedition results", ru = "Итог похода" }, icon = "seals", w = 760, h = 640,
	build = build,
}
