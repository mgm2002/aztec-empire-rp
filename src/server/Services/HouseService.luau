--!strict
-- HouseService: comprar, rentar y perder casas; llaves; residencias de los
-- Nobles; casas de los Elite; "Ir a mi casa". Reglas en Config.Houses y
-- Shared.HouseRules (atributos de cada casa).
--
--   * Comprar: pago único al Emperador (sin Emperador, al imperio).
--   * Rentar a la ciudad: el 20% del precio cada 10 min, al Emperador. Si no
--     te alcanza tienes 1 min para juntarlo o pierdes la casa.
--   * Elite: hasta 3 casas; las ofrece en renta al precio que quiera y la
--     renta va a él. Quien le renta puede proponerle comprarla.
--   * Nobles: palacio A-D del recinto (no está en el catálogo) por orden de
--     nombramiento; queda vacante si muere, sube al trono, cambia de rol o sale.
--   * Al morir o salir del juego se pierde todo: la casa queda libre, se
--     borran las llaves (AgricultureService borra lo sembrado al cambiar
--     el dueño).
--
-- El cliente pide con RequestAction("Casa", { op = ..., casa = CasaId, ... }).
-- Todo lo que se ve en el menú sale de ReplicatedStorage.CasasInfo (copia de
-- los atributos de cada casa, para que se vean aunque la casa esté lejos).
--
-- Comandos en Studio:
--   /casalibre       suelta todas tus casas
--   /cobrar          cobra ya la renta de tu casa
--   /foto <letra> [n] cámara fija a una casa de esa letra sin HUD (fotos del
--                    menú); /foto solo regresa la cámara normal
--   /casa 12         te da la casa 12 (sin pagar)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Tags = require(Shared.Tags)
local Net = require(script.Parent.Parent.Util.Net)
local Requests = require(script.Parent.Parent.Util.Requests)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local Houses = Config.Houses

local HouseService = {
	Priority = 60,
}

local INFO_FOLDER = "CasasInfo"
local PLOT_TAG = Config.Agriculture.Plot.Tag

-- Atributos de la casa que se copian a CasasInfo.
local MIRRORED = {
	"CasaId", "Plantilla", "Chinampa", "OwnerUserId", "OwnerName", "TitularUserId", "TitularName",
	"Modo", "RentaElite", "EnRenta", "ProximoCobro", "Deuda", "Llaves", "LlavesSiembra", "LlavesComida", "AbiertaTodos",
	"Residencia", "NumSembrios", "SembriosVacios", "SembriosCreciendo", "SembriosListos", "PrecioPagado",
}
-- Lo que se borra cuando la casa queda libre.
local DYNAMIC = {
	"OwnerUserId", "OwnerName", "TitularUserId", "TitularName", "Modo", "RentaElite", "EnRenta",
	"ProximoCobro", "Deuda", "Llaves", "LlavesSiembra", "LlavesComida", "AbiertaTodos",
	"SembriosVacios", "SembriosCreciendo", "SembriosListos", "PrecioPagado",
}

local housesById: { [number]: Model } = {}
local infoById: { [number]: Folder } = {}
local plotsById: { [number]: { BasePart } } = {}
local graceUntil: { [number]: number } = {}
local lastHurt: { [Player]: number } = {}
local lastTeleport: { [Player]: number } = {}
local infoFolder: Folder? = nil

---------------------------------------------------------------- ayudas

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function set(house: Model, name: string, value: any)
	house:SetAttribute(name, value)
end

local function roleIdOf(player: Player): string
	local team = player.Team
	if team then
		for _, role in Config.Roles.List do
			if role.Team == team.Name then
				return role.Id
			end
		end
	end
	return Config.Roles.StartingRole
end

local function canHaveLetter(player: Player, letter: string): boolean
	local allowed = Houses.LettersByRole[roleIdOf(player)]
	return allowed == nil or table.find(allowed, letter) ~= nil
end

local function basePrice(house: Model): number?
	local letter = HouseRules.Letter(house)
	return if letter then Houses.Prices[letter] else nil
end

local function cityRent(house: Model): number
	local price = basePrice(house) or 0
	return EconomyService.Price(math.max(1, math.ceil(price * Houses.RentFraction)))
end

local function houseName(house: Model): string
	local id = house:GetAttribute("CasaId")
	local letter = HouseRules.Letter(house) or "?"
	return `{letter}{id}`
end

-- Paga de un jugador a otro (o al imperio si no hay a quién). true si alcanzó.
local function pay(payer: Player, receiver: Player?, amount: number, reason: string): boolean
	if amount <= 0 then
		return true
	end
	if receiver and receiver ~= payer and receiver.Parent then
		return DataService.TransferCacao(payer, receiver, amount, reason)
	end
	return DataService.SpendCacao(payer, amount, reason)
end

local function payToEmperor(payer: Player, amount: number, reason: string): boolean
	return pay(payer, EconomyService.GetEmperor(), amount, reason)
end

local function byUserId(userId: number?): Player?
	return if userId then Players:GetPlayerByUserId(userId) else nil
end

-- Casas (no residencias de Noble) que el jugador ocupa o de las que es dueño.
local function heldHouses(userId: number): { Model }
	local list = {}
	for _, house in housesById do
		if not HouseRules.IsNobleResidence(house)
			and (HouseRules.Owner(house) == userId or HouseRules.Titular(house) == userId)
		then
			table.insert(list, house)
		end
	end
	return list
end

local function maxHouses(player: Player): number
	return if roleIdOf(player) == "Elite" then Houses.MaxHousesElite else Houses.MaxHouses
end

local function residenceOf(player: Player): Model?
	-- Primero la casa normal; si no tiene, la residencia de Noble.
	local noble: Model? = nil
	for _, house in housesById do
		if HouseRules.Owner(house) == player.UserId then
			if not HouseRules.IsNobleResidence(house) then
				return house
			end
			noble = house
		end
	end
	return noble
end

local function mainDoor(house: Model): Instance?
	local fallback: Instance? = nil
	for _, child in house:GetChildren() do
		if CollectionService:HasTag(child, Tags.HouseDoor) then
			if child.Name == "Puerta_Principal" then
				return child
			end
			fallback = fallback or child
		end
	end
	return fallback
end

-- Lugar afuera de la puerta principal, mirando hacia ella.
local function outsideDoor(house: Model): CFrame
	local door = mainDoor(house)
	local aviso = door and door:FindFirstChild("Aviso")
	local interior = door and door:GetAttribute("Interior")
	if aviso and aviso:IsA("BasePart") and typeof(interior) == "Vector3" and interior.Magnitude > 0 then
		local inward = Vector3.new(interior.X, 0, interior.Z).Unit
		local spot = aviso.Position - inward * Houses.Teleport.OutsideStuds
		local ground = Workspace:Raycast(spot + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0))
		local y = if ground then ground.Position.Y + 3 else aviso.Position.Y
		local position = Vector3.new(spot.X, y, spot.Z)
		return CFrame.lookAt(position, position + inward)
	end
	local cf, size = house:GetBoundingBox()
	return cf * CFrame.new(0, -size.Y / 2 + 3, size.Z / 2 + Houses.Teleport.OutsideStuds)
end

-- Lugar adentro, pasando la puerta principal, mirando hacia dentro (toque de queda).
local function insideDoor(house: Model): CFrame
	local door = mainDoor(house)
	local aviso = door and door:FindFirstChild("Aviso")
	local interior = door and door:GetAttribute("Interior")
	if aviso and aviso:IsA("BasePart") and typeof(interior) == "Vector3" and interior.Magnitude > 0 then
		local inward = Vector3.new(interior.X, 0, interior.Z).Unit
		local spot = aviso.Position + inward * Houses.Teleport.OutsideStuds
		-- El rayo sale a la altura del aviso para pegar en el piso y no en el techo.
		local ground = Workspace:Raycast(Vector3.new(spot.X, aviso.Position.Y + 4, spot.Z), Vector3.new(0, -30, 0))
		local y = if ground then ground.Position.Y + 3 else aviso.Position.Y
		local position = Vector3.new(spot.X, y, spot.Z)
		return CFrame.lookAt(position, position + inward)
	end
	local cf, size = house:GetBoundingBox()
	return cf * CFrame.new(0, -size.Y / 2 + 3, 0)
end

local function moveCharacter(player: Player, target: CFrame)
	local character = player.Character
	if not character then
		return
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)
	character:PivotTo(target)
end

---------------------------------------------------------------- letrero

local function signText(house: Model): Strings.Ref
	local owner = HouseRules.Owner(house)
	if owner then
		local name = house:GetAttribute("OwnerName") or "?"
		if (house:GetAttribute("EnRenta") or 0) > 0 then
			return Strings.Ref("HOUSE_SIGN_FOR_RENT", { name = name })
		end
		return Strings.Ref("HOUSE_SIGN_OWNER", { name = name })
	end
	if HouseRules.IsNobleResidence(house) then
		return Strings.Ref("HOUSE_SIGN_NOBLE")
	end
	local letter = HouseRules.Letter(house) or "N"
	local class = Houses.ClassOfLetter[letter]
	return Strings.Ref("HOUSE_SIGN_FREE", { class = Strings.Ref(if class then class.Name else "HOUSE_CLASS_BAJA") })
end

local function updateSign(house: Model)
	local text = signText(house)
	for _, door in house:GetChildren() do
		if not CollectionService:HasTag(door, Tags.HouseDoor) then
			continue
		end
		local aviso = door:FindFirstChild("Aviso")
		if not (aviso and aviso:IsA("BasePart")) then
			continue
		end
		local gui = aviso:FindFirstChild("LetreroCasa")
		if not gui then
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "LetreroCasa"
			billboard.Size = UDim2.fromOffset(Houses.Sign.Width, Houses.Sign.Tall)
			billboard.StudsOffsetWorldSpace = Vector3.new(0, Houses.Sign.Height, 0)
			billboard.MaxDistance = Houses.Sign.MaxDistance
			billboard.LightInfluence = 0
			billboard.AlwaysOnTop = true -- que el muro o el techo no lo tapen
			-- Estilo códice como el menú de casas: papel claro, tinta y franja roja.
			local label = Instance.new("TextLabel")
			label.Name = "Texto"
			label.BackgroundColor3 = Color3.fromRGB(246, 234, 206)
			label.BackgroundTransparency = 0.05
			label.Size = UDim2.fromScale(1, 1)
			label.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
			label.TextColor3 = Color3.fromRGB(28, 20, 14)
			label.TextScaled = true
			label.TextStrokeTransparency = 1
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = Color3.fromRGB(28, 20, 14)
			stroke.Thickness = 2
			stroke.Parent = label
			local band = Instance.new("Frame")
			band.Name = "Franja"
			band.BackgroundColor3 = Color3.fromRGB(158, 46, 32)
			band.BorderSizePixel = 0
			band.Position = UDim2.new(0, -8, 1, 0)
			band.Size = UDim2.new(1, 16, 0, 4)
			band.Parent = label
			local padding = Instance.new("UIPadding")
			padding.PaddingLeft = UDim.new(0, 8)
			padding.PaddingRight = UDim.new(0, 8)
			padding.PaddingTop = UDim.new(0, 4)
			padding.PaddingBottom = UDim.new(0, 4)
			padding.Parent = label
			label.Parent = billboard
			billboard.Parent = aviso
			gui = billboard
		end
		local label = (gui :: Instance):FindFirstChild("Texto")
		if label and label:IsA("TextLabel") then
			Strings.Bind(label, "Text", text.k, text.a, text.c)
		end
	end
end

---------------------------------------------------------------- ocupar y soltar

local function clearDynamic(house: Model)
	for _, name in DYNAMIC do
		set(house, name, nil)
	end
	local id = house:GetAttribute("CasaId")
	if type(id) == "number" then
		graceUntil[id] = nil
	end
end

---------------------------------------------------------------- muebles de casas libres

-- Se mueven (no se copian) para que conserven sus avisos [E] y conexiones.
local furnitureStore: Folder? = nil
local emptyingReady = false

local function store(): Folder
	local folder = furnitureStore
	if not folder then
		local made = ServerStorage:FindFirstChild("MueblesCasasLibres")
		if not (made and made:IsA("Folder")) then
			made = Instance.new("Folder")
			made.Name = "MueblesCasasLibres"
			made.Parent = ServerStorage
		end
		folder = made :: Folder
		furnitureStore = folder
	end
	return folder :: Folder
end

local function hasWord(name: string, words: { string }): string?
	local lower = string.lower(name)
	for _, word in words do
		if string.find(lower, string.lower(word), 1, true) then
			return word
		end
	end
	return nil
end

local function isLight(item: Instance): boolean
	if hasWord(item.Name, Houses.KeepLights) then
		return true
	end
	if item:IsA("Fire") or item:IsA("Light") then
		return true
	end
	for _, d in item:GetDescendants() do
		if d:IsA("Fire") or d:IsA("Light") or CollectionService:HasTag(d, "LuzFuego") then
			return true
		end
	end
	return false
end

-- Alguien está usando el mueble: sentado en su Seat (lo paramos) o en una
-- pose de SistemaMuebles cerca de él (ese no se mueve; se reintenta luego).
local function inUse(item: Instance): boolean
	local seats: { Instance } = item:GetDescendants()
	table.insert(seats, item)
	for _, d in seats do
		if d:IsA("Seat") and d.Occupant then
			d.Occupant.Sit = false
		end
	end
	local center: Vector3, size: Vector3
	if item:IsA("Model") then
		local cf, s = item:GetBoundingBox()
		center, size = cf.Position, s
	elseif item:IsA("BasePart") then
		center, size = item.Position, item.Size
	else
		return false
	end
	local reach = size.Magnitude / 2 + 4
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and character:GetAttribute("PoseMueble") ~= nil then
			if (root.Position - center).Magnitude <= reach then
				return true
			end
		end
	end
	return false
end

local retryPending: { [Model]: boolean } = {}

-- Guarda los muebles de la casa libre, menos luces y 1 de cada básico.
local function stashFurniture(house: Model): number
	-- Los palacios de los Nobles conservan siempre sus muebles (Max).
	if not (Houses.EmptyWhenFree and emptyingReady) or HouseRules.IsNobleResidence(house) then
		return 0
	end
	local moved, busy = 0, false
	local id = tostring(house:GetAttribute("CasaId"))
	local holder: Instance? = store():FindFirstChild(id)
	local kept: { [string]: boolean } = {}
	for _, name in Houses.FurnitureFolders do
		local folder = house:FindFirstChild(name)
		if not folder then
			continue
		end
		for _, item in folder:GetChildren() do
			-- Primero los básicos (solo 1 de cada uno, aunque tenga fuego).
			local basic = hasWord(item.Name, Houses.KeepBasics)
			if basic then
				if not kept[basic] then
					kept[basic] = true
					continue
				end
			elseif isLight(item) then
				continue
			end
			if inUse(item) then
				busy = true
				continue
			end
			if not holder then
				local made = Instance.new("Folder")
				made.Name = id
				made.Parent = store()
				holder = made
			end
			local box = (holder :: Instance):FindFirstChild(name)
			if not box then
				local made = Instance.new("Folder")
				made.Name = name
				made.Parent = holder
				box = made
			end
			item.Parent = box
			moved += 1
		end
	end
	-- Alguien seguía acostado o sentado en algo: se vuelve a intentar.
	if busy and not retryPending[house] then
		retryPending[house] = true
		task.delay(15, function()
			retryPending[house] = nil
			if house.Parent and not HouseRules.Owner(house) then
				stashFurniture(house)
			end
		end)
	end
	return moved
end

local function restoreFurniture(house: Model)
	local holder = furnitureStore and furnitureStore:FindFirstChild(tostring(house:GetAttribute("CasaId")))
	if not holder then
		return
	end
	for _, box in holder:GetChildren() do
		local folder = house:FindFirstChild(box.Name)
		if not folder then
			box.Parent = house
			continue
		end
		for _, item in box:GetChildren() do
			item.Parent = folder
		end
	end
	holder:Destroy()
end

local function occupy(house: Model, player: Player, mode: string, titular: Player?)
	restoreFurniture(house)
	clearDynamic(house)
	set(house, "OwnerUserId", player.UserId)
	set(house, "OwnerName", player.DisplayName)
	set(house, "Modo", mode)
	if titular then
		set(house, "TitularUserId", titular.UserId)
		set(house, "TitularName", titular.DisplayName)
	end
	if mode == "renta" or mode == "rentaElite" then
		set(house, "ProximoCobro", now() + Houses.RentPeriod)
	end
	updateSign(house)
end

local function free(house: Model)
	clearDynamic(house)
	updateSign(house)
	stashFurniture(house)
end

-- El que vive ahí la deja (se fue, murió, la dejó o no pagó).
local function vacate(house: Model)
	local titular = byUserId(HouseRules.Titular(house))
	local owner = HouseRules.Owner(house)
	if house:GetAttribute("Modo") == "rentaElite" and titular and titular.UserId ~= owner then
		-- Vuelve a manos del Elite, sin inquilino (conserva lo que pagó).
		local paid = house:GetAttribute("PrecioPagado")
		occupy(house, titular, "compra", titular)
		set(house, "PrecioPagado", paid)
		return
	end
	free(house)
end

-- El dueño del título (un Elite) se va: sus inquilinos siguen, ahora con la ciudad.
local function dropTitle(house: Model)
	local owner = byUserId(HouseRules.Owner(house))
	if owner and owner.UserId ~= HouseRules.Titular(house) then
		set(house, "TitularUserId", nil)
		set(house, "TitularName", nil)
		set(house, "PrecioPagado", nil)
		set(house, "Modo", "renta")
		set(house, "RentaElite", nil)
		set(house, "EnRenta", nil)
		notify(owner, "HOUSE_LANDLORD_GONE", { rent = cityRent(house) })
		updateSign(house)
	else
		free(house)
	end
end

local function releaseAll(player: Player)
	for _, house in housesById do
		if HouseRules.Owner(house) == player.UserId then
			vacate(house)
		elseif HouseRules.Titular(house) == player.UserId then
			dropTitle(house)
		end
		-- Sus llaves en otras casas también se borran.
		for _, attr in { "Llaves", "LlavesSiembra", "LlavesComida" } do
			local ids = HouseRules.ParseIds(house:GetAttribute(attr))
			local index = table.find(ids, player.UserId)
			if index then
				table.remove(ids, index)
				set(house, attr, if #ids > 0 then HouseRules.JoinIds(ids) else nil)
			end
		end
	end
end

---------------------------------------------------------------- Nobles

local function nobleResidenceOf(player: Player): Model?
	for _, id in Houses.NobleResidences do
		local house = housesById[id]
		if house and HouseRules.Owner(house) == player.UserId then
			return house
		end
	end
	return nil
end

-- Quiénes ya eran Nobles: el palacio se entrega solo al ser NOMBRADO (pasar a
-- Noble), no al reaparecer tras morir.
local wasNoble: { [Player]: boolean } = {}

local function checkNoble(player: Player)
	local isNoble = roleIdOf(player) == "Noble"
	local residence = nobleResidenceOf(player)
	if isNoble and not wasNoble[player] then
		wasNoble[player] = true
		if residence then
			return
		end
		-- Nombrado: le toca el primer palacio vacante (A, luego B, C, D).
		for _, id in Houses.NobleResidences do
			local house = housesById[id]
			if house and not HouseRules.Owner(house) then
				occupy(house, player, "noble", player)
				notify(player, "HOUSE_NOBLE_GIVEN", { letter = HouseRules.Letter(house) or "" })
				return
			end
		end
		notify(player, "HOUSE_NOBLE_NONE")
	elseif not isNoble then
		wasNoble[player] = nil
		if residence then
			free(residence)
			notify(player, "HOUSE_NOBLE_LOST")
		end
	end
end

---------------------------------------------------------------- acciones

local function getHouse(data: any): Model?
	local id = type(data) == "table" and data.casa or nil
	return if type(id) == "number" then housesById[id] else nil
end

local function checkCanTake(player: Player, house: Model, ignore: Model?): boolean
	if HouseRules.IsNobleResidence(house) then
		notify(player, "HOUSE_ONLY_NOBLES")
		return false
	end
	local letter = HouseRules.Letter(house)
	if not letter or not Houses.Prices[letter] then
		return false
	end
	if not canHaveLetter(player, letter) then
		notify(player, if roleIdOf(player) == "Criminal" then "HOUSE_CRIMINAL" else "HOUSE_PEASANT_ONLY_LOW")
		return false
	end
	local count = 0
	for _, held in heldHouses(player.UserId) do
		if held ~= ignore then
			count += 1
		end
	end
	if count >= maxHouses(player) then
		notify(player, "HOUSE_LIMIT", { max = maxHouses(player) })
		return false
	end
	return true
end

local function buy(player: Player, house: Model)
	local owner = HouseRules.Owner(house)
	local renting = owner == player.UserId and house:GetAttribute("Modo") == "renta"
	if owner and not renting then
		notify(player, "HOUSE_TAKEN")
		return
	end
	if not checkCanTake(player, house, if renting then house else nil) then
		return
	end
	local price = EconomyService.Price(basePrice(house) or 0)
	if not payToEmperor(player, price, "House purchase") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	if renting then
		-- Conserva llaves y puerta; solo deja de pagar renta.
		set(house, "Modo", "compra")
		set(house, "TitularUserId", player.UserId)
		set(house, "TitularName", player.DisplayName)
		set(house, "ProximoCobro", nil)
		set(house, "Deuda", nil)
		graceUntil[house:GetAttribute("CasaId") :: number] = nil
	else
		occupy(house, player, "compra", player)
	end
	set(house, "PrecioPagado", price)
	notify(player, "HOUSE_BOUGHT", { price = price })
end

local function rent(player: Player, house: Model)
	local owner = HouseRules.Owner(house)
	local titular = byUserId(HouseRules.Titular(house))
	local eliteListing = (house:GetAttribute("EnRenta") or 0) :: number
	if owner == nil then
		if not checkCanTake(player, house) then
			return
		end
		local amount = cityRent(house)
		if not payToEmperor(player, amount, "House rent") then
			notify(player, "NOT_ENOUGH_CACAO")
			return
		end
		occupy(house, player, "renta", nil)
		notify(player, "HOUSE_RENTED", { rent = amount })
	elseif titular and owner == titular.UserId and eliteListing > 0 and titular ~= player then
		if not checkCanTake(player, house) then
			return
		end
		if not pay(player, titular, eliteListing, "House rent") then
			notify(player, "NOT_ENOUGH_CACAO")
			return
		end
		occupy(house, player, "rentaElite", titular)
		set(house, "RentaElite", eliteListing)
		notify(player, "HOUSE_RENTED", { rent = eliteListing })
		notify(titular, "HOUSE_ELITE_RENTED", { name = player.DisplayName, rent = eliteListing })
	else
		notify(player, "HOUSE_TAKEN")
	end
end

-- Dejarla a propósito devuelve la mitad de lo que se pagó (Houses.LeaveRefund).
-- La devuelve la ciudad; morir o salir del juego no devuelve nada (releaseAll).
local function refundLeave(player: Player, house: Model)
	local amount = HouseRules.LeaveRefund(house, player.UserId, Houses.LeaveRefund)
	if amount > 0 and DataService.AddCacao(player, amount, "House refund") then
		notify(player, "HOUSE_LEFT_REFUND", { amount = amount })
	else
		notify(player, "HOUSE_LEFT")
	end
end

local function leave(player: Player, house: Model)
	if HouseRules.Owner(house) == player.UserId then
		if HouseRules.IsNobleResidence(house) then
			notify(player, "HOUSE_NOBLE_CANT_LEAVE")
			return
		end
		local titular = HouseRules.Titular(house) == player.UserId
		local amount = HouseRules.LeaveRefund(house, player.UserId, Houses.LeaveRefund)
		vacate(house)
		if titular and amount > 0 and DataService.AddCacao(player, amount, "House refund") then
			notify(player, "HOUSE_LEFT_REFUND", { amount = amount })
		else
			notify(player, "HOUSE_LEFT")
		end
	elseif HouseRules.Titular(house) == player.UserId then
		refundLeave(player, house)
		dropTitle(house)
	end
end

local function setKeys(house: Model, attr: string, ids: { number })
	set(house, attr, if #ids > 0 then HouseRules.JoinIds(ids) else nil)
end

local function giveKey(player: Player, house: Model, targetId: any)
	if HouseRules.Owner(house) ~= player.UserId or type(targetId) ~= "number" then
		return
	end
	local target = byUserId(targetId)
	if not target or target == player then
		return
	end
	local keys = HouseRules.ParseIds(house:GetAttribute("Llaves"))
	if table.find(keys, targetId) then
		return
	end
	if #keys >= Houses.MaxKeys then
		notify(player, "HOUSE_KEYS_FULL", { max = Houses.MaxKeys })
		return
	end
	notify(player, "HOUSE_KEY_SENT", { name = target.DisplayName })
	Requests.Ask(target, "HOUSE_KEY_OFFER", { name = player.DisplayName }, function(accepted)
		if not accepted then
			notify(player, "HOUSE_KEY_DECLINED", { name = target.DisplayName })
			return
		end
		-- Revisar otra vez: pudo perder la casa mientras tanto.
		if HouseRules.Owner(house) ~= player.UserId or not target.Parent then
			return
		end
		local current = HouseRules.ParseIds(house:GetAttribute("Llaves"))
		if table.find(current, targetId) or #current >= Houses.MaxKeys then
			return
		end
		table.insert(current, targetId)
		setKeys(house, "Llaves", current)
		notify(player, "HOUSE_KEY_ACCEPTED", { name = target.DisplayName })
		notify(target, "HOUSE_KEY_GOT", { name = player.DisplayName })
	end)
end

local function removeKey(player: Player, house: Model, targetId: any)
	if HouseRules.Owner(house) ~= player.UserId or type(targetId) ~= "number" then
		return
	end
	for _, attr in { "Llaves", "LlavesSiembra", "LlavesComida" } do
		local ids = HouseRules.ParseIds(house:GetAttribute(attr))
		local index = table.find(ids, targetId)
		if index then
			table.remove(ids, index)
			setKeys(house, attr, ids)
		end
	end
	local target = byUserId(targetId)
	if target then
		notify(target, "HOUSE_KEY_REMOVED", { name = player.DisplayName })
	end
end

-- Permisos de cada llave: sembrar (LlavesSiembra) y comer (LlavesComida).
local function setKeyPermission(player: Player, house: Model, attr: string, targetId: any, on: any)
	if HouseRules.Owner(house) ~= player.UserId or type(targetId) ~= "number" then
		return
	end
	if not HouseRules.HasKey(house, targetId) then
		return
	end
	local ids = HouseRules.ParseIds(house:GetAttribute(attr))
	local index = table.find(ids, targetId)
	if on == true and not index then
		table.insert(ids, targetId)
	elseif on ~= true and index then
		table.remove(ids, index)
	end
	setKeys(house, attr, ids)
end

local function playersInside(house: Model): { Player }
	local cf, size = house:GetBoundingBox()
	local half = size / 2 + Vector3.new(2, 6, 2)
	local inside = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local p = cf:PointToObjectSpace(root.Position)
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				table.insert(inside, other)
			end
		end
	end
	return inside
end

local function kickVisitors(player: Player, house: Model)
	if HouseRules.Owner(house) ~= player.UserId then
		return
	end
	local count = 0
	local outside = outsideDoor(house)
	for index, other in playersInside(house) do
		if other ~= player and not HouseRules.HasKey(house, other.UserId) then
			moveCharacter(other, outside * CFrame.new((index % 4 - 1.5) * 3, 0, 0))
			notify(other, "HOUSE_KICKED", { name = player.DisplayName })
			count += 1
		end
	end
	notify(player, "HOUSE_KICK_DONE", { count = count })
end

local function goHome(player: Player)
	local house = residenceOf(player)
	if not house then
		notify(player, "HOUSE_NONE")
		return
	end
	local t = os.clock()
	local wait = Houses.Teleport.Cooldown - (t - (lastTeleport[player] or -math.huge))
	if wait > 0 then
		notify(player, "HOUSE_TP_WAIT", { seconds = math.ceil(wait) })
		return
	end
	if player:GetAttribute("Buscado") == true then
		notify(player, "HOUSE_TP_WANTED")
		return
	end
	if t - (lastHurt[player] or -math.huge) < Houses.Teleport.CombatSeconds then
		notify(player, "HOUSE_TP_COMBAT")
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	lastTeleport[player] = t
	player:SetAttribute("CasaTpListo", now() + Houses.Teleport.Cooldown)
	moveCharacter(player, outsideDoor(house))
end

local function setListing(player: Player, house: Model, price: any)
	if roleIdOf(player) ~= "Elite" or HouseRules.Titular(house) ~= player.UserId then
		return
	end
	if HouseRules.Owner(house) ~= player.UserId then
		return -- ya tiene inquilino
	end
	local value = if type(price) == "number" and price == price then math.floor(price) else 0
	if value <= 0 then
		set(house, "EnRenta", nil)
	else
		set(house, "EnRenta", math.clamp(value, Houses.EliteRent.Min, Houses.EliteRent.Max))
	end
	updateSign(house)
end

local function proposeBuy(player: Player, house: Model, amount: any)
	if HouseRules.Owner(house) ~= player.UserId or house:GetAttribute("Modo") ~= "rentaElite" then
		return
	end
	local elite = byUserId(HouseRules.Titular(house))
	if not elite then
		return
	end
	local offer = if type(amount) == "number" and amount == amount then math.floor(amount) else 0
	if offer < 1 or offer > 10000000 then
		return
	end
	if DataService.GetCacao(player) < offer then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	notify(player, "HOUSE_OFFER_SENT", { name = elite.DisplayName, amount = offer })
	Requests.Ask(elite, "HOUSE_OFFER", { name = player.DisplayName, amount = offer, house = houseName(house) }, function(accepted)
		if not accepted then
			notify(player, "HOUSE_OFFER_DECLINED", { name = elite.DisplayName })
			return
		end
		if HouseRules.Owner(house) ~= player.UserId or HouseRules.Titular(house) ~= elite.UserId then
			return
		end
		if not pay(player, elite, offer, "House purchase from Elite") then
			notify(player, "NOT_ENOUGH_CACAO")
			notify(elite, "HOUSE_OFFER_FAILED", { name = player.DisplayName })
			return
		end
		set(house, "TitularUserId", player.UserId)
		set(house, "TitularName", player.DisplayName)
		set(house, "PrecioPagado", offer)
		set(house, "Modo", "compra")
		set(house, "RentaElite", nil)
		set(house, "ProximoCobro", nil)
		set(house, "Deuda", nil)
		graceUntil[house:GetAttribute("CasaId") :: number] = nil
		updateSign(house)
		notify(player, "HOUSE_OFFER_ACCEPTED", { name = elite.DisplayName, amount = offer })
		notify(elite, "HOUSE_OFFER_SOLD", { name = player.DisplayName, amount = offer })
	end)
end

local function onAction(player: Player, data: any)
	if type(data) ~= "table" or not DataService.IsLoaded(player) then
		return
	end
	local op = data.op
	if op == "ir" then
		goHome(player)
		return
	end
	local house = getHouse(data)
	if not house then
		return
	end
	if op == "comprar" then
		buy(player, house)
	elseif op == "rentar" then
		rent(player, house)
	elseif op == "dejar" then
		leave(player, house)
	elseif op == "llave" then
		giveKey(player, house, data.userId)
	elseif op == "quitarLlave" then
		removeKey(player, house, data.userId)
	elseif op == "llaveSiembra" then
		setKeyPermission(player, house, "LlavesSiembra", data.userId, data.on)
	elseif op == "llaveComida" then
		setKeyPermission(player, house, "LlavesComida", data.userId, data.on)
	elseif op == "abierta" then
		if HouseRules.Owner(house) == player.UserId then
			set(house, "AbiertaTodos", if data.on == true then true else nil)
		end
	elseif op == "sacar" then
		kickVisitors(player, house)
	elseif op == "enRenta" then
		setListing(player, house, data.precio)
	elseif op == "proponer" then
		proposeBuy(player, house, data.cantidad)
	end
end

---------------------------------------------------------------- renta

local function chargeRent(house: Model, t: number)
	local mode = house:GetAttribute("Modo")
	if mode ~= "renta" and mode ~= "rentaElite" then
		return
	end
	local id = house:GetAttribute("CasaId") :: number
	local due = house:GetAttribute("ProximoCobro")
	if type(due) ~= "number" or t < due then
		return
	end
	local tenant = byUserId(HouseRules.Owner(house))
	if not tenant then
		vacate(house)
		return
	end
	local receiver: Player? = nil
	local amount: number
	if mode == "rentaElite" then
		receiver = byUserId(HouseRules.Titular(house))
		amount = (house:GetAttribute("RentaElite") or 0) :: number
	else
		receiver = EconomyService.GetEmperor()
		amount = cityRent(house)
	end
	if pay(tenant, receiver, amount, "House rent") then
		set(house, "ProximoCobro", math.max(due + Houses.RentPeriod, t + 1))
		set(house, "Deuda", nil)
		graceUntil[id] = nil
		notify(tenant, "HOUSE_RENT_PAID", { rent = amount })
		return
	end
	local limit = graceUntil[id]
	if not limit then
		graceUntil[id] = t + Houses.RentGrace
		set(house, "Deuda", amount)
		notify(tenant, "HOUSE_RENT_LATE", { rent = amount, seconds = Houses.RentGrace })
	elseif t >= limit then
		vacate(house)
		notify(tenant, "HOUSE_EVICTED")
	end
end

-- Cuántos sembríos de cada casa ocupada están vacíos, creciendo o listos.
local function updatePlotStats(house: Model, id: number)
	local plots = plotsById[id]
	if not plots or not HouseRules.Owner(house) then
		return
	end
	local empty, growing, ready = 0, 0, 0
	for _, part in plots do
		local state = part:GetAttribute("Estado")
		if state == "listo" then
			ready += 1
		elseif state == "creciendo" then
			growing += 1
		else
			empty += 1
		end
	end
	if house:GetAttribute("SembriosVacios") ~= empty then
		set(house, "SembriosVacios", empty)
	end
	if house:GetAttribute("SembriosCreciendo") ~= growing then
		set(house, "SembriosCreciendo", growing)
	end
	if house:GetAttribute("SembriosListos") ~= ready then
		set(house, "SembriosListos", ready)
	end
end

local function loop()
	while true do
		task.wait(2)
		local t = now()
		for id, house in housesById do
			if house.Parent then
				chargeRent(house, t)
				updatePlotStats(house, id)
			end
		end
	end
end

---------------------------------------------------------------- arranque

local function register(house: Instance)
	if not house:IsA("Model") then
		return
	end
	local id = house:GetAttribute("CasaId")
	if type(id) ~= "number" or housesById[id] then
		return
	end
	housesById[id] = house
	-- Nada de dueños guardados en el lugar (pruebas viejas con /dueno).
	for _, name in DYNAMIC do
		house:SetAttribute(name, nil)
	end
	if table.find(Houses.NobleResidences, id) then
		house:SetAttribute("Residencia", "Noble")
	end
	house:SetAttribute("NumSembrios", #(plotsById[id] or {}))

	local info = Instance.new("Folder")
	info.Name = house.Name
	for _, name in MIRRORED do
		info:SetAttribute(name, house:GetAttribute(name))
	end
	info:SetAttribute("Posicion", house:GetPivot().Position)
	info.Parent = infoFolder
	infoById[id] = info
	house.AttributeChanged:Connect(function(name)
		if table.find(MIRRORED, name) then
			info:SetAttribute(name, house:GetAttribute(name))
		end
		if name == "OwnerUserId" or name == "OwnerName" then
			updateSign(house)
		end
	end)
	updateSign(house)
	-- Casa agregada después del arranque: también queda vacía.
	if emptyingReady then
		stashFurniture(house)
	end
end

local function watchHealth(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last then
			lastHurt[player] = os.clock()
		end
		last = health
	end)
	humanoid.Died:Connect(function()
		-- Al morir se pierde la casa, y el palacio de Noble queda vacante
		-- para el siguiente Noble que se nombre (Max).
		releaseAll(player)
	end)
end

local function onPlayerAdded(player: Player)
	player:GetPropertyChangedSignal("Team"):Connect(function()
		checkNoble(player)
	end)
	task.defer(checkNoble, player)
	player.CharacterAdded:Connect(function(character)
		watchHealth(player, character)
	end)
	if player.Character then
		task.spawn(watchHealth, player, player.Character)
	end
end

local function onDevChat(player: Player, message: string)
	local letter, nth = string.match(message, "^/foto%s*(%a?)%s*(%d*)$")
	if letter then
		-- Cámara de foto para el menú: apunta a una casa de esa letra (cliente).
		-- "/foto L 2" = la segunda casa L (por CasaId), por si la primera se ve mal.
		letter = string.upper(letter)
		local ids = {}
		for id, house in housesById do
			if letter ~= "" and HouseRules.Letter(house) == letter then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		local pick = ids[math.clamp(tonumber(nth) or 1, 1, math.max(#ids, 1))]
		local chosen: Model? = if pick then housesById[pick] else nil
		if chosen then
			pcall(function()
				player:RequestStreamAroundAsync((chosen :: Model):GetPivot().Position, 5)
			end)
			-- Que el streaming cargue alrededor de la casa y no del personaje.
			player.ReplicationFocus = chosen.PrimaryPart or chosen:FindFirstChildWhichIsA("BasePart", true)
			player:SetAttribute("FotoCasa", chosen:GetAttribute("CasaId"))
			print(`[Dev] /foto {letter}: {chosen.Name}`)
		else
			player.ReplicationFocus = nil
			player:SetAttribute("FotoCasa", nil)
			print("[Dev] /foto: cámara normal")
		end
		return
	end
	if message == "/menucasa" then
		-- Abre el menú de casas desde el chat (para probar en Studio).
		player:SetAttribute("AbrirMenuCasa", os.clock())
		return
	end
	if message == "/casalibre" then
		releaseAll(player)
		print(`[Dev] /casalibre: {player.Name} ya no tiene casas`)
	elseif message == "/cobrar" then
		for _, house in housesById do
			if HouseRules.Owner(house) == player.UserId and house:GetAttribute("ProximoCobro") then
				set(house, "ProximoCobro", now())
			end
		end
		print("[Dev] /cobrar: la renta se cobra en 2 s")
	else
		local id = tonumber(string.match(message, "^/casa%s+(%d+)$") or "")
		if id then
			local house = housesById[id]
			if house then
				releaseAll(player)
				occupy(house, player, "compra", player)
				print(`[Dev] /casa: {house.Name} ahora es de {player.Name}`)
			else
				print(`[Dev] /casa: no existe la casa {id}`)
			end
		end
	end
end

---------------------------------------------------------------- para otros sistemas

-- Caja de cada casa (las casas no se mueven; se calcula una sola vez).
local boxes: { [Model]: { cf: CFrame, half: Vector3 } } = {}

-- ¿Está dentro de alguna casa (la suya o la de otro)? Lo usa el toque de queda.
function HouseService.IsInsideAnyHouse(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	local position = root.Position
	for _, house in housesById do
		local box = boxes[house]
		if not box then
			local cf, size = house:GetBoundingBox()
			box = { cf = cf, half = size / 2 + Vector3.new(2, 6, 2) }
			boxes[house] = box
		end
		local p = box.cf:PointToObjectSpace(position)
		if math.abs(p.X) <= box.half.X and math.abs(p.Y) <= box.half.Y and math.abs(p.Z) <= box.half.Z then
			return true
		end
	end
	return false
end

-- Lleva al jugador adentro de su casa (o de su residencia de Noble), sin la
-- espera de "Ir a mi casa". false si no tiene casa. Lo usa el toque de queda.
function HouseService.SendInside(player: Player): boolean
	local house = residenceOf(player)
	if not house then
		return false
	end
	moveCharacter(player, insideDoor(house))
	return true
end

function HouseService.Init()
	Net.OnAction("Casa", onAction)
end

function HouseService.Start()
	local folder = ReplicatedStorage:FindFirstChild(INFO_FOLDER)
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = INFO_FOLDER
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end
	infoFolder = folder :: Folder

	for _, part in Tagged.Get(PLOT_TAG) do
		local id = part:GetAttribute("CasaId")
		if type(id) == "number" and part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
			plotsById[id] = plotsById[id] or {}
			table.insert(plotsById[id], part)
		end
	end

	local casas = Workspace:WaitForChild("Casas", 30)
	if not casas then
		warn("[Casas] No encontré Workspace.Casas: el sistema de casas queda apagado")
		return
	end
	for _, house in casas:GetChildren() do
		register(house)
	end
	casas.ChildAdded:Connect(register)
	local count = 0
	for _ in housesById do
		count += 1
	end
	print(`[Casas] {count} casas listas`)

	-- Vaciar las casas libres un momento después de arrancar.
	if Houses.EmptyWhenFree then
		task.delay(Houses.EmptyDelay, function()
			emptyingReady = true
			local emptied, moved = 0, 0
			for _, house in housesById do
				if not HouseRules.Owner(house) then
					moved += stashFurniture(house)
					emptied += 1
				end
			end
			print(`[Casas] {emptied} casas libres sin muebles ({moved} muebles guardados; aparecen al ocuparlas)`)
		end)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		releaseAll(player)
		wasNoble[player] = nil
		lastHurt[player] = nil
		lastTeleport[player] = nil
	end)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				onDevChat(player, message)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
		print("[Dev] Casas: /casa <n>, /casalibre, /cobrar, /foto <letra> [n], /menucasa")
	end

	loop()
end

return HouseService
