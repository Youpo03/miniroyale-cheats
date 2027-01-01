--!nonstrict
-- Точка входа клиента: загружает контроллеры и окна, затем крутит один общий цикл кадра.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ctl = require(script.Parent.Ctl)
local root = script.Parent

-- порядок важен только для init; step() вызывается в этом же порядке каждый кадр
local ORDER = {
	{ "Controllers", { "State", "Input", "Audio", "Cam", "Avatars", "Hero", "Skill", "Entities", "Plates", "Drops", "Vfx", "Floaters", "Interact", "World", "Dungeon", "Flow" } },
	{ "UI", { "Theme", "Ui", "Icons", "Comp", "Tip", "Slot", "Doll", "Stats", "Pack", "Toast", "Win", "Hud", "Touch", "Map", "Guide", "Feed", "Social" } },
}
local mods = {}
for _, g in ORDER do
	local folder = root:WaitForChild(g[1])
	for _, name in g[2] do
		local m = folder:FindFirstChild(name)
		if m then
			Ctl.guard("загрузка " .. name, function()
				Ctl[name] = require(m)
				table.insert(mods, { name, Ctl[name] })
			end)
		end
	end
end
-- окна сами регистрируются в Win при загрузке
for _, m in root.UI.Windows:GetChildren() do
	if m:IsA("ModuleScript") then Ctl.guard("окно " .. m.Name, function() Ctl.Win.def(require(m)) end) end
end
for _, q in mods do if type(q[2]) == "table" and q[2].init then Ctl.guard(q[1] .. ".init", q[2].init) end end
for _, q in mods do if type(q[2]) == "table" and q[2].start then task.spawn(Ctl.guard, q[1] .. ".start", q[2].start) end end

local steps, slows = {}, {}
for _, q in mods do
	if type(q[2]) == "table" then
		if q[2].step then table.insert(steps, q) end
		if q[2].slow then table.insert(slows, q) end
	end
end
local acc, turn = 0, 0
RunService:BindToRenderStep("Shardfall", Enum.RenderPriority.Camera.Value - 5, function(dt)
	dt = math.min(dt, 0.1)
	Ctl.dt = dt
	for _, q in steps do Ctl.guard(q[1] .. ".step", q[2].step, dt) end
	-- slow(dt): 10 раз в секунду, по очереди, чтобы не было рывков
	acc += dt
	local n = #slows
	while n > 0 and acc >= 0.1 / n do
		acc -= 0.1 / n
		turn = turn % n + 1
		local q = slows[turn]
		Ctl.guard(q[1] .. ".slow", q[2].slow, 0.1)
	end
end)
RunService:BindToRenderStep("ShardfallCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if Ctl.Cam and Ctl.Cam.late then Ctl.guard("Cam.late", Ctl.Cam.late, math.min(dt, 0.1)) end
end)
Workspace:SetAttribute("ClientReady", true)
