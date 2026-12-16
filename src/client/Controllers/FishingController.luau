--!strict
-- FishingController: la pesca en el cliente (Maxi 15-dic; Config.Fishing).
--
-- Tu jugador:
--   * Con la red en la mano, clic (o toque) en el agua: pide lanzar ahí.
--     Con mouse se ve un aro en el agua donde caería la red (turquesa si
--     alcanza, rojo si está lejos).
--   * "¡JALA!" grande con su tiempo: clic, E, tocar la pantalla o R2/X del
--     control para jalar.
--   * Guardar la red (cambiar de casilla) recoge la red.
--
-- Todos los jugadores (efectos que ve cada cliente, leídos de los atributos
-- del personaje que pone FishingService): la red vuela en arco y cae
-- abierta, la cuerda de la mano a la red, anillos en el agua mientras
-- esperas, chapoteo y sonido cuando pican, la red regresa al jalar, el pez
-- se levanta un momento y el ajolote se regresa al agua con brillo.
-- Las poses del cuerpo las pone ActionAnim (Poses/Pesca*).
--
-- Solo pide; el servidor revisa y lleva el tiempo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)
local HudController = require(script.Parent.HudController)

local make = Kit.make
local Fishing = Config.Fishing

local FishingController = {}

local SPLASH_SOUND = "rbxasset://sounds/impact_water.mp3"
local EFFECT_RANGE = 260 -- studs: más lejos no se dibujan los efectos de otros
local NET_COLOR = Color3.fromRGB(196, 170, 120)
local ROPE_COLOR = Color3.fromRGB(150, 118, 76)
local RING_COLOR = Color3.fromRGB(236, 246, 246)

local player = Players.LocalPlayer
local effectsFolder: Folder? = nil

---------------------------------------------------------------- ayudas

local function effects(): Folder
	local current = effectsFolder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "EfectosPesca"
	created.Parent = Workspace
	effectsFolder = created
	return created
end

local function request(op: string, point: Vector3?)
	Remotes.Get("RequestAction"):FireServer("Pesca", { op = op, punto = point })
end

local function template(name: string): BasePart?
	local view = ReplicatedStorage:FindFirstChild("ObjetosVista")
	local found = view and view:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function handOf(character: Model, side: string): BasePart?
	local hand = character:FindFirstChild(side .. "Hand") or character:FindFirstChild(side .. " Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function bezier(a: Vector3, b: Vector3, c: Vector3, t: number): Vector3
	local u = 1 - t
	return a * (u * u) + b * (2 * u * t) + c * (t * t)
end

local function playSound(at: Vector3, volume: number)
	local holder = Instance.new("Part")
	holder.Name = "SonidoPesca"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(at)
	holder.Parent = effects()
	local sound = Instance.new("Sound")
	sound.SoundId = SPLASH_SOUND
	sound.Volume = volume
	sound.RollOffMaxDistance = 120
	sound.Parent = holder
	sound:Play()
	task.delay(3, function()
		holder:Destroy()
	end)
end

-- Gotas que saltan del agua (chapoteo).
local function splash(at: Vector3, amount: number)
	local holder = Instance.new("Part")
	holder.Name = "Chapoteo"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(at)
	holder.Parent = effects()
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(Color3.fromRGB(220, 240, 244))
	drops.LightEmission = 0.3
	drops.Lifetime = NumberRange.new(0.5, 0.9)
	drops.Speed = NumberRange.new(8, 16)
	drops.SpreadAngle = Vector2.new(35, 35)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Acceleration = Vector3.new(0, -40, 0)
	drops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
	drops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	drops.Rate = 0
	drops.Parent = holder
	drops:Emit(amount)
	task.delay(2, function()
		holder:Destroy()
	end)
end

-- Anillo que se abre en el agua y se desvanece.
local function ring(at: Vector3, fromRadius: number, toRadius: number, seconds: number)
	local holder = Instance.new("Part")
	holder.Name = "Anillo"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(at + Vector3.new(0, 0.06, 0))
	holder.Parent = effects()
	local adorn = Instance.new("CylinderHandleAdornment")
	adorn.Adornee = holder
	adorn.CFrame = CFrame.Angles(math.rad(90), 0, 0) -- el cilindro va en Z: acostarlo en el agua
	adorn.Color3 = RING_COLOR
	adorn.Height = 0.04
	adorn.Radius = fromRadius
	adorn.InnerRadius = math.max(0, fromRadius - 0.22)
	adorn.Transparency = 0.25
	adorn.Parent = holder
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		local t = math.clamp((os.clock() - start) / seconds, 0, 1)
		local radius = fromRadius + (toRadius - fromRadius) * (1 - (1 - t) * (1 - t))
		adorn.Radius = radius
		adorn.InnerRadius = math.max(0, radius - 0.22)
		adorn.Transparency = 0.25 + 0.75 * t
		if t >= 1 then
			if connection then
				connection:Disconnect()
			end
			holder:Destroy()
		end
	end)
end

-- Destellos de los dioses (al regresar el ajolote).
local function sparkle(at: Vector3)
	local holder = Instance.new("Part")
	holder.Name = "Brillo"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(at)
	holder.Parent = effects()
	local glow = Instance.new("ParticleEmitter")
	glow.Color = ColorSequence.new(Color3.fromRGB(120, 220, 236), Color3.fromRGB(255, 236, 160))
	glow.LightEmission = 1
	glow.Lifetime = NumberRange.new(0.8, 1.4)
	glow.Speed = NumberRange.new(2, 5)
	glow.SpreadAngle = Vector2.new(180, 180)
	glow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	glow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	glow.Rate = 0
	glow.Parent = holder
	glow:Emit(30)
	task.delay(2.5, function()
		holder:Destroy()
	end)
end

---------------------------------------------------------------- red y cuerda

type NetFx = {
	net: BasePart,
	rope: Beam?,
	handAttachment: Attachment?,
	ringThread: thread?,
	moving: RBXScriptConnection?,
	point: Vector3,
	size: Vector3,
}

local nets: { [Model]: NetFx } = {}
local held: { [Model]: BasePart } = {} -- pez o ajolote en la mano

local function newNet(): BasePart
	local look = template("Red_Lanzada")
	local net: BasePart
	if look then
		net = look:Clone()
	else
		local part = Instance.new("Part")
		part.Size = Vector3.new(6, 0.1, 6)
		part.Color = NET_COLOR
		part.Material = Enum.Material.Fabric
		net = part
	end
	net.Name = "Red"
	net.Anchored = true
	net.CanCollide = false
	net.CanQuery = false
	net.CanTouch = false
	net.CastShadow = false
	net.Transparency = math.max(net.Transparency, 0.15)
	return net
end

local function clearNet(character: Model)
	local fx = nets[character]
	nets[character] = nil
	if not fx then
		return
	end
	if fx.moving then
		fx.moving:Disconnect()
	end
	if fx.ringThread then
		pcall(task.cancel, fx.ringThread)
	end
	if fx.handAttachment then
		fx.handAttachment:Destroy()
	end
	fx.net:Destroy()
end

local function clearHeld(character: Model)
	local part = held[character]
	held[character] = nil
	if part then
		part:Destroy()
	end
end

-- La red vuela de la mano al punto en arco y cae abierta.
local function throwNet(character: Model, point: Vector3, seconds: number)
	clearNet(character)
	local hand = handOf(character, "Right")
	local from = if hand then hand.Position else point
	local net = newNet()
	local fullSize = net.Size
	net.Size = fullSize * 0.15
	net.CFrame = CFrame.new(from)
	net.Parent = effects()

	-- Cuerda de la mano a la red (cuelga un poco).
	local fx: NetFx = { net = net, point = point, size = fullSize }
	if hand then
		local a0 = Instance.new("Attachment")
		a0.Name = "CuerdaRed"
		a0.Parent = hand
		local a1 = Instance.new("Attachment")
		a1.Parent = net
		local rope = Instance.new("Beam")
		rope.Attachment0 = a0
		rope.Attachment1 = a1
		rope.Color = ColorSequence.new(ROPE_COLOR)
		rope.Width0 = 0.08
		rope.Width1 = 0.08
		rope.Segments = 12
		rope.CurveSize0 = -2
		rope.CurveSize1 = 1
		rope.FaceCamera = true
		rope.LightInfluence = 1
		rope.Parent = net
		fx.rope = rope
		fx.handAttachment = a0
	end
	nets[character] = fx

	local mid = (from + point) / 2 + Vector3.new(0, 4 + (point - from).Magnitude * 0.3, 0)
	local start = os.clock()
	local duration = math.max(0.3, seconds * 0.8) -- el brazo lanza primero
	local spin = math.random() * math.pi * 2
	fx.moving = RunService.Heartbeat:Connect(function()
		local t = math.clamp((os.clock() - start) / duration, 0, 1)
		local position = bezier(from, mid, point, t)
		local open = 0.15 + 0.85 * t * t
		net.Size = fullSize * Vector3.new(open, 1, open)
		net.CFrame = CFrame.new(position) * CFrame.Angles(0, spin + t * 2, 0)
		if t >= 1 and nets[character] == fx then
			if fx.moving then
				fx.moving:Disconnect()
				fx.moving = nil
			end
			net.CFrame = CFrame.new(point + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, spin + 2, 0)
			splash(point, 10)
			ring(point, 0.5, fullSize.X * 0.8, 1.2)
			playSound(point, 0.5)
		end
	end)
end

-- Anillos chicos cada tanto mientras se espera; la red flota y sube y baja.
local function waitRings(character: Model)
	local fx = nets[character]
	if not fx or fx.ringThread then
		return
	end
	fx.ringThread = task.spawn(function()
		while nets[character] == fx do
			ring(fx.point, 0.4, 3.2, 1.6)
			task.wait(1.3 + math.random() * 0.6)
		end
	end)
end

-- ¡Pican!: chapoteo, sonido, anillos grandes y la red se hunde a tirones.
local function bite(character: Model)
	local fx = nets[character]
	if not fx then
		return
	end
	splash(fx.point, 26)
	playSound(fx.point, 0.9)
	ring(fx.point, 0.6, 6, 0.9)
	ring(fx.point, 0.3, 4, 1.1)
	if fx.moving then
		fx.moving:Disconnect()
	end
	local base = fx.net.CFrame
	local start = os.clock()
	fx.moving = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		fx.net.CFrame = base * CFrame.new(0, -0.35 * math.abs(math.sin(t * 14)), 0)
	end)
end

-- La red regresa a la mano.
local function pullNet(character: Model, seconds: number)
	local fx = nets[character]
	if not fx then
		return
	end
	if fx.moving then
		fx.moving:Disconnect()
	end
	if fx.ringThread then
		pcall(task.cancel, fx.ringThread)
		fx.ringThread = nil
	end
	splash(fx.point, 14)
	local from = fx.net.Position
	local start = os.clock()
	fx.moving = RunService.Heartbeat:Connect(function()
		local hand = handOf(character, "Right")
		local to = if hand then hand.Position else from
		local t = math.clamp((os.clock() - start) / seconds, 0, 1)
		local mid = (from + to) / 2 + Vector3.new(0, 3, 0)
		fx.net.CFrame = CFrame.new(bezier(from, mid, to, t))
		local open = 1 - 0.85 * t
		fx.net.Size = fx.size * Vector3.new(open, 1, open)
		if t >= 1 then
			clearNet(character)
		end
	end)
end

-- El pez (o el ajolote) en la mano izquierda un momento.
local function holdFish(character: Model, model: string?): BasePart?
	clearHeld(character)
	local hand = handOf(character, "Left")
	local look = model and template(model)
	if not (hand and look) then
		return nil
	end
	local fish = look:Clone()
	fish.Name = "PezEnMano"
	fish.Anchored = false
	fish.CanCollide = false
	fish.CanQuery = false
	fish.CanTouch = false
	fish.Massless = true
	-- El lado más largo del pez queda colgando hacia abajo de la mano (las
	-- mallas de Blender lo traen en X; las provisionales, en Z).
	local size = fish.Size
	local long = size.Y
	local turn = CFrame.new()
	if size.X >= size.Y and size.X >= size.Z then
		long = size.X
		turn = CFrame.Angles(0, 0, math.rad(90))
	elseif size.Z >= size.Y then
		long = size.Z
		turn = CFrame.Angles(math.rad(90), 0, 0)
	end
	fish.CFrame = hand.CFrame * CFrame.new(0, -long / 2 - 0.3, 0) * turn
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = fish
	weld.Parent = fish
	fish.Parent = effects()
	held[character] = fish
	return fish
end

-- Soltar el ajolote: baja de la mano al agua, chapotea y brilla.
local function releaseAxolotl(character: Model, model: string?, point: Vector3?, seconds: number)
	local inHand = holdFish(character, model)
	if not inHand then
		if point then
			splash(point, 12)
			sparkle(point + Vector3.new(0, 1, 0))
		end
		return
	end
	local fish: BasePart = inHand
	task.delay(seconds * 0.55, function()
		if held[character] ~= fish then
			return
		end
		held[character] = nil
		local from = fish.Position
		local to = point or (from - Vector3.new(0, 3, 0))
		local weld = fish:FindFirstChildOfClass("WeldConstraint")
		if weld then
			weld:Destroy()
		end
		fish.Anchored = true
		local start = os.clock()
		local fall = seconds * 0.4
		local connection: RBXScriptConnection? = nil
		connection = RunService.Heartbeat:Connect(function()
			local t = math.clamp((os.clock() - start) / fall, 0, 1)
			fish.CFrame = CFrame.new(from:Lerp(to, t)) * CFrame.Angles(math.rad(90), 0, 0)
			fish.Transparency = t * 0.8
			if t >= 1 then
				if connection then
					connection:Disconnect()
				end
				splash(to, 12)
				ring(to, 0.4, 3, 1.2)
				sparkle(to + Vector3.new(0, 1, 0))
				fish:Destroy()
			end
		end)
	end)
end

---------------------------------------------------------------- estados de cada personaje

local function nearCamera(character: Model): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return true
	end
	return (character:GetPivot().Position - camera.CFrame.Position).Magnitude <= EFFECT_RANGE
end

local function secondsLeft(character: Model, fallback: number): number
	local untilTime = character:GetAttribute("PescaHasta")
	if type(untilTime) == "number" then
		return math.max(0.1, untilTime - Workspace:GetServerTimeNow())
	end
	return fallback
end

local function onState(character: Model)
	local state = character:GetAttribute("PescaEstado")
	if state == nil then
		clearNet(character)
		clearHeld(character)
		return
	end
	if not nearCamera(character) then
		return
	end
	local point = character:GetAttribute("PescaPunto")
	if state == "lanzar" and typeof(point) == "Vector3" then
		throwNet(character, point, secondsLeft(character, Fishing.CastSeconds))
	elseif state == "espera" then
		waitRings(character)
	elseif state == "pica" then
		bite(character)
	elseif state == "jalar" then
		pullNet(character, secondsLeft(character, Fishing.PullSeconds))
	elseif state == "mostrar" then
		clearNet(character)
		local model = character:GetAttribute("PescaPez")
		holdFish(character, if type(model) == "string" then model else nil)
	elseif state == "soltar" then
		clearNet(character)
		local model = character:GetAttribute("PescaPez")
		releaseAxolotl(
			character,
			if type(model) == "string" then model else nil,
			if typeof(point) == "Vector3" then point else nil,
			secondsLeft(character, Fishing.ReleaseSeconds)
		)
	end
end

local function watchCharacter(character: Model)
	character:GetAttributeChangedSignal("PescaEstado"):Connect(function()
		onState(character)
	end)
	character.Destroying:Connect(function()
		clearNet(character)
		clearHeld(character)
	end)
	if character:GetAttribute("PescaEstado") ~= nil then
		onState(character)
	end
end

local function watchPlayer(other: Player)
	other.CharacterAdded:Connect(watchCharacter)
	if other.Character then
		watchCharacter(other.Character)
	end
end

---------------------------------------------------------------- tu pesca: pantalla

local hintLabel: TextLabel? = nil
local hintFrame: Frame? = nil
local pullFrame: Frame? = nil
local pullBar: Frame? = nil
local pullScale: UIScale? = nil
local marker: Part? = nil
local markerAdorn: CylinderHandleAdornment? = nil

local function buildScreen()
	local gui = make("ScreenGui", {
		Name = "Pesca",
		DisplayOrder = 15,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	-- Indicación abajo (papel amate con tinta).
	local hint = make(
		"Frame",
		{
			Name = "Indicacion",
			AnchorPoint = Vector2.new(0.5, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Codex.SHEET_COLOR,
			BackgroundTransparency = 0.08,
			Position = UDim2.new(0.5, 0, 1, -118),
			Size = UDim2.fromOffset(0, 30),
			Visible = false,
		},
		{
			Kit.corner(6),
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
			make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		} :: { any }
	)
	local label = Codex.label({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Text = "",
		TextSize = 15,
	})
	label.Parent = hint
	hint.Parent = gui

	-- "¡JALA!" grande con la barra del tiempo.
	local scale = make("UIScale", {})
	local pull = make(
		"Frame",
		{
			Name = "Jala",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Codex.SHEET_COLOR,
			Position = UDim2.fromScale(0.5, 0.34),
			Size = UDim2.fromOffset(280, 110),
			Visible = false,
		},
		{
			Kit.corner(8),
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.SEAL_RED, Thickness = 4 }),
			scale,
		} :: { any }
	)
	local title = Codex.label({
		FontFace = Codex.Theme.FontTitle,
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 56),
		Text = Strings.Get("FISH_PULL"),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 54,
	})
	title.Parent = pull
	local sub = Codex.label({
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 0, 20),
		Text = Strings.Get(
			if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
				then "FISH_PULL_HOW_TOUCH"
				else "FISH_PULL_HOW"
		),
		TextSize = 14,
	})
	sub.Parent = pull
	local track = make("Frame", {
		BackgroundColor3 = Codex.PAPER_DARK,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 16, 1, -20),
		Size = UDim2.new(1, -32, 0, 8),
	}, { Kit.corner(4) })
	local bar = make("Frame", {
		BackgroundColor3 = Codex.SEAL_RED,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, { Kit.corner(4) })
	bar.Parent = track
	track.Parent = pull
	pull.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	hintLabel = label
	hintFrame = hint
	pullFrame = pull
	pullBar = bar
	pullScale = scale

	-- Aro de puntería en el agua (solo con mouse).
	local holder = Instance.new("Part")
	holder.Name = "PunteriaRed"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Parent = effects()
	local adorn = Instance.new("CylinderHandleAdornment")
	adorn.Adornee = holder
	adorn.CFrame = CFrame.Angles(math.rad(90), 0, 0)
	adorn.Height = 0.05
	adorn.Radius = 2.4
	adorn.InnerRadius = 2.1
	adorn.Transparency = 0.2
	adorn.Visible = false
	adorn.Parent = holder
	marker = holder
	markerAdorn = adorn
end

local function setHint(key: string?, args: { [string]: any }?)
	local frame, label = hintFrame, hintLabel
	if not (frame and label) then
		return
	end
	if key then
		label.Text = Strings.Get(key, args)
		frame.Visible = true
	else
		frame.Visible = false
	end
end

---------------------------------------------------------------- tu pesca: entrada

local netTool: Tool? = nil
local lastTouch: Vector2? = nil
local pullSent = false
local lastState: string? = nil

local function myCharacter(): Model?
	return player.Character
end

local function myState(): string?
	local character = myCharacter()
	local state = character and character:GetAttribute("PescaEstado")
	return if type(state) == "string" then state else nil
end

local function aimRay(fromTouch: boolean): Ray?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	if fromTouch and lastTouch then
		return camera:ScreenPointToRay(lastTouch.X, lastTouch.Y)
	end
	local mouse = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(mouse.X, mouse.Y)
end

-- Punto del agua donde apunta el jugador (o nil) y si está a su alcance.
local function aimPoint(fromTouch: boolean): (Vector3?, boolean)
	local ray = aimRay(fromTouch)
	local character = myCharacter()
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (ray and character and root) then
		return nil, false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, effects() }
	params.IgnoreWater = false
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	if not hit or hit.Material ~= Enum.Material.Water then
		return nil, false
	end
	return hit.Position, (hit.Position - root.Position).Magnitude <= Fishing.CastRange
end

local function tryPull()
	if myState() == "pica" and not pullSent then
		pullSent = true
		request("jalar")
	end
end

local function onActivated()
	local state = myState()
	if state == "pica" then
		tryPull()
		return
	end
	if state ~= nil then
		return -- esperando: no pasa nada
	end
	local touch = UserInputService.TouchEnabled and lastTouch ~= nil and not UserInputService.MouseEnabled
	local point, inRange = aimPoint(touch)
	if not point then
		HudController.ShowToast(Strings.Get("FISH_AIM_WATER"))
	elseif not inRange then
		HudController.ShowToast(Strings.Get("FISH_TOO_FAR", { n = Fishing.CastRange }))
	else
		request("lanzar", point)
	end
end

local function watchTool(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= Fishing.Tool then
		return
	end
	netTool = tool
	tool.Activated:Connect(onActivated)
	tool.AncestryChanged:Connect(function()
		if netTool == tool and tool.Parent ~= player.Character then
			netTool = nil
			local state = myState()
			if state == "lanzar" or state == "espera" or state == "pica" then
				request("recoger")
			end
		end
	end)
end

local function onMyCharacter(character: Model)
	netTool = nil
	for _, child in character:GetChildren() do
		watchTool(child)
	end
	character.ChildAdded:Connect(watchTool)
end

-- Cada cuadro: el aro de puntería, la indicación y el "¡JALA!".
local function update()
	local state = myState()
	local holding = netTool ~= nil and netTool.Parent == player.Character
	if state ~= lastState then
		-- Cada mordida nueva vuelve a mostrar el "¡JALA!".
		if state == "pica" then
			pullSent = false
		end
		lastState = state
	end

	-- Puntería (solo con mouse y sin pescar).
	local adorn = markerAdorn
	local holder = marker
	if adorn and holder then
		local show = false
		if holding and state == nil and UserInputService.MouseEnabled then
			local point, inRange = aimPoint(false)
			if point then
				holder.CFrame = CFrame.new(point + Vector3.new(0, 0.08, 0))
				adorn.Color3 = if inRange then Color3.fromRGB(56, 170, 160) else Color3.fromRGB(190, 60, 44)
				show = true
			end
		end
		adorn.Visible = show
	end

	-- Indicación.
	if state == "espera" or state == "lanzar" then
		setHint("FISH_HINT_WAIT")
	elseif state == nil and holding then
		setHint(
			if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
				then "FISH_HINT_CAST_TOUCH"
				else "FISH_HINT_CAST",
			{
				range = Fishing.CastRange,
			}
		)
	else
		setHint(nil)
	end

	-- "¡JALA!"
	local pull = pullFrame
	if pull then
		local biting = state == "pica"
		pull.Visible = biting and not pullSent
		if pull.Visible then
			local character = myCharacter()
			local left = if character then secondsLeft(character, 0) else 0
			if pullBar then
				pullBar.Size = UDim2.fromScale(math.clamp(left / Fishing.BiteWindow, 0, 1), 1)
			end
			if pullScale then
				pullScale.Scale = 1 + 0.06 * math.sin(os.clock() * 18)
			end
		end
	end
end

---------------------------------------------------------------- arranque

function FishingController.Start()
	buildScreen()

	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	player.CharacterAdded:Connect(onMyCharacter)
	if player.Character then
		onMyCharacter(player.Character)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.Touch then
			if not processed then
				lastTouch = Vector2.new(input.Position.X, input.Position.Y)
			end
		end
		if myState() ~= "pica" or UserInputService:GetFocusedTextBox() then
			return
		end
		-- Jalar: E (aunque haya un [E] cerca), clic, toque o R2/X del control.
		local key = input.KeyCode
		local kind = input.UserInputType
		if
			key == Enum.KeyCode.E
			or key == Enum.KeyCode.ButtonR2
			or key == Enum.KeyCode.ButtonX
			or ((kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) and not processed)
		then
			tryPull()
		end
	end)

	RunService.RenderStepped:Connect(update)
end

return FishingController
