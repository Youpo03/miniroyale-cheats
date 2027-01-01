--!nonstrict
-- Гибель: кто сразил, что потеряно, сколько жизней у отряда и кнопка возвращения. Открывает Controllers/Flow.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp = require(UI.Ui), require(UI.Comp)
local Format = require(Ctl.Shared.Core.Format)
local Data, Loc, Net = Ctl.Data, Ctl.Loc, Ctl.Net
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local WORDS = {
	{ "The Hearth does not let its own go so easily.", "Очаг не отпускает своих так просто." },
	{ "The Shard is still warm. So you are too.", "Осколок ещё тёплый. Значит, и ты тоже." },
	{ "Someone down there was very surprised to see you back.", "Кое-кто внизу очень удивится, увидев тебя снова." },
	{ "Remember what it did before the blow. Next time you will know.", "Вспомни, что было перед ударом. В следующий раз ты будешь знать." },
	{ "Death is a poor teacher, but a patient one.", "Смерть — плохой учитель. Зато терпеливый." },
}
return {
	id = "death", title = { en = "Fallen", ru = "Гибель" }, full = true, bare = true, clear = true, sound = "defeat",
	open = function() if Ctl.Flow then Ctl.Flow.screen.stage("death") end end,
	close = function() if Ctl.Flow and Ctl.Flow.state == "play" then Ctl.Flow.screen.stage(nil) end end,
	build = function(w, d)
		d = d or {}
		local small = w.compact
		local col = Ui.frame(w.body, { s = U(0, if small then 560 else 720, 0, 0), auto = "y", a = "c", p = U(0.5, 0, 0.5, if small then 0 else -20), list = "y", gap = if small then 8 else 14, ax = "c" })
		Comp.icon(col, "skull", { size = if small then 52 else 86, color = "ff8a78", o = 1 })
		Ui.text(col, L("You have fallen", "Ты пал в бою"), { size = if small then 34 else 58, font = "title", color = "ffd8cc", edge = "2a0406", edgeW = 2, o = 2 })
		local m = d.killer and Data.monsters[d.killer]
		if m then Ui.text(col, `{L("Slain by", "Тебя сразил враг")}: <b>{Loc.t(m.name)}</b>`, { size = if small then 15 else 19, rich = true, color = "ffb0a0", o = 3 }) end
		local q = WORDS[math.random(#WORDS)]
		Ui.text(col, L(q[1], q[2]), { size = if small then 14 else 17, font = "lore", color = "d8c8bc", x = "c", wrap = true, o = 4 })
		Comp.divider(col, { s = U(0.7, 0, 0, Ui.hair()), o = 5 })
		local function line(i: number, icon: string, t: string, color: string?)
			local r = Ui.frame(col, { s = U(0, 0, 0, 24), auto = "x", list = "x", gap = 8, ay = "c", o = 5 + i })
			Comp.icon(r, icon, { size = 19, color = color or "gold", o = 1 })
			Ui.text(r, t, { size = if small then 14 else 16, color = color or "text", o = 2 })
		end
		if d.lives then
			line(1, "heart", if d.lives > 0 then `{L("Lives left for the party", "Осталось жизней у отряда")}: {d.lives}` else L("The party has no lives left", "Жизней у отряда больше нет"), if d.lives > 0 then nil else "bad")
		elseif (d.loss or 0) > 0 then line(1, "xp", `{L("Experience lost", "Потеряно опыта")}: {Format.int(d.loss)}`, "ffb0a0")
		else line(1, "xp", L("Experience and items are safe", "Опыт и вещи целы"), "good") end
		if d.where == "waypoint" then line(2, "poi_waypoint", L("You will rise by the nearest waypoint", "Ты поднимешься у ближайшего путевого камня"))
		elseif d.where == "checkpoint" then line(2, "poi_shrine", L("You will rise where the party last rested", "Ты поднимешься там, где отряд был в безопасности")) end
		local foot = Ui.frame(col, { s = U(1, 0, 0, if small then 46 else 60), list = "x", gap = 12, ax = "c", o = 20 })
		if d.where == "none" then
			Ui.text(col, L("If the party wins, the reward is yours too.", "Если отряд победит, награда достанется и тебе."), { size = 14, color = "dim", o = 19 })
			Comp.button(foot, L("Leave the dungeon", "Покинуть подземелье"), { s = U(0, 280, 1, 0), icon = "exit", size = 16 }, function() task.spawn(Ctl.ask, "Dungeon.leave") end)
			return
		end
		local b
		local from = d.at or Ctl.now()
		local sent = 0
		w.main = function()
			if b:GetAttribute("Off") then return end
			sent = os.clock()
			Comp.enable(b, false)
			Net.send("Revive")
		end
		b = Comp.button(foot, L("Rise", "Подняться"), { s = U(0, 300, 1, 0), kind = "red", size = if small then 18 else 22, font = "head", off = true }, function() w.main() end)
		task.spawn(function()
			while b.Parent do
				local left = math.ceil(from + (d.wait or 3) - Ctl.now())
				Comp.label(b, if left > 0 then `{L("Rise", "Подняться")} · {left}` else L("Rise", "Подняться"))
				-- ответа нет две секунды — даём нажать снова
				Comp.enable(b, left <= 0 and os.clock() - sent > 2)
				task.wait(0.1)
			end
		end)
	end,
}
