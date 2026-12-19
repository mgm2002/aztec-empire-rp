--!strict
-- JewelryMenuController: ventana del taller de joyería (Local Minerales), con el
-- estilo de códice del mercado (UI/CodexMenu; Maxi: todos los menús del mercado
-- con el GUI del branding y fondo de papel amate).
--
-- [E] en el taller ("JoyeriaPrompt"): una fila por joya con lo que necesita,
-- lo que paga, existencias y tope, cuántas traes y botones Fabricar, x5, Vender
-- y Lucir (solo Nobles). Mientras fabrica, los botones de fabricar se apagan.
--
-- Solo pide; JewelryService revisa todo.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local Mining = require(Shared.Config.Mining)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local J = Config.Jewelry
local Theme = CodexMenu.Theme
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team
local NOBLE_TEAM = Config.Roles.ById[J.NobleTitle.Role].Team

local JewelryMenuController = {}

local player = Players.LocalPlayer

local WIN_W, WIN_H = 820, 560
-- Columnas (fracción del ancho): joya, necesita, paga, existencias, tienes; los botones van aparte.
local COLUMNS = { 0.0, 0.22, 0.36, 0.45, 0.55, 0.61 }
local BUTTONS = { make = 0.61, batch = 0.71, sell = 0.78, wear = 0.89 }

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

local function teamName(): string?
	return if player.Team then player.Team.Name else nil
end

local function isPeasant(): boolean
	local team = teamName()
	return team == nil or team == PEASANT_TEAM or team == Config.Roles.ById.Criminal.Team
end

local function isNoble(): boolean
	return teamName() == NOBLE_TEAM
end

local function working(): boolean
	local untilTime = player:GetAttribute(J.WorkingAttribute)
	return type(untilTime) == "number" and untilTime > Workspace:GetServerTimeNow()
end

local function request(op: string, item: string?, n: number?)
	Remotes.Get("RequestAction"):FireServer("Joyeria", { op = op, item = item, n = n })
end

local function cell(parent: Instance, from: number, to: number, text: string, color: Color3?): TextLabel
	local label = Codex.label({
		Position = UDim2.fromScale(from, 0),
		Size = UDim2.new(to - from, -4, 1, 0),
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

local function build(): Menu
	local self: Menu
	local win = CodexMenu.window("TallerJoyeria", Strings.Get("JEWEL_TITLE"), WIN_W, WIN_H, close)
	self = { window = win, refreshers = {}, prompt = nil } :: Menu
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("JEWEL_SECTION"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	local headings = { "JEWEL_COL_JEWEL", "JEWEL_COL_NEEDS", "JEWEL_COL_PAYS", "JEWEL_COL_STOCK", "JEWEL_COL_HAVE" }
	for index, key in headings do
		cell(header, COLUMNS[index], COLUMNS[index + 1], Strings.Get(key), Theme.TextDim).TextSize = 12
	end
	cell(header, BUTTONS.make, 1, Strings.Get("JEWEL_COL_ACTION"), Theme.TextDim).TextSize = 12

	for _, jewel in J.Jewels do
		local line = CodexMenu.row(body, nextOrder(), 44)
		CodexMenu.separator(line)
		local mineralName = Strings.Get(Mining.MineralsById[jewel.Mineral].Name)
		local nameLabel = cell(line, COLUMNS[1], COLUMNS[2], Strings.Get(jewel.Name))
		nameLabel.TextWrapped = true
		nameLabel.Size = UDim2.new(COLUMNS[2] - COLUMNS[1], -4, 1, -6)
		local needsLabel = cell(line, COLUMNS[2], COLUMNS[3], Strings.Get("JEWEL_NEEDS", { count = jewel.Needs, mineral = mineralName }), Theme.TextDim)
		needsLabel.TextWrapped = true
		needsLabel.Size = UDim2.new(COLUMNS[3] - COLUMNS[2], -4, 1, -6)
		local payLabel = CodexMenu.priceLabel(cell(line, COLUMNS[3], COLUMNS[4], "", Theme.Good))
		payLabel.Size = UDim2.new(COLUMNS[4] - COLUMNS[3], -4, 1, -6)
		local stockLabel = cell(line, COLUMNS[4], COLUMNS[5], "")
		stockLabel.Size = UDim2.new(COLUMNS[5] - COLUMNS[4], -4, 1, -6)
		local haveLabel = cell(line, COLUMNS[5], COLUMNS[6], "")
		haveLabel.Size = UDim2.new(COLUMNS[6] - COLUMNS[5], -4, 1, -6)

		local makeButton = CodexMenu.button(line, Strings.Get("JEWEL_MAKE"), BUTTONS.make, 0.1, 28, function()
			request("fabricar", jewel.Id, 1)
		end)
		local batchButton = CodexMenu.button(
			line,
			Strings.Get("JEWEL_MAKE_BATCH", { n = J.CraftBatch }),
			BUTTONS.batch,
			0.07,
			28,
			function()
				request("fabricar", jewel.Id, J.CraftBatch)
			end
		)
		local sellButton = CodexMenu.button(line, "", BUTTONS.sell, 0.11, 28, function()
			request("vender", jewel.Id)
		end)
		local wearButton = CodexMenu.button(line, Strings.Get("JEWEL_WEAR"), BUTTONS.wear, 0.11, 28, function()
			request("lucir", jewel.Id)
		end)
		wearButton.Visible = false
		table.insert(self.refreshers, function()
			local stock = ReplicatedStorage:FindFirstChild(J.Folder)
			local amount = stock and stock:GetAttribute(jewel.Id)
			local value = if type(amount) == "number" then amount else 0
			local have = countOf(jewel.Id)
			local haveMinerals = countOf(jewel.Mineral)
			local noble = isNoble() and J.NobleTitle.Enabled
			payLabel.Text = CodexMenu.amount(price(jewel.Pays))
			stockLabel.Text = Strings.Get("GRANERO_STOCK", { sacks = value, cap = jewel.Cap })
			stockLabel.TextColor3 = if value >= jewel.Cap * J.WarnFraction then Theme.Bad else Codex.INK
			haveLabel.Text = tostring(have)
			local busy = working()
			CodexMenu.setOn(makeButton, haveMinerals >= jewel.Needs and not busy and not isPeasant())
			CodexMenu.setOn(batchButton, haveMinerals >= jewel.Needs * J.CraftBatch and not busy and not isPeasant())
			sellButton.Text = if value >= jewel.Cap
				then Strings.Get("JEWEL_FULL_BUTTON")
				else Strings.Get("JEWEL_SELL", { count = have })
			CodexMenu.setOn(sellButton, have > 0 and value < jewel.Cap and not isPeasant())
			-- Solo los Nobles ven Lucir.
			wearButton.Visible = noble
			CodexMenu.setOn(wearButton, noble and have > 0)
		end)
	end

	local allRow = CodexMenu.row(body, nextOrder(), 46)
	local allButton = CodexMenu.button(allRow, Strings.Get("JEWEL_SELL_ALL"), 0.25, 0.5, 34, function()
		request("vender", nil)
	end, Codex.SEAL_RED)
	allButton.TextSize = 15
	local warn = note(body, nextOrder(), 30)
	warn.TextColor3 = Theme.Bad
	warn.TextSize = 13
	local help = note(body, nextOrder(), 70)
	help.Text = Strings.Get("JEWEL_HELP")
	table.insert(self.refreshers, function()
		local total = 0
		for _, jewel in J.Jewels do
			total += countOf(jewel.Id)
		end
		CodexMenu.setOn(allButton, total > 0 and not isPeasant(), Codex.SEAL_RED)
		if not J.Enabled then
			warn.Text = Strings.Get("JEWEL_COMING_SOON")
		elseif isPeasant() then
			warn.Text = Strings.Get("JEWEL_PEASANT")
		elseif working() then
			warn.Text = Strings.Get("JEWEL_WORKING")
		else
			warn.Text = ""
		end
	end)
	return self
end

function JewelryMenuController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "JoyeriaPrompt" then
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

	local stock = ReplicatedStorage:WaitForChild(J.Folder, 30)
	if stock then
		stock.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetAttributeChangedSignal(J.WorkingAttribute):Connect(function()
		refresh()
		-- Al acabar el tiempo el atributo se borra; mientras tanto, refresca al terminar.
		local untilTime = player:GetAttribute(J.WorkingAttribute)
		if type(untilTime) == "number" then
			task.delay(math.max(0, untilTime - Workspace:GetServerTimeNow()) + 0.2, refresh)
		end
	end)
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
			if not (root and spot) or (root.Position - spot.Position).Magnitude > J.MaxDistance + 4 then
				close()
			end
			current.window.Fit()
		end
	end
end

return JewelryMenuController
