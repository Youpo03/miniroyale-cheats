--!nonstrict
--[[ Команды владельца и тестировщиков: окно по клавише F8 или чат «/sf …». Доступ: владелец плейса, Config.ADMINS, любой в Roblox Studio.
Список команд отдаёт Admin.HELP — он же показывается в окне. ]]
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local Items = require(RS.Shared.Game.Items)
local Util = require(RS.Shared.Core.Util)
local Net = require(RS.Shared.Core.Net)
local Balance = Data.Balance
local Svc = require(script.Parent.Parent.Svc)

local Admin = {}
Admin.HELP = {
	"level N — уровень героя", "gold N — золото", "bag id [N] — материал, самоцвет (ruby:3) или руна (rune:might:2)", "item основа [ур] [редкость 1-6] — вещь", "unique id — уникальная вещь", "set id часть — вещь комплекта",
	"tp место — перенестись (hearth, mine, …)", "wp — открыть все путевые камни", "dungeon id [сложность] — войти в подземелье", "abyss ярус — войти в Бездну", "trial — испытание", "win — победить босса подземелья",
	"boss место — разбудить мирового босса", "rift — разлом рядом", "eclipse — затмение", "spawn id [N] — монстры рядом", "god — бессмертие", "heal — здоровье, мана, зелья", "kill — убить всех рядом",
	"quest — выполнить текущий шаг сюжета", "skills — выучить все навыки", "pet id — спутник", "points N — очки древа", "speed N — скорость бега", "unlock — всё сразу для теста (60 уровень, золото, материалы, камни)",
}
function Admin.is(player): boolean
	return RunService:IsStudio() or table.find(Config.ADMINS, player.UserId) ~= nil or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

local CMD = {}
Admin.CMD = CMD
function CMD.level(h, n)
	n = math.clamp(math.floor(tonumber(n) or 1), 1, Config.MAX_LEVEL)
	local add = n - h.char.lvl
	if add > 0 then
		for _ = 1, add do Svc.Hero.xp(h, Balance.xpToNext(h.char.lvl) - h.char.xp + 1, nil, true) end
		-- бонусы к опыту могут перелить лишнего: этого достаточно для проверки
	else
		h.P:set("char/lvl", n)
		h.P:set("char/xp", 0)
		Svc.Hero.rebuild(h)
		Svc.Session.summary(h)
	end
	return "уровень " .. h.char.lvl
end
function CMD.gold(h, n) h.P:set("char/gold", math.clamp(h.char.gold + (tonumber(n) or 1000), 0, 1e9)) return "золото " .. h.char.gold end
function CMD.bag(h, id, n)
	if not id or not (Data.materials[id] or Items.parseGem(id) or Items.parseRune(id)) then return "нет такого: " .. tostring(id) end
	h.P:give(id, tonumber(n) or 1)
	return id .. " x" .. h.P:bag(id)
end
function CMD.item(h, base, il, r)
	local it = Items.make(Svc.Loot.rng, { base = if Data.bases[base] then base else nil, want = if Data.bases[base] then nil else base, il = tonumber(il) or h.lvl, r = tonumber(r) or 3, id = Util.uid() })
	if not it then return "не вышло" end
	Svc.Loot.give(h, it)
	return Items.name(it, "ru")
end
CMD["unique"] = function(h, id)
	if not Data.uniques[id] then return "нет такой" end
	local it = Items.make(Svc.Loot.rng, { unique = id, il = h.lvl, id = Util.uid() })
	Svc.Loot.give(h, it)
	return Items.name(it, "ru")
end
function CMD.set(h, id, n)
	if not Data.sets[id] then return "нет такого" end
	local it = Items.make(Svc.Loot.rng, { set = `{id}/{n or 1}`, il = math.max(h.lvl, Data.sets[id].lvl), id = Util.uid() })
	Svc.Loot.give(h, it)
	return Items.name(it, "ru")
end
function CMD.tp(h, id)
	local p = Data.places[id]
	if not p or not h.space or h.space.kind ~= "world" then return "нет места или ты в подземелье" end
	local x, z = Svc.Space.world:free(p.x, p.z + p.r * 0.6, 60)
	Svc.Hero.move(h, Svc.Space.world, x or p.x, z or p.z)
	return p.name.ru
end
function CMD.wp(h)
	for _, p in Data.list.places do
		h.P:set("char/world/places/" .. p.id, true)
		if p.wp then h.P:set("char/world/waypoints/" .. p.id, true) end
	end
	return "открыто"
end
function CMD.dungeon(h, id, diff)
	if not Data.dungeons[id] then return "нет такого" end
	h.char.dungeons[id] = h.char.dungeons[id] or { d = 4, n = 0, t = {} }
	h.char.dungeons[id].d = 4
	local ok, e = Svc.Dungeon.enter(h, id, tonumber(diff) or 1, nil, true)
	return tostring(ok) .. " " .. tostring(e)
end
function CMD.abyss(h, tier)
	local t = tonumber(tier) or 1
	h.char.abyss.best = math.max(h.char.abyss.best, t - 1)
	local ok, e = Svc.Dungeon.enter(h, "abyss", 1, t, true)
	return tostring(ok) .. " " .. tostring(e)
end
function CMD.trial(h)
	local ok, e = Svc.Dungeon.enter(h, "trial", 1, nil, true)
	return tostring(ok) .. " " .. tostring(e)
end
function CMD.win(h)
	local I = Svc.Dungeon.instOf(h)
	if not I then return "ты не в подземелье" end
	for _, g in I.plan.gates do Svc.Dungeon.gate(I, g) end
	local r = I.plan.rooms[I.plan.bossRoom]
	Svc.Hero.place(h, I.ox + r.x, I.oz + r.z + 30)
	Svc.Clock.after(1, function() for _, m in I.bosses or {} do Svc.Mobs.die(m, h) end end)
	return "готово"
end
function CMD.boss(_h, id)
	local p = Data.places[id]
	if not p or not p.boss then return "места: elder_oak mother_pool leviathan jotun_throne drake_nest palm abyss_edge" end
	Svc.World.wake(id, "admin")
	return p.name.ru
end
function CMD.rift(h)
	local x, z = h.space:free(h.x + 40, h.z, 60)
	Svc.World.openRift(x or h.x, z or h.z)
	return "разлом открыт"
end
function CMD.eclipse() Svc.World.eclipse(120) return "затмение" end
function CMD.spawn(h, id, n)
	if not Data.monsters[id] then return "нет такого" end
	for _ = 1, math.clamp(tonumber(n) or 1, 1, 20) do
		local a = math.random() * 6.283
		local x, z = h.space:free(h.x + math.cos(a) * 16, h.z + math.sin(a) * 16, 20)
		if x then Svc.Mobs.spawn(h.space, id, h.lvl, x, z) end
	end
	return "готово"
end
function CMD.god(h)
	h.god = not h.god
	if h.god then h.buffs.iframe = { t = Svc.Clock.now + 1e6, n = 1, v = 0, t0 = 1e6 } else h.buffs.iframe = nil end
	Svc.Hero.buffsChanged(h)
	return tostring(h.god)
end
function CMD.heal(h)
	h.hp, h.mp = h.maxHp, h.maxMp
	Svc.Hero.fillFlasks(h)
	Svc.Hero.vitals(h)
	return "ок"
end
function CMD.kill(h)
	for _, m in h.space:near(h.x, h.z, 60, 2) do if not m.immortal then Svc.Mobs.die(m, h) end end
	return "ок"
end
function CMD.quest(h)
	local Quests = require(RS.Shared.Game.Quests)
	local q = Quests.current(h.char)
	if not q then return "сюжет пройден" end
	local a = h.char.quests.active[q.id]
	if not a then
		Svc.Quest.give(h, q.id)
		return "взято: " .. q.name.ru
	end
	a.st = #q.steps + 1
	a.p = {}
	h.P:touch("char/quests/active/" .. q.id, a)
	return "шаги выполнены: " .. q.name.ru
end
function CMD.skills(h)
	for _, s in Data.list.skills do if s.class and not s.hid and not h.char.skills[s.id] then h.P:set("char/skills/" .. s.id, { lvl = 1, xp = 0, runes = {} }) end end
	return "ок"
end
function CMD.pet(h, id) return tostring(Svc.Pet.unlock(h, id)) end
function CMD.points(h, n) h.P:add("char/passivePts", tonumber(n) or 10) return "очков " .. h.char.passivePts end
function CMD.speed(h, n)
	local v = tonumber(n) or 20
	Svc.Combat.buff(h, "admin_speed", 3600, { mods = { { "mspd", (v / Balance.BASE_WALK - 1) * 100 } }, name = { en = "Speed", ru = "Скорость" } })
	return tostring(v)
end
function CMD.unlock(h)
	CMD.level(h, 60)
	CMD.gold(h, 1000000)
	CMD.wp(h)
	for _, m in Data.list.materials do h.P:give(m.id, 200) end
	for _, g in Data.list.gems do for c = 1, 6 do h.P:give(Items.gemId(g.id, c), 6) end end
	for _, r in Data.list.runes do for t = 1, 3 do h.P:give(Items.runeId(r.id, t), 2) end end
	return "готово"
end

function Admin.run(player, line: string): (boolean, string)
	if not Admin.is(player) then return false, "err_rank" end
	local h = Svc.Hero.of[player]
	if not h or not h.space then return false, "err_loading" end
	local a = string.split(string.gsub(line, "%s+", " "), " ")
	local fn = CMD[string.lower(a[1] or "")]
	if not fn then return true, table.concat(Admin.HELP, "\n") end
	local ok, res = pcall(fn, h, a[2], a[3], a[4])
	return true, if ok then tostring(res) else "ошибка: " .. tostring(res)
end
function Admin.init()
	Net.handle("Admin", { "text" }, 5, function(player, line) return Admin.run(player, line) end)
end
return Admin
