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
	local textLeft = 0
	if has(Assets.Cacao) then
		make("ImageLabel", {
			Name = "Cacao",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Image = Assets.Cacao,
			Position = UDim2.fromScale(0, 0.5),
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 3,
			Parent = footer,
		})
		textLeft = 32
	end
	local player = Players.LocalPlayer
	local cacao = Codex.label({
		Name = "TuCacao",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, textLeft, 0.5, 0),
		Size = UDim2.new(0.5, -textLeft, 1, 0),
		TextSize = 16,
		ZIndex = 3,
		Parent = footer,
	})
	local function update()
		cacao.Text = Strings.Get("GOV_CACAO", { amount = PlayerState.Get(player, "Cacao") })
	end
	update()
	PlayerState.Changed(player, "Cacao"):Connect(update)
	return footer
end

-- Espacio que deja el pie abajo (pie + línea + aire).
function CodexMenu.footerSpace(win: Window): number
	return win.Inset + CodexMenu.FOOTER + 12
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

-- Título de sección en rojo con la letra de los títulos.
function CodexMenu.section(parent: Instance, order: number, text: string): TextLabel
	local title = Codex.label({
		FontFace = Theme.FontTitle,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 28),
		Text = text,
		TextColor3 = Codex.SEAL_RED,
		TextSize = 20,
		ZIndex = 3,
	})
	title.Parent = parent
	return title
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
	local hit = Codex.button(text, fill or CodexMenu.ON, UDim2.new(width, -4, 0, height), onClick)
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(x, 0, 0.5, 0)
	hit.TextSize = 13
	hit.Parent = parent
	return hit
end

-- Prende o apaga el aspecto de un botón (el servidor revisa de todos modos).
function CodexMenu.setOn(hit: TextButton, on: boolean, fill: Color3?)
	local color = if on then fill or CodexMenu.ON else CodexMenu.OFF
	hit.AutoButtonColor = on
	hit.BackgroundColor3 = color
	hit.TextColor3 = if on then Codex.inkOn(color) else Theme.TextDim
end

return CodexMenu
