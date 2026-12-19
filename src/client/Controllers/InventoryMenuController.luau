--!strict
-- InventoryMenuController: ventana del inventario completo (Maxi, 17-dic). La abre
-- la casilla "+" de la barra, el botón Inventario de abajo a la derecha o la tecla
-- de la última casilla (HudController). Es la única forma de ver y usar las casillas
-- que la barra no muestra: las de la canasta (Config.Economy.Basket, se compra en el
-- local de Herramientas) y, en celular, la 6 y la 7.
--
-- Cada casilla muestra su objeto (icono 3D, nombre corto y cantidad). Un clic la
-- pone en la mano (el mismo "Sostener" de la barra); otro clic la guarda.
-- Estilo de códice (UI/CodexMenu).
--
-- Solo pide; InventoryService revisa que la casilla exista.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)
local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Theme = CodexMenu.Theme
local BASE = Config.Agriculture.InventorySlots

local InventoryMenuController = {}

local WIDTH, HEIGHT = 560, 540
local CELL = Vector2.new(108, 100)

local player = Players.LocalPlayer
local window: CodexMenu.Window? = nil
local baseGrid: Frame? = nil
local basketGrid: Frame? = nil
local basketTitle: TextLabel? = nil

local function close()
	if window then
		window.Screen.Enabled = false
	end
end

local function newGrid(parent: Instance, order: number): Frame
	local grid = make("Frame", {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 0),
		ZIndex = 2,
	}, {
		make("UIGridLayout", {
			CellPadding = UDim2.fromOffset(8, 8),
			CellSize = UDim2.fromOffset(CELL.X, CELL.Y),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	} :: { any })
	grid.Parent = parent
	return grid
end

local function build(): CodexMenu.Window
	local win = CodexMenu.window("Inventario", Strings.Get("INVENTORY_TITLE"), WIDTH, HEIGHT, close)
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 8)

	local help = CodexMenu.row(body, 1, 40)
	Codex.label({
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Get("INVENTORY_HELP", { extra = Config.Economy.Basket.Extra }),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	}).Parent =
		help
	baseGrid = newGrid(body, 2)
	basketTitle = CodexMenu.section(body, 3, Strings.Get("INVENTORY_BASKET_TITLE"))
	basketGrid = newGrid(body, 4)
	window = win
	return win
end

-- Una casilla: número, icono, nombre corto y cantidad; roja si es la de la mano.
local function addCell(grid: Frame, index: number, stack: Inventory.Stack?, held: boolean)
	local item = stack and Config.Agriculture.ItemsById[stack.Id]
	local cell = make("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		LayoutOrder = index,
		Text = "",
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = if held then Codex.SEAL_RED else Codex.INK,
			Thickness = if held then 3 else 1.5,
		}),
	} :: { any })
	cell.Parent = grid

	Codex.label({
		Position = UDim2.fromOffset(6, 3),
		Size = UDim2.fromOffset(20, 16),
		Text = tostring(index),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		ZIndex = 4,
	}).Parent =
		cell
	if item and stack then
		local iconBox = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(CELL.X / 2 - 28, 10),
			Size = UDim2.fromOffset(56, 56),
			ZIndex = 3,
			Parent = cell,
		})
		ItemIcon.new(iconBox).Set(item.Model)
		Codex.label({
			Position = UDim2.new(0, 4, 1, -30),
			Size = UDim2.new(1, -8, 0, 16),
			Text = Strings.Get(item.Short),
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}).Parent =
			cell
		if stack.Count > 1 then
			Codex.label({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 3),
				Size = UDim2.fromOffset(40, 16),
				Text = `x{stack.Count}`,
				TextColor3 = Codex.SEAL_RED,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 4,
			}).Parent =
				cell
		end
	else
		Codex.label({
			Position = UDim2.new(0, 4, 0.5, -8),
			Size = UDim2.new(1, -8, 0, 16),
			Text = Strings.Get("INVENTORY_SLOT_EMPTY"),
			TextColor3 = Theme.TextDim,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}).Parent =
			cell
	end

	cell.Activated:Connect(function()
		Remotes.Get("RequestAction"):FireServer("Sostener", if held then 0 else index)
	end)
end

local function refresh()
	local win = window
	local base, basket = baseGrid, basketGrid
	if not (win and base and basket and win.Screen.Enabled) then
		return
	end
	for _, grid in { base, basket } do
		for _, child in grid:GetChildren() do
			if not child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
	end
	local slots = Inventory.Read(player)
	local held = Inventory.Held(player)
	local total = Inventory.Slots(player, BASE)
	for index = 1, total do
		addCell(if index <= BASE then base else basket, index, slots[index], held == index)
	end
	local hasBasket = total > BASE
	basket.Visible = hasBasket
	if basketTitle then
		basketTitle.Visible = hasBasket
	end
end

function InventoryMenuController.Toggle()
	local win = window
	if win and win.Screen.Enabled then
		close()
		return
	end
	if not win then
		win = build()
	end
	local ready = win :: CodexMenu.Window
	ready.Fit()
	ready.Recenter()
	ready.Screen.Enabled = true
	refresh()
end

function InventoryMenuController.Start()
	for _, name in { Inventory.Attribute, Inventory.HeldAttribute, Inventory.SlotsAttribute } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
end

return InventoryMenuController
