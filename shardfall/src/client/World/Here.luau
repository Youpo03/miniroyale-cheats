--!nonstrict
--[[ Где герой и камера в этом кадре, видно ли точку, сколько красоты потянет устройство. Обновляет World.step (Here.tick).
Here.pos — герой (nil, если его нет) · Here.root · Here.focus — вокруг чего строить мир (герой, а без него — камера) · Here.cam, Here.cf — камера
Here.level 1 слабое · 2 телефон · 3 компьютер · Here.seen(x, y, z, r) → в кадре? · Here.dist(x, z) → расстояние до focus ]]
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)

local Here = { t = 0, dt = 0, pos = nil :: Vector3?, root = nil :: BasePart?, focus = Vector3.zero, cam = Vector3.zero, cf = CFrame.new(), jump = false, moved = 9, level = 3 }
local tx, ty = 1, 1
local slow, dropT, drop = 1 / 60, 0, 0 -- среднее время кадра; на сколько ступеней убавили красоту

function Here.L(en, ru) return if Ctl.Loc.lang == "ru" then ru else en end
function Here.hero(): BasePart?
	if Ctl.Hero and Ctl.Hero.root and Ctl.Hero.root.Parent then return Ctl.Hero.root end
	local c = Ctl.player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: any
end
--- Ступень качества: настройка игрока, а в режиме auto — по устройству и по скорости кадров.
local function level(): number
	local q = if Ctl.State then Ctl.State.setting("quality", "auto") else "auto"
	if q == "low" then return 1 elseif q == "high" then return 3 end
	return math.max(1, (if UserInput.TouchEnabled and not UserInput.MouseEnabled then 2 else 3) - drop)
end
function Here.tick(dt: number)
	Here.t += dt
	Here.dt = dt
	local cam = Workspace.CurrentCamera
	if cam then
		local cf, v = cam.CFrame, cam.ViewportSize
		Here.cf, Here.cam = cf, cf.Position
		ty = math.tan(math.rad(cam.FieldOfView) / 2)
		tx = ty * v.X / math.max(1, v.Y)
	end
	local root = Here.hero()
	Here.root, Here.pos = root, root and root.Position or nil
	local f = Here.pos or Here.cam + Here.cf.LookVector * 45
	Here.jump = (f - Here.focus).Magnitude > 110 -- перенос: можно строить быстрее, экран всё равно сменился
	Here.moved = if Here.jump then 0 else Here.moved + dt -- секунд после переноса
	Here.focus = f
	-- кадры стабильно ниже 27 в секунду — убираем часть украшений, минуту всё плавно — возвращаем
	slow += (dt - slow) * 0.02
	dropT += dt
	if dropT > 8 and slow > 1 / 27 and drop < 2 then drop, dropT = drop + 1, 0 elseif dropT > 60 and slow < 1 / 50 and drop > 0 then drop, dropT = drop - 1, 0 end
	Here.level = level()
end
function Here.seen(x: number, y: number, z: number, r: number): boolean
	local p = Here.cf:PointToObjectSpace(Vector3.new(x, y, z))
	local d = -p.Z
	if d < -r then return false end
	return math.abs(p.X) < d * tx + r * 1.6 and math.abs(p.Y) < d * ty + r * 1.4
end
function Here.dist(x: number, z: number): number
	local f = Here.focus
	return math.sqrt((f.X - x) ^ 2 + (f.Z - z) ^ 2)
end
return Here
