--!strict
-- NotifyController: escucha los avisos del servidor (RemoteEvent Notify)
-- y los cambios de cacao del jugador. Por ahora solo los escribe en la
-- consola; la pieza E (HUD) los mostrará en pantalla.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)

local NotifyController = {}

function NotifyController.Start()
	local player = Players.LocalPlayer

	Remotes.Get("Notify").OnClientEvent:Connect(function(key: string, args: { [string]: any }?)
		print(`[Aviso] {Strings.Get(key, args)}`)
	end)

	local last = player:GetAttribute("Cacao")
	player:GetAttributeChangedSignal("Cacao"):Connect(function()
		local now = player:GetAttribute("Cacao") :: number
		if type(last) == "number" and now ~= last then
			local key = if now > last then "CACAO_GAINED" else "CACAO_SPENT"
			print(`[Cacao] {Strings.Get(key, { amount = math.abs(now - last) })} (total {now})`)
		end
		last = now
	end)
end

return NotifyController
