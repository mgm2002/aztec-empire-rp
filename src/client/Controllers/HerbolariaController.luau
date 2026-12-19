--!strict
-- HerbolariaController: ventana de la Herbolaria del mercado, con el estilo de
-- códice (UI/CodexMenu; Maxi: todos los menús del mercado con el GUI del branding).
--
-- [E] en el mostrador ("HerbolariaPrompt"): arriba las hierbas (semillas para
-- sembrar y venta de costales), abajo los remedios (comprar y beber).
-- Solo pide; HerbolariaService revisa todo.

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

local H = Config.Herbolaria
local Theme = CodexMenu.Theme
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team

local HerbolariaController = {
	Priority = 100,
}

local player = Players.LocalPlayer

local WIN_W, WIN_H = 800, 640

type Menu = {
	window: CodexMenu.Window,
	refreshers: { () -> () },
	prompt: ProximityPrompt?,
}

local menu: Menu? = nil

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

local function isCriminal(): boolean
	return player.Team ~= nil and player.Team.Name == CRIMINAL_TEAM
end

local function stockOf(key: string): number
	local folder = ReplicatedStorage:FindFirstChild(H.Folder)
	local value = folder and folder:GetAttribute(key)
	return if type(value) == "number" then value else 0
end

local function request(op: string, item: string?, n: number?)
	Remotes.Get("RequestAction"):FireServer("Herbolaria", { op = op, item = item, n = n })
end

local function cell(parent: Instance, from: number, to: number, text: string, color: Color3?): TextLabel
	local label = Codex.label({
		Position = UDim2.fromScale(from, 0),
		Size = UDim2.new(to - from, -4, 1, -6),
		Text = text,
		TextColor3 = color or Codex.INK,
		TextSize = 14,
		TextWrapped = true,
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

local function close()
	if menu then
		menu.window.Screen.Enabled = false
		menu.prompt = nil
	end
end

local function refresh()
	if menu and menu.window.Screen.Enabled then
		for _, fn in menu.refreshers do
			fn()
		end
	end
end

local function itemName(id: string): string
	local item = Config.Agriculture.ItemsById[id]
	return if item then Strings.Get(item.Name) else id
end

local function headerRow(parent: Instance, order: number, spans: { { number | string } })
	local header = CodexMenu.headings(parent, order, 22)
	for _, span in spans do
		local label = cell(header, span[1] :: number, span[2] :: number, Strings.Get(span[3] :: string), Theme.TextDim)
		label.Size = UDim2.new(label.Size.X.Scale, -4, 1, 0)
		label.TextSize = 12
	end
end

local function build(): Menu
	local self: Menu
	local win = CodexMenu.window("Herbolaria", Strings.Get("HERB_TITLE"), WIN_W, WIN_H, close)
	self = { window = win, refreshers = {}, prompt = nil } :: Menu
	CodexMenu.glyph(win, "Herbolaria", Strings.Get("HERB_SUB"))
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	---------------------------------------------------------------- hierbas
	CodexMenu.section(body, nextOrder(), Strings.Get("HERB_SECTION_HERBS"))
	headerRow(body, nextOrder(), {
		{ 0, 0.2, "HERB_COL_HERB" },
		{ 0.2, 0.34, "HERB_COL_PAYS" },
		{ 0.34, 0.46, "HERB_COL_STOCK" },
		{ 0.46, 0.56, "HERB_COL_HAVE" },
		{ 0.56, 1, "HERB_COL_ACTION" },
	})
	for _, herb in H.Herbs do
		local line = CodexMenu.row(body, nextOrder(), 44)
		CodexMenu.separator(line)
		cell(line, 0, 0.2, Strings.Get(herb.Name))
		local pays = CodexMenu.priceLabel(cell(line, 0.2, 0.34, "", Theme.Good))
		local stock = cell(line, 0.34, 0.46, "")
		local have = cell(line, 0.46, 0.56, "")
		local seedOne = CodexMenu.button(line, "", 0.56, 0.15, 28, function()
			request("semilla", herb.Seed, H.SeedAmounts[1])
		end)
		local seedMany = CodexMenu.button(line, Strings.Get("HERB_SEED_MANY", { n = H.SeedAmounts[2] }), 0.72, 0.09, 28, function()
			request("semilla", herb.Seed, H.SeedAmounts[2])
		end)
		local sell = CodexMenu.button(line, "", 0.82, 0.18, 28, function()
			request("vender", herb.Id)
		end)
		table.insert(self.refreshers, function()
			local sacks = stockOf("Hierba_" .. herb.Id)
			local mine = countOf(herb.Sack)
			local forbidden = isCriminal()
			pays.Text = CodexMenu.amount(price(herb.SackPrice))
			stock.Text = Strings.Get("GRANERO_STOCK", { sacks = sacks, cap = herb.CapSacks })
			stock.TextColor3 = if sacks >= herb.CapSacks * H.WarnFraction then Theme.Bad else Codex.INK
			have.Text = tostring(mine)
			seedOne.Text = Strings.Get("HERB_SEED_ONE", { price = price(herb.SeedPrice) })
			CodexMenu.setOn(seedOne, not forbidden)
			CodexMenu.setOn(seedMany, not forbidden)
			sell.Text = if sacks >= herb.CapSacks then Strings.Get("HERB_FULL_BUTTON") else Strings.Get("HERB_SELL", { count = mine })
			CodexMenu.setOn(sell, mine > 0 and sacks < herb.CapSacks and not forbidden)
		end)
	end
	local sellAllRow = CodexMenu.row(body, nextOrder(), 44)
	local sellAll = CodexMenu.button(sellAllRow, Strings.Get("HERB_SELL_ALL"), 0.3, 0.4, 32, function()
		request("vender", nil)
	end, Codex.SEAL_RED)
	sellAll.TextSize = 15
	table.insert(self.refreshers, function()
		local total = 0
		for _, herb in H.Herbs do
			total += countOf(herb.Sack)
		end
		CodexMenu.setOn(sellAll, total > 0 and not isCriminal(), Codex.SEAL_RED)
	end)

	---------------------------------------------------------------- remedios
	CodexMenu.section(body, nextOrder(), Strings.Get("HERB_SECTION_REMEDIES"))
	headerRow(body, nextOrder(), {
		{ 0, 0.34, "HERB_COL_REMEDY" },
		{ 0.34, 0.46, "HERB_COL_PRICE" },
		{ 0.46, 0.56, "HERB_COL_STOCK" },
		{ 0.56, 0.64, "HERB_COL_HAVE" },
		{ 0.64, 1, "HERB_COL_ACTION" },
	})
	for _, herb in H.Herbs do
		local remedy = herb.Remedy
		local line = CodexMenu.row(body, nextOrder(), 52)
		CodexMenu.separator(line)
		local name = cell(line, 0, 0.34, Strings.Get(remedy.Name) .. "\n" .. Strings.Get(remedy.Effect))
		name.TextSize = 13
		local priceLabel = CodexMenu.priceLabel(cell(line, 0.34, 0.46, "", Theme.Good))
		local stock = cell(line, 0.46, 0.56, "")
		local have = cell(line, 0.56, 0.64, "")
		local buyOne = CodexMenu.button(line, Strings.Get("HERB_BUY"), 0.64, 0.12, 28, function()
			request("remedio", remedy.Id, H.RemedyAmounts[1])
		end)
		local buyMany = CodexMenu.button(line, Strings.Get("HERB_BUY_MANY", { n = H.RemedyAmounts[2] }), 0.77, 0.09, 28, function()
			request("remedio", remedy.Id, H.RemedyAmounts[2])
		end)
		local drink = CodexMenu.button(line, Strings.Get("HERB_DRINK"), 0.87, 0.13, 28, function()
			request("beber", remedy.Id)
		end)
		table.insert(self.refreshers, function()
			local available = stockOf("Remedio_" .. remedy.Id)
			local mine = countOf(remedy.Id)
			local forbidden = isCriminal()
			priceLabel.Text = CodexMenu.amount(price(remedy.Price))
			stock.Text = Strings.Get("GRANERO_STOCK", { sacks = available, cap = remedy.Cap })
			have.Text = tostring(mine)
			CodexMenu.setOn(buyOne, available >= H.RemedyAmounts[1] and not forbidden)
			CodexMenu.setOn(buyMany, available >= H.RemedyAmounts[2] and not forbidden)
			CodexMenu.setOn(drink, mine > 0)
		end)
	end

	local warn = note(body, nextOrder(), 24)
	warn.TextColor3 = Theme.Bad
	warn.TextSize = 13
	local help = note(body, nextOrder(), 86)
	help.Text = Strings.Get("HERB_HELP")
	table.insert(self.refreshers, function()
		if not H.Enabled then
			warn.Text = Strings.Get("HERB_COMING_SOON")
		elseif isCriminal() then
			warn.Text = Strings.Get("HERB_CRIMINAL")
		else
			warn.Text = ""
		end
	end)
	return self
end

function HerbolariaController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "HerbolariaPrompt" then
			return
		end
		if not menu then
			menu = build()
		end
		local current = menu :: Menu
		if current.window.Screen.Enabled then
			close()
			return
		end
		current.prompt = prompt
		current.window.Fit()
		current.window.Recenter()
		current.window.Screen.Enabled = true
		refresh()
	end)

	local stock = ReplicatedStorage:WaitForChild(H.Folder, 30)
	if stock then
		stock.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetPropertyChangedSignal("Team"):Connect(refresh)

	-- Se cierra sola al alejarse.
	while true do
		task.wait(0.5)
		local current = menu
		local prompt = current and current.prompt
		if current and prompt and current.window.Screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local holder = prompt.Parent
			local spot: BasePart? = nil
			if holder and holder:IsA("BasePart") then
				spot = holder
			elseif holder and holder:IsA("Attachment") and holder.Parent and holder.Parent:IsA("BasePart") then
				spot = holder.Parent :: BasePart
			end
			if not (root and spot) or (root.Position - spot.Position).Magnitude > H.MaxDistance + 4 then
				close()
			end
			current.window.Fit()
		end
	end
end

return HerbolariaController
