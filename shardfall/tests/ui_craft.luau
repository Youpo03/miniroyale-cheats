-- Окно «Ремесло»: улучшение, все сферы, гнёзда, огранка, руны, облик — так, как это делает игрок.
local T = require("./lib")
T.start()
local M, Svc, Data, Items = T.M, T.Svc, T.Data, T.Items
local c = T.client("Путник", 9701, "warrior", { lvl = 60 })
local Ctl, h = c.Ctl, c.h
local State, Win = Ctl.State, Ctl.Win
c:admin("gold 9000000")
for _, m in Data.list.materials do c:admin("bag " .. m.id .. " 300") end
for _, g in Data.list.gems do c:admin("bag " .. g.id .. ":2 9") end
c:admin("bag rune:might:1 9")
c:admin("bag rune:haste:3 4")
local function go(npc)
	local x, z = T.Quests.npcPos(npc)
	T.srv(function() Svc.Hero.move(h, h.space, x, z + 7) end)
	T.run(1.6)
end
local function where(pred): (string?, any)
	for i = 1, 48 do
		local it = State.char.inv[tostring(i)]
		if it and pred(it) then return "inv/" .. i, it end
	end
	return nil, nil
end
local function byId(id) return where(function(it) return it.id == id end) end
local function make(line: string)
	local had = {}
	for _, it in State.char.inv do had[it.id] = true end
	c:admin(line)
	T.run(0.3)
	return where(function(it) return not had[it.id] end)
end
go("borin")
-- улучшение до +6
local ref, it = make("item sword 50 3")
T.ok(ref ~= nil, "вещь для опытов")
local w = c:open("craft", { ref = ref, npc = "borin" })
T.run(0.3)
T.ok(w and c:sees("Улучшить до +1", "craft"), "вкладка улучшения")
local n = 0
while (select(2, byId(it.id)).up or 0) < 6 and n < 40 do
	n += 1
	if not c:click("Улучшить до +", "craft") then T.run(0.4) end
	T.run(0.7)
end
T.ok((select(2, byId(it.id)).up or 0) >= 6, "вещь улучшена до +6", `{select(2, byId(it.id)).up} за {n}`)
-- каждая сфера
local NEED = { transmute = 1, regal = 2, exalt = 3, crown = 3, alter = 2, chaos = 3 }
for _, m in Data.list.materials do
	if not m.act or m.act == "regret" then continue end
	local r, q = make(`item axe 50 {NEED[m.act] or 3}`)
	if m.act == "exalt" or m.act == "crown" then
		-- место для нового свойства должно остаться
		T.srv(function()
			local i = string.match(r, "%d+")
			local x = h.char.inv[i]
			while #x.a > 2 do table.remove(x.a) end
			h.P:touch("char/inv/" .. i, x)
		end)
		T.run(0.3)
	end
	w = c:open("craft", { ref = r, orb = m.id })
	T.run(0.3)
	T.ok(c:sees("Применить", "craft"), "сфера показана", m.id)
	if m.act == "seal" then
		-- сургуч: сперва выбрать свойство
		T.ok(c:click("seal1", "craft"), "свойство под сургуч")
		T.run(0.3)
	end
	local have = State.have(m.id)
	local pressed = c:click("Применить", "craft")
	T.run(0.3)
	if m.act == "corrupt" then c:click("Отдать Бездне") end
	T.run(0.7)
	T.ok(pressed and State.have(m.id) < have, "сфера применяется", `{m.id} ({m.act}) нажата={pressed} было={have} стало={State.have(m.id)}`)
	c:run(function() local md = c.p.PlayerGui:FindFirstChild("Modal") if md then md:ClearAllChildren() end end)
	local at = byId(q.id)
	if at then
		c:run(function() Ctl.Net.call("Inv.sell", { at }) end)
		T.srv(function() h.P:set("char/inv/" .. string.match(at, "%d+"), nil) end)
		T.run(0.2)
	end
end
-- самоцветы
go("lira")
local r2, q2 = make("item chest 50 3")
w = c:open("craft", { ref = r2, tab = "gems", npc = "lira" })
T.run(0.3)
local guard = 0
while #(select(2, byId(q2.id)).s or {}) < 2 and guard < 6 do
	guard += 1
	c:click("Сверлить", "craft")
	T.run(0.8)
end
T.ok(#(select(2, byId(q2.id)).s or {}) >= 2, "гнёзда просверлены", #(select(2, byId(q2.id)).s or {}))
w = c:open("craft", { ref = (byId(q2.id)), gem = "ruby:2" })
T.run(0.3)
T.ok(c:click("Вставить", "craft"), "камень вставляется")
T.run(0.8)
T.ok(table.find(select(2, byId(q2.id)).s, "ruby:2") ~= nil, "рубин в гнезде")
T.ok(c:click("Вынуть", "craft"), "камень вынимается")
T.run(0.8)
T.ok(table.find(select(2, byId(q2.id)).s, "ruby:2") == nil, "гнездо снова пусто")
local g0 = State.have("ruby:3")
w = c:open("craft", { tab = "gems" })
T.run(0.2)
for _, t in { "Огранка", "Резонансы" } do T.ok(c:click(t, "craft"), "раздел открывается", t) T.run(0.3) end
c:click("Огранка", "craft")
T.run(0.3)
T.ok(c:click("Огранить", "craft"), "огранка")
T.run(0.8)
local cut = 0
for _, g in Data.list.gems do cut += State.have(g.id .. ":3") end
T.ok(cut > g0, "получен камень выше огранкой", cut)
-- руны
go("orsin")
w = c:open("craft", { rune = "rune:might:1" })
T.run(0.3)
T.ok(c:click("Объединить три в одну", "craft"), "руны объединяются")
T.run(0.8)
T.ok(State.have("rune:might:2") == 1 and State.have("rune:might:1") == 6, "три первых — одна вторая", `{State.have("rune:might:1")} {State.have("rune:might:2")}`)
local dust = State.have("rune_dust")
w = c:open("craft", { rune = "rune:haste:3" })
T.run(0.3)
T.ok(c:click("Растереть", "craft"), "руна в пыль: вопрос")
T.run(0.3)
c:click("Растереть")
T.run(0.8)
T.ok(State.have("rune_dust") > dust and State.have("rune:haste:3") == 3, "руна растёрта", State.have("rune:haste:3"))
-- облик
go("borin")
local a, ia = make("item sword 50 1")
local b, ib = make("item sword 20 1")
w = c:open("craft", { ref = a, tab = "look", npc = "borin" })
T.run(0.3)
local slot
for _, d in w.frame:GetDescendants() do
	if d.Name == "Slot" and not slot and d:GetAttribute("Ref") == b then slot = d end
end
if not slot then
	c:run(function() w.cx.from = ib.id w.cx.refresh() end)
else c:click(slot) end
T.run(0.3)
T.ok(c:click("Перенять облик", "craft"), "перенять облик")
T.run(0.8)
c:click("Перенять облик")
T.run(0.8)
local done = select(2, byId(ia.id))
T.ok(done and done.tm ~= nil and byId(ib.id) == nil, "облик перенят, образец исчез", done and done.tm)
T.ok(c:click("Вернуть свой", "craft"), "вернуть свой облик")
T.run(0.8)
T.ok(select(2, byId(ia.id)).tm == nil, "облик свой")
-- окно открывается для любой вещи на любой вкладке
for i = 1, 48 do
	if State.char.inv[tostring(i)] then
		for _, t in { "up", "orbs", "gems", "look" } do c:open("craft", { ref = "inv/" .. i, tab = t }) T.run(0.03) end
	end
end
T.finish("ремесло")
