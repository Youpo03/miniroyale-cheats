--!nonstrict
-- Окно лавки: товар, продажа из рюкзака, выкуп проданного и «испытать удачу» у Зафиры. Доводы: id = лавка, npc = житель
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Slot, Tip, Pack = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Slot), require(UI.Tip), require(UI.Pack)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Items = require(S.Game.Items)
local Costs = require(S.Game.Costs)
local Text = require(S.Game.Text)
local RARITY = Data.Balance.RARITY
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

-- вид вещи для «удачи»: образец основы (для названия) и значок
local LUCK = {}
for _, b in Data.list.bases do
	for _, k in { b.kind, b.slot } do if k and not LUCK[k] then LUCK[k] = b end end
end
local function luckIcon(k: string): string
	for _, id in { "kind_" .. k, "slot_" .. k } do if Ctl.Icons.has(id) then return id end end
	return "question"
end
local function keeper(arg)
	if arg and arg.npc and Data.npcs[arg.npc] then return Data.npcs[arg.npc] end
	for _, n in Data.list.npcs do if arg and n.shop == arg.id then return n end end
	return nil
end
local function name(item): (string, any) return Items.name(item), RARITY[item.r].color end

local function build(w, arg)
	local small = w.compact
	local W, H = w.size.X, w.size.Y
	local packN, packCols = if small then 38 else 48, if small then 8 else 8
	local PW = packCols * packN + (packCols - 1) * 5 + 24
	local LW = if small then W else W - PW - 14
	local stock, tab, last = nil, nil, nil
	local marks = {} -- отмеченное на продажу: ссылка → true
	local goods, pack, sellBar, timer, drawGoods, drawSell
	local shop = Data.shops[arg and arg.id or ""]

	local busy = false
	local function act(fn)
		if busy then return end
		busy = true
		task.spawn(function()
			fn()
			busy = false
		end)
	end
	local function load()
		if not arg or not arg.id then return end
		local id = arg.id
		task.spawn(function()
			local ok, q = Ctl.ask("Shop.open", id)
			if not ok or not w.frame.Parent or arg.id ~= id then return end
			stock = q
			w.tb.badge("back", #q.buyback)
			drawGoods()
		end)
	end
	local function coin(t: string) if Ctl.Audio then Ctl.Audio.ui(t) end end

	---------------------------------------------------------------- покупка
	local function price(parent, n: number, o)
		if stock and stock.cur then
			local f = Ui.frame(parent, { s = U(0, 0, 0, 20), auto = "x", list = "x", gap = 5, ay = "c", o = o.o })
			Slot.icon(f, stock.cur, { s = U(0, 20, 0, 20), o = 1 })
			Ui.text(f, Format.int(n), { size = o.size, font = "bold", color = if State.have(stock.cur) >= n then "goldHi" else "bad", o = 2 })
			return
		end
		Comp.gold(parent, n, { o = o.o, size = o.size, isize = if small then 14 else 17, s = U(0, 0, 0, if small then 16 else 20), color = if State.gold() >= n then "goldHi" else "bad" })
	end
	--- Сколько штук, с живой суммой.
	local function many(title: string, top: number, each: number, one: string, fn)
		local tx
		Comp.amount(title, L("How many?", "Сколько штук?"), top, fn, { yes = one, build = function(body)
			tx = Ui.text(body, "", { size = 18, font = "black", color = "goldHi", x = "c", s = U(1, 0, 0, 24), o = 5 })
		end, on = function(n) if tx then tx.Text = Format.int(n * each) end end })
	end
	local function afford(n: number): number
		-- на сколько штук хватает
		local have = if stock.cur then State.have(stock.cur) else State.gold()
		return math.floor(have / math.max(1, n))
	end
	local function buy(key: string, n: number?)
		act(function()
			local ok = Ctl.ask("Shop.buy", arg.id, key, n)
			if not ok then return end
			coin("buy")
			if string.sub(key, 1, 1) ~= "f" and stock then
				stock.bought[key] = true
				drawGoods()
			end
		end)
	end
	local function cardOf(parent, o)
		-- карточка товара: слева ячейка, справа имя, вид и цена
		local h = if small then 52 else 66
		local f = Ui.press(parent, { s = U(1, 0, 0, h), o = o.o, sound = "tab" }, o.click)
		local bg = Comp.card(f, { name = "Bg", s = U(1, 0, 1, 0), colors = o.colors })
		local n = h - 12
		o.icon(f, n)
		local tx = Ui.frame(f, { s = U(1, -n - 22, 1, 0), p = U(0, n + 14, 0, 0), list = "y", ay = "c", gap = if small then 1 else 3, z = 2 })
		Ui.text(tx, o.name, { size = if small then 12 else 14, font = "bold", color = o.color or "text", s = U(1, 0, 0, if small then 14 else 17), trunc = true, o = 1 })
		if not small or not o.price then Ui.text(tx, o.sub or "", { size = 12, color = "dim", s = U(1, 0, 0, 14), trunc = true, o = 2 }) end
		if o.bought then Ui.text(tx, L("Bought", "Куплено"), { size = 12, font = "bold", color = "good", o = 3 })
		elseif o.price then price(tx, o.price, { o = 3, size = if small then 12 else 14 }) end
		if o.bought then Ui.frame(f, { s = U(1, 0, 1, 0), bg = "0b0d14", tr = 0.45, corner = 6, z = 5 }) end
		Comp.lively(f, bg)
		return f
	end
	local function gear(parent, e, key: string, o: number, special: boolean?)
		local it, cost = e[1], e[2]
		local nm, col = name(it)
		local b = Items.base(it)
		local f
		local function open()
			if stock.bought[key] then return end
			Slot.popup(f, function(box) Tip.fill.item(box, it) end, { { L("Buy for ", "Купить за ") .. Format.int(cost), "gold", function() buy(key) end, "gold" } })
		end
		f = cardOf(parent, { o = o, name = nm, color = col, sub = `{Text.kind(b)} · {L("lvl", "ур.")} {Items.req(it).lvl}`, price = cost, bought = stock.bought[key], colors = if special then { "3a2c12", "171310" } else nil,
			icon = function(q, n) Slot.new(q, { get = function() return it end, size = n, fixed = true, plain = true, a = "l", p = U(0, 6, 0.5, 0), click = open }) end,
			click = open })
		if not Ui.touch then Tip.item(f, function() return it end) end
		return f
	end
	local function pile(parent, id: string, cost: number, key: string, o: number, many: boolean)
		local nm, col = Text.stack(id)
		local m = Data.materials[id]
		local f
		f = cardOf(parent, { o = o, name = nm, color = col, sub = if m then Loc.t(m.desc) elseif Items.parseGem(id) then L("Gem", "Самоцвет") else L("Support rune", "Руна поддержки"), price = cost, bought = not many and stock.bought[key],
			icon = function(q, n) Slot.icon(q, id, { s = U(0, n, 0, n), a = "l", p = U(0, 6, 0.5, 0), z = 2 }) end,
			click = function()
				if not many and stock.bought[key] then return end
				local acts = { { L("Buy one", "Купить одну штуку"), "gold", function() buy(key, 1) end, "gold" } }
				if many and afford(cost) >= 2 then
					table.insert(acts, { L("Buy several…", "Купить несколько…"), "two-coins", function()
						many(nm, math.min(100, afford(cost)), cost, L("Buy", "Купить"), function(n) buy(key, n) end)
					end })
				end
				Slot.popup(f, function(box) Tip.fill.stack(box, id) end, acts)
			end })
		if not Ui.touch then Tip.stack(f, id) end
	end
	local function grid(parent, cols: number, o: number)
		local h = if small then 52 else 66
		local gw = math.floor((LW - (if small then 16 else 40) - (cols - 1) * 6) / cols)
		return Ui.frame(parent, { s = U(1, 0, 0, 0), auto = "y", grid = { gw, h, 6 }, o = o })
	end

	---------------------------------------------------------------- левая часть
	local left = if small then w.body else Comp.panel(w.body, { s = U(0, LW, 1, 0), gems = false, shadow = false })
	local area = Ui.frame(left, { s = U(1, if small then 0 else -16, 1, if small then 0 else -14), a = "c", z = 3 })
	local sc, at
	function drawGoods()
		timer = nil
		if sc and sc.Parent then at = sc.CanvasPosition end
		if tab == "sell" and small then return end
		Ui.clear(area)
		pack = if small then nil else pack
		if not stock then return Comp.empty(area, "shop", L("The keeper lays out the goods…", "Хозяин раскладывает товар…")) end
		local cols = if small then 3 else 2
		sc = Comp.scroll(area, { gap = 8, pad = { 2, 2, 8, 6 } })
		if tab == "buy" then
			if stock.next then
				local row = Ui.frame(sc, { s = U(1, 0, 0, 20), o = 1 })
				timer = Ui.text(row, "", { size = 13, color = "dim", s = U(1, 0, 1, 0), x = "l" })
			end
			if stock.cur then
				local nm, col = Text.stack(stock.cur)
				local row = Ui.frame(sc, { s = U(1, 0, 0, 30), list = "x", gap = 8, ay = "c", o = 2 })
				Slot.icon(row, stock.cur, { s = U(0, 30, 0, 30), o = 1 })
				Ui.text(row, `{L("You have", "У тебя")}: {Format.int(State.have(stock.cur))} · {nm}`, { size = 14, font = "bold", color = col, o = 2 })
			end
			if stock.special then
				Comp.head(sc, L("Special offer", "Особое предложение"), { x = "l", size = 15, o = 3 })
				gear(sc, stock.special, "s1", 4, true)
			end
			if #stock.gear > 0 then
				Comp.head(sc, L("Gear", "Снаряжение"), { x = "l", size = 14, o = 10 })
				local g = grid(sc, cols, 11)
				for i, e in stock.gear do if e then gear(g, e, "g" .. i, i) end end
			end
			for k, q in { { "gems", "j", "Gems", "Самоцветы" }, { "runes", "r", "Runes", "Руны" } } do
				if #stock[q[1]] > 0 then
					Comp.head(sc, L(q[3], q[4]), { x = "l", size = 14, o = 10 + k * 10 })
					local g = grid(sc, cols, 11 + k * 10)
					for i, e in stock[q[1]] do pile(g, e[1], e[2], q[2] .. i, i, false) end
				end
			end
			if next(stock.fixed) then
				Comp.head(sc, L("Always in stock", "Всегда в продаже"), { x = "l", size = 14, o = 40 })
				local g = grid(sc, cols, 41)
				for i, e in stock.fixed do pile(g, e[1], e[2], "f" .. i, tonumber(i) or 1, true) end
			end
			if shop and shop.flasks then
				Comp.button(sc, L("Improve my flasks", "Улучшить зелья"), { kind = "ghost", icon = "alchemy", size = 14, h = 32, o = 60 }, function() Ctl.Win.open("craft", { tab = "flasks", npc = arg.npc }) end)
			end
		elseif tab == "back" then
			if #stock.buyback == 0 then return Comp.empty(sc, "undo", L("Things you sell wait here until you leave the game", "Проданные вещи ждут здесь, пока ты в игре")) end
			local g = grid(sc, cols, 1)
			for i, e in stock.buyback do
				local nm, col = name(e.it)
				local f
				local function open()
					Slot.popup(f, function(box) Tip.fill.item(box, e.it) end, { { L("Buy back for ", "Выкупить за ") .. Format.int(e.price), "undo", function()
						act(function()
							local ok, r = Ctl.ask("Shop.buyback", e.it.id)
							if not ok then return end
							coin("buy")
							stock.buyback = r.buyback
							w.tb.badge("back", #stock.buyback)
							drawGoods()
						end)
					end, "gold" } })
				end
				f = cardOf(g, { o = i, name = nm, color = col, sub = Text.kind(Items.base(e.it)),
					icon = function(q, n) Slot.new(q, { get = function() return e.it end, size = n, fixed = true, plain = true, a = "l", p = U(0, 6, 0.5, 0), click = open }) end,
					price = e.price,
					click = open })
				if not Ui.touch then Tip.item(f, function() return e.it end) end
			end
		elseif tab == "luck" then
			Ui.text(sc, L("Zafira sells things without showing them. You pay for the kind, fate picks the rarity: even a legend may hide in the sack.", "Зафира продаёт вещи, не показывая их. Ты платишь за вид, а редкость выбирает судьба: в мешке может оказаться и легенда."), { size = 14, font = "lore", color = "dim", wrap = true, o = 1 })
			if last then
				local nm, col = name(last)
				local it = last
				local c = Comp.card(sc, { s = U(1, 0, 0, if small then 62 else 84), o = 2, colors = { "2a2238", "14111c" } })
				Slot.new(c, { get = function() return it end, size = if small then 50 else 66, fixed = true, a = "l", p = U(0, 9, 0.5, 0), click = function() end })
				Ui.text(c, L("From the sack came", "Из мешка появилось"), { size = 12, color = "dim", p = U(0, if small then 70 else 90, 0, if small then 12 else 18) })
				Ui.text(c, nm, { size = if small then 15 else 19, font = "title", color = col, p = U(0, if small then 70 else 90, 0, if small then 28 else 36), s = U(1, -100, 0, 24), trunc = true })
			end
			local g = grid(sc, cols, 3)
			for i, k in Costs.GAMBLE do
				cardOf(g, { o = i, name = if LUCK[k] then Text.kind(LUCK[k]) else k, color = "c8a8ff", sub = L("unknown", "неизвестно"), price = Costs.gamble(State.char.lvl, k),
					icon = function(f, n)
						local b = Ui.frame(f, { s = U(0, n, 0, n), a = "l", p = U(0, 6, 0.5, 0), bg = "1a1426", corner = 6, stroke = { "8a5ad0", 1, 0.3 }, z = 2 })
						Comp.icon(b, luckIcon(k), { size = math.floor(n * 0.66), color = "b890ff", a = "c", z = 2 })
					end,
					click = function()
						act(function()
							local ok, r = Ctl.ask("Shop.gamble", k)
							if not ok then return end
							last = r.item
							coin(if r.item.r >= 4 then "achieve" else "craft")
							drawGoods()
							sc.CanvasPosition = V2(0, 0)
						end)
					end })
			end
		end
		if at and sc.Parent then sc.CanvasPosition = at end
	end

	---------------------------------------------------------------- продажа
	local function sum(): (number, number)
		local n, g = 0, 0
		for ref in marks do
			local it = State.item(ref)
			if it then
				n += 1
				g += Items.value(it)
				for _, s in it.s or {} do if s ~= "" then g += Costs.stack(s) end end
			end
		end
		return n, g
	end
	local function showMarks()
		if pack then for _, a in pack.slots do a.mark(a.ref and marks[a.ref] == true) end end
		if not sellBar then return end
		local n, g = sum()
		sellBar.t.Text = if n > 0 then `{L("Chosen", "Отмечено")}: {n}` else L("Press things to choose them", "Нажимай на вещи, чтобы отметить")
		sellBar.g.Text = if n > 0 then "+" .. Format.int(g) else ""
	end
	local function sell(refs)
		local top = 0
		for _, r in refs do
			local it = State.item(r)
			if it then top = math.max(top, it.r) end
		end
		local function go()
			act(function()
				local ok, r = Ctl.ask("Inv.sell", refs)
				if not ok then return end
				coin("sell")
				table.clear(marks)
				if stock then
					stock.buyback = r.buyback
					w.tb.badge("back", #r.buyback)
					if tab == "back" then drawGoods() end
				end
				showMarks()
			end)
		end
		if top >= 4 then
			Comp.confirm(L("Sell?", "Продать?"), L("There are valuable things among the chosen. You can buy them back while you are in the game.", "Среди отмеченного есть ценные вещи. Их можно выкупить, пока ты в игре."), { yes = L("Sell", "Продать") }, function(yes) if yes then go() end end)
		else go() end
	end
	function drawSell(parent, h: number)
		local bh = if small then 40 else 104
		pack = Pack.new(parent, { w = w, size = packN, cols = packCols, tabs = { "items", "orbs", "gems", "runes" }, a = if small then "tl" else "t", p = if small then U(0, 0, 0, 0) else U(0.5, 0, 0, if small then 0 else 10),
			slot = {
				click = function(a)
					if not a.item or not a.ref then return end
					if a.item.lk then return Ctl.Toast.err("err_locked") end
					marks[a.ref] = not marks[a.ref] or nil
					coin("click")
					showMarks()
				end,
				quick = function(a) if a.item and a.ref and not a.item.lk then sell({ a.ref }) end end,
			},
			stack = function(id, fr)
				local each, have = Costs.stack(id), State.have(id)
				if each <= 0 then return Slot.stackMenu(id, fr) end
				local function go(n: number)
					act(function() if Ctl.ask("Inv.sellStack", id, n) then coin("sell") end end)
				end
				local acts = { { `{L("Sell one", "Продать одну")} · {Format.int(each)}`, "coins", function() go(1) end, "gold" } }
				if have > 1 then
					table.insert(acts, { L("Sell several…", "Продать несколько…"), "two-coins", function() many((Text.stack(id)), have, each, L("Sell", "Продать"), go) end })
					table.insert(acts, { `{L("Sell all", "Продать всё")} · {Format.int(each * have)}`, "gold", function() go(have) end })
				end
				Slot.popup(fr, function(box) Tip.fill.stack(box, id) end, acts)
			end })
		local foot
		if small then
			foot = Ui.frame(parent, { s = U(1, -PW, 1, 0), a = "tr", p = U(1, 0, 0, 0), list = "y", gap = 7 })
		else
			foot = Ui.frame(parent, { s = U(1, -20, 0, bh), a = "b", p = U(0.5, 0, 1, -8), list = "y", gap = 8, ay = "b" })
		end
		Ui.text(foot, L("Choose all that are", "Отметить все вещи редкости"), { size = 12, color = "dim", o = 0 })
		local q = Ui.frame(foot, { s = U(1, 0, 0, if small then 26 else 28), list = "x", gap = 6, o = 1 })
		for i, r in { 1, 2, 3 } do
			Comp.button(q, Loc.t(RARITY[r].name), { size = if small then 11 else 12, s = U(1 / 3, -4, 1, 0), o = i }, function()
				for k = 1, Data.Balance.INV_SIZE do
					local it = State.char.inv[tostring(k)]
					if it and it.r == r and not it.lk and (it.up or 0) == 0 then marks["inv/" .. k] = true end
				end
				showMarks()
			end)
		end
		local line = Ui.frame(foot, { s = U(1, 0, 0, if small then 34 else 42), o = 2 })
		sellBar = {
			t = Ui.text(line, "", { size = if small then 12 else 13, color = "dim", s = U(1, if small then -4 else -150, 0, 18), p = U(0, 0, 0, if small then 0 else 3), trunc = true }),
			g = Ui.text(line, "", { size = if small then 15 else 18, font = "black", color = "goldHi", p = U(0, 0, 0, if small then 15 else 20) }),
			b = Comp.button(if small then foot else line, L("Sell", "Продать"), { kind = "gold", icon = "coins", size = 15, s = if small then U(1, 0, 0, 36) else U(0, 140, 1, 0), a = if small then nil else "tr", p = if small then nil else U(1, 0, 0, 0), o = 3 }, function()
				local refs = {}
				for r in marks do table.insert(refs, r) end
				if #refs > 0 then sell(refs) else Ctl.Toast.show(L("First press the things you want to sell", "Сначала нажми на вещи, которые хочешь продать"), { color = "warn" }) end
			end),
		}
		if small then Ui.text(foot, L("The buttons above mark all things of that rarity. Locked and improved ones stay.", "Кнопки сверху отмечают все вещи такой редкости. Закрытые на замок и улучшенные останутся."), { size = 12, color = "faint", wrap = true, o = 4 }) end
		showMarks()
	end

	---------------------------------------------------------------- вкладки
	local list = { { "buy", L("Buy", "Купить"), if small then nil else "shop" } }
	if small then table.insert(list, { "sell", L("Sell", "Продать") }) end
	table.insert(list, { "back", L("Buy back", "Выкупить"), if small then nil else "undo" })
	if shop and shop.gamble then table.insert(list, { "luck", L("Luck", "Удача"), if small then nil else "dice" }) end
	local function openTab(id: string)
		tab, at = id, nil
		if small then
			pack, sellBar = nil, nil
			if id == "sell" then
				Ui.clear(area)
				drawSell(area, H)
				return
			end
		end
		drawGoods()
	end
	w.tb = { badge = function() end }
	w.tb = w:tabs(list, openTab, "buy")
	local purse = Comp.gold(w.side, State.gold(), { o = 1, size = if small then 14 else 17 })
	w:on("char/gold", function()
		for _, d in purse:GetDescendants() do if d:IsA("TextLabel") then d.Text = Format.int(State.gold()) end end
	end)
	if not small then
		local right = Comp.panel(w.body, { s = U(0, PW, 1, 0), a = "tr", p = U(1, 0, 0, 0), gems = false, shadow = false })
		drawSell(Ui.frame(right, { s = U(1, 0, 1, 0), z = 3 }), H)
	end
	w:on("char/inv", function()
		for r in marks do if not State.item(r) then marks[r] = nil end end
		task.defer(showMarks)
	end)
	w:on("acc/bag", function() if stock and stock.cur then drawGoods() end end)
	w.trove:add(task.spawn(function()
		while w.frame.Parent do
			if timer and stock and stock.next then
				local t = stock.next - os.time()
				if t <= 0 then
					stock = nil
					load()
				else timer.Text = `{L("New goods in", "Новый товар через")} {Format.time(t)}` end
			end
			task.wait(0.5)
		end
	end))
	load()
end
return {
	id = "shop", icon = "shop", w = 1180, h = 690,
	title = function(arg)
		local n = keeper(arg)
		return if n then n.name else { en = "Shop", ru = "Лавка" }
	end,
	build = build,
}
