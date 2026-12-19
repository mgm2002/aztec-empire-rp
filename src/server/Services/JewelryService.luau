--!strict
-- JewelryService: el taller de joyería del Local Minerales (Maxi, 17-dic;
-- Config.Jewelry; plan "Economía v2").
--
--   * Fabricar: el jugador gasta minerales (Needs de cada joya) y espera
--     Seconds por joya con animación; si se aleja se cancela y recupera los
--     minerales. Una fabricación a la vez por jugador.
--   * Vender: el taller compra joyas a precio fijo (con la inflación) y cobra
--     el tributo, que va al Emperador. Existencias con tope; lleno de una joya,
--     ya no la compra y avisa. Los campesinos no entran (venden minerales al
--     Capataz, como en el Puesto de minerales).
--   * La ciudad usa joyas cada minuto (UsePerMinute x Config.Economy.DemandScale)
--     y los NPC compradores se llevan algunas (NpcTake, MarketNpcService).
--   * Distintivo de Noble (accesorio visible, Maxi 17-dic): clic con una joya en
--     la mano (o el botón del menú) la luce: la pieza queda puesta en el
--     personaje hasta que muere o deja de ser Noble (sin modelo, sale un título).
--   * Ofrenda al Templo: AltarService llama JewelryService.TakeOffering(player).
--
-- En el mapa: Model o pieza con la etiqueta TallerJoyeria (Config.Jewelry.Tag);
-- el [E] va en la pieza "Taller" (o la más grande). Si no hay ninguno, se pone
-- una mesa provisional junto al Puesto de minerales.
--
-- El cliente pide RequestAction("Joyeria", { op = "fabricar" | "vender" | "lucir",
-- item = Id, n = número }); el servidor revisa distancia, rol, minerales y espacio.
-- Existencias: atributos de ReplicatedStorage.Joyeria (uno por joya).
--
-- Comando de prueba (solo Studio): /joyeria Joya_Oro 12  pone las existencias

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local Config = require(Shared.Config)
local Mining = require(Shared.Config.Mining)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local J = Config.Jewelry
local Agriculture = Config.Agriculture

local JewelryService = {
	Priority = 85,
}

local stockFolder: Folder? = nil
local stocks: { [string]: number } = {}
local counters: { BasePart } = {}
local crafting: { [Player]: number } = {} -- ficha de la fabricación en curso
local lastToken = 0
local badges: { [Player]: string } = {} -- joya que luce cada Noble

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(J.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = J.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

local function setStock(jewel: any, value: number)
	local clamped = math.clamp(value, 0, jewel.Cap)
	stocks[jewel.Id] = clamped
	folder():SetAttribute(jewel.Id, math.floor(clamped))
end

function JewelryService.GetStock(id: string): number
	return math.floor(stocks[id] or 0)
end

local function room(jewel: any): number
	return math.max(0, jewel.Cap - math.floor(stocks[jewel.Id] or 0))
end

-- Clientes NPC (MarketNpcService): se llevan joyas sin bajar de `floor`
-- (fracción del tope). Devuelve cuántas se llevaron.
function JewelryService.NpcTake(id: string, amount: number, floor: number): number
	local jewel = J.JewelsById[id]
	if not jewel then
		return 0
	end
	local have = math.floor(stocks[id] or 0)
	local taken = math.min(math.floor(amount), have - math.ceil(jewel.Cap * floor))
	if taken <= 0 then
		return 0
	end
	setStock(jewel, (stocks[id] or 0) - taken)
	return taken
end

-- La pieza del mostrador (para que los NPC se paren), o nil.
function JewelryService.CounterPart(): BasePart?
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

local function nearestCounter(player: Player, maxDistance: number): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, counter in counters do
		if counter.Parent and (root.Position - counter.Position).Magnitude <= maxDistance then
			return counter
		end
	end
	return nil
end

local function itemName(id: string): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, "lower") else id
end

---------------------------------------------------------------- fabricar

local function craft(player: Player, jewel: any, count: number)
	if crafting[player] then
		notify(player, "JEWEL_BUSY")
		return
	end
	local roleId = roleIdOf(player)
	if J.SellForbiddenRoles[roleId] then
		notify(player, "JEWEL_PEASANT")
		return
	end
	local counter = nearestCounter(player, J.MaxDistance)
	if not counter then
		notify(player, "JEWEL_TOO_FAR")
		return
	end
	local needed = jewel.Needs * count
	if InventoryService.Count(player, jewel.Mineral) < needed then
		notify(player, "JEWEL_NEED_MINERALS", {
			count = needed,
			mineral = Strings.Ref(Mining.MineralsById[jewel.Mineral].Name, nil, "lower"),
		})
		return
	end
	-- Al quitar los minerales se liberan casillas, pero se revisa antes.
	if InventoryService.Room(player, jewel.Id) < count then
		notify(player, "INVENTORY_FULL")
		return
	end
	if not InventoryService.Remove(player, jewel.Mineral, needed) then
		return
	end

	lastToken += 1
	local token = lastToken
	crafting[player] = token
	local seconds = jewel.Seconds * count
	player:SetAttribute(J.WorkingAttribute, Workspace:GetServerTimeNow() + seconds)
	ActionAnim.Play(player, "Revolver", seconds)
	notify(player, "JEWEL_MAKING", { count = count, item = itemName(jewel.Id), seconds = seconds })

	task.spawn(function()
		local cancelled = false
		local deadline = os.clock() + seconds
		while os.clock() < deadline do
			task.wait(0.4)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if
				crafting[player] ~= token
				or not player.Parent
				or not (root and humanoid and humanoid.Health > 0)
				or (root.Position - counter.Position).Magnitude > J.MoveCancel
			then
				cancelled = true
				break
			end
		end
		if crafting[player] ~= token then
			return -- ya la limpió otro (al salir o morir)
		end
		crafting[player] = nil
		if not player.Parent then
			return
		end
		player:SetAttribute(J.WorkingAttribute, nil)
		ActionAnim.Stop(player, "Revolver")
		if cancelled then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				InventoryService.Add(player, jewel.Mineral, needed)
				notify(player, "JEWEL_CANCELLED")
			end -- si murió, los minerales se pierden con el resto de lo que traía
			return
		end
		local added = InventoryService.Add(player, jewel.Id, count)
		if added < count then
			-- No cupo: lo que sobra se devuelve en minerales.
			local missing = count - added
			InventoryService.Add(player, jewel.Mineral, jewel.Needs * missing)
			notify(player, "INVENTORY_FULL")
		end
		if added > 0 then
			notify(player, "JEWEL_MADE", { count = added, item = itemName(jewel.Id) })
			ActionAnim.Play(player, "Entregar", 0.9)
		end
	end)
end

---------------------------------------------------------------- vender

local function sell(player: Player, onlyId: string?)
	local roleId = roleIdOf(player)
	if J.SellForbiddenRoles[roleId] then
		notify(player, "JEWEL_PEASANT")
		return
	end
	if not nearestCounter(player, J.MaxDistance) then
		notify(player, "JEWEL_TOO_FAR")
		return
	end
	local count, gross, had = 0, 0, false
	local full: any = nil
	for _, jewel in J.Jewels do
		if onlyId == nil or onlyId == jewel.Id then
			local have = InventoryService.Count(player, jewel.Id)
			if have > 0 then
				had = true
				local amount = math.min(have, room(jewel))
				if amount < 1 then
					full = full or jewel
				elseif InventoryService.Remove(player, jewel.Id, amount) then
					setStock(jewel, (stocks[jewel.Id] or 0) + amount)
					count += amount
					gross += EconomyService.Price(jewel.Pays) * amount
				end
			end
		end
	end
	if not had then
		notify(player, "JEWEL_NONE")
		return
	end
	if count > 0 then
		local net, tax = EconomyService.ApplyTax(player, gross)
		DataService.AddCacao(player, net, "Jewelry sale")
		notify(player, "JEWEL_SOLD", { count = count, price = net, tax = tax })
		ActionAnim.Play(player, "Entregar", 0.9)
	end
	if full then
		local key = if count > 0 then "JEWEL_TOO_MUCH_LATER" else "JEWEL_TOO_MUCH"
		task.delay(if count > 0 then 2.5 else 0, function()
			if player.Parent then
				notify(player, key, { much = Strings.Ref(full.Much) })
			end
		end)
	end
end

---------------------------------------------------------------- distintivo de Noble

local function clearBadge(character: Model?)
	if not character then
		return
	end
	local head = character:FindFirstChild("Head")
	local gui = head and head:FindFirstChild("Distintivo")
	if gui then
		gui:Destroy()
	end
	for _, child in character:GetChildren() do
		if child.Name == "DistintivoJoya" then
			child:Destroy()
		end
	end
end

local function objectTemplate(name: string): BasePart?
	local root = ServerStorage:FindFirstChild("Agricultura")
	local objects = root and root:FindFirstChild("Objetos")
	local template = objects and objects:FindFirstChild(name)
	return if template and template:IsA("BasePart") then template else nil
end

-- La joya puesta en el personaje: copias de sus piezas soldadas a la parte que
-- dice Wear. Devuelve true si se puso al menos una.
local function wearPiece(character: Model, jewel: any): boolean
	local placed = false
	for _, info in jewel.Wear do
		local template = objectTemplate(info.Model or jewel.Model)
		local anchor: BasePart? = nil
		for _, name in info.Parts do
			local found = character:FindFirstChild(name)
			if found and found:IsA("BasePart") then
				anchor = found
				break
			end
		end
		if template and anchor then
			local piece = template:Clone()
			piece.Name = "DistintivoJoya"
			piece.Anchored = false
			piece.CanCollide = false
			piece.CanTouch = false
			piece.CanQuery = false
			piece.Massless = true
			if info.Scale and info.Scale ~= 1 then
				piece.Size = piece.Size * info.Scale
			end
			piece.CFrame = anchor.CFrame
				* CFrame.new(info.Pos)
				* CFrame.Angles(math.rad(info.Rot.X), math.rad(info.Rot.Y), math.rad(info.Rot.Z))
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = piece
			weld.Parent = piece
			piece.Parent = character
			placed = true
		end
	end
	return placed
end

local function drawTitle(character: Model, jewel: any)
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Distintivo"
	gui.Size = UDim2.fromOffset(240, 26)
	gui.StudsOffsetWorldSpace = J.NobleTitle.Offset
	gui.AlwaysOnTop = false
	gui.MaxDistance = J.NobleTitle.MaxDistance
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fondamento
	label.TextColor3 = J.NobleTitle.Color
	label.TextStrokeColor3 = Color3.fromRGB(40, 24, 10)
	label.TextStrokeTransparency = 0.3
	label.TextScaled = true
	Strings.Bind(label, "Text", "JEWEL_NOBLE_TAG", { item = Strings.Ref(jewel.Name) })
	label.Parent = gui
	gui.Adornee = head
	gui.Parent = head
end

local function drawBadge(player: Player)
	local id = badges[player]
	local character = player.Character
	local jewel = id and J.JewelsById[id]
	clearBadge(character)
	if not (jewel and character) then
		return
	end
	local worn = wearPiece(character, jewel)
	if J.NobleTitle.Title or not worn then
		drawTitle(character, jewel)
	end
end

local function setBadge(player: Player, id: string?)
	badges[player] = id
	player:SetAttribute("Distintivo", id)
	drawBadge(player)
end

local function wear(player: Player, jewel: any)
	if not J.NobleTitle.Enabled then
		return
	end
	if roleIdOf(player) ~= J.NobleTitle.Role then
		notify(player, "JEWEL_NOBLES_ONLY")
		return
	end
	if badges[player] == jewel.Id then
		notify(player, "JEWEL_ALREADY_WEARING", { item = itemName(jewel.Id) })
		return
	end
	if not InventoryService.Remove(player, jewel.Id, 1) then
		return
	end
	setBadge(player, jewel.Id)
	notify(player, "JEWEL_WORN", { item = itemName(jewel.Id) })
end

---------------------------------------------------------------- ofrenda al Templo

-- AltarService lo llama cuando un Sumo Sacerdote ofrenda: si trae una joya en la
-- mano, se entrega y devuelve la Alegría extra (0 si no hay joya).
function JewelryService.TakeOffering(player: Player): (number, any)
	if not (J.Enabled and J.Offering.Enabled) then
		return 0, nil
	end
	local held = InventoryService.Held(player)
	local jewel = held and J.JewelsById[held.Id]
	if not jewel then
		return 0, nil
	end
	if not InventoryService.Remove(player, jewel.Id, 1) then
		return 0, nil
	end
	return jewel.OfferJoy, itemName(jewel.Id)
end

---------------------------------------------------------------- petición del cliente

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	if not J.Enabled then
		notify(player, "JEWEL_COMING_SOON")
		return
	end
	local item = data.item
	if data.op == "vender" then
		if item ~= nil and (type(item) ~= "string" or not J.JewelsById[item]) then
			return
		end
		sell(player, item)
		return
	end
	local jewel = if type(item) == "string" then J.JewelsById[item] else nil
	if not jewel then
		return
	end
	if data.op == "fabricar" then
		local n = if type(data.n) == "number" and data.n == data.n then math.floor(data.n) else 1
		craft(player, jewel, if n >= J.CraftBatch then J.CraftBatch else 1)
	elseif data.op == "lucir" then
		if InventoryService.Count(player, jewel.Id) > 0 then
			wear(player, jewel)
		end
	end
end

---------------------------------------------------------------- el taller en el mapa

local function setupWorkshop(instance: Instance)
	if not instance:IsA("Model") and not instance:IsA("BasePart") then
		return
	end
	local counter = instance:FindFirstChild("Taller", true)
	if not (counter and counter:IsA("BasePart")) then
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
	if not (counter and counter:IsA("BasePart")) then
		warn(`[Joyería] {instance:GetFullName()} no tiene pieza para el [E]`)
		return
	end
	if table.find(counters, counter) then
		return
	end
	table.insert(counters, counter)
	local old = counter:FindFirstChild("JoyeriaPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "JoyeriaPrompt"
	Strings.Bind(prompt, "ActionText", "JEWEL_ACTION")
	Strings.Bind(prompt, "ObjectText", "JEWEL_TITLE")
	prompt.MaxActivationDistance = J.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
end

-- Mesa provisional junto al Puesto de minerales (o en su lugar de prueba).
local function buildPlaceholder()
	if not J.Placeholder.Enabled or #counters > 0 then
		return
	end
	local origin = Mining.Placeholders.Shop
	local facing = Mining.Placeholders.ShopFacing
	for _, shop in Tagged.Get(Mining.Shop.Tag) do
		local pivot = if shop:IsA("Model") then shop:GetPivot().Position elseif shop:IsA("BasePart") then shop.Position else nil
		if pivot then
			origin = pivot
			break
		end
	end
	local side = Vector3.new(-facing.Z, 0, facing.X) -- a la derecha del puesto
	local at = origin + side * J.Placeholder.Offset
	local hit = Workspace:Raycast(Vector3.new(at.X, 400, at.Z), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local base = CFrame.lookAt(Vector3.new(at.X, ground, at.Z), Vector3.new(at.X, ground, at.Z) + facing)

	local model = Instance.new("Model")
	model.Name = "Taller_Joyeria_Provisional"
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
	piece("Taller", CFrame.new(0, 1.7, 0), Vector3.new(7, 3.4, 3), wood, Enum.Material.Wood)
	piece("Piedra", CFrame.new(-1.6, 3.6, 0), Vector3.new(1.6, 0.5, 1.6), Color3.fromRGB(90, 90, 96), Enum.Material.Slate)
	piece("Jade", CFrame.new(1.4, 3.7, 0.2), Vector3.new(0.8, 0.6, 0.8), Color3.fromRGB(60, 150, 96), Enum.Material.Marble)
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, J.Tag)
end

---------------------------------------------------------------- ciclo

local function onDevChat(message: string)
	local id, value = string.match(message, "^/joyeria%s+([%w_]+)%s+(%d+)$")
	local jewel = id and J.JewelsById[id]
	if jewel then
		setStock(jewel, tonumber(value) :: number)
		print(`[Dev] Taller de joyería: {jewel.Id} = {JewelryService.GetStock(jewel.Id)}`)
	end
end

function JewelryService.Start()
	for _, jewel in J.Jewels do
		setStock(jewel, math.floor(jewel.Cap * J.StartFraction))
	end
	Net.OnAction("Joyeria", onRequest)
	InventoryService.OnUse("Jewel", function(player, item)
		if not J.Enabled then
			return
		end
		local jewel = J.JewelsById[item.Id]
		if jewel then
			wear(player, jewel)
		end
	end)
	Tagged.Each(J.Tag, setupWorkshop)
	-- Sin Local Minerales en el mapa: la mesa provisional (de una vez, para que
	-- los NPC también la encuentren al armar su red de mostradores).
	buildPlaceholder()

	-- El título vuelve a salir si el personaje reaparece sin cambiar de vida
	-- (cambio de rol); se quita al empezar una vida nueva o al dejar de ser Noble.
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				if badges[player] then
					if roleIdOf(player) == J.NobleTitle.Role then
						drawBadge(player)
					else
						setBadge(player, nil)
					end
				end
			end)
		end)
		player:GetPropertyChangedSignal("Team"):Connect(function()
			if badges[player] and roleIdOf(player) ~= J.NobleTitle.Role then
				setBadge(player, nil)
			end
		end)
		if RunService:IsStudio() then
			player.Chatted:Connect(onDevChat)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		crafting[player] = nil
		badges[player] = nil
	end)
	LifeService.NewLife:Connect(function(player: Player)
		crafting[player] = nil
		player:SetAttribute(J.WorkingAttribute, nil)
		if badges[player] then
			setBadge(player, nil)
		end
	end)

	-- Cada minuto la ciudad usa un poco de cada joya, más con más jugadores.
	while true do
		task.wait(60)
		local scale = Config.Economy.DemandScale(#Players:GetPlayers())
		for _, jewel in J.Jewels do
			setStock(jewel, (stocks[jewel.Id] or 0) - jewel.UsePerMinute * scale)
		end
	end
end

return JewelryService
