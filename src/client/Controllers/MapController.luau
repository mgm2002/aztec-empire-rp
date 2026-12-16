--!strict
-- MapController: mapa a pantalla completa, estilo GTA (pedido de Max, 14-dic).
--
-- Se abre con el botón Mapa de arriba o con la tecla M (Config.Map.Key).
-- Muestra la vista cenital de todo el Terreno (Config.Map.Layers), y encima:
--   * tu punto: flecha que mira hacia donde mira tu personaje
--   * tu casa (glifo calli), si tienes una (ReplicatedStorage.CasasInfo)
--   * los demás jugadores: punto del color de su rol y su nombre al acercar
--   * nombres de lugares al acercar (Config.Map.Places)
-- Arrastra para moverlo; rueda del ratón, pellizco o + y - para acercar.
--
-- Las posiciones lejanas salen del atributo MapaPos que escribe MapService
-- (con StreamingEnabled los personajes lejanos no llegan al cliente).
-- Norte (-Z) arriba, X a la derecha: pantalla = centro + (mundo - centro) * k.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Parent.UI.Assets)
local Kit = require(script.Parent.Parent.UI.Kit)
local BaseTheme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local Map = Config.Map

local MapController = {}

-- Colores del códice de amate (los mismos del menú de casas).
local INK = Color3.fromRGB(28, 20, 14)
local CREAM = Color3.fromRGB(246, 234, 206)
local SHEET_COLOR = Color3.fromRGB(238, 226, 198)
local SEAL_RED = Color3.fromRGB(158, 46, 32)
local OCHRE = Color3.fromRGB(196, 140, 44)
local TURQUOISE = Color3.fromRGB(36, 120, 112)
local HOME_YELLOW = Color3.fromRGB(255, 214, 72)
local FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local FONT_TITLE = BaseTheme.FontTitle

local HEADER = 52
local ZOOM_STEP = 1.35

local player = Players.LocalPlayer

local gui: ScreenGui? = nil
local viewport: GuiButton? = nil
local canvas: Frame? = nil
local overlay: Frame? = nil
local legendCount: TextLabel? = nil
local meMarker: Frame? = nil
local homeMarker: Frame? = nil
local placeLabels: { { label: TextLabel, x: number, z: number } } = {}
local others: { [Player]: Frame } = {}

local isOpen = false
local center = Vector2.zero -- (X, Z) del mundo en el centro de la pantalla
local span = Map.OpenSpan -- studs que caben en el lado corto
local renderConnection: RBXScriptConnection? = nil

---------------------------------------------------------------- utilidades

local function scale(): number
	local frame = viewport
	if not frame then
		return 1
	end
	local size = frame.AbsoluteSize
	return math.max(1, math.min(size.X, size.Y)) / span
end

local function clampCenter()
	local x0, z0 = Map.WorldX0, Map.WorldZ0
	center = Vector2.new(
		math.clamp(center.X, x0, x0 + Map.WorldSize),
		math.clamp(center.Y, z0, z0 + Map.WorldSize)
	)
end

local function toScreen(x: number, z: number): Vector2
	local frame = viewport :: GuiButton
	local size = frame.AbsoluteSize
	local k = scale()
	return Vector2.new(size.X / 2 + (x - center.X) * k, size.Y / 2 + (z - center.Y) * k)
end

-- Punto de la pantalla (relativo al mapa) -> punto del mundo (X, Z).
local function toWorld(point: Vector2): Vector2
	local frame = viewport :: GuiButton
	local size = frame.AbsoluteSize
	local k = scale()
	return Vector2.new(center.X + (point.X - size.X / 2) / k, center.Y + (point.Y - size.Y / 2) / k)
end

-- Acercar o alejar dejando quieto el punto del mundo bajo `anchor`.
local function zoomAt(factor: number, anchor: Vector2?)
	local frame = viewport
	if not frame then
		return
	end
	local point = anchor or frame.AbsoluteSize / 2
	local before = toWorld(point)
	span = math.clamp(span * factor, Map.MinSpan, Map.MaxSpan)
	local after = toWorld(point)
	center += before - after
	clampCenter()
end

local function rootOf(target: Player): BasePart?
	local character = target.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Posición (X, Z) de un jugador: su personaje si el cliente lo tiene, si no
-- lo que publicó el servidor.
local function positionOf(target: Player): Vector2?
	local root = rootOf(target)
	if root then
		return Vector2.new(root.Position.X, root.Position.Z)
	end
	local published = target:GetAttribute("MapaPos")
	if typeof(published) == "Vector3" then
		return Vector2.new(published.X, published.Z)
	end
	return nil
end

-- Dónde vives (como el menú de casas): primero la casa normal, si no la
-- residencia de Noble.
local function findHome(): Vector2?
	local folder = ReplicatedStorage:FindFirstChild("CasasInfo")
	if not folder then
		return nil
	end
	local noble: Vector3? = nil
	for _, info in folder:GetChildren() do
		if HouseRules.Owner(info) == player.UserId then
			local position = info:GetAttribute("Posicion")
			if typeof(position) == "Vector3" then
				if not HouseRules.IsNobleResidence(info) then
					return Vector2.new(position.X, position.Z)
				end
				noble = position
			end
		end
	end
	return if noble then Vector2.new(noble.X, noble.Z) else nil
end

-- Se busca dos veces por segundo, no en cada cuadro.
local homeCache: Vector2? = nil
local homeCheckedAt = -math.huge
local function homePosition(): Vector2?
	if os.clock() - homeCheckedAt > 0.5 then
		homeCheckedAt = os.clock()
		homeCache = findHome()
	end
	return homeCache
end

---------------------------------------------------------------- piezas

local function label(props: { [string]: any }): TextLabel
	if props.FontFace == nil then
		props.FontFace = FONT
	end
	if props.TextColor3 == nil then
		props.TextColor3 = INK
	end
	if props.TextStrokeTransparency == nil then
		props.TextStrokeTransparency = 1
	end
	return Kit.label(props)
end

-- Hoja de amate (el mismo papel del menú de casas).
local function paper(props: { [string]: any }): Frame
	props.BackgroundColor3 = SHEET_COLOR
	props.BorderSizePixel = 0
	local frame = make("Frame", props)
	if Assets.Amate and Assets.Amate ~= "" then
		make("ImageLabel", {
			Name = "Amate",
			BackgroundTransparency = 1,
			Image = Assets.Amate,
			ImageTransparency = 0.78,
			ScaleType = Enum.ScaleType.Tile,
			Size = UDim2.fromScale(1, 1),
			TileSize = UDim2.fromOffset(512, 512),
			ZIndex = frame.ZIndex,
			Parent = frame,
		})
	end
	make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 2, Parent = frame })
	return frame
end

local function seal(text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local button = make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = FONT,
		Size = size,
		Text = text,
		TextColor3 = CREAM,
		TextSize = 20,
		ZIndex = 12,
	}, {
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = INK, Thickness = 2 }),
	})
	button.Activated:Connect(onClick)
	return button
end

-- Flecha del jugador: círculo dorado con un triángulo que gira.
local function arrowMarker(): Frame
	return make("Frame", {
		Name = "Tu",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = HOME_YELLOW,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 9,
	}, {
		Kit.corner(13),
		make("UIStroke", { Color = INK, Thickness = 2.5 }),
		label({
			Name = "Flecha",
			AnchorPoint = Vector2.new(0.5, 0.5),
			FontFace = BaseTheme.Font,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Text = "▲",
			TextColor3 = SEAL_RED,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 10,
		}),
	})
end

local function homeIcon(): Frame
	local hasGlyph = Assets.Calli ~= nil and Assets.Calli ~= ""
	return make("Frame", {
		Name = "TuCasa",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(34, 34),
		Visible = false,
		ZIndex = 8,
	}, {
		make("ImageLabel", {
			Name = "Calli",
			BackgroundTransparency = 1,
			Image = if hasGlyph then Assets.Calli else "",
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
			Visible = hasGlyph,
			ZIndex = 8,
		}),
		make("Frame", {
			Name = "Sello",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = OCHRE,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(20, 20),
			Visible = not hasGlyph,
			ZIndex = 8,
		}, { make("UIStroke", { Color = INK, Thickness = 2 }) }),
		label({
			Name = "Nombre",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.fromOffset(90, 16),
			Text = Strings.Get("MAP_HOME"),
			TextColor3 = HOME_YELLOW,
			TextSize = 14,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			TextStrokeTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 8,
		}),
	})
end

local function playerDot(target: Player): Frame
	local dot = make("Frame", {
		Name = "Jugador_" .. target.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = target.TeamColor.Color,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(14, 14),
		Visible = false,
		ZIndex = 7,
	}, {
		Kit.corner(7),
		make("UIStroke", { Color = INK, Thickness = 2 }),
		label({
			Name = "Nombre",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0, -2),
			Size = UDim2.fromOffset(160, 16),
			Text = target.DisplayName,
			TextColor3 = CREAM,
			TextSize = 13,
			TextStrokeColor3 = INK,
			TextStrokeTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 7,
		}),
	})
	dot.Parent = overlay
	return dot
end

local function legendRow(order: number, icon: GuiObject, text: string): (Frame, TextLabel)
	local textLabel = label({
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -30, 1, 0),
		Text = text,
		TextSize = 14,
		ZIndex = 12,
	})
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromOffset(12, 11)
	icon.ZIndex = 12
	for _, child in icon:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex = 13
		end
	end
	local row = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 22),
		ZIndex = 12,
	}, { icon, textLabel })
	return row, textLabel
end

---------------------------------------------------------------- armar

local function buildLayers(parent: Frame)
	for _, layer in Map.Layers do
		local holder = make("Frame", {
			Name = layer.Name,
			BackgroundTransparency = 1,
			Position = UDim2.fromScale((layer.X0 - Map.WorldX0) / Map.WorldSize, (layer.Z0 - Map.WorldZ0) / Map.WorldSize),
			Size = UDim2.fromScale(layer.Size / Map.WorldSize, layer.Size / Map.WorldSize),
			ZIndex = 2,
			Parent = parent,
		})
		for row = 0, layer.Rows - 1 do
			for col = 0, layer.Cols - 1 do
				local id = layer.Images[row * layer.Cols + col + 1]
				if id and id ~= "" then
					-- +1 px para que no se vea raya entre piezas.
					make("ImageLabel", {
						Name = `Pieza_{row + 1}_{col + 1}`,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Image = id,
						Position = UDim2.fromScale(col / layer.Cols, row / layer.Rows),
						Size = UDim2.new(1 / layer.Cols, 1, 1 / layer.Rows, 1),
						ZIndex = 2,
						Parent = holder,
					})
				end
			end
		end
	end
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Mapa",
		DisplayOrder = 40,
		Enabled = false,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	local view = make("TextButton", {
		Name = "Vista",
		Active = true,
		AutoButtonColor = false,
		BackgroundColor3 = Map.Water,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = screen,
	})
	viewport = view

	local world = make("Frame", {
		Name = "Lienzo",
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = view,
	})
	buildLayers(world)
	canvas = world

	local top = make("Frame", {
		Name = "Marcas",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = view,
	})
	overlay = top

	for _, place in Map.Places do
		local placeLabel = label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			FontFace = FONT_TITLE,
			Size = UDim2.fromOffset(220, 22),
			Text = Strings.Get(place.Key),
			TextColor3 = INK,
			TextSize = 18,
			TextStrokeColor3 = CREAM,
			TextStrokeTransparency = 0.1,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 6,
			Parent = top,
		})
		table.insert(placeLabels, { label = placeLabel, x = place.X, z = place.Z })
	end

	local home = homeIcon()
	home.Parent = top
	homeMarker = home
	local me = arrowMarker()
	me.Parent = top
	meMarker = me

	-- Encabezado de amate: título, ayuda y cerrar.
	local header = paper({
		Name = "Encabezado",
		Size = UDim2.new(1, 0, 0, HEADER),
		ZIndex = 11,
		Parent = screen,
	})
	label({
		FontFace = FONT_TITLE,
		Position = UDim2.fromOffset(18, 6),
		Size = UDim2.new(0.5, 0, 0, 30),
		Text = Strings.Get("MAP_TITLE"),
		TextColor3 = SEAL_RED,
		TextSize = 28,
		ZIndex = 12,
		Parent = header,
	})
	label({
		Name = "Ayuda",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -70, 0.5, 0),
		Size = UDim2.new(0.5, -80, 0, 18),
		Text = Strings.Get(if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			then "MAP_HINT_TOUCH"
			else "MAP_HINT"),
		TextColor3 = Color3.fromRGB(96, 64, 38),
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 12,
		Parent = header,
	})
	local close = seal("X", SEAL_RED, UDim2.fromOffset(40, 36), function()
		MapController.Close()
	end)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.5, 0)
	close.Parent = header
	-- Greca bajo el encabezado.
	if Assets.Greca and Assets.Greca ~= "" then
		make("ImageLabel", {
			Name = "Greca",
			BackgroundTransparency = 1,
			Image = Assets.Greca,
			Position = UDim2.new(0, 0, 1, 0),
			ScaleType = Enum.ScaleType.Tile,
			Size = UDim2.new(1, 0, 0, 14),
			TileSize = UDim2.fromOffset(19, 14),
			ZIndex = 11,
			Parent = header,
		})
	end

	-- Acercar, alejar y centrar (abajo a la derecha).
	local controls = make("Frame", {
		Name = "Controles",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.fromOffset(110, 140),
		ZIndex = 11,
		Parent = screen,
	}, {
		make("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	local plus = seal("+", TURQUOISE, UDim2.fromOffset(44, 40), function()
		zoomAt(1 / ZOOM_STEP)
	end)
	plus.LayoutOrder = 1
	plus.TextSize = 26
	plus.Parent = controls
	local minus = seal("−", TURQUOISE, UDim2.fromOffset(44, 40), function()
		zoomAt(ZOOM_STEP)
	end)
	minus.LayoutOrder = 2
	minus.TextSize = 26
	minus.Parent = controls
	local recenter = seal(Strings.Get("MAP_CENTER"), OCHRE, UDim2.fromOffset(110, 36), function()
		local here = positionOf(player)
		if here then
			center = here
			clampCenter()
		end
	end)
	recenter.LayoutOrder = 3
	recenter.TextColor3 = INK
	recenter.TextSize = 15
	recenter.Parent = controls

	-- Leyenda (abajo a la izquierda).
	local legend = paper({
		Name = "Leyenda",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.fromOffset(170, 92),
		ZIndex = 11,
		Parent = screen,
	})
	-- Los renglones van en su propio marco: la hoja de amate no entra en la lista.
	local rows = make("Frame", {
		Name = "Renglones",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 12,
		Parent = legend,
	}, {
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 8),
		}),
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local youIcon = arrowMarker()
	youIcon.Size = UDim2.fromOffset(20, 20)
	;(youIcon:FindFirstChild("Flecha") :: TextLabel).TextSize = 13
	legendRow(1, youIcon, Strings.Get("MAP_YOU")).Parent = rows
	local homeLegend = homeIcon()
	homeLegend.Visible = true
	homeLegend.Size = UDim2.fromOffset(22, 22)
	;(homeLegend:FindFirstChild("Nombre") :: TextLabel).Visible = false
	legendRow(2, homeLegend, Strings.Get("MAP_HOME")).Parent = rows
	local dot = make("Frame", {
		BackgroundColor3 = CREAM,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 12),
	}, { Kit.corner(6), make("UIStroke", { Color = INK, Thickness = 2 }) })
	local playersRow, count = legendRow(3, dot, "")
	playersRow.Parent = rows
	legendCount = count

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

---------------------------------------------------------------- dibujar

local function place(object: GuiObject, at: Vector2?): boolean
	if not at then
		object.Visible = false
		return false
	end
	local screenPoint = toScreen(at.X, at.Y)
	local view = (viewport :: GuiButton).AbsoluteSize
	local margin = 40
	local inside = screenPoint.X > -margin and screenPoint.Y > -margin
		and screenPoint.X < view.X + margin and screenPoint.Y < view.Y + margin
	object.Visible = inside
	if inside then
		object.Position = UDim2.fromOffset(math.round(screenPoint.X), math.round(screenPoint.Y))
	end
	return inside
end

local function render()
	local frame = viewport
	local world = canvas
	if not (frame and world) then
		return
	end
	local size = frame.AbsoluteSize
	local k = scale()
	world.Size = UDim2.fromOffset(Map.WorldSize * k, Map.WorldSize * k)
	world.Position = UDim2.fromOffset(
		size.X / 2 + (Map.WorldX0 - center.X) * k,
		size.Y / 2 + (Map.WorldZ0 - center.Y) * k
	)

	local showNames = span <= Map.NamesSpan
	for _, entry in placeLabels do
		if showNames then
			place(entry.label, Vector2.new(entry.x, entry.z))
		else
			entry.label.Visible = false
		end
	end

	if homeMarker then
		place(homeMarker, homePosition())
	end

	for target, dot in others do
		local at = if Map.ShowOtherPlayers then positionOf(target) else nil
		if place(dot, at) then
			dot.BackgroundColor3 = target.TeamColor.Color
			local name = dot:FindFirstChild("Nombre") :: TextLabel?
			if name then
				name.Visible = showNames
			end
		end
	end
	if legendCount then
		legendCount.Text = Strings.Get("MAP_PLAYERS", { count = #Players:GetPlayers() })
	end

	local me = meMarker
	if me then
		place(me, positionOf(player))
		local root = rootOf(player)
		local arrow = me:FindFirstChild("Flecha") :: TextLabel?
		if root and arrow then
			-- 0 = norte (-Z); positivo = hacia el este, en el sentido del reloj.
			local look = root.CFrame.LookVector
			arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
	end
end

---------------------------------------------------------------- entrada

local dragging = false
local lastMouse: Vector2? = nil
local touches: { [InputObject]: Vector2 } = {}

local function insetPoint(point: Vector2): Vector2
	-- InputObject.Position y AbsolutePosition no cuentan la barra de arriba.
	return point - (viewport :: GuiButton).AbsolutePosition
end

local function touchList(): { Vector2 }
	local list = {}
	for _, position in touches do
		table.insert(list, position)
	end
	return list
end

local function connectInput(view: GuiButton)
	view.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			lastMouse = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			touches[input] = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not isOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and dragging and lastMouse then
			local now = Vector2.new(input.Position.X, input.Position.Y)
			center -= (now - lastMouse) / scale()
			lastMouse = now
			clampCenter()
		elseif input.UserInputType == Enum.UserInputType.Touch and touches[input] then
			local before = touchList()
			touches[input] = Vector2.new(input.Position.X, input.Position.Y)
			local after = touchList()
			if #before == 1 then
				center -= (after[1] - before[1]) / scale()
				clampCenter()
			elseif #before >= 2 then
				-- Pellizco: acerca según la distancia entre los dedos y mueve
				-- con el punto medio.
				local d0 = (before[1] - before[2]).Magnitude
				local d1 = (after[1] - after[2]).Magnitude
				local mid0 = (before[1] + before[2]) / 2
				local mid1 = (after[1] + after[2]) / 2
				if d0 > 1 and d1 > 1 then
					zoomAt(d0 / d1, insetPoint(mid1))
				end
				center -= (mid1 - mid0) / scale()
				clampCenter()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			lastMouse = nil
		elseif input.UserInputType == Enum.UserInputType.Touch then
			touches[input] = nil
		end
	end)
end

-- La rueda del ratón acerca el mapa y no la cámara mientras está abierto.
local function onWheel(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not isOpen then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Change then
		local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		zoomAt(if input.Position.Z > 0 then 1 / ZOOM_STEP else ZOOM_STEP, insetPoint(mouse))
	end
	return Enum.ContextActionResult.Sink
end

---------------------------------------------------------------- abrir y cerrar

local function addPlayer(target: Player)
	if target == player or others[target] or not overlay then
		return
	end
	others[target] = playerDot(target)
end

local function removePlayer(target: Player)
	local dot = others[target]
	if dot then
		dot:Destroy()
		others[target] = nil
	end
end

function MapController.Open()
	if not gui then
		gui = build()
		connectInput(viewport :: GuiButton)
		for _, target in Players:GetPlayers() do
			addPlayer(target)
		end
	end
	if isOpen then
		return
	end
	isOpen = true
	span = Map.OpenSpan
	center = positionOf(player) or Vector2.new(1218, 558)
	clampCenter()
	;(gui :: ScreenGui).Enabled = true
	ContextActionService:BindActionAtPriority(
		"MapaZoom",
		onWheel,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.UserInputType.MouseWheel
	)
	renderConnection = RunService.RenderStepped:Connect(render)
	render()
end

function MapController.Close()
	if not isOpen then
		return
	end
	isOpen = false
	dragging = false
	table.clear(touches)
	ContextActionService:UnbindAction("MapaZoom")
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	if gui then
		gui.Enabled = false
	end
end

function MapController.Toggle()
	if isOpen then
		MapController.Close()
	else
		MapController.Open()
	end
end

function MapController.IsOpen(): boolean
	return isOpen
end

function MapController.Start()
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	ContextActionService:BindAction("MapaAbrir", function(_, state)
		if state == Enum.UserInputState.Begin then
			MapController.Toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Map.Key)
	-- Al morir o reaparecer no se queda abierto encima de todo.
	player.CharacterAdded:Connect(function()
		MapController.Close()
	end)
end

return MapController
