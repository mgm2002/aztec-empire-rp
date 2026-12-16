--!strict
-- Menú de inicio clásico que sale al terminar la intro, con el Templo Mayor
-- de fondo (la cámara la mueve IntroController): logo arriba y debajo
-- Jugar, Opciones y Tienda.
--
--   local menu = MainMenu.new(playerGui, "rbxassetid://...")   (logo; nil o "" = título en texto)
--   menu.PlayPressed:Connect(...)     Jugar
--   menu.ReplayPressed:Connect(...)   Opciones > Ver la intro otra vez
--   menu:Show()  /  menu:Hide()
--   menu:Destroy()
--
-- Opciones: gráficos Normal / Ligeros (Cinematic/Graphics) y volver a ver la
-- intro. Tienda: aviso de "muy pronto" (todavía no hay pases a la venta).
-- Funciona con mouse, toque, teclado y control.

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
local Graphics = require(script.Parent.Graphics)

local make = Kit.make

local MainMenu = {}
MainMenu.__index = MainMenu

export type MainMenu = typeof(setmetatable(
	{} :: {
		Gui: ScreenGui,
		PlayPressed: any,
		ReplayPressed: any,
		_root: CanvasGroup,
		_logo: GuiObject,
		_logoScale: UIScale,
		_pages: { [string]: GuiObject },
		_page: string,
		_firstButton: { [string]: GuiObject },
		_buttons: { { Box: GuiObject, Page: string, Action: () -> () } },
		_hovered: { Box: GuiObject, Page: string, Action: () -> () }?,
		_choices: { [boolean]: GuiObject },
		_scale: number,
		_shown: boolean,
		_lastPress: number,
		_connections: { RBXScriptConnection },
	},
	MainMenu
))

local LOGO_ASPECT = 1024 / 367 -- LogoMenu.png
local GOLD_LIGHT = Color3.fromRGB(246, 214, 140)
local INK = Color3.fromRGB(10, 8, 6)
local STRIP = Color3.fromRGB(22, 20, 18)
local STRIP_HOVER = Theme.TurquoiseDark
local BUTTON_HEIGHT = 56
local BUTTON_WIDTH = 340
local GAP = 12
local MAIN_TOP = 0.62 -- dónde empiezan Jugar / Opciones / Tienda (fracción de la altura; antes 0.5)
local HOVER = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHOW = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local HIDE = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.In)

-- Transparencia de tira que se desvanece en las puntas (como los menús clásicos).
local FADE_ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.16, 0.12),
	NumberSequenceKeypoint.new(0.84, 0.12),
	NumberSequenceKeypoint.new(1, 1),
})
local FADE_LINE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.15),
	NumberSequenceKeypoint.new(0.8, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

local function gradientFrame(name: string, anchorY: number, height: number, from: number, to: number): Frame
	return make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0, anchorY),
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, anchorY),
		Size = UDim2.fromScale(1, height),
		ZIndex = 1,
	}, {
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(from, to),
		}),
	})
end

-- Tira con texto: fondo oscuro que se desvanece en las puntas y dos líneas doradas.
local function strip(name: string, text: string, order: number, width: number, height: number, textSize: number): (TextButton, Frame, TextLabel, UIScale)
	local fill = make("Frame", {
		Name = "Fondo",
		BackgroundColor3 = STRIP,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, {
		make("UIGradient", { Transparency = FADE_ENDS }),
	}) :: Frame
	local function line(lineName: string, anchorY: number): Frame
		return make("Frame", {
			Name = lineName,
			AnchorPoint = Vector2.new(0, anchorY),
			BackgroundColor3 = Theme.Gold,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, anchorY),
			Size = UDim2.new(1, 0, 0, 2),
			ZIndex = 3,
		}, {
			make("UIGradient", { Transparency = FADE_LINE }),
		})
	end
	local label = make("TextLabel", {
		Name = "Texto",
		BackgroundTransparency = 1,
		FontFace = Theme.FontTitle,
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = textSize,
		TextStrokeColor3 = INK,
		TextStrokeTransparency = 0.55,
		ZIndex = 4,
	}) :: TextLabel
	local scale = make("UIScale", { Name = "Escala" }) :: UIScale
	local button = make("TextButton", {
		Name = name,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Selectable = true,
		Size = UDim2.fromOffset(width, height),
		Text = "",
		ZIndex = 2,
	}, {
		fill,
		line("LineaArriba", 0),
		line("LineaAbajo", 1),
		label,
		scale,
	}) :: TextButton
	return button, fill, label, scale
end

local function list(name: string): Frame
	return make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(BUTTON_WIDTH + 80, 0),
		Visible = false,
		ZIndex = 2,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		make("UIScale", { Name = "Escala" }),
	})
end

local function text(name: string, value: string, order: number, size: number, color: Color3, font: Font): TextLabel
	return make("TextLabel", {
		Name = name,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		LayoutOrder = order,
		Size = UDim2.fromOffset(BUTTON_WIDTH + 60, 0),
		Text = value,
		TextColor3 = color,
		TextSize = size,
		TextStrokeColor3 = INK,
		TextStrokeTransparency = 0.5,
		TextWrapped = true,
		ZIndex = 4,
	})
end

-- "123456" o "rbxassetid://123456" -> "rbxassetid://123456"; vacío o nil -> nil.
local function imageId(value: string?): string?
	if not value then
		return nil
	end
	local trimmed = (string.gsub(value, "%s+", ""))
	if trimmed == "" then
		return nil
	end
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	return trimmed
end

function MainMenu.new(playerGui: Instance, logoValue: string?): MainMenu
	local logo = imageId(logoValue)
	local gui = make("ScreenGui", {
		Name = "MenuPrincipal",
		DisplayOrder = 95, -- encima de la intro (90); debajo de la barra de carga (100)
		Enabled = true,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui

	local root = make("CanvasGroup", {
		Name = "Menu",
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = gui,
	}, {
		gradientFrame("SombraArriba", 0, 0.36, 0.45, 1),
		gradientFrame("SombraAbajo", 1, 0.62, 1, 0.3),
	}) :: CanvasGroup

	-- Las páginas de botones van en medio; cada una escala sola (celulares
	-- chicos y pantallas grandes) sin moverse del centro.
	local center = make("Frame", {
		Name = "Centro",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = root,
	}) :: Frame

	------------------------------------------------------------ logo

	local logoScale = make("UIScale", { Name = "Entrada", Scale = 1.06 }) :: UIScale
	local logoBox: GuiObject
	if logo then
		logoBox = make("ImageLabel", {
			Name = "Logo",
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Image = logo,
			Position = UDim2.new(0.5, 0, 0.06, 0),
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(0.5, 0.5),
			ZIndex = 3,
			Parent = root,
		}, {
			make("UIAspectRatioConstraint", {
				AspectRatio = LOGO_ASPECT,
				DominantAxis = Enum.DominantAxis.Width,
			}),
			make("UISizeConstraint", {
				MaxSize = Vector2.new(660, 237),
				MinSize = Vector2.new(260, 93),
			}),
			logoScale,
		})
	else
		-- Sin logo subido todavía: el nombre en letras doradas.
		logoBox = make("Frame", {
			Name = "Logo",
			AnchorPoint = Vector2.new(0.5, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0.08, 0),
			Size = UDim2.fromScale(0.9, 0),
			ZIndex = 3,
			Parent = root,
		}, {
			make("UIListLayout", {
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 4),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			text("Nombre", Strings.Get("MENU_TITLE"), 1, 64, GOLD_LIGHT, Theme.FontTitle),
			text("Ciudad", Strings.Get("MENU_SUBTITLE"), 2, 30, Theme.Text, Theme.FontTitle),
			logoScale,
		})
		for _, child in logoBox:GetChildren() do
			if child:IsA("TextLabel") then
				child.Size = UDim2.fromScale(1, 0)
			end
		end
	end
	logoScale.Parent = logoBox

	------------------------------------------------------------ páginas

	local self = setmetatable({
		Gui = gui,
		PlayPressed = Signal.new(),
		ReplayPressed = Signal.new(),
		_root = root,
		_logo = logoBox,
		_logoScale = logoScale,
		_pages = {},
		_page = "Principal",
		_firstButton = {},
		_buttons = {},
		_hovered = nil,
		_choices = {},
		_scale = 1,
		_shown = false,
		_lastPress = 0,
		_connections = {},
	}, MainMenu)

	local function addButton(page: Frame, pageName: string, name: string, label: string, order: number, action: () -> ())
		local button, fill, textLabel, buttonScale = strip(name, label, order, BUTTON_WIDTH, BUTTON_HEIGHT, 28)
		button.Parent = page
		local function hover(on: boolean)
			TweenService:Create(fill, HOVER, { BackgroundColor3 = if on then STRIP_HOVER else STRIP }):Play()
			TweenService:Create(textLabel, HOVER, { TextColor3 = if on then GOLD_LIGHT else Theme.Text }):Play()
			TweenService:Create(buttonScale, HOVER, { Scale = if on then 1.05 else 1 }):Play()
		end
		local entry = { Box = button :: GuiObject, Page = pageName, Action = action }
		table.insert(self._connections, button.MouseEnter:Connect(function()
			self._hovered = entry
			hover(true)
		end))
		table.insert(self._connections, button.MouseLeave:Connect(function()
			if self._hovered == entry then
				self._hovered = nil
			end
			hover(false)
		end))
		table.insert(self._connections, button.SelectionGained:Connect(function()
			hover(true)
		end))
		table.insert(self._connections, button.SelectionLost:Connect(function()
			hover(false)
		end))
		table.insert(self._connections, button.Activated:Connect(function()
			self:_press(action)
		end))
		table.insert(self._buttons, entry)
		if not self._firstButton[pageName] then
			self._firstButton[pageName] = button
		end
		return button
	end

	-- Principal: Jugar, Opciones, Tienda.
	local main = list("Principal")
	main.Parent = center
	local play = addButton(main, "Principal", "Jugar", Strings.Get("MENU_PLAY"), 1, function()
		self:Hide()
		self.PlayPressed:Fire()
	end)
	-- Modal: suelta el mouse aunque el juego lo tenga fijo al centro.
	play.Modal = true
	addButton(main, "Principal", "Opciones", Strings.Get("MENU_OPTIONS"), 2, function()
		self:_open("Opciones")
	end)
	addButton(main, "Principal", "Tienda", Strings.Get("MENU_SHOP"), 3, function()
		self:_open("Tienda")
	end)

	-- Opciones: gráficos y volver a ver la intro.
	local options = list("Opciones")
	options.Parent = center
	text("Titulo", Strings.Get("MENU_OPTIONS"), 1, 40, GOLD_LIGHT, Theme.FontTitle).Parent = options
	text("Graficos", Strings.Get("MENU_GRAPHICS"), 2, 22, Theme.Text, Theme.FontTitle).Parent = options
	local choiceRow = make("Frame", {
		Name = "Eleccion",
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Size = UDim2.fromOffset(BUTTON_WIDTH, 44),
		ZIndex = 2,
		Parent = options,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for index, isLight in { false, true } do
		local key = if isLight then "MENU_GRAPHICS_LIGHT" else "MENU_GRAPHICS_NORMAL"
		local button = strip(if isLight then "Ligeros" else "Normal", Strings.Get(key), index, 160, 44, 22)
		button.Parent = choiceRow
		self._choices[isLight] = button
		local function action()
			Graphics.SetLight(isLight)
			self:_refreshChoices()
		end
		table.insert(self._connections, button.Activated:Connect(function()
			self:_press(action)
		end))
		local entry = { Box = button :: GuiObject, Page = "Opciones", Action = action }
		table.insert(self._connections, button.MouseEnter:Connect(function()
			self._hovered = entry
		end))
		table.insert(self._connections, button.MouseLeave:Connect(function()
			if self._hovered == entry then
				self._hovered = nil
			end
		end))
		table.insert(self._buttons, entry)
	end
	text("Ayuda", Strings.Get("MENU_GRAPHICS_HINT"), 4, 15, Theme.TextDim, Theme.FontRegular).Parent = options
	addButton(options, "Opciones", "VerIntro", Strings.Get("MENU_REPLAY"), 5, function()
		self:Hide()
		self.ReplayPressed:Fire()
	end)
	addButton(options, "Opciones", "Volver", Strings.Get("MENU_BACK"), 6, function()
		self:_open("Principal")
	end)

	-- Tienda: todavía no hay nada a la venta.
	local shop = list("Tienda")
	shop.Parent = center
	text("Titulo", Strings.Get("MENU_SHOP"), 1, 40, GOLD_LIGHT, Theme.FontTitle).Parent = shop
	text("Aviso", Strings.Get("MENU_SHOP_SOON"), 2, 20, Theme.Text, Theme.FontRegular).Parent = shop
	addButton(shop, "Tienda", "Volver", Strings.Get("MENU_BACK"), 3, function()
		self:_open("Principal")
	end)

	self._pages = { Principal = main, Opciones = options, Tienda = shop }
	main.Visible = true
	self:_refreshChoices()

	-- Respaldo del clic (con la intro, en Studio a veces el Activated no llegaba).
	-- Con mouse se usa el botón sobre el que está el cursor (lo decide el motor,
	-- el mismo que pinta el resaltado): calcular la posición a mano fallaba por
	-- unos 36 px en Studio con la barra del emulador y "Opciones" abría "Tienda".
	-- Con toque se revisa a mano si el toque cayó sobre un botón.
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input)
			if not self._shown then
				return
			end
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
				return
			end
			if kind == Enum.UserInputType.MouseButton1 then
				local hovered = self._hovered
				if hovered and hovered.Page == self._page then
					self:_press(hovered.Action)
				end
				return
			end
			local at = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
			for _, entry in self._buttons do
				if entry.Page == self._page then
					local corner, size = entry.Box.AbsolutePosition, entry.Box.AbsoluteSize
					if at.X >= corner.X and at.X <= corner.X + size.X and at.Y >= corner.Y and at.Y <= corner.Y + size.Y then
						self:_press(entry.Action)
						return
					end
				end
			end
		end)
	)

	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(
			self._connections,
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				self:_layout()
			end)
		)
	end
	gui.Parent = playerGui
	self:_layout()
	return self
end

-- Un mismo toque puede llegar por Activated y por el respaldo: solo cuenta una vez.
function MainMenu._press(self: MainMenu, action: () -> ())
	local now = os.clock()
	if not self._shown or now - self._lastPress < 0.35 then
		return
	end
	self._lastPress = now
	action()
end

function MainMenu._layout(self: MainMenu)
	local size = viewport()
	self._scale = math.clamp(size.Y / 760, 0.62, 1.2)
	-- Celulares en horizontal: Opciones y Tienda no caben debajo del logo,
	-- así que ahí el logo se esconde y la página sube. En la página
	-- principal el logo siempre se ve y los botones empiezan debajo de él.
	local compact = size.Y < 600 and self._page ~= "Principal"
	self._logo.Visible = not compact
	local logoBottom = self._logo.AbsolutePosition.Y + self._logo.AbsoluteSize.Y
	local belowLogo = logoBottom + 24
	-- Principal (Jugar, Opciones, Tienda): bajados (Maxi 15-dic) para que se
	-- vea el Templo Mayor entre el logo y los botones, sin salirse de la
	-- pantalla. Las demás páginas son más altas y quedan a media pantalla.
	local mainHeight = (3 * BUTTON_HEIGHT + 2 * GAP) * self._scale
	local mainTop = math.max(belowLogo, math.min(size.Y * MAIN_TOP, size.Y - mainHeight - 28))
	local otherTop = if compact then size.Y * 0.06 else math.max(size.Y * 0.5, belowLogo)
	for pageName, page in self._pages do
		page.Position = UDim2.new(0.5, 0, 0, if pageName == "Principal" then mainTop else otherTop)
		local pageScale = page:FindFirstChild("Escala") :: UIScale?
		if pageScale then
			pageScale.Scale = self._scale
		end
	end
end

function MainMenu._refreshChoices(self: MainMenu)
	local lightOn = Graphics.IsLight()
	for isLight, button in self._choices do
		local fill = button:FindFirstChild("Fondo") :: Frame?
		local label = button:FindFirstChild("Texto") :: TextLabel?
		local selected = isLight == lightOn
		if fill then
			fill.BackgroundColor3 = if selected then STRIP_HOVER else STRIP
		end
		if label then
			label.TextColor3 = if selected then GOLD_LIGHT else Theme.TextDim
		end
	end
end

function MainMenu._open(self: MainMenu, name: string)
	for pageName, page in self._pages do
		page.Visible = pageName == name
	end
	self._page = name
	self._hovered = nil
	self:_refreshChoices() -- por si los gráficos Ligeros se pusieron solos durante el vuelo
	self:_layout()
	-- El logo acaba de mostrarse u ocultarse: su tamaño real llega al siguiente cuadro.
	task.defer(function()
		self:_layout()
	end)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = self._firstButton[name]
	end
end

function MainMenu.Show(self: MainMenu)
	if self._shown then
		return
	end
	self._shown = true
	self._lastPress = os.clock() -- que un clic de "Saltar" no caiga en Jugar
	self:_open("Principal")
	self._root.Visible = true
	self._root.GroupTransparency = 1
	self._logoScale.Scale = 1.06
	TweenService:Create(self._root, SHOW, { GroupTransparency = 0 }):Play()
	TweenService:Create(self._logoScale, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.defer(function()
		self:_layout()
	end)
end

function MainMenu.Hide(self: MainMenu)
	if not self._shown then
		return
	end
	self._shown = false
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.Gui) then
		GuiService.SelectedObject = nil
	end
	local tween = TweenService:Create(self._root, HIDE, { GroupTransparency = 1 })
	tween.Completed:Connect(function()
		if not self._shown then
			self._root.Visible = false
		end
	end)
	tween:Play()
end

function MainMenu.Destroy(self: MainMenu)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self._shown = false
	self.Gui:Destroy()
end

return MainMenu
