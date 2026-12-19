--!strict
-- PescaderiaController: ventana de la Pescadería (se abre con su [E]).
--
-- Estilo de códice con fondo de amate (Maxi 15-dic: todos los menús del
-- mercado con el GUI de la marca; UI/CodexMenu). Muestra todo a la vista:
-- lo que pagan y cobran por cada pescado, las existencias con su tope, el
-- botón de vender todo tu pescado y el permiso de pesca cuando la ley
-- "La pesca es libre" está apagada.
--
-- Solo pide; el servidor (PescaderiaService) revisa distancia, cacao y espacio.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local LawState = require(Shared.LawState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local Theme = CodexMenu.Theme
local Fishing = Config.Fishing
local Market = Fishing.Market
local Agriculture = Config.Agriculture

local PescaderiaController = {}

local WIDTH, HEIGHT = 640, 600
local COLUMNS = { 0.0, 0.26, 0.4, 0.54, 0.72 } -- pescado, pagamos, vendemos, existencias, comprar

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local refreshers: { () -> () } = {}
local openPrompt: ProximityPrompt? = nil

local function price(base: number): number
	return math.ceil(base * (GameState.Get("PriceIndex") or 1))
end

local function stock(id: string): number
	local folder = ReplicatedStorage:FindFirstChild("Pescaderia")
	local value = folder and folder:GetAttribute(id)
	return if type(value) == "number" then value else 0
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

local function request(op: string, item: string?, amount: number?)
	Remotes.Get("RequestAction"):FireServer("Pescaderia", { op = op, item = item, n = amount })
end

local function cell(parent: Instance, column: number, text: string, color: Color3?): TextLabel
	local x0 = COLUMNS[column]
	local x1 = COLUMNS[column + 1] or 1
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

local function textBlock(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local label = Codex.label({
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Text = text,
		TextColor3 = color or Codex.INK,
		TextSize = size,
		TextWrapped = true,
		ZIndex = 3,
	})
	label.Parent = parent
	return label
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

local function isPeasant(): boolean
	local team = player.Team
	return team == nil or team.Name == Config.Roles.ById.Peasant.Team
end

local function isCriminal(): boolean
	local team = player.Team
	return team ~= nil and team.Name == Config.Roles.ById.Criminal.Team
end

-- El Emperador no necesita permiso de pesca (el cacao del permiso sería suyo).
local function isEmperor(): boolean
	local team = player.Team
	return team ~= nil and team.Name == Config.Roles.ById.Emperor.Team
end

local function build(): ScreenGui
	local win = CodexMenu.window("Pescaderia", Strings.Get("FISH_MARKET_TITLE"), WIDTH, HEIGHT, close)
	window = win
	CodexMenu.glyph(win, "Pescaderia", Strings.Get("FISH_MARKET_SUB"))
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 4)
	table.clear(refreshers)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- Vender ----------------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("FISH_MARKET_SELL_TITLE"))
	local sellCard = CodexMenu.card(body, nextOrder(), 64)
	local sellText = textBlock(sellCard, "", 14)
	sellText.Size = UDim2.new(0.62, -10, 1, 0)
	local sellButton = CodexMenu.button(sellCard, Strings.Get("FISH_MARKET_SELL_ALL"), 0.64, 0.34, 40, function()
		request("vender")
	end)
	table.insert(refreshers, function()
		local parts = {}
		local total, count = 0, 0
		for _, fish in Market.Fish do
			local have = countOf(fish.Id)
			if have > 0 then
				local item = Agriculture.ItemsById[fish.Id]
				table.insert(parts, `{have} {string.lower(Strings.Get(item.Name))}`)
				count += have
				total += price(fish.Pays) * have
			end
		end
		if isPeasant() then
			sellText.Text = Strings.Get("FISH_MARKET_PEASANT")
			sellText.TextColor3 = Theme.Bad
			CodexMenu.setOn(sellButton, false)
		elseif isCriminal() then
			sellText.Text = Strings.Get("FISH_MARKET_ROLE")
			sellText.TextColor3 = Theme.Bad
			CodexMenu.setOn(sellButton, false)
		elseif count == 0 then
			sellText.Text = Strings.Get("FISH_MARKET_NONE_LINE")
			sellText.TextColor3 = Theme.TextDim
			CodexMenu.setOn(sellButton, false)
		else
			sellText.Text = Strings.Get("FISH_MARKET_HAVE_LINE", { list = table.concat(parts, ", "), price = total })
			sellText.TextColor3 = Codex.INK
			CodexMenu.setOn(sellButton, true)
		end
	end)

	-- Precios y existencias -------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("FISH_MARKET_TABLE_TITLE"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	for index, key in { "FISH_COL_FISH", "FISH_COL_PAYS", "FISH_COL_SELLS", "FISH_COL_STOCK", "FISH_COL_BUY" } do
		cell(header, index, Strings.Get(key), Theme.TextDim).TextSize = 12
	end
	for _, fish in Market.Fish do
		local item = Agriculture.ItemsById[fish.Id]
		local line = CodexMenu.row(body, nextOrder(), 40)
		CodexMenu.separator(line)
		local nameLabel = cell(line, 1, Strings.Get(item.Name))
		nameLabel.TextSize = 15
		nameLabel.Size = UDim2.new(COLUMNS[2], -4, 1, -6)
		local paysLabel = CodexMenu.priceLabel(cell(line, 2, "", Theme.Good))
		local sellsLabel = CodexMenu.priceLabel(cell(line, 3, ""))
		local stockLabel = cell(line, 4, "")
		for _, label in { paysLabel, sellsLabel, stockLabel } do
			label.Size = UDim2.new(label.Size.X.Scale, label.Size.X.Offset, 1, -6)
		end
		local buttons: { [number]: TextButton } = {}
		for index, amount in Market.BuyAmounts do
			local hit = CodexMenu.button(
				line,
				Strings.Get("FISH_BUY_COUNT", { count = amount }),
				0.72 + (index - 1) * 0.14,
				0.13,
				26,
				function()
					request("comprar", fish.Id, amount)
				end
			)
			hit.Position = UDim2.new(hit.Position.X.Scale, 0, 0.5, -3)
			buttons[amount] = hit
		end
		table.insert(refreshers, function()
			local have = stock(fish.Id)
			local full = have >= fish.Cap * Market.WarnFraction
			paysLabel.Text = CodexMenu.amount(price(fish.Pays))
			sellsLabel.Text = CodexMenu.amount(price(fish.Sells))
			stockLabel.Text = Strings.Get("FISH_STOCK", { stock = have, cap = fish.Cap })
			stockLabel.TextColor3 = if full then Theme.Bad else Codex.INK
			for amount, hit in buttons do
				CodexMenu.setOn(hit, have >= amount)
			end
		end)
	end

	-- Permiso de pesca ------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("FISH_PERMIT_TITLE"))
	local permitCard = CodexMenu.card(body, nextOrder(), 64)
	local permitText = textBlock(permitCard, "", 13)
	permitText.Size = UDim2.new(0.62, -10, 1, 0)
	local permitButton = CodexMenu.button(permitCard, "", 0.64, 0.34, 40, function()
		request("permiso")
	end)
	table.insert(refreshers, function()
		local permitPrice = price(Market.PermitPrice)
		if LawState.IsOn("FreeFishing") then
			permitText.Text = Strings.Get("FISH_PERMIT_FREE_LINE")
			permitButton.Visible = false
			permitText.Size = UDim2.new(1, -20, 1, 0)
		else
			permitButton.Visible = true
			permitText.Size = UDim2.new(0.62, -10, 1, 0)
			permitText.Text = Strings.Get("FISH_PERMIT_LINE", { price = permitPrice })
			local mine = player:GetAttribute("PermisoPesca") == true or isEmperor()
			permitButton.Text = if mine
				then Strings.Get("FISH_PERMIT_HAVE_BUTTON")
				else Strings.Get("FISH_PERMIT_BUY", { price = permitPrice })
			CodexMenu.setOn(permitButton, not mine)
		end
	end)

	local note = CodexMenu.row(body, nextOrder(), 70)
	Codex.label({
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 1, -6),
		Text = Strings.Get("FISH_MARKET_HELP", { range = Fishing.CastRange }),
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

function PescaderiaController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "PescaderiaPrompt" then
			return
		end
		if gui and gui.Enabled then
			close()
		else
			open(prompt)
		end
	end)

	local folder = ReplicatedStorage:WaitForChild("Pescaderia", 30)
	if folder then
		folder.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	LawState.Changed("FreeFishing"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetAttributeChangedSignal("PermisoPesca"):Connect(refresh)
	player:GetPropertyChangedSignal("Team"):Connect(refresh)

	-- Se cierra sola al alejarse del mostrador.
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
				or (root.Position - spot.Position).Magnitude > Market.MaxDistance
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

return PescaderiaController
