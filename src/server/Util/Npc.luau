--!strict
-- Npc: personajes quietos del mapa (capataz, señor de la ciudadanía...).
--
-- Npc.Spawn(spot, name, displayName, torsoColor?) pone un personaje R15
-- anclado, de pie sobre la pieza y mirando hacia su LookVector. No choca ni
-- estorba a los rayos. displayName puede ser un texto o un Strings.Ref("CLAVE"). Si la pieza ya tiene un hijo con ese nombre, no hace nada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage:WaitForChild("Shared").Strings)
local Outfits = require(ReplicatedStorage:WaitForChild("Shared").Config).Outfits

local Npc = {}

local SKIN = Color3.fromRGB(150, 100, 66)
local MANTA = Color3.fromRGB(226, 214, 186)

function Npc.Spawn(spot: BasePart, name: string, displayName: string | Strings.Ref, torsoColor: Color3?): Model?
	if spot:FindFirstChild(name) then
		return nil
	end
	-- Cara seria (Max, 16-dic): una cabeza seria del catálogo; si no carga, una clásica.
	local rng = Random.new(math.floor(spot.Position.X * 7 + spot.Position.Z * 13))
	local function build(face: { Id: number?, Head: number? })
		local description = Instance.new("HumanoidDescription")
		description.HeadColor = SKIN
		description.LeftArmColor = SKIN
		description.RightArmColor = SKIN
		description.LeftLegColor = SKIN
		description.RightLegColor = SKIN
		description.TorsoColor = torsoColor or MANTA
		if face.Head then
			description.Head = face.Head
			description.Face = 0
		else
			description.Face = face.Id or 0
		end
		return pcall(function()
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
	end
	local ok, npc = build(Outfits.PickNpcFace(rng))
	if not ok or not npc then
		ok, npc = build(Outfits.PickNpcFallbackFace(rng))
	end
	if not ok or not npc then
		warn(`[Npc] No se pudo crear {name}:`, npc)
		return nil
	end
	local model = npc :: Model
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if type(displayName) == "table" then
			Strings.Bind(humanoid, "DisplayName", displayName.k, displayName.a, displayName.c)
		else
			humanoid.DisplayName = displayName
		end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 40
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local _, size = model:GetBoundingBox()
	local floor = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	local center = floor + Vector3.new(0, size.Y / 2, 0)
	local look = spot.CFrame.LookVector
	model:PivotTo(CFrame.lookAt(center, center + Vector3.new(look.X, 0, look.Z)))
	model.Parent = spot
	return model
end

return Npc
