--!strict
-- MapService: publica dónde está cada jugador para el mapa (MapController).
--
-- Con StreamingEnabled el cliente no recibe los personajes que están lejos,
-- así que el servidor copia la posición de cada uno al atributo MapaPos del
-- Player (los Player siempre llegan a todos) cada Config.Map.PositionSeconds,
-- solo si se movió más de Config.Map.MinMove studs. Sin personaje, MapaPos
-- se borra y el punto no se dibuja.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local MapService = {}

local ATTRIBUTE = "MapaPos"

local function publish(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		if player:GetAttribute(ATTRIBUTE) ~= nil then
			player:SetAttribute(ATTRIBUTE, nil)
		end
		return
	end
	local position = root.Position
	local last = player:GetAttribute(ATTRIBUTE)
	if typeof(last) == "Vector3" and (last - position).Magnitude < Config.Map.MinMove then
		return
	end
	-- Redondeado: basta para el mapa y manda menos datos.
	player:SetAttribute(ATTRIBUTE, Vector3.new(math.round(position.X), math.round(position.Y), math.round(position.Z)))
end

function MapService.Start()
	while true do
		for _, player in Players:GetPlayers() do
			publish(player)
		end
		task.wait(Config.Map.PositionSeconds)
	end
end

return MapService
