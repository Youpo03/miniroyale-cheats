--!nonstrict
--[[ Рассылка: боевые события (пачками 20 раз в секунду) и снимки положения существ (10 раз в секунду, ненадёжным каналом).
Событие — массив, первый элемент — вид. Получают только герои рядом с точкой события.
Снимок: u32 время (мс), далее по 11 байт: u16 id, i16 x, y, z (1/16 студа от начала пространства), u8 поворот, u8 здоровье, u8 состояние. ]]
local RS = game:GetService("ReplicatedStorage")
local Net = require(RS.Shared.Core.Net)
local Svc = require(script.Parent.Parent.Svc)

local Relay = {}
local R_EV, R_IN, R_OUT = 190, 165, 190
local out = {} -- hero -> список событий

local function push(h, ev)
	local l = out[h]
	if not l then
		l = {}
		out[h] = l
	end
	l[#l + 1] = ev
end
--- Событие для одного героя.
function Relay.to(h, ev) push(h, ev) end
--- Событие для всех героев рядом с точкой. except — кого пропустить.
function Relay.near(space, x: number, z: number, ev, except)
	if not space then return end
	for _, h in space.heroes do
		if h ~= except then
			local dx, dz = h.x - x, h.z - z
			if dx * dx + dz * dz < R_EV * R_EV then push(h, ev) end
		end
	end
end
function Relay.space(space, ev) for _, h in space.heroes do push(h, ev) end end

--- Числа урона для героя: [id, величина, вид, …]. вид: 0 обычный, 1 крит, 2 периодический, 3 по герою, 4 блок, 5 уклонение, 6 лечение, 7 иммунитет; +10*стихия
function Relay.dmg(h, id: number, amount: number, kind: number)
	local d = h.dmgOut
	if not d then
		d = {}
		h.dmgOut = d
	end
	local n = #d
	if n > 240 then return end
	d[n + 1], d[n + 2], d[n + 3] = id, math.floor(amount * 10 + 0.5) / 10, kind
end

function Relay.flush()
	for _, sp in Svc.Space.all do
		for _, h in sp.heroes do
			if h.dmgOut then
				push(h, { "dmg", h.dmgOut })
				h.dmgOut = nil
			end
		end
	end
	if next(out) == nil then return end
	local o = out
	out = {}
	for h, l in o do if h.player.Parent then Net.fire(h.player, "Ev", l) end end
end

---------------------------------------------------------------- кто кого видит
local function info(a)
	return { a.id, a.def.id, a.lvl, math.floor(a.x * 10) / 10, math.floor((a.y or 0) * 10) / 10, math.floor(a.z * 10) / 10, math.floor((a.yaw or 0) * 100) / 100, math.floor(a.hp / a.maxHp * 1000) / 1000, a.size, a.team, a.traits or false, a.owner and a.owner.player and a.owner.player.UserId or false, a.tag or false }
end
Relay.info = info
function Relay.interest(only)
	for _, sp in if only then { only } else Svc.Space.all do
		for _, h in sp.heroes do
			local seen = h.seen
			local add, gone = nil, nil
			for id, a in seen do
				local dx, dz = a.x - h.x, a.z - h.z
				if a.space ~= sp or (dx * dx + dz * dz > R_OUT * R_OUT and not a.boss) then
					seen[id] = nil
					gone = gone or {}
					table.insert(gone, id)
				end
			end
			-- в мире смотрим только ближние клетки, в подземелье проще перебрать всех
			for _, a in if sp.kind == "world" then sp:near(h.x, h.z, R_IN) else sp.actors do
				local id = a.id
				if a.kind ~= "player" and not seen[id] and not a.dead then
					local dx, dz = a.x - h.x, a.z - h.z
					if dx * dx + dz * dz < R_IN * R_IN then
						seen[id] = a
						add = add or {}
						table.insert(add, info(a))
					end
				end
			end
			if gone then push(h, { "gone", gone }) end
			if add then push(h, { "ents", add }) end
		end
	end
end
--- Гибель: событие тем, кто видел, без обычного «исчез».
function Relay.died(a, killer)
	for _, h in a.space.heroes do
		if h.seen[a.id] then
			h.seen[a.id] = nil
			push(h, { "die", a.id, killer and killer.player.UserId or false, math.floor(a.x * 10) / 10, math.floor(a.z * 10) / 10 })
		end
	end
end
--- Сразу забыть всё, что видел герой (смена пространства).
function Relay.reset(h)
	h.seen = {}
	push(h, { "clear" })
end

local tick = 0
local PER = 82
function Relay.snaps()
	tick += 1
	local now = math.floor(Svc.Clock.now * 1000) % 4294967296
	for _, sp in Svc.Space.all do
		local ox, oy, oz = sp.ox, sp.oy or 0, sp.oz
		for _, h in sp.heroes do
			local list = {}
			for id, a in h.seen do
				if not a.dead and (a.moved or 0) >= tick - 2 or (id + tick) % 12 == 0 and not a.dead then list[#list + 1] = a end
			end
			local n = #list
			local i = 1
			while i <= n do
				local c = math.min(PER, n - i + 1)
				local b = buffer.create(4 + c * 11)
				buffer.writeu32(b, 0, now)
				for k = 0, c - 1 do
					local a = list[i + k]
					local o = 4 + k * 11
					buffer.writeu16(b, o, a.id)
					buffer.writei16(b, o + 2, math.clamp((a.x - ox) * 16, -32767, 32767))
					buffer.writei16(b, o + 4, math.clamp((a.y - oy) * 16, -32767, 32767))
					buffer.writei16(b, o + 6, math.clamp((a.z - oz) * 16, -32767, 32767))
					buffer.writeu8(b, o + 8, (a.yaw or 0) / 6.283185 % 1 * 255)
					buffer.writeu8(b, o + 9, math.clamp(math.ceil(a.hp / a.maxHp * 255), 0, 255))
					buffer.writeu8(b, o + 10, a.state or 0)
				end
				Net.snap(h.player, b)
				i += c
			end
		end
	end
end
--- Отметить, что положение, здоровье или состояние изменились и должны попасть в снимок.
function Relay.mark(a) a.moved = tick + 1 end

function Relay.start()
	Svc.Clock.every(0.05, Relay.flush)
	Svc.Clock.every(0.25, function() Relay.interest() end)
	Svc.Clock.every(0.1, Relay.snaps)
end
return Relay
