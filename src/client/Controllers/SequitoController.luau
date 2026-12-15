--!strict
-- SequitoController: ventana "Tu séquito" (Max, 14-dic): contratar, dar órdenes
-- y despedir a tus sirvientes y guardias (Config.Sequito, SequitoService).
--
-- Se abre con la tecla K o con el botón "Séquito" junto a Gobierno (lo muestra
-- HudController solo a los roles que pueden tener séquito). Estilo de códice
-- como Gobierno y Leyes (UI/Codex): sale al centro y se mueve arrastrando el
-- título.
--
--   Arriba      qué puede tener tu rol y cuánto cuesta
--   Sirvientes  cada uno con lo que hace y sus órdenes: Seguir, Esperar,
--               Comida (eliges qué trae del Granero), Cosechar, Puesto y
--               Despedir; abajo "Contratar sirviente"
--   Guardias    Escoltar, Vigilar aquí y Despedir; "Contratar guardia"
--   Pie         tu cacao, cuánto cuesta tu séquito por minuto y "Despedir a todos"
--
-- Solo pide; el servidor revisa rol, cupo, cacao y que el sirviente sea tuyo.
-- El séquito llega en el atributo "Sequito" del jugador (JSON).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Sequito = require(Shared.Config.Sequito)
local GameState = require(Shared.GameState)
local PlayerState = require(Shared.PlayerState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Parent.UI.Assets)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)

local Theme = Codex.Theme
local label = Codex.label
local make = Kit.make
local Agriculture = Config.Agriculture

local SequitoController = {}

local WIDTH, HEIGHT = 600, 660
local FOOTER_HEIGHT = 34
local ATTRIBUTE = "Sequito"
local KEY = Enum.KeyCode.K

type Entry = { i: number, k: string, n: string, t: string }

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local recenter: (() -> ())? = nil
local body: ScrollingFrame? = nil
local footerText: TextLabel? = nil
local foodOpen: { [number]: boolean } = {}
local rebuildQueued = false

local function roleId(): string
	local team = player.Team
	if team then
		for _, role in Config.Roles.List do
			if role.Team == team.Name then
				return role.Id
			end
		end
	end
	return Config.Roles.StartingRole
end

local function limits(): Sequito.RoleLimits?
	if not Sequito.Enabled then
		return nil
	end
	return Sequito.LimitsFor(roleId())
end

-- true si tu rol puede tener séquito (para el botón del HUD).
function SequitoController.CanHave(): boolean
	return limits() ~= nil
end

local function entries(): { Entry }
	local raw = player:GetAttribute(ATTRIBUTE)
	if type(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then
		return {}
	end
	local out: { Entry } = {}
	for _, e in decoded :: { any } do
		if type(e) == "table" and type(e.i) == "number" then
			table.insert(out, { i = e.i, k = tostring(e.k), n = tostring(e.n), t = tostring(e.t) })
		end
	end
	return out
end

local function send(data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer("Sequito", data)
end

local function costText(cost: number): string
	return if cost <= 0 then Strings.Get("SEQ_COST_FREE") else Strings.Get("SEQ_COST_MIN", { cost = cost })
end

local function taskText(code: string): string
	local key = "SEQ_TASK_" .. string.upper(code)
	return if Strings.Has(key) then Strings.Get(key) else code
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

local function counter(): () -> number
	local n = 0
	return function(): number
		n += 1
		return n
	end
end

-- Tarjeta de papel con contorno de tinta que crece con su contenido (como en Gobierno).
local function card(parent: Instance, order: number, title: string?): Frame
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
	if title then
		label({
			FontFace = Theme.FontTitle,
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 26),
			Text = title,
			TextColor3 = Codex.SEAL_RED,
			TextSize = 20,
			ZIndex = 3,
			Parent = frame,
		})
	end
	return frame
end

local function row(parent: Instance, order: number, height: number): Frame
	local frame = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
	})
	frame.Parent = parent
	return frame
end

local function note(parent: Instance, order: number, text: string, height: number?)
	label({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height or 20),
		Text = text,
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
		Parent = parent,
	})
end

-- Fila de botones del mismo ancho. Cada botón: { texto, relleno, al tocar }.
local function buttonRow(parent: Instance, order: number, buttons: { { any } })
	local line = row(parent, order, 30)
	local width = 1 / #buttons
	for index, spec in buttons do
		local hit = Codex.button(spec[1], spec[2], UDim2.new(width, -4, 0, 28), spec[3])
		hit.Position = UDim2.new(width * (index - 1), 0, 0, 1)
		hit.TextSize = 13
		hit.Parent = line
	end
end

-- Nombre en tinta y lo que está haciendo, en la misma línea.
local function memberHeader(parent: Instance, order: number, entry: Entry)
	local line = row(parent, order, 24)
	label({
		FontFace = Theme.FontTitle,
		Size = UDim2.new(0.4, 0, 1, 0),
		Text = entry.n,
		TextSize = 19,
		ZIndex = 3,
		Parent = line,
	})
	label({
		Position = UDim2.fromScale(0.4, 0),
		Size = UDim2.new(0.6, 0, 1, 0),
		Text = taskText(entry.t),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = line,
	})
end

local function fill(active: boolean): Color3
	return if active then Theme.TurquoiseDark else Codex.PAPER_DARK
end

-- Opciones de comida del Granero (lo que vende hecho de cada cultivo).
local function foodChooser(parent: Instance, nextIn: () -> number, id: number)
	note(parent, nextIn(), Strings.Get("SEQ_FOOD_PICK", { n = Sequito.Tasks.Fetch.Amount }))
	local buttons = {}
	local index = GameState.Get("PriceIndex") or 1
	for _, crop in Agriculture.Crops do
		local item = Agriculture.ItemsById[crop.Food]
		if item then
			local stock = GameState.Get("Granero" .. crop.Id) or 0
			local price = math.ceil(crop.PortionPrice * index)
			local text = if stock > 0
				then Strings.Get("SEQ_FOOD_OPTION", { item = Strings.Get(item.Short), price = price })
				else Strings.Get("SEQ_FOOD_NONE_LEFT", { item = Strings.Get(item.Short) })
			table.insert(buttons, {
				text,
				if stock > 0 then Theme.TurquoiseDark else Codex.PAPER_DARK,
				function()
					foodOpen[id] = nil
					send({ op = "orden", id = id, orden = "comida", item = item.Id })
				end,
			})
		end
	end
	buttonRow(parent, nextIn(), buttons)
end

local function rebuild()
	local frame = body
	if not frame or not (gui and gui.Enabled) then
		return
	end
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local nextOrder = counter()
	local lim = limits()

	-- Qué te toca por tu rol.
	local info = card(frame, nextOrder(), nil)
	if not lim then
		note(info, 1, Strings.Get("SEQ_INFO_NONE"), 40)
		return
	end
	local parts = {}
	if lim.Servants > 0 then
		table.insert(parts, if lim.Servants == 1 then Strings.Get("SEQ_COUNT_SERVANT_1") else Strings.Get("SEQ_COUNT_SERVANTS", { n = lim.Servants }))
	end
	if lim.Guards > 0 then
		table.insert(parts, if lim.Guards == 1 then Strings.Get("SEQ_COUNT_GUARD_1") else Strings.Get("SEQ_COUNT_GUARDS", { n = lim.Guards }))
	end
	local list = if #parts == 2 then Strings.Get("SEQ_AND", { a = parts[1], b = parts[2] }) else parts[1]
	local roleName = Strings.Get(Config.Roles.ById[roleId()].Name)
	note(
		info,
		1,
		if lim.CostPerMinute <= 0
			then Strings.Get("SEQ_INFO_FREE", { role = roleName, list = list })
			else Strings.Get("SEQ_INFO_PAID", { role = roleName, list = list, cost = lim.CostPerMinute }),
		40
	)
	note(info, 2, Strings.Get("SEQ_INFO_RULES"), 36)

	local all = entries()
	local servants, guards = {}, {}
	for _, e in all do
		if e.k == "G" then
			table.insert(guards, e)
		else
			table.insert(servants, e)
		end
	end

	if lim.Servants > 0 then
		local box = card(frame, nextOrder(), Strings.Get("SEQ_SERVANTS_TITLE", { count = #servants, max = lim.Servants }))
		local nextIn = counter()
		if #servants == 0 then
			note(box, nextIn(), Strings.Get("SEQ_NONE_YET"))
		end
		for _, e in servants do
			local id = e.i
			memberHeader(box, nextIn(), e)
			buttonRow(box, nextIn(), {
				{ Strings.Get("SEQ_ORDER_FOLLOW"), fill(e.t == "follow"), function()
					send({ op = "orden", id = id, orden = "seguir" })
				end },
				{ Strings.Get("SEQ_ORDER_WAIT"), fill(e.t == "wait"), function()
					send({ op = "orden", id = id, orden = "esperar" })
				end },
				{ Strings.Get("SEQ_ORDER_FOOD"), fill(e.t == "fetch" or e.t == "carry" or foodOpen[id] == true), function()
					foodOpen[id] = if foodOpen[id] then nil else true
					rebuild()
				end },
				{ Strings.Get("SEQ_ORDER_HARVEST"), fill(e.t == "harvest"), function()
					send({ op = "orden", id = id, orden = "cosechar" })
				end },
				{ Strings.Get("SEQ_ORDER_STALL"), fill(e.t == "stall"), function()
					send({ op = "orden", id = id, orden = "puesto" })
				end },
				{ Strings.Get("SEQ_ORDER_FIRE"), Codex.SEAL_RED, function()
					send({ op = "despedir", id = id })
				end },
			})
			if foodOpen[id] then
				foodChooser(box, nextIn, id)
			end
		end
		if #servants < lim.Servants then
			local hire = Codex.button(
				Strings.Get("SEQ_HIRE_SERVANT", { cost = costText(lim.CostPerMinute) }),
				Theme.TurquoiseDark,
				UDim2.new(1, 0, 0, 32),
				function()
					send({ op = "contratar", tipo = "Sirviente" })
				end
			)
			hire.LayoutOrder = nextIn()
			hire.TextSize = 15
			hire.Parent = box
		end
	end

	if lim.Guards > 0 then
		local box = card(frame, nextOrder(), Strings.Get("SEQ_GUARDS_TITLE", { count = #guards, max = lim.Guards }))
		local nextIn = counter()
		if #guards == 0 then
			note(box, nextIn(), Strings.Get("SEQ_NONE_YET"))
		end
		for _, e in guards do
			local id = e.i
			memberHeader(box, nextIn(), e)
			buttonRow(box, nextIn(), {
				{ Strings.Get("SEQ_ORDER_ESCORT"), fill(e.t == "escort"), function()
					send({ op = "orden", id = id, orden = "escoltar" })
				end },
				{ Strings.Get("SEQ_ORDER_GUARD"), fill(e.t == "guard"), function()
					send({ op = "orden", id = id, orden = "vigilar" })
				end },
				{ Strings.Get("SEQ_ORDER_FIRE"), Codex.SEAL_RED, function()
					send({ op = "despedir", id = id })
				end },
			})
		end
		if #guards < lim.Guards then
			local hire = Codex.button(
				Strings.Get("SEQ_HIRE_GUARD", { cost = costText(lim.CostPerMinute) }),
				Theme.TurquoiseDark,
				UDim2.new(1, 0, 0, 32),
				function()
					send({ op = "contratar", tipo = "Guardia" })
				end
			)
			hire.LayoutOrder = nextIn()
			hire.TextSize = 15
			hire.Parent = box
		end
	end
end

local function refreshFooter()
	local text = footerText
	if not text then
		return
	end
	local lim = limits()
	local cacao = PlayerState.Get(player, "Cacao") or 0
	local count = #entries()
	local cost = if lim then lim.CostPerMinute * count else 0
	text.Text = if cost > 0
		then Strings.Get("SEQ_FOOTER", { cacao = cacao, cost = cost })
		else Strings.Get("SEQ_FOOTER_FREE", { cacao = cacao })
	text.TextColor3 = if cost > 0 and cacao < cost then Theme.Bad else Codex.INK
end

-- Varios cambios seguidos (tareas, cacao) se dibujan una sola vez.
local function queueRebuild()
	if rebuildQueued then
		return
	end
	rebuildQueued = true
	task.defer(function()
		rebuildQueued = false
		rebuild()
		refreshFooter()
	end)
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Sequito",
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
	local inset = Codex.window(panel)
	panel.Parent = screen
	local handle = Codex.header(panel, inset, Strings.Get("SEQ_TITLE"), close)
	recenter = Kit.draggable(panel, handle, screen)

	local top = inset + Codex.HEADER + 6
	local scroll = make("ScrollingFrame", {
		Name = "Cuerpo",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(inset, top),
		ScrollBarImageColor3 = Codex.SEAL_RED,
		ScrollBarThickness = 6,
		Size = UDim2.new(1, -inset * 2, 1, -(top + inset + FOOTER_HEIGHT + 12)),
		ZIndex = 2,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	scroll.Parent = panel
	body = scroll

	-- Pie fijo: tu cacao, lo que cuesta tu séquito y "Despedir a todos".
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
	footerText = label({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, textLeft, 0.5, 0),
		Size = UDim2.new(1, -(textLeft + 200), 1, 0),
		TextSize = 14,
		TextWrapped = true,
		ZIndex = 3,
		Parent = footer,
	})

	-- Despedir a todos: hay que tocar dos veces (la segunda en menos de 4 s).
	local armedAt = 0
	local fireAll: TextButton
	fireAll = Codex.button(Strings.Get("SEQ_FIRE_ALL"), Codex.SEAL_RED, UDim2.fromOffset(190, 30), function()
		if os.clock() - armedAt <= 4 then
			armedAt = 0
			fireAll.Text = Strings.Get("SEQ_FIRE_ALL")
			send({ op = "despedirTodos" })
			return
		end
		armedAt = os.clock()
		fireAll.Text = Strings.Get("SEQ_FIRE_ALL_CONFIRM")
		task.delay(4.2, function()
			if armedAt ~= 0 and os.clock() - armedAt > 4 then
				fireAll.Text = Strings.Get("SEQ_FIRE_ALL")
			end
		end)
	end)
	fireAll.Name = "DespedirTodos"
	fireAll.AnchorPoint = Vector2.new(1, 0.5)
	fireAll.Position = UDim2.fromScale(1, 0.5)
	fireAll.TextSize = 13
	fireAll.Parent = footer

	screen.Parent = player:WaitForChild("PlayerGui")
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

function SequitoController.Toggle()
	if gui and gui.Enabled then
		close()
		return
	end
	if not gui then
		gui = build()
	end
	fit()
	if recenter then
		recenter() -- siempre sale en el centro
	end
	table.clear(foodOpen)
	;(gui :: ScreenGui).Enabled = true
	rebuild()
	refreshFooter()
end

function SequitoController.Start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == KEY then
			SequitoController.Toggle()
		end
	end)
	player:GetAttributeChangedSignal(ATTRIBUTE):Connect(queueRebuild)
	player:GetPropertyChangedSignal("Team"):Connect(queueRebuild)
	PlayerState.Changed(player, "Cacao"):Connect(refreshFooter)
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		GameState.Changed("PriceIndex"):Connect(function()
			if next(foodOpen) then
				queueRebuild()
			end
		end)
	end)
end

return SequitoController
