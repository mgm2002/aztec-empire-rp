--!strict
-- ArtesaniaTallerController: el torno y el telar de la casa (Maxi, 17-dic;
-- Config.Crafts.Home) y su minijuego de tiempo.
--
--   1. [E] en el torno o el telar ("ArtesaniaTallerPrompt", atributo Estacion):
--      ventana de códice con las piezas que se pueden hacer, lo que gastan y
--      cuántas materias primas traes.
--   2. "Hacer" pide RequestAction("ArtesaniaCasa", { op = "empezar", station, item }).
--      El servidor quita la materia prima y publica las rondas en el atributo
--      Config.Crafts.Home.Game.Attribute del jugador (JSON).
--   3. Minijuego: un marcador va y viene por una barra; hay que parar dentro de
--      la zona verde con Espacio, E o el botón "Parar" (también táctil). Son 3
--      rondas; cada una dura RoundSeconds. Al terminar manda la hora del
--      servidor de cada presión ({ op = "resultado", token, presses }) y el
--      servidor las revisa contra el marcador.
--
-- El marcador se calcula igual que en ArtesaniaService.markerAt.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local Crafts = Config.Crafts
local Agriculture = Config.Agriculture
local Home = Crafts.Home
local Game = Home.Game
local Theme = CodexMenu.Theme

local ArtesaniaTallerController = {}

local player = Players.LocalPlayer

local MENU_W = 640
local GAME_W, GAME_H = 580, 330

type Menu = {
	window: CodexMenu.Window,
	refreshers: { () -> () },
	prompt: ProximityPrompt?,
}

local menus: { [string]: Menu } = {}
local currentMenu: Menu? = nil
local gameActive = false

local function countOf(id: string): number
	local total = 0
	for _, stack in Inventory.Read(player) do
		if stack.Id == id then
			total += stack.Count
		end
	end
	return total
end

local function request(data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer("ArtesaniaCasa", data)
end

local function markerAt(t: number, period: number): number
	local phase = (t / period) % 2
	return if phase <= 1 then phase else 2 - phase
end

---------------------------------------------------------------- menú de piezas

local function closeMenu()
	if currentMenu then
		currentMenu.window.Screen.Enabled = false
		currentMenu.prompt = nil
		currentMenu = nil
	end
end

local function refreshMenu()
	if currentMenu and currentMenu.window.Screen.Enabled then
		for _, fn in currentMenu.refreshers do
			fn()
		end
	end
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

local function needsText(recipe: any): string
	local parts = {}
	for id, amount in recipe.Needs do
		local item = Agriculture.ItemsById[id]
		table.insert(parts, `{amount} {string.lower(if item then Strings.Get(item.Name) else id)}`)
	end
	return table.concat(parts, ", ")
end

local function buildMenu(kind: string): Menu
	local def = Home.Stations[kind]
	local recipes = {}
	for _, recipe in Crafts.Recipes do
		if recipe.Station == kind then
			table.insert(recipes, recipe)
		end
	end
	local win = CodexMenu.window("Artesania_" .. kind, Strings.Get(def.Title), MENU_W, 270 + #recipes * 44, closeMenu)
	local self: Menu = { window = win, refreshers = {}, prompt = nil }
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 2)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	CodexMenu.section(body, nextOrder(), Strings.Get("CRAFT_HOME_SECTION_" .. string.upper(kind)))
	local header = CodexMenu.headings(body, nextOrder(), 22)
	cell(header, 0, 0.3, Strings.Get("CRAFT_COL_ITEM"), Theme.TextDim).TextSize = 12
	cell(header, 0.3, 0.55, Strings.Get("CRAFT_COL_NEEDS"), Theme.TextDim).TextSize = 12
	cell(header, 0.55, 0.7, Strings.Get("CRAFT_COL_HAVE"), Theme.TextDim).TextSize = 12

	for _, recipe in recipes do
		local item = Agriculture.ItemsById[recipe.Id]
		if not item then
			continue
		end
		local line = CodexMenu.row(body, nextOrder(), 44)
		CodexMenu.separator(line)
		cell(line, 0, 0.3, Strings.Get(item.Name))
		cell(line, 0.3, 0.55, needsText(recipe), Theme.TextDim)
		local haveLabel = cell(line, 0.55, 0.7, "")
		local make = CodexMenu.button(line, Strings.Get("CRAFT_MAKE"), 0.72, 0.26, 28, function()
			request({ op = "empezar", station = kind, item = recipe.Id })
			closeMenu()
		end)
		table.insert(self.refreshers, function()
			local enough = true
			local have = {}
			for id, amount in recipe.Needs do
				local owned = countOf(id)
				table.insert(have, tostring(owned))
				if owned < amount then
					enough = false
				end
			end
			haveLabel.Text = table.concat(have, ", ")
			CodexMenu.setOn(make, enough and not gameActive)
		end)
	end

	local helpRow = CodexMenu.row(body, nextOrder(), 74)
	local help = Codex.label({
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 1, -4),
		Text = Strings.Get("CRAFT_HOME_HELP", { rounds = Game.Rounds, hits = Game.MinHits }),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	})
	help.Parent = helpRow
	return self
end

---------------------------------------------------------------- minijuego

type Round = { c: number, h: number, p: number }
type Plan = { token: number, station: string, item: string, t0: number, rs: number, rounds: { Round } }

local gameWindow: CodexMenu.Window? = nil
local gameParts: {
	title: TextLabel?,
	round: TextLabel,
	status: TextLabel,
	bar: Frame,
	zone: Frame,
	marker: Frame,
	pips: { TextLabel },
	stop: TextButton,
}? = nil
local gameConnection: RBXScriptConnection? = nil
local inputConnection: RBXScriptConnection? = nil
local plan: Plan? = nil
local presses: { number | boolean } = {}
local pressed: { [number]: boolean } = {}
local sent = false
local press: () -> () = function() end

local function stopGame()
	gameActive = false
	plan = nil
	if gameConnection then
		gameConnection:Disconnect()
		gameConnection = nil
	end
	if inputConnection then
		inputConnection:Disconnect()
		inputConnection = nil
	end
	if gameWindow then
		gameWindow.Screen.Enabled = false
	end
end

local function buildGameWindow()
	local win = CodexMenu.window("ArtesaniaJuego", Strings.Get("CRAFT_GAME_TITLE"), GAME_W, GAME_H, function()
		local current = plan
		if current and Workspace:GetServerTimeNow() < current.t0 then
			request({ op = "cancelar" })
		end
		stopGame()
	end, { Fixed = true })
	local inset = win.Inset
	local top = win.Top + 8
	local width = GAME_W - inset * 2 - 40

	local function addLabel(y: number, height: number, size: number, color: Color3?): TextLabel
		local label = Codex.label({
			Position = UDim2.fromOffset(inset + 20, y),
			Size = UDim2.fromOffset(width, height),
			Text = "",
			TextSize = size,
			TextColor3 = color or Codex.INK,
			TextWrapped = true,
			ZIndex = 3,
		})
		label.Parent = win.Panel
		return label
	end

	local roundLabel = addLabel(top, 26, 20)
	local statusLabel = addLabel(top + 28, 40, 14, Theme.TextDim)

	local bar = Instance.new("Frame")
	bar.Name = "Barra"
	bar.BackgroundColor3 = Theme.Track
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(inset + 20, top + 82)
	bar.Size = UDim2.fromOffset(width, 34)
	bar.ZIndex = 3
	local stroke = Instance.new("UIStroke")
	stroke.Color = Codex.INK
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bar
	bar.Parent = win.Panel

	local zone = Instance.new("Frame")
	zone.Name = "Zona"
	zone.BackgroundColor3 = Theme.Good
	zone.BackgroundTransparency = 0.15
	zone.BorderSizePixel = 0
	zone.Size = UDim2.fromScale(0.2, 1)
	zone.ZIndex = 4
	zone.Parent = bar

	local marker = Instance.new("Frame")
	marker.Name = "Marcador"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.BackgroundColor3 = Codex.SEAL_RED
	marker.BorderSizePixel = 0
	marker.Position = UDim2.fromScale(0, 0.5)
	marker.Size = UDim2.new(0, 8, 1, 10)
	marker.ZIndex = 5
	local markerStroke = Instance.new("UIStroke")
	markerStroke.Color = Codex.INK
	markerStroke.Thickness = 1.5
	markerStroke.Parent = marker
	marker.Parent = bar

	local pips: { TextLabel } = {}
	for i = 1, Game.Rounds do
		local pip = Codex.label({
			Position = UDim2.fromOffset(inset + 20 + (i - 1) * 60, top + 128),
			Size = UDim2.fromOffset(52, 24),
			Text = "-",
			TextSize = 18,
			ZIndex = 3,
		})
		pip.Parent = win.Panel
		table.insert(pips, pip)
	end

	local stop = Codex.button(Strings.Get("CRAFT_STOP"), CodexMenu.ON, UDim2.fromOffset(160, 40), function() end)
	stop.AnchorPoint = Vector2.new(1, 0)
	stop.Position = UDim2.fromOffset(GAME_W - inset - 20, top + 124)
	stop.TextSize = 18
	stop.Parent = win.Panel
	stop.Activated:Connect(function()
		press()
	end)

	gameWindow = win
	gameParts = { title = nil, round = roundLabel, status = statusLabel, bar = bar, zone = zone, marker = marker, pips = pips, stop = stop }
end

local function finish()
	local current = plan
	if not current or sent then
		return
	end
	sent = true
	local list = {}
	for i = 1, Game.Rounds do
		table.insert(list, presses[i] or false)
	end
	request({ op = "resultado", token = current.token, presses = list })
	local parts = gameParts
	if parts then
		parts.status.Text = Strings.Get("CRAFT_GAME_WAIT")
	end
	task.delay(1.2, function()
		if plan == current then
			stopGame()
		end
	end)
end

press = function()
	local current = plan
	if not current or sent then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local index = math.floor((now - current.t0) / current.rs) + 1
	if index < 1 or index > Game.Rounds or pressed[index] then
		return
	end
	pressed[index] = true
	presses[index] = now
	local round = current.rounds[index]
	local parts = gameParts
	if round and parts then
		local position = markerAt(math.max(0, now - (current.t0 + (index - 1) * current.rs)), round.p)
		local hit = math.abs(position - round.c) <= round.h + Game.Tolerance
		parts.pips[index].Text = if hit then "OK" else "X"
		parts.pips[index].TextColor3 = if hit then Theme.Good else Theme.Bad
	end
end

local function startGame(data: Plan)
	if not gameWindow then
		buildGameWindow()
	end
	local win = gameWindow :: CodexMenu.Window
	local parts = gameParts :: any
	stopGame()
	closeMenu()
	plan = data
	gameActive = true
	sent = false
	presses = {}
	pressed = {}
	for _, pip in parts.pips do
		pip.Text = "-"
		pip.TextColor3 = Codex.INK
	end
	local item = Agriculture.ItemsById[data.item]
	win.Title.Text = Strings.Get(Home.Stations[data.station].Title)
	parts.status.Text = Strings.Get("CRAFT_GAME_HELP", { item = string.lower(if item then Strings.Get(item.Name) else data.item) })
	win.Fit()
	win.Recenter()
	win.Screen.Enabled = true

	-- Las teclas Espacio y E (el botón "Parar" se conecta al armar la ventana).
	inputConnection = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
			press()
		end
	end)

	gameConnection = RunService.RenderStepped:Connect(function()
		local current = plan
		if not current then
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now < current.t0 then
			parts.round.Text = Strings.Get("CRAFT_GAME_READY", { seconds = math.ceil(current.t0 - now) })
			parts.marker.Visible = false
			parts.zone.Visible = false
			return
		end
		local index = math.floor((now - current.t0) / current.rs) + 1
		if index > Game.Rounds then
			parts.marker.Visible = false
			finish()
			return
		end
		local round = current.rounds[index]
		parts.round.Text = Strings.Get("CRAFT_GAME_ROUND", { n = index, total = Game.Rounds })
		parts.zone.Visible = true
		parts.marker.Visible = true
		parts.zone.Position = UDim2.fromScale(math.clamp(round.c - round.h, 0, 1), 0)
		parts.zone.Size = UDim2.fromScale(math.clamp(round.h * 2, 0, 1), 1)
		local at = if pressed[index]
			then markerAt((presses[index] :: number) - (current.t0 + (index - 1) * current.rs), round.p)
			else markerAt(now - (current.t0 + (index - 1) * current.rs), round.p)
		parts.marker.Position = UDim2.fromScale(at, 0.5)
	end)
end

local function onAttribute()
	local raw = player:GetAttribute(Game.Attribute)
	if type(raw) ~= "string" or raw == "" then
		if gameActive then
			stopGame()
		end
		return
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		return
	end
	local data = decoded :: any
	if type(data.token) ~= "number" or type(data.t0) ~= "number" or type(data.rounds) ~= "table" then
		return
	end
	if not Home.Stations[data.station] then
		return
	end
	startGame({ token = data.token, station = data.station, item = data.item, t0 = data.t0, rs = data.rs, rounds = data.rounds })
end

function ArtesaniaTallerController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "ArtesaniaTallerPrompt" or gameActive then
			return
		end
		local kind = prompt:GetAttribute("Estacion")
		if type(kind) ~= "string" or not Home.Stations[kind] then
			return
		end
		local menu = menus[kind]
		if not menu then
			menu = buildMenu(kind)
			menus[kind] = menu
		end
		local open = menu :: Menu
		if open.window.Screen.Enabled then
			closeMenu()
			return
		end
		closeMenu()
		currentMenu = open
		open.prompt = prompt
		open.window.Fit()
		open.window.Recenter()
		open.window.Screen.Enabled = true
		refreshMenu()
	end)

	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(refreshMenu)
	player:GetAttributeChangedSignal(Game.Attribute):Connect(onAttribute)
	onAttribute()

	-- La ventana de piezas se cierra sola al alejarse.
	while true do
		task.wait(0.5)
		local menu = currentMenu
		local prompt = menu and menu.prompt
		if menu and prompt and menu.window.Screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local holder = prompt.Parent
			if holder and holder:IsA("Attachment") then
				holder = holder.Parent
			end
			if not (root and holder and holder:IsA("BasePart")) or (root.Position - holder.Position).Magnitude > Home.MaxDistance + 4 then
				closeMenu()
			else
				menu.window.Fit()
			end
		end
	end
end

return ArtesaniaTallerController
