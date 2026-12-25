--!nonstrict
-- Самое первое, что запускается у игрока: свой экран загрузки вместо стандартного. Дальше его ведёт Controllers/Flow.
local First = game:GetService("ReplicatedFirst")
local Workspace = game:GetService("Workspace")
local Screen = require(script.Parent:WaitForChild("Screen"))

Screen.load()
First:RemoveDefaultLoadingScreen()
Screen.goal(0.08, { en = "The world is waking up", ru = "Мир просыпается" })
if not game:IsLoaded() then game.Loaded:Wait() end
Screen.goal(0.36, { en = "Laying out weapons and lanterns", ru = "Раскладываем оружие и фонари" })
if not Workspace:GetAttribute("ClientReady") then
	-- клиент не поднялся вовремя: говорим об этом, а не показываем вечную полосу
	local late = task.delay(45, function() Screen.note({ en = "This is taking longer than usual. If nothing changes in a minute, rejoin the game: nothing is lost.", ru = "Дольше обычного. Если за минуту ничего не изменится, зайди в игру заново: ничего не потеряется." }) end)
	Workspace:GetAttributeChangedSignal("ClientReady"):Wait()
	task.cancel(late)
end
