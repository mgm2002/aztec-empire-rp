--!strict
-- Lo que se ve encima de la cámara durante la intro: franjas negras de cine,
-- fundido a negro, título, botón Saltar y la tarjeta de rol del final.
-- Todo en un ScreenGui propio ("Intro") que GuiHider no oculta.
--
--   local ui = IntroUi.new(playerGui)
--   ui:SetLetterbox(true)             franjas entran (false = salen)
--   ui:SetFade(0..1)                  negro encima de todo (1 = negro total)
--   ui:ShowTitle() / ui:HideTitle()
--   ui:SetSkipVisible(true)  ui.SkipPressed:Connect(...)
--   ui:ShowRoleCard(nombre, info, segundos)   (al final, con el HUD ya visible)
--   ui:Destroy()

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Signal = require(Shared.Util.Signal)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make

local IntroUi = {}
IntroUi.__index = IntroUi

export type IntroUi = typeof(setmetatable(
	{} :: {
		Gui: ScreenGui,
		SkipPressed: any,
		_aspect: number,
		_barSeconds: number,
		_barsOn: boolean,
		_top: Frame,
		_bottom: Frame,
		_fade: Frame,
		_title: CanvasGroup,
		_titleScale: UIScale,
		_titleLine: Frame,
		_skip: TextButton,
		_connections: { RBXScriptConnection },
		_destroyed: boolean,
	},
	IntroUi
))

local GOLD_LIGHT = Color3.fromRGB(246, 214, 140)
local INK = Color3.fromRGB(10, 8, 6)
local TITLE_IN = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local TITLE_OUT = TweenInfo.new(1.0, Enum.EasingStyle.Sine, Enum.EasingDirection.In)

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- Alto de cada franja (px) para que la imagen quede en la proporción `aspect`.
local function barHeight(aspect: number): number
	local size = viewport()
	if size.X <= 0 or size.Y <= 0 then
		return 0
	end
	return math.max(0, math.floor((size.Y - size.X / aspect) / 2 + 0.5))
end

function IntroUi.new(playerGui: Instance, aspect: number, barSeconds: number, logo: string?): IntroUi
	local gui = make("ScreenGui", {
		Name = "Intro",
		DisplayOrder = 90, -- encima del HUD (10), roles (20) y mapa (40)
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	pcall(function()
		(gui :: any).ScreenInsets = Enum.ScreenInsets.None -- también tapa la muesca del celular
	end)

	local function bar(name: string, anchorY: number): Frame
		return make("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0, anchorY),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, anchorY),
			Size = UDim2.new(1, 0, 0, 0),
			ZIndex = 2,
			Parent = gui,
		})
	end
	local top = bar("FranjaArriba", 0)
	local bottom = bar("FranjaAbajo", 1)

	local fade = make("Frame", {
		Name = "Negro",
		BackgroundColor3 = INK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = gui,
	}) :: Frame

	-------------------------------------------------------------- título

	local titleScale = make("UIScale", { Scale = 1.06 }) :: UIScale
	local titleLine = make("Frame", {
		Name = "Linea",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.new(0, 0, 0, 2),
		ZIndex = 4,
	}, {
		make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	}) :: Frame
	local title = make("CanvasGroup", {
		Name = "Titulo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.9, 0.26),
		Visible = false,
		ZIndex = 4,
		Parent = gui,
	}, {
		titleScale,
		titleLine,
		make("TextLabel", {
			Name = "Nombre",
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundTransparency = 1,
			FontFace = Theme.FontTitle,
			Position = UDim2.fromScale(0.5, 0.58),
			Size = UDim2.fromScale(1, 0.58),
			Text = Strings.Get("INTRO_TITLE"),
			TextColor3 = GOLD_LIGHT,
			TextScaled = true,
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0.55,
			ZIndex = 4,
		}, {
			make("UITextSizeConstraint", { MaxTextSize = 110, MinTextSize = 24 }),
		}),
		make("TextLabel", {
			Name = "Ciudad",
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			FontFace = Theme.FontTitle,
			Position = UDim2.fromScale(0.5, 0.67),
			Size = UDim2.fromScale(1, 0.26),
			Text = Strings.Get("INTRO_SUBTITLE"),
			TextColor3 = Theme.Text,
			TextScaled = true,
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0.6,
			ZIndex = 4,
		}, {
			make("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 14 }),
		}),
	}) :: CanvasGroup
	-- Con logo (Config.Intro.LogoImage) la imagen reemplaza a los textos.
	if logo and logo ~= "" then
		for _, child in title:GetChildren() do
			if child:IsA("TextLabel") or child == titleLine then
				(child :: GuiObject).Visible = false
			end
		end
		title.AnchorPoint = Vector2.new(0.5, 0.5)
		title.Position = UDim2.fromScale(0.5, 0.34)
		title.Size = UDim2.fromScale(0.62, 0.46)
		make("UISizeConstraint", { MaxSize = Vector2.new(820, 420), Parent = title })
		make("ImageLabel", {
			Name = "Logo",
			BackgroundTransparency = 1,
			Image = logo,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Parent = title,
		})
	end

	-------------------------------------------------------------- saltar

	local skip = make("TextButton", {
		Name = "Saltar",
		AnchorPoint = Vector2.new(1, 1),
		AutoButtonColor = true,
		BackgroundColor3 = Theme.Stone,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(132, 40),
		Text = Strings.Get("INTRO_SKIP"),
		TextColor3 = Theme.Text,
		TextSize = 18,
		TextTransparency = 0,
		Visible = false,
		-- Modal: mientras se ve, suelta el mouse (si el juego lo tiene fijo al
		-- centro, el clic no llegaba al botón; en Studio no se podía saltar).
		Modal = true,
		ZIndex = 6,
		Parent = gui,
	}, {
		Kit.corner(6),
		make("UIStroke", { Color = Theme.Gold, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	}) :: TextButton

	local self = setmetatable({
		Gui = gui,
		SkipPressed = Signal.new(),
		_aspect = aspect,
		_barSeconds = barSeconds,
		_barsOn = false,
		_top = top,
		_bottom = bottom,
		_fade = fade,
		_title = title,
		_titleScale = titleScale,
		_titleLine = titleLine,
		_skip = skip,
		_connections = {},
		_destroyed = false,
	}, IntroUi)

	table.insert(
		self._connections,
		skip.Activated:Connect(function()
			self.SkipPressed:Fire()
		end)
	)
	-- Teclado (Espacio, Enter) y control (B, Start) también saltan.
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input)
			if not skip.Visible then
				return
			end
			local key = input.KeyCode
			if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.ButtonStart or key == Enum.KeyCode.Space or key == Enum.KeyCode.Return then
				self.SkipPressed:Fire()
				return
			end
			-- Clic o toque sobre el botón, revisado a mano: en Studio el clic no
			-- llegaba al Activated durante el vuelo. Las coordenadas del botón
			-- son de pantalla completa (IgnoreGuiInset), las del input no.
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				local at = if kind == Enum.UserInputType.MouseButton1
					then UserInputService:GetMouseLocation()
					else Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
				local corner, size = skip.AbsolutePosition, skip.AbsoluteSize
				local pad = 6
				if
					at.X >= corner.X - pad
					and at.X <= corner.X + size.X + pad
					and at.Y >= corner.Y - pad
					and at.Y <= corner.Y + size.Y + pad
				then
					self.SkipPressed:Fire()
				end
			end
		end)
	)
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(
			self._connections,
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				self:_layout(false)
			end)
		)
	end

	gui.Parent = playerGui
	self:_layout(false)
	return self
end

function IntroUi._layout(self: IntroUi, animate: boolean)
	local height = if self._barsOn then barHeight(self._aspect) else 0
	local goal = { Size = UDim2.new(1, 0, 0, height) }
	for _, bar in { self._top, self._bottom } do
		if animate then
			TweenService:Create(bar, TweenInfo.new(self._barSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), goal):Play()
		else
			bar.Size = goal.Size
		end
	end
	-- El botón Saltar va justo encima de la franja de abajo.
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	self._skip.Size = if touch then UDim2.fromOffset(112, 36) else UDim2.fromOffset(132, 40)
	self._skip.Position = UDim2.new(1, -24, 1, -(math.max(barHeight(self._aspect), 0) + 16))
end

function IntroUi.SetLetterbox(self: IntroUi, on: boolean, animate: boolean?)
	if self._barsOn == on then
		return
	end
	self._barsOn = on
	self:_layout(animate ~= false)
end

function IntroUi.SetFade(self: IntroUi, alpha: number)
	alpha = math.clamp(alpha, 0, 1)
	self._fade.BackgroundTransparency = 1 - alpha
	self._fade.Visible = alpha > 0.001
end

-- Fundido animado (espera a que termine).
function IntroUi.FadeTo(self: IntroUi, alpha: number, seconds: number)
	self._fade.Visible = true
	local tween = TweenService:Create(
		self._fade,
		TweenInfo.new(math.max(seconds, 0.01), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ BackgroundTransparency = 1 - math.clamp(alpha, 0, 1) }
	)
	tween:Play()
	if seconds > 0 then
		tween.Completed:Wait()
	end
	self._fade.Visible = alpha > 0.001
end

function IntroUi.ShowTitle(self: IntroUi)
	local title = self._title
	title.Visible = true
	title.GroupTransparency = 1
	self._titleScale.Scale = 1.06
	self._titleLine.Size = UDim2.new(0, 0, 0, 2)
	TweenService:Create(title, TITLE_IN, { GroupTransparency = 0 }):Play()
	TweenService:Create(self._titleScale, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(self._titleLine, TweenInfo.new(2.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = UDim2.new(0.34, 0, 0, 2),
	}):Play()
end

function IntroUi.HideTitle(self: IntroUi)
	local title = self._title
	if not title.Visible then
		return
	end
	local tween = TweenService:Create(title, TITLE_OUT, { GroupTransparency = 1 })
	tween.Completed:Connect(function()
		if title.GroupTransparency >= 0.99 then
			title.Visible = false
		end
	end)
	tween:Play()
end

function IntroUi.SetSkipVisible(self: IntroUi, visible: boolean)
	self._skip.Visible = visible
end

-- Hace invisible al instante lo que solo sirve durante el vuelo.
function IntroUi.ClearCinema(self: IntroUi)
	self._barsOn = false
	self:_layout(false)
	self._skip.Visible = false
	self._title.Visible = false
end

-- Tarjeta "Tu rol" arriba al centro (debajo de las barras del imperio).
-- Se va sola después de `seconds` o al tocarla. Devuelve cuando ya se fue.
function IntroUi.ShowRoleCard(self: IntroUi, roleName: string, info: string?, accent: Color3, seconds: number)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local width = if touch then 300 else 380

	-- Contenido en su propio marco: el panel de Kit trae línea dorada y
	-- esquinas como hijos, que un UIListLayout directo acomodaría mal.
	local content = make("Frame", {
		Name = "Contenido",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, 12),
		Size = UDim2.new(1, -36, 0, 0),
		ZIndex = 2,
	}, {
		make("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame
	Kit.label({
		Name = "Etiqueta",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 16),
		Text = Strings.Get("INTRO_ROLE_LABEL"),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = content,
	})
	Kit.label({
		Name = "Rol",
		FontFace = Theme.FontTitle,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, if touch then 32 else 40),
		Text = roleName,
		TextColor3 = Theme.Gold,
		TextSize = if touch then 28 else 36,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = content,
	})
	make("Frame", {
		Name = "Color",
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		LayoutOrder = 3,
		Size = UDim2.new(0.4, 0, 0, 2),
		ZIndex = 2,
		Parent = content,
	})
	if info and info ~= "" then
		Kit.label({
			Name = "Info",
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = Theme.FontRegular,
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 0),
			Text = info,
			TextColor3 = Theme.Text,
			TextSize = if touch then 14 else 16,
			TextTruncate = Enum.TextTruncate.None,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
			Parent = content,
		})
	end

	local panel = Kit.panel({
		Name = "Panel",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, 120),
	})
	content.Parent = panel

	-- CanvasGroup para que todo aparezca y se vaya junto. El panel va con
	-- 8 px de margen porque las esquinas sobresalen y el grupo las recorta.
	local card = make("CanvasGroup", {
		Name = "TarjetaRol",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Position = UDim2.new(0.5, 0, 0.17, 12),
		Size = UDim2.fromOffset(width, 136),
		ZIndex = 8,
		Parent = self.Gui,
	}, { panel }) :: CanvasGroup
	local close = make("TextButton", {
		Name = "Cerrar",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 9,
		Parent = card,
	}) :: TextButton

	-- El alto sale del texto (ya acomodado un cuadro después).
	task.wait()
	local height = math.max(60, content.AbsoluteSize.Y + 26)
	panel.Size = UDim2.new(1, -16, 0, height)
	card.Size = UDim2.fromOffset(width, height + 16)

	TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		GroupTransparency = 0,
		Position = UDim2.new(0.5, 0, 0.17, 0),
	}):Play()

	local closed = false
	local thread = coroutine.running()
	local function finish()
		if closed then
			return
		end
		closed = true
		local tween = TweenService:Create(card, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			GroupTransparency = 1,
		})
		tween.Completed:Connect(function()
			card:Destroy()
			task.spawn(thread)
		end)
		tween:Play()
	end
	close.Activated:Connect(finish)
	task.delay(seconds, finish)
	coroutine.yield()
end

function IntroUi.Destroy(self: IntroUi)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self.Gui:Destroy()
end

return IntroUi
