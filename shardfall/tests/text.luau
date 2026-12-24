--!nocheck
-- Проверка подсказок и заданий: ни одной пустой строки, лишней скобки или непереведённого места. lune run tests/text
local process = require("@lune/process")
local M = require("../tools/sim/roblox")
M.loadProject("default.project.json", ".")
local S = M.game:GetService("ReplicatedStorage").Shared
local fails, seen = 0, {}
local function bad(what, s) if seen[what] then return end seen[what] = true fails += 1 if fails < 40 then print("ПЛОХО", what, s) end end
M.exec(M.server, function()
	local R = function(p) return M.require(M.server, p) end
	local D, Loc, Text, Items, Q, SC, Sheet, Rng = R(S.Data), R(S.Core.Loc), R(S.Game.Text), R(S.Game.Items), R(S.Game.Quests), R(S.Game.SkillCalc), R(S.Game.Sheet), R(S.Core.Rng)
	local function chk(what, s)
		if type(s) ~= "string" or s == "" or string.find(s, "[{}]") or string.find(s, "nil") or string.find(s, "%%s") or string.find(s, "%%d") then bad(what, tostring(s)) end
	end
	for _, lang in { "ru", "en" } do
		Loc.lang = lang
		for id, st in D.stats do
			chk("стат " .. id, Text.stat(id, 12))
			if st.agg == "add" or st.agg == "more" then
				local n = Text.stat(id, -7.5)
				chk("стат- " .. id, n)
			end
		end
		for _, p in D.list.powers do chk("сила " .. p.id, Text.power(p, 12)) end
		local rng = Rng.new("text")
		for i = 1, 900 do
			local it = Items.make(rng, { il = rng:int(1, 100), r = rng:int(1, 6) })
			for _, l in Text.item(it, {}) do if l.k ~= "line" then chk("предмет " .. it.b .. " " .. l.k, l.t) end end
		end
		for _, u in D.list.uniques do for _, l in Text.item(Items.make(rng, { il = 60, unique = u.id }), {}) do if l.k ~= "line" then chk("уник " .. u.id, l.t) end end end
		for id in D.setPieces do for _, l in Text.item(Items.make(rng, { il = 60, set = id }), { equip = {} }) do if l.k ~= "line" then chk("комплект " .. id, l.t) end end end
		for _, g in D.list.gems do for c = 1, 8 do chk("камень", Text.gemName(g.id .. ":" .. c)) for _, x in Text.gemLines(g.id .. ":" .. c) do chk("камень " .. g.id, x[2]) end end end
		for _, r in D.list.runes do for t = 1, 5 do for _, l in Text.rune(r, t) do chk("руна " .. r.id, l) end chk("руна", (Text.stack(Items.runeId(r.id, t)))) end end
		for _, m in D.list.materials do chk("материал", (Text.stack(m.id))) end
		local ch = { lvl = 40, class = "wanderer", attr = { str = 40, dex = 40, int = 40, vit = 40 }, passive = {}, equip = { main = Items.make(rng, { il = 40, r = 3, want = "sword" }) }, skills = {} }
		local s = Sheet.compute({ char = ch })
		for _, sk in D.list.skills do
			chk("навык " .. sk.id, Text.tags(sk))
			for _, l in Text.skill(SC.get(s, sk, 5, {})) do chk("навык " .. sk.id, l[1]) if l[2] then chk("навык " .. sk.id, l[2]) end end
		end
		for _, q in D.list.quests do
			for _, st in q.steps do
				for _, g in st do
					chk("цель " .. q.id, Q.goalText(g))
					local x = Q.where(g)
					local free = g[1] == "kill" and (g[2] == "any" or g[2] == "elite") or g[1] == "act" or g[1] == "kill" or g[1] == "collect" or g[1] == "dungeon" and g[2] == "any" or g[2] == "world"
					if not x and not free then bad("нет точки " .. q.id .. " " .. g[1], tostring(g[2])) end
				end
			end
		end
		for l = 1, 100, 9 do for i = 1, 6 do for _, e in Q.makeDaily(l, Rng.new(l .. "d" .. i)) do chk("поручение", Q.dailyName(e)) chk("поручение цель", Q.goalText(e.goal)) end end end
	end
	Loc.lang = "ru"
	print(Text.stat("fire_inc", -10), "|", Text.stat("dmg_more", -15), "|", Text.stat("dr", -5), "|", Text.stat("speed_more", -25))
	local it = Items.make(Rng.new(7), { il = 62, unique = D.list.uniques[3].id })
	for _, l in Text.item(it, {}) do print(string.format("  %-9s %s %s", l.k, l.t or "", l.range or "")) end
end)
for _, e in M.errors do print(e) fails += 1 end
print(fails == 0 and "ТЕКСТЫ В ПОРЯДКЕ" or "ПРОВАЛОВ: " .. fails)
process.exit(fails == 0 and 0 or 1)
