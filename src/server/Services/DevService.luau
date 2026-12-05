--!strict
-- DevService: comandos de prueba que SOLO funcionan en Roblox Studio.
-- En un servidor publicado no hace nada.
--
-- Escribe en el chat mientras pruebas:
--   /cacao 100    suma 100 cacao
--   /cacao -30    gasta 30 cacao (falla si no alcanza)
--   /estado       imprime en la consola tu cacao y el estado del servidor

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameState = require(Shared.GameState)
local DataService = require(script.Parent.DataService)

local DevService = {}

local function onChatted(player: Player, message: string)
	local amountText = string.match(message, "^/cacao%s+(%-?%d+)$")
	if amountText then
		local amount = tonumber(amountText) :: number
		local ok = if amount >= 0
			then DataService.AddCacao(player, amount, "Prueba")
			else DataService.SpendCacao(player, -amount, "Prueba")
		print(`[Dev] /cacao {amount} para {player.Name}: {if ok then "ok" else "falló"}; total {DataService.GetCacao(player)}`)
		return
	end

	if message == "/estado" then
		print(
			`[Dev] {player.Name}: cacao {DataService.GetCacao(player)} | salario {GameState.Get("Wage")}`
				.. ` | tributo {GameState.Get("Tax")} | precios x{GameState.Get("PriceIndex")}`
				.. ` | emperador {GameState.Get("EmperorUserId")}`
		)
	end
end

function DevService.Start()
	if not RunService:IsStudio() then
		return
	end
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			onChatted(player, message)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	print("[Dev] Comandos de prueba activos: /cacao <n>, /estado")
end

return DevService
