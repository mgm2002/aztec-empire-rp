--!strict
-- PescaderiaService: la Pescadería del mercado (Maxi 15-dic; Config.Fishing.Market).
--
--   * Compra todo tu pescado a precio fijo (con la inflación) y cobra el
--     tributo, que va al Emperador. Existencias con tope: si ya tiene muchos
--     de un pescado, no compra más de ese y avisa.
--   * Vende pescado para cocinar (1 o 5) mientras tenga.
--   * La ciudad se come un poco de cada pescado cada minuto.
--   * Permiso de pesca (cuando la ley FreeFishing está apagada): 15 cacao a
--     índice 1, dura la vida (atributo PermisoPesca del jugador) y el cacao va
--     al Emperador.
--   * Los campesinos le venden al Capataz a la mitad (CapatazService usa
--     PescaderiaService.Room / AddStock / Pays).
--
-- El cliente abre la ventana con el [E] del mostrador (PescaderiaController) y
-- pide RequestAction("Pescaderia", { op = "vender" | "comprar" | "permiso", item = Id, n = número }).
--
-- Consumo de la ciudad: CityEatsPerMinute x Config.Economy.DemandScale(jugadores)
-- (Maxi, 17-dic: jugadores/10, entre 1 y 4), con resto acumulado para no perder
-- los decimales.
--
-- Existencias: atributos de ReplicatedStorage.Pescaderia (uno por pescado,
-- con el Id del objeto), para que el cliente y el letrero las lean.
--
-- En el mapa: un modelo con la etiqueta Pescaderia (lo pone
-- tools/pesca/PescaStudio.luau). Si no hay ninguno, se pone un mostrador
-- provisional en Config.Fishing.Market.Place para poder probar.
--
-- Comando de prueba (solo Studio): /pescaderia Charales 60

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LawState = require(Shared.LawState)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local animModule = Shared:FindFirstChild("ActionAnim")
local ActionAnim: any = if animModule and animModule:IsA("ModuleScript") then require(animModule) :: any else nil

local Fishing = Config.Fishing
local Market = Fishing.Market
local Agriculture = Config.Agriculture

local PescaderiaService = {
	Priority = 85,
}

local MAX_PER_REQUEST = 5
local STOCK_FOLDER = "Pescaderia"

local stockFolder: Folder? = nil
local counter: BasePart? = nil
local vendorSpot: BasePart? = nil
local signRows: { [string]: TextLabel } = {}
local signNote: TextLabel? = nil

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local found = ReplicatedStorage:FindFirstChild(STOCK_FOLDER)
	if found and found:IsA("Folder") then
		stockFolder = found
		return found
	end
	local created = Instance.new("Folder")
	created.Name = STOCK_FOLDER
	created.Parent = ReplicatedStorage
	stockFolder = created
	return created
end

function PescaderiaService.Stock(id: string): number
	local value = folder():GetAttribute(id)
	return if type(value) == "number" then value else 0
end

local function setStock(fish: any, value: number)
	folder():SetAttribute(fish.Id, math.clamp(math.floor(value), 0, fish.Cap))
end

-- Cuántos de ese pescado le caben todavía.
function PescaderiaService.Room(id: string): number
	local fish = Fishing.MarketFish(id)
	return if fish then math.max(0, fish.Cap - PescaderiaService.Stock(id)) else 0
end

-- Suma a las existencias (hasta el tope). Devuelve cuántos entraron.
function PescaderiaService.AddStock(id: string, amount: number): number
	local fish = Fishing.MarketFish(id)
	if not fish or amount < 1 then
		return 0
	end
	local put = math.min(math.floor(amount), PescaderiaService.Room(id))
	if put > 0 then
		setStock(fish, PescaderiaService.Stock(id) + put)
	end
	return put
end

-- Lo que paga la Pescadería por 1 (con la inflación, antes del tributo).
function PescaderiaService.Pays(id: string): number
	local fish = Fishing.MarketFish(id)
	return if fish then EconomyService.Price(fish.Pays) else 0
end

---------------------------------------------------------------- letrero

local function refreshSign()
	local fullest: any = nil
	for _, fish in Market.Fish do
		local stock = PescaderiaService.Stock(fish.Id)
		local row = signRows[fish.Id]
		local item = Agriculture.ItemsById[fish.Id]
		if row and item then
			Strings.Bind(row, "Text", "FISH_SIGN_ROW", { item = Strings.Ref(item.Name), stock = stock, cap = fish.Cap, price = EconomyService.Price(fish.Pays) })
		end
		if stock >= fish.Cap * Market.WarnFraction then
			fullest = fish
		end
	end
	if signNote then
		if fullest then
			Strings.Bind(signNote, "Text", "FISH_TOO_MUCH", { much = Strings.Ref(fullest.Much) })
		else
			Strings.Bind(signNote, "Text", "FISH_SIGN_HEADER")
		end
	end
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
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.6
	gui.MaxDistance = 120
	local ink = Color3.fromRGB(70, 38, 22)
	local red = Color3.fromRGB(150, 40, 30)
	local function line(y: number, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.Position = UDim2.fromScale(0.04, y)
		label.Size = UDim2.fromScale(0.92, height)
		label.Text = ""
		label.TextColor3 = color
		label.TextScaled = true
		label.Parent = gui
		return label
	end
	-- Tabla larga y angosta (la de la Pescadería de Blender, arriba de la
	-- entrada): solo el nombre, como los puestos de comida. Las existencias
	-- se ven en el menú.
	if board.Size.X > board.Size.Y * 3 then
		local title = line(0.19, 0.62, Color3.fromRGB(130, 30, 20))
		title.FontFace = Font.new(Font.fromEnum(Enum.Font.Fondamento).Family, Enum.FontWeight.Bold)
		Strings.Bind(title, "Text", "FISH_MARKET_TITLE", nil, "upper")
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.MaxDistance = 220
		gui.Parent = board
		return
	end
	local title = line(0.03, 0.24, red)
	title.Font = Enum.Font.Fantasy
	Strings.Bind(title, "Text", "FISH_MARKET_TITLE", nil, "upper")
	signNote = line(0.28, 0.12, red)
	for index, fish in Market.Fish do
		signRows[fish.Id] = line(0.42 + (index - 1) * 0.18, 0.15, ink)
	end
	gui.Parent = board
	refreshSign()
end

---------------------------------------------------------------- mostrador

local function largestPart(model: Instance): BasePart?
	local best: BasePart? = nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (not best or part.Size.Magnitude > best.Size.Magnitude) then
			best = part
		end
	end
	return best
end

local function setupMarket(model: Instance)
	if counter and counter:IsDescendantOf(Workspace) then
		return -- ya hay una Pescadería
	end
	-- Punto_E lo pone tools/pesca/PescaStudio.luau arriba del mostrador del
	-- frente (la malla Mostrador de Blender también trae repisas).
	local spot = model:FindFirstChild("Punto_E", true) or model:FindFirstChild("Mostrador", true)
	local part: BasePart? = if spot and spot:IsA("BasePart")
		then spot
		elseif model:IsA("BasePart") then model
		else largestPart(model)
	if not part then
		warn(`[Pescadería] {model:GetFullName()} no tiene piezas para el [E]`)
		return
	end
	counter = part
	local old = part:FindFirstChild("PescaderiaPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PescaderiaPrompt"
	Strings.Bind(prompt, "ActionText", "FISH_MARKET_ACTION")
	Strings.Bind(prompt, "ObjectText", "FISH_MARKET_TITLE")
	prompt.MaxActivationDistance = Market.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	local board = model:FindFirstChild("Letrero_Pescaderia", true)
	if board and board:IsA("BasePart") then
		buildSign(board)
	end
	-- El vendedor lo viste y lo para LocalesService (etiqueta VendedorLocal).
	local vendor = model:FindFirstChild("Vendedor", true)
	if vendor and vendor:IsA("BasePart") then
		vendorSpot = vendor
		if vendor:GetAttribute("NpcType") == nil then
			vendor:SetAttribute("NpcType", "Comerciante")
		end
		CollectionService:AddTag(vendor, "VendedorLocal")
	end
end

-- Mostrador provisional mientras no se coloque la Pescadería de verdad: un
-- tablón con toldo, letrero, pescados colgados y vendedor, en Market.Place.
local function buildFallback()
	local place = Market.Place
	local at = Vector3.new(place.X, 0, place.Z)
	local hit = Workspace:Raycast(at + Vector3.new(0, 400, 0), Vector3.new(0, -600, 0))
	local ground = if hit then hit.Position.Y else 60
	local base = CFrame.new(at.X, ground, at.Z) * CFrame.Angles(0, math.rad(place.Giro), 0)

	local model = Instance.new("Model")
	model.Name = "Pescaderia_Provisional"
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
	piece("Mostrador", CFrame.new(0, 1.7, 0), Vector3.new(10, 3.4, 3), wood, Enum.Material.Wood)
	for _, x in { -5.5, 5.5 } do
		for _, z in { -2, 4 } do
			piece("Poste", CFrame.new(x, 4.5, z), Vector3.new(0.5, 9, 0.5), wood, Enum.Material.Wood)
		end
	end
	piece(
		"Toldo",
		CFrame.new(0, 9.2, 1),
		Vector3.new(12.5, 0.4, 7.5),
		Color3.fromRGB(196, 170, 112),
		Enum.Material.Fabric
	)
	local board = piece(
		"Letrero_Pescaderia",
		CFrame.new(0, 7.8, -2.3),
		Vector3.new(8, 2.2, 0.3),
		Color3.fromRGB(226, 204, 160),
		Enum.Material.Wood
	)
	board.CanCollide = false
	-- El vendedor, detrás del mostrador, mira al frente (-Z) como el puesto.
	local vendor = piece("Vendedor", CFrame.new(0, 0.1, 2.2), Vector3.new(1, 0.2, 1), wood, Enum.Material.Wood)
	vendor.Transparency = 1
	vendor.CanCollide = false
	-- Pescados colgados del toldo (se ven con las piezas de la barra).
	local objects = game:GetService("ServerStorage"):FindFirstChild("Agricultura")
	objects = objects and objects:FindFirstChild("Objetos")
	for index, name in { "Pez_Blanco", "Pez_Charales", "Pez_Blanco", "Pez_Acocil" } do
		local template = objects and objects:FindFirstChild(name)
		if template and template:IsA("BasePart") then
			local fish = template:Clone()
			fish.Anchored = true
			fish.CanCollide = false
			fish.CFrame = base * CFrame.new(-3.6 + (index - 1) * 2.4, 5.6, -1.4) * CFrame.Angles(math.rad(90), 0, 0)
			fish.Parent = model
		end
	end
	model:SetAttribute("Provisional", true)
	model.Parent = Workspace
	CollectionService:AddTag(model, Market.Tag)
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spot = counter
	return root ~= nil
		and root:IsA("BasePart")
		and spot ~= nil
		and (root.Position - spot.Position).Magnitude <= Market.MaxDistance
end

-- El jugador entrega o recibe y el vendedor asiente.
local function handOver(player: Player)
	if not ActionAnim then
		return
	end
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

---------------------------------------------------------------- comprar y vender

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function itemName(id: string): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, "lower") else id
end

local function sellAll(player: Player)
	local role = RoleSpawnService.RoleOf(player)
	if role and Market.SellForbiddenRoles[role.Id] then
		notify(player, if role.Id == "Peasant" then "FISH_MARKET_PEASANT" else "FISH_MARKET_ROLE")
		return
	end
	local count, gross, had = 0, 0, 0
	for _, fish in Market.Fish do
		local have = InventoryService.Count(player, fish.Id)
		if have > 0 then
			had += have
			local amount = math.min(have, PescaderiaService.Room(fish.Id))
			if amount < 1 then
				notify(player, "FISH_TOO_MUCH", { much = Strings.Ref(fish.Much) })
			elseif InventoryService.Remove(player, fish.Id, amount) then
				setStock(fish, PescaderiaService.Stock(fish.Id) + amount)
				count += amount
				gross += EconomyService.Price(fish.Pays) * amount
			end
		end
	end
	if had == 0 then
		notify(player, "FISH_MARKET_NO_FISH")
	elseif count > 0 then
		local net, tax = EconomyService.ApplyTax(player, gross)
		DataService.AddCacao(player, net, "Fish Market sale")
		notify(player, "FISH_SOLD", { count = count, price = net, tax = tax })
		handOver(player)
	end
end

local function buy(player: Player, id: any, amount: any)
	local fish = if type(id) == "string" then Fishing.MarketFish(id) else nil
	local n = if type(amount) == "number" and amount == amount
		then math.clamp(math.floor(amount), 1, MAX_PER_REQUEST)
		else 1
	if not fish then
		return
	end
	local stock = PescaderiaService.Stock(fish.Id)
	if stock < n then
		notify(player, "FISH_NO_STOCK", { item = itemName(fish.Id), count = stock })
		return
	end
	if InventoryService.Room(player, fish.Id) < n then
		notify(player, "INVENTORY_FULL")
		return
	end
	local total = EconomyService.Price(fish.Sells) * n
	if not DataService.SpendCacao(player, total, "Fish Market") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	setStock(fish, stock - n)
	InventoryService.Add(player, fish.Id, n)
	notify(player, "FISH_BOUGHT", { count = n, item = itemName(fish.Id), price = total })
	handOver(player)
end

local function buyPermit(player: Player)
	if LawState.IsOn("FreeFishing") then
		notify(player, "FISH_PERMIT_FREE")
		return
	end
	-- El Emperador no necesita permiso (el cacao sería suyo): ya cuenta como tenerlo.
	if player:GetAttribute("PermisoPesca") == true or EconomyService.GetEmperor() == player then
		notify(player, "FISH_PERMIT_HAVE")
		return
	end
	local price = EconomyService.Price(Market.PermitPrice)
	if not DataService.SpendCacao(player, price, "Fishing permit") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	local emperor = EconomyService.GetEmperor()
	if emperor and emperor ~= player then
		DataService.AddCacao(emperor, price, "Fishing permit")
	end
	player:SetAttribute("PermisoPesca", true)
	notify(player, "FISH_PERMIT_BOUGHT", { price = price })
	handOver(player)
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	if not nearCounter(player) then
		notify(player, "FISH_MARKET_FAR")
		return
	end
	if data.op == "vender" then
		sellAll(player)
	elseif data.op == "comprar" then
		buy(player, data.item, data.n)
	elseif data.op == "permiso" then
		buyPermit(player)
	end
end

---------------------------------------------------------------- ciclo

local function onDevChat(player: Player, message: string)
	local id, value = string.match(message, "^/pescaderia%s+([%w_]+)%s+(%d+)$")
	if not id then
		return
	end
	local fish = Fishing.MarketFish(id)
	if not fish then
		print("[Dev] /pescaderia: usa Charales, Acocil o Pescado_Blanco")
		return
	end
	setStock(fish, tonumber(value) :: number)
	print(`[Dev] Pescadería {id}: {PescaderiaService.Stock(id)} de {fish.Cap} ({player.Name})`)
end

function PescaderiaService.Init()
	for _, fish in Market.Fish do
		setStock(fish, fish.Cap * Market.StartFraction)
	end
end

function PescaderiaService.Start()
	for _, fish in Market.Fish do
		folder():GetAttributeChangedSignal(fish.Id):Connect(refreshSign)
	end
	Net.OnAction("Pescaderia", onRequest)
	Tagged.Each(Market.Tag, setupMarket)
	-- Sin Pescadería en el mapa: el mostrador provisional.
	task.delay(3, function()
		if not counter then
			buildFallback()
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
	end

	-- La ciudad se come un poco cada minuto, más con más jugadores. Las
	-- existencias son enteras: el resto decimal se acumula por pescado.
	local leftover: { [string]: number } = {}
	while true do
		task.wait(60)
		local scale = Config.Economy.DemandScale(#Players:GetPlayers())
		for _, fish in Market.Fish do
			local eats = Market.CityEatsPerMinute * scale + (leftover[fish.Id] or 0)
			local whole = math.floor(eats)
			leftover[fish.Id] = eats - whole
			if whole > 0 then
				setStock(fish, PescaderiaService.Stock(fish.Id) - whole)
			end
		end
	end
end

return PescaderiaService
