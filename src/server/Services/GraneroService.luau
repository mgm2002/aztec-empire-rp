--!strict
-- GraneroService: la tienda del Granero en la plaza del mercado.
--
-- Reglas (Max, 12-dic):
--   * Vende bolsitas de semillas sin límite (la coa ya la trae cada jugador).
--   * Compra costales a precio fijo (con la inflación) y cobra el tributo,
--     que va al Emperador.
--   * Los costales que compra quedan "sin moler". Molidos se vuelven comida
--     (1 costal de maíz = 5 masas de nixtamal...) que vende mientras tenga.
--   * Encargado del Granero: un jugador (menos Criminales) toma el puesto en
--     el metate del taller. Muele costales manteniendo [E] y cobra por cada
--     uno; mientras está en turno además gana una comisión de lo que otros
--     compran y venden aquí. Paga el imperio, no el cliente. Sin encargado el
--     Granero muele solo, despacio.
--   * Las existencias tienen tope (60 costales de maíz, 30 de lo demás),
--     contando sin moler y molido. Lleno, ya no compra ese cultivo y avisa
--     "¡Hay mucho maíz, intenta sembrar otra cosa!". La ciudad se come un poco
--     cada minuto.
--   * Todo a la vista: existencias, tiempo, semilla, costal y ganancia por hora
--     (en la ventana del Granero y en el letrero).
--
-- El cliente abre la ventana al usar el [E] del Granero (GraneroController)
-- y pide con RequestAction("Granero", { op = "comprar" | "vender", item = Id, n = número }).
-- El servidor revisa que esté junto al Granero, el cacao y el espacio.
--
-- Comandos de prueba (solo Studio):
--   /granero Maiz 300    pone la comida hecha (en porciones)
--   /costales Maiz 10    pone los costales sin moler

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local Agriculture = Config.Agriculture
local Granero = Agriculture.Granero
local Job = Granero.Encargado
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team

local GraneroService = {
	Priority = 75,
}

local MAX_PER_REQUEST = 20

local counter: BasePart? = nil -- pieza del mostrador con el [E]
local signRows: { [string]: TextLabel } = {}
local signNote: TextLabel? = nil
local signJob: TextLabel? = nil

local jobPrompt: ProximityPrompt? = nil
local encargado: Player? = nil
local lastGrind = 0
local awaySince: number? = nil
local commissionBank = 0

---------------------------------------------------------------- existencias

local function stockKey(crop: any): string
	return "Granero" .. crop.Id
end

local function rawKey(crop: any): string
	return "GraneroCrudo" .. crop.Id
end

local function capPortions(crop: any): number
	return crop.CapSacks * crop.Portions
end

-- Comida ya molida, en porciones.
function GraneroService.GetStock(crop: any): number
	return GameState.Get(stockKey(crop)) or 0
end

-- Costales sin moler.
function GraneroService.GetRaw(crop: any): number
	return GameState.Get(rawKey(crop)) or 0
end

local function setStock(crop: any, value: number)
	GameState.Set(stockKey(crop), math.clamp(math.floor(value), 0, capPortions(crop)))
end

local function setRaw(crop: any, value: number)
	GameState.Set(rawKey(crop), math.clamp(math.floor(value), 0, crop.CapSacks))
end

-- Todo lo que hay, en costales (sin moler + molido).
local function totalSacks(crop: any): number
	return GraneroService.GetRaw(crop) + GraneroService.GetStock(crop) / crop.Portions
end

local function roomSacks(crop: any): number
	return math.max(0, math.floor(crop.CapSacks - totalSacks(crop) + 1e-6))
end

-- Cuántos costales de este cultivo caben todavía (para el capataz).
function GraneroService.Room(crop: any): number
	return roomSacks(crop)
end

-- Mete costales sin moler (el capataz se los manda). Devuelve cuántos cupieron.
function GraneroService.AddRaw(crop: any, amount: number): number
	local accepted = math.min(math.floor(amount), roomSacks(crop))
	if accepted > 0 then
		setRaw(crop, GraneroService.GetRaw(crop) + accepted)
	end
	return math.max(accepted, 0)
end

-- Clientes NPC (MarketNpcService, 16-dic): se llevan porciones de comida sin
-- bajar de `floor` (fracción del tope). Devuelve cuántas se llevaron.
function GraneroService.NpcTake(crop: any, portions: number, floor: number): number
	local stock = GraneroService.GetStock(crop)
	local taken = math.min(math.floor(portions), stock - math.ceil(capPortions(crop) * floor))
	if taken <= 0 then
		return 0
	end
	setStock(crop, stock - taken)
	return taken
end

-- Cuánto está lleno el Granero de ese cultivo (0 a 1, contando sin moler y molido).
function GraneroService.FillOf(crop: any): number
	return totalSacks(crop) / crop.CapSacks
end

-- El cultivo que conviene moler: tiene costales y su comida está más baja.
local function cropToGrind(): any
	local best: any = nil
	local bestFill = math.huge
	for _, crop in Agriculture.Crops do
		if GraneroService.GetRaw(crop) >= 1 then
			local fill = GraneroService.GetStock(crop) / capPortions(crop)
			if fill < bestFill then
				best = crop
				bestFill = fill
			end
		end
	end
	return best
end

local function grindOne(crop: any)
	setRaw(crop, GraneroService.GetRaw(crop) - 1)
	setStock(crop, GraneroService.GetStock(crop) + crop.Portions)
end

---------------------------------------------------------------- letrero

local function refreshSign()
	local fullest: any = nil
	for _, crop in Agriculture.Crops do
		local total = totalSacks(crop)
		local row = signRows[crop.Id]
		if row then
			Strings.Bind(row, "Text", "GRANERO_SIGN_ROW", { crop = Strings.Ref(crop.Name), sacks = math.floor(total), cap = crop.CapSacks })
		end
		if total >= crop.CapSacks * Granero.WarnFraction then
			fullest = crop
		end
	end
	if signNote then
		if fullest then
			Strings.Bind(signNote, "Text", "GRANERO_TOO_MUCH", { much = Strings.Ref(fullest.Much) })
		else
			Strings.Bind(signNote, "Text", "GRANERO_SIGN_HEADER")
		end
	end
	if signJob then
		local name = GameState.Get("GraneroEncargado")
		if name ~= "" then
			Strings.Bind(signJob, "Text", "GRANERO_SIGN_JOB", { name = name })
		else
			Strings.Bind(signJob, "Text", "GRANERO_SIGN_NO_JOB", { pay = Job.PayPerSack })
		end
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
	-- La cara pintada del letrero (título e íconos) es la de atrás de la
	-- pantalla; se puede cambiar con el atributo "Cara" de Letrero_Pantalla.
	local faceName = screen:GetAttribute("Cara")
	local face = Enum.NormalId.Back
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
	gui.LightInfluence = 0.6
	gui.MaxDistance = 120

	-- Sin fondo: el texto va sobre el letrero pintado, cada renglón junto a
	-- su ícono (maíz, frijol, calabaza, chile).
	local function line(centerY: number, height: number, color: Color3, font: Enum.Font): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = font
		label.Position = UDim2.fromScale(0.03, centerY - height / 2)
		label.Size = UDim2.fromScale(0.94, height)
		label.Text = ""
		label.TextColor3 = color
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Parent = gui
		return label
	end
	local ink = Color3.fromRGB(70, 38, 22)
	local red = Color3.fromRGB(150, 40, 30)
	signNote = line(0.055, 0.08, red, Enum.Font.GothamBold)
	-- Renglones junto a los íconos pintados. El letrero viejo (4 íconos) los
	-- trae en 0.185/0.395/0.61/0.825; con más cultivos se reparten parejo
	-- entre el título y la línea del encargado, o se leen del atributo
	-- "Renglones" de Letrero_Pantalla ("0.17,0.32,...") si el letrero nuevo
	-- trae los íconos en otro lugar.
	local count = #Agriculture.Crops
	local rowsY: { number } = {}
	local custom = screen:GetAttribute("Renglones")
	if type(custom) == "string" then
		for value in string.gmatch(custom, "[^,%s]+") do
			local number = tonumber(value)
			if number then
				table.insert(rowsY, number)
			end
		end
	end
	if #rowsY < count then
		rowsY = if count <= 4 then { 0.185, 0.395, 0.61, 0.825 } else {}
		if #rowsY < count then
			for index = 1, count do
				table.insert(rowsY, 0.17 + (0.84 - 0.17) * (index - 1) / math.max(1, count - 1))
			end
		end
	end
	local rowHeight = math.min(0.13, 0.8 / count)
	for index, crop in Agriculture.Crops do
		signRows[crop.Id] = line(rowsY[index], rowHeight, ink, Enum.Font.GothamBlack)
	end
	signJob = line(0.95, 0.07, red, Enum.Font.GothamBold)
	gui.Parent = screen
	refreshSign()
end

---------------------------------------------------------------- mostrador

local function findGranero(): Instance?
	local tagged = Tagged.Get(Granero.Tag)
	if tagged[1] then
		return tagged[1]
	end
	return Workspace:FindFirstChild("Granero")
end

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

---------------------------------------------------------------- encargado

local function isCriminal(player: Player): boolean
	return player.Team ~= nil and player.Team.Name == CRIMINAL_TEAM
end

local function refreshJobPrompts()
	local current = encargado
	if jobPrompt then
		Strings.Bind(jobPrompt, "ActionText", if current then "GRANERO_JOB_LEAVE" else "GRANERO_JOB_TAKE")
		if current then
			Strings.Bind(jobPrompt, "ObjectText", "GRANERO_JOB_OF", { name = current.DisplayName })
		else
			Strings.Bind(jobPrompt, "ObjectText", "GRANERO_JOB_TITLE")
		end
	end
end

local function setEncargado(player: Player?, messageKey: string?)
	local previous = encargado
	if previous == player then
		return
	end
	if previous then
		previous:SetAttribute("EncargadoGranero", nil)
		if messageKey and previous.Parent then
			notify(previous, messageKey)
		end
	end
	encargado = player
	awaySince = nil
	commissionBank = 0
	lastGrind = os.clock()
	if player then
		player:SetAttribute("EncargadoGranero", true)
		notify(player, "GRANERO_JOB_START", { pay = Job.PayPerSack, percent = math.floor(Job.Commission * 100 + 0.5) })
	end
	GameState.Set("GraneroEncargado", if player then player.DisplayName else "")
	refreshJobPrompts()
end

-- Comisión para el encargado por lo que otro jugador compró o vendió.
local function payCommission(from: Player, amount: number)
	local current = encargado
	if not current or current == from or amount <= 0 then
		return
	end
	commissionBank += amount * Job.Commission
	local whole = math.floor(commissionBank)
	if whole >= 1 then
		commissionBank -= whole
		DataService.AddCacao(current, whole, "Granary commission")
		notify(current, "GRANERO_COMMISSION", { amount = whole })
	end
end

local function onJobPrompt(player: Player)
	local current = encargado
	if current == player then
		return -- su aviso es "Moler"; deja el puesto desde la ventana
	elseif current then
		notify(player, "GRANERO_JOB_TAKEN", { name = current.DisplayName })
	elseif isCriminal(player) then
		notify(player, "GRANERO_JOB_NO_CRIMINAL")
	else
		setEncargado(player)
	end
end

local function onGrindPrompt(player: Player)
	if encargado ~= player then
		notify(player, "GRANERO_JOB_ONLY")
		return
	end
	-- El [E] se mantiene GrindSeconds en el cliente; aquí solo se evita que
	-- lo pidan más rápido.
	if os.clock() - lastGrind < Job.GrindSeconds * 0.8 then
		return
	end
	local crop = cropToGrind()
	if not crop then
		notify(player, "GRANERO_NOTHING_TO_GRIND")
		return
	end
	grindOne(crop)
	lastGrind = os.clock()
	DataService.AddCacao(player, Job.PayPerSack, "Granary keeper")
	local food = Agriculture.ItemsById[crop.Food]
	notify(player, "GRANERO_GROUND", {
		crop = Strings.Ref(crop.Name),
		portions = crop.Portions,
		food = if food then Strings.Ref(food.Name) else "",
		pay = Job.PayPerSack,
	})
end

local function anyRaw(): boolean
	for _, crop in Agriculture.Crops do
		if GraneroService.GetRaw(crop) >= 1 then
			return true
		end
	end
	return false
end

-- Cada segundo: el encargado sigue aquí, no se volvió criminal y sí muele.
local function watchEncargado(model: Instance)
	while true do
		task.wait(1)
		local current = encargado
		if current then
			if current.Parent == nil then
				setEncargado(nil)
			elseif isCriminal(current) then
				setEncargado(nil, "GRANERO_JOB_LEFT")
			else
				local character = current.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local center = (model:IsA("Model") and model:GetPivot().Position)
					or (counter and counter.Position)
					or Vector3.zero
				local far = not root or (root.Position - center).Magnitude > Job.LeaveDistance
				if far then
					awaySince = awaySince or os.clock()
					if os.clock() - (awaySince :: number) > Job.LeaveAfterSeconds then
						setEncargado(nil, "GRANERO_JOB_LOST_AWAY")
					end
				else
					awaySince = nil
				end
				if encargado == current and anyRaw() and os.clock() - lastGrind > Job.IdleSeconds then
					setEncargado(nil, "GRANERO_JOB_LOST_IDLE")
				end
			end
		end
	end
end

local function setupMetate(model: Instance)
	-- El [E] del encargado va en una pieza "Metate_Encargado" si el Granero la
	-- trae (para moverla en Studio); si no, se crea encima del primer metate.
	local spot = model:FindFirstChild("Metate_Encargado", true)
	if not (spot and spot:IsA("BasePart")) then
		local floor = model:FindFirstChild("Granero_Piso", true)
		local base: CFrame? = if floor and floor:IsA("BasePart")
			then floor.CFrame
			elseif model:IsA("Model") then model:GetPivot()
			else nil
		if not base then
			warn("[Granero] No encontré dónde poner el metate del encargado")
			return
		end
		local part = Instance.new("Part")
		part.Name = "Metate_Encargado"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 1)
		part.CFrame = CFrame.new(base:PointToWorldSpace(Job.MetateOffset))
		part.Parent = model
		spot = part
	end
	-- Los dos avisos van en el mismo lugar; cada cliente deja ver solo uno
	-- (GraneroController): "Moler" al encargado y "Ser encargado" a los demás.
	-- El encargado deja el puesto desde la ventana del Granero.
	local anchor = spot :: BasePart
	for _, name in { "PuestoPrompt", "MolerPrompt" } do
		local old = anchor:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	local take = Instance.new("ProximityPrompt")
	take.Name = "PuestoPrompt"
	take.MaxActivationDistance = Job.PromptDistance
	take.RequiresLineOfSight = false
	take.Triggered:Connect(onJobPrompt)
	take.Parent = anchor
	jobPrompt = take

	local grind = Instance.new("ProximityPrompt")
	grind.Name = "MolerPrompt"
	Strings.Bind(grind, "ActionText", "GRANERO_GRIND")
	Strings.Bind(grind, "ObjectText", "GRANERO_METATE")
	grind.HoldDuration = Job.GrindSeconds
	grind.MaxActivationDistance = Job.PromptDistance
	grind.RequiresLineOfSight = false
	grind.Triggered:Connect(onGrindPrompt)
	grind.Parent = anchor

	refreshJobPrompts()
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
	Strings.Bind(prompt, "ActionText", "GRANERO_ACTION")
	Strings.Bind(prompt, "ObjectText", "GRANERO_TITLE")
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	buildSign(model)
	setupMetate(model)
	task.spawn(watchEncargado, model)
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local spot = counter
	return root ~= nil and spot ~= nil and (root.Position - spot.Position).Magnitude <= Granero.MaxDistance
end

---------------------------------------------------------------- comprar y vender

local function buy(player: Player, item: any, amount: number)
	local unitPrice: number
	local crop = item.Crop and Agriculture.CropsById[item.Crop]
	if item.Kind == "Seed" and crop then
		unitPrice = EconomyService.Price(crop.SeedPrice)
	elseif item.Kind == "Food" and crop then
		local stock = GraneroService.GetStock(crop)
		if stock < amount then
			notify(player, "GRANERO_NO_STOCK", { item = Strings.Ref(item.Name), count = stock })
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
	notify(player, "GRANERO_BOUGHT", { count = amount, item = Strings.Ref(item.Name), price = total })
	payCommission(player, total)
end

-- Séquito: el mostrador del Granero (a donde van los sirvientes por comida).
function GraneroService.CounterPart(): BasePart?
	return counter
end

-- Séquito: un sirviente compra comida para su dueño. Cobra al dueño, baja las
-- existencias y paga la comisión del encargado, pero NO mete la comida a la
-- barra: la entrega el sirviente al volver (SequitoService). Compra hasta
-- `amount` porciones (menos si no hay o no le alcanza). Devuelve cuántas
-- compró, el total y, si no compró nada, la clave del aviso y sus datos.
function GraneroService.ServantBuy(player: Player, itemId: string, amount: number): (number, number, string?, { [string]: any }?)
	local item = Agriculture.ItemsById[itemId]
	local crop = item and item.Kind == "Food" and item.Crop and Agriculture.CropsById[item.Crop]
	if not crop then
		return 0, 0, nil, nil
	end
	local unit = EconomyService.Price(crop.PortionPrice)
	local stock = GraneroService.GetStock(crop)
	if stock < 1 then
		return 0, 0, "GRANERO_NO_STOCK", { item = Strings.Ref(item.Name), count = 0 }
	end
	local n = math.min(math.floor(amount), stock)
	if unit > 0 then
		n = math.min(n, math.floor(DataService.GetCacao(player) / unit))
	end
	if n < 1 then
		return 0, 0, "NOT_ENOUGH_CACAO", nil
	end
	local total = unit * n
	if total > 0 and not DataService.SpendCacao(player, total, "Granero (sirviente)") then
		return 0, 0, "NOT_ENOUGH_CACAO", nil
	end
	setStock(crop, stock - n)
	payCommission(player, total)
	return n, total, nil, nil
end

local function sell(player: Player, item: any, amount: number)
	local crop = item.Kind == "Sack" and item.Crop and Agriculture.CropsById[item.Crop]
	if not crop then
		return
	end
	amount = math.min(amount, InventoryService.Count(player, item.Id))
	if amount < 1 then
		notify(player, "GRANERO_NO_SACKS", { crop = Strings.Ref(crop.Name) })
		return
	end
	local room = roomSacks(crop)
	if room < 1 then
		notify(player, "GRANERO_TOO_MUCH", { much = Strings.Ref(crop.Much) })
		return
	end
	amount = math.min(amount, room)
	if not InventoryService.Remove(player, item.Id, amount) then
		return
	end
	setRaw(crop, GraneroService.GetRaw(crop) + amount)
	local gross = EconomyService.Price(crop.SackPrice) * amount
	local net, tax = EconomyService.ApplyTax(player, gross)
	DataService.AddCacao(player, net, "Granary sale")
	notify(player, "GRANERO_SOLD", { count = amount, crop = Strings.Ref(crop.Name), price = net, tax = tax })
	payCommission(player, gross)
end

local function onRequest(player: Player, data: any)
	if type(data) == "table" and data.op == "dejar" then
		if encargado == player then
			setEncargado(nil, "GRANERO_JOB_LEFT")
		end
		return
	end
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
	local command, cropId, valueText = string.match(message, "^/(%a+)%s+(%a+)%s+(%d+)$")
	if command ~= "granero" and command ~= "costales" then
		return
	end
	local crop = cropId and Agriculture.CropsById[cropId]
	if not crop then
		local ids = {}
		for _, each in Agriculture.Crops do
			table.insert(ids, each.Id)
		end
		print(`[Dev] /{command}: usa {table.concat(ids, ", ")}`)
		return
	end
	if command == "granero" then
		setStock(crop, tonumber(valueText) :: number)
	else
		setRaw(crop, tonumber(valueText) :: number)
	end
	print(
		`[Dev] Granero {crop.Id}: {GraneroService.GetRaw(crop)} costales sin moler, {GraneroService.GetStock(crop)} porciones`
	)
end

-- Cada minuto: la ciudad se come algo (primero de lo sin moler) y, si no
-- hay encargado, el Granero muele solo un poco.
local function minute()
	for _, crop in Agriculture.Crops do
		local need = Granero.CityEatsSacksPerMinute
		local raw = GraneroService.GetRaw(crop)
		local fromRaw = math.min(raw, need)
		setRaw(crop, raw - fromRaw)
		need -= fromRaw
		if need > 0 then
			setStock(crop, GraneroService.GetStock(crop) - need * crop.Portions)
		end
	end
	if not encargado then
		for _ = 1, Granero.AutoSacksPerMinute do
			local crop = cropToGrind()
			if crop then
				grindOne(crop)
			end
		end
	end
end

function GraneroService.Start()
	for _, crop in Agriculture.Crops do
		setRaw(crop, crop.CapSacks * Granero.StartRawFraction)
		setStock(crop, capPortions(crop) * Granero.StartFraction)
		GameState.Changed(stockKey(crop)):Connect(refreshSign)
		GameState.Changed(rawKey(crop)):Connect(refreshSign)
	end
	GameState.Changed("GraneroEncargado"):Connect(refreshSign)

	local model = findGranero()
	if model then
		setupGranero(model)
	else
		warn("[Granero] No encontré Workspace.Granero (ni algo con la etiqueta Granero)")
	end

	Net.OnAction("Granero", onRequest)

	-- Muere o se va: pierde el puesto.
	LifeService.NewLife:Connect(function(player: Player)
		if player == encargado then
			setEncargado(nil, "GRANERO_JOB_LEFT")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player == encargado then
			setEncargado(nil)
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

	while true do
		task.wait(60)
		minute()
	end
end

return GraneroService
