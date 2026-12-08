--!strict
-- Panel del jugador: retrato, vida, las 5 necesidades, rol, edad y cacao.
--
-- Tiene dos formas con las mismas funciones:
--   * con imagen (Assets.PlayerPanel): el panel de piedra de Max. La vida es
--     un aro alrededor del retrato, las 5 barras son las necesidades, la
--     casilla de la estrella lleva la edad y la del cacao el cacao.
--   * dibujado (sin imagen): marco de piedra por código con vida y energía
--     grandes y las otras necesidades en chico. El cacao va aparte.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type PlayerPanel = {
	Frame: GuiObject,
	Scale: UIScale,
	BaseSize: Vector2,
	Portrait: ImageLabel,
	HasCacao: boolean, -- true si el panel ya muestra el cacao
	CollapseButton: GuiButton?, -- flecha para plegar el panel (solo con imagen)
	SetHealth: (health: number, max: number) -> (),
	SetNeed: (id: string, value: number, max: number, low: boolean) -> (),
	SetRole: (roleName: string, age: number, color: Color3) -> (),
	SetCacao: (text: string) -> (),
}

local NEED_ORDER = { "Hunger", "Thirst", "Energy", "Cleanliness", "Wisdom" }
local NEED_ICONS: { [string]: string } = {
	Hunger = "🌽",
	Thirst = "💧",
	Energy = "⚡",
	Cleanliness = "🛁",
	Wisdom = "📜",
}

local NEED_NAMES: { [string]: string } = {
	Hunger = "NEED_HUNGER",
	Thirst = "NEED_THIRST",
	Energy = "NEED_ENERGY",
	Cleanliness = "NEED_CLEANLINESS",
	Wisdom = "NEED_WISDOM",
}

local FILL_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function icon(text: string, size: number): TextLabel
	return Kit.label({
		Name = "Icon",
		Text = text,
		TextSize = size,
		TextStrokeTransparency = 1,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	})
end

------------------------------------------------------------ con imagen

-- Medidas tomadas sobre la imagen recortada de Max (2564 x 1425).
local IMAGE_W, IMAGE_H = 2564, 1425
local MEDALLION = Vector2.new(382, 893) -- centro del medallón
local PORTRAIT_RADIUS = 240
local BAR_X0, BAR_X1 = 935, 2360
local SLOT_X0, SLOT_X1 = 800, 900 -- hueco del icono de cada barra
local BAR_ROWS = { { 50, 175 }, { 250, 370 }, { 425, 550 }, { 637, 757 }, { 825, 955 } }
local AGE_FIELD = { 1030, 1080, 1500, 1340 } -- casilla de la estrella
local CACAO_FIELD = { 1840, 1080, 2340, 1340 } -- casilla del cacao
local COLLAPSE_BUTTON = { 2370, 560, 2564, 850 } -- flecha para plegar el panel

local function place(object: GuiObject, x0: number, y0: number, x1: number, y1: number)
	object.Position = UDim2.fromScale(x0 / IMAGE_W, y0 / IMAGE_H)
	object.Size = UDim2.fromScale((x1 - x0) / IMAGE_W, (y1 - y0) / IMAGE_H)
end

-- Aro de vida hecho con segmentos pequeños alrededor del retrato (el truco
-- del degradado en UIStroke dejaba un hueco raro). Se llena en el sentido
-- del reloj desde arriba.
local RING_SEGMENTS = 72

local function newRing(radius: number, thickness: number): (Frame, { Frame })
	local ring = make("Frame", {
		Name = "HealthRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(radius * 2, radius * 2),
		ZIndex = 3,
	})
	-- Fondo oscuro del aro.
	make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(radius * 2, radius * 2),
		ZIndex = 3,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = Theme.Track, Thickness = thickness, Transparency = 0.2 }),
	}).Parent = ring

	local segments: { Frame } = {}
	local length = 2 * math.pi * radius / RING_SEGMENTS + 1 -- se enciman un poco: se ve continuo
	for index = 1, RING_SEGMENTS do
		local angle = (index - 0.5) / RING_SEGMENTS * 2 * math.pi -- 0 = arriba
		local segment = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Health,
			BorderSizePixel = 0,
			Position = UDim2.new(0.5, math.sin(angle) * radius, 0.5, -math.cos(angle) * radius),
			Rotation = math.deg(angle),
			Size = UDim2.fromOffset(length, thickness),
			ZIndex = 4,
		})
		segment.Parent = ring
		segments[index] = segment
	end
	return ring, segments
end

local function newImagePanel(): PlayerPanel
	local base = Vector2.new(470, math.floor(470 * IMAGE_H / IMAGE_W + 0.5))
	local scale = make("UIScale", {})
	local frame = make("ImageLabel", {
		Name = "Player",
		BackgroundTransparency = 1,
		Image = Assets.PlayerPanel,
		Size = UDim2.fromOffset(base.X, base.Y),
	}, { scale })

	-- Retrato dentro del medallón.
	local unit = base.X / IMAGE_W -- píxeles de pantalla por píxel de imagen
	local portrait = make("ImageLabel", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.TurquoiseDark,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(MEDALLION.X / IMAGE_W, MEDALLION.Y / IMAGE_H),
		Size = UDim2.fromOffset(PORTRAIT_RADIUS * 2 * unit, PORTRAIT_RADIUS * 2 * unit),
		ZIndex = 2,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	portrait.Parent = frame

	-- Aro de vida pegado al borde del retrato.
	local ring, segments = newRing((PORTRAIT_RADIUS + 14) * unit, 5)
	ring.Position = portrait.Position
	ring.Parent = frame

	local healthText = Kit.label({
		Name = "Health",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.96),
		Size = UDim2.fromScale(0.8, 0.2),
		TextScaled = true,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})
	healthText.Parent = portrait

	-- Barras de necesidades sobre la piedra.
	local fills: { [string]: Frame } = {}
	local percents: { [string]: TextLabel } = {}
	for index, id in NEED_ORDER do
		local row = BAR_ROWS[index]
		local fill = make("Frame", {
			Name = "Fill",
			BackgroundColor3 = Theme.Needs[id],
			BackgroundTransparency = 0.05,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, {
			Kit.corner(3),
			make("UIGradient", {
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 165)),
				Rotation = 90,
			}),
		})
		local track = make("Frame", {
			Name = id,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
		}, { fill })
		place(track, BAR_X0, row[1], BAR_X1, row[2])
		track.Parent = frame

		-- Nombre al inicio y porcentaje al final, encima del relleno.
		-- (Los huecos de icono quedan vacíos hasta tener los iconos de Max.)
		local function barText(name: string, alignment: Enum.TextXAlignment): TextLabel
			local text = Kit.label({
				Name = name,
				Size = UDim2.fromScale(1, 1),
				TextScaled = true,
				TextStrokeTransparency = 0,
				TextXAlignment = alignment,
				ZIndex = 3,
			})
			make("UIPadding", {
				PaddingBottom = UDim.new(0.18, 0),
				PaddingLeft = UDim.new(0.025, 0),
				PaddingRight = UDim.new(0.025, 0),
				PaddingTop = UDim.new(0.18, 0),
			}).Parent = text
			text.Parent = track
			return text
		end
		barText("Name", Enum.TextXAlignment.Left).Text = Strings.Get(NEED_NAMES[id])
		percents[id] = barText("Percent", Enum.TextXAlignment.Right)
		fills[id] = fill
	end

	local function field(name: string, rect: { number }, color: Color3): TextLabel
		local text = Kit.label({
			Name = name,
			TextColor3 = color,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		})
		place(text, rect[1] + 30, rect[2] + 70, rect[3] - 30, rect[4] - 70)
		text.Parent = frame
		return text
	end
	local ageLabel = field("Age", AGE_FIELD, Theme.Text)
	local cacaoLabel = field("Cacao", CACAO_FIELD, Theme.Gold)

	-- El rol va encima del panel, separado del marco y centrado sobre las
	-- barras, con letra histórica (pedido de Max).
	local roleLabel = Kit.label({
		Name = "Role",
		AnchorPoint = Vector2.new(0.5, 1),
		FontFace = Theme.FontTitle,
		Position = UDim2.fromScale((BAR_X0 + BAR_X1) / 2 / IMAGE_W, -0.02),
		Size = UDim2.fromScale(0.6, 0.13),
		TextScaled = true,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	})
	roleLabel.Parent = frame

	local collapse = make("TextButton", {
		Name = "Collapse",
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 5,
	})
	place(collapse, COLLAPSE_BUTTON[1], COLLAPSE_BUTTON[2], COLLAPSE_BUTTON[3], COLLAPSE_BUTTON[4])
	collapse.Parent = frame

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		Portrait = portrait,
		HasCacao = true,
		CollapseButton = collapse,
		SetHealth = function(health: number, max: number)
			local fraction = math.clamp(health / max, 0, 1)
			local lit = math.ceil(fraction * RING_SEGMENTS - 0.01)
			local color = if fraction <= 0.25 then Theme.Bad else Theme.Health
			for index, segment in segments do
				segment.Visible = index <= lit
				segment.BackgroundColor3 = color
			end
			healthText.Text = tostring(math.ceil(health))
		end,
		SetNeed = function(id: string, value: number, max: number, low: boolean)
			local fill = fills[id]
			if fill then
				local size = UDim2.fromScale(math.clamp(value / max, 0, 1), 1)
				TweenService:Create(fill, FILL_TWEEN, { Size = size }):Play()
				fill.BackgroundColor3 = if low then Theme.Bad else Theme.Needs[id]
				percents[id].Text = Strings.Get("HUD_PERCENT", { value = math.floor(math.clamp(value / max, 0, 1) * 100 + 0.5) })
			end
		end,
		SetRole = function(roleName: string, age: number, color: Color3)
			roleLabel.Text = roleName
			roleLabel.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
			ageLabel.Text = Strings.Get("HUD_AGE", { age = age })
		end,
		SetCacao = function(text: string)
			cacaoLabel.Text = text
		end,
	}
end

-------------------------------------------------------------- dibujado

local SMALL_NEEDS = { "Hunger", "Thirst", "Cleanliness", "Wisdom" }

local function newDrawnPanel(): PlayerPanel
	local portrait = make("ImageLabel", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.TurquoiseDark,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 1, -10),
		ZIndex = 4,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local medallion = make("Frame", {
		Name = "Portrait",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Position = UDim2.new(0, -8, 0.5, 0),
		Size = UDim2.fromOffset(104, 104),
		ZIndex = 3,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = Theme.StoneEdge, Thickness = 2.5 }),
		make("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 130, 70)),
			Rotation = 90,
		}),
		portrait,
	} :: { any })

	local healthBar = Kit.bar(Theme.Health, 14)
	healthBar.Track.Position = UDim2.fromOffset(106, 14)
	healthBar.Track.Size = UDim2.new(1, -122, 0, 24)

	local energyBar = Kit.bar(Theme.Needs.Energy, 13)
	energyBar.Track.Position = UDim2.fromOffset(106, 43)
	energyBar.Track.Size = UDim2.new(1, -150, 0, 20)

	local roleDot = make("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.TextDim,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 108, 0, 78),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 2,
	}, { Kit.corner(5), make("UIStroke", { Color = Theme.StoneEdge, Thickness = 1 }) })
	local roleLabel = Kit.label({
		Name = "Role",
		Position = UDim2.fromOffset(124, 68),
		Size = UDim2.new(1, -140, 0, 20),
		TextScaled = true,
		ZIndex = 2,
	})
	make("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 9 }).Parent = roleLabel

	local needsRow = make("Frame", {
		Name = "Needs",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(106, 94),
		Size = UDim2.new(1, -122, 0, 22),
		ZIndex = 2,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local bars: { [string]: Kit.Bar } = { Energy = energyBar }
	for index, id in SMALL_NEEDS do
		local bar = Kit.bar(Theme.Needs[id], 10)
		bar.Track.AnchorPoint = Vector2.new(0, 0.5)
		bar.Track.Position = UDim2.new(0, 22, 0.5, 0)
		bar.Track.Size = UDim2.new(1, -22, 0, 9)
		local needIcon = icon(NEED_ICONS[id], 16)
		needIcon.Size = UDim2.new(0, 20, 1, 0)
		make("Frame", {
			Name = id,
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Size = UDim2.new(0, 40, 1, 0),
			ZIndex = 2,
		}, { needIcon, bar.Track } :: { any }).Parent = needsRow
		bars[id] = bar
	end

	local greca = Kit.greca(9)
	greca.AnchorPoint = Vector2.new(0.5, 0.5)
	greca.Position = UDim2.new(0.5, 44, 0, 0)

	local base = Vector2.new(372, 126)
	local scale = make("UIScale", {})
	local frame = Kit.panel({ Name = "Player", Size = UDim2.fromOffset(base.X, base.Y) })
	for _, child in { scale, medallion, healthBar.Track, energyBar.Track, roleDot, roleLabel, needsRow, greca } :: { any } do
		child.Parent = frame
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		Portrait = portrait,
		HasCacao = false,
		CollapseButton = nil,
		SetHealth = function(health: number, max: number)
			Kit.setFill(healthBar, health / max)
			healthBar.Fill.BackgroundColor3 = if health / max <= 0.25 then Theme.Bad else Theme.Health
			healthBar.Text.Text = Strings.Get("HUD_HEALTH", { health = math.ceil(health), max = math.ceil(max) })
		end,
		SetNeed = function(id: string, value: number, max: number, low: boolean)
			local bar = bars[id]
			if not bar then
				return
			end
			Kit.setFill(bar, value / max)
			bar.Fill.BackgroundColor3 = if low then Theme.Bad else Theme.Needs[id]
			if id == "Energy" then
				bar.Text.Text = Strings.Get("HUD_ENERGY", { value = math.floor(value / max * 100 + 0.5) })
			end
		end,
		SetRole = function(roleName: string, age: number, color: Color3)
			roleLabel.Text = Strings.Get("HUD_ROLE_AGE", { role = roleName, age = age })
			roleDot.BackgroundColor3 = color
		end,
		SetCacao = function(_text: string) end,
	}
end

local PlayerPanel = {}

function PlayerPanel.new(): PlayerPanel
	if Assets.PlayerPanel ~= "" then
		return newImagePanel()
	end
	return newDrawnPanel()
end

return PlayerPanel
