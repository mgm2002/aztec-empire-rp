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
local Assets = require(script.Parent.Parent.UI.Assets)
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

-- Estilo códice (Max, 14-dic), como el menú de casas: papel amate claro,
-- greca roja bajo el título y contornos de tinta.
local INK = Color3.fromRGB(28, 20, 14)
local INK_SOFT = Color3.fromRGB(96, 64, 38)
local SHEET_COLOR = Color3.fromRGB(238, 226, 198)
local SEAL_RED = Color3.fromRGB(158, 46, 32)
local TOP = 84 -- donde empieza el contenido (debajo del título y la greca)

local function has(id: string?): boolean
	return id ~= nil and id ~= ""
end

local pickerStep: Step? = nil

-- Panel base de cada paso: hoja de códice con título y greca; el resto lo pone cada paso.
local function newPanel(width: number, height: number, titleKey: string): Frame
	local panel = make("Frame", {
		Name = "ElegirPersonaje",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = SHEET_COLOR,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		ZIndex = 2,
	}, {
		Kit.corner(6),
		make("UIStroke", { Color = INK, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		-- Fibras del amate (assets/casas/Amate.png, se repite), apenas visibles.
		make("ImageLabel", {
			Name = "Amate",
			BackgroundTransparency = 1,
			Image = if has(Assets.Amate) then Assets.Amate else "",
			ImageTransparency = 0.78,
			ScaleType = Enum.ScaleType.Tile,
			Size = UDim2.fromScale(1, 1),
			TileSize = UDim2.fromOffset(512, 512),
			ZIndex = 2,
		}, { Kit.corner(6) }),
		-- Línea fina de tinta por dentro, como el borde de una hoja pintada.
		make("Frame", {
			Name = "Marco",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 1, -12),
			ZIndex = 2,
		}, {
			Kit.corner(4),
			make("UIStroke", { Color = INK, Thickness = 1 }),
		}),
	})
	Kit.label({
		Text = Strings.Get(titleKey),
		FontFace = Theme.FontTitle,
		TextColor3 = INK,
		TextStrokeTransparency = 1,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(1, 0, 0, 34),
		ZIndex = 3,
		Parent = panel,
	})
	-- Greca escalonada roja (assets/casas/Greca.png); sin imagen, franja roja.
	local hasGreca = has(Assets.Greca)
	make("ImageLabel", {
		Name = "Greca",
		BackgroundColor3 = SEAL_RED,
		BackgroundTransparency = if hasGreca then 1 else 0,
		BorderSizePixel = 0,
		Image = if hasGreca then Assets.Greca else "",
		Position = UDim2.fromOffset(18, if hasGreca then 52 else 59),
		ScaleType = Enum.ScaleType.Tile,
		Size = UDim2.new(1, -36, 0, if hasGreca then 18 else 4),
		TileSize = UDim2.fromOffset(24, 18),
		ZIndex = 3,
		Parent = panel,
	})
	make("Frame", {
		Name = "Linea",
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(18, 72),
		Size = UDim2.new(1, -36, 0, 2),
		ZIndex = 3,
		Parent = panel,
	})
	return panel
end

-- Botón de tinta sobre el papel.
local function inkStroke(guiObject: GuiObject, thickness: number)
	local stroke = guiObject:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = INK
		stroke.Thickness = thickness
	end
end

local function genderStep(): Frame
	local panel = newPanel(360, 214, "OUTFIT_PICK_TITLE")
	Kit.label({
		Text = Strings.Get("OUTFIT_PICK_HINT"),
		FontFace = Theme.FontRegular,
		TextColor3 = INK_SOFT,
		TextStrokeTransparency = 1,
		TextSize = 15,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, TOP - 4),
		Size = UDim2.new(1, -40, 0, 40),
		ZIndex = 3,
		Parent = panel,
	})
	local male = button(Strings.Get("OUTFIT_MALE"), Theme.TurquoiseDark)
	male.Position = UDim2.new(0.5, -150, 0, TOP + 44)
	male.Size = UDim2.fromOffset(140, 52)
	male.Parent = panel
	local female = button(Strings.Get("OUTFIT_FEMALE"), Theme.TurquoiseDark)
	female.Position = UDim2.new(0.5, 10, 0, TOP + 44)
	female.Size = UDim2.fromOffset(140, 52)
	female.Parent = panel
	inkStroke(male, 2)
	inkStroke(female, 2)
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
	local panel = newPanel(math.max(rowWidth + 48, 360), TOP + size + 26, "OUTFIT_SKIN_TITLE")
	local left = (math.max(rowWidth + 48, 360) - rowWidth) // 2
	for i, color in tones do
		local swatch = make("TextButton", {
			Name = `Tono{i}`,
			AutoButtonColor = true,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Text = "",
			Position = UDim2.fromOffset(left + (i - 1) * (size + gap), TOP + 6),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
		}, {
			Kit.corner(size // 2),
			make("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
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
	local panel = newPanel(width, TOP + 6 + rows * (size + gap) + 14, "OUTFIT_FACE_TITLE")
	for i, entry in faces do
		local id = entry.Id or entry.Head
		local col = (i - 1) % perRow
		local row = (i - 1) // perRow
		local face = make("ImageButton", {
			Name = `Rostro{i}`,
			AutoButtonColor = true,
			BackgroundColor3 = Color3.new(1, 1, 1), -- recuadro blanco (Max, 14-dic)
			BorderSizePixel = 0,
			Image = `rbxthumb://type=Asset&id={id}&w=150&h=150`,
			ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(24 + col * (size + gap), TOP + 6 + row * (size + gap)),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
		}, {
			Kit.corner(8),
			make("UIStroke", { Color = INK, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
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
