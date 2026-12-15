--!strict
-- CanoaMenuController: ventana de la canoa personal en los embarcaderos, con el
-- estilo de códice del mercado (UI/CodexMenu; Maxi 15-dic: todos los menús con
-- el GUI del branding y fondo de papel amate).
--
-- [E] "CanoaPrompt" en un embarcadero: si no tienes canoa, "Comprar canoa" por
-- Config.Canoes.Personal.Price cacao (una sola vez); si ya es tuya, "Traer mi
-- canoa" gratis. Solo pide (RequestAction "Canoa"); CanoaService revisa todo.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Canoes = require(Shared.Config.Canoes)
local GameState = require(Shared.GameState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local CanoaMenuController = {}

local player = Players.LocalPlayer
local WIDTH, HEIGHT = 480, 320

type Menu = {
	window: CodexMenu.Window,
	refresh: () -> (),
	prompt: ProximityPrompt?,
	deck: BasePart?,
}

local menu: Menu? = nil

local function price(): number
	return math.ceil(Canoes.Personal.Price * (GameState.Get("PriceIndex") or 1))
end

local function note(parent: Instance, order: number, height: number, size: number): TextLabel
	local row = CodexMenu.row(parent, order, height)
	local label = Codex.label({
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 1, -4),
		Text = "",
		TextColor3 = Codex.INK,
		TextSize = size,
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
		menu.deck = nil
	end
end

local function build(): Menu
	local win = CodexMenu.window("Canoa", Strings.Get("CANOA_TITLE"), WIDTH, HEIGHT, close)
	CodexMenu.footer(win)
	local body = CodexMenu.list(win, win.Top, CodexMenu.footerSpace(win), 6)

	note(body, 1, 56, 14).Text = Strings.Get("CANOA_INTRO")

	local card = CodexMenu.card(body, 2, 64)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.Parent = card
	local label = Codex.label({
		Size = UDim2.fromScale(0.62, 1),
		Text = "",
		TextSize = 15,
		TextWrapped = true,
		ZIndex = 3,
	})
	label.Parent = card
	local button = CodexMenu.button(card, "", 0.64, 0.34, 38, function()
		local current = menu
		if current and current.deck then
			Remotes.Get("RequestAction"):FireServer("Canoa", { op = "obtener", dock = current.deck })
		end
		close()
	end)
	button.TextSize = 15

	note(body, 3, 60, 12).Text = Strings.Get("CANOA_HELP")

	local self: Menu = {
		window = win,
		prompt = nil,
		deck = nil,
		refresh = function() end,
	}
	self.refresh = function()
		if player:GetAttribute("CanoaPropia") then
			label.Text = Strings.Get("CANOA_OWNED")
			button.Text = Strings.Get("CANOA_BRING")
		else
			label.Text = Strings.Get("CANOA_PRICE", { price = price() })
			button.Text = Strings.Get("CANOA_BUY")
		end
	end
	return self
end

local function open(prompt: ProximityPrompt)
	if not menu then
		menu = build()
	end
	local current = menu :: Menu
	local holder = prompt.Parent
	local deck = if holder and holder:IsA("Attachment") then holder.Parent else holder
	if not (deck and deck:IsA("BasePart")) then
		return
	end
	current.prompt = prompt
	current.deck = deck
	current.refresh()
	current.window.Fit()
	current.window.Recenter()
	current.window.Screen.Enabled = true
end

function CanoaMenuController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "CanoaPrompt" then
			if menu and menu.window.Screen.Enabled then
				close()
			else
				open(prompt)
			end
		end
	end)
	player:GetAttributeChangedSignal("CanoaPropia"):Connect(function()
		if menu and menu.window.Screen.Enabled then
			menu.refresh()
		end
	end)
	GameState.Changed("PriceIndex"):Connect(function()
		if menu and menu.window.Screen.Enabled then
			menu.refresh()
		end
	end)

	-- Se cierra sola al alejarse del embarcadero.
	while true do
		task.wait(0.5)
		local current = menu
		if current and current.deck and current.window.Screen.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - current.deck.Position).Magnitude > Canoes.Personal.MaxDistance + 4 then
				close()
			end
			current.window.Fit()
		end
	end
end

return CanoaMenuController
