--!nonstrict
--[[ Экран загрузки подземелья: знак, имя, сложность, совет и полоса хода.
Load.show{ name, sub, color, icon } · Load.set(0..1) — только вперёд · Load.hide() — плавно открыть вид · Load.on ]]
local Ctl = require(script.Parent.Parent.Ctl)
local Ui, Comp = require(script.Parent.Parent.UI.Ui), require(script.Parent.Parent.UI.Comp)
local Here = require(script.Parent.Here)
local Kit = require(Ctl.Shared.Models.Kit)
local U, L = Ui.U, Here.L

local Load = { on = false }
local gui, root, bar, k, goal, spin = nil, nil, nil, 0, 0, nil
local TIPS = {
	{ "Traps follow a rhythm. Watch one full beat, then run.", "Ловушки бьют в ритме. Посмотри один полный круг — и беги." },
	{ "A cracked wall that sounds hollow is worth a few blows.", "По треснувшей стене стоит ударить несколько раз." },
	{ "A cursed chest gives more than a normal one. If you survive.", "Проклятый сундук щедрее обычного. Если переживёшь." },
	{ "Clear every room and the owner of the place may come to you himself.", "Не задерживайся: хозяин подземелья может выйти на охоту сам." },
	{ "The dodge makes you untouchable for a moment. Even inside a blade.", "Уклонение на миг делает неуязвимым. Даже внутри лезвия." },
	{ "Runes in the puzzle room light up in order. Step on them the same way.", "Руны в комнате загадки зажигаются по порядку. Встань на них так же." },
	{ "Light all braziers before the first one goes out.", "Зажги все жаровни, пока первая не погасла." },
	{ "A shrine offers three gifts. The whole party gets the one you choose.", "Святилище предлагает три дара. Выбранный получит весь отряд." },
	{ "A vault key opens a locked treasury. Do not waste it on hesitation.", "Ключ сокровищницы открывает запертую дверь с рунами." },
	{ "The camp before the boss restores everything, but only once.", "Привал перед боссом восстановит всё, но только один раз." },
	{ "Red marks on the floor are promises. Bosses keep them.", "Красные отметки на полу — обещания. Боссы их держат." },
}
local n = 0
function Load.show(o)
	if gui then gui:Destroy() end
	Load.on = true
	k, goal = 0, 0.04
	root, gui = Ui.screen("DungeonLoad", 96, { full = true })
	local c = Kit.hex(o.color or "8080a0")
	local back = Ui.frame(root, { name = "Back", s = U(1, 0, 1, 0), bg = "05060a", active = true })
	-- отсвет подземелья снизу
	Ui.frame(back, { s = U(1, 0, 0.7, 0), p = U(0, 0, 0.3, 0), bg = c, fade = { 1, 0.72, 90 } })
	local mid = Ui.frame(back, { s = U(1, -40, 0, 0), auto = "y", a = "c", list = "y", gap = 10, ax = "c" })
	local ring = Ui.frame(mid, { s = U(0, 118, 0, 118), corner = 59, bg = "0a0c14", tr = 0.2, stroke = { c, 2, 0.2 }, o = 1 })
	spin = Ui.frame(ring, { s = U(0, 88, 0, 88), a = "c", rot = 45, stroke = { c, 1.5, 0.55 } })
	Comp.icon(ring, if Ctl.Icons and Ctl.Icons.has(o.icon) then o.icon else "dungeon-gate", { size = 66, a = "c", color = c:Lerp(Color3.new(1, 1, 1), 0.35), z = 3 })
	Ui.text(mid, o.name, { size = 40, font = "title", color = "goldHi", o = 2, edge = "000000", edgeW = 1.5 })
	Ui.text(mid, o.sub or "", { size = 16, font = "reg", color = "dim", o = 3 })
	local well = Ui.frame(mid, { s = U(0, 380, 0, 8), o = 4, bg = "10131c", corner = 4, stroke = { "goldDim", 1, 0.4 } })
	bar = Ui.frame(well, { s = U(0, 0, 1, 0), corner = 4, bg = c:Lerp(Color3.new(1, 1, 1), 0.2) })
	n = n % #TIPS + 1
	Ui.text(mid, L(TIPS[n][1], TIPS[n][2]), { s = U(0.86, 0, 0, 0), auto = "y", max = Ui.V2(620, 200), wrap = true, x = "c", size = 16, font = "lore", color = "c8bea8", o = 5, pad = { 0, 10, 0, 0 } })
end
function Load.set(v: number) goal = math.max(goal, math.min(1, v)) end
function Load.step(dt: number)
	if not Load.on or not bar then return end
	k += (goal - k) * math.min(1, dt * 9)
	bar.Size = U(k, 0, 1, 0)
	spin.Rotation = (spin.Rotation + dt * 24) % 360
end
function Load.hide()
	if not Load.on then return end
	Load.on = false
	local g = gui
	gui, bar = nil, nil
	if not g then return end
	for _, d in g:GetDescendants() do
		if d:IsA("TextLabel") then Ui.tween(d, 0.35, { TextTransparency = 1 }) elseif d:IsA("ImageLabel") then Ui.tween(d, 0.35, { ImageTransparency = 1 }) elseif d:IsA("UIStroke") then Ui.tween(d, 0.35, { Transparency = 1 }) elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then Ui.tween(d, if d.Name == "Back" then 0.6 else 0.35, { BackgroundTransparency = 1 }) end
	end
	task.delay(0.65, function() g:Destroy() end)
end
return Load
