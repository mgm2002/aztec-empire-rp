--!strict
-- LocalesService: los 4 locales de la nave sur del mercado (Granero, Herramientas,
-- Textiles y Cerámica; Max 14-dic). Los modelos los pone tools/mercado/LocalesStudio.luau;
-- el Granero sigue funcionando con GraneroService (Workspace.Granero o etiqueta Granero).
--
-- Este servicio solo:
--   * Escribe los letreros: piezas con la etiqueta "LetreroLocal" y el atributo
--     Texto (clave de Strings, p. ej. "SHOP_GRANERO" o "COMING_SOON"). El texto va
--     en un SurfaceGui en la cara del atributo Cara (por defecto Front), así sale
--     traducido cuando el juego cambie de idioma. La pieza puede ser invisible:
--     el tablero pintado es la malla de atrás.
--   * Pone a los vendedores: piezas con la etiqueta "VendedorLocal" (atributo
--     NpcType, por defecto "Comerciante"). Aparece un NPC vestido, de pie y
--     anclado, mirando hacia donde mira la pieza (LookVector), con los pies en
--     la parte de abajo de la pieza.
--
-- Los letreros de "Próximamente" de los talleres llevan además la etiqueta
-- SoloSin y Funcion = "Talleres": FeatureWorldService los quita el día que se
-- prenda Config.Features.Talleres.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local OutfitService = require(script.Parent.OutfitService)

local SIGN_TAG = "LetreroLocal"
local VENDOR_TAG = "VendedorLocal"
local INK = Color3.fromRGB(120, 34, 24)
local IDLE = Config.Npcs.Animations.Idle

local LocalesService = {
	Priority = 120, -- después de FeatureWorldService (10), que quita lo apagado
}

local vendorFolder: Folder? = nil

---------------------------------------------------------------- letreros

local function faceOf(part: BasePart): Enum.NormalId
	local name = part:GetAttribute("Cara")
	if type(name) == "string" then
		for _, item in Enum.NormalId:GetEnumItems() do
			if item.Name == name then
				return item
			end
		end
	end
	return Enum.NormalId.Front
end

local function writeSign(part: Instance)
	if not part:IsA("BasePart") or not part:IsDescendantOf(Workspace) then
		return
	end
	local key = part:GetAttribute("Texto")
	if type(key) ~= "string" then
		warn(`[Locales] {part:GetFullName()} tiene la etiqueta {SIGN_TAG} pero no el atributo Texto`)
		return
	end
	local old = part:FindFirstChild("Texto_Local")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Texto_Local"
	gui.Face = faceOf(part)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.MaxDistance = 220
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	local color = part:GetAttribute("Color")
	label.TextColor3 = if typeof(color) == "Color3" then color else INK
	label.Text = Strings.Get(key)
	label.Parent = gui
	gui.Parent = part
end

---------------------------------------------------------------- vendedores

local function newRig(): Model?
	local players: any = Players
	local ok, created = pcall(function()
		return players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		ok, created = pcall(function()
			return players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
	end
	if not ok or not created then
		warn("[Locales] No se pudo crear el vendedor:", created)
		return nil
	end
	return created :: Model
end

local function placeVendor(spot: Instance)
	if not spot:IsA("BasePart") or not spot:IsDescendantOf(Workspace) or spot:GetAttribute("_VendedorPuesto") then
		return
	end
	spot:SetAttribute("_VendedorPuesto", true)
	local npcType = spot:GetAttribute("NpcType")
	local kind = if type(npcType) == "string" then npcType else "Comerciante"
	local model = newRig()
	if not model then
		return
	end
	model.Name = "Vendedor_" .. spot.Name
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) then
		model:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false

	-- ApplyDescription (DressNpc) pide que esté en Workspace.
	local folder = vendorFolder
	if not folder then
		local created = Instance.new("Folder")
		created.Name = "Vendedores_Locales"
		created.Parent = Workspace
		vendorFolder = created
		folder = created
	end
	model:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 500, 0)))
	model.Parent = folder
	local seed = math.floor(spot.Position.X * 7 + spot.Position.Z * 13) % 100000
	OutfitService.DressNpc(model, kind, seed)

	local feet = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	local look = spot.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	local hip = humanoid.HipHeight + root.Size.Y / 2
	local at = feet + Vector3.new(0, hip, 0)
	root.CFrame = CFrame.lookAt(at, at + look.Unit)

	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if ok and track then
		track.Looped = true
		track:Play()
	end
end

---------------------------------------------------------------- ciclo de vida

function LocalesService.Start()
	for _, part in CollectionService:GetTagged(SIGN_TAG) do
		writeSign(part)
	end
	CollectionService:GetInstanceAddedSignal(SIGN_TAG):Connect(writeSign)
	for _, spot in CollectionService:GetTagged(VENDOR_TAG) do
		task.spawn(placeVendor, spot)
	end
	CollectionService:GetInstanceAddedSignal(VENDOR_TAG):Connect(function(spot)
		task.spawn(placeVendor, spot)
	end)
end

return LocalesService
