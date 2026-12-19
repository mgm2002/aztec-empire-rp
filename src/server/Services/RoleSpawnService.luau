--!strict
-- RoleSpawnService: cada rol aparece en sus lugares (Spawns.TagsFor: primero
-- Config.Onboarding.SpawnTags y luego la SpawnTag de Config.Roles).
--
-- Al aparecer el personaje, si en el mapa hay piezas con la etiqueta de su
-- rol (por ejemplo "PeasantSpawn" junto a la casa del capataz), se le pone en
-- una de ellas al azar. Si el rol no tiene piezas en el mapa, se queda donde
-- Roblox lo puso (los SpawnLocation de siempre).
--
-- Quien entra sin Team recibe el del rol inicial (Config.Roles.StartingRole,
-- Campesino), igual que lo que ya muestran el HUD y la tabla de jugadores.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Spawns = require(script.Parent.Parent.Util.Spawns)

local RoleSpawnService = {
	Priority = 90,
}

local function teamFor(role: any): Team
	local team = Teams:FindFirstChild(role.Team)
	if team and team:IsA("Team") then
		return team
	end
	local newTeam = Instance.new("Team")
	newTeam.Name = role.Team
	newTeam.TeamColor = BrickColor.new(role.Color)
	newTeam.AutoAssignable = false
	newTeam.Parent = Teams
	return newTeam
end

local function roleOf(player: Player): any
	local team = player.Team
	if not team then
		return Config.Roles.ById[Config.Roles.StartingRole]
	end
	for _, role in Config.Roles.List do
		if role.Team == team.Name then
			return role
		end
	end
	return nil
end

-- Cambia el rol (Team) de un jugador. Devuelve false si el rol no existe
-- o si todavía no sale (su interruptor de Config.Features está apagado).
function RoleSpawnService.SetRole(player: Player, roleId: string): boolean
	local role = Config.Roles.ById[roleId]
	if not role then
		return false
	end
	if not role.Enabled then
		warn(`[Roles] {roleId} todavía no sale (Config.Features.{role.Feature} = false)`)
		return false
	end
	player.Team = teamFor(role)
	return true
end

-- El rol del jugador (sin Team = rol inicial).
function RoleSpawnService.RoleOf(player: Player): any
	return roleOf(player)
end

local function onCharacter(player: Player, character: Model)
	-- Mientras crea su personaje, OnboardingService lo tiene en el escenario;
	-- su lugar lo decide al terminar.
	if player:GetAttribute("Onboarding") == true then
		return
	end
	local role = roleOf(player)
	if not role then
		return
	end
	-- La primera etiqueta del rol con piezas en el mapa (Spawns.TagsFor:
	-- Ciudadano = mercado, Guerrero = salón del trono, Emperador = trono...).
	local spots = {}
	for _, tag in Spawns.TagsFor(role.Id) do
		for _, instance in Tagged.Get(tag) do
			if instance:IsA("BasePart") and instance:IsDescendantOf(workspace) then
				table.insert(spots, instance)
			end
		end
		if #spots > 0 then
			break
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
		-- Creación de personaje (Config.Onboarding): cada entrada empieza con ella.
		if Config.Onboarding.Enabled and player:GetAttribute("Onboarding") == nil then
			player:SetAttribute("Onboarding", true)
		end
		if not player.Team then
			player.Team = teamFor(Config.Roles.ById[Config.Roles.StartingRole])
		end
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
