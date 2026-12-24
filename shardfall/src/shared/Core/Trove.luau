--!nonstrict
-- Сборщик мусора: складываем сюда экземпляры, соединения, функции и потоки, потом чистим одной командой.
local Trove = {}
Trove.__index = Trove

function Trove.new()
	return setmetatable({ _items = {} }, Trove)
end

function Trove:add(x, method: string?)
	table.insert(self._items, { x, method })
	return x
end

function Trove:connect(signal, fn)
	return self:add(signal:Connect(fn), "Disconnect")
end

function Trove:extend()
	return self:add(Trove.new(), "clean")
end

function Trove:clean()
	local items = self._items
	self._items = {}
	for i = #items, 1, -1 do
		local x, m = items[i][1], items[i][2]
		if m then x[m](x)
		elseif typeof(x) == "Instance" then x:Destroy()
		elseif typeof(x) == "RBXScriptConnection" then x:Disconnect()
		elseif type(x) == "function" then x()
		elseif type(x) == "thread" then pcall(task.cancel, x)
		elseif type(x) == "table" then
			if x.clean then x:clean() elseif x.Destroy then x:Destroy() elseif x.Disconnect then x:Disconnect() end
		end
	end
end
Trove.Destroy = Trove.clean

return Trove
