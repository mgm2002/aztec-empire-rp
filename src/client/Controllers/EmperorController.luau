--!strict
-- EmperorController: ventana "Gobierno" del Emperador (Max, 13-dic).
--
-- Solo el Emperador la abre (botón "Gobierno" arriba del marco del imperio;
-- lo muestra HudController). Cambia el salario (0 a 100 cacao cada 30 s) y
-- el tributo (0 a 100 %) con botones − y +, y muestra lo que cuestan: el
-- salario que paga cada 30 s, el tributo que cobró en los últimos 10 min,
-- su cacao y hacia dónde van los precios.
--
-- Solo pide; el servidor (EconomyService) revisa que sea el Emperador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local PlayerState = require(Shared.PlayerState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local Economy = Config.Economy

local EmperorController = {}

local WIDTH, HEIGHT = 460, 380

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local refreshers: { () -> () } = {}

local function isEmperor(): boolean
	local emperorId = GameState.Get("EmperorUserId")
	return (emperorId ~= 0 and emperorId == player.UserId)
		or (player.Team ~= nil and player.Team.Name == Config.Roles.ById.Emperor.Team)
end

local function send(command: string, value: number)
	Remotes.Get("EmperorCommand"):FireServer(command, value)
end

local function refresh()
	if gui and gui.Enabled then
		for _, fn in refreshers do
			fn()
		end
	end
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

local function stepButton(parent: Instance, text: string, x: number, onClick: () -> ())
	local hit = make("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		AutoButtonColor = true,
		BackgroundColor3 = Theme.TurquoiseDark,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(x, 0, 0.5, 0),
		Size = UDim2.new(0.13, -4, 0, 30),
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 15,
		ZIndex = 3,
	}, {
		Kit.corner(5),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1 }),
	} :: { any })
	hit.Activated:Connect(onClick)
	hit.Parent = parent
end

-- Fila con nombre arriba y [−5][−1] valor [+1][+5] abajo.
local function control(parent: Instance, order: number, nameKey: string, valueText: () -> string, change: (number) -> ())
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 62),
	})
	Kit.label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = Strings.Get(nameKey),
		TextColor3 = Theme.Gold,
		TextSize = 16,
		ZIndex = 3,
	}).Parent = frame
	local line = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 36),
	})
	line.Parent = frame
	stepButton(line, "−5", 0, function()
		change(-5)
	end)
	stepButton(line, "−1", 0.13, function()
		change(-1)
	end)
	local value = Kit.label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.27, 0.5),
		Size = UDim2.new(0.46, 0, 1, 0),
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	value.Parent = line
	stepButton(line, "+1", 0.74, function()
		change(1)
	end)
	stepButton(line, "+5", 0.87, function()
		change(5)
	end)
	table.insert(refreshers, function()
		value.Text = valueText()
	end)
	frame.Parent = parent
end

local function info(parent: Instance, order: number, text: () -> string, color: (() -> Color3)?)
	local label = Kit.label({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextWrapped = true,
		ZIndex = 3,
	})
	label.Parent = parent
	table.insert(refreshers, function()
		label.Text = text()
		if color then
			label.TextColor3 = color()
		end
	end)
end

local function wageRecipients(): number
	local count = 0
	local criminals = Config.Roles.ById.Criminal.Team
	for _, other in Players:GetPlayers() do
		if other ~= player and not (other.Team and other.Team.Name == criminals) then
			count += 1
		end
	end
	return count
end

local function formatIndex(index: number): string
	local percent = math.floor((index - 1) * 100 + 0.5)
	return if percent >= 0 then `+{percent}%` else `{percent}%`
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Gobierno",
		DisplayOrder = 20,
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
		Text = Strings.Get("GOV_TITLE"),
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

	local body = make("Frame", {
		Name = "Cuerpo",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 48),
		Size = UDim2.new(1, -40, 1, -60),
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = panel

	table.clear(refreshers)
	control(body, 1, "GOV_WAGE", function()
		return Strings.Get("GOV_WAGE_VALUE", { amount = GameState.Get("Wage") or 0 })
	end, function(delta)
		local wage = math.clamp((GameState.Get("Wage") or 0) + delta, Economy.Wage.Min, Economy.Wage.Max)
		send("SetWage", wage)
	end)
	control(body, 2, "GOV_TAX", function()
		return Strings.Get("GOV_TAX_VALUE", { percent = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5) })
	end, function(delta)
		local percent = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5) + delta
		percent = math.clamp(percent, math.floor(Economy.Tax.Min * 100), math.floor(Economy.Tax.Max * 100))
		send("SetTax", percent / 100)
	end)
	info(body, 3, function()
		local count = wageRecipients()
		return Strings.Get("GOV_WAGE_BILL", { total = count * (GameState.Get("Wage") or 0), count = count })
	end, function()
		local bill = wageRecipients() * (GameState.Get("Wage") or 0)
		return if bill > (PlayerState.Get(player, "Cacao") or 0) then Theme.Bad else Theme.TextDim
	end)
	info(body, 4, function()
		return Strings.Get("GOV_TRIBUTE", { amount = GameState.Get("TributeRecent") or 0 })
	end)
	info(body, 5, function()
		return Strings.Get("GOV_CACAO", { amount = PlayerState.Get(player, "Cacao") or 0 })
	end)
	info(body, 6, function()
		local target = Economy.InflationTarget(GameState.Get("Wage") or 0, GameState.Get("Tax") or 0)
		return Strings.Get("GOV_INFLATION", {
			now = formatIndex(GameState.Get("PriceIndex") or 1),
			target = formatIndex(target),
		})
	end, function()
		local target = Economy.InflationTarget(GameState.Get("Wage") or 0, GameState.Get("Tax") or 0)
		return if target > 1.2 then Theme.Bad else Theme.TextDim
	end)
	local help = Kit.label({
		LayoutOrder = 7,
		Size = UDim2.new(1, 0, 0, 40),
		Text = Strings.Get("GOV_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
	})
	help.Parent = body

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function fit()
	if not scale then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(view.X * 0.95 / WIDTH, view.Y * 0.9 / HEIGHT), 0.4, 1.15)
end

function EmperorController.Toggle()
	if gui and gui.Enabled then
		close()
		return
	end
	if not isEmperor() then
		return
	end
	if not gui then
		gui = build()
	end
	fit()
	;(gui :: ScreenGui).Enabled = true
	refresh()
end

function EmperorController.Start()
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		for _, name in { "Wage", "Tax", "PriceIndex", "TributeRecent", "EmperorUserId" } do
			GameState.Changed(name):Connect(function()
				if not isEmperor() then
					close()
				end
				refresh()
			end)
		end
		PlayerState.Changed(player, "Cacao"):Connect(refresh)
	end)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		if not isEmperor() then
			close()
		end
	end)
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
end

return EmperorController
