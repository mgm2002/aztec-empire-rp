--!strict
-- CameraBlockController: que la cámara en 3ra persona no atraviese muros hechos de mallas sin colisión.
-- Los locales v4 del mercado chocan con cajas invisibles (LocalesV4Service), y la cámara de Roblox
-- ignora las piezas invisibles. Cada cuadro, después de la cámara de Roblox, se lanza un rayo del
-- foco (el personaje) a la cámara contra las piezas con la etiqueta "BloqueaCamara"; si choca, la
-- cámara se acerca hasta justo antes del muro.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "BloqueaCamara"
local BIND_NAME = "CameraBlock"
local RADIO = 0.4 -- grosor del rayo: que el plano cercano no se meta en el muro
local HOLGURA = 0.25

local CameraBlockController = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true

local function refrescar()
	params.FilterDescendantsInstances = CollectionService:GetTagged(TAG)
end

local function paso()
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	if #params.FilterDescendantsInstances == 0 then
		return
	end
	local foco = camera.Focus.Position
	local cf = camera.CFrame
	local hacia = cf.Position - foco
	local dist = hacia.Magnitude
	if dist < 0.6 then
		return -- primera persona
	end
	local dir = hacia / dist
	local hit = Workspace:Spherecast(foco, RADIO, hacia, params)
	if hit then
		local nueva = math.max(hit.Distance - HOLGURA, 0.5)
		camera.CFrame = cf.Rotation + (foco + dir * nueva)
	end
end

function CameraBlockController.Start()
	refrescar()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(refrescar)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(refrescar)
	-- después de la cámara de Roblox (Camera) y de las cámaras propias del juego (Camera + 1)
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 2, paso)
end

return CameraBlockController
