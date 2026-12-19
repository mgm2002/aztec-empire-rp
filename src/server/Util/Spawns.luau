--!strict
-- Mover a un jugador al lugar donde aparece su rol (piezas con la etiqueta
-- SpawnTag de Config.Roles), sin matarlo. Lo usan el toque de queda (quien no
-- tiene casa) y la prisión (entrar a la celda y salir de ella).
--
--   Spawns.PointFor("Peasant")        --> CFrame? (nil si el rol no tiene piezas en el mapa)
--   Spawns.Move(player, cframe)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Tagged = require(Shared.Util.Tagged)

local Spawns = {}

function Spawns.PointForTag(tag: string): CFrame?
	local spots: { BasePart } = {}
	for _, instance in Tagged.Get(tag) do
		if instance:IsA("BasePart") then
			table.insert(spots, instance)
		end
	end
	if #spots == 0 then
		return nil
	end
	local spot = spots[math.random(#spots)]
	local offset = Vector3.new(math.random(-3, 3), spot.Size.Y / 2 + 3, math.random(-3, 3))
	return CFrame.new(spot.Position + offset) * spot.CFrame.Rotation
end

-- Etiquetas donde aparece un rol, en orden de preferencia: las de
-- Config.Onboarding.SpawnTags (Ciudadano = mercado, Guerrero = salón del trono;
-- Max, 19-dic) y al final la SpawnTag de Config.Roles.
function Spawns.TagsFor(roleId: string): { string }
	local tags: { string } = {}
	for _, tag in Config.Onboarding.SpawnTags[roleId] or {} do
		table.insert(tags, tag)
	end
	local role = Config.Roles.ById[roleId]
	if role and role.SpawnTag and not table.find(tags, role.SpawnTag) then
		table.insert(tags, role.SpawnTag)
	end
	return tags
end

-- La primera etiqueta del rol que tenga piezas en el mapa.
function Spawns.PointFor(roleId: string): CFrame?
	for _, tag in Spawns.TagsFor(roleId) do
		local point = Spawns.PointForTag(tag)
		if point then
			return point
		end
	end
	return nil
end

function Spawns.Move(player: Player, target: CFrame)
	local character = player.Character
	if not character or player:GetAttribute("Onboarding") == true then
		-- Quien aún crea su personaje está en el escenario: nada lo mueve.
		return
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)
	character:PivotTo(target)
end

return Spawns
