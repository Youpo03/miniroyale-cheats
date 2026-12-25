--!nonstrict
--[[ Плавно делает прозрачным то, что заслонило героя. Каждый такт: f:tick(), затем f:want(деталь, 0..1) для заслоняющих; остальные возвращаются сами.
f:step(dt) каждый кадр · f:clear() вернуть всё сразу · Fade.box(cf, size, a, b, запас) — пересекает ли отрезок a→b коробку ]]
local Fade = {}
Fade.__index = Fade

function Fade.new(rate: number?)
	return setmetatable({ rate = rate or 5, turn = 0, cur = {}, goal = {}, stamp = {} }, Fade)
end
function Fade:tick() self.turn += 1 end
function Fade:want(p, k: number)
	if not self.cur[p] then self.cur[p] = 0 end
	if self.stamp[p] ~= self.turn or self.goal[p] < k then self.goal[p] = k end
	self.stamp[p] = self.turn
end
function Fade:step(dt: number)
	local cur, turn = self.cur, self.turn
	local d = self.rate * dt
	for p, v in cur do
		local g = if self.stamp[p] == turn then self.goal[p] else 0
		if v ~= g then
			v = if v < g then math.min(g, v + d) else math.max(g, v - d)
			cur[p] = v
			p.LocalTransparencyModifier = v
		end
		if v == 0 and g == 0 then cur[p], self.goal[p], self.stamp[p] = nil, nil, nil end
	end
end
function Fade:clear()
	for p in self.cur do p.LocalTransparencyModifier = 0 end
	table.clear(self.cur) table.clear(self.goal) table.clear(self.stamp)
end
function Fade.box(cf: CFrame, size: Vector3, a: Vector3, b: Vector3, pad: number): boolean
	local p, q = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = q - p
	local t0, t1 = 0, 1
	for i = 1, 3 do
		local s, v, h
		if i == 1 then s, v, h = p.X, d.X, size.X / 2 + pad elseif i == 2 then s, v, h = p.Y, d.Y, size.Y / 2 + pad else s, v, h = p.Z, d.Z, size.Z / 2 + pad end
		if math.abs(v) < 1e-6 then
			if math.abs(s) > h then return false end
		else
			local u, w = (-h - s) / v, (h - s) / v
			if u > w then u, w = w, u end
			t0, t1 = math.max(t0, u), math.min(t1, w)
			if t0 > t1 then return false end
		end
	end
	return true
end
return Fade
