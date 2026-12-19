--!strict
-- OutfitService: viste a jugadores y NPC con el traje de su rol.
--
-- * Nadie conserva su avatar de Roblox (decisión de Max): el personaje
--   aparece sin apariencia (StarterPlayer.LoadCharacterAppearance = false)
--   y aquí se le pone el cuerpo único de hombre o mujer, la piel, la base 2D
--   del rol (Shirt/Pants) y los accesorios de ServerStorage > Vestimenta.
-- * Al cambiar de Team solo se cambia la ropa (el cuerpo se queda).
-- * El jugador elige hombre o mujer, piel y rostro en la creación de personaje
--   (OnboardingService; Max 19-dic: NADA de eso se guarda, solo el cacao) y el
--   Emperador elige diadema o penacho. Llegan por RequestAction "Outfit" con
--   { Gender = "H"|"M" } o { Crown = 1|2 }; piel y rostro solo mientras el
--   jugador tiene el atributo Onboarding.
-- * NPC: cualquier modelo R15 con la etiqueta "Npc" y el atributo NpcType
--   (Campesino, Cargador, Comerciante, Guardia, Sacerdote) se viste solo.
--   Otros servicios también pueden llamar OutfitService.DressNpc(modelo, tipo, semilla).
--
-- * Después del género elige tono de piel (1..#Outfits.SkinTones) y rostro
--   (1..#Outfits.Faces): { Skin = n } y { Face = n } (Max, 14-dic).
--   Los NPC sacan tono y rostro al azar con su semilla.
--
-- Atributos del Player: Gender ("H", "M" o "" si no ha elegido), CrownStyle (1 o 2),
-- SkinTone y Face (0 = no ha elegido), PreviewRole (Id de rol: la ropa que se
-- ve mientras elige su rol en la creación de personaje, sin cambiar de Team).

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Tags = require(Shared.Tags)
local Net = require(script.Parent.Parent.Util.Net)

local Outfits = Config.Outfits

type Gender = "H" | "M"

local OutfitService = {}

local OUTFIT_TAG = "_Vestimenta" -- marca las piezas que pone este servicio

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(`[Vestimenta] {message}`)
	end
end

-- Rol (Id de Config.Roles) según el Team del jugador.
local roleIdByTeam: { [string]: string } = {}
for _, role in Config.Roles.List do
	roleIdByTeam[role.Team] = role.Id
end

local function roleOf(player: Player): string
	-- Creación de personaje: se ve la ropa del rol que está mirando.
	local preview = player:GetAttribute("PreviewRole")
	if type(preview) == "string" and player:GetAttribute("Onboarding") == true and Config.Roles.ById[preview] then
		return preview
	end
	local team = player.Team
	return (team and roleIdByTeam[team.Name]) or Config.Roles.StartingRole
end

local function genderOf(player: Player): Gender
	local g = player:GetAttribute("Gender")
	if g == "H" or g == "M" then
		return g
	end
	return Outfits.DefaultGender
end

-- Cuerpo ---------------------------------------------------------------------

local function hairFor(roleId: string, gender: Gender): number
	local byRole = Outfits.RoleHair[roleId] or Outfits.DefaultHair
	return (byRole :: any)[gender] or 0
end

-- Tono y rostro elegidos (índices de Outfits.SkinTones / Outfits.Faces; 0 = por defecto).
-- Head = cabeza dinámica del catálogo o nil = cabeza del cuerpo + Face.
-- Desde marzo de 2026 Roblox convirtió las cabezas a dinámicas: la cabeza por
-- defecto ya trae la cara :) pintada y la propiedad Face no pone las caras
-- clásicas (salía siempre :), Max 19-dic; como Head, Studio dice "should
-- reference a single MeshPart"). Classic = Id de la cara clásica elegida: se
-- pone a mano como calcomanía sobre la cabeza (applyClassicFace).
type Look = { Skin: Color3, Face: number, Head: number?, Classic: number? }

local function lookFrom(skinIndex: any, faceIndex: any): Look
	local skin = if type(skinIndex) == "number" then Outfits.SkinTones[skinIndex] else nil
	local face = if type(faceIndex) == "number" then Outfits.Faces[faceIndex] else nil
	return {
		Skin = skin or Outfits.SkinColor,
		Face = Outfits.Face,
		Head = if face then face.Head else nil,
		Classic = if face then face.Id else nil,
	}
end

local function lookOf(player: Player): Look
	return lookFrom(player:GetAttribute("SkinTone"), player:GetAttribute("Face"))
end

local function newDescription(gender: Gender, hairId: number, look: Look): HumanoidDescription
	local body = (Outfits.Bodies :: any)[gender]
	local desc = Instance.new("HumanoidDescription")
	desc.Torso = body.Torso
	desc.LeftArm = body.LeftArm
	desc.RightArm = body.RightArm
	desc.LeftLeg = body.LeftLeg
	desc.RightLeg = body.RightLeg
	desc.Head = look.Head or body.Head
	desc.Face = if look.Head then 0 else look.Face
	desc.HairAccessory = if hairId > 0 then tostring(hairId) else ""
	desc.HeightScale = body.HeightScale
	desc.WidthScale = body.WidthScale
	desc.DepthScale = 1
	desc.HeadScale = 1
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	local skin = look.Skin
	desc.HeadColor = skin
	desc.TorsoColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = skin
	desc.RightLegColor = skin
	return desc
end

-- Cuerpo, piel y pelo (el pelo va en la descripción porque es del catálogo de Roblox).
-- Imagen (rbxassetid) de cada cara clásica, leída una vez del catálogo de Roblox
-- (el paquete de la cara trae un Decal). false = no se pudo.
local faceTextures: { [number]: string | false } = {}

local function classicFaceTexture(faceId: number): string?
	local cached = faceTextures[faceId]
	if cached ~= nil then
		return if cached then cached else nil
	end
	faceTextures[faceId] = false
	local ok, model = pcall(function()
		return InsertService:LoadAsset(faceId)
	end)
	if ok and model then
		local decal = model:FindFirstChildWhichIsA("Decal", true)
		if decal and decal.Texture ~= "" then
			faceTextures[faceId] = decal.Texture
		end
		model:Destroy()
	else
		warnOnce("face:" .. faceId, `No se pudo leer la cara {faceId}: {model}`)
	end
	local texture = faceTextures[faceId]
	return if texture then texture else nil
end

-- Cara clásica. La cabeza dinámica no muestra calcomanías bien (probado 19-dic:
-- la cara pintada y sus gestos siguen encima). Se hace como RDH (DevForum): la
-- cabeza dinámica queda invisible y encima va una cabeza clásica (pieza con
-- malla Head, del color de la piel) soldada, con la cara como calcomanía.
local CLASSIC_HEAD = "CabezaClasica"

local function clearClassicHead(character: Model)
	local head = character:FindFirstChild("Head")
	local old = character:FindFirstChild(CLASSIC_HEAD)
	if old then
		old:Destroy()
		if head and head:IsA("BasePart") then
			head.Transparency = 0
		end
	end
end

local function applyClassicFace(character: Model, faceId: number, skin: Color3): boolean
	local head = character:FindFirstChild("Head")
	local texture = classicFaceTexture(faceId)
	if not head or not head:IsA("BasePart") or not texture then
		clearClassicHead(character)
		return false
	end
	local part = character:FindFirstChild(CLASSIC_HEAD)
	if not (part and part:IsA("BasePart")) then
		if part then
			part:Destroy()
		end
		local newPart = Instance.new("Part")
		newPart.Name = CLASSIC_HEAD
		newPart.CanCollide = false
		newPart.CanQuery = false
		newPart.CanTouch = false
		newPart.Massless = true
		newPart.CastShadow = true
		newPart.TopSurface = Enum.SurfaceType.Smooth
		newPart.BottomSurface = Enum.SurfaceType.Smooth
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
		mesh.Parent = newPart
		local decal = Instance.new("Decal")
		decal.Name = "face"
		decal.Face = Enum.NormalId.Front
		decal.Parent = newPart
		part = newPart
	end
	local classic = part :: BasePart
	-- Tamaño de la cabeza clásica de R15 (alto de la cabeza dinámica).
	local h = head.Size.Y
	classic.Size = Vector3.new(h * 2 / 1.25, h / 1.25, h / 1.25)
	classic.Color = skin
	classic.CFrame = head.CFrame
	local weld = classic:FindFirstChildOfClass("WeldConstraint")
	if not weld then
		weld = Instance.new("WeldConstraint")
		weld.Parent = classic
	end
	weld.Part0 = head
	weld.Part1 = classic
	local decal = classic:FindFirstChild("face")
	if decal and decal:IsA("Decal") then
		decal.Texture = texture
	end
	classic.Parent = character
	-- La cabeza dinámica (con su cara pintada y gestos) queda invisible.
	head.Transparency = 1
	local oldDecal = head:FindFirstChild("face")
	if oldDecal and oldDecal:IsA("Decal") then
		oldDecal:Destroy()
	end
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") then
			local kind = child.AccessoryType
			if kind == Enum.AccessoryType.Eyebrow or kind == Enum.AccessoryType.Eyelash then
				child:Destroy()
			end
		end
	end
	return true
end

-- Solo en Studio: qué cabeza quedó puesta (para revisar las caras).
local function debugHead(humanoid: Humanoid, look: Look, classicOk: boolean?)
	local character = humanoid.Parent
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local classic = character and character:FindFirstChild(CLASSIC_HEAD)
	local decal = classic and classic:FindFirstChild("face")
	print(
		`[Outfit] cara: Head={look.Head or 0} Classic={look.Classic or 0} ok={classicOk} -> {head.ClassName}`
			.. ` tamaño={head.Size} transp={(head :: BasePart).Transparency}`
			.. ` decal={if decal and decal:IsA("Decal") then decal.Texture else "no"}`
	)
end

local function applyBody(humanoid: Humanoid, gender: Gender, roleId: string, look: Look): boolean
	local ok, err = pcall(function()
		humanoid:ApplyDescriptionAsync(newDescription(gender, hairFor(roleId, gender), look))
	end)
	if not ok then
		warnOnce("body", `No se pudo poner el cuerpo: {err}`)
		return false
	end
	local character = humanoid.Parent
	local classicOk: boolean? = nil
	if character and character:IsA("Model") then
		if look.Classic then
			classicOk = applyClassicFace(character, look.Classic, look.Skin)
		else
			clearClassicHead(character)
		end
	end
	if RunService:IsStudio() and Players:GetPlayerFromCharacter(character) then
		debugHead(humanoid, look, classicOk)
	end
	return true
end

-- Ropa -------------------------------------------------------------------------

local function imageUrl(name: string): string?
	local id = Outfits.Images[name]
	if type(id) == "number" and id > 0 then
		return `rbxassetid://{id}`
	end
	return nil
end

local FACE_PAINT = "PinturaCara"

-- Pintura de cara: calcomanía en el frente de la cabeza, debajo de la cara
-- (ojos y boca encima). Se quita si el rol no tiene.
local function applyFacePaint(character: Model, imageName: string?)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild(FACE_PAINT)
	if old then
		old:Destroy()
	end
	local url = imageName and imageUrl(imageName)
	if not url then
		return
	end
	local face = head:FindFirstChild("face")
	if face and face:IsA("Decal") then
		face.ZIndex = 2
	end
	local paint = Instance.new("Decal")
	paint.Name = FACE_PAINT
	paint.Face = Enum.NormalId.Front
	paint.Texture = url
	paint.ZIndex = 1
	paint.Parent = head
end

local function clearClothes(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
			child:Destroy()
		elseif child:IsA("Accessory") and child:GetAttribute(OUTFIT_TAG) then
			-- Solo las piezas nuestras; el pelo lo maneja ApplyDescription.
			child:Destroy()
		end
	end
end

local function accessoryFolder(): Folder?
	local folder = ServerStorage:FindFirstChild(Outfits.AccessoryFolder)
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function addAccessory(humanoid: Humanoid, name: string)
	if name == "" then
		return
	end
	local folder = accessoryFolder()
	local template = folder and folder:FindFirstChild(name)
	if not template or not template:IsA("Accessory") then
		warnOnce("acc:" .. name, `Falta el accesorio {name} en ServerStorage.{Outfits.AccessoryFolder} (se omite)`)
		return
	end
	local clone = template:Clone()
	clone:SetAttribute(OUTFIT_TAG, true)
	humanoid:AddAccessory(clone)
end

-- Pone la ropa del rol. extras = piezas adicionales (NPC); replace = cambios de accesorios.
local function dress(character: Model, roleId: string, gender: Gender, look: Look, choice: number?, replace: { [string]: string }?, extras: { string }?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local outfit = Outfits.Roles[roleId] or Outfits.Roles[Config.Roles.StartingRole]
	clearClothes(character)

	local shirtUrl = imageUrl((outfit.Shirt :: any)[gender])
	local pantsUrl = imageUrl((outfit.Pants :: any)[gender])
	if shirtUrl then
		local shirt = Instance.new("Shirt")
		shirt.Name = "Ropa"
		shirt.ShirtTemplate = shirtUrl
		shirt.Parent = character
	end
	if pantsUrl then
		local pants = Instance.new("Pants")
		pants.Name = "Ropa"
		pants.PantsTemplate = pantsUrl
		pants.Parent = character
	end
	-- Respaldo mientras no estén subidas las imágenes: torso del color de la tela.
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors.TorsoColor3 = if shirtUrl then look.Skin else outfit.Cloth
	end

	for _, name in (outfit.Accessories :: any)[gender] :: { string } do
		local final = if replace and replace[name] ~= nil then replace[name] else name
		addAccessory(humanoid, final)
	end
	applyFacePaint(character, outfit.FacePaint)
	if outfit.Choice then
		local options = outfit.Choice.Options
		local index = math.clamp(choice or 1, 1, #options)
		addAccessory(humanoid, options[index])
	end
	if extras then
		for _, name in extras do
			addAccessory(humanoid, name)
		end
	end
end

-- Jugadores ----------------------------------------------------------------------

-- Siempre se aplica el cuerpo: el pelo cambia con el rol (sacerdotes, General).
-- Varias partes piden vestir casi a la vez (aparecer, cargar el perfil, cambiar de Team,
-- elegir género/piel/rostro). ApplyDescriptionAsync cede el hilo; si dos corren juntas,
-- la más lenta puede terminar al final con datos viejos (el jugador "se resetea" o el
-- Emperador queda sin pelo). Por eso solo hay UNA vestida a la vez por jugador y, si
-- llegan más pedidos mientras tanto, se repite una vez leyendo el estado más nuevo.
local dressing: { [Player]: boolean } = {}
local dressAgain: { [Player]: boolean } = {}

local function dressPlayerOnce(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or not character.Parent then
		return
	end
	local look = lookOf(player)
	local roleId = roleOf(player)
	local gender = genderOf(player)
	applyBody(humanoid, gender, roleId, look)
	-- Si el personaje cambió mientras se aplicaba el cuerpo (murió o reapareció), lo
	-- vestirá la vuelta del nuevo personaje.
	if player.Character ~= character or not character.Parent then
		return
	end
	local crown = player:GetAttribute("CrownStyle")
	dress(character, roleId, gender, look, if type(crown) == "number" then crown else 1)
end

local function dressPlayer(player: Player)
	if dressing[player] then
		dressAgain[player] = true
		return
	end
	dressing[player] = true
	local rounds = 0
	repeat
		dressAgain[player] = nil
		rounds += 1
		local ok, err = pcall(dressPlayerOnce, player)
		if not ok then
			warnOnce("dress", `No se pudo vestir al jugador: {err}`)
		end
	until not dressAgain[player] or rounds >= 4 or not player.Parent
	dressing[player] = nil
	dressAgain[player] = nil
end

local function onCharacterAdded(player: Player, character: Model)
	character:WaitForChild("Humanoid", 10)
	-- ApplyDescription necesita el personaje dentro de Workspace.
	if not character.Parent then
		character.AncestryChanged:Wait()
	end
	dressPlayer(player)
end

-- Nada se guarda (Max, 19-dic): cada entrada empieza sin elegir.
local function resetChoices(player: Player)
	player:SetAttribute("Gender", "")
	player:SetAttribute("CrownStyle", 1)
	player:SetAttribute("SkinTone", 0)
	player:SetAttribute("Face", 0)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		dressPlayer(player)
	end)
	player:GetAttributeChangedSignal("PreviewRole"):Connect(function()
		dressPlayer(player)
	end)
	resetChoices(player)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function setGender(player: Player, gender: Gender)
	if player:GetAttribute("Gender") == gender then
		return
	end
	player:SetAttribute("Gender", gender)
	dressPlayer(player)
end

local function onOutfitAction(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	local creating = player:GetAttribute("Onboarding") == true
	if data.Gender == "H" or data.Gender == "M" then
		if creating then
			setGender(player, data.Gender)
		end
	elseif type(data.Skin) == "number" and Outfits.SkinTones[data.Skin] then
		if creating and player:GetAttribute("SkinTone") ~= data.Skin then
			player:SetAttribute("SkinTone", data.Skin)
			dressPlayer(player)
		end
	elseif type(data.Face) == "number" and Outfits.Faces[data.Face] then
		if creating and player:GetAttribute("Face") ~= data.Face then
			player:SetAttribute("Face", data.Face)
			dressPlayer(player)
		end
	elseif data.Crown == 1 or data.Crown == 2 then
		if roleOf(player) ~= "Emperor" then
			return
		end
		player:SetAttribute("CrownStyle", data.Crown)
		dressPlayer(player)
	end
end

-- NPC ------------------------------------------------------------------------------

local function seedOf(model: Model): number
	local seed = model:GetAttribute("Semilla")
	if type(seed) == "number" then
		return seed
	end
	local pivot = model:GetPivot().Position
	return math.floor(pivot.X * 7 + pivot.Z * 13 + pivot.Y) % 2147483647
end

-- Viste un NPC R15. npcType = clave de Config.Outfits.Npcs. Misma semilla = mismo traje.
function OutfitService.DressNpc(model: Model, npcType: string, seed: number?)
	local spec = Outfits.Npcs[npcType]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not spec or not humanoid then
		warnOnce("npc:" .. tostring(npcType), `NPC sin Humanoid o tipo desconocido: {model:GetFullName()} ({npcType})`)
		return
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warnOnce("npcr6:" .. model:GetFullName(), `El NPC {model:GetFullName()} debe ser R15`)
		return
	end
	local rng = Random.new(seed or seedOf(model))
	local roleId = spec.Roles[rng:NextInteger(1, #spec.Roles)]
	local gender = spec.Genders[rng:NextInteger(1, #spec.Genders)]
	local extras = {}
	if spec.Extras then
		for _, extra in spec.Extras do
			if rng:NextNumber() < extra.Chance then
				table.insert(extras, extra.Name)
			end
		end
	end
	-- Cara seria siempre (Max, 16-dic): cabeza seria del catálogo, nunca la sonrisa clásica.
	local look = lookFrom(rng:NextInteger(1, #Outfits.SkinTones), Outfits.PickNpcFaceIndex(rng))
	applyBody(humanoid, gender, roleId, look)
	dress(model, roleId, gender, look, 1, spec.Replace, extras)
	model:SetAttribute("NpcGender", gender)
end

local function onNpcTagged(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local npcType = instance:GetAttribute("NpcType")
	if type(npcType) ~= "string" then
		warnOnce("npctype:" .. instance:GetFullName(), `{instance:GetFullName()} tiene la etiqueta Npc pero no el atributo NpcType`)
		return
	end
	task.spawn(OutfitService.DressNpc, instance, npcType, nil)
end

-- Ciclo de vida ----------------------------------------------------------------------

function OutfitService.Init()
	-- El personaje nace sin la apariencia del jugador; la pone este servicio.
	StarterPlayer.LoadCharacterAppearance = false
	Net.OnAction("Outfit", onOutfitAction)
end

function OutfitService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Tagged.Each(Tags.Npc, onNpcTagged)

	-- Prueba en Studio: escribe /genero H o /genero M en el chat.
	if RunService:IsStudio() then
		local function hookChat(player: Player)
			player.Chatted:Connect(function(message)
				local g = string.match(message, "^/genero%s+([HM])$")
				if g == "H" or g == "M" then
					setGender(player, g)
				end
			end)
		end
		Players.PlayerAdded:Connect(hookChat)
		for _, player in Players:GetPlayers() do
			hookChat(player)
		end
	end
end

return OutfitService
