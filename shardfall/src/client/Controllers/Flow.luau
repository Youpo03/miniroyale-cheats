--!nonstrict
--[[ Вход в игру. Flow.state: "load" — грузимся, "title" — заставка и герои, "play" — герой в мире (только тогда открыт ввод); Flow.changed(state).
Flow.play(слот) → bool — войти героем, из любого состояния · Flow.menu() → bool — выйти из мира к выбору героя
Flow.go(окно, arg) — сменить окно заставки: title, chars, create · Flow.back() — шаг назад · Flow.heroes() → занятые слоты по порядку
Flow.podium(parent, {s, p, a, z}) → {frame, set(класс, внешность)} — герой на каменном круге · Flow.medal(parent, класс, размер, o) — знак класса
Flow.reward() → номер ждущей награды за вход или nil · Flow.dead — что сервер прислал о гибели, пока герой лежит
Окно заставки может задать w.main — действие по Enter и кнопке A, w.lock — «поверх открыт вопрос». ]]
local First = game:GetService("ReplicatedFirst"):WaitForChild("First")
local ContentProvider = game:GetService("ContentProvider")
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Parent.UI.Ui)
local Comp = require(script.Parent.Parent.UI.Comp)
local Doll = require(script.Parent.Parent.UI.Doll)
local S, Data, Loc, Net = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.Net
local Signal = require(S.Core.Signal)
local Kit = require(S.Models.Kit)
local WorldMap = require(S.Game.WorldMap)
local Screen, Logo = require(First:WaitForChild("Screen")), require(First:WaitForChild("Logo"))
local U, V2, V3, CF = UDim2.new, Vector2.new, Vector3.new, CFrame.new
local sin, cos, pi = math.sin, math.cos, math.pi
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Flow: any = { state = "load", changed = Signal.new(), dead = nil, screen = Screen }
local State = Ctl.State
local here, hereArg = "title", nil -- какое окно заставки открыто
local busy = false -- идёт вход в мир или выход из него
local booted, since, calm, offered = false, 0, 0, false
-- золотой вечер за заставкой, какое бы время ни было в мире
local MOOD = { clock = 17.6, haze = 1.6, glare = 0.5, rays = 0.12, sat = 0.08 }

local function set(state: string)
	if Flow.state == state then return end
	Flow.state = state
	Flow.changed:Fire(state)
end
local function mood(on: boolean)
	if Ctl.Audio then Ctl.Audio.music(if on then "title" else nil, "event") end
	if Ctl.World and Ctl.World.mood then Ctl.World.mood(if on then MOOD else nil, 0) end
	if Ctl.Hud then Ctl.Hud.show(not on) end
end
function Flow.heroes(): { string }
	local list = {}
	for slot in State.boot and State.boot.chars or {} do table.insert(list, slot) end
	table.sort(list, function(a, b) return tonumber(a) < tonumber(b) end)
	return list
end
function Flow.reward(): number?
	local a = State.acc and State.acc.login
	return if a and a.day < math.floor(Ctl.now()) // 86400 then a.n % #Data.Balance.LOGIN + 1 else nil
end

---------------------------------------------------------------- камера заставки: медленно плывёт вокруг Очага
local home = Data.places.hearth
local ground = WorldMap.height(home.x, home.z)
local time = 0
function Flow.view(t: number): CFrame
	local a, r = 0.42 + sin(t * 0.045) * 0.3, 63 + sin(t * 0.031 + 1) * 5
	return CFrame.lookAt(V3(home.x + sin(a) * r, ground + 21 + sin(t * 0.06) * 2.5, home.z + cos(a) * r), V3(home.x, ground + 15, home.z))
end
function Flow.step(dt: number)
	if not booted or Flow.state == "play" then return end
	time += dt
	if Ctl.Cam and Ctl.Cam.focus then Ctl.Cam.focus(Flow.view(time), { fov = 52, time = 0 })
	else Workspace.CurrentCamera.CFrame = Flow.view(time) end
end
-- мир подгружается кусками: ждём землю под точкой и пока не разойдётся очередь моделей, но не дольше sec
local function settle(at: Vector3, sec: number)
	local till = os.clock() + sec
	local skip = RaycastParams.new()
	skip.FilterDescendantsInstances = { Ctl.player.Character }
	while os.clock() < till do
		if Workspace:Raycast(at + V3(0, 6, 0), V3(0, -60, 0), skip) and ContentProvider.RequestQueueSize < 25 then return end
		task.wait(0.1)
	end
end

---------------------------------------------------------------- окна заставки
local function show(id: string, arg)
	here, hereArg = id, arg
	Screen.stage(if id == "title" then "title" else "room")
	Ctl.Win.open(id, arg)
end
local function title(id: string, arg)
	set("title")
	mood(true)
	show(id, arg)
end
function Flow.go(id: string, arg)
	if Flow.state ~= "title" or busy then return end
	here, hereArg = id, arg
	Screen.dip(0.13, function() if Flow.state == "title" and not busy then show(here, hereArg) end end)
end
function Flow.back()
	Flow.go(if here == "create" and #Flow.heroes() > 0 then "chars" else "title")
end

---------------------------------------------------------------- вход в мир и выход
local function brief(slot: string)
	local b = State.boot and State.boot.chars[slot]
	local c = b and Data.classes[b.class]
	if not c then return { en = "Setting out", ru = "В путь" }, nil, nil end
	return b.name, { en = `{c.name[1]} · level {b.lvl}`, ru = `{c.name[2]} · {b.lvl} уровень` }, c.color
end
function Flow.play(slot): boolean
	slot = tostring(slot)
	if busy or Flow.state == "play" then return false end
	busy = true
	local nm, sub, color = brief(slot)
	Screen.enter({ title = nm, sub = sub, color = color, label = { en = "Finding the way to the Hearth", ru = "Ищем дорогу к Очагу" } })
	Ctl.Win.closeAll()
	if State.boot and State.boot.playing then
		State.boot.playing = false
		State.menu()
	end
	local ok, why = State.play(slot)
	if not ok and why == "err_busy" and State.menu() then ok, why = State.play(slot) end
	if not ok then
		-- причину уже показала строка сообщения: возвращаемся к героям
		busy = false
		if not booted then return false end
		title("chars")
		Screen.open(0.4)
		return false
	end
	Screen.goal(0.6, { en = "Lighting the lanterns", ru = "Зажигаем фонари" })
	local till = os.clock() + 14
	local function body() return Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart") end
	while not body() and State.char and os.clock() < till do task.wait() end
	if not body() then
		busy = false
		set("play")
		Screen.fail({ en = "Your hero did not appear in the world. Nothing is lost: go back and try again.", ru = "Герой не появился в мире. Ничего не потеряно: вернись и попробуй ещё раз." }, { en = "Back to heroes", ru = "К героям" }, function() if not Flow.menu() then Screen.open(0.4) end end)
		return false
	end
	since, calm, offered = os.clock(), 0, false
	set("play")
	Screen.stage(nil)
	mood(false)
	if Ctl.Cam and Ctl.Cam.focus then
		Ctl.Cam.focus(nil, { time = 0 })
		Ctl.Cam.snap()
	end
	settle(body().Position, 6)
	Screen.open(0.8)
	busy = false
	return true
end
function Flow.menu(): boolean
	if busy or Flow.state ~= "play" then return false end
	busy = true
	if not State.menu() then -- в бою не выйти: сервер уже сказал почему
		busy = false
		return false
	end
	Flow.dead = nil
	Screen.enter({ title = { en = "Back to the Hearth", ru = "Назад к Очагу" }, label = { en = "Writing down your deeds", ru = "Записываем подвиги" } })
	busy = false
	title("chars")
	settle(V3(home.x, ground, home.z), 2)
	Screen.open(0.6)
	return true
end
function Flow.start()
	Screen.goal(0.5, { en = "Reading your chronicle", ru = "Читаем твою летопись" })
	while not State.boot do
		local late = task.delay(8, Screen.note, { en = "The server is taking its time. Hold on a little longer.", ru = "Сервер отвечает дольше обычного. Подожди ещё немного." })
		local r = State.load()
		task.cancel(late)
		Screen.note(nil)
		if r then break end
		local again = false
		Screen.fail({ en = "Could not reach the server. Your progress is safe, check the connection and try again.", ru = "Не получилось связаться с сервером. Прогресс цел: проверь соединение и попробуй ещё раз." }, { en = "Try again", ru = "Попробовать снова" }, function() again = true end)
		while not again do task.wait(0.1) end
	end
	Screen.setLang(Loc.lang)
	booted = true
	if busy or Flow.state ~= "load" then return end
	Screen.goal(0.8, { en = "Stoking the Hearth", ru = "Раздуваем Очаг" })
	settle(V3(home.x, ground, home.z), 5)
	if busy or Flow.state ~= "load" then return end
	title("title")
	Screen.open(1.1)
end

---------------------------------------------------------------- герой на каменном круге
local function dark(c, k: number) return Color3.fromHex(c):Lerp(Color3.fromHex("0a0c13"), k) end
Flow.shade = dark
function Flow.medal(parent, class: string, n: number, o)
	local c = Data.classes[class]
	local p = if o then table.clone(o) else {}
	p.s, p.bg, p.corner, p.stroke = U(0, n, 0, n), "ffffff", n, { c.color, 1.5, 0.2 }
	local f = Ui.frame(parent, p)
	Ui.grad(f, { dark(c.color, 0.45), dark(c.color, 0.86) }, 90)
	Comp.icon(f, c.icon, { size = math.floor(n * 0.64), color = c.color, a = "c" })
	return f
end
local function plinth(color: string)
	local m = Instance.new("Model")
	local stone, neon = Enum.Material.Slate, Enum.Material.Neon
	local function disc(r: number, top: number, h: number, c, mat) return Kit.part(m, V3(h, r * 2, r * 2), CF(0, top - h / 2, 0) * CFrame.Angles(0, 0, pi / 2), c, mat, { shape = "Cylinder", shadow = false }) end
	disc(3.75, -0.62, 0.6, "20232e", stone)
	disc(3.3, -0.3, 0.4, "343949", stone)
	disc(3.02, 0, 0.34, "4b5164", stone)
	disc(2.72, 0.012, 0.02, color, neon)
	disc(2.58, 0.02, 0.02, "2f3443", stone)
	disc(1.72, 0.028, 0.02, color, neon)
	disc(1.64, 0.036, 0.02, "3d4356", stone)
	-- осколки, проросшие по краю круга
	local bits = {}
	for i, q in { { 2.5, 0.34, 1.5 }, { 2.05, 0.24, 0.95 }, { 3.0, 0.2, 0.75 }, { -2.55, 0.3, 1.25 }, { -2.1, 0.2, 0.8 }, { -3.05, 0.22, 0.9 }, { 0.75, 0.2, 0.6 }, { -0.6, 0.24, 0.85 } } do
		local at = CFrame.Angles(0, q[1], 0) * CF(0, -0.12, 3.05) * CFrame.Angles(0.16 + (i % 3) * 0.1, i, 0)
		Logo.half(bits, m, q[2] * 1.3, q[3], at, color, dark(color, 0.35):ToHex(), Enum.Material.SmoothPlastic)
	end
	for _, q in bits do q[1].CFrame = q[2] end
	return m
end
function Flow.podium(parent, o)
	local f = Ui.frame(parent, { s = o.s, p = o.p, a = o.a, z = o.z })
	local halo = Logo.glow(f, { s = U(1.05, 0, 0.95, 0), p = U(0.5, 0, 0.47, 0), color = "ffffff", tr = 0.55, z = 1 })
	local mark = Ui.frame(f, { s = U(1, 0, 1, 0), z = 1 })
	local base = Comp.stage(f, { s = U(1, 0, 1, 0), z = 2 })
	local high, far, fov = 2.25, 15.4, 31
	local target = V3(0, high, 0)
	local api: any = { frame = f }
	function api.set(class: string, look)
		local c = Data.classes[class].color
		halo.BackgroundColor3 = Color3.fromHex(c)
		Ui.clear(mark)
		Comp.icon(mark, Data.classes[class].icon, { size = math.floor(o.mark or 420), color = c, a = V2(0.5, 0.5), p = U(0.5, 0, 0.42, 0), alpha = 0.93 })
		base.set(plinth(c), { target = target, pos = target + V3(0, 0.9, -far), fov = fov })
		if api.doll then api.doll.set(look or { c = class })
		else api.doll = Doll.new(f, { s = U(1, 0, 1, 0), z = 3, look = look or { c = class }, class = class, fov = fov, far = far, high = high }) end
	end
	return api
end

---------------------------------------------------------------- гибель, возвращение, награда
local function lie(r)
	r.at = Ctl.now()
	Flow.dead = r
	Ctl.Win.closeAll()
	task.delay(1.3, function() if Flow.dead == r and not Ctl.Win.any() then Ctl.Win.open("death", r) end end)
end
local function town(): boolean
	local c = Ctl.player.Character
	local p = c and c.PrimaryPart and c.PrimaryPart.Position
	return p ~= nil and (V2(p.X, p.Z) - V2(home.x, home.z)).Magnitude < 150
end
function Flow.slow()
	if busy then return end
	if Flow.state == "title" then
		if not Ctl.Win.any() then show(here, hereArg) end
		return
	end
	if Flow.state ~= "play" then return end
	local d = Flow.dead
	if d then
		if Ctl.now() - d.at > 2 and not Ctl.Win.any() then Ctl.Win.open("death", d) end
		return
	end
	-- награда ждёт спокойной минуты в городе; новичка сперва не отвлекаем
	if offered or not State.acc or not Flow.reward() then return end
	calm = if town() and not Ctl.Win.any() then calm + 0.1 else 0
	if calm > 4 and os.clock() - since > (if (State.acc.played or 0) < 600 then 240 else 6) then
		offered = true
		Ctl.Win.open("login")
	end
end
function Flow.init()
	if Ctl.Hud then Ctl.Hud.show(false) end
	Loc.changed:Connect(function(lang) Screen.setLang(lang) end)
	Net.on("Dead", lie)
	Net.on("Alive", function()
		Flow.dead = nil
		Ctl.Win.close("death")
	end)
	Net.on("DgBack", function(q)
		local d = Data.dungeons[q.id]
		if not d or not Ctl.Toast then return end
		local df = Data.Balance.DIFFICULTY[q.diff or 1]
		task.wait(1.5)
		Ctl.Toast.ask("dgback", L(`Your party's run is still open: <b>{Loc.t(d.name)}</b>, {Loc.t(df.name)}. Go back in?`, `Твой поход ещё не закончен: <b>{Loc.t(d.name)}</b>, {Loc.t(df.name)}. Вернуться?`), { icon = "event_boss", yes = L("Go back", "Вернуться"), no = L("Not now", "Не сейчас"), time = 40 }, function(yes) if yes then Ctl.ask("Dungeon.back") end end)
	end)
	UserInput.InputBegan:Connect(function(i)
		local k = i.KeyCode
		local ok = k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter or k == Enum.KeyCode.ButtonA
		local space = k == Enum.KeyCode.Space
		if busy or not (ok or space or k == Enum.KeyCode.ButtonB) or Ui.typing() then return end
		local w = Ctl.Win.top
		if not w or w.lock then return end
		if Flow.state == "title" and w.id == here then
			if k == Enum.KeyCode.ButtonB then Flow.back() elseif ok and w.main then w.main() end
		elseif w.id == "death" and (ok or space) and w.main then w.main() end
	end)
end
return Flow
