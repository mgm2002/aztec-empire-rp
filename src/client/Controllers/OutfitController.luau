--!strict
-- OutfitController: si es Emperador y el rol tiene tocado a elegir, muestra un
-- botón para cambiar entre diadema y penacho. La ropa la pone el servidor
-- (OutfitService); aquí solo se pide.
--
-- Género, piel y rostro ya NO se piden aquí: los elige el jugador en la creación
-- de personaje (Cinematic/Onboarding, Max 19-dic) y no se guardan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local make = Kit.make
local player = Players.LocalPlayer

local OutfitController = {}

local gui: ScreenGui
local crownButton: TextButton

local function request(data: { [string]: any })
	Remotes.Get("RequestAction"):FireServer("Outfit", data)
end

local function button(text: string, color: Color3): TextButton
	return make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		FontFace = Theme.Font,
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 22,
		TextStrokeColor3 = Theme.StoneEdge,
		TextStrokeTransparency = 0.4,
		ZIndex = 3,
	}, {
		Kit.corner(6),
		make("UIStroke", { Color = Theme.Gold, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
end

local function refreshCrown()
	-- Solo se muestra si el rol del Emperador tiene tocado a elegir (Config.Outfits; hoy no: siempre penacho).
	local isEmperor = player.Team ~= nil and player.Team.Name == Config.Roles.ById.Emperor.Team
	crownButton.Visible = isEmperor and Config.Outfits.Roles.Emperor.Choice ~= nil
	local style = player:GetAttribute("CrownStyle")
	local key = if style == 2 then "OUTFIT_CROWN_PLUMES" else "OUTFIT_CROWN_DIADEM"
	crownButton.Text = Strings.Get("OUTFIT_CROWN_LABEL", { style = Strings.Get(key) })
end

function OutfitController.Start()
	gui = make("ScreenGui", {
		Name = "Vestimenta",
		DisplayOrder = 20,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	})
	crownButton = button("", Theme.Stone)
	crownButton.Name = "Tocado"
	crownButton.AnchorPoint = Vector2.new(0, 0.5)
	crownButton.Position = UDim2.new(0, 12, 0.5, 0)
	crownButton.Size = UDim2.fromOffset(170, 36)
	crownButton.TextSize = 16
	crownButton.Visible = false
	crownButton.Parent = gui
	crownButton.Activated:Connect(function()
		local style = player:GetAttribute("CrownStyle")
		request({ Crown = if style == 2 then 1 else 2 })
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	player:GetAttributeChangedSignal("CrownStyle"):Connect(refreshCrown)
	player:GetPropertyChangedSignal("Team"):Connect(refreshCrown)
	refreshCrown()
end

return OutfitController
