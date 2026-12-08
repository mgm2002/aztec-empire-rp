--!strict
-- NotifyController: escucha los avisos del servidor (RemoteEvent Notify)
-- y los muestra arriba en la pantalla con el HUD. Los cambios de cacao los
-- dibuja el propio HudController junto al contador.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local HudController = require(script.Parent.HudController)

local NotifyController = {}

function NotifyController.Start()
	Remotes.Get("Notify").OnClientEvent:Connect(function(key: string, args: { [string]: any }?)
		if type(key) ~= "string" then
			return
		end
		HudController.ShowToast(Strings.Get(key, args))
	end)
end

return NotifyController
