--!strict
-- MiningMenusController: ventanas del Puesto de minerales y del barquero, con
-- el estilo de códice del mercado (UI/CodexMenu; Maxi 15-dic: todos los menús
-- del mercado con el GUI del branding y fondo de papel amate).
--
--   * Puesto de minerales ([E] "MineralesPrompt"): tabla con lo que paga por
--     cada mineral, de dónde sale, existencias y tope, cuántos traes, botón
--     para vender cada uno y "Vender todos mis minerales".
--   * Barquero ([E] "BarqueroPrompt"): "Ir a la cantera" o "Regresar al
--     mercado", con el precio.
--
-- Solo pide; MineralShopService y BarqueroService revisan todo.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local Mining = require(Shared.Config.Mining)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Theme = CodexMenu.Theme
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team

local MiningMenusController = {}

local player = Players.LocalPlayer

local SHOP_W, SHOP_H = 700, 520
local SHOP_COLUMNS = { 0.0, 0.2, 0.36, 0.48, 0.64, 0.74 }
local BOAT_W, BOAT_H = 480, 330

type Menu = {
	window: CodexMenu.Window,
	refreshers: { () -> () },
	prompt: ProximityPrompt?,
	maxDistance: number,
}

local shopMenu: Menu? = nil
local boatMenu: Menu? = nil
local boatDock = ""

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

local function isPeasant(): boolean
	return player.Team == nil or player.Team.Name == PEASANT_TEAM
end

local function refresh(menu: Menu?)
	if menu and menu.window.Screen.Enabled then
		for _, fn in menu.refreshers do
			fn()
		end
	end
end

local function close(menu: Menu?)
	if menu then
		menu.window.Screen.Enabled = false
		menu.prompt = nil
	end
end

local function cell(parent: Instance, column: number, text: string, color: Color3?): TextLabel
	local x0 = SHOP_COLUMNS[column]
	local x1 = SHOP_COLUMNS[column + 1] or 1
	local label = Codex.label({
		Position = UDim2.fromScale(x0, 0),
		Size = UDim2.new(x1 - x0, -4, 1, 0),
		Text = text,
		TextColor3 = color or Codex.INK,
		TextSize = 14,
		ZIndex = 3,
	})
	label.Parent = parent
	return label
end

local function note(parent: Instance, order: number, height: number): TextLabel
	local row = CodexMenu.row(parent, order, height)
	local label = Codex.label({
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 1, -4),
		Text = "",
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	})
	label.Parent = row
	return label
end

---------------------------------------------------------------- puesto de minerales

local function sell(item: string?)
	Remotes.Get("RequestAction"):FireServer("Minerales", { op = "vender", item = item })
end

local function buildShop(): Menu
	local menu: Menu
	local win = CodexMenu.window("PuestoMinerales", Strings.Get("MINE_SHOP_TITLE"), SHOP_W, SHOP_H, function()
		close(menu)
	end)
	menu = { window = win, refreshers = {}, prompt = nil, maxDistance = Mining.Shop.MaxDistance } :: Menu
	CodexMenu.glyph(win, "Minerales", Strings.Get("MINE_SHOP_SUB"))
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("MINE_SHOP_SECTION"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	for index, key in
		{ "MINE_COL_MINERAL", "MINE_COL_FROM", "MINE_COL_PAYS", "MINE_COL_STOCK", "MINE_COL_HAVE", "MINE_COL_SELL" }
	do
		cell(header, index, Strings.Get(key), Theme.TextDim).TextSize = 12
	end

	for _, mineral in Mining.Minerals do
		local line = CodexMenu.row(body, nextOrder(), 40)
		CodexMenu.separator(line)
		local from = if Mining.Placer.Odds[2].Id == mineral.Id or Mining.Placer.Odds[3].Id == mineral.Id
			then "MINE_FROM_CREEK"
			else "MINE_FROM_QUARRY"
		local nameLabel = cell(line, 1, Strings.Get(mineral.Name))
		nameLabel.TextSize = 15
		nameLabel.Size = UDim2.new(SHOP_COLUMNS[2], -4, 1, -6)
		local fromLabel = cell(line, 2, Strings.Get(from), Theme.TextDim)
		fromLabel.Size = UDim2.new(SHOP_COLUMNS[3] - SHOP_COLUMNS[2], -4, 1, -6)
		local payLabel = CodexMenu.priceLabel(cell(line, 3, "", Theme.Good))
		payLabel.Size = UDim2.new(SHOP_COLUMNS[4] - SHOP_COLUMNS[3], -4, 1, -6)
		local stockLabel = cell(line, 4, "")
		stockLabel.Size = UDim2.new(SHOP_COLUMNS[5] - SHOP_COLUMNS[4], -4, 1, -6)
		local haveLabel = cell(line, 5, "")
		haveLabel.Size = UDim2.new(SHOP_COLUMNS[6] - SHOP_COLUMNS[5], -4, 1, -6)
		local button = CodexMenu.button(line, "", SHOP_COLUMNS[6], 1 - SHOP_COLUMNS[6], 26, function()
			sell(mineral.Id)
		end)
		button.Position = UDim2.new(SHOP_COLUMNS[6], 0, 0.5, -3)
		table.insert(menu.refreshers, function()
			local stock = ReplicatedStorage:FindFirstChild(Mining.Shop.Folder)
			local amount = stock and stock:GetAttribute(mineral.Id)
			local value = if type(amount) == "number" then amount else 0
			local full = value >= mineral.Cap * Mining.Shop.WarnFraction
			payLabel.Text = CodexMenu.amount(price(mineral.Price))
			stockLabel.Text = Strings.Get("GRANERO_STOCK", { sacks = value, cap = mineral.Cap })
			stockLabel.TextColor3 = if full then Theme.Bad else Codex.INK
			local have = countOf(mineral.Id)
			haveLabel.Text = tostring(have)
			button.Text = if value >= mineral.Cap
				then Strings.Get("MINE_SHOP_FULL_BUTTON")
				else Strings.Get("MINE_SHOP_SELL", { count = have })
			CodexMenu.setOn(button, have > 0 and value < mineral.Cap and not isPeasant())
		end)
	end

	local allRow = CodexMenu.row(body, nextOrder(), 46)
	local allButton = CodexMenu.button(allRow, Strings.Get("MINE_SHOP_SELL_ALL"), 0.2, 0.6, 34, function()
		sell(nil)
	end, Codex.SEAL_RED)
	allButton.TextSize = 15
	local warn = note(body, nextOrder(), 30)
	warn.TextColor3 = Theme.Bad
	warn.TextSize = 13
	local help = note(body, nextOrder(), 70)
	help.Text = Strings.Get("MINE_SHOP_HELP", { every = Mining.Shop.ReputationEvery })
	table.insert(menu.refreshers, function()
		local total = 0
		for _, mineral in Mining.Minerals do
			total += countOf(mineral.Id)
		end
		CodexMenu.setOn(allButton, total > 0 and not isPeasant(), Codex.SEAL_RED)
		if isPeasant() then
			warn.Text = Strings.Get("MINE_SHOP_PEASANT")
		else
			local fullest: any = nil
			local stock = ReplicatedStorage:FindFirstChild(Mining.Shop.Folder)
			for _, mineral in Mining.Minerals do
				local amount = stock and stock:GetAttribute(mineral.Id)
				if type(amount) == "number" and amount >= mineral.Cap * Mining.Shop.WarnFraction then
					fullest = mineral
				end
			end
			warn.Text = if fullest then Strings.Get("MINE_SHOP_TOO_MUCH", { much = Strings.Get(fullest.Much) }) else ""
		end
	end)
	return menu
end

---------------------------------------------------------------- barquero

local function buildBoat(): Menu
	local menu: Menu
	local win = CodexMenu.window("Barquero", Strings.Get("BARQ_TITLE"), BOAT_W, BOAT_H, function()
		close(menu)
	end)
	menu = { window = win, refreshers = {}, prompt = nil, maxDistance = Mining.Barquero.MaxDistance } :: Menu
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 6)
	local intro = note(body, 1, 40)
	intro.TextColor3 = Codex.INK
	intro.TextSize = 14
	intro.Text = Strings.Get("BARQ_INTRO")

	local card = CodexMenu.card(body, 2, 64)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8), Parent = card })
	local route = Codex.label({
		Size = UDim2.fromScale(0.64, 1),
		Text = "",
		TextSize = 15,
		TextWrapped = true,
		ZIndex = 3,
	})
	route.Parent = card
	local go = CodexMenu.button(card, Strings.Get("BARQ_GO"), 0.66, 0.34, 38, function()
		Remotes.Get("RequestAction"):FireServer("Barquero", { op = "viajar", desde = boatDock })
		close(menu)
	end)
	go.TextSize = 15
	local help = note(body, 3, 50)
	help.Text = Strings.Get("BARQ_HELP")
	table.insert(menu.refreshers, function()
		local key = if boatDock == "Cantera" then "BARQ_ROUTE_BACK" else "BARQ_ROUTE_GO"
		route.Text = Strings.Get(key, { price = price(Mining.Barquero.Price) })
	end)
	return menu
end

---------------------------------------------------------------- abrir

local function open(menu: Menu, prompt: ProximityPrompt)
	menu.prompt = prompt
	menu.window.Fit()
	menu.window.Recenter()
	menu.window.Screen.Enabled = true
	refresh(menu)
end

function MiningMenusController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "MineralesPrompt" then
			if not shopMenu then
				shopMenu = buildShop()
			end
			local menu = shopMenu :: Menu
			if menu.window.Screen.Enabled then
				close(menu)
			else
				open(menu, prompt)
			end
		elseif prompt.Name == "BarqueroPrompt" then
			local dock = prompt:GetAttribute("Muelle")
			boatDock = if type(dock) == "string" then dock else "Mercado"
			if not boatMenu then
				boatMenu = buildBoat()
			end
			open(boatMenu :: Menu, prompt)
		end
	end)

	local stock = ReplicatedStorage:WaitForChild(Mining.Shop.Folder, 30)
	if stock then
		stock.AttributeChanged:Connect(function()
			refresh(shopMenu)
		end)
	end
	GameState.Changed("PriceIndex"):Connect(function()
		refresh(shopMenu)
		refresh(boatMenu)
	end)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(function()
		refresh(shopMenu)
	end)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		refresh(shopMenu)
	end)

	-- Se cierran solas al alejarse.
	while true do
		task.wait(0.5)
		for _, menu in { shopMenu, boatMenu } do
			local prompt = menu and menu.prompt
			if menu and prompt and menu.window.Screen.Enabled then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local holder = prompt.Parent
				local spot: BasePart? = nil
				if holder and holder:IsA("BasePart") then
					spot = holder
				elseif holder and holder:IsA("Attachment") and holder.Parent and holder.Parent:IsA("BasePart") then
					spot = holder.Parent :: BasePart
				end
				if not (root and spot) or (root.Position - spot.Position).Magnitude > menu.maxDistance + 4 then
					close(menu)
				end
				menu.window.Fit()
			end
		end
	end
end

return MiningMenusController
