--!nonstrict
--[[ Окно «Древо»: древо умений (план пути, возврат узлов, поиск, гнёзда самоцветов) и восхождение (выбор подкласса, три ветви).
План — желаемое древо: щелчок по узлу добавляет путь к нему, ещё раз — убирает узел и всё, что за ним держалось; взятые узлы так же
отдаются к возврату. Кнопка внизу сама возвращает лишнее и вкладывает новое в таком порядке, чтобы древо не рвалось. Небо рисует UI/TreeSky.
Доводы: tab = "asc" — восхождение; jewel = "inv/3" — выбрать гнездо для камня; node = "ks_glass" — показать узел. ]]
local RunService = game:GetService("RunService")
local Ctl = require(script.Parent.Parent.Parent.Ctl)
local UI = script.Parent.Parent
local Ui, Comp, Theme = require(UI.Ui), require(UI.Comp), require(UI.Theme)
local Slot, Tip, Doll, Sky = require(UI.Slot), require(UI.Tip), require(UI.Doll), require(UI.TreeSky)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Format, Util = require(S.Core.Format), require(S.Core.Util)
local Items, Costs, Text, Tree = require(S.Game.Items), require(S.Game.Costs), require(S.Game.Text), require(S.Game.Tree)
local Runs, Quests = require(S.Game.Runs), require(S.Game.Quests)
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local function sound(n) if Ctl.Audio then Ctl.Audio.ui(n) end end
local function count(n: number, en: string, ens: string, one: string, few: string, many: string): string return n .. " " .. L(if n == 1 then en else ens, Loc.plural(n, one, few, many)) end
local function nodesN(n: number): string return count(n, "node", "nodes", "узел", "узла", "узлов") end
local function pointsN(n: number): string return count(n, "point", "points", "очко", "очка", "очков") end
local ROMAN = { "I", "II", "III", "IV" }
local JEWEL = { jewel_crimson = "ff6a58", jewel_viridian = "6ae088", jewel_cobalt = "6aa4ff" }
local PLAN = "7fe6ff"
local CLUSTER = {}
for _, c in Tree.clusters do CLUSTER[c.id] = c.name end
local function who(): string return State.char.name .. "/" .. State.char.class end

--- Строка свойства с выделенным числом (RichText).
local function bright(id: string, v: number?, c): string
	return (string.gsub(Theme.esc(Text.stat(id, v)), "[%+%-]?%d[%d%.,]*%%?", function(q) return Theme.rich(q, c or "goldHi", true) end, 1))
end
--- Название свойства без числа: им ищем по древу.
local function phrase(id: string): string
	local t = string.gsub(string.gsub(string.gsub(Text.stat(id), "{%+}", ""), "{v}", ""), "%%", "")
	return (string.gsub(string.gsub(t, "^%s+", ""), "%s+", " "))
end
--- Изменение характеристики: «+120», цвет.
local function delta(q): (string, string)
	local v = q[2]
	if q[3] == "x" then return "✕", "bad" end
	return (if v > 0 then "+" else "−") .. Format.num(math.abs(v), if q[3] == "%" and math.abs(v) < 10 then 1 else 0) .. q[3], if v > 0 then "good" else "bad"
end
--- Что изменится от одного древа к другому; крохи меньше половины единицы не показываем.
local function changes(a, b)
	local list = {}
	for _, q in Tip.compare(State.sheet({ passive = a }), State.sheet({ passive = b })) do
		if q[3] == "x" or math.abs(q[2]) >= (if q[3] == "%" then 0.05 else 0.5) then table.insert(list, q) end
	end
	return list
end

---------------------------------------------------------------- план
local function begin(): string return Tree.starts[State.char.class] end
--- Узлы множества, до которых можно дойти от начала; вторым — порядок обхода.
local function reach(set)
	local s = begin()
	local seen, queue, i = { [s] = true }, { s }, 1
	while queue[i] do
		for _, l in Tree.nodes[queue[i]].links do
			if set[l] and not seen[l] then
				seen[l] = true
				table.insert(queue, l)
			end
		end
		i += 1
	end
	return seen, queue
end
local function newPlan() return { seq = {}, del = {}, want = {}, add = 0, back = 0 } end
--- Привести план в порядок после любых перемен — своих или пришедших с сервера.
local function settle(pl)
	local have = State.char.passive
	local want = table.clone(have)
	for id in pl.del do want[id] = nil end
	for _, id in pl.seq do want[id] = true end
	if #pl.seq > 0 or next(pl.del) then
		local seen = reach(want)
		for id in table.clone(want) do if not seen[id] then want[id] = nil end end
	end
	local seq, del, back, had = {}, {}, 0, {}
	for _, id in pl.seq do
		if want[id] and not have[id] and not had[id] then
			had[id] = true
			table.insert(seq, id)
		end
	end
	for id in have do
		if not want[id] then
			del[id] = true
			back += 1
		end
	end
	pl.want, pl.seq, pl.del, pl.add, pl.back = want, seq, del, #seq, back
end
--- Каким станет желаемое древо после щелчка по узлу: множество, путь (если узел добавляется), сколько узлов затронуто.
local function after(pl, id: string)
	local set = table.clone(pl.want)
	if set[id] then
		set[id] = nil
		local seen, k = reach(set), 1
		for q in table.clone(set) do
			if not seen[q] then
				set[q] = nil
				k += 1
			end
		end
		return set, nil, k
	end
	local path = Tree.path(pl.want, State.char.class, id)
	for _, q in path or {} do set[q] = true end
	return set, path, if path then #path else 0
end
local function toggle(pl, id: string): boolean
	local have = State.char.passive
	local set, path = after(pl, id)
	if path then for _, q in path do if have[q] then pl.del[q] = nil else table.insert(pl.seq, q) end end
	elseif pl.want[id] then
		for q in have do if not set[q] then pl.del[q] = true end end
		local seq = {}
		for _, q in pl.seq do if set[q] then table.insert(seq, q) end end
		pl.seq = seq
	else return false end
	settle(pl)
	return true
end
--- Порядок запросов: { {"back", узел} | {"take", {узлы}} } — древо ни на шаг не рвётся. Вторым — сколько узлов плана хватит очков взять.
local function steps(pl)
	local char = State.char
	local t, pts, class = table.clone(char.passive), char.passivePts, char.class
	local list, done, back = {}, 0, {}
	local _, order = reach(t)
	for i = #order, 1, -1 do if pl.del[order[i]] then table.insert(back, order[i]) end end -- начинаем с дальних
	local left = table.clone(pl.seq)
	repeat
		local moved = false
		for i, id in back do
			if id and Tree.canDrop(t, class, id) then
				t[id], back[i], moved = nil, false, true
				pts += 1
				table.insert(list, { "back", id })
			end
		end
		local batch, i = {}, 1
		while i <= #left do
			if pts > 0 and #batch < 60 and Tree.canTake(t, class, left[i]) then
				local id = table.remove(left, i)
				t[id], moved = true, true
				pts -= 1
				done += 1
				table.insert(batch, id)
				i = 1
			else i += 1 end
		end
		if #batch > 0 then table.insert(list, { "take", batch }) end
	until not moved
	return list, done
end
--- Возврат n узлов: сколько бесплатно и сколько золота за остальные.
local function backCost(n: number): (number, number)
	local one = Costs.refund({ lvl = State.char.lvl, refund = 0 })
	if one == 0 then return n, 0 end
	local free = math.min(n, State.char.refund)
	return free, (n - free) * one
end

---------------------------------------------------------------- описание узла
local function kindName(n): (string, string)
	if n.kind == "key" then return L("Keystone", "Ключевой узел"), "e0b0ff"
	elseif n.kind == "notable" then return L("Notable", "Большой узел"), "goldHi"
	elseif n.kind == "socket" then return L("Jewel socket", "Гнездо самоцвета"), "8ff0d0"
	elseif n.kind == "start" then return L("Beginning", "Начало пути"), "goldHi"
	elseif n.kind == "road" then return L("Road", "Дорога"), "text" end
	return L("Node", "Узел"), "text"
end
local function jewelLines(box, it, order: number)
	local i = 0
	Items.each(it, function(st, v)
		i += 1
		Ui.text(box, bright(st, v), { size = 13, color = "8fb4ff", rich = true, wrap = true, o = order + i })
	end)
end
local function diffBox(box, title: string, list, order: number, max: number)
	if #list == 0 then return end
	local f = Ui.frame(box, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 1, bg = "000000", tr = 0.65, corner = 5, pad = { 9, 6 }, o = order })
	Ui.text(f, title, { size = 12, font = "bold", color = "goldDim", o = 0 })
	for i, q in list do
		if i > max then
			Ui.text(f, L(`and ${#list - max} more`, `и ещё {#list - max}`), { size = 12, color = "faint", o = i })
			break
		end
		local t, c = delta(q)
		Comp.stat(f, q[1], t, { color = c, o = i, s = U(1, 0, 0, 17) })
	end
end
--- Содержимое подсказки узла. o.max — строк сравнения, o.finger — подсказки для пальца.
local function nodeBox(box, id: string, pl, o)
	local n, char = Tree.nodes[id], State.char
	local kind, col = kindName(n)
	local title = if n.name then Loc.t(n.name) elseif n.kind == "start" then Loc.t(Data.classes[n.class].name) else kind
	Ui.text(box, title, { size = 17, font = "head", color = if n.kind == "start" then Theme.shade(Theme.color(Data.classes[n.class].color), 0.3) else col, wrap = true, o = 1 })
	local cl = n.cluster and CLUSTER[n.cluster] and Loc.t(CLUSTER[n.cluster])
	local sub = if n.name or n.kind == "start" then kind else ""
	if cl and cl ~= title then sub ..= (if sub == "" then "" else "  ·  ") .. L(`constellation “{cl}”`, `созвездие «{cl}»`) end
	if sub ~= "" then Ui.text(box, sub, { size = 12, color = "faint", wrap = true, o = 2 }) end
	if n.desc then Ui.text(box, Loc.t(n.desc), { size = 14, color = "e6d8f6", wrap = true, o = 3 })
	else for i, m in n.mods do Ui.text(box, bright(m[1], m[2]), { size = 14, color = "8fb4ff", rich = true, wrap = true, o = 3 + i }) end end
	if n.kind == "start" then
		if id ~= begin() then Ui.text(box, L("Another class begins here. Your paths go around it.", "Отсюда начинает другой класс. Твои пути обходят это место."), { size = 12, color = "dim", wrap = true, o = 20 }) end
		return
	end
	if n.kind == "socket" then
		local it = char.jewels[id]
		if it then
			Ui.text(box, Items.name(it), { size = 14, font = "bold", color = Items.color(it), wrap = true, o = 10 })
			jewelLines(box, it, 10)
		else Ui.text(box, L("Holds a tree jewel. Its properties work while the socket is taken.", "Сюда вставляют самоцвет древа: его свойства работают, пока гнездо взято."), { size = 13, color = "dim", wrap = true, o = 10 }) end
	end
	local set, path, k = after(pl, id)
	local list = if path or pl.want[id] then changes(pl.want, set) else {}
	local click = if o.finger then nil else L("Click to ", "Щелчок — ")
	local function line(t: string, c, order: number) Ui.text(box, t, { size = 13, color = c, wrap = true, rich = true, o = order }) end
	if path then
		diffBox(box, if k > 1 then L("The whole path gives", "Весь путь даст") else L("Will give", "Даст"), list, 30, o.max or 7)
		local spare = char.passivePts + pl.back - pl.add
		line(L("Path: ", "Путь: ") .. Theme.rich(nodesN(k), PLAN, true) .. "  ·  " .. (if spare >= k then L("free: ", "свободно: ") .. pointsN(math.max(0, spare)) else Theme.rich(L("short of ", "не хватает: ") .. pointsN(k - math.max(0, spare)), "bad")), "text", 40)
		if click then line(click .. (if pl.del[id] then L("keep the node", "оставить узел") else L("plan this path", "добавить путь в план")), "faint", 41) end
	elseif pl.want[id] then
		if char.passive[id] then
			line(Theme.rich(L("Taken", "Взят"), "goldHi", true) .. (if k > 1 then L(`  ·  holds {k - 1} more behind it`, `  ·  за ним держатся ещё {nodesN(k - 1)}`) else ""), "dim", 31)
			diffBox(box, L("Without it", "Без него"), list, 32, o.max or 5)
			local free, gold = backCost(pl.back + k)
			local cost = if gold == 0 then L("free", "бесплатно") elseif free > 0 then L(`{free} free, `, `{free} бесплатно, `) .. Format.int(gold) .. L(" gold", " золота") else Format.int(gold) .. L(" gold", " золота")
			if click then line(click .. (if n.kind == "socket" then L("choose a jewel or refund", "выбрать камень или вернуть узел") else L("refund ", "вернуть ") .. nodesN(k) .. ": " .. cost), "faint", 41)
			else line(L("Refund: ", "Возврат: ") .. nodesN(k) .. ", " .. cost, "dim", 41) end
		else
			line(Theme.rich(L("In the plan", "В плане"), PLAN, true) .. (if k > 1 then "  ·  " .. L(`{k - 1} more behind it`, `за ним ещё {nodesN(k - 1)}`) else ""), "dim", 31)
			if click then line(click .. L("remove from the plan", "убрать из плана"), "faint", 41) end
		end
	else line(L("No way to this node", "К этому узлу не пройти"), "bad", 31) end
end

---------------------------------------------------------------- самоцвет в гнездо
local function jewelModal(w, id: string, refund)
	local small = w.compact
	Comp.modal(L("Jewel socket", "Гнездо самоцвета"), { w = if small then 560 else 620 }, function(body, close)
		local busy = false
		local function send(ref: string?)
			if busy then return end
			busy = true
			task.spawn(function()
				local ok = Ctl.ask("Tree.jewel", id, ref)
				busy = false
				if ok then
					sound("equip_jewel")
					close()
				end
			end)
		end
		local function row(parent, it, order: number, make)
			local c = Comp.card(parent, { s = U(1, 0, 0, 0), auto = "y", o = order, list = "x", gap = 11, pad = { 9, 8 } })
			Slot.new(c, { size = 48, get = function() return it end, o = 1, fixed = true, click = function() end }).set(it)
			local col = Ui.frame(c, { s = U(0, 10, 0, 0), auto = "y", grow = 1, list = "y", gap = 2, o = 2 })
			Ui.text(col, Items.name(it), { size = 14, font = "bold", color = Items.color(it), wrap = true, o = 1 })
			jewelLines(col, it, 1)
			make(c)
		end
		local cur = State.char.jewels[id]
		if cur then
			row(body, cur, 1, function(c) Comp.button(c, L("Remove", "Вынуть"), { s = U(0, 118, 0, 34), icon = "bag", o = 3 }, function() send(nil) end) end)
		else Ui.text(body, L("The socket is empty.", "Гнездо пустое."), { size = 14, color = "dim", x = "c", wrap = true, o = 1 }) end
		local list = {}
		for i = 1, Data.Balance.INV_SIZE do
			local it = State.char.inv[tostring(i)]
			if it and Items.base(it).slot == "jewel" then table.insert(list, { "inv/" .. i, it, Items.score(it) }) end
		end
		table.sort(list, function(a, b) return a[3] > b[3] end)
		if #list == 0 then
			Ui.text(body, L("No tree jewels in the bag. Crimson, Viridian and Cobalt Jewels drop from any enemy from level 12.", "В рюкзаке нет самоцветов древа. Багровые, изумрудные и кобальтовые выпадают из любых врагов с 12 уровня."), { size = 13, color = "faint", x = "c", wrap = true, o = 2 })
		else
			Ui.text(body, L("From the bag", "Из рюкзака"), { size = 13, font = "bold", color = "goldDim", o = 2, s = U(1, 0, 0, 16) })
			local box = Comp.scroll(body, { s = U(1, 0, 0, math.min(#list * 92, if small then 190 else 330)), o = 3, gap = 6 })
			for i, q in list do
				row(box, q[2], i, function(c)
					local need = Items.req(q[2]).lvl or 1
					local b = Comp.button(c, if cur then L("Swap", "Заменить") else L("Place", "Вставить"), { s = U(0, 118, 0, 34), kind = "gold", o = 3 }, function() send(q[1]) end)
					if State.char.lvl < need then
						Comp.enable(b, false)
						Tip.text(b, L("Needs level ", "Нужен уровень ") .. need)
					end
				end)
			end
		end
		Comp.button(body, L("Refund the node", "Вернуть узел"), { icon = "undo", kind = "ghost", o = 9, h = 30, size = 13 }, function()
			close()
			refund()
		end)
	end)
end
--- Возвраты: очки, Сфера сожаления, полный сброс Часами возвращения.
local function resetModal()
	Comp.modal(L("Refunds", "Возврат узлов"), { w = 500 }, function(body, close)
		local char = State.char
		local one = Costs.refund({ lvl = char.lvl, refund = 0 })
		Ui.text(body, if one == 0 then L(`Up to level {Costs.FREE_RESPEC} nodes are refunded for free: experiment.`, `До {Costs.FREE_RESPEC} уровня узлы возвращаются бесплатно — пробуй смело.`)
			else L(`Click a taken node to give it back. A refund point is spent first, then {Format.int(one)} gold per node.`, `Щёлкни взятый узел, чтобы отдать его. Сначала тратятся очки возврата, потом — {Format.int(one)} золота за узел.`), { size = 14, wrap = true, x = "c", o = 1 })
		local function row(order: number, stack: string, t: string, name: string, kind: string, fn)
			local n = State.have(stack)
			local c = Comp.card(body, { s = U(1, 0, 0, 0), auto = "y", o = order, list = "x", gap = 11, pad = { 9, 8 } })
			Slot.stack(c, stack, n, { size = 46, o = 1 })
			local col = Ui.frame(c, { s = U(0, 10, 0, 0), auto = "y", grow = 1, list = "y", gap = 2, o = 2 })
			Ui.text(col, Loc.t(Data.materials[stack].name), { size = 14, font = "bold", color = "goldHi", wrap = true, o = 1 })
			Ui.text(col, t, { size = 13, color = "dim", wrap = true, o = 2 })
			Comp.button(c, name, { s = U(0, 128, 0, 34), kind = kind, o = 3, off = n < 1, size = 13 }, fn)
		end
		row(2, "orb_regret", L("One more refund point. You have: ", "Ещё одно очко возврата. Сейчас их: ") .. char.refund, L("Use", "Использовать"), "gold", function()
			close()
			task.spawn(function() if Ctl.ask("Inv.use", "orb_regret") then Ctl.Toast.show(L("+1 refund point", "+1 очко возврата"), { icon = "undo", color = "good" }) end end)
		end)
		row(3, "token_respec", L("Returns the whole tree and all attributes at once.", "Разом возвращает всё древо и все атрибуты."), L("Reset all", "Сбросить всё"), "red", function()
			close()
			Comp.confirm(L("Reset the whole tree?", "Сбросить всё древо?"), L("Every node and attribute point comes back, jewels go to the bag.", "Вернутся все узлы и очки атрибутов, самоцветы лягут в рюкзак."), { yes = L("Reset", "Сбросить"), kind = "red" }, function() task.spawn(Ctl.ask, "Inv.use", "token_respec") end)
		end)
	end)
end

---------------------------------------------------------------- древо
local ORDER = {}
for i, s in Data.list.stats do ORDER[s.id] = i end
local DEFENCE = { "^life", "^mana", "^barrier", "^armour", "^evasion", "^def", "^block", "^res", "^dr", "^dmg_taken", "^thorns", "^stun_res", "^ail_avoid", "^heal", "^vit" }
local function isDefence(id: string): boolean
	for _, p in DEFENCE do if string.find(id, p) then return true end end
	return false
end
local QUICK = { "life_inc", "barrier_inc", "armour_inc", "evasion_inc", "res_elem", "crit_inc", "attack_inc", "spell_inc", "minion_dmg" }

local function treePage(w, page)
	local small, W, H = w.compact, w.size.X, w.size.Y
	local LW = if small then 0 else 300
	local left = if small then 0 else LW + 10
	local mid = (W + left) / 2
	if w.mem.who ~= w.who then w.mem.who, w.mem.plan, w.mem.cam = w.who, nil, nil end
	w.mem.plan = w.mem.plan or newPlan()
	local pl = w.mem.plan
	settle(pl)
	local first = w.mem.cam == nil
	local sky, all, select, act
	local sel, card, busy, jewelRef = nil, nil, false, nil

	local over = nil -- узел под курсором
	local function onHover(id)
		over = id
		if not id then
			sky.hot(nil)
			if not sel then sky.select(nil) end
			Tip.hide()
			return
		end
		local _, path = after(pl, id)
		sky.hot(path)
		sky.select(id)
		Tip.show(sky.spot(id), function() nodeBox(Tip.box(320), id, pl, {}) end)
	end
	local function onTap(id, finger, p)
		if not id then
			if finger and sky.far then
				-- издалека палец промахивается: сначала подлетаем
				sky.fly(sky.x + (p.X - mid) / sky.k, sky.y + (p.Y - H / 2) / sky.k, 1.1, 0.45)
			end
			return select(nil)
		end
		if finger then
			if sky.k < 0.5 then sky.go(id, 1.15) end
			if sel ~= id then
				sound("click")
				return select(id)
			end
		end
		act(id)
		if finger then select(id) end
	end
	sky = Sky.new(page, { w = W, h = H, left = left, class = State.char.class, trove = w.trove, cam = w.mem.cam, tap = onTap, hover = onHover,
		jewel = function(id)
			local it = State.char.jewels[id]
			return it and (JEWEL[it.b] or Items.color(it))
		end })
	w.sky = sky
	Ui.stroke(sky.view, "line", 1)

	------------------------------------------------ щелчок по узлу
	function act(id: string)
		if busy then return end
		local n, char = Tree.nodes[id], State.char
		if n.kind == "start" then return end
		if n.kind == "socket" and char.passive[id] and pl.want[id] then
			if jewelRef then
				local ref = jewelRef
				jewelRef = nil
				w.arg = nil
				task.spawn(function()
					if Ctl.ask("Tree.jewel", id, ref) then sound("equip_jewel") end
					if page.Parent then all() end
				end)
				return
			end
			return jewelModal(w, id, function()
				toggle(pl, id)
				all()
			end)
		end
		if not toggle(pl, id) then
			sound("error")
			return
		end
		sound("click")
		Tip.hide()
		sky.over = nil
		sky.hot(nil)
		all()
	end

	------------------------------------------------ карточка узла для пальца
	local CW = if small then 282 else 320
	local BW, BH = if small then W - 60 else math.min(1040, W - left - 130), if small then 48 else 70 -- карточка узла и полоса плана
	function select(id)
		sel = id
		if card then card:Destroy() card = nil end
		sky.select(id)
		if not id then
			sky.hot(nil)
			if all then all() end
			return
		end
		local n, char = Tree.nodes[id], State.char
		local _, path, k = after(pl, id)
		sky.hot(path)
		card = Comp.panel(page, { name = "Card", s = U(0, CW, 0, 0), auto = "y", a = "tr", p = U(1, -8, 0, 8), active = true, gems = false, corner = 7, z = 9 })
		local col = Ui.frame(card, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 4, pad = { 12, 10, 12, 12 }, z = 4 })
		nodeBox(col, id, pl, { finger = true, max = if small then 4 else 7 })
		if n.kind ~= "start" then
			local own, want = char.passive[id], pl.want[id]
			local r = Ui.frame(col, { s = U(1, 0, 0, 38), list = "x", gap = 7, o = 60, pad = { 0, 3, 0, 0 } })
			if n.kind == "socket" and own and want then Comp.button(r, L("Jewel", "Камень"), { s = U(0.5, -4, 1, 0), kind = "gold", icon = "kind_jewel", o = 1 }, function() act(id) end)
				Comp.button(r, L("Refund", "Вернуть"), { s = U(0.5, -4, 1, 0), icon = "undo", o = 2 }, function()
					toggle(pl, id)
					select(id)
					all()
				end)
			else
				Comp.button(r, if want and own then L("Refund ", "Вернуть ") .. nodesN(k) elseif want then L("Remove from plan", "Убрать из плана") elseif own then L("Keep", "Оставить") else L("Plan: ", "В план: ") .. pointsN(k),
					{ s = U(1, 0, 1, 0), kind = if want then "slate" else "gold", icon = if want and own then "undo" elseif want then "minus" else "plus", o = 1, off = not path and not want }, function()
						act(id)
						select(id)
					end)
			end
		end
		-- узел не должен оказаться под карточкой, полосой плана или у самого края
		local p = sky.at(id)
		local dx, dy = p.X - math.clamp(p.X, 90, math.max(100, W - CW - 60)), p.Y - math.clamp(p.Y, 46, H - BH - 44)
		if sky.k >= 0.5 and (dx ~= 0 or dy ~= 0) then sky.fly(sky.x + dx / sky.k, sky.y + dy / sky.k, sky.k, 0.3) end
		all()
	end

	------------------------------------------------ полоса плана
	local bar = sky.cover(Comp.panel(page, { name = "Plan", s = U(0, BW, 0, BH), a = V2(0.5, 1), p = U(0, if small then 52 + BW / 2 else mid, 1, if small then -5 else -12), active = true, gems = false, corner = 8, z = 8, vis = false }))
	local line = Ui.frame(bar, { s = U(1, 0, 1, 0), list = "x", gap = if small then 8 else 12, pad = { if small then 11 else 16, 5, if small then 7 else 12, 5 }, z = 4 })
	local info = Ui.frame(line, { s = U(0, if small then 172 else 205, 1, 0), list = "y", gap = if small then 0 else 3, ay = "c", o = 1 })
	local title = Ui.text(info, "", { size = if small then 14 else 17, font = "head", color = "goldHi", o = 1 })
	local sub = Ui.text(info, "", { size = 12, color = "dim", rich = true, o = 2 })
	local cols = math.max(1, (BW - (if small then 392 else 575)) // (if small then 128 else 140)) -- сколько изменений в ряд
	local chips = Ui.frame(line, { s = U(0, 10, 0, if small then 36 else 54), grow = 1, o = 2 })
	local no = if small then Comp.iconButton(line, "cross", { n = 34, o = 3 }, function() end) else Comp.button(line, L("Cancel", "Отмена"), { s = U(0, 104, 0, 40), o = 3 }, function() end)
	local go = Comp.button(line, "…", { name = "Apply", s = U(0, if small then 138 else 186, 0, if small then 34 else 42), kind = "gold", icon = "check", o = 4 }, function() end)
	no.Activated:Connect(function()
		if busy then return end
		pl.seq, pl.del = {}, {}
		settle(pl)
		if sel then select(sel) end
		all()
	end)
	local function apply()
		if busy then return end
		busy = true
		all()
		local list = steps(pl)
		local n = 0
		for _, q in list do
			if q[1] == "back" then
				n += 1
				Comp.label(go, L("Refunding ", "Возвращаю ") .. n .. "/" .. pl.back + n)
			end
			local ok, err
			for _ = 1, 5 do
				if q[1] == "back" then ok, err = Ctl.quiet("Tree.refund", q[2]) else ok, err = Ctl.quiet("Tree.alloc", q[2]) end
				if ok or err ~= "err_rate" then break end
				task.wait(0.3)
			end
			if not ok then
				Ctl.Toast.err(err)
				break
			end
			if q[1] == "back" then task.wait(0.13) end
		end
		busy = false
		if page.Parent then
			settle(pl)
			if sel then select(sel) end
			all()
		end
	end
	go.Activated:Connect(function() if not go:GetAttribute("Off") then task.spawn(apply) end end)
	Tip.custom(info, function(box)
		Ui.text(box, L("Plan", "План"), { size = 16, font = "head", color = "goldHi", o = 1 })
		local names = {}
		for _, id in pl.seq do if Tree.nodes[id].name then table.insert(names, Theme.rich(Loc.t(Tree.nodes[id].name), if Tree.nodes[id].kind == "key" then "e0b0ff" else "goldHi")) end end
		if #names > 0 then Ui.text(box, table.concat(names, ", "), { size = 13, wrap = true, rich = true, o = 2 }) end
		diffBox(box, L("Changes", "Что изменится"), changes(State.char.passive, pl.want), 3, 16)
		Ui.text(box, L("The plan may be longer than your points: it will wait for the next levels.", "План может быть длиннее, чем хватает очков: он дождётся следующих уровней."), { size = 12, color = "faint", wrap = true, o = 4 })
	end)
	local function drawBar()
		local n, back = pl.add, pl.back
		bar.Visible = n + back > 0 or busy
		if not bar.Visible then return end
		local wide = if small and card then BW - CW - 4 else BW
		bar.Size, bar.Position = U(0, wide, 0, BH), U(0, if small then 52 + wide / 2 else mid, 1, if small then -5 else -12)
		chips.Visible = not (small and card)
		info.Size = U(0, if small then (if card then wide - 224 else 172) else 205, 1, 0)
		local spare = State.char.passivePts + back - n
		local free, gold = backCost(back)
		title.Text = if n > 0 and back > 0 then L("Reroute ", "Замена ") .. `−{back} +{n}` elseif back > 0 then L("Refund: ", "Возврат: ") .. nodesN(back) else L("Plan: ", "План: ") .. nodesN(n)
		local t = if spare >= 0 then L("Points left: ", "Останется очков: ") .. spare else Theme.rich(L("Short of ", "Не хватает: ") .. pointsN(-spare), "warn")
		if gold > 0 then t = Theme.rich(Format.int(gold) .. L(" gold", " золота"), if gold > State.gold() then "bad" else "ffd35a", true) .. (if free > 0 then L(`, {free} free`, `, {free} даром`) else "")
		elseif back > 0 and n == 0 then t = L("Free of charge", "Бесплатно") end
		sub.Text = t
		if not busy then
			local list, done = steps(pl)
			Comp.label(go, if n > 0 and back > 0 then L("Rebuild", "Перестроить") elseif back > 0 then L("Refund ", "Вернуть ") .. back elseif done > 0 and done < n then L(`Take {done} of {n}`, `Вложить {done} из {n}`) else L("Take ", "Вложить ") .. n)
			Comp.enable(go, #list > 0 and gold <= State.gold())
		else Comp.enable(go, false) end
		Comp.enable(no, not busy)
		if busy then return end
		Ui.clear(chips)
		if chips.Visible then
			local list, h = changes(State.char.passive, pl.want), if small then 18 else 27
			for i, q in list do
				if i > cols * 2 then break end
				local v, c = delta(q)
				local f = Ui.frame(chips, { s = U(1 / cols, -5, 0, h - 3), p = U((i - 1) % cols / cols, 0, 0, (i - 1) // cols * h + 1), bg = "0b0d14", tr = 0.4, corner = 4 })
				Ui.text(f, string.match(q[1], ": (.+)") or q[1], { size = 12, color = "dim", s = U(1, if small then -62 else -72, 1, 0), p = U(0, 8, 0, 0), trunc = true })
				Ui.text(f, v, { size = 13, font = "bold", color = c, s = U(0, 60, 1, 0), a = "tr", p = U(1, -7, 0, 0), x = "r" })
			end
		end
	end

	------------------------------------------------ поиск
	local hay, found, at = nil, {}, 0
	local list, counter, box -- список слева, счётчик, поле
	local function haystack()
		hay = {}
		for _, n in Tree.list do
			if n.kind ~= "start" then
				local t = { n.name and Loc.t(n.name) or "", n.desc and Loc.t(n.desc) or "" }
				for _, m in n.mods do table.insert(t, Text.stat(m[1], m[2])) end
				if n.kind == "socket" then table.insert(t, L("jewel socket", "гнездо самоцвета, камень")) elseif n.kind == "key" then table.insert(t, L("keystone", "ключевой узел")) end
				hay[n.id] = Util.lower(table.concat(t, " "))
			end
		end
	end
	--- Сколько очков до каждого узла от желаемого древа.
	local function prices()
		local dist, queue, i = { [begin()] = 0 }, { begin() }, 1
		for id in pl.want do
			dist[id] = 0
			table.insert(queue, id)
		end
		while queue[i] do
			for _, l in Tree.nodes[queue[i]].links do
				if not dist[l] and Tree.nodes[l].kind ~= "start" then
					dist[l] = dist[queue[i]] + 1
					table.insert(queue, l)
				end
			end
			i += 1
		end
		return dist
	end
	local totals, setHead
	local dist = {}
	local function find(text: string)
		local q = {}
		for s in string.gmatch(Util.lower(text), "%S+") do table.insert(q, s) end
		found, at = {}, 0
		local on = #q > 0 and #text >= 2
		if on then
			if not hay then haystack() end
			dist = prices()
			for _, n in Tree.list do
				local h, ok = hay[n.id], true
				if h then
					for _, s in q do if not string.find(h, s, 1, true) then ok = false break end end
					if ok then table.insert(found, n.id) end
				end
			end
			table.sort(found, function(a, b) return if dist[a] ~= dist[b] then (dist[a] or 999) < (dist[b] or 999) else a < b end)
		end
		sky.marks(if on then found else nil)
		counter.Visible = on
		box.box.Size = U(1, if on then -152 else -40, 1, 0)
		counter.N.Text = if #found == 0 then L("nothing", "ничего") else tostring(#found)
		counter.N.TextColor3 = if #found == 0 then Theme.bad else Theme.goldHi
		if totals then totals(on) end
	end
	local function jump(d: number)
		if #found == 0 then return end
		at = (at - 1 + d) % #found + 1
		if at == 0 then at = 1 end
		counter.N.Text = `{at}/{#found}`
		sky.go(found[at], if small then 1.2 else 1)
		if Ui.touch then select(found[at]) else sky.select(found[at]) end
	end
	local function searchBox(parent, o)
		local f = Ui.frame(parent, o)
		local inp = Comp.input(f, { s = U(1, 0, 1, 0), icon = "search", live = true, max = 40, size = 13, hint = L("Name or property", "Название или свойство") }, function(t) find(t) end)
		inp.box.FocusLost:Connect(function(enter) if enter then jump(1) end end)
		counter = Ui.frame(f, { s = U(0, 112, 1, 0), a = "tr", list = "x", gap = 1, ax = "r", vis = false, z = 5 })
		Ui.text(counter, "", { name = "N", size = 13, font = "bold", color = "goldHi", o = 1 })
		for i, q in { { "chev_left", -1 }, { "chev_right", 1 } } do Comp.iconButton(counter, q[1], { n = 26, kind = "ghost", o = 1 + i }, function() jump(q[2]) end) end
		local x = Comp.iconButton(counter, "cross", { n = 24, kind = "ghost", o = 4 }, function() inp.set("") end)
		x.Name = "Clear"
		box = inp
		return f
	end

	------------------------------------------------ что даёт древо
	local function sums(set)
		local out = {}
		local function put(id, v) out[id] = (out[id] or 0) + v end
		for _, m in Tree.nodes[begin()].mods do put(m[1], m[2]) end
		for id in set do
			local n = Tree.nodes[id]
			if n then
				for _, m in n.mods do put(m[1], m[2]) end
				local it = n.kind == "socket" and State.char.jewels[id]
				if it then Items.each(it, function(st, v) put(st, v) end) end
			end
		end
		return out
	end
	local function named(parent, id: string, right: string?, order: number, c)
		local n = Tree.nodes[id]
		local f = Ui.press(parent, { s = U(1, 0, 0, 27), o = order }, function()
			sky.go(id, if small then 1.2 else 1)
			if Ui.touch then select(id) else sky.select(id) end
		end)
		local bg = Ui.frame(f, { s = U(1, 0, 1, 0), corner = 5, z = 0 })
		Comp.lively(f, bg)
		local icon = if n.kind == "key" then n.icon elseif n.kind == "socket" then "kind_jewel" else "stat_" .. n.mods[1][1]
		Comp.icon(f, icon, { size = 18, color = if n.kind == "key" then "e0b0ff" elseif n.kind == "socket" then "8ff0d0" else Sky.statColor(n.mods[1][1]), p = U(0, 3, 0.5, 0), a = V2(0, 0.5), z = 2 })
		Ui.text(f, if n.name then Loc.t(n.name) else (kindName(n)), { size = 13, font = "bold", color = c or (if n.kind == "key" then "e0b0ff" else "goldHi"), s = U(1, -84, 1, 0), p = U(0, 27, 0, 0), trunc = true, z = 2 })
		if right then Ui.text(f, right, { size = 12, color = "dim", s = U(0, 60, 1, 0), a = "tr", x = "r", z = 2 }) end
		return f
	end
	function totals(searching: boolean?)
		if not list or not list.Parent then return end
		if searching == nil then searching = box ~= nil and #found > 0 end
		setHead(if searching then L("Found", "Найдено") else L("The tree gives", "Древо даёт"))
		Ui.clear(list)
		local k = 0
		local function nx() k += 1 return k end
		if searching then
			-- найденное: большие узлы списком, малые — числом
			local rest = 0
			for _, id in found do
				local n = Tree.nodes[id]
				if n.name and k < 60 then
					local own = pl.want[id]
					named(list, id, if State.char.passive[id] then L("taken", "взят") elseif own then L("planned", "в плане") else pointsN(dist[id] or 0), nx(), if own then "faint" else nil)
				else rest += 1 end
			end
			if rest > 0 then Ui.text(list, L(`Small nodes: {rest}`, `Малых узлов: {rest}`), { size = 13, color = "dim", o = 900, pad = { 4, 4 } }) end
			if #found == 0 then Comp.empty(list, "search", L("Nothing like that on the tree", "Такого на древе нет"), { o = 901 }) end
			return
		end
		local was, now = sums(State.char.passive), sums(pl.want)
		for id in was do if not now[id] then now[id] = 0 end end
		for _, n in Tree.list do
			if n.kind == "key" and (pl.want[n.id] or State.char.passive[n.id]) then
				named(list, n.id, if not State.char.passive[n.id] then L("planned", "в плане") elseif not pl.want[n.id] then L("refund", "возврат") else nil, nx())
			end
		end
		local ids = {}
		for id in now do table.insert(ids, id) end
		table.sort(ids, function(a, b) return (ORDER[a] or 999) < (ORDER[b] or 999) end)
		for g = 1, 2 do
			local head = false
			for _, id in ids do
				if isDefence(id) == (g == 2) then
					if not head then
						head = true
						Ui.text(list, if g == 1 then L("Attack and more", "Атака и прочее") else L("Defence", "Защита"), { size = 12, font = "bold", color = "goldDim", o = nx(), pad = { 2, if k > 1 then 6 else 0, 0, 1 } })
					end
					local v, old = now[id], was[id] or 0
					local f = Ui.press(list, { s = U(1, 0, 0, 0), auto = "y", o = nx() }, function() if box then box.set(phrase(id)) end end)
					local bg = Ui.frame(f, { s = U(1, 0, 1, 0), corner = 4, z = 0 })
					Comp.lively(f, bg)
					Comp.icon(f, "stat_" .. id, { size = 16, color = Sky.statColor(id), p = U(0, 3, 0, 3), z = 2 })
					local same = math.abs(v - old) < 0.001
					Ui.text(f, bright(id, v, if same then nil elseif v > old then "good" else "bad"), { size = 13, color = "c8c6cc", rich = true, wrap = true, s = U(1, -28, 0, 0), auto = "y", p = U(0, 25, 0, 0), pad = { 0, 3 }, z = 2 })
				end
			end
		end
		if next(State.char.passive) == nil and pl.add == 0 then
			Ui.text(list, L("Nothing taken yet. Begin from your class sign and walk to the big stars.", "Пока ничего не взято. Начни от знака своего класса и иди к большим звёздам."), { size = 13, color = "faint", wrap = true, o = 950, pad = { 2, 8 } })
		end
	end
	local function side(parent, y: number)
		local head, was
		function setHead(t: string)
			if t == was then return end
			was = t
			if head then head:Destroy() end
			head = Comp.head(parent, t, { s = U(1, 0, 0, 22), p = U(0, 0, 0, y) })
		end
		list = Comp.scroll(parent, { name = "Sums", s = U(1, 6, 1, -y - 26), p = U(0, 0, 0, y + 26), gap = 1, pad = { 0, 2 } })
	end

	------------------------------------------------ панели и кнопки
	local function button(parent, icon: string, order: number, tip: string, fn, kind: string?)
		local b = Comp.iconButton(parent, icon, { n = if small then 38 else 40, kind = kind or "slate", o = order, tip = if Ui.touch then nil else tip }, fn)
		b.Name = "Btn_" .. icon
		return b
	end
	if small then
		local col = sky.cover(Ui.frame(page, { s = U(0, 38, 0, 0), auto = "y", p = U(0, 6, 0, 6), list = "y", gap = 6, z = 7 }))
		local bar2 = sky.cover(searchBox(page, { s = U(0, 330, 0, 38), p = U(0, 52, 0, 6), z = 9, vis = false, bg = "0b0d14", tr = 0.1, corner = 6 }))
		local sheet = sky.cover(Comp.panel(page, { name = "Sheet", s = U(0, 300, 1, -12), p = U(0, 52, 0, 6), active = true, gems = false, corner = 7, z = 10, vis = false }))
		local inner = Ui.frame(sheet, { s = U(1, 0, 1, 0), pad = { 12, 9, 10, 9 }, z = 4 })
		button(col, "search", 1, L("Search", "Поиск"), function()
			bar2.Visible, sheet.Visible = not bar2.Visible, false
			if not bar2.Visible then box.set("") elseif not Ui.touch then box.box:CaptureFocus() end
		end)
		button(col, "stats", 2, L("What the tree gives", "Что даёт древо"), function()
			sheet.Visible, bar2.Visible = not sheet.Visible, false
			totals()
		end)
		button(col, "home", 3, L("To my nodes", "К своим узлам"), function() sky.home() end)
		button(col, "map", 4, L("Whole tree", "Всё древо"), function() sky.all() end)
		side(inner, 0)
	else
		local p = sky.cover(Comp.panel(page, { name = "Side", s = U(0, LW - 10, 1, -20), p = U(0, 10, 0, 10), active = true, gems = false, corner = 7, z = 6 }))
		local inner = Ui.frame(p, { s = U(1, 0, 1, 0), pad = { 13, 12, 11, 11 }, z = 4 })
		searchBox(inner, { s = U(1, 0, 0, 34) })
		local q = Ui.frame(inner, { s = U(1, 0, 0, 28), p = U(0, 0, 0, 40), list = "x", gap = 2, flexX = "between" })
		for i, id in QUICK do Comp.iconButton(q, "stat_" .. id, { n = 28, kind = "ghost", o = i, icolor = Sky.statColor(id), tip = L("Find: ", "Найти: ") .. phrase(id) }, function() box.set(phrase(id)) end) end
		side(inner, 76)
		local col = sky.cover(Ui.frame(page, { s = U(0, 40, 0, 0), auto = "y", a = "br", p = U(1, -12, 1, -12), list = "y", gap = 6, z = 6 }))
		button(col, "plus", 1, L("Closer", "Ближе"), function() sky.zoom(1.45) end)
		button(col, "minus", 2, L("Further", "Дальше"), function() sky.zoom(1 / 1.45) end)
		button(col, "home", 3, L("To my nodes", "К своим узлам"), function() sky.home() end)
		button(col, "map", 4, L("Whole tree", "Всё древо"), function() sky.all() end)
	end
	local hint = Ui.text(page, if Ui.touch then L("Pinch to zoom  ·  tap a star to read it", "Щипок — ближе и дальше  ·  нажми звезду, чтобы прочесть") else L("Wheel — zoom  ·  drag — move  ·  click — path to the plan", "Колесо — ближе и дальше  ·  тяни — двигай  ·  щелчок — путь в план"),
		{ size = 12, color = "dim", edge = "05070d", edgeW = 1.5, a = V2(0.5, 1), p = U(0, if small then W / 2 else mid, 1, if small then -6 else -14), z = 5 })

	------------------------------------------------ камень ждёт гнезда
	local banner
	local function drawBanner()
		if banner then banner:Destroy() banner = nil end
		jewelRef = w.arg and w.arg.jewel or nil
		local it = jewelRef and State.item(jewelRef)
		if not it then
			jewelRef = nil
			return
		end
		local mine, near = {}, nil
		local d = prices()
		for _, n in Tree.list do
			if n.kind == "socket" then
				if State.char.passive[n.id] then table.insert(mine, n.id) elseif d[n.id] and (not near or d[n.id] < d[near]) then near = n.id end
			end
		end
		banner = sky.cover(Comp.panel(page, { name = "Banner", s = U(0, 0, 0, if small then 44 else 52), auto = "x", a = V2(0.5, 0), p = U(0, if small then W / 2 + 20 else mid, 0, if small then 6 else 14), active = true, gems = false, corner = 7, z = 8 }))
		local r = Ui.frame(banner, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 10, pad = { 12, 0, 8, 0 }, z = 4 })
		Slot.icon(r, it, { s = U(0, 34, 0, 34), o = 1 })
		Ui.text(r, if #mine > 0 then L("Choose a socket", "Выбери гнездо") else L("No socket taken yet", "Ни одного гнезда ещё не взято"), { size = 15, font = "head", color = "goldHi", o = 2 })
		if near then
			Comp.button(r, L("Nearest: ", "Ближайшее: ") .. pointsN(d[near]), { icon = "path", kind = if #mine > 0 then "slate" else "gold", o = 3, h = 32, size = 13 }, function()
				if not pl.want[near] then toggle(pl, near) end
				sky.go(near)
				all()
			end)
		end
		Comp.iconButton(r, "cross", { n = 28, kind = "ghost", o = 4 }, function()
			w.arg, jewelRef = nil, nil
			banner:Destroy()
			banner = nil
			sky.marks(nil)
		end)
		sky.marks(if #mine > 0 then mine else { near }, "8ff0d0", true)
		if #mine > 0 then sky.home() elseif near then sky.go(near, 0.7) end
	end

	------------------------------------------------ обновление
	local due = false
	function all()
		if due then return end
		due = true
		task.defer(function()
			due = false
			if not page.Parent then return end
			sky.paint(State.char.passive, pl.want)
			drawBar()
			totals()
			hint.Visible = not bar.Visible and not (small and (card or Ui.touch and sky.k > 0.9))
			if banner and not jewelRef then
				banner:Destroy()
				banner = nil
				sky.marks(nil)
			end
		end)
	end
	local before = table.clone(State.char.passive)
	w:on("char/passive", function()
		local new, large = {}, false
		local _, order = reach(State.char.passive)
		for _, id in order do
			if State.char.passive[id] and not before[id] then
				table.insert(new, id)
				large = large or Tree.nodes[id].name ~= nil
			end
		end
		before = table.clone(State.char.passive)
		settle(pl)
		if #new > 0 then
			sky.burst(new)
			sound(if large then "keynode" else "node")
		end
		all()
	end)
	w:on("char/jewels", function()
		for _, n in Tree.list do if n.kind == "socket" then sky.redraw(n.id) end end
		all()
	end)
	for _, p in { "char/passivePts", "char/refund", "char/lvl" } do w:on(p, all) end
	for _, p in { "char/gold", "char/equip", "char/attr" } do w:on(p, drawBar) end -- в бою золото меняется часто: всё небо не трогаем
	function w.show(arg)
		-- каждый показ: доводы окна
		drawBanner()
		if arg and arg.node and Tree.nodes[arg.node] then
			sky.go(arg.node, 1)
			sky.select(arg.node)
		elseif first and not banner then
			first = false
			sky.paint(State.char.passive, pl.want)
			sky.all(0)
			local n = sky.moves
			task.delay(0.55, function() if page.Parent and w.shown and sky.moves == n then sky.home(1.1) end end)
		end
	end
	function w.hideTree()
		w.mem.cam = { sky.x, sky.y, sky.k }
		if small and card then select(nil) end
	end
	all()
end

---------------------------------------------------------------- восхождение
local THEMES = {
	{ "Life", "Здоровье", "hpHi", "^life", "^vit" }, { "Armour", "Броня", "d8c49a", "^armour", "^dr$", "^x_arm" }, { "Block", "Блок", "e0c890", "^block", "thorns" }, { "Barrier", "Барьер", "barrier", "barrier", "x_bar" }, { "Evasion", "Уклонение", "8fd06a", "evasion", "dodge" },
	{ "Critical hits", "Криты", "ffcf4a", "crit" }, { "Speed", "Скорость", "8fe0a0", "^aspd", "^cspd", "speed", "mspd" }, { "Area", "Область", "ffb870", "aoe", "area" }, { "Damage over time", "Урон со временем", "9be05a", "dot", "poison", "bleed", "ail_dur" },
	{ "Fire", "Огонь", "fire", "fire", "ignite", "burn" }, { "Cold", "Холод", "cold", "cold", "chill", "freeze" }, { "Lightning", "Молния", "light", "^light", "shock", "x_light", "_light" }, { "Void", "Пустота", "void", "void" }, { "Elements", "Стихии", "8ae0d0", "elem" },
	{ "Minions", "Призыв", "a8e0a0", "minion" }, { "Auras", "Ауры", "ffe6a0", "aura" }, { "Healing", "Лечение", "8ff0a0", "heal", "regen", "leech", "^lok" }, { "Mana", "Мана", "manaHi", "^mana", "x_mana", "^mok" }, { "Traps and totems", "Ловушки и тотемы", "e0b878", "trap", "totem" },
	{ "Stun", "Оглушение", "e0d0a0", "stun_ch", "c_stun" }, { "Cooldowns", "Перезарядка", "a0c8ff", "cdr" }, { "Projectiles", "Снаряды", "c8e0a0", "proj", "pierce", "chain", "w_bow" }, { "Spells", "Чары", "a0b0ff", "spell" }, { "Attacks", "Атаки", "ff9a7a", "attack" },
}
--- Сильные стороны подкласса: темы, которые чаще всего встречаются в его ветвях.
local function strong(a)
	local score = {}
	local function add(mods, k: number)
		for _, m in mods do
			for i, t in THEMES do
				for j = 4, #t do
					if string.find(m[1], t[j]) then
						score[i] = (score[i] or 0) + k
						break
					end
				end
			end
		end
	end
	for _, br in a.branches do
		add(br.s, 1)
		add(br[1][3], 2)
		add(br[2][3], 2.5)
	end
	local list = {}
	for i, v in score do table.insert(list, { i, v }) end
	table.sort(list, function(p, q) return if p[2] ~= q[2] then p[2] > q[2] else p[1] < q[1] end)
	return list
end
--- Узел ветви: j = 1, 3 — малые, 2 — умение, 4 — вершина.
local function ascNode(a, b: number, j: number)
	local br = a.branches[b]
	if j % 2 == 1 then return { mods = br.s, st = br.s[1][1] } end
	local q = br[j // 2]
	return { name = L(q[1], q[2]), mods = q[3], desc = q[5] and L(q[5], q[6]), st = (q[3][1] or br.s[1])[1], top = j == 4 }
end
local function ascLines(parent, d, size: number, color, order: number)
	for i, m in d.mods do Ui.text(parent, bright(m[1], m[2]), { size = size, color = color, rich = true, wrap = true, o = order + i }) end
	if d.desc then Ui.text(parent, d.desc, { size = size, color = if color == "9a98a4" then color else "e6d8f6", wrap = true, o = order + 9 }) end
end
local function toMira()
	local x, z = Quests.npcPos("mira")
	if Ctl.Guide and Ctl.Guide.pin then Ctl.Guide.pin(x, z, Loc.t(Data.npcs.mira.name)) end
	Ctl.Win.open("map", { x = x, z = z })
end

local function ascPage(w, page)
	local small, W, H = w.compact, w.size.X, w.size.Y
	local fix = Ui.frame(page, { name = "Hero", s = U(1, 0, 1, 0), vis = false, z = 3 }) -- кукла: не пересобираем при каждом щелчке
	local dyn = Ui.frame(page, { name = "Dyn", s = U(1, 0, 1, 0), z = 2 })
	local plan, changing, busy = { 0, 0, 0 }, false, false
	local draw
	local function have(b: number): number
		local n = 0
		for j = 1, 4 do if State.char.ascNodes[`{b}_{j}`] then n = j end end
		return n
	end
	local function planned(): number return plan[1] + plan[2] + plan[3] end

	--- Четыре Испытания: пройдено, открыто, ждёт уровня.
	local function trials(parent, n: number, o)
		o.list, o.gap = "x", o.gap or (if small then 8 else 14)
		local f = Ui.frame(parent, o)
		local char = State.char
		for i, lvl in Runs.TRIALS do
			local done, can = i <= char.ascDone, i == char.ascDone + 1 and char.lvl >= lvl
			local c = Ui.frame(f, { s = U(0, n + 8, 0, n + 17), o = i })
			local m = Ui.frame(c, { s = U(0, n, 0, n), a = "t" })
			if done or can then Sky.sprite(m, "glow", if done then "ffb84a" else PLAN, { s = U(1.7, 0, 1.7, 0), tr = 0.4 }) end
			Sky.sprite(m, if done then "big1" else "big", if done then "ffdf9a" elseif can then PLAN else "6a789f", { s = U(1, 0, 1, 0), z = 2 })
			Ui.text(m, ROMAN[i], { size = if n > 40 then 15 else 13, font = "title", color = if done then "fff0c8" elseif can then "e0faff" else "faint", s = U(1, 0, 1, 0), x = "c", z = 3 })
			Ui.text(c, if done and n > 36 then L("done", "пройдено") else lvl .. L(" lvl", " ур."), { size = 12, color = if done then "goldDim" elseif can then PLAN else "faint", a = "b", x = "c" })
			c.Active = true
			Tip.text(c, { L("Trial of the Hearth ", "Испытание Очага ") .. ROMAN[i], (if done then L("Passed: +2 ascendancy points.", "Пройдено: +2 очка восхождения.") elseif can then L("Open for you. Gives 2 ascendancy points.", "Открыто для тебя. Даёт 2 очка восхождения.") else L(`Opens at level {lvl}. Gives 2 ascendancy points.`, `Откроется на {lvl} уровне. Даёт 2 очка восхождения.`)) .. L(" Mira in Lasthearth lets you in.", " Пускает Мира в Последнем Очаге.") })
		end
		return f
	end
	local function choose(a)
		local char = State.char
		local cost = if char.asc then Costs.asc(char.lvl) else 0
		Comp.confirm(Loc.t(a.name), if char.asc then L("Your ascendancy points will return, and you will spend them anew.", "Очки восхождения вернутся, и ты распределишь их заново.") else L("Take this path? Changing it later costs gold: ", "Встать на этот путь? Сменить его потом можно за золото: ") .. Format.int(Costs.asc(char.lvl)) .. ".",
			{ yes = L("Take the path", "Выбрать путь"), build = if cost > 0 then function(b) Comp.cost(b, { gold = cost }, { o = 2 }) end else nil }, function()
				task.spawn(function()
					if Ctl.ask("Asc.choose", a.id) then
						changing = false
						plan = { 0, 0, 0 }
						Ctl.Toast.big(Loc.t(a.name), L("Ascendancy", "Восхождение"), { color = a.color, icon = "asc_" .. a.id, sound = "keynode" })
						if page.Parent then draw() end
					end
				end)
			end)
	end
	local function medal(parent, a, n: number, o)
		local m = Ui.frame(parent, { s = U(0, n, 0, n), p = o.p, a = o.a, o = o.o, z = o.z })
		Sky.sprite(m, "glow", a.color, { s = U(2.1, 0, 2.1, 0), tr = 0.25 })
		Sky.sprite(m, "start", Theme.shade(Theme.color(a.color), 0.3), { s = U(1, 0, 1, 0), z = 2 })
		Comp.icon(m, "asc_" .. a.id, { size = math.floor(n * 0.46), color = Theme.shade(Theme.color(a.color), 0.55), a = "c", z = 3 })
		return m
	end

	------------------------------------------------ три пути на выбор
	local function branchBox(parent, a, b: number, order: number)
		local f = Comp.well(parent, { s = U(1, 0, 0, 0), auto = "y", list = "y", gap = 5, pad = { 10, 8 }, o = order })
		local s = ascNode(a, b, 1)
		local r = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 7, o = 1 })
		Comp.icon(r, "stat_" .. s.st, { size = 15, color = Sky.statColor(s.st), o = 1 })
		Ui.text(r, L("Two steps: ", "Две ступени: ") .. bright(s.mods[1][1], s.mods[1][2]) .. (if s.mods[2] then ", " .. bright(s.mods[2][1], s.mods[2][2]) else ""), { size = 12, color = "dim", rich = true, wrap = true, s = U(0, 10, 0, 0), auto = "y", grow = 1, o = 2 })
		local cols = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = if small then "y" else "x", gap = if small then 6 else 10, ay = "t", o = 2 })
		for i = 1, 2 do
			local d = ascNode(a, b, i * 2)
			local c = Ui.frame(cols, { s = if small then U(1, 0, 0, 0) else U(0.5, -5, 0, 0), auto = "y", list = "y", gap = 2, o = i })
			local h = Ui.frame(c, { s = U(1, 0, 0, 20), list = "x", gap = 6, o = 0 })
			Comp.icon(h, if d.top then "keystone" else "stat_" .. d.st, { size = 17, color = if d.top then a.color else Sky.statColor(d.st), o = 1 })
			Ui.text(h, d.name, { size = 13, font = "bold", color = if d.top then Theme.shade(Theme.color(a.color), 0.35) else "goldHi", o = 2 })
			ascLines(c, d, if small then 12 else 13, "c8c6cc", 1)
		end
	end
	local function drawPick()
		local char = State.char
		local open = char.ascDone >= 1
		local HH = if small then 58 else 92
		local head = Comp.card(dyn, { s = U(1, 0, 0, HH), list = "x", gap = 14, pad = { if small then 10 else 20, 0 } })
		local col = Ui.frame(head, { s = U(0, 10, 1, 0), grow = 1, list = "y", gap = if small then 1 else 5, ay = "c", o = 1 })
		Ui.text(col, if changing then L("Change the path", "Сменить путь") elseif open then L("Choose your ascendancy", "Выбери путь восхождения") else L("Three paths lie ahead", "Впереди три пути"), { size = if small then 15 else 21, font = "title", color = "goldHi", o = 1 })
		Ui.text(col, if changing then L("Points come back; the price is gold.", "Очки вернутся, а платой будет золото.") elseif open then L("You can take two branches out of three to the top.", "До вершины хватит очков на две ветви из трёх.") else L("The first Trial of the Hearth opens the choice at level 30. Mira in Lasthearth lets you in.", "Выбор откроет первое Испытание Очага на 30 уровне. Пускает к нему Мира в Последнем Очаге."), { size = if small then 12 else 14, color = "dim", wrap = true, o = 2 })
		trials(head, if small then 32 else 48, { s = U(0, 0, 0, if small then 50 else 66), auto = "x", o = 2, gap = if small then 2 else 12 })
		if changing then Comp.button(head, L("Back", "Назад"), { icon = "chev_left", o = 3, h = if small then 32 else 38 }, function()
			changing = false
			draw()
		end)
		elseif not open then Comp.button(head, if small then nil else L("Where is Mira", "Где Мира"), { icon = "map", s = if small then U(0, 36, 0, 34) else nil, o = 3, h = 38 }, toMira) end
		local gap = if small then 8 else 12
		local cw, ch = (W - gap * 2) / 3, H - HH - gap
		for i, a in Data.ascByClass[char.class] do
			local col0 = Theme.color(a.color)
			local c = Comp.card(dyn, { name = "Asc_" .. a.id, s = U(0, cw, 0, ch), p = U(0, (i - 1) * (cw + gap), 0, HH + gap), clip = true, colors = { Theme.shade(col0, -0.72), "10131c" }, stroke = { col0, 1, 0.55 } })
			Sky.sprite(c, "cloud", a.color, { s = U(0, cw * 1.5, 0, cw * 1.5), p = U(0.5, 0, 0, if small then 30 else 80), a = V2(0.5, 0.5), tr = 0.35, rot = i * 70, z = 1 })
			local y
			if small then
				medal(c, a, 50, { p = U(0, 9, 0, 7), z = 3 })
				Ui.text(c, Loc.t(a.name), { size = 17, font = "title", color = Theme.shade(col0, 0.45), p = U(0, 68, 0, 9), s = U(1, -74, 0, 21), trunc = true, z = 3 })
				Ui.text(c, Loc.t(a.desc), { size = 12, font = "lore", color = "d0ccd8", p = U(0, 68, 0, 30), s = U(1, -74, 0, 30), wrap = true, z = 3 })
				y = 64
			else
				medal(c, a, 106, { p = U(0.5, 0, 0, 12), a = V2(0.5, 0), z = 3 })
				Ui.text(c, Loc.t(a.name), { size = 26, font = "title", color = Theme.shade(col0, 0.45), p = U(0, 0, 0, 120), s = U(1, 0, 0, 32), x = "c", z = 3 })
				Ui.text(c, Loc.t(a.desc), { size = 15, font = "lore", color = "d0ccd8", p = U(0, 14, 0, 152), s = U(1, -28, 0, 20), x = "c", z = 3 })
				y = 180
			end
			local tags = Ui.frame(c, { s = U(1, -16, 0, 20), p = U(0, 8, 0, y), list = "x", gap = 5, ax = if small then "l" else "c", clip = true, z = 3 })
			for k, q in strong(a) do
				if k > (if small then 3 else 4) then break end
				local t = THEMES[q[1]]
				Comp.tag(tags, L(t[1], t[2]), t[3], { o = k })
			end
			local bh = if small then 34 else 42
			local box = Comp.scroll(c, { s = U(1, -10, 1, -y - bh - 36), p = U(0, 7, 0, y + 26), gap = 6, pad = 1, z = 3 })
			for b = 1, 3 do branchBox(box, a, b, b) end
			local mine = char.asc == a.id
			local b = Comp.button(c, if mine then L("Your path", "Твой путь") elseif not open then L("After the first Trial", "После первого Испытания") else L("Choose", "Выбрать"), { name = "Pick", s = U(1, -20, 0, bh), a = V2(0.5, 1), p = U(0.5, 0, 1, -8), kind = if open and not mine then "gold" else "slate", icon = if open then "asc" else "lock", z = 4, off = mine or not open }, function() choose(a) end)
			if not open then Tip.text(b, L("Pass the first Trial of the Hearth: level 30, Mira in Lasthearth.", "Пройди первое Испытание Очага: 30 уровень, Мира в Последнем Очаге.")) end
		end
	end

	------------------------------------------------ выбранный путь: три ветви снизу вверх
	local PW = if small then 206 else 330
	local dolled = nil
	local function press(b: number, j: number)
		if busy then return end
		local h = have(b)
		if j <= h then
			Ctl.Toast.show(L("Taken nodes come back only with a full reset", "Взятые узлы возвращает только полный сброс"), { icon = "info" })
			return
		end
		plan[b] = if h + plan[b] >= j then j - 1 - h else j - h
		sound("click")
		draw()
	end
	local function applyAsc()
		busy = true
		draw()
		for b = 1, 3 do
			local h = have(b)
			for j = h + 1, h + plan[b] do
				local ok, err = Ctl.quiet("Asc.alloc", `{b}_{j}`)
				if not ok then
					Ctl.Toast.err(err)
					break
				end
				sound(if j == 4 then "keynode" else "node")
				task.wait(0.22)
			end
		end
		plan, busy = { 0, 0, 0 }, false
		if page.Parent then draw() end
	end
	local function drawPath()
		local char = State.char
		local a = Data.ascendancies[char.asc]
		local col0 = Theme.color(a.color)
		local soft = Theme.shade(col0, 0.4)
		for b = 1, 3 do plan[b] = math.clamp(plan[b], 0, 4 - have(b)) end
		local need, pts = planned(), char.ascPts
		-- слева: герой, очки, кнопки
		local side = Comp.card(dyn, { s = U(0, PW, 1, 0), clip = true, colors = { Theme.shade(col0, -0.72), "10131c" }, stroke = { col0, 1, 0.55 } })
		local y
		if small then
			medal(side, a, 60, { p = U(0, 10, 0, 8), z = 3 })
			Ui.text(side, Loc.t(a.name), { size = 16, font = "title", color = soft, p = U(0, 78, 0, 14), s = U(1, -82, 0, 42), wrap = true, y = "c", z = 3 })
			y = 78
		else
			local dh = H - 372
			Sky.sprite(side, "cloud", a.color, { s = U(0, PW * 1.7, 0, PW * 1.7), p = U(0.5, 0, 0, dh / 2), a = V2(0.5, 0.5), tr = 0.2 })
			Sky.sprite(side, "start", a.color, { s = U(0, dh * 0.86, 0, dh * 0.86), p = U(0.5, 0, 0, dh / 2 + 4), a = V2(0.5, 0.5), tr = 0.55, z = 2 })
			if dolled ~= a.id then
				dolled = a.id
				Ui.clear(fix)
				Doll.new(Ui.frame(fix, { s = U(0, PW, 0, dh) }), { s = U(1, 0, 1, 0), far = math.max(13.6, 5 * dh / PW / 0.48), high = 2.9 })
			end
			y = dh + 4
			Ui.text(side, Loc.t(a.name), { size = 25, font = "title", color = soft, p = U(0, 0, 0, y), s = U(1, 0, 0, 30), x = "c", z = 4 })
			Ui.text(side, Loc.t(a.desc), { size = 14, font = "lore", color = "d0ccd8", p = U(0, 12, 0, y + 31), s = U(1, -24, 0, 34), x = "c", y = "t", wrap = true, z = 4 })
			y += 72
		end
		local col = Ui.frame(side, { s = U(1, if small then -16 else -28, 1, -y - (if small then 8 else 14)), p = U(0, if small then 8 else 14, 0, y), list = "y", gap = if small then 7 else 9, ax = "c", z = 4 })
		Ui.text(col, L("Free points: ", "Свободно очков: ") .. Theme.rich(tostring(pts - need), if pts - need < 0 then "bad" elseif pts > 0 then "goldHi" else "dim", true), { size = if small then 14 else 17, font = "bold", rich = true, o = 1 })
		trials(col, if small then 32 else 40, { s = U(0, 0, 0, if small then 49 else 57), auto = "x", o = 2, gap = if small then 5 else 14 })
		local bh = if small then 34 else 40
		if need > 0 or busy then
			local r = Ui.frame(col, { s = U(1, 0, 0, bh), list = "x", gap = 7, o = 3 })
			Comp.button(r, if pts >= need then L("Take ", "Вложить ") .. need else L("Short of ", "Не хватает ") .. need - pts, { name = "AscApply", s = U(1, -bh - 7, 1, 0), kind = "gold", icon = "check", o = 1, off = busy or pts < need }, function() task.spawn(applyAsc) end)
			Comp.iconButton(r, "cross", { n = bh, o = 2, off = busy, tip = L("Cancel", "Отмена") }, function()
				plan = { 0, 0, 0 }
				draw()
			end)
		else
			local used = next(char.ascNodes) ~= nil
			local cost = Costs.asc(char.lvl)
			local r = Ui.frame(col, { s = U(1, 0, 0, if small then bh * 2 + 6 else bh), list = if small then "y" else "x", gap = 6, o = 3 })
			local st = if small then U(1, 0, 0, bh) else U(0.5, -3, 1, 0)
			local b1 = Comp.button(r, L("Reset", "Сбросить"), { s = st, icon = "undo", o = 1, size = 13, off = not used }, function()
				Comp.confirm(L("Reset the ascendancy?", "Сбросить восхождение?"), L("All its points come back.", "Все его очки вернутся."), { yes = L("Reset", "Сбросить"), build = function(b) Comp.cost(b, { gold = cost }, { o = 2 }) end }, function() task.spawn(Ctl.ask, "Asc.reset") end)
			end)
			Tip.text(b1, if used then L("Return all ascendancy points for ", "Вернуть все очки восхождения за ") .. Format.int(cost) .. L(" gold", " золота") else L("Nothing to reset", "Сбрасывать пока нечего"))
			Comp.button(r, L("Other path", "Другой путь"), { s = st, icon = "refresh", o = 2, size = 13 }, function()
				changing = true
				draw()
			end)
		end
		if not small then Ui.text(col, L("Four Trials give eight points: enough to raise two branches of three to the top.", "Четыре Испытания дают восемь очков — хватит поднять до вершины две ветви из трёх."), { size = 13, color = "faint", wrap = true, x = "c", o = 9 }) end
		-- справа: ветви
		local AW = W - PW - 10
		local area = Ui.frame(dyn, { s = U(0, AW, 1, 0), p = U(0, PW + 10, 0, 0), bg = "ffffff", clip = true, corner = 6, stroke = { "line", 1 } })
		Ui.grad(area, { Theme.shade(col0, -0.86), "080a12", "05060b" }, 90)
		Sky.sprite(area, "cloud", a.color, { s = U(0, AW * 1.1, 0, AW * 1.1), p = U(0.62, 0, 0.1, 0), a = V2(0.5, 0.5), tr = 0.55, rot = 30 })
		Sky.sprite(area, "cloud", a.color, { s = U(0, AW * 0.9, 0, AW * 0.9), p = U(0.1, 0, 0.75, 0), a = V2(0.5, 0.5), tr = 0.7, rot = 200 })
		local cw, rh = AW / 3, (H - (if small then 8 else 24)) / 4
		local SZ = if small then { 36, 48, 36, 62 } else { 54, 78, 54, 112 }
		local nx, tx = if small then 38 else 72, if small then 74 else 138
		for b = 1, 3 do
			local h, want = have(b), have(b) + plan[b]
			local c = Ui.frame(area, { s = U(0, cw, 1, 0), p = U(0, (b - 1) * cw, 0, 0), z = 2 })
			if b > 1 then Ui.frame(c, { s = U(0, 1, 1, -40), a = "l", bg = "gold", tr = 0.88 }) end
			-- столб света растёт вместе с ветвью
			Sky.sprite(c, "glow", col0, { s = U(0, SZ[4] * 2.6, 0, rh * (want + 0.7) * 2.3), a = V2(0.5, 0.5), p = U(0, nx, 1, 0), tr = if want > 0 then 0.35 else 0.75 })
			for j = 1, 4 do
				local d = ascNode(a, b, j)
				local cy = H - (if small then 4 else 12) - (j - 0.5) * rh
				local lit, add = j <= h, j > h and j <= want
				local near = j == want + 1
				if j < 4 then
					local on = j + 1 <= want
					Sky.sprite(c, if on then "beam" else "thread", if j + 1 <= h then "ffd88a" elseif on then PLAN else Theme.shade(col0, -0.45), { s = U(0, rh, 0, if on then 20 else 5), p = U(0, nx, 0, cy - rh / 2), a = V2(0.5, 0.5), rot = 90, z = 2 })
				end
				local f = Ui.press(c, { name = `Asc_{b}_{j}`, s = U(1, -8, 0, rh - 6), p = U(0, 4, 0, cy - rh / 2 + 3), z = 3, sound = false }, function() press(b, j) end)
				local bg = Ui.frame(f, { s = U(1, 0, 1, 0), corner = 8, z = 0 })
				Comp.lively(f, bg)
				local n = SZ[j]
				local m = Ui.frame(f, { s = U(0, n, 0, n), a = V2(0.5, 0.5), p = U(0, nx - 4, 0.5, 0), z = 2 })
				if lit or add or d.top then Sky.sprite(m, "glow", if lit then "ffb84a" elseif add then "3ac0ff" else a.color, { s = U(2, 0, 2, 0), tr = if lit or add then 0.2 else 0.6 }) end
				Sky.sprite(m, (if d.top then "key" elseif j == 2 then "big" else "small") .. (if lit or add then "1" else ""), if lit then "ffdf9a" elseif add then PLAN elseif near then Theme.shade(col0, 0.3) else Theme.color("6a789f"):Lerp(col0, 0.35), { s = U(1, 0, 1, 0), z = 2 })
				Comp.icon(m, "stat_" .. d.st, { size = math.floor(n * (if d.top then 0.36 else 0.5)), color = if lit or add or near then Theme.shade(Sky.statColor(d.st), 0.2) else Theme.shade(Sky.statColor(d.st), -0.4), a = "c", z = 3 })
				local t = Ui.frame(f, { s = U(1, -tx, 1, 0), p = U(0, tx - 4, 0, 0), list = "y", gap = if small then 1 else 3, ay = "c", z = 2 })
				local dim = not (lit or add or near)
				if d.name then Ui.text(t, d.name, { size = if small then 13 elseif d.top then 19 else 17, font = "head", color = if dim then "dim" elseif d.top then soft else "goldHi", wrap = true, o = 0 }) end
				ascLines(t, d, if small then 12 else 14, if dim then "9a98a4" else "c8d4f0", 1)
			end
		end
	end

	function draw()
		Ui.clear(dyn)
		Tip.hide()
		local path = State.char.asc ~= nil and not changing
		fix.Visible = path and not small
		if path then drawPath() else drawPick() end
	end
	local due = false
	local function later()
		if due or busy then return end
		due = true
		task.defer(function()
			due = false
			if page.Parent then draw() end
		end)
	end
	for _, p in { "char/asc", "char/ascNodes", "char/ascPts", "char/ascDone", "char/lvl" } do w:on(p, later) end
end

---------------------------------------------------------------- окно
local function build(w)
	w.who = who()
	local small = w.compact
	-- шапка: очки, возвраты
	local function pill(icon: string, color, order: number, tip, fn)
		local f = Ui.press(w.side, { s = U(0, 0, 0, if small then 26 else 32), auto = "x", o = order }, fn or function() end)
		Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0b0d14", tr = 0.25, corner = 16, stroke = { "line", 1 }, z = 0 })
		local r = Ui.frame(f, { s = U(0, 0, 1, 0), auto = "x", list = "x", gap = 6, pad = { if small then 9 else 13, 0 }, z = 2 })
		Comp.icon(r, icon, { size = if small then 15 else 18, color = color, o = 1 })
		Tip.text(f, tip)
		return Ui.text(r, "", { size = if small then 13 else 15, font = "bold", o = 2 }), f
	end
	local pts = pill("tree", "goldHi", 1, function() return { L("Tree points", "Очки древа"), L("One for every level, more for quests. Each takes one node.", "По одному за уровень и ещё — за задания. Одно очко — один узел.") } end)
	local back = pill("undo", "9adfd0", 2, function() return { L("Refund points", "Очки возврата"), L("Take a node back for free. More come from Orbs of Regret. Press for details.", "Возвращают узел бесплатно. Новые дают Сферы сожаления. Нажми, чтобы узнать больше.") } end, resetModal)
	w:on("char/passivePts", function()
		local n = State.char.passivePts
		pts.Text = if small then tostring(n) else L("Points: ", "Очки: ") .. n
		pts.TextColor3 = if n > 0 then Theme.goldHi else Theme.dim
	end)
	local function backs()
		local free = State.char.lvl <= Costs.FREE_RESPEC
		back.Text = if free then (if small then "∞" else L("Refunds: free", "Возврат бесплатный")) else (if small then "" else L("Refunds: ", "Возвраты: ")) .. State.char.refund
	end
	w:on("char/refund", backs)
	w:on("char/lvl", backs)

	local pages, made = {}, {}
	for _, id in { "tree", "asc" } do pages[id] = Ui.frame(w.body, { name = "Page_" .. id, s = U(1, 0, 1, 0), vis = false }) end
	w.tabset = w:tabs({ { "tree", L("Passive tree", "Древо умений"), "tree" }, { "asc", L("Ascendancy", "Восхождение"), "asc" } }, function(id)
		if w.cur == "tree" and w.hideTree then w.hideTree() end
		w.cur = id
		Tip.hide()
		for q, f in pages do f.Visible = q == id end
		if made[id] then return end
		made[id] = true
		if id == "asc" then return ascPage(w, pages.asc) end
		-- рисунки неба считаются в первые секунды игры; если окно открыли раньше — подождать
		local wait = Comp.empty(pages.tree, "tree", L("The stars are lighting up…", "Зажигаем звёзды…"), { s = U(1, 0, 1, 0) })
		Sky.whenReady(function()
			if not pages.tree.Parent then return end
			wait:Destroy()
			Ctl.guard("древо", treePage, w, pages.tree)
			if w.show then w.show(w.arg) end
		end)
	end)
	w:on("char/ascPts", function() w.tabset.badge("asc", if State.char.asc or State.char.ascDone > 0 then State.char.ascPts else 0) end)
	local gui = w.frame:FindFirstAncestorOfClass("PlayerGui")
	w.trove:add(RunService.RenderStepped:Connect(function(dt)
		if not (w.shown and w.cur == "tree" and w.sky) then return end
		-- под диалогом или другим окном узлы не ловят курсор
		local m = gui and gui:FindFirstChild("Modal")
		local root = m and m:FindFirstChild("Root")
		w.sky.off = Ctl.Win.top ~= w or root ~= nil and root:FindFirstChildWhichIsA("GuiObject") ~= nil
		w.sky.step(dt)
	end))
end

return {
	id = "tree", title = { en = "Tree", ru = "Древо" }, icon = "tree", full = true, keep = true,
	build = build,
	open = function(w, arg)
		if w.who ~= who() then
			w.mode = nil -- вошли другим героем: окно хранится между показами, поэтому собираем заново
			return task.defer(Ctl.Win.open, "tree", arg)
		end
		if arg and arg.tab then w.tabset.select(arg.tab, true) elseif arg and (arg.jewel or arg.node) then w.tabset.select("tree", true) end
		if w.show then w.show(arg) end
	end,
	close = function(w) if w.hideTree then w.hideTree() end end,
}
