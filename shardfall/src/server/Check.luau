--!nonstrict
--[[ Самопроверка в Studio: то, чего не видно без настоящего Roblox. Строка для Command Bar, игра при этом не запущена:
	require(game.ServerScriptService.Server.Check)()
Проверяет настройки, землю, модули, каждый звук, модель и картинку. Ничего не меняет. Пишет итог в Output и возвращает текстом. ]]
local RS = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local LIMIT = 150 -- секунд на загрузку всех файлов

local function say(t: string) print("[Check] " .. t) end

return function(): string
	local shared = RS.Shared:Clone() -- свежий код: Studio помнит загруженные модули до закрытия места
	local good, bad = {}, {}
	local function note(ok: any, name: string, hint: string?)
		if ok then table.insert(good, name) else table.insert(bad, if hint then `{name} — {hint}` else name) end
	end
	say("Проверяю, это займёт до трёх минут. Не закрывай Studio…")

	------------------------------------------------------------ модули
	local broken = 0
	for _, m in shared:GetDescendants() do
		if not m:IsA("ModuleScript") then continue end
		local ok, err = pcall(require, m)
		if not ok then
			broken += 1
			note(false, `модуль {m.Name}`, tostring(err))
		end
	end
	note(broken == 0, "все общие модули загружаются")
	local okData, Config, Sounds = pcall(function() return require(shared.Config), require(shared.Data.Sounds) end)
	if not okData then
		warn("[Check] ✗ Данные не загрузились: " .. tostring(Config))
		return "данные не загрузились: " .. tostring(Config)
	end

	------------------------------------------------------------ настройки
	note(game.GameId ~= 0, "игра опубликована", "File → Publish: без этого не работают сохранения и часть настроек")
	if game.GameId ~= 0 then
		local ok, err = pcall(function() return game:GetService("DataStoreService"):GetDataStore("ShardfallCheck"):GetAsync("probe") end)
		note(ok, "сохранения доступны", `File → Experience Settings → Security → Enable Studio Access to API Services ({err})`)
	end
	if Config.ICON_ATLAS == "" then
		local ok, img = pcall(function() return game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(16, 16) }) end)
		note(ok and img ~= nil, "встроенные значки можно рисовать", "File → Experience Settings → Security → Allow Mesh / Image APIs")
		if ok and img then pcall(img.Destroy, img) end
	end
	local max = game:GetService("Players").MaxPlayers
	note(max >= 8 and max <= 30, `игроков на сервере: {max}`, "рассчитано на 12–20: Creator Dashboard → Configurations → Places")
	note(workspace.StreamingEnabled, "подгрузка мира частями включена", "Workspace → StreamingEnabled")
	local okGround, baked, why = pcall(function() return require(shared.Game.Ground).baked() end)
	note(okGround and baked, "земля построена", `выполни require(game.ServerScriptService.Server.Bake)() ({if okGround then why or "пусто" else baked})`)

	------------------------------------------------------------ звуки, модели, картинки
	local jobs, names, temp = {}, {}, Instance.new("Folder") -- номер файла → где используется
	local function add(id: any, who: string, make)
		id = if type(id) == "number" then "rbxassetid://" .. id else id
		if not id or id == "" then return end
		if names[id] then
			if #names[id] < 3 and not table.find(names[id], who) then table.insert(names[id], who) end
			return
		end
		names[id] = { who }
		table.insert(jobs, { id = id, o = make(id) })
	end
	local function sound(id) local s = Instance.new("Sound") s.SoundId = id s.Parent = temp return s end
	local function picture(id) local d = Instance.new("Decal") d.Texture = id d.Parent = temp return d end
	for name, s in Sounds.list do
		for _, v in s.ids do add(if type(v) == "table" then v[1] else v, "звук " .. name, sound) end
	end
	local meshes = 0
	for _, root in { RS:FindFirstChild("Assets"), workspace:FindFirstChild("World") } do
		for _, p in root:GetDescendants() do
			if not p:IsA("MeshPart") then continue end
			local n = #jobs
			add(p.MeshId, "модель " .. p.Name, function() return p end)
			meshes += #jobs - n
			add(p.TextureID, "текстура " .. p.Name, picture)
		end
	end
	for name, id in require(shared.Models.Kit).TEX do add(id, "частицы " .. name, picture) end
	for _, id in string.split(Config.ICON_ATLAS, ",") do add(string.match(id, "%S+"), "значки", picture) end
	add(string.match(Config.MAP_IMAGE, "%S+"), "карта", picture)

	local state, left, t0 = {}, #jobs, os.clock()
	local at = 0
	for _ = 1, 12 do
		task.spawn(function()
			while at < #jobs do
				at += 1
				local j = jobs[at]
				local ok = pcall(ContentProvider.PreloadAsync, ContentProvider, { j.o }, function(id, status)
					-- у модели приходит ответ и на саму модель, и на её текстуру
					if id == j.id or state[j.id] == nil then state[j.id] = status.Name end
				end)
				if not ok then state[j.id] = "ошибка" end
				left -= 1
			end
		end)
	end
	local shown = 0
	while left > 0 and os.clock() - t0 < LIMIT do
		task.wait(0.25)
		local k = (1 - left / #jobs) // 0.25
		if k > shown then
			shown = k
			say(`файлы: {k * 25}%`)
		end
	end
	local fails, silent = 0, 0
	for _, j in jobs do
		local st = state[j.id]
		if st == "Success" then continue end
		if st == nil then silent += 1 else fails += 1 end
		if fails + silent <= 60 then note(false, `{j.id} ({table.concat(names[j.id], ", ")})`, if st then "нет доступа или удалён: " .. st else "не ответил") end
	end
	note(fails + silent == 0, `файлы Roblox доступны: {#jobs}`, `недоступно {fails}, не ответило {silent}`)
	temp:Destroy()
	shared:Destroy()

	------------------------------------------------------------ итог
	for _, t in good do say("✓ " .. t) end
	for _, t in bad do warn("[Check] ✗ " .. t) end
	local total = `Готово за {math.floor(os.clock() - t0 + 0.5)} с: в порядке {#good}, внимание {#bad}. Моделей {meshes}, всего файлов {#jobs}.`
	say(total)
	return total .. (if #bad > 0 then "\n✗ " .. table.concat(bad, "\n✗ ") else "")
end
