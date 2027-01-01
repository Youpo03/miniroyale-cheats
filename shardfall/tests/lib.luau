-- Общее для проверок с живым сервером: запуск имитации Roblox, вход игроков, запросы от их имени.
local fs = require("@lune/fs")
local process = require("@lune/process")
local M = require("../tools/sim/roblox")

local T = { M = M, fails = 0, checks = 0 }
local game = M.game

--- Печатает ошибку проверки, но не останавливает остальные.
function T.ok(cond, text: string, extra)
	T.checks += 1
	if not cond then
		T.fails += 1
		T.said = T.said or {}
		T.said[text] = (T.said[text] or 0) + 1
		if T.said[text] <= 2 then print("  FAIL " .. text .. (if extra ~= nil then " → " .. tostring(extra) else "")) end
	end
	return cond
end
function T.start(o)
	o = o or {}
	M.quiet = true
	M.loadProject("default.project.json", ".")
	T.RS = game:GetService("ReplicatedStorage")
	local function req(m) return M.exec(M.server, function() return M.require(M.server, m) end) end
	T.req = req
	local S = T.RS.Shared
	T.Svc, T.Data, T.Config = req(game:GetService("ServerScriptService").Server.Svc), req(S.Data), req(S.Config)
	T.Items, T.Tree, T.Quests, T.Sheet, T.Layout, T.Runs = req(S.Game.Items), req(S.Game.Tree), req(S.Game.Quests), req(S.Game.Sheet), req(S.Game.Layout), req(S.Game.Runs)
	if o.before then o.before(T) end
	M.startServer()
	local n = 0
	while not game:GetService("Workspace"):GetAttribute("ServerReady") and n < 600 do M.step() n += 1 end
	T.ok(game:GetService("Workspace"):GetAttribute("ServerReady"), "сервер запустился")
	return T
end
--- Выполнить на сервере и дождаться.
function T.srv(f, ...) return M.exec(M.server, f, ...) end

local Player = {}
Player.__index = Player
--- Игрок без клиента: копит события, держит копию профиля, как настоящий клиент.
function T.join(name: string, id: number, class: string?)
	local p, ctx = M.addPlayer(name, id, { client = false })
	local self = setmetatable({ p = p, ctx = ctx, name = name, ev = {}, log = {}, sent = 0 }, Player)
	self.Net = M.exec(ctx, function() return M.require(ctx, T.RS.Shared.Core.Net) end)
	local N = self.Net
	self.on = {}
	M.exec(ctx, function()
		N.onSnap(function(b) self.snaps = (self.snaps or 0) + 1 self.lastSnap = b end)
	end)
	for _, n in { "Ev", "Patch", "Learned", "Dead", "Alive", "Place", "Toast", "Quest", "QuestStep", "Studied", "Resonance", "SkillUp", "PetNew", "PetUp", "Party", "PartyInvite", "PartyPos", "Guild", "GuildUp", "GuildInvite", "Trade", "TradeEnd", "TradeAsk", "Dg", "DgAsk", "DgBack", "Event", "News", "Found", "Waypoint", "Portal", "Fade", "Spawned", "RiftDone" } do
		M.exec(ctx, function()
			N.on(n, function(...)
				local a = table.pack(...)
				self.ev[n] = self.ev[n] or {}
				table.insert(self.ev[n], a)
				if #self.ev[n] > 4000 then table.remove(self.ev[n], 1) end
				self.count = self.count or {}
				if n == "Ev" then for _, e in a[1] do
					self.count[e[1]] = (self.count[e[1]] or 0) + 1
					self.last = self.last or {}
					self.last[e[1]] = e
				end end
				if n == "Patch" and self.mirror then T.patch(self, a[1]) end
				if n == "Dg" and a[1] == "load" then
					self.load = a[2]
					if not self.holdLoad then N.send("DungeonReady", a[2].inst) end
				end
				if self.on[n] then self.on[n](...) end
			end)
		end)
	end
	if class then
		self:must("Boot")
		local r = self:must("Char.create", name, class)
		self.play = self:must("Char.play", r.slot)
		self.mirror = { char = T.copy(self.play.char), acc = nil }
		T.wait(function() return T.Svc.Hero.of[p] and T.Svc.Hero.of[p].space end, 10)
		self.h = T.Svc.Hero.of[p]
		T.run(0.6)
	end
	return self
end
function T.copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in v do o[k] = T.copy(x) end
	return o
end
--- Как клиент применяет изменения профиля.
function T.patch(self, list)
	for _, e in list do
		local path = string.split(e[1], "/")
		local t = self.mirror
		if t[path[1]] == nil then continue end
		for i = 1, #path - 1 do
			local n = t[path[i]]
			if type(n) ~= "table" then
				n = {}
				t[path[i]] = n
			end
			t = n
		end
		t[path[#path]] = T.copy(e[2])
	end
end
function Player:call(name, ...)
	local a = table.pack(...)
	return M.exec(self.ctx, function() return self.Net.call(name, table.unpack(a, 1, a.n)) end)
end
function Player:must(name, ...)
	local ok, r = self:call(name, ...)
	T.ok(ok, `{self.name}: {name}`, r)
	return r
end
function Player:no(want, name, ...)
	local ok, r = self:call(name, ...)
	T.ok(not ok and (want == nil or r == want), `{self.name}: {name} должно быть {want}`, `{ok} {r}`)
end
function Player:send(name, ...)
	local a = table.pack(...)
	M.exec(self.ctx, function() self.Net.send(name, table.unpack(a, 1, a.n)) end)
end
--- Поставить героя в точку (как телепорт сервера).
function Player:tp(x, z, space)
	T.srv(function() T.Svc.Hero.move(self.h, space or self.h.space, x, z) end)
	T.run(0.3)
end
function T.wait(f, sec: number?)
	local t = M.now
	while M.now - t < (sec or 5) do
		local r = f()
		if r then return r end
		M.step(1 / 30)
	end
	return f()
end
function T.run(sec, dt) M.run(sec, dt or 1 / 30) end
---------------------------------------------------------------- игрок с настоящим клиентом
local Client = {}
Client.__index = Client
--[[ Игрок, у которого работает весь клиентский код. class — сразу создать героя и войти в мир (o = {lvl, x, z} — уровень и точка).
Возвращает c{p, ctx, Ctl, h}: c:run(function() … end) — выполнить от имени клиента, c:open("bag", arg) — открыть окно. ]]
function T.client(name: string, id: number, class: string?, o)
	o = o or {}
	table.insert(T.Config.ADMINS, id)
	local p, ctx = M.addPlayer(name, id, { client = true, locale = o.locale or "ru-ru", display = o.display })
	local c = setmetatable({ p = p, ctx = ctx, name = name }, Client)
	T.wait(function() return p.PlayerScripts:FindFirstChild("Client") end, 5)
	T.run(0.4)
	c.Ctl = M.exec(ctx, function() return M.require(ctx, p.PlayerScripts.Client.Ctl) end)
	if class then
		c:run(function()
			local St = c.Ctl.State
			if not St.boot then St.load() end
			local ok, r = c.Ctl.Net.call("Char.create", o.hero or name, class)
			T.ok(ok, "создание героя", r)
			if c.Ctl.Flow and c.Ctl.Flow.play then c.Ctl.Flow.play(r.slot) else St.play(r.slot) end
		end)
		T.wait(function() return T.Svc.Hero.of[p] and T.Svc.Hero.of[p].space and p.Character end, 12)
		c.h = T.Svc.Hero.of[p]
		if o.lvl then T.srv(function() T.Svc.Admin.run(p, "level " .. o.lvl) end) end
		if o.x then T.srv(function() T.Svc.Hero.move(c.h, c.h.space, o.x, o.z) end) end
		T.run(0.8)
	end
	return c
end
function Client:run(f, ...) return M.exec(self.ctx, f, ...) end
function Client:open(id: string, arg)
	local w = self:run(function() return self.Ctl.Win.open(id, arg) end)
	T.run(0.4)
	return w
end
--- Команда администратора на сервере: c:admin("bag orb_spark 20")
--- Видимая кнопка с такой надписью (или именем) в окне id (по умолчанию — в верхнем) или в диалоге.
function Client:find(text: string, id: string?)
	local roots = {}
	local modal = self.p.PlayerGui:FindFirstChild("Modal")
	if modal and not id then table.insert(roots, modal) end
	local w = if id then self.Ctl.Win.get(id) else self.Ctl.Win.top
	if w and w.frame then table.insert(roots, w.frame) end
	if not id then table.insert(roots, self.p.PlayerGui) end
	local function seen(x)
		while x and not x:IsA("ScreenGui") do
			if x:IsA("GuiObject") and not x.Visible then return false end
			x = x.Parent
		end
		return true
	end
	for _, exact in { true, false } do
		for _, root in roots do
			for _, d in root:GetDescendants() do
				local hit = d.Name == text or d:IsA("TextLabel") and (d.Text == text or not exact and string.find(d.Text, text, 1, true) ~= nil)
				if hit then
					local b = d
					while b and not b:IsA("GuiButton") and b ~= root do b = b.Parent end
					if b and b:IsA("GuiButton") and seen(b) then return b end
				end
			end
		end
	end
	return nil
end
--- Нажать кнопку с надписью (или саму кнопку); выключенная не нажимается. Возвращает, нажалась ли.
function Client:click(text: any, id: string?): boolean
	local b = if type(text) == "string" then self:find(text, id) else text
	if not b or b:GetAttribute("Off") then return false end
	M.click(b)
	T.run(0.15)
	return true
end
--- Есть ли в окне такая надпись (кусок текста).
function Client:sees(text: string, id: string?): boolean
	local w = if id then self.Ctl.Win.get(id) else self.Ctl.Win.top
	for _, root in { w and w.frame, self.p.PlayerGui:FindFirstChild("Modal"), self.p.PlayerGui:FindFirstChild("Toasts") } do
		for _, d in root:GetDescendants() do
			if (d:IsA("TextLabel") or d:IsA("TextBox")) and string.find(d.Text, text, 1, true) then return true end
		end
	end
	return false
end
function Client:admin(line: string)
	T.srv(function() T.Svc.Admin.run(self.p, line) end)
	T.run(0.1)
end

--- Сравнение таблиц: путь к первому различию или nil.
T.skip = {} -- пути, которые не сравниваются
function T.diff(a, b, path: string?): string?
	path = path or ""
	if T.skip[path] then return nil end
	if type(a) ~= type(b) then return `{path}: {tostring(a)} / {tostring(b)}` end
	if type(a) ~= "table" then
		if a == b or type(a) == "number" and math.abs(a - b) < 1e-9 then return nil end
		return `{path}: {tostring(a)} / {tostring(b)}`
	end
	for k, v in a do
		local d = T.diff(v, b[k], path .. "/" .. tostring(k))
		if d then return d end
	end
	for k, v in b do if a[k] == nil then return `{path}/{tostring(k)}: nil / {tostring(v)}` end end
	return nil
end
function T.finish(name: string)
	local errs = 0
	local seen = {}
	for _, e in M.errors do
		local key = string.sub(tostring(e), 1, 160)
		if not seen[key] then
			errs += 1
			if errs <= 12 then print("ОШИБКА: " .. string.sub(tostring(e), 1, 900)) end
		end
		seen[key] = (seen[key] or 0) + 1
	end
	local w = 0
	local seenW = {}
	for _, e in M.warnings do
		-- ошибки, пойманные внутри служб
		if string.find(e, "[Clock]", 1, true) or string.find(e, "[Net]", 1, true) then errs += 1 end
		local key = string.sub(tostring(e), 1, 180)
		if not seenW[key] then
			seenW[key] = true
			w += 1
			if w <= 8 then print("предупреждение: " .. string.sub(tostring(e), 1, 300)) end
		end
	end
	local bad = T.fails > 0 or errs > 0
	print(`{if bad then "FAIL" else "PASS"} {name}: проверок {T.checks}, не прошло {T.fails}, разных ошибок {errs}, время в игре {math.floor(M.now)} с, процессор {string.format("%.1f", os.clock())} с`)
	process.exit(if bad then 1 else 0)
end
T.fs = fs
return T
