--!strict
-- DressedNpc: un personaje R15 vestido (Config.Outfits.Npcs), de pie sobre una
-- pieza y mirando hacia su LookVector, con la animación de estar parado.
-- Solo la HumanoidRootPart va anclada: las demás piezas cuelgan de sus
-- Motor6D, así que las poses de Shared.ActionAnim sí lo mueven (asentir,
-- empujar la pértiga...). Lo mismo que hace LocalesService con los vendedores.
--
--   local npc = DressedNpc.Spawn(spot, "Vendedor_Minerales", "Comerciante", folder)
--
-- displayName puede ser un texto o un Strings.Ref("CLAVE"): con Ref, cada jugador
-- ve el nombre en su idioma.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local OutfitService = require(script.Parent.Parent.Services.OutfitService)

local DressedNpc = {}

local function newRig(): Model?
	local players: any = Players
	local ok, created = pcall(function()
		return players:CreateHumanoidModelFromDescriptionAsync(
			Instance.new("HumanoidDescription"),
			Enum.HumanoidRigType.R15
		)
	end)
	if not ok then
		ok, created = pcall(function()
			return players:CreateHumanoidModelFromDescription(
				Instance.new("HumanoidDescription"),
				Enum.HumanoidRigType.R15
			)
		end)
	end
	if not ok or not created then
		warn("[DressedNpc] No se pudo crear el personaje:", created)
		return nil
	end
	return created :: Model
end

function DressedNpc.Spawn(spot: BasePart, name: string, npcType: string, parent: Instance, displayName: (string | Strings.Ref)?): Model?
	local model = newRig()
	if not model then
		return nil
	end
	model.Name = name
	for _, item in model:GetDescendants() do
		if item:IsA("BaseScript") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = item.Name == "HumanoidRootPart"
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) then
		model:Destroy()
		return nil
	end
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false
	if displayName then
		if type(displayName) == "table" then
			Strings.Bind(humanoid, "DisplayName", displayName.k, displayName.a, displayName.c)
		else
			humanoid.DisplayName = displayName
		end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 40
	else
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	-- ApplyDescription (DressNpc) pide que esté en Workspace.
	model:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 500, 0)))
	model.Parent = parent
	local seed = math.floor(spot.Position.X * 7 + spot.Position.Z * 13) % 100000
	OutfitService.DressNpc(model, npcType, seed)

	local feet = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	local look = spot.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	local hip = humanoid.HipHeight + root.Size.Y / 2
	local at = feet + Vector3.new(0, hip, 0)
	root.CFrame = CFrame.lookAt(at, at + look.Unit)

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = Config.Npcs.Animations.Idle
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if ok and track then
		track.Looped = true
		track:Play()
	end
	return model
end

return DressedNpc
