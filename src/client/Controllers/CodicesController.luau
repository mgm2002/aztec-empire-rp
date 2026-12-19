--!strict
-- CodicesController: ventana del Puesto de Códices de la plaza, con el estilo de
-- códice (UI/CodexMenu).
--
-- [E] en el puesto ("CodicesPrompt"): una fila por materia con tus puntos (0 a 100),
-- los 3 códices a la venta (precio y copias) y el botón Leer (gasta uno de los
-- códices que traes). Solo pide; CodicesService revisa todo.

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

local C = Config.Codices
local Theme = CodexMenu.Theme
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team

local CodicesController = {
	Priority = 100,
}

local player = Players.LocalPlayer

local WIN_W, WIN_H = 820, 520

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

local function pointsOf(subjectId: string): number
	local value = player:GetAttribute(C.Attribute .. subjectId)
	return if type(value) == "number" then value else 0
end

local function copiesOf(bookId: string): number
	local folder = ReplicatedStorage:FindFirstChild(C.Folder)
	local value = folder and folder:GetAttribute(bookId)
	return if type(value) == "number" then value else 0
end

local function isCriminal(): boolean
	return player.Team ~= nil and player.Team.Name == CRIMINAL_TEAM
end

local function request(op: string, item: string?, subject: string?)
	Remotes.Get("RequestAction"):FireServer("Codices", { op = op, item = item, subject = subject })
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

local BAR_FROM, BAR_TO = 0.2, 0.38
local BUY_X = { 0.4, 0.545, 0.69 }
local READ_X = 0.85

local function build(): Menu
	local self: Menu
	local win = CodexMenu.window("PuestoCodices", Strings.Get("CODEX_TITLE"), WIN_W, WIN_H, close)
	self = { window = win, refreshers = {}, prompt = nil } :: Menu
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	CodexMenu.section(body, nextOrder(), Strings.Get("CODEX_SECTION"))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	cell(header, 0, 0.2, Strings.Get("CODEX_COL_SUBJECT"), Theme.TextDim).TextSize = 12
	cell(header, BAR_FROM, BAR_TO, Strings.Get("CODEX_COL_KNOWLEDGE"), Theme.TextDim).TextSize = 12
	cell(header, BUY_X[1], 0.85, Strings.Get("CODEX_COL_BUY"), Theme.TextDim).TextSize = 12

	for _, subject in C.Subjects do
		local books = C.BooksBySubject[subject.Id]
		local line = CodexMenu.row(body, nextOrder(), 48)
		CodexMenu.separator(line)
		cell(line, 0, 0.2, Strings.Get(subject.Name))

		-- Barra de conocimiento: pergamino con relleno rojo y el número encima.
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Theme.Track
		track.BorderSizePixel = 0
		track.Position = UDim2.new(BAR_FROM, 0, 0.5, -9)
		track.Size = UDim2.new(BAR_TO - BAR_FROM, -6, 0, 18)
		track.ZIndex = 3
		track.Parent = line
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Codex.SEAL_RED
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0, 1)
		fill.ZIndex = 4
		fill.Parent = track
		local amount = Codex.label({
			Size = UDim2.fromScale(1, 1),
			Text = "",
			TextColor3 = Codex.INK,
			TextSize = 12,
			ZIndex = 5,
		})
		amount.Parent = track

		local buttons: { TextButton } = {}
		for index, book in books do
			local button = CodexMenu.button(line, "", BUY_X[index], 0.14, 30, function()
				request("comprar", book.Id, nil)
			end)
			buttons[index] = button
		end
		local readButton = CodexMenu.button(line, Strings.Get("CODEX_READ_BUTTON"), READ_X, 0.14, 30, function()
			request("leer", nil, subject.Id)
		end, Codex.SEAL_RED)

		table.insert(self.refreshers, function()
			local mine = pointsOf(subject.Id)
			fill.Size = UDim2.fromScale(math.clamp(mine / C.MaxPoints, 0, 1), 1)
			amount.Text = `{mine} / {C.MaxPoints}`
			local forbidden = isCriminal()
			local canRead = false
			for index, book in books do
				local copies = copiesOf(book.Id)
				buttons[index].Text = Strings.Get("CODEX_BUY_TIER", { tier = book.Tier, price = price(book.Price), copies = copies })
				CodexMenu.setOn(buttons[index], copies > 0 and mine >= book.Min and mine < book.Ceiling and not forbidden)
				if countOf(book.Id) > 0 and mine >= book.Min and mine < book.Ceiling then
					canRead = true
				end
			end
			CodexMenu.setOn(readButton, canRead, Codex.SEAL_RED)
		end)
	end

	local warn = note(body, nextOrder(), 24)
	warn.TextColor3 = Theme.Bad
	warn.TextSize = 13
	local help = note(body, nextOrder(), 96)
	help.Text = Strings.Get("CODEX_HELP")
	table.insert(self.refreshers, function()
		if not C.Enabled then
			warn.Text = Strings.Get("CODEX_COMING_SOON")
		elseif isCriminal() then
			warn.Text = Strings.Get("CODEX_CRIMINAL")
		else
			warn.Text = ""
		end
	end)
	return self
end

function CodicesController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "CodicesPrompt" then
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

	local stock = ReplicatedStorage:WaitForChild(C.Folder, 30)
	if stock then
		stock.AttributeChanged:Connect(refresh)
	end
	GameState.Changed("PriceIndex"):Connect(refresh)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refresh)
	player:GetPropertyChangedSignal("Team"):Connect(refresh)
	for _, subject in C.Subjects do
		player:GetAttributeChangedSignal(C.Attribute .. subject.Id):Connect(refresh)
	end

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
			if not (root and spot) or (root.Position - spot.Position).Magnitude > C.MaxDistance + 4 then
				close()
			end
			current.window.Fit()
		end
	end
end

return CodicesController
