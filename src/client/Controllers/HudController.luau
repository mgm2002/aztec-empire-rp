--!strict
-- HudController (pieza E): todo lo que el jugador ve siempre en pantalla.
--
--   arriba al centro    Alegría de los Dioses y Reputación del Imperio
--   arriba a la derecha cacao (en la franja de la barra de Roblox)
--   abajo a la izquierda retrato, vida, energía, rol, edad y necesidades
--   debajo de las barras los avisos del servidor
--
-- En teléfono el panel del jugador sube a la esquina de arriba a la
-- izquierda, porque abajo van el joystick y el botón de salto.
--
-- Todo se crea por código y solo LEE estado:
--   rol       -> player.Team (Config.Roles)
--   vida      -> Humanoid.Health
--   jugador   -> atributos del Player (Shared.PlayerState)
--   imperio   -> Shared.GameState (GodsJoy, Reputation)
-- Mientras los servicios no existan se muestran los valores iniciales;
-- cuando lleguen, el HUD se actualiza solo.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local PlayerPanel = require(script.Parent.Parent.UI.PlayerPanel)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make

local HudController = {}

local EMPIRE_MAX = 100
local TOAST_SECONDS = 4

local roleByTeam: { [string]: any } = {}
for _, role in Config.Roles.List do
	roleByTeam[role.Team] = role
end

local toastLabel: TextLabel? = nil
local toastToken = 0
local pendingToast: string? = nil -- aviso que llegó antes de crear el HUD

-- 1250 -> "1,250"
local function formatNumber(value: number): string
	local text = tostring(math.floor(math.abs(value)))
	local count: number
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return if value < 0 then "-" .. text else text
end

-- Muestra un aviso debajo de las barras del imperio durante unos segundos.
function HudController.ShowToast(text: string)
	local toast = toastLabel
	if not toast then
		pendingToast = text
		return
	end
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(TOAST_SECONDS, function()
		if token == toastToken then
			toast.Visible = false
		end
	end)
end

function HudController.Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	-- La barra de vida de Roblox sobra: la vida va en el panel del jugador.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	------------------------------------------------- barras del imperio

	local function empireHalf(icon: string, titleKey: string, color: Color3, x: UDim): (Frame, Kit.Bar)
		local bar = Kit.bar(color, 14)
		bar.Track.Position = UDim2.fromOffset(46, 20)
		bar.Track.Size = UDim2.new(1, -46, 0, 22)
		local half = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(x.Scale, x.Offset, 0, 10),
			Size = UDim2.new(0.5, -22, 1, -20),
			ZIndex = 2,
		}, {
			Kit.label({
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(40, 40),
				Text = icon,
				TextSize = 32,
				TextStrokeTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}),
			Kit.label({
				Name = "Title",
				Position = UDim2.fromOffset(46, 0),
				Size = UDim2.new(1, -46, 0, 16),
				Text = Strings.Get(titleKey),
				TextColor3 = Theme.Gold,
				TextSize = 13,
				ZIndex = 2,
			}),
			bar.Track,
		} :: { any })
		return half, bar
	end

	local godsHalf, godsBar = empireHalf("🌞", "HUD_GODS", Theme.Gods, UDim.new(0, 14))
	local repHalf, repBar = empireHalf("🦅", "HUD_REPUTATION", Theme.Reputation, UDim.new(0.5, 8))

	local topGreca = Kit.greca(7)
	topGreca.AnchorPoint = Vector2.new(0.5, 0.5)
	topGreca.Position = UDim2.fromScale(0.5, 0)

	local topScale = make("UIScale", {})
	local topPanel = Kit.panel({
		Name = "Empire",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(540, 68),
	})
	for _, child in
		{
			topScale,
			godsHalf,
			repHalf,
			topGreca,
			make("Frame", { -- separador
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Theme.GoldDark,
				BorderSizePixel = 0,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0, 2, 1, -22),
				ZIndex = 2,
			}),
		} :: { any }
	do
		child.Parent = topPanel
	end

	-------------------------------------------------------------- cacao

	local cacaoLabel = Kit.label({
		Name = "Amount",
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -46, 1, 0),
		TextColor3 = Theme.Gold,
		TextSize = 18,
		ZIndex = 2,
	})
	local cacaoDelta = Kit.label({
		Name = "Delta",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 1, 6),
		Size = UDim2.fromOffset(200, 22),
		TextSize = 18,
		TextStrokeTransparency = 0.3,
		TextTransparency = 1,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 2,
	})
	local cacaoScale = make("UIScale", {})
	local cacaoPanel = Kit.panel({
		Name = "Cacao",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(176, 38),
	})
	for _, child in
		{
			cacaoScale,
			cacaoLabel,
			cacaoDelta,
			make("Frame", { -- semilla de cacao
				Name = "Bean",
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundColor3 = Theme.Cacao,
				BorderSizePixel = 0,
				Position = UDim2.new(1, -16, 0.5, 0),
				Rotation = 30,
				Size = UDim2.fromOffset(12, 19),
				ZIndex = 2,
			}, { Kit.corner(6), make("UIStroke", { Color = Theme.Gold, Thickness = 1.5 }) }),
		} :: { any }
	do
		child.Parent = cacaoPanel
	end

	------------------------------------------------- panel del jugador

	local panel = PlayerPanel.new()
	local playerPanel = panel.Frame
	local playerScale = panel.Scale
	-- Si el panel ya trae su casilla de cacao, sobra el de arriba a la derecha.
	cacaoPanel.Visible = not panel.HasCacao
	if panel.HasCacao then
		cacaoDelta.AnchorPoint = Vector2.new(1, 1)
		cacaoDelta.Position = UDim2.new(0.77, 0, 1, 8)
		cacaoDelta.Parent = playerPanel
	end

	-------------------------------------------------------------- aviso

	local toastScale = make("UIScale", {})
	local toast = Kit.label({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.Stone,
		BackgroundTransparency = Theme.PanelTransparency,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	for _, child in
		{
			toastScale,
			Kit.corner(8),
			make("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Theme.Gold,
				Thickness = 1.5,
			}),
			make("UIPadding", {
				PaddingBottom = UDim.new(0, 9),
				PaddingLeft = UDim.new(0, 16),
				PaddingRight = UDim.new(0, 16),
				PaddingTop = UDim.new(0, 9),
			}),
			make("UISizeConstraint", { MaxSize = Vector2.new(440, math.huge) }),
		} :: { any }
	do
		child.Parent = toast
	end
	toastLabel = toast

	local gui = make("ScreenGui", {
		Name = "HUD",
		DisplayOrder = 10,
		IgnoreGuiInset = false, -- (0, 0) queda debajo de la barra de Roblox
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, { topPanel, cacaoPanel, playerPanel, toast } :: { any })

	------------------------------------------------ tamaño y acomodo

	-- Diseñado para 800 px de alto; en pantallas chicas todo se encoge.
	local function layout()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local viewport = camera.ViewportSize
		local scale = math.clamp(viewport.Y / 800, 0.62, 1.25)
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

		-- Las barras del imperio no pasan de la mitad del ancho de la pantalla.
		local top = math.min(scale, viewport.X * 0.5 / 540)
		topScale.Scale = top
		toastScale.Scale = scale
		toast.Position = UDim2.new(0.5, 0, 0, 10 + 68 * top + 10)

		-- El cacao va centrado en la franja de la barra de Roblox.
		local inset = GuiService:GetGuiInset()
		cacaoScale.Scale = math.min(scale, 1)
		cacaoPanel.Position = UDim2.new(1, -14, 0, if inset.Y > 0 then -inset.Y / 2 else 24)

		playerScale.Scale = if touch then math.min(scale, viewport.X * 0.3 / panel.BaseSize.X) else scale
		if touch then
			playerPanel.AnchorPoint = Vector2.new(0, 0)
			playerPanel.Position = UDim2.fromOffset(16, 10)
		else
			playerPanel.AnchorPoint = Vector2.new(0, 1)
			playerPanel.Position = UDim2.new(0, 18, 1, -14)
		end
	end

	local cameraConnection: RBXScriptConnection? = nil
	local function onCameraChanged()
		if cameraConnection then
			cameraConnection:Disconnect()
			cameraConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
		end
		layout()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(onCameraChanged)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(layout)
	onCameraChanged()

	------------------------------------------------------------ imperio

	local function bindEmpire(name: string, bar: Kit.Bar)
		local function update()
			local value = GameState.Get(name)
			value = if type(value) == "number" then math.clamp(value, 0, EMPIRE_MAX) else 0
			Kit.setFill(bar, value / EMPIRE_MAX)
			bar.Text.Text = Strings.Get("HUD_PERCENT", { value = math.floor(value + 0.5) })
		end
		GameState.Changed(name):Connect(update)
		update()
	end
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		bindEmpire("GodsJoy", godsBar)
		bindEmpire("Reputation", repBar)
	end)

	--------------------------------------------------------- rol y edad

	local function updateRole()
		local team = player.Team
		local role = if team then roleByTeam[team.Name] else nil
		role = role or Config.Roles.ById[Config.Roles.StartingRole]
		panel.SetRole(Strings.Get(role.Name), math.floor(PlayerState.Get(player, "Age")), role.Color)
	end
	player:GetPropertyChangedSignal("Team"):Connect(updateRole)
	PlayerState.Changed(player, "Age"):Connect(updateRole)
	updateRole()

	-------------------------------------------------------------- cacao

	local lastCacao = PlayerState.Get(player, "Cacao")
	local deltaTween: Tween? = nil
	local function updateCacao()
		local now = PlayerState.Get(player, "Cacao")
		cacaoLabel.Text = Strings.Get("HUD_CACAO", { amount = formatNumber(now) })
		panel.SetCacao(formatNumber(now))
		if now ~= lastCacao then
			local delta = now - lastCacao
			local key = if delta > 0 then "CACAO_GAINED" else "CACAO_SPENT"
			if deltaTween then
				deltaTween:Cancel()
			end
			cacaoDelta.Text = Strings.Get(key, { amount = formatNumber(math.abs(delta)) })
			cacaoDelta.TextColor3 = if delta > 0 then Theme.Good else Theme.Bad
			cacaoDelta.TextTransparency = 0
			cacaoDelta.TextStrokeTransparency = 0.3
			local tween = TweenService:Create(
				cacaoDelta,
				TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.2),
				{ TextTransparency = 1, TextStrokeTransparency = 1 }
			)
			deltaTween = tween
			tween:Play()
		end
		lastCacao = now
	end
	PlayerState.Changed(player, "Cacao"):Connect(updateCacao)
	updateCacao()

	-------------------------------------------------------- necesidades

	for id, info in Config.Needs.Bars :: { [string]: any } do
		local drains = info.Amount < 0 -- Wisdom sube, no avisa cuando está baja
		local function update()
			local value = PlayerState.Get(player, id)
			panel.SetNeed(id, value, Config.Needs.Max, drains and value <= Config.Needs.WarnBelow)
		end
		PlayerState.Changed(player, id):Connect(update)
		update()
	end

	--------------------------------------------------------------- vida

	local healthConnections: { RBXScriptConnection } = {}
	local function bindCharacter(character: Model)
		for _, connection in healthConnections do
			connection:Disconnect()
		end
		table.clear(healthConnections)

		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= character then
			return
		end
		local function update()
			local max = math.max(humanoid.MaxHealth, 1)
			panel.SetHealth(math.clamp(humanoid.Health, 0, max), max)
		end
		table.insert(healthConnections, humanoid.HealthChanged:Connect(update))
		table.insert(healthConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update))
		update()
	end
	panel.SetHealth(100, 100)
	player.CharacterAdded:Connect(bindCharacter)

	-- Retrato: la cara del avatar del jugador.
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(
				math.max(player.UserId, 1),
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size150x150
			)
		end)
		if ok and type(image) == "string" then
			panel.Portrait.Image = image
		end
	end)

	gui.Parent = playerGui

	if pendingToast then
		HudController.ShowToast(pendingToast)
		pendingToast = nil
	end
	if player.Character then
		bindCharacter(player.Character)
	end
end

return HudController
