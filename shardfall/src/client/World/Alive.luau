--!nonstrict
--[[ Подвижные детали построек по именам: Float парит, Cog вращается, Portal и Abyss дышат светом, Lava и Pool переливаются, огни с атрибутом Flicker мерцают.
a = Alive.new() · a:add(модель) · a:remove(модель) · a:step(dt) — двигает только то, что рядом и в кадре · a:clear() ]]
local Workspace = game:GetService("Workspace")
local Here = require(script.Parent.Here)
local Alive = {}
Alive.__index = Alive
local RANGE, LIGHTS = 250, 130
local sin, CF, A = math.sin, CFrame.new, CFrame.Angles
local WHITE = Color3.new(1, 1, 1)
local KIND = { Float = "move", Cog = "move", Portal = "glow", Abyss = "glow", Lava = "glow", Pool = "glow" }

function Alive.new() return setmetatable({ list = {}, turn = 0, parts = {}, cfs = {} }, Alive) end
function Alive:add(m)
	if self.list[m] then return end
	self.list[m] = { m = m, pos = m:GetPivot().Position }
end
function Alive:remove(m) self.list[m] = nil end
function Alive:clear() table.clear(self.list) end
-- детали собираются, когда модель впервые оказалась рядом
local function collect(e)
	e.move, e.glow, e.lights = {}, {}, {}
	local lo, hi, n = nil, nil, 0
	for _, d in e.m:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.Position
			lo, hi = if lo then lo:Min(p) else p, if hi then hi:Max(p) else p
			n += 1
			local kind = KIND[d.Name]
			if kind == "move" then
				local big = d.Size.Magnitude
				-- крупные глыбы плывут медленно, кристаллы — бодрее
				table.insert(e.move, { d, d.CFrame, cog = d.Name == "Cog", ph = p.X * 0.37 + p.Z * 0.23, k = math.clamp(4 / big, 0.12, 1), h = math.clamp(big * 0.05, 0.18, 0.9) })
			elseif kind == "glow" then table.insert(e.glow, { d, d.Color, ph = p.X * 0.1 + p.Z * 0.13, name = d.Name, last = -1 }) end
		elseif d:IsA("PointLight") and (d:GetAttribute("Flicker") or d.Parent and d.Parent.Name == "Torch") then
			table.insert(e.lights, { d, d.Brightness, ph = #e.lights * 2.7 + e.pos.X, on = true })
		end
	end
	if lo then e.pos, e.rad = (lo + hi) / 2, (hi - lo).Magnitude / 2 + 4 else e.rad = 6 end
	e.empty = #e.move == 0 and #e.glow == 0 and #e.lights == 0 and n > 0
end
function Alive:step()
	self.turn += 1
	local turn, t = self.turn, Here.t
	local f = Here.focus
	local parts, cfs, n = self.parts, self.cfs, 0
	local lamps = if Here.level == 1 then 70 else LIGHTS
	for m, e in self.list do
		if e.empty or not m.Parent then continue end
		-- дальние перепроверяем изредка
		if e.far and (turn + e.far) % 20 ~= 0 then continue end
		local dx, dz = e.pos.X - f.X, e.pos.Z - f.Z
		local d = math.sqrt(dx * dx + dz * dz)
		local r = e.rad or 40
		if d - r > RANGE then
			e.far = e.far or turn % 20
			continue
		end
		e.far = nil
		if not e.move then collect(e) end
		if not Here.seen(e.pos.X, e.pos.Y, e.pos.Z, e.rad) then continue end
		-- вдали — через кадр-другой
		if d - e.rad > 120 and (turn + (e.pos.X // 1)) % 3 ~= 0 then continue end
		for _, q in e.move do
			local p, c = q[1], q[2]
			n += 1
			parts[n] = p
			if q.cog then cfs[n] = c * A(0, 0, t * (if q.ph % 2 < 1 then 0.7 else -0.7))
			else cfs[n] = CF(c.X, c.Y + sin(t * (0.5 + q.k * 0.7) + q.ph) * q.h, c.Z) * A(0, t * q.k * 0.55 + q.ph, 0) * c.Rotation end
		end
		if turn % 4 == e.pos.X // 1 % 4 then
			for _, q in e.glow do
				local w = 0.5 + 0.5 * sin(t * (if q.name == "Lava" then 0.8 elseif q.name == "Pool" then 1.3 else 1.9) + q.ph)
				w = (w * (if q.name == "Pool" then 0.12 elseif q.name == "Lava" then 0.22 else 0.3)) // 0.02 * 0.02
				if w ~= q.last then
					q.last = w
					q[1].Color = q[2]:Lerp(WHITE, w)
				end
			end
		end
		if turn % 3 == e.pos.Z // 1 % 3 then
			local near = d - e.rad < lamps
			for _, q in e.lights do
				if near ~= q.on then
					q.on = near
					q[1].Enabled = near
				end
				if near then q[1].Brightness = q[2] * (0.88 + 0.1 * sin(t * 9.1 + q.ph) + 0.07 * sin(t * 17.3 + q.ph * 2.1)) end
			end
		end
	end
	if n > 0 then
		for i = n + 1, #parts do parts[i], cfs[i] = nil, nil end
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return Alive
