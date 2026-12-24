-- Проверка звука: каталог полон (всё, что выводится из Data), контроллер играет в имитации.
local T = require("./lib")
local M = T.M
local Vector3 = require("@lune/roblox").Vector3
T.start() -- клиентскому Net нужны Remotes от сервера
local game = M.game
local RS = game:GetService("ReplicatedStorage")
local _, ctx = M.addPlayer("Слух", 7, { client = false })
local function req(m) return M.exec(ctx, function() return M.require(ctx, m) end) end
local Data = req(RS.Shared.Data)
local Sounds = req(RS.Shared.Data.Sounds)

---------------------------------------------------------------- каталог
local count = 0
for name, e in Sounds.list do
	count += 1
	T.ok(type(e.ids) == "table" and #e.ids > 0, "есть id: " .. name)
	for _, v in e.ids do
		local id = if type(v) == "table" then v[1] else v
		T.ok(type(id) == "number" and id > 0 or type(id) == "string" and string.sub(id, 1, 11) == "rbxasset://", "верный id: " .. name, id)
		if type(v) == "table" then T.ok((v.from or 0) >= 0 and (v.len or 1) > 0 and (v.k or 1) > 0, "верный отрезок: " .. name) end
	end
	T.ok(e.vol and e.vol > 0 and e.vol <= 10 and e.max and e.max >= 1, "громкость и предел: " .. name)
	T.ok(not e.pitch or e.pitch[1] <= e.pitch[2], "тон: " .. name)
end
for a, b in Sounds.alias do T.ok(Sounds.list[b], "запасное имя ведёт в никуда: " .. a) end
local function need(name, why) T.ok(Sounds.get(name), "нет звука " .. name, why) end

for _, n in string.split("hover click open close tab error coin buy sell item_take item_drop gem_in up_ok up_fail up_break craft node keynode level quest_new quest_step quest_done achieve invite guild trade_done drop_1 drop_2 drop_3 drop_4 drop_5 drop_6 pick gold orb crit block evade barrier_break hero_die hero_hurt dodge drink gate grate chest shrine seal portal teleport puzzle_ok puzzle_bad rain thunder", " ") do need(n) end
for _, n in string.split("flesh bone stone metal slime ice ghost wood", " ") do need("hit_" .. n) end
for _, n in string.split("grass dirt stone wood sand snow ice water mud metal", " ") do need("step_" .. n) end
for _, el in string.split("phys fire cold light void holy poison earth wind shadow blood", " ") do
	for _, k in { "cast_", "fly_", "boom_", "zone_" } do need(k .. el) end
end
for _, n in string.split("spikes gas fire ice void blades arrow", " ") do need("trap_" .. n) end
for _, m in Data.monsters do
	for _, k in { "alert", "attack", "hurt", "die" } do need("mob_" .. m.fam .. "_" .. k, m.id) end
	if m.boss then need("boss_" .. m.id .. "_roar", m.id) end
end
for _, b in Data.bases do
	if b.cat == "weapon" then need("swing_" .. b.kind, b.id) end
	if b.mat then need("equip_" .. b.mat, b.id) end
end
need("equip_jewel")
for _, r in Data.regions do need(r.music, r.id) need("amb_" .. r.biome, r.id) end
for _, d in Data.dungeons do
	need(d.music, d.id)
	need(d.bossMusic, d.id)
	need("amb_" .. d.tiles, d.id)
	for _, t in d.tilesets or {} do need("amb_" .. t, d.id) end
	for _, t in d.traps or {} do need("trap_" .. t, d.id) end
end
for _, n in { "title", "victory", "defeat" } do need(n) end

---------------------------------------------------------------- контроллер
local root = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Audio = req(root.Controllers.Audio)
local function run(f) return M.exec(ctx, f) end
local function step(sec) run(function() for _ = 1, math.ceil(sec * 20) do Audio.step(0.05) end end) end
local errors = #M.errors
run(function()
	Audio.init()
	Audio.start()
	Audio.slow()
	for name in Sounds.list do
		Audio.stop(Audio.play(name))
		Audio.step(0.05)
	end
end)
T.ok((M.sounds or 0) > 200, "звуки играют", M.sounds)
T.ok(Audio.count() <= Audio.MAX, "не больше 32 голосов", Audio.count())
step(40)
run(function()
	for _, v in { 1, 2, 3 } do Audio.play("hit_flesh") end
end)
T.ok(M.lastSound and string.find(M.lastSound, "rbxasset"), "id подставлен", M.lastSound)
step(5)
run(function()
	local a = Audio.play("click")
	T.ok(a and not Audio.play("click"), "защита от дребезга")
	Audio.stop(a)
	Audio.stop(a, 1)
	T.ok(Audio.play("такого_нет") == nil and Audio.play("такого_нет") == nil, "неизвестное имя молчит")
	T.ok(Audio.play("hit_stone", Vector3.new(5000, 0, 0)) == nil, "дальний отсечён")
	T.ok(Audio.play("boss_boss_gnash_roar"), "имя босса с приставкой")
	local part = M.loadChunk('local p = Instance.new("Part") p.Parent = workspace return p', "деталь", ctx)
	T.ok(Audio.play("zone_fire", part, { fade = 0.5 }), "звук на детали")
	part:Destroy()
	Audio.music("town")
	Audio.music("boss1", "boss")
	T.ok(Audio.current() == "boss1", "старший слой", Audio.current())
	Audio.music("dungeon", "dungeon")
	T.ok(Audio.current() == "boss1", "младший не перебивает", Audio.current())
	Audio.music(nil, "boss")
	T.ok(Audio.current() == "dungeon", "возврат слоя", Audio.current())
	Audio.music(nil, "dungeon")
	Audio.music("victory", "event")
	Audio.ambience("forest")
	Audio.duck(1)
	local m, amb = Audio.current()
	T.ok(m == "victory" and amb == "amb_forest", "фон и победа", amb)
end)
step(20)
T.ok(Audio.current() == "town", "разовая музыка освободила слой", Audio.current())
run(function() Audio.ambience(nil) Audio.music(nil) end)
step(6)
T.ok(Audio.count() == 0, "всё освободилось", Audio.count())
T.ok(#M.errors == errors, "без ошибок", M.errors[#M.errors])
print("имён в каталоге: " .. count)
T.finish("sounds")
