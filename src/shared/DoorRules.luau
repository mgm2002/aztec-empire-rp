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

-- Puede abrir y cerrar: el dueño, cualquiera si la casa no tiene dueño,
-- y quien esté adentro (tranca por dentro, para que nadie quede encerrado).
function DoorRules.CanUse(door: Instance, userId: number, position: Vector3?): boolean
	local owner = DoorRules.GetOwner(door)
	if owner == nil or owner == userId then
		return true
	end
	return position ~= nil and DoorRules.IsInside(door, position)
end

return DoorRules
