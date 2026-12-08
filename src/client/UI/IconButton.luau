--!strict
-- Botón con el icono de Max (Assets.Icons[Id]) y su nombre en texto debajo
-- (pedido de Max). Sin icono subido usa un emoji provisional.
--
-- Mide CELL de ancho y CELL + LABEL de alto (sin escalar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type Info = { Id: string, Emoji: string, Key: string }

local IconButton = {}

IconButton.LABEL = 15 -- alto del texto debajo del icono
-- Mismo tamaño para todos los iconos del HUD (Max: +10%, antes 44).
IconButton.CELL = 48

-- Todos los botones de iconos del HUD.
IconButton.INFO = {
	House = { Id = "House", Emoji = "🏠", Key = "DOCK_HOUSE" },
	Shop = { Id = "Shop", Emoji = "🛒", Key = "DOCK_SHOP" },
	Laws = { Id = "Laws", Emoji = "📜", Key = "DOCK_LAWS" },
	Map = { Id = "Map", Emoji = "🗺️", Key = "DOCK_MAP" },
	Role = { Id = "Role", Emoji = "🎭", Key = "DOCK_ROLE" },
	Avatar = { Id = "Avatar", Emoji = "🧑", Key = "DOCK_AVATAR" },
	Rewards = { Id = "Rewards", Emoji = "🏅", Key = "DOCK_REWARDS" },
	Favorite = { Id = "Favorite", Emoji = "⭐", Key = "DOCK_FAVORITE" },
	Settings = { Id = "Settings", Emoji = "⚙️", Key = "DOCK_SETTINGS" },
	Help = { Id = "Help", Emoji = "❓", Key = "DOCK_HELP" },
	Inventory = { Id = "Inventory", Emoji = "🧺", Key = "DOCK_INVENTORY" },
	Report = { Id = "Report", Emoji = "⚠️", Key = "DOCK_REPORT" },
} :: { [string]: Info }

-- Devuelve el contenedor (Frame) y el botón que recibe los clics.
function IconButton.new(info: Info, cell: number, order: number): (Frame, GuiButton)
	local holder = make("Frame", {
		Name = info.Id,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.fromOffset(cell, cell + IconButton.LABEL),
	})

	local image = (Assets.Icons :: { [string]: string })[info.Id] or ""
	local button: GuiButton
	if image ~= "" then
		button = make("ImageButton", {
			Name = "Button",
			BackgroundTransparency = 1,
			Image = image,
			Size = UDim2.fromOffset(cell, cell),
		})
	else
		button = make("TextButton", {
			Name = "Button",
			BackgroundColor3 = Theme.Stone,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(cell, cell),
			Text = "",
		}, {
			Kit.corner(8),
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1.5 }),
			Kit.label({
				Name = "Icon",
				Size = UDim2.fromScale(1, 1),
				Text = info.Emoji,
				TextSize = math.floor(cell * 0.5),
				TextStrokeTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
		} :: { any })
	end
	button.Parent = holder

	local label = Kit.label({
		Name = "Label",
		Position = UDim2.fromOffset(-3, cell),
		Size = UDim2.new(1, 6, 0, IconButton.LABEL),
		Text = Strings.Get(info.Key),
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.None
	label.Parent = holder

	return holder, button
end

return IconButton
