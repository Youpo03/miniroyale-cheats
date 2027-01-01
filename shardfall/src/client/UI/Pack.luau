--!nonstrict
--[[ Рюкзак как готовый блок для окон (герой, сундук, лавка, ремесло, обмен).
  local pack = Pack.new(parent, {
    w = окно,                       -- подписки живут вместе с ним
    s =, p =, a =, o =,             -- место; высота по содержимому, если s нет
    size = 50, cols = 8,            -- ячейки
    tabs = {"items","orbs","gems","runes"}, tab = "gems",   -- какие вкладки и с какой начать; одна — без ленты
    dim = function(item) → true — приглушить,               -- что не подходит к действию окна
    slot = { click =, quick =, accept = },                  -- поведение ячеек (см. Slot.new)
    stack = function(id, frame),                            -- щелчок по материалу/камню/руне (иначе — меню)
    want = function(id) → bool,                             -- какие стопки показывать
    search = true,                                          -- поле поиска
  })
Возвращает { frame, slots, redim(), tab(id) } ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Slot = require(script.Parent.Slot)
local Data, Loc = Ctl.Data, Ctl.Loc
local Items = require(Ctl.Shared.Game.Items)
local U = Ui.U
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Pack = {}
local KINDS = { orbs = { "orb", "mat", "use", "key" }, orb = { "orb" }, mats = { "mat" } }
local NAME = { orb = { "Craft orbs", "Сферы ремесла" }, mat = { "Materials", "Материалы" }, use = { "Consumables", "Припасы" }, key = { "Keys and seals", "Ключи и печати" } }
--- Стопки сумки по разделу: "gems" | "runes" | "orbs" (всё из материалов) | "orb" | "mats" → { {id, число}, … } по группам
function Pack.stacks(kind: string, want)
	local bag = Ctl.State.acc.bag
	local out = {}
	if kind == "gems" or kind == "runes" then
		local list = {}
		for id, n in bag do
			local a, b
			if kind == "gems" then a, b = Items.parseGem(id) else a, b = Items.parseRune(id) end
			if a and n > 0 and (not want or want(id)) then table.insert(list, { id = id, n = n, t = b, k = a.id, o = a.order or 0 }) end
		end
		table.sort(list, function(x, y)
			if x.t ~= y.t then return x.t > y.t end
			if x.o ~= y.o then return x.o < y.o end
			return x.k < y.k
		end)
		return { { "", list } }
	end
	for _, k in KINDS[kind] or KINDS.orbs do
		local list = {}
		for _, m in Data.list.materials do
			local n = bag[m.id] or 0
			if m.kind == k and n > 0 and (not want or want(m.id)) then table.insert(list, { id = m.id, n = n }) end
		end
		if #list > 0 then table.insert(out, { L(NAME[k][1], NAME[k][2]), list }) end
	end
	return out
end
local TAB = { items = { "bag", "Items", "Вещи" }, orbs = { "gems", "Materials", "Материалы" }, gems = { "gem", "Gems", "Самоцветы" }, runes = { "runes", "Runes", "Руны" } }
function Pack.new(parent, o)
	o = o or {}
	local n, cols = o.size or 50, o.cols or 8
	local gap = 5
	local gridW, gridH = cols * n + (cols - 1) * gap, math.ceil(Data.Balance.INV_SIZE / cols) * (n + gap) - gap
	local f = Ui.frame(parent, { s = o.s or U(0, gridW, 0, 0), auto = if o.s then nil else "y", p = o.p, a = o.a, o = o.o, z = o.z, list = "y", gap = if Ui.compact then 6 else 9 })
	local api: any = { frame = f, slots = {}, w = gridW, h = gridH }
	local tabs = o.tabs or { "items", "orbs", "gems", "runes" }
	local area, cur
	local text = ""
	local function redim()
		for _, s in api.slots do
			local it = s.item
			s.off(it ~= nil and (o.dim ~= nil and o.dim(it) or text ~= "" and not Slot.matches(it, text)))
		end
	end
	api.redim = redim
	local function draw()
		if not area then return end
		Ui.clear(area)
		api.slots = {}
		if cur == "items" then
			_, api.slots = Slot.grid(area, "inv", 1, Data.Balance.INV_SIZE, { size = n, cols = cols, gap = gap, slot = o.slot, s = U(0, gridW, 0, gridH) })
			redim()
			return
		end
		local groups = Pack.stacks(cur, o.want)
		local sc = Comp.scroll(area, { gap = 8, pad = { 2, 2, 0, 2 } }) -- поля, чтобы прокрутка не срезала обводку крайних ячеек
		local any = false
		for i, g in groups do
			if #g[2] == 0 then continue end
			any = true
			if g[1] ~= "" then Comp.head(sc, g[1], { x = "l", size = 13, o = i * 2 }) end
			local gr = Ui.frame(sc, { s = U(1, 0, 0, 0), auto = "y", grid = { n - 2, n - 2, gap }, o = i * 2 + 1 })
			for j, q in g[2] do
				local fr
				fr = Slot.stack(gr, q.id, q.n, { size = n - 2, o = j, s = U(0, n - 2, 0, n - 2), click = function(id) if o.stack then o.stack(id, fr) else Slot.stackMenu(id, fr) end end })
			end
		end
		if not any then Comp.empty(sc, TAB[cur][1], if cur == "gems" then L("No gems yet. They drop from enemies and chests", "Самоцветов пока нет. Они падают с врагов и из сундуков") elseif cur == "runes" then L("No runes yet. Elites and bosses carry them", "Рун пока нет. Их носят элитные враги и боссы") else L("Nothing here yet", "Здесь пока пусто")) end
	end
	if #tabs > 1 then
		local list = {}
		for _, t in tabs do table.insert(list, { t, if gridW < 400 and #tabs > 3 then "" else L(TAB[t][2], TAB[t][3]), if gridW < 400 and #tabs > 3 then TAB[t][1] elseif Ui.compact or gridW < 430 then nil else TAB[t][1] }) end
		local tb = Comp.tabs(f, list, { s = U(1, 0, 0, if Ui.compact then 30 else 32), o = 1, size = 13, gap = 2 }, function(id)
			cur = id
			if o.w then o.w.mem.pack = id end
			draw()
		end)
		area = Ui.frame(f, { s = U(0, gridW, 0, gridH), o = 2 })
		local want = o.tab or o.w and o.w.mem.pack
		tb.select(if want and table.find(tabs, want) then want else tabs[1], true)
		api.tab = tb.select
	else
		cur = tabs[1]
		area = Ui.frame(f, { s = U(0, gridW, 0, gridH), o = 2 })
		draw()
	end
	if o.search then
		Comp.input(f, { hint = L("Search: name, property, type", "Поиск: имя, свойство, вид"), icon = "search", s = U(1, 0, 0, 30), o = 3, live = true, max = 30, size = 13 }, function(t)
			text = t
			redim()
		end)
	end
	if o.w then
		o.w:on("acc/bag", function() if cur ~= "items" then draw() end end)
		o.w:on("char/inv", function() if cur == "items" then task.defer(redim) end end)
	end
	return api
end
return Pack
