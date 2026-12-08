--!strict
-- HudController (pieza E): la tarjeta de arriba al centro con el rol, el
-- cacao, la edad, la vida y las 5 necesidades, y los avisos debajo de ella.
-- Va al centro porque arriba a la izquierda se abre el chat de Roblox,
-- arriba a la derecha está la lista de jugadores y abajo están el joystick
-- y el botón de salto en teléfonos.
--
-- Todo se crea por código y solo LEE estado:
--   rol      -> player.Team (Config.Roles)
--   vida     -> Humanoid.Health
--   lo demás -> atributos del Player (ver Shared.PlayerState)
-- Mientras los servicios de edad, necesidades y roles no existan, se
-- muestran los valores iniciales; cuando lleguen, el HUD se actualiza solo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Theme = require(script.Parent.Parent.UI.Theme)

local HudController = {}

-- Orden de las necesidades en la tarjeta y su dibujo (emoji de Roblox).
local NEEDS = {
	{ Id = "Hunger", Icon = "🌽" },
	{ Id = "Thirst", Icon = "💧" },
	{ Id = "Energy", Icon = "⚡" },
	{ Id = "Cleanliness", Icon = "🛁" },
	{ Id = "Wisdom", Icon = "📜" },
}

local CARD_WIDTH = 264
local BAR_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TOAST_SECONDS = 4

local roleByTeam: { [string]: any } = {}
for _, role in Config.Roles.List do
	roleByTeam[role.Team] = role
end

local toastLabel: TextLabel? = nil
local toastToken = 0
local pendingToast: string? = nil -- aviso que llegó antes de crear el HUD

local function make(className: string, props: { [string]: any }, children: { any }?): any
	local instance = Instance.new(className) :: any
	for name, value in props do
		instance[name] = value
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	return instance
end

local function corner(radius: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function label(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = Theme.Font,
		TextColor3 = Theme.Text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for name, value in props do
		base[name] = value
	end
	return make("TextLabel", base)
end

-- 1250 -> "1,250"
local function formatNumber(value: number): string
	local text = tostring(math.floor(math.abs(value)))
	local count: number
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return if value < 0 then "-" .. text else text
end

local function setFill(fill: Frame, fraction: number)
	local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	TweenService:Create(fill, BAR_TWEEN, { Size = size }):Play()
end

local function bar(name: string, color: Color3, height: number, order: number): (Frame, Frame)
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, { corner(height / 2) })
	local track = make("Frame", {
		Name = name,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
	}, { corner(height / 2), fill })
	return track, fill
end

-- Muestra un aviso arriba al centro durante unos segundos.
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

	-- La barra de vida de Roblox sobra: la vida va en la tarjeta.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	---------------------------------------------------------------- tarjeta

	local roleDot = make("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.TextDim,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(10, 10),
	}, { corner(5) })
	local roleLabel = label({
		Name = "Role",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -16, 1, 0),
		TextSize = 15,
	})
	local roleRow = make("Frame", {
		Name = "RoleRow",
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 18),
	}, { roleDot, roleLabel })

	-- Semilla de cacao dibujada con un marco ovalado.
	local cacaoIcon = make("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Cacao,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0.5, 0),
		Rotation = 25,
		Size = UDim2.fromOffset(10, 15),
	}, { corner(5), make("UIStroke", { Color = Theme.Gold, Thickness = 1 }) })
	local cacaoLabel = label({
		Name = "Cacao",
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(0.6, -18, 1, 0),
		TextColor3 = Theme.Gold,
		TextSize = 20,
	})
	local cacaoDelta = label({
		Name = "Delta",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 22, 0.5, 0), -- flota a la derecha de la tarjeta
		Size = UDim2.fromOffset(160, 22),
		TextSize = 18,
		TextStrokeTransparency = 0.4,
		TextTransparency = 1,
		TextTruncate = Enum.TextTruncate.None,
	})
	local ageLabel = label({
		Name = "Age",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.4, 1),
		TextColor3 = Theme.TextDim,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local statRow = make("Frame", {
		Name = "StatRow",
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 22),
	}, { cacaoIcon, cacaoLabel, ageLabel, cacaoDelta })

	local healthTrack, healthFill = bar("Health", Theme.Health, 18, 3)
	local healthLabel = label({
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		TextSize = 13,
		TextStrokeTransparency = 0.6,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	})
	healthLabel.Parent = healthTrack

	local needsRow = make("Frame", {
		Name = "Needs",
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, 32),
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local needFills: { [string]: Frame } = {}
	for index, need in NEEDS do
		local track, fill = bar("Bar", Theme.Needs[need.Id], 7, 2)
		track.AnchorPoint = Vector2.new(0, 1)
		track.Position = UDim2.fromScale(0, 1)
		local tile = make("Frame", {
			Name = need.Id,
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Size = UDim2.new(0, 40, 1, 0),
		}, {
			label({
				Name = "Icon",
				Size = UDim2.new(1, 0, 0, 22),
				Text = need.Icon,
				TextSize = 18,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			track,
		} :: { any })
		tile.Parent = needsRow
		needFills[need.Id] = fill
	end

	local scale = make("UIScale", {})
	local card = make("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(CARD_WIDTH, 0),
	}, {
		scale,
		make("UICorner", { CornerRadius = Theme.Corner }),
		make("UIStroke", { Color = Theme.Gold, Thickness = 1.5, Transparency = 0.15 }),
		make("UIPadding", {
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 9),
		}),
		make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }),
		roleRow,
		statRow,
		healthTrack,
		needsRow,
	})

	----------------------------------------------------------------- aviso

	local toastScale = make("UIScale", {})
	local toast = label({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		Position = UDim2.new(0.5, 0, 0, 6),
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	for _, child in
		{
			toastScale,
			make("UICorner", { CornerRadius = Theme.Corner }),
			make("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Theme.Turquoise,
				Thickness = 1.5,
			}),
			make("UIPadding", {
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 14),
				PaddingRight = UDim.new(0, 14),
				PaddingTop = UDim.new(0, 8),
			}),
			make("UISizeConstraint", { MaxSize = Vector2.new(420, math.huge) }),
		}
	do
		child.Parent = toast
	end
	toastLabel = toast

	local gui = make("ScreenGui", {
		Name = "HUD",
		DisplayOrder = 10,
		IgnoreGuiInset = false, -- empieza debajo de la barra de Roblox
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, { card, toast })

	----------------------------------------------------- tamaño de pantalla

	-- Diseñado para 800 px de alto; en teléfonos se encoge sin dejar de leerse.
	local function updateScale()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local viewport = camera.ViewportSize
		local value = math.clamp(viewport.Y / 800, 0.75, 1.3)
		-- En pantallas angostas (teléfono en vertical) la tarjeta no pasa de la mitad.
		value = math.min(value, math.max(0.5, viewport.X * 0.5 / CARD_WIDTH))
		scale.Scale = value
		toastScale.Scale = value
	end

	local cameraConnection: RBXScriptConnection? = nil
	local function onCameraChanged()
		if cameraConnection then
			cameraConnection:Disconnect()
			cameraConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
		updateScale()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(onCameraChanged)
	onCameraChanged()

	-- El aviso va justo debajo de la tarjeta, mida lo que mida.
	local function placeToast()
		toast.Position = UDim2.new(0.5, 0, 0, card.AbsoluteSize.Y + 12)
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeToast)
	placeToast()

	------------------------------------------------------------------- rol

	local function updateRole()
		local team = player.Team
		local role = if team then roleByTeam[team.Name] else nil
		role = role or Config.Roles.ById[Config.Roles.StartingRole]
		roleLabel.Text = Strings.Get(role.Name)
		roleDot.BackgroundColor3 = role.Color
	end
	player:GetPropertyChangedSignal("Team"):Connect(updateRole)
	updateRole()

	----------------------------------------------------------- cacao y edad

	local lastCacao = PlayerState.Get(player, "Cacao")
	local deltaTween: Tween? = nil
	local function updateCacao()
		local now = PlayerState.Get(player, "Cacao")
		cacaoLabel.Text = formatNumber(now)
		if now ~= lastCacao then
			local delta = now - lastCacao
			local key = if delta > 0 then "CACAO_GAINED" else "CACAO_SPENT"
			if deltaTween then
				deltaTween:Cancel()
			end
			cacaoDelta.Text = Strings.Get(key, { amount = formatNumber(math.abs(delta)) })
			cacaoDelta.TextColor3 = if delta > 0 then Theme.Good else Theme.Bad
			cacaoDelta.TextTransparency = 0
			cacaoDelta.TextStrokeTransparency = 0.4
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

	local function updateAge()
		ageLabel.Text = Strings.Get("HUD_AGE", { age = math.floor(PlayerState.Get(player, "Age")) })
	end
	PlayerState.Changed(player, "Age"):Connect(updateAge)
	updateAge()

	------------------------------------------------------------ necesidades

	for _, need in NEEDS do
		local id = need.Id
		local fill = needFills[id]
		local info = (Config.Needs.Bars :: { [string]: any })[id]
		local drains = info.Amount < 0 -- Wisdom sube, no avisa cuando está baja
		local function update()
			local value = PlayerState.Get(player, id)
			setFill(fill, value / Config.Needs.Max)
			local low = drains and value <= Config.Needs.WarnBelow
			fill.BackgroundColor3 = if low then Theme.Bad else Theme.Needs[id]
		end
		PlayerState.Changed(player, id):Connect(update)
		update()
	end

	------------------------------------------------------------------ vida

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
			local health = math.clamp(humanoid.Health, 0, max)
			setFill(healthFill, health / max)
			healthLabel.Text = Strings.Get("HUD_HEALTH", { health = math.ceil(health), max = math.ceil(max) })
		end
		table.insert(healthConnections, humanoid.HealthChanged:Connect(update))
		table.insert(healthConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update))
		update()
	end
	healthLabel.Text = Strings.Get("HUD_HEALTH", { health = 100, max = 100 })
	player.CharacterAdded:Connect(bindCharacter)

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
