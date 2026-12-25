--!nonstrict
--[[ Окно «Сундук» у Гризнака: вкладки (имя, порядок, покупка новой) и рюкзак рядом. Вещи можно тащить; правая кнопка или двойное касание — быстрый перенос.
Общий поиск показывает, в скольких вещах каждой вкладки есть искомое. Раздел «Потерянное» — то, что не влезло в рюкзак или осталось лежать. ]]
local RunService = game:GetService("RunService")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip, Pack = require(UI.Slot), require(UI.Tip), require(UI.Pack)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format = require(S.Core.Format)
local Costs = require(S.Game.Costs)
local Quests = require(S.Game.Quests)
local Balance = Data.Balance
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local function sound(n: string) if Ctl.Audio then Ctl.Audio.ui(n) end end

local function near(): boolean
	local root = Ctl.Hero and Ctl.Hero.root or Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart")
	local x, z = Quests.npcPos("griznak")
	return root ~= nil and (root.Position.X - x) ^ 2 + (root.Position.Z - z) ^ 2 < 21.5 ^ 2
end
local function boxOf(tab: number) return State.acc.stash[tostring(tab)] or {} end
local function count(t): number
	local n = 0
	for _ in t do n += 1 end
	return n
end
local function tabName(i: number): string return State.acc.stashNames[tostring(i)] or L("Tab ", "Вкладка ") .. i end
local function lostKeys(): { string }
	local l = {}
	for k in State.acc.lost do table.insert(l, k) end
	table.sort(l, function(a, b) return (tonumber(a) or 0) > (tonumber(b) or 0) end)
	return l
end

--- Переложить между рюкзаком и сундуком. Ошибку показывает Ctl.ask.
local moving = {}
local function send(ref: string, tab: number)
	if moving[ref] then return end
	moving[ref] = true
	task.spawn(function()
		if Ctl.ask("Stash.quick", ref, if string.sub(ref, 1, 4) == "inv/" then tab else nil) then sound("item_drop") end
		moving[ref] = nil
	end)
end
local function rename(tab: number)
	Comp.prompt(L("Name of the tab", "Название вкладки"), L("Up to 16 letters. Leave empty to return the usual name.", "До 16 букв. Пустое — вернуть обычное."), { text = State.acc.stashNames[tostring(tab)] or "", max = 16, need = false, hint = L("Weapons, gems, for sale…", "Оружие, камни, на продажу…") }, function(t) task.spawn(Ctl.ask, "Stash.name", tab, t) end)
end
local function buy()
	local n = State.acc.stashTabs
	local cost = Costs.tab(n)
	Comp.confirm(L("One more tab", "Ещё одна вкладка"), L(`{Balance.STASH_TAB} more places, shared by all your heroes. Forever.`, `Ещё {Balance.STASH_TAB} мест, общих для всех твоих героев. Навсегда.`), { yes = L("Buy", "Купить"), build = function(b)
		local _, ok = Comp.cost(b, { gold = cost }, { o = 2 })
		if not ok then Ui.text(b, L("Not enough gold", "Не хватает золота"), { size = 13, color = "bad", o = 3 }) end
	end }, function() task.spawn(function() if Ctl.ask("Stash.buy") then sound("buy") end end) end)
end

local function build(w)
	local W, H, small = w.size.X, w.size.Y, w.compact
	local m = w.mem
	local cx: any = { w = w }
	w.cx = cx
	local text = ""
	local gap = if small then 8 else 10
	local side = if small then 0 else 184
	local pd = if small then 7 else 9
	-- ячейки одного размера в сундуке (10 в ряд) и рюкзаке (8 в ряд)
	local free = W - (if small then gap else side + gap * 2) - pd * 4 - 80
	local n = math.clamp(math.min(free // 18, (H - pd * 2 - (if small then 88 else 128) + 5) // 6 - 5), 34, 56)
	local gw, gh, bw = n * 10 + 45, n * 6 + 25, n * 8 + 35
	local function valid()
		if m.at ~= "lost" and (type(m.at) ~= "number" or m.at > State.acc.stashTabs) then m.at = 1 end
	end
	valid()

	-- вкладки слева (на телефоне — стрелками в шапке сундука)
	local tabs
	if not small then
		local c = Comp.card(w.body, { s = U(0, side, 0, H), pad = { 7, 7 } })
		tabs = Comp.scroll(c, { s = U(1, 6, 1, 0), gap = 5, pad = 0 })
	end
	local x0 = if small then 0 else side + gap
	local left = Comp.card(w.body, { s = U(0, gw + pd * 2, 0, H), p = U(0, x0, 0, 0), pad = pd })
	local head = Ui.frame(left, { s = U(1, 0, 0, 34), list = "x", gap = 7 })
	local area = Ui.frame(left, { s = U(1, 0, 0, gh), p = U(0, 0, 0, if small then 40 else 44) })
	local low = Ui.frame(left, { s = U(1, 0, 0, 34), a = "bl", list = "x", gap = 8 })
	local rx = x0 + gw + pd * 2 + gap
	local right = Comp.card(w.body, { s = U(0, W - rx, 0, H), p = U(0, rx, 0, 0), pad = pd })
	local rh = Ui.frame(right, { s = U(1, 0, 0, 34), list = "x", gap = 7 })
	Comp.icon(rh, "bag", { size = 20, color = "gold", o = 1 })
	Ui.text(rh, L("Backpack", "Рюкзак"), { size = 16, font = "head", color = "goldHi", o = 2 })
	local used = Ui.text(rh, "", { size = 13, color = "dim", o = 3 })
	Ui.frame(rh, { s = U(0, 2, 0, 1), grow = 1, o = 4 })
	Comp.iconButton(rh, "sort", { n = 32, o = 5, tip = L("Sort the backpack", "Разложить рюкзак по порядку") }, function() task.spawn(Ctl.ask, "Inv.sort") end)
	local pack = Pack.new(right, { w = w, size = n, cols = 8, tabs = { "items" }, p = U(0, 0, 0, if small then 40 else 44), s = U(0, bw, 0, gh), dim = function(it) return text ~= "" and not Slot.matches(it, text) end })

	local cells = {}
	local function dims()
		for _, s in cells do s.off(s.item ~= nil and text ~= "" and not Slot.matches(s.item, text)) end
		pack.redim()
	end
	local drawTabs, drawBox
	local function choose(at)
		if m.at == at then return end
		m.at = at
		sound("tab")
		drawTabs()
		drawBox()
	end
	cx.tab = function(): number return if m.at == "lost" then 1 else m.at end
	--- Забрать потерянное: одну вещь или все подряд, пока есть место.
	local taking = false
	local function take(keys: { string })
		if taking then return end
		taking = true
		task.spawn(function()
			local k = 0
			for _, key in keys do
				if State.acc.lost[key] then
					if not Ctl.ask("Lost.take", key) then break end
					k += 1
					if #keys > 1 then task.wait(0.22) end
				end
			end
			if k > 0 then sound("item_drop") end
			taking = false
			if left.Parent then drawBox() end
		end)
	end
	--- Всё незапертое из рюкзака — в открытую вкладку.
	local filling = false
	local function fill(btn)
		if filling then return end
		filling = true
		Comp.enable(btn, false)
		task.spawn(function()
			local tab, k = cx.tab(), 0
			for i = 1, Balance.INV_SIZE do
				local it = State.char.inv[tostring(i)]
				if it and not it.lk and (text == "" or Slot.matches(it, text)) then
					local ok, e = Ctl.quiet("Stash.quick", "inv/" .. i, tab)
					if not ok and e == "err_rate" then
						task.wait(0.5)
						ok, e = Ctl.quiet("Stash.quick", "inv/" .. i, tab)
					end
					if not ok then
						if Ctl.Toast then Ctl.Toast.err(e) end
						break
					end
					k += 1
					task.wait(0.09)
				end
			end
			if k > 0 then sound("item_drop") end
			filling = false
			if left.Parent then drawBox() end
		end)
	end

	function drawTabs()
		if not tabs or not tabs.Parent then return end
		local at = tabs.CanvasPosition
		Ui.clear(tabs)
		local function row(order: number, id, icon: string, name: string, info: string, color)
			local on = m.at == id
			local b = Ui.press(tabs, { s = U(1, 0, 0, 40), o = order, sound = false }, function() choose(id) end)
			local bg = Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = if on then "2c3450" else "151926", corner = 6, stroke = { if on then "gold" else "line", 1, if on then 0 else 0.4 }, z = 0 })
			Comp.icon(b, icon, { size = 19, color = if on then "goldHi" else color or "dim", p = U(0, 9, 0.5, 0), a = V2(0, 0.5), z = 2 })
			Ui.text(b, name, { size = 13, font = "bold", color = if on then "goldHi" else color or "text", s = U(1, -44, 0, 17), p = U(0, 36, 0, 4), trunc = true, z = 2 })
			Ui.text(b, info, { size = 11, color = "faint", s = U(1, -44, 0, 14), p = U(0, 36, 0, 21), trunc = true, z = 2 })
			Comp.lively(b, bg)
			return b
		end
		for i = 1, State.acc.stashTabs do
			local box = boxOf(i)
			local hit = 0
			if text ~= "" then for _, it in box do if Slot.matches(it, text) then hit += 1 end end end
			local b = row(i, i, "stash", tabName(i), `{count(box)} / {Balance.STASH_TAB}`)
			if hit > 0 then Comp.badge(b, hit) end
		end
		if State.acc.stashTabs < Balance.STASH_TABS_MAX then
			local cost = Costs.tab(State.acc.stashTabs)
			local b = Ui.press(tabs, { s = U(1, 0, 0, 34), o = 50 }, buy)
			Ui.frame(b, { name = "Bg", s = U(1, 0, 1, 0), bg = "0b0d14", tr = 0.4, corner = 6, stroke = { "goldDim", 1, 0.5 }, z = 0 })
			local r = Ui.frame(b, { name = "Row", s = U(1, 0, 1, 0), list = "x", gap = 6, ax = "c" })
			Comp.icon(r, "plus", { size = 15, color = "gold", o = 1 })
			Ui.text(r, L("New tab", "Новая"), { size = 13, color = "gold", o = 2 })
			Comp.gold(r, cost, { o = 3, size = 12, isize = 14, color = if State.gold() >= cost then "goldHi" else "bad" })
			Comp.enable(b, near())
		end
		local lost = count(State.acc.lost)
		Comp.divider(tabs, { o = 60 })
		row(61, "lost", "warn", L("Lost items", "Потерянное"), if lost > 0 then L("waiting: ", "ждёт вещей: ") .. lost else L("empty", "пусто"), if lost > 0 then "warn" else nil)
		tabs.CanvasPosition = at
	end

	local pickLost
	function drawBox()
		if not left.Parent then return end
		valid()
		Ui.clear(head)
		Ui.clear(area)
		Ui.clear(low)
		cells = {}
		local here = near()
		local lost = m.at == "lost"
		-- шапка
		if small then
			local opts = {}
			for i = 1, State.acc.stashTabs do table.insert(opts, { i, tabName(i) }) end
			table.insert(opts, { "lost", L("Lost", "Потерянное") .. ` ({count(State.acc.lost)})` })
			Comp.pick(head, opts, m.at, { s = U(0, 190, 0, 32), o = 1 }, choose)
		else
			Comp.icon(head, if lost then "warn" else "stash", { size = 20, color = "gold", o = 1 })
			Ui.text(head, if lost then L("Lost items", "Потерянные вещи") else tabName(m.at), { size = 16, font = "head", color = "goldHi", o = 2 })
		end
		if not lost then
			Ui.text(head, `{count(boxOf(m.at))}/{Balance.STASH_TAB}`, { size = 13, color = "dim", o = 3 })
			Ui.frame(head, { s = U(0, 2, 0, 1), grow = 1, o = 4 })
			if small and State.acc.stashTabs < Balance.STASH_TABS_MAX then Comp.iconButton(head, "plus", { n = 32, o = 5, off = not here, tip = { L("New tab", "Новая вкладка"), Format.int(Costs.tab(State.acc.stashTabs)) .. L(" gold", " золота") } }, buy) end
			Comp.iconButton(head, "edit", { n = 32, o = 6, tip = L("Rename the tab", "Назвать вкладку") }, function() rename(m.at) end)
			Comp.iconButton(head, "sort", { n = 32, o = 7, off = not here, tip = L("Sort this tab", "Разложить вкладку по порядку") }, function() task.spawn(Ctl.ask, "Inv.sort", tostring(m.at)) end)
			local _, l = Slot.grid(area, "stash/" .. m.at, 1, Balance.STASH_TAB, { size = n, cols = 10, s = U(0, gw, 0, gh) })
			cells = l
		else
			local keys = lostKeys()
			if #keys == 0 then Comp.empty(area, "check", L("Nothing is lost. What does not fit into the backpack ends up here", "Ничего не потеряно. Сюда попадает то, что не влезло в рюкзак или осталось лежать в бою"), { s = U(1, 0, 1, 0) })
			else
				local sc = Comp.scroll(area, { grid = { n, n, 5, 10 }, pad = 0, s = U(1, 7, 1, 0) })
				for i, k in keys do
					local function grab() take({ k }) end
					table.insert(cells, Slot.new(sc, { get = function() return State.acc.lost[k] end, size = n, s = U(0, n, 0, n), o = i, fixed = true, click = grab, quick = grab }))
				end
			end
		end
		-- низ
		if not here then
			Comp.icon(low, "npc", { size = 18, color = "warn", o = 1 })
			Ui.text(low, L("The stash is kept by Griznak in Lasthearth: come closer to move things", "Сундук хранит Гризнак в Последнем Очаге: подойди к нему, чтобы перекладывать вещи"), { size = 12, color = "warn", wrap = true, y = "c", s = U(0, 20, 1, 0), grow = 1, o = 2 })
			Comp.button(low, L("Map", "На карте"), { icon = "map", h = 32, size = 12, o = 3 }, function()
				local x, z = Quests.npcPos("griznak")
				Ctl.Win.open("map", { x = x, z = z })
			end)
		elseif lost then
			Ui.text(low, L("Press an item to take it back", "Нажми на вещь, чтобы забрать её"), { size = 12, color = "dim", s = U(0, 20, 1, 0), wrap = true, y = "c", grow = 1, o = 1 })
			local k = #lostKeys()
			Comp.button(low, L("Take all", "Забрать всё") .. (if k > 0 then " · " .. k else ""), { icon = "bag", kind = "gold", size = 13, o = 2, off = k == 0 or taking }, function() take(lostKeys()) end)
		else
			Comp.input(low, { hint = L("Search the stash and backpack", "Поиск в сундуке и рюкзаке"), icon = "search", s = U(0, 60, 0, 32), grow = 1, o = 1, live = true, max = 30, size = 13, text = text }, function(t)
				text = t
				dims()
				drawTabs()
			end)
			local go
			go = Comp.button(low, if small then L("Store all", "Сложить всё") else L("Store everything", "Сложить всё сюда"), { icon = "down", size = 13, o = 2 }, function() fill(go) end)
			Tip.text(go, { L("Backpack to the stash", "Рюкзак — в сундук"), L("Moves everything into the open tab except locked items. With a search it moves only what is found", "Переложит в открытую вкладку всё, кроме запертого на замок. Если что-то введено в поиск — только найденное") })
			Comp.enable(go, not filling and next(State.char.inv) ~= nil)
		end
		dims()
	end
	-- подсказка под рюкзаком
	local tip = Ui.text(right, if Ui.touch then L("Double tap moves an item. Hold to drag", "Двойное касание — переложить. Удержи, чтобы тащить") else L("Right click moves an item at once. Items can be dragged", "Правая кнопка — переложить сразу. Вещи можно и тащить"), { size = 12, color = "faint", s = U(1, 0, 0, 34), a = "bl", wrap = true, y = "c" })
	if small and W - rx < 330 then tip.TextSize = 11 end

	drawBox()
	w:on("acc/stashTabs", function() drawTabs() if small then drawBox() end end)
	w:on("acc/stashNames", function() drawTabs() drawBox() end)
	w:on("acc/lost", function() drawTabs() if m.at == "lost" or small then drawBox() end end)
	-- сами ячейки следят за профилем; здесь — счётчики и приглушение
	local due = false
	local function soon()
		if due then return end
		due = true
		task.defer(function()
			due = false
			if not left.Parent or not State.char then return end
			local k = count(State.char.inv)
			used.Text = `{k}/{Balance.INV_SIZE}`
			used.TextColor3 = if k >= Balance.INV_SIZE then Theme.bad elseif k >= Balance.INV_SIZE - 6 then Theme.warn else Theme.dim
			for _, c in head:GetChildren() do if c:IsA("TextLabel") and m.at ~= "lost" and string.match(c.Text, "^%d+/%d+$") then c.Text = `{count(boxOf(m.at))}/{Balance.STASH_TAB}` end end
			drawTabs()
			dims()
		end)
	end
	w:on("acc/stash", soon)
	w:on("char/inv", soon)
	w:on("char/gold", soon)
	local t, was = 0, near()
	w.trove:add(RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.5 or not w.shown then return end
		t = 0
		if near() ~= was then
			was = not was
			drawTabs()
			drawBox()
		end
	end))
	_ = pickLost
end

return {
	id = "stash", title = { en = "Stash", ru = "Сундук" }, icon = "stash", w = 1326, h = 590,
	build = build,
	open = function(w)
		-- пока окно открыто, быстрый щелчок и меню предмета перекладывают вещи
		Slot.push({
			id = "stash",
			quick = function(ref)
				local kind = ref and string.match(ref, "^%a+")
				if kind ~= "inv" and kind ~= "stash" then return false end
				send(ref, w.cx.tab())
				return true
			end,
			actions = function(ref)
				local kind = ref and string.match(ref, "^%a+")
				if kind ~= "inv" and kind ~= "stash" then return nil end
				return { { if kind == "inv" then L("To the stash", "В сундук") else L("To the backpack", "В рюкзак"), if kind == "inv" then "stash" else "bag", if near() then function() send(ref, w.cx.tab()) end else nil, "gold" } }
			end,
		})
	end,
	close = function() Slot.pop("stash") end,
}
