--!nonstrict
--[[ Время и расписание. Clock.now — секунды сервера (совпадает с workspace:GetServerTimeNow у клиентов).
Clock.after(с, fn) — отложенный вызов, Clock.every(с, fn(dt)) — периодический. Всё исполняется в одном Heartbeat, ошибки не роняют цикл. ]]
local RunService = game:GetService("RunService")
local Clock = { now = workspace:GetServerTimeNow(), dt = 0 }

local queue = {} -- двоичная куча {t, fn}
local function push(e)
	local i = #queue + 1
	queue[i] = e
	while i > 1 do
		local p = i // 2
		if queue[p][1] <= queue[i][1] then break end
		queue[p], queue[i] = queue[i], queue[p]
		i = p
	end
end
local function pop()
	local n = #queue
	local top = queue[1]
	queue[1] = queue[n]
	queue[n] = nil
	n -= 1
	local i = 1
	while true do
		local l, r, m = i * 2, i * 2 + 1, i
		if l <= n and queue[l][1] < queue[m][1] then m = l end
		if r <= n and queue[r][1] < queue[m][1] then m = r end
		if m == i then break end
		queue[m], queue[i] = queue[i], queue[m]
		i = m
	end
	return top
end
local errs = {}
local function guard(e)
	local s = tostring(e) .. "\n" .. debug.traceback()
	local k = tostring(e)
	if not errs[k] or Clock.now - errs[k] > 10 then
		errs[k] = Clock.now
		warn("[Clock] " .. s)
	end
end
Clock.guard = guard

function Clock.after(sec: number, fn)
	local e = { Clock.now + sec, fn }
	push(e)
	return e
end
function Clock.cancel(e) if e then e[2] = nil end end

local loops = {}
function Clock.every(sec: number, fn, phase: number?)
	local e = { sec = sec, fn = fn, acc = phase or 0 }
	table.insert(loops, e)
	return function()
		local i = table.find(loops, e)
		if i then table.remove(loops, i) end
	end
end

function Clock.start()
	RunService.Heartbeat:Connect(function(dt)
		Clock.now = workspace:GetServerTimeNow()
		Clock.dt = dt
		while queue[1] and queue[1][1] <= Clock.now do
			local e = pop()
			if e[2] then xpcall(e[2], guard) end
		end
		for _, l in table.clone(loops) do
			l.acc += dt
			if l.acc >= l.sec then
				local d = l.acc
				l.acc = if l.sec <= 0 then 0 else math.min(l.acc - l.sec, l.sec)
				xpcall(l.fn, guard, d)
			end
		end
	end)
end
return Clock
