--!strict
-- Простой сигнал: обработчики вызываются в отдельных потоках, ошибка одного не ломает остальных.
local Signal = {}
Signal.__index = Signal

export type Connection = { Connected: boolean, Disconnect: (self: Connection) -> () }
export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Once: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	Wait: (self: Signal) -> ...any,
	Clear: (self: Signal) -> (),
	_list: { any },
}

function Signal.new(): Signal
	return (setmetatable({ _list = {} }, Signal) :: any) :: Signal
end

function Signal.Connect(self: any, fn)
	local c: any = { Connected = true, fn = fn }
	function c.Disconnect(_)
		if not c.Connected then return end
		c.Connected = false
		local i = table.find(self._list, c)
		if i then
			self._list = table.clone(self._list)
			table.remove(self._list, table.find(self._list, c))
		end
	end
	self._list = table.clone(self._list)
	table.insert(self._list, c)
	return c
end

function Signal.Once(self: any, fn)
	local c: any
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end

function Signal.Fire(self: any, ...)
	for _, c in self._list do
		if c.Connected then task.spawn(c.fn, ...) end
	end
end

function Signal.Wait(self: any)
	local co = coroutine.running()
	self:Once(function(...) task.spawn(co, ...) end)
	return coroutine.yield()
end

function Signal.Clear(self: any)
	for _, c in self._list do c.Connected = false end
	self._list = {}
end

return Signal
