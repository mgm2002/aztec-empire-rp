--!strict
-- UnderwaterController: bajo el agua del lago se ve poco, como en agua turbia.
--
--   * Cada cuadro revisa si la cámara está dentro del agua del Terrain
--     (lee el vóxel donde está la cámara).
--   * Mientras lo está, sube un peso de 0 a 1 (y lo baja al salir) en
--     Config.Lighting.Underwater.FadeSeconds.
--   * Con ese peso:
--       - SkyController mezcla Lighting.Atmosphere hacia
--         Config.Lighting.Underwater.Atmosphere (niebla espesa verde-café).
--         Así el ciclo día-noche y el clima siguen mandando fuera del agua.
--       - Este controlador prende su propio ColorCorrection y Blur dentro
--         de la cámara (no en Lighting, para no chocar con SkyController).
--
-- Otros controladores usan:
--   UnderwaterController.GetWeight()       --> 0 (fuera) a 1 (bajo el agua)
--   UnderwaterController.BlendAtmosphere(values)   (lo llama SkyController)

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local Settings = Config.Lighting.Underwater

local UnderwaterController = {}

local VOXEL = 4
local EFFECT_NAME = "BajoAgua"

local weight = 0
local colorCorrection: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil

-- Mezcla ---------------------------------------------------------------------

local function mix(a: any, b: any, t: number): any
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	elseif type(a) == "number" and type(b) == "number" then
		return a + (b - a) * t
	end
	return if t < 0.5 then a else b
end

-- ¿La cámara está dentro del agua? --------------------------------------------

local function isUnderwater(position: Vector3): boolean
	local corner = Vector3.new(
		math.floor(position.X / VOXEL) * VOXEL,
		math.floor(position.Y / VOXEL) * VOXEL,
		math.floor(position.Z / VOXEL) * VOXEL
	)
	local region = Region3.new(corner, corner + Vector3.new(VOXEL, VOXEL, VOXEL))
	local ok, materials, occupancies = pcall(function()
		return Workspace.Terrain:ReadVoxels(region, VOXEL)
	end)
	if not ok then
		return false
	end
	local material = materials[1][1][1]
	local occupancy = occupancies[1][1][1]
	if material ~= Enum.Material.Water then
		return false
	end
	-- Vóxel a medio llenar (la superficie): cuenta solo si la cámara está
	-- en la parte llena (el agua llena el vóxel desde abajo).
	return position.Y - corner.Y <= occupancy * VOXEL
end

-- Efectos de la cámara ---------------------------------------------------------

local function ensureEffects()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if not colorCorrection or colorCorrection.Parent ~= camera then
		if colorCorrection then
			colorCorrection:Destroy()
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = EFFECT_NAME
		cc.Enabled = false
		cc.Parent = camera
		colorCorrection = cc
	end
	if not blur or blur.Parent ~= camera then
		if blur then
			blur:Destroy()
		end
		local b = Instance.new("BlurEffect")
		b.Name = EFFECT_NAME
		b.Size = 0
		b.Enabled = false
		b.Parent = camera
		blur = b
	end
end

local function applyEffects()
	local on = weight > 0.001
	local cc = colorCorrection
	if cc then
		cc.Enabled = on
		if on then
			local target = Settings.ColorCorrection
			cc.Brightness = target.Brightness * weight
			cc.Contrast = target.Contrast * weight
			cc.Saturation = target.Saturation * weight
			cc.TintColor = Color3.new(1, 1, 1):Lerp(target.TintColor, weight)
		end
	end
	local b = blur
	if b then
		b.Enabled = on
		b.Size = Settings.BlurSize * weight
	end
end

-- API ------------------------------------------------------------------------

function UnderwaterController.GetWeight(): number
	return weight
end

-- SkyController la llama con los valores ya calculados (hora + clima),
-- justo antes de ponerlos en Lighting.
function UnderwaterController.BlendAtmosphere(values: { [string]: { [string]: any } })
	if weight <= 0.001 then
		return
	end
	local atmosphere = values.Atmosphere or {}
	local current = Lighting:FindFirstChildOfClass("Atmosphere")
	for prop, target in Settings.Atmosphere do
		local base = atmosphere[prop]
		if base == nil and current then
			base = (current :: any)[prop]
		end
		atmosphere[prop] = if base ~= nil then mix(base, target, weight) else target
	end
	values.Atmosphere = atmosphere
end

-- Ciclo de vida -------------------------------------------------------------

function UnderwaterController.Init()
	ensureEffects()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(ensureEffects)
end

function UnderwaterController.Start()
	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local goal = if isUnderwater(camera.CFrame.Position) then 1 else 0
		local step = dt / math.max(0.01, Settings.FadeSeconds)
		weight = if weight < goal then math.min(goal, weight + step) else math.max(goal, weight - step)
		ensureEffects()
		applyEffects()
	end)
end

return UnderwaterController
