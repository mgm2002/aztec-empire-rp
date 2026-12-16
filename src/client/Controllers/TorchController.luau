--!strict
-- TorchController: la antorcha personal en la mano de cualquier jugador,
-- dibujada en ESTE cliente (nada de esto se manda por la red; cada cliente
-- hace lo mismo con todos, así todos lo ven igual):
--
--   * Al sacarla: el brazo la levanta un poco y se asienta, y la antorcha
--     "prende": la luz y la llama crecen en medio segundo.
--   * Mientras la traes: el brazo va un poco más abajo que la pose normal de
--     herramienta (la antorcha se inclina hacia adelante) y la luz titila.
--   * De noche (18:40 a 6:20, Clock.AreLightsOn) alumbra el camino; de día casi
--     no se nota. El cambio es suave.
--   * Celular: de las antorchas de otros solo alumbran las Torch.Cull.MaxOtherLights
--     más cercanas y, muy lejos, también se quita la llama. La tuya siempre alumbra.
--
-- La pose cambia el C0 del hombro derecho (R15) y lo regresa al guardar la
-- antorcha. Con R6 la antorcha se ve igual pero sin la pose.
-- Medidas y números: Shared.Torch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clock = require(Shared.Clock)
local Torch = require(Shared.Torch)

local Pose = Torch.Pose
local LightCfg = Torch.Light
local Cull = Torch.Cull

type Holder = {
	character: Model,
	tool: Tool,
	isLocal: boolean,
	started: number,
	seed: number,
	motor: Motor6D?,
	base: CFrame?, -- C0 original del hombro
	applied: CFrame?, -- último C0 que pusimos nosotros
	light: PointLight?,
	fire: Fire?,
	lightOn: boolean, -- decisión del recorte para celular
	fireOn: boolean,
	connections: { RBXScriptConnection },
}

local TorchController = {}

local holders: { [Tool]: Holder } = {}
local night = 0 -- 0 = día, 1 = noche (se mueve suave)

---------------------------------------------------------------- pose

local function shoulderOf(character: Model): Motor6D?
	local arm = character:FindFirstChild("RightUpperArm")
	local motor = arm and arm:FindFirstChild("RightShoulder")
	return if motor and motor:IsA("Motor6D") then motor else nil
end

-- Ángulo extra del brazo (grados) a los `elapsed` segundos de sacarla:
-- baja suave hasta HoldAngle con un "levantón" de LiftAngle a la mitad.
local function poseAngle(elapsed: number): number
	if elapsed >= Pose.EquipTime then
		return Pose.HoldAngle
	end
	local t = math.max(elapsed, 0) / Pose.EquipTime
	local settle = t * t * (3 - 2 * t)
	return Pose.HoldAngle * settle + Pose.LiftAngle * math.sin(math.pi * t)
end

local function nearlySame(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3
		and a.LookVector:Dot(b.LookVector) > 0.99999
		and a.UpVector:Dot(b.UpVector) > 0.99999
end

local function setPose(holder: Holder, angle: number)
	local motor = holder.motor
	local base = holder.base
	if not (motor and base and motor.Parent) then
		return
	end
	local target = base * CFrame.Angles(math.rad(angle), 0, 0)
	local applied = holder.applied
	if applied and nearlySame(applied, target) then
		return
	end
	holder.applied = target
	motor.C0 = target
end

---------------------------------------------------------------- luz y fuego

local function findEffects(holder: Holder)
	if not holder.light then
		holder.light = holder.tool:FindFirstChildWhichIsA("PointLight", true) :: PointLight?
	end
	if not holder.fire then
		holder.fire = holder.tool:FindFirstChildWhichIsA("Fire", true) :: Fire?
	end
end

local function updateEffects(holder: Holder, now: number)
	findEffects(holder)
	local ignite = math.clamp((now - holder.started) / Pose.IgniteTime, 0, 1)
	-- crece con un pequeño "flamazo" al final
	local grow = 1 - (1 - ignite) ^ 3
	local light = holder.light
	if light then
		local on = holder.isLocal or holder.lightOn
		if light.Enabled ~= on then
			light.Enabled = on
		end
		if on then
			local brightness = LightCfg.DayBrightness + (LightCfg.NightBrightness - LightCfg.DayBrightness) * night
			local range = LightCfg.DayRange + (LightCfg.NightRange - LightCfg.DayRange) * night
			local flicker = 1 + LightCfg.Flicker * 2 * math.noise(now * LightCfg.FlickerSpeed, holder.seed)
			light.Brightness = brightness * grow * flicker
			light.Range = math.max(range * (0.4 + 0.6 * grow), 1)
		end
	end
	local fire = holder.fire
	if fire then
		local on = holder.isLocal or holder.fireOn
		if fire.Enabled ~= on then
			fire.Enabled = on
		end
		if ignite < 1 then
			fire.Heat = Torch.Fire.Heat * grow
		elseif fire.Heat ~= Torch.Fire.Heat then
			fire.Heat = Torch.Fire.Heat
		end
	end
end

-- Recorte para celular: solo las antorchas ajenas más cercanas alumbran.
local function refreshCull()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local others: { { holder: Holder, distance: number } } = {}
	for _, holder in holders do
		if not holder.isLocal then
			local handle = holder.tool:FindFirstChild("Handle")
			local distance = if handle and handle:IsA("BasePart") then (handle.Position - origin).Magnitude else math.huge
			table.insert(others, { holder = holder, distance = distance })
		end
	end
	table.sort(others, function(a, b)
		return a.distance < b.distance
	end)
	for index, entry in others do
		entry.holder.lightOn = index <= Cull.MaxOtherLights and entry.distance <= Cull.LightDistance
		entry.holder.fireOn = entry.distance <= Cull.FireDistance
	end
end

---------------------------------------------------------------- quién la trae

local function stop(tool: Tool)
	local holder = holders[tool]
	if not holder then
		return
	end
	holders[tool] = nil
	for _, connection in holder.connections do
		connection:Disconnect()
	end
	-- Regresa el hombro a como estaba.
	local motor = holder.motor
	if motor and holder.base and motor.Parent then
		motor.C0 = holder.base
	end
end

local function start(character: Model, tool: Tool, animate: boolean)
	if holders[tool] then
		return
	end
	local motor = shoulderOf(character)
	local holder: Holder = {
		character = character,
		tool = tool,
		isLocal = character == Players.LocalPlayer.Character,
		started = if animate then os.clock() else os.clock() - 10,
		seed = math.random() * 1000,
		motor = motor,
		base = if motor then motor.C0 else nil,
		applied = nil,
		light = nil,
		fire = nil,
		lightOn = true,
		fireOn = true,
		connections = {},
	}
	holders[tool] = holder
	if motor then
		-- Si alguien más cambia el hombro (p. ej. Roblox al cambiar la escala
		-- del cuerpo), esa pasa a ser la base y la pose se pone encima.
		table.insert(
			holder.connections,
			motor:GetPropertyChangedSignal("C0"):Connect(function()
				local applied = holder.applied
				if holders[tool] == holder and not (applied and nearlySame(motor.C0, applied)) then
					holder.base = motor.C0
					holder.applied = nil
				end
			end)
		)
	end
	table.insert(
		holder.connections,
		tool.AncestryChanged:Connect(function()
			if tool.Parent ~= character then
				stop(tool)
			end
		end)
	)
	if animate then
		updateEffects(holder, holder.started)
	end
	refreshCull()
end

local function isTorch(instance: Instance): boolean
	return instance:IsA("Tool") and instance:GetAttribute("Objeto") == Torch.ItemId
end

local function watchCharacter(character: Model, animate: boolean)
	for _, child in character:GetChildren() do
		if isTorch(child) then
			start(character, child :: Tool, animate)
		end
	end
	character.ChildAdded:Connect(function(child)
		if isTorch(child) then
			start(character, child :: Tool, true)
		end
	end)
end

local function watchPlayer(player: Player)
	local character = player.Character
	if character then
		-- ya la traía cuando llegamos: sin el gesto de sacarla
		watchCharacter(character, false)
	end
	player.CharacterAdded:Connect(function(character)
		watchCharacter(character, true)
	end)
end

---------------------------------------------------------------- ciclo

function TorchController.Start()
	night = if Clock.AreLightsOn() then 1 else 0
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	local sinceCull = 0
	RunService.Heartbeat:Connect(function(dt)
		local targetNight = if Clock.AreLightsOn() then 1 else 0
		night += (targetNight - night) * (1 - math.exp(-dt * 1.5))
		if next(holders) == nil then
			return
		end
		local now = os.clock()

		sinceCull += dt
		if sinceCull >= Cull.CheckEvery then
			sinceCull = 0
			refreshCull()
		end

		for tool, holder in holders do
			if not tool.Parent then
				stop(tool)
				continue
			end
			setPose(holder, poseAngle(now - holder.started))
			updateEffects(holder, now)
		end
	end)
end

return TorchController
