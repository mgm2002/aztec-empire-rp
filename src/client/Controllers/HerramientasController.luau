--!strict
-- HerramientasController: ventana del mostrador del local de Herramientas
-- (se abre con su [E]). Vende la red de pesca, la batea y el pico
-- (Maxi 15-dic). Estilo de códice con fondo de amate (UI/CodexMenu).
--
-- Solo pide; el servidor (ToolShopService) revisa distancia, cacao y espacio.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)
local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Theme = CodexMenu.Theme
local Shop = Config.Fishing.ToolShop
local Agriculture = Config.Agriculture

local HerramientasController = {}

local WIDTH, HEIGHT = 560, 560

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local refreshers: { () -> () } = {}
local openPrompt: ProximityPrompt? = nil

local function price(base: number): number
	return math.ceil(base * (GameState.Get("PriceIndex") or 1))
end

local function countOf(id: string): number
	local total = 0
	for _, stack in Inventory.Read(player) do
		if stack.Id == id then
			total += stack.Count
		end
	end
	return total
end

local function close()
	if gui then
		gui.Enabled = false
	end
	openPrompt = nil
end

local function refresh()
	if gui and gui.Enabled then
		for _, fn in refreshers do
			fn()
		end
	end
end

local function build(): ScreenGui
	local win = CodexMenu.window("Herramientas", Strings.Get("SHOP_HERRAMIENTAS"), WIDTH, HEIGHT, close)
	window = win
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 6)
	table.clear(refreshers)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("TOOLS_COUNTER_TITLE"))
	for _, entry in Shop.Sells do
		local item = Agriculture.ItemsById[entry.Id]
		if item then
			local card = CodexMenu.card(body, nextOrder(), 76)
			-- Dibujo de la herramienta (la misma pieza de la barra).
			local iconBox = make("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(6, 6),
				Size = UDim2.fromOffset(64, 64),
				ZIndex = 3,
				Parent = card,
			})
			ItemIcon.new(iconBox).Set(item.Model)
			local nameLabel = Codex.label({
				FontFace = Theme.FontTitle,
				Position = UDim2.fromOffset(78, 6),
				Size = UDim2.new(0.62, -78, 0, 24),
				Text = Strings.Get(item.Name),
				TextColor3 = Codex.SEAL_RED,
				TextSize = 18,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 3,
			})
			nameLabel.Parent = card
			local useLabel = Codex.label({
				Position = UDim2.fromOffset(78, 30),
				Size = UDim2.new(0.62, -78, 0, 40),
				Text = Strings.Get(entry.Use),
				TextColor3 = Theme.TextDim,
				TextSize = 12,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 3,
			})
			useLabel.Parent = card
			local buyButton = CodexMenu.button(card, "", 0.64, 0.34, 40, function()
				Remotes.Get("RequestAction"):FireServer("Herramientas", { op = "comprar", item = entry.Id })
			end)
			table.insert(refreshers, function()
				local have = countOf(entry.Id) > 0
				buyButton.Text = if have
					then Strings.Get("TOOLS_HAVE_BUTTON")
					else Strings.Get("TOOLS_BUY", { price = price(entry.Price) })
				CodexMenu.setOn(buyButton, not have)
			end)
		end
	end

	-- Canasta (Maxi, 17-dic): +5 casillas de inventario hasta que mueras.
	do
		local basket = Config.Economy.Basket
		local card = CodexMenu.card(body, nextOrder(), 76)
		Codex.label({
			FontFace = Theme.FontTitle,
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(0.62, -12, 0, 24),
			Text = Strings.Get("BASKET_NAME"),
			TextColor3 = Codex.SEAL_RED,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		}).Parent =
			card
		Codex.label({
			Position = UDim2.fromOffset(12, 30),
			Size = UDim2.new(0.62, -12, 0, 40),
			Text = Strings.Get("BASKET_DESC", { extra = basket.Extra }),
			TextColor3 = Theme.TextDim,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 3,
		}).Parent =
			card
		local basketButton = CodexMenu.button(card, "", 0.64, 0.34, 40, function()
			Remotes.Get("RequestAction"):FireServer("Herramientas", { op = "canasta" })
		end)
		table.insert(refreshers, function()
			local have = Inventory.Slots(player, Agriculture.InventorySlots) > Agriculture.InventorySlots
			basketButton.Text = if have
				then Strings.Get("BASKET_HAVE_BUTTON")
				else Strings.Get("BASKET_BUY", { price = price(basket.Price) })
			CodexMenu.setOn(basketButton, not have)
		end)
	end

	local note = CodexMenu.row(body, nextOrder(), 54)
	Codex.label({
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 1, -6),
		Text = Strings.Get("TOOLS_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	}).Parent =
		note

	return win.Screen
end

local function open(prompt: ProximityPrompt)
	if not gui then
		gui = build()
	end
	openPrompt = prompt
	local win = window
	if win then
		win.Fit()
		win.Recenter()
	end
	(gui :: ScreenGui).Enabled = true
	refresh()
end

function HerramientasController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "HerramientasPrompt" then
			return
		end
		if gui and gui.Enabled then
			close()
		else
			open(prompt)
		end
	end)
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.SlotsAttribute):Connect(refresh)

	while true do
		task.wait(0.5)
		local prompt = openPrompt
		local screen = gui
		if prompt and screen and screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local spot = prompt.Parent
			if
				not (root and spot and spot:IsA("BasePart"))
				or (root.Position - spot.Position).Magnitude > Shop.MaxDistance
			then
				close()
			else
				local win = window
				if win then
					win.Fit()
				end
			end
		end
	end
end

return HerramientasController
