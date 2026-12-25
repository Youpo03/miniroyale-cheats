--!nonstrict
--[[ «Подойди и нажми T»: одна табличка над ближайшей доступной точкой перед героем.
Interact.add{id, pos=Vector3|fn, r=9, text=строка|fn, icon=имя|fn, note=строка|fn?, h=высота таблички, hold=сек?, can=fn?, run=fn(точка)} → убрать()
note — вторая строка («нужен ключ»); run идёт в своём потоке, пока он не кончился, новое нажатие не принимается. Interact.cur — что предлагается сейчас.
Interact.quiet(да) — спрятать на время кино. Нажать можно клавишей, кнопкой геймпада и по самой табличке. ]]
local Players = game:GetService("Players")
local UserInput = game:GetService("UserInputService")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Parent.UI.Ui)
local Comp = require(script.Parent.Parent.UI.Comp)
local Kit = require(Ctl.Shared.Models.Kit)
local U = Ui.U

local Interact = { cur = nil, list = {}, busy = false }
local STICK, REACH_Y, FIGHT = 2.5, 14, 18
local n, hush = 0, 0
local gui, anchor, box, cap, capText, capIcon, icon, title, note, halves, zoom
local shown = nil -- что нарисовано
local hold = nil -- { e, t }
local calm = true -- врагов рядом нет
local last = 0

local function L(en, ru) return if Ctl.Loc.lang == "ru" then ru else en end
local function val(v, e) return if type(v) == "function" then v(e) else v end
function Interact.add(def)
	n += 1
	def.id = def.id or ("i" .. n)
	Interact.list[def] = true
	return function()
		Interact.list[def] = nil
		if Interact.cur == def then Interact.cur = nil end
		if hold and hold.e == def then hold = nil end
	end
end
function Interact.quiet(yes: boolean) hush = math.max(0, hush + (if yes then 1 else -1)) end

---------------------------------------------------------------- табличка
-- кольцо удержания: две половины, в каждой обод с поворачивающейся прозрачностью
local function ring(parent, size: number, thick: number)
	local out = {}
	for i = 0, 1 do
		local half = Ui.frame(parent, { name = "Half", s = U(0, size / 2, 0, size), p = U(0.5, if i == 0 then 0 else -size / 2, 0.5, -size / 2), clip = true, z = 6 })
		local c = Ui.frame(half, { s = U(0, size - thick * 2, 0, size - thick * 2), p = U(0, (if i == 0 then -size / 2 else 0) + thick, 0, thick), corner = size })
		local st = Ui.stroke(c, "goldHi", thick, 0)
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.499, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0) })
		g.Rotation = if i == 0 then 180 else 0
		g.Parent = st
		half.Visible = false
		out[i + 1] = { half = half, g = g }
	end
	return out
end
local function progress(k: number)
	for i, h in halves do
		local q = math.clamp(k * 2 - (i - 1), 0, 1)
		h.half.Visible = q > 0
		h.g.Rotation = (if i == 1 then 180 else 0) + q * 180
	end
end
local function build()
	anchor = Kit.part(Ctl.folder("Interact"), Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 6000, 0), "ffffff", Enum.Material.SmoothPlastic, { tr = 1, shadow = false, name = "Point" })
	gui = Instance.new("BillboardGui")
	gui.Name = "Interact"
	gui.Size = UDim2.fromOffset(460, 84)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Active = true
	gui.Enabled = false
	gui.Adornee = anchor
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	box = Ui.press(gui, { name = "Box", s = U(0, 0, 0, 52), auto = "x", p = U(0.5, 0, 0.5, 0), a = "c", bg = "0b0d14", tr = 0.14, corner = 10, stroke = { "gold", 1.4, 0.25 }, pad = { 8, 0, 18, 0 }, sound = false })
	Ui.grad(box, { "2a2f42", "10131c" }, 90)
	Ui.list(box, "x", 10, nil, "c")
	zoom = Instance.new("UIScale")
	zoom.Parent = box
	cap = Ui.frame(box, { name = "Cap", s = U(0, 38, 0, 38), o = 1, bg = "0a0c12", corner = 19, stroke = { "goldDim", 2, 0.35 } })
	capText = Ui.text(cap, "T", { s = U(1, 0, 1, 0), size = 19, font = "head", color = "goldHi", x = "c", scaled = false })
	capIcon = Comp.icon(cap, "interact", { size = 24, a = "c", color = "goldHi" })
	halves = ring(cap, 44, 3)
	icon = Comp.icon(box, "interact", { size = 22, o = 2, color = "gold" })
	local col = Ui.frame(box, { name = "Text", s = U(0, 0, 1, 0), auto = "x", o = 3 })
	Ui.list(col, "y", 0, nil, "c")
	title = Ui.text(col, "", { s = U(0, 0, 0, 21), auto = "x", size = 17, font = "title", color = "text", o = 1, edge = "0a0806", edgeW = 1 })
	note = Ui.text(col, "", { s = U(0, 0, 0, 15), auto = "x", size = 12, font = "reg", color = "dim", o = 2, rich = true })
	box.MouseButton1Down:Connect(function() Interact.press(true) end)
	box.MouseButton1Up:Connect(function() Interact.press(false) end)
	box.MouseLeave:Connect(function() Interact.press(false) end)
end
local function touch(): boolean
	if Ctl.Input and Ctl.Input.mode then return Ctl.Input.mode == "touch" end
	return Ui.touch == true
end
local function keyName(): string return Ctl.Input and Ctl.Input.keyName and Ctl.Input.keyName("interact") or "T" end
local function draw(e)
	if not gui then build() end
	local fresh = shown ~= e
	shown = e
	if not e then
		gui.Enabled = false
		return
	end
	local t = touch()
	local txt, sub = val(e.text, e) or "", val(e.note, e)
	if e.hold and not sub then sub = L("hold", "удерживай") elseif t and not sub then sub = L("tap here", "нажми сюда") end
	local key = keyName()
	if title.Text ~= txt then title.Text = txt end
	if note.Text ~= (sub or "") then note.Text = sub or "" end
	note.Visible = sub ~= nil and calm
	capText.Visible, capIcon.Visible = not t, t
	if capText.Text ~= key then
		capText.Text = key
		capText.TextSize = if #key > 2 then 11 else 19
	end
	local ic = val(e.icon, e)
	icon.Visible = ic ~= nil and not (t and ic == "interact")
	if ic and Ctl.Icons and box:GetAttribute("I") ~= ic then
		box:SetAttribute("I", ic)
		Ctl.Icons.set(icon, ic, "gold")
	end
	-- в бою табличка мельче и не перехватывает удары мышью
	zoom.Scale = if calm then 1 else 0.74
	box.Interactable = calm or t
	if fresh then
		progress(0)
		gui.Enabled = true
		if calm then
			zoom.Scale = 0.7
			Ui.tween(zoom, 0.16, { Scale = 1 }, "Back")
		end
	end
end

---------------------------------------------------------------- выбор и нажатие
local function place(e): Vector3? return val(e.pos, e) end
local function able(): boolean
	local S, W = Ctl.State, Ctl.Win
	if hush > 0 or not (S and S.char) then return false end
	if Ctl.player:GetAttribute("Dead") then return false end
	return not (W and W.any()) and not Ui.typing()
end
local function pick()
	local root = Ctl.Hero and Ctl.Hero.root
	if not root or not root.Parent then root = Ctl.player.Character and Ctl.player.Character:FindFirstChild("HumanoidRootPart") end
	if not root or not able() then return nil end
	local c = root.Position
	local face = root.CFrame.LookVector
	local best, score = nil, 1e9
	for e in Interact.list do
		local p = place(e)
		if p then
			local dx, dz = p.X - c.X, p.Z - c.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= (e.r or 9) + (if e == Interact.cur then 0.8 else 0) and math.abs(p.Y - c.Y) < REACH_Y then
				-- ближе и перед глазами — важнее
				local s = d - (if d > 0.5 then (dx * face.X + dz * face.Z) / d * 2.5 else 2.5) - (if e == Interact.cur then STICK else 0) - (e.pri or 0)
				if s < score and (not e.can or e.can(e)) then best, score = e, s end
			end
		end
	end
	calm = true
	if best and Ctl.Entities then
		local foe, d = Ctl.Entities.near(c.X, c.Z, FIGHT)
		calm = not (foe and (d or 0) < FIGHT)
	end
	return best
end
local function fire(e)
	if Interact.busy or os.clock() - last < 0.25 then return end
	Interact.busy = true
	last = os.clock()
	if Ctl.Audio then Ctl.Audio.ui("click") end
	if zoom then
		zoom.Scale = 0.88
		Ui.tween(zoom, 0.18, { Scale = 1 }, "Back")
	end
	task.spawn(function()
		Ctl.guard("действие " .. tostring(e.id), e.run, e)
		Interact.busy = false
	end)
end
--- Нажали или отпустили (клавиша, геймпад, табличка).
function Interact.press(down: boolean)
	if not down then
		if hold then
			hold = nil
			if halves then progress(0) end
		end
		return
	end
	local e = Interact.cur
	if not e or Interact.busy or not able() then return end
	if e.hold and e.hold > 0 then hold = { e = e, t = 0 } else fire(e) end
end
function Interact.step(dt: number)
	local e = Interact.cur
	if not e then return end
	local p = place(e)
	if p and anchor then
		local q = p + Vector3.new(0, e.h or 6, 0)
		if (q - anchor.Position).Magnitude > 0.01 then anchor.CFrame = CFrame.new(q) end
	end
	if hold then
		if hold.e ~= e then
			hold = nil
			progress(0)
			return
		end
		hold.t += dt
		progress(math.min(1, hold.t / e.hold))
		if hold.t >= e.hold then
			hold = nil
			fire(e)
			task.delay(0.12, progress, 0)
		end
	end
end
function Interact.slow()
	local e = pick()
	if e ~= Interact.cur then
		Interact.cur = e
		if hold then
			hold = nil
			progress(0)
		end
	end
	if e or shown then draw(e) end
end
function Interact.start()
	if Ctl.Input and Ctl.Input.on then
		Ctl.Input.on("interact", Interact.press)
		return
	end
	-- пока управления нет, слушаем клавишу сами
	local function mine(i) return i.KeyCode == Enum.KeyCode.T or i.KeyCode == Enum.KeyCode.ButtonX end
	UserInput.InputBegan:Connect(function(i, busy) if not busy and mine(i) then Interact.press(true) end end)
	UserInput.InputEnded:Connect(function(i) if mine(i) then Interact.press(false) end end)
end
return Interact
