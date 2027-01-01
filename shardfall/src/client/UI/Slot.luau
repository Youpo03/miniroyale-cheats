--!nonstrict
--[[ Ячейки предметов, объёмные значки, перетаскивание и меню предмета.
  Slot.icon(parent, что, {s,p,a,o,z})  — объёмный значок. что: предмет, "orb_spark", "ruby:3", "rune:might:2", "flask:life", "gold:500"
  Slot.new(parent, o) → { frame, item, ref, set(item), refresh(), mark(да), off(да) }
     o.ref "inv/3" | "equip/main" | "stash/1/5" — сама следит за профилем; или o.get = функция → предмет; или вызывайте set
     o.size (54) · o.empty значок пустой ячейки · o.hint подпись пустой · o.click(api) вместо меню · o.quick(api) вместо быстрого действия
     o.accept(item, ref, откуда) → true — принять перетащенный предмет самому · o.fixed нельзя тащить · o.plain без подсказки
  Slot.stack(parent, id, число, o) → ячейка материала/камня/руны; o.click(id), o.on выделена
  Slot.grid(parent, "inv", 1, 48, {size, cols}) → сетка ячеек по ссылкам
Быстрое действие — правая кнопка или двойное касание: надеть/снять либо то, что задал контекст окна.
  Slot.push{ id, quick = fn(ref, item) → true, actions = fn(ref, item) → { {текст, значок, fn, вид?}, … }, stack = fn(id) → { … } } / Slot.pop(id)
Меню: Slot.menu(ячейка), Slot.stackMenu(id, рамка), Slot.popup(рамка, описание, действия, добавка). Поиск: Slot.matches(предмет, текст). ]]
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data = Ctl.Shared, Ctl.Data
local Items = require(S.Game.Items)
local Costs = require(S.Game.Costs)
local Icon3d = require(S.Models.Icon3d)
local Gems = require(S.Models.Gems)
local Text = require(S.Game.Text)
local Format = require(S.Core.Format)
local Util = require(S.Core.Util)
local Loc = Ctl.Loc
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Slot = { dragging = nil }

---------------------------------------------------------------- объёмные значки
-- готовые модели храним и копируем: одинаковых камней и сфер в окнах много
local proto, order = {}, {}
local queue, head = {}, 1
local function keyOf(what: any): string
	if type(what) == "string" then return what end
	local g = ""
	for i = 1, 4 do g ..= (if what.s then what.s[i] else what.g and what.g[tostring(i)]) or "" g ..= "," end
	return `{what.b}|{what.r}|{what.u}|{what.st}|{what.tm}|{(what.up or 0) // 3}|{g}`
end
local function make(key: string, what: any)
	local p = proto[key]
	if p then return p end
	local model, view
	if type(what) == "table" then model, view = Icon3d.item(if what.s then Items.look(what) else what, false)
	else
		local kind, arg = string.match(what, "^(%a+):(.+)$")
		if kind == "flask" then model, view = Icon3d.flask(arg, Data.flasks[arg].color, 1) elseif kind == "gold" then model, view = Icon3d.gold(tonumber(arg)) else model, view = Icon3d.stack(what) end
	end
	local cf, fov = Icon3d.camera(model, view)
	p = { model = model, cf = cf, fov = fov }
	proto[key] = p
	table.insert(order, key)
	if #order > 260 then
		local old = table.remove(order, 1)
		proto[old].model:Destroy()
		proto[old] = nil
	end
	return p
end
local function draw(vp, key: string, what)
	if vp:GetAttribute("Key") ~= key or not vp.Parent then return end
	local ok = Ctl.guard("Slot.icon", function()
		local p = make(key, what)
		local cam = vp:FindFirstChildOfClass("Camera") or Instance.new("Camera")
		cam.FieldOfView, cam.CFrame = p.fov, p.cf
		cam.Parent = vp
		vp.CurrentCamera = cam
		vp.LightDirection = (p.cf * CFrame.Angles(math.rad(-28), math.rad(24), 0)).LookVector
		p.model:Clone().Parent = vp
	end)
	return ok
end
--- Сменить картинку готового значка (nil — очистить).
function Slot.setIcon(vp, what)
	local key = if what then keyOf(what) else ""
	if vp:GetAttribute("Key") == key then return end
	vp:SetAttribute("Key", key)
	local old = vp:FindFirstChildOfClass("Model")
	if old then old:Destroy() end
	if not what then return end
	if proto[key] then draw(vp, key, what) else table.insert(queue, { vp, key, what }) end
end
function Slot.icon(parent, what, o)
	o = if o then table.clone(o) else {}
	o.s = o.s or U(1, 0, 1, 0)
	local vp = Ui.new("ViewportFrame", parent, o, { Ambient = Color3.fromRGB(150, 150, 165), LightColor = Color3.fromRGB(255, 250, 238) })
	vp.Name = "Icon3"
	Slot.setIcon(vp, what)
	return vp
end

---------------------------------------------------------------- контекст окон
local ctx = {}
function Slot.push(c)
	Slot.pop(c.id)
	table.insert(ctx, c)
end
function Slot.pop(id: string)
	for i = #ctx, 1, -1 do if ctx[i].id == id then table.remove(ctx, i) end end
end

---------------------------------------------------------------- действия с предметом
local busy = {}
local function once(key: string, f)
	if busy[key] then return end
	busy[key] = true
	task.spawn(function()
		Ctl.guard("Slot", f)
		busy[key] = nil
	end)
end
local HEAR = { plate = "metal", scale = "metal", templar = "metal", leather = "leather", shadow = "leather", cloth = "cloth", cloak = "cloth", belt = "leather", bow = "wood", staff = "wood", wand = "wood", quiver = "leather", tome = "cloth", ring = "jewel", amulet = "jewel", relic = "jewel", jewel = "jewel" }
--- Каким звуком отзывается предмет: metal, leather, cloth, wood, jewel.
function Slot.sound(item): string return HEAR[Items.base(item).kind] or "metal" end
local function equipSound(item) if Ctl.Audio then Ctl.Audio.ui("equip_" .. Slot.sound(item)) end end
function Slot.equip(ref: string, to: string?)
	local item = Ctl.State.item(ref)
	if not item then return end
	once(ref, function()
		if Ctl.ask("Inv.equip", ref, to) then equipSound(item) end
	end)
end
function Slot.unequip(slot: string, to: string?)
	local item = Ctl.State.char.equip[slot]
	once("equip/" .. slot, function() if Ctl.ask("Inv.unequip", slot, to) and item then equipSound(item) end end)
end
local function pathOf(ref: string): string return if string.sub(ref, 1, 5) == "stash" then "acc/" .. ref else "char/" .. ref end
--- Переложить: рюкзак, сундук, снаряжение. Перестановки в рюкзаке и сундуке видны сразу, не дожидаясь ответа.
function Slot.move(from: string, to: string)
	if from == to then return end
	local State = Ctl.State
	local a, b = State.item(from), State.item(to)
	if not a then return end
	local fk, tk = string.match(from, "^%a+"), string.match(to, "^%a+")
	if tk == "equip" then return Slot.equip(from, string.sub(to, 7)) end
	if fk == "equip" then return Slot.unequip(string.sub(from, 7), to) end
	once(from, function()
		State.apply({ { pathOf(from), b }, { pathOf(to), a } })
		if Ctl.Audio then Ctl.Audio.ui("item_drop") end
		if not Ctl.ask("Inv.move", from, to) then State.apply({ { pathOf(from), a }, { pathOf(to), b } }) end
	end)
end
function Slot.lock(ref: string) once("lock" .. ref, function() Ctl.ask("Inv.lock", ref) end) end
--- Разобрать предметы на материалы (редкие — с подтверждением).
function Slot.salvage(refs: { string }, sure: boolean?)
	local top, n = 0, 0
	for _, r in refs do
		local it = Ctl.State.item(r)
		if it then
			n += 1
			top = math.max(top, it.r)
		end
	end
	if n == 0 then return end
	local function go()
		once("salvage", function()
			local ok, got = Ctl.ask("Inv.salvage", refs)
			if ok and Ctl.Audio then Ctl.Audio.ui("craft") end
			if ok and got and got.bag and Ctl.Toast then for id, k in got.bag do Ctl.Toast.loot(id, k) end end
		end)
	end
	if sure or top < 4 and n == 1 then return go() end
	Comp.confirm(L("Salvage?", "Разобрать?"), if n == 1 then Theme.rich(Theme.esc(Items.name(Ctl.State.item(refs[1]))), Data.Balance.RARITY[top].color, true) .. "\n" .. L("This cannot be undone. Gems are returned.", "Вернуть вещь нельзя. Камни сохранятся.")
		else L("Items to salvage: ", "Предметов в разбор: ") .. n .. "\n" .. L("Gems are returned.", "Камни сохранятся."), { yes = L("Salvage", "Разобрать"), kind = "red" }, go)
end
function Slot.quick(api)
	local item, ref = api.item, api.ref
	if not item then return end
	if api.o.quick then return api.o.quick(api) end
	for i = #ctx, 1, -1 do if ctx[i].quick and ctx[i].quick(ref, item) then return end end
	if not ref then return end
	if string.sub(ref, 1, 6) == "equip/" then Slot.unequip(string.sub(ref, 7)) elseif string.sub(ref, 1, 4) == "inv/" and Items.base(item).slot ~= "jewel" then Slot.equip(ref) end
end

---------------------------------------------------------------- меню предмета
local menu
function Slot.closeMenu()
	if menu then
		menu:Destroy()
		menu = nil
	end
end
--[[ Подсказка с кнопками рядом с элементом: слева описание (info(рамка)), справа действия { {текст, значок, fn, вид?}, … }.
extra(рамка) — что добавить под кнопками. ]]
function Slot.popup(frame, info, list, extra)
	Slot.closeMenu()
	if Ctl.Tip then Ctl.Tip.hide() end
	local layer = Ui.screen("ItemMenu", 55)
	menu = layer.Parent
	local shade = Ui.press(layer, { s = U(1, 0, 1, 200), p = U(0, 0, 0, -100), sound = false }, Slot.closeMenu)
	local wide = if #list > 0 or extra then 512 else 340
	local f = Comp.panel(shade, { s = U(0, wide, 0, 0), auto = "y", active = true, corner = 7 })
	local max = Ui.size.Y - 16
	local body = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 10, ay = "t", pad = 10, z = 4 })
	local box: any = Comp.scroll(body, { s = U(0, 318, 0, 200), gap = 5, o = 1, pad = 0 })
	info(box)
	local acts: any = Ui.frame(body, { s = U(0, 164, 0, 0), auto = "y", list = "y", gap = 6, o = 2 })
	for i, q in list do
		Comp.button(acts, q[1], { s = U(1, 0, 0, 36), icon = q[2], kind = q[4], o = i, x = "l", size = 13, off = q[3] == nil }, function()
			Slot.closeMenu()
			q[3]()
		end)
	end
	if extra then extra(acts) end
	-- высота по содержимому (по списку, а не по холсту: холст может зависеть от самой высоты), но не больше экрана; рядом с ячейкой
	local inner = box:FindFirstChildOfClass("UIListLayout")
	local function fit()
		if not f.Parent or not frame.Parent then return end
		local h = math.min(max - 24, math.max(inner.AbsoluteContentSize.Y, acts.AbsoluteSize.Y) / Ui.scale + 2)
		box.Size = U(0, 318, 0, h)
		local p = (frame.AbsolutePosition - layer.AbsolutePosition) / Ui.scale
		local w = frame.AbsoluteSize.X / Ui.scale
		local x = if p.X + w + wide + 8 < Ui.size.X then p.X + w + 8 elseif p.X > wide + 14 then p.X - wide - 8 else (Ui.size.X - wide) / 2
		f.Position = U(0, x, 0, 100 + math.clamp(p.Y - 40, 8, math.max(8, Ui.size.Y - h - 28)))
	end
	fit()
	inner:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	acts:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	Ui.pop(f, 0.96, 0.12)
	if Ctl.Audio then Ctl.Audio.ui("item_take") end
end
--- Меню предмета: описание, сравнение и действия (свои добавляет контекст окна).
function Slot.menu(api)
	local item, ref = api.item, api.ref
	if not item then return end
	local list = {}
	local function add(t: string, icon: string, fn, kind: string?) table.insert(list, { t, icon, fn, kind }) end
	for i = #ctx, 1, -1 do
		if ctx[i].actions then for _, q in ctx[i].actions(ref, item) or {} do table.insert(list, q) end end
	end
	local worn = ref ~= nil and string.sub(ref, 1, 6) == "equip/"
	if ref and Ctl.State.item(ref) == item then
		local place = string.match(ref, "^%a+")
		local jewel = Items.base(item).slot == "jewel"
		if place == "inv" then
			if jewel then add(L("Place in the tree", "Вставить в древо"), "tree", function() Ctl.Win.open("tree", { jewel = ref }) end, "gold")
			else add(L("Equip", "Надеть"), "equip", function() Slot.equip(ref) end, if #list == 0 then "gold" else nil) end
		elseif worn then add(L("Unequip", "Снять"), "bag", function() Slot.unequip(string.sub(ref, 7)) end) end
		if (place == "inv" or worn) and not jewel and not Ctl.Win.isOpen("craft") then add(L("Sockets, craft", "Гнёзда, ремесло"), "anvil", function() Ctl.Win.open("craft", { ref = ref }) end) end
		add(if item.lk then L("Unlock", "Снять замок") else L("Lock", "На замок"), if item.lk then "unlock" else "lock", function() Slot.lock(ref) end)
		if place == "inv" and not item.lk then add(L("Salvage", "Разобрать"), "salvage", function() Slot.salvage({ ref }) end, "red") end
	end
	Slot.popup(api.frame, function(box) Ctl.Tip.fill.item(box, item, { diff = not worn, detail = true, worn = worn }) end, list, if ref and string.sub(ref, 1, 4) == "inv/" and not item.lk then function(acts)
		-- что даст разбор
		Ui.text(acts, L("Salvage yields", "Разбор даст"), { size = 11, color = "faint", o = 90 })
		local r = Ui.frame(acts, { s = U(1, 0, 0, 0), auto = "y", list = "x", gap = 4, wrap = true, o = 91 })
		for i, q in Costs.scrap(item) do
			local c = Ui.frame(r, { s = U(0, 0, 0, 24), auto = "x", list = "x", gap = 2, o = i })
			Slot.icon(c, q[1], { s = U(0, 22, 0, 22), o = 1 })
			Ui.text(c, if q[4] < 1 then math.floor(q[4] * 100) .. "%" elseif q[2] == q[3] then "×" .. q[2] else q[2] .. "–" .. q[3], { size = 11, color = "dim", o = 2 })
		end
	end else nil)
end
--- Меню стопки: описание и что с ней можно сделать. Контекст окна добавляет свои действия через stack(id).
function Slot.stackMenu(id: string, frame)
	local list = {}
	local function add(t: string, icon: string, fn, kind: string?) table.insert(list, { t, icon, fn, kind }) end
	for i = #ctx, 1, -1 do
		if ctx[i].stack then for _, q in ctx[i].stack(id) or {} do table.insert(list, q) end end
	end
	local m = Data.materials[id]
	local first = if #list == 0 then "gold" else nil
	if m then
		if m.act == "regret" or m.use and not m.use.skillxp then
			local function go() task.spawn(function() if Ctl.ask("Inv.use", id) and Ctl.Audio then Ctl.Audio.ui("drink") end end) end
			add(L("Use", "Применить"), "check", if m.use and m.use.respec then function() Comp.confirm(Loc.t(m.name), L("All tree nodes and attributes will be returned as points.", "Все узлы древа и атрибуты вернутся очками."), { yes = L("Reset", "Сбросить") }, go) end else go, first)
		elseif m.use and m.use.skillxp then add(L("Choose a skill", "Выбрать умение"), "skills", function() Ctl.Win.open("skills", { book = id }) end, first)
		elseif m.act then add(L("Use on an item", "К предмету"), "anvil", function() Ctl.Win.open("craft", { orb = id }) end, first) end
	elseif Items.parseGem(id) then
		add(L("Set into an item", "Вставить в вещь"), "socket_gem", function() Ctl.Win.open("craft", { tab = "gems", gem = id }) end, first)
	elseif Items.parseRune(id) then
		add(L("Put into a skill", "Вложить в умение"), "skills", function() Ctl.Win.open("skills", { rune = id }) end, first)
	end
	Slot.popup(frame, function(box) Ctl.Tip.fill.stack(box, id) end, list)
end
--- Подходит ли предмет под строку поиска (имя, вид, свойства, редкость).
local words = setmetatable({}, { __mode = "k" })
function Slot.matches(item, text: string): boolean
	local q = words[item]
	if not q or q[1] ~= Loc.lang then
		local t = { Loc.t(Data.Balance.RARITY[item.r].name) }
		for _, e in Text.item(item, {}) do if e.t then table.insert(t, e.t) end end
		q = { Loc.lang, Util.lower(table.concat(t, " ")) }
		words[item] = q
	end
	for w in string.gmatch(Util.lower(text), "%S+") do if not string.find(q[2], w, 1, true) then return false end end
	return true
end

---------------------------------------------------------------- перенос мышью или пальцем
local live = setmetatable({}, { __mode = "k" })
local drag, ghost, ghostRoot
local function pointer(i): Vector2 return V2(i.Position.X, i.Position.Y) end
local function under(m: Vector2)
	local best, bz
	for api in live do
		local f = api.frame
		if f.Parent and Ui.over(f, m) then
			local ok, z = true, 0
			local q = f
			while q and not q:IsA("LayerCollector") do
				if not q.Visible or q.ClipsDescendants and not Ui.over(q, m) then ok = false break end
				q = q.Parent
			end
			if ok and q then
				z = q.DisplayOrder
				if not q.Enabled then ok = false end
			end
			if ok and (not bz or z >= bz) then best, bz = api, z end
		end
	end
	return best
end
local function endDrag(m: Vector2?)
	local d = drag
	drag, Slot.dragging = nil, nil
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if d and d.on then
		d.api.icon.Visible = true
		if m then
			local to = under(m)
			if to and to ~= d.api then
				if to.o.accept then
					if to.o.accept(d.api.item, d.api.ref, d.api) then return end
				end
				if to.ref and d.api.ref then Slot.move(d.api.ref, to.ref) end
			elseif not to and d.api.o.away then d.api.o.away(d.api) end
		end
	end
end
local function startDrag()
	drag.on = true
	Slot.dragging = drag.api
	Slot.closeMenu()
	if Ctl.Tip then Ctl.Tip.hide() end
	if not ghostRoot or not ghostRoot.Parent or not ghostRoot.Parent.Parent then ghostRoot = Ui.screen("Drag", 80) end
	ghost = Slot.icon(ghostRoot, drag.api.item, { s = U(0, 62, 0, 62), a = V2(0.5, 0.5), z = 5 })
	drag.api.icon.Visible = false
	if Ctl.Audio then Ctl.Audio.ui("item_take") end
end
UserInput.InputChanged:Connect(function(i)
	if not drag or i.UserInputType ~= Enum.UserInputType.MouseMovement and i ~= drag.input then return end
	local m = pointer(i)
	drag.m = m
	if not drag.on and drag.ready and (m - drag.from).Magnitude > 7 then startDrag() end
	-- палец уехал раньше удержания — это прокрутка
	if not drag.on and not drag.ready and (m - drag.from).Magnitude > 9 then drag = nil end
end)
UserInput.InputEnded:Connect(function(i)
	if not drag or i ~= drag.input and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	endDrag(pointer(i))
end)
--- Кадр: очередь значков (не больше 4 мс) и призрак под курсором.
function Slot.step()
	local t = os.clock()
	while queue[head] do
		local q = queue[head]
		queue[head] = nil
		head += 1
		draw(q[1], q[2], q[3])
		if os.clock() - t > 0.004 then break end
	end
	if not queue[head] then table.clear(queue) head = 1 end
	if ghost and drag then
		local m = drag.m or drag.from
		local p = (m - ghostRoot.AbsolutePosition) / Ui.scale
		ghost.Position = U(0, p.X, 0, p.Y)
	end
	if drag and not drag.ready and os.clock() - drag.t > 0.28 then
		drag.ready = true
		if not drag.on then startDrag() end
	end
end

---------------------------------------------------------------- ячейка
local function usable(item): boolean
	local char = Ctl.State.char
	if not char then return true end
	local req = Items.req(item)
	if char.lvl < (req.lvl or 0) then return false end
	local sh = Ctl.State.sheet()
	return sh.str >= (req.str or 0) and sh.dex >= (req.dex or 0) and sh.int >= (req.int or 0)
end
function Slot.new(parent, o)
	o = o or {}
	local n = o.size or Theme.slot
	local api: any = { o = o, ref = o.ref, item = nil }
	local f = Ui.press(parent, { name = "Slot", s = o.s or U(0, n, 0, n), p = o.p, a = o.a, o = o.o, z = o.z, sound = false })
	api.frame = f
	local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "0c0f17", corner = 5, z = 0 })
	local gr = Ui.grad(bg, { "ffffff", "ffffff" }, 90)
	local st = Ui.stroke(bg, "line", 1)
	local em = o.empty and Comp.icon(f, o.empty, { size = math.floor(n * 0.52), color = "3a4156", a = "c", z = 1 }) or nil
	local ic: any = Slot.icon(f, nil, { s = U(1, -4, 1, -4), a = "c", z = 2 })
	ic.Name = "Item"
	api.icon = ic
	local up = Ui.text(f, "", { size = 12, font = "black", color = "goldHi", edge = "000000", s = U(1, -5, 0, 14), a = V2(1, 1), p = U(1, -4, 1, -2), x = "r", z = 5 })
	local lk = Comp.icon(f, "lock", { size = 12, color = "gold", p = U(0, 3, 0, 3), z = 5 })
	lk.Visible = false
	local dots = Ui.frame(f, { s = U(1, -8, 0, 7), a = "bl", p = U(0, 4, 1, -4), list = "x", gap = 2, z = 5 })
	local veil = Ui.frame(f, { s = U(1, -2, 1, -2), a = "c", bg = "a01818", tr = 0.72, corner = 5, vis = false, z = 3 })
	local shown
	function api.set(item)
		api.item = item
		local key = if item then keyOf(item) .. `|{item.up}|{item.lk}|{item.c}` else ""
		if em then em.Visible = item == nil end
		if key ~= shown then
			shown = key
			Slot.setIcon(ic, item)
			if item then
				local col = Theme.color(Data.Balance.RARITY[item.r].color)
				gr.Color = ColorSequence.new(Theme.shade(col, -0.88), Theme.shade(col, -0.62))
				bg.BackgroundColor3 = Color3.new(1, 1, 1)
				st.Color, st.Transparency = if item.c then Theme.color("e0405a") else col, if item.r <= 1 then 0.55 else 0.15
			else
				bg.BackgroundColor3 = Color3.fromHex("0c0f17")
				gr.Color = ColorSequence.new(Color3.new(1, 1, 1))
				st.Color, st.Transparency = Theme.line, 0
			end
			up.Text = if item and (item.up or 0) > 0 then "+" .. item.up else ""
			lk.Visible = item ~= nil and item.lk == true
			Ui.clear(dots)
			if item and item.s then
				for i, g in item.s do
					Ui.frame(dots, { s = U(0, 6, 0, 6), corner = 3, bg = if g ~= "" then Gems.color((Gems.parse(g))) else "05060a", stroke = { if g ~= "" then "ffffff" else "goldDim", 1, 0.3 }, o = i })
				end
			end
		end
		veil.Visible = item ~= nil and not o.free and string.sub(api.ref or "", 1, 6) ~= "equip/" and not usable(item)
	end
	function api.refresh() api.set(if o.get then o.get() elseif api.ref then Ctl.State.item(api.ref) else api.item) end
	function api.mark(on: boolean)
		st.Color = if on then Theme.goldHi elseif api.item then Theme.color(Data.Balance.RARITY[api.item.r].color) else Theme.line
		st.Thickness = if on then 2.5 else 1
	end
	--- Затемнить ячейку (не подходит к текущему действию).
	function api.off(on: boolean)
		ic.ImageTransparency = if on then 0.7 else 0
		bg.BackgroundTransparency = if on then 0.5 else 0
	end
	local lastTap = 0
	f.MouseButton2Click:Connect(function() Slot.quick(api) end)
	f.Activated:Connect(function(input)
		if Slot.dragging then return end
		if o.click then
			if Ctl.Audio then Ctl.Audio.ui("click") end
			return o.click(api)
		end
		if not api.item then return end
		local now = os.clock()
		if now - lastTap < 0.3 then
			Slot.closeMenu()
			return Slot.quick(api)
		end
		lastTap = now
		Slot.menu(api)
	end)
	f.InputBegan:Connect(function(i)
		local mouse = i.UserInputType == Enum.UserInputType.MouseButton1
		if o.fixed or not api.item or not mouse and i.UserInputType ~= Enum.UserInputType.Touch then return end
		drag = { api = api, input = i, from = pointer(i), t = if mouse then 1e18 else os.clock(), ready = mouse }
	end)
	f.MouseEnter:Connect(function()
		if api.item or Slot.dragging then Ui.tween(bg, 0.08, { BackgroundTransparency = 0.25 }) end
	end)
	f.MouseLeave:Connect(function() Ui.tween(bg, 0.12, { BackgroundTransparency = 0 }) end)
	if not o.plain then Ctl.Tip.item(f, function() return api.item, api.ref end) end
	if o.hint then Ctl.Tip.text(f, function() return if api.item then nil else o.hint end) end
	live[api] = true
	local stop
	if api.ref and not o.get then stop = Ctl.State.on(if string.sub(api.ref, 1, 5) == "stash" then "acc/" .. api.ref else "char/" .. api.ref, api.refresh) end
	f.Destroying:Connect(function()
		live[api] = nil
		if stop then stop() end
	end)
	api.refresh()
	return api
end
function Slot.grid(parent, prefix: string, from: number, to: number, o)
	o = o or {}
	local n = o.size or Theme.slot
	local f = Ui.frame(parent, { s = o.s or U(1, 0, 0, 0), auto = if o.s then nil else "y", p = o.p, a = o.a, o = o.o, grid = { n, n, o.gap or 5, o.cols }, ax = o.ax })
	local list = {}
	for i = from, to do
		local q = table.clone(o.slot or {})
		q.ref, q.size, q.o = prefix .. "/" .. i, n, i
		q.s, q.p = U(0, n, 0, n), nil
		table.insert(list, Slot.new(f, q))
	end
	return f, list
end
--- Стопка: материал, самоцвет, руна.
function Slot.stack(parent, id: string, count: number?, o)
	o = o or {}
	local n = o.size or Theme.slot
	local _, color = Text.stack(id)
	local col = Theme.color(color)
	local f = Ui.press(parent, { name = "Stack", s = o.s or U(0, n, 0, n), p = o.p, a = o.a, o = o.o, z = o.z }, if o.click then function() o.click(id) end else nil)
	local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 1, 0), bg = "ffffff", corner = 5, z = 0 })
	Ui.grad(bg, { Theme.shade(col, -0.9), Theme.shade(col, -0.68) }, 90)
	Ui.stroke(bg, if o.on then "goldHi" else col, if o.on then 2.5 else 1, if o.on then 0 else 0.5)
	Slot.icon(f, id, { s = U(1, -8, 1, -8), a = "c", z = 2 })
	if count then Ui.text(f, Format.short(count), { name = "N", size = 12, font = "black", edge = "000000", s = U(1, -4, 0, 14), a = V2(1, 1), p = U(1, -4, 1, -2), x = "r", z = 5, color = if count > 0 then "text" else "bad" }) end
	if count == 0 or o.off then
		f.Icon3.ImageTransparency = 0.65
		bg.BackgroundTransparency = 0.4
	end
	if not o.plain then Ctl.Tip.stack(f, id) end
	return f
end
return Slot
