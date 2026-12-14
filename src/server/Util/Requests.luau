--!strict
-- Solicitudes con Aceptar y Rechazar (documento maestro: "Solicitudes con
-- botones"). El servidor pregunta a un jugador y espera su respuesta.
--
--   Requests.Ask(player, "HOUSE_KEY_OFFER", { name = "Max" }, function(accepted)
--       ...
--   end)
--
-- El cliente (RequestController) dibuja la tarjeta y contesta con el
-- RemoteEvent RespondRequest. Si no contesta en Timeout segundos o se va
-- del juego, cuenta como Rechazar.

local Players = game:GetService("Players")

local Net = require(script.Parent.Net)

local Requests = {}

local TIMEOUT = 25

type Pending = { player: Player, callback: (boolean) -> (), done: boolean }

local pending: { [number]: Pending } = {}
local nextId = 0

local function finish(id: number, accepted: boolean)
	local entry = pending[id]
	if not entry or entry.done then
		return
	end
	entry.done = true
	pending[id] = nil
	local ok, err = pcall(entry.callback, accepted)
	if not ok then
		warn(`[Requests] Error al responder la solicitud {id}: {err}`)
	end
end

function Requests.Ask(player: Player, key: string, args: { [string]: any }?, callback: (boolean) -> ())
	nextId += 1
	local id = nextId
	pending[id] = { player = player, callback = callback, done = false }
	Net.Fire(player, "PromptRequest", id, key, args or {}, TIMEOUT)
	task.delay(TIMEOUT + 2, function()
		finish(id, false)
	end)
	return id
end

Net.On("RespondRequest", function(player: Player, id: any, accepted: any)
	local entry = type(id) == "number" and pending[id] or nil
	if entry and entry.player == player then
		finish(id, accepted == true)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	for id, entry in pending do
		if entry.player == player then
			finish(id, false)
		end
	end
end)

return Requests
