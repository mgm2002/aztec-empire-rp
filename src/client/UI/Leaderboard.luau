--!strict
-- Tabla de jugadores de arriba a la derecha (reemplaza la de Roblox):
-- nombre, rol con su color y cacao de cada jugador, ordenados por rol
-- (Emperador primero) y luego por nombre.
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
local ROW_HEIGHT = 34

local roleByTeam: { [string]: any } = {}
local orderByTeam: { [string]: number } = {}
for index, role in Config.Roles.List do
	roleByTeam[role.Team] = role
	orderByTeam[role.Team] = index
end

-- "Gran General (Tlacochcálcatl)" -> "Gran General": la tabla es angosta.
local function shortRole(key: string): string
	local name = Strings.Get(key)
	return string.match(name, "^(.-)%s*%(") or name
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

local function newRow(): Frame
	return make("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 3),
		ZIndex = 3,
	}, {
		Kit.corner(4),
		Kit.label({
			Name = "PlayerName",
			Position = UDim2.fromOffset(6, 2),
			Size = UDim2.new(0.62, -6, 0, 15),
			TextSize = 13,
			ZIndex = 4,
		}),
		Kit.label({
			Name = "Role",
			Position = UDim2.fromOffset(6, 16),
			Size = UDim2.new(1, -12, 0, 13),
			FontFace = Theme.FontRegular,
			TextSize = 11,
			ZIndex = 4,
		}),
		Kit.label({
			Name = "Cacao",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 2),
			Size = UDim2.new(0.38, 0, 0, 15),
			TextColor3 = Theme.Gold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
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

	local title = Kit.label({
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = Theme.Gold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	title.Parent = content
	local list = make("ScrollingFrame", {
		Name = "List",
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(0, 26),
		ScrollBarImageColor3 = Theme.Gold,
		ScrollBarThickness = 4,
		Size = UDim2.new(1, 0, 1, -26),
		ZIndex = 3,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingRight = UDim.new(0, 6) }),
	} :: { any })
	list.Parent = content

	local rows: { [Player]: Frame } = {}
	local connections: { [Player]: { RBXScriptConnection } } = {}
	local refreshQueued = false

	local function refresh()
		refreshQueued = false
		local players = {}
		for _, player in Players:GetPlayers() do
			if connections[player] then -- el que va saliendo ya no cuenta
				table.insert(players, player)
			end
		end
		table.sort(players, function(a, b)
			local oa = if a.Team then orderByTeam[a.Team.Name] or 99 else 99
			local ob = if b.Team then orderByTeam[b.Team.Name] or 99 else 99
			if oa ~= ob then
				return oa < ob
			end
			return a.DisplayName:lower() < b.DisplayName:lower()
		end)
		title.Text = Strings.Get("LEADERBOARD_TITLE", { count = #players })
		for order, player in players do
			local row: Frame = rows[player]
			if not row then
				local newOne = newRow()
				newOne.Name = player.Name
				newOne.Parent = list
				rows[player] = newOne
				row = newOne
			end
			local role = roleOf(player)
			row.LayoutOrder = order;
			(row:FindFirstChild("PlayerName") :: TextLabel).Text = player.DisplayName
			local roleLabel = row:FindFirstChild("Role") :: TextLabel
			roleLabel.Text = shortRole(role.Name)
			roleLabel.TextColor3 = role.Color;
			(row:FindFirstChild("Cacao") :: TextLabel).Text = formatNumber(PlayerState.Get(player, "Cacao"))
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
		local row = rows[player]
		if row then
			row:Destroy()
			rows[player] = nil
		end
		queueRefresh()
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	return { Frame = frame, Scale = scale, BaseSize = base }
end

return Leaderboard
