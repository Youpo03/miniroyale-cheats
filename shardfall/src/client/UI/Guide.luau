--!nonstrict
--[[ Проводник: слежение за заданием справа на экране, знак цели в мире и обучение первым шагам.
Guide.tracker(рамка, телефон) — рамку даёт Hud · Guide.target() → x, z, подпись — куда идти · Guide.pin(x, z, подпись) — своя метка с карты, Guide.pin() снять
Обучение: короткие карточки появляются, когда они нужны, и уходят, когда дело сделано. Пройденное помнит настройка tut. ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local Theme = require(script.Parent.Theme)
local S, Data, Loc, State = Ctl.Shared, Ctl.Data, Ctl.Loc, Ctl.State
local Quests = require(S.Game.Quests)
local Costs = require(S.Game.Costs)
local U, V2 = Ui.U, Ui.V2
local function L(en, ru) return if Loc.lang == "ru" then ru else en end
local METRE = 0.28

local Guide: any = {}
local box, small
local cur: any = nil -- {x, z, text, icon, color, q}
local pinned: any = nil

---------------------------------------------------------------- что отслеживаем
--- Отслеживаемое задание: выбранное, иначе сюжетное, иначе любое взятое.
function Guide.quest()
	local c = State.char
	if not c then return nil end
	local a = c.quests.active
	local id = c.quests.track
	if id and a[id] then return Data.quests[id], a[id] end
	local st = Quests.current(c)
	if st and a[st.id] then return st, a[st.id] end
	if st then return st, nil end
	for _, q in Data.list.quests do if a[q.id] then return q, a[q.id] end end
	return nil
end
local function lines(q, a)
	-- строки целей: {текст, счёт, готово, цель}
	local out = {}
	if not a then
		local ok, lvl = Quests.canTake(State.char, q)
		if ok or not lvl then table.insert(out, { L("Talk to", "Поговорить") .. ": " .. Loc.t(Data.npcs[q.giver].name), "", false, { "talk", q.giver } })
		else table.insert(out, { L("Reach level ", "Достигни уровня ") .. lvl, `{State.char.lvl}/{lvl}`, false }) end
	elseif a.st > #q.steps then table.insert(out, { L("Return to", "Вернуться") .. ": " .. Loc.t(Data.npcs[q.turnin].name), "", false, { "talk", q.turnin }, true })
	else
		for i, g in q.steps[a.st] do
			local need, have = Quests.need(g), a.p[tostring(i)] or 0
			table.insert(out, { Quests.goalText(g), if need > 1 then `{math.min(have, need)}/{need}` else "", have >= need, g })
		end
	end
	return out
end
Guide.lines = lines
local skip = {} -- лагеря, где сейчас пусто: [номер] = когда снова предлагать
--- Где выполнять цель: монстров ищем по силам героя и поближе.
function Guide.where(g): (number?, number?, any)
	local H = Ctl.Hero
	local p = H and H.pos and H.pos()
	return Quests.where(g, { lvl = State.char.lvl, x = p and p.X, z = p and p.Z, skip = skip, now = os.clock(), keep = cur and cur.camp and cur.camp.id })
end
local function retarget()
	local old = cur
	cur = nil
	local q, a = Guide.quest()
	if not q then return end
	for _, l in lines(q, a) do
		if not l[3] and l[4] then
			cur = old
			local x, z, camp = Guide.where(l[4])
			cur = nil
			if x then
				cur = { x = x, z = z, camp = camp, text = l[1], q = q, icon = if l[5] then "quest_ready" elseif q.kind == "story" then "quest_story" else "quest_side", color = if q.kind == "story" then "goldHi" else "8ab8ff" }
				return
			end
		end
	end
end
function Guide.target(): (number?, number?, string?, any)
	if pinned then return pinned.x, pinned.z, pinned.text, pinned end
	if cur then return cur.x, cur.z, cur.text, cur end
	return nil
end
function Guide.pin(x: number?, z: number?, text: string?)
	pinned = if x then { x = x, z = z, text = text or L("Your mark", "Твоя метка"), icon = "pin", color = "8ad0ff", own = true } else nil
	Ctl.emit("pin", pinned)
end
function Guide.pinned() return pinned end

---------------------------------------------------------------- список справа
local far: any = nil
local function draw()
	retarget()
	if not box or not box.Parent or not State.char then return end
	Ui.clear(box)
	far = nil
	local q, a = Guide.quest()
	local ts = if small then 12 else 13
	if q then
		local col = if q.kind == "story" then "goldHi" else "8ab8ff"
		local f = Ui.press(box, { s = U(1, 0, 0, 0), auto = "y", o = 1 }, function() Ctl.Win.open("quests", { id = q.id }) end)
		local bg = Ui.frame(f, { name = "Bg", s = U(1, 0, 0, 0), auto = "y", bg = "0b0d14", tr = 0.42, corner = 6, list = "y", gap = if small then 2 else 4, pad = { if small then 8 else 10, if small then 5 else 7 } })
		Comp.lively(f)
		local h = Ui.frame(bg, { s = U(1, 0, 0, if small then 16 else 20), o = 1 })
		Comp.icon(h, if q.kind == "story" then "quest_story" else "quest_side", { size = if small then 14 else 17, color = col, a = "l" })
		Ui.text(h, Loc.t(q.name), { size = if small then 12 else 14, font = "head", color = col, s = U(1, if small then -62 else -72, 1, 0), p = U(0, if small then 18 else 22, 0, 0), trunc = true })
		far = Ui.text(h, "", { size = 11, font = "bold", color = "dim", x = "r", s = U(0, 60, 1, 0), a = "tr", p = U(1, 0, 0, 0) })
		for i, l in lines(q, a) do
			local r = Ui.frame(bg, { s = U(1, 0, 0, 0), auto = "y", o = 1 + i })
			Ui.frame(r, { s = U(0, 5, 0, 5), a = "c", p = U(0, 5, 0, ts / 2 + 2), bg = if l[3] then "good" else "gold", rot = 45 })
			Ui.text(r, l[1], { size = ts, wrap = true, color = if l[3] then "faint" elseif l[5] then "good" else "text", s = U(1, if l[2] ~= "" then -58 else -16, 0, 0), auto = "y", p = U(0, 15, 0, 0) })
			if l[2] ~= "" then Ui.text(r, l[2], { size = ts, font = "bold", color = if l[3] then "good" else "goldHi", x = "r", s = U(0, 44, 0, ts + 4), a = "tr", p = U(1, 0, 0, 0) }) end
		end
	end
	-- готовые поручения дня
	local d = State.char.quests.daily
	local n, done = 0, 0
	for _, e in d and d.list or {} do
		if not e.done then
			n += 1
			if e.p >= e.n then done += 1 end
		end
	end
	if done > 0 then
		local b = Comp.button(box, L("Daily errand done", "Поручение выполнено"), { kind = "green", icon = "quest_daily", h = if small then 28 else 30, size = 12, o = 2 }, function() Ctl.Win.open("quests", { tab = "daily" }) end)
		b.AnchorPoint = V2(1, 0)
	end
end
function Guide.tracker(frame, compact: boolean)
	box, small = frame, compact
	draw()
end

---------------------------------------------------------------- знак цели в мире
local layer, mark
local function buildMark()
	layer = Ui.screen("Marks", 2, { full = true })
	local f = Ui.frame(layer, { s = U(0, 34, 0, 34), a = "c", vis = false })
	local dia = Ui.frame(f, { s = U(0, 24, 0, 24), a = "c", bg = "0b0d14", tr = 0.15, rot = 45, stroke = { "gold", 1.5, 0.1 } })
	local ic = Comp.icon(f, "quest_story", { size = 18, a = "c", z = 3 })
	local arrow = Comp.icon(f, "pointer", { size = 16, a = "c", z = 2 })
	local tx = Ui.text(f, "", { size = 12, font = "bold", color = "text", edge = "000000", x = "c", s = U(0, 90, 0, 14), a = "t", p = U(0.5, 0, 1, 2) })
	mark = { f = f, dia = dia, ic = ic, arrow = arrow, tx = tx }
end
local function stepMark()
	local x, z, _, t = Guide.target()
	local H = Ctl.Hero
	local pos = H and H.pos and H.pos()
	local dg = Ctl.Dungeon and Ctl.Dungeon.info
	if not x or not pos or dg or (Ctl.Hud and not Ctl.Hud.shown) or Ctl.Win.any() and Ui.compact then
		if mark then mark.f.Visible = false end
		return
	end
	local dx, dz = x - pos.X, z - pos.Z
	local d = math.sqrt(dx * dx + dz * dz)
	if far and far.Parent and t == cur then
		local s = if d < 12 then "" else `{math.max(1, math.floor(d * METRE))} {L("m", "м")}`
		if far.Text ~= s then far.Text = s end
	end
	if pinned and d < 14 then
		Guide.pin()
		return
	end
	-- пришли, а в лагере никого: ведём к следующему
	if t.camp and d < 40 then
		if Ctl.Entities and Ctl.Entities.near(pos.X, pos.Z, 60) then t.quiet = nil
		else
			t.quiet = t.quiet or os.clock()
			if os.clock() - t.quiet > 3.5 then
				skip[t.camp.id] = os.clock() + 70
				retarget()
				return
			end
		end
	end
	if d < 13 then
		if mark then mark.f.Visible = false end
		return
	end
	if not mark or not mark.f.Parent then buildMark() end
	if mark.t ~= t then
		mark.t = t
		Ctl.Icons.set(mark.ic, t.icon, t.color)
		Ctl.Icons.set(mark.arrow, "pointer", t.color)
		mark.dia:FindFirstChildOfClass("UIStroke").Color = Theme.color(t.color)
	end
	local cam = Workspace.CurrentCamera
	local y = pos.Y + 5
	if d < 130 and Ctl.World and Ctl.World.ground then y = (Ctl.World.ground(x, z) or pos.Y) + 8 end
	-- далёкую цель держим на высоте горизонта, чтобы знак не уходил в землю
	local k = math.min(1, 220 / d)
	local v = cam:WorldToViewportPoint(Vector3.new(pos.X + dx * k, y, pos.Z + dz * k))
	local full = V2(cam.ViewportSize.X / Ui.scale, cam.ViewportSize.Y / Ui.scale)
	local px, py = v.X / Ui.scale, v.Y / Ui.scale
	local mx, top, bot = if Ui.compact then 60 else 70, if Ui.compact then 70 else 120, if Ui.compact then 90 else 200
	local out = v.Z <= 0 or px < mx or px > full.X - mx or py < top or py > full.Y - bot
	local ang = 0
	if out then
		local cx, cy = full.X / 2, full.Y / 2
		local vx, vy = px - cx, py - cy
		if v.Z <= 0 then vx, vy = -vx, math.abs(vy) + 1 end
		local s = math.min((full.X / 2 - mx) / math.max(1, math.abs(vx)), (if vy < 0 then cy - top else full.Y - bot - cy) / math.max(1, math.abs(vy)))
		px, py = cx + vx * s, cy + vy * s
		ang = math.deg(math.atan2(vy, vx))
	end
	mark.f.Visible = true
	mark.f.Position = U(0, px, 0, py)
	mark.arrow.Visible = out
	if out then
		mark.arrow.Rotation = ang + 90
		mark.arrow.Position = U(0.5, math.cos(math.rad(ang)) * 26, 0.5, math.sin(math.rad(ang)) * 26)
	end
	local s = `{math.floor(d * METRE)} {L("m", "м")}`
	if mark.tx.Text ~= s then mark.tx.Text = s end
end

---------------------------------------------------------------- обучение
local seen = { walk = 0, turn = 0, drink = false, dodge = false, tele = 0, cast = false }
local function key(a: string): string
	local k = Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName(a)
	return if k and k ~= "" then k else "?"
end
local function touch(): boolean return Ctl.Input and Ctl.Input.mode == "touch" end
local function char() return State.char end
local function hasGem(): boolean
	for id, n in State.acc.bag do if n > 0 and Data.gems[string.match(id, "^(%a+):")] then return true end end
	return false
end
local function socketed(): boolean
	for _, it in char().equip do for _, g in it.s or {} do if g then return true end end end
	return false
end
local function freeSocket(): boolean
	for _, it in char().equip do if (it.sl or (it.s and #it.s) or 0) > 0 then return true end end
	return false
end
-- номер в списке — бит в настройке tut: новые шаги добавлять только в конец
local STEPS = {
	{ icon = "move", when = function() return true end, done = function() return seen.walk > 40 end,
		t = function() return if touch() then L("Slide the left thumb to walk, the right one to look around.", "Левый палец ведёт героя, правый — поворачивает взгляд.") else L("W A S D to walk. Hold the right mouse button to look around, the wheel brings the view closer.", "W A S D — идти. Правая кнопка мыши — осмотреться, колесо — ближе и дальше.") end },
	{ icon = "quest_story", when = function() return seen.walk > 40 end, done = function() return char().quests.done.s1_1 end,
		t = function() return L("A golden sign shows the way. Find Borin the blacksmith and press ", "Золотой знак ведёт к цели. Найди кузнеца Борина и нажми ") .. (if touch() then L("the button that appears.", "на появившуюся кнопку.") else key("interact") .. ".") end },
	{ icon = "slot_helm", when = function() return char().quests.done.s1_1 end, done = function() return char().equip.helm ~= nil end, win = "bag",
		t = function() return L("Borin gave you a helmet. Open the Hero window and put it on: ", "Борин дал тебе шлем. Открой окно «Герой» и надень его: ") .. (if touch() then L("tap the item.", "нажми на вещь.") else key("bag") .. L(", then a right click on the item.", ", затем правая кнопка мыши по вещи.")) end },
	{ icon = "attack", when = function() return Ctl.World and Ctl.World.region == "forest" end, done = function() return (State.acc.stats.kills or 0) >= 3 end,
		t = function() return if touch() then L("The big button strikes, the round ones around it are skills. The hero turns to the nearest enemy himself.", "Большая кнопка — удар, круглые вокруг — умения. Герой сам повернётся к ближайшему врагу.") else L("Left mouse button strikes, ", "Левая кнопка мыши — удар, ") .. key("skill1") .. L(" is your first skill. Aim with the cursor.", " — первое умение. Целься курсором.") end },
	{ icon = "life", when = function() local H = Ctl.Hero return H and (H.maxHp or 0) > 0 and H.hp > 0 and H.hp / H.maxHp < 0.6 end, done = function() return seen.drink end,
		t = function() return L("You are wounded. The red flask restores Life: ", "Тебя ранили. Красная фляга вернёт здоровье: ") .. (if touch() then L("tap it.", "нажми на неё.") else key("flask1") .. L(". Flasks refill as you fight.", ". Фляги наполняются в бою.")) end },
	{ icon = "dodge", when = function() return seen.tele > 0 and os.clock() - seen.tele < 8 end, done = function() return seen.dodge end,
		t = function() return L("Red on the ground means a blow is coming. Step aside or dodge: ", "Красное на земле — сейчас туда ударят. Отойди или уклонись: ") .. (if touch() then L("the button with a running figure.", "кнопка с бегущей фигурой.") else key("dodge") .. ".") end },
	{ icon = "biceps", when = function() return char().attrPts >= 3 end, done = function() return char().lvl > 1 and char().attrPts == 0 end, win = "bag",
		t = function() return L("A new level! Spend attribute points in the Hero window: the main one of your class makes you stronger.", "Новый уровень! Вложи очки атрибутов в окне «Герой»: главный для твоего класса делает тебя сильнее.") end },
	{ icon = "tree", when = function() return char().passivePts >= 1 and char().quests.active.s1_3 ~= nil end, done = function() return next(char().passive) ~= nil end, win = "tree",
		t = function() return L("The Tree has more than nine hundred stars. Start from your corner and walk to the big ones: ", "В Древе больше девятисот звёзд. Начни со своего угла и иди к большим: ") .. key("tree") .. "." end },
	{ icon = "gem", when = function() return char().lvl >= 3 and hasGem() and freeSocket() end, done = socketed, win = "craft",
		t = function() return L("You have a gem and an item with a socket. Set it: the gem changes both the numbers and the look of the item.", "У тебя есть самоцвет и вещь с гнездом. Вставь его: камень меняет и числа, и вид вещи.") end },
	{ icon = "poi_waypoint", when = function() local n = 0 for _ in char().world.waypoints do n += 1 end return n >= 2 end, done = function() return Ctl.Win.isOpen("map") end, win = "map",
		t = function() return L("You have woken a waystone. From any of them you can jump to another in an instant: open the map.", "Ты пробудил путевой камень. От любого из них можно мгновенно перейти к другому: открой карту.") end },
	{ icon = "dungeon", when = function() return char().quests.active.s1_6 ~= nil end, done = function() return char().quests.done.s1_6 end,
		t = function() return L("The first dungeon is ahead. You can go alone or with up to three friends. If you die, you return with fewer lives.", "Впереди первое подземелье. Можно идти одному или с друзьями, до четырёх. Гибель отнимает жизнь отряда.") end },
	{ icon = "anvil", win = "craft", when = function()
			local it = char().equip.main
			if char().lvl < 4 or not it or (it.up or 0) > 0 or not Ctl.World or Ctl.World.region ~= "town" then return false end
			local gold, bag = Costs.up(it)
			if char().gold < gold then return false end
			for id, n in bag do if State.have(id) < n then return false end end
			return true
		end,
		done = function()
			for _, it in char().equip do if (it.up or 0) > 0 then return true end end
			return false
		end,
		t = function() return L("Borin can make your weapon stronger for gold and scrap. Visit him at the smithy and improve it.", "Борин за золото и лом сделает твоё оружие сильнее. Зайди к нему в кузницу и улучши его.") end },
}
local card, shownStep = nil, nil
local function hideCard()
	if card then card:Destroy() end
	card, shownStep = nil, nil
end
local function markDone(i: number)
	local v = State.setting("tut", 0)
	if bit32.band(v, bit32.lshift(1, i - 1)) == 0 then State.setSetting("tut", bit32.bor(v, bit32.lshift(1, i - 1))) end
end
local function showCard(i: number)
	hideCard()
	shownStep = i
	local st = STEPS[i]
	local root = Ui.screen("Lesson", 7)
	card = root.Parent
	local sm = Ui.compact
	local w = 320
	-- слева снизу; если экран узкий — над панелью умений; на телефоне — посередине снизу
	local up = if Ui.size.X / 2 - 470 < w + 24 then 150 else 16
	local f = Ui.frame(root, { s = U(0, w, 0, 0), auto = "y", a = if sm then "b" else "bl", p = if sm then U(0.5, -20, 1, -46) else U(0, 16, 1, -up) })
	local bg = Ui.frame(f, { s = U(1, 0, 0, 0), auto = "y", bg = "ffffff", corner = 8, stroke = { "gold", 1.5, 0.2 }, list = "x", gap = 10, ay = "c", pad = { 12, 9 } })
	Ui.grad(bg, { "232a3c", "10131b" }, 90)
	local ic = Ui.frame(bg, { s = U(0, if sm then 32 else 40, 0, if sm then 32 else 40), bg = "0b0d14", corner = 40, stroke = { "goldDim", 1 }, o = 1 })
	Comp.icon(ic, st.icon, { size = if sm then 20 else 25, color = "goldHi", a = "c" })
	local mid = Ui.frame(bg, { s = U(1, -(if sm then 84 else 92), 0, 0), auto = "y", list = "y", gap = 7, o = 2 })
	Ui.text(mid, st.t(), { size = 13, wrap = true, o = 1 })
	if st.win then Comp.button(mid, L("Open", "Открыть"), { kind = "gold", h = 28, size = 12, o = 2 }, function() Ctl.Win.open(st.win) end) end
	Comp.iconButton(bg, "cross", { n = 24, kind = "ghost", o = 3, tip = L("Got it", "Понятно") }, function()
		markDone(i)
		hideCard()
	end)
	Ui.pop(f, 0.9, 0.25)
	if Ctl.Audio then Ctl.Audio.ui("quest_step") end
end
local function lesson()
	if not State.char or State.setting("help", true) == false or not Ctl.Hud or not Ctl.Hud.shown then return hideCard() end
	local v = State.setting("tut", 0)
	if shownStep then
		local st = STEPS[shownStep]
		local ok, done = pcall(st.done)
		if ok and done then
			markDone(shownStep)
			hideCard()
			return
		end
		if card then card.Enabled = not Ctl.Win.any() end
		if not (Ctl.Win.any()) and st.icon ~= "life" and st.icon ~= "dodge" then return end
	end
	if Ctl.Win.any() then return end
	for i, st in STEPS do
		if bit32.band(v, bit32.lshift(1, i - 1)) == 0 and i ~= shownStep then
			local ok, done = pcall(st.done)
			if ok and done then
				markDone(i)
				return
			end
			local ok2, w = pcall(st.when)
			if ok2 and w then
				if not shownStep then showCard(i) end
				return
			end
		end
	end
end

---------------------------------------------------------------- жизнь
local lastPos
function Guide.step() stepMark() end
local n = 0
function Guide.slow()
	local H = Ctl.Hero
	local p = H and H.pos and State.char and H.pos()
	if p then
		if lastPos then
			local d = (p - lastPos).Magnitude
			if d < 20 then seen.walk += d end
		end
		lastPos = p
	end
	n += 1
	if n % 4 == 0 then lesson() end
end
function Guide.init()
	State.on("char/quests", draw)
	State.on("char/lvl", draw)
	State.playing:Connect(function(c)
		if not c then
			hideCard()
			if layer then layer.Parent:Destroy() end
			layer, mark, box, cur, pinned = nil, nil, nil, nil, nil
		end
	end)
	Ctl.ev("drink", function(uid) if uid == Ctl.uid then seen.drink = true end end)
	Ctl.ev("cd", function(id) if id == "dodge" then seen.dodge = true end end)
	Ctl.ev("tele", function(_, x, z, a)
		local H = Ctl.Hero
		local p = H and H.pos and H.pos()
		if p and (x - p.X) ^ 2 + (z - p.Z) ^ 2 < (a + 8) ^ 2 then seen.tele = os.clock() end
	end)
	Ctl.Net.on("QuestStep", function(id)
		local q = Data.quests[id]
		local a = State.char and State.char.quests.active[id]
		if q and a and a.st > #q.steps then
			Ctl.Toast.show(L("Done: ", "Выполнено: ") .. Loc.t(q.name) .. ". " .. L("Return to ", "Вернись к: ") .. Loc.t(Data.npcs[q.turnin].name), { icon = "quest_ready", color = "goldHi", time = 4, sound = "quest_step" })
		elseif Ctl.Audio then Ctl.Audio.ui("quest_step") end
	end)
end
return Guide
