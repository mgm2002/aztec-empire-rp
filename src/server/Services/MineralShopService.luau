--!strict
-- MineralShopService: el Puesto de minerales del mercado (Maxi, 15-dic: "el
-- de Minería hazlo más grande"; diseño en pesca-mineria/MECANICA.md, sección 6).
--
--   * En la v1 solo compra: obsidiana 2, cobre 4, turquesa 10, oro 4 y jade 10
--     (con la inflación) y cobra el tributo, que va al Emperador.
--   * Existencias reales con tope; abre con 10 %. Lleno de un mineral, ya no
--     lo compra y avisa "Hay mucho oro, intenta otro mineral". La ciudad usa
--     un poco cada minuto (por jugadores/10, entre 1 y 4).
--   * Cada 100 minerales vendidos en el servidor: +1 Reputación del Imperio.
--   * Los campesinos le venden al Capataz, que paga la mitad
--     (MineralShopService.SellToCapataz, lo llama CapatazService).
--
-- En el lugar: un Model con la etiqueta PuestoMinerales. [E] en la pieza
-- "Mostrador" (abre la ventana, MiningMenusController); letrero en la cara
-- Front de "Letrero_Minerales"; el vendedor se para sobre la pieza "Vendedor".
-- Existencias: atributos de ReplicatedStorage.Minerales (uno por mineral).
--
-- El cliente pide RequestAction("Minerales", { op = "vender", item = Id? })
-- (sin item = todos). El servidor revisa distancia, rol y espacio.
--
-- Comando de prueba (solo Studio): /minerales Oro 70   pone las existencias

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local ActionAnim = require(Shared.ActionAnim)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Mining = require(Shared.Config.Mining)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DressedNpc = require(script.Parent.Parent.Util.DressedNpc)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)

local Shop = Mining.Shop
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team
local PAY_FRACTION = Config.Agriculture.Campesinos.PayFraction

local MineralShopService = {
	Priority = 80,
}

local stockFolder: Folder? = nil
local stocks: { [string]: number } = {} -- con decimales (la ciudad usa 0.5 por minuto)
local counters: { BasePart } = {}
local vendors: { Model } = {}
local signRows: { [string]: TextLabel } = {}
local signNote: TextLabel? = nil
local soldForReputation = 0

---------------------------------------------------------------- existencias

local function folder(): Folder
	local current = stockFolder
	if current then
		return current
	end
	local existing = ReplicatedStorage:FindFirstChild(Shop.Folder)
	if not (existing and existing:IsA("Folder")) then
		local created = Instance.new("Folder")
		created.Name = Shop.Folder
		created.Parent = ReplicatedStorage
		existing = created
	end
	stockFolder = existing :: Folder
	return existing :: Folder
end

local function refreshSign()
	local fullest: any = nil
	for _, mineral in Mining.Minerals do
		local stock = math.floor(stocks[mineral.Id] or 0)
		local row = signRows[mineral.Id]
		if row then
			Strings.Bind(row, "Text", "MINE_SHOP_SIGN_ROW", { mineral = Strings.Ref(mineral.Name), stock = stock, cap = mineral.Cap, price = EconomyService.Price(mineral.Price) })
		end
		if stock >= mineral.Cap * Shop.WarnFraction then
			fullest = mineral
		end
	end
	if signNote then
		if fullest then
			Strings.Bind(signNote, "Text", "MINE_SHOP_TOO_MUCH", { much = Strings.Ref(fullest.Much) })
		else
			Strings.Bind(signNote, "Text", "MINE_SHOP_SIGN_HEADER")
		end
	end
end

local function setStock(mineral: any, value: number)
	local clamped = math.clamp(value, 0, mineral.Cap)
	stocks[mineral.Id] = clamped
	folder():SetAttribute(mineral.Id, math.floor(clamped))
end

function MineralShopService.GetStock(id: string): number
	return math.floor(stocks[id] or 0)
end

-- Clientes NPC (MarketNpcService, 16-dic): se llevan minerales sin bajar de
-- `floor` (fracción del tope). Devuelve cuántos se llevaron.
function MineralShopService.NpcTake(id: string, amount: number, floor: number): number
	local mineral = Mining.MineralsById[id]
	if not mineral then
		return 0
	end
	local have = math.floor(stocks[id] or 0)
	local taken = math.min(math.floor(amount), have - math.ceil(mineral.Cap * floor))
	if taken <= 0 then
		return 0
	end
	setStock(mineral, (stocks[id] or 0) - taken)
	return taken
end

local function room(mineral: any): number
	return math.max(0, mineral.Cap - math.floor(stocks[mineral.Id] or 0))
end

local function addReputation(sold: number)
	soldForReputation += sold
	local steps = math.floor(soldForReputation / Shop.ReputationEvery)
	if steps > 0 then
		soldForReputation -= steps * Shop.ReputationEvery
		local current = GameState.Get("Reputation")
		GameState.Set("Reputation", math.clamp((if type(current) == "number" then current else 0) + steps, 0, 100))
	end
end

---------------------------------------------------------------- vender

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function isPeasant(player: Player): boolean
	return player.Team == nil or player.Team.Name == PEASANT_TEAM -- sin Team = rol inicial (campesino)
end

local function nearestCounter(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, counter in counters do
		if counter.Parent and (root.Position - counter.Position).Magnitude <= Shop.MaxDistance then
			return counter
		end
	end
	return nil
end

local function nodVendors(counter: BasePart)
	for _, vendor in vendors do
		local pivot = if vendor.Parent then vendor:GetPivot().Position else nil
		if pivot and (pivot - counter.Position).Magnitude < 30 then
			ActionAnim.Play(vendor, "Asentir", 1)
		end
	end
end

-- Quita de la barra los minerales que caben en el puesto y los suma a las
-- existencias. Devuelve cuántos, el pago bruto, si traía alguno y el primer
-- mineral que ya estaba lleno (o nil).
local function take(player: Player, onlyId: string?, fraction: number): (number, number, boolean, any)
	local count, gross, had = 0, 0, false
	local full: any = nil
	for _, mineral in Mining.Minerals do
		if onlyId == nil or onlyId == mineral.Id then
			local have = InventoryService.Count(player, mineral.Id)
			if have > 0 then
				had = true
				local amount = math.min(have, room(mineral))
				if amount < 1 then
					full = full or mineral
				elseif InventoryService.Remove(player, mineral.Id, amount) then
					setStock(mineral, (stocks[mineral.Id] or 0) + amount)
					count += amount
					local unit = math.max(1, math.floor(EconomyService.Price(mineral.Price) * fraction))
					gross += unit * amount
				end
			end
		end
	end
	return count, gross, had, full
end

local function sell(player: Player, onlyId: string?)
	local counter = nearestCounter(player)
	if not counter then
		notify(player, "MINE_SHOP_TOO_FAR")
		return
	end
	if isPeasant(player) then
		notify(player, "MINE_SHOP_PEASANT")
		return
	end
	local count, gross, had, full = take(player, onlyId, 1)
	if not had then
		notify(player, "MINE_SHOP_NONE")
		return
	end
	if count > 0 then
		local net, tax = EconomyService.ApplyTax(player, gross)
		DataService.AddCacao(player, net, "Mineral sale")
		notify(player, "MINE_SHOP_SOLD", { count = count, price = net, tax = tax })
		addReputation(count)
		ActionAnim.Play(player, "Entregar", 0.9)
		nodVendors(counter)
	end
	if full then
		local key = if count > 0 then "MINE_SHOP_TOO_MUCH_LATER" else "MINE_SHOP_TOO_MUCH"
		task.delay(if count > 0 then 2.5 else 0, function()
			if player.Parent then
				notify(player, key, { much = Strings.Ref(full.Much) })
			end
		end)
	end
end

-- Capataz (campesinos): le vende todos sus minerales a la mitad, sin
-- tributo (como los costales). Ya le paga y le avisa. Devuelve cuántos y el pago.
-- Devuelve (vendidos, cacao, clave?). El aviso de venta lo da CapatazService
-- (CAPATAZ_SOLD_MINERALS); la clave solo va cuando traía minerales y no cupo
-- ninguno.
function MineralShopService.SellToCapataz(player: Player): (number, number, string?)
	local count, total, _had, full = take(player, nil, PAY_FRACTION)
	if count > 0 then
		-- Max, 17-dic: el tributo se cobra en toda venta, también al Capataz.
		local net = EconomyService.ApplyTax(player, total)
		DataService.AddCacao(player, net, "Capataz (minerales)")
		addReputation(count)
		total = net
	elseif full then
		return 0, 0, "MINE_CAPATAZ_FULL"
	end
	return count, total, nil
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or data.op ~= "vender" then
		return
	end
	local item = data.item
	if item ~= nil and (type(item) ~= "string" or not Mining.MineralsById[item]) then
		return
	end
	sell(player, item)
end

---------------------------------------------------------------- puesto

local function buildSign(screen: BasePart)
	local old = screen:FindFirstChild("Existencias")
	if old then
		old:Destroy()
	end
	local placeholderText = screen:FindFirstChild("Texto")
	if placeholderText then
		placeholderText:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Existencias"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.6
	gui.MaxDistance = 140
	local count = #Mining.Minerals
	local function line(top: number, height: number, color: Color3, font: Enum.Font): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = font
		label.Position = UDim2.fromScale(0.04, top)
		label.Size = UDim2.fromScale(0.92, height)
		label.Text = ""
		label.TextColor3 = color
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = gui
		return label
	end
	local title = line(0.03, 0.2, Color3.fromRGB(130, 30, 20), Enum.Font.Fantasy)
	Strings.Bind(title, "Text", "MINE_SHOP_TITLE")
	title.TextXAlignment = Enum.TextXAlignment.Center
	local rowHeight = 0.62 / count
	for index, mineral in Mining.Minerals do
		signRows[mineral.Id] =
			line(0.24 + (index - 1) * rowHeight, rowHeight * 0.92, Color3.fromRGB(70, 38, 22), Enum.Font.GothamBold)
	end
	signNote = line(0.88, 0.1, Color3.fromRGB(150, 40, 30), Enum.Font.GothamBold)
	gui.Parent = screen
	refreshSign()
end

local function setupShop(instance: Instance)
	if not instance:IsA("Model") and not instance:IsA("BasePart") then
		return
	end
	local counter = instance:FindFirstChild("Mostrador", true)
	if not (counter and counter:IsA("BasePart")) then
		counter = if instance:IsA("BasePart") then instance else (instance :: Model).PrimaryPart
	end
	if not (counter and counter:IsA("BasePart")) then
		warn(`[Minerales] {instance:GetFullName()} no tiene Mostrador`)
		return
	end
	if table.find(counters, counter) then
		return
	end
	table.insert(counters, counter)
	local old = counter:FindFirstChild("MineralesPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MineralesPrompt"
	Strings.Bind(prompt, "ActionText", "MINE_SHOP_ACTION")
	Strings.Bind(prompt, "ObjectText", "MINE_SHOP_TITLE")
	prompt.MaxActivationDistance = Shop.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	local screen = instance:FindFirstChild("Letrero_Minerales", true)
	if screen and screen:IsA("BasePart") then
		buildSign(screen)
	end
	local spot = instance:FindFirstChild("Vendedor", true)
	if spot and spot:IsA("BasePart") then
		spot.Transparency = 1
		spot.CanCollide = false
		local vendorFolder = Workspace:FindFirstChild("Vendedores_Mineria")
		if not vendorFolder then
			vendorFolder = Instance.new("Folder")
			vendorFolder.Name = "Vendedores_Mineria"
			vendorFolder.Parent = Workspace
		end
		task.spawn(function()
			local npc = DressedNpc.Spawn(spot, "Vendedor_Minerales", "Comerciante", vendorFolder :: Instance)
			if npc then
				table.insert(vendors, npc)
			end
		end)
	end
end

---------------------------------------------------------------- ciclo

local function onDevChat(message: string)
	local id, value = string.match(message, "^/minerales%s+(%a+)%s+(%d+)$")
	local mineral = id and Mining.MineralsById[id]
	if mineral then
		setStock(mineral, tonumber(value) :: number)
		print(`[Dev] Puesto de minerales: {mineral.Id} = {MineralShopService.GetStock(mineral.Id)}`)
	end
end

function MineralShopService.Start()
	for _, mineral in Mining.Minerals do
		setStock(mineral, math.floor(mineral.Cap * Shop.StartFraction))
		folder():GetAttributeChangedSignal(mineral.Id):Connect(refreshSign)
	end
	GameState.Changed("PriceIndex"):Connect(refreshSign)
	Tagged.Each(Shop.Tag, setupShop)
	Net.OnAction("Minerales", onRequest)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				onDevChat(message)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end

	-- Cada minuto la ciudad usa un poco de cada mineral, más con más jugadores
	-- (Maxi, 17-dic: jugadores/10, entre 1 y 4; Config.Economy.DemandScale).
	while true do
		task.wait(60)
		local scale = Config.Economy.DemandScale(#Players:GetPlayers())
		for _, mineral in Mining.Minerals do
			setStock(mineral, (stocks[mineral.Id] or 0) - mineral.UsePerMinute * scale)
		end
	end
end

return MineralShopService
