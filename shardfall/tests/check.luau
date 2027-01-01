-- Самопроверка для Studio (Server/Check): на исправном месте тихо, пропавший звук и непостроенная земля названы
local T = require("./lib")
local M, ok = T.M, T.ok
M.withWorld = true
T.start()
local SSS = M.game:GetService("ServerScriptService")
local function check(): string
	local out
	T.srv(function() out = T.req(SSS.Server.Check)() end)
	T.wait(function() return out ~= nil end, 200)
	return out or "нет ответа"
end
local a = check()
print(a)
ok(string.find(a, "внимание", 1, true) ~= nil, "итог есть", a)
ok(not string.find(a, "модуль ", 1, true), "модули загружаются", a)
ok(not string.find(a, "rbxassetid", 1, true), "все файлы на месте", a)
M.lostAssets["rbxassetid://10066931761"] = true -- звук наведения
M.noEditable = true
local b = check()
ok(string.find(b, "звук hover", 1, true) ~= nil, "пропавший звук назван", b)
ok(string.find(b, "Allow Mesh / Image APIs", 1, true) ~= nil, "подсказка про картинки", b)
T.finish("самопроверка")
