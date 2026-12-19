--!strict
-- Letrero sobre la cabeza de un jugador que ven todos ("¡Protesta!", "BUSCADO").
-- Se pone en la cabeza del personaje: al reaparecer hay que volver a ponerlo
-- (quien lo usa lo hace en CharacterAdded).
--
--   Sign.Set(player, "Buscado", "CRIME_WANTED_SIGN", Color3.fromRGB(200, 40, 30), 3)  -- el texto va por clave: cada jugador lo ve en su idioma
--   Sign.Clear(player, "Buscado")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage:WaitForChild("Shared").Strings)

local Sign = {}

local PREFIX = "Letrero_"

function Sign.Set(player: Player, name: string, textKey: string, color: Color3, height: number)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local existing = head:FindFirstChild(PREFIX .. name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = PREFIX .. name
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Size = UDim2.fromOffset(170, 34)
	gui.StudsOffset = Vector3.new(0, height, 0)
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = color
	label.BackgroundTransparency = 0.15
	label.BorderSizePixel = 0
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.Size = UDim2.fromScale(1, 1)
	Strings.Bind(label, "Text", textKey)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextStrokeTransparency = 0.4
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 3)
	padding.PaddingBottom = UDim.new(0, 3)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = head
end

function Sign.Clear(player: Player, name: string)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local existing = head and head:FindFirstChild(PREFIX .. name)
	if existing then
		existing:Destroy()
	end
end

return Sign
