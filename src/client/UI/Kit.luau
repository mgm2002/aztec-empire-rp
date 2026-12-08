--!strict
-- Piezas con las que se arman todas las interfaces: panel de piedra con
-- orilla dorada y esquinas turquesa, tira de grecas, barras y textos.
-- Todo se dibuja con marcos de Roblox, sin imágenes subidas.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Kit = {}

local BAR_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function Kit.make(className: string, props: { [string]: any }, children: { any }?): any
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

local make = Kit.make

function Kit.corner(radius: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.label(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = Theme.Font,
		TextColor3 = Theme.Text,
		TextSize = 16,
		TextStrokeColor3 = Theme.StoneEdge,
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for name, value in props do
		base[name] = value
	end
	return make("TextLabel", base)
end

-- Esquina del marco: bloque dorado con una piedra turquesa al centro.
local function gem(ax: number, ay: number): Frame
	return make("Frame", {
		Name = "Gem",
		AnchorPoint = Vector2.new(ax, ay),
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Position = UDim2.new(ax, if ax == 0 then -4 else 4, ay, if ay == 0 then -4 else 4),
		Size = UDim2.fromOffset(13, 13),
		ZIndex = 3,
	}, {
		Kit.corner(3),
		make("UIStroke", { Color = Theme.StoneEdge, Thickness = 1.5 }),
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Turquoise,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(5, 5),
			ZIndex = 4,
		}, { Kit.corner(1) }),
	})
end

-- Panel de piedra oscura con doble orilla (contorno y línea dorada) y
-- las cuatro esquinas adornadas. Lo que se le ponga dentro va con ZIndex 2+.
function Kit.panel(props: { [string]: any }): Frame
	local panel = make("Frame", {
		BackgroundColor3 = Theme.Stone,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
	}, {
		Kit.corner(8),
		make("UIStroke", { Color = Theme.StoneEdge, Thickness = 2.5 }),
		make("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)),
			Rotation = 90,
		}),
		make("Frame", {
			Name = "GoldLine",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 1, -8),
		}, {
			Kit.corner(5),
			make("UIStroke", { Color = Theme.Gold, Thickness = 1.5 }),
		}),
		gem(0, 0),
		gem(1, 0),
		gem(0, 1),
		gem(1, 1),
	} :: { any })
	for name, value in props do
		(panel :: any)[name] = value
	end
	return panel
end

-- Tira de grecas: bloques turquesa con un punto dorado, sobre fondo de piedra.
function Kit.greca(count: number): Frame
	local unit, gap = 16, 3
	local strip = make("Frame", {
		Name = "Greca",
		BackgroundColor3 = Theme.Stone,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(count * (unit + gap) + gap + 6, 13),
		ZIndex = 3,
	}, {
		Kit.corner(4),
		make("UIStroke", { Color = Theme.StoneEdge, Thickness = 1.5 }),
		make("UIPadding", { PaddingLeft = UDim.new(0, gap + 3) }),
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, gap),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	for index = 1, count do
		make("Frame", {
			BackgroundColor3 = if index % 2 == 1 then Theme.Turquoise else Theme.TurquoiseDark,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(unit, 7),
			ZIndex = 4,
		}, {
			Kit.corner(2),
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Theme.Gold,
				BorderSizePixel = 0,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(4, 3),
				ZIndex = 5,
			}),
		}).Parent = strip
	end
	return strip
end

export type Bar = { Track: Frame, Fill: Frame, Text: TextLabel }

-- Barra con marco dorado, relleno con brillo y texto encima.
function Kit.bar(color: Color3, textSize: number): Bar
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 165)),
			Rotation = 90,
		}),
		make("Frame", { -- brillo en la punta
			Name = "Tip",
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 3, 1, 0),
			ZIndex = 3,
		}),
	})
	local text = Kit.label({
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextSize = textSize,
		TextStrokeTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})
	local track = make("Frame", {
		Name = "Bar",
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", { Color = Theme.GoldDark, Thickness = 1.5 }),
		fill,
		text,
	} :: { any })
	return { Track = track, Fill = fill, Text = text }
end

function Kit.setFill(bar: Bar, fraction: number)
	local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	TweenService:Create(bar.Fill, BAR_TWEEN, { Size = size }):Play()
end

return Kit
