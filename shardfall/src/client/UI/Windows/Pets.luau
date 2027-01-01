--!nonstrict
-- Питомцы: кого завели, кого взять с собой, кормление и яйцо у Веточки. Доводы: npc = "twig". Полное логово — в первом обновлении.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Slot = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Slot)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Costs, Text = require(S.Game.Costs), require(S.Game.Text)
local Monsters, Rig, Anim = require(S.Models.Monsters), require(S.Models.Rig), require(S.Models.Anim)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local FOOD = {}
for id in Costs.FOOD do table.insert(FOOD, id) end
table.sort(FOOD)
--- Откуда берётся питомец.
local function source(p): string
	local boss = string.match(p.src, "^boss_([%w_]+)$")
	if boss then return L("Dropped by: ", "Добыча с босса: ") .. Loc.t(Data.monsters[boss] and Data.monsters[boss].name or { en = boss, ru = boss }) end
	return ({
		egg = L("Hatches from an egg at Twig's in Lastheart", "Вылупляется из яйца у Веточки в Последнем Очаге"),
		quest = L("A reward for a quest", "Награда за задание"),
		abyss = L("Lives in the depths of the Abyss", "Живёт в глубинах Бездны"),
		ach = L("Comes to those who have many achievement points", "Приходит к тем, у кого много очков достижений"),
		guild = L("A gift of a grown guild", "Подарок выросшей гильдии"),
	})[p.src] or L("Nobody knows", "Никто не знает")
end
local function own(id: string) return State.acc.pets[id] end

local function build(w)
	local small = w.compact
	local W = w.size.X
	local RW = if small then 300 else 400
	local sel = w.mem.sel or State.acc.pet or Data.list.pets[1].id
	local busy = false
	local function act(name: string, ...)
		if busy then return end
		busy = true
		local a = table.pack(...)
		task.spawn(function()
			local ok, r = Ctl.ask(name, table.unpack(a, 1, a.n))
			busy = false
			if ok and name == "Pet.egg" and type(r) == "string" and w.frame.Parent then
				sel = r
				w.draw()
			end
		end)
	end
	local left = Ui.frame(w.body, { s = U(1, -RW - 12, 1, 0) })
	local right = Comp.panel(w.body, { s = U(0, RW, 1, 0), a = "tr", p = U(1, 0, 0, 0), gems = false, shadow = false })
	local sc = Comp.scroll(left, { s = U(1, 0, 1, 0), pad = { 2, 2, 8, 2 } })
	local foot = Ui.frame(left, { s = U(1, -8, 0, 46), a = "bl", p = U(0, 0, 1, 0) })
	local stop = nil
	local function detail()
		if stop then stop() stop = nil end
		Ui.clear(right)
		local p = Data.pets[sel]
		local o = own(sel)
		local color = Balance.RARITY[p.r].color
		local sh = if small then 104 else 210
		local back = Ui.frame(right, { s = U(1, -16, 0, sh), p = U(0, 8, 0, 8), bg = "ffffff", corner = 7, clip = true, z = 2 })
		Ui.grad(back, { "2c3348", "0a0c12" }, 90)
		local st = Comp.stage(back, { s = U(1, 0, 1, 0), turn = true, z = 2 })
		local r = Monsters.pet(p):spawn(1)
		local h = (r.info and r.info.height or 4) * (r.scale or 1)
		local pose = { t = 0, move = 0, phase = 0 }
		Rig.apply(r, CFrame.new(), Anim.pose(r, pose), false)
		if not o then for _, q in r.parts do q.Color, q.Material = Color3.fromRGB(20, 22, 32), Enum.Material.SmoothPlastic end end
		local t = Vector3.new(0, h * 0.5, 0)
		st.set(r.model, { target = t, pos = t + Vector3.new(h * 0.9, h * 0.5, -h * 2.1), fov = 34 })
		local alive = true
		stop = function() alive = false end
		task.spawn(function()
			while alive and back.Parent do
				pose.t += 1 / 30
				Ctl.guard("питомец", Rig.apply, r, CFrame.new(), Anim.pose(r, pose), true)
				task.wait(1 / 30)
			end
		end)
		local col = Comp.scroll(right, { s = U(1, -24, 1, -sh - 24 - (if o then 46 else 0)), p = U(0, 12, 0, sh + 14), gap = if small then 4 else 7, z = 3 })
		Ui.text(col, Loc.t(p.name), { size = if small then 17 else 21, font = "title", color = color, s = U(1, 0, 0, if small then 20 else 26), o = 1 })
		Ui.text(col, Loc.t(p.desc), { size = 13, font = "lore", color = "dim", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 2 })
		if o then
			local need = Balance.petXp(o.lvl)
			local top = o.lvl >= Balance.PET_MAX
			local b = Comp.bar(col, { s = U(1, 0, 0, 16), c1 = "goldHi", c2 = "goldDim", text = Loc.f("lvl_n", o.lvl) .. (if top then "" else ` · {math.floor(o.xp)} / {need}`), o = 3 })
			b.set(if top then 1 else o.xp / need, nil, true)
		else Ui.text(col, source(p), { size = 13, color = "warn", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 3 }) end
		local k = ((o and o.lvl or 1) - 1) / (Balance.PET_MAX - 1)
		Ui.text(col, Text.stat(p.m1[1], p.m1[2] + (p.m1[3] - p.m1[2]) * k) .. Theme.rich(`  → {Text.stat(p.m1[1], p.m1[3])}`, "faint"), { size = 14, rich = true, wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 4 })
		local on = o and o.lvl >= 15
		Ui.text(col, Text.stat(p.m2[1], p.m2[2]) .. (if on then "" else "  · " .. L("from level 15", "с 15 уровня")), { size = 14, color = if on then "text" else "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 5 })
		if o and o.lvl < Balance.PET_MAX then
			Comp.head(col, L("Feed", "Покормить"), { x = "l", size = 13, o = 6 })
			local row = Ui.frame(col, { s = U(1, 0, 0, 0), auto = "y", grid = { 42, 42, 5 }, o = 7 })
			local n = 0
			for i, id in FOOD do
				local have = State.have(id)
				if have > 0 then
					n += 1
					Slot.stack(row, id, have, { size = 42, s = U(0, 42, 0, 42), o = i, click = function()
						Comp.amount((Text.stack(id)), L("+{n} experience each", "+{n} опыта за штуку"):gsub("{n}", tostring(Costs.FOOD[id])), math.min(have, 1000), function(v) act("Pet.feed", sel, id, v) end)
					end })
				end
			end
			if n == 0 then Ui.text(row.Parent, L("Nothing tasty in the bag: bread, stew, hides, herbs", "В сумке ничего вкусного: хлеб, похлёбка, шкуры, травы"), { size = 12, color = "faint", wrap = true, s = U(1, 0, 0, 0), auto = "y", o = 8 }) end
		end
		if o then
			local active = State.acc.pet == sel
			Comp.button(right, if active then L("Leave at home", "Оставить дома") else L("Take along", "Взять с собой"), { s = U(1, -24, 0, 38), a = "b", p = U(0.5, 0, 1, -10), kind = if active then "slate" else "gold", z = 4 }, function()
				act("Pet.set", if active then nil else sel)
			end)
		end
	end
	function w.draw()
		w.mem.sel = sel
		Ui.clear(sc)
		local cols = if small then 2 else 3
		local gw = math.floor((W - RW - 30 - (cols - 1) * 7) / cols)
		local g = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { gw, if small then 46 else 62, 7 } })
		local have = 0
		for i, p in Data.list.pets do
			local o = own(p.id)
			if o then have += 1 end
			local color = Balance.RARITY[p.r].color
			local b = Ui.press(g, { name = p.id, o = if o then i else i + 100 }, function()
				sel = p.id
				w.draw()
			end)
			Comp.card(b, { s = U(1, 0, 1, 0), on = sel == p.id })
			local n = if small then 30 else 42
			Comp.icon(b, "pets", { size = n, color = if o then color else "3a4056", a = "l", p = U(0, 8, 0.5, 0), z = 3 })
			Ui.text(b, Loc.t(p.name), { size = if small then 13 else 15, font = "bold", color = if o then color else "faint", s = U(1, -n - 20, 0, 20), p = U(0, n + 15, 0, if small then 4 else 11), trunc = true, z = 3 })
			Ui.text(b, if State.acc.pet == p.id then L("with you", "рядом с тобой") elseif o then Loc.f("lvl_n", o.lvl) else L("not found", "не найден"), { size = 12, color = if State.acc.pet == p.id then "good" else "dim", s = U(1, -n - 20, 0, 16), p = U(0, n + 15, 0, if small then 23 else 33), z = 3 })
		end
		w:title(`{L("Pets", "Питомцы")}  {have}/{#Data.list.pets}`)
		-- яйцо — только у Веточки
		local egg = w.arg ~= nil and w.arg.npc ~= nil
		foot.Visible = egg
		sc.Size = U(1, 0, 1, if egg then -54 else 0)
		Ui.clear(foot)
		if egg then
			local cost = Costs.egg(State.acc.pets)
			local left_ = 0
			for _, p in Data.list.pets do if p.src == "egg" and not own(p.id) then left_ += 1 end end
			if left_ == 0 then Ui.text(foot, L("Every egg has hatched. Twig is proud of you.", "Все яйца вылупились. Веточка тобой гордится."), { size = 14, color = "dim", s = U(1, 0, 1, 0), y = "c", x = "c" })
			else
				Comp.gold(foot, cost, { a = "l", p = U(0, 6, 0.5, 0), color = if State.gold() < cost then "bad" else nil })
				Comp.button(foot, L("Hatch an egg", "Вырастить из яйца"), { s = U(0, if small then 190 else 260, 0, 42), a = "r", p = U(1, 0, 0.5, 0), kind = "gold", icon = "pets" }, function()
					if State.char.lvl < Costs.EGG_LVL then Ctl.Toast.show(Loc.f("lvl_n", Costs.EGG_LVL) .. L(" needed", ": раньше Веточка яйцо не доверит"), { color = "warn" }) return end
					act("Pet.egg")
				end)
			end
		end
		detail()
	end
	w:on("acc", function() task.defer(function() if w.frame.Parent then w.draw() end end) end)
	w.trove:add(function() if stop then stop() end end)
end
return { id = "pets", title = { en = "Pets", ru = "Питомцы" }, icon = "pets", w = 1040, h = 640, build = build, open = function(w) w.draw() end }
