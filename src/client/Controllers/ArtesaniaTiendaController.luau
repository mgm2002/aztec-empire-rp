--!strict
-- ArtesaniaTiendaController: ventanas de Cerámica, Textiles, Copal y Plumería
-- (Maxi, 17-dic; Config.Crafts), con el estilo de códice del mercado
-- (UI/CodexMenu: todos los menús del mercado con el GUI del branding).
--
-- [E] en el mostrador ("ArtesaniaTienda", atributo Tienda = Id de la tienda):
-- una fila por objeto con lo que paga el local, lo que cobra, existencias,
-- cuántos traes y los botones Vender / Comprar / x5. Una sola función arma
-- las cuatro tiendas a partir de Config.Crafts.Shops.
--
-- Solo pide (RequestAction "Artesania"); ArtesaniaService revisa todo.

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

local Crafts = Config.Crafts
local Agriculture = Config.Agriculture
local Theme = CodexMenu.Theme

local ArtesaniaTiendaController = {}

local player = Players.LocalPlayer

local WIN_W = 880
-- Columnas (fracción del ancho): objeto, paga, cobra, existencias, tienes; los botones van aparte.
local COLUMNS = { 0.0, 0.2, 0.32, 0.44, 0.58, 0.65 }
local BUTTONS = { sell = 0.65, buy = 0.79, batch = 0.9 }

type Menu = {
	window: CodexMenu.Window,
	refreshers: { () -> () },
	prompt: ProximityPrompt?,
}

local menus: { [string]: Menu } = {}
local current: Menu? = nil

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
	local team = player.Team
	return team ~= nil and team.Name == Config.Roles.ById.Criminal.Team
end

local function request(shopId: string, op: string, item: string, n: number?)
	Remotes.Get("RequestAction"):FireServer("Artesania", { op = op, shop = shopId, item = item, n = n })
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
	if current then
		current.window.Screen.Enabled = false
		current.prompt = nil
		current = nil
	end
end

local function refresh()
	if current and current.window.Screen.Enabled then
		for _, fn in current.refreshers do
			fn()
		end
	end
end

local function build(shop: any): Menu
	local rows = #shop.Entries
	local win = CodexMenu.window("Artesania_" .. shop.Id, Strings.Get(shop.Title), WIN_W, 300 + rows * 44, close)
	local self: Menu = { window = win, refreshers = {}, prompt = nil }
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("CRAFT_SECTION_" .. string.upper(shop.Id)))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	local headings = { "CRAFT_COL_ITEM", "CRAFT_COL_PAYS", "CRAFT_COL_COSTS", "CRAFT_COL_STOCK", "CRAFT_COL_HAVE" }
	for index, key in headings do
		cell(header, COLUMNS[index], COLUMNS[index + 1], Strings.Get(key), Theme.TextDim).TextSize = 12
	end

	local folderName = Crafts.Folder
	for _, entry in shop.Entries do
		local item = Agriculture.ItemsById[entry.Id]
		if not item then
			continue
		end
		local bundle = entry.Bundle or 1
		local line = CodexMenu.row(body, nextOrder(), 44)
		CodexMenu.separator(line)
		cell(line, COLUMNS[1], COLUMNS[2], Strings.Get(item.Name))
		local paysLabel = cell(line, COLUMNS[2], COLUMNS[3], "", Theme.Good)
		local costsLabel = cell(line, COLUMNS[3], COLUMNS[4], "", Theme.Bad)
		local stockLabel = cell(line, COLUMNS[4], COLUMNS[5], "")
		local haveLabel = cell(line, COLUMNS[5], COLUMNS[6], "")

		local sellButton: TextButton? = nil
		local buyButton: TextButton? = nil
		local batchButton: TextButton? = nil
		if entry.Buy then
			sellButton = CodexMenu.button(line, "", BUTTONS.sell, 0.13, 28, function()
				request(shop.Id, "vender", entry.Id)
			end)
		end
		if entry.Sell then
			buyButton = CodexMenu.button(line, Strings.Get("CRAFT_BUY"), BUTTONS.buy, 0.1, 28, function()
				request(shop.Id, "comprar", entry.Id, 1)
			end)
			batchButton = CodexMenu.button(line, `x{Crafts.BuyBatch}`, BUTTONS.batch, 0.1, 28, function()
				request(shop.Id, "comprar", entry.Id, Crafts.BuyBatch)
			end)
		end

		table.insert(self.refreshers, function()
			local stockFolder = ReplicatedStorage:FindFirstChild(folderName)
			local amount = stockFolder and stockFolder:GetAttribute(shop.Id .. "_" .. entry.Id)
			local value = if type(amount) == "number" then amount else 0
			local have = countOf(entry.Id)
			local blocked = isCriminal()
			paysLabel.Text = if entry.Buy
				then (if bundle > 1
					then Strings.Get("CRAFT_PAYS_BUNDLE", { amount = price(entry.Buy), n = bundle })
					else Strings.Get("GRANERO_CACAO", { amount = price(entry.Buy) }))
				else "-"
			costsLabel.Text = if entry.Sell then Strings.Get("GRANERO_CACAO", { amount = price(entry.Sell) }) else "-"
			if entry.Cap then
				stockLabel.Text = Strings.Get("GRANERO_STOCK", { sacks = value, cap = entry.Cap })
				stockLabel.TextColor3 = if entry.Buy and value >= entry.Cap * Crafts.WarnFraction then Theme.Bad else Codex.INK
			else
				stockLabel.Text = Strings.Get("CRAFT_UNLIMITED")
				stockLabel.TextColor3 = Codex.INK
			end
			haveLabel.Text = tostring(have)
			if sellButton then
				local full = entry.Cap ~= nil and value >= entry.Cap
				sellButton.Text = if full then Strings.Get("CRAFT_FULL_BUTTON") else Strings.Get("CRAFT_SELL", { count = have })
				CodexMenu.setOn(sellButton, have >= bundle and not full and not blocked)
			end
			if buyButton and batchButton then
				local available = entry.Cap == nil or value >= 1
				CodexMenu.setOn(buyButton, available and not blocked)
				CodexMenu.setOn(batchButton, (entry.Cap == nil or value >= Crafts.BuyBatch) and not blocked)
			end
		end)
	end

	local warn = note(body, nextOrder(), 24)
	warn.TextColor3 = Theme.Bad
	warn.TextSize = 13
	local help = note(body, nextOrder(), 80)
	help.Text = Strings.Get("CRAFT_HELP_" .. string.upper(shop.Id))
	table.insert(self.refreshers, function()
		if not Crafts.Enabled then
			warn.Text = Strings.Get("CRAFT_COMING_SOON")
		elseif isCriminal() then
			warn.Text = Strings.Get("CRAFT_CRIMINAL")
		else
			warn.Text = ""
		end
	end)
	return self
end

function ArtesaniaTiendaController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "ArtesaniaTienda" then
			return
		end
		local shopId = prompt:GetAttribute("Tienda")
		local shop = if type(shopId) == "string" then Crafts.ShopsById[shopId] else nil
		if not shop then
			return
		end
		local menu = menus[shop.Id]
		if not menu then
			menu = build(shop)
			menus[shop.Id] = menu
		end
		local open = menu :: Menu
		if open.window.Screen.Enabled then
			close()
			return
		end
		close()
		current = open
		open.prompt = prompt
		open.window.Fit()
		open.window.Recenter()
		open.window.Screen.Enabled = true
		refresh()
	end)

	local stock = ReplicatedStorage:WaitForChild(Crafts.Folder, 30)
	if stock then
		stock.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetPropertyChangedSignal("Team"):Connect(refresh)

	-- Se cierra sola al alejarse.
	while true do
		task.wait(0.5)
		local menu = current
		local prompt = menu and menu.prompt
		if menu and prompt and menu.window.Screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local holder = prompt.Parent
			if holder and holder:IsA("Attachment") then
				holder = holder.Parent
			end
			if not (root and holder and holder:IsA("BasePart")) or (root.Position - holder.Position).Magnitude > Crafts.MaxDistance + 4 then
				close()
			else
				menu.window.Fit()
			end
		end
	end
end

return ArtesaniaTiendaController
