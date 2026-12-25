--!nonstrict
--[[ Кнопки для пальцев: удар, пять умений, главное умение, уклонение и фляги дугой у правого большого пальца.
Нажатия уходят в Ctl.Input.press(действие, нажато) — дальше всё как с клавиатуры. Ходьба — обычный джойстик Roblox слева. ]]
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Comp = require(script.Parent.Comp)
local State = Ctl.State
local U = Ui.U

local Touch: any = { cells = {}, flasks = {}, shown = true }
local root
local held = {} -- палец → действие

local function send(action: string, down: boolean)
	if Ctl.Input and Ctl.Input.press then Ctl.Input.press(action, down) end
end
--- Удержание пальцем: отпускание ловим по самому пальцу, даже если он съехал с кнопки.
local function hold(b, action: string, empty)
	b.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if empty and empty() then return end
		held[i] = action
		send(action, true)
	end)
end
UserInput.InputEnded:Connect(function(i)
	local a = held[i]
	if a then
		held[i] = nil
		send(a, false)
	elseif i.UserInputType == Enum.UserInputType.MouseButton1 then
		for k, v in held do
			if k.UserInputType == Enum.UserInputType.MouseButton1 then
				held[k] = nil
				send(v, false)
			end
		end
	end
end)
local function release()
	for k, v in held do send(v, false) end
	table.clear(held)
end

function Touch.wanted(): boolean
	local mode = Ctl.Input and Ctl.Input.mode
	return if mode then mode == "touch" else Ui.touch and Ui.compact
end
function Touch.build()
	release()
	if root then root.Parent:Destroy() end
	root = nil
	Touch.cells, Touch.flasks = {}, {}
	if not Touch.wanted() or not State.char then return end
	root = Ui.screen("Touch", 6)
	local big = not Ui.compact
	local k = if big then 1.25 else 1 -- на планшете крупнее
	local A = 82 * k
	local cx, cy = -(20 + A / 2), -(16 + A / 2)
	local function at(angle: number, r: number) return U(1, cx + math.cos(math.rad(angle)) * r * k, 1, cy - math.sin(math.rad(angle)) * r * k) end
	-- удар
	local atk = Ctl.Hud.cell(root, 0, A, { a = "c", p = at(0, 0), round = true, notip = true, gold = true })
	hold(atk.frame, "attack")
	table.insert(Touch.cells, atk)
	-- умения: четыре вокруг удара, пятое и главное — вторым рядом
	local place = { { 184, 98, 54 }, { 148, 98, 54 }, { 112, 98, 54 }, { 76, 98, 54 }, { 134, 158, 52 }, { 104, 160, 62 } }
	for i, q in place do
		local n = q[3] * k
		local c
		c = Ctl.Hud.cell(root, i, n, { a = "c", p = at(q[1], q[2]), round = true, notip = true, gold = i == 6 })
		local id = if i == 6 then "ult" else "skill" .. i
		hold(c.frame, id, function()
			if State.barSkill(i) then return false end
			Ctl.Win.open("skills", { slot = i })
			return true
		end)
		table.insert(Touch.cells, c)
	end
	local dodge = Ctl.Hud.cell(root, "dodge", 54 * k, { a = "c", p = at(166, 160), round = true, notip = true, icon = "dodge" })
	dodge.look("dodge", "dodge", "a0ffe0")
	hold(dodge.frame, "dodge")
	Touch.dodge = dodge
	for i = 1, 4 do
		if State.char.flasks[tostring(i)] or i <= 2 then
			table.insert(Touch.flasks, Ctl.Hud.flask(root, i, 38 * k, 44 * k, { a = "br", p = U(1, cx - (206 + (#Touch.flasks) * 44) * k, 1, -10) }))
		end
	end
	root.Visible = Touch.shown and not (Ctl.Win.any() and Ui.compact)
end
function Touch.show(on: boolean)
	Touch.shown = on
	if not on then release() end
	if root then root.Visible = on end
end
function Touch.step(dt: number)
	if not root or not root.Visible or not State.char then return end
	for _, c in Touch.cells do Ctl.Hud.stepCell(c) end
	if Touch.dodge and Ctl.Skill and Ctl.Skill.cd then
		local left, total = Ctl.Skill.cd("dodge")
		Touch.dodge.state(left or 0, total or 0, true)
	end
end
function Touch.slow()
	if not root then return end
	for _, f in Touch.flasks do f.step() end
	-- стандартная кнопка прыжка Roblox лежит ровно под нашей дугой
	local tg = Ctl.player:FindFirstChild("PlayerGui") and Ctl.player.PlayerGui:FindFirstChild("TouchGui")
	local fr = tg and tg:FindFirstChild("TouchControlFrame")
	local j = fr and fr:FindFirstChild("JumpButton")
	if j and j.Visible then j.Visible = false end
end
function Touch.init()
	Ctl.Win.changed:Connect(function()
		if not root then return end
		local open = Ctl.Win.any()
		if open and Ui.compact then release() end
		root.Visible = Touch.shown and not (open and Ui.compact)
	end)
	State.on("char/flasks", function() if root and #Touch.flasks < 4 then
		local n = 0
		for i = 1, 4 do if State.char and (State.char.flasks[tostring(i)] or i <= 2) then n += 1 end end
		if n ~= #Touch.flasks then Touch.build() end
	end end)
end
return Touch
