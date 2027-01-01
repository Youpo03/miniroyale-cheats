--!nonstrict
--!native
--!optimize 2
--[[ Маленький распаковщик JPEG (обычный, 8 бит, без перезапусков) для встроенной карты мира.
Jpeg.unpack(куски текста, байт, pause) → buffer — из печатных знаков обратно в файл (13 бит на пару знаков, как в tools/map_paint.py)
Jpeg.decode(файл, pause, row(y, h, пиксели RGBA)) → ширина, высота — строками по мере готовности. pause() зовётся часто: там можно уступить кадр. ]]
local Jpeg = {}
local r8, w8, w32 = buffer.readu8, buffer.writeu8, buffer.writeu32
local band, rshift, lshift = bit32.band, bit32.rshift, bit32.lshift
local floor = math.floor

function Jpeg.unpack(parts: { string }, bytes: number, pause)
	local code = {}
	local k = 0
	for c = 33, 126 do
		if c ~= 34 and c ~= 92 then
			code[c] = k
			k += 1
		end
	end
	local out = buffer.create(bytes)
	local at, acc, bits = 0, 0, 0
	for _, s in parts do
		for i = 1, #s, 2 do
			acc += (code[string.byte(s, i)] + code[string.byte(s, i + 1)] * 92) * 2 ^ bits
			bits += 13
			while bits >= 8 do
				if at < bytes then w8(out, at, acc % 256) end
				at += 1
				acc //= 256
				bits -= 8
			end
			if i % 512 == 1 then pause() end
		end
	end
	return out
end

local ZIG = { 0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63 }
-- косинусы для прямого одномерного преобразования
local COS = {}
for x = 0, 7 do for u = 0, 7 do COS[x * 8 + u + 1] = (if u == 0 then math.sqrt(0.125) else 0.5) * math.cos((2 * x + 1) * u * math.pi / 16) end end

function Jpeg.decode(data: buffer, pause, row): (number, number)
	local p = 2
	local quant, huff = {}, {}
	local W, H, comps = 0, 0, {}
	local function u16(a: number): number return r8(data, a) * 256 + r8(data, a + 1) end
	while true do
		local m, len = r8(data, p + 1), u16(p + 2)
		local a = p + 4
		local stop = p + 2 + len
		if m == 0xDB then
			while a < stop do
				local t = {}
				local id = band(r8(data, a), 15)
				for i = 1, 64 do t[ZIG[i] + 1] = r8(data, a + i) end
				quant[id] = t
				a += 65
			end
		elseif m == 0xC4 then
			while a < stop do
				local id = r8(data, a)
				-- быстрый поиск: первые 9 бит сразу дают знак и длину, длинные коды — по одному биту
				local quick, long = table.create(512, 0), {}
				local code, v = 0, a + 17
				for n = 1, 16 do
					for _ = 1, r8(data, a + n) do
						local sym = r8(data, v)
						v += 1
						if n <= 9 then
							local from = lshift(code, 9 - n)
							for k = from, from + lshift(1, 9 - n) - 1 do quick[k + 1] = n * 256 + sym + 1 end
						else long[n * 65536 + code] = sym end
						code += 1
					end
					code *= 2
				end
				huff[id] = { quick, long }
				a = v
			end
		elseif m == 0xC0 then
			H, W = u16(a + 1), u16(a + 3)
			for i = 0, r8(data, a + 5) - 1 do
				local b = a + 6 + i * 3
				table.insert(comps, { id = r8(data, b), h = rshift(r8(data, b + 1), 4), v = band(r8(data, b + 1), 15), q = quant[r8(data, b + 2)], qi = r8(data, b + 2), dc = 0 })
			end
		elseif m == 0xDA then
			for i = 0, r8(data, a) - 1 do
				local id, t = r8(data, a + 1 + i * 2), r8(data, a + 2 + i * 2)
				for _, c in comps do if c.id == id then c.hd, c.ha = huff[rshift(t, 4)], huff[16 + band(t, 15)] end end
			end
			p = stop
			break
		end
		p = stop
	end
	for _, c in comps do c.q = quant[c.qi] end

	-- биты
	local acc, bits = 0, 0
	local function need(n: number)
		while bits < n do
			local b = r8(data, p)
			p += 1
			if b == 255 then
				if r8(data, p) == 0 then p += 1 else
					p -= 1 -- конец картинки: дальше нули
					b = 0
				end
			end
			acc = band(acc, 0xFFFF) * 256 + b
			bits += 8
		end
	end
	local function take(n: number): number
		need(n)
		bits -= n
		return band(rshift(acc, bits), lshift(1, n) - 1)
	end
	local function symbol(t): number
		need(16)
		local q = t[1][band(rshift(acc, bits - 9), 511) + 1]
		if q > 0 then
			bits -= q // 256
			return q % 256 - 1 + (if q % 256 == 0 then 256 else 0)
		end
		for n = 10, 16 do
			local s = t[2][n * 65536 + band(rshift(acc, bits - n), lshift(1, n) - 1)]
			if s then
				bits -= n
				return s
			end
		end
		error("карта повреждена")
	end
	local function value(n: number): number
		if n == 0 then return 0 end
		local v = take(n)
		return if v < lshift(1, n - 1) then v - lshift(1, n) + 1 else v
	end

	local F, G = table.create(64, 0), table.create(64, 0)
	local hm, vm = 1, 1
	for _, c in comps do hm, vm = math.max(hm, c.h), math.max(vm, c.v) end
	local mw, mh = hm * 8, vm * 8
	local mcx, mcy = math.ceil(W / mw), math.ceil(H / mh)
	for _, c in comps do
		c.w = mcx * c.h * 8
		c.px = buffer.create(c.w * c.v * 8)
	end
	local cos = COS
	--- Один блок 8×8 в полосу составляющей.
	local function block(c, bx: number, by: number)
		table.clear(F)
		for i = 1, 64 do F[i] = 0 end
		local q = c.q
		c.dc += value(symbol(c.hd))
		F[1] = c.dc * q[1]
		local k, last = 1, 0
		while k < 64 do
			local s = symbol(c.ha)
			local run, n = rshift(s, 4), band(s, 15)
			if n == 0 then
				if run ~= 15 then break end
				k += 16
			else
				k += run
				local z = ZIG[k + 1]
				F[z + 1] = value(n) * q[z + 1]
				last = k
				k += 1
			end
		end
		local px, w = c.px, c.w
		local o = by * 8 * w + bx * 8
		if last == 0 then
			local v = math.clamp(floor(F[1] / 8 + 128.5), 0, 255)
			local four = v * 0x1010101
			for y = 0, 7 do
				w32(px, o + y * w, four)
				w32(px, o + y * w + 4, four)
			end
			return
		end
		for v = 0, 56, 8 do
			local a, b, d, e, f, g, h, i = F[v + 1], F[v + 2], F[v + 3], F[v + 4], F[v + 5], F[v + 6], F[v + 7], F[v + 8]
			if b == 0 and d == 0 and e == 0 and f == 0 and g == 0 and h == 0 and i == 0 then
				local t = a * 0.35355339059327
				for x = 1, 8 do G[v + x] = t end
			else
				for x = 0, 7 do
					local j = x * 8
					G[v + x + 1] = a * cos[j + 1] + b * cos[j + 2] + d * cos[j + 3] + e * cos[j + 4] + f * cos[j + 5] + g * cos[j + 6] + h * cos[j + 7] + i * cos[j + 8]
				end
			end
		end
		for x = 1, 8 do
			local a, b, d, e, f, g, h, i = G[x], G[x + 8], G[x + 16], G[x + 24], G[x + 32], G[x + 40], G[x + 48], G[x + 56]
			for y = 0, 7 do
				local j = y * 8
				local t = a * cos[j + 1] + b * cos[j + 2] + d * cos[j + 3] + e * cos[j + 4] + f * cos[j + 5] + g * cos[j + 6] + h * cos[j + 7] + i * cos[j + 8] + 128.5
				w8(px, o + y * w + x - 1, if t < 0 then 0 elseif t > 255 then 255 else floor(t))
			end
		end
	end

	local yc, cb, cr = comps[1], comps[2], comps[3]
	local out = buffer.create(W * mh * 4)
	local sx, sy = hm // cb.h, vm // cb.v
	for my = 0, mcy - 1 do
		for mx = 0, mcx - 1 do
			for _, c in comps do for v = 0, c.v - 1 do for u = 0, c.h - 1 do block(c, mx * c.h + u, v) end end end
			pause()
		end
		local rows = math.min(mh, H - my * mh)
		local py, pb, pr = yc.px, cb.px, cr.px
		for y = 0, rows - 1 do
			local a, b, o = y * yc.w, y // sy * cb.w, y * W * 4
			for x = 0, W - 1 do
				local i = b + x // sx
				local l, u, v = r8(py, a + x), r8(pb, i) - 128, r8(pr, i) - 128
				local r, g, bl = l + 1.402 * v, l - 0.344136 * u - 0.714136 * v, l + 1.772 * u
				r = if r < 0 then 0 elseif r > 255 then 255 else r // 1
				g = if g < 0 then 0 elseif g > 255 then 255 else g // 1
				bl = if bl < 0 then 0 elseif bl > 255 then 255 else bl // 1
				w32(out, o + x * 4, 4278190080 + bl * 65536 + g * 256 + r)
			end
			pause()
		end
		row(my * mh, rows, out)
	end
	return W, H
end
return Jpeg
