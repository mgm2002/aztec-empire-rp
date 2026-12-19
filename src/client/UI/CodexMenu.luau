--!strict
-- CodexMenu: ventana de códice lista para usar en los menús del mercado
-- (Granero, puestos de comida y fogón). Max, 15-dic: "todos los menús del
-- mercado tienen que tener el GUI del branding, con fondo de papel amate".
--
-- Arma lo mismo que la ventana Gobierno (UI/Codex): marco de piedra con
-- plumas, hoja de amate, título con greca roja y X de sello rojo; sale al
-- centro, se arrastra del título y se ajusta a la pantalla. Trae también las
-- piezas que repiten esos menús: tarjeta de papel, título de sección rojo,
-- separador de registro (doble línea con puntos rojos, como Casas), botón que
-- se apaga y pie con el grano de cacao y "Tu cacao".
--
-- Los menús nuevos de puestos (pesca, minería, talleres) pueden usar esto
-- para verse igual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Codex = require(script.Parent.Codex)
local Kit = require(script.Parent.Kit)
local Device = require(script.Parent.Device)

local make = Kit.make
local Theme = Codex.Theme

local CodexMenu = {}

CodexMenu.Theme = Theme
CodexMenu.FOOTER = 34 -- alto del pie (tu cacao)
CodexMenu.ON = Theme.TurquoiseDark -- botón que se puede usar
CodexMenu.OFF = Codex.PAPER_DARK -- botón apagado sobre papel
CodexMenu.EXTRA_H = 40 -- alto que la ventana suma al que se le pide

export type Window = {
	Screen: ScreenGui,
	Panel: Frame,
	Title: TextLabel,
	Inset: number, -- orilla del contenido
	Top: number, -- donde empieza el contenido, bajo el título y la greca
	Fit: () -> (),
	Recenter: () -> (),
}

local function has(id: string?): boolean
	return id ~= nil and id ~= ""
end

-- Ventana vacía de width x height (sin contar las plumas que sobresalen).
-- Queda en PlayerGui y apagada; quien la usa pone Enabled.
-- opts.Fixed = true para ventanas de juego con posiciones fijas (no se hacen
-- más bajas en pantallas chicas; las listas con scroll sí).
function CodexMenu.window(
	name: string,
	titleText: string,
	width: number,
	height: number,
	onClose: () -> (),
	opts: { Fixed: boolean? }?
): Window
	-- franjas de sección y greca del pie (18-dic) ocupan más: se le da ese aire
	height += CodexMenu.EXTRA_H
	local screen = make("ScreenGui", {
		Name = name,
		DisplayOrder = 20,
		Enabled = false,
		IgnoreGuiInset = false, -- debajo de la barra de Roblox: ahí arriba no llegan los clics
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local scale = make("UIScale", {})
	local panel = Kit.panel({
		Name = "Ventana",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
	})
	scale.Parent = panel
	local inset = Codex.window(panel)
	panel.Parent = screen

	-- Codex.header no devuelve el título; es el único TextLabel nuevo.
	local before: { [Instance]: boolean } = {}
	for _, child in panel:GetChildren() do
		before[child] = true
	end
	local handle = Codex.header(panel, inset, titleText, onClose)
	local title: TextLabel? = nil
	for _, child in panel:GetChildren() do
		if not before[child] and child:IsA("TextLabel") then
			title = child
		end
	end
	assert(title, "Codex.header no puso el título")
	title.Name = "Titulo"

	local recenter = Kit.draggable(panel, handle, screen)
	local function fit()
		-- Las plumas sobresalen STONE_OUT por cada lado: también deben caber.
		local out = if has(Assets.Window) then Kit.STONE_OUT else 0
		-- Los menús son listas con scroll: en pantallas bajas (celular) se hacen
		-- menos altos en vez de encogerse hasta no leerse (UI/Device).
		Device.fitWindow(screen, scale, width, height, out, not (opts and opts.Fixed), fit)
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return {
		Screen = screen,
		Panel = panel,
		Title = title,
		Inset = inset,
		Top = inset + Codex.HEADER + 4,
		Fit = fit,
		Recenter = recenter,
	}
end

-- Lista con scroll (barra roja) entre `top` y `bottom` píxeles de las orillas.
function CodexMenu.list(win: Window, top: number, bottom: number, padding: number?): ScrollingFrame
	local inset = win.Inset
	local body = make("ScrollingFrame", {
		Name = "Lista",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(inset, top),
		ScrollBarImageColor3 = Codex.SEAL_RED,
		ScrollBarThickness = 6,
		Size = UDim2.new(1, -inset * 2, 1, -(top + bottom)),
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, padding or 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = win.Panel
	return body
end

-- Pie fijo con el grano de cacao y "Tu cacao: N" (se actualiza solo), sobre
-- una línea de tinta. Devuelve el marco por si se le quiere poner algo a la
-- derecha. Lo que va arriba del pie debe dejar CodexMenu.footerSpace(win).
function CodexMenu.footer(win: Window): Frame
	local inset = win.Inset
	-- greca chica sobre la línea de tinta (Max, 18-dic: "más aztecas")
	if has(Assets.Greca) then
		make("ImageLabel", {
			Name = "GrecaPie",
			BackgroundTransparency = 1,
			Image = Assets.Greca,
			Position = UDim2.new(0, inset, 1, -(inset + CodexMenu.FOOTER + 20)),
			ScaleType = Enum.ScaleType.Tile,
			Size = UDim2.new(1, -inset * 2, 0, 12),
			TileSize = UDim2.fromOffset(16, 12),
			ZIndex = 3,
			Parent = win.Panel,
		})
	end
	make("Frame", {
		Name = "LineaPie",
		BackgroundColor3 = Codex.INK,
		BorderSizePixel = 0,
		Position = UDim2.new(0, inset, 1, -(inset + CodexMenu.FOOTER + 6)),
		Size = UDim2.new(1, -inset * 2, 0, 2),
		ZIndex = 3,
		Parent = win.Panel,
	})
	local footer = make("Frame", {
		Name = "Pie",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(0, inset, 1, -inset),
		Size = UDim2.new(1, -inset * 2, 0, CodexMenu.FOOTER),
		ZIndex = 2,
	})
	footer.Parent = win.Panel
	-- "Tu cacao" en un cartucho de papel con contorno de tinta
	local pill = make("Frame", {
		Name = "Cartucho",
		AnchorPoint = Vector2.new(0, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(0, 30),
		ZIndex = 3,
		Parent = footer,
	}, {
		Kit.corner(15),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 2 }),
		make("UIPadding", { PaddingLeft = UDim.new(0, if has(Assets.Cacao) then 4 else 14), PaddingRight = UDim.new(0, 14) }),
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	if has(Assets.Cacao) then
		make("ImageLabel", {
			Name = "Cacao",
			BackgroundTransparency = 1,
			Image = Assets.Cacao,
			LayoutOrder = 1,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(24, 24),
			ZIndex = 4,
			Parent = pill,
		})
	end
	local player = Players.LocalPlayer
	local cacao = Codex.label({
		Name = "TuCacao",
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		Size = UDim2.new(0, 0, 1, 0),
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 4,
		Parent = pill,
	})
	local function update()
		cacao.Text = Strings.Get("GOV_CACAO", { amount = PlayerState.Get(player, "Cacao") })
	end
	update()
	PlayerState.Changed(player, "Cacao"):Connect(update)
	return footer
end

-- Espacio que deja el pie abajo (pie + línea + greca + aire).
function CodexMenu.footerSpace(win: Window): number
	return win.Inset + CodexMenu.FOOTER + (if has(Assets.Greca) then 26 else 12)
end

-- Tarjeta de papel más oscuro con contorno de tinta (como las de Gobierno),
-- de alto fijo. Lo de adentro se acomoda a mano, con ZIndex 3+.
function CodexMenu.card(parent: Instance, order: number, height: number): Frame
	local frame = make("Frame", {
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
	} :: { any })
	frame.Parent = parent
	return frame
end

-- Renglón sin fondo, para acomodar celdas y botones.
function CodexMenu.row(parent: Instance, order: number, height: number): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height),
		ZIndex = 2,
	})
	frame.Parent = parent
	return frame
end

-- Separador de registro de códice (como en Casas): doble línea de tinta con
-- puntos rojos, pegado abajo del renglón.
function CodexMenu.separator(row: Frame)
	local dots = make("Frame", {
		Name = "Puntos",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, 0, 0, 4),
		ZIndex = 3,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 34),
		}),
	})
	for _ = 1, 26 do
		make("Frame", {
			BackgroundColor3 = Codex.SEAL_RED,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(4, 4),
			ZIndex = 3,
			Parent = dots,
		})
	end
	make("Frame", {
		Name = "Separador",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 6),
		ZIndex = 3,
		Parent = row,
	}, {
		make("Frame", { BackgroundColor3 = Codex.INK, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }),
		make("Frame", {
			BackgroundColor3 = Codex.INK,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 5),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 3,
		}),
		dots,
	})
end

-- Título de sección (Max, 18-dic: "más aztecas"): franja roja de sello con filos
-- ocre, texto crema con la letra de los títulos y un cartucho de greca a cada lado.
-- Devuelve el TextLabel del título (como antes), que va dentro de la franja.
CodexMenu.SECTION_H = 34
function CodexMenu.section(parent: Instance, order: number, text: string): TextLabel
	local holder = make("Frame", {
		Name = "Seccion",
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, CodexMenu.SECTION_H + 6),
		ZIndex = 2,
	})
	local band = make("Frame", {
		Name = "Franja",
		BackgroundColor3 = Codex.SEAL_RED,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, CodexMenu.SECTION_H - 4),
		ZIndex = 2,
		Parent = holder,
	}, {
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 2 }),
	})
	for _, y in { 2, -3 } do
		make("Frame", {
			Name = "Filo",
			BackgroundColor3 = Theme.GoldDark,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 2, if y > 0 then 0 else 1, y),
			Size = UDim2.new(1, -4, 0, 1),
			ZIndex = 3,
			Parent = band,
		})
	end
	if has(Assets.Greca) then
		for _, right in { false, true } do
			make("ImageLabel", {
				Name = "Cartucho",
				AnchorPoint = Vector2.new(if right then 1 else 0, 0.5),
				BackgroundColor3 = Codex.CREAM,
				BorderSizePixel = 0,
				Image = Assets.Greca,
				Position = UDim2.new(if right then 1 else 0, if right then -4 else 4, 0.5, 0),
				ScaleType = Enum.ScaleType.Tile,
				Size = UDim2.fromOffset(78, 20),
				TileSize = UDim2.fromOffset(21, 16),
				ZIndex = 4,
				Parent = band,
			}, {
				make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
			})
		end
	end
	local title = Codex.label({
		Name = "Titulo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		FontFace = Theme.FontTitle,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -180, 1, 0),
		Text = text,
		TextColor3 = Codex.CREAM,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})
	title.Parent = band
	-- quien esconde el título (Inventario) esconde toda la franja
	title:GetPropertyChangedSignal("Visible"):Connect(function()
		holder.Visible = title.Visible
	end)
	holder.Parent = parent
	return title
end

-- Renglón de encabezados de columna sobre franja ocre con línea de tinta abajo.
-- Las celdas que se le pongan encima van con ZIndex 3.
function CodexMenu.headings(parent: Instance, order: number, height: number?): Frame
	local row = make("Frame", {
		Name = "Encabezados",
		BackgroundColor3 = Theme.GoldDark,
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height or 22),
		ZIndex = 2,
	}, {
		make("Frame", {
			Name = "Linea",
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Codex.INK,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 3,
		}),
		make("UIPadding", { PaddingLeft = UDim.new(0, 4) }),
	})
	row.Parent = parent
	return row
end

-- Convierte una etiqueta de precio en "grano de cacao + número": le pone el
-- grano a la izquierda. Quien la usa le pone solo el número (CodexMenu.amount).
function CodexMenu.priceLabel(label: TextLabel): TextLabel
	if not has(Assets.Cacao) or label:FindFirstChild("Grano") then
		return label
	end
	make("ImageLabel", {
		Name = "Grano",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Image = Assets.Cacao,
		-- el UIPadding de abajo (20) también recorre a los hijos: sin el -20 el
		-- grano cae justo encima del número y lo tapa
		Position = UDim2.new(0, -20, 0.5, 0),
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(16, 16),
		ZIndex = label.ZIndex,
		Parent = label,
	})
	local pad = label:FindFirstChildOfClass("UIPadding") or make("UIPadding", { Parent = label })
	pad.PaddingLeft = UDim.new(0, 20)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.FontFace = Font.new(Theme.Font.Family, Enum.FontWeight.Bold)
	return label
end

-- Texto de un precio para CodexMenu.priceLabel: solo el número (sin el grano
-- subido, "N cacao" como antes).
function CodexMenu.amount(n: number): string
	return if has(Assets.Cacao) then tostring(n) else Strings.Get("GRANERO_CACAO", { amount = n })
end

-- Glifo de la tienda en medallón a la izquierda del título, y un subtítulo
-- corto debajo. glyph = clave de Assets.Glyphs (vacía = medallón sin dibujo).
function CodexMenu.glyph(win: Window, glyph: string?, subtitle: string?)
	local inset = win.Inset
	local SIZE = 46
	local image = if glyph then Assets.Glyphs[glyph] or "" else ""
	local medal = make("Frame", {
		Name = "Glifo",
		BackgroundColor3 = Codex.SEAL_RED,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(inset, inset - 6),
		Size = UDim2.fromOffset(SIZE, SIZE),
		ZIndex = 4,
		Parent = win.Panel,
	}, {
		Kit.corner(SIZE // 2),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 2 }),
	})
	if has(image) then
		-- la imagen ya trae su anillo rojo: tapa el medallón entero
		medal.BackgroundTransparency = 1
		for _, c in medal:GetChildren() do
			if c:IsA("UIStroke") then
				c:Destroy()
			end
		end
		make("ImageLabel", {
			BackgroundTransparency = 1,
			Image = image,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			Parent = medal,
		})
	else
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Codex.CREAM,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.78, 0.78),
			ZIndex = 5,
			Parent = medal,
		}, {
			Kit.corner(SIZE // 2),
			make("UIStroke", { Color = Codex.INK, Thickness = 1.5 }),
		})
	end
	local shift = SIZE + 8
	local title = win.Title
	title.Position = title.Position + UDim2.fromOffset(shift, 0)
	title.Size = title.Size - UDim2.fromOffset(shift, 0)
	if subtitle and subtitle ~= "" then
		title.Size = UDim2.new(title.Size.X.Scale, title.Size.X.Offset, 0, 30)
		title.TextSize = 30
		Codex.label({
			Name = "Subtitulo",
			Position = title.Position + UDim2.fromOffset(2, 30),
			Size = UDim2.new(title.Size.X.Scale, title.Size.X.Offset, 0, 14),
			Text = subtitle,
			TextColor3 = Theme.TextDim,
			TextSize = 12,
			ZIndex = 3,
			Parent = win.Panel,
		})
	end
end

-- Botón de tinta acomodado en un renglón: x y width en fracción del renglón,
-- centrado en vertical. fill = color del sello (por defecto turquesa).
function CodexMenu.button(
	parent: Instance,
	text: string,
	x: number,
	width: number,
	height: number,
	onClick: () -> (),
	fill: Color3?
): TextButton
	local color = fill or CodexMenu.ON
	local hit = Codex.button(text, color, UDim2.new(width, -4, 0, height), onClick)
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(x, 0, 0.5, 0)
	hit.TextSize = 13
	-- doble filo de sello: el contorno de tinta y un filo claro por dentro
	make("Frame", {
		Name = "Filo",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = hit.ZIndex,
		Parent = hit,
	}, {
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1 }),
	})
	CodexMenu.setOn(hit, true, color)
	hit.Parent = parent
	return hit
end

-- Prende o apaga el aspecto de un botón (el servidor revisa de todos modos).
function CodexMenu.setOn(hit: TextButton, on: boolean, fill: Color3?)
	local color = if on then fill or CodexMenu.ON else CodexMenu.OFF
	hit.AutoButtonColor = on
	hit.BackgroundColor3 = color
	hit.TextColor3 = if on then Codex.inkOn(color) else Theme.TextDim
	local edge = hit:FindFirstChild("Filo")
	local stroke = edge and edge:FindFirstChildOfClass("UIStroke")
	if stroke then
		local dark = Codex.inkOn(color) == Codex.CREAM
		stroke.Color = if on and dark then Codex.CREAM else Codex.INK
		stroke.Transparency = if not on then 0.75 elseif dark then 0.3 else 0.6
	end
end

return CodexMenu
