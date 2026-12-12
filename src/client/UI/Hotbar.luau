--!strict
-- Barra de objetos de abajo al centro: 8 casillas en computadora y 6 en
-- celular (decisión de Max). Las casillas 7 y 8 en celular se usarán desde
-- el inventario cuando exista.
--
--   * con imagen (Assets.Hotbar8 / Assets.Hotbar6): la barra de Max; las
--     casillas, el número y el objeto van por código encima de cada hueco.
--   * dibujada (sin imagen): casillas de piedra por código (UI/Kit).
--
-- Cada casilla muestra el objeto del inventario (icono 3D de la pieza, su
-- nombre corto y cuántos hay). La casilla elegida es lo que se trae en la
-- mano: HudController le avisa al servidor.

local Assets = require(script.Parent.Assets)
local ItemIcon = require(script.Parent.ItemIcon)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type Hotbar = {
	Frame: GuiObject,
	Scale: UIScale,
	BaseSize: Vector2,
	Count: number,
	Slots: { GuiButton },
	-- La última casilla es un "+" que abre el inventario completo (Max).
	InventoryButton: GuiButton,
	-- Imagen del objeto en la casilla ("" la deja vacía).
	SetItem: (index: number, image: string) -> (),
	-- Objeto del inventario: pieza 3D (ReplicatedStorage.ObjetosVista), nombre
	-- corto y cantidad. model = nil deja la casilla vacía.
	SetStack: (index: number, model: string?, name: string, count: number) -> (),
	-- Marca la casilla elegida (nil = ninguna). silent = no avisar a OnSelect.
	Select: (index: number?, silent: boolean?) -> (),
	Selected: () -> number?,
	-- Se llama cuando el jugador elige o suelta una casilla.
	OnSelect: (callback: (index: number?) -> ()) -> (),
}

type Layout = {
	Image: string,
	Width: number,
	Height: number,
	Top: number,
	Bottom: number,
	Columns: { { number } }, -- x de inicio y fin de cada hueco
}

-- Medidas tomadas sobre las imágenes recortadas de Max: las casillas
-- están a distancia fija (First = x de la primera, Step = de una a otra).
local function columns(count: number, first: number, step: number, width: number): { { number } }
	local list = {}
	for index = 1, count do
		local x0 = first + (index - 1) * step
		list[index] = { x0, x0 + width }
	end
	return list
end

local LAYOUTS: { [number]: Layout } = {
	[8] = {
		Image = Assets.Hotbar8,
		Width = 2900,
		Height = 713,
		Top = 284,
		Bottom = 580,
		Columns = columns(8, 280, 296, 270),
	},
	[6] = {
		Image = Assets.Hotbar6,
		Width = 2899,
		Height = 775,
		Top = 280,
		Bottom = 640,
		Columns = columns(6, 280, 395, 364),
	},
}

local BASE_WIDTH = { [8] = 560, [6] = 430 }

local function newSlot(index: number): (TextButton, ImageLabel, UIStroke)
	local icon = make("ImageLabel", {
		Name = "Item",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(0.8, 0.8),
		ZIndex = 3,
	})
	local stroke = make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Theme.Gold,
		Enabled = false,
		Thickness = 2.5,
	})
	local button = make("TextButton", {
		Name = "Slot" .. index,
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Gold,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 2,
	}, {
		Kit.corner(6),
		stroke,
		icon,
		Kit.label({
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -3, 0, 1),
			Size = UDim2.fromOffset(30, 14),
			Text = "",
			TextColor3 = Theme.Text,
			TextSize = 13,
			TextStrokeTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
		}),
		Kit.label({
			Name = "ItemName",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -1),
			Size = UDim2.new(1, -2, 0, 12),
			Text = "",
			TextColor3 = Theme.Gold,
			TextSize = 10,
			TextStrokeTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}),
		Kit.label({
			Name = "Number",
			Position = UDim2.fromOffset(4, 1),
			Size = UDim2.fromOffset(14, 14),
			Text = tostring(index),
			TextColor3 = Theme.TextDim,
			TextSize = 12,
			TextStrokeTransparency = 0.2,
			ZIndex = 4,
		}),
	} :: { any })
	return button, icon, stroke
end

local Hotbar = {}

function Hotbar.new(count: number): Hotbar
	local layout = LAYOUTS[count]
	local useImage = layout ~= nil and layout.Image ~= ""
	local scale = make("UIScale", {})
	local frame: GuiObject
	local base: Vector2

	if useImage then
		local width = BASE_WIDTH[count]
		base = Vector2.new(width, math.floor(width * layout.Height / layout.Width + 0.5))
		frame = make("ImageLabel", {
			Name = "Hotbar",
			Active = false,
			BackgroundTransparency = 1,
			Image = layout.Image,
			Size = UDim2.fromOffset(base.X, base.Y),
		}, { scale })
	else
		local slotSize, gap, pad = 50, 6, 10
		base = Vector2.new(count * slotSize + (count - 1) * gap + pad * 2, slotSize + pad * 2)
		frame = Kit.panel({ Name = "Hotbar", Size = UDim2.fromOffset(base.X, base.Y) })
		scale.Parent = frame
	end

	local slots: { GuiButton } = {}
	local icons: { ImageLabel } = {}
	local strokes: { UIStroke } = {}
	for index = 1, count do
		local button, icon, stroke = newSlot(index)
		if useImage then
			-- La imagen de Max ya trae el número grabado en cada casilla.
			(button:FindFirstChild("Number") :: TextLabel).Visible = false
			local column = layout.Columns[index]
			button.Position = UDim2.fromScale(column[1] / layout.Width, layout.Top / layout.Height)
			button.Size = UDim2.fromScale(
				(column[2] - column[1]) / layout.Width,
				(layout.Bottom - layout.Top) / layout.Height
			)
		else
			button.BackgroundColor3 = Theme.Track
			button.BackgroundTransparency = 0.2
			button.Position = UDim2.fromOffset(10 + (index - 1) * 56, 10)
			button.Size = UDim2.fromOffset(50, 50)
			make("UIStroke", { Color = Theme.GoldDark, Thickness = 1.5 }).Parent = button
		end
		button.Parent = frame
		slots[index] = button
		icons[index] = icon
		strokes[index] = stroke
	end

	-- Última casilla: "+" grande para abrir el inventario (Max). Se tapa el
	-- número grabado en la imagen con el color de su placa de piedra.
	local inventoryButton = slots[count]
	icons[count].Visible = false
	local plus = Kit.label({
		Name = "Plus",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0.8, 0.8),
		Text = "+",
		TextColor3 = Theme.Gold,
		TextScaled = true,
		TextStrokeTransparency = 0.2,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})
	plus.Parent = inventoryButton
	if useImage then
		make("Frame", {
			Name = "HideNumber",
			BackgroundColor3 = Color3.fromRGB(100, 88, 72),
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0.07, 0.04),
			Size = UDim2.fromScale(0.21, 0.2),
			ZIndex = 3,
		}, { Kit.corner(3) }).Parent = inventoryButton
	else
		(inventoryButton:FindFirstChild("Number") :: TextLabel).Visible = false
	end

	local views: { [number]: any } = {}
	local selected: number? = nil
	local onSelect: ((number?) -> ())? = nil
	local function select(index: number?, silent: boolean?)
		if index == count then -- el "+" no se selecciona
			return
		end
		local changed = index ~= selected
		selected = index
		if changed and not silent and onSelect then
			task.spawn(onSelect, index)
		end
		for i, stroke in strokes do
			stroke.Enabled = i == index
			slots[i].BackgroundTransparency = if i == index then 0.75 else (if useImage then 1 else 0.2)
		end
	end
	for index, button in slots do
		if index == count then
			continue
		end
		button.Activated:Connect(function()
			select(if selected == index then nil else index)
		end)
	end

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = base,
		Count = count,
		Slots = slots,
		InventoryButton = inventoryButton,
		SetItem = function(index: number, image: string)
			local icon = icons[index]
			if icon then
				icon.Image = image
			end
		end,
		SetStack = function(index: number, model: string?, name: string, amount: number)
			local button = slots[index]
			if not button or index == count then
				return
			end
			local view = views[index]
			if not view then
				view = ItemIcon.new(button)
				views[index] = view
			end
			view.Set(model)
			local nameLabel = button:FindFirstChild("ItemName") :: TextLabel
			local countLabel = button:FindFirstChild("Count") :: TextLabel
			nameLabel.Text = if model then name else ""
			countLabel.Text = if model and amount > 1 then tostring(amount) else ""
		end,
		Select = select,
		Selected = function()
			return selected
		end,
		OnSelect = function(callback: (number?) -> ())
			onSelect = callback
		end,
	}
end

return Hotbar
