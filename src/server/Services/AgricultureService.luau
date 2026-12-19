--!strict
-- AgricultureService: sembrar, crecer y cosechar en los sembríos.
--
-- Los sembríos son Parts con la etiqueta "Sembrio" (los puso
-- tools/casas/ColocarSembrios.luau) con estos atributos:
--   CasaId    número de la casa dueña (Workspace.Casas, atributo CasaId), o
--   Comunal   "61-1" si es de una chinampa comunal (se renta por siembra)
--   Cultivo   "" o "Maiz", "Frijol", "Calabaza", "Chile", "Chia"
--   Estado    "vacio", "creciendo" o "listo"
--   Sembrador UserId de quien sembró (solo él cosecha)
--
-- Reglas (Max, 12-dic):
--   * Siembran todos menos los Criminales: en los sembríos de su casa (quien
--     vive ahí = atributo OwnerUserId, o quien tiene llave con permiso de
--     sembrar) o rentando uno comunal si no tiene casa con sembríos.
--   * Cuando la casa cambia de dueño se borra lo sembrado en ella.
--   * Se siembra con la bolsita de semillas en la mano: 1 bolsita = 1 sembrío.
--   * La planta sale del suelo al 60% de su tamaño y crece hasta el 100%
--     (60 s maíz, 90 frijol, 120 calabaza, 180 chile).
--   * Se cosecha con la coa en la mano, manteniendo [E]: da 1 costal.
--   * Si quien sembró muere o se va, su siembra se pierde.
--
-- Comandos de prueba (solo Studio):
--   /parcela        te hace dueño de la casa del sembrío más cercano
--   /dar Coa 1      te da objetos (Ids de Config.Agriculture.Items)
--   /crecer         deja listas todas tus siembras

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local Agriculture = Config.Agriculture
local Plot = Agriculture.Plot
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team
local Campesinos = Agriculture.Campesinos

local AgricultureService = {
	Priority = 70,
}

type Entry = {
	part: BasePart,
	prompt: ProximityPrompt,
	comunal: string?,
	casaId: number?,
	auto: any?, -- chinampa de campesinos: cultivo que crece solo
	crop: any?, -- Config.Agriculture.Crop
	planter: number,
	startedAt: number,
	step: number,
	plant: Instance?,
	templateScale: number,
	fit: number,
}

local entries: { [BasePart]: Entry } = {}
local autoPlant: (entry: Entry) -> ()
local growing: { [Entry]: true } = {}

---------------------------------------------------------------- casas

local housesById: { [number]: Instance } = {}

local function findHouse(casaId: number): Instance?
	local house = housesById[casaId]
	if house and house.Parent then
		return house
	end
	local folder = Workspace:FindFirstChild("Casas")
	if not folder then
		return nil
	end
	for _, child in folder:GetChildren() do
		local id = child:GetAttribute("CasaId")
		if type(id) == "number" then
			housesById[id] = child
		end
	end
	return housesById[casaId]
end

local function houseOwner(casaId: number): number?
	local house = findHouse(casaId)
	return if house then HouseRules.Owner(house) else nil
end

-- Vive en una casa que tiene sembríos (entonces no renta comunales).
local function hasFarmHouse(userId: number): boolean
	local folder = HouseRules.Folder()
	if not folder then
		return false
	end
	for _, house in folder:GetChildren() do
		if HouseRules.Owner(house) == userId and (house:GetAttribute("NumSembrios") or 0) > 0 then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- planta

local function plantTemplate(crop: any): Instance?
	local folder = ServerStorage:FindFirstChild("Plantas_Parcela")
	return folder and folder:FindFirstChild(crop.Plant)
end

-- Centro de la cara de arriba del sembrío, con su mismo giro.
local function plotTop(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
end

-- Tamaño y altura de la planta según cuánto ha crecido (0 a 1): nace al
-- StartScale y medio enterrada; sale del suelo mientras crece.
local function placePlant(entry: Entry, progress: number)
	local plant = entry.plant
	if not plant then
		return
	end
	local scale = entry.fit * (Plot.StartScale + (1 - Plot.StartScale) * progress)
	local top = plotTop(entry.part)
	if plant:IsA("Model") then
		plant:ScaleTo(entry.templateScale * scale)
		plant:PivotTo(top)
		local box, size = plant:GetBoundingBox()
		local sink = size.Y * (1 - progress) * 0.5
		local target = top.Position + Vector3.new(0, size.Y / 2 - sink, 0)
		plant:PivotTo(plant:GetPivot() + (target - box.Position))
	elseif plant:IsA("BasePart") then
		local size = (plant:GetAttribute("_Tamano") :: Vector3) * scale
		plant.Size = size
		plant.CFrame = top * CFrame.new(0, size.Y / 2 - size.Y * (1 - progress) * 0.5, 0)
	end
end

local function removePlant(entry: Entry)
	if entry.plant then
		entry.plant:Destroy()
		entry.plant = nil
	end
end

local function spawnPlant(entry: Entry)
	removePlant(entry)
	local template = entry.crop and plantTemplate(entry.crop)
	if not template then
		return
	end
	local plant = template:Clone()
	plant.Name = "Planta"
	local footprint: Vector3
	if plant:IsA("Model") then
		footprint = plant:GetExtentsSize()
		entry.templateScale = plant:GetScale()
	elseif plant:IsA("BasePart") then
		footprint = plant.Size
		plant:SetAttribute("_Tamano", plant.Size)
		entry.templateScale = 1
	else
		plant:Destroy()
		return
	end
	local parts: { BasePart } = {}
	if plant:IsA("BasePart") then
		table.insert(parts, plant)
	end
	for _, descendant in plant:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	for _, part in parts do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end
	local size = entry.part.Size
	entry.fit = math.min(size.X * Plot.Fill / math.max(footprint.X, 0.1), size.Z * Plot.Fill / math.max(footprint.Z, 0.1))
	entry.plant = plant
	placePlant(entry, 0)
	plant.Parent = entry.part
end

---------------------------------------------------------------- aviso [E]

local function rentPrice(): number
	return EconomyService.Price(Plot.ComunalRentPerSow)
end

local function refreshPrompt(entry: Entry)
	local prompt = entry.prompt
	local state = entry.part:GetAttribute("Estado")
	local crop = entry.crop
	if state == "listo" and crop then
		Strings.Bind(prompt, "ActionText", "FARM_HARVEST")
		Strings.Bind(prompt, "ObjectText", crop.Name)
		prompt.HoldDuration = Plot.HarvestSeconds
	elseif state == "creciendo" and crop then
		Strings.Bind(prompt, "ActionText", "FARM_CHECK")
		Strings.Bind(prompt, "ObjectText", "FARM_GROWING_OBJECT", { crop = Strings.Ref(crop.Name) })
		prompt.HoldDuration = 0
	else
		Strings.Bind(prompt, "ActionText", "FARM_SOW")
		if entry.comunal then
			Strings.Bind(prompt, "ObjectText", "FARM_PLOT_COMUNAL", { price = rentPrice() })
		else
			Strings.Bind(prompt, "ObjectText", "FARM_PLOT")
		end
		prompt.HoldDuration = Plot.SowSeconds
	end
end

local function setState(entry: Entry, state: string)
	local part = entry.part
	part:SetAttribute("Estado", state)
	part:SetAttribute("Cultivo", if entry.crop and state ~= "vacio" then entry.crop.Id else "")
	part:SetAttribute("Sembrador", if state ~= "vacio" then entry.planter else nil)
	refreshPrompt(entry)
end

local function clearPlot(entry: Entry)
	growing[entry] = nil
	removePlant(entry)
	entry.crop = nil
	entry.planter = 0
	entry.step = -1
	setState(entry, "vacio")
end

---------------------------------------------------------------- sembrar y cosechar

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function comunalCount(userId: number): number
	local count = 0
	for _, entry in entries do
		if entry.comunal and entry.planter == userId then
			count += 1
		end
	end
	return count
end

-- ¿Puede sembrar aquí? En un comunal cobra la renta. quiet = sin avisos
-- (cuando vuelve a sembrar un sirviente del Séquito).
local function canPlant(player: Player, entry: Entry, quiet: boolean): boolean
	local function say(key: string, args: { [string]: any }?)
		if not quiet then
			notify(player, key, args)
		end
	end
	if player.Team and player.Team.Name == CRIMINAL_TEAM then
		say("FARM_CRIMINAL")
		return false
	end
	if entry.casaId then
		local house = findHouse(entry.casaId)
		if not (house and HouseRules.CanFarm(house, player.UserId)) then
			say(if houseOwner(entry.casaId) then "FARM_NOT_YOURS" else "FARM_HOUSE_FREE")
			return false
		end
	elseif entry.comunal then
		if hasFarmHouse(player.UserId) then
			say("FARM_COMUNAL_HAS_HOUSE")
			return false
		end
		if comunalCount(player.UserId) >= Plot.ComunalMaxPerPlayer then
			say("FARM_COMUNAL_MAX", { max = Plot.ComunalMaxPerPlayer })
			return false
		end
		local price = rentPrice()
		if price > 0 then
			-- La renta va al Emperador, como el tributo (sin Emperador se la queda el imperio).
			local emperor = EconomyService.GetEmperor()
			local paid = if emperor and emperor ~= player
				then DataService.TransferCacao(player, emperor, price, "Crop plot rent")
				else DataService.SpendCacao(player, price, "Crop plot rent")
			if not paid then
				say("NOT_ENOUGH_CACAO")
				return false
			end
		end
	else
		return false
	end
	return true
end

local function plant(player: Player, entry: Entry, crop: any)
	entry.crop = crop
	entry.planter = player.UserId
	entry.startedAt = os.clock()
	entry.step = 0
	spawnPlant(entry)
	setState(entry, "creciendo")
	entry.part:SetAttribute("ListoEn", Workspace:GetServerTimeNow() + crop.GrowSeconds)
	growing[entry] = true
end

local function sow(player: Player, entry: Entry)
	if player.Team and player.Team.Name == CRIMINAL_TEAM then
		notify(player, "FARM_CRIMINAL")
		return
	end
	local held = InventoryService.Held(player)
	local crop = held and held.Kind == "Seed" and Agriculture.PlantsById[held.Crop]
	if not crop then
		notify(player, "FARM_NEED_SEED")
		return
	end
	if not canPlant(player, entry, false) then
		return
	end
	if not InventoryService.Remove(player, held.Id, 1) then
		return
	end
	plant(player, entry, crop)
	notify(player, "FARM_SOWN", { crop = Strings.Ref(crop.Name), seconds = crop.GrowSeconds })
end

-- La coa de la barra (InventoryService) o cualquier Tool con "coa" en el
-- nombre que el personaje tenga en la mano (por si se pone otra en StarterPack).
local function holdsCoa(player: Player): boolean
	local held = InventoryService.Held(player)
	if held and held.Id == "Coa" then
		return true
	end
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and string.find(string.lower(tool.Name), "coa", 1, true) ~= nil
end

-- Sembrío de campesinos: vuelve a crecer solo el mismo cultivo.
autoPlant = function(entry: Entry)
	entry.crop = entry.auto
	entry.planter = 0
	entry.startedAt = os.clock()
	entry.step = 0
	spawnPlant(entry)
	setState(entry, "creciendo")
	entry.part:SetAttribute("ListoEn", Workspace:GetServerTimeNow() + entry.auto.GrowSeconds)
	growing[entry] = true
end

local function harvest(player: Player, entry: Entry)
	local crop = entry.crop
	if not crop then
		return
	end
	if entry.auto then
		if player.Team and player.Team.Name ~= PEASANT_TEAM then -- sin Team = rol inicial (campesino)
			notify(player, "FARM_ONLY_PEASANTS")
			return
		end
	elseif entry.planter ~= player.UserId then
		notify(player, "FARM_NOT_YOUR_CROP")
		return
	end
	if not holdsCoa(player) then
		notify(player, "FARM_NEED_COA")
		return
	end
	if InventoryService.Room(player, crop.Sack) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	InventoryService.Add(player, crop.Sack, 1)
	if entry.auto then
		autoPlant(entry)
	else
		clearPlot(entry)
	end
	notify(player, "FARM_HARVESTED", { crop = Strings.Ref(crop.Name) })
end

local function onTriggered(player: Player, entry: Entry)
	local state = entry.part:GetAttribute("Estado")
	if state == "listo" then
		harvest(player, entry)
	elseif state == "creciendo" and entry.crop then
		local left = math.max(0, math.ceil(entry.crop.GrowSeconds - (os.clock() - entry.startedAt)))
		notify(player, "FARM_GROWING", { crop = Strings.Ref(entry.crop.Name), seconds = left })
	elseif entry.auto then
		autoPlant(entry)
	else
		sow(player, entry)
	end
end

---------------------------------------------------------------- sembríos

local function setupPlot(part: Instance)
	if not part:IsA("BasePart") or entries[part] or not part:IsDescendantOf(Workspace) then
		return
	end
	local casaId = part:GetAttribute("CasaId")
	local comunal = part:GetAttribute("Comunal")
	local autoId = part:GetAttribute(Campesinos.Attribute)
	local auto = if type(autoId) == "string" then Agriculture.PlantsById[autoId] else nil
	if type(casaId) ~= "number" and type(comunal) ~= "string" and not auto then
		return -- sembrío sin dueño (p. ej. el de prueba): no se usa
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "SembrioAviso"
	attachment.Position = Vector3.new(0, part.Size.Y / 2 + Plot.PromptHeight, 0)
	attachment.Parent = part

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SembrioPrompt"
	prompt.MaxActivationDistance = Plot.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = attachment

	local entry: Entry = {
		part = part,
		prompt = prompt,
		comunal = if type(comunal) == "string" then comunal else nil,
		casaId = if type(casaId) == "number" then casaId else nil,
		auto = auto,
		crop = nil,
		planter = 0,
		startedAt = 0,
		step = -1,
		plant = nil,
		templateScale = 1,
		fit = 1,
	}
	entries[part] = entry
	-- Al abrir el servidor todos empiezan vacíos.
	local old = part:FindFirstChild("Planta")
	if old then
		old:Destroy()
	end
	if auto then
		autoPlant(entry)
	else
		setState(entry, "vacio")
	end
	prompt.Triggered:Connect(function(player)
		onTriggered(player, entry)
	end)
end

local function forgetPlot(part: Instance)
	local entry = entries[part :: BasePart]
	if not entry then
		return
	end
	growing[entry] = nil
	removePlant(entry)
	local attachment = entry.prompt.Parent
	if attachment then
		attachment:Destroy()
	end
	entries[part :: BasePart] = nil
end

-- Quien sembró murió o se fue: sus siembras se pierden.
local function clearPlanter(userId: number)
	for _, entry in entries do
		if entry.planter == userId and entry.crop then
			clearPlot(entry)
		end
	end
end

local function growLoop()
	while true do
		task.wait(1)
		local now = os.clock()
		for entry in growing do
			local crop = entry.crop
			if not crop or not entry.part.Parent then
				growing[entry] = nil
				continue
			end
			local progress = math.clamp((now - entry.startedAt) / crop.GrowSeconds, 0, 1)
			if progress >= 1 then
				growing[entry] = nil
				entry.step = Plot.GrowSteps
				placePlant(entry, 1)
				setState(entry, "listo")
			else
				local step = math.floor(progress * Plot.GrowSteps)
				if step ~= entry.step then
					entry.step = step
					placePlant(entry, step / Plot.GrowSteps)
				end
			end
		end
	end
end

---------------------------------------------------------------- Séquito

-- Sembríos listos para cosechar de quien sembró (los sirvientes del Séquito
-- los cosechan por su dueño). No incluye la chinampa de los campesinos.
function AgricultureService.ReadyPlotsOf(userId: number): { BasePart }
	local list = {}
	for part, entry in entries do
		if entry.planter == userId and entry.crop and not entry.auto and part:GetAttribute("Estado") == "listo" then
			table.insert(list, part)
		end
	end
	return list
end

-- Un sirviente cosecha el sembrío de su dueño (SequitoService): el costal va a
-- la barra del dueño (el sirviente trae su propia coa). Si replant y el dueño
-- trae semillas de ese cultivo, vuelve a sembrar (en un comunal paga la renta
-- como siempre). Devuelve el cultivo cosechado (o nil y la clave del aviso) y
-- si volvió a sembrar.
function AgricultureService.HarvestFor(player: Player, part: BasePart, replant: boolean): (any?, string?, boolean)
	local entry = entries[part]
	if not entry or entry.auto or not entry.crop or entry.planter ~= player.UserId then
		return nil, nil, false
	end
	if part:GetAttribute("Estado") ~= "listo" then
		return nil, nil, false
	end
	local crop = entry.crop
	if InventoryService.Room(player, crop.Sack) < 1 then
		return nil, "INVENTORY_FULL", false
	end
	InventoryService.Add(player, crop.Sack, 1)
	clearPlot(entry)
	local replanted = false
	if replant and InventoryService.Count(player, crop.Seed) > 0 and canPlant(player, entry, true) then
		if InventoryService.Remove(player, crop.Seed, 1) then
			plant(player, entry, crop)
			replanted = true
		end
	end
	return crop, nil, replanted
end

---------------------------------------------------------------- pruebas en Studio

local function nearestPlot(position: Vector3): Entry?
	local best, bestDistance = nil, 60
	for part, entry in entries do
		local distance = (part.Position - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = entry, distance
		end
	end
	return best
end

local function onDevChat(player: Player, message: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?

	if message == "/parcela" then
		local entry = root and nearestPlot(root.Position)
		if not entry then
			print("[Dev] /parcela: no hay un sembrío a menos de 60 studs")
		elseif entry.comunal then
			print(`[Dev] /parcela: ese sembrío es comunal ({entry.comunal}); cualquiera lo renta`)
		else
			local house = entry.casaId and findHouse(entry.casaId)
			if house then
				house:SetAttribute("OwnerUserId", player.UserId)
				print(`[Dev] /parcela: {house.Name} (CasaId {entry.casaId}) ahora es de {player.Name}`)
			else
				print(`[Dev] /parcela: no encontré la casa con CasaId {entry.casaId} en Workspace.Casas`)
			end
		end
		return
	end

	local id, countText = string.match(message, "^/dar%s+([%w_]+)%s*(%d*)$")
	if id then
		local count = tonumber(countText) or 1
		if Agriculture.ItemsById[id] then
			print(`[Dev] /dar {id}: cupieron {InventoryService.Add(player, id, count)} de {count}`)
		else
			local ids = {}
			for _, item in Agriculture.Items do
				table.insert(ids, item.Id)
			end
			print(`[Dev] /dar: no existe "{id}". Usa uno de: {table.concat(ids, ", ")}`)
		end
		return
	end

	if message == "/crecer" then
		local count = 0
		for entry in growing do
			local near = entry.auto and root and (entry.part.Position - root.Position).Magnitude < 200
			if entry.planter == player.UserId or near then
				entry.startedAt -= 10000
				count += 1
			end
		end
		print(`[Dev] /crecer: {count} siembras quedarán listas en 1 s`)
	end
end

---------------------------------------------------------------- ciclo

function AgricultureService.Start()
	Tagged.Each(Plot.Tag, setupPlot)
	CollectionService:GetInstanceRemovedSignal(Plot.Tag):Connect(forgetPlot)

	local count = 0
	for _ in entries do
		count += 1
	end
	print(`[Agricultura] {count} sembríos listos`)

	Players.PlayerRemoving:Connect(function(player)
		clearPlanter(player.UserId)
	end)
	-- La casa cambió de dueño (se compró, se rentó o quedó libre): lo
	-- sembrado en sus sembríos se pierde.
	local function watchHouse(house: Instance)
		local id = house:GetAttribute("CasaId")
		if type(id) ~= "number" then
			return
		end
		housesById[id] = house
		house:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			for _, entry in entries do
				if entry.casaId == id and entry.crop then
					clearPlot(entry)
				end
			end
		end)
	end
	task.spawn(function()
		local casas = Workspace:WaitForChild("Casas", 30)
		if casas then
			for _, house in casas:GetChildren() do
				watchHouse(house)
			end
			casas.ChildAdded:Connect(watchHouse)
		end
	end)
	LifeService.NewLife:Connect(function(player: Player)
		clearPlanter(player.UserId)
	end)
	-- La renta comunal cambia con la inflación.
	GameState.Changed("PriceIndex"):Connect(function()
		for _, entry in entries do
			if entry.comunal and not entry.crop then
				refreshPrompt(entry)
			end
		end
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
		print("[Dev] Agricultura: /parcela, /dar <Id> <n>, /crecer")
	end

	growLoop()
end

return AgricultureService
