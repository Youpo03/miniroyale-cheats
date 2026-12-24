--!nonstrict
-- Единая точка сетевого обмена. Сервер проверяет типы и частоту каждого запроса до вызова обработчика.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Net = {}
local IS_SERVER = RunService:IsServer()

local folder
if IS_SERVER then
	folder = script:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		for name, class in { Req = "RemoteFunction", Cmd = "RemoteEvent", Evt = "RemoteEvent", Snap = "UnreliableRemoteEvent" } do
			local r = Instance.new(class)
			r.Name = name
			r.Parent = folder
		end
		folder.Parent = script
	end
else
	folder = script:WaitForChild("Remotes")
end
local Req, Cmd, Evt, Snap = folder:WaitForChild("Req"), folder:WaitForChild("Cmd"), folder:WaitForChild("Evt"), folder:WaitForChild("Snap")

---------------------------------------------------------------- проверка типов
-- Виды: "string" "number" "int" "boolean" "Vector3" "table" "any"; "?" в конце — необязательный.
local function check(kind: string, v): boolean
	if string.sub(kind, -1) == "?" then
		if v == nil then return true end
		kind = string.sub(kind, 1, -2)
	end
	if kind == "any" then return true end
	if kind == "int" then return type(v) == "number" and v == v and v % 1 == 0 and math.abs(v) < 1e9 end
	if kind == "number" then return type(v) == "number" and v == v and math.abs(v) < 1e12 end
	if kind == "string" then return type(v) == "string" and #v <= 200 end
	if kind == "text" then return type(v) == "string" and #v <= 2000 end
	if kind == "Vector3" then return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6 end
	return typeof(v) == kind
end

local function validate(types, args, n): boolean
	for i, k in types do if not check(k, args[i]) then return false end end
	return n <= #types
end

if IS_SERVER then
	local calls, cmds = {}, {}
	local buckets = setmetatable({}, { __mode = "k" }) -- игрок -> имя -> {tokens, t}
	Net.violations = setmetatable({}, { __mode = "k" })

	-- «Ведро с жетонами»: rate запросов в секунду, запас — две секунды.
	local function allow(player, name: string, rate: number): boolean
		local b = buckets[player]
		if not b then
			b = {}
			buckets[player] = b
		end
		local now = os.clock()
		local e = b[name]
		if not e then
			e = { math.max(1, rate * 2), now }
			b[name] = e
		end
		e[1] = math.min(math.max(1, rate * 2), e[1] + (now - e[2]) * rate)
		e[2] = now
		if e[1] < 1 then
			Net.violations[player] = (Net.violations[player] or 0) + 1
			return false
		end
		e[1] -= 1
		return true
	end

	--- Запрос с ответом. fn(player, ...) -> ok:boolean, данные|ключ_ошибки
	function Net.handle(name: string, types: { string }, rate: number, fn)
		assert(not calls[name], "Net.handle: дубль " .. name)
		calls[name] = { types = types, rate = rate, fn = fn }
	end
	--- Команда без ответа.
	function Net.on(name: string, types: { string }, rate: number, fn)
		assert(not cmds[name], "Net.on: дубль " .. name)
		cmds[name] = { types = types, rate = rate, fn = fn }
	end

	Req.OnServerInvoke = function(player, name, ...)
		local h = type(name) == "string" and calls[name]
		if not h then return false, "err_unknown" end
		if not allow(player, name, h.rate) then return false, "err_rate" end
		local args = table.pack(...)
		if not validate(h.types, args, args.n) then return false, "err_args" end
		local ok, a, b = xpcall(h.fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end, player, ...)
		if not ok then
			warn(`[Net] {name}: {a}`)
			return false, "err_internal"
		end
		return a, b
	end
	Cmd.OnServerEvent:Connect(function(player, name, ...)
		local h = type(name) == "string" and cmds[name]
		if not h or not allow(player, name, h.rate) then return end
		local args = table.pack(...)
		if not validate(h.types, args, args.n) then return end
		h.fn(player, ...)
	end)

	function Net.fire(player: Player, name: string, ...) Evt:FireClient(player, name, ...) end
	function Net.fireAll(name: string, ...) Evt:FireAllClients(name, ...) end
	function Net.fireList(list, name: string, ...) for _, p in list do Evt:FireClient(p, name, ...) end end
	function Net.snap(player: Player, buf: buffer) Snap:FireClient(player, buf) end
	Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)
else
	local handlers = {}
	local queue = {}
	--- Подписка на событие сервера. Пришедшее раньше подписки доставляется при подписке.
	function Net.on(name: string, fn)
		handlers[name] = handlers[name] or {}
		table.insert(handlers[name], fn)
		local q = queue[name]
		if q then
			queue[name] = nil
			for _, a in q do task.spawn(fn, table.unpack(a, 1, a.n)) end
		end
	end
	Evt.OnClientEvent:Connect(function(name, ...)
		local list = handlers[name]
		if not list then
			queue[name] = queue[name] or {}
			table.insert(queue[name], table.pack(...))
			if #queue[name] > 200 then table.remove(queue[name], 1) end
			return
		end
		for _, fn in list do task.spawn(fn, ...) end
	end)
	function Net.onSnap(fn) Snap.OnClientEvent:Connect(fn) end
	function Net.send(name: string, ...) Cmd:FireServer(name, ...) end
	--- Возвращает ok, результат. Сетевая ошибка превращается в false, "err_net".
	function Net.call(name: string, ...)
		local r = table.pack(pcall(Req.InvokeServer, Req, name, ...))
		if not r[1] then
			warn(`[Net] {name}: {r[2]}`)
			return false, "err_net"
		end
		return r[2], r[3]
	end
end

return Net
