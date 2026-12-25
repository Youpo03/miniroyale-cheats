--!nonstrict
--[[ Кино: полосы кадра, спрятанный интерфейс, взгляд камеры на точку. Cine.play{ cf | at, look, fov, sec, title, sub, color, icon } · Cine.stop() · Cine.on ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Parent.UI.Ui)
local U = Ui.U
local Cine = { on = false }
local root, top, low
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
function Cine.stop()
	if not Cine.on then return end
	Cine.on = false
	turn += 1
	curtain(false)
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
	if o.title and Ctl.Toast then Ctl.Toast.big(o.title, o.sub, { color = o.color or "bad", icon = o.icon, time = o.sec or 2.2, sound = o.sound }) end
	task.delay(o.sec or 2.2, function() if turn == id then Cine.stop() end end)
end
return Cine
