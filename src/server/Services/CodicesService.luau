--!strict
-- CodicesService: el Puesto de Códices de la plaza (Maxi, 17-dic; Config.Codices).
--
--   * Vende códices (3 por materia, 5 materias): precio fijo con la inflación,
--     existencias con tope que el escriba rellena solo (RestockSeconds); los NPC
--     compradores se llevan algunos (NpcTake, MarketNpcService).
--   * Leer un códice (clic con él en la mano o botón Leer del menú) lo gasta y
--     suma sus puntos a la materia (0 a 100): hay que saber Min y no pasar de
--     Ceiling. Las materias son del Calmécac (las clases darán el resto); otros
--     servicios las leen con CodicesService.GetSubject(player, "Leyes").
--   * Las materias NO se conservan entre sesiones (Max, 19-dic: solo el cacao se
--     guarda) y vuelven a 0 al morir, como la Sabiduría. Se publican como atributo
--     Materia_<Id> del Player para el cliente.
--
-- En el mapa: Model o pieza con la etiqueta PuestoCodices; el [E] va en la pieza
-- "Punto_E" o "Mostrador" (o la más grande). Sin ella sale un puesto provisional.
--
-- El cliente pide RequestAction("Codices", { op = "comprar" | "leer", item = Id | subject = Id });
-- el servidor revisa distancia, rol, cacao, materia y espacio.
--
-- Comando de prueba (solo Studio): /materia Leyes 40  pone los puntos (y /codice Codice_Leyes_I 6 las copias)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local Placeholders = require(script.Parent.Parent.Util.Placeholders)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local C = Config.Codices
local Agriculture = Config.Agriculture

local CodicesService = {
	Priority = 50, -- antes que InventoryService (60), por los modelos provisionales
}

local stockFolder: Folder? = nil
local stocks: { [string]: number } = {}
local counters: { BasePart } = {}
local points: { [Player]: { [string]: number } } = {}
local died: { [Player]: boolean } = {} -- murió y aún no empieza su vida nueva

---------------------------------------------------------------- materias

local function save(player: Player, subjectId: string, value: number)
	player:SetAttribute(C.Attribute .. subjectId, value)
	DataService.SetSubject(player, subjectId, value)
end

function CodicesService.GetSubject(player: Player, subjectId: string): number
	local mine = points[player]
	return if mine then (mine[subjectId] or 0) else 0
end

function CodicesService.SetSubject(player: Player, subjectId: string, value: number)
	if not C.SubjectsById[subjectId] then
		return
	end
	local mine = points[player]
	if not mine then
		return
	end
	local clamped = math.clamp(math.floor(value), 0, C.MaxPoints)
	mine[subjectId] = clamped
	save(player, subjectId, clamped)
end

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(C.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = C.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

local function setStock(book: any, value: number)
	local clamped = math.clamp(math.floor(value), 0, C.Cap)
	stocks[book.Id] = clamped
	folder():SetAttribute(book.Id, clamped)
end

function CodicesService.GetStock(id: string): number
	return stocks[id] or 0
end

-- Clientes NPC (MarketNpcService): se llevan copias sin bajar de `floor` (fracción del tope).
function CodicesService.NpcTake(amount: number, floor: number): number
	local order = table.clone(C.Books)
	for index = #order, 2, -1 do
		local other = math.random(1, index)
		order[index], order[other] = order[other], order[index]
	end
	for _, book in order do
		local have = stocks[book.Id] or 0
		local taken = math.min(math.floor(amount), have - math.ceil(C.Cap * floor))
		if taken > 0 then
			setStock(book, have - taken)
			return taken
		end
	end
	return 0
end

function CodicesService.CounterPart(): BasePart?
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
	return Config.Roles.StartingRole
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, counter in counters do
		if counter.Parent and (root.Position - counter.Position).Magnitude <= C.MaxDistance then
			return true
		end
	end
	return false
end

local function bookName(book: any): any
	local item = Agriculture.ItemsById[book.Id]
	return if item then Strings.Ref(item.Name, nil, "lower") else book.Id
end

---------------------------------------------------------------- comprar y leer

-- Por qué no se puede leer ese códice ahora: nil si sí, o la clave del aviso.
local function readProblem(player: Player, book: any): string?
	local have = CodicesService.GetSubject(player, book.Subject)
	if have < book.Min then
		return "CODEX_NEED_BASICS"
	elseif have >= book.Ceiling then
		return "CODEX_KNOW_MORE"
	end
	return nil
end

local function buy(player: Player, book: any)
	if C.BuyForbiddenRoles[roleIdOf(player)] then
		notify(player, "CODEX_CRIMINAL")
		return
	end
	if not nearCounter(player) then
		notify(player, "CODEX_TOO_FAR")
		return
	end
	local problem = readProblem(player, book)
	if problem then
		notify(player, problem, { item = bookName(book) })
		return
	end
	if CodicesService.GetStock(book.Id) < 1 then
		notify(player, "CODEX_NO_STOCK", { item = bookName(book) })
		return
	end
	if InventoryService.Room(player, book.Id) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	local price = EconomyService.Price(book.Price)
	if not DataService.SpendCacao(player, price, "Codex") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	setStock(book, CodicesService.GetStock(book.Id) - 1)
	InventoryService.Add(player, book.Id, 1)
	notify(player, "CODEX_BOUGHT", { item = bookName(book), price = price })
end

local function read(player: Player, book: any)
	if InventoryService.Count(player, book.Id) < 1 then
		return
	end
	local problem = readProblem(player, book)
	if problem then
		notify(player, problem, { item = bookName(book) })
		return
	end
	if not InventoryService.Remove(player, book.Id, 1) then
		return
	end
	local have = CodicesService.GetSubject(player, book.Subject)
	local gained = math.min(book.Gain, book.Ceiling - have)
	CodicesService.SetSubject(player, book.Subject, have + gained)
	if C.WisdomGain > 0 then
		LifeService.AddNeed(player, "Wisdom", C.WisdomGain)
	end
	notify(player, "CODEX_READ", {
		subject = Strings.Ref(C.SubjectsById[book.Subject].Name, nil, "lower"),
		gained = gained,
		total = have + gained,
	})
end

-- El botón "Leer" del menú: el primer códice de esa materia que traes y puedes leer.
local function readSubject(player: Player, subjectId: string)
	local list = C.BooksBySubject[subjectId]
	if not list then
		return
	end
	local firstProblem: string? = nil
	local firstBook: any = nil
	for _, book in list do
		if InventoryService.Count(player, book.Id) > 0 then
			local problem = readProblem(player, book)
			if not problem then
				read(player, book)
				return
			end
			firstProblem = firstProblem or problem
			firstBook = firstBook or book
		end
	end
	if firstProblem and firstBook then
		notify(player, firstProblem, { item = bookName(firstBook) })
	else
		notify(player, "CODEX_NONE")
	end
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	if not C.Enabled then
		notify(player, "CODEX_COMING_SOON")
		return
	end
	if data.op == "comprar" then
		local book = if type(data.item) == "string" then C.BooksById[data.item] else nil
		if book then
			buy(player, book)
		end
	elseif data.op == "leer" then
		if type(data.subject) == "string" then
			readSubject(player, data.subject)
		end
	end
end

---------------------------------------------------------------- el puesto en el mapa

local function setupCounter(instance: Instance)
	if not instance:IsA("Model") and not instance:IsA("BasePart") then
		return
	end
	local counter: BasePart? = nil
	for _, name in C.CounterNames do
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
		warn(`[Códices] {instance:GetFullName()} no tiene pieza para el [E]`)
		return
	end
	if table.find(counters, counter) then
		return
	end
	table.insert(counters, counter)
	local old = counter:FindFirstChild("CodicesPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CodicesPrompt"
	Strings.Bind(prompt, "ActionText", "CODEX_ACTION")
	Strings.Bind(prompt, "ObjectText", "CODEX_TITLE")
	prompt.MaxActivationDistance = C.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
end

local function buildPlaceholder()
	if not C.Placeholder.Enabled or #counters > 0 then
		return
	end
	local at = C.Placeholder.At
	local facing = C.Placeholder.Facing
	local hit = Workspace:Raycast(Vector3.new(at.X, 400, at.Z), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local base = CFrame.lookAt(Vector3.new(at.X, ground, at.Z), Vector3.new(at.X, ground, at.Z) + facing)
	local model = Instance.new("Model")
	model.Name = "Puesto_Codices_Provisional"
	local function piece(name: string, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material)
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
	end
	local wood = Color3.fromRGB(120, 84, 52)
	piece("Mostrador", CFrame.new(0, 1.7, 0), Vector3.new(8, 3.4, 3), wood, Enum.Material.Wood)
	for index = 1, 3 do
		piece("Libro_" .. index, CFrame.new((index - 2) * 2.2, 3.55, 0), Vector3.new(1.6, 0.3, 1.2), Color3.fromRGB(190, 150, 90), Enum.Material.Fabric)
	end
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, C.Tag)
end

---------------------------------------------------------------- ciclo

local function onDevChat(player: Player, message: string)
	local command, id, value = string.match(message, "^/(%a+)%s+([%w_]+)%s+(%d+)$")
	if command == "materia" and id and C.SubjectsById[id] then
		CodicesService.SetSubject(player, id, tonumber(value) :: number)
		print(`[Dev] Materia {id} = {CodicesService.GetSubject(player, id)}`)
	elseif command == "codice" and id and C.BooksById[id] then
		setStock(C.BooksById[id], tonumber(value) :: number)
		print(`[Dev] Códice {id}: {CodicesService.GetStock(id)} copias`)
	end
end

local function loadPlayer(player: Player)
	if not DataService.WaitForProfile(player) then
		return
	end
	local mine: { [string]: number } = {}
	points[player] = mine
	for _, subject in C.Subjects do
		local value = DataService.GetSubject(player, subject.Id)
		mine[subject.Id] = value
		player:SetAttribute(C.Attribute .. subject.Id, value)
	end
end

function CodicesService.Init()
	for _, book in C.Books do
		Placeholders.Ensure(book.Id, Vector3.new(0.9, 0.2, 0.7), Color3.fromRGB(190, 150, 90), Enum.Material.Fabric)
	end
end

function CodicesService.Start()
	for _, book in C.Books do
		setStock(book, math.floor(C.Cap * C.StartFraction))
	end
	Net.OnAction("Codices", onRequest)
	InventoryService.OnUse("Codex", function(player, item)
		if not C.Enabled then
			return
		end
		local book = C.BooksById[item.Id]
		if book then
			read(player, book)
		end
	end)
	Tagged.Each(C.Tag, setupCounter)
	buildPlaceholder()

	local function watchDeath(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		local owner = Players:GetPlayerFromCharacter(character)
		if humanoid and owner and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				died[owner] = true
			end)
		end
	end
	local function hook(player: Player)
		task.spawn(loadPlayer, player)
		player.CharacterAdded:Connect(watchDeath)
		if player.Character then
			task.spawn(watchDeath, player.Character)
		end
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
		points[player] = nil
		died[player] = nil
	end)
	-- Vida nueva después de morir = materias en 0 (se guarda el cero también).
	-- (NewLife también suena al entrar al juego: ahí no se borra nada.)
	LifeService.NewLife:Connect(function(player: Player)
		local mine = points[player]
		if mine and died[player] then
			died[player] = nil
			for _, subject in C.Subjects do
				mine[subject.Id] = 0
				save(player, subject.Id, 0)
			end
		end
	end)

	-- El escriba copia 1 de cada códice que no esté lleno.
	while true do
		task.wait(C.RestockSeconds)
		for _, book in C.Books do
			if CodicesService.GetStock(book.Id) < C.Cap then
				setStock(book, CodicesService.GetStock(book.Id) + 1)
			end
		end
	end
end

return CodicesService
