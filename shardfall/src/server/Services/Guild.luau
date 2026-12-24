--!nonstrict
--[[ Гильдии. Документ гильдии лежит в отдельном хранилище (общем для всех серверов); каждый сервер держит копию для своих игроков.
doc = { id, name, tag, icon, color, motto, lvl, xp, gold, open, all (хранилище доступно всем), created,
	members = { [uid] = { n, r = leader|officer|member, j, c = вклад, l, k = класс, s = был в сети } },
	week = { id, p = { [стат] = n }, done = { [задача] = true } }, bank = { ["1"] = предмет }, log = { { время, вид, кто, что } } }
Вклад участников копится на сервере и записывается пачкой раз в минуту. Изменения рассылаются через MessagingService. ]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Config = require(RS.Shared.Config)
local Net = require(RS.Shared.Core.Net)
local Util = require(RS.Shared.Core.Util)
local Balance = Data.Balance
local G = Data.guild
local Svc = require(script.Parent.Parent.Svc)

local Guild = {}
local docs = {} -- id -> документ
local pend = {} -- id -> { xp, stats, by }
local invites = {} -- игрок -> { [id] = время }
Guild.docs, Guild.pend = docs, pend
local store, names, board
local function open(): boolean
	if store then return true end
	if not Svc.Profile.online then return false end
	local ok = pcall(function()
		store = DataStoreService:GetDataStore(Config.STORE .. "_guild")
		names = DataStoreService:GetDataStore(Config.STORE .. "_guildname")
		board = DataStoreService:GetOrderedDataStore(Config.STORE .. "_guildtop")
	end)
	return ok and store ~= nil
end
local function week(): number return os.time() // 604800 end
local function key(id: string): string return "g_" .. id end

---------------------------------------------------------------- доступ
function Guild.idOf(player): string?
	local p = Svc.Profile.list[player]
	return p and p.data.acc.guild
end
function Guild.docOf(player)
	local id = Guild.idOf(player)
	return id and docs[id]
end
function Guild.levelOf(player): number?
	local d = Guild.docOf(player)
	return d and d.lvl
end
local function online(id: string)
	local l = {}
	for _, p in Players:GetPlayers() do if Guild.idOf(p) == id then table.insert(l, p) end end
	return l
end
--- Знак над головой и бонусы гильдии.
local function badge(player)
	local d = Guild.docOf(player)
	player:SetAttribute("GuildTag", d and d.tag or nil)
	player:SetAttribute("GuildColor", d and G.COLORS[d.color] or nil)
	player:SetAttribute("GuildGold", d and d.lvl >= #G.LEVELS or nil)
end
function Guild.cap(lvl: number): number
	local c = 15
	for i = 1, math.min(lvl, #G.LEVELS) do c = G.LEVELS[i].cap or c end
	return c
end
function Guild.bankSize(lvl: number): number
	local c = 20
	for i = 1, math.min(lvl, #G.LEVELS) do c = G.LEVELS[i].bank or c end
	return c
end
local function view(d)
	local v = table.clone(d)
	v.next = Balance.guildXp(d.lvl)
	v.cap, v.slots = Guild.cap(d.lvl), Guild.bankSize(d.lvl)
	local on = {}
	for _, p in online(d.id) do on[tostring(p.UserId)] = true end
	v.online = on
	return v
end
local function push(id: string)
	local d = docs[id]
	if not d then return end
	local v = view(d)
	for _, p in online(id) do Net.fire(p, "Guild", v) end
end

--- Применяет документ: сравнивает уровень и состав, обновляет героев.
local function adopt(id: string, d)
	local old = docs[id]
	docs[id] = d
	for _, p in online(id) do
		if d == nil or not d.members[tostring(p.UserId)] then
			-- исключён или гильдия распущена
			local prof = Svc.Profile.list[p]
			prof:set("acc/guild", nil)
			Net.fire(p, "Guild", nil)
			badge(p)
			local h = Svc.Hero.of[p]
			if h then Svc.Hero.rebuild(h) end
		else
			badge(p)
			if not old or old.lvl ~= d.lvl then
				local h = Svc.Hero.of[p]
				if h then
					if old and d.lvl > old.lvl then Net.fire(p, "GuildUp", d.lvl) end
					Svc.Hero.rebuild(h)
					if d.lvl >= 10 then Svc.Pet.unlock(h, "guild_banner") end
				end
			end
		end
	end
	if d then push(id) end
end

local function log(d, kind: string, who: string, arg)
	d.log = d.log or {}
	table.insert(d.log, 1, { os.time(), kind, who, arg })
	while #d.log > 40 do table.remove(d.log) end
end
local function gain(d, xp: number)
	d.xp += xp
	while d.lvl < Balance.GUILD_MAX_LEVEL and d.xp >= Balance.guildXp(d.lvl) do
		d.xp -= Balance.guildXp(d.lvl)
		d.lvl += 1
		log(d, "level", "", d.lvl)
	end
end

--- Меняет документ в хранилище. fn(d) -> true (сохранить) | false, ключ ошибки. Возвращает ok, ошибка|документ.
local function edit(id: string, fn): (boolean, any)
	if not open() then return false, "err_service" end
	local err, gone = "err_service", false
	local ok, res = pcall(function()
		return store:UpdateAsync(key(id), function(d)
			gone = false
			if not d or d.dead then
				gone = true
				err = "err_guild"
				return nil
			end
			if not d.week or d.week.id ~= week() then d.week = { id = week(), p = {}, done = {} } end
			local good, e = fn(d)
			if not good then
				err = e or "err_service"
				return nil
			end
			err = nil
			return d
		end)
	end)
	if not ok then
		warn("[Guild] " .. tostring(res))
		return false, "err_service"
	end
	if gone then
		adopt(id, nil)
		return false, "err_guild"
	end
	if err then return false, err end
	adopt(id, if res.dead then nil else res)
	task.spawn(function()
		pcall(function() MessagingService:PublishAsync("sf_guild", { id = id, job = game.JobId }) end)
	end)
	return true, res
end
Guild.edit = edit
--- То же, но без документа в ответе (для запросов клиента).
local function change(id: string, fn): (boolean, string?)
	local ok, e = edit(id, fn)
	return ok, if ok then nil else e
end

local function fetch(id: string)
	if not open() then return nil end
	local ok, d = pcall(function() return store:GetAsync(key(id)) end)
	if not ok then return docs[id] end
	if d and d.dead then return nil end
	return d
end

---------------------------------------------------------------- вклад
local function pending(id: string)
	local p = pend[id]
	if not p then
		p = { xp = 0, stats = {}, by = {} }
		pend[id] = p
	end
	return p
end
function Guild.contribute(player, stat: string, n: number)
	local id = Guild.idOf(player)
	if not id or not docs[id] then return end
	local p = pending(id)
	p.stats[stat] = (p.stats[stat] or 0) + n
end
function Guild.xp(player, n: number)
	local id = Guild.idOf(player)
	if not id or not docs[id] then return end
	local p = pending(id)
	p.xp += n
	local u = tostring(player.UserId)
	p.by[u] = (p.by[u] or 0) + n
	Svc.Progress.add(player, "guildXp", n)
end
function Guild.flush(only: string?)
	for id, p in table.clone(pend) do
		if not only or only == id then
			pend[id] = nil
			local ok = edit(id, function(d)
				for st, n in p.stats do d.week.p[st] = (d.week.p[st] or 0) + n end
				for _, t in G.TASKS do
					if not d.week.done[t.id] and (d.week.p[t.stat] or 0) >= t.n then
						d.week.done[t.id] = true
						gain(d, t.xp)
						log(d, "task", "", t.id)
					end
				end
				for u, n in p.by do if d.members[u] then d.members[u].c = (d.members[u].c or 0) + n end end
				gain(d, p.xp)
				return true
			end)
			if ok then
				local d = docs[id]
				if d and board then
					local total = d.xp
					for l = 1, d.lvl - 1 do total += Balance.guildXp(l) end
					pcall(function() board:SetAsync(id, math.floor(total)) end)
				end
			elseif docs[id] then
				-- не записалось: вернём в очередь
				local q = pending(id)
				q.xp += p.xp
				for st, n in p.stats do q.stats[st] = (q.stats[st] or 0) + n end
				for u, n in p.by do q.by[u] = (q.by[u] or 0) + n end
			end
		end
	end
end

--- Игрок вошёл: подтянуть гильдию.
function Guild.enter(player)
	local id = Guild.idOf(player)
	if not id then return end
	if not docs[id] then
		local d = fetch(id)
		if not d and not Svc.Profile.online then return end
		if d then docs[id] = d end
	end
	local prof = Svc.Profile.list[player]
	if not prof then return end
	local d = docs[id]
	if not d or not d.members[tostring(player.UserId)] then
		if Svc.Profile.online and (d or open()) then prof:set("acc/guild", nil) end
		return
	end
	badge(player)
	Net.fire(player, "Guild", view(d))
	local h = Svc.Hero.of[player]
	if h then
		Svc.Hero.rebuild(h)
		if d.lvl >= 10 then Svc.Pet.unlock(h, "guild_banner") end
		task.spawn(edit, id, function(x)
			local m = x.members[tostring(player.UserId)]
			if not m then return false end
			m.n, m.l, m.k, m.s = player.DisplayName, h.char.lvl, h.char.class, os.time()
			return true
		end)
	end
end
function Guild.left(player)
	invites[player] = nil
	local id = Guild.idOf(player)
	if id and pend[id] then task.spawn(Guild.flush, id) end
end

---------------------------------------------------------------- запросы
local function newMember(player)
	local h = Svc.Hero.of[player]
	return { n = player.DisplayName, r = "member", j = os.time(), c = 0, l = h and h.char.lvl or 1, k = h and h.char.class or "warrior", s = os.time() }
end
local function rankOf(d, player): string?
	local m = d.members[tostring(player.UserId)]
	return m and m.r
end
--- Ключ названия: без учёта регистра и повторных пробелов.
local function nameKey(s: string): string
	return "n_" .. string.sub((string.gsub(Util.lower(s), "%s+", " ")), 1, 46)
end
--- Освобождает название распущенной гильдии и убирает её из таблицы.
local function forget(d)
	task.spawn(function()
		pcall(function()
			names:RemoveAsync(nameKey(d.name))
			board:RemoveAsync(d.id)
		end)
	end)
end
local POWER = { leader = 3, officer = 2, member = 1 }
local function count(t): number
	local n = 0
	for _ in t do n += 1 end
	return n
end
function Guild.init()
	--- Обёртка: герой в игре и состоит в гильдии с нужным рангом.
	local function own(minRank: number, fn)
		return function(player, ...)
			local h, id = Svc.Hero.of[player], Guild.idOf(player)
			if not h or not h.space then return false, "err_loading" end
			if not id or not docs[id] then return false, "err_guild" end
			local r = rankOf(docs[id], player)
			if not r or POWER[r] < minRank then return false, "err_rank" end
			return fn(h, id, ...)
		end
	end
	local function clean(player, s: string, n: number): string?
		s = string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")
		local ok, r = Svc.Session.filter(player, s, n)
		return if ok then r else nil
	end
	Net.handle("Guild.create", { "string", "string", "int", "int", "string?" }, 0.5, function(player, name, tag, icon, color, motto)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		if Guild.idOf(player) then return false, "err_in_guild" end
		if not Svc.World.nearNpc(h, "guild") then return false, "err_far" end
		if not open() then return false, "err_service" end
		if not G.ICONS[icon] or not G.COLORS[color] then return false, "err_args" end
		local nm, tg = clean(player, name, G.NAME_MAX), clean(player, tag, G.TAG_MAX)
		if not nm or not tg or utf8.len(nm) == nil or utf8.len(nm) < 3 or (utf8.len(tg) or 0) < 2 then return false, "err_name" end
		if h.char.gold < G.COST then return false, "err_gold" end
		local id = string.format("%x%x", os.time(), player.UserId % 0xFFFFFF)
		local free = false
		local ok = pcall(function()
			names:UpdateAsync(nameKey(nm), function(old)
				free = old == nil
				return if free then id else nil
			end)
		end)
		if not ok then return false, "err_service" end
		if not free then return false, "err_name_taken" end
		if Svc.Hero.of[player] ~= h or h.char.gold < G.COST then return false, "err_gold" end
		local d = { id = id, name = nm, tag = tg, icon = icon, color = color, motto = motto and clean(player, motto, 80) or "", lvl = 1, xp = 0, gold = 0, open = false, created = os.time(), members = {}, week = { id = week(), p = {}, done = {} }, bank = {}, log = {} }
		local m = newMember(player)
		m.r = "leader"
		d.members[tostring(player.UserId)] = m
		log(d, "found", player.DisplayName)
		if not pcall(function() store:SetAsync(key(id), d) end) then return false, "err_service" end
		h.P:set("char/gold", h.char.gold - G.COST)
		h.P:set("acc/guild", id)
		adopt(id, d)
		Svc.Hero.rebuild(h)
		return true
	end)
	Net.handle("Guild.invite", { "any" }, 1, own(2, function(h, id, who)
		if type(who) ~= "number" and type(who) ~= "string" then return false, "err_args" end
		local t = Svc.Party.find(who)
		if not t or t == h.player or not Svc.Hero.of[t] then return false, "err_player" end
		if Guild.idOf(t) then return false, "err_in_guild" end
		local d = docs[id]
		if count(d.members) >= Guild.cap(d.lvl) then return false, "err_guild_full" end
		invites[t] = invites[t] or {}
		invites[t][id] = Svc.Clock.now + 120
		Net.fire(t, "GuildInvite", { id = id, name = d.name, tag = d.tag, icon = d.icon, color = d.color, lvl = d.lvl, from = h.player.DisplayName })
		return true
	end))
	Net.handle("Guild.join", { "string" }, 1, function(player, id)
		local h = Svc.Hero.of[player]
		if not h or not h.space then return false, "err_loading" end
		if Guild.idOf(player) then return false, "err_in_guild" end
		local inv = invites[player] and (invites[player][id] or 0) > Svc.Clock.now
		local ok, e = edit(id, function(d)
			if not inv and not d.open then return false, "err_rank" end
			if count(d.members) >= Guild.cap(d.lvl) then return false, "err_guild_full" end
			d.members[tostring(player.UserId)] = newMember(player)
			log(d, "join", player.DisplayName)
			return true
		end)
		if not ok then return false, e end
		if not Svc.Profile.list[player] then return false, "err_loading" end
		h.P:set("acc/guild", id)
		invites[player] = nil
		badge(player)
		Net.fire(player, "Guild", view(docs[id]))
		Svc.Hero.rebuild(h)
		if docs[id].lvl >= 10 then Svc.Pet.unlock(h, "guild_banner") end
		return true
	end)
	Net.handle("Guild.leave", {}, 0.5, own(1, function(h, id)
		local uid = tostring(h.player.UserId)
		local ok, e = edit(id, function(d)
			local m = d.members[uid]
			if not m then return true end
			if count(d.members) == 1 then
				-- последний уходит — гильдия закрывается; вещи из хранилища надо забрать
				if next(d.bank) ~= nil then return false, "err_reqs" end
				d.members = {}
				d.dead = true
				return true
			end
			d.members[uid] = nil
			if m.r == "leader" then
				-- главой становится самый активный из старших
				local best, bv
				for u, x in d.members do
					local v = POWER[x.r] * 1e9 + (x.c or 0)
					if not bv or v > bv then best, bv = u, v end
				end
				d.members[best].r = "leader"
			end
			log(d, "leave", h.player.DisplayName)
			return true
		end)
		if not ok then return false, e end
		if e.dead then forget(e) end
		if Guild.idOf(h.player) then h.P:set("acc/guild", nil) end
		Net.fire(h.player, "Guild", nil)
		badge(h.player)
		Svc.Hero.rebuild(h)
		return true
	end))
	Net.handle("Guild.kick", { "string" }, 1, own(2, function(h, id, uid)
		local my = POWER[rankOf(docs[id], h.player)]
		return change(id, function(d)
			local m = d.members[uid]
			if not m then return false, "err_player" end
			if POWER[m.r] >= my then return false, "err_rank" end
			d.members[uid] = nil
			log(d, "kick", h.player.DisplayName, m.n)
			return true
		end)
	end))
	Net.handle("Guild.rank", { "string", "string" }, 1, own(3, function(h, id, uid, rank)
		if not POWER[rank] or uid == tostring(h.player.UserId) then return false, "err_args" end
		return change(id, function(d)
			local m = d.members[uid]
			if not m then return false, "err_player" end
			if rank == "leader" then d.members[tostring(h.player.UserId)].r = "officer" end
			m.r = rank
			log(d, "rank", m.n, rank)
			return true
		end)
	end))
	Net.handle("Guild.edit", { "table" }, 0.5, own(2, function(h, id, t)
		local motto
		if t.motto ~= nil then
			if type(t.motto) ~= "string" or #t.motto > 300 then return false, "err_args" end
			motto = clean(h.player, t.motto, 80)
			if not motto then return false, "err_name" end
		end
		if t.icon ~= nil and (type(t.icon) ~= "number" or not G.ICONS[t.icon]) or t.color ~= nil and (type(t.color) ~= "number" or not G.COLORS[t.color]) then return false, "err_args" end
		return change(id, function(d)
			if motto then d.motto = motto end
			if t.icon then d.icon = t.icon end
			if t.color then d.color = t.color end
			if type(t.open) == "boolean" then d.open = t.open end
			if type(t.all) == "boolean" then d.all = t.all end
			return true
		end)
	end))
	Net.handle("Guild.donate", { "int" }, 1, own(1, function(h, id, n)
		if n < 100 or n > 1e8 then return false, "err_args" end
		if h.char.gold < n then return false, "err_gold" end
		h.P:set("char/gold", h.char.gold - n)
		local ok, e = edit(id, function(d)
			d.gold += n
			gain(d, n // 20)
			local m = d.members[tostring(h.player.UserId)]
			if m then m.c = (m.c or 0) + n // 20 end
			log(d, "gold", h.player.DisplayName, n)
			return true
		end)
		if not ok then
			h.P:set("char/gold", h.char.gold + n)
			return false, e
		end
		Svc.Progress.add(h.player, "guildXp", n // 20)
		Svc.Progress.add(h.player, "guildGold", n)
		return true
	end))
	--- Хранилище: положить вещь из рюкзака / взять вещь.
	Net.handle("Guild.put", { "string" }, 2, own(1, function(h, id, ref)
		if Svc.Trade.busy(h.player) then return false, "err_busy" end
		local it, path, kind = Svc.Inv.at(h, ref)
		if not it or kind ~= "inv" then return false, "err_item" end
		if it.lk then return false, "err_locked" end
		if it.bd then return false, "err_bound" end
		-- сначала убираем у героя: при сбое вернём
		h.P:set(path, nil)
		local ok, e = edit(id, function(d)
			for i = 1, Guild.bankSize(d.lvl) do
				if not d.bank[tostring(i)] then
					d.bank[tostring(i)] = it
					log(d, "put", h.player.DisplayName, { it.b, it.r, it.u })
					return true
				end
			end
			return false, "err_full"
		end)
		if not ok then
			if not Svc.Inv.add(h, it) then Svc.Loot.lose(h.P, it) end
			return false, e
		end
		-- профиль сохраняем сразу: вещь не останется и в рюкзаке, и в хранилище при сбое сервера
		task.spawn(Svc.Profile.save, h.player)
		return true
	end))
	Net.handle("Guild.take", { "string" }, 2, own(1, function(h, id, slot)
		local d0 = docs[id]
		if not d0.all and POWER[rankOf(d0, h.player)] < 2 then return false, "err_rank" end
		if not Svc.Inv.free(h) then return false, "err_full" end
		local want = d0.bank[slot] and d0.bank[slot].id
		if not want then return false, "err_item" end
		local got
		local ok, e = edit(id, function(d)
			got = d.bank[slot]
			if not got or got.id ~= want then return false, "err_item" end
			d.bank[slot] = nil
			log(d, "take", h.player.DisplayName, { got.b, got.r, got.u })
			return true
		end)
		if not ok then return false, e end
		if Svc.Hero.of[h.player] ~= h then return false, "err_loading" end
		if not Svc.Inv.add(h, Util.copy(got)) then Svc.Loot.lose(h.P, got) end
		task.spawn(Svc.Profile.save, h.player)
		return true
	end))
	Net.handle("Guild.disband", {}, 0.2, own(3, function(h, id)
		if next(docs[id].bank) ~= nil then return false, "err_reqs" end
		local ok, e = edit(id, function(d)
			d.dead = true
			d.members = {}
			return true
		end)
		if ok then forget(e) end
		return ok, if ok then nil else e
	end))
	--- Список гильдий для вступления: лучшие по опыту, открытые — с пометкой.
	local listed, listT = {}, -1e9
	Net.handle("Guild.list", {}, 0.5, function(_player)
		if not open() then return false, "err_service" end
		if os.clock() - listT > 90 then
			listT = os.clock()
			local out = {}
			local ok, pages = pcall(function() return board:GetSortedAsync(false, 20) end)
			if ok then
				for i, e in pages:GetCurrentPage() do
					local d = docs[e.key] or fetch(e.key)
					if d then table.insert(out, { id = d.id, name = d.name, tag = d.tag, icon = d.icon, color = d.color, lvl = d.lvl, n = count(d.members), cap = Guild.cap(d.lvl), open = d.open, motto = d.motto, place = i }) end
				end
				listed = out
			end
		end
		return true, listed
	end)
	Net.handle("Guild.decline", { "string" }, 2, function(player, id)
		if invites[player] then invites[player][id] = nil end
		return true
	end)
end
function Guild.start()
	Svc.Clock.every(60, function() if next(pend) then task.spawn(Guild.flush) end end)
	pcall(function()
		MessagingService:SubscribeAsync("sf_guild", function(msg)
			local m = msg.Data
			if type(m) == "table" and m.job ~= game.JobId and docs[m.id] then adopt(m.id, fetch(m.id)) end
		end)
	end)
	game:BindToClose(function() Guild.flush() end)
end
return Guild
