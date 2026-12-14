--!strict
-- OutfitController: la primera vez que el jugador entra le pide elegir
-- hombre o mujer, luego tono de piel y luego rostro (se guarda en su perfil;
-- quien ya tenía género solo ve los pasos que le faltan). Si es Emperador, muestra un
-- botón para cambiar entre diadema y penacho. La ropa la pone el servidor
-- (OutfitService); aquí solo se pide.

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
local picker: Frame?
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

type Step = "Gender" | "Skin" | "Face"

local pickerStep: Step? = nil

-- Panel base de cada paso: título arriba y el resto lo pone cada paso.
local function newPanel(width: number, height: number, titleKey: string): Frame
	local panel = Kit.panel({
		Name = "ElegirPersonaje",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		ZIndex = 2,
	})
	Kit.label({
		Text = Strings.Get(titleKey),
		FontFace = Theme.FontTitle,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 18),
		Size = UDim2.new(1, 0, 0, 34),
		ZIndex = 3,
		Parent = panel,
	})
	return panel
end

local function genderStep(): Frame
	local panel = newPanel(360, 200, "OUTFIT_PICK_TITLE")
	Kit.label({
		Text = Strings.Get("OUTFIT_PICK_HINT"),
		FontFace = Theme.FontRegular,
		TextColor3 = Theme.TextDim,
		TextSize = 15,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 56),
		Size = UDim2.new(1, -40, 0, 40),
		ZIndex = 3,
		Parent = panel,
	})
	local male = button(Strings.Get("OUTFIT_MALE"), Theme.TurquoiseDark)
	male.Position = UDim2.new(0.5, -150, 0, 120)
	male.Size = UDim2.fromOffset(140, 52)
	male.Parent = panel
	local female = button(Strings.Get("OUTFIT_FEMALE"), Theme.TurquoiseDark)
	female.Position = UDim2.new(0.5, 10, 0, 120)
	female.Size = UDim2.fromOffset(140, 52)
	female.Parent = panel
	male.Activated:Connect(function()
		request({ Gender = "H" })
	end)
	female.Activated:Connect(function()
		request({ Gender = "M" })
	end)
	return panel
end

-- 6 muestras de color en una fila.
local function skinStep(): Frame
	local tones = Config.Outfits.SkinTones
	local size, gap = 56, 12
	local rowWidth = #tones * size + (#tones - 1) * gap
	local panel = newPanel(rowWidth + 48, 150, "OUTFIT_SKIN_TITLE")
	for i, color in tones do
		local swatch = make("TextButton", {
			Name = `Tono{i}`,
			AutoButtonColor = true,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Text = "",
			Position = UDim2.fromOffset(24 + (i - 1) * (size + gap), 70),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
		}, {
			Kit.corner(size // 2),
			make("UIStroke", { Color = Theme.Gold, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		swatch.Parent = panel
		swatch.Activated:Connect(function()
			request({ Skin = i })
		end)
	end
	return panel
end

-- Rostros del catálogo de Roblox en filas de 5 (miniaturas de Roblox).
local function faceStep(): Frame
	local faces = Config.Outfits.Faces
	local perRow, size, gap = 5, 72, 10
	local rows = math.ceil(#faces / perRow)
	local width = perRow * size + (perRow - 1) * gap + 48
	local panel = newPanel(width, 70 + rows * (size + gap) + 14, "OUTFIT_FACE_TITLE")
	for i, entry in faces do
		local id = entry.Id or entry.Head
		local col = (i - 1) % perRow
		local row = (i - 1) // perRow
		local face = make("ImageButton", {
			Name = `Rostro{i}`,
			AutoButtonColor = true,
			BackgroundColor3 = Theme.Stone,
			BorderSizePixel = 0,
			Image = `rbxthumb://type=Asset&id={id}&w=150&h=150`,
			ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(24 + col * (size + gap), 66 + row * (size + gap)),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
		}, {
			Kit.corner(8),
			make("UIStroke", { Color = Theme.Gold, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		face.Parent = panel
		face.Activated:Connect(function()
			request({ Face = i })
		end)
	end
	return panel
end

-- Qué falta elegir (en orden: género, piel, rostro). nil = nada o el perfil aún no carga.
local function currentStep(): Step?
	local g = player:GetAttribute("Gender")
	if g == "" then
		return "Gender"
	elseif g ~= "H" and g ~= "M" then
		return nil
	end
	if player:GetAttribute("SkinTone") == 0 then
		return "Skin"
	end
	if player:GetAttribute("Face") == 0 then
		return "Face"
	end
	return nil
end

local function refreshPicker()
	local step = currentStep()
	if step == pickerStep then
		return
	end
	if picker then
		picker:Destroy()
		picker = nil
	end
	pickerStep = step
	if step == nil then
		return
	end
	local panel = if step == "Gender" then genderStep() elseif step == "Skin" then skinStep() else faceStep()
	panel.Parent = gui
	picker = panel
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

	player:GetAttributeChangedSignal("Gender"):Connect(refreshPicker)
	player:GetAttributeChangedSignal("SkinTone"):Connect(refreshPicker)
	player:GetAttributeChangedSignal("Face"):Connect(refreshPicker)
	player:GetAttributeChangedSignal("CrownStyle"):Connect(refreshCrown)
	player:GetPropertyChangedSignal("Team"):Connect(refreshCrown)
	refreshPicker()
	refreshCrown()
end

return OutfitController
