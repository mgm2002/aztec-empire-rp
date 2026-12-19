--!strict
-- HerbolariaService: la Herbolaria del mercado (Maxi, 17-dic; Config.Herbolaria).
--
--   * Compra costales de hierba (pericón, epazote, árnica) de los sembríos, a
--     precio fijo con la inflación y con el tributo al Emperador. Existencias con
--     tope; lleno, ya no la compra y avisa.
--   * Vende las semillas de esas hierbas (el Granero no las vende).
--   * Prepara remedios solos con la hierba que tiene (BrewEverySeconds) y los
--     vende; el remedio se bebe con clic en la mano o desde el menú: sube la
--     vida, el de epazote quita la enfermedad y todos suman Alegría de los Dioses.
--   * La ciudad gasta remedios cada minuto (x Config.Economy.DemandScale) y los
--     NPC compradores se llevan algunos (NpcTake, MarketNpcService).
--
-- En el mapa: Model o pieza con la etiqueta Herbolaria; el [E] va en la pieza
-- "Punto_E" o "Mostrador" (o la más grande). Sin ella sale un mostrador provisional.
-- Las plantas de las hierbas también tienen modelo provisional (ServerStorage.
-- Plantas_Parcela) hasta que lleguen las de Blender.
--
-- El cliente pide RequestAction("Herbolaria", { op = "semilla" | "vender" | "remedio" | "beber",
-- item = Id, n = número }); el servidor revisa distancia, rol, cacao y espacio.
-- Existencias: atributos de ReplicatedStorage.Herbolaria (Hierba_<Id>, Remedio_<Id>).
--
-- Comandos de prueba (solo Studio): /hierba Pericon 20   /remedio Remedio_Arnica 15

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local Placeholders = require(script.Parent.Parent.Util.Placeholders)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local H = Config.Herbolaria
local Agriculture = Config.Agriculture

local HerbolariaService = {
	Priority = 50, -- antes que InventoryService (60): los modelos provisionales ya existen en su Init
}

local MAX_PER_REQUEST = 10

local stockFolder: Folder? = nil
local herbStock: { [string]: number } = {}
local remedyStock: { [string]: number } = {}
local counters: { BasePart } = {}

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(H.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = H.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

local function setHerb(herb: any, value: number)
	local clamped = math.clamp(math.floor(value), 0, herb.CapSacks)
	herbStock[herb.Id] = clamped
	folder():SetAttribute("Hierba_" .. herb.Id, clamped)
end

local function setRemedy(remedy: any, value: number)
	local clamped = math.clamp(value, 0, remedy.Cap)
	remedyStock[remedy.Id] = clamped
	folder():SetAttribute("Remedio_" .. remedy.Id, math.floor(clamped))
end

function HerbolariaService.HerbStock(id: string): number
	return math.floor(herbStock[id] or 0)
end

function HerbolariaService.RemedyStock(id: string): number
	return math.floor(remedyStock[id] or 0)
end

-- Clientes NPC (MarketNpcService): se llevan remedios sin bajar de `floor`
-- (fracción del tope). Devuelve cuántos se llevaron.
function HerbolariaService.NpcTake(id: string, amount: number, floor: number): number
	local remedy = H.RemediesById[id]
	if not remedy then
		return 0
	end
	local have = math.floor(remedyStock[id] or 0)
	local taken = math.min(math.floor(amount), have - math.ceil(remedy.Cap * floor))
	if taken <= 0 then
		return 0
	end
	setRemedy(remedy, (remedyStock[id] or 0) - taken)
	return taken
end

-- La pieza del mostrador (para que los NPC se paren), o nil.
function HerbolariaService.CounterPart(): BasePart?
	for _, counter in counters do
		if counter.Parent and counter:IsDescendantOf(Workspace) then
			return counter
		end
	end
	return nil
end

---------------------------------------------------------------- utilidades

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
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
	return Config.Roles.StartingRole -- sin Team = rol inicial (campesino)
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, counter in counters do
		if counter.Parent and (root.Position - counter.Position).Magnitude <= H.MaxDistance then
			return true
		end
	end
	return false
end

local function itemName(id: string): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, "lower") else id
end

local function allowed(player: Player): boolean
	if H.SellForbiddenRoles[roleIdOf(player)] then
		notify(player, "HERB_CRIMINAL")
		return false
	end
	if not nearCounter(player) then
		notify(player, "HERB_TOO_FAR")
		return false
	end
	return true
end

local function amountOf(value: any, list: { number }): number
	local n = if type(value) == "number" and value == value then math.floor(value) else 1
	return math.clamp(n, 1, MAX_PER_REQUEST)
end

---------------------------------------------------------------- semillas y costales

local function buySeed(player: Player, herb: any, n: number)
	if not allowed(player) then
		return
	end
	if InventoryService.Room(player, herb.Seed) < n then
		notify(player, "INVENTORY_FULL")
		return
	end
	local total = EconomyService.Price(herb.SeedPrice) * n
	if not DataService.SpendCacao(player, total, "Herbalist seeds") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	InventoryService.Add(player, herb.Seed, n)
	notify(player, "HERB_SEEDS_BOUGHT", { count = n, item = itemName(herb.Seed), price = total })
end

local function sellHerbs(player: Player, onlyId: string?)
	if not allowed(player) then
		return
	end
	local count, gross, had = 0, 0, false
	local full: any = nil
	for _, herb in H.Herbs do
		if onlyId == nil or onlyId == herb.Id then
			local have = InventoryService.Count(player, herb.Sack)
			if have > 0 then
				had = true
				local amount = math.min(have, herb.CapSacks - HerbolariaService.HerbStock(herb.Id))
				if amount < 1 then
					full = full or herb
				elseif InventoryService.Remove(player, herb.Sack, amount) then
					setHerb(herb, HerbolariaService.HerbStock(herb.Id) + amount)
					count += amount
					gross += EconomyService.Price(herb.SackPrice) * amount
				end
			end
		end
	end
	if not had then
		notify(player, "HERB_NONE")
		return
	end
	if count > 0 then
		local net, tax = EconomyService.ApplyTax(player, gross)
		DataService.AddCacao(player, net, "Herbalist sale")
		notify(player, "HERB_SOLD", { count = count, price = net, tax = tax })
	end
	if full then
		local key = if count > 0 then "HERB_TOO_MUCH_LATER" else "HERB_TOO_MUCH"
		task.delay(if count > 0 then 2.5 else 0, function()
			if player.Parent then
				notify(player, key, { much = Strings.Ref(full.Much) })
			end
		end)
	end
end

---------------------------------------------------------------- remedios

local function buyRemedy(player: Player, remedy: any, n: number)
	if not allowed(player) then
		return
	end
	local stock = HerbolariaService.RemedyStock(remedy.Id)
	if stock < n then
		notify(player, "REMEDY_NO_STOCK", { item = itemName(remedy.Id), count = stock })
		return
	end
	if InventoryService.Room(player, remedy.Id) < n then
		notify(player, "INVENTORY_FULL")
		return
	end
	local total = EconomyService.Price(remedy.Price) * n
	if not DataService.SpendCacao(player, total, "Herbalist remedy") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	setRemedy(remedy, (remedyStock[remedy.Id] or 0) - n)
	InventoryService.Add(player, remedy.Id, n)
	notify(player, "REMEDY_BOUGHT", { count = n, item = itemName(remedy.Id), price = total })
end

-- Beber un remedio (de la mano o del menú). Con la vida llena y sin enfermedad
-- no se gasta.
local function drink(player: Player, remedy: any)
	if InventoryService.Count(player, remedy.Id) < 1 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (humanoid and humanoid.Health > 0) then
		return
	end
	local sick = LifeService.IsSick(player)
	local healthy = humanoid.Health >= humanoid.MaxHealth * H.UseHealthFull
	local helps = (remedy.Heal > 0 and not healthy) or (remedy.Cure and sick)
	if not helps then
		notify(player, "REMEDY_NOT_NEEDED")
		return
	end
	if not InventoryService.Remove(player, remedy.Id, 1) then
		return
	end
	if remedy.Heal > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + remedy.Heal)
	end
	if remedy.Cure and sick then
		LifeService.Cure(player)
	end
	if remedy.Joy > 0 then
		local joy = GameState.Get("GodsJoy")
		GameState.Set("GodsJoy", math.clamp((if type(joy) == "number" then joy else 0) + remedy.Joy, 0, 100))
	end
	notify(player, "REMEDY_DRUNK", { item = itemName(remedy.Id), joy = remedy.Joy })
end

---------------------------------------------------------------- petición del cliente

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	if not H.Enabled then
		notify(player, "HERB_COMING_SOON")
		return
	end
	local item = data.item
	if data.op == "vender" then
		if item ~= nil and (type(item) ~= "string" or not H.HerbsById[item]) then
			return
		end
		sellHerbs(player, item)
		return
	end
	if type(item) ~= "string" then
		return
	end
	if data.op == "semilla" then
		local herb = H.HerbsById[item]
		if herb then
			buySeed(player, herb, amountOf(data.n, H.SeedAmounts))
		end
	elseif data.op == "remedio" then
		local remedy = H.RemediesById[item]
		if remedy then
			buyRemedy(player, remedy, amountOf(data.n, H.RemedyAmounts))
		end
	elseif data.op == "beber" then
		local remedy = H.RemediesById[item]
		if remedy then
			drink(player, remedy)
		end
	end
end

---------------------------------------------------------------- el local en el mapa

local function setupCounter(instance: Instance)
	if not instance:IsA("Model") and not instance:IsA("BasePart") then
		return
	end
	local counter: BasePart? = nil
	for _, name in H.CounterNames do
		local found = instance:FindFirstChild(name, true)
		if found and found:IsA("BasePart") then
			counter = found
			break
		end
	end
	if not counter then
		if instance:IsA("BasePart") then
			counter = instance
		else
			local best: BasePart? = nil
			for _, part in instance:GetDescendants() do
				if part:IsA("BasePart") and (not best or part.Size.Magnitude > best.Size.Magnitude) then
					best = part
				end
			end
			counter = (instance :: Model).PrimaryPart or best
		end
	end
	if not counter then
		warn(`[Herbolaria] {instance:GetFullName()} no tiene pieza para el [E]`)
		return
	end
	if table.find(counters, counter) then
		return
	end
	table.insert(counters, counter)
	local old = counter:FindFirstChild("HerbolariaPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HerbolariaPrompt"
	Strings.Bind(prompt, "ActionText", "HERB_ACTION")
	Strings.Bind(prompt, "ObjectText", "HERB_TITLE")
	prompt.MaxActivationDistance = H.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
end

local function buildPlaceholder()
	if not H.Placeholder.Enabled or #counters > 0 then
		return
	end
	local at = H.Placeholder.At
	local facing = H.Placeholder.Facing
	local hit = Workspace:Raycast(Vector3.new(at.X, 400, at.Z), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local base = CFrame.lookAt(Vector3.new(at.X, ground, at.Z), Vector3.new(at.X, ground, at.Z) + facing)
	local model = Instance.new("Model")
	model.Name = "Herbolaria_Provisional"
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
	piece("Mostrador", CFrame.new(0, 1.7, 0), Vector3.new(9, 3.4, 3), wood, Enum.Material.Wood)
	for index, herb in H.Herbs do
		piece("Manojo_" .. herb.Id, CFrame.new((index - 2) * 2.6, 3.7, 0), Vector3.new(1.4, 0.6, 1.4), herb.Tint, Enum.Material.Grass)
	end
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, H.Tag)
end

---------------------------------------------------------------- modelos provisionales

-- Plantas de las hierbas (ServerStorage.Plantas_Parcela): una rejilla de matas
-- verdes. Se cambian por las de Blender con solo ponerlas con el mismo nombre.
local function ensurePlants()
	local folderRoot = ServerStorage:FindFirstChild("Plantas_Parcela")
	if not folderRoot then
		local created = Instance.new("Folder")
		created.Name = "Plantas_Parcela"
		created.Parent = ServerStorage
		folderRoot = created
	end
	for _, herb in H.Herbs do
		if not (folderRoot :: Instance):FindFirstChild(herb.Plant) then
			local model = Instance.new("Model")
			model.Name = herb.Plant
			for ix = 1, 4 do
				for iz = 1, 4 do
					local x, z = (ix - 2.5) * 3.4, (iz - 2.5) * 3.4
					local bush = Instance.new("Part")
					bush.Name = "Mata"
					bush.Shape = Enum.PartType.Ball
					bush.Size = Vector3.new(2.6, 2.2, 2.6)
					bush.Position = Vector3.new(x, 1.1, z)
					bush.Color = herb.Tint
					bush.Material = Enum.Material.Grass
					bush.Anchored = true
					bush.Parent = model
					local bloom = Instance.new("Part")
					bloom.Name = "Flor"
					bloom.Shape = Enum.PartType.Ball
					bloom.Size = Vector3.new(0.7, 0.7, 0.7)
					bloom.Position = Vector3.new(x + 0.3, 2.4, z)
					bloom.Color = herb.Tint:Lerp(Color3.fromRGB(240, 220, 120), 0.7)
					bloom.Material = Enum.Material.SmoothPlastic
					bloom.Anchored = true
					bloom.Parent = model
				end
			end
			model:SetAttribute("Provisional", true)
			model.Parent = folderRoot
		end
	end
end

local function ensureObjects()
	for _, herb in H.Herbs do
		Placeholders.Ensure("Semillas_" .. herb.Id, Vector3.new(0.7, 0.3, 0.9), Color3.fromRGB(110, 86, 52), Enum.Material.Fabric)
		Placeholders.Ensure("Costal_" .. herb.Id, Vector3.new(1.1, 1.4, 0.8), herb.Tint, Enum.Material.Fabric)
		Placeholders.Ensure(herb.Remedy.Model, Vector3.new(0.6, 0.9, 0.6), herb.Tint:Lerp(Color3.fromRGB(150, 90, 60), 0.5), Enum.Material.Glass)
	end
end

---------------------------------------------------------------- ciclo

local function onDevChat(message: string)
	local command, id, value = string.match(message, "^/(%a+)%s+([%w_]+)%s+(%d+)$")
	if command == "hierba" then
		local herb = id and H.HerbsById[id]
		if herb then
			setHerb(herb, tonumber(value) :: number)
			print(`[Dev] Herbolaria: {herb.Id} = {HerbolariaService.HerbStock(herb.Id)} costales`)
		end
	elseif command == "remedio" then
		local remedy = id and H.RemediesById[id]
		if remedy then
			setRemedy(remedy, tonumber(value) :: number)
			print(`[Dev] Herbolaria: {remedy.Id} = {HerbolariaService.RemedyStock(remedy.Id)}`)
		end
	end
end

function HerbolariaService.Init()
	ensureObjects()
	ensurePlants()
end

function HerbolariaService.Start()
	for _, herb in H.Herbs do
		setHerb(herb, 0)
		setRemedy(herb.Remedy, math.floor(herb.Remedy.Cap * H.StartFraction))
	end
	Net.OnAction("Herbolaria", onRequest)
	InventoryService.OnUse("Remedy", function(player, item)
		if not H.Enabled then
			return
		end
		local remedy = H.RemediesById[item.Id]
		if remedy then
			drink(player, remedy)
		end
	end)
	Tagged.Each(H.Tag, setupCounter)
	buildPlaceholder()

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(onDevChat)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end

	-- Cada BrewEverySeconds el local prepara remedios con la hierba que tiene; cada
	-- minuto la ciudad gasta un poco de cada remedio, más con más jugadores.
	local sinceUse = 0
	while true do
		task.wait(H.BrewEverySeconds)
		for _, herb in H.Herbs do
			local remedy = herb.Remedy
			if HerbolariaService.HerbStock(herb.Id) >= 1 and (remedy.Cap - (remedyStock[remedy.Id] or 0)) >= herb.Yield then
				setHerb(herb, HerbolariaService.HerbStock(herb.Id) - 1)
				setRemedy(remedy, (remedyStock[remedy.Id] or 0) + herb.Yield)
			end
		end
		sinceUse += H.BrewEverySeconds
		if sinceUse >= 60 then
			sinceUse -= 60
			local scale = Config.Economy.DemandScale(#Players:GetPlayers())
			for _, herb in H.Herbs do
				setRemedy(herb.Remedy, (remedyStock[herb.Remedy.Id] or 0) - herb.Remedy.UsePerMinute * scale)
			end
		end
	end
end

return HerbolariaService
