--!strict
-- Grupo de botones con icono y nombre debajo (UI/IconButton), alineados a la
-- derecha. Lo usa el HUD dos veces (pedido de Max):
--   * arriba de la tabla de jugadores: Mapa, Favorito, Reportar, Ayuda, Ajustes
--   * abajo a la derecha: Inventario, Casa, Tienda, Avatar, Rol, Leyes, Premios
-- Todos los iconos miden lo mismo (IconButton.CELL); el HUD les pone la
-- misma escala a los dos grupos.

local Kit = require(script.Parent.Kit)
local IconButton = require(script.Parent.IconButton)

local make = Kit.make

local CELL = IconButton.CELL
local PAD = 8

export type ButtonRow = {
	Frame: Frame,
	Scale: UIScale,
	BaseSize: Vector2,
	OnButton: (callback: (id: string) -> ()) -> (),
	-- Cambia cuántos botones van por fila (y BaseSize).
	SetColumns: (columns: number) -> (),
	SizeFor: (columns: number) -> Vector2,
}

local ButtonRow = {}

function ButtonRow.new(name: string, order: { string }, columns: number): ButtonRow
	local function sizeFor(n: number): Vector2
		local count = math.min(n, #order)
		local rows = math.ceil(#order / n)
		return Vector2.new(count * CELL + (count - 1) * PAD, rows * (CELL + IconButton.LABEL) + (rows - 1) * 4)
	end
	local size = sizeFor(columns)
	local width, height = size.X, size.Y
	local scale = make("UIScale", {})
	local frame = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, height),
	}, {
		scale,
		make("UIGridLayout", {
			Name = "Grid",
			CellPadding = UDim2.fromOffset(PAD, 4),
			CellSize = UDim2.fromOffset(CELL, CELL + IconButton.LABEL),
			FillDirectionMaxCells = columns,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	} :: { any })

	local callbacks: { (string) -> () } = {}
	for index, id in order do
		local holder, button = IconButton.new(IconButton.INFO[id], CELL, index)
		button.Activated:Connect(function()
			for _, callback in callbacks do
				callback(id)
			end
		end)
		holder.Parent = frame
	end

	local row: ButtonRow
	row = {
		Frame = frame,
		Scale = scale,
		BaseSize = size,
		OnButton = function(callback)
			table.insert(callbacks, callback)
		end,
		SetColumns = function(n: number)
			local newSize = sizeFor(n)
			row.BaseSize = newSize
			frame.Size = UDim2.fromOffset(newSize.X, newSize.Y)
			local grid = frame:FindFirstChild("Grid") :: UIGridLayout
			grid.FillDirectionMaxCells = n
		end,
		SizeFor = sizeFor,
	}
	return row
end

return ButtonRow
