--!strict
-- HudController (pieza E): todo lo que el jugador ve siempre en pantalla.
--
--   pegado arriba al centro     Alegría de los Dioses y Reputación del Imperio
--   arriba a la derecha         tabla de jugadores (Tab la oculta; en celular
--                               se abre con el botón "Jugadores")
--   pegado abajo a la izquierda retrato, vida, rol, edad, cacao y necesidades
--   abajo al centro             barra de objetos (8 casillas; 6 en celular)
--   abajo a la derecha          Imperio (tributo, salario, inflación),
--                               aprobación del Emperador (- y +) y botones
--                               provisionales (casa, tienda, leyes, mapa...)
--   entre panel y barra         la hora del juego (Shared.Clock)
--   junto al objeto             aviso de interacción "[E] Hablar con ..."
--                               (todos los ProximityPrompt usan este estilo)
--   debajo de las barras        los avisos del servidor
--
-- Max pidió las barras del imperio y el panel pegados a la orilla en todas
-- las pantallas. En celular el panel se encoge para dejar sitio al joystick;
-- el panel no atrapa toques, así que el joystick funciona encima de él.
--
-- Todo se crea por código y solo LEE estado:
--   rol       -> player.Team (Config.Roles)
--   vida      -> Humanoid.Health
--   jugador   -> atributos del Player (Shared.PlayerState)
--   imperio   -> Shared.GameState (GodsJoy, Reputation)
-- Mientras los servicios no existan se muestran los valores iniciales;
-- cuando lleguen, el HUD se actualiza solo.

local AvatarEditorService = game:GetService("AvatarEditorService")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Clock = require(Shared.Clock)
local Inventory = require(Shared.Inventory)
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Parent.UI.Assets)
local Kit = require(script.Parent.Parent.UI.Kit)
local ActionPrompt = require(script.Parent.Parent.UI.ActionPrompt)
local EmpireBars = require(script.Parent.Parent.UI.EmpireBars)
local Hotbar = require(script.Parent.Parent.UI.Hotbar)
local Leaderboard = require(script.Parent.Parent.UI.Leaderboard)
local PlayerPanel = require(script.Parent.Parent.UI.PlayerPanel)
local RightDock = require(script.Parent.Parent.UI.RightDock)
local ButtonRow = require(script.Parent.Parent.UI.ButtonRow)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make

local HudController = {}

local EMPIRE_MAX = 100
local TOAST_SECONDS = 4
local EMPIRE_SHARE = 0.56 -- parte del ancho que pueden ocupar las barras del imperio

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

	-- Lo de Roblox que reemplaza este HUD: vida (panel del jugador),
	-- mochila (barra de objetos) y lista de jugadores (tabla propia).
	for _, coreGui in { Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList } do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(coreGui, false)
		end)
	end

	------------------------------------------------- barras del imperio

	local empire = EmpireBars.new()
	local topPanel = empire.Frame
	local topScale = empire.Scale
	-- Contraer: las barras se deslizan hacia arriba. Con la imagen del
	-- medallón (Assets.EmpireBarsTab) se van por completo y baja el medallón
	-- con plumas para reabrirlas; sin ella queda a la vista el medallón de
	-- abajo de las propias barras.
	local empireCollapsed = false
	local empireTopY = 0 -- lo calcula layout()
	local empireButton = empire.CollapseButton
	local empireTab: ImageButton? = nil
	if empireButton and Assets.EmpireBarsTab ~= "" then
		-- Proporción de la imagen (1024 x 611); alto = 80% del de las barras.
		local tabHeight = math.floor(empire.BaseSize.Y * 0.8 + 0.5)
		empireTab = make("ImageButton", {
			Name = "EmpireTab",
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Image = Assets.EmpireBarsTab,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(math.floor(tabHeight * 1024 / 611 + 0.5), tabHeight),
			Visible = false,
		}, { make("UIScale", { Name = "Scale" }) })
	end
	local function empireY(): number
		if not empireCollapsed then
			return empireTopY
		end
		local share = if empireTab then 1.05 else empire.CollapseShift
		return empireTopY - share * empire.BaseSize.Y * topScale.Scale
	end
	local function tabHiddenY(): number
		local tabButton = empireTab :: ImageButton
		return empireTopY - tabButton.Size.Y.Offset * topScale.Scale - 4
	end
	local function setEmpireCollapsed(collapsed: boolean)
		empireCollapsed = collapsed
		local slide = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(topPanel, slide, { Position = UDim2.new(0.5, 0, 0, empireY()) }):Play()
		local tabButton = empireTab
		if not tabButton then
			return
		end
		if collapsed then
			tabButton.Position = UDim2.new(0.5, 0, 0, tabHiddenY())
			tabButton.Visible = true
			TweenService:Create(tabButton, slide, { Position = UDim2.new(0.5, 0, 0, empireTopY) }):Play()
		else
			local hide = TweenService:Create(tabButton, slide, { Position = UDim2.new(0.5, 0, 0, tabHiddenY()) })
			hide.Completed:Connect(function()
				if not empireCollapsed then
					tabButton.Visible = false
				end
			end)
			hide:Play()
		end
	end
	if empireButton then
		empireButton.Activated:Connect(function()
			setEmpireCollapsed(not empireCollapsed)
		end)
	end
	if empireTab then
		empireTab.Activated:Connect(function()
			setEmpireCollapsed(false)
		end)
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

	-- Plegar el panel: queda solo la pestaña con la serpiente.
	local tab: ImageButton? = nil
	local collapseButton = panel.CollapseButton
	if collapseButton and Assets.PlayerPanelTab ~= "" then
		local tabButton = make("ImageButton", {
			Name = "PlayerTab",
			BackgroundTransparency = 1,
			Image = Assets.PlayerPanelTab,
			ScaleType = Enum.ScaleType.Fit,
			-- Proporción de la imagen (880 x 1816). Alto = 75% del alto del panel
			-- y usa la misma escala, así plegado y abierto se ven parejos.
			Size = UDim2.fromOffset(
				math.floor(panel.BaseSize.Y * 0.75 * 880 / 1816 + 0.5),
				math.floor(panel.BaseSize.Y * 0.75 + 0.5)
			),
			Visible = false,
		}, { make("UIScale", { Name = "Scale" }) })
		collapseButton.Activated:Connect(function()
			playerPanel.Visible = false
			tabButton.Visible = true
		end)
		tabButton.Activated:Connect(function()
			tabButton.Visible = false
			playerPanel.Visible = true
		end)
		tab = tabButton
	elseif collapseButton then
		collapseButton.Visible = false
	end

	-------------------------------------------------- barra de objetos

	local hotbars = { [8] = Hotbar.new(8), [6] = Hotbar.new(6) }
	for _, bar in hotbars do
		bar.Frame.AnchorPoint = Vector2.new(0.5, 1)
		bar.Frame.Visible = false
	end
	local hotbar = hotbars[8]
	for _, bar in hotbars do
		bar.InventoryButton.Activated:Connect(function()
			require(script.Parent.InventoryMenuController).Toggle()
		end)
	end

	-- Inventario (InventoryService): lo que trae el jugador en cada casilla.
	-- La casilla elegida es lo que tiene en la mano; el servidor decide.
	local function refreshInventory()
		local slots = Inventory.Read(player)
		local held = Inventory.Held(player)
		for _, bar in hotbars do
			for index = 1, bar.Count - 1 do
				local stack = slots[index]
				local item = stack and Config.Agriculture.ItemsById[stack.Id]
				if stack and item then
					bar.SetStack(index, item.Model, Strings.Get(item.Short), stack.Count)
				else
					bar.SetStack(index, nil, "", 0)
				end
			end
			-- Las casillas de la canasta (y las 6 y 7 en celular) no están en la barra: se eligen en el inventario.
			bar.Select(if held > 0 and held < bar.Count then held else nil, true)
		end
	end
	for _, bar in hotbars do
		bar.OnSelect(function(index)
			Remotes.Get("RequestAction"):FireServer("Sostener", index or 0)
		end)
	end
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refreshInventory)
	player:GetAttributeChangedSignal(Inventory.HeldAttribute):Connect(refreshInventory)
	refreshInventory()

	------------------------------------------------- columna derecha

	local dock = RightDock.new()
	local dockLabels: { [string]: string } = {
		House = "DOCK_HOUSE", Shop = "DOCK_SHOP", Laws = "DOCK_LAWS", Map = "DOCK_MAP",
		Role = "DOCK_ROLE", Settings = "DOCK_SETTINGS", Help = "DOCK_HELP",
		Avatar = "DOCK_AVATAR", Rewards = "DOCK_REWARDS", Report = "DOCK_REPORT",
	}
	-- Botones con icono (Max): arriba de la tabla y abajo a la derecha.
	-- Orden "natural": arriba lo general (mapa, favorito, reportar, ayuda,
	-- ajustes al final); abajo lo tuyo y luego lo del imperio.
	local topButtons = ButtonRow.new("TopButtons", { "Map", "Favorite", "Report", "Help", "Settings" }, 5)
	local bottomButtons =
		ButtonRow.new("BottomButtons", { "Inventory", "House", "Shop", "Avatar", "Role", "Laws", "Rewards" }, 4)
	local function onIconButton(id: string)
		if id == "House" then -- menú de casas (se pide aquí para no hacer un ciclo de require)
			require(script.Parent.HouseController).Toggle()
			return
		end
		if id == "Map" then -- mapa a pantalla completa (tecla M)
			require(script.Parent.MapController).Toggle()
			return
		end
		if id == "Role" then -- menú de roles
			require(script.Parent.RoleController).Toggle()
			return
		end
		if id == "Laws" then -- ventana "Leyes del Imperio"
			require(script.Parent.LawsController).Toggle()
			return
		end
		if id == "Inventory" then -- lo mismo que la casilla "+" de la barra
			require(script.Parent.InventoryMenuController).Toggle()
			return
		end
		if id == "Report" then -- ventana "Reportar un problema"
			require(script.Parent.ReportController).Toggle()
			return
		end
		if id == "Favorite" then
			-- Ventana de Roblox para agregar el juego a favoritos.
			local ok = pcall(function()
				AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
			end)
			if ok then
				return
			end
		end
		local key = dockLabels[id] or "DOCK_FAVORITE"
		HudController.ShowToast(Strings.Get("DOCK_SOON", { name = Strings.Get(key) }))
	end
	bottomButtons.OnButton(onIconButton)
	topButtons.OnButton(onIconButton)
	dock.OnVote(function(direction)
		Remotes.Get("ApprovalVote"):FireServer(direction)
	end)
	dock.OnGovern(function()
		require(script.Parent.EmperorController).Toggle()
	end)
	-- Séquito (Max, 14-dic): sirvientes y guardias (tecla K o este botón).
	dock.OnRetinue(function()
		require(script.Parent.SequitoController).Toggle()
	end)

	local function updateEconomy()
		dock.SetEconomy(GameState.Get("Tax") or 0, GameState.Get("Wage") or 0, GameState.Get("PriceIndex") or 1)
	end
	local function updateApproval()
		local emperorId = GameState.Get("EmperorUserId")
		local isEmperor = (emperorId ~= 0 and player.UserId == emperorId)
			or (player.Team ~= nil and player.Team.Name == Config.Roles.ById.Emperor.Team)
		dock.SetGovernVisible(isEmperor)
		dock.SetRetinueVisible(require(script.Parent.SequitoController).CanHave())
		dock.SetApproval(
			GameState.Get("Approval") or 50,
			GameState.Get("ApprovalVoters") or 0,
			if isEmperor then nil else PlayerState.Get(player, "ApprovalVote")
		)
	end
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		for _, name in { "Tax", "Wage", "PriceIndex" } do
			GameState.Changed(name):Connect(updateEconomy)
		end
		for _, name in { "Approval", "ApprovalVoters", "EmperorUserId" } do
			GameState.Changed(name):Connect(updateApproval)
		end
		PlayerState.Changed(player, "ApprovalVote"):Connect(updateApproval)
		player:GetPropertyChangedSignal("Team"):Connect(updateApproval)
		updateEconomy()
		updateApproval()
	end)

	------------------------------------------------------------- hora

	-- Hora del juego con letra antigua, entre el panel y la barra (Max).
	local clockScale = make("UIScale", {})
	local clock = Kit.label({
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		FontFace = Theme.FontTitle,
		Size = UDim2.fromOffset(120, 44),
		TextColor3 = Theme.Gold,
		TextScaled = true,
		TextStrokeTransparency = 0.1,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	clockScale.Parent = clock
	-- La hora sale de Shared.Clock (continua); Lighting.ClockTime ya no sirve
	-- porque el sol avanza por pasos (Config.Time.SunStepSeconds).
	-- El texto solo cambia cuando cambia el minuto.
	local lastMinute = -1
	local function updateClock()
		local time = Clock.GetHours()
		local hour = math.floor(time)
		local minute = math.floor((time - hour) * 60)
		if hour * 60 + minute == lastMinute then
			return
		end
		lastMinute = hour * 60 + minute
		clock.Text = Strings.Get("HUD_CLOCK", { hour = hour, minute = string.format("%02d", minute) })
	end
	RunService.Heartbeat:Connect(updateClock)
	updateClock()

	local numberKeys: { [Enum.KeyCode]: number } = {
		[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
		[Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8,
	}

	-------------------------------------------------- tabla de jugadores

	local board = Leaderboard.new()
	board.Frame.AnchorPoint = Vector2.new(1, 0)
	local boardOpen = true -- en computadora empieza abierta; en celular cerrada
	local boardUserSet = false

	local boardButtonScale = make("UIScale", {})
	local boardButton = Kit.panel({
		Name = "PlayersButton",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(112, 32),
		Visible = false,
	})
	boardButtonScale.Parent = boardButton
	local boardButtonHit = make("TextButton", {
		BackgroundTransparency = 1,
		FontFace = Theme.Font,
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Get("LEADERBOARD_TOGGLE"),
		TextColor3 = Theme.Gold,
		TextSize = 14,
		ZIndex = 5,
	})
	boardButtonHit.Parent = boardButton


	local relayout: (() -> ())? = nil
	local function setBoardOpen(open: boolean)
		boardOpen = open
		boardUserSet = true
		board.Frame.Visible = open
		task.defer(function()
			if relayout then
				relayout()
			end
		end)
	end
	boardButtonHit.Activated:Connect(function()
		setBoardOpen(not boardOpen)
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Tab then
			setBoardOpen(not boardOpen)
			return
		end
		local index = numberKeys[input.KeyCode]
		if index == hotbar.Count then -- la última tecla abre el inventario
			require(script.Parent.InventoryMenuController).Toggle()
		elseif index and index < hotbar.Count then
			hotbar.Select(if hotbar.Selected() == index then nil else index)
		end
	end)

	---------------------------------------------- aviso de interacción

	-- Max: el aviso va junto al objeto (no fijo en la pantalla), un poco
	-- transparente y por debajo del objeto para no taparlo.
	local action = ActionPrompt.new()
	action.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
	action.Frame.Position = UDim2.fromScale(0.5, 0.5)
	action.SetTransparency(0.2)
	local actionGui = make("BillboardGui", {
		Name = "ActionPrompt",
		Active = true,
		AlwaysOnTop = true,
		ClipsDescendants = false,
		Enabled = false,
		ExtentsOffsetWorldSpace = Vector3.new(0, -0.5, 0), -- media altura por debajo del centro
		LightInfluence = 0,
		MaxDistance = 100,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(action.BaseSize.X, action.BaseSize.Y),
		StudsOffsetWorldSpace = Vector3.new(0, -0.5, 0),
	}, { action.Frame })
	actionGui.Parent = playerGui
	local currentPrompt: ProximityPrompt? = nil

	-- Pieza a la que se pega el aviso: la del prompt, o la principal del modelo.
	local function adorneeFor(prompt: ProximityPrompt): Instance?
		local parent = prompt.Parent
		if parent and parent:IsA("Model") then
			return parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
		end
		return parent
	end

	-- Todos los ProximityPrompt del lugar se dibujan con la barra de Max
	-- (el cambio a Custom es solo en este cliente).
	local function restyle(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			instance.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, instance in Workspace:GetDescendants() do
		restyle(instance)
	end
	Workspace.DescendantAdded:Connect(restyle)

	local function keyName(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
		if inputType == Enum.ProximityPromptInputType.Touch then
			return ""
		elseif inputType == Enum.ProximityPromptInputType.Gamepad then
			return (string.gsub(prompt.GamepadKeyCode.Name, "^Button", ""))
		end
		return prompt.KeyboardKeyCode.Name
	end

	-- Si el texto cambia con el aviso abierto (p. ej. un fuego que se apaga
	-- pasa de "Apagar" a "Encender"), se actualiza en el momento.
	local textConnections: { RBXScriptConnection } = {}
	local function clearTextConnections()
		for _, connection in textConnections do
			connection:Disconnect()
		end
		table.clear(textConnections)
	end

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		currentPrompt = prompt
		actionGui.Adornee = adorneeFor(prompt)
		actionGui.Enabled = true
		local function refresh()
			local text = Strings.Get("PROMPT_TEXT", { action = prompt.ActionText, object = prompt.ObjectText })
			action.Show(keyName(prompt, inputType), (string.gsub(text, "^%s*(.-)%s*$", "%1")))
		end
		clearTextConnections()
		table.insert(textConnections, prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh))
		table.insert(textConnections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh))
		refresh()
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt == currentPrompt then
			currentPrompt = nil
			clearTextConnections()
			action.Hide()
			actionGui.Enabled = false
			actionGui.Adornee = nil
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		if prompt == currentPrompt then
			action.StartHold(prompt.HoldDuration)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		if prompt == currentPrompt then
			action.StopHold()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt == currentPrompt then
			action.StopHold()
		end
	end)
	-- En celular se toca la barra.
	action.Frame.MouseButton1Down:Connect(function()
		local prompt = currentPrompt
		if prompt then
			prompt:InputHoldBegin()
		end
	end)
	action.Frame.MouseButton1Up:Connect(function()
		local prompt = currentPrompt
		if prompt then
			prompt:InputHoldEnd()
		end
	end)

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
	}, { topPanel, cacaoPanel, playerPanel, hotbars[8].Frame, hotbars[6].Frame, clock, dock.Frame, topButtons.Frame, bottomButtons.Frame, board.Frame, boardButton, toast } :: { any })
	if empireTab then
		empireTab.Parent = gui
	end
	if tab then
		tab.Parent = gui
	end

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
		-- El ScreenGui empieza debajo de la barra de Roblox; -inset.Y es la
		-- orilla de arriba de la pantalla.
		local inset = GuiService:GetGuiInset()

		-- Barras del imperio: pegadas arriba, máximo 56% del ancho.
		-- Tampoco puede chocar con los botones de Roblox de arriba a la
		-- izquierda (menú, chat, micrófono): GuiService.TopbarInset dice
		-- dónde termina esa zona. En celular eso las hace más chicas.
		local robloxButtonsRight = GuiService.TopbarInset.Min.X
		local maxEmpireWidth = math.min(viewport.X * EMPIRE_SHARE, viewport.X - 2 * (robloxButtonsRight + 8))
		local top = math.min(scale, math.max(maxEmpireWidth, 120) / empire.BaseSize.X)
		topScale.Scale = top
		empireTopY = -inset.Y
		topPanel.Position = UDim2.new(0.5, 0, 0, empireY())
		if empireTab then
			(empireTab:FindFirstChild("Scale") :: UIScale).Scale = top
			empireTab.Position = UDim2.new(0.5, 0, 0, if empireCollapsed then empireTopY else tabHiddenY())
		end
		toastScale.Scale = scale
		toast.Position = UDim2.new(0.5, 0, 0, -inset.Y + empire.BaseSize.Y * top + 6)

		-- El cacao va centrado en la franja de la barra de Roblox.
		cacaoScale.Scale = math.min(scale, 1)
		cacaoPanel.Position = UDim2.new(1, -14, 0, if inset.Y > 0 then -inset.Y / 2 else 24)

		-- Panel del jugador: pegado a la esquina de abajo a la izquierda.
		-- En celular ocupa menos para dejar sitio al joystick.
		-- Max: el panel se veía muy grande; va al 70% del tamaño general.
		-- Celular (pantalla baja) más compacto; iPad y compu al 30% del ancho.
		local phone = touch and viewport.Y < 600
		local panelShare = if phone then 0.24 else 0.3
		playerScale.Scale = math.min(scale * 0.7, viewport.X * panelShare / panel.BaseSize.X)
		playerPanel.AnchorPoint = Vector2.new(0, 1)
		playerPanel.Position = UDim2.fromScale(0, 1)
		if tab then
			(tab:FindFirstChild("Scale") :: UIScale).Scale = playerScale.Scale
			tab.AnchorPoint = Vector2.new(0, 1)
			tab.Position = UDim2.fromScale(0, 1)
		end

		-- Barra de objetos: SIEMPRE centrada (pedido de Max). Si no cabe entre
		-- el panel y la orilla derecha (o el botón de salto en celular), se
		-- encoge en vez de moverse.
		hotbar.Frame.Visible = false
		hotbar = hotbars[if touch then 6 else 8]
		hotbar.Frame.Visible = true
		local gap = 8
		local left = panel.BaseSize.X * playerScale.Scale + gap
		local right = viewport.X - (if touch then viewport.X * 0.2 else 0) - gap
		local halfRoom = math.min(viewport.X / 2 - left, right - viewport.X / 2)
		local hotScale = math.max(0.3, math.min(scale * (if touch then 0.95 else 1.05), halfRoom * 2 / hotbar.BaseSize.X))
		local centerX = viewport.X / 2
		hotbar.Scale.Scale = hotScale
		hotbar.Frame.Position = UDim2.new(0, centerX, 1, 0)

		-- Hora: centrada en el hueco entre el panel y la barra, a media
		-- altura de la barra. Si el hueco es muy angosto se esconde.
		local hotLeft = centerX - hotbar.BaseSize.X * hotScale / 2
		local room = hotLeft - left
		clockScale.Scale = math.min(scale, room / 130)
		clock.Visible = clockScale.Scale >= 0.45
		clock.Position = UDim2.new(0, (left + hotLeft) / 2, 1, -hotbar.BaseSize.Y * hotScale / 2)
		action.Scale.Scale = scale * 0.7
		actionGui.Size = UDim2.fromOffset(action.BaseSize.X * scale * 0.7, action.BaseSize.Y * scale * 0.7)

		-- Tabla de jugadores: arriba a la derecha, fuera del espacio de las
		-- barras del imperio.
		local boardScale = math.min(scale * 1.2, ((viewport.X - empire.BaseSize.X * top) / 2 - 12) / board.BaseSize.X)
		if touch then
			-- En pantallas táctiles se ve más grande para que se lea.
			boardScale = math.min(scale * 1.2, ((viewport.X - empire.BaseSize.X * top) / 2 - 12) / board.BaseSize.X)
		end
		board.Scale.Scale = boardScale
		boardButton.Visible = touch
		boardButtonScale.Scale = math.min(scale, 1)
		boardButton.Position = UDim2.new(1, -8, 0, 6)
		-- Max pidió la tabla un poco más arriba: entra a media franja de la
		-- barra de Roblox (a la derecha no hay botones de Roblox).
		local boardTop = -inset.Y / 2
		-- Max: Favorito, Ayuda, Ajustes y Mapa van en una fila arriba de la
		-- tabla. En celular van a la izquierda del botón "Jugadores".
		local sideRoom = (viewport.X - empire.BaseSize.X * top) / 2 - 16
		-- Todos los iconos con la misma escala (Max): la que quepa arriba.
		local iconScale
		local topButtonsY
		if touch then
			local playersWidth = 112 * boardButtonScale.Scale + 8
			iconScale = math.min(scale, math.max(sideRoom - playersWidth, 60) / topButtons.BaseSize.X)
			topButtons.Frame.Position = UDim2.new(1, -8 - playersWidth, 0, 2)
			topButtonsY = math.max(6 + 32 * boardButtonScale.Scale, 2 + topButtons.BaseSize.Y * iconScale)
		else
			iconScale = math.min(scale, sideRoom / topButtons.BaseSize.X)
			topButtons.Frame.Position = UDim2.new(1, -10, 0, boardTop)
			topButtonsY = boardTop + topButtons.BaseSize.Y * iconScale
		end
		topButtons.Scale.Scale = iconScale
		bottomButtons.Scale.Scale = iconScale
		-- Abajo: en una sola fila si cabe a la derecha de la barra de
		-- objetos; si no, en dos filas.
		local hotRight = centerX + hotbar.BaseSize.X * hotScale / 2
		local oneRow = bottomButtons.SizeFor(7).X * iconScale
		bottomButtons.SetColumns(if not touch and oneRow <= viewport.X - 12 - hotRight - 8 then 7 else 4)
		local boardY = topButtonsY + 4
		board.Frame.Position = UDim2.new(1, -6, 0, boardY)
		if not boardUserSet then
			boardOpen = not touch
		end
		board.Frame.Visible = boardOpen

		-- Lado derecho abajo: el marco del imperio y debajo los botones.
		local dockHeight = dock.BaseSize.Y
		local buttonsHeight = bottomButtons.BaseSize.Y * iconScale
		dock.Frame.AnchorPoint = Vector2.new(1, 0)
		bottomButtons.Frame.AnchorPoint = Vector2.new(1, 0)
		if touch then
			-- En celular van a media altura (abajo está el botón de salto) y
			-- se esconden con la tabla abierta (comparten el lado derecho).
			dock.Frame.Visible = not boardOpen
			bottomButtons.Frame.Visible = not boardOpen
			local columnRoom = viewport.Y * 0.62 - buttonsHeight - 6
			dock.Scale.Scale = math.clamp(columnRoom / dockHeight, 0.3, scale)
			local total = dockHeight * dock.Scale.Scale + 6 + buttonsHeight
			local columnTop = viewport.Y * 0.45 - inset.Y / 2 - total / 2
			dock.Frame.Position = UDim2.new(1, -8, 0, columnTop)
			bottomButtons.Frame.Position = UDim2.new(1, -8, 0, columnTop + dockHeight * dock.Scale.Scale + 6)
		else
			dock.Frame.Visible = true
			bottomButtons.Frame.Visible = true
			local bottom = viewport.Y - inset.Y - 10
			local buttonsTop = bottom - buttonsHeight
			bottomButtons.Frame.Position = UDim2.new(1, -12, 0, buttonsTop)
			local boardBottom = if boardOpen then boardY + board.BaseSize.Y * boardScale else 0
			local dockRoom = buttonsTop - 6 - boardBottom - 8
			dock.Scale.Scale = math.clamp(dockRoom / dockHeight, 0.3, scale)
			dock.Frame.Position = UDim2.new(1, -12, 0, buttonsTop - 6 - dockHeight * dock.Scale.Scale)
		end
	end

	relayout = layout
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
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	onCameraChanged()

	------------------------------------------------------------ imperio

	local function bindEmpire(name: string, set: (number) -> ())
		local function update()
			local value = GameState.Get(name)
			set(if type(value) == "number" then value / EMPIRE_MAX else 0)
		end
		GameState.Changed(name):Connect(update)
		update()
	end
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		bindEmpire("GodsJoy", empire.SetGods)
		bindEmpire("Reputation", empire.SetReputation)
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
