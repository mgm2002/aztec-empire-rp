--!strict
-- MiningController: lo que ve y hace el jugador en la minería (MiningService)
-- y en el barquero (BarqueroService).
--
--   * Poza del Arroyo del Oro: al pararte dentro de una (etiqueta PozaOro) sale
--     el aviso "[E] Lavar arena" junto a ti; también sirve el clic o tocar con
--     la batea en la mano. Mientras lavas no te mueves.
--   * "¡Brilla algo!": botón grande con barra que se vacía en 1.5 s; [E], clic
--     o tocar para tomarlo.
--   * Cantera: cuando una veta se rompe, saltan piedras y suena (lo ven todos).
--   * Barquero: pantalla negra con "Viajando en canoa..." mientras viajas.
--
-- Solo pide; el servidor revisa todo y lleva los tiempos.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local Mining = require(Shared.Config.Mining)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Placer = Mining.Placer
local Quarry = Mining.Quarry

local MiningController = {}

local player = Players.LocalPlayer
local BUSY_ACTIONS = { Batea = true, BateaAlzar = true, SubirCanoa = true }

local function request(op: string)
	Remotes.Get("RequestAction"):FireServer("Mineria", { op = op })
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playSound(id: string, parent: Instance, speed: number?, volume: number?)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed or 1
	sound.Volume = volume or 0.6
	sound.RollOffMaxDistance = 90
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 4)
end

---------------------------------------------------------------- quieto

-- Controles del jugador (PlayerModule); si no se puede, nada.
local controls: any = nil
local function getControls(): any
	if controls then
		return controls
	end
	local ok, result = pcall(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
		return (require :: any)(module):GetControls()
	end)
	if ok then
		controls = result
	end
	return controls
end

local frozen = false
local function setFrozen(on: boolean)
	if frozen == on then
		return
	end
	frozen = on
	local c = getControls()
	if c then
		pcall(function()
			if on then
				c:Disable()
			else
				c:Enable()
			end
		end)
	end
end

local traveling = false
local refreshToken = 0
local function refreshFrozen()
	local character = player.Character
	local action = character and ActionAnim.Current(character)
	local busyNow = action ~= nil and BUSY_ACTIONS[action] == true
	setFrozen(traveling or busyNow)
	-- Las acciones con duración no avisan al terminar: se vuelve a revisar.
	local left = if busyNow and character then ActionAnim.Remaining(character) else nil
	if left then
		refreshToken += 1
		local token = refreshToken
		task.delay(left + 0.05, function()
			if token == refreshToken then
				refreshFrozen()
			end
		end)
	end
end

---------------------------------------------------------------- pozas

local washPrompt: ProximityPrompt? = nil

local function insidePool(position: Vector3): boolean
	for _, pool in Tagged.Get(Placer.Tag) do
		if pool:IsA("BasePart") then
			local p = pool.CFrame:PointToObjectSpace(position)
			local half = pool.Size / 2
			-- Un poco más estricto que el servidor, para que no diga "no estás en la poza".
			local margin = Placer.Margin - 1
			if
				math.abs(p.X) <= half.X + margin
				and math.abs(p.Z) <= half.Z + margin
				and p.Y >= -half.Y - 5
				and p.Y <= half.Y + 7
			then
				return true
			end
		end
	end
	return false
end

local function busy(): boolean
	local character = player.Character
	local action = character and ActionAnim.Current(character)
	return action ~= nil and BUSY_ACTIONS[action] == true or player:GetAttribute("Brilla") ~= nil
end

local function dropWashPrompt()
	local prompt = washPrompt
	washPrompt = nil
	if prompt then
		local holder = prompt.Parent
		prompt:Destroy()
		if holder and holder:IsA("Attachment") then
			holder:Destroy()
		end
	end
end

local function ensureWashPrompt(root: BasePart)
	local prompt = washPrompt
	if prompt and prompt.Parent and prompt.Parent.Parent == root then
		return
	end
	dropWashPrompt()
	local attachment = Instance.new("Attachment")
	attachment.Name = "LavarAviso"
	attachment.Position = Vector3.new(0, -1, -1.5)
	attachment.Parent = root
	local created = Instance.new("ProximityPrompt")
	created.Name = "LavarPrompt"
	created.ActionText = Strings.Get("MINE_WASH")
	created.ObjectText = Strings.Get("MINE_POOL_OBJECT")
	created.MaxActivationDistance = 12
	created.RequiresLineOfSight = false
	created.Triggered:Connect(function()
		request("lavar")
	end)
	created.Parent = attachment
	washPrompt = created
end

local function poolLoop()
	while true do
		task.wait(0.2)
		local root = rootPart()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and insidePool(root.Position) then
			ensureWashPrompt(root)
			local prompt = washPrompt
			if prompt then
				local want = not busy()
				if prompt.Enabled ~= want then
					prompt.Enabled = want
				end
			end
		elseif washPrompt then
			dropWashPrompt()
		end
	end
end

-- Clic o toque con la batea en la mano, dentro de una poza.
local function watchTool(tool: Instance)
	if not tool:IsA("Tool") or tool:GetAttribute("Objeto") ~= Placer.Tool then
		return
	end
	(tool :: Tool).Activated:Connect(function()
		local root = rootPart()
		if root and insidePool(root.Position) and not busy() then
			request("lavar")
		end
	end)
end

---------------------------------------------------------------- ¡brilla algo!

local shineGui: ScreenGui? = nil
local shineFill: Frame? = nil
local shineButton: TextButton? = nil
local shineTween: Tween? = nil

local function grab()
	if player:GetAttribute("Brilla") ~= nil then
		request("tomar")
		if shineGui then
			shineGui.Enabled = false
		end
	end
end

local function buildShine(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "MineriaBrilla",
		DisplayOrder = 30,
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	})
	local button = Codex.button(Strings.Get("MINE_SHINE"), Codex.Theme.Gold, UDim2.fromOffset(340, 86), grab)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.62)
	button.TextSize = 26
	button.FontFace = Codex.Theme.FontTitle
	make("UIScale", { Parent = button })
	local track = make("Frame", {
		Name = "Barra",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Codex.INK,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(0.86, 0, 0, 8),
		ZIndex = 4,
		Parent = button,
	})
	local fill = make("Frame", {
		Name = "Relleno",
		BackgroundColor3 = Codex.SEAL_RED,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = track,
	})
	button.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
	shineFill = fill
	shineButton = button
	return screen
end

local function onShineChanged()
	local mineral = player:GetAttribute("Brilla")
	if type(mineral) ~= "string" then
		if shineGui then
			shineGui.Enabled = false
		end
		ContextActionService:UnbindAction("MineriaTomar")
		return
	end
	if not shineGui then
		shineGui = buildShine()
	end
	local screen = shineGui :: ScreenGui
	local untilTime = player:GetAttribute("BrillaHasta")
	local left = if type(untilTime) == "number"
		then math.max(0.1, untilTime - Workspace:GetServerTimeNow())
		else Placer.GrabSeconds
	local fill = shineFill
	if fill then
		if shineTween then
			shineTween:Cancel()
		end
		fill.Size = UDim2.fromScale(1, 1)
		local tween =
			TweenService:Create(fill, TweenInfo.new(left, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
		shineTween = tween
		tween:Play()
	end
	local button = shineButton
	if button then
		local scale = button:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = 0.6
			TweenService
				:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
		end
	end
	screen.Enabled = true
	local root = rootPart()
	if root then
		playSound(Mining.Sounds.Sparkle, root, 1.3, 0.5)
	end
	ContextActionService:BindActionAtPriority("MineriaTomar", function(_name, state)
		if state == Enum.UserInputState.Begin then
			grab()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
end

---------------------------------------------------------------- vetas

local function burst(vein: Instance)
	local anchor: BasePart? = nil
	local at: Vector3
	if vein:IsA("Model") then
		anchor = (vein :: Model).PrimaryPart or vein:FindFirstChildWhichIsA("BasePart", true)
		at = (vein :: Model):GetBoundingBox().Position
	elseif vein:IsA("BasePart") then
		anchor = vein :: BasePart
		at = (vein :: BasePart).Position
	else
		return
	end
	local camera = Workspace.CurrentCamera
	if not anchor or not camera or (camera.CFrame.Position - at).Magnitude > 160 then
		return
	end
	local id = vein:GetAttribute("Mineral")
	local mineral = if type(id) == "string" then Mining.MineralsById[id] else nil
	local holder = Instance.new("Attachment")
	holder.Name = "VetaRota"
	holder.Parent = anchor
	holder.WorldPosition = at
	local emitter = make("ParticleEmitter", {
		Acceleration = Vector3.new(0, -45, 0),
		Color = ColorSequence.new(
			if mineral then mineral.Color else Color3.fromRGB(90, 80, 72),
			Color3.fromRGB(120, 106, 94)
		),
		Drag = 1,
		EmissionDirection = Enum.NormalId.Top,
		Enabled = false,
		Lifetime = NumberRange.new(0.6, 1.1),
		Rate = 0,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		Size = NumberSequence.new(0.45, 0.25),
		Speed = NumberRange.new(10, 20),
		SpreadAngle = Vector2.new(70, 70),
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Parent = holder,
	})
	local dust = make("ParticleEmitter", {
		Color = ColorSequence.new(Color3.fromRGB(170, 156, 138)),
		Enabled = false,
		Lifetime = NumberRange.new(1, 1.6),
		Rate = 0,
		Size = NumberSequence.new(1.5, 4),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(180, 180),
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Transparency = NumberSequence.new(0.4, 1),
		Parent = holder,
	})
	emitter:Emit(24)
	dust:Emit(10)
	playSound(Mining.Sounds.Break, holder, Mining.Sounds.BreakSpeed, 0.8)
	Debris:AddItem(holder, 3)
end

local function watchVein(vein: Instance)
	vein:GetAttributeChangedSignal("Rota"):Connect(function()
		if vein:GetAttribute("Rota") == true then
			burst(vein)
		end
	end)
end

---------------------------------------------------------------- viaje en canoa

local travelGui: ScreenGui? = nil
local travelShade: Frame? = nil
local travelLabel: TextLabel? = nil
local travelToken = 0

local function buildTravel(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "ViajeCanoa",
		DisplayOrder = 50,
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	})
	local shade = make("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = screen,
	})
	local label = Codex.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		FontFace = Codex.Theme.FontTitle,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.9, 0, 0, 60),
		Text = "",
		TextColor3 = Codex.CREAM,
		TextSize = 34,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = shade,
	})
	travelShade = shade
	travelLabel = label
	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function onTravelChanged()
	local fromTime = player:GetAttribute("ViajeDesde")
	local toTime = player:GetAttribute("ViajeHasta")
	local dock = player:GetAttribute("ViajeA")
	travelToken += 1
	local token = travelToken
	if type(fromTime) ~= "number" or type(toTime) ~= "number" then
		traveling = false
		refreshFrozen()
		local shade, label = travelShade, travelLabel
		if travelGui and shade and label then
			local fade = TweenInfo.new(0.5)
			TweenService:Create(shade, fade, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
			task.delay(0.55, function()
				if token == travelToken and travelGui then
					travelGui.Enabled = false
				end
			end)
		end
		return
	end
	traveling = true
	refreshFrozen()
	if not travelGui then
		travelGui = buildTravel()
	end
	local screen = travelGui :: ScreenGui
	local shade = travelShade :: Frame
	local label = travelLabel :: TextLabel
	local dockKey = if type(dock) == "string" then "BARQ_DOCK_" .. string.upper(dock) else ""
	label.Text = Strings.Get("BARQ_TRAVELING", { dock = if Strings.Has(dockKey) then Strings.Get(dockKey) else "" })
	-- Se va a negro cuando el personaje ya subió a la canoa.
	task.delay(math.max(0, fromTime - Workspace:GetServerTimeNow()), function()
		if token ~= travelToken then
			return
		end
		screen.Enabled = true
		shade.BackgroundTransparency = 1
		label.TextTransparency = 1
		local fade = TweenInfo.new(0.5)
		TweenService:Create(shade, fade, { BackgroundTransparency = 0 }):Play()
		TweenService:Create(label, fade, { TextTransparency = 0 }):Play()
	end)
end

---------------------------------------------------------------- ciclo

local function onCharacter(character: Model)
	dropWashPrompt()
	setFrozen(false)
	character:GetAttributeChangedSignal(ActionAnim.NameAttribute):Connect(refreshFrozen)
	for _, child in character:GetChildren() do
		watchTool(child)
	end
	character.ChildAdded:Connect(watchTool)
end

function MiningController.Start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
	player:GetAttributeChangedSignal("Brilla"):Connect(onShineChanged)
	player:GetAttributeChangedSignal("ViajeDesde"):Connect(onTravelChanged)
	player:GetAttributeChangedSignal("ViajeHasta"):Connect(onTravelChanged)
	Tagged.Each(Quarry.Tag, watchVein)
	task.spawn(poolLoop)
end

return MiningController
