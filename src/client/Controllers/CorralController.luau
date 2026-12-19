--!strict
-- CorralController: ventana del Corral del mercado (se abre con su [E]).
--
-- Estilo de códice con fondo de amate (Maxi 15-dic: todos los menús del
-- mercado con el GUI de la marca; UI/CodexMenu). Muestra tus animales en casa
-- (cupo y cómo van), las crías que vende el Corral (sin límite), lo que paga
-- por la carne con sus existencias y el botón para vender toda tu carne.
--
-- Solo pide; el servidor (LivestockService) revisa distancia, cacao, cupo y espacio.

local HttpService = game:GetService("HttpService")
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

local Theme = CodexMenu.Theme
local L = Config.Livestock
local Agriculture = Config.Agriculture

local CorralController = {}

local WIDTH, HEIGHT = 680, 620
local COLUMNS = { 0.0, 0.2, 0.34, 0.5, 0.64, 1.0 } -- animal, cría, paga la carne, existencias, comprar

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local refreshers: { () -> () } = {}
local openPrompt: ProximityPrompt? = nil

local function price(base: number): number
	return math.ceil(base * (GameState.Get("PriceIndex") or 1))
end

local function stock(id: string): number
	local folder = ReplicatedStorage:FindFirstChild(L.Folder)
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

-- Lo que el servidor publica de tus animales: { cap = número, list = { { s = Id, st = estado } } }.
local function readHome(): (number, { { s: string, st: string } })
	local text = player:GetAttribute(L.PlayerAttribute)
	if type(text) ~= "string" or text == "" then
		return 0, {}
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" then
		return 0, {}
	end
	local cap = if type(data.cap) == "number" then data.cap else 0
	local list = if type(data.list) == "table" then data.list else {}
	return cap, list
end

local function request(op: string, item: string?, amount: number?)
	Remotes.Get("RequestAction"):FireServer("Corral", { op = op, item = item, n = amount })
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

local function isCriminal(): boolean
	local team = player.Team
	return team ~= nil and team.Name == Config.Roles.ById.Criminal.Team
end

local function build(): ScreenGui
	local win = CodexMenu.window("Corral", Strings.Get("CORRAL_TITLE"), WIDTH, HEIGHT, close)
	window = win
	CodexMenu.glyph(win, "Corral", Strings.Get("CORRAL_SUB"))
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 4)
	table.clear(refreshers)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- Tus animales ----------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("CORRAL_HOME_TITLE"))
	local homeCard = CodexMenu.card(body, nextOrder(), 74)
	local homeText = textBlock(homeCard, "", 13)
	table.insert(refreshers, function()
		local cap, list = readHome()
		if isCriminal() then
			homeText.Text = Strings.Get("CORRAL_ROLE")
			homeText.TextColor3 = Theme.Bad
			return
		end
		if cap == 0 then
			homeText.Text = Strings.Get("CORRAL_HOME_NONE")
			homeText.TextColor3 = Theme.TextDim
			return
		end
		local parts = {}
		for _, species in L.Species do
			local counts: { [string]: number } = { hungry = 0, growing = 0, ready = 0 }
			for _, entry in list do
				if entry.s == species.Id and counts[entry.st] ~= nil then
					counts[entry.st] += 1
				end
			end
			for _, state in { "hungry", "growing", "ready" } do
				if counts[state] > 0 then
					table.insert(
						parts,
						Strings.Get("CORRAL_HOME_STATE", {
							count = counts[state],
							animal = string.lower(Strings.Get(species.Name)),
							state = Strings.Get("CORRAL_STATE_" .. string.upper(state)),
						})
					)
				end
			end
		end
		local line = Strings.Get("CORRAL_HOME_LINE", { count = #list, cap = cap })
		if #parts > 0 then
			line ..= "\n" .. table.concat(parts, " · ")
		end
		homeText.Text = line
		homeText.TextColor3 = Codex.INK
	end)

	-- Comprar crías y precios de la carne -----------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("CORRAL_TABLE_TITLE"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	for index, key in { "CORRAL_COL_ANIMAL", "CORRAL_COL_YOUNG", "CORRAL_COL_PAYS", "CORRAL_COL_STOCK", "CORRAL_COL_BUY" } do
		cell(header, index, Strings.Get(key), Theme.TextDim).TextSize = 12
	end
	for _, species in L.Species do
		local line = CodexMenu.row(body, nextOrder(), 40)
		CodexMenu.separator(line)
		local nameLabel = cell(line, 1, Strings.Get(species.Name))
		nameLabel.TextSize = 15
		nameLabel.Size = UDim2.new(COLUMNS[2], -4, 1, -6)
		local youngLabel = CodexMenu.priceLabel(cell(line, 2, "", Theme.Good))
		local paysLabel = CodexMenu.priceLabel(cell(line, 3, "", Theme.Good))
		local stockLabel = cell(line, 4, "")
		for _, label in { youngLabel, paysLabel, stockLabel } do
			label.Size = UDim2.new(label.Size.X.Scale, label.Size.X.Offset, 1, -6)
		end
		local buttons: { TextButton } = {}
		for index, amount in L.BuyAmounts do
			local hit = CodexMenu.button(
				line,
				Strings.Get("CORRAL_BUY_COUNT", { count = amount }),
				0.66 + (index - 1) * 0.17,
				0.16,
				26,
				function()
					request("comprar", species.Id, amount)
				end
			)
			hit.Position = UDim2.new(hit.Position.X.Scale, 0, 0.5, -3)
			table.insert(buttons, hit)
		end
		table.insert(refreshers, function()
			local have = stock(species.Id)
			local full = have >= species.Cap * L.WarnFraction
			youngLabel.Text = CodexMenu.amount(price(species.ChickPrice))
			paysLabel.Text = CodexMenu.amount(price(species.Pays))
			stockLabel.Text = Strings.Get("CORRAL_STOCK", { stock = have, cap = species.Cap })
			stockLabel.TextColor3 = if full then Theme.Bad else Codex.INK
			local cap, list = readHome()
			local open = not isCriminal() and cap - #list > 0
			for _, hit in buttons do
				CodexMenu.setOn(hit, open)
			end
		end)
	end

	-- Vender carne ------------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("CORRAL_SELL_TITLE"))
	local sellCard = CodexMenu.card(body, nextOrder(), 64)
	local sellText = textBlock(sellCard, "", 14)
	sellText.Size = UDim2.new(0.62, -10, 1, 0)
	local sellButton = CodexMenu.button(sellCard, Strings.Get("CORRAL_SELL_ALL"), 0.64, 0.34, 40, function()
		request("vender")
	end)
	table.insert(refreshers, function()
		local parts = {}
		local total, count = 0, 0
		for _, species in L.Species do
			local have = countOf(species.Meat)
			if have > 0 then
				local item = Agriculture.ItemsById[species.Meat]
				table.insert(parts, `{have} {string.lower(Strings.Get(item.Name))}`)
				count += have
				total += price(species.Pays) * have
			end
		end
		if isCriminal() then
			sellText.Text = Strings.Get("CORRAL_ROLE")
			sellText.TextColor3 = Theme.Bad
			CodexMenu.setOn(sellButton, false)
		elseif count == 0 then
			sellText.Text = Strings.Get("CORRAL_SELL_NONE")
			sellText.TextColor3 = Theme.TextDim
			CodexMenu.setOn(sellButton, false)
		else
			sellText.Text = Strings.Get("CORRAL_SELL_HAVE", { list = table.concat(parts, ", "), price = total })
			sellText.TextColor3 = Codex.INK
			CodexMenu.setOn(sellButton, true)
		end
	end)

	local note = CodexMenu.row(body, nextOrder(), 96)
	Codex.label({
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 1, -6),
		Text = Strings.Get("CORRAL_HELP", { minutes = math.floor(L.GrowSeconds / 60) }),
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

function CorralController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "CorralPrompt" then
			return
		end
		if gui and gui.Enabled then
			close()
		else
			open(prompt)
		end
	end)

	local folder = ReplicatedStorage:WaitForChild(L.Folder, 30)
	if folder then
		folder.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetAttributeChangedSignal(L.PlayerAttribute):Connect(refresh)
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
				or (root.Position - spot.Position).Magnitude > L.MaxDistance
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

return CorralController
