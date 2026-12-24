--!nonstrict
--[[ Скелет из деталей: кости с точками вращения и детали, привязанные к костям. Анимации считает клиент (Controllers/Anim) и двигает детали разом.
local r = Rig.new("wolf")            -- конструктор
r:bone("body", nil, CFrame)          -- кость: имя, родитель, положение относительно родителя
r:box("body", Vector3, CFrame, цвет) -- детали: box/ball/limb/… или mesh("body", "Имя", CFrame, {…})
local t = r:done()                   -- шаблон; t:spawn() -> экземпляр { model, parts, bones, … } ]]
local Kit = require(script.Parent.Kit)
local Rig = {}
Rig.__index = Rig
local CF, V3 = CFrame.new, Vector3.new

function Rig.new(kind: string)
	local model = Instance.new("Model")
	model.Name = kind
	return setmetatable({ kind = kind, model = model, bones = {}, index = {}, link = {}, offs = {}, info = {} }, Rig)
end
function Rig:bone(name: string, parent: string?, cf: CFrame)
	table.insert(self.bones, { name = name, parent = parent and self.index[parent] or 0, c0 = cf })
	self.index[name] = #self.bones
	return self
end
--- Привязывает уже созданную деталь к кости со сдвигом cf.
function Rig:add(bone: string, part, cf: CFrame)
	local i = self.index[bone] or error("нет кости " .. bone)
	table.insert(self.link, i)
	table.insert(self.offs, cf)
	part.Name = tostring(#self.link)
	part.Parent = self.model
	return part
end
function Rig:part(bone: string, size: Vector3, cf: CFrame, color, mat, o) return self:add(bone, Kit.part(nil, size, CF(), color, mat, o), cf) end
function Rig:mesh(bone: string, name: string, cf: CFrame, o) return self:add(bone, Kit.mesh(nil, name, CF(), o), if o and o.base then cf * CF(0, (o.size or Kit.size(name) * (o.s or 1)).Y / 2, 0) else cf) end

-- гранёные формы: перекрашенные камни дают «низкополигональный» вид без острых углов кубиков
local SHAPE = {
	box = { "Rock_Brick_Simple_05", "x" }, -- брусок со скошенными гранями (длинной стороной по X)
	block = { "Rock_Rectangle_04", "y" }, -- вытянутый гранёный блок (по Y)
	limb = { "Rock_Pillar_010", "y" },
	ball = { "Rock_Round_03", "y" },
	egg = { "Rock_Spike_04", "y" },
	drop = { "Rock_Spike_05", "y" },
	spike = { "Rock_Spike_03", "y" },
	horn = { "Obelisk_01", "y" },
	tusk = { "Bone_Spike_03", "y" },
	cone = { "Tree_Pine_Base_01", "y" },
	orb = { "GlowingOrb_05", "y" },
	gem = { "Gem_01", "y" },
	shard = { "Gem_03", "y" },
}
Rig.SHAPE = SHAPE
for k, s in SHAPE do
	Rig[k] = function(self, bone: string, size: Vector3, cf: CFrame, color, mat, o)
		o = if o then table.clone(o) else {}
		o.size, o.color, o.mat = size, color, mat or Enum.Material.SmoothPlastic
		o.base = nil
		return self:add(bone, Kit.mesh(nil, s[1], CF(), o), cf)
	end
end

--- Готовый шаблон. info: height, radius, anim, …
function Rig:done(info)
	for k, v in info or {} do self.info[k] = v end
	-- поза по умолчанию
	local w = Rig.solve(self, CF(), {})
	local ch = self.model:GetChildren()
	for i, p in ch do p.CFrame = w[self.link[i]] * self.offs[i] end
	self.model.PrimaryPart = ch[1]
	return self
end
--- Положения костей в мире. pose — { имя = CFrame } повороты относительно покоя.
function Rig.solve(t, root: CFrame, pose, out)
	out = out or {}
	for i, b in t.bones do
		local c = if b.parent == 0 then root * b.c0 else out[b.parent] * b.c0
		local p = pose[b.name]
		out[i] = if p then c * p else c
	end
	return out
end
--- Копия для показа: детали в том же порядке, что и в шаблоне.
function Rig:spawn(scale: number?)
	local m = self.model:Clone()
	local s = scale or 1
	local parts = m:GetChildren()
	local offs, bones = self.offs, self.bones
	if s ~= 1 then
		offs, bones = {}, {}
		for i, p in parts do
			p.Size *= s
			local o = self.offs[i]
			offs[i] = o.Rotation + o.Position * s
		end
		for i, b in self.bones do bones[i] = { name = b.name, parent = b.parent, c0 = b.c0.Rotation + b.c0.Position * s } end
	end
	return { model = m, parts = parts, offs = offs, link = self.link, bones = bones, index = self.index, info = self.info, scale = s, cfs = table.create(#parts) }
end
--- Ставит экземпляр в позу.
function Rig.apply(r, root: CFrame, pose, bulk: boolean?)
	r.world = Rig.solve(r, root, pose, r.world)
	local w, cfs, link, offs = r.world, r.cfs, r.link, r.offs
	for i = 1, #link do cfs[i] = w[link[i]] * offs[i] end
	if bulk then workspace:BulkMoveTo(r.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) else for i, p in r.parts do p.CFrame = cfs[i] end end
end
return Rig
