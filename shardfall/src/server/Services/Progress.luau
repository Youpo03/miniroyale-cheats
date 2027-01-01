--!nonstrict
--[[ Счётчики, достижения, бестиарий, титулы. Счётчики общие на аккаунт (acc.stats). ]]
local RS = game:GetService("ReplicatedStorage")
local Data = require(RS.Shared.Data)
local Net = require(RS.Shared.Core.Net)
local Svc = require(script.Parent.Parent.Svc)

local Progress = {}
Progress.STUDY = { mob = 60, boss = 5 } -- сколько убийств до полного изучения
local GUILD_STATS = {}
for _, t in Data.guild.TASKS do GUILD_STATS[t.stat] = true end

local function P(player) return Svc.Profile.list[player] end

function Progress.add(player, stat: string, n: number)
	local p = P(player)
	if not p or n <= 0 then return end
	p.data.acc.stats[stat] = (p.data.acc.stats[stat] or 0) + n
	p.statDirty = p.statDirty or {}
	p.statDirty[stat] = true
	if GUILD_STATS[stat] then Svc.Guild.contribute(player, stat, n) end
end
function Progress.max(player, stat: string, v: number)
	local p = P(player)
	if not p or (p.data.acc.stats[stat] or 0) >= v then return end
	p.data.acc.stats[stat] = v
	p.statDirty = p.statDirty or {}
	p.statDirty[stat] = true
end
function Progress.get(player, stat: string): number
	local p = P(player)
	return p and p.data.acc.stats[stat] or 0
end

--- Сколько разных классов доведено до 30 уровня.
function Progress.classes(player)
	local p = P(player)
	if not p then return end
	local seen, n = {}, 0
	for _, c in p.data.chars do
		if c.lvl >= 30 and not seen[c.class] then
			seen[c.class] = true
			n += 1
		end
	end
	Progress.max(player, "classes30", n)
end

---------------------------------------------------------------- бестиарий
function Progress.need(def): number return if def.boss then Progress.STUDY.boss else Progress.STUDY.mob end
--- Полностью ли изучен монстр: +5% урона по нему.
function Progress.studied(h, def): boolean return (h.P.data.acc.bestiary[def.id] or 0) >= Progress.need(def) end
function Progress.beast(h, m)
	local d = m.def
	if d.hidden or d.fam == "ally" or d.fam == "object" then return end
	local b = h.P.data.acc.bestiary
	local n = (b[d.id] or 0) + 1
	local need = Progress.need(d)
	if n <= need or n % 10 == 0 then h.P:set("acc/bestiary/" .. d.id, n) else b[d.id] = n end
	if n == need then
		Progress.add(h.player, "beastsStudied", 1)
		Net.fire(h.player, "Studied", d.id)
	end
end

--- Победа над боссом: коллекция боссов и общий счётчик.
function Progress.boss(h, d)
	local k = h.P.data.acc.known
	if not (k.boss and k.boss[d.id]) then
		h.P:set("acc/known/boss/" .. d.id, true)
		local n = 0
		for _ in h.P.data.acc.known.boss do n += 1 end
		Progress.max(h.player, "bossKinds", n)
	end
	if d.world then Progress.add(h.player, "worldBosses", 1) end
end

---------------------------------------------------------------- достижения
Progress.POINTS = { 5, 10, 20, 40, 80 }
Progress.REWARD = {
	{ orb_spark = 3, orb_quality = 2 }, { orb_chaos = 2, orb_socket = 1 }, { orb_crown = 2, orb_exalt = 1, elixir_luck = 1 }, { orb_divine = 1, abyss_core = 2, book_skill = 2 }, { orb_divine = 3, orb_lock = 1, sigil_boss = 1 },
}
--- Сколько очков достижений набрано.
function Progress.points(p): number
	local n = 0
	for id, tier in p.data.acc.ach do if Data.achievements[id] then for i = 1, tier do n += Progress.POINTS[i] or 0 end end end
	return n
end

function Progress.init()
	Net.handle("Ach.claim", { "string" }, 5, function(player, id)
		local p = P(player)
		local a = Data.achievements[id]
		if not p or not a then return false, "err_args" end
		local tier = (p.data.acc.ach[id] or 0) + 1
		local need = a.tiers[tier]
		if not need then return false, "err_known" end
		if (p.data.acc.stats[a.stat] or 0) < need then return false, "err_quest" end
		p:set("acc/ach/" .. id, tier)
		local bag = Progress.REWARD[tier] or Progress.REWARD[5]
		for k, n in bag do p:give(k, n) end
		if a.bag and tier == #a.tiers then for k, n in a.bag do p:give(k, n) end end
		if tier == #a.tiers and a.title then p:set("acc/titles/" .. id, true) end
		local h = Svc.Hero.of[player]
		local pts = Progress.points(p)
		if h then
			for _, pet in Data.list.pets do
				if pet.src == "ach" and pts >= (pet.points or 400) and not p.data.acc.pets[pet.id] then Svc.Pet.unlock(h, pet.id) end
			end
		end
		return true, { bag = bag, points = pts }
	end)
	Net.handle("Set.title", { "string?" }, 2, function(player, id)
		local p = P(player)
		if not p then return false, "err_loading" end
		if id and not p.data.acc.titles[id] then return false, "err_known" end
		p:set("acc/title", id)
		player:SetAttribute("Title", id)
		return true
	end)
	Net.handle("Set.set", { "string", "any" }, 6, function(player, key, value)
		-- личные настройки: только известные ключи и простые значения
		local p = P(player)
		if not p then return false, "err_loading" end
		if not Progress.SETTINGS[key] then return false, "err_args" end
		local kind = Progress.SETTINGS[key]
		if value ~= nil and type(value) ~= kind or type(value) == "string" and #value > 400 or type(value) == "number" and value ~= value then return false, "err_args" end
		p:set("acc/settings/" .. key, value)
		if key == "hideHelm" or key == "hideCloak" then
			local h = Svc.Hero.of[player]
			if h then Svc.Session.dress(h) end
		end
		return true
	end)
end
Progress.SETTINGS = {
	lang = "string", music = "number", sfx = "number", ui = "number", shake = "boolean", dmg = "boolean", quality = "string", autoSalvage = "number", lootMin = "number", hideHelm = "boolean", hideCloak = "boolean",
	scale = "number", master = "number", autoLoot = "boolean", mini = "number", tips = "boolean", blood = "boolean", outline = "boolean",
	fps = "boolean", names = "boolean", autoTarget = "boolean", keys = "string", help = "boolean", tut = "number", zoom = "number", hold = "boolean", ambient = "number", compact = "boolean", gfx = "string", news = "boolean",
}
-- раз в секунду отправляем накопленные счётчики: незачем слать каждый удар
function Progress.start()
	Svc.Clock.every(1, function()
		for _, p in Svc.Profile.list do
			if p.statDirty then
				for s in p.statDirty do p:touch("acc/stats/" .. s, p.data.acc.stats[s]) end
				p.statDirty = nil
			end
		end
	end)
	-- пройденный путь
	Svc.Clock.every(2, function()
		for player, h in Svc.Hero.of do
			if h.space then
				local lx, lz = h.wx or h.x, h.wz or h.z
				local d = math.sqrt((h.x - lx) ^ 2 + (h.z - lz) ^ 2)
				h.wx, h.wz = h.x, h.z
				if d < 120 then
					h.steps = (h.steps or 0) + d / 3
					if h.steps >= 1000 then
						h.steps -= 1000
						Progress.add(player, "ksteps", 1)
					end
				end
			end
		end
	end)
end
return Progress
