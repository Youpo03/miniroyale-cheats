--!nonstrict
--[[ Управление: клавиши, мышь, геймпад и кнопки на экране превращаются в действия ("attack", "skill1", "bag" …).
Input.on(действие, fn(нажато)) → отписка · isDown(действие) · press(действие, нажато) — для кнопок на экране · release() — отпустить всё сразу
Input.aim(дальность?, точно?) → x, z, враг? — куда направлен приём; «точно» — без притяжения к врагам (скачок). nil — героя нет.
  steer(dx, dz) — игрок целится пальцем на кнопке умения (направление в мире); steer() — снова само.
Input.ACTIONS — все действия по порядку: { id, name = {en, ru}, group = "fight"|"flask"|"window"|"other", keys = {обычные клавиши}, pad, window }
Input.keyName(действие) → "Q" | "ЛКМ" | nil · keys(действие) → {имена клавиш} · nice(имя клавиши) → подпись
  bind(действие, клавиша) → принято?, действие, у которого клавиша отобрана · capture(fn(имя|nil)) → отмена: следующая клавиша придёт сюда · reset()
Input.mode "kbm" | "touch" | "pad", Input.modeChanged(режим).
Настройка "keys" хранит только отличия от обычных: "skill1=Z;bag=B,I;ult=". Имена — как в Enum.KeyCode, цифры "1", кнопки мыши "M1"…"M3". ]]
local UserInput = game:GetService("UserInputService")
local Actions = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Signal = require(S.Core.Signal)
local WorldMap = require(S.Game.WorldMap)
local KC, UT = Enum.KeyCode, Enum.UserInputType
local sqrt, min, max = math.sqrt, math.min, math.max

local Input = { mode = "kbm", modeChanged = Signal.new() }

local function A(id, group, en, ru, keys, pad)
	return { id = id, name = { en = en, ru = ru }, group = group, keys = keys, pad = pad, window = if group == "window" then true else nil }
end
Input.ACTIONS = {
	A("attack", "fight", "Basic attack", "Основная атака", { "M1" }, KC.ButtonR2),
	A("skill1", "fight", "Skill 1", "Умение 1", { "Q" }, KC.ButtonL2),
	A("skill2", "fight", "Skill 2", "Умение 2", { "E" }, KC.ButtonR1),
	A("skill3", "fight", "Skill 3", "Умение 3", { "R" }, KC.ButtonL1),
	A("skill4", "fight", "Skill 4", "Умение 4", { "F" }, KC.ButtonY),
	A("skill5", "fight", "Skill 5", "Умение 5", { "C" }, KC.ButtonR3),
	A("ult", "fight", "Ultimate skill", "Высшее умение", { "X" }, KC.ButtonL3),
	A("dodge", "fight", "Dodge", "Уклонение", { "LeftShift" }, KC.ButtonB),
	A("flask1", "flask", "Flask 1", "Фляга 1", { "1" }, KC.DPadUp),
	A("flask2", "flask", "Flask 2", "Фляга 2", { "2" }, KC.DPadRight),
	A("flask3", "flask", "Flask 3", "Фляга 3", { "3" }, KC.DPadDown),
	A("flask4", "flask", "Flask 4", "Фляга 4", { "4" }, KC.DPadLeft),
	A("interact", "other", "Interact", "Взаимодействие", { "T" }, KC.ButtonX),
	A("names", "other", "Loot names", "Подписи добычи", { "LeftAlt" }),
	A("bag", "window", "Backpack", "Рюкзак", { "B", "I" }),
	A("skills", "window", "Skills", "Умения", { "K" }),
	A("tree", "window", "Passive tree", "Древо", { "P" }),
	A("craft", "window", "Crafting", "Ремесло", { "U" }),
	A("pets", "window", "Pets", "Питомцы", { "Y" }),
	A("quests", "window", "Quests", "Задания", { "J" }),
	A("map", "window", "Map", "Карта", { "M" }),
	A("party", "window", "Party", "Отряд", { "O" }),
	A("guild", "window", "Guild", "Гильдия", { "G" }),
	A("codex", "window", "Codex", "Летопись", { "L" }),
	A("settings", "window", "Settings", "Настройки", { "N" }),
	A("admin", "window", "Admin panel", "Панель владельца", { "F8" }),
}
local byId, held, subs = {}, {}, {}
for _, a in Input.ACTIONS do byId[a.id], held[a.id], subs[a.id] = a, {}, {} end
local keys, byKey, byPad = {}, {}, {} -- действие → клавиши; клавиша → действие; кнопка геймпада → действие
for _, a in Input.ACTIONS do if a.pad then byPad[a.pad.Name] = a.id end end
local active = {} -- зажатая клавиша или кнопка → действие, которое она держит
local cap -- ждём клавишу для окна настроек

---------------------------------------------------------------- имена клавиш
local DIGIT = { Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9" }
local CODE = {}
for name, d in DIGIT do CODE[d] = KC[name] end
local MOUSE = { M1 = UT.MouseButton1, M2 = UT.MouseButton2, M3 = UT.MouseButton3 }
local MNAME = { MouseButton1 = "M1", MouseButton2 = "M2", MouseButton3 = "M3" }
-- движение, меню игры и чат не отдаём
local BAN = { W = true, A = true, S = true, D = true, Up = true, Down = true, Left = true, Right = true, Escape = true, Slash = true, Unknown = true }
-- эти клавиши заняты обычными скриптами Roblox (камера, прыжок): перехватываем их раньше
local TAKEN = { I = true, O = true, Space = true, ButtonR3 = true }
local NICE = {
	M1 = { "LMB", "ЛКМ" }, M2 = { "RMB", "ПКМ" }, M3 = { "MMB", "СКМ" }, LeftShift = { "Shift", "Shift" }, RightShift = { "R Shift", "Пр. Shift" },
	LeftControl = { "Ctrl", "Ctrl" }, RightControl = { "R Ctrl", "Пр. Ctrl" }, LeftAlt = { "Alt", "Alt" }, RightAlt = { "R Alt", "Пр. Alt" },
	Space = { "Space", "Пробел" }, Return = { "Enter", "Enter" }, CapsLock = { "Caps", "Caps" }, Backspace = { "Backspace", "Backspace" },
	Backquote = { "`", "`" }, BackSlash = { "\\", "\\" }, Semicolon = { ";", ";" }, Quote = { "'", "'" }, Comma = { ",", "," }, Period = { ".", "." },
	LeftBracket = { "[", "[" }, RightBracket = { "]", "]" }, Minus = { "-", "-" }, Equals = { "=", "=" }, Insert = { "Ins", "Ins" }, Delete = { "Del", "Del" },
	PageUp = { "PgUp", "PgUp" }, PageDown = { "PgDn", "PgDn" },
}
local PAD = { ButtonR2 = "RT", ButtonL2 = "LT", ButtonR1 = "RB", ButtonL1 = "LB", ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonR3 = "R3", ButtonL3 = "L3", DPadUp = "↑", DPadRight = "→", DPadDown = "↓", DPadLeft = "←" }

local function codeOf(name: string): EnumItem?
	if MOUSE[name] then return MOUSE[name] end
	if CODE[name] then return CODE[name] end
	local ok, k = pcall(function() return (KC :: any)[name] end)
	return if ok then k else nil
end
--- Имя клавиши из ввода, перечисления или строки; nil — это не клавиша и не кнопка мыши.
local function nameOf(x: any): string?
	if type(x) == "string" then return if codeOf(x) then DIGIT[x] or x else nil end
	-- InputObject для typeof — обычный Instance
	if typeof(x) == "Instance" then x = if x.UserInputType == UT.Keyboard then x.KeyCode else x.UserInputType end
	if typeof(x) ~= "EnumItem" then return nil end
	if x.EnumType == UT then return MNAME[x.Name] end
	if x.EnumType ~= KC or PAD[x.Name] then return nil end
	return DIGIT[x.Name] or x.Name
end
--- Подпись клавиши для игрока.
function Input.nice(key: string): string
	local n = NICE[key]
	if n then return if Ctl.Loc.lang == "ru" then n[2] else n[1] end
	if string.match(key, "^%a$") then
		-- на другой раскладке (AZERTY) на этом месте может быть другая буква
		local ok, s = pcall(function() return UserInput:GetStringForKeyCode(codeOf(key) :: any) end)
		if ok and type(s) == "string" and string.match(s, "^%a$") then return string.upper(s) end
	end
	local pad = string.match(key, "^Keypad(.+)$")
	return if pad then "Num " .. (DIGIT[pad] or pad) else key
end

---------------------------------------------------------------- нажатия
local function fire(id: string, down: boolean)
	for _, fn in table.clone(subs[id]) do Ctl.guard("Input." .. id, fn, down) end
end
--- Герой в мире: только тогда работают действия.
local function ready(): boolean
	local St, F = Ctl.State, Ctl.Flow
	if not St or not St.char or not Ctl.player.Character then return false end
	return F == nil or F.state == nil or F.state == "play"
end
Input.ready = ready
local function typing(): boolean return UserInput:GetFocusedTextBox() ~= nil end

local function push(id: string, src: string)
	if not ready() then return end
	local h = held[id]
	local first = next(h) == nil
	h[src] = true
	if not first then return end
	fire(id, true)
	if id == "admin" and not (Ctl.State.boot and Ctl.State.boot.admin) then return end -- панель только для владельца
	if byId[id].window and Ctl.Win and Ctl.Win.toggle then Ctl.guard("Input." .. id, Ctl.Win.toggle, id) end
end
local function pull(id: string, src: string)
	local h = held[id]
	if not h[src] then return end
	h[src] = nil
	if next(h) == nil then fire(id, false) end
end
local function keyUp(key: string)
	local id = active[key]
	if not id then return end
	active[key] = nil
	pull(id, key)
end
--- Отпускает всё, что зажато: дальше нужно новое нажатие. Окно игры потеряно, открыто окно, гибель, перенос.
function Input.release()
	table.clear(active)
	for id, h in held do
		if next(h) ~= nil then
			table.clear(h)
			fire(id, false)
		end
	end
end
local screenT = 0 -- когда последний раз трогали кнопку на экране
local function releaseScreen() for id in held do pull(id, "screen") end end
--- Приём с кнопки на экране: курсор стоит на самой кнопке, поэтому целимся сами.
local function onScreen(): boolean
	if os.clock() - screenT < 0.3 then return true end
	for _, h in held do if h.screen then return true end end
	return false
end

function Input.on(id: string, fn): () -> ()
	local l = subs[id]
	assert(l, "нет такого действия: " .. tostring(id))
	table.insert(l, fn)
	return function()
		local i = table.find(l, fn)
		if i then table.remove(l, i) end
	end
end
function Input.isDown(id: string): boolean return held[id] ~= nil and next(held[id]) ~= nil end
--- Кнопка на экране: Touch и Hud.
function Input.press(id: string, down: boolean)
	if not byId[id] then return end
	screenT = os.clock()
	if down then push(id, "screen") end
	-- фляга — одно нажатие: отпускать её кнопка не обязана
	if not down or byId[id].group == "flask" then pull(id, "screen") end
end

---------------------------------------------------------------- раскладка
local function encode(): string
	local out = {}
	for _, a in Input.ACTIONS do
		local now = table.concat(keys[a.id], ",")
		if now ~= table.concat(a.keys, ",") then table.insert(out, a.id .. "=" .. now) end
	end
	return table.concat(out, ";")
end
-- клавиши, которые берут себе и скрипты Roblox, слушаем через ContextActionService с высоким приоритетом
local function taken(_, state, io)
	local key = if PAD[io.KeyCode.Name] then io.KeyCode.Name else nameOf(io) or ""
	if state ~= Enum.UserInputState.Begin then
		keyUp(key)
		return Enum.ContextActionResult.Pass
	end
	if cap and not PAD[key] then
		local fn = cap
		cap = nil
		fn(key)
		return Enum.ContextActionResult.Sink
	end
	local id = if PAD[key] then byPad[key] else byKey[key]
	if not id or typing() or not ready() or (PAD[key] and GuiService.SelectedObject) then return Enum.ContextActionResult.Pass end
	active[key] = id
	push(id, key)
	return Enum.ContextActionResult.Sink
end
local function rebuild()
	table.clear(byKey)
	-- сначала обычные клавиши, поверх — выбранные игроком: при споре побеждает выбор
	for pass = 1, 2 do
		for _, a in Input.ACTIONS do
			if (keys[a.id] == a.keys) == (pass == 1) then
				for _, k in keys[a.id] do byKey[k] = a.id end
			end
		end
	end
	for _, a in Input.ACTIONS do
		local own = {}
		for _, k in keys[a.id] do if byKey[k] == a.id then table.insert(own, k) end end
		if #own ~= #keys[a.id] then keys[a.id] = own end
	end
	local l = {}
	for k in TAKEN do if byKey[k] or byPad[k] then table.insert(l, codeOf(k)) end end
	Actions:UnbindAction("ShardfallKeys")
	if #l > 0 then Actions:BindActionAtPriority("ShardfallKeys", taken, false, Enum.ContextActionPriority.High.Value + 1, table.unpack(l)) end
end
local loaded
local function load()
	local s = Ctl.State and Ctl.State.setting("keys", "") or ""
	if type(s) ~= "string" then s = "" end
	if s == loaded then return end
	loaded = s
	for _, a in Input.ACTIONS do keys[a.id] = a.keys end
	for id, list in string.gmatch(s, "([%w_]+)=([^;]*)") do
		if byId[id] then
			local l = {}
			for _, k in string.split(list, ",") do if k ~= "" and not BAN[k] and codeOf(k) then table.insert(l, k) end end
			keys[id] = l
		end
	end
	rebuild()
end
function Input.keys(id: string): { string } return keys[id] or {} end
function Input.keyName(id: string, mode: string?): string?
	local a = byId[id]
	mode = mode or Input.mode
	if not a or mode == "touch" then return nil end
	if mode == "pad" then return a.pad and PAD[a.pad.Name] or nil end
	local k = keys[id] and keys[id][1]
	return k and Input.nice(k) or nil
end
--- Назначить клавишу. Она заменяет прежние у этого действия и отбирается у другого.
function Input.bind(id: string, key: any): (boolean, string?)
	local a, k = byId[id], nameOf(key)
	if not a or not k or BAN[k] then return false end
	local from = byKey[k]
	local old, oldFrom = keys[id], from and keys[from]
	if from and from ~= id then
		local l = table.clone(keys[from])
		table.remove(l, table.find(l, k))
		keys[from] = l
	end
	keys[id] = if #a.keys == 1 and a.keys[1] == k then a.keys else { k }
	local s = encode()
	if #s > 400 then
		keys[id] = old
		if from then keys[from] = oldFrom end
		return false
	end
	Input.release()
	loaded = s
	rebuild()
	if Ctl.State then Ctl.State.setSetting("keys", s) end
	return true, if from ~= id then from else nil
end
function Input.reset()
	Input.release()
	if Ctl.State then Ctl.State.setSetting("keys", "") end
	load()
end
--- Следующая нажатая клавиша придёт в fn (nil — Escape) и ничего не сделает. Возвращает отмену.
function Input.capture(fn): () -> ()
	cap = fn
	return function() if cap == fn then cap = nil end end
end

---------------------------------------------------------------- прицел
local terra = RaycastParams.new()
terra.FilterType = Enum.RaycastFilterType.Include
terra.IgnoreWater = true
local steerX, steerZ -- направление, заданное пальцем
function Input.steer(dx: number?, dz: number?)
	local l = if dx and dz then sqrt(dx * dx + dz * dz) else 0
	if l > 0.01 then steerX, steerZ = (dx :: number) / l, (dz :: number) / l else steerX, steerZ = nil, nil end
end
--- Точка земли под лучом курсора: рельеф, а в подземелье, на мосту и в воздухе — высота ног героя.
local function floorPoint(o: Vector3, d: Vector3, p: Vector3): (number, number)
	local feet = p.Y - 3
	local x, z
	if d.Y < -0.01 and o.Y > feet then
		local t = (feet - o.Y) / d.Y
		x, z = o.X + d.X * t, o.Z + d.Z * t
	end
	if not Ctl.player:GetAttribute("Dungeon") and not Workspace:GetAttribute("NoGround") then
		terra.FilterDescendantsInstances = { Workspace.Terrain }
		local hit = Workspace:Raycast(o, d * 600, terra)
		if hit then
			local q = hit.Position
			local h = if x and q.Y < feet - 1.5 then WorldMap.height(x, z) else nil
			if not h or math.abs(h - feet) > 2 then x, z = q.X, q.Z end
		end
	end
	if not x then
		local f = max(1e-3, sqrt(d.X * d.X + d.Z * d.Z))
		return p.X + d.X / f * 80, p.Z + d.Z / f * 80
	end
	local dx, dz = x - p.X, z - p.Z
	local l = sqrt(dx * dx + dz * dz)
	if l > 120 then return p.X + dx / l * 120, p.Z + dz / l * 120 end
	return x, z
end
-- видно ли врага от героя (стены подземелья): луч дорогой, ответ помним четверть секунды
local losT, losOk, losN = {}, {}, 0
local function seen(e): boolean
	local sees = Ctl.Hero.sees
	if not sees then return true end
	local now = os.clock()
	if (losT[e.id] or 0) < now then
		if losT[e.id] == nil then losN += 1 end
		if losN > 300 then
			table.clear(losT)
			losN = 1
		end
		losT[e.id], losOk[e.id] = now + 0.25, sees(e.x, e.z)
	end
	return losOk[e.id]
end
local mark -- цель, выбранная без курсора: за неё держимся, чтобы прицел не метался
--- Лучший враг вокруг: ближе и по пути движения. lx, lz — куда смотрим, k — насколько это важно.
local function choose(px: number, pz: number, range: number, lx: number, lz: number, k: number)
	local E = Ctl.Entities
	if not E then return nil end
	if not E.list then return E.near and (E.near(px, pz, range)) or nil end
	local best, bs = nil, math.huge
	for _, e in E.list do
		if e.team == 2 and (e.hp or 1) > 0 and not e.hidden and not (e.def and e.def.untargetable) then
			local dx, dz = e.x - px, e.z - pz
			local d = sqrt(dx * dx + dz * dz)
			local r = d - (e.radius or 1)
			if r < range then
				local s = (max(0, r) + 4) * (1 + k - k * (if d > 0.1 then (dx * lx + dz * lz) / d else 1))
				if e.id == mark then s *= 0.75 end
				if s < bs and seen(e) then best, bs = e, s end
			end
		end
	end
	mark = best and best.id
	return best
end
local function autoAim(root: BasePart, range: number, exact: boolean?)
	local p, look = root.Position, root.CFrame.LookVector
	local lx, lz, k = look.X, look.Z, 0.2
	local hum = Ctl.Hero.hum
	local m = hum and hum.MoveDirection or Vector3.zero
	if steerX then lx, lz, k = steerX, steerZ, 3 elseif m.X * m.X + m.Z * m.Z > 0.01 then lx, lz, k = m.X, m.Z, 0.5 end
	local l = max(1e-3, sqrt(lx * lx + lz * lz))
	lx, lz = lx / l, lz / l
	if not exact then
		local e = choose(p.X, p.Z, range, lx, lz, k)
		if e then return e.x, e.z, e end
	end
	local far = if exact or steerX then range else min(range, 18)
	return p.X + lx * far, p.Z + lz * far, nil
end
function Input.aim(range: number?, exact: boolean?): (number?, number?, any)
	local H = Ctl.Hero
	local root = H and H.root
	if not root or not root.Parent then return nil end
	if Input.mode ~= "kbm" or onScreen() then return autoAim(root, range or 60, exact) end
	local cam, m = Workspace.CurrentCamera, UserInput:GetMouseLocation()
	local ray = cam:ViewportPointToRay(m.X, m.Y)
	local E = Ctl.Entities
	if not exact and E and E.pick then
		local e = E.pick(ray)
		if e then return e.x, e.z, e end
	end
	local x, z = floorPoint(ray.Origin, ray.Direction, root.Position)
	if not exact and E and E.near and Ctl.State.setting("autoTarget", true) then
		local e = E.near(x, z, 4)
		if e then return e.x, e.z, e end
	end
	return x, z, nil
end

---------------------------------------------------------------- запуск и такты
local function detect()
	local p = UserInput.PreferredInput
	local m = if p == Enum.PreferredInput.Touch then "touch" elseif p == Enum.PreferredInput.Gamepad then "pad" else "kbm"
	if m == Input.mode then return end
	Input.mode = m
	Input.modeChanged:Fire(m)
end
local function isPad(io): boolean return string.sub(io.UserInputType.Name, 1, 7) == "Gamepad" end

function Input.init()
	load()
	if Ctl.State then
		Ctl.State.on("acc/settings/keys", load)
		Ctl.State.on("acc", load)
		Ctl.State.playing:Connect(function() Input.release() end)
	end
	detect()
	UserInput.InputBegan:Connect(function(io, processed)
		if isPad(io) then
			local k = io.KeyCode.Name
			if processed or TAKEN[k] or GuiService.SelectedObject then return end
			if k == "ButtonB" and Ctl.Win and Ctl.Win.any() then
				Ctl.Win.closeAll()
				return
			end
			local id = byPad[k]
			if id then
				active[k] = id
				push(id, k)
			end
			return
		end
		local key = nameOf(io)
		if not key then return end
		if cap then
			-- щелчок по самому окну не считаем выбором
			if TAKEN[key] and byKey[key] or key == "M1" and processed or BAN[key] and key ~= "Escape" then return end
			local fn = cap
			cap = nil
			fn(if key == "Escape" then nil else key)
			return
		end
		if processed or typing() then return end
		local id = byKey[key]
		if not id or TAKEN[key] then return end
		active[key] = id
		push(id, key)
	end)
	UserInput.InputEnded:Connect(function(io)
		local key = if isPad(io) then io.KeyCode.Name else nameOf(io)
		if key then keyUp(key) end
	end)
	UserInput.WindowFocusReleased:Connect(Input.release)
	UserInput.TextBoxFocused:Connect(function() Input.release() end)
	GuiService.MenuOpened:Connect(Input.release)
	UserInput:GetPropertyChangedSignal("PreferredInput"):Connect(detect)
	-- последний палец поднят — кнопки на экране точно отпущены
	local fingers = 0
	UserInput.TouchStarted:Connect(function() fingers += 1 end)
	UserInput.TouchEnded:Connect(function()
		fingers = max(0, fingers - 1)
		if fingers == 0 then task.defer(function() if fingers == 0 then releaseScreen() end end) end
	end)
	UserInput.WindowFocusReleased:Connect(function() fingers = 0 end)
end
function Input.start()
	if Ctl.Win and Ctl.Win.changed then
		Ctl.Win.changed:Connect(function() if Ctl.Win.any() then Input.release() end end)
	end
end

local hoverT = 0
function Input.step(dt: number)
	-- потерянное отпускание (переключение окон, системные меню): сверяемся с настоящим состоянием клавиш
	for key in active do
		local code = codeOf(key) :: any
		local down
		if MOUSE[key] then down = UserInput:IsMouseButtonPressed(code)
		elseif PAD[key] then
			down = false
			for _, g in UserInput:GetConnectedGamepads() do down = down or UserInput:IsGamepadButtonDown(g, code) end
		else down = UserInput:IsKeyDown(code) end
		if not down then keyUp(key) end
	end
	-- обводка того, в кого попадёт приём
	hoverT += dt
	if hoverT < 0.066 then return end
	hoverT = 0
	local E, H = Ctl.Entities, Ctl.Hero
	if not E or not E.outline then return end
	local id = nil
	if H and H.alive and ready() then
		local _, _, e = Input.aim()
		id = e and e.id or nil
	end
	E.outline(id)
end
function Input.slow() detect() end
return Input
