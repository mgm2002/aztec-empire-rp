--!strict
-- RoleSpawnService: cada rol aparece en sus lugares (Config.Roles: SpawnTag).
--
-- Al aparecer el personaje, si en el mapa hay piezas con la etiqueta de su
-- rol (por ejemplo "PeasantSpawn" junto a la casa del capataz), se le pone en
-- una de ellas al azar. Si el rol no tiene piezas en el mapa, se queda donde
-- Roblox lo puso (los SpawnLocation de siempre).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local RoleSpawnService = {
	Priority = 90,
}

local function roleOf(player: Player): any
	local team = player.Team
	if not team then
		return nil
	end
	for _, role in Config.Roles.List do
		if role.Team == team.Name then
			return role
		end
	end
	return nil
end

local function onCharacter(player: Player, character: Model)
	local role = roleOf(player)
	local tag = role and role.SpawnTag
	if not tag then
		return
	end
	local spots = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(workspace) then
			table.insert(spots, instance)
		end
	end
	if #spots == 0 then
		return
	end
	local spot = spots[math.random(#spots)] :: BasePart
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	task.wait() -- deja que Roblox termine de ponerlo en su SpawnLocation
	local offset = Vector3.new(math.random(-3, 3), spot.Size.Y / 2 + 3, math.random(-3, 3))
	character:PivotTo(CFrame.new(spot.Position + offset) * spot.CFrame.Rotation)
end

function RoleSpawnService.Start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return RoleSpawnService
