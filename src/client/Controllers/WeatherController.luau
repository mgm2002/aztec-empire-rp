--!strict
-- WeatherController: lluvia, granizo, nieve, polvo, truenos y temblores en
-- cada cliente (la luz y las nubes del clima las pone SkyController).
--
-- Las partículas salen de una caja invisible que sigue a la cámara, así
-- caen solo alrededor de quien mira y no cuestan nada en el resto del mapa
-- (importante en celular). Bajo techo se apagan y el sonido baja.
-- Los sonidos y texturas se configuran en Config.Weather (vacío = sin sonido
-- o textura incluida en Roblox).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local SkyController = require(script.Parent.SkyController)

local Weather = Config.Weather

local WeatherController = {}

local BOX_SIZE = Vector3.new(90, 1, 90)
local BOX_HEIGHT = 40 -- studs sobre la cámara
local ROOF_CHECK = 60 -- studs hacia arriba para saber si hay techo
local DEFAULT_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

type EmitterInfo = { emitter: ParticleEmitter, rate: number }

local box: Part
local emitters: { [string]: EmitterInfo } = {}
local loops: { [string]: Sound } = {}
local nextLightning = 0
local shakeConnection: RBXScriptConnection? = nil

local function texture(name: string, fallback: string): string
	local id = Weather.Textures[name]
	if id and id ~= "" then
		return if string.find(id, "://") then id else "rbxassetid://" .. id
	end
	return fallback
end

local function soundId(name: string): string?
	local id = Weather.Sounds[name]
	if not id or id == "" then
		return nil
	end
	return if string.find(id, "://") then id else "rbxassetid://" .. id
end

local function makeEmitter(name: string, props: { [string]: any }, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.LockedToPart = false
	for prop, value in props do
		(emitter :: any)[prop] = value
	end
	emitter.Parent = box
	emitters[name] = { emitter = emitter, rate = rate }
end

local function buildEmitters()
	local seq = NumberSequence.new
	makeEmitter("Rain", {
		Texture = texture("Rain", DEFAULT_TEXTURE),
		Color = ColorSequence.new(Color3.fromRGB(220, 228, 236)),
		Transparency = seq(0.2),
		Size = seq(0.28),
		-- Squash negativo = gota alargada en la dirección en que cae (con
		-- VelocityParallel); positivo la dejaba como mancha horizontal.
		Squash = seq(-3),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(0.9, 1.1),
		Speed = NumberRange.new(55, 65),
		SpreadAngle = Vector2.new(4, 4),
		WindAffectsDrag = true,
		Drag = 0.4,
	}, 600)
	makeEmitter("Heavy", {
		Texture = texture("Rain", DEFAULT_TEXTURE),
		Color = ColorSequence.new(Color3.fromRGB(205, 214, 224)),
		Transparency = seq(0.15),
		Size = seq(0.34),
		Squash = seq(-3.5),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = NumberRange.new(0.7, 0.9),
		Speed = NumberRange.new(75, 85),
		SpreadAngle = Vector2.new(8, 8),
		WindAffectsDrag = true,
		Drag = 0.4,
	}, 1000)
	makeEmitter("Hail", {
		Texture = texture("Hail", DEFAULT_TEXTURE),
		Color = ColorSequence.new(Color3.fromRGB(235, 240, 245)),
		Transparency = seq(0.1),
		Size = seq(0.25),
		Lifetime = NumberRange.new(0.8, 1),
		Speed = NumberRange.new(60, 70),
		SpreadAngle = Vector2.new(6, 6),
		RotSpeed = NumberRange.new(-200, 200),
	}, 220)
	makeEmitter("Snow", {
		Texture = texture("Snow", DEFAULT_TEXTURE),
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Transparency = seq(0.15),
		Size = seq(0.3),
		Lifetime = NumberRange.new(6, 8),
		Speed = NumberRange.new(5, 8),
		SpreadAngle = Vector2.new(30, 30),
		WindAffectsDrag = true,
		Drag = 1,
	}, 220)
	makeEmitter("Dust", {
		Texture = texture("Dust", SMOKE_TEXTURE),
		Color = ColorSequence.new(Color3.fromRGB(196, 164, 118)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 18) }),
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(80, 80),
		RotSpeed = NumberRange.new(-20, 20),
		WindAffectsDrag = true,
		Drag = 0.5,
	}, 40)
end

local function getLoop(name: string): Sound?
	local existing = loops[name]
	if existing then
		return existing
	end
	local id = soundId(name)
	if not id then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "Clima_" .. name
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	loops[name] = sound
	return sound
end

local function playOnce(name: string, volume: number)
	local id = soundId(name)
	if not id then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.Parent = SoundService
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- ¿Hay techo? Se mira hacia arriba desde la cabeza del personaje (no desde
-- la cámara: la cámara suele quedar junto a un muro o bajo una cornisa
-- aunque el jugador esté al aire libre).
local seeThrough: { Instance } = {}

-- No es techo: una pieza invisible, o una malla cuya colisión es solo su
-- caja (Box/Hull). Ej.: el friso del Coatepantli rodea toda la plaza y su
-- caja la cubre entera, aunque encima de ti no haya nada.
local function isSeeThrough(part: Instance): boolean
	if not part:IsA("BasePart") then
		return false
	end
	if part.Transparency >= 0.95 then
		return true
	end
	if part:IsA("MeshPart") then
		local fidelity = part.CollisionFidelity
		return fidelity == Enum.CollisionFidelity.Box or fidelity == Enum.CollisionFidelity.Hull
	end
	return false
end

local function isUnderRoof(camera: Camera): boolean
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	local origin = if head and head:IsA("BasePart") then head.Position else camera.CFrame.Position
	if #seeThrough > 200 then
		table.clear(seeThrough)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	for _ = 1, 8 do
		local ignore: { Instance } = { box }
		if character then
			table.insert(ignore, character)
		end
		for _, part in seeThrough do
			table.insert(ignore, part)
		end
		params.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(origin, Vector3.new(0, ROOF_CHECK, 0), params)
		if not hit then
			return false
		end
		local part = hit.Instance
		if isSeeThrough(part) then
			table.insert(seeThrough, part)
		else
			return true
		end
	end
	return false -- solo piezas invisibles encima: al aire libre
end

local function setShaking(on: boolean)
	if on and not shakeConnection then
		shakeConnection = RunService.RenderStepped:Connect(function()
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				local strength = 0.5
				humanoid.CameraOffset = Vector3.new(
					(math.random() - 0.5) * strength,
					(math.random() - 0.5) * strength,
					(math.random() - 0.5) * strength
				)
			end
		end)
	elseif not on and shakeConnection then
		shakeConnection:Disconnect()
		shakeConnection = nil
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.CameraOffset = Vector3.zero
		end
	end
end

local function update()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	box.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, BOX_HEIGHT, 0))

	local weights = SkyController.GetWeatherWeights()
	local particleWeight: { [string]: number } = {}
	local soundWeight: { [string]: number } = {}
	local lightning = 0
	for state, weight in weights do
		local look = Weather.Looks[state]
		if look then
			local amount = weight * (look.Amount or 1) -- la llovizna lleva menos gotas
			if look.Particles then
				particleWeight[look.Particles] = (particleWeight[look.Particles] or 0) + amount
			end
			if look.Sound then
				soundWeight[look.Sound] = (soundWeight[look.Sound] or 0) + amount
			end
			if look.Lightning then
				lightning += weight
			end
		end
	end

	local indoors = isUnderRoof(camera)
	for name, info in emitters do
		local weight = particleWeight[name] or 0
		local rate = if indoors and name ~= "Dust" then 0 else info.rate * weight
		info.emitter.Rate = rate
	end

	for _, name in { "Rain", "Storm", "Hail", "Wind" } do
		local weight = soundWeight[name] or 0
		local sound = if weight > 0 or loops[name] then getLoop(name) else nil
		if sound then
			sound.Volume = weight * (if indoors then 0.35 else 0.8)
		end
	end

	if lightning > 0.5 and os.clock() >= nextLightning then
		nextLightning = os.clock() + 6 + math.random() * 12
		SkyController.Flash()
		task.delay(0.4 + math.random() * 2, playOnce, "Thunder", if indoors then 0.5 else 1)
	end
end

function WeatherController.Init()
	local part = Instance.new("Part")
	part.Name = "ClimaParticulas"
	part.Size = BOX_SIZE
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = Workspace.CurrentCamera or Workspace
	box = part
	buildEmitters()
end

function WeatherController.Start()
	GameState.Changed("Quake"):Connect(function()
		setShaking(GameState.Get("Quake") == true)
	end)
	setShaking(GameState.Get("Quake") == true)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		update()
	end)
end

return WeatherController
