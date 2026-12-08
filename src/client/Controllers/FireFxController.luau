--!strict
-- FireFxController: hace que la luz de los fuegos cercanos titile un poco,
-- como una llama de verdad (solo en este cliente; no se replica).
-- Luces: PointLight con etiqueta LuzFuego. Brillo base = atributo BrilloBase
-- (lo pone el script del lugar) o el brillo que tenía al aparecer.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FireConfig = require(Shared.Config).Lighting.Fires

local TAG = "LuzFuego"
local UPDATE_EVERY = 1 / 20 -- 20 veces por segundo basta para el ojo
local REFRESH_NEAR_EVERY = 1 -- cada cuánto se recalcula qué luces están cerca

local FireFxController = {}

local lights: { [Light]: { base: number, seed: number } } = {}
local near: { Light } = {}
local wasNear: { [Light]: boolean } = {} -- luces que estaban titilando

local function add(instance: Instance)
	if not instance:IsA("Light") or lights[instance] then
		return
	end
	local base = instance:GetAttribute("BrilloBase")
	lights[instance] = {
		base = if type(base) == "number" then base else instance.Brightness,
		seed = math.random() * 1000,
	}
end

local function remove(instance: Instance)
	if instance:IsA("Light") then
		lights[instance] = nil
		wasNear[instance] = nil
	end
end

local function positionOf(light: Light): Vector3?
	local parent = light.Parent
	if parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent and parent:IsA("BasePart") then
		return parent.Position
	end
	return nil
end

local function refreshNear()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local maxDistance = FireConfig.FlickerDistance
	table.clear(near)
	for light, data in lights do
		local position = positionOf(light)
		if position and (position - origin).Magnitude <= maxDistance then
			table.insert(near, light)
			wasNear[light] = true
		elseif wasNear[light] then
			-- se alejó: vuelve a su brillo fijo (solo una vez, no cada segundo)
			wasNear[light] = nil
			if light.Parent then
				light.Brightness = data.base
			end
		end
	end
end

function FireFxController.Start()
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)

	local amount = FireConfig.FlickerAmount
	local sinceUpdate, sinceRefresh = 0, REFRESH_NEAR_EVERY
	RunService.Heartbeat:Connect(function(dt)
		sinceRefresh += dt
		if sinceRefresh >= REFRESH_NEAR_EVERY then
			sinceRefresh = 0
			refreshNear()
		end
		sinceUpdate += dt
		if sinceUpdate < UPDATE_EVERY then
			return
		end
		sinceUpdate = 0
		local t = os.clock()
		for _, light in near do
			local data = lights[light]
			if data and light.Enabled then
				-- dos ruidos: uno lento (la llama respira) y uno rápido (chisporroteo)
				local slow = math.noise(data.seed, t * 1.3)
				local fast = math.noise(data.seed + 50, t * 7)
				light.Brightness = data.base * (1 + amount * (0.7 * slow + 0.3 * fast) * 2)
			end
		end
	end)
end

return FireFxController
