--!nonstrict
--[[ Другие игроки: меню по щелчку и приглашения.
Social.menu(uid, рамка, {name, hero, class, lvl, more = {{текст, значок, fn, вид?}, …}}) — что можно сделать с игроком
Social.trade(uid) · Social.party(uid) · Social.guild(uid) — позвать, с ответом о результате ]]
local Players = game:GetService("Players")
local Ctl = require(script.Parent.Parent.Ctl)
local Ui = require(script.Parent.Ui)
local Data, Loc = Ctl.Data, Ctl.Loc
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
function Social.menu(uid: number, frame, o)
	o = o or {}
	local p = Players:GetPlayerByUserId(uid)
	local acts = {}
	if Ctl.Win.defs.inspect then table.insert(acts, { L("Look over", "Осмотреть"), "eye", function() Ctl.Win.open("inspect", { uid = uid }) end }) end
	if p then
		local pt = Ctl.State.party
		local mate = false
		for _, m in pt and pt.members or {} do if m[1] == uid then mate = true end end
		table.insert(acts, { L("Trade", "Обмен"), "trade", function() Social.trade(uid) end })
		if not mate then table.insert(acts, { L("Invite to party", "Позвать в отряд"), "party", function() Social.party(uid) end }) end
		if Ctl.State.guild then table.insert(acts, { L("Invite to guild", "Позвать в гильдию"), "guild", function() Social.guild(uid) end }) end
	end
	for _, a in o.more or {} do table.insert(acts, a) end
	Ctl.Slot.popup(frame, function(b)
		local cl = o.class and Data.classes[o.class]
		Ui.text(b, if o.hero and o.hero ~= "" then o.hero else o.name or p and p.DisplayName or "?", { size = 16, font = "head", color = "goldHi", o = 1 })
		Ui.text(b, "@" .. (o.name or p and p.DisplayName or "?") .. (if cl then "  ·  " .. Loc.t(cl.name) else "") .. (if o.lvl then "  ·  " .. Loc.f("lvl_n", o.lvl) else ""), { size = 13, color = "dim", o = 2 })
	end, acts)
end
return Social
