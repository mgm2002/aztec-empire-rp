--!strict
-- TesoreriaController: ventana de la Tesorería y reserva, el banco de los jugadores
-- (Maxi, 17-dic). Se abre con el [E] del mostrador del local del pórtico este
-- (TesoreriaService) y, como los demás menús del mercado, usa el GUI de códice con
-- papel amate (UI/CodexMenu).
--
-- Arriba: cuánto traes en el bolsillo y cuánto tienes guardado. Abajo, dos tarjetas:
-- Depositar y Retirar, cada una con las cantidades de Config.Economy.Bank.Steps y
-- "Todo". Lo guardado no se pierde al morir (igual que el cacao).
--
-- Solo pide; el servidor revisa la distancia y las cantidades.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local PlayerState = require(Shared.PlayerState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local Theme = CodexMenu.Theme
local Bank = Config.Economy.Bank

local TesoreriaController = {}

local WIDTH, HEIGHT = 560, 540

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local refreshers: { () -> () } = {}
local openPrompt: ProximityPrompt? = nil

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

local function request(op: string, amount: any)
	Remotes.Get("RequestAction"):FireServer("Tesoreria", { op = op, amount = amount })
end

-- Tarjeta con título y una fila de botones: una por cada cantidad y "Todo".
local function addActionCard(body: Instance, order: number, titleKey: string, op: string, available: () -> number)
	local card = CodexMenu.card(body, order, 96)
	Codex.label({
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 26),
		Text = Strings.Get(titleKey),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}).Parent =
		card
	local strip = CodexMenu.row(card, 1, 40)
	strip.Position = UDim2.fromOffset(12, 44)
	strip.Size = UDim2.new(1, -24, 0, 40)
	local count = #Bank.Steps + 1
	local buttons: { { hit: TextButton, need: () -> number } } = {}
	for index, step in Bank.Steps do
		local hit = CodexMenu.button(strip, tostring(step), (index - 1) / count, 1 / count, 34, function()
			request(op, step)
		end)
		table.insert(buttons, {
			hit = hit,
			need = function()
				return step
			end,
		})
	end
	local allHit = CodexMenu.button(strip, Strings.Get("TREASURY_ALL"), #Bank.Steps / count, 1 / count, 34, function()
		request(op, "all")
	end, Codex.SEAL_RED)
	table.insert(buttons, {
		hit = allHit,
		need = function()
			return 1
		end,
	})
	table.insert(refreshers, function()
		local have = available()
		for _, entry in buttons do
			-- Un botón con más de lo que hay se apaga (el servidor revisa de todos modos);
			-- "Todo" solo pide que haya algo.
			local on = have >= entry.need()
			CodexMenu.setOn(entry.hit, on, if entry.hit == allHit then Codex.SEAL_RED else nil)
		end
	end)
end

local function build(): ScreenGui
	local win = CodexMenu.window("Tesoreria", Strings.Get("TREASURY_TITLE"), WIDTH, HEIGHT, close)
	window = win
	CodexMenu.glyph(win, "Tesoreria", Strings.Get("TREASURY_SUB"))
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 8)
	table.clear(refreshers)

	-- Saldo: bolsillo y Tesorería.
	local balance = CodexMenu.card(body, 1, 84)
	local pocketLabel = Codex.label({
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(0.5, -18, 0, 20),
		Text = Strings.Get("TREASURY_POCKET"),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	})
	pocketLabel.Parent = balance
	local pocketValue = Codex.label({
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(12, 32),
		Size = UDim2.new(0.5, -18, 0, 40),
		TextColor3 = Codex.INK,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	})
	pocketValue.Parent = balance
	Codex.label({
		Position = UDim2.new(0.5, 6, 0, 8),
		Size = UDim2.new(0.5, -18, 0, 20),
		Text = Strings.Get("TREASURY_BANK"),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}).Parent =
		balance
	local bankValue = Codex.label({
		FontFace = Theme.FontTitle,
		Position = UDim2.new(0.5, 6, 0, 32),
		Size = UDim2.new(0.5, -18, 0, 40),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	})
	bankValue.Parent = balance
	table.insert(refreshers, function()
		pocketValue.Text = tostring(PlayerState.Get(player, "Cacao"))
		bankValue.Text = tostring(PlayerState.Get(player, "Bank"))
	end)

	addActionCard(body, 2, "TREASURY_DEPOSIT", "depositar", function()
		return PlayerState.Get(player, "Cacao")
	end)
	addActionCard(body, 3, "TREASURY_WITHDRAW", "retirar", function()
		return PlayerState.Get(player, "Bank")
	end)

	local note = CodexMenu.row(body, 4, 54)
	Codex.label({
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 1, -4),
		Text = Strings.Get("TREASURY_HELP"),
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

function TesoreriaController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "TesoreriaPrompt" then
			return
		end
		if gui and gui.Enabled then
			close()
		else
			open(prompt)
		end
	end)
	PlayerState.Changed(player, "Cacao"):Connect(refresh)
	PlayerState.Changed(player, "Bank"):Connect(refresh)

	-- Si te alejas del mostrador, la ventana se cierra sola.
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
				or (root.Position - spot.Position).Magnitude > Bank.MaxDistance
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

return TesoreriaController
