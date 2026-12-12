--!strict
-- GraneroController: ventana del Granero (se abre con su [E]).
--
-- Muestra todo a la vista (Max): por cultivo cuánto tarda, cuánto cuesta la
-- semilla, cuánto pagan por el costal, la ganancia por hora de un sembrío y
-- las existencias del Granero. Botones para comprar semillas y comida, y
-- para vender los costales que traes.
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
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local Agriculture = Config.Agriculture

local GraneroController = {}

local WIDTH, HEIGHT = 720, 470
local COLUMNS = { 0.0, 0.17, 0.27, 0.37, 0.48, 0.62, 0.76 } -- inicio de cada columna (fracción)

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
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
	local label = Kit.label({
		Position = UDim2.fromScale(x0, 0),
		Size = UDim2.new(x1 - x0, -4, 1, 0),
		Text = text,
		TextColor3 = color or Theme.Text,
		TextSize = 14,
		ZIndex = 3,
	})
	label.Parent = parent
	return label
end

local function button(parent: Instance, text: string, x: number, width: number, onClick: () -> ()): TextButton
	local hit = make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = Theme.TurquoiseDark,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(x, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.new(width, -4, 0, 24),
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 13,
		ZIndex = 3,
	}, {
		Kit.corner(5),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1 }),
	})
	hit.Activated:Connect(onClick)
	hit.Parent = parent
	return hit
end

local function row(parent: Instance, order: number, height: number?): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height or 30),
	})
	frame.Parent = parent
	return frame
end

local function sectionTitle(parent: Instance, order: number, key: string)
	local frame = row(parent, order, 24)
	Kit.label({
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Get(key),
		TextColor3 = Theme.Gold,
		TextSize = 16,
		ZIndex = 3,
	}).Parent = frame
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
	local screen = make("ScreenGui", {
		Name = "Granero",
		DisplayOrder = 20,
		Enabled = false,
		IgnoreGuiInset = false, -- debajo de la barra de Roblox: ahí arriba no llegan los clics
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local uiScale = make("UIScale", {})
	scale = uiScale
	local panel = Kit.panel({
		Name = "Ventana",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- Un poco a la izquierda: en Studio el aviso de Rojo (CoreGui) tapa los
		-- clics del lado derecho y la X no respondía.
		Position = UDim2.fromScale(0.42, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
	})
	uiScale.Parent = panel
	panel.Parent = screen

	Kit.label({
		Name = "Titulo",
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -70, 0, 30),
		Text = Strings.Get("GRANERO_TITLE"),
		TextColor3 = Theme.Gold,
		TextSize = 26,
		ZIndex = 3,
	}).Parent = panel
	local closeButton = make("TextButton", {
		Name = "Cerrar",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.fromOffset(28, 28),
		Text = "X",
		TextColor3 = Theme.Gold,
		TextSize = 16,
		ZIndex = 3,
	}, { Kit.corner(6) })
	closeButton.Activated:Connect(close)
	closeButton.Parent = panel

	local body = make("ScrollingFrame", {
		Name = "Cuerpo",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(18, 46),
		ScrollBarImageColor3 = Theme.Gold,
		ScrollBarThickness = 5,
		Size = UDim2.new(1, -36, 1, -60),
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = panel

	table.clear(refreshers)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- Encargado ----------------------------------------------------------
	local jobLine = row(body, nextOrder(), 34)
	local jobLabel = Kit.label({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextColor3 = Theme.Gold,
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
	})
	jobLabel.Parent = jobLine
	local leaveButton = button(jobLine, Strings.Get("GRANERO_JOB_LEAVE"), 0.76, 0.24, function()
		Remotes.Get("RequestAction"):FireServer("Granero", { op = "dejar" })
	end)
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
		else
			jobLabel.Text = Strings.Get("GRANERO_NO_JOB_LINE", {
				auto = Agriculture.Granero.AutoSacksPerMinute,
				pay = job.PayPerSack,
				percent = math.floor(job.Commission * 100 + 0.5),
			})
		end
	end)

	-- Cultivos -----------------------------------------------------------
	sectionTitle(body, nextOrder(), "GRANERO_CROPS")
	local header = row(body, nextOrder(), 20)
	for index, key in { "GRANERO_COL_CROP", "GRANERO_COL_TIME", "GRANERO_COL_SEED", "GRANERO_COL_SACK", "GRANERO_COL_HOUR", "GRANERO_COL_STOCK", "GRANERO_COL_BUY" } do
		cell(header, index, Strings.Get(key), Theme.TextDim).TextSize = 12
	end

	for _, crop in Agriculture.Crops do
		local line = row(body, nextOrder())
		cell(line, 1, Strings.Get(crop.Name))
		cell(line, 2, Strings.Get("GRANERO_SECONDS", { seconds = crop.GrowSeconds }))
		local seedLabel = cell(line, 3, "")
		local sackLabel = cell(line, 4, "")
		local hourLabel = cell(line, 5, "", Theme.Good)
		local stockLabel = cell(line, 6, "")
		local buy1 = button(line, Strings.Get("GRANERO_BUY_SEED", { count = 1 }), 0.76, 0.08, function()
			request("comprar", crop.Seed, 1)
		end)
		local buy5 = button(line, Strings.Get("GRANERO_BUY_SEED", { count = 5 }), 0.84, 0.08, function()
			request("comprar", crop.Seed, 5)
		end)
		local sellLine = row(body, nextOrder(), 28)
		local warnLabel = cell(sellLine, 1, "", Theme.Bad)
		warnLabel.Size = UDim2.new(0.74, 0, 1, 0)
		warnLabel.TextSize = 13
		local sellButton = button(sellLine, "", 0.76, 0.24, function()
			request("vender", crop.Sack, countOf(crop.Sack))
		end)
		buy1.Size = UDim2.new(0.08, -4, 0, 24)
		buy5.Size = UDim2.new(0.08, -4, 0, 24)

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
			seedLabel.Text = Strings.Get("GRANERO_CACAO", { amount = seed })
			sackLabel.Text = Strings.Get("GRANERO_CACAO", { amount = sack })
			hourLabel.Text = Strings.Get("GRANERO_PER_HOUR", { amount = perHour })
			stockLabel.Text = Strings.Get("GRANERO_STOCK", { sacks = sacks, cap = crop.CapSacks })
			stockLabel.TextColor3 = if full then Theme.Bad else Theme.Text
			warnLabel.Text = if full then Strings.Get("GRANERO_TOO_MUCH", { much = Strings.Get(crop.Much) }) else ""
			local have = countOf(crop.Sack)
			sellButton.Text = Strings.Get("GRANERO_SELL", { count = have, crop = Strings.Get(crop.Name) })
			sellButton.BackgroundColor3 = if have > 0 then Theme.TurquoiseDark else Theme.Track
		end)
	end

	-- Comida -------------------------------------------------------------
	sectionTitle(body, nextOrder(), "GRANERO_FOOD")
	for _, crop in Agriculture.Crops do
		local item = Agriculture.ItemsById[crop.Food]
		local line = row(body, nextOrder())
		local label = cell(line, 1, "")
		label.Size = UDim2.new(0.74, 0, 1, 0)
		local buy1 = button(line, Strings.Get("GRANERO_BUY_COUNT", { count = 1 }), 0.76, 0.12, function()
			request("comprar", crop.Food, 1)
		end)
		local buy5 = button(line, Strings.Get("GRANERO_BUY_COUNT", { count = 5 }), 0.88, 0.12, function()
			request("comprar", crop.Food, 5)
		end)
		table.insert(refreshers, function()
			local stock = GameState.Get("Granero" .. crop.Id) or 0
			label.Text = Strings.Get("GRANERO_FOOD_LINE", {
				item = Strings.Get(item.Name),
				price = price(crop.PortionPrice),
				hunger = item.Hunger or 0,
				stock = stock,
			})
			buy1.BackgroundColor3 = if stock >= 1 then Theme.TurquoiseDark else Theme.Track
			buy5.BackgroundColor3 = if stock >= 5 then Theme.TurquoiseDark else Theme.Track
		end)
	end

	local note = row(body, nextOrder(), 40)
	Kit.label({
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Get("GRANERO_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	}).Parent = note

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function fit()
	local screen = gui
	if not (screen and scale) then
		return
	end
	local view = screen.AbsoluteSize
	if view.X < 1 then
		local camera = Workspace.CurrentCamera
		view = if camera then camera.ViewportSize else Vector2.new(WIDTH, HEIGHT)
	end
	scale.Scale = math.clamp(math.min(view.X * 0.95 / WIDTH, view.Y * 0.94 / HEIGHT), 0.4, 1.15)
end

local function open(prompt: ProximityPrompt)
	if not gui then
		gui = build()
	end
	openPrompt = prompt
	fit()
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
		if prompt and gui and gui.Enabled then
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
