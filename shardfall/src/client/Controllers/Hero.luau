--!nonstrict
--[[ Свой герой: тело, запасы, временные эффекты и все перемещения, которые клиент исполняет сам.
model, root, hum, alive, hp, maxHp, mp, maxMp, barrier, maxBarrier, reserve, walk, buffs{id→{t=до, n, v, t0=всего}} · pos() → Vector3 | nil
spawned Signal(model) · changed Signal("vitals" | "buffs" | "dead")
flag("stun"|"freeze"|"root"|…) → сколько секунд ещё действует (0 — нет) · spend(мана) → метка, refund(метка) — расход до ответа сервера
face(yaw, сек) — повернуться и держать поворот · drag — доля замедления (луч, вихрь) · sees(x, z) — нет ли стены до точки · reach(dx, dz, len) — сколько до стены
dash(dx, dz, длина, сек, yaw?) · leap(x, z, сек) · dodge(dx, dz) → сек · halt() — прервать · moving — что исполняется · left() → сколько ещё занят им
Сервер верит телу в пределах допуска (Services/Hero.track): рывки и прыжки идут по земле до стены, обрыва или глубокой воды, как и там. ]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local S = Ctl.Shared
local Data = Ctl.Data
local Signal = require(S.Core.Signal)
local Util = require(S.Core.Util)
local WorldMap = require(S.Game.WorldMap)
local sqrt, exp, min, max, abs, floor, clamp = math.sqrt, math.exp, math.min, math.max, math.abs, math.floor, math.clamp
local V3, CF, angles, ZERO = Vector3.new, CFrame.new, CFrame.Angles, Vector3.zero
local State = Enum.HumanoidStateType

local Hero = {
	model = nil :: Model?, root = nil :: BasePart?, hum = nil :: Humanoid?, alive = false,
	hp = 1, maxHp = 1, mp = 0, maxMp = 1, barrier = 0, maxBarrier = 0, reserve = 0, walk = 16,
	buffs = {}, drag = 0, moving = nil :: any,
	lat = 0.05, -- путь сообщения до сервера, сек
	spawned = Signal.new(), changed = Signal.new(),
}
local STEP = 2 -- через сколько студов берём высоту земли под путём
local DODGE_LEN, DODGE_T = 25, 0.34
local hip = 3 -- от ног до середины корня
local floorY = 0 -- последняя высота, на которую поставил сервер (пол подземелья)
local mv -- текущее перемещение
local hs = table.create(40, 0) -- высоты под его путём
local lastKind, lastT = nil, -10 -- последнее начатое перемещение: сервер подтвердит его своим событием
local pushX, pushZ = 0, 0
local faceYaw, faceT = 0, 0
local hold, early, fresh -- ждём землю после переноса; перенос пришёл раньше тела; тело только что появилось
local jumpOn = nil
local flags = {}
local serverHp, serverMp, spent, spentN = 1, 0, {}, 0
local bud, bx, bz = 60, 0, 0 -- запас хода, который даёт сервер
local jumpT = -9 -- когда тело переставили далеко
local latT = -100

local function inDungeon(): boolean return Ctl.player:GetAttribute("Dungeon") ~= nil end
--- Рельефа и построек нет (проверки): лучи бесполезны, высоту даёт формула мира.
local function bare(): boolean return Workspace:GetAttribute("NoGround") == true and not inDungeon() end
function Hero.pos(): Vector3?
	local r = Hero.root
	return if r and r.Parent then r.Position else nil
end

---------------------------------------------------------------- земля и стены
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
solid.IgnoreWater = true
local function bodies()
	local l = {}
	for _, p in Players:GetPlayers() do if p.Character then table.insert(l, p.Character) end end
	solid.FilterDescendantsInstances = l
end
--- Высота земли у точки; y — примерная высота ног. nil — пустота.
local function ground(x: number, z: number, y: number): number?
	if not bare() then
		local hit = Workspace:Raycast(V3(x, y + 5, z), V3(0, -17, 0), solid)
		if hit then return hit.Position.Y end
	end
	local W = Ctl.World
	local g = W and W.ground and W.ground(x, z, y)
	if g then return g end
	if inDungeon() then
		local D = Ctl.Dungeon
		return D and D.height and D.height(x, z) or floorY
	end
	return WorldMap.height(x, z)
end
--- Расстояние до стены вдоль направления или nil. Пологий склон — не стена; air — прыжок: ямы и утварь не мешают.
local function wall(o: Vector3, dx: number, dz: number, len: number, air: boolean?): number?
	local from = 0
	for _ = 1, 5 do
		local hit = Workspace:Raycast(o + V3(dx * from, 0, dz * from), V3(dx * (len - from), 0, dz * (len - from)), solid)
		if not hit then return nil end
		local at, n = from + hit.Distance, hit.Instance.Name
		if hit.Normal.Y < 0.5 and not (air and (n == "Pit" or n == "Prop")) then return at end
		from = at + 0.1
		if from >= len then return nil end
	end
	return nil
end
function Hero.sees(x: number, z: number): boolean
	local p = Hero.pos()
	if not p or bare() then return true end
	local dx, dz = x - p.X, z - p.Z
	local l = sqrt(dx * dx + dz * dz)
	return l < 3 or wall(p + V3(0, 1, 0), dx / l, dz / l, l - 1.5, true) == nil
end
--- Сколько до стены вдоль направления, но не больше len (длина луча).
function Hero.reach(dx: number, dz: number, len: number): number
	local p = Hero.pos()
	return if p and not bare() then wall(p, dx, dz, len, true) or len else len
end
--- Сколько из len можно пройти по земле от точки; заодно запоминает высоты под путём.
local function scan(px: number, pz: number, feet: number, dx: number, dz: number, len: number): number
	local y = ground(px, pz, feet) or feet
	hs[1] = y
	local free, clear, sea = len, not bare(), not inDungeon()
	for i = 1, math.ceil(len / STEP) do
		local a, b = (i - 1) * STEP, min(len, i * STEP)
		if clear then
			-- два луча по бокам тела
			for s = -0.9, 0.9, 1.8 do
				local at = wall(V3(px + dx * a - dz * s, y + 2.4, pz + dz * a + dx * s), dx, dz, b - a + 1.7)
				if at then free = min(free, max(0, a + at - 1.8)) end
			end
		end
		local g = ground(px + dx * b, pz + dz * b, y)
		if not g or abs(g - y) > 1.3 * (b - a) + 0.2 or sea and g < WorldMap.SEA - 2.6 then free = min(free, a) end
		hs[i + 1] = g or y
		hs[i + 2] = hs[i + 1]
		if free < len then break end
		y = g :: number
	end
	return free
end

---------------------------------------------------------------- перемещения
local function put(x: number, y: number, z: number, yaw: number, v: Vector3)
	local root = Hero.root :: BasePart
	root.CFrame = CF(x, y, z) * angles(0, yaw, 0)
	root.AssemblyLinearVelocity = v
	root.AssemblyAngularVelocity = ZERO
end
local function facing(): number return Util.yawOf((Hero.root :: BasePart).CFrame.LookVector) end
local function allow(n: number) bud += n end

--- Закончить перемещение здесь и сейчас.
function Hero.halt()
	local m = mv
	if not m then return end
	mv, Hero.moving = nil, nil
	local root, hum = Hero.root, Hero.hum
	if not root or not root.Parent or not hum then return end
	hum:ChangeState(State.Running)
	-- скорость гасим; после уклонения на бегу герой продолжает бежать
	local d = hum.MoveDirection
	root.AssemblyLinearVelocity = if m.kind == "dodge" and Hero.alive and d.Magnitude > 0.1 then d * hum.WalkSpeed else ZERO
	root.AssemblyAngularVelocity = ZERO
end
local function begin(kind: string, T: number, yaw: number)
	local root, hum = Hero.root, Hero.hum
	if not root or not root.Parent or not hum or not Hero.alive or hold then return nil end
	Hero.halt()
	bodies()
	pushX, pushZ = 0, 0
	local p = root.Position
	mv = { kind = kind, t = 0, T = T, u0 = 0, yaw = yaw, x = p.X, y = p.Y - hip, z = p.Z, px = p.X, py = p.Y, pz = p.Z }
	Hero.moving = mv
	lastKind, lastT = kind, os.clock()
	hum.AutoRotate = false
	hum:ChangeState(State.Physics)
	return mv
end
local function slide(kind: string, dx: number, dz: number, len: number, T: number, yaw: number, k: number)
	local m = begin(kind, T, yaw)
	if not m then return end
	m.dx, m.dz, m.d0, m.k = dx, dz, 0, k
	m.len = scan(m.x, m.z, m.y, dx, dz, len)
	m.lift = m.y - hs[1] -- начали в воздухе: плавно опускаемся
end
--- Рывок по земле. yaw — куда смотреть (отскок назад не разворачивает).
function Hero.dash(dx: number, dz: number, len: number, sec: number, yaw: number?)
	allow(len + 10)
	slide("dash", dx, dz, len, clamp(sec, 0.16, 0.45), yaw or Util.yawOf(V3(dx, 0, dz)), 0.45)
end
function Hero.dodge(dx: number, dz: number): number
	allow(34)
	-- в конце скорость равна обычному бегу: движение не «спотыкается»
	local hum = Hero.hum
	local run = if hum and hum.MoveDirection.Magnitude > 0.1 then clamp(Hero.walk * DODGE_T / DODGE_LEN, 0.1, 0.5) else 0.05
	slide("dodge", dx, dz, DODGE_LEN, DODGE_T, Util.yawOf(V3(dx, 0, dz)), run)
	return DODGE_T
end
--- Прыжок по дуге в точку.
function Hero.leap(x: number, z: number, sec: number)
	local root = Hero.root
	if not root then return end
	local dx, dz = x - root.Position.X, z - root.Position.Z
	local len = sqrt(dx * dx + dz * dz)
	allow(len + 14)
	local m = begin("leap", max(0.2, sec), if len > 0.5 then Util.yawOf(V3(dx, 0, dz)) else facing())
	if not m then return end
	if len > 0.5 and not bare() then
		local at = wall(V3(m.x, m.y + 6, m.z), dx / len, dz / len, len + 2, true)
		if at and at - 2 < len then
			local k = max(0, at - 2) / len
			x, z, len = m.x + dx * k, m.z + dz * k, len * k
		end
	end
	m.ex, m.ez, m.ey = x, z, ground(x, z, m.y) or m.y
	m.top = clamp(len * 0.28, 4, 10)
end
--- Сколько ещё герой занят перемещением: самый конец уклонения можно прервать приёмом.
function Hero.left(): number
	local m = mv
	if hold then return 0.1 end
	return if not m then 0 else max(0, m.T * (if m.kind == "dodge" then 0.85 else 0.95) - m.t)
end

local function stepMove(dt: number)
	local m = mv
	m.t += dt
	local u = min(1, m.t / m.T)
	local q = (u - m.u0) / max(1e-3, 1 - m.u0)
	local x, y, z
	if m.kind == "leap" then
		x, z = m.x + (m.ex - m.x) * q, m.z + (m.ez - m.z) * q
		y = m.y + (m.ey - m.y) * q + 4 * m.top * u * (1 - u)
		local g = ground(x, z, y)
		if g and y < g and g - y < 4 then y = g end -- гребень выше дуги
	else
		local d = m.d0 + (m.len - m.d0) * (m.k * q + (1 - m.k) * (1 - (1 - q) ^ 2))
		x, z = m.x + m.dx * d, m.z + m.dz * d
		local i = floor(d / STEP)
		local h = hs[i + 1]
		y = h + (hs[i + 2] - h) * (d / STEP - i) + m.lift * (1 - u) ^ 2
	end
	y += hip
	local k = 1 / max(dt, 1 / 240)
	local yaw = facing()
	put(x, y, z, yaw + Util.angleDiff(yaw, m.yaw) * (1 - exp(-32 * dt)), V3(clamp((x - m.px) * k, -160, 160), clamp((y - m.py) * k, -120, 120), clamp((z - m.pz) * k, -160, 160)))
	m.px, m.py, m.pz = x, y, z
	if u >= 1 then Hero.halt() end
end
local function stepPush(dt: number)
	local l = sqrt(pushX * pushX + pushZ * pushZ)
	if l < 0.05 or not Hero.alive then
		pushX, pushZ = 0, 0
		return
	end
	local root = Hero.root :: BasePart
	local s = l * (1 - exp(-14 * dt))
	local dx, dz, p = pushX / l, pushZ / l, root.Position
	pushX, pushZ = pushX - dx * s, pushZ - dz * s
	if not bare() then
		local at = wall(p, dx, dz, s + 1.6)
		if at then
			s = min(s, max(0, at - 1.6))
			pushX, pushZ = 0, 0
		end
	end
	local feet = p.Y - hip
	local g = ground(p.X + dx * s, p.Z + dz * s, feet)
	if not g or g > feet + 3 or g < feet - 7 then -- на уступ не толкаем и с обрыва не сбрасываем
		pushX, pushZ = 0, 0
		return
	end
	root.CFrame += V3(dx * s, max(0, g - feet), dz * s)
end
--- Повернуться к углу и держать его sec секунд (приём направлен туда, даже если ноги бегут в другую сторону).
function Hero.face(yaw: number, sec: number)
	faceYaw, faceT = yaw, max(faceT, os.clock() + sec)
end
local function stepFace(dt: number, free: boolean)
	local hum, root = Hero.hum :: Humanoid, Hero.root :: BasePart
	local on = free and os.clock() < faceT
	local auto = free and not on
	if hum.AutoRotate ~= auto then hum.AutoRotate = auto end
	if not on then return end
	local yaw = facing()
	local d = Util.angleDiff(yaw, faceYaw)
	if abs(d) > 0.01 then root.CFrame = CF(root.Position) * angles(0, yaw + d * (1 - exp(-28 * dt)), 0) end
end

--- Сервер поставил героя в точку.
local function place(x: number, y: number, z: number, yaw: number)
	local root = Hero.root
	floorY = y
	if not root or not root.Parent then
		early = { x, y, z, yaw, os.clock() }
		return
	end
	-- тело сервер двигает ещё до этого сообщения: сравниваем с тем местом, где видели себя в прошлом кадре
	local far = sqrt((bx - x) ^ 2 + (bz - z) ^ 2) > 60 or os.clock() - jumpT < 1
	Hero.halt()
	pushX, pushZ, faceT = 0, 0, 0
	bud, bx, bz = 60, x, z
	put(x, y + 3.2, z, yaw, ZERO)
	if far and Ctl.Input then Ctl.Input.release() end
	if (far or fresh) and Ctl.Cam and Ctl.Cam.snap then Ctl.Cam.snap(yaw) end
	-- земля могла ещё не подгрузиться: держим тело, пока её нет
	hold = if (far or fresh) and Workspace:GetAttribute("NoGround") ~= true then { x = x, y = y + 3.2, z = z, yaw = yaw, till = os.clock() + 6, nextT = 0 } else nil
	fresh = nil
end
local function stepHold(): boolean
	local now = os.clock()
	if now > hold.nextT then
		hold.nextT = now + 0.1
		bodies()
		if now > hold.till or Workspace:Raycast(V3(hold.x, hold.y + 3, hold.z), V3(0, -14, 0), solid) then
			hold = nil
			return false
		end
	end
	put(hold.x, hold.y, hold.z, hold.yaw, ZERO)
	return true
end

---------------------------------------------------------------- запасы и эффекты
function Hero.flag(name: string): number return max(0, (flags[name] or 0) - Ctl.now()) end
--- Измеренная задержка до сервера (Skill узнаёт её из ответов о перезарядке).
function Hero.heard(sec: number)
	Hero.lat += (clamp(sec, 0, 0.4) - Hero.lat) * 0.3
	latT = os.clock()
end
local function mana()
	local s = 0
	for _, q in spent do s += q.n end
	Hero.mp = max(0, serverMp - s)
end
--- Приём отправлен: мана тратится сразу, а не после ответа сервера.
function Hero.spend(n: number): number?
	if n <= 0 then return nil end
	spentN += 1
	spent[spentN] = { n = n, t = Ctl.now() }
	mana()
	Hero.changed:Fire("vitals")
	return spentN
end
function Hero.refund(id: number?)
	if not id or not spent[id] then return end
	spent[id] = nil
	mana()
	Hero.changed:Fire("vitals")
end
local function settle(age: number): boolean
	local t, any = Ctl.now() - age, false
	for id, q in spent do
		if q.t < t then
			spent[id] = nil
			any = true
		end
	end
	return any
end
local function vitals(hp, maxHp, mp, maxMp, barrier, maxBarrier, walk, reserve)
	local loss = if maxHp == Hero.maxHp then (Hero.hp - hp) / maxHp else 0
	if Hero.alive and loss > 0.18 and Ctl.Cam then Ctl.Cam.shake(min(0.6, 0.15 + loss * 0.7), 0.28) end
	serverHp, serverMp = hp, mp
	Hero.hp, Hero.maxHp, Hero.maxMp = if Hero.alive then hp else 0, maxHp, maxMp
	settle(Hero.lat * 2 + 0.03) -- эти траты сервер уже учёл
	mana()
	Hero.barrier, Hero.maxBarrier, Hero.walk, Hero.reserve = barrier, maxBarrier, walk, reserve
	Hero.changed:Fire("vitals")
end
local function setBuffs(list)
	table.clear(Hero.buffs)
	table.clear(flags)
	for _, b in list do
		Hero.buffs[b[1]] = { t = b[2], n = b[3], v = b[4], t0 = b[5] }
		local d = Data.buffs[b[1]]
		if d and d.flag then flags[d.flag] = max(flags[d.flag] or 0, b[2]) end
	end
	Hero.changed:Fire("buffs")
end
local function setAlive(v: boolean)
	if Hero.alive == v then return end
	if not v then
		Hero.halt()
		Hero.hp, Hero.barrier, Hero.drag = 0, 0, 0
		pushX, pushZ, faceT = 0, 0, 0
		table.clear(spent)
		table.clear(flags)
		if Ctl.Input then Ctl.Input.release() end
	else Hero.hp = serverHp end
	Hero.alive = v
	Hero.changed:Fire("dead")
end

---------------------------------------------------------------- тело
local function onChar(model: Model)
	local root = model:WaitForChild("HumanoidRootPart", 20) :: BasePart?
	local hum = model:WaitForChild("Humanoid", 20) :: Humanoid?
	if not root or not hum or Ctl.player.Character ~= model or Hero.model == model then return end
	mv, Hero.moving, hold, jumpOn, fresh = nil, nil, nil, nil, true
	Hero.model, Hero.root, Hero.hum = model, root, hum
	hip = clamp(hum.HipHeight + root.Size.Y / 2, 2.6, 4)
	bx, bz = root.Position.X, root.Position.Z
	-- толчки и столкновения не должны ронять героя
	hum:SetStateEnabled(State.FallingDown, false)
	hum:SetStateEnabled(State.Ragdoll, false)
	Hero.alive = Ctl.player:GetAttribute("Dead") ~= true
	bodies()
	Hero.spawned:Fire(model)
	Hero.changed:Fire("dead")
	if early and os.clock() - early[5] < 8 then place(early[1], early[2], early[3], early[4]) end
	early = nil
end
local function noChar(model)
	if Hero.model ~= model then return end
	mv, Hero.moving, hold = nil, nil, nil
	Hero.model, Hero.root, Hero.hum = nil, nil, nil
	if Ctl.Input then Ctl.Input.release() end
end

function Hero.init()
	local me = Ctl.uid
	Ctl.ev("v", vitals)
	Ctl.ev("buffs", setBuffs)
	Ctl.ev("push", function(dx, dz)
		if not Hero.alive or mv then return end
		allow(sqrt(dx * dx + dz * dz) + 4)
		pushX, pushZ = pushX + dx, pushZ + dz
	end)
	-- свои рывок и прыжок уже идут: сервер лишь уточняет, где они кончатся
	Ctl.ev("dash", function(uid, _, x1, z1, x2, z2, sec)
		if uid ~= me then return end
		local dx, dz = x2 - x1, z2 - z1
		local len = sqrt(dx * dx + dz * dz)
		if lastKind == "dash" and os.clock() - lastT < 1.2 then
			local m = mv
			if not m or m.kind ~= "dash" or len > m.len - 6 then return end
			local d = sqrt((m.px - m.x) ^ 2 + (m.pz - m.z) ^ 2)
			if len < d + 1 then return end
			m.u0, m.d0, m.len = min(0.98, m.t / m.T), d, len
		elseif len > 1 and Hero.root then Hero.dash(dx / len, dz / len, len, sec, facing()) end
	end)
	Ctl.ev("leap", function(uid, _, _, x2, z2, sec)
		if uid ~= me then return end
		if lastKind ~= "leap" or os.clock() - lastT > 1.2 then
			Hero.leap(x2, z2, sec * 0.8)
			return
		end
		local m = mv
		if not m or m.kind ~= "leap" or (m.ex - x2) ^ 2 + (m.ez - z2) ^ 2 < 1 then return end
		local u = min(0.98, m.t / m.T)
		m.x, m.z, m.y = m.px, m.pz, m.py - hip - 4 * m.top * u * (1 - u)
		m.u0, m.ex, m.ez, m.ey = u, x2, z2, ground(x2, z2, m.ey) or m.ey
	end)
	-- высшее умение тени: удар за ударом герой оказывается у новой цели
	Ctl.ev("flick", function(uid, x, z, id)
		local root = Hero.root
		if uid ~= me or not root or not Hero.alive then return end
		local dx, dz = x - root.Position.X, z - root.Position.Z
		local d = max(0.01, sqrt(dx * dx + dz * dz))
		local e = Ctl.Entities and Ctl.Entities.get and Ctl.Entities.get(id)
		local len = d - (e and e.radius or 2) - 2.4
		local yaw = Util.yawOf(V3(dx, 0, dz))
		Hero.face(yaw, 0.25)
		-- за стену и дальше допуска сервера не прыгаем: иначе он вернёт героя назад
		if len > 1 and len < bud - 12 and Hero.sees(x, z) then slide("flick", dx / d, dz / d, len, 0.07, yaw, 1) end
	end)
	Ctl.Net.on("Place", place)
	Ctl.Net.on("Dead", function() setAlive(false) end)
	Ctl.Net.on("Alive", function() setAlive(true) end)
	Ctl.player:GetAttributeChangedSignal("Dead"):Connect(function() setAlive(Ctl.player:GetAttribute("Dead") ~= true) end)
	Ctl.player.CharacterAdded:Connect(onChar)
	Ctl.player.CharacterRemoving:Connect(noChar)
	-- в прыжке тело проходит над ямами и утварью: столкновения выключаем на время полёта (Humanoid сам вернёт их)
	RunService.PreSimulation:Connect(function()
		if mv and mv.kind == "leap" and Hero.model then
			for _, p in Hero.model:GetChildren() do if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end end
		end
	end)
end
function Hero.start()
	local c = Ctl.player.Character
	if c and Hero.model ~= c then onChar(c) end
end

function Hero.step(dt: number)
	local root, hum = Hero.root, Hero.hum
	if not root or not hum or not root.Parent then return end
	local p = root.Position
	local moved = sqrt((p.X - bx) ^ 2 + (p.Z - bz) ^ 2)
	bud, bx, bz = max(0, min(70 + Hero.walk, bud + Hero.walk * 1.5 * dt) - moved), p.X, p.Z
	if moved > 60 then
		-- перенесли: старое движение тянуло бы обратно
		jumpT = os.clock()
		Hero.halt()
	end
	if hold and stepHold() then return end
	local free = Hero.alive and Hero.flag("stun") == 0 and Hero.flag("freeze") == 0
	local speed = if not free or Hero.flag("root") > 0 then 0 else Hero.walk * (1 - Hero.drag)
	if abs(hum.WalkSpeed - speed) > 0.01 then hum.WalkSpeed = speed end
	-- на телефоне прыжка нет: его кнопка мешала бы боевым
	local jump = free and not (Ctl.Input and Ctl.Input.mode == "touch")
	if jump ~= jumpOn then
		jumpOn = jump
		hum:SetStateEnabled(State.Jumping, jump)
		hum.AutoJumpEnabled = false
	end
	if mv then stepMove(dt) else
		if pushX ~= 0 or pushZ ~= 0 then stepPush(dt) end
		stepFace(dt, free)
	end
end
local turn = 0
function Hero.slow()
	if next(spent) ~= nil and settle(max(0.45, Hero.lat * 4)) then
		mana()
		Hero.changed:Fire("vitals")
	end
	turn += 1
	if turn % 20 ~= 0 then return end
	-- раз в две секунды: чужие герои не должны толкать и загораживать дорогу
	if os.clock() - latT > 30 then Hero.lat = clamp(Ctl.player:GetNetworkPing(), 0.01, 0.3) end
	bodies()
	for _, pl in Players:GetPlayers() do
		if pl ~= Ctl.player and pl.Character then
			for _, q in pl.Character:GetChildren() do if q:IsA("BasePart") and q.CanCollide then q.CanCollide = false end end
		end
	end
end
return Hero
