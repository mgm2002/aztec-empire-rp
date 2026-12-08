--!strict
-- Columna del lado derecho (pedido de Max), de arriba hacia abajo:
--
--   * Marco del imperio (imagen de Max): tres casillas arriba con Tributo,
--     Salario e Inflación, y abajo la Aprobación del Emperador con su barra
--     de - y +. La flecha de la izquierda pliega toda la columna hacia la
--     derecha (queda la flecha para volver a abrirla).
--   * Botones con los iconos de Max: Casa, Tienda, Leyes, Mapa, Rol,
--     Avatar, Premios, Favorito, Ajustes y Ayuda.
--
-- Si falta una imagen (ID vacío en UI/Assets), esa parte se dibuja por
-- código (UI/Kit) y el botón usa un emoji provisional.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type ButtonId =
	"House"
	| "Shop"
	| "Laws"
	| "Map"
	| "Role"
	| "Avatar"
	| "Rewards"
	| "Favorite"
	| "Settings"
	| "Help"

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

local WIDTH = 300
local GAP = 8

-- Botones: icono de Max (Assets.Icons[Id]) o emoji provisional.
local BUTTONS: { { Id: ButtonId, Emoji: string, Key: string } } = {
	{ Id = "House", Emoji = "🏠", Key = "DOCK_HOUSE" },
	{ Id = "Shop", Emoji = "🛒", Key = "DOCK_SHOP" },
	{ Id = "Laws", Emoji = "📜", Key = "DOCK_LAWS" },
	{ Id = "Map", Emoji = "🗺️", Key = "DOCK_MAP" },
	{ Id = "Role", Emoji = "🎭", Key = "DOCK_ROLE" },
	{ Id = "Avatar", Emoji = "🧑", Key = "DOCK_AVATAR" },
	{ Id = "Rewards", Emoji = "🏅", Key = "DOCK_REWARDS" },
	{ Id = "Favorite", Emoji = "⭐", Key = "DOCK_FAVORITE" },
	{ Id = "Settings", Emoji = "⚙️", Key = "DOCK_SETTINGS" },
	{ Id = "Help", Emoji = "❓", Key = "DOCK_HELP" },
}
local COLUMNS = 5
local CELL = 56

-- Medidas tomadas sobre las imágenes recortadas de Max.
local FRAME_W, FRAME_H = 2085, 1700 -- marco del imperio
local BOXES = { { 300, 250, 800, 740 }, { 880, 250, 1390, 740 }, { 1470, 250, 1970, 740 } }
local LOWER = { 300, 990, 1970, 1480 } -- panel grande de abajo (aprobación)
local ARROW = { 75, 1080, 230, 1320 } -- flecha para plegar
local BAR_W, BAR_H = 2699, 397 -- barra de aprobación con - y +
local BAR_MINUS = { 0, 0, 400, 397 }
local BAR_TRACK = { 520, 95, 2180, 300 }
local BAR_PLUS = { 2290, 0, 2699, 397 }

local function place(object: GuiObject, rect: { number }, w: number, h: number)
	object.Position = UDim2.fromScale(rect[1] / w, rect[2] / h)
	object.Size = UDim2.fromScale((rect[3] - rect[1]) / w, (rect[4] - rect[2]) / h)
end

local function fitLabel(props: { [string]: any }): TextLabel
	local label = Kit.label(props)
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.None
	return label
end

type Cards = {
	Frame: GuiObject,
	Height: number,
	Arrow: GuiButton?,
	Tax: TextLabel,
	Wage: TextLabel,
	Inflation: TextLabel,
	Fill: Frame,
	Percent: TextLabel,
	Note: TextLabel,
	Minus: GuiButton,
	Plus: GuiButton,
}

------------------------------------------------------------ con imagen

local function imageCards(): Cards
	local height = math.floor(WIDTH * FRAME_H / FRAME_W + 0.5)
	local frame = make("ImageLabel", {
		Name = "Empire",
		BackgroundTransparency = 1,
		Image = Assets.DockFrame,
		Size = UDim2.fromOffset(WIDTH, height),
	})

	local values: { TextLabel } = {}
	for index, key in { "DOCK_TAX", "DOCK_WAGE", "DOCK_INFLATION" } do
		local box = make("Frame", { BackgroundTransparency = 1, ZIndex = 2 })
		place(box, BOXES[index], FRAME_W, FRAME_H)
		fitLabel({
			Name = "Name",
			FontFace = Theme.FontTitle,
			Position = UDim2.fromScale(0.08, 0.12),
			Size = UDim2.fromScale(0.84, 0.28),
			Text = Strings.Get(key),
			TextColor3 = Theme.Gold,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}).Parent = box
		local value = fitLabel({
			Name = "Value",
			Position = UDim2.fromScale(0.08, 0.46),
			Size = UDim2.fromScale(0.84, 0.36),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		})
		value.Parent = box
		box.Parent = frame
		values[index] = value
	end

	local lower = make("Frame", { BackgroundTransparency = 1, ZIndex = 2 })
	place(lower, LOWER, FRAME_W, FRAME_H)
	lower.Parent = frame
	fitLabel({
		Name = "Title",
		FontFace = Theme.FontTitle,
		Position = UDim2.fromScale(0.04, 0.04),
		Size = UDim2.fromScale(0.92, 0.22),
		Text = Strings.Get("DOCK_APPROVAL"),
		TextColor3 = Theme.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}).Parent = lower

	-- Barra de Max con - y + (proporción 2699 x 397).
	local bar = make("ImageLabel", {
		Name = "ApprovalBar",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Image = Assets.ApprovalBar,
		Position = UDim2.fromScale(0.5, 0.28),
		Size = UDim2.fromScale(0.96, 0.96 * BAR_H / BAR_W * (LOWER[3] - LOWER[1]) / (LOWER[4] - LOWER[2])),
		ZIndex = 3,
	})
	bar.Parent = lower
	local track = make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4 })
	place(track, BAR_TRACK, BAR_W, BAR_H)
	track.Parent = bar
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.Gold,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.5, 1),
		ZIndex = 4,
	}, {
		Kit.corner(3),
		make("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(160, 160, 160)),
			Rotation = 90,
		}),
	})
	fill.Parent = track
	local percent = fitLabel({
		Name = "Percent",
		Position = UDim2.fromScale(0, 0.12),
		Size = UDim2.fromScale(1, 0.76),
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	})
	percent.Parent = track
	local function hit(rect: { number }, name: string): TextButton
		local button = make("TextButton", { Name = name, BackgroundTransparency = 1, Text = "", ZIndex = 5 })
		place(button, rect, BAR_W, BAR_H)
		button.Parent = bar
		return button
	end
	local minus = hit(BAR_MINUS, "Minus")
	local plus = hit(BAR_PLUS, "Plus")

	local note = fitLabel({
		Name = "Note",
		Position = UDim2.fromScale(0.04, 0.79),
		Size = UDim2.fromScale(0.92, 0.16),
		TextColor3 = Theme.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	note.Parent = lower

	local arrow = make("TextButton", { Name = "Fold", BackgroundTransparency = 1, Text = "", ZIndex = 4 })
	place(arrow, ARROW, FRAME_W, FRAME_H)
	arrow.Parent = frame

	return {
		Frame = frame,
		Height = height,
		Arrow = arrow,
		Tax = values[1],
		Wage = values[2],
		Inflation = values[3],
		Fill = fill,
		Percent = percent,
		Note = note,
		Minus = minus,
		Plus = plus,
	}
end

-------------------------------------------------------------- dibujado

local function card(name: string, height: number): Frame
	local panel = Kit.panel({ Name = name, Size = UDim2.fromOffset(WIDTH, height) })
	make("UIPadding", {
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 7),
	}).Parent = panel
	return panel
end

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

local function drawnCards(): Cards
	local holder = make("Frame", {
		Name = "Empire",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, 98 + GAP + 92),
	})
	local economy = card("Economy", 98)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }).Parent = economy
	title(Strings.Get("DOCK_EMPIRE"), 0).Parent = economy
	local tax = row(economy, 1, "DOCK_TAX")
	local wage = row(economy, 2, "DOCK_WAGE")
	local inflation = row(economy, 3, "DOCK_INFLATION")
	economy.Parent = holder

	local approval = card("Approval", 92)
	approval.Position = UDim2.fromOffset(0, 98 + GAP)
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
	local note = Kit.label({
		Name = "Note",
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 0, 16),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	note.Parent = approval
	approval.Parent = holder

	return {
		Frame = holder,
		Height = 98 + GAP + 92,
		Arrow = nil,
		Tax = tax,
		Wage = wage,
		Inflation = inflation,
		Fill = bar.Fill,
		Percent = bar.Text,
		Note = note,
		Minus = minus,
		Plus = plus,
	}
end

-------------------------------------------------------------- botones

local function newButton(info: { Id: ButtonId, Emoji: string, Key: string }, index: number): GuiButton
	local image = (Assets.Icons :: { [string]: string })[info.Id] or ""
	if image ~= "" then
		return make("ImageButton", {
			Name = info.Id,
			BackgroundTransparency = 1,
			Image = image,
			LayoutOrder = index,
		})
	end
	return make("TextButton", {
		Name = info.Id,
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
			Position = UDim2.fromOffset(0, 3),
			Size = UDim2.new(1, 0, 0, 32),
			Text = info.Emoji,
			TextSize = 24,
			TextStrokeTransparency = 1,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		Kit.label({
			Name = "Label",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 2, 1, -2),
			Size = UDim2.new(1, -4, 0, 13),
			Text = Strings.Get(info.Key),
			TextColor3 = Theme.Gold,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	} :: { any })
end

local RightDock = {}

function RightDock.new(): RightDock
	local cards = if Assets.DockFrame ~= "" and Assets.ApprovalBar ~= "" then imageCards() else drawnCards()

	local rows = math.ceil(#BUTTONS / COLUMNS)
	local gridHeight = rows * CELL + (rows - 1) * 4
	local height = cards.Height + GAP + gridHeight

	local scale = make("UIScale", {})
	local frame = make("Frame", {
		Name = "RightDock",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(WIDTH, height),
	}, { scale })

	-- Todo lo que se desliza al plegar va dentro de "Slide".
	local slide = make("Frame", {
		Name = "Slide",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	slide.Parent = frame
	cards.Frame.Parent = slide

	local grid = make("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, cards.Height + GAP),
		Size = UDim2.fromOffset(WIDTH, gridHeight),
	}, {
		make("UIGridLayout", {
			CellPadding = UDim2.fromOffset(4, 4),
			CellSize = UDim2.fromOffset(CELL, CELL),
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	grid.Parent = slide

	local buttonCallbacks: { (ButtonId) -> () } = {}
	for index, info in BUTTONS do
		local button = newButton(info, index)
		button.Activated:Connect(function()
			for _, callback in buttonCallbacks do
				callback(info.Id)
			end
		end)
		button.Parent = grid
	end

	-- Plegar: la columna se va a la derecha y deja ver solo la flecha.
	local arrow = cards.Arrow
	if arrow then
		local folded = false
		local foldOffset = WIDTH * ARROW[3] / FRAME_W -- lo que queda a la vista
		arrow.Activated:Connect(function()
			folded = not folded
			TweenService:Create(slide, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(if folded then WIDTH - foldOffset else 0, 0),
			}):Play()
		end)
	end

	local voteCallbacks: { (number) -> () } = {}
	cards.Minus.Activated:Connect(function()
		for _, callback in voteCallbacks do
			callback(-1)
		end
	end)
	cards.Plus.Activated:Connect(function()
		for _, callback in voteCallbacks do
			callback(1)
		end
	end)

	return {
		Frame = frame,
		Scale = scale,
		BaseSize = Vector2.new(WIDTH, height),
		SetEconomy = function(tax: number, wage: number, priceIndex: number)
			cards.Tax.Text = Strings.Get("HUD_PERCENT", { value = math.floor(tax * 100 + 0.5) })
			cards.Wage.Text = Strings.Get("DOCK_WAGE_VALUE", { amount = wage })
			local inflation = math.floor((priceIndex - 1) * 100 + 0.5)
			cards.Inflation.Text = Strings.Get("DOCK_INFLATION_VALUE", { value = inflation })
			cards.Inflation.TextColor3 = if inflation > 20 then Theme.Bad else Theme.Text
		end,
		SetApproval = function(average: number, voters: number, myVote: number?)
			local size = UDim2.fromScale(math.clamp(average / 100, 0, 1), 1)
			TweenService:Create(cards.Fill, TweenInfo.new(0.25), { Size = size }):Play()
			cards.Fill.BackgroundColor3 = if average < 30 then Theme.Bad elseif average < 60 then Theme.Gold else Theme.Good
			cards.Percent.Text = Strings.Get("HUD_PERCENT", { value = math.floor(average + 0.5) })
			cards.Minus.Visible = myVote ~= nil
			cards.Plus.Visible = myVote ~= nil
			if myVote then
				cards.Note.Text = Strings.Get("DOCK_APPROVAL_NOTE", { vote = math.floor(myVote), voters = voters })
			else
				cards.Note.Text = Strings.Get("DOCK_APPROVAL_EMPEROR", { voters = voters })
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
