--!strict
-- JusticeController: ventana "Justicia" (desde el 1 ene, Config.Features.Crime).
--
-- La abren quienes pueden perdonar y condenar con las leyes de hoy: el
-- Emperador siempre; el General, los Nobles y los Sumos Sacerdotes si su ley
-- (GeneralJustice, NoblesJustice, PriestsJustice) está activa. Se abre con la
-- tecla J o con el botón "Justicia" de la ventana Leyes.
--
-- Lista a los demás jugadores con su estado (libre, buscado, en prisión o
-- inmune) y dos botones:
--   Perdonar  saca de prisión o quita la búsqueda.
--   Condenar  da orden de arresto (queda buscado).
-- Solo pide; CrimeService revisa permisos, inmunidad y la espera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CrimeRules = require(Shared.CrimeRules)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)

local Theme = Codex.Theme
local label = Codex.label
local make = Kit.make

local JusticeController = {}

local WIDTH, HEIGHT = 560, 520
local ROW_HEIGHT = 56
local BUTTON_WIDTH = 100

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local list: ScrollingFrame? = nil

local function roleIdOf(other: Player): string
	local team = other.Team
	if team then
		for _, role in Config.Roles.List do
			if role.Team == team.Name then
				return role.Id
			end
		end
	end
	return Config.Roles.StartingRole
end

local function roleName(roleId: string): string
	local role = Config.Roles.ById[roleId]
	return if role then Strings.Get(role.Name) else roleId
end

local function crimeText(key: any): string
	return if type(key) == "string" and Strings.Has(key) then Strings.Get(key) else Strings.Get("CRIME_SENTENCED")
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

local function stateOf(other: Player): (string, Color3)
	local roleId = roleIdOf(other)
	if roleId == "Criminal" then
		return Strings.Get("JUSTICE_STATE_PRISONER", { crime = crimeText(other:GetAttribute("PrisionCrimen")) }), Theme.TextDim
	elseif other:GetAttribute("Buscado") == true then
		return Strings.Get("JUSTICE_STATE_WANTED", { crime = crimeText(other:GetAttribute("BuscadoCrimen")) }), Theme.Bad
	elseif CrimeRules.IsImmune(roleId) then
		return Strings.Get("JUSTICE_STATE_IMMUNE"), Theme.TextDim
	end
	return Strings.Get("JUSTICE_STATE_FREE"), Theme.Good
end

local function send(op: string, other: Player)
	Remotes.Get("RequestAction"):FireServer("Justicia", { op = op, userId = other.UserId })
end

local function addRow(parent: Instance, order: number, other: Player)
	local row = make("Frame", {
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
	})
	local roleId = roleIdOf(other)
	label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -(BUTTON_WIDTH * 2 + 40), 0, 20),
		Text = `{other.DisplayName} · {roleName(roleId)}`,
		TextColor3 = Codex.INK,
		TextSize = 15,
		ZIndex = 3,
		Parent = row,
	})
	local stateText, stateColor = stateOf(other)
	label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(10, 28),
		Size = UDim2.new(1, -(BUTTON_WIDTH * 2 + 40), 0, 20),
		Text = stateText,
		TextColor3 = stateColor,
		TextSize = 13,
		ZIndex = 3,
		Parent = row,
	})
	local pardonable = roleId == "Criminal" or other:GetAttribute("Buscado") == true
	local sentenceable = roleId ~= "Criminal" and not CrimeRules.IsImmune(roleId)
	local pardon = Codex.button(Strings.Get("JUSTICE_PARDON"), Theme.TurquoiseDark, UDim2.fromOffset(BUTTON_WIDTH, 30), function()
		send("perdonar", other)
	end)
	pardon.AnchorPoint = Vector2.new(1, 0.5)
	pardon.Position = UDim2.new(1, -(BUTTON_WIDTH + 20), 0.5, 0)
	pardon.Visible = pardonable
	pardon.Parent = row
	local sentence = Codex.button(Strings.Get("JUSTICE_SENTENCE"), Codex.SEAL_RED, UDim2.fromOffset(BUTTON_WIDTH, 30), function()
		send("condenar", other)
	end)
	sentence.AnchorPoint = Vector2.new(1, 0.5)
	sentence.Position = UDim2.new(1, -10, 0.5, 0)
	sentence.Visible = sentenceable
	sentence.Parent = row
	row.Parent = parent
end

local function refresh()
	local body = list
	if not body then
		return
	end
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	label({
		AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = Theme.FontRegular,
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 20),
		Text = Strings.Get("JUSTICE_HINT"),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		ZIndex = 3,
		Parent = body,
	})
	local others = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(others, other)
		end
	end
	-- Primero los presos y los buscados.
	local function rank(other: Player): number
		if roleIdOf(other) == "Criminal" then
			return 0
		end
		return if other:GetAttribute("Buscado") == true then 1 else 2
	end
	table.sort(others, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return a.DisplayName < b.DisplayName
	end)
	if #others == 0 then
		label({
			LayoutOrder = 1,
			Size = UDim2.new(1, -8, 0, 24),
			Text = Strings.Get("JUSTICE_EMPTY"),
			TextColor3 = Theme.TextDim,
			TextSize = 14,
			ZIndex = 3,
			Parent = body,
		})
	end
	for index, other in others do
		addRow(body, index, other)
	end
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Justicia",
		DisplayOrder = 21,
		Enabled = false,
		IgnoreGuiInset = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local uiScale = make("UIScale", {})
	scale = uiScale
	local panel = Kit.panel({
		Name = "Ventana",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
	})
	uiScale.Parent = panel
	local inset = Codex.window(panel)
	panel.Parent = screen
	Codex.header(panel, inset, Strings.Get("JUSTICE_TITLE"), close)
	local body = make("ScrollingFrame", {
		Name = "Cuerpo",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(inset, inset + Codex.HEADER + 4),
		ScrollBarImageColor3 = Codex.SEAL_RED,
		ScrollBarThickness = 6,
		Size = UDim2.new(1, -inset * 2, 1, -(inset * 2 + Codex.HEADER + 4)),
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = panel
	list = body
	return screen
end

local function fit()
	if not scale then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local fullWidth, fullHeight = WIDTH + Kit.STONE_OUT * 2, HEIGHT + Kit.STONE_OUT * 2
	scale.Scale = math.clamp(math.min(view.X * 0.95 / fullWidth, view.Y * 0.92 / fullHeight), 0.4, 1.15)
end

function JusticeController.Toggle()
	if gui and gui.Enabled then
		close()
		return
	end
	if not CrimeRules.CanJudge(roleIdOf(player)) then
		return
	end
	if not gui then
		local screen = build()
		screen.Parent = player:WaitForChild("PlayerGui")
		gui = screen
	end
	fit()
	;(gui :: ScreenGui).Enabled = true
	refresh()
end

function JusticeController.Start()
	if not CrimeRules.Enabled() then
		return
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.J then
			JusticeController.Toggle()
		end
	end)
	-- Mientras está abierta se refresca cada 2 s (estados, presos que salen, leyes).
	task.spawn(function()
		while true do
			task.wait(2)
			if gui and gui.Enabled then
				if CrimeRules.CanJudge(roleIdOf(player)) then
					refresh()
				else
					close()
				end
			end
		end
	end)
end

return JusticeController
