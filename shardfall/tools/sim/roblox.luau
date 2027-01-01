--!nocheck
--[[
	Имитация Roblox для Lune.
	Запускает настоящий код сервера и клиента вне Studio: виртуальное время, экземпляры с проверкой
	свойств по официальному API-дампу, RemoteEvent с задержкой и копированием аргументов, DataStore,
	ввод, твины. Неверное имя свойства, тип или enum падает с ошибкой, как в движке.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local process = require("@lune/process")

local M = {}
M.errors = {}
M.warnings = {}
M.now = 0
M.epoch = 1767225600
M.latency = 0.03
M.quiet = false
M.contexts = {}
M.datastore = {}
M.datastoreFail = false
M.stats = { remote = 0, bytes = 0 }

local API = serde.decode("json", (fs.readFile(M.apiPath or "tools/sim/api.json")))
local Vector3, Vector2, CFrame, UDim2, UDim, Color3 = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.UDim2, roblox.UDim, roblox.Color3
local Enum = roblox.Enum

---------------------------------------------------------------- классы
local classCache = {}
local function classInfo(name)
	local c = classCache[name]
	if c then return c end
	local raw = API.classes[name]
	if not raw then return nil end
	c = { name = name, anc = { [name] = true }, props = {}, methods = {}, events = {}, callbacks = {}, nc = raw.nc, svc = raw.svc }
	local cur = name
	while cur and API.classes[cur] do
		local r = API.classes[cur]
		c.anc[cur] = true
		for k, v in r.p do if not c.props[k] then c.props[k] = v end end
		for k, v in r.m do c.methods[k] = v end
		for _, v in r.e do c.events[v] = true end
		for _, v in r.c do c.callbacks[v] = true end
		cur = r.s
	end
	classCache[name] = c
	return c
end
M.classInfo = classInfo

local nativeDefaults = {}
local NONE = {}
local function defaultOf(class, prop, info)
	local t = nativeDefaults[class]
	if not t then
		local ok, inst = pcall(roblox.Instance.new, class)
		t = { inst = ok and inst or nil, vals = {} }
		nativeDefaults[class] = t
	end
	local v = t.vals[prop]
	if v == nil then
		v = NONE
		if t.inst then
			local ok, r = pcall(function() return t.inst[prop] end)
			if ok and r ~= nil then v = r end
		end
		if v == NONE then
			local cat, typ = info[1], info[2]
			if cat == "P" then
				if typ == "bool" then v = false elseif typ == "string" then v = "" else v = 0 end
			elseif cat == "D" then
				if typ == "Vector3" then v = Vector3.zero elseif typ == "Vector2" then v = Vector2.zero elseif typ == "UDim2" then v = UDim2.new() elseif typ == "UDim" then v = UDim.new()
				elseif typ == "CFrame" then v = CFrame.new() elseif typ == "Color3" then v = Color3.new() elseif typ == "ContentId" then v = "" end
			elseif cat == "E" then
				local ok, e = pcall(function() return Enum[typ]:GetEnumItems()[1] end)
				if ok then v = e end
			end
		end
		t.vals[prop] = v
	end
	if v == NONE then return nil end
	return v
end

---------------------------------------------------------------- планировщик
local ctxOf = setmetatable({}, { __mode = "k" })
local current = nil -- текущий контекст
local timers, timerSeq = {}, 0
local deferred = {}

local function report(co, err)
	local tb = tostring(err) .. "\n" .. debug.traceback(co)
	table.insert(M.errors, tb)
	if not M.quiet then print("[ERROR] " .. tb) end
end

local function resume(co, ...)
	local prev = current
	current = ctxOf[co] or prev
	local r = table.pack(coroutine.resume(co, ...))
	current = prev
	if not r[1] then report(co, r[2]) end
	return table.unpack(r, 1, r.n)
end

local function spawnIn(ctx, f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	if not ctxOf[co] then ctxOf[co] = ctx end
	resume(co, ...)
	return co
end
M.spawnIn = spawnIn

local function push(at, co, ...)
	timerSeq += 1
	local e = { at = at, seq = timerSeq, co = co, args = table.pack(...) }
	-- двоичная куча
	local i = #timers + 1
	timers[i] = e
	while i > 1 do
		local p = i // 2
		local pe = timers[p]
		if pe.at < e.at or (pe.at == e.at and pe.seq < e.seq) then break end
		timers[i] = pe
		i = p
	end
	timers[i] = e
	return e
end
local function pop()
	local top, n = timers[1], #timers
	local last = timers[n]
	timers[n] = nil
	n -= 1
	if n > 0 then
		local i = 1
		while true do
			local c = i * 2
			if c > n then break end
			if c < n and (timers[c + 1].at < timers[c].at or (timers[c + 1].at == timers[c].at and timers[c + 1].seq < timers[c].seq)) then c += 1 end
			local ce = timers[c]
			if last.at < ce.at or (last.at == ce.at and last.seq < ce.seq) then break end
			timers[i] = ce
			i = c
		end
		timers[i] = last
	end
	return top
end

local cancelled = setmetatable({}, { __mode = "k" })
local FRAME = 1 / 60
local task = {}
function task.spawn(f, ...) return spawnIn(current, f, ...) end
function task.defer(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	if not ctxOf[co] then ctxOf[co] = current end
	table.insert(deferred, { co = co, args = table.pack(...) })
	return co
end
function task.delay(t, f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	if not ctxOf[co] then ctxOf[co] = current end
	push(M.now + math.max(t or 0, 0.0001), co, ...)
	return co
end
function task.wait(t)
	local co = coroutine.running()
	local t0 = M.now
	push(M.now + math.max(t or 0, 0.0001), co, "__wait")
	coroutine.yield()
	return M.now - t0
end
function task.cancel(co) cancelled[co] = true if coroutine.status(co) == "suspended" then pcall(coroutine.close, co) end end
function task.synchronize() end
function task.desynchronize() end
M.task = task

local function runDeferred()
	local guard = 0
	while #deferred > 0 do
		local list = deferred
		deferred = {}
		for _, d in list do if not cancelled[d.co] and coroutine.status(d.co) == "suspended" then resume(d.co, table.unpack(d.args, 1, d.args.n)) end end
		guard += 1
		if guard > 200 then error("task.defer: бесконечная цепочка") end
	end
end

---------------------------------------------------------------- сигналы
local SigMT = {}
SigMT.__index = SigMT
SigMT.__t = "RBXScriptSignal"
local ConnMT = {}
ConnMT.__index = ConnMT
ConnMT.__t = "RBXScriptConnection"
function ConnMT.Disconnect(self) self.Connected = false end
local function newSignal(name) return setmetatable({ _n = name, _c = {} }, SigMT) end
M.newSignal = newSignal
function SigMT.Connect(self, f)
	assert(type(f) == "function", `Attempt to connect failed: Passed value is not a function ({self._n})`)
	local c = setmetatable({ Connected = true, _f = f, _x = current }, ConnMT)
	table.insert(self._c, c)
	return c
end
SigMT.ConnectParallel = SigMT.Connect
function SigMT.Once(self, f)
	local c
	c = self:Connect(function(...) c:Disconnect() f(...) end)
	return c
end
function SigMT.Wait(self)
	local co = coroutine.running()
	self:Once(function(...) task.spawn(co, ...) end)
	return coroutine.yield()
end
local function fire(sig, filter, ...)
	if not sig then return end
	local list = sig._c
	if #list == 0 then return end
	local live, dead = table.clone(list), false
	-- как Workspace.SignalBehavior = Deferred: обработчики ждут конца текущего шага (SIGNALS=immediate — сразу)
	local wait = M.sigDefer and not sig._now
	for _, c in live do
		if c.Connected then
			if not filter or filter(c._x) then
				if wait then
					local co = coroutine.create(function(...) if c.Connected then c._f(...) end end)
					ctxOf[co] = c._x
					table.insert(deferred, { co = co, args = table.pack(...) })
				else spawnIn(c._x, c._f, ...) end
			end
		else dead = true end
	end
	if dead then
		local keep = {}
		for _, c in sig._c do if c.Connected then table.insert(keep, c) end end
		sig._c = keep
	end
end
M.fire = fire

---------------------------------------------------------------- экземпляры
local InstMT = {}
local Methods = {} -- класс -> методы
local Getters, Setters = {}, {}
local seqId = 0
M.instanceCount = 0

local function isInst(v) return type(v) == "table" and getmetatable(v) == InstMT end
M.isInst = isInst
local function rtype(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if mt == InstMT then return "Instance" end
		if type(mt) == "table" and rawget(mt, "__t") then return mt.__t end
	end
	return typeof(v)
end
M.typeof = rtype

local function fullName(self)
	local parts, i = {}, self
	while i and i._c ~= "DataModel" do table.insert(parts, 1, i._n) i = i._par end
	return table.concat(parts, ".")
end

local function sigOf(self, name)
	local s = self._sig[name]
	if not s then s = newSignal(self._c .. "." .. name) self._sig[name] = s end
	return s
end
local function fireProp(self, prop)
	local s = self._sig["~" .. prop]
	if s then fire(s, nil) end
	local ch = self._sig.Changed
	if ch then fire(ch, nil, prop) end
end

local numeric = { int = true, int64 = true, float = true, double = true }
local dtAlias = { ContentId = "string", ProtectedString = "string", BinaryString = "string", OptionalCoordinateFrame = "CFrame" }
local function coerce(self, k, info, v)
	local cat, typ = info[1], info[2]
	local tv = rtype(v)
	if cat == "P" then
		if typ == "bool" then if tv ~= "boolean" then error(`invalid argument #3 to {self._c}.{k} (boolean expected, got {tv})`, 4) end
		elseif typ == "string" then
			if tv == "number" then return tostring(v) end
			if tv ~= "string" then error(`invalid argument #3 to {self._c}.{k} (string expected, got {tv})`, 4) end
		elseif numeric[typ] then
			if tv == "string" and tonumber(v) then return tonumber(v) end
			if tv ~= "number" then error(`invalid argument #3 to {self._c}.{k} (number expected, got {tv})`, 4) end
			if v ~= v then table.insert(M.warnings, `NaN в {self._c}.{k} ({fullName(self)})`) end
			if typ == "int" or typ == "int64" then return math.floor(v + 0.5) end
		end
	elseif cat == "D" then
		local want = dtAlias[typ] or typ
		if typ == "Content" and (tv == "Content" or tv == "table") then return v end
		if tv ~= want then error(`invalid argument #3 to {self._c}.{k} ({want} expected, got {tv})`, 4) end
	elseif cat == "E" then
		if tv == "EnumItem" then
			if tostring(v.EnumType) ~= typ and tostring(v.EnumType) ~= "Enum." .. typ and not string.find(tostring(v.EnumType), typ, 1, true) then error(`Invalid value for enum {typ}: {tostring(v)}`, 4) end
		elseif tv == "string" then
			local ok, e = pcall(function() return Enum[typ][v] end)
			if not ok or not e then error(`Invalid value "{v}" for enum {typ}`, 4) end
			return e
		elseif tv == "number" then
			for _, e in Enum[typ]:GetEnumItems() do if e.Value == v then return e end end
			error(`Invalid value {v} for enum {typ}`, 4)
		else error(`invalid argument #3 to {self._c}.{k} (EnumItem expected, got {tv})`, 4) end
	elseif cat == "C" then
		if v ~= nil then
			if tv ~= "Instance" then error(`invalid argument #3 to {self._c}.{k} (Instance expected, got {tv})`, 4) end
			if not v._i.anc[typ] then error(`{self._c}.{k}: ожидался {typ}, получен {v._c}`, 4) end
		end
	end
	return v
end

local function markDirty(self, k)
	if self._i.anc.GuiBase2d or self._i.anc.UIBase then
		M.guiDirty = true
		if M.layout then M.layout.dirty(self, k) end
	end
end

local function rawChild(self, name)
	local idx = self._idx
	if not idx then
		idx = {}
		for _, c in self._ch do if idx[c._n] == nil then idx[c._n] = c end end
		self._idx = idx
	end
	return idx[name]
end

InstMT.__index = function(self, k)
	if type(k) == "string" and string.byte(k) == 95 then return nil end -- внутренние поля имитации
	local i = self._i
	local g = Getters[k]
	if g then
		local ok, v = g(self, i)
		if ok then return v end
	end
	local p = i.props[k]
	if p then
		if string.find(p[3], "x", 1, true) then error(`{k} недоступно скриптам у {self._c} (нужны права плагина)`, 2) end
		local v = self._p[k]
		if v ~= nil then
			if v == NONE then return nil end
			return v
		end
		return defaultOf(self._c, k, p)
	end
	local m = self._m[k]
	if m then return m end
	if i.events[k] then return sigOf(self, k) end
	if i.callbacks[k] then return self._cb[k] end
	if i.methods[k] then error(`метод {self._c}:{k}() не реализован в имитации`, 2) end
	local c = rawChild(self, k)
	if c then return c end
	error(`{tostring(k)} is not a valid member of {self._c} "{fullName(self)}"`, 2)
end

local setParent
InstMT.__newindex = function(self, k, v)
	if string.byte(k) == 95 then rawset(self, k, v) return end
	if k == "Parent" then setParent(self, v) return end
	local i = self._i
	local s = Setters[k]
	if s and s(self, i, v) then return end
	local p = i.props[k]
	if p then
		if string.find(p[3], "r", 1, true) and not string.find(k, "^Name$") then error(`Unable to assign property {k} of {self._c}. Property is read only`, 2) end
		if string.find(p[3], "x", 1, true) then error(`{k} недоступно скриптам у {self._c} (нужны права плагина)`, 2) end
		local nv = coerce(self, k, p, v)
		local old = self._p[k]
		if old == nil then old = defaultOf(self._c, k, p) end
		if nv == nil then self._p[k] = NONE else self._p[k] = nv end
		if old ~= nv then markDirty(self, k) fireProp(self, k) end
		return
	end
	if i.callbacks[k] then self._cb[k] = v self._cbx = current return end
	if i.events[k] then error(`{k} — событие, а не свойство ({self._c})`, 2) end
	error(`{tostring(k)} is not a valid member of {self._c} "{fullName(self)}"`, 2)
end
InstMT.__tostring = function(self) return self._n end

local methodCache = {}
local function methodsFor(class)
	local m = methodCache[class]
	if m then return m end
	m = {}
	local i = classInfo(class)
	for cname, tbl in Methods do if i.anc[cname] then for k, f in tbl do m[k] = f end end end
	-- более конкретный класс важнее
	local cur = class
	local chain = {}
	while cur and API.classes[cur] do table.insert(chain, 1, cur) cur = API.classes[cur].s end
	for _, cname in chain do if Methods[cname] then for k, f in Methods[cname] do m[k] = f end end end
	methodCache[class] = m
	return m
end

local function newRaw(class)
	local i = classInfo(class)
	if not i then error(`Unable to create an Instance of type "{class}"`, 3) end
	seqId += 1
	M.instanceCount += 1
	local o = setmetatable({ _c = class, _i = i, _n = class, _p = {}, _ch = {}, _sig = {}, _cb = {}, _attr = {}, _tags = {}, _m = methodsFor(class), _id = seqId }, InstMT)
	if M.fxLive and (class == "ParticleEmitter" or class == "Trail") then table.insert(M.fxLive, o) end
	return o
end
M.newRaw = newRaw

local Instance = {}
local classes3 = {}
function Instance.new(class, parent)
	local i = classInfo(class)
	if not i or i.nc or i.svc then error(`Unable to create an Instance of type "{class}"`, 2) end
	local inst = newRaw(class)
	if i.anc.BasePart then inst._p.CFrame = CFrame.new() end
	if parent then inst.Parent = parent end
	return inst
end
function Instance.fromExisting(o) return o:Clone() end

local function isAnc(a, b) -- a предок b?
	local p = b._par
	while p do if p == a then return true end p = p._par end
	return false
end
local tagIndex, tagSignals = {}, {}
local function eachDesc(self, f) for _, c in self._ch do f(c) eachDesc(c, f) end end
local function inGame(self) local p = self while p do if p._c == "DataModel" then return true end p = p._par end return false end

function setParent(self, v)
	if self._dead then
		if v == nil then return end
		error(`The Parent property of {self._n} is locked, current parent: NULL, new parent {tostring(v)}`, 3)
	end
	if v ~= nil and not isInst(v) then error(`invalid argument #3 (Instance expected, got {rtype(v)})`, 3) end
	local old = self._par
	if old == v then return end
	if v == self or (v and isAnc(self, v)) then error(`Attempt to set {fullName(self)} as its own ancestor`, 3) end
	local wasIn = old and inGame(old)
	if old then
		local ch = old._ch
		local ix = self._ix
		if ch[ix] ~= self then ix = table.find(ch, self) end
		local n = #ch
		if ix == n then ch[n] = nil else table.remove(ch, ix) for j = ix, n - 1 do ch[j]._ix = j end end
		if old._idx and old._idx[self._n] == self then old._idx = nil end
	end
	rawset(self, "_par", v)
	if v then
		table.insert(v._ch, self)
		rawset(self, "_ix", #v._ch)
		if v._idx and v._idx[self._n] == nil then v._idx[self._n] = self end
	end
	local anc = self._i.anc
	if anc.GuiBase2d or anc.UIBase or anc.Folder then
		M.guiDirty = true
		if M.layout then
			if old then M.layout.dirty(old, "_ch") end
			if v then M.layout.dirty(v, "_ch") end
		end
	end
	local nowIn = v and inGame(v)
	if old then fire(old._sig.ChildRemoved, nil, self) end
	if v then fire(v._sig.ChildAdded, nil, self) end
	local p = v
	while p do
		if p._sig.DescendantAdded then fire(p._sig.DescendantAdded, nil, self) eachDesc(self, function(d) fire(p._sig.DescendantAdded, nil, d) end) end
		p = p._par
	end
	if self._sig.AncestryChanged then fire(self._sig.AncestryChanged, nil, self, v) end
	eachDesc(self, function(d) if d._sig.AncestryChanged then fire(d._sig.AncestryChanged, nil, self, v) end end)
	fireProp(self, "Parent")
	if nowIn ~= wasIn then
		local function tagged(d)
			for t in d._tags do
				if nowIn then
					tagIndex[t] = tagIndex[t] or {}
					tagIndex[t][d] = true
					if tagSignals["+" .. t] then fire(tagSignals["+" .. t], nil, d) end
				elseif tagIndex[t] then
					tagIndex[t][d] = nil
					if tagSignals["-" .. t] then fire(tagSignals["-" .. t], nil, d) end
				end
			end
		end
		tagged(self)
		eachDesc(self, tagged)
		if nowIn and M.onEnter then M.onEnter(self) end
	end
end

Getters.Parent = function(self) return true, self._par end
Getters.Name = function(self) return true, self._n end
Getters.ClassName = function(self) return true, self._c end
Setters.Name = function(self, _, v)
	v = tostring(v)
	if self._par then self._par._idx = nil end
	rawset(self, "_n", v)
	if M.layout and self._i.anc.GuiObject then M.layout.dirty(self, "Name") end
	fireProp(self, "Name")
	return true
end

-- BasePart: Position/Orientation/Rotation поверх CFrame
local function cfSet(self, cf) self._p.CFrame = cf fireProp(self, "CFrame") fireProp(self, "Position") end
Getters.Position = function(self, i)
	if i.anc.BasePart then return true, self._p.CFrame.Position end
	if i.anc.Attachment then return true, (self._p.CFrame or CFrame.new()).Position end
	return false
end
Setters.Position = function(self, i, v)
	if i.anc.BasePart or i.anc.Attachment then
		if rtype(v) ~= "Vector3" then error(`invalid argument #3 to {self._c}.Position (Vector3 expected, got {rtype(v)})`, 3) end
		local cf = self._p.CFrame or CFrame.new()
		cfSet(self, cf - cf.Position + v)
		return true
	end
	return false
end
local function orient(cf) local x, y, z = cf:ToOrientation() return Vector3.new(math.deg(x), math.deg(y), math.deg(z)) end
for _, nm in { "Orientation", "Rotation" } do
	Getters[nm] = function(self, i) if i.anc.BasePart or (i.anc.Attachment and nm == "Orientation") then return true, orient(self._p.CFrame or CFrame.new()) end return false end
	Setters[nm] = function(self, i, v)
		if i.anc.BasePart or (i.anc.Attachment and nm == "Orientation") then
			cfSet(self, CFrame.new((self._p.CFrame or CFrame.new()).Position) * CFrame.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))
			return true
		end
		return false
	end
end
Getters.WorldPosition = function(self, i)
	if i.anc.Attachment then local p = self._par return true, (p and p._i.anc.BasePart and p.CFrame * (self._p.CFrame or CFrame.new()) or CFrame.new()).Position end
	if i.anc.Model then return false end
	return false
end
Getters.WorldCFrame = function(self, i)
	if i.anc.Attachment then local p = self._par return true, p and p._i.anc.BasePart and p.CFrame * (self._p.CFrame or CFrame.new()) or CFrame.new() end
	return false
end
Setters.WorldPosition = function(self, i, v)
	if i.anc.Attachment then local p = self._par self._p.CFrame = CFrame.new(p.CFrame:PointToObjectSpace(v)) return true end
	return false
end
Setters.WorldCFrame = function(self, i, v)
	if i.anc.Attachment then self._p.CFrame = self._par.CFrame:ToObjectSpace(v) return true end
	return false
end
Setters.BrickColor = function(self, i, v) if i.anc.BasePart then self._p.Color = v.Color return true end return false end
Setters.Size = function(self, i, v)
	if i.anc.BasePart then
		if rtype(v) ~= "Vector3" then error(`invalid argument #3 to {self._c}.Size (Vector3 expected, got {rtype(v)})`, 3) end
		self._p.Size = Vector3.new(math.clamp(v.X, 0.001, 2048), math.clamp(v.Y, 0.001, 2048), math.clamp(v.Z, 0.001, 2048))
		if v.X > 2048 or v.Y > 2048 or v.Z > 2048 then table.insert(M.warnings, `Size > 2048: {fullName(self)}`) end
		if self._p.CFrame == nil then self._p.CFrame = CFrame.new() end
		fireProp(self, "Size")
		return true
	end
	return false
end
-- Font <-> FontFace
Setters.Font = function(self, i, v)
	if i.props.FontFace and rtype(v) == "EnumItem" then
		local ok, f = pcall(roblox.Font.fromEnum, v)
		if ok then self._p.FontFace = f end
		self._p.Font = v
		markDirty(self, "FontFace")
		return true
	end
	return false
end
Getters.TextBounds = function(self, i) if i.props.TextBounds and M.layout then return true, M.layout.textBounds(self) end return false end
for _, k in { "AbsolutePosition", "AbsoluteSize", "AbsoluteContentSize", "AbsoluteWindowSize", "AbsoluteCanvasSize", "AbsoluteRotation" } do
	Getters[k] = function(self, i) if M.layout and (i.anc.GuiBase2d or i.anc.UILayout) then return true, M.layout.get(self, k) end return false end
end
Getters.PlaybackLoudness = function(_, i) if i.anc.Sound then return true, 0 end return false end
Getters.IsLoaded = function(_, i) if i.anc.Sound then return true, true end return false end
Getters.TimeLength = function(_, i) if i.anc.Sound then return true, 1 end return false end
Getters.LocalPlayer = function(self, i) if self._c == "Players" then return true, current and current.player or nil end return false end
Getters.CurrentCamera = function(self, i) if self._c == "Workspace" then return true, self._p.CurrentCamera ~= NONE and self._p.CurrentCamera or nil end return false end
Getters.ViewportSize = function(self) if self._c == "Camera" then return true, M.viewport or Vector2.new(1280, 720) end return false end
Getters.JobId = function(self) if self._c == "DataModel" then return true, "sim-job" end return false end
Getters.PlaceId = function(self) if self._c == "DataModel" then return true, 1 end return false end
Getters.GameId = function(self) if self._c == "DataModel" then return true, 1 end return false end
Getters.CreatorId = function(self) if self._c == "DataModel" then return true, 1 end return false end
Getters.CreatorType = function(self) if self._c == "DataModel" then return true, Enum.CreatorType.User end return false end
Getters.PrivateServerId = function(self) if self._c == "DataModel" then return true, "" end return false end

---------------------------------------------------------------- методы Instance
local I = {}
Methods.Instance = I
Methods.Object = I
function I:IsA(c) return self._i.anc[c] == true end
function I:GetChildren() return table.clone(self._ch) end
function I:GetDescendants() local o = {} eachDesc(self, function(d) table.insert(o, d) end) return o end
function I:FindFirstChild(n, rec)
	local c = rawChild(self, n)
	if c then return c end
	if rec then for _, k in self._ch do local r = k:FindFirstChild(n, true) if r then return r end end end
	return nil
end
function I:FindFirstChildOfClass(c) for _, k in self._ch do if k._c == c then return k end end return nil end
function I:FindFirstChildWhichIsA(c, rec) for _, k in self._ch do if k._i.anc[c] then return k end if rec then local r = k:FindFirstChildWhichIsA(c, true) if r then return r end end end return nil end
function I:FindFirstDescendant(n) return self:FindFirstChild(n, true) end
function I:FindFirstAncestor(n) local p = self._par while p do if p._n == n then return p end p = p._par end return nil end
function I:FindFirstAncestorOfClass(c) local p = self._par while p do if p._c == c then return p end p = p._par end return nil end
function I:FindFirstAncestorWhichIsA(c) local p = self._par while p do if p._i.anc[c] then return p end p = p._par end return nil end
function I:IsDescendantOf(a) return a ~= nil and isAnc(a, self) end
function I:IsAncestorOf(d) return isAnc(self, d) end
function I:GetFullName() return fullName(self) end
function I:GetDebugId() return tostring(self._id) end
function I:WaitForChild(n, timeout)
	local c = rawChild(self, n)
	local t0 = M.now
	while not c do
		if timeout and M.now - t0 > timeout then return nil end
		if not timeout and M.now - t0 > 30 then error(`Infinite yield possible on '{fullName(self)}:WaitForChild("{n}")'`, 2) end
		task.wait()
		c = rawChild(self, n)
	end
	return c
end
function I:Destroy()
	if self._dead then return end
	fire(self._sig.Destroying, nil)
	for _, c in table.clone(self._ch) do c:Destroy() end
	setParent(self, nil)
	rawset(self, "_dead", true)
	for _, s in self._sig do for _, c in s._c do c.Connected = false end end
	M.instanceCount -= 1
end
I.Remove = I.Destroy
function I:ClearAllChildren() for _, c in table.clone(self._ch) do c:Destroy() end end
function I:Clone()
	local map = {}
	local function cl(o)
		if o._p.Archivable == false then return nil end
		local n = newRaw(o._c)
		rawset(n, "_n", o._n)
		if o._src then rawset(n, "_src", o._src) end
		for k, v in o._p do n._p[k] = v end
		for k, v in o._attr do n._attr[k] = v end
		for k in o._tags do n._tags[k] = true end
		if o._weld then rawset(n, "_weld", o._weld) end
		map[o] = n
		for _, c in o._ch do local cc = cl(c) if cc then rawset(cc, "_par", n) table.insert(n._ch, cc) rawset(cc, "_ix", #n._ch) end end
		return n
	end
	local r = cl(self)
	for o, n in map do for k, v in n._p do if isInst(v) and map[v] then n._p[k] = map[v] end end end
	return r
end
local attrTypes = { string = true, boolean = true, number = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true, Vector2 = true, Vector3 = true, CFrame = true, NumberSequence = true, ColorSequence = true, NumberRange = true, Rect = true, Font = true, EnumItem = true }
function I:SetAttribute(k, v)
	assert(type(k) == "string", "SetAttribute: имя должно быть строкой")
	if v ~= nil and not attrTypes[rtype(v)] then error(`Attribute "{k}": тип {rtype(v)} не поддерживается`, 2) end
	if self._attr[k] == v then return end
	self._attr[k] = v
	local s = self._sig["@" .. k]
	if s then fire(s, nil) end
	if self._sig.AttributeChanged then fire(self._sig.AttributeChanged, nil, k) end
end
function I:GetAttribute(k) return self._attr[k] end
function I:GetAttributes() return table.clone(self._attr) end
function I:GetAttributeChangedSignal(k) return sigOf(self, "@" .. k) end
function I:GetPropertyChangedSignal(k)
	if not self._i.props[k] and k ~= "Parent" and k ~= "Name" then error(`{k} is not a valid property name.`, 2) end
	return sigOf(self, "~" .. k)
end
function I:AddTag(t)
	if self._tags[t] then return end
	self._tags[t] = true
	if inGame(self) then tagIndex[t] = tagIndex[t] or {} tagIndex[t][self] = true if tagSignals["+" .. t] then fire(tagSignals["+" .. t], nil, self) end end
end
function I:RemoveTag(t) self._tags[t] = nil if tagIndex[t] then tagIndex[t][self] = nil if tagSignals["-" .. t] then fire(tagSignals["-" .. t], nil, self) end end end
function I:HasTag(t) return self._tags[t] == true end
function I:GetTags() local o = {} for t in self._tags do table.insert(o, t) end return o end
function I:GetActor() return nil end

---------------------------------------------------------------- 3D
local PV = {}
Methods.PVInstance = PV
local function modelRoot(m)
	if m._p.PrimaryPart and m._p.PrimaryPart ~= NONE and not m._p.PrimaryPart._dead then return m._p.PrimaryPart end
	return nil
end
local function bounds(m)
	local mn, mx
	eachDesc(m, function(d)
		if d._i.anc.BasePart then
			local s, cf = d.Size / 2, d._p.CFrame
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				local p = cf * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
				mn = mn and mn:Min(p) or p
				mx = mx and mx:Max(p) or p
			end end end
		end
	end)
	return mn or Vector3.zero, mx or Vector3.zero
end
M.bounds = bounds
function PV:GetPivot()
	if self._i.anc.BasePart then return self._p.CFrame * (self._p.PivotOffset or CFrame.new()) end
	local r = modelRoot(self)
	if r then return r._p.CFrame * (r._p.PivotOffset or CFrame.new()) end
	if self._p.WorldPivot then return self._p.WorldPivot end
	local mn, mx = bounds(self)
	return CFrame.new((mn + mx) / 2)
end
function PV:PivotTo(cf)
	assert(rtype(cf) == "CFrame", "PivotTo: CFrame expected")
	local d = cf * self:GetPivot():Inverse()
	if self._i.anc.BasePart then cfSet(self, d * self._p.CFrame) end
	eachDesc(self, function(c) if c._i.anc.BasePart then c._p.CFrame = d * c._p.CFrame if next(c._sig) then fireProp(c, "CFrame") end end end)
	if self._c == "Model" then self._p.WorldPivot = cf end
end
local Mo = {}
Methods.Model = Mo
function Mo:GetBoundingBox() local mn, mx = bounds(self) return CFrame.new((mn + mx) / 2), mx - mn end
function Mo:GetExtentsSize() local mn, mx = bounds(self) return mx - mn end
function Mo:MoveTo(p) self:PivotTo(self:GetPivot() - self:GetPivot().Position + p) end
Mo.SetPrimaryPartCFrame = function(self, cf) self:PivotTo(cf) end
function Mo:TranslateBy(v) self:PivotTo(self:GetPivot() + v) end
function Mo:GetScale() return self._scale or 1 end
function Mo:ScaleTo(s)
	local k = s / (self._scale or 1)
	rawset(self, "_scale", s)
	local pv = self:GetPivot()
	eachDesc(self, function(c)
		if c._i.anc.BasePart then
			c._p.Size = c.Size * k
			local rel = pv:ToObjectSpace(c._p.CFrame)
			c._p.CFrame = pv * (rel - rel.Position + rel.Position * k)
		elseif c._i.anc.DataModelMesh and c._c == "SpecialMesh" and c._p.MeshId then c._p.Scale = (c._p.Scale or Vector3.one) * k
		elseif c._i.anc.Attachment then local a = c._p.CFrame or CFrame.new() c._p.CFrame = a - a.Position + a.Position * k
		elseif c._c == "Motor6D" or c._c == "Weld" then for _, p in { "C0", "C1" } do local a = c._p[p] or CFrame.new() c._p[p] = a - a.Position + a.Position * k end end
	end)
end
function Mo:AddPersistentPlayer() end
function Mo:RemovePersistentPlayer() end
local BP = {}
Methods.BasePart = BP
function BP:GetMass() local s = self.Size return s.X * s.Y * s.Z * 0.7 end
function BP:ApplyImpulse(v) assert(rtype(v) == "Vector3") end
function BP:ApplyAngularImpulse() end
function BP:SetNetworkOwner(p) if self.Anchored then error("Network Ownership API cannot be called on Anchored parts or parts welded to Anchored parts.", 2) end end
function BP:GetNetworkOwner() return nil end
function BP:CanSetNetworkOwnership() return not self.Anchored end
function BP:SetNetworkOwnershipAuto() end
function BP:GetTouchingParts() return {} end
function BP:GetConnectedParts() return { self } end
function BP:GetJoints() return {} end
function BP:Resize() return false end
function BP:GetVelocityAtPosition() return Vector3.zero end
function BP:GetClosestPointOnSurface(p) return p end
Getters.Mass = function(self, i) if i.anc.BasePart then return true, self:GetMass() end return false end
Getters.AssemblyMass = Getters.Mass
Getters.ExtentsCFrame = function(self, i) if i.anc.BasePart then return true, self._p.CFrame end return false end
Getters.ExtentsSize = function(self, i) if i.anc.BasePart then return true, self.Size end return false end
-- WeldConstraint запоминает относительное положение
for _, k in { "Part0", "Part1" } do
	Setters[k] = function(self, i, v)
		if self._c == "WeldConstraint" then
			if v ~= nil and not (isInst(v) and v._i.anc.BasePart) then error(`{k}: BasePart expected`, 3) end
			self._p[k] = v
			local a, b = self._p.Part0, self._p.Part1
			if a and b then rawset(self, "_weld", a._p.CFrame:ToObjectSpace(b._p.CFrame)) end
			return true
		end
		return false
	end
end
--- Ставит части по местам согласно Motor6D/Weld/WeldConstraint (движок делает это сам, стенду нужно для картинок).
function M.solve(model, root)
	root = root or model:FindFirstChild("HumanoidRootPart") or modelRoot(model)
	if not root then return end
	local adj = {}
	local function link(a, b, f) adj[a] = adj[a] or {} table.insert(adj[a], { b, f }) end
	eachDesc(model, function(j)
		local a, b = j._p.Part0, j._p.Part1
		if a and b and a ~= NONE and b ~= NONE and j._p.Enabled ~= false then
			if j._c == "Motor6D" or j._c == "Weld" then
				local t = (j._p.Transform or CFrame.new())
				local rel = (j._p.C0 or CFrame.new()) * t * (j._p.C1 or CFrame.new()):Inverse()
				link(a, b, rel)
				link(b, a, rel:Inverse())
			elseif j._c == "WeldConstraint" and j._weld then
				link(a, b, j._weld)
				link(b, a, j._weld:Inverse())
			end
		end
	end)
	local seen, q = { [root] = true }, { root }
	while #q > 0 do
		local p = table.remove(q)
		for _, e in adj[p] or {} do
			if not seen[e[1]] then
				seen[e[1]] = true
				e[1]._p.CFrame = p._p.CFrame * e[2]
				table.insert(q, e[1])
			end
		end
	end
end

-- лучи: блоки как OBB, рельеф как карта высот
local function rayBox(cf, size, o, d)
	local lo, ld = cf:PointToObjectSpace(o), cf:VectorToObjectSpace(d)
	local tmin, tmax, nrm = 0, 1, nil
	for _, ax in { "X", "Y", "Z" } do
		local h, oo, dd = size[ax] / 2, lo[ax], ld[ax]
		if math.abs(dd) < 1e-9 then if math.abs(oo) > h then return nil end
		else
			local t1, t2 = (-h - oo) / dd, (h - oo) / dd
			local sg = -1
			if t1 > t2 then t1, t2, sg = t2, t1, 1 end
			if t1 > tmin then tmin = t1 nrm = Vector3.new(ax == "X" and sg or 0, ax == "Y" and sg or 0, ax == "Z" and sg or 0) end
			tmax = math.min(tmax, t2)
			if tmin > tmax then return nil end
		end
	end
	if not nrm then return nil end
	return tmin, cf:VectorToWorldSpace(nrm)
end
local WR = {}
Methods.WorldRoot = WR
function WR:Raycast(o, d, params)
	assert(rtype(o) == "Vector3" and rtype(d) == "Vector3", "Raycast: Vector3 expected")
	local best, hit, nrm = 2, nil, nil
	local filt, incl = params and params.FilterDescendantsInstances or {}, params ~= nil and params.FilterType == Enum.RaycastFilterType.Include
	local function allowed(p)
		local inside = false
		for _, f in filt do if f == p or isAnc(f, p) then inside = true break end end
		return inside == incl
	end
	eachDesc(self, function(p)
		if p._i.anc.BasePart and p._c ~= "Terrain" and p.CanQuery and (not params or not params.RespectCanCollide or p.CanCollide) then
			local s = p.Size
			local rel = p._p.CFrame.Position - o
			local reach = d.Magnitude + s.Magnitude
			if rel.Magnitude < reach and allowed(p) then
				local t, n = rayBox(p._p.CFrame, s, o, d)
				if t and t < best then best, hit, nrm = t, p, n end
			end
		end
	end)
	local ter = self:FindFirstChildOfClass("Terrain")
	if ter and ter._hf and allowed(ter) then
		local steps = math.clamp(math.ceil(d.Magnitude / 2), 1, 600)
		for i = 0, steps do
			local t = i / steps
			if t > best then break end
			local p = o + d * t
			local h = ter._hf(p.X, p.Z, params and params.IgnoreWater)
			if h and p.Y <= h then
				if d.Y < 0 and math.abs(d.X) + math.abs(d.Z) < 1e-4 then t = math.clamp((o.Y - h) / -d.Y, 0, 1) end -- отвесный луч считаем точно
				best, hit, nrm = t, ter, Vector3.yAxis
				break
			end
		end
	end
	if not hit then return nil end
	return { Instance = hit, Position = o + d * best, Normal = nrm, Distance = d.Magnitude * best, Material = hit._c == "Terrain" and Enum.Material.Grass or hit.Material }
end
function WR:Spherecast(o, _, d, p) return self:Raycast(o, d, p) end
function WR:GetPartBoundsInRadius(pos, r)
	local out = {}
	eachDesc(self, function(p) if p._i.anc.BasePart and (p._p.CFrame.Position - pos).Magnitude < r + p.Size.Magnitude / 2 then table.insert(out, p) end end)
	return out
end
function WR:GetPartBoundsInBox(cf, size) return self:GetPartBoundsInRadius(cf.Position, size.Magnitude / 2) end
function WR:GetPartsInPart() return {} end
function WR:BulkMoveTo(parts, cfs)
	assert(#parts == #cfs, "BulkMoveTo: разные длины массивов")
	for i, p in parts do p._p.CFrame = cfs[i] end
end
local WS = {}
Methods.Workspace = WS
function WS:GetServerTimeNow() return M.epoch + M.now end
function WS:GetRealPhysicsFPS() return 60 end
Getters.DistributedGameTime = function(self) if self._c == "Workspace" then return true, M.now end return false end
Getters.Terrain = function(self) if self._c == "Workspace" then return true, self:FindFirstChildOfClass("Terrain") end return false end
Getters.Workspace = function(self) if self._c == "DataModel" then return true, self:GetService("Workspace") end return false end

local Te = {}
Methods.Terrain = Te
function Te:Clear() rawset(self, "_top", nil) rawset(self, "_wat", nil) rawset(self, "_vcount", 0) end
function Te:CountCells() return self._vcount or 0 end
local function voxSize(region, res)
	assert(res == 4, "Resolution must be 4")
	local lo, sz = region.CFrame.Position - region.Size / 2, region.Size
	for _, v in { lo.X, lo.Y, lo.Z, sz.X, sz.Y, sz.Z } do assert(math.abs(v / 4 - math.round(v / 4)) < 1e-4, "Region has to be aligned to the grid (use Region3:ExpandToGrid)") end
	local sx, sy, sz2 = math.round(sz.X / 4), math.round(sz.Y / 4), math.round(sz.Z / 4)
	if sx * sy * sz2 > 4194304 then error("Region is too large", 3) end
	return lo, sx, sy, sz2
end
--[[ Рельеф имитация помнит столбами: верх земли и воды (для лучей), число занятых клеток. M.terrainLift — насколько поверхность движка выше расчёта по заполненности,
M.terrainCurve(o) → доля клетки, на которой проходит поверхность при заполненности o (по умолчанию ровно o). M.voxelsOff — не разбирать воксели (чистый замер времени). ]]
local function voxWrite(self, region, res, mats, occ, liq)
	local lo, sx, sy, sz = voxSize(region, res)
	if M.voxelsOff then return end
	local curve = M.terrainCurve or function(o) return o end
	for name, a in { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = liq } do
		assert(#a == sx and #a[1] == sy and #a[1][1] == sz and #a[sx][sy] == sz, `{name}: размеры {#a}x{#a[1]}x{#a[1][1]} != {sx}x{sy}x{sz}`)
	end
	local top, wat = self._top or {}, self._wat or {}
	rawset(self, "_top", top)
	rawset(self, "_wat", wat)
	if not self._hf then rawset(self, "_hf", function(x, z, noWater)
		local k = (x // 4 + 4096) * 8192 + z // 4 + 4096
		local a, b = self._top and self._top[k], self._wat and self._wat[k]
		return if noWater or not b then a elseif a then math.max(a, b) else b
	end) end
	local air, water, n = Enum.Material.Air, Enum.Material.Water, 0
	local lift = M.terrainLift or 0
	local bx, bz = math.round(lo.X / 4) + 4095, math.round(lo.Z / 4) + 4095
	for i = 1, sx do
		local t, w = table.create(sz, false), table.create(sz, false)
		local mi, oi, li = mats[i], occ[i], liq and liq[i]
		for j = 1, sy do
			local mj, oj, lj = mi[j], oi[j], li and li[j]
			local y = lo.Y + (j - 1) * 4 + lift
			for k = 1, sz do
				local m, o = mj[k], oj[k]
				local q = if lj then lj[k] elseif m == water then o else 0
				if not (o >= 0 and o <= 1 and q >= 0 and q <= 1) then error("occupancy вне 0..1") end
				if o > 0 and m ~= air and m ~= water then
					t[k] = y + (if o == 1 then 4 else curve(o) * 4)
					n += 1
				elseif q > 0 then n += 1 end
				if q > 0 then w[k] = y + (if q == 1 then 4 else curve(q) * 4) end
			end
		end
		local base = (bx + i) * 8192 + bz
		for k = 1, sz do top[base + k], wat[base + k] = t[k] or nil, w[k] or nil end
	end
	rawset(self, "_vcount", (self._vcount or 0) + n)
	if M.onVoxels then M.onVoxels(region, mats, occ, liq) end
end
function Te:WriteVoxels(region, res, mats, occ) voxWrite(self, region, res, mats, occ, nil) end
function Te:WriteVoxelChannels(region, res, ch)
	for id in ch do assert(id == "SolidMaterial" or id == "SolidOccupancy" or id == "LiquidOccupancy", "Invalid channel " .. tostring(id)) end
	assert(ch.SolidMaterial and ch.SolidOccupancy and ch.LiquidOccupancy, "имитация ждёт все три канала")
	voxWrite(self, region, res, ch.SolidMaterial, ch.SolidOccupancy, ch.LiquidOccupancy)
end
for _, n in { "FillBlock", "FillBall", "FillCylinder", "FillWedge", "FillRegion" } do Te[n] = function(self) rawset(self, "_vcount", (self._vcount or 0) + 1) end end
function Te:ReplaceMaterial() end
function Te:SetMaterialColor(m, c) assert(rtype(m) == "EnumItem" and rtype(c) == "Color3", "SetMaterialColor: Material, Color3") rawset(self, "_paint", self._paint or {}) self._paint[m.Name] = c end
function Te:GetMaterialColor() return Color3.new(0.5, 0.5, 0.5) end
function Te:WorldToCell(p) return Vector3.new(p.X // 4, p.Y // 4, p.Z // 4) end
Setters.Decoration = nil

local Cam = {}
Methods.Camera = Cam
function Cam:WorldToViewportPoint(p)
	local cf, vp = self.CFrame, self.ViewportSize
	local l = cf:PointToObjectSpace(p)
	local h = math.tan(math.rad(self.FieldOfView) / 2)
	local z = -l.Z
	local x = vp.X / 2 + l.X / (z * h) * vp.Y / 2
	local y = vp.Y / 2 - l.Y / (z * h) * vp.Y / 2
	return Vector3.new(x, y, z), z > 0 and x >= 0 and y >= 0 and x <= vp.X and y <= vp.Y
end
Cam.WorldToScreenPoint = Cam.WorldToViewportPoint
function Cam:ViewportPointToRay(x, y)
	local cf, vp = self.CFrame, self.ViewportSize
	local h = math.tan(math.rad(self.FieldOfView) / 2)
	local d = Vector3.new((x - vp.X / 2) / (vp.Y / 2) * h, -(y - vp.Y / 2) / (vp.Y / 2) * h, -1).Unit
	return roblox.Ray.new(cf.Position, cf:VectorToWorldSpace(d))
end
Cam.ScreenPointToRay = Cam.ViewportPointToRay
function Cam:GetRenderCFrame() return self.CFrame end
function Cam:GetPartsObscuringTarget() return {} end

---------------------------------------------------------------- Humanoid / анимация / эффекты
local Hu = {}
Methods.Humanoid = Hu
function Hu:TakeDamage(d) self.Health -= d end
function Hu:Move(d) self._p.MoveDirection = d end
function Hu:MoveTo(p) self._p.WalkToPoint = p end
function Hu:ChangeState(s) assert(rtype(s) == "EnumItem") end
function Hu:SetStateEnabled() end
function Hu:GetStateEnabled() return true end
function Hu:GetState() return Enum.HumanoidStateType.Running end
function Hu:EquipTool() end
function Hu:UnequipTools() end
function Hu:GetAppliedDescription() return Instance.new("HumanoidDescription") end
function Hu:ApplyDescription() end
Hu.ApplyDescriptionAsync = Hu.ApplyDescription
Hu.ApplyDescriptionReset = Hu.ApplyDescription
function Hu:AddAccessory(a) a.Parent = self._par end
function Hu:GetAccessories() return {} end
function Hu:RemoveAccessories() for _, c in self._par:GetChildren() do if c._c == "Accessory" then c:Destroy() end end end
function Hu:BuildRigFromAttachments() end
Setters.Health = function(self, i, v)
	if i.anc.Humanoid then
		assert(type(v) == "number", "Humanoid.Health: number expected")
		local old = self._p.Health or 100
		v = math.clamp(v, 0, self._p.MaxHealth or 100)
		self._p.Health = v
		if old ~= v then fire(self._sig.HealthChanged, nil, v) fireProp(self, "Health") end
		if v <= 0 and old > 0 and not self._died then rawset(self, "_died", true) fire(self._sig.Died, nil) end
		return true
	end
	return false
end
local TrackMT = {}
TrackMT.__index = TrackMT
TrackMT.__t = "Instance"
for _, n in { "Play", "Stop", "AdjustSpeed", "AdjustWeight", "Destroy", "GetMarkerReachedSignal", "GetTimeOfKeyframe" } do TrackMT[n] = function(self) if n == "GetMarkerReachedSignal" then return newSignal("Marker") end self.IsPlaying = n == "Play" return 0 end end
local An = {}
Methods.Animator = An
function An:LoadAnimation(a) assert(isInst(a) and a._c == "Animation", "LoadAnimation: Animation expected") return setmetatable({ Animation = a, IsPlaying = false, Length = 1, Speed = 1, TimePosition = 0, Looped = false, Priority = Enum.AnimationPriority.Action, WeightCurrent = 1, Stopped = newSignal("Stopped"), Ended = newSignal("Ended"), KeyframeReached = newSignal("KeyframeReached") }, TrackMT) end
function An:GetPlayingAnimationTracks() return {} end
Methods.AnimationController = An
local PE = {}
Methods.ParticleEmitter = PE
--- Где излучатель: положение родителя и его размер (у вложения — nil).
local function fxHome(e)
	local pr = e._par
	if not pr or M.fxLive and not inGame(pr) then return nil end
	if pr._i.anc.Attachment then return pr.WorldCFrame, nil end
	if pr._i.anc.BasePart then return pr._p.CFrame, pr.Size end
	return nil
end
function PE:Emit(n)
	assert(n == nil or type(n) == "number")
	M.emitted = (M.emitted or 0) + (n or 16)
	if M.fxLive then
		local cf, size = fxHome(self)
		self._em = self._em or {}
		if cf then table.insert(self._em, { t = M.now, n = n or 16, cf = cf, size = size }) end
	end
end
function PE:Clear() self._em, self._hist = nil, nil end
Methods.Trail = { Clear = function(self) self._hist = nil end }
--[[ История излучателей и следов: M.recordFx() один раз до создания эффектов — и exportScene покажет вспышки Emit,
шлейфы движущихся излучателей и следы Trail такими, какие они в этот миг. Без неё — только включённые излучатели в установившемся виде. ]]
function M.recordFx() M.fxLive = M.fxLive or {} end
local function fxStep(dt)
	for i = #M.fxLive, 1, -1 do
		local e = M.fxLive[i]
		if e._dead then
			table.remove(M.fxLive, i)
		elseif e._c == "ParticleEmitter" then
			local h = e._hist
			if e.Enabled then
				local cf, size = fxHome(e)
				if cf then
					if not h then h = {} e._hist = h end
					table.insert(h, { t = M.now, n = e.Rate * dt, cf = cf, size = size })
				end
			end
			local old = M.now - e.Lifetime.Max / math.max(e.TimeScale, 0.01)
			while h and h[1] and h[1].t < old do table.remove(h, 1) end
			while e._em and e._em[1] and e._em[1].t < old do table.remove(e._em, 1) end
		else
			local h, a, b = e._hist, e.Attachment0, e.Attachment1
			if e.Enabled and a and b and inGame(a) and inGame(b) then
				if not h then h = {} e._hist = h end
				local p, q, z = a.WorldPosition, b.WorldPosition, h[#h]
				if z and not z.cut and math.max((z.a - p).Magnitude, (z.b - q).Magnitude) < e.MinLength then z.t = if #h > 1 then z.t else M.now
				else table.insert(h, { t = M.now, a = p, b = q }) end
			elseif h and h[#h] then h[#h].cut = true end
			while h and h[1] and h[1].t < M.now - e.Lifetime do table.remove(h, 1) end
		end
	end
end
Methods.Beam = { SetTextureOffset = function() end }
local So = {}
Methods.Sound = So
function So:Play() self._p.Playing = true M.sounds = (M.sounds or 0) + 1 M.lastSound = self._p.SoundId end
function So:Stop() self._p.Playing = false end
function So:Pause() self._p.Playing = false end
function So:Resume() self._p.Playing = true end
Methods.Lighting = {
	GetSunDirection = function() return Vector3.new(0.3, 0.9, 0.2).Unit end,
	GetMoonDirection = function() return Vector3.new(-0.3, 0.9, 0.2).Unit end,
	SetMinutesAfterMidnight = function(self, m) self._p.ClockTime = (m / 60) % 24 end,
	GetMinutesAfterMidnight = function(self) return (self._p.ClockTime or 14) * 60 end,
}
Methods.SoundService = { PlayLocalSound = function(_, s) s:Play() end, SetListener = function() end }

---------------------------------------------------------------- GUI
local GO = {}
Methods.GuiObject = GO
function GO:TweenPosition(p) self.Position = p end
function GO:TweenSize(p) self.Size = p end
local TB = {}
Methods.TextBox = TB
function TB:CaptureFocus() fire(self._sig.Focused, nil) end
function TB:ReleaseFocus(enter) fire(self._sig.FocusLost, nil, enter or false, nil) end
function TB:IsFocused() return false end
Methods.ViewportFrame = {}
Methods.UIDragDetector = {}
Methods.BasePlayerGui = { GetGuiObjectsAtPosition = function() return {} end }
Methods.UIPageLayout = { JumpTo = function() end, Next = function() end }
Methods.ScrollingFrame = {}

---------------------------------------------------------------- сеть
local function deepCopy(v, path, seen)
	local t = rtype(v)
	if t == "table" then
		if seen[v] then error(`цикл в аргументах RemoteEvent ({path})`, 0) end
		seen[v] = true
		local mt = getmetatable(v)
		if mt ~= nil then table.insert(M.warnings, `таблица с метатаблицей отправлена по сети ({path})`) end
		local o = {}
		local n = #v
		local hasNum, hasStr = n > 0, false
		-- { 1, nil, 3 }: в Roblox всё после дыры может потеряться
		for i = 1, n do if v[i] == nil then error(`дыра в массиве на месте {i} из {n} в аргументах RemoteEvent ({path} "{tostring(v[1])}")`, 0) end end
		for k, x in v do
			local tk = type(k)
			if tk == "string" then hasStr = true
			elseif tk == "number" then
				if k < 1 or k > n or k % 1 ~= 0 then error(`разреженный массив/нечисловой ключ {k} в аргументах RemoteEvent ({path})`, 0) end
			else error(`ключ типа {tk} в аргументах RemoteEvent ({path})`, 0) end
			o[k] = deepCopy(x, path .. "." .. tostring(k), seen)
		end
		if hasNum and hasStr then error(`смешанная таблица в аргументах RemoteEvent ({path})`, 0) end
		seen[v] = nil
		return o
	elseif t == "function" or t == "thread" then error(`нельзя отправить {t} по сети ({path})`, 0) end
	if t == "number" then M.stats.bytes += 9 elseif t == "string" then M.stats.bytes += #v + 2 elseif t == "buffer" then M.stats.bytes += buffer.len(v) else M.stats.bytes += 12 end
	return v
end
local function pack(name, ...)
	local a = table.pack(...)
	M.stats.remote += 1
	for i = 1, a.n do a[i] = deepCopy(a[i], name, {}) end
	return a
end
M.lossy = 0
for _, cls in { "RemoteEvent", "UnreliableRemoteEvent" } do
	local R = {}
	Methods[cls] = R
	function R:FireServer(...)
		assert(current and current.player, "FireServer can only be called from the client")
		local p, a = current.player, pack(self._n, ...)
		task.delay(M.latency, function()
			if p._dead then return end
			fire(self._sig.OnServerEvent, function(x) return x == M.server end, p, table.unpack(a, 1, a.n))
		end)
	end
	function R:FireClient(p, ...)
		assert(current == nil or not current.player, "FireClient can only be called from the server")
		assert(isInst(p) and p._c == "Player", "FireClient: player argument must be a Player object")
		local a = pack(self._n, ...)
		task.delay(M.latency, function() fire(self._sig.OnClientEvent, function(x) return x and x.player == p end, table.unpack(a, 1, a.n)) end)
	end
	function R:FireAllClients(...)
		assert(current == nil or not current.player, "FireAllClients can only be called from the server")
		local a = pack(self._n, ...)
		task.delay(M.latency, function() fire(self._sig.OnClientEvent, function(x) return x and x.player ~= nil end, table.unpack(a, 1, a.n)) end)
	end
end
local RF = {}
Methods.RemoteFunction = RF
function RF:InvokeServer(...)
	assert(current and current.player, "InvokeServer can only be called from the client")
	local p, a, co = current.player, pack(self._n, ...), coroutine.running()
	local result
	task.delay(M.latency, function()
		local cb = self._cb.OnServerInvoke
		spawnIn(M.server, function()
			local r = if cb then table.pack(pcall(cb, p, table.unpack(a, 1, a.n))) else { false, "OnServerInvoke не задан", n = 2 }
			if r[1] then
				local ok, packed = pcall(pack, self._n, table.unpack(r, 2, r.n))
				if ok then result = packed else result = { err = packed } end
			else result = { err = r[2] } report(coroutine.running(), `{self._n}: {tostring(r[2])}`) end
			task.delay(M.latency, function() resume(co) end)
		end)
	end)
	coroutine.yield()
	if result.err then error(result.err, 2) end
	return table.unpack(result, 1, result.n)
end
Methods.BindableEvent = { Fire = function(self, ...) fire(self._sig.Event, nil, ...) end }
Methods.BindableFunction = { Invoke = function(self, ...) return self._cb.OnInvoke(...) end }

---------------------------------------------------------------- сервисы
local game = newRaw("DataModel")
M.game = game
rawset(game, "_n", "Game")
local DM = {}
Methods.DataModel = DM
Methods.ServiceProvider = {}
function DM:GetService(name)
	local s = rawChild(self, name)
	if s and s._c == name then return s end
	for _, c in self._ch do if c._c == name then return c end end
	local i = classInfo(name)
	if not i then error(`'{name}' is not a valid Service name`, 2) end
	s = newRaw(name)
	rawset(s, "_par", self)
	table.insert(self._ch, s)
	rawset(s, "_ix", #self._ch)
	self._idx = nil
	return s
end
DM.FindService = DM.GetService
function DM:IsLoaded() return true end
M.closing = {}
function DM:BindToClose(f) table.insert(M.closing, { f = f, x = current }) end
methodCache.DataModel = nil
rawset(game, "_m", methodsFor("DataModel"))
local function svc(n) return game:GetService(n) end

local Rs = {}
Methods.RunService = Rs
function Rs:IsServer() return not (current and current.player) end
function Rs:IsClient() return current ~= nil and current.player ~= nil end
function Rs:IsStudio() return M.studio ~= false end
function Rs:IsRunning() return not M.edit end -- M.edit — режим правки Studio
function Rs:IsRunMode() return false end
function Rs:IsEdit() return M.edit == true end
local binds = {}
function Rs:BindToRenderStep(n, prio, f) assert(type(prio) == "number") table.insert(binds, { n = n, p = prio, f = f, x = current }) table.sort(binds, function(a, b) return a.p < b.p end) end
function Rs:UnbindFromRenderStep(n) for i = #binds, 1, -1 do if binds[i].n == n and binds[i].x == current then table.remove(binds, i) end end end

local Pl = {}
Methods.Players = Pl
function Pl:GetPlayers() local o = {} for _, c in self._ch do if c._c == "Player" then table.insert(o, c) end end return o end
function Pl:GetPlayerByUserId(id) for _, c in self._ch do if c._c == "Player" and c.UserId == id then return c end end return nil end
function Pl:GetPlayerFromCharacter(ch) for _, c in self._ch do if c._c == "Player" and c._p.Character == ch then return c end end return nil end
function Pl:GetNameFromUserIdAsync(id) return "User" .. id end
function Pl:GetUserIdFromNameAsync(n) for _, c in self:GetPlayers() do if c.Name == n then return c.UserId end end error("User not found") end
function Pl:GetUserThumbnailAsync() return "rbxasset://textures/ui/GuiImagePlaceholder.png", true end
function Pl:CreateHumanoidModelFromDescriptionAsync() return M.makeRig("Dummy") end
Pl.CreateHumanoidModelFromDescription = Pl.CreateHumanoidModelFromDescriptionAsync
function Pl:CreateHumanoidModelFromUserIdAsync() return M.makeRig("Dummy") end
function Pl:GetHumanoidDescriptionFromUserIdAsync() return Instance.new("HumanoidDescription") end
local P1 = {}
Methods.Player = P1
function P1:Kick(msg) self._kicked = msg M.removePlayer(self) end
function P1:GetMouse() if not self._mouse then rawset(self, "_mouse", newRaw("PlayerMouse")) end return self._mouse end
function P1:IsFriendsWithAsync() return false end
P1.IsFriendsWith = P1.IsFriendsWithAsync
function P1:GetRankInGroupAsync() return 0 end
P1.GetRankInGroup = P1.GetRankInGroupAsync
function P1:IsInGroupAsync() return false end
P1.IsInGroup = P1.IsInGroupAsync
function P1:RequestStreamAroundAsync() end
function P1:GetNetworkPing() return M.latency end
function P1:GetJoinData() return {} end
function P1:DistanceFromCharacter(p) local c = self.Character local r = c and c:FindFirstChild("HumanoidRootPart") return r and (r.Position - p).Magnitude or 0 end
function P1:LoadCharacterAsync()
	local old = self._p.Character
	if isInst(old) and not old._dead then fire(self._sig.CharacterRemoving, nil, old) old:Destroy() end
	local rig = M.makeRig(self._n)
	self._p.Character = rig
	rig.Parent = svc("Workspace")
	fire(self._sig.CharacterAdded, nil, rig)
	fireProp(self, "Character")
	fire(self._sig.CharacterAppearanceLoaded, nil, rig)
end
P1.LoadCharacter = P1.LoadCharacterAsync

local Tw = {}
Methods.TweenService = Tw
local TI = {}
TI.__index = TI
TI.__t = "TweenInfo"
local TweenInfo = { new = function(t, style, dir, rep, rev, delay) return setmetatable({ Time = t or 1, EasingStyle = style or Enum.EasingStyle.Quad, EasingDirection = dir or Enum.EasingDirection.Out, RepeatCount = rep or 0, Reverses = rev or false, DelayTime = delay or 0 }, TI) end }
local function lerp(a, b, t)
	local ty = rtype(a)
	if ty == "number" then return a + (b - a) * t end
	if ty == "UDim" then return UDim.new(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t) end
	if ty == "Rect" or ty == "boolean" or ty == "string" or ty == "EnumItem" then return t >= 1 and b or a end
	local ok, r = pcall(function() return a:Lerp(b, t) end)
	return ok and r or b
end
local activeTweens = {}
function Tw:Create(inst, info, goals)
	assert(isInst(inst), "TweenService:Create — Instance expected")
	assert(rtype(info) == "TweenInfo", "TweenService:Create — TweenInfo expected")
	for k, v in goals do
		local p = inst._i.props[k]
		if not p then error(`TweenService:Create no property named '{k}' for object '{inst._n}' ({inst._c})`, 2) end
		coerce(inst, k, p, v)
	end
	local tw = newRaw("Tween")
	rawset(tw, "_t", { inst = inst, info = info, goals = goals })
	return tw
end
function Tw:GetValue(a, style, dir)
	if dir == Enum.EasingDirection.In then return a * a elseif dir == Enum.EasingDirection.InOut then return a * a * (3 - 2 * a) end
	return 1 - (1 - a) * (1 - a)
end
local TwM = {}
Methods.TweenBase = TwM
function TwM:Play()
	local t = self._t
	t.start = M.now + t.info.DelayTime
	t.from = {}
	for k in t.goals do t.from[k] = t.inst[k] end
	t.on = true
	t.self = self
	activeTweens[self] = t
end
function TwM:Cancel() if self._t.on then self._t.on = false activeTweens[self] = nil fire(self._sig.Completed, nil, Enum.PlaybackState.Cancelled) end end
function TwM:Pause() self._t.on = false activeTweens[self] = nil end
local function stepTweens()
	for tw, t in table.clone(activeTweens) do
		if t.on and M.now >= t.start then
			if t.inst._dead then activeTweens[tw] = nil continue end
			local inf = t.info
			local e = inf.Time <= 0 and 1 or (M.now - t.start) / inf.Time
			local done = false
			if inf.RepeatCount < 0 then e = e % (inf.Reverses and 2 or 1) if e > 1 then e = 2 - e end
			elseif e >= (inf.RepeatCount + 1) * (inf.Reverses and 2 or 1) then e = inf.Reverses and 0 or 1 done = true
			else e = e % (inf.Reverses and 2 or 1) if e > 1 then e = 2 - e end end
			local a = Tw:GetValue(math.clamp(e, 0, 1), inf.EasingStyle, inf.EasingDirection)
			if done then a = inf.Reverses and 0 or 1 end
			for k, g in t.goals do local ok, er = pcall(function() t.inst[k] = lerp(t.from[k], g, a) end) if not ok then table.insert(M.errors, "tween: " .. tostring(er)) end end
			if done then t.on = false activeTweens[tw] = nil fire(tw._sig.Completed, nil, Enum.PlaybackState.Completed) end
		end
	end
end

local Co = {}
Methods.CollectionService = Co
function Co:GetTagged(t) local o = {} for d in tagIndex[t] or {} do table.insert(o, d) end table.sort(o, function(a, b) return a._id < b._id end) return o end
function Co:AddTag(i, t) i:AddTag(t) end
function Co:RemoveTag(i, t) i:RemoveTag(t) end
function Co:HasTag(i, t) return i:HasTag(t) end
function Co:GetTags(i) return i:GetTags() end
function Co:GetInstanceAddedSignal(t) tagSignals["+" .. t] = tagSignals["+" .. t] or newSignal("tag+" .. t) return tagSignals["+" .. t] end
function Co:GetInstanceRemovedSignal(t) tagSignals["-" .. t] = tagSignals["-" .. t] or newSignal("tag-" .. t) return tagSignals["-" .. t] end

Methods.Debris = { AddItem = function(_, i, t) assert(isInst(i), "Debris:AddItem — Instance expected") task.delay(t or 10, function() if not i._dead then i:Destroy() end end) end }
local function jsonable(v, path, seen)
	local t = rtype(v)
	if t == "table" then
		if seen[v] then error(`JSON: цикл ({path})`, 0) end
		seen[v] = true
		local n, cnt, str = #v, 0, false
		for k, x in v do cnt += 1 if type(k) == "string" then str = true elseif type(k) ~= "number" then error(`JSON: ключ {type(k)} ({path})`, 0) end jsonable(x, path .. "." .. tostring(k), seen) end
		if n > 0 and str then error(`JSON: смешанная таблица ({path})`, 0) end
		if n == 0 and cnt > 0 and not str then error(`JSON: разреженный массив ({path})`, 0) end
		if n > 0 and cnt ~= n then error(`JSON: массив с дырами ({path})`, 0) end
		seen[v] = nil
	elseif t ~= "string" and t ~= "number" and t ~= "boolean" and t ~= "nil" and t ~= "buffer" then error(`JSON: тип {t} не сохраняется ({path})`, 0)
	elseif t == "number" and (v ~= v or v == math.huge or v == -math.huge) then error(`JSON: NaN/inf ({path})`, 0) end
end
M.jsonable = jsonable
local Ht = {}
Methods.HttpService = Ht
function Ht:JSONEncode(v) jsonable(v, "root", {}) return serde.encode("json", v) end
function Ht:JSONDecode(s) return serde.decode("json", s) end
local guidN = 0
function Ht:GenerateGUID(br)
	guidN += 1
	local s = string.format("%08X-%04X-%04X-%04X-%012X", guidN * 2654435 % 4294967296, guidN % 65536, 0x4000, 0x8000, guidN)
	return br == false and s or "{" .. s .. "}"
end
function Ht:UrlEncode(s) return s end
Methods.GuiService = { IsTenFootInterface = function() return false end, GetGuiInset = function() return Vector2.new(0, 36), Vector2.zero end, AddSelectionParent = function() end, CloseInspectMenu = function() end }
Methods.StarterGui = { SetCore = function() end, GetCore = function() return true end, SetCoreGuiEnabled = function(_, t, b) assert(rtype(t) == "EnumItem" and type(b) == "boolean") end, GetCoreGuiEnabled = function() return true end }
Methods.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() end }
-- M.lostAssets[id] = true — файл «удалён»
M.lostAssets = {}
Methods.ContentProvider = {
	PreloadAsync = function(_, list, cb)
		for _, o in if cb then list else {} do
			for _, k in { "SoundId", "MeshId", "TextureID", "Texture" } do
				local ok, id = pcall(function() return o[k] end)
				if ok and type(id) == "string" and id ~= "" then cb(id, if M.lostAssets[id] then Enum.AssetFetchStatus.Failure else Enum.AssetFetchStatus.Success) end
			end
		end
	end,
	GetAssetFetchStatus = function() return Enum.AssetFetchStatus.Success end,
}
Methods.LocalizationService = { GetCountryRegionForPlayerAsync = function() return "US" end }
Methods.PolicyService = { GetPolicyInfoForPlayerAsync = function() return { ArePaidRandomItemsRestricted = true } end }
Methods.MarketplaceService = { UserOwnsGamePassAsync = function() return false end, PromptGamePassPurchase = function() end, PromptProductPurchase = function() end, GetProductInfoAsync = function() return {} end, GetProductInfo = function() return {} end }
Methods.BadgeService = { AwardBadgeAsync = function() return true end, AwardBadge = function() return true end, UserHasBadgeAsync = function() return false end }
Methods.PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end, IsCollisionGroupRegistered = function() return true end, GetRegisteredCollisionGroups = function() return {} end }
Methods.TeleportService = { TeleportAsync = function() end, SetTeleportGui = function() end, GetLocalPlayerTeleportData = function() return nil end }
Methods.VRService = {}
Methods.SocialService = { PromptGameInvite = function() end, CanSendGameInviteAsync = function() return true end }
Methods.AnalyticsService = {}
for _, n in { "LogOnboardingFunnelStepEvent", "LogCustomEvent", "LogEconomyEvent", "LogProgressionEvent", "LogFunnelStepEvent" } do Methods.AnalyticsService[n] = function() end end
Methods.TextChatService = { DisplayBubble = function() end }
Methods.TextChannel = { DisplaySystemMessage = function(_, m) assert(type(m) == "string") M.lastChat = m return nil end, SendAsync = function() end, AddUserAsync = function() return nil, true end }
Methods.AssetService = {
	CreateEditableImage = function(_, o) if M.noEditable then error("EditableImage недоступен") end local e = newRaw("EditableImage") rawset(e, "_size", o and o.Size or Vector2.new(512, 512)) return e end,
	CreateMeshPartAsync = function() return Instance.new("MeshPart") end,
}
Methods.EditableImage = {
	-- _px — все пиксели картинки (RGBA построчно), частичная запись копируется в своё место
	WritePixelsBuffer = function(self, pos, size, buf)
		assert(buffer.len(buf) == size.X * size.Y * 4, "WritePixelsBuffer: размер буфера")
		local w, h = self._size.X, self._size.Y
		assert(pos.X >= 0 and pos.Y >= 0 and pos.X + size.X <= w and pos.Y + size.Y <= h, "WritePixelsBuffer: область вне картинки")
		local px = self._px
		if not px then px = buffer.create(w * h * 4) rawset(self, "_px", px) end
		for y = 0, size.Y - 1 do buffer.copy(px, ((pos.Y + y) * w + pos.X) * 4, buf, y * size.X * 4, size.X * 4) end
		rawset(self, "_rev", (self._rev or 0) + 1)
	end,
	Destroy = function() end, DrawImage = function() end, DrawRectangle = function() end, DrawCircle = function() end, DrawLine = function() end }
local TxF = {}
TxF.__index = TxF
function TxF:GetNonChatStringForBroadcastAsync() return self.s end
TxF.GetChatForUserAsync = TxF.GetNonChatStringForBroadcastAsync
TxF.GetNonChatStringForUserAsync = TxF.GetNonChatStringForBroadcastAsync
Methods.TextService = {
	GetTextSize = function(_, text, size, font, frame) assert(type(text) == "string" and type(size) == "number" and rtype(frame) == "Vector2") return M.layout and M.layout.measure(text, size, roblox.Font.fromEnum(font), frame.X) or Vector2.new(#text * size * 0.5, size) end,
	GetTextBoundsAsync = function(_, p) return M.layout and M.layout.measure(p.Text, p.Size, p.Font, p.Width) or Vector2.new(#p.Text * p.Size * 0.5, p.Size) end,
	FilterStringAsync = function(_, s) return setmetatable({ s = (string.gsub(s, "[Bb]adword", "#######")) }, TxF) end,
}
local Ui = {}
Methods.UserInputService = Ui
function Ui:IsKeyDown(k) return current and current.keys and current.keys[k.Name] == true or false end
function Ui:GetMouseLocation() return current and current.mouse or Vector2.new(640, 360) end
function Ui:GetMouseDelta() return Vector2.zero end
function Ui:IsMouseButtonPressed(b) return current and current.keys and current.keys[b.Name] == true or false end
function Ui:GetConnectedGamepads() return {} end
function Ui:GetGamepadConnected() return false end
function Ui:GetStringForKeyCode(k) return k.Name end
function Ui:GetLastInputType() return Enum.UserInputType.MouseMovement end
function Ui:GetFocusedTextBox() return nil end
Getters.KeyboardEnabled = function(self) if self._c == "UserInputService" then return true, not M.mobile end return false end
Getters.MouseEnabled = Getters.KeyboardEnabled
Getters.TouchEnabled = function(self) if self._c == "UserInputService" then return true, M.mobile == true end return false end
Getters.PreferredInput = function(self) if self._c == "UserInputService" then return true, M.mobile and Enum.PreferredInput.Touch or Enum.PreferredInput.KeyboardAndMouse end return false end
Methods.ContextActionService = {
	BindAction = function(_, name, f, _, ...) current.actions = current.actions or {} current.actions[name] = { f = f, keys = { ... } } end,
	BindActionAtPriority = function(_, name, f, _, _, ...) current.actions = current.actions or {} current.actions[name] = { f = f, keys = { ... } } end,
	UnbindAction = function(_, name) if current.actions then current.actions[name] = nil end end,
	SetTitle = function() end, SetImage = function() end, SetPosition = function() end, GetButton = function() return nil end,
}
Methods.PathfindingService = { CreatePath = function() return { ComputeAsync = function() end, GetWaypoints = function() return {} end, Status = Enum.PathStatus.NoPath } end }
Methods.LogService = { GetLogHistory = function() return {} end }
Methods.ProximityPrompt = { InputHoldBegin = function() end, InputHoldEnd = function() end }
Methods.Stats = { GetTotalMemoryUsageMb = function() return 100 end }

-- DataStore
local DsMT = {}
DsMT.__index = DsMT
DsMT.__t = "Instance"
M.dsCalls = 0
local function dsYield()
	M.dsCalls += 1
	task.wait(0.05)
	if M.datastoreFail then error("DataStore: 502 (имитация сбоя)", 0) end
end
local function dsKey(self, k)
	assert(type(k) == "string" and #k > 0 and #k <= 50, `DataStore: недопустимый ключ "{tostring(k)}"`)
	return k
end
function DsMT:GetAsync(k) dsYield() local v = self.d[dsKey(self, k)] if v == nil then return nil end return serde.decode("json", v).v end
function DsMT:SetAsync(k, v) dsYield() jsonable(v, k, {}) local s = serde.encode("json", { v = v }) if #s > 4194304 then error("DataStore: значение больше 4 МБ", 0) end self.d[dsKey(self, k)] = s M.lastSaveBytes = #s end
function DsMT:RemoveAsync(k) dsYield() self.d[dsKey(self, k)] = nil end
function DsMT:UpdateAsync(k, f)
	dsYield()
	local old = self.d[dsKey(self, k)]
	local nv = f(old and serde.decode("json", old).v or nil, nil)
	if nv == nil then return nil end
	jsonable(nv, k, {})
	self.d[k] = serde.encode("json", { v = nv })
	M.lastSaveBytes = #self.d[k]
	return serde.decode("json", self.d[k]).v
end
function DsMT:IncrementAsync(k, n) return self:UpdateAsync(k, function(o) return (o or 0) + (n or 1) end) end
function DsMT:GetSortedAsync(asc, size)
	dsYield()
	local list = {}
	for k, s in self.d do local v = serde.decode("json", s).v assert(type(v) == "number" and v % 1 == 0, "OrderedDataStore: только целые числа") table.insert(list, { key = k, value = v }) end
	table.sort(list, function(a, b) if asc then return a.value < b.value end return a.value > b.value end)
	while #list > size do table.remove(list) end
	return { GetCurrentPage = function() return list end, IsFinished = true, AdvanceToNextPageAsync = function() end }
end
local function store(name, ordered)
	local key = (ordered and "o:" or "") .. name
	M.datastore[key] = M.datastore[key] or {}
	return setmetatable({ d = M.datastore[key], ordered = ordered }, DsMT)
end
Methods.DataStoreService = {
	GetDataStore = function(_, n) assert(type(n) == "string") return store(n) end,
	GetOrderedDataStore = function(_, n) return store(n, true) end,
	GetGlobalDataStore = function() return store("global") end,
	GetRequestBudgetForRequestType = function() return 100 end,
}
local topics = {}
Methods.MessagingService = {
	PublishAsync = function(_, t, m) jsonable(m, t, {}) for _, s in topics[t] or {} do task.delay(0.1, function() spawnIn(s.x, s.f, { Data = m, Sent = M.epoch + M.now }) end) end end,
	SubscribeAsync = function(_, t, f) topics[t] = topics[t] or {} table.insert(topics[t], { f = f, x = current }) return setmetatable({ Connected = true }, ConnMT) end,
}
Methods.MemoryStoreService = { GetSortedMap = function() return { SetAsync = function() return true end, GetAsync = function() return nil end, GetRangeAsync = function() return {} end, RemoveAsync = function() end, UpdateAsync = function() end } end }

---------------------------------------------------------------- прочие глобалы
local RandomMT = {}
RandomMT.__index = RandomMT
RandomMT.__t = "Random"
local function rnext(self) -- xorshift32
	local x = self.s
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.s = x
	return x / 4294967296
end
function RandomMT:NextNumber(a, b) local r = rnext(self) if a then return a + (b - a) * r end return r end
function RandomMT:NextInteger(a, b) assert(a <= b, "NextInteger: min > max") return a + math.floor(rnext(self) * (b - a + 1)) end
function RandomMT:NextUnitVector() local z, t = rnext(self) * 2 - 1, rnext(self) * math.pi * 2 local r = math.sqrt(1 - z * z) return Vector3.new(r * math.cos(t), z, r * math.sin(t)) end
function RandomMT:Shuffle(t) for i = #t, 2, -1 do local j = self:NextInteger(1, i) t[i], t[j] = t[j], t[i] end end
function RandomMT:Clone() return setmetatable({ s = self.s }, RandomMT) end
local rseed = 12345
local Random = { new = function(seed) rseed += 7919 local s = bit32.band(math.floor((seed or rseed) * 2654435761 % 4294967296), 0xFFFFFFFF) if s == 0 then s = 1 end local r = setmetatable({ s = s }, RandomMT) rnext(r) rnext(r) return r end }
M.Random = Random
local function rparams(t) return { new = function() return setmetatable({ FilterDescendantsInstances = {}, FilterType = Enum.RaycastFilterType.Exclude, IgnoreWater = false, RespectCanCollide = false, CollisionGroup = "Default", BruteForceAllSlow = false, MaxParts = 0, AddToFilter = function(self, x) if isInst(x) then table.insert(self.FilterDescendantsInstances, x) else for _, y in x do table.insert(self.FilterDescendantsInstances, y) end end end }, { __t = t }) end } end
local DateTime = { now = function() return { UnixTimestamp = math.floor(M.epoch + M.now), UnixTimestampMillis = (M.epoch + M.now) * 1000, ToUniversalTime = function() return os.date("!*t", math.floor(M.epoch + M.now)) end, FormatUniversalTime = function() return "" end } end, fromUnixTimestamp = function(t) return { UnixTimestamp = t, ToUniversalTime = function() return os.date("!*t", math.floor(t)) end } end }

local P2 = { __t = "Path2DControlPoint", __eq = function(a, b) return a.Position == b.Position and a.LeftTangent == b.LeftTangent and a.RightTangent == b.RightTangent end }
local Path2DControlPoint = { new = function(p, l, r) return setmetatable({ Position = p or UDim2.new(), LeftTangent = l or UDim2.new(), RightTangent = r or UDim2.new() }, P2) end }
local function makeEnv(ctx)
	local env = {
		game = game, Game = game, workspace = svc("Workspace"), Workspace = svc("Workspace"), Instance = Instance, Enum = Enum,
		Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame, UDim2 = UDim2, UDim = UDim, Color3 = Color3, BrickColor = roblox.BrickColor, NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		Rect = roblox.Rect, Ray = roblox.Ray, Region3 = roblox.Region3, PhysicalProperties = roblox.PhysicalProperties, Font = roblox.Font, Faces = roblox.Faces, Axes = roblox.Axes,
		Vector3int16 = roblox.Vector3int16, Region3int16 = roblox.Region3int16, Vector2int16 = roblox.Vector2int16, Content = { fromObject = function(o) return { _obj = o } end, fromUri = roblox.Content and roblox.Content.fromUri, fromAssetId = roblox.Content and roblox.Content.fromAssetId, none = roblox.Content and roblox.Content.none },
		Path2DControlPoint = Path2DControlPoint, TweenInfo = TweenInfo, RaycastParams = rparams("RaycastParams"), OverlapParams = rparams("OverlapParams"), Random = Random, DateTime = DateTime,
		task = task, wait = function() error("wait() устарел — используй task.wait()", 2) end, spawn = function() error("spawn() устарел", 2) end, delay = function() error("delay() устарел", 2) end,
		typeof = rtype, type = function(v) if isInst(v) then return "userdata" end return type(v) end, tick = function() return M.epoch + M.now end, time = function() return M.now end, elapsedTime = function() return M.now end,
		print = function(...) if not M.quiet then print(`[{ctx.name}]`, ...) end end,
		warn = function(...) local t = { ... } for i, v in t do t[i] = tostring(v) end local s = table.concat(t, " ") table.insert(M.warnings, `[{ctx.name}] {s}`) if not M.quiet then print("[WARN]", s) end end,
		os = { clock = function() return if M.realClock then os.clock() else M.now + (os.clock() % 1) * 1e-6 end, -- M.realClock — настоящее время процессора (проверка бюджета кадра)
			time = function(t) if t then return os.time(t) end return math.floor(M.epoch + M.now) end, date = function(f, t) return os.date(f, t or math.floor(M.epoch + M.now)) end, difftime = function(a, b) return a - b end },
		error = error, assert = assert, pcall = pcall, xpcall = xpcall, select = select, pairs = pairs, ipairs = ipairs, next = next, rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
		setmetatable = setmetatable, getmetatable = getmetatable, tostring = tostring, tonumber = tonumber, unpack = table.unpack, newproxy = newproxy, gcinfo = gcinfo, collectgarbage = function() return 0 end,
		math = math, table = table, string = string, bit32 = bit32, buffer = buffer, utf8 = utf8, vector = vector, debug = setmetatable({ profilebegin = function() end, profileend = function() end, setmemorycategory = function() end, resetmemorycategory = function() end }, { __index = debug }),
		settings = function() return newRaw("RenderSettings") end, UserSettings = function() return { GetService = function() return newRaw("UserGameSettings") end } end,
		shared = ctx.shared, _VERSION = "Luau",
	}
	env.coroutine = setmetatable({
		create = function(f) local co = coroutine.create(f) ctxOf[co] = current return co end,
		wrap = function(f)
			local co = coroutine.create(f)
			ctxOf[co] = current
			return function(...) local r = table.pack(coroutine.resume(co, ...)) if not r[1] then error(r[2], 2) end return table.unpack(r, 2, r.n) end
		end,
	}, { __index = coroutine })
	env._G = {}
	return env
end

local function loadSource(ctx, scr)
	local src = scr._src
	if src == nil then error("нет исходника: " .. fullName(scr)) end
	local env = setmetatable({ script = scr, require = function(m) return M.require(ctx, m) end }, { __index = ctx.env })
	return luau.load(src, { debugName = fullName(scr), environment = env, injectGlobals = false })
end
function M.require(ctx, mod)
	if type(mod) == "string" or type(mod) == "number" then error("require по id/строке не поддержан: " .. tostring(mod), 2) end
	assert(isInst(mod) and mod._c == "ModuleScript", "Attempted to call require with invalid argument(s).")
	local c = ctx.modules[mod]
	if c then
		if c.loading then error("циклический require: " .. fullName(mod), 2) end
		if c.err then error("Requested module experienced an error while loading: " .. c.err, 2) end
		return c.value
	end
	c = { loading = true }
	ctx.modules[mod] = c
	local fn = loadSource(ctx, mod)
	local ok, r = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
	c.loading = false
	if not ok then c.err = r error(r, 0) end
	if r == nil then error("Module code did not return exactly one value: " .. fullName(mod), 2) end
	c.value = r
	return r
end
function M.newContext(name, player)
	local ctx = { name = name, player = player, modules = {}, shared = {}, keys = {}, mouse = Vector2.new(640, 360) }
	ctx.env = makeEnv(ctx)
	M.contexts[name] = ctx
	return ctx
end
function M.runScript(ctx, scr)
	local fn = loadSource(ctx, scr)
	return spawnIn(ctx, fn)
end
function M.exec(ctx, f, ...) -- выполнить функцию в контексте и дождаться
	local done, res, failed = false, nil, nil
	spawnIn(ctx, function(...)
		local r = table.pack(xpcall(f, function(e) return tostring(e) .. "\n" .. debug.traceback() end, ...))
		if r[1] then res = table.pack(table.unpack(r, 2, r.n)) else failed = r[2] end
		done = true
	end, ...)
	local guard = 0
	while not done do M.step(FRAME) guard += 1 if guard > 60 * 120 then error("M.exec: таймаут") end end
	if failed then error(failed, 0) end
	return table.unpack(res, 1, res.n)
end
M.server = M.newContext("server")
--- Кусок кода с окружением Roblox (сценарии картинок).
function M.loadChunk(src, name, ctx)
	return luau.load(src, { debugName = name, environment = setmetatable({ require = function(m) return M.require(ctx, m) end }, { __index = ctx.env }), injectGlobals = false })()
end

---------------------------------------------------------------- загрузка проекта Rojo
-- что переносить из родного экземпляра: TextureContent и подобные — второе лицо TextureID, их значение пришло бы устаревшим после смены TextureID
local carry = {}
local function carried(cls, props)
	local list = carry[cls]
	if list then return list end
	list = {}
	for k, p in props do
		local twin = p[2] == "Content" and string.match(k, "^(.+)Content$")
		if k ~= "Parent" and k ~= "Name" and k ~= "ClassName" and not string.find(p[3], "d", 1, true) and not (twin and (props[twin] or props[twin .. "Id"] or props[twin .. "ID"])) then table.insert(list, { k, p }) end
	end
	carry[cls] = list
	return list
end
local function readProp(n, k) return n[k] end
local function convert(nat) -- native Lune Instance -> имитация
	local map = {}
	local refs = {}
	local function cv(n)
		local cls = n.ClassName
		if not classInfo(cls) then return nil end
		local o = newRaw(cls)
		rawset(o, "_n", n.Name)
		map[n] = o
		for _, e in carried(cls, o._i.props) do
			if e.no then continue end
			local k, p = e[1], e[2]
			local ok, v = pcall(readProp, n, k)
			if not ok then e.no = true -- Lune не знает такого свойства у класса: больше не спрашиваем
			elseif v ~= nil then
				if p[1] == "C" then table.insert(refs, { o, k, v })
				elseif typeof(v) == "Content" then o._p[k] = v
				elseif v ~= defaultOf(cls, k, p) or k == "Size" or k == "CFrame" then o._p[k] = v end
			end
		end
		if o._i.anc.BasePart and not o._p.CFrame then o._p.CFrame = CFrame.new() end
		pcall(function() for k, v in n:GetAttributes() do o._attr[k] = v end end)
		pcall(function() for _, t in n:GetTags() do o._tags[t] = true end end)
		if o._i.anc.LuaSourceContainer then pcall(function() rawset(o, "_src", n.Source) end) end
		for _, c in n:GetChildren() do local cc = cv(c) if cc then rawset(cc, "_par", o) table.insert(o._ch, cc) rawset(cc, "_ix", #o._ch) end end
		return o
	end
	local r = cv(nat)
	for _, x in refs do if map[x[3]] then x[1]._p[x[2]] = map[x[3]] end end
	if r then eachDesc(r, function(d) if d._c == "WeldConstraint" and d._p.Part0 and d._p.Part1 then rawset(d, "_weld", d._p.Part0._p.CFrame:ToObjectSpace(d._p.Part1._p.CFrame)) end end) end
	return r
end
M.convert = convert
local function attach(o, parent)
	rawset(o, "_par", parent) table.insert(parent._ch, o) rawset(o, "_ix", #parent._ch) parent._idx = nil
	if inGame(parent) then -- метки загруженного тоже видны CollectionService
		local function put(d) for t in d._tags do tagIndex[t] = tagIndex[t] or {} tagIndex[t][d] = true end end
		put(o)
		eachDesc(o, put)
	end
end
function M.loadModel(path, parent)
	local out = {}
	for _, r in roblox.deserializeModel(fs.readFile(path)) do local o = convert(r) if o then table.insert(out, o) if parent then attach(o, parent) end end end
	return out
end
local function loadPath(path, name)
	if fs.isDir(path) then
		local o
		for _, ini in { { "init.luau", "ModuleScript" }, { "init.server.luau", "Script" }, { "init.client.luau", "LocalScript" } } do
			if fs.isFile(path .. "/" .. ini[1]) then o = newRaw(ini[2]) rawset(o, "_src", fs.readFile(path .. "/" .. ini[1])) break end
		end
		o = o or newRaw("Folder")
		rawset(o, "_n", name or string.match(path, "([^/]+)$"))
		local names = fs.readDir(path)
		table.sort(names)
		for _, f in names do
			if not string.find(f, "^init%.") and not string.find(f, "%.meta%.json$") and not string.find(f, "^%.") then
				local c = loadPath(path .. "/" .. f, nil)
				if c then attach(c, o) end
			end
		end
		return o
	end
	local file = string.match(path, "([^/]+)$")
	local base, kind
	if string.find(file, "%.server%.luau$") then base, kind = string.gsub(file, "%.server%.luau$", ""), "Script"
	elseif string.find(file, "%.client%.luau$") then base, kind = string.gsub(file, "%.client%.luau$", ""), "LocalScript"
	elseif string.find(file, "%.luau$") then base, kind = string.gsub(file, "%.luau$", ""), "ModuleScript"
	elseif string.find(file, "%.rbxm$") then
		local list = M.loadModel(path)
		local o = list[1]
		rawset(o, "_n", name or (string.gsub(file, "%.rbxm$", "")))
		return o
	else return nil end
	local o = newRaw(kind)
	rawset(o, "_n", name or base)
	rawset(o, "_src", fs.readFile(path))
	return o
end
function M.loadProject(file, root)
	root = root or "."
	local proj = serde.decode("json", fs.readFile(root .. "/" .. file))
	local function walk(node, inst)
		for k, v in node["$properties"] or {} do
			local p = inst._i.props[k]
			if p then
				if p[1] == "E" and type(v) == "string" then v = Enum[p[2]][v] elseif p[2] == "Color3" and type(v) == "table" then v = Color3.new(v[1], v[2], v[3]) end
				if not string.find(p[3], "[xr]") then inst[k] = v end
			end
		end
		for name, child in node do
			if string.sub(name, 1, 1) ~= "$" and not (name == "World" and inst ~= game and not M.withWorld) then -- запечённые постройки грузим только по просьбе (M.withWorld)
				local c
				if inst == game then c = svc(child["$className"] or name)
				elseif rawChild(inst, name) then c = rawChild(inst, name)
				elseif child["$path"] then
					c = loadPath(root .. "/" .. child["$path"], name)
					if c then attach(c, inst) end
				else
					c = newRaw(child["$className"] or (API.classes[name] and name) or "Folder")
					rawset(c, "_n", name)
					attach(c, inst)
				end
				if c then walk(child, c) end
			end
		end
	end
	walk(proj.tree, game)
	if not M.withGround then rawChild(game, "Workspace"):SetAttribute("NoGround", true) end -- проверкам и картинкам рельеф и постройки не нужны; M.withGround включает
end

---------------------------------------------------------------- мир и игроки
local ws = svc("Workspace")
do
	local t = newRaw("Terrain")
	t._p.CFrame = CFrame.new()
	attach(t, ws)
	local cam = newRaw("Camera")
	cam._p.CFrame = CFrame.new(0, 20, 40)
	attach(cam, ws)
	ws._p.CurrentCamera = cam
end
local sp = svc("StarterPlayer")
for _, n in { "StarterPlayerScripts", "StarterCharacterScripts" } do if not sp:FindFirstChild(n) then attach(newRaw(n), sp) end end

M.rigPath = "tools/sim/r15.rbxm"
local rigTemplate
function M.makeRig(name)
	if not rigTemplate then
		local ok, r = pcall(function() return M.loadModel(M.rigPath)[1] end)
		if not ok then error("нет рига R15: " .. tostring(r)) end
		rigTemplate = r
		local hrp = rigTemplate:FindFirstChild("HumanoidRootPart")
		rigTemplate._p.PrimaryPart = hrp
		local hum = rigTemplate:FindFirstChildOfClass("Humanoid")
		hum._p.RigType = Enum.HumanoidRigType.R15
		if not hum:FindFirstChildOfClass("Animator") then attach(newRaw("Animator"), hum) end
	end
	local c = rigTemplate:Clone()
	rawset(c, "_n", name)
	return c
end

function M.addPlayer(name, userId, opts)
	opts = opts or {}
	local plrs = svc("Players")
	local p = newRaw("Player")
	rawset(p, "_n", name)
	p._p.UserId = userId
	p._p.DisplayName = opts.display or name
	p._p.LocaleId = opts.locale or "ru-ru"
	p._p.AccountAge = 100
	for _, n in { "PlayerGui", "PlayerScripts", "Backpack" } do local x = newRaw(n) rawset(x, "_n", n) attach(x, p) end
	local ctx = M.newContext(name, p)
	ctx.player = p
	rawset(p, "_ctx", ctx)
	attach(p, plrs)
	fire(plrs._sig.PlayerAdded, nil, p)
	if opts.client ~= false then
		local ps = p:FindFirstChild("PlayerScripts")
		for _, s in svc("ReplicatedFirst"):GetDescendants() do if s._c == "LocalScript" then M.runScript(ctx, s) end end
		for _, s in svc("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):GetChildren() do
			local c = s:Clone()
			local function srcs(a, b) if a._src then rawset(b, "_src", a._src) end for i, k in a._ch do srcs(k, b._ch[i]) end end
			srcs(s, c)
			c.Parent = ps
		end
		for _, s in ps:GetDescendants() do if s._c == "LocalScript" then M.runScript(ctx, s) end end
	end
	return p, ctx
end
function M.removePlayer(p)
	local plrs = svc("Players")
	fire(plrs._sig.PlayerRemoving, nil, p)
	local ch = p._p.Character
	if isInst(ch) and not ch._dead then fire(p._sig.CharacterRemoving, nil, ch) ch:Destroy() end
	for i = #binds, 1, -1 do if binds[i].x == p._ctx then table.remove(binds, i) end end
	for _, n in { "Heartbeat", "RenderStepped", "Stepped", "PreRender", "PreAnimation", "PreSimulation", "PostSimulation" } do
		local s = svc("RunService")._sig[n]
		if s then for _, c in s._c do if c._x == p._ctx then c.Connected = false end end end
	end
	p:Destroy()
end
function M.startServer()
	pcall(M.makeRig, "preload") -- чтение файлов в Lune уступает поток, поэтому риг загружаем заранее, вне планировщика
	for _, s in svc("ServerScriptService"):GetDescendants() do if s._c == "Script" then M.runScript(M.server, s) end end
end
function M.shutdown()
	local left = 0
	for _, c in M.closing do left += 1 spawnIn(c.x, function() c.f() left -= 1 end) end
	local t0 = M.now
	while left > 0 and M.now - t0 < 30 do M.step(FRAME) end
	return left == 0
end

---------------------------------------------------------------- шаг симуляции
local rs = svc("RunService")
M.sigDefer = require("@lune/process").env.SIGNALS ~= "immediate"
local function phase(name: string, ...)
	local sig = rs._sig[name]
	if not sig then return end
	sig._now = true
	fire(sig, nil, ...)
	if M.sigDefer then runDeferred() end
end
function M.step(dt)
	dt = dt or FRAME
	M.now += dt
	while timers[1] and timers[1].at <= M.now do
		local e = pop()
		if not cancelled[e.co] and coroutine.status(e.co) == "suspended" then
			if e.args[1] == "__wait" then resume(e.co) else resume(e.co, table.unpack(e.args, 1, e.args.n)) end
		end
	end
	runDeferred()
	for _, b in table.clone(binds) do spawnIn(b.x, b.f, dt) end
	phase("PreRender", dt)
	phase("RenderStepped", dt)
	phase("PreAnimation", dt)
	phase("PreSimulation", dt)
	phase("Stepped", M.now, dt)
	phase("PostSimulation", dt)
	stepTweens()
	M.layout.flush()
	phase("Heartbeat", dt)
	runDeferred()
	if M.fxLive then fxStep(dt) end
end
function M.run(seconds, dt)
	local n = math.ceil(seconds / (dt or FRAME))
	for _ = 1, n do M.step(dt) end
end
function M.key(ctx, key, down)
	local k = Enum.KeyCode[key]
	ctx.keys[key] = down or nil
	local io = newRaw("InputObject")
	io._p.KeyCode = k
	io._p.UserInputType = Enum.UserInputType.Keyboard
	io._p.UserInputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End
	local uis = svc("UserInputService")
	fire(down and uis._sig.InputBegan or uis._sig.InputEnded, function(x) return x == ctx end, io, false)
	for name, a in ctx.actions or {} do for _, kk in a.keys do if kk == k then spawnIn(ctx, a.f, name, io._p.UserInputState, io) end end end
end
-- M.mouse, M.click, M.drag, M.type — в layout.luau

---------------------------------------------------------------- экспорт
--- имитация -> родной экземпляр Lune (для записи .rbxm)
function M.toNative(o)
	local map, refs = {}, {}
	local function cv(x)
		local ok, n = pcall(roblox.Instance.new, x._c)
		if not ok then return nil end
		n.Name = x._n
		map[x] = n
		for k, v in x._p do
			if v ~= NONE then
				if isInst(v) then table.insert(refs, { n, k, v }) else pcall(function() n[k] = v end) end
			end
		end
		for k, v in x._attr do pcall(function() n:SetAttribute(k, v) end) end
		for t in x._tags do pcall(function() n:AddTag(t) end) end
		for _, c in x._ch do local cc = cv(c) if cc then cc.Parent = n end end
		return n
	end
	local r = cv(o)
	for _, x in refs do if map[x[3]] then pcall(function() x[1][x[2]] = map[x[3]] end) end end
	return r
end

local function digits(s) return s and string.match(tostring(s), "(%d+)%D*$") or nil end
--- список деталей для рендера картинки
-- Частицы, лучи и следы в том виде, как они есть сейчас (формат — для tools/preview/viewer.html).
local fx = {}
local function seqAt(s, q, u) -- значение NumberSequence в q, u — случайное −1..1 для разброса
	local k = s.Keypoints
	for i = 2, #k do
		if q <= k[i].Time or i == #k then
			local a, b = k[i - 1], k[i]
			local f = if b.Time > a.Time then math.clamp((q - a.Time) / (b.Time - a.Time), 0, 1) else 1
			return a.Value + (b.Value - a.Value) * f + (u or 0) * (a.Envelope + (b.Envelope - a.Envelope) * f)
		end
	end
	return k[1].Value
end
local function colAt(s, q)
	local k = s.Keypoints
	for i = 2, #k do
		if q <= k[i].Time or i == #k then
			local a, b = k[i - 1], k[i]
			return a.Value:Lerp(b.Value, if b.Time > a.Time then math.clamp((q - a.Time) / (b.Time - a.Time), 0, 1) else 1)
		end
	end
	return k[1].Value
end
local function texUrl(t)
	t = tostring(t or "")
	local n = string.match(t, "textures/particles/([%w_]+)")
	if n then return `/preview/ptx/{n}.png` end
	n = string.match(t, "^rbxasset://textures/(.+)$")
	if n then return "/rbx/content-textures2/" .. n end
	n = digits(t)
	return n and "/textures/" .. n or ""
end
local FACE = { Top = Vector3.yAxis, Bottom = -Vector3.yAxis, Front = -Vector3.zAxis, Back = Vector3.zAxis, Right = Vector3.xAxis, Left = -Vector3.xAxis }
function fx.ParticleEmitter(e, sprites, _, opts)
	local rng = Random.new(e._id)
	local function rnd(a, b) return a + (b - a) * rng:NextNumber() end
	local tex, face, cap, now = texUrl(e.Texture), e.Orientation.Name, opts.maxParticles or 14, M.now
	local dir0, life, drag = FACE[e.EmissionDirection.Name], e.Lifetime, e.Drag * 0.6931
	local shape, inn, surf = e.Shape.Name, e.ShapeInOut.Name, e.ShapeStyle.Name == "Surface"
	local function one(t0, cf, size)
		local L, u1, u2, sp = rnd(life.Min, life.Max), rnd(-1, 1), rnd(-1, 1), rnd(e.Speed.Min, e.Speed.Max)
		local ax, az, r1, r2, r3v, rot, spin = rnd(-1, 1) * e.SpreadAngle.X, rnd(-1, 1) * e.SpreadAngle.Y, rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rnd(e.Rotation.Min, e.Rotation.Max), rnd(e.RotSpeed.Min, e.RotSpeed.Max)
		local t = (now - t0) * e.TimeScale
		if t < 0 or t >= L then return end
		local q = t / L
		local at, dir = Vector3.zero, dir0
		if size then
			local h = size / 2
			if shape == "Box" then
				at = Vector3.new(r1 * 2 - 1, r2 * 2 - 1, r3v * 2 - 1)
				if surf then at = at * (Vector3.one - dir0:Abs()) + dir0 end
			else
				local an, k = r1 * 2 * math.pi, if surf then 1 else r2 ^ (if shape == "Sphere" then 1 / 3 else 0.5)
				if shape == "Sphere" then
					local y = r3v * 2 - 1
					local c = math.sqrt(1 - y * y)
					dir = Vector3.new(math.cos(an) * c, y, math.sin(an) * c)
					at = dir * k
				elseif shape == "Cylinder" then
					dir = Vector3.new(math.cos(an), 0, math.sin(an))
					at = dir * k + Vector3.yAxis * (r3v * 2 - 1)
				else at = Vector3.new(math.cos(an) * k, 0, math.sin(an) * k) end
				if inn == "Inward" or inn == "InAndOut" and u1 > 0 then dir = -dir end
			end
			at *= h
		end
		-- разброс — поворот вокруг осей, поперечных направлению
		local side = if math.abs(dir.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		local w = dir:Cross(side).Unit
		dir = CFrame.fromAxisAngle(side, math.rad(ax)) * CFrame.fromAxisAngle(w, math.rad(az)) * dir
		if e.LockedToPart then cf = fxHome(e) or cf end
		local v, acc = cf:VectorToWorldSpace(dir) * sp, e.Acceleration
		local p, vel = cf * at, v
		if drag > 0.001 then
			local k = (1 - math.exp(-drag * t)) / drag
			p += v * k + acc * ((t - k) / drag)
			vel = v * math.exp(-drag * t) + acc * k
		else
			p += v * t + acc * (t * t / 2)
			vel = v + acc * t
		end
		local s, c = math.max(seqAt(e.Size, q, u1), 0), colAt(e.Color, q)
		local a, sq = 1 - math.clamp(seqAt(e.Transparency, q, u2), 0, 1), 2 ^ seqAt(e.Squash, q, u1)
		if s < 0.01 or a < 0.004 then return end
		table.insert(sprites, { tex = tex, face = face, v = {
			p.X, p.Y, p.Z, s / sq, s * sq, math.rad(rot + spin * t), c.R, c.G, c.B, a, e.LightEmission, e.Brightness, e.LightInfluence, vel.X, vel.Y, vel.Z, e.ZOffset } })
	end
	for _, b in e._em or {} do for _ = 1, b.n do one(b.t, b.cf, b.size) end end
	if M.fxLive then
		local sum, last = 0, nil
		for _, b in e._hist or {} do
			sum += b.n
			while sum >= 1 do
				sum -= 1
				one(b.t - (if last then (b.t - last.t) * sum / math.max(b.n, 1) else 0), if last then last.cf:Lerp(b.cf, 1 - math.min(1, sum / math.max(b.n, 1))) else b.cf, b.size)
			end
			last = b
		end
	elseif e.Enabled then
		local cf, size = fxHome(e)
		if cf then for _ = 1, math.clamp(math.floor(e.Rate * (life.Min + life.Max) / 2 + 0.5), 1, cap) do one(now - rng:NextNumber() * life.Max, cf, size) end end
	end
end
local function put(l, ...) for i = 1, select("#", ...) do local x = select(i, ...) table.insert(l, math.round(x * 1000) / 1000) end end
function fx.Beam(b, _, ribbons)
	local a0, a1 = b.Attachment0, b.Attachment1
	if not b.Enabled or not a0 or not a1 or M.fxLive and not (inGame(a0) and inGame(a1)) then return end
	local c0, c1 = a0.WorldCFrame, a1.WorldCFrame
	local p0, p3 = c0.Position, c1.Position
	local p1, p2 = p0 + c0.RightVector * b.CurveSize0, p3 - c1.RightVector * b.CurveSize1
	local n, v, len, last = math.max(b.Segments, 1), {}, 0, p0
	local stretch, off = b.TextureMode.Name == "Stretch", M.now * b.TextureSpeed
	for i = 0, n do
		local t = i / n
		local s = 1 - t
		local p = p0 * (s * s * s) + p1 * (3 * s * s * t) + p2 * (3 * s * t * t) + p3 * (t * t * t)
		len += (p - last).Magnitude
		last = p
		local c, w = colAt(b.Color, t), c0.ZVector:Lerp(c1.ZVector, t)
		put(v, p.X, p.Y, p.Z, w.X, w.Y, w.Z, b.Width0 + (b.Width1 - b.Width0) * t, c.R, c.G, c.B, 1 - seqAt(b.Transparency, t), (if stretch then t * b.TextureLength else len / b.TextureLength) - off)
	end
	table.insert(ribbons, { v = v, face = b.FaceCamera, le = b.LightEmission, br = b.Brightness, li = b.LightInfluence, z = b.ZOffset, tex = texUrl(b.Texture) })
end
function fx.Trail(e, _, ribbons)
	local h = e._hist
	if not h or #h < 2 then return end
	local v = {}
	local function flush()
		if #v > 24 then table.insert(ribbons, { v = v, face = e.FaceCamera, le = e.LightEmission, br = e.Brightness, li = e.LightInfluence, z = 0, tex = texUrl(e.Texture) }) end
		v = {}
	end
	for i, k in h do
		local q = math.clamp((M.now - k.t) / e.Lifetime, 0, 1)
		local c, d, m = colAt(e.Color, q), k.b - k.a, (k.a + k.b) / 2
		put(v, m.X, m.Y, m.Z, d.X, d.Y, d.Z, d.Magnitude * seqAt(e.WidthScale, q), c.R, c.G, c.B, 1 - seqAt(e.Transparency, q), 1 - (i - 1) / (#h - 1))
		if k.cut then flush() end
	end
	flush()
end
--- Снимок сцены: детали, огни, частицы (sprites), ленты (ribbons).
function M.exportScene(root, opts)
	opts = opts or {}
	local parts, lights, sprites, ribbons = {}, {}, {}, {}
	local function r3(v) return { math.round(v.X * 1000) / 1000, math.round(v.Y * 1000) / 1000, math.round(v.Z * 1000) / 1000 } end
	local function visit(p)
		if p._i.anc.BasePart and p._c ~= "Terrain" and p.Transparency < 0.98 then
			local cf, size, c = p._p.CFrame, p.Size, p.Color
			local e = { cf = { cf:GetComponents() }, size = r3(size), color = { c.R, c.G, c.B }, mat = p.Material.Name, tr = p.Transparency, shape = "Block" }
			if p._c == "MeshPart" then
				e.mesh = digits(p._p.MeshId)
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				e.tex = digits(p._p.TextureID)
				if sa then e.tex = digits(sa._p.ColorMap) or e.tex e.alpha = sa.AlphaMode.Name if sa._p.Color then e.tint = { sa.Color.R, sa.Color.G, sa.Color.B } end end
				if p._p.DoubleSided then e.ds = true end
			else
				if p._c == "WedgePart" then e.shape = "Wedge" elseif p._c == "CornerWedgePart" then e.shape = "CornerWedge" elseif p._c == "Part" then e.shape = p.Shape.Name end
				if e.shape == "Ball" then local m = math.min(size.X, size.Y, size.Z) e.size = { m, m, m } end
				if e.shape == "Cylinder" then local m = math.min(size.Y, size.Z) e.size = { size.X, m, m } end
				local sm = p:FindFirstChildOfClass("SpecialMesh")
				if sm then
					local mt = sm.MeshType.Name
					local sc = sm.Scale
					if mt == "FileMesh" then
						local bs = M.meshSize and M.meshSize(digits(sm._p.MeshId))
						if bs then
							e.mesh = digits(sm._p.MeshId)
							e.tex = digits(sm._p.TextureId)
							e.size = { bs[1] * sc.X, bs[2] * sc.Y, bs[3] * sc.Z }
							local vc = sm.VertexColor
							e.tint = { vc.X, vc.Y, vc.Z }
							local bc = M.meshCenter and M.meshCenter(digits(sm._p.MeshId)) or { 0, 0, 0 }
							local off = sm.Offset
							cf = cf * CFrame.new(off.X + bc[1] * sc.X, off.Y + bc[2] * sc.Y, off.Z + bc[3] * sc.Z)
							e.cf = { cf:GetComponents() }
						end
					elseif mt == "Sphere" then e.shape = "Ball" e.size = { size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z }
					elseif mt == "Cylinder" then e.shape = "Cylinder" e.size = { size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z }
					elseif mt == "Wedge" then e.shape = "Wedge" e.size = { size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z }
					else e.size = { size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z } end
				end
			end
			table.insert(parts, e)
		elseif p._i.anc.Light and p.Enabled and p._par then
			local pr = p._par
			local pos = pr._i.anc.Attachment and pr.WorldPosition or (pr._i.anc.BasePart and pr.Position)
			if pos then table.insert(lights, { pos = r3(pos), color = { p.Color.R, p.Color.G, p.Color.B }, range = p.Range, brightness = p.Brightness }) end
		elseif opts.particles ~= false and p._par and (p._c == "ParticleEmitter" or p._c == "Beam" or p._c == "Trail") then fx[p._c](p, sprites, ribbons, opts)
		end
		for _, c in p._ch do visit(c) end
	end
	visit(root)
	return { parts = parts, lights = lights, sprites = sprites, ribbons = ribbons }
end

M.layout = require("./layout")(M, { Getters = Getters, Setters = Setters, Methods = Methods, methodCache = methodCache, classInfo = classInfo, defaultOf = function(c, k, p) return defaultOf(c, k, p) end, fireProp = fireProp, svc = svc, current = function() return current end })
-- ввод и вызовы проверок — тоже точки, где движок раздаёт отложенные события
if M.sigDefer then
	for _, name in { "exec", "click", "key", "mouse", "wheel", "touch" } do
		local f = M[name]
		if f then
			M[name] = function(...)
				local r = table.pack(f(...))
				runDeferred()
				return table.unpack(r, 1, r.n)
			end
		end
	end
end

return M
