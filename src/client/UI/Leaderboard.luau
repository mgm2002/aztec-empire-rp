--!strict
-- Tabla de jugadores de arriba a la derecha (reemplaza la de Roblox),
-- como un leaderboard clásico (pedido de Max): columnas Jugador, Edad y
-- Cacao, y los jugadores agrupados bajo el nombre de su rol (Emperador
-- primero, en el orden de Config.Roles).
--
--   * con imagen (Assets.Leaderboard): la ventana de piedra de Max con
--     plumas solo del lado izquierdo; la lista va dentro de la piedra.
--   * dibujada (sin imagen): panel de piedra por código (UI/Kit).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local PlayerState = require(Shared.PlayerState)
local Strings = require(Shared.Strings)
local Assets = require(script.Parent.Assets)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local make = Kit.make

export type Leaderboard = {
	Frame: GuiObject,
	Scale: UIScale,
	BaseSize: Vector2,
}

-- Medidas tomadas sobre la imagen recortada de Max (1755 x 1906).
local IMAGE_W, IMAGE_H = 1755, 1906
local INNER = { 270, 270, 1650, 1620 } -- piedra lisa dentro de las grecas
local BASE_WIDTH = 300
local ROW_HEIGHT = 22
local ROLE_HEIGHT = 16
local HEADER_HEIGHT = 20

local roleByTeam: { [string]: any } = {}
for _, role in Config.Roles.List do
	roleByTeam[role.Team] = role
end

-- Mayúsculas con acentos ("Guerreros Águila" -> "GUERREROS ÁGUILA");
-- string.upper no toca las letras acentuadas.
local ACCENTS: { [string]: string } = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ü"] = "Ü", ["ñ"] = "Ñ" }
local function upper(text: string): string
	local result = string.upper(text)
	for lower, capital in ACCENTS do
		result = string.gsub(result, lower, capital)
	end
	return result
end

-- Nombre del rol en mayúsculas (Max: "EMPERADOR AZTECA"); si trae algo
-- entre paréntesis se quita porque la tabla es angosta.
local function shortRole(key: string): string
	local name = Strings.Get(key)
	return upper(string.match(name, "^(.-)%s*%(") or name)
end

local function roleOf(player: Player): any
	local team = player.Team
	return (if team then roleByTeam[team.Name] else nil) or Config.Roles.ById[Config.Roles.StartingRole]
end

local function formatNumber(value: number): string
	local text = tostring(math.floor(math.abs(value)))
	local count: number
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return if value < 0 then "-" .. text else text
end

-- Columnas: Jugador | Edad | Cacao (fracción del ancho de la lista).
local COLUMNS = {
	{ Name = "Player", Key = "LEADERBOARD_PLAYER", X = 0, W = 0.52, Align = Enum.TextXAlignment.Left },
	{ Name = "Age", Key = "LEADERBOARD_AGE", X = 0.52, W = 0.18, Align = Enum.TextXAlignment.Center },
	{ Name = "Cacao", Key = "LEADERBOARD_CACAO", X = 0.70, W = 0.30, Align = Enum.TextXAlignment.Right },
}

-- Fila de columnas: los títulos (arriba) o los datos de un jugador.
local function newColumnsRow(height: number, textSize: number, color: Color3?): Frame
	local row = make("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height),
		ZIndex = 3,
	}, { Kit.corner(4) })
	for _, column in COLUMNS do
		Kit.label({
			Name = column.Name,
			Position = UDim2.new(column.X, 5, 0, 0),
			Size = UDim2.new(column.W, -10, 1, 0),
			TextColor3 = color or (if column.Name == "Cacao" then Theme.Gold else Theme.Text),
			TextSize = textSize,
			TextXAlignment = column.Align,
			ZIndex = 4,
		}).Parent = row
	end
	return row
end

-- Encabezado de grupo con el nombre del rol, como los equipos de un
-- leaderboard clásico.
local function newRoleRow(role: any): Frame
	return make("Frame", {
		BackgroundColor3 = role.Color,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, ROLE_HEIGHT),
		ZIndex = 3,
	}, {
		Kit.corner(4),
		Kit.label({
			Name = "Role",
			Position = UDim2.fromOffset(5, 0),
			Size = UDim2.new(1, -10, 1, 0),
			Text = shortRole(role.Name),
			TextSize = 12,
			TextStrokeTransparency = 0.2,
			ZIndex = 4,
		}),
	} :: { any })
end

local Leaderboard = {}

function Leaderboard.new(): Leaderboard
	local scale = make("UIScale", {})
	local frame: GuiObject
	local base: Vector2
	local content: Frame

	if Assets.Leaderboard ~= "" then
		base = Vector2.new(BASE_WIDTH, math.floor(BASE_WIDTH * IMAGE_H / IMAGE_W + 0.5))
		frame = make("ImageLabel", {
			Name = "Leaderboard",
			Active = false,
			BackgroundTransparency = 1,
			Image = Assets.Leaderboard,
			Size = UDim2.fromOffset(base.X, base.Y),
		}, { scale })
		content = make("Frame", {
			Name = "Content",
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(INNER[1] / IMAGE_W, INNER[2] / IMAGE_H),
			Size = UDim2.fromScale((INNER[3] - INNER[1]) / IMAGE_W, (INNER[4] - INNER[2]) / IMAGE_H),
			ZIndex = 2,
		})
	else
		base = Vector2.new(260, 300)
		frame = Kit.panel({ Name = "Leaderboard", Size = UDim2.fromOffset(base.X, base.Y) })
		scale.Parent = frame
		content = make("Frame", {
			Name = "Content",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.new(1, -24, 1, -24),
			ZIndex = 2,
		})
	end
	content.Parent = frame

	local header = newColumnsRow(HEADER_HEIGHT, 13, Theme.Gold)
	header.Name = "Header"
	header.BackgroundTransparency = 1
	for _, column in COLUMNS do
		(header:FindFirstChild(column.Name) :: TextLabel).Text = Strings.Get(column.Key)
	end
	header.Parent = content
	local list = make("ScrollingFrame", {
		Name = "List",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(0, HEADER_HEIGHT + 4),
		ScrollBarImageColor3 = Theme.Gold,
		ScrollBarThickness = 4,
		Size = UDim2.new(1, 0, 1, -(HEADER_HEIGHT + 4)),
		ZIndex = 3,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingRight = UDim.new(0, 6) }),
	} :: { any })
	list.Parent = content

	local connections: { [Player]: { RBXScriptConnection } } = {}
	local shown: { Frame } = {}
	local refreshQueued = false

	-- Con 60 jugadores como máximo, rehacer la lista entera es barato.
	local function refresh()
		refreshQueued = false
		for _, row in shown do
			row:Destroy()
		end
		table.clear(shown)

		local groups: { [any]: { Player } } = {}
		for _, player in Players:GetPlayers() do
			if connections[player] then -- el que va saliendo ya no cuenta
				local role = roleOf(player)
				groups[role] = groups[role] or {}
				table.insert(groups[role], player)
			end
		end

		local order = 0
		local function add(row: Frame)
			order += 1
			row.LayoutOrder = order
			row.Parent = list
			table.insert(shown, row)
		end
		for _, role in Config.Roles.List do
			-- Todos los roles que ya salieron aparecen aunque no tengan jugadores
			-- (pedido de Max). Los apagados (Config.Features) solo si alguien
			-- está en ellos (pruebas con /rol en Studio).
			local members = groups[role]
			if not role.Enabled and not members then
				continue
			end
			add(newRoleRow(role))
			if members then
				table.sort(members, function(a, b)
					return a.DisplayName:lower() < b.DisplayName:lower()
				end)
				for _, player in members do
					local row = newColumnsRow(ROW_HEIGHT, 13)
					row.Name = player.Name;
					(row:FindFirstChild("Player") :: TextLabel).Text = player.DisplayName;
					(row:FindFirstChild("Age") :: TextLabel).Text = tostring(math.floor(PlayerState.Get(player, "Age")));
					(row:FindFirstChild("Cacao") :: TextLabel).Text = formatNumber(PlayerState.Get(player, "Cacao"))
					add(row)
				end
			end
		end
	end

	local function queueRefresh()
		if not refreshQueued then
			refreshQueued = true
			task.defer(refresh)
		end
	end

	local function watch(player: Player)
		connections[player] = {
			player:GetPropertyChangedSignal("Team"):Connect(queueRefresh),
			player:GetPropertyChangedSignal("DisplayName"):Connect(queueRefresh),
			PlayerState.Changed(player, "Cacao"):Connect(queueRefresh),
			PlayerState.Changed(player, "Age"):Connect(queueRefresh),
		}
		queueRefresh()
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		local watched = connections[player]
		if watched then
			for _, connection in watched do
				connection:Disconnect()
			end
		end
		connections[player] = nil
		queueRefresh()
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	return { Frame = frame, Scale = scale, BaseSize = base }
end

return Leaderboard
