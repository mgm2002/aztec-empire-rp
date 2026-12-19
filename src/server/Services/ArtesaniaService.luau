--!strict
-- ArtesaniaService: Cerámica, Textiles, Copal y Plumería (Maxi, 17-dic;
-- Config.Crafts; plan "Economía v2").
--
-- TIENDAS (mostradores)
--   * Cerámica y Textiles: los locales de la nave sur (el [E] va enfrente de su
--     vendedor, igual que Herramientas). Copal y Plumería: puestos de la plaza
--     (Model con la etiqueta PuestoCopal / PuestoPlumeria; si no hay, se arma un
--     puesto provisional en Config.Crafts.Shops[..].Fallback).
--   * Cada tienda compra al jugador lo que dice Buy (a precio fijo, con la
--     inflación, y cobra el tributo que va al Emperador) y le vende lo que dice
--     Sell. Lo que lleva Cap tiene existencias reales: lleno ya no se compra,
--     vacío ya no se vende. La ciudad usa cada minuto (Use x DemandScale) y
--     los NPC compradores (MarketNpcService) se llevan algunas sin bajar de Floor.
--   * Barro e hilo no llevan Cap: ilimitados, como las semillas.
--   * El artesano de la Plumería convierte plumas compradas en adornos (Make).
--
-- PRODUCCIÓN EN CASA
--   * Torno (cerámica) y telar (textiles): muebles de Mobiliario cuyo nombre lleva
--     "Torno" / "Telar", o piezas con la etiqueta TornoComunal / TelarComunal. Sin
--     muebles reales se ponen unos provisionales junto al fogón de cada casa.
--     Los usa quien puede comer en esa casa (dueño o llave), como el fogón.
--   * [E] abre el menú (ArtesaniaTallerController); el cliente pide
--     RequestAction("Artesania", { op = "empezar", station, item }). El servidor
--     quita la materia prima, sortea las rondas del minijuego de tiempo y las
--     publica en el atributo Config.Crafts.Home.Game.Attribute (JSON). El cliente
--     devuelve { op = "resultado", token, presses } con la hora del servidor en
--     que presionó y el servidor revisa cada una contra el marcador.
--   * 2 aciertos de 3 = sale la pieza; 3 = sale y se devuelve 1 de materia prima.
--
-- OFRENDAS
--   * AltarService llama OfferCheck / OfferTake: 1 copal por ofrenda; las del
--     Templo Mayor (grandes) piden además una joya en la mano o una pieza de
--     cerámica del morral. El Séquito NO ayuda.
--
-- Existencias: atributos de ReplicatedStorage.Artesania ("<Tienda>_<Id>").
-- Comandos de prueba (solo Studio, por el chat):
--   /artesania Ceramica Cuenco 10     pone las existencias
--   /artesania dar Escombro 50        te da objetos

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local Config = require(Shared.Config)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Tags = require(Shared.Tags)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local JewelryService = require(script.Parent.JewelryService)
local LifeService = require(script.Parent.LifeService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Crafts = Config.Crafts
local Agriculture = Config.Agriculture
local Home = Crafts.Home
local Game = Home.Game
local rng = Random.new()

local ArtesaniaService = {
	-- Init antes que InventoryService (60): pone las piezas de los objetos antes
	-- de que se copien a ReplicatedStorage.ObjetosVista.
	-- Start después de ToolShopService (125) y antes de MarketNpcService (130).
	Priority = 58,
}

local stockFolder: Folder? = nil
local stocks: { [string]: number } = {} -- "<Tienda>_<Id>" -> existencias (con decimales)
local counters: { [string]: { BasePart } } = {}
local nextMake: { [string]: number } = {}

---------------------------------------------------------------- utilidades

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function roleIdOf(player: Player): string
	local ok, role = pcall(RoleSpawnService.RoleOf, player)
	if ok and role and role.Id then
		return role.Id
	end
	return Config.Roles.StartingRole
end

local function itemName(id: string): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, "lower") else id
end

local function stockKey(shopId: string, id: string): string
	return shopId .. "_" .. id
end

local function entryOf(shop: any, id: any): any
	if type(id) ~= "string" then
		return nil
	end
	for _, entry in shop.Entries do
		if entry.Id == id then
			return entry
		end
	end
	return nil
end

local function root(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function shuffled<T>(list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

---------------------------------------------------------------- objetos provisionales

-- Pieza provisional de cada objeto nuevo (si el modelo de Blender aún no está en
-- ServerStorage.Agricultura.Objetos), para la mano y el ícono de la barra.
local function ensurePieces()
	local base = ServerStorage:FindFirstChild("Agricultura")
	if not base then
		base = Instance.new("Folder")
		base.Name = "Agricultura"
		base.Parent = ServerStorage
	end
	assert(base)
	local objects = base:FindFirstChild("Objetos")
	if not objects then
		objects = Instance.new("Folder")
		objects.Name = "Objetos"
		objects.Parent = base
	end
	assert(objects)
	for _, def in Crafts.Items do
		if not objects:FindFirstChild(def.Id) then
			local piece = Instance.new("Part")
			piece.Name = def.Id
			piece.Shape = def.Shape or Enum.PartType.Block
			piece.Size = def.Size
			piece.Color = def.Color
			piece.Material = def.Material
			piece.Anchored = true
			piece.CanCollide = false
			piece:SetAttribute("Provisional", true)
			piece.Parent = objects
		end
	end
end

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(Crafts.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = Crafts.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

local function setStock(shop: any, entry: any, value: number)
	if not entry.Cap then
		return
	end
	local key = stockKey(shop.Id, entry.Id)
	local clamped = math.clamp(value, 0, entry.Cap)
	stocks[key] = clamped
	folder():SetAttribute(key, math.floor(clamped))
end

local function stockOf(shop: any, entry: any): number
	return stocks[stockKey(shop.Id, entry.Id)] or 0
end

function ArtesaniaService.GetStock(shopId: string, id: string): number
	return math.floor(stocks[stockKey(shopId, id)] or 0)
end

---------------------------------------------------------------- mostradores

local function nearestCounter(player: Player, shopId: string, maxDistance: number): BasePart?
	local part = root(player)
	if not part then
		return nil
	end
	for _, counter in counters[shopId] or {} do
		if counter.Parent and (part.Position - counter.Position).Magnitude <= maxDistance then
			return counter
		end
	end
	return nil
end

-- La pieza del mostrador (para que los NPC se paren), o nil.
function ArtesaniaService.CounterPart(shopId: string): BasePart?
	for _, counter in counters[shopId] or {} do
		if counter.Parent and counter:IsDescendantOf(Workspace) then
			return counter
		end
	end
	return nil
end

local function addPrompt(part: BasePart, shop: any)
	local old = part:FindFirstChild("ArtesaniaTienda")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ArtesaniaTienda"
	prompt:SetAttribute("Tienda", shop.Id)
	Strings.Bind(prompt, "ActionText", shop.Action)
	Strings.Bind(prompt, "ObjectText", shop.Title)
	prompt.MaxActivationDistance = Crafts.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
end

local function register(shop: any, part: BasePart)
	local list = counters[shop.Id]
	if not list then
		list = {}
		counters[shop.Id] = list
	end
	if table.find(list, part) then
		return
	end
	table.insert(list, part)
	addPrompt(part, shop)
end

-- Pieza invisible del [E], sobre el mostrador y enfrente del vendedor (como Herramientas).
local function makeLocalCounter(shop: any, at: Vector3, facing: Vector3)
	local name = "Artesania_Mostrador_" .. shop.Id
	local old = Workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(2, 1, 2)
	part.CFrame = CFrame.lookAt(at, at + facing)
	part.Parent = Workspace
	register(shop, part)
end

local function localShopOf(spot: Instance): (any, Instance?)
	local node = spot.Parent
	while node and node ~= Workspace do
		local lower = string.lower(node.Name)
		for _, shop in Crafts.Shops do
			for _, word in shop.Words do
				if string.find(lower, word, 1, true) then
					return shop, node
				end
			end
		end
		node = node.Parent
	end
	return nil, nil
end

local function onVendor(spot: Instance)
	if not spot:IsA("BasePart") then
		return
	end
	local shop, owner = localShopOf(spot)
	if not (shop and owner) or (counters[shop.Id] and #counters[shop.Id] > 0) then
		return
	end
	-- El local ya vende: se quita su letrero de "Próximamente".
	for _, d in owner:GetDescendants() do
		if d.Name == "Letrero_Proximamente" then
			d:Destroy()
		end
	end
	local look = Vector3.new(spot.CFrame.LookVector.X, 0, spot.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local feet = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	makeLocalCounter(shop, feet + look * 3 + Vector3.new(0, 4.3, 0), look)
end

local function counterIn(model: Instance): BasePart?
	if model:IsA("BasePart") then
		return model
	end
	local named = model:FindFirstChild("Mostrador", true)
	if named and named:IsA("BasePart") then
		return named
	end
	local best: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (not best or d.Size.Magnitude > best.Size.Magnitude) then
			best = d
		end
	end
	return best
end

local function onStall(shop: any, model: Instance)
	if not (model:IsA("Model") or model:IsA("BasePart")) then
		return
	end
	local part = counterIn(model)
	if part then
		register(shop, part)
	else
		warn(`[Artesanía] {model:GetFullName()} no tiene piezas para el [E]`)
	end
end

-- Puesto provisional (mesa con letrero) mientras no esté el modelo.
local function buildStall(shop: any)
	local at = shop.Fallback
	local hit = Workspace:Raycast(Vector3.new(at.X, 400, at.Z), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local origin = Vector3.new(at.X, ground, at.Z)
	local base = CFrame.lookAt(origin, origin + shop.Facing)
	local model = Instance.new("Model")
	model.Name = "Puesto_" .. shop.Id .. "_Provisional"
	local function piece(name: string, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = base * offset
		part.Color = color
		part.Material = material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end
	local wood = Color3.fromRGB(120, 84, 52)
	piece("Mostrador", CFrame.new(0, 1.7, 0), Vector3.new(7, 3.4, 3), wood, Enum.Material.Wood)
	piece("PosteIzq", CFrame.new(-3.2, 4.4, -1.2), Vector3.new(0.5, 8.8, 0.5), wood, Enum.Material.Wood)
	piece("PosteDer", CFrame.new(3.2, 4.4, -1.2), Vector3.new(0.5, 8.8, 0.5), wood, Enum.Material.Wood)
	piece("Techo", CFrame.new(0, 8.9, -1.2), Vector3.new(8, 0.5, 4.4), Color3.fromRGB(196, 168, 110), Enum.Material.Fabric)
	local board = piece("Letrero", CFrame.new(0, 6.6, -2.6), Vector3.new(6, 1.6, 0.3), Color3.fromRGB(226, 208, 168), Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(120, 34, 24)
	Strings.Bind(label, "Text", shop.Title)
	label.Parent = gui
	gui.Parent = board
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, shop.Tag)
end

---------------------------------------------------------------- comprar y vender

local function canTrade(player: Player, shopId: string): (any, BasePart?)
	local shop = Crafts.ShopsById[shopId]
	if not shop then
		return nil, nil
	end
	if roleIdOf(player) and Crafts.ForbiddenRoles[roleIdOf(player)] then
		notify(player, "CRAFT_CRIMINAL")
		return nil, nil
	end
	local counter = nearestCounter(player, shopId, Crafts.MaxDistance)
	if not counter then
		notify(player, "CRAFT_TOO_FAR")
		return nil, nil
	end
	return shop, counter
end

local function sell(player: Player, shop: any, entry: any)
	if not entry.Buy then
		return
	end
	local bundle = entry.Bundle or 1
	local have = InventoryService.Count(player, entry.Id)
	if have < bundle then
		notify(player, "CRAFT_NONE", { item = itemName(entry.Id), n = bundle })
		return
	end
	local amount = have
	if entry.Cap then
		amount = math.min(amount, math.floor(entry.Cap - math.floor(stockOf(shop, entry))))
	end
	amount -= amount % bundle
	if amount < bundle then
		notify(player, "CRAFT_TOO_MUCH", { item = itemName(entry.Id) })
		return
	end
	if not InventoryService.Remove(player, entry.Id, amount) then
		return
	end
	setStock(shop, entry, stockOf(shop, entry) + amount)
	local gross = EconomyService.Price(amount / bundle * entry.Buy)
	local net, tax = EconomyService.ApplyTax(player, gross)
	DataService.AddCacao(player, net, "Artesania")
	notify(player, "CRAFT_SOLD", { count = amount, item = itemName(entry.Id), price = net, tax = tax })
	ActionAnim.Play(player, "Entregar", 0.9)
end

local function buy(player: Player, shop: any, entry: any, requested: any)
	if not entry.Sell then
		return
	end
	local n = if type(requested) == "number" and requested >= Crafts.BuyBatch then Crafts.BuyBatch else 1
	if entry.Cap then
		n = math.min(n, math.floor(stockOf(shop, entry)))
		if n < 1 then
			notify(player, "CRAFT_SOLD_OUT", { item = itemName(entry.Id) })
			return
		end
	end
	n = math.min(n, InventoryService.Room(player, entry.Id))
	if n < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	local price = EconomyService.Price(entry.Sell) * n
	if not DataService.SpendCacao(player, price, "Artesania") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	local added = InventoryService.Add(player, entry.Id, n)
	if added < n then
		-- No debería pasar (se revisó el espacio); se devuelve lo que no cupo.
		DataService.AddCacao(player, EconomyService.Price(entry.Sell) * (n - added), "Artesania")
	end
	setStock(shop, entry, stockOf(shop, entry) - added)
	notify(player, "CRAFT_BOUGHT", { count = added, item = itemName(entry.Id), price = EconomyService.Price(entry.Sell) * added })
	ActionAnim.Play(player, "Entregar", 0.9)
end

-- Clientes NPC (MarketNpcService): se llevan piezas sin bajar de `floor`
-- (fracción del tope). Devuelve true si se llevaron algo.
function ArtesaniaService.NpcTake(shopId: string, amount: number, floor: number): boolean
	local shop = Crafts.ShopsById[shopId]
	if not (shop and Crafts.Enabled) then
		return false
	end
	for _, entry in shuffled(shop.Entries) do
		if entry.Sell and entry.Cap then
			local have = math.floor(stockOf(shop, entry))
			local taken = math.min(math.floor(amount), have - math.ceil(entry.Cap * floor))
			if taken > 0 then
				setStock(shop, entry, stockOf(shop, entry) - taken)
				return true
			end
		end
	end
	return false
end

local function onShopRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" or type(data.shop) ~= "string" then
		return
	end
	if not Crafts.Enabled then
		notify(player, "CRAFT_COMING_SOON")
		return
	end
	local shop, _ = canTrade(player, data.shop)
	if not shop then
		return
	end
	local entry = entryOf(shop, data.item)
	if not entry then
		return
	end
	if data.op == "vender" then
		sell(player, shop, entry)
	elseif data.op == "comprar" then
		buy(player, shop, entry, data.n)
	end
end

---------------------------------------------------------------- torno y telar (producción en casa)

type Station = {
	instance: Instance,
	part: BasePart,
	kind: string,
	communal: boolean,
}

type Session = {
	token: number,
	recipe: any,
	station: Station,
	t0: number, -- hora del servidor en que empieza la ronda 1
	clock: number, -- os.clock() al empezar
	rounds: { { c: number, h: number, p: number } },
	closed: boolean,
}

local stations: { [Instance]: Station } = {}
local sessions: { [Player]: Session } = {}
local sessionToken = 0

local function stationPart(model: Instance): BasePart?
	if model:IsA("BasePart") then
		return model
	end
	if model:IsA("Model") then
		if model.PrimaryPart then
			return model.PrimaryPart
		end
		local best: BasePart? = nil
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and (not best or part.Size.Magnitude > best.Size.Magnitude) then
				best = part
			end
		end
		return best
	end
	return nil
end

local function addStation(instance: Instance, kind: string, communal: boolean)
	if stations[instance] then
		return
	end
	local part = stationPart(instance)
	if not part then
		return
	end
	local def = Home.Stations[kind]
	local old = part:FindFirstChild("TallerAncla")
	if old then
		old:Destroy()
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "TallerAncla"
	anchor.Parent = part -- primero el padre: sin padre, WorldPosition se guarda como posición local
	anchor.WorldPosition = if instance:IsA("Model")
		then (instance :: Model):GetBoundingBox().Position + Vector3.new(0, 2.2, 0)
		else part.Position + Vector3.new(0, part.Size.Y / 2 + 2.2, 0)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ArtesaniaTallerPrompt"
	prompt:SetAttribute("Estacion", kind)
	Strings.Bind(prompt, "ActionText", def.Action)
	Strings.Bind(prompt, "ObjectText", def.Title)
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = Home.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = anchor
	stations[instance] = { instance = instance, part = part, kind = kind, communal = communal }
	instance.Destroying:Connect(function()
		stations[instance] = nil
	end)
end

-- Torno y telar provisionales: dos muebles chicos sin colisión junto al fogón de la casa.
local function buildProvisional(house: Instance, furniture: Instance, kind: string, around: CFrame, offset: number)
	local def = Home.Stations[kind]
	local at = around * CFrame.new(offset, 0, 0)
	local model = Instance.new("Model")
	model.Name = (if kind == "Torno" then "Torno" else "Telar") .. "_Provisional"
	local function piece(name: string, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material
		part.Shape = shape or Enum.PartType.Block
		part.Parent = model
		return part
	end
	local wood = Color3.fromRGB(120, 84, 52)
	if kind == "Torno" then
		local base = piece("Base", at * CFrame.new(0, 0.9, 0), Vector3.new(0.6, 1.8, 0.6), wood, Enum.Material.Wood)
		piece("Disco", at * CFrame.new(0, 1.9, 0), Vector3.new(0.3, 2.2, 2.2), Color3.fromRGB(168, 96, 60), Enum.Material.Sand, Enum.PartType.Cylinder).CFrame = at
			* CFrame.new(0, 1.9, 0)
			* CFrame.Angles(0, 0, math.rad(90))
		model.PrimaryPart = base
	else
		local left = piece("MarcoIzq", at * CFrame.new(-1.3, 1.6, 0), Vector3.new(0.4, 3.2, 0.4), wood, Enum.Material.Wood)
		piece("MarcoDer", at * CFrame.new(1.3, 1.6, 0), Vector3.new(0.4, 3.2, 0.4), wood, Enum.Material.Wood)
		piece("Barra", at * CFrame.new(0, 3.1, 0), Vector3.new(3, 0.3, 0.3), wood, Enum.Material.Wood)
		piece("Tejido", at * CFrame.new(0, 1.9, 0), Vector3.new(2.4, 2, 0.1), Color3.fromRGB(176, 52, 44), Enum.Material.Fabric)
		model.PrimaryPart = left
	end
	model:SetAttribute("Provisional", true)
	model.Parent = furniture
	addStation(model, kind, false)
	return def
end

local function setupHouse(house: Instance)
	if not house:IsA("Model") then
		return
	end
	local furniture: Instance? = nil
	for _, name in Config.Houses.FurnitureFolders do
		furniture = furniture or house:FindFirstChild(name)
	end
	if not furniture then
		return
	end
	local stove: Instance? = nil
	local found: { [string]: boolean } = {}
	for _, child in furniture:GetChildren() do
		local lower = string.lower(child.Name)
		for kind, def in Home.Stations do
			if string.find(lower, def.Word, 1, true) and (child:IsA("Model") or child:IsA("BasePart")) then
				addStation(child, kind, false)
				found[kind] = true
			end
		end
		if not stove and string.find(lower, "fogon", 1, true) then
			stove = child
		end
	end
	if Home.Provisional and stove then
		local cframe: CFrame
		if stove:IsA("Model") then
			cframe = (stove :: Model):GetBoundingBox()
		elseif stove:IsA("BasePart") then
			cframe = (stove :: BasePart).CFrame
		else
			return
		end
		-- Al ras del piso del fogón, mirando como la casa.
		local face = CFrame.new(cframe.Position) * CFrame.Angles(0, math.atan2(-cframe.LookVector.X, -cframe.LookVector.Z), 0)
		local floorY = cframe.Position.Y - (if stove:IsA("Model") then (stove :: Model):GetExtentsSize().Y / 2 else (stove :: BasePart).Size.Y / 2)
		face = CFrame.new(face.Position.X, floorY, face.Position.Z) * face.Rotation
		for kind, def in Home.Stations do
			if not found[kind] then
				buildProvisional(house, furniture, kind, face, def.Offset)
			end
		end
	end
end

local function canUseStation(player: Player, station: Station): (boolean, string?)
	if Crafts.ForbiddenRoles[roleIdOf(player)] then
		return false, "CRAFT_CRIMINAL"
	end
	if station.communal then
		return true, nil
	end
	local house = HouseRules.HouseOf(station.instance)
	if not house or HouseRules.Owner(house) == nil then
		return false, "CRAFT_HOUSE_FREE"
	end
	if not HouseRules.CanEat(house, player.UserId) then
		return false, "CRAFT_NOT_YOURS"
	end
	return true, nil
end

-- La estación de ese tipo más cercana que el jugador pueda usar (o el motivo).
local function nearStation(player: Player, kind: string): (Station?, string?)
	local part = root(player)
	if not part then
		return nil, nil
	end
	local best: Station? = nil
	local bestDistance = Home.MaxDistance
	local reason: string? = "CRAFT_STATION_FAR"
	for _, station in stations do
		if station.kind == kind and station.part.Parent and station.part:IsDescendantOf(Workspace) then
			local distance = (station.part.Position - part.Position).Magnitude
			if distance <= bestDistance then
				local ok, why = canUseStation(player, station)
				if ok then
					best, bestDistance = station, distance
				else
					reason = why
				end
			end
		end
	end
	return best, if best then nil else reason
end

-- Posición del marcador (0 a 1) a los `t` segundos de empezar la ronda.
local function markerAt(t: number, period: number): number
	local phase = (t / period) % 2
	return if phase <= 1 then phase else 2 - phase
end

local function endSession(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	if session then
		session.closed = true
	end
	player:SetAttribute(Game.Attribute, nil)
	ActionAnim.Stop(player, "Revolver")
end

local function refund(player: Player, recipe: any, factor: number?)
	for id, amount in recipe.Needs do
		local back = if factor then math.max(0, math.floor(amount * factor)) else amount
		if back > 0 then
			InventoryService.Add(player, id, back)
		end
	end
end

local function startGame(player: Player, kind: any, recipeId: any)
	if type(kind) ~= "string" or type(recipeId) ~= "string" then
		return
	end
	local recipe = Crafts.RecipesById[recipeId]
	if not recipe or recipe.Station ~= kind or not Home.Stations[kind] then
		return
	end
	if sessions[player] then
		notify(player, "CRAFT_BUSY")
		return
	end
	local station, why = nearStation(player, kind)
	if not station then
		notify(player, why or "CRAFT_STATION_FAR")
		return
	end
	for id, amount in recipe.Needs do
		if InventoryService.Count(player, id) < amount then
			notify(player, "CRAFT_MISSING", { item = itemName(id), n = amount })
			return
		end
	end
	for id, amount in recipe.Needs do
		InventoryService.Remove(player, id, amount)
	end
	if InventoryService.Room(player, recipe.Id) < 1 then
		refund(player, recipe)
		notify(player, "INVENTORY_FULL")
		return
	end

	local rounds = {}
	for i = 1, Game.Rounds do
		table.insert(rounds, {
			c = 0.25 + rng:NextNumber() * 0.5,
			h = Game.ZoneHalf[i] or Game.ZoneHalf[#Game.ZoneHalf],
			p = Game.Periods[i] or Game.Periods[#Game.Periods],
		})
	end
	sessionToken += 1
	local session: Session = {
		token = sessionToken,
		recipe = recipe,
		station = station,
		t0 = Workspace:GetServerTimeNow() + Game.StartDelay,
		clock = os.clock(),
		rounds = rounds,
		closed = false,
	}
	sessions[player] = session
	local total = Game.StartDelay + Game.Rounds * Game.RoundSeconds
	ActionAnim.Play(player, "Revolver", total + 1)
	player:SetAttribute(
		Game.Attribute,
		HttpService:JSONEncode({
			token = session.token,
			station = kind,
			item = recipe.Id,
			t0 = session.t0,
			rs = Game.RoundSeconds,
			rounds = rounds,
		})
	)
	notify(player, "CRAFT_STARTED", { item = itemName(recipe.Id) })

	-- Vigila: si te alejas o mueres se cancela (antes de que empiece la primera
	-- ronda se devuelve la materia prima; después ya no, para no abortar al fallar).
	task.spawn(function()
		local deadline = os.clock() + total + 8
		while os.clock() < deadline do
			task.wait(0.4)
			if session.closed or sessions[player] ~= session then
				return
			end
			local part = root(player)
			local far = not part or (part.Position - station.part.Position).Magnitude > Home.MoveCancel
			if far or not player.Parent then
				local started = Workspace:GetServerTimeNow() >= session.t0
				endSession(player)
				if player.Parent and part and not started then
					refund(player, recipe)
				end
				if player.Parent and part then
					notify(player, "CRAFT_CANCELLED")
				end
				return
			end
		end
		if sessions[player] == session then
			endSession(player) -- no mandó el resultado a tiempo: se pierde
			notify(player, "CRAFT_TIMEOUT")
		end
	end)
end

local function finishGame(player: Player, token: any, presses: any)
	local session = sessions[player]
	if not session or session.closed or token ~= session.token or type(presses) ~= "table" then
		return
	end
	-- Hay que haber esperado hasta que empiece la última ronda.
	if os.clock() - session.clock < Game.StartDelay + (Game.Rounds - 1) * Game.RoundSeconds then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local hits = 0
	for i, round in session.rounds do
		local t = presses[i]
		if type(t) == "number" and t == t then
			local windowStart = session.t0 + (i - 1) * Game.RoundSeconds
			if t >= windowStart - 0.2 and t <= windowStart + Game.RoundSeconds + 0.4 and t <= now + 0.5 then
				local position = markerAt(math.max(0, t - windowStart), round.p)
				if math.abs(position - round.c) <= round.h + Game.Tolerance then
					hits += 1
				end
			end
		end
	end
	local recipe = session.recipe
	endSession(player)
	if hits < Game.MinHits then
		notify(player, "CRAFT_RUINED", { item = itemName(recipe.Id), hits = hits, rounds = Game.Rounds })
		return
	end
	local added = InventoryService.Add(player, recipe.Id, 1)
	if added < 1 then
		refund(player, recipe)
		notify(player, "INVENTORY_FULL")
		return
	end
	if hits >= Game.Rounds then
		for id, _ in recipe.Needs do
			InventoryService.Add(player, id, Game.PerfectRefund)
			break
		end
		notify(player, "CRAFT_MADE_PERFECT", { item = itemName(recipe.Id) })
	else
		notify(player, "CRAFT_MADE", { item = itemName(recipe.Id), hits = hits, rounds = Game.Rounds })
	end
	ActionAnim.Play(player, "Entregar", 0.9)
end

local function onHomeRequest(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if data.op == "empezar" then
		if not Crafts.Enabled then
			notify(player, "CRAFT_COMING_SOON")
			return
		end
		startGame(player, data.station, data.item)
	elseif data.op == "resultado" then
		finishGame(player, data.token, data.presses)
	elseif data.op == "cancelar" then
		local session = sessions[player]
		if session and Workspace:GetServerTimeNow() < session.t0 then
			endSession(player)
			refund(player, session.recipe)
		end
	end
end

---------------------------------------------------------------- ofrendas (AltarService)

-- ¿Puede ofrendar con esto? large = altar del Templo Mayor. Devuelve (true) o
-- (false, claveDelAviso).
function ArtesaniaService.OfferCheck(player: Player, large: boolean): (boolean, string?)
	if not Crafts.Enabled then
		return true, nil
	end
	if InventoryService.Count(player, "Copal") < 1 then
		return false, "ALTAR_NEED_COPAL"
	end
	if large then
		local held = InventoryService.Held(player)
		if held and held.Kind == "Jewel" then
			return true, nil
		end
		for _, recipe in Crafts.Recipes do
			if recipe.OfferJoy and InventoryService.Count(player, recipe.Id) > 0 then
				return true, nil
			end
		end
		return false, "ALTAR_NEED_PIECE"
	end
	return true, nil
end

-- Cobra la ofrenda: 1 copal y, si es grande, una pieza (la joya que traiga en la
-- mano o la pieza de cerámica más barata). Una joya en la mano en un altar chico
-- también se entrega, como antes (Config.Jewelry). Devuelve (Alegría extra,
-- nombre de lo ofrendado o nil, "Jewel" | "Craft" | nil).
function ArtesaniaService.OfferTake(player: Player, large: boolean): (number, any, string?)
	if not Crafts.Enabled then
		return 0, nil, nil
	end
	InventoryService.Remove(player, "Copal", 1)
	local joy, name = JewelryService.TakeOffering(player)
	if joy > 0 then
		return joy, name, "Jewel"
	end
	if large then
		for _, recipe in Crafts.Recipes do
			if recipe.OfferJoy and InventoryService.Remove(player, recipe.Id, 1) then
				return recipe.OfferJoy, itemName(recipe.Id), "Craft"
			end
		end
	end
	return 0, nil, nil
end

---------------------------------------------------------------- ciclo

local function artisanStep()
	for _, shop in Crafts.Shops do
		local plumas = entryOf(shop, "Plumas")
		for _, entry in shop.Entries do
			if entry.Make and plumas and entry.Cap then
				local key = stockKey(shop.Id, entry.Id)
				local have = stocks[key] or 0
				local ready = os.clock() >= (nextMake[key] or 0)
				if ready and have + 1 <= entry.Cap then
					local enough = true
					for id, amount in entry.Make do
						local source = entryOf(shop, id)
						if not source or stockOf(shop, source) < amount then
							enough = false
						end
					end
					if enough then
						for id, amount in entry.Make do
							local source = entryOf(shop, id)
							setStock(shop, source, stockOf(shop, source) - amount)
						end
						setStock(shop, entry, have + 1)
						nextMake[key] = os.clock() + (entry.MakeSeconds or 20)
					end
				end
			end
		end
	end
end

local function cityStep()
	local scale = Config.Economy.DemandScale(#Players:GetPlayers())
	for _, shop in Crafts.Shops do
		for _, entry in shop.Entries do
			if entry.Cap and (entry.Use or entry.Restock) then
				local delta = (entry.Restock or 0) * scale - (entry.Use or 0) * scale
				setStock(shop, entry, stockOf(shop, entry) + delta)
			end
		end
	end
end

local function onDevChat(player: Player, message: string)
	local shopId, id, value = string.match(message, "^/artesania%s+(%a+)%s+([%w_]+)%s+(%d+)$")
	if shopId == "dar" and id then
		InventoryService.Add(player, id, tonumber(value) :: number)
		print(`[Dev] Artesanía: te di {value} {id}`)
		return
	end
	local shop = if shopId then Crafts.ShopsById[shopId] else nil
	local entry = if shop and id then entryOf(shop, id) else nil
	if shop and entry and entry.Cap then
		setStock(shop, entry, tonumber(value) :: number)
		print(`[Dev] Artesanía: {shopId}_{id} = {ArtesaniaService.GetStock(shop.Id, entry.Id)}`)
	end
end

function ArtesaniaService.Init()
	ensurePieces()
end

function ArtesaniaService.Start()
	for _, shop in Crafts.Shops do
		for _, entry in shop.Entries do
			if entry.Cap then
				setStock(shop, entry, entry.Cap * (entry.Start or 0))
			end
		end
	end
	Net.OnAction("Artesania", onShopRequest)
	Net.OnAction("ArtesaniaCasa", onHomeRequest)

	-- Locales de la nave sur (por su vendedor) y puestos de la plaza (por etiqueta).
	Tagged.Each("VendedorLocal", onVendor)
	for _, shop in Crafts.Shops do
		local tag = shop.Tag
		if tag then
			Tagged.Each(tag, function(model)
				onStall(shop, model)
			end)
			if #(counters[shop.Id] or {}) == 0 then
				buildStall(shop) -- se registra solo por la etiqueta
			end
		end
	end
	task.delay(4, function()
		for _, shop in Crafts.Shops do
			if #(counters[shop.Id] or {}) == 0 then
				warn(`[Artesanía] No encontré el local de {shop.Id}: uso el mostrador de Config.Crafts ({shop.Id}.Fallback)`)
				makeLocalCounter(shop, shop.Fallback, shop.Facing)
			end
		end
	end)

	-- Torno y telar: muebles de las casas y piezas comunales.
	Tagged.Each(Tags.House, setupHouse)
	for kind, def in Home.Stations do
		Tagged.Each(def.Tag, function(instance)
			addStation(instance, kind, true)
		end)
	end

	local function hook(player: Player)
		if RunService:IsStudio() then
			player.Chatted:Connect(function(message)
				onDevChat(player, message)
			end)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
	LifeService.NewLife:Connect(function(player: Player)
		if sessions[player] then
			endSession(player)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(5)
			artisanStep()
		end
	end)
	while true do
		task.wait(60)
		cityStep()
	end
end

return ArtesaniaService
