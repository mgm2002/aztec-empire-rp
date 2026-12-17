--!strict
-- LivestockController: los animales del Corral en las casas (Maxi, 17-dic;
-- Config.Livestock; servidor: LivestockService).
--
-- El servidor deja cada animal quieto en su lugar (atributo Home, Species,
-- State, OwnerId...). Aquí, en cada cliente:
--   * se mueven solos (paseo corto alrededor de su lugar, brincos del conejo):
--     no cuesta nada al servidor y solo se anima lo que está cerca de la cámara;
--   * los animales PROPIOS tienen un [E] (alimentar / cosechar) y un globito
--     ("Hungry" / "Ready!") sobre la cabeza. Los de otros se ven pero no se tocan.
--
-- Solo pide RequestAction("Corral", { op = "cuidar", animal = AnimalId }); el
-- servidor revisa dueño, distancia, comida en la mano y espacio en la barra.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)

local L = Config.Livestock
local W = L.Wander

local LivestockController = {}

local player = Players.LocalPlayer
local rng = Random.new()

type Tracked = {
	model: Model,
	home: Vector3,
	offset: Vector3, -- dónde está respecto a su lugar (plano)
	target: Vector3,
	yaw: number,
	nextPick: number,
	hop: boolean, -- el conejo avanza a brincos
	phase: number,
	prompt: ProximityPrompt?,
	bubble: TextLabel?,
	stageSeen: number,
}

local tracked: { [Model]: Tracked } = {}

local function colorOf(state: string): Color3
	return if state == "ready" then Color3.fromRGB(70, 150, 70) else Color3.fromRGB(200, 120, 40)
end

local function updateOwnUi(item: Tracked)
	local state = item.model:GetAttribute("State")
	local prompt = item.prompt
	if prompt then
		prompt.ActionText = if state == "ready"
			then Strings.Get("CORRAL_PROMPT_COLLECT")
			elseif state == "hungry" then Strings.Get("CORRAL_PROMPT_FEED")
			else Strings.Get("CORRAL_PROMPT_CHECK")
	end
	local bubble = item.bubble
	if bubble and type(state) == "string" then
		bubble.Visible = state ~= "growing"
		bubble.Text = if state == "ready" then Strings.Get("CORRAL_BUBBLE_READY") else Strings.Get("CORRAL_BUBBLE_HUNGRY")
		bubble.TextColor3 = colorOf(state)
		local board = bubble.Parent
		if board and board:IsA("BillboardGui") then
			board.StudsOffsetWorldSpace = Vector3.new(0, 1.2 + 2.2 * item.model:GetScale(), 0)
		end
	end
end

local function makeOwnUi(item: Tracked)
	local model = item.model
	local root = model.PrimaryPart
	local id = model:GetAttribute("AnimalId")
	if not (root and type(id) == "number") then
		return
	end
	local speciesId = model:GetAttribute("Species")
	local species = if type(speciesId) == "string" then L.SpeciesById[speciesId] else nil

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "AnimalCorralPrompt"
	prompt.ObjectText = if species then Strings.Get(species.Name) else ""
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 40)
	prompt.Triggered:Connect(function()
		Remotes.Get("RequestAction"):FireServer("Corral", { op = "cuidar", animal = id })
	end)
	prompt.Parent = root
	item.prompt = prompt

	local board = Instance.new("BillboardGui")
	board.Name = "AnimalCorralAviso"
	board.Size = UDim2.fromOffset(90, 24)
	board.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	board.AlwaysOnTop = false
	board.MaxDistance = 60
	board.Adornee = root
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Visible = false
	label.Parent = board
	board.Parent = root
	item.bubble = label
	updateOwnUi(item)
end

local function track(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local model = instance
	local home = model:GetAttribute("Home")
	if typeof(home) ~= "Vector3" then
		-- Todavía no llegan los atributos: se espera un momento.
		task.defer(function()
			if model.Parent and not tracked[model] then
				track(model)
			end
		end)
		return
	end
	local speciesId = model:GetAttribute("Species")
	local species = if type(speciesId) == "string" then L.SpeciesById[speciesId] else nil
	local _, startYaw = model:GetPivot():ToEulerAnglesYXZ()
	local item: Tracked = {
		model = model,
		home = home,
		offset = Vector3.zero,
		target = Vector3.zero,
		yaw = startYaw,
		nextPick = os.clock() + rng:NextNumber() * 3,
		hop = species ~= nil and species.Kind == "rabbit",
		phase = rng:NextNumber() * 6.28,
		prompt = nil,
		bubble = nil,
		stageSeen = 0,
	}
	tracked[model] = item
	if model:GetAttribute("OwnerId") == player.UserId then
		makeOwnUi(item)
		model:GetAttributeChangedSignal("State"):Connect(function()
			updateOwnUi(item)
		end)
		model:GetAttributeChangedSignal("Stage"):Connect(function()
			updateOwnUi(item)
		end)
	end
	model.Destroying:Connect(function()
		tracked[model] = nil
	end)
end

local function step(item: Tracked, dt: number, now: number)
	if now >= item.nextPick then
		local angle = rng:NextNumber() * math.pi * 2
		local radius = rng:NextNumber() * W.Radius
		-- A veces se queda quieto picoteando.
		item.target = if rng:NextNumber() < 0.35
			then item.offset
			else Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		item.nextPick = now + W.PickSeconds[1] + rng:NextNumber() * (W.PickSeconds[2] - W.PickSeconds[1])
	end
	local delta = item.target - item.offset
	local distance = delta.Magnitude
	local bob = 0
	if distance > 0.05 then
		local scale = math.max(0.5, item.model:GetScale())
		local speed = W.Speed * (if item.hop then 1.8 else 1) * (0.5 + scale * 0.5)
		local move = math.min(distance, speed * dt)
		item.offset += delta.Unit * move
		-- El frente del modelo es -Z.
		local wanted = math.atan2(-delta.X, -delta.Z)
		local diff = (wanted - item.yaw + math.pi) % (math.pi * 2) - math.pi
		item.yaw += diff * math.min(1, dt * 8)
		bob = math.abs(math.sin(now * (if item.hop then 9 else 6) + item.phase)) * (if item.hop then 0.55 else 0.12) * scale
	end
	item.model:PivotTo(CFrame.new(item.home + item.offset + Vector3.new(0, bob, 0)) * CFrame.Angles(0, item.yaw, 0))
end

function LivestockController.Start()
	Tagged.Each(L.AnimalTag, track)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		accumulator += dt
		-- Lejos de la cámara se anima a 10 cuadros por segundo; cerca, a todos.
		local near = accumulator >= 0.1
		local now = os.clock()
		local eye = camera.CFrame.Position
		for _, item in tracked do
			local distance = (item.home - eye).Magnitude
			if distance <= W.ViewDistance and (distance <= 60 or near) then
				step(item, if distance <= 60 then dt else accumulator, now)
			end
		end
		if near then
			accumulator = 0
		end
	end)
end

return LivestockController
