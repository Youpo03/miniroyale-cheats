--!nocheck
--[[ Раскладка GUI для имитации Roblox: размеры и положение элементов, перенос и измерение текста, попадание курсора, мышь.
Подключается сама в конце roblox.luau. Считает лениво: при чтении Absolute*/TextBounds после изменений; итог лежит в поле _L экземпляра.
Начало координат AbsolutePosition — под верхней панелью Roblox (58 px), как у InputObject.Position; UserInputService:GetMouseLocation() — от угла экрана.
M.layout: get(узел, свойство) · textBounds · measure(текст, размер, шрифт, ширина, rich) · text(узел) → строки для рисования · at(PlayerGui, x, y) → список сверху вниз
M.mouse(x, y) · M.click(кнопка) → нажалась ли · M.drag(откуда, куда) · M.type(поле, текст, Enter?) · M.resize(ш, в) ]]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3
local Enum = roblox.Enum
local INF = math.huge
local TOPBAR = 58
local EPS = 0.01
local floor, ceil, max, min, clamp = math.floor, math.ceil, math.max, math.min, math.clamp

return function(M, In)
	local Getters, Setters, Methods, classInfo, defaultOf, fire, fireProp = In.Getters, In.Setters, In.Methods, In.classInfo, In.defaultOf, M.fire, In.fireProp
	local Y = { topbar = TOPBAR }

	---------------------------------------------------------------- шрифты
	--[[ Высота строки в Roblox равна TextSize. Кегль шрифта — ceil(TextSize / (подъём + спуск)), ширина каждого знака округляется до целого пикселя, кернинга нет:
	так сходятся известные замеры GetTextSize (SourceSans 14 «LABEL»×5 = 168; Code 12/15/18 = 6/8/9 px на знак). ]]
	local RAW = fs.readFile("tools/sim/fonts.json")
	local FONTS
	local files, faces = {}, {}
	local function fonts() if not FONTS then FONTS = serde.decode("json", RAW) end return FONTS end
	local function fileOf(key)
		local f = files[key]
		if f then return f end
		local r = fonts().files[key]
		local w = {}
		for hex, list in r.w do
			local c = tonumber(hex, 16)
			for a, n in string.gmatch(list, "(%-?[%d%.]+)%*?(%d*)") do
				a = tonumber(a) / r.u
				for _ = 1, tonumber(n) or 1 do w[c] = a c += 1 end
			end
		end
		f = { key = key, file = r.f, up = r.a / r.u, dn = r.d / r.u, h = (r.a + r.d) / r.u, w = w, adv = {} }
		files[key] = f
		return f
	end
	local function face(fam, wt, ital)
		local id = `{fam}|{wt}|{ital}`
		local f = faces[id]
		if f then return f end
		local t = fonts().families[fam]
		if not t then
			table.insert(M.warnings, `шрифт {fam}: нет в fonts.json, взят SourceSansPro`)
			t = fonts().families.SourceSansPro
		end
		local best, bs
		for k, file in t do
			local s = math.abs(tonumber((string.match(k, "%d+"))) - wt) + if (string.find(k, "i", 1, true) ~= nil) ~= ital then 5000 else 0
			if not bs or s < bs then best, bs = file, s end
		end
		f = fileOf(best)
		faces[id] = f
		return f
	end
	local FALL = { "SourceSansPro-Regular", "Arimo-Regular", "Montserrat-Regular", "TwemojiMozilla", "RobloxEmoji" }
	local fall = {}
	local function fallback(c)
		local f = fall[c]
		if f == nil then
			f = false
			for _, k in FALL do if fonts().files[k] and fileOf(k).w[c] then f = fileOf(k) break end end
			fall[c] = f
		end
		return f
	end
	local function emOf(f, size) return ceil(size / f.h - 1e-6) end
	local fontMemo = {}
	local function fontOf(font)
		local q = fontMemo[font]
		if not q then
			local id = string.match(tostring(font.Family), "families/(.-)%.json")
			q = { id or "SourceSansPro", font.Weight.Value, font.Style == Enum.FontStyle.Italic }
			fontMemo[font] = q
		end
		return q[1], q[2], q[3]
	end

	---------------------------------------------------------------- RichText
	local NAMED = { ["&lt;"] = "<", ["&gt;"] = ">", ["&quot;"] = '"', ["&apos;"] = "'", ["&amp;"] = "&" }
	local WEIGHT = { thin = 100, extralight = 200, light = 300, regular = 400, medium = 500, semibold = 600, bold = 700, extrabold = 800, heavy = 900 }
	local function rgb(s)
		if not s then return nil end
		local h = string.match(s, "^#(%x+)$")
		if h and #h == 6 then return { tonumber(string.sub(h, 1, 2), 16), tonumber(string.sub(h, 3, 4), 16), tonumber(string.sub(h, 5, 6), 16) } end
		if h and #h == 3 then
			local o = {}
			for i = 1, 3 do o[i] = tonumber(string.sub(h, i, i), 16) * 17 end
			return o
		end
		local r, g, b = string.match(s, "^rgb%(%s*([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)%s*%)$")
		if r then return { tonumber(r), tonumber(g), tonumber(b) } end
		return nil
	end
	local function upper(c)
		if c >= 97 and c <= 122 or c >= 0x430 and c <= 0x44F or (c >= 0xE0 and c <= 0xFE and c ~= 0xF7) then return c - 32 end
		if c >= 0x450 and c <= 0x45F then return c - 80 end
		if c == 0x491 then return 0x490 end
		return c
	end
	local richMemo, richN = {}, 0
	--- разметка → куски { текст, стиль }; ошибка в разметке — nil (Roblox тогда показывает исходную строку)
	local function parseRich(text)
		local memo = richMemo[text]
		if memo ~= nil then return memo or nil end
		local out, stack, st = {}, {}, {}
		local i, n, bad = 1, #text, false
		local function put(s) if s ~= "" then table.insert(out, { s, st }) end end
		while i <= n do
			local a = string.find(text, "[<&]", i)
			if not a then put(string.sub(text, i)) break end
			put(string.sub(text, i, a - 1))
			if string.byte(text, a) == 38 then
				local e = string.match(text, "^&%a+;", a)
				local num = string.match(text, "^&#(%d+);", a)
				if e and NAMED[e] then put(NAMED[e]) i = a + #e
				elseif num then put(utf8.char(tonumber(num))) i = a + #num + 3
				else put("&") i = a + 1 end
			elseif string.sub(text, a, a + 3) == "<!--" then
				local _, b = string.find(text, "-->", a, true)
				if not b then bad = true break end
				i = b + 1
			else
				local b = string.find(text, ">", a, true)
				if not b then bad = true break end
				local body = string.sub(text, a + 1, b - 1)
				i = b + 1
				local close = string.match(body, "^/%s*(%a+)%s*$")
				if close then
					local top = table.remove(stack)
					if not top or top[1] ~= string.lower(close) then bad = true break end
					st = top[2]
				else
					local tag, rest = string.match(body, "^(%a+)(.*)$")
					if not tag then bad = true break end
					tag = string.lower(tag)
					local at = {}
					for k, q, v in string.gmatch(rest, "([%w_%-]+)%s*=%s*([\"'])(.-)%2") do at[string.lower(k)] = v end
					local self = string.match(rest, "/%s*$") ~= nil
					if tag == "br" then put("\n")
					else
						local s = table.clone(st)
						if tag == "b" then s.wt = 700
						elseif tag == "i" then s.ital = true
						elseif tag == "u" then s.u = true
						elseif tag == "s" then s.s = true
						elseif tag == "uppercase" or tag == "uc" then s.uc = true
						elseif tag == "smallcaps" or tag == "sc" then s.sc = true
						elseif tag == "mark" then s.mark = { rgb(at.color) or { 255, 255, 0 }, tonumber(at.transparency) or 0 }
						elseif tag == "stroke" then
							s.stroke = { rgb(at.color) or { 0, 0, 0 }, tonumber(at.thickness or at.th) or 1, tonumber(at.transparency or at.tr) or 0, string.lower(at.joins or "round") }
						elseif tag == "font" then
							if at.color then s.color = rgb(at.color) or s.color end
							if at.size then s.size = tonumber(at.size) or s.size end
							if at.transparency then s.tr = tonumber(at.transparency) or s.tr end
							if at.weight then s.wt = tonumber(at.weight) or WEIGHT[string.lower(at.weight)] or s.wt end
							if at.face then
								local ok, f = pcall(roblox.Font.fromEnum, Enum.Font[at.face])
								if ok then
									local fam, w, it = fontOf(f)
									s.fam, s.wt = fam, if w ~= 400 then w else s.wt
									if it then s.ital = true end
								end
							end
							if at.family then s.fam = string.match(at.family, "families/(.-)%.json") or s.fam end
						else bad = true break end
						if not self then
							table.insert(stack, { tag, st })
							st = s
						end
					end
				end
			end
		end
		if bad or #stack > 0 then out = false end
		if richN > 3000 then richMemo, richN = {}, 0 end
		richMemo[text] = out
		richN += 1
		return out or nil
	end
	local function plain(text)
		local t = parseRich(text)
		if not t then return text end
		local o = {}
		for i, q in t do o[i] = q[1] end
		return table.concat(o)
	end

	---------------------------------------------------------------- набор текста
	local shapes, shapeN = {}, 0
	--- строка → знаки: ch, adv (px), sp (пробел), nl (перевод строки); f/em/sz/st по знаку, если отличаются от основных
	local function shape(text, rich, fam, wt, ital, size)
		local key = `{fam}|{wt}|{ital}|{size}|{rich}|{text}`
		local S = shapes[key]
		if S then return S end
		local f0 = face(fam, wt, ital)
		local em0 = emOf(f0, size)
		local ch, adv, sp, nl, fx, ex, zx, sx = {}, {}, {}, {}, {}, {}, {}, {}
		local n, styled = 0, false
		local function run(str, st)
			local f, em, sz = f0, em0, size
			if st and next(st) then
				styled = true
				if st.size then sz = max(1, floor(st.size * (rich or 1) + 1e-4)) end
				if st.fam or st.wt or st.ital then f = face(st.fam or fam, st.wt or wt, st.ital or ital) end
				em = emOf(f, sz)
			else st = nil end
			local memo = f.adv[em]
			if not memo then memo = {} f.adv[em] = memo end
			local join = false
			if not utf8.len(str) then str = string.gsub(str, "[\128-\255]", "?") end
			for _, c in utf8.codes(str) do
				if c == 13 then continue end
				if c == 9 then c = 32 end
				if n > 0 and (join or c == 0x200D or c == 0xFE0F or (c >= 0x300 and c <= 0x36F) or (c >= 0x1F3FB and c <= 0x1F3FF)) then
					ch[n] ..= utf8.char(c)
					join = c == 0x200D
					continue
				end
				local e1, z1 = em, sz
				if st then
					if st.uc then c = upper(c) elseif st.sc then
						local u = upper(c)
						if u ~= c then c, e1 = u, max(1, floor(em * 0.8 + 0.5)) end
					end
				end
				n += 1
				local fg, a = f, nil
				if c == 10 then a = 0 nl[n] = true
				elseif e1 == em then
					a = memo[c]
					if not a then
						local w = f.w[c]
						if w then a = floor(w * em + 0.5) memo[c] = a end
					end
				elseif f.w[c] then a = floor(f.w[c] * e1 + 0.5) end
				if not a then
					local g = fallback(c)
					if g then
						fg, e1 = g, emOf(g, sz)
						a = floor(g.w[c] * e1 + 0.5)
					else a = floor(em * 0.6 + 0.5) end
				end
				ch[n], adv[n] = utf8.char(c), a
				if c == 32 or c == 0x3000 or c == 10 then sp[n] = true end
				if fg ~= f0 then fx[n] = fg end
				if e1 ~= em0 then ex[n] = e1 end
				if z1 ~= size then zx[n] = z1 end
				if st then sx[n] = st end
			end
		end
		local parts = rich and parseRich(text)
		if parts then for _, q in parts do run(q[1], q[2]) end else run(text, nil) end
		S = { n = n, ch = ch, adv = adv, sp = sp, nl = nl, f0 = f0, em0 = em0, size = size, f = fx, em = ex, sz = zx, st = sx, styled = styled, any = next(nl) ~= nil, zs = next(zx) ~= nil, sets = {} }
		if shapeN > 6000 then shapes, shapeN = {}, 0 end
		shapes[key] = S
		shapeN += 1
		return S
	end
	--- раскладка по строкам: wrap — ширина переноса или nil. → { w, h, lines = { {a, b, w, h, y} } }
	local function lines(S, wrap, lh)
		local id = if wrap then floor(wrap * 100 + 0.5) * 100 + floor(lh * 20) else -lh
		local R = S.sets[id]
		if R then return R end
		local adv, sp, nl, n = S.adv, S.sp, S.nl, S.n
		local out = {}
		if not S.full then
			-- ширина без переноса: если влезает, перенос не нужен
			local w, m = 0, 0
			for i = 1, n do if nl[i] then m = max(m, w) w = 0 else w += adv[i] end end
			S.full = max(m, w)
		end
		if wrap and S.full <= wrap + EPS then wrap = nil end
		local a, w = 1, 0
		local brk, bw = nil, 0 -- последний пробел и ширина до него
		local i = 1
		while i <= n do
			if nl[i] then
				table.insert(out, { a, i - 1, w })
				a, w, brk = i + 1, 0, nil
			elseif wrap and not sp[i] and w + adv[i] > wrap + EPS and i > a then
				if brk then
					table.insert(out, { a, brk - 1, bw })
					a = brk
					while a < i and sp[a] do a += 1 end
					w = 0
					for j = a, i - 1 do w += adv[j] end
					brk = nil
					continue -- слово целиком может не влезть и в новую строку
				else
					table.insert(out, { a, i - 1, w })
					a, w = i, adv[i]
				end
			else
				if sp[i] then
					if not (i > a and sp[i - 1]) then brk, bw = i, w end
				end
				w += adv[i]
			end
			i += 1
		end
		table.insert(out, { a, n, w })
		local W, y = 0, 0
		for j, q in out do
			local h = S.size
			if S.zs then
				h = 0
				for c = q[1], q[2] do h = max(h, S.sz[c] or S.size) end
				if h == 0 then h = S.size end
			end
			if wrap then
				-- пробелы за краем строки ширину не увеличивают
				local e = q[2]
				while q[3] > wrap and e >= q[1] and sp[e] do q[3] -= adv[e] e -= 1 end
			end
			W = max(W, q[3])
			q[4], q[5] = h, y
			y += h * lh
			if j == #out then y = q[5] + h end
		end
		R = { w = W, h = y, lines = out }
		S.sets[id] = R
		return R
	end
	--- усечение многоточием строки q под ширину W
	local function cut(S, q, W, mode)
		local dot = S.f0.w[46] and floor(S.f0.w[46] * S.em0 + 0.5) or 3
		local room = W - dot * 3
		local w, e = 0, q[1] - 1
		for i = q[1], q[2] do
			if w + S.adv[i] > room + EPS then break end
			w += S.adv[i]
			e = i
		end
		if mode == "AtEnd" and e < q[2] and not S.sp[e + 1] then
			-- по границе слова, если хоть одно слово влезло
			local e2, w2 = e, w
			while e2 >= q[1] and not S.sp[e2] do w2 -= S.adv[e2] e2 -= 1 end
			if e2 > q[1] then e, w = e2, w2 end
		end
		while e >= q[1] and S.sp[e] do w -= S.adv[e] e -= 1 end
		return { q[1], e, w + dot * 3, q[4], q[5], dots = dot }
	end
	local function scaleSize(T, size, k) return max(1, floor(size * k + 1e-4)) end
	--- размер текста без ограничений по высоте (для AutomaticSize)
	local function textAuto(T, k, wrap)
		if T.text == "" then return 0, scaleSize(T, T.size, k) end
		local S = shape(T.text, T.rich and k, T.fam, T.wt, T.ital, scaleSize(T, T.size, k))
		local R = lines(S, T.wrap and wrap and max(1, wrap) or nil, T.lh)
		return R.w, R.h
	end
	local scaled, scaledN = {}, 0
	--- итоговый набор в рамке W×H → R { w, h, lines, S, size, fits }
	local function textFit(T, k, W, H)
		local size
		if T.scaled then
			local key = `{T.fam}|{T.wt}|{T.ital}|{T.lh}|{k}|{floor(W * 10)}|{floor(H * 10)}|{T.tmin}|{T.tmax}|{T.rich}|{T.text}`
			size = scaled[key]
			if not size then
				local lo, hi = max(1, floor(T.tmin * k)), max(1, floor(T.tmax * k))
				hi = max(lo, min(hi, floor(H + EPS)))
				local function ok(z)
					local R = lines(shape(T.text, T.rich and k, T.fam, T.wt, T.ital, z), max(1, W), T.lh)
					return R.h <= H + EPS and R.w <= W + EPS
				end
				while lo < hi do
					local m = ceil((lo + hi) / 2)
					if ok(m) then lo = m else hi = m - 1 end
				end
				size = lo
				if scaledN > 4000 then scaled, scaledN = {}, 0 end
				scaled[key] = size
				scaledN += 1
			end
		else size = scaleSize(T, T.size, k) end
		local S = shape(T.text, T.rich and k, T.fam, T.wt, T.ital, size)
		local wrap = (T.wrap or T.scaled) and max(1, W) or nil
		local R = lines(S, wrap, T.lh)
		local ls, w, h, fits = R.lines, R.w, R.h, R.w <= W + EPS and R.h <= H + EPS
		if wrap and R.h > H + EPS and not T.scaled then
			-- строки, не влезающие по высоте, Roblox не рисует
			local keep = {}
			for _, q in ls do if q[5] + q[4] <= H + EPS then table.insert(keep, q) else break end end
			if T.trunc ~= "None" then
				if #keep == 0 then keep[1] = ls[1] end
				local q = keep[#keep]
				if #keep < #ls then
					local all = { q[1], ls[#ls][2], INF, q[4], q[5] }
					keep[#keep] = cut(S, all, W, T.trunc)
				end
			end
			ls, w, h = keep, 0, 0
			for _, q in keep do w = max(w, q[3]) h = q[5] + q[4] end
		elseif T.trunc ~= "None" and R.w > W + EPS then
			local keep = {}
			w = 0
			for i, q in ls do keep[i] = if q[3] > W + EPS then cut(S, q, W, T.trunc) else q w = max(w, keep[i][3]) end
			ls = keep
		end
		return { w = w, h = h, lines = ls, S = S, size = size, fits = fits }
	end

	---------------------------------------------------------------- узлы
	local classDefs = {}
	local function defs(class)
		local d = classDefs[class]
		if not d then
			local info = classInfo(class)
			d = setmetatable({}, { __index = function(t, k)
				local p = info.props[k]
				local v = p and defaultOf(class, k, p)
				rawset(t, k, v)
				return v
			end })
			classDefs[class] = d
		end
		return d
	end
	local function val(n, k)
		local v = n._p[k]
		if v == nil then return defs(n._c)[k] end
		return v
	end
	local HA = { Left = 0, Center = 0.5, Right = 1 }
	local VA = { Top = 0, Center = 0.5, Bottom = 1 }
	local ILA = { Automatic = nil, Start = 0, Center = 0.5, End = 1, Stretch = "fill" }
	local FLEX = { Grow = { 1, 0 }, Shrink = { 0, 1 }, Fill = { 1, 1 } }
	local TEXT = { TextLabel = true, TextButton = true, TextBox = true }

	local function node(n)
		local L = rawget(n, "_L")
		if not L then
			-- d: сам или потомок изменился · p: изменились свойства · k: изменился состав детей · x, y от угла родителя · s масштаб снаружи · sk масштаб содержимого
			L = { n = n, d = true, p = true, k = true, x = 0, y = 0, w = 0, h = 0, s = 1, sk = 1, sc = 1, rot = 0, kids = {}, vis = true }
			if TEXT[n._c] then L.istext = true end
			if n._c == "ScrollingFrame" then L.scroll = true end
			if n._i.anc.LayerCollector then L.root = true end
			rawset(n, "_L", L)
		end
		return L
	end
	Y.node = node
	local function gather(n, L)
		L.k = false
		L.zs, L.so = nil, nil
		local kids, comps = {}, {}
		local function add(list)
			for _, c in list do
				local anc = c._i.anc
				if anc.GuiObject then
					table.insert(kids, c)
					local C = node(c)
					C.up = L
					C.i = #kids
				elseif anc.UIBase then
					if not comps[c._c] then comps[c._c] = c end
				elseif anc.Folder or anc.Configuration then add(c._ch) end
			end
		end
		add(n._ch)
		L.kids, L.comps = kids, comps
	end
	local function udim(v) return v.Scale, v.Offset end
	local function prep(n, L)
		L.p = false
		if L.k then gather(n, L) end
		local P, D, C = n._p, defs(n._c), L.comps
		if not L.root then
			local v = P.Size or D.Size
			if not rawequal(v, L.vs) then
				L.vs = v
				L.xs, L.xo = udim(v.X)
				L.ys, L.yo = udim(v.Y)
			end
			v = P.Position or D.Position
			if not rawequal(v, L.vp) then
				L.vp = v
				L.pxs, L.pxo = udim(v.X)
				L.pys, L.pyo = udim(v.Y)
			end
			v = P.AnchorPoint
			if v then L.anx, L.any = v.X, v.Y else L.anx, L.any = 0, 0 end
			v = P.AutomaticSize
			local a = v and v.Name or "None"
			L.ax, L.ay = a == "X" or a == "XY", a == "Y" or a == "XY"
			v = P.SizeConstraint
			L.rel = v and v.Name or "RelativeXY"
			L.vis = P.Visible ~= false
			L.rot = P.Rotation or 0
		end
		local c = C.UIScale
		L.sc = c and max(0, val(c, "Scale")) or 1
		c = C.UIPadding
		if c then
			local q = {}
			q[1], q[2] = udim(val(c, "PaddingLeft"))
			q[3], q[4] = udim(val(c, "PaddingRight"))
			q[5], q[6] = udim(val(c, "PaddingTop"))
			q[7], q[8] = udim(val(c, "PaddingBottom"))
			L.pad = q
		else L.pad = nil end
		c = C.UISizeConstraint
		if c then
			local a, b = val(c, "MinSize"), val(c, "MaxSize")
			L.lim = { a.X, a.Y, b.X, b.Y }
		else L.lim = nil end
		c = C.UIAspectRatioConstraint
		if c then L.asp = { max(0.001, val(c, "AspectRatio")), val(c, "AspectType").Name == "ScaleWithParentSize", val(c, "DominantAxis").Name } else L.asp = nil end
		c = C.UIFlexItem
		if c then
			local m = val(c, "FlexMode").Name
			local q = FLEX[m] or (m == "Custom" and { val(c, "GrowRatio"), val(c, "ShrinkRatio") }) or { 0, 0 }
			L.fg, L.fs, L.fa = q[1], q[2], ILA[val(c, "ItemLineAlignment").Name]
		else L.fg, L.fs, L.fa = nil, nil, nil end
		c = C.UIListLayout
		if c then
			local A = { kind = "list", inst = c, hz = val(c, "FillDirection").Name == "Horizontal", ha = HA[val(c, "HorizontalAlignment").Name], va = VA[val(c, "VerticalAlignment").Name], sort = val(c, "SortOrder").Name, wraps = val(c, "Wraps") == true, hf = val(c, "HorizontalFlex").Name, vf = val(c, "VerticalFlex").Name, ila = ILA[val(c, "ItemLineAlignment").Name] }
			A.gs, A.go = udim(val(c, "Padding"))
			L.lay = A
		else
			c = C.UIGridLayout
			if c then
				local A = { kind = "grid", inst = c, hz = val(c, "FillDirection").Name == "Horizontal", ha = HA[val(c, "HorizontalAlignment").Name], va = VA[val(c, "VerticalAlignment").Name], sort = val(c, "SortOrder").Name, mc = val(c, "FillDirectionMaxCells") or 0 }
				local corner = val(c, "StartCorner").Name
				A.rx, A.ry = corner == "TopRight" or corner == "BottomRight", corner == "BottomLeft" or corner == "BottomRight"
				local z, g = val(c, "CellSize"), val(c, "CellPadding")
				A.xs, A.xo = udim(z.X)
				A.ys, A.yo = udim(z.Y)
				A.gxs, A.gxo = udim(g.X)
				A.gys, A.gyo = udim(g.Y)
				L.lay = A
			else L.lay = nil end
		end
		if L.istext then
			local text = P.Text or D.Text or ""
			if n._c == "TextBox" and text == "" then text = val(n, "PlaceholderText") or "" L.ghost = true else L.ghost = false end
			local fam, wt, ital = fontOf(P.FontFace or D.FontFace)
			local T = { text = text, rich = P.RichText == true and not L.ghost, fam = fam, wt = wt, ital = ital, size = P.TextSize or D.TextSize, scaled = P.TextScaled == true, wrap = P.TextWrapped == true, lh = P.LineHeight or 1, trunc = P.TextTruncate and P.TextTruncate.Name or "None", tmin = 1, tmax = 100 }
			c = C.UITextSizeConstraint
			if c then T.tmin, T.tmax = max(1, val(c, "MinTextSize")), max(1, val(c, "MaxTextSize")) end
			L.t = T
			L.tr = nil
		end
		if L.scroll then
			local z = val(n, "CanvasSize")
			local F = { th = val(n, "ScrollBarThickness"), on = P.ScrollingEnabled ~= false, vi = val(n, "VerticalScrollBarInset").Name, hi = val(n, "HorizontalScrollBarInset").Name, left = val(n, "VerticalScrollBarPosition").Name == "Left" }
			F.xs, F.xo = udim(z.X)
			F.ys, F.yo = udim(z.Y)
			local a = val(n, "AutomaticCanvasSize").Name
			F.ax, F.ay = a == "X" or a == "XY", a == "Y" or a == "XY"
			local dir = val(n, "ScrollingDirection").Name
			F.dx, F.dy = dir == "X" or dir == "XY", dir == "Y" or dir == "XY"
			local p = P.CanvasPosition
			F.px, F.py = p and p.X or 0, p and p.Y or 0
			L.sf = F
		end
	end
	local function pads(L, w, h, k)
		local q = L.pad
		if not q then return 0, 0, 0, 0 end
		return q[1] * w + q[2] * k, q[3] * w + q[4] * k, q[5] * h + q[6] * k, q[7] * h + q[8] * k
	end
	local function order(L)
		local so = L.so
		if so then return so end
		so = table.clone(L.kids)
		if L.lay.sort == "Name" then table.sort(so, function(a, b) if a._n ~= b._n then return a._n < b._n end return a._L.i < b._L.i end)
		else
			local o = {}
			for _, c in so do o[c] = c._p.LayoutOrder or 0 end
			table.sort(so, function(a, b) local x, y = o[a], o[b] if x ~= y then return x < y end return a._L.i < b._L.i end)
		end
		L.so = so
		return so
	end
	local function constrain(L, w, h, k, pw, ph)
		local q = L.lim
		if q then w, h = max(q[1] * k, min(w, q[3] * k)), max(q[2] * k, min(h, q[4] * k)) end
		q = L.asp
		if q then
			local r, mw, mh = q[1], w, h
			if q[2] then mw, mh = pw, ph end
			w = min(mw, mh * r)
			h = w / r
		end
		return max(0, w), max(0, h)
	end

	---------------------------------------------------------------- размеры
	local content, measure, arrange
	--- размер элемента. pw, ph — содержимое родителя; s — масштаб; lw, lh — докуда может вырасти AutomaticSize; fw, fh — размеры, навязанные списком
	function measure(n, L, pw, ph, s, lw, lh, fw, fh)
		if L.p then prep(n, L) end
		local sc = L.sc
		local bx, by = pw, ph
		if L.rel == "RelativeXX" then by = pw elseif L.rel == "RelativeYY" then bx = ph end
		local w = fw or (bx * L.xs + L.xo * s) * sc
		local h = fh or (by * L.ys + L.yo * s) * sc
		local ax, ay = L.ax and not fw, L.ay and not fh
		if ax or ay then
			local k = s * sc
			local mode = (ax and 1 or 0) + (ay and 2 or 0)
			local q = L.q
			if q then
				for _, e in q do
					if e[1] == w and e[2] == h and e[3] == k and e[4] == lw and e[5] == lh and e[6] == mode then return e[7], e[8] end
				end
			else q = {} L.q = q end
			local w0, h0 = w, h
			w, h = max(0, w), max(0, h)
			local mw, mh = lw, lh
			if L.lim then mw, mh = min(mw, L.lim[3] * k), min(mh, L.lim[4] * k) end
			mw, mh = max(mw, w), max(mh, h)
			local pl, pr, pt, pb = pads(L, w, h, k)
			local cw, ch = content(n, L, w - pl - pr, h - pt - pb, k, mw - pl - pr, mh - pt - pb, ax, ay)
			if ax then
				local w2 = max(w, cw + pl + pr)
				if L.lim then w2 = clamp(w2, L.lim[1] * k, max(L.lim[1] * k, L.lim[3] * k)) end
				if ay and w2 ~= w then
					local _
					_, ch = content(n, L, w2 - pl - pr, h - pt - pb, k, w2 - pl - pr, mh - pt - pb, false, ay)
				end
				w = w2
			end
			if ay then h = max(h, ch + pt + pb) end
			if L.lim or L.asp then w, h = constrain(L, w, h, k, pw, ph) end
			if #q >= 4 then table.remove(q, 1) end
			table.insert(q, { w0, h0, k, lw, lh, mode, w, h })
			return w, h
		end
		if L.lim or L.asp then return constrain(L, w, h, s * sc, pw, ph) end
		return max(0, w), max(0, h)
	end

	--- поделить свободное место между элементами строки (как flex в CSS): каждый в пределах своих ограничений
	local function flex(line, free, hz, k)
		local grow = free > 0
		local live = {}
		for _, e in line do if (if grow then e.g else e.sh) > 0 and e.m >= 0 then table.insert(live, e) e.m0 = e.m end end
		local guard = 0
		while #live > 0 and math.abs(free) > 1e-3 and guard < 8 do
			guard += 1
			local sum = 0
			for _, e in live do sum += if grow then e.g else e.sh * max(e.m0, 1e-3) end
			local used, keep = 0, {}
			for _, e in live do
				local d = free * (if grow then e.g else e.sh * max(e.m0, 1e-3)) / sum
				local lo, hi = 0, INF
				local q = e.C.lim
				if q then
					if hz then lo, hi = q[1] * k * e.C.sc, q[3] * k * e.C.sc else lo, hi = q[2] * k * e.C.sc, q[4] * k * e.C.sc end
				end
				local m = clamp(e.m + d, lo, max(lo, hi))
				used += m - e.m
				if math.abs(m - (e.m + d)) < 1e-6 then table.insert(keep, e) end
				e.m = m
				e.ch = true
			end
			free -= used
			if #keep == #live then break end
			live = keep
		end
	end
	--- список: place — расставить (иначе только измерить). → размер содержимого
	local function list(n, L, W, H, k, lw, lh, ax, ay, place, ox, oy)
		local A = L.lay
		local hz = A.hz
		local M0, X0 = if hz then W else H, if hz then H else W
		local autoM, autoX = if hz then ax else ay, if hz then ay else ax
		local gap = A.gs * M0 + A.go * k
		local mf, xf = if hz then A.hf else A.vf, if hz then A.vf else A.hf
		local bound = if autoM then (if hz then lw else lh) else M0
		local rows, row, used = {}, {}, 0
		for _, c in order(L) do
			local C = c._L
			if C.p then prep(c, C) end
			if not C.vis then
				if place then
					local w, h = measure(c, C, W, H, k, lw, lh)
					arrange(c, C, ox, oy, w, h, k)
				end
				continue
			end
			local w, h = measure(c, C, W, H, k, lw, lh)
			local e = { c = c, C = C, m = if hz then w else h, x = if hz then h else w, g = C.fg or (if mf == "Fill" then 1 else 0), sh = C.fs or (if mf == "Fill" then 1 else 0) }
			if A.wraps and #row > 0 and used + gap + e.m > bound + EPS then
				table.insert(rows, { it = row, sum = 0, x = 0 })
				row, used = {}, 0
			end
			used += e.m + if #row > 0 then gap else 0
			table.insert(row, e)
		end
		if #row > 0 then table.insert(rows, { it = row, sum = 0, x = 0 }) end
		if #rows == 0 then
			L.acw, L.ach = 0, 0
			return 0, 0
		end
		local tm, tx = 0, gap * (#rows - 1)
		for _, r in rows do
			local sum = gap * (#r.it - 1)
			for _, e in r.it do sum += e.m end
			local free = (if autoM and not place then (if sum > bound then bound else sum) else M0) - sum
			if math.abs(free) > 1e-3 and not (free < 0 and A.wraps and #r.it > 1) then
				flex(r.it, free, hz, k)
				for _, e in r.it do
					if e.ch then
						-- поперечный размер мог измениться (перенос текста, соотношение сторон)
						local w, h = measure(e.c, e.C, W, H, k, lw, lh, if hz then e.m else nil, if hz then nil else e.m)
						e.m, e.x = if hz then w else h, if hz then h else w
					end
				end
				sum = gap * (#r.it - 1)
				for _, e in r.it do sum += e.m end
			end
			local x = 0
			for _, e in r.it do x = max(x, e.x) end
			r.sum, r.x = sum, x
			tm = max(tm, sum)
			tx += x
		end
		if not place then
			if hz then return tm, tx end
			return tx, tm
		end
		-- поперёк: строки целиком
		local xfree = X0 - tx
		local xpos, xgap = xfree * (if hz then A.va else A.ha), gap
		if xf == "Fill" and xfree > 0 then
			for _, r in rows do r.x += xfree / #rows end
			xpos, tx = 0, X0
		elseif xf == "Fill" then xpos = 0
			if #rows == 1 then rows[1].x = X0 end
		elseif xfree > 0 and #rows >= 1 then
			if xf == "SpaceBetween" and #rows > 1 then xpos, xgap, tx = 0, gap + xfree / (#rows - 1), X0
			elseif xf == "SpaceAround" then xpos, xgap, tx = xfree / #rows / 2, gap + xfree / #rows, X0
			elseif xf == "SpaceEvenly" then xpos, xgap, tx = xfree / (#rows + 1), gap + xfree / (#rows + 1), X0 end
		end
		local ma, xa = if hz then A.ha else A.va, if hz then A.va else A.ha
		for _, r in rows do
			local free = M0 - r.sum
			local pos, g = free * ma, gap
			if free > 1e-3 then
				if mf == "SpaceBetween" and #r.it > 1 then pos, g, tm = 0, gap + free / (#r.it - 1), M0
				elseif mf == "SpaceAround" then pos, g, tm = free / #r.it / 2, gap + free / #r.it, M0
				elseif mf == "SpaceEvenly" then pos, g, tm = free / (#r.it + 1), gap + free / (#r.it + 1), M0 end
			end
			for _, e in r.it do
				local al = e.C.fa or A.ila
				if xf == "Fill" and not e.C.fa then al = "fill" end
				if al == "fill" then
					local w, h = measure(e.c, e.C, W, H, k, lw, lh, if hz then e.m else r.x, if hz then r.x else e.m)
					e.x = if hz then h else w
					local m2 = if hz then w else h
					if e.C.asp then e.m = m2 end
					al = xa
				elseif not al then al = xa end
				local xx = xpos + (r.x - e.x) * al
				if hz then arrange(e.c, e.C, ox + pos, oy + xx, e.m, e.x, k) else arrange(e.c, e.C, ox + xx, oy + pos, e.x, e.m, k) end
				pos += e.m + g
			end
			xpos += r.x + xgap
		end
		if hz then L.acw, L.ach = tm, tx return tm, tx end
		L.acw, L.ach = tx, tm
		return tx, tm
	end
	local function grid(n, L, W, H, k, lw, lh, ax, ay, place, ox, oy)
		local A = L.lay
		local hz = A.hz
		local cw, ch = max(0, W * A.xs + A.xo * k), max(0, H * A.ys + A.yo * k)
		local gx, gy = W * A.gxs + A.gxo * k, H * A.gys + A.gyo * k
		local kids, cnt = {}, 0
		for _, c in order(L) do
			local C = c._L
			if C.p then prep(c, C) end
			if C.vis then cnt += 1 kids[cnt] = c elseif place then arrange(c, C, ox, oy, cw * C.sc, ch * C.sc, k) end
		end
		local M0 = if hz then (if ax then lw else W) else (if ay then lh else H)
		local cm, g = if hz then cw else ch, if hz then gx else gy
		local per = if M0 == INF then max(1, cnt) else max(1, floor((M0 + g + EPS) / max(1e-3, cm + g)))
		if A.mc > 0 then per = min(per, A.mc) end
		local a, b = min(per, cnt), ceil(cnt / per)
		local nx, ny = if hz then a else b, if hz then b else a
		local tw, th = if cnt == 0 then 0 else nx * cw + (nx - 1) * gx, if cnt == 0 then 0 else ny * ch + (ny - 1) * gy
		if not place then return tw, th end
		L.acw, L.ach, L.cellw, L.cellh, L.ccx, L.ccy = tw, th, cw, ch, nx, ny
		for i, c in kids do
			local C = c._L
			local p, r = (i - 1) % per, (i - 1) // per
			local inRow = min(per, cnt - r * per) -- последний неполный ряд выравнивается отдельно
			local cx, cy, rw, rh = 0, 0, tw, th
			if hz then cx, cy, rw = p, r, inRow * cw + (inRow - 1) * gx else cx, cy, rh = r, p, inRow * ch + (inRow - 1) * gy end
			if A.rx then cx = (if hz then inRow else nx) - 1 - cx end
			if A.ry then cy = (if hz then ny else inRow) - 1 - cy end
			local w, h = measure(c, C, cw, ch, k, cw, ch, cw * C.sc, ch * C.sc)
			arrange(c, C, ox + (W - rw) * A.ha + cx * (cw + gx), oy + (H - rh) * A.va + cy * (ch + gy), w, h, k)
		end
		return tw, th
	end
	--- размер содержимого (текст и дети); W, H — внутренняя рамка, lw, lh — предел роста
	function content(n, L, W, H, k, lw, lh, ax, ay)
		local cw, ch = 0, 0
		if L.t then cw, ch = textAuto(L.t, k, if ax then lw else W) end
		if #L.kids == 0 then return cw, ch end
		local a, b = 0, 0
		if L.lay then a, b = (if L.lay.kind == "list" then list else grid)(n, L, W, H, k, lw, lh, ax, ay, false)
		else
			for _, c in L.kids do
				local C = c._L
				if C.p then prep(c, C) end
				if C.vis then
					local w, h = measure(c, C, W, H, k, lw, lh)
					a = max(a, W * C.pxs + C.pxo * k + (1 - C.anx) * w)
					b = max(b, H * C.pys + C.pyo * k + (1 - C.any) * h)
				end
			end
		end
		return max(a, cw), max(b, ch)
	end
	--- поставить элемент: x, y от угла родителя, готовые размеры, масштаб снаружи; затем детей
	function arrange(n, L, x, y, w, h, s)
		L.x, L.y = x, y
		if not L.d and L.w == w and L.h == h and L.s == s then return end
		if L.p then prep(n, L) end
		L.w, L.h, L.s, L.d = w, h, s, false
		local k = s * L.sc
		L.sk, L.tr = k, nil
		local pl, pr, pt, pb = pads(L, w, h, k)
		L.pl, L.pr, L.pt, L.pb = pl, pr, pt, pb
		local W, H, ox, oy = w - pl - pr, h - pt - pb, pl, pt
		local F = L.sf
		if F then
			local th = F.th * k
			local cw, ch, ww, wh, bv, bh = 0, 0, w, h, false, false
			for _ = 1, 3 do
				cw, ch = max(0, w * F.xs + F.xo * k), max(0, h * F.ys + F.yo * k)
				if F.ax or F.ay then
					local bw, bb = max(cw, ww) - pl - pr, max(ch, wh) - pt - pb
					local a, b = content(n, L, bw, bb, k, if F.ax then INF else bw, if F.ay then INF else bb, F.ax, F.ay)
					if F.ax then cw = max(cw, a + pl + pr) end
					if F.ay then ch = max(ch, b + pt + pb) end
				end
				local live = F.on and th > 0
				local v2, h2 = live and F.dy and ch > wh + EPS, live and F.dx and cw > ww + EPS
				local w2 = w - if F.vi == "Always" or (F.vi == "ScrollBar" and v2) then th else 0
				local h2b = h - if F.hi == "Always" or (F.hi == "ScrollBar" and h2) then th else 0
				bv, bh = v2, h2
				if w2 == ww and h2b == wh then break end
				ww, wh = w2, h2b
			end
			L.cw, L.ch, L.ww, L.wh, L.bv, L.bh, L.th = cw, ch, ww, wh, bv, bh, th
			local bw, bb = max(cw, ww), max(ch, wh)
			L.cx, L.cy = clamp(F.px * k, 0, bw - ww), clamp(F.py * k, 0, bb - wh)
			W, H, ox, oy = bw - pl - pr, bb - pt - pb, pl - L.cx + if F.left and ww < w then w - ww else 0, pt - L.cy
		end
		if #L.kids == 0 then
			L.acw, L.ach = 0, 0
			return
		end
		if L.lay then (if L.lay.kind == "list" then list else grid)(n, L, W, H, k, max(W, 0), max(H, 0), false, false, true, ox, oy)
		else
			for _, c in L.kids do
				local C = c._L
				local cw, ch = measure(c, C, W, H, k, max(W, 0), max(H, 0))
				arrange(c, C, ox + W * C.pxs + C.pxo * k - C.anx * cw, oy + H * C.pys + C.pyo * k - C.any * ch, cw, ch, k)
			end
		end
	end

	---------------------------------------------------------------- корни
	local function viewport() return M.viewport or Vector2.new(1280, 720) end
	local function camera()
		local ws = In.svc("Workspace")
		return ws and ws.CurrentCamera
	end
	--- положение и размер экрана: ScreenGui, BillboardGui (по камере), SurfaceGui
	local function area(g)
		local vp = viewport()
		if g._c == "ScreenGui" then
			local i = val(g, "ScreenInsets").Name
			if i == "None" or i == "DeviceSafeInsets" then return 0, -TOPBAR, vp.X, vp.Y end
			if i == "TopbarSafeInsets" then return 0, -TOPBAR, vp.X, TOPBAR end
			return 0, 0, vp.X, vp.Y - TOPBAR
		elseif g._c == "BillboardGui" then
			local z = val(g, "Size")
			local a = g._p.Adornee
			if not M.isInst(a) then a = g._par end
			local cam = camera()
			local pos = nil
			if a and M.isInst(a) then
				if a._i.anc.BasePart then pos = a.Position elseif a._i.anc.Attachment then pos = a.WorldPosition elseif a._i.anc.Model then pos = a:GetPivot().Position end
			end
			local ppx, cx, cy = 40, vp.X / 2, vp.Y / 2 -- без камеры: 40 px на stud, посередине
			if cam and pos then
				pos += val(g, "StudsOffsetWorldSpace") + cam.CFrame:VectorToWorldSpace(val(g, "StudsOffset"))
				local p = cam:WorldToViewportPoint(pos)
				if p.Z > 0 then
					ppx = vp.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2) * p.Z)
					cx, cy = p.X, p.Y
				end
			end
			local w, h = z.X.Scale * ppx + z.X.Offset, z.Y.Scale * ppx + z.Y.Offset
			local so = val(g, "SizeOffset")
			return cx - w / 2 + so.X * w, cy - h / 2 - so.Y * h - TOPBAR, w, h
		elseif g._c == "SurfaceGui" then
			local c = val(g, "CanvasSize")
			local a = g._p.Adornee
			if not M.isInst(a) then a = g._par end
			if val(g, "SizingMode").Name == "PixelsPerStud" and a and M.isInst(a) and a._i.anc.BasePart then
				local q, f, sz = val(g, "PixelsPerStud"), val(g, "Face").Name, a.Size
				if f == "Front" or f == "Back" then return 0, 0, sz.X * q, sz.Y * q elseif f == "Left" or f == "Right" then return 0, 0, sz.Z * q, sz.Y * q end
				return 0, 0, sz.X * q, sz.Z * q
			end
			return 0, 0, c.X, c.Y
		end
		return 0, 0, vp.X, vp.Y
	end
	local function layoutRoot(g)
		local L = node(g)
		local x, y, w, h = area(g)
		if L.d or L.w ~= w or L.h ~= h then
			L.d = true
			arrange(g, L, x, y, w, h, 1)
		end
		L.x, L.y = x, y
		return L
	end
	Y.root = layoutRoot
	local function ensure(n)
		local g = n
		while g and not g._i.anc.LayerCollector do g = g._par end
		if not g then return nil end
		layoutRoot(g)
		return rawget(n, "_L")
	end
	local function absPos(L)
		local x, y = 0, 0
		while L do
			x += L.x
			y += L.y
			L = L.up
		end
		return x, y
	end
	Y.absPos = absPos
	local function textOf(L)
		if not L.tr then L.tr = textFit(L.t, L.sk, L.w - L.pl - L.pr, L.h - L.pt - L.pb) end
		return L.tr
	end
	local ZERO = Vector2.zero
	function Y.get(n, k)
		if n._i.anc.UILayout then
			local p = n._par
			local L = p and p._i.anc.GuiBase2d and ensure(p)
			if not L or not L.lay or L.lay.inst ~= n then return ZERO end
			if k == "AbsoluteContentSize" then return Vector2.new(L.acw or 0, L.ach or 0) end
			if k == "AbsoluteCellSize" then return Vector2.new(L.cellw or 0, L.cellh or 0) end
			if k == "AbsoluteCellCount" then return Vector2.new(L.ccx or 0, L.ccy or 0) end
			return ZERO
		end
		local L = ensure(n)
		if k == "AbsoluteRotation" then
			local r = 0
			while L do r += L.rot L = L.up end
			return r
		end
		if not L then return ZERO end
		if k == "AbsoluteSize" then return Vector2.new(L.w, L.h) end
		if k == "AbsolutePosition" then return Vector2.new(absPos(L)) end
		if k == "AbsoluteCanvasSize" then return Vector2.new(L.cw or L.w, L.ch or L.h) end
		if k == "AbsoluteWindowSize" then return Vector2.new(L.ww or L.w, L.wh or L.h) end
		return ZERO
	end
	function Y.textBounds(n)
		local L = ensure(n)
		if not L or not L.t or L.ghost or L.t.text == "" then return ZERO end
		local R = textOf(L)
		return Vector2.new(R.w, R.h)
	end
	function Y.textFits(n)
		local L = ensure(n)
		return not L or not L.t or L.t.text == "" or textOf(L).fits
	end
	function Y.measure(text, size, font, width, rich)
		if text == "" then return Vector2.new(0, 0) end
		local fam, wt, ital = fontOf(font)
		local R = lines(shape(text, rich and 1, fam, wt, ital, max(1, floor(size + 1e-4))), if width and width > 0 and width < 1e6 then width else nil, 1)
		return Vector2.new(R.w, R.h)
	end
	--- строки для рисования: { size, lines = { { y (базовая линия), h, runs = { { x, s, adv, f, em, st } } } } } от угла элемента
	function Y.text(n)
		local L = ensure(n)
		if not L or not L.t or L.t.text == "" then return nil end
		local R, S = textOf(L), nil
		S = R.S
		local xa, ya = HA[val(n, "TextXAlignment").Name] or 0, VA[val(n, "TextYAlignment").Name] or 0
		local W, H = L.w - L.pl - L.pr, L.h - L.pt - L.pb
		local top = L.pt + (H - R.h) * ya
		local left = val(n, "MaxVisibleGraphemes")
		if not left or left < 0 then left = INF end
		local out = {}
		for _, q in R.lines do
			local x = L.pl + (W - q[3]) * xa
			local up = S.f0.up / S.f0.h
			local runs, r = {}, nil
			local lf, le, ls
			for i = q[1], q[2] do
				left -= 1
				if left < 0 then break end
				local f, em, st = S.f[i] or S.f0, S.em[i] or S.em0, S.st[i]
				if not r or f ~= lf or em ~= le or st ~= ls then
					r = { x = x, s = {}, adv = {}, f = f, em = em, st = st, size = S.sz[i] or S.size }
					table.insert(runs, r)
					lf, le, ls = f, em, st
				end
				table.insert(r.s, S.ch[i])
				table.insert(r.adv, S.adv[i])
				x += S.adv[i]
			end
			if q.dots and left > 0 then table.insert(runs, { x = x, s = { ".", ".", "." }, adv = { q.dots, q.dots, q.dots }, f = S.f0, em = S.em0, size = S.size }) end
			local base = floor(up * q[4] + 0.5)
			if S.styled then
				base = 0
				for _, e in runs do base = max(base, floor(e.f.up / e.f.h * e.size + 0.5)) end
			end
			table.insert(out, { y = top + q[5] + base, h = q[4], top = top + q[5], runs = runs })
		end
		return { size = R.size, lines = out, w = R.w, h = R.h }
	end

	---------------------------------------------------------------- изменения
	-- свойства, от которых раскладка не зависит
	local SKIP = {}
	for w in string.gmatch([[BackgroundColor3 BackgroundTransparency BorderColor3 BorderSizePixel BorderMode Image ImageColor3 ImageTransparency ImageRectOffset ImageRectSize ImageContent ScaleType SliceCenter SliceScale TileSize ResampleMode HoverImage PressedImage
TextColor3 TextTransparency TextStrokeColor3 TextStrokeTransparency TextXAlignment TextYAlignment MaxVisibleGraphemes Active AutoButtonColor Modal Selected Selectable ClipsDescendants Interactable Style Transparency Color Thickness Enabled ApplyStrokeMode LineJoinMode CornerRadius TopLeftRadius TopRightRadius BottomLeftRadius BottomRightRadius
ScrollBarImageColor3 ScrollBarImageTransparency TopImage MidImage BottomImage ElasticBehavior GroupColor3 GroupTransparency Ambient LightColor LightDirection CurrentCamera ImageColor3 DisplayOrder ZIndexBehavior ResetOnSpawn NextSelectionUp NextSelectionDown NextSelectionLeft NextSelectionRight SelectionImageObject SelectionGroup SelectionOrder
Offset Spread BlurRadius ShowBehindParent Mode Archivable AlwaysOnTop LightInfluence MaxDistance ClearTextOnFocus MultiLine CursorPosition SelectionStart TextEditable ShowNativeInput Localize AutoLocalize RootLocalizationTable PlaceholderColor3 BorderOffset BorderStrokePosition StrokeSizingMode]], "%w+") do SKIP[w] = true end
	local dirtyRoots = {} -- корни, которые менялись после последнего flush
	--- вызывается имитацией при каждой смене свойства или состава детей ("_ch")
	function Y.dirty(self, k)
		if SKIP[k] or k == nil then return end
		local anc = self._i.anc
		local n = self
		if anc.UIBase then n = self._par if not n then return end
		elseif not anc.GuiBase2d then
			-- папка внутри экрана: дети принадлежат ближайшему элементу выше
			if k ~= "_ch" then return end
			while n and not n._i.anc.GuiBase2d do n = n._par end
			if not n then return end
		end
		local L = rawget(n, "_L")
		if k == "ZIndex" then
			if L and L.up then L.up.zs = nil end
			return
		end
		if L then
			L.p, L.q = true, nil
			if k == "_ch" or anc.UIBase then L.k = true end
			if (k == "LayoutOrder" or k == "Name") and L.up then L.up.so = nil end
		end
		local up = L
		while up do
			if up.d and up ~= L then break end
			up.d, up.q = true, nil
			if up.root then dirtyRoots[up.n] = true end
			if not up.up and not up.root then
				-- ещё не привязан к родителю раскладкой: предки могли быть чистыми
				local p = up.n._par
				while p and not rawget(p, "_L") do p = p._par end
				up = p and p._L or nil
				continue
			end
			up = up.up
		end
	end

	-- подписки GetPropertyChangedSignal на вычисляемые размеры: сверяются раз за шаг имитации
	local WATCH = { AbsoluteSize = true, AbsolutePosition = true, AbsoluteContentSize = true, AbsoluteCanvasSize = true, AbsoluteWindowSize = true, AbsoluteRotation = true, TextBounds = true, TextFits = true, AbsoluteCellSize = true, AbsoluteCellCount = true }
	local watch = setmetatable({}, { __mode = "k" })
	local oldSignal = Methods.Instance.GetPropertyChangedSignal
	Methods.Instance.GetPropertyChangedSignal = function(self, k)
		local s = oldSignal(self, k)
		if WATCH[k] and (self._i.anc.GuiBase2d or self._i.anc.UILayout) then
			local w = watch[self]
			if not w then w = {} watch[self] = w end
			if w[k] == nil then w[k] = self[k] end
		end
		return s
	end
	function Y.flush()
		if not next(watch) then return end
		for _ = 1, 4 do
			local any = false
			for n, w in table.clone(watch) do
				if n._dead then watch[n] = nil continue end
				for k, was in w do
					local now = n[k]
					if now ~= was then
						w[k] = now
						any = true
						fireProp(n, k)
					end
				end
			end
			if not any then break end
		end
	end

	---------------------------------------------------------------- попадание
	--- дети в порядке рисования (Sibling: ZIndex, затем порядок добавления)
	local function drawOrder(L)
		local zs = L.zs
		if zs then return zs end
		zs = table.clone(L.kids)
		local plainZ = true
		for _, c in zs do if (c._p.ZIndex or 1) ~= 1 then plainZ = false break end end
		if not plainZ then table.sort(zs, function(a, b) local x, y = a._p.ZIndex or 1, b._p.ZIndex or 1 if x ~= y then return x < y end return a._L.i < b._L.i end) end
		L.zs = zs
		return zs
	end
	Y.drawOrder = drawOrder
	--- экраны игрока снизу вверх
	function Y.screens(pg)
		local o = {}
		for i, g in pg._ch do if g._c == "ScreenGui" and g._p.Enabled ~= false then table.insert(o, { g, g._p.DisplayOrder or 0, i }) end end
		table.sort(o, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[3] < b[3] end)
		for i, q in o do o[i] = q[1] end
		return o
	end
	local function clipsNow(n, turned) return (n._c == "ScrollingFrame" or n._c == "CanvasGroup" or val(n, "ClipsDescendants") == true) and (not turned or n._c == "CanvasGroup") end
	local function walk(n, L, x, y, px, py, turned, out)
		if L.p then prep(n, L) end
		if not L.vis then return end
		if L.rot % 360 ~= 0 then
			local cx, cy, a = x + L.w / 2, y + L.h / 2, -math.rad(L.rot)
			local dx, dy = px - cx, py - cy
			px, py = cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)
			turned = true
		end
		local inside = px >= x and py >= y and px < x + L.w and py < y + L.h
		if inside or not clipsNow(n, turned) then
			local zs = drawOrder(L)
			for i = #zs, 1, -1 do
				local C = zs[i]._L
				walk(zs[i], C, x + C.x, y + C.y, px, py, turned, out)
			end
		end
		if inside then table.insert(out, n) end
	end
	--- элементы под точкой сверху вниз (координаты как у AbsolutePosition)
	function Y.at(pg, px, py)
		local out = {}
		local ss = Y.screens(pg)
		for i = #ss, 1, -1 do
			local L = layoutRoot(ss[i])
			local zs = drawOrder(L)
			for j = #zs, 1, -1 do
				local C = zs[j]._L
				walk(zs[j], C, L.x + C.x, L.y + C.y, px, py, false, out)
			end
		end
		return out
	end
	local function sinks(n)
		if n._p.Interactable == false then return false end
		if n._i.anc.GuiButton or n._c == "TextBox" then return n._p.Active ~= false end
		return n._p.Active == true
	end
	--- элемент, который примет нажатие в точке (или nil)
	function Y.target(pg, px, py)
		for _, n in Y.at(pg, px, py) do if sinks(n) then return n end end
		return nil
	end

	---------------------------------------------------------------- мышь и касания
	local function clientCtx()
		for _, c in M.contexts do if c.player then return c end end
		return nil
	end
	local function ctxOfGui(n)
		local p = n
		while p do
			if p._c == "Player" then return p._ctx end
			p = p._par
		end
		return clientCtx()
	end
	local function guiOf(ctx) return ctx.player and ctx.player:FindFirstChild("PlayerGui") end
	local function only(ctx) return function(x) return x == ctx or x == nil end end
	local okKey, noKey = pcall(function() return Enum.KeyCode.Unknown end)
	if not okKey then noKey = Enum.KeyCode.World95 end -- в списке Lune нет KeyCode.Unknown: берём клавишу, которой нет ни у кого
	--- InputObject один и тот же от начала до конца (движение мыши — всегда один): на этом держится перетаскивание
	local function input(ctx, kind, state, delta)
		ctx.io = ctx.io or {}
		local io = ctx.io[kind]
		local new = not io or state == "Begin"
		if new then
			io = M.newRaw("InputObject")
			io._p.UserInputType, io._p.KeyCode, io._p.Delta = Enum.UserInputType[kind], noKey, Vector3.zero
			ctx.io[kind] = io
		end
		local p = io._p
		local pos, st = Vector3.new(ctx.mouse.X, ctx.mouse.Y - TOPBAR, delta or 0), Enum.UserInputState[state]
		local was, ws = p.Position, p.UserInputState
		if not new and not delta then p.Delta = pos - was end
		p.Position, p.UserInputState = pos, st
		if not new then
			if was ~= pos then fireProp(io, "Position") end
			if ws ~= st then fireProp(io, "UserInputState") end
		end
		return io
	end
	local function uis() return In.svc("UserInputService") end
	--- кто теперь под курсором: MouseEnter/MouseLeave и начало-конец ввода
	local function hover(ctx, list, io, f, quiet)
		local now, was = {}, ctx.over or {}
		local x, y = ctx.mouse.X, ctx.mouse.Y - TOPBAR
		for _, n in list do now[n] = true end
		for n in was do
			if not now[n] and not n._dead then
				fire(n._sig.MouseLeave, f, x, y)
				if not quiet then fire(n._sig.InputEnded, f, io) end
			end
		end
		for i = #list, 1, -1 do
			local n = list[i]
			if not was[n] and not n._dead then
				fire(n._sig.MouseEnter, f, x, y)
				if not quiet then fire(n._sig.InputBegan, f, io) end
			end
		end
		ctx.over = now
		return now
	end
	--- курсор в точку экрана (полные координаты, с верхней панелью); у телефона событий нет, пока палец не касается экрана
	local function move(ctx, x, y)
		ctx.mouse = Vector2.new(x, y)
		if M.mobile and not ctx.finger then return end
		local pg = guiOf(ctx)
		local f = only(ctx)
		local io = input(ctx, if M.mobile then "Touch" else "MouseMovement", "Change")
		if pg then
			local list = Y.at(pg, x, y - TOPBAR)
			local now = hover(ctx, list, io, f)
			for _, n in list do
				if n._dead then continue end
				fire(n._sig.MouseMoved, f, x, y - TOPBAR)
				fire(n._sig.InputChanged, f, io)
			end
			-- нажатый элемент видит движение и за своими пределами
			local held = ctx.held
			if held and not now[held] and not held._dead then fire(held._sig.InputChanged, f, io) end
		end
		fire(uis()._sig.InputChanged, f, io, false)
		if M.mobile then fire(uis()._sig.TouchMoved, f, io, false) end
	end
	local NAME = { MouseButton1 = "MouseButton1", MouseButton2 = "MouseButton2", Touch = "MouseButton1" }
	--- нажать или отпустить кнопку мыши там, где курсор
	local function press(ctx, button, down, processed)
		ctx.keys[button] = down or nil
		local f = only(ctx)
		local pg = guiOf(ctx)
		local kind = if M.mobile and button == "MouseButton1" then "Touch" else button
		local io = input(ctx, kind, if down then "Begin" else "End")
		local x, y = ctx.mouse.X, ctx.mouse.Y
		local top = nil
		if pg and processed == nil then
			local list = Y.at(pg, x, y - TOPBAR)
			for _, n in list do if sinks(n) then top = n break end end
			if kind == "Touch" and down then hover(ctx, list, io, f, true) end
			for _, n in list do
				fire(n._sig[if down then "InputBegan" else "InputEnded"], f, io)
				if n == top then break end
			end
		end
		local was = ctx.held
		if down then
			ctx.held = top
			if ctx.focus and ctx.focus ~= top then ctx.focus:ReleaseFocus(false) end
			if top and top._c == "TextBox" and top._p.TextEditable ~= false then top:CaptureFocus() end
		else
			ctx.held = nil
			if was and was ~= top and not was._dead then fire(was._sig.InputEnded, f, io) end
		end
		if top and top._i.anc.GuiButton and NAME[button] then fire(top._sig[button .. (if down then "Down" else "Up")], f, x, y - TOPBAR) end
		fire(uis()._sig[if down then "InputBegan" else "InputEnded"], f, io, if processed ~= nil then processed else top ~= nil)
		if not down and top and top == was and top._i.anc.GuiButton and not top._dead then
			fire(top._sig[button .. "Click"], f)
			if button == "MouseButton1" then fire(top._sig.Activated, f, io, 1) end
			if M.mobile then fire(top._sig.TouchTap, f, { Vector2.new(x, y - TOPBAR) }) end
		end
		if kind == "Touch" then
			ctx.finger = down or nil
			fire(uis()._sig[if down then "TouchStarted" else "TouchEnded"], f, io, if processed ~= nil then processed else top ~= nil)
			if not down then hover(ctx, {}, io, f, true) end
		end
		return top
	end
	local function center(n)
		if M.isInst(n) then
			local L = ensure(n)
			if not L then return nil end
			-- центр с учётом повёрнутых предков
			local x, y = absPos(L)
			local cx, cy = x + L.w / 2, y + L.h / 2
			local up = L.up
			while up do
				if up.rot % 360 ~= 0 then
					local ux, uy = absPos(up)
					local ox, oy, a = ux + up.w / 2, uy + up.h / 2, math.rad(up.rot)
					local dx, dy = cx - ox, cy - oy
					cx, cy = ox + dx * math.cos(a) - dy * math.sin(a), oy + dx * math.sin(a) + dy * math.cos(a)
				end
				up = up.up
			end
			return cx, cy + TOPBAR
		end
		return n.X, n.Y
	end
	--- M.mouse(x, y) | M.mouse(ctx, x, y) — движение; M.mouse(ctx, "MouseButton1", нажата?, processed?) — кнопка
	function M.mouse(a, b, c, d)
		if type(a) == "number" then return move(clientCtx(), a, b) end
		if type(b) == "number" then return move(a, b, c) end
		return press(a, b, c, d)
	end
	function M.wheel(ctx, dz)
		local f = only(ctx)
		local io = input(ctx, "MouseWheel", "Change", dz)
		local pg = guiOf(ctx)
		local gp = false
		if pg then
			for _, n in Y.at(pg, ctx.mouse.X, ctx.mouse.Y - TOPBAR) do
				fire(n._sig.InputChanged, f, io)
				fire(n._sig[if dz > 0 then "MouseWheelForward" else "MouseWheelBackward"], f, ctx.mouse.X, ctx.mouse.Y - TOPBAR)
				local L = n._L
				if not gp and n._c == "ScrollingFrame" and L.bv then
					n.CanvasPosition = Vector2.new(L.cx / L.sk, clamp(L.cy / L.sk - dz * 60, 0, (max(L.ch, L.wh) - L.wh) / L.sk))
					gp = true
				end
				if gp or sinks(n) then gp = true break end
			end
		end
		fire(uis()._sig.InputChanged, f, io, gp)
	end
	--- нажать кнопку GUI, как это сделал бы игрок: курсор в центр, проверка видимости и перекрытия. → нажалась ли; force — без проверок
	function M.click(btn, button, force)
		assert(M.isInst(btn) and btn._i.anc.GuiObject, "click: не элемент GUI")
		if button == true then button, force = nil, true end
		button = button or "MouseButton1"
		local ctx = ctxOfGui(btn)
		local why
		local p = btn
		while p and p._i.anc.GuiObject do if p._p.Visible == false then why = `скрыт {p:GetFullName()}` break end p = p._par end
		if not why then
			if not p then why = "не на экране" elseif p._i.anc.LayerCollector and p._p.Enabled == false then why = `экран {p._n} выключен` end
		end
		if btn._p.Interactable == false then why = "Interactable = false" end
		if not why and ctx then
			local x, y = center(btn)
			if not x then why = "не на экране"
			else
				move(ctx, x, y)
				local t = Y.target(guiOf(ctx), x, y - TOPBAR)
				if p._c ~= "ScreenGui" or t == btn or (t and t:IsDescendantOf(btn)) then
					if t == btn then
						press(ctx, button, true)
						press(ctx, button, false)
						return true
					elseif t then why = `нажатие забирает {t:GetFullName()}` end
				else why = if t then `перекрыт элементом {t:GetFullName()}` else `точка {floor(x)}, {floor(y)} вне элемента (обрезан или вне экрана)` end
			end
		end
		if why and not force then
			table.insert(M.warnings, `click {btn:GetFullName()}: {why}`)
			if not M.quiet then print(`[click] {btn:GetFullName()}: {why}`) end
			return false
		end
		fire(btn._sig.MouseButton1Click, nil)
		fire(btn._sig.Activated, nil, M.newRaw("InputObject"), 1)
		return true
	end
	--- перетащить: from, to — элементы или точки экрана Vector2; before(ctx) вызывается перед отпусканием
	function M.drag(from, to, before)
		local ctx = if M.isInst(from) then ctxOfGui(from) else clientCtx()
		local x0, y0 = center(from)
		move(ctx, x0, y0)
		press(ctx, "MouseButton1", true)
		M.step()
		local x1, y1 = center(to)
		for i = 1, 6 do
			move(ctx, x0 + (x1 - x0) * i / 6, y0 + (y1 - y0) * i / 6)
			M.step()
		end
		if before then before(ctx) end
		press(ctx, "MouseButton1", false)
		M.step()
	end
	--- ввести текст в поле: M.type(поле, "текст", true — нажать Enter)
	function M.type(box, text, enter)
		box:CaptureFocus()
		box.Text = text
		box:ReleaseFocus(enter == true)
	end
	function M.resize(w, h)
		M.viewport = Vector2.new(w, h)
		local cam = camera()
		if cam then fireProp(cam, "ViewportSize") end
		for _, c in M.contexts do if c.player then for _, g in c.player.PlayerGui:GetChildren() do if g._i.anc.ScreenGui then Y.dirty(g, "_ch") end end end end
	end
	M.setViewport = M.resize

	---------------------------------------------------------------- подключение
	local function method(class, k, f)
		Methods[class] = Methods[class] or {}
		Methods[class][k] = f
		for c, m in In.methodCache do if classInfo(c).anc[class] then m[k] = f end end
	end
	method("BasePlayerGui", "GetGuiObjectsAtPosition", function(self, x, y) return Y.at(self, x, y) end)
	method("GuiService", "GetGuiInset", function() return Vector2.new(0, TOPBAR), Vector2.zero end)
	method("Camera", "WorldToScreenPoint", function(self, p)
		local v, on = self:WorldToViewportPoint(p)
		return Vector3.new(v.X, v.Y - TOPBAR, v.Z), on
	end)
	method("Camera", "ScreenPointToRay", function(self, x, y, d) return self:ViewportPointToRay(x, y + TOPBAR, d) end)
	method("TextBox", "CaptureFocus", function(self)
		local ctx = ctxOfGui(self)
		if ctx then
			if ctx.focus == self then return end
			ctx.focus = self
		end
		fire(self._sig.Focused, nil)
		if self.ClearTextOnFocus then self.Text = "" end
	end)
	method("TextBox", "ReleaseFocus", function(self, enter)
		local ctx = ctxOfGui(self)
		if ctx then
			if ctx.focus ~= self then return end
			ctx.focus = nil
		end
		fire(self._sig.FocusLost, nil, enter or false, nil)
	end)
	method("TextBox", "IsFocused", function(self) local ctx = ctxOfGui(self) return ctx ~= nil and ctx.focus == self end)
	method("UserInputService", "GetFocusedTextBox", function() local ctx = In.current() or clientCtx() return ctx and ctx.focus or nil end)
	-- Path2D: точки хранятся в _pts, координаты — доли и пиксели родителя
	local function pts(self) if not self._pts then self._pts = {} end return self._pts end
	local function bez(self)
		local L = ensure(self._par)
		local w, h, k = L and L.w or 0, L and L.h or 0, L and L.sk or 1
		local o = {}
		for i, p in pts(self) do
			local function v(u) return Vector2.new(u.X.Scale * w + u.X.Offset * k, u.Y.Scale * h + u.Y.Offset * k) end
			local c = v(p.Position)
			o[i] = { c, c + v(p.LeftTangent), c + v(p.RightTangent) }
		end
		local seg = {}
		for i = 1, #o - 1 do table.insert(seg, { o[i][1], o[i][3], o[i + 1][2], o[i + 1][1] }) end
		if self.Closed and #o > 1 then table.insert(seg, { o[#o][1], o[#o][3], o[1][2], o[1][1] }) end
		return seg
	end
	Y.path = bez
	local function at(q, t)
		local u = 1 - t
		return q[1] * (u * u * u) + q[2] * (3 * u * u * t) + q[3] * (3 * u * t * t) + q[4] * (t * t * t)
	end
	local function along(self, t)
		local seg = bez(self)
		if #seg == 0 then return Vector2.zero, Vector2.zero end
		local x = clamp(t, 0, 1) * #seg
		local i = min(#seg, floor(x) + 1)
		local d = 1e-3
		local a = at(seg[i], x - i + 1)
		return a, (at(seg[i], min(1, x - i + 1 + d)) - at(seg[i], max(0, x - i + 1 - d)))
	end
	local function check(p) assert(M.typeof(p) == "Path2DControlPoint", "Path2D: ожидается Path2DControlPoint") return p end
	method("Path2D", "SetControlPoints", function(self, t) assert(#t <= 100, "Path2D: не больше 100 точек") for _, p in t do check(p) end self._pts = table.clone(t) end)
	method("Path2D", "GetControlPoints", function(self) return table.clone(pts(self)) end)
	method("Path2D", "GetControlPoint", function(self, i) return pts(self)[i] end)
	method("Path2D", "InsertControlPoint", function(self, i, p) table.insert(pts(self), i, check(p)) end)
	method("Path2D", "RemoveControlPoint", function(self, i) table.remove(pts(self), i) end)
	method("Path2D", "UpdateControlPoint", function(self, i, p) assert(pts(self)[i], "Path2D: нет такой точки") pts(self)[i] = check(p) end)
	method("Path2D", "GetMaxControlPoints", function() return 100 end)
	method("Path2D", "GetSegmentCount", function(self) return #bez(self) end)
	method("Path2D", "GetPositionOnCurve", function(self, t) local p = along(self, t) return roblox.UDim2.fromOffset(p.X, p.Y) end)
	method("Path2D", "GetTangentOnCurve", function(self, t) local _, d = along(self, t) return d.Unit end)
	method("Path2D", "GetLength", function(self)
		local l, prev = 0, nil
		for _, q in bez(self) do for i = 0, 24 do local p = at(q, i / 24) if prev then l += (p - prev).Magnitude end prev = p end end
		return l
	end)
	local function arc(self, t)
		local all, l = {}, 0
		local n = max(1, #bez(self)) * 24
		for i = 0, n do
			local p = along(self, i / n)
			if i > 0 then l += (p - all[i].p).Magnitude end
			all[i + 1] = { p = p, l = l }
		end
		for i, e in all do if e.l >= t * l then return (i - 1) / n end end
		return 1
	end
	method("Path2D", "GetPositionOnCurveArcLength", function(self, t) local p = along(self, arc(self, t)) return roblox.UDim2.fromOffset(p.X, p.Y) end)
	method("Path2D", "GetTangentOnCurveArcLength", function(self, t) local _, d = along(self, arc(self, t)) return d.Unit end)
	-- прокрутить дальше конца холста нельзя: значение возвращается к пределу
	Getters.CanvasPosition = function(self)
		if self._c ~= "ScrollingFrame" then return false end
		local p = self._p.CanvasPosition or ZERO
		local L = (p.X ~= 0 or p.Y ~= 0) and ensure(self)
		if L and L.sf and L.sk > 0 then
			local x, y = (L.cx or 0) / L.sk, (L.cy or 0) / L.sk
			if math.abs(p.X - x) > 0.01 or math.abs(p.Y - y) > 0.01 then
				p = Vector2.new(x, y)
				self._p.CanvasPosition = p
			end
		end
		return true, p
	end
	Getters.TextFits = function(self, i) if i.props.TextFits then return true, Y.textFits(self) end return false end
	Getters.ContentText = function(self, i)
		if not i.props.ContentText then return false end
		local t = self.Text
		if self._p.RichText == true then t = plain(t) end
		return true, t
	end
	for _, k in { "AbsoluteCellSize", "AbsoluteCellCount" } do Getters[k] = function(self, i) if i.anc.UILayout then return true, Y.get(self, k) end return false end end
	-- IgnoreGuiInset и ScreenInsets — одно и то же свойство в двух видах
	Setters.IgnoreGuiInset = function(self, i, v)
		if self._c ~= "ScreenGui" then return false end
		if type(v) ~= "boolean" then return false end
		self._p.ScreenInsets = if v then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets
		Y.dirty(self, "ScreenInsets")
		return false
	end
	-- общий радиус задаёт все четыре угла
	Setters.CornerRadius = function(self, _, v)
		if self._c == "UICorner" then for _, k in { "TopLeftRadius", "TopRightRadius", "BottomRightRadius", "BottomLeftRadius" } do self._p[k] = v end end
		return false
	end
	return Y
end
