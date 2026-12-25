--!nonstrict
--[[ Числа урона и короткие надписи над миром. Один слой ScreenGui, точка мира проецируется на экран каждый кадр — это дешевле шестидесяти BillboardGui.
Floaters.number(pos, величина, вид) — вид как в событии dmg: 0 обычный, 1 крит, 2 периодический, 3 по герою, 4 блок, 5 уклонение, 6 лечение, 7 иммунитет; плюс 10 × стихия
Floaters.text(pos, текст, цвет, размер) — короткая надпись: всплывает и тает. Настройка dmg = false прячет числа. ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local UI = script.Parent.Parent.UI
local Ui, Theme = require(UI.Ui), require(UI.Theme)
local Format = require(Ctl.Shared.Core.Format)
local V, V2 = Vector3.new, Vector2.new
local floor, max, min, random, clamp = math.floor, math.max, math.min, math.random, math.clamp

local Floaters = {}
local MAX = 60
local COLOR = { [0] = "f6eee0", "ff9a48", "8cd6ff", "ffe85e", "ca90ff" } -- по стихиям
local HOT = { [0] = "ffe9a8", "ffc070", "c8f0ff", "fffbb0", "eac8ff" } -- крит
local root
local live, free = {}, {}
local sums = {} -- складываемые числа: ключ → надпись, пока её полсекунды не вышли
local lane = 0

local function word(en: string, ru: string): string return if Ctl.Loc.lang == "ru" then ru else en end
local function shown(): boolean return not Ctl.State or Ctl.State.setting("dmg", true) ~= false end
local function take()
	local q = table.remove(free)
	if not q then
		if not root then root = Ui.screen("Floaters", 0, { full = true }) end
		local t = Ui.text(root, "", { size = 20, font = "black", color = "text", x = "c", exact = true })
		t.AnchorPoint, t.AutomaticSize, t.Size = V2(0.5, 0.5), Enum.AutomaticSize.None, UDim2.fromOffset(240, 44)
		t.Name = "N"
		local s = Instance.new("UIStroke")
		s.Color, s.Thickness, s.LineJoinMode = Color3.new(0.04, 0.03, 0.05), 2, Enum.LineJoinMode.Round
		s.Parent = t
		local k = Instance.new("UIScale")
		k.Parent = t
		q = { lab = t, line = s, k = k }
	end
	return q
end
local function drop(i: number)
	local q = live[i]
	q.lab.Visible = false
	if q.key and sums[q.key] == q then sums[q.key] = nil end
	live[i] = live[#live]
	live[#live] = nil
	free[#free + 1] = q
end
--[[ Надпись. o: size, color, life, up — на сколько поднимется, side — снос вбок, off — отступ сразу, pop — рывок размера, font, key — копить, hold — сколько стоит, line ]]
local function add(pos: Vector3, text: string, o)
	if #live >= MAX then
		-- места нет: уступает самая старая из мелких
		local w, wt = 1, -1
		for i, q in live do
			local t = q.t / q.life + (if q.big then 0 else 1)
			if t > wt then w, wt = i, t end
		end
		drop(w)
	end
	local q = take()
	q.p, q.t, q.life, q.up, q.side, q.pop, q.key, q.hold, q.big = pos, 0, o.life or 0.8, o.up or 46, o.side or 0, o.pop or 1.25, o.key, o.hold or 0, o.pop and o.pop > 1.5
	q.x, q.y, q.dy, q.fall, q.off = nil, nil, 0, o.fall or 0, o.off or 0
	q.w, q.h = (utf8.len(text) or #text) * (o.size or 20) * 0.29, (o.size or 20) * 0.5 -- примерно половина ширины и высоты
	local l = q.lab
	l.Text, l.TextSize, l.TextColor3 = text, o.size or 20, if typeof(o.color) == "Color3" then o.color else Color3.fromHex(o.color or "ffffff")
	l.FontFace = Theme.font[o.font or "black"]
	l.TextTransparency, q.line.Transparency, q.line.Thickness = 0, 0.15, o.line or 2
	l.ZIndex = if q.big then 3 elseif o.key then 1 else 2
	l.Visible = false
	live[#live + 1] = q
	if q.key then sums[q.key] = q end
	return q
end
-- чередование сторон: соседние числа расходятся веером
local function fan(w: number): number
	lane = (lane + 0.618) % 1
	return (lane - 0.5) * 2 * w
end
--- Накапливать величину в одной надписи полсекунды.
local function pile(key: string, pos: Vector3, v: number, sign: string, o)
	local q = sums[key]
	if q and q.t < 0.5 then
		q.sum += v
		q.p = pos
		q.lab.Text = sign .. Format.short(max(1, floor(q.sum + 0.5)))
		return
	end
	o.key, o.hold = key, 0.5
	add(pos, sign .. Format.short(max(1, floor(v + 0.5))), o).sum = v
end

function Floaters.number(pos: Vector3, v: number, code: number, id: any)
	if not shown() then return end
	local kind, dt = code % 10, clamp(code // 10, 0, 4)
	if kind == 0 then
		add(pos, Format.short(max(1, floor(v + 0.5))), { size = 21, color = COLOR[dt], side = fan(46), up = 40 + random() * 22, fall = 26 })
	elseif kind == 1 then
		add(pos, Format.short(max(1, floor(v + 0.5))) .. "!", { size = 33, color = HOT[dt], side = fan(34), up = 62 + random() * 16, life = 1.1, pop = 2.1, line = 2.8, fall = 14 })
	elseif kind == 2 then
		pile("d" .. tostring(id or 0) .. "_" .. dt, pos, v, "", { size = 15, color = COLOR[dt], side = fan(26), up = 30, life = 1, font = "bold", pop = 1.1, line = 1.5 })
	elseif kind == 3 then
		add(pos, "-" .. Format.short(max(1, floor(v + 0.5))), { size = 23, color = "ff5a4a", side = -24 + fan(30), up = 20, fall = 44, life = 0.85, pop = 1.4, line = 2.4 })
	elseif kind == 6 then
		pile("h" .. tostring(id or 0), pos, v, "+", { size = 19, color = "82ee8c", off = 26, side = 10 + fan(14), up = 46, life = 1.1, pop = 1.15 })
	else
		local s = if kind == 4 then word("Block", "Блок") elseif kind == 5 then word("Dodge", "Уклонение") else word("Immune", "Неуязвим")
		add(pos, if kind == 4 and v >= 1 then s .. " " .. Format.short(floor(v + 0.5)) else s, { size = 17, color = if kind == 5 then "c8ecff" elseif kind == 4 then "ffe2a0" else "c8c4cc", side = fan(24), up = 40, font = "bold", life = 0.8 })
	end
end
function Floaters.text(pos: Vector3, text: string, color, size: number?)
	add(pos, text, { size = size or 18, color = color or "ece6d8", up = 46, life = 1.3, font = "bold", pop = 1.15 })
end

local function hero(h: number): Vector3?
	local H = Ctl.Hero
	local p = H and H.pos and H.pos()
	if not p then
		local ch = Ctl.player.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		p = r and r.Position
	end
	return p and p + V(0, h, 0)
end
function Floaters.init()
	Ctl.ev("dmg", function(l)
		if not shown() then return end
		local En = Ctl.Entities
		for i = 1, #l, 3 do
			local id, v, code = l[i], l[i + 1], l[i + 2]
			local e = En and En.get(id)
			local p = if e then En.head(e) - V(0, min(2, e.radius * 0.6), 0) else hero(if code % 10 == 3 then 1.4 else 3.4)
			if p then Floaters.number(p, v, code, id) end
		end
	end)
	Ctl.ev("xp", function(n)
		local p = hero(1)
		if p and type(n) == "number" and n >= 1 then
			local q = sums.xp
			if q and q.t < 0.5 then
				q.sum += n
				q.p, q.lab.Text = p, `+{Format.short(floor(q.sum))} {word("XP", "опыта")}`
			else add(p, `+{Format.short(floor(n))} {word("XP", "опыта")}`, { size = 15, color = "b9a4ff", font = "body", key = "xp", hold = 0.5, up = 34, life = 1.4, pop = 1.05, line = 1.4, off = 64 }).sum = n end
		end
	end)
	Ctl.ev("clear", function() for i = #live, 1, -1 do drop(i) end end)
end

function Floaters.step(dt: number)
	if #live == 0 then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local s = Ui.scale
	for i = #live, 1, -1 do
		local q = live[i]
		q.t += dt
		if q.t >= q.life then drop(i) continue end
		local v, on = cam:WorldToViewportPoint(q.p)
		local l = q.lab
		if not on or v.Z < 0 or v.Z > 220 then
			l.Visible = false
			continue
		end
		-- пока копится — стоит на месте, потом всплывает; обычные числа под конец чуть оседают
		local t = max(0, q.t - q.hold) / (q.life - q.hold)
		local go = 1 - (1 - min(1, t * 1.6)) ^ 3
		local x = v.X / s + q.off + q.side * (0.4 + 0.6 * go)
		local y = v.Y / s - q.up * go + q.fall * t * t + q.dy
		if not q.x then
			-- новое число не ложится на соседние: встаёт над ними
			for _ = 1, 5 do
				local free = true
				for _, o in live do
					if o ~= q and o.x and math.abs(o.x - x) < (o.w + q.w) * 0.85 and math.abs(o.y - y) < (o.h + q.h) * 0.85 then
						local up = max(4, y - (o.y - (o.h + q.h) * 0.9))
						q.dy -= up
						y -= up
						free = false
						break
					end
				end
				if free or q.dy < -70 then break end
			end
		end
		q.x, q.y = x, y
		l.Position = UDim2.fromOffset(x, y)
		-- рывок: выскакивает крупным и за десятую долю секунды садится в свой размер
		local k = if q.t < 0.05 then 0.5 + 0.5 * q.t / 0.05 * q.pop elseif q.t < 0.17 then q.pop + (1 - q.pop) * ((q.t - 0.05) / 0.12) else 1
		q.k.Scale = if t > 0.7 and not q.big then k * (1 - (t - 0.7) * 0.5) else k
		local a = if t > 0.6 then (t - 0.6) / 0.4 else 0
		l.TextTransparency, q.line.Transparency = a, 0.15 + 0.85 * a
		l.Visible = true
	end
end
return Floaters
