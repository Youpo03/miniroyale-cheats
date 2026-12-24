--!nonstrict
--[[ Звук и музыка клиента. Имена — из Data/Sounds.
Audio.ui("click") · Audio.play("hit_flesh", точка|деталь|модель|nil, {vol, pitch, fade, loop}) → handle · Audio.stop(handle, fade)
Audio.music(ключ|nil, "region"|"dungeon"|"boss"|"event") · Audio.ambience(ключ|nil) · Audio.duck(сек) · Audio.preload({имена}) ]]
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Sounds = require(Ctl.Shared.Data.Sounds)
local Rng = require(Ctl.Shared.Core.Rng)

local Audio = {
	MAX = 32, -- одновременно звучащих
	LAYERS = { "event", "boss", "dungeon", "region" }, -- от старшего к младшему
	defaults = { master = 1, music = 0.6, sfx = 0.8, ui = 0.7, ambient = 0.6 }, -- настройки, если игрок не менял
}
local XFADE, XAMB, LOAD_WAIT = 2.2, 3, 4
local rng = Rng.new(math.floor(os.clock() * 1000) + 17)
local clock, duckT, duckK = 0, 0, 1
local voices, pool, last, lastId, warned = {}, {}, {}, {}, {}
local layers, groups = {}, {}
local musicV, ambV, ambKey, home

---------------------------------------------------------------- группы и громкость
local function group(name: string, parent: Instance)
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Parent = parent
	return g
end
local function setup()
	if home then return end
	home = Instance.new("Folder")
	home.Name = "ShardfallAudio"
	home.Parent = SoundService
	groups.master = group("Master", home)
	for _, n in { "music", "sfx", "ui", "ambient" } do groups[n] = group(n, groups.master) end
	Audio.volumes()
end
local function setting(key: string): number
	local v = Ctl.State and Ctl.State.setting(key, Audio.defaults[key]) or Audio.defaults[key]
	return math.clamp(tonumber(v) or Audio.defaults[key], 0, 1)
end
--- Перечитать настройки громкости.
function Audio.volumes()
	if not groups.master then return end
	for name, g in groups do
		g.Volume = setting(name) * ((name == "music" or name == "ambient") and duckK or 1)
	end
end
--- Приглушить музыку и фон на sec секунд (важная реплика, редкая добыча).
function Audio.duck(sec: number) duckT = math.max(duckT, sec or 1) end

---------------------------------------------------------------- голоса
--- Где «уши»: у героя, а без него — у камеры.
local function ear(): Vector3?
	local char = Ctl.player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then return root.Position, root end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position or nil
end
local function where(at): Vector3?
	if typeof(at) == "Vector3" then return at end
	if typeof(at) ~= "Instance" or not at.Parent then return nil end
	if at:IsA("BasePart") then return at.Position end
	if at:IsA("Model") then return at:GetPivot().Position end
	if at:IsA("Attachment") then return at.WorldPosition end
	return nil
end
local function release(v)
	if not v.alive then return end
	v.alive = false
	local i = table.find(voices, v)
	if i then table.remove(voices, i) end
	if v.conn then v.conn:Disconnect() end
	v.slot.snd:Stop()
	v.slot.snd.Parent = home
	table.insert(pool, v.slot)
end
local function slotGet()
	local s = table.remove(pool)
	if s then return s end
	local part = Instance.new("Part")
	part.Name = "Snd"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Parent = Ctl.folder("Sound")
	return { part = part, snd = Instance.new("Sound") }
end
--- Освободить место под новый голос: уходит самый незначительный и старый. false — новый не нужен.
local function room(pr: number): boolean
	if #voices < Audio.MAX then return true end
	local worst
	for _, v in voices do
		if not worst or v.pr < worst.pr or v.pr == worst.pr and v.born < worst.born then worst = v end
	end
	if worst.pr > pr then return false end
	release(worst)
	return true
end
local function entry(name: string)
	local e, real = Sounds.get(name)
	if not e and not warned[name] then
		warned[name] = true
		warn("нет звука: " .. tostring(name))
	end
	return e, real
end
local function variant(e, name: string)
	local n = #e.ids
	local i = n > 1 and rng:int(1, n) or 1
	if n > 1 and lastId[name] == i then i = i % n + 1 end
	lastId[name] = i
	local v = e.ids[i]
	if type(v) == "table" then return v[1], v.from or 0, v.len, v.k or 1 end
	return v, 0, nil, 1
end

--- Проиграть звук. at — точка, деталь или модель (3D, за деталью следит) либо nil (в уши).
--- o.vol и o.pitch — множители, o.fade — нарастание (сек), o.loop. Возвращает handle или nil (далеко, рано, занято).
function Audio.play(name: string, at, o)
	local e, real = entry(name)
	if not e then return nil end
	setup()
	o = o or {}
	local free = e.bus == "music" or e.bus == "ambient" -- музыку и фон не ограничиваем
	if e.cd and last[real] and clock - last[real] < e.cd then return nil end
	if not free then
		local n = 0
		for _, v in voices do if v.name == real then n += 1 end end
		if n >= e.max then return nil end
	end
	local pos = at ~= nil and where(at) or nil
	if at ~= nil and not pos then return nil end
	local dist = e.dist or 80
	local pr = e.pr or 30
	if pos then
		local me = ear()
		if me then
			local d = (pos - me).Magnitude
			if d > dist * 1.05 then return nil end
			pr -= d / dist * 8 -- дальние уступают ближним
		end
	end
	if not room(pr) then return nil end
	local id, from, len, k = variant(e, real)
	local slot = slotGet()
	local snd = slot.snd
	local speed = (e.pitch and rng:float(e.pitch[1], e.pitch[2]) or 1) * (o.pitch or 1)
	local v = {
		alive = true, name = real, slot = slot, pr = pr, born = clock, t = 0, from = from, speed = speed,
		vol = e.vol * k * (o.vol or 1), loop = if o.loop ~= nil then o.loop else e.loop == true,
		len = len and len / speed, fadeIn = o.fade, follow = typeof(at) == "Instance" and at or nil,
	}
	local ok = pcall(function()
		snd.Name = real
		snd.SoundId = type(id) == "number" and "rbxassetid://" .. id or id
		snd.SoundGroup = groups[e.bus or "sfx"]
		snd.Looped = v.loop
		snd.PlaybackSpeed = speed
		snd.Volume = v.fadeIn and 0 or v.vol
		if pos then
			snd.RollOffMode = Enum.RollOffMode.InverseTapered
			snd.RollOffMinDistance = math.max(6, dist * 0.18)
			snd.RollOffMaxDistance = dist
			slot.part.CFrame = CFrame.new(pos)
			snd.Parent = slot.part
		else
			snd.Parent = home
		end
		v.conn = snd.Ended:Connect(function() if not v.loop then release(v) end end)
		snd.TimePosition = from
		snd:Play()
	end)
	table.insert(voices, v)
	if not ok then
		release(v)
		return nil
	end
	last[real] = clock
	return v
end
--- Звук интерфейса.
function Audio.ui(name: string) return Audio.play(name) end
--- Остановить: сразу или с угасанием fade секунд. Повторный и пустой handle безопасен.
function Audio.stop(h, fade: number?)
	if type(h) ~= "table" or not h.alive then return end
	if not fade or fade <= 0 then
		release(h)
		return
	end
	if not h.stopAt then h.stopAt, h.fadeOut = h.t, fade end
end

---------------------------------------------------------------- музыка и фон
local function wanted(): string?
	for _, l in Audio.LAYERS do
		if layers[l] then return layers[l], l end
	end
	return nil
end
local function retune()
	local key = wanted()
	if musicV and musicV.alive and not musicV.stopAt and musicV.name == key then return end
	Audio.stop(musicV, XFADE)
	musicV = key and Audio.play(key, nil, { fade = if Sounds.list[key] and Sounds.list[key].loop then XFADE else 0.2 }) or nil
end
--- Музыка слоя: звучит самый старший занятый слой. nil освобождает слой. Незацикленные (victory, defeat) сами освобождают слой.
function Audio.music(key: string?, layer: string?)
	layer = layer or "region"
	if not table.find(Audio.LAYERS, layer) then layer = "region" end
	if key and not entry(key) then key = nil end
	layers[layer] = key
	retune()
end
--- Фоновая петля: «forest» или «amb_forest»; nil — тишина.
function Audio.ambience(key: string?)
	if key and string.sub(key, 1, 4) ~= "amb_" and Sounds.list["amb_" .. key] then key = "amb_" .. key end
	if key == ambKey and (not key or ambV and ambV.alive) then return end
	Audio.stop(ambV, XAMB)
	ambKey = key
	ambV = key and Audio.play(key, nil, { fade = XAMB, loop = true }) or nil
end
--- Заранее загрузить звуки по именам (в фоне).
function Audio.preload(list)
	local tmp = {}
	for _, name in list do
		local e = entry(name)
		if e then
			for _, v in e.ids do
				local id = type(v) == "table" and v[1] or v
				local s = Instance.new("Sound")
				s.SoundId = type(id) == "number" and "rbxassetid://" .. id or id
				table.insert(tmp, s)
			end
		end
	end
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, tmp)
		for _, s in tmp do s:Destroy() end
	end)
end
--- Сколько голосов звучит (для отладки и проверок).
function Audio.count(): number return #voices end
--- Что сейчас на музыке и фоне.
function Audio.current() return musicV and musicV.alive and musicV.name or nil, ambV and ambV.alive and ambV.name or nil end

---------------------------------------------------------------- цикл
function Audio.step(dt: number)
	clock += dt
	for i = #voices, 1, -1 do
		local v = voices[i]
		if not v then continue end
		local snd = v.slot.snd
		if not snd.IsLoaded then
			-- не загрузился — тихо убираем
			if clock - v.born > LOAD_WAIT then release(v) end
			continue
		end
		if v.t == 0 and v.from > 0 then snd.TimePosition = v.from end
		v.t += dt
		if v.follow then
			local p = where(v.follow)
			if p then v.slot.part.CFrame = CFrame.new(p) elseif v.loop then release(v) continue end
		end
		local g = 1
		if v.fadeIn and v.fadeIn > 0 then g = math.min(1, v.t / v.fadeIn) end
		if v.stopAt then
			local k = 1 - (v.t - v.stopAt) / v.fadeOut
			if k <= 0 then release(v) continue end
			g *= k
		end
		if v.len and not v.loop then
			local rest = v.len - v.t
			if rest <= 0 then release(v) continue end
			g *= math.min(1, rest / 0.12) -- мягкий обрез
		elseif not v.loop and snd.TimeLength > 0 and v.t > (snd.TimeLength - v.from) / v.speed + 0.3 then
			release(v)
			continue
		end
		snd.Volume = v.vol * g
	end
	-- отыгравшая разовая музыка освобождает слой
	if musicV and not musicV.alive then
		local key, l = wanted()
		if key == musicV.name and not Sounds.list[key].loop then layers[l] = nil end
		musicV = nil
		retune()
	end
	local want = 1
	if duckT > 0 then duckT, want = duckT - dt, 0.3 end
	if duckK ~= want then
		duckK = if want < duckK then math.max(want, duckK - dt * 4) else math.min(want, duckK + dt * 0.8)
		Audio.volumes()
	end
end
local ears
function Audio.slow()
	Audio.volumes()
	-- слушаем от героя, а не от далёкой камеры
	local _, root = ear()
	if root ~= ears then
		ears = root
		if root then
			SoundService:SetListener(Enum.ListenerType.ObjectPosition, root)
		else
			SoundService:SetListener(Enum.ListenerType.Camera)
		end
	end
end
function Audio.init() setup() end
function Audio.start()
	Audio.preload({ "hover", "click", "open", "close", "tab", "error", "coin", "pick", "gold", "hit_flesh", "swing_sword", "crit" })
end
return Audio
