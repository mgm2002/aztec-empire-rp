--!strict
-- EmperorController: ventana "Gobierno" del Emperador (Max, 13-dic).
--
-- Solo el Emperador la abre (botón "Gobierno" arriba del marco del imperio;
-- lo muestra HudController). Cambia el salario (0 a 100 cacao cada 30 s) y
-- el tributo (0 a 100 %) con botones − y +, y muestra lo que cuestan: el
-- salario que paga cada 30 s, el tributo que cobró en los últimos 10 min,
-- su cacao y hacia dónde van los precios.
--
-- Abajo, los nombramientos (Max, 13-dic): 4 Nobles y 4 Sumos Sacerdotes.
-- Lista a quién tiene cada puesto (con "Quitar") y a los ciudadanos que se
-- pueden nombrar; el nombrado acepta o rechaza con una tarjeta.
--
-- Solo pide; el servidor (EconomyService, AppointmentService) revisa que sea
-- el Emperador.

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

local WIDTH, HEIGHT = 460, 560

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local refreshers: { () -> () } = {}
local appointmentsFrame: Frame? = nil

local APPOINTED = { "Noble", "HighPriest" }
local NOT_ELIGIBLE: { [string]: boolean } = { Emperor = true, Peasant = true, Criminal = true }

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

local function gobierno(data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer("Gobierno", data)
end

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

	local body = make("ScrollingFrame", {
		Name = "Cuerpo",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(20, 48),
		ScrollBarImageColor3 = Theme.Gold,
		ScrollBarThickness = 5,
		Size = UDim2.new(1, -30, 1, -60),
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

	local appointments = make("Frame", {
		Name = "Nombramientos",
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 8,
		Size = UDim2.new(1, -8, 0, 0),
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	appointments.Parent = body
	appointmentsFrame = appointments

	-- Renunciar: hay que tocar dos veces (la segunda en menos de 4 s).
	local resign = make("TextButton", {
		Name = "Renunciar",
		AutoButtonColor = true,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		LayoutOrder = 9,
		Size = UDim2.new(1, -8, 0, 30),
		Text = Strings.Get("GOV_RESIGN"),
		TextColor3 = Theme.Bad,
		TextSize = 14,
		ZIndex = 3,
	}, {
		Kit.corner(5),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Bad, Thickness = 1 }),
	} :: { any })
	local armedAt = 0
	resign.Activated:Connect(function()
		if os.clock() - armedAt <= 4 then
			armedAt = 0
			resign.Text = Strings.Get("GOV_RESIGN")
			Remotes.Get("RequestAction"):FireServer("RenunciarTrono", {})
			return
		end
		armedAt = os.clock()
		resign.Text = Strings.Get("GOV_RESIGN_CONFIRM")
		task.delay(4.2, function()
			if armedAt ~= 0 and os.clock() - armedAt > 4 then
				resign.Text = Strings.Get("GOV_RESIGN")
			end
		end)
	end)
	resign.Parent = body

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function smallButton(parent: Instance, text: string, x: number, width: number, color: Color3, onClick: () -> ())
	local hit = make("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Position = UDim2.new(x, 0, 0.5, 0),
		Size = UDim2.new(width, -4, 0, 24),
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 13,
		ZIndex = 3,
	}, {
		Kit.corner(5),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1 }),
	} :: { any })
	hit.Activated:Connect(onClick)
	hit.Parent = parent
end

local function line(parent: Instance, order: number, height: number?): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height or 28),
	})
	frame.Parent = parent
	return frame
end

-- Lista de puestos y de gente que se puede nombrar.
local function rebuildAppointments()
	local frame = appointmentsFrame
	if not frame or not (gui and gui.Enabled) then
		return
	end
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	Kit.label({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 26),
		Text = Strings.Get("GOV_APPOINT_TITLE"),
		TextColor3 = Theme.Gold,
		TextSize = 18,
		FontFace = Theme.FontTitle,
		ZIndex = 3,
	}).Parent = frame

	local candidates: { Player } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and not NOT_ELIGIBLE[roleIdOf(other)] then
			table.insert(candidates, other)
		end
	end
	table.sort(candidates, function(a, b)
		return a.DisplayName < b.DisplayName
	end)

	for _, roleId in APPOINTED do
		local role = Config.Roles.ById[roleId]
		local holders: { Player } = {}
		for _, other in Players:GetPlayers() do
			if roleIdOf(other) == roleId then
				table.insert(holders, other)
			end
		end
		Kit.label({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 22),
			Text = Strings.Get("GOV_APPOINT_COUNT", {
				role = Strings.Get(role.Name),
				count = #holders,
				quota = role.Quota or 0,
			}),
			TextColor3 = role.Color,
			TextSize = 15,
			ZIndex = 3,
		}).Parent = frame
		if #holders == 0 then
			Kit.label({
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, 0, 0, 20),
				Text = Strings.Get("GOV_APPOINT_EMPTY"),
				TextColor3 = Theme.TextDim,
				TextSize = 13,
				ZIndex = 3,
			}).Parent = frame
		end
		for _, holder in holders do
			local row = line(frame, nextOrder())
			Kit.label({
				Size = UDim2.new(0.7, 0, 1, 0),
				Text = holder.DisplayName,
				TextSize = 14,
				ZIndex = 3,
			}).Parent = row
			local userId = holder.UserId
			smallButton(row, Strings.Get("GOV_APPOINT_REMOVE"), 0.72, 0.28, Theme.Track, function()
				gobierno({ op = "quitar", userId = userId })
			end)
		end
	end

	Kit.label({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 24),
		Text = Strings.Get("GOV_APPOINT_PEOPLE"),
		TextColor3 = Theme.Gold,
		TextSize = 15,
		ZIndex = 3,
	}).Parent = frame
	local shown = 0
	for _, other in candidates do
		local current = roleIdOf(other)
		local row = line(frame, nextOrder())
		Kit.label({
			Size = UDim2.new(0.44, 0, 1, 0),
			Text = other.DisplayName,
			TextSize = 14,
			ZIndex = 3,
		}).Parent = row
		local userId = other.UserId
		local x = 0.44
		for _, roleId in APPOINTED do
			if current ~= roleId then
				smallButton(row, Strings.Get(Config.Roles.ById[roleId].Name), x, 0.28, Theme.TurquoiseDark, function()
					gobierno({ op = "nombrar", userId = userId, role = roleId })
				end)
			end
			x += 0.28
		end
		shown += 1
	end
	if shown == 0 then
		Kit.label({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 36),
			Text = Strings.Get("GOV_APPOINT_NOBODY"),
			TextColor3 = Theme.TextDim,
			TextSize = 13,
			TextWrapped = true,
			ZIndex = 3,
		}).Parent = frame
	end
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
	rebuildAppointments()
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
	local function watchTeam(other: Player)
		other:GetPropertyChangedSignal("Team"):Connect(function()
			task.defer(rebuildAppointments)
			task.defer(refresh)
		end)
	end
	for _, other in Players:GetPlayers() do
		watchTeam(other)
	end
	Players.PlayerAdded:Connect(function(other)
		watchTeam(other)
		refresh()
		rebuildAppointments()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
		task.defer(rebuildAppointments)
	end)
end

return EmperorController
