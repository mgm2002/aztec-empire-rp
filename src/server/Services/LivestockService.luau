--!strict
-- LivestockService: el Corral del mercado y la cría de animales en casa
-- (Maxi, 17-dic; Config.Livestock; plan "Economía v2").
--
--   * Corral (mostrador con [E]): vende crías sin límite (guajolote, pato,
--     conejo, codorniz) y compra la carne a precio fijo (con la inflación y el
--     tributo al Emperador). Existencias de carne con tope; la ciudad consume
--     cada minuto (con más jugadores, más) y los NPC compran (NpcTake).
--   * La cría se queda VISIBLE afuera de la casa del jugador, en un lugar fijo
--     (CorralSlot o anillo alrededor de la casa). El cupo sale de la clase de la
--     casa. Un Elite con 3 casas usa el cupo de las tres.
--   * Cada animal come comida PROCESADA del Granero (cualquier objeto Food con
--     Crop): con la comida en la mano y [E] sobre el animal. Solo crece mientras
--     tenga comida en la panza; madura con GrowSeconds de comida (~10 min).
--   * Adulto: [E] lo cosecha -> 1 carne (+ plumas el guajolote y el pato). La
--     carne se vende en el Corral. Sin huevos.
--   * Se pierden los animales al morir, al salir del juego o al perder la casa.
--
-- El cliente (LivestockController) dibuja los avisos y los [E] solo de los
-- animales propios y los mueve por su cuenta; el servidor solo tiene los modelos
-- quietos y las cuentas. Pide con RequestAction("Corral", { op = ... }):
--   comprar { item = Id, n }, vender {}, cuidar { animal = AnimalId }
--
-- En el mapa (Studio):
--   * Local: Model o pieza con la etiqueta Corral. El [E] va en la pieza
--     "Punto_E_Corral" (o "Mostrador_Corral"); si el modelo NO es el de la
--     Pescadería, también sirven "Punto_E" y "Mostrador". El vendedor: pieza
--     "Vendedor_Corral" (o "Vendedor"). Letrero: "Letrero_Corral".
--   * Lugares de los animales (opcional): piezas con la etiqueta CorralSlot
--     dentro de la casa o con el atributo CasaId = número de casa.
--   * Modelos de Blender (opcional): ServerStorage.Corral.<Id> (Model o MeshPart,
--     adulto de tamaño normal). Sin ellos se arman piezas provisionales.
--
-- Comandos de prueba (solo Studio): /corral Guajolote 30 (existencias),
-- /cria Pato (te da una cría gratis), /comida (llena la panza de los tuyos),
-- /madurar (tus animales maduran ya), /animales (lista).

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
local LivestockConfig = require(Shared.Config.Livestock)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local Placeholders = require(script.Parent.Parent.Util.Placeholders)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local L = Config.Livestock
local Agriculture = Config.Agriculture
local Houses = Config.Houses

local LivestockService = {
	Priority = 56, -- antes de InventoryService (60): las piezas provisionales entran a ObjetosVista
}

type Species = LivestockConfig.Species

type Animal = {
	id: number,
	ownerId: number,
	houseId: number,
	slot: number,
	species: Species,
	progress: number, -- segundos con comida acumulados
	fed: number, -- segundos de comida que le quedan en la panza
	state: string, -- "hungry" | "growing" | "ready"
	stage: number,
	model: Model,
}

type HouseSlots = { house: Model, spots: { CFrame }, used: { [number]: Animal } }

local rng = Random.new()
local animals: { [number]: Animal } = {}
local byUser: { [number]: { Animal } } = {}
local houseSlots: { [number]: HouseSlots } = {}
local housesById: { [number]: Model } = {}
local nextId = 0
local dirty: { [number]: boolean } = {}

local stockFolder: Folder? = nil
local stocks: { [string]: number } = {}
local counter: BasePart? = nil
local vendorSpot: BasePart? = nil
local animalsFolderRef: Folder? = nil

---------------------------------------------------------------- utilidades

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function animalName(species: Species): any
	return Strings.Ref(species.Name, nil, "lower")
end

local function itemName(id: string): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, "lower") else id
end

local function animalsFolder(): Folder
	local current = animalsFolderRef
	if current and current.Parent then
		return current
	end
	local found = Workspace:FindFirstChild(L.AnimalsFolder)
	if found and found:IsA("Folder") then
		animalsFolderRef = found
		return found
	end
	local created = Instance.new("Folder")
	created.Name = L.AnimalsFolder
	created.Parent = Workspace
	animalsFolderRef = created
	return created
end

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(L.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = L.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

---------------------------------------------------------------- existencias de carne

local function setStock(species: Species, value: number)
	local clamped = math.clamp(value, 0, species.Cap)
	stocks[species.Id] = clamped
	folder():SetAttribute(species.Id, math.floor(clamped))
end

function LivestockService.GetStock(id: string): number
	return math.floor(stocks[id] or 0)
end

-- Clientes NPC (MarketNpcService): se llevan carne sin bajar de `floor`
-- (fracción del tope). Devuelve cuántas se llevaron.
function LivestockService.NpcTake(id: string, amount: number, floor: number): number
	local species = L.SpeciesById[id]
	if not species then
		return 0
	end
	local have = math.floor(stocks[id] or 0)
	local taken = math.min(math.floor(amount), have - math.ceil(species.Cap * floor))
	if taken <= 0 then
		return 0
	end
	setStock(species, (stocks[id] or 0) - taken)
	return taken
end

-- La pieza del mostrador (para que los NPC se paren), o nil.
function LivestockService.CounterPart(): BasePart?
	local part = counter
	if part and part.Parent and part:IsDescendantOf(Workspace) then
		return part
	end
	return nil
end

---------------------------------------------------------------- casas y lugares

local function houseCapacityByClass(house: Model): number
	local letter = HouseRules.Letter(house)
	local class = if letter then Houses.ClassOfLetter[letter] else nil
	return if class then (L.HouseCapacity[class.Id] or 0) else 0
end

local function markersOf(house: Model, id: number): { BasePart }
	local list: { BasePart } = {}
	for _, inst in Tagged.Get(L.Slots.Tag) do
		if inst:IsA("BasePart") and (inst:IsDescendantOf(house) or inst:GetAttribute("CasaId") == id) then
			table.insert(list, inst)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

local function groundSpot(point: Vector3, topY: number, params: RaycastParams): RaycastResult?
	return Workspace:Raycast(Vector3.new(point.X, topY, point.Z), Vector3.new(0, -220, 0), params)
end

-- Anillo de lugares alrededor de la caja de la casa.
local function ringSpots(house: Model, want: number): { CFrame }
	local ring = L.Slots.Ring
	local cf, size = house:GetBoundingBox()
	local halfX = size.X / 2 + ring.Margin
	local halfZ = size.Z / 2 + ring.Margin
	local baseY = cf.Position.Y - size.Y / 2
	local topY = baseY + size.Y + 40

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { house, animalsFolder() }
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { house, animalsFolder() }

	local out: { CFrame } = {}
	for index = 0, ring.Candidates - 1 do
		if #out >= want then
			break
		end
		local angle = (index / ring.Candidates) * math.pi * 2 + ring.StartAngle
		local dx, dz = math.cos(angle), math.sin(angle)
		local t = 1 / math.max(math.abs(dx) / halfX, math.abs(dz) / halfZ)
		local world = cf:PointToWorldSpace(Vector3.new(dx * t, 0, dz * t))
		local hit = groundSpot(world, topY, params)
		if
			hit
			and hit.Material ~= Enum.Material.Water
			and hit.Normal.Y > 0.85
			and math.abs(hit.Position.Y - baseY) <= ring.MaxRise
		then
			local position = hit.Position
			local apart = true
			for _, other in out do
				if (other.Position - position).Magnitude < ring.Spacing then
					apart = false
					break
				end
			end
			if apart then
				local blockers = Workspace:GetPartBoundsInBox(
					CFrame.new(position + Vector3.new(0, 2.6, 0)),
					Vector3.new(3, 2.8, 3),
					overlap
				)
				for _, blocker in blockers do
					if blocker.CanCollide and not blocker:IsA("Terrain") then
						apart = false
						break
					end
				end
			end
			if apart then
				table.insert(out, CFrame.new(position))
			end
		end
	end
	-- Sin suelo bueno cerca: sin revisar nada, a la altura de la base de la casa.
	if #out == 0 then
		warn(`[Corral] {house.Name}: no encontré suelo libre alrededor; uso puntos sin revisar (pon piezas CorralSlot)`)
		for index = 0, math.min(want, 8) - 1 do
			local angle = (index / 8) * math.pi * 2
			local world = cf:PointToWorldSpace(Vector3.new(math.cos(angle) * halfX, 0, math.sin(angle) * halfZ))
			table.insert(out, CFrame.new(world.X, baseY + 0.2, world.Z))
		end
	end
	return out
end

local function slotsOf(house: Model): HouseSlots?
	local id = house:GetAttribute("CasaId")
	if type(id) ~= "number" then
		return nil
	end
	local existing = houseSlots[id]
	if existing then
		return existing
	end
	local classCap = houseCapacityByClass(house)
	local spots: { CFrame } = {}
	if classCap > 0 then
		local markers = markersOf(house, id)
		if #markers > 0 then
			for index, marker in markers do
				if index > classCap then
					break
				end
				-- La pieza marca el lugar; el animal va al suelo bajo ella.
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { house, animalsFolder(), marker }
				local hit = groundSpot(marker.Position, marker.Position.Y + 3, params)
				table.insert(spots, CFrame.new(if hit then hit.Position else marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)))
			end
		else
			spots = ringSpots(house, classCap)
		end
	end
	local slots: HouseSlots = { house = house, spots = spots, used = {} }
	houseSlots[id] = slots
	return slots
end

local function housesOfUser(userId: number): { Model }
	local list: { Model } = {}
	for _, house in housesById do
		if HouseRules.Owner(house) == userId then
			table.insert(list, house)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("CasaId") :: number) < (b:GetAttribute("CasaId") :: number)
	end)
	return list
end

-- Cupo total y lugares libres de todas las casas del jugador.
local function capacityOf(userId: number): (number, number)
	local total, free = 0, 0
	for _, house in housesOfUser(userId) do
		local slots = slotsOf(house)
		if slots then
			total += #slots.spots
			for index = 1, #slots.spots do
				if not slots.used[index] then
					free += 1
				end
			end
		end
	end
	return total, free
end

local function freeSlot(userId: number): (number?, number?)
	for _, house in housesOfUser(userId) do
		local slots = slotsOf(house)
		if slots then
			for index = 1, #slots.spots do
				if not slots.used[index] then
					return house:GetAttribute("CasaId") :: number, index
				end
			end
		end
	end
	return nil, nil
end

---------------------------------------------------------------- publicar al cliente

local function publish(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	local cap = capacityOf(userId)
	local list = {}
	for _, animal in byUser[userId] or {} do
		table.insert(list, { s = animal.species.Id, st = animal.state })
	end
	player:SetAttribute(L.PlayerAttribute, HttpService:JSONEncode({ cap = cap, list = list }))
end

local function flushDirty()
	for userId in dirty do
		publish(userId)
	end
	table.clear(dirty)
end

---------------------------------------------------------------- modelos

local function part(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3, mesh: boolean): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanTouch = false
	piece.CanQuery = false
	piece.CastShadow = false
	piece.Size = size
	piece.Color = color
	piece.Material = Enum.Material.SmoothPlastic
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.CFrame = offset
	if mesh then
		local special = Instance.new("SpecialMesh")
		special.MeshType = Enum.MeshType.Sphere
		special.Parent = piece
	end
	piece.Parent = model
	return piece
end

-- Pieza provisional: ave o conejo, de pie en el suelo (origen = centro de los
-- pies), mirando a -Z. Se arma al tamaño de adulto; el tamaño por etapa lo da ScaleTo.
local function buildProvisional(species: Species): Model
	local model = Instance.new("Model")
	local l = species.Length
	local root = part(model, "Root", Vector3.new(0.4, 0.2, 0.4), CFrame.new(0, 0.1, 0), species.Accent, false)
	root.Transparency = 1
	model.PrimaryPart = root
	if species.Kind == "rabbit" then
		local legH = l * 0.12
		part(model, "Cuerpo", Vector3.new(l * 0.4, l * 0.38, l * 0.6), CFrame.new(0, legH + l * 0.19, 0), species.Body, true)
		part(model, "Cabeza", Vector3.new(l * 0.28, l * 0.26, l * 0.3), CFrame.new(0, legH + l * 0.4, -l * 0.3), species.Head, true)
		for _, side in { -1, 1 } do
			part(
				model,
				"Oreja",
				Vector3.new(l * 0.07, l * 0.34, l * 0.1),
				CFrame.new(side * l * 0.07, legH + l * 0.72, -l * 0.26) * CFrame.Angles(math.rad(-8), 0, math.rad(side * 6)),
				species.Accent,
				false
			)
			part(model, "Pata", Vector3.new(l * 0.1, legH * 1.4, l * 0.2), CFrame.new(side * l * 0.15, legH * 0.7, l * 0.1), species.Body, false)
		end
		part(model, "Cola", Vector3.new(l * 0.14, l * 0.14, l * 0.14), CFrame.new(0, legH + l * 0.24, l * 0.32), Color3.fromRGB(240, 238, 232), true)
	else
		local legH = l * 0.22
		part(model, "Cuerpo", Vector3.new(l * 0.5, l * 0.42, l * 0.68), CFrame.new(0, legH + l * 0.21, 0), species.Body, true)
		part(model, "Cuello", Vector3.new(l * 0.14, l * 0.3, l * 0.14), CFrame.new(0, legH + l * 0.55, -l * 0.26), species.Head, false)
		part(model, "Cabeza", Vector3.new(l * 0.2, l * 0.2, l * 0.22), CFrame.new(0, legH + l * 0.74, -l * 0.3), species.Head, true)
		part(model, "Pico", Vector3.new(l * 0.09, l * 0.07, l * 0.14), CFrame.new(0, legH + l * 0.72, -l * 0.44), species.Accent, false)
		for _, side in { -1, 1 } do
			part(model, "Pata", Vector3.new(l * 0.06, legH, l * 0.06), CFrame.new(side * l * 0.12, legH / 2, 0), species.Accent, false)
		end
		if species.Id == "Guajolote" then
			-- El abanico de la cola, parado.
			part(
				model,
				"Cola",
				Vector3.new(l * 0.62, l * 0.5, l * 0.06),
				CFrame.new(0, legH + l * 0.42, l * 0.36) * CFrame.Angles(math.rad(-12), 0, 0),
				Color3.fromRGB(120, 84, 52),
				false
			)
		else
			part(
				model,
				"Cola",
				Vector3.new(l * 0.16, l * 0.1, l * 0.2),
				CFrame.new(0, legH + l * 0.38, l * 0.38) * CFrame.Angles(math.rad(25), 0, 0),
				species.Body,
				false
			)
		end
	end
	model:SetAttribute("Provisional", true)
	return model
end

-- Modelo de Blender (ServerStorage.Corral.<Id>) si existe; si no, el provisional.
local function buildModel(species: Species): Model
	local templates = ServerStorage:FindFirstChild(L.TemplatesFolder)
	local template = templates and templates:FindFirstChild(species.Id)
	if template then
		local clone = template:Clone()
		local model: Model
		if clone:IsA("Model") then
			model = clone
		else
			model = Instance.new("Model")
			clone.Parent = model
		end
		local primary = model.PrimaryPart
		if not primary then
			local best: BasePart? = nil
			for _, descendant in model:GetDescendants() do
				if descendant:IsA("BasePart") and (not best or descendant.Size.Magnitude > best.Size.Magnitude) then
					best = descendant
				end
			end
			model.PrimaryPart = best
		end
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = false
			end
		end
		return model
	end
	return buildProvisional(species)
end

---------------------------------------------------------------- animales

local function stageOf(animal: Animal): number
	if animal.progress >= L.GrowSeconds then
		return #L.StageScales
	end
	local fraction = animal.progress / L.GrowSeconds
	return math.clamp(1 + math.floor(fraction * (#L.StageScales - 1)), 1, #L.StageScales - 1)
end

local function stateOf(animal: Animal): string
	if animal.progress >= L.GrowSeconds then
		return "ready"
	end
	return if animal.fed > 0 then "growing" else "hungry"
end

-- Actualiza atributos y tamaño solo si algo cambió.
local function refresh(animal: Animal)
	local state = stateOf(animal)
	local stage = stageOf(animal)
	if state ~= animal.state then
		animal.state = state
		animal.model:SetAttribute("State", state)
		dirty[animal.ownerId] = true
	end
	if stage ~= animal.stage then
		animal.stage = stage
		pcall(function()
			animal.model:ScaleTo(L.StageScales[stage])
		end)
		animal.model:SetAttribute("Stage", stage)
	end
end

local function removeAnimal(animal: Animal)
	animals[animal.id] = nil
	local list = byUser[animal.ownerId]
	if list then
		local index = table.find(list, animal)
		if index then
			table.remove(list, index)
		end
	end
	local slots = houseSlots[animal.houseId]
	if slots and slots.used[animal.slot] == animal then
		slots.used[animal.slot] = nil
	end
	animal.model:Destroy()
	dirty[animal.ownerId] = true
end

local function spawnAnimal(userId: number, species: Species, houseId: number, slot: number, fed: number?): Animal?
	local slots = houseSlots[houseId]
	local spot = slots and slots.spots[slot]
	if not (slots and spot) then
		return nil
	end
	nextId += 1
	local model = buildModel(species)
	model.Name = `{species.Id}_{nextId}`
	model:PivotTo(spot * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
	local animal: Animal = {
		id = nextId,
		ownerId = userId,
		houseId = houseId,
		slot = slot,
		species = species,
		progress = 0,
		fed = fed or 0,
		state = "hungry",
		stage = 1,
		model = model,
	}
	model:SetAttribute("AnimalId", animal.id)
	model:SetAttribute("OwnerId", userId)
	model:SetAttribute("Species", species.Id)
	model:SetAttribute("State", animal.state)
	model:SetAttribute("Stage", 1)
	model:SetAttribute("Home", spot.Position)
	pcall(function()
		model:ScaleTo(L.StageScales[1])
	end)
	model.Parent = animalsFolder()
	CollectionService:AddTag(model, L.AnimalTag)
	animals[animal.id] = animal
	local list = byUser[userId]
	if not list then
		list = {}
		byUser[userId] = list
	end
	table.insert(list, animal)
	slots.used[slot] = animal
	refresh(animal)
	dirty[userId] = true
	return animal
end

local function wipe(userId: number)
	local list = byUser[userId]
	if not list then
		return
	end
	for _, animal in table.clone(list) do
		removeAnimal(animal)
	end
	byUser[userId] = nil
	dirty[userId] = true
end

-- La casa cambió de dueño o quedó libre: los animales del dueño anterior se pierden.
local function reconcile(house: Model)
	local id = house:GetAttribute("CasaId")
	if type(id) ~= "number" then
		return
	end
	local owner = HouseRules.Owner(house)
	local lost: { Animal } = {}
	for _, animal in animals do
		if animal.houseId == id and animal.ownerId ~= owner then
			table.insert(lost, animal)
		end
	end
	for _, animal in lost do
		removeAnimal(animal)
	end
	if owner then
		dirty[owner] = true
	end
end

local function registerHouse(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local id = instance:GetAttribute("CasaId")
	if type(id) ~= "number" or housesById[id] then
		return
	end
	housesById[id] = instance
	instance:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		reconcile(instance)
	end)
end

---------------------------------------------------------------- cuidar (alimentar y cosechar)

local function nearAnimal(player: Player, animal: Animal): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil
		and root:IsA("BasePart")
		and (root.Position - animal.model:GetPivot().Position).Magnitude <= L.CareDistance
end

local function harvest(player: Player, animal: Animal)
	local species = animal.species
	local meatRoom = InventoryService.Room(player, species.Meat)
	local featherRoom = if species.Feathers > 0 then InventoryService.Room(player, L.FeatherItem) else 0
	if meatRoom < 1 or featherRoom < species.Feathers then
		notify(player, "INVENTORY_FULL")
		return
	end
	InventoryService.Add(player, species.Meat, 1)
	if species.Feathers > 0 then
		InventoryService.Add(player, L.FeatherItem, species.Feathers)
	end
	removeAnimal(animal)
	notify(player, "CORRAL_HARVESTED", { item = itemName(species.Meat) })
	if species.Feathers > 0 then
		notify(player, "CORRAL_FEATHERS", { count = species.Feathers })
	end
end

local function feed(player: Player, animal: Animal)
	local held = InventoryService.Held(player)
	if not (held and held.Kind == "Food" and held.Crop) then
		notify(player, "CORRAL_NEED_FOOD")
		return
	end
	local species = animal.species
	local perPortion = L.GrowSeconds / species.Portions
	if animal.fed + perPortion > perPortion * L.BufferPortions then
		notify(player, "CORRAL_NOT_HUNGRY", { animal = animalName(species) })
		return
	end
	if not InventoryService.Remove(player, held.Id, 1) then
		return
	end
	animal.fed += perPortion
	refresh(animal)
	flushDirty()
	notify(player, "CORRAL_FED", { animal = animalName(species) })
end

local function care(player: Player, data: any)
	local id = data.animal
	local animal = if type(id) == "number" then animals[id] else nil
	if not animal or animal.ownerId ~= player.UserId then
		return
	end
	if not nearAnimal(player, animal) then
		notify(player, "CORRAL_FAR_ANIMAL")
		return
	end
	if animal.progress >= L.GrowSeconds then
		harvest(player, animal)
		flushDirty()
	else
		feed(player, animal)
	end
end

---------------------------------------------------------------- mostrador

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spot = counter
	return root ~= nil
		and root:IsA("BasePart")
		and spot ~= nil
		and (root.Position - spot.Position).Magnitude <= L.MaxDistance
end

-- El jugador entrega o recibe y el vendedor asiente.
local function handOver(player: Player)
	if player.Character then
		ActionAnim.Play(player.Character, "Entregar", 0.9)
	end
	local spot = vendorSpot
	local vendors = Workspace:FindFirstChild("Vendedores_Locales")
	if spot and vendors then
		local best: Model? = nil
		local bestDistance = 6
		for _, npc in vendors:GetChildren() do
			if npc:IsA("Model") then
				local distance = (npc:GetPivot().Position - spot.Position).Magnitude
				if distance < bestDistance then
					best, bestDistance = npc, distance
				end
			end
		end
		if best then
			ActionAnim.Play(best, "Asentir", 0.9)
		end
	end
end

local function roleIdOf(player: Player): string
	local role = RoleSpawnService.RoleOf(player)
	return if role then role.Id else Config.Roles.StartingRole
end

local function buy(player: Player, id: any, amount: any)
	local species = if type(id) == "string" then L.SpeciesById[id] else nil
	if not species then
		return
	end
	if L.BuyForbiddenRoles[roleIdOf(player)] then
		notify(player, "CORRAL_ROLE")
		return
	end
	local n = if type(amount) == "number" and amount == amount then math.clamp(math.floor(amount), 1, 5) else 1
	local userId = player.UserId
	local cap, free = capacityOf(userId)
	if cap == 0 then
		notify(player, "CORRAL_NEED_HOUSE")
		return
	end
	if free < n then
		notify(player, "CORRAL_HOME_FULL", { room = free })
		return
	end
	local total = EconomyService.Price(species.ChickPrice) * n
	if not DataService.SpendCacao(player, total, "Corral") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	local placed = 0
	for _ = 1, n do
		local houseId, slot = freeSlot(userId)
		if houseId and slot and spawnAnimal(userId, species, houseId, slot, nil) then
			placed += 1
		end
	end
	if placed < n then
		-- No debería pasar (se revisó el cupo): se devuelve lo que no se puso.
		DataService.AddCacao(player, EconomyService.Price(species.ChickPrice) * (n - placed), "Corral refund")
	end
	flushDirty()
	if placed > 0 then
		notify(player, "CORRAL_BOUGHT", { count = placed, animal = animalName(species), price = EconomyService.Price(species.ChickPrice) * placed })
		handOver(player)
	end
end

local function sellAll(player: Player)
	if not L.BuyMeat then
		notify(player, "CORRAL_COMING_SOON")
		return
	end
	if L.SellForbiddenRoles[roleIdOf(player)] then
		notify(player, "CORRAL_ROLE")
		return
	end
	local count, gross, had = 0, 0, 0
	for _, species in L.Species do
		local have = InventoryService.Count(player, species.Meat)
		if have > 0 then
			had += have
			local room = math.max(0, math.floor(species.Cap - (stocks[species.Id] or 0)))
			local amount = math.min(have, room)
			if amount < 1 then
				notify(player, "CORRAL_TOO_MUCH", { much = Strings.Ref(species.Much) })
			elseif InventoryService.Remove(player, species.Meat, amount) then
				setStock(species, (stocks[species.Id] or 0) + amount)
				count += amount
				gross += EconomyService.Price(species.Pays) * amount
			end
		end
	end
	if had == 0 then
		notify(player, "CORRAL_NO_MEAT")
	elseif count > 0 then
		local net, tax = EconomyService.ApplyTax(player, gross)
		DataService.AddCacao(player, net, "Corral sale")
		notify(player, "CORRAL_SOLD", { count = count, price = net, tax = tax })
		handOver(player)
	end
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	if not L.Enabled then
		notify(player, "CORRAL_COMING_SOON")
		return
	end
	if data.op == "cuidar" then
		care(player, data)
		return
	end
	if not nearCounter(player) then
		notify(player, "CORRAL_FAR")
		return
	end
	if data.op == "comprar" then
		buy(player, data.item, data.n)
	elseif data.op == "vender" then
		sellAll(player)
	end
end

---------------------------------------------------------------- local en el mapa

local function largestPart(model: Instance): BasePart?
	local best: BasePart? = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and (not best or descendant.Size.Magnitude > best.Size.Magnitude) then
			best = descendant
		end
	end
	return best
end

local function buildSign(board: BasePart)
	local old = board:FindFirstChild("Existencias")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Existencias"
	gui.Face = Enum.NormalId.Front
	local faceName = board:GetAttribute("Cara")
	if type(faceName) == "string" then
		for _, item in Enum.NormalId:GetEnumItems() do
			if item.Name == faceName then
				gui.Face = item
			end
		end
	end
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.MaxDistance = 220
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromScale(0.04, 0.19)
	title.Size = UDim2.fromScale(0.92, 0.62)
	title.TextColor3 = Color3.fromRGB(130, 30, 20)
	title.TextScaled = true
	Strings.Bind(title, "Text", "CORRAL_TITLE", nil, "upper")
	title.Parent = gui
	gui.Parent = board
end

local function setupCounter(model: Instance)
	if counter and counter:IsDescendantOf(Workspace) then
		return -- ya hay un Corral
	end
	-- Si el local es el mismo modelo de la Pescadería, solo valen las piezas _Corral.
	local sharedModel = CollectionService:HasTag(model, Config.Fishing.Market.Tag)
	local names = { "Punto_E_Corral", "Mostrador_Corral" }
	if not sharedModel then
		table.insert(names, "Punto_E")
		table.insert(names, "Mostrador")
	end
	local found: BasePart? = nil
	if model:IsA("BasePart") then
		found = model
	else
		for _, name in names do
			local candidate = model:FindFirstChild(name, true)
			if candidate and candidate:IsA("BasePart") then
				found = candidate
				break
			end
		end
		if not found and not sharedModel then
			found = largestPart(model)
		end
	end
	if not found then
		warn(`[Corral] {model:GetFullName()} no tiene Punto_E_Corral ni Mostrador_Corral para el [E]`)
		return
	end
	counter = found
	local old = found:FindFirstChild("CorralPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CorralPrompt"
	Strings.Bind(prompt, "ActionText", "CORRAL_ACTION")
	Strings.Bind(prompt, "ObjectText", "CORRAL_TITLE")
	prompt.MaxActivationDistance = L.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = found

	local board = model:FindFirstChild("Letrero_Corral", true)
	if board and board:IsA("BasePart") then
		buildSign(board)
	end
	local vendor = model:FindFirstChild("Vendedor_Corral", true)
	if not vendor and not sharedModel then
		vendor = model:FindFirstChild("Vendedor", true)
	end
	if vendor and vendor:IsA("BasePart") then
		vendorSpot = vendor
		if vendor:GetAttribute("NpcType") == nil then
			vendor:SetAttribute("NpcType", "Comerciante")
		end
		CollectionService:AddTag(vendor, "VendedorLocal")
	end
end

-- Mostrador provisional mientras no esté el local: tablón con toldo, letrero y vendedor.
local function buildFallback()
	local place = L.Placeholder
	local at = Vector3.new(place.X, 0, place.Z)
	local hit = Workspace:Raycast(at + Vector3.new(0, 400, 0), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local base = CFrame.new(at.X, ground, at.Z) * CFrame.Angles(0, math.rad(place.Giro), 0)

	local model = Instance.new("Model")
	model.Name = "Corral_Provisional"
	local function piece(name: string, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = base * offset
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local wood = Color3.fromRGB(120, 84, 52)
	piece("Mostrador_Corral", CFrame.new(0, 1.7, 0), Vector3.new(10, 3.4, 3), wood, Enum.Material.Wood)
	for _, x in { -5.5, 5.5 } do
		for _, z in { -2, 4 } do
			piece("Poste", CFrame.new(x, 4.5, z), Vector3.new(0.5, 9, 0.5), wood, Enum.Material.Wood)
		end
	end
	piece("Toldo", CFrame.new(0, 9.2, 1), Vector3.new(12.5, 0.4, 7.5), Color3.fromRGB(176, 140, 96), Enum.Material.Fabric)
	local board = piece(
		"Letrero_Corral",
		CFrame.new(0, 7.8, -2.3),
		Vector3.new(8, 2.2, 0.3),
		Color3.fromRGB(226, 204, 160),
		Enum.Material.Wood
	)
	board.CanCollide = false
	local vendor = piece("Vendedor_Corral", CFrame.new(0, 0.1, 2.2), Vector3.new(1, 0.2, 1), wood, Enum.Material.Wood)
	vendor.Transparency = 1
	vendor.CanCollide = false
	-- Una cerquita de adorno junto al mostrador.
	for _, x in { -6, -3, 0, 3, 6 } do
		piece("Cerca", CFrame.new(x, 1.2, 8), Vector3.new(2.6, 2.4, 0.3), wood, Enum.Material.Wood)
	end
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, L.Tag)
end

---------------------------------------------------------------- Studio

local function onDevChat(player: Player, message: string)
	local id, value = string.match(message, "^/corral%s+([%w_]+)%s+(%d+)$")
	if id then
		local species = L.SpeciesById[id]
		if species then
			setStock(species, tonumber(value) :: number)
			print(`[Dev] Corral {id}: {LivestockService.GetStock(id)} de {species.Cap}`)
		else
			print("[Dev] /corral: usa Guajolote, Pato, Conejo o Codorniz")
		end
		return
	end
	local give = string.match(message, "^/cria%s+([%w_]+)$")
	if give then
		local species = L.SpeciesById[give]
		local houseId, slot = freeSlot(player.UserId)
		if species and houseId and slot then
			spawnAnimal(player.UserId, species, houseId, slot, nil)
			flushDirty()
			print(`[Dev] Cría de {give} puesta en la casa {houseId}, lugar {slot}`)
		else
			print("[Dev] /cria <Id>: necesitas una casa con lugar libre (usa /casa 12)")
		end
		return
	end
	if message == "/comida" or message == "/madurar" or message == "/animales" then
		for _, animal in byUser[player.UserId] or {} do
			if message == "/comida" then
				animal.fed = L.GrowSeconds
			elseif message == "/madurar" then
				animal.progress = L.GrowSeconds
			else
				print(`[Dev] {animal.species.Id} #{animal.id} casa {animal.houseId} lugar {animal.slot}: {animal.state}, {math.floor(animal.progress)} s`)
			end
			refresh(animal)
		end
		flushDirty()
	end
end

---------------------------------------------------------------- ciclo

function LivestockService.Init()
	for id, info in L.Items do
		Placeholders.Ensure(id, info.Size, info.Color, Enum.Material.SmoothPlastic)
	end
	for _, species in L.Species do
		setStock(species, species.Cap * L.StartFraction)
	end
end

function LivestockService.Start()
	Net.OnAction("Corral", onRequest)
	Tagged.Each(L.Tag, setupCounter)
	task.delay(3, function()
		if not counter and L.Placeholder.Enabled then
			buildFallback()
		end
	end)

	-- Casas: dueños y lugares.
	task.spawn(function()
		local casas = Workspace:WaitForChild("Casas", 60)
		if not casas then
			warn("[Corral] No encontré Workspace.Casas: los animales de casa quedan apagados")
			return
		end
		for _, house in casas:GetChildren() do
			registerHouse(house)
		end
		casas.ChildAdded:Connect(registerHouse)
	end)

	-- Se pierden al morir y al salir.
	LifeService.NewLife:Connect(function(player: Player)
		wipe(player.UserId)
		flushDirty()
	end)
	Players.PlayerRemoving:Connect(function(player)
		wipe(player.UserId)
		dirty[player.UserId] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		publish(player.UserId)
	end)
	for _, player in Players:GetPlayers() do
		publish(player.UserId)
	end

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
		print("[Dev] Corral: /corral <Id> <n>, /cria <Id>, /comida, /madurar, /animales")
	end

	-- Crecimiento: solo avanza con comida en la panza.
	local lastTick = os.clock()
	local lastEat = os.clock()
	while true do
		task.wait(L.TickSeconds)
		local now = os.clock()
		local dt = now - lastTick
		lastTick = now
		for _, animal in animals do
			if animal.progress < L.GrowSeconds and animal.fed > 0 then
				local gain = math.min(dt, animal.fed)
				animal.fed -= gain
				animal.progress = math.min(L.GrowSeconds, animal.progress + gain)
			end
			refresh(animal)
		end
		flushDirty()

		-- La ciudad se come algo de carne cada minuto, más con más jugadores.
		if now - lastEat >= 60 then
			local elapsed = (now - lastEat) / 60
			lastEat = now
			local scale = Config.Economy.DemandScale(#Players:GetPlayers())
			for _, species in L.Species do
				setStock(species, (stocks[species.Id] or 0) - species.EatsPerMinute * scale * elapsed)
			end
		end
	end
end

return LivestockService
