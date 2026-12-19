--!strict
-- GraneroController: ventana del Granero (se abre con su [E]).
--
-- Muestra todo a la vista (Max): por cultivo cuánto tarda, cuánto cuesta la
-- semilla, cuánto pagan por el costal, la ganancia por hora de un sembrío y
-- las existencias del Granero. Botones para comprar semillas y comida, y
-- para vender los costales que traes.
--
-- Estilo de códice (Max, 15-dic: todos los menús del mercado con el GUI del
-- branding y fondo de amate): marco de piedra con plumas, hoja de amate,
-- título con greca roja, tinta y botones de sello (UI/CodexMenu). Sale al
-- centro, se mueve arrastrando el título y abajo dice tu cacao.
--
-- Solo pide; el servidor (GraneroService) revisa cacao, espacio y distancia.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)
local Kit = require(script.Parent.Parent.UI.Kit)

local make = Kit.make
local Theme = CodexMenu.Theme
local Agriculture = Config.Agriculture

local GraneroController = {}

local WIDTH, HEIGHT = 780, 600
local COLUMNS = { 0.0, 0.17, 0.27, 0.37, 0.48, 0.62, 0.76 } -- inicio de cada columna (fracción)

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local refreshers: { () -> () } = {}
local openPrompt: ProximityPrompt? = nil

local function price(base: number): number
	return math.ceil(base * (GameState.Get("PriceIndex") or 1))
end

local function request(op: string, item: string, amount: number)
	Remotes.Get("RequestAction"):FireServer("Granero", { op = op, item = item, n = amount })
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
	local win = CodexMenu.window("Granero", Strings.Get("GRANERO_TITLE"), WIDTH, HEIGHT, close)
	window = win
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)

	table.clear(refreshers)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- Encargado ----------------------------------------------------------
	local jobCard = CodexMenu.card(body, nextOrder(), 50)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 6),
		Parent = jobCard,
	})
	local jobLabel = Codex.label({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
	})
	jobLabel.Parent = jobCard
	local leaveButton = CodexMenu.button(jobCard, Strings.Get("GRANERO_JOB_LEAVE"), 0.76, 0.24, 30, function()
		Remotes.Get("RequestAction"):FireServer("Granero", { op = "dejar" })
	end, Codex.SEAL_RED)
	table.insert(refreshers, function()
		local mine = player:GetAttribute("EncargadoGranero") == true
		leaveButton.Visible = mine
		jobLabel.Size = if mine then UDim2.fromScale(0.74, 1) else UDim2.fromScale(1, 1)
		local job = Agriculture.Granero.Encargado
		local name = GameState.Get("GraneroEncargado") or ""
		if name ~= "" then
			local raw = 0
			for _, crop in Agriculture.Crops do
				raw += GameState.Get("GraneroCrudo" .. crop.Id) or 0
			end
			jobLabel.Text = Strings.Get("GRANERO_JOB_LINE", { name = name, raw = raw })
			jobLabel.TextColor3 = Codex.INK
		else
			jobLabel.Text = Strings.Get("GRANERO_NO_JOB_LINE", {
				auto = Agriculture.Granero.AutoSacksPerMinute,
				pay = job.PayPerSack,
				percent = math.floor(job.Commission * 100 + 0.5),
			})
			jobLabel.TextColor3 = Theme.TextDim
		end
	end)

	-- Cultivos -----------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("GRANERO_CROPS"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	for index, key in { "GRANERO_COL_CROP", "GRANERO_COL_TIME", "GRANERO_COL_SEED", "GRANERO_COL_SACK", "GRANERO_COL_HOUR", "GRANERO_COL_STOCK", "GRANERO_COL_BUY" } do
		cell(header, index, Strings.Get(key), Theme.TextDim).TextSize = 12
	end

	for _, crop in Agriculture.Crops do
		local line = CodexMenu.row(body, nextOrder(), 30)
		cell(line, 1, Strings.Get(crop.Name)).TextSize = 15
		cell(line, 2, Strings.Get("GRANERO_SECONDS", { seconds = crop.GrowSeconds }))
		local seedLabel = CodexMenu.priceLabel(cell(line, 3, ""))
		local sackLabel = CodexMenu.priceLabel(cell(line, 4, "", Theme.Good))
		local hourLabel = cell(line, 5, "", Theme.Good)
		local stockLabel = cell(line, 6, "")
		CodexMenu.button(line, Strings.Get("GRANERO_BUY_SEED", { count = 1 }), 0.76, 0.08, 24, function()
			request("comprar", crop.Seed, 1)
		end)
		CodexMenu.button(line, Strings.Get("GRANERO_BUY_SEED", { count = 5 }), 0.84, 0.08, 24, function()
			request("comprar", crop.Seed, 5)
		end)
		-- Renglón de vender, con el separador de registro abajo.
		local sellLine = CodexMenu.row(body, nextOrder(), 38)
		CodexMenu.separator(sellLine)
		local warnLabel = cell(sellLine, 1, "", Theme.Bad)
		warnLabel.Size = UDim2.new(0.74, 0, 1, -6)
		warnLabel.TextSize = 13
		local sellButton = CodexMenu.button(sellLine, "", 0.76, 0.24, 24, function()
			request("vender", crop.Sack, countOf(crop.Sack))
		end)
		sellButton.Position = UDim2.new(0.76, 0, 0.5, -3) -- encima del separador

		table.insert(refreshers, function()
			local seed = price(crop.SeedPrice)
			local sack = price(crop.SackPrice)
			local tax = GameState.Get("Tax") or 0
			local net = sack - math.floor(sack * tax)
			local perHour = math.floor((net - seed) * 3600 / crop.GrowSeconds)
			-- Existencias = costales sin moler + comida molida (en costales).
			local stock = GameState.Get("Granero" .. crop.Id) or 0
			local total = (GameState.Get("GraneroCrudo" .. crop.Id) or 0) + stock / crop.Portions
			local sacks = math.floor(total)
			local full = total >= crop.CapSacks * Agriculture.Granero.WarnFraction
			seedLabel.Text = CodexMenu.amount(seed)
			sackLabel.Text = CodexMenu.amount(sack)
			hourLabel.Text = Strings.Get("GRANERO_PER_HOUR", { amount = perHour })
			stockLabel.Text = Strings.Get("GRANERO_STOCK", { sacks = sacks, cap = crop.CapSacks })
			stockLabel.TextColor3 = if full then Theme.Bad else Codex.INK
			warnLabel.Text = if full then Strings.Get("GRANERO_TOO_MUCH", { much = Strings.Get(crop.Much) }) else ""
			local have = countOf(crop.Sack)
			sellButton.Text = Strings.Get("GRANERO_SELL", { count = have, crop = Strings.Get(crop.Name) })
			CodexMenu.setOn(sellButton, have > 0)
		end)
	end

	-- Comida -------------------------------------------------------------
	CodexMenu.section(body, nextOrder(), Strings.Get("GRANERO_FOOD"))
	for _, crop in Agriculture.Crops do
		local item = Agriculture.ItemsById[crop.Food]
		local line = CodexMenu.row(body, nextOrder(), 38)
		CodexMenu.separator(line)
		local label = cell(line, 1, "")
		label.Size = UDim2.new(0.74, 0, 1, -6)
		local buy1 = CodexMenu.button(line, Strings.Get("GRANERO_BUY_COUNT", { count = 1 }), 0.76, 0.12, 24, function()
			request("comprar", crop.Food, 1)
		end)
		local buy5 = CodexMenu.button(line, Strings.Get("GRANERO_BUY_COUNT", { count = 5 }), 0.88, 0.12, 24, function()
			request("comprar", crop.Food, 5)
		end)
		buy1.Position = UDim2.new(0.76, 0, 0.5, -3)
		buy5.Position = UDim2.new(0.88, 0, 0.5, -3)
		table.insert(refreshers, function()
			local stock = GameState.Get("Granero" .. crop.Id) or 0
			label.Text = Strings.Get("GRANERO_FOOD_LINE", {
				item = Strings.Get(item.Name),
				price = price(crop.PortionPrice),
				hunger = item.Hunger or 0,
				stock = stock,
			})
			CodexMenu.setOn(buy1, stock >= 1)
			CodexMenu.setOn(buy5, stock >= 5)
		end)
	end

	local note = CodexMenu.row(body, nextOrder(), 56)
	Codex.label({
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 1, -6),
		Text = Strings.Get("GRANERO_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	}).Parent = note

	return win.Screen
end

local function fit()
	if window then
		window.Fit()
	end
end

local function open(prompt: ProximityPrompt)
	if not gui then
		gui = build()
	end
	openPrompt = prompt
	fit()
	if window then
		window.Recenter() -- siempre sale en el centro, aunque la hayas movido antes
	end
	;(gui :: ScreenGui).Enabled = true
	refresh()
end

-- Avisos del metate: el encargado solo ve "Moler un costal" y los demás
-- solo "Ser encargado" (el cambio de Enabled es solo en este cliente; el
-- servidor igual revisa quién es el encargado).
local metatePrompts: { ProximityPrompt } = {}

local function applyMetatePrompts()
	local mine = player:GetAttribute("EncargadoGranero") == true
	for _, prompt in metatePrompts do
		local want = if prompt.Name == "MolerPrompt" then mine else not mine
		if prompt.Enabled ~= want then
			prompt.Enabled = want
		end
	end
end

local function watchMetatePrompt(instance: Instance)
	if instance:IsA("ProximityPrompt") and (instance.Name == "MolerPrompt" or instance.Name == "PuestoPrompt") then
		table.insert(metatePrompts, instance)
		instance:GetPropertyChangedSignal("Enabled"):Connect(applyMetatePrompts)
		instance.Destroying:Connect(function()
			local index = table.find(metatePrompts, instance)
			if index then
				table.remove(metatePrompts, index)
			end
		end)
		applyMetatePrompts()
	end
end

function GraneroController.Start()
	local granero = Workspace:FindFirstChild("Granero")
	if granero then
		for _, instance in granero:GetDescendants() do
			watchMetatePrompt(instance)
		end
	end
	Workspace.DescendantAdded:Connect(watchMetatePrompt)
	player:GetAttributeChangedSignal("EncargadoGranero"):Connect(function()
		applyMetatePrompts()
		refresh()
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "GraneroPrompt" then
			return
		end
		-- [E] otra vez la cierra.
		if gui and gui.Enabled then
			close()
		else
			open(prompt)
		end
	end)

	for _, crop in Agriculture.Crops do
		GameState.Changed("Granero" .. crop.Id):Connect(refresh)
		GameState.Changed("GraneroCrudo" .. crop.Id):Connect(refresh)
	end
	GameState.Changed("GraneroEncargado"):Connect(refresh)
	GameState.Changed("PriceIndex"):Connect(refresh)
	GameState.Changed("Tax"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)

	-- Se cierra sola al alejarse del Granero.
	while true do
		task.wait(0.5)
		local prompt = openPrompt
		local screen = gui
		if prompt and screen and screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local spot = prompt.Parent
			if not (root and spot and spot:IsA("BasePart"))
				or (root.Position - spot.Position).Magnitude > Agriculture.Granero.MaxDistance
			then
				close()
			end
			fit()
		end
	end
end

return GraneroController
