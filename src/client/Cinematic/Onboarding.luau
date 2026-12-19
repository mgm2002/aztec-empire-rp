--!strict
-- Creación de personaje (Max, 19-dic): después de dar Jugar en el título, la
-- cámara se acerca a tu personaje, parado en el escenario frente al Templo
-- Mayor, y eliges en este orden: género, color de piel, rostro y rol. Cada
-- elección se ve en vivo (el servidor lo viste: OnboardingService / OutfitService).
-- Al confirmar el rol, el servidor te mueve a tu lugar (Config.Onboarding).
--
-- NADA se guarda: ni género, ni piel, ni rostro, ni rol; solo el cacao.
--
--   local flow = Onboarding.new(playerGui)      (se crea con la interfaz del título)
--   flow.Gui                                    ScreenGui (que GuiHider no lo apague)
--   local cf, fov = flow:Run(fromCFrame, fromFov)   bloquea hasta terminar; la
--                                               cámara queda en el último cuadro
--   flow:Destroy()
--
-- Funciona con ratón, toque y control. En celular vertical el panel baja a la
-- parte de abajo y el personaje queda arriba.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local LawState = require(Shared.LawState)
local PlayerState = require(Shared.PlayerState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local player = Players.LocalPlayer
local Settings = Config.Onboarding

local RENDER_NAME = "CreacionCamara"
local GOLD_LIGHT = Color3.fromRGB(246, 214, 140)
local CARD = Color3.fromRGB(30, 31, 33)
local CARD_SELECTED = Color3.fromRGB(58, 52, 36)
local STEPS = { "Gender", "Skin", "Face", "Role" }

local Onboarding = {}
Onboarding.__index = Onboarding

export type Onboarding = typeof(setmetatable(
	{} :: {
		Gui: ScreenGui,
		_panel: Frame,
		_scale: UIScale,
		_title: TextLabel,
		_hint: TextLabel,
		_content: ScrollingFrame,
		_error: TextLabel,
		_confirm: TextButton,
		_back: TextButton,
		_step: number,
		_sel: { Gender: string?, Skin: number?, Face: number?, Role: string? },
		_busy: boolean,
		_done: boolean,
		_refresh: (() -> ())?,
		_connections: { RBXScriptConnection },
		_stepConnections: { RBXScriptConnection },
		_dais: Part?,
	},
	Onboarding
))

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

local function request(action: string, data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer(action, data)
end

-- Botón de tarjeta: oscuro con orilla; se marca en dorado al elegirlo.
local function setSelected(button: GuiObject, selected: boolean)
	button.BackgroundColor3 = if selected then CARD_SELECTED else CARD
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if selected then Theme.Gold else Theme.GoldDark
		stroke.Thickness = if selected then 4 else 2
	end
end

local function cardStroke(): UIStroke
	return make("UIStroke", {
		Color = Theme.GoldDark,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function text(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		FontFace = Theme.Font,
		TextColor3 = Theme.Text,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
	}
	for name, value in props do
		base[name] = value
	end
	return Kit.label(base)
end

-- Quién es el Emperador ahora (nadie = trono vacío).
local function throneEmpty(): boolean
	return (GameState.Get("EmperorUserId") or 0) == 0
end

local function roleCount(roleTeam: string): number
	local count = 0
	for _, other in Players:GetPlayers() do
		if other.Team and other.Team.Name == roleTeam and other:GetAttribute("Onboarding") ~= true then
			count += 1
		end
	end
	return count
end

-- Por qué un rol no se puede elegir (texto ya traducido; nil = se puede) y
-- la línea de precio de su tarjeta.
local function roleStatus(choice: any): (string?, string)
	local role = Config.Roles.ById[choice.Id]
	local price = Settings.PriceOf(choice, GameState.Get("PriceIndex") or 1)
	local priceText = if price > 0 then Strings.Get("ONB_PRICE", { price = price }) else Strings.Get("ONB_FREE")
	if choice.Locked then
		return Strings.Get("ONB_LOCKED_PASS"), priceText
	end
	if not role or not role.Enabled then
		return Strings.Get("ONB_LOCKED_PASS"), priceText
	end
	if choice.LawId and not LawState.IsOn(choice.LawId) then
		return Strings.Get("ONB_LOCKED_LAW"), priceText
	end
	if role.Quota and roleCount(role.Team) >= role.Quota then
		return Strings.Get("ONB_LOCKED_FULL", { quota = role.Quota }), priceText
	end
	local cacao = PlayerState.Get(player, "Cacao")
	if price > cacao then
		return Strings.Get("ONB_NEED_CACAO", { missing = price - cacao }), priceText
	end
	return nil, priceText
end

-- Construcción ---------------------------------------------------------------

function Onboarding.new(playerGui: Instance): Onboarding
	local gui = make("ScreenGui", {
		Name = "CreacionPersonaje",
		DisplayOrder = 40,
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		Parent = playerGui,
	}) :: ScreenGui

	local panel = Kit.panel({
		Name = "Panel",
		Size = UDim2.fromOffset(400, 580),
		Parent = gui,
	})
	local scale = make("UIScale", { Parent = panel }) :: UIScale

	local title = text({
		Name = "Titulo",
		FontFace = Theme.FontTitle,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = GOLD_LIGHT,
		Text = "",
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(1, -32, 0, 40),
		Parent = panel,
	})
	make("Frame", {
		Name = "Linea",
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(34, 60),
		Size = UDim2.new(1, -68, 0, 2),
		ZIndex = 3,
		Parent = panel,
	})
	local hint = text({
		Name = "Pista",
		FontFace = Theme.FontRegular,
		TextSize = 15,
		TextColor3 = Theme.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Position = UDim2.fromOffset(20, 66),
		Size = UDim2.new(1, -40, 0, 34),
		Parent = panel,
	})
	local content = make("ScrollingFrame", {
		Name = "Contenido",
		Active = true,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(20, 104),
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Gold,
		Size = UDim2.new(1, -40, 1, -104 - 138),
		ZIndex = 3,
		Parent = panel,
	}) :: ScrollingFrame
	local errorLabel = text({
		Name = "Aviso",
		FontFace = Theme.Font,
		TextSize = 14,
		TextColor3 = Theme.Bad,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Position = UDim2.new(0, 20, 1, -132),
		Size = UDim2.new(1, -40, 0, 18),
		Parent = panel,
	})
	local back = make("TextButton", {
		Name = "Atras",
		AutoButtonColor = true,
		BackgroundColor3 = Theme.Stone,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(0, 20, 1, -110),
		Size = UDim2.fromOffset(96, 48),
		Text = Strings.Get("ONB_BACK"),
		TextColor3 = Theme.Text,
		TextSize = 18,
		ZIndex = 3,
		Parent = panel,
	}, { Kit.corner(6), cardStroke() }) :: TextButton
	local confirm = make("TextButton", {
		Name = "Confirmar",
		AutoButtonColor = true,
		BackgroundColor3 = Theme.TurquoiseDark,
		BorderSizePixel = 0,
		FontFace = Theme.FontTitle,
		Position = UDim2.new(0, 126, 1, -110),
		Size = UDim2.new(1, -146, 0, 48),
		Text = Strings.Get("ONB_CONFIRM"),
		TextColor3 = Theme.Text,
		TextSize = 24,
		ZIndex = 3,
		Parent = panel,
	}, {
		Kit.corner(6),
		make("UIStroke", { Color = Theme.Gold, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	}) :: TextButton
	text({
		Name = "Consejo",
		FontFace = Theme.FontRegular,
		TextSize = 12,
		TextColor3 = Theme.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.new(0, 20, 1, -56),
		Size = UDim2.new(1, -40, 0, 44),
		Text = Strings.Get("ONB_TIP"),
		Parent = panel,
	})

	local self = setmetatable({
		Gui = gui,
		_panel = panel,
		_scale = scale,
		_title = title,
		_hint = hint,
		_content = content,
		_error = errorLabel,
		_confirm = confirm,
		_back = back,
		_step = 1,
		_sel = {},
		_busy = false,
		_done = false,
		_refresh = nil,
		_connections = {},
		_stepConnections = {},
		_dais = nil,
	}, Onboarding)

	table.insert(
		self._connections,
		confirm.Activated:Connect(function()
			self:_onConfirm()
		end)
	)
	table.insert(
		self._connections,
		back.Activated:Connect(function()
			if not self._busy and self._step > 1 then
				self:_goto(self._step - 1)
			end
		end)
	)
	return self
end

-- Acomoda el panel: a la izquierda en pantallas anchas, abajo en celular vertical.
function Onboarding._fit(self: Onboarding)
	local view = viewport()
	local portrait = view.X < view.Y * 1.05
	local panel = self._panel
	if portrait then
		panel.Size = UDim2.fromOffset(440, 480)
		panel.AnchorPoint = Vector2.new(0.5, 1)
		panel.Position = UDim2.new(0.5, 0, 1, -8)
		self._scale.Scale = math.clamp(math.min((view.X - 16) / 440, view.Y * 0.56 / 480), 0.45, 1.1)
	else
		panel.Size = UDim2.fromOffset(400, 580)
		panel.AnchorPoint = Vector2.new(0, 0.5)
		-- Un poco abajo del centro: arriba está la barra de Roblox.
		panel.Position = UDim2.new(0, 24, 0.5, 18)
		self._scale.Scale = math.clamp(math.min((view.X * 0.5) / 400, (view.Y - 90) / 580), 0.45, 1.15)
	end
end

function Onboarding._setError(self: Onboarding, message: string)
	self._error.Text = message
	local token = message
	task.delay(5, function()
		if self._error.Text == token then
			self._error.Text = ""
		end
	end)
end

function Onboarding._clear(self: Onboarding)
	for _, connection in self._stepConnections do
		connection:Disconnect()
	end
	table.clear(self._stepConnections)
	for _, child in self._content:GetChildren() do
		child:Destroy()
	end
	self._refresh = nil
end

-- Pasos ---------------------------------------------------------------------

function Onboarding._buildGender(self: Onboarding)
	-- Dos tarjetas anchas una sobre otra (como las de rol); caben sin scroll.
	self._content.CanvasSize = UDim2.new()
	self._content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = self._content,
	})
	make("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 8),
		Parent = self._content,
	})
	local row = self._content
	local buttons: { [string]: TextButton } = {}
	local function makeCard(code: string, key: string, color: Color3, order: number)
		local card = make("TextButton", {
			Name = code,
			AutoButtonColor = true,
			BackgroundColor3 = CARD,
			BorderSizePixel = 0,
			FontFace = Theme.FontTitle,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 104),
			Text = Strings.Get(key),
			TextColor3 = Theme.Text,
			TextSize = 30,
			TextStrokeColor3 = Theme.StoneEdge,
			TextStrokeTransparency = 0.3,
			ZIndex = 3,
			Parent = row,
		}, {
			Kit.corner(8),
			cardStroke(),
			-- Franja de color de la carta (azul / rosa), como en la referencia.
			make("Frame", {
				BackgroundColor3 = color,
				BackgroundTransparency = 0.15,
				BorderSizePixel = 0,
				Size = UDim2.new(0, 10, 1, 0),
				ZIndex = 3,
			}, { Kit.corner(8) }),
		}) :: TextButton
		buttons[code] = card
		card.Activated:Connect(function()
			if self._busy then
				return
			end
			self._sel.Gender = code
			request("Outfit", { Gender = code })
			if self._refresh then
				self._refresh()
			end
		end)
	end
	makeCard("H", "OUTFIT_MALE", Color3.fromRGB(70, 120, 210), 1)
	makeCard("M", "OUTFIT_FEMALE", Color3.fromRGB(214, 98, 160), 2)
	self._refresh = function()
		for code, button in buttons do
			setSelected(button, self._sel.Gender == code)
		end
		self:_updateConfirm()
	end
end

function Onboarding._grid(self: Onboarding, cell: number): ScrollingFrame
	self._content.CanvasSize = UDim2.new()
	self._content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	make("UIGridLayout", {
		CellPadding = UDim2.fromOffset(12, 12),
		CellSize = UDim2.fromOffset(cell, cell),
		FillDirectionMaxCells = 0,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = self._content,
	})
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = self._content })
	return self._content
end

function Onboarding._buildSkin(self: Onboarding)
	local grid = self:_grid(92)
	local buttons: { [number]: TextButton } = {}
	for index, color in Config.Outfits.SkinTones do
		local swatch = make("TextButton", {
			Name = `Tono{index}`,
			AutoButtonColor = true,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Text = "",
			ZIndex = 3,
			Parent = grid,
		}, { Kit.corner(46), cardStroke() }) :: TextButton
		buttons[index] = swatch
		swatch.Activated:Connect(function()
			if self._busy then
				return
			end
			self._sel.Skin = index
			request("Outfit", { Skin = index })
			if self._refresh then
				self._refresh()
			end
		end)
	end
	self._refresh = function()
		for index, button in buttons do
			local selected = self._sel.Skin == index
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if selected then Theme.Gold else Theme.GoldDark
				stroke.Thickness = if selected then 5 else 2
			end
		end
		self:_updateConfirm()
	end
end

function Onboarding._buildFace(self: Onboarding)
	local grid = self:_grid(96)
	local tones = Config.Outfits.SkinTones
	local skin: Color3 = tones[self._sel.Skin or 0] or tones[math.max(1, math.ceil(#tones / 2))] or CARD
	local buttons: { [number]: ImageButton } = {}
	for index, entry in Config.Outfits.Faces do
		local id = entry.Id or entry.Head
		local face = make("ImageButton", {
			Name = `Rostro{index}`,
			AutoButtonColor = true,
			-- Fondo del tono de piel elegido: el rostro se ve como quedará.
			BackgroundColor3 = skin,
			BorderSizePixel = 0,
			Image = `rbxthumb://type=Asset&id={id}&w=150&h=150`,
			LayoutOrder = index,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 3,
			Parent = grid,
		}, { Kit.corner(8), cardStroke() }) :: ImageButton
		buttons[index] = face
		face.Activated:Connect(function()
			if self._busy then
				return
			end
			self._sel.Face = index
			request("Outfit", { Face = index })
			if self._refresh then
				self._refresh()
			end
		end)
	end
	self._refresh = function()
		for index, button in buttons do
			-- Solo el borde: el fondo se queda del tono de piel.
			local selected = self._sel.Face == index
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if selected then Theme.Gold else Theme.GoldDark
				stroke.Thickness = if selected then 5 else 2
			end
		end
		self:_updateConfirm()
	end
end

function Onboarding._buildRole(self: Onboarding)
	self._content.CanvasSize = UDim2.new()
	self._content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = self._content,
	})
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6), PaddingRight = UDim.new(0, 8), Parent = self._content })

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local cacaoLabel = text({
		Name = "Cacao",
		FontFace = Theme.Font,
		TextSize = 17,
		TextColor3 = GOLD_LIGHT,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = self._content,
	})
	local throneLabel: TextLabel? = nil
	if throneEmpty() then
		throneLabel = text({
			Name = "Trono",
			FontFace = Theme.FontRegular,
			TextSize = 14,
			TextColor3 = Theme.Turquoise,
			TextXAlignment = Enum.TextXAlignment.Center,
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 36),
			Text = Strings.Get("ONB_THRONE_FREE"),
			Parent = self._content,
		})
	end

	local cards: { { Choice: any, Button: TextButton, Price: TextLabel, Blocked: string? } } = {}
	for _, choice in Settings.Roles do
		local role = Config.Roles.ById[choice.Id]
		if not role then
			continue
		end
		local button = make("TextButton", {
			Name = choice.Id,
			AutoButtonColor = true,
			BackgroundColor3 = CARD,
			BorderSizePixel = 0,
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 92),
			Text = "",
			ZIndex = 3,
			Parent = self._content,
		}, {
			Kit.corner(8),
			cardStroke(),
			make("Frame", {
				BackgroundColor3 = role.Color,
				BorderSizePixel = 0,
				Size = UDim2.new(0, 8, 1, 0),
				ZIndex = 4,
			}, { Kit.corner(4) }),
		}) :: TextButton
		text({
			FontFace = Theme.Font,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(20, 6),
			Size = UDim2.new(0.55, -20, 0, 24),
			Text = Strings.Get(role.Name),
			Parent = button,
		})
		local price = text({
			Name = "Precio",
			FontFace = Theme.Font,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(0.45, 0, 0, 8),
			Size = UDim2.new(0.55, -12, 0, 22),
			Parent = button,
		})
		local infoKey = `ROLE_INFO_{choice.Id}`
		text({
			FontFace = Theme.FontRegular,
			TextSize = 12,
			TextColor3 = Theme.TextDim,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(20, 34),
			Size = UDim2.new(1, -32, 0, 52),
			Text = if Strings.Has(infoKey) then Strings.Get(infoKey) else "",
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = button,
		})
		table.insert(cards, { Choice = choice, Button = button, Price = price, Blocked = nil })
		button.Activated:Connect(function()
			if self._busy then
				return
			end
			local blocked = roleStatus(choice)
			if blocked then
				self:_setError(blocked)
				return
			end
			self._sel.Role = choice.Id
			request("Onboarding", { Step = "Preview", Role = choice.Id })
			if self._refresh then
				self._refresh()
			end
		end)
	end

	self._refresh = function()
		cacaoLabel.Text = Strings.Get("ONB_CACAO", { amount = PlayerState.Get(player, "Cacao") })
		if throneLabel then
			throneLabel.Visible = throneEmpty()
		end
		for _, card in cards do
			local blocked, priceText = roleStatus(card.Choice)
			card.Blocked = blocked
			card.Price.Text = if blocked then blocked else priceText
			card.Price.TextColor3 = if blocked then Theme.Bad else Theme.Good
			card.Button.BackgroundTransparency = if blocked then 0.45 else 0
			setSelected(card.Button, self._sel.Role == card.Choice.Id)
			-- Si lo elegido dejó de poder elegirse (otro jugador llenó el cupo,
			-- el Emperador cerró la ley, bajó su cacao), se vuelve a Campesino.
			if blocked and self._sel.Role == card.Choice.Id then
				self._sel.Role = nil
			end
		end
		self:_updateConfirm()
	end
	-- Campesino ya está elegido al llegar (gratis): así se ve su ropa de entrada.
	if not self._sel.Role then
		self._sel.Role = "Peasant"
		request("Onboarding", { Step = "Preview", Role = "Peasant" })
	end
	-- El cacao, el índice de precios, las leyes y el trono cambian en vivo.
	local function live()
		if self._refresh then
			self._refresh()
		end
	end
	table.insert(self._stepConnections, player:GetAttributeChangedSignal("Cacao"):Connect(live))
	for _, name in { "PriceIndex", "EmperorUserId" } do
		table.insert(self._stepConnections, GameState.Changed(name):Connect(live))
	end
end

local TITLES: { [string]: string } = {
	Gender = "ONB_GENDER_TITLE",
	Skin = "ONB_SKIN_TITLE",
	Face = "ONB_FACE_TITLE",
	Role = "ONB_ROLE_TITLE",
}
local HINTS: { [string]: string } = {
	Gender = "ONB_GENDER_HINT",
	Skin = "ONB_SKIN_HINT",
	Face = "ONB_FACE_HINT",
	Role = "ONB_ROLE_HINT",
}

function Onboarding._ready(self: Onboarding): boolean
	local step = STEPS[self._step]
	if step == "Gender" then
		return self._sel.Gender ~= nil
	elseif step == "Skin" then
		return self._sel.Skin ~= nil
	elseif step == "Face" then
		return self._sel.Face ~= nil
	end
	return self._sel.Role ~= nil
end

function Onboarding._updateConfirm(self: Onboarding)
	local ready = self:_ready() and not self._busy
	self._confirm.Interactable = ready
	self._confirm.AutoButtonColor = ready
	self._confirm.BackgroundColor3 = if ready then Theme.TurquoiseDark else Color3.fromRGB(50, 52, 54)
	self._confirm.TextTransparency = if ready then 0 else 0.5
	self._back.Visible = self._step > 1
	local last = self._step == #STEPS
	if self._busy then
		self._confirm.Text = Strings.Get("ONB_WORKING")
	else
		self._confirm.Text = Strings.Get(if last then "ONB_START" else "ONB_CONFIRM")
	end
end

function Onboarding._goto(self: Onboarding, index: number)
	self._step = index
	self:_clear()
	local step = STEPS[index]
	self._title.Text = Strings.Get(TITLES[step])
	self._hint.Text = Strings.Get(HINTS[step])
	self._content.CanvasPosition = Vector2.zero
	if step == "Gender" then
		self:_buildGender()
	elseif step == "Skin" then
		self:_buildSkin()
	elseif step == "Face" then
		self:_buildFace()
	else
		self:_buildRole()
	end
	if self._refresh then
		self._refresh()
	end
	self:_updateConfirm()
	-- Con control: el cursor del control empieza en la primera opción.
	if UserInputService.GamepadEnabled then
		for _, child in self._content:GetDescendants() do
			if child:IsA("GuiButton") then
				GuiService.SelectedObject = child
				break
			end
		end
	end
end

function Onboarding._onConfirm(self: Onboarding)
	if self._busy or not self:_ready() then
		return
	end
	if self._step < #STEPS then
		self:_goto(self._step + 1)
		return
	end
	-- Último paso: el servidor cobra, pone el rol y te mueve a tu lugar.
	local role = self._sel.Role :: string
	self._busy = true
	self:_updateConfirm()
	local before = player:GetAttribute("OnboardingMsg")
	request("Onboarding", { Step = "Confirm", Role = role })
	task.spawn(function()
		local deadline = os.clock() + 12
		while os.clock() < deadline and self.Gui.Parent do
			if player:GetAttribute("Onboarding") ~= true then
				self._done = true
				return
			end
			local message = player:GetAttribute("OnboardingMsg")
			if message ~= before then
				local key = string.match(tostring(message), "^([^|]+)")
				self._busy = false
				self:_setError(if key and Strings.Has(key) then Strings.Get(key) else Strings.Get("ONB_ERR_FAILED"))
				if self._refresh then
					self._refresh()
				end
				self:_updateConfirm()
				return
			end
			task.wait(0.1)
		end
		if not self._done then
			self._busy = false
			self:_setError(Strings.Get("ONB_ERR_FAILED"))
			self:_updateConfirm()
		end
	end)
end

-- Cámara y escenario ----------------------------------------------------------

-- Cámara de frente al personaje con el Templo Mayor detrás.
local function stageCamera(root: BasePart): (CFrame, number)
	local cam = Settings.Camera
	local view = viewport()
	local aspect = view.X / math.max(view.Y, 1)
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(-1, 0, 0)
	local focus = root.Position + Vector3.new(0, cam.FocusUp or 0.2, 0)
	local position = focus + look * cam.Distance + Vector3.new(0, cam.Height, 0)
	local base = CFrame.lookAt(position, focus)
	local halfH = cam.Distance * math.tan(math.rad(cam.Fov / 2))
	local shift = Vector3.zero
	if aspect >= 1.05 then
		-- Pantalla ancha: el panel va a la izquierda, el personaje queda a la derecha.
		shift = -base.RightVector * (halfH * aspect * cam.SideShift)
	else
		-- Celular vertical: el panel va abajo, el personaje sube.
		shift = -base.UpVector * (halfH * 0.32)
	end
	return CFrame.lookAt(position + shift, focus + shift), cam.Fov
end

function Onboarding._makeDais(self: Onboarding, root: BasePart)
	local groundAttr = Workspace:GetAttribute("OnboardingGroundY")
	local groundY = if type(groundAttr) == "number" then groundAttr else root.Position.Y - 3.1
	local dais = make("Part", {
		Name = "TarimaCreacion",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = true,
		Color = Color3.fromRGB(116, 108, 96),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 8, 8),
		CFrame = CFrame.new(root.Position.X, groundY + 0.15, root.Position.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = Workspace,
	}) :: Part
	self._dais = dais
end

local function waitForStage(timeout: number): BasePart?
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local stage = player:GetAttribute("OnboardingStage")
		if root and root:IsA("BasePart") and typeof(stage) == "Vector3" and (root.Position - stage).Magnitude < 10 then
			return root
		end
		if player:GetAttribute("Onboarding") ~= true then
			return nil
		end
		task.wait(0.1)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Onboarding.IsPending(): boolean
	return Settings.Enabled and player:GetAttribute("Onboarding") == true
end

-- Corre todo el flujo. Devuelve la cámara del último cuadro (para que el
-- vuelo al personaje salga de ahí) o nil si no había nada que hacer.
function Onboarding.Run(self: Onboarding, fromCf: CFrame?, fromFov: number?): (CFrame?, number?)
	if not Onboarding.IsPending() then
		return nil, nil
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil, nil
	end
	local lastCf, lastFov = fromCf, fromFov
	local ok, err = pcall(function()
		local root = waitForStage(25)
		if not root then
			return
		end
		self:_makeDais(root)
		camera.CameraType = Enum.CameraType.Scriptable
		local startedAt = os.clock()
		local startCf = fromCf
		local startFov = fromFov or camera.FieldOfView
		RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
			local ok2, err2 = pcall(function()
				if not root.Parent then
					return
				end
				local target, fov = stageCamera(root)
				local alpha = math.clamp((os.clock() - startedAt) / Settings.Camera.TweenSeconds, 0, 1)
				alpha = alpha * alpha * (3 - 2 * alpha) -- suave al empezar y al llegar
				local cf = if startCf then startCf:Lerp(target, alpha) else target
				local f = startFov + (fov - startFov) * alpha
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = cf
				camera.FieldOfView = f
				lastCf, lastFov = cf, f
			end)
			if not ok2 then
				warn(`[Creación] Error de cámara: {err2}`)
			end
		end)

		self:_fit()
		self.Gui.Enabled = true
		self._panel.Visible = true
		self:_goto(1)
		local resize = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_fit()
			if self._refresh then
				self._refresh()
			end
		end)
		table.insert(self._connections, resize)
		while not self._done and self.Gui.Parent do
			task.wait(0.1)
			if player:GetAttribute("Onboarding") ~= true then
				self._done = true -- lo terminó el servidor (tiempo agotado o error)
			end
		end
	end)
	RunService:UnbindFromRenderStep(RENDER_NAME)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.Gui) then
		GuiService.SelectedObject = nil
	end
	self.Gui.Enabled = false
	if self._dais then
		self._dais:Destroy()
		self._dais = nil
	end
	if not ok then
		warn(`[Creación] Error: {err}`)
		-- Sin pantallas el jugador no se puede quedar en el escenario: el
		-- servidor lo termina con Campesino y lo que hubiera elegido.
		request("Onboarding", { Step = "Fallback" })
		local deadline = os.clock() + 8
		while player:GetAttribute("Onboarding") == true and os.clock() < deadline do
			task.wait(0.1)
		end
	end
	return lastCf, lastFov
end

function Onboarding.Destroy(self: Onboarding)
	RunService:UnbindFromRenderStep(RENDER_NAME)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, connection in self._stepConnections do
		connection:Disconnect()
	end
	table.clear(self._stepConnections)
	if self._dais then
		self._dais:Destroy()
		self._dais = nil
	end
	self.Gui:Destroy()
end

return Onboarding
