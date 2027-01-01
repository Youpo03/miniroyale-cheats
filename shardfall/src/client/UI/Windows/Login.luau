--!nonstrict
-- Дары Очага: награда за каждый день, в который игрок заглянул. Пропуск дня ничего не сбрасывает.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Slot = require(UI.Ui), require(UI.Comp), require(UI.Slot)
local Format = require(Ctl.Shared.Core.Format)
local Data, Loc, State = Ctl.Data, Ctl.Loc, Ctl.State
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

return {
	id = "login", title = { en = "Gifts of the Hearth", ru = "Дары Очага" }, icon = "gift", w = 1010, h = 384,
	build = function(w)
		local small = w.compact
		local n = #Balance.LOGIN
		local col = Ui.frame(w.body, { s = U(1, 0, 1, 0), list = "y", gap = if small then 8 else 14, ax = "c" })
		Ui.text(col, L("One gift for every day you visit. Miss a day, and the row simply waits for you.", "По дару за каждый день, когда ты заглянешь к огню. Пропустишь день — ряд просто подождёт."), { size = 14, color = "dim", x = "c", wrap = true, o = 1 })
		local row = Ui.frame(col, { s = U(1, 0, 1, if small then -92 else -116), list = "x", gap = if small then 6 else 10, o = 2 })
		local foot = Ui.frame(col, { s = U(1, 0, 0, if small then 40 else 50), o = 3 })
		local function draw()
			Ui.clear(row)
			Ui.clear(foot)
			local a = State.acc.login
			local ready = Ctl.Flow.reward()
			local taken = if ready then a.n % n else (a.n - 1) % n + 1 -- сколько дней этого круга уже забрано
			for i, r in Balance.LOGIN do
				local today = i == ready
				local old = i <= taken
				local c = Comp.card(row, { s = U(0, 20, 1, 0), grow = 1, o = i, on = today, colors = if today then { "3a3020", "1c1a1c" } else nil, tr = if old then 0.5 else 0 })
				local b = Ui.frame(c, { s = U(1, 0, 1, 0), list = "y", gap = if small then 4 else 8, ax = "c", pad = { 4, if small then 6 else 10 }, z = 2 })
				Ui.text(b, `{L("Day", "День")} {i}`, { size = 14, font = "bold", color = if today then "goldHi" else "dim", o = 1 })
				local list = Ui.frame(b, { s = U(1, 0, 1, -28), list = "y", gap = if small then 5 else 8, ax = "c", ay = "c", o = 2 })
				local k = 0
				local total = (if r.gold then 1 else 0) + (if r.gems then 1 else 0)
				for _ in r.bag or {} do total += 1 end
				local cell = if small then (if total > 3 then 34 else 38) elseif total > 3 then 40 else 50
				if r.gold then
					k += 1
					Comp.gold(list, math.floor(Balance.gold(State.char.lvl) * r.gold), { o = k, s = U(0, 0, 0, 26), isize = 20, size = 15 })
				end
				for id, m in r.bag or {} do
					k += 1
					Slot.stack(list, id, m, { size = cell, o = k })
				end
				if r.gems then
					k += 1
					local g = Ui.frame(list, { s = U(0, 0, 0, cell - 6), auto = "x", list = "x", gap = 5, ay = "c", o = k })
					Comp.icon(g, "gem_ruby", { size = cell - 14, color = "ff6a78", o = 1 })
					Ui.text(g, "×" .. r.gems, { size = 15, font = "bold", o = 2 })
				end
				if old then
					local v = Ui.frame(c, { s = U(1, 0, 1, 0), bg = "0b0d14", tr = 0.45, corner = 6, z = 5 })
					Comp.icon(v, "check", { size = if small then 30 else 42, color = "good", a = "c" })
				end
			end
			if ready then
				local b
				w.main = function()
					if b:GetAttribute("Off") then return end
					Comp.enable(b, false)
					local ok, got = Ctl.ask("Login.claim")
					if not ok then
						if b.Parent then Comp.enable(b, true) end
						return
					end
					if Ctl.Audio then Ctl.Audio.ui("achieve") end
					for _, q in got.got do
						if q[1] == "stack" then Ctl.Toast.loot(q[2], q[3]) end
					end
				end
				b = Comp.button(foot, L("Take the gift", "Забрать дар"), { s = U(0, 260, 1, 0), a = "c", kind = "gold", icon = "gift", size = 17, font = "head" }, function() w.main() end)
			else
				w.main = nil
				local left = (math.floor(Ctl.now()) // 86400 + 1) * 86400 - math.floor(Ctl.now())
				Ui.text(foot, `{L("The next gift in", "Следующий дар через")} {Format.time(left)}`, { size = 15, color = "dim", a = "c" })
			end
		end
		w:on("acc/login", draw)
	end,
}
