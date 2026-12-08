--!strict
-- Columna del lado derecho (pedido de Max), de arriba hacia abajo:
--
--   * Imperio: Tributo, Salario e Inflación (lee GameState).
--   * Aprobación del Emperador: barra con el promedio y botones - y +.
--   * Botones (iconos PROVISIONALES con emoji, hasta tener los de Max):
--     Casa, Tienda, Leyes, Mapa, Rol, Favorito, Ajustes y Ayuda.
--
-- Todo dibujado con UI/Kit. Los botones solo avisan: cada ventana se
-- programará en su pieza (casas, tienda, gobierno, etc.).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type ButtonId = "House" | "Shop" | "Laws" | "Map" | "Role" | "Favorite" | "Settings" | "Help"

export type RightDock = {
	Frame: Frame,
	Scale: UIScale,
	BaseSize: Vector2,
	SetEconomy: (tax: number, wage: number, priceIndex: number) -> (),
	-- average 0-100, myVote 0-100 (nil = no puede votar: es el Emperador)
	SetApproval: (average: number, voters: number, myVote: number?) -> (),
	OnVote: (callback: (direction: number) -> ()) -> (),
	OnButton: (callback: (id: ButtonId) -> ()) -> (),
}

local WIDTH = 236

-- Iconos provisionales: emoji + texto debajo.
local BUTTONS: { { Id: ButtonId, Icon: string, Key: string } } = {
	{ Id = "House", Icon = "🏠", Key = "DOCK_HOUSE" },
	{ Id = "Shop", Icon = "🛒", Key = "DOCK_SHOP" },
	{ Id = "Laws", Icon = "📜", Key = "DOCK_LAWS" },
	{ Id = "Map", Icon = "🗺️", Key = "DOCK_MAP" },
	{ Id = "Role", Icon = "🎭", Key = "DOCK_ROLE" },
	{ Id = "Favorite", Icon = "⭐", Key = "DOCK_FAVORITE" },
	{ Id = "Settings", Icon = "⚙️", Key = "DOCK_SETTINGS" },
	{ Id = "Help", Icon = "❓", Key = "DOCK_HELP" },
}

local function title(text: string, order: number): TextLabel
	return Kit.label({
		Name = "Title",
		FontFace = Theme.FontTitle,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 20),
		Text = text,
		TextColor3 = Theme.Gold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
end

local function card(name: string, height: number, order: number): Frame
	local panel = Kit.panel({
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(WIDTH, height),
	})
	make("UIPadding", {
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 7),
	}).Parent = panel
	return panel
end

-- Fila "Nombre ........ valor"
local function row(parent: Instance, order: number, nameKey: string): TextLabel
	local line = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 20),
		ZIndex = 3,
	})
	Kit.label({
		Size = UDim2.fromScale(0.6, 1),
		Text = Strings.Get(nameKey),
		TextColor3 = Theme.TextDim,
		TextSize = 15,
		ZIndex = 3,
	}).Parent = line
	local value = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.4, 1),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	value.Parent = line
	line.Parent = parent
	return value
end

local function voteButton(text: string, x: number): TextButton
	return make("TextButton", {
		AnchorPoint = Vector2.new(x, 0.5),
		AutoButtonColor = true,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.fromScale(x, 0.5),
		Size = UDim2.fromOffset(30, 26),
		Text = text,
		TextColor3 = Theme.Gold,
		TextSize = 22,
		ZIndex = 3,
	}, {
		Kit.corner(5),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.GoldDark, Thickness = 1.5 }),
	} :: { any })
end

local RightDock = {}

function RightDock.new(): RightDock
	local scale = make("UIScale", {})
	local frame = make("Frame", {
		Name = "RightDock",
		AnchorPoint = Vector2.new(1, 1),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, 0),
	}, {
		scale,
		make("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	} :: { any })

	-------------------------------------------------------------- imperio

	local economy = card("Economy", 98, 1)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }).Parent = economy
	title(Strings.Get("DOCK_EMPIRE"), 0).Parent = economy
	local taxValue = row(economy, 1, "DOCK_TAX")
	local wageValue = row(economy, 2, "DOCK_WAGE")
	local inflationValue = row(economy, 3, "DOCK_INFLATION")
	economy.Parent = frame

	----------------------------------------------------------- aprobación

	local approval = card("Approval", 92, 2)
	title(Strings.Get("DOCK_APPROVAL"), 0).Parent = approval
	local barRow = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 28),
		ZIndex = 3,
	})
	local minus = voteButton("−", 0)
	local plus = voteButton("+", 1)
	minus.Parent = barRow
	plus.Parent = barRow
	local bar = Kit.bar(Theme.Gold, 14)
	bar.Track.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Track.Position = UDim2.fromScale(0.5, 0.5)
	bar.Track.Size = UDim2.new(1, -76, 0, 20)
	bar.Track.Parent = barRow
	barRow.Parent = approval
	local approvalNote = Kit.label({
		Name = "Note",
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 0, 16),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	approvalNote.Parent = approval
	approval.Parent = frame

	-------------------------------------------------------------- botones

	local grid = make("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Size = UDim2.fromOffset(WIDTH, 2 * 60 + 6),
	}, {
		make("UIGridLayout", {
			CellPadding = UDim2.fromOffset(4, 6),
			CellSize = UDim2.fromOffset(56, 60),
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local buttonCallbacks: { (ButtonId) -> () } = {}
	for index, info in BUTTONS do
		local button = make("TextButton", {
			Name = info.Id,
			AutoButtonColor = true,
			BackgroundColor3 = Theme.Stone,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Text = "",
		}, {
			Kit.corner(8),
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1.5 }),
			Kit.label({
				Name = "Icon",
				Position = UDim2.fromOffset(0, 4),
				Size = UDim2.new(1, 0, 0, 32),
				Text = info.Icon,
				TextSize = 26,
				TextStrokeTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			Kit.label({
				Name = "Label",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 2, 1, -3),
				Size = UDim2.new(1, -4, 0, 14),
				Text = Strings.Get(info.Key),
				TextColor3 = Theme.Gold,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
		} :: { any })
		button.Activated:Connect(function()
			for _, callback in buttonCallbacks do
				callback(info.Id)
			end
		end)
		button.Parent = grid
	end
	grid.Parent = frame

	local voteCallbacks: { (number) -> () } = {}
	minus.Activated:Connect(function()
		for _, callback in voteCallbacks do
			callback(-1)
		end
	end)
	plus.Activated:Connect(function()
		for _, callback in voteCallbacks do
			callback(1)
		end
	end)

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = Vector2.new(WIDTH, 98 + 92 + 126 + 16),
		SetEconomy = function(tax: number, wage: number, priceIndex: number)
			taxValue.Text = Strings.Get("HUD_PERCENT", { value = math.floor(tax * 100 + 0.5) })
			wageValue.Text = Strings.Get("DOCK_WAGE_VALUE", { amount = wage })
			local inflation = math.floor((priceIndex - 1) * 100 + 0.5)
			inflationValue.Text = Strings.Get("DOCK_INFLATION_VALUE", { value = inflation })
			inflationValue.TextColor3 = if inflation > 20 then Theme.Bad else Theme.Text
		end,
		SetApproval = function(average: number, voters: number, myVote: number?)
			Kit.setFill(bar, average / 100)
			bar.Text.Text = Strings.Get("HUD_PERCENT", { value = math.floor(average + 0.5) })
			bar.Fill.BackgroundColor3 = if average < 30 then Theme.Bad elseif average < 60 then Theme.Gold else Theme.Good
			minus.Visible = myVote ~= nil
			plus.Visible = myVote ~= nil
			if myVote then
				approvalNote.Text = Strings.Get("DOCK_APPROVAL_NOTE", { vote = math.floor(myVote), voters = voters })
			else
				approvalNote.Text = Strings.Get("DOCK_APPROVAL_EMPEROR", { voters = voters })
			end
		end,
		OnVote = function(callback: (number) -> ())
			table.insert(voteCallbacks, callback)
		end,
		OnButton = function(callback: (ButtonId) -> ())
			table.insert(buttonCallbacks, callback)
		end,
	}
end

return RightDock
