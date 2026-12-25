--!nonstrict
--[[ Полоски здоровья и имена над существами и героями. Таблички берутся из запаса, видно не больше LIMIT ближайших.
Обычный враг — полоска, если ранен, и имя под прицелом; элита — имя цветом и черты; босс — без таблички (его полоса в Hud).
Игроки — титул, имя, уровень, гильдия; здоровье — у своих по отряду. Настройка names = false оставляет только полоски и отряд. ]]
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui, Comp, Theme = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp), require(script.Parent.Parent.UI.Theme)
local Data, Loc = Ctl.Data, Ctl.Loc
local U, max, min, exp, clamp, abs = UDim2.new, math.max, math.min, math.exp, math.clamp, math.abs

local Plates = {}
local LIMIT, SPARE, FAR_FOE, FAR_ELITE, FAR_HERO = 40, 8, 75, 110, 130 -- видно сразу · хранить свободных · дальность
local STATES = { { 1, "ail_ignite", "ff8a3a" }, { 2, "ail_chill", "8ad8ff" }, { 4, "ail_shock", "ffe25a" }, { 8, "ail_poison", "8ae04a" }, { 16, "ail_bleed", "ff5a5a" }, { 32, "ail_stun", "fff0a0" }, { 64, "barrier", "b8d0ff" }, { 128, "enrage", "ff6a3a" } }
local MASK = 255
local base: Part? -- невидимая деталь в начале координат: точки таблички — её Attachment, поэтому их место сразу мировое
local pool, shown = {}, {} -- запас; ключ (существо или игрок) → табличка
local picks, dist = {}, {}
local hx, hz = 0, 0

local function text(parent, o) return Ui.text(parent, "", { s = U(0, 0, 0, o.h), auto = "x", size = o.size, font = o.font, color = o.color, x = "c", edge = "07080c", edgeW = o.w or 1.6, edgeTr = 0.1, rich = o.rich, exact = true, o = o.o }) end
local function make()
	local at = Instance.new("Attachment")
	at.Name = "Plate"
	at.Parent = base
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.Adornee, gui.Size = "Plate", at, U(0, 260, 0, 96)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.LightInfluence, gui.AlwaysOnTop, gui.ClipsDescendants, gui.MaxDistance = 0, false, false, 160
	local box = Ui.frame(gui, { s = U(1, 0, 1, 0), p = U(0.5, 0, 1, 0), a = "b", list = "y", gap = 1, ax = "c", ay = "b" })
	local scale = Instance.new("UIScale")
	scale.Parent = box
	local p: any = { gui = gui, at = at, box = box, scale = scale, icons = {}, g = 1, v = -1, sig = "" }
	p.top = text(box, { h = 13, size = 11, font = "bold", rich = true, color = "dim", o = 1 })
	p.name = text(box, { h = 17, size = 14, font = "bold", rich = true, color = "text", w = 1.8, o = 2 })
	p.bar = Ui.frame(box, { s = U(0, 72, 0, 7), bg = "07080c", tr = 0.15, corner = 3, stroke = { "000000", 1, 0.25 }, pad = 1, o = 3 })
	p.ghost = Ui.frame(p.bar, { s = U(1, 0, 1, 0), bg = "ffffff", tr = 0.35, corner = 2 })
	p.fill = Ui.frame(p.bar, { s = U(1, 0, 1, 0), bg = "hp", corner = 2, z = 2 })
	p.shine = Ui.frame(p.fill, { s = U(1, 0, 0.4, 0), bg = "ffffff", tr = 0.72, corner = 2, z = 3 })
	p.row = Ui.frame(box, { s = U(1, 0, 0, 15), list = "x", gap = 2, ax = "c", ay = "c", o = 0 })
	gui.Parent = base
	return p
end
local function take(key)
	local p = table.remove(pool) or make()
	p.key, p.v, p.g, p.sig, p.state, p.seen = key, -1, nil, "", nil, true
	p.gui.Enabled = true
	shown[key] = p
	return p
end
local function free(key)
	local p = shown[key]
	shown[key] = nil
	p.key, p.e, p.player, p.av = nil, nil, nil, nil
	p.gui.Enabled = false
	table.insert(pool, p)
end
local function states(p, state: number)
	state = bit32.band(state or 0, MASK)
	if p.state == state then return end
	p.state = state
	for i, s in STATES do
		local on = bit32.btest(state, s[1])
		local ic = p.icons[i]
		if on and not ic then
			ic = Comp.icon(p.row, s[2], { size = 14, color = s[3], o = i })
			p.icons[i] = ic
		end
		if ic then ic.Visible = on end
	end
	p.row.Visible = state ~= 0
end
local function shape(p, w: number, h: number, color) -- вид полоски
	p.bar.Size = U(0, w, 0, h)
	p.fill.BackgroundColor3 = Theme.color(color)
end
local function hex(c: Color3): string return "#" .. c:ToHex() end

---------------------------------------------------------------- что написано
local function mob(p, e, aimed: boolean)
	local sig = `{e.id}{aimed}{Loc.lang}{e.hp < 0.999}`
	if p.sig == sig then return end
	p.sig = sig
	local d = e.def
	local ally = e.team == 1
	local tr = e.elite and e.traits or nil
	local first = tr and tr[1] and Data.elites[tr[1]]
	shape(p, if e.elite then 104 else 66, if e.elite then 9 else 7, if ally then "good" elseif first then Theme.shade(Theme.color("hp"), 0.08) else "hp")
	p.bar.Visible = not ally or e.hp < 0.999
	p.name.Visible = e.elite or aimed
	if p.name.Visible then
		local c = if first then Theme.shade(Theme.color(first.color), 0.25) elseif ally then Theme.good else Theme.text
		p.name.TextColor3 = c
		p.name.Text = `{Theme.esc(Loc.t(d.name))} <font size="11" color="{hex(Theme.dim)}">{e.lvl}</font>`
	end
	local line = ""
	if tr then
		for i, id in tr do
			local t = Data.elites[id]
			if t then line ..= (if i > 1 then " · " else "") .. `<font color="{hex(Theme.shade(Theme.color(t.color), 0.2))}">{Loc.t(t)}</font>` end
		end
	end
	p.top.Visible = line ~= ""
	p.top.Text = line
end
local function hero(p, pl, mate: boolean)
	local a = pl:GetAttributes()
	local sig = `{a.CharName}|{a.Level}|{a.Title}|{a.GuildTag}|{a.GuildColor}|{a.GuildGold}|{a.Dead}|{mate}|{Loc.lang}|{a.Class}`
	if p.sig == sig then return end
	p.sig = sig
	local title = a.Title and Data.achievements[a.Title]
	title = title and title.title
	local top = if title then `<font color="{hex(Theme.goldHi)}">{Theme.esc(Loc.t(title))}</font>` else ""
	if a.GuildTag then
		local c = Theme.color(if a.GuildGold then "ffd45e" else a.GuildColor or "guild")
		top ..= (if top ~= "" then "  " else "") .. `<font color="{hex(Theme.shade(c, 0.15))}">[{Theme.esc(a.GuildTag)}]</font>`
	end
	p.top.Visible, p.top.Text = top ~= "", top
	p.name.Visible = true
	p.name.TextColor3 = if a.Dead then Theme.faint elseif mate then Theme.party else Theme.text
	p.name.Text = `{Theme.esc(a.CharName or pl.DisplayName)} <font size="11" color="{hex(Theme.dim)}">{a.Level or 1}</font>`
	shape(p, 88, 8, "good")
	p.bar.Visible = mate
end

---------------------------------------------------------------- кого показывать
local function isMate(pl): boolean
	local mine = Ctl.player:GetAttribute("Party")
	return mine ~= nil and mine == pl:GetAttribute("Party")
end
local function near(a, b) return dist[a] < dist[b] end
function Plates.slow()
	if not base then return end
	local E, A = Ctl.Entities, Ctl.Avatars
	local me = Ctl.player.Character
	local root = me and me:FindFirstChild("HumanoidRootPart")
	local cam = Workspace.CurrentCamera
	local c = if root then root.Position elseif cam then cam.CFrame.Position else Vector3.zero
	hx, hz = c.X, c.Z
	table.clear(picks)
	table.clear(dist)
	local aimed = E and E.aimed
	if E then
		for _, e in E.list do
			if e.model and not e.boss and not e.hidden and e.hp > 0 and e.team ~= 3 then
				local dx, dz = e.x - hx, e.z - hz
				local d2 = dx * dx + dz * dz
				local far = if e.elite then FAR_ELITE else FAR_FOE
				if d2 < far * far and (e.elite or e.hp < 0.999 or e.id == aimed or (bit32.band(e.state or 0, MASK) ~= 0 and d2 < 2500)) then
					table.insert(picks, e)
					dist[e] = if e.id == aimed then 0 elseif e.elite then d2 * 0.4 else d2
				end
			end
		end
	end
	if A then
		local names = not Ctl.State or Ctl.State.setting("names", true)
		for pl, av in A.list do
			if pl ~= Ctl.player and av.sk and av.root.Parent and pl:GetAttribute("CharName") then
				local d2 = (av.root.Position - c).Magnitude ^ 2
				local mate = isMate(pl)
				if d2 < FAR_HERO * FAR_HERO and (names or mate) then
					table.insert(picks, pl)
					dist[pl] = if mate then d2 * 0.1 else d2
				end
			end
		end
	end
	if #picks > LIMIT then table.sort(picks, near) end
	-- сначала освободить ненужные, потом брать: всего табличек никогда не больше LIMIT
	local many = min(#picks, LIMIT)
	for _, p in shown do p.seen = false end
	for i = 1, many do
		local p = shown[picks[i]]
		if p then p.seen = true end
	end
	for key, p in shown do if not p.seen then free(key) end end
	local small = max(0.78, min(1, Ui.scale))
	for i = 1, many do
		local key = picks[i]
		local p = shown[key] or take(key)
		local d = math.sqrt(dist[key])
		if typeof(key) == "Instance" then
			p.player, p.av = key, A.list[key]
			hero(p, key, isMate(key))
			states(p, 0)
		else
			p.e = key
			mob(p, key, key.id == aimed)
			states(p, key.state)
		end
		local s = clamp(1.16 - d / 150, 0.62, 1.1) * small
		if abs(p.scale.Scale - s) > 0.02 then p.scale.Scale = s end
	end
	-- бой кончился: лишний запас уничтожаем по одной, без рывка
	if #pool > SPARE then
		local p = table.remove(pool)
		p.gui:Destroy()
		p.at:Destroy()
	end
end
function Plates.step(dt: number)
	local E, A = Ctl.Entities, Ctl.Avatars
	for key, p in shown do
		local v
		if p.e then
			local e = p.e
			if E.list[e.id] ~= e or e.hidden or e.hp <= 0 then
				free(key)
				continue
			end
			p.at.Position = E.head(e) + Vector3.new(0, 0.35, 0)
			v = e.hp
		else
			local av = p.av
			if not av or not av.sk or A.list[key] ~= av then
				free(key)
				continue
			end
			p.at.Position = av.root.Position + Vector3.new(0, if av.dead then 1.6 else 3.75 * av.sk.k, 0)
			v = clamp((key:GetAttribute("HP") or 100) / 100, 0, 1)
		end
		if p.bar.Visible then
			if p.g == nil then p.g = v end
			if abs(v - p.v) > 0.002 then
				p.v = v
				p.fill.Size = U(v, 0, 1, 0)
			end
			if p.g < v then p.g = v end
			local g = p.g + (v - p.g) * (1 - exp(-5 * dt))
			if abs(g - p.g) > 0.0005 or p.shot ~= g then
				p.g, p.shot = g, g
				p.ghost.Size = U(g, 0, 1, 0)
			end
		end
	end
end
function Plates.init()
	base = Instance.new("Part")
	base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency, base.Size = "Points", true, false, false, false, 1, Vector3.one * 0.05
	base.CFrame = CFrame.identity
	base.Parent = Ctl.folder("Plates")
	if Ctl.State then Ctl.State.playing:Connect(function(ch) if not ch then for key in shown do free(key) end end end) end
end
return Plates
