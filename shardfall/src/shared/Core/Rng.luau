--!strict
-- Собственный воспроизводимый генератор (xorshift32): одинаковый результат на сервере, клиенте и в тестах.
local Rng = {}
Rng.__index = Rng

export type Rng = {
	float: (self: Rng, a: number?, b: number?) -> number,
	int: (self: Rng, a: number, b: number) -> number,
	chance: (self: Rng, p: number) -> boolean,
	pick: (self: Rng, list: { any }) -> any,
	weighted: (self: Rng, list: { any }, weight: string | ((any) -> number)) -> any,
	shuffle: (self: Rng, list: { any }) -> { any },
	sub: (self: Rng, tag: any) -> Rng,
	seed: number,
	s: number,
}

--- Хеш произвольных значений в целое число 1..2^32-1 (FNV-1a).
function Rng.hash(...: any): number
	local h = 2166136261
	for _, v in { ... } do
		local s = tostring(v)
		for i = 1, #s do
			h = bit32.bxor(h, string.byte(s, i))
			-- h * 16777619 mod 2^32 без потери точности
			local lo = bit32.band(h, 0xFFFF)
			local hi = bit32.rshift(h, 16)
			h = (lo * 16777619 + bit32.lshift(bit32.band(hi * 403, 0xFFFF), 16)) % 4294967296
		end
	end
	return if h == 0 then 1 else h
end

function Rng.new(seed: any): Rng
	local s = if type(seed) == "number" then bit32.band(math.floor(seed * 2654435.769) % 4294967296, 0xFFFFFFFF) else Rng.hash(seed)
	if s == 0 then s = 0x9E3779B9 end
	local self: any = setmetatable({ s = s, seed = s }, Rng)
	for _ = 1, 4 do self:float() end
	return self
end

function Rng.float(self: any, a: number?, b: number?): number
	local x = self.s
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.s = x
	local r = x / 4294967296
	if a then return a + ((b or 0) - a) * r end
	return r
end

function Rng.int(self: any, a: number, b: number): number
	return a + math.floor(self:float() * (b - a + 1))
end

function Rng.chance(self: any, p: number): boolean
	return self:float() < p
end

function Rng.pick(self: any, list: { any }): any
	return list[self:int(1, #list)]
end

function Rng.weighted(self: any, list: { any }, weight: any): any
	local isFn = type(weight) == "function"
	local total = 0
	for _, x in list do total += if isFn then weight(x) else (x[weight] or 1) end
	if total <= 0 then return nil end
	local r = self:float() * total
	for _, x in list do
		r -= if isFn then weight(x) else (x[weight] or 1)
		if r < 0 then return x end
	end
	return list[#list]
end

function Rng.shuffle(self: any, list: { any }): { any }
	for i = #list, 2, -1 do
		local j = self:int(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

--- Дочерний генератор: его последовательность не зависит от числа вызовов родителя.
function Rng.sub(self: any, tag: any): Rng
	return Rng.new(tostring(self.seed) .. "/" .. tostring(tag))
end

return Rng
