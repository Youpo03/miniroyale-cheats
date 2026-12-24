--!nonstrict
--[[ Общая таблица клиента: все контроллеры и модули интерфейса лежат здесь после запуска (Ctl.State, Ctl.Input, Ctl.Win …).
Обращайтесь к соседям только через Ctl внутри функций — тогда порядок загрузки не важен. Подробно: docs/CLIENT.md ]]
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local Ctl = {} :: { [string]: any }
Ctl.Shared = Shared
Ctl.player = Players.LocalPlayer
Ctl.uid = Players.LocalPlayer.UserId
Ctl.Net = require(Shared.Core.Net)
Ctl.Loc = require(Shared.Core.Loc)
Ctl.Data = require(Shared.Data)

--- Серверное время в секундах: в нём приходят перезарядки, зоны, эффекты.
function Ctl.now(): number return Workspace:GetServerTimeNow() end

--[[ Боевые события сервера ("Ev") по видам: Ctl.ev("nova", function(fx, x, z, r, dt) … end). Подписчиков может быть несколько.
Отсутствующие значения приходят как false или nil. Список видов — docs/CLIENT.md. ]]
local evs = {}
function Ctl.ev(kind: string, fn)
	evs[kind] = evs[kind] or {}
	table.insert(evs[kind], fn)
end
--- Разослать событие местным подписчикам (для предсказанных клиентом эффектов).
function Ctl.emit(kind: string, ...)
	for _, fn in evs[kind] or {} do Ctl.guard("событие " .. kind, fn, ...) end
end
Ctl.Net.on("Ev", function(list)
	for _, e in list do Ctl.emit(e[1], table.unpack(e, 2, table.maxn(e))) end
end)

--- Папка для местных моделей (в мире видны только этому игроку).
local folders = {}
function Ctl.folder(name: string): Folder
	local f = folders[name]
	if not f or not f.Parent then
		local root = Workspace:FindFirstChild("Local")
		if not root then
			root = Instance.new("Folder")
			root.Name = "Local"
			root.Parent = Workspace
		end
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		folders[name] = f
	end
	return f
end

--- Запрос к серверу. Ошибка показывается игроку сама (кроме quiet). Возвращает ok, данные | ключ ошибки.
function Ctl.ask(name: string, ...): (boolean, any)
	local ok, r = Ctl.Net.call(name, ...)
	if not ok and Ctl.Toast then Ctl.Toast.err(r) end
	return ok, r
end
function Ctl.quiet(name: string, ...): (boolean, any) return Ctl.Net.call(name, ...) end

--- Запуск функции с перехватом ошибок: сбой одного модуля не должен останавливать игру.
local seen = {}
function Ctl.guard(where: string, f, ...): boolean
	local ok, e = xpcall(f, function(m) return tostring(m) .. "\n" .. debug.traceback() end, ...)
	if not ok then
		local key = where .. string.sub(e, 1, 120)
		if not seen[key] then
			seen[key] = true
			warn(`[{where}] {e}`)
		end
	end
	return ok
end
return Ctl
