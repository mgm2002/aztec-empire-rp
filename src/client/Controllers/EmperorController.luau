--!strict
-- EmperorController: ventana "Gobierno" del Emperador (Max, 13-dic; reorganizada
-- el 14-dic: "organiza mejor la ventana de gobierno").
--
-- Solo el Emperador la abre (botón "Gobierno" arriba del marco del imperio o
-- tecla G; lo muestra HudController). Sale siempre en el centro de la pantalla
-- y se puede mover arrastrando el título. Estilo de códice (Max, 14-dic: "que se
-- apegue más al branding"): marco de piedra con plumas, hoja de amate, título
-- con greca roja y tinta (UI/Codex), como el menú de casas. Tres pestañas y un
-- pie fijo; cada tema va en su tarjeta:
--   Economía        Salario (0 a 100 cacao cada 30 s) y Tributo (0 a 100 %) con
--                   botones − y +, y lo que cuestan; Precios del imperio.
--   Nombramientos   4 Nobles y 4 Sumos Sacerdotes (Max, 13-dic): a quién tiene
--                   cada puesto (con "Quitar") y a los ciudadanos que se pueden
--                   nombrar; el nombrado acepta o rechaza con una tarjeta.
--   Leyes           todas las leyes con Activar / Desactivar (LawsController.BuildList).
--   Pie             tu cacao y "Renunciar al trono" (hay que tocar dos veces).
--
-- Solo pide; el servidor (EconomyService, AppointmentService, LawService) revisa
-- que sea el Emperador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local PlayerState = require(Shared.PlayerState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Parent.UI.Assets)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)
local LawsController = require(script.Parent.LawsController)

local Theme = Codex.Theme
local label = Codex.label
local make = Kit.make
local Economy = Config.Economy

local EmperorController = {}

local WIDTH, HEIGHT = 640, 700
local FOOTER_HEIGHT = 34
local TABS = {
	{ Id = "Economia", Key = "GOV_TAB_ECON" },
	{ Id = "Nombramientos", Key = "GOV_APPOINT_TITLE" },
	{ Id = "Leyes", Key = "GOV_TAB_LAWS" },
}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local recenter: (() -> ())? = nil
local refreshers: { () -> () } = {}
local appointmentsFrame: ScrollingFrame? = nil
local currentTab = "Economia"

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

-- Cuenta 1, 2, 3… para los LayoutOrder de una lista.
local function counter(): () -> number
	local n = 0
	return function(): number
		n += 1
		return n
	end
end

-- Tarjeta: hoja de papel más oscura con contorno de tinta que crece con su
-- contenido, como las filas de la ventana Leyes. titleKey = título rojo arriba
-- (opcional).
local function card(parent: Instance, order: number, titleKey: string?): Frame
	local frame = make("Frame", {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 0),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
		make("UIPadding", {
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 10),
		}),
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	} :: { any })
	frame.Parent = parent
	if titleKey then
		label({
			FontFace = Theme.FontTitle,
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 26),
			Text = Strings.Get(titleKey),
			TextColor3 = Codex.SEAL_RED,
			TextSize = 20,
			ZIndex = 3,
			Parent = frame,
		})
	end
	return frame
end

local function stepButton(parent: Instance, text: string, x: number, onClick: () -> ())
	local hit = Codex.button(text, Theme.TurquoiseDark, UDim2.new(0.13, -4, 0, 30), onClick)
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(x, 0, 0.5, 0)
	hit.TextSize = 15
	hit.Parent = parent
end

-- Fila con nombre arriba y [−5][−1] valor [+1][+5] abajo.
local function control(parent: Instance, order: number, nameKey: string, valueText: () -> string, change: (number) -> ())
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 64),
	})
	label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = Strings.Get(nameKey),
		TextSize = 16,
		ZIndex = 3,
		Parent = frame,
	})
	local row = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 36),
	})
	row.Parent = frame
	stepButton(row, "−5", 0, function()
		change(-5)
	end)
	stepButton(row, "−1", 0.13, function()
		change(-1)
	end)
	local value = label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.27, 0.5),
		Size = UDim2.new(0.46, 0, 1, 0),
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = row,
	})
	stepButton(row, "+1", 0.74, function()
		change(1)
	end)
	stepButton(row, "+5", 0.87, function()
		change(5)
	end)
	table.insert(refreshers, function()
		value.Text = valueText()
	end)
	frame.Parent = parent
end

local function info(parent: Instance, order: number, text: () -> string, color: (() -> Color3)?)
	local line = label({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
	})
	line.Parent = parent
	table.insert(refreshers, function()
		line.Text = text()
		if color then
			line.TextColor3 = color()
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

local function smallButton(parent: Instance, text: string, x: number, width: number, fill: Color3, onClick: () -> ())
	local hit = Codex.button(text, fill, UDim2.new(width, -4, 0, 24), onClick)
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.new(x, 0, 0.5, 0)
	hit.TextSize = 13
	hit.Parent = parent
end

local function row(parent: Instance, order: number, height: number?): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height or 28),
	})
	frame.Parent = parent
	return frame
end

-- Pestaña Nombramientos: una tarjeta por puesto (Nobles, Sumos Sacerdotes) con
-- quién lo tiene, y una tarjeta "Nombrar a" con la gente que se puede nombrar.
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
	local nextOrder = counter()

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
		local box = card(frame, nextOrder(), nil)
		local nextIn = counter()
		label({
			FontFace = Theme.FontTitle,
			LayoutOrder = nextIn(),
			Size = UDim2.new(1, 0, 0, 26),
			Text = Strings.Get("GOV_APPOINT_COUNT", {
				role = Strings.Get(role.Name),
				count = #holders,
				quota = role.Quota or 0,
			}),
			TextColor3 = role.Color,
			TextSize = 20,
			ZIndex = 3,
			Parent = box,
		})
		if #holders == 0 then
			label({
				LayoutOrder = nextIn(),
				Size = UDim2.new(1, 0, 0, 20),
				Text = Strings.Get("GOV_APPOINT_EMPTY"),
				TextColor3 = Theme.TextDim,
				TextSize = 13,
				ZIndex = 3,
				Parent = box,
			})
		end
		for _, holder in holders do
			local line = row(box, nextIn())
			label({
				Size = UDim2.new(0.7, 0, 1, 0),
				Text = holder.DisplayName,
				TextSize = 14,
				ZIndex = 3,
				Parent = line,
			})
			local userId = holder.UserId
			smallButton(line, Strings.Get("GOV_APPOINT_REMOVE"), 0.72, 0.28, Codex.SEAL_RED, function()
				gobierno({ op = "quitar", userId = userId })
			end)
		end
	end

	local people = card(frame, nextOrder(), "GOV_APPOINT_PEOPLE")
	local nextIn = counter()
	nextIn() -- el título ya ocupa el 0; la lista empieza en 2
	local shown = 0
	for _, other in candidates do
		local current = roleIdOf(other)
		local line = row(people, nextIn())
		label({
			Size = UDim2.new(0.44, 0, 1, 0),
			Text = other.DisplayName,
			TextSize = 14,
			ZIndex = 3,
			Parent = line,
		})
		local userId = other.UserId
		local x = 0.44
		for _, roleId in APPOINTED do
			if current ~= roleId then
				smallButton(line, Strings.Get(Config.Roles.ById[roleId].Name), x, 0.28, Theme.TurquoiseDark, function()
					gobierno({ op = "nombrar", userId = userId, role = roleId })
				end)
			end
			x += 0.28
		end
		shown += 1
	end
	if shown == 0 then
		label({
			LayoutOrder = nextIn(),
			Size = UDim2.new(1, 0, 0, 36),
			Text = Strings.Get("GOV_APPOINT_NOBODY"),
			TextColor3 = Theme.TextDim,
			TextSize = 13,
			TextWrapped = true,
			ZIndex = 3,
			Parent = people,
		})
	end
end

-- Cuerpo con scroll de una pestaña (todos del mismo tamaño y en el mismo lugar).
local function newBody(parent: Instance, name: string, inset: number, visible: boolean): ScrollingFrame
	local top = inset + Codex.HEADER + 44 -- bajo el título, la greca y las pestañas
	local body = make("ScrollingFrame", {
		Name = name,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(inset, top),
		ScrollBarImageColor3 = Codex.SEAL_RED,
		ScrollBarThickness = 6,
		Size = UDim2.new(1, -inset * 2, 1, -(top + inset + FOOTER_HEIGHT + 12)),
		Visible = visible,
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = parent
	return body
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
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
	})
	uiScale.Parent = panel
	-- Marco de piedra con plumas y hoja de amate (Max, 14-dic), como Leyes y Casas.
	local inset = Codex.window(panel)
	panel.Parent = screen
	local handle = Codex.header(panel, inset, Strings.Get("GOV_TITLE"), close)
	-- Max, 14-dic: sale al centro y se mueve arrastrando el título.
	recenter = Kit.draggable(panel, handle, screen)

	local bodies: { [string]: ScrollingFrame } = {
		Economia = newBody(panel, "CuerpoEconomia", inset, currentTab == "Economia"),
		Nombramientos = newBody(panel, "CuerpoNombramientos", inset, currentTab == "Nombramientos"),
		Leyes = newBody(panel, "CuerpoLeyes", inset, currentTab == "Leyes"),
	}
	appointmentsFrame = bodies.Nombramientos

	-- Pestaña Leyes (Max, 14-dic): el Emperador cambia aquí las leyes; el botón
	-- "Leyes" del HUD es solo informativo para todos. Misma lista, con botones.
	local refreshLaws = LawsController.BuildList(bodies.Leyes, true, function()
		return gui ~= nil and gui.Enabled and currentTab == "Leyes"
	end)

	local tabButtons: { [string]: TextButton } = {}
	local function showTab(id: string)
		currentTab = id
		for tabId, tabButton in tabButtons do
			local selected = tabId == id
			local fill = if selected then Theme.TurquoiseDark else Theme.Track
			tabButton.BackgroundColor3 = fill
			tabButton.TextColor3 = Codex.inkOn(fill)
		end
		for bodyId, body in bodies do
			body.Visible = bodyId == id
		end
		if id == "Leyes" then
			refreshLaws()
		elseif id == "Nombramientos" then
			rebuildAppointments()
		end
	end
	for index, tab in TABS do
		local tabButton = Codex.button(Strings.Get(tab.Key), Theme.Track, UDim2.fromOffset(160, 30), function()
			showTab(tab.Id)
		end)
		tabButton.Name = "Pestana" .. tab.Id
		tabButton.Position = UDim2.fromOffset(inset + 2 + (index - 1) * 170, inset + Codex.HEADER + 6)
		tabButton.TextSize = 16
		tabButton.Parent = panel
		tabButtons[tab.Id] = tabButton
	end
	showTab(currentTab)

	-- Pestaña Economía: una tarjeta para el salario, otra para el tributo y otra
	-- para los precios.
	table.clear(refreshers)
	local economy = bodies.Economia

	local salary = card(economy, 1, nil)
	control(salary, 1, "GOV_WAGE", function()
		return Strings.Get("GOV_WAGE_VALUE", { amount = GameState.Get("Wage") or 0 })
	end, function(delta)
		local wage = math.clamp((GameState.Get("Wage") or 0) + delta, Economy.Wage.Min, Economy.Wage.Max)
		send("SetWage", wage)
	end)
	info(salary, 2, function()
		local count = wageRecipients()
		return Strings.Get("GOV_WAGE_BILL", { total = count * (GameState.Get("Wage") or 0), count = count })
	end, function()
		local bill = wageRecipients() * (GameState.Get("Wage") or 0)
		return if bill > (PlayerState.Get(player, "Cacao") or 0) then Theme.Bad else Theme.TextDim
	end)

	local tribute = card(economy, 2, nil)
	control(tribute, 1, "GOV_TAX", function()
		return Strings.Get("GOV_TAX_VALUE", { percent = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5) })
	end, function(delta)
		local percent = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5) + delta
		percent = math.clamp(percent, math.floor(Economy.Tax.Min * 100), math.floor(Economy.Tax.Max * 100))
		send("SetTax", percent / 100)
	end)
	info(tribute, 2, function()
		return Strings.Get("GOV_TRIBUTE", { amount = GameState.Get("TributeRecent") or 0 })
	end)

	local prices = card(economy, 3, "GOV_CARD_PRICES")
	info(prices, 1, function()
		local target = Economy.InflationTarget(GameState.Get("Wage") or 0, GameState.Get("Tax") or 0)
		return Strings.Get("GOV_INFLATION", {
			now = formatIndex(GameState.Get("PriceIndex") or 1),
			target = formatIndex(target),
		})
	end, function()
		local target = Economy.InflationTarget(GameState.Get("Wage") or 0, GameState.Get("Tax") or 0)
		return if target > 1.2 then Theme.Bad else Theme.TextDim
	end)
	label({
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 40),
		Text = Strings.Get("GOV_HELP"),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		TextWrapped = true,
		ZIndex = 3,
		Parent = prices,
	})

	-- Pie fijo (se ve en todas las pestañas): tu cacao y Renunciar al trono.
	make("Frame", {
		Name = "LineaPie",
		BackgroundColor3 = Codex.INK,
		BorderSizePixel = 0,
		Position = UDim2.new(0, inset, 1, -(inset + FOOTER_HEIGHT + 6)),
		Size = UDim2.new(1, -inset * 2, 0, 2),
		ZIndex = 3,
		Parent = panel,
	})
	local footer = make("Frame", {
		Name = "Pie",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(0, inset, 1, -inset),
		Size = UDim2.new(1, -inset * 2, 0, FOOTER_HEIGHT),
		ZIndex = 2,
	})
	footer.Parent = panel
	local textLeft = 0
	if Assets.Cacao ~= nil and Assets.Cacao ~= "" then
		make("ImageLabel", {
			Name = "Cacao",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Image = Assets.Cacao,
			Position = UDim2.fromScale(0, 0.5),
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(26, 26),
			ZIndex = 3,
			Parent = footer,
		})
		textLeft = 32
	end
	local cacao = label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, textLeft, 0.5, 0),
		Size = UDim2.new(1, -(textLeft + 290), 1, 0),
		TextSize = 16,
		ZIndex = 3,
		Parent = footer,
	})
	table.insert(refreshers, function()
		cacao.Text = Strings.Get("GOV_CACAO", { amount = PlayerState.Get(player, "Cacao") or 0 })
	end)

	-- Renunciar: hay que tocar dos veces (la segunda en menos de 4 s).
	local armedAt = 0
	local resign: TextButton
	resign = Codex.button(Strings.Get("GOV_RESIGN"), Codex.SEAL_RED, UDim2.fromOffset(282, 30), function()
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
	resign.Name = "Renunciar"
	resign.AnchorPoint = Vector2.new(1, 0.5)
	resign.Position = UDim2.fromScale(1, 0.5)
	resign.TextSize = 13
	resign.Parent = footer

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function fit()
	if not scale then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- Las plumas sobresalen STONE_OUT por cada lado: también deben caber en pantalla.
	local fullWidth, fullHeight = WIDTH + Kit.STONE_OUT * 2, HEIGHT + Kit.STONE_OUT * 2
	scale.Scale = math.clamp(math.min(view.X * 0.95 / fullWidth, view.Y * 0.92 / fullHeight), 0.4, 1.15)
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
	if recenter then
		recenter() -- siempre sale en el centro, aunque la hayas movido antes
	end
	;(gui :: ScreenGui).Enabled = true
	refresh()
	rebuildAppointments()
end

function EmperorController.Start()
	-- Tecla G: abre y cierra Gobierno (solo el Emperador), además del botón.
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.G then
			EmperorController.Toggle()
		end
	end)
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
