--!strict
-- Npc: personajes quietos del mapa (capataz, señor de la ciudadanía...).
--
-- Npc.Spawn(spot, name, displayName, torsoColor?) pone un personaje R15
-- anclado, de pie sobre la pieza y mirando hacia su LookVector. No choca ni
-- estorba a los rayos. Si la pieza ya tiene un hijo con ese nombre, no hace nada.

local Players = game:GetService("Players")

local Npc = {}

local SKIN = Color3.fromRGB(150, 100, 66)
local MANTA = Color3.fromRGB(226, 214, 186)

function Npc.Spawn(spot: BasePart, name: string, displayName: string, torsoColor: Color3?): Model?
	if spot:FindFirstChild(name) then
		return nil
	end
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = SKIN
	description.LeftArmColor = SKIN
	description.RightArmColor = SKIN
	description.LeftLegColor = SKIN
	description.RightLegColor = SKIN
	description.TorsoColor = torsoColor or MANTA
	local ok, npc = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not npc then
		warn(`[Npc] No se pudo crear {name}:`, npc)
		return nil
	end
	local model = npc :: Model
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = displayName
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
