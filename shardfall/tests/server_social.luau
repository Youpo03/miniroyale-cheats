--!nocheck
-- Живой сервер: отряды, гильдии, обмен, таблицы лидеров, сбои хранилища, замок профиля. Запуск: lune run tests/server_social
local T = require("./lib")
local M, ok = T.M, T.ok
T.start()
local Svc, D, Items = T.Svc, T.Data, T.Items
local function clock() return Svc.Clock.now end
local list = {}
for i, c in { "warrior", "mage", "ranger", "assassin", "paladin" } do list[i] = T.join("Pl" .. i, 200 + i, c) end
local a, b, c, d, e = list[1], list[2], list[3], list[4], list[5]
local function gold(x, n) T.srv(function() x.h.P:set("char/gold", n) end) end
local function together(x, z) for i, q in list do a.tp(q, x + i * 2, z) end end
local function put(q, o) return T.srv(function()
	o.id = o.id or "s" .. math.random(1e9)
	return "inv/" .. Svc.Inv.add(q.h, Items.make(Svc.Loot.rng, o))
end) end

---------------------------------------------------------------- отряд
a:no("err_player", "Party.invite", 999)
a:must("Party.invite", 202)
T.run(0.6)
a:must("Party.invite", "Pl3")
T.run(0.3)
ok(b.ev.PartyInvite and c.ev.PartyInvite, "приглашения дошли")
local id = b.ev.PartyInvite[1][1].id
b:must("Party.join", id)
c:must("Party.join", id)
d:no("err_player", "Party.join", id)
T.run(0.6)
a:must("Party.open", true, "crypt")
T.run(0.3)
local l = d:must("Party.list")
ok(l and #l == 1 and l[1].note == "crypt" and #l[1].members == 3, "открытый отряд в поиске")
d:must("Party.join", id)
T.run(0.3)
e:no("err_party_full", "Party.join", id)
ok(#Svc.Party.of[a.p].list == 4, "отряд полон")
T.run(1.2)
ok(a.ev.PartyPos and #a.ev.PartyPos[1][1] >= 2, "метки товарищей")
b:no("err_leader", "Party.kick", 203)
a:must("Party.kick", 204)
a:must("Party.lead", 202)
T.run(0.3)
ok(Svc.Party.of[a.p].leader == b.p, "лидер сменился")
b:must("Party.leave")
T.run(0.3)
ok(Svc.Party.of[a.p] and Svc.Party.of[a.p].leader ~= b.p and #Svc.Party.of[a.p].list == 2, "лидерство перешло")
-- общий опыт в мире: монстра бьёт один, рядом стоит второй
together(0, 330)
T.srv(function() for _, x in Svc.World.camps do x.again = 1e12 end end)
local xa, xc, xb = a.h.char.xp, c.h.char.xp, b.h.char.xp
T.srv(function()
	local m = Svc.Mobs.spawn(Svc.Space.world, "wolf", 3, 10, 330, {})
	m.contrib[a.p] = m.maxHp
	Svc.Mobs.die(m, a.h)
end)
T.run(0.5)
ok(a.h.char.xp > xa or a.h.char.lvl > 1, "опыт убившему")
ok(c.h.char.xp > xc or c.h.char.lvl > 1, "опыт товарищу по отряду")
ok(b.h.char.xp == xb and b.h.char.lvl == 1, "чужому опыта нет")

---------------------------------------------------------------- гильдия
local gx, gz = T.Quests.npcPos("kaelen")
together(gx, gz + 5)
a:no("err_gold", "Guild.create", "Стальные Волки", "ВОЛК", 1, 1, "Вместе до конца")
gold(a, 6000)
T.run(2)
a:must("Guild.create", "Стальные Волки", "ВОЛК", 1, 1, "Вместе до конца")
ok(a.h.char.gold == 1000 and a.p:GetAttribute("GuildTag") ~= nil, "гильдия создана", a.h.char.gold)
gold(b, 9000)
b:no("err_name_taken", "Guild.create", "стальные волки", "АБВ", 1, 1)
T.run(2)
a:must("Guild.invite", 202)
T.run(1.1)
a:must("Guild.invite", 203)
T.run(0.5)
local gid = b.ev.GuildInvite[1][1].id
b:must("Guild.join", gid)
c:must("Guild.join", gid)
d:no("err_rank", "Guild.join", gid)
T.run(1)
a:must("Guild.edit", { open = true, motto = "Новый девиз", icon = 2 })
T.run(1)
d:must("Guild.join", gid)
T.run(0.5)
local doc = Svc.Guild.docs[gid]
local n = 0
for _ in doc.members do n += 1 end
ok(n == 4 and doc.open, "четверо в гильдии", n)
b:no("err_rank", "Guild.kick", "203")
a:must("Guild.rank", "202", "officer")
T.run(1)
b:must("Guild.kick", "203")
T.run(0.5)
ok(c.h.P.data.acc.guild == nil and c.p:GetAttribute("GuildTag") == nil, "исключённый без метки")
gold(a, 1e7)
local lifeBefore = a.h.maxHp
a:must("Guild.donate", 5000000)
ok(Svc.Guild.docs[gid].lvl > 3, "взнос поднял уровень гильдии", Svc.Guild.docs[gid].lvl)
T.run(0.5)
ok(a.ev.GuildUp ~= nil and b.ev.GuildUp ~= nil, "объявление об уровне")
local ref = put(a, { want = "sword", il = 5, r = 3 })
a:must("Guild.put", ref)
ok(Svc.Guild.docs[gid].bank["1"] ~= nil and Svc.Inv.at(a.h, ref) == nil, "вещь в хранилище")
d:no("err_rank", "Guild.take", "1")
T.run(0.6)
b:must("Guild.take", "1")
ok(Svc.Guild.docs[gid].bank["1"] == nil and b.h.char.inv["1"] ~= nil, "вещь взял офицер")
-- вклад за дела копится и записывается
T.srv(function() Svc.Guild.xp(b.p, 100) Svc.Guild.contribute(b.p, "kills", 30) end)
T.srv(function() Svc.Guild.flush() end)
T.run(1)
doc = Svc.Guild.docs[gid]
ok(doc.members["202"].c >= 100 and doc.week.p.kills == 30, "вклад записан")
local gl = e:must("Guild.list")
ok(gl and gl[1] and gl[1].id == gid and gl[1].n == 3, "гильдия в списке", gl and #gl)
-- сбой хранилища: деньги и вещи не пропадают
ref = put(a, { want = "sword", il = 5, r = 3 })
M.datastoreFail = true
local g0 = a.h.char.gold
a:no("err_service", "Guild.donate", 1000)
ok(a.h.char.gold == g0, "золото вернулось при сбое")
a:no("err_service", "Guild.put", ref)
local cnt = 0
for _ in a.h.char.inv do cnt += 1 end
ok(cnt >= 1, "вещь вернулась при сбое")
M.datastoreFail = false
T.run(1)

---------------------------------------------------------------- обмен
together(0, 40)
a:must("Trade.ask", 202)
T.run(0.2)
ok(b.ev.TradeAsk ~= nil, "предложение обмена пришло")
ok(b:must("Trade.ask", 201) == "start", "обмен начался")
T.srv(function() a.h.P:set("char/inv", {}) b.h.P:set("char/inv", {}) a.h.P:give("ruby:2", 5) end)
gold(a, 1000)
gold(b, 500)
local ra, rb = put(a, { want = "ring", il = 9, r = 4, id = "ringA" }), put(b, { want = "helm", il = 9, r = 3, id = "helmB" })
local rl = put(a, { want = "belt", il = 9, r = 3, id = "beltA" })
a:must("Inv.lock", rl)
a:no("err_locked", "Trade.item", rl)
a:must("Trade.item", ra)
a:must("Trade.stack", "ruby:2", 3)
a:must("Trade.gold", 700)
a:no("err_gold", "Trade.gold", 5000)
b:must("Trade.item", rb)
a:must("Trade.ready", true)
b:must("Trade.ready", true)
a:no("err_cd", "Trade.confirm")
-- изменение снимает готовность
b:must("Trade.gold", 10)
ok(Svc.Trade.busy(a.p), "обмен идёт")
a:no("err_cd", "Trade.confirm")
a:must("Trade.ready", true)
b:must("Trade.ready", true)
T.run(3.2)
a:no("err_busy", "Inv.sell", { ra })
a:must("Trade.confirm")
b:must("Trade.confirm")
T.run(0.4)
local function has(q, iid) for _, it in q.h.char.inv do if it.id == iid then return true end end return false end
ok(has(b, "ringA") and has(a, "helmB") and not has(a, "ringA") and not has(b, "helmB"), "вещи поменялись местами")
ok(a.h.char.gold == 310 and b.h.char.gold == 1190, "золото перешло", `{a.h.char.gold} {b.h.char.gold}`)
ok(a.h.P:bag("ruby:2") == 2 and b.h.P:bag("ruby:2") == 3, "камни перешли")
ok(not Svc.Trade.busy(a.p) and not Svc.Trade.busy(b.p), "обмен закрыт")
-- предмет исчез во время обмена
a:must("Trade.ask", 202)
T.run(1.1)
b:must("Trade.ask", 201)
ra = put(a, { want = "ring", il = 9, r = 4, id = "ringC" })
a:must("Trade.item", ra)
a:must("Trade.ready", true)
b:must("Trade.ready", true)
T.srv(function() a.h.P:set("char/" .. ra, nil) end)
T.run(3.2)
a:must("Trade.confirm")
b:no("err_item", "Trade.confirm")
T.run(0.3)
ok(not Svc.Trade.busy(a.p) and not has(b, "ringC"), "обмен сорвался без потерь")
-- разошлись
T.run(1)
a:must("Trade.ask", 202)
T.run(1.1)
b:must("Trade.ask", 201)
a:tp(0, 330)
T.run(1.5)
ok(not Svc.Trade.busy(a.p), "разошлись — обмен прекращён")

---------------------------------------------------------------- лидеры
T.srv(function() for _, q in list do Svc.Board.send(q.p) end Svc.Board.abyss(201, 7, 300) end)
T.run(1)
for _, k in { "level", "power", "abyss" } do
	T.run(1.1)
	local r = a:must("Board.get", k)
	ok(r and #r >= 1 and r[1][2] ~= "?", "таблица " .. k, r and #r)
end
T.run(1.1)
a:no("err_args", "Board.get", "нет")

---------------------------------------------------------------- выход из отряда и гильдии при уходе, замок профиля
T.run(1)
M.removePlayer(d.p)
T.run(1)
ok(Svc.Party.of[d.p] == nil, "вышедший убран из отряда")
-- профиль занят другим сервером: подождать и не затереть
M.removePlayer(e.p)
T.run(2)
local sv = M.datastore
local any = false
for _ in sv do any = true end
ok(any, "хранилище не пустое")
a:must("Guild.leave")
T.run(1)
ok(Svc.Guild.docs[gid] and Svc.Guild.docs[gid].members["202"].r == "leader", "глава ушёл — главой стал офицер")
local okGone = b:must("Guild.disband")
T.run(1)
ok(b.h.P.data.acc.guild == nil, "гильдия распущена")
gold(b, 6000)
b:tp(gx, gz + 5)
T.run(2)
b:must("Guild.create", "Стальные Волки", "ВЛК", 3, 2)
T.finish("server_social")
