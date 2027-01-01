--!nonstrict
-- Обмен с другим игроком: две стороны, готовность, выдержка и подтверждение. Открывается сам, когда сервер начал обмен.
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme, Slot, Tip, Pack = require(UI.Ui), require(UI.Comp), require(UI.Theme), require(UI.Slot), require(UI.Tip), require(UI.Pack)
local S, Loc, State = Ctl.Shared, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Text = require(S.Game.Text)
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local deal: any = nil -- вид сделки от сервера: {mine, his, wait}
local offer, warned = "", 0 -- чужое предложение строкой: заметить, что его поменяли

--- Предложение одной строкой.
local function print_(s): string
	local out = { tostring(s.gold) }
	for _, e in s.items do table.insert(out, e[2].id) end
	local ids = {}
	for id, n in s.stacks do table.insert(ids, id .. "=" .. n) end
	table.sort(ids)
	return table.concat(out, ",") .. "|" .. table.concat(ids, ",")
end
Ctl.Net.on("TradeAsk", function(q)
	if not State.char then return end
	Ctl.Toast.ask("trade" .. q.uid, `<b>{Theme.esc(q.name)}</b> {L("offers you a trade", "предлагает обмен")}`, { icon = "trade", yes = L("Trade", "Обмен"), time = 40 }, function(yes)
		if yes then task.spawn(Ctl.ask, "Trade.ask", q.uid) end
	end)
end)
Ctl.Net.on("Trade", function(v)
	local fresh = deal == nil
	local ready = deal and deal.mine.ready
	deal = v
	local now = print_(v.his)
	if fresh then offer, warned = now, 0
	elseif now ~= offer then
		offer = now
		if ready then
			warned = os.clock()
			if Ctl.Audio then Ctl.Audio.ui("error") end
		end
	end
	if fresh or not Ctl.Win.isOpen("trade") then
		Ctl.Toast.unask("trade" .. v.his.uid)
		Ctl.Win.open("trade")
	else
		local w = Ctl.Win.get("trade")
		if w and w.draw then w.draw() end
	end
end)
Ctl.Net.on("TradeEnd", function(why)
	if not deal then return end
	deal = nil
	Ctl.Win.close("trade")
	if why == "done" then
		if Ctl.Audio then Ctl.Audio.ui("trade_done") end
		Ctl.Toast.big(L("The deal is done", "Обмен состоялся"), L("Everything is in your bag", "Всё уже в твоём рюкзаке"), { icon = "trade" })
	else Ctl.Toast.err(why or "err_trade") end
end)

local function build(w)
	local small = w.compact
	local W, H = w.size.X, w.size.Y
	local pn, cols = if small then 33 else 48, 8
	local PW = pn * cols + 5 * (cols - 1) + (if small then 4 else 24)
	local LW = W - PW - (if small then 8 else 14)
	local cw = math.floor((LW - (if small then 6 else 12)) / 2)
	local footH = if small then 62 else 104
	local left = Ui.frame(w.body, { s = U(0, LW, 1, 0) })
	local busy = false
	local function act(name: string, ...)
		if busy then return end
		busy = true
		local a = table.pack(...)
		task.spawn(function()
			Ctl.ask(name, table.unpack(a, 1, a.n))
			busy = false
		end)
	end
	local sides = {}
	for i, who in { "mine", "his" } do
		local mine = who == "mine"
		local f = Comp.panel(left, { s = U(0, cw, 1, -footH), p = U(0, (i - 1) * (LW - cw), 0, 0), gems = false, shadow = false })
		local hd = Ui.frame(f, { s = U(1, -16, 0, if small then 28 else 44), p = U(0, 8, 0, 4), z = 3 })
		local nm = Ui.text(hd, "", { size = if small then 13 else 17, font = "head", color = if mine then "goldHi" else "8ab8ff", s = U(1, if small then -58 else -100, 1, 0), y = "c", trunc = true })
		local st = Ui.frame(hd, { s = U(0, 0, 1, 0), auto = "x", a = "tr", p = U(1, 0, 0, 0), list = "x", ay = "c" })
		local box = Ui.frame(f, { s = U(1, -12, 1, if small then -66 else -100), p = U(0, 6, 0, if small then 34 else 50), z = 3 })
		local purse = Ui.frame(f, { s = U(1, -16, 0, if small then 26 else 36), a = "b", p = U(0.5, 0, 1, -6), z = 3 })
		local gold = Comp.gold(purse, 0, { a = "l", p = U(0, 2, 0.5, 0), size = if small then 14 else 18 })
		if mine then
			Comp.button(purse, L("Gold", "Золото"), { size = if small then 11 else 13, a = "tr", p = U(1, 0, 0, 0), s = U(0, if small then 62 else 96, 1, 0) }, function()
				Comp.prompt(L("How much gold?", "Сколько золота?"), `{L("You have", "У тебя")}: {Format.int(State.gold())}`, { hint = "0", max = 9, digits = true, yes = L("Put", "Положить") }, function(t)
					act("Trade.gold", math.min(State.gold(), tonumber(t) or 0))
				end)
			end)
		end
		sides[who] = { f = f, nm = nm, st = st, box = box, gold = gold, mine = mine, key = "" }
	end
	local foot = Comp.card(left, { s = U(1, 0, 0, footH - (if small then 6 else 12)), a = "b", p = U(0.5, 0, 1, 0) })
	local say = Ui.text(foot, "", { size = if small then 12 else 15, font = "bold", color = "text", x = "c", y = "c", s = U(1, -16, 0, if small then 18 else 24), p = U(0, 8, 0, if small then 3 else 10), trunc = true })
	local row = Ui.frame(foot, { s = U(1, -16, 0, if small then 30 else 42), a = "b", p = U(0.5, 0, 1, if small then -4 else -10), list = "x", gap = 10, ax = "c" })
	local bno = Comp.button(row, L("Cancel", "Отменить"), { s = U(0, if small then 110 else 150, 1, 0), size = if small then 12 else 14, o = 1 }, function() act("Trade.cancel") end)
	local bok
	local function press()
		if not deal then return end
		if deal.mine.ready and deal.his.ready then act("Trade.confirm") else act("Trade.ready", not deal.mine.ready) end
	end
	local mode = ""
	local function footer()
		if not deal then return end
		local both = deal.mine.ready and deal.his.ready
		local left_ = both and math.max(0, math.ceil((deal.wait or 0) - Ctl.now())) or 0
		local t, key, kind, on
		if both and deal.mine.ok then t, key, kind, on = `{deal.his.name}: {L("waiting for the last word", "ждём последнего слова")}`, L("Agreed", "Согласие дано"), "slate", false
		elseif both then
			t = if left_ > 0 then `{L("Look once more", "Проверь всё ещё раз")}: {left_}` else L("Everything right? Then shake hands", "Всё верно? Тогда по рукам")
			key, kind, on = L("Trade", "Обменяться"), "gold", left_ <= 0
		elseif deal.mine.ready then t, key, kind, on = `{L("Waiting for", "Ждём")}: {deal.his.name}`, L("Let me think", "Ещё подумаю"), "slate", true
		elseif os.clock() - warned < 8 then t, key, kind, on = L("The offer has changed! Look closely", "Предложение изменилось! Смотри внимательно"), L("Ready", "Готов"), "gold", true
		else t, key, kind, on = if deal.his.ready then `{deal.his.name} {L("is ready", "уже готов к обмену")}` else L("Lay out the goods and press Ready", "Разложи вещи и нажми «Готов»"), L("Ready", "Готов"), "gold", true end
		if say.Text ~= t then say.Text = t end
		say.TextColor3 = Theme.color(if os.clock() - warned < 8 and not deal.mine.ready then "warn" elseif both then "goldHi" else "text")
		local m = key .. kind .. tostring(on)
		if m ~= mode then
			mode = m
			if bok then bok:Destroy() end
			bok = Comp.button(row, key, { s = U(0, if small then 140 else 210, 1, 0), size = if small then 13 else 15, kind = kind, icon = if kind == "gold" then "check" else nil, off = not on, o = 2 }, press)
		end
	end
	local function side(q, v)
		q.nm.Text = if q.mine then L("You give", "Ты отдаёшь") else `{v.name} {L("gives", "отдаёт")}`
		q.gold:FindFirstChild("N", true).Text = Format.int(v.gold)
		Ui.clear(q.st)
		if v.ok then Comp.tag(q.st, L("agreed", "согласен"), "good") elseif v.ready then Comp.tag(q.st, L("ready", "готов"), "goldHi") elseif not small then Comp.tag(q.st, L("choosing", "выбирает"), "faint") end
		local key = print_(v)
		if key == q.key then return end
		q.key = key
		Ui.clear(q.box)
		local sc = Comp.scroll(q.box, { pad = { 2, 2, 2, 2 } })
		local n = if small then math.min(40, math.floor((cw - 30 - 4 * 5) / 4)) else 48
		local per = math.floor((cw - 26) / (n + 5))
		local g = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { n, n, 5 } })
		local k = 0
		for i, e in v.items do
			k += 1
			local it = e[2]
			Slot.new(g, { get = function() return it end, size = n, fixed = true, o = k, click = function() if q.mine then act("Trade.item", e[1]) end end })
		end
		local ids = {}
		for id in v.stacks do table.insert(ids, id) end
		table.sort(ids)
		for _, id in ids do
			k += 1
			Slot.stack(g, id, v.stacks[id], { size = n, s = U(0, n, 0, n), o = k, click = function() if q.mine then act("Trade.stack", id, 0) end end })
		end
		for i = k + 1, math.max(per * 2, math.ceil(k / per) * per) do Ui.frame(g, { bg = "0b0e16", tr = 0.3, corner = 6, stroke = { "line", 1, 0.6 }, o = i }) end
	end
	local pack
	function w.draw()
		if not deal then return end
		side(sides.mine, deal.mine)
		side(sides.his, deal.his)
		footer()
		local mine = {}
		for _, e in deal.mine.items do mine[e[1]] = true end
		if pack then for _, a in pack.slots do a.mark(a.ref ~= nil and mine[a.ref] == true) end end
	end
	local holder = if small then Ui.frame(w.body, { s = U(0, PW, 1, 0), a = "tr", p = U(1, 0, 0, 0) }) else Comp.panel(w.body, { s = U(0, PW, 1, 0), a = "tr", p = U(1, 0, 0, 0), gems = false, shadow = false })
	local function add(a) if a.item and a.ref then act("Trade.item", a.ref) end end
	pack = Pack.new(Ui.frame(holder, { s = U(1, 0, 1, 0), z = 3 }), { w = w, size = pn, cols = cols, a = "t", p = U(0.5, 0, 0, if small then 0 else 10), slot = { click = add, quick = add },
		dim = function(it) return it.bd == true or it.lk == true end,
		stack = function(id, fr)
			local have = State.have(id)
			local function put(n: number) act("Trade.stack", id, n) end
			local acts = { { if have > 1 then L("Offer all", "Положить всё") .. ` · {have}` else L("Offer", "Положить"), "trade", function() put(have) end, "gold" } }
			if have > 1 then table.insert(acts, { L("Choose how many…", "Выбрать сколько…"), "two-coins", function() Comp.amount((Text.stack(id)), L("How many?", "Сколько штук?"), have, put) end }) end
			Slot.popup(fr, function(box) Tip.fill.stack(box, id) end, acts)
		end })
	if not small then Ui.text(holder, L("Press a thing to put it on the table or take it back. Locked and bound things cannot be traded.", "Нажми на вещь, чтобы положить её на стол или забрать. Закрытые на замок и привязанные вещи не меняют."), { size = 13, color = "faint", wrap = true, x = "c", s = U(1, -30, 0, 0), auto = "y", a = "b", p = U(0.5, 0, 1, -12), z = 3 }) end
	w:on("char/inv", function() task.defer(function() if w.frame.Parent then w.draw() end end) end)
	w.trove:add(task.spawn(function()
		while w.frame.Parent do
			footer()
			task.wait(0.2)
		end
	end))
	w.draw()
end
return {
	id = "trade", title = { en = "Trade", ru = "Обмен" }, icon = "trade", w = 1180, h = 660,
	build = build,
	close = function()
		-- закрыли крестиком — обмен отменён; пересборка окна (смена размера) открывает его снова сразу же
		task.defer(function() if deal and not Ctl.Win.isOpen("trade") then task.spawn(Ctl.quiet, "Trade.cancel") end end)
	end,
}
