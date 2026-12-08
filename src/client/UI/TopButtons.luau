--!strict
-- Fila de botones arriba de la tabla de jugadores (pedido de Max):
-- Favorito, Ayuda, Ajustes, Mapa y Reportar (problema), cada uno con su nombre debajo.

local Kit = require(script.Parent.Kit)
local IconButton = require(script.Parent.IconButton)

local make = Kit.make

-- Orden: Mapa, Favorito, Reportar, Ayuda y Ajustes al final.
local ORDER = { "Map", "Favorite", "Report", "Help", "Settings" }
local CELL = IconButton.CELL
local PAD = 6

export type TopButtons = {
	Frame: Frame,
	Scale: UIScale,
	BaseSize: Vector2,
	OnButton: (callback: (id: string) -> ()) -> (),
}

local TopButtons = {}

function TopButtons.new(): TopButtons
	local width = #ORDER * CELL + (#ORDER - 1) * PAD
	local height = CELL + IconButton.LABEL
	local scale = make("UIScale", {})
	local frame = make("Frame", {
		Name = "TopButtons",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, height),
	}, {
		scale,
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, PAD),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	} :: { any })

	local callbacks: { (string) -> () } = {}
	for index, id in ORDER do
		local holder, button = IconButton.new(IconButton.INFO[id], CELL, index)
		button.Activated:Connect(function()
			for _, callback in callbacks do
				callback(id)
			end
		end)
		holder.Parent = frame
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = Vector2.new(width, height),
		OnButton = function(callback)
			table.insert(callbacks, callback)
		end,
	}
end

return TopButtons
