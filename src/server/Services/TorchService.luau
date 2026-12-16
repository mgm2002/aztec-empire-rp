--!strict
-- TorchService: pone la antorcha personal (Shared.Torch) entre las piezas del
-- inventario, ServerStorage.Agricultura.Objetos, para que InventoryService la
-- entregue y la ponga en la mano como a la coa. Quién la recibe y en qué
-- casilla: Config.Agriculture.StartItems (todos los roles, casilla 1).
--
-- Si en Studio ya hay una pieza llamada "Antorcha_Mano" en esa carpeta (p. ej.
-- un modelo de Blender), se usa esa y no se arma la de código. Para que se
-- agarre bien, esa pieza debe ser larga en Y y llevar el atributo Grip (CFrame).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Torch = require(Shared.Torch)

local TorchService = {
	-- Antes que InventoryService (60): su Init copia las piezas para los iconos de la barra.
	Priority = 55,
}

local function folder(parent: Instance, name: string): (Instance, boolean)
	local found = parent:FindFirstChild(name)
	if found then
		return found, false
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created, true
end

function TorchService.Init()
	local root, createdRoot = folder(ServerStorage, "Agricultura")
	local objects, createdObjects = folder(root, "Objetos")
	if createdRoot or createdObjects then
		warn("[Antorcha] No estaba ServerStorage.Agricultura.Objetos: se creó solo con la antorcha (la coa y lo demás no se verán en la mano)")
	end
	if objects:FindFirstChild(Torch.Model) then
		return
	end
	Torch.Build().Parent = objects
end

return TorchService
