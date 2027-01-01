--!nonstrict
--[[ Другие игроки: меню по щелчку и приглашения.
Social.menu(uid, рамка, {name, hero, class, lvl, more = {{текст, значок, fn, вид?}, …}}) — что можно сделать с игроком
Social.card(игрок) — то же посреди экрана; открывается и клавишей действия рядом с игроком вне боя
Social.trade(uid) · Social.party(uid) · Social.guild(uid) — позвать, с ответом о результате ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Data, Loc = Ctl.Data, Ctl.Loc
local U = Ui.U
local function L(en, ru) return if Loc.lang == "ru" then ru else en end

local Social = {}
local function sent(name: string, uid: number, icon: string)
	task.spawn(function()
		local ok, how = Ctl.ask(name, uid)
		if ok and how ~= "start" then Ctl.Toast.show(L("Invitation sent", "Приглашение отправлено"), { icon = icon, color = "goldHi" }) end
	end)
end
function Social.trade(uid: number) sent("Trade.ask", uid, "trade") end
function Social.party(uid: number) sent("Party.invite", uid, "party") end
function Social.guild(uid: number) sent("Guild.invite", uid, "guild") end
--- Что можно сделать с игроком: {{текст, значок, fn}, …}
local function options(uid: number)
	local acts = {}
	if Ctl.Win.defs.inspect then table.insert(acts, { L("Look over", "Осмотреть"), "eye", function() Ctl.Win.open("inspect", { uid = uid }) end }) end
	if Players:GetPlayerByUserId(uid) then
		local mate = false
		for _, m in Ctl.State.party and Ctl.State.party.members or {} do if m[1] == uid then mate = true end end
		table.insert(acts, { L("Trade", "Обмен"), "trade", function() Social.trade(uid) end })
		if not mate then table.insert(acts, { L("Invite to party", "Позвать в отряд"), "party", function() Social.party(uid) end }) end
		if Ctl.State.guild then table.insert(acts, { L("Invite to guild", "Позвать в гильдию"), "guild", function() Social.guild(uid) end }) end
	end
	return acts
end
local function about(name: string, class: string?, lvl: number?): string
	local cl = class and Data.classes[class]
	return "@" .. name .. (if cl then "  ·  " .. Loc.t(cl.name) else "") .. (if lvl then "  ·  " .. Loc.f("lvl_n", lvl) else "")
end
--- Меню у рамки: список отряда, список игроков.
function Social.menu(uid: number, frame, o)
	o = o or {}
	local p = Players:GetPlayerByUserId(uid)
	local acts = options(uid)
	for _, a in o.more or {} do table.insert(acts, a) end
	local nick = o.name or p and p.DisplayName or "?"
	Ctl.Slot.popup(frame, function(b)
		Ui.text(b, if o.hero and o.hero ~= "" then o.hero else nick, { size = 16, font = "head", color = "goldHi", o = 1 })
		Ui.text(b, about(nick, o.class or p and p:GetAttribute("Class"), o.lvl or p and p:GetAttribute("Level")), { size = 13, color = "dim", o = 2 })
	end, acts)
end
--- То же посреди экрана: подошли к игроку в мире.
function Social.card(player)
	Ctl.Comp.modal(player.DisplayName, { w = 360, outside = true }, function(body, close)
		Ui.text(body, about(player.DisplayName, player:GetAttribute("Class"), player:GetAttribute("Level")), { size = 14, color = "dim", x = "c", s = U(1, 0, 0, 20), o = 0 })
		for i, a in options(player.UserId) do
			Ctl.Comp.button(body, a[1], { s = U(1, 0, 0, 42), icon = a[2], o = i }, function()
				close()
				a[3]()
			end)
		end
	end)
end

-- подойти к игроку вне боя: табличка с его именем
local REACH = 7
local near = nil
local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
function Social.slow()
	near = nil
	local me = root(Ctl.player)
	if not me or (Ctl.player:GetAttribute("Dungeon") or 0) ~= 0 then return end
	local best = REACH + 1
	for _, p in Players:GetPlayers() do
		local r = p ~= Ctl.player and p:GetAttribute("Class") and not p:GetAttribute("Dead") and root(p)
		local d = r and (r.Position - me.Position).Magnitude
		if d and d < best then near, best = p, d end
	end
	if near and Ctl.Entities and Ctl.Entities.near(me.Position.X, me.Position.Z, 30) then near = nil end
end
function Social.start()
	Ctl.Interact.add({
		id = "player", r = REACH, h = 4.6, icon = "trade", pri = -6, -- жители, сундуки и врата важнее
		pos = function()
			local r = near and near.Parent and root(near)
			return r and r.Position or nil
		end,
		text = function() return near and near.DisplayName or "" end,
		note = function() return L("trade, party", "обмен, отряд") end,
		run = function() if near then Social.card(near) end end,
	})
end
return Social
