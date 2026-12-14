--!strict
-- DoorController: cambia el texto del aviso [E] de cada puerta de casa
-- según quién la ve (los cambios del cliente son solo para este jugador):
--   casa libre (se vende)                                -> "Ver casa" (abre el menú de casas)
--   puede usarla (dueño, llave o está adentro)           -> "Abrir puerta" / "Cerrar puerta"
--   no puede y está cerrada                              -> "Tocar la puerta"
--   no puede y está abierta                              -> sin aviso
--   puerta de un solo rol (SoloRol) y no es ese rol      -> sin aviso
-- El servidor (DoorService) vuelve a revisar todo al pulsar [E].

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared.Tags)
local Strings = require(Shared.Strings)
local DoorRules = require(Shared.DoorRules)

local DoorController = {}

local UPDATE_EVERY = 0.2
local NEAR = 40 -- solo se revisan las puertas a menos de esta distancia

local function refresh(door: Instance, position: Vector3?)
	local aviso = door:FindFirstChild("Aviso")
	local prompt = aviso and aviso:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		return
	end
	local player = Players.LocalPlayer
	local open = DoorRules.IsOpen(door)
	local text: string
	local enabled = true
	local roleId = DoorRules.RoleIdOf(player)
	if DoorRules.IsForSale(door) then
		-- Casa libre: [E] abre el menú de casas (HouseController).
		text = Strings.Get("HOUSE_PROMPT_SEE")
	elseif DoorRules.OnlyRole(door) and not DoorRules.CanUse(door, player.UserId, position, roleId) then
		text = prompt.ActionText
		enabled = false
	elseif DoorRules.CanUse(door, player.UserId, position, roleId) then
		-- compuerta del canal (atributo Compuerta): sube y baja
		if door:GetAttribute("Compuerta") == true then
			text = Strings.Get(if open then "GATE_CLOSE" else "GATE_OPEN")
		else
			text = Strings.Get(if open then "DOOR_CLOSE" else "DOOR_OPEN")
		end
	elseif not open then
		text = Strings.Get("DOOR_KNOCK")
	else
		text = prompt.ActionText
		enabled = false
	end
	if prompt.ActionText ~= text then
		prompt.ActionText = text
	end
	if prompt.Enabled ~= enabled then
		prompt.Enabled = enabled
	end
end

function DoorController.Start()
	local player = Players.LocalPlayer
	local function onAdded(door: Instance)
		door:GetAttributeChangedSignal("Abierta"):Connect(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			refresh(door, if root and root:IsA("BasePart") then root.Position else nil)
		end)
		refresh(door, nil)
	end
	for _, door in CollectionService:GetTagged(Tags.HouseDoor) do
		onAdded(door)
	end
	CollectionService:GetInstanceAddedSignal(Tags.HouseDoor):Connect(onAdded)

	while true do
		task.wait(UPDATE_EVERY)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			for _, door in CollectionService:GetTagged(Tags.HouseDoor) do
				local aviso = door:FindFirstChild("Aviso")
				if aviso and aviso:IsA("BasePart") and (aviso.Position - root.Position).Magnitude < NEAR then
					refresh(door, root.Position)
				end
			end
		end
	end
end

return DoorController
