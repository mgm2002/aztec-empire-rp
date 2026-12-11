--!strict
-- InteriorCullController: esconde en ESTE cliente los muebles que están lejos
-- de la cámara, para ganar FPS. Medido el 2026-12-11: los muebles de las casas y
-- de los palacios suman millones de triángulos aunque el jugador esté afuera.
--
-- No borra ni mueve nada: pone LocalTransparencyModifier = 1 en las piezas y
-- calcomanías del mueble (no se replica, el servidor y los demás jugadores no lo
-- ven) y lo regresa a 0 al acercarse. Una pieza invisible no se dibuja ni da
-- sombra. Funciona con streaming: si el servidor manda piezas nuevas de un mueble
-- escondido, también se esconden.
--
-- Qué es un mueble (Config.Performance.Interiors):
--   * cada hijo de una carpeta llamada "Mobiliario" o "Muebles" en Workspace
--     (CASA_A..N.Mobiliario, Jardin_Emperador_v2.Detalles.Muebles, ...)
--   * cada hijo de las carpetas de Workspace.Muebles_Imperiales
--     (Casa_de_Aguilas, Palacio_de_Descanso)
-- Los fuegos y luces de los muebles los maneja FireService/FireFxController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Settings = Config.Performance and Config.Performance.Interiors

type Item = {
	root: Instance,
	pos: Vector3,
	culled: boolean,
}

local InteriorCullController = {}

local items: { [Instance]: Item } = {}
local containers: { [Instance]: boolean } = {}
local containerNames: { [string]: boolean } = {}

local function isVisual(d: Instance): boolean
	return d:IsA("BasePart") or d:IsA("Decal") -- Decal incluye Texture
end

local function setHidden(d: Instance, hidden: boolean)
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = if hidden then 1 else 0
	elseif d:IsA("Decal") then
		d.LocalTransparencyModifier = if hidden then 1 else 0
	end
end

local function apply(item: Item, hidden: boolean)
	item.culled = hidden
	if isVisual(item.root) then
		setHidden(item.root, hidden)
	end
	for _, d in item.root:GetDescendants() do
		if isVisual(d) then
			setHidden(d, hidden)
		end
	end
end

local function positionOf(root: Instance): Vector3?
	if root:IsA("Model") then
		return root:GetPivot().Position
	elseif root:IsA("BasePart") then
		return root.Position
	end
	-- carpeta: la primera pieza que tenga
	local part = root:FindFirstChildWhichIsA("BasePart", true)
	return if part then part.Position else nil
end

local function register(root: Instance)
	if items[root] then
		return
	end
	local pos = positionOf(root)
	if not pos then
		return
	end
	items[root] = { root = root, pos = pos, culled = false }
end

local function addContainer(container: Instance)
	if containers[container] then
		return
	end
	containers[container] = true
	for _, child in container:GetChildren() do
		register(child)
	end
	container.ChildAdded:Connect(function(child)
		task.defer(register, child) -- que lleguen sus piezas antes de medir
	end)
	container.ChildRemoved:Connect(function(child)
		items[child] = nil
	end)
end

local function isContainer(d: Instance): boolean
	if not (d:IsA("Folder") or d:IsA("Model")) then
		return false
	end
	if containerNames[d.Name] then
		return true
	end
	-- hijos directos de Workspace.Muebles_Imperiales (y similares)
	local parent = d.Parent
	if parent and parent.Parent == Workspace then
		for _, name in Settings.NestedContainers do
			if parent.Name == name then
				return true
			end
		end
	end
	return false
end

-- Pieza nueva (streaming) dentro de un mueble escondido: esconderla también.
local function onDescendantAdded(d: Instance)
	if isContainer(d) then
		addContainer(d)
		return
	end
	if not isVisual(d) then
		return
	end
	local node: Instance? = d
	while node and node ~= Workspace do
		local item = items[node]
		if item then
			if item.culled then
				setHidden(d, true)
			end
			return
		end
		node = node.Parent
	end
end

local function check()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local hideAt = Settings.CullDistance + Settings.Margin
	local showAt = Settings.CullDistance
	for root, item in items do
		if root.Parent == nil then
			items[root] = nil
		else
			local dist = (item.pos - origin).Magnitude
			if item.culled and dist < showAt then
				apply(item, false)
			elseif not item.culled and dist > hideAt then
				apply(item, true)
			end
		end
	end
end

function InteriorCullController.Start()
	if not Settings or not Settings.Enabled then
		return
	end
	for _, name in Settings.ContainerNames do
		containerNames[name] = true
	end
	for _, d in Workspace:GetDescendants() do
		if isContainer(d) then
			addContainer(d)
		end
	end
	Workspace.DescendantAdded:Connect(onDescendantAdded)

	local since = Settings.CheckEvery
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= Settings.CheckEvery then
			since = 0
			check()
		end
	end)
end

return InteriorCullController
