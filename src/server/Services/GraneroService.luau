--!strict
-- GraneroService: la tienda del Granero en la plaza del mercado.
--
-- Reglas (Max, 12-dic):
--   * Vende bolsitas de semillas sin límite (la coa ya la trae cada jugador).
--   * Compra costales a precio fijo (con la inflación) y cobra el tributo,
--     que va al Emperador.
--   * Lo que compra se vuelve comida procesada (1 costal de maíz = 5 masas
--     de nixtamal...) y la vende mientras tenga existencias.
--   * Las existencias tienen tope (60 costales de maíz, 30 de lo demás).
--     Lleno, ya no compra ese cultivo y avisa "¡Hay mucho maíz, intenta
--     sembrar otra cosa!". La ciudad se come un poco cada minuto.
--   * Todo a la vista: existencias, tiempo, semilla, costal y ganancia por hora
--     (en la ventana del Granero y en el letrero).
--
-- El cliente abre la ventana al usar el [E] del Granero (GraneroController)
-- y pide con RequestAction("Granero", { op = "comprar" | "vender", item = Id, n = número }).
-- El servidor revisa que esté junto al Granero, el cacao y el espacio.
--
-- Comando de prueba (solo Studio):  /granero Maiz 300   pone existencias en porciones

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)

local Agriculture = Config.Agriculture
local Granero = Agriculture.Granero

local GraneroService = {
	Priority = 75,
}

local MAX_PER_REQUEST = 20

local counter: BasePart? = nil -- pieza del mostrador con el [E]
local signRows: { [string]: TextLabel } = {}
local signNote: TextLabel? = nil

---------------------------------------------------------------- existencias

local function stockKey(crop: any): string
	return "Granero" .. crop.Id
end

local function capPortions(crop: any): number
	return crop.CapSacks * crop.Portions
end

function GraneroService.GetStock(crop: any): number
	return GameState.Get(stockKey(crop)) or 0
end

local function setStock(crop: any, value: number)
	GameState.Set(stockKey(crop), math.clamp(math.floor(value), 0, capPortions(crop)))
end

---------------------------------------------------------------- letrero

local function refreshSign()
	local fullest: any = nil
	for _, crop in Agriculture.Crops do
		local stock = GraneroService.GetStock(crop)
		local row = signRows[crop.Id]
		if row then
			row.Text = Strings.Get("GRANERO_SIGN_ROW", {
				crop = Strings.Get(crop.Name),
				sacks = math.floor(stock / crop.Portions),
				cap = crop.CapSacks,
			})
		end
		if stock >= capPortions(crop) * Granero.WarnFraction then
			fullest = crop
		end
	end
	if signNote then
		signNote.Text = if fullest
			then Strings.Get("GRANERO_TOO_MUCH", { much = Strings.Get(fullest.Much) })
			else Strings.Get("GRANERO_SIGN_NOTE")
	end
end

local function buildSign(model: Instance)
	local screen = model:FindFirstChild("Letrero_Pantalla", true)
	if not (screen and screen:IsA("BasePart")) then
		return
	end
	local old = screen:FindFirstChild("Existencias")
	if old then
		old:Destroy()
	end
	local faceName = screen:GetAttribute("Cara")
	local face = Enum.NormalId.Front
	if type(faceName) == "string" then
		for _, item in Enum.NormalId:GetEnumItems() do
			if item.Name == faceName then
				face = item
			end
		end
	end

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Existencias"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.MaxDistance = 120

	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Color3.fromRGB(44, 30, 20)
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.04, 0)
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local function line(order: number, text: string, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, height)
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = frame
		return label
	end
	line(0, Strings.Get("GRANERO_TITLE"), 0.14, Color3.fromRGB(232, 178, 62))
	line(1, Strings.Get("GRANERO_SIGN_HEADER"), 0.08, Color3.fromRGB(206, 194, 168))
	for index, crop in Agriculture.Crops do
		signRows[crop.Id] = line(1 + index, "", 0.11, Color3.fromRGB(248, 242, 226))
	end
	signNote = line(10, "", 0.2, Color3.fromRGB(232, 178, 62))
	gui.Parent = screen
	refreshSign()
end

---------------------------------------------------------------- mostrador

local function findGranero(): Instance?
	local tagged = CollectionService:GetTagged(Granero.Tag)
	if tagged[1] then
		return tagged[1]
	end
	return Workspace:FindFirstChild("Granero")
end

local function setupGranero(model: Instance)
	-- El [E] va en las bolsitas de semillas del mostrador; si no están,
	-- en el letrero o en el piso.
	local pieces = model:FindFirstChild("Piezas")
	local spot = (pieces and pieces:FindFirstChild("Semillas_Frijol"))
		or model:FindFirstChild("Mostrador", true)
		or model:FindFirstChild("Letrero_Pantalla", true)
		or (model:IsA("Model") and model.PrimaryPart)
		or model:FindFirstChildWhichIsA("BasePart", true)
	if not (spot and spot:IsA("BasePart")) then
		warn("[Granero] El Granero no tiene piezas para poner el aviso [E]")
		return
	end
	counter = spot
	local old = spot:FindFirstChild("GraneroPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GraneroPrompt"
	prompt.ActionText = Strings.Get("GRANERO_ACTION")
	prompt.ObjectText = Strings.Get("GRANERO_TITLE")
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	buildSign(model)
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local spot = counter
	return root ~= nil and spot ~= nil and (root.Position - spot.Position).Magnitude <= Granero.MaxDistance
end

---------------------------------------------------------------- comprar y vender

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function buy(player: Player, item: any, amount: number)
	local unitPrice: number
	local crop = item.Crop and Agriculture.CropsById[item.Crop]
	if item.Kind == "Seed" and crop then
		unitPrice = EconomyService.Price(crop.SeedPrice)
	elseif item.Kind == "Food" and crop then
		local stock = GraneroService.GetStock(crop)
		if stock < amount then
			notify(player, "GRANERO_NO_STOCK", { item = Strings.Get(item.Name), count = stock })
			return
		end
		unitPrice = EconomyService.Price(crop.PortionPrice)
	else
		return
	end
	if InventoryService.Room(player, item.Id) < amount then
		notify(player, "INVENTORY_FULL")
		return
	end
	local total = unitPrice * amount
	if not DataService.SpendCacao(player, total, "Granero") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	if item.Kind == "Food" and crop then
		setStock(crop, GraneroService.GetStock(crop) - amount)
	end
	InventoryService.Add(player, item.Id, amount)
	notify(player, "GRANERO_BOUGHT", { count = amount, item = Strings.Get(item.Name), price = total })
end

local function sell(player: Player, item: any, amount: number)
	local crop = item.Kind == "Sack" and item.Crop and Agriculture.CropsById[item.Crop]
	if not crop then
		return
	end
	amount = math.min(amount, InventoryService.Count(player, item.Id))
	if amount < 1 then
		notify(player, "GRANERO_NO_SACKS", { crop = Strings.Get(crop.Name) })
		return
	end
	local roomSacks = math.floor((capPortions(crop) - GraneroService.GetStock(crop)) / crop.Portions)
	if roomSacks < 1 then
		notify(player, "GRANERO_TOO_MUCH", { much = Strings.Get(crop.Much) })
		return
	end
	amount = math.min(amount, roomSacks)
	if not InventoryService.Remove(player, item.Id, amount) then
		return
	end
	setStock(crop, GraneroService.GetStock(crop) + amount * crop.Portions)
	local gross = EconomyService.Price(crop.SackPrice) * amount
	local net, tax = EconomyService.ApplyTax(player, gross)
	DataService.AddCacao(player, net, "Venta en el Granero")
	notify(player, "GRANERO_SOLD", { count = amount, crop = Strings.Get(crop.Name), price = net, tax = tax })
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" or type(data.item) ~= "string" then
		return
	end
	local item = Agriculture.ItemsById[data.item]
	local amount = if type(data.n) == "number" and data.n == data.n then math.floor(data.n) else 1
	if not item or amount < 1 then
		return
	end
	amount = math.min(amount, MAX_PER_REQUEST)
	if not nearCounter(player) then
		notify(player, "GRANERO_TOO_FAR")
		return
	end
	if data.op == "comprar" then
		buy(player, item, amount)
	elseif data.op == "vender" then
		sell(player, item, amount)
	end
end

---------------------------------------------------------------- ciclo

local function onDevChat(player: Player, message: string)
	local cropId, valueText = string.match(message, "^/granero%s+(%a+)%s+(%d+)$")
	local crop = cropId and Agriculture.CropsById[cropId]
	if crop then
		setStock(crop, tonumber(valueText) :: number)
		print(`[Dev] Granero {crop.Id}: {GraneroService.GetStock(crop)} porciones de {capPortions(crop)}`)
	elseif cropId then
		print("[Dev] /granero: usa Maiz, Frijol, Calabaza o Chile")
	end
end

function GraneroService.Start()
	for _, crop in Agriculture.Crops do
		setStock(crop, capPortions(crop) * Granero.StartFraction)
		GameState.Changed(stockKey(crop)):Connect(refreshSign)
	end

	local model = findGranero()
	if model then
		setupGranero(model)
	else
		warn("[Granero] No encontré Workspace.Granero (ni algo con la etiqueta Granero)")
	end

	Net.OnAction("Granero", onRequest)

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

	-- La ciudad se come algo de cada cultivo cada minuto.
	while true do
		task.wait(60)
		for _, crop in Agriculture.Crops do
			setStock(crop, GraneroService.GetStock(crop) - Granero.CityEatsSacksPerMinute * crop.Portions)
		end
	end
end

return GraneroService
