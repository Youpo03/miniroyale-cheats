--!nonstrict
--[[ Кино: полосы кадра, спрятанный интерфейс, взгляд камеры на точку, имя крупно над нижней полосой (не ждёт очереди Toast.big).
Cine.play{ cf | at, look, fov, time, sec, title, sub, color, icon, sound } · Cine.stop() · Cine.on ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui, Comp = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp)
local U = Ui.U
local Cine = { on = false }
local root, top, low, plate
local turn = 0

local function bars()
	if root then return end
	root = Ui.screen("Cine", 60, { full = true })
	top = Ui.frame(root, { name = "Top", s = U(1, 0, 0.12, 0), p = U(0, 0, -0.13, 0), bg = "000000" })
	low = Ui.frame(root, { name = "Low", s = U(1, 0, 0.12, 0), p = U(0, 0, 1.01, 0), bg = "000000" })
end
local function curtain(on: boolean)
	bars()
	Ui.tween(top, 0.4, { Position = U(0, 0, if on then 0 else -0.13, 0) })
	Ui.tween(low, 0.4, { Position = U(0, 0, if on then 0.88 else 1.01, 0) })
end
--- Имя и титул; nil — убрать.
local function caption(o)
	local old = plate
	plate = nil
	if old then
		Ui.tween(old, 0.3, { GroupTransparency = 1 })
		task.delay(0.35, old.Destroy, old)
	end
	if not o or not o.title then return end
	local g = Instance.new("CanvasGroup")
	g.Name, g.BackgroundTransparency, g.GroupTransparency = "Title", 1, 1
	g.AnchorPoint, g.Position, g.Size = Vector2.new(0.5, 1), U(0.5, 0, 0.87, 0), U(0.9, 0, 0, 140)
	g.Parent = root
	if o.icon then Comp.icon(g, o.icon, { size = 38, color = o.color or "bad", p = U(0.5, 0, 0, 0), a = "t" }) end
	Ui.text(g, o.title, { s = U(1, 0, 0, 56), p = U(0, 0, 0, 38), size = 46, font = "title", color = o.color or "bad", x = "c", edge = "0a0806", edgeW = 2 })
	Ui.text(g, o.sub or "", { s = U(1, 0, 0, 26), p = U(0, 0, 0, 98), size = 20, color = "text", x = "c", edge = "0a0806", edgeW = 1.5 })
	Ui.tween(g, 0.45, { GroupTransparency = 0 })
	plate = g
end
function Cine.stop()
	if not Cine.on then return end
	Cine.on = false
	turn += 1
	curtain(false)
	caption(nil)
	if Ctl.Cam and Ctl.Cam.focus then Ctl.Cam.focus(nil, { time = 0.6 }) end
	if Ctl.Hud and Ctl.Hud.show then Ctl.Hud.show(true) end
	if Ctl.Interact then Ctl.Interact.quiet(false) end
end
function Cine.play(o)
	if Cine.on then Cine.stop() end
	Cine.on = true
	turn += 1
	local id = turn
	curtain(true)
	if Ctl.Hud and Ctl.Hud.show then Ctl.Hud.show(false) end
	if Ctl.Interact then Ctl.Interact.quiet(true) end
	local cf = o.cf or CFrame.lookAt(o.at, o.look)
	if Ctl.Cam and Ctl.Cam.focus then Ctl.Cam.focus(cf, { fov = o.fov or 50, time = o.time or 0.7 }) end
	caption(o)
	if o.sound and Ctl.Audio then Ctl.Audio.play(o.sound) end
	task.delay(o.sec or 2.2, function() if turn == id then Cine.stop() end end)
end
return Cine
