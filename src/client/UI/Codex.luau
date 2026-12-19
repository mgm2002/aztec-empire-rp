--!strict
-- Estilo de códice del juego (papel amate, tinta negra, rojo sello, ocre y
-- turquesa): el del menú de casas (Max eligió la maqueta "A: códice de amate"
-- el 13-dic) y el que pidió para el menú de Gobierno el 14-dic ("que se apegue
-- más al branding"). Lo comparten las ventanas Gobierno y Leyes: marco de
-- piedra con plumas, hoja de amate, título con greca roja y botones de tinta.
-- El menú de casas, el mapa y la elección de personaje tienen su propia copia
-- de estos colores; el HUD sigue con la piedra de Theme.

local Assets = require(script.Parent.Assets)
local BaseTheme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local Device = require(script.Parent.Device)

local make = Kit.make

local Theme = table.clone(BaseTheme)
Theme.Text = Color3.fromRGB(28, 20, 14) -- tinta
Theme.TextDim = Color3.fromRGB(96, 64, 38) -- tinta café
Theme.Gold = Color3.fromRGB(28, 20, 14) -- contornos de tinta
Theme.GoldDark = Color3.fromRGB(196, 140, 44) -- ocre
Theme.Track = Color3.fromRGB(228, 208, 168) -- papel claro (tarjetas y botones apagados)
Theme.Turquoise = Color3.fromRGB(56, 150, 140)
Theme.TurquoiseDark = Color3.fromRGB(36, 120, 112)
Theme.Good = Color3.fromRGB(30, 118, 104)
Theme.Bad = Color3.fromRGB(158, 46, 32)
Theme.StoneEdge = Color3.fromRGB(28, 20, 14)
Theme.Font = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local Codex = {}

Codex.Theme = Theme
Codex.INK = Theme.Text
Codex.CREAM = Color3.fromRGB(246, 234, 206)
Codex.SEAL_RED = Color3.fromRGB(158, 46, 32)
Codex.SHEET_COLOR = Color3.fromRGB(238, 226, 198) -- papel amate claro
Codex.PAPER_DARK = Color3.fromRGB(200, 180, 140) -- botón apagado sobre una tarjeta de papel
Codex.SHEET = 24 -- orilla de la hoja de amate dentro del marco de piedra
Codex.HEADER = 66 -- título + greca + línea; lo demás empieza abajo

local function has(id: string?): boolean
	return id ~= nil and id ~= ""
end

-- Texto en tinta, sin contorno y con la letra del códice.
function Codex.label(props: { [string]: any }): TextLabel
	if props.TextStrokeTransparency == nil then
		props.TextStrokeTransparency = 1
	end
	if props.FontFace == nil then
		props.FontFace = Theme.Font
	end
	if props.TextColor3 == nil then
		props.TextColor3 = Codex.INK
	end
	return Kit.label(props)
end

-- Tinta clara sobre sellos oscuros (rojo, turquesa) y tinta negra sobre los claros.
function Codex.inkOn(fill: Color3): Color3
	local light = 0.299 * fill.R + 0.587 * fill.G + 0.114 * fill.B
	return if light < 0.5 then Codex.CREAM else Codex.INK
end

-- Botón de tinta: relleno de color, texto claro u oscuro según el relleno y
-- contorno negro. Quien lo usa le pone Position y Parent.
function Codex.button(text: string, fill: Color3, size: UDim2, onClick: () -> ()): TextButton
	local hit = make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = fill,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Size = size,
		Text = text,
		TextColor3 = Codex.inkOn(fill),
		TextSize = 14,
		TextWrapped = true,
		ZIndex = 3,
	}, {
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 2 }),
	})
	hit.Activated:Connect(onClick)
	return hit
end

-- Ventana de piedra con plumas (Kit.stoneFrame) y encima la hoja de amate
-- clara con fibras apenas visibles. Devuelve a cuántos píxeles de la orilla debe
-- empezar el contenido.
function Codex.window(panel: Frame): number
	local inset = Kit.stoneFrame(panel)
	local hasStone = has(Assets.Window)
	local sheet = if hasStone then Codex.SHEET else 0
	make("ImageLabel", {
		Name = "Hoja",
		BackgroundColor3 = Codex.SHEET_COLOR,
		BorderSizePixel = 0,
		Image = if has(Assets.Amate) then Assets.Amate else "",
		ImageTransparency = 0.78,
		Position = UDim2.fromOffset(sheet, sheet),
		ScaleType = Enum.ScaleType.Tile,
		Size = UDim2.new(1, -sheet * 2, 1, -sheet * 2),
		TileSize = UDim2.fromOffset(512, 512),
		ZIndex = 1,
		Parent = panel,
	}, {
		make("UIStroke", { Color = Codex.INK, Thickness = 2 }),
	})
	return inset
end

-- Título en letra de códice, botón X de sello rojo, greca roja y línea de
-- tinta. Devuelve la franja del título (para usarla de asa al arrastrar).
function Codex.header(panel: Frame, inset: number, titleText: string, onClose: () -> ()): Frame
	local handle = make("Frame", {
		Name = "Titulo",
		Active = true, -- que el clic no pase al mundo
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(inset, inset - 6),
		Size = UDim2.new(1, -inset * 2, 0, Codex.HEADER),
		ZIndex = 2,
	})
	handle.Parent = panel
	Codex.label({
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(inset + 2, inset - 4),
		Size = UDim2.new(1, -(inset * 2 + 48), 0, 40),
		Text = titleText,
		TextSize = 34,
		ZIndex = 3,
		Parent = panel,
	})
	local closeButton = make("TextButton", {
		Name = "Cerrar",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Codex.SEAL_RED,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(1, -inset, 0, inset - 1),
		Size = UDim2.fromOffset(34, 34),
		Text = "X", -- las fuentes de Roblox no traen "✕"
		TextColor3 = Codex.CREAM,
		TextSize = 17,
		ZIndex = 4,
	}, {
		Kit.corner(17),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 2 }),
	})
	closeButton.Activated:Connect(onClose)
	closeButton.Parent = panel
	-- Zona de toque invisible, más grande que la X: con el dedo no se atina a
	-- 34 px en un celular. Device.sizeCloseHit la agranda según la escala.
	local closeHit = make("TextButton", {
		Name = "CerrarToque",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Device.CLOSE_SIZE, Device.CLOSE_SIZE),
		Text = "",
		ZIndex = 5,
		Parent = closeButton,
	})
	closeHit.Activated:Connect(onClose)

	-- Greca escalonada roja (assets/casas/Greca.png, se repite); sin imagen, franja roja.
	local hasGreca = has(Assets.Greca)
	make("ImageLabel", {
		Name = "Greca",
		BackgroundColor3 = Codex.SEAL_RED,
		BackgroundTransparency = if hasGreca then 1 else 0,
		BorderSizePixel = 0,
		Image = if hasGreca then Assets.Greca else "",
		Position = UDim2.fromOffset(inset, inset + 40 + (if hasGreca then 0 else 7)),
		ScaleType = Enum.ScaleType.Tile,
		Size = UDim2.new(1, -inset * 2, 0, if hasGreca then 18 else 4),
		TileSize = UDim2.fromOffset(24, 18),
		ZIndex = 3,
		Parent = panel,
	})
	make("Frame", {
		Name = "Linea",
		BackgroundColor3 = Codex.INK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(inset, inset + 60),
		Size = UDim2.new(1, -inset * 2, 0, 2),
		ZIndex = 3,
		Parent = panel,
	})
	return handle
end

return Codex
