--!strict
-- FireCullController: apaga en ESTE cliente los fuegos (Fire) y las luces (PointLight)
-- que están lejos de la cámara, para ganar FPS de noche. Medido en Studio el
-- 2026-12-10 con 734 fuegos: todo prendido ~18 FPS, solo los cercanos ~20, nada ~21.
--
-- No toca Enabled (lo maneja FireService en el servidor): saca la instancia del mundo
-- solo en este cliente (Parent = nil) y la regresa a su lugar al acercarse. Los cambios
-- que haga el servidor mientras tanto (prender/apagar) se siguen aplicando a la instancia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FireConfig = require(Shared.Config).Lighting.Fires

local CHECK_EVERY = 1 -- segundos
local MARGIN = 30 -- histéresis para que no parpadeen en el borde

type Item = { obj: Instance, parent: Instance, pos: Vector3, limit: number, culled: boolean }

local FireCullController = {}

local items: { [Instance]: Item } = {}
local moving: { [Instance]: boolean } = {} -- los que estamos moviendo nosotros

local function isTarget(d: Instance): boolean
	return d:IsA("Fire") or d:IsA("PointLight")
end

local function positionOf(parent: Instance): Vector3?
	if parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("BasePart") then
		return parent.Position
	end
	return nil
end

local function inCharacter(d: Instance): boolean
	local model = d:FindFirstAncestorOfClass("Model")
	while model do
		if Players:GetPlayerFromCharacter(model) then
			return true
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function register(d: Instance)
	if items[d] or moving[d] or not isTarget(d) then
		return
	end
	local parent = d.Parent
	if not parent then
		return
	end
	local pos = positionOf(parent)
	if not pos or inCharacter(d) then
		return
	end
	local range = if d:IsA("PointLight") then d.Range else 0
	-- un fuego deja de verse antes que la luz que pinta el piso a su alrededor
	items[d] = {
		obj = d,
		parent = parent,
		pos = pos,
		limit = FireConfig.CullDistance + range,
		culled = false,
	}
end

local function setParent(item: Item, parent: Instance?)
	moving[item.obj] = true
	item.obj.Parent = parent
	moving[item.obj] = nil
end

local function check()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	for obj, item in items do
		local dist = (item.pos - origin).Magnitude
		if item.culled then
			if dist < item.limit then
				if item.parent:IsDescendantOf(Workspace) then
					item.culled = false
					setParent(item, item.parent)
				else
					-- su mueble ya no existe (borrado o fuera del streaming)
					items[obj] = nil
				end
			end
		elseif dist > item.limit + MARGIN then
			if obj.Parent == item.parent then
				item.culled = true
				setParent(item, nil)
			else
				items[obj] = nil
			end
		end
	end
end

function FireCullController.Start()
	if not FireConfig.CullDistance or FireConfig.CullDistance <= 0 then
		return
	end
	for _, d in Workspace:GetDescendants() do
		register(d)
	end
	Workspace.DescendantAdded:Connect(register)
	Workspace.DescendantRemoving:Connect(function(d)
		-- lo quitó el juego (no nosotros): olvidarlo
		local item = items[d]
		if item and not moving[d] and not item.culled then
			items[d] = nil
		end
	end)
	local since = CHECK_EVERY
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= CHECK_EVERY then
			since = 0
			check()
		end
	end)
end

return FireCullController
