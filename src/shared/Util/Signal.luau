-- Señal simple para que los servicios avisen eventos entre sí.
-- local s = Signal.new(); s:Connect(function(a, b) end); s:Fire(1, 2)

local Signal = {}
Signal.__index = Signal

export type Connection = { Disconnect: (self: Connection) -> () }

function Signal.new()
	return setmetatable({ _handlers = {} :: { [number]: (...any) -> () } }, Signal)
end

function Signal:Connect(handler: (...any) -> ()): Connection
	table.insert(self._handlers, handler)
	local handlers = self._handlers
	return {
		Disconnect = function(_: any)
			local index = table.find(handlers, handler)
			if index then
				table.remove(handlers, index)
			end
		end,
	} :: any
end

function Signal:Fire(...: any)
	for _, handler in table.clone(self._handlers) do
		task.spawn(handler, ...)
	end
end

function Signal:Wait(): ...any
	local thread = coroutine.running()
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

return Signal
