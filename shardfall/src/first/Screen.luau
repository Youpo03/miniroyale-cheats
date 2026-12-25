--!nonstrict
--[[ Экран загрузки, занавес входа в мир и заставка за окнами выбора героя. Работает до остального клиента; дальше им управляет Controllers/Flow.
Screen.load() — экран загрузки сразу · goal(0..1, {en,ru}) — ход (только вперёд) и подпись · note({en,ru}|nil) — строка под полосой
fail({en,ru}, {en,ru} кнопка, fn) — ошибка с кнопкой · enter{title, sub} — занавес: закрывается и ждёт темноты · open(сек) — открыть вид
stage("title"|"room"|"death"|nil, сразу?) — подложка поверх живого мира: знак игры и осколки, полумрак для выбора героя, багровый край при гибели
dip(сек, fn) — короткое затемнение между видами, fn в темноте · setLang("ru"|"en") · Screen.veiled — вид закрыт ]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")
local Logo = require(script.Parent:WaitForChild("Logo"))
local new, C, U, V2 = Logo.new, Color3.fromHex, UDim2.new, Vector2.new
local clamp, min, max, exp, floor = math.clamp, math.min, math.max, math.exp, math.floor

local player = Players.LocalPlayer
-- те же языки, что в Core/Loc: он ещё не загружен
local CYR = { ru = true, uk = true, be = true, kk = true, ky = true, uz = true, tg = true, hy = true, az = true }
local Screen = { lang = if CYR[string.lower(string.sub(player.LocaleId, 1, 2))] then "ru" else "en", veiled = false }
local function face(name: string, w, italic: boolean?) return Font.new("rbxasset://fonts/families/" .. name .. ".json", w, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal) end
local TITLE, HEAD, LORE = face("Merriweather", Enum.FontWeight.Heavy), face("Merriweather", Enum.FontWeight.Bold), face("Merriweather", Enum.FontWeight.Regular, true)
local BODY, BOLD = face("GothamSSm", Enum.FontWeight.Medium), face("GothamSSm", Enum.FontWeight.Bold)

local TAG = { en = "THE HEART OF THE WORLD IS BROKEN", ru = "СЕРДЦЕ МИРА РАЗБИТО" }
local TIPS = {
	{ en = "The Hearth in Lasthearth needs no wood. Nobody knows why, and nobody wants to check.", ru = "Огню Последнего Очага не нужны дрова. Почему — никто не знает, а проверять боятся." },
	{ en = "A red mark on the ground is a promise. Leave before it is kept.", ru = "Красная метка на земле — это обещание. Уйди раньше, чем его выполнят." },
	{ en = "Gems in different items wake resonances. Look for recipes in the Codex.", ru = "Самоцветы в разных вещах пробуждают резонансы. Рецепты ищи в Летописи." },
	{ en = "Flasks refill in battle. Do not save them, fight.", ru = "Фляги наполняются в бою. Не береги их — дерись." },
	{ en = "A dodge ignores everything for a moment. Even bosses.", ru = "В миг уклонения тебя не достанет никто. Даже босс." },
	{ en = "Orsin teaches skills, Borin improves weapons, Lyra combines gems. Fennick just likes explosions.", ru = "Орсин учит умениям, Борин улучшает оружие, Лира объединяет камни. А Фенник просто любит взрывы." },
	{ en = "Runes change how a skill works, not only its numbers. Try the strange ones.", ru = "Руны меняют само умение, а не только числа. Пробуй странные." },
	{ en = "Waypoints remember you. Touch each one: the way back will be short.", ru = "Путевые камни помнят тебя. Коснись каждого — дорога назад будет короткой." },
	{ en = "The bearers of the Shards always stand up again. That is what worries the enemy.", ru = "Осколконосцы всегда встают снова. Именно это и пугает врагов." },
	{ en = "Elite monsters wear their traits above their heads. Read before you hit.", ru = "Над элитным врагом написаны его черты. Сначала прочти, потом бей." },
	{ en = "Four resistances matter more than one more point of damage. Check them before a new land.", ru = "Сопротивления важнее лишней единицы урона. Проверь их перед новыми землями." },
	{ en = "Griznak keeps what you lost. He says it is a service. He says it with a very honest face.", ru = "Гризнак хранит то, что ты теряешь. Говорит, что это услуга. С очень честным лицом." },
	{ en = "A party gets more loot, not less: everyone sees their own.", ru = "В отряде добычи не меньше: каждый видит свою." },
	{ en = "The Tree has more than eight hundred stars. You will not take them all, and that is the point.", ru = "В Древе больше восьмисот звёзд. Все не взять — в этом и смысл." },
}
local function tr(t): string return if type(t) == "table" then t[Screen.lang] or t.en else t or "" end

---------------------------------------------------------------- масштаб и размеры
local BIG = { heart = 250, hy = 0.18, word = 104, wy = 0.375, tag = 16, ty = 0.462, tipY = 0.7, tipW = 780, tip = 19, barY = 0.875, barW = 560, small = 14, rain = 30, big = 46 }
local SMALL = { heart = 128, hy = 0.17, word = 58, wy = 0.39, tag = 12, ty = 0.5, tipY = 0.7, tipW = 640, tip = 15, barY = 0.875, barW = 440, small = 13, rain = 16, big = 30 }
local scale, compact, L = 1, false, BIG
local function measure()
	local cam = Workspace.CurrentCamera
	local v = cam and cam.ViewportSize or V2(1600, 900)
	if v.X < 2 then v = V2(1600, 900) end
	compact = v.Y < 620 or v.X < 1000
	L = if compact then SMALL else BIG
	scale = if compact then clamp(min(v.X / 880, v.Y / 480), 0.55, 1) else clamp(min(v.X / 1600, v.Y / 900), 0.7, 2.4)
end
local function layer(name: string, order: number)
	local g = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = name, DisplayOrder = order, ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local root = new("Frame", g, { Name = "Root", Size = U(1 / scale, 0, 1 / scale, 0), BackgroundTransparency = 1 })
	new("UIScale", root, { Scale = scale })
	return g, root
end
local function text(parent, t: string, o)
	return new("TextLabel", parent, { Text = t, FontFace = o.font or BODY, TextSize = o.size, TextColor3 = C(o.color or "ece6d8"), Size = o.s or U(1, 0, 0, o.size * 1.4), Position = o.p, AnchorPoint = o.a or V2(0.5, 0.5), BackgroundTransparency = 1, TextWrapped = o.wrap or false, TextTransparency = o.tr or 0, ZIndex = o.z or 1, LineHeight = o.line or 1, TextXAlignment = o.x or Enum.TextXAlignment.Center })
end
local function box(parent, s, p, a, color: string, trn: number?, z: number?)
	return new("Frame", parent, { Size = s, Position = p, AnchorPoint = a, BackgroundColor3 = C(color), BackgroundTransparency = trn or 0, BorderSizePixel = 0, ZIndex = z or 1 })
end
--- Подпись вразрядку между двумя тонкими линиями.
local function tagline(root, y: number, keep)
	local t = string.gsub(tr(TAG), utf8.charpattern, "%0 ")
	local lb = text(root, t, { size = L.tag, font = BOLD, color = "e8c98e", p = U(0.5, 0, y, 0), z = 6 })
	new("UIStroke", lb, { Color = C("0a0806"), Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
	local w = L.word * 3.9
	for _, side in { -1, 1 } do
		local ln = box(root, U(0, w, 0, 2), U(0.5, 0, y, -L.tag * 1.35), V2(if side < 0 then 1 else 0, 0.5), "e8bf78", 0, 6)
		new("UIGradient", ln, { Transparency = Logo.fades(if side < 0 then { { 0, 1 }, { 1, 0.25 } } else { { 0, 0.25 }, { 1, 1 } }) })
		keep(ln, "BackgroundTransparency")
	end
	local gem = box(root, U(0, 9, 0, 9), U(0.5, 0, y, -L.tag * 1.35), V2(0.5, 0.5), "ffe2a4", 0, 7)
	gem.Rotation = 45
	keep(gem, "BackgroundTransparency")
	keep(lb, "TextTransparency")
	return lb
end

---------------------------------------------------------------- занавес
local time = 0
local veil -- { gui, root, items = {{что, свойство, обычная прозрачность}}, a = непрозрачность, to, rate, … }
local shown, goal, goalT, label, hint, failure = 0, 0, 0, nil, nil, nil
local function keep(inst, prop: string) table.insert(veil.items, { inst, prop, inst[prop] }) end
local function paint(a: number) for _, q in veil.items do q[1][q[2]] = 1 - (1 - q[3]) * a end end
local tipN = Random.new(os.time()):NextInteger(1, #TIPS)
local function sky(root)
	local bg = box(root, U(1, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), "ffffff", 0, 1)
	new("UIGradient", bg, { Rotation = 90, Color = Logo.colors({ { 0, "05060c" }, { 0.45, "120e24" }, { 0.8, "1b1220" }, { 1, "2a1712" } }) })
	bg.Active = true
	keep(bg, "BackgroundTransparency")
	keep(Logo.glow(root, { s = U(0.95, 0, 1.15, 0), p = U(0.5, 0, 0.24, 0), color = "6a46c8", tr = 0.5, z = 2 }), "BackgroundTransparency")
	keep(Logo.glow(root, { s = U(1.3, 0, 0.75, 0), p = U(0.5, 0, 1.04, 0), color = "d9782c", tr = 0.55, z = 2 }), "BackgroundTransparency")
	local rng = Random.new(3)
	for _ = 1, if compact then 45 else 90 do
		local s = if rng:NextNumber() < 0.18 then 3 else 2
		keep(box(root, U(0, s, 0, s), U(rng:NextNumber(), 0, rng:NextNumber() ^ 1.6 * 0.9, 0), V2(0, 0), if rng:NextNumber() < 0.3 then "d8c8ff" else "fff4dc", rng:NextNumber(0.35, 0.88), 2), "BackgroundTransparency")
	end
end
local function drawTip(root)
	local w = min(L.tipW, Workspace.CurrentCamera.ViewportSize.X / scale - 60)
	local h = box(root, U(0, 0, 0, 0), U(0.5, 0, L.tipY, -L.tip * 2.1), V2(0.5, 0.5), "ffffff", 1, 5)
	keep(text(h, if Screen.lang == "ru" then "Совет" else "Tip", { size = L.small, font = HEAD, color = "c9a064", s = U(0, 200, 0, 20), p = U(0.5, 0, 0.5, 0) }), "TextTransparency")
	for _, side in { -1, 1 } do
		local d = box(h, U(0, 5, 0, 5), U(0.5, side * (L.small * 2.6 + 8), 0.5, 0), V2(0.5, 0.5), "c9a064", 0.2)
		d.Rotation = 45
		keep(d, "BackgroundTransparency")
	end
	veil.tip = text(root, tr(TIPS[tipN]), { size = L.tip, font = LORE, color = "ded6e6", s = U(0, w, 0, L.tip * 3.2), p = U(0.5, 0, L.tipY, L.tip * 0.6), wrap = true, line = 1.15, z = 5 })
	keep(veil.tip, "TextTransparency")
end
local function drawBar(root)
	local tl = box(root, U(0, L.barW, 0, 6), U(0.5, 0, L.barY, 0), V2(0.5, 0.5), "07070c", 0.15, 5)
	new("UICorner", tl, { CornerRadius = UDim.new(0, 3) })
	keep(new("UIStroke", tl, { Color = C("73552f"), Thickness = 1, Transparency = 0.2 }), "Transparency")
	keep(tl, "BackgroundTransparency")
	local fill = box(tl, U(shown, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), "ffffff", 0, 6)
	new("UICorner", fill, { CornerRadius = UDim.new(0, 3) })
	new("UIGradient", fill, { Color = Logo.colors({ { 0, "7a4c22" }, { 0.7, "e8bf78" }, { 1, "fff3cf" } }) })
	keep(fill, "BackgroundTransparency")
	local spark = Logo.glow(fill, { s = U(0, 60, 0, 34), p = U(1, 0, 0.5, 0), color = "ffd894", tr = 0.1, z = 7 })
	keep(spark, "BackgroundTransparency")
	for _, side in { 0, 1 } do
		local d = box(tl, U(0, 9, 0, 9), U(side, if side == 0 then -10 else 10, 0.5, 0), V2(0.5, 0.5), "c9a064", 0, 7)
		d.Rotation = 45
		keep(d, "BackgroundTransparency")
	end
	veil.fill = fill
	veil.label = text(root, tr(label), { size = L.small, color = "b8b0c4", s = U(0, L.barW, 0, 20), p = U(0.5, 0, L.barY, -L.small * 1.7), x = Enum.TextXAlignment.Left, z = 5 })
	veil.pct = text(root, "", { size = L.small, font = BOLD, color = "f4d79a", s = U(0, L.barW, 0, 20), p = U(0.5, 0, L.barY, -L.small * 1.7), x = Enum.TextXAlignment.Right, z = 5 })
	veil.note = text(root, tr(hint), { size = L.small, color = "ffbf5e", s = U(0, L.tipW, 0, 40), p = U(0.5, 0, L.barY, L.small * 2.2), wrap = true, z = 5 })
	for _, q in { veil.label, veil.pct, veil.note } do keep(q, "TextTransparency") end
end
local function drawFail(root)
	local f = failure
	local w = min(620, Workspace.CurrentCamera.ViewportSize.X / scale - 40)
	local body = tr(f.text)
	local lines = TextService:GetTextSize(body, L.tip, Enum.Font.GothamMedium, V2(w - 60, 400)).Y
	local h = lines * 1.35 + (if compact then 84 else 104)
	local card = box(root, U(0, w, 0, h), U(0.5, 0, if compact then 0.73 else 0.71, 0), V2(0.5, 0.5), "12151f", 0.08, 8)
	new("UICorner", card, { CornerRadius = UDim.new(0, 8) })
	keep(new("UIStroke", card, { Color = C("c04a44"), Thickness = 1.5, Transparency = 0.2 }), "Transparency")
	keep(card, "BackgroundTransparency")
	keep(text(card, body, { size = L.tip, s = U(1, -60, 1, -84), p = U(0.5, 0, 0, 16), a = V2(0.5, 0), wrap = true, line = 1.15, z = 9 }), "TextTransparency")
	local b = new("TextButton", card, { Name = "Retry", Text = tr(f.button), FontFace = BOLD, TextSize = 16, TextColor3 = C("1a130a"), Size = U(0, 220, 0, 44), Position = U(0.5, 0, 1, -16), AnchorPoint = V2(0.5, 1), BackgroundColor3 = C("e0b670"), BorderSizePixel = 0, AutoButtonColor = true, ZIndex = 9 })
	new("UICorner", b, { CornerRadius = UDim.new(0, 6) })
	keep(b, "BackgroundTransparency")
	keep(b, "TextTransparency")
	b.Activated:Connect(function()
		if failure ~= f then return end
		failure = nil
		Screen.redraw()
		if f.fn then task.spawn(f.fn) end
	end)
end
local function draw()
	local root = veil.root
	veil.items = {}
	root:ClearAllChildren()
	new("UIScale", root, { Scale = scale })
	root.Size = U(1 / scale, 0, 1 / scale, 0)
	veil.word, veil.fill, veil.label, veil.pct, veil.note, veil.tip = nil, nil, nil, nil, nil, nil
	sky(root)
	veil.rain = Logo.rain(root, L.rain, { z = 3, size = if compact then 0.8 else 1 })
	for _, f in veil.rain.frame:GetChildren() do keep(f, "BackgroundTransparency") end
	if veil.kind == "load" then
		veil.heart = Logo.heart(root, { s = U(0, L.heart, 0, L.heart), p = U(0.5, 0, L.hy, 0), z = 4 })
		veil.word = Logo.word(root, { size = L.word, p = U(0.5, 0, L.wy, 0), z = 5 })
		tagline(root, L.ty, keep)
	else
		local o = veil.o
		veil.heart = Logo.heart(root, { s = U(0, L.heart * 0.8, 0, L.heart * 0.8), p = U(0.5, 0, 0.3, 0), z = 4 })
		keep(veil.heart.frame, "ImageTransparency")
		keep(text(root, tr(o.title), { size = L.big, font = TITLE, color = o.color or "f4d79a", s = U(1, 0, 0, L.big * 1.5), p = U(0.5, 0, 0.485, 0), z = 5 }), "TextTransparency")
		keep(text(root, tr(o.sub), { size = L.tip, color = "b8b0c4", s = U(0, L.tipW, 0, L.tip * 2.4), p = U(0.5, 0, 0.56, 0), wrap = true, z = 5 }), "TextTransparency")
	end
	if failure then drawFail(root) else
		drawTip(root)
		drawBar(root)
	end
	paint(veil.a)
end
local loop, watch
local stageGui, stage, dips, dipFrame = nil, nil, nil, nil
local function step(dt: number)
	time += dt
	if veil then
		local v = veil
		if v.a ~= v.to then
			v.a = if v.a < v.to then min(v.to, v.a + dt * v.rate) else max(v.to, v.a - dt * v.rate)
			paint(v.a)
			if v.a == 0 then
				v.gui:Destroy()
				veil = nil
			end
		end
	end
	if veil then
		-- полоса догоняет цель и чуть ползёт дальше: видно, что игра не зависла
		local aim = if goal >= 1 then 1 else min(0.97, goal + 0.1 * (1 - exp(-(time - goalT) / 5)))
		shown += (aim - shown) * (1 - exp(-dt * (if goal >= 1 then 12 else 4)))
		if veil.fill then
			veil.fill.Size = U(shown, 0, 1, 0)
			veil.pct.Text = floor(shown * 100 + 0.5) .. "%"
			veil.tipT = (veil.tipT or 0) + dt
			if veil.tipT > 8 and veil.a == 1 then
				veil.tipT = 0
				tipN = tipN % #TIPS + 1
				veil.tip.Text = tr(TIPS[tipN])
			end
			local q = veil.tipT
			if veil.a == 1 then veil.tip.TextTransparency = max(0, 1 - q / 0.5, (q - 7.6) / 0.4) end
		end
		veil.heart.step(time)
		if veil.word then veil.word.step(time) end
		veil.rain.step(dt)
	end
	if stage then
		if stage.k < 1 then
			stage.k = min(1, stage.k + dt / 0.6)
			for _, q in stage.items do q[1][q[2]] = 1 - (1 - q[3]) * stage.k end
		end
		stage.rain.step(dt)
		if stage.heart then
			stage.heart.step(time)
			stage.word.step(time)
		end
	end
	if dips then
		local d = dips
		d.t += dt
		local k = d.t / d.T
		if k >= 1 and d.fn then
			local fn = d.fn
			d.fn = nil
			task.spawn(fn)
		end
		dipFrame.BackgroundTransparency = clamp(if k < 1 then 1 - k else k - 1.15, 0, 1)
		if k >= 2.15 then
			dipFrame:Destroy()
			dips, dipFrame = nil, nil
		end
	end
	Screen.veiled = veil ~= nil and veil.a > 0.5
	if not veil and not stage and not dips and loop then
		loop:Disconnect()
		loop = nil
	end
end
local function run()
	if not loop then loop = RunService.RenderStepped:Connect(step) end
	if not watch then
		local last
		local function resized()
			local v = Workspace.CurrentCamera.ViewportSize
			local key = `{v.X}x{v.Y}`
			if key == last then return end
			last = key
			measure()
			if veil or stage then Screen.redraw() end
		end
		last = `{Workspace.CurrentCamera.ViewportSize.X}x{Workspace.CurrentCamera.ViewportSize.Y}`
		watch = Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resized)
	end
end
local function open(kind: string, a: number, o)
	measure()
	local gui, root = layer("Loading", 100)
	if veil then veil.gui:Destroy() end
	veil = { gui = gui, root = root, kind = kind, a = a, to = 1, rate = 4, items = {}, o = o }
	draw()
	run()
end

function Screen.load()
	shown, goal, goalT, failure, hint = 0, 0, time, nil, nil
	open("load", 1)
	Screen.veiled = true
end
function Screen.goal(v: number, t)
	if t then
		label = t
		if veil and veil.label then veil.label.Text = tr(t) end
	end
	if v > goal then goal, goalT = v, time end
end
function Screen.note(t)
	hint = t
	if veil and veil.note then veil.note.Text = tr(t) end
end
function Screen.fail(t, button, fn)
	failure = { text = t, button = button, fn = fn }
	if veil then draw() else open("load", 1) end
end
--- Закрыть вид перед входом в мир. Возвращается, когда экран полностью закрыт.
function Screen.enter(o)
	failure, hint = nil, nil
	if veil and veil.kind == "load" and veil.to == 1 then return end -- ещё идёт загрузка: занавес уже закрыт
	shown, goal, goalT, label = 0, 0.2, time, o.label
	open("enter", if veil then veil.a else 0, o)
	while veil and veil.to == 1 and veil.a < 1 do RunService.RenderStepped:Wait() end
end
function Screen.open(sec: number?)
	if not veil then return end
	goal, goalT = 1, time
	veil.to, veil.rate = 0, 1 / max(0.05, sec or 0.7)
end

---------------------------------------------------------------- подложка заставки
local function band(root, s, p, a, rot: number, k0: number, z: number)
	local f = box(root, s, p, a, "04050a", 0, z)
	local g = new("UIGradient", f, { Rotation = rot, Transparency = Logo.fades({ { 0, k0 }, { 0.45, k0 + (1 - k0) * 0.45 }, { 1, 1 } }) })
	return f, g
end
local function drawStage(kind: string, k: number)
	local old = stageGui
	local root
	stageGui, root = layer("Stage", 15)
	stage = { kind = kind, k = k, items = {} }
	local function own(inst, prop: string) table.insert(stage.items, { inst, prop, inst[prop] }) end
	local title = kind == "title"
	if title then
		own(band(root, U(1, 0, 0.62, 0), U(0, 0, 0, 0), V2(0, 0), 90, 0.22, 1), "BackgroundTransparency")
		own(band(root, U(1, 0, 0.5, 0), U(0, 0, 1, 0), V2(0, 1), -90, 0.12, 1), "BackgroundTransparency")
		own(band(root, U(0.3, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), 0, 0.45, 1), "BackgroundTransparency")
		own(band(root, U(0.3, 0, 1, 0), U(1, 0, 0, 0), V2(1, 0), 180, 0.45, 1), "BackgroundTransparency")
		own(Logo.glow(root, { s = U(0, L.heart * 3.2, 0, L.heart * 2.2), p = U(0.5, 0, L.hy, 0), color = "6a46c8", tr = 0.55, z = 2 }), "BackgroundTransparency")
	elseif kind == "death" then
		own(box(root, U(1, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), "0c0204", 0.42, 1), "BackgroundTransparency")
		for _, q in { { U(1, 0, 0.5, 0), 0, 0, 90 }, { U(1, 0, 0.5, 0), 0, 1, -90 }, { U(0.36, 0, 1, 0), 0, 0, 0 }, { U(0.36, 0, 1, 0), 1, 0, 180 } } do
			local f = band(root, q[1], U(q[2], 0, q[3], 0), V2(q[2], q[3]), q[4], 0.25, 1)
			f.BackgroundColor3 = C("3a0508")
			own(f, "BackgroundTransparency")
		end
	else
		own(box(root, U(1, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), "07080e", 0.36, 1), "BackgroundTransparency")
		own(band(root, U(1, 0, 0.4, 0), U(0, 0, 1, 0), V2(0, 1), -90, 0.1, 1), "BackgroundTransparency")
		own(band(root, U(0.34, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), 0, 0.2, 1), "BackgroundTransparency")
		own(band(root, U(0.34, 0, 1, 0), U(1, 0, 0, 0), V2(1, 0), 180, 0.2, 1), "BackgroundTransparency")
	end
	stage.rain = Logo.rain(root, if title then L.rain else L.rain // 2, { z = 3, size = if compact then 0.8 else 1, tint = if kind == "death" then { "ff7a4a", "c8322c", "7a1a1c" } else nil })
	for _, f in stage.rain.frame:GetChildren() do own(f, "BackgroundTransparency") end
	if title then
		stage.heart = Logo.heart(root, { s = U(0, L.heart, 0, L.heart), p = U(0.5, 0, L.hy, 0), z = 4 })
		stage.word = Logo.word(root, { size = L.word, p = U(0.5, 0, L.wy, 0), z = 5 })
		own(stage.heart.frame, "ImageTransparency")
		for _, t in stage.word.frame:GetDescendants() do
			if t:IsA("TextLabel") then own(t, "TextTransparency") elseif t:IsA("UIStroke") then own(t, "Transparency") end
		end
		tagline(root, L.ty, own)
	end
	for _, q in stage.items do q[1][q[2]] = 1 - (1 - q[3]) * k end
	if old then old:Destroy() end
end
function Screen.stage(kind: string?, now: boolean?)
	if stage and stage.kind == kind then return end
	if not kind then
		if stageGui then stageGui:Destroy() end
		stageGui, stage = nil, nil
		return
	end
	measure()
	drawStage(kind, if now then 1 else 0)
	run()
end
function Screen.dip(sec: number, fn)
	if dips then
		if dips.fn then task.spawn(dips.fn) end
		dips.fn, dips.t = fn, min(dips.t, dips.T * 0.9)
		return
	end
	local parent = stageGui and stageGui:FindFirstChild("Root")
	if not parent then return task.spawn(fn) end
	dipFrame = box(parent, U(1, 0, 1, 0), U(0, 0, 0, 0), V2(0, 0), "030408", 1, 0)
	dips = { t = 0, T = sec, fn = fn }
end
function Screen.redraw()
	if veil then draw() end
	if stage then
		if dips then
			if dips.fn then task.spawn(dips.fn) end
			dips, dipFrame = nil, nil
		end
		drawStage(stage.kind, 1)
	end
end
function Screen.setLang(lang: string)
	if lang == Screen.lang then return end
	Screen.lang = lang
	if veil or stage then Screen.redraw() end
end
return Screen
