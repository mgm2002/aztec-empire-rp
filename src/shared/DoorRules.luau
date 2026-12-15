--!strict
-- Reglas de las puertas de las casas, compartidas por servidor y cliente
-- (el cliente las usa para el texto del aviso; el servidor decide).
--
-- Estructura (la crea tools/puertas/ColocarPuertas.luau):
--   Casa (Model, atributo OwnerUserId cuando tenga dueño)
--     Puerta_Principal (Model, etiqueta HouseDoor; atributos Abierta, Interior)
--       Hoja_I, Hoja_D (Model, atributos PivotCerrada y PivotAbierta)
--       Aviso (Part con el ProximityPrompt "Prompt")
--       Vano  (Part invisible del tamaño de la puerta cerrada)

local HouseRules = require(script.Parent.HouseRules)
local Roles = require(script.Parent.Config.Roles)
local DoorsConfig = require(script.Parent.Config.Doors)
local LawState = require(script.Parent.LawState)

local DoorRules = {}

-- UserId del dueño de la casa, o nil si no tiene.
function DoorRules.GetOwner(door: Instance): number?
	local house = door.Parent
	local id = house and house:GetAttribute("OwnerUserId")
	if type(id) == "number" and id > 0 then
		return id
	end
	return nil
end

function DoorRules.IsOpen(door: Instance): boolean
	return door:GetAttribute("Abierta") == true
end

-- true si la posición está del lado de adentro de la puerta.
function DoorRules.IsInside(door: Instance, position: Vector3): boolean
	local aviso = door:FindFirstChild("Aviso")
	local interior = door:GetAttribute("Interior")
	if not (aviso and aviso:IsA("BasePart")) or typeof(interior) ~= "Vector3" then
		return false
	end
	return (position - aviso.Position):Dot(interior) > 0
end

-- Casa libre que se puede comprar o rentar (tiene CasaId y nadie vive ahí):
-- su aviso [E] abre el menú de casas en vez de mover la puerta.
function DoorRules.IsForSale(door: Instance): boolean
	local house = door.Parent
	return house ~= nil and type(house:GetAttribute("CasaId")) == "number" and DoorRules.GetOwner(door) == nil
end

-- Id del rol del jugador (Config.Roles) según su Team.
function DoorRules.RoleIdOf(player: Player): string
	local team = player.Team
	if team then
		for _, role in Roles.List do
			if role.Team == team.Name then
				return role.Id
			end
		end
	end
	return Roles.StartingRole
end

-- Puerta de un solo rol (atributo SoloRol del Model de la puerta, p. ej.
-- "Emperor"): solo ese rol la abre y la cierra, de los 2 lados. Son las 2 del
-- muro del recinto imperial y las 2 entradas de la Casa de Águilas (Max 13-dic).
-- DoorService pone el atributo con Config.Doors.OnlyRoleByName.
function DoorRules.OnlyRole(door: Instance): string?
	local roleId = door:GetAttribute("SoloRol")
	if type(roleId) == "string" and roleId ~= "" then
		return roleId
	end
	return nil
end

-- Id de la ley (Config.Laws) de la que depende una puerta de un solo rol, o nil.
-- DoorService pone el atributo LeyPuerta con Config.Doors.LawByName.
function DoorRules.GateLaw(door: Instance): string?
	local lawId = door:GetAttribute("LeyPuerta")
	if type(lawId) == "string" and lawId ~= "" then
		return lawId
	end
	return nil
end

-- Puede abrir y cerrar: el dueño, quien tiene llave, cualquiera si la casa
-- no tiene dueño o está "abierta para todos", y quien esté adentro (tranca
-- por dentro, para que nadie quede encerrado). En las puertas de un solo rol,
-- únicamente ese rol (roleId = DoorRules.RoleIdOf del jugador); si la puerta
-- obedece una ley (LeyPuerta): con la ley encendida cualquiera, y apagada los
-- roles de Config.Doors.LawRoles.
function DoorRules.CanUse(door: Instance, userId: number, position: Vector3?, roleId: string?): boolean
	local onlyRole = DoorRules.OnlyRole(door)
	if onlyRole then
		if roleId == onlyRole then
			return true
		end
		local lawId = DoorRules.GateLaw(door)
		if lawId then
			return LawState.IsOn(lawId) or (roleId ~= nil and table.find(DoorsConfig.LawRoles, roleId) ~= nil)
		end
		return false
	end
	local house = door.Parent
	if house and HouseRules.CanEnter(house, userId) then
		return true
	end
	return position ~= nil and DoorRules.IsInside(door, position)
end

return DoorRules
