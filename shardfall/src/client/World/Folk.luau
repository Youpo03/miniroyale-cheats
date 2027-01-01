--!nonstrict
--[[ Жители: тела из Monsters.npc с живой позой, поворот к герою, имя, занятие и знак задания над головой, разговор.
Folk.step(dt) · Folk.slow() · Folk.clear() · Folk.get(id) → {model, pos} · Folk.wave(id) — житель машет ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Data, Models = Ctl.Data, Ctl.Shared.Models
local Monsters, Rig, Anim, Kit = require(Models.Monsters), require(Models.Rig), require(Models.Anim), require(Models.Kit)
local Quests = require(Ctl.Shared.Game.Quests)
local Layout = require(Ctl.Shared.Game.Layout)
local Ui, Comp = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp)
local Here = require(script.Parent.Here)
local Height = require(script.Parent.Height)
local CF, A, V = CFrame.new, CFrame.Angles, Vector3.new
local sin = math.sin

local Folk = {}
local SHOW, NEAR, TALK = 250, 90, 9.5
local live, folder, all = {}, nil, nil
local MARK = { turn = { "quest_ready", "ffd45e" }, take = { "quest_new", "ffd45e" }, side = { "quest_side", "8fd0ff" }, sideTurn = { "quest_ready", "8fd0ff" } }

local function list()
	if all then return all end
	all = {}
	for _, n in Data.list.npcs do
		local x, z = Quests.npcPos(n.id)
		if x then table.insert(all, { id = n.id, def = n, x = x, z = z, yaw = math.rad(n.yaw or 0) + (Layout.rot(n.at) or 0) }) end
	end
	return all
end
--- Открыть разговор; пока окна нет — житель хотя бы здоровается.
local function talk(id: string)
	local W = Ctl.Win
	if W and W.defs.dialog then
		W.open("dialog", { npc = id })
		return
	end
	local n = Data.npcs[id]
	if Ctl.Toast and n.hi then Ctl.Toast.show(`{Ctl.Loc.t(n.name)}: {Ctl.Loc.t(if n.hi[1] then n.hi[1] else n.hi)}`, { color = "goldHi", icon = "npc", time = 5 }) end
end
Folk.talk = talk
local function plate(e)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Plate"
	gui.Size = UDim2.fromOffset(220, 96)
	gui.StudsOffsetWorldSpace = V(0, 0, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.AlwaysOnTop = false
	gui.Adornee = e.anchor
	gui.Parent = e.anchor
	local L = Ctl.Loc
	e.mark = Comp.icon(gui, "quest_new", { size = 34, p = Ui.U(0.5, 0, 0, 0), a = "t" })
	e.mark.Visible = false
	e.name = Ui.text(gui, L.t(e.def.name), { s = Ui.U(1, 0, 0, 20), p = Ui.U(0, 0, 0, 40), size = 17, font = "title", color = "goldHi", x = "c", edge = "0a0806", edgeW = 1.5 })
	e.title = Ui.text(gui, L.t(e.def.title), { s = Ui.U(1, 0, 0, 16), p = Ui.U(0, 0, 0, 60), size = 13, font = "reg", color = "dim", x = "c", edge = "0a0806", edgeW = 1.2 })
	e.gui = gui
end
local function show(e)
	local look = e.def.look or {}
	local t = Monsters.npc(e.id, look)
	local r = t:spawn(Monsters.npcScale(look))
	local y = Height.at(e.x, e.z)
	e.r, e.y, e.face, e.ph = r, y, e.yaw, (e.x * 0.7 + e.z * 1.3) % 6.28
	e.a = { t = 0, move = 0, phase = 0 }
	e.check, e.act, e.next = 0, nil, Here.t + 4 + e.ph
	r.model.Name = e.id
	for _, p in r.parts do p.CanQuery, p.CanCollide = false, false end
	local h = (r.info.height or 5.6) * r.scale
	e.h = h
	-- плотность тела и опора таблички с именем
	e.body = Kit.part(r.model, V(h, 2.6, 2.6), CF(e.x, y + h / 2, e.z) * A(0, 0, math.pi / 2), "ffffff", Enum.Material.SmoothPlastic, { shape = "Cylinder", tr = 1, solid = true, shadow = false, name = "Body" })
	e.body.CanQuery = false
	e.anchor = Kit.part(r.model, V(0.2, 0.2, 0.2), CF(e.x, y + h + 1.9, e.z), "ffffff", Enum.Material.SmoothPlastic, { tr = 1, shadow = false, name = "Head" })
	Rig.apply(r, CF(e.x, y, e.z) * A(0, e.face, 0), Anim.pose(r, e.a), false)
	plate(e)
	r.model.Parent = folder
	live[e.id] = e
	e.kind = nil
	if Ctl.Interact then
		e.off = Ctl.Interact.add({
			id = "npc:" .. e.id, r = TALK, icon = "npc", h = h + 0.2,
			pos = V(e.x, y, e.z),
			text = function() return `{Here.L("Talk", "Поговорить")}: {Ctl.Loc.t(e.def.name)}` end,
			run = function()
				Folk.wave(e.id)
				talk(e.id)
			end,
		})
	end
end
local function hide(e)
	if e.off then e.off() end
	e.r.model:Destroy()
	e.r, e.off, e.gui, e.mark, e.body, e.anchor, e.name, e.title = nil, nil, nil, nil, nil, nil, nil, nil
	live[e.id] = nil
end
function Folk.get(id: string)
	local e = live[id]
	if e then return { model = e.r.model, pos = V(e.x, e.y, e.z), yaw = e.face } end
	local x, z = Quests.npcPos(id)
	if not x then return nil end
	return { model = nil, pos = V(x, Height.at(x, z), z) }
end
function Folk.wave(id: string)
	local e = live[id]
	if e then e.act = { id = "castup", t = 0, d = 1.5 } end
end
function Folk.slow()
	folder = folder or Ctl.folder("Folk")
	local char = Ctl.State and Ctl.State.char
	for _, e in list() do
		local d = Here.dist(e.x, e.z)
		if e.r then
			if d > SHOW + 30 then hide(e) end
		elseif d < SHOW then
			show(e)
			return -- по одному за раз: тело собирается 1–2 мс
		end
	end
	for id, e in live do
		-- рельеф мог догрузиться позже
		e.check += 1
		if e.check % 10 == 1 then
			local y = Height.at(e.x, e.z)
			if math.abs(y - e.y) > 0.15 then
				e.y = y
				e.body.CFrame = CF(e.x, y + e.h / 2, e.z) * A(0, 0, math.pi / 2)
				e.anchor.CFrame = CF(e.x, y + e.h + 1.9, e.z)
			end
		end
		if e.lang ~= Ctl.Loc.lang then
			e.lang = Ctl.Loc.lang
			e.name.Text, e.title.Text = Ctl.Loc.t(e.def.name), Ctl.Loc.t(e.def.title)
		end
		-- табличка разговора уже называет имя — второе под ней не нужно
		local near = Ctl.Interact and Ctl.Interact.cur
		local on = char ~= nil and not (near and near.id == "npc:" .. id) -- на заставке имена не нужны
		if e.name.Visible ~= on then e.name.Visible, e.title.Visible = on, on end
		if char and e.check % 5 == 0 or e.kind == nil then
			local m, story = nil, nil
			if char then m, story = Quests.marker(char, id) end
			local kind = if m == "turn" then (if story then "turn" else "sideTurn") elseif m == "take" then (if story then "take" else "side") else ""
			if kind ~= e.kind then
				e.kind = kind
				local q = MARK[kind]
				e.mark:Destroy()
				e.mark = Comp.icon(e.gui, if q then q[1] else "quest_new", { size = 34, p = Ui.U(0.5, 0, 0, 0), a = "t", color = q and q[2] or nil })
				e.mark.Visible = q ~= nil
				e.gui.MaxDistance = if q then 260 else 110
				e.gui.AlwaysOnTop = q ~= nil
			end
		end
	end
end
local turn = 0
function Folk.step(dt: number)
	turn += 1
	local t, hero = Here.t, Here.pos
	for _, e in live do
		local d = Here.dist(e.x, e.z)
		-- вдали поза меняется реже
		if d > NEAR and (turn + e.ph * 10 // 1) % (if d > 160 then 8 else 3) ~= 0 then continue end
		if not Here.seen(e.x, e.y + 3, e.z, 5) then continue end
		-- поворачивается к подошедшему, потом — на своё место
		local want = e.yaw
		if hero and d < 16 then want = math.atan2(-(hero.X - e.x), -(hero.Z - e.z)) end
		local diff = (want - e.face + math.pi) % (math.pi * 2) - math.pi
		e.face += diff * math.min(1, dt * 5)
		local a = e.a
		a.t = t + e.ph
		a.move = math.clamp(math.abs(diff) - 0.3, 0, 0.35)
		a.phase = t * 1.4
		-- изредка — занятие: потянуться, взмахнуть
		if not e.act and t > e.next then
			e.next = t + 9 + e.ph * 2 + sin(t) * 3
			if d < 70 then e.act = { id = if e.def.look and e.def.look.style == "smith" then "slam" else "cast", t = 0, d = 2.2 } end
		end
		local act = e.act
		if act then
			act.t += dt
			a.act, a.q = act.id, act.t / act.d * 3
			if act.t >= act.d then
				e.act = nil
				a.act, a.q = nil, nil
			end
		end
		Rig.apply(e.r, CF(e.x, e.y, e.z) * A(0, e.face, 0), Anim.pose(e.r, a), true)
	end
end
function Folk.clear() for _, e in table.clone(live) do hide(e) end end
return Folk
