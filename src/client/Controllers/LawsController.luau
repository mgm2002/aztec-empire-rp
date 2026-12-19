--!strict
-- LawsController: ventana "Leyes del Imperio" (Max, 14-dic).
--
-- La abre cualquier jugador con el botón "Leyes" de abajo a la derecha
-- (HudController) o con la tecla L. Es solo informativa: muestra todas las leyes
-- (Config.Laws) en grupos con su contador ("3 de 9 en efecto"), cada una con su
-- estado (activa / no activa, o "Bloqueada" si todavía no sale). Arriba salen el
-- tipo de gobierno y "Lo que rige hoy". Nadie las cambia desde aquí.
--
-- El Emperador las cambia en la pestaña "Leyes" de su ventana Gobierno
-- (EmperorController), que usa la misma lista con botones: BuildList(…, true).
-- Una ley cada 4 minutos; el tiempo que falta sale arriba de la lista.
--
-- Estilo de códice (Max, 14-dic: "que se apegue más al branding"): marco de
-- piedra con plumas, hoja de amate, tinta y rojo sello, el mismo de Gobierno
-- (UI/Codex).
--
-- Solo pide; LawService revisa que sea el Emperador, que la ley no esté
-- bloqueada y que haya pasado la espera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local CrimeRules = require(Shared.CrimeRules)
local LawState = require(Shared.LawState)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local Kit = require(script.Parent.Parent.UI.Kit)
local Device = require(script.Parent.Parent.UI.Device)

local Theme = Codex.Theme
local label = Codex.label
local make = Kit.make
local Laws = Config.Laws

type Law = typeof(Laws.List[1])

local LawsController = {}

local WIDTH, HEIGHT = 640, 600
local ROW_HEIGHT = 84
local BUTTON_WIDTH = 120

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local scale: UIScale? = nil
local refreshWindow: (() -> ())? = nil

local function isEmperor(): boolean
	local emperorId = GameState.Get("EmperorUserId")
	return (emperorId ~= 0 and emperorId == player.UserId)
		or (player.Team ~= nil and player.Team.Name == Config.Roles.ById.Emperor.Team)
end

-- Segundos que faltan para que el Emperador pueda cambiar otra ley.
local function secondsLeft(): number
	local nextAt = GameState.Get("LawsNextChange")
	local at = if type(nextAt) == "number" then nextAt else 0
	return math.max(0, at - Workspace:GetServerTimeNow())
end

local function formatTime(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

-- Roles que pagan tributo según su ley (el Emperador nunca se cobra a sí mismo).
local TRIBUTE_ROLES = {
	{ law = "TributeCitizens", name = "LAW_PLURAL_CITIZENS" },
	{ law = "TributePeasants", name = "LAW_PLURAL_PEASANTS" },
	{ law = "TributePriests", name = "LAW_PLURAL_PRIESTS" },
	{ law = "TributeWarriors", name = "LAW_PLURAL_WARRIORS" },
	{ law = "TributeNobles", name = "LAW_PLURAL_NOBLES" },
}

-- "a", "a y b", "a, b y c".
local function joinNames(names: { string }): string
	if #names <= 1 then
		return names[1] or ""
	end
	return table.concat(names, ", ", 1, #names - 1) .. " " .. Strings.Get("LAW_AND") .. " " .. names[#names]
end

-- Cuántas leyes de un grupo están en efecto (activas y ya disponibles) y cuántas hay.
local function groupCount(group: string): (number, number)
	local on, total = 0, 0
	for _, law in Laws.List do
		if law.Group == group then
			total += 1
			if law.Live and LawState.IsOn(law.Id) then
				on += 1
			end
		end
	end
	return on, total
end

-- Título del grupo con su contador a la derecha ("3 de 9 en efecto"; idea de Ancient Egypt RP).
local function addGroupHeader(parent: Instance, order: number, key: string, refreshers: { () -> () })
	local header = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 32),
		ZIndex = 2,
	})
	label({
		FontFace = Theme.FontTitle,
		Size = UDim2.new(1, -170, 1, 0),
		Text = Strings.Get(key),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 22,
		ZIndex = 3,
		Parent = header,
	})
	local count = label({
		AnchorPoint = Vector2.new(1, 0.5),
		FontFace = Theme.FontRegular,
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(165, 20),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = header,
	})
	table.insert(refreshers, function()
		local on, total = groupCount(key)
		count.Text = Strings.Get("LAW_COUNT", { on = on, total = total })
	end)
	header.Parent = parent
end

-- Recuadro de papel con contorno de tinta, como las filas de las leyes.
local function paperBox(order: number, height: number?): Frame
	return make("Frame", {
		AutomaticSize = if height then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Track,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height or 0),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Codex.INK, Thickness = 1.5 }),
	})
end

-- Tarjeta "Tipo de gobierno" (Max, 14-dic): Monarquía absoluta, Consejo o voto del pueblo.
local function addGovernmentCard(parent: Instance, order: number, refreshers: { () -> () })
	local card = paperBox(order, 84)
	label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 16),
		Text = Strings.Get("LAW_GOV_LABEL"),
		TextColor3 = Theme.TextDim,
		TextSize = 12,
		ZIndex = 3,
		Parent = card,
	})
	local name = label({
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(12, 22),
		Size = UDim2.new(1, -24, 0, 32),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 26,
		ZIndex = 3,
		Parent = card,
	})
	local desc = label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(12, 58),
		Size = UDim2.new(1, -24, 0, 20),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		ZIndex = 3,
		Parent = card,
	})
	card.Parent = parent
	table.insert(refreshers, function()
		local kind = if LawState.IsOn("CouncilGovernment")
			then "COUNCIL"
			elseif LawState.IsOn("PeopleVote") then "PEOPLE"
			else "ABSOLUTE"
		name.Text = Strings.Get("LAW_GOV_" .. kind)
		desc.Text = Strings.Get("LAW_GOV_" .. kind .. "_DESC")
	end)
end

-- Tarjeta "Lo que rige hoy": consejos cortos que salen de las leyes en efecto,
-- como "Todo el tributo va al Emperador" (Max, 14-dic).
local function addTipsCard(parent: Instance, order: number, refreshers: { () -> () })
	local card = paperBox(order, nil)
	make("UIPadding", {
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 8),
		Parent = card,
	})
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card })
	label({
		FontFace = Theme.FontTitle,
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 24),
		Text = Strings.Get("LAW_TIPS_TITLE"),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 18,
		ZIndex = 3,
		Parent = card,
	})
	local lines: { TextLabel } = {}
	for index = 1, 8 do
		lines[index] = label({
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 18),
			TextSize = 13,
			TextTruncate = Enum.TextTruncate.None,
			TextWrapped = true,
			ZIndex = 3,
			Parent = card,
		})
	end
	card.Parent = parent
	table.insert(refreshers, function()
		local pays, exempt = {}, {}
		for _, entry in TRIBUTE_ROLES do
			table.insert(if LawState.IsOn(entry.law) then pays else exempt, Strings.Get(entry.name))
		end
		lines[1].Text = Strings.Get("LAW_TIP_TRIBUTE_RATE", { percent = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5) })
		lines[2].Text = if #pays > 0 then Strings.Get("LAW_TIP_PAYERS", { roles = joinNames(pays) }) else Strings.Get("LAW_TIP_NOBODY_PAYS")
		lines[3].Text = if #exempt > 0 then Strings.Get("LAW_TIP_EXEMPT", { roles = joinNames(exempt) }) else ""
		lines[3].Visible = #exempt > 0
		lines[4].Text = Strings.Get(if LawState.IsOn("PeasantCitizenship") then "LAW_TIP_CITIZENSHIP_ON" else "LAW_TIP_CITIZENSHIP_OFF")
		lines[5].Text = Strings.Get(if LawState.IsOn("WarriorEnlistment") then "LAW_TIP_ENLIST_ON" else "LAW_TIP_ENLIST_OFF")
		lines[6].Text = Strings.Get(if LawState.IsOn("OpenImperialGrounds") then "LAW_TIP_GROUNDS_ON" else "LAW_TIP_GROUNDS_OFF")
		lines[7].Text = Strings.Get(if LawState.IsOn("Curfew") then "LAW_TIP_CURFEW_ON" else "LAW_TIP_CURFEW_OFF")
		lines[8].Text = Strings.Get(if LawState.IsOn("LegalProtest") then "LAW_TIP_PROTEST_ON" else "LAW_TIP_PROTEST_OFF")
	end)
end

-- Tarjeta "Tributo sobre las ventas" (Maxi, 17-dic): el porcentaje que cobra el
-- Emperador lo fija una ley, de 10 a 30 % (Config.Economy.Tax.Steps). Todos ven el
-- porcentaje; el Emperador ve los botones (comparten la espera de las demás leyes).
local function addTaxCard(parent: Instance, order: number, editable: boolean, refreshers: { () -> () })
	local steps = Config.Economy.Tax.Steps
	local card = paperBox(order, if editable then 104 else 66)
	label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -150, 0, 18),
		Text = Strings.Get("LAW_TAX_RATE"),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		ZIndex = 3,
		Parent = card,
	})
	local value = label({
		AnchorPoint = Vector2.new(1, 0),
		FontFace = Theme.FontTitle,
		Position = UDim2.new(1, -12, 0, 2),
		Size = UDim2.fromOffset(130, 30),
		TextColor3 = Codex.SEAL_RED,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = card,
	})
	label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(12, 26),
		Size = UDim2.new(1, -150, 0, 34),
		Text = Strings.Get("LAW_TAX_RATE_DESC"),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
		Parent = card,
	})
	local buttons: { [number]: TextButton } = {}
	if editable then
		local strip = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 68),
			Size = UDim2.new(1, -24, 0, 28),
			ZIndex = 3,
		})
		strip.Parent = card
		for index, rate in steps do
			local percent = math.floor(rate * 100 + 0.5)
			local hit = Codex.button(`{percent}%`, Theme.TurquoiseDark, UDim2.new(1 / #steps, -6, 1, 0), function()
				Remotes.Get("RequestAction"):FireServer("Tributo", { percent = percent })
			end)
			hit.Position = UDim2.new((index - 1) / #steps, 0, 0, 0)
			hit.TextSize = 15
			hit.Parent = strip
			buttons[index] = hit
		end
	end
	card.Parent = parent
	table.insert(refreshers, function()
		local current = math.floor((GameState.Get("Tax") or 0) * 100 + 0.5)
		value.Text = `{current}%`
		local waiting = secondsLeft() > 0
		for index, hit in buttons do
			local isCurrent = math.floor(steps[index] * 100 + 0.5) == current
			local fill = if isCurrent then Codex.SEAL_RED elseif waiting then Codex.PAPER_DARK else Theme.TurquoiseDark
			hit.BackgroundColor3 = fill
			hit.TextColor3 = if waiting and not isCurrent then Theme.TextDim else Codex.inkOn(fill)
		end
	end)
end

local function addRow(parent: Instance, order: number, law: Law, editable: boolean, refreshers: { () -> () })
	local textWidth = -(BUTTON_WIDTH + 30)
	local row = make("Frame", {
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = if law.Live then 0 else 0.45,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
		ZIndex = 2,
	}, {
		Kit.corner(4),
		make("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Codex.INK,
			Thickness = 1.5,
			Transparency = if law.Live then 0 else 0.5,
		}),
	})

	-- Nombre: la letra de códice es ancha; los nombres largos se achican un poco
	-- (hasta 11) en vez de cortarse con "…".
	local nameLabel = label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, textWidth, 0, 20),
		Text = Strings.Get(law.Key),
		TextColor3 = if law.Live then Codex.INK else Theme.TextDim,
		TextScaled = true,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
		Parent = row,
	})
	make("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 11, Parent = nameLabel })
	label({
		FontFace = Theme.FontRegular,
		Position = UDim2.fromOffset(10, 28),
		Size = UDim2.new(1, textWidth, 0, 52),
		Text = Strings.Get(law.Key .. "_DESC"),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
		Parent = row,
	})

	local status = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 6),
		Size = UDim2.fromOffset(BUTTON_WIDTH, 22),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = row,
	})

	-- Ley con candado: abajo a la derecha dice cuándo sale.
	if not law.Live then
		label({
			AnchorPoint = Vector2.new(1, 1),
			FontFace = Theme.FontRegular,
			Position = UDim2.new(1, -10, 1, -8),
			Size = UDim2.fromOffset(BUTTON_WIDTH, 26),
			Text = Strings.Get(law.SoonKey or "LAW_SOON"),
			TextColor3 = Theme.TextDim,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = row,
		})
	end

	-- Botón del Emperador (solo en la pestaña Leyes del Gobierno).
	local button: TextButton? = nil
	if editable and law.Live then
		local newButton = Codex.button("", Theme.TurquoiseDark, UDim2.fromOffset(BUTTON_WIDTH, 26), function()
			Remotes.Get("RequestAction"):FireServer("Ley", { id = law.Id, value = not LawState.IsOn(law.Id) })
		end)
		newButton.AnchorPoint = Vector2.new(1, 1)
		newButton.Position = UDim2.new(1, -10, 1, -8)
		newButton.Parent = row
		button = newButton
	end

	-- Botón Protestar (ley LegalProtest, ProtestService): en la ventana Leyes, para
	-- todos menos el Emperador.
	if not editable and law.Id == "LegalProtest" then
		local protestButton = Codex.button("", Theme.TurquoiseDark, UDim2.fromOffset(BUTTON_WIDTH, 26), function()
			Remotes.Get("RequestAction"):FireServer("Protesta", { on = player:GetAttribute("Protestando") ~= true })
		end)
		protestButton.AnchorPoint = Vector2.new(1, 1)
		protestButton.Position = UDim2.new(1, -10, 1, -8)
		protestButton.Parent = row
		table.insert(refreshers, function()
			local protesting = player:GetAttribute("Protestando") == true
			-- Sin crimen, con la ley apagada no se puede; con crimen sí (y te buscan).
			local banned = not protesting and not LawState.IsOn(law.Id) and not CrimeRules.Enabled()
			protestButton.Visible = not isEmperor()
			protestButton.Text = Strings.Get(
				if protesting then "PROTEST_BUTTON_STOP" elseif banned then "PROTEST_BUTTON_BANNED" else "PROTEST_BUTTON"
			)
			local fill = if banned then Codex.PAPER_DARK elseif protesting then Codex.SEAL_RED else Theme.TurquoiseDark
			protestButton.BackgroundColor3 = fill
			protestButton.TextColor3 = if banned then Theme.TextDim else Codex.inkOn(fill)
		end)
	end

	table.insert(refreshers, function()
		if law.Live then
			local on = LawState.IsOn(law.Id)
			status.Text = Strings.Get(if on then "LAW_ON" else "LAW_OFF")
			status.TextColor3 = if on then Theme.Good else Theme.Bad
			if button then
				button.Text = Strings.Get(if on then "LAW_DISABLE" else "LAW_ENABLE")
				-- Mientras corre la espera el botón se ve apagado (el servidor avisa al tocarlo).
				local waiting = secondsLeft() > 0
				local fill = if waiting then Codex.PAPER_DARK else Theme.TurquoiseDark
				button.BackgroundColor3 = fill
				button.TextColor3 = if waiting then Theme.TextDim else Codex.inkOn(fill)
			end
		else
			status.Text = Strings.Get("LAW_LOCKED")
			status.TextColor3 = Theme.TextDim
		end
	end)
	row.Parent = parent
end

-- Arma la lista de leyes (aviso, tipo de gobierno, consejos y los grupos) dentro de `parent`, que debe
-- tener un UIListLayout. editable = con los botones del Emperador. isShown dice si
-- la lista está a la vista (el contador de la espera solo corre entonces).
-- Devuelve la función que la refresca.
function LawsController.BuildList(parent: Instance, editable: boolean, isShown: () -> boolean): () -> ()
	local refreshers: { () -> () } = {}

	-- Aviso: cuánto falta para cambiar otra ley (Emperador) o quién las cambia.
	-- Crece hacia abajo si ocupa 2 líneas, para no encimarse con la tarjeta de abajo.
	local hint = label({
		AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = Theme.FontRegular,
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 20),
		TextColor3 = Theme.TextDim,
		TextSize = 14,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
	})
	hint.Parent = parent
	table.insert(refreshers, function()
		if editable then
			local left = secondsLeft()
			hint.Text = if left > 0
				then Strings.Get("LAW_COOLDOWN_WAIT", { time = formatTime(left) })
				else Strings.Get("LAW_COOLDOWN_READY")
			hint.TextColor3 = if left > 0 then Theme.TextDim else Theme.Good
		else
			hint.Text = Strings.Get(if isEmperor() then "LAW_HINT_EMPEROR" else "LAW_HINT_PUBLIC")
			hint.TextColor3 = Theme.TextDim
		end
	end)

	-- Botón Justicia (perdonar y condenar; desde el 1 ene): solo para quien su ley lo permite.
	if not editable then
		local justice = Codex.button(Strings.Get("JUSTICE_OPEN"), Codex.SEAL_RED, UDim2.fromOffset(160, 30), function()
			require(script.Parent.JusticeController).Toggle()
		end)
		justice.LayoutOrder = 1
		justice.Parent = parent
		table.insert(refreshers, function()
			local team = player.Team
			local roleId = Config.Roles.StartingRole
			for _, role in Config.Roles.List do
				if team and role.Team == team.Name then
					roleId = role.Id
				end
			end
			justice.Visible = CrimeRules.CanJudge(roleId)
		end)
	end

	-- Tipo de gobierno y consejos arriba; luego los grupos de leyes.
	addGovernmentCard(parent, 2, refreshers)
	addTipsCard(parent, 3, refreshers)
	local order = 3
	for _, group in Laws.Groups do
		order += 1
		addGroupHeader(parent, order, group, refreshers)
		if group == "LAW_GROUP_TRIBUTE" then
			order += 1
			addTaxCard(parent, order, editable, refreshers)
		end
		for _, law in Laws.List do
			if law.Group == group then
				order += 1
				addRow(parent, order, law, editable, refreshers)
			end
		end
	end

	local function refresh()
		for _, fn in refreshers do
			fn()
		end
	end
	refresh()

	-- Se refresca con cada cambio de ley o de Emperador, y cada segundo mientras
	-- se ve (la cuenta atrás de la espera).
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		for _, law in Laws.List do
			LawState.Changed(law.Id):Connect(function()
				if isShown() then
					refresh()
				end
			end)
		end
		for _, name in { "LawsNextChange", "EmperorUserId", "Tax" } do
			GameState.Changed(name):Connect(function()
				if isShown() then
					refresh()
				end
			end)
		end
	end)
	for _, signal in { player:GetPropertyChangedSignal("Team"), player:GetAttributeChangedSignal("Protestando") } do
		signal:Connect(function()
			if isShown() then
				refresh()
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			if isShown() then
				refresh()
			end
		end
	end)

	return refresh
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "Leyes",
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
	-- Marco de piedra con plumas y hoja de amate (Max, 14-dic).
	local inset = Codex.window(panel)
	panel.Parent = screen
	Codex.header(panel, inset, Strings.Get("LAW_TITLE"), close)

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

	refreshWindow = LawsController.BuildList(body, false, function()
		return gui ~= nil and gui.Enabled
	end)
	return screen
end

local function fit()
	if not scale then
		return
	end
	-- Las plumas sobresalen STONE_OUT por cada lado: también deben caber en
	-- pantalla. Cuerpo = lista con scroll: en pantallas bajas se hace menos alta.
	Device.fitWindow(gui, scale, WIDTH, HEIGHT, Kit.STONE_OUT, true, fit)
end

function LawsController.Toggle()
	if gui and gui.Enabled then
		close()
		return
	end
	if not gui then
		local screen = build()
		screen.Parent = player:WaitForChild("PlayerGui")
		gui = screen
	end
	fit()
	;(gui :: ScreenGui).Enabled = true
	if refreshWindow then
		refreshWindow()
	end
end

function LawsController.Start()
	-- Tecla L: abre y cierra la ventana (además del botón "Leyes" del HUD).
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			LawsController.Toggle()
		end
	end)
end

return LawsController
