--!nonstrict
--[[ Камера: обычная камера Roblox (вращение правой кнопкой, колесо, щипок) с удобными пределами, а поверх неё — тряска, отдача,
мягкое следование при рывках и съёмочная камера для показов.
Cam.shake(сила 0..1, сек) · kick(dx, dz, сила 0..1) — короткая отдача вдоль направления в мире
Cam.focus(CFrame, {fov, time}) — съёмочная камера (показ босса, выбор героя); focus(nil, {time}) — плавно вернуться к герою
Cam.snap(yaw?) — сразу встать за героем после переноса · Cam.zoom — расстояние · Cam.fov — обычный угол обзора
Порядок кадра: step возвращает чистое положение, скрипт Roblox считает от него своё, late добавляет эффекты — поэтому ничего не накапливается и не дрожит. ]]
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Util = require(Ctl.Shared.Core.Util)
local rad, exp, min, max, clamp, noise, sqrt = math.rad, math.exp, math.min, math.max, math.clamp, math.noise, math.sqrt
local V3, CF, angles = Vector3.new, CFrame.new, CFrame.Angles

local NEAR, FAR = 10, 60
local PITCH = rad(-39) -- начальный наклон: сверху-сзади
local DOWN, UP = rad(-78), rad(-9) -- пределы наклона: почти сверху и почти вдоль земли

local Cam = { zoom = 34, fov = 70 }
local clean, wrote -- положение без эффектов; что записали в прошлом кадре
local last -- где был герой в прошлом кадре
local dist = Cam.zoom -- показанное расстояние (сглажено, когда камеру прижимает к стене)
local yaw, pitch = 0, PITCH
local lag = Vector3.zero -- отставание при рывках
local holdT, forceT = 0, 0 -- держим начальный угол; держим расстояние
local bornT = -10
local view -- съёмка {from, to, t, T, f0, f1}
local shakes, kicks = {}, {}
local seed = 0
local module, moduleT = nil, 0

---------------------------------------------------------------- эффекты
local function calm(): boolean return Ctl.State ~= nil and Ctl.State.setting("shake", true) == false end
function Cam.shake(power: number, sec: number?)
	if power <= 0 or calm() then return end
	if #shakes >= 8 then table.remove(shakes, 1) end
	table.insert(shakes, { p = min(1, power), t = 0, T = max(0.05, sec or 0.3) })
end
function Cam.kick(dx: number, dz: number, power: number?)
	if calm() then return end
	local l = sqrt(dx * dx + dz * dz)
	if l < 1e-3 then return end
	if #kicks >= 4 then table.remove(kicks, 1) end
	table.insert(kicks, { x = dx / l, z = dz / l, p = clamp(power or 0.5, 0, 1), t = 0 })
end
function Cam.focus(cf: CFrame?, o: any)
	o = o or {}
	local cam = Workspace.CurrentCamera
	if not cf and not view then return end
	local from = wrote or cam.CFrame
	local to = cf or clean or from
	local T = o.time or 0.8
	-- далеко или показывать нечего — просто смена кадра
	if (from.Position - to.Position).Magnitude > 150 or not (Ctl.Hero and Ctl.Hero.root) then T = 0 end
	view = { from = from, to = cf, t = 0, T = T, f0 = cam.FieldOfView, f1 = o.fov or Cam.fov }
end

---------------------------------------------------------------- расстояние и начальный угол
-- камера Roblox берёт расстояние только из пределов: сводим их к одному числу, а через миг возвращаем
local function force(d: number)
	local p = Ctl.player
	d = clamp(d, NEAR, FAR)
	Cam.zoom = d
	p.CameraMinZoomDistance = NEAR
	p.CameraMaxZoomDistance = d
	p.CameraMinZoomDistance = d
	forceT = 0.25
end
local function free()
	Ctl.player.CameraMinZoomDistance = NEAR
	Ctl.player.CameraMaxZoomDistance = FAR
end
--- Встать за героем сразу, без плавности. yaw — повернуть камеру (сразу после входа в мир), иначе угол игрока сохраняется.
function Cam.snap(to: number?)
	lag, last = Vector3.zero, nil
	if to and os.clock() - bornT < 3 then yaw, pitch, holdT = to, PITCH, 0.3 end
end
local function body()
	local root = Ctl.Hero.root
	if not root then return end
	bornT = os.clock()
	force(Cam.zoom)
	dist = Cam.zoom
	Cam.snap(Util.yawOf(root.CFrame.LookVector))
end
local wheelT, savedZoom = 0, nil
local function wheel(dz: number)
	wheelT = 0.6
	if not module then Cam.zoom = clamp(Cam.zoom * (1 - dz * 0.12), NEAR, FAR) end
end

---------------------------------------------------------------- кадр
-- обычная камера скриптов Roblox есть всегда; если её нет (проверки), водим сами
local function hasModule(dt: number): boolean
	if module and module.Parent then return true end
	moduleT -= dt
	if moduleT <= 0 then
		moduleT = 1
		local ps = Ctl.player:FindFirstChild("PlayerScripts")
		module = ps and ps:FindFirstChild("PlayerModule")
	end
	return module ~= nil
end
local function follow(cam: Camera, root: BasePart, dt: number): CFrame
	local at, want
	if hasModule(dt) then
		at = cam.Focus.Position
		if (at - root.Position).Magnitude > 12 then at = root.Position + V3(0, 1.5, 0) end -- скрипт ещё не взял героя
		want = (cam.CFrame.Position - at).Magnitude
		if holdT <= 0 then
			local look = cam.CFrame.LookVector
			yaw, pitch = Util.yawOf(look), math.asin(clamp(look.Y, -1, 1))
		end
	else
		at = root.Position + V3(0, 1.5, 0)
		want = Cam.zoom
	end
	holdT -= dt
	pitch = clamp(pitch, DOWN, UP)
	dist = Util.damp(dist, want, if want < dist then 14 else 20, dt)
	if math.abs(dist - want) < 0.02 then dist = want end

	-- рывок, прыжок, скачок: камера мягко догоняет; далёкий перенос — смена кадра
	if last then
		local d = at - last
		local m = d.Magnitude
		if m > 80 then lag = Vector3.zero
		elseif Ctl.Hero.moving then lag -= V3(d.X * 0.45, d.Y * 0.6, d.Z * 0.45)
		elseif m > max(5, 120 * dt) then lag -= d end
	end
	last = at
	lag *= exp(-dt * 9)
	if lag.Magnitude > 45 then lag = lag.Unit * 45 elseif lag.Magnitude < 0.005 then lag = Vector3.zero end
	return CF(at) * angles(0, yaw, 0) * angles(pitch, 0, 0) * CF(0, 0, dist)
end

function Cam.step()
	local cam = Workspace.CurrentCamera
	if not cam or not clean or not wrote then return end
	-- положение поменял кто-то ещё — не спорим
	if (cam.CFrame.Position - wrote.Position).Magnitude < 0.05 then cam.CFrame = clean end
end
function Cam.late(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if forceT > 0 then
		forceT -= dt
		if forceT <= 0 then free() end
	end
	local root = Ctl.Hero and Ctl.Hero.root
	if root and root.Parent then clean = follow(cam, root, dt) else
		clean, last = cam.CFrame, nil
	end
	if wheelT > 0 then
		wheelT -= dt
		if wheelT <= 0 and forceT <= 0 and root then
			Cam.zoom = dist
			local z = math.floor(clamp(dist, 14, FAR) * 2 + 0.5) / 2
			if savedZoom ~= z and Ctl.State then
				savedZoom = z
				Ctl.State.setSetting("zoom", z)
			end
		end
	end
	local out = (clean :: CFrame) + lag

	if view then
		view.t += dt
		local k = if view.T <= 0 then 1 else min(1, view.t / view.T)
		k = k * k * (3 - 2 * k)
		local to = view.to or out
		out = if k >= 1 then to else view.from:Lerp(to, k)
		cam.FieldOfView = Util.lerp(view.f0, view.f1, k)
		if view.to then cam.Focus = out * CF(0, 0, -20) elseif k >= 1 then view = nil end
	end

	local a = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		s.t += dt
		if s.t >= s.T then table.remove(shakes, i) else a += s.p * (1 - s.t / s.T) ^ 2 end
	end
	for i = #kicks, 1, -1 do
		local q = kicks[i]
		q.t += dt
		if q.t > 0.4 then table.remove(kicks, i) else
			local k = q.t / 0.05
			local s = q.p * 0.6 * k * exp(1 - k)
			out += V3(q.x * s, 0, q.z * s)
		end
	end
	if a > 0.001 then
		a = min(1, a)
		seed += dt * 18
		local r = a * rad(2.6) -- шум обычно не больше половины
		out = out * CF(noise(seed, 1.3) * a * 1.3, noise(seed, 4.7) * a * 1.3, 0) * angles(noise(seed, 9.1) * r, noise(seed, 15.7) * r, noise(seed, 21.3) * r)
	end
	cam.CFrame = out
	wrote = cam.CFrame
end

function Cam.init()
	free()
	UserInput.InputChanged:Connect(function(io, processed)
		if io.UserInputType == Enum.UserInputType.MouseWheel and not processed then wheel(io.Position.Z) end
	end)
	UserInput.TouchPinch:Connect(function(_, _, _, _, processed) if not processed then wheel(0) end end)
end
function Cam.start()
	if Ctl.State then
		Ctl.State.playing:Connect(function(char)
			if not char then return end
			local z = Ctl.State.setting("zoom", nil)
			if type(z) == "number" then savedZoom = z end
			Cam.zoom = clamp(if type(z) == "number" then z else 34, NEAR, FAR)
			if Ctl.Hero and Ctl.Hero.root then body() end
		end)
	end
	if Ctl.Hero then
		Ctl.Hero.spawned:Connect(body)
		if Ctl.Hero.root then body() end
	end
end
return Cam
