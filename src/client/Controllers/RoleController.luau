--!strict
-- RoleController: menú de roles (botón "Rol" de abajo; Max, 13-dic).
--
-- Lista los roles del imperio en orden de rango: color, nombre, cuántos hay
-- (y el cupo), qué hacen y cómo se consigue cada uno. Marca el tuyo.
-- Desde aquí se compra lo que se compra:
--   Ciudadanos: un Campesino paga la ciudadanía (Economy.Citizenship, 50).
--   Guerreros:  un Ciudadano de 16+ se aliste (Economy.Warrior, 250; PR 36).
-- Los Nobles y Sumos Sacerdotes los nombra el Emperador (ventana Gobierno);
-- el Emperador sale solo (SuccessionService).
--
-- Solo pide (RequestAction); el servidor revisa rol, edad y cacao.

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
local Device = require(script.Parent.Parent.UI.Device)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make

local RoleController = {}

local WIDTH, HEIGHT = 520, 560

type Join = {
	Action: string, -- nombre para RequestAction
	PriceKey: string, -- campo de Config.Economy
	Default: number, -- precio si Config.Economy no lo trae
	From: { [string]: boolean }, -- roles que lo pueden comprar
	MinAgeKey: string?, -- campo de Config.Economy con la edad mínima
	MinAgeDefault: number?,
	ButtonKey: string, -- texto del botón (con {price})
}

-- Roles que se compran desde el menú.
local JOIN: { [string]: Join } = {
	Citizen = {
		Action = "Ciudadania",
		PriceKey = "Citizenship",
		Default = 50,
		From = { Peasant = true },
		ButtonKey = "ROLES_BUY_CITIZEN",
	},
	Warrior = {
		Action = "Alistarse",
		PriceKey = "Warrior",
		Default = 250,
		From = { Citizen = true },
		MinAgeKey = "WarriorMinAge",
		MinAgeDefault = 16,
		ButtonKey = "ROLES_ENLIST",
	},
}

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

-- Roles de esta versión (Config.Features del PR 33 apaga los que no salen).
local function activeRoles(): { any }
	local roles = (Config.Roles :: any).Active or Config.Roles.List
	local result = {}
	for _, role in roles do
		if (role :: any).Enabled ~= false then
			table.insert(result, role)
		end
	end
	return result
end

local function priceOf(join: Join): number
	local base = (Config.Economy :: any)[join.PriceKey]
	if typeof(base) ~= "number" then
		base = join.Default
	end
	-- Mismo redondeo que el servidor (EconomyService.Price).
	local price = math.floor(base * (GameState.Get("PriceIndex") or 1) + 0.5)
	return if base > 0 then math.max(1, price) else price
end

local function minAgeOf(join: Join): number
	local value = if join.MinAgeKey then (Config.Economy :: any)[join.MinAgeKey] else nil
	return if typeof(value) == "number" then value else (join.MinAgeDefault or 0)
end

local function countOf(roleId: string): number
	local count = 0
	for _, other in Players:GetPlayers() do
		if roleIdOf(other) == roleId then
			count += 1
		end
	end
	return count
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

local function text(key: string, args: { [string]: any }?): string?
	if (Strings :: any).Has and not (Strings :: any).Has(key) then
		return nil
	end
	return Strings.Get(key, args)
end

local function build(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "MenuRoles",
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
	panel.Parent = screen

	Kit.label({
		Name = "Titulo",
		FontFace = Theme.FontTitle,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -70, 0, 30),
		Text = Strings.Get("ROLES_TITLE"),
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
		Name = "Lista",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(16, 48),
		ScrollBarImageColor3 = Theme.Gold,
		ScrollBarThickness = 5,
		Size = UDim2.new(1, -26, 1, -60),
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	body.Parent = panel
	list = body

	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

-- Una tarjeta por rol: chip de color, nombre, cuántos hay, qué hace,
-- cómo se consigue y, si aplica, el botón para comprarlo.
local function roleCard(parent: Instance, order: number, role: any, mine: string, age: number)
	local isMine = role.Id == mine
	local card = make("Frame", {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = if isMine then 0.15 else 0.45,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 0),
		ZIndex = 2,
	}, {
		Kit.corner(6),
		make("UIPadding", {
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 6),
		}),
		make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	} :: { any })
	if isMine then
		make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 2 }).Parent =
			card
	end
	-- Franja del color del rol a la izquierda.
	make("Frame", {
		BackgroundColor3 = role.Color,
		BorderSizePixel = 0,
		Position = UDim2.new(0, -12, 0, -6),
		Size = UDim2.new(0, 5, 1, 14),
		ZIndex = 3,
	}).Parent = card

	-- Renglón de arriba: nombre, "Tu rol", cuántos hay.
	local head = make("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 26),
	})
	head.Parent = card
	Kit.label({
		Size = UDim2.new(0.62, 0, 1, 0),
		Text = Strings.Get(role.Name) .. (if isMine then "  ·  " .. Strings.Get("ROLES_YOURS") else ""),
		TextColor3 = if isMine then Theme.Gold else Theme.Text,
		TextSize = 17,
		ZIndex = 3,
	}).Parent = head
	local count = countOf(role.Id)
	Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.38, 0, 1, 0),
		Text = if role.Quota
			then Strings.Get("ROLES_COUNT", { count = count, quota = role.Quota })
			else Strings.Get("ROLES_COUNT_FREE", { count = count }),
		TextColor3 = if role.Quota and count >= role.Quota then Theme.Bad else Theme.TextDim,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	}).Parent = head

	local infoText = text("ROLE_INFO_" .. role.Id)
	local howText = text("ROLE_HOW_" .. role.Id)
	local function paragraph(order2: number, value: string, color: Color3)
		Kit.label({
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order2,
			Size = UDim2.new(1, 0, 0, 18),
			Text = value,
			TextColor3 = color,
			TextSize = 13,
			TextWrapped = true,
			ZIndex = 3,
		}).Parent = card
	end
	if infoText then
		paragraph(2, infoText, Theme.Text)
	end
	paragraph(3, howText or Strings.Get("ROLES_SOON"), Theme.TextDim)

	-- Botón para comprar el rol, solo a quien lo puede comprar.
	local join = JOIN[role.Id]
	if join and join.From[mine] and age >= minAgeOf(join) then
		local price = priceOf(join)
		local enough = (PlayerState.Get(player, "Cacao") or 0) >= price
		local button = make("TextButton", {
			AutoButtonColor = true,
			BackgroundColor3 = if enough then Theme.TurquoiseDark else Theme.Stone,
			BorderSizePixel = 0,
			FontFace = Theme.Font,
			LayoutOrder = 4,
			Size = UDim2.new(0, 260, 0, 30),
			Text = Strings.Get(join.ButtonKey, { price = price }),
			TextColor3 = if enough then Theme.Text else Theme.TextDim,
			TextSize = 14,
			ZIndex = 3,
		}, {
			Kit.corner(5),
			make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.Gold, Thickness = 1 }),
		} :: { any })
		button.Activated:Connect(function()
			-- Si no alcanza, el servidor avisa cuánto falta.
			Remotes.Get("RequestAction"):FireServer(join.Action, {})
		end)
		button.Parent = card
	end
	card.Parent = parent
end

local function rebuild()
	local body = list
	if not body or not (gui and gui.Enabled) then
		return
	end
	for _, child in body:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local mine = roleIdOf(player)
	local age = math.floor(PlayerState.Get(player, "Age") or 0)
	for index, role in activeRoles() do
		roleCard(body, index, role, mine, age)
	end
end

local function fit()
	if not scale then
		return
	end
	Device.fitWindow(gui, scale, WIDTH, HEIGHT, 0, false, fit)
end

function RoleController.Toggle()
	if gui and gui.Enabled then
		close()
		return
	end
	if not gui then
		gui = build()
	end
	fit()
	;(gui :: ScreenGui).Enabled = true
	rebuild()
end

function RoleController.Start()
	local pending = false
	local function later()
		if pending then
			return
		end
		pending = true
		task.delay(0.2, function()
			pending = false
			rebuild()
		end)
	end
	local function watchTeam(other: Player)
		other:GetPropertyChangedSignal("Team"):Connect(later)
	end
	for _, other in Players:GetPlayers() do
		watchTeam(other)
	end
	Players.PlayerAdded:Connect(function(other)
		watchTeam(other)
		later()
	end)
	Players.PlayerRemoving:Connect(function()
		later()
	end)
	task.spawn(function() -- GameState espera a que el servidor cree su carpeta
		GameState.Changed("PriceIndex"):Connect(later)
		PlayerState.Changed(player, "Cacao"):Connect(later)
		PlayerState.Changed(player, "Age"):Connect(later)
	end)
end

return RoleController
