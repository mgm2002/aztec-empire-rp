--!strict
-- OutfitService: viste a jugadores y NPC con el traje de su rol.
--
-- * Nadie conserva su avatar de Roblox (decisión de Max): el personaje
--   aparece sin apariencia (StarterPlayer.LoadCharacterAppearance = false)
--   y aquí se le pone el cuerpo único de hombre o mujer, la piel, la base 2D
--   del rol (Shirt/Pants) y los accesorios de ServerStorage > Vestimenta.
-- * Al cambiar de Team solo se cambia la ropa (el cuerpo se queda).
-- * El jugador elige hombre o mujer una vez (se guarda en su perfil) y el
--   Emperador elige diadema o penacho. Ambas cosas llegan por
--   RequestAction "Outfit" con { Gender = "H"|"M" } o { Crown = 1|2 }.
-- * NPC: cualquier modelo R15 con la etiqueta "Npc" y el atributo NpcType
--   (Campesino, Cargador, Comerciante, Guardia, Sacerdote) se viste solo.
--   Otros servicios también pueden llamar OutfitService.DressNpc(modelo, tipo, semilla).
--
-- * Después del género elige tono de piel (1..#Outfits.SkinTones) y rostro
--   (1..#Outfits.Faces): { Skin = n } y { Face = n } (Max, 14-dic).
--   Los NPC sacan tono y rostro al azar con su semilla.
--
-- Atributos del Player: Gender ("H", "M" o "" si no ha elegido), CrownStyle (1 o 2),
-- SkinTone y Face (0 = no ha elegido).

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
local DataService = require(script.Parent.DataService)

local Outfits = Config.Outfits

type Gender = "H" | "M"

local OutfitService = {}

local GENDER_CODE: { [number]: Gender } = { [1] = "H", [2] = "M" }
local CODE_OF: { [string]: number } = { H = 1, M = 2 }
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
-- Head = cabeza dinámica del catálogo (cara seria) o nil = cabeza del cuerpo + Face.
type Look = { Skin: Color3, Face: number, Head: number? }

local function lookFrom(skinIndex: any, faceIndex: any): Look
	local skin = if type(skinIndex) == "number" then Outfits.SkinTones[skinIndex] else nil
	local face = if type(faceIndex) == "number" then Outfits.Faces[faceIndex] else nil
	return {
		Skin = skin or Outfits.SkinColor,
		Face = if face and face.Id then face.Id else Outfits.Face,
		Head = if face then face.Head else nil,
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
local function applyBody(humanoid: Humanoid, gender: Gender, roleId: string, look: Look): boolean
	local ok, err = pcall(function()
		humanoid:ApplyDescriptionAsync(newDescription(gender, hairFor(roleId, gender), look))
	end)
	if not ok then
		warnOnce("body", `No se pudo poner el cuerpo: {err}`)
	end
	return ok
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

local function loadChoices(player: Player)
	DataService.WaitForProfile(player, 30)
	local code = DataService.GetSaved(player, "Gender")
	player:SetAttribute("Gender", if code then GENDER_CODE[code] or "" else "")
	player:SetAttribute("CrownStyle", DataService.GetSaved(player, "CrownStyle") or 1)
	local skin = DataService.GetSaved(player, "SkinTone")
	local face = DataService.GetSaved(player, "Face")
	player:SetAttribute("SkinTone", if type(skin) == "number" and Outfits.SkinTones[skin] then skin else 0)
	player:SetAttribute("Face", if type(face) == "number" and Outfits.Faces[face] then face else 0)
	-- Si ya apareció con el cuerpo por defecto y eligió otro, se corrige.
	if
		genderOf(player) ~= Outfits.DefaultGender
		or player:GetAttribute("CrownStyle") ~= 1
		or player:GetAttribute("SkinTone") ~= 0
		or player:GetAttribute("Face") ~= 0
	then
		dressPlayer(player)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		dressPlayer(player)
	end)
	task.spawn(loadChoices, player)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function setGender(player: Player, gender: Gender)
	if player:GetAttribute("Gender") == gender then
		return
	end
	player:SetAttribute("Gender", gender)
	DataService.SetSaved(player, "Gender", CODE_OF[gender])
	dressPlayer(player)
end

local function onOutfitAction(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if data.Gender == "H" or data.Gender == "M" then
		setGender(player, data.Gender)
	elseif type(data.Skin) == "number" and Outfits.SkinTones[data.Skin] then
		if player:GetAttribute("SkinTone") ~= data.Skin then
			player:SetAttribute("SkinTone", data.Skin)
			DataService.SetSaved(player, "SkinTone", data.Skin)
			dressPlayer(player)
		end
	elseif type(data.Face) == "number" and Outfits.Faces[data.Face] then
		if player:GetAttribute("Face") ~= data.Face then
			player:SetAttribute("Face", data.Face)
			DataService.SetSaved(player, "Face", data.Face)
			dressPlayer(player)
		end
	elseif data.Crown == 1 or data.Crown == 2 then
		if roleOf(player) ~= "Emperor" then
			return
		end
		player:SetAttribute("CrownStyle", data.Crown)
		DataService.SetSaved(player, "CrownStyle", data.Crown)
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
