--!strict
-- Piezas provisionales para los objetos del inventario mientras llegan los
-- modelos de Blender (pesca y minería, 15-dic).
--
-- Placeholders.Ensure("Pez_Blanco", size, color, material)
--   Si ServerStorage.Agricultura.Objetos no tiene esa pieza, crea una Part
--   simple con ese nombre (atributo Provisional = true) y la copia también a
--   ReplicatedStorage.ObjetosVista, para que se vea en la mano y en la barra.
--   Si ya existe (el modelo de verdad), no hace nada.
--
-- Llamarlo en un Init con Priority menor que la de InventoryService (60), o
-- en cualquier momento: también copia a ObjetosVista si ya existe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Placeholders = {}

local function folder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found then
		return found
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

-- Devuelve true si creó la pieza provisional.
function Placeholders.Ensure(name: string, size: Vector3, color: Color3, material: Enum.Material?): boolean
	local objects = folder(folder(ServerStorage, "Agricultura"), "Objetos")
	if objects:FindFirstChild(name) then
		return false
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("Provisional", true)
	part.Parent = objects

	-- La barra dibuja los iconos desde ObjetosVista (la crea InventoryService.Init).
	local view = ReplicatedStorage:FindFirstChild("ObjetosVista")
	if view and not view:FindFirstChild(name) then
		local copy = part:Clone()
		copy.Anchored = true
		copy.Parent = view
	end
	return true
end

return Placeholders
